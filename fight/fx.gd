class_name Fx
extends Node3D
# Blood pools, arterial spray, steel sparks, dust under feet/hooves, and battle sound.

const MAX_STAINS := 900
const MAX_BLOOD_P := 450
const MAX_SPARK_P := 120
const MAX_DUST_P := 320

var snd: Sound

var _stain_mm: MultiMesh
var _stain_cursor := 0
var _growing_stains: Array[Dictionary] = []

var _blood_mm: MultiMesh
var _blood_p: Array[Dictionary] = []
var _blood_cursor := 0

var _spark_mm: MultiMesh
var _spark_p: Array[Dictionary] = []
var _spark_cursor := 0

var _dust_mm: MultiMesh
var _dust_p: Array[Dictionary] = []
var _dust_cursor := 0
var _dust_accum := 0.0

var _drip_cooldown := 0.0
var _hidden_xform := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))
var _dust_tex: ImageTexture
var _pool_tex: ImageTexture
var _pool_rough_tex: ImageTexture

func _ready() -> void:
	snd = Sound.new()
	add_child(snd)
	_build_stains()
	_build_blood_particles()
	_build_spark_particles()
	_build_dust_particles()

func _process(delta: float) -> void:
	var step := minf(delta, 0.05)
	var parent := get_parent()
	if parent != null:
		var sp_var: Variant = parent.get("speed")
		if sp_var is float or sp_var is int:
			step *= clampf(float(sp_var), 0.0, 4.0)
	if step <= 0.0:
		return
	_drip_cooldown = maxf(0.0, _drip_cooldown - step)
	_update_loose(step)
	_update_stains(step)
	_update_blood(step)
	_update_sparks(step)
	_update_dust(step)
	_dust_accum += step
	if _dust_accum >= 0.1:
		_dust_accum = 0.0
		_emit_foot_dust()

# ---------------------------------------------------------------- public API
func stain(at: Vector3, r: float) -> void:
	var radius := clampf(r, 0.08, 1.8)
	_place_stain(at, radius, true)
	if radius >= 0.48:
		var satellites := 2 if radius >= 0.72 else 1
		for _i in satellites:
			var ang := randf() * TAU
			var dist := radius * randf_range(0.62, 1.28)
			var sat_at := Vector3(at.x + cos(ang) * dist, at.y, at.z + sin(ang) * dist)
			_place_stain(sat_at, radius * randf_range(0.24, 0.44), true)

func burst(at: Vector3, dir: Vector3, n: int, color: Color, v: float, size: float) -> void:
	var count := clampi(n, 1, 24)
	var is_blood := color.r > 0.35 and color.r > color.g * 2.5 and color.r > color.b * 2.5
	var is_spark := color.r > 0.75 and color.g > 0.65 and color.b < 0.7
	var base_dir := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	if is_blood:
		_spawn_blood_spray(at, base_dir, count, color, v, size)
	elif is_spark:
		_spawn_sparks(at, base_dir, count, color, v, size)
	else:
		_spawn_blood_spray(at, base_dir, count, color, v, size)

# kind: "swing", "clang", "hit", "death", "arrow", "charge".
func sound(kind: String, at: Vector3) -> void:
	if snd != null:
		snd.play(kind, at)

# something of weight has hit the ground
func thud(at: Vector3, mass: float) -> void:
	for i in 3:
		var from := at + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
		from.y = _surface_y(from.x, from.z) + 0.15
		_spawn_dust(from, Vector3(randf_range(-0.5, 0.5), 0.4, randf_range(-0.5, 0.5)), 0.2, 0.7 * mass, randf_range(0.6, 1.0), 0.28)

# ---------------------------------------------------------------- the fallen, heaped
const CELL := 0.55
var _heap := {}          # cell -> how high the bodies lie there

func pile_at(at: Vector3) -> float:
	return _heap.get(Vector2i(floori(at.x / CELL), floori(at.z / CELL)), 0.0)

func heap(at: Vector3, high: float) -> void:
	var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	_heap[cell] = minf(maxf(_heap.get(cell, 0.0), high), 0.9)

# ---------------------------------------------------------------- things knocked loose
var _loose: Array[Dictionary] = []

