class_name Care
extends RefCounted
# How men look after themselves and each other without being told: the badly hurt
# leave the line and bind their wounds, a friend goes with them, a man on the ground
# is pulled up, and those told to hold under arrows raise their shields, get behind
# something, or step up until they can shoot back.

const HURT := 0.35         # of his strength: time to go
const MENDED := 0.5        # as good as a bandage and a rest will make him
const TENDED := 0.85       # with a surgeon at him
const AWAY := 9.0          # metres back from where he stood
const FIRE := 5.0          # seconds a company stays down after the last arrow
const STEP := 10.0         # as far as a shooter leaves the spot he was told to hold

var game                    # fight.gd
var rest := {}              # man -> {spot, from, until, there}
var been := {}              # once a battle each
var helps := {}             # man -> the hurt friend he walks with
var from := {}              # helper -> where he stood
var shot_at := {}           # man -> when an arrow last came his way
var shot_from := {}         # and from where
var tended := {}            # man -> when a surgeon last had his hands on him
var tended_by := {}         # man -> surgeon who tended him
var returned := {}        # man -> true: went back to the fight mended. Only the chronicle reads it.
var hid := {}               # man -> not before then again
var post := {}              # shooter -> [the order he had, where he held]
var sat := {}               # riders' company -> since when it has stood in the arrows
var stepped := {}           # companies whose shooters have been seen to step up

static func back(team: int) -> float:
	return -1.0 if team == 0 else 1.0

func _idle(u: Unit) -> bool:
	return u.alive() and u.state in ["wait", "hold", "march", "form"] and u.foes == 0 and not u.mounted and not rest.has(u) and not helps.has(u) and not game.tricks.shift.has(u)

# True if this has settled what he does
func decide(u: Unit, e: Unit, d: float) -> bool:
	if rest.has(u):
		var r: Dictionary = rest[u]
		if d < 2.2 or game.clock > r.until or u.hp >= u.k.hp * (TENDED if tended.get(u, -9.0) > game.clock - 2.0 else MENDED) or u.state in ["flee", "waver"]:
			_return(u)
			return false
		var way: Vector3 = r.spot - u.position
		way.y = 0.0
		r.there = way.length() < 0.8 or absf(u.position.z) > World.edge - 3.0
		u.slide = Vector3.ZERO if r.there else way
		u.state = "hold" if r.there else "form"
		return true
	if helps.has(u):
		var v: Unit = helps[u]
		if not v.alive() or not rest.has(v) or rest[v].there or d < 5.0:
			_leave(u)
			return false
		var by: Vector3 = v.position + Vector3(0.75 if u.number % 2 else -0.75, 0, 0) - u.position
		by.y = 0.0
		u.slide = by
		u.state = "form" if by.length() > 0.25 else "hold"
		return true
	if u.hp < u.k.hp * HURT and d > 2.2 and u.foes <= 2 and u.allies > 0 and not been.has(u) and not u.mounted and u.kind not in ["berserker", "ballista", "surgeon", "carpenter"] \
			and u.state not in ["flee", "waver"] and u.order != "charge" and game.up[u.team] > 5:
		if not game.accord.send(u):
			_go(u)
		return true
	if d > 14.0 and u.order in ["hold", "guard", "skirmish"] and shot_at.get(u, -9.0) > game.clock - 3.0 and hid.get(u, 0.0) < game.clock and u.shield_node == null and not u.mounted and u.form == "":
		hid[u] = game.clock + 12.0
		var spot := _shelter(u, e)
		if spot != Vector3.ZERO:
			game.tricks.shift[u] = [spot, game.clock + 6.0]
			return game.tricks.decide(u, e, d)
	return _step_up(u, e, d)

# Told to hold, with arrows falling on him or his neighbours and the enemy just out of
# his reach: forward as far as it takes to answer, and no more than STEP from his spot.
func _step_up(u: Unit, e: Unit, d: float) -> bool:
	if u.order != "hold" or d < u.reach() or d > u.reach() + STEP or not u.shoots() or not game.of[u].alarm or u.form in Form.TIGHT or game.clock < u.form_until:
		return false
	# not out of cover, nor down from a wall
	if u.hidden or Works.between(u.position, e.position) or Works.height(u.position.x, u.position.z) > 0.5:
		return false
	if not post.has(u) or post[u][0] != u.heard:
		post[u] = [u.heard, u.position]
	var way := e.position - u.position
	way.y = 0.0
	way = way.normalized() * (d - u.reach() + 0.8)
	var to := u.position + way
	if to.distance_to(post[u][1]) > STEP or Land.shut(to.x, to.z, u.mounted, u.team):
		return false
	u.slide = way
	u.state = "form"
	var c: Dictionary = game.of[u]
	if not stepped.has(c.name + str(u.team)):
		stepped[c.name + str(u.team)] = true
		var words := "%s's %s step up to shoot back" % [game.armies[u.team].name, c.name]
		game.hud.say(u.team, "", words, "event")
		game.command.news(u.team, words)
	return true

