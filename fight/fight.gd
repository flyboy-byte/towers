class_name Fight extends Node3D
# Two armies, placed by whoever wrote the file. Commanders can send orders while
# they fight (edit the file); otherwise every man decides for himself.

const MAX_MEN := 300        # per side; past about 100 a slow machine plays it in slow motion

var men: Array[Unit] = []
var armies: Array = []
var cam: StoryCamera
var fx: Fx
var combat: Combat
var blows: CombatShow       # what is seen and heard of the fighting
var tricks: Tricks
var clock := 0.0
var fighting := false
var speed := 1.0
var hud: Hud
var lobby: Lobby
var command: Command
var intent: Intent
var duel: Duel
var moments: Moments          # what could be seen before a company wavered, to show again afterwards
var herald: RefCounted      # what a watcher is told is coming (preload, as with replay)
var war: War
var started := false
var over := false
var auto := false          # begin by itself once both agents have sent a plan
var led := [false, false] # sides an agent commands
var plan_seen := ["", ""]
var _won := -1
static var field := ["meadow", "medium"]
static var war_url := ""         # a war opened from the front page has its own war room
var home_url := ""
var war_bar: WarBar
var front: Front
static var realm := false        # a whole war, one battle at a time
static var fight := {}           # the battle the war room has handed us
static var fought := 0           # the last one we finished
static var files := ["res://armies/wall.json", "res://armies/hammer.json"]
var _touch_ui: Touch
var shot_dir := ""
var shots: Array = []
var winner := -1
var quick := false
var grid: Grid              # who is where, rebuilt every tick
var camp: Camp              # open while the player places his men
var reins: Reins            # his orders during the battle
var care: Care              # hurt men, and the friends who see to them
var march: March            # how men walk where they are sent
var siege: Siege            # the keep: who storms it, their engines, and how it is won
var relief: Relief          # "Hold until relieved": smaller defence + delayed reserve from same purse
var accord: Accord          # the rules of war the two sides have sworn: tents, quarter, exchange
var lull: Lull
var lod := Lod.new()        # how much of each man is drawn
var works_view: WorksView
var raising: Raising
var began := [0, 0]         # men at the start
var up := [0, 0]            # standing() as of the end of the last tick
var _centres := {}          # "team:group" -> centre(), good for one tick
var _centres_at := -1
var companies := {}         # "team:group" -> {team, name, men, front, broken, and how its heart is}
var of := {}                # man -> his company
var orders_timer := 0.0
const TICK := 1.0 / 30.0    # the battle moves in steps of this, however fast it is drawn
var ticks := 0
var owed := 0.0
var luck_seed := 0
var measure_s := 0.0
var _measure_start_usec := 0
var _measure_frames_ms: Array[float] = []
var _measure_contact_s := -1.0
var drill: RefCounted       # optional --drill=<file.json>: written orders, and what the men did with them
var replay: RefCounted      # optional --replay=<inputs.json> for headless deterministic rerun (preload avoids needing class cache rebuild)
const ReplayScript := preload("res://replay.gd")
var generals := [null, null]      # a General for each side the computer leads, once the battle opens
var general_for := ""       # --general=red|blue|both: in a --quick battle nobody commands unless asked
var input_log: Array = []   # orders/parley with tick injected and effective_tick when delivered
var _tracked_orders := {}   # order_no -> true for orders logged from _answer/replay
var replay_checks: Array = []
var _parted := false        # said once that a battle watched again has gone its own way

var evening := FightEvening.new(self)
var campaign := FightCampaign.new(self)
var verdict := FightVerdict.new(self)
var nerve := FightNerve.new(self)
var soldier := FightSoldier.new(self)

