class_name Hud
extends CanvasLayer
# What the audience reads during the fight. Plain version; the functions are
# what fight.gd uses. Text from armies and agents is untrusted: never as bbcode.

const COLOR := [Color(1.0, 0.54, 0.49), Color(0.56, 0.71, 1.0)]
var _score: Array[Label] = []
var _lines: VBoxContainer
var _hint: Label
var _end: Label

func _ready() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 12
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 60)
	add_child(top)
	for team in 2:
		var l := _label(28, COLOR[team])
		top.add_child(l)
		_score.append(l)
	_lines = VBoxContainer.new()
	_lines.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_lines.offset_top = -190
	_lines.offset_bottom = -50
	_lines.alignment = BoxContainer.ALIGNMENT_END
	add_child(_lines)
	_hint = _label(16, Color(1, 1, 1, 0.75))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -36
	add_child(_hint)
	_end = _label(44, Color.WHITE)
	_end.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_end.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end.offset_top = 110
	add_child(_end)

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05))
	l.add_theme_constant_override("outline_size", 8)
	return l

func score(team: int, name: String, men: int, of: int) -> void:
	_score[team].text = "%s   %d / %d" % [name, men, of]

# kind: "order" (a general to his own men), "parley" (one general to the other), "event" (something happened)
func say(team: int, who: String, words: String, kind: String) -> void:
	var l := _label(26 if kind == "parley" else 20, COLOR[team])
	l.text = "%s: “%s”" % [who, words] if kind != "event" else words
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lines.add_child(l)
	if _lines.get_child_count() > 4:
		_lines.get_child(0).free()
	get_tree().create_timer(9.0 if kind == "parley" else 5.0).timeout.connect(func() -> void:
		if is_instance_valid(l):
			l.queue_free())

func hint(words: String) -> void:
	_hint.text = words

# title: who won and how; detail: the cost
func verdict(title: String, detail: String) -> void:
	_end.text = title + "\n" + detail
