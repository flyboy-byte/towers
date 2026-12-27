class_name Fx
extends Node3D
# Blood pools, arterial spray, steel sparks, dust under feet/hooves, and battle sound.

const MAX_STAINS := 900
const MAX_BLOOD_P := 450
const MAX_SPARK_P := 180
const MAX_DUST_P := 320
const MAX_SMOKE_P := 140

var snd: Sound
var _rng := RandomNumberGenerator.new() # looks-only randomness; never touches global RNG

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

var _smoke_mm: MultiMesh
var _smoke_p: Array[Dictionary] = []
var _smoke_cursor := 0
var _fx_accum := 0.0
var _fx_clock := 0.0

var _net_foot_mesh: ArrayMesh
var _net_horse_mesh: ArrayMesh
var _net_fly_mesh: ArrayMesh
var _net_mat: StandardMaterial3D
var _firepot_mesh: ArrayMesh
var _arrow_mesh: ArrayMesh
var _bolt_mesh: ArrayMesh
var _ballista_bolt_mesh: ArrayMesh
var _proj_mat: ShaderMaterial
var _flame_tex: ImageTexture
var _scorch_tex: ImageTexture
var _scorch_mat: StandardMaterial3D
var _flame_mat: StandardMaterial3D
var _bandage_mesh: ArrayMesh
var _net_wrapped := {}     # man -> [raw_node, visual_node]
var _fire_wrapped := {}    # raw_flames_node -> [visual_node, pos, smoke_t, ember_t]
var _bandaged := {}        # man -> bandage_node
var _proj_done := {}       # projectile instance_id -> true
var _fire_lights: Array[OmniLight3D] = []

var _drip_cooldown := 0.0
var _hidden_xform := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))
var _dust_tex: ImageTexture
var _pool_tex: ImageTexture
var _pool_rough_tex: ImageTexture

func _ready() -> void:
	_rng.seed = 0x51F0E7
	snd = Sound.new()
	add_child(snd)
	_build_stains()
	_build_blood_particles()
	_build_spark_particles()
	_build_dust_particles()
	_build_smoke_particles()
	_build_fire_lights()

func _process(delta: float) -> void:
	var step := minf(delta, 0.05)
	var parent := get_parent()
	if parent != null:
		var sp_var: Variant = parent.get("speed")
		if sp_var is float or sp_var is int:
			step *= clampf(float(sp_var), 0.0, 4.0)
	var visual_dt := minf(delta, 0.05)
	_fx_clock += visual_dt
	_sync_world_fx(visual_dt)
	if step <= 0.0:
		return
	_drip_cooldown = maxf(0.0, _drip_cooldown - step)
	_update_loose(step)
	_update_stains(step)
	_update_blood(step)
	_update_sparks(step)
	_update_dust(step)
	_update_smoke(step)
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
	mat.metallic_specular = 0.12        # more and a pool facing the sun turns white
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
		if mv < 0.42 and st != "flee":
			continue
		var mounted_var: Variant = u.get("mounted")
		var mounted: bool = mounted_var is bool and bool(mounted_var)
		var fwd := u.basis.z.normalized()
		if mounted:
			var gallop := mv > 1.0 or st == "flee"
			var puffs := 2 if gallop else (1 if _rng.randf() < 0.72 else 0)
			for _j in puffs:
				var back := -fwd * _rng.randf_range(0.35, 1.05) + Vector3(_rng.randf_range(-0.42, 0.42), 0.0, _rng.randf_range(-0.42, 0.42))
				var at := u.position + back
				at.y = _surface_y(at.x, at.z) + _rng.randf_range(0.24, 0.46)
				var vel := -fwd * _rng.randf_range(0.4, 1.1) + Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.48, 0.98), _rng.randf_range(-0.35, 0.35))
				_spawn_dust(at, vel, _rng.randf_range(0.34, 0.54), _rng.randf_range(1.10, 1.78 if gallop else 1.32), _rng.randf_range(0.95, 1.65), _rng.randf_range(0.28, 0.42 if gallop else 0.34))
		elif st == "flee":
			var back := -fwd * _rng.randf_range(0.15, 0.55) + Vector3(_rng.randf_range(-0.28, 0.28), 0.0, _rng.randf_range(-0.28, 0.28))
			var at := u.position + back
			at.y = _surface_y(at.x, at.z) + _rng.randf_range(0.14, 0.30)
			var vel := -fwd * _rng.randf_range(0.3, 0.9) + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.38, 0.72), _rng.randf_range(-0.25, 0.25))
			_spawn_dust(at, vel, _rng.randf_range(0.24, 0.40), _rng.randf_range(0.9, 1.45), _rng.randf_range(0.85, 1.35), _rng.randf_range(0.28, 0.40))
		else:
			var chance := clampf(mv * 0.24, 0.12, 0.46)
			if _rng.randf() < chance:
				var back := -fwd * _rng.randf_range(0.08, 0.35) + Vector3(_rng.randf_range(-0.22, 0.22), 0.0, _rng.randf_range(-0.22, 0.22))
				var at := u.position + back
				at.y = _surface_y(at.x, at.z) + _rng.randf_range(0.16, 0.28)
				var vel := -fwd * _rng.randf_range(0.15, 0.45) + Vector3(_rng.randf_range(-0.22, 0.22), _rng.randf_range(0.26, 0.56), _rng.randf_range(-0.22, 0.22))
				_spawn_dust(at, vel, _rng.randf_range(0.20, 0.34), _rng.randf_range(0.62, 1.04), _rng.randf_range(0.75, 1.28), _rng.randf_range(0.20, 0.31))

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

