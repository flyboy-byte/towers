extends RefCounted
# A drill: one battle with a commander's orders written down (--drill=<file.json>), and what the
# men did along the way. Also the badly-behaved commander ("chaos"). It only gives orders and
# looks; scripts/drill.py runs the files and compares. Designed from the Codex audit,
# docs/audit/2026-12-29-codex-proving-ground.md.

const MOVED := 1.5      # metres before a company has visibly set off

var game
var plan := {}
var done := false
var _next := 0
var _dice := RandomNumberGenerator.new()      # never the battle's dice
var _chaos_at := 0.0
var _marks := {}        # "side:company" -> what has happened to it
var _seen := {}         # order number -> [sent at, company keys]
var _tally := {"orders": 0, "arrived": 0, "lapsed": 0, "stale": 0, "captain": 0}

func _init(of, path: String) -> void:
	game = of
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(raw) != TYPE_DICTIONARY:
		push_error("drill: cannot read " + path)
		return
	plan = raw
	_dice.seed = int(plan.get("chaos", {}).get("seed", 1))
	_chaos_at = float(plan.get("chaos", {}).get("from", 2.0))
	if plan.has("shots"):
		game.shots = plan.shots.map(func(t: Variant) -> float: return float(t) + 4.0)

func _living(c: Dictionary) -> Array:
	return c.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe and u.state != "flee")

# only the men the last order named, so that half a company sent off is not averaged with the half that stayed
func _meant(key: String) -> Array:
	var men := _living(game.companies[key])
	var who: Array = _marks[key].get("who", []) if _marks.has(key) else []
	return men.filter(func(u: Unit) -> bool: return game.command.listens(u, who)) if who else men

func _mid(men: Array) -> Vector3:
	var at := Vector3.ZERO
	for u: Unit in men:
		at += u.position / men.size()
	return at

func _start() -> void:
	game.command.sent.connect(_sent)
	game.command.arrived.connect(_arrived)
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		var at := _mid(_living(c))
		_marks[key] = {"men0": _living(c).size(), "last": at, "from": at, "ordered": -1.0, "heard": -1.0, "moved": -1.0,
			"walked": 0.0, "idle": 0.0, "fight": 0.0, "captain": 0, "loose": 0.0, "does": "", "spot": null, "foe": 999.0}
	_camera()

# overhead, commander, side or ground: the same view for the old build and the new
func _camera() -> void:
	var view := str(plan.get("camera", ""))
	if view == "":
		return
	var set: Array = {"overhead": [0.0, 1.45, 75.0], "commander": [0.0, 0.8, 62.0], "side": [PI / 2, 0.25, 35.0], "ground": [0.6, 0.08, 14.0]}.get(view, [0.0, 0.8, 62.0])
	game.cam.manual = true
	game.cam.yaw = set[0]
	game.cam.pitch = set[1]
	game.cam.dist = set[2]
	game.cam.focus = Vector3.ZERO

func _sent(team: int, o: Dictionary) -> void:
	var captain: bool = o.get("by", "") == "captain"
	var keys := []
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.team == team and c.men.any(func(u: Unit) -> bool: return game.command.listens(u, o.who)):
			keys.append(key)
	if captain:
		_tally.captain += 1
		for key: String in keys:
			# acting after the general's order is done is his job; inside the first seconds it is in the way
			var m: Dictionary = _marks.get(key, {})
			if m and m.ordered >= 0.0:
				m.captain += 1
				m.get_or_add("took_over", snappedf(game.battle_time() - m.ordered, 0.1))
				m.get_or_add("took_over_do", o.do)
		return
	if team != 0:
		return
	_seen[int(o.no)] = [game.battle_time(), keys]

func _arrived(team: int, o: Dictionary, status: String, _detail: String) -> void:
	var no := int(o.get("no", 0))
	if team != 0 or not _seen.has(no):
		return
	_tally["arrived" if status == "ok" else status] = _tally.get("arrived" if status == "ok" else status, 0) + 1
	for key: String in _seen[no][1]:
		var m: Dictionary = _marks[key]
		if status == "ok" and m.heard < 0.0 and m.ordered >= 0.0:
			m.heard = snappedf(game.battle_time() - m.ordered, 0.1)

func give(raw: Dictionary) -> void:
	var team := War.SIDE.find(str(raw.get("side_of", "red")))
	var o := raw.duplicate()
	o.erase("t")
	o.erase("side_of")
	var clean := Command.clean(o)
	var now: float = game.battle_time()
	var keys := []
	for key: String in _marks:
		var c: Dictionary = game.companies[key]
		if c.team == team and c.men.any(func(u: Unit) -> bool: return game.command.listens(u, clean.who)):
			keys.append(key)
	if team == 0:
		_tally.orders += 1
		for key: String in keys:
			var m: Dictionary = _marks[key]
			var at := _mid(_living(game.companies[key]).filter(func(u: Unit) -> bool: return game.command.listens(u, clean.who)))
			m.merge({"who": clean.who, "ordered": now, "heard": -1.0, "moved": -1.0, "walked": 0.0, "idle": 0.0, "fight": 0.0, "captain": 0, "loose": 0.0, "from": at, "last": at, "does": clean.do,
				"spot": Vector3(Command.across(team, clean.spot.x), 0, Command.ahead(team, clean.spot.y)) if clean.do == "move" else null}, true)
			m.erase("took_over")
			m.erase("took_over_do")
	if clean.when.is_empty():
		game.command.send(team, clean)
	else:
		game.command.keep(team, clean)
	game.input_log.append({"tick": game.ticks, "side": War.SIDE[team], "kind": "order", "order_no": game.command.sent_count, "data": o})

