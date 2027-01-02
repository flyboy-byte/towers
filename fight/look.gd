class_name Look
extends RefCounted
# The shared look of the menus: colours, type, pages, buttons, ornament, banners, movement and sound.
# Every screen takes all of these from here, by palette name. To change the look, change one line:
# `palette` below. "manuscript" is the owner's pick on trial; the others are the concept looks in
# docs/art/ui-concepts/, kept ready.

# ground: behind everything. frame/frame_edge: the outer case or book cover. sheet: what is written on.
# ink/soft: text on the sheet. title: headings. plate*: an ordinary button. lead*: the one main button.
# gold: ornament. red/blue: the two sides. mark: rubrics and seals. fonts: files in art/fonts for
# titles, text and asides. shape: "book" lays menus out as an open book with a table of contents,
# "forged" as iron plates and arches, "flat" as plain boxes.
const PALETTES := {
	"manuscript": {"ground": "1c120a", "frame": "3a2412", "frame_edge": "c99a2e", "sheet": "f0e0ba", "ink": "241509", "soft": "63492a", "title": "241509",
		"plate": "f6ead0", "plate_hover": "fff6df", "plate_edge": "7a5a2c", "plate_ink": "241509", "lead": "9c2016", "lead_hover": "b92b1e",
		"lead_edge": "c99a2e", "lead_ink": "f8e7c0", "gold": "c99a2e", "red": "a5281d", "blue": "2b4f8c", "green": "2f5d46", "mark": "9c2016",
		"fonts": ["grenze", "fell", "fell-italic"], "shape": "book", "paper": true},
	"gothic": {"ground": "0b0908", "frame": "0f0d0c", "frame_edge": "b8933f", "sheet": "17100f", "ink": "eee4cd", "soft": "b3a58c", "title": "e9d9a8",
		"plate": "322e2c", "plate_hover": "45403c", "plate_edge": "6d6153", "plate_ink": "eee4cd", "lead": "8d201a", "lead_hover": "ab2c23",
		"lead_edge": "d9b861", "lead_ink": "f8ead0", "gold": "d9b861", "red": "b4322a", "blue": "3d6ab0", "green": "4d7a54", "mark": "e0ab55",
		"fonts": ["grenze", "barlow", "barlow"], "shape": "forged", "paper": false},
	"cartography": {"ground": "1d150c", "frame": "2b1a0d", "frame_edge": "4a3216", "sheet": "ead7a6", "ink": "2a1a0c", "soft": "5d4525", "title": "5c1d16",
		"plate": "f6eac9", "plate_hover": "fdf4da", "plate_edge": "4a3216", "plate_ink": "2a1a0c", "lead": "5c1d16", "lead_hover": "772a20",
		"lead_edge": "c9a24f", "lead_ink": "f6e6bd", "gold": "c9a24f", "red": "9e2b25", "blue": "24467a", "green": "4d5a32", "mark": "8c2418",
		"fonts": ["cinzel", "garamond", "garamond-italic"], "shape": "flat", "paper": true},
	"cinematic": {"ground": "05070a", "frame": "05070a", "frame_edge": "3a3d42", "sheet": "0b0e13", "ink": "f4f2ee", "soft": "a8aaad", "title": "f4f2ee",
		"plate": "141820", "plate_hover": "232935", "plate_edge": "3a3f4a", "plate_ink": "f4f2ee", "lead": "f4f2ee", "lead_hover": "ffffff",
		"lead_edge": "e5b861", "lead_ink": "0b0e13", "gold": "e5b861", "red": "ff6f5e", "blue": "6fa1ff", "green": "7a9a7a", "mark": "e5b861",
		"fonts": ["barlow", "barlow", "garamond-italic"], "shape": "flat", "paper": false},
	"antiquarian": {"ground": "2a251c", "frame": "302c23", "frame_edge": "302c23", "sheet": "f3e8d2", "ink": "302c23", "soft": "655c4a", "title": "302c23",
		"plate": "f3e8d2", "plate_hover": "e0c895", "plate_edge": "302c23", "plate_ink": "302c23", "lead": "e0a93a", "lead_hover": "efbc4f",
		"lead_edge": "302c23", "lead_ink": "302c23", "gold": "e0c895", "red": "7d261c", "blue": "24406b", "green": "4d5a32", "mark": "7d381f",
		"fonts": ["garamond", "garamond", "garamond-italic"], "shape": "flat", "paper": true},
}

