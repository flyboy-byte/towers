class_name Accord
extends Node3D
# The rules of war on the field. Each side may pitch a medic tent. What both sides
# have sworn (the war room keeps who said what, arena/accord.py) is carried out here:
# tents left alone, men who give up spared and tended, prisoners exchanged, and what
# it costs to break your word. Nothing here is luck, and all of it moves by ticks.

const TERMS := ["tent", "quarter", "exchange"]
const NAMES := {"tent": "medic tents", "quarter": "quarter", "exchange": "exchange of prisoners"}
const R := 4.5             # how close to his tent a man is under its protection
const WALK := 1.5          # a prisoner's pace, m/s
const KNEEL_TIME := 2.8    # seconds a yielding man kneels with weapon dropped before marching off
const RESCUE := 6.0        # how close a friend must come to free a prisoner
const GUARDED := 5.0       # no captor's man this near him
const EXCHANGE_EFFECT := "Accept to send prisoners home now. Refuse to keep them held until battle ends."

var game                   # fight.gd
var unasked := ""          # what two computers swear when there is no war room
var offers := [[], []]     # on the table, by side
var agreed: Array = []
var broken := {}           # term -> the side that broke it
var mine := [null, null]   # where a player here put his tent
var planned_at := [null, null]     # where a plan put it: {x, z} as the general sees it
var tents := [null, null]
var walking := {}          # man -> {from, until}: on his way to the tent, or lying in it
var inside := {}           # man -> true once he has got there
var been := {}             # once a battle each
var held := {}             # prisoner -> {by, at, kneel}
var going := {}            # exchanged man -> where he walks home to
var gave_up := {}          # man -> true: every man who ever surrendered under quarter (once each)
var exchanged := {}        # man -> true: every man who was ever exchanged home (once each)
var slain_held := {}       # man -> true: prisoners slain after quarter was broken or dead while held
var rescued := {}          # man -> true: freed by his own side while the fight was live
var taken := [0, 0]        # distinct prisoners each side has taken
var freed := [0, 0]        # distinct men of each side who came home by exchange
var tended := [0, 0]
var _heard := 0
var _exchange_id := 0
var _exchange_offer := {}  # current lull exchange offer: {id, status, red_gets, blue_gets, names, summary, effect, votes}
var _exchange_sending := false
var _in_reach := [false, false]    # the general has been told some of his can be freed
var pens := [null, null]    # where each side keeps the men it has taken
var _signs := {}

func _ready() -> void:
	if not game.quick:
		var panel := AccordPanel.new()
		panel.game = game
		add_child(panel)

# is it sworn, and has nobody thrown it away?
func holds(term: String) -> bool:
	return term in agreed and not broken.has(term)

# ---------------------------------------------------------------- the tents
static func back(team: int) -> float:
	return -1.0 if team == 0 else 1.0

func planned(team: int, tent: Variant) -> void:
	planned_at[team] = tent if typeof(tent) == TYPE_DICTIONARY else null
	pitch(team)

func _spot(team: int) -> Vector3:
	var side := back(team)
	var deep := Land.gap() + 24.0
	var x := 9.0 * side
	if mine[team] != null:
		return mine[team]
	if planned_at[team] != null:
		x = float(planned_at[team].get("x", 0.0)) * side
		deep = Land.gap() + float(planned_at[team].get("z", 24.0))
	var at := Vector3(clampf(x, -World.half + 3.0, World.half - 3.0), 0, side * minf(World.edge - 3.0, deep))
	return Land.open_near(at)

