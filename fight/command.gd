class_name Command
extends Node
# Generals and their men: rules agreed before the battle, orders sent by runner
# during it, and what each general can see. team 0 is red, 1 is blue.

signal sent(team: int, order: Dictionary)
signal arrived(team: int, order: Dictionary, status: String, detail: String)

const DO := ["advance", "hold", "charge", "fall_back", "move", "guard", "feign", "skirmish", "rally", "relieve", "join", "withdraw"]

const GIVE := 9.0       # Fall back: each man gives this much ground toward his own side, then holds

const WINGS := ["left", "centre", "right"]

var game                    # fight.gd
var rules := [[], []]
var sent_count := 0         # orders are numbered; the newest one a man has heard stands
var runners: Array = []     # [arrives, team, order]
var _said := [["", 0.0], ["", 0.0]]      # do not shout the same thing twice at once
var heard := [[], []]       # recent news each side's general has had

static func ahead(team: int, z: float) -> float:
	return z if team == 0 else -z

static func across(team: int, x: float) -> float:
	return -x if team == 0 else x

static func wing_of(side: float) -> String:
	return "left" if side < -6.0 else ("right" if side > 6.0 else "centre")

func clear(team: int) -> void:
	rules[team] = []
	heard[team] = []
	rallied.clear()
	runners = runners.filter(func(r: Array) -> bool: return r[1] != team)

func learn(team: int, raw: Variant) -> void:
	rules[team] = []
	if typeof(raw) != TYPE_ARRAY:
		return
	for r in raw.slice(0, Room.MOST_ENTRIES):
		if typeof(r) == TYPE_DICTIONARY and r.get("do") in DO:
			var when = r.get("when", {})
			var o := clean(r)
			o.when = when if typeof(when) == TYPE_DICTIONARY else {}
			o.done = false
			rules[team].append(o)

static func _list(who: Variant) -> Array:
	return who if typeof(who) == TYPE_ARRAY else [str(who)]

func listens(u: Unit, who: Array) -> bool:
	for w in who:
		# a wing is a place in the line; no group's name can stand in for it
		if w == "all" or (u.wing == w if w in WINGS else (u.group == w or u.kind == w or w == "#%d" % u.number)):
			return true
	return false

# one order as the men will hear it, from a rule, an agent or a file
static func clean(r: Dictionary) -> Dictionary:
	return {"who": _list(r.get("who", "all")), "do": str(r.get("do", "")), "target": str(r.get("target", "")), "wing": str(r.get("wing", "")) if r.get("wing") in WINGS else "", "when": r.when if typeof(r.get("when")) == TYPE_DICTIONARY else {}, "say": str(r.get("say", "")).left(240), "why": str(r.get("why", "")).left(Room.WHY_LIMIT),
		"form": str(r.get("form", "")) if r.get("form") in Form.NAMES else "", "then": "charge" if r.get("then") == "charge" else "",
		"turn": deg_to_rad(float(r.turn)) if r.get("turn") != null else INF, "width": float(r.get("width", 0.0)), "via": _places_told(r.get("via")), "keep": r.get("keep") == true, "stand": r.get("stand") == true,
		"aimed": r.get("do") == "charge" and r.get("side") != null and r.get("ahead") != null, "prey": "",
		# x is to the general's right, y is past the middle of the field
		"spot": Vector2(clampf(float(r.get("side", 0.0)), -World.half - 2.0, World.half + 2.0), clampf(float(r.get("ahead", -8.0)), -World.edge + 2.0, World.edge - 2.0))}

static func _places_told(raw: Variant) -> Array:
	var out := []
	for p in raw if typeof(raw) == TYPE_ARRAY else []:
		if typeof(p) == TYPE_ARRAY and p.size() == 2 and out.size() < 4:
			out.append(Vector2(clampf(float(p[0]), -World.half - 2.0, World.half + 2.0), clampf(float(p[1]), -World.edge + 2.0, World.edge - 2.0)))
	return out

