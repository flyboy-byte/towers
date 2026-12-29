class_name Siege
extends RefCounted
# The keep as a siege: red holds it, blue storms it. Where each may stand, the engines
# the attackers push (mantlets, a battering ram, a siege tower), and how it is won:
# blue holds the courtyard for HOLD seconds, or red holds out until LIMIT.
# On an open field only the mantlets are left of this: bowmen ordered forward push the one beside them.

static var on := false
static var overtime_rule := not OS.get_cmdline_user_args().has("--old-siege") # false or --old-siege restores hard cutoff at LIMIT
const DEF := 0
const ATK := 1
const LIMIT := 240.0      # seconds of battle
const HOLD := 10.0        # seconds the courtyard must be held
const RADIUS := 8.0
const MIN_ATK := 3
const PURSE := 1.2        # the attacker's credits against the defender's
# metres a second, and how many men it takes to push at that
const BOWSHOT := 20.0       # on an open field a mantlet stops this far from the nearest enemy
const BESIDE := 8.0         # and is pushed by bowmen this near to it
const ENGINES := {"mantlet": {"speed": 1.0, "full": 2, "crew": 3}, "ram": {"speed": 1.2, "full": 6, "crew": 8}, "belfry": {"speed": 1.1, "full": 6, "crew": 8}}
const WAIT := 17.0          # until there is a way in, the foot wait this far from the wall
const PATIENCE := 75.0      # but no longer than this: then they take the ladders
const FURY := 30.0          # seconds the assault keeps its heart once it goes in
const SPENT := 20.0         # quiet seconds after which a beaten assault is over

var game                    # fight.gd
var engines: Array = []     # pieces of Works still to be pushed or swung
var crew := {}              # man -> [piece, place]
var held := 0.0
var inside := 0             # attackers in the courtyard
var foot_left := 100        # attackers on foot who fight hand to hand
var open_at := -1.0         # when the first way in was opened
var warned := false         # the wall has seen the ram
var still := 0.0            # how long a beaten assault has done nothing
var overtime := false       # true while attackers hold one unbroken try after LIMIT

# how far back from its own line a side may stand: not mirror images
static func zone(team: int) -> Dictionary:
	if not on:
		return {"lo": 3.0, "hi": 28.0, "half": World.half}
	if team == DEF:      # on the walls and behind them
		return {"lo": 4.5, "hi": 28.0, "half": minf(World.half, World._keep_hw - 1.0)}
	return {"lo": maxf(3.0, 9.5 - 2.0 * Land.gap()), "hi": 28.0, "half": World.half}

static func centre() -> Vector3:
	return Vector3(0.0, 0.0, (World._keep_wall_z + World._keep_donjon_z) * 0.5)

static func role(team: int) -> String:
	return "" if not on else ("defend" if team == DEF else "attack")

func begin() -> void:
	crew.clear()
	held = 0.0
	inside = 0
	overtime = false
	open_at = -1.0
	warned = false
	foot_left = 100
	still = 0.0
	engines = Works.pieces.filter(func(p: Dictionary) -> bool: return p.get("moves", false))
	if game and game.hud:
		game.hud.siege_clear()

func _gate() -> Dictionary:
	for p in Works.pieces:
		if p.type == "gate" and p.get("keep", false):
			return p
	return {}

func gate_open() -> bool:
	var g := _gate()
	return not g.is_empty() and g.broken

# where an engine is bound, or INF when its work is done
func _goal(p: Dictionary) -> Vector2:
	if p.broken:
		return Vector2.INF
	if not Siege.on:
		return p.get("goal", Vector2.INF)
	match p.type:
		"mantlet":
			# up to bowshot of the wall, and stand there
			return Vector2(p.x, World._keep_wall_z + 15.0) if p.z > World._keep_wall_z + 15.3 else Vector2.INF
		"ram":
			var g := _gate()
			if g.is_empty():
				return Vector2.INF
			if g.broken:       # its work is done: the crew drags it back and aside, out of the way in
				var clear := Vector2(g.x + g.half + 4.0, g.z + g.deep + p.deep + 5.0)
				return clear if Vector2(p.x, p.z).distance_to(clear) > 0.4 else Vector2.INF
			return Vector2(g.x, g.z + g.deep + p.deep - 0.4)
		"belfry":
			var best := Vector2.INF
			for w in Works.pieces:
				if w.broken or w.type not in ["wall", "tower"] or not w.get("keep", false) or absf(w.along.y) > 0.5:
					continue
				var to := Vector2(clampf(p.x, w.x - w.half + 1.8, w.x + w.half - 1.8), w.z + w.deep + p.deep)
				if best == Vector2.INF or absf(to.x - p.x) < absf(best.x - p.x):
					best = to
			return best
	return Vector2.INF

