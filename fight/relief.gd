class_name Relief
extends RefCounted
# "Hold until relieved" scenario on an existing map (default: ford).
# The defender (red, team 0) splits the same purse between a smaller initial
# force and a delayed reserve arriving at a published rear zone and time.
#
# Single scoring rule:
#   - Hold until arrival (at least MIN_HOLD initial defenders standing at ARRIVE s):
#     the reserve enters the fight and the defender scores the relief objective (1-0).
#   - Overrun (initial defence drops below MIN_HOLD before ARRIVE s):
#     the attacker wins immediately with how="overrun" (0-1).
# Kept out of ordinary duel rankings (see arena/fairness.py and arena/compare.py).

static var on := false
static var arrive_s := 75.0      # published arrival time (battle seconds)

const DEF := 0
const ATK := 1
const MIN_HOLD := 3
const RESERVE_SHARE := 0.35      # default purse share held back when no unit sets "reserve": true
const ZONE_HALF := 8.0

var game                         # fight.gd
var reserve_units: Array = []    # unit entries waiting off-field until arrive_s
var initial_units_set := {}      # unit -> true for initial defending force
var initial_men := 0
var initial_cost := 0
var reserve_men := 0
var reserve_cost := 0
var min_hold := MIN_HOLD
var arrived := false
var held := false
var initial_alive_at_arrival := -1
var _warned := false

static func zone(team: int = DEF) -> Dictionary:
	var z_world := -(World.edge - 4.0)
	return {
		"side": 0,
		"ahead": roundi(Command.ahead(team, z_world)),
		"width": int(ZONE_HALF * 2.0),
		"world_x": 0.0,
		"world_z": z_world,
	}

static func told(team: int) -> Dictionary:
	if not on:
		return {}
	return {
		"scenario": "relief",
		"role": "defend" if team == DEF else "attack",
		"arrive_seconds": int(arrive_s),
		"min_hold": MIN_HOLD,
		"zone": zone(team),
		"rule": "Defender holds until %ds with at least %d initial men standing to receive the reserve; attacker wins (overrun) if they break the defence first." % [int(arrive_s), MIN_HOLD],
	}

func prepare(army: Dictionary) -> Dictionary:
	reserve_units = []
	initial_men = 0
	initial_cost = 0
	reserve_men = 0
	reserve_cost = 0
	var units: Array = army.get("units", [])
	if units.is_empty():
		return army
	var explicit := false
	for e in units:
		if typeof(e) == TYPE_DICTIONARY and bool(e.get("reserve", false)):
			explicit = true
			break
	var init_entries := []
	if explicit:
		for e in units:
			if typeof(e) != TYPE_DICTIONARY:
				continue
			if bool(e.get("reserve", false)):
				reserve_units.append(e.duplicate(true))
			else:
				init_entries.append(e.duplicate(true))
		# Never leave the starting field completely empty.
		if init_entries.is_empty() and not reserve_units.is_empty():
			init_entries.append(reserve_units.pop_front())
	else:
		# Deterministic split from the rear-most entries using the same purse.
		var total_worth := 0
		var indexed := []
		for i in units.size():
			var e = units[i]
			if typeof(e) != TYPE_DICTIONARY or not Unit.KINDS.has(e.get("type")):
				continue
			var w: int = game.price(str(e.type)) * clampi(int(e.get("count", 1)), 1, 40)
			total_worth += w
			indexed.append({"idx": i, "z": float(e.get("z", 8.0)), "worth": w, "entry": e})
		indexed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.z > b.z or (a.z == b.z and a.idx > b.idx))
		var target := int(round(total_worth * RESERVE_SHARE))
		var picked := {}
		var held_worth := 0
		for item in indexed:
			if picked.size() >= indexed.size() - 1:
				break
			if held_worth > 0 and held_worth + int(item.worth) > int(round(total_worth * 0.55)):
				continue
			if held_worth < target:
				picked[int(item.idx)] = true
				held_worth += int(item.worth)
		for i in units.size():
			var e = units[i]
			if typeof(e) != TYPE_DICTIONARY:
				continue
			if picked.has(i):
				reserve_units.append(e.duplicate(true))
			else:
				init_entries.append(e.duplicate(true))
	for e in init_entries:
		var c := clampi(int(e.get("count", 1)), 1, 40)
		initial_men += c
		initial_cost += game.price(str(e.get("type", ""))) * c
	for e in reserve_units:
		var c := clampi(int(e.get("count", 1)), 1, 40)
		reserve_men += c
		reserve_cost += game.price(str(e.get("type", ""))) * c
	min_hold = mini(MIN_HOLD, maxi(1, initial_men))
	var out := army.duplicate(true)
	out["units"] = init_entries
	return out

func begin() -> void:
	arrived = false
	held = false
	initial_alive_at_arrival = -1
	_warned = false
	initial_units_set.clear()
	if not on:
		return
	# Account for the full shared purse (initial force + held-back reserve).
	if game.armies.size() > DEF and typeof(game.armies[DEF]) == TYPE_DICTIONARY:
		game.armies[DEF].cost = int(game.armies[DEF].cost) + reserve_cost
		game.armies[DEF].reserve_men = reserve_men
		game.armies[DEF].reserve_cost = reserve_cost
		game.armies[DEF].initial_men = initial_men
		game.armies[DEF].initial_cost = initial_cost
	for u: Unit in game.men:
		if u.team == DEF:
			initial_units_set[u] = true
	var z := zone(DEF)
	var msg := "Hold until relieved: %d defenders hold until %ds; %d reserve men (%d cr) arrive at side %d, ahead %d." % [
		initial_men, int(arrive_s), reserve_men, reserve_cost, z.side, z.ahead,
	]
	game.hud.say(DEF, "", msg, "event")
	for team in 2:
		game.command.news(team, msg)

