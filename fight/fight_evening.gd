class_name FightEvening extends RefCounted
# Everything around a battle: the front page, the tables, the camps, going to battle and what is chosen when it is over.

const LEADS := ["computer", "me", "friend", "agent", "sol", "sonnet", "opus"]

var game: Fight
var flowing := false
var joining: Connect        # what to paste into an AI of your own

func _init(of: Fight) -> void:
	game = of

func _open_lobby() -> void:
	game.hud.visible = false
	if not Front.seen and Duel.before:      # First Crossing is over: its rules and its purse go with it
		Duel.active = false
		Duel.deploy_only = false
		Front.purse = Duel.before.credits
		Lobby.purse = Duel.before.credits
		Fight.field[1] = Duel.before.size
		Duel.before = {}
		if game.war:
			game.war.tell("about", {"credits": Front.purse})
	game.lobby = Lobby.new()
	game.add_child(game.lobby)
	var found := []
	for f in DirAccess.get_files_at("res://armies"):
		if f.ends_with(".json"):
			found.append("res://armies/" + f)
	game.lobby.setup(found, Fight.files)
	game.lobby.setup_field(Fight.field[0], Fight.field[1])
	game.lobby.field_picked.connect(func(map: String, size: String) -> void:
		Fight.field = [map, size]
		Front.going = false
		game.get_tree().reload_current_scene())
	for team in 2:
		_tell_lobby(team)
	game.lobby.picked.connect(func(team: int, path: String) -> void:
		Fight.files[team] = path
		game.led[team] = false
		game._deploy(team, game._grown(game._load_army(path)))
		game.armies[team].path = path
		game.armies[team].stamp = FileAccess.get_modified_time(path)
		_tell_lobby(team))
	game.lobby.fight.connect(_go)
	game.lobby.led_by.connect(func(_who: Array) -> void: _tell_leads())
	game.lobby.purse_picked.connect(func(n: int) -> void:
		game.war.tell("about", {"credits": n})
		for team in 2:
			game.led[team] = false
			game.plan_seen[team] = "")
	game.lobby.deploy_only_picked.connect(func(on: bool) -> void:
		Duel.deploy_only = on
		if game.war:
			game.war.tell("about", {"deployment_only": on}))
	game.lobby.set_deploy_only(Duel.deploy_only, game.war != null)
	game.lobby.summon.connect(func(team: int, who: String) -> void:
		if who == "":
			game.led[team] = false
			game.plan_seen[team] = ""
		game.war.tell("about", {"call": {"side": War.SIDE[team], "who": who}}))
	game.lobby.camp.connect(_open_camp.bind(found))
	_tell_leads()
	if game.war and not Front.seen and not game.auto and not WhatIf.on:      # nobody is there to press its buttons
		_open_front(found)

func _open_front(found: Array) -> void:
	game.front = Front.new()
	game.front.maps = Lobby.FIELD_MAPS
	game.front.labels = Lobby.FIELD_MAP_LABELS
	game.lobby.visible = false
	game.add_child(game.front)
	game.front.by_hand.connect(func() -> void:
		Front.seen = true
		Front.going = false
		game.lobby.visible = true
		game.front.queue_free()
		game.front = null)
	game.front.go.connect(func(leads: Array) -> void:
		Duel.active = false
		Lobby.leads.assign(leads)
		# another field and other opponents each time, unless one was chosen
		var ready := found.filter(func(f: String) -> bool: return not f.get_file().begins_with("big_") and not f.get_file().begins_with("horde") and not f.get_file().begins_with("siege_"))
		ready.shuffle()
		for team in 2:
			if leads[team] == 0:
				Fight.files[team] = ready.pop_back()
		Fight.field[0] = Lobby.FIELD_MAPS[Front.land - 1] if Front.land > 0 else Lobby.FIELD_MAPS.pick_random()
		_again())
	game.front.first_crossing.connect(func(leads: Array, dep_only: bool) -> void:
		Duel.before = {"credits": Front.purse if Front.purse else Lobby.purse, "size": Fight.field[1]}
		Duel.active = true
		Duel.deploy_only = dep_only
		Lobby.leads.assign(leads)
		Lobby.purse = Duel.PRESET_CREDITS
		Front.purse = Duel.PRESET_CREDITS
		Fight.field = [Duel.PRESET_MAP, Duel.PRESET_SIZE]
		Fight.files = [Duel.RED_ARMY, Duel.BLUE_ARMY]
		_again())
	game.front.war_wanted.connect(func(what: Dictionary) -> void:
		game.war.ask("war", what, func(ok: bool, data: Dictionary) -> void:
			if not ok:
				game.front.say(str(data.get("error", "The war room does not answer.")))
				return
			Fight.war_url = str(data.url)
			Fight.realm = true
			Fight.fight = {}
			Fight.fought = 0
			game.get_tree().reload_current_scene.call_deferred()))

