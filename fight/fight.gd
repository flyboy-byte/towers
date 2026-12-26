extends Node3D
# The fight trial: every man decides for himself, several times a second.

const PER_SIDE := 80
const REACH := 1.55
const LOOPS := ["Idle", "Walking_A", "Walking_C", "Walking_Backwards", "Running_A", "Running_B",
	"Blocking", "Cheer", "Running_Strafe_Left", "Running_Strafe_Right", "Lie_Idle", "Unarmed_Idle", "2H_Melee_Idle"]
const TINT := [Color(1.0, 0.42, 0.36), Color(0.42, 0.56, 1.0)]

var men: Array[Soldier] = []
var banners: Array[Soldier] = [null, null]
var cam: Camera3D
var story := true
var focus := Vector3.ZERO
var want := Vector3.ZERO
var yaw := 0.55
var pitch := 0.28
var dist := 13.0
var shot_time := 0.0
var events: Array = []      # [time, place, weight] for the story camera
var clock := 0.0
var think := 0.0
var slow := 0.0
var blood_mesh: PlaneMesh
var blood_mats: Array[StandardMaterial3D] = []
var stains: Array[MeshInstance3D] = []
var shots: Array = []
var shot_dir := ""
var hud: Label
var mats := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.trim_prefix("--shot=")
			shots = [2.0, 14.0, 30.0, 55.0]
	seed(7 if shot_dir else int(Time.get_unix_time_from_system()))
	_build_world()
	_build_armies()
	cam = Camera3D.new()
	cam.fov = 42
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 45.0
	attrs.dof_blur_far_transition = 30.0
	attrs.dof_blur_amount = 0.05
	cam.attributes = attrs
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)

# ---------------------------------------------------------------- world
func _build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.20, 0.24, 0.33)
	sky_mat.sky_horizon_color = Color(0.72, 0.55, 0.40)
	sky_mat.ground_horizon_color = Color(0.45, 0.36, 0.28)
	sky_mat.ground_bottom_color = Color(0.12, 0.10, 0.08)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_intensity = 3.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.45, 0.36)
	env.fog_density = 0.008
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, 52, 0)
	sun.light_color = Color(1.0, 0.82, 0.60)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 512
	tex.height = 512
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.25, 0.5, 0.75])
	ramp.colors = PackedColorArray([Color(0.13, 0.09, 0.06), Color(0.22, 0.19, 0.09), Color(0.27, 0.28, 0.12)])
	tex.color_ramp = ramp
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_texture = tex
	ground_mat.uv1_scale = Vector3(6, 6, 1)
	ground_mat.roughness = 1.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	plane.material = ground_mat
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	add_child(ground)

	# grass tufts and stones give the eye a scale
	var blade := PrismMesh.new()
	blade.size = Vector3(0.22, 0.09, 0.01)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.27, 0.29, 0.11)
	blade.material = grass_mat
	_scatter(blade, 9000, 45.0, 0.04, 0.5, 1.6)
	var rock := SphereMesh.new()
	rock.radial_segments = 6
	rock.rings = 3
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.25, 0.23, 0.21)
	rock.material = rock_mat
	_scatter(rock, 250, 40.0, 0.0, 0.05, 0.3)

	blood_mesh = PlaneMesh.new()
	blood_mesh.size = Vector2(1, 1)
	for i in 3:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.seed = i + 3
		n.frequency = 0.09
		for x in 64:
			for y in 64:
				var r := Vector2(x - 32, y - 32).length() / 32.0 + n.get_noise_2d(x, y) * 0.55
				img.set_pixel(x, y, Color(0.22, 0.01, 0.01, clampf((0.75 - r) * 5.0, 0.0, 0.92)))
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.25
		blood_mats.append(m)

func _scatter(mesh: Mesh, count: int, radius: float, lift: float, lo: float, hi: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var p := Vector3(randf_range(-radius, radius), lift, randf_range(-radius, radius))
		var b := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(-0.3, 0.3))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * randf_range(lo, hi)), p))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)