# ---------------------------------------------------------------- smoke & fire lights
func _build_smoke_particles() -> void:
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
	mesh.material = mat

	_smoke_mm = MultiMesh.new()
	_smoke_mm.transform_format = MultiMesh.TRANSFORM_3D
	_smoke_mm.use_colors = true
	_smoke_mm.use_custom_data = true
	_smoke_mm.mesh = mesh
	_smoke_mm.instance_count = MAX_SMOKE_P
	_smoke_mm.custom_aabb = AABB(Vector3(-80.0, -20.0, -80.0), Vector3(160.0, 50.0, 160.0))
	for i in MAX_SMOKE_P:
		_smoke_mm.set_instance_transform(i, _hidden_xform)
		_smoke_mm.set_instance_color(i, Color(0.14, 0.12, 0.10, 0.0))
		_smoke_mm.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
		_smoke_p.append({"life": 0.0, "max_life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "s0": 0.3, "s1": 1.4, "col": Color(0.14, 0.12, 0.10), "alpha": 0.45, "rot": 0.0, "spin": 0.0})

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _smoke_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _spawn_smoke(at: Vector3, vel: Vector3, s0: float, s1: float, life: float, alpha: float, col: Color) -> void:
	var idx := _smoke_cursor
	_smoke_cursor = (_smoke_cursor + 1) % MAX_SMOKE_P
	var p: Dictionary = _smoke_p[idx]
	p["pos"] = at
	p["vel"] = vel
	p["s0"] = s0
	p["s1"] = s1
	p["max_life"] = life
	p["life"] = life
	p["col"] = col
	p["alpha"] = alpha
	p["rot"] = _rng.randf() * TAU
	p["spin"] = _rng.randf_range(-0.7, 0.7)

func _update_smoke(delta: float) -> void:
	for i in MAX_SMOKE_P:
		var p: Dictionary = _smoke_p[i]
		var life: float = float(p["life"])
		if life <= 0.0:
			continue
		life -= delta
		if life <= 0.0:
			p["life"] = 0.0
			_smoke_mm.set_instance_transform(i, _hidden_xform)
			continue
		p["life"] = life
		var vel: Vector3 = p["vel"]
		vel *= maxf(0.0, 1.0 - 0.5 * delta)
		vel.y += 0.25 * delta
		vel.x += 0.18 * delta
		var pos: Vector3 = p["pos"] + vel * delta
		p["pos"] = pos
		p["vel"] = vel
		var u := 1.0 - life / float(p["max_life"])
		var s := lerpf(float(p["s0"]), float(p["s1"]), 1.0 - pow(1.0 - u, 1.8))
		var fade := smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.35, 1.0, u))
		var col: Color = p["col"]
		var rot := float(p["rot"]) + float(p["spin"]) * u
		_smoke_mm.set_instance_color(i, Color(col.r, col.g, col.b, float(p["alpha"]) * fade))
		_smoke_mm.set_instance_custom_data(i, Color(rot, 0.0, 0.0, 0.0))
		_smoke_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, 1.0)), pos))

