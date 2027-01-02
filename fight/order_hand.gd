class_name OrderHand extends RefCounted
# The other way to command: the mouse as strategy games have it. Nothing is guessed here. Which button, and whether it was
# dragged, says what is meant; how many men he holds, how long the stroke is and who stands near never change it.
#   left: pick, or sweep a box · right on the ground: go there as you stand · right on an enemy: attack him
#   right and drag: the line they stand on, from its left end to its right, looking away from him who drew it left to right
#   Shift: add to the pick, or do it after the last order · middle: turn the view · Shift+middle: move the view
# F2 changes between this and drawing one stroke (order_sight.gd). Both send the same orders, and so do the AI generals.

const KEPT := "user://controls.cfg"
const DRAG := 14.0         # pixels: less is a click
const ON_HIM := 24.0       # and this near a man is on him
const GOLD := Color(1.0, 0.86, 0.48)

static var _read := false
static var _on := false

var reins: Reins
var _down := Vector2.INF       # where the right button went down
var _from := Vector3.INF
var _to := Vector3.INF
var _foe: Unit = null
var _loose := false            # the second press of a double click: quickly, let the captains arrange it
var _chain: Array = []         # [{who, o}]: what they do afterwards
var _wait_till := {}           # company -> when to look again whether it is done

func _init(of: Reins) -> void:
	reins = of

static func on() -> bool:
	if not _read:
		_read = true
		var kept := ConfigFile.new()
		_on = kept.load(KEPT) == OK and bool(kept.get_value("mouse", "strategy", false))
		if "--strategy-mouse" in OS.get_cmdline_user_args():
			_on = true
	return _on and not Look.touch()

static func swap() -> void:
	_on = not on()
	var kept := ConfigFile.new()
	kept.load(KEPT)
	kept.set_value("mouse", "strategy", _on)
	kept.save(KEPT)

func dragging() -> bool:
	return _down != Vector2.INF and _down.distance_to(reins._pointer) >= DRAG

func let_go() -> void:
	_down = Vector2.INF
	_foe = null

# only a man right under the pointer is meant, and nobody while a line is drawn or Ctrl says the ground
func foe_at(mouse: Vector2) -> Unit:
	if dragging() or reins._armed == "move" or Input.is_key_pressed(KEY_CTRL):
		return null
	var cam: Camera3D = reins.game.cam
	var foe := reins.sight._unit_at(mouse, 1 - reins.team)
	if foe == null or foe.hidden or cam.unproject_position(foe.position + Vector3(0, 0.9, 0)).distance_to(mouse) > ON_HIM:
		return null
	return foe