func _go(u: Unit) -> void:
	been[u] = true
	var spot: Vector3 = game.on_field(u.position + Vector3(0, 0, back(u.team) * AWAY))
	var saved_form := u.form
	if saved_form == "" and game.tricks.reform.has(u) and game.tricks.reform[u][2] == u.heard:
		saved_form = game.tricks.reform[u][0]
		game.tricks.reform.erase(u)
	rest[u] = {"spot": spot, "from": u.position, "until": game.clock + 28.0, "there": false, "form": saved_form, "heard": u.heard}
	u.form = ""
	var best: Unit = null
	var least := 3.2
	for i in game.grid.near(u.position, least, u.team):
		var o: Unit = game.men[i]
		var far := o.position.distance_to(u.position)
		if o != u and far < least and _idle(o) and o.hp > o.k.hp * 0.6 and o.form == "" and o.order != "charge" and o.kind not in ["standard", "drummer", "ballista", "berserker", "surgeon", "carpenter"]:
			least = far
			best = o
	# not half the army
	if best and helps.size() < maxi(2, int(game.up[u.team] * 0.08)):
		helps[best] = u
		from[best] = best.position

# back to where he belongs; men told to go forward find their own way
func _return(u: Unit) -> void:
	var r: Dictionary = rest[u]
	rest.erase(u)
	u.slide = Vector3.ZERO
	if u.alive() and u.state not in ["flee", "waver"] and u.hp >= u.k.hp * MENDED:
		var credit := "surgeon" if tended_by.has(u) and tended.get(u, -9.0) > game.clock - 20.0 else u.kind
		game.combat.note(u.team, credit, "returned", 1.0)
		returned[u] = true
	if u.heard == r.heard and u.form == "" and r.form != "":
		u.form = r.form
	if u.order in ["hold", "guard"] and u.state not in ["flee", "waver"]:
		game.tricks.shift[u] = [r.from, game.clock + 14.0]

func _leave(u: Unit) -> void:
	helps.erase(u)
	u.slide = Vector3.ZERO
	if u.order in ["hold", "guard"]:
		game.tricks.shift[u] = [from[u], game.clock + 14.0]
	from.erase(u)

# a hurt man limps; with a shoulder under his arm he does better
func pace(u: Unit) -> float:
	if game.accord.walking.has(u):
		return 0.85
	if rest.has(u):
		for o: Unit in helps:
			if helps[o] == u and o.position.distance_squared_to(u.position) < 3.0:
				return 0.8
		return 0.5
	return 0.7 if helps.has(u) else 1.0

func resting(team: int, group: String) -> int:
	var n := 0
	for u: Unit in rest:
		n += 1 if u.team == team and u.group == group and u.alive() else 0
	return n

# twice a second
func tick(passed: float) -> void:
	_under_fire()
	_riders()
	for u: Unit in rest.keys():
		if not u.alive():
			rest.erase(u)
		elif rest[u].there:
			u.hp = minf(u.k.hp * MENDED, u.hp + u.k.hp * 0.014 * passed)
			u.stamina = minf(1.0, u.stamina + 0.03 * passed)
	for u: Unit in helps.keys():
		if not u.alive():
			helps.erase(u)
			from.erase(u)
	for u: Unit in game.men:
		if u.kind in ["surgeon", "carpenter"] and u.alive() and not u.safe:
			_tend(u, passed)
		if u.state == "down" and u.timer > 0.3:
			for i in game.grid.near(u.position, 1.7, u.team):
				var o: Unit = game.men[i]
				if o != u and o.alive() and o.state in ["wait", "hold", "march"] and o.position.distance_squared_to(u.position) < 3.0:
					u.timer = maxf(0.3, u.timer - passed)      # twice as quick with a hand up
					break

