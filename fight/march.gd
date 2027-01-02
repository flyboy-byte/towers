class_name March
extends RefCounted
# How men walk where they are sent. The general says roughly where; the captains see to the rest: which way
# to face, who stands in front, a way round what would kill them, keeping together, and shields toward the arrows.

const CELL := 2.0          # metres: how finely a captain looks for a way round
const FIRE := 4.0          # seconds a company minds the arrows after the last one
const NEAR := 7.0          # this close to the end they stop walking as they stood and take their new places
const ONE_BODY := 9.0      # companies standing no further apart than this are moved as one

var game                   # fight.gd
var bodies := {}           # order number -> {team, left, mid, goal, way: [places still to pass], asked}

# ---------------------------------------------------------------- what a rough order means
# An order that names a place and no front: the captains choose one. The commander's preview asks this too.
static func sense(fight, team: int, o: Dictionary, told: Dictionary, all: Vector3) -> Dictionary:
	if o.do != "move" or o.turn != INF or told.is_empty():
		return o
	var out := o.duplicate()
	if o.keep:      # he arranged them: nobody arranges them again
		out.own_front = true
		out.turn = 0.0
		return out
	var to := Vector3(Command.across(team, o.spot.x), 0, Command.ahead(team, o.spot.y))
	var look := threat(fight, team, to)
	out.turn = atan2(look.dot(Command.facing(team, PI / 2)), look.dot(Command.facing(team, 0.0)))
	if told.size() > 1 and o.width <= 0.0:
		var foot := 0
		for g in told:
			var mid := Vector3.ZERO
			for u: Unit in told[g]:
				mid += u.position / told[g].size()
			if mid.distance_to(all) > ONE_BODY:
				return out      # a whole battle line: they keep their places beside each other
			foot += told[g].size() if behind(told[g][0]) == 0 else 0
		out.width = clampf(foot / 3.5, 5.0, 30.0)
		out.rough = true
	return out

# who stands behind whom when the captains choose: foot, then horse, then those who shoot
static func behind(u: Unit) -> int:
	return 2 if u.shoots() or u.kind in ["surgeon", "carpenter", "drummer", "standard"] else (1 if u.mounted else 0)

# the way to look from a place: toward the enemies who can be seen, the near ones most
static func threat(fight, team: int, at: Vector3) -> Vector3:
	var look := Vector3.ZERO
	for u: Unit in fight.men:
		if u.team == team or not u.alive() or u.safe or u.state == "flee" or not fight.command._seen(team, u):
			continue
		var to := u.position - at
		to.y = 0.0
		var far := to.length()
		if far > 0.5:
			look += to / far / (6.0 + far)
	return look.normalized() if look.length() > 0.02 else Command.facing(team, 0.0)

# ---------------------------------------------------------------- the way there
func start(team: int, no: int, men: Array, via := []) -> void:
	var b := {"team": team, "men": men, "left": 0.0, "mid": Vector3.ZERO, "goal": Vector3.ZERO, "way": via, "told": not via.is_empty(), "asked": game.clock, "stood": {}, "near": false, "parts": {}, "side": {}}
	_goals(b, men)
	for u: Unit in men:
		b.mid += u.position / men.size()
	for u: Unit in men:
		b.side[u] = u.group
		var part: Dictionary = b.parts[u.group]
		part.mid += u.position / part.men
	for u: Unit in men:      # each man keeps his place in his own company, and each company its place beside the others
		var part: Dictionary = b.parts[u.group]
		b.stood[u] = Vector3(u.position.x - part.mid.x, 0, u.position.z - part.mid.z).limit_length(14.0)
		part.off = Vector3(part.mid.x - b.mid.x, 0, part.mid.z - b.mid.z)
	bodies[no] = b
	if not b.told:
		b.way = _route(team, b.mid, b.goal, men)
		_tell(b)
	b.near = b.way.is_empty() and b.mid.distance_to(b.goal) < NEAR
	_count(b, no)

# The captains took another way than the general would think: they say so once, and why. An AI general hears the same words.
func _tell(b: Dictionary) -> void:
	if b.way.is_empty() or b.has("why"):
		return
	b.why = shuns
	var names := []
	for u: Unit in b.men:
		if u.group not in names:
			names.append(u.group)
	game.command.news(b.team, "%s: going round, %s" % [" and ".join(names) if names.size() < 3 else "%d companies" % names.size(), b.why])

# Where they are all going, and where each company is: of those who still are. One company sent elsewhere on the way, or half of
# it dead, must not leave the rest walking to the middle of a line that is no longer theirs.
func _goals(b: Dictionary, men: Array) -> void:
	b.goal = Vector3.ZERO
	for part: Dictionary in b.parts.values():
		part.goal = Vector3.ZERO
		part.men = 0
	for u: Unit in men:
		var part: Dictionary = b.parts.get_or_add(b.side.get(u, u.group), {"goal": Vector3.ZERO, "men": 0, "mid": Vector3.ZERO, "off": Vector3.ZERO})
		part.goal += u.goal
		part.men += 1
		b.goal += u.goal / men.size()
	for part: Dictionary in b.parts.values():
		part.goal /= maxi(1, part.men)