# let go of a weapon, shield or helmet: it flies, tumbles, skips and lies flat
func toss(node: Node3D, vel: Vector3, thick: float, lie: Vector3) -> void:
	node.reparent(self)
	var spin := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	_loose.append({"node": node, "vel": vel, "axis": spin, "rate": randf_range(4.0, 11.0), "thick": thick,
		"lie": Basis.from_euler(Vector3(lie.x, randf() * TAU, lie.z)).get_rotation_quaternion()})

func _update_loose(delta: float) -> void:
	for i in range(_loose.size() - 1, -1, -1):
		var g := _loose[i]
		var node: Node3D = g.node
		if not is_instance_valid(node):
			_loose.remove_at(i)
			continue
		var vel: Vector3 = g.vel
		vel.y -= 11.0 * delta
		var at := node.position + vel * delta
		var floor_y := _surface_y(at.x, at.z) + float(g.thick) + pile_at(at) * 0.6
		var size := node.basis.get_scale()
		var turn := node.basis.get_rotation_quaternion()
		if at.y > floor_y:
			turn = Quaternion(g.axis, float(g.rate) * delta) * turn
		else:
			at.y = floor_y
			if vel.y < -1.6:
				vel = Vector3(vel.x * 0.55, -vel.y * 0.3, vel.z * 0.55)
				g.rate = float(g.rate) * 0.6
			else:
				vel = Vector3(vel.x, 0, vel.z) * maxf(0.0, 1.0 - 9.0 * delta)
				turn = turn.slerp(g.lie, 1.0 - exp(-12.0 * delta))
				if vel.length_squared() < 0.01 and turn.angle_to(g.lie) < 0.03:
					_loose.remove_at(i)
		g.vel = vel
		node.basis = Basis(turn).scaled_local(size)
		node.position = at