func _ready() -> void:
	var url := ""
	var n := 0
	var chosen := int(Time.get_unix_time_from_system()) % 100000
	var seed_given := false
	var terms := "tent,quarter,exchange"     # what two computers swear with no war room to ask
	var map_given := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.trim_prefix("--shot=")
			shots = [2.0, 12.0, 16.0, 22.0, 30.0, 45.0]
			chosen = 11
			seed_given = true
		elif a == "--quick":
			quick = true            # stop when it is decided
		elif a == "--relief" or a == "--scenario=relief":
			Relief.on = true
		elif a.begins_with("--relief-at="):
			Relief.arrive_s = maxf(5.0, float(a.trim_prefix("--relief-at=")))
		elif a.begins_with("--measure="):
			measure_s = maxf(5.0, float(a.trim_prefix("--measure=")))
		elif a == "--first-crossing":
			Duel.active = true
			Duel.deploy_only = true
			field = [Duel.PRESET_MAP, Duel.PRESET_SIZE]
			files = [Duel.RED_ARMY, Duel.BLUE_ARMY]
			Lobby.purse = Duel.PRESET_CREDITS
			Front.purse = Duel.PRESET_CREDITS
		elif a == "--deploy-only":
			Duel.deploy_only = true
		elif a.begins_with("--map="):
			field[0] = a.trim_prefix("--map=")
			map_given = true
		elif a.begins_with("--size="):
			field[1] = a.trim_prefix("--size=")
		elif a == "--realm":
			realm = true
		elif a == "--auto":
			auto = true
		elif a.begins_with("--war="):
			url = a.trim_prefix("--war=")
		elif a.begins_with("--terms="):
			terms = a.trim_prefix("--terms=")
		elif a.begins_with("--seed="):
			chosen = int(a.trim_prefix("--seed="))
			seed_given = true
		elif a.begins_with("--general"):
			general_for = a.trim_prefix("--general").trim_prefix("=") if "=" in a else "both"
		elif a.begins_with("--replay="):
			replay = ReplayScript.load_file(a.trim_prefix("--replay="))
		elif a.begins_with("--drill="):
			drill = preload("res://drill.gd").new(self, a.trim_prefix("--drill="))
		elif a.ends_with(".json") and n < 2:
			files[n] = a
			n += 1
	if Duel.active and not seed_given:
		chosen = Duel.PRESET_SEED
	if war_url:
		home_url = url
		url = war_url
	if Rivalry.round_no == 2 and Rivalry.dice >= 0:
		chosen = Rivalry.dice
	if WhatIf.on:
		chosen = int(WhatIf.kept.seed)
		field = WhatIf.kept.field.duplicate()
	seed(chosen)
	luck_seed = chosen
	print("SEED ", chosen)      # same seed: same land, same men, same nerves
	if fight:
		field = [str(fight.map), str(fight.size)]
	if Relief.on and not map_given and not fight:
		field[0] = "ford"
	World.choose(field[0], field[1])
	Siege.on = field[0] == "keep" and not fight
	if Siege.on or fight:
		Relief.on = false
	# the keep has its own two ready armies: one to hold it, one to storm it
	for team in 2:
		if team >= n and Siege.on:
			files[team] = "res://armies/siege_%s.json" % ("hold" if team == Siege.DEF else "storm")
		elif team >= n and files[team].get_file().begins_with("siege_"):
			files[team] = ["res://armies/wall.json", "res://armies/hammer.json"][team]
	Works.clear()
	Land.survey()
	works_view = WorksView.new()
	add_child(works_view)
	add_child(World.new())
	seed(chosen)            # however many trees it planted, the men find the dice as they were
	fx = Fx.new()
	add_child(fx)
	combat = Combat.new()
	moments = Moments.new(self)
	combat.men = men
	combat.fx = fx
	blows = CombatShow.new(combat, fx)
	grid = Grid.new(men)
	combat.grid = grid
	add_child(combat)
	tricks = Tricks.new()
	tricks.game = self
	tricks.combat = combat
	tricks.fx = fx
	combat.tricks = tricks
	add_child(tricks)
	lull = Lull.new()
	lull.game = self
	care = Care.new()
	care.game = self
	combat.care = care
	march = March.new()
	march.game = self
	siege = Siege.new()
	siege.game = self
	relief = Relief.new()
	relief.game = self
	accord = Accord.new()
	accord.game = self
	accord.unasked = terms
	add_child(accord)
	combat.banner_down.connect(func(v: Unit) -> void:
		var fate := "%s's standard has fallen!" % armies[v.team].name
		hud.say(v.team, "", "%s’s standard fallen" % armies[v.team].name, "event")
		for team in 2:
			command.news(team, fate))
	command = Command.new()
	command.game = self
	add_child(command)
	command.arrived.connect(func(team: int, o: Dictionary, status: String, detail: String) -> void:
		var no := int(o.get("no", 0))
		if _tracked_orders.has(no):
			input_log.append({"tick": ticks, "effective_tick": ticks, "side": War.SIDE[team], "kind": "order_arrived", "order_no": no, "status": status, "detail": detail}))
	intent = Intent.new()
	intent.game = self
	add_child(intent)
	duel = Duel.new()
	add_child(duel)
	command.sent.connect(intent.heard)
	command.sent.connect(_messenger)
	hud = Hud.new()
	add_child(hud)
	hud.after.connect(evening._after)
	if OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args():
		_touch_ui = Touch.new()      # fingers become the mouse the rest of the game expects
		_touch_ui.game = self
		add_child(_touch_ui)
	if realm:
		hud.no_choice()
	armies = [{}, {}]
	for team in 2:
		_deploy(team, _load_army(files[team]))
		armies[team].path = files[team]
		armies[team].stamp = FileAccess.get_modified_time(files[team])
	cam = StoryCamera.new()
	add_child(cam)
	# no war room beside the game (a phone): the game keeps the seats itself
	var local := not url and not (shot_dir or quick or n > 0) and (OS.has_feature("mobile") or OS.has_feature("alone") or "--local" in OS.get_cmdline_user_args())
	# a second try keeps its own seats: the war room is not told, and nobody is asked to plan
	if url or local or WhatIf.on:
		war = LocalWar.new() if local or WhatIf.on else War.new()
		Front.phone = local and not WhatIf.on
		war.base = url
		add_child(war)
		war.plans.connect(_plans)
		war.answered.connect(_answer)
		war.told.connect(campaign._realm_says)
		war.sworn.connect(accord.hear)
		if not realm:
			war.phase("lobby")
		war.tell("land", {"red": Land.told(0), "blue": Land.told(1)})
		if WhatIf.on:
			war.tell("about", {"credits": int(WhatIf.kept.purse), "ready": {War.SIDE[1 - WhatIf.side]: true}})
			# a ready army may cost a few credits over the purse; as it stood must stay allowed
			war.room.credits = maxi(war.room.credits, int(WhatIf.kept.cost[WhatIf.side]))
	if war_url:
		war_bar = WarBar.new()
		add_child(war_bar)
		war_bar.leave.connect(evening._leave_war)
	if realm:
		if fight:
			campaign._realm_battle()
		else:
			campaign._open_map()
	elif (shot_dir or quick or n > 0) and not url:
		evening._go()
	else:
		evening._open_lobby()

