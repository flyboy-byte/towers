class_name FightSoldier extends RefCounted
# How one man thinks and acts: whom he sees, whom he picks, what he does about it, and how he keeps out of his friends' way.

var game: Fight
var last_stands := {}       # man -> true: fought on alone. Only the chronicle reads it.

func _init(of: Fight) -> void:
	game = of

# Men take turns to look about them and make up their minds. The closer the man
# he is after, the oftener: every 8 ticks in the thick of it, 24 far from any enemy.
# It goes by the tick number and the battle alone, never by the frame rate.
func _think() -> void:
	if game.ticks % 8 == 0:
		for u in game.men:
			u.attackers = 0
		for u in game.men:
			if u.alive() and u.target and u.target.alive():
				u.target.attackers += 1
	for i in game.men.size():
		var u := game.men[i]
		if (game.ticks + i) % u.every != 0 or not u.alive() or u.safe:
			continue
		_look(u)
		_decide(u)
		_find_way(u)
		game.grid.fled[game.grid.slot[i]] = 1 if u.state == "flee" else 0
		u.hidden = Land.woods and u.state in ["hold", "form", "wait"] and World.wood(u.position.x, u.position.z) > 0.4
		var e := u.target
		var d := u.position.distance_to(e.position) if e and e.alive() else 1e9
		u.every = 8 if d < 6.0 else (12 if d < 20.0 else 24)

# two armies that will not come to blows are not a battle
func _stare(passed: float) -> void:
	game.combat.quiet += passed
	game.combat.apart += passed
	# the last few of a beaten army look about them, and nobody is coming
	for team in 2:
		if game.led[team] or Siege.on or game.up[team] == 0 or game.up[team] > game.began[team] * 0.1 or game.up[1 - team] < game.up[team] * 5:
			continue
		if game.combat.quiet >= 15.0:
			game.verdict._finish(1 - team, "surrender")
			return
		for u in game.men:
			if u.team == team and u.alive() and u.foes == 0 and u.state in ["shoot", "hold", "march", "back"]:
				u.morale -= 0.05 * passed
	# Only arrows for a minute, and nobody leads them: those with fewer bows are shot down where they wait for an enemy who will not come
	if fmod(game.combat.apart, 60.0) == 0.0 and game.combat.quiet < 20.0 and not Siege.on and not game.lull.back[0] and not game.lull.back[1]:
		var bows := [0, 0]
		for u in game.men:
			if u.alive() and not u.safe and u.shoots():
				bows[u.team] += 1
		var shot := 0 if bows[0] < bows[1] else 1
		if bows[0] != bows[1] and not game.led[shot]:
			_go_to_them(shot, "They shoot us down one by one.", "Their bows are better than ours, and nobody comes near us.")
	if game.combat.quiet == 20.0:
		# with no general to ask, the captains of the stronger side see there is no point in waiting
		var team := Siege.ATK if Siege.on else (0 if game.up[0] >= game.up[1] else 1)
		var why := "Nobody is fighting and we are the stronger."
		if game.led[team] and not game.led[1 - team] and not Siege.on:      # the stronger side has a general who waits: the others must come
			team = 1 - team
			why = "They will stand there all day."
		if not game.led[team]:
			_go_to_them(team, "They will not come. Then we go to them.", why)
	if game.combat.quiet == 40.0:
		game.hud.say(0, "", "Neither side will come on", "event")
		for team in 2:
			game.command.news(team, "nobody has struck a blow for 40 seconds; if nobody does for another 40, both armies go home")
	elif game.combat.quiet >= 80.0 and not Siege.on:      # a siege has its own end
		game.verdict._finish(-1, "standoff")

# Whoever was told to charge by one order arrives as one blow. Foot ahead of the company beside it
# shortens its step and saves its run until they are level; riders walk until the foot is as near in time as they are; bows come up
# behind the foot. Companies sent by orders of their own go at their own time. Nobody waits under arrows, with the enemy upon him,
# after men who run, when the fight has begun, at a castle, or for friends behind him.
# `--loose` plays it without this and without `_keeps_front`, as before 31 December 2026, to compare.
static var together := "--loose" not in OS.get_cmdline_user_args() and "--brawl" not in OS.get_cmdline_user_args()
var _going := {}         # "team:order" -> {at, way, all: [{c, mid, foot, wide, eta, met}]}: who goes in by that order, worked out three times a second

func _same_order(u: Unit) -> Dictionary:
	var key := "%d:%d" % [u.team, u.heard]
	var g: Dictionary = _going.get(key, {})
	if not g.is_empty() and game.ticks - int(g.at) < 10:
		return g
	g = {"at": game.ticks, "way": Vector3.ZERO, "all": []}
	_going[key] = g
	for c: Dictionary in game.companies.values():
		if c.team != u.team or c.broken:
			continue
		var men: Array = c.men.filter(func(m: Unit) -> bool: return m.alive() and not m.safe and m.state != "flee" and m.order == "charge" and m.heard == u.heard and not m.shoots())
		if men.is_empty() or men.size() * 2 < c.men.size():
			continue
		var mid := Vector3.ZERO
		var near := INF
		var pace := INF
		for m: Unit in men:
			mid += m.position / men.size()
			pace = minf(pace, m.k.speed)
			if m.target and m.target.alive():
				near = minf(near, m.position.distance_to(m.target.position))
				g.way += Vector3(m.target.position.x - m.position.x, 0.0, m.target.position.z - m.position.z).normalized()
		g.all.append({"c": c, "mid": mid, "men": men, "foot": not men[0].mounted, "eta": near / pace, "met": c.engaged > 0})
	g.way = g.way.normalized()
	var side: Vector3 = g.way.cross(Vector3.UP)
	for o: Dictionary in g.all:
		o.wide = 0.0
		for m: Unit in o.men:
			o.wide = maxf(o.wide, absf((m.position - o.mid).dot(side)))
	return g

