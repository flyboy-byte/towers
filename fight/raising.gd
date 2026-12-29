class_name Raising
extends Node3D
# Opening build scene before the battle clock starts. Looks only: crews move only in
# drawing, and nothing here touches simulated positions, ticks or Luck.

const STAKE_VERTICES := 71   # Fieldworks._stakes: 3 rings and 2 caps of 8, then 3 rings of 7
const STAKE_INDICES := 228
const MAX_CREW := 18
const BUSY_CREW := 8
const MAX_LEN := 13.8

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
	var top_h := 4.0

class Worker:
	var unit: Unit
	var home_pos := Vector3.ZERO
	var home_yaw := 0.0
	var work_a := Vector3.ZERO      # start point along piece (walking end -> end)
	var work_b := Vector3.ZERO      # end point along piece
	var face_at := Vector3.ZERO     # look toward this side of the work
	var phase_off := 0.0
	var style := ""                 # dig, drive, heave, assemble, scatter
	var touched := false

class Site:
	var node: Node3D
	var display: Node3D
	var originals: Array[Node3D] = []
	var parts: Array[Part] = []
	var frame: Transform3D
	var p: Dictionary
	var is_keep := false
	var start := 0.0
	var end := 1.0
	var crew: Array[Worker] = []
	var center := Vector3.ZERO
	var span_len := 4.0
	var last_puff := -1.0

var _keep_sites: Array[Site] = []
var _field_sites: Array[Site] = []
var _all_sites: Array[Site] = []
var _pan_stops: Array = []          # [{t, want, yaw, pitch, dist}]
var _rng := RandomNumberGenerator.new()
var _fx: Fx
var _soil_and_stone: ShaderMaterial
var _voices: Array[AudioStreamPlayer3D] = []
var _last_knock := -1.0
var _elapsed := 0.0
var _length := 8.0
var _busy := false
var _low_q := false
var _active := false
var _start_frame := 0
var _lens: StoryCamera = null       # kept for Intent._draw_field compatibility
var _cam: StoryCamera
var _on_done: Callable
var _hint_layer: CanvasLayer
var _army_want := Vector3.ZERO
var _army_yaw := 0.0
var _army_pitch := 0.55
var _army_dist := 32.0
var _keep_end := 0.0
var _rise_start := 6.5

func active() -> bool:
	return _active

func begin(bought: Array, keeps: Array, men: Array[Unit], fx: Fx, camera: StoryCamera, lead_team := -1, on_done := Callable()) -> bool:
	_fx = fx
	_cam = camera
	_on_done = on_done
	_rng.seed = 0xA55E4B1
	_start_frame = Engine.get_process_frames()

	# Filter out enemy caltrops not yet discovered by a human commander.
	var visible_bought: Array = []
	var total_stakes := 0
	var total_len := 0.0
	for pair: Array in bought:
		var p: Dictionary = pair[0]
		if lead_team >= 0 and int(p.team) != lead_team and p.type == "caltrops" and not p.get("found", false):
			continue
		visible_bought.append(pair)
		var wlen := clampf(float(p.half) * 2.0, 2.0, 20.0)
		total_len += wlen
		if p.type == "stakes":
			total_stakes += int(wlen / 0.42)

	if visible_bought.is_empty() and keeps.is_empty():
		queue_free()
		return false

	_busy = visible_bought.size() > 9 or total_stakes > 100
	_low_q = Quality.level == Quality.LOW
	_compute_length(visible_bought.size(), total_len, not keeps.is_empty())

	# Prepare keep pieces (fast time-lapse, no crews)
	var k_left := INF
	var k_right := -INF
	for pair: Array in keeps:
		k_left = minf(k_left, float(pair[0].x))
		k_right = maxf(k_right, float(pair[0].x))
	for pair: Array in keeps:
		var site := _prepare(pair[0], pair[1], true)
		if site == null:
			continue
		var frac := (float(pair[0].x) - k_left) / maxf(k_right - k_left, 1.0)
		site.start = frac * (_keep_end * 0.34)
		site.end = minf(_keep_end, site.start + _keep_end * 0.66)
		_keep_sites.append(site)
		_all_sites.append(site)

	# Prepare bought field/siege works, ordered left-to-right for smooth panning
	var sorted_bought := visible_bought.duplicate()
	sorted_bought.sort_custom(func(a: Array, b: Array) -> bool:
		if absf(float(a[0].x) - float(b[0].x)) > 0.5:
			return float(a[0].x) < float(b[0].x)
		return float(a[0].z) < float(b[0].z))

	var used := {}
	var crew_cap := BUSY_CREW if _busy else (12 if _low_q else MAX_CREW)
	var crew_used := 0
	for pair: Array in sorted_bought:
		var site := _prepare(pair[0], pair[1], false)
		if site == null:
			continue
		_field_sites.append(site)
		_all_sites.append(site)

	if _all_sites.is_empty():
		queue_free()
		return false

	_schedule_field_sites()

	for site in _field_sites:
		var room := crew_cap - crew_used
		if room > 0:
			_assign_crew(site, men, used, room)
			crew_used += site.crew.size()

	# Save army opening framing for smooth handover at the end
	_compute_army_view(men)
	_build_camera_path()

	# Audio voices for wood/earth knocks (reuses foley bank)
	if fx and fx.snd and fx.snd.enabled:
		for i in 4:
			var voice := AudioStreamPlayer3D.new()
			voice.stream = fx.snd._banks["clang"][2]
			voice.bus = Sound.BUS_NAME
			voice.unit_size = 14.0
			voice.max_distance = 115.0
			voice.volume_db = -14.5
			add_child(voice)
			_voices.append(voice)

	_make_hint()

	if _cam:
		_cam.manual = false
		_cam.guided = true
		var first: Dictionary = _pan_stops[0]
		_cam.want = first.want
		_cam.focus = first.want
		_cam.drift = Vector3.ZERO
		_cam.yaw = first.yaw
		_cam.pitch = first.pitch
		_cam.dist = first.dist

	_active = true
	_elapsed = 0.0
	_apply_frame(0.0, {})
	return true

