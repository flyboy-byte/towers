extends Node3D
# Two armies, placed by whoever wrote the file. Commanders can send orders while
# they fight (edit the file); otherwise every man decides for himself.

const MAX_MEN := 300        # per side; past about 100 a slow machine plays it in slow motion

var men: Array[Unit] = []
var armies: Array = []
var cam: StoryCamera
var fx: Fx
var combat: Combat
var tricks: Tricks
var clock := 0.0
var fighting := false
var speed := 1.0
var hud: Hud
var lobby: Lobby
var command: Command
var intent: Intent
var duel: Duel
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
var flowing := false
static var realm := false        # a whole war, one battle at a time
static var fight := {}           # the battle the war room has handed us
static var fought := 0           # the last one we finished
var map_view: CanvasLayer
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
var joining: Connect        # what to paste into an AI of your own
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
var replay: RefCounted      # optional --replay=<inputs.json> for headless deterministic rerun (preload avoids needing class cache rebuild)
const ReplayScript := preload("res://replay.gd")
var input_log: Array = []   # orders/parley with tick injected and effective_tick when delivered
var _tracked_orders := {}   # order_no -> true for orders logged from _answer/replay
var replay_checks: Array = []
var _parted := false        # said once that a battle watched again has gone its own way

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
		elif a.begins_with("--replay="):
			replay = ReplayScript.load_file(a.trim_prefix("--replay="))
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
	combat.men = men
	combat.fx = fx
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
		hud.say(v.team, "", fate, "event")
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
	hud.after.connect(_after)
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
	var local := not url and not (shot_dir or quick or n > 0) and (OS.has_feature("mobile") or "--local" in OS.get_cmdline_user_args())
	# a second try keeps its own seats: the war room is not told, and nobody is asked to plan
	if url or local or WhatIf.on:
		war = LocalWar.new() if local or WhatIf.on else War.new()
		Front.phone = local and not WhatIf.on
		war.base = url
		add_child(war)
		war.plans.connect(_plans)
		war.answered.connect(_answer)
		war.told.connect(_realm_says)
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
		war_bar.leave.connect(_leave_war)
	if realm:
		if fight:
			_realm_battle()
		else:
			_open_map()
	elif (shot_dir or quick or n > 0) and not url:
		_go()
	else:
		_open_lobby()

func _open_lobby() -> void:
	hud.visible = false
	if not Front.seen and Duel.before:      # First Crossing is over: its rules and its purse go with it
		Duel.active = false
		Duel.deploy_only = false
		Front.purse = Duel.before.credits
		Lobby.purse = Duel.before.credits
		field[1] = Duel.before.size
		Duel.before = {}
		if war:
			war.tell("about", {"credits": Front.purse})
	lobby = Lobby.new()
	add_child(lobby)
	var found := []
	for f in DirAccess.get_files_at("res://armies"):
		if f.ends_with(".json"):
			found.append("res://armies/" + f)
	lobby.setup(found, files)
	lobby.setup_field(field[0], field[1])
	lobby.field_picked.connect(func(map: String, size: String) -> void:
		field = [map, size]
		Front.going = false
		get_tree().reload_current_scene())
	for team in 2:
		_tell_lobby(team)
	lobby.picked.connect(func(team: int, path: String) -> void:
		files[team] = path
		led[team] = false
		_deploy(team, _grown(_load_army(path)))
		armies[team].path = path
		armies[team].stamp = FileAccess.get_modified_time(path)
		_tell_lobby(team))
	lobby.fight.connect(_go)
	lobby.led_by.connect(func(_who: Array) -> void: _tell_leads())
	lobby.purse_picked.connect(func(n: int) -> void:
		war.tell("about", {"credits": n})
		for team in 2:
			led[team] = false
			plan_seen[team] = "")
	lobby.deploy_only_picked.connect(func(on: bool) -> void:
		Duel.deploy_only = on
		if war:
			war.tell("about", {"deployment_only": on}))
	lobby.set_deploy_only(Duel.deploy_only, war != null)
	lobby.summon.connect(func(team: int, who: String) -> void:
		if who == "":
			led[team] = false
			plan_seen[team] = ""
		war.tell("about", {"call": {"side": War.SIDE[team], "who": who}}))
	lobby.camp.connect(_open_camp.bind(found))
	_tell_leads()
	if war and not Front.seen and not auto and not WhatIf.on:      # nobody is there to press its buttons
		_open_front(found)

# ---------------------------------------------------------------- the front page, and what follows a battle
func _open_front(found: Array) -> void:
	front = Front.new()
	front.maps = Lobby.FIELD_MAPS
	front.labels = Lobby.FIELD_MAP_LABELS
	lobby.visible = false
	add_child(front)
	front.by_hand.connect(func() -> void:
		Front.seen = true
		Front.going = false
		lobby.visible = true
		front.queue_free()
		front = null)
	front.go.connect(func(leads: Array) -> void:
		Duel.active = false
		Lobby.leads.assign(leads)
		# another field and other opponents each time, unless one was chosen
		var ready := found.filter(func(f: String) -> bool: return not f.get_file().begins_with("big_") and not f.get_file().begins_with("horde") and not f.get_file().begins_with("siege_"))
		ready.shuffle()
		for team in 2:
			if leads[team] == 0:
				files[team] = ready.pop_back()
		field[0] = Lobby.FIELD_MAPS[Front.land - 1] if Front.land > 0 else Lobby.FIELD_MAPS.pick_random()
		_again())
	front.first_crossing.connect(func(leads: Array, dep_only: bool) -> void:
		Duel.before = {"credits": Front.purse if Front.purse else Lobby.purse, "size": field[1]}
		Duel.active = true
		Duel.deploy_only = dep_only
		Lobby.leads.assign(leads)
		Lobby.purse = Duel.PRESET_CREDITS
		Front.purse = Duel.PRESET_CREDITS
		field = [Duel.PRESET_MAP, Duel.PRESET_SIZE]
		files = [Duel.RED_ARMY, Duel.BLUE_ARMY]
		_again())
	front.war_wanted.connect(func(what: Dictionary) -> void:
		war.ask("war", what, func(ok: bool, data: Dictionary) -> void:
			if not ok:
				front.say(str(data.get("error", "The war room does not answer.")))
				return
			war_url = str(data.url)
			realm = true
			fight = {}
			fought = 0
			get_tree().reload_current_scene.call_deferred()))

func _again() -> void:
	Front.seen = true
	Front.going = war != null
	get_tree().reload_current_scene()

# the battle just fought becomes round one; then one from the other side; then back again. Both plan afresh each time
func _next_round() -> void:
	if not war or Rivalry.round_no >= 3:
		return
	hud.rivalry("", "")
	var ok := true
	if not Rivalry.told:
		Rivalry.begin([armies[0].name, armies[1].name], _won, luck_seed)
		ok = await _ask_series({"action": "start", "study": Front.study})
		Rivalry.told = ok
	if ok:
		ok = await _ask_series({"action": "next", "to": Rivalry.round_no + 1})
	if not ok:          # everything stays as it was, so this can be tried again or left behind
		hud.rivalry("The war room does not answer.", "Try again")
		return
	Rivalry.round_no += 1
	Lobby.leads.reverse()
	files.reverse()
	_again()

# the room may still be hearing how the battle ended, so ask a few times
func _ask_series(what: Dictionary) -> bool:
	for i in 8:
		var got := [0]
		war.ask("about", {"series": what}, func(ok: bool, _data: Dictionary) -> void: got[0] = 1 if ok else -1)
		while got[0] == 0:
			await get_tree().process_frame
		if got[0] == 1:
			return true
		var until := Time.get_ticks_msec() + 400
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
	return false