# ---------------------------------------------------------------- the front page, and what follows a battle

static func price(kind: String) -> int:
	if shop.is_empty():
		shop = JSON.parse_string(FileAccess.get_file_as_string("res://prices.json"))
	return int(shop.prices.get(kind, 0))
static var shop := {}

static func works_price(w: Dictionary) -> int:
	price("")
	if Siege.on:       # engines and works come out of their own build credits
		return 0
	return ceili(float(shop.works.get(w.get("type"), 0)) * (1.0 if w.get("type") in ["mantlet", "ladder", "ram", "belfry"] else float(w.get("length", 4.0))))

# ---------------------------------------------------------------- a whole war

# ---------------------------------------------------------------- the war room
func _plans(red: Variant, blue: Variant) -> void:
	if started or camp:
		return
	var sent := [red, blue]
	if WhatIf.on:
		_try_again(sent[WhatIf.side])
		return
	for team in 2:
		var p = sent[team]
		var mark := JSON.stringify(p)
		if typeof(p) != TYPE_DICTIONARY or mark == plan_seen[team]:
			continue
		plan_seen[team] = mark
		led[team] = true
		p.advance_after = 0.0
		_deploy(team, p)
		evening._tell_lobby(team)
	lobby.set_links(war.links[0], war.links[1])
	lobby.set_pages(war.pages)
	lobby.set_hired(war.hired)
	lobby.set_purse(war.purse)
	lobby.set_deploy_only(Duel.deploy_only or war.deployment_only, true)
	for team in 2:
		evening._tell_lobby(team)
	if war.purse > 0 and war.purse != Lobby.purse:
		Lobby.purse = war.purse
		_fill_out()
	if front:
		front.saved = war.saved
		front.records = war.records
		front.meetings = war.meetings
		return
	if auto and led[0] and led[1]:
		evening._go()
		return
	evening._flow()

# a second try: the player changes his army, and the battle begins as soon as he is ready
func _try_again(mine: Variant) -> void:
	var team := WhatIf.side
	if WhatIf.watching:
		replay = ReplayScript.new()
		replay.take(WhatIf.kept.inputs)
		if not WhatIf.back.is_empty():
			replay.up_to(int(WhatIf.back.nth), int(WhatIf.back.tick))
		elif not WhatIf.clip.is_empty():
			replay.until = int(WhatIf.clip.from)
		evening._go()
	elif typeof(mine) == TYPE_DICTIONARY:
		mine.advance_after = 0.0
		_deploy(team, mine)
		evening._go()
	elif not camp and war.pages[team] != "":
		lobby.camp.emit(team)