func _compute_length(n_field: int, total_len: float, has_keep: bool) -> void:
	if n_field == 0:
		_length = 5.4
		_keep_end = 3.9
		_rise_start = 3.8
		return
	if n_field == 1 and total_len <= 5.0:
		_length = 5.2 + (1.6 if has_keep else 0.0)
	elif n_field == 1:
		# e.g. one 16 m ditch -> ~8.6 s
		_length = clampf(5.0 + (total_len - 4.0) * 0.30, 5.2, 9.6) + (1.6 if has_keep else 0.0)
	else:
		_length = 6.2 + minf(n_field - 1, 5) * 1.1 + minf(total_len, 40.0) * 0.05 + (1.6 if has_keep else 0.0)
	if _busy:
		_length = clampf(_length * 0.80, 5.0, 10.5)
	else:
		_length = clampf(_length, 5.0, MAX_LEN)
	_keep_end = minf(2.7, _length * 0.25) if has_keep else 0.0
	_rise_start = _length - (1.15 if _length < 6.0 else 1.55)

func _schedule_field_sites() -> void:
	var n := _field_sites.size()
	if n == 0:
		return
	var field_start := 0.85 if not _keep_sites.is_empty() else 0.05
	var field_end := _rise_start + 0.15
	var avail := maxf(2.5, field_end - field_start)
	if n == 1:
		_field_sites[0].start = field_start
		_field_sites[0].end = field_end
		return
	# Overlapping windows so crews arrive just before the camera reaches each piece.
	var span := clampf(avail * 0.62, 3.6, 6.2)
	var stagger := (avail - span) / maxf(1.0, float(n - 1))
	for i in n:
		var s := field_start + float(i) * stagger
		_field_sites[i].start = s
		_field_sites[i].end = minf(field_end, s + span)

func _prepare(p: Dictionary, node: Node3D, is_keep: bool) -> Site:
	var site := Site.new()
	site.node = node
	site.p = p
	site.is_keep = is_keep
	site.span_len = float(p.half) * 2.0
	site.display = Node3D.new()
	node.add_child(site.display)
	var mirrored: float = signf(p.along.cross(p.across))
	if mirrored == 0.0:
		mirrored = 1.0
	site.center = Vector3(p.x, World.ground(p.x, p.z), p.z)
	site.frame = Transform3D(Basis(Vector3(p.along.x, 0, p.along.y) * mirrored, Vector3.UP,
		Vector3(p.across.x, 0, p.across.y)), site.center)
	for child: Node3D in node.get_children():
		if child != site.display and child.visible and not child.is_queued_for_deletion():
			site.originals.append(child)
	if site.originals.is_empty():
		site.display.queue_free()
		return null
	var body: MeshInstance3D
	var roller := node as Engines.Roller
	if roller:
		body = site.originals[roller.wheels.size() + roller.hung.size()]
		site.frame = Transform3D.IDENTITY
	else:
		body = site.originals[0]
	match p.type:
		"stakes":
			_stakes(site, body, int(p.half * 2.0 / 0.42))
		"ditch", "wall", "tower", "gate":
			_earth_or_stone(site, body, p.type == "ditch", is_keep)
		"ram", "belfry":
			_engine(site, body, roller, p.type == "ram")
		"ladder":
			var ladder := _part(site, body, 0.04, 0.90, true)
			ladder.laid_out = true
			ladder.tilt = 0.72
			ladder.pivot = site.frame * Vector3(0, 0, -p.deep)
			ladder.offset = site.frame.basis * Vector3(0, 0.45, p.deep * 1.65)
		"caltrops":
			var scatter := _part(site, body, 0.08, 0.78, false)
			scatter.offset = site.frame.basis * Vector3(0, 0.85, 0.42)
		_:
			var heave := _part(site, body, 0.04, 0.88, true)
			heave.laid_out = true
			heave.tilt = 0.72 if p.type == "wagons" else 1.15
			heave.offset = site.frame.basis * Vector3(0, 0.14, 0.34)
			if roller:
				for w: Array in roller.wheels:
					var wheel := _part(site, w[0], 0.25, 0.78, true)
					wheel.axis = Vector3.RIGHT
					wheel.pivot = wheel.rest.origin
					wheel.tilt = -1.2
					wheel.offset = Vector3(signf(wheel.pivot.x) * 0.52, 0.08, 0.45)
	for child: Node3D in site.originals:
		if child != body and not roller:
			if child is MeshInstance3D:
				var flag := _part(site, child, 0.78, 0.98, false)
				flag.pivot = child.position
				flag.tilt = 1.35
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
	var stride := ceili(count / 6.0) if (_busy or (_low_q and count > 24)) else 1
	for i in range(0, count, stride):
		var stop := mini(count, i + stride)
		var t := float(i) / maxf(1.0, float(count))
		var start := 0.02 + t * 0.68
		var span := 0.28 if _busy else 0.22
		var part := _part(site, body, start, minf(0.96, start + span), true,
			_slice(arrays, indices.slice(i * STAKE_INDICES, stop * STAKE_INDICES), i * STAKE_VERTICES, stop * STAKE_VERTICES))
		part.pivot = positions[i * STAKE_VERTICES + 27]
		part.tilt = -0.82
		part.offset = Vector3.UP * 0.38
		part.action = "drive"
		part.laid_out = true
	var ties := _part(site, body, 0.80, 0.98, false,
		_slice(arrays, indices.slice(count * STAKE_INDICES), count * STAKE_VERTICES, positions.size()))
	ties.offset = site.frame.basis * Vector3(0.0, 0.20, 0.50)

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