# ---------------------------------------------------------------- armies
func _build_armies() -> void:
	var scenes := [load("res://chars/Knight.glb"), load("res://chars/Barbarian.glb")]
	for team in 2:
		var side := -1.0 if team == 0 else 1.0
		for i in PER_SIDE:
			var s := Soldier.new()
			s.team = team
			s.nerve = clampf(randfn(0.55, 0.2), 0.05, 1.0)
			var kind := 0 if randf() < (0.75 if team == 0 else 0.55) else 1
			var body: Node3D = scenes[kind].instantiate()
			body.scale = Vector3.ONE * randf_range(0.72, 0.8)
			s.add_child(body)
			add_child(s)
			s.anim = body.find_child("AnimationPlayer", true, false)
			_prepare(s, body, kind)
			var col := i % 20
			var row := i / 20
			s.position = Vector3((col - 9.5) * 1.55 + randf_range(-0.25, 0.25), 0, side * (13.0 + row * 1.9 + randf_range(-0.3, 0.3)))
			s.rotation.y = 0.0 if team == 0 else PI
			s.play("Idle", randf_range(0.8, 1.2))
			s.anim.seek(randf() * 1.0, true)
			men.append(s)
		var bearer: Soldier = men[men.size() - PER_SIDE + 50]
		bearer.banner = true
		bearer.nerve = 0.95
		bearer.hp = 140
		banners[team] = bearer
		_banner(bearer)

func _prepare(s: Soldier, body: Node3D, kind: int) -> void:
	for name in s.anim.get_animation_list():
		var a := s.anim.get_animation(name)
		if name in LOOPS:
			a.loop_mode = Animation.LOOP_LINEAR
		for t in range(a.get_track_count() - 1, -1, -1):  # keep our smaller heads
			if a.track_get_type(t) == Animation.TYPE_SCALE_3D and str(a.track_get_path(t)).ends_with(":head"):
				a.remove_track(t)
	var skel: Skeleton3D = body.find_child("Skeleton3D", true, false)
	if skel:
		for bone in ["head", "upperleg.l", "upperleg.r"]:
			var i := skel.find_bone(bone)
			if i >= 0:
				skel.set_bone_pose_scale(i, Vector3.ONE * 0.55 if bone == "head" else Vector3(1.0, 1.3, 1.0))
		body.position.y = 0.11
	var two_handed := randf() < 0.18
	var shields := ["Round_Shield", "Badge_Shield", "Rectangle_Shield"] if kind == 0 else ["Barbarian_Round_Shield"]
	var shield: String = "" if two_handed else (shields.pick_random() if randf() < 0.85 else "")
	var weapon := ("2H_Sword" if kind == 0 else "2H_Axe") if two_handed else ("1H_Sword" if kind == 0 else "1H_Axe")
	s.shield = shield != ""
	var bare := randf()
	for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var is_weapon: bool = n.contains("Sword") or n.contains("Axe") or n == "Mug"
		var is_shield: bool = n.contains("Shield")
		if is_weapon or is_shield:
			mi.visible = n == weapon or n == shield
			if mi.visible:
				s.gear.append(mi)
		if (n.contains("Cape") and bare < 0.6) or ((n.contains("Helmet") or n.contains("Hat")) and bare > 0.82):
			mi.visible = false
		var cloth := n.contains("Cape") or n.contains("Body") or n.contains("Arm") or n.contains("Leg") or n == shield
		var key := "%d:%d:%s" % [s.team, kind, cloth]
		if not mats.has(key):
			var base := mi.get_active_material(0) as BaseMaterial3D
			if base == null:
				continue
			var m := base.duplicate() as BaseMaterial3D
			m.albedo_color = TINT[s.team] if cloth else Color(0.82, 0.78, 0.74)
			m.roughness = 0.85
			mats[key] = m
		mi.material_override = mats[key]

func _banner(s: Soldier) -> void:
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.035
	cyl.height = 3.4
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.3, 0.2, 0.1)
	cyl.material = wood
	pole.mesh = cyl
	pole.position = Vector3(0.35, 1.7, -0.1)
	var cloth := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 0.8)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = TINT[s.team].darkened(0.25)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	cloth.mesh = quad
	cloth.position = Vector3(0.58, 1.25, 0)
	pole.add_child(cloth)
	pole.name = "Banner"
	s.add_child(pole)