func _spawn_ember(at: Vector3) -> void:
	var idx := _spark_cursor
	_spark_cursor = (_spark_cursor + 1) % MAX_SPARK_P
	var p: Dictionary = _spark_p[idx]
	p["pos"] = at
	p["vel"] = Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(2.2, 4.4), _rng.randf_range(-0.7, 0.7))
	p["size"] = _rng.randf_range(0.025, 0.05)
	p["max_life"] = _rng.randf_range(0.55, 1.15)
	p["life"] = float(p["max_life"])
	_spark_mm.set_instance_color(idx, Color(1.0, _rng.randf_range(0.45, 0.85), 0.12))

func _build_fire_lights() -> void:
	for _i in 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.48, 0.14)
		l.light_energy = 0.0
		l.omni_range = 6.5
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_fire_lights.append(l)

# ---------------------------------------------------------------- world visual upgrades (read-only over rules)
func _sync_world_fx(dt: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var tricks_var: Variant = parent.get("tricks")
	if tricks_var != null:
		_sync_nets(tricks_var)
		_sync_fires(tricks_var, dt)
	var combat_var: Variant = parent.get("combat")
	if combat_var != null:
		_sync_projectiles(combat_var, dt)
	var care_var: Variant = parent.get("care")
	if care_var != null:
		_sync_care(care_var)

# ---- 1) draped weighted rope nets (foot, horse, thrown)
func _ensure_net_assets() -> void:
	if _net_mat != null:
		return
	_net_mat = StandardMaterial3D.new()
	_net_mat.vertex_color_use_as_albedo = true
	_net_mat.roughness = 0.92
	_net_mat.metallic = 0.05
	_net_foot_mesh = Figure.made("fx_net_foot", _build_foot_net_mesh)
	_net_horse_mesh = Figure.made("fx_net_horse", _build_horse_net_mesh)
	_net_fly_mesh = Figure.made("fx_net_fly", _build_fly_net_mesh)

static func _add_cord(s: Figure.Sculpt, a: Vector3, b: Vector3, r: float, col: Color, sides := 4) -> void:
	var mid := a.lerp(b, 0.5)
	s.tube([[a, r, r], [mid, r * 0.95, r * 0.95], [b, r, r]], col, Figure.CLOTH, sides, 0.0, TAU, 0)

static func _build_foot_net_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	# Gritty wet medieval hemp rope draped closely over shoulders/body (no stiff floating dome)
	var rope := Color(0.32, 0.23, 0.14)
	var rope_dark := Color(0.18, 0.12, 0.07)
	var lead := Color(0.18, 0.19, 0.21)
	var rows := [
		[1.56, 0.18, 0.16],
		[1.40, 0.28, 0.22],
		[1.18, 0.31, 0.24],
		[0.92, 0.28, 0.22],
		[0.64, 0.25, 0.20],
		[0.34, 0.28, 0.22],
		[0.08, 0.33, 0.26],
	]
	var cols := 12
	var pt := func(ri: int, ci: float) -> Vector3:
		var ang := ci * TAU / float(cols)
		var row: Array = rows[ri]
		var sag := 0.022 * sin(ang * 3.0 + float(ri) * 0.9)
		return Vector3(sin(ang) * (float(row[1]) + sag), float(row[0]) - absf(sin(ang * 2.0)) * 0.022, cos(ang) * (float(row[2]) + sag))
	for ri in rows.size() - 1:
		var shift := 0.5 * (ri % 2)
		for ci in cols:
			var p: Vector3 = pt.call(ri, float(ci) + shift)
			var p_l: Vector3 = pt.call(ri + 1, float(ci) + shift - 0.5)
			var p_r: Vector3 = pt.call(ri + 1, float(ci) + shift + 0.5)
			_add_cord(s, p, p_l, 0.011, rope if (ri + ci) % 2 == 0 else rope_dark, 4)
			_add_cord(s, p, p_r, 0.011, rope_dark if (ri + ci) % 2 == 0 else rope, 4)
			if ri > 0:
				s.block(p, Vector3(0.028, 0.026, 0.028), rope_dark, Figure.CLOTH)
	var top := Vector3(0.0, 1.62, 0.0)
	for ci in 6:
		_add_cord(s, top, pt.call(0, float(ci) * 2.0), 0.012, rope_dark, 4)
	var last_i := rows.size() - 1
	for ci in cols:
		var a: Vector3 = pt.call(last_i, float(ci))
		var b: Vector3 = pt.call(last_i, float(ci + 1))
		_add_cord(s, a, b, 0.018, rope_dark, 5)
		s.block(a + Vector3(0.0, -0.022, 0.0), Vector3(0.048, 0.058, 0.048), lead, Figure.STEEL)

static func _build_horse_net_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	var rope := Color(0.32, 0.23, 0.14)
	var rope_dark := Color(0.18, 0.12, 0.07)
	var lead := Color(0.18, 0.19, 0.21)
	var rows := [
		[2.02, 0.28, 0.36],
		[1.76, 0.42, 0.60],
		[1.42, 0.46, 0.88],
		[1.06, 0.44, 0.96],
		[0.68, 0.42, 0.90],
		[0.34, 0.45, 0.82],
	]
	var cols := 14
	var pt := func(ri: int, ci: float) -> Vector3:
		var ang := ci * TAU / float(cols)
		var row: Array = rows[ri]
		var sag := 0.025 * sin(ang * 3.0 + float(ri) * 0.7)
		return Vector3(sin(ang) * (float(row[1]) + sag), float(row[0]) - 0.03 * cos(ang * 2.0), cos(ang) * (float(row[2]) + sag))
	for ri in rows.size() - 1:
		var shift := 0.5 * (ri % 2)
		for ci in cols:
			var p: Vector3 = pt.call(ri, float(ci) + shift)
			_add_cord(s, p, pt.call(ri + 1, float(ci) + shift - 0.5), 0.014, rope, 4)
			_add_cord(s, p, pt.call(ri + 1, float(ci) + shift + 0.5), 0.014, rope_dark, 4)
			if ri > 0 and ci % 2 == 0:
				s.block(p, Vector3(0.036, 0.032, 0.036), rope_dark, Figure.CLOTH)
	var last_i := rows.size() - 1
	for ci in cols:
		var a: Vector3 = pt.call(last_i, float(ci))
		var b: Vector3 = pt.call(last_i, float(ci + 1))
		_add_cord(s, a, b, 0.021, rope_dark, 5)
		if ci % 2 == 0:
			s.block(a + Vector3(0.0, -0.026, 0.0), Vector3(0.056, 0.064, 0.056), lead, Figure.STEEL)

static func _build_fly_net_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	var rope := Color(0.36, 0.26, 0.16)
	var rope_dark := Color(0.20, 0.14, 0.08)
	var lead := Color(0.18, 0.19, 0.21)
	var rads := [0.18, 0.42, 0.68, 0.90]
	var cols := 12
	var pt := func(ri: int, ci: float) -> Vector3:
		var ang := ci * TAU / float(cols)
		var r: float = rads[ri]
		return Vector3(sin(ang) * r, -r * r * 0.32 + 0.12, cos(ang) * r)
	for ri in rads.size() - 1:
		var shift := 0.5 * (ri % 2)
		for ci in cols:
			var p: Vector3 = pt.call(ri, float(ci) + shift)
			_add_cord(s, p, pt.call(ri + 1, float(ci) + shift - 0.5), 0.012, rope, 4)
			_add_cord(s, p, pt.call(ri + 1, float(ci) + shift + 0.5), 0.012, rope_dark, 4)
	for ci in cols:
		var a: Vector3 = pt.call(rads.size() - 1, float(ci))
		var b: Vector3 = pt.call(rads.size() - 1, float(ci + 1))
		_add_cord(s, a, b, 0.018, rope_dark, 5)
		if ci % 2 == 0:
			s.block(a, Vector3(0.048, 0.048, 0.048), lead, Figure.STEEL)

func _sync_nets(tricks: Variant) -> void:
	var netted_var: Variant = tricks.get("netted")
	if not (netted_var is Dictionary):
		return
	var netted: Dictionary = netted_var
	for v: Variant in _net_wrapped.keys():
		if not netted.has(v) or not is_instance_valid(v):
			_net_wrapped.erase(v)
	if netted.is_empty():
		return
	_ensure_net_assets()
	for v: Variant in netted:
		if not is_instance_valid(v):
			continue
		var entry: Array = netted[v]
		if entry.size() < 2 or not is_instance_valid(entry[1]):
			continue
		var raw: Node3D = entry[1]
		var rec: Variant = _net_wrapped.get(v)
		if rec == null or rec[0] != raw:
			for c: Node in raw.get_children():
				if c is Node3D:
					(c as Node3D).visible = false
			var vis := MeshInstance3D.new()
			var is_m: bool = bool(v.get("mounted"))
			vis.mesh = _net_horse_mesh if is_m else _net_foot_mesh
			vis.material_override = _net_mat
			vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			raw.add_child(vis)
			_net_wrapped[v] = [raw, vis]
			rec = _net_wrapped[v]
		var net_vis: Node3D = rec[1]
		var phase := float(int(v.get("number"))) * 1.7
		var tug := sin(_fx_clock * 7.5 + phase)
		net_vis.rotation = Vector3(tug * 0.04, tug * 0.06, cos(_fx_clock * 6.0 + phase) * 0.04)
		net_vis.scale = Vector3(1.0 + tug * 0.03, 1.0 - tug * 0.02, 1.0 + cos(_fx_clock * 5.0 + phase) * 0.03)

# ---- 2) realistic burning ground (scorch decal, cross-quad flames, smoke, embers, light)
func _ensure_fire_assets() -> void:
	if _flame_tex != null:
		return
	_flame_tex = _make_flame_texture()
	_scorch_tex = _make_scorch_texture()
	_scorch_mat = StandardMaterial3D.new()
	_scorch_mat.albedo_texture = _scorch_tex
	_scorch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scorch_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_scorch_mat.roughness = 0.94
	_scorch_mat.emission_enabled = false
	_scorch_mat.cull_mode = BaseMaterial3D.CULL_BACK

	_flame_mat = StandardMaterial3D.new()
	_flame_mat.albedo_texture = _flame_tex
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

func _make_scorch_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 211
	noise.frequency = 0.055
	noise.fractal_octaves = 3
	for y in size:
		var v := (float(y) + 0.5) / float(size) * 2.0 - 1.0
		for x in size:
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var d := sqrt(u * u + v * v)
			var n := noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var edge := 0.78 + (n - 0.5) * 0.28
			var alpha := (1.0 - smoothstep(edge - 0.26, edge, d)) * (1.0 - smoothstep(0.84, 0.98, d))
			if alpha < 0.01:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var hot := (1.0 - smoothstep(0.0, 0.52, d)) * smoothstep(0.38, 0.88, n)
			var col := Color(0.03, 0.02, 0.015).lerp(Color(0.95, 0.28, 0.03), hot * 0.85)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha * 0.95))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_flame_texture() -> ImageTexture:
	var w := 64
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 503
	noise.frequency = 0.09
	noise.fractal_octaves = 3
	for y in h:
		var vy := 1.0 - float(y) / float(h - 1)
		for x in w:
			var ux := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var n := noise.get_noise_2d(float(x) * 1.1, float(y) * 0.8) * 0.5 + 0.5
			var sway := (n - 0.5) * 0.42 * vy
			var width := (1.0 - pow(vy, 1.35)) * (0.72 + n * 0.28)
			var dx := absf(ux - sway)
			var shape := 1.0 - smoothstep(width * 0.25, maxf(0.04, width), dx)
			var bottom_fade := smoothstep(0.0, 0.14, vy)
			var top_fade := 1.0 - smoothstep(0.55, 0.98, vy)
			var alpha := clampf(shape * bottom_fade * top_fade * (0.75 + n * 0.45), 0.0, 1.0)
			if alpha < 0.01:
				img.set_pixel(x, y, Color(1, 0.3, 0, 0))
				continue
			var core := (1.0 - smoothstep(0.0, maxf(0.05, width * 0.52), dx)) * (1.0 - smoothstep(0.08, 0.65, vy))
			var col := Color(0.86, 0.16, 0.02).lerp(Color(1.0, 0.55, 0.08), smoothstep(0.15, 0.65, alpha))
			col = col.lerp(Color(1.0, 0.94, 0.56), core * 0.92)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_fire_node(pos: Vector3) -> Node3D:
	_ensure_fire_assets()
	var root := Node3D.new()
	var decal := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.8, 3.8)
	decal.mesh = pm
	decal.material_override = _scorch_mat
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	decal.basis = _ground_basis(pos.x, pos.z, _rng.randf() * TAU)
	decal.position = Vector3(0.0, 0.035, 0.0)
	root.add_child(decal)
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	qm.center_offset = Vector3(0.0, 0.5, 0.0)
	for i in 12:
		var ang := i * 2.39996 + _rng.randf_range(-0.18, 0.18)
		var r := 1.55 * sqrt((float(i) + 0.35) / 12.0)
		var h := lerpf(1.25, 0.72, r / 1.6) * _rng.randf_range(0.85, 1.18)
		var wd := lerpf(1.15, 0.72, r / 1.6) * _rng.randf_range(0.85, 1.18)
		var cluster := Node3D.new()
		cluster.position = Vector3(cos(ang) * r, -0.02, sin(ang) * r)
		cluster.rotation.y = _rng.randf() * TAU
		cluster.set_meta("base_s", Vector3(wd, h, wd))
		cluster.set_meta("phase", _rng.randf() * TAU)
		for k in 2:
			var card := MeshInstance3D.new()
			card.mesh = qm
			card.material_override = _flame_mat
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			card.rotation.y = float(k) * (PI * 0.5)
			cluster.add_child(card)
		root.add_child(cluster)
	return root