func _earth_or_stone(site: Site, body: MeshInstance3D, ditch: bool, is_keep: bool) -> void:
	if _soil_and_stone == null:
		var code := Mason.skin.shader.code
		code = code.replace("void vertex() {", """
instance uniform vec4 assembly = vec4(0.0);
varying float above_turf;
varying float dig_v;
varying float dig_edge;
void vertex() {
	above_turf = VERTEX.y - CUSTOM0.x;
	dig_v = 1.0;
	dig_edge = 0.0;
	if (assembly.x > 0.5 && assembly.x < 1.5) {
		float dig = clamp((assembly.y * 1.32 - CUSTOM0.y) / 0.32, 0.0, 1.0);
		dig = dig * dig * (3.0 - 2.0 * dig);
		dig_v = dig;
		VERTEX.y = CUSTOM0.x + mix(0.025, above_turf, dig);
		dig_edge = 1.0 - smoothstep(0.0, 0.25, abs(dig - 0.5));
	}
""")
		code = code.replace("void fragment() {", """
void fragment() {
	if (assembly.x < 0.5 && above_turf > assembly.z) {
		discard;
	}
""")
		code = code.replace("ALBEDO = c;", """
	ALBEDO = c;
	if (assembly.x < 0.5) {
		float band = smoothstep(assembly.z - 0.58, assembly.z, above_turf) * assembly.w;
		ALBEDO = mix(ALBEDO, vec3(0.96, 0.90, 0.78), band * 0.56);
		EMISSION = vec3(0.22, 0.19, 0.14) * band;
	} else if (assembly.x < 1.5) {
		// Undug earth starts blended like linear-space meadow sod, then breaks open into fresh brown soil.
		float broken = smoothstep(0.02, 0.22, dig_v);
		vec3 sod = vec3(0.058, 0.074, 0.024) * (0.78 + 0.44 * blot.r);
		ALBEDO = mix(sod, ALBEDO, broken);
		if (dig_edge > 0.01) {
			ALBEDO = mix(ALBEDO, vec3(0.08, 0.055, 0.032), dig_edge * 0.45);
		}
	}
""")
		var shader := Shader.new()
		shader.code = code
		_soil_and_stone = Mason.skin.duplicate()
		_soil_and_stone.shader = shader
		for uniform: Dictionary in Mason.skin.shader.get_shader_uniform_list():
			_soil_and_stone.set_shader_parameter(uniform.name, Mason.skin.get_shader_parameter(uniform.name))

	var arrays := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var inv := site.frame.affine_inverse()
	var half_len := maxf(float(site.p.half), 0.5)
	var packed := PackedFloat32Array()
	packed.resize(verts.size() * 2)
	var max_h := 0.5
	for i in verts.size():
		var v := verts[i]
		var gy := World.ground(v.x, v.z)
		var lx := (inv * v).x
		var along01 := clampf((lx + half_len) / (half_len * 2.0), 0.0, 1.0)
		packed[i * 2] = gy
		packed[i * 2 + 1] = along01
		max_h = maxf(max_h, v.y - gy)
	arrays[Mesh.ARRAY_CUSTOM0] = packed

	var part := _part(site, body, 0.0, 0.98, false,
		_mesh(arrays, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	part.mesh.material_override = _soil_and_stone
	part.mesh.set_instance_shader_parameter("crooked", body.get_instance_shader_parameter("crooked"))
	part.mesh.extra_cull_margin = 1.5
	part.top_h = max_h
	part.action = "dig" if ditch else ("keep" if is_keep else "courses")
	var marks := [0.22, 0.48, 0.74] if is_keep else [0.20, 0.42, 0.64, 0.84]
	for fraction: float in marks:
		var impact := Part.new()
		impact.end = fraction
		impact.knock = true
		impact.action = part.action
		var fx_x := lerpf(-half_len * 0.85, half_len * 0.85, fraction)
		impact.pivot = site.frame * Vector3(fx_x, 0, 0)
		site.parts.append(impact)

func _engine(site: Site, body: MeshInstance3D, roller: Engines.Roller, ram: bool) -> void:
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
		var part := _part(site, body, [0.02, 0.44, 0.70][i], [0.46, 0.74, 0.99][i], true, _mesh(arrays))
		match i:
			0:
				part.tilt = 0.92
				part.pivot = Vector3(0, 0.37, 0)
				part.offset = Vector3(0, 0.22, 0.0)
			1:
				part.offset = Vector3(0, 0.72, 0.60)
			2:
				part.action = "drape"
				part.offset = Vector3(0, 0.32, 0.0)
	for w: Array in roller.wheels:
		var wheel := _part(site, w[0], 0.28, 0.66, true)
		wheel.axis = Vector3.RIGHT
		wheel.pivot = wheel.rest.origin
		wheel.tilt = -1.5
		wheel.offset = Vector3(signf(wheel.pivot.x) * 0.78, 0.10, 0.76)
	for h: Array in roller.hung:
		var beam := _part(site, h[0], 0.36, 0.68, false)
		beam.offset = Vector3(0, -0.42, 0.88)
	for child: Node3D in site.originals.slice(roller.wheels.size() + roller.hung.size() + 1):
		var flag := _part(site, child, 0.84, 0.99, false)
		flag.pivot = flag.rest.origin
		flag.tilt = 1.10

func _assign_crew(site: Site, men: Array[Unit], used: Dictionary, room: int) -> void:
	var p := site.p
	var want_n := 2
	match p.type:
		"ditch": want_n = clampi(roundi(site.span_len / 3.2), 2, 5)
		"stakes": want_n = clampi(roundi(site.span_len / 3.5), 2, 5)
		"barricade": want_n = clampi(roundi(site.span_len / 3.0), 2, 4)
		"wagons": want_n = clampi(roundi(site.span_len / 2.2), 2, 4)
		"ram", "belfry": want_n = 4
		"mantlet", "ladder", "caltrops": want_n = 2
	if p.type == "ditch":
		want_n = clampi(roundi(site.span_len / 3.2), 2, 5)
	if _busy:
		want_n = mini(want_n, 2)
	elif _low_q:
		want_n = mini(want_n, 5 if p.type == "ditch" else 4)
	want_n = mini(want_n, room)

	var frame := site.node.transform if p.get("moves", false) else site.frame
	var half := float(p.half)
	var deep := float(p.deep)
	var inv := frame.affine_inverse()

	# Find nearest eligible foot soldiers from this team within 18 m
	var candidates: Array = []
	for u in men:
		if u.team != p.team or not u.visible or not u.alive() or u.mounted or not u.flesh or used.has(u):
			continue
		if u.kind in ["standard", "surgeon", "ballista", "drummer"]:
			continue
		var local := inv * u.position
		var near := Vector2(clampf(local.x, -half, half), clampf(local.z, -deep, deep))
		var d := near.distance_to(Vector2(local.x, local.z))
		if d > 18.0:
			continue
		# Prefer melee foot over archers/crossbows/sergeants
		var pen := 4.0 if u.kind in ["archer", "crossbow", "sergeant"] else 0.0
		candidates.append([d + pen, local.x, u])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if candidates.size() > want_n:
		candidates = candidates.slice(0, want_n)
	# Order chosen men left-to-right to avoid crossing paths
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))

	var count := candidates.size()
	if count == 0:
		return

	var style := "heave"
	match p.type:
		"ditch": style = "dig"
		"stakes": style = "drive"
		"ram", "belfry": style = "assemble"
		"caltrops": style = "scatter"

	for i in count:
		var u: Unit = candidates[i][2]
		used[u] = true
		var w := Worker.new()
		w.unit = u
		w.home_pos = u.position
		w.home_yaw = u.rotation.y
		w.phase_off = float(i) * 0.37 + _rng.randf_range(0.0, 0.25)
		w.style = style
		if p.type in ["ram", "belfry"]:
			var side_sign := -1.0 if i % 2 == 0 else 1.0
			var z_slot := -deep * 0.45 if i < 2 else deep * 0.55
			var wp := frame * Vector3(side_sign * (half + 0.65), 0.0, z_slot)
			wp.y = World.ground(wp.x, wp.z)
			w.work_a = wp
			w.work_b = wp
			w.face_at = frame * Vector3(0.0, 0.0, z_slot * 0.5)
		elif p.type == "ditch":
			# Stand right along the outer lip so diggers are unobstructed in front of the bank.
			var seg_a := lerpf(-half + 0.45, half - 0.45, float(i) / count)
			var seg_b := lerpf(-half + 0.45, half - 0.45, float(i + 1) / count)
			var lip_z := -deep - 0.42
			w.work_a = _on_ground(frame * Vector3(seg_a, 0.0, lip_z))
			w.work_b = _on_ground(frame * Vector3(seg_b, 0.0, lip_z))
			w.face_at = _on_ground(frame * Vector3((seg_a + seg_b) * 0.5, 0.0, 0.0))
		elif p.type == "stakes":
			var seg_a := lerpf(-half + 0.45, half - 0.45, float(i) / count)
			var seg_b := lerpf(-half + 0.45, half - 0.45, float(i + 1) / count)
			var stand_z := deep + 0.72
			w.work_a = _on_ground(frame * Vector3(seg_a, 0.0, stand_z))
			w.work_b = _on_ground(frame * Vector3(seg_b, 0.0, stand_z))
			w.face_at = _on_ground(frame * Vector3((seg_a + seg_b) * 0.5, 0.0, 0.0))
		else:
			var fx_x := 0.0 if count == 1 else lerpf(-half * 0.68, half * 0.68, float(i) / maxf(1.0, float(count - 1)))
			var stand_z := deep + 0.78
			var wp := _on_ground(frame * Vector3(fx_x, 0.0, stand_z))
			w.work_a = wp
			w.work_b = wp
			w.face_at = _on_ground(frame * Vector3(fx_x, 0.0, 0.0))
		site.crew.append(w)

