class_name Duel
extends CanvasLayer
# First Crossing preset duel, skippable 10-second deployment reveal, session ceiling
# display, and honest deterministic prediction checking against battle events: called out
# on screen the moment one is decided, and listed again at the end.
# Plain Label.text only (never BBCode). Keeps fight.gd and lobby.gd thin.

const PRESET_MAP := "ford"
const PRESET_SIZE := "medium"
const PRESET_CREDITS := 3000
const PRESET_SEED := 1415
const RED_ARMY := "res://armies/crossing_host.json"
const BLUE_ARMY := "res://armies/crossing_spear.json"
const REVEAL_SECONDS := 10.0

static var active := false           # true for the First Crossing preset duel
static var deploy_only := false      # no orders, champions, recaps or model calls after lock
static var before := {}              # what was set before First Crossing, given back at the menu
static var tweak_team := -1          # >= 0 when returning via "Change one decision"

var _overlay: Control
var _timer_bar: ProgressBar
var _timer_lbl: Label
var _on_done := Callable()
var _left := 0.0
var _revealing := false

# Tracked factual milestones for prediction checking (never touches combat RNG).
var _tracking := false
var first_cross_team := -1
var first_cross_t := -1.0
var began_by_kind := [{}, {}]
var works_start := [[], []]          # per team: [{type, hp}]
var group_broken_at := {}            # "team:group" -> battle seconds
var _claims_shown := false
var _called := [false, false]        # teams whose prediction has been called out

static func preset_dict() -> Dictionary:
	return {
		"map": PRESET_MAP,
		"size": PRESET_SIZE,
		"credits": PRESET_CREDITS,
		"seed": PRESET_SEED,
		"red": RED_ARMY,
		"blue": BLUE_ARMY,
		"deployment_only": deploy_only,
	}

static func ceiling_text(game: Node) -> String:
	var war = game.war if game and "war" in game else null
	var dep := deploy_only or (war != null and bool(war.deployment_only))
	var sc: Dictionary = war.session_ceiling if war != null and typeof(war.session_ceiling) == TYPE_DICTIONARY else {}
	var drafts := 0
	if sc.has("draft_calls_planned") and sc.draft_calls_planned != null:
		drafts = int(sc.draft_calls_planned)
	elif game and "realm" in game and not game.realm:
		for t in 2:
			if Lobby.leads[t] in [3, 4, 5, 6]:
				drafts += 1
	var post_calls := int(sc.get("post_lock_calls", 0))
	var usage := str(sc.get("usage", "unknown"))
	if dep:
		return "Deployment-only · ceiling: %d draft %s, 0 post-lock calls (sent %d) · usage: %s" % [
			drafts, "call" if drafts == 1 else "calls", post_calls, usage
		]
	if drafts > 0:
		return "Live orders on · planned drafts: %d · post-lock wakes: %d · usage: %s" % [drafts, post_calls, usage]
	return "Offline duel · 0 model calls · usage: n/a"

# ---------------------------------------------------------------- plan reveal
func is_revealing() -> bool:
	return _revealing

func show_reveal(game: Node, on_done: Callable) -> void:
	if _revealing:
		return
	_revealing = true
	_on_done = on_done
	_left = REVEAL_SECONDS
	layer = 14
	if is_instance_valid(_overlay):
		_overlay.queue_free()

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.024, 0.018, 0.72)
	_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Lobby.UMBER_DEEP
	style.border_color = Lobby.GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(22)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 14
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	card.add_child(root)

	var title := Camp.text("FIRST CROSSING · PLANS REVEALED" if active else "PLANS REVEALED", 26, Lobby.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var sub := Camp.text(ceiling_text(game), 13, Lobby.INK_MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)
	for team in 2:
		cols.add_child(_build_side_card(game, team))

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 12)
	root.add_child(foot)

	_timer_bar = ProgressBar.new()
	_timer_bar.max_value = REVEAL_SECONDS
	_timer_bar.value = REVEAL_SECONDS
	_timer_bar.show_percentage = false
	_timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer_bar.custom_minimum_size = Vector2(260, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Lobby.GOLD
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.12, 0.08, 0.9)
	bg.set_corner_radius_all(3)
	_timer_bar.add_theme_stylebox_override("fill", fill)
	_timer_bar.add_theme_stylebox_override("background", bg)
	foot.add_child(_timer_bar)

	_timer_lbl = Camp.text("Starting in 10s", 13, Lobby.INK_MUTED)
	_timer_lbl.custom_minimum_size = Vector2(120, 0)
	foot.add_child(_timer_lbl)

	var skip := Camp.button("Skip → Fight", finish_reveal, 136)
	foot.add_child(skip)
	visible = true

