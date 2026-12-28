extends RefCounted
# Says now and then, to someone only watching, what is about to matter: a company cut off, an
# open flank, bows left alone, the reserve going in, prisoners within reach, half an army
# running. Every line is read off the battle as it stands; it changes nothing, throws no dice,
# calls no model, and is silent when a person commands a side.

const GAP := 9.0        # battle seconds between two lines
const HELD := 15.0      # this long after first blows, a company still out of it is a reserve

var _said := {}          # key -> true: each thing is said once
var _last := -99.0
var _met := -1.0        # battle time of the first blows
var _fresh := {}        # company key -> true while it has not yet fought

func tick(game: Node) -> void:
	if game.reins != null or not (game.quick or not (1 in Lobby.leads or 2 in Lobby.leads)):
		return
	var now: float = game.battle_time()
	var found: Array = []      # [priority, key, team, words]
	_reserves(game, now, found)
	if now - _last < GAP:
		return
	for c: Dictionary in game.companies.values():
		var men := _up(c)
		if men.size() < 4:
			continue
		var who := _name(game, c)
		if str(c.why) == "cut off" and c.shaken > game.clock:
			found.append([5, "cut %d:%s" % [c.team, c.name], c.team, "Cut off: %s." % who])
		var shooters := men.filter(func(u: Unit) -> bool: return u.shoots()).size()
		if men.size() >= 6 and shooters * 2 > men.size() and _near(game, 1 - c.team, c.mid, 9.0) >= 4 and _near(game, c.team, c.mid, 12.0, true) < 3:
			found.append([3, "bows %d:%s" % [c.team, c.name], c.team, "No foot to help: the enemy is on %s." % who])
		elif c.engaged >= 3:
			var threat := _on_flank(game, c)
			if not threat.is_empty():
				found.append([4, "flank %d:%s" % [c.team, c.name], c.team, "Open flank: %s, with %s coming round it." % [who, _name(game, threat)]])
	for team in 2:
		if game.accord != null and not game.accord.held.is_empty():
			var free: int = game.accord.reachable(team).size()
			if free >= 2:
				found.append([4, "free %d" % team, team, "%s is in reach of %d of its own men held prisoner." % [game.armies[team].name, free]])
		var running := 0
		for u: Unit in game.men:
			if u.team == team and u.state == "flee" and not u.feigning():
				running += 1
		if running >= 6 and running * 4 >= game.up[team] + running:
			found.append([2, "running %d" % team, team, "%s's line is coming apart: %d men running." % [game.armies[team].name, running]])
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
				found.append([3, "reserve " + key, c.team, "Fresh into the fight: %s." % _name(game, c)])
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

func _name(game: Node, c: Dictionary) -> String:
	return "%s's %s" % [game.armies[c.team].name, str(c.name).replace("_", " ")]
