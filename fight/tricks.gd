class_name Tricks
extends Node3D
# What the particular soldiers can do: nets, drums, officers, fire, and changing tired men for fresh ones. Everything that matters happens
# in the battle's own ticks; only the flames flicker by the wall clock.

const BIG := ["shield", "heavy_spear", "spearman"]     # carries a shield that can hold up a roof
const POINTS := ["pike", "spearman"]
const FIRE_R := 1.8

var game                    # fight.gd
var combat: Combat
var fx: Fx

var netted := {}            # man -> [free at, the net on him]
var stuck := {}             # man -> [thrown away at, the spear in his shield]
var shift := {}             # man -> [where he is changing places to, give up at]
var beat := {}              # man -> marching to a drum until
var fought := {}            # berserker -> seconds of fighting not yet paid for
var spent := {}             # berserker -> worn out until
var reform := {}            # man -> [form, restore at, heard] when fire scatters ranks
var fires: Array = []       # [at, out at, thrower, flames]

# ---------------------------------------------------------------- what others ask
# broken ground spoils a hedge of points
static func rough_at(at: Vector3) -> bool:
	if World.wood(at.x, at.z) > 0.3 or World.water(at.x, at.z) > 0.05:
		return true
	return absf(World.ground(at.x + 1.5, at.z) - World.ground(at.x - 1.5, at.z)) > 0.6 \
		or absf(World.ground(at.x, at.z + 1.5) - World.ground(at.x, at.z - 1.5)) > 0.6

# a spearman or pikeman in a hedge that still has its ground
func hedge(u: Unit) -> bool:
	return u.form == "hedge" and u.kind in POINTS and u.state not in ["flee", "down", "waver"] and not rough_at(u.position)

func rage(u: Unit) -> float:
	return clampf(1.0 - u.hp / u.k.hp, 0.0, 1.0) if u.kind == "berserker" else 0.0

# how much of his shield is left to him
func shield(u: Unit) -> float:
	return 0.3 if stuck.has(u) else 1.0

# the most taste() can take off a man's distance, so the search does not pass him by
func favour(u: Unit) -> float:
	if u.kind == "netman":
		return 6.0
	return 4.0 if u.kind == "firepot" else (0.0 if netted.is_empty() else 2.0)

# added to the distance when a man picks whom to go for: less is more wanted
func taste(u: Unit, o: Unit) -> float:
	var v := 0.0
	if netted.has(o):
		v -= 6.0 if u.kind == "netman" else 2.0
	match u.kind:
		"firepot":
			if o.form in Form.TIGHT:
				v -= 4.0
	return v

# ---------------------------------------------------------------- minds
# a berserker's nerve does not work like other men's
func temper(u: Unit) -> void:
	if u.kind == "berserker":
		u.morale = maxf(u.morale, 0.65)

# nothing he can decide
func held(u: Unit) -> bool:
	return netted.has(u)

# True if this has settled what he does
func decide(u: Unit, e: Unit, d: float) -> bool:
	if u.state == "flee" or u.feigning():
		return false
	var burning := _fire_at(u.position, 0.2)
	if burning.size():
		var out: Vector3 = u.position - burning[0]
		out.y = 0.0
		if out.length() < 0.1:
			out = Vector3(0, 0, -1.0 if u.team == 0 else 1.0)
		u.slide = out.normalized() * 2.0
		u.state = "form"
		return true
	if shift.has(u):
		var way: Vector3 = shift[u][0] - u.position
		way.y = 0.0
		if game.clock < shift[u][1] and way.length() > 0.4:
			u.slide = way
			u.state = "form"
			return true
		var stood: bool = shift[u].size() > 2 and shift[u][2]
		shift.erase(u)
		u.slide = Vector3.ZERO
		u.lane = u.position
		if stood and u.order == "hold":
			u.hold_here()
	# a rider stopped among more foes than friends wheels out away from them to come again; among bowmen he stays and cuts them down
	if u.mounted and not e.shoots() and u.foes >= 3 and u.foes > u.allies and u.order not in ["hold", "guard"] and u.state in ["duel", "wait", "march"]:
		var out := _wheel_out(u)
		shift[u] = [out, game.clock + 4.0]
		u.slide = out - u.position
		u.state = "form"
		return true
	match u.kind:
		"heavy_spear":
			if u.move == "throw":
				u.state = "shoot"
				return true
			if u.shots > 0 and u.move == "" and u.cooldown <= 0.0 and d > 3.2 and d < 12.0 and u.order != "fall_back" and u.form != "roof" and _clear(u, e, 6.0, 2.4):
				return _hurl(u, 1.0)
		"netman":
			if u.move == "throw":
				u.state = "shoot"
				return true
			if u.shots > 0 and u.move == "" and u.cooldown <= 0.0 and d > 1.2 and d < 5.5 and e.state != "down" and not netted.has(e):
				return _hurl(u, 0.6)
		"drummer", "standard":
			return _rear(u, e, d)
		"surgeon", "carpenter":
			return game.care.serve(u, e, d)
		"ballista":
			if u.order == "move" and u.position.distance_to(u.goal) > 1.0:
				return false
			if d < 6.0:
				u.state = "hold"        # nothing the crew can do
			elif d <= u.k.range:
				u.state = "shoot"
			else:
				u.state = "hold" if u.order in ["hold", "guard"] else "march"
			u.slide = Vector3.ZERO
			return true
	return false

