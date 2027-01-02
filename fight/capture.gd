extends RefCounted
# "What the hell was that?" (F9): keeps what is needed to see the last moments again. Everything
# stays on this computer, in user://reports/. scripts/drill.py --report <folder> replays it, and
# scripts/report.py reads it without starting Godot.
# Idea from the Codex audit, docs/audit/2026-12-29-codex-proving-ground.md.

const SCHEMA := "report-v2"
const TRACE_WINDOW_S := 20.0
const TRACE_MAX := 120

static var _trace: Array = []
static var _trace_game_id := 0
static var _trace_last_tick := -1

static func clear() -> void:
	_trace.clear()
	_trace_game_id = 0
	_trace_last_tick = -1

static func _sync_game(game) -> void:
	var gid := int(game.get_instance_id())
	if gid != _trace_game_id or game.ticks < _trace_last_tick:
		_trace.clear()
		_trace_game_id = gid
	_trace_last_tick = game.ticks
	var cutoff: float = game.battle_time() - TRACE_WINDOW_S
	while not _trace.is_empty() and float(_trace[0].t) < cutoff:
		_trace.pop_front()
	while _trace.size() > TRACE_MAX:
		_trace.pop_front()

static func _pt2(v: Variant) -> Variant:
	if v is Vector3:
		return [snappedf(v.x, 0.1), snappedf(v.z, 0.1)] if v != Vector3.INF and is_finite(v.x) and is_finite(v.z) else null
	if v is Vector2:
		return [snappedf(v.x, 0.1), snappedf(v.y, 0.1)] if v != Vector2.INF and is_finite(v.x) and is_finite(v.y) else null
	if v is Array and v.size() == 2 and (typeof(v[0]) in [TYPE_INT, TYPE_FLOAT]) and (typeof(v[1]) in [TYPE_INT, TYPE_FLOAT]):
		return [snappedf(float(v[0]), 0.1), snappedf(float(v[1]), 0.1)] if is_finite(float(v[0])) and is_finite(float(v[1])) else null
	return null

static func _cam(game) -> Variant:
	if game.cam == null:
		return null
	var f: Vector3 = game.cam.focus
	return {
		"yaw": snappedf(game.cam.yaw, 0.01),
		"pitch": snappedf(game.cam.pitch, 0.01),
		"dist": snappedf(game.cam.dist, 0.1),
		"focus": [snappedf(f.x, 0.1), snappedf(f.y, 0.1), snappedf(f.z, 0.1)] if is_finite(f.x) and is_finite(f.y) and is_finite(f.z) else null,
	}

static func _safe_who(raw: Variant) -> Array:
	var out := []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item in raw.slice(0, 24):
		out.append(str(item).left(24))
	return out

# Single hook for Reins._order(o), right after o.who is settled.
# Bounded last 20 s of game-only order records (never free text or arbitrary keys).
# Order number is 0 until sent; scripts/report.py links it later through game.input_log.
static func note_order(game, o: Dictionary) -> void:
	if game == null or typeof(o) != TYPE_DICTIONARY:
		return
	_sync_game(game)
	var team: int = int(game.reins.team) if game.reins != null else 0
	var picked_now: Array = ["all"] if (game.reins != null and game.reins.everyone) else (_safe_who(game.reins.picked.keys()) if game.reins != null else [])
	var world_target: Variant = null
	if o.get("side") != null and o.get("ahead") != null and (typeof(o.side) in [TYPE_INT, TYPE_FLOAT]) and (typeof(o.ahead) in [TYPE_INT, TYPE_FLOAT]):
		var sx := float(o.side)
		var sz := float(o.ahead)
		if is_finite(sx) and is_finite(sz):
			world_target = _pt2(Vector3(Command.across(team, sx), 0.0, Command.ahead(team, sz)))
	var verb := str(o.get("do", ""))
	var entry := {
		"t": snappedf(game.battle_time(), 0.01),
		"tick": game.ticks,
		"side": War.SIDE[team] if team >= 0 and team < War.SIDE.size() else "red",
		"picked": picked_now,
		"who": _safe_who(o.get("who", [])),
		"target": world_target,
		"order_no": int(o.get("no", 0)),
		"verb": verb if verb in Command.DO else "",
		"camera": _cam(game),
	}
	var named := str(o.get("target", ""))
	if named != "":
		entry.target_name = named.left(24)
	if o.get("wing") != null and str(o.get("wing", "")) in Command.WINGS:
		entry.wing = str(o.get("wing", ""))
	if o.get("turn") != null and (typeof(o.turn) in [TYPE_INT, TYPE_FLOAT]) and is_finite(float(o.turn)):
		entry.turn = snappedf(float(o.turn), 0.1)
	if o.get("width") != null and (typeof(o.width) in [TYPE_INT, TYPE_FLOAT]) and float(o.width) > 0.0 and is_finite(float(o.width)):
		entry.width = snappedf(float(o.width), 0.1)
	if o.get("form") != null and str(o.get("form", "")) in Form.NAMES:
		entry.form = str(o.get("form", ""))
	if o.get("keep") == true:
		entry.keep = true
	if o.get("then") == "charge":
		entry.then = "charge"
	if o.get("via") is Array and not o.via.is_empty():
		var pts := []
		for p in o.via.slice(0, 4):
			var pt: Variant = _pt2(p)
			if pt != null:
				pts.append(pt)
		if not pts.is_empty():
			entry.via = pts
	_trace.append(entry)