# a side has a tent once somebody has put one up for it, or its general has spoken of one
func pitch(team: int) -> void:
	var wanted: bool = mine[team] != null or planned_at[team] != null or "tent" in offers[team] or "tent" in agreed
	if not wanted:
		if tents[team]:
			tents[team].queue_free()
			tents[team] = null
			# Refusing terms can remove a tent while wounded men are still on the way.
			for u: Unit in walking.keys():
				if u.team == team:
					_drop(u)
					_safe(u, false)
		return
	var at := _spot(team)
	at.y = World.ground(at.x, at.z)
	if tents[team] and tents[team].position == at:
		return
	if tents[team]:
		tents[team].queue_free()
	tents[team] = Pavilion.pitch(team, at, R)
	add_child(tents[team])

# a place of his own round a tent
func _bed(team: int, u: Unit, wide := 1.2) -> Vector3:
	var at: Vector3 = tents[team].position + Vector3(wide + (u.number % 3), 0, 0).rotated(Vector3.UP, u.number * 2.4)
	at.y = 0.0
	return Land.open_near(at)

# ---------------------------------------------------------------- minds
# a badly hurt man makes for the tent, if his side has one
func send(u: Unit) -> bool:
	if not tents[u.team] or been.has(u) or u.mounted or u.kind in ["berserker", "ballista", "surgeon", "carpenter"]:
		return false
	been[u] = true
	game.care.been[u] = true
	walking[u] = {"from": u.position, "until": game.clock + 60.0}
	u.form = ""
	return true

# Each man is judged himself: nobody far off is swept up for sharing a company name,
# never during a feigned retreat or calm lull, never mounted or sworn. He gives up only
# when genuinely in trouble right where he stands.
func _in_trouble(u: Unit) -> bool:
	if u.mounted or u.feigning() or u.kind in game.SWORN or game.lull.calm:
		return false
	if u.state not in ["flee", "waver"] or u.foes <= 0:
		return false
	var hurt: bool = u.hp < u.k.hp * 0.25
	var cornered := u.allies == 0 and u.foes >= 2
	var overwhelmed := u.foes >= u.allies + 3 and u.foes >= 3
	var routed: bool = u.state == "flee" and u.allies <= 1 and (hurt or u.foes >= 2)
	var army_broken: bool = game.up[u.team] < maxf(4.0, game.began[u.team] * 0.2) and u.foes >= 2 and u.allies <= 1
	return (routed or army_broken) or (u.state == "waver" and hurt and (cornered or overwhelmed))

func _reason(u: Unit) -> String:
	if game.of.has(u) and game.of[u].shaken > game.clock and str(game.of[u].why) != "":
		return str(game.of[u].why)
	if u.state == "flee":
		return "routed and cornered" if u.foes >= 2 else "hurt and caught fleeing"
	return "hurt and cut off"

# True if this has settled what he does
func decide(u: Unit) -> bool:
	if u.state in ["strike", "down", "ride", "laststand"] or game.tricks.held(u):
		return false
	var e := u.target
	var d := u.position.distance_to(e.position) if e and e.alive() else 1e9
	# sworn quarter is honoured automatically: a man truly beaten drops arms and kneels
	if holds("quarter") and _in_trouble(u):
		_take(u)
		return true
	if not walking.has(u):
		if not (u.state == "flee" and u.hp < u.k.hp * 0.5 and d > 2.2 and not u.feigning() and send(u)):
			return false
	if d < 2.2:         # no tent to save him here: he has to fight
		_drop(u)
		return false
	var way: Vector3 = _bed(u.team, u) - u.position
	way.y = 0.0
	if way.length() < 1.0:
		inside[u] = true
		u.slide = Vector3.ZERO
		u.state = "hold"
		_shelter(u)
	else:
		u.slide = way
		u.state = "form"
	return true

func _drop(u: Unit) -> void:
	walking.erase(u)
	inside.erase(u)
	u.slide = Vector3.ZERO

func _shelter(u: Unit) -> void:
	var on: bool = holds("tent") and inside.has(u) and tents[u.team] != null and Vector2(u.position.x - tents[u.team].position.x, u.position.z - tents[u.team].position.z).length() < R
	if on != u.safe:
		_safe(u, on)