func _after(what: String) -> void:
	var again_if := what == "tweak" or what == "watch" or what.begins_with("take:")
	if not again_if:
		WhatIf.stop()
	if what == "rivalry":
		_next_round()
		return
	if Rivalry.round_no > 0 and war:
		if Rivalry.round_no == 2:       # back to the sides they began on
			Lobby.leads.reverse()
			files.reverse()
		Rivalry.clear()
		war.ask("about", {"series": {"action": "stop"}}, func(_ok: bool, _data: Dictionary) -> void: _after(what))
		return
	if what == "swap":
		Lobby.leads.reverse()
		files.reverse()
	if again_if:
		if what == "watch":
			WhatIf.watch(self)
		else:
			WhatIf.start(self, int(what.get_slice(":", 1)) if what.begins_with("take:") else -1)
		Front.seen = true
		Front.going = false
		get_tree().reload_current_scene()
		return
	if what == "menu":
		Front.seen = false
		Front.going = false
		get_tree().reload_current_scene()
	else:
		_again()

func _leave_war() -> void:
	var home := War.new()
	home.base = home_url
	add_child(home)
	home.ask("war", {"stop": true}, func(_ok: bool, _data: Dictionary) -> void:
		war_url = ""
		realm = false
		fight = {}
		fought = 0
		Front.seen = false
		Front.going = false
		get_tree().reload_current_scene())

# from the front page or a rematch: the player places his men while the others plan, then it begins
func _flow() -> void:
	if not Front.going or started or camp or war.pages[0] == "":
		return
	if Front.purse and war.purse and war.purse != Front.purse:
		war.tell("about", {"credits": Front.purse})
		return
	if war.deployment_only != Duel.deploy_only or (war.study != null and war.study != Front.study):
		_tell_leads()
		return
	if not flowing:
		flowing = true
		lobby._call_generals()
		if Connect.wanted(war):
			joining = Connect.new()
			joining.game = self
			add_child(joining)
			joining.done.connect(func() -> void:
				joining.queue_free()
				joining = null
				_open_camps())
		else:
			_open_camps()
		return
	if lobby._missing().is_empty():
		_go()

func _open_camps() -> void:
	for team in 2:
		if Lobby.leads[team] == 1:
			lobby.camp.emit(team)

const LEADS := ["computer", "me", "friend", "agent", "sol", "sonnet", "opus"]

func _tell_leads() -> void:
	if war:
		var ready_map := {"red": led[0] or Lobby.leads[0] == 0, "blue": led[1] or Lobby.leads[1] == 0}
		# a second try tells its room who led the first time, so computers offer the same terms (and pitch the same tents)
		var who: Array = WhatIf.kept.leads if WhatIf.on else Lobby.leads
		war.tell("about", {
			"leads": {"red": LEADS[who[0]], "blue": LEADS[who[1]]},
			"ready": ready_map,
			"deployment_only": Duel.deploy_only,
			"study": Front.study,
			"mode": "first_crossing" if Duel.active else "standard",
		})

# the player buys and places his own men on the field itself
func _open_camp(team: int, found: Array) -> void:
	if camp or not war or war.pages[team] == "":
		return
	var was := cam.manual
	lobby.visible = false
	camp = Camp.new()
	camp.game = self
	camp.team = team
	camp.files = found.filter(func(f: String) -> bool: return not f.get_file().begins_with("big_") and not f.get_file().begins_with("horde"))
	add_child(camp)
	camp.done.connect(func(ready: bool) -> void:
		if WhatIf.on:
			WhatIf.chose(camp.army())
		camp.queue_free()
		camp = null
		cam.manual = was
		lobby.visible = true
		if ready:
			plan_seen[team] = ""        # what the war room holds is what fights
			war.poll()
		else:
			Front.going = false
		if WhatIf.on and not ready:      # thought better of it
			_after("menu")
		elif ready:
			pass
		elif not led[team]:
			_deploy(team, _grown(_load_army(files[team])))
			_tell_lobby(team)
		else:
			plan_seen[team] = "")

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

func _side_secret(team: int) -> bool:
	if started or war == null or realm or shot_dir or quick or WhatIf.on:
		return false
	if camp != null and camp.team == team:
		return false
	return not war.plans_revealed

func _sync_secret_visibility() -> void:
	var hide := [_side_secret(0), _side_secret(1)]
	WorksView.hide_teams = hide
	for u: Unit in men:
		u.visible = not hide[u.team]

func _tell_lobby(team: int) -> void:
	var secret := _side_secret(team)
	var locked: bool = led[team] or (war != null and war.plan_locked[team])
	if secret:
		lobby.show_side(team, {"secret": true, "locked": locked, "ai": led[team]})
	else:
		lobby.show_side(team, {"name": armies[team].name, "says": armies[team].says, "men": armies[team].men, "cost": armies[team].cost, "ai": led[team]})
	_sync_secret_visibility()

func _go() -> void:
	if started:
		return
	started = true
	if joining:
		joining.queue_free()
		joining = null
	WorksView.hide_teams = [false, false]
	for u: Unit in men:
		u.visible = true
	if lobby:
		lobby.queue_free()
		lobby = null
	if not WhatIf.on:        # a second try keeps the shields of the first
		Look.Banner.keys = {}
	if war and not WhatIf.on:
		for team in 2:
			var key := str(war.arms.get(War.SIDE[team], ""))
			if key != "":
				Look.Banner.keys[armies[team].name] = key
	var want_reveal: bool = not quick and not shot_dir and not realm and not WhatIf.on and duel != null and (Duel.active or (war != null and war.plans_revealed))
	if want_reveal:
		hud.visible = false
		duel.show_reveal(self, _begin_battle)
		return
	_begin_battle()

func _begin_battle() -> void:
	# the same men in the same order with the same dice, whatever happened on the start screen
	# (not a war, whose wounds are on the men already, nor relief, which changes an army as it is set down)
	if not quick and not realm and not Relief.on:
		WhatIf.level(self)
	elif not WhatIf.on:
		WhatIf.kept = {}
	men.assign(men.filter(func(u: Unit) -> bool: return u.team == 0) + men.filter(func(u: Unit) -> bool: return u.team == 1))
	for i in men.size():
		men[i].number = i
	grid.build()
	if not quick:
		hud.begin_chronicle(self)
	accord.begin()
	siege.begin()
	relief.begin()
	up = [standing(0), standing(1)]
	began = up.duplicate()
	lull.begin()
	if duel:
		duel.begin(self)
	herald = preload("res://herald.gd").new()
	Luck.start(luck_seed)
	if Men.on and not quick and replay == null and not WhatIf.on and DisplayServer.get_name() != "headless":
		works_view.sync()
		var shown_keeps := works_view.keeps if Siege.on else []
		if not works_view.bought.is_empty() or not shown_keeps.is_empty():
			var lead_team := -1
			if war and not WhatIf.watching:
				if not realm and not (Duel.deploy_only or war.deployment_only):
					for team in 2:
						if Lobby.leads[team] == 1 and led[team]:
							lead_team = team
							break
				else:
					var cmd_team := int(fight.get("command_team", -1))
					if cmd_team in [0, 1]:
						lead_team = cmd_team
			raising = Raising.new()
			add_child(raising)
			if raising.begin(works_view.bought, shown_keeps, men, fx, cam, lead_team, _open_battle):
				hud.visible = false
				intent.visible = false
				return
			raising = null
	_open_battle()

func _is_raising() -> bool:
	return is_instance_valid(raising) and not raising.is_queued_for_deletion() and raising.active()