# on an open field: a little further straight ahead, unless the enemy is in bowshot or something is in the way
func _ahead(p: Dictionary) -> Vector2:
	var foe: Unit = game.grid.nearest(1 - p.team, Vector3(p.x, 0, p.z))
	if foe == null or Vector2(foe.position.x - p.x, foe.position.z - p.z).length() < BOWSHOT:
		return Vector2.INF
	var on_way: Vector2 = -p.across
	for side: float in [-1.0, 0.0, 1.0]:
		for far: float in [1.0, 2.0]:
			var at: Vector2 = Vector2(p.x, p.z) + p.along * p.half * side + on_way * far
			if absf(at.x) > World.half or absf(at.y) > World.edge or World.water(at.x, at.y) > 0.3 or Land.shut(at.x, at.y, true):
				return Vector2.INF
			for other in Works.pieces:
				if not is_same(other, p) and not (other.broken and other.type != "gate") and Works._in(other, at.x, at.y, 0.3):
					return Vector2.INF
	return Vector2(p.x, p.z) + on_way * 1.5

# told to go forward, and on foot beside it
func _pushes(u: Unit) -> bool:
	return u.shoots() and u.order in ["advance", "charge"]

# every tick: the engines roll, and the ram swings
func tick(delta: float) -> void:
	for p in engines:
		var goal := _goal(p)
		var at: int = p.get("at", 0)
		if goal == Vector2.INF or at == 0:
			continue
		var spec: Dictionary = ENGINES[p.type]
		var strength := minf(1.0, float(at) / spec.full)
		var here := Vector2(p.x, p.z)
		if here.distance_to(goal) > 0.3:
			here = here.move_toward(goal, spec.speed * strength * delta)
			p.x = here.x
			p.z = here.y
			if p.type == "ram" and not warned and here.distance_to(goal) < 9.0:
				warned = true
				game.hud.say(DEF, "", "\"The ram! Stand to the gate!\"", "event")
		elif p.type == "ram" and not gate_open():
			var g := _gate()
			p.swing = game.clock
			if game.ticks % 42 == 0:       # looks only
				game.fx.gate_dust(Vector3(g.x, 0, g.z + g.deep), g.half)
			if Works.strike(g, 30.0 * strength * delta):
				game._down(g)
		elif p.type == "belfry":
			_lean(p)

# the siege tower is at the wall: its bridge drops and it becomes a way up
func _lean(p: Dictionary) -> void:
	p.moves = false
	p.belfry = true
	p.type = "ladder"
	p.cover = 0.0
	p.half = 1.8
	p.deep = float(Works.KINDS.ladder.deep) * 0.5
	Works._snap_ladder(p)
	Works._measure()
	_say("The siege tower is at the wall!")

func _say(words: String, team := ATK) -> void:
	game.hud.say(team, "", words, "event")
	for side in 2:
		game.command.news(side, words)

# once a way in is open, or there is nothing left to wait for, the whole assault goes together
func _open() -> void:
	if open_at >= 0.0:
		return
	var ways: bool = gate_open() or Works.pieces.any(func(p: Dictionary) -> bool: return p.type == "ladder" and p.get("belfry", false))
	var coming := engines.any(func(p: Dictionary) -> bool: return p.type in ["ram", "belfry"] and not p.broken)
	if not ways and coming and game.battle_time() < PATIENCE:
		return
	open_at = game.battle_time()
	_say("A way in is open! The assault goes in together!" if ways else ("The waiting is over: to the ladders!" if coming else "No engine is left to wait for: to the ladders!"))
	game.fx.sound("horn", centre())
	game.fx.sound("roar", centre())
	for u: Unit in game.men:
		if u.team == ATK and u.alive() and not u.safe and u.state != "flee":
			u.morale = minf(1.0, u.morale + 0.2)

# what "when a way is open" asks: a real way, or nothing left that could make one
func way_in() -> bool:
	if not on or open_at < 0.0:
		return false
	return gate_open() or Works.pieces.any(func(p: Dictionary) -> bool: return p.type == "ladder" and p.get("belfry", false)) \
		or not engines.any(func(p: Dictionary) -> bool: return p.type in ["ram", "belfry"] and not p.broken)

