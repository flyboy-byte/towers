class_name FightCampaign extends RefCounted
# A whole war, one battle at a time: the map, and the battles the war room hands over.

var game: Fight
var map_view: CanvasLayer

func _init(of: Fight) -> void:
	game = of

func _open_map() -> void:
	game.hud.visible = false
	if ResourceLoader.exists("res://realm_view.gd"):
		map_view = load("res://realm_view.gd").new()
		game.add_child(map_view)
		if map_view.has_signal("length_picked"):
			map_view.length_picked.connect(func(len_name: String) -> void:
				if game.war:
					game.war.tell("about", {"length": len_name}))
		if map_view.has_signal("human_action"):
			map_view.human_action.connect(func(payload: Dictionary, cb: Callable) -> void:
				if game.war:
					game.war.ask("about", payload, cb)
				elif cb.is_valid():
					cb.call(false, {"error": "no war room"}))
		if "can_rematch" in map_view:
			map_view.can_rematch = game.home_url != ""
		if map_view.has_signal("again_wanted"):
			map_view.again_wanted.connect(func(who: Array, sz: String) -> void:
				if game.home_url == "":
					return
				var home := War.new()
				home.base = game.home_url
				game.add_child(home)
				home.ask("war", {"who": who, "size": sz}, func(ok: bool, data: Dictionary) -> void:
					if not ok:
						return
					Fight.war_url = str(data.url)
					Fight.realm = true
					Fight.fight = {}
					Fight.fought = 0
					game.get_tree().reload_current_scene.call_deferred()))
		if map_view.has_signal("leave_wanted"):
			map_view.leave_wanted.connect(game.evening._leave_war)

func _realm_says(data: Dictionary) -> void:
	if game.started:
		return
	if game.war_bar:
		game.war_bar.show_war(data)
	if map_view:
		map_view.show_realm(data.realm)
	if data.has("fight") and int(data.fight.id) != Fight.fought:
		if game.quick or not (map_view and map_view.has_method("ask_battle")):
			Fight.fight = data.fight
			Fight.fight["command_team"] = -1
			game.get_tree().reload_current_scene()
		else:
			map_view.ask_battle(data.fight, func(cmd_team: int) -> void:
				Fight.fight = data.fight
				Fight.fight["command_team"] = cmd_team
				game.get_tree().reload_current_scene())
	elif game.quick and data.realm.stage == "over":
		print("REALM ", data.realm.winner, " ", data.realm.lords)
		game.get_tree().quit()

func _realm_battle() -> void:
	for team in 2:
		var p: Dictionary = Fight.fight.plans[War.SIDE[team]]
		p.advance_after = 0.0
		if Fight.fight.has("lords"):
			var lname := str(Fight.fight.lords.get(War.SIDE[team], ""))
			if lname != "":
				p["commander"] = lname
		game._deploy(team, p)
		game.led[team] = true
		game.armies[team].agent = Fight.fight.led[War.SIDE[team]]
	if Fight.fight.has("pages") and game.war:
		for team in 2:
			game.war.pages[team] = str(Fight.fight.pages.get(War.SIDE[team], ""))
		if int(Fight.fight.get("command_team", -1)) in [0, 1]:
			game.war.tell("about", {"command": War.SIDE[int(Fight.fight.command_team)]})       # his agent stands aside
	var w_left := [0, 0]
	if Fight.fight.has("wounded"):
		for team in 2:
			w_left[team] = int(Fight.fight.wounded.get(War.SIDE[team], 0))
	var w_shown := w_left.duplicate()
	for u in game.men:
		u.nerve = clampf(u.nerve + float(Fight.fight.nerve[War.SIDE[u.team]]), 0.05, 1.0)
		if w_left[u.team] > 0:
			u.hp = minf(u.hp, 65.0)
			w_left[u.team] -= 1
	game.hud.say(0, "", "The battle of %s" % Fight.fight.place, "event")
	for team in 2:
		if w_shown[team] > 0 and Fight.fight.has("lords"):
			game.hud.say(team, str(Fight.fight.lords.get(War.SIDE[team], "")), "%d survivors still carry wounds." % w_shown[team], "event")
	for rm in Fight.fight.get("rematches", []):
		if typeof(rm) == TYPE_DICTIONARY:
			var rline := "%s (%d men) face %s again!" % [str(rm.get("name", "Spared men")), int(rm.get("men", 0)), str(rm.get("spared_by", ""))]
			var rltr = rm.get("letter", null)
			if typeof(rltr) == TYPE_DICTIONARY and str(rltr.get("words", "")) != "":
				rline += " (%s wrote: “%s”)" % [str(rltr.get("from", "")), str(rltr.get("words", ""))]
			game.hud.say(0, "", rline, "event")
	game.evening._go()

# the war goes on: tell the room who is left, look at the field a while, then back to the map
func _realm_over(how: String) -> void:
	var left := {"red": {}, "blue": {}}
	var hurt := {"red": 0, "blue": 0}
	for u in game.men:
		if u.state != "dead" and not game.accord.kept(u):
			var side_key: String = War.SIDE[u.team]
			var side: Dictionary = left[side_key]
			side[u.kind] = side.get(u.kind, 0) + 1
			if u.hp < 70.0:
				hurt[side_key] = int(hurt[side_key]) + 1
	await game.get_tree().create_timer(0.2 if game.quick else 9.0).timeout
	game.war.tell("result", {"id": int(Fight.fight.id), "winner": War.SIDE[game.winner] if game.winner >= 0 else null, "how": how, "left": left, "wounded": hurt})
	await game.get_tree().create_timer(1.0).timeout
	Fight.fought = int(Fight.fight.id)
	Fight.fight = {}
	game.get_tree().reload_current_scene()