# metres his company is ahead of the slowest foot beside it; for riders, of where they would be if they came with the foot
func _ahead(u: Unit, e: Unit, d: float) -> float:
	var c: Dictionary = game.of.get(u, {})
	if u.order != "charge" or u.shoots() or Siege.on or c.is_empty() or c.engaged > 0 or d < (22.0 if u.mounted else 5.0) or e.state == "flee" or game.care.shot_at.get(u, -99.0) > game.clock - 3.0:
		return 0.0
	var g := _same_order(u)
	if g.way == Vector3.ZERO:
		return 0.0
	if u.mounted:
		var first := INF
		for o: Dictionary in g.all:
			if o.foot:
				first = minf(first, 0.0 if o.met else o.eta)
		return 0.0 if first == INF else maxf(0.0, first * u.k.speed * 1.5 - d)
	var me: Dictionary = {}
	for o: Dictionary in g.all:
		if is_same(o.c, c):
			me = o
	if me.is_empty():
		return 0.0
	var most := 0.0
	for o: Dictionary in g.all:
		if o == me or not o.foot:
			continue
		var off: Vector3 = o.mid - me.mid
		var lead := -off.dot(g.way)
		var aside: float = (off - g.way * off.dot(g.way)).length()
		if aside < maxf(o.wide, me.wide) * 0.8 or aside > o.wide + me.wide + 12.0:      # behind or before him, or a fight of its own
			continue
		if o.met:
			return 0.0
		if lead < minf(15.0, aside):
			most = maxf(most, lead)
	return most

# has the foot sent in with these bows gone before them?
func _foot_before(u: Unit, e: Unit) -> bool:
	for o: Dictionary in _same_order(u).all:
		if o.foot and o.mid.distance_to(e.position) < u.position.distance_to(e.position) - 6.0:
			return true
	return false

# river, house or wall in the way: go round by the nearest crossing
func _find_way(u: Unit) -> void:
	if not Land.rough or u.state not in ["march", "form"]:
		return
	var to := u.position + u.slide if u.state == "form" and u.slide != Vector3.ZERO else (u.target.position if u.target and u.target.alive() else u.position)
	var way := Land.way(u.position, to, u.mounted)
	if way != Vector3.ZERO and u.state == "march":
		way = _together(u, way, to)
	if way != Vector3.ZERO:
		u.slide = way
		u.state = "form"

# Two crossings as near as each other would part a company: a man whose own way leads off from the others' goes with them. And a
# company that has set out for one crossing goes over it, though the nearest enemy is by then at the other.
const SETTLED := 25.0      # seconds, or until it is over

func _together(u: Unit, way: Vector3, to: Vector3) -> Vector3:
	var c: Dictionary = game.of.get(u, {})
	if c.is_empty() or c.engaged > 0 or c.mid == Vector3.ZERO or u.position.distance_to(c.mid) > 25.0:
		return way
	if game.ticks - int(c.get("leg_at", -99)) >= 15:
		c.leg_at = game.ticks
		if game.clock - float(c.get("leg_since", -99.0)) > SETTLED or c.mid.distance_to(c.leg_to) < 5.0:
			c.leg_since = game.clock
			c.leg_to = to
		c.leg = Land.way(c.mid, c.leg_to, u.mounted)
		if c.leg == Vector3.ZERO:
			c.leg = c.leg_to - c.mid
	if way.normalized().dot(c.leg.normalized()) > 0.0:
		return way
	var turn: Vector3 = c.mid + c.leg
	var with := Land.way(u.position, turn, u.mounted)
	return with if with != Vector3.ZERO else turn - u.position

# Does `by` come at him round the side or the back of his company? A ring has neither. Two companies face to face are not
# flanking each other because a man of one has got in beside a man of the other: his company's own front must lie across theirs.
func flanked(v: Unit, by: Unit) -> bool:
	if not game.of.has(v) or v.form == "ring":
		return false
	if game.of.has(by) and game.of[by].face.dot(game.of[v].face) < -0.5:
		return false
	var way := by.position - v.position
	way.y = 0.0
	return way.length_squared() > 0.0001 and way.normalized().dot(game.of[v].face) < 0.1

func _look(u: Unit) -> void:
	var near := game.grid.about(u)
	u.allies = near.x
	u.foes = near.y
	# a man with an enemy in reach does not look for another
	var now := u.target
	if now == null or not now.alive() or u.position.distance_to(now.position) > u.reach() + 0.6:
		var best := _choose(u)
		if best and now != best:
			best.attackers += 1
			u.target = best
	if keeps and u.target and _minds(u):
		u.target = _nearer(u, u.target)
	# he counts those about him, and the friends he knows are close behind, though they are not at blows yet
	var with_him: float = u.allies + (game.of[u].at_hand if game.of.has(u) else 0.0)
	var goal: float = 0.45 + u.nerve * 0.45 + clampf((with_him - u.foes) * 0.05, -0.3, 0.2) - (1.0 - u.hp / u.k.hp) * 0.3 - (1.0 - u.stamina) * 0.12
	if game.banner_near(u, 9.0):
		goal += 0.12
	goal -= minf(0.18, near.z * 0.045) * (1.3 - u.nerve)      # fear is catching
	if game.nerve.shaken(u):
		goal -= 0.25
	goal += game.accord.heart(u.team)
	u.morale = lerpf(u.morale, goal, 1.0 - pow(0.88, u.every / 7.5))
	if gives:
		_press(u)

func _go_to_them(team: int, say: String, why: String) -> void:
	var idle := {}      # who is already on the way keeps the order he has
	for u in game.men:
		if u.team == team and u.alive() and u.order not in ["advance", "charge", "move"]:
			idle[u.group] = true
	if not idle.is_empty():
		game.command.send(team, Command.clean({"who": idle.keys(), "do": "advance", "say": say, "why": why}))

# Nobody walks past an enemy who stands within arm's reach of his way. Three in four of those who got
# through a line did it in the middle of a duel: their own man stepped back to breathe, or a freer one stood behind him, and they
# went after him between two others. So the lines were one crowd in seconds. He deals with whoever is before him; a gap wide
# enough, or the end of the line, is open to him as before.
static var keeps := together
const ARM := 1.25          # so near a man can put a blade in him as he goes by

func _minds(u: Unit) -> bool:
	return not u.mounted and not u.shoots() and u.state not in ["laststand", "flee"] and u.kind != "berserker"

func _stands(o: Unit) -> bool:
	return o.alive() and not o.safe and o.state not in ["flee", "down", "yield"] and not game.tricks.netted.has(o)

# which way his line looks; a man off by himself looks at his own enemy
func _front(u: Unit) -> Vector3:
	var to := Vector3.ZERO
	if u.target:
		to = u.target.position - u.position
		to.y = 0.0
		to = to.normalized()
	var c: Dictionary = game.of.get(u, {})
	return c.face if not c.is_empty() and c.engaged >= 2 and (to == Vector3.ZERO or c.face.dot(to) > 0.0) else to

# whoever stands between him and the man he wants
func _nearer(u: Unit, e: Unit) -> Unit:
	var to := e.position - u.position
	to.y = 0.0
	var far := to.length()
	if far < ARM:
		return e
	var dir := to / far
	var best := e
	var least := far - 0.3
	for i in game.grid.just(u.position, u.reach() + 0.6, 1 - u.team):
		var o := game.men[i]
		if o == e or not _stands(o):
			continue
		var it := o.position - u.position
		it.y = 0.0
		var deep := it.dot(dir)
		if deep > 0.2 and deep < least and (it - dir * deep).length() < ARM * 0.8:
			best = o
			least = deep
	return best