# type sizes on a desktop; size() adjusts them for a narrow or short screen
const SIZES := {"display": 84, "title": 40, "head": 26, "body": 19, "small": 17}
const GAP := {"tight": 4, "gap": 8, "wide": 16, "pad": 24}

static var palette := "manuscript"
static var _fonts := {}
static var _sounds := {}
static var _grain: ImageTexture

static func col(name: String, alpha := 1.0) -> Color:
	var c := Color.html(PALETTES[palette][name])
	c.a = alpha
	return c

static func shape() -> String:
	return PALETTES[palette].shape

# ---------------------------------------------------------------- screens of different shapes
static func touch() -> bool:
	return OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()

# one page, not two: a phone, or a window too small to hold a spread
static func compact(of: Vector2) -> bool:
	return touch() or of.x < 1000.0 or of.y < 640.0 or of.x < of.y

static func size(kind: String, of := Vector2(1600, 900)) -> int:
	var n: int = SIZES[kind]
	if kind == "display" and compact(of):
		return 56
	return n

static func tall() -> int:        # the height of a main choice
	return 62 if touch() else 58

# ---------------------------------------------------------------- type
# kind: "title" (inscriptions), "body", "italic"
static func font(kind: String, weight := 0) -> Font:
	var file: String = PALETTES[palette].fonts[["title", "body", "italic"].find(kind)]
	var w: int = weight if weight > 0 else (600 if kind == "title" else 500)
	var key := "%s%d" % [file, w]
	if _fonts.has(key):
		return _fonts[key]
	var bytes := FileAccess.get_file_as_bytes("res://art/fonts/%s.ttf" % file)
	var out: Font = ThemeDB.fallback_font
	if not bytes.is_empty():
		var base := FontFile.new()
		base.data = bytes
		base.fallbacks = [ThemeDB.fallback_font]
		var v := FontVariation.new()
		v.base_font = base
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
		out = v
	_fonts[key] = out
	return out

static func label(words: String, kind := "body", colour := "ink", of := Vector2(1600, 900)) -> Label:
	var l := Label.new()
	l.text = words
	var titled := kind in ["display", "title", "head"]
	l.add_theme_font_override("font", font("title", 700 if kind == "display" else 600) if titled else font("italic" if kind == "small" else "body"))
	l.add_theme_font_size_override("font_size", size(kind, of))
	l.add_theme_color_override("font_color", col(colour))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind == "display":      # a gilt edge under the great letters
		l.add_theme_color_override("font_shadow_color", col("gold", 0.9))
		l.add_theme_constant_override("shadow_offset_x", 3)
		l.add_theme_constant_override("shadow_offset_y", 3)
	return l

# ---------------------------------------------------------------- panels and pages
static func box(fill: Color, edge: Color, width := 1, radius := 3, pad := 8, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow / 3.0)
	return s

# Dark wood for fight tools: a little see-through over the field, one radius, one gold edge.
static func tool(pad := 8) -> StyleBoxFlat:
	return box(col("frame", 0.88), col("frame_edge", 0.65), 1, 3, pad, 4)

# "frame": the dark case. "sheet": the written surface, with a paper grain. "plate": a small card.
static func panel(kind := "sheet") -> PanelContainer:
	var p := PanelContainer.new()
	match kind:
		"frame":
			p.add_theme_stylebox_override("panel", box(col("frame", 0.97), col("frame_edge"), 2, 6, 9, 24))
		"plate":
			p.add_theme_stylebox_override("panel", box(col("plate"), col("plate_edge"), 1, 2, GAP.wide, 4))
		_:
			p.add_theme_stylebox_override("panel", box(col("sheet"), col("frame_edge", 0.55), 1, 2, 0))
			if PALETTES[palette].paper:
				var grain := TextureRect.new()
				grain.texture = _paper()
				grain.stretch_mode = TextureRect.STRETCH_TILE
				grain.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
				p.add_child(grain)
	return p

