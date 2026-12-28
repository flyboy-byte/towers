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
const INK_QUOTE := Color(0.90, 0.84, 0.71)
const GOLD := Color(0.84, 0.68, 0.36)
const GOLD_BRIGHT := Color(0.95, 0.82, 0.52)
const GOLD_DIM := Color(0.56, 0.44, 0.24, 0.65)
const UMBER := Color(0.10, 0.08, 0.06, 0.84)
const UMBER_DEEP := Color(0.07, 0.055, 0.04, 0.94)
const UMBER_LIGHT := Color(0.18, 0.14, 0.10, 0.90)
const STATUS_AI := Color(0.45, 0.86, 0.50)
const STATUS_WAIT := Color(0.92, 0.70, 0.28)
const STATUS_LOCAL := Color(0.68, 0.62, 0.52)

var _names: Array[Label] = []
var _quotes: Array[Label] = []
var _men: Array[Label] = []
var _status_dots: Array[Panel] = []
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
var _title_font: Font
var _body_font: Font

# files: army json paths; chosen: the two in use
func setup(files: Array, chosen: Array) -> void:
	_files = files
	_init_fonts()

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_title(root)
	_build_back(root)
	_build_side_panel(root, 0, files, chosen)
	_build_side_panel(root, 1, files, chosen)
	_build_fight_button(root)

func _build_back(parent: Control) -> void:
	var back := Camp.button("← Menu", func() -> void:
		Front.seen = false
		Front.going = false
		get_tree().reload_current_scene(), 96)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	back.offset_left = 18
	back.offset_top = 18
	back.tooltip_text = "Return to the main menu"
	parent.add_child(back)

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

func _init_fonts() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray([
		"Cinzel", "EB Garamond", "Palatino", "Georgia",
		"Liberation Serif", "DejaVu Serif", "serif",
	])
	serif.font_weight = 700
	serif.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_title_font = serif

	var sans := SystemFont.new()
	sans.font_names = PackedStringArray([
		"Inter", "Liberation Sans", "Noto Sans", "DejaVu Sans", "sans-serif",
	])
	sans.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_body_font = sans

func _build_title(parent: Control) -> void:
	var holder := PanelContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.offset_top = 18
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_stylebox_override("panel", _title_plate_style())
	parent.add_child(holder)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 3)
	holder.add_child(vbox)

	var top_rule := _rule(GOLD_BRIGHT, 2, 180)
	vbox.add_child(top_rule)

	var title := Label.new()
	title.text = "T O W E R S"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _title_font)
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", GOLD_BRIGHT)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.035, 0.02, 0.92))
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(title)

	var bot_rule := _rule(GOLD_DIM, 1, 120)
	vbox.add_child(bot_rule)

