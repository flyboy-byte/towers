class_name WhatIf extends RefCounted
# "What if?": the battle just fought, again, with one side's deployment open to change. The seed, the field
# and the other army are kept, so what comes out differently comes from what was changed. No war room and no
# model is asked: the seats are kept inside the game, and the other side holds to its opening plan.
# The side to change may be either one ("Take their army"), and every try is kept until the battle is left.

static var on := false          # the battle being set up or fought is a second try
static var watching := false    # that try is the first battle over again, orders and all, to look at
static var back := {}           # this try goes back to one moment of the first battle: {tick, nth, t, words}
static var clip := {}           # this watching is of one moment only (Moments.best)
static var side := 0            # the side whose army may be changed
static var kept := {}           # the first battle as it began
static var before := {}         # how it came out, for both sides
static var tries: Array = []    # every try: {side, changed, how}
static var last := {}           # side -> its army in the latest try: as camp held it, and as it was fielded
static var shown := {}          # side -> the original army as camp shows it, to tell what was changed
static var loaded := ""         # the army as camp first showed it this time
static var tried := {}          # the army camp sent to this try
static var fielded := {}        # the same as it was set down
static var pick := "original"   # which army this try takes: "original", "last" (try) or "edited"
static var leads: Array = []    # who led, to put back afterwards

# Every battle that may be tried again starts from here, first time and after, so both begin alike:
# the same dice, and the two armies set down afresh in the same order.
static func level(game: Node) -> void:
	if not on:
		kept = {
			"seed": game.luck_seed, "field": game.field.duplicate(), "purse": Lobby.purse,
			"led": game.led.duplicate(), "leads": Lobby.leads.duplicate(),
			"armies": [game.armies[0].raw.duplicate(true), game.armies[1].raw.duplicate(true)],
			"agreed": game.accord.agreed.duplicate(), "tents": game.accord.mine.duplicate(),
			"cost": [game.armies[0].cost, game.armies[1].cost], "player": _player(game),
		}
		_forget()
	else:
		game.led.assign(kept.led)
		if not watching:        # the side now played takes orders; the player's old army only holds its plan
			game.led[side] = true
			if kept.player == 1 - side:
				game.led[1 - side] = false
		game.accord.agreed.assign(kept.agreed)
		game.accord.mine.assign(kept.tents)
	var raw := [game.armies[0].raw.duplicate(true), game.armies[1].raw.duplicate(true)]
	if watching:
		raw = [kept.armies[0].duplicate(true), kept.armies[1].duplicate(true)]
	elif on:
		raw[1 - side] = kept.armies[1 - side].duplicate(true)
		if pick == "original":
			raw[side] = kept.armies[side].duplicate(true)
		elif pick == "last":
			raw[side] = last[side].raw.duplicate(true)
		elif kept.armies[side].has("advance_after"):
			raw[side].advance_after = kept.armies[side].advance_after
		else:
			raw[side].erase("advance_after")
		fielded = raw[side].duplicate(true)
	var from := [[game.armies[0].path, game.armies[0].stamp], [game.armies[1].path, game.armies[1].stamp]]
	seed(game.luck_seed)
	for team in 2:
		game._dismiss(team)
		Works.clear(team)
	for team in 2:
		game._deploy(team, raw[team])
		if not on:          # a ready army's file can still send orders while it is fought
			game.armies[team].path = from[team][0]
			game.armies[team].stamp = from[team][1]

# the side a person commanded in this battle, or -1 if he only watched
static func _player(game: Node) -> int:
	if game.reins:
		return game.reins.team
	return Lobby.leads.find(1)

# whose army the player gets: the one he is trying, else his own, else whoever lost
static func whose(game: Node) -> int:
	if on:
		return side
	var mine := _player(game)
	if mine >= 0:
		return mine
	return 1 - game.winner if game.winner >= 0 else 0

# team -1: go on with the same army
static func start(game: Node, team := -1) -> void:
	side = whose(game) if team < 0 else team
	if not on:
		leads = Lobby.leads.duplicate()
	Lobby.leads.assign([0, 0])      # one person, one seat: the other army holds its plan and asks nobody
	Lobby.leads[side] = 1
	on = true
	watching = false
	back = {}
	clip = {}
	pick = "original"
	loaded = ""
	tried = {}

