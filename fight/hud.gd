class_name Hud
extends CanvasLayer
# What the audience reads during the fight.
# Text from armies and agents is untrusted: always plain Label.text, never BBCode.

const COLOR := [Color(1.0, 0.54, 0.49), Color(0.56, 0.71, 1.0)]

# Cohesive medieval dark-umber / warm-brass / parchment palette.
const UMBER_DEEP := Color(0.06, 0.045, 0.032, 0.93)
const UMBER_DARK := Color(0.08, 0.06, 0.042, 0.88)
const UMBER_SOFT := Color(0.09, 0.068, 0.048, 0.82)
const BAR_BG := Color(0.15, 0.11, 0.075, 0.95)
const BAR_TRAIL := Color(0.86, 0.76, 0.50, 0.55)
const BRASS := Color(0.79, 0.62, 0.30, 0.94)
const BRASS_DIM := Color(0.58, 0.45, 0.24, 0.62)
const PARCHMENT := Color(0.95, 0.90, 0.78)
const PARCHMENT_DIM := Color(0.80, 0.74, 0.60, 0.90)
const OUTLINE := Color(0.05, 0.038, 0.026, 0.95)

const MAX_CAPTIONS := 3
const MAX_PARLEY_QUEUE := 20
const CAPTION_FADE_IN := 0.22
const CAPTION_FADE_OUT := 0.42
const PARLEY_FADE_IN := 0.28
const PARLEY_FADE_OUT := 0.38
const PARLEY_GAP := 0.14
const PARLEY_BASE_BOTTOM := -50.0
const CAPTION_BASE_BOTTOM := -42.0

var _scrolls: Broadcast
var _score_names: Array[Label] = []
var _score_counts: Array[Label] = []
var _score_totals: Array[Label] = []
var _bar_fills: Array[ColorRect] = []
var _bar_trails: Array[ColorRect] = []
var _bar_initialized: Array[bool] = [false, false]
var _target_ratio: Array[float] = [1.0, 1.0]
var _shown_ratio: Array[float] = [1.0, 1.0]
var _trail_ratio: Array[float] = [1.0, 1.0]

var _captions: VBoxContainer
var _caption_items: Array[Dictionary] = []

var _parley_anchor: Control
var _parley_card: PanelContainer
var _parley_accent_l: ColorRect
var _parley_accent_r: ColorRect
var _parley_header: HBoxContainer
var _parley_speaker: Label
var _parley_tag: PanelContainer
var _parley_line: Label
var _parley_timer_fill: ColorRect
var _parley_queue: Array[Dictionary] = []
var _parley_active: Dictionary = {}
var _parley_phase := "idle" # "idle", "in", "hold", "out", "gap"
var _parley_t := 0.0
var _parley_hold := 4.0
var _parley_bottom := PARLEY_BASE_BOTTOM

var _hint_panel: PanelContainer
var _hint_label: Label

var _siege_panel: PanelContainer
var _siege_head: Label
var _siege_counts: Label
var _siege_bar: ProgressBar
var _siege_prog: Label
var _siege_note := ""

var _exchange_panel: PanelContainer
var _exchange_text: Label
var _exchange_note: Label
var _exchange_btns: HBoxContainer
var _exchange_accept: Button
var _exchange_refuse: Button
var _on_exchange_accept := Callable()
var _on_exchange_refuse := Callable()

var _verdict_card: PanelContainer
var _verdict_title: Label
var _verdict_detail: Label
var _verdict_siege: Label
var _turning_box: PanelContainer
var _turning_body: Label
var _duel_box: PanelContainer
var _duel_body: Label
var _duel_ceiling: Label
var _summary_box: PanelContainer
var _summary_head: Label
var _summary_body: Label
var _purse: VBoxContainer
var _next: HBoxContainer
var _rival_lbl: Label
var _rival_btn: Button
var _war_note: Label
var _events: Array[Dictionary] = [] # turning battle events captured from say(..., "event")

var _scroll: ScrollContainer
var _body: VBoxContainer
signal after(what: String)      # the battle is over: "again", "swap" or "menu"

# three rounds between the same two generals: the score, and the way to the next round
func rivalry(score: String, button: String) -> void:
	_rival_lbl.text = score
	_rival_lbl.visible = score != ""
	_rival_btn.text = button
	_rival_btn.visible = button != ""

# in a war the map decides what comes next
func no_choice() -> void:
	_next.visible = false
	if is_instance_valid(_war_note):
		_war_note.visible = true

var _verdict_alpha := 0.0
var _verdict_showing := false

func _ready() -> void:
	_scrolls = Broadcast.new()      # who fights and how many still stand, in the look of the menus
	add_child(_scrolls)
	_build_score_bar()
	_build_siege()
	_build_exchange()
	_build_captions()
	_build_parley_card()
	_build_hint()
	_build_verdict()

func _team_fill(team: int) -> Color:
	return Unit.TEAM[clampi(team, 0, 1)].lightened(0.14)

func _team_text(team: int) -> Color:
	return Unit.TEAM[clampi(team, 0, 1)].lightened(0.52)

