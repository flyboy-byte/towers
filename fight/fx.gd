class_name Fx
extends Node3D
# Blood, sparks, dust, smoke and fire, and the battle's sound.
# The battle throws the same dice as this does (see luck.gd), so the throws here stay as many and in the same order whatever
# is made of them. What only looks need comes from _rng and _air.

const MAX_BLOOD_P := 450
const BLOOD_GRAV := 13.5
const MAX_DUST_PER_PASS := 14
const DUST_CULL_SQ := 7225.0         # 85 m from camera for walking foot dust
const MAX_CLOUDS := 900              # puffs in the air at once: when all are up, no more rise
const MAX_SPARKS := 260
const MAX_SPLINTERS := 120
const DUST := 0                      # the kinds of puff: cloud.gdshader knows how each one flies
const SMOKE := 1
const MIST := 2

var snd: Sound
var _rng := RandomNumberGenerator.new() # looks-only randomness; never touches global RNG
var _air := RandomNumberGenerator.new() # the same, for whatever was added since

var _growing_stains: Array[Dictionary] = []

var _blood_mm: MultiMesh
var _blood_life := PackedFloat32Array()
var _blood_max := PackedFloat32Array()
var _blood_pos := PackedVector3Array()
var _blood_vel := PackedVector3Array()
var _blood_size := PackedFloat32Array()
var _blood_drag := PackedFloat32Array()
var _blood_active := 0
var _blood_cursor := 0

var _clouds: MultiMesh
var _cloud_until := PackedFloat32Array()
var _cloud_cursor := 0
var _sparks: MultiMesh
var _spark_until := PackedFloat32Array()
var _spark_cursor := 0
var _splinter_mm: MultiMesh
var _splinter_life := PackedFloat32Array()
var _splinter_pos := PackedVector3Array()
var _splinter_vel := PackedVector3Array()
var _splinter_rot := PackedVector3Array()
var _splinter_spin := PackedVector3Array()
var _splinter_scale := PackedFloat32Array()
var _splinter_active := 0
var _splinter_cursor := 0
var _now := 0.0                      # the battle's own time, by which puffs and sparks fly

var _dust_accum := 0.0
var _fx_accum := 0.0
var _fx_clock := 0.0

var _fires := {}                     # what tricks lit -> [flames, where, till the next puff, till the next ember, how long it burns]
var _smoulder: Array[Array] = []     # burnt places that still smoke: where, how long yet, till the next puff
var _bandaged := {}
var _fire_lights: Array[OmniLight3D] = []

var _drip_cooldown := 0.0
var _hidden_xform := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))

func _ready() -> void:
	_rng.seed = 0x51F0E7
	_air.seed = 0x2A17
	snd = Sound.new()
	add_child(snd)
	_build_blood_particles()
	_build_splinters()
	_cloud_until.resize(MAX_CLOUDS)
	_spark_until.resize(MAX_SPARKS)
	if not Men.on:
		return
	for what: Array in [["_clouds", Air.cloud(), MAX_CLOUDS], ["_sparks", Air.spark(), MAX_SPARKS]]:
		var node := Air.many(Air.card(), what[1], what[2])
		add_child(node)
		set(what[0], node.multimesh)
	_build_fire_lights()

func _process(delta: float) -> void:
	if not _riders.is_empty():
		_ride(float(get_parent().get("clock")))
	var step := minf(delta, 0.05)
	var parent := get_parent()
	if parent != null:
		var sp_var: Variant = parent.get("speed")
		if sp_var is float or sp_var is int:
			step *= clampf(float(sp_var), 0.0, 4.0)
	var visual_dt := minf(delta, 0.05)
	_fx_clock += visual_dt
	_sync_world_fx(visual_dt)
	if Men.on:
		Gore.show(delta)
	if step <= 0.0:
		return
	_now += step
	if Men.on:
		Air.cloud().set_shader_parameter("now", _now)
		Air.spark().set_shader_parameter("now", _now)
	_drip_cooldown = maxf(0.0, _drip_cooldown - step)
	_update_loose(step)
	_update_stains(step)
	_update_blood(step)
	_update_splinters(step)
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
var _riders: Array = []     # [node, from, to, left at, arrives at]