# ---------------------------------------------------------------- stains
func _build_stains() -> void:
	_pool_tex = _make_pool_texture()
	_pool_rough_tex = _make_pool_rough_texture()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _pool_tex
	mat.roughness_texture = _pool_rough_tex
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness = 1.0
	mat.metallic_specular = 0.35
	mat.metallic = 0.0
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	mesh.material = mat

	_stain_mm = MultiMesh.new()
	_stain_mm.transform_format = MultiMesh.TRANSFORM_3D
	_stain_mm.use_colors = true
	_stain_mm.mesh = mesh
	_stain_mm.instance_count = MAX_STAINS
	_stain_mm.custom_aabb = AABB(Vector3(-80.0, -20.0, -80.0), Vector3(160.0, 40.0, 160.0))
	for i in MAX_STAINS:
		_stain_mm.set_instance_transform(i, _hidden_xform)
		_stain_mm.set_instance_color(i, Color.WHITE)

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _stain_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _make_pool_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var warp := FastNoiseLite.new()
	warp.seed = 313
	warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	warp.frequency = 0.036
	warp.fractal_octaves = 3
	var mottle := FastNoiseLite.new()
	mottle.seed = 719
	mottle.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mottle.frequency = 0.095
	mottle.fractal_octaves = 4
	mottle.fractal_gain = 0.56

	# Subtle satellite droplets around the main organic puddle.
	var drops: Array[Vector3] = [
		Vector3(0.56, 0.36, 0.11),
		Vector3(-0.62, 0.24, 0.09),
		Vector3(0.28, -0.60, 0.10),
		Vector3(-0.34, -0.54, 0.07),
	]

	var center_col := Color(0.11, 0.014, 0.011)
	var body_col := Color(0.24, 0.025, 0.018)
	var rim_col := Color(0.15, 0.028, 0.015)

	for y in size:
		var v := (float(y) + 0.5) / float(size) * 2.0 - 1.0
		for x in size:
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var d := sqrt(u * u + v * v)
			var ang := atan2(v, u)

			var wx := warp.get_noise_2d(float(x), float(y)) * 0.22
			var wy := warp.get_noise_2d(float(x) + 61.3, float(y) + 47.9) * 0.22
			var mn := mottle.get_noise_2d(float(x) + wx * 28.0, float(y) + wy * 28.0) * 0.5 + 0.5

			# Irregular organic lobe radius (stays well inside [-1, 1] so edges vanish).
			var lobe := 0.58 + 0.10 * sin(ang * 3.0 + 0.6) + 0.06 * cos(ang * 5.0 - 1.1) + 0.03 * sin(ang * 7.0 + 2.0)
			lobe += (wx * 0.65 + wy * 0.35) * 0.52 + (mn - 0.5) * 0.18
			var edge_fade := 1.0 - smoothstep(lobe - 0.20, lobe + 0.08, d)
			var border_kill := 1.0 - smoothstep(0.76, 0.96, d)
			var pool_a := edge_fade * border_kill

			# Mottled translucency so grass/dirt peeks slightly through thinner areas.
			var core := 1.0 - smoothstep(0.0, maxf(0.18, lobe * 0.68), d)
			var alpha := pool_a * lerpf(0.68, 0.96, clampf(core * 0.65 + mn * 0.55, 0.0, 1.0))

			# Small spatter droplets outside the main stain.
			for drop in drops:
				var dd := Vector2(u - drop.x, v - drop.y).length()
				var da := (1.0 - smoothstep(drop.z * 0.45, drop.z * 1.15, dd)) * border_kill * 0.78
				if da > alpha:
					alpha = da

			if alpha < 0.004:
				img.set_pixel(x, y, Color(rim_col.r, rim_col.g, rim_col.b, 0.0))
				continue

			var col := rim_col.lerp(body_col, smoothstep(0.10, 0.68, alpha))
			col = col.lerp(center_col, core * lerpf(0.55, 0.95, 1.0 - mn * 0.45))
			var shade := lerpf(0.84, 1.08, mn)
			img.set_pixel(x, y, Color(clampf(col.r * shade, 0.0, 1.0), clampf(col.g * shade, 0.0, 1.0), clampf(col.b * shade, 0.0, 1.0), clampf(alpha, 0.0, 1.0)))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_pool_rough_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var mottle := FastNoiseLite.new()
	mottle.seed = 719
	mottle.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	mottle.frequency = 0.095
	mottle.fractal_octaves = 3
	for y in size:
		var v := (float(y) + 0.5) / float(size) * 2.0 - 1.0
		for x in size:
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var d := sqrt(u * u + v * v)
			var mn := mottle.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			# Wet iron-red core (0.28..0.38), matte soaked feathered rim (0.65..0.82).
			var rim := smoothstep(0.28, 0.72, d)
			var rough := clampf(lerpf(0.32, 0.78, rim) + (mn - 0.5) * 0.08, 0.28, 0.86)
			img.set_pixel(x, y, Color(rough, rough, rough))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _place_stain(at: Vector3, r: float, animate: bool) -> void:
	var idx := _stain_cursor
	_stain_cursor = (_stain_cursor + 1) % MAX_STAINS
	var y := _surface_y(at.x, at.z) + 0.015 + float(idx % 17) * 0.0005
	var basis := _ground_basis(at.x, at.z, randf() * TAU)
	var aspect := randf_range(0.72, 1.18)
	var visual_r := r * 1.18
	var tint := Color(randf_range(0.84, 1.12), randf_range(0.76, 0.98), randf_range(0.72, 0.94), randf_range(0.84, 0.98))
	_stain_mm.set_instance_color(idx, tint)
	if animate and _growing_stains.size() < 180:
		var start_r := visual_r * 0.28
		_stain_mm.set_instance_transform(idx, Transform3D(basis.scaled(Vector3(start_r, 1.0, start_r * aspect)), Vector3(at.x, y, at.z)))
		_growing_stains.append({
			"idx": idx,
			"pos": Vector3(at.x, y, at.z),
			"basis": basis,
			"aspect": aspect,
			"r": visual_r,
			"t": 0.0,
			"dur": randf_range(1.6, 2.5),
		})
	else:
		_stain_mm.set_instance_transform(idx, Transform3D(basis.scaled(Vector3(visual_r, 1.0, visual_r * aspect)), Vector3(at.x, y, at.z)))

func _update_stains(delta: float) -> void:
	for i in range(_growing_stains.size() - 1, -1, -1):
		var g: Dictionary = _growing_stains[i]
		var t: float = float(g["t"]) + delta
		var dur: float = float(g["dur"])
		g["t"] = t
		var u := minf(1.0, t / dur)
		var ease_u := 1.0 - pow(1.0 - u, 2.4)
		var r: float = lerpf(float(g["r"]) * 0.28, float(g["r"]), ease_u)
		var b: Basis = g["basis"]
		var aspect: float = float(g["aspect"])
		var pos: Vector3 = g["pos"]
		var idx: int = int(g["idx"])
		_stain_mm.set_instance_transform(idx, Transform3D(b.scaled(Vector3(r, 1.0, r * aspect)), pos))
		if u >= 1.0:
			_growing_stains.remove_at(i)