# men who storm a wall expect enemies on every side
func bold(team: int) -> bool:
	return on and team == ATK and open_at >= 0.0 and game.battle_time() < open_at + FURY

# too few left to try again, nobody near the wall, nobody fighting: no need to wait for the bell
func _spent(delta: float) -> bool:
	var fit := [0, 0]
	var near := false
	for u: Unit in game.men:
		if not _fit(u):
			continue
		fit[u.team] += 1
		if u.team == ATK and not u.shoots() and u.position.z < World._keep_wall_z + WAIT - 5.0:
			near = true
	var beaten: bool = open_at >= 0.0 and not near and inside == 0 and fit[ATK] < fit[DEF] * 0.6
	still = still + delta if beaten else 0.0
	return still >= SPENT

func _fit(u: Unit) -> bool:
	return u.alive() and not u.safe and u.state not in ["flee", "waver"] and u.order != "fall_back" and not game.care.rest.has(u)

# twice a second: who pushes what, who is in the courtyard, and whether it is over
func slow(delta: float) -> void:
	for u: Unit in crew.keys():
		var p: Dictionary = crew[u][0]
		# on an open field they stay behind it for as long as they are told to go forward
		if not _fit(u) or p.broken or (_goal(p) == Vector2.INF if Siege.on else not _pushes(u)):
			crew.erase(u)
	for p in engines.duplicate():
		if p.broken:
			engines.erase(p)
			_say("The %s is wrecked!" % ("siege tower" if p.type == "belfry" else p.type), p.team)
		elif p.type == "ladder":
			engines.erase(p)
	for p in engines:
		if not Siege.on:
			p.goal = _ahead(p)
		elif _goal(p) == Vector2.INF:
			p.at = 0
			continue
		var spec: Dictionary = ENGINES[p.type]
		var taken := {}
		for u: Unit in crew:
			if crew[u][0] == p:
				taken[crew[u][1]] = true
		var at := Vector3(p.x, 0, p.z)
		for place in int(spec.crew):
			if taken.has(place):
				continue
			var best: Unit = null
			var least := 1e9
			for u: Unit in game.men:
				if u.team != p.team or u.mounted or crew.has(u) or not _fit(u) or u.kind in ["ballista", "surgeon", "carpenter", "drummer", "standard", "sergeant"]:
					continue
				if not Siege.on and not (_pushes(u) and u.position.distance_to(at) < BESIDE):
					continue
				# bowmen shelter behind the mantlets; armoured foot take the heavy work
				var score := u.position.distance_to(at) + (0.0 if u.shoots() == (p.type == "mantlet") else 25.0)
				if score < least:
					least = score
					best = u
			if best:
				crew[best] = [p, place]
		var there := 0
		for u: Unit in crew:
			if crew[u][0] == p and u.position.distance_to(_station(p, crew[u][1])) < 3.0:
				there += 1
		p.at = there
		# defenders who get to it hack at it
		var foes := 0
		for i in game.grid.near(at, 3.0, 1 - p.team):
			if game.men[i].alive() and game.men[i].state != "flee":
				foes += 1
		# only so many can get an axe to it at once
		if foes and Works.strike(p, 18.0 * mini(foes, 4) * delta):
			game._down(p)
	if Siege.on:
		foot_left = 0
		for u: Unit in game.men:
			if u.team == ATK and not u.mounted and not u.shoots() and u.kind not in ["surgeon", "carpenter", "drummer"] and _fit(u):
				foot_left += 1
		_court(delta)

# behind it, in two files
func _station(p: Dictionary, place: int) -> Vector3:
	var side := 0.6 if place % 2 else -0.6
	var back := 0.9 + (place / 2) * 0.9
	if p.type == "ram":
		back -= 2.0       # under its roof
	if not Siege.on:      # either side's, and however it was turned
		var at: Vector2 = Vector2(p.x, p.z) + p.along * side + p.across * back
		return Vector3(at.x, 0.0, at.y)
	return Vector3(p.x + side, 0.0, p.z + back)

func _eligible_in_ring(u: Unit, here: Vector3) -> bool:
	# knocked-down, fleeing, protected, and yielded men decide nothing on either side
	if not u.alive() or u.safe or u.state in ["flee", "down", "yield"]:
		return false
	return Vector2(u.position.x - here.x, u.position.z - here.z).length() < RADIUS

