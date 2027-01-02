extends RefCounted
# Watches the battle and says what matters. For a spectator it names moments every few seconds;
# for a person leading a side it shows the ONE visible threat that matters now (never reading
# the rival's hidden plan or orders, never duplicating captain news) and says the turning point
# once in plain cause and effect. Changes nothing, throws no dice, calls no model.

const GAP := 9.0        # battle seconds between two spectator lines
const HELD := 15.0      # this long after first blows, a company still out of it is a reserve
const THREAT_HOLD := 4.0 # minimum battle seconds a chosen threat stays put (prevents flickering)

var _said := {}          # key -> true: each spectator thing is said once
var _last := -99.0
var _met := -1.0         # battle time of the first blows
var _fresh := {}         # company key -> true while it has not yet fought

# Player-mode state (purely derived from visible units & own companies)
var _threat := {}        # active single threat shown to the commander
var _threat_at := -99.0  # battle time when _threat was picked
var _turn_said := false  # turning point is said ONCE per battle
var _held_front := {}    # own company key -> true once it held melee in front
var _prev_blocked := [0.0, 0.0]

func current_threat_text() -> String:
	return str(_threat.get("text", ""))

var tide := Tide.new()   # the few things everybody is told

func tick(game: Node) -> void:
	if not game.over:
		tide.tick(game, int(game.reins.team) if game.reins != null else -1)
	if game.reins != null:
		_tick_player(game, int(game.reins.team))
		return
	if not (game.quick or not (1 in Lobby.leads or 2 in Lobby.leads)):
		return
	var now: float = game.battle_time()
	if not _turn_said:
		_first_break(game, now)
	var found: Array = []      # [priority, key, team, words]
	_reserves(game, now, found)
	if now - _last < GAP:
		return
	for c: Dictionary in game.companies.values():
		var men := _up(c)
		if men.size() < 4:
			continue
		var who := Tide.card(game, -1, c.team, c.name)
		if str(c.why) == "cut off" and c.shaken > game.clock:
			found.append([5, "cut %d:%s" % [c.team, c.name], c.team, "%s cut off" % who])
		var shooters := men.filter(func(u: Unit) -> bool: return u.shoots()).size()
		if men.size() >= 6 and shooters * 2 > men.size() and _near(game, 1 - c.team, c.mid, 9.0) >= 4 and _near(game, c.team, c.mid, 12.0, true) < 3:
			found.append([3, "bows %d:%s" % [c.team, c.name], c.team, "Enemy men closing on %s, nobody near to help" % who])
		elif c.engaged >= 3:
			var threat := _on_flank(game, c)
			if not threat.is_empty():
				found.append([4, "flank %d:%s" % [c.team, c.name], c.team, "%s at %s, from the side" % [Tide.card(game, -1, threat.team, threat.name), who]])
	for team in 2:
		if game.accord != null and not game.accord.held.is_empty():
			var free: int = game.accord.reachable(team).size()
			if free >= 2:
				found.append([4, "free %d" % team, team, "%s beside %d prisoners" % [game.armies[team].name, free]])
		var running := 0
		for u: Unit in game.men:
			if u.team == team and u.state == "flee" and not u.feigning():
				running += 1
		if running >= 6 and running * 4 >= game.up[team] + running:
			found.append([2, "running %d" % team, team, "%s: %d men running" % [game.armies[team].name, running]])
	found = found.filter(func(f: Array) -> bool: return not _said.has(f[1]))
	if found.is_empty():
		return
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var line: Array = found[0]
	_said[line[1]] = true
	_last = now
	game.hud.say(line[2], "", line[3], "event")
	if game.quick:
		print("SAW %d:%02d %s" % [int(now) / 60, int(now) % 60, line[3]])

# ---------------------------------------------------------------- player mode
func _tick_player(game: Node, team: int) -> void:
	if game.over:
		game.hud.set_threat({})
		return
	var now: float = game.battle_time()
	var blocked := _blocked_totals(game)
	_track_front_holding(game, team, blocked[team] > _prev_blocked[team] + 15.0)
	_prev_blocked = blocked

	if not _turn_said and now - tide._said >= Tide.APART:
		_check_turning_point(game, team, now, blocked)

	var best := _find_player_threat(game, team, now)
	if best.is_empty():
		# Clear if expired or resolved
		if not _threat.is_empty() and now >= _threat_at + THREAT_HOLD:
			_threat = {}
	elif _threat.is_empty():
		_threat = best
		_threat_at = now
	else:
		var same_key: bool = best.key == _threat.key
		var higher: bool = int(best.prio) > int(_threat.prio)
		var held_long: bool = now >= _threat_at + THREAT_HOLD
		if same_key:
			# Refresh live positions smoothly without resetting timer
			_threat.from = best.from
			_threat.to = best.to
			_threat.text = best.text
			_threat.side = best.side
		elif higher or held_long:
			_threat = best
			_threat_at = now

	if not _threat.is_empty():
		# Keep positions fresh if target company moved while held
		var ck := "%d:%s" % [team, str(_threat.raw_company)]
		if game.companies.has(ck):
			var c: Dictionary = game.companies[ck]
			if _up(c).is_empty():
				_threat = {}
			else:
				_threat.to = c.mid
	game.hud.set_threat(_threat)

