class_name CampScreen extends RefCounted
# The placement screen itself: the shop, the top row, the panel for what is picked. It builds and shows them.

const SHOP_GROUPS := [
	["FRONT LINE", ["shield", "pike", "spearman", "heavy_spear", "sword", "halberd", "axe", "berserker", "netman", "levy"]],
	["BOWS & THROWN", ["archer", "crossbow", "javelin", "firepot", "ballista"]],
	["RIDERS", ["horse", "lancer", "knight"]],
	["OFFICERS & SUPPORT", ["standard", "drummer", "sergeant", "surgeon", "carpenter"]],
]
const OFFICER_HELP := {
	"standard": "Boosts courage & rallying within 9 m. Joins the nearest company (<14 m) when battle starts.",
	"drummer": "Faster march, breath & orders within 14 m. Joins the nearest company (<14 m) when battle starts.",
	"sergeant": "Slower tiring & swaps spent front men. Joins the nearest company (<14 m) when battle starts.",
	"surgeon": "Tends badly hurt men resting behind the line (up to 4 at once). Hardly fights.",
	"carpenter": "Repairs damaged field works when the enemy is not close. Hardly fights.",
	"ballista": "Long-range bolt pierces a whole file. Very slow to load & move; keep foot in front.",
}
const SHOP_WIDE := 256        # the shop page and its margin: what is left is the field
const SHORT := {"heavy_spear": "Heavy spears", "firepot": "Fire pots", "standard": "Standards"}      # the whole name does not fit a tile
const SPACING := [["Tight", 1.05], ["Normal", 1.4], ["Loose", 2.2]]
const SHAPES := ["line", "wall", "hedge", "ring", "wedge", "loose"]

var camp: Camp
var _works_head: Button
var _works_grid: GridContainer
var _works_open := false
var _shop: VBoxContainer
var _rows := {}
var _tiles := {}                # kind -> what its tile says
var _purse: Label
var _purse_bar: ProgressBar
var _army_stat: Label
var _card: PanelContainer
var _title: Label
var _sub_note: Label
var _company_row: Control
var _stand_row: HFlowContainer
var _above: HFlowContainer
var _keys: Control
var _side: Control
var _who: Label
var _multi_row: Control
var _work_row: Control
var _idle_row: Control
var _size_btns: Array[Button] = []
var _turn_btns: Array[Button] = []
var _shape_btns := {}
var _copy_btn: Button
var _work_copy_btn: Button
var _gap_pick: OptionButton
var _form_pick: OptionButton
var _plan_line: Button
var _multi_gap_pick: OptionButton
var _multi_plan_line: Button
var _work_len_btns: Array[Button] = []
var _undo_btn: Button
var _preset_pick: OptionButton
# Make one company of several: one press, and Undo takes it back.
var _multi_join_btn: Button

func _init(of: Camp) -> void:
	camp = of

func _panel(at: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Page.leaf())
	p.set_anchors_preset(at)
	camp.add_child(p)
	return p