func _again() -> void:
	Front.seen = true
	Front.going = game.war != null
	game.get_tree().reload_current_scene()

# the battle just fought becomes round one; then one from the other side; then back again. Both plan afresh each time
func _next_round() -> void:
	if not game.war or Rivalry.round_no >= 3:
		return
	game.hud.rivalry("", "")
	var ok := true
	if not Rivalry.told:
		Rivalry.begin([game.armies[0].name, game.armies[1].name], game._won, game.luck_seed)
		ok = await _ask_series({"action": "start", "study": Front.study})
		Rivalry.told = ok
	if ok:
		ok = await _ask_series({"action": "next", "to": Rivalry.round_no + 1})
	if not ok:          # everything stays as it was, so this can be tried again or left behind
		game.hud.rivalry("The war room does not answer.", "Try again")
		return
	Rivalry.round_no += 1
	Lobby.leads.reverse()
	Fight.files.reverse()
	_again()

# the room may still be hearing how the battle ended, so ask a few times
func _ask_series(what: Dictionary) -> bool:
	for i in 8:
		var got := [0]
		game.war.ask("about", {"series": what}, func(ok: bool, _data: Dictionary) -> void: got[0] = 1 if ok else -1)
		while got[0] == 0:
			await game.get_tree().process_frame
		if got[0] == 1:
			return true
		var until := Time.get_ticks_msec() + 400
		while Time.get_ticks_msec() < until:
			await game.get_tree().process_frame
	return false

func _after(what: String) -> void:
	if what != "moment":
		MomentBook.close()
	var again_if := what == "tweak" or what in ["watch", "back", "moment"] or what.begins_with("take:")
	if not again_if:
		WhatIf.stop()
	if what == "rivalry":
		_next_round()
		return
	if Rivalry.round_no > 0 and game.war:
		if Rivalry.round_no == 2:       # back to the sides they began on
			Lobby.leads.reverse()
			Fight.files.reverse()
		Rivalry.clear()
		game.war.ask("about", {"series": {"action": "stop"}}, func(_ok: bool, _data: Dictionary) -> void: _after(what))
		return
	if what == "swap":
		Lobby.leads.reverse()
		Fight.files.reverse()
	if again_if:
		if what == "watch":
			WhatIf.watch(game)
		elif what == "moment":
			WhatIf.show(game)
			MomentBook.carry(game)
		elif what == "back":
			WhatIf.go_back(game, WhatIf.commitment())
		else:
			WhatIf.start(game, int(what.get_slice(":", 1)) if what.begins_with("take:") else -1)
		Front.seen = true
		Front.going = false
		game.get_tree().reload_current_scene()
		return
	if what == "menu":
		Front.seen = false
		Front.going = false
		game.get_tree().reload_current_scene()
	else:
		_again()

func _leave_war() -> void:
	var home := War.new()
	home.base = game.home_url
	game.add_child(home)
	home.ask("war", {"stop": true}, func(_ok: bool, _data: Dictionary) -> void:
		Fight.war_url = ""
		Fight.realm = false
		Fight.fight = {}
		Fight.fought = 0
		Front.seen = false
		Front.going = false
		game.get_tree().reload_current_scene())

# from the front page or a rematch: the player places his men while the others plan, then it begins
func _flow() -> void:
	if not Front.going or game.started or game.camp or game.war.pages[0] == "":
		return
	if Front.purse and game.war.purse and game.war.purse != Front.purse:
		game.war.tell("about", {"credits": Front.purse})
		return
	if game.war.deployment_only != Duel.deploy_only or (game.war.study != null and game.war.study != Front.study):
		_tell_leads()
		return
	if not flowing:
		flowing = true
		game.lobby._call_generals()
		if Connect.wanted(game.war):
			joining = Connect.new()
			joining.game = game
			game.add_child(joining)
			joining.done.connect(func() -> void:
				joining.queue_free()
				joining = null
				_open_camps())
		else:
			_open_camps()
		return
	if game.lobby._missing().is_empty():
		_go()

func _open_camps() -> void:
	for team in 2:
		if Lobby.leads[team] == 1:
			game.lobby.camp.emit(team)