static func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, World.ground(p.x, p.z), p.z)

func _compute_army_view(men: Array[Unit]) -> void:
	var sum := Vector3.ZERO
	var n := 0
	for u in men:
		if u.alive() and u.visible:
			sum += u.position
			n += 1
	_army_want = sum / maxi(n, 1)
	var spread := 14.0
	for u in men:
		if u.alive() and u.visible:
			spread = maxf(spread, u.position.distance_to(_army_want))
	_army_yaw = _cam.yaw if _cam else 0.0
	_army_pitch = clampf(_cam.pitch if _cam else 0.55, 0.45, 0.72)
	_army_dist = clampf(maxf(_cam.dist if _cam else 30.0, spread * 1.45), 24.0, 72.0)

func _build_camera_path() -> void:
	_pan_stops.clear()
	var is_keep_battle := not _keep_sites.is_empty()

	if is_keep_battle:
		# Sweep briskly past the rising keep walls, towers and gate from the attacker side.
		var k_min := Vector3(INF, 0, INF)
		var k_max := Vector3(-INF, 0, -INF)
		for ks in _keep_sites:
			k_min.x = minf(k_min.x, ks.center.x - float(ks.p.half))
			k_max.x = maxf(k_max.x, ks.center.x + float(ks.p.half))
			k_min.z = minf(k_min.z, ks.center.z)
			k_max.z = maxf(k_max.z, ks.center.z)
		var k_mid := (k_min + k_max) * 0.5
		k_mid.y = World.ground(k_mid.x, k_mid.z) + 1.8
		var span := maxf(16.0, k_max.x - k_min.x)
		var k_dist := clampf(span * 0.78, 22.0, 46.0)
		# Camera looks from attacker side (+z) toward keep (-z): yaw ~ PI
		_pan_stops.append({"t": 0.0, "want": k_mid + Vector3(-span * 0.22, 0.0, 0.0), "yaw": PI + 0.34, "pitch": 0.36, "dist": k_dist})
		_pan_stops.append({"t": _keep_end * 0.92, "want": k_mid + Vector3(span * 0.18, 0.0, 0.0), "yaw": PI - 0.30, "pitch": 0.34, "dist": k_dist * 0.94})

	var n := _field_sites.size()
	if n == 1:
		var s := _field_sites[0]
		var yaw_base := _front_yaw(s.p, is_keep_battle)
		if s.span_len >= 7.0:
			var a := _on_ground(s.frame * Vector3(-float(s.p.half) * 0.78, 0.0, 0.0)) + Vector3(0, 0.5, 0)
			var b := _on_ground(s.frame * Vector3(float(s.p.half) * 0.78, 0.0, 0.0)) + Vector3(0, 0.5, 0)
			var d := clampf(12.5 + s.span_len * 0.18, 13.0, 17.0)
			_pan_stops.append({"t": _keep_end if is_keep_battle else 0.0, "want": a, "yaw": yaw_base + 0.32, "pitch": 0.40, "dist": d})
			_pan_stops.append({"t": _rise_start, "want": b, "yaw": yaw_base - 0.32, "pitch": 0.38, "dist": d})
		else:
			var d := 12.5 if s.p.type in ["ram", "belfry"] else 10.5
			var c := s.center + Vector3(0, 0.9 if s.p.type in ["ram", "belfry"] else 0.5, 0)
			_pan_stops.append({"t": _keep_end if is_keep_battle else 0.0, "want": c, "yaw": yaw_base + 0.45, "pitch": 0.36, "dist": d})
			_pan_stops.append({"t": _rise_start, "want": c, "yaw": yaw_base - 0.35, "pitch": 0.38, "dist": d * 1.05})
	elif n > 1:
		var t0 := _keep_end + 0.4 if is_keep_battle else 0.0
		var t1 := _rise_start
		for i in n:
			var s := _field_sites[i]
			var frac := float(i) / maxf(1.0, float(n - 1))
			var t := lerpf(t0, t1, frac)
			var yaw_base := _front_yaw(s.p, is_keep_battle)
			var d := 18.0 if s.p.type in ["ram", "belfry"] else clampf(11.0 + s.span_len * 0.38, 12.0, 19.0)
			var y_off := 1.4 if s.p.type in ["ram", "belfry"] else 0.5
			_pan_stops.append({"t": t, "want": s.center + Vector3(0, y_off, 0), "yaw": yaw_base + lerpf(0.28, -0.28, frac), "pitch": 0.38 if s.p.type not in ["ram", "belfry"] else 0.34, "dist": d})

	if _pan_stops.is_empty():
		_pan_stops.append({"t": 0.0, "want": _army_want, "yaw": _army_yaw, "pitch": _army_pitch, "dist": _army_dist})
	# Final smooth rise and handover to the army view
	_pan_stops.append({"t": _length, "want": _army_want, "yaw": _army_yaw, "pitch": _army_pitch, "dist": _army_dist})