# ---------------------------------------------------------------- minds
func _think() -> void:
	for s in men:
		s.attackers = 0
	for s in men:
		if s.alive() and s.target and s.target.alive():
			s.target.attackers += 1
	for s in men:
		if not s.alive():
			continue
		s.allies = 0
		s.foes = 0
		var best: Soldier = null
		var score := 1e9
		for o in men:
			if o == s or not o.alive():
				continue
			var d := s.position.distance_to(o.position)
			if o.team == s.team:
				if d < 4.0 and o.state != "flee":
					s.allies += 1
			else:
				if d < 4.0 and o.state != "flee":
					s.foes += 1
				# spread out: a man already mobbed is a worse choice
				var v := d + o.attackers * 1.8 + (6.0 if o.state == "flee" else 0.0)
				if v < score:
					score = v
					best = o
		if best and (s.target == null or not s.target.alive() or s.position.distance_to(s.target.position) > REACH + 0.6):
			s.target = best
		var bearer := banners[s.team]
		var near_banner := bearer.alive() and s.position.distance_to(bearer.position) < 9.0
		var goal := 0.45 + s.nerve * 0.45 + clampf((s.allies - s.foes) * 0.05, -0.3, 0.2) - (100.0 - s.hp) * 0.003 - (1.0 - s.stamina) * 0.15
		goal += 0.1 if near_banner else 0.0
		goal -= 0.0 if bearer.alive() else 0.14
		s.morale = lerpf(s.morale, goal, 0.12)
		_decide(s)

func _decide(s: Soldier) -> void:
	if s.state in ["hit", "down", "dodge", "attack", "laststand"]:
		return
	var enemy := s.target
	if enemy == null or not enemy.alive():
		if s.state != "cheer":
			s.state = "cheer"
		return
	var d := s.position.distance_to(enemy.position)
	# cornered and alone: a brave man stops running and sells himself dearly
	if s.foes >= 3 and s.allies == 0 and s.nerve > 0.6 and s.hp < 70:
		s.state = "laststand"
		s.timer = 999.0
		s.morale = 1.0
		s.once("Cheer", 1.4)
		s.cooldown = 0.7
		_note(s.position, 6.0)
		return
	if s.state == "flee":
		if s.foes == 0 and s.morale > 0.5 and s.allies >= 3 and s.nerve > 0.35:
			s.state = "waver"
			s.timer = 2.0
		return
	if s.morale < 0.36 - s.nerve * 0.12 and s.foes > 0:
		if s.state == "waver" and s.timer <= 0.0:
			s.state = "flee"
			_drop_gear(s)
			_note(s.position, 1.5)
		elif s.state != "waver":
			s.state = "waver"
			s.timer = randf_range(1.0, 2.6)
		return
	if s.state == "waver" and s.timer > 0.0:
		return
	if d < REACH + 0.25:
		s.state = "duel"
	elif d < 9.0:
		if _blocked(s, enemy):
			s.state = "hesitate"
			s.timer = randf_range(0.4, 1.0)
			return
		# nobody likes going first into a crowd
		if s.state != "hesitate" and s.foes > s.allies and s.nerve < 0.55 and randf() < 0.12:
			s.state = "hesitate"
			s.timer = randf_range(0.6, 1.8)
		elif s.state != "hesitate" or s.timer <= 0.0:
			s.state = "close"
	elif s.state != "march":
		s.state = "close"

# a friend is already fighting in the gap ahead: hold the second line
func _blocked(s: Soldier, enemy: Soldier) -> bool:
	var dir := (enemy.position - s.position).normalized()
	for o in men:
		if o != s and o.team == s.team and o.alive() and o.state != "flee":
			var to := o.position - s.position
			if to.length() < 1.7 and to.normalized().dot(dir) > 0.75:
				return true
	return false

