class_name Lobby
extends CanvasLayer
# The medieval start screen, floating around the live drawn-up armies so the
# middle of the field stays clear. All external/agent text uses plain Label.text.

signal picked(team: int, path: String)
signal field_picked(map: String, size: String)
signal fight
signal camp(team: int)              # the player wants to place this army
signal led_by(who: Array)
signal purse_picked(credits: int)
signal deploy_only_picked(on: bool)
signal summon(team: int, who: String)      # an AI general to be brought in, or "" to send it away

const FIELD_MAPS := ["meadow", "ridge", "ford", "wood", "village", "bridge", "hillfort", "sunken_road", "keep"]
const FIELD_MAP_LABELS := ["Meadow", "Ridge", "Ford", "Wood", "Village", "Bridge", "Hillfort", "Sunken road", "Keep (siege)"]
const FIELD_SIZES := ["small", "medium", "large"]
const FIELD_SIZE_LABELS := ["Small", "Medium", "Large"]

# who leads a side, the button that goes with it, and what we are waiting for
const LEADERS := ["The computer", "Me", "A friend", "An AI agent I connect", "GPT Sol", "Claude Sonnet", "Claude Opus"]
const ACTIONS := ["", "Place my army", "Copy their link", "Copy AI command", "Call Sol", "Call Sonnet", "Call Opus"]
const WAITING := ["Ready", "Buy and place your men", "Send them the link", "Paste the command in a terminal", "Uses your Codex plan", "Uses your Claude plan", "Uses your Claude plan"]
const CALLED := {4: "sol", 5: "sonnet", 6: "opus"}
const COPIED_LABEL := "Copied"
const COPY_RESET_SECONDS := 2.0

const INK := Color(0.95, 0.90, 0.78)
const INK_MUTED := Color(0.79, 0.72, 0.59)
const GOLD := Color(0.84, 0.68, 0.36)
const GOLD_BRIGHT := Color(0.95, 0.82, 0.52)
const GOLD_DIM := Color(0.56, 0.44, 0.24, 0.65)
const UMBER := Color(0.10, 0.08, 0.06, 0.84)
const UMBER_DEEP := Color(0.07, 0.055, 0.04, 0.94)
const UMBER_LIGHT := Color(0.18, 0.14, 0.10, 0.90)
const STATUS_AI := Color(0.45, 0.86, 0.50)
const STATUS_WAIT := Color(0.92, 0.70, 0.28)

var _names: Array[Label] = []
var _quotes: Array[Label] = []
var _men: Array[Label] = []
var _status_labels: Array[Label] = []
var _picks: Array[OptionButton] = []
var _map_pick: OptionButton
var _size_pick: OptionButton
var _map := "meadow"
var _size := "medium"
var _syncing_field := false
var _links: Array[Button] = []
var _fight_btn: Button
var _files: Array = []
var _commands := ["", ""]
var _pages := ["", ""]
var _who: Array[OptionButton] = []
static var leads := [1, 0]      # you against the computer; kept when another field is picked
var _sure := false               # asked once whether to fight without a general
var hired := ["", ""]             # what the war room says about a called general
const PURSES := [1000, 1500, 2000, 3000, 4000, 5000]
static var purse := 1000
var _purse_box: HBoxContainer
var _purse_pick: OptionButton
var _deploy_only_box: HBoxContainer
var _deploy_only_pick: OptionButton
var _called := [false, false]
var _ai_flags := [false, false]
var _copy_tokens := [0, 0]

# files: army json paths; chosen: the two in use
func setup(files: Array, chosen: Array) -> void:
	_files = files
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Look.theme()
	for side: String in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, 14)
	add_child(root)

	# the ground and the rules along the top, an army at either side, the fight between them
	var page := VBoxContainer.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(page)
	_build_field_bar(page)
	var sky := Control.new()
	sky.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(sky)
	var row := BoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	page.add_child(row)
	var fit := func() -> void: row.vertical = root.size.x < 720.0      # a phone held upright: one above the other
	root.resized.connect(fit)
	fit.call_deferred()
	_build_side_panel(row, 0, files, chosen)
	_build_fight_button(row)
	_build_side_panel(row, 1, files, chosen)

func _build_back(parent: Control) -> void:
	parent.add_child(Page.button("← Menu", func() -> void:
		Front.seen = false
		Front.going = false
		get_tree().reload_current_scene(), 86, "Return to the main menu"))

# info: {"name", "says", "men", "ai", "secret"?}; ai is true once an agent has sent its plan
func show_side(team: int, info: Dictionary) -> void:
	if team < 0 or team >= 2 or team >= _names.size():
		return
	var is_ai := bool(info.get("ai", false))
	if bool(info.get("secret", false)):
		# Plans stay hidden until both sides lock: never leak size, cost, or words.
		_names[team].text = "Plan sealed" if is_ai or bool(info.get("locked", false)) else "Planning…"
		_men[team].text = "? men · ? credits"
		_quotes[team].text = "Hidden until both plans are locked."
		_ai_flags[team] = is_ai
		_refresh_status(team)
		return
	var commander := str(info.get("name", "Unnamed"))
	var says := str(info.get("says", ""))
	var count := int(info.get("men", 0))
	_names[team].text = commander
	_men[team].text = "%d %s · %d credits" % [count, "man" if count == 1 else "men", int(info.get("cost", 0))]
	if says != "":
		_quotes[team].text = "“%s”" % says
	else:
		_quotes[team].text = ""
	_ai_flags[team] = is_ai
	_refresh_status(team)

