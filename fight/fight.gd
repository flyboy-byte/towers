extends Node3D
# Two armies, placed by whoever wrote the file. Commanders can send orders while
# they fight (edit the file); otherwise every man decides for himself.

const MAX_MEN := 120        # per side, for frame rate
const HALF := 30.0          # half width of the field

var men: Array[Unit] = []
var armies: Array = []
var cam: Camera3D
var clock := 0.0
var think := 0.0
var fighting := false
var speed := 1.0
var yaw := 0.0
var pitch := 0.55
var dist := 30.0
var focus := Vector3.ZERO
var want := Vector3.ZERO
var manual := false
var arrows: Array = []      # [node, from, to, t, duration, damage, victim]
var stains: Array[MeshInstance3D] = []
var labels: Array[Label3D] = []
var hud: Label
var banner_text: Label
var shot_dir := ""
var shots: Array = []
var blood: StandardMaterial3D
var winner := -1
var news := ""
var news_until := 0.0
var orders_timer := 0.0

func _ready() -> void:
	var files := ["res://armies/wall.json", "res://armies/hammer.json"]
	var n := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.trim_prefix("--shot=")
			shots = [2.0, 16.0, 30.0, 55.0]
		elif a.ends_with(".json") and n < 2:
			files[n] = a
			n += 1
	seed(11 if shot_dir else int(Time.get_unix_time_from_system()))
	_build_world()
	for team in 2:
		_deploy(team, _load_army(files[team]))
		armies[team].path = files[team]
		armies[team].stamp = FileAccess.get_modified_time(files[team])
	cam = Camera3D.new()
	cam.fov = 40
	add_child(cam)
	_build_hud()

# ---------------------------------------------------------------- armies
func _load_army(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("units")) != TYPE_ARRAY:
		push_error("not an army file: " + path)
		return {"commander": "Nobody", "units": []}
	return data

# entries are {"type", "group", "x", "z", "count", "gap"}: x runs along the line, z is
# how far back from the middle of the field.
func _deploy(team: int, army: Dictionary) -> void:
	var count := 0
	var side := -1.0 if team == 0 else 1.0
	for e in army.units:
		if typeof(e) != TYPE_DICTIONARY or not Unit.KINDS.has(e.get("type")):
			continue
		var many := clampi(int(e.get("count", 1)), 1, 40)
		var gap := clampf(float(e.get("gap", 1.3)), 0.9, 6.0)
		for i in many:
			if count >= MAX_MEN:
				break
			count += 1
			var u := Unit.new()
			add_child(u)
			u.build(team, e.type)
			u.group = str(e.get("group", "main")).left(16)
			var x := clampf(float(e.get("x", 0.0)) + (i - (many - 1) / 2.0) * gap, -HALF, HALF)
			var z := clampf(float(e.get("z", 8.0)), 3.0, 28.0)
			u.position = Vector3(x * -side + randf_range(-0.08, 0.08), 0, side * z + randf_range(-0.08, 0.08))
			u.position.y = ground(u.position.x, u.position.z)
			u.rotation.y = 0.0 if team == 0 else PI
			men.append(u)
	var name := str(army.get("commander", "Unnamed")).left(40)
	armies.append({"name": name, "says": str(army.get("says", "")).left(160), "men": count, "advance": clampf(float(army.get("advance_after", 2.0)), 0.0, 40.0), "path": "", "stamp": 0})
	var tag := Label3D.new()
	tag.text = name
	tag.font_size = 96
	tag.outline_size = 24
	tag.pixel_size = 0.009
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.modulate = Unit.TEAM[team].lightened(0.55)
	tag.position = Vector3(0, ground(0, side * 11.0) + 4.6, side * 11.0)
	add_child(tag)
	labels.append(tag)

# ---------------------------------------------------------------- orders
# The army file is the radio: change "orders" during the battle and the men in
# that group hear it a moment later.
const ORDERS := ["advance", "hold", "charge", "fall_back"]