# the surgeon goes to whoever is lying behind the line, the carpenter to what is broken;
# with nothing to do they keep behind their own company, and out of everyone's reach
func serve(u: Unit, e: Unit, d: float) -> bool:
	if d <= u.k.reach + 0.5 or u.order in ["move", "fall_back"]:
		return false
	if d < 7.0:
		u.state = "back" if absf(u.position.z) < World.edge - 3.0 else "hold"
		return true
	var to := Vector3.INF
	var least := 32.0
	if u.kind == "surgeon":
		for v: Unit in rest:
			var far := v.position.distance_to(u.position)
			if v.team == u.team and v.alive() and far < least and v.hp < v.k.hp * TENDED:
				least = far
				to = v.position
	else:
		for p in Works.pieces:
			var at: Vector3 = Vector3(p.x, 0, p.z) + Vector3(p.across.x, 0, p.across.y) * (p.deep + 1.0)
			var far: float = at.distance_to(u.position)
			if p.team == u.team and p.tough > 0.0 and p.hp < p.tough and far < least and not game.grid.any_within(1 - u.team, at, 8.0):
				least = far
				to = at
	var near := 1.2
	if to == Vector3.INF:
		var sum := Vector3.ZERO
		var n := 0
		for o: Unit in game.men:
			if o.team == u.team and o.alive() and o.state != "flee" and o.kind not in ["surgeon", "carpenter", "drummer"] and (o.group == u.group or game.companies["%d:%s" % [u.team, u.group]].men.size() <= 2):
				sum += o.position
				n += 1
		if n == 0:
			return false
		to = sum / n + Vector3(0, 0, back(u.team) * 7.0)
		near = 2.5
	var way: Vector3 = game.on_field(to) - u.position
	way.y = 0.0
	u.slide = way if way.length() > near else Vector3.ZERO
	u.state = "form" if way.length() > near else "hold"
	return true

# four men at a time; in a lull he goes round everyone
func _tend(u: Unit, passed: float) -> void:
	if u.state in ["flee", "waver", "down"] or u.foes > 0:
		return
	if u.kind == "carpenter":
		for p in Works.pieces:
			if p.team == u.team and p.tough > 0.0 and p.hp < p.tough and Vector2(p.x - u.position.x, p.z - u.position.z).length() < p.half + 3.0:
				var before: float = maxf(p.hp, 0.0)
				p.hp = minf(p.tough, before + p.tough * 0.05 * passed)
				var gain: float = p.hp - before
				if gain > 0.0:
					game.combat.note(u.team, u.kind, "mended", gain)
				if p.broken and p.hp >= p.tough * 0.6:
					Works.mend(p)
				return
		return
	var many := 0
	for i in game.grid.near(u.position, 7.0, u.team):
		var v: Unit = game.men[i]
		if many < 4 and v != u and v.alive() and v.foes == 0 and v.hp < v.k.hp * TENDED and (game.lull.calm or rest.has(v) and rest[v].there) and v.position.distance_to(u.position) < (7.0 if game.lull.calm else 4.0):
			many += 1
			tended[v] = game.clock
			tended_by[v] = u
			var before := v.hp
			v.hp = minf(v.k.hp * TENDED, v.hp + v.k.hp * 0.035 * passed)
			var gain := v.hp - before
			if gain > 0.0:
				game.combat.note(u.team, u.kind, "healed", gain)

# which companies the arrows are falling on, and who of the men told to hold gets down
func _under_fire() -> void:
	var companies: Array = game.companies.values()
	for c: Dictionary in companies:
		for u: Unit in c.men:
			c.fire = maxf(c.fire, shot_at.get(u, -99.0))
	for c: Dictionary in companies:
		c.alarm = companies.any(func(o: Dictionary) -> bool: return o.team == c.team and o.fire > game.clock - FIRE * 2.0 and o.mid.distance_to(c.mid) < 20.0)
		for u: Unit in c.men:
			u.duck = c.fire > game.clock - FIRE and u.order in ["hold", "guard"] and u.state in ["hold", "wait"] and u.foes == 0 and u.form != "roof" \
					and not u.mounted and not u.safe and (u.shield_node != null or screen(u) != null)