# a runner takes longer to men who are further from the middle of the army
func _ride(team: int, who: Array) -> float:
	var middle := Vector3.ZERO
	var there := Vector3.ZERO
	var n := 0
	var m := 0
	for u: Unit in game.men:
		if u.team == team and u.alive():
			middle += u.position
			n += 1
			if listens(u, who):
				there += u.position
				m += 1
	if m == 0:
		return 0.7
	var takes := clampf(0.7 + (middle / n).distance_to(there / m) * 0.06, 0.7, 2.5)
	for u: Unit in game.men:
		if u.team == team and u.kind == "drummer" and u.alive() and u.state != "flee" and u.position.distance_to(there / m) < 14.0:
			return takes * 0.55      # the drum says it before the runner does
	return takes

# an order for later: the captains keep it and act when its moment comes
func keep(team: int, o: Dictionary) -> void:
	# a new word to the same men replaces what they were keeping
	rules[team] = rules[team].filter(func(r: Dictionary) -> bool: return r.done or not r.get("kept", false) or r.who != o.who)
	o.done = false
	o.kept = true
	rules[team].append(o)

# What he says now comes before what the plan had for them, at the start or later: spearmen told to hold at 3 seconds left the
# line at 20 because the plan still said "attack when they are within 12 m". Only what he told them to keep during the battle stays.
func _overrule(team: int, o: Dictionary) -> void:
	for r: Dictionary in rules[team]:
		if r.done or r.get("kept", false) or not r.when.is_empty() and o.do in ["join", "withdraw"]:
			continue
		var left := []
		var freed := []
		for c: Dictionary in game.companies.values():
			if c.team == team and c.men.any(func(u: Unit) -> bool: return listens(u, r.who)):
				(freed if c.men.any(func(u: Unit) -> bool: return listens(u, o.who)) else left).append(c.name)
		if freed.is_empty() and not left.is_empty():
			continue      # nobody it was for has a new order: it stands as it was written
		if not r.when.is_empty():
			news(team, "%s: your order replaces what the plan had for later (%s)" % [", ".join(freed), str(r.do).replace("_", " ")])
		if left.is_empty():
			r.done = true
		else:
			r.who = left

func send(team: int, o: Dictionary) -> void:
	if o.do not in DO:
		return
	if not o.has("done") and o.do not in ["rally", "relieve"]:
		_overrule(team, o)
	sent_count += 1
	o = o.duplicate()
	o.no = sent_count
	runners.append([game.clock + _ride(team, o.who), team, o])
	sent.emit(team, o)
	if o.say.strip_edges() != "" and not (o.say == _said[team][0] and game.clock - _said[team][1] < 4.0):
		_said[team] = [o.say, game.clock]
		game.hud.say(team, game.armies[team].name, o.say, "order")

# ---------------------------------------------------------------- the runner arrives
# the two companies walk through each other: the fresh one takes the tired one's place and work
func _relieve(team: int, o: Dictionary) -> void:
	var fresh: Array[Unit] = []
	var tired: Array[Unit] = []
	for u: Unit in game.men:
		if u.team != team or not u.alive() or u.state == "flee":
			continue
		if listens(u, [o.target]):
			fresh.append(u)
		elif listens(u, o.who):
			tired.append(u)
	if fresh.is_empty() or tired.is_empty():
		news(team, "relieve: there is nobody to change places")
		arrived.emit(team, o, "lapsed", "nobody to change places")
		return
	var to := Vector3.ZERO
	var from := Vector3.ZERO
	for u in tired:
		to += u.position / tired.size()
	for u in fresh:
		from += u.position / fresh.size()
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	var work := tired[0].order if tired[0].order in ["advance", "charge", "hold", "skirmish"] else "hold"      # a place to fall back to, or somebody to guard, was the tired men's own
	var heard_n := 0
	var stale_n := 0
	for u in fresh + tired:
		var coming := u in fresh
		if u.heard > o.no:
			stale_n += 1
			continue
		heard_n += 1
		u.heard = o.no
		u.hunt = ""
		u.prey = ""
		u.feign_until = 0.0
		if not coming or work == "hold" or (work == "skirmish" and not u.shoots()):
			u.hold_here()
		else:
			u.order = work
			u.form_until = 0.0
			u.told_ground = Vector3.INF
		var goal: Vector3 = game.on_field(u.position + (way if coming else -way))
		game.tricks.shift[u] = [goal, game.clock + way.length() / u.k.speed * 1.6 + 2.0, true]      # then he holds the place he walked to
		u.lane = goal
	if heard_n == 0 and stale_n > 0:
		arrived.emit(team, o, "stale", "newer order stands")
	else:
		arrived.emit(team, o, "ok", "")