func _answer(orders: Dictionary, parley: Array) -> void:
	if over or not started:
		return
	for team in 2:
		if not led[team]:
			continue
		for o in orders.get(War.SIDE[team], []):
			var clean := Command.clean(o)
			if clean.when.is_empty():
				command.send(team, clean)
				_tracked_orders[command.sent_count] = true
				input_log.append({"tick": ticks, "side": War.SIDE[team], "kind": "order", "order_no": command.sent_count, "data": o, "share": _share(team, clean.who)})
			else:
				command.keep(team, clean)
				input_log.append({"tick": ticks, "side": War.SIDE[team], "kind": "order", "order_no": 0, "data": o})
			print("ORDER t=%d %s: %s %s \"%s\"" % [battle_time(), armies[team].name, o.who, o.do, o.say])
	for p in parley:
		var team := War.SIDE.find(p.side)
		if team < 0 or not led[team]:
			continue
		input_log.append({"tick": ticks, "side": War.SIDE[team], "kind": "parley", "data": {"kind": str(p.kind), "words": str(p.words), "end": p.end}})
		hud.say(team, armies[team].name, str(p.words), "parley")
		if reins and team != reins.team and p.kind in ["ask_quarter", "demand_surrender", "offer_truce"]:
			reins.offered(str(p.words))
		print("PARLEY t=%d %s [%s] \"%s\"" % [battle_time(), armies[team].name, p.kind, p.words])
		if typeof(p.end) == TYPE_DICTIONARY:
			verdict._finish(War.SIDE.find(p.end.winner) if p.end.winner else -1, str(p.end.how))
			return

# how much of what he has left this order is for
func _share(team: int, who: Array) -> float:
	var up_now := men.filter(func(u: Unit) -> bool: return u.team == team and u.alive() and not u.safe and u.state != "flee")
	return snappedf(up_now.filter(func(u: Unit) -> bool: return command.listens(u, who)).size() / maxf(up_now.size(), 1.0), 0.01)

# the middle of a company still on its feet
func centre(team: int, group: String) -> Vector3:
	if _centres_at != ticks:
		_centres_at = ticks
		_centres.clear()
	var key := "%d:%s" % [team, group]
	if _centres.has(key):
		return _centres[key]
	var sum := Vector3.ZERO
	var n := 0
	if companies.has(key):
		for u: Unit in companies[key].men:
			if u.alive() and u.state != "flee":
				sum += u.position
				n += 1
	var mid: Vector3 = sum / n if n else Vector3(0, 0, -9.0 if team == 0 else 9.0)
	_centres[key] = mid
	return mid

func _floor(at: Vector3) -> float:
	return World.ground(at.x, at.z) + Works.height(at.x, at.z)

func on_field(at: Vector3) -> Vector3:
	return Land.open_near(Vector3(clampf(at.x, -World.half - 2.0, World.half + 2.0), 0, clampf(at.z, -World.edge + 2.0, World.edge - 2.0)))

func banner_near(u: Unit, far: float) -> bool:
	for o: Unit in grid.banners[u.team]:
		if o.alive() and o.state != "flee" and o.position.distance_to(u.position) < far:
			return true
	return false

func battle_time() -> float:
	return maxf(0.0, clock - 4.0)

func standing(team: int) -> int:
	var n := 0
	for u in men:
		if u.team == team and u.alive() and not u.safe and (u.state != "flee" or u.feigning()):
			n += 1
	return n

const PLURAL := {"surgeon": "surgeons", "carpenter": "carpenters", "shield": "shields", "sword": "swordsmen", "pike": "pikes", "archer": "archers", "halberd": "halberds", "horse": "horsemen", "knight": "knights", "crossbow": "crossbows", "javelin": "javelins", "axe": "axemen", "lancer": "lancers", "levy": "levies", "standard": "standard bearers", "heavy_spear": "heavy spearmen", "sergeant": "sergeants", "spearman": "spearmen", "netman": "net fighters", "drummer": "drummers", "berserker": "berserkers", "firepot": "fire-pot throwers", "ballista": "ballistae"}
var first_break := {}       # team -> [company, seconds]

# ---------------------------------------------------------------- armies
func _load_army(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("units")) != TYPE_ARRAY:
		push_error("not an army file: " + path)
		return {"commander": "Nobody", "units": []}
	return data

# the ready armies are written for 1000 credits; with more to spend a second line stands behind the first
func _grown(army: Dictionary) -> Dictionary:
	var worth := 0
	for e in army.units:
		worth += price(str(e.get("type"))) * int(e.get("count", 1))
	if Lobby.purse <= 1000 or worth > (1700 if army.get("siege") else 1050) or not lobby:
		return army
	var out := army.duplicate(true)
	for e in army.units:
		var more := int(int(e.get("count", 1)) * (Lobby.purse / 1000.0 - 1.0))
		if more > 0:
			var second: Dictionary = e.duplicate()
			second.count = more
			second.z = minf(28.0, float(e.get("z", 8.0)) + 7.0)
			out.units.append(second)
	# more men, so more to do before a claim that counts heads comes true
	if typeof(out.get("predict")) == TYPE_DICTIONARY and out.predict.has("at_least"):
		out.predict.at_least = mini(200, roundi(int(out.predict.at_least) * Lobby.purse / 1000.0))
	return out

