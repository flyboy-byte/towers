class_name OrderPanel extends RefCounted
# The command panel: the words on top, the company cards, the six buttons, what is behind All orders, the corner and the key list.
# It builds and shows them. What an order means is in reins.gd.

const HERALD := [
	["Accept their offer", "accept", "Accept the enemy's open offer (ends the battle)."],
	["Refuse it", "refuse", "Turn down the enemy's open offer."],
	["Let my men walk away", "ask_quarter", "Offer them the field if your men may leave alive."],
	["Lay down your arms!", "demand_surrender", "Demand the enemy surrender now."],
	["Truce?", "offer_truce", "Offer to end the battle with no winner."],
	["We yield", "yield", "Surrender immediately (no reply needed)."],
]
const WINGS := [
	["Any wing", "", "Attack the target wherever they are."],
	["Left", "left", "Attack only the enemy left wing (as you see it)."],
	["Centre", "centre", "Attack only the enemy centre."],
	["Right", "right", "Attack only the enemy right wing (as you see it)."],
]
const SPEEDS := [
	["Pause", 0.0, "Freeze the battle and runner cooldowns (Space)."],
	["Slow", 0.3, "As slow as the slider beside it says (- or Alt+1)."],
	["Normal", 1.0, "Normal speed (= or Alt+2)."],
	["Fast", 2.5, "2.5× speed (] or Alt+3)."],
]
# Every key and button that does something while he commands. A new one goes here too: he should never have to find one by accident.
const KEYS := [["Draw", "attack, or go there"], ["R-click", "all orders, also T"], ["Shift", "click adds, drag moves view"], ["Ctrl", "the ground, not a foe"],
	[], ["1-9", "pick a company, Shift adds"], ["0  `", "everyone"], ["F", "who is in trouble"], ["V", "back to my view"], ["Esc", "let go"],
	[], ["Space", "pause"], ["-  =  ]", "slow, normal, fast"], ["Alt 1-3", "the same"], ["W A S D", "move the view, or arrows"], ["Q  E", "turn it"], ["Middle", "turn it, Shift moves it"], ["Wheel", "zoom where you point"],
	[], ["Tab", "plans"], ["M", "more on plans"], ["G", "picture quality"], ["F9", "keep this moment"], ["F2", "other mouse"]]
const KEYS_MORE := "Draw to an enemy: attack them\nDraw to open ground: go there\nBend it: they take that way\nDraw across their front: stand on that line\nThe words by the pointer say what you get\nCtrl: the ground, never an enemy\nShift+click: add a company\nDrag over men with nobody picked: pick them\n\nClick to fold this away."

const KEYS_HAND := [["Click", "pick, or drag a box"], ["Click x2", "all of that kind"], ["R-click", "go there, or attack"], ["R-click x2", "go quickly, any way"], ["R-drag", "draw their line"], ["Shift", "add, or do it next"], ["Ctrl", "the ground, not a foe"], ["T", "all orders"],
	[], ["1-9", "pick a company, Shift adds"], ["0  `", "everyone"], ["F", "who is in trouble"], ["V", "back to my view"], ["Esc", "let go"],
	[], ["Space", "pause"], ["-  =  ]", "slow, normal, fast"], ["Alt 1-3", "the same"], ["W A S D", "move the view, or arrows"], ["Q  E", "turn it"], ["Middle", "turn it, Shift moves it"], ["Wheel", "zoom where you point"],
	[], ["Tab", "plans"], ["M", "more on plans"], ["G", "picture quality"], ["F9", "keep this moment"], ["F2", "other mouse"]]
const KEYS_HAND_MORE := "Right-drag from the left end of the line to the right; the arrow shows their front\nRight-click: they go as they stand\nRight-click twice: quickly, the captains arrange it\nShift+right-click: after the last order\nCtrl+right-click: the ground, never an enemy\nDouble-click a man: all of his kind\n\nClick to fold this away."

var _keys: KeyList
var reins: Reins
var _card: PanelContainer
var _who_is: Label
var _feels: Label
var _bars: Array[ProgressBar] = []
var _type_btns := {}              # kind -> button
var _type_row: HBoxContainer
var _all: CompanyCard
var _sel_lbl: Label
var _note: Label
var _orders_lbl: Label
var _waiting_row: HBoxContainer
var _waiting_lbl: Label
var _cancel_wait_btn: Button
var _skirmish_btn: Button
var _rally_btn: Button
var _recall_btn: Button            # those he sent off come back under his hand
var _wing_wrap: HBoxContainer
var _guard_btn: Button
var _swap_btn: Button
var _speed_btns: Array[Button] = []
var _main_btns: Array[Button] = []
var _more_btn: Button
var _field_lbl: Label            # what he can see of them, and what is killing his men
var _join_do: Button
var _join_btn: Button
var _join_row: HBoxContainer
var _join_lbl: Label
var _heard_last := ""
var _heard_at := -100000
var _corner: PanelContainer        # speed, starting over, leaving
var _cards_scroll: ScrollContainer
var _rail: PanelContainer          # left column of company cards, desktop only
var _rail_col: VBoxContainer
var _col_a: VBoxContainer
var _col_b: VBoxContainer
var _more: PanelContainer          # All orders, beside the rail so the six never move
var _words: VBoxContainer          # who is picked, the hint, orders left: one fixed height
var _call: HBoxContainer           # Rally and Recall: the row stays, so the six never move
var _acts: GridContainer
var _top: HBoxContainer
var _bar: HBoxContainer
var _attack_btn: Button
var _round_btns: Array[Button] = []
var _shape_row: HBoxContainer
var _fit_btn: Button
var _fit := "wall"                # the one shape offered without opening Tactics
var _shape_btns := {}
var _back_btn: Button

func _init(of: Reins) -> void:
	reins = of