func _build_side_card(game: Node, team: int) -> PanelContainer:
	var a: Dictionary = game.armies[team]
	var raw: Dictionary = a.get("raw", {})
	var accent: Color = Unit.TEAM[team].lightened(0.22)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.10, 0.08, 0.06, 0.92)
	s.border_color = accent
	s.border_width_top = 3
	s.border_width_bottom = 1
	s.border_width_left = 1
	s.border_width_right = 1
	s.set_corner_radius_all(4)
	s.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", s)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)

	var side_lbl := Camp.text("RED HOST" if team == 0 else "BLUE HOST", 11, accent.lightened(0.25))
	col.add_child(side_lbl)

	var name_lbl := Camp.text(str(a.get("name", "Unnamed")), 20, Lobby.INK)
	col.add_child(name_lbl)

	var works_list: Array = raw.get("works", []) if typeof(raw.get("works")) == TYPE_ARRAY else []
	var works_cost := 0
	for w in works_list:
		if typeof(w) == TYPE_DICTIONARY:
			works_cost += game.works_price(w)
	var men_cost: int = int(a.get("cost", 0)) - works_cost
	var stats := Camp.text(
		"%d men · %d credits (%d men%s)" % [
			int(a.get("men", 0)),
			int(a.get("cost", 0)),
			men_cost,
			(" + %d works" % works_cost) if works_cost > 0 else "",
		],
		13,
		Lobby.GOLD_BRIGHT
	)
	col.add_child(stats)

	var comp_lbl := Camp.text(_format_composition(raw), 12, Lobby.INK)
	comp_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comp_lbl.custom_minimum_size = Vector2(320, 0)
	col.add_child(comp_lbl)

	var form_lbl := Camp.text(_format_formations(raw), 12, Lobby.INK_MUTED)
	form_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form_lbl.custom_minimum_size = Vector2(320, 0)
	col.add_child(form_lbl)

	var pred := _prediction_label_text(raw, str(a.get("expects", "")))
	var p_box := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.06, 0.048, 0.036, 0.85)
	ps.border_color = Lobby.GOLD_DIM
	ps.set_border_width_all(1)
	ps.set_corner_radius_all(3)
	ps.set_content_margin_all(7)
	p_box.add_theme_stylebox_override("panel", ps)
	col.add_child(p_box)

	var p_lbl := Camp.text(pred, 12, Lobby.INK_QUOTE)
	p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p_lbl.custom_minimum_size = Vector2(300, 0)
	p_box.add_child(p_lbl)
	return panel

static func _format_composition(raw: Dictionary) -> String:
	var counts := {}
	for u in raw.get("units", []):
		if typeof(u) == TYPE_DICTIONARY and u.has("type"):
			var k := str(u.type)
			counts[k] = int(counts.get(k, 0)) + int(u.get("count", 1))
	var parts := []
	for k: String in counts:
		parts.append("%d %s" % [counts[k], k.replace("_", " ")])
	var wcounts := {}
	for w in raw.get("works", []):
		if typeof(w) == TYPE_DICTIONARY and w.has("type"):
			var wk := str(w.type)
			wcounts[wk] = int(wcounts.get(wk, 0)) + 1
	var wparts := []
	for wk: String in wcounts:
		wparts.append("%d %s" % [wcounts[wk], wk.replace("_", " ")])
	var out := "Forces: " + (", ".join(parts) if not parts.is_empty() else "none")
	if not wparts.is_empty():
		out += "\nWorks: " + ", ".join(wparts)
	return out

static func _format_formations(raw: Dictionary) -> String:
	var seen := {}
	var forms := []
	for r in raw.get("rules", []):
		if typeof(r) == TYPE_DICTIONARY and r.get("form"):
			var f := str(r.form)
			if not seen.has(f):
				seen[f] = true
				forms.append(f)
	var line := "Formations: " + (", ".join(forms) if not forms.is_empty() else "default line")
	var rules_n: int = raw.get("rules", []).size() if typeof(raw.get("rules")) == TYPE_ARRAY else 0
	if rules_n > 0:
		line += " · %d opening %s" % [rules_n, "rule" if rules_n == 1 else "rules"]
	return line

