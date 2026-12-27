class_name Terrain
extends Object
# The land as it is drawn: a mesh over World's heights, plans of what lies where for ground.gdshader, and the grass that
# grows by them. Looks only: World holds the rules (height, wood, water, solid) and nothing here is read by the battle.

const ART := "res://art/land/"
const GROUNDS := ["turf", "dry", "litter", "needles", "earth", "mud", "gravel", "sand", "rock", "stubble"]

static var _kept := {}         # pictures, from one battle to the next

# ---------------------------------------------------------------- plans
static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# metres from the middle of the nearest road, counted as if every road were one cart wide
static func _road(x: float, z: float) -> float:
	var map := World.map
	var d := 99.0
	var on := true
	match map:
		"hillfort": on = absf(z) > World._hf_r - World._hf_hw * 0.9
		"sunken_road": on = absf(z) > World._sr_lane_hw - 0.55
		"keep": on = z > World._keep_donjon_z + 1.5
	if on:
		var tilt := World.road_x(z + 0.5) - World.road_x(z - 0.5)
		d = absf(x - World.road_x(z)) / sqrt(1.0 + tilt * tilt) / (1.45 if map == "village" else 1.0)
	if map == "village":
		d = minf(d, absf(z) / 1.5)
	elif map == "sunken_road":
		d = minf(d, absf(z) / ((World._sr_lane_hw - 0.25) / 2.0))
	elif map == "bridge" and x > World._bmap_bridge_x and x < World._bmap_ford_x + 1.0:
		var t := clampf((x - World._bmap_bridge_x) / (World._bmap_ford_x - World._bmap_bridge_x), 0.0, 1.0)
		d = minf(d, absf(absf(z) - _track(t)))
	return d

# the cart track that leaves the main road for the ford
static func _track(t: float) -> float:
	return lerpf(World._bmap_bridge_hl + 8.5, World._bmap_river_hw + 0.55, _smooth(0.0, 1.0, t)) + sin(t * PI) * 2.2

# how far outside a box standing square to the field
static func _from_box(x: float, z: float, at: Vector2, w: float, d: float) -> float:
	return Vector2(maxf(absf(x - at.x) - w * 0.5, 0.0), maxf(absf(z - at.y) - d * 0.5, 0.0)).length()