# the runner with an order, seen as a swallow-tailed pennant crossing the field
func messenger(team: int, from: Vector3, to: Vector3, leaves: float, arrives: float) -> void:
	for r: Array in _riders:
		if r[5] == team and r[1].distance_to(from) < 4.0 and r[2].distance_to(to) < 6.0:
			return                 # one runner is enough to show for orders going the same way
	var flag := Node3D.new()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.72, 0.12, 0.1) if team == 0 else Color(0.14, 0.24, 0.66)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.emission_enabled = true       # bright enough to pick out among the spears
	cloth.emission = cloth.albedo_color
	cloth.emission_energy_multiplier = 0.6
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.1)
	var pole := MeshInstance3D.new()
	var rod := BoxMesh.new()
	rod.size = Vector3(0.11, 4.4, 0.11)
	pole.mesh = rod
	pole.position.y = 2.2
	pole.material_override = wood
	flag.add_child(pole)
	var tail := MeshInstance3D.new()
	var shape := ImmediateMesh.new()
	shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0, 4.4, 0), Vector3(0, 3.6, 0), Vector3(-2.0, 4.3, 0), Vector3(0, 3.6, 0), Vector3(0, 2.8, 0), Vector3(-2.0, 2.9, 0)]:
		shape.surface_add_vertex(v)
	shape.surface_end()
	tail.mesh = shape
	tail.material_override = cloth
	flag.add_child(tail)
	add_child(flag)
	flag.position = from
	_riders.append([flag, from, to, leaves, maxf(arrives, leaves + 0.3), team])

func _ride(clock: float) -> void:
	for r: Array in _riders.duplicate():
		var t := (clock - float(r[3])) / (float(r[4]) - float(r[3]))
		var flag: Node3D = r[0]
		if t >= 1.0:
			flag.queue_free()
			_riders.erase(r)
			continue
		var at: Vector3 = (r[1] as Vector3).lerp(r[2], clampf(t, 0.0, 1.0))
		at.y = World.ground(at.x, at.z) + absf(sin(clock * 9.0)) * 0.18
		flag.position = at
		var way: Vector3 = (r[2] as Vector3) - (r[1] as Vector3)
		flag.rotation.y = atan2(way.x, way.z) - PI / 2.0

# dirt thrown up where a heavy blow is stopped
func kick(at: Vector3) -> void:
	for i in 3:
		_puff(0, at + Vector3(_air.randf_range(-0.3, 0.3), 0.15, _air.randf_range(-0.3, 0.3)), Vector3(_air.randf_range(-0.7, 0.7), _air.randf_range(0.2, 0.7), _air.randf_range(-0.7, 0.7)), 0.2, 0.75, _air.randf_range(0.5, 0.9), 0.3, Color(0.55, 0.47, 0.34))

# grit shaken off a gate by the ram
func gate_dust(at: Vector3, half: float) -> void:
	for i in 10:
		var from := at + Vector3(_air.randf_range(-half, half), _air.randf_range(0.4, 3.2), 0.2)
		_puff(0, from, Vector3(_air.randf_range(-0.6, 0.6), _air.randf_range(-0.5, 0.2), _air.randf_range(0.3, 1.2)), 0.25, 1.1, _air.randf_range(0.9, 1.7), 0.4, Color(0.62, 0.55, 0.43))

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
# the ground itself keeps them, see gore.gd
func _place_stain(at: Vector3, r: float, animate: bool) -> void:
	randf()                          # these once turned and tinted a picture of a stain
	for i in 5:
		randf_range(0.0, 1.0)
	if World.water(at.x, at.z) > 0.3:
		at.y = -1000.0               # the stream takes it
	if animate and _growing_stains.size() < 180:
		_growing_stains.append({"at": at, "r": r, "t": 0.0, "dur": randf_range(1.6, 2.5), "seen": 0.0})
	elif at.y > -999.0:
		Gore.spill(at, r)