func _read_orders() -> void:
	for team in 2:
		var a: Dictionary = armies[team]
		var stamp := FileAccess.get_modified_time(a.path)
		if stamp == a.stamp:
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(a.path))
		if typeof(data) != TYPE_DICTIONARY or typeof(data.get("orders")) != TYPE_DICTIONARY:
			continue        # half-written file: look again next second
		a.stamp = stamp
		var said := []
		for group in data.orders:
			var order := str(data.orders[group])
			if order not in ORDERS:
				continue
			for u in men:
				if u.team == team and (u.group == group or group == "all"):
					u.order = order
			said.append("%s, %s!" % [str(group).left(16), order.replace("_", " ")])
		if said:
			news = "%s:  %s" % [a.name, "  ".join(said)]
			news_until = clock + 4.0
			print("ORDER t=", int(clock), " ", news)

# ---------------------------------------------------------------- world
func _build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.55, 0.78)
	sm.sky_horizon_color = Color(0.80, 0.86, 0.86)
	sm.ground_horizon_color = Color(0.72, 0.74, 0.62)
	sm.ground_bottom_color = Color(0.45, 0.45, 0.36)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 2.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.82, 0.78)
	env.fog_density = 0.002
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 58, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	_land_and_fields()
	for i in 1100:
		var p := Vector3(randf_range(-110, 110), 0, randf_range(-110, 110))
		# woods thicken away from the fighting ground
		if absf(p.x) < HALF + 5 and absf(p.z) < 32 or absf(p.x - road_x(p.z)) < 3.0:
			continue
		if copse.get_noise_2d(p.x, p.z) < 0.08 and randf() < 0.93:
			continue
		_tree(Vector3(p.x, ground(p.x, p.z), p.z))
	for i in 90:
		var p := Vector3(randf_range(-HALF - 14, HALF + 14), 0, randf_range(-38, 38))
		p.y = ground(p.x, p.z) + 0.05
		var rock := SphereMesh.new()
		rock.radial_segments = 6
		rock.rings = 3
		var r := Unit.part(self, rock, p, Color(0.50, 0.49, 0.45))
		r.scale = Vector3.ONE * (randf_range(0.08, 0.3) if absf(p.x) < HALF else randf_range(0.3, 1.1))
		r.rotation = Vector3(randf(), randf() * TAU, randf())
	for i in 22:
		var angle := i / 22.0 * TAU + randf() * 0.2
		var h := randf_range(28, 60)
		var at := Vector3(cos(angle), 0, sin(angle)) * randf_range(170, 210)
		Unit.part(self, Unit.cyl(0.0, snappedf(h * randf_range(1.1, 1.8), 1.0), snappedf(h, 1.0), 6), at + Vector3(0, h * 0.4, 0), Color(0.36, 0.43, 0.48)).rotation.y = randf() * TAU
	blood = StandardMaterial3D.new()
	blood.albedo_color = Color(0.45, 0.03, 0.03)
	blood.roughness = 0.35

static var hills: FastNoiseLite
static var copse: FastNoiseLite

static func road_x(z: float) -> float:
	return -7.0 + sin(z * 0.055) * 9.0

# gentle under the armies, bigger further out
static func ground(x: float, z: float) -> float:
	var far := clampf((Vector2(x * 0.8, z).length() - 25.0) / 50.0, 0.0, 1.0)
	return hills.get_noise_2d(x, z) * (2.2 + far * 9.0)