# changes their mind, grabs the wrong men, points at nowhere: a person who is losing
func _fumble() -> void:
	var mine := []
	for key: String in game.companies:
		if game.companies[key].team == 0 and not _living(game.companies[key]).is_empty():
			mine.append(game.companies[key].name)
	if mine.is_empty():
		return
	var pick := func(a: Array) -> Variant: return a[_dice.randi() % a.size()]
	for i in (3 if _dice.randf() < 0.15 else 1):
		var who := []
		if _dice.randf() < 0.15:
			who = ["all"]
		else:
			for j in 1 + int(_dice.randf() < 0.3) + int(_dice.randf() < 0.1):
				who.append(pick.call(mine))
		var o := {"who": who, "do": pick.call(["move", "move", "move", "hold", "charge", "fall_back", "advance", "guard", "rally"])}
		if o.do == "move":
			o.side = _dice.randf_range(-45.0, 45.0)
			o.ahead = _dice.randf_range(-35.0, 35.0)      # some of it in the river, some off the field
			if _dice.randf() < 0.4:
				o.width = _dice.randf_range(2.0, 40.0)
			if _dice.randf() < 0.3:
				o.form = pick.call(Form.NAMES)
		if o.do == "guard":
			o.target = pick.call(mine)
		give(o)

# called once a tick while the battle runs
func step() -> void:
	if done:
		return
	if _marks.is_empty():
		_start()
	var now: float = game.battle_time()
	var orders: Array = plan.get("orders", [])
	while _next < orders.size() and float(orders[_next].get("t", 0.0)) <= now:
		give(orders[_next])
		_next += 1
	var chaos: Dictionary = plan.get("chaos", {})
	if chaos and now >= _chaos_at and now < float(chaos.get("till", 40.0)):
		_chaos_at = now + float(chaos.get("every", 1.5))
		_fumble()
	if game.ticks % 15 == 0:
		_look(now)
	if plan.has("capture_at") and now >= float(plan.capture_at):
		plan.erase("capture_at")
		print("KEPT ", preload("res://capture.gd").grab(game))
	if now >= float(plan.get("seconds", 40.0)):
		report()
		game.get_tree().quit()

func _look(now: float) -> void:
	for key: String in _marks:
		var m: Dictionary = _marks[key]
		var men := _meant(key)
		if men.is_empty():
			continue
		var at := _mid(men)
		var step_len: float = Vector2(at.x - m.last.x, at.z - m.last.z).length()
		m.last = at
		var busy := men.any(func(u: Unit) -> bool: return u.foes > 0 or u.target != null and u.target.alive() and u.position.distance_to(u.target.position) < u.k.reach + 1.0)
		if busy:
			m.fight += 0.5
		if m.ordered < 0.0:
			continue
		m.walked += step_len
		if not busy:      # how strung out they get on the way: the worst seen, metres from their middle
			var out := 0.0
			for u: Unit in men:
				out += u.position.distance_to(at) / men.size()
			m.loose = maxf(m.loose, out)
		if m.moved < 0.0 and Vector2(at.x - m.from.x, at.z - m.from.z).length() > MOVED:
			m.moved = snappedf(now - m.ordered, 0.1)
		if not busy and step_len < 0.15 and m.does in ["move", "advance", "charge", "fall_back"]:
			m.idle += 0.5

func report() -> void:
	if done:
		return
	done = true
	var out := {}
	for key: String in _marks:
		var m: Dictionary = _marks[key]
		var men := _meant(key)
		var at: Vector3 = _mid(men) if men else m.last
		var row := {"men": "%d>%d" % [m.men0, _living(game.companies[key]).size()]}
		if m.ordered >= 0.0:
			var straight := Vector2(at.x - m.from.x, at.z - m.from.z).length()
			row.merge({"order": m.does, "heard_s": m.heard, "moved_s": m.moved, "walked_m": roundi(m.walked), "net_m": roundi(straight), "idle_s": roundi(m.idle), "fought_s": roundi(m.fight), "captain": m.captain, "loose_m": roundi(m.loose)})
			if m.has("took_over"):
				row.took_over = "%s@%.1fs" % [m.took_over_do, m.took_over]
			if m.spot != null:
				row.short_m = roundi(Vector2(at.x - m.spot.x, at.z - m.spot.z).length())
		else:
			row.drift_m = roundi(Vector2(at.x - m.from.x, at.z - m.from.z).length())
		var shooters := men.filter(func(u: Unit) -> bool: return u.shoots())
		if shooters.size() > men.size() / 2:
			var near := 999.0
			for u: Unit in game.men:
				if u.team != game.companies[key].team and u.alive() and not u.safe and u.state != "flee":
					near = minf(near, at.distance_to(u.position))
			row.foe_m = roundi(near)
		if plan.get("where", false):
			row.at = "side %d ahead %d" % [roundi(Command.across(game.companies[key].team, at.x)), roundi(Command.ahead(game.companies[key].team, at.z))]
		out[key] = row
	print("DRILL ", JSON.stringify({"t": roundi(game.battle_time()), "tally": _tally, "companies": out}))