# ---------------------------------------------------------------- the mouse
# true when the event was his to use
func mouse(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		if reins._drag_mode == "box":
			reins._box_cur = event.position
			return true
		if reins._drag_mode == "form":
			if not reins._pinning():
				var at := reins.sight._ground(event.position)
				if at != Vector3.INF:
					_to = at
			return true
		var name := reins.sight._banner_at(event.position)
		if name == "":
			var hit := reins.sight._unit_at(event.position, reins.team)
			name = hit.group if hit else ""
		reins._hov_group = name
		return false
	if not event is InputEventMouseButton:
		return false
	if event.button_index == MOUSE_BUTTON_LEFT and not event.alt_pressed:
		_left(event)
		return true
	if event.button_index == MOUSE_BUTTON_RIGHT:
		_right(event)
		return true
	return false

func _left(event: InputEventMouseButton) -> void:
	if event.pressed:
		if reins._drag_mode == "form":      # the other button: think better of it
			reins.call_off()
			reins._said = "Called off."
			return
		if reins._armed == "attack":
			var foe := foe_at(event.position)
			if foe == null:
				reins._said = "Click on an enemy."
				return
			reins._armed = ""
			reins._order(reins.sight.attack_on(foe))
			return
		reins._drag_mode = "box"
		reins._box_start = event.position
		reins._box_cur = event.position
		if event.double_click:
			var own := reins.sight._unit_at(event.position, reins.team)
			if own:
				reins._drag_mode = ""
				reins._pick_by_type(own.kind, event.shift_pressed)
		return
	if reins._drag_mode != "box":
		return
	reins._drag_mode = ""
	if reins._box_start.distance_to(event.position) >= DRAG:
		_sweep(Rect2(reins._box_start, event.position - reins._box_start).abs(), event.shift_pressed)
		return
	var name := reins.sight._banner_at(event.position)
	var hit := reins.sight._unit_at(event.position, reins.team) if name == "" else null
	if name != "" or hit:
		reins.man = hit
		reins._toggle(name if name != "" else hit.group, event.shift_pressed)
		return
	var foe := reins.sight._unit_at(event.position, 1 - reins.team)
	if foe and not foe.hidden:
		reins.man = foe      # a look at him; the men stay in hand
	elif not event.shift_pressed:
		reins._clear_pick()

func _sweep(box: Rect2, more: bool) -> void:
	if not more or reins.everyone:
		reins._clear_pick()
	var cam: Camera3D = reins.game.cam
	for u: Unit in reins.game.men:
		if u.team == reins.team and u.alive() and u.state != "flee" and not cam.is_position_behind(u.position) and box.has_point(cam.unproject_position(u.position + Vector3(0, 0.7, 0))):
			reins.picked[u.group] = true

func _right(event: InputEventMouseButton) -> void:
	if event.pressed:
		if reins._drag_mode != "":
			return
		reins._armed = ""
		if not reins.everyone and reins.picked.is_empty():
			reins._said = "Pick men first: click them, or drag a box over them."
			return
		_foe = foe_at(event.position)
		_from = reins.sight._ground(event.position)
		_to = _from
		if _from == Vector3.INF and _foe == null:
			return
		_loose = event.double_click
		_down = event.position
		reins._drag_mode = "form"
		reins._hold_drag()
		return
	if reins._drag_mode != "form" or _down == Vector2.INF:
		return
	var o := {}
	if dragging():
		o = line(_from, _to)
	elif _foe and is_instance_valid(_foe) and _foe.alive() and not _foe.hidden:
		o = reins.sight.attack_on(_foe)
	else:
		var now := reins.sight._ground(event.position)
		if now != Vector3.INF:
			o = go(now)
		elif _from != Vector3.INF:
			o = go(_from)
	reins._ordering = true
	reins.call_off()
	if o.is_empty():
		reins._ordering = false
		reins._for_drag = []
		return
	if event.shift_pressed:
		then(o)
	else:
		reins._order(o)
	reins._ordering = false
	reins._for_drag = []

# ---------------------------------------------------------------- what is meant
func go(at: Vector3) -> Dictionary:
	var o := {"do": "move", "side": reins.sight._side(at), "ahead": reins.sight._ahead(at)}
	if not _loose:
		o.keep = true
	return o

# From the left end of the line to its right, as the men in it will see it. Drawn the other way it looks the other way.
func line(a: Vector3, z: Vector3) -> Dictionary:
	var run := Vector3(z.x - a.x, 0, z.z - a.z)
	if a == Vector3.INF or run.length() < 1.0:
		return {}
	var front := run.normalized().rotated(Vector3.UP, PI / 2)
	var mid := (a + z) / 2.0
	return {"do": "move", "keep": true, "side": reins.sight._side(mid), "ahead": reins.sight._ahead(mid), "width": snappedf(clampf(run.length(), 2.0, 60.0), 0.1),
		"turn": roundi(rad_to_deg(atan2(front.dot(Command.facing(reins.team, PI / 2)), front.dot(Command.facing(reins.team, 0.0)))))}

# ---------------------------------------------------------------- one thing after another
func _names(who: Array) -> Array:
	return reins._group_order.duplicate() if "all" in who else who

func then(o: Dictionary) -> void:
	var who := reins._who()
	if who.is_empty():
		return
	if _chain.size() >= 8:
		reins._said = "Eight orders are lined up already."
		return
	_chain.append({"who": who, "o": o})
	reins._said = "After that: " + reins.wording._fmt_order(o.merged({"who": who}))
	reins._given += 1

# a plain new order to a company ends what it had lined up
func forget(who: Array) -> void:
	var names := _names(who)
	for c: Dictionary in _chain:      # the others of a group keep theirs
		var had := _names(c.who)
		if had.any(func(n: String) -> bool: return n in names):
			c.who = had.filter(func(n: String) -> bool: return n not in names)
	_chain = _chain.filter(func(c: Dictionary) -> bool: return not c.who.is_empty())
	for n: String in names:
		_wait_till[n] = reins.game.battle_time() + 2.0      # the runner has yet to set out

func _busy(names: Array) -> bool:
	for o: Dictionary in reins._wait + reins._riding:
		if _names(o.who).any(func(n: String) -> bool: return n in names):
			return true
	for n: String in names:
		if reins.game.battle_time() < _wait_till.get(n, -1.0):
			return true
		var far := 0
		var men := 0
		for u: Unit in reins.game.companies["%d:%s" % [reins.team, n]].men:
			if not u.alive() or u.safe or u.state == "flee":
				continue
			men += 1
			if u.order == "move" and u.position.distance_to(u.goal) > 2.0:
				far += 1
			elif u.order == "charge" and u.prey != "" and reins.game.companies["%d:%s" % [1 - reins.team, u.prey]].men.any(func(e: Unit) -> bool: return e.alive() and not e.safe and e.state != "flee"):
				far += 1
		if far * 4 > men:      # a straggler or two do not keep the rest waiting
			return true
	return false

func tick() -> void:
	if _chain.is_empty() or reins.game.speed <= 0.0:
		return
	var before := []      # an order waits for every earlier one to any of the same men
	for c: Dictionary in _chain.duplicate():
		var names := _names(c.who)
		if not names.any(func(n: String) -> bool: return n in before) and not _busy(names):
			_chain.erase(c)
			var up := names.filter(func(n: String) -> bool: return reins._state(n) == "up")
			if up and reins._wait.size() < 4:
				var o: Dictionary = c.o.duplicate()
				o.who = c.who if "all" in c.who else up
				reins._wait.append(o)
				preload("res://capture.gd").note_order(reins.game, o)
				for n: String in names:
					_wait_till[n] = reins.game.battle_time() + 2.0
		before.append_array(names)

# ---------------------------------------------------------------- what he sees
func draw() -> void:
	for i in _chain.size():
		_queued(_chain[i], i + 1)
	if reins._drag_mode != "form" or _down == Vector2.INF:
		return
	if not dragging() and _foe:
		return      # those he attacks are lit up already
	var o := line(_from, _to) if dragging() else go(_from)
	if o.is_empty():
		return
	var told := {}
	var all := Vector3.ZERO
	var n := 0
	for name: String in reins._group_order:
		if not reins._told(name):
			continue
		var men: Array[Unit] = []
		for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
			if u.alive() and not u.safe and u.state != "flee":
				men.append(u)
				all += u.position
				n += 1
		if men:
			told[name] = men
	if n == 0:
		return
	var plain := March.sense(reins.game, reins.team, Command.clean(o), told, all / n)
	var spots := Command.places(reins.team, plain, told, all / n)
	var cam: Camera3D = reins.game.cam
	var firsts := {}      # company -> how deep its front rank stands
	for u: Unit in spots:
		firsts[u.group] = minf(firsts.get(u.group, INF), spots[u][1])
	var front_men := 0
	var ranks := {}
	for u: Unit in spots:
		var first: bool = spots[u][1] < firsts[u.group] + 0.3
		front_men += 1 if first else 0
		ranks[roundi((spots[u][1] - firsts[u.group]) * 2.0)] = true
		_ghost(cam, reins.game.on_field(spots[u][0]), first)
	# one bold arrow for each front there is: a line he draws has one
	var shown := {}
	for g in told:
		var mid := Vector3.ZERO
		for u: Unit in told[g]:
			mid += spots[u][0] / told[g].size()
		var face: Vector3 = spots[told[g][0]][4] if spots[told[g][0]].size() > 4 else Command.facing(reins.team, plain.turn)
		if o.has("width"):
			shown = {0: [(_from + _to) / 2.0, face]}
			break
		shown[g] = [mid, face]
	for a: Array in shown.values():
		_arrow(cam, a[0], a[1])
	if o.has("width"):
		_ground_line(cam, _from, _to, 4.0)
		reins.field._say("%s: %d wide, %d deep" % [reins.field._who(), front_men, ranks.size()], GOLD)
	else:
		reins.field._say("%s: %s" % [reins.field._who(), "go here, any way they like" if _loose else "go here as they stand"], GOLD)

func _ghost(cam: Camera3D, at: Vector3, first: bool) -> void:
	at.y = World.ground(at.x, at.z) + 0.05
	if cam.is_position_behind(at):
		return
	var foot := cam.unproject_position(at)
	var head := cam.unproject_position(at + Vector3(0, 1.6, 0))
	var tall := foot.y - head.y
	var col := Color(GOLD, 0.62 if first else 0.34)
	reins._over.draw_line(foot, head + Vector2(0, tall * 0.2), col, clampf(tall * 0.34, 2.0, 16.0))
	reins._over.draw_circle(head, clampf(tall * 0.17, 1.5, 8.0), col)

func _ground_line(cam: Camera3D, a: Vector3, z: Vector3, thick: float) -> void:
	var pts := PackedVector2Array()
	for i in 9:
		var at := a.lerp(z, i / 8.0)
		at.y = World.ground(at.x, at.z) + 0.1
		if cam.is_position_behind(at):
			return
		pts.append(cam.unproject_position(at))
	reins._over.draw_polyline(pts, Color(GOLD, 0.85), thick, true)

func _arrow(cam: Camera3D, mid: Vector3, front: Vector3) -> void:
	var side := front.cross(Vector3.UP)
	var shape := PackedVector2Array()
	for p: Array in [[2.0, -0.45], [5.6, -0.45], [5.6, -1.5], [8.2, 0.0], [5.6, 1.5], [5.6, 0.45], [2.0, 0.45]]:
		var at: Vector3 = mid + front * p[0] + side * p[1]
		at.y = World.ground(at.x, at.z) + 0.12
		if cam.is_position_behind(at):
			return
		shape.append(cam.unproject_position(at))
	if not Geometry2D.triangulate_polygon(shape).is_empty():
		reins._over.draw_colored_polygon(shape, Color(GOLD, 0.8))
	shape.append(shape[0])
	reins._over.draw_polyline(shape, Color(0.1, 0.07, 0.03, 0.8), 1.5, true)

# a numbered mark where a later order will send them
func _queued(c: Dictionary, number: int) -> void:
	var o: Dictionary = c.o
	var at := Vector3(Command.across(reins.team, float(o.side)), 0, Command.ahead(reins.team, float(o.ahead)))
	at.y = World.ground(at.x, at.z) + 0.1
	if reins.game.cam.is_position_behind(at):
		return
	var p: Vector2 = reins.game.cam.unproject_position(at)
	var col := OrderField.ATTACK if o.do == "charge" else GOLD
	reins._over.draw_circle(p, 11.0, Color(0.06, 0.05, 0.04, 0.85))
	reins._over.draw_arc(p, 11.0, 0, TAU, 24, col, 2.0, true)
	reins._over.draw_string(reins._font, p + Vector2(-4, 5), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