func _update_stains(delta: float) -> void:
	for i in range(_growing_stains.size() - 1, -1, -1):
		var g: Dictionary = _growing_stains[i]
		var t: float = float(g["t"]) + delta
		g["t"] = t
		var u := minf(1.0, t / float(g["dur"]))
		var r: float = lerpf(0.28, 1.0, 1.0 - pow(1.0 - u, 2.4)) * float(g["r"])
		if (r - float(g["seen"]) > Gore.CELL * 0.3 or u >= 1.0) and g["at"].y > -999.0:
			g["seen"] = r
			Gore.spill(g["at"], r)
		if u >= 1.0:
			_growing_stains.remove_at(i)

# ---------------------------------------------------------------- blood spray
func _build_blood_particles() -> void:
	_blood_life.resize(MAX_BLOOD_P)
	_blood_max.resize(MAX_BLOOD_P)
	_blood_max.fill(1.0)
	_blood_pos.resize(MAX_BLOOD_P)
	_blood_vel.resize(MAX_BLOOD_P)
	_blood_size.resize(MAX_BLOOD_P)
	_blood_size.fill(0.03)
	_blood_drag.resize(MAX_BLOOD_P)
	_blood_drag.fill(1.0)
	_blood_active = 0
	if not Men.on:
		return
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.radius = 1.0
	mesh.height = 2.0
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.12
	mat.metallic_specular = 0.5
	var node := Air.many(mesh, mat, MAX_BLOOD_P)
	_blood_mm = node.multimesh
	add_child(node)

func _drop(i: int, at: Transform3D) -> void:
	if _blood_mm:
		_blood_mm.set_instance_transform(i, at)

func _spawn_blood_spray(at: Vector3, dir: Vector3, n: int, color: Color, v: float, size: float) -> void:
	var spray_dir := (dir + Vector3(0.0, 0.45, 0.0)).normalized()
	# Heavier arterial droplets: richer fresh crimson so hits read cleanly against mud and shadow
	for _i in n:
		var idx := _blood_cursor
		_blood_cursor = (_blood_cursor + 1) % MAX_BLOOD_P
		if _blood_life[idx] <= 0.0:
			_blood_active += 1
		var jitter := Vector3(randf_range(-0.45, 0.45), randf_range(-0.18, 0.55), randf_range(-0.45, 0.45))
		var vel := (spray_dir + jitter).normalized() * v * randf_range(0.55, 1.35)
		_blood_pos[idx] = at + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.14), randf_range(-0.08, 0.08))
		_blood_vel[idx] = vel
		_blood_size[idx] = size * randf_range(0.5, 1.05)
		var max_life := randf_range(0.45, 0.78)
		_blood_max[idx] = max_life
		_blood_life[idx] = max_life
		_blood_drag[idx] = randf_range(0.5, 1.4)
		var shade := randf_range(0.0, 0.35)
		if _blood_mm:
			_blood_mm.set_instance_color(idx, Color(0.145, 0.0042, 0.0028) * (1.0 - shade))
	# Crisp, fast-clearing arterial mist so impacts pop without fogging out the fighters
	var mist_n := maxi(2, int(float(n) * 0.7))
	for _i in mist_n:
		var idx := _blood_cursor
		_blood_cursor = (_blood_cursor + 1) % MAX_BLOOD_P
		if _blood_life[idx] > 0.0:
			_blood_active = maxi(0, _blood_active - 1)
		_blood_life[idx] = 0.0
		_drop(idx, _hidden_xform)
		var jitter := Vector3(randf_range(-0.85, 0.85), randf_range(-0.15, 0.75), randf_range(-0.85, 0.85))
		var vel := (spray_dir + jitter).normalized() * v * randf_range(0.28, 0.85)
		var from := at + Vector3(randf_range(-0.12, 0.12), randf_range(-0.08, 0.18), randf_range(-0.12, 0.12))
		var big := size * randf_range(0.4, 0.72)
		var life := randf_range(0.32, 0.56)
		randf_range(0.0, 1.0)
		randf_range(0.0, 1.0)
		if _i % 2 == 0:
			_puff(MIST, from, vel * 0.8, big * 1.8, big * 5.2, life * 0.92, 0.20, Color(0.105, 0.0038, 0.0026))