# the part of his step that would take him past somebody
func _keeps_front(u: Unit, go: Vector3) -> Vector3:
	var face := _front(u)
	var on := go.dot(face)
	if on <= 0.0:
		return go
	for i in game.grid.just(u.position, ARM, 1 - u.team):
		var o := game.men[i]
		if not _stands(o):
			continue
		var deep := (o.position - u.position).dot(face)
		if deep < 0.4 and deep > -0.15:
			return go - face * on
	return go

# The enemy worth going for: close, not already crowded, not running. The man he is
# already after sets the mark; blocks and squares too far off to beat the best so far
# are passed over whole. Between two just as good, the first in the roll.
func _choose(u: Unit) -> Unit:
	var at := u.position
	var x := at.x
	var z := at.z
	var now := u.target
	var best := -1
	var score := 1e9
	if now and now.alive() and now.team != u.team:
		var d := at.distance_to(now.position)
		if not now.hidden or d <= 12.0:
			score = _worth(u, now, d)
			best = now.number
	# the most a man's worth can come out under his distance, and a hair for rounding
	var favour := (20.0 if u.prey != "" else (12.0 if u.hunt != "" else 0.0)) + game.tricks.favour(u) + 0.001
	var found := game.grid.blocks[1 - u.team]
	var lo := game.grid.block_lo
	var hi := game.grid.block_hi
	var first := -1
	if best < 0:
		# nobody to measure by: begin with whoever is closest
		var least := 1e9
		for b in found:
			var g := Vector2(maxf(maxf(lo[b].x - x, x - hi[b].x), 0.0), maxf(maxf(lo[b].y - z, z - hi[b].y), 0.0)).length()
			if g < least:
				least = g
				first = b
	var starts := game.grid._start
	var ids := game.grid._ids
	var spots := game.grid.spots
	var far := score + favour
	for turn in range(0 if first >= 0 else 1, 2):
		for b: int in [first] if turn == 0 else found:
			if turn == 1 and b == first:
				continue
			var a := lo[b]
			var c := hi[b]
			if a.x - x > far or x - c.x > far or a.y - z > far or z - c.y > far:
				continue
			for square in game.grid.within[b]:
				if game.grid.gap(square, x, z) > far - Grid.SLACK:
					continue
				for s in range(starts[square], starts[square + 1]):
					var d := at.distance_to(spots[s])
					if d > far:
						continue
					var i := ids[s]
					var o := game.men[i]
					if o.safe or o.hidden and d > 12.0:
						continue
					var v := _worth(u, o, d)
					if v < score or v == score and i < best:
						score = v
						best = i
						far = score + favour
	return game.men[best] if best >= 0 else null

# how far off he seems: less is better. Sent after one company, he still deals first with whoever is at arm's length.
func _worth(u: Unit, o: Unit, d: float) -> float:
	# stick with the man already chosen unless another is clearly better
	return d + o.attackers * 1.6 + (8.0 if o.state == "flee" else 0.0) - (1.5 if o == u.target else 0.0) - (12.0 if o.kind == u.hunt and (u.hunt_wing == "" or Command.wing_of(Command.across(u.team, o.position.x)) == u.hunt_wing) else 0.0) - (20.0 if u.prey != "" and (o.group == u.prey or d < 2.5) else 0.0) + game.tricks.taste(u, o)

# Experiment (--give-ground): men who are leaned on by more weight than stands with them are pushed back, step by step, face to
# the enemy and still fighting. Weight only: no blow is weaker for it and nobody is braver. Pushed from two sides at once the
# pushes cancel, and he stays and is cut down. Nobody is pushed by men told to hold, for they do not come on.
static var gives := "--give-ground" in OS.get_cmdline_user_args()
const PUSH_REACH := 2.8    # who is near enough to lean on him, the second rank through the first
const PUSH_PACE := 0.6     # m/s at the most: shuffling backwards with a shield up

const TOUCH := 1.7         # somebody has to be shield to shield with him: nobody is pushed through the air

# A blow needs feet that stand. Whoever steps backwards behind his shield gets one in only half as often, and so does whoever
# has to step after him first.
const HALF := 0.5
func _footing(u: Unit, delta: float) -> void:
	if u.yielding:
		u.cooldown += delta * HALF
	elif u.target and u.target.yielding and not u.mounted and not u.shoots():
		var to := (u.target.position - u.position).normalized()
		if u.vel.dot(to) > 0.25:
			u.cooldown += delta * HALF

func _press(u: Unit) -> void:
	var was := u.driven
	u.driven = Vector3.ZERO
	u.yielding = false
	if u.foes == 0 or u.mounted or u.state not in ["duel", "strike", "wait", "hold", "waver", "march", "down"]:
		return
	var push := Vector3.ZERO
	var touched := false
	for i in game.grid.just(u.position, PUSH_REACH, 1 - u.team):
		var o := game.men[i]
		if not o.alive() or o.safe or o.state in ["flee", "waver", "down", "back"] or o.shoots() or o.order in ["hold", "guard"]:
			continue
		var to := u.position - o.position
		to.y = 0.0
		touched = touched or to.length() < TOUCH
		push += to.normalized()      # a horse no more than a man: what its charge does is in ride_down
	var weight := 1.0
	for i in game.grid.just(u.position, PUSH_REACH, u.team):
		var o := game.men[i]
		if o != u and o.alive() and not o.safe and o.state not in ["flee", "waver", "down", "back"]:
			weight += 1.0
	var more := push.length() / weight - (1.0 if was != Vector3.ZERO else 1.15)      # equals do not move each other; once moving, a little less keeps them moving
	if touched and more > 0.0:
		u.driven = push.normalized() * minf(PUSH_PACE, more * 1.2)
		u.driven_at = game.clock
		# with a friend by him and no enemy at his side or back he can give himself wholly to those before him; alone he cannot
		u.yielding = u.state != "down" and weight > 1.5
		var dir := u.driven.normalized()
		for i in game.grid.just(u.position, 2.4, 1 - u.team):
			var o := game.men[i]
			if o.alive() and not o.safe and o.state not in ["flee", "down"] and (o.position - u.position).normalized().dot(dir) > -0.3:
				u.yielding = false
				break

# running for his life takes a reason: badly hurt, caught alone, or the day is lost
# Experiment (--live): he goes while he still can, half dead and with more of them about him than of his own, and not only when it
# is too late to get away.
static var lives := "--live" in OS.get_cmdline_user_args()

