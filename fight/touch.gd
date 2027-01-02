class_name Touch
extends CanvasLayer
# Fingers on a phone or tablet. The camp, the orders and the camera were all made for a
# mouse, so rather than teach each of them about touch, this turns gestures into the mouse
# events they already understand:
#   tap                  -> left click (pick a company, press a button)
#   one-finger drag      -> left drag (box-select, move men in the camp)
#   up or down on a list -> scrolls it (sideways still drags a troop out onto the field)
#   hold still, then lift -> right click (move here, or attack the man under the finger)
#   hold still, then drag -> right drag (draw the line companies should stand on)
#   two fingers          -> pinch to zoom, slide to pan, twist to turn the view
# The keys that have no button elsewhere (pause, speed, plans, camera, menu) get a small bar.
# Only added where a touchscreen is the way in (fight.gd), so desktop play is untouched.

const HOLD := 0.45          # s still before a press counts as a right click
const HOLD_RING_AFTER := 0.12 # s before showing the brass hold-progress ring
const SLOP := 14.0          # px a finger may wander and still be a tap or a hold
const BAR_TOP := 88.0       # under Hud's score banner (matches hud.gd's siege offset)
const BAR_GAP := 6.0

var game: Node              # fight.gd
var _down := {}             # finger index -> where it is now
var _start := Vector2.ZERO  # where the first finger came down
var _since := 0.0           # how long it has been down
var _mode := ""             # "", "left", "right", "scroll", "two"
var _list: ScrollContainer  # the list the finger came down on, if any
var _moved := false         # whether the active finger ever wandered past SLOP
var _hold_blocked := false  # true when touch began on a UI control (never fires hold right-click)
var _pinch := 0.0           # distance between two fingers last frame
var _angle := 0.0           # their angle last frame
var _mid := Vector2.ZERO    # their middle last frame
var _bar: HBoxContainer
var _ring: Control
var _leave_asked := -10000   # ms: when back was last swiped in a running battle
var _pause_btn: Button
var _watch: Array = []
var _all_btns: Array[Button] = []

func _ready() -> void:
	layer = 30
	Input.emulate_mouse_from_touch = false     # we make the mouse events ourselves
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", int(BAR_GAP))
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_END
	add_child(_bar)
	# the order panel has its own pause and speed buttons; these are for watching
	_watch = [
		_button("Pause", func() -> void: game.pause()),
		_button("Slow", func() -> void: game.speed = Reins.slow()),
		_button("1x", func() -> void: game.speed = 1.0),
		_button("Fast", func() -> void: game.speed = 2.5),
		_button("Leave", func() -> void: game.evening._after("menu")),      # whoever leads has Menu beside the speeds, where leaving is one of several
	]
	_pause_btn = _watch[0]
	_button("Plans", func() -> void: game.intent.visible = game.started and not game.intent.visible)
	_button("Follow", func() -> void: game.cam.manual = false)
	get_viewport().size_changed.connect(_layout_bar)
	_layout_bar()

func _button(text: String, then: Callable) -> Button:
	var b := Camp.button(text, then, 0)
	b.custom_minimum_size = Vector2(68.0, 40.0)
	b.focus_mode = Control.FOCUS_NONE
	_bar.add_child(b)
	_all_btns.append(b)
	return b

func _layout_bar() -> void:
	if not is_instance_valid(_bar):
		return
	var vp := get_viewport().get_visible_rect().size
	# Honor notched-screen top insets when running on a phone; default keeps y=88..128.
	var safe_top := 0.0
	if OS.has_feature("mobile"):
		var win_size := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		if win_size.y > 0.0 and safe.position.y > 0:
			safe_top = float(safe.position.y) * (vp.y / win_size.y)
	_bar.offset_top = maxf(BAR_TOP, safe_top + 12.0)
	_bar.offset_bottom = _bar.offset_top + 40.0
	# Shrink buttons cleanly on narrow portrait screens so none clip past the edges.
	var shown := 0
	for b: Button in _all_btns:
		if b.visible:
			shown += 1
	shown = maxi(shown, 1)
	var avail := maxf(240.0, vp.x - 16.0)
	var gap := 4.0 if avail < 500.0 else BAR_GAP
	_bar.add_theme_constant_override("separation", int(gap))
	var w := clampf((avail - gap * float(shown - 1)) / float(shown), 42.0, 72.0)
	for b: Button in _all_btns:
		b.clip_text = true
		b.custom_minimum_size = Vector2(w, 38.0 if avail < 500.0 else 40.0)
		b.add_theme_font_size_override("font_size", 11 if w < 56.0 else 13)

