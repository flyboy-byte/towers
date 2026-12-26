extends Node3D
# Two armies, placed by whoever wrote the file. Commanders can send orders while
# they fight (edit the file); otherwise every man decides for himself.

const MAX_MEN := 120        # per side, for frame rate
const HALF := World.HALF
# no lord has more than this; the same for both sides
const MUSTER := {"knight": 10, "horse": 24, "halberd": 24}

var men: Array[Unit] = []
var armies: Array = []
var cam: StoryCamera
var fx: Fx
var combat: Combat
var clock := 0.0
var fighting := false
var speed := 1.0
var labels: Array[Label3D] = []
var hud: RichTextLabel
var banner_text: Label
var shot_dir := ""
var shots: Array = []
var winner := -1
var quick := false
var vel := {}               # man -> velocity now; nobody starts or stops dead
var lane := {}              # man -> the file he marches in until the enemy is close
var slide := {}             # man -> way round the friend in front of him
var turn_of := 0            # whose turn it is to think
var think_owed := 0.0
var companies := {}         # "team:group" -> {team, name, men, front, broken}
var news := ""
var news_until := 0.0
var orders_timer := 0.0

func _ready() -> void:
	var files := ["res://armies/wall.json", "res://armies/hammer.json"]
	var n := 0
	var chosen := int(Time.get_unix_time_from_system()) % 100000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.trim_prefix("--shot=")
			shots = [2.0, 12.0, 16.0, 22.0, 30.0, 45.0]
			chosen = 11
		elif a == "--quick":
			quick = true            # stop when it is decided
		elif a.begins_with("--seed="):
			chosen = int(a.trim_prefix("--seed="))
		elif a.ends_with(".json") and n < 2:
			files[n] = a
			n += 1
	seed(chosen)
	print("SEED ", chosen)      # same seed: same land, same men, same nerves
	add_child(World.new())
	fx = Fx.new()
	add_child(fx)
	combat = Combat.new()
	combat.men = men
	combat.fx = fx
	add_child(combat)
	for team in 2:
		_deploy(team, _load_army(files[team]))
		armies[team].path = files[team]
		armies[team].stamp = FileAccess.get_modified_time(files[team])
	cam = StoryCamera.new()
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
	var had := {}
	var side := -1.0 if team == 0 else 1.0
	for e in army.units:
		if typeof(e) != TYPE_DICTIONARY or not Unit.KINDS.has(e.get("type")):
			continue
		var many := clampi(int(e.get("count", 1)), 1, 40)
		var gap := clampf(float(e.get("gap", 1.3)), 0.9, 6.0)
		for i in many:
			if count >= MAX_MEN or had.get(e.type, 0) >= MUSTER.get(e.type, MAX_MEN):
				break
			count += 1
			had[e.type] = had.get(e.type, 0) + 1
			var u := Unit.new()
			add_child(u)
			u.build(team, e.type)
			u.group = str(e.get("group", "main")).left(16)
			var x := clampf(float(e.get("x", 0.0)) + (i - (many - 1) / 2.0) * gap, -HALF, HALF)
			var z := clampf(float(e.get("z", 8.0)), 3.0, 28.0)
			u.position = Vector3(x * -side + randf_range(-0.08, 0.08), 0, side * z + randf_range(-0.08, 0.08))
			u.position.y = World.ground(u.position.x, u.position.z)
			vel[u] = Vector3.ZERO
			lane[u] = u.position.x
			u.rotation.y = 0.0 if team == 0 else PI
			men.append(u)
			var key := "%d:%s" % [team, u.group]
			if not companies.has(key):
				companies[key] = {"team": team, "name": u.group, "men": [], "front": 0.0, "broken": false}
			companies[key].men.append(u)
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
	tag.position = Vector3(0, World.ground(0, side * 11.0) + 4.6, side * 11.0)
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

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = RichTextLabel.new()
	hud.bbcode_enabled = true
	hud.fit_content = true
	hud.scroll_active = false
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.offset_top = 14
	hud.add_theme_font_size_override("normal_font_size", 28)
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
func _think(delta: float) -> void:
	think_owed += men.size() * delta / 0.25
	while think_owed >= 1.0:
		think_owed -= 1.0
		if turn_of == 0:
			for u in men:
				u.attackers = 0
			for u in men:
				if u.alive() and u.target and u.target.alive():
					u.target.attackers += 1
		var u := men[turn_of]
		turn_of = (turn_of + 1) % men.size()
		if u.alive():
			_look(u)
			_decide(u)