# nobody aims at him, and he strikes nobody
func _safe(u: Unit, on: bool) -> void:
	u.safe = on
	if not on:
		return
	u.target = null
	u.strike = -1.0
	u.move = ""
	u.guard = ""
	u.form = ""
	u.slide = Vector3.ZERO
	for o: Unit in game.men:
		if o.target == u:
			o.target = null

# Visually toss a loose copy of his weapon onto the ground while hiding the held one,
# so exchange can later hand his weapon back cleanly via show_arms(true).
func _drop_arms(u: Unit) -> void:
	u.show_arms(false)
	if game.quick or u.flesh == null or u.weapon == null or game.fx == null:
		return
	var node := Node3D.new()
	add_child(node)
	node.global_transform = u.weapon.global_transform
	for p: String in u.wears:
		if p.begins_with("w_"):
			var thing := MeshInstance3D.new()
			thing.mesh = Men.loose(p)
			node.add_child(thing)
			thing.set_instance_shader_parameter("state", Vector4(u.flesh.state.x, 0, u.flesh.state.z, 0))
	if node.get_child_count() == 0:
		node.queue_free()
		return
	var away := Vector3(u.basis.z.x, 0.0, u.basis.z.z)
	away = away.normalized() if away.length_squared() > 0.01 else Vector3.FORWARD
	game.fx.toss(node, away * 1.1 + Vector3(0.0, 1.4, 0.0), 0.04, Vector3.ZERO)

func _take(u: Unit) -> void:
	var by := 1 - u.team
	var why := _reason(u)
	_drop(u)
	game.care.rest.erase(u)
	game.care.helps.erase(u)
	game.tricks.shift.erase(u)
	# a pen of their own behind the captor's line, well apart from any tent
	if pens[by] == null:
		pens[by] = Land.open_near(Vector3(-back(by) * (World.half - 6.0), 0, back(by) * minf(World.edge - 4.0, Land.gap() + 24.0)))
	var n := 0
	for o: Unit in held:
		n += 1 if held[o].by == by else 0
	var at: Vector3 = Land.open_near(pens[by] + Vector3((n % 8) * 1.1 - 4.0, 0, back(by) * (n / 8) * 1.1))
	held[u] = {"by": by, "at": at, "kneel": game.clock + KNEEL_TIME}
	_safe(u, true)
	u.vel = Vector3.ZERO
	u.state = "yield"
	_drop_arms(u)
	var first_time := not gave_up.has(u)
	if first_time:
		gave_up[u] = true
		taken[by] += 1
	print("ACCORD t=%d %s takes a prisoner (%s, %s)" % [game.battle_time(), game.armies[by].name, u.group, why])
	if first_time and (taken[by] == 1 or taken[by] % 5 == 0):
		var words: String = "%s's %s gives up (%s) and is spared (%d so far)" % [game.armies[u.team].name, u.group, why, taken[by]]
		game.hud.say(by, "", words, "event")
		for team in 2:
			game.command.news(team, words)

# prisoners of `team` a friend has got to, with no guard on them
func reachable(team: int, who: Array = ["all"]) -> Array:
	var out := []
	for u: Unit in held:
		if u.team != team or not u.alive():
			continue
		var friend := false
		var guarded := false
		for o: Unit in game.men:
			if o == u or not o.alive() or o.safe or o.state in ["flee", "waver", "down"]:
				continue
			var d := o.position.distance_squared_to(u.position)
			if o.team != team:
				guarded = guarded or d < GUARDED * GUARDED
			elif d < RESCUE * RESCUE and (game.command.listens(o, who) or game.command.listens(u, who)):
				friend = true
		if friend and not guarded:
			out.append(u)
	return out

