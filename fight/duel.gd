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
const BOTH := 2                     # two sides did it on the very same step: neither was first
var first_cross_team := -1
var first_cross_tick := -1
var began_by_kind := [{}, {}]
var works_start := [[], []]          # per team: [{type, hp}]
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

	var pred := _prediction_label_text(game, a)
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

# What the game will check, in words made from the condition alone. A general's own words are
# never shown as the thing that came true: they may claim far more than the condition does.
static func claim_words(game: Node, p: Dictionary) -> String:
	var unit: String = game.PLURAL.get(str(p.get("unit", "")), str(p.get("unit", "")).replace("_", " "))
	var enemy_side := str(p.get("side", "")) == "enemy"
	match str(p.kind):
		"cross_first":
			return "%s crosses into the far half first" % ("the enemy" if enemy_side else "this army")
		"first_break":
			var who := "a company of this army" if str(p.get("side", "enemy")) == "own" else "an enemy company"
			return "%s breaks first%s" % [who, ", within %d seconds" % int(p.within) if p.has("within") else ""]
		"kills_by":
			return "its %s kill at least %d" % [unit, int(p.get("at_least", 1))]
		"enemy_casualties":
			return "the enemy loses at least %d%% of its men" % roundi(float(p.get("pct", 50.0)))
		"losses_under":
			return "it loses fewer than %d%% of its men" % roundi(float(p.get("pct", 35.0)))
		"works_hold":
			var work := str(p.get("work", "")).replace("_", " ")
			return "at least one of its %s is still sound at the end" % ("works" if work == "" else work + " pieces")
		"win_by":
			return "it wins within %d seconds" % int(p.get("within", 120.0))
		"hold_line":
			return "its %s company does not break for %d seconds" % [str(p.get("group", "")), int(p.get("seconds", 60.0))]
		"survive_kind":
			return "at least %d%% of its %s are not lost" % [roundi(float(p.get("pct", 60.0))), unit]
	return str(p.kind).replace("_", " ")

static func _checkable(a: Dictionary) -> bool:
	var p = a.get("raw", {}).get("predict")
	return typeof(p) == TYPE_DICTIONARY and p.has("kind")

# what the general said about it, if anything: commentary only
static func _said(a: Dictionary) -> String:
	var p = a.get("raw", {}).get("predict")
	var text := str(p.get("text", "")).strip_edges() if typeof(p) == TYPE_DICTIONARY else ""
	return text if text != "" else str(a.get("expects", "")).strip_edges()

static func _prediction_label_text(game: Node, a: Dictionary) -> String:
	var said := _said(a)
	if _checkable(a):
		var out := "To be checked: %s." % claim_words(game, a.raw.predict)
		return out if said == "" else "%s\nIn their words: “%s”" % [out, said]
	if said != "":
		return "Prediction (free text, unchecked):\n“%s”" % said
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
	first_cross_tick = -1
	began_by_kind = [{}, {}]
	works_start = [[], []]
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
		var crossed := [false, false]
		for u: Unit in game.men:
			if not u.alive() or u.safe or u.state == "flee":
				continue
			if (u.team == 0 and u.position.z > line) or (u.team == 1 and u.position.z < -line):
				crossed[u.team] = true
		if crossed[0] or crossed[1]:
			first_cross_team = BOTH if crossed[0] and crossed[1] else (0 if crossed[0] else 1)
			first_cross_tick = game.ticks
	if game.ticks % 15 == 0:
		_call_out(game)

# Say so on screen as soon as a prediction can no longer go the other way. Only reads the battle.
func _call_out(game: Node) -> void:
	# someone playing learns an enemy's claim only once it is decided, unless the plans were revealed
	if not _claims_shown:
		_claims_shown = true
		if game.reins == null or active or (game.war != null and game.war.plans_revealed):
			for team in 2:
				if _checkable(game.armies[team]):
					game.hud.say(team, "", "%s predicts: %s" % [game.armies[team].name, claim_words(game, game.armies[team].raw.predict)], "event")
	for team in 2:
		if not _checkable(game.armies[team]) or _called[team]:
			continue
		var status := _decided(game, team, game.armies[team].raw.predict)
		if status == "":
			continue
		_called[team] = true
		var t := int(game.battle_time())
		var word: String = {"TRUE": "confirmed", "FALSE": "failed", "TIE": "undecided, both at once"}.get(status, "not settled")
		var line := "%d:%02d · Prediction %s · %s: %s" % [t / 60, t % 60, word, game.armies[team].name, claim_words(game, game.armies[team].raw.predict)]
		game.hud.say(team, "", line, "event")
		if game.quick:
			print("CALLED ", line)

# "TRUE", "FALSE" or "TIE" once the end of the battle cannot change it, else "". Where nothing short of
# the end settles it (works can be mended), the end screen says.
func _decided(game: Node, team: int, p: Dictionary) -> String:
	var foe := 1 - team
	var now: float = game.battle_time()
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
			if game.companies[key].has("broke_tick"):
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

# One meaning for each man, used by the claims, the tallies and the end screen.
# "killed", "fled" (ran and did not come back) and "held" (a prisoner) are losses. A man being
# tended under the accord, walking home from an exchange, rescued or merely knocked down is not.
static func fate(game: Node, u: Unit) -> String:
	if u.state == "dead":
		return "killed"
	if u.state == "gone" or (u.state == "flee" and not u.feigning()):
		return "fled"
	if game.accord != null and game.accord.held.has(u):
		return "held"
	if game.accord != null and game.accord.going.has(u):
		return "fit"
	return "held" if u.state == "yield" else "fit"

