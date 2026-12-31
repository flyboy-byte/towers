class_name Aftermath extends Control
# The field, for a few breaths after the last blow and before the book is opened: whose it is, one man worth remembering, and a
# word from the other general. Enter or the button opens the book at once. Whoever moves the view keeps it, and the book waits
# until he has stopped looking round. From the book he can come back here.

const STAY := 8.0        # seconds before the book opens by itself
const LINGER := 6.0      # and after he last moved the view
const MAN_AT := 2.6      # when the man is shown
const SPEAK_AT := 1.4

signal done

var game: Fight
var left := STAY
var _age := 0.0
var _man: Unit
var _name := ""
var _won := -1
var _viewer := -1
var _told := false
var _back := false            # opened again from the book: stays until he closes it
var _eye: Array = []
var _card: PanelContainer
var _veil: ColorRect
var _go: Button             # to the man, for one whose own hand is on the view
var _tag: Label
var _button: Button
var _wide := 560.0

static func wanted(g: Fight) -> bool:
	return not (g.quick or g.auto or g.shot_dir or g.drill or Fight.realm or not WhatIf.clip.is_empty())

func _init(of: Fight, won: int, how: String, dead: Array) -> void:
	game = of
	_won = won
	_viewer = game.reins.team if game.reins else -1
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Look.theme()
	var lost := won >= 0 and _viewer == 1 - won
	if lost:      # the light goes out of it a little
		_veil = ColorRect.new()
		_veil.color = Color(0.05, 0.07, 0.11, 0.38)
		_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_veil)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", Look.box(Look.col("frame", 0.90), Look.col("soft" if lost else "gold"), 1, 3, 14, 0 if lost else 6))
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var across := game.get_viewport().get_visible_rect().size.x
	_wide = clampf(across - 2.0 * minf(330.0 * clampf(across / 1600.0, 0.78, 1.0), across * 0.34) - 130.0, 300.0, 620.0)      # between the two scrolls (Broadcast), off the men
	_card.offset_top = 8 if across >= 900.0 else 96
	add_child(_card)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", Look.GAP.tight)
	_card.add_child(col)
	_line(col, _title(how), "title" if _wide > 440.0 else "head")
	_line(col, _under(how, dead), "body")
	var turn: Dictionary = game.herald.tide.best(won) if won >= 0 else {}
	if not turn.is_empty():
		_line(col, "%d:%02d  %s" % [turn.t / 60, turn.t % 60, Tide.words(game, turn, _viewer)], "small")
	_button = Look.button("The chronicle (Enter)", close)
	_button.focus_mode = Control.FOCUS_NONE      # Space still pauses, W A S D still walk
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Look.GAP.gap)
	col.add_child(row)
	_card.modulate.a = 0.0
	_pick()
	if _man:
		_go = Look.button("See %s (C)" % _name.get_slice(" ", 0), func() -> void: game.cam.manual = false, "back")
		_go.focus_mode = Control.FOCUS_NONE
		_go.visible = game.cam.manual
		row.add_child(_go)
	row.add_child(_button)

func _line(col: Control, words: String, kind: String) -> void:
	var l := Look.label(words, kind, "lead_ink")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _wide
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(l)

func _title(how: String) -> String:
	match how:
		"truce", "standoff": return "Both armies go home"
		"draw": return "Nobody is left to hold the field"
	if _viewer < 0:
		return {"keep": "%s has taken the keep", "time": "%s has held the keep"}.get(how, "%s holds the field") % game.armies[_won].name
	if _viewer == _won:
		return {"keep": "The keep is yours", "time": "The keep has held", "relieved": "You held until help came"}.get(how, "The field is yours")
	return {"keep": "The keep has fallen", "time": "The keep has held against you", "quarter": "You leave the field"}.get(how, "The field is lost")

func _under(how: String, dead: Array) -> String:
	var t := int(game.battle_time())
	var at := "%d:%02d" % [t / 60, t % 60]
	if _won < 0:
		return "%d dead on one side, %d on the other · %s" % [dead[0], dead[1], at]
	var foe := 1 - _won
	if _viewer == foe:
		var home: int = game.men.filter(func(u: Unit) -> bool: return u.team == foe and u.state != "dead").size()
		return "%s · %d of theirs lie with your %d · %s" % ["None of your men came back" if home == 0 else "%d of your %d live" % [home, game.began[foe]], dead[_won], dead[foe], at]
	var gave: String = {"surrender": " · the rest laid down their arms", "quarter": " · the rest were let go"}.get(how, "")
	return "%d of %d still standing · %d of the enemy dead%s · %s" % [game.standing(_won), game.began[_won], dead[foe], gave, at]