# ---------------------------------------------------------------- blood spray
func _build_blood_particles() -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 5
	mesh.rings = 2
	mesh.radius = 1.0
	mesh.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.22
	mat.metallic = 0.0
	mesh.material = mat

	_blood_mm = MultiMesh.new()
	_blood_mm.transform_format = MultiMesh.TRANSFORM_3D
	_blood_mm.use_colors = true
	_blood_mm.mesh = mesh
	_blood_mm.instance_count = MAX_BLOOD_P
	_blood_mm.custom_aabb = AABB(Vector3(-80.0, -20.0, -80.0), Vector3(160.0, 50.0, 160.0))
	for i in MAX_BLOOD_P:
		_blood_mm.set_instance_transform(i, _hidden_xform)
		_blood_mm.set_instance_color(i, Color(0.5, 0.02, 0.02))
		_blood_p.append({"life": 0.0, "max_life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "size": 0.03, "drag": 1.0, "grav": 13.0, "drip": false})

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _blood_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _spawn_blood_spray(at: Vector3, dir: Vector3, n: int, color: Color, v: float, size: float) -> void:
	var spray_dir := (dir + Vector3(0.0, 0.45, 0.0)).normalized()
	# Heavier arterial droplets
	for _i in n:
		var idx := _blood_cursor
		_blood_cursor = (_blood_cursor + 1) % MAX_BLOOD_P
		var p: Dictionary = _blood_p[idx]
		var jitter := Vector3(randf_range(-0.45, 0.45), randf_range(-0.18, 0.55), randf_range(-0.45, 0.45))
		var vel := (spray_dir + jitter).normalized() * v * randf_range(0.55, 1.35)
		p["pos"] = at + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.14), randf_range(-0.08, 0.08))
		p["vel"] = vel
		p["size"] = size * randf_range(0.5, 1.05)
		p["max_life"] = randf_range(0.45, 0.78)
		p["life"] = float(p["max_life"])
		p["drag"] = randf_range(0.5, 1.4)
		p["grav"] = 13.5
		p["drip"] = true
		var shade := color.darkened(randf_range(0.0, 0.35))
		_blood_mm.set_instance_color(idx, shade)
	# Fine hanging arterial mist
	var mist_n := maxi(2, int(float(n) * 0.7))
	for _i in mist_n:
		var idx := _blood_cursor
		_blood_cursor = (_blood_cursor + 1) % MAX_BLOOD_P
		var p: Dictionary = _blood_p[idx]
		var jitter := Vector3(randf_range(-0.85, 0.85), randf_range(-0.15, 0.75), randf_range(-0.85, 0.85))
		var vel := (spray_dir + jitter).normalized() * v * randf_range(0.28, 0.85)
		p["pos"] = at + Vector3(randf_range(-0.12, 0.12), randf_range(-0.08, 0.18), randf_range(-0.12, 0.12))
		p["vel"] = vel
		p["size"] = size * randf_range(0.4, 0.72)
		p["max_life"] = randf_range(0.32, 0.56)
		p["life"] = float(p["max_life"])
		p["drag"] = randf_range(3.2, 5.2)
		p["grav"] = 5.5
		p["drip"] = false
		_blood_mm.set_instance_color(idx, color.lightened(randf_range(0.0, 0.12)))

func _update_blood(delta: float) -> void:
	for i in MAX_BLOOD_P:
		var p: Dictionary = _blood_p[i]
		var life: float = float(p["life"])
		if life <= 0.0:
			continue
		life -= delta
		if life <= 0.0:
			p["life"] = 0.0
			_blood_mm.set_instance_transform(i, _hidden_xform)
			continue
		p["life"] = life
		var vel: Vector3 = p["vel"]
		vel.y -= float(p["grav"]) * delta
		vel *= maxf(0.0, 1.0 - float(p["drag"]) * delta)
		var pos: Vector3 = p["pos"]
		pos += vel * delta
		var gy := _ground_y(pos.x, pos.z) + 0.04
		if pos.y <= gy:
			if bool(p["drip"]) and _drip_cooldown <= 0.0 and randf() < 0.25:
				_drip_cooldown = 0.07
				_place_stain(pos, randf_range(0.10, 0.22), false)
			p["life"] = 0.0
			_blood_mm.set_instance_transform(i, _hidden_xform)
			continue
		p["pos"] = pos
		p["vel"] = vel
		var frac := life / float(p["max_life"])
		var s: float = float(p["size"]) * lerpf(0.45, 1.0, frac)
		var speed := vel.length()
		var stretch := clampf(1.0 + speed * 0.22, 1.0, 2.8) if bool(p["drip"]) else 1.0
		var b := Basis.IDENTITY
		if speed > 0.2 and stretch > 1.05:
			var up_dir := vel / speed
			var ref := Vector3.RIGHT if absf(up_dir.dot(Vector3.UP)) > 0.92 else Vector3.UP
			var right := up_dir.cross(ref).normalized()
			var fwd := right.cross(up_dir).normalized()
			b = Basis(right, up_dir, fwd).scaled(Vector3(s, s * stretch, s))
		else:
			b = Basis.from_scale(Vector3.ONE * s)
		_blood_mm.set_instance_transform(i, Transform3D(b, pos))

