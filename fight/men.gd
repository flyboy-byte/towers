class_name Men
extends RefCounted
# The men's bodies, clothes and arms, as art/make wrote them. All a man wears and carries is joined into one mesh that
# his joints bend, so he costs one draw call. Looks only: with no screen there is nothing here to load.

const ART := "res://art/men/"
const ROWS := 1024                 # men the palette has room for
const WIDE := 18                   # colours a man has, then three columns of notes on him
const CHARGE := 15
const LOOKS := 16
const USE := 17
const HELD := ["weapon", "shield", "held"]

enum { FAR, MID, NEAR }            # how heavy a mesh

static var on := DisplayServer.get_name() != "headless"
static var data := {}
static var skin: ShaderMaterial
static var wisp: ShaderMaterial                  # the same, cut into strands
static var bone := {}
static var bind: Array[Transform3D] = []         # the joints in the pose his clothes were cut in
static var unbind: Array[Transform3D] = []
static var _meshes := {}
static var _palette: Image
static var _palette_tex: ImageTexture
static var _stale := false
static var _next := 0
static var _left: Array[int] = []         # palette rows of men who are gone

static func ready() -> void:
	if not data.is_empty() or not on:
		return
	data = read(ART + "men.bin")
	var b: PackedFloat32Array = data.bind
	for i: int in data.bones.size():
		var o := i * 12
		var t := Transform3D(Basis(Vector3(b[o], b[o + 4], b[o + 8]), Vector3(b[o + 1], b[o + 5], b[o + 9]), Vector3(b[o + 2], b[o + 6], b[o + 10])),
				Vector3(b[o + 3], b[o + 7], b[o + 11]))
		bind.append(t)
		unbind.append(t.affine_inverse())
		bone[data.bones[i]] = i
	# the horses have bones of their own but share everything else
	var horse := read(ART + "horse.bin")
	data.turns = horse.turns
	data.pieces.merge(horse.pieces)
	skin = ShaderMaterial.new()
	skin.shader = load("res://soldier.gdshader")
	wisp = ShaderMaterial.new()
	wisp.shader = load("res://soldier_hair.gdshader")
	var names := []
	for i in data.pages:
		names.append("page%d" % i)
	for i in horse.pages:
		names.append("horse%d" % i)
	Pictures.relief(skin, "page", ART, names)
	# straw is hair by another name
	Pictures.relief(skin, "tile", ART, ["linen", "linen", "wool", "mail", "steel", "leather", "wood", "fur", "hair", "hair", "hide"])
	skin.set_shader_parameter("skins", Pictures.colors(ART, ["skin0", "skin1", "skin2", "hairline", "coats"]))
	skin.set_shader_parameter("grime", Pictures.plain(ART + "grime.jpg"))
	_palette = Image.create(WIDE, ROWS, false, Image.FORMAT_RGBA8)
	_palette_tex = ImageTexture.create_from_image(_palette)
	skin.set_shader_parameter("palette", _palette_tex)
	for p: Dictionary in wisp.shader.get_shader_uniform_list():
		wisp.set_shader_parameter(p.name, skin.get_shader_parameter(p.name))

## a packed value: its size, then the value squeezed
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var size := f.get_32()
	return bytes_to_var(f.get_buffer(f.get_length() - 4).decompress(size, FileAccess.COMPRESSION_DEFLATE))

# ---------------------------------------------------------------- colours
## A row of his own. colors: slot -> colour. notes: skin 0-2, stubble, chance, arms 0-15, dirt, wear, blood, size of the arms on cloth.
static func row(colors: Dictionary, notes: Dictionary) -> int:
	var at := _next % ROWS
	if _left:
		at = _left.pop_back()
	else:
		_next += 1
	for i: int in data.slots.size():
		_palette.set_pixel(i, at, colors.get(data.slots[i], Color(0.4, 0.36, 0.3)))
	_palette.set_pixel(CHARGE, at, colors.get("charge", Color(0.8, 0.75, 0.6)))
	_palette.set_pixel(LOOKS, at, Color(notes.get("skin", 0) / 8.0, notes.get("stubble", 0.3), notes.get("chance", 0.5), notes.get("arms", 0) / 32.0))
	_palette.set_pixel(USE, at, Color(notes.get("dirt", 0.4), notes.get("wear", 0.4), notes.get("blood", 0.0), notes.get("size", 0.45)))
	_stale = true
	return at

## a camp is drawn up anew with every change its general makes, so the rows are used again
static func leave(at: int) -> void:
	_left.append(at)

## once a frame, if anyone was dressed
static func flush() -> void:
	if _stale:
		_stale = false
		_palette_tex.update(_palette)

# ---------------------------------------------------------------- meshes
static func has(piece: String) -> bool:
	return data.pieces.has(piece)

## everything a man wears and carries as one mesh
static func mesh(pieces: Array, weight: int) -> ArrayMesh:
	var key := "%d+%s" % [weight, "+".join(pieces)]
	if not _meshes.has(key):
		_meshes[key] = _join(pieces, weight, Transform3D.IDENTITY)
	return _meshes[key]