func _open_battle() -> void:
	if measure_s > 0.0:
		_measure_start_usec = Time.get_ticks_usec()
		_measure_frames_ms.clear()
		_measure_contact_s = -1.0
	intent.visible = not quick
	hud.visible = true
	if war:
		var kept := {}
		for team in 2:
			var a: Dictionary = armies[team].raw
			kept[War.SIDE[team]] = {"name": armies[team].name, "cost": armies[team].cost, "units": a.units, "works": a.get("works", []), "rules": a.get("rules", [])}
		war.tell("about", {"seed": luck_seed, "map": field[0], "size": field[1], "armies": kept})
		war.phase("battle")
		if WhatIf.watching:
			pass        # nobody commands a battle that has been fought
		elif not realm and not (Duel.deploy_only or war.deployment_only):
			for team in 2:
				if Lobby.leads[team] == 1 and led[team] and not reins:
					reins = Reins.new()
					reins.game = self
					reins.team = team
					add_child(reins)
		else:
			var cmd_team := int(fight.get("command_team", -1))
			if cmd_team in [0, 1] and not reins:
				reins = Reins.new()
				reins.game = self
				reins.team = cmd_team
				add_child(reins)
	for team in 2:
		if armies[team].says:
			hud.say(team, armies[team].name, armies[team].says, "order")
	if not reins:
		hud.hint("drag: turn · wheel: zoom · C: story camera · 1 slow  2 normal  3 fast · Space: pause · Tab: plans · G: picture quality")

# ---------------------------------------------------------------- a whole war
func _open_map() -> void:
	hud.visible = false
	if ResourceLoader.exists("res://realm_view.gd"):
		map_view = load("res://realm_view.gd").new()
		add_child(map_view)
		if map_view.has_signal("length_picked"):
			map_view.length_picked.connect(func(len_name: String) -> void:
				if war:
					war.tell("about", {"length": len_name}))
		if map_view.has_signal("human_action"):
			map_view.human_action.connect(func(payload: Dictionary, cb: Callable) -> void:
				if war:
					war.ask("about", payload, cb)
				elif cb.is_valid():
					cb.call(false, {"error": "no war room"}))
		if "can_rematch" in map_view:
			map_view.can_rematch = home_url != ""
		if map_view.has_signal("again_wanted"):
			map_view.again_wanted.connect(func(who: Array, sz: String) -> void:
				if home_url == "":
					return
				var home := War.new()
				home.base = home_url
				add_child(home)
				home.ask("war", {"who": who, "size": sz}, func(ok: bool, data: Dictionary) -> void:
					if not ok:
						return
					war_url = str(data.url)
					realm = true
					fight = {}
					fought = 0
					get_tree().reload_current_scene.call_deferred()))
		if map_view.has_signal("leave_wanted"):
			map_view.leave_wanted.connect(_leave_war)

func _realm_says(data: Dictionary) -> void:
	if started:
		return
	if war_bar:
		war_bar.show_war(data)
	if map_view:
		map_view.show_realm(data.realm)
	if data.has("fight") and int(data.fight.id) != fought:
		if quick or not (map_view and map_view.has_method("ask_battle")):
			fight = data.fight
			fight["command_team"] = -1
			get_tree().reload_current_scene()
		else:
			map_view.ask_battle(data.fight, func(cmd_team: int) -> void:
				fight = data.fight
				fight["command_team"] = cmd_team
				get_tree().reload_current_scene())
	elif quick and data.realm.stage == "over":
		print("REALM ", data.realm.winner, " ", data.realm.lords)
		get_tree().quit()

func _realm_battle() -> void:
	for team in 2:
		var p: Dictionary = fight.plans[War.SIDE[team]]
		p.advance_after = 0.0
		if fight.has("lords"):
			var lname := str(fight.lords.get(War.SIDE[team], ""))
			if lname != "":
				p["commander"] = lname
		_deploy(team, p)
		led[team] = true
		armies[team].agent = fight.led[War.SIDE[team]]
	if fight.has("pages") and war:
		for team in 2:
			war.pages[team] = str(fight.pages.get(War.SIDE[team], ""))
		if int(fight.get("command_team", -1)) in [0, 1]:
			war.tell("about", {"command": War.SIDE[int(fight.command_team)]})       # his agent stands aside
	var w_left := [0, 0]
	if fight.has("wounded"):
		for team in 2:
			w_left[team] = int(fight.wounded.get(War.SIDE[team], 0))
	var w_shown := w_left.duplicate()
	for u in men:
		u.nerve = clampf(u.nerve + float(fight.nerve[War.SIDE[u.team]]), 0.05, 1.0)
		if w_left[u.team] > 0:
			u.hp = minf(u.hp, 65.0)
			w_left[u.team] -= 1
	hud.say(0, "", "The battle of %s" % fight.place, "event")
	for team in 2:
		if w_shown[team] > 0 and fight.has("lords"):
			hud.say(team, str(fight.lords.get(War.SIDE[team], "")), "%d survivors still carry wounds." % w_shown[team], "event")
	for rm in fight.get("rematches", []):
		if typeof(rm) == TYPE_DICTIONARY:
			var rline := "%s (%d men) face %s again!" % [str(rm.get("name", "Spared men")), int(rm.get("men", 0)), str(rm.get("spared_by", ""))]
			var rltr = rm.get("letter", null)
			if typeof(rltr) == TYPE_DICTIONARY and str(rltr.get("words", "")) != "":
				rline += " (%s wrote: “%s”)" % [str(rltr.get("from", "")), str(rltr.get("words", ""))]
			hud.say(0, "", rline, "event")
	_go()

# the war goes on: tell the room who is left, look at the field a while, then back to the map
func _realm_over(how: String) -> void:
	var left := {"red": {}, "blue": {}}
	var hurt := {"red": 0, "blue": 0}
	for u in men:
		if u.state != "dead" and not accord.kept(u):
			var side_key: String = War.SIDE[u.team]
			var side: Dictionary = left[side_key]
			side[u.kind] = side.get(u.kind, 0) + 1
			if u.hp < 70.0:
				hurt[side_key] = int(hurt[side_key]) + 1
	await get_tree().create_timer(0.2 if quick else 9.0).timeout
	war.tell("result", {"id": int(fight.id), "winner": War.SIDE[winner] if winner >= 0 else null, "how": how, "left": left, "wounded": hurt})
	await get_tree().create_timer(1.0).timeout
	fought = int(fight.id)
	fight = {}
	get_tree().reload_current_scene()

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
		_tell_lobby(team)
	lobby.set_links(war.links[0], war.links[1])
	lobby.set_pages(war.pages)
	lobby.set_hired(war.hired)
	lobby.set_purse(war.purse)
	lobby.set_deploy_only(Duel.deploy_only or war.deployment_only, true)
	for team in 2:
		_tell_lobby(team)
	if war.purse > 0 and war.purse != Lobby.purse:
		Lobby.purse = war.purse
		_fill_out()
	if front:
		front.saved = war.saved
		front.records = war.records
		front.meetings = war.meetings
		return
	if auto and led[0] and led[1]:
		_go()
		return
	_flow()

# a second try: the player changes his army, and the battle begins as soon as he is ready
func _try_again(mine: Variant) -> void:
	var team := WhatIf.side
	if WhatIf.watching:
		replay = ReplayScript.new()
		replay.take(WhatIf.kept.inputs)
		_go()
	elif typeof(mine) == TYPE_DICTIONARY:
		mine.advance_after = 0.0
		_deploy(team, mine)
		_go()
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
				input_log.append({"tick": ticks, "side": War.SIDE[team], "kind": "order", "order_no": command.sent_count, "data": o})
			else:
				command.keep(team, clean)
				input_log.append({"tick": ticks, "side": War.SIDE[team], "kind": "order", "order_no": 0, "data": o})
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
			_finish(War.SIDE.find(p.end.winner) if p.end.winner else -1, str(p.end.how))
			return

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

# what the end screen's choices would cost: only a rematch asks anybody for a new plan
func _usage_line() -> String:
	var leads: Array = WhatIf.leads if WhatIf.on else Lobby.leads
	var asked: Array = leads.filter(func(l: int) -> bool: return l >= 3)
	if asked.is_empty() or WhatIf.kept.is_empty():
		return ""
	var plans := {3: "your connected AI", 4: "Sol (your Codex plan)", 5: "Sonnet (your Claude plan)", 6: "Opus (your Claude plan)"}
	return "Trying this battle again or watching it asks no AI. Rematch and Swap sides ask %s for a new plan." % " and ".join(asked.map(func(l: int) -> String: return plans[l]))

