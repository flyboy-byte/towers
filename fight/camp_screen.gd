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
const SPACING := [["Tight", 1.05], ["Normal", 1.4], ["Loose", 2.2]]
const SHAPES := ["line", "wall", "hedge", "ring", "wedge", "loose"]

var camp: Camp
var _works_head: Label
var _shop: VBoxContainer
var _rows := {}
var _purse: Label
var _purse_bar: ProgressBar
var _army_stat: Label
var _card: PanelContainer
var _title: Label
var _sub_note: Label
var _company_row: Control
var _multi_row: Control
var _work_row: Control
var _idle_row: Control
var _size_btns: Array[Button] = []
var _turn_btns: Array[Button] = []
var _shape_row: Control
var _shape_btns := {}
var _copy_btn: Button
var _work_copy_btn: Button
var _gap_lbl: Label
var _gap_pick: OptionButton
var _form_lbl: Label
var _form_pick: OptionButton
var _open_pick: OptionButton
var _multi_gap_pick: OptionButton
var _multi_open_pick: OptionButton
var _work_len_btns: Array[Button] = []
var _undo_btn: Button
var _preset_pick: OptionButton
# Make one company of several: one press, and Undo takes it back.
var _multi_join_btn: Button

func _init(of: Camp) -> void:
	camp = of

