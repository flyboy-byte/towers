class_name WarBar
extends CanvasLayer
# While a war started from the front page goes on: who is still awaited, and the way out.

signal leave

var _row: HBoxContainer
var _shown := ""

func _ready() -> void:
	layer = 30
	_row = HBoxContainer.new()
	_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_row.offset_right = -10
	_row.offset_bottom = -6
	_row.add_theme_constant_override("separation", 8)
	add_child(_row)
	show_war({})

func show_war(data: Dictionary) -> void:
	var mark := JSON.stringify([data.get("waiting_for"), data.get("generals")])
	if mark == _shown:
		return
	_shown = mark
	for c in _row.get_children():
		_row.remove_child(c)
		c.queue_free()
	for lord: String in data.get("generals", {}):
		var said := str(data.generals[lord])
		if "ready" not in said:
			_row.add_child(Camp.button("%s: %s" % [lord, said], func() -> void: pass))
	for lord: String in data.get("waiting_for", []):
		var line := str(data.join[lord].mcp)
		var b := Camp.button("Copy AI command for " + lord, func() -> void: DisplayServer.clipboard_set(line))
		_row.add_child(b)
	_row.add_child(Camp.button("Leave the war (it is saved)", func() -> void: leave.emit()))