# why the losing side lost, in a line or two
func _causes(lost: int) -> Array:
	var out := []
	# the company that lost the most men after it was first taken at a disadvantage
	var worst := {}
	var most := 2
	for c: Dictionary in companies.values():
		if c.team == lost and not c.turn.is_empty() and c.turn.up - _up(c) > most:
			most = c.turn.up - _up(c)
			worst = c
	if not worst.is_empty():
		var end := "none were left standing by %d seconds" % maxi(worst.gone if worst.gone >= 0 else int(battle_time()), worst.turn.t) if _up(worst) == 0 else "%d of its %d were dead or fled after that" % [most, worst.turn.men]
		out.append("%s's %s was %s at %d seconds; %s." % [armies[lost].name, worst.name, worst.turn.why, worst.turn.t, end])
	if first_break.has(lost):
		out.append("%s's %s gave way first, at %d seconds." % [armies[lost].name, first_break[lost][0], first_break[lost][1]])
	var kills := {}
	for key: String in combat.tally:
		if key.begins_with(str(1 - lost)):
			var kind := key.get_slice(" ", 1)
			kills[kind] = kills.get(kind, 0) + combat.tally[key][1]
	var best := ""
	for kind: String in kills:
		if best == "" or kills[kind] > kills[best]:
			best = kind
	if best and kills[best] > 0 and out.size() < 2:
		out.append("%s's deadliest: %s, %d killed." % [armies[1 - lost].name, PLURAL.get(best, best), kills[best]])
	return out

const PLURAL := {"surgeon": "surgeons", "carpenter": "carpenters", "shield": "shields", "sword": "swordsmen", "pike": "pikes", "archer": "archers", "halberd": "halberds", "horse": "horsemen", "knight": "knights", "crossbow": "crossbows", "javelin": "javelins", "axe": "axemen", "lancer": "lancers", "levy": "levies", "standard": "standard bearers", "heavy_spear": "heavy spearmen", "sergeant": "sergeants", "spearman": "spearmen", "netman": "net fighters", "drummer": "drummers", "berserker": "berserkers", "firepot": "fire-pot throwers", "ballista": "ballistae"}
var first_break := {}       # team -> [company, seconds]
var last_stands := {}       # man -> true: fought on alone. Only the chronicle reads it.

# how: "field" (nobody left to fight), "surrender", "quarter" (let go) or "truce"
func _finish(won: int, how: String) -> void:
	if over:
		return
	over = true
	winner = won
	accord.after()
	var heroes: Array[Dictionary] = []
	if quick:
		heroes = Heroes.pick(self)
	if hud.chronicle:
		hud.chronicle.record_final_positions(self, won, how)
	var dead := [0, 0]
	for u in men:
		if u.state == "dead":
			dead[u.team] += 1
			continue
		if not u.alive() or u.safe:
			continue
		u.strike = -1.0
		u.move = ""
		u.guard = ""
		u.cooldown = 99.0
		if u.team == won:
			u.state = "cheer"
		elif how == "surrender" and u.state != "flee":
			u.state = "yield"
			combat.disarm(u)
		elif won < 0:
			u.state = "hold"
		elif how == "quarter":
			u.state = "flee"
	var title: String = {"truce": "Truce", "draw": "Nobody wins"}.get(how, "No battle") if won < 0 else armies[won].name + " wins"
	var lost: String = armies[1 - maxi(won, 0)].name
	var why: String = {"field": "%s has no one left standing" % lost, "surrender": "%s lays down arms" % lost, "quarter": "%s is allowed to leave the field" % lost, "truce": "Both armies go home", "draw": "Nobody is left standing on either side", "standoff": "Neither side would come on, and both went home", "keep": "The courtyard is taken: the keep has fallen", "time": "The keep has held out", "overrun": "%s broke before relief arrived" % lost, "relieved": "%s held until the relief column arrived" % armies[maxi(won, 0)].name}[how]
	var cost := "%d dead under %s, %d under %s" % [dead[0], armies[0].name, dead[1], armies[1].name]
	var causes := _causes(1 - won) if won >= 0 else []
	var sup := combat.support_summary()
	var told := [why + ". " + cost + "."] + causes + accord.story()
	if Relief.on:
		told.append(relief.story_line())
	for team in 2:
		var blk := 0
		var heal := 0
		var ret := 0
		for key: String in sup:
			if key.begins_with(str(team) + " "):
				blk += int(sup[key].get("blocked", 0))
				heal += int(sup[key].get("healed", 0))
				ret += int(sup[key].get("returned", 0))
		var parts := []
		if blk > 0: parts.append("%d blocked" % blk)
		if heal > 0: parts.append("%d healed" % heal)
		if ret > 0: parts.append("%d sent back" % ret)
		if not parts.is_empty():
			told.append("%s support: %s." % [armies[team].name, ", ".join(parts)])
	for team in 2:
		if armies[team].expects:
			told.append("%s expected: “%s”" % [armies[team].name, armies[team].expects])
	var worth := [{"name": armies[0].name, "had": 0, "lost": 0}, {"name": armies[1].name, "had": 0, "lost": 0}]
	for u in men:
		worth[u.team].had += price(u.kind)
		worth[u.team].lost += price(u.kind) if u.state == "dead" else 0
	WhatIf.record(self, won, dead)
	if hud.chronicle:
		if _touch_ui:
			_touch_ui.set_process_input(false)
			hud.chronicle.use_native_touch()
		hud.verdict(self, {"title": title, "why": why, "dead": dead, "worth": worth,
			"story": told, "duel": duel.result_lines(self, won, how, dead),
			"ceiling": Duel.ceiling_text(self), "what_if": not WhatIf.kept.is_empty(),
			"ledger": WhatIf.ledger(self), "heading": WhatIf.heading(self) if WhatIf.on else "",
			"takes": WhatIf.takes(self), "choosing": WhatIf.choosing(),
			"note": WhatIf.note(self) if WhatIf.on and not WhatIf.watching else "",
			"replayed": WhatIf.verdict_on_replay(self, won, dead) if WhatIf.watching else "",
			"can_watch": not WhatIf.kept.is_empty() and (not WhatIf.on or WhatIf.watching), "usage": _usage_line(),
			"call": {"winner": duel.call_winner, "decider": duel.call_decider, "won": won}, "predictions": duel.check_predictions(self, won, how)})
	hud.hint("")
	print("RESULT ", title, " how=", how, " left=", standing(won) if won >= 0 else 0, " dead=", dead, " t=", int(clock))
	if measure_s > 0.0:
		_emit_measure()
	if quick:
		print("TALLY ", combat.tally)
		print("SUPPORT ", sup)
		if Relief.on:
			print("RELIEF ", JSON.stringify(relief.result_info(how)))
		print("STORY ", " | ".join(told))
		print("HEROES ", " | ".join(heroes.map(func(h: Dictionary) -> String: return h.words)))
		if duel:
			print("PREDICT ", " | ".join(duel.check_predictions(self, won, how).map(func(c: Dictionary) -> String: return "%s %s: %s (%s)" % [c.status, c.name, c.claim, c.evidence])))
	for team in 2:
		command.news(team, "VERDICT: %s. %s. %s. %s" % [title, why, cost, " ".join(causes)])
	if war:
		await get_tree().create_timer(0.3).timeout
		war.report(command.report(0), command.report(1), battle_time(), accord.exchange_wire(), speed)
		var stood := {}
		for team in 2:
			stood[War.SIDE[team]] = standing(team)
		var result_payload := {"winner": War.SIDE[won] if won >= 0 else null, "how": how, "seconds": int(battle_time()), "dead": {"red": dead[0], "blue": dead[1]}, "standing": stood, "credits": worth, "story": told, "kills": combat.tally, "support": sup, "accord": accord.record(), "inputs": input_log, "tracks": tracks, "checkpoints": replay_checks}
		if Relief.on:
			result_payload["scenario"] = "relief"
			result_payload["relief"] = relief.result_info(how)
		war.tell("about", {"result": result_payload})
		await get_tree().create_timer(1.2).timeout
		war.phase("over")
		if realm:
			_realm_over(how)
			return
		await get_tree().create_timer(1.0).timeout
		_won = won
		Rivalry.score_battle(won)
		# not where the two sides have different tasks: the same plan cannot storm and hold
		if not (quick or auto or Siege.on or Relief.on or Duel.active or Front.phone or WhatIf.on):
			hud.rivalry(Rivalry.score() if Rivalry.round_no > 0 else "", Rivalry.button())
	if quick or auto:
		get_tree().quit()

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
	return out

