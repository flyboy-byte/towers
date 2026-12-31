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
var _threat_over: Control
var _watch_keys: KeyList
var _threat := {}
var _turn_words := ""
var _turn_until := -1.0
var _turn_at := Vector3.INF
var _turn_team := 0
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

var chronicle: Chronicle
var _war_end := false
signal after(what: String)

func rivalry(score: String, button: String) -> void:
	if chronicle:
		chronicle.rivalry(score, button)

func no_choice() -> void:
	_war_end = true
	if chronicle:
		chronicle.no_choice()

func _ready() -> void:
	_scrolls = Broadcast.new()      # who fights and how many still stand, in the look of the menus
	add_child(_scrolls)
	_threat_over = Control.new()
	_threat_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_threat_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threat_over.draw.connect(_draw_threat)
	add_child(_threat_over)
	_build_score_bar()
	_build_siege()
	_build_exchange()
	_build_captions()
	_build_parley_card()
	_build_hint()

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

	# Smoothly keep parley clear above any active captions, without rising past the top bar.
	var vp := get_viewport().get_visible_rect().size
	var captions_h := _captions.size.y if _captions.get_child_count() > 0 else 0.0
	var game := get_parent()
	var reins: Reins = game.reins if game else null
	var lift := reins.panel.size.y if reins and reins.visible and reins.panel else 0.0
	var max_w := minf(680.0, vp.x - 40.0)
	_captions.custom_minimum_size.x = max_w
	_parley_card.custom_minimum_size.x = minf(700.0, vp.x - 40.0)
	_parley_line.custom_minimum_size.x = minf(640.0, vp.x - 100.0)
	_captions.offset_bottom = CAPTION_BASE_BOTTOM - lift
	var raw_bottom := PARLEY_BASE_BOTTOM - lift if captions_h <= 1.0 else maxf(-210.0, CAPTION_BASE_BOTTOM - captions_h - 14.0) - lift
	var card_h := maxf(_parley_card.size.y, 120.0)
	var min_bottom := -(vp.y - 96.0 - card_h)
	var want_bottom := maxf(raw_bottom, minf(min_bottom, -40.0))
	_parley_bottom = lerpf(_parley_bottom, want_bottom, 1.0 - exp(-10.0 * dt))
	var slide := 0.0
	if _parley_phase == "in":
		slide = (1.0 - smoothstep(0.0, PARLEY_FADE_IN, _parley_t)) * 12.0
	elif _parley_phase == "out":
		slide = -smoothstep(0.0, PARLEY_FADE_OUT, _parley_t) * 6.0
	_parley_anchor.offset_bottom = _parley_bottom + slide

	# Update top-center news slip (turning point overrides live threat) and field threat marker.
	if game and "over" in game and not game.over:
		var now: float = game.battle_time()
		var min_y := (_siege_panel.offset_top + _siege_panel.size.y + 8.0) if _siege_panel.visible else 0.0
		if _turn_words != "" and now < _turn_until:
			_scrolls.news(_turn_words, "turn", min_y, _turn_team)
		elif not _threat.is_empty():
			_scrolls.news(str(_threat.get("text", "")), "threat", min_y)
		else:
			_scrolls.news("", "", 0.0)
		_threat_over.queue_redraw()
	else:
		_scrolls.news("", "", 0.0)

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
	var is_event := kind in ["event", "claim"]
	var accent := BRASS if kind == "event" else _team_accent(t)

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

	var game := get_parent()
	var most := 1 if game and game.reins != null else MAX_CAPTIONS      # who commands needs the field more than the talk
	while _captions.get_child_count() >= most:
		var oldest := _captions.get_child(0)
		for old in _captions.get_children():
			if not old.has_meta("claim"):      # shouts make way first: a claim is said once and has to be read
				oldest = old
				break
		_captions.remove_child(oldest)
		oldest.queue_free()
		for idx in range(_caption_items.size() - 1, -1, -1):
			if _caption_items[idx].node == oldest:
				_caption_items.remove_at(idx)

	_captions.add_child(panel)
	var hold := clampf(3.6 + float(words.length()) * 0.025, 3.8, 5.4)
	if kind == "claim":
		panel.set_meta("claim", true)
		hold = 7.0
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