func _panel(at: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", s)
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
	left.offset_left = 12
	left.offset_top = 12
	left.offset_bottom = -46
	left.offset_right = 286
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	left.add_child(col)
	col.add_child(Camp.text(["YOUR CAMP", "YOU HOLD THE KEEP", "YOU STORM THE KEEP"][camp.team + 1 if Siege.on else 0], 18, Lobby.GOLD_BRIGHT))
	if Siege.on:
		var goal := Camp.text("Hold out %d minutes. The engines are theirs." % int(Siege.LIMIT / 60.0) if camp.team == Siege.DEF else "Hold the courtyard %d s within %d minutes. Buy a ram, siege towers and mantlets below; your men push them." % [int(Siege.HOLD), int(Siege.LIMIT / 60.0)], 12, Lobby.INK_MUTED)
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(goal)
	_purse = Camp.text("", 16, Lobby.INK)
	col.add_child(_purse)
	_purse_bar = ProgressBar.new()
	_purse_bar.max_value = 1.0
	_purse_bar.show_percentage = false
	_purse_bar.custom_minimum_size = Vector2(0, 6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Lobby.GOLD
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(3)
	_purse_bar.add_theme_stylebox_override("fill", fill)
	_purse_bar.add_theme_stylebox_override("background", bg)
	col.add_child(_purse_bar)
	_army_stat = Camp.text("", 12, Lobby.INK_MUTED)
	col.add_child(_army_stat)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_shop = VBoxContainer.new()
	_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop.add_theme_constant_override("separation", 3)
	scroll.add_child(_shop)

	# the same small list as in battle, beside the shop
	if not Look.touch():
		var list := KeyList.new([["Drag", "men, or a line"], ["R-click", "plan"], ["Shift", "view"], ["Ctrl Z", "undo"]],
			"Click a company to pick it; Shift+click adds another\nDrag men: move them\nDrag open ground: draw the line the picked men stand on\nDrag with nobody picked: sweep up several\nRight-click: what they do when the battle starts\nWheel: zoom\nEsc: let go\n\nClick to fold this away.")
		list.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		list.grow_vertical = Control.GROW_DIRECTION_BEGIN
		list.offset_left = 294
		list.offset_bottom = -14
		camp.add_child(list)
	else:
		var hint := Camp.text("Two fingers: move, zoom, turn", 11, Lobby.INK_MUTED)
		hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
		hint.offset_left = 14
		hint.offset_bottom = -14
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
	camp._name.tooltip_text = "Your general's name on the field"
	bar.add_child(camp._name)

	_preset_pick = Camp.choice(["Formations…"], Callable())
	_preset_pick.custom_minimum_size = Vector2(168, 34)
	_preset_pick.tooltip_text = "Start from a ready-made army scaled to your credits"
	Camp.dress(_preset_pick)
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

	_undo_btn = Camp.button("Undo", camp._do_undo, 66)
	_undo_btn.custom_minimum_size = Vector2(66, 34)
	_undo_btn.tooltip_text = "Undo last change (Ctrl+Z)"
	bar.add_child(_undo_btn)

	var clear_btn := Camp.button("Clear", func() -> void:
		if not camp.offer.is_empty() and (not camp.units.is_empty() or not camp.works.is_empty()):
			camp._snap()
			camp._take({})
			camp._say("Cleared. Press Undo (Ctrl+Z) to bring it back."), 62)
	clear_btn.custom_minimum_size = Vector2(62, 34)
	clear_btn.tooltip_text = "Remove everything from the field (undoable)"
	bar.add_child(clear_btn)

	if WhatIf.on and WhatIf.last.has(camp.team):
		var first_btn := Camp.button("Original", func() -> void:
			if not camp.offer.is_empty():
				camp._snap()
				camp._take(WhatIf.kept.armies[camp.team])
				camp._say("Back to the army as it was first deployed. Undo brings your last try back."), 82)
		first_btn.custom_minimum_size = Vector2(82, 34)
		first_btn.tooltip_text = "Start over from the original opening"
		bar.add_child(first_btn)

	var back_btn := Camp.button("Back", func() -> void: camp.done.emit(false), 62)
	back_btn.custom_minimum_size = Vector2(62, 34)
	bar.add_child(back_btn)

	camp._ready_btn = Camp.button("READY", camp._send, 108)
	camp._ready_btn.custom_minimum_size = Vector2(108, 34)
	camp._ready_btn.add_theme_font_size_override("font_size", 15)
	camp._ready_btn.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT)
	var ready_style := StyleBoxFlat.new()
	ready_style.bg_color = Color(0.36, 0.14, 0.09, 0.96)
	ready_style.border_color = Lobby.GOLD
	ready_style.set_border_width_all(2)
	ready_style.set_corner_radius_all(4)
	ready_style.content_margin_left = 12
	ready_style.content_margin_right = 12
	camp._ready_btn.add_theme_stylebox_override("normal", ready_style)
	bar.add_child(camp._ready_btn)

	# Bottom Context Card (centered over the battlefield area beside the left shop)
	_card = _panel(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -12
	_card.offset_left = 140
	_card.offset_right = 140
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	_card.add_child(rows)
	camp._note = Camp.text("", 13, Lobby.INK_MUTED)
	camp._note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(camp._note)
	_title = Camp.text("", 16, Lobby.GOLD_BRIGHT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	_sub_note = Camp.text("", 12, Lobby.INK_MUTED)
	_sub_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_sub_note)

	_idle_row = HBoxContainer.new()
	_idle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_idle_row.add_theme_constant_override("separation", 8)
	rows.add_child(_idle_row)
	var reset_btn := Camp.button("Reset camera", camp._reset_view)
	reset_btn.custom_minimum_size = Vector2(0, 26)
	reset_btn.add_theme_font_size_override("font_size", 12)
	_idle_row.add_child(reset_btn)

	# Single company controls (three clean rows: adjust/turn, gap/rules, one-click shapes)
	var company_box := VBoxContainer.new()
	company_box.add_theme_constant_override("separation", 5)
	_company_row = company_box
	rows.add_child(company_box)
	var c_row1 := HBoxContainer.new()
	c_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row1.add_theme_constant_override("separation", 5)
	company_box.add_child(c_row1)
	for by: int in [-5, -1, 1, 5]:
		var b := Camp.button("%+d" % by, camp._count.bind(by), 44)
		b.tooltip_text = "Remove or add men in this company"
		c_row1.add_child(b)
		_size_btns.append(b)
	_copy_btn = Camp.button("Copy", camp._copy_selected, 58)
	_copy_btn.tooltip_text = "Duplicate this company beside it (Ctrl+D)"
	c_row1.add_child(_copy_btn)
	for turn_spec: Array in [["⟲ 15°", -15.0, "Turn left 15°"], ["⟳ 15°", 15.0, "Turn right 15°"]]:
		var tb := Camp.button(turn_spec[0], camp._turn_units.bind(turn_spec[1]), 54)
		tb.tooltip_text = turn_spec[2]
		c_row1.add_child(tb)
		_turn_btns.append(tb)
	var rm_btn := Camp.button("Remove", camp._remove, 72)
	rm_btn.tooltip_text = "Delete this company and refund credits (Del)"
	var join_btn := Camp.button("Join…", camp._join_selected, 58)
	join_btn.tooltip_text = "Make this and another one company: press, then click the other"
	c_row1.add_child(join_btn)
	c_row1.add_child(rm_btn)

	var c_row2 := HBoxContainer.new()
	c_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row2.add_theme_constant_override("separation", 6)
	company_box.add_child(c_row2)
	_gap_lbl = Camp.text("Gap:", 12, Lobby.INK_MUTED)
	_gap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_row2.add_child(_gap_lbl)
	_gap_pick = Camp.choice(SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		var p := camp._primary()
		if p >= 0:
			camp._snap()
			camp.units[p].gap = SPACING[i][1] + (0.5 if camp.units[p].type in Camp.RIDERS else 0.0)
			camp._show())
	_gap_pick.tooltip_text = "How tightly the men stand side by side"
	Camp.dress(_gap_pick)
	c_row2.add_child(_gap_pick)
	_form_lbl = Camp.text("More:", 12, Lobby.INK_MUTED)
	_form_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_row2.add_child(_form_lbl)
	_form_pick = Camp.choice(["As placed"], func(i: int) -> void:
		var p := camp._primary()
		if p >= 0:
			camp._snap()
			camp._set_form(camp.units[p].group, "" if i == 0 else str(_form_pick.get_item_metadata(i)))
			camp._show())
	_form_pick.set_item_metadata(0, "")
	_form_pick.tooltip_text = "Shape they take when the battle starts"
	Camp.dress(_form_pick)
	c_row2.add_child(_form_pick)
	_open_pick = Camp.choice(Camp.OPENINGS.map(func(o: Array) -> String: return o[0]) + ["Custom plan"], func(i: int) -> void:
		var p := camp._primary()
		if p >= 0 and i < Camp.OPENINGS.size():
			camp._snap()
			camp._set_opening(camp.units[p].group, i)
			_refresh())
	_open_pick.tooltip_text = "What this company does by itself at the start"
	Camp.dress(_open_pick)
	c_row2.add_child(_open_pick)

	# One-click shapes row (matches battle Reins panel)
	_shape_row = HBoxContainer.new()
	_shape_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_shape_row.add_theme_constant_override("separation", 5)
	rows.add_child(_shape_row)
	var shape_lbl := Camp.text("Shape:", 12, Lobby.INK_MUTED)
	shape_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shape_row.add_child(shape_lbl)
	for f: String in SHAPES:
		var sb := Camp.button(str(Camp.FORM_LABELS.get(f, f.capitalize())), camp._apply_shape.bind(f))
		sb.toggle_mode = true
		sb.custom_minimum_size = Vector2(0, 26)
		sb.add_theme_font_size_override("font_size", 12)
		sb.tooltip_text = "Lay men out in %s and start battle in this shape" % str(Camp.FORM_LABELS.get(f, f))
		_shape_row.add_child(sb)
		_shape_btns[f] = sb

	# Multi-company controls
	_multi_row = HFlowContainer.new()
	_multi_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_multi_row.add_theme_constant_override("h_separation", 6)
	_multi_row.add_theme_constant_override("v_separation", 4)
	rows.add_child(_multi_row)
	var line_btn := Camp.button("Line up", camp._line_up_selected, 78)
	line_btn.tooltip_text = "Arrange selected companies neatly in one horizontal line"
	_multi_row.add_child(line_btn)
	_multi_join_btn = Camp.button("Join", camp._join_selected, 78)
	_multi_row.add_child(_multi_join_btn)
	_multi_row.add_child(Camp.button("Copy all", camp._copy_selected, 78))
	_multi_gap_pick = Camp.choice(["Gap…"] + SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		if i > 0 and not camp._sel_units.is_empty():
			camp._snap()
			for idx in camp._sel_units:
				camp.units[idx].gap = SPACING[i - 1][1] + (0.5 if camp.units[idx].type in Camp.RIDERS else 0.0)
			camp._show()
		_multi_gap_pick.select(0))
	Camp.dress(_multi_gap_pick)
	_multi_row.add_child(_multi_gap_pick)
	_multi_open_pick = Camp.choice(["Starts by…"] + Camp.OPENINGS.map(func(o: Array) -> String: return o[0]), func(i: int) -> void:
		if i > 0 and not camp._sel_units.is_empty():
			camp._snap()
			for idx in camp._sel_units:
				camp._set_opening(camp.units[idx].group, i - 1)
			_refresh()
		_multi_open_pick.select(0))
	Camp.dress(_multi_open_pick)
	_multi_row.add_child(_multi_open_pick)
	_multi_row.add_child(Camp.button("Remove all", camp._remove, 86))

	# Work controls
	_work_row = HBoxContainer.new()
	_work_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_work_row.add_theme_constant_override("separation", 6)
	rows.add_child(_work_row)
	var shorter := Camp.button("Shorter", func() -> void: camp._longer(-2.0))
	var longer := Camp.button("Longer", func() -> void: camp._longer(2.0))
	_work_len_btns = [shorter, longer]
	_work_row.add_child(shorter)
	_work_row.add_child(longer)
	_work_row.add_child(Camp.button("Turn left" if Look.touch() else "Turn left (Q)", func() -> void: camp._turn(-15.0)))
	_work_row.add_child(Camp.button("Turn right" if Look.touch() else "Turn right (E)", func() -> void: camp._turn(15.0)))
	_work_copy_btn = Camp.button("Duplicate", camp._copy_work, 82)
	_work_copy_btn.tooltip_text = "Duplicate this field work beside it (Ctrl+D)"
	_work_row.add_child(_work_copy_btn)
	_work_row.add_child(Camp.button("Remove", camp._remove, 72))

	_title.visible = false
	_sub_note.visible = false
	_company_row.visible = false
	_shape_row.visible = false
	_multi_row.visible = false
	_work_row.visible = false

func _fill_shop() -> void:
	for c in _shop.get_children():
		c.queue_free()
	_rows.clear()
	var pool: Dictionary = camp.offer.men if camp._fixed() else camp.offer.prices
	var placed := {}
	for group: Array in SHOP_GROUPS:
		var kinds := (group[1] as Array).filter(func(k: String) -> bool: return pool.has(k))
		if kinds.is_empty():
			continue
		var hdr := Camp.text(str(group[0]), 11, Lobby.GOLD)
		hdr.custom_minimum_size = Vector2(0, 20)
		hdr.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_shop.add_child(hdr)
		for kind: String in kinds:
			placed[kind] = true
			_add_shop_btn(kind)
	for kind: String in pool:
		if not placed.has(kind):
			_add_shop_btn(kind)
	if camp.offer.has("works_limits"):
		var hdr := Camp.text("FIELD WORKS", 11, Lobby.GOLD)
		_works_head = hdr
		hdr.custom_minimum_size = Vector2(0, 22)
		hdr.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_shop.add_child(hdr)
		for kind: String in camp.offer.works_price_per_metre:
			var each: bool = camp.offer.works_limits.fixed_lengths.has(kind)
			var b := Camp.button("%s   %d%s" % [kind.capitalize(), int(camp.offer.works_price_per_metre[kind]), " ea" if each else "/m"], camp._build_work.bind(kind))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 28)
			b.add_theme_font_size_override("font_size", 13)
			b.tooltip_text = str(camp.offer.works[kind])
			_shop.add_child(b)
	_form_pick.clear()
	_form_pick.add_item("As placed")
	_form_pick.set_item_metadata(0, "")
	for f: String in camp.offer.forms:
		var idx := _form_pick.item_count
		_form_pick.add_item(str(Camp.FORM_LABELS.get(f, f.capitalize())))
		_form_pick.set_item_metadata(idx, f)
		_form_pick.set_item_tooltip(idx, str(camp.offer.forms[f]))

func _add_shop_btn(kind: String) -> void:
	var b := Camp.button("", func() -> void:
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
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 13)
	b.tooltip_text = str(camp.offer.types.get(kind, ""))
	_shop.add_child(b)
	_rows[kind] = b

func _refresh() -> void:
	if camp.plan_board:
		camp.plan_board.show_plan()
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
	if _works_head and camp.offer.has("build_credits"):
		_works_head.text = "ENGINES AND WORKS  ·  %d build credits left" % camp._build_left()
	_undo_btn.disabled = camp._undo.is_empty()
	_undo_btn.tooltip_text = "Undo last change (Ctrl+Z)" if camp._undo.is_empty() else "Undo (%d steps · Ctrl+Z)" % camp._undo.size()
	for kind: String in _rows:
		var room := camp._room(kind)
		var have := camp._have(kind)
		var batch := mini(camp._batch_size(kind), maxi(1, room))
		var label := camp.plural(kind).capitalize()
		var b: Button = _rows[kind]
		if camp._fixed():
			b.text = "%d× %s   (%d left)" % [batch, label, room] if room > 0 else "%s   (all placed)" % label
		else:
			var price_batch := batch * camp._price(kind)
			b.text = "%d× %s  ·  %d%s" % [batch, label, price_batch, "  (%d)" % have if have else ""]
		b.disabled = room < 1 or camp.units.size() >= Camp.ENTRIES
		var tip := str(camp.offer.types.get(kind, ""))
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
	_title.visible = p >= 0 or multi or has_work
	_sub_note.visible = false
	_company_row.visible = p >= 0
	_shape_row.visible = p >= 0 and not (camp.units[p].type in Camp.ONES)
	_multi_row.visible = multi
	_work_row.visible = has_work
	_idle_row.visible = p < 0 and not multi and not has_work
	camp._note.visible = p < 0 and not multi and not has_work

	if p >= 0:
		var u: Dictionary = camp.units[p]
		var is_one: bool = u.type in Camp.ONES
		var ang := roundi(float(u.get("turn", 0.0)))
		var ang_s := ("  ·  %+d°" % ang) if ang != 0 else ""
		_title.text = "%d %s%s%s" % [int(u.count), camp.plural(u.type) if int(u.count) > 1 else u.type.replace("_", " "), "" if camp._fixed() else "  ·  %d credits" % (int(u.count) * camp._price(u.type)), ang_s]
		if OFFICER_HELP.has(u.type):
			var msg := str(OFFICER_HELP[u.type])
			if u.type in Camp.OFFICERS:
				var near := camp._nearest_combat_for_officer(p)
				msg = ("Joins '%s' at start. " % camp.units[near].group if near >= 0 else "Move within 14 m of a company! ") + msg
			_sub_note.text = msg
			_sub_note.visible = true
		var hide_gap: bool = is_one
		_gap_lbl.visible = not hide_gap
		_gap_pick.visible = not hide_gap
		_form_lbl.visible = not is_one
		_form_pick.visible = not is_one
		var opening := camp._opening_of(u.group)
		_open_pick.select(opening if opening >= 0 else Camp.OPENINGS.size())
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
	elif has_work:
		var w: Dictionary = camp.works[camp._sel_work]
		var fixed_len: bool = camp.offer.works_limits.fixed_lengths.has(w.type)
		var wang := roundi(float(w.get("turn", 0.0)))
		var wang_s := ("  ·  %+d°" % wang) if wang != 0 else ""
		_title.text = "%s  ·  %d m%s  ·  %d credits" % [w.type.capitalize(), int(w.length), wang_s, camp._cost(w)]
		for b: Button in _work_len_btns:
			b.visible = not fixed_len
	_card.reset_size()