# What a menu is laid out on: {"root": the whole thing, "left": the facing page or null, "right": the
# page to write on}. Two pages only in the book look and only where there is room.
static func spread(two: bool) -> Dictionary:
	var root := panel("frame")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	root.add_child(row)
	var book := shape() == "book"
	var pages: Array = []
	var count := 2 if two and book else 1
	for i in count:
		var leaf := panel("sheet")
		leaf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", GAP.gap)
		var side := 46 if book else GAP.pad
		leaf.add_child(margin(inner, side, 18))
		if book:
			var outer_right := i == 1
			var gutter := count == 2
			leaf.draw.connect(func() -> void: _leaf_art(leaf, outer_right, gutter))
		row.add_child(leaf)
		pages.append(inner)
	return {"root": root, "left": pages[0] if count == 2 else null, "right": pages[count - 1]}

# a vine down the outer margin and the shadow of the binding down the inner one
static func _leaf_art(leaf: Control, right: bool, gutter: bool) -> void:
	var w := leaf.size.x
	var h := leaf.size.y
	if gutter:
		var edge := 0.0 if right else w
		var toward := 1.0 if right else -1.0
		for i in 14:
			leaf.draw_rect(Rect2(edge + toward * i * 3.0 - (0.0 if right else 3.0), 0, 3.0, h), Color(0.36, 0.22, 0.07, 0.22 * pow(1.0 - i / 14.0, 2.0)))
	var x := w - 22.0 if right else 22.0
	var stem := PackedVector2Array()
	var y := 12.0
	while y <= h - 12.0:
		stem.append(Vector2(x + sin(y / 40.0) * 5.0, y))
		y += 6.0
	if stem.size() < 2:
		return
	leaf.draw_polyline(stem, col("green"), 2.0, true)
	var n := 0
	y = 30.0
	while y < h - 34.0:
		var d := 1.0 if n % 2 == 0 else -1.0
		var at := Vector2(x + sin(y / 40.0) * 5.0, y)
		leaf.draw_arc(at + Vector2(d * 6, 10), 7.0, -PI / 2 if d > 0 else PI * 1.5, PI * 0.9 if d > 0 else 0.1, 14, col("green"), 1.4, true)
		leaf.draw_circle(at + Vector2(d * 11, 17), 3.4, col("red") if n % 3 != 2 else col("gold"))
		var from := at + Vector2(0, 30)
		var along := Vector2(-d * 14, 9)
		var aside := along.orthogonal() * 0.36
		var almond := PackedVector2Array()
		for i in 9:
			var t := i / 8.0
			almond.append(from + along * t + aside * sin(t * PI))
		for i in range(7, 0, -1):
			var t := i / 8.0
			almond.append(from + along * t - aside * sin(t * PI))
		leaf.draw_colored_polygon(almond, col("blue"))
		y += 52.0
		n += 1

# blotches of old paper, made once, see-through so that any sheet colour shows
static func _paper() -> ImageTexture:
	if _grain:
		return _grain
	var noise := FastNoiseLite.new()
	noise.seed = 1066
	noise.frequency = 0.018
	noise.fractal_octaves = 4
	var src := noise.get_seamless_image(256, 256)
	var out := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v := src.get_pixel(x, y).r
			out.set_pixel(x, y, Color(0.36, 0.22, 0.06, clampf((0.55 - v) * 0.22, 0.0, 0.08)))
	_grain = ImageTexture.create_from_image(out)
	return _grain

static func margin(around: Control, sides := 24, top := 16) -> MarginContainer:
	var m := MarginContainer.new()
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, sides)
	for side: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, top)
	m.add_child(around)
	return m

# ---------------------------------------------------------------- buttons
static func dress(b: Button, kind := "plate") -> void:
	var fill := "lead" if kind == "lead" else "plate"
	var edge := col("lead_edge" if kind == "lead" else "plate_edge")
	var ink := col("lead_ink" if kind == "lead" else "plate_ink")
	var width := 3 if kind == "lead" else 1
	b.add_theme_stylebox_override("normal", box(col(fill), edge, width, 2, 8, 3))
	b.add_theme_stylebox_override("hover", box(col(fill + "_hover"), edge, maxi(width, 2), 2, 8, 6))
	b.add_theme_stylebox_override("pressed", box(col(fill + "_hover").darkened(0.12), col("gold"), 2, 2, 8, 1))
	b.add_theme_stylebox_override("disabled", box(col(fill, 0.45), col("plate_edge", 0.35), 1, 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.45))