# another purse: the armies nobody leads change with it
func _fill_out() -> void:
	for team in 2:
		if not led[team]:
			_deploy(team, _grown(_load_army(files[team])))
			armies[team].path = files[team]
			armies[team].stamp = FileAccess.get_modified_time(files[team])
			_tell_lobby(team)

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
			had[e.type] = had.get(e.type, 0) + 1
			var u := Unit.new()
			add_child(u)
			u.build(team, e.type, had[e.type])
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
			u.lane = u.position.x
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
					"face": face_dir, "mid": Vector3.ZERO, "flank": 0.0, "shaken": 0.0, "why": "", "engaged": 0, "pressed": false, "aid": false, "aid_at": Vector3.INF, "fire": -99.0, "shot_from": Vector3.INF, "alarm": false, "turn": {}, "gone": -1}
			companies[key].men.append(u)
			of[u] = companies[key]
			u.wing = Command.wing_of(x)
	if count < asked:
		print("LEFT OUT %d of %d men: at most %d a side" % [asked - count, asked, MAX_MEN])
	for c in companies.values():
		if c.team == team:
			var mean := 0.0
			for u: Unit in c.men:
				mean += absf(u.position.z) / c.men.size()
			for u: Unit in c.men:
				u.depth = absf(u.position.z) - mean
	var name := str(army.get("commander", "Unnamed")).left(40)
	if armies[1 - team].get("name", "") == name:      # two of one name: the chronicle must tell them apart
		name += " (%s)" % War.SIDE[team]
	armies[team] = {"name": name, "says": str(army.get("says", "")).left(160), "expects": str(army.get("expects", "")).left(160), "men": count, "cost": cost, "advance": clampf(float(army.get("advance_after", 2.0)), 0.0, 40.0), "path": "", "stamp": 0, "raw": army}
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
# Men take turns to look about them and make up their minds. The closer the man
# he is after, the oftener: every 8 ticks in the thick of it, 24 far from any enemy.
# It goes by the tick number and the battle alone, never by the frame rate.
func _think() -> void:
	if ticks % 8 == 0:
		for u in men:
			u.attackers = 0
		for u in men:
			if u.alive() and u.target and u.target.alive():
				u.target.attackers += 1
	for i in men.size():
		var u := men[i]
		if (ticks + i) % u.every != 0 or not u.alive() or u.safe:
			continue
		_look(u)
		_decide(u)
		_find_way(u)
		grid.fled[grid.slot[i]] = 1 if u.state == "flee" else 0
		u.hidden = Land.woods and u.state in ["hold", "form", "wait"] and World.wood(u.position.x, u.position.z) > 0.4
		var e := u.target
		var d := u.position.distance_to(e.position) if e and e.alive() else 1e9
		u.every = 8 if d < 6.0 else (12 if d < 20.0 else 24)

# two armies that will not come to blows are not a battle
func _stare(passed: float) -> void:
	combat.quiet += passed
	# the last few of a beaten army look about them, and nobody is coming
	for team in 2:
		if led[team] or Siege.on or up[team] == 0 or up[team] > began[team] * 0.1 or up[1 - team] < up[team] * 5:
			continue
		if combat.quiet >= 15.0:
			_finish(1 - team, "surrender")
			return
		for u in men:
			if u.team == team and u.alive() and u.foes == 0 and u.state in ["shoot", "hold", "march", "back"]:
				u.morale -= 0.05 * passed
	if combat.quiet == 20.0:
		# with no general to ask, the captains of the stronger side see there is no point in waiting
		var team := Siege.ATK if Siege.on else (0 if up[0] >= up[1] else 1)
		var why := "Nobody is fighting and we are the stronger."
		if led[team] and not led[1 - team] and not Siege.on:      # the stronger side has a general who waits: the others must come
			team = 1 - team
			why = "They will stand there all day."
		if not led[team]:
			command.send(team, Command.clean({"who": "all", "do": "advance", "say": "They will not come. Then we go to them.", "why": why}))
	if combat.quiet == 40.0:
		hud.say(0, "", "Neither side will come on", "event")
		for team in 2:
			command.news(team, "nobody has struck a blow for 40 seconds; if nobody does for another 40, both armies go home")
	elif combat.quiet >= 80.0 and not Siege.on:      # a siege has its own end
		_finish(-1, "standoff")

# river, house or wall in the way: go round by the nearest crossing
func _find_way(u: Unit) -> void:
	if not Land.rough or u.state not in ["march", "form"]:
		return
	var to := u.position + u.slide if u.state == "form" and u.slide != Vector3.ZERO else (u.target.position if u.target else u.position)
	var way := Land.way(u.position, to, u.mounted)
	if way != Vector3.ZERO:
		u.slide = way
		u.state = "form"

# where each company's line is, and whether it still is one
func _muster() -> void:
	if (quick or war) and ticks % 300 == 0:
		var sum := []
		for u in men:
			sum.append([u.position if u.alive() else Vector3.ZERO, u.hp, u.morale, u.stamina, u.state, u.order, u.heard])
		var ck := hash([sum, command.runners.size(), combat.arrows.size()])
		if replay_checks.size() < 120:
			replay_checks.append({"tick": ticks, "hash": ck})
		if WhatIf.watching and not _parted and WhatIf.parted(self) >= 0:
			_parted = true
			hud.say(0, "", "This is no longer the battle that was fought: the replay has gone another way.", "event")
		if quick:
			print("CHECK ", ticks, " ", ck)
	if quick and int(clock * 2.0) % 40 == 0:
		var now := {}
		for u in men:
			var w := "%d %s %s" % [u.team, u.kind, u.state]
			if u.alive():
				now[w] = now.get(w, 0) + 1
		print("AT ", int(clock), " ", now)
	for c in companies.values():
		var up := 0
		var sum := 0.0
		for u: Unit in c.men:
			if u.alive() and not u.safe and (u.state != "flee" or u.feigning()):
				up += 1
				sum += u.position.z
		c.front = sum / maxi(up, 1)
		if not c.broken and not over and up <= c.men.size() * 0.35:
			c.broken = true
			c.broke_tick = ticks      # companies checked together broke together, whatever their order
			var fate: String = "%s's %s %s" % [armies[c.team].name, c.name, "cut down!" if up == 0 else "breaking!"]
			hud.say(c.team, "", fate, "event")
			if not first_break.has(c.team):
				first_break[c.team] = [c.name, int(battle_time())]
				if hud.chronicle:
					hud.chronicle.record_break(c, int(battle_time()))
			for team in 2:
				command.news(team, fate)
			for u: Unit in c.men:
				u.morale -= 0.12 * (1.2 - u.nerve)
	_hearts()

# who could have come: the nearest company of his own side still out of the fight, for the chronicle to name
func _spare(c: Dictionary) -> Dictionary:
	var best := {}
	for o: Dictionary in companies.values():
		if o.team != c.team or o.name == c.name or o.engaged > 0 or o.shaken > clock:
			continue
		var free: Array = o.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe and u.state != "flee" and not u.shoots() and u.k.get("dmg", [0, 0])[1] > 0)
		if free.size() < 4:
			continue
		var far: float = Vector2(o.mid.x - c.mid.x, o.mid.z - c.mid.z).length()
		if best.is_empty() or far < best.far:
			best = {"name": o.name, "men": free.size(), "far": far}
	return best