# a late rescue: he takes up his arms again, as hurt and as tired as he was
func rescue(team: int, who: Array) -> int:
	var found := reachable(team, who)
	for u: Unit in found:
		held.erase(u)
		rescued[u] = true
		u.safe = false
		u.show_arms(true)
		u.state = "hold"
		u.order = "hold"
		u.morale = maxf(u.morale, 0.6)
		u.slide = Vector3.ZERO
		u.lane = u.position.x
		u.target = null
	if not found.is_empty():
		var words := "%d of %s's men are freed and take up arms again" % [found.size(), game.armies[team].name]
		if game.hud.chronicle:
			game.hud.chronicle.record_rescue(team, found, int(game.battle_time()))
		game.hud.say(team, "", words, "event")
		print("ACCORD ", words)
		for t in 2:
			game.command.news(t, words)
	return found.size()

# a man out of the fight kneels visibly where he yielded, then walks where he is taken
func act(u: Unit, delta: float) -> void:
	if held.has(u) and game.clock < float(held[u].get("kneel", 0.0)):
		u.vel = Vector3.ZERO
		u.state = "yield"
		return
	var goal = held[u].at if held.has(u) else going.get(u)
	var way := Vector3.ZERO
	if goal != null:
		way = goal - u.position
		way.y = 0.0
	if way.length() > 0.8:
		var dir := way.normalized()
		if Land.rough:
			var by := Land.way(u.position, goal, false)
			if by != Vector3.ZERO:
				dir = by.normalized()
		u.state = "form"
		u.vel = dir * WALK
		u.position += u.vel * delta
		u.face(u.position + dir, delta, 5.0)
		return
	u.vel = Vector3.ZERO
	u.state = "yield" if held.has(u) else "hold"
	if going.has(u):
		going.erase(u)
		u.safe = false
		u.order = "hold"
		u.lane = u.position.x
		u.morale = maxf(u.morale, 0.6)

func _sign(key: String, at: Variant, words: String) -> void:
	if game.quick:
		return
	if not _signs.has(key):
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.00045
		l.font_size = 14
		l.outline_size = 4
		add_child(l)
		_signs[key] = l
	_signs[key].visible = at != null and words != "" and _sign_shown(at)
	if _signs[key].visible:
		_signs[key].position = Vector3(at.x, World.ground(at.x, at.z) + 3.8, at.z)
		_signs[key].text = words
		_signs[key].modulate = Color(1.0, 0.55, 0.45) if key.ends_with("0") else Color(0.6, 0.75, 1.0)

func _process(_delta: float) -> void:
	if game != null and not game.quick:
		_signs_up()

func _sign_shown(at: Vector3) -> bool:
	if game.cam == null:
		return false
	var cam: Camera3D = game.cam
	if Vector2(cam.focus.x - at.x, cam.focus.z - at.z).length() <= 16.0:
		return true
	if Vector2(cam.global_position.x - at.x, cam.global_position.z - at.z).length() <= 22.0:
		return true
	if cam.is_position_behind(Vector3(at.x, World.ground(at.x, at.z) + 1.5, at.z)):
		return false
	var mouse: Vector2 = game.get_viewport().get_mouse_position()
	var sp: Vector2 = cam.unproject_position(Vector3(at.x, World.ground(at.x, at.z) + 1.5, at.z))
	return sp.distance_to(mouse) <= 42.0

func _signs_up() -> void:
	for team in 2:
		var lying := 0
		for u: Unit in inside:
			lying += 1 if u.team == team else 0
		_sign("tent%d" % team, tents[team].position if tents[team] else null, "Medic tent: %d healing" % lying)
		var kept_here := 0
		for u: Unit in held:
			kept_here += 1 if held[u].by == team else 0
		_sign("pen%d" % team, pens[team], "%d prisoners" % kept_here if kept_here else "")