# another purse: the armies nobody leads change with it
func _fill_out() -> void:
	for team in 2:
		if not led[team]:
			_deploy(team, _grown(_load_army(files[team])))
			armies[team].path = files[team]
			armies[team].stamp = FileAccess.get_modified_time(files[team])
			evening._tell_lobby(team)

# entries are {"type", "group", "x", "z", "count", "gap"}: x runs along the line, z is
# how far back from the middle of the field.
func _dismiss(team: int) -> void:
	lod.forget(men, team)
	for u in men.duplicate():
		if u.team == team:
			men.erase(u)
			of.erase(u)
			u.queue_free()
	for u in men:
		u.target = null
	for key in companies.keys():
		if companies[key].team == team:
			companies.erase(key)
	command.clear(team)

func _deploy(team: int, army: Dictionary) -> void:
	if WhatIf.on and team != WhatIf.side:      # the other army stands as it stood
		army = WhatIf.kept.armies[team].duplicate(true)
	_dismiss(team)
	if Relief.on and team == Relief.DEF:
		army = relief.prepare(army)
	Luck.start(luck_seed + 1)       # the same luck in men for both sides
	var zone := Siege.zone(team)
	var count := 0
	var cost := 0
	var asked := 0
	var had := {}
	var side := -1.0 if team == 0 else 1.0
	Works.clear(team)
	if typeof(army.get("works")) == TYPE_ARRAY:
		for w in army.works:
			if typeof(w) == TYPE_DICTIONARY and Works.add(w, team):
				cost += works_price(w)
	Land.works()
	for e in army.units:
		if typeof(e) != TYPE_DICTIONARY or not Unit.KINDS.has(e.get("type")):
			continue
		var many := clampi(int(e.get("count", 1)), 1, 40)
		var gap := clampf(float(e.get("gap", 1.3)), 0.9, 6.0)
		asked += many
		var z0 := clampf(float(e.get("z", 8.0)), zone.lo, zone.hi)
		var max_z := maxf(28.0, World.edge - Land.gap() - 1.0)
		var turn_deg := clampf(float(e.get("turn", 0.0)), -180.0, 180.0)
		var turned := absf(turn_deg) > 0.01
		var turn_rad := deg_to_rad(turn_deg)
		var face_dir := Command.facing(team, turn_rad) if turned else Vector3(0, 0, 1.0 if team == 0 else -1.0)
		var along_dir := Command.facing(team, turn_rad + PI / 2.0) if turned else Vector3.ZERO
		# more than the field is wide stands in ranks, and nobody is put off the end of it
		var cols := clampi(int(zone.half * 2.0 / gap) + 1, 1, many)
		var spare := maxf(zone.half - (cols - 1) * gap / 2.0, 0.0)
		var middle := clampf(float(e.get("x", 0.0)), -zone.half if turned else -spare, zone.half if turned else spare)
		var pivot := Vector3(middle * side, 0, side * (z0 + Land.gap()))
		for i in many:
			if count >= MAX_MEN:
				break
			count += 1
			cost += price(e.type)
			var lot := "%s %s" % [e.type, e.get("group", "main")]      # counted in his company, or the first company named is the bravest
			had[lot] = had.get(lot, 0) + 1
			var u := Unit.new()
			add_child(u)
			u.build(team, e.type, had[lot])
			u.group = str(e.get("group", "main")).left(16)
			var rank := i / cols
			var x: float
			var z: float
			if turned:
				var dx := (i % cols - (mini(cols, many - rank * cols) - 1) / 2.0) * gap
				var dz := rank * gap
				var at := pivot + along_dir * dx - face_dir * dz
				x = clampf(at.x * side, -zone.half, zone.half)
				z = clampf(at.z * side - Land.gap(), zone.lo, max_z)
			else:
				x = clampf(middle + (i % cols - (mini(cols, many - rank * cols) - 1) / 2.0) * gap, -zone.half, zone.half)
				z = minf(z0 + rank * gap, max_z)
			u.position = Land.open_near(Vector3(x * side + Luck.between(-0.08, 0.08), 0, side * (z + Land.gap()) + Luck.between(-0.08, 0.08)), u.mounted)
			u.position.y = _floor(u.position)
			u.at = u.position
			u.old_at = u.position
			u.was_at = u.position
			u.lane = u.position
			if turned:
				u.rotation.y = atan2(face_dir.x, face_dir.z)
				u.watch = face_dir
			else:
				u.rotation.y = 0.0 if team == 0 else PI
			u.facing = u.rotation.y
			u.old_facing = u.rotation.y
			men.append(u)
			var key := "%d:%s" % [team, u.group]
			if not companies.has(key):
				companies[key] = {"team": team, "name": u.group, "men": [], "front": 0.0, "broken": false,
					"face": face_dir, "drawn": face_dir, "mid": Vector3.ZERO, "flank": 0.0, "shaken": 0.0, "why": "", "engaged": 0, "at_hand": 0.0, "pressed": false, "aid": false, "aid_at": Vector3.INF, "fire": -99.0, "shot_from": Vector3.INF, "alarm": false, "turn": {}, "gone": -1}
			companies[key].men.append(u)
			of[u] = companies[key]
			u.wing = Command.wing_of(x)
	if count < asked:
		print("LEFT OUT %d of %d men: at most %d a side" % [asked - count, asked, MAX_MEN])
	for c in companies.values():
		if c.team == team:
			var mean := 0.0
			for u: Unit in c.men:
				mean += u.position.dot(c.drawn) / c.men.size()
			for u: Unit in c.men:
				u.depth = mean - u.position.dot(c.drawn)
	var name := str(army.get("commander", "Unnamed")).left(40)
	if armies[1 - team].get("name", "") == name:      # two of one name: the chronicle must tell them apart
		name += " (%s)" % War.SIDE[team]
	armies[team] = {"name": name, "says": str(army.get("says", "")).left(160), "expects": str(army.get("expects", "")).left(Room.EXPECTS_LIMIT), "men": count, "cost": cost, "advance": clampf(float(army.get("advance_after", 2.0)), 0.0, 40.0), "path": "", "stamp": 0, "raw": army}
	command.learn(team, army.get("rules"))
	if accord:
		accord.planned(team, army.get("tent"))