func _hurl(u: Unit, rest: float) -> bool:
	u.fx = fx
	u.target.fx = fx
	combat._loose(u, u.target)
	u.cooldown = rest
	u.state = "shoot"
	return true

# pick an exit away from nearby enemies instead of blindly wheeling back through them
func _wheel_out(u: Unit) -> Vector3:
	var push := Vector3.ZERO
	for i: int in game.grid.near(u.position, 6.0, 1 - u.team):
		var o: Unit = game.men[i]
		if o.alive() and o.state != "flee":
			var off := u.position - o.position
			off.y = 0.0
			var len := off.length()
			if len > 0.01:
				push += off / (len * len)
	var home := Vector3(0, 0, -1.0 if u.team == 0 else 1.0)
	var away := push.normalized() if push.length() > 0.05 else home
	var best: Vector3 = game.on_field(u.position + away * 13.0)
	var best_score := 1e9
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
		var dir: Vector3 = away.rotated(Vector3.UP, turn)
		var spot: Vector3 = game.on_field(u.position + dir * 13.0)
		if spot.distance_to(u.position) < 4.0:
			continue
		var mid: Vector3 = u.position + dir * 4.0
		if Land.rough and Land.shut(mid.x, mid.z, true, u.team):
			continue
		var foes := 0
		for i: int in game.grid.near(mid, 3.5, 1 - u.team):
			var o: Unit = game.men[i]
			if o.alive() and o.state != "flee" and o.position.distance_squared_to(mid) < 12.25:
				foes += 1
		var score := foes * 2.0 + absf(turn) * 0.4 - dir.dot(home) * 0.15
		if score < best_score:
			best_score = score
			best = spot
	return best

# nobody of his own in the line between skip and far metres ahead
func _clear(u: Unit, e: Unit, far: float, skip := 1.2) -> bool:
	var dir := e.position - u.position
	dir.y = 0.0
	var d := dir.length()
	dir /= maxf(d, 0.01)
	for i: int in game.grid.near(u.position, far, u.team):
		var o: Unit = game.men[i]
		if o != u and o.alive():
			var to := o.position - u.position
			var along := to.x * dir.x + to.z * dir.z
			if along > skip and along < minf(far, d - 1.0) and absf(to.x * dir.z - to.z * dir.x) < 0.45:
				return false
	return true

# may he let fly: a bolt not down his own file, a pot not onto his own feet or a pile of friends
func clear_shot(u: Unit, e: Unit) -> bool:
	if u.kind == "ballista":
		return _clear(u, e, u.k.range)
	if u.kind != "firepot":
		return true
	if u.position.distance_to(e.position) < FIRE_R + 0.6:
		return false
	var friends := 0
	for i: int in game.grid.near(e.position, FIRE_R, u.team):
		var o: Unit = game.men[i]
		if o.alive() and o.position.distance_squared_to(e.position) < FIRE_R * FIRE_R:
			friends += 1
	if friends == 0:
		return true
	var foes := 0
	for i: int in game.grid.near(e.position, FIRE_R, 1 - u.team):
		var o: Unit = game.men[i]
		if o.alive() and o.position.distance_squared_to(e.position) < FIRE_R * FIRE_R:
			foes += 1
	return foes >= 2 and foes > friends

# drummer and standard bearer keep behind their company (or the whole army if placed alone), out of the front rank
func _rear(u: Unit, e: Unit, d: float) -> bool:
	if d <= u.k.reach + 0.5 or u.order in ["move", "fall_back"]:
		return false
	if d < 6.0:
		u.state = "back" if absf(u.position.z) < World.edge - 3.0 else "hold"
		return true
	var c: Dictionary = game.companies["%d:%s" % [u.team, u.group]]
	var solo: bool = c.men.size() <= 2
	var sum := Vector3.ZERO
	var n := 0
	for o: Unit in (game.men if solo else c.men):
		if o.team == u.team and o.kind not in ["drummer", "standard", "surgeon", "carpenter"] and o.alive() and o.state != "flee":
			sum += o.position
			n += 1
	if n == 0:
		return false
	var mid := sum / n
	var post: Vector3
	if u.form == "ring" and not solo:
		post = game.on_field(mid) - u.position
	else:
		var behind := 3.0 if u.kind == "standard" else 3.5
		post = game.on_field(mid + Vector3(0, 0, -behind if u.team == 0 else behind)) - u.position
	post.y = 0.0
	if post.length() > 2.0:
		u.slide = post
		u.state = "form"
	else:
		u.state = "hold"
	return true