func _sync_fires(tricks: Variant, dt: float) -> void:
	var fires_var: Variant = tricks.get("fires")
	if not (fires_var is Array):
		return
	var fires: Array = fires_var
	var live := {}
	for f: Array in fires:
		if f.size() >= 4 and is_instance_valid(f[3]):
			live[f[3]] = true
	for raw: Variant in _fire_wrapped.keys():
		if not live.has(raw) or not is_instance_valid(raw):
			_fire_wrapped.erase(raw)
	for i in _fire_lights.size():
		_fire_lights[i].visible = false
	for fi in fires.size():
		var f: Array = fires[fi]
		if f.size() < 4 or not is_instance_valid(f[3]):
			continue
		var raw: Node3D = f[3]
		var pos: Vector3 = f[0]
		if not _fire_wrapped.has(raw):
			for c: Node in raw.get_children():
				if c is Node3D:
					(c as Node3D).visible = false
			var vis := _build_fire_node(pos)
			raw.add_child(vis)
			_fire_wrapped[raw] = [vis, pos, 0.0, 0.0]
		var rec: Array = _fire_wrapped[raw]
		var vis: Node3D = rec[0]
		for ci in range(1, vis.get_child_count()):
			var cluster: Node3D = vis.get_child(ci)
			var bs: Vector3 = cluster.get_meta("base_s", Vector3.ONE)
			var ph: float = float(cluster.get_meta("phase", 0.0))
			var lick := 0.80 + 0.30 * absf(sin(_fx_clock * 7.8 + ph)) + 0.14 * sin(_fx_clock * 15.3 + ph * 1.7)
			var lean := sin(_fx_clock * 5.2 + ph) * 0.11
			cluster.scale = Vector3(bs.x * (0.94 + 0.12 * sin(_fx_clock * 6.3 + ph)), bs.y * lick, bs.z)
			cluster.rotation.x = lean
			cluster.rotation.z = cos(_fx_clock * 4.7 + ph) * 0.08
		if fi < _fire_lights.size():
			var l := _fire_lights[fi]
			l.visible = true
			l.position = pos + Vector3(0.0, 1.35, 0.0)
			l.light_energy = 1.9 + sin(_fx_clock * 12.0 + float(fi) * 2.1) * 0.45
		rec[2] = float(rec[2]) + dt
		rec[3] = float(rec[3]) + dt
		if float(rec[2]) >= 0.14:
			rec[2] = 0.0
			var sx := pos.x + _rng.randf_range(-1.1, 1.1)
			var sz := pos.z + _rng.randf_range(-1.1, 1.1)
			var col := Color(0.14, 0.12, 0.10).lightened(_rng.randf_range(0.0, 0.12))
			_spawn_smoke(Vector3(sx, pos.y + 0.55, sz), Vector3(_rng.randf_range(-0.2, 0.3), _rng.randf_range(1.1, 1.8), _rng.randf_range(-0.2, 0.2)), 0.48, 1.75, _rng.randf_range(1.6, 2.5), 0.56, col)
		if float(rec[3]) >= 0.08:
			rec[3] = 0.0
			_spawn_ember(pos + Vector3(_rng.randf_range(-1.2, 1.2), 0.35, _rng.randf_range(-1.2, 1.2)))

