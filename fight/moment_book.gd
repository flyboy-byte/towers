class_name MomentBook extends CanvasLayer
# Carries the end book over into the battle that is run again for one moment, so it can be read while that goes on, left at once,
# and is there again when the moment has been seen. What is asked for and left is noted in user://moments.jsonl, on this computer only.

static var open: MomentBook = null

var book: Chronicle
var state := "wait"          # "wait": on the way, "show": the moment runs, "rest": the book, nothing running
var _bar: ProgressBar
var _words: Label
var _way: PanelContainer
var _back: Button
var _asked := 0

static func carry(game: Fight) -> void:
	if not is_instance_valid(open):
		open = MomentBook.new()
		open.book = game.hud.chronicle
		game.hud.remove_child(open.book)
		open.book.field_open(false)      # that field is gone with its battle
		open.add_child(open.book)
		for to: Dictionary in open.book.after.get_connections():
			open.book.after.disconnect(to.callable)
		open.book.after.connect(func(what: String) -> void: open.get_tree().current_scene.evening._after(what))
		game.get_tree().root.add_child(open)
	open._turn("wait")
	open._asked = Time.get_ticks_msec()
	open._note("asked")

static func close() -> void:
	if is_instance_valid(open):
		open.queue_free()
	open = null

func _init() -> void:
	layer = 40

func _ready() -> void:
	_way = PanelContainer.new()
	_way.theme = Look.theme()
	_way.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_way.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_way.offset_top = 4
	add_child(_way)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_way.add_child(row)
	_words = Label.new()
	row.add_child(_words)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(220, 18)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.show_percentage = false
	_bar.max_value = 1.0
	row.add_child(_bar)
	row.add_child(Look.button("Cancel", leave))
	_back = Look.button("Back to the chronicle (Esc)", leave)
	_back.theme = Look.theme()
	_back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_back.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_back.offset_bottom = -16
	add_child(_back)
	_turn(state)

func _turn(to: String) -> void:
	state = to
	book.visible = to != "show"
	if _way:
		_way.visible = to == "wait"
		_back.visible = to == "show"
		_bar.value = 0.0
		_words.text = "Finding %s" % WhatIf._at(WhatIf.kept.clip.t)

func shown() -> void:
	_note("shown")
	_turn("show")

func leave() -> void:
	_note("cancelled" if state == "wait" else "left")
	_turn("rest")

func over() -> void:
	_note("seen")
	_turn("rest")

func _process(_delta: float) -> void:
	var g := get_tree().current_scene as Fight
	if g == null or g.replay == null:
		return
	if state == "wait":
		_bar.value = float(g.ticks) / maxf(1.0, g.replay.until)
	elif state == "rest" and g.replay.active:      # nothing more is worked out behind the book
		g.replay.active = false
		g.speed = 0.0
		g.over = true

func _note(what: String) -> void:
	var path := "user://moments.jsonl"
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify({"at": Time.get_datetime_string_from_system(), "what": what, "clip": WhatIf.kept.clip.label, "after_s": snappedf((Time.get_ticks_msec() - _asked) / 1000.0, 0.1)}))