# ---------------------------------------------------------------- orders
# The army file is the radio: change "orders" during the battle and the men in
# that group hear it a moment later.

func _read_orders() -> void:
	for team in 2:
		var a: Dictionary = armies[team]
		if led[team] or not a.path:
			continue
		var stamp := FileAccess.get_modified_time(a.path)
		if stamp == a.stamp:
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(a.path))
		if typeof(data) != TYPE_DICTIONARY or typeof(data.get("orders")) != TYPE_DICTIONARY:
			continue        # half-written file: look again next second
		a.stamp = stamp
		for group in data.orders:
			var o = data.orders[group]
			var full: Dictionary = o if typeof(o) == TYPE_DICTIONARY else {"do": str(o)}
			full.who = str(group).left(16)
			full.say = str(full.get("say", "%s, %s!" % [full.who, str(full.get("do", "")).replace("_", " ")]))
			command.send(team, Command.clean(full))
			input_log.append({"tick": ticks, "side": War.SIDE[team], "kind": "order", "order_no": command.sent_count, "data": full})

# ---------------------------------------------------------------- minds

# For whoever reads the log afterwards: every 2 seconds, where each company was and what it was about.
# [second, side, company, men, side, ahead, metres left to walk, metres to the nearest enemy, doing, under arrows]
var tracks: Array = []

# sworn men: pressed past bearing they stand and fight where others run
const SWORN := ["knight", "sergeant", "standard", "berserker", "axe"]

func _down(p: Dictionary) -> void:
	if p.type in ["wall", "tower", "ladder"]:
		for u in men:
			if u.alive() and u.position.y - _floor(u.position) > 1.2:
				u.slide = Vector3.ZERO
				combat.hurt(u, 22.0, Vector3.DOWN, "%d %s" % [1 - p.team, p.type])
				if u.alive() and u.state != "down":
					u.knock_down(1.2)
	fx.sound("charge", Vector3(p.x, 0, p.z))
	if p.type == "gate":
		for i in 3:
			fx.gate_dust(Vector3(p.x, 0, p.z + p.deep + i * 0.6), p.half)
		fx.sound("roar", Vector3(p.x, 0, p.z))
	var viewer: int = int(reins.team) if reins != null else -1
	var whose: String = "Their" if viewer >= 0 and viewer != int(p.team) else ("%s's" % armies[int(p.team)].name if viewer < 0 else "Your")
	hud.say(1 - int(p.team), "", "%s %s broken through" % [whose, str(p.type)], "event")
	for team in 2:
		command.news(team, "%s's %s broken through" % [armies[p.team].name, p.type])

# Looks only: a pennant rides from the general to the company, arriving when the order does
func _messenger(team: int, o: Dictionary) -> void:
	if not started or over or command.runners.is_empty():
		return
	var middle := Vector3.ZERO
	var there := Vector3.ZERO
	var n := 0
	var m := 0
	for u in men:
		if u.team == team and u.alive():
			middle += u.position
			n += 1
			if command.listens(u, o.who):
				there += u.position
				m += 1
	if m == 0:
		return
	var from: Vector3 = middle / n + Vector3(0, 0, -9.0 if team == 0 else 9.0)
	fx.messenger(team, from, there / m, clock, float(command.runners.back()[0]))
	if o.do == "charge":
		fx.sound("call", from)