# ---- 3) crisp medieval arrows, bolts, flying firepot, flying net
func _ensure_projectile_assets() -> void:
	if _arrow_mesh != null:
		return
	_proj_mat = Figure.skin_material()
	_arrow_mesh = Figure.made("fx_arrow", _build_arrow_mesh)
	_bolt_mesh = Figure.made("fx_bolt", _build_bolt_mesh)
	_ballista_bolt_mesh = Figure.made("fx_ballista_bolt", _build_ballista_bolt_mesh)
	_firepot_mesh = Figure.made("fx_firepot", _build_firepot_mesh)
	_ensure_net_assets()

static func _build_arrow_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	# Nose points along -Z (matches look_at_from_position)
	s.tube([[Vector3(0, 0, 0.36), 0.014, 0.014], [Vector3(0, 0, -0.34), 0.014, 0.014]], Color(0.46, 0.32, 0.17), Figure.HIDE, 5)
	s.tube([[Vector3(0, 0, -0.33), 0.014, 0.014], [Vector3(0, 0, -0.39), 0.032, 0.012], [Vector3(0, 0, -0.50), 0.002, 0.002]], Color(0.76, 0.80, 0.86), Figure.STEEL, 4)
	var feather := Color(0.92, 0.89, 0.82)
	for i in 3:
		var ang := i * TAU / 3.0
		var out := Vector3(cos(ang), sin(ang), 0.0)
		var norm := Vector3(-sin(ang), cos(ang), 0.0)
		s.flat([Vector3(0, 0, 0.35), Vector3(0, 0, 0.18), out * 0.068 + Vector3(0, 0, 0.30), out * 0.056 + Vector3(0, 0, 0.36)], norm, feather, Figure.CLOTH)
		s.flat([Vector3(0, 0, 0.35), Vector3(0, 0, 0.18), out * 0.068 + Vector3(0, 0, 0.30), out * 0.056 + Vector3(0, 0, 0.36)], -norm, feather.darkened(0.08), Figure.CLOTH)