func _team_accent(team: int) -> Color:
	return Unit.TEAM[clampi(team, 0, 1)].lightened(0.28)

func _style_box(
	bg: Color,
	border: Color,
	bw: int,
	radius: int,
	pad_x: int,
	pad_y: int,
	shadow: int = 0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_y
	if shadow > 0:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0.0, 3.0)
	return sb

func _label(
	size: int,
	color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	outline_px: int = 4
) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", outline_px)
	return l

func _divider(color: Color, height: float = 1.0) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = color
	r.custom_minimum_size = Vector2(0.0, height)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

func _build_score_bar() -> void:
	var outer := PanelContainer.new()
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_stylebox_override("panel", _style_box(UMBER_DARK, BRASS, 1, 4, 14, 6, 8))
	outer.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	outer.grow_horizontal = Control.GROW_DIRECTION_BOTH
	outer.offset_top = 10.0
	outer.visible = false       # the scrolls took its place
	add_child(outer)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	outer.add_child(row)

	for team in 2:
		var side_col := VBoxContainer.new()
		side_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		side_col.custom_minimum_size = Vector2(236.0, 0.0)
		side_col.add_theme_constant_override("separation", 4)
		row.add_child(side_col)

		var header := HBoxContainer.new()
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_theme_constant_override("separation", 6)
		side_col.add_child(header)

		var name_lbl := _label(
			16,
			_team_text(team),
			HORIZONTAL_ALIGNMENT_LEFT if team == 0 else HORIZONTAL_ALIGNMENT_RIGHT,
			4
		)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.custom_minimum_size = Vector2(130.0, 0.0)
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

		var num_box := HBoxContainer.new()
		num_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num_box.add_theme_constant_override("separation", 3)

		var count_lbl := _label(22, PARCHMENT, HORIZONTAL_ALIGNMENT_RIGHT, 5)
		count_lbl.text = "0"
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		var total_lbl := _label(13, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_LEFT, 3)
		total_lbl.text = "/ 0"
		total_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

		num_box.add_child(count_lbl)
		num_box.add_child(total_lbl)

		if team == 0:
			header.add_child(name_lbl)
			header.add_child(num_box)
		else:
			header.add_child(num_box)
			header.add_child(name_lbl)

		var bar_frame := Panel.new()
		bar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_frame.custom_minimum_size = Vector2(236.0, 9.0)
		bar_frame.add_theme_stylebox_override("panel", _style_box(BAR_BG, BRASS_DIM, 1, 2, 0, 0, 0))
		side_col.add_child(bar_frame)

		var bar_inner := Control.new()
		bar_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bar_inner.offset_left = 1.0
		bar_inner.offset_top = 1.0
		bar_inner.offset_right = -1.0
		bar_inner.offset_bottom = -1.0
		bar_frame.add_child(bar_inner)

		var trail := ColorRect.new()
		trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trail.color = BAR_TRAIL
		trail.anchor_top = 0.0
		trail.anchor_bottom = 1.0
		bar_inner.add_child(trail)

		var fill := ColorRect.new()
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.color = _team_fill(team)
		fill.anchor_top = 0.0
		fill.anchor_bottom = 1.0
		bar_inner.add_child(fill)

		var sheen := ColorRect.new()
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen.color = Color(1.0, 0.96, 0.85, 0.20)
		sheen.anchor_left = 0.0
		sheen.anchor_right = 1.0
		sheen.anchor_top = 0.0
		sheen.anchor_bottom = 0.0
		sheen.offset_bottom = 2.0
		fill.add_child(sheen)

		_score_names.append(name_lbl)
		_score_counts.append(count_lbl)
		_score_totals.append(total_lbl)
		_bar_fills.append(fill)
		_bar_trails.append(trail)
		_apply_bar_ratios(team)

		if team == 0:
			var center_box := VBoxContainer.new()
			center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			center_box.alignment = BoxContainer.ALIGNMENT_CENTER
			var emblem := _label(20, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 3)
			emblem.text = "⚔"
			emblem.custom_minimum_size = Vector2(28.0, 0.0)
			center_box.add_child(emblem)
			row.add_child(center_box)