# He has turned round. Alone he would only walk back into them: he goes to stand behind the nearest company of his own that
# still has its feet, his own by choice, and waits there with them for what comes.
func _regroup(u: Unit) -> void:
	var best := {}
	var least := 45.0
	for c: Dictionary in game.companies.values():
		if c.team != u.team or c.broken or c.shaken > game.clock or c.pressed or c.mid == Vector3.ZERO or game.nerve._up(c) < 4:
			continue
		var far: float = u.position.distance_to(c.mid) - (10.0 if c == game.of.get(u) else 0.0)
		if far < least:
			least = far
			best = c
	if best.is_empty():
		return
	var to: Vector3 = game.on_field(best.mid - best.face * 3.0)
	u.order = "hold"
	u.told_ground = Vector3.INF
	u.prey = ""
	u.hunt = ""
	game.tricks.shift[u] = [to, game.clock + u.position.distance_to(to) / u.k.speed * 1.4 + 2.0]

func _has_cause(u: Unit) -> bool:
	return lives and u.hp < u.k.hp * 0.55 and u.foes > u.allies or u.hp < u.k.hp * 0.3 or game.nerve.shaken(u) and game.nerve._up(game.of[u]) <= game.of[u].men.size() * 0.5 or u.allies == 0 and u.foes >= 3 or game.up[u.team] < game.began[u.team] * 0.25

# Does a friend of the line stand before him, toward where the line faces? Then his place is behind that man, and he steps up
# when it is empty. Without this every man of the rear ranks ran round into the fight within three seconds of contact: there was
# no line, only a crowd, and the bigger crowd in one place beat every plan. `--brawl` plays it the old way, to compare.
static var ranks := "--brawl" not in OS.get_cmdline_user_args()
const LANE := 0.65         # half as wide again as a body: whoever stands more to the side is in the next file, and no reason to wait

func _ranked(u: Unit, e: Unit, d: float) -> bool:
	if not ranks or u.mounted or u.form in Form.NO_RANKS or d <= u.reach() + 0.3:
		return false
	var face := e.position - u.position
	face.y = 0.0
	face = face.normalized()
	var c: Dictionary = game.of.get(u, {})
	if not c.is_empty() and c.engaged >= 2 and c.face.dot(face) > 0.5:
		face = c.face      # his own company's front, unless the enemy he goes for is off to the side of it
	for i in game.grid.just(u.position, 2.2, u.team):
		var o := game.men[i]
		if o == u or not o.alive() or o.safe or o.mounted or o.like == "archer" or o.state in ["flee", "waver", "down", "back"]:
			continue      # horse and archers are no front rank
		var to := o.position - u.position
		to.y = 0.0
		var deep := to.dot(face)
		if deep > 0.45 and (to - face * deep).length() < LANE:
			return true
	return false