static func button(words: String, what: Callable, kind := "plate", wide := 0) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(wide, 44 if touch() else 36)
	b.add_theme_font_override("font", font("title"))
	b.add_theme_font_size_override("font_size", SIZES.body)
	dress(b, kind)
	feel(b, "back" if kind == "back" else "press")
	b.pressed.connect(what)
	return b

# a main choice as a plate: a name and one line saying what happens
static func choice(words: String, under: String, what: Callable, kind := "plate") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, tall())
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if shape() == "forged":
		_forge(b, kind == "lead")
	else:
		dress(b, kind)
	var lines := VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lines)
	var name := label(words, "head", "lead_ink" if kind == "lead" else "plate_ink")
	name.clip_text = true
	lines.add_child(name)
	if under != "":
		var more := label(under, "small", "lead_ink" if kind == "lead" else "soft")
		more.clip_text = true
		lines.add_child(more)
		b.tooltip_text = under
	feel(b)
	b.pressed.connect(what)
	return b

# a line of a table of contents: coloured initial, the name, leader dots, a numeral, a note beneath
static func entry(words: String, under: String, number: int, what: Callable, lead := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, tall())
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = under
	var rest := box(col("red", 0.11), col("gold"), 2, 3, 0) if lead else box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 3, 0)
	b.add_theme_stylebox_override("normal", rest)
	b.add_theme_stylebox_override("hover", box(col("gold", 0.28), col("plate_edge"), 2 if lead else 1, 3, 0))
	b.add_theme_stylebox_override("pressed", box(col("gold", 0.45), col("mark"), 2, 3, 0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		var w := b.size.x
		var left := 9.0
		var base := 33.0 if under != "" else b.size.y / 2.0 + 10.0
		var initial := words.substr(0, 1)
		var capital := font("title", 700)
		b.draw_string(capital, Vector2(left, base), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, col("red" if number % 2 == 1 else "blue"))
		var x := left + capital.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 1.0
		var text := font("body")
		var tail := words.substr(1)
		b.draw_string(text, Vector2(x, base), tail, HORIZONTAL_ALIGNMENT_LEFT, w - x - 40.0, 26, col("ink"))
		x += text.get_string_size(tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 9.0
		var numeral: String = ["i", "ii", "iii", "iv", "v", "vi", "vii", "viii"][clampi(number - 1, 0, 7)]
		var wide := text.get_string_size(numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		while x < w - wide - 18.0:
			b.draw_circle(Vector2(x, base - 3.0), 1.2, col("plate_edge", 0.8))
			x += 7.0
		b.draw_string(font("italic"), Vector2(w - wide - 9.0, base), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, col("soft"))
		if under != "":
			b.draw_string(font("italic"), Vector2(left + 28.0, base + 19.0), under, HORIZONTAL_ALIGNMENT_LEFT, w - left - 36.0, 17, col("soft")))
	feel(b)
	b.pressed.connect(what)
	return b

# an iron plate with pointed ends and a rivet in each, drawn under the button's words
static func _forge(b: Button, lead: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		var w := b.size.x
		var h := b.size.y
		var tip := 18.0 if w > 300.0 else 11.0
		var fill := "lead" if lead else "plate"
		var over := b.is_hovered()
		var c := col(fill + "_hover") if over else col(fill)
		if b.get_draw_mode() == BaseButton.DRAW_PRESSED:
			c = c.darkened(0.2)
		var plate := PackedVector2Array([Vector2(tip, 0), Vector2(w - tip, 0), Vector2(w, h / 2), Vector2(w - tip, h), Vector2(tip, h), Vector2(0, h / 2)])
		b.draw_polygon(plate, PackedColorArray([c.lightened(0.1), c.lightened(0.1), c.darkened(0.3), c.darkened(0.45), c.darkened(0.45), c.darkened(0.3)]))
		plate.append(plate[0])
		b.draw_polyline(plate, col("gold") if over or lead else col("plate_edge"), 2.0 if over else 1.2, true)
		for x: float in [tip + 4.0, w - tip - 4.0]:
			b.draw_circle(Vector2(x, h / 2), 3.6, Color(0, 0, 0, 0.5))
			b.draw_circle(Vector2(x - 0.6, h / 2 - 0.6), 2.8, Color.html("9d9182")))
	for moved: Signal in [b.mouse_entered, b.mouse_exited, b.button_down, b.button_up]:
		moved.connect(b.queue_redraw)

static func options(items: Array, what: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(0, 44 if touch() else 34)
	o.add_theme_font_override("font", font("body", 600))
	o.add_theme_font_size_override("font_size", SIZES.small)
	for i in items:
		o.add_item(str(i))
	dress(o)
	o.clip_text = true
	feel(o)
	if what.is_valid():
		o.item_selected.connect(what)
	return o

# what a screen's root needs so that menus, pop-up lists and tips match
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = SIZES.body
	t.set_stylebox("panel", "PopupMenu", box(col("plate"), col("plate_edge"), 2, 2, 6, 8))
	t.set_stylebox("hover", "PopupMenu", box(col("gold", 0.45), col("plate_edge", 0.0), 0, 2, 2))
	for state: String in ["font_color", "font_hover_color"]:
		t.set_color(state, "PopupMenu", col("plate_ink"))
	t.set_constant("v_separation", "PopupMenu", 18 if touch() else 8)
	t.set_stylebox("panel", "TooltipPanel", box(col("frame"), col("frame_edge"), 1, 2, 8))
	t.set_color("font_color", "TooltipLabel", Color(0.95, 0.9, 0.76))
	return t

# ---------------------------------------------------------------- ornament
static func divider(colour := "plate_edge") -> Control:
	var d := Control.new()
	d.custom_minimum_size = Vector2(0, 12)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.draw.connect(func() -> void:
		var y := d.size.y / 2.0
		var mid := d.size.x / 2.0
		var c := col(colour, 0.8)
		d.draw_line(Vector2(0, y), Vector2(mid - 14, y), c, 1.0, true)
		d.draw_line(Vector2(mid + 14, y), Vector2(d.size.x, y), c, 1.0, true)
		d.draw_colored_polygon(PackedVector2Array([Vector2(mid, y - 5), Vector2(mid + 7, y), Vector2(mid, y + 5), Vector2(mid - 7, y)]), col("mark"))
		for side: float in [-12.0, 12.0]:
			d.draw_circle(Vector2(mid + side, y), 2.0, c))
	return d

# a wax seal pressed with a letter or two
static func seal(mark: String, across := 48) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(across, across)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.draw.connect(func() -> void:
		var r := minf(s.size.x, s.size.y) / 2.0
		var mid := s.size / 2.0
		var rim := PackedVector2Array()
		for i in 36:
			var a := i * TAU / 36.0
			rim.append(mid + Vector2.from_angle(a) * r * (0.92 + 0.05 * sin(i * 2.3) + 0.03 * sin(i * 5.1)))
		s.draw_colored_polygon(rim, col("red"))
		s.draw_arc(mid, r * 0.66, 0.0, TAU, 40, Color(0, 0, 0, 0.35), r * 0.08, true)
		s.draw_arc(mid - Vector2(0.6, 0.6), r * 0.66, 0.0, TAU, 40, Color(1, 1, 1, 0.22), 1.0, true)
		var f := font("title", 700)
		var px := int(r * (0.9 if mark.length() < 2 else 0.68))
		var w := f.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		s.draw_string(f, Vector2(mid.x - w / 2.0, mid.y + px * 0.34), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.html("f4d8c6")))
	return s

# a general's arms, made from the name: the same name always bears the same shield
static func banner(who: String, wide := 56) -> Banner:
	var b := Banner.new()
	b.custom_minimum_size = Vector2(wide, wide * 1.2)
	b.who = who
	return b

class Banner extends Control:
	const COLOURS := ["9e2b25", "24467a", "2f5d38", "262220", "5b2d63"]
	const METALS := ["d6a53a", "e4e2da"]
	const OUTLINE := Color(0.11, 0.08, 0.05)

	var who := "":
		set(v):
			who = v
			queue_redraw()
	var field := -1      # in a match-up each side keeps its own colour: an index into COLOURS

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var w := minf(size.x, size.y / 1.2)
		Banner.paint(self, who, Vector2((size.x - w) / 2.0, (size.y - w * 1.2) / 2.0), w, field)

	# who keeps one shield under whatever name: the name shown -> the key the shield is made from
	const PLAYERS := {"Me": "me", "You": "me", "GPT Sol": "sol", "Claude Sonnet": "sonnet", "Claude Opus": "opus"}
	static var keys := {}

	# the arms as numbers
	static func arms(name: String) -> Dictionary:
		var rng := RandomNumberGenerator.new()
		rng.seed = str(keys.get(name, PLAYERS.get(name, name))).hash()
		var first := rng.randi() % COLOURS.size()
		return {"field": first, "other": (first + 1 + rng.randi() % (COLOURS.size() - 1)) % COLOURS.size(),
			"metal": rng.randi() % METALS.size(), "division": rng.randi() % 5, "charge": rng.randi() % 6}

	# draw the shield of `name`, `w` wide, onto anything; `field` picks a colour of COLOURS instead
	static func paint(on: CanvasItem, name: String, at: Vector2, w: float, field := -1) -> void:
		var a := arms(name)
		var u := w / 100.0
		var shield := PackedVector2Array()
		for p: Vector2 in [Vector2(2, 2), Vector2(98, 2), Vector2(98, 54), Vector2(94, 72), Vector2(83, 90), Vector2(68, 104),
				Vector2(50, 117), Vector2(32, 104), Vector2(17, 90), Vector2(6, 72), Vector2(2, 54)]:
			shield.append(at + p * u)
		var metal := Color.html(METALS[a.metal])
		on.draw_colored_polygon(shield, Color.html(COLOURS[a.field if field < 0 else field]))
		var charges: Array[Vector3] = []      # where each goes and how large, in shield units
		match int(a.division):
			0:      # per chevron
				_part(on, shield, at, u, [Vector2(-5, 96), Vector2(50, 56), Vector2(105, 96), Vector2(105, 130), Vector2(-5, 130)], metal)
				charges = [Vector3(50, 32, 1.1)]
			1:      # a bend between two
				_part(on, shield, at, u, [Vector2(-8, 4), Vector2(16, -10), Vector2(112, 98), Vector2(88, 116)], metal)
				charges = [Vector3(71, 30, 0.75), Vector3(31, 79, 0.75)]
			2:      # a chief
				_part(on, shield, at, u, [Vector2(-5, -5), Vector2(105, -5), Vector2(105, 34), Vector2(-5, 34)], metal)
				charges = [Vector3(50, 70, 1.3)]
			3:      # per pale
				_part(on, shield, at, u, [Vector2(50, -5), Vector2(105, -5), Vector2(105, 130), Vector2(50, 130)], Color.html(COLOURS[a.other]))
				charges = [Vector3(50, 52, 1.5)]
			_:      # a fess
				_part(on, shield, at, u, [Vector2(-5, 44), Vector2(105, 44), Vector2(105, 68), Vector2(-5, 68)], metal)
				charges = [Vector3(30, 24, 0.7), Vector3(70, 24, 0.7), Vector3(50, 90, 0.75)]
		for c in charges:
			_charge(on, int(a.charge), at + Vector2(c.x, c.y) * u, c.z * u, metal)
		var rim := shield.duplicate()
		rim.append(shield[0])
		on.draw_polyline(rim, Look.col("frame"), maxf(1.5, 4.0 * u), true)

	static func _part(on: CanvasItem, shield: PackedVector2Array, at: Vector2, u: float, region: Array, colour: Color) -> void:
		var cut := PackedVector2Array()
		for p: Vector2 in region:
			cut.append(at + p * u)
		for piece in Geometry2D.intersect_polygons(shield, cut):
			on.draw_colored_polygon(piece, colour)

	static func _shape(on: CanvasItem, points: Array, mid: Vector2, s: float, colour: Color) -> void:
		var out := PackedVector2Array()
		for p: Vector2 in points:
			out.append(mid + p * s)
		on.draw_colored_polygon(out, colour)
		out.append(out[0])
		on.draw_polyline(out, OUTLINE, 1.0, true)

	# tower, star, crescent, cross, sword, lozenge
	static func _charge(on: CanvasItem, kind: int, mid: Vector2, s: float, metal: Color) -> void:
		match kind:
			0:
				_shape(on, [Vector2(-17, 22), Vector2(-17, -6), Vector2(-21, -6), Vector2(-21, -22), Vector2(-13, -22), Vector2(-13, -16), Vector2(-6, -16),
					Vector2(-6, -22), Vector2(6, -22), Vector2(6, -16), Vector2(13, -16), Vector2(13, -22), Vector2(21, -22), Vector2(21, -6), Vector2(17, -6), Vector2(17, 22)], mid, s, metal)
				_shape(on, [Vector2(-6, 22), Vector2(-6, 9), Vector2(0, 3), Vector2(6, 9), Vector2(6, 22)], mid, s, OUTLINE)
			1:
				var pts := []
				for i in 10:
					pts.append(Vector2.from_angle(-PI / 2 + i * PI / 5) * (20.0 if i % 2 == 0 else 8.5))
				_shape(on, pts, mid, s, metal)
			2:
				var moon := []
				for i in 13:
					moon.append(Vector2.from_angle(PI * i / 12.0) * 20.0 + Vector2(0, -4))
				for i in range(1, 12):
					var t := PI * (12 - i) / 12.0
					moon.append(Vector2(cos(t) * 20.0, sin(t) * 9.0 - 4.0))
				_shape(on, moon, mid, s, metal)
			3:
				_shape(on, [Vector2(-6, -21), Vector2(6, -21), Vector2(6, -6), Vector2(19, -6), Vector2(19, 6), Vector2(6, 6), Vector2(6, 23),
					Vector2(-6, 23), Vector2(-6, 6), Vector2(-19, 6), Vector2(-19, -6), Vector2(-6, -6)], mid, s, metal)
			4:
				_shape(on, [Vector2(0, -26), Vector2(4.5, -19), Vector2(4.5, 8), Vector2(13, 8), Vector2(13, 14), Vector2(3, 14), Vector2(3, 22),
					Vector2(0, 26), Vector2(-3, 22), Vector2(-3, 14), Vector2(-13, 14), Vector2(-13, 8), Vector2(-4.5, 8), Vector2(-4.5, -19)], mid, s, metal)
			_:
				_shape(on, [Vector2(0, -23), Vector2(15, 0), Vector2(0, 23), Vector2(-15, 0)], mid, s, metal)

# ---------------------------------------------------------------- how things move and sound
# a button rises a little under the pointer and gives when pressed
static func feel(b: BaseButton, sound := "press") -> void:
	var grow := func(to: float) -> void:
		if not b.is_inside_tree():
			return
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2.ONE * to, 0.09).set_trans(Tween.TRANS_QUAD)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			grow.call(1.015)
			if not touch():
				cue("hover", b))
	b.mouse_exited.connect(func() -> void: grow.call(1.0))
	b.button_down.connect(func() -> void: grow.call(0.985))
	b.button_up.connect(func() -> void: grow.call(1.0))
	b.pressed.connect(func() -> void: cue(sound, b))

# the screen transition: the pieces come up one after another
static func enter(parts: Array) -> void:
	var i := 0
	for part in parts:
		var c := part as Control
		if c == null or not c.is_inside_tree():
			continue
		c.modulate.a = 0.0
		var t := c.create_tween()
		t.tween_interval(i * 0.025)
		t.tween_property(c, "modulate:a", 1.0, 0.16)
		i += 1

# named sound cues, baked by the battle's own sound maker: "hover", "press", "back", "march"
static func cue(name: String, from: Node) -> void:
	if not from.is_inside_tree() or DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	if not _sounds.has(name):
		var maker := Sound.new()
		match name:
			"hover":
				_sounds[name] = [maker._bake_clang(1250.0, 0.85), -30.0]
			"back":
				_sounds[name] = [maker._bake_clang(430.0, 0.9), -17.0]
			"march":
				_sounds[name] = [maker._bake_horn(123.5), -13.0]
			_:
				_sounds[name] = [maker._bake_clang(620.0, 0.7), -15.0]
		maker.free()
	var player := AudioStreamPlayer.new()
	player.stream = _sounds[name][0]
	player.volume_db = _sounds[name][1]
	player.finished.connect(player.queue_free)
	# on the window, not the screen: a horn goes on while the battle's scene loads
	from.get_tree().root.add_child(player)
	player.play()