# two companies become one: those told go over to the other, and answer to its name from now on
func _join(team: int, o: Dictionary) -> void:
	var into: Dictionary = game.companies.get("%d:%s" % [team, o.target], {})
	for i in 8:      # those they were to join may have joined others while the rider was on his way
		if not into.has("joined"):
			break
		into = game.companies.get("%d:%s" % [team, into.joined], {})
		o.target = into.get("name", o.target)
	var live := func(u: Unit) -> bool: return u.alive() and not u.safe and u.state != "flee"
	var home: Array = into.men.filter(live) if into else []
	var come: Array[Unit] = []
	for u: Unit in game.men:
		if u.team == team and live.call(u) and listens(u, o.who) and u.group != o.target and u.heard <= o.no:
			come.append(u)
	if home.is_empty() or come.is_empty():
		arrived.emit(team, o, "lapsed", "nobody to join")
		return
	var at := Vector3.ZERO
	var busy := false
	for u: Unit in home:
		at += u.position / home.size()
		busy = busy or u.foes > 0
	for u in come:
		var old: Dictionary = game.of[u]
		old.men.erase(u)
		if not old.men.any(func(m: Unit) -> bool: return m.alive()):
			old.broken = true      # nobody broke: it is only a name now
			old.joined = into.name
		u.group = into.name
		u.wing = home[0].wing
		into.men.append(u)
		game.of[u] = into
	into.broken = false
	arrived.emit(team, o, "ok", "")
	# they fall in together; a company with its hands full stays as it is and the others come up to it
	var go := clean({"who": o.who if busy else [into.name], "do": "move", "side": across(team, at.x), "ahead": ahead(team, at.z), "form": home[0].form})
	go.no = o.no
	if busy:
		go.who = come.map(func(u: Unit) -> String: return "#%d" % u.number)
	_arrive(team, go, true)