# the shell command that connects an agent to each side; empty when there is no war room
func set_links(red: String, blue: String) -> void:
	_commands = [red, blue]
	for team in 2:
		if team < _links.size():
			_refresh_status(team)

# the address a friend opens to lead a side
func set_pages(pages: Array) -> void:
	_pages = pages
	for team in _who.size():
		_refresh_status(team)

# initialize battlefield map and size pickers without emitting field_picked
func setup_field(map: String, size: String) -> void:
	var m := map.to_lower().strip_edges()
	var s := size.to_lower().strip_edges()
	var map_idx := FIELD_MAPS.find(m)
	var size_idx := FIELD_SIZES.find(s)
	if map_idx < 0:
		map_idx = 0
	if size_idx < 0:
		size_idx = 0
	_map = FIELD_MAPS[map_idx]
	_size = FIELD_SIZES[size_idx]
	_syncing_field = true
	if is_instance_valid(_map_pick):
		_map_pick.select(map_idx)
	if is_instance_valid(_size_pick):
		_size_pick.select(size_idx)
	_syncing_field = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			var focus := get_viewport().gui_get_focus_owner()
			if focus is LineEdit or focus is TextEdit:
				return
			if focus is OptionButton and focus.get_popup().visible:
				return
			if focus is BaseButton and focus != _fight_btn:
				return
			_on_fight()
			get_viewport().set_input_as_handled()

func _build_side_panel(parent: Control, team: int, files: Array, chosen: Array) -> void:
	var side := "red" if team == 0 else "blue"
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_END
	card.size_flags_stretch_ratio = 1.5
	var leaf := Page.leaf(12)
	leaf.border_width_top = 5
	leaf.border_color = Look.col(side)
	card.add_theme_stylebox_override("panel", leaf)
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	card.add_child(col)

	var top := "RED ARMY" if team == 0 else "BLUE ARMY"
	if Siege.on:
		top += " · HOLDS THE KEEP" if team == 0 else " · STORMS THE KEEP"
	elif Relief.on:
		top += " · HOLDS FOR RELIEF" if team == 0 else " · CUTS OFF RELIEF"
	col.add_child(_fitted(Page.words(top, 15, side, "title")))
	_names.append(Page.words("", 24, "title", "title"))
	col.add_child(_fitted(_names[team]))
	_men.append(Page.words("0 men", 16, "soft"))
	col.add_child(_fitted(_men[team]))
	var quote := Page.words("", 16, "ink", "italic")
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.custom_minimum_size = Vector2(150, 40)
	quote.max_lines_visible = 3
	quote.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(quote)
	_quotes.append(quote)

	var who := Page.pick(LEADERS.map(func(l: String) -> String: return "Led by:  " + l), func(i: int) -> void:
		if CALLED.has(leads[team]) and _called[team]:
			summon.emit(team, "")
		_called[team] = false
		_ai_flags[team] = false
		leads[team] = i
		led_by.emit(leads)
		_sure = false
		if i == 0 and _picks[team].selected >= 0:
			picked.emit(team, _files[_picks[team].selected])
		_refresh_status(team)
		if i == 1:
			_act_on(team), "Who buys, places and commands this side")
	who.select(leads[team])
	who.fit_to_longest_item = false
	col.add_child(who)
	_who.append(who)

	var pick := Page.pick(files.map(func(f: String) -> String: return f.get_file().get_basename().replace("_", " ").capitalize()), func(i: int) -> void:
		if i >= 0 and i < _files.size():
			picked.emit(team, _files[i]), "Which ready-made army fights here")
	if team < chosen.size() and files.has(chosen[team]):
		pick.select(files.find(chosen[team]))
	pick.fit_to_longest_item = false
	col.add_child(pick)
	_picks.append(pick)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.custom_minimum_size.y = Page.high()
	col.add_child(foot)
	var status := Page.words("Ready", 16, "soft")
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_fitted(status))
	_status_labels.append(status)
	var link := Page.button("", func() -> void: _act_on(team))
	link.visible = false
	foot.add_child(link)
	_links.append(link)

# one line that shortens itself instead of widening the page
func _fitted(l: Label) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l

func _build_fight_button(parent: Control) -> void:
	var wrap := VBoxContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wrap)
	_fight_btn = Page.button("FIGHT", _on_fight, 170, "Enter", "lead")
	_fight_btn.custom_minimum_size.y = 58
	_fight_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	wrap.add_child(_fight_btn)
	_fight_says("FIGHT")

func _fight_says(what: String) -> void:
	_fight_btn.text = what
	_fight_btn.add_theme_font_size_override("font_size", 30 if what.length() < 8 else 20)