func _decide(u: Unit) -> void:
	u.marching = false
	if u.state == "laststand" and (u.foes == 0 or u.order == "fall_back" or game.tricks.shift.has(u)):
		u.state = "march"       # he lived through it, or was called back: he fears nothing, but he obeys
	game.tricks.temper(u)
	if game.accord.decide(u):
		if game.hud.chronicle and u.state == "yield":
			game.hud.chronicle.record_yield(u, int(game.battle_time()))
		return
	if u.state in ["strike", "down", "laststand", "ride"] or game.tricks.held(u):
		return
	var e := u.target
	if e == null or not e.alive():
		if game.standing(1 - u.team) == 0:
			u.state = "cheer"
		elif u.order == "fall_back":
			_give_ground(u)
			_fall_strike(u, e, 1e9)
		elif u.order in ["hold", "guard", "skirmish"]:
			if not _to_place(u):
				u.state = "hold"
		else:
			# nobody in sight: go and look for them
			u.slide = Vector3(0, 0, 6.0 if u.team == 0 else -6.0)
			u.state = "form"
		return
	var d := u.position.distance_to(e.position)
	if u.order != "fall_back" and not game.tricks.shift.has(u) and u.foes >= 3 and u.allies == 0 and u.kind not in ["drummer", "ballista", "surgeon", "carpenter"] and u.nerve > 0.6 and u.hp < u.k.hp * 0.6:
		u.state = "laststand"
		last_stands[u] = true
		if game.hud.chronicle:
			game.hud.chronicle.record_stand(u, int(game.battle_time()))
		u.morale = 1.0
		return
	if u.feigning():
		if game.clock < u.feign_until and absf(u.position.z) < World.edge - 5.0:
			u.state = "flee"
			return
		# round, and into whoever came after them
		u.feign_until = 0.0
		u.state = "march"
		u.order = "charge"
		u.morale = maxf(u.morale, 0.7)
	if u.state == "flee":
		# clear of them and with his breath back, a man is ashamed and turns round; not the third time
		if u.foes == 0 and u.runs < 3 and u.morale > 0.5 and (u.allies >= 3 or d > 9.0 and u.hp > u.k.hp * 0.35):
			u.state = "waver"
			u.timer = 2.0
			if lives:
				_regroup(u)
		return
	if u.morale < 0.36 - u.nerve * 0.12 + (0.12 if lives and u.hp < u.k.hp * 0.55 and u.foes > u.allies else 0.0) and u.foes > 0:
		if u.state != "waver":
			u.state = "waver"
			u.timer = u.vary(1.0, 2.5)
		elif u.timer <= 0.0 and u.kind in Fight.SWORN:
			u.state = "laststand"
			u.morale = 1.0
		elif u.timer <= 0.0 and not _has_cause(u):
			u.state = "march"       # shaken, but it is not that bad: back to it
			u.morale = 0.5
		elif u.timer <= 0.0:
			u.state = "flee"
			u.runs += 1
		return
	if u.state == "waver" and u.timer > 0.0:
		return
	if (Siege.on or game.siege.engines) and game.siege.decide(u, e, d):
		return
	if game.tricks.decide(u, e, d) or game.care.decide(u, e, d):
		return
	if u.order == "fall_back":
		_give_ground(u)
		_fall_strike(u, e, d)
		return
	# still taking his place in the formation
	if game.clock < u.form_until and d > 7.0:
		var place := u.goal - u.position
		place.y = 0.0
		if place.length() > 0.5:
			u.slide = place
			u.state = "form"
		else:
			u.state = "hold"
		return
	if u.order == "guard" and d > maxf(6.0, minf(u.reach(), 14.0) + 0.5):
		var post := game.on_field(game.centre(u.team, u.charge_of) + u.goal) - u.position
		post.y = 0.0
		if post.length() > 1.2 and e.position.distance_to(game.centre(u.team, u.charge_of)) > 9.0:
			u.slide = post
			u.state = "form"
			return
		if e.position.distance_to(game.centre(u.team, u.charge_of)) > 9.0:
			u.state = "hold"
			return
	if u.order == "move":
		var far := d > maxf(5.0, u.reach() + 0.5 if not u.shoots() else 6.0)
		var way := u.goal - u.position
		way.y = 0.0
		if way.length() < 0.6:
			u.order = "hold"
			u.post = u.goal
			u.lane = u.position
			u.slide = Vector3.ZERO
			u.state = "hold"
			if far:
				return
		else:
			way = game.march.next(u) - u.position      # by way of the next turn, if the captains chose a way round
			way.y = 0.0
			# he was told to go, so he goes, his face to whoever is near; only a man standing in the way has to be fought
			if far or not _in_the_way(u, way, e):
				u.marching = true
				u.slide = way
				u.state = "form"
				return
	if u.shoots():
		u.slide = Vector3.ZERO      # or he follows an old way round for ever
		# shoot from the line, give ground to anyone who gets close
		# told to attack, he shoots them from where his bow carries well: nobody with a bow walks up to a knight. Something
		# in the way of the shot, or an order to go forward with the others, takes him nearer.
		var near := u.reach()
		if u.order == "advance" or u.order == "charge" and Works.between(u.position, e.position):
			near = minf(14.0, near)
		elif u.order == "charge":
			near = minf(near * 0.85, 20.0) if together and _foot_before(u, e) else near * 0.85
		var shy := 11.0 if u.order == "skirmish" else (4.0 if u.k.has("shots") else 6.0)
		var room := absf(u.position.z) < World.edge - 3.0
		u.state = "back" if d < shy and room else ("shoot" if d < near else ("hold" if u.order == "hold" else "march"))
		return
	u.slide = Vector3.ZERO
	if u.mounted and u.run_up > 1.0 and d <= 3.4:
		u.state = "ride"
		u.timer = 1.7
		u.ridden = []
		return
	if d <= u.reach() + (0.7 if u.state == "duel" else 0.15):
		u.state = "duel"
		return
	var since: float = game.clock - game.armies[u.team].advance
	# holding is not being stupid: an enemy close by gets an answer
	var holding := u.order in ["hold", "guard"] or (u.order == "skirmish" and not u.shoots()) or (u.order == "" and since < 0.0)
	# and horsemen never take a charge standing still
	# a wall or a ring lets them come; step out and there is no wall
	var behind := Works.between(u.position, e.position)
	# men standing by while friends are hard pressed go toward the friend in trouble, not an unrelated target
	if holding and not behind and game.of.has(u) and game.of[u].aid and game.of[u].aid_at != Vector3.INF and u.order != "guard" and u.told_ground == Vector3.INF and u.form not in Form.STAYS:
		var aid_at: Vector3 = game.of[u].aid_at
		if e.position.distance_to(aid_at) < 9.0 and d < 16.0:
			holding = false
		elif u.position.distance_to(aid_at) > 4.0:
			var way := aid_at - u.position
			way.y = 0.0
			u.slide = way
			u.state = "form"
			return
	var answer := (u.reach() + 0.2 if holding and behind else 18.0) if u.mounted else (u.reach() + (0.15 if u.k.reach > 2.2 else 0.9) if u.form in Form.TIGHT or u.like in ["shield", "pike"] else 5.0)      # the longer weapon lets them come
	if holding and u.told_ground != Vector3.INF:
		if u.mounted:
			answer = u.reach() + 0.2
		var home := u.told_ground - u.position
		home.y = 0.0
		if home.length() > 6.0 and game.clock - u.driven_at > 3.0 and (d > u.reach() + 0.9 or e.state == "flee"):      # drawn far enough: back to the ground he was told to hold
			u.slide = home
			u.state = "form"
			return
	if behind:
		answer = minf(answer, u.reach() + 0.2)      # he built it to stand behind
	if holding and d > answer:
		if _to_place(u):
			return
		u.state = "hold"
	elif d < 8.0 and _ranked(u, e, d):
		u.state = "wait"
	elif d < 8.0 and _blocked(u, e):
		var way := _way_round(u, e)
		if way == Vector3.ZERO:
			u.state = "wait"
		else:
			u.slide = way
			u.state = "march"
	else:
		u.state = "march"

# would he walk into this man, going that way? two bodies and the arms between them need about a metre
func _in_the_way(u: Unit, way: Vector3, e: Unit) -> bool:
	var to := e.position - u.position
	to.y = 0.0
	var dir := way.normalized()
	var ahead := to.dot(dir)
	return ahead > 0.0 and ahead < way.length() + 1.0 and (to - dir * ahead).length() < (1.4 if u.mounted else 1.0)

# into the gap ahead of him, or back to where he stood before the fight
func _to_place(u: Unit) -> bool:
	if u.step == Vector3.INF:
		return false
	var way := u.step - u.position
	way.y = 0.0
	if way.length() <= 0.35:
		u.step = Vector3.INF
		return false
	u.slide = way
	u.state = "form"
	return true

# Fall back: walk to the place fixed when he heard it. The company look ends it once, for every man together.
# The whole company steps back facing him if anyone of it has a foe within 18 m, else they turn and walk.
# A man stands when he has arrived, can get no farther, or is a pace ahead of the company's mean ground gained.
func _give_ground(u: Unit) -> void:
	var way := u.goal - u.position
	way.y = 0.0
	if _fall_there(u, way) or _no_farther(u, way) or _pace_ahead(u):
		u.slide = Vector3.ZERO
		u.state = "hold"
		return
	if _company_near(u):
		u.state = "back"
		return
	u.slide = way
	u.state = "form"

# There: within 0.5 m of the place, or he has already given the 9 m. Past the place he does not walk back toward the enemy.
func _fall_there(u: Unit, way: Vector3) -> bool:
	if way.length() <= 0.5:
		return true
	if not game.of.has(u):
		return false
	var from: Dictionary = game.of[u].get("fall_from", {})
	if not from.has(u):
		return false
	return float(from[u]) - Command.ahead(u.team, u.position.z) >= Command.GIVE - 0.5

# 0.5 m is the ground Fall back already counts as arrived: farther than that past the mean, he has left the line.
func _pace_ahead(u: Unit) -> bool:
	if not game.of.has(u) or not game.of[u].has("fall_mean"):
		return false
	var c: Dictionary = game.of[u]
	var from: Dictionary = c.get("fall_from", {})
	if not from.has(u):
		return false
	return float(from[u]) - Command.ahead(u.team, u.position.z) > float(c.fall_mean) + 0.5

