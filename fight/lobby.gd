class_name Lobby
extends CanvasLayer
# The start screen, over the two armies drawn up behind it. Plain version; the
# signals and functions are what fight.gd uses.

signal picked(team: int, path: String)
signal fight

var _names: Array[Label] = []
var _picks: Array[OptionButton] = []
var _links: Array[Button] = []
var _files: Array = []
var _commands := ["", ""]

# files: army json paths; chosen: the two in use
func setup(files: Array, chosen: Array) -> void:
	_files = files
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -210
	row.offset_bottom = -20
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	add_child(row)
	for team in 2:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(420, 0)
		row.add_child(col)
		var label := Label.new()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(label)
		_names.append(label)
		var pick := OptionButton.new()
		for f: String in files:
			pick.add_item(f.get_file().get_basename().replace("_", " "))
		pick.select(files.find(chosen[team]))
		pick.item_selected.connect(func(i: int) -> void: picked.emit(team, files[i]))
		col.add_child(pick)
		_picks.append(pick)
		var link := Button.new()
		link.text = "Copy the command that lets an AI lead this side"
		link.visible = false
		link.pressed.connect(func() -> void: DisplayServer.clipboard_set(_commands[team]))
		col.add_child(link)
		_links.append(link)
		if team == 0:
			var go := Button.new()
			go.text = "  FIGHT  "
			go.add_theme_font_size_override("font_size", 40)
			go.pressed.connect(func() -> void: fight.emit())
			row.add_child(go)

# info: {"name", "says", "men", "ai"}; ai is true once an agent has sent its plan
func show_side(team: int, info: Dictionary) -> void:
	_names[team].text = "%s%s, %d men\n\"%s\"" % ["AI: " if info.ai else "", info.name, info.men, info.says]

# the shell command that connects an agent to each side; empty when there is no war room
func set_links(red: String, blue: String) -> void:
	_commands = [red, blue]
	for team in 2:
		_links[team].visible = _commands[team] != ""