func _build_siege() -> void:
	var has_touch := OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	_siege_panel = PanelContainer.new()
	_siege_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_siege_panel.add_theme_stylebox_override("panel", _style_box(UMBER_DARK, BRASS_DIM, 1, 4, 12, 5, 6))
	_siege_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_siege_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Touch._bar sits at y=88..128 on phones: place the ring panel cleanly below it
	_siege_panel.offset_top = 136.0 if has_touch else 12.0
	_siege_panel.custom_minimum_size = Vector2(296.0, 0.0)
	_siege_panel.visible = false
	add_child(_siege_panel)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	_siege_panel.add_child(col)

	_siege_head = _label(11, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	col.add_child(_siege_head)
	_siege_counts = _label(12, PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, 2)
	col.add_child(_siege_counts)

	var bar_row := HBoxContainer.new()
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_theme_constant_override("separation", 6)
	col.add_child(bar_row)
	_siege_bar = ProgressBar.new()
	_siege_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_siege_bar.max_value = 10.0
	_siege_bar.value = 0.0
	_siege_bar.show_percentage = false
	_siege_bar.custom_minimum_size = Vector2(196.0, 9.0)
	_siege_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_siege_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_siege_bar.add_theme_stylebox_override("fill", _style_box(_team_fill(1), BRASS, 0, 2, 0, 0, 0))
	_siege_bar.add_theme_stylebox_override("background", _style_box(BAR_BG, BRASS_DIM, 1, 2, 0, 0, 0))
	bar_row.add_child(_siege_bar)
	_siege_prog = _label(11, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 2)
	_siege_prog.custom_minimum_size = Vector2(54.0, 0.0)
	bar_row.add_child(_siege_prog)

func _build_exchange() -> void:
	_exchange_panel = PanelContainer.new()
	_exchange_panel.add_theme_stylebox_override("panel", _style_box(UMBER_DEEP, BRASS, 1, 4, 14, 10, 12))
	_exchange_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_exchange_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_exchange_panel.offset_top = 86.0
	_exchange_panel.custom_minimum_size = Vector2(360.0, 0.0)
	_exchange_panel.visible = false
	add_child(_exchange_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_exchange_panel.add_child(col)

	var head := _label(12, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	head.text = "PRISONER EXCHANGE OFFER"
	col.add_child(head)

	_exchange_text = _label(13, PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_exchange_text.custom_minimum_size = Vector2(340.0, 0.0)
	_exchange_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_exchange_text)

	_exchange_note = _label(12, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_exchange_note.visible = false
	col.add_child(_exchange_note)

	_exchange_btns = HBoxContainer.new()
	_exchange_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	_exchange_btns.add_theme_constant_override("separation", 10)
	col.add_child(_exchange_btns)

	_exchange_accept = Camp.button("Accept exchange", func() -> void:
		if _on_exchange_accept.is_valid():
			_on_exchange_accept.call(), 145)
	_exchange_refuse = Camp.button("Refuse exchange", func() -> void:
		if _on_exchange_refuse.is_valid():
			_on_exchange_refuse.call(), 145)
	_exchange_btns.add_child(_exchange_accept)
	_exchange_btns.add_child(_exchange_refuse)

func exchange_offer(text: String, can_answer: bool, note: String, on_accept: Callable, on_refuse: Callable) -> void:
	_on_exchange_accept = on_accept
	_on_exchange_refuse = on_refuse
	_exchange_text.text = text
	_exchange_note.text = note
	_exchange_note.visible = note.strip_edges() != ""
	_exchange_btns.visible = can_answer
	_exchange_panel.offset_top = 152.0 if _siege_panel.visible else 86.0
	_exchange_panel.visible = true

func exchange_clear() -> void:
	_exchange_panel.visible = false
	_on_exchange_accept = Callable()
	_on_exchange_refuse = Callable()

func _build_captions() -> void:
	_captions = VBoxContainer.new()
	_captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_captions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_captions.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_captions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_captions.offset_bottom = CAPTION_BASE_BOTTOM
	_captions.custom_minimum_size = Vector2(680.0, 0.0)
	_captions.alignment = BoxContainer.ALIGNMENT_END
	_captions.add_theme_constant_override("separation", 6)
	add_child(_captions)

func _build_parley_card() -> void:
	_parley_anchor = Control.new()
	_parley_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_anchor.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_parley_anchor.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_parley_anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_parley_anchor.offset_bottom = PARLEY_BASE_BOTTOM
	_parley_anchor.visible = false
	_parley_anchor.modulate.a = 0.0
	add_child(_parley_anchor)

	_parley_card = PanelContainer.new()
	_parley_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_card.custom_minimum_size = Vector2(700.0, 0.0)
	_parley_card.add_theme_stylebox_override("panel", _style_box(UMBER_DEEP, BRASS, 2, 5, 2, 2, 18))
	_parley_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_parley_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_parley_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_parley_anchor.add_child(_parley_card)

	var frame_row := HBoxContainer.new()
	frame_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_row.add_theme_constant_override("separation", 0)
	_parley_card.add_child(frame_row)

	_parley_accent_l = ColorRect.new()
	_parley_accent_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_accent_l.custom_minimum_size = Vector2(6.0, 0.0)
	_parley_accent_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_row.add_child(_parley_accent_l)

	var body_wrap := VBoxContainer.new()
	body_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_wrap.add_theme_constant_override("separation", 0)
	frame_row.add_child(body_wrap)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 15)
	body_wrap.add_child(margin)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 9)
	margin.add_child(col)

	_parley_header = HBoxContainer.new()
	_parley_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_header.alignment = BoxContainer.ALIGNMENT_BEGIN
	_parley_header.add_theme_constant_override("separation", 12)
	col.add_child(_parley_header)

	_parley_speaker = _label(22, _team_text(0), HORIZONTAL_ALIGNMENT_LEFT, 4)
	_parley_speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parley_speaker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	_parley_tag = PanelContainer.new()
	_parley_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_parley_tag.add_theme_stylebox_override(
		"panel",
		_style_box(Color(0.16, 0.12, 0.06, 0.90), BRASS, 1, 3, 9, 2, 0)
	)
	var tag_lbl := _label(12, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	tag_lbl.text = "PARLEY"
	_parley_tag.add_child(tag_lbl)

	_parley_header.add_child(_parley_speaker)
	_parley_header.add_child(_parley_tag)

	col.add_child(_divider(BRASS_DIM, 1.0))

	_parley_line = _label(23, PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, 4)
	_parley_line.custom_minimum_size = Vector2(640.0, 0.0)
	_parley_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_parley_line.add_theme_constant_override("line_spacing", 4)
	col.add_child(_parley_line)

	var timer_track := ColorRect.new()
	timer_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_track.color = Color(0.18, 0.14, 0.08, 0.65)
	timer_track.custom_minimum_size = Vector2(0.0, 3.0)
	timer_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_wrap.add_child(timer_track)

	_parley_timer_fill = ColorRect.new()
	_parley_timer_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_timer_fill.color = BRASS
	_parley_timer_fill.anchor_left = 0.0
	_parley_timer_fill.anchor_right = 1.0
	_parley_timer_fill.anchor_top = 0.0
	_parley_timer_fill.anchor_bottom = 1.0
	timer_track.add_child(_parley_timer_fill)

	_parley_accent_r = ColorRect.new()
	_parley_accent_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parley_accent_r.custom_minimum_size = Vector2(6.0, 0.0)
	_parley_accent_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_row.add_child(_parley_accent_r)

func _build_hint() -> void:
	_hint_panel = PanelContainer.new()
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_theme_stylebox_override(
		"panel",
		_style_box(Color(0.06, 0.045, 0.032, 0.62), Color(0.58, 0.45, 0.24, 0.30), 1, 3, 14, 4, 0)
	)
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_panel.offset_bottom = -8.0
	_hint_panel.visible = false
	add_child(_hint_panel)

	_hint_label = _label(14, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 3)
	_hint_panel.add_child(_hint_label)

func _build_verdict() -> void:
	_verdict_card = PanelContainer.new()
	_verdict_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_verdict_card.custom_minimum_size = Vector2(560.0, 0.0)
	_verdict_card.add_theme_stylebox_override("panel", _style_box(UMBER_DEEP, BRASS, 2, 6, 6, 6, 20))
	_verdict_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_verdict_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_verdict_card.offset_top = 64.0
	_verdict_card.visible = false
	_verdict_card.modulate.a = 0.0
	add_child(_verdict_card)

	var inner := PanelContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_stylebox_override(
		"panel",
		_style_box(Color(0.08, 0.06, 0.04, 0.55), BRASS_DIM, 1, 3, 24, 16, 0)
	)
	_verdict_card.add_child(inner)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	inner.add_child(col)

	var eyebrow := _label(12, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	eyebrow.text = "BATTLE ENDED"
	col.add_child(eyebrow)

	col.add_child(_divider(BRASS_DIM, 1.0))

	_verdict_title = _label(32, PARCHMENT, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_verdict_title.custom_minimum_size = Vector2(500.0, 0.0)
	_verdict_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_verdict_title)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body)

	_purse = VBoxContainer.new()
	_purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purse.add_theme_constant_override("separation", 4)
	_purse.visible = false
	_body.add_child(_purse)

	_turning_box = PanelContainer.new()
	_turning_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turning_box.add_theme_stylebox_override("panel", _style_box(Color(0.055, 0.042, 0.028, 0.72), BRASS_DIM, 1, 4, 14, 8, 0))
	_turning_box.visible = false
	_body.add_child(_turning_box)
	var turn_col := VBoxContainer.new()
	turn_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_col.add_theme_constant_override("separation", 3)
	_turning_box.add_child(turn_col)
	var turn_head := _label(11, BRASS, HORIZONTAL_ALIGNMENT_LEFT, 2)
	turn_head.text = "WHAT TURNED THE FIGHT"
	turn_col.add_child(turn_head)
	_turning_body = _label(14, PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, 3)
	_turning_body.custom_minimum_size = Vector2(476.0, 0.0)
	_turning_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_turning_body.add_theme_constant_override("line_spacing", 3)
	turn_col.add_child(_turning_body)

	_verdict_detail = _label(15, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 3)
	_verdict_detail.custom_minimum_size = Vector2(500.0, 0.0)
	_verdict_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_verdict_detail.add_theme_constant_override("line_spacing", 3)
	_body.add_child(_verdict_detail)
	_verdict_siege = _label(14, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_verdict_siege.custom_minimum_size = Vector2(500.0, 0.0)
	_verdict_siege.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_verdict_siege.visible = false
	_body.add_child(_verdict_siege)

	_duel_box = PanelContainer.new()
	_duel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_duel_box.add_theme_stylebox_override("panel", _style_box(Color(0.055, 0.042, 0.028, 0.78), BRASS_DIM, 1, 4, 14, 8, 0))
	_duel_box.visible = false
	_body.add_child(_duel_box)
	var duel_col := VBoxContainer.new()
	duel_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	duel_col.add_theme_constant_override("separation", 3)
	_duel_box.add_child(duel_col)
	var duel_head := _label(11, BRASS, HORIZONTAL_ALIGNMENT_LEFT, 2)
	duel_head.text = "OBJECTIVE, LOSSES & PREDICTIONS"
	duel_col.add_child(duel_head)
	_duel_body = _label(13, PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, 2)
	_duel_body.custom_minimum_size = Vector2(476.0, 0.0)
	_duel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_duel_body.add_theme_constant_override("line_spacing", 3)
	duel_col.add_child(_duel_body)
	_duel_ceiling = _label(11, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_LEFT, 2)
	_duel_ceiling.custom_minimum_size = Vector2(476.0, 0.0)
	_duel_ceiling.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	duel_col.add_child(_duel_ceiling)

	_summary_box = PanelContainer.new()
	_summary_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary_box.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.038, 0.026, 0.72), BRASS_DIM, 1, 4, 14, 8, 0))
	_summary_box.visible = false
	_body.add_child(_summary_box)
	var sum_col := VBoxContainer.new()
	sum_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sum_col.add_theme_constant_override("separation", 3)
	_summary_box.add_child(sum_col)
	_summary_head = _label(11, BRASS, HORIZONTAL_ALIGNMENT_LEFT, 2)
	_summary_body = _label(14, PARCHMENT, HORIZONTAL_ALIGNMENT_LEFT, 3)
	_summary_body.custom_minimum_size = Vector2(476.0, 0.0)
	_summary_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body.add_theme_constant_override("line_spacing", 3)
	sum_col.add_child(_summary_head)
	sum_col.add_child(_summary_body)

	col.add_child(_divider(Color(0.58, 0.45, 0.24, 0.40), 1.0))

	_rival_lbl = _label(16, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_rival_lbl.visible = false
	col.add_child(_rival_lbl)
	_rival_btn = Camp.button("", func() -> void: after.emit("rivalry"))
	_rival_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rival_btn.visible = false
	col.add_child(_rival_btn)
	_next = HBoxContainer.new()
	_next.alignment = BoxContainer.ALIGNMENT_CENTER
	_next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next.add_theme_constant_override("separation", 10)
	col.add_child(_next)
	for b: Array in [["Rematch (R)", "again"], ["Swap sides", "swap"], ["Change one decision", "tweak"], ["Main menu (Esc)", "menu"]]:
		_next.add_child(Camp.button(b[0], func() -> void: after.emit(b[1])))
	_war_note = _label(13, PARCHMENT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_war_note.text = "Returning to the war map…"
	_war_note.visible = false
	col.add_child(_war_note)

func _apply_bar_ratios(team: int) -> void:
	var shown := clampf(_shown_ratio[team], 0.0, 1.0)
	var trail := clampf(_trail_ratio[team], 0.0, 1.0)
	var fill := _bar_fills[team]
	var ghost := _bar_trails[team]
	if team == 0:
		# Anchored at the center clash point; shrinks toward the middle.
		fill.anchor_left = 1.0 - shown
		fill.anchor_right = 1.0
		ghost.anchor_left = 1.0 - trail
		ghost.anchor_right = 1.0
	else:
		fill.anchor_left = 0.0
		fill.anchor_right = shown
		ghost.anchor_left = 0.0
		ghost.anchor_right = trail

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _verdict_showing:
		var room := get_viewport().get_visible_rect().size.y - 260.0
		_scroll.custom_minimum_size.y = clampf(_body.get_combined_minimum_size().y, 0.0, maxf(72.0, room))
		_verdict_card.reset_size()

	# Smooth strength bars + trailing damage indicator.
	for team in 2:
		var target := _target_ratio[team]
		_shown_ratio[team] = lerpf(_shown_ratio[team], target, 1.0 - exp(-7.5 * dt))
		if absf(_shown_ratio[team] - target) < 0.001:
			_shown_ratio[team] = target
		if _trail_ratio[team] > _shown_ratio[team]:
			_trail_ratio[team] = move_toward(_trail_ratio[team], _shown_ratio[team], 0.22 * dt)
		else:
			_trail_ratio[team] = _shown_ratio[team]
		_apply_bar_ratios(team)

	# Update floating order / event captions.
	var i := _caption_items.size() - 1
	while i >= 0:
		var item: Dictionary = _caption_items[i]
		var node: Control = item.node
		if not is_instance_valid(node):
			_caption_items.remove_at(i)
			i -= 1
			continue
		item.age += dt
		var age: float = item.age
		var hold: float = item.hold
		if age < CAPTION_FADE_IN:
			node.modulate.a = smoothstep(0.0, CAPTION_FADE_IN, age)
		elif age < CAPTION_FADE_IN + hold:
			node.modulate.a = 1.0
		elif age < CAPTION_FADE_IN + hold + CAPTION_FADE_OUT:
			node.modulate.a = 1.0 - smoothstep(CAPTION_FADE_IN + hold, CAPTION_FADE_IN + hold + CAPTION_FADE_OUT, age)
		else:
			node.queue_free()
			_caption_items.remove_at(i)
		i -= 1

	# Advance dramatic parley queue one line at a time.
	_tick_parley(dt)

	# Smoothly keep parley clear above any active captions.
	var captions_h := _captions.size.y if _captions.get_child_count() > 0 else 0.0
	var want_bottom := PARLEY_BASE_BOTTOM if captions_h <= 1.0 else maxf(-210.0, CAPTION_BASE_BOTTOM - captions_h - 14.0)
	_parley_bottom = lerpf(_parley_bottom, want_bottom, 1.0 - exp(-10.0 * dt))
	var slide := 0.0
	if _parley_phase == "in":
		slide = (1.0 - smoothstep(0.0, PARLEY_FADE_IN, _parley_t)) * 12.0
	elif _parley_phase == "out":
		slide = -smoothstep(0.0, PARLEY_FADE_OUT, _parley_t) * 6.0
	_parley_anchor.offset_bottom = _parley_bottom + slide

	# Fade in victory / verdict banner.
	if _verdict_showing and _verdict_alpha < 1.0:
		_verdict_alpha = minf(1.0, _verdict_alpha + dt / 0.42)
		var eased := smoothstep(0.0, 1.0, _verdict_alpha)
		_verdict_card.modulate.a = eased
		_verdict_card.offset_top = lerpf(54.0, 64.0, eased)

func _tick_parley(dt: float) -> void:
	match _parley_phase:
		"idle":
			if not _parley_queue.is_empty():
				_start_next_parley()
		"in":
			_parley_t += dt
			_parley_anchor.modulate.a = smoothstep(0.0, PARLEY_FADE_IN, _parley_t)
			if _parley_t >= PARLEY_FADE_IN:
				_parley_anchor.modulate.a = 1.0
				_parley_phase = "hold"
				_parley_t = 0.0
		"hold":
			_parley_t += dt
			var left := clampf(1.0 - _parley_t / maxf(_parley_hold, 0.1), 0.0, 1.0)
			_parley_timer_fill.anchor_right = left
			if _parley_t >= _parley_hold:
				_parley_phase = "out"
				_parley_t = 0.0
		"out":
			_parley_t += dt
			_parley_anchor.modulate.a = 1.0 - smoothstep(0.0, PARLEY_FADE_OUT, _parley_t)
			if _parley_t >= PARLEY_FADE_OUT:
				_parley_anchor.visible = false
				_parley_anchor.modulate.a = 0.0
				_parley_active = {}
				if not _parley_queue.is_empty():
					_parley_phase = "gap"
					_parley_t = 0.0
				else:
					_parley_phase = "idle"
		"gap":
			_parley_t += dt
			if _parley_t >= PARLEY_GAP:
				_start_next_parley()

func _start_next_parley() -> void:
	_parley_active = _parley_queue.pop_front()
	var team := clampi(int(_parley_active.team), 0, 1)
	var who: String = _parley_active.who
	var words: String = _parley_active.words
	var accent := _team_accent(team)
	var text_col := _team_text(team)

	_parley_accent_l.color = accent if team == 0 else Color(0.0, 0.0, 0.0, 0.0)
	_parley_accent_r.color = accent if team == 1 else Color(0.0, 0.0, 0.0, 0.0)
	_parley_accent_l.custom_minimum_size.x = 6.0 if team == 0 else 0.0
	_parley_accent_r.custom_minimum_size.x = 6.0 if team == 1 else 0.0

	_parley_speaker.text = who
	_parley_speaker.add_theme_color_override("font_color", text_col)
	_parley_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if team == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	_parley_line.text = "“%s”" % words
	_parley_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if team == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	_parley_timer_fill.color = accent
	_parley_timer_fill.anchor_left = 0.0
	_parley_timer_fill.anchor_right = 1.0

	# Mirror header order so left/right side identity reads instantly.
	if team == 0:
		_parley_header.move_child(_parley_speaker, 0)
		_parley_header.move_child(_parley_tag, 1)
	else:
		_parley_header.move_child(_parley_tag, 0)
		_parley_header.move_child(_parley_speaker, 1)

	# Comfortable reading pace scaled to length (~3.6s to ~5.6s).
	_parley_hold = clampf(2.7 + float(words.length()) * 0.038, 3.6, 5.6)
	if _parley_queue.size() >= 3:
		_parley_hold = minf(_parley_hold, 3.5)

	_parley_phase = "in"
	_parley_t = 0.0
	_parley_anchor.visible = true
	_parley_anchor.modulate.a = 0.0

func _spawn_caption(team: int, who: String, words: String, kind: String) -> void:
	var t := clampi(team, 0, 1)
	var is_event := kind == "event"
	var accent := BRASS if is_event else _team_accent(t)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", _style_box(UMBER_SOFT, BRASS_DIM, 1, 3, 1, 1, 6))
	panel.modulate.a = 0.0

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 0)
	panel.add_child(row)

	var bar_l := ColorRect.new()
	bar_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_l.color = accent
	bar_l.custom_minimum_size = Vector2(4.0, 0.0)
	bar_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(bar_l)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 13)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	row.add_child(margin)

	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)

	if not is_event and who != "":
		var speaker := _label(16, _team_text(t), HORIZONTAL_ALIGNMENT_LEFT, 3)
		speaker.text = who + ":"
		speaker.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		content.add_child(speaker)

	var line := _label(
		16 if is_event else 17,
		PARCHMENT,
		HORIZONTAL_ALIGNMENT_CENTER if is_event else HORIZONTAL_ALIGNMENT_LEFT,
		3
	)
	line.text = words if is_event else "“%s”" % words
	var wrap_w := 500.0 if (not is_event and who != "") else 620.0
	if words.length() > 54:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(wrap_w, 0.0)
	else:
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
	content.add_child(line)

	if is_event:
		var bar_r := ColorRect.new()
		bar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_r.color = accent
		bar_r.custom_minimum_size = Vector2(4.0, 0.0)
		bar_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(bar_r)

	while _captions.get_child_count() >= MAX_CAPTIONS:
		var oldest := _captions.get_child(0)
		_captions.remove_child(oldest)
		oldest.queue_free()
		for idx in range(_caption_items.size() - 1, -1, -1):
			if _caption_items[idx].node == oldest:
				_caption_items.remove_at(idx)

	_captions.add_child(panel)
	var hold := clampf(3.6 + float(words.length()) * 0.025, 3.8, 5.4)
	_caption_items.append({"node": panel, "age": 0.0, "hold": hold})