func _build_side_panel(parent: Control, team: int, files: Array, chosen: Array) -> void:
	var team_col: Color = Unit.TEAM[team]
	var accent: Color = team_col.lightened(0.18)
	var is_left := team == 0

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(372, 262)
	card.offset_bottom = -22
	if is_left:
		card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		card.grow_horizontal = Control.GROW_DIRECTION_END
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		card.offset_left = 24
	else:
		card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		card.offset_right = -24
	card.add_theme_stylebox_override("panel", _card_style(accent, is_left))
	parent.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	# Heraldic top bar in the army's real tunic color
	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(0, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)

	# Side eyebrow + men count badge
	var meta_row := HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_theme_constant_override("separation", 8)
	col.add_child(meta_row)

	var side_lbl := Label.new()
	side_lbl.text = "RED HOST" if is_left else "BLUE HOST"
	if Siege.on:
		side_lbl.text += " · HOLDS THE KEEP" if is_left else " · STORMS THE KEEP"
	elif Relief.on:
		side_lbl.text += " · HOLDS FOR RELIEF" if is_left else " · CUTS OFF RELIEF"
	side_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_lbl.add_theme_font_override("font", _body_font)
	side_lbl.add_theme_font_size_override("font_size", 11)
	side_lbl.add_theme_color_override("font_color", team_col.lightened(0.55))
	meta_row.add_child(side_lbl)

	var men_badge := PanelContainer.new()
	men_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	men_badge.add_theme_stylebox_override("panel", _badge_style(team_col))
	meta_row.add_child(men_badge)

	var men_lbl := Label.new()
	men_lbl.text = "0 men"
	men_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	men_lbl.add_theme_font_override("font", _body_font)
	men_lbl.add_theme_font_size_override("font_size", 12)
	men_lbl.add_theme_color_override("font_color", INK)
	men_badge.add_child(men_lbl)
	_men.append(men_lbl)

	# Commander name
	var name_lbl := Label.new()
	name_lbl.text = ""
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_font_override("font", _title_font)
	name_lbl.add_theme_font_size_override("font_size", 24)
	name_lbl.add_theme_color_override("font_color", INK)
	name_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	name_lbl.add_theme_constant_override("shadow_offset_y", 1)
	col.add_child(name_lbl)
	_names.append(name_lbl)

	# Plan quote (plain wrapped Label, never BBCode)
	var quote_lbl := Label.new()
	quote_lbl.text = ""
	quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote_lbl.custom_minimum_size = Vector2(316, 40)
	quote_lbl.max_lines_visible = 3
	quote_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	quote_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quote_lbl.add_theme_font_override("font", _body_font)
	quote_lbl.add_theme_font_size_override("font_size", 14)
	quote_lbl.add_theme_color_override("font_color", INK_QUOTE)
	quote_lbl.visible = true
	col.add_child(quote_lbl)
	_quotes.append(quote_lbl)

	# Brass hairline divider
	var div := ColorRect.new()
	div.color = GOLD_DIM
	div.custom_minimum_size = Vector2(0, 1)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(div)

	# who leads
	var who := OptionButton.new()
	who.custom_minimum_size = Vector2(0, 34)
	who.add_theme_font_override("font", _body_font)
	who.add_theme_font_size_override("font_size", 14)
	who.tooltip_text = "Who buys, places and commands this side"
	for l: String in LEADERS:
		who.add_item("Led by:  " + l)
	who.select(leads[team])
	who.item_selected.connect(func(i: int) -> void:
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
			_act_on(team))
	_style_option_button(who, accent)
	col.add_child(who)
	_who.append(who)

	# Army selector row
	var pick := OptionButton.new()
	pick.custom_minimum_size = Vector2(0, 34)
	pick.add_theme_font_override("font", _body_font)
	pick.add_theme_font_size_override("font_size", 14)
	for f: String in files:
		pick.add_item(f.get_file().get_basename().replace("_", " ").capitalize())
	if team < chosen.size():
		var idx := files.find(chosen[team])
		if idx >= 0:
			pick.select(idx)
	pick.item_selected.connect(func(i: int) -> void:
		if i >= 0 and i < _files.size():
			picked.emit(team, _files[i]))
	_style_option_button(pick, accent)
	col.add_child(pick)
	_picks.append(pick)

	# Status + Copy AI command row
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	foot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot_row)

	var status_row := HBoxContainer.new()
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_theme_constant_override("separation", 7)
	status_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	foot_row.add_child(status_row)

	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", _dot_style(STATUS_LOCAL))
	status_row.add_child(dot)
	_status_dots.append(dot)

	var status_lbl := Label.new()
	status_lbl.text = "Ready"
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_lbl.add_theme_font_override("font", _body_font)
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override("font_color", INK_MUTED)
	status_row.add_child(status_lbl)
	_status_labels.append(status_lbl)

	var link := Button.new()
	link.custom_minimum_size = Vector2(138, 30)
	link.visible = false
	link.add_theme_font_override("font", _body_font)
	link.add_theme_font_size_override("font_size", 12)
	_style_copy_button(link, false)
	link.pressed.connect(func() -> void: _act_on(team))
	foot_row.add_child(link)
	_links.append(link)

