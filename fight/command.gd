class_name Command
extends Node
# Generals and their men: rules agreed before the battle, orders sent by runner
# during it, and what each general can see. team 0 is red, 1 is blue.

const DO := ["advance", "hold", "charge", "fall_back", "move"]

var game                    # fight.gd
var rules := [[], []]
var runners: Array = []     # [arrives, team, who, do, target, spot]
var heard := [[], []]       # recent news each side's general has had
var wing := {}              # man -> "left", "centre" or "right", as his own general sees it

static func ahead(team: int, z: float) -> float:
	return z if team == 0 else -z

static func across(team: int, x: float) -> float:
	return -x if team == 0 else x

static func wing_of(side: float) -> String:
	return "left" if side < -6.0 else ("right" if side > 6.0 else "centre")

func clear(team: int) -> void:
	rules[team] = []
	heard[team] = []
	runners = runners.filter(func(r: Array) -> bool: return r[1] != team)

func learn(team: int, raw: Variant) -> void:
	rules[team] = []
	if typeof(raw) != TYPE_ARRAY:
		return
	for r in raw.slice(0, 24):
		if typeof(r) == TYPE_DICTIONARY and r.get("do") in DO:
			var when = r.get("when", {})
			rules[team].append({"who": _list(r.get("who", "all")), "do": r.do, "target": str(r.get("target", "")), "say": str(r.get("say", "")).left(160), "spot": spot_of(r), "when": when if typeof(when) == TYPE_DICTIONARY else {}, "done": false})

static func _list(who: Variant) -> Array:
	return who if typeof(who) == TYPE_ARRAY else [str(who)]

func listens(u: Unit, who: Array) -> bool:
	return "all" in who or u.group in who or u.kind in who or wing.get(u, "") in who

# where a "move" goes: x is to the general's right, y is past the middle of the field
static func spot_of(r: Dictionary) -> Vector2:
	return Vector2(clampf(float(r.get("side", 0.0)), -32.0, 32.0), clampf(float(r.get("ahead", -8.0)), -28.0, 28.0))

func send(team: int, who: Array, what: String, target: String, words: String, spot := Vector2.ZERO) -> void:
	if what not in DO:
		return
	runners.append([game.clock + randf_range(0.7, 2.0), team, who, what, target, spot])
	if words.strip_edges() != "":
		game.hud.say(team, game.armies[team].name, words.left(160), "order")

func news(team: int, words: String) -> void:
	heard[team].append("%ds: %s" % [int(game.battle_time()), words])
	heard[team] = heard[team].slice(-10)

func tick() -> void:
	for i in range(runners.size() - 1, -1, -1):
		var r: Array = runners[i]
		if game.clock < r[0]:
			continue
		runners.remove_at(i)
		var told: Array[Unit] = []
		var middle := Vector3.ZERO
		for u: Unit in game.men:
			if u.team == r[1] and u.alive() and listens(u, r[2]):
				u.order = r[3]
				u.hunt = r[4]
				told.append(u)
				middle += u.position
		if r[3] == "move" and told:
			# the whole body shifts, each man keeping his place in it
			middle /= told.size()
			var by := Vector3(across(r[1], r[5].x) - middle.x, 0, ahead(r[1], r[5].y) - middle.z)
			for u in told:
				u.goal = u.position + by
				u.goal.x = clampf(u.goal.x, -34.0, 34.0)
				u.goal.z = clampf(u.goal.z, -28.0, 28.0)
	for team in 2:
		for rule in rules[team]:
			if not rule.done and _now(team, rule):
				rule.done = true
				send(team, rule.who, rule.do, rule.target, rule.say, rule.spot)
				if game.battle_time() > 1.0:
					news(team, "your rule acts: %s %s" % [", ".join(rule.who), rule.do])

func _now(team: int, rule: Dictionary) -> bool:
	var when: Dictionary = rule.when
	if when.has("time") and game.battle_time() < float(when.time):
		return false
	if when.has("losses"):
		var up: int = game.standing(team)
		if 1.0 - float(up) / maxf(game.armies[team].men, 1) < float(when.losses):
			return false
	if when.has("enemy_wavering"):
		var shaken := 0
		var all := 0
		for u: Unit in game.men:
			if u.team != team:
				all += 1
				if u.state in ["waver", "flee", "gone"]:
					shaken += 1
		if shaken < maxf(3.0, all * 0.12):
			return false
	if when.has("enemy_within"):
		var near := 1e9
		for u: Unit in game.men:
			if u.team == team and u.alive() and u.target and u.target.alive() and listens(u, rule.who):
				near = minf(near, u.position.distance_to(u.target.position))
		if near > float(when.enemy_within):
			return false
	return true

# ---------------------------------------------------------------- what a general is told
func report(team: int) -> Dictionary:
	var own := []
	for c in game.companies.values():
		if c.team == team:
			own.append(_company(team, c))
	var seen := {}
	for u: Unit in game.men:
		if u.team != team and u.alive():
			var side := across(team, u.position.x)
			var key := "%s %s" % [u.kind, wing_of(side)]
			var s: Dictionary = seen.get_or_add(key, {"kind": u.kind, "wing": wing_of(side), "men": 0, "running": 0, "ahead": 0.0, "side": 0.0})
			s.men += 1
			s.running += 1 if u.state in ["flee", "waver"] else 0
			s.ahead += ahead(team, u.position.z)
			s.side += side
	var enemy := []
	for s in seen.values():
		enemy.append({"kind": s.kind, "wing": s.wing, "men": s.men, "ahead": roundi(s.ahead / s.men), "side": roundi(s.side / s.men),
			"mood": "running" if s.running > s.men * 0.6 else ("wavering" if s.running > s.men * 0.25 else "fighting on")})
	var coming := []
	for r in runners:
		if r[1] == team:
			coming.append("%s: %s" % [", ".join(r[2]), r[3]])
	return {"time": int(game.battle_time()), "on_the_way": coming, "own": own, "enemy": enemy, "news": heard[team]}

func _company(team: int, c: Dictionary) -> Dictionary:
	var up := 0
	var nerve := 0.0
	var wind := 0.0
	var at := Vector3.ZERO
	var busy := 0
	var running := 0
	var kinds := {}
	var wings := {}
	var order := ""
	for u: Unit in c.men:
		kinds[u.kind] = kinds.get(u.kind, 0) + (1 if u.alive() else 0)
		wings[wing.get(u, "centre")] = wings.get(wing.get(u, "centre"), 0) + 1
		if not u.alive():
			continue
		if u.state == "flee":
			running += 1
			continue
		up += 1
		order = u.order
		nerve += u.morale
		wind += u.stamina
		at += u.position
		busy += 1 if u.state in ["duel", "strike", "laststand", "shoot"] else 0
	var most := "centre"
	for w: String in wings:
		if wings[w] > wings.get(most, 0):
			most = w
	var n := maxf(up, 1.0)
	nerve /= n
	wind /= n
	var mood := "destroyed" if up + running == 0 else ("running" if running > up else ("wavering" if nerve < 0.42 else ("uneasy" if nerve < 0.55 else "steady")))
	return {"name": c.name, "wing": most, "kinds": kinds, "men": up, "of": c.men.size(), "running": running, "mood": mood,
		"breath": "spent" if wind < 0.35 else ("tired" if wind < 0.65 else "fresh"), "order": order if order else "own judgement",
		"fighting": busy > up * 0.3, "ahead": roundi(ahead(team, at.z / n)), "side": roundi(across(team, at.x / n))}