# ---------------------------------------------------------------- loop
var _run_speed := 1.0       # what a pause goes back to
var _leave_asked := -10000

func pause() -> void:
	if speed > 0.0:
		_run_speed = speed
		speed = 0.0
	else:
		speed = _run_speed

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var leading := reins != null and not over      # a slip of the hand should not end his battle
		match event.physical_keycode:
			KEY_F9:
				if started:
					preload("res://capture.gd").grab(self)
					hud.say(0, "", "Noted. That moment is kept.", "event")
			KEY_R:
				if not realm and not leading:
					evening._after("again")
			KEY_C:
				if not leading:      # nothing takes the view away from a man who is commanding
					cam.manual = false
			KEY_G: hud.say(0, "", "Picture quality: %s. G for the next." % Quality.turn(), "event")
			KEY_TAB: intent.visible = started and not intent.visible
			KEY_SPACE: pause()
			KEY_1: speed = Reins.slow()
			KEY_2: speed = 1.0
			KEY_3: speed = 2.5
			KEY_ESCAPE:
				if MomentBook.open and MomentBook.open.state != "rest":
					MomentBook.open.leave()
					return
				if leading and not OS.has_feature("mobile") and Time.get_ticks_msec() - _leave_asked > 3000:
					_leave_asked = Time.get_ticks_msec()
					hud.say(0, "", "Escape again to leave the battle.", "event")
				elif ((over or war != null) and not realm) or OS.has_feature("mobile"):
					evening._after("menu")      # a phone's back gesture should never close the game
				else:
					get_tree().quit()

var _pace_sent := 1.0       # the speed the war room last heard about
var _pace_wait := 0.0

func _process(delta: float) -> void:
	# the ticks stop while he pauses, so say so here: an AI general gets no extra time to think
	var building := evening._is_raising()
	_pace_wait -= delta
	if war and started and not over and not building and (duel == null or not duel.is_revealing()) and _pace_wait <= 0.0 and (speed != _pace_sent or speed != 1.0):
		_pace_wait = 0.5
		_pace_sent = speed
		war.report(command.report(0), command.report(1), battle_time(), accord.exchange_wire(), speed)
	# a slow machine gets a slower battle, never a different one
	var real := minf(delta, 0.05) if not shot_dir else 1.0 / 30.0
	var step := minf(delta, 0.05) * speed
	if measure_s > 0.0 and started and not over and not building:
		_measure_frames_ms.append(delta * 1000.0)
	if shot_dir:
		step = 1.0 / 30.0
	if started:
		if replay and replay.seeking(self):      # on the way to the moment he chose
			var until := Time.get_ticks_msec() + 60
			while replay.seeking(self) and Time.get_ticks_msec() < until:
				_advance(TICK * 5.0 if ticks + 5 < replay.until else TICK)
			if not replay.seeking(self):
				hud.hint("")
				if not replay.live and not over and MomentBook.open:
					moments.show(WhatIf.clip)
					MomentBook.open.shown()
			elif not WhatIf.clip.is_empty():
				return      # the book is before it and has its own bar: no time spent on drawing
			else:
				hud.hint("Going to %s…  %d s" % [WhatIf._at(replay.until / 30.0 - 4.0), battle_time()])
		elif (duel == null or not duel.is_revealing()) and not building:
			_advance(step)
			if moments.play() and MomentBook.open:
				MomentBook.open.over()
	else:
		orders_timer -= delta
		if orders_timer <= 0.0:
			orders_timer = 0.5
			if war:
				war.poll()
	cam.follow(real, men, clock, not over)
	Unit.eye = cam.global_position
	Unit.now = clock
	lod.draw(men, cam, real if building else step)
	if building:
		raising.advance(real, lod.near, cam)
	for team in 2:
		if up[team] != armies[team].get("shown", -1):
			armies[team].shown = up[team]
			hud.score(team, armies[team].name, up[team], armies[team].men)
	if shots and clock >= shots[0]:
		shots.pop_front()
		_shoot.call_deferred()

# run whole ticks, then draw everyone part of the way to where the last one put him
func _advance(step: float) -> void:
	for u in men:
		if u.alive():
			u.position = u.at
			u.rotation.y = u.facing
	owed += step
	while owed >= TICK - 1e-9:
		owed -= TICK
		for u in men:
			u.old_at = u.position
			u.old_facing = u.rotation.y
		_tick()
	owed = maxf(owed, 0.0)
	var part := clampf(owed / TICK, 0.0, 1.0)
	for u in men:
		u.late = owed
		if u.alive():
			u.at = u.position
			u.facing = u.rotation.y
			u.position = u.old_at.lerp(u.at, part)
			u.rotation.y = lerp_angle(u.old_facing, u.facing, part)
		else:
			u.position.y = _floor(u.position)
	combat.draw(owed)