func _draw_ring() -> void:
	if _down.size() != 1 or _mode != "" or _hold_blocked or _since < HOLD_RING_AFTER:
		return
	var p := clampf((_since - HOLD_RING_AFTER) / (HOLD - HOLD_RING_AFTER), 0.0, 1.0)
	var col := Color(0.94, 0.78, 0.47, 0.35 + 0.55 * p)
	_ring.draw_arc(_start, 24.0, -PI * 0.5, -PI * 0.5 + TAU * p, 24, col, 3.0, true)
	_ring.draw_arc(_start, 24.0, 0.0, TAU, 24, Color(0.10, 0.08, 0.05, 0.35), 1.0, true)

func _over_ui(at: Vector2) -> bool:
	if _bar.visible and _bar.get_global_rect().has_point(at):
		return true
	var tree := get_tree()
	if tree == null:
		return false
	for node in tree.root.find_children("*", "CanvasLayer", true, false):
		if node == self or not node.visible:
			continue
		if _hits_control(node, at):
			return true
	return false

func _hits_control(node: Node, at: Vector2) -> bool:
	for child in node.get_children():
		if child is Control and child.visible:
			if child.mouse_filter == Control.MOUSE_FILTER_STOP and (
				child is BaseButton or child is PanelContainer or child is LineEdit
				or child is OptionButton or child is PopupMenu or child is ScrollContainer
			):
				if child.get_global_rect().has_point(at):
					return true
			if _hits_control(child, at):
				return true
		elif child is Node:
			if _hits_control(child, at):
				return true
	return false

func _process(delta: float) -> void:
	# the bar is for the battle; the lobby and the camp have their own buttons
	var was_visible := _bar.visible
	_bar.visible = game != null and game.started and not game.over and not (game.duel and game.duel.is_revealing())
	var watch_changed := false
	if _bar.visible:
		for b: Button in _watch:
			var want := game.reins == null
			if b.visible != want:
				b.visible = want
				watch_changed = true
		_pause_btn.text = "Play" if game.speed == 0.0 else "Pause"
	if was_visible != _bar.visible or watch_changed:
		_layout_bar()
	if _down.size() == 1 and _mode == "" and not _hold_blocked:
		_since += delta
		if _since >= HOLD:
			_mode = "right"
			_mouse_button(MOUSE_BUTTON_RIGHT, true, _start)
			_ring.queue_redraw()
		elif _since >= HOLD_RING_AFTER:
			_ring.queue_redraw()

