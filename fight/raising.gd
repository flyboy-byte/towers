class_name Raising
extends Node3D
# The finished works belong to WorksView. These are temporary display parts, driven by the opening clock.

const FULL := 3.9
const BUSY := 2.85
const STAKE_VERTICES := 71   # Fieldworks._stakes: 3 rings and 2 caps of 8, then 3 rings of 7
const STAKE_INDICES := 228

class Part:
	var mesh: MeshInstance3D
	var rest: Transform3D
	var pivot := Vector3.ZERO
	var axis := Vector3.RIGHT
	var tilt := 0.0
	var offset := Vector3.ZERO
	var start := 0.0
	var end := 1.0
	var action := ""
	var laid_out := false
	var knock := false
	var struck := false

class Site:
	var node: Node3D
	var display: Node3D
	var originals: Array[Node3D] = []
	var parts: Array[Part] = []
	var frame: Transform3D
	var start: float
	var span: float
	var worker: Unit
	var work_at: Vector3

var _sites: Array[Site] = []
var _rng := RandomNumberGenerator.new()
var _fx: Fx
var _soil_and_stone: ShaderMaterial
var _voices: Array[AudioStreamPlayer3D] = []
var _last_knock := -1.0
var _elapsed := 0.0
var _length := FULL
var _busy := false
var _engine_bounds := AABB()
var _work_bounds := AABB()
var _lens: StoryCamera

func begin(pieces: Array, men: Array[Unit], fx: Fx) -> void:
	_fx = fx
	_rng.seed = 0xA55E4B1
	var stakes := 0
	for pair: Array in pieces:
		if pair[0].type == "stakes":
			stakes += int(pair[0].half * 2.0 / 0.42)
	_busy = pieces.size() > 9 or stakes > 100
	_length = BUSY if _busy else FULL
	var left := INF
	var right := -INF
	for pair: Array in pieces:
		left = minf(left, pair[0].x)
		right = maxf(right, pair[0].x)
	var crew := {}
	for pair: Array in pieces:
		var p: Dictionary = pair[0]
		var at := Vector3(p.x, World.ground(p.x, p.z), p.z)
		var extent: Vector2 = p.along.abs() * float(p.half) + p.across.abs() * float(p.deep)
		var box := AABB(at - Vector3(extent.x, 0, extent.y), Vector3(extent.x * 2, 2, extent.y * 2))
		_work_bounds = box if not _work_bounds.has_volume() else _work_bounds.merge(box)
		if p.type in ["ram", "belfry"]:
			var engine := AABB(at - Vector3(2, 0, 3), Vector3(4, 5, 6))
			_engine_bounds = engine if not _engine_bounds.has_volume() else _engine_bounds.merge(engine)
		var site := _prepare(p, pair[1])
		if site == null:
			continue
		var across := (float(p.x) - left) / maxf(right - left, 1.0)
		site.start = 0.10 + across * (0.67 if _busy else 1.03) + _rng.randf_range(0.0, 0.09)
		site.span = _length - maxf(site.start, 0.76 if _busy else 1.15)
		if crew.size() < (4 if _busy else 8):
			_choose_worker(site, p, men, crew)
		_sites.append(site)
	if _sites.is_empty():
		queue_free()
		return
	# Reuse the wood-heavy impact from the foley bank, with its own voices and pitch variation.
	if fx.snd.enabled:
		for i in 4:
			var voice := AudioStreamPlayer3D.new()
			voice.stream = fx.snd._banks["clang"][2]
			voice.bus = Sound.BUS_NAME
			voice.unit_size = 12.0
			voice.max_distance = 105.0
			voice.volume_db = -15.0
			add_child(voice)
			_voices.append(voice)
	draw(0.0)