static func _plan_row(j: int, cells: int, span: float, rows_a: Array, rows_b: Array, rows_h: Array) -> void:
	var a := PackedByteArray()
	var up := PackedFloat32Array()
	up.resize(cells)
	var b := PackedByteArray()
	a.resize(cells * 4)
	b.resize(cells * 4)
	var map := World.map
	var z := -span + 2.0 * span * j / (cells - 1)
	var river := World._has_river()
	var river_hw := World._river_hw()
	for i in cells:
		var x := -span + 2.0 * span * i / (cells - 1)
		var steep := Vector2(height(x + 1.0, z) - height(x - 1.0, z), height(x, z + 1.0) - height(x, z - 1.0)).length() * 0.5
		var high := World.ground(x, z)
		var shore := 8.0
		if river:
			var bend := World.stream_z(x + 0.5) - World.stream_z(x - 0.5)
			shore = absf(z - World.stream_z(x)) / sqrt(1.0 + bend * bend) - river_hw
		var wood := World.wood(x, z)
		var rock := _smooth(0.50, 0.95, steep)
		var earth := 0.0
		var mud := 0.0
		var gravel := 0.0
		var room := 0.0 if World.solid(x, z) else 1.0
		match map:
			"meadow":
				var at := Vector2(x, z)
				earth = maxf(1.0 - _smooth(3.5, 8.0, at.distance_to(World._farm_pos)), 1.0 - _smooth(2.5, 6.0, at.distance_to(World._barn_pos)))
				earth = maxf(earth, 0.55 - 0.55 * _smooth(3.0, 6.0, at.distance_to(World._ruin_pos)))
			"ridge":
				rock = maxf(_smooth(0.42, 0.72, steep), _smooth(8.5, 12.0, high) * 0.5)
			"wood":
				var line := World._wood_edge_x(z)
				wood = maxf(wood, _smooth(line + 2.5, line - 5.0, x))
			"village":
				earth = 0.95 * (1.0 - _smooth(5.5, 10.5, Vector2(x, z).length()))
				for h: Dictionary in World._houses:
					earth = maxf(earth, 0.80 * (1.0 - _smooth(0.4, 2.6, _from_box(x, z, Vector2(h.x, h.z), h.w, h.d))))
			"hillfort":
				var r := Vector2(x, z).length()
				var gate := World._hf_gate_factor(x, z)
				mud = 0.62 * (1.0 - _smooth(0.4, World._hf_ditch_hw, absf(r - World._hf_ditch_r))) * (1.0 - gate)
				if r > World._hf_r - 0.5 and r < World._hf_ditch_r + 1.0:
					earth = _smooth(0.34, 0.62, steep) * (1.0 - gate)
				earth = maxf(earth, 0.45 * (1.0 - _smooth(World._hf_r * 0.3, World._hf_r * 0.8, r)))
				rock = 0.0
			"sunken_road":
				var off := absf(z)
				var gap := World._sr_gap_factor(x)
				wood = maxf(wood, 0.6 * (1.0 - _smooth(0.5, 2.2, absf(off - World._sr_rim_z))) * (1.0 - gap))
				if off > World._sr_lane_hw - 0.4 and off < World._sr_rim_z + 0.5:
					earth = _smooth(0.26, 0.55, steep) * (1.0 - gap * 0.6)
				mud = 0.55 * (1.0 - _smooth(World._sr_lane_hw * 0.5, World._sr_lane_hw, off))
				rock = 0.0
			"keep":
				if absf(x) < World._keep_hw + 0.5 and z < World._keep_wall_z + 1.0 and z > World._keep_donjon_z - 5.0:
					earth = 0.72
					gravel = 0.62 * (1.0 - _smooth(2.4, 5.0, absf(x))) + 0.45 * _smooth(World._keep_hw - 3.5, World._keep_hw - 0.8, absf(x))
					room = minf(room, 0.6)
				else:
					mud = 0.6 * (1.0 - _smooth(0.8, 2.8, absf(z - World._keep_wall_z - 8.4))) * _smooth(World._keep_gate_w * 0.6, World._keep_gate_w * 0.9, absf(x)) * (1.0 - _smooth(World._keep_hw, World._keep_hw + 2.0, absf(x)))
			"ford", "bridge":
				var to_ford := minf(absf(x + World._ford_x), absf(x - World._ford_x)) if map == "ford" else absf(x - World._bmap_ford_x)
				var wide := World._ford_hw if map == "ford" else World._bmap_ford_hw
				gravel = (1.0 - _smooth(wide - 0.6, wide + 2.6, to_ford)) * (1.0 - _smooth(0.5, 4.0, shore))
		up[i] = height(x, z)
		var k := i * 4
		a[k] = int(clampf(_road(x, z) / 8.0, 0.0, 1.0) * 255.0)
		a[k + 1] = int(clampf(shore / 16.0 + 0.5, 0.0, 1.0) * 255.0)
		a[k + 2] = int(clampf(wood, 0.0, 1.0) * 255.0)
		a[k + 3] = int(clampf(rock, 0.0, 1.0) * 255.0)
		b[k] = int(clampf(earth, 0.0, 1.0) * 255.0)
		b[k + 1] = int(clampf(mud, 0.0, 1.0) * 255.0)
		b[k + 2] = int(clampf(gravel, 0.0, 1.0) * 255.0)
		b[k + 3] = int(clampf(room, 0.0, 1.0) * 255.0)
	rows_a[j] = a
	rows_b[j] = b
	rows_h[j] = up.to_byte_array()

