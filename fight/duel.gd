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
const REVEAL_SECONDS := 12.0
# what a watcher may say will decide it; said aloud, never judged by the game
const DECIDERS := ["cavalry", "archers", "morale", "terrain", "formation", "command"]

static var active := false           # true for the First Crossing preset duel
static var deploy_only := false      # no orders, champions, recaps or model calls after lock
static var before := {}              # what was set before First Crossing, given back at the menu

var _overlay: Control
var _timer_bar: ProgressBar
var _timer_lbl: Label
var _pause: Button
var _cards: Array[Control] = []
var _call_row: Control
var _tags: Array[Label] = []         # a name over each company while the armies are shown
var _on_done := Callable()
var _at := 0.0
var _step := -1
var _paused := false
var _revealing := false
var _game: Node
var _was_manual := false
var call_winner := -1                # the watcher's own guess, if they made one
var call_decider := ""

# Tracked factual milestones for prediction checking (never touches combat RNG).
var _tracking := false
const BOTH := 2                     # two sides did it on the very same step: neither was first
var first_cross_team := -1
var first_cross_tick := -1
var began_by_kind := [{}, {}]
var works_start := [[], []]          # per team: [{type, hp}]
var _claims_shown := false
var _called := [false, false]        # teams whose prediction has been called out
var _tested := {}                    # company -> when the enemy first reached it or killed a man of it: before that, holding proves nothing
var _none_left := [-1.0, -1.0]       # since when nobody is left to do the killing a side foretold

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
	_game = game
	_on_done = on_done
	_at = 0.0
	_step = -1
	_paused = false
	call_winner = -1
	call_decider = ""
	_was_manual = game.cam.manual
	game.cam.manual = false
	game.cam.guided = true
	layer = 14

	# nothing but the cards and the buttons takes the mouse: the field stays free to look round
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.theme = Look.theme()
	add_child(_overlay)
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var narrow := Look.compact(screen)

	var head := VBoxContainer.new()
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	head.offset_top = 10
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(head)
	for line: Array in [["First Crossing" if active else World.map.replace("_", " ").capitalize(), "head", "lead_ink"], [_objective(), "small", "lead_ink"], [ceiling_text(game), "small", "lead_ink"]]:
		var l := Look.label(line[0], line[1], line[2], screen)
		l.add_theme_color_override("font_outline_color", Look.col("ground"))
		l.add_theme_constant_override("outline_size", 6)
		head.add_child(l)

	var foot := VBoxContainer.new()
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_bottom = -10
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 8)
	_overlay.add_child(foot)

	var cards := BoxContainer.new()
	cards.vertical = screen.x < 720.0
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.add_theme_constant_override("separation", 8 if narrow else int(maxf(16.0, screen.x - 2 * 400.0 - 48.0)))
	foot.add_child(cards)
	var wide := 400.0 if not narrow else (screen.x - 24.0 if cards.vertical else (screen.x - 24.0) / 2.0)
	_cards = []
	for team in 2:
		var card := _build_side_card(game, team, wide, screen)
		cards.add_child(card)
		_cards.append(card)

	# someone who commands a side is not asked to bet on it
	_call_row = null
	if game.reins == null and 1 not in Lobby.leads:
		_call_row = _build_call(game, screen)
		foot.add_child(_call_row)

	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 10)
	foot.add_child(bar)
	_timer_bar = ProgressBar.new()
	_timer_bar.max_value = REVEAL_SECONDS
	_timer_bar.show_percentage = false
	_timer_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer_bar.custom_minimum_size = Vector2(120 if narrow else 260, 10)
	_timer_bar.add_theme_stylebox_override("fill", Look.box(Look.col("gold"), Look.col("gold"), 0, 3, 0))
	_timer_bar.add_theme_stylebox_override("background", Look.box(Look.col("ground", 0.9), Look.col("frame_edge"), 1, 3, 0))
	bar.add_child(_timer_bar)
	_timer_lbl = Look.label("", "small", "lead_ink", screen)
	_timer_lbl.custom_minimum_size = Vector2(44, 0)
	bar.add_child(_timer_lbl)
	_pause = Look.button("Pause", _toggle_pause, "plate", 110)
	bar.add_child(_pause)
	bar.add_child(Look.button("Skip to battle", finish_reveal, "lead", 170))

	_raise_tags(game)
	visible = true
	_show_step(0)

func _objective() -> String:
	if Siege.on:
		return "Take the keep courtyard, or hold it until the time runs out"
	if Relief.on:
		return "Hold until relieved"
	return "Break the other army"