# the panel at the bottom, from the words down to what is behind All orders
func _build_panel() -> void:
	var p := PanelContainer.new()
	reins.panel = p
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(9)
	p.add_theme_stylebox_override("panel", s)
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -8
	reins.add_child(p)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	p.add_child(col)

	# What the picked men are doing, and beside it the one thing worth knowing now
	var top := HBoxContainer.new()
	_top = top
	top.add_theme_constant_override("separation", 14)
	_sel_lbl = Camp.text("", 16, Lobby.GOLD_BRIGHT)
	top.add_child(_sel_lbl)
	_note = Camp.text("", 13, Lobby.INK_MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.clip_text = false
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_note)
	_rally_btn = Camp.button("Rally", reins._order.bind({"do": "rally"}), 110)
	_rally_btn.tooltip_text = "Call back men who are running or losing heart, once for each man. Beside prisoners it frees them."
	_recall_btn = Camp.button("Call them back", reins._pick_all_of_them, 130)
	for b: Button in [_rally_btn, _recall_btn]:
		b.custom_minimum_size.y = 26
		b.add_theme_font_size_override("font_size", 13)
		b.visible = false
		top.add_child(b)
	_orders_lbl = Camp.text("", 12, Lobby.STATUS_WAIT)
	_orders_lbl.tooltip_text = "Orders you have left this battle. The other general has as many."
	top.add_child(_orders_lbl)
	_join_row = HBoxContainer.new()
	_join_row.add_theme_constant_override("separation", 8)
	_join_row.visible = false
	col.add_child(_join_row)
	_join_lbl = Camp.text("", 14, Lobby.GOLD_BRIGHT)
	_join_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_row.add_child(_join_lbl)
	_join_do = Camp.button("Make them one", reins._join_marked, 150)
	_join_row.add_child(_join_do)
	_join_row.add_child(Camp.button("Cancel", func() -> void: reins._armed = "", 70))
	# Queued / Riding / Later bar (with Cancel for queued order)
	_waiting_row = HBoxContainer.new()
	_waiting_row.add_theme_constant_override("separation", 8)
	_waiting_row.visible = false
	col.add_child(_waiting_row)
	_waiting_lbl = Camp.text("", 12, Lobby.GOLD_BRIGHT)
	_waiting_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_waiting_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_waiting_lbl.custom_minimum_size = Vector2(480, 0)
	_waiting_row.add_child(_waiting_lbl)
	_cancel_wait_btn = Camp.button("Cancel", func() -> void:
		if not reins._wait.is_empty():
			var dropped: Dictionary = reins._wait.pop_back()
			reins._said = "Cancelled: %s" % reins.wording._fmt_order(dropped))
	_cancel_wait_btn.custom_minimum_size = Vector2(0, 22)
	_cancel_wait_btn.add_theme_font_size_override("font_size", 11)
	_cancel_wait_btn.tooltip_text = "Cancel the last order still waiting for the runner"
	_waiting_row.add_child(_cancel_wait_btn)

	reins._offer_row = HBoxContainer.new()
	reins._offer_row.add_theme_constant_override("separation", 8)
	reins._offer_row.visible = false
	col.add_child(reins._offer_row)
	reins._offer_lbl = Camp.text("", 13, Lobby.GOLD_BRIGHT)
	reins._offer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reins._offer_row.add_child(reins._offer_lbl)
	for h: Array in HERALD:
		if h[1] != "accept" and h[1] != "refuse":
			continue      # the other herald acts are not an answer to their offer
		var answer := Camp.button("Accept" if h[1] == "accept" else "Refuse", reins._herald.bind(h))
		answer.custom_minimum_size = Vector2(90, 30)
		answer.tooltip_text = h[2]
		reins._offer_row.add_child(answer)

	reins._options = VBoxContainer.new()
	reins._options.add_theme_constant_override("separation", 5)
	reins._options.visible = false
	reins._feed_lbl = Camp.text("", 12, Lobby.INK)
	reins._feed_lbl.visible = false
	reins._options.add_child(reins._feed_lbl)
	_field_lbl = Camp.text("", 12, Lobby.INK_MUTED)
	_field_lbl.clip_text = true
	reins._options.add_child(_field_lbl)
	_type_row = _strip(reins._options, _mini_label("All of a kind"))

	_build_card()
	col.add_child(reins._options)
	col.add_child(top)
	var bar := HBoxContainer.new()
	_bar = bar
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	reins._chip_row = HBoxContainer.new()
	reins._chip_row.add_theme_constant_override("separation", 5)
	_all = CompanyCard.new(func() -> void: reins._pick_everyone())
	_all.name_is = "Everyone"
	_all.tooltip_text = "Pick your whole army. Companies you sent off keep their own job, and the card then says Main body; press again to take them too."
	if Look.touch():
		_cards_scroll = ScrollContainer.new()
		_cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_cards_scroll.custom_minimum_size = CompanyCard.SIZE
		bar.add_child(_cards_scroll)
		_cards_scroll.add_child(reins._chip_row)
		reins._chip_row.add_child(_all)
	else:
		reins._chip_row.visible = false
		reins.add_child(reins._chip_row)
		_all.fit_column()
		reins._chip_row.add_child(_all)
		_build_rail()
	reins._enlist()

	# Six buttons that never move. The wheel has the rest; Rally stands beside the words when there is somebody to call back.
	var acts := GridContainer.new()
	_acts = acts
	acts.columns = 3
	acts.add_theme_constant_override("h_separation", 5)
	acts.add_theme_constant_override("v_separation", 4)
	bar.add_child(acts)
	_attack_btn = _act_button(acts, "Attack", func() -> void: reins._arm("attack"), "Then click an enemy. Press it twice to go for whoever is nearest.")
	_act_button(acts, "Hold", reins._order.bind({"do": "hold"}), Reins.DO[0][2])
	_fit_btn = _act_button(acts, "Shield wall", func() -> void: reins._form_up(_fit), "The shape these men are best at.")
	_back_btn = _act_button(acts, "Fall back", reins._order.bind({"do": "fall_back"}), Reins.DO[2][2])
	_join_btn = _act_button(acts, "Join…", reins._join_start, "Make companies one: press this, tick their cards, then Make them one. Or just drag one card onto another.")
	_more_btn = _act_button(acts, "All orders", func() -> void: reins._options.visible = not reins._options.visible, "Every order there is. An AI general has these and no others.")
	_main_btns.erase(_more_btn)

	# everything else is one press away, under More
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override("separation", 6)
	reins._options.add_child(ways)
	_small(ways, "Advance", reins._order.bind({"do": "advance"}), Reins.DO[1][2])
	for way: Array in [["Go round left", -1.0], ["Go round right", 1.0]]:
		var b := _small(ways, way[0], reins._go_round.bind(way[1]), "One order: walk round that end of their line, then charge into its side.")
		_round_btns.append(b)

	# the shape they stand in: one press, where they are
	_shape_row = HBoxContainer.new()
	_shape_row.add_theme_constant_override("separation", 4)
	_shape_row.add_child(_mini_label("Shape"))
	for f: String in Reins.SHAPES:
		var b := Camp.button(Reins.FORM_INFO[f][0], reins._form_up.bind(f), 0)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(76, 50)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 11)
		for look: String in ["normal", "hover", "pressed", "disabled"]:
			var box := (b.get_theme_stylebox(look) as StyleBoxFlat).duplicate()
			box.content_margin_top = 31
			box.content_margin_left = 4
			box.content_margin_right = 4
			b.add_theme_stylebox_override(look, box)
		b.draw.connect(func() -> void: OrderSign.draw(b, f, Vector2(b.size.x / 2.0, 17), Lobby.GOLD_BRIGHT, 0.95))
		b.tooltip_text = Reins.FORM_INFO[f][1]
		_shape_row.add_child(b)
		_shape_btns[f] = b
	reins._options.add_child(_shape_row)

	var extra := ways
	_skirmish_btn = _small(ways, "Shoot & back off", reins._order.bind({"do": "skirmish"}), "Shooters stay 11 m or more away and shoot, giving ground if chased.")
	_small(ways, "Fake retreat", reins._order.bind({"do": "feign"}), Reins.MORE[0][2])
	_guard_btn = _small(ways, "Guard…", func() -> void: reins._arm("guard"), "Then click one of your companies: they stay beside it and take on whoever comes near.")
	_swap_btn = _small(ways, "Swap with…", func() -> void: reins._arm("relieve"), "Tired, or losing: click a fresh company behind them, and the two change places in good order.")
	_small(ways, "Withdraw & mend", reins._order.bind({"do": "withdraw"}), Reins.MORE[1][2])
	_build_corner()

	# Row 3: Context controls (Form, Target, Wing only when Target set, When, Talk)
	var strat := HBoxContainer.new()
	strat.add_theme_constant_override("separation", 8)
	reins._options.add_child(strat)

	strat.add_child(_mini_label("Attack whom"))
	reins._target_pick = _mini_choice()
	reins._target_pick.tooltip_text = "Enemy soldier kind to go for when you press Attack."
	reins._target_pick.item_selected.connect(func(_i: int) -> void: _sync_wing())
	strat.add_child(reins._target_pick)
	_refresh_targets()

	_wing_wrap = HBoxContainer.new()
	_wing_wrap.add_theme_constant_override("separation", 4)
	strat.add_child(_wing_wrap)
	_wing_wrap.add_child(_mini_label("Wing"))
	reins._wing_pick = _mini_choice()
	reins._wing_pick.tooltip_text = "Which part of the enemy line to attack."
	for w: Array in WINGS:
		var idx := reins._wing_pick.item_count
		reins._wing_pick.add_item(w[0])
		reins._wing_pick.set_item_metadata(idx, w[1])
		reins._wing_pick.set_item_tooltip(idx, w[2])
	_wing_wrap.add_child(reins._wing_pick)
	_sync_wing()

	strat.add_child(_mini_label("Do it"))
	reins._when_pick = _mini_choice()
	reins._when_pick.tooltip_text = "Wait until a moment comes. A runner still rides to them when it does."
	for w: Array in Reins.WHEN_OPTS:
		var idx := reins._when_pick.item_count
		reins._when_pick.add_item(w[0])
		reins._when_pick.set_item_tooltip(idx, w[2])
	strat.add_child(reins._when_pick)

	var talk_spacer := Control.new()
	talk_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strat.add_child(talk_spacer)

	strat.add_child(_build_herald())

	# Inline talk row
	reins._talk_row = HBoxContainer.new()
	reins._talk_row.add_theme_constant_override("separation", 6)
	reins._talk_row.visible = false
	col.add_child(reins._talk_row)
	reins._talk_box = LineEdit.new()
	reins._talk_box.placeholder_text = "Message to the enemy (up to 160 chars)…"
	reins._talk_box.max_length = 160
	reins._talk_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reins._talk_box.add_theme_font_size_override("font_size", 13)
	reins._talk_box.text_submitted.connect(func(_t: String) -> void: reins._send_talk())
	reins._talk_box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ESCAPE:
			reins._close_talk()
			reins.get_viewport().set_input_as_handled())
	reins._talk_row.add_child(reins._talk_box)
	var send_btn := Camp.button("Send", reins._send_talk)
	send_btn.custom_minimum_size = Vector2(0, 26)
	send_btn.add_theme_font_size_override("font_size", 13)
	reins._talk_row.add_child(send_btn)
	var cancel_btn := Camp.button("Cancel", reins._close_talk)
	cancel_btn.custom_minimum_size = Vector2(0, 26)
	cancel_btn.add_theme_font_size_override("font_size", 13)
	reins._talk_row.add_child(cancel_btn)

	if Look.touch():
		var keys := Camp.text("Tap: go there or attack · Hold: wheel of orders · Hold and drag: line · Two fingers: view, or to call off an order", 11, Lobby.INK_MUTED)
		keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reins._options.add_child(keys)
	else:
		_dock_desktop()
		_build_keys()