func _update_blood(delta: float) -> void:
	if _blood_active <= 0:
		return
	var has_mm := _blood_mm != null
	for i in MAX_BLOOD_P:
		var life: float = _blood_life[i]
		if life <= 0.0:
			continue
		life -= delta
		if life <= 0.0:
			_blood_life[i] = 0.0
			_blood_active -= 1
			_drop(i, _hidden_xform)
			continue
		_blood_life[i] = life
		var vel: Vector3 = _blood_vel[i]
		vel.y -= BLOOD_GRAV * delta
		vel *= maxf(0.0, 1.0 - _blood_drag[i] * delta)
		var pos: Vector3 = _blood_pos[i] + vel * delta
		var gy := _ground_y(pos.x, pos.z) + 0.04
		if pos.y <= gy:
			if _drip_cooldown <= 0.0 and randf() < 0.25:
				_drip_cooldown = 0.07
				_place_stain(pos, randf_range(0.10, 0.22), false)
			_blood_life[i] = 0.0
			_blood_active -= 1
			_drop(i, _hidden_xform)
			continue
		_blood_pos[i] = pos
		_blood_vel[i] = vel
		if not has_mm:
			continue
		var frac := life / _blood_max[i]
		var s: float = _blood_size[i] * lerpf(0.45, 1.0, frac) * 0.31
		var speed := vel.length()
		var stretch := clampf(1.0 + speed * 0.78, 1.0, 5.2)       # drawn out, as a camera sees it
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

# ---------------------------------------------------------------- what the graphics card carries
# a puff of dust, smoke or mist: from where, how fast, how big it begins and ends
func _puff(kind: int, at: Vector3, vel: Vector3, s0: float, s1: float, life: float, thick: float, color: Color) -> void:
	if _clouds == null:
		return
	var i := _cloud_cursor
	if _cloud_until[i] > _now:
		return                       # the air is full
	_cloud_cursor = (i + 1) % MAX_CLOUDS
	_cloud_until[i] = _now + life
	_clouds.set_instance_transform(i, Transform3D(vel, Vector3(s0, s1, life), Vector3(kind, _air.randf_range(-0.6, 0.6), 0.0), at))
	_clouds.set_instance_color(i, Color(color.r, color.g, color.b, thick))
	_clouds.set_instance_custom_data(i, Color(_air.randf() * TAU, _air.randi() % 16, _now, 0.0))

# a spark or an ember. weight: how fast it falls, less than nothing for what the fire carries up
func _spark(at: Vector3, vel: Vector3, wide: float, life: float, weight: float, color: Color) -> void:
	if _sparks == null:
		return
	var i := _spark_cursor
	_spark_cursor = (i + 1) % MAX_SPARKS
	_sparks.set_instance_transform(i, Transform3D(vel, Vector3(wide, life, weight), Vector3(_air.randf() * TAU, 0.0, 0.0), at))
	_sparks.set_instance_color(i, color)
	_sparks.set_instance_custom_data(i, Color(_now, 0.0, 0.0, 0.0))

# ---------------------------------------------------------------- sparks
func _spawn_sparks(at: Vector3, dir: Vector3, n: int, _color: Color, v: float, size: float) -> void:
	var total := clampi(n + 3, 4, 16)
	for _i in total:
		var jitter := Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 0.95), randf_range(-1.0, 1.0))
		var vel := (dir * 0.6 + jitter).normalized() * v * randf_range(0.6, 1.55)
		var wide := size * randf_range(0.75, 1.35)
		var life := randf_range(0.18, 0.42)
		var heat := randf_range(0.5, 1.0)
		_spark(at + jitter * 0.04, vel * 1.5, wide * 0.19, life, 11.0, Color(5.2, 3.0 * heat, 1.15 * heat * heat))

# ---------------------------------------------------------------- wood splinters (looks-only RNG)
func _build_splinters() -> void:
	_splinter_life.resize(MAX_SPLINTERS)
	_splinter_pos.resize(MAX_SPLINTERS)
	_splinter_vel.resize(MAX_SPLINTERS)
	_splinter_rot.resize(MAX_SPLINTERS)
	_splinter_spin.resize(MAX_SPLINTERS)
	_splinter_scale.resize(MAX_SPLINTERS)
	_splinter_active = 0
	if not Men.on:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.008, 0.005, 0.058)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	var node := Air.many(mesh, mat, MAX_SPLINTERS)
	_splinter_mm = node.multimesh
	add_child(node)