func _build_fight_button(parent: Control) -> void:
	var wrap := VBoxContainer.new()
	wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wrap.offset_bottom = -22
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_constant_override("separation", 8)
	parent.add_child(wrap)

	_build_field_bar(wrap)

	_fight_btn = Button.new()
	_fight_btn.text = "FIGHT"
	_fight_btn.custom_minimum_size = Vector2(236, 60)
	_fight_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fight_btn.add_theme_font_override("font", _title_font)
	_fight_btn.add_theme_font_size_override("font_size", 32)
	_style_fight_button(_fight_btn)
	_fight_btn.pressed.connect(_on_fight)
	wrap.add_child(_fight_btn)

	var hint := Label.new()
	hint.text = "Press Enter to begin"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_override("font", _body_font)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78, 0.80))
	hint.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.9))
	hint.add_theme_constant_override("outline_size", 4)
	wrap.add_child(hint)

func _build_field_bar(parent: Control) -> void:
	var bar := PanelContainer.new()
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", _field_bar_style())
	parent.add_child(bar)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)

	var map_lbl := Label.new()
	map_lbl.text = "FIELD"
	map_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_lbl.add_theme_font_override("font", _body_font)
	map_lbl.add_theme_font_size_override("font_size", 11)
	map_lbl.add_theme_color_override("font_color", INK_MUTED)
	row.add_child(map_lbl)

	_map_pick = OptionButton.new()
	_map_pick.custom_minimum_size = Vector2(118, 30)
	_map_pick.add_theme_font_override("font", _body_font)
	_map_pick.add_theme_font_size_override("font_size", 13)
	for label: String in FIELD_MAP_LABELS:
		_map_pick.add_item(label)
	var map_idx := FIELD_MAPS.find(_map)
	_map_pick.select(map_idx if map_idx >= 0 else 0)
	_map_pick.item_selected.connect(func(i: int) -> void:
		if _syncing_field or i < 0 or i >= FIELD_MAPS.size():
			return
		_map = FIELD_MAPS[i]
		field_picked.emit(_map, _size))
	_style_option_button(_map_pick, GOLD)
	row.add_child(_map_pick)

	var sep := ColorRect.new()
	sep.color = GOLD_DIM
	sep.custom_minimum_size = Vector2(1, 20)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sep)

	var size_lbl := Label.new()
	size_lbl.text = "SIZE"
	size_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_lbl.add_theme_font_override("font", _body_font)
	size_lbl.add_theme_font_size_override("font_size", 11)
	size_lbl.add_theme_color_override("font_color", INK_MUTED)
	row.add_child(size_lbl)

	_size_pick = OptionButton.new()
	_size_pick.custom_minimum_size = Vector2(102, 30)
	_size_pick.add_theme_font_override("font", _body_font)
	_size_pick.add_theme_font_size_override("font_size", 13)
	for label: String in FIELD_SIZE_LABELS:
		_size_pick.add_item(label)
	var size_idx := FIELD_SIZES.find(_size)
	_size_pick.select(size_idx if size_idx >= 0 else 0)
	_size_pick.item_selected.connect(func(i: int) -> void:
		if _syncing_field or i < 0 or i >= FIELD_SIZES.size():
			return
		_size = FIELD_SIZES[i]
		field_picked.emit(_map, _size))
	_style_option_button(_size_pick, GOLD)
	row.add_child(_size_pick)

	_purse_box = HBoxContainer.new()
	_purse_box.add_theme_constant_override("separation", 8)
	_purse_box.visible = false
	row.add_child(_purse_box)
	_purse_box.add_child(sep.duplicate())
	var purse_lbl: Label = size_lbl.duplicate()
	purse_lbl.text = "CREDITS"
	_purse_box.add_child(purse_lbl)
	_purse_pick = OptionButton.new()
	_purse_pick.custom_minimum_size = Vector2(84, 30)
	_purse_pick.add_theme_font_override("font", _body_font)
	_purse_pick.add_theme_font_size_override("font_size", 13)
	for n: int in PURSES:
		_purse_pick.add_item(str(n))
	_purse_pick.item_selected.connect(func(i: int) -> void:
		_called = [false, false]
		_ai_flags = [false, false]
		purse_picked.emit(PURSES[i]))
	_style_option_button(_purse_pick, GOLD)
	_purse_box.add_child(_purse_pick)

	_deploy_only_box = HBoxContainer.new()
	_deploy_only_box.add_theme_constant_override("separation", 6)
	_deploy_only_box.visible = false
	row.add_child(_deploy_only_box)
	_deploy_only_box.add_child(sep.duplicate())
	var dep_lbl: Label = size_lbl.duplicate()
	dep_lbl.text = "MODE"
	_deploy_only_box.add_child(dep_lbl)
	_deploy_only_pick = OptionButton.new()
	_deploy_only_pick.custom_minimum_size = Vector2(128, 30)
	_deploy_only_pick.add_theme_font_override("font", _body_font)
	_deploy_only_pick.add_theme_font_size_override("font_size", 12)
	_deploy_only_pick.add_item("Live orders")
	_deploy_only_pick.add_item("Deploy-only")
	_deploy_only_pick.tooltip_text = "Deploy-only: no model calls, orders, champions or recaps after lock"
	_deploy_only_pick.item_selected.connect(func(i: int) -> void: deploy_only_picked.emit(i == 1))
	_style_option_button(_deploy_only_pick, GOLD)
	_deploy_only_box.add_child(_deploy_only_pick)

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
	_style_copy_button(link, true)
	if is_inside_tree():
		get_tree().create_timer(COPY_RESET_SECONDS).timeout.connect(func() -> void:
			if is_instance_valid(link) and _copy_tokens[team] == token:
				_style_copy_button(link, false)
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
				_fight_btn.text = "FIGHT"
				_fight_btn.add_theme_font_size_override("font_size", 32)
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
		_fight_btn.text = "THEY PLAN…"
		_fight_btn.add_theme_font_size_override("font_size", 18)
		return
	if _missing() and not _sure:
		_sure = true
		_fight_btn.text = "START ANYWAY?"
		_fight_btn.add_theme_font_size_override("font_size", 22)
		return
	fight.emit()

func _refresh_status(team: int) -> void:
	if team >= _status_labels.size() or team >= _links.size():
		return
	var lbl := _status_labels[team]
	var dot := _status_dots[team]
	var open: bool = _commands[team] != ""       # there is a war room to join
	var lead: int = leads[team] if open else 0
	if _ai_flags[team] and leads[team] == 0:
		lead = 3        # someone joined without being asked
	_who[team].visible = open
	_picks[team].visible = lead == 0
	_links[team].visible = leads[team] > 0 and open and not _called[team]
	_links[team].text = ACTIONS[leads[team]]
	var look := [STATUS_LOCAL, INK_MUTED]
	lbl.text = WAITING[lead]
	if _ai_flags[team]:
		lbl.text = "Your army is ready" if leads[team] == 1 else (hired[team] if hired[team] else "The general is ready")
		look = [STATUS_AI, STATUS_AI.lightened(0.25)]
	elif hired[team] and CALLED.has(lead):
		lbl.text = hired[team]
		look = [STATUS_WAIT, STATUS_WAIT.lightened(0.2)]
	elif lead > 0:
		look = [STATUS_WAIT, STATUS_WAIT.lightened(0.2)]
	lbl.add_theme_color_override("font_color", look[1])
	dot.add_theme_stylebox_override("panel", _dot_style(look[0]))
	if _missing().is_empty() and _fight_btn:
		_sure = false
		_fight_btn.text = "FIGHT"
		_fight_btn.add_theme_font_size_override("font_size", 32)

func _rule(color: Color, height: int, width: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(width, height)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _title_plate_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.07, 0.05, 0.72)
	s.border_color = GOLD_DIM
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_top = 1
	s.border_width_bottom = 1
	s.set_corner_radius_all(4)
	s.content_margin_left = 34
	s.content_margin_right = 34
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.34)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	return s