## what the shaders need to know of this field
static func plan(wear: Texture2D) -> Dictionary:
	survey()
	var span := maxf(World.half, World.edge) + 112.0
	var cells := int(span * 2.0) + 1
	var rows_a := []
	var rows_b := []
	rows_a.resize(cells)
	rows_b.resize(cells)
	var rows_h := []
	rows_h.resize(cells)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_plan_row.bind(cells, span, rows_a, rows_b, rows_h), cells))
	var all_a := PackedByteArray()
	var all_b := PackedByteArray()
	var all_h := PackedByteArray()
	for j in cells:
		all_h.append_array(rows_h[j])
		all_a.append_array(rows_a[j])
		all_b.append_array(rows_b[j])
	var river := Vector4()
	if World._has_river():
		river = Vector4(1.0 if World.map == "meadow" else 2.0, World._stream_base_z if World.map == "meadow" else 0.0, World._river_hw(), World.half + 4.0)
	return {
		"river": river,
		"plan_a": ImageTexture.create_from_image(Image.create_from_data(cells, cells, false, Image.FORMAT_RGBA8, all_a)),
		"plan_b": ImageTexture.create_from_image(Image.create_from_data(cells, cells, false, Image.FORMAT_RGBA8, all_b)),
		"heights": ImageTexture.create_from_image(Image.create_from_data(cells, cells, false, Image.FORMAT_RF, all_h)),
		"plan_span": span, "plan_cells": float(cells),
		"drift": picture("drift"),
		"gore": Gore.seen, "gore_span": Gore.span,
		"wear": wear, "wear_span": Vector2(World.half, World.edge), "field": Vector2(World.half, World.edge),
		"conifers": 0.55 if World.map in ["ridge", "wood"] else 0.25,
		"farmed": 1.0 if tilled() else 0.0,
		"country": picture("country"), "country_shift": _shift, "wooded": wooded(),
	}

# ---------------------------------------------------------------- the land beyond
const COUNTRY := 2048.0        # metres the map of fields covers before it comes round again
static var _country: Image
static var _shift := Vector2.ZERO
static var _swell: FastNoiseLite
static var _hills: FastNoiseLite

static func tilled() -> bool:
	return World.map not in ["ridge", "wood"]

## fields whose number is above this have never been cleared
static func wooded() -> float:
	return 0.6875 if tilled() else 0.3125

## the field a place outside is in: red its number, green metres from its hedge / 16, blue another number of its own
static func plot(x: float, z: float) -> Color:
	var n := _country.get_width()
	return _country.get_pixel(posmod(int((x + _shift.x) / COUNTRY * n), n), posmod(int((z + _shift.y) / COUNTRY * n), n))

## lays the map of fields so that there are woods in sight all round, but not a wall of them
static func survey() -> void:
	if _country == null:
		_country = Pictures._open(ART + "country.jpg")
	_swell = FastNoiseLite.new()
	_swell.seed = World._noise_seed + 9
	_swell.frequency = 1.0 / 620.0
	_swell.fractal_octaves = 3
	_hills = FastNoiseLite.new()
	_hills.seed = World._noise_seed + 41
	_hills.frequency = 1.0 / 2300.0
	_hills.fractal_octaves = 2
	_hills.fractal_gain = 0.35
	var r := RandomNumberGenerator.new()
	r.seed = World._noise_seed * 31 + World.map.hash()
	var least := 1e9
	var best := Vector2.ZERO
	for k in 24:
		_shift = Vector2(r.randf(), r.randf()) * COUNTRY
		var woods := [0, 0, 0, 0]
		for i in 48:
			var a := TAU * i / 48.0
			for off: float in [22.0, 50.0, 85.0]:
				var d := Vector2(cos(a), sin(a))
				var to := minf((World.half + off) / maxf(absf(d.x), 0.001), (World.edge + off) / maxf(absf(d.y), 0.001))
				if plot(d.x * to, d.y * to).r > wooded():
					woods[i / 12] += 1
		var miss := 0.0
		for side: int in woods:
			miss += absf(side / 36.0 - (0.42 if tilled() else 0.72))
		if miss < least:
			least = miss
			best = _shift
	_shift = best

# men stand on a bridge as if it were ground; what is seen goes on underneath it, down the bank and through the water
static func _beneath(x: float, z: float) -> float:
	var here := World.ground(x, z)
	var broad := 0.0
	var long := 0.0
	var bed := 0.0
	match World.map:
		"ford":
			broad = World.BRIDGE_HALF_W + 1.2
			long = World.BRIDGE_HALF_LEN - 0.4
			bed = 1.25
		"bridge":
			broad = World._bmap_bridge_hw + 3.4
			long = World._bmap_bridge_hl - 0.5
			bed = 1.55
		_:
			return here
	var off := absf(x - World._bridge_center().x)
	var far := absf(z)
	if off > broad or far > long + 1.6:
		return here
	var hw := World._river_hw()
	var bank := minf(World.ground(x, signf(z) * (long + 1.6)), World.RIVER_Y + 0.8)
	var low := lerpf(bank, World.RIVER_Y - bed, 1.0 - _smooth(hw * 0.42, hw + 1.3, far))
	return lerpf(minf(low, here), here, maxf(_smooth(long, long + 1.6, far), _smooth(broad - 1.2, broad, off) if low < here else 0.0))