func _act(s: Soldier, delta: float) -> void:
	if not s.alive():
		return
	s.timer -= delta
	s.cooldown -= delta
	if s.strike >= 0.0:
		s.strike -= delta
		if s.strike < 0.0:
			_land(s)
	var enemy := s.target
	var has := enemy != null and enemy.alive()
	var fresh := 0.6 + 0.4 * s.stamina
	var forward := s.basis.z
	match s.state:
		"march":
			var goal := Vector3(s.position.x, 0, 0)
			s.position += (goal - s.position).limit_length(1.0) * 1.5 * delta
			s.face(goal if absf(s.position.z) > 1 else s.position + forward, delta, 3.0)
			s.play("Walking_A", 1.0)
			if has and s.position.distance_to(enemy.position) < 9.0:
				s.state = "close"
		"close":
			if has:
				s.face(enemy.position, delta)
				var run := s.position.distance_to(enemy.position) > 3.5 and s.stamina > 0.3
				var speed := (3.2 if run else 1.4) * fresh
				s.position += (enemy.position - s.position).normalized() * speed * delta
				s.stamina = maxf(0.0, s.stamina - (0.035 if run else 0.0) * delta)
				s.play("Running_A" if run else "Walking_A", fresh)
		"duel":
			if has:
				s.face(enemy.position, delta)
				if s.cooldown <= 0.0:
					_attack(s)
				elif s.stamina < 0.3:
					s.play("Idle", 2.0)
					s.position -= forward * 0.3 * delta
				elif s.shield and enemy.strike >= 0.0:
					s.play("Blocking")
				else:
					s.play("2H_Melee_Idle" if not s.shield else "Idle")
		"attack", "hit", "dodge":
			if s.state == "dodge":
				s.position -= forward * 1.7 * delta
			if s.timer <= 0.0:
				s.state = "duel"
		"down":
			if s.timer <= 0.0:
				s.state = "duel"
			elif s.timer < 1.1:
				s.play("Lie_StandUp", 1.5)
		"laststand":
			if has:
				s.face(enemy.position, delta, 14.0)
				var d := s.position.distance_to(enemy.position)
				if d > REACH:
					s.position += (enemy.position - s.position).normalized() * 1.6 * delta
				if s.cooldown <= 0.0 and d < REACH + 0.3:
					_attack(s)
				elif s.cooldown < -0.1:
					s.play("Walking_A" if d > REACH else "2H_Melee_Idle")
			else:
				s.state = "duel"
		"hesitate":
			if has:
				s.face(enemy.position, delta)
			s.play("Blocking" if s.shield else "2H_Melee_Idle", 0.8)
		"waver":
			if has:
				s.face(enemy.position, delta, 5.0)
			s.position -= forward * 0.9 * delta
			s.play("Walking_Backwards")
		"flee":
			var away := Vector3(s.position.x * 0.02, 0, -1.0 if s.team == 0 else 1.0).normalized()
			s.face(s.position + away, delta, 6.0)
			s.position += away * 3.4 * fresh * delta
			s.stamina = maxf(0.0, s.stamina - 0.04 * delta)
			s.play("Running_B", fresh * 1.1)
			if absf(s.position.z) > 40:
				s.visible = false
		"cheer":
			if has and s.position.distance_to(enemy.position) < 30.0:
				s.state = "close"
			else:
				s.play("Cheer" if int(s.get_instance_id()) % 3 else "Idle")
	if s.state in ["duel", "hesitate", "cheer"]:
		s.stamina = minf(1.0, s.stamina + 0.015 * delta)

func _attack(s: Soldier) -> void:
	var two := not s.shield
	var moves := ["2H_Melee_Attack_Chop", "2H_Melee_Attack_Slice", "2H_Melee_Attack_Stab"] if two \
		else ["1H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Stab"]
	var speed := (0.75 + 0.45 * s.stamina) * randf_range(0.9, 1.15) * (1.3 if s.state == "laststand" else 1.0)
	var length := s.once(moves.pick_random(), speed)
	s.strike = length * 0.42
	s.timer = length * 0.85
	s.stamina = maxf(0.0, s.stamina - 0.045)
	s.cooldown = length + (randf_range(0.15, 0.5) if s.state == "laststand" else randf_range(1.0, 3.2) / (0.5 + s.stamina))
	if s.state != "laststand":
		s.state = "attack"