func _tick() -> void:
	ticks += 1
	seed(hash([luck_seed, ticks]))
	clock = ticks * TICK
	if ticks == 420:
		hud.hint("")
	fighting = clock > 4.0
	grid.build()
	if fighting and not over:
		soldier._think()
		if duel:
			duel.tick(self)
		if ticks % 15 == 0:
			_read_orders()
			nerve._muster()
			soldier._stare(0.5)
			care.tick(0.5)
			march.tick()
			accord.tick(0.5)
			lull.tick(0.5)
			command.tick()
			if (Siege.on or siege.engines) and not over:
				siege.slow(0.5)
			if Relief.on and not over:
				relief.tick(0.5)
		elif ticks % 15 == 3:
			herald.tick(self)      # only looks on, so it can have a tick with less to do
			moments.tick()
		elif war and ticks % 15 == 7:
			# on a tick of its own: the half-second's work is felt when it all lands on one frame
			war.report(command.report(0), command.report(1), battle_time(), accord.exchange_wire(), speed)
	# neither army always gets the first blow
	var n := men.size()
	for i in n:
		var u := men[i if ticks % 2 else n - 1 - i]
		if fighting:
			soldier._act(u, TICK)
		u.carry(TICK)
	if fighting:
		tricks.tick(TICK)
		if (Siege.on or siege.engines) and not over:
			siege.tick(TICK)
	if Works.pieces:
		if ticks % 8 == 0:
			soldier._tread()
		if Land.works_stale():
			Land.works()
	soldier._separate(TICK)
	var bare := Works.pieces.is_empty()
	for u in men:
		if u.alive():
			var at := u.position
			var y := World.ground(at.x, at.z) if bare else _floor(at)
			if y != at.y:
				u.position.y = y
	combat.fly(TICK)
	up = [0, 0]
	for u in men:
		var how := u.state
		if how != "dead" and how != "gone" and not u.safe and (how != "flee" or u.feigning()):
			up[u.team] += 1
	if fighting and not over:
		if measure_s > 0.0 and _measure_contact_s < 0.0 and combat.quiet == 0.0 and battle_time() > 0.5:
			_measure_contact_s = battle_time()
		if measure_s > 0.0 and battle_time() >= measure_s:
			_emit_measure()
			get_tree().quit()
			return
		if up[0] == 0 or up[1] == 0:
			verdict._finish(-1 if up[0] == up[1] else (0 if up[0] > 0 else 1), "field" if up[0] != up[1] else "draw")
	if fighting and not over and ticks % 30 == 11 and not (replay and replay.active and not replay.live):
		for who in generals:
			if who:
				who.tick()
	if replay and replay.active and fighting and not over:
		replay.step(self)
	if drill and fighting and not over:
		drill.step()

func _emit_measure() -> void:
	var wall_s := maxf(0.001, (Time.get_ticks_usec() - _measure_start_usec) / 1000000.0)
	var samples := _measure_frames_ms.duplicate()
	samples.sort()
	var n := samples.size()
	var p50: float = samples[mini(n - 1, int(n * 0.50))] if n > 0 else 0.0
	var p95: float = samples[mini(n - 1, int(n * 0.95))] if n > 0 else 0.0
	var p99: float = samples[mini(n - 1, int(n * 0.99))] if n > 0 else 0.0
	var mx: float = samples[n - 1] if n > 0 else 0.0
	var payload := {
		"ticks": ticks,
		"battle_s": snappedf(battle_time(), 0.01),
		"wall_s": snappedf(wall_s, 0.001),
		"ticks_per_sec": snappedf(float(ticks) / wall_s, 0.01),
		"frames": n,
		"frame_p50_ms": snappedf(p50, 0.01),
		"frame_p95_ms": snappedf(p95, 0.01),
		"frame_p99_ms": snappedf(p99, 0.01),
		"frame_max_ms": snappedf(mx, 0.01),
		"static_peak_mb": snappedf(float(OS.get_static_memory_peak_usage()) / 1048576.0, 0.01),
		"first_contact_s": snappedf(_measure_contact_s, 0.01) if _measure_contact_s >= 0.0 else null,
	}
	print("MEASURE ", JSON.stringify(payload))

func _shoot() -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/v2-%d.png" % [shot_dir, int(clock)]
	get_viewport().get_texture().get_image().save_png(path)
	var states := {}
	for u in men:
		states[u.state] = states.get(u.state, 0) + 1
	print("SHOT t=", int(clock), " fps=", Engine.get_frames_per_second(), " men=", men.size(), " ", states)
	if shots.is_empty():
		get_tree().quit()