## one piece by itself, for a thing that has left him or never bends. Its origin is the joint it hung on.
static func loose(piece: String, joint := "") -> ArrayMesh:
	var key := "loose " + piece
	if not _meshes.has(key):
		_meshes[key] = _join([piece], -1, unbind[bone[joint]] if joint else Transform3D.IDENTITY)
	return _meshes[key]

## how far a weapon reaches beyond the hand
static func reach(weapon: String) -> float:
	return data.pieces[weapon].box[5] if has(weapon) else 0.0

## what he wears, without what he holds
static func clothes(pieces: Array) -> Array:
	return pieces.filter(func(p: String) -> bool: return not (p.begins_with("w_") or p.begins_with("h_") or p.begins_with("s_")))

static func _join(pieces: Array, weight: int, shift: Transform3D) -> ArrayMesh:
	# clothes are cut one by one; worn together, some have to move out over what lies beneath
	var fits: Dictionary = data.fits.get("+".join(clothes(pieces)), {}) if pieces.size() > 1 else {}
	var locks := []
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c0 := PackedByteArray()
	var c1 := PackedByteArray()
	var bones := PackedInt32Array()
	var shares := PackedFloat32Array()
	var b8 := PackedByteArray()
	var w8 := PackedByteArray()
	var ids: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for p: String in pieces:
		if weight == FAR and p == "bandage":
			continue                 # too small to see, and the crowd has no room to say who has one
		var d: Dictionary = data.pieces[p]
		var many: int = d.points[2 if weight < 0 else weight]
		var first := v.size()
		var shape: PackedVector3Array = data.shapes[fits[p]] if p in fits else d.v
		if weight == NEAR and d.has("wv"):
			locks.append([d, data.tufts[fits[p]] if p in fits else d.wv])
		v.append_array(shape.slice(0, many))
		n.append_array(d.n.slice(0, many))
		t.append_array(d.t.slice(0, many * 4))
		uv.append_array(d.uv.slice(0, many))
		uv2.append_array(d.uv2.slice(0, many))
		c0.append_array(d.c0.slice(0, many * 4))
		c1.append_array(d.col.slice(0, many * 4))
		if weight == FAR:
			b8.append_array(d.b8)
			w8.append_array(d.w8)
		elif weight > 0:
			bones.append_array(d.b.slice(0, many * 4))
			shares.append_array(d.w.slice(0, many * 4))
		for k in 3:
			# i0 is the heaviest; a light mesh holds only the points of the light lists
			if weight < 0 or k >= 2 - weight:
				var at := ids[k].size()
				ids[k].append_array(d[["i0", "i1", "i2"][k]])
				if first > 0:
					var list := ids[k]
					for i in range(at, list.size()):
						list[i] += first
					ids[k] = list
	if shift != Transform3D.IDENTITY:
		v = shift * v
		n = Transform3D(shift.basis, Vector3.ZERO) * n
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = t
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	var flags := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var thin := {}
	if weight == FAR:
		a[Mesh.ARRAY_CUSTOM2] = b8
		a[Mesh.ARRAY_CUSTOM3] = w8
		flags |= (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
		a[Mesh.ARRAY_INDEX] = ids[2]
	elif weight == MID:
		a[Mesh.ARRAY_INDEX] = ids[1]
		thin = {0.020: ids[2]}
	else:
		a[Mesh.ARRAY_INDEX] = ids[0]
		thin = {0.0055: ids[1], 0.024: ids[2]}
	if weight > 0:
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = shares
	# small things are as light as they can be from the start
	var least: int = a[Mesh.ARRAY_INDEX].size()
	for at: float in thin.keys():
		if thin[at].size() >= least or thin[at].is_empty():
			thin.erase(at)
		else:
			least = thin[at].size()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], thin, flags)
	m.surface_set_material(0, skin)
	if locks:
		_grow(m, locks)
	if weight >= 0:
		# room for his limbs, and for a pike swung right round him
		var b := m.get_aabb()
		var mid := Vector3(0, 1, 0)
		var far := maxf(mid.distance_to(b.position), mid.distance_to(b.end)) + 0.3
		m.custom_aabb = AABB(mid - Vector3.ONE * far, Vector3.ONE * far * 2.0)
	return m

# loose locks of hair and fur, on the nearest men only: a second surface, since cutting strands out costs the rest its speed
static func _grow(m: ArrayMesh, locks: Array) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var names := {Mesh.ARRAY_NORMAL: "wn", Mesh.ARRAY_TANGENT: "wt", Mesh.ARRAY_TEX_UV: "wuv", Mesh.ARRAY_TEX_UV2: "wuv2", Mesh.ARRAY_CUSTOM0: "wc0", Mesh.ARRAY_CUSTOM1: "wcol", Mesh.ARRAY_BONES: "wb", Mesh.ARRAY_WEIGHTS: "ww"}
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	for lock: Array in locks:
		var d: Dictionary = lock[0]
		var first := v.size()
		v.append_array(lock[1])
		for i: int in d.wi:
			ids.append(first + i)
		for k: int in names:
			if a[k] == null:
				a[k] = d[names[k]].duplicate()
			else:
				a[k].append_array(d[names[k]])
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = ids
	var none := PackedInt32Array([0, 0, 0])
	var flags := (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {0.007: none}, flags)
	m.surface_set_material(1, wisp)