# Why the company stopped short of the place: who or what stood behind them. Asked once, when the look ends the order.
func _fall_why(c: Dictionary) -> String:
	var short := false
	var who := {}
	for o: Unit in c.men:
		if not o.alive() or o.safe or o.order != "fall_back":
			continue
		var way := o.goal - o.position
		way.y = 0.0
		if not _fall_there(o, way):
			short = true
		if way.length() < 0.01 or not _no_farther(o, way):
			continue
		var dir := way.normalized()
		var next := o.position + dir * minf(way.length(), 1.3)
		if absf(next.z) > World.edge:
			who["the field's edge"] = true
			continue
		for team in [o.team, 1 - o.team]:
			for i in game.grid.just(o.position, 1.3, team):
				var e: Unit = game.men[i]
				if e == o or not e.alive() or e.safe:
					continue
				if e.team == o.team and (e.order == "fall_back" or e.group == o.group):
					continue
				var to := e.position - o.position
				to.y = 0.0
				if to.length() < 1.3 and to.normalized().dot(dir) > 0.8:
					who[e.group if e.team == o.team else "the enemy"] = true
	if not short:
		return ""
	if who.is_empty():
		return "no room"
	var names: Array = who.keys()
	names.sort()
	if names.size() == 1 and names[0] != "the field's edge" and names[0] != "the enemy":
		return "no room, %s behind" % names[0]
	return "no room, %s" % ", ".join(PackedStringArray(names))

# Still falling back, and in reach: he strikes. The company has not ended the order yet.
func _fall_strike(u: Unit, e: Unit, d: float) -> void:
	if u.order != "fall_back" or e == null or not e.alive() or u.shoots():
		return
	if d <= u.reach() + 0.15 and u.state == "hold":
		u.state = "duel"

# the next step toward the place is the field's edge, ground he cannot walk, or a man of another company who is not falling back with him. His own company is giving ground with him, even the ones who have not heard yet.
func _no_farther(u: Unit, way: Vector3) -> bool:
	if way.length() < 0.01:
		return false
	var dir := way.normalized()
	var next := u.position + dir * minf(way.length(), 1.3)
	if absf(next.x) > World.half + 2.0 or absf(next.z) > World.edge:
		return true
	if Land.shut(next.x, next.z, u.mounted, u.team):
		return true
	for team in [u.team, 1 - u.team]:
		for i in game.grid.just(u.position, 1.3, team):
			var o := game.men[i]
			if o == u or not o.alive() or o.safe:
				continue
			if o.team == u.team and (o.order == "fall_back" or o.group == u.group):
				continue
			var to := o.position - u.position
			to.y = 0.0
			if to.length() < 1.3 and to.normalized().dot(dir) > 0.8:
				return true
	return false

func _company_near(u: Unit) -> bool:
	var men: Array = game.of[u].men if game.of.has(u) else [u]
	for o: Unit in men:
		if not o.alive() or o.safe:
			continue
		var e: Unit = o.target
		if e != null and e.alive() and o.position.distance_to(e.position) < 18.0:
			return true
	return false

# a friend already fills the space ahead: stand ready behind him
func _blocked(u: Unit, e: Unit) -> bool:
	if u.mounted:
		return false
	if (u.like == "pike" or u.kind == "spearman") and u.position.distance_to(e.position) <= u.reach() + 0.4:
		return false
	var dir := (e.position - u.position).normalized()
	for i in game.grid.just(u.position, 1.3, u.team):
		var o := game.men[i]
		if o != u and o.alive() and o.state != "flee":
			var to := o.position - u.position
			if to.length() < 1.3 and to.normalized().dot(dir) > 0.8:
				return true
	return false

# look for room at either shoulder of the man in the way
func _way_round(u: Unit, e: Unit) -> Vector3:
	var ahead := (e.position - u.position).normalized()
	var first := 1.0 if u.number % 2 else -1.0
	for side in [first, -first]:
		var way: Vector3 = ahead.rotated(Vector3.UP, side * 1.05)
		var spot := u.position + way * 1.1
		var free := true
		for i in game.grid.just(spot, 0.8):
			var o := game.men[i]
			if o != u and o.alive() and o.position.distance_squared_to(spot) < 0.6:
				free = false
				break
		if free:
			return way
	return Vector3.ZERO