static func _build_bolt_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3(0, 0, 0.24), 0.015, 0.015], [Vector3(0, 0, -0.22), 0.015, 0.015]], Color(0.32, 0.22, 0.12), Figure.HIDE, 5)
	s.tube([[Vector3(0, 0, -0.21), 0.02, 0.02], [Vector3(0, 0, -0.27), 0.04, 0.02], [Vector3(0, 0, -0.37), 0.002, 0.002]], Color(0.76, 0.80, 0.86), Figure.STEEL, 4)
	var vane := Color(0.86, 0.80, 0.66)
	for x: float in [-1.0, 1.0]:
		s.flat([Vector3(0, 0, 0.23), Vector3(0, 0, 0.10), Vector3(x * 0.06, 0, 0.22)], Vector3(0, 1, 0), vane, Figure.HIDE)
		s.flat([Vector3(0, 0, 0.23), Vector3(0, 0, 0.10), Vector3(x * 0.06, 0, 0.22)], Vector3(0, -1, 0), vane, Figure.HIDE)

static func _build_ballista_bolt_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3(0, 0, 0.82), 0.032, 0.032], [Vector3(0, 0, -0.68), 0.030, 0.030]], Color(0.46, 0.31, 0.16), Figure.HIDE, 6)
	s.tube([[Vector3(0, 0, -0.66), 0.045, 0.045], [Vector3(0, 0, -0.76), 0.085, 0.038], [Vector3(0, 0, -0.98), 0.003, 0.003]], Color(0.78, 0.82, 0.88), Figure.STEEL, 4)
	var vane := Color(0.88, 0.82, 0.72)
	for i in 3:
		var ang := i * TAU / 3.0
		var out := Vector3(cos(ang), sin(ang), 0.0)
		var norm := Vector3(-sin(ang), cos(ang), 0.0)
		s.flat([Vector3(0, 0, 0.80), Vector3(0, 0, 0.45), out * 0.12 + Vector3(0, 0, 0.76)], norm, vane, Figure.CLOTH)
		s.flat([Vector3(0, 0, 0.80), Vector3(0, 0, 0.45), out * 0.12 + Vector3(0, 0, 0.76)], -norm, vane, Figure.CLOTH)