# ---------------------------------------------------------------- sparks
func _build_spark_particles() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.0, 1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat

	_spark_mm = MultiMesh.new()
	_spark_mm.transform_format = MultiMesh.TRANSFORM_3D
	_spark_mm.use_colors = true
	_spark_mm.mesh = mesh
	_spark_mm.instance_count = MAX_SPARK_P
	_spark_mm.custom_aabb = AABB(Vector3(-80.0, -20.0, -80.0), Vector3(160.0, 50.0, 160.0))
	for i in MAX_SPARK_P:
		_spark_mm.set_instance_transform(i, _hidden_xform)
		_spark_mm.set_instance_color(i, Color(1.0, 0.9, 0.5))
		_spark_p.append({"life": 0.0, "max_life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "size": 0.02})

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _spark_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _spawn_sparks(at: Vector3, dir: Vector3, n: int, color: Color, v: float, size: float) -> void:
	var total := clampi(n + 3, 4, 16)
	for _i in total:
		var idx := _spark_cursor
		_spark_cursor = (_spark_cursor + 1) % MAX_SPARK_P
		var p: Dictionary = _spark_p[idx]
		var jitter := Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 0.95), randf_range(-1.0, 1.0))
		p["pos"] = at + jitter * 0.04
		p["vel"] = (dir * 0.6 + jitter).normalized() * v * randf_range(0.6, 1.55)
		p["size"] = size * randf_range(0.75, 1.35)
		p["max_life"] = randf_range(0.18, 0.42)
		p["life"] = float(p["max_life"])
		_spark_mm.set_instance_color(idx, color.lightened(randf_range(0.0, 0.35)))

func _update_sparks(delta: float) -> void:
	for i in MAX_SPARK_P:
		var p: Dictionary = _spark_p[i]
		var life: float = float(p["life"])
		if life <= 0.0:
			continue
		life -= delta
		if life <= 0.0:
			p["life"] = 0.0
			_spark_mm.set_instance_transform(i, _hidden_xform)
			continue
		p["life"] = life
		var vel: Vector3 = p["vel"]
		vel.y -= 11.5 * delta
		vel *= maxf(0.0, 1.0 - 1.4 * delta)
		var pos: Vector3 = p["pos"]
		pos += vel * delta
		p["pos"] = pos
		p["vel"] = vel
		var frac := life / float(p["max_life"])
		var s: float = float(p["size"]) * lerpf(0.35, 1.0, frac)
		var speed := vel.length()
		var up_dir := vel / maxf(speed, 0.001)
		var ref := Vector3.RIGHT if absf(up_dir.dot(Vector3.UP)) > 0.92 else Vector3.UP
		var right := up_dir.cross(ref).normalized()
		var fwd := right.cross(up_dir).normalized()
		var streak := clampf(1.5 + speed * 0.85, 1.5, 5.5)
		var b := Basis(right, up_dir, fwd).scaled(Vector3(s, s * streak, s))
		_spark_mm.set_instance_transform(i, Transform3D(b, pos))
		_spark_mm.set_instance_color(i, Color(1.0, lerpf(0.35, 0.95, frac), lerpf(0.08, 0.72, frac)))