# chips knocked off a wooden shield face; strictly uses _air so it never touches battle dice
func splinters(at: Vector3, dir: Vector3, n: int) -> void:
	if _splinter_mm == null:
		return
	var base := dir.normalized() if dir.length_squared() > 0.0001 else Vector3.UP
	var count := clampi(n, 1, 14)
	for _i in count:
		var idx := _splinter_cursor
		_splinter_cursor = (_splinter_cursor + 1) % MAX_SPLINTERS
		if _splinter_life[idx] <= 0.0:
			_splinter_active += 1
		var jitter := Vector3(_air.randf_range(-0.9, 0.9), _air.randf_range(0.1, 0.95), _air.randf_range(-0.9, 0.9))
		_splinter_pos[idx] = at + jitter * 0.04
		_splinter_vel[idx] = (base * 0.75 + jitter).normalized() * _air.randf_range(1.8, 4.4)
		_splinter_rot[idx] = Vector3(_air.randf_range(0.0, TAU), _air.randf_range(0.0, TAU), _air.randf_range(0.0, TAU))
		_splinter_spin[idx] = Vector3(_air.randf_range(-14.0, 14.0), _air.randf_range(-14.0, 14.0), _air.randf_range(-14.0, 14.0))
		_splinter_scale[idx] = _air.randf_range(0.60, 1.15)
		_splinter_life[idx] = _air.randf_range(0.24, 0.48)
		var shade := _air.randf_range(0.75, 1.25)
		_splinter_mm.set_instance_color(idx, Color(0.26, 0.16, 0.075) * shade)

func _update_splinters(delta: float) -> void:
	if _splinter_active <= 0 or _splinter_mm == null:
		return
	for i in MAX_SPLINTERS:
		var life := _splinter_life[i]
		if life <= 0.0:
			continue
		life -= delta
		if life <= 0.0:
			_splinter_life[i] = 0.0
			_splinter_active -= 1
			_splinter_mm.set_instance_transform(i, _hidden_xform)
			continue
		_splinter_life[i] = life
		var vel := _splinter_vel[i]
		vel.y -= 13.5 * delta
		var pos := _splinter_pos[i] + vel * delta
		var gy := _ground_y(pos.x, pos.z) + 0.02
		if pos.y <= gy:
			pos.y = gy
			vel = Vector3(vel.x * 0.4, -vel.y * 0.22, vel.z * 0.4)
		_splinter_pos[i] = pos
		_splinter_vel[i] = vel
		var rot := _splinter_rot[i] + _splinter_spin[i] * delta
		_splinter_rot[i] = rot
		var s := _splinter_scale[i] * clampf(life * 4.0, 0.0, 1.0)
		_splinter_mm.set_instance_transform(i, Transform3D(Basis.from_euler(rot).scaled_local(Vector3.ONE * s), pos))