func score(team: int, name: String, men: int, of: int) -> void:
	if team < 0 or team > 1:
		return
	var safe_of := maxi(of, 0)
	var safe_men := clampi(men, 0, safe_of) if safe_of > 0 else maxi(men, 0)
	_scrolls.score(team, name, safe_men, safe_of)
	_score_names[team].text = name
	_score_counts[team].text = str(safe_men)
	_score_totals[team].text = "/ %d" % safe_of
	var ratio := float(safe_men) / float(safe_of) if safe_of > 0 else 0.0
	_target_ratio[team] = clampf(ratio, 0.0, 1.0)
	if not _bar_initialized[team]:
		_bar_initialized[team] = true
		_shown_ratio[team] = _target_ratio[team]
		_trail_ratio[team] = _target_ratio[team]
		_apply_bar_ratios(team)

func _is_turning_event(words: String) -> bool:
	var low := words.to_lower()
	for skip: String in ["the battle of ", "picture quality:", "verdict:"]:
		if low.begins_with(skip):
			return false
	for hit: String in ["breaking", "cut down", "cut off", "flank", "broken through", "courtyard", "siege tower", "wrecked", "overtime", "time is up", "surrender", "quarter", "truce", "rallied", "rally", "remembers"]:
		if hit in low:
			return true
	return false