# His own side's best man for a commander, won or lost; the winners' for a watcher, one who lived before one who fell.
func _pick() -> void:
	var side := _viewer if _viewer >= 0 else _won
	var top := {}
	for h: Dictionary in game.hud.chronicle._heroes:
		var u: Unit = h.unit
		if not is_instance_valid(u) or u.state in ["gone", "flee"] or not u.visible or side >= 0 and h.team != side:
			continue
		var s: float = h.score + (6.0 if u.state != "dead" and side == _won else 0.0)
		if s > top.get("s", -1.0):
			top = {"s": s, "h": h}
	if top.is_empty():
		return
	_man = top.h.unit
	_name = top.h.name
	_tag = Look.label("%s\n%s. %s" % [top.h.name, Tide.big(top.h.deeds), top.h.end], "small", "lead_ink")
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tag.add_theme_stylebox_override("normal", Look.box(Look.col("red" if _man.team == 0 else "blue", 0.92), Look.col("gold"), 1, 3, 6))
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.hide()
	add_child(_tag)

# Only the computer's own generals: what an AI or a friend thinks of it is theirs to say.
func _speak() -> void:
	var team := 1 - _won if _viewer != 1 - _won else _won
	if _won < 0 or _viewer == team or not Meetings.own(game, team):
		return
	var blow: Dictionary = game.hud.chronicle._blow_by_team[1 - _won]
	var words := ""
	var stand := game.standing(team)
	if team != _won:
		words = "My %s %s %s. Let me see you do that again." % [blow.company, Tide.was(blow.company), blow.why] if not blow.is_empty() else "%d of mine are dead. The field is yours today." % game.men.filter(func(u: Unit) -> bool: return u.team == team and u.state == "dead").size()
	elif stand * 3 <= game.began[team]:
		words = "The field is mine, and %d men to stand on it. Another such day would finish me." % stand
	else:
		words = "%d of my %d still on their feet. Come back when you have another idea." % [stand, game.began[team]] if _viewer >= 0 else "%d of my %d still on their feet. Well fought." % [stand, game.began[team]]
	game.hud.say(team, game.armies[team].name, words, "parley")

func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	_card.modulate.a = minf(1.0, _age / 0.6)
	if _veil:
		_veil.modulate.a = minf(1.0, _age / 2.5)
	var cam := game.cam
	if _go:
		_go.visible = cam.manual
	if cam.manual:
		var eye := [cam.want, cam.yaw, cam.pitch, cam.dist]
		if not _eye.is_empty() and eye != _eye:
			left = maxf(left, LINGER)
		_eye = eye
	else:
		if not _eye.is_empty():      # he gave the view back: straight to the man, and time to look at him
			_eye = []
			_age = maxf(_age, MAN_AT)
			left = maxf(left, LINGER)
		_look(cam, delta)
	if not _told and _age > SPEAK_AT:
		_told = true
		_speak()
	if _tag:
		var at := _man.position + Vector3(0, 0.9 if _man.state == "dead" else 2.0, 0)
		_tag.visible = _age > MAN_AT + 0.7 and not cam.is_position_behind(at)
		if _tag.visible:
			var p := cam.unproject_position(at) - Vector2(_tag.size.x / 2.0, _tag.size.y + 6.0)
			var under := _card.get_rect().end.y + 4.0      # never over the card, nor far from his head
			if p.y < under and p.y > under - 60.0:
				p.y = under
			_tag.visible = p.y >= under and Rect2(Vector2.ZERO, size).encloses(Rect2(p, _tag.size))
			_tag.position = p
	if not _back:
		left -= delta
		if left <= 0.0:
			close()

# the winners first, wide enough to see who is left; then the man
func _look(cam: StoryCamera, delta: float) -> void:
	cam.guided = true
	cam.close = false
	var man := _man != null and _age > MAN_AT
	var far := 11.0
	if man:
		cam.want = _man.position
	else:
		var sum := Vector3.ZERO
		var n := 0
		for u in game.men:
			if u.alive() and u.visible and (_won < 0 or u.team == _won):
				sum += u.position
				n += 1
		if n:
			cam.want = sum / n
		far = 20.0
	var ease := 1.0 - exp(-delta * 1.6)
	cam.dist = lerpf(cam.dist, far, ease)
	cam.pitch = lerpf(cam.pitch, 0.75 if cam._walled(cam.yaw, 0.3) else 0.34, ease)
	cam.yaw += delta * 0.06

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		close()

func again() -> void:
	_back = true
	_button.text = "Back to the chronicle (Enter)"
	_eye = []
	show()

func close() -> void:
	game.cam.guided = false
	hide()
	done.emit()