# kind: "order" (a general to his own men), "parley" (one general to the other), "event" (something happened), "claim" (what a
# general foretold, and what came of it)
func say(team: int, who: String, words: String, kind: String) -> void:
	var on_way: Node = get_parent()
	if not WhatIf.clip.is_empty() or on_way and on_way.replay and on_way.replay.seeking(on_way):      # one moment has its own captions; what is run past is not heard
		return
	if kind == "parley":
		if _parley_queue.size() >= MAX_PARLEY_QUEUE:
			_parley_queue.pop_front()
		_parley_queue.append({"team": clampi(team, 0, 1), "who": who, "words": words})
		if _parley_phase == "idle":
			_start_next_parley()
		return
	var game := get_parent()
	if kind == "event" and game and game.reins != null:
		var lower := words.to_lower()
		# Do not duplicate alerts already shown by captain news and herald's top-center slip.
		if "taken in the flank" in lower or "charged in the flank" in lower or "cut off" in lower or "breaking!" in lower or "cut down!" in lower:
			return
	_spawn_caption(team, who, words, kind)

func set_threat(info: Dictionary) -> void:
	_threat = info

func say_turning_point(words: String, team: int, at: Vector3) -> void:
	var game := get_parent()
	_turn_words = words
	_turn_team = team
	_turn_at = at
	_turn_until = (float(game.battle_time()) if game else 0.0) + 7.5
	var min_y := (_siege_panel.offset_top + _siege_panel.size.y + 8.0) if _siege_panel.visible else 0.0
	_scrolls.news(words, "turn", min_y, team)