static func watch(game: Node) -> void:
	if not on:
		side = whose(game)
		leads = Lobby.leads.duplicate()
	Lobby.leads.assign(kept.leads)
	on = true
	watching = true
	back = {}
	clip = {}

# The last order that committed his men: sent them at the enemy or across the field, and at least a quarter of those he had left.
# Only against the computer's own general: an AI that led the other side cannot be put back to what it was thinking.
static func commitment() -> Dictionary:
	if kept.is_empty() or kept.player < 0 or kept.led[1 - kept.player] or not kept.has("inputs") or Siege.on or Relief.on or Duel.active or Duel.deploy_only or Fight.realm:
		return {}
	var best := {}
	for nth: int in kept.inputs.size():
		var i: Dictionary = kept.inputs[nth]
		if i.kind != "order" or i.side != War.SIDE[kept.player] or i.data.get("by", "") in ["captain", "general"] or i.data.do not in ["charge", "advance", "move", "feign"] or i.tick < 150 or float(i.get("share", 0.0)) < 0.25:
			continue
		best = {"tick": int(i.tick), "nth": nth, "t": i.tick / 30.0 - 4.0, "words": _order_words(i.data)}
	return best

static func _order_words(o: Dictionary) -> String:
	var who: Array = Command._list(o.get("who", "all"))
	var to := "attack" if o.do == "charge" or o.get("then") else ("advance" if o.do == "advance" else ("fake a retreat" if o.do == "feign" else "move"))
	return "%s: %s" % ["everyone" if "all" in who else ", ".join(who.slice(0, 2)) + (" and more" if who.size() > 2 else ""), to]

static func go_back(game: Node, to: Dictionary) -> void:
	watch(game)
	side = kept.player
	back = to

static func show(game: Node) -> void:
	watch(game)
	clip = kept.clip.duplicate(true)

static func stop() -> void:
	if on:
		Lobby.leads.assign(leads)
	on = false
	watching = false
	back = {}
	clip = {}
	_forget()

static func _forget() -> void:
	before = {}
	tries = []
	last = {}
	shown = {}
	loaded = ""
	tried = {}
	fielded = {}
	pick = "original"

# what camp starts from: the latest try of this army, else the army as it was first deployed
static func opening(team: int) -> Dictionary:
	return last[team].camp if last.has(team) else kept.armies[team]

# camp has put its army up: remember how it looked
static func showing(team: int, army: Dictionary) -> void:
	loaded = JSON.stringify(army)
	if not last.has(team):
		shown[team] = army.duplicate(true)

# camp is done: which army goes to this try
static func chose(army: Dictionary) -> void:
	tried = army.duplicate(true)
	var now := JSON.stringify(army)
	if now == JSON.stringify(shown.get(side, {})):
		pick = "original"
	elif now == loaded and last.has(side):
		pick = "last"
	else:
		pick = "edited"

static func record(game: Node, won: int, dead: Array) -> void:
	if kept.is_empty() or watching:
		return
	var now := {
		"won": won, "standing": [game.standing(0), game.standing(1)], "dead": dead.duplicate(),
		"t": int(game.battle_time()), "ordered": game.input_log.any(func(i: Dictionary) -> bool: return i.kind == "order" and i.get("data", {}).get("by", "") not in ["general", "captain"]),
		"answered": game.generals.any(func(g: Variant) -> bool: return g != null),
	}
	if on and not back.is_empty():
		tries.append({"side": side, "changed": "from %s, other orders" % _at(back.t), "how": now, "back": true})
	elif on:
		last[side] = {"camp": tried, "raw": fielded}
		tries.append({"side": side, "changed": changes(shown.get(side, {}), tried, game.PLURAL), "how": now})
	else:
		before = now
		kept.inputs = game.input_log.duplicate(true)
		kept.checks = game.replay_checks.duplicate(true)
		kept.clip = game.moments.best()
		kept.end = [won, game.ticks, dead.duplicate()]