# the velocity he is after, once nets, drums, rage, formation and fire have had their say
func steer(u: Unit, go: Vector3) -> Vector3:
	if u.mounted and u.state == "form" and (shift.has(u) or u.order == "move"):
		go *= 1.8      # a trot: riders get round a flank while it still matters
	if netted.has(u):
		u.strike = -1.0
		u.cooldown = maxf(u.cooldown, 0.3)
		u.run_up = 0.0
		return Vector3.ZERO
	if u.form in Form.PLODS and u.state != "flee":
		go = go.limit_length(u.k.speed * Form.does(u.form, "pace", 1.0))
		# the points all face one way: he cannot turn to a man at his side
		if u.kind in POINTS and u.state in ["duel", "strike", "wait", "hold"] and hedge(u):
			var ahead := 0.0 if u.team == 0 else PI
			u.rotation.y = ahead + clampf(wrapf(u.rotation.y - ahead, -PI, PI), -0.6, 0.6)
	if beat.has(u) and not u.mounted and u.state in ["march", "form"]:
		go *= 1.15
	if u.kind == "berserker":
		go *= 1.0 + 0.5 * rage(u)
	if fires.size() and go.length_squared() > 0.01:
		var next := u.position + go.normalized() * 1.3
		var hot := _fire_at(next, 0.3)
		if hot.size() and _fire_at(u.position, 0.2).is_empty():
			# round it, by whichever side is nearer his way
			var off: Vector3 = u.position - hot[0]
			off.y = 0.0
			var side := off.normalized().rotated(Vector3.UP, PI / 2)
			if side.dot(go) < 0.0:
				side = -side
			go = side * go.length()
			if u.state == "ride":
				u.timer = 0.0
	return go

# ---------------------------------------------------------------- nets, spears, fire
func tangle(v: Unit) -> void:
	var net := Missiles.over(v)
	v.add_child(net)
	if netted.has(v):
		netted[v][1].queue_free()
	netted[v] = [game.clock + (3.0 if v.mounted else 4.0), net]
	v.strike = -1.0
	v.move = ""
	v.run_up = 0.0
	v.state = "hold"
	v.vel = Vector3.ZERO

# a heavy spear that will not come out: the shield hangs until he throws it away
func stick(v: Unit, spear: Node3D) -> void:
	if stuck.has(v):
		spear.queue_free()
		return
	stuck[v] = [game.clock + v.vary(6.0, 9.0), spear]

func burn(at: Vector3, by: Unit) -> void:
	var flames := Node3D.new()
	flames.position = Vector3(at.x, World.ground(at.x, at.z), at.z)
	add_child(flames)
	fires.append([flames.position, game.clock + 4.0, by, flames])
	fx.sound("hit", flames.position)

func _fire_at(at: Vector3, more: float) -> Array:
	for f: Array in fires:
		var dx: float = at.x - f[0].x
		var dz: float = at.z - f[0].z
		if dx * dx + dz * dz < (FIRE_R + more) * (FIRE_R + more):
			return [f[0]]
	return []

# he fights it: a net is never still while there is a man under it
func _process(_delta: float) -> void:
	for v: Unit in netted:
		var net: Node3D = netted[v][1]
		var t: float = Time.get_ticks_msec() * 0.001 + v.number * 1.7
		var tug := sin(t * 7.5)
		net.rotation = Vector3(tug * 0.035, sin(t * 3.1) * 0.10, cos(t * 6.0) * 0.035)
		net.scale = Vector3(1.0 + tug * 0.03, 1.0 - tug * 0.02, 1.0 + cos(t * 5.0) * 0.03)

# ---------------------------------------------------------------- the clock
func tick(delta: float) -> void:
	for v: Unit in netted.keys():
		if game.clock >= netted[v][0] or not v.alive():
			netted[v][1].queue_free()
			netted.erase(v)
	for v: Unit in stuck.keys():
		if game.clock >= stuck[v][0] and v.alive():
			stuck[v][1].queue_free()
			stuck.erase(v)
	for v: Unit in reform.keys():
		if not v.alive() or v.heard != reform[v][2] or v.form != "":
			reform.erase(v)
		elif game.clock >= reform[v][1] and not game.care.rest.has(v) and v.state not in ["flee", "waver", "down"] and _fire_at(v.position, 0.2).is_empty():
			v.form = reform[v][0]
			reform.erase(v)
	for i in range(fires.size() - 1, -1, -1):
		if game.clock >= fires[i][1]:
			fires[i][3].queue_free()
			fires.remove_at(i)
	if game.ticks % 8 == 0 and fires.size():      # quarter seconds, more or less
		_scorch()
	if game.ticks % 15 == 0:
		_auras(delta * 15.0)
	if game.ticks % 30 == 0:
		_reliefs()

