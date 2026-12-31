class_name FightVerdict extends RefCounted
# How a battle ends: who won, why, and what is written down.

var game: Fight

func _init(of: Fight) -> void:
	game = of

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
	for c: Dictionary in game.companies.values():
		if c.team == lost and not c.turn.is_empty() and c.turn.up - game.nerve._up(c) > most:
			most = c.turn.up - game.nerve._up(c)
			worst = c
	if not worst.is_empty():
		var end := "none were left standing by %d seconds" % maxi(worst.gone if worst.gone >= 0 else int(game.battle_time()), worst.turn.t) if game.nerve._up(worst) == 0 else "%d of its %d were dead or fled after that" % [most, worst.turn.men]
		out.append("%s's %s %s %s at %d seconds; %s." % [game.armies[lost].name, worst.name, Tide.was(worst.name), worst.turn.why, worst.turn.t, end])
	if game.first_break.has(lost):
		out.append("%s's %s gave way first, at %d seconds." % [game.armies[lost].name, game.first_break[lost][0], game.first_break[lost][1]])
	var kills := {}
	for key: String in game.combat.tally:
		if key.begins_with(str(1 - lost)):
			var kind := key.get_slice(" ", 1)
			kills[kind] = kills.get(kind, 0) + game.combat.tally[key][1]
	var best := ""
	for kind: String in kills:
		if best == "" or kills[kind] > kills[best]:
			best = kind
	if best and kills[best] > 0 and out.size() < 2:
		out.append("%s's deadliest: %s, %d killed." % [game.armies[1 - lost].name, Fight.PLURAL.get(best, best), kills[best]])
	return out

# how: "field" (nobody left to fight), "surrender", "quarter" (let go) or "truce"
func _finish(won: int, how: String) -> void:
	if game.over:
		return
	game.over = true
	game.winner = won
	game.accord.after()
	var heroes: Array[Dictionary] = []
	if game.quick:
		heroes = Heroes.pick(game)
	if game.hud.chronicle:
		game.hud.chronicle.record_final_positions(game, won, how)
	var dead := [0, 0]
	for u in game.men:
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
			game.combat.disarm(u)
		elif won < 0:
			u.state = "hold"
		elif how == "quarter":
			u.state = "flee"
	var title: String = {"truce": "Truce", "draw": "Nobody wins"}.get(how, "No battle") if won < 0 else game.armies[won].name + " wins"
	var lost: String = game.armies[1 - maxi(won, 0)].name
	var why: String = {"field": "%s has no one left standing" % lost, "surrender": "%s lays down arms" % lost, "quarter": "%s is allowed to leave the field" % lost, "truce": "Both armies go home", "draw": "Nobody is left standing on either side", "standoff": "Neither side would come on, and both went home", "keep": "The courtyard is taken: the keep has fallen", "time": "The keep has held out", "overrun": "%s broke before relief arrived" % lost, "relieved": "%s held until the relief column arrived" % game.armies[maxi(won, 0)].name}[how]
	var cost := "%d dead under %s, %d under %s" % [dead[0], game.armies[0].name, dead[1], game.armies[1].name]
	var causes := _causes(1 - won) if won >= 0 else []
	var sup := game.combat.support_summary()
	var told := [why + ". " + cost + "."] + causes + game.accord.story()
	if Relief.on:
		told.append(game.relief.story_line())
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
			told.append("%s support: %s." % [game.armies[team].name, ", ".join(parts)])
	for team in 2:
		if game.armies[team].expects:
			told.append("%s expected: “%s”" % [game.armies[team].name, game.armies[team].expects])
	var worth := [{"name": game.armies[0].name, "had": 0, "lost": 0}, {"name": game.armies[1].name, "had": 0, "lost": 0}]
	for u in game.men:
		worth[u.team].had += Fight.price(u.kind)
		worth[u.team].lost += Fight.price(u.kind) if u.state == "dead" else 0
	WhatIf.record(game, won, dead)
	if game.hud.chronicle:
		if game._touch_ui:
			game._touch_ui.set_process_input(false)
			game.hud.chronicle.use_native_touch()
		Meetings.record(game, won, game.hud.chronicle._blow_by_team[1 - won] if won >= 0 else {})
		game.hud.verdict(game, {"how": how, "title": title, "why": why, "dead": dead, "worth": worth,
			"story": told, "duel": game.duel.result_lines(game, won, how, dead),
			"ceiling": Duel.ceiling_text(game), "what_if": not WhatIf.kept.is_empty(),
			"ledger": WhatIf.ledger(game), "heading": WhatIf.heading(game) if WhatIf.on else "",
			"takes": WhatIf.takes(game), "choosing": WhatIf.choosing(),
			"note": WhatIf.note(game) if WhatIf.on and not WhatIf.watching else "",
			"replayed": WhatIf.verdict_on_replay(game, won, dead) if WhatIf.watching else "",
			"can_watch": not WhatIf.kept.is_empty() and (not WhatIf.on or WhatIf.watching), "usage": _usage_line(),
			"call": {"winner": game.duel.call_winner, "decider": game.duel.call_decider, "won": won}, "predictions": game.duel.check_predictions(game, won, how)})
	game.hud.hint("")
	print("RESULT ", title, " how=", how, " left=", game.standing(won) if won >= 0 else 0, " dead=", dead, " t=", int(game.clock))
	if game.measure_s > 0.0:
		game._emit_measure()
	if game.drill:
		game.drill.report()
	if game.quick:
		print("TALLY ", game.combat.tally)
		print("SUPPORT ", sup)
		if Relief.on:
			print("RELIEF ", JSON.stringify(game.relief.result_info(how)))
		print("STORY ", " | ".join(told))
		print("HEROES ", " | ".join(heroes.map(func(h: Dictionary) -> String: return h.words)))
		if game.duel:
			print("PREDICT ", " | ".join(game.duel.check_predictions(game, won, how).map(func(c: Dictionary) -> String: return "%s %s: %s (%s)" % [c.status, c.name, c.claim, c.evidence])))
	for team in 2:
		game.command.news(team, "VERDICT: %s. %s. %s. %s" % [title, why, cost, " ".join(causes)])
	if game.war:
		await game.get_tree().create_timer(0.3).timeout
		game.war.report(game.command.report(0), game.command.report(1), game.battle_time(), game.accord.exchange_wire(), game.speed)
		var stood := {}
		for team in 2:
			stood[War.SIDE[team]] = game.standing(team)
		var result_payload := {"winner": War.SIDE[won] if won >= 0 else null, "how": how, "seconds": int(game.battle_time()), "dead": {"red": dead[0], "blue": dead[1]}, "standing": stood, "credits": worth, "story": told, "kills": game.combat.tally, "support": sup, "accord": game.accord.record(), "inputs": game.input_log, "tracks": game.tracks, "checkpoints": game.replay_checks}
		if Relief.on:
			result_payload["scenario"] = "relief"
			result_payload["relief"] = game.relief.result_info(how)
		game.war.tell("about", {"result": result_payload})
		await game.get_tree().create_timer(1.2).timeout
		game.war.phase("over")
		if Fight.realm:
			game.campaign._realm_over(how)
			return
		await game.get_tree().create_timer(1.0).timeout
		game._won = won
		Rivalry.score_battle(won)
		# not where the two sides have different tasks: the same plan cannot storm and hold
		if not (game.quick or game.auto or Siege.on or Relief.on or Duel.active or Front.phone or WhatIf.on):
			game.hud.rivalry(Rivalry.score() if Rivalry.round_no > 0 else "", Rivalry.button())
	if game.quick or game.auto:
		game.get_tree().quit()