# Riders who were sent somewhere, got there and are shot at: a captain of horse does not sit in it. He rides the bowmen down if
# nobody stands between, else he takes them back out of range. Told to hold, they hold.
func _riders() -> void:
	for c: Dictionary in game.companies.values():
		var men: Array = c.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe and u.state not in ["flee", "waver"])
		var key := "%d:%s" % [c.team, c.name]
		if men.is_empty() or game.clock - c.fire > 1.5 or not men.all(func(u: Unit) -> bool: return u.mounted and u.order == "hold" and u.post != Vector3.INF and u.foes == 0):
			sat.erase(key)
			continue
		if game.clock - float(sat.get_or_add(key, game.clock)) < 2.0:
			continue
		sat.erase(key)
		var mid := Vector3.ZERO
		var from := Vector3.ZERO
		var shot := 0
		for u: Unit in men:
			mid += u.position / men.size()
			if shot_at.get(u, -99.0) > game.clock - 4.0 and shot_from.has(u):
				from += shot_from[u]
				shot += 1
		if shot == 0:
			continue
		from /= shot
		var best := {}
		var near := 14.0
		for e: Dictionary in game.companies.values():
			if e.team != c.team and game.nerve._up(e) > 0:
				var far := INF
				for u: Unit in e.men:
					if u.alive() and u.shoots() and not u.safe:
						far = minf(far, u.position.distance_to(from))
				if far < near:
					near = far
					best = e
		var o := {}
		if not best.is_empty() and _open(c.team, mid, from, best):
			o = Command.clean({"who": [c.name], "do": "charge"})
			o.prey = best.name
		else:
			var off := mid - from
			off.y = 0.0
			var to: Vector3 = game.on_field(from + off.normalized() * maxf(off.length() + 8.0, 44.0))
			if to.distance_to(mid) < 5.0:
				continue
			o = Command.clean({"who": [c.name], "do": "move", "side": Command.across(c.team, to.x), "ahead": Command.ahead(c.team, to.z)})
		o.no = men[0].heard      # as if it were the end of the order they had: a word on its way from the general still counts more
		game.command.news(c.team, "%s: under arrows here, %s" % [c.name, "riding the bowmen down" if o.do == "charge" else "going back out of range"])
		game.command._arrive(c.team, o, true)

# nobody on foot with a blade or a point near the straight way there, nor beside the bowmen, nor water nor a wall
func _open(team: int, a: Vector3, z: Vector3, them: Dictionary) -> bool:
	var line := [Vector2(a.x, a.z), Vector2(z.x, z.z)]
	var guards := 0
	for u: Unit in game.men:
		if u.team != team and u.alive() and u.state != "flee" and not u.shoots() and u.group != them.name:
			var p := Vector2(u.position.x, u.position.z)
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[0], line[1])) < 6.0:
				guards += 1
	if guards >= 3:
		return false
	for i in 12:
		var at := a.lerp(z, i / 12.0)
		if Land.shut(at.x, at.z, true, team):
			return false
	return true

# the friend whose shield is between him and the enemy he faces
func screen(u: Unit) -> Unit:
	var ahead := u.basis.z.normalized()
	var best: Unit = null
	var least := 1.8
	for i in game.grid.near(u.position, least, u.team):
		var o: Unit = game.men[i]
		if o == u or o.shield_node == null or o.mounted or not o.alive() or o.safe or o.state not in ["hold", "wait"]:
			continue
		var to := o.position - u.position
		var along := to.x * ahead.x + to.z * ahead.z
		if along > 0.4 and along < least and absf(to.x * ahead.z - to.z * ahead.x) < 0.6:
			least = along
			best = o
	return best

# somewhere near that will stop an arrow
func _shelter(u: Unit, e: Unit) -> Vector3:
	var best := Vector3.ZERO
	var least := 7.0
	for p in Works.pieces:
		if p.team != u.team or p.broken or Works.KINDS[p.type].cover < 0.3:
			continue
		if p.type in ["wall", "tower"] and Works.height(u.position.x, u.position.z) > 0.5:
			continue
		var off: float = (Vector2(u.position.x - p.x, u.position.z - p.z)).dot(p.along)
		var spot: Vector2 = Vector2(p.x, p.z) + p.along * clampf(off, -p.half + 0.4, p.half - 0.4) + p.across * (p.deep + 0.7)
		var far: float = spot.distance_to(Vector2(u.position.x, u.position.z))
		if far > 0.8 and far < least:
			least = far
			best = Vector3(spot.x, 0, spot.y)
	if best == Vector3.ZERO and Land.woods and World.wood(u.position.x, u.position.z) < 0.4:
		for ring in [3.0, 6.0]:
			for i in 8:
				var spot: Vector3 = u.position + Vector3(ring, 0, 0).rotated(Vector3.UP, TAU * i / 8.0)
				if World.wood(spot.x, spot.z) > 0.5 and not Land.shut(spot.x, spot.z):
					return Vector3(spot.x, 0, spot.z)
	if best == Vector3.ZERO and not u.shoots() and screen(u) == null:
		# nothing to hide behind but a friend with a shield
		least = 6.0
		for i in game.grid.near(u.position, least, u.team):
			var o: Unit = game.men[i]
			var far := o.position.distance_to(u.position)
			if o == u or far >= least or o.shield_node == null or o.mounted or not o.alive() or o.safe or o.state != "hold":
				continue
			var spot := o.position - o.basis.z.normalized() * 0.95
			if not game.grid.any_within(u.team, spot, 0.5) and not Land.shut(spot.x, spot.z):
				least = far
				best = Vector3(spot.x, 0, spot.z)
	return best