# kind: "order" (a general to his own men), "parley" (one general to the other), "event" (something happened)
func say(team: int, who: String, words: String, kind: String) -> void:
	if kind == "parley":
		if _parley_queue.size() >= MAX_PARLEY_QUEUE:
			_parley_queue.pop_front()
		_parley_queue.append({"team": clampi(team, 0, 1), "who": who, "words": words})
		if _parley_phase == "idle":
			_start_next_parley()
		return
	if kind == "event" and _is_turning_event(words):
		var g := get_parent()
		var bt := int(g.battle_time()) if g != null and g.has_method("battle_time") else 0
		_events.append({"t": bt, "team": team, "words": words})
		if _events.size() > 40:
			_events.pop_front()
	_spawn_caption(team, who, words, kind)

func hint(words: String) -> void:
	_hint_label.text = words
	_hint_panel.visible = words.strip_edges() != ""

# title: who won and how; detail: the cost
# what each army was worth in credits, and what is left of it: [{name, had, lost}, ...]
func credits(sides: Array) -> void:
	for c in _purse.get_children():
		c.queue_free()
	_purse.visible = true
	for team in 2:
		var had: int = sides[team].had
		var lost: int = sides[team].lost
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		_purse.add_child(line)
		var name := _label(15, _team_text(team), HORIZONTAL_ALIGNMENT_LEFT, 2)
		name.text = sides[team].name
		name.clip_text = true
		name.custom_minimum_size = Vector2(150, 0)
		line.add_child(name)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = maxi(1, maxi(sides[0].had, sides[1].had))
		bar.step = 1
		bar.value = had
		bar.custom_minimum_size = Vector2(200, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill", _style_box(_team_fill(team), BRASS, 0, 2, 0, 0, 0))
		bar.add_theme_stylebox_override("background", _style_box(Color(1, 1, 1, 0.08), BRASS_DIM, 1, 2, 0, 0, 0))
		line.add_child(bar)
		var sum := _label(15, PARCHMENT, HORIZONTAL_ALIGNMENT_RIGHT, 2)
		sum.custom_minimum_size = Vector2(190, 0)
		line.add_child(sum)
		var count := func(left: float) -> void:
			bar.value = left
			sum.text = "%d of %d in men alive" % [roundi(left), had]
		count.call(float(had))
		# it runs down from the whole army to what is left
		create_tween().tween_method(count, float(had), float(had - lost), 1.6).set_delay(0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var trade := _label(15, BRASS, HORIZONTAL_ALIGNMENT_CENTER, 2)
	var better := 0 if sides[1].lost >= sides[0].lost else 1
	trade.text = "An even trade: %d credits of men each" % sides[0].lost if sides[0].lost == sides[1].lost else "%s destroyed %d credits of men and lost %d" % [sides[better].name, sides[1 - better].lost, sides[better].lost]
	_purse.add_child(trade)

func set_duel_card(lines: PackedStringArray, ceiling_line: String = "") -> void:
	_duel_body.text = "\n".join(lines)
	_duel_ceiling.text = ceiling_line
	_duel_ceiling.visible = ceiling_line.strip_edges() != ""
	_duel_box.visible = not lines.is_empty() or _duel_ceiling.visible

func set_summary(who: String, summary: String, waiting: bool = false) -> void:
	if summary.strip_edges() != "":
		_summary_head.text = "%s · BATTLE SUMMARY" % who.to_upper()
		_summary_body.text = summary
		_summary_body.visible = true
		_summary_box.visible = true
	elif waiting and who.strip_edges() != "":
		_summary_head.text = "%s IS WRITING A BATTLE SUMMARY…" % who.to_upper()
		_summary_body.text = ""
		_summary_body.visible = false
		_summary_box.visible = true
	else:
		_summary_box.visible = false

func siege_clear() -> void:
	_siege_panel.visible = false
	_siege_note = ""

func siege_outcome(note: String) -> void:
	_siege_note = note

func siege_ring(def_n: int, atk_n: int, need: int, held: float, goal: float, trend: String, left_s: float, overtime: bool) -> void:
	_siege_panel.visible = true
	var secs := ceili(maxf(0.0, left_s))
	var arrow := "▲ rising" if trend == "rising" else ("▼ falling" if trend == "falling" else "— steady")
	var trend_col := Color(0.55, 0.88, 0.50) if trend == "rising" else (Color(0.96, 0.66, 0.28) if trend == "falling" else PARCHMENT_DIM)
	_siege_head.text = "OVERTIME · LAST TRY · %s" % arrow if overtime else "KEEP RING · %d:%02d left · %s" % [secs / 60, secs % 60, arrow]
	_siege_head.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30) if overtime else trend_col)
	_siege_counts.text = "Defenders %d  ·  Attackers %d (need %d+ & more)" % [def_n, atk_n, need]
	_siege_bar.max_value = maxf(0.1, goal)
	_siege_bar.value = clampf(held, 0.0, goal)
	_siege_prog.text = "%.1f / %d" % [held, int(goal)]