func _toggle_pause() -> void:
	_paused = not _paused
	_pause.text = "Go on" if _paused else "Pause"
	_show_step(_step)

# 0 the field, 1 red, 2 blue, 3 both from above. Paused, both cards are there to compare.
func _show_step(step: int) -> void:
	_step = step
	for team in 2:
		_cards[team].modulate.a = 1.0 if _paused or step == 3 or step == team + 1 else 0.0
		_cards[team].mouse_filter = Control.MOUSE_FILTER_STOP if _cards[team].modulate.a > 0.0 else Control.MOUSE_FILTER_IGNORE
	for tag in _tags:
		tag.set_meta("on", _paused or step == 3 or (step > 0 and int(tag.get_meta("team")) == step - 1))

# where the lens goes for each part; a drag or the wheel takes it over for good
func _aim(delta: float) -> void:
	var cam: StoryCamera = _game.cam
	if cam.manual:
		return
	var step := 3 if _paused else _step      # paused, take in both
	var only := step - 1 if step in [1, 2] else -1
	var sum := Vector3.ZERO
	var n := 0
	for u: Unit in _game.men:
		if only < 0 or u.team == only:
			sum += u.position
			n += 1
	var mid: Vector3 = sum / maxi(n, 1)
	var spread := 6.0
	for u: Unit in _game.men:
		if only < 0 or u.team == only:
			spread = maxf(spread, u.position.distance_to(mid))
	# red is looked at from the front, then blue, then both side on from high up
	var view: Array = [[0.9, 0.45, spread * 2.2], [PI - 0.3, 0.7, spread * 2.3], [0.3, 0.7, spread * 2.3], [-PI / 2.0 + 0.3, 1.0, spread * 3.1]][step]
	var ease := 1.0 - exp(-delta * 2.2)
	# aim a little short of the men on a small screen, so that they stand above the cards
	var low := 0.2 if Look.compact(get_viewport().get_visible_rect().size) else 0.0
	cam.want = mid + Vector3(sin(view[0]), 0.0, -cos(view[0])) * cam.dist * low
	cam.yaw = lerp_angle(cam.yaw, view[0], ease)
	cam.pitch = lerpf(cam.pitch, view[1], ease)
	cam.dist = lerpf(cam.dist, clampf(view[2], 14.0, 96.0), ease)

func _raise_tags(game: Node) -> void:
	_tags = []
	var found := {}
	for u: Unit in game.men:
		var key := "%d:%s" % [u.team, u.group]
		var c: Dictionary = found.get_or_add(key, {"team": u.team, "name": u.group, "n": 0, "sum": Vector3.ZERO, "kinds": {}})
		c.n += 1
		c.sum += u.position
		c.kinds[u.kind] = int(c.kinds.get(u.kind, 0)) + 1
	# the biggest first, so that they get the best places; a lone surgeon or engine needs no flag
	var list: Array = found.values().filter(func(c: Dictionary) -> bool: return c.n >= 3)
	list.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.n > y.n)
	for c: Dictionary in list:
		var kind: String = c.kinds.keys()[0]
		var what: String = "%d %s" % [c.n, game.PLURAL.get(kind, kind) if c.kinds.size() == 1 else "men"]
		var tag := Look.label("%s · %s" % [str(c.name).replace("_", " "), what], "small", "lead_ink")
		tag.add_theme_stylebox_override("normal", Look.box(Look.col("red" if c.team == 0 else "blue", 0.92), Look.col("gold"), 1, 3, 4))
		tag.set_meta("team", c.team)
		tag.set_meta("at", c.sum / c.n + Vector3(0, 2.6, 0))
		_overlay.add_child(tag)
		_overlay.move_child(tag, 0)      # under the cards and buttons
		_tags.append(tag)

# hold each name over its company, stacked upwards where two would sit on each other
func _place_tags() -> void:
	var taken: Array[Rect2] = []
	for tag in _tags:
		var at: Vector3 = tag.get_meta("at")
		if not tag.has_meta("on") or not tag.get_meta("on") or _game.cam.is_position_behind(at):
			tag.visible = false
			continue
		var r := Rect2(_game.cam.unproject_position(at) - Vector2(tag.size.x / 2.0, tag.size.y), tag.size)
		for i in 8:
			var hit := taken.filter(func(o: Rect2) -> bool: return o.intersects(r))
			if hit.is_empty():
				break
			r.position.y = hit[0].position.y - r.size.y - 2.0
		taken.append(r)
		tag.position = r.position
		tag.visible = true