func _prepare(p: Dictionary, node: Node3D) -> Site:
	var site := Site.new()
	site.node = node
	site.display = Node3D.new()
	node.add_child(site.display)
	var mirrored: float = signf(p.along.cross(p.across))
	site.frame = Transform3D(Basis(Vector3(p.along.x, 0, p.along.y) * mirrored, Vector3.UP,
		Vector3(p.across.x, 0, p.across.y)), Vector3(p.x, World.ground(p.x, p.z), p.z))
	for child: Node3D in node.get_children():
		if child != site.display and child.visible:
			site.originals.append(child)
	if site.originals.is_empty():
		site.display.queue_free()
		return null
	var body: MeshInstance3D
	var roller := node as Engines.Roller
	if roller:
		# Engines emits the wheels and hanging gear before the main body, then the pennants.
		body = site.originals[roller.wheels.size() + roller.hung.size()]
		site.frame = Transform3D.IDENTITY
	else:
		body = site.originals[0]
	match p.type:
		"stakes":
			_stakes(site, body, int(p.half * 2.0 / 0.42))
		"ditch", "wall", "tower", "gate":
			_earth_or_stone(site, body, p.type == "ditch")
		"ram", "belfry":
			_engine(site, body, roller, p.type == "ram")
		"ladder":
			var ladder := _part(site, body, 0.06, 0.88, true)
			ladder.laid_out = true
			ladder.tilt = 0.68
			ladder.pivot = site.frame * Vector3(0, 0, -p.deep)
			ladder.offset = site.frame.basis * Vector3(0, 0.42, p.deep * 1.65)
		"caltrops":
			var scatter := _part(site, body, 0.12, 0.54, false)
			scatter.offset = site.frame.basis * Vector3(0, 0.90, 0.50)
		_:
			var heave := _part(site, body, 0.03, 0.75, true)
			heave.laid_out = true
			heave.tilt = 0.72 if p.type == "wagons" else 1.22
			heave.offset = site.frame.basis * Vector3(0, 0.13, 0.30)
	for child: Node3D in site.originals:
		if child != body and not roller:
			if child is MeshInstance3D:
				var flag := _part(site, child, 0.74, 0.96, false)
				flag.pivot = child.position
				flag.tilt = 1.35
			# Small loose rocks sit on the completed ground.
		child.hide()
	return site

func _part(site: Site, source: MeshInstance3D, start: float, end: float, knock: bool, mesh: Mesh = null) -> Part:
	var part := Part.new()
	part.mesh = MeshInstance3D.new()
	part.mesh.mesh = source.mesh if mesh == null else mesh
	part.mesh.transform = source.transform
	part.mesh.cast_shadow = source.cast_shadow
	part.mesh.material_override = source.material_override
	part.mesh.set_instance_shader_parameter("crooked", source.get_instance_shader_parameter("crooked"))
	site.display.add_child(part.mesh)
	part.rest = source.transform
	part.pivot = site.frame.origin
	part.axis = site.frame.basis.x
	part.start = start
	part.end = end
	part.knock = knock
	site.parts.append(part)
	return part

func _stakes(site: Site, body: MeshInstance3D, count: int) -> void:
	var arrays := body.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var stride := ceili(count / 5.0) if _busy else 1
	for i in range(0, count, stride):
		var stop := mini(count, i + stride)
		var t := float(i) / count
		var start := 0.03 + t * 0.54
		var span := 0.33 if _busy else 0.25
		var part := _part(site, body, start, start + span, true,
			_slice(arrays, indices.slice(i * STAKE_INDICES, stop * STAKE_INDICES), i * STAKE_VERTICES, stop * STAKE_VERTICES))
		part.pivot = positions[i * STAKE_VERTICES + 27]  # center of the bottom cap
		part.tilt = -0.80
		part.offset = Vector3.UP * 0.36
		part.action = "drive"
		part.laid_out = true
	var ties := _part(site, body, 0.81, 0.96, false,
		_slice(arrays, indices.slice(count * STAKE_INDICES), count * STAKE_VERTICES, positions.size()))
	ties.offset = site.frame.basis * Vector3(0.0, 0.19, 0.50)

static func _slice(arrays: Array, indices: PackedInt32Array, first: int, stop: int) -> ArrayMesh:
	var cut := arrays.duplicate()
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		cut[slot] = arrays[slot].slice(first, stop)
	cut[Mesh.ARRAY_TANGENT] = arrays[Mesh.ARRAY_TANGENT].slice(first * 4, stop * 4)
	for i in indices.size():
		indices[i] -= first
	cut[Mesh.ARRAY_INDEX] = indices
	return _mesh(cut)