func _track_front_holding(game: Node, team: int, blocked_more: bool) -> void:
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.team != team:
			continue
		if c.engaged >= 2 or (blocked_more and c.engaged >= 1):
			_held_front[key] = true

# Only reads visible enemy positions/kinds (command._seen) and own company positions.
# Never reads rival rules, orders, hunt targets or hidden units.
# Groups visible bodies by where they stand relative to each company's facing
# (behind, left side, right side, ahead) so flankers cannot merge into a centre blob.
func _find_player_threat(game: Node, team: int, now: float) -> Dictionary:
	var own: Array = []
	for c: Dictionary in game.companies.values():
		if c.team != team:
			continue
		var men := _up(c)
		if men.size() < 2:
			continue
		var shooters := men.filter(func(u: Unit) -> bool: return u.shoots()).size()
		own.append({"c": c, "men": men, "n": men.size(), "shooters": shooters * 2 > men.size(), "name": Tide.card(game, team, team, c.name)})
	if own.is_empty():
		return {}

	var seen_foes: Array[Unit] = []
	for u: Unit in game.men:
		if u.team != team and u.alive() and not u.safe and u.state != "flee" and game.command._seen(team, u):
			seen_foes.append(u)
	if seen_foes.is_empty():
		return {}

	var cands: Array = []
	for o: Dictionary in own:
		var c: Dictionary = o.c
		var cname: String = o.name
		var face: Vector3 = c.face
		face.y = 0.0
		if face.length_squared() < 0.01:
			face = Command.facing(team, 0.0)
		face = face.normalized()
		var shaken_now: bool = c.shaken > game.clock
		var is_flanked: bool = shaken_now and ("flank" in str(c.why))
		var is_cut_off: bool = shaken_now and str(c.why) == "cut off"

		# Bucket visible enemy bodies physically around this company.
		var sides := {} # "behind" | "your left" | "your right" | "ahead" -> {sum, n, kinds, dist_sum, min_d}
		for u: Unit in seen_foes:
			var to: Vector3 = u.position - c.mid
			to.y = 0.0
			var far := to.length()
			if far < 1.5 or far > 36.0:
				continue
			var dir := to / far
			var across_rel := Command.across(team, u.position.x - c.mid.x)
			var dot := dir.dot(face)
			var bucket := "ahead"
			if dot < -0.35 and absf(across_rel) < 6.0:
				bucket = "behind"
			elif absf(across_rel) >= 6.0 and dot <= 0.88:
				bucket = "your left" if across_rel < 0.0 else "your right"
			elif dot <= 0.35:
				bucket = "your left" if across_rel < 0.0 else "your right"
			if not sides.has(bucket):
				sides[bucket] = {"sum": Vector3.ZERO, "n": 0, "kinds": {}, "min_d": 999.0}
			var b: Dictionary = sides[bucket]
			b.sum += u.position
			b.n += 1
			b.min_d = minf(float(b.min_d), far)
			b.kinds[u.kind] = int(b.kinds.get(u.kind, 0)) + 1

		for bucket: String in sides:
			var b: Dictionary = sides[bucket]
			var count := int(b.n)
			if count < 3:
				continue
			var fpos: Vector3 = b.sum / count
			var far := float(b.min_d)
			var to_mid: Vector3 = fpos - c.mid
			to_mid.y = 0.0
			var main_kind := _top_kind(b.kinds)
			var foe_word := _plural_cap(game, main_kind) if int(b.kinds[main_kind]) * 2 >= count else "Enemy men"
			var screening := _near(game, team, c.mid + to_mid * 0.55, 6.0, true)

			# 1. Actively hit on the side or cut off right now (highest urgency)
			if is_flanked and bucket != "ahead" and far <= 18.0:
				cands.append({
					"prio": 5, "dist": far,
					"key": "flanked:%s:%s" % [c.name, bucket],
					"text": _from_words("%s hitting %s" % [foe_word, cname], bucket),
					"from": fpos, "to": c.mid, "side": bucket,
					"company": cname, "raw_company": c.name, "kind": main_kind,
				})
				continue
			if is_cut_off and far <= 14.0:
				cands.append({
					"prio": 5, "dist": far,
					"key": "cutoff:%s" % c.name,
					"text": "%s cutting off %s" % [foe_word, cname],
					"from": fpos, "to": c.mid, "side": bucket,
					"company": cname, "raw_company": c.name, "kind": main_kind,
				})
				continue

			# 2. Bodies coming round the side or behind, with few friends between
			if bucket != "ahead" and screening < 3 and o.n >= 3 and far <= 32.0:
				var prio := 4 if (far <= 24.0 or c.engaged >= 1) else 3
				cands.append({
					"prio": prio, "dist": far,
					"key": "flank:%s:%s" % [c.name, bucket],
					"text": _from_words("%s at %s" % [foe_word, cname], bucket),
					"from": fpos, "to": c.mid, "side": bucket,
					"company": cname, "raw_company": c.name, "kind": main_kind,
				})
				continue

			# 3. Unprotected shooters with enemies closing in
			if o.shooters and far <= 22.0 and _near(game, team, c.mid, 10.0, true) < 3:
				cands.append({
					"prio": 4 if far <= 14.0 else 3, "dist": far,
					"key": "bows:%s:%s" % [c.name, bucket],
					"text": "%s closing on %s, nobody near to help" % [foe_word, cname],
					"from": fpos, "to": c.mid, "side": bucket,
					"company": cname, "raw_company": c.name, "kind": main_kind,
				})
				continue

			# 4. Outnumbered straight ahead before contact
			if now >= 2.0 and bucket == "ahead" and far <= 22.0 and count >= o.n * 1.4 and o.n >= 4 and c.engaged < 2:
				cands.append({
					"prio": 2, "dist": far,
					"key": "front:%s" % c.name,
					"text": "%s coming at %s, %d to %d" % [foe_word, cname, count, o.n],
					"from": fpos, "to": c.mid, "side": "ahead",
					"company": cname, "raw_company": c.name, "kind": main_kind,
				})

	if cands.is_empty():
		return {}
	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.prio) != int(b.prio):
			return int(a.prio) > int(b.prio)
		return float(a.dist) < float(b.dist))
	return cands[0]