static func _order_summary(o: Dictionary) -> Dictionary:
	var out := {
		"no": int(o.get("no", 0)),
		"who": _safe_who(o.get("who", [])),
		"do": str(o.get("do", "")) if str(o.get("do", "")) in Command.DO else "",
	}
	if o.has("by") and str(o.get("by", "")) in ["general", "captain", "player", "ai"]:
		out.by = str(o.get("by", ""))
	if str(o.get("target", "")) != "":
		out.target = str(o.get("target", "")).left(24)
	if o.get("spot") is Vector2 and is_finite(o.spot.x) and is_finite(o.spot.y):
		out.side = snappedf(o.spot.x, 0.1)
		out.ahead = snappedf(o.spot.y, 0.1)
	elif o.get("side") != null and o.get("ahead") != null and (typeof(o.side) in [TYPE_INT, TYPE_FLOAT]) and (typeof(o.ahead) in [TYPE_INT, TYPE_FLOAT]) and is_finite(float(o.side)) and is_finite(float(o.ahead)):
		out.side = snappedf(float(o.side), 0.1)
		out.ahead = snappedf(float(o.ahead), 0.1)
	if o.get("turn") != null and (typeof(o.turn) in [TYPE_INT, TYPE_FLOAT]) and is_finite(float(o.turn)):
		out.turn = snappedf(rad_to_deg(float(o.turn)) if o.get("spot") is Vector2 else float(o.turn), 0.1)
	if o.get("width") != null and (typeof(o.width) in [TYPE_INT, TYPE_FLOAT]) and float(o.width) > 0.0 and is_finite(float(o.width)):
		out.width = snappedf(float(o.width), 0.1)
	if o.get("form") != null and str(o.get("form", "")) in Form.NAMES:
		out.form = str(o.get("form", ""))
	if o.get("keep") == true:
		out.keep = true
	if o.get("then") == "charge":
		out.then = "charge"
	return out

static func _mean_pt(items: Array) -> Variant:
	if items.is_empty():
		return null
	var acc := Vector3.ZERO
	for p: Vector3 in items:
		acc += p
	return _pt2(acc / float(items.size()))

static func grab(game) -> String:
	_sync_game(game)
	var folder := "user://reports/%s" % Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute(folder)
	var armies := []
	for a: Dictionary in game.armies:
		armies.append(a.raw.duplicate(true))      # the army as it was laid out, not as it stands now
	var companies := []
	for c: Dictionary in game.companies.values():
		var live: Array = c.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe)
		var standing: Array = live.filter(func(u: Unit) -> bool: return u.state != "flee")
		var live_pts := []
		var stand_pts := []
		var goal_pts := []
		var told_pts := []
		var doing := {}
		var heard := {}
		for u: Unit in live:
			live_pts.append(u.position)
		for u: Unit in standing:
			stand_pts.append(u.position)
			doing[u.order] = doing.get(u.order, 0) + 1
			var hk := str(u.heard)
			heard[hk] = heard.get(hk, 0) + 1
			if u.order == "move" and u.goal != Vector3.INF and is_finite(u.goal.x) and is_finite(u.goal.z):
				goal_pts.append(u.goal)
			if u.told_ground != Vector3.INF and is_finite(u.told_ground.x) and is_finite(u.told_ground.z):
				told_pts.append(u.told_ground)
		companies.append({
			"side": War.SIDE[c.team], "name": c.name,
			"men": live.size(), "standing": standing.size(), "fleeing": live.size() - standing.size(),
			"at": _mean_pt(live_pts), "standing_at": _mean_pt(stand_pts),
			"goal": _mean_pt(goal_pts), "told_ground": _mean_pt(told_pts),
			"orders": doing, "heard": heard,
		})
	var runners := []
	for r: Array in game.command.runners:
		runners.append({"due": snappedf(float(r[0]), 0.01), "side": War.SIDE[r[1]], "order": _order_summary(r[2]) if r[2] is Dictionary else {"raw": str(r[2])}})
	var reins_queue := []
	if game.reins:
		for w in game.reins._wait:
			if w is Dictionary:
				reins_queue.append(_order_summary(w))
	var trace_copy: Array = _trace.duplicate(true) if _trace_game_id == int(game.get_instance_id()) else []
	var out := []
	var build := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "describe", "--always", "--dirty"], out) == 0:
		build = [str(out[0]).strip_edges()]
	var bundle := {
		"schema": SCHEMA,
		"build": build[0] if build else str(ProjectSettings.get_setting("application/config/version", "unknown")),
		"seed": game.luck_seed, "map": game.field[0], "size": game.field[1], "tick": game.ticks, "seconds": game.battle_time(),
		"sent_count": game.command.sent_count,
		"armies": armies, "inputs": game.input_log.duplicate(true), "companies": companies,
		"runners": runners, "reins_queue": reins_queue,
		"rules": [str(game.command.rules[0]), str(game.command.rules[1])],
		"captains": game.generals.map(func(g: Variant) -> Variant: return str(g.get("bound")) if g != null else null),
		"picked": _safe_who(game.reins.picked.keys()) if game.reins else [],
		"everyone": game.reins.everyone if game.reins else false,
		"news": [game.command.heard[0].duplicate(), game.command.heard[1].duplicate()],
		"camera": _cam(game),
		"trace": trace_copy,
		"trace_meta": {"window_s": TRACE_WINDOW_S, "max_entries": TRACE_MAX, "recorded": trace_copy.size()},
	}
	var f := FileAccess.open(folder + "/report.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(bundle, " "))
	f.close()
	if DisplayServer.get_name() != "headless":
		game.get_viewport().get_texture().get_image().save_png(folder + "/shot.png")
	return ProjectSettings.globalize_path(folder)
