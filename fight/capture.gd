extends RefCounted
# "What the hell was that?" (F9): keeps what is needed to see the last moments again. Everything
# stays on this computer, in user://reports/. scripts/drill.py --report <folder> replays it.
# Idea from the Codex audit, docs/audit/2026-12-29-codex-proving-ground.md.

static func grab(game) -> String:
	var folder := "user://reports/%s" % Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute(folder)
	var armies := []
	for a: Dictionary in game.armies:
		armies.append(a.raw.duplicate(true))      # the army as it was laid out, not as it stands now
	var companies := []
	for c: Dictionary in game.companies.values():
		var men: Array = c.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe)
		var at := Vector3.ZERO
		var doing := {}
		for u: Unit in men:
			at += u.position / men.size()
			doing[u.order] = doing.get(u.order, 0) + 1
		companies.append({"side": War.SIDE[c.team], "name": c.name, "men": men.size(), "at": [snappedf(at.x, 0.1), snappedf(at.z, 0.1)], "orders": doing})
	var out := []
	var build := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "describe", "--always", "--dirty"], out) == 0:
		build = [str(out[0]).strip_edges()]
	var bundle := {
		"build": build[0] if build else str(ProjectSettings.get_setting("application/config/version", "unknown")),
		"seed": game.luck_seed, "map": game.field[0], "size": game.field[1], "tick": game.ticks, "seconds": game.battle_time(),
		"armies": armies, "inputs": game.input_log, "companies": companies,
		"runners": game.command.runners.map(func(r: Array) -> Dictionary: return {"due": r[0], "side": War.SIDE[r[1]], "order": str(r[2])}),
		"rules": [str(game.command.rules[0]), str(game.command.rules[1])],
		"captains": game.generals.map(func(g: Variant) -> Variant: return str(g.get("bound")) if g != null else null),
		"picked": game.reins.picked.keys() if game.reins else [],
		"news": [game.command.heard[0].duplicate(), game.command.heard[1].duplicate()],
		"camera": {"yaw": game.cam.yaw, "pitch": game.cam.pitch, "dist": game.cam.dist, "focus": [game.cam.focus.x, game.cam.focus.y, game.cam.focus.z]},
	}
	var f := FileAccess.open(folder + "/report.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(bundle, " "))
	f.close()
	if DisplayServer.get_name() != "headless":
		game.get_viewport().get_texture().get_image().save_png(folder + "/shot.png")
	return ProjectSettings.globalize_path(folder)