# the other armies there are to take, as [words, side]
static func takes(game: Node) -> Array:
	if kept.is_empty():
		return []
	if choosing():
		return [0, 1].map(func(t: int) -> Array: return ["Take %s’s army" % _short(game.armies[t].name), t])
	var other := 1 - whose(game)
	if kept.player < 0:
		return [["Take %s’s army" % _short(game.armies[other].name), other]]
	return [["Back to your army" if other == kept.player else "Take their army", other]]

# two computers were watched and neither army has been taken up yet
static func choosing() -> bool:
	return not kept.is_empty() and kept.player < 0 and tries.is_empty() and (not on or watching)

static func _short(name: String) -> String:
	return name if name.length() <= 18 else name.left(17).strip_edges() + "…"

# ---------------------------------------------------------------- what was changed, in plain words
static func changes(was: Dictionary, now: Dictionary, plural: Dictionary) -> String:
	if JSON.stringify(was) == JSON.stringify(now):
		return "nothing changed"
	var said: Array[String] = []
	var moved: Array[String] = []
	var had := _count(was)
	var has := _count(now)
	var kinds := had.keys()
	kinds.append_array(has.keys().filter(func(k: String) -> bool: return not had.has(k)))
	for kind: String in kinds:
		var by: int = has.get(kind, 0) - had.get(kind, 0)
		if by:
			said.append("%d %s %s" % [absi(by), "more" if by > 0 else "fewer", _many(kind, absi(by), plural)])
	var free: Array = now.get("units", []).duplicate()
	for u: Dictionary in was.get("units", []):
		# the same company, or else the nearest of its kind
		var v := {}
		var near := INF
		for o: Dictionary in free:
			if o.type != u.type:
				continue
			var far := -1.0 if o.group == u.group else Vector2(o.x - u.x, o.z - u.z).length()
			if far < near:
				near = far
				v = o
		if v.is_empty():
			continue
		free.erase(v)
		var who := _many(u.type, int(v.count), plural)
		var where := _shift(v.x - u.x, v.z - u.z)
		if where:
			moved.append("%s %s" % [who, where])
		if absf(v.gap - u.gap) > 0.2:
			moved.append("%s %s" % [who, "more spread out" if v.gap > u.gap else "closer together"])
		var form := _form(now, v)
		if form != _form(was, u):
			moved.append("%s %s" % [who, "%s formation" % form if form else "formation dropped"])
		if _orders(now, v) != _orders(was, u):
			moved.append("new orders for %s" % who)
	var old: Array = was.get("works", []).duplicate()
	for w: Dictionary in now.get("works", []):
		var v := {}
		var near := INF
		for o: Dictionary in old:
			var far := Vector2(o.x - w.x, o.z - w.z).length()
			if o.type == w.type and far < near:
				near = far
				v = o
		if v.is_empty():
			moved.append("%s added" % w.type)
			continue
		old.erase(v)
		var where := _shift(w.x - v.x, w.z - v.z)
		if where:
			moved.append("%s %s" % [w.type, where])
		elif w.length != v.length or w.turn != v.turn:
			moved.append("%s reshaped" % w.type)
	for w: Dictionary in old:
		moved.append("%s removed" % w.type)
	for words: String in moved:
		if words not in said:
			said.append(words)
	if said.is_empty():
		return "small rearrangement"
	if said.size() > 3:
		return "%s, and %d more changes" % [", ".join(said.slice(0, 3)), said.size() - 3]
	return ", ".join(said)

static func _count(army: Dictionary) -> Dictionary:
	var out := {}
	for u: Dictionary in army.get("units", []):
		out[u.type] = out.get(u.type, 0) + int(u.count)
	return out

static func _many(kind: String, n: int, plural: Dictionary) -> String:
	return plural.get(kind, kind) if n != 1 else kind.replace("_", " ")