static func _build_firepot_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	var clay := Color(0.62, 0.40, 0.22)
	var band := Color(0.24, 0.15, 0.09)
	s.lathe([[-0.14, 0.05, 0.05], [-0.08, 0.13, 0.13], [0.02, 0.155, 0.155], [0.10, 0.11, 0.11], [0.15, 0.065, 0.065], [0.18, 0.075, 0.075]], clay, Figure.HIDE, 10)
	s.lathe([[-0.01, 0.16, 0.16], [0.03, 0.158, 0.158]], band, Figure.HIDE, 10, 0.0, TAU, 0)
	s.tube([[Vector3(0, 0.17, 0), 0.05, 0.05], [Vector3(0.02, 0.28, 0.04), 0.08, 0.07], [Vector3(-0.01, 0.40, 0.10), 0.03, 0.03], [Vector3(0, 0.48, 0.14), 0.004, 0.004]], Color(1.0, 0.48, 0.06), Vector3(0, 0.2, 0), 7)

func _sync_projectiles(combat: Variant, dt: float) -> void:
	var arrows_var: Variant = combat.get("arrows")
	if not (arrows_var is Array):
		return
	var arrows: Array = arrows_var
	if arrows.is_empty():
		_proj_done.clear()
		return
	_ensure_projectile_assets()
	_fx_accum += dt
	var emit_trail := _fx_accum >= 0.05
	if emit_trail:
		_fx_accum = 0.0
	for a: Array in arrows:
		if a.size() < 8 or not is_instance_valid(a[0]):
			continue
		var node: MeshInstance3D = a[0]
		var shooter: Variant = a[7]
		var kind := str(shooter.get("kind")) if is_instance_valid(shooter) else ""
		var id := node.get_instance_id()
		if not _proj_done.has(id):
			_proj_done[id] = true
			match kind:
				"firepot":
					node.mesh = _firepot_mesh
					node.material_override = _proj_mat
				"netman":
					node.mesh = _net_fly_mesh
					node.material_override = _net_mat
				"crossbow":
					node.mesh = _bolt_mesh
					node.material_override = _proj_mat
				"ballista":
					node.mesh = _ballista_bolt_mesh
					node.material_override = _proj_mat
				"archer":
					node.mesh = _arrow_mesh
					node.material_override = _proj_mat
		if kind == "firepot" and node.visible and emit_trail:
			_spawn_ember(node.position + Vector3(0, 0.16, 0))
			_spawn_smoke(node.position + Vector3(0, 0.14, 0), Vector3(_rng.randf_range(-0.15, 0.15), 0.7, _rng.randf_range(-0.15, 0.15)), 0.16, 0.52, 0.75, 0.36, Color(0.18, 0.14, 0.12))