# twice a second
func tick(passed: float) -> void:
	_signs_up()
	for book: Dictionary in [walking, inside, held, going]:
		for u: Unit in book.keys():
			if not u.alive():
				if book == held:
					slain_held[u] = true
				book.erase(u)
	_show_exchange()
	for team in 2:
		var some := not held.is_empty() and not reachable(team).is_empty()
		if some and not _in_reach[team]:
			game.command.news(team, "your men are beside friends held prisoner: rally there frees them")
		_in_reach[team] = some
	var surgeon := [false, false]
	for u: Unit in game.men:
		if u.kind == "surgeon" and u.alive() and not u.safe and u.state != "flee" and tents[u.team] and u.position.distance_to(tents[u.team].position) < 12.0:
			surgeon[u.team] = true
	for u: Unit in walking.keys():
		if not inside.has(u):
			if game.clock > walking[u].until:
				_drop(u)
			continue
		_shelter(u)
		var top: float = u.k.hp * (0.85 if surgeon[u.team] else 0.65)
		u.hp = maxf(u.hp, minf(top, u.hp + u.k.hp * (0.045 if surgeon[u.team] else 0.018) * passed))
		u.stamina = minf(1.0, u.stamina + 0.04 * passed)
		if u.hp >= top - 0.01:
			var from: Vector3 = walking[u].from
			_drop(u)
			u.safe = false
			u.state = "hold"
			u.morale = maxf(u.morale, 0.6)
			tended[u.team] += 1
			game.care.returned[u] = true
			if u.order in ["hold", "guard"]:
				game.tricks.shift[u] = [from, game.clock + 20.0]
	for u: Unit in held:
		u.hp = maxf(u.hp, minf(u.k.hp * 0.65, u.hp + u.k.hp * 0.015 * passed))

# champions first, then officers/knights, up to 3 notable names for a side's captives
func _notable_names(list: Array) -> Array:
	var out: Array[String] = []
	var champ_by_unit := {}
	if game.intent and typeof(game.intent._champs) == TYPE_DICTIONARY:
		for seat in game.intent._champs:
			var c: Dictionary = game.intent._champs[seat]
			if typeof(c.get("unit")) == TYPE_OBJECT and c.unit != null:
				champ_by_unit[c.unit] = str(c.get("name", ""))
	for u: Unit in list:
		if champ_by_unit.has(u) and champ_by_unit[u] != "":
			out.append("%s (%s)" % [champ_by_unit[u], u.kind.replace("_", " ")])
			if out.size() >= 3:
				return out
	for u: Unit in list:
		if u.kind in ["standard", "sergeant", "drummer", "surgeon", "carpenter", "knight"]:
			var role := "standard bearer" if u.kind == "standard" else u.kind
			var label := "%s %s" % [u.group, role] if u.group != "" and u.group != u.kind else role
			if label not in out:
				out.append(label)
			if out.size() >= 3:
				return out
	return out

func _side_phrase(team: int, count: int, names: Array) -> String:
	var base := "%d to %s" % [count, game.armies[team].name]
	if names.is_empty():
		return base
	return "%s (%s)" % [base, ", ".join(names)]

# the sides a player at this computer leads (same rule as AccordPanel)
func _player_sides() -> Array:
	if not game.war or game.realm:
		return []
	return range(2).filter(func(t: int) -> bool: return Lobby.leads[t] == 1 and game.war.pages[t] != "")

func _show_exchange() -> void:
	if game.quick:
		return
	if _exchange_offer.is_empty() or str(_exchange_offer.get("status", "")) != "open" or game.over:
		game.hud.exchange_clear()
		return
	var sides := _player_sides()
	if sides.is_empty():
		game.hud.exchange_clear()
		return
	var team: int = sides[0]
	var side_name: String = War.SIDE[team]
	var my_vote = _exchange_offer.votes.get(side_name)
	var text := "%s\n%s" % [_exchange_offer.summary, _exchange_offer.effect]
	if my_vote != null or _exchange_sending:
		var note := "Waiting for %s to answer..." % game.armies[1 - team].name if my_vote == "accept" else "Sending your answer..."
		game.hud.exchange_offer(text, false, note, Callable(), Callable())
	else:
		game.hud.exchange_offer(
			text,
			true,
			"",
			func() -> void: _answer_exchange(team, true),
			func() -> void: _answer_exchange(team, false)
		)

