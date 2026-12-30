class_name Lull
extends RefCounted
# A general may have the horn blown once: every man goes back to where he stood when
# the battle began. If the enemy lets them, both sides get a while to bind wounds, find
# their breath and mend what they built. If he comes after them, it is a fighting retreat.

const LASTS := 50.0        # seconds of peace, if nobody breaks it
const CLEAR := 9.0         # nobody of theirs nearer than this
const MENDED := 0.7        # a whole company at work does more than one friend

var game                   # fight.gd
var home := {}             # man -> where he began
var blown := [false, false]
var by := -1               # whose horn it was; -1 when there is none
var calm := false          # they got away, and it is quiet
var until := 0.0
var back := [false, false]         # called home: rules made for the fight wait until it is over
var _coming := [false, false]      # leaderless men who go forward again afterwards
var _offered_lull := false         # at most one exchange offer per lull

func begin() -> void:
	for u: Unit in game.men:
		home[u] = u.position

func call_back(team: int) -> void:
	if by == 1 - team and not calm:
		_home(team)         # they take the offer
		game.hud.say(team, "", "%s lets them go" % game.armies[team].name, "event")
		game.command.news(1 - team, "they are going back too")
		return
	if blown[team] or by >= 0:
		game.command.news(team, "the horn: %s" % ("your men have answered it once already" if blown[team] else "they are pulling back themselves"))
		return
	blown[team] = true
	by = team
	calm = false
	until = game.clock + 30.0       # to get clear in
	_home(team)
	game.hud.say(team, "", "%s sounds the withdrawal" % game.armies[team].name, "event")
	game.command.news(team, "the horn: your men are going back to where they began")
	game.command.news(1 - team, "their horn: they are pulling back. Chase them, or order withdraw as well: then you both get time to mend, and it does not use up your own horn")
	_coming[team] = not game.led[team]
	if not game.led[1 - team]:
		# with no general to ask: after them if we are far stronger, else glad of the rest
		if game.up[1 - team] < game.up[team] * 1.4:
			_coming[1 - team] = true
			_home(1 - team)
			game.hud.say(1 - team, "", "%s lets them go" % game.armies[1 - team].name, "event")
		else:
			_all(1 - team, "charge")

func _home(team: int) -> void:
	back[team] = true
	game.command.runners = game.command.runners.filter(func(r: Array) -> bool: return r[1] != team)
	for u: Unit in game.men:
		if u.team == team and u.alive() and not u.safe and u.state != "flee":
			u.order = "hold"
			u.told_ground = Vector3.INF
			u.hunt = ""
			u.prey = ""
			u.feign_until = 0.0
			u.form_until = 0.0
			game.tricks.shift[u] = [home[u], game.clock + 30.0]

func _all(team: int, what: String) -> void:
	game.command.send(team, Command.clean({"who": "all", "do": what}))

# twice a second
func tick(passed: float) -> void:
	if by < 0:
		_captains()
		return
	var close := 0
	for u: Unit in game.men:
		if u.team == by and u.alive() and not u.safe and u.state != "flee" and game.grid.any_within(1 - by, u.position, CLEAR):
			close += 1
	var pressed: bool = close > maxf(2.0, game.up[by] * 0.12)
	if not calm:
		if close == 0:
			calm = true
			until = game.clock + LASTS
			game.hud.say(by, "", "A lull. Both sides see to their hurt", "event")
			for team in 2:
				game.command.news(team, "a lull of up to %d seconds: men who are left alone bind wounds, rest and mend field works" % int(LASTS))
			if not _offered_lull:
				_offered_lull = true
				game.accord.offer_exchange()
		elif game.clock > until:
			_end("They could not get away")
		return
	if pressed or game.clock > until:
		_end("The lull is broken" if pressed else "The lull is over")
		return
	game.combat.quiet = minf(game.combat.quiet, 5.0)       # nobody is going home over this
	for u: Unit in game.men:
		if u.alive() and u.state in ["hold", "wait", "form", "march"] and not game.grid.any_within(1 - u.team, u.position, CLEAR):
			if u.hp < u.k.hp * MENDED:
				u.hp = minf(u.k.hp * MENDED, u.hp + u.k.hp * 0.012 * passed)
			u.stamina = minf(1.0, u.stamina + 0.03 * passed)
			u.morale = maxf(u.morale, minf(0.75, u.morale + 0.02 * passed))
	for p in Works.pieces:
		if p.tough > 0.0 and p.hp < p.tough and _hands(p) >= 3:
			p.hp = minf(p.tough, maxf(p.hp, 0.0) + p.tough * 0.04 * passed)
			if p.broken and p.hp >= p.tough * 0.6:
				Works.mend(p)

func _hands(p: Dictionary) -> int:
	var n := 0
	for i in game.grid.near(Vector3(p.x, 0, p.z), p.half + 5.0, p.team):
		n += 1 if game.men[i].alive() and game.men[i].foes == 0 else 0
	return n

func _end(why: String) -> void:
	game.accord.close_exchange(why)
	game.hud.say(by, "", why, "event")
	for team in 2:
		game.command.news(team, why.to_lower())
		if _coming[team]:
			_all(team, "advance")
	_coming = [false, false]
	back = [false, false]
	by = -1
	calm = false
	_offered_lull = false

# in a big battle, men with no general over them pull back when it goes badly
func _captains() -> void:
	if game.battle_time() < 25.0:
		return
	for team in 2:
		if not game.led[team] and game.generals[team] == null and not blown[team] and game.began[team] >= 60 and game.up[team] < game.began[team] * 0.75 and game.up[team] > game.began[team] * 0.25 and game.up[1 - team] > game.up[team] * 1.1:
			call_back(team)
			return