# ---------------------------------------------------------------- foot/hoof dust
func _emit_foot_dust() -> void:
	# Bail before scanning 400 men if puffs are off or the cloud ring is already full
	if _clouds == null or _cloud_until[_cloud_cursor] > _now:
		return
	var parent := get_parent()
	if parent == null:
		return
	var men_var: Variant = parent.get("men")
	if not (men_var is Array):
		return
	var men: Array = men_var
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam_pos := cam.global_position if cam != null else Vector3.ZERO
	var has_cam := cam != null
	var spawned := 0
	for item: Variant in men:
		if spawned >= MAX_DUST_PER_PASS or _cloud_until[_cloud_cursor] > _now:
			return
		var st := ""
		var mv := 0.0
		var mounted := false
		var pos := Vector3.ZERO
		var fwd := Vector3.FORWARD
		if item is Unit:
			var unit := item as Unit
			st = unit.state
			if st == "dead" or st == "gone":
				continue
			mv = unit.moving
			if mv < 0.42 and st != "flee":
				continue
			mounted = unit.mounted
			pos = unit.position
			fwd = unit.basis.z
		elif item is Node3D:
			var node := item as Node3D
			var st_var: Variant = node.get("state")
			st = str(st_var) if st_var != null else ""
			if st == "dead" or st == "gone":
				continue
			var mv_var: Variant = node.get("moving")
			mv = float(mv_var) if mv_var != null else 0.0
			if mv < 0.42 and st != "flee":
				continue
			var mounted_var: Variant = node.get("mounted")
			mounted = mounted_var is bool and bool(mounted_var)
			pos = node.position
			fwd = node.basis.z
		else:
			continue
		if has_cam and not mounted and st != "flee" and pos.distance_squared_to(cam_pos) > DUST_CULL_SQ:
			continue
		var flen := fwd.length()
		fwd = fwd / flen if flen > 0.0001 else Vector3.FORWARD
		if mounted:
			var gallop := mv > 1.0 or st == "flee"
			var puffs := 2 if gallop else (1 if _rng.randf() < 0.65 else 0)
			for _j in puffs:
				if spawned >= MAX_DUST_PER_PASS:
					return
				var back := -fwd * _rng.randf_range(0.35, 1.05) + Vector3(_rng.randf_range(-0.42, 0.42), 0.0, _rng.randf_range(-0.42, 0.42))
				var at := pos + back
				at.y = _surface_y(at.x, at.z) + _rng.randf_range(0.20, 0.40)
				var vel := -fwd * _rng.randf_range(0.4, 1.0) + Vector3(_rng.randf_range(-0.30, 0.30), _rng.randf_range(0.36, 0.78), _rng.randf_range(-0.30, 0.30))
				_spawn_dust(at, vel, _rng.randf_range(0.30, 0.48), _rng.randf_range(0.95, 1.50 if gallop else 1.15), _rng.randf_range(0.85, 1.45), _rng.randf_range(0.24, 0.36 if gallop else 0.28))
				spawned += 1
		elif st == "flee":
			var back := -fwd * _rng.randf_range(0.15, 0.55) + Vector3(_rng.randf_range(-0.28, 0.28), 0.0, _rng.randf_range(-0.28, 0.28))
			var at := pos + back
			at.y = _surface_y(at.x, at.z) + _rng.randf_range(0.12, 0.26)
			var vel := -fwd * _rng.randf_range(0.3, 0.85) + Vector3(_rng.randf_range(-0.22, 0.22), _rng.randf_range(0.28, 0.56), _rng.randf_range(-0.22, 0.22))
			_spawn_dust(at, vel, _rng.randf_range(0.22, 0.36), _rng.randf_range(0.75, 1.22), _rng.randf_range(0.75, 1.18), _rng.randf_range(0.24, 0.34))
			spawned += 1
		else:
			var chance := clampf(mv * 0.18, 0.08, 0.34)
			if _rng.randf() < chance:
				var back := -fwd * _rng.randf_range(0.08, 0.35) + Vector3(_rng.randf_range(-0.22, 0.22), 0.0, _rng.randf_range(-0.22, 0.22))
				var at := pos + back
				at.y = _surface_y(at.x, at.z) + _rng.randf_range(0.12, 0.24)
				var vel := -fwd * _rng.randf_range(0.15, 0.40) + Vector3(_rng.randf_range(-0.20, 0.20), _rng.randf_range(0.20, 0.42), _rng.randf_range(-0.20, 0.20))
				_spawn_dust(at, vel, _rng.randf_range(0.18, 0.30), _rng.randf_range(0.54, 0.88), _rng.randf_range(0.65, 1.05), _rng.randf_range(0.17, 0.26))
				spawned += 1

# grass gives little of it; bare earth and a road give all they have
func _spawn_dust(at: Vector3, vel: Vector3, s0: float, s1: float, life: float, alpha: float) -> void:
	var pale := randf_range(-0.07, 0.09)
	randf()
	randf_range(0.0, 1.0)
	var on_road := _road_dist(at.x, at.z) < 2.35
	if World.water(at.x, at.z) > 0.2:
		return
	var color := (Color(0.335, 0.262, 0.182) if on_road else Color(0.275, 0.222, 0.152)) * (1.0 + pale * 2.0)
	_puff(DUST, at, vel, s0 * 0.8, s1 * 0.95, life * 1.35, alpha * (0.62 if on_road else 0.26), color)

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
	return _ground_y(x, z) + Terrain.overhang(x, z)