func _act_button(row: Container, words: String, then: Callable, tip: String) -> Button:
	var b := Camp.button(words, then, 118)
	b.custom_minimum_size = Vector2(118, 31)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_disabled_color", Color(Lobby.INK_MUTED, 0.4))
	b.tooltip_text = tip
	var sign: String = {"Attack": "attack", "Hold": "hold", "Shield wall": "wall", "Fall back": "fall_back", "Advance": "advance", "Rally": "rally", "Join…": "join", "All orders": "shapes"}.get(words, "")
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.draw.connect(func() -> void: OrderSign.draw(b, _fit if b == _fit_btn else sign, Vector2(17, b.size.y / 2.0), Color(Lobby.INK_MUTED, 0.35) if b.disabled else Lobby.GOLD_BRIGHT, 0.85))
	row.add_child(b)
	_main_btns.append(b)
	return b

func _build_rail() -> void:
	_rail = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(Lobby.UMBER, 0.55)
	s.border_color = Color(Lobby.GOLD_DIM, 0.45)
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(6)
	_rail.add_theme_stylebox_override("panel", s)
	_rail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_rail.offset_left = 8
	_rail.offset_top = 82
	_rail.offset_right = 8 + _rail_wide()
	reins.add_child(_rail)
	_rail_col = VBoxContainer.new()
	_rail_col.add_theme_constant_override("separation", 4)
	_rail.add_child(_rail_col)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 4)
	_rail_col.add_child(cols)
	_col_a = VBoxContainer.new()
	_col_a.add_theme_constant_override("separation", 3)
	_col_b = VBoxContainer.new()
	_col_b.add_theme_constant_override("separation", 3)
	_col_b.visible = false
	cols.add_child(_col_a)
	cols.add_child(_col_b)

