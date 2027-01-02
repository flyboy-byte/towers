class_name CompanyCard extends Button
# One company on the battle panel: who they are, how many, how they feel and what they are doing right now.
# Everything is drawn, so that a card never changes size while he is aiming for it.

const SIZE := Vector2(100, 66)
const COLUMN := Vector2(228, 36)      # left-hand list: number, kind, how many, name, what they do
const WORDS := {"fighting": Color(1.0, 0.62, 0.36), "running": Color(1.0, 0.36, 0.3), "held": Color(1.0, 0.36, 0.3), "gone": Color(0.55, 0.50, 0.44)}

const AWAY := Color(0.45, 0.68, 0.92)

var name_is := ""       # as he would say it
var at := 0             # its number key, 0 for none
var kind := ""          # what most of them are; "" for the whole army
var men := 0
var began := 0
var heart := 1.0
var breath := -1.0      # none for the whole army
var doing := ""
var alarm := false
var own_job := false
var raw := ""           # its name in the battle; "" for everyone
var join := Callable()  # (who, into): one card was let go on another
var can_join := false   # its men can answer
var ticking := false     # joining: a click ticks the card
var ticked := false
var compact := false    # standing in the left column
var gone := false       # lost: the slot stays, greyed, so the column never jumps
var _aimed := false     # another card is held over this one
var _was := []
var _font := ThemeDB.fallback_font

func _init(then: Callable) -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	toggle_mode = true
	for look: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	pressed.connect(then)

# Dragging one card onto another makes the two one company: quick when it is meant, and no slip of a click does it.
func _get_drag_data(_at: Vector2) -> Variant:
	if raw == "" or not can_join or Look.touch():
		return null
	var ghost := Label.new()
	ghost.text = "%s join…" % name_is
	ghost.add_theme_font_size_override("font_size", 13)
	ghost.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT)
	ghost.add_theme_constant_override("outline_size", 5)
	ghost.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	ghost.position = Vector2(-60, -78)      # above the cards, not over them
	var holder := Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	return {"company": raw}

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	_aimed = typeof(data) == TYPE_DICTIONARY and raw != "" and can_join and data.get("company", raw) != raw
	return _aimed

func _drop_data(_at: Vector2, data: Variant) -> void:
	_aimed = false
	join.call(str(data.company), raw)

func fit_column() -> void:
	compact = true
	custom_minimum_size = Vector2(COLUMN.x, COLUMN.y if at > 0 or name_is != "Everyone" else 26.0)      # Everyone has no second line
	_font = ThemeDB.fallback_font      # the plain face of the old cards, readable at a glance

# draws again only when something on it is different
func show_it() -> void:
	if _aimed and (not get_viewport().gui_is_dragging() or not is_hovered() and not get_global_rect().has_point(get_global_mouse_position())):
		_aimed = false
	var now := [_aimed, ticking, ticked, compact, gone, name_is, at, kind, men, roundi(heart * 20.0), roundi(breath * 20.0), doing, alarm, own_job, button_pressed]
	if now != _was:
		_was = now
		queue_redraw()

