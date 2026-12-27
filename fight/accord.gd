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
var held := {}             # prisoner -> {by, at}
var going := {}            # exchanged man -> where he walks home to
var taken := [0, 0]        # prisoners each side has taken
var freed := [0, 0]        # of each side's men, how many came home
var tended := [0, 0]
var _heard := 0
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
		return
	var at := _spot(team)
	if not tents[team]:
		tents[team] = _make_tent(team)
		add_child(tents[team])
	tents[team].position = Vector3(at.x, World.ground(at.x, at.z), at.z)

func _make_tent(team: int) -> Node3D:
	var colour := Color(0.72, 0.14, 0.10) if team == 0 else Color(0.14, 0.30, 0.74)
	var tent := Node3D.new()
	var cloth := PrismMesh.new()
	cloth.size = Vector3(3.6, 2.2, 3.0)
	_part(tent, cloth, Color(0.90, 0.86, 0.74), Vector3(0, 1.1, 0))
	var pole := BoxMesh.new()
	pole.size = Vector3(0.09, 3.4, 0.09)
	_part(tent, pole, Color(0.30, 0.20, 0.10), Vector3(0, 1.7, 1.6))
	var flag := BoxMesh.new()
	flag.size = Vector3(1.0, 0.6, 0.04)
	_part(tent, flag, Color(0.95, 0.94, 0.90), Vector3(0.55, 3.1, 1.6))
	for size: Vector3 in [Vector3(0.6, 0.14, 0.07), Vector3(0.14, 0.45, 0.07)]:
		var bar := BoxMesh.new()
		bar.size = size
		_part(tent, bar, colour, Vector3(0.55, 3.1, 1.6))
	var ring := TorusMesh.new()
	ring.inner_radius = R - 0.14
	ring.outer_radius = R
	_part(tent, ring, colour, Vector3(0, 0.06, 0))
	return tent

func _part(tent: Node3D, mesh: Mesh, colour: Color, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Unit.mat(colour)
	m.position = at
	tent.add_child(m)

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

# True if this has settled what he does
func decide(u: Unit) -> bool:
	if u.state in ["strike", "down", "ride", "laststand"] or game.tricks.held(u):
		return false
	var e := u.target
	var d := u.position.distance_to(e.position) if e and e.alive() else 1e9
	# a beaten man with an enemy on him gives up, if that enemy has sworn to spare him
	if holds("quarter") and u.state in ["flee", "waver"] and u.foes > 0 and not u.mounted and not u.feigning() and u.kind not in game.SWORN and (u.hp < u.k.hp * 0.3 or u.allies == 0 and u.foes > 1):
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

func _take(u: Unit) -> void:
	var by := 1 - u.team
	_drop(u)
	game.care.rest.erase(u)
	game.care.helps.erase(u)
	game.tricks.shift.erase(u)
	# a pen of their own behind the captor's line, well apart from any tent
	if pens[by] == null:
		pens[by] = Land.open_near(Vector3(-back(by) * (World.half - 6.0), 0, back(by) * minf(World.edge - 4.0, Land.gap() + 24.0)))
	var n: int = taken[by]
	var at: Vector3 = Land.open_near(pens[by] + Vector3((n % 8) * 1.1 - 4.0, 0, back(by) * (n / 8) * 1.1))
	held[u] = {"by": by, "at": at}
	_safe(u, true)
	u.state = "yield"
	u.weapon.visible = false
	taken[by] += 1
	print("ACCORD t=%d %s takes a prisoner" % [game.battle_time(), game.armies[by].name])
	if taken[by] == 1 or taken[by] % 5 == 0:
		var words: String = "%s's men give up, and are spared (%d so far)" % [game.armies[u.team].name, taken[by]]
		game.hud.say(by, "", words, "event")
		for team in 2:
			game.command.news(team, words)

# a man out of the fight walks where he is taken, or lies where he is
func act(u: Unit, delta: float) -> void:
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
		l.pixel_size = 0.0011
		l.font_size = 22
		l.outline_size = 8
		add_child(l)
		_signs[key] = l
	_signs[key].visible = at != null and words != ""
	if _signs[key].visible:
		_signs[key].position = Vector3(at.x, World.ground(at.x, at.z) + 3.8, at.z)
		_signs[key].text = words
		_signs[key].modulate = Color(1.0, 0.55, 0.45) if key.ends_with("0") else Color(0.6, 0.75, 1.0)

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
				book.erase(u)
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
			if u.order in ["hold", "guard"]:
				game.tricks.shift[u] = [from, game.clock + 20.0]
	for u: Unit in held:
		u.hp = maxf(u.hp, minf(u.k.hp * 0.65, u.hp + u.k.hp * 0.015 * passed))

# at a lull and when it is over, everyone's prisoners go home
func exchange() -> void:
	if not holds("exchange") or held.is_empty():
		return
	var home := [0, 0]
	for u: Unit in held.keys():
		if not u.alive():
			continue
		going[u] = game.lull.home.get(u, u.position)
		u.weapon.visible = true
		home[u.team] += 1
		freed[u.team] += 1
		held.erase(u)
	var words: String = "Prisoners are exchanged: %d go back to %s, %d to %s" % [home[0], game.armies[0].name, home[1], game.armies[1].name]
	game.hud.say(0, "", words, "event")
	print("ACCORD ", words)
	for team in 2:
		game.command.news(team, words)

func after() -> void:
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
		var verb: String = {"offer_terms": "offers", "accept_terms": "swears to", "refuse_terms": "refuses", "break_terms": "breaks"}[line.kind]
		var who: String = game.armies[team].name
		game.hud.say(team, who, "%s (%s %s)" % [line.words, verb, about], "parley")
		print("ACCORD %s %s %s" % [who, verb, about])
		for t in 2:
			game.command.news(t, "%s %s %s" % ["you" if t == team else "the enemy", verb, about])
	for term: String in state.broken:
		if game.started and not broken.has(term):
			_break(term, War.SIDE.find(state.broken[term]))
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
	if term == "quarter":
		for u: Unit in held.keys():
			if held[u].by == team and u.alive():
				held.erase(u)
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
	return {"in_your_tent": lying, "you_hold": have, "they_hold_of_yours": lost}

func record() -> Dictionary:
	var by := {}
	for term: String in broken:
		by[term] = War.SIDE[broken[term]]
	return {"agreed": agreed, "broken": by, "prisoners_taken": taken, "came_home": freed, "tended": tended}

func story() -> Array:
	var out := []
	for term: String in broken:
		out.append("%s broke their word on %s." % [game.armies[broken[term]].name, NAMES[term]])
	if taken[0] + taken[1] > 0:
		out.append("Prisoners: %d taken by %s, %d by %s; %d exchanged." % [taken[0], game.armies[0].name, taken[1], game.armies[1].name, freed[0] + freed[1]])
	if tended[0] + tended[1] > 0:
		out.append("The tents sent %d men back to the line." % (tended[0] + tended[1]))
	return out