func _cost_line(how: String) -> String:
	var dead := [0, 0]
	var total := [0, 0]
	for u: Unit in game.men:
		total[u.team] += 1
		if not u.alive():
			dead[u.team] += 1
	var def_pct := roundi(100.0 * dead[DEF] / maxi(1, total[DEF]))
	var atk_pct := roundi(100.0 * dead[ATK] / maxi(1, total[ATK]))
	if how == "time":
		var lead := "Held in overtime at great cost" if overtime and def_pct >= 50 else ("Broke the last try in overtime" if overtime else ("Held at great cost" if def_pct >= 50 else "Held the keep"))
		return "%s: %d of %d defenders dead (%d%%); %d of %d attackers dead (%d%%)." % [lead, dead[DEF], total[DEF], def_pct, dead[ATK], total[ATK], atk_pct]
	var lead := "Taken in overtime at great cost" if overtime and atk_pct >= 50 else ("Taken in overtime" if overtime else ("Taken at great cost" if atk_pct >= 50 else "Courtyard held for %ds" % int(HOLD)))
	return "%s: %d of %d attackers dead (%d%%); %d of %d defenders dead (%d%%)." % [lead, dead[ATK], total[ATK], atk_pct, dead[DEF], total[DEF], def_pct]

func _end_siege(won: int, how: String) -> void:
	var note := _cost_line(how)
	game.hud.siege_outcome(note)
	for team in 2:
		game.command.news(team, note)
	game.verdict._finish(won, how)

func _court(delta: float) -> void:
	var here := centre()
	var up := [0, 0]
	for u: Unit in game.men:
		if _eligible_in_ring(u, here):
			up[u.team] += 1
	if up[ATK] > 0 and inside == 0:
		_say("The attackers are in the courtyard!")
	inside = up[ATK]
	var qualifying: bool = up[ATK] >= MIN_ATK and up[ATK] > up[DEF]
	var prev := held
	held = minf(HOLD, held + delta) if qualifying else maxf(0.0, held - delta)
	var trend := "rising" if qualifying else ("falling" if held < prev else "steady")
	var left := maxf(0.0, LIMIT - game.battle_time())
	game.hud.siege_ring(up[DEF], up[ATK], MIN_ATK, held, HOLD, trend, left, overtime)
	if held >= HOLD:
		_end_siege(ATK, "keep")
		return
	_open()
	if _spent(delta):
		_end_siege(DEF, "time")
		return
	if game.battle_time() >= LIMIT:
		if overtime_rule:
			if qualifying:
				if not overtime:
					overtime = true
					_say("Time is up! One unbroken try for the courtyard!")
					game.hud.siege_ring(up[DEF], up[ATK], MIN_ATK, held, HOLD, trend, 0.0, true)
			else:
				_end_siege(DEF, "time")
		else:
			_end_siege(DEF, "time")

# True if the siege has settled what he does
func decide(u: Unit, e: Unit, d: float) -> bool:
	if u.order == "fall_back":
		return false
	if crew.has(u):
		var p: Dictionary = crew[u][0]
		if d < 2.4:
			return false
		var way := _station(p, crew[u][1]) - u.position
		way.y = 0.0
		if u.shoots() and way.length() < 1.6 and d < u.reach():
			u.slide = Vector3.ZERO
			u.state = "shoot"
		elif way.length() > 0.3:
			u.slide = way
			u.state = "form"
		else:
			u.slide = Vector3.ZERO
			u.state = "hold"
		return true
	if not Siege.on:
		return false
	# bowmen hang back and shoot, until there is hardly anyone left to storm for them
	if u.kind in ["surgeon", "carpenter", "drummer", "ballista"] or u.shoots() and not (u.team == ATK and foot_left < MIN_ATK * 3):
		return false
	# the storming side makes for the courtyard; a captain-less garrison turns out to meet them there
	var storm: bool = u.team == ATK and u.order in ["", "advance", "charge"] and (not u.mounted or gate_open())
	var turn_out: bool = u.team == DEF and inside > 0 and not game.led[DEF] and u.order in ["", "hold", "guard"]
	if not storm and not turn_out:
		return false
	var to := centre() - u.position
	to.y = 0.0
	if to.length() < 4.0 or d < 6.0 and not Works.between(u.position, e.position) or d <= u.reach() + 0.3:
		return false
	# no way in yet: they wait under their shields, out of the reach of the halberds
	if storm and open_at < 0.0 and not u.mounted:
		var ahead := u.position.z - (World._keep_wall_z + WAIT)
		if d < 6.0:
			return false
		u.slide = Vector3(0, 0, -ahead) if ahead > 1.0 else Vector3.ZERO
		u.state = "form" if ahead > 1.0 else "hold"
		return true
	u.slide = to
	u.state = "form"
	return true