static func _front_yaw(p: Dictionary, is_keep_battle: bool) -> float:
	if is_keep_battle:
		# Look from attacker approach (+z) across engines toward keep (-z)
		return PI
	# Stand slightly on the front (-across) side looking back across the piece toward the army behind it.
	var front := Vector2(-float(p.across.x), -float(p.across.y))
	return atan2(front.x, -front.y)

func _make_hint() -> void:
	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 20
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_layer.add_child(root)
	var lbl := Label.new()
	lbl.text = "Press any key, click or tap to skip"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lbl.offset_top = -38
	lbl.offset_bottom = -12
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.91, 0.80, 0.86))
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.03, 0.90))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lbl)
	add_child(_hint_layer)

func advance(delta: float, near: Dictionary = {}, camera: StoryCamera = null) -> void:
	if not _active:
		return
	_elapsed += maxf(delta, 0.0)
	if camera:
		_cam = camera
	if _elapsed >= _length:
		finish()
		return
	_apply_frame(_elapsed, near)

func _apply_frame(clock: float, near: Dictionary) -> void:
	if _cam and not _cam.manual:
		_aim_camera(clock)
	for site in _all_sites:
		if not is_instance_valid(site.node) or site.node.is_queued_for_deletion():
			continue
		var site_t := clampf((clock - site.start) / maxf(0.01, site.end - site.start), 0.0, 1.0)
		var build_p: float
		if site.is_keep:
			build_p = site_t
		else:
			# Crew walks out (0..0.22), works (0.22..0.78), walks back (0.78..1.0)
			build_p = clampf((site_t - 0.22) / 0.56, 0.0, 1.0)
		for part in site.parts:
			var x := clampf(inverse_lerp(part.start, part.end, build_p), 0.0, 1.0)
			if part.mesh:
				_draw_part(part, x)
			if part.knock and not part.struck and build_p >= lerpf(part.start, part.end, 0.88):
				part.struck = true
				_impact(site.node.to_global(part.pivot), part.action == "drive", part.action == "keep")
		if site.is_keep and site_t > 0.05 and site_t < 0.92 and clock - site.last_puff > 0.14:
			site.last_puff = clock
			var half := float(site.p.half)
			var along_x := lerpf(-half * 0.85, half * 0.85, site_t)
			var at := site.frame * Vector3(along_x, 0.0, -float(site.p.deep))
			_dust(at, 2, 2.2)
		elif not site.is_keep and site.p.type == "ditch" and build_p > 0.04 and build_p < 0.96 and clock - site.last_puff > (0.20 if _busy or _low_q else 0.11):
			site.last_puff = clock
			var half := float(site.p.half)
			var edge_x := lerpf(-half, half, clampf(build_p * 1.15 - 0.08, 0.0, 1.0))
			var at := site.frame * Vector3(edge_x, 0.0, 0.0)
			_dust(at, 1 if _busy or _low_q else 2, 0.90, Color(0.22, 0.16, 0.10))
		if not site.is_keep:
			_draw_crew(site, site_t, build_p, near)