static func casualties(game: Node, team: int, kind := "") -> int:
	var n := 0
	for u: Unit in game.men:
		if u.team == team and (kind == "" or u.kind == kind) and fate(game, u) != "fit":
			n += 1
	return n

# the losses nothing can undo, for calling a claim while the fight is still on:
# a runner can rally and a prisoner can be freed, the dead and the gone cannot come back
static func _lost(game: Node, team: int, kind := "") -> int:
	var n := 0
	for u: Unit in game.men:
		if u.team == team and (kind == "" or u.kind == kind) and u.state in ["dead", "gone"]:
			n += 1
	return n

# battle seconds at a step of the simulation
static func _secs(game: Node, tick: int) -> float:
	return maxf(0.0, tick * game.TICK - 4.0)

func check_predictions(game: Node, won: int, _how: String) -> Array:
	var out := []
	for team in 2:
		var a: Dictionary = game.armies[team]
		if not _checkable(a):
			if _said(a) != "":
				out.append({"team": team, "name": str(a.name), "claim": "", "said": _said(a), "status": "UNCHECKED", "evidence": "free text, nothing to check"})
			continue
		var res := _eval_prediction(game, team, won, a.raw.predict)
		out.append({"team": team, "name": str(a.name), "claim": claim_words(game, a.raw.predict), "said": _said(a), "status": res[0], "evidence": res[1]})
	return out

func _eval_prediction(game: Node, team: int, won: int, p: Dictionary) -> Array:
	var foe := 1 - team
	var kind := str(p.kind)
	match kind:
		"cross_first":
			var want := team if str(p.get("side", "own")) == "own" else foe
			if first_cross_team < 0:
				return ["FALSE", "nobody crossed into the far half"]
			var at := int(_secs(game, first_cross_tick))
			if first_cross_team == BOTH:
				return ["TIE", "both sides crossed at the same moment, %ds" % at]
			var ok := first_cross_team == want
			return ["TRUE" if ok else "FALSE", "%s crossed first at %ds" % [str(game.armies[first_cross_team].name), at]]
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
			var first := [-1, -1]      # the step each side first had a company break
			var names := ["", ""]
			for c: Dictionary in game.companies.values():
				if c.has("broke_tick") and (first[c.team] < 0 or int(c.broke_tick) < first[c.team]):
					first[c.team] = int(c.broke_tick)
					names[c.team] = str(c.name)
			if first[0] < 0 and first[1] < 0:
				return ["FALSE", "no company broke"]
			if first[0] == first[1]:
				return ["TIE", "a company on each side broke at the same moment, %ds" % int(_secs(game, first[0]))]
			var side := 0 if first[1] < 0 or (first[0] >= 0 and first[0] < first[1]) else 1
			var t := _secs(game, first[side])
			var ok := side == want and t <= within
			return ["TRUE" if ok else "FALSE", "%s's %s broke first at %ds" % [str(game.armies[side].name), names[side], int(t)]]
		"enemy_casualties", "losses_under":
			var whose := foe if kind == "enemy_casualties" else team
			var pct := float(p.get("pct", 50.0 if kind == "enemy_casualties" else 35.0))
			var lost := casualties(game, whose)
			var total := maxi(1, int(game.began[whose]))
			var got_pct := 100.0 * float(lost) / float(total)
			var ok := got_pct >= pct if kind == "enemy_casualties" else got_pct < pct
			return ["TRUE" if ok else "FALSE", "%d of %d lost, %d%%" % [lost, total, roundi(got_pct)]]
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
			var c: Dictionary = game.companies[key]
			if c.has("broke_tick"):
				var bt := _secs(game, int(c.broke_tick))
				return ["TRUE" if bt >= secs else "FALSE", "%s broke at %ds" % [grp, int(bt)]]
			if float(game.battle_time()) >= secs:
				return ["TRUE", "%s unbroken after %ds" % [grp, int(game.battle_time())]]
			if c.men.all(func(u: Unit) -> bool: return fate(game, u) != "fit"):
				return ["FALSE", "%s was wiped out by %ds" % [grp, int(game.battle_time())]]
			return ["UNCHECKED", "the battle ended at %ds, before the time was up" % int(game.battle_time())]
		"survive_kind":
			var unit := str(p.get("unit", ""))
			var pct := float(p.get("pct", 60.0))
			var start_n := int(began_by_kind[team].get(unit, 0))
			if start_n <= 0:
				return ["UNCHECKED", "no %s deployed" % unit.replace("_", " ")]
			var kept := start_n - casualties(game, team, unit)
			var got_pct := 100.0 * float(kept) / float(start_n)
			return ["TRUE" if got_pct >= pct else "FALSE", "%d of %d kept, %d%%" % [kept, start_n, roundi(got_pct)]]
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
			match fate(game, u):
				"killed":
					dead_n += 1
				"fled":
					fled_n += 1
				"held":
					yielded_n += 1
				_:
					if game.accord != null and game.accord.exchanged.has(u):
						ex_n += 1
					else:
						stayed += 1
						if u.hp < u.k.hp * 0.7:
							hurt_n += 1
		out.append("%s losses: %d killed, %d fled, %d yielded, %d exchanged, %d hurt, %d standing." % [
			str(game.armies[team].name), dead_n, fled_n, yielded_n, ex_n, hurt_n, stayed
		])
	for c: Dictionary in check_predictions(game, won, how):
		out.append("[%s] %s: %s (%s)" % [c.status, c.name, c.claim if c.claim != "" else "“%s”" % c.said, c.evidence])
	return out