func _turning_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	var g := get_parent()
	if g != null and "companies" in g and "armies" in g:
		var turns := []
		for c: Dictionary in g.companies.values():
			var tr: Dictionary = c.get("turn", {})
			if tr.is_empty():
				continue
			var up_now := 0
			for u: Unit in c.get("men", []):
				if is_instance_valid(u) and u.alive() and not u.safe and u.state != "flee":
					up_now += 1
			var lost_after := maxi(0, int(tr.get("up", 0)) - up_now)
			if lost_after >= 2 or up_now == 0:
				turns.append({"t": int(tr.get("t", 0)), "lost": lost_after, "team": int(c.team), "name": str(c.name), "why": str(tr.get("why", "")), "up_now": up_now, "from": int(tr.get("up", 0))})
		turns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.lost != b.lost:
				return a.lost > b.lost
			return a.t < b.t)
		for tr: Dictionary in turns.slice(0, 2):
			var who := "%s's %s" % [str(g.armies[tr.team].name), tr.name]
			var line := "%ds · %s %s (%d→%d)" % [tr.t, who, tr.why, tr.from, tr.up_now]
			out.append(line)
			seen[("%s %s" % [who, tr.why]).to_lower()] = true
	for ev: Dictionary in _events:
		if out.size() >= 4:
			break
		var w := str(ev.words).strip_edges()
		var low := w.to_lower()
		var dup := false
		for k: String in seen:
			if k in low:
				dup = true
				break
		if dup:
			continue
		var line := "%ds · %s" % [int(ev.t), w]
		if not seen.has(low):
			seen[low] = true
			out.append(line)
	return out

func verdict(title: String, detail: String) -> void:
	_siege_panel.visible = false
	_captions.visible = false
	_parley_queue.clear()
	_parley_phase = "idle"
	_parley_anchor.visible = false
	exchange_clear()
	_verdict_title.text = title
	var g := get_parent()
	if is_instance_valid(_next) and _next.get_child_count() >= 4:
		var menu_btn := _next.get_child(3) as Button
		if menu_btn:
			var esc_menu: bool = (g != null and "war" in g and "realm" in g and g.war != null and not g.realm) or OS.has_feature("mobile")
			menu_btn.text = "Main menu (Esc)" if esc_menu else "Main menu"
	var turns := _turning_lines()
	_turning_body.text = "\n".join(turns)
	_turning_box.visible = not turns.is_empty()
	_verdict_detail.text = detail
	_verdict_detail.visible = detail.strip_edges() != ""
	_verdict_siege.text = _siege_note
	_verdict_siege.visible = _siege_note.strip_edges() != ""
	_siege_note = ""
	_summary_box.visible = false
	_verdict_card.visible = true
	_verdict_showing = true
	_verdict_alpha = 0.0
	_verdict_card.modulate.a = 0.0
	_verdict_card.offset_top = 54.0