func _land(s: Soldier) -> void:
	var v := s.target
	if v == null or not v.alive() or s.position.distance_to(v.position) > REACH + 0.6:
		return
	var front := v.basis.z.dot((s.position - v.position).normalized()) > 0.2
	var ready := v.state in ["duel", "hesitate", "waver", "laststand"] and front
	if ready and v.shield and randf() < 0.62 + 0.2 * v.stamina:
		v.state = "hit" if v.state != "laststand" else v.state
		v.timer = v.once("Block_Hit", 1.3)
		v.stamina = maxf(0.0, v.stamina - 0.07)
		_sparks(v.position + Vector3(0, 1.1, 0) + v.basis.z * 0.4)
		return
	if ready and randf() < 0.18:
		v.state = "dodge"
		v.timer = v.once("Dodge_Backward", 1.3) * 0.6
		return
	var heavy := randf() < 0.09
	v.hp -= randf_range(13, 24) * (1.6 if heavy else 1.0) * (1.0 if s.shield else 1.25) * (1.0 if front else 1.5)
	var away := (v.position - s.position).normalized()
	_blood(v.position + Vector3(0, 1.0, 0), away, 26 if heavy else 12)
	v.position += away * (0.5 if heavy else 0.15)
	v.strike = -1.0
	if v.hp <= 0.0:
		_die(v, s, away)
	elif heavy and v.state != "laststand":
		v.state = "down"
		v.timer = v.once("Lie_Down", 2.2) + 1.6
	elif v.state != "laststand":
		v.state = "hit"
		v.timer = v.once(["Hit_A", "Hit_B"].pick_random(), 1.2)