func _answer_exchange(team: int, yes: bool) -> void:
	if _exchange_sending or _exchange_offer.is_empty() or str(_exchange_offer.get("status", "")) != "open":
		return
	_exchange_sending = true
	var kind := "accept_exchange" if yes else "refuse_exchange"
	var msg := "We accept the exchange." if yes else "We refuse the exchange."
	_show_exchange()
	game.war.seat(team, "parley", {"kind": kind, "message": msg}, func(ok: bool, said: Dictionary) -> void:
		_exchange_sending = false
		if ok:
			_exchange_offer.votes[War.SIDE[team]] = "accept" if yes else "refuse"
		else:
			var note := str(said.get("error", "The war room did not answer."))
			game.hud.say(team, "", note, "event")
		_show_exchange())

func exchange_wire() -> Variant:
	if _exchange_offer.is_empty():
		return null
	return _exchange_offer.duplicate(true)

func open_exchange() -> Dictionary:
	if _exchange_offer.is_empty() or str(_exchange_offer.get("status", "")) != "open":
		return {}
	return _exchange_offer

# ONE exchange offer made when a lull turns calm: numbers, notable names, and effect
func offer_exchange() -> void:
	if not holds("exchange") or held.is_empty():
		return
	if not _exchange_offer.is_empty() and str(_exchange_offer.get("status", "")) == "open":
		return
	var lists := [[], []]
	for u: Unit in held.keys():
		if u.alive():
			lists[u.team].append(u)
	if lists[0].is_empty() and lists[1].is_empty():
		return
	_exchange_id += 1
	var red_names := _notable_names(lists[0])
	var blue_names := _notable_names(lists[1])
	var summary := "Exchange offer: %s for %s." % [_side_phrase(0, lists[0].size(), red_names), _side_phrase(1, lists[1].size(), blue_names)]
	_exchange_offer = {
		"id": _exchange_id,
		"status": "open",
		"red_gets": lists[0].size(),
		"blue_gets": lists[1].size(),
		"names": {"red": red_names, "blue": blue_names},
		"summary": summary,
		"effect": EXCHANGE_EFFECT,
		"votes": {"red": null, "blue": null},
	}
	_exchange_sending = false
	game.hud.say(0, "", "%s %s" % [summary, EXCHANGE_EFFECT], "event")
	print("ACCORD ", summary)
	for team in 2:
		game.command.news(team, "%s %s Answer with parley('accept_exchange', ...) or parley('refuse_exchange', ...)." % [summary, EXCHANGE_EFFECT])
	if not game.war and not game.led[0] and not game.led[1]:
		_exchange_offer.votes = {"red": "accept", "blue": "accept"}
		_exchange_offer.status = "accepted"
		_do_exchange()
	else:
		_show_exchange()

func close_exchange(why: String) -> void:
	if _exchange_offer.is_empty() or str(_exchange_offer.get("status", "")) != "open":
		return
	_exchange_offer.status = "lapsed"
	_exchange_sending = false
	var words := "Exchange offer lapsed (%s)." % why.to_lower()
	game.hud.say(0, "", words, "event")
	print("ACCORD ", words)
	for team in 2:
		game.command.news(team, words)
	_show_exchange()

# execute an agreed exchange: everyone currently held goes home
func _do_exchange() -> void:
	if held.is_empty():
		return
	var home := [0, 0]
	var walk := []
	for u: Unit in held.keys():
		if not u.alive():
			slain_held[u] = true
			held.erase(u)
			continue
		going[u] = game.lull.home.get(u, u.position)
		u.show_arms(true)
		home[u.team] += 1
		walk.append(u)
		if not exchanged.has(u):
			exchanged[u] = true
			freed[u.team] += 1
		held.erase(u)
	var words: String = "Prisoners are exchanged: %d go back to %s, %d to %s" % [home[0], game.armies[0].name, home[1], game.armies[1].name]
	if game.hud.chronicle:
		game.hud.chronicle.record_exchange(walk, int(game.battle_time()), words)
	game.hud.say(0, "", words, "event")
	print("ACCORD ", words)
	for team in 2:
		game.command.news(team, words)

