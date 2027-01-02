class_name AccordPanel
extends CanvasLayer
# "Rules of war": what stands, and a player's buttons to offer, accept, refuse or
# break it, and to put his medic tent where he wants it.

const SAY := {"offer_terms": "Swear this with us.", "accept_terms": "Agreed. On our honour.", "refuse_terms": "We swear nothing of the kind.", "break_terms": "There are no more rules."}

var game
var _box: VBoxContainer
var _card: PanelContainer
var _toggle: Button
var _open := false
var _ticked := {"tent": true, "quarter": true, "exchange": true}
var _placing := -1          # whose tent the next click puts down
var _sure := ""             # a breach asked for once
var _note := ""
var _shown := ""
var _fought := false
var _col: VBoxContainer
var _camped := false

func _ready() -> void:
	layer = 7
	var col := VBoxContainer.new()
	_col = col
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.offset_right = -10
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(col)
	_toggle = Camp.button("Rules of war", func() -> void: _open = not _open)
	_toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(_toggle)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Page.leaf(10))
	col.add_child(_card)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 5)
	_card.add_child(_box)

# the sides a player at this computer leads
func open_rules() -> void:
	_open = true

func _sides() -> Array:
	if not game.war or game.realm:
		return []
	return range(2).filter(func(t: int) -> bool: return Lobby.leads[t] == 1 and game.war.pages[t] != "")

func _process(_delta: float) -> void:
	var accord: Accord = game.accord
	var sides := _sides()
	visible = game.front == null and game.campaign.map_view == null and not game.over and not game.evening._is_raising() and (game.war != null or not accord.agreed.is_empty())
	var waiting: bool = sides.any(func(t: int) -> bool: return not accord.offers[1 - t].is_empty())
	if game.started and not _fought:      # the button still says when an offer waits
		_open = false
	_fought = game.started
	if _camped != (game.camp != null):      # placing men, the plan opens on the right: the rules stand above it, under the top bar
		_camped = game.camp != null
		_col.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if _camped else Control.PRESET_CENTER_RIGHT)
		_col.grow_vertical = Control.GROW_DIRECTION_END if _camped else Control.GROW_DIRECTION_BOTH
		_col.offset_top = 74.0 if _camped else _col.offset_top
		_col.offset_right = -10
	_toggle.text = ("Terms offered" if game.started else "Rules of war: they offer terms") if waiting else "Rules of war"
	# placing keeps the button where it stood; in battle it shows only while an offer waits, or after the menu opens it
	_toggle.visible = not game.started or game.camp != null or waiting or _open
	_card.visible = _open
	if game.started:
		_placing = -1
	if not _open:
		return
	var key := str([accord.offers, accord.agreed, accord.broken, sides, game.started, game.over, _placing, _sure, _note])
	if key != _shown:
		_shown = key
		_build(sides)

func _line(words: String, col := Look.col("ink"), size := 14) -> void:
	var l := Camp.text(words, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 250
	_box.add_child(l)

func _names(terms: Array) -> String:
	return ", ".join(terms.map(func(t: String) -> String: return Accord.NAMES.get(t, t))) if terms else "nothing"

func _build(sides: Array) -> void:
	for c in _box.get_children():
		c.queue_free()
	var accord: Accord = game.accord
	_line("Sworn: " + _names(accord.agreed.filter(accord.holds)), Look.col("title"), 15)
	for term: String in accord.broken:
		_line("%s broke their word: %s" % [game.armies[accord.broken[term]].name, Accord.NAMES[term]], Color(0.95, 0.45, 0.35))
	if sides.is_empty():
		for t in 2:
			if not accord.offers[t].is_empty():
				_line("%s offers %s" % [game.armies[t].name, _names(accord.offers[t])], Look.col("soft"))
	if game.over:
		return
	for team: int in sides:
		if sides.size() > 1:
			_line(game.armies[team].name, Look.col("title"))
		var theirs: Array = accord.offers[1 - team]
		if not theirs.is_empty():
			_line("They offer: " + _names(theirs))
			var row := HBoxContainer.new()
			row.add_child(Camp.button("Accept", _say.bind(team, "accept_terms", []), 90))
			row.add_child(Camp.button("Refuse", _say.bind(team, "refuse_terms", []), 90))
			_box.add_child(row)
		var free := Accord.TERMS.filter(func(t: String) -> bool: return t not in accord.agreed)
		if not free.is_empty():
			if not accord.offers[team].is_empty():
				_line("You have offered: " + _names(accord.offers[team]), Look.col("soft"))
			for term: String in free:
				var tick := CheckBox.new()
				tick.text = Accord.NAMES[term]
				tick.focus_mode = Control.FOCUS_NONE
				tick.button_pressed = _ticked[term]
				tick.toggled.connect(func(on: bool) -> void: _ticked[term] = on)
				_box.add_child(tick)
			_box.add_child(Camp.button("Offer these terms", func() -> void:
				var picked := free.filter(func(t: String) -> bool: return _ticked[t])
				if picked:
					_say(team, "offer_terms", picked)))
		if not game.started:
			_box.add_child(Camp.button("Click the ground for your tent..." if _placing == team else ("Move my medic tent" if accord.tents[team] else "Pitch a medic tent"), func() -> void: _placing = team))
			continue
		for term: String in accord.agreed:
			if accord.holds(term):
				var ask := "%d %s" % [team, term]
				_box.add_child(Camp.button(("Press again to BREAK: " if _sure == ask else "Break: ") + Accord.NAMES[term], func() -> void:
					if _sure == ask:
						_say(team, "break_terms", [term])
						_sure = ""
					else:
						_sure = ask))
	if _note:
		_line(_note, Look.col("soft"), 12)

func _say(team: int, kind: String, terms: Array) -> void:
	var data := {"kind": kind, "message": SAY[kind]}
	if not terms.is_empty():
		data.terms = terms
	_note = ""
	game.war.seat(team, "parley", data, func(ok: bool, said: Dictionary) -> void:
		if not ok:
			_note = str(said.get("error", "The war room does not answer.")))

# the camp takes clicks on the field for itself, so this looks first
func _input(event: InputEvent) -> void:
	if _placing < 0 or not visible or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _card.get_global_rect().has_point(event.position):
		return
	var cam := get_viewport().get_camera_3d()
	var from := cam.project_ray_origin(event.position)
	var dir := cam.project_ray_normal(event.position)
	if dir.y > -0.02:
		return
	var at := from
	var height := 0.0
	for i in 4:
		at = from + dir * ((height - from.y) / dir.y)
		height = World.ground(at.x, at.z)
	var side := Accord.back(_placing)
	at = Vector3(clampf(at.x, -World.half + 3.0, World.half - 3.0), 0, side * clampf(at.z * side, Land.gap() + 3.0, World.edge - 3.0))
	game.accord.mine[_placing] = Land.open_near(at)
	game.accord.pitch(_placing)
	_placing = -1
	get_viewport().set_input_as_handled()
