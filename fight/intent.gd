class_name Intent
extends CanvasLayer
# What each general is up to, for the people watching: a board per side with their
# reasoning and every company's order, tags over the companies, and an arrow on the
# field when an order goes out. Tab hides it. All words are plain text, never markup.

const COLOR := [Color(1.0, 0.54, 0.49), Color(0.56, 0.71, 1.0)]
const MOOD := {
	"steady": Color(0.62, 0.85, 0.5),
	"uneasy": Color(0.95, 0.85, 0.4),
	"wavering": Color(1.0, 0.6, 0.25),
	"cut off": Color(1.0, 0.48, 0.22),
	"taken in the flank": Color(1.0, 0.42, 0.2),
	"charged in the flank": Color(1.0, 0.36, 0.2),
	"running": Color(1.0, 0.35, 0.3),
	"destroyed": Color(0.5, 0.5, 0.5),
}
const SHAKEN := ["cut off", "taken in the flank", "charged in the flank"]
const DOING := {"advance": "advancing", "hold": "holding", "charge": "charging", "fall_back": "falling back", "move": "moving", "guard": "guarding", "feign": "fake retreat", "skirmish": "skirmishing", "rally": "rallying", "relieve": "relieving", "withdraw": "withdrawing", "own judgement": "own judgement"}

var game                    # fight.gd
var why := ["", ""]
var last := ["", ""]
var arrows := []            # [team, group list, order, time left]
var _boards: Array = []     # per side: {panel, head, why, rows}
var _field: Control
var _tags := []             # [world point, text, colour, mood colour]
var _wait := 0.0
var _font: Font

func _ready() -> void:
	layer = 0
	_font = ThemeDB.fallback_font
	_field = Control.new()
	_field.set_anchors_preset(Control.PRESET_FULL_RECT)
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.draw.connect(_draw_field)
	add_child(_field)
	for team in 2:
		var panel := PanelContainer.new()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.07, 0.055, 0.045, 0.78)
		box.border_color = Color(COLOR[team], 0.7)
		box.border_width_left = 3 if team == 0 else 0
		box.border_width_right = 3 if team == 1 else 0
		box.set_content_margin_all(9)
		panel.add_theme_stylebox_override("panel", box)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if team == 0 else Control.PRESET_TOP_RIGHT)
		panel.grow_horizontal = Control.GROW_DIRECTION_END if team == 0 else Control.GROW_DIRECTION_BEGIN
		panel.offset_top = 12
		panel.offset_left = 12 if team == 0 else -12
		panel.offset_right = panel.offset_left
		panel.custom_minimum_size = Vector2(262, 0)
		add_child(panel)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 3)
		panel.add_child(col)
		var head := _label(15, COLOR[team])
		var says := _label(13, Color(0.95, 0.9, 0.78))
		says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		says.custom_minimum_size = Vector2(244, 0)
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 1)
		for n: Control in [head, says, rows]:
			col.add_child(n)
		_boards.append({"panel": panel, "head": head, "why": says, "rows": rows})
	visible = false

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# who is behind this army, so nobody wonders whether that was an AI
func _led(team: int) -> String:
	if game.realm or not game.war:
		return "AI · " if game.armies[team].get("agent", false) else "Computer · "
	return ["AI · " if game.led[team] else "Computer · ", "You · ", "Friend · ", "AI · ", "Sol · ", "Sonnet · ", "Opus · "][Lobby.leads[team]]

func heard(team: int, o: Dictionary) -> void:
	if o.why:
		why[team] = o.why
	last[team] = "%s: %s" % [", ".join(o.who), _say(o.do, o.form, o.target)]
	arrows.append([team, o, 6.0])

static func _say(what: String, form: String, target: String) -> String:
	var s: String = DOING.get(what, what)
	if target:
		s += " → " + target
	if form and form != "as placed":
		s += " (%s)" % form
	return s

func _process(delta: float) -> void:
	if not visible:
		return
	for i in range(arrows.size() - 1, -1, -1):
		arrows[i][2] -= delta
		if arrows[i][2] <= 0.0:
			arrows.remove_at(i)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_refresh()
	_field.queue_redraw()