static func _prediction_label_text(raw: Dictionary, expects: String) -> String:
	var p = raw.get("predict")
	if typeof(p) == TYPE_DICTIONARY and p.has("kind"):
		var body := str(p.get("text", "")).strip_edges()
		if body == "":
			body = expects if expects != "" else str(p.kind).replace("_", " ")
		return "Prediction (%s, checkable):\n“%s”" % [str(p.kind).replace("_", " "), body]
	if expects.strip_edges() != "":
		return "Prediction (free text, unchecked):\n“%s”" % expects.strip_edges()
	return "Prediction: none submitted"

func finish_reveal() -> void:
	if not _revealing:
		return
	_revealing = false
	if is_instance_valid(_overlay):
		_overlay.queue_free()
		_overlay = null
	visible = false
	var cb := _on_done
	_on_done = Callable()
	if cb.is_valid():
		cb.call()

func _process(delta: float) -> void:
	if not _revealing:
		return
	_left -= minf(delta, 0.05)
	if is_instance_valid(_timer_bar):
		_timer_bar.value = maxf(0.0, _left)
	if is_instance_valid(_timer_lbl):
		_timer_lbl.text = "Starting in %ds" % maxi(0, ceili(_left))
	if _left <= 0.0:
		finish_reveal()

func _unhandled_input(event: InputEvent) -> void:
	if not _revealing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			finish_reveal()
			get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- tracking & checks
func begin(game: Node) -> void:
	_tracking = true
	first_cross_team = -1
	first_cross_t = -1.0
	began_by_kind = [{}, {}]
	works_start = [[], []]
	group_broken_at.clear()
	_claims_shown = false
	_called = [false, false]
	for u: Unit in game.men:
		began_by_kind[u.team][u.kind] = int(began_by_kind[u.team].get(u.kind, 0)) + 1
	for p: Dictionary in Works.pieces:
		if p.team in [0, 1] and not p.get("keep", false):
			works_start[p.team].append({"type": str(p.type), "hp": float(p.hp)})

func tick(game: Node) -> void:
	if not _tracking or game.over or not game.fighting:
		return
	var line := World.FORD_RIVER_HW if World.map == "ford" else 4.2
	if first_cross_team < 0:
		for u: Unit in game.men:
			if not u.alive() or u.safe or u.state == "flee":
				continue
			if (u.team == 0 and u.position.z > line) or (u.team == 1 and u.position.z < -line):
				first_cross_team = u.team
				first_cross_t = game.battle_time()
				break
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.broken and not group_broken_at.has(key):
			group_broken_at[key] = int(game.battle_time())
	if game.ticks % 15 == 0:
		_call_out(game)

# Say so on screen as soon as a prediction can no longer go the other way. Only reads the battle.
func _call_out(game: Node) -> void:
	# someone playing learns an enemy's claim only once it is decided, unless the plans were revealed
	if not _claims_shown:
		_claims_shown = true
		if game.reins == null or active or (game.war != null and game.war.plans_revealed):
			for team in 2:
				var claim := _claim(game.armies[team])
				if claim != "":
					game.hud.say(team, "", "%s predicts: “%s”" % [game.armies[team].name, claim], "event")
	for team in 2:
		var claim := _claim(game.armies[team])
		if claim == "" or _called[team]:
			continue
		var status := _decided(game, team, game.armies[team].raw.predict)
		if status == "":
			continue
		_called[team] = true
		var t := int(game.battle_time())
		var line := "%d:%02d · Prediction %s · %s: “%s”" % [t / 60, t % 60, "confirmed" if status == "TRUE" else "failed", game.armies[team].name, claim]
		game.hud.say(team, "", line, "event")
		if game.quick:
			print("CALLED ", line)

# the words of a checkable prediction, or "" if the plan has none
static func _claim(a: Dictionary) -> String:
	var p = a.get("raw", {}).get("predict")
	if typeof(p) != TYPE_DICTIONARY or not p.has("kind"):
		return ""
	var text := str(p.get("text", a.get("expects", ""))).strip_edges()
	return text if text != "" else str(p.kind).replace("_", " ")