# when the battle is over, sworn exchange returns prisoners automatically
func exchange() -> void:
	if not holds("exchange") or held.is_empty():
		return
	_do_exchange()

func after() -> void:
	if not _exchange_offer.is_empty() and str(_exchange_offer.get("status", "")) == "open":
		_exchange_offer.status = "lapsed"
	if not game.quick:
		game.hud.exchange_clear()
	exchange()

# still a prisoner: a war does not get him back
func kept(u: Unit) -> bool:
	return held.has(u)

# ---------------------------------------------------------------- the word, kept or broken
func heart(team: int) -> float:
	var out := 0.0
	if not broken.is_empty():
		if team in broken.values():
			out -= 0.1
		if (1 - team) in broken.values():
			out += 0.07
	return out

# what the war room says stands now
func hear(state: Dictionary) -> void:
	for team in 2:
		var o = state.offers.get(War.SIDE[team])
		offers[team] = o if o else []
	agreed = state.agreed
	for line: Dictionary in state.said:
		if int(line.n) <= _heard:
			continue
		_heard = int(line.n)
		var team := War.SIDE.find(line.side)
		var about := ", ".join(line.terms.map(func(t: String) -> String: return NAMES.get(t, t)))
		var verb: String = {"offer_terms": "offers", "accept_terms": "swears to", "refuse_terms": "refuses", "break_terms": "breaks", "accept_exchange": "accepts", "refuse_exchange": "refuses"}[line.kind]
		var who: String = game.armies[team].name
		game.hud.say(team, who, "%s (%s %s)" % [line.words, verb, about], "parley")
		print("ACCORD %s %s %s" % [who, verb, about])
		for t in 2:
			game.command.news(t, "%s %s %s" % ["you" if t == team else "the enemy", verb, about])
	for term: String in state.broken:
		if game.started and not broken.has(term):
			_break(term, War.SIDE.find(state.broken[term]))
	var room_ex = state.get("exchange")
	if typeof(room_ex) == TYPE_DICTIONARY and not _exchange_offer.is_empty() and int(room_ex.get("id", -1)) == int(_exchange_offer.get("id", -2)):
		if typeof(room_ex.get("votes")) == TYPE_DICTIONARY:
			_exchange_offer.votes = room_ex.votes.duplicate()
		var st := str(room_ex.get("status", ""))
		if str(_exchange_offer.get("status", "")) == "open":
			if st == "accepted":
				_exchange_offer.status = "accepted"
				_exchange_sending = false
				_do_exchange()
			elif st == "refused":
				_exchange_offer.status = "refused"
				_exchange_sending = false
				var words := "Exchange offer refused. Prisoners stay held."
				game.hud.say(0, "", words, "event")
				print("ACCORD ", words)
				for t in 2:
					game.command.news(t, words)
		_show_exchange()
	for team in 2:
		pitch(team)
	for u: Unit in inside.keys():
		if u.alive():
			_shelter(u)

func _break(term: String, team: int) -> void:
	broken[term] = team
	for u: Unit in game.men:
		if u.alive():
			u.morale = clampf(u.morale + (-0.12 if u.team == team else 0.1), 0.0, 1.0)
	var words: String = "%s breaks the sworn word: no more %s" % [game.armies[team].name, NAMES[term]]
	game.hud.say(team, "", words, "event")
	for t in 2:
		game.command.news(t, words + (". Your men are ashamed of it" if t == team else ". Your men are roused"))
	if term == "exchange":
		close_exchange("exchange broken")
	if term == "quarter":
		for u: Unit in held.keys():
			if held[u].by == team and u.alive():
				held.erase(u)
				slain_held[u] = true
				u.safe = false
				game.combat.hurt(u, u.hp + 1.0, Vector3.FORWARD, "%d sword" % team)

