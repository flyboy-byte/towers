class_name Reins
extends CanvasLayer
# How a player at this computer leads the battle: pick companies, click an order, or
# right-click where they should go. Orders take the same road as an agent's.

const DO := [["Hold", "hold"], ["Advance", "advance"], ["Charge", "charge"], ["Fall back", "fall_back"]]
const MORE := [["Shoot, keep away", "skirmish"], ["Rally the runaways", "rally"], ["Withdraw and mend (once)", "withdraw"]]
const HERALD := [["Accept their offer", "accept"], ["Refuse it", "refuse"], ["Let my men walk away", "ask_quarter"], ["Lay down your arms!", "demand_surrender"], ["Truce?", "offer_truce"], ["We yield", "yield"]]

var game
var team := 0
var picked := {}                  # group names; none means everyone
var man: Unit = null              # or one soldier alone
var _card: PanelContainer
var _who_is: Label
var _feels: Label
var _bars: Array[ProgressBar] = []
var _his: Button
var _calm_at := 0.0               # one man at a time, not a dance
var _groups := {}                 # group -> its button
var _all: Button
var _note: Label
var _row: HFlowContainer
var _wait: Array = []             # orders whose runner has not left yet
var _free_at := 0.0               # when the next runner may go
var _busy := false
var _said := ""
var _press := Vector2.INF
var _twice := false
var _over: Control

func _ready() -> void:
	layer = 6
	# whoever leads stands behind his own men; C gives the story camera
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.want = Vector3(0, 0, (-1.0 if team == 0 else 1.0) * (Land.gap() + 2.0))
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.62
	cam.dist = 40.0
	game.hud.hint("")
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(9)
	p.add_theme_stylebox_override("panel", s)
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -10
	add_child(p)
	var col := VBoxContainer.new()
	p.add_child(col)
	_note = Camp.text("", 13, Lobby.INK_MUTED)
	col.add_child(_note)
	_row = HFlowContainer.new()
	_row.custom_minimum_size = Vector2(760, 0)
	col.add_child(_row)
	_build_card()
	_all = Camp.button("Everyone", func() -> void:
		picked.clear()
		man = null)
	_all.toggle_mode = true
	_row.add_child(_all)
	for c in game.companies.values():
		if c.team == team:
			var name: String = c.name
			var b := Camp.button(name, func() -> void: _toggle(name, true))
			b.toggle_mode = true
			_row.add_child(b)
			_groups[name] = b
	var acts := HBoxContainer.new()
	col.add_child(acts)
	for d: Array in DO:
		acts.add_child(Camp.button(d[0], _order.bind({"do": d[1]})))
	var more := MenuButton.new()
	more.text = "More…"
	more.focus_mode = Control.FOCUS_NONE
	more.flat = false
	Camp.dress(more)
	var menu := more.get_popup()
	for d: Array in MORE:
		menu.add_item(d[0])
	menu.add_separator("Send a herald")
	for h: Array in HERALD:
		menu.add_item(h[0])
	menu.index_pressed.connect(func(i: int) -> void:
		if i < MORE.size():
			_order({"do": MORE[i][1]})
			return
		var h: Array = HERALD[i - MORE.size() - 1]
		game.war.seat(team, "parley", {"kind": h[1], "message": h[0]}, func(ok: bool, data: Dictionary) -> void:
			_said = "The herald rides." if ok else str(data.get("error", "no connection"))))
	acts.add_child(more)

const NAMES := ["Wat", "Hob", "Tom", "Perkin", "Alaric", "Odo", "Giles", "Hugh", "Ralf", "Adam", "Simon", "Piers", "Walter", "Edric", "Godwin", "Osbert", "Tancred", "Baldwin", "Emeric", "Fulk", "Gervase", "Harold", "Ivo", "Joscelin", "Lambert", "Miles", "Nicol", "Oswin", "Rainald", "Swithin", "Thurstan", "Warin", "Anselm", "Bertram", "Colin", "Drogo", "Everard"]
const OF := ["the Red", "of the Mill", "the Tall", "Smith", "of Ashby", "the Quiet", "Carter", "of the Ford", "the Younger", "Fletcher", "the Lame", "of Redmoor", "Cooper", "the Bold", "of the Wood", "Miller", "the Grey", "Thatcher", "of Millford"]

static func name_of(u: Unit) -> String:
	return "%s %s" % [NAMES[u.number % NAMES.size()], OF[(u.number * 7 + u.number / NAMES.size()) % OF.size()]]