func _aim_camera(clock: float) -> void:
	if _pan_stops.is_empty():
		return
	var a: Dictionary = _pan_stops[0]
	var b: Dictionary = _pan_stops[_pan_stops.size() - 1]
	for i in range(_pan_stops.size() - 1):
		var s0: Dictionary = _pan_stops[i]
		var s1: Dictionary = _pan_stops[i + 1]
		if clock >= float(s0.t) and clock <= float(s1.t):
			a = s0
			b = s1
			break
	if clock <= float(a.t):
		b = a
	var raw := inverse_lerp(float(a.t), float(b.t), clock) if float(b.t) > float(a.t) else 1.0
	var s := smoothstep(0.0, 1.0, clampf(raw, 0.0, 1.0))
	_cam.want = (a.want as Vector3).lerp(b.want as Vector3, s)
	_cam.yaw = lerp_angle(float(a.yaw), float(b.yaw), s)
	_cam.pitch = lerpf(float(a.pitch), float(b.pitch), s)
	_cam.dist = lerpf(float(a.dist), float(b.dist), s)

static func _draw_part(part: Part, x: float) -> void:
	var progress := smoothstep(0.0, 1.0, x)
	if part.action == "dig":
		part.mesh.set_instance_shader_parameter("assembly", Vector4(1.0, x, 0.0, 0.0))
		return
	if part.action in ["keep", "courses"]:
		var max_h := maxf(4.0, part.top_h + 0.4)
		var steps := 20.0 if part.action == "keep" else 13.0
		var course := (floorf(progress * steps) / steps) * max_h + 0.08 if progress < 0.995 else max_h + 2.0
		var sweep := (smoothstep(0.0, 0.12, progress) * smoothstep(1.0, 0.85, progress)) if part.action == "keep" else 0.0
		part.mesh.set_instance_shader_parameter("assembly", Vector4(0.0 if part.action == "keep" else 2.0, progress, course, sweep))
		return
	part.mesh.visible = part.laid_out or x > 0.0
	if not part.mesh.visible:
		return
	var turn := Basis(part.axis, part.tilt * (1.0 - progress))
	var shift := 1.0 - progress
	if part.action == "drive":
		turn = Basis(part.axis, part.tilt * (1.0 - smoothstep(0.0, 0.64, x)))
		shift = 1.0 - smoothstep(0.60, 1.0, x)
		shift *= 1.0 - 0.34 * smoothstep(0.64, 0.72, x)
	elif part.action == "drape":
		var stretch := lerpf(0.15, 1.0, progress)
		turn = Basis.from_scale(Vector3(1, stretch, 1))
		part.pivot.y = part.mesh.mesh.get_aabb().end.y
	part.mesh.transform = Transform3D(turn, part.pivot - turn * part.pivot + part.offset * shift) * part.rest