func _arrive(team: int, o: Dictionary, quietly := false) -> void:
	if o.do == "relieve":
		_relieve(team, o)
		return
	if o.do == "join":
		_join(team, o)
		return
	if o.do == "withdraw":
		game.lull.call_back(team)
		arrived.emit(team, o, "ok", "")
		return
	# an attack on those who stand at a place: which company of theirs that is, is settled when the men hear it
	var prey: String = _prey(team, o) if o.do == "charge" and o.get("aimed", false) and o.get("prey", "") == "" else str(o.get("prey", ""))
	var stale := 0
	var fleeing := 0
	var told := {}          # company -> the men of it who are meant
	for u: Unit in game.men:
		if u.team == team and u.alive() and not u.safe and listens(u, o.who):
			if o.do == "rally":
				continue
			if u.heard > o.no:
				stale += 1      # a later order overtook this one on the way
				continue
			u.heard = o.no
			# Skirmish is shoot and keep away. A man who cannot shoot stands where he is.
			# A Hold given in the battle is this ground. How they stand before it begins only says where they wait.
			# Opening Hold can still arrive after a second, once the runner is late: that is placement, not a live Hold.
			var stood: bool = (o.do == "skirmish" and not u.shoots()) or (o.do == "hold" and _firm(o) and not opening(o))
			if stood:
				u.hold_here()
			else:
				u.order = o.do
			u.hunt = o.target if o.do == "charge" and prey == "" else ""
			u.prey = prey if o.do == "charge" else ""
			u.hunt_wing = o.wing if o.do == "charge" else ""
			u.charge_of = o.target if o.do == "guard" else ""
			u.feign_until = 0.0
			u.step = Vector3.INF
			u.post = Vector3.INF
			if not stood:
				u.told_ground = u.position if _firm(o) else Vector3.INF
			if o.do == "fall_back":
				u.goal = game.on_field(u.position + Vector3(0, 0, -ahead(team, GIVE)))
				if game.of.has(u):
					var c: Dictionary = game.of[u]
					if int(c.get("fall_no", -1)) != int(o.no):
						c.fall_from = {}
						c.erase("fall_gained")
						c.erase("fall_mean")
						c.fall_no = o.no
					c.fall_order = o
					var from: Dictionary = c.fall_from
					from[u] = ahead(team, u.position.z)
					c.fall_from = from
			if not stood and not o.keep and (o.do != "move" or o.turn == INF):
				u.watch = Vector3.ZERO
			if u.state == "flee":
				fleeing += 1
				continue
			told.get_or_add(u.group, [] as Array[Unit]).append(u)
	if o.do == "rally":
		_rally(team, o.who, o)
		return
	var all := Vector3.ZERO
	var n := 0
	for g in told:
		for u: Unit in told[g]:
			all += u.position
			n += 1
	if n == 0:
		if stale:
			news(team, "%s for %s came too late; your newer order stands" % [o.do, ", ".join(o.who)])
			arrived.emit(team, o, "stale", "newer order stands")
		elif fleeing:
			arrived.emit(team, o, "lapsed", "men are fleeing")
		else:
			arrived.emit(team, o, "lapsed", "nobody left to hear it")
		return
	if not quietly:
		arrived.emit(team, o, "ok", "")
	# a newer word ends what they were to do at the end of their walk
	# for these companies: the others keep theirs
	if not o.who.all(func(w: Variant) -> bool: return str(w).begins_with("#")):
		for r: Dictionary in rules[team]:
			if r.get("after", false):
				r.who = r.who.filter(func(w: Variant) -> bool: return not told.has(w))
		rules[team] = rules[team].filter(func(r: Dictionary) -> bool: return not r.who.is_empty())
	if o.do == "move" and o.then == "charge":
		var next := clean({"who": told.keys(), "do": "charge", "target": o.target, "wing": o.wing, "when": {"arrived": true}})
		next.prey = prey
		keep(team, next)
		next.after = true
	all /= n
	if o.do == "charge" and prey != "" and _way_to(team, o, prey, told, all):
		return
	o = March.sense(game, team, o, told, all)
	if o.do == "move" and o.turn != INF:
		var spots := places(team, o, told, all)
		for u: Unit in spots:
			u.form = spots[u][2]
			u.depth = spots[u][1]
			u.goal = game.on_field(spots[u][0])
			if u.told_ground != Vector3.INF:
				u.told_ground = u.goal
			u.form_until = 0.0
			u.lane = u.goal
			u.watch = spots[u][4] if spots[u].size() > 4 else facing(team, o.turn)
			u.wide = spots[u][3] if spots[u].size() > 3 else 0.0
		for g in told:
			var laid: Array[Unit] = told[g]
			if laid.is_empty() or not spots.has(laid[0]):
				continue
			var look: Vector3 = spots[laid[0]][4] if spots[laid[0]].size() > 4 else facing(team, o.turn)
			game.companies["%d:%s" % [team, g]].drawn = look
		game.march.start(team, o.no, spots.keys(), o.via.map(func(p: Vector2) -> Vector3: return Vector3(across(team, p.x), 0, ahead(team, p.y))))
		return
	var right := across(team, 1.0)      # +1 or -1: which way his right is
	for g in told:
		var men: Array[Unit] = told[g]
		var middle := Vector3.ZERO
		for u in men:
			middle += u.position
		middle /= men.size()
		if o.do == "feign":
			for u in men:
				u.feign_until = game.clock + u.vary(5.0, 6.5)
			continue
		if o.do == "guard":
			for u in men:
				u.goal = u.position - game.centre(team, o.target)
			continue
		if o.form:
			var places := Form.assign(men, o.form, right)
			var mean := 0.0
			for u in men:
				mean += places[u].y / men.size()
			var far := 0.0
			for u in men:
				var p: Vector2 = places[u]
				u.form = o.form
				u.depth = p.y - mean
				u.goal = game.on_field(middle + Vector3(p.x * right, 0, ahead(team, -u.depth)))
				if u.told_ground != Vector3.INF:
					u.told_ground = u.goal
				far = maxf(far, u.position.distance_to(u.goal) / u.k.speed)
			for u in men:
				if o.form in Form.CLOSED:      # a closed line has a front
					u.watch = facing(team, 0.0)
				u.form_until = game.clock + minf(9.0, far * 1.25 + 0.4)
				u.lane = u.goal
			game.companies["%d:%s" % [team, g]].drawn = facing(team, 0.0)