func _land_and_fields() -> void:
	hills = FastNoiseLite.new()
	hills.seed = randi()
	hills.frequency = 0.018
	copse = FastNoiseLite.new()
	copse.seed = randi()
	copse.frequency = 0.035
	var patch := FastNoiseLite.new()
	patch.seed = randi()
	patch.noise_type = FastNoiseLite.TYPE_CELLULAR
	patch.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	patch.frequency = 0.035
	var grain := FastNoiseLite.new()
	grain.frequency = 0.25
	var fields := [Color(0.20, 0.31, 0.10), Color(0.25, 0.37, 0.12), Color(0.33, 0.40, 0.14), Color(0.52, 0.45, 0.17), Color(0.30, 0.24, 0.13)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)          # flat facets
	var cells := 150
	var size := 2.0
	for i in cells:
		for j in cells:
			var x0 := (i - cells / 2) * size
			var z0 := (j - cells / 2) * size
			var cx := x0 + size / 2
			var cz := z0 + size / 2
			var c: Color = fields[clampi(int((patch.get_noise_2d(cx, cz) + 1.0) * 2.5), 0, 4)]
			c = c.lightened(grain.get_noise_2d(cx, cz) * 0.08)
			var road := absf(cx - road_x(cz))
			if road < 2.0:
				c = Color(0.45, 0.33, 0.20).lightened(grain.get_noise_2d(cz, cx) * 0.1)
			st.set_color(c)
			for p in [[x0, z0], [x0 + size, z0], [x0, z0 + size], [x0 + size, z0], [x0 + size, z0 + size], [x0, z0 + size]]:
				st.add_vertex(Vector3(p[0], ground(p[0], p[1]), p[1]))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	var land := MeshInstance3D.new()
	land.mesh = st.commit()
	land.material_override = m
	add_child(land)
	var blade := PrismMesh.new()
	blade.size = Vector3(0.18, 0.16, 0.01)
	var grass := Unit.mat(Color(0.24, 0.34, 0.11))
	blade.material = grass
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = 7000
	for i in mm.instance_count:
		var p := Vector3(randf_range(-HALF - 10, HALF + 10), 0, randf_range(-36, 36))
		p.y = ground(p.x, p.z) + 0.05 if absf(p.x - road_x(p.z)) > 2.4 else -20.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.6, 1.5)), p))
	var tufts := MultiMeshInstance3D.new()
	tufts.multimesh = mm
	add_child(tufts)

func _tree(p: Vector3) -> void:
	var h: float = snappedf(randf_range(2.5, 5.5), 0.5)
	Unit.part(self, Unit.cyl(0.12, 0.18, 1.2, 5), p + Vector3(0, 0.5, 0), Color(0.28, 0.19, 0.11))
	var green: Color = [Color(0.14, 0.27, 0.15), Color(0.19, 0.33, 0.14), Color(0.27, 0.38, 0.13), Color(0.45, 0.33, 0.10)].pick_random()
	if randf() < 0.6:
		for tier in 3:
			Unit.part(self, Unit.cyl(0.0, snappedf(h * (0.34 - tier * 0.07), 0.1), snappedf(h * 0.42, 0.1), 6), p + Vector3(0, 1.1 + tier * h * 0.22, 0), green)
	else:
		var crown := SphereMesh.new()
		crown.radial_segments = 6
		crown.rings = 3
		var c := Unit.part(self, crown, p + Vector3(0, 1.0 + h * 0.3, 0), green)
		c.scale = Vector3(h * 0.6, h * 0.7, h * 0.6)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.offset_top = 14
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_theme_font_size_override("font_size", 28)
	hud.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05))
	hud.add_theme_constant_override("outline_size", 8)
	layer.add_child(hud)
	banner_text = Label.new()
	banner_text.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	banner_text.offset_top = -90
	banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_text.add_theme_font_size_override("font_size", 22)
	banner_text.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05))
	banner_text.add_theme_constant_override("outline_size", 8)
	layer.add_child(banner_text)

# ---------------------------------------------------------------- minds
func _think() -> void:
	for u in men:
		u.attackers = 0
	for u in men:
		if u.alive() and u.target and u.target.alive():
			u.target.attackers += 1
	for u in men:
		if not u.alive():
			continue
		u.allies = 0
		u.foes = 0
		var best: Unit = null
		var score := 1e9
		for o in men:
			if o == u or not o.alive():
				continue
			var d := u.position.distance_to(o.position)
			if o.state != "flee" and d < 4.0:
				if o.team == u.team:
					u.allies += 1
				else:
					u.foes += 1
			if o.team != u.team:
				var v := d + o.attackers * 1.6 + (8.0 if o.state == "flee" else 0.0)
				if v < score:
					score = v
					best = o
		if best and (u.target == null or not u.target.alive() or u.position.distance_to(u.target.position) > u.k.reach + 0.6):
			u.target = best
		var goal: float = 0.45 + u.nerve * 0.45 + clampf((u.allies - u.foes) * 0.05, -0.3, 0.2) - (1.0 - u.hp / u.k.hp) * 0.3 - (1.0 - u.stamina) * 0.12
		u.morale = lerpf(u.morale, goal, 0.1)
		_decide(u)