# what the straight way would lead them into
var shuns := ""
func _reason(a: Vector3, z: Vector3, foes: Array, nav: AStarGrid2D) -> String:
	var n := maxi(1, ceili(a.distance_to(z) / CELL))
	var worst := 0.0
	var why := "the straight way is slower"
	for i in range(1, n + 1):
		var at := a.lerp(z, float(i) / n)
		if nav.is_point_solid(_cell(at, nav)):
			return "no way straight through"
		for f: Array in foes:
			var far := at.distance_to(f[0])
			var whom: String = game.PLURAL.get(f[3], f[3])
			var close: float = minf(f[1], 12.0) * 0.4 * (1.0 - far / 11.0) if far < 11.0 else 0.0
			var shot: float = minf(f[1], 12.0) * 0.06 if far < f[2] else 0.0
			if maxf(close, shot) > worst:
				worst = maxf(close, shot)
				why = "their %s stand in the way" % whom if close >= shot else "out of reach of their %s" % whom
	return why

# Where this man walks to now. They set off as they stand, all the same way at once, and only sort themselves
# into the new line when they are nearly there: sorting first looks like men who have not heard the order.
func next(u: Unit) -> Vector3:
	var b = bodies.get(u.heard)
	if b == null or b.near or not b.stood.has(u):
		return u.goal
	var part: Dictionary = b.parts[b.side[u]]
	if b.way:      # past a bend, or through a gap, they draw together
		return game.on_field(b.way[0] + (part.off + b.stood[u]).limit_length(14.0))
	return game.on_field(part.goal + b.stood[u])

func _count(b: Dictionary, no: int) -> void:
	var left := []
	var sum := Vector3.ZERO
	var going := []
	for u: Unit in b.men:
		if u.alive() and u.heard == no and u.order == "move" and u.state != "flee" and not game.care.rest.has(u) and not game.care.helps.has(u):
			going.append(u)
	if going:
		_goals(b, going)
	for u: Unit in going:
		sum += u.position
		left.append(u.position.distance_to(next(u)))
	if left.is_empty():
		b.men = []
		return
	left.sort()
	b.left = left[left.size() / 2]
	b.mid = sum / left.size()

# twice a second
func tick() -> void:
	for c: Dictionary in game.companies.values():
		var from := Vector3.ZERO
		var n := 0
		for u: Unit in c.men:
			if u.alive() and game.care.shot_at.get(u, -99.0) > game.clock - FIRE and game.care.shot_from.has(u):
				from += game.care.shot_from[u]
				n += 1
		c.shot_from = from / n if n else Vector3.INF
	for no: int in bodies.keys():
		var b: Dictionary = bodies[no]
		_count(b, no)
		if b.men.is_empty():
			bodies.erase(no)
			continue
		var after: Vector3 = b.way[1] if b.way.size() > 1 else b.goal
		var walk_left := []
		for u: Unit in b.men:
			# Men who have stopped to fight, or cannot walk, are left out: their distance would hold the body at a waypoint the walkers have passed.
			if u.alive() and u.heard == no and u.order == "move" and u.state in ["form", "march"] and not game.care.rest.has(u) and not game.care.helps.has(u):
				walk_left.append(u.position.distance_to(next(u)))
		walk_left.sort()
		var walk_med: float = walk_left[walk_left.size() / 2] if walk_left else b.left
		if b.way and (walk_med < 2.5 or b.left < 2.5 or b.mid.distance_to(b.way[0]) < 6.0 and b.mid.distance_to(after) < b.way[0].distance_to(after)):
			b.way.pop_front()
			_count(b, no)
		elif not b.told and b.way.is_empty() and not b.near and game.clock - b.asked > 4.0:      # the enemy has moved too; a way once chosen is kept
			b.asked = game.clock
			b.way = _route(b.team, b.mid, b.goal, b.men)
			_tell(b)
		if not b.near and b.way.is_empty() and b.mid.distance_to(b.goal) < NEAR:
			b.near = true
			_count(b, no)