# Only the unconditional deployment rule is placement, unless it says to stand there. A live order can arrive during the countdown.
static func opening(o: Dictionary) -> bool:
	return o.has("done") and not o.get("kept", false) and o.when.is_empty() and not o.get("stand", false)

# Does he mean this very ground? A Hold given in the battle, or a line drawn for them to stand on. How they stand before it
# begins only says where they wait.
func _firm(o: Dictionary) -> bool:
	# Preserve existing deployment anchors. Live orders never depend on runner time.
	if opening(o) and game.battle_time() <= 1.0:
		return false
	return o.get("by", "") != "captain" and (o.do == "hold" or o.do == "move" and (o.width > 0.0 or o.get("stand", false)) and o.then == "")

static func _front_of(men: Array[Unit], team: int) -> Vector3:
	return men[0].watch if men[0].watch != Vector3.ZERO else facing(team, 0.0)

# how wide they stand now, from one end to the other; 0 when they are at blows and stand anyhow
static func _breadth(men: Array[Unit], look: Vector3) -> float:
	var side := look.rotated(Vector3.UP, -PI / 2)
	var lo := INF
	var hi := -INF
	for u in men:
		if u.foes > 0:
			return 0.0
		lo = minf(lo, u.position.dot(side))
		hi = maxf(hi, u.position.dot(side))
	return maxf(2.0, hi - lo) if men.size() > 1 else 0.0

# the company of theirs with a man nearest that place, of the kind he named if there is one about
func _prey(team: int, o: Dictionary) -> String:
	var at := Vector3(across(team, o.spot.x), 0, ahead(team, o.spot.y))
	var best := 25.0
	var out := ""
	for u: Unit in game.men:
		if u.team != team and u.alive() and not u.safe and u.state != "flee" and _seen(team, u):
			var far := Vector2(u.position.x - at.x, u.position.z - at.z).length() + (10.0 if o.target != "" and u.kind != o.target else 0.0)
			if far < best:
				best = far
				out = u.group
	return out