# The man behind steps into the gap, and the man behind him into his.
func _step_up(c: Dictionary, gap: Vector3) -> void:
	for ranks in 8:
		var next: Unit = null
		var best := 2.6
		for o: Unit in c.men:
			if not o.alive() or o.safe or o.order not in ["hold", ""] or o.state not in ["hold", "wait"] or o.step != Vector3.INF or o.form in ["ring", "loose", "wedge"] or o.shoots():
				continue
			var way := gap - o.position
			way.y = 0.0
			var deep: float = way.dot(c.face)
			if deep > 0.6 and way.length() < best and (way - c.face * deep).length() < 0.9:
				best = way.length()
				next = o
		if next == null:
			return
		next.step = gap
		gap = next.position

# For whoever reads the log afterwards: every 2 seconds, where each company was and what it was about.
# [second, side, company, men, side, ahead, metres left to walk, metres to the nearest enemy, doing, under arrows]
var tracks: Array = []
func _track() -> void:
	if quick or ticks % 60 != 0 or tracks.size() > 4000:
		return
	for c: Dictionary in companies.values():
		var n := 0
		var mid := Vector3.ZERO
		var left := 0.0
		var foe := 999.0
		var doing := {}
		for u: Unit in c.men:
			if not u.alive() or u.safe:
				continue
			n += 1
			mid += u.position
			left += u.position.distance_to(u.goal) if u.order == "move" else 0.0
			if u.target and u.target.alive():
				foe = minf(foe, u.position.distance_to(u.target.position))
			var what: String = ("walk" if u.order == "move" else "form") if u.state == "form" else ("fight" if u.state in ["duel", "strike", "laststand", "ride"] else u.state)
			doing[what] = doing.get(what, 0) + 1
		if n:
			tracks.append([int(battle_time()), War.SIDE[c.team], c.name, n, snappedf(Command.across(c.team, mid.x / n), 0.1), snappedf(Command.ahead(c.team, mid.z / n), 0.1),
				snappedf(left / n, 0.1), snappedf(foe, 0.1), doing, clock - c.fire < 3.0])

# A company loses heart together when it is taken in flank or rear, or is cut off
# among more enemies than friends; with friends fighting beside it, it finds it again.
func _hearts() -> void:
	_track()
	for c: Dictionary in companies.values():
		var sum := Vector3.ZERO
		var look := Vector3.ZERO
		var at_them := Vector3.ZERO
		var n := 0
		var engaged := 0
		var seen_allies := {}
		var seen_foes := {}
		var counted := PackedByteArray()      # men stand close: each neighbour is met many times, and counts once
		counted.resize(men.size())
		for u: Unit in c.men:
			if not u.alive() or u.safe or u.state == "flee":
				if not u.missed:
					u.missed = true
					_step_up(c, u.position)
				continue
			n += 1
			sum += u.position
			look += u.basis.z
			seen_allies[u.number] = true
			for i: int in grid.just(u.position, 4.0):
				if counted[i]:
					continue
				var o := men[i]
				if not o.alive() or o.state == "flee" or u.position.distance_squared_to(o.position) >= 16.0:
					continue
				counted[i] = 1
				if o.team == c.team:
					seen_allies[o.number] = true
				else:
					seen_foes[o.number] = true
			if u.state in ["duel", "strike", "laststand"] and u.target:
				engaged += 1
				at_them += (u.target.position - u.position).normalized()
		c.engaged = engaged
		c.flank *= 0.85
		c.near_allies = seen_allies.size()
		c.near_foes = seen_foes.size()
		if n == 0:
			c.aid = false
			c.aid_at = Vector3.INF
			c.pressed = false
			if c.gone < 0 and not c.turn.is_empty():
				c.gone = int(battle_time())
			continue
		c.mid = sum / n
		# its front turns towards whom it is fighting, but not all at once
		var way: Vector3 = at_them if engaged >= 2 else look
		way.y = 0.0
		if way.length() > 0.1:
			c.face = c.face.slerp(way.normalized(), 0.08 if engaged >= 2 else 0.4).normalized()
		c.pressed = engaged >= 2 and c.near_foes > c.near_allies * 0.6
	for c: Dictionary in companies.values():
		var up_now := _up(c)
		if up_now == 0:
			continue
		var other_near := 0 # friends of other companies within 12 m
		var aid := false
		var aid_at := Vector3.INF
		var aid_d := 15.0
		for o: Dictionary in companies.values():
			if o.team != c.team:
				continue
			if o != c and (o.pressed or o.shaken > clock):
				var od: float = c.mid.distance_to(o.mid)
				if od < aid_d and (o.pressed or _up(o) > 0):
					aid = true
					aid_d = od
					aid_at = o.mid
			if o != c:
				for u: Unit in o.men:
					if u.alive() and u.state != "flee" and u.position.distance_squared_to(c.mid) < 144.0:
						other_near += 1
		c.aid = aid
		c.aid_at = aid_at
		if siege.bold(c.team):
			pass
		elif c.engaged >= 2 and c.near_foes >= 4 and c.near_foes > c.near_allies and other_near < 3:
			shake(c, "cut off")
		elif c.flank >= maxf(2.5, minf(5.0, up_now * 0.2)):
			shake(c, "taken in the flank")
		elif other_near >= 6 and c.shaken > clock + 3.0:
			c.shaken = clock + 3.0

func _up(c: Dictionary) -> int:
	var n := 0
	for u: Unit in c.men:
		n += 1 if u.alive() and not u.safe and (u.state != "flee" or u.feigning()) else 0
	return n

func shake(c: Dictionary, why: String) -> void:
	var up_now := _up(c)
	if up_now == 0 or over:
		return
	var any_shakeable := false
	for u: Unit in c.men:
		if u.alive() and (u.state != "flee" or u.feigning()) and u.kind not in SWORN:
			any_shakeable = true
			break
	if not any_shakeable:
		return
	var fresh: bool = c.shaken <= clock
	c.shaken = clock + 8.0
	c.why = why
	if c.turn.is_empty():
		c.turn = {"t": int(battle_time()), "why": why, "up": up_now, "men": c.men.size(), "spare": _spare(c)}
	if fresh and clock > c.get("told", -99.0) + 20.0:
		c.told = clock
		var base := "%s's %s %s!" % [armies[c.team].name, c.name, why]
		var answers := []
		if why == "cut off":
			answers.append("open a retreat")
		if c.men.any(func(u: Unit) -> bool: return u.alive() and not command.rallied.has(u)):
			answers.append("rally available")
		var fate := base if answers.is_empty() else "%s (%s)" % [base, ", ".join(answers)]
		hud.say(c.team, "", base if reins else fate, "event")      # a commander's own marks say what he can do
		command.news(c.team, fate)
		command.news(1 - c.team, base)

# sworn men keep their heart whatever happens to the others
func shaken(u: Unit) -> bool:
	return of.has(u) and of[u].shaken > clock and u.kind not in SWORN

# does `by` come at him round the side or the back of his company? A ring has neither.
func flanked(v: Unit, by: Unit) -> bool:
	if not of.has(v) or v.form == "ring":
		return false
	var way := by.position - v.position
	way.y = 0.0
	return way.length_squared() > 0.0001 and way.normalized().dot(of[v].face) < 0.1