func _act(u: Unit, delta: float) -> void:
	if not u.alive():
		return
	u.timer -= delta
	u.cooldown -= delta
	if gives:
		_footing(u, delta)
	if u.safe:
		game.accord.act(u, delta)
		return
	if u.strike >= 0.0:
		u.strike -= delta
		if u.strike < 0.0:
			game.combat._land(u)
	var e := u.target
	var has := e != null and e.alive()
	var fresh := 0.65 + 0.35 * u.stamina
	var go := Vector3.ZERO        # the velocity he is after
	match u.state:
		"march":
			if has:
				var d := u.position.distance_to(e.position)
				var near := 15.0 if u.mounted else 7.0
				# told to charge, men on foot walk up briskly and run the last stretch: whoever runs all the way arrives with no
				# breath to fight. Under arrows they run at once.
				var run: bool = u.order == "charge" and (u.mounted or d < 14.0 or game.care.shot_at.get(u, -99.0) > game.clock - 3.0)
				var rush := (d < near or run) and u.stamina > 0.3 and u.like not in ["shield", "pike"] and u.form not in Form.CLOSED
				var early := _ahead(u, e, d) if together else 0.0
				if early > 1.5:
					rush = false
				var aim := e.position - u.position
				var v: float = u.k.speed * fresh
				if early > 0.5:
					v *= clampf(1.0 - (early - 0.5) * 0.25, 0.4, 1.0)
				var heading: Vector3 = game.of[u].drawn
				heading.y = 0.0
				heading = heading.normalized()
				# GDScript float, not Vector3: the old lane subtraction was 64-bit, and a Vector3 dot is 32-bit
				var side_x: float = -heading.z
				var side_z: float = heading.x
				var file: float = (u.lane.x - u.position.x) * side_x + (u.lane.z - u.position.z) * side_z
				var along: float = aim.x * heading.x + aim.z * heading.z
				var across: float = aim.x * side_x + aim.z * side_z
				# the enemy is ahead of the company rather than beside it: the old north-south test, in the company's heading
				var ahead_of_us := absf(along) > absf(across)
				if d > near + 2.0 and u.order != "charge" and ahead_of_us:
					# march in formation: keep your file and the slowest man's pace
					var step: float = 4.0 * signf((e.position.x - u.position.x) * heading.x + (e.position.z - u.position.z) * heading.z)
					aim.x = side_x * file + heading.x * step
					aim.z = side_z * file + heading.z * step
					v = (2.6 if u.mounted else 1.25) * fresh * (1.5 if d > 24.0 else 1.0)
				elif rush:
					v *= 1.7
					if together and not u.mounted and d > 4.0 and ahead_of_us:
						var was := across
						across = lerpf(across, file, 0.5)      # or a running line draws in on its middle, and the second half waits behind the first
						aim.x += side_x * (across - was)
						aim.z += side_z * (across - was)
				elif not u.mounted and d > 3.0 and ahead_of_us:
					# shields and pikes close as a wall: hold your place in it
					var was := across
					across = lerpf(across, file, 0.6)
					aim.x += side_x * (across - was)
					aim.z += side_z * (across - was)
				if not u.mounted and not rush:
					var ahead: float = u.position.x * heading.x + u.position.z * heading.z - game.of[u].front + u.depth
					v *= clampf(1.0 - (ahead - 0.8) * 0.35, 0.55, 1.3)
				if u.slide != Vector3.ZERO:
					aim = u.slide
					v = minf(v, 1.3)
				aim.y = 0
				go = aim.normalized() * v
				u.face(e.position if d < 3.0 else u.position + go, delta, 5.0)
				if u.mounted and rush:
					u.run_up += delta
				if rush:
					u.stamina = maxf(0.0, u.stamina - 0.03 * delta)
		"form":
			# to his place in the ranks, or wherever the company was sent
			if u.marching and u.slide != Vector3.ZERO:
				go = game.march.walk(u, fresh, delta)
			elif u.slide != Vector3.ZERO:
				var way := u.slide
				var pace: float = u.k.speed * fresh * (0.8 if u.mounted else (1.25 if u.order == "skirmish" or game.siege.bold(u.team) else 0.95))
				go = way.limit_length(1.0) * pace
				u.face(u.position + go if (way.length() > 1.5 and not game.tricks.shift.has(u)) or not has else e.position, delta, 4.0)
		"ride":
			# straight through them and out the other side
			var fwd := u.basis.z.normalized()
			go = fwd * u.k.speed * 1.8
			var hit := game.grid.near(u.position + fwd * 0.6, 1.31, 1 - u.team)
			hit.sort()
			for i in hit:
				var o := game.men[i]
				if o.alive() and o not in u.ridden and o.position.distance_squared_to(u.position + fwd * 0.6) < 1.7:
					u.ridden.append(o)
					if not game.combat.ride_down(u, o):
						u.timer = 0.0
						break
			if not u.alive():
				return
			if u.timer <= 0.0:
				u.run_up = 0.0
				u.cooldown = 0.4
				u.state = "march"
		"duel", "laststand":
			if has:
				u.face(e.position, delta)
				var d := u.position.distance_to(e.position)
				var to := (e.position - u.position).normalized()
				if d > u.reach() + 0.1:
					go = to * u.k.speed * 0.8
				elif u.like == "pike" or u.mounted:
					if d < (1.3 if u.like == "pike" else 0.9):
						go = -to * 0.6
				else:
					# out of reach to breathe, back in to strike, and round him all the while
					var part: float = u.reach() * lerpf(0.72, 0.98, clampf(u.cooldown * 1.6, 0.0, 1.0))
					go = to * clampf((d - part) * 3.0, -1.1, 1.4)
					if u.like != "shield" and u.form != "wall":
						go += to.rotated(Vector3.UP, PI / 2) * sin(game.clock * 0.9 + u.nerve * 17.0) * 0.55
				if u.cooldown <= 0.0 and d <= u.reach() + 0.3 and u.fronts(e.position):
					game.combat.attack(u)
		"strike":
			if has:
				u.face(e.position, delta, 4.0)
				if u.position.distance_to(e.position) > u.reach() * 0.8:
					go = (e.position - u.position).normalized() * 0.7
			if u.timer <= 0.0:
				u.state = "duel"
		"shoot":
			if has:
				u.face(e.position, delta)
				if u.cooldown <= 0.0 and u.shoots():
					game.combat.attack(u)
		"back":
			var fwd := u.basis.z.normalized()
			var back_dir := -fwd
			var pace := 1.0
			if has:
				u.face(e.position, delta)
			elif u.order == "fall_back":
				u.face(u.position + Vector3(0, 0, 1.0 if u.team == 0 else -1.0), delta)
			if u.order == "fall_back":
				pace = 1.1
				var way := u.goal - u.position
				way.y = 0.0
				if way.length_squared() > 0.0001:
					back_dir = way.normalized()
				if has and u.cooldown <= 0.0 and u.position.distance_to(e.position) <= u.reach():
					game.combat.attack(u)
				if u.shoots() and u.kind != "ballista" and u.move in ["shoot", "throw"]:
					pace *= 0.5
			elif u.shoots():
				pace = 1.1
				var home := Vector3(0, 0, -1.0 if u.team == 0 else 1.0)
				back_dir = home
				if has and u.position.distance_to(e.position) < 18.0:
					var away := u.position - e.position
					away.y = 0.0
					if away.length_squared() > 0.0001:
						back_dir = away.normalized()
						if absf(u.position.x) > World.half - 2.0 and signf(back_dir.x) == signf(u.position.x):
							back_dir.x = 0.0
							back_dir = back_dir.normalized() if back_dir.length_squared() > 0.0001 else home
			go = back_dir * u.k.speed * fresh * pace
		"waver":
			var fwd := u.basis.z.normalized()
			if has:
				u.face(e.position, delta, 4.0)
			go = -fwd * 0.55
		"flee":
			var away := Vector3(sin(u.nerve * 40.0) * 0.35 + u.position.x * 0.012, 0, -1.0 if u.team == 0 else 1.0).normalized()
			u.face(u.position + away, delta, 6.0)
			go = away * (6.0 if u.mounted else 2.8) * fresh
			u.stamina = maxf(0.0, u.stamina - 0.03 * delta)
			if absf(u.position.z) > World.edge - 1.0:
				u.visible = false
				u.state = "gone"
		"wait":
			# press up gently behind the man ahead
			if has:
				go = (e.position - u.position).normalized() * 0.12
		"down":
			if u.timer <= 0.0:
				u.state = "duel"
		"cheer":
			if has and not game.over:
				u.state = "march"
	if u.state in ["hold", "wait", "cheer"]:
		u.stamina = minf(1.0, u.stamina + (0.005 if u.ducks() else 0.02) * delta)
		if has:
			# a line set to face one way keeps facing it: a wall until they are on it, others until they are close
			var near := u.reach() + 1.0 if u.form in Form.TIGHT else 10.0
			if u.watch != Vector3.ZERO and u.state != "cheer" and u.position.distance_to(e.position) > near:
				u.face(u.position + u.watch * 5.0, delta, 3.0)
			else:
				u.face(e.position, delta, 3.0)
	if u.state == "down":
		u.vel = Vector3.ZERO
		return
	if u.mounted and u.state != "ride" and u.vel.length() < 2.0:
		u.run_up = maxf(0.0, u.run_up - delta * 1.5)      # no gallop, no charge
	if u.driven != Vector3.ZERO and u.state in ["duel", "strike", "wait", "hold", "waver", "march"]:
		var back := u.driven.normalized()
		go += back * maxf(0.0, -go.dot(back)) + u.driven      # he cannot walk forward against it
	if keeps and u.foes > 0 and u.state in ["duel", "strike", "march", "wait"] and _minds(u):
		go = _keeps_front(u, go)
	go = game.tricks.steer(u, go) * (game.care.pace(u) if u.state == "form" else 1.0)
	var pull := 11.0 if u.mounted and go.length() < 1.0 else (3.0 if u.mounted else 5.0)
	if u.mounted and Works.pieces and u.state != "ride" and u.vel.length() > 2.5:
		# he sees the stakes and reins in; only a man in the middle of his charge cannot
		var on := u.position + u.vel.normalized() * (u.vel.length_squared() / 18.0 + 1.0)
		var before = Works.bar(on.x, on.z, true, 0.0, u.team)
		if before != null and before.found and before.type in ["stakes", "ditch"]:
			go = go.limit_length(1.5)
			pull = 11.0
	if (Land.rough or Land.woods) and go != Vector3.ZERO:
		go *= Land.pace(u.position, u.mounted, u.team)
	var v := u.vel.move_toward(go, pull * delta)
	# a man standing still runs into nothing, unless it was built where he stands
	if Land.rough and (v != Vector3.ZERO or Works.pieces):
		var to := u.position + v * delta
		var wall = Works.bar(to.x, to.z, u.mounted, 0.0, u.team) if Works.pieces else null
		if wall != null or World.shut(to.x, to.z):
			_against(u, wall, delta)
			if not u.alive():
				return
			# along the bank or the wall, not into it
			if not Land.shut(to.x, u.position.z, u.mounted, u.team):
				v.z = 0.0
			elif not Land.shut(u.position.x, to.z, u.mounted, u.team):
				v.x = 0.0
			else:
				v = Vector3.ZERO
	u.vel = v
	var was := u.position
	var next := was + v * delta
	next.x = clampf(next.x, -World.half - 2, World.half + 2)
	if u.state != "flee":
		next.z = clampf(next.z, -World.edge, World.edge)
	if next != was:
		u.position = next

