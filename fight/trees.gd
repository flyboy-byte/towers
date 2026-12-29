class_name Trees
extends RefCounted
# Trees and bushes, as art/make grew them: twigs photographed leaf by leaf on limbs with real bark. Those further off are
# pictures taken of them from all round; a lighter copy with whole boughs for twigs is only ever seen as a shadow.

const ART := "res://art/wood/"
const PAGES := ["oak", "maple", "beech", "thorn", "hazel", "pine", "fir"]
const BARKS := ["bark_oak", "bark_ridged", "bark_grey", "bark_pine"]

static var data := {}
static var near := 75.0            # metres to which a tree has every twig, and beyond which it is a picture (quality.gd)
static var _leaf := {}
static var _bark := {}
static var _mesh := {}
static var _near := []             # what the near trees are painted with, each kind with its own size
static var _far: ShaderMaterial

const AROUND := 1.06           # how much wider than the tree its picture is

static func ready() -> void:
	if data:
		return
	data = Men.read(ART + "wood.bin")
	var leaf := ShaderMaterial.new()
	leaf.shader = load("res://leaf.gdshader")
	var names := PAGES + PAGES.map(func(p: String) -> String: return p + "_bough")
	leaf.set_shader_parameter("leaves", Pictures.colors(ART, names))
	Pictures.relief(leaf, "shape", ART, names.map(func(p: String) -> String: return p + "_r"))
	var bark := ShaderMaterial.new()
	bark.shader = load("res://bark.gdshader")
	bark.set_shader_parameter("bark", Pictures.colors(ART, BARKS))
	Pictures.relief(bark, "rough", ART, BARKS.map(func(p: String) -> String: return p + "_r"))
	var drift := Pictures.plain("res://art/land/drift.jpg")
	for m: ShaderMaterial in [leaf, bark]:
		m.set_shader_parameter("drift", drift)
	_far = ShaderMaterial.new()
	_far.shader = load("res://tree_far.gdshader")
	var kinds := data.keys().map(func(k: String) -> String: return "far_" + k)
	_far.set_shader_parameter("look", Pictures.colors(ART, kinds))
	Pictures.relief(_far, "shape", ART, kinds.map(func(p: String) -> String: return p + "_r"))
	_far.set_shader_parameter("drift", drift)
	for how: String in ["near", "shade"]:
		_leaf[how] = leaf.duplicate()
		_bark[how] = bark.duplicate()
		for m: ShaderMaterial in [_leaf[how], _bark[how]]:
			if how == "shade":
				m.set_shader_parameter("shadow_only", true)

static func high(kind: String) -> float:
	return data[kind].high

static func wide(kind: String) -> float:
	return data[kind].wide

## what the camera looks at: trees in between step aside
static func look_at(focus: Vector3) -> void:
	if _far:
		var field := Vector2(World.half, World.edge) + Vector2(3, 3)
		for m: ShaderMaterial in _near + [_far]:
			m.set_shader_parameter("seen", focus)
			m.set_shader_parameter("field", field)

static func mesh(kind: String, how: String) -> ArrayMesh:
	var key := kind + how
	if _mesh.has(key):
		return _mesh[key]
	var d: Dictionary = data[kind]["near" if how == "near" else "mid"]
	var m := ArrayMesh.new()
	var bark: ShaderMaterial = _bark[how]
	var leaf: ShaderMaterial = _leaf[how]
	if how == "near":
		bark = bark.duplicate()
		leaf = leaf.duplicate()
		for own: ShaderMaterial in [bark, leaf]:
			own.set_shader_parameter("crown", Vector2(high(kind), wide(kind)))
			own.set_shader_parameter("range_to", near)
			_near.append(own)
	for part: Array in [["wv", "wn", "wt", "wuv", "wc", "wi", bark], ["v", "n", "t", "uv", "c", "i", leaf]]:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d[part[0]]
		a[Mesh.ARRAY_NORMAL] = d[part[1]]
		a[Mesh.ARRAY_TANGENT] = d[part[2]]
		a[Mesh.ARRAY_TEX_UV] = d[part[3]]
		var bytes: PackedByteArray = d[part[4]]
		var cols := PackedColorArray()
		cols.resize(bytes.size() / 4)
		for i in cols.size():
			cols[i] = Color8(bytes[i * 4], bytes[i * 4 + 1], bytes[i * 4 + 2], bytes[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = d[part[5]]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, part[6])
	var b := m.get_aabb().grow(0.4)
	m.custom_aabb = b
	_mesh[key] = m
	return m

## a tree in the ground
static func stand(under: Node3D, kind: String, at: Transform3D, shades := true) -> void:
	for how: String in ["near", "shade"]:
		if how == "shade" and not shades:
			continue
		var t := MeshInstance3D.new()
		t.mesh = mesh(kind, how)
		t.transform = at
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if how == "shade" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.add_to_group("tree_" + how)
		under.add_child(t)

## how far off a tree is still worth its twigs, and its shadow
static func refine(tree: SceneTree) -> void:
	if not _far:
		return
	near = Quality.TREES[Quality.level]
	for m: ShaderMaterial in _near:
		m.set_shader_parameter("range_to", near)
	_far.set_shader_parameter("range_from", near)
	for t: MeshInstance3D in tree.get_nodes_in_group("tree_near"):
		t.visibility_range_end = near + 4.0
	for t: MeshInstance3D in tree.get_nodes_in_group("tree_shade"):
		t.visibility_range_end = Quality.SHADE[Quality.level]

## pictures of trees, for when the lens is too far off to tell. trees: kind and transform
static func far(under: Node3D, trees: Array) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = trees.size()
	var all := PackedFloat32Array()
	var order := data.keys()
	for t: Array in trees:
		var x: Transform3D = t[1]
		var b := x.basis
		var d: Dictionary = data[t[0]]
		all.append_array([b.x.x, b.y.x, b.z.x, x.origin.x, b.x.y, b.y.y, b.z.y, x.origin.y, b.x.z, b.y.z, b.z.z, x.origin.z,
				float(order.find(t[0])), maxf(d.high, d.wide * 2.0) * AROUND, d.high * 0.5, d.wide])
	many.buffer = all
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _far
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1100, -100, -1100), Vector3(2200, 600, 2200))
	under.add_child(node)