## How much higher than World says a man is drawn who walks near the side of a bridge. World keeps a height every two
## metres, so there its deck already falls away to the water; the one he is seen on is level from rail to rail.
static func overhang(x: float, z: float) -> float:
	var hw := 0.0
	var long := 0.0
	var foot := 0.0
	var rail := 0.0                                        # from World's edge of the deck to the drawn one
	match World.map:
		"ford":
			hw = World.BRIDGE_HALF_W
			long = World.BRIDGE_HALF_LEN
			foot = 0.78
			rail = 0.1
		"bridge":
			hw = World._bmap_bridge_hw
			long = World._bmap_bridge_hl
			foot = 0.85
			rail = 0.5
		_:
			return 0.0
	var off := absf(x - World._bridge_center().x)
	if off > hw + rail + 0.5 or absf(z) > long:
		return 0.0
	var t := minf(absf(z) / (long - 0.5), 1.0)
	var deck := World.RIVER_Y + foot + (1.0 - t * t) * 1.15
	return maxf(deck - World.ground(x, z), 0.0) * (1.0 - _smooth(hw + rail, hw + rail + 0.5, off))

## World's own heights; well outside the field the bumps in them are smoothed, and past their rim hills climb away to the horizon
static func height(x: float, z: float) -> float:
	var wide := maxf(absf(x) - World.half, absf(z) - World.edge)
	if wide <= 12.0:
		return _beneath(x, z)
	var out := maxf(absf(x), absf(z)) - World._h_span + 34.0
	var river := World._has_river()
	var rim := World._h_span - 1.0
	var off := absf(z - World.stream_z(x)) if river else 100.0
	var here := _beneath(x, z - World.stream_z(x) + World.stream_z(clampf(x, -rim, rim)) if river else z)
	here *= 1.0 - 0.72 * _smooth(12.0, 48.0, wide) * _smooth(7.0, 24.0, off)
	if out <= 0.0:
		return here
	var d := Vector2(x, z).length()
	# near swells, long downs behind them; the mesh is coarse out there, so nothing small
	var hills := (_swell.get_noise_2d(x, z) + 0.12) * lerpf(11.0, 27.0, _smooth(120.0, 520.0, d)) * (1.0 - _smooth(900.0, 2400.0, d)) + (_hills.get_noise_2d(x, z) + 0.42) * 250.0 * _smooth(500.0, 3200.0, d)
	if river:                                  # its valley, and its bed
		hills = lerpf(World._river_y() + 0.6, hills, _smooth(14.0, 190.0, off))
		hills = lerpf(World._river_y() - 1.2, hills, _smooth(World._river_hw() * 0.45, World._river_hw() + 2.4, off))
	return lerpf(here, hills, _smooth(0.0, 170.0, out))

static func picture(name: String) -> ImageTexture:
	if not _kept.has(name):
		_kept[name] = Pictures.plain(ART + name + ".jpg")
	return _kept[name]