# "TRUE" or "FALSE" once the end of the battle cannot change it, else "". Where nothing short of
# the end settles it (works can be mended), the end screen says.
func _decided(game: Node, team: int, p: Dictionary) -> String:
	var foe := 1 - team
	var now := int(game.battle_time())
	match str(p.kind):
		"cross_first":
			if first_cross_team >= 0:
				return _eval_prediction(game, team, -1, p)[0]
		"first_break":
			if not game.first_break.is_empty():
				return _eval_prediction(game, team, -1, p)[0]
			if now > float(p.get("within", 600.0)):
				return "FALSE"
		"kills_by":
			if _eval_prediction(game, team, -1, p)[0] == "TRUE":
				return "TRUE"
		"win_by":
			if game.battle_time() > float(p.get("within", 120.0)):
				return "FALSE"
		"hold_line":
			var key := "%d:%s" % [team, str(p.get("group", ""))]
			if not game.companies.has(key):
				return ""
			if group_broken_at.has(key):
				return _eval_prediction(game, team, -1, p)[0]
			if now >= float(p.get("seconds", 60.0)):
				return "TRUE"
		"enemy_casualties":      # the dead and those off the field stay so; men who yield can be freed
			if not Relief.on and 100.0 * _lost(game, foe) / maxi(1, game.began[foe]) >= float(p.get("pct", 50.0)):
				return "TRUE"
		"losses_under":
			if not Relief.on and 100.0 * _lost(game, team) / maxi(1, game.began[team]) >= float(p.get("pct", 35.0)):
				return "FALSE"
		"survive_kind":
			var unit := str(p.get("unit", ""))
			var start_n := int(began_by_kind[team].get(unit, 0))
			if not Relief.on and start_n > 0 and 100.0 * (start_n - _lost(game, team, unit)) / start_n < float(p.get("pct", 60.0)):
				return "FALSE"
	return ""

static func _lost(game: Node, team: int, kind := "") -> int:
	var n := 0
	for u: Unit in game.men:
		if u.team == team and (kind == "" or u.kind == kind) and u.state in ["dead", "gone"]:
			n += 1
	return n

func check_predictions(game: Node, won: int, _how: String) -> Array:
	var out := []
	for team in 2:
		var a: Dictionary = game.armies[team]
		var raw: Dictionary = a.get("raw", {})
		var p = raw.get("predict")
		var expects := str(a.get("expects", "")).strip_edges()
		if typeof(p) != TYPE_DICTIONARY or not p.has("kind"):
			if expects != "":
				out.append({
					"team": team,
					"name": str(a.name),
					"text": expects,
					"status": "UNCHECKED",
					"evidence": "free-text prediction; no structured check",
				})
			continue
		var kind := str(p.kind)
		var text := str(p.get("text", expects)).strip_edges()
		var res := _eval_prediction(game, team, won, p)
		out.append({
			"team": team,
			"name": str(a.name),
			"text": text if text != "" else kind.replace("_", " "),
			"status": res[0],
			"evidence": res[1],
		})
	return out