func _draw_crew(site: Site, site_t: float, build_p: float, near: Dictionary) -> void:
	for w in site.crew:
		var u := w.unit
		if not is_instance_valid(u) or not u.flesh or not near.has(u) or site_t <= 0.0 or site_t >= 1.0:
			continue
		w.touched = true
		var pos: Vector3
		var yaw: float
		var walk_phase := 0.0
		var work_phase := 0.0
		var walking := false
		if site_t < 0.22:
			var k := smoothstep(0.0, 1.0, site_t / 0.22)
			pos = w.home_pos.lerp(w.work_a, k)
			var dir := w.work_a - w.home_pos
			yaw = atan2(dir.x, dir.z) if dir.length_squared() > 0.02 else w.home_yaw
			walk_phase = (site_t * 14.0 + w.phase_off) * TAU
			walking = dir.length_squared() > 0.04
		elif site_t <= 0.78:
			pos = w.work_a.lerp(w.work_b, build_p)
			var look_target := w.face_at + (w.work_a.lerp(w.work_b, build_p) - w.work_a.lerp(w.work_b, 0.5))
			var dir := look_target - pos
			yaw = atan2(dir.x, dir.z) if dir.length_squared() > 0.02 else w.home_yaw
			work_phase = fposmod(_elapsed * 1.45 + w.phase_off, 1.0)
		else:
			var k := smoothstep(0.0, 1.0, (site_t - 0.78) / 0.22)
			pos = w.work_b.lerp(w.home_pos, k)
			var dir := w.home_pos - w.work_b
			yaw = atan2(dir.x, dir.z) if dir.length_squared() > 0.02 else w.home_yaw
			walk_phase = (site_t * 14.0 + w.phase_off) * TAU
			walking = dir.length_squared() > 0.04
		pos.y = World.ground(pos.x, pos.z)
		if site.p.type == "ditch" and site_t > 0.78:
			# Step up and over the thrown-up bank on the walk back.
			var back_k := (site_t - 0.78) / 0.22
			pos.y += sin(clampf(back_k * 1.35, 0.0, 1.0) * PI) * 0.55
		_pose_worker(u, pos, yaw, walking, walk_phase, work_phase, w.style)

static func _pose_worker(u: Unit, pos: Vector3, yaw: float, walking: bool, walk_phase: float, work_phase: float, style: String) -> void:
	# Save joints and lift; update ONLY the drawn rig transform and skeleton bones.
	var joints: Array[Node3D] = [u.body, u.torso, u.head, u.legs[0], u.legs[1], u.knees[0], u.knees[1], u.arm_r, u.arm_l, u.elbow_r, u.elbow_l, u.weapon]
	var saved := joints.map(func(j: Node3D) -> Transform3D: return j.transform)
	var saved_lift := u._lift
	u._lift = 0.0
	u.rig.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(u.scale * Figure.SLIM), pos + Vector3(0, Terrain.overhang(pos.x, pos.z), 0))
	u.body.basis = Basis.IDENTITY
	u.body.position.y = 0.0
	if walking:
		var s := sin(walk_phase)
		u.legs[0].rotation = Vector3(-s * 0.42, 0, 0)
		u.legs[1].rotation = Vector3(s * 0.42, 0, 0)
		u.knees[0].rotation = Vector3(maxf(0.0, cos(walk_phase + 0.4)) * 0.52 + 0.06, 0, 0)
		u.knees[1].rotation = Vector3(maxf(0.0, -cos(walk_phase + 0.4)) * 0.52 + 0.06, 0, 0)
		u.torso.basis = Basis.from_euler(Vector3(0.10, -s * 0.09, 0)).orthonormalized()
		u.head.rotation = Vector3(-0.04, 0, 0)
		u.arm_r.basis = Basis.from_euler(Vector3(-0.28 + s * 0.20, 0, 0)).orthonormalized()
		u.elbow_r.rotation = Vector3(-0.55, 0, 0)
		u.arm_l.basis = Basis.from_euler(Vector3(-0.18 - s * 0.22, 0, 0)).orthonormalized()
		u.elbow_l.rotation = Vector3(-0.42, 0, 0)
	elif style == "dig":
		# Bend forward, plunge down, scoop and heave earth back toward the bank.
		var cyc := sin(work_phase * TAU)
		var scoop := maxf(0.0, sin((work_phase - 0.15) * TAU))
		u.legs[0].rotation = Vector3(-0.28, 0, 0)
		u.legs[1].rotation = Vector3(0.24, 0, 0)
		u.knees[0].rotation = Vector3(0.46, 0, 0)
		u.knees[1].rotation = Vector3(0.32, 0, 0)
		u.torso.basis = Basis.from_euler(Vector3(0.46 + 0.26 * cyc, -0.18 * scoop, 0)).orthonormalized()
		u.head.rotation = Vector3(-0.24, 0.12 * scoop, 0)
		u.arm_r.basis = Basis.from_euler(Vector3(-1.05 - 0.42 * cyc, -0.12 * scoop, -0.06)).orthonormalized()
		u.elbow_r.rotation = Vector3(-0.72 + 0.34 * scoop, 0, 0)
		u.arm_l.basis = Basis.from_euler(Vector3(-0.88 - 0.32 * cyc, 0.22, 0.08)).orthonormalized()
		u.elbow_l.rotation = Vector3(-0.62 + 0.28 * scoop, 0, 0)
		if u.weapon.get_parent() == u.elbow_r:
			u.weapon.basis = Basis.from_euler(Vector3(-1.15 - 0.30 * cyc, 0, 0)).orthonormalized()
	elif style == "heave":
		# Braced two-handed push/lift pulsing against wagons, barricades and mantlets.
		var push := 0.5 - 0.5 * cos(work_phase * TAU)
		u.legs[0].rotation = Vector3(-0.42, 0, 0)
		u.legs[1].rotation = Vector3(0.34, 0, 0)
		u.knees[0].rotation = Vector3(0.56, 0, 0)
		u.knees[1].rotation = Vector3(0.28, 0, 0)
		u.torso.basis = Basis.from_euler(Vector3(0.34 + 0.18 * push, 0, 0)).orthonormalized()
		u.head.rotation = Vector3(-0.22, 0, 0)
		u.arm_r.basis = Basis.from_euler(Vector3(-1.15 - 0.22 * push, 0.12, -0.08)).orthonormalized()
		u.elbow_r.rotation = Vector3(-0.48 + 0.25 * push, 0, 0)
		u.arm_l.basis = Basis.from_euler(Vector3(-1.12 - 0.22 * push, -0.12, 0.08)).orthonormalized()
		u.elbow_l.rotation = Vector3(-0.48 + 0.25 * push, 0, 0)
	elif style == "scatter":
		var toss := sin(work_phase * TAU)
		u.legs[0].rotation = Vector3(-0.18, 0, 0)
		u.legs[1].rotation = Vector3(0.18, 0, 0)
		u.knees[0].rotation = Vector3(0.28, 0, 0)
		u.knees[1].rotation = Vector3(0.28, 0, 0)
		u.torso.basis = Basis.from_euler(Vector3(0.28 + 0.18 * absf(toss), 0.22 * toss, 0)).orthonormalized()
		u.head.rotation = Vector3(-0.10, 0, 0)
		u.arm_r.basis = Basis.from_euler(Vector3(-0.80 - 0.45 * toss, 0.25 * toss, -0.15)).orthonormalized()
		u.elbow_r.rotation = Vector3(-0.62, 0, 0)
	else:
		# Overhead hammering/driving for stakes and siege engine assembly.
		var swing: Dictionary = Unit.MOVES.overhead
		var pose := u._stance()
		u._keyed(pose, swing.keys, work_phase * float(swing.end), swing.end)
		u.legs[0].rotation = Vector3(-0.22, 0, 0)
		u.legs[1].rotation = Vector3(0.20, 0, 0)
		u.knees[0].rotation = Vector3(0.32, 0, 0)
		u.knees[1].rotation = Vector3(0.24, 0, 0)
		u.torso.basis = Basis.from_euler(Vector3(pose[Unit.LEAN] + 0.18, 0, 0)).orthonormalized()
		u.arm_r.basis = (Basis.from_euler(Vector3(pose[Unit.RX], pose[Unit.RY], pose[Unit.RZ])) * Basis(Vector3.RIGHT, Unit._swivel(pose[Unit.RB]))).orthonormalized()
		u.elbow_r.rotation.x = -pose[Unit.RB]
		if u.weapon.get_parent() == u.elbow_r:
			u.weapon.basis = ((u.arm_r.basis * u.elbow_r.basis).inverse() * Basis.from_euler(Vector3(pose[Unit.WP], pose[Unit.WY], 0))).orthonormalized()
	u.flesh.follow(u)
	u._lift = saved_lift
	for i in joints.size():
		joints[i].transform = saved[i]