func _decide(u: Unit) -> void:
	if u.state in ["strike", "down", "laststand"]:
		return
	var e := u.target
	if e == null or not e.alive():
		u.state = "cheer"
		return
	var d := u.position.distance_to(e.position)
	if u.foes >= 3 and u.allies == 0 and u.nerve > 0.6 and u.hp < u.k.hp * 0.6:
		u.state = "laststand"
		u.morale = 1.0
		return
	if u.state == "flee":
		if u.foes == 0 and u.morale > 0.5 and u.allies >= 3:
			u.state = "waver"
			u.timer = 2.0
		return
	if u.morale < 0.36 - u.nerve * 0.12 and u.foes > 0:
		if u.state != "waver":
			u.state = "waver"
			u.timer = randf_range(1.0, 2.5)
		elif u.timer <= 0.0:
			u.state = "flee"
		return
	if u.state == "waver" and u.timer > 0.0:
		return
	if u.order == "fall_back" and absf(u.position.z) < 26.0:
		u.state = "back"
		return
	if u.kind == "archer":
		# shoot from the line, give ground to anyone who gets close
		var near := 14.0 if u.order in ["advance", "charge"] else u.k.reach as float
		u.state = "back" if d < 6.0 else ("shoot" if d < near else ("hold" if u.order == "hold" else "march"))
		return
	if d <= u.k.reach + 0.15:
		u.state = "duel"
		return
	var since: float = clock - armies[u.team].advance
	# holding is not being stupid: an enemy close by gets an answer
	var holding := u.order == "hold" or (u.order == "" and since < 0.0)
	if holding and d > 5.0:
		u.state = "hold"
	elif d < 8.0 and _blocked(u, e):
		u.state = "wait"
	else:
		u.state = "march"

# a friend already fills the space ahead: stand ready behind him
func _blocked(u: Unit, e: Unit) -> bool:
	if u.mounted:
		return false
	if u.kind == "pike" and u.position.distance_to(e.position) <= u.k.reach + 0.4:
		return false
	var dir := (e.position - u.position).normalized()
	for o in men:
		if o != u and o.team == u.team and o.alive() and o.state != "flee":
			var to := o.position - u.position
			if to.length() < 1.3 and to.normalized().dot(dir) > 0.8:
				return true
	return false

func _act(u: Unit, delta: float) -> void:
	u.moving = 0.0
	if not u.alive():
		return
	u.timer -= delta
	u.cooldown -= delta
	if u.strike >= 0.0:
		u.strike -= delta
		if u.strike < 0.0:
			_land(u)
	var e := u.target
	var has := e != null and e.alive()
	var fresh := 0.65 + 0.35 * u.stamina
	var fwd := u.basis.z.normalized()
	match u.state:
		"march":
			if has:
				u.face(e.position, delta, 5.0)
				var d := u.position.distance_to(e.position)
				var rush := (d < (30.0 if u.mounted else 7.0) or u.order == "charge") and u.stamina > 0.3 and u.kind not in ["shield", "pike"]
				var v: float = u.k.speed * fresh * (1.7 if rush else 1.0)
				u.position += (e.position - u.position).normalized() * v * delta
				u.moving = v / 1.5
				if u.mounted and rush:
					u.run_up += delta
				if rush:
					u.stamina = maxf(0.0, u.stamina - 0.03 * delta)
		"duel", "laststand":
			if has:
				u.face(e.position, delta)
				var d := u.position.distance_to(e.position)
				if d > u.k.reach:
					u.position += (e.position - u.position).normalized() * u.k.speed * delta
					u.moving = 0.8
				elif u.kind == "pike" and d < 1.3:
					u.position -= fwd * 0.6 * delta
					u.moving = 0.5
				if u.cooldown <= 0.0 and d <= u.k.reach + 0.3:
					_attack(u)
		"strike":
			if has:
				u.face(e.position, delta, 4.0)
			if u.timer <= 0.0:
				u.state = "duel"
		"shoot":
			if has:
				u.face(e.position, delta)
				if u.cooldown <= 0.0:
					_attack(u)
		"back":
			if has:
				u.face(e.position, delta)
			u.position -= fwd * u.k.speed * fresh * delta
			u.moving = 0.8
		"waver":
			if has:
				u.face(e.position, delta, 4.0)
			u.position -= fwd * 0.5 * delta
			u.moving = 0.45
		"flee":
			var away := Vector3(u.position.x * 0.01, 0, -1.0 if u.team == 0 else 1.0).normalized()
			u.face(u.position + away, delta, 6.0)
			u.position += away * 2.8 * fresh * delta
			u.moving = 1.8
			u.stamina = maxf(0.0, u.stamina - 0.03 * delta)
			if absf(u.position.z) > 29.0:
				u.visible = false
				u.state = "gone"
		"down":
			if u.timer <= 0.0:
				u.state = "duel"
		"cheer":
			if has:
				u.state = "march"
	if u.state in ["hold", "wait", "cheer"]:
		u.stamina = minf(1.0, u.stamina + 0.02 * delta)
		if has:
			u.face(e.position, delta, 3.0)
	u.position.x = clampf(u.position.x, -HALF - 2, HALF + 2)

