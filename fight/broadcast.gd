class_name Broadcast
extends Control
# The live battle bar: a small scroll in each top corner, one line of news between them, and a slip
# with the latest words of a general. Colours, type and arms come from Look. It takes no clicks and
# never pauses anything; set `visible = false` to hide it all.
#
# To use it: add it to the battle's layer, then
#   score(team, name, standing, started)   whenever the counts change (as Hud.score does)
#   say(team, who, words)                  a general speaks
#   news(words)                            "The ford is contested"; "" takes it away

const HOLD := 6.0        # seconds a quote stays

var _sides := [{"name": "", "men": 0, "of": 0}, {"name": "", "men": 0, "of": 0}]
var _news := ""
var _news_kind := ""     # "", "threat", "turn"
var _news_team := 0      # whose turn it is
var _news_min_y := 0.0   # drops below a centered panel (e.g. keep siege ring) when visible
var _quote := {}
var _left := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	set_process(false)

func score(team: int, who: String, men: int, of: int) -> void:
	var now := {"name": who, "men": men, "of": of}
	if now != _sides[team]:
		_sides[team] = now
		queue_redraw()

func news(words: String, kind := "", min_y := 0.0, team := 0) -> void:
	_news_team = team
	if words == _news and kind == _news_kind and is_equal_approx(min_y, _news_min_y):
		return
	_news = words
	_news_kind = kind
	_news_min_y = min_y
	queue_redraw()

func say(team: int, who: String, words: String) -> void:
	_quote = {"team": team, "who": who, "words": words}
	_left = HOLD
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_quote = {}
		set_process(false)
	queue_redraw()

func _draw() -> void:
	var k := clampf(size.x / 1600.0, 0.78, 1.0)
	var w := minf(330.0 * k, size.x * 0.34)
	var h := 68.0 * k
	for team in 2:
		if _sides[team].name != "":
			_scroll(Rect2(14.0 if team == 0 else size.x - w - 14.0, 10.0, w, h), team, k)
	if _news != "":
		_slip_news(k, w, h)
	if not _quote.is_empty():
		_slip_quote(k)

# a strip of parchment with a rolled end either side
func _scroll(r: Rect2, team: int, k: float) -> void:
	var side: Dictionary = _sides[team]
	draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.35))
	draw_rect(r, Look.col("sheet", 0.96))
	for x: float in [r.position.x, r.end.x]:
		var rod := Rect2(x - 6.0 * k, r.position.y - 5.0, 12.0 * k, r.size.y + 10.0)
		draw_rect(rod, Look.col("plate_edge"))
		draw_rect(Rect2(rod.position.x + rod.size.x * 0.25, rod.position.y, rod.size.x * 0.35, rod.size.y), Look.col("sheet"))
	var right := team == 1
	var arms := 36.0 * k
	Look.Banner.paint(self, side.name, Vector2(r.end.x - 14.0 * k - arms if right else r.position.x + 14.0 * k, r.position.y + 12.0 * k), arms, team)
	var x0 := r.position.x + (14.0 * k if right else 22.0 * k + arms)
	var wide := r.size.x - arms - 36.0 * k
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(Look.font("title"), Vector2(x0, r.position.y + 24.0 * k), side.name, align, wide, int(22 * k), Look.col("ink"))
	var bar := Rect2(x0, r.position.y + 31.0 * k, wide, 7.0 * k)
	draw_rect(bar, Look.col("ink", 0.14))
	var part := bar.size.x * clampf(float(side.men) / maxf(side.of, 1.0), 0.0, 1.0)
	draw_rect(Rect2(bar.end.x - part if right else bar.position.x, bar.position.y, part, bar.size.y), Look.col("blue" if right else "red"))
	draw_rect(bar, Look.col("plate_edge"), false, 1.0)
	var line := "%d of %d standing" % [side.men, side.of]
	draw_string(Look.font("body"), Vector2(x0, r.position.y + 58.0 * k), line, align, wide, int(18 * k), Look.col("ink"))

func _slip_news(k: float, side_wide: float, side_high: float) -> void:
	var is_turn := _news_kind == "turn"
	var is_threat := _news_kind == "threat"
	var f := Look.font("body" if is_turn else "italic")
	var px := int((20 if is_turn else 19) * k)
	var line_w := f.get_string_size(_news, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var room := size.x - 2.0 * (side_wide + 32.0)
	var y := 14.0
	if _news_min_y > 0.0:
		y = maxf(y, _news_min_y)
		room = size.x - 36.0
	elif line_w + 38.0 > room:      # no room between the scrolls: beneath them
		y = side_high + 22.0
		room = size.x - 36.0
	var wide := clampf(line_w + 40.0, minf(220.0, room), minf(room, 760.0))
	var text_w := maxf(80.0, wide - 32.0)
	var text_sz := f.get_multiline_string_size(_news, HORIZONTAL_ALIGNMENT_CENTER, text_w, px, 2)
	var h := maxf(32.0 * k, text_sz.y + 14.0 * k)
	var r := Rect2((size.x - wide) / 2.0, y, wide, h)
	var accent := Look.col("gold") if is_turn else (Color(0.95, 0.42, 0.18) if is_threat else Look.col("gold"))
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(0, 0, 0, 0.34))
	draw_rect(r, Look.col("sheet", 0.96))
	draw_rect(r, Look.col("frame_edge"), false, 1.0)
	draw_line(Vector2(r.position.x, r.end.y), r.end, accent, 2.5 if is_turn or is_threat else 2.0)
	if is_threat:
		draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), accent)
		draw_rect(Rect2(Vector2(r.end.x - 4.0, r.position.y), Vector2(4.0, r.size.y)), accent)
	elif is_turn:
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1.5)), Color(accent, 0.55))
		draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), Look.col("red" if _news_team == 0 else "blue"))
		draw_rect(Rect2(Vector2(r.end.x - 4.0, r.position.y), Vector2(4.0, r.size.y)), Look.col("red" if _news_team == 0 else "blue"))
	var top_pad := (r.size.y - text_sz.y) * 0.5 + f.get_ascent(px) - 1.0
	draw_multiline_string(f, Vector2(r.position.x + 16.0, r.position.y + top_pad), _news, HORIZONTAL_ALIGNMENT_CENTER, text_w, px, 2, Look.col("mark" if is_threat else "ink"))

func _slip_quote(k: float) -> void:
	var f := Look.font("italic")
	var px := int(21 * k)
	var words := "“%s”" % _quote.words
	var wide := clampf(f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 36.0, 200.0, minf(420.0, size.x - 28.0))
	var text := f.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, wide - 32.0, px, 3)
	var high := text.y + 36.0 * k
	var r := Rect2(size.x - wide - 18.0, size.y - high - 78.0, wide, high)
	var fade := clampf(_left, 0.0, 1.0)
	var ink := Look.col("ink", fade)
	var side := Look.col("red" if int(_quote.team) == 0 else "blue", fade)
	draw_rect(r, Look.col("sheet", 0.95 * fade))
	draw_rect(Rect2(r.position, Vector2(4, r.size.y)), side)
	draw_multiline_string(f, r.position + Vector2(18, 8.0 + f.get_ascent(px)), words, HORIZONTAL_ALIGNMENT_LEFT, wide - 32.0, px, 3, ink)
	draw_string(f, Vector2(r.position.x, r.end.y - 9.0), _quote.who, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14.0, int(17 * k), side)