static func _shader(path: String, looks: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for what: String in looks:
		m.set_shader_parameter(what, looks[what])
	return m

static func ground_material(looks: Dictionary) -> ShaderMaterial:
	var m := _shader("res://ground.gdshader", looks)
	if not _kept.has("look"):
		_kept.look = Pictures.raised(ART, GROUNDS)
		Pictures.relief(m, "shape", ART, GROUNDS.map(func(n: String) -> String: return n + "_r"), false)
		_kept.shape_n = m.get_shader_parameter("shape_n")
	for what: String in ["look", "shape_n"]:
		m.set_shader_parameter(what, _kept[what])
	if World._has_river():
		m.set_shader_parameter("water_level", World._river_y())
	_soil = m
	return m

static var _soil: ShaderMaterial
static var _water: ShaderMaterial

static func refine() -> void:
	if _soil:
		_soil.set_shader_parameter("twice", Quality.level > Quality.LOW)
	if _water:
		_water.set_shader_parameter("mirrors", Quality.level >= Quality.HIGH)

# a ditch is a hole in the ground. Only a field with one pays for asking at every pixel
static func dug(m: ShaderMaterial) -> void:
	var s := Shader.new()
	s.code = m.shader.code.replace("render_mode ", "#define DUG\nrender_mode ")
	m.shader = s

## a photographed sky. It stands still on purpose: one that moves is drawn into the reflections again every frame
static func sky() -> Sky:
	var out := Sky.new()
	out.sky_material = _shader("res://sky.gdshader", {"photo": picture("sky"), "drift": picture("drift"), "turn": -0.2525})
	out.process_mode = Sky.PROCESS_MODE_QUALITY
	out.radiance_size = Sky.RADIANCE_SIZE_256
	return out

## the water, as far as it can be seen; its bed is in the ground
static func stream() -> MeshInstance3D:
	const FAR := 1100.0
	var hw := World._river_hw() + 1.6
	var y := World._river_y()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()
	var gone := 0.0
	var last := Vector2.ZERO
	for x: float in _lines(World.half + 12.0):
		if absf(x) > FAR:
			continue
		var at := Vector2(x, World.stream_z(x))
		var way := Vector2(2.0, World.stream_z(x + 1.0) - World.stream_z(x - 1.0)).normalized()
		if v:
			gone += at.distance_to(last)
			var o := v.size()
			ids.append_array([o - 3, o, o - 2, o - 2, o, o + 1, o - 2, o + 1, o - 1, o - 1, o + 1, o + 2])
		last = at
		for k in 3:
			v.append(Vector3(x, y, at.y + (k - 1) * hw / way.x))
			n.append(Vector3.UP)
			t.append_array([way.x, 0.0, way.y, 1.0])
			uv.append(Vector2(gone, (k - 1) * hw))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = t
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var look := _shader("res://stream.gdshader", {"ripple": picture("ripple"), "drift": picture("drift"), "photo": picture("sky"), "half_wide": World._river_hw()})
	if World.map == "ford" or World.map == "bridge":
		look.set_shader_parameter("ford_x", World._ford_x if World.map == "ford" else World._bmap_ford_x)
		look.set_shader_parameter("ford_hw", World._ford_hw if World.map == "ford" else World._bmap_ford_hw)
		look.set_shader_parameter("two_fords", World.map == "ford")
	_water = look
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# ---------------------------------------------------------------- the ground's shape
const HORIZON := 4200.0

# where the mesh is cut: every metre where they fight, wider and wider beyond
static func _lines(inner: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	var at := 0.0
	var step := 1.0
	while at < HORIZON:
		if at > inner:
			step *= 1.09
		at += step
		out.append(at)
	var all := PackedFloat32Array()
	for i in range(out.size() - 1, 0, -1):
		all.append(-out[i])
	all.append_array(out)
	return all

static func mesh() -> ArrayMesh:
	var xs := _lines(World.half + 12.0)
	var zs := _lines(World.edge + 12.0)
	var rows := []
	rows.resize(xs.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_mesh_row.bind(xs, zs, rows), xs.size()))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ids := PackedInt32Array()
	for r: Array in rows:
		v.append_array(r[0])
		n.append_array(r[1])
	var wide := zs.size()
	for i in xs.size() - 1:
		for j in wide - 1:
			var at := i * wide + j
			ids.append_array([at, at + wide, at + 1, at + wide, at + wide + 1, at + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

static func _mesh_row(i: int, xs: PackedFloat32Array, zs: PackedFloat32Array, rows: Array) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var x := xs[i]
	for z in zs:
		var near := maxf(1.3, maxf(absf(x), absf(z)) * 0.03 - 2.0)
		v.append(Vector3(x, height(x, z), z))
		n.append(Vector3(height(x - near, z) - height(x + near, z), 2.0 * near, height(x, z - near) - height(x, z + near)).normalized())
	rows[i] = [v, n]

# ---------------------------------------------------------------- grass
# a tuft: blades that lean out from its foot. In UV which edge of the blade and how far up it, in UV2 its luck, and in
# CUSTOM0 its breadth, so the shader can widen those far off
static func _tuft(blades: int, wide: float, tall: float, thick: float, joints: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = blades * 7 + joints
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ids := PackedInt32Array()
	for i in blades:
		var angle := TAU * (i + r.randf() * 0.8) / blades
		var out := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-sin(angle + r.randf_range(-0.7, 0.7)), 0, cos(angle + r.randf_range(-0.7, 0.7))).normalized()
		var foot := out * wide * sqrt(r.randf())
		var high := tall * r.randf_range(0.55, 1.0)
		var lean := r.randf_range(0.10, 0.75)
		var luck := Vector2(r.randf(), r.randf())
		var first := v.size()
		for k in joints + 1:
			var at := float(k) / joints
			# it rises, then bows over
			var p := foot + out * high * lean * at * at + Vector3.UP * high * (at - 0.30 * lean * at * at)
			var up := (out * 2.0 * lean * at + Vector3.UP * (1.0 - 0.6 * lean * at)).normalized()
			var face := across.cross(up).normalized()
			if face.y < 0.0:
				face = -face
			var broad := across * thick * 0.5 * (1.0 - pow(at, 2.2))
			for side: float in ([-1.0, 1.0] if k < joints else [0.0]):
				v.append(p)
				n.append((face + across * side * 0.45).normalized())
				t.append_array([broad.x, broad.y, broad.z, 1.0])
				uv.append(Vector2(side, at))
				uv2.append(luck)
		for k in joints:
			var at := first + k * 2
			ids.append_array([at, at + 1, at + 2])
			if k < joints - 1:
				ids.append_array([at + 1, at + 3, at + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_CUSTOM0] = t
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

# two crossed cards for a tuft that is a picture
static func _cross() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()
	for k in 2:
		var along := Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5))
		var first := v.size()
		for up: float in [0.0, 1.0]:
			for side: float in [0.0, 1.0]:
				v.append(along * (side - 0.5) + Vector3.UP * up)
				n.append(along.cross(Vector3.UP))
				t.append_array([along.x, along.y, along.z, 1.0])
				uv.append(Vector2(side, 1.0 - up))
		ids.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = t
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

static func _patch(m: ShaderMaterial, tile: float, inner: float, reach: float, count: int, tuft: ArrayMesh) -> MultiMeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = count
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = tuft
	many.instance_count = count
	var all := PackedFloat32Array()
	# in no order, so drawing fewer thins the whole patch
	for i in count:
		var s := r.randf_range(0.75, 1.2)
		var turn := r.randf() * TAU
		var c := cos(turn) * s
		var d := sin(turn) * s
		all.append_array([c, 0.0, d, r.randf() * tile, 0.0, s, 0.0, 0.0, -d, 0.0, c, r.randf() * tile, r.randf(), r.randf(), r.randf(), r.randf()])
	many.buffer = all
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = m
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("inner", inner)
	m.set_shader_parameter("reach", reach)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 100, 800))
	return node

static func herbs(looks: Dictionary) -> ShaderMaterial:
	var mine := looks.duplicate()
	mine.herbs = picture("herbs")
	mine.herbs_r = picture("herbs_r")
	return _shader("res://herbs.gdshader", mine)

static func grass(looks: Dictionary) -> Array[MultiMeshInstance3D]:
	var mine := looks.duplicate()
	const FINE := 18.0
	const NEXT := 50.0
	var out: Array[MultiMeshInstance3D] = [_patch(_shader("res://grass.gdshader", mine), FINE, 0.0, 12.0, 17000, _tuft(9, 0.10, 0.16, 0.0050, 2))]
	mine.tufts = picture("tufts")
	mine.tufts_r = picture("tufts_r")
	out.append(_patch(_shader("res://tufts.gdshader", mine), NEXT, 0.0, 40.0, 30000, _cross()))
	mine.size = 0.95
	out.append(_patch(_shader("res://tufts.gdshader", mine), 140.0, NEXT, 90.0, 46000, _cross()))
	return out