# x runs to the player's right, z back from the middle of the field
static func _shift(x: float, z: float) -> String:
	var out: Array[String] = []
	if absf(z) >= 1.0:
		out.append("%d m further %s" % [roundi(absf(z)), "back" if z > 0.0 else "forward"])
	if absf(x) >= 1.0:
		out.append("%d m to the %s" % [roundi(absf(x)), "right" if x > 0.0 else "left"])
	return " and ".join(out)

static func _rules(army: Dictionary, u: Dictionary) -> Array:
	return army.get("rules", []).filter(func(r: Dictionary) -> bool: return u.group in r.who or u.type in r.who or "all" in r.who)

static func _form(army: Dictionary, u: Dictionary) -> String:
	for r: Dictionary in _rules(army, u):
		if r.get("form"):
			return r.form
	return ""

static func _orders(army: Dictionary, u: Dictionary) -> String:
	return JSON.stringify(_rules(army, u).map(func(r: Dictionary) -> Dictionary:
		var out: Dictionary = r.duplicate()
		out.erase("who")
		out.erase("form")
		return out))

# the first tick at which a battle watched again is seen to differ from the one fought, or -1
static func parted(game: Node) -> int:
	var then: Array = kept.get("checks", [])
	for i in mini(then.size(), game.replay_checks.size()):
		if then[i].hash != game.replay_checks[i].hash:
			return int(then[i].tick)
	return -1

# after watching: whether that really was the battle
static func verdict_on_replay(game: Node, won: int, dead: Array) -> String:
	var at := parted(game)
	if at < 0 and kept.end == [won, game.ticks, dead]:
		return "Watched again: every check along the way matched the battle that was fought."
	var from := " from about %s" % _at(maxf(0.0, at / 30.0 - 4.0)) if at >= 0 else ""
	return "Not an exact replay: it went another way%s. Trust the first chronicle, not this one." % from

# the battle as fought and the latest tries of the army now played, told from its side
static func ledger(game: Node) -> Array:
	if not on or watching or tries.is_empty() or before.is_empty():
		return []
	var mine: Array = tries.filter(func(t: Dictionary) -> bool: return t.side == side)
	var out := [{"changed": "As first fought", "result": _result(before), "now": false}]
	var from := maxi(0, mine.size() - 4)
	for i in range(from, mine.size()):
		out.append({"changed": "Try %d: %s" % [i + 1, mine[i].changed], "result": _result(mine[i].how), "now": i == mine.size() - 1})
	return out

static func heading(game: Node) -> String:
	var earlier := tries.filter(func(t: Dictionary) -> bool: return t.side == side).size() - 4
	return "What if? You have %s’s army%s" % [game.armies[side].name, " (%d earlier %s not shown)" % [earlier, "try" if earlier == 1 else "tries"] if earlier > 0 else ""]

# what else was not the same, said plainly
static func note(game: Node) -> String:
	if tries.is_empty():
		return ""
	if tries[-1].get("back", false):
		return "Up to that moment the battle ran as it was fought, your orders and all. From there the computer's general answered what it saw, so it may have done something else. This was practice: the first battle's result stands."
	var said: Array[String] = []
	var ordered: bool = before.get("ordered", false) or tries.any(func(t: Dictionary) -> bool: return t.how.ordered)
	if tries[-1].changed != "nothing changed":
		said.append("Same field and seed, same enemy army. An unchanged try does not always repeat exactly, so small differences may be chance.")
	elif parted(game) >= 0 and not ordered:
		said.append("Nothing in your army was changed, yet it went differently: the game does not always repeat exactly.")
	else:
		said.append("Nothing in your army was changed.")
	if ordered:
		said.append("Orders given during a battle are not repeated, so they differ too.")
	if tries[-1].how.get("answered", false):
		said.append("The computer’s general answers what it sees, so it may do something else this time.")
	return " ".join(said)

static func _result(how: Dictionary) -> String:
	var ended := "Drawn" if how.won < 0 else ("Victory" if how.won == side else "Defeat")
	return "%s · %d of yours standing · %d enemy dead · %s" % [ended, how.standing[side], how.dead[1 - side], _at(how.t)]

static func _at(t: float) -> String:
	return "never" if t < 0.0 else "%d s" % int(t)