# where each company's line is, and whether it still is one
func _muster() -> void:
	if quick and int(clock * 2.0) % 40 == 0:
		var now := {}
		for u in men:
			var w := "%d %s %s" % [u.team, u.kind, u.state]
			if u.alive():
				now[w] = now.get(w, 0) + 1
		print("AT ", int(clock), " ", now)
	for c in companies.values():
		var up := 0
		var sum := 0.0
		for u: Unit in c.men:
			if u.alive() and u.state != "flee":
				up += 1
				sum += u.position.z
		c.front = sum / maxi(up, 1)
		if not c.broken and winner < 0 and up <= c.men.size() * 0.35:
			c.broken = true
			var who: String = armies[c.team].name
			news = "%s's %s: %s" % [who, c.name, "cut down!" if up == 0 else "breaking!"]
			news_until = clock + 3.5
			for u: Unit in c.men:
				u.morale -= 0.12 * (1.2 - u.nerve)

func _look(u: Unit) -> void:
	u.allies = 0
	u.foes = 0
	var running := 0
	var best: Unit = null
	var score := 1e9
	var now := u.target
	for o in men:
		if o == u or not o.alive():
			continue
		var d := u.position.distance_to(o.position)
		if o.state != "flee" and d < 4.0:
			if o.team == u.team:
				u.allies += 1
			else:
				u.foes += 1
		elif o.team == u.team and o.state == "flee" and d < 6.0:
			running += 1
		if o.team != u.team:
			# stick with the man already chosen unless another is clearly better
			var v := d + o.attackers * 1.6 + (8.0 if o.state == "flee" else 0.0) - (1.5 if o == now else 0.0)
			if v < score:
				score = v
				best = o
	if best and (now == null or not now.alive() or u.position.distance_to(now.position) > u.k.reach + 0.6):
		if now != best:
			if best:
				best.attackers += 1
			u.target = best
	var goal: float = 0.45 + u.nerve * 0.45 + clampf((u.allies - u.foes) * 0.05, -0.3, 0.2) - (1.0 - u.hp / u.k.hp) * 0.3 - (1.0 - u.stamina) * 0.12
	goal -= minf(0.18, running * 0.045) * (1.3 - u.nerve)      # fear is catching
	u.morale = lerpf(u.morale, goal, 0.12)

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
	slide.erase(u)
	if d <= u.k.reach + (0.7 if u.state == "duel" else 0.15):
		u.state = "duel"
		return
	var since: float = clock - armies[u.team].advance
	# holding is not being stupid: an enemy close by gets an answer
	var holding := u.order == "hold" or (u.order == "" and since < 0.0)
	# and horsemen never take a charge standing still
	if holding and d > (18.0 if u.mounted else 5.0):
		u.state = "hold"
	elif d < 8.0 and _blocked(u, e):
		var way := _way_round(u, e)
		if way == Vector3.ZERO:
			u.state = "wait"
		else:
			slide[u] = way
			u.state = "march"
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

# look for room at either shoulder of the man in the way
func _way_round(u: Unit, e: Unit) -> Vector3:
	var ahead := (e.position - u.position).normalized()
	var first := 1.0 if u.get_instance_id() % 2 else -1.0
	for side in [first, -first]:
		var way: Vector3 = ahead.rotated(Vector3.UP, side * 1.05)
		var spot := u.position + way * 1.1
		var free := true
		for o in men:
			if o != u and o.alive() and o.position.distance_squared_to(spot) < 0.6:
				free = false
				break
		if free:
			return way
	return Vector3.ZERO