# what he would say if you asked him
func _feeling(u: Unit) -> String:
	if not u.alive():
		return "Dead."
	if u.feigning():
		return "Pretending to run."
	match u.state:
		"flee": return "Running for his life."
		"waver": return "About to break."
		"laststand": return "Nothing left to lose. He will not run."
		"down": return "Knocked down, trying to get up."
		"cheer": return "We won!"
	if game.care.rest.has(u):
		return "Badly hurt. Binding his wounds." if game.care.rest[u].there else "Badly hurt. Getting out of the line."
	if game.care.helps.has(u):
		return "Helping a hurt friend."
	var hurt: bool = u.hp < u.k.hp * 0.4
	if u.foes > 2 and u.allies < 2:
		return "Surrounded and " + ("afraid." if u.morale < 0.55 else "fighting on.")
	if u.morale < 0.4:
		return "Hurt and frightened." if hurt else "Frightened. Wants to go home."
	if u.stamina < 0.3:
		return "Worn out. Arms like lead."
	if hurt:
		return "Hurt, but standing."
	if u.morale < 0.6:
		return "Uneasy."
	if u.foes > 0:
		return "In the thick of it, holding his nerve."
	return "Eager." if u.morale > 0.85 else "Steady."

func _build_card() -> void:
	_card = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER_DEEP
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(10)
	_card.add_theme_stylebox_override("panel", s)
	_card.visible = false
	add_child(_card)
	var col := VBoxContainer.new()
	_card.add_child(col)
	_who_is = Camp.text("", 15, Lobby.GOLD_BRIGHT)
	col.add_child(_who_is)
	_feels = Camp.text("", 14)
	col.add_child(_feels)
	for b: Array in [["Health", Color(0.75, 0.2, 0.17)], ["Breath", Color(0.35, 0.6, 0.8)], ["Courage", Color(0.85, 0.68, 0.3)]]:
		var line := HBoxContainer.new()
		var l := Camp.text(b[0], 12, Lobby.INK_MUTED)
		l.custom_minimum_size = Vector2(58, 0)
		line.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 9)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = b[1]
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.1)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		line.add_child(bar)
		col.add_child(line)
		_bars.append(bar)
	_his = Camp.button("Take his whole company", func() -> void:
		if man:
			_toggle(man.group, false))
	col.add_child(_his)

func _show_man() -> void:
	_card.visible = man != null
	if man == null:
		return
	var mine := man.team == team
	_who_is.text = "%s · %s%s" % [name_of(man), man.kind.replace("_", " "), " · %d killed" % man.kills if man.kills else ""]
	_feels.text = _feeling(man) if mine or not man.alive() else ("He looks badly hurt." if man.hp < man.k.hp * 0.4 else "The enemy.")
	for i in 3:
		_bars[i].get_parent().visible = mine and man.alive()
		_bars[i].value = clampf([man.hp / man.k.hp, man.stamina, man.morale][i], 0.0, 1.0)
	_his.visible = mine and man.alive()
	_card.reset_size()
	var cam: Camera3D = game.cam
	var view := get_viewport().get_visible_rect().size
	var p := cam.unproject_position(man.position + Vector3(0, 1.6, 0)) + Vector2(34, -70)
	if cam.is_position_behind(man.position):
		_card.visible = false
	_card.position = Vector2(clampf(p.x, 8, view.x - _card.size.x - 8), clampf(p.y, 84, view.y - _card.size.y - 130))

func _toggle(name: String, more: bool) -> void:
	man = null
	if picked.has(name) and more:
		picked.erase(name)
	else:
		if not more:
			picked.clear()
		picked[name] = true

func _who() -> Array:
	return ["all"] if picked.is_empty() else picked.keys()

func _order(o: Dictionary) -> void:
	o = o.duplicate()
	if man and o.get("do") != "withdraw":
		_tell_man(o)
		return
	o.who = ["all"] if o.get("do") == "withdraw" else _who()
	# a newer word to the same men replaces one that has not left
	_wait = _wait.filter(func(w: Dictionary) -> bool: return w.who != o.who)
	_wait.append(o)
	_said = ""
	if _wait.size() > 4:
		var lost: Dictionary = _wait.pop_front()
		_said = "Too many waiting. Dropped: %s, %s." % [" and ".join(lost.who), str(lost.do).replace("_", " ")]