func _refresh() -> void:
	_tags.clear()
	for team in 2:
		var b: Dictionary = _boards[team]
		b.head.text = "%s%s" % [_led(team), game.armies[team].name]
		b.why.text = why[team] if why[team] else game.armies[team].says
		var rows: VBoxContainer = b.rows
		var n := 0
		for c in game.companies.values():
			if c.team != team or n >= 9:
				continue
			var r: Dictionary = game.command._company(team, c)
			while rows.get_child_count() <= n:
				rows.add_child(_label(13, Color.WHITE))
			var row: Label = rows.get_child(n)
			n += 1
			var one: Unit = null
			for u: Unit in c.men:
				if u.alive() and u.state != "flee":
					one = u
					break
			var doing := _say(r.order, r.form, (one.hunt + one.charge_of) if one else "")
			if r.mood in ["destroyed", "running"]:
				doing = r.mood
			elif r.mood in SHAKEN:
				doing = r.mood if doing == "own judgement" else "%s · %s" % [doing, r.mood]
			var extra := ""
			if r.men > 0:
				if r.breath in ["tired", "spent"]:
					extra += " · %s" % r.breath
				if r.hurt_resting > 0:
					extra += " · %d hurt" % r.hurt_resting
			row.text = "%s  %d/%d  %s%s" % [r.name, r.men, r.of, doing, extra]
			row.add_theme_color_override("font_color", MOOD.get(r.mood, Color.WHITE))
			if r.men > 0:
				_tags.append([c, "%s · %s" % [r.name, r.mood if r.mood in SHAKEN else doing], COLOR[team], MOOD.get(r.mood, Color.WHITE), float(r.men) / maxi(r.of, 1)])

func _spot(at: Vector3, up := 0.1) -> Vector3:
	return Vector3(at.x, World.ground(at.x, at.z) + up, at.z)

func _draw_field() -> void:
	var cam: Camera3D = game.cam
	if game.over or cam == null:
		return
	# close shots are for looking at men, not at labels
	var far := clampf((game.cam.dist - 9.0) / 4.0, 0.0, 1.0)
	if far <= 0.0:
		return
	for a in arrows:
		_arrow(cam, a[0], a[1], minf(1.0, a[2]) * far)
	for t in _tags:
		var at := _spot(game.centre(t[0].team, t[0].name), 2.9)
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		var size := _font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var box := Rect2(p - Vector2(size.x / 2.0 + 6, 12), Vector2(size.x + 12, 20))
		_field.draw_rect(box, Color(0.06, 0.05, 0.04, 0.62 * far))
		_field.draw_rect(Rect2(box.position + Vector2(0, 20), Vector2(box.size.x * t[4], 3)), Color(t[3], far))
		_field.draw_string(_font, box.position + Vector2(6, 15), t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(t[2], far))

# from where they stand to where they are sent, lying on the grass
func _arrow(cam: Camera3D, team: int, o: Dictionary, seen: float) -> void:
	var from := Vector3.ZERO
	var n := 0
	for u: Unit in game.men:
		if u.team == team and u.alive() and u.state != "flee" and game.command.listens(u, o.who):
			from += u.position
			n += 1
	if n == 0:
		return
	from /= n
	var to := from
	match o.do:
		"move": to = Vector3(Command.across(team, o.spot.x), 0, Command.ahead(team, o.spot.y))
		"guard": to = game.centre(team, o.target)
		"fall_back", "feign": to.z -= Command.ahead(team, 9.0)
		"advance", "charge", "skirmish":
			var near := 1e9
			for u: Unit in game.men:
				if u.team != team and u.alive() and u.state != "flee":
					var d := u.position.distance_to(from) - (60.0 if o.target and u.kind == o.target else 0.0)
					if d < near:
						near = d
						to = u.position
	if from.distance_to(to) < 3.0:
		return
	var bow := (to - from).cross(Vector3.UP) * 0.12
	var line := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		var at := _spot(from.lerp(to, t) + bow * sin(t * PI), 0.25)
		if cam.is_position_behind(at):
			return
		line.append(cam.unproject_position(at))
	var color := Color(COLOR[team], 0.8 * seen)
	_field.draw_polyline(line, Color(0, 0, 0, 0.45 * seen), 9.0, true)
	_field.draw_polyline(line, color, 5.0, true)
	var tip := line[16]
	var back := (line[14] - tip).normalized() * 18.0
	_field.draw_colored_polygon(PackedVector2Array([tip - back * 0.4, tip + back.rotated(0.5), tip + back.rotated(-0.5)]), color)
