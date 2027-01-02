class_name Page extends RefCounted
# Small written things for the panels that lie over the field: a leaf of parchment, words, buttons and
# lists. Colours and type come from Look; the menus use its larger pieces, these take little room.

static func leaf(pad := 8) -> StyleBoxFlat:
	return Look.box(Look.col("sheet", 0.96), Look.col("frame_edge"), 1, 3, pad, 8)

static func tool(pad := 8) -> StyleBoxFlat:
	return Look.tool(pad)

static func words(what: String, size := 16, colour := "ink", kind := "body") -> Label:
	var l := Label.new()
	l.text = what
	l.add_theme_font_override("font", Look.font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Look.col(colour))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

static func high() -> int:
	return 40 if Look.touch() else 30

static func dress(b: Button, kind := "plate", size := 16) -> void:
	Look.dress(b, kind)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Look.font("title" if kind == "lead" else "body", 0 if kind == "lead" else 600))      # black letter is for headings: small, it cannot be read
	b.add_theme_font_size_override("font_size", size)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(state)
		s.shadow_size = 0
		s.content_margin_top = 2
		s.content_margin_bottom = 2
	if b.toggle_mode:
		var on := Look.box(Look.col("gold", 0.55), Look.col("mark"), 2, 2, 8)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)

static func button(what: String, then: Callable, wide := 0, hint := "", kind := "plate") -> Button:
	var b := Button.new()
	b.text = what
	b.tooltip_text = hint
	b.custom_minimum_size = Vector2(wide, high())
	dress(b, kind)
	b.pressed.connect(then)
	return b

static func pick(items: Array, then: Callable, hint := "", size := 16) -> OptionButton:
	var o := OptionButton.new()
	for i in items:
		o.add_item(str(i))
	o.tooltip_text = hint
	o.custom_minimum_size = Vector2(0, high())
	dress(o, "plate", size)
	o.add_theme_constant_override("modulate_arrow", 1)
	var list := o.get_popup()
	list.add_theme_stylebox_override("panel", Look.box(Look.col("sheet"), Look.col("frame_edge"), 1, 2, 6, 6))
	list.add_theme_stylebox_override("hover", Look.box(Look.col("gold", 0.35), Look.col("plate_edge"), 0, 2, 2))
	list.add_theme_font_override("font", Look.font("body"))
	list.add_theme_font_size_override("font_size", 17)
	for state: String in ["font_color", "font_hover_color"]:
		list.add_theme_color_override(state, Look.col("ink"))
	list.add_theme_color_override("font_disabled_color", Look.col("soft", 0.6))
	list.add_theme_color_override("font_separator_color", Look.col("mark"))
	if then.is_valid():
		o.item_selected.connect(then)
	return o

# a thin ribbon instead of a grey bar
static func slim(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 6
	bar.add_theme_stylebox_override("scroll", Look.box(Look.col("ink", 0.08), Color(0, 0, 0, 0), 0, 3, 0))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, Look.box(Look.col("plate_edge", 0.6 if state == "grabber" else 0.9), Color(0, 0, 0, 0), 0, 3, 0))