func _initial_standing() -> int:
	var n := 0
	for u in initial_units_set.keys():
		if is_instance_valid(u) and u.alive() and not u.safe and (u.state != "flee" or u.feigning()):
			n += 1
	return n

func tick(_delta: float) -> void:
	if not on or game.over or arrived:
		return
	var left_def := _initial_standing()
	var t: float = game.battle_time()
	if left_def < min_hold:
		initial_alive_at_arrival = left_def
		held = false
		arrived = true
		var msg := "Overrun before relief! Fewer than %d initial defenders remained at %ds." % [min_hold, int(t)]
		game.hud.say(ATK, "", msg, "event")
		for team in 2:
			game.command.news(team, msg)
		game.verdict._finish(ATK, "overrun")
		return
	if not _warned and t >= arrive_s - 20.0:
		_warned = true
		var warn := "Relief column 20s out (%d initial defenders standing; need %d)." % [left_def, min_hold]
		game.hud.say(DEF, "", warn, "event")
		for team in 2:
			game.command.news(team, warn)
	if t >= arrive_s:
		initial_alive_at_arrival = left_def
		held = true
		arrived = true
		spawn_reserve()

func spawn_reserve() -> void:
	var z := zone(DEF)
	var spawned := 0
	var had := {}
	var max_men: int = game.MAX_MEN
	var current_def := 0
	for u: Unit in game.men:
		if u.team == DEF:
			current_def += 1
	for e in reserve_units:
		if typeof(e) != TYPE_DICTIONARY or not Unit.KINDS.has(e.get("type")):
			continue
		var many := clampi(int(e.get("count", 1)), 1, 40)
		var gap := clampf(float(e.get("gap", 1.3)), 0.9, 6.0)
		var cols := clampi(int(ZONE_HALF * 2.0 / gap) + 1, 1, many)
		var spare := maxf(ZONE_HALF - (cols - 1) * gap / 2.0, 0.0)
		var middle := clampf(float(e.get("x", 0.0)), -spare, spare)
		for i in many:
			if current_def >= max_men:
				break
			current_def += 1
			spawned += 1
			had[e.type] = had.get(e.type, 0) + 1
			var u := Unit.new()
			game.add_child(u)
			u.build(DEF, e.type, had[e.type])
			u.number = game.men.size()
			u.fate_at = u.number
			u.group = str(e.get("group", "relief")).left(16)
			var rank := i / cols
			var rx := clampf(middle + (i % cols - (mini(cols, many - rank * cols) - 1) / 2.0) * gap, -ZONE_HALF, ZONE_HALF)
			var rz := minf(float(z.world_z) - rank * gap, -World.edge + 1.5)
			rz = maxf(rz, -World.edge + 1.5)
			u.position = Land.open_near(Vector3(-rx + Luck.between(-0.08, 0.08), 0.0, rz + Luck.between(-0.08, 0.08)), u.mounted)
			u.position.y = game._floor(u.position)
			u.at = u.position
			u.old_at = u.position
			u.was_at = u.position
			u.lane = u.position
			u.rotation.y = 0.0
			u.facing = 0.0
			u.old_facing = 0.0
			u.order = "advance"
			game.men.append(u)
			var key := "%d:%s" % [DEF, u.group]
			if not game.companies.has(key):
				game.companies[key] = {
					"team": DEF, "name": u.group, "men": [], "front": 0.0, "broken": false,
					"face": Vector3(0, 0, 1.0), "drawn": Vector3(0, 0, 1.0), "mid": Vector3.ZERO, "flank": 0.0, "shaken": 0.0,
					"why": "", "engaged": 0, "at_hand": 0.0, "pressed": false, "aid": false, "aid_at": Vector3.INF,
					"fire": -99.0, "alarm": false, "turn": {}, "gone": -1,
				}
			game.companies[key].men.append(u)
			game.of[u] = game.companies[key]
			u.wing = Command.wing_of(rx)
	if spawned > 0:
		game.armies[DEF].men = int(game.armies[DEF].men) + spawned
		game.began[DEF] = int(game.began[DEF]) + spawned
		game.up[DEF] = int(game.up[DEF]) + spawned
		game.grid.build()
	var msg := "Relief column arrived at %ds! %d men enter from the rear (%d initial defenders held)." % [
		int(arrive_s), spawned, initial_alive_at_arrival,
	]
	game.hud.say(DEF, "", msg, "event")
	for team in 2:
		game.command.news(team, msg)

func story_line() -> String:
	if held:
		return "Relief objective: HELD (%d of %d initial defenders standing at %ds; %d reserve men arrived)." % [
			initial_alive_at_arrival, initial_men, int(arrive_s), reserve_men,
		]
	return "Relief objective: OVERRUN (dropped below %d initial defenders before %ds)." % [min_hold, int(arrive_s)]

func result_info(how: String) -> Dictionary:
	return {
		"held": held,
		"score": "defender 1-0 (relieved)" if held else "attacker 1-0 (overrun)",
		"arrive_s": int(arrive_s),
		"arrived": arrived,
		"min_hold": min_hold,
		"initial_men": initial_men,
		"initial_cost": initial_cost,
		"reserve_men": reserve_men,
		"reserve_cost": reserve_cost,
		"initial_alive_at_arrival": initial_alive_at_arrival,
		"zone": zone(DEF),
		"how": how,
	}