func _build_call(game: Node, screen: Vector2) -> Control:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 8)
	var ask := Look.label("Your call, if you like:", "small", "lead_ink", screen)
	ask.add_theme_color_override("font_outline_color", Look.col("ground"))
	ask.add_theme_constant_override("outline_size", 6)
	row.add_child(ask)
	var who := Look.options(["Who wins?", str(game.armies[0].name), str(game.armies[1].name)], func(i: int) -> void:
		call_winner = i - 1
		_hold())
	who.custom_minimum_size.x = 190
	row.add_child(who)
	var why := Look.options(["What decides it?"] + DECIDERS.map(func(d: String) -> String: return d.capitalize()), func(i: int) -> void:
		call_decider = DECIDERS[i - 1] if i > 0 else ""
		_hold())
	why.custom_minimum_size.x = 210
	row.add_child(why)
	return row

# choosing takes a moment: stop the clock for it
func _hold() -> void:
	if not _paused:
		_toggle_pause()

func _build_side_card(game: Node, team: int, wide: float, screen: Vector2) -> PanelContainer:
	var a: Dictionary = game.armies[team]
	var raw: Dictionary = a.get("raw", {})
	var panel := Look.panel("plate")
	panel.custom_minimum_size = Vector2(wide, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	panel.add_child(col)

	var works_cost := 0
	for w in (raw.get("works", []) if typeof(raw.get("works")) == TYPE_ARRAY else []):
		if typeof(w) == TYPE_DICTIONARY:
			works_cost += game.works_price(w)
	var mounted := 0
	var shooting := 0
	var foot := 0
	for u: Unit in game.men:
		if u.team == team:
			if u.mounted:
				mounted += 1
			elif u.shoots():
				shooting += 1
			else:
				foot += 1
	var lines: Array = [
		[str(a.get("name", "Unnamed")), "head", "red" if team == 0 else "blue"],
		["%d men · %d credits%s" % [int(a.get("men", 0)), int(a.get("cost", 0)), (" (%d on works)" % works_cost) if works_cost > 0 else ""], "body", "plate_ink"],
		["%d mounted · %d shooting · %d on foot" % [mounted, shooting, foot], "body", "plate_ink"],
		[_format_composition(raw), "small", "plate_ink"],
		[_format_formations(raw), "small", "soft"],
		[_prediction_label_text(game, a), "small", "mark"],
	]
	if game.war != null:
		var past := str(game.war.records.get(str(game.war.arms.get(War.SIDE[team], "")), ""))
		if past != "":
			lines.insert(1, [past, "small", "soft"])
	for line: Array in lines:
		var l := Look.label(line[0], line[1], line[2], screen)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wide - 36.0, 0)
		col.add_child(l)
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
			return "its %s company does not break for %d seconds" % [str(p.get("group", "")).replace("_", " "), int(p.get("seconds", 60.0))]
		"flank":
			return "an enemy company is taken in the flank%s" % (" within %d seconds" % int(p.within) if p.has("within") else "")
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
	_tags = []
	visible = false
	# whoever was steering the view keeps it
	_game.cam.guided = false
	_game.cam.manual = _game.cam.manual or _was_manual
	if _game.fx:
		_game.fx.sound("horn", Vector3.ZERO)
	var cb := _on_done
	_on_done = Callable()
	if cb.is_valid():
		cb.call()

func _process(delta: float) -> void:
	if not _revealing:
		return
	if not _paused:
		_at += minf(delta, 0.05)
		var step := mini(3, int(_at / (REVEAL_SECONDS / 4.0)))
		if step != _step:
			_show_step(step)
	_aim(minf(delta, 0.05))
	_place_tags()
	_timer_bar.value = _at
	_timer_lbl.text = "%ds" % maxi(0, ceili(REVEAL_SECONDS - _at))
	if _at >= REVEAL_SECONDS:
		finish_reveal()

func _unhandled_input(event: InputEvent) -> void:
	if not _revealing or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_SPACE, KEY_P]:
		_toggle_pause()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		finish_reveal()
	else:
		return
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
	_tested = {}
	_none_left = [-1.0, -1.0]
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
		for key: String in game.companies:
			var c: Dictionary = game.companies[key]
			if not _tested.has(key) and (c.engaged > 0 or c.men.any(func(u: Unit) -> bool: return u.state == "dead")):
				_tested[key] = float(game.battle_time())
		_call_out(game)