# The places to pass on the way. Straight there, unless that leads past men who would cut them down or a long
# way under arrows and going round is clearly better.
func _route(team: int, a: Vector3, z: Vector3, men: Array) -> Array:
	if a.distance_to(z) < 8.0 or Siege.on:
		return []
	var foes := []
	for c: Dictionary in game.companies.values():
		if c.team == team or c.mid == Vector3.ZERO:
			continue
		var up := 0
		var bows := 0
		var reach := 0.0
		var kind := ""
		for u: Unit in c.men:
			if u.alive() and not u.safe and u.state != "flee" and game.command._seen(team, u):
				up += 1
				kind = u.kind
				if u.shoots():
					bows += 1
					reach = maxf(reach, u.reach())
		# those he is sent at, and those already on him, are not to be walked round
		if up and c.mid.distance_to(z) > 9.0 and c.mid.distance_to(a) > 9.0:
			foes.append([c.mid, up, reach if bows * 2 > up else 0.0, kind])
	if foes.is_empty():
		return []
	var w := ceili((World.half + 1.0) / CELL)
	var d := ceili((World.edge - 1.0) / CELL)
	var nav := AStarGrid2D.new()
	nav.region = Rect2i(-w, -d, w * 2 + 1, d * 2 + 1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var mounted: bool = men[0].mounted
	for x in range(-w, w + 1):
		for y in range(-d, d + 1):
			var at := Vector3(x * CELL, 0, y * CELL)
			if Land.rough and Land.shut(at.x, at.z, mounted):
				nav.set_point_solid(Vector2i(x, y))
				continue
			nav.set_point_weight_scale(Vector2i(x, y), _dread(at, foes) / maxf(0.3, Land.pace(at, mounted, team)))
	var from := _cell(a, nav)
	var to := _cell(z, nav)
	if nav.is_point_solid(from) or nav.is_point_solid(to):
		return []
	var path := nav.get_id_path(from, to)
	if path.size() < 4:
		return []
	var round_cost := 0.0
	var long := 0.0
	for i in range(1, path.size()):
		var bit := Vector2(path[i] - path[i - 1]).length() * CELL
		long += bit
		round_cost += bit * nav.get_point_weight_scale(path[i])
	if _straight_cost(a, z, nav) * 0.75 < round_cost or long > a.distance_to(z) * 1.9:
		return []
	shuns = _reason(a, z, foes, nav)
	# only the corners that matter
	var out := []
	var i := 0
	while i < path.size() - 1:
		var far := i + 1
		var cost := 0.0
		for j in range(i + 1, path.size()):
			cost += Vector2(path[j] - path[j - 1]).length() * CELL * nav.get_point_weight_scale(path[j])
			if _straight_cost(_place(path[i]), _place(path[j]), nav) <= cost * 1.12 + 0.5:
				far = j
		i = far
		if i < path.size() - 1 and _place(path[i]).distance_to(a) > 3.0 and _place(path[i]).distance_to(z) > 3.0:
			out.append(_place(path[i]))
	return out

static func _dread(at: Vector3, foes: Array) -> float:
	var much := 1.0
	for f: Array in foes:
		var far := at.distance_to(f[0])
		if far < 11.0:
			much += minf(f[1], 12.0) * 0.4 * (1.0 - far / 11.0)
		if far < f[2]:
			much += minf(f[1], 12.0) * 0.06
	return much

static func _straight_cost(a: Vector3, z: Vector3, nav: AStarGrid2D) -> float:
	var n := maxi(1, ceili(a.distance_to(z) / CELL))
	var sum := 0.0
	for i in range(1, n + 1):
		var c := _cell(a.lerp(z, float(i) / n), nav)
		sum += (30.0 if nav.is_point_solid(c) else nav.get_point_weight_scale(c)) * a.distance_to(z) / n
	return sum

static func _cell(at: Vector3, nav: AStarGrid2D) -> Vector2i:
	var r := nav.region
	return Vector2i(clampi(roundi(at.x / CELL), r.position.x, r.end.x - 1), clampi(roundi(at.z / CELL), r.position.y, r.end.y - 1))

static func _place(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL, 0, c.y * CELL)

# ---------------------------------------------------------------- one man's step
# The velocity he is after, and the way he looks while he does it.
func walk(u: Unit, fresh: float, delta: float) -> Vector3:
	var way := u.slide
	var pace: float = u.k.speed * fresh * (0.8 if u.mounted else 0.95)
	var b = bodies.get(u.heard)
	if b != null and b.men:
		# an eye on the others: those in front shorten their step, those behind lengthen it
		pace *= clampf(1.0 + (u.position.distance_to(next(u)) - b.left) * 0.12, 0.55, 1.3)
	var hurry := false
	var go := way.limit_length(1.0)
	var look := u.position + go
	if not u.mounted and way.length() > 0.4:
		var dir := way.normalized()
		var from: Vector3 = game.of[u].get("shot_from", Vector3.INF) if game.of.has(u) else Vector3.INF
		var e := u.target
		if e != null and e.alive() and u.position.distance_to(e.position) < 9.0 and (e.position - u.position).normalized().dot(dir) < 0.2:
			# nobody shows his back to a man that close
			look = e.position
			pace *= 0.85
		elif from != Vector3.INF:
			if u.shield_node != null:
				look = from      # the shield goes where the arrows come from, whichever way his feet go
				if (from - u.position).normalized().dot(dir) < -0.3:
					pace *= 0.85
				else:
					hurry = true
			else:
				hurry = true     # nothing to hide behind: run
		else:
			hurry = true
		# at the double while there is ground to cover, as long as they have the breath; closed ranks cannot run
		if hurry and u.stamina > 0.35 and b != null and u.position.distance_to(next(u)) > 2.5 and u.form not in Form.PLODS:
			# a wall is closed where it stands: they run there and close up over the last steps, unless arrows keep the shields together
			pace *= Form.does("wall", "double", 1.9) if u.form == "wall" and (from != Vector3.INF or u.position.distance_to(u.goal) < 5.0) else 1.9
			u.stamina = maxf(0.0, u.stamina - 0.012 * delta)
	u.face(look, delta, 4.0)
	return go * pace