func _look(u: Unit) -> void:
	var near := grid.about(u)
	u.allies = near.x
	u.foes = near.y
	# a man with an enemy in reach does not look for another
	var now := u.target
	if now == null or not now.alive() or u.position.distance_to(now.position) > u.reach() + 0.6:
		var best := _choose(u)
		if best and now != best:
			best.attackers += 1
			u.target = best
	var goal: float = 0.45 + u.nerve * 0.45 + clampf((u.allies - u.foes) * 0.05, -0.3, 0.2) - (1.0 - u.hp / u.k.hp) * 0.3 - (1.0 - u.stamina) * 0.12
	if banner_near(u, 9.0):
		goal += 0.12
	goal -= minf(0.18, near.z * 0.045) * (1.3 - u.nerve)      # fear is catching
	if shaken(u):
		goal -= 0.25
	goal += accord.heart(u.team)
	u.morale = lerpf(u.morale, goal, 1.0 - pow(0.88, u.every / 7.5))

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
	var favour := (12.0 if u.hunt != "" else 0.0) + tricks.favour(u) + 0.001
	var found := grid.blocks[1 - u.team]
	var lo := grid.block_lo
	var hi := grid.block_hi
	var first := -1
	if best < 0:
		# nobody to measure by: begin with whoever is closest
		var least := 1e9
		for b in found:
			var g := Vector2(maxf(maxf(lo[b].x - x, x - hi[b].x), 0.0), maxf(maxf(lo[b].y - z, z - hi[b].y), 0.0)).length()
			if g < least:
				least = g
				first = b
	var starts := grid._start
	var ids := grid._ids
	var spots := grid.spots
	var far := score + favour
	for turn in range(0 if first >= 0 else 1, 2):
		for b: int in [first] if turn == 0 else found:
			if turn == 1 and b == first:
				continue
			var a := lo[b]
			var c := hi[b]
			if a.x - x > far or x - c.x > far or a.y - z > far or z - c.y > far:
				continue
			for square in grid.within[b]:
				if grid.gap(square, x, z) > far - Grid.SLACK:
					continue
				for s in range(starts[square], starts[square + 1]):
					var d := at.distance_to(spots[s])
					if d > far:
						continue
					var i := ids[s]
					var o := men[i]
					if o.safe or o.hidden and d > 12.0:
						continue
					var v := _worth(u, o, d)
					if v < score or v == score and i < best:
						score = v
						best = i
						far = score + favour
	return men[best] if best >= 0 else null

# how far off he seems: less is better
func _worth(u: Unit, o: Unit, d: float) -> float:
	# stick with the man already chosen unless another is clearly better
	return d + o.attackers * 1.6 + (8.0 if o.state == "flee" else 0.0) - (1.5 if o == u.target else 0.0) - (12.0 if o.kind == u.hunt and (u.hunt_wing == "" or Command.wing_of(Command.across(u.team, o.position.x)) == u.hunt_wing) else 0.0) + tricks.taste(u, o)

# sworn men: pressed past bearing they stand and fight where others run
const SWORN := ["knight", "sergeant", "standard", "berserker", "axe"]

# running for his life takes a reason: badly hurt, caught alone, or the day is lost
func _has_cause(u: Unit) -> bool:
	return u.hp < u.k.hp * 0.3 or shaken(u) and _up(of[u]) <= of[u].men.size() * 0.5 or u.allies == 0 and u.foes >= 3 or up[u.team] < began[u.team] * 0.25

func _decide(u: Unit) -> void:
	u.marching = false
	if u.state == "laststand" and (u.foes == 0 or u.order == "fall_back" or tricks.shift.has(u)):
		u.state = "march"       # he lived through it, or was called back: he fears nothing, but he obeys
	tricks.temper(u)
	if accord.decide(u):
		if hud.chronicle and u.state == "yield":
			hud.chronicle.record_yield(u, int(battle_time()))
		return
	if u.state in ["strike", "down", "laststand", "ride"] or tricks.held(u):
		return
	var e := u.target
	if e == null or not e.alive():
		if standing(1 - u.team) == 0:
			u.state = "cheer"
		elif u.order in ["hold", "guard", "skirmish", "fall_back"]:
			u.state = "hold"
		else:
			# nobody in sight: go and look for them
			u.slide = Vector3(0, 0, 6.0 if u.team == 0 else -6.0)
			u.state = "form"
		return
	var d := u.position.distance_to(e.position)
	if u.order != "fall_back" and not tricks.shift.has(u) and u.foes >= 3 and u.allies == 0 and u.kind not in ["drummer", "ballista", "surgeon", "carpenter"] and u.nerve > 0.6 and u.hp < u.k.hp * 0.6:
		u.state = "laststand"
		last_stands[u] = true
		if hud.chronicle:
			hud.chronicle.record_stand(u, int(battle_time()))
		u.morale = 1.0
		return
	if u.feigning():
		if clock < u.feign_until and absf(u.position.z) < World.edge - 5.0:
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
		return
	if u.morale < 0.36 - u.nerve * 0.12 and u.foes > 0:
		if u.state != "waver":
			u.state = "waver"
			u.timer = u.vary(1.0, 2.5)
		elif u.timer <= 0.0 and u.kind in SWORN:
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
	if (Siege.on or siege.engines) and siege.decide(u, e, d):
		return
	if tricks.decide(u, e, d) or care.decide(u, e, d):
		return
	if u.order == "fall_back":
		if absf(u.position.z) < World.edge - 4.0:
			u.state = "back"
			return
		u.order = "hold"
		u.lane = u.position.x
	# still taking his place in the formation
	if clock < u.form_until and d > 7.0:
		var place := u.goal - u.position
		place.y = 0.0
		if place.length() > 0.5:
			u.slide = place
			u.state = "form"
		else:
			u.state = "hold"
		return
	if u.order == "guard" and d > maxf(6.0, minf(u.reach(), 14.0) + 0.5):
		var post := on_field(centre(u.team, u.charge_of) + u.goal) - u.position
		post.y = 0.0
		if post.length() > 1.2 and e.position.distance_to(centre(u.team, u.charge_of)) > 9.0:
			u.slide = post
			u.state = "form"
			return
		if e.position.distance_to(centre(u.team, u.charge_of)) > 9.0:
			u.state = "hold"
			return
	if u.order == "move" and d > maxf(5.0, u.reach() + 0.5 if not u.shoots() else 6.0):
		var way := u.goal - u.position
		way.y = 0.0
		if way.length() >= 0.6:
			way = march.next(u) - u.position      # by way of the next turn, if the captains chose a way round
			way.y = 0.0
			u.marching = true
		if not u.marching:
			u.order = "hold"
			u.lane = u.position.x
			u.slide = Vector3.ZERO
			u.state = "hold"
		else:
			u.slide = way
			u.state = "form"
		return
	if u.shoots():
		u.slide = Vector3.ZERO      # or he follows an old way round for ever
		# shoot from the line, give ground to anyone who gets close
		var near := minf(14.0, u.reach()) if u.order in ["advance", "charge"] else u.reach()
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
	var since: float = clock - armies[u.team].advance
	# holding is not being stupid: an enemy close by gets an answer
	var holding := u.order in ["hold", "guard"] or (u.order == "" and since < 0.0)
	# and horsemen never take a charge standing still
	# a wall or a ring lets them come; step out and there is no wall
	var behind := Works.between(u.position, e.position)
	# men standing by while friends are hard pressed go toward the friend in trouble, not an unrelated target
	if holding and not behind and of.has(u) and of[u].aid and of[u].aid_at != Vector3.INF and u.order != "guard" and u.form not in ["ring", "hedge", "roof"]:
		var aid_at: Vector3 = of[u].aid_at
		if e.position.distance_to(aid_at) < 9.0 and d < 16.0:
			holding = false
		elif u.position.distance_to(aid_at) > 4.0:
			var way := aid_at - u.position
			way.y = 0.0
			u.slide = way
			u.state = "form"
			return
	var answer := (u.reach() + 0.2 if holding and behind else 18.0) if u.mounted else (u.reach() + 0.9 if u.form in Form.TIGHT or u.like in ["shield", "pike"] else 5.0)
	if behind:
		answer = minf(answer, u.reach() + 0.2)      # he built it to stand behind
	if holding and d > answer:
		if u.step != Vector3.INF:
			var way := u.step - u.position
			way.y = 0.0
			if way.length() > 0.35:
				u.slide = way
				u.state = "form"
				return
			u.step = Vector3.INF
		u.state = "hold"
	elif d < 8.0 and _blocked(u, e):
		var way := _way_round(u, e)
		if way == Vector3.ZERO:
			u.state = "wait"
		else:
			u.slide = way
			u.state = "march"
	else:
		u.state = "march"