func _tell_leads() -> void:
	if game.war:
		var ready_map := {"red": game.led[0] or Lobby.leads[0] == 0, "blue": game.led[1] or Lobby.leads[1] == 0}
		# a second try tells its room who led the first time, so computers offer the same terms (and pitch the same tents)
		var who: Array = WhatIf.kept.leads if WhatIf.on else Lobby.leads
		game.war.tell("about", {
			"leads": {"red": LEADS[who[0]], "blue": LEADS[who[1]]},
			"ready": ready_map,
			"deployment_only": Duel.deploy_only,
			"study": Front.study,
			"mode": "first_crossing" if Duel.active else "standard",
		})

# the player buys and places his own men on the field itself
func _open_camp(team: int, found: Array) -> void:
	if game.camp or not game.war or game.war.pages[team] == "":
		return
	var was := game.cam.manual
	game.lobby.visible = false
	game.camp = Camp.new()
	game.camp.game = game
	game.camp.team = team
	game.camp.files = found.filter(func(f: String) -> bool: return not f.get_file().begins_with("big_") and not f.get_file().begins_with("horde"))
	game.add_child(game.camp)
	game.camp.done.connect(func(ready: bool) -> void:
		if WhatIf.on:
			WhatIf.chose(game.camp.army())
		game.camp.queue_free()
		game.camp = null
		game.cam.manual = was
		game.lobby.visible = true
		if ready:
			game.plan_seen[team] = ""        # what the war room holds is what fights
			game.war.poll()
		else:
			Front.going = false
		if WhatIf.on and not ready:      # thought better of it
			_after("menu")
		elif ready:
			pass
		elif not game.led[team]:
			game._deploy(team, game._grown(game._load_army(Fight.files[team])))
			_tell_lobby(team)
		else:
			game.plan_seen[team] = "")

func _side_secret(team: int) -> bool:
	if game.started or game.war == null or Fight.realm or game.shot_dir or game.quick or WhatIf.on:
		return false
	if game.camp != null and game.camp.team == team:
		return false
	return not game.war.plans_revealed

func _sync_secret_visibility() -> void:
	var hide := [_side_secret(0), _side_secret(1)]
	WorksView.hide_teams = hide
	for u: Unit in game.men:
		u.visible = not hide[u.team]

func _tell_lobby(team: int) -> void:
	var secret := _side_secret(team)
	var locked: bool = game.led[team] or (game.war != null and game.war.plan_locked[team])
	if secret:
		game.lobby.show_side(team, {"secret": true, "locked": locked, "ai": game.led[team]})
	else:
		game.lobby.show_side(team, {"name": game.armies[team].name, "says": game.armies[team].says, "men": game.armies[team].men, "cost": game.armies[team].cost, "ai": game.led[team]})
	_sync_secret_visibility()

func _go() -> void:
	if game.started:
		return
	game.started = true
	if joining:
		joining.queue_free()
		joining = null
	WorksView.hide_teams = [false, false]
	for u: Unit in game.men:
		u.visible = true
	if game.lobby:
		game.lobby.queue_free()
		game.lobby = null
	if not WhatIf.on:        # a second try keeps the shields of the first
		Look.Banner.keys = {}
	if game.war and not WhatIf.on:
		for team in 2:
			var key := str(game.war.arms.get(War.SIDE[team], ""))
			if key != "":
				Look.Banner.keys[game.armies[team].name] = key
	var want_reveal: bool = not game.quick and not game.shot_dir and not Fight.realm and not WhatIf.on and game.duel != null and (Duel.active or (game.war != null and game.war.plans_revealed))
	if want_reveal:
		game.hud.visible = false
		game.duel.show_reveal(game, _begin_battle)
		return
	_begin_battle()

func _begin_battle() -> void:
	# the same men in the same order with the same dice, whatever happened on the start screen
	# (not a war, whose wounds are on the men already, nor relief, which changes an army as it is set down)
	if not game.quick and not Fight.realm and not Relief.on:
		WhatIf.level(game)
	elif not WhatIf.on:
		WhatIf.kept = {}
	game.men.assign(game.men.filter(func(u: Unit) -> bool: return u.team == 0) + game.men.filter(func(u: Unit) -> bool: return u.team == 1))
	for i in game.men.size():
		game.men[i].number = i
	game.grid.build()
	if not game.quick:
		game.hud.begin_chronicle(game)
	game.accord.begin()
	game.siege.begin()
	game.relief.begin()
	game.up = [game.standing(0), game.standing(1)]
	game.began = game.up.duplicate()
	game.lull.begin()
	if game.duel:
		game.duel.begin(game)
	game.herald = preload("res://herald.gd").new()
	Luck.start(game.luck_seed)
	var from := int(Luck.between(0.0, 1000.0))
	var nth := [0, 0]
	for u in game.men:
		u.fate_at = from + nth[u.team]
		nth[u.team] += 1
	if Men.on and not game.quick and game.replay == null and not WhatIf.on and DisplayServer.get_name() != "headless":
		game.works_view.sync()
		var shown_keeps := game.works_view.keeps if Siege.on else []
		if not game.works_view.bought.is_empty() or not shown_keeps.is_empty():
			var lead_team := -1
			if game.war and not WhatIf.watching:
				if not Fight.realm and not (Duel.deploy_only or game.war.deployment_only):
					for team in 2:
						if Lobby.leads[team] == 1 and game.led[team]:
							lead_team = team
							break
				else:
					var cmd_team := int(Fight.fight.get("command_team", -1))
					if cmd_team in [0, 1]:
						lead_team = cmd_team
			game.raising = Raising.new()
			game.add_child(game.raising)
			if game.raising.begin(game.works_view.bought, shown_keeps, game.men, game.fx, game.cam, lead_team, _open_battle):
				game.hud.visible = false
				game.intent.visible = false
				return
			game.raising = null
	_open_battle()