func _build() -> void:
	camp._over = Control.new()
	camp._over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camp._over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camp._over.draw.connect(camp.marks._draw_over)
	camp.add_child(camp._over)

	# Left Shop Panel
	var left := _panel(Control.PRESET_LEFT_WIDE)
	_side = left
	left.offset_left = 12
	left.offset_top = 12
	left.offset_bottom = -12
	left.offset_right = SHOP_WIDE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	left.add_child(col)
	col.add_child(Page.words(["YOUR CAMP", "YOU HOLD THE KEEP", "YOU STORM THE KEEP"][camp.team + 1 if Siege.on else 0], 18, "title", "title"))
	if Siege.on:
		var goal := Page.words("Hold out %d minutes. The engines are theirs." % int(Siege.LIMIT / 60.0) if camp.team == Siege.DEF else "Hold the courtyard %d s within %d minutes. Buy a ram, siege towers and mantlets below; your men push them." % [int(Siege.HOLD), int(Siege.LIMIT / 60.0)], 12, "soft")
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(goal)
	_purse = Page.words("", 16, "mark", "title")
	col.add_child(_purse)
	_purse_bar = ProgressBar.new()
	_purse_bar.max_value = 1.0
	_purse_bar.show_percentage = false
	_purse_bar.custom_minimum_size = Vector2(0, 4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Look.col("gold")
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Look.col("ink", 0.14)
	bg.set_corner_radius_all(3)
	_purse_bar.add_theme_stylebox_override("fill", fill)
	_purse_bar.add_theme_stylebox_override("background", bg)
	col.add_child(_purse_bar)
	_army_stat = Page.words("", 13, "soft", "title")
	col.add_child(_army_stat)
	var call := Page.pick(Camp.CLAIMS, func(i: int) -> void: Camp.foretold = i, "Say before the battle what will happen. The chronicle tells whether you were right.", 13)
	call.select(Camp.foretold)
	call.fit_to_longest_item = false      # or the panel grows with it
	call.custom_minimum_size.y = 24
	col.add_child(call)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Page.slim(scroll)
	col.add_child(scroll)
	_shop = VBoxContainer.new()
	_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop.add_theme_constant_override("separation", 1)
	var beside := MarginContainer.new()      # room for the ribbon
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	beside.add_theme_constant_override("margin_right", 8)
	beside.add_child(_shop)
	scroll.add_child(beside)

	# the same small list as in battle, beside the shop
	if not Look.touch():
		_build_keys()
	else:
		var hint := Page.words("Two fingers: move, zoom, turn", 11, "soft")
		hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
		hint.offset_left = SHOP_WIDE + 8
		hint.offset_bottom = -14
		hint.add_theme_color_override("font_color", Look.col("sheet"))
		hint.add_theme_color_override("font_outline_color", Color.BLACK)
		hint.add_theme_constant_override("outline_size", 4)
		camp.add_child(hint)

	# Top Right Action Bar
	var top := _panel(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_right = -12
	top.offset_top = 12
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 7)
	top.add_child(bar)
	camp._name = LineEdit.new()
	camp._name.text = camp.general
	camp._name.max_length = 40
	camp._name.custom_minimum_size = Vector2(138, 34)
	camp._name.add_theme_font_override("font", Look.font("title"))
	camp._name.add_theme_font_size_override("font_size", 18)
	camp._name.add_theme_color_override("font_color", Look.col("ink"))
	camp._name.add_theme_color_override("caret_color", Look.col("mark"))
	for state: String in ["normal", "focus"]:
		camp._name.add_theme_stylebox_override(state, Look.box(Look.col("plate", 0.6), Look.col("plate_edge", 0.5), 1, 2, 5))
	camp._name.tooltip_text = "Your general's name on the field"
	bar.add_child(camp._name)

	_preset_pick = Page.pick(["Ready-made army…"], Callable())
	_preset_pick.custom_minimum_size = Vector2(158, 34)
	_preset_pick.tooltip_text = "Start from a ready-made army scaled to your credits"
	for p: Array in Camp.PRESETS:
		_preset_pick.add_item(p[1])
		_preset_pick.set_item_metadata(_preset_pick.item_count - 1, "preset:" + p[0])
	if not camp.files.is_empty():
		_preset_pick.get_popup().add_separator("Saved armies")
		for f: String in camp.files:
			_preset_pick.add_item(f.get_file().get_basename().replace("_", " ").capitalize())
			_preset_pick.set_item_metadata(_preset_pick.item_count - 1, "file:" + f)
	_preset_pick.item_selected.connect(func(i: int) -> void:
		if i > 0 and not camp.offer.is_empty():
			var meta := str(_preset_pick.get_item_metadata(i))
			if meta.begins_with("preset:"):
				camp.ready_made._apply_preset(meta.trim_prefix("preset:"))
			elif meta.begins_with("file:"):
				var a: Dictionary = camp.game._load_army(meta.trim_prefix("file:"))
				if camp._fits(a):
					camp._snap()
					a.commander = camp._name.text
					camp._take(a)
					camp._say("Loaded preset. Drag anything to adjust it.")
				else:
					camp._say("That saved army does not fit your credits or limits.")
		_preset_pick.select(0))
	bar.add_child(_preset_pick)

	_undo_btn = Page.button("Undo", camp._do_undo, 66)
	_undo_btn.custom_minimum_size = Vector2(66, 34)
	_undo_btn.tooltip_text = "Undo last change (Ctrl+Z)"
	bar.add_child(_undo_btn)

	var clear_btn := Page.button("Clear", func() -> void:
		if not camp.offer.is_empty() and (not camp.units.is_empty() or not camp.works.is_empty()):
			camp._snap()
			camp._take({})
			camp._say("Cleared. Press Undo (Ctrl+Z) to bring it back."), 62)
	clear_btn.custom_minimum_size = Vector2(62, 34)
	clear_btn.tooltip_text = "Remove everything from the field (undoable)"
	bar.add_child(clear_btn)

	if WhatIf.on and WhatIf.last.has(camp.team):
		var first_btn := Page.button("Original", func() -> void:
			if not camp.offer.is_empty():
				camp._snap()
				camp._take(WhatIf.kept.armies[camp.team])
				camp._say("Back to the army as it was first deployed. Undo brings your last try back."), 82)
		first_btn.custom_minimum_size = Vector2(82, 34)
		first_btn.tooltip_text = "Start over from the original opening"
		bar.add_child(first_btn)

	var back_btn := Page.button("Back", func() -> void: camp.done.emit(false), 62)
	back_btn.custom_minimum_size = Vector2(62, 34)
	bar.add_child(back_btn)

	camp._ready_btn = Page.button("READY", camp._send, 108, "", "lead")
	camp._ready_btn.custom_minimum_size = Vector2(108, 34)
	camp._ready_btn.add_theme_font_size_override("font_size", 19)
	bar.add_child(camp._ready_btn)

	# Bottom Context Card (centered over the battlefield area beside the left shop)
	_card = _panel(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -12
	_card.offset_left = SHOP_WIDE / 2.0
	_card.offset_right = SHOP_WIDE / 2.0
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	_card.add_child(rows)
	camp._note = Page.words("", 16, "ink")
	camp._note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(camp._note)
	_title = Page.words("", 20, "title", "title")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	_sub_note = Page.words("", 15, "soft", "italic")
	_sub_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_sub_note)

	_idle_row = HBoxContainer.new()
	_idle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_idle_row.add_theme_constant_override("separation", 8)
	rows.add_child(_idle_row)
	var reset_btn := Page.button("Reset camera", camp._reset_view)
	_idle_row.add_child(reset_btn)

	# One company: who and how many above, how they stand below. The plan is one line; a click opens the board.
	var company_box := VBoxContainer.new()
	company_box.add_theme_constant_override("separation", 5)
	_company_row = company_box
	rows.add_child(company_box)
	var above := HFlowContainer.new()
	_above = above
	above.alignment = FlowContainer.ALIGNMENT_CENTER
	above.add_theme_constant_override("h_separation", 4)
	company_box.add_child(above)
	_who = Page.words("", 20, "title", "title")
	above.add_child(_who)
	above.add_child(_space(6))
	for by: int in [-5, -1, 1, 5]:
		var b := Page.button("%+d" % by, camp._count.bind(by), 38, "Remove or add men in this company")
		b.add_theme_font_override("font", Look.font("title"))      # its figures are plain; the text face writes 1 like an i
		above.add_child(b)
		_size_btns.append(b)
	above.add_child(_space(6))
	for turn_spec: Array in [["⟲", -15.0, "Turn left 15°"], ["⟳", 15.0, "Turn right 15°"]]:
		var tb := Page.button(turn_spec[0], camp._turn_units.bind(turn_spec[1]), 34, turn_spec[2])
		above.add_child(tb)
		_turn_btns.append(tb)
	above.add_child(_space(6))
	_copy_btn = Page.button("Copy", camp._copy_selected, 0, "Duplicate this company beside it (Ctrl+D)")
	above.add_child(_copy_btn)
	above.add_child(Page.button("Join…", camp._join_selected, 0, "Make this and another one company: press, then click the other"))
	above.add_child(Page.button("Remove", camp._remove, 0, "Delete this company and refund credits (Del)"))

	_stand_row = HFlowContainer.new()
	_stand_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_stand_row.add_theme_constant_override("h_separation", 4)
	company_box.add_child(_stand_row)
	for f: String in SHAPES:
		var name: String = Camp.FORM_LABELS.get(f, f.capitalize())
		var sb := Page.button("", camp._apply_shape.bind(f), 66, "Lay the men out in %s and start the battle in this shape" % name.to_lower())
		sb.toggle_mode = true
		sb.custom_minimum_size.y = 42
		Page.dress(sb)
		sb.draw.connect(func() -> void:
			OrderSign.draw(sb, f, Vector2(sb.size.x / 2.0, 14), Look.col("ink"), 0.8)
			sb.draw_string(Look.font("body"), Vector2(2, sb.size.y - 5), name, HORIZONTAL_ALIGNMENT_CENTER, sb.size.x - 4, 12, Look.col("ink")))
		_stand_row.add_child(sb)
		_shape_btns[f] = sb
	_form_pick = Page.pick(["As placed"], func(i: int) -> void:
		var p := camp._primary()
		if p >= 0:
			camp._snap()
			camp._set_form(camp.units[p].group, "" if i == 0 else str(_form_pick.get_item_metadata(i)))
			camp._show(), "Every shape they can take when the battle starts")
	_form_pick.set_item_metadata(0, "")
	_gap_pick = Page.pick(SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		var p := camp._primary()
		if p >= 0:
			camp._snap()
			camp.units[p].gap = SPACING[i][1] + (0.5 if camp.units[p].type in Camp.RIDERS else 0.0)
			camp._show(), "How tightly the men stand side by side")
	for o: OptionButton in [_form_pick, _gap_pick]:
		o.fit_to_longest_item = false
		o.clip_text = true
		o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_stand_row.add_child(o)
	_form_pick.custom_minimum_size.x = 100
	_gap_pick.custom_minimum_size.x = 84
	_plan_line = Page.button("", func() -> void:
		if camp.plan_board:
			camp.plan_board.toggle(), 0, "This company's plan. Click to open or close it (T)")
	_plan_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_plan_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_plan_line.add_theme_font_size_override("font_size", 14)
	_stand_row.add_child(_plan_line)

	# Multi-company controls
	_multi_row = HFlowContainer.new()
	_multi_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_multi_row.add_theme_constant_override("h_separation", 6)
	_multi_row.add_theme_constant_override("v_separation", 4)
	rows.add_child(_multi_row)
	var line_btn := Page.button("Line up", camp._line_up_selected, 78)
	line_btn.tooltip_text = "Arrange selected companies neatly in one horizontal line"
	_multi_row.add_child(line_btn)
	_multi_join_btn = Page.button("Join", camp._join_selected, 78)
	_multi_row.add_child(_multi_join_btn)
	_multi_row.add_child(Page.button("Copy all", camp._copy_selected, 78))
	_multi_gap_pick = Page.pick(["Gap…"] + SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		if i > 0 and not camp._sel_units.is_empty():
			camp._snap()
			for idx in camp._sel_units:
				camp.units[idx].gap = SPACING[i - 1][1] + (0.5 if camp.units[idx].type in Camp.RIDERS else 0.0)
			camp._show()
		_multi_gap_pick.select(0))
	_multi_row.add_child(_multi_gap_pick)
	_multi_plan_line = Page.button("", func() -> void:
		if camp.plan_board:
			camp.plan_board.toggle(), 0, "Their plans. Click to open or close the board (T)")
	_multi_plan_line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_multi_row.add_child(_multi_plan_line)
	_multi_row.add_child(Page.button("Remove all", camp._remove, 86))

	# Work controls
	_work_row = HBoxContainer.new()
	_work_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_work_row.add_theme_constant_override("separation", 6)
	rows.add_child(_work_row)
	var shorter := Page.button("Shorter", func() -> void: camp._longer(-2.0))
	var longer := Page.button("Longer", func() -> void: camp._longer(2.0))
	_work_len_btns = [shorter, longer]
	_work_row.add_child(shorter)
	_work_row.add_child(longer)
	_work_row.add_child(Page.button("Turn left" if Look.touch() else "Turn left (Q)", func() -> void: camp._turn(-15.0)))
	_work_row.add_child(Page.button("Turn right" if Look.touch() else "Turn right (E)", func() -> void: camp._turn(15.0)))
	_work_copy_btn = Page.button("Duplicate", camp._copy_work, 82)
	_work_copy_btn.tooltip_text = "Duplicate this field work beside it (Ctrl+D)"
	_work_row.add_child(_work_copy_btn)
	_work_row.add_child(Page.button("Remove", camp._remove, 72))

	_title.visible = false
	_sub_note.visible = false
	_company_row.visible = false
	_multi_row.visible = false
	_work_row.visible = false
	camp.get_viewport().size_changed.connect(_fit)
	_fit()

# the card stays on what the shop leaves of the window: its rows wrap when that is narrow
func _fit() -> void:
	var free := camp.get_viewport().get_visible_rect().size.x - SHOP_WIDE - 32.0
	var room := minf(790.0, free)
	_above.custom_minimum_size.x = room
	_stand_row.custom_minimum_size.x = room
	_company_row.custom_minimum_size.x = room
	_multi_row.custom_minimum_size.x = minf(640.0, free)
	var beside := _keys != null and free > room + 150.0      # the list of keys only where it covers nothing
	if _keys:
		_keys.visible = beside
	var mid := SHOP_WIDE / 2.0 + (72.0 if beside else 0.0)
	_side.offset_top = 12.0 if free > 690.0 else 74.0      # under the top row when that reaches so far
	_card.offset_left = mid
	_card.offset_right = mid
	_card.reset_size()
	_place_keys()

func _space(wide: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.x = wide
	return c

func _heading(what: String) -> GridContainer:
	var hdr := Page.words(what, 13, "mark", "title")
	hdr.custom_minimum_size = Vector2(0, 16)
	_shop.add_child(hdr)
	var two := GridContainer.new()
	two.columns = 2
	two.add_theme_constant_override("h_separation", 4)
	two.add_theme_constant_override("v_separation", 3)
	_shop.add_child(two)
	return two

func _works_shown() -> bool:
	return _works_open or not camp.works.is_empty()

func _fill_shop() -> void:
	for c in _shop.get_children():
		c.queue_free()
	_rows.clear()
	_tiles.clear()
	_works_grid = null
	_works_head = null
	var pool: Dictionary = camp.offer.men if camp._fixed() else camp.offer.prices
	var placed := {}
	for group: Array in SHOP_GROUPS:
		var kinds := (group[1] as Array).filter(func(k: String) -> bool: return pool.has(k))
		if kinds.is_empty():
			continue
		var two := _heading(str(group[0]))
		for kind: String in kinds:
			placed[kind] = true
			_add_shop_btn(kind, two)
	var rest := pool.keys().filter(func(k: String) -> bool: return not placed.has(k))
	if not rest.is_empty():
		var two := _heading("OTHERS")
		for kind: String in rest:
			_add_shop_btn(kind, two)
	if camp.offer.has("works_limits"):
		var shown := _works_shown()
		var hdr := Page.button(("FIELD WORKS" if shown else "FIELD WORKS  ▸"), func() -> void:
			_works_open = not _works_shown()
			_fill_shop()
			_refresh(), 0, "Field works. Click to open or fold the list.")
		hdr.custom_minimum_size.y = 22
		hdr.add_theme_font_size_override("font_size", 13)
		_shop.add_child(hdr)
		_works_head = hdr
		if shown:
			var two := GridContainer.new()
			two.columns = 2
			two.add_theme_constant_override("h_separation", 4)
			two.add_theme_constant_override("v_separation", 3)
			_shop.add_child(two)
			_works_grid = two
			for kind: String in camp.offer.works_price_per_metre:
				var each: bool = camp.offer.works_limits.fixed_lengths.has(kind)
				var b := Page.button("", camp._build_work.bind(kind), 0, str(camp.offer.works[kind]))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var cost := "%d%s" % [int(camp.offer.works_price_per_metre[kind]), "" if each else " a metre"]
				b.custom_minimum_size.y = maxi(36, Page.high())
				b.draw.connect(func() -> void:
					b.draw_string(Look.font("body", 600), Vector2(8, 16), kind.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 12, 16, Look.col("ink"))
					b.draw_string(Look.font("title", 500), Vector2(8, 31), cost, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 12, 14, Look.col("soft")))
				two.add_child(b)
	_form_pick.clear()
	_form_pick.add_item("As placed")
	_form_pick.set_item_metadata(0, "")
	for f: String in camp.offer.forms:
		var idx := _form_pick.item_count
		_form_pick.add_item(str(Camp.FORM_LABELS.get(f, f.capitalize())))
		_form_pick.set_item_metadata(idx, f)
		_form_pick.set_item_tooltip(idx, str(camp.offer.forms[f]))

# a hint does not wrap by itself
static func _lines(text: String, wide := 64) -> String:
	var out := PackedStringArray()
	for line in text.split("\n"):
		var now := ""
		for word in line.split(" "):
			if now.length() + word.length() >= wide:
				out.append(now)
				now = word
			else:
				now += ("" if now == "" else " ") + word
		out.append(now)
	return "\n".join(out)

func _add_shop_btn(kind: String, into: Container) -> void:
	var b := Page.button("", func() -> void:
		camp._buying = ""           # a plain click: nothing left to drop
		camp._hire(kind, camp._block(kind)))
	b.button_down.connect(func() -> void:
		camp._buying = kind
		b.tooltip_text = "")   # or it covers the spot he is aiming at
	b.button_up.connect(func() -> void:
		# let go on the field: buy it and put it right there
		var spot := camp._drop_spot()
		if camp._buying == kind and spot != Vector2.INF and not b.disabled:
			camp._hire(kind, camp._block(kind), true, spot)
		camp._buying = ""
		_refresh())
	b.custom_minimum_size = Vector2(0, maxi(36, Page.high()))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.draw.connect(_draw_tile.bind(b, kind))
	into.add_child(b)
	_rows[kind] = b

# what they carry, who they are, what a block of them costs, and on the seal how many he has
func _draw_tile(b: Button, kind: String) -> void:
	var t: Dictionary = _tiles.get(kind, {})
	if t.is_empty():
		return
	var ink := Look.col("ink", 0.42 if b.disabled else 1.0)
	CompanyCard.badge(b, kind, Vector2(16, b.size.y / 2.0), ink)
	var f := Look.font("body", 600)
	var room := b.size.x - 34.0
	var big := 16
	while big > 13 and f.get_string_size(t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room:
		big -= 1
	b.draw_string(f, Vector2(31, 16), t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
	b.draw_string(Look.font("title", 500), Vector2(31, 31), t.price, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(ink, ink.a * 0.8))
	if t.have > 0:
		var c := Vector2(b.size.x - 12, b.size.y - 11)
		b.draw_circle(c, 9.0, Look.col("mark"), true, -1.0, true)
		b.draw_string(Look.font("title"), c + Vector2(-10, 5), str(t.have), HORIZONTAL_ALIGNMENT_CENTER, 20, 14, Look.col("lead_ink"))

func _refresh() -> void:
	if camp.plan_board:
		camp.plan_board.show_plan()
	if camp.offer.has("works_limits") and _works_shown() and _works_grid == null:
		_fill_shop()
	var budget := camp._budget()
	var left := camp._left()
	if camp._fixed():
		_purse.text = "%d men placed" % camp._have()
		_purse_bar.value = 1.0
		_army_stat.text = "%d / %d companies" % [camp.units.size(), Camp.ENTRIES]
	else:
		_purse.text = "%d credits left" % left
		_purse_bar.value = clampf(float(budget - left) / maxf(1.0, float(budget)), 0.0, 1.0)
		_army_stat.text = "%d / %d men · %d / %d companies" % [camp._have(), int(camp.offer.get("men_max", 80)), camp.units.size(), Camp.ENTRIES]
	if _works_head:
		var shown := _works_shown()
		var base := "FIELD WORKS" if shown else "FIELD WORKS  ▸"
		_works_head.text = ("%s · %d build credits left" % [base, camp._build_left()]) if camp.offer.has("build_credits") else base
	_undo_btn.disabled = camp._undo.is_empty()
	_undo_btn.tooltip_text = "Undo last change (Ctrl+Z)" if camp._undo.is_empty() else "Undo (%d steps · Ctrl+Z)" % camp._undo.size()
	for kind: String in _rows:
		var room := camp._room(kind)
		var have := camp._have(kind)
		var batch := mini(camp._batch_size(kind), maxi(1, room))
		var label := camp.plural(kind).capitalize()
		var b: Button = _rows[kind]
		var price := ("%d left" % room if room > 0 else "all placed") if camp._fixed() else ("%d for %d" % [batch, batch * camp._price(kind)] if batch > 1 else str(camp._price(kind)))
		var name := label.capitalize()
		var room_x := b.size.x - 34.0
		if room_x > 8.0 and Look.font("body", 600).get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > room_x:
			name = str(SHORT.get(kind, name))
		_tiles[kind] = {"name": name, "price": price, "have": have}
		b.queue_redraw()
		b.disabled = room < 1 or camp.units.size() >= Camp.ENTRIES
		var tip := _lines(str(camp.offer.types.get(kind, "")).replace(". Alone, same money, open field: b", "\n\nAlone, same money, open field:\nB").replace(". Alone, same money, open field: l", "\n\nAlone, same money, open field:\nL").replace("; loses to", "\nLoses to"))
		if not camp._fixed() and camp.offer.get("most_of_a_kind", {}).has(kind):
			tip += "\nLimit: %d / %d allowed." % [have, int(camp.offer.most_of_a_kind[kind])]
		elif not camp._fixed():
			tip += "\n%d credits each." % camp._price(kind)
		tip += "\nClick to buy %d, or drag onto the field to place them." % camp._batch_size(kind)
		if camp._batch_size(kind) > 1:
			tip += " Hold Shift for a block of 40."
		b.tooltip_text = tip

	var p := camp._primary()
	var multi := camp._sel_units.size() > 1
	var has_work := camp._sel_work >= 0
	if camp.game and camp.game.cam:
		camp.game.cam.lock_turn_keys = has_work
	_title.visible = multi or has_work
	_sub_note.visible = false
	_company_row.visible = p >= 0
	_stand_row.visible = p >= 0
	_multi_row.visible = multi
	_work_row.visible = has_work
	_idle_row.visible = p < 0 and not multi and not has_work
	camp._note.visible = p < 0 and not multi and not has_work

	if p >= 0:
		var u: Dictionary = camp.units[p]
		var is_one: bool = u.type in Camp.ONES
		var ang := roundi(float(u.get("turn", 0.0)))
		var ang_s := ("  ·  %+d°" % ang) if ang != 0 else ""
		_who.text = "%d %s%s%s" % [int(u.count), camp.plural(u.type) if int(u.count) > 1 else u.type.replace("_", " "), "" if camp._fixed() else "  ·  %d credits" % (int(u.count) * camp._price(u.type)), ang_s]
		if OFFICER_HELP.has(u.type):
			var msg := str(OFFICER_HELP[u.type])
			if u.type in Camp.OFFICERS:
				var near := camp._nearest_combat_for_officer(p)
				msg = ("Joins '%s' at start. " % camp.units[near].group if near >= 0 else "Move within 14 m of a company! ") + msg
			_sub_note.text = msg
			_sub_note.visible = true
		for o: Control in _shape_btns.values() + [_gap_pick, _form_pick]:
			o.visible = not is_one
		_plan_line.text = (camp.plan_board.line_for(u.group) + "  ▾") if camp.plan_board else ""
		_gap_pick.select(0 if float(u.gap) < 1.2 else (1 if float(u.gap) < 2.0 else 2))
		var fm := camp._form_of(u.group)
		for f: String in _shape_btns:
			_shape_btns[f].set_pressed_no_signal(f == fm)
		_form_pick.select(0)
		for i in _form_pick.item_count:
			if fm and str(_form_pick.get_item_metadata(i)) == fm:
				_form_pick.select(i)
	elif multi:
		var men_sum := 0
		var cred_sum := 0
		for idx in camp._sel_units:
			men_sum += int(camp.units[idx].count)
			cred_sum += int(camp.units[idx].count) * camp._price(camp.units[idx].type)
		var one := camp._one_group(camp._sel_units)
		_multi_join_btn.text = "Split up" if one else "Join"
		_multi_join_btn.tooltip_text = "Make them separate companies again" if one else "Make them one company that takes orders together"
		var names := {}
		for idx in camp._sel_units:
			names[camp.units[idx].group] = true
		_title.text = "%s  ·  %d men%s" % ["One company" if one else "%d companies" % names.size(), men_sum, "" if camp._fixed() else "  ·  %d credits" % cred_sum]
		_sub_note.text = "Drag one to move them all, or %s to draw a line & angle." % ("hold then drag" if Look.touch() else "drag open ground")
		_sub_note.visible = true
		_multi_plan_line.text = (camp.plan_board.line_now() + "  ▾") if camp.plan_board else ""
	elif has_work:
		var w: Dictionary = camp.works[camp._sel_work]
		var fixed_len: bool = camp.offer.works_limits.fixed_lengths.has(w.type)
		var wang := roundi(float(w.get("turn", 0.0)))
		var wang_s := ("  ·  %+d°" % wang) if wang != 0 else ""
		_title.text = "%s  ·  %d m%s  ·  %d credits" % [w.type.capitalize(), int(w.length), wang_s, camp._cost(w)]
		for b: Button in _work_len_btns:
			b.visible = not fixed_len
	_card.reset_size()
	_place_keys()

func _place_keys() -> void:
	if _keys == null or _card == null:
		return
	var card_h := _card.size.y
	if card_h < 1.0:
		card_h = 74.0
	_keys.offset_left = SHOP_WIDE + 8
	_keys.offset_bottom = -12.0 - card_h - 8.0
	_keys.reset_size()

func _build_keys() -> void:
	if _keys:
		_keys.queue_free()
	var hand := OrderHand.on()
	var keys := [["Click", "pick, or drag a box"], ["Drag men", "move them"], ["R-click", "stand here"], ["R-drag", "draw their line"], ["Shift", "add to the pick"], ["T", "plan"]] if hand \
		else [["Drag men", "move them"], ["Drag", "draw their line"], ["R-click", "plan, also T"], ["Shift", "click adds, drag moves view"]]
	keys += [["Ctrl A", "pick all"], ["Ctrl D", "copy"], ["Ctrl Z", "undo"], ["Del", "remove"], ["Esc", "let go"], []]
	if hand:
		keys.append(["Middle", "drag the view, Alt turns"])
	keys += [["W A S D", "move the view, or arrows"], ["Q  E", "turn view or a wall"], ["Wheel", "zoom"], ["F2", "other mouse"]]
	var list := KeyList.new(keys, ("Right-drag from the left end of the line to the right: they look away from you" if hand
		else "Drag open ground with men picked: the line they stand on\nWith nobody picked: sweep up several") + "\n\nClick to fold this away.")
	list.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	list.offset_left = SHOP_WIDE + 8
	list.offset_bottom = -14
	camp.add_child(list)
	_keys = list
	_place_keys()