func _eval_prediction(game: Node, team: int, won: int, p: Dictionary) -> Array:
	var foe := 1 - team
	var kind := str(p.kind)
	match kind:
		"cross_first":
			var want := team if str(p.get("side", "own")) == "own" else foe
			if first_cross_team < 0:
				return ["FALSE", "nobody crossed into the far half"]
			var ok := first_cross_team == want
			return ["TRUE" if ok else "FALSE", "%s crossed first at %ds" % [str(game.armies[first_cross_team].name), int(first_cross_t)]]
		"kills_by":
			var unit := str(p.get("unit", ""))
			var need := int(p.get("at_least", 1))
			var got := 0
			for key: String in game.combat.tally:
				if key.begins_with("%d %s" % [team, unit]):
					got += int(game.combat.tally[key][1])
			return ["TRUE" if got >= need else "FALSE", "%s killed %d (needed %d+)" % [unit.replace("_", " "), got, need]]
		"first_break":
			var want := foe if str(p.get("side", "enemy")) == "enemy" else team
			var within := float(p.get("within", 600.0))
			if game.first_break.is_empty():
				return ["FALSE", "no company broke"]
			var best_t := 999999
			var best_team := -1
			var best_co := ""
			for t: int in game.first_break:
				var pair: Array = game.first_break[t]
				if int(pair[1]) < best_t:
					best_t = int(pair[1])
					best_team = t
					best_co = str(pair[0])
			var ok := best_team == want and float(best_t) <= within
			return ["TRUE" if ok else "FALSE", "%s's %s broke first at %ds" % [str(game.armies[best_team].name), best_co, best_t]]
		"enemy_casualties":
			var pct := float(p.get("pct", 50.0))
			var lost := 0
			var total := maxi(1, int(game.began[foe]))
			for u: Unit in game.men:
				if u.team == foe and (u.state in ["dead", "gone", "yield"] or u.safe):
					lost += 1
			var got_pct := 100.0 * float(lost) / float(total)
			return ["TRUE" if got_pct >= pct else "FALSE", "%d%% enemy losses (%d/%d, needed %.0f%%)" % [roundi(got_pct), lost, total, pct]]
		"losses_under":
			var pct := float(p.get("pct", 35.0))
			var lost := 0
			var total := maxi(1, int(game.began[team]))
			for u: Unit in game.men:
				if u.team == team and u.state in ["dead", "gone", "yield"]:
					lost += 1
			var got_pct := 100.0 * float(lost) / float(total)
			return ["TRUE" if got_pct < pct else "FALSE", "%d%% own losses (%d/%d, wanted under %.0f%%)" % [roundi(got_pct), lost, total, pct]]
		"works_hold":
			var wt := str(p.get("work", ""))
			var had := 0
			var intact := 0
			for piece: Dictionary in Works.pieces:
				if piece.team == team and not piece.get("keep", false) and (wt == "" or str(piece.type) == wt):
					had += 1
					if not piece.get("broken", false) and float(piece.get("hp", 0.0)) > 0.0:
						intact += 1
			if had == 0:
				return ["UNCHECKED", "no matching works placed"]
			return ["TRUE" if intact > 0 else "FALSE", "%d of %d intact at end" % [intact, had]]
		"win_by":
			var within := float(p.get("within", 120.0))
			var t: float = float(game.battle_time())
			var ok: bool = won == team and t <= within
			return ["TRUE" if ok else "FALSE", "ended at %ds (%s)" % [int(t), "won" if won == team else "did not win"]]
		"hold_line":
			var grp := str(p.get("group", ""))
			var secs := float(p.get("seconds", 60.0))
			var key := "%d:%s" % [team, grp]
			if not game.companies.has(key):
				return ["UNCHECKED", "group '%s' not found" % grp]
			if group_broken_at.has(key):
				var bt := float(group_broken_at[key])
				return ["TRUE" if bt >= secs else "FALSE", "%s broke at %ds (wanted %.0fs)" % [grp, int(bt), secs]]
			var ok: bool = float(game.battle_time()) >= secs
			return ["TRUE" if ok else "FALSE", "%s unbroken through %ds" % [grp, int(game.battle_time())]]
		"survive_kind":
			var unit := str(p.get("unit", ""))
			var pct := float(p.get("pct", 60.0))
			var start_n := int(began_by_kind[team].get(unit, 0))
			if start_n <= 0:
				return ["UNCHECKED", "no %s deployed" % unit.replace("_", " ")]
			var alive_n := 0
			for u: Unit in game.men:
				if u.team == team and u.kind == unit and u.alive() and u.state != "gone":
					alive_n += 1
			var got_pct := 100.0 * float(alive_n) / float(start_n)
			return ["TRUE" if got_pct >= pct else "FALSE", "%d%% %s survived (%d/%d, needed %.0f%%)" % [roundi(got_pct), unit.replace("_", " "), alive_n, start_n, pct]]
	return ["UNCHECKED", "unsupported prediction kind"]

func result_lines(game: Node, won: int, how: String, _dead: Array) -> PackedStringArray:
	var out := PackedStringArray()
	if Siege.on:
		out.append("Objective: Hold the keep courtyard (10 s) or outlast the clock.")
	elif active:
		out.append("Objective: First Crossing — break the enemy across the ford (3,000 credits each).")
	else:
		out.append("Objective: Break the opposing army on %s (%s)." % [World.map.replace("_", " "), World.size_name])
	for team in 2:
		var stayed := 0
		var dead_n := 0
		var hurt_n := 0
		var fled_n := 0
		var yielded_n := 0
		var ex_n := 0
		for u: Unit in game.men:
			if u.team != team:
				continue
			if u.state == "dead":
				dead_n += 1
			elif u.state == "gone":
				fled_n += 1
			elif game.accord != null and game.accord.exchanged.has(u):
				ex_n += 1
			elif u.state == "yield" or (game.accord != null and game.accord.kept(u)):
				yielded_n += 1
			else:
				stayed += 1
				if u.hp < u.k.hp * 0.7:
					hurt_n += 1
		out.append("%s losses: %d killed, %d fled, %d yielded, %d exchanged, %d hurt, %d standing." % [
			str(game.armies[team].name), dead_n, fled_n, yielded_n, ex_n, hurt_n, stayed
		])
	for c: Dictionary in check_predictions(game, won, how):
		out.append("[%s] %s: “%s” (%s)" % [c.status, c.name, c.text, c.evidence])
	return out