func _notification(what: int) -> void:
	# Android's back gesture: let go of the picked company, else back to the menu. A swipe
	# from the edge is easy to make by accident, so leaving a running battle takes two.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if game and game.started and not game.over and (game.reins == null or game.reins.idle()):
			var now := Time.get_ticks_msec()
			if now - _leave_asked > 3000:
				_leave_asked = now
				game.hud.say(0, "", "Swipe back again to leave the battle.", "event")
				return
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.physical_keycode = KEY_ESCAPE
		esc.pressed = true
		_send(esc)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if event.pressed:
			_down[event.index] = event.position
			if _down.size() == 1:
				_start = event.position
				_since = 0.0
				_mode = ""
				_moved = false
				_hold_blocked = _over_ui(_start)
				_list = _list_at(_start)
			elif _down.size() == 2:
				var prev: Vector2 = _start
				for idx in _down:
					if idx != event.index:
						prev = _down[idx]
						break
				if _mode == "right" and game and game.reins:
					game.reins.call_off()      # and an order half given is not given
				_let_go(prev)              # a second finger: stop whatever one finger began
				_mode = "two"
				_two_begin()
			_ring.queue_redraw()
		else:
			_down.erase(event.index)
			if event.canceled:
				if _mode != "" and _mode != "two":
					_let_go(event.position)
				if _down.is_empty():
					_mode = ""
					_hold_blocked = false
					_since = 0.0
				_ring.queue_redraw()
				return
			if _mode == "two":
				if _down.is_empty():
					_mode = ""
				return      # the other finger stays part of the two-finger move until it lifts
			if _down.is_empty():
				if _mode == "" and not _moved:
					_mouse_button(MOUSE_BUTTON_LEFT, true, event.position)
					_mouse_button(MOUSE_BUTTON_LEFT, false, event.position)
				else:
					_let_go(_start if (_mode == "right" and not _moved) else event.position)
				_mode = ""
				_hold_blocked = false
				_since = 0.0
				_ring.queue_redraw()
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if not _down.has(event.index):
			return
		_down[event.index] = event.position
		if _mode == "two":
			_two_move()
		elif _down.size() == 1:
			if event.position.distance_to(_start) > SLOP:
				_moved = true
			if _mode == "" and _moved:
				var went: Vector2 = event.position - _start
				if _list and absf(went.y) > absf(went.x):
					_mode = "scroll"
					_list.scroll_vertical -= int(went.y)
				else:
					_mode = "left"
					_mouse_button(MOUSE_BUTTON_LEFT, true, _start)
				_ring.queue_redraw()
			elif _mode == "scroll" and is_instance_valid(_list):
				_list.scroll_vertical -= roundi(event.relative.y)
			if _mode == "left":
				_mouse_move(event.position, event.relative, MOUSE_BUTTON_MASK_LEFT, false)
			elif _mode == "right":
				_mouse_move(event.position, event.relative, MOUSE_BUTTON_MASK_RIGHT, false)

func _let_go(at: Vector2) -> void:
	if _mode == "left":
		_mouse_button(MOUSE_BUTTON_LEFT, false, at)
	elif _mode == "right":
		_mouse_button(MOUSE_BUTTON_RIGHT, false, at)

# the list under a finger that has somewhere to scroll to
func _list_at(at: Vector2) -> ScrollContainer:
	for node in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var list := node as ScrollContainer
		if list.is_visible_in_tree() and list.get_global_rect().has_point(at) and list.get_v_scroll_bar().max_value > list.size.y:
			return list
	return null

func _two() -> Array:
	var v: Array = _down.values()
	return [v[0], v[1]]

func _two_begin() -> void:
	var p := _two()
	_pinch = p[0].distance_to(p[1])
	_angle = (p[1] - p[0]).angle()
	_mid = (p[0] + p[1]) * 0.5

func _two_move() -> void:
	var p := _two()
	var gap: float = p[0].distance_to(p[1])
	var angle: float = (p[1] - p[0]).angle()
	var mid: Vector2 = (p[0] + p[1]) * 0.5
	# pinch: one wheel notch for each 6% the fingers spread or close
	if _pinch > 1.0:
		var ratio := gap / _pinch
		if ratio > 1.06 or ratio < 0.94:
			_mouse_button(MOUSE_BUTTON_WHEEL_UP if ratio > 1.0 else MOUSE_BUTTON_WHEEL_DOWN, true, mid)
			_pinch = gap
	else:
		_pinch = gap
	# twist turns the view (a middle-button drag), sliding both pans it (shift + right drag)
	var turn := wrapf(angle - _angle, -PI, PI)
	if absf(turn) > 0.002:
		_mouse_move(mid, Vector2(-turn * 170.0, 0.0), MOUSE_BUTTON_MASK_MIDDLE, false)
	var slide := mid - _mid
	if slide.length() > 0.5:
		_mouse_move(mid, slide, MOUSE_BUTTON_MASK_RIGHT, true)
	_angle = angle
	_mid = mid

func _mouse_button(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	e.global_position = at
	if pressed and button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	_send(e)

func _mouse_move(at: Vector2, rel: Vector2, mask: int, shift: bool) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.relative = rel
	e.button_mask = mask
	e.shift_pressed = shift
	_send(e)

# Positions are already in the game's own coordinates, so they go straight in rather than
# through Input.parse_input_event, which would scale them for the screen a second time.
# Deferred so the touch that caused them has finished its own trip first.
func _send(e: InputEvent) -> void:
	get_viewport().push_input.call_deferred(e, true)