func _die(v: Soldier, killer: Soldier, away: Vector3) -> void:
	var stand := v.state == "laststand"
	v.state = "dead"
	v.once(["Death_A", "Death_B"].pick_random(), randf_range(0.85, 1.2))
	v.position += away * 0.25
	_stain(v.position, randf_range(1.4, 2.6))
	_drop_gear(v)
	_note(v.position, 8.0 if stand or v.banner else 1.0)
	if stand:
		slow = 1.6
	for o in men:
		if o.alive() and o.position.distance_to(v.position) < 6.0:
			o.morale += -0.09 * (1.2 - o.nerve) if o.team == v.team else 0.04
	killer.morale += 0.08
	if v.banner:
		var pole := v.get_node("Banner") as Node3D
		var tween := create_tween()
		tween.tween_property(pole, "rotation:x", PI * 0.48, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(pole, "position:y", 0.25, 0.9)
		for o in men:
			if o.alive() and o.team == v.team:
				o.morale -= 0.18 * (1.2 - o.nerve)

# ---------------------------------------------------------------- blood, sparks, dropped arms
func _drop_gear(s: Soldier) -> void:
	for mi in s.gear:
		if not mi.visible or randf() < 0.25:
			continue
		var loose := MeshInstance3D.new()
		loose.mesh = mi.mesh
		loose.material_override = mi.material_override
		add_child(loose)
		loose.position = s.position + Vector3(randf_range(-0.8, 0.8), 0.08, randf_range(-0.8, 0.8))
		loose.scale = Vector3.ONE * 0.75
		loose.rotation = Vector3(PI / 2, randf() * TAU, 0)
		mi.visible = false
		if mi.name.contains("Shield"):
			s.shield = false

func _stain(at: Vector3, size: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = blood_mesh
	m.material_override = blood_mats.pick_random()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = Vector3(at.x, 0.015 + randf() * 0.01, at.z)
	m.scale = Vector3(size * 0.4, 1, size * 0.4)
	m.rotation.y = randf() * TAU
	create_tween().tween_property(m, "scale", Vector3(size, 1, size), 2.5).set_ease(Tween.EASE_OUT)
	stains.append(m)
	if stains.size() > 500:
		stains.pop_front().queue_free()

func _burst(at: Vector3, dir: Vector3, n: int, color: Color, speed: float, size: float, glow: bool) -> void:
	var p := CPUParticles3D.new()
	var q := SphereMesh.new()
	q.radius = size
	q.height = size * 2
	q.radial_segments = 4
	q.rings = 2
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = 0.55
	p.direction = dir + Vector3(0, 0.7, 0)
	p.spread = 35
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -11, 0)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

func _blood(at: Vector3, dir: Vector3, n: int) -> void:
	_burst(at, dir, n, Color(0.32, 0.01, 0.01), 4.5, 0.035, false)
	if randf() < 0.55:
		_stain(at + dir * randf_range(0.4, 1.1), randf_range(0.5, 1.1))

func _sparks(at: Vector3) -> void:
	_burst(at, Vector3.UP, 7, Color(1.0, 0.8, 0.4), 3.5, 0.015, true)

# ---------------------------------------------------------------- loop
func _separate() -> void:
	for i in men.size():
		var a := men[i]
		if not a.alive() or a.state == "down":
			continue
		for j in range(i + 1, men.size()):
			var b := men[j]
			if not b.alive() or b.state == "down":
				continue
			var dx := a.position.x - b.position.x
			var dz := a.position.z - b.position.z
			var d2 := dx * dx + dz * dz
			if d2 < 1.69 and d2 > 0.0001:
				var d := sqrt(d2)
				var push := Vector3(dx, 0, dz) / d * (1.3 - d) * 0.35
				a.position += push
				b.position -= push

func _note(at: Vector3, weight: float) -> void:
	events.append([clock, at, weight])

func _camera(delta: float, real: float) -> void:
	shot_time -= real
	if clock < 3.0:
		var at := Vector3(-3, 0, -men[0].position.z * 0.0 + men[5].position.z)
		cam.position = at + Vector3(2.5, 1.9, 6.5)
		cam.look_at(at + Vector3(0, 0.9, 0))
		return
	events = events.filter(func(e): return clock - e[0] < 6.0)
	if story:
		if shot_time <= 0.0:
			shot_time = randf_range(5.0, 8.0)
			var best: Array = []
			for e in events:
				if best.is_empty() or e[2] + e[0] * 0.3 > best[2] + best[0] * 0.3:
					best = e
			if not best.is_empty():
				want = best[1]
				dist = randf_range(7.5, 10.0) if best[2] > 3.0 else randf_range(10.0, 17.0)
				pitch = randf_range(0.3, 0.55)
				yaw = randf_range(0.9, 2.2) * (1.0 if randf() < 0.5 else -1.0)
			else:
				var sum := Vector3.ZERO
				var n := 0
				for s in men:
					if s.alive() and s.state != "flee":
						sum += s.position
						n += 1
				want = sum / maxi(n, 1)
				dist = 22.0
				pitch = 0.3
		yaw += real * 0.06
	else:
		var move := Vector3(Input.get_axis("ui_left", "ui_right"), 0, Input.get_axis("ui_up", "ui_down"))
		if Input.is_physical_key_pressed(KEY_A): move.x -= 1
		if Input.is_physical_key_pressed(KEY_D): move.x += 1
		if Input.is_physical_key_pressed(KEY_W): move.z -= 1
		if Input.is_physical_key_pressed(KEY_S): move.z += 1
		want += move.rotated(Vector3.UP, yaw) * real * dist * 0.8
	focus = focus.lerp(want, minf(1.0, real * 2.5))
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = focus + Vector3(0, 0.9, 0) + back * dist
	cam.look_at(focus + Vector3(0, 0.9, 0))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: get_tree().reload_current_scene()
			KEY_C: story = not story
			KEY_SPACE: slow = 0.0 if slow > 100 else 1000.0
			KEY_ESCAPE: get_tree().quit()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		story = false
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, 0.03, 1.35)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: dist = maxf(3.0, dist * 0.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist = minf(70.0, dist * 1.1)

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	slow -= real
	Engine.time_scale = 0.3 if slow > 0.0 else 1.0
	var step := minf(delta, 0.05)
	if shot_dir:
		step = 1.0 / 30.0 * Engine.time_scale
		real = 1.0 / 30.0
	clock += step
	think -= step
	if think <= 0.0:
		think = 0.2
		_think()
	for s in men:
		_act(s, step)
	_separate()
	_camera(step, real)
	var left := [0, 0]
	for s in men:
		if s.alive() and s.state != "flee":
			left[s.team] += 1
	hud.text = "Red %d   Blue %d      drag: look · wheel: zoom · C: story camera · Space: slow · R: again" % left
	if shots and clock >= shots[0]:
		shots.pop_front()
		_shoot.call_deferred()

func _shoot() -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/fight-%d.png" % [shot_dir, int(clock)]
	get_viewport().get_texture().get_image().save_png(path)
	var dead := men.filter(func(s): return not s.alive()).size()
	var states := {}
	for s in men:
		states[s.state] = states.get(s.state, 0) + 1
	print("SHOT ", path, " t=", int(clock), " fps=", Engine.get_frames_per_second(), " ", states)
	if shots.is_empty():
		get_tree().quit()
