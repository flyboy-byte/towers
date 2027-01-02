class_name KeyList extends PanelContainer
# What the mouse and keys do here: two small columns, one word each, read in a glance. Resting on it tells more, a click folds it away.

const KEPT := "user://keys.cfg"
static var open := true
static var _read := false
var said := {}      # key -> the label that says what it does

static func remember() -> void:
	if _read:
		return
	_read = true
	var kept := ConfigFile.new()
	if kept.load(KEPT) == OK:
		open = bool(kept.get_value("list", "open", true))
	else:
		open = true      # the very first battle: every key is listed

static func keep() -> void:
	var kept := ConfigFile.new()
	kept.load(KEPT)
	kept.set_value("list", "open", open)
	kept.save(KEPT)

func _init(keys: Array, more: String) -> void:
	remember()
	var face := StyleBoxFlat.new()
	face.bg_color = Color(0.07, 0.055, 0.04, 0.72)
	face.set_corner_radius_all(4)
	face.set_content_margin_all(6)
	add_theme_stylebox_override("panel", face)
	tooltip_text = more
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 0)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grid)
	var folded := Camp.text("Keys", 11, Lobby.INK_MUTED)
	add_child(folded)
	show_open(open)
	gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			open = not open
			keep()
			show_open(open)
			accept_event())
	for k: Array in keys:
		if k.is_empty():      # a little air between one kind and the next
			for i in 2:
				var gap := Control.new()
				gap.custom_minimum_size.y = 6
				grid.add_child(gap)
			continue
		var cap := Camp.text(k[0], 12, Lobby.GOLD_BRIGHT)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(cap)
		said[k[0]] = Camp.text(k[1], 12, Lobby.INK)
		grid.add_child(said[k[0]])

func show_open(on: bool) -> void:
	var grid: Control = get_child(0)
	var folded: Control = get_child(1)
	grid.visible = on
	folded.visible = not on
	reset_size()