# ---------------------------------------------------------------- foot/hoof dust
func _build_dust_particles() -> void:
	_dust_tex = _make_dust_texture()

	var mesh := QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _dust_tex
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	mat.particles_anim_loop = false
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.22
	mesh.material = mat

	_dust_mm = MultiMesh.new()
	_dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	_dust_mm.use_colors = true
	_dust_mm.use_custom_data = true
	_dust_mm.mesh = mesh
	_dust_mm.instance_count = MAX_DUST_P
	_dust_mm.custom_aabb = AABB(Vector3(-80.0, -20.0, -80.0), Vector3(160.0, 40.0, 160.0))
	for i in MAX_DUST_P:
		_dust_mm.set_instance_transform(i, _hidden_xform)
		_dust_mm.set_instance_color(i, Color(0.62, 0.52, 0.38, 0.0))
		_dust_mm.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
		_dust_p.append({"life": 0.0, "max_life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "s0": 0.25, "s1": 1.0, "col": Color(0.62, 0.52, 0.38), "alpha": 0.3, "rot": 0.0, "spin": 0.0})

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _dust_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _make_dust_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var warp := FastNoiseLite.new()
	warp.seed = 409
	warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	warp.frequency = 0.028
	warp.fractal_octaves = 3
	var wisp := FastNoiseLite.new()
	wisp.seed = 907
	wisp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wisp.frequency = 0.048
	wisp.fractal_octaves = 4
	wisp.fractal_gain = 0.54

	# Overlapping soft sub-puffs for an organic billowing silhouette.
	var lobes: Array[Vector3] = [
		Vector3(0.0, 0.04, 0.56),
		Vector3(-0.24, -0.06, 0.42),
		Vector3(0.25, -0.04, 0.40),
		Vector3(-0.08, 0.24, 0.38),
		Vector3(0.14, 0.20, 0.36),
	]

	for y in size:
		var v := (float(y) + 0.5) / float(size) * 2.0 - 1.0
		for x in size:
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var d := sqrt(u * u + v * v)
			var wx := warp.get_noise_2d(float(x), float(y)) * 18.0
			var wy := warp.get_noise_2d(float(x) + 53.7, float(y) + 29.1) * 18.0
			var n := wisp.get_noise_2d(float(x) + wx, float(y) + wy) * 0.5 + 0.5

			var billow := 0.0
			for l in lobes:
				var ld := Vector2(u - l.x, v - l.y).length()
				var lf := 1.0 - smoothstep(0.0, l.z, ld)
				billow = maxf(billow, lf * lf)

			var radial := 1.0 - smoothstep(0.12, 0.94, d)
			var alpha := clampf((billow * 0.72 + radial * 0.34) * lerpf(0.32, 1.16, n) - (1.0 - radial) * 0.22, 0.0, 1.0)
			# Guarantee soft zero alpha before texture border so no quad edge ever appears.
			alpha *= (1.0 - smoothstep(0.66, 0.95, d))

			# Gentle sunlit top / cooler earthy underside for volume without harsh shading.
			var shade := clampf(0.95 - v * 0.13 + (n - 0.5) * 0.16, 0.78, 1.06)
			img.set_pixel(x, y, Color(
				minf(1.0, shade * 1.02),
				minf(1.0, shade * 0.99),
				minf(1.0, shade * 0.92),
				alpha
			))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _emit_foot_dust() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var men_var: Variant = parent.get("men")
	if not (men_var is Array):
		return
	var men: Array = men_var
	for item: Variant in men:
		if not (item is Node3D):
			continue
		var u: Node3D = item
		var st_var: Variant = u.get("state")
		var st: String = str(st_var) if st_var != null else ""
		if st == "dead" or st == "gone":
			continue
		var mv_var: Variant = u.get("moving")
		var mv: float = float(mv_var) if mv_var != null else 0.0
		if mv < 0.42:
			continue
		var mounted_var: Variant = u.get("mounted")
		var mounted: bool = mounted_var is bool and bool(mounted_var)
		var fwd := u.basis.z.normalized()
		if mounted:
			var gallop := mv > 1.0
			var puffs := 2 if gallop else (1 if randf() < 0.72 else 0)
			for _j in puffs:
				var back := -fwd * randf_range(0.35, 1.05) + Vector3(randf_range(-0.42, 0.42), 0.0, randf_range(-0.42, 0.42))
				var at := u.position + back
				at.y = _surface_y(at.x, at.z) + randf_range(0.24, 0.46)
				var vel := -fwd * randf_range(0.4, 1.1) + Vector3(randf_range(-0.35, 0.35), randf_range(0.48, 0.98), randf_range(-0.35, 0.35))
				_spawn_dust(at, vel, randf_range(0.34, 0.54), randf_range(1.10, 1.78 if gallop else 1.32), randf_range(0.95, 1.65), randf_range(0.28, 0.42 if gallop else 0.34))
		else:
			var chance := clampf(mv * 0.24, 0.12, 0.46)
			if randf() < chance:
				var back := -fwd * randf_range(0.08, 0.35) + Vector3(randf_range(-0.22, 0.22), 0.0, randf_range(-0.22, 0.22))
				var at := u.position + back
				at.y = _surface_y(at.x, at.z) + randf_range(0.16, 0.28)
				var vel := -fwd * randf_range(0.15, 0.45) + Vector3(randf_range(-0.22, 0.22), randf_range(0.26, 0.56), randf_range(-0.22, 0.22))
				_spawn_dust(at, vel, randf_range(0.20, 0.34), randf_range(0.62, 1.04), randf_range(0.75, 1.28), randf_range(0.20, 0.31))

func _spawn_dust(at: Vector3, vel: Vector3, s0: float, s1: float, life: float, alpha: float) -> void:
	var idx := _dust_cursor
	_dust_cursor = (_dust_cursor + 1) % MAX_DUST_P
	var p: Dictionary = _dust_p[idx]
	var on_road := _road_dist(at.x, at.z) < 2.35
	var col := Color(0.67, 0.56, 0.41) if on_road else Color(0.56, 0.49, 0.36)
	col = col.lightened(randf_range(-0.07, 0.09))
	p["pos"] = at
	p["vel"] = vel
	p["s0"] = s0
	p["s1"] = s1
	p["max_life"] = life
	p["life"] = life
	p["col"] = col
	p["alpha"] = alpha
	p["rot"] = randf() * TAU
	p["spin"] = randf_range(-0.55, 0.55)

func _update_dust(delta: float) -> void:
	for i in MAX_DUST_P:
		var p: Dictionary = _dust_p[i]
		var life: float = float(p["life"])
		if life <= 0.0:
			continue
		life -= delta
		if life <= 0.0:
			p["life"] = 0.0
			_dust_mm.set_instance_transform(i, _hidden_xform)
			continue
		p["life"] = life
		var vel: Vector3 = p["vel"]
		vel *= maxf(0.0, 1.0 - 1.65 * delta)
		vel.y += 0.12 * delta
		var pos: Vector3 = p["pos"]
		pos += vel * delta
		p["pos"] = pos
		p["vel"] = vel
		var u := 1.0 - life / float(p["max_life"])
		var s := lerpf(float(p["s0"]), float(p["s1"]), 1.0 - pow(1.0 - u, 2.2))
		var fade := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.32, 1.0, u))
		var col: Color = p["col"]
		var rot := float(p["rot"]) + float(p["spin"]) * u
		_dust_mm.set_instance_color(i, Color(col.r, col.g, col.b, float(p["alpha"]) * fade))
		_dust_mm.set_instance_custom_data(i, Color(rot, 0.0, 0.0, 0.0))
		_dust_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s * 1.18, s * 0.86, 1.0)), pos))