# Desktop: cards, who is picked, the six. Join, Rally, offers and All orders sit beside, so the six never move.
func _dock_desktop() -> void:
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 2)
	_rail_col.add_child(_words)
	_sel_lbl.reparent(_words)
	_sel_lbl.add_theme_font_size_override("font_size", 14)
	_sel_lbl.clip_text = true
	_sel_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_sel_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_note.reparent(_words)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.clip_text = true
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_orders_lbl.reparent(_words)
	_orders_lbl.clip_text = true
	_pin_rail()
	_top.visible = false
	_acts.reparent(_rail_col)
	_acts.columns = 2
	_acts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b: Button in _acts.get_children():
		b.custom_minimum_size = Vector2(0, 31)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_call = HBoxContainer.new()
	_call.add_theme_constant_override("separation", 6)
	_call.custom_minimum_size.y = 26      # Rally and Recall come and go; the six stay
	_rail_col.add_child(_call)
	_rally_btn.reparent(_call)
	_recall_btn.reparent(_call)
	for b: Button in [_rally_btn, _recall_btn]:
		b.custom_minimum_size = Vector2(0, 26)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.visible = false
	reins.panel.visible = false
	_more = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	_more.add_theme_stylebox_override("panel", s)
	_more.visible = false
	reins.add_child(_more)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	_more.add_child(stack)
	_join_row.reparent(stack)
	_waiting_row.reparent(stack)
	_waiting_lbl.custom_minimum_size.x = 280
	reins._offer_row.reparent(stack)
	reins._talk_row.reparent(stack)
	reins._options.reparent(stack)
	reins._options.visible = false
	if _rail:
		_card.offset_left = _rail.offset_left + _rail_wide() + 10.0

# Cards set the rail: one column, or two past eight companies. Words never widen it.
func _rail_inner() -> float:
	var two := reins._group_order.size() > 8
	return CompanyCard.COLUMN.x * (2.0 if two else 1.0) + (4.0 if two else 0.0)

func _rail_wide() -> float:
	return _rail_inner() + 14.0      # content margin 6 either side, border 1

# What he can see of the field: the window, less the rail. Touch keeps the whole window.
func field() -> Rect2:
	var vp := reins.get_viewport().get_visible_rect()
	if Look.touch() or _rail == null:
		return vp
	var left := _rail.position.x + maxf(_rail.size.x, _rail_wide())
	return Rect2(left, vp.position.y, maxf(vp.end.x - left, 10.0), vp.size.y)

func _pin_rail() -> void:
	if _rail == null or _words == null:
		return
	var inner := _rail_inner()
	_rail.custom_minimum_size.x = _rail_wide()
	_rail.offset_right = _rail.offset_left + _rail_wide()
	_rail_col.custom_minimum_size.x = inner
	_words.custom_minimum_size = Vector2(inner, 86)      # one line of who, three of hint, one of orders left
	_sel_lbl.custom_minimum_size = Vector2(inner, 18)
	_note.custom_minimum_size = Vector2(inner, 48)
	_orders_lbl.custom_minimum_size = Vector2(inner, 16)
	_rail.clip_contents = true

func _place_cards() -> void:
	if _col_a == null:
		return
	var n := reins._group_order.size()
	var two := n > 8
	_col_b.visible = two
	_acts.columns = 3 if two else 2
	var split := n if not two else ceili((n + 1) / 2.0) - 1
	# Everyone on top, then every company in its permanent number, lost ones kept greyed in place.
	if _all.get_parent() != _col_a:
		_all.reparent(_col_a)
		_all.fit_column()
	_col_a.move_child(_all, 0)
	for i in n:
		var btn: CompanyCard = reins._groups[reins._group_order[i]]
		var dest := _col_a if i < split else _col_b
		if btn.get_parent() != dest:
			btn.reparent(dest)
			btn.fit_column()
		dest.move_child(btn, (i + 1) if dest == _col_a else (i - split))
	_pin_rail()