func _attack(u: Unit) -> void:
	var e := u.target
	u.swing = 0.0
	u.cooldown = u.k.pause * randf_range(0.8, 1.6) / (0.6 + 0.4 * u.stamina) + 0.6
	u.stamina = maxf(0.0, u.stamina - 0.03)
	if u.kind == "archer":
		u.timer = 0.8
		var a := MeshInstance3D.new()
		a.mesh = Unit.box(0.03, 0.03, 0.7)
		a.material_override = Unit.mat(Color(0.25, 0.18, 0.1))
		add_child(a)
		var from := u.position + Vector3(0, 1.6, 0)
		var spread := u.position.distance_to(e.position) * 0.04
		var to := e.position + Vector3(randf_range(-spread, spread), 1.6 if e.mounted else 1.0, randf_range(-spread, spread))
		arrows.append([a, from, to, -0.45, maxf(0.35, from.distance_to(to) / 26.0), randf_range(u.k.dmg[0], u.k.dmg[1]), e])
		return
	u.state = "strike" if u.state != "laststand" else "laststand"
	u.strike = 0.42
	u.timer = 0.8

func _land(u: Unit) -> void:
	var v := u.target
	if u.kind == "archer" or v == null or not v.alive() or u.position.distance_to(v.position) > u.k.reach + 0.7:
		return
	var front := v.basis.z.normalized().dot((u.position - v.position).normalized()) > 0.2
	var charge := u.mounted and u.run_up > 1.0
	u.run_up = 0.0
	if charge:
		if v.kind == "pike" and front:
			_wound(u, 170.0, (u.position - v.position).normalized(), v)
			return
		_wound(v, randf_range(60, 90), (v.position - u.position).normalized(), u)
		if v.alive() and not v.mounted:
			v.state = "down"
			v.fall_dir = 1.0
			v.timer = 2.4
		return
	var ready := v.state in ["duel", "strike", "wait", "hold", "waver", "laststand", "march"] and front
	if ready and randf() < v.k.block * (0.7 + 0.3 * v.stamina) * (0.6 if u.kind == "halberd" else 1.0):
		v.flinch = 0.2
		v.stamina = maxf(0.0, v.stamina - 0.05)
		_burst(v.position + Vector3(0, 1.2, 0) + v.basis.z * 0.45, Vector3.UP, 5, Color(1.0, 0.85, 0.45), 3.0, 0.018)
		return
	_wound(v, randf_range(u.k.dmg[0], u.k.dmg[1]) * (1.0 if front else 1.5), (v.position - u.position).normalized(), u)