func _is_raising() -> bool:
	return is_instance_valid(game.raising) and not game.raising.is_queued_for_deletion() and game.raising.active()

# the computer leads a side nobody else does; not where orders are locked, nor in a siege, which has captains of its own
func _appoint() -> void:
	for team in 2:
		var asked: bool = game.general_for in ["both", War.SIDE[team]] if game.quick or game.general_for else true
		var computer: bool = not game.led[team] and not (WhatIf.on and WhatIf.leads[team] != 0)      # a second try: an AI's army keeps its plan
		if asked and computer and not Duel.deploy_only and not Siege.on and not Relief.on and not (game.war and game.war.deployment_only):
			game.generals[team] = General.new(game, team)
		elif not game.quick and (not WhatIf.watching or not WhatIf.back.is_empty()) and not Duel.deploy_only and not Siege.on and not Relief.on and not (game.war and game.war.deployment_only) or "--captains" in OS.get_cmdline_user_args():
			game.generals[team] = Captains.new(game, team)      # a person or an AI leads: the captains do the rest

func _seat_player() -> void:
	for team in 2:
		if Lobby.leads[team] == 1 and game.led[team] and not game.reins:
			game.reins = Reins.new()
			game.reins.game = game
			game.reins.team = team
			game.add_child(game.reins)

# back at the moment he chose: the field stands still and the army is his again
func _handed_over() -> void:
	if not WhatIf.on:
		return
	var same := WhatIf.parted(game) < 0
	WhatIf.watching = false
	# no plan was handed in this time, so his war room has yet to hear what his companies are called
	for c: Dictionary in game.companies.values():
		if c.team == WhatIf.side:
			game.war.room.groups[War.SIDE[c.team]][c.name] = {Command.wing_of(Command.across(c.team, game.centre(c.team, c.name).x)): true}
	game.hud.hint("")
	_seat_player()
	if game.speed > 0.0:
		game.pause()
	game.hud.say(0, "", "%s, just before “%s”. Give another order, then press Space.%s" % [WhatIf._at(WhatIf.back.t), WhatIf.back.words, "" if same else " It did not come out exactly as it was fought."], "event")

func _open_battle() -> void:
	_appoint()
	if game.measure_s > 0.0:
		game._measure_start_usec = Time.get_ticks_usec()
		game._measure_frames_ms.clear()
		game._measure_contact_s = -1.0
	game.intent.visible = not game.quick
	game.hud.visible = true
	if game.war:
		var kept := {}
		for team in 2:
			var a: Dictionary = game.armies[team].raw
			kept[War.SIDE[team]] = {"name": game.armies[team].name, "cost": game.armies[team].cost, "units": a.units, "works": a.get("works", []), "rules": a.get("rules", [])}
		game.war.tell("about", {"seed": game.luck_seed, "map": Fight.field[0], "size": Fight.field[1], "armies": kept})
		game.war.phase("battle")
		if WhatIf.watching:
			pass        # nobody commands a battle that has been fought
		elif not Fight.realm and not (Duel.deploy_only or game.war.deployment_only):
			_seat_player()
		else:
			var cmd_team := int(Fight.fight.get("command_team", -1))
			if cmd_team in [0, 1] and not game.reins:
				game.reins = Reins.new()
				game.reins.game = game
				game.reins.team = cmd_team
				game.add_child(game.reins)
	for team in 2:
		if game.armies[team].says:
			game.hud.say(team, game.armies[team].name, game.armies[team].says, "order")
	Meetings.greet(game)
	if not game.reins:
		if Look.touch():
			game.hud.hint("Drag to turn, two fingers to move and zoom")
		else:
			game.hud.keys()
			game.cam.pan_keys = true