# How they get at them: by the way the general drew, or by one the captains choose if straight there is a bad idea. They walk
# it as one body and charge at the end of it. False: there is nothing to go round, so they go straight at them.
func _way_to(team: int, o: Dictionary, prey: String, told: Dictionary, all: Vector3) -> bool:
	var places: Array = o.via.duplicate()
	var who: Array = o.who
	if places.is_empty():
		# only those with ground to cover and nobody at their throats: men in a fight who turn away to walk round are cut down
		# from behind, and a bowman shoots over what is in the way
		var men := []
		who = []
		var there: Vector3 = game.companies["%d:%s" % [1 - team, prey]].mid
		all = Vector3.ZERO
		for g in told:
			var c: Array = told[g]
			var mid := Vector3.ZERO
			for u: Unit in c:
				mid += u.position / c.size()
			if c.any(func(u: Unit) -> bool: return u.shoots() or u.foes > 0 or u.target != null and u.target.alive() and u.position.distance_to(u.target.position) < 9.0) or mid.distance_to(there) < 15.0:
				continue
			who.append(g)
			men.append_array(c)
		if men.is_empty():
			return false
		for u: Unit in men:
			all += u.position / men.size()
		places = game.march._route(team, all, game.companies["%d:%s" % [1 - team, prey]].mid, men).map(func(p: Vector3) -> Vector2: return Vector2(across(team, p.x), ahead(team, p.z)))
		if places.is_empty():
			return false
		news(team, "%s: going round, %s" % [" and ".join(who) if who.size() < 3 else "%d companies" % who.size(), game.march.shuns])
	var last: Vector2 = places.pop_back()
	var go := clean({"who": who, "do": "move", "side": last.x, "ahead": last.y, "then": "charge"})
	go.via = places
	go.prey = prey
	go.no = o.no
	_arrive(team, go, true)
	return true

# the way a line looks when it is turned: 0 straight at the enemy's side, plus to the general's right
static func facing(team: int, turn: float) -> Vector3:
	return Vector3(across(team, sin(turn)), 0, ahead(team, cos(turn)))

# Where each man goes when a line is drawn at an angle: man -> [place, how deep he stands, shape]. The commander's
# preview asks this too, so what he is shown is what they do. One company takes the width as drawn;
# several share it: those side by side divide it by their numbers, those behind stand behind at full width.
# With no width they keep their places beside each other and wheel together.
static func places(team: int, o: Dictionary, told: Dictionary, all: Vector3) -> Dictionary:
	var out := {}
	var front := facing(team, o.turn)
	var along := facing(team, o.turn + PI / 2)
	var to := Vector3(across(team, o.spot.x), 0, ahead(team, o.spot.y))
	if told.size() > 1 and o.width > 0.0:
		if o.get("rough", false):      # horse rides at the side it is on already, not behind the foot
			var foot := {}
			var ends := [o.width / 2.0 + 3.0, o.width / 2.0 + 3.0]
			for g in told:
				if March.behind(told[g][0]) != 1:
					foot[g] = told[g]
					continue
				var men: Array[Unit] = told[g]
				var off := 0.0
				for u in men:
					off += (u.position - all).dot(along) / men.size()
				var right := 1 if off >= 0.0 else 0
				var spots := Form.assign(men, men[0].form if men[0].form else "line", across(team, 1.0), 0.0, along)
				var half := 0.0
				for u in men:
					half = maxf(half, absf(spots[u].x))
				var at: float = (ends[right] + half) * (1.0 if right else -1.0)
				ends[right] += half * 2.0 + 2.5
				for u in men:
					out[u] = [to + along * (at + spots[u].x) - front * (spots[u].y + 1.0), spots[u].y, men[0].form if men[0].form else "line"]
			if foot.is_empty():
				return out
			told = foot
		var rows := _rows(team, told, o.get("rough", false))
		var back := 0.0
		for row: Array in rows:
			var strong := 0
			for c: Dictionary in row:
				strong += c.men.size()
			var left: float = -o.width / 2.0
			var deepest := 0.0
			for c: Dictionary in row:
				var men: Array[Unit] = c.men
				var share: float = o.width * men.size() / strong
				var form: String = o.form if o.form else (men[0].form if men[0].form else "line")
				var spots := Form.assign(men, form, across(team, 1.0), maxf(2.0, share - (0.8 if row.size() > 1 else 0.0)), along)
				var near := INF
				for u in men:
					near = minf(near, spots[u].y)
				for u in men:
					var p: Vector2 = spots[u]
					deepest = maxf(deepest, p.y - near)
					out[u] = [to + along * (left + share / 2.0 + p.x) - front * (back + p.y - near), back + p.y - near, form, share]
				left += share
			back += deepest + 1.3
		# the middle of them all stands on the line that was drawn
		var half := (back - 1.3) / 2.0
		for g in told:
			for u: Unit in told[g]:
				out[u][0] += front * half
				out[u][1] -= half
		return out
	for g in told:
		var men: Array[Unit] = told[g]
		var middle := Vector3.ZERO
		for u in men:
			middle += u.position / men.size()
		var at := to
		var look := front
		var run := along
		var wide: float = o.width
		if o.keep:      # as they stand: the width they have, and their own front unless he names one
			if o.get("own_front", false):
				look = _front_of(men, team)
				run = look.rotated(Vector3.UP, -PI / 2)
			if wide <= 0.0:
				wide = men[0].wide if men[0].wide > 0.0 else _breadth(men, _front_of(men, team))
		if o.get("own_front", false):
			at += Vector3(middle.x - all.x, 0, middle.z - all.z)
		elif told.size() > 1:
			var stood: Vector3 = men[0].watch if men[0].watch != Vector3.ZERO else facing(team, 0.0)
			at += Vector3(middle.x - all.x, 0, middle.z - all.z).rotated(Vector3.UP, stood.signed_angle_to(front, Vector3.UP))
		var form: String = o.form if o.form else (men[0].form if men[0].form else "line")
		var spots := Form.assign(men, form, across(team, 1.0), wide, run)
		var mean := 0.0
		for u in men:
			mean += spots[u].y / men.size()
		for u in men:
			var p: Vector2 = spots[u]
			out[u] = [at + run * p.x - look * (p.y - mean), p.y - mean, form, wide, look]
	return out