func _top_kind(kinds: Dictionary) -> String:
	var best := ""
	var best_n := 0
	for k: String in kinds:
		if int(kinds[k]) > best_n:
			best_n = int(kinds[k])
			best = k
	return best

func _check_turning_point(game: Node, team: int, now: float, blocked: Array) -> void:
	# 1. Own company turned by flank or cut off (strongest personal turning point)
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.team != team or c.turn.is_empty():
			continue
		var cname := Tide.card(game, team, team, c.name)
		var why := str(c.turn.get("why", ""))
		var held := bool(_held_front.get(key, false))
		var words := ""
		if "flank" in why:
			words = "%s held them in front, but they were hit from the side." % cname if held else "%s %s hit from the side." % [cname, Tide.was(str(c.name))]
		elif why == "cut off":
			words = "%s held on, but they were cut off with no friends near." % cname if held else "%s %s cut off with no friends near." % [cname, Tide.was(str(c.name))]
		if words != "":
			_emit_turn(game, team, now, words, c.mid)
			return

	# 2. First break on either side, explained in cause and effect from recorded facts
	for c: Dictionary in game.companies.values():
		if not c.broken or c.has("joined"):
			continue
		var cname := Tide.card(game, team, c.team, c.name)
		var words := ""
		if c.team == team:
			if c.near_foes >= c.near_allies + 2:
				words = "%s %s outnumbered and gave way first." % [cname, Tide.was(str(c.name))]
			else:
				words = "%s wore down and gave way first." % cname
		else:
			var twhy := str(c.turn.get("why", "")) if not c.turn.is_empty() else ""
			var theirs := _mid(cname)
			if "flank" in twhy:
				words = "Your men hit %s from the side, and it gave way." % theirs
			elif twhy == "cut off":
				words = "%s %s cut off, and it gave way." % [cname, Tide.was(str(c.name))]
			elif float(blocked[team]) >= 250.0 and float(blocked[team]) >= float(blocked[1 - team]) * 1.5:
				var anchor := _strongest_holder(game, team)
				words = "%s held the front, and %s gave way." % [anchor, theirs] if anchor != "" else "Your front line held, and %s gave way." % theirs
			else:
				words = "%s %s the first to give way." % [cname, Tide.was(str(c.name))]
		_emit_turn(game, c.team, now, words, c.mid)
		return