# ---------------------------------------------------------------- helpers
func _ground_y(x: float, z: float) -> float:
	if World.hills == null:
		return 0.0
	return World.ground(x, z)

func _road_dist(x: float, z: float) -> float:
	var rx := World.road_x(z)
	var dslope := 9.0 * 0.055 * cos(z * 0.055)
	return absf(x - rx) / sqrt(1.0 + dslope * dslope)

func _surface_y(x: float, z: float) -> float:
	var y := _ground_y(x, z)
	# Match World._build_road_ribbon() positive lifts so stains stay flush on the road too.
	var rd := _road_dist(x, z)
	if rd < 2.35:
		var lift := 0.0
		if rd < 0.82:
			lift = lerpf(0.06, 0.025, rd / 0.82)
		elif rd < 1.65:
			lift = lerpf(0.025, 0.05, (rd - 0.82) / 0.83)
		else:
			lift = maxf(0.0, lerpf(0.05, -0.02, (rd - 1.65) / 0.70))
		y += lift
	return y

func _ground_basis(x: float, z: float, yaw: float) -> Basis:
	var eps := 0.35
	var hx := _ground_y(x + eps, z) - _ground_y(x - eps, z)
	var hz := _ground_y(x, z + eps) - _ground_y(x, z - eps)
	var up := Vector3(-hx, 2.0 * eps, -hz).normalized()
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var fwd := right.cross(up).normalized()
	right = up.cross(fwd).normalized()
	return Basis(right, up, fwd)