# companies told together, front row first and left to right, by how they stand now: two that cover the
# same ground are one behind the other
static func _rows(team: int, told: Dictionary, rough := false) -> Array:
	var first: Unit = told[told.keys()[0]][0]
	var look: Vector3 = first.watch if first.watch != Vector3.ZERO else facing(team, 0.0)
	var side := look.rotated(Vector3.UP, -PI / 2)
	var all := []
	for g in told:
		var c := {"men": told[g], "name": str(g), "deep": 0.0, "from": INF, "till": -INF, "role": 0}
		if rough:      # the captains choose: shields in front, bows at the back
			c.role = March.behind(told[g][0]) * 10 + int(Form.FRONT.get(told[g][0].kind, 2))
		for u: Unit in c.men:
			c.deep -= u.position.dot(look) / c.men.size()
			c.from = minf(c.from, u.position.dot(side))
			c.till = maxf(c.till, u.position.dot(side))
		all.append(c)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.role < b.role if a.role != b.role else (a.deep < b.deep or a.deep == b.deep and a.name < b.name))
	var rows := []
	for c: Dictionary in all:
		var joins: bool = not rows.is_empty() and rows[-1].all(func(o: Dictionary) -> bool:
			return minf(c.till, o.till) - maxf(c.from, o.from) < 0.4 * minf(c.till - c.from, o.till - o.from))
		if joins:
			rows[-1].append(c)
		else:
			rows.append([c])
	for row: Array in rows:
		row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from < b.from or a.from == b.from and a.name < b.name)
	return rows

# once a battle for each man: the captain stands in front of the runaways
var rallied := {}
func _rally(team: int, who: Array, o := {}) -> void:
	var back := 0
	var names := {}
	for u: Unit in game.men:
		if u.team != team or not listens(u, who) or not u.alive() or rallied.has(u):
			continue
		if u.state not in ["flee", "waver"]:
			continue
		names[u.group] = true
		rallied[u] = true
		u.morale += 0.3 if game.banner_near(u, 14.0) else 0.18
		if u.state in ["flee", "waver"] and u.due("rally", 0.45 + u.nerve * 0.4 + (0.2 if game.banner_near(u, 14.0) else 0.0)):
			u.state = "waver"
			u.morale = maxf(u.morale, 0.62)
			u.timer = 1.2
			u.order = "hold"
			back += 1
	var freed: int = game.accord.rescue(team, who)       # and whoever a friend has got to
	news(team, "rally: %d turned back, %d freed" % [back, freed] if names or freed else "rally: nobody here to call back")
	if names or freed:
		arrived.emit(team, o, "ok", "%d turned back, %d freed" % [back, freed])
	else:
		arrived.emit(team, o, "lapsed", "nobody to call back")