# ---- 4) white linen bandages & crimson wound wraps for hurt/resting men
func _ensure_bandage_assets() -> void:
	if _bandage_mesh != null:
		return
	_bandage_mesh = Figure.made("fx_bandage", _build_bandage_mesh)

static func _build_bandage_mesh(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	var linen := Color(0.92, 0.89, 0.82)
	var blood := Color(0.56, 0.05, 0.04)
	s.lathe([[0.06, 0.195, 0.152], [0.22, 0.192, 0.148], [0.30, 0.198, 0.154]], linen, Figure.CLOTH, 12, 0.0, TAU, 0)
	s.tube([[Vector3(-0.13, 0.54, 0.11), 0.042, 0.018], [Vector3(0.0, 0.30, 0.165), 0.048, 0.018], [Vector3(0.14, 0.08, 0.14), 0.042, 0.018]], linen, Figure.CLOTH, 6)
	s.block(Vector3(0.02, 0.18, 0.158), Vector3(0.14, 0.12, 0.02), blood, Figure.CLOTH)

func _sync_care(care: Variant) -> void:
	var rest_var: Variant = care.get("rest")
	if not (rest_var is Dictionary):
		return
	var rest: Dictionary = rest_var
	if rest.is_empty():
		return
	_ensure_bandage_assets()
	for u: Variant in _bandaged.keys():
		if not is_instance_valid(u):
			_bandaged.erase(u)
	for u: Variant in rest:
		if not is_instance_valid(u) or _bandaged.has(u):
			continue
		var torso: Variant = u.get("torso")
		if torso is Node3D and is_instance_valid(torso):
			var b := MeshInstance3D.new()
			b.mesh = _bandage_mesh
			b.material_override = Figure.skin_material()
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(torso as Node3D).add_child(b)
			_bandaged[u] = b