# one man is told by word of mouth; the general's runners are for companies
func _tell_man(o: Dictionary) -> void:
	if man.team != team or not man.alive():
		_said = "He does not answer to you."
		return
	if man.state == "flee":
		_said = "%s is running and hears nobody." % name_of(man)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _calm_at:
		_said = "One moment, he is still listening."
		return
	_calm_at = now + 1.5
	o.who = ["#%d" % man.number]
	game.command.send(team, Command.clean(o))
	var told := {"who": [name_of(man), "#%d" % man.number], "do": o.do}
	for key: String in ["side", "ahead", "target"]:
		if o.has(key):
			told[key] = o[key]
	game.war.tell("about", {"one_man": {"side": War.SIDE[team], "order": told}})
	_said = "%s: %s." % [name_of(man), str(o.do).replace("_", " ")]

func _process(_delta: float) -> void:
	visible = not game.over
	_show_man()
	_over.queue_redraw()
	if game.over:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if _wait and not _busy and now >= _free_at and game.fighting:
		_busy = true
		var o: Dictionary = _wait.pop_front()
		game.war.seat(team, "order", o, func(ok: bool, data: Dictionary) -> void:
			_busy = false
			if ok:
				_free_at = Time.get_ticks_msec() / 1000.0 + float(data.get("next_order_in_seconds", 8.0))
				_said = "The runner is off: %s, %s." % [" and ".join(o.who), str(o.do).replace("_", " ")]
			else:
				_said = str(data.get("error", "no connection")))
	var left := ceili(_free_at - now)
	var tail := ""
	if _wait:
		tail = "%d waiting%s" % [_wait.size(), ", next runner in %d s" % left if left > 0 else ""]
	elif left > 0:
		tail = "next runner in %d s" % left
	_note.text = "   ".join([_said if _said else "Click a man, double-click for his company. Then an order, or right-click where to go or whom to charge.", tail])
	_all.set_pressed_no_signal(picked.is_empty() and (man == null or man.team != team))
	for name: String in _groups:
		_groups[name].set_pressed_no_signal(picked.has(name))
		var n := 0
		for u: Unit in game.companies["%d:%s" % [team, name]].men:
			n += 1 if u.alive() and u.state != "flee" else 0
		_groups[name].text = "%s  %d" % [name, n]
		_groups[name].disabled = n == 0
		if n == 0:
			picked.erase(name)

func _unit_at(mouse: Vector2, of: int) -> Unit:
	var cam: Camera3D = game.cam
	var best := 30.0
	var hit: Unit = null
	for u: Unit in game.men:
		if u.team == of and u.alive() and not cam.is_position_behind(u.position):
			var far := cam.unproject_position(u.position + Vector3(0, 0.9, 0)).distance_to(mouse)
			if far < best:
				best = far
				hit = u
	return hit

# a click is a press and a release in one place; dragging still moves the camera
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if event.pressed:
		_press = event.position
		_twice = event.double_click
		return
	if _press.distance_to(event.position) > 7.0 or game.over:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _unit_at(event.position, team)
		if hit and (_twice or event.shift_pressed):
			_toggle(hit.group, event.shift_pressed)
		else:
			picked.clear()
			man = hit if hit else _unit_at(event.position, 1 - team)
			if man and man.hidden and man.team != team:
				man = null
		return
	var foe := _unit_at(event.position, 1 - team)
	if foe and not foe.hidden:
		_order({"do": "charge", "target": foe.kind, "wing": Command.wing_of(Command.across(team, foe.position.x))})
		return
	var cam: Camera3D = game.cam
	var from := cam.project_ray_origin(event.position)
	var way := cam.project_ray_normal(event.position)
	if way.y > -0.02:
		return
	var y := 0.0
	var at := Vector3.ZERO
	for i in 4:
		at = from + way * ((y - from.y) / way.y)
		y = World.ground(at.x, at.z)
	_order({"do": "move", "side": snappedf(clampf(Command.across(team, at.x), -World.half, World.half), 0.1),
		"ahead": snappedf(clampf(Command.ahead(team, at.z), 2.0 - World.edge, World.edge - 2.0), 0.1)})

func _draw_over() -> void:
	var cam: Camera3D = game.cam
	if cam == null or game.over:
		return
	if man and man.alive() and not cam.is_position_behind(man.position):
		_over.draw_circle(cam.unproject_position(man.position), 9.0, Lobby.GOLD_BRIGHT, false, 2.0)
	if picked.is_empty():
		return
	for u: Unit in game.men:
		if u.team == team and picked.has(u.group) and u.alive() and u.state != "flee" and not cam.is_position_behind(u.position):
			_over.draw_circle(cam.unproject_position(u.position), 4.0, Color(Lobby.GOLD_BRIGHT, 0.8), false, 1.5)