# a friend already fills the space ahead: stand ready behind him
func _blocked(u: Unit, e: Unit) -> bool:
	if u.mounted:
		return false
	if (u.like == "pike" or u.kind == "spearman") and u.position.distance_to(e.position) <= u.reach() + 0.4:
		return false
	var dir := (e.position - u.position).normalized()
	for i in grid.just(u.position, 1.3, u.team):
		var o := men[i]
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
		for i in grid.just(spot, 0.8):
			var o := men[i]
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
	if u.safe:
		accord.act(u, delta)
		return
	if u.strike >= 0.0:
		u.strike -= delta
		if u.strike < 0.0:
			combat._land(u)
	var e := u.target
	var has := e != null and e.alive()
	var fresh := 0.65 + 0.35 * u.stamina
	var go := Vector3.ZERO        # the velocity he is after
	match u.state:
		"march":
			if has:
				var d := u.position.distance_to(e.position)
				var near := 15.0 if u.mounted else 7.0
				var rush := (d < near or u.order == "charge") and u.stamina > 0.3 and u.like not in ["shield", "pike"] and u.form not in ["wall", "roof", "hedge"]
				var aim := e.position - u.position
				var v: float = u.k.speed * fresh
				if d > near + 2.0 and u.order != "charge" and absf(aim.z) > absf(aim.x):
					# march in formation: keep your file and the slowest man's pace
					aim = Vector3(u.lane - u.position.x, 0, signf(e.position.z - u.position.z) * 4.0)
					v = (2.6 if u.mounted else 1.25) * fresh * (1.5 if d > 24.0 else 1.0)
				elif rush:
					v *= 1.7
				elif not u.mounted and d > 3.0 and absf(aim.z) > absf(aim.x):
					# shields and pikes close as a wall: hold your place in it
					aim.x = lerpf(aim.x, u.lane - u.position.x, 0.6)
				if not u.mounted and not rush:
					var ahead: float = (u.position.z - of[u].front) * (1.0 if u.team == 0 else -1.0) + u.depth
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
				go = march.walk(u, fresh, delta)
			elif u.slide != Vector3.ZERO:
				var way := u.slide
				var pace: float = u.k.speed * fresh * (0.8 if u.mounted else (1.25 if u.order == "skirmish" or siege.bold(u.team) else 0.95))
				go = way.limit_length(1.0) * pace
				u.face(u.position + go if (way.length() > 1.5 and not tricks.shift.has(u)) or not has else e.position, delta, 4.0)
		"ride":
			# straight through them and out the other side
			var fwd := u.basis.z.normalized()
			go = fwd * u.k.speed * 1.8
			var hit := grid.near(u.position + fwd * 0.6, 1.31, 1 - u.team)
			hit.sort()
			for i in hit:
				var o := men[i]
				if o.alive() and o not in u.ridden and o.position.distance_squared_to(u.position + fwd * 0.6) < 1.7:
					u.ridden.append(o)
					if not combat.ride_down(u, o):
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
						go += to.rotated(Vector3.UP, PI / 2) * sin(clock * 0.9 + u.nerve * 17.0) * 0.55
				if u.cooldown <= 0.0 and d <= u.reach() + 0.3 and u.fronts(e.position):
					combat.attack(u)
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
					combat.attack(u)
		"back":
			var fwd := u.basis.z.normalized()
			var back_dir := -fwd
			var pace := 1.0
			if has:
				u.face(e.position, delta)
			if u.order == "fall_back" or u.shoots():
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
				if u.order == "fall_back" and u.shoots() and u.kind != "ballista" and has:
					if u.cooldown <= 0.0 and u.position.distance_to(e.position) <= u.reach():
						combat.attack(u)
					if u.move in ["shoot", "throw"]:
						pace *= 0.5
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
			if has and not over:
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
	go = tricks.steer(u, go) * (care.pace(u) if u.state == "form" else 1.0)
	var pull := 11.0 if u.mounted and go.length() < 1.0 else (3.0 if u.mounted else 5.0)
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
		combat.hurt(u, 150.0 if p.type == "stakes" else 60.0, u.vel, "%d %s" % [p.team, p.type])
		return
	if p.team == u.team or u.state not in ["march", "form"] or u.shoots() and u.order != "charge":
		return
	# hack a way through
	if u.move == "":
		u.begin("chop" if u.like in ["halberd", "pike"] else ("mslash" if u.mounted else "overhead"), 0.7)
	u.stamina = maxf(0.0, u.stamina - 0.02 * delta)
	if Works.strike(p, (30.0 if u.like in ["halberd", "knight"] else 14.0) * (0.5 + 0.5 * u.stamina) * delta):
		_down(p)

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
	hud.say(1 - p.team, "", "%s's %s broken through" % [armies[p.team].name, p.type], "event")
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

# what lies in wait underfoot
func _tread() -> void:
	for u in men:
		if not u.alive():
			continue
		var p = Works.spikes(u.position.x, u.position.z)
		if p != null:
			p.found = true
			if u.vel.length() > 0.6:
				u.run_up = 0.0
				combat.hurt(u, 10.0 if u.mounted else 2.0, u.vel, "%d caltrops" % p.team)
	for p in Works.pieces:
		if not p.found and p.type != "caltrops" and grid.any_within(1 - p.team, Vector3(p.x, 0, p.z), 50.0):
			p.found = true

func _separate(delta: float) -> void:
	var give := minf(1.0, delta * 9.0) * 0.5   # shoulder past, don't bounce
	# in order from left to right, a man only needs checking against those just beside him
	var order := PackedVector2Array()
	for i in men.size():
		var u := men[i]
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
		var u := men[int(order[i].y)]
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
			KEY_R:
				if not realm and not leading:
					_after("again")
			KEY_C:
				if not leading:      # nothing takes the view away from a man who is commanding
					cam.manual = false
			KEY_G: hud.say(0, "", "Picture quality: %s. G for the next." % Quality.turn(), "event")
			KEY_TAB: intent.visible = started and not intent.visible
			KEY_SPACE: pause()
			KEY_1: speed = 0.3
			KEY_2: speed = 1.0
			KEY_3: speed = 2.5
			KEY_ESCAPE:
				if leading and not OS.has_feature("mobile") and Time.get_ticks_msec() - _leave_asked > 3000:
					_leave_asked = Time.get_ticks_msec()
					hud.say(0, "", "Escape again to leave the battle.", "event")
				elif ((over or war != null) and not realm) or OS.has_feature("mobile"):
					_after("menu")      # a phone's back gesture should never close the game
				else:
					get_tree().quit()

var _pace_sent := 1.0       # the speed the war room last heard about
var _pace_wait := 0.0

func _process(delta: float) -> void:
	# the ticks stop while he pauses, so say so here: an AI general gets no extra time to think
	var building := _is_raising()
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
		if (duel == null or not duel.is_revealing()) and not building:
			_advance(step)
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
		_think()
		if duel:
			duel.tick(self)
		if ticks % 15 == 0:
			_read_orders()
			_muster()
			_stare(0.5)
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
		elif war and ticks % 15 == 7:
			# on a tick of its own: the half-second's work is felt when it all lands on one frame
			war.report(command.report(0), command.report(1), battle_time(), accord.exchange_wire(), speed)
	# neither army always gets the first blow
	var n := men.size()
	for i in n:
		var u := men[i if ticks % 2 else n - 1 - i]
		if fighting:
			_act(u, TICK)
		u.carry(TICK)
	if fighting:
		tricks.tick(TICK)
		if (Siege.on or siege.engines) and not over:
			siege.tick(TICK)
	if Works.pieces:
		if ticks % 8 == 0:
			_tread()
		if Land.works_stale():
			Land.works()
	_separate(TICK)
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
			_finish(-1 if up[0] == up[1] else (0 if up[0] > 0 else 1), "field" if up[0] != up[1] else "draw")
	if replay and replay.active and fighting and not over:
		replay.step(self)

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