static func _mesh(arrays: Array, flags := 0) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh

func _earth_or_stone(site: Site, body: MeshInstance3D, ditch: bool) -> void:
	if _soil_and_stone == null:
		# Extend the existing masonry material only on these temporary copies. CUSTOM0 stores ground height
		# per vertex, so a trench can start level with the turf even on uneven land.
		var code := Mason.skin.shader.code
		code = code.replace("void vertex() {", """
instance uniform vec3 assembly = vec3(0.0);
varying float above_turf;
void vertex() {
	above_turf = VERTEX.y - CUSTOM0.x;
	if (assembly.x > 0.5) {
		VERTEX.y = CUSTOM0.x + mix(0.045, above_turf, assembly.y);
	}
""")
		code = code.replace("void fragment() {", """
void fragment() {
	if (assembly.x < 0.5 && above_turf > assembly.z) {
		discard;
	}
""")
		var shader := Shader.new()
		shader.code = code
		_soil_and_stone = Mason.skin.duplicate()
		_soil_and_stone.shader = shader
		for uniform: Dictionary in Mason.skin.shader.get_shader_uniform_list():
			_soil_and_stone.set_shader_parameter(uniform.name, Mason.skin.get_shader_parameter(uniform.name))
	var arrays := body.mesh.surface_get_arrays(0)
	var heights := PackedFloat32Array()
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		heights.append(World.ground(v.x, v.z))
	arrays[Mesh.ARRAY_CUSTOM0] = heights
	var part := _part(site, body, 0.0, 0.96, false,
		_mesh(arrays, Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	part.mesh.material_override = _soil_and_stone
	part.mesh.set_instance_shader_parameter("crooked", body.get_instance_shader_parameter("crooked"))
	part.mesh.extra_cull_margin = 1.0
	part.action = "dig" if ditch else "courses"
	for fraction: float in [0.32, 0.55, 0.78]:
		var impact := Part.new()
		impact.end = fraction
		impact.knock = true
		impact.pivot = site.frame * Vector3(lerpf(-0.65, 0.65, fraction), 0, 0)
		site.parts.append(impact)

func _engine(site: Site, body: MeshInstance3D, roller: Engines.Roller, ram: bool) -> void:
	# Separate the roof/deck and hides along the existing material and geometry boundaries.
	var arrays := body.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var materials: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var sections: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for i in range(0, indices.size(), 3):
		var vertex := indices[i]
		var material := int(materials[vertex].x + 0.25)
		var mid := (positions[vertex] + positions[indices[i + 1]] + positions[indices[i + 2]]) / 3.0
		var roof := material == Mason.PLANKS
		if ram:
			roof = roof or mid.y > maxf(2.17, Engines.RIDGE - absf(mid.x) * 0.76 - 0.17)
		var stage := 2 if material == Mason.CLOTH else (1 if roof else 0)
		for k in 3:
			sections[stage].append(indices[i + k])
	for i in sections.size():
		if sections[i].is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = sections[i]
		var part := _part(site, body, [0.03, 0.48, 0.72][i], [0.48, 0.76, 0.99][i], true, _mesh(arrays))
		match i:
			0:
				part.tilt = 0.92
				part.pivot = Vector3(0, 0.37, 0)
				part.offset = Vector3(0, 0.22, 0.0)
			1:
				part.offset = Vector3(0, 0.70, 0.63)
			2:
				part.action = "drape"
				part.offset = Vector3(0, 0.30, 0.0)
	for w: Array in roller.wheels:
		var wheel := _part(site, w[0], 0.33, 0.68, true)
		wheel.axis = Vector3.RIGHT
		wheel.pivot = wheel.rest.origin
		wheel.tilt = -1.5
		wheel.offset = Vector3(signf(wheel.pivot.x) * 0.76, 0.10, 0.80)
	for h: Array in roller.hung:
		var beam := _part(site, h[0], 0.38, 0.67, false)
		beam.offset = Vector3(0, -0.40, 0.90)
	for child: Node3D in site.originals.slice(roller.wheels.size() + roller.hung.size() + 1):
		var flag := _part(site, child, 0.84, 0.99, false)
		flag.pivot = flag.rest.origin
		flag.tilt = 1.10

func _choose_worker(site: Site, p: Dictionary, men: Array[Unit], crew: Dictionary) -> void:
	var closest := 3.4
	var frame := site.node.transform if p.get("moves", false) else site.frame
	var local_from_world := frame.affine_inverse()
	for u in men:
		if u.team != p.team or not u.visible or u.mounted or not u.flesh or u.kind in ["standard", "archer", "crossbow", "surgeon"] or crew.has(u):
			continue
		var local := local_from_world * u.position
		var near := Vector2(clampf(local.x, -p.half, p.half), clampf(local.z, -p.deep, p.deep))
		var distance := near.distance_to(Vector2(local.x, local.z))
		if distance < closest:
			closest = distance
			site.worker = u
			site.work_at = frame * Vector3(near.x, 0, near.y)
	if site.worker:
		crew[site.worker] = true

func draw(clock: float, near: Dictionary = {}, camera: StoryCamera = null) -> void:
	_elapsed = clock
	if clock >= _length or Quality.level == Quality.LOW:
		finish()
		return
	if camera and not camera.manual:
		_frame_works(camera, clock / _length)
	else:
		_restore_camera()
	for site in _sites:
		if not is_instance_valid(site.node) or site.node.is_queued_for_deletion():
			continue
		var t := (clock - site.start) / site.span
		for part in site.parts:
			var x := clampf(inverse_lerp(part.start, part.end, t), 0.0, 1.0)
			if part.mesh:
				_draw_part(part, x)
			if part.knock and not part.struck and t >= lerpf(part.start, part.end, 0.90):
				part.struck = true
				_impact(site.node.to_global(part.pivot), part.action == "drive")
		if is_instance_valid(site.worker) and near.has(site.worker) and t > 0.0 and t < 0.94:
			_work(site.worker, site.work_at, (clock - site.start) / 0.69, sin(t * PI) * 0.9)

func _frame_works(camera: StoryCamera, progress: float) -> void:
	# Only the renderer gets this shot. The camera node still drives the usual LOD, FX and controls.
	_lens = camera
	var target: Vector3
	var from: Vector3
	if _engine_bounds.has_volume():
		# Look from the keep's approach, with the engines in front of its walls.
		target = _engine_bounds.get_center() + Vector3(0, -1.1, 2.0)
		var distance := maxf(26.0, _engine_bounds.size.x * 1.25)
		from = target + Vector3(lerpf(-0.34, -0.24, progress), 0.44, 0.90) * distance
	else:
		target = _work_bounds.get_center() - Vector3(0, 1, 0)
		var distance := maxf(30.0, maxf(_work_bounds.size.x, _work_bounds.size.z) * 1.15)
		from = target + Vector3(0.72, 0.67, lerpf(-0.34, -0.24, progress)) * distance
		from.y = maxf(from.y, World.ground(from.x, from.z) + World.built(from.x, from.z) + 1.5)
	camera.force_update_transform()
	RenderingServer.camera_set_transform(camera.get_camera_rid(), Transform3D(Basis.IDENTITY, from).looking_at(target))

func _restore_camera() -> void:
	if is_instance_valid(_lens):
		RenderingServer.camera_set_transform(_lens.get_camera_rid(), _lens.get_camera_transform())
	_lens = null

static func _draw_part(part: Part, x: float) -> void:
	var progress := smoothstep(0.0, 1.0, x)
	if part.action in ["dig", "courses"]:
		var course := floorf(progress * 13.0) * 0.43 + 0.10
		part.mesh.set_instance_shader_parameter("assembly", Vector3(float(part.action == "dig"), progress, course))
		return
	part.mesh.visible = part.laid_out or x > 0.0
	if not part.mesh.visible:
		return
	var turn := Basis(part.axis, part.tilt * (1.0 - progress))
	var shift := 1.0 - progress
	if part.action == "drive":
		turn = Basis(part.axis, part.tilt * (1.0 - smoothstep(0.0, 0.66, x)))
		shift = 1.0 - smoothstep(0.62, 1.0, x)
		shift *= 1.0 - 0.32 * smoothstep(0.65, 0.72, x)
	elif part.action == "drape":
		var stretch := lerpf(0.15, 1.0, progress)
		turn = Basis.from_scale(Vector3(1, stretch, 1))
		part.pivot.y = part.mesh.mesh.get_aabb().end.y
	part.mesh.transform = Transform3D(turn, part.pivot - turn * part.pivot + part.offset * shift) * part.rest

func _impact(at: Vector3, stake: bool) -> void:
	if _elapsed - _last_knock < (0.14 if _busy else 0.085):
		return
	_last_knock = _elapsed
	var ground := Vector3(at.x, World.ground(at.x, at.z) + 0.14, at.z)
	if World.water(at.x, at.z) < 0.2:
		for i in (1 if _busy else 3):
			var wind := Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(0.32, 0.74), _rng.randf_range(-0.7, 0.7))
			_fx._puff(Fx.DUST, ground + wind * 0.23, wind, 0.23, 1.15 if stake else 1.65,
				_rng.randf_range(0.42, 0.64), 0.23, Color(0.30, 0.24, 0.17))
	for voice in _voices:
		if not voice.playing:
			voice.global_position = ground
			voice.pitch_scale = _rng.randf_range(0.80, 1.05) if stake else _rng.randf_range(0.62, 0.81)
			voice.play()
			break

static func _work(u: Unit, at: Vector3, phase: float, weight: float) -> void:
	# Sample the existing overhead swing and apply it only to the already drawn skeleton.
	# The joints are put back immediately, so the simulation never sees a working pose.
	var joints: Array[Node3D] = [u.body, u.torso, u.arm_r, u.elbow_r, u.weapon]
	var saved := joints.map(func(joint: Node3D) -> Transform3D: return joint.transform)
	var swing: Dictionary = Unit.MOVES.overhead
	var pose := u._stance()
	u._keyed(pose, swing.keys, fposmod(phase, 1.0) * float(swing.end), swing.end)
	var direction := at - u.position
	if direction.length_squared() > 0.16:
		u.body.rotation.y += angle_difference(u.rotation.y, atan2(direction.x, direction.z)) * weight
	u.torso.rotation.x = lerpf(u.torso.rotation.x, pose[Unit.LEAN] + 0.16, weight)
	var arm := Basis.from_euler(Vector3(pose[Unit.RX], pose[Unit.RY], pose[Unit.RZ])) * Basis(Vector3.RIGHT, Unit._swivel(pose[Unit.RB]))
	u.arm_r.basis = u.arm_r.basis.slerp(arm, weight)
	u.elbow_r.rotation.x = lerpf(u.elbow_r.rotation.x, -pose[Unit.RB], weight)
	if u.weapon.get_parent() == u.elbow_r:
		var aim := (u.arm_r.basis * u.elbow_r.basis).inverse() * Basis.from_euler(Vector3(pose[Unit.WP], pose[Unit.WY], 0))
		u.weapon.basis = u.weapon.basis.slerp(aim, weight)
	u.flesh.follow(u)
	for i in joints.size():
		joints[i].transform = saved[i]

func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed and event.button_index <= MOUSE_BUTTON_MIDDLE) or (event is InputEventScreenTouch and event.pressed):
		finish()

func finish() -> void:
	_restore_camera()
	for site in _sites:
		if is_instance_valid(site.node) and not site.node.is_queued_for_deletion():
			site.display.hide()
			site.display.queue_free()
			for child in site.originals:
				child.show()
		if is_instance_valid(site.worker) and site.worker.rig.visible:
			var rest := site.worker.body.transform
			site.worker.flesh.follow(site.worker)
			site.worker.body.transform = rest
	_sites.clear()
	queue_free()