# ---------------------------------------------------------------- the battle
func begin() -> void:
	if not game.war:
		agreed = Array(unasked.split(",", false)).filter(func(t: String) -> bool: return t in TERMS)
	for team in 2:
		pitch(team)

func counts(team: int) -> Dictionary:
	var lying := 0
	for u: Unit in inside:
		lying += 1 if u.team == team else 0
	var lost := 0
	var have := 0
	for u: Unit in held:
		lost += 1 if u.team == team else 0
		have += 1 if u.team != team else 0
	var out := {"in_your_tent": lying, "you_hold": have, "they_hold_of_yours": lost, "can_be_freed_now": reachable(team).size() if lost else 0}
	if not _exchange_offer.is_empty() and str(_exchange_offer.get("status", "")) == "open":
		out["exchange_offer"] = _exchange_offer.duplicate(true)
	return out

# Count every man of `team` once in his final fate (stayed, fled, killed, lost) plus
# hurt (alive and wounded/resting) and distinct prisoner events (gave_up, exchanged).
func roster(team: int) -> Dictionary:
	var killed := 0
	var fled := 0
	var stayed := 0
	var hurt := 0
	var gave_up_n := 0
	var exchanged_n := 0
	var lost_n := 0
	var slain_held_n := 0
	for u: Unit in game.men:
		if u.team != team:
			continue
		if gave_up.has(u):
			gave_up_n += 1
		if exchanged.has(u):
			exchanged_n += 1
		if held.has(u):
			lost_n += 1
		elif slain_held.has(u):
			lost_n += 1
			slain_held_n += 1
		elif u.state == "dead":
			killed += 1
		elif u.state == "gone" or (u.state == "flee" and not u.feigning()):
			fled += 1
		elif u.state == "yield" and not going.has(u):
			lost_n += 1      # laid down arms when the army did
		else:
			stayed += 1
			if u.alive() and (u.hp < u.k.hp * 0.65 or inside.has(u) or walking.has(u) or game.care.rest.has(u)):
				hurt += 1
	return {
		"killed": killed,
		"fled": fled,
		"gave_up": gave_up_n,
		"stayed": stayed,
		"hurt": hurt,
		"exchanged": exchanged_n,
		"rescued": rescued.keys().filter(func(u: Unit) -> bool: return u.team == team).size(),
		"lost": lost_n,
		"slain_held": slain_held_n,
	}

func record() -> Dictionary:
	var by := {}
	for term: String in broken:
		by[term] = War.SIDE[broken[term]]
	return {"agreed": agreed, "broken": by, "prisoners_taken": taken, "came_home": freed, "tended": tended, "counts": {"red": roster(0), "blue": roster(1)}}

func story() -> Array:
	var out := []
	for term: String in broken:
		out.append("%s broke their word on %s." % [game.armies[broken[term]].name, NAMES[term]])
	for team in 2:
		var r := roster(team)
		var p_part := " · prisoners: %d gave up, %d exchanged, %d lost" % [r.gave_up, r.exchanged, r.lost] if (r.gave_up + r.exchanged + r.lost > 0) else ""
		if r.rescued > 0:
			p_part += " · %d rescued" % r.rescued
		if r.slain_held > 0:
			p_part += " (%d slain after surrender)" % r.slain_held
		out.append("%s: %d stayed, %d fled, %d killed, %d hurt%s." % [game.armies[team].name, r.stayed, r.fled, r.killed, r.hurt, p_part])
	if tended[0] + tended[1] > 0:
		out.append("The tents sent %d men back to the line." % (tended[0] + tended[1]))
	return out