func _act(u: Unit, delta: float) -> void:
	u.moving = 0.0
	if not u.alive():
		return
	u.timer -= delta
	u.cooldown -= delta
	if u.strike >= 0.0:
		u.strike -= delta
		if u.strike < 0.0:
			combat._land(u)
	var e := u.target
	var has := e != null and e.alive()
	var fresh := 0.65 + 0.35 * u.stamina
	var fwd := u.basis.z.normalized()
	var go := Vector3.ZERO        # the velocity he is after
	match u.state:
		"march":
			if has:
				var d := u.position.distance_to(e.position)
				var near := 15.0 if u.mounted else 7.0
				var rush := (d < near or u.order == "charge") and u.stamina > 0.3 and u.kind not in ["shield", "pike"]
				var aim := e.position - u.position
				var v: float = u.k.speed * fresh
				if d > near + 2.0 and u.order != "charge" and absf(aim.z) > absf(aim.x):
					# march in formation: keep your file and the slowest man's pace
					aim = Vector3(lane[u] - u.position.x, 0, signf(e.position.z - u.position.z) * 4.0)
					v = (2.6 if u.mounted else 1.25) * fresh
				elif rush:
					v *= 1.7
				elif not u.mounted and d > 3.0 and absf(aim.z) > absf(aim.x):
					# shields and pikes close as a wall: hold your place in it
					aim.x = lerpf(aim.x, lane[u] - u.position.x, 0.6)
				if not u.mounted and not rush:
					var ahead: float = (u.position.z - companies["%d:%s" % [u.team, u.group]].front) * (1.0 if u.team == 0 else -1.0)
					v *= clampf(1.0 - (ahead - 0.8) * 0.35, 0.55, 1.3)
				if slide.has(u):
					aim = slide[u]
					v = minf(v, 1.3)
				aim.y = 0
				go = aim.normalized() * v
				u.face(e.position if d < 3.0 else u.position + go, delta, 5.0)
				if u.mounted and rush:
					u.run_up += delta
				if rush:
					u.stamina = maxf(0.0, u.stamina - 0.03 * delta)
		"duel", "laststand":
			if has:
				u.face(e.position, delta)
				var d := u.position.distance_to(e.position)
				var to := (e.position - u.position).normalized()
				if d > u.k.reach:
					go = to * u.k.speed * 0.8
				elif d < u.k.reach * 0.55 or (u.kind == "pike" and d < 1.3):
					go = -to * 0.6
				elif u.cooldown > 0.5:
					# never stand like a post: circle and shift weight
					go = to.rotated(Vector3.UP, PI / 2) * sin(clock * 1.3 + u.nerve * 17.0) * 0.35
				if u.cooldown <= 0.0 and d <= u.k.reach + 0.3:
					combat.attack(u)
		"strike":
			if has:
				u.face(e.position, delta, 4.0)
				if u.position.distance_to(e.position) > u.k.reach * 0.8:
					go = (e.position - u.position).normalized() * 0.7
			if u.timer <= 0.0:
				u.state = "duel"
		"shoot":
			if has:
				u.face(e.position, delta)
				if u.cooldown <= 0.0:
					combat.attack(u)
		"back":
			if has:
				u.face(e.position, delta)
			go = -fwd * u.k.speed * fresh
		"waver":
			if has:
				u.face(e.position, delta, 4.0)
			go = -fwd * 0.55
		"flee":
			var away := Vector3(sin(u.nerve * 40.0) * 0.35 + u.position.x * 0.012, 0, -1.0 if u.team == 0 else 1.0).normalized()
			u.face(u.position + away, delta, 6.0)
			go = away * (6.0 if u.mounted else 2.8) * fresh
			u.stamina = maxf(0.0, u.stamina - 0.03 * delta)
			if absf(u.position.z) > 29.0:
				u.visible = false
				u.state = "gone"
		"wait":
			# press up gently behind the man ahead
			if has:
				go = (e.position - u.position).normalized() * 0.12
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
	if u.state == "down":
		vel[u] = Vector3.ZERO
		return
	# legs follow the body's real speed, so feet never skate on the spot
	var pull := 11.0 if u.mounted and go.length() < 1.0 else (3.0 if u.mounted else 5.0)
	var v: Vector3 = vel[u].move_toward(go, pull * delta)
	vel[u] = v
	u.position += v * delta
	u.moving = v.length() / (2.2 if u.mounted else 1.5)
	u.position.x = clampf(u.position.x, -HALF - 2, HALF + 2)

func _separate(delta: float) -> void:
	var give := minf(1.0, delta * 9.0) * 0.5   # shoulder past, don't bounce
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
				var push := Vector3(dx, 0, dz) / d * (room - d) * give
				a.position += push
				b.position -= push

# ---------------------------------------------------------------- loop
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: get_tree().reload_current_scene()
			KEY_C: cam.manual = false
			KEY_SPACE: speed = 0.0 if speed > 0.0 else 1.0
			KEY_1: speed = 0.3
			KEY_2: speed = 1.0
			KEY_3: speed = 2.5
			KEY_ESCAPE: get_tree().quit()

func _process(delta: float) -> void:
	var step := minf(delta, 0.05) * speed
	if shot_dir:
		step = 1.0 / 30.0
	clock += step
	fighting = clock > 4.0
	for tag in labels:
		tag.visible = clock < 8.0 or winner >= 0 and labels.find(tag) == winner
	if fighting:
		_think(step)
	orders_timer -= step
	if fighting and orders_timer <= 0.0:
		orders_timer = 0.5
		_read_orders()
		_muster()
	if step > 0.0:
		for u in men:
			if fighting:
				_act(u, step)
			u.pose(step)
		_separate(step)
		for u in men:
			u.position.y = World.ground(u.position.x, u.position.z)
		combat.fly(step)
	cam.follow(minf(delta, 0.05) if not shot_dir else step, men, clock, winner < 0)
	var up := [0, 0]
	for u in men:
		if u.alive() and u.state != "flee":
			up[u.team] += 1
	var line := "[center][color=#ff8a7d]%s   %d[/color]      ⚔      [color=#8fb4ff]%d   %s[/color][/center]" % [armies[0].name.replace("[", "("), up[0], up[1], armies[1].name.replace("[", "(")]
	if hud.text != line:
		hud.text = line
	if winner < 0 and fighting and (up[0] == 0 or up[1] == 0):
		winner = 0 if up[0] > 0 else 1
		labels[winner].text = armies[winner].name + " wins"
		print("RESULT ", armies[winner].name, " left=", up[winner], " t=", int(clock))
		if quick:
			print("TALLY ", combat.tally)
			get_tree().quit()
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