func _draw_threat() -> void:
	var game := get_parent()
	if game == null or game.over or game.reins == null or game.cam == null:
		return
	var cam: Camera3D = game.cam
	var vp := _threat_over.size
	if vp.x < 100.0 or vp.y < 100.0:
		return
	var now: float = game.battle_time()
	if _threat.is_empty() or (_turn_words != "" and now < _turn_until):
		return
	var from_3: Vector3 = _threat.get("from", Vector3.INF)
	var to_3: Vector3 = _threat.get("to", Vector3.INF)
	if from_3 == Vector3.INF or to_3 == Vector3.INF:
		return
	from_3.y = World.ground(from_3.x, from_3.z) + 0.35
	to_3.y = World.ground(to_3.x, to_3.z) + 0.35
	var pulse := 0.78 + 0.18 * sin(Time.get_ticks_msec() * 0.0055)
	var prio := int(_threat.get("prio", 3))
	var col := Color(0.98, 0.34, 0.18, pulse) if prio >= 5 else Color(0.96, 0.56, 0.16, pulse)
	var shadow := Color(0.05, 0.03, 0.02, 0.62 * pulse)
	var side_lbl := str(_threat.get("side", ""))
	var reins: Reins = game.reins
	var bottom_pad := (reins.panel.size.y + 18.0) if reins and reins.visible and reins.panel else 24.0
	var safe := Rect2(26.0, 96.0, vp.x - 52.0, maxf(120.0, vp.y - 96.0 - bottom_pad))

	# If the threatening enemy is off-screen, draw a clear edge arrow pointing toward them.
	if cam.is_position_behind(from_3) or not safe.has_point(cam.unproject_position(from_3)):
		var local := cam.global_transform.affine_inverse() * from_3
		var way := Vector2(local.x, absf(local.y) + local.z)
		if local.z < 0.0:
			way = cam.unproject_position(from_3) - safe.get_center()
		if way.length() < 0.01:
			way = Vector2.LEFT if side_lbl == "your left" else Vector2.RIGHT
		way = way.normalized()
		var half := safe.size * 0.5
		var edge := safe.get_center() + way * minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))
		edge = edge.clamp(safe.position + Vector2(36, 22), safe.end - Vector2(36, 22))
		var tip := edge + way * 12.0
		var wing := way.orthogonal() * 8.0
		_threat_over.draw_colored_polygon(PackedVector2Array([tip, tip - way * 16.0 + wing, tip - way * 16.0 - wing]), shadow)
		_threat_over.draw_colored_polygon(PackedVector2Array([tip - way * 1.0, tip - way * 14.0 + wing * 0.85, tip - way * 14.0 - wing * 0.85]), col)
		var tag := "Left" if side_lbl == "your left" else ("Right" if side_lbl == "your right" else ("Behind" if side_lbl == "behind" else "Threat"))
		var f := Look.font("body")
		var tw := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var tx := clampf(edge.x - tw * 0.5 - way.x * 28.0, safe.position.x + 8.0, safe.end.x - tw - 8.0)
		var ty := clampf(edge.y + 5.0 - way.y * 18.0, safe.position.y + 18.0, safe.end.y - 8.0)
		_threat_over.draw_rect(Rect2(tx - 6.0, ty - 14.0, tw + 12.0, 20.0), Color(0.08, 0.05, 0.03, 0.86))
		_threat_over.draw_string(f, Vector2(tx, ty), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		return

	# Both visible (or enemy visible): draw a subtle curving ground arrow stopping short of the fight.
	if cam.is_position_behind(to_3):
		return
	var span := to_3 - from_3
	span.y = 0.0
	if span.length() < 6.0:
		return
	var dir := span.normalized()
	var bow := dir.cross(Vector3.UP) * (1.4 if side_lbl == "your left" else (-1.4 if side_lbl == "your right" else 0.0))
	var pts := PackedVector2Array()
	for i in 15:
		var t := i / 14.0
		var p3 := from_3.lerp(to_3 - dir * 4.5, t) + bow * sin(t * PI)
		p3.y = World.ground(p3.x, p3.z) + 0.35
		if cam.is_position_behind(p3):
			return
		pts.append(cam.unproject_position(p3))
	# Shorten slightly in screen space so the arrowhead sits clearly in open ground before the company.
	var p_end := pts[14]
	var back := (pts[12] - p_end)
	if back.length() < 2.0:
		return
	back = back.normalized()
	var tip := p_end + back * 2.0
	pts[14] = tip + back * 8.0
	_threat_over.draw_polyline(pts, shadow, 7.0, true)
	_threat_over.draw_polyline(pts, col, 3.8, true)
	var head_w := back.orthogonal() * 9.0
	_threat_over.draw_colored_polygon(PackedVector2Array([tip - back * 5.0, tip + back * 13.0 + head_w, tip + back * 13.0 - head_w]), shadow)
	_threat_over.draw_colored_polygon(PackedVector2Array([tip - back * 3.0, tip + back * 11.5 + head_w * 0.85, tip + back * 11.5 - head_w * 0.85]), col)
	# Subtle ring at the enemy source so the eye catches WHO is coming immediately.
	var src := pts[0]
	_threat_over.draw_arc(src, 14.0 + sin(now * 4.0) * 2.0, 0.0, TAU, 24, shadow, 4.0, true)
	_threat_over.draw_arc(src, 14.0 + sin(now * 4.0) * 2.0, 0.0, TAU, 24, col, 2.0, true)

# every key and button that does something for one who only watches
func keys() -> void:
	if _watch_keys:
		return
	_watch_keys = KeyList.new([["Drag", "turn the view"], ["R-drag", "move it"], ["W A S D", "move it, or arrows"], ["Q  E", "turn it"], ["Wheel", "zoom"], ["C", "story camera"],
		[], ["Space", "pause"], ["1  2  3", "slow, normal, fast"], ["R", "fight again"], ["Esc", "leave"],
		[], ["Tab", "plans"], ["M", "more on plans"], ["G", "picture quality"], ["F9", "keep this moment"]], "Click to fold this away.")
	_watch_keys.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_watch_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_watch_keys.offset_bottom = -14
	_watch_keys.offset_left = 8
	add_child(_watch_keys)

func hint(words: String) -> void:
	if words == "" and _watch_keys:
		_watch_keys.queue_free()
		_watch_keys = null
	_hint_label.text = words
	_hint_panel.visible = words.strip_edges() != ""

func begin_chronicle(game: Node) -> void:
	chronicle = Chronicle.new()
	chronicle.record_opening(game)
	chronicle.hide()
	add_child(chronicle)

func set_summary(who: String, summary: String, waiting: bool = false) -> void:
	if chronicle:
		chronicle.set_summary(who, summary, waiting)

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

func verdict(game: Node, result: Dictionary) -> void:
	_threat = {}
	_turn_words = ""
	_turn_until = -1.0
	_threat_over.hide()
	_scrolls.news("", "", 0.0)
	_scrolls.hide()
	_siege_panel.hide()
	_captions.hide()
	_parley_queue.clear()
	_parley_phase = "idle"
	_parley_anchor.hide()
	exchange_clear()
	result["siege"] = _siege_note
	_siege_note = ""
	chronicle.after.connect(after.emit)
	if _war_end:
		chronicle.no_choice()
	chronicle.record_ending(game, result)
	if Aftermath.wanted(game):
		_field_first(game, result.dead, str(result.how))

# the field, and then the book
func _field_first(game: Fight, dead: Array, how: String) -> void:
	chronicle.hide()
	_scrolls.show()
	for old in _captions.get_children():      # what was said in the fight makes room for the last word
		_captions.remove_child(old)
		old.queue_free()
	_caption_items.clear()
	_parley_bottom = PARLEY_BASE_BOTTOM
	var field := Aftermath.new(game, game.winner, how, dead)
	add_child(field)
	move_child(field, 0)      # what dims the field leaves the words bright
	field.done.connect(func() -> void:
		_scrolls.hide()
		_parley_queue.clear()
		_parley_phase = "idle"
		_parley_anchor.hide()
		chronicle.show())
	chronicle.to_field.connect(func() -> void:
		chronicle.hide()
		_scrolls.show()
		field.again())
	chronicle.field_open(true)