func _wound(v: Unit, damage: float, away: Vector3, by: Unit) -> void:
	v.hp -= damage
	v.flinch = 0.0
	_burst(v.position + Vector3(0, 1.1, 0), away, 8, Color(0.55, 0.02, 0.02), 3.5, 0.03)
	var push := 0.1 if v.kind == "knight" or v.mounted else (0.45 if by and by.kind in ["halberd", "knight"] else 0.18)
	v.position += away * push
	if randf() < 0.3:
		_stain(v.position + away * randf_range(0.3, 0.9), randf_range(0.2, 0.45))
	if v.hp <= 0.0:
		v.state = "dead"
		v.strike = -1.0
		v.fall_dir = 1.0 if v.basis.z.dot(away) < 0 else -1.0
		v.rotation.y += randf_range(-0.5, 0.5)
		_stain(v.position - v.basis.z * 0.7 * v.fall_dir, randf_range(0.6, 1.1))
		if v.weapon and randf() < 0.7:
			var w: Node3D = v.weapon
			var at := v.position + Vector3(randf_range(-0.7, 0.7), 0.04, randf_range(-0.7, 0.7))
			w.reparent(self)
			at.y = ground(at.x, at.z) + 0.04
			create_tween().tween_property(w, "position", at, 0.45)
			create_tween().tween_property(w, "rotation", Vector3(0, randf() * TAU, 0), 0.45)
		for o in men:
			if o.alive() and o.position.distance_to(v.position) < 5.0:
				o.morale += (-0.1 if v.kind != "knight" else -0.22) * (1.2 - o.nerve) if o.team == v.team else 0.04
	elif by and by.kind in ["halberd", "knight"] and randf() < 0.18 and v.kind != "knight" and not v.mounted and v.state != "laststand":
		v.state = "down"
		v.fall_dir = 1.0
		v.strike = -1.0
		v.timer = 2.0

