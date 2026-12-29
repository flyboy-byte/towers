class_name OrderWheel extends Control
# Orders laid round the mouse. What is offered depends on what he pointed at: the ground, the enemy, his own men.
# The ring says what; the small marks outside it say when. The middle tells in words what he is about to do.

signal chosen(what: String)
signal timed(at: int)

const IN := 46.0
const OUT := 118.0
const WHEN_IN := 124.0
const WHEN_OUT := 146.0

var at := Vector2.ZERO
var items: Array = []          # [key, sign, name, what it means]
var whens: Array = []          # [index, short words, what it means]
var when_now := 0
var title := ""
var _hot := -1
var _hot_when := -1
var _open_ms := 0
var _font := ThemeDB.fallback_font

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func show_at(where: Vector2, what: Array, when: Array, now: int, words: String) -> void:
	if not visible:
		_open_ms = Time.get_ticks_msec()
	items = what
	whens = when
	when_now = now
	title = words
	var room := WHEN_OUT + 14.0
	at = Vector2(clampf(where.x, room, maxf(room, size.x - room)), clampf(where.y, room + 80.0, maxf(room + 80.0, size.y - room)))
	visible = true
	_point(get_local_mouse_position())

func close() -> void:
	visible = false

func _point(p: Vector2) -> void:
	var d := p - at
	var turn := fposmod(d.angle() + PI / 2.0 + PI / maxi(1, items.size()), TAU)
	_hot = int(turn / TAU * items.size()) if d.length() > IN * 0.6 and d.length() < WHEN_IN and items else -1
	_hot_when = -1
	if d.length() >= WHEN_IN and d.length() < WHEN_OUT + 12.0 and whens:
		_hot_when = int(fposmod(d.angle() + PI / 2.0 + PI / whens.size(), TAU) / TAU * whens.size())
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_point(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_point(event.position)
		if event.button_index == MOUSE_BUTTON_RIGHT or (_hot < 0 and _hot_when < 0):
			close()
		elif _hot_when >= 0:
			when_now = whens[_hot_when][0]
			timed.emit(when_now)
			queue_redraw()
		else:
			var key: String = items[_hot][0]
			close()
			chosen.emit(key)
	accept_event()

func _slice(i: int, n: int, from: float, to: float, gap: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var a := TAU * (i - 0.5) / n - PI / 2.0
	var b := TAU * (i + 0.5) / n - PI / 2.0
	for k in 13:
		pts.append(at + Vector2.from_angle(lerpf(a + gap / to, b - gap / to, k / 12.0)) * to)
	for k in 13:
		pts.append(at + Vector2.from_angle(lerpf(b - gap / from, a + gap / from, k / 12.0)) * from)
	return pts

func _words(p: Vector2, words: String, big: int, ink: Color, wide := -1.0) -> void:
	while big > 9 and wide > 0.0 and _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > wide:
		big -= 1
	draw_string(_font, p - Vector2(_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x / 2.0, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)

func _process(_d: float) -> void:
	if visible and Time.get_ticks_msec() - _open_ms < 160:
		queue_redraw()

func _draw() -> void:
	var grow := ease(clampf((Time.get_ticks_msec() - _open_ms) / 130.0, 0.05, 1.0), 0.4)
	var n := items.size()
	for i in n:
		var hot := i == _hot
		draw_colored_polygon(_slice(i, n, IN, lerpf(IN + 4.0, OUT + (6.0 if hot else 0.0), grow), 1.5), Color(0.44, 0.31, 0.13, 0.97) if hot else Color(0.10, 0.08, 0.06, 0.90))
		var mid := at + Vector2.from_angle(TAU * i / n - PI / 2.0) * lerpf(IN, (IN + OUT) / 2.0, grow)
		if grow > 0.6:
			var ink := Lobby.GOLD_BRIGHT if hot else Lobby.INK
			OrderSign.draw(self, items[i][1], mid - Vector2(0, 7), ink, 1.15)
			_words(mid + Vector2(0, 19), items[i][2], 11, ink, TAU * 84.0 / n - 8.0)
	draw_arc(at, IN - 2.0, 0, TAU, 48, Color(Lobby.GOLD, 0.6), 1.5, true)
	draw_arc(at, OUT + 1.0, 0, TAU, 72, Color(Lobby.GOLD, 0.35), 1.0, true)
	draw_circle(at, IN - 3.0, Color(0.07, 0.055, 0.04, 0.95), true, -1.0, true)
	if grow > 0.6:
		for i in whens.size():
			var on: bool = whens[i][0] == when_now
			draw_colored_polygon(_slice(i, whens.size(), WHEN_IN, WHEN_OUT, 2.0), Color(0.44, 0.31, 0.13, 0.97) if on else (Color(0.27, 0.21, 0.14, 0.96) if i == _hot_when else Color(0.10, 0.08, 0.06, 0.82)))
			# the words lie along the ring, and never upside down
			var a := TAU * i / whens.size()
			var under := cos(a) < -0.1
			draw_set_transform(at + Vector2.from_angle(a - PI / 2.0) * ((WHEN_IN + WHEN_OUT) / 2.0), a + (PI if under else 0.0))
			_words(Vector2(0, 4), whens[i][1], 11, Lobby.GOLD_BRIGHT if on or i == _hot_when else Lobby.INK_MUTED)
			draw_set_transform(Vector2.ZERO)
		_words(at + Vector2(0, 4), title, 13, Lobby.GOLD_BRIGHT, IN * 2.0 - 14.0)
	# the plain meaning, under the wheel
	var tell: String = items[_hot][3] if _hot >= 0 else (whens[_hot_when][2] if _hot_when >= 0 else "")
	if tell != "":
		var wide := _font.get_string_size(tell, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var p := Vector2(clampf(at.x, wide / 2.0 + 12.0, size.x - wide / 2.0 - 12.0), at.y + WHEN_OUT + 26.0)
		if p.y > size.y - 8.0:
			p.y = at.y - WHEN_OUT - 14.0
		draw_rect(Rect2(p.x - wide / 2.0 - 8.0, p.y - 15.0, wide + 16.0, 22.0), Color(0.07, 0.055, 0.04, 0.94))
		_words(p, tell, 13, Lobby.INK)