func _impact(at: Vector3, stake: bool, keep: bool) -> void:
	if _elapsed - _last_knock < (0.14 if _busy else 0.085):
		return
	_last_knock = _elapsed
	_dust(at, 1 if _busy else (2 if keep else 3), 2.1 if keep else (1.15 if stake else 1.6))
	if not keep:
		for voice in _voices:
			if not voice.playing:
				voice.global_position = Vector3(at.x, World.ground(at.x, at.z) + 0.14, at.z)
				voice.pitch_scale = _rng.randf_range(0.80, 1.05) if stake else _rng.randf_range(0.62, 0.81)
				voice.play()
				break

func _dust(at: Vector3, count: int, size: float, tint := Color(0.34, 0.28, 0.20)) -> void:
	if _fx == null or World.water(at.x, at.z) >= 0.2:
		return
	var ground := Vector3(at.x, World.ground(at.x, at.z) + 0.14, at.z)
	for i in count:
		var wind := Vector3(_rng.randf_range(-0.75, 0.75), _rng.randf_range(0.28, 0.72), _rng.randf_range(-0.75, 0.75))
		_fx._puff(Fx.DUST, ground + wind * 0.22, wind, 0.22, size,
			_rng.randf_range(0.42, 0.68), 0.22, tint)

func _input(event: InputEvent) -> void:
	if not _active or Engine.get_process_frames() == _start_frame:
		return
	var is_key: bool = event is InputEventKey and event.pressed and not event.echo
	var is_click: bool = event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	var is_tap: bool = event is InputEventScreenTouch and event.pressed
	if is_key or is_click or is_tap:
		get_viewport().set_input_as_handled()
		finish()

func finish() -> void:
	if not _active:
		return
	_active = false
	if is_instance_valid(_hint_layer):
		_hint_layer.queue_free()
		_hint_layer = null
	if _cam:
		_cam.want = _army_want
		_cam.yaw = _army_yaw
		_cam.pitch = _army_pitch
		_cam.dist = _army_dist
		_cam.guided = false
	for site in _all_sites:
		if is_instance_valid(site.node) and not site.node.is_queued_for_deletion():
			site.display.hide()
			site.display.queue_free()
			for child in site.originals:
				child.show()
		for w in site.crew:
			var u := w.unit
			if w.touched and is_instance_valid(u) and u.flesh:
				u.stand()
				var rest := u.body.transform
				u.flesh.follow(u)
				u.body.transform = rest
	_keep_sites.clear()
	_field_sites.clear()
	_all_sites.clear()
	var cb := _on_done
	_on_done = Callable()
	if cb.is_valid():
		cb.call()
	queue_free()
