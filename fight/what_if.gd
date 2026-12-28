class_name WhatIf extends RefCounted
# "What if?": the battle just fought, again, with one side's deployment open to change. The seed, the field
# and the other army are kept, so what comes out differently comes from what was changed. No war room and no
# model is asked: the seats are kept inside the game, and the other side holds to its opening plan.

static var on := false          # the battle being set up or fought is a second try
static var watching := false    # that try is the first battle over again, orders and all, to look at
static var side := 0            # the side whose army may be changed
static var kept := {}           # the first battle as it began
static var before := {}         # how it came out
static var after := {}          # how this try came out
static var loaded := ""         # the army as camp first showed it, to tell whether anything was changed
static var edited := false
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
			"cost": [game.armies[0].cost, game.armies[1].cost],
		}
		before = {}
	else:
		game.led.assign(kept.led)
		game.accord.agreed.assign(kept.agreed)
		game.accord.mine.assign(kept.tents)
	after = {}
	var raw := [game.armies[0].raw.duplicate(true), game.armies[1].raw.duplicate(true)]
	if watching:
		raw = [kept.armies[0].duplicate(true), kept.armies[1].duplicate(true)]
	elif on:
		raw[1 - side] = kept.armies[1 - side].duplicate(true)
		if not edited:
			raw[side] = kept.armies[side].duplicate(true)
		elif kept.armies[side].has("advance_after"):
			raw[side].advance_after = kept.armies[side].advance_after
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

# whose army the player gets: his own, else whoever lost
static func whose(game: Node) -> int:
	if on:
		return side
	if game.reins:
		return game.reins.team
	for team in 2:
		if Lobby.leads[team] == 1:
			return team
	return 1 - game.winner if game.winner >= 0 else 0

static func start(game: Node) -> void:
	side = whose(game)
	if not on:
		leads = Lobby.leads.duplicate()
	Lobby.leads.assign(kept.leads)
	Lobby.leads[side] = 1
	on = true
	watching = false
	edited = false
	loaded = ""

static func watch() -> void:
	if not on:
		leads = Lobby.leads.duplicate()
	Lobby.leads.assign(kept.leads)
	on = true
	watching = true

static func stop() -> void:
	if on:
		Lobby.leads.assign(leads)
	on = false
	watching = false

static func record(game: Node, won: int, dead: Array) -> void:
	if kept.is_empty() or watching:
		return
	var mine := whose(game)
	var now := {
		"side": mine, "won": won, "standing": game.standing(mine), "killed": dead[1 - mine],
		"ride": game.combat.first_ride[mine], "t": int(game.battle_time()),
		"ordered": not game.input_log.is_empty(),
	}
	if on:
		after = now
	else:
		before = now
		kept.inputs = game.input_log.duplicate(true)
		kept.checks = game.replay_checks.duplicate(true)
		kept.end = [won, game.ticks, dead.duplicate()]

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

# the two tries side by side, as rows of [what, first time, this time]
static func rows() -> Array:
	if watching or after.is_empty() or before.is_empty():
		return []
	var out := [["Result", _ended(before), _ended(after)],
		["Men standing", str(before.standing), str(after.standing)],
		["Enemy dead", str(before.killed), str(after.killed)]]
	if before.ride >= 0.0 or after.ride >= 0.0:
		out.append(["Riders first struck", _at(before.ride), _at(after.ride)])
	out.append(["Battle over at", _at(before.t), _at(after.t)])
	return out

# what else was not the same, said plainly
static func note(game: Node) -> String:
	var said: Array[String] = []
	var ordered: bool = before.get("ordered", false) or after.get("ordered", false)
	if edited:
		said.append("Same field and seed, same enemy army. An unchanged try does not always repeat exactly, so small differences may be chance.")
	elif parted(game) >= 0 and not ordered:
		said.append("Nothing in your army was changed, yet it went differently: the game does not always repeat exactly.")
	else:
		said.append("Nothing in your army was changed.")
	if ordered:
		said.append("Orders given during a battle are not repeated, so they differ too.")
	return " ".join(said)

static func _ended(how: Dictionary) -> String:
	return "Drawn" if how.won < 0 else ("Victory" if how.won == how.side else "Defeat")

static func _at(t: float) -> String:
	return "never" if t < 0.0 else "%d s" % int(t)