func _place_keys() -> void:
	if _keys == null or _rail_col == null:
		return
	if KeyList.open:
		if _keys.get_parent() != reins:
			_keys.reparent(reins)
		_keys.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_keys.grow_horizontal = Control.GROW_DIRECTION_END
		_keys.grow_vertical = Control.GROW_DIRECTION_END
		var vp := reins.get_viewport().get_visible_rect().size
		_keys.reset_size()
		var x := _rail.position.x + _rail.size.x + 6.0
		var y := _rail.position.y
		if y + _keys.size.y > vp.y - 8.0:
			y = maxf(8.0, vp.y - 8.0 - _keys.size.y)
		_keys.position = Vector2(x, y)
	elif _keys.get_parent() != _rail_col:
		_keys.reparent(_rail_col)

func _place_more() -> void:
	if _more == null:
		return
	_more.visible = reins._options.visible or _join_row.visible or _waiting_row.visible or reins._offer_row.visible or reins._talk_row.visible
	if not _more.visible:
		return
	_more.reset_size()
	var beside := _rail.position.x + _rail.size.x + 6.0
	if KeyList.open and _keys:
		beside = maxf(beside, _keys.position.x + _keys.size.x + 6.0)
	_more.position = Vector2(beside, _rail.position.y)

func _build_keys() -> void:
	if _keys:
		_keys.queue_free()
	var list := KeyList.new(KEYS_HAND, KEYS_HAND_MORE) if OrderHand.on() else KeyList.new(KEYS, KEYS_MORE)
	_keys = list
	if _rail_col:
		_rail_col.add_child(list)
	else:
		list.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		list.grow_vertical = Control.GROW_DIRECTION_BOTH
		list.offset_left = 8
		reins.add_child(list)
	reins._view_lbl = list.said["Shift"]

# the corner: how fast time runs, how to move the view, starting over and leaving
func _build_corner() -> void:
	reins._wheel = OrderWheel.new()
	reins.add_child(reins._wheel)
	reins._wheel.chosen.connect(reins._from_wheel)
	reins._wheel.timed.connect(func(i: int) -> void: reins._when_pick.select(i))
	_corner = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	_corner.add_theme_stylebox_override("panel", s)
	_corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -8
	_corner.offset_bottom = -8
	reins.add_child(_corner)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	_corner.add_child(rows)
	reins._corner_menu = VBoxContainer.new()
	reins._corner_menu.add_theme_constant_override("separation", 5)
	reins._corner_menu.visible = false
	rows.add_child(reins._corner_menu)
	if not reins.game.realm:
		if not WhatIf.kept.is_empty():
			var again := Camp.button("Start this battle over", func() -> void: reins.game.evening._after("tweak"))
			again.tooltip_text = "Same field, same enemy, your army back in your hands to place. The enemy keeps the plan it began with, so no AI is asked."
			reins._corner_menu.add_child(again)
		var fresh := Camp.button("New battle", func() -> void: reins.game.evening._after("again"))
		fresh.tooltip_text = "Leave this one and set up another. If an AI leads the enemy, it is asked for a new plan."
		reins._corner_menu.add_child(fresh)
		reins._corner_menu.add_child(Camp.button("Leave to the menu", func() -> void: reins.game.evening._after("menu")))
	if not Look.touch():
		var other := Camp.button("Other mouse controls", reins.swap_controls)
		other.tooltip_text = "F2. One stroke: draw to an enemy or a place. Strategy-game style: right-click goes, right-drag draws the line."
		reins._corner_menu.add_child(other)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	rows.add_child(line)
	for sp: Array in SPEEDS:
		var spd: float = sp[1]
		var b := Camp.button(sp[0], func() -> void:
			if spd == 0.0:
				reins.game.pause()      # again to go on, at the speed he had
			else:
				reins.game.speed = Reins.slow() if spd == 0.3 else spd)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 30)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = sp[2]
		line.add_child(b)
		_speed_btns.append(b)
		if spd == 0.3 and not (Lobby.leads[0] in [1, 2] and Lobby.leads[1] in [1, 2]):
			_slow_slider(line, b)
	if reins._corner_menu.get_child_count():
		var menu := Camp.button("Restart…", func() -> void: reins._corner_menu.visible = not reins._corner_menu.visible)
		menu.add_theme_font_size_override("font_size", 12)
		menu.tooltip_text = "Start over, or leave the battle."
		line.add_child(menu)