func _stain(at: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Unit.cyl(1.0, 1.0, 0.004, 9)
	m.material_override = blood
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = Vector3(at.x, ground(at.x, at.z) + 0.05 + randf() * 0.01, at.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3(r * 0.3, 1, r * 0.2)
	create_tween().tween_property(m, "scale", Vector3(r, 1, r * randf_range(0.6, 1.0)), 2.0)
	stains.append(m)
	if stains.size() > 400:
		stains.pop_front().queue_free()

func _burst(at: Vector3, dir: Vector3, n: int, color: Color, v: float, size: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = Unit.box(size * 2, size * 2, size * 2)
	p.material_override = Unit.mat(color)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = 0.5
	p.direction = dir + Vector3(0, 0.6, 0)
	p.spread = 35
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.gravity = Vector3(0, -11, 0)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(0.9).timeout.connect(p.queue_free)

func _fly(delta: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var a: Array = arrows[i]
		a[3] += delta
		var node: MeshInstance3D = a[0]
		if a[3] < 0.0:
			node.visible = false
			continue
		node.visible = true
		var t: float = a[3] / a[4]
		var from: Vector3 = a[1]
		var to: Vector3 = a[2]
		var arc := Vector3(0, sin(minf(t, 1.0) * PI) * from.distance_to(to) * 0.09, 0)
		var next := from.lerp(to, minf(t, 1.0)) + arc
		if next.distance_to(node.position) > 0.01 and t < 1.0:
			node.look_at_from_position(next, next + (next - node.position).normalized(), Vector3.UP)
		node.position = next
		if t >= 1.0:
			var v: Unit = a[6]
			if v.alive() and Vector2(v.position.x - to.x, v.position.z - to.z).length() < (1.0 if v.mounted else 0.55):
				var front := v.basis.z.dot(from - v.position) > 0
				if v.shield_node and front and randf() < v.k.block:
					v.flinch = 0.2
				elif not (v.kind == "knight" and randf() < 0.6):
					_wound(v, a[5], (to - from).normalized() * Vector3(1, 0, 1), null)
				node.queue_free()
			else:
				node.rotation.x = -1.0  # stuck in the ground
				node.position.y = ground(node.position.x, node.position.z) + 0.2
				get_tree().create_timer(8.0).timeout.connect(node.queue_free)
			arrows.remove_at(i)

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
			var room := 1.7 if a.mounted or b.mounted else 0.85
			if d2 < room * room and d2 > 0.0001:
				var d := sqrt(d2)
				var push := Vector3(dx, 0, dz) / d * (room - d) * 0.5
				a.position += push
				b.position -= push

# ---------------------------------------------------------------- loop
func _camera(delta: float) -> void:
	if not manual:
		var sum := Vector3.ZERO
		var weight := 0.0
		var spread := 0.0
		for u in men:
			if u.alive() and u.state != "flee":
				var w := 1.0 + (3.0 if u.state in ["duel", "strike", "laststand", "down"] else 0.0)
				sum += u.position * w
				weight += w
		want = sum / maxf(weight, 1.0)
		for u in men:
			if u.alive() and u.state != "flee":
				spread = maxf(spread, u.position.distance_to(want))
		dist = lerpf(dist, clampf(spread * 1.0, 11.0, 26.0), delta * 0.5)
		# swing slowly from behind one army round toward the side as the lines meet
		yaw = lerpf(yaw, 1.05 if fighting and clock > 9.0 else 0.0, delta * 0.12)
		pitch = lerpf(pitch, 0.44 if fighting and clock > 9.0 else 0.62, delta * 0.2)
	focus = focus.lerp(want, minf(1.0, delta * 1.2))
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	cam.position = focus + back * dist
	cam.look_at(focus + Vector3(0, 0.7, 0))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: get_tree().reload_current_scene()
			KEY_C: manual = false
			KEY_SPACE: speed = 0.0 if speed > 0.0 else 1.0
			KEY_1: speed = 0.3
			KEY_2: speed = 1.0
			KEY_3: speed = 2.5
			KEY_ESCAPE: get_tree().quit()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		manual = true
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, 0.08, 1.45)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		manual = true
		want += (cam.basis.x * -event.relative.x + cam.basis.z * -event.relative.y) * Vector3(1, 0, 1) * dist * 0.0015
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			manual = true
			dist = maxf(4.0, dist * 0.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			manual = true
			dist = minf(60.0, dist * 1.1)

func _process(delta: float) -> void:
	var step := minf(delta, 0.05) * speed
	if shot_dir:
		step = 1.0 / 30.0
	clock += step
	fighting = clock > 4.0
	for tag in labels:
		tag.visible = clock < 8.0 or winner >= 0 and labels.find(tag) == winner
	think -= step
	if fighting and think <= 0.0:
		think = 0.2
		_think()
	orders_timer -= step
	if fighting and orders_timer <= 0.0:
		orders_timer = 1.0
		_read_orders()
	if step > 0.0:
		for u in men:
			if fighting:
				_act(u, step)
			u.pose(step)
		_separate()
		for u in men:
			u.position.y = ground(u.position.x, u.position.z)
		_fly(step)
	_camera(minf(delta, 0.05) if not shot_dir else step)
	var up := [0, 0]
	for u in men:
		if u.alive() and u.state != "flee":
			up[u.team] += 1
	hud.text = "%s   %d      ⚔      %d   %s" % [armies[0].name, up[0], up[1], armies[1].name]
	if winner < 0 and fighting and (up[0] == 0 or up[1] == 0):
		winner = 0 if up[0] > 0 else 1
		labels[winner].text = armies[winner].name + " wins"
	if clock < 8.0:
		banner_text.text = "“%s”        “%s”" % [armies[0].says, armies[1].says]
	elif clock < news_until:
		banner_text.text = news
	elif winner >= 0:
		banner_text.text = "R: fight again"
	else:
		banner_text.text = "drag: turn · wheel: zoom · C: story camera · 1 slow  2 normal  3 fast" if clock < 16.0 else ""
	if shots and clock >= shots[0]:
		shots.pop_front()
		_shoot.call_deferred()

func _shoot() -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/v2-%d.png" % [shot_dir, int(clock)]
	get_viewport().get_texture().get_image().save_png(path)
	var states := {}
	for u in men:
		states[u.state] = states.get(u.state, 0) + 1
	print("SHOT t=", int(clock), " fps=", Engine.get_frames_per_second(), " men=", men.size(), " ", states)
	if shots.is_empty():
		get_tree().quit()