# For a watcher: the first company to give way, and what had been seen to happen to it before. In that order, and no more than that.
func _first_break(game: Node, now: float) -> void:
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if not c.broken or c.has("joined") or c.men.size() < Tide.COMPANY:
			continue
		if not tide.room(now):
			return
		var first := true      # a handful of men with fire pots may have gone before them
		for o: Dictionary in game.companies.values():
			first = first and int(o.get("broke_tick", c.broke_tick)) >= int(c.broke_tick)
		var words := ("%s gave way first." if first else "%s gave way.") % Tide.card(game, -1, c.team, c.name)
		if not c.turn.is_empty():
			var beside := str(tide.by.get(key, ""))
			words += " They had been %s at %d:%02d%s." % [c.turn.why, int(c.turn.t) / 60, int(c.turn.t) % 60, ", with %s beside or behind them" % Tide.card(game, -1, 1 - c.team, beside) if beside != "" else ""]
		_emit_turn(game, c.team, now, words, c.mid)
		return

func _emit_turn(game: Node, team: int, now: float, words: String, at: Vector3) -> void:
	_turn_said = true
	tide._said = now
	if not WhatIf.clip.is_empty() or game.replay and game.replay.seeking(game):
		return
	if game.quick:
		print("FIRST ", words)
	if game.hud:
		game.hud.say_turning_point(words, team, at)

func _strongest_holder(game: Node, team: int) -> String:
	var best_name := ""
	var best_n := 0
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.team != team:
			continue
		var n := _up(c).size()
		if _held_front.get(key, false) and n > best_n:
			best_n = n
			best_name = Tide.card(game, team, team, c.name)
	return best_name

func _blocked_totals(game: Node) -> Array:
	var out := [0.0, 0.0]
	if game.combat == null:
		return out
	for who: String in game.combat.support:
		var t := int(who.get_slice(" ", 0))
		if t >= 0 and t < 2:
			out[t] += float(game.combat.support[who].get("blocked", 0.0))
	return out

# ---------------------------------------------------------------- spectator helpers
# a company that stayed out of it while the others fought, now going in
func _reserves(game: Node, now: float, found: Array) -> void:
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if _met < 0.0 and c.engaged >= 2:
			_met = now
		if not _fresh.has(key):
			_fresh[key] = true
		if _fresh[key] and c.engaged >= 2:
			_fresh[key] = false
			if _met >= 0.0 and now - _met >= HELD and _up(c).size() >= 6:
				found.append([3, "reserve " + key, c.team, "%s joining the fight" % Tide.card(game, -1, c.team, c.name)])
				_last = minf(_last, now - GAP)      # it happens once; say it now or never

# an enemy company not yet fighting, close by and well off to the side or behind, with no friend between
func _on_flank(game: Node, c: Dictionary) -> Dictionary:
	for o: Dictionary in game.companies.values():
		if o.team == c.team or o.engaged >= 2 or _up(o).size() < 6:
			continue
		var to: Vector3 = o.mid - c.mid
		to.y = 0.0
		var far := to.length()
		if far < 6.0 or far > 18.0 or to.normalized().dot(c.face) > 0.4:
			continue
		if _near(game, c.team, c.mid + to * 0.6, 6.0) < 3:
			return o
	return {}

func _up(c: Dictionary) -> Array:
	return c.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe and u.state != "flee")

func _near(game: Node, team: int, at: Vector3, within: float, foot_only := false) -> int:
	var n := 0
	for u: Unit in game.men:
		if u.team == team and u.alive() and not u.safe and u.state != "flee" and not (foot_only and u.shoots()) and u.position.distance_squared_to(at) < within * within:
			n += 1
	return n

func _from_words(lead: String, bucket: String) -> String:
	match bucket:
		"your left":
			return "%s, from the left" % lead
		"your right":
			return "%s, from the right" % lead
		"behind":
			return "%s, from behind" % lead
		_:
			return lead

func _mid(name: String) -> String:
	return "their " + name.substr(6) if name.begins_with("Their ") else name

func _plural_cap(game: Node, kind: String) -> String:
	var w := str(game.PLURAL.get(kind, kind)).replace("_", " ")
	return w.left(1).to_upper() + w.substr(1)