# how slowly time runs under Slow, and while he draws an order
func _slow_slider(line: HBoxContainer, b: Button) -> void:
	var s := HSlider.new()
	s.min_value = 0.1
	s.max_value = 1.0
	s.step = 0.1
	s.value = Reins.slow()
	s.custom_minimum_size = Vector2(76, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	var show := func() -> void:
		b.text = "Slow %.1f×" % Reins.slow() if Reins.slow() < 0.95 else "No slowing"
	s.tooltip_text = "How slowly time runs while you draw an order, and under Slow. All the way right: it never slows."
	s.value_changed.connect(func(to: float) -> void:
		var was := is_equal_approx(reins.game.speed, Reins.slow()) and Reins.slow() < 0.95
		Reins.set_slow(to)
		if was:
			reins.game.speed = Reins.slow()
		show.call())
	show.call()
	line.add_child(s)

# a label or button, then a row that scrolls sideways
func _strip(col: VBoxContainer, lead: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	col.add_child(line)
	line.add_child(lead)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(560, 34)
	line.add_child(scroll)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	scroll.add_child(inner)
	return inner

func _mini_label(words: String) -> Label:
	var l := Camp.text(words, 12, Lobby.INK_MUTED)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _mini_choice() -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(0, 26)
	o.add_theme_font_size_override("font_size", 13)
	Camp.dress(o)
	return o

func _small(row: Container, words: String, then: Callable, tip: String) -> Button:
	var b := Camp.button(words, then)
	b.custom_minimum_size = Vector2(0, 28)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_disabled_color", Color(Lobby.INK_MUTED, 0.4))
	b.tooltip_text = tip
	row.add_child(b)
	return b

# words and offers to the enemy
func _build_herald() -> MenuButton:
	var more := MenuButton.new()
	more.text = "Send a herald…"
	more.focus_mode = Control.FOCUS_NONE
	more.flat = false
	more.custom_minimum_size = Vector2(0, 28)
	more.add_theme_font_size_override("font_size", 12)
	more.tooltip_text = "Talk, offer terms, answer theirs, or yield."
	Camp.dress(more)
	var menu := more.get_popup()
	menu.add_item("Say something…", 20)
	menu.set_item_tooltip(0, "Your own words. They change nothing by themselves.")
	for i in HERALD.size():
		menu.add_item(HERALD[i][0], 30 + i)
		menu.set_item_tooltip(menu.get_item_index(30 + i), HERALD[i][2])
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 20:
			reins._open_talk()
		else:
			reins._herald(HERALD[id - 30]))
	return more

# what he can see of them, and what has killed the most of his
func _tell_field() -> void:
	var r: Dictionary = reins.game.command.report(reins.team)
	var seen := {}
	for e: Dictionary in r.enemy:
		seen[e.kind] = int(seen.get(e.kind, 0)) + int(e.men)
	var parts := []
	for pair: Array in [[seen, "You see", 4], [r.your_dead_by, "Killing you", 2]]:
		var d: Dictionary = pair[0]
		var keys := d.keys()
		keys.sort_custom(func(a, b) -> bool: return d[a] > d[b])
		var bits := []
		for k in keys.slice(0, pair[2]):
			bits.append("%d %s" % [d[k], reins.game.PLURAL.get(k, k)] if pair[1] == "You see" else "%s %d" % [k, d[k]])
		if bits:
			parts.append("%s: %s" % [pair[1], " · ".join(bits)])
	_field_lbl.text = "     |     ".join(parts)

func _rebuild_type_chips() -> void:
	for c in _type_row.get_children():
		c.queue_free()
	_type_btns.clear()
	var seen := {}
	for c in reins.game.companies.values():
		if c.team == reins.team:
			for u: Unit in c.men:
				seen[u.kind] = true
	for k: String in Reins.TARGET_KINDS:
		if not seen.has(k):
			continue
		var kind := k
		var nice: String = reins.game.PLURAL.get(kind, kind).capitalize()
		var b := Camp.button(nice, func() -> void: reins._pick_by_type(kind, Input.is_key_pressed(KEY_SHIFT)))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 26)
		b.add_theme_font_size_override("font_size", 11)
		b.tooltip_text = "Select all living %s (Shift to add)." % nice.to_lower()
		_type_row.add_child(b)
		_type_btns[kind] = b

func _sync_wing() -> void:
	if _wing_wrap == null:
		return
	var has_target := reins._selected_target() != ""
	_wing_wrap.visible = has_target
	if not has_target:
		reins._wing_pick.select(0)

# Match command._seen() so the dropdown never reveals hidden enemies.
func _refresh_targets() -> void:
	if reins._target_pick == null or reins._target_pick.get_popup().visible:
		return
	var keep := reins._selected_target()
	var seen := {}
	for u: Unit in reins.game.men:
		if u.team != reins.team and u.alive() and reins.game.command._seen(reins.team, u):
			seen[u.kind] = seen.get(u.kind, 0) + 1
	var ordered: Array = []
	for k: String in Reins.TARGET_KINDS:
		if seen.has(k):
			ordered.append(k)
	for k: String in Reins.TARGET_KINDS:
		if not seen.has(k):
			ordered.append(k)
	reins._target_pick.clear()
	reins._target_pick.add_item("Nearest")
	reins._target_pick.set_item_metadata(0, "")
	reins._target_pick.set_item_tooltip(0, "Attack the nearest enemy.")
	var pick_idx := 0
	for k: String in ordered:
		var idx := reins._target_pick.item_count
		var nice := k.replace("_", " ").capitalize()
		var label := "%s (%d seen)" % [nice, seen[k]] if seen.has(k) else nice
		reins._target_pick.add_item(label)
		reins._target_pick.set_item_metadata(idx, k)
		reins._target_pick.set_item_tooltip(idx, "Spotted on the field." if seen.has(k) else "Not spotted yet; runners still look for them.")
		if k == keep:
			pick_idx = idx
	reins._target_pick.select(pick_idx)
	_sync_wing()

func _feeling(u: Unit) -> String:
	if not u.alive():
		return "Dead."
	if u.feigning():
		return "Pretending to run."
	match u.state:
		"flee": return "Running for his life."
		"waver": return "About to break."
		"laststand": return "Nothing left to lose. He will not run."
		"down": return "Knocked down, trying to get up."
		"cheer": return "We won!"
	if reins.game.care.rest.has(u):
		return "Badly hurt. Binding his wounds." if reins.game.care.rest[u].there else "Badly hurt. Getting out of the line."
	if reins.game.care.helps.has(u):
		return "Helping a hurt friend."
	var hurt: bool = u.hp < u.k.hp * 0.4
	if u.foes > 2 and u.allies < 2:
		return "Surrounded and " + ("afraid." if u.morale < 0.55 else "fighting on.")
	if u.morale < 0.4:
		return "Hurt and frightened." if hurt else "Frightened. Wants to go home."
	if u.stamina < 0.3:
		return "Worn out. Arms like lead."
	if hurt:
		return "Hurt, but standing."
	if u.morale < 0.6:
		return "Uneasy."
	if u.foes > 0:
		return "In the thick of it, holding his nerve."
	return "Eager." if u.morale > 0.85 else "Steady."

# Read-only soldier bio card (orders always go to his company via the AI road)
func _build_card() -> void:
	_card = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER_DEEP
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(9)
	_card.add_theme_stylebox_override("panel", s)
	_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_card.offset_left = 12 if Look.touch() else 8.0 + CompanyCard.COLUMN.x + 24.0
	_card.offset_top = 82
	_card.visible = false
	reins.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	_card.add_child(col)
	_who_is = Camp.text("", 14, Lobby.GOLD_BRIGHT)
	col.add_child(_who_is)
	_feels = Camp.text("", 12)
	col.add_child(_feels)
	for b: Array in [["Health", Color(0.75, 0.2, 0.17)], ["Breath", Color(0.35, 0.6, 0.8)], ["Courage", Color(0.85, 0.68, 0.3)]]:
		var line := HBoxContainer.new()
		var l := Camp.text(b[0], 11, Lobby.INK_MUTED)
		l.custom_minimum_size = Vector2(54, 0)
		line.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(138, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = b[1]
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.1)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		line.add_child(bar)
		col.add_child(line)
		_bars.append(bar)