func _draw() -> void:
	if compact:
		_draw_column()
		return
	var box := Rect2(Vector2.ZERO, size)
	var face := StyleBoxFlat.new()
	face.set_corner_radius_all(5)
	face.bg_color = Color(0.40, 0.29, 0.13, 0.98) if button_pressed else (Color(0.27, 0.21, 0.14, 0.98) if is_hovered() else Color(0.17, 0.135, 0.10, 0.96))
	face.border_color = Color(1.0, 0.38, 0.22) if alarm else (Lobby.GOLD_BRIGHT if button_pressed else Color(Lobby.GOLD, 0.28))
	face.set_border_width_all(2 if button_pressed or alarm else 1)
	if _aimed or ticking:
		face.border_color = Lobby.STATUS_AI
		face.set_border_width_all(3 if _aimed or ticked else 1)
	if ticked:
		face.bg_color = Color(0.12, 0.24, 0.33, 0.98)
	if own_job and not (_aimed or ticking or alarm):      # sent off: another colour, so nobody takes it for the main body
		face.border_color = AWAY
		face.bg_color = face.bg_color.lerp(Color(0.10, 0.17, 0.24), 0.6)
	draw_style_box(face, box)
	var ink := Lobby.GOLD_BRIGHT if button_pressed else Lobby.INK
	badge(self, kind, Vector2(18, 20), ink)
	var many := str(men)
	draw_string(_font, Vector2(36, 27), many, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	if ticking:
		var tick := Rect2(size.x - 20, 6, 13, 13)
		draw_rect(tick, Lobby.STATUS_AI, ticked, -1.0 if ticked else 1.5)
		if ticked:
			draw_polyline(PackedVector2Array([tick.position + Vector2(3, 7), tick.position + Vector2(5.5, 10), tick.position + Vector2(10.5, 3.5)]), Color(0.05, 0.08, 0.1), 2.0, true)
	elif at > 0 and at <= 9 and not Look.touch():
		draw_string(_font, Vector2(size.x - 22, 14), "[%d]" % at, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(Lobby.INK_MUTED, 0.8))
	var big := 12
	while big > 9 and _font.get_string_size(name_is, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > size.x - 14.0:
		big -= 1
	draw_string(_font, Vector2(8, 43), name_is, HORIZONTAL_ALIGNMENT_LEFT, size.x - 14, big, ink)
	if doing != "":
		draw_string(_font, Vector2(8, 56), "JOIN" if _aimed else doing + (" · sent off" if own_job else ""), HORIZONTAL_ALIGNMENT_LEFT, size.x - 14, 10, Lobby.STATUS_AI if _aimed else WORDS.get(doing, Lobby.INK_MUTED))
	# heart: how long the bar is and what colour
	var long := size.x - 16.0
	draw_rect(Rect2(8, size.y - 7.5, long, 2.5), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(8, size.y - 7.5, long * clampf(heart, 0.0, 1.0), 2.5), Color(0.50, 0.85, 0.45) if heart > 0.6 else (Color(0.95, 0.72, 0.25) if heart > 0.42 else Color(1.0, 0.35, 0.3)))
	if breath >= 0.0:
		draw_rect(Rect2(8, size.y - 4.0, long, 2), Color(1, 1, 1, 0.10))
		draw_rect(Rect2(8, size.y - 4.0, long * clampf(breath, 0.0, 1.0), 2), Color(0.42, 0.68, 0.92))

func _draw_column() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var face := StyleBoxFlat.new()
	face.set_corner_radius_all(4)
	face.bg_color = Color(0.40, 0.29, 0.13, 0.98) if button_pressed else (Color(0.27, 0.21, 0.14, 0.98) if is_hovered() else Color(0.17, 0.135, 0.10, 0.96))
	face.border_color = Color(1.0, 0.38, 0.22) if alarm else (Lobby.GOLD_BRIGHT if button_pressed else Color(Lobby.GOLD, 0.28))
	face.set_border_width_all(2 if button_pressed or alarm else 1)
	if _aimed or ticking:
		face.border_color = Lobby.STATUS_AI
		face.set_border_width_all(3 if _aimed or ticked else 1)
	if ticked:
		face.bg_color = Color(0.12, 0.24, 0.33, 0.98)
	if own_job and not (_aimed or ticking or alarm):
		face.border_color = AWAY
		face.bg_color = face.bg_color.lerp(Color(0.10, 0.17, 0.24), 0.6)
	if gone:
		face.bg_color = Color(0.10, 0.09, 0.08, 0.88)
		face.border_color = Color(Lobby.GOLD, 0.16)
	draw_style_box(face, box)
	var ink := Color(Lobby.INK_MUTED, 0.55) if gone else (Lobby.GOLD_BRIGHT if button_pressed else Lobby.INK)
	if at > 0:
		draw_string(_font, Vector2(4, 15), "[%d]" % at, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Lobby.INK_MUTED, 0.5) if gone else (Lobby.GOLD_BRIGHT if alarm else ink))
	badge(self, kind, Vector2(38, 13), ink)
	draw_string(_font, Vector2(54, 15), str(men), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	draw_string(_font, Vector2(78, 15), name_is, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84, 14, ink)
	var words := "JOIN" if _aimed else (doing + (" · off" if own_job else ""))
	var doing_col: Color = Lobby.STATUS_AI if _aimed else WORDS.get(doing, Lobby.INK_MUTED)
	if alarm:
		doing_col = Color(1.0, 0.42, 0.28)
	if gone:
		doing_col = Color(Lobby.INK_MUTED, 0.5)
	if words != "":
		draw_string(_font, Vector2(78, 28), words, HORIZONTAL_ALIGNMENT_LEFT, size.x - 84, 12, doing_col)
	if ticking:
		var tick := Rect2(size.x - 16, 4, 11, 11)
		draw_rect(tick, Lobby.STATUS_AI, ticked, -1.0 if ticked else 1.5)
		if ticked:
			draw_polyline(PackedVector2Array([tick.position + Vector2(2, 6), tick.position + Vector2(4.5, 8.5), tick.position + Vector2(9, 3)]), Color(0.05, 0.08, 0.1), 2.0, true)
	if not gone:
		var long := size.x - 10.0
		draw_rect(Rect2(5, size.y - 3.0, long, 1.5), Color(1, 1, 1, 0.12))
		draw_rect(Rect2(5, size.y - 3.0, long * clampf(heart, 0.0, 1.0), 1.5), Color(0.50, 0.85, 0.45) if heart > 0.6 else (Color(0.95, 0.72, 0.25) if heart > 0.42 else Color(1.0, 0.35, 0.3)))

# the weapon they carry, in a few strokes
static func badge(on: CanvasItem, what: String, c: Vector2, ink: Color) -> void:
	var line := func(a: Vector2, b: Vector2, w := 2.0) -> void: on.draw_line(c + a, c + b, ink, w, true)
	var fill := func(pts: Array) -> void: on.draw_colored_polygon(PackedVector2Array(pts.map(func(p: Vector2) -> Vector2: return c + p)), ink)
	match what:
		"":      # everyone: three heads
			for x: float in [-7.0, 0.0, 7.0]:
				on.draw_circle(c + Vector2(x, -3.0 if x == 0.0 else 0.0), 3.2, ink, true, -1.0, true)
				line.call(Vector2(x - 3.0, 7), Vector2(x + 3.0, 7), 4.0)
		"spearman", "heavy_spear", "pike", "javelin", "levy":
			line.call(Vector2(-8, 9), Vector2(5, -6))
			fill.call([Vector2(9, -11), Vector2(7, -3), Vector2(2, -7)])
			if what in ["heavy_spear", "pike"]:
				line.call(Vector2(-3, 10), Vector2(9, -1), 1.5)
		"halberd", "axe", "berserker":
			line.call(Vector2(-7, 10), Vector2(4, -10))
			fill.call([Vector2(0, -5), Vector2(3, -10), Vector2(10, -6), Vector2(8, 2)])
		"archer":
			on.draw_arc(c + Vector2(-3, 0), 10.0, -1.2, 1.2, 14, ink, 2.0, true)
			line.call(Vector2(0.6, -9.3), Vector2(0.6, 9.3), 1.0)
			line.call(Vector2(-9, 0), Vector2(9, 0), 1.5)
		"crossbow", "ballista":
			on.draw_arc(c + Vector2(0, 2), 10.0, -PI + 0.5, -0.5, 14, ink, 2.0, true)
			line.call(Vector2(0, -9), Vector2(0, 10), 2.5)
			line.call(Vector2(-8.8, -3), Vector2(8.8, -3), 1.0)
		"horse", "lancer", "knight":
			fill.call([Vector2(-7, 10), Vector2(-5, -2), Vector2(0, -10), Vector2(2, -7), Vector2(9, 0), Vector2(7, 4), Vector2(1, 2), Vector2(4, 10)])
		"shield", "sergeant":
			fill.call([Vector2(-8, -9), Vector2(8, -9), Vector2(8, 0), Vector2(0, 10), Vector2(-8, 0)])
		"drummer":
			on.draw_arc(c + Vector2(0, -4), 8.0, 0, TAU, 20, ink, 2.0, true)
			line.call(Vector2(-8, -4), Vector2(-6, 8)); line.call(Vector2(8, -4), Vector2(6, 8)); line.call(Vector2(-6, 8), Vector2(6, 8))
			line.call(Vector2(-2, -4), Vector2(8, -11), 1.5)
		"carpenter":
			line.call(Vector2(-6, 10), Vector2(3, -5), 2.5)
			fill.call([Vector2(-4, -10), Vector2(9, -3), Vector2(7, 1), Vector2(-6, -6)])
		"surgeon", "firepot":      # a jar: salve, or fire
			fill.call([Vector2(-4, -5), Vector2(4, -5), Vector2(8, 2), Vector2(5, 9), Vector2(-5, 9), Vector2(-8, 2)])
			line.call(Vector2(-5, -8), Vector2(5, -8), 2.5)
			if what == "firepot":
				line.call(Vector2(0, -8), Vector2(4, -12), 1.5)
		"netman":
			for k: float in [-7.0, -2.3, 2.3, 7.0]:
				line.call(Vector2(k, -8), Vector2(k, 8), 1.2); line.call(Vector2(-8, k), Vector2(8, k), 1.2)
		"standard":
			line.call(Vector2(-6, 10), Vector2(-6, -10))
			fill.call([Vector2(-5, -10), Vector2(9, -7), Vector2(4, -4), Vector2(9, 0), Vector2(-5, 0)])
		_:      # a sword
			line.call(Vector2(-3, 4), Vector2(8, -10), 2.5)
			line.call(Vector2(-7, 0), Vector2(1, 7))
			line.call(Vector2(-4, 5), Vector2(-8, 10), 2.5)