func _scorch() -> void:
	for f: Array in fires:
		var p = Works.bar(f[0].x, f[0].z, true, FIRE_R)
		if p != null and p.type not in ["wall", "tower"] and Works.strike(p, 14.0):
			game._down(p)
	for v: Unit in game.men:
		if not v.alive() or v.safe:
			continue
		for f: Array in fires:
			if Vector2(v.position.x - f[0].x, v.position.z - f[0].z).length() < FIRE_R:
				var hurt := 4.0
				hurt *= Form.does(v.form, "fire", 1.0)
				v.morale -= (0.09 if v.mounted else 0.045) * (1.2 - v.nerve)
				if v.form != "":
					reform[v] = [v.form, game.clock + 6.0, v.heard]
				elif reform.has(v) and reform[v][2] == v.heard:
					reform[v][1] = game.clock + 6.0
				v.form = ""           # the ranks come apart for a while
				v.form_until = 0.0
				v.every = 8           # he looks about him at once
				combat._wound(v, hurt, Vector3.ZERO, f[2], "fire")
				break

func _auras(passed: float) -> void:
	beat.clear()
	for u: Unit in game.men:
		if not u.alive() or u.safe:
			continue
		if u.state == "flee":
			continue
		match u.kind:
			"sergeant", "drummer":
				var far := 14.0 if u.kind == "drummer" else 7.0
				for i: int in game.grid.near(u.position, far, u.team):
					var o: Unit = game.men[i]
					if o != u and o.alive() and o.state != "flee" and o.position.distance_squared_to(u.position) <= far * far:
						if u.kind == "sergeant":
							o.stamina = minf(1.0, o.stamina + 0.024 * passed)
							o.morale += 0.008
						else:
							beat[o] = true
							o.stamina = minf(1.0, o.stamina + 0.012 * passed)
			"berserker":
				_blood_up(u, passed)

# while there is someone to kill he does not feel it; afterwards it all arrives
func _blood_up(u: Unit, passed: float) -> void:
	if spent.has(u):
		if game.clock < spent[u]:
			u.stamina = minf(u.stamina, 0.12)
			return
		spent.erase(u)
	if u.foes > 0:
		u.stamina = maxf(u.stamina, 0.5)
		fought[u] = fought.get(u, 0.0) + passed
	elif fought.get(u, 0.0) > 5.0:
		fought.erase(u)
		spent[u] = game.clock + 14.0
		u.stamina = 0.12

# ---------------------------------------------------------------- changing places
func swap(tired: Unit, fresh: Unit) -> void:
	shift[tired] = [fresh.position, game.clock + 3.0]
	shift[fresh] = [tired.position, game.clock + 3.0]
	fresh.target = tired.target
	var d := tired.depth
	tired.depth = fresh.depth
	fresh.depth = d

# spent and hurt men change places with fresh ones behind them; a sergeant, or a chequer of blocks, sees to it sooner and for more of them
func _reliefs() -> void:
	for c: Dictionary in game.companies.values():
		var officer := false
		for u: Unit in c.men:
			officer = officer or (u.kind == "sergeant" and u.alive() and u.state != "flee")
		var done := 0
		var base_most := 4 if officer else 2
		for u: Unit in c.men:
			var drilled: bool = officer or u.form == "checker"
			var most := Form.does(u.form, "swaps", base_most)
			if done >= most:
				continue
			if shift.has(u) or netted.has(u) or (u.stamina > (0.7 if drilled else 0.3) and u.hp > u.k.hp * (0.45 if drilled else 0.4)) or u.state not in ["duel", "strike"] or u.shoots() or u.mounted:
				continue
			var reach := Form.does(u.form, "swap_reach", 4.0)
			for o: Unit in c.men:
				if o != u and o.alive() and not shift.has(o) and o.stamina > u.stamina + 0.15 and o.hp > o.k.hp * 0.6 and o.state in ["wait", "hold", "march", "form"] and not o.shoots() and not o.mounted and o.kind not in ["drummer", "sergeant", "standard"] \
						and Command.ahead(u.team, o.position.z) < Command.ahead(u.team, u.position.z) - 0.6 and o.position.distance_to(u.position) < reach:
					swap(u, o)
					done += 1
					break