func _show_man() -> void:
	_card.visible = reins.man != null and not reins.game.intent.visible
	if reins.man == null:
		return
	var mine := reins.man.team == reins.team
	_who_is.text = "%s · %s%s" % [Reins.name_of(reins.man), reins.man.kind.replace("_", " "), " · %d killed" % reins.man.kills if reins.man.kills else ""]
	_feels.text = _feeling(reins.man) if mine or not reins.man.alive() else ("He looks badly hurt." if reins.man.hp < reins.man.k.hp * 0.4 else "The enemy.")
	for i in 3:
		_bars[i].get_parent().visible = mine and reins.man.alive()
		_bars[i].value = clampf([reins.man.hp / reins.man.k.hp, reins.man.stamina, reins.man.morale][i], 0.0, 1.0)
	_card.reset_size()

# everything on the panel, as it is this moment
func _show_panel(bt: float, paused: bool) -> void:
	_orders_lbl.visible = reins._orders_left <= 15
	_orders_lbl.text = "%d orders left" % reins._orders_left

	# Selection header & context-sensitive buttons
	var st := reins._selected_stats()
	var some := reins.everyone or not reins.picked.is_empty()
	var mine: Array = reins._group_order.filter(func(n: String) -> bool: return reins._told(n) and reins._state(n) != "gone")
	if some:
		var who := ("Everyone" if reins._own.is_empty() else "Main body, without %s" % reins.wording._list(reins._own.keys())) if reins.everyone else reins.wording._list(reins.picked.keys())
		var now_doing := reins.wording._doing(mine)
		var words := "%s, %d m to go" % [now_doing[0], roundi(now_doing[1])] if now_doing[0] == "walking" and now_doing[1] > 1.0 else str(now_doing[0])
		_sel_lbl.text = "%s: %s%s" % [who, words, ", under arrows" if now_doing[2] else ""]
	else:
		_sel_lbl.text = "Paused" if paused else "Pick a company"
	_sel_lbl.tooltip_text = _sel_lbl.text
	for b: Button in _main_btns:
		b.disabled = not some
	if not some:
		reins._armed = ""
	_attack_btn.set_pressed_no_signal(reins._armed == "attack")
	_more_btn.set_pressed_no_signal(reins._options.visible)
	for b in _round_btns:
		b.disabled = not some or reins.everyone or Siege.on
	for pair: Array in [[_guard_btn, "guard"], [_swap_btn, "relieve"]]:
		pair[0].toggle_mode = true
		pair[0].disabled = not some or reins.everyone
		pair[0].set_pressed_no_signal(reins._armed == pair[1])
	_shape_row.visible = some
	if some:
		var now := ""
		var points := false
		for name: String in reins._group_order:
			if (reins.everyone or reins.picked.has(name)) and reins._roll[name].up:
				var its := reins._shape_of(name)
				now = its if now == "" or now == its else "mixed"
				points = points or reins._roll[name].kinds.has("pike") or reins._roll[name].kinds.has("spearman")
		for f: String in _shape_btns:
			_shape_btns[f].set_pressed_no_signal(f == now)
		_shape_btns.hedge.visible = points
		_fit = reins._fitting()
		_fit_btn.text = "Spear hedge" if _fit == "hedge" else Reins.FORM_INFO[_fit][0]
		_fit_btn.tooltip_text = Reins.FORM_INFO[_fit][1]
		_fit_btn.set_pressed_no_signal(now == _fit)
	for name: String in reins.picked:
		if reins._roll[name].up and reins._roll[name].why != "":
			_sel_lbl.text = "%s: %s" % [reins.wording._nice(name), reins._roll[name].why] if reins.picked.size() == 1 else _sel_lbl.text + ". %s: %s" % [reins.wording._nice(name), reins._roll[name].why]
			_sel_lbl.tooltip_text = _sel_lbl.text
			break
	_skirmish_btn.disabled = not st.shooters
	_rally_btn.visible = some and (st.callable > 0 or reins._can_free)      # each man answers it once
	_rally_btn.text = "Rally %d" % st.callable if st.callable > 0 else "Free them"
	_recall_btn.visible = reins.everyone and not reins._own.is_empty()
	_recall_btn.tooltip_text = "Take %s back: your next order is for everyone." % reins.wording._list(reins._own.keys())

	var wait_line := reins.wording._waiting_text()
	_waiting_lbl.text = wait_line
	_waiting_row.visible = wait_line != "" and (reins._free_at - bt > 0.8 or paused or reins._options.visible)
	_cancel_wait_btn.visible = not reins._wait.is_empty()
	reins._watch_runners()
	var heard: Array = reins.game.command.heard[reins.team]
	if not heard.is_empty() and heard.back() != _heard_last:
		_heard_last = heard.back()
		_heard_at = Time.get_ticks_msec()
	for name: String in reins._own.keys():
		if reins._state(name) == "gone" or reins._state(name) == "held":
			reins._own.erase(name)
	if reins._armed != "join":
		reins._marked.clear()
	for name: String in reins._marked.keys():
		if reins._state(name) != "up":
			reins._marked.erase(name)
	_join_row.visible = reins._armed == "join"
	_join_do.disabled = reins._marked.size() < 2
	var sum := 0
	for name: String in reins._marked:
		sum += reins._roll[name].up
	_join_do.text = "Make them one (%d men)" % sum if reins._marked.size() > 1 else "Make them one"
	_join_lbl.text = "Click the cards you want as one company" if reins._marked.size() < 2 else "%s become one" % reins.wording._list(reins._marked.keys())
	_join_btn.disabled = not reins._group_order.filter(func(n: String) -> bool: return reins._state(n) == "up").size() > 1
	_join_btn.set_pressed_no_signal(reins._armed == "join")
	if reins._armed == "attack":
		_note.text = "Click the enemy to attack, or press Attack again for the nearest"
	elif reins._armed == "join":
		_note.text = ""
	elif reins._armed == "guard":
		_note.text = "Click the company of yours they should guard (Escape: never mind)"
	elif reins._armed == "relieve":
		_note.text = "Click the fresh company that takes their place (Escape: never mind)"
	elif Time.get_ticks_msec() - reins._said_at < 3500:
		_note.text = reins._said
	elif Time.get_ticks_msec() - _heard_at < 5000:
		_note.text = _heard_last
	elif reins._freeable > 0:
		_note.text = "%d of yours are prisoners: pick the company beside them, then Rally" % reins._freeable
	elif not some:
		_note.text = "Tap your men, or their card" if Look.touch() else "Click your men or their card, or drag over several"
	else:
		_note.text = ("Right-click where they should go, or an enemy. Right-drag draws their line" if OrderHand.on() else "Draw from them to an enemy to attack, or to where they should go. Right-click: other orders") if reins._given < 3 else ""
	_note.tooltip_text = _note.text

	for i in SPEEDS.size():
		_speed_btns[i].set_pressed_no_signal(absf(reins.game.speed - (Reins.slow() if i == 1 else float(SPEEDS[i][1]))) < 0.05 and not (i == 1 and Reins.slow() > 0.95))
	_all.set_pressed_no_signal(reins.everyone)
	_all.name_is = "Everyone" if reins._own.is_empty() else "Main body"
	_all.gone = false
	_all.men = 0
	_all.heart = 0.0

	var live_types := {}
	for name: String in reins._group_order:
		var btn: CompanyCard = reins._groups[name]
		var how := reins._state(name)
		if how == "gone":
			if reins.picked.erase(name):
				reins._said = "%s: nobody left to command." % reins.wording._title(name)
			if Look.touch():
				btn.visible = false
				continue
			btn.visible = true
			btn.disabled = true
			btn.gone = true
			btn.set_pressed_no_signal(false)
			btn.ticking = false
			btn.ticked = false
			btn.name_is = reins.wording._nice(name)
			btn.at = reins._slot(name)
			btn.men = 0
			btn.heart = 0.0
			btn.breath = -1.0
			btn.doing = "gone"
			btn.alarm = false
			btn.can_join = false
			btn.own_job = false
			btn.show_it()
			continue
		btn.visible = true
		btn.disabled = false
		btn.gone = false
		var r: Dictionary = reins._roll[name]
		btn.set_pressed_no_signal(reins._armed != "join" and (reins.picked.has(name) or (reins.everyone and reins._told(name))))
		btn.ticking = reins._armed == "join" and how == "up"
		btn.ticked = reins._marked.has(name)
		btn.name_is = reins.wording._nice(name)
		btn.at = reins._slot(name)
		btn.men = r.up if how == "up" else (r.running if how == "running" else r.held)
		btn.heart = r.morale if how == "up" else 0.0
		btn.breath = r.breath
		btn.doing = str(reins._alarms[name][1]) if reins._alarms.has(name) else (reins.wording._doing([name])[0] if how == "up" else how)
		btn.alarm = reins._alarms.has(name)
		btn.can_join = how == "up"
		btn.own_job = reins._own.has(name)
		var most := 0
		for k: String in r.kinds:
			if r.kinds[k] > most:
				most = r.kinds[k]
				btn.kind = k
		btn.show_it()
		if not reins._own.has(name):      # the card counts those who would answer to it
			_all.men += r.up
			_all.heart += r.morale * r.up
		for k: String in reins._roll[name].kinds:
			live_types[k] = live_types.get(k, 0) + reins._roll[name].kinds[k]
	_all.heart /= maxf(1.0, _all.men)
	_all.show_it()
	var wide := reins._over.size.x
	var beside := wide >= 1240.0
	_corner.offset_bottom = -8.0 if beside else -16.0 - reins.panel.size.y
	if Look.touch():
		# as many cards as fit beside the buttons and the corner; the rest scroll
		var cards := reins._chip_row.get_combined_minimum_size().x
		var taken := _corner.size.x + 16.0 if beside else 0.0
		var broad := reins.panel.get_combined_minimum_size().x
		reins.panel.offset_left = -taken / 2.0 - broad / 2.0
		reins.panel.offset_right = -taken / 2.0 + broad / 2.0
		var room := wide - 408.0 - taken - 24.0
		_cards_scroll.custom_minimum_size = Vector2(minf(cards, room), CompanyCard.SIZE.y + (0.0 if cards <= room else 10.0))
	else:
		_place_cards()
		_acts.visible = true
		_acts.modulate = Color(1, 1, 1, 1) if some else Color(1, 1, 1, 0.62)
		_sel_lbl.visible = true
		_orders_lbl.visible = true
		_orders_lbl.text = "%d orders left" % reins._orders_left if reins._orders_left <= 15 else ""
		_note.clip_text = true
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_top.visible = false
		reins.panel.visible = false
		_place_keys()
		_place_more()
		if _rail:
			_card.offset_left = _rail.position.x + _rail.size.x + 10.0
			if KeyList.open and _keys:
				_card.offset_left = maxf(_card.offset_left, _keys.position.x + _keys.size.x + 10.0)
	var spread := false
	for k: String in _type_btns:
		var b: Button = _type_btns[k]
		var cnt: int = int(live_types.get(k, 0))
		b.visible = cnt > 0
		spread = spread or reins._group_order.filter(func(n: String) -> bool: return reins._state(n) == "up" and reins._roll[n].kinds.has(k)).size() > 1
		b.text = "%s %d" % [reins.game.PLURAL.get(k, k).capitalize(), cnt]
	(_type_row.get_parent().get_parent() as Control).visible = spread      # one company of each kind: the cards do it