# ---------------------------------------------------------------- smoke, embers and the light of a fire
func _spawn_smoke(at: Vector3, vel: Vector3, s0: float, s1: float, life: float, thick: float, color: Color) -> void:
	_rng.randf()
	_rng.randf_range(0.0, 1.0)
	_puff(SMOKE, at, vel, s0, s1, life, thick, color)

func _spawn_ember(at: Vector3) -> void:
	var vel := Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(2.2, 4.4), _rng.randf_range(-0.7, 0.7))
	var wide := _rng.randf_range(0.025, 0.05)
	var life := _rng.randf_range(0.55, 1.15)
	_spark(at, vel * 0.7, wide * 0.10, life * 1.8, -1.6, Color(5.0, 1.0 + 1.2 * _rng.randf_range(0.45, 0.85), 0.16))

func _build_fire_lights() -> void:
	for _i in 4:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.48, 0.14)
		l.light_energy = 0.0
		l.omni_range = 6.5
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_fire_lights.append(l)

# ---------------------------------------------------------------- what the tricks, the bows and the medics are up to
func _sync_world_fx(dt: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var tricks_var: Variant = parent.get("tricks")
	if tricks_var != null:
		_sync_fires(tricks_var, dt)
	var combat_var: Variant = parent.get("combat")
	if combat_var != null:
		_sync_projectiles(combat_var, dt)
	var care_var: Variant = parent.get("care")
	if care_var != null:
		_sync_care(care_var)

# pitch from a broken pot: tongues all over the patch, highest in the middle
func _build_fire(pos: Vector3) -> MultiMeshInstance3D:
	_rng.randf()
	var tongues := []
	for i in 12:
		var ang := i * 2.39996 + _rng.randf_range(-0.18, 0.18)
		var r := 1.55 * sqrt((float(i) + 0.35) / 12.0)
		var high := lerpf(1.75, 0.75, r / 1.6) * _rng.randf_range(0.85, 1.18)
		var wide := lerpf(1.25, 0.95, r / 1.6) * _rng.randf_range(0.85, 1.18)
		var way := _rng.randf()
		var x := cos(ang) * r
		var z := sin(ang) * r
		tongues.append([Vector3(x, _ground_y(pos.x + x, pos.z + z) - pos.y - 0.04, z), wide, high, _rng.randf(), roundf(way)])
	return Air.fire(tongues) if Men.on else null

func _sync_fires(tricks: Variant, dt: float) -> void:
	var fires_var: Variant = tricks.get("fires")
	if not (fires_var is Array):
		return
	var fires: Array = fires_var
	var live := {}
	for f: Array in fires:
		if f.size() >= 4 and is_instance_valid(f[3]):
			live[f[3]] = true
	for raw: Variant in _fires.keys():
		if not live.has(raw) or not is_instance_valid(raw):
			_smoulder.append([_fires[raw][1], 9.0, 0.0])
			_fires.erase(raw)
	for l in _fire_lights:
		l.visible = false
	for fi in fires.size():
		var f: Array = fires[fi]
		if f.size() < 4 or not is_instance_valid(f[3]):
			continue
		var raw: Node3D = f[3]
		var pos: Vector3 = f[0]
		if not _fires.has(raw):
			var flames := _build_fire(pos)
			if flames:
				raw.add_child(flames)
				_burst_into_flame(pos)
			_fires[raw] = [flames, pos, 0.0, 0.0, 0.0]
		var rec: Array = _fires[raw]
		rec[4] += dt
		# it leaps up, and sinks once the pitch is gone
		var fierce := minf(rec[4] / 0.35, 1.0)
		var game_var: Variant = tricks.get("game")
		if game_var != null:
			fierce *= clampf((float(f[1]) - float(game_var.clock)) / 1.6, 0.0, 1.0)
		if rec[0]:
			rec[0].set_instance_shader_parameter("fierce", fierce)
			Gore.burn(pos, minf(0.5 + rec[4] * 0.6, 1.75))
		if fi < _fire_lights.size():
			var l := _fire_lights[fi]
			l.visible = true
			l.position = pos + Vector3(0.0, 0.9, 0.0)
			l.light_energy = (3.2 + sin(_fx_clock * 12.0 + float(fi) * 2.1) * 0.5 + sin(_fx_clock * 27.0 + float(fi)) * 0.35) * fierce
		rec[2] = float(rec[2]) + dt
		rec[3] = float(rec[3]) + dt
		if float(rec[2]) >= 0.14:
			rec[2] = 0.0
			var sx := pos.x + _rng.randf_range(-1.1, 1.1)
			var sz := pos.z + _rng.randf_range(-1.1, 1.1)
			var grey := _rng.randf_range(0.0, 0.12)
			_spawn_smoke(Vector3(sx, pos.y + 0.9, sz), Vector3(_rng.randf_range(-0.2, 0.3), _rng.randf_range(1.1, 1.8), _rng.randf_range(-0.2, 0.2)), 0.42, 2.3, _rng.randf_range(1.6, 2.5) * 2.4, 0.62, Color(0.030, 0.027, 0.024) * (1.0 + grey * 9.0))
		if float(rec[3]) >= 0.08:
			rec[3] = 0.0
			_spawn_ember(pos + Vector3(_rng.randf_range(-1.2, 1.2), 0.35, _rng.randf_range(-1.2, 1.2)))
	for i in range(_smoulder.size() - 1, -1, -1):
		var b := _smoulder[i]
		b[1] -= dt
		b[2] -= dt
		if b[1] <= 0.0:
			_smoulder.remove_at(i)
		elif b[2] <= 0.0:
			b[2] = _air.randf_range(0.25, 0.6)
			var off := Vector3(_air.randf_range(-1.2, 1.2), 0.1, _air.randf_range(-1.2, 1.2))
			_puff(SMOKE, b[0] + off, Vector3(0.1, 0.55, 0.05), 0.18, 1.5, 4.5, 0.05 * b[1], Color(0.20, 0.195, 0.19))

# the pot breaks: a ball of flame and black smoke, and burning drops that fly
func _burst_into_flame(at: Vector3) -> void:
	for i in 9:
		var out := Vector3(_air.randf_range(-1.0, 1.0), _air.randf_range(0.2, 1.0), _air.randf_range(-1.0, 1.0))
		_puff(SMOKE, at + out * 0.5 + Vector3(0, 0.5, 0), out * 1.3, 0.35, 1.7, _air.randf_range(2.0, 3.4), 0.55, Color(0.026, 0.023, 0.020))
	for i in 26:
		var out := Vector3(_air.randf_range(-1.0, 1.0), _air.randf_range(0.3, 1.4), _air.randf_range(-1.0, 1.0)) * _air.randf_range(1.6, 4.6)
		_spark(at + Vector3(0, 0.25, 0), out, 0.007, _air.randf_range(0.5, 1.1), 8.0, Color(6.0, 1.9, 0.25))

# a pot in the air trails fire and smoke
func _sync_projectiles(combat: Variant, dt: float) -> void:
	var arrows_var: Variant = combat.get("arrows")
	if not (arrows_var is Array):
		return
	var arrows: Array = arrows_var
	if arrows.is_empty():
		return
	_fx_accum += dt
	if _fx_accum < 0.05:
		return
	_fx_accum = 0.0
	for a: Array in arrows:
		if a.size() < 8 or not is_instance_valid(a[0]):
			continue
		var node: MeshInstance3D = a[0]
		var shooter: Variant = a[7]
		if node.visible and is_instance_valid(shooter) and shooter.kind == "firepot":
			_spawn_ember(node.position + Vector3(0, 0.16, 0))
			_spawn_smoke(node.position + Vector3(0, 0.25, 0), Vector3(_rng.randf_range(-0.15, 0.15), 0.7, _rng.randf_range(-0.15, 0.15)), 0.10, 0.62, 1.5, 0.42, Color(0.045, 0.040, 0.036))

# who has been to the medics wears their linen
func _sync_care(care: Variant) -> void:
	var rest_var: Variant = care.get("rest")
	if not (rest_var is Dictionary):
		return
	var rest: Dictionary = rest_var
	for u: Variant in rest:
		if is_instance_valid(u) and not _bandaged.has(u):
			_bandaged[u] = true
			if u.flesh:
				u.flesh.bind_up()