func _build_field_bar(parent: Control) -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Page.leaf())
	parent.add_child(bar)
	var row := HFlowContainer.new()       # a narrow window gets a second line
	row.add_theme_constant_override("h_separation", 14)
	bar.add_child(row)
	_build_back(row)

	_map_pick = Page.pick(FIELD_MAP_LABELS, func(i: int) -> void:
		if not _syncing_field:
			_map = FIELD_MAPS[i]
			field_picked.emit(_map, _size))
	_map_pick.select(maxi(0, FIELD_MAPS.find(_map)))
	_named(row, "Field", _map_pick)
	_size_pick = Page.pick(FIELD_SIZE_LABELS, func(i: int) -> void:
		if not _syncing_field:
			_size = FIELD_SIZES[i]
			field_picked.emit(_map, _size))
	_size_pick.select(maxi(0, FIELD_SIZES.find(_size)))
	_named(row, "Size", _size_pick)
	_purse_pick = Page.pick(PURSES, func(i: int) -> void:
		_called = [false, false]
		_ai_flags = [false, false]
		purse_picked.emit(PURSES[i]))
	_purse_box = _named(row, "Credits", _purse_pick)
	_purse_box.visible = false
	_deploy_only_pick = Page.pick(["Live orders", "Deploy-only"], func(i: int) -> void: deploy_only_picked.emit(i == 1),
		"Deploy-only: no model calls, orders, champions or recaps after lock")
	_deploy_only_box = _named(row, "Mode", _deploy_only_pick)
	_deploy_only_box.visible = false

static func _named(row: Control, what: String, pick: Control) -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.add_child(Page.words(what, 16, "soft"))
	pair.add_child(pick)
	row.add_child(pair)
	return pair

# what the war room gives each side to spend; 0 or an odd sum: not chosen here
func set_purse(n: int) -> void:
	_purse_box.visible = n in PURSES
	if n in PURSES:
		_purse_pick.select(PURSES.find(n))

func set_deploy_only(on: bool, show_picker: bool = true) -> void:
	if is_instance_valid(_deploy_only_box):
		_deploy_only_box.visible = show_picker
	if is_instance_valid(_deploy_only_pick):
		_deploy_only_pick.select(1 if on else 0)

# open the camp, or copy what the friend or the agent needs
func _act_on(team: int) -> void:
	var link := _links[team]
	if leads[team] == 1:
		camp.emit(team)
		_call_generals()        # they plan while you do
		return
	if CALLED.has(leads[team]):
		_call_generals()
		return
	DisplayServer.clipboard_set(_pages[team] if leads[team] == 2 else _commands[team])
	_copy_tokens[team] += 1
	var token: int = _copy_tokens[team]
	link.text = COPIED_LABEL
	if is_inside_tree():
		get_tree().create_timer(COPY_RESET_SECONDS).timeout.connect(func() -> void:
			if is_instance_valid(link) and _copy_tokens[team] == token:
				_refresh_status(team))

func _call_generals() -> void:
	for team in 2:
		if CALLED.has(leads[team]) and not _called[team] and _commands[team] != "":
			_called[team] = true
			summon.emit(team, CALLED[leads[team]])
			_refresh_status(team)

func set_hired(notes: Array) -> void:
	hired = notes
	for team in _who.size():
		if _called[team] and (hired[team].contains("did not come") or hired[team].contains("not on this")):
			_called[team] = false       # let the player try again
			if _fight_btn and _fight_btn.text == "THEY PLAN…":
				_fight_says("FIGHT")
		_refresh_status(team)

func _missing() -> Array:
	return range(2).filter(func(t: int) -> bool: return leads[t] > 0 and not _ai_flags[t] and _commands[t] != "")

func _on_fight() -> void:
	for team: int in _missing():
		if leads[team] == 1:
			_call_generals()
			camp.emit(team)         # nobody fights for you while you lead
			return
	_call_generals()
	if _missing().any(func(t: int) -> bool: return CALLED.has(leads[t]) and _called[t]):
		_fight_says("THEY PLAN…")
		return
	if _missing() and not _sure:
		_sure = true
		_fight_says("START ANYWAY?")
		return
	fight.emit()

func _refresh_status(team: int) -> void:
	if team >= _status_labels.size() or team >= _links.size():
		return
	var lbl := _status_labels[team]
	var open: bool = _commands[team] != ""       # there is a war room to join
	var lead: int = leads[team] if open else 0
	if _ai_flags[team] and leads[team] == 0:
		lead = 3        # someone joined without being asked
	_who[team].visible = open
	_picks[team].visible = lead == 0
	_links[team].visible = leads[team] > 0 and open and not _called[team]
	_links[team].text = ACTIONS[leads[team]]
	var ink := "soft"
	lbl.text = WAITING[lead]
	if _ai_flags[team]:
		lbl.text = "Your army is ready" if leads[team] == 1 else (hired[team] if hired[team] else "The general is ready")
		ink = "green"
	elif hired[team] and CALLED.has(lead):
		lbl.text = hired[team]
		ink = "mark"
	elif lead > 0:
		ink = "mark"
	lbl.add_theme_color_override("font_color", Look.col(ink))
	if _missing().is_empty() and _fight_btn:
		_sure = false
		_fight_says("FIGHT")