func news(team: int, words: String) -> void:
	heard[team].append("%ds: %s" % [int(game.battle_time()), words])
	heard[team] = heard[team].slice(-10)

func tick() -> void:
	var due := runners.filter(func(r: Array) -> bool: return game.clock >= r[0])
	runners = runners.filter(func(r: Array) -> bool: return game.clock < r[0])
	due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[2].no < b[2].no)
	for r in due:
		_arrive(r[1], r[2])
	for team in 2:
		if game.lull.back[team]:
			continue
		for rule in rules[team]:
			if not rule.done and _now(team, rule):
				rule.done = true
				send(team, rule)
				if game.battle_time() > 1.0:
					news(team, "your rule acts: %s %s" % [", ".join(rule.who), rule.do])

func _now(team: int, rule: Dictionary) -> bool:
	var when: Dictionary = rule.when
	if when.has("time") and game.battle_time() < float(when.time):
		return false
	if when.has("arrived"):
		# nobody the order is for is still on the way to where he was last sent
		for u: Unit in game.men:
			if u.team == team and u.alive() and u.state != "flee" and u.order == "move" and not game.care.rest.has(u) and not game.care.helps.has(u) and listens(u, rule.who):      # one hurt man at rest does not keep the others waiting
				return false
		for r in runners:
			if r[1] == team and r[2].do == "move" and game.men.any(func(u: Unit) -> bool: return u.team == team and u.alive() and listens(u, r[2].who) and listens(u, rule.who)):
				return false
	if when.has("losses"):
		var up: int = game.standing(team)
		if 1.0 - float(up) / maxf(game.armies[team].men, 1) < float(when.losses):
			return false
	if when.has("way_open") and not game.siege.way_in():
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
		if u.team != team and u.alive() and not u.safe and _seen(team, u):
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
			coming.append("%s: %s" % [", ".join(r[2].who), r[2].do])
	var killers := {}
	for key: String in game.combat.tally:
		if key.begins_with(str(1 - team)) and game.combat.tally[key][1] > 0:
			var what := key.substr(2).trim_suffix(" charge")
			killers[what] = killers.get(what, 0) + game.combat.tally[key][1]
	return {"prisoners": game.accord.counts(team), "your_dead_by": killers, "time": int(game.battle_time()), "on_the_way": coming, "own": own, "enemy": enemy, "works": Works.told(team), "news": heard[team]}

# what a general can know of: not far off, and closer still among trees
func _seen(team: int, foe: Unit) -> bool:
	var far := 12.0 if foe.hidden else 50.0
	return game.grid.any_within(team, foe.position, far)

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
	var form := ""
	for u: Unit in c.men:
		kinds[u.kind] = kinds.get(u.kind, 0) + (1 if u.alive() else 0)
		wings[u.wing] = wings.get(u.wing, 0) + 1
		if not u.alive() or u.safe:
			continue
		if u.state == "flee" and not u.feigning():
			running += 1
			continue
		up += 1
		order = u.order
		form = u.form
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
	if up > 0 and c.shaken > game.clock:
		mood = c.why
	elif mood == "steady" and FightNerve.outnumbered(c, up):
		mood = "outnumbered"
	return {"name": c.name, "wing": most, "kinds": kinds, "men": up, "of": c.men.size(), "running": running, "mood": mood,
		"breath": "spent" if wind < 0.35 else ("tired" if wind < 0.65 else "fresh"), "order": order if order else "own judgement", "form": form if form else "as placed",
		"hurt_resting": game.care.resting(team, c.name), "fighting": busy > up * 0.3, "ahead": roundi(ahead(team, at.z / n)), "side": roundi(across(team, at.x / n))}