# Say so on screen as soon as a prediction can no longer go the other way. Only reads the battle.
func _call_out(game: Node) -> void:
	# someone playing learns an enemy's claim only once it is decided, unless the plans were revealed
	if not _claims_shown:
		_claims_shown = true
		if game.reins == null or active or (game.war != null and game.war.plans_revealed):
			for team in 2:
				if _checkable(game.armies[team]):
					game.hud.say(team, "", "%s predicts: %s" % [game.armies[team].name, claim_words(game, game.armies[team].raw.predict)], "claim")
	for team in 2:
		if not _checkable(game.armies[team]) or _called[team]:
			continue
		var status := _decided(game, team, game.armies[team].raw.predict)
		if status == "":
			continue
		_called[team] = true
		var t := int(game.battle_time())
		var word: String = {"TRUE": "confirmed", "FALSE": "failed", "TIE": "undecided, both at once"}.get(status, "not settled")
		var line := "%d:%02d · Prediction %s · %s: %s (%s)" % [t / 60, t % 60, word, game.armies[team].name, claim_words(game, game.armies[team].raw.predict), _eval_prediction(game, team, -1, game.armies[team].raw.predict)[1]]
		game.hud.say(team, "", line, "claim")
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
			# all of them dead or gone, and time enough for the last arrow to land and the last fire to burn out
			var unit := str(p.get("unit", ""))
			if Relief.on or _lost(game, team, unit) < int(began_by_kind[team].get(unit, 0)):
				_none_left[team] = -1.0
			elif _none_left[team] < 0.0:
				_none_left[team] = now
			elif now - _none_left[team] > 8.0:
				return "FALSE"
		"win_by":
			if game.battle_time() > float(p.get("within", 120.0)):
				return "FALSE"
		"flank":
			if now > float(p.get("within", 600.0)) or _eval_prediction(game, team, -1, p)[0] == "TRUE":
				return _eval_prediction(game, team, -1, p)[0]
		"hold_line":
			var key := "%d:%s" % [team, str(p.get("group", ""))]
			if not game.companies.has(key):
				return ""
			if game.companies[key].has("broke_tick"):
				return _eval_prediction(game, team, -1, p)[0]
			if now >= float(p.get("seconds", 60.0)):
				return _eval_prediction(game, team, -1, p)[0]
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
			var gone := not Relief.on and _lost(game, team, unit) >= int(began_by_kind[team].get(unit, 0))
			return ["TRUE" if got >= need else "FALSE", "%s killed %d, %d claimed%s" % [game.PLURAL.get(unit, unit.replace("_", " ")), got, need, ", and none of them are left" if got < need and gone else ""]]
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
				return ["FALSE", "no company %s" % ("broke" if game.over else "has broken yet")]
			if first[0] == first[1]:
				return ["TIE", "a company on each side broke at the same moment, %ds" % int(_secs(game, first[0]))]
			var side := 0 if first[1] < 0 or (first[0] >= 0 and first[0] < first[1]) else 1
			var t := _secs(game, first[side])
			var ok := side == want and t <= within
			return ["TRUE" if ok else "FALSE", "%s's %s broke first at %ds" % [str(game.armies[side].name), names[side], int(t)]]
		"flank":
			var first: Dictionary = {}
			for c: Dictionary in game.companies.values():
				if c.team == foe and c.has("flank_tick") and (first.is_empty() or int(c.flank_tick) < int(first.flank_tick)):
					first = c
			if first.is_empty():
				return ["FALSE", "no enemy company was%s" % (" by %ds" % int(game.battle_time()) if not game.over else "")]
			var t := _secs(game, int(first.flank_tick))
			return ["TRUE" if t <= float(p.get("within", 600.0)) else "FALSE", "%s's %s, at %ds" % [str(game.armies[foe].name), str(first.name).replace("_", " "), int(t)]]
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
			if not game.over:
				return ["FALSE", "still being fought at %ds" % int(t)]
			return ["TRUE" if ok else "FALSE", "ended at %ds (%s)" % [int(t), "won" if won == team else "did not win"]]
		"hold_line":
			var grp := str(p.get("group", ""))
			var secs := float(p.get("seconds", 60.0))
			var key := "%d:%s" % [team, grp]
			if not game.companies.has(key):
				return ["UNCHECKED", "group '%s' not found" % grp]
			var c: Dictionary = game.companies[key]
			if float(game.battle_time()) >= secs and float(_tested.get(key, INF)) >= secs:
				return ["UNCHECKED", "no enemy had come at %s by %ds" % [grp.replace("_", " "), int(secs)]]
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