func _card_style(accent: Color, is_left: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = UMBER
	s.border_color = GOLD_DIM.lerp(accent, 0.25)
	s.border_width_top = 1
	s.border_width_bottom = 1
	s.border_width_left = 3 if is_left else 1
	s.border_width_right = 1 if is_left else 3
	s.set_corner_radius_all(5)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.shadow_color = Color(0, 0, 0, 0.38)
	s.shadow_size = 7
	s.shadow_offset = Vector2(0, 3)
	return s

func _field_bar_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = UMBER
	s.border_color = GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = Color(0, 0, 0, 0.36)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	return s

func _badge_style(team_col: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = team_col.darkened(0.45)
	s.bg_color.a = 0.85
	s.border_color = GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(10)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s

func _dot_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(5)
	return s

func _style_option_button(pick: OptionButton, accent: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = UMBER_LIGHT
	normal.border_color = GOLD_DIM
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.24, 0.19, 0.13, 0.96)
	hover.border_color = GOLD.lerp(accent, 0.25)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = UMBER_DEEP
	pressed.border_color = GOLD_BRIGHT

	pick.add_theme_stylebox_override("normal", normal)
	pick.add_theme_stylebox_override("hover", hover)
	pick.add_theme_stylebox_override("pressed", pressed)
	pick.add_theme_stylebox_override("focus", hover)
	pick.add_theme_color_override("font_color", INK)
	pick.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	pick.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	pick.add_theme_color_override("font_focus_color", INK)

	var popup := pick.get_popup()
	var p_bg := StyleBoxFlat.new()
	p_bg.bg_color = UMBER_DEEP
	p_bg.border_color = GOLD_DIM
	p_bg.set_border_width_all(1)
	p_bg.set_corner_radius_all(4)
	p_bg.content_margin_left = 4
	p_bg.content_margin_right = 4
	p_bg.content_margin_top = 4
	p_bg.content_margin_bottom = 4

	var p_hov := StyleBoxFlat.new()
	p_hov.bg_color = Color(0.28, 0.21, 0.13, 0.95)
	p_hov.set_corner_radius_all(3)

	popup.add_theme_stylebox_override("panel", p_bg)
	popup.add_theme_stylebox_override("hover", p_hov)
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	popup.add_theme_font_override("font", _body_font)
	popup.add_theme_font_size_override("font_size", 14)

func _style_copy_button(btn: Button, copied: bool) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.16, 0.26, 0.16, 0.92) if copied else Color(0.17, 0.13, 0.09, 0.92)
	normal.border_color = STATUS_AI if copied else GOLD_DIM
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.19, 0.31, 0.19, 0.96) if copied else Color(0.25, 0.19, 0.13, 0.96)
	hover.border_color = STATUS_AI.lightened(0.2) if copied else GOLD

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = UMBER_DEEP
	pressed.border_color = GOLD_BRIGHT

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", STATUS_AI.lightened(0.35) if copied else GOLD_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE if copied else GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", INK)

func _style_fight_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.36, 0.11, 0.09, 0.94)
	normal.border_color = GOLD
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(5)
	normal.shadow_color = Color(0, 0, 0, 0.40)
	normal.shadow_size = 7
	normal.shadow_offset = Vector2(0, 3)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.48, 0.15, 0.11, 0.97)
	hover.border_color = GOLD_BRIGHT
	hover.shadow_color = Color(0.84, 0.68, 0.36, 0.28)
	hover.shadow_size = 10

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.26, 0.08, 0.06, 0.98)
	pressed.border_color = GOLD_BRIGHT
	pressed.shadow_size = 6
	pressed.shadow_offset = Vector2(0, 2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.76))
	btn.add_theme_color_override("font_pressed_color", INK)
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.03, 0.9))
	btn.add_theme_constant_override("outline_size", 4)