# up against something somebody built
func _against(u: Unit, p: Variant, delta: float) -> void:
	if p == null:
		return
	if u.mounted and u.vel.length() > 3.5 and p.type in ["stakes", "ditch"]:
		# he did not see it in time, or could not stop
		u.run_up = 0.0
		u.timer = 0.0
		Works.strike(p, 60.0)
		game.combat.hurt(u, 150.0 if p.type == "stakes" else 60.0, u.vel, "%d %s" % [p.team, p.type])
		return
	if p.team == u.team or u.state not in ["march", "form"] or u.shoots() and u.order != "charge":
		return
	# hack a way through
	if u.move == "":
		u.begin("chop" if u.like in ["halberd", "pike"] else ("mslash" if u.mounted else "overhead"), 0.7)
	u.stamina = maxf(0.0, u.stamina - 0.02 * delta)
	if Works.strike(p, (30.0 if u.like in ["halberd", "knight"] else 14.0) * (0.5 + 0.5 * u.stamina) * delta):
		game._down(p)

# what lies in wait underfoot
func _tread() -> void:
	for u in game.men:
		if not u.alive():
			continue
		var p = Works.spikes(u.position.x, u.position.z)
		if p != null:
			p.found = true
			if u.vel.length() > 0.6:
				u.run_up = 0.0
				game.combat.hurt(u, 10.0 if u.mounted else 2.0, u.vel, "%d caltrops" % p.team)
	for p in Works.pieces:
		if not p.found and p.type != "caltrops" and game.grid.any_within(1 - p.team, Vector3(p.x, 0, p.z), 50.0):
			p.found = true

func _separate(delta: float) -> void:
	var give := minf(1.0, delta * 9.0) * 0.5   # shoulder past, don't bounce
	# in order from left to right, a man only needs checking against those just beside him
	var order := PackedVector2Array()
	for i in game.men.size():
		var u := game.men[i]
		if u.state != "dead" and u.state != "gone" and u.state != "down" and not u.safe:
			order.append(Vector2(u.position.x, i))
	order.sort()
	var n := order.size()
	var who: Array[Unit] = []
	var at := PackedVector3Array()
	var deep := PackedFloat32Array()    # at[i].z, for the check that sends most pairs away
	var wide := PackedByteArray()
	var riding := PackedByteArray()
	who.resize(n)
	at.resize(n)
	deep.resize(n)
	wide.resize(n)
	riding.resize(n)
	var most := 0.85       # the most room any two of them can want
	for i in n:
		var u := game.men[int(order[i].y)]
		var pos := u.position
		who[i] = u
		at[i] = pos
		deep[i] = pos.z
		if u.mounted:
			wide[i] = 1
			most = 1.7
		if u.state == "ride":
			riding[i] = 1
	for i in n:
		var pa := at[i]
		var ax := pa.x
		var az := pa.z
		for j in range(i + 1, n):
			var pb := at[j]
			var dx := ax - pb.x
			if dx < -1.7:
				break
			if absf(pa.y - pb.y) > 1.8:
				continue
			var dz := az - deep[j]
			if dz >= most or dz <= -most:
				continue
			var d2 := dx * dx + dz * dz
			if d2 >= 2.89 or d2 <= 0.0001:
				continue
			var room := 1.7 if wide[i] or wide[j] else 0.85
			if riding[i] or riding[j]:
				room = 0.7
			if d2 < room * room:
				var d := sqrt(d2)
				var push := Vector3(dx, 0, dz) / d * (room - d) * give
				pa += push
				ax = pa.x
				az = pa.z
				pb -= push
				at[j] = pb
				deep[j] = pb.z
		var u := who[i]
		if pa != u.position and (not Land.rough or not Land.shut(pa.x, pa.z, u.mounted, u.team)):
			u.position = pa
