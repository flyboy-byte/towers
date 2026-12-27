class_name Touch
extends CanvasLayer
# Fingers on a phone or tablet. The camp, the orders and the camera were all made for a
# mouse, so rather than teach each of them about touch, this turns gestures into the mouse
# events they already understand:
#   tap                  -> left click (pick a company, press a button)
#   one-finger drag      -> left drag (box-select, move men in the camp)
#   hold still, then lift -> right click (move here, or attack the man under the finger)
#   hold still, then drag -> right drag (draw the line companies should stand on)
#   two fingers          -> pinch to zoom, slide to pan, twist to turn the view
# The keys that have no button elsewhere (pause, speed, plans, camera, menu) get a small bar.
# Only added where a touchscreen is the way in (fight.gd), so desktop play is untouched.

const HOLD := 0.45          # s still before a press counts as a right click
const SLOP := 14.0          # px a finger may wander and still be a tap or a hold
const BAR_GAP := 10.0

var game: Node              # fight.gd
var _down := {}             # finger index -> where it is now
var _start := Vector2.ZERO  # where the first finger came down
var _since := 0.0           # how long it has been down
var _mode := ""             # "", "left", "right", "two"
var _pinch := 0.0           # distance between two fingers last frame
var _angle := 0.0           # their angle last frame
var _mid := Vector2.ZERO    # their middle last frame
var _bar: HBoxContainer
var _pause_btn: Button
var _watch: Array = []

func _ready() -> void:
	layer = 30
	Input.emulate_mouse_from_touch = false     # we make the mouse events ourselves
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 6)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.position.y += 88.0       # under the score banner
	add_child(_bar)
	# the order panel has its own pause and speed buttons; these are for watching
	_watch = [
		_button("Pause", func() -> void: game.speed = 0.0 if game.speed > 0.0 else 1.0),
		_button("Slow", func() -> void: game.speed = 0.3),
		_button("1x", func() -> void: game.speed = 1.0),
		_button("Fast", func() -> void: game.speed = 2.5),
	]
	_pause_btn = _watch[0]
	_button("Plans", func() -> void: game.intent.visible = game.started and not game.intent.visible)
	_button("Follow", func() -> void: game.cam.manual = false)
	_button("Menu", func() -> void: game.call("_after", "menu"))

func _button(text: String, then: Callable) -> Button:
	var b := Camp.button(text, then, 0)
	b.custom_minimum_size = Vector2(72.0, 40.0)
	b.focus_mode = Control.FOCUS_NONE
	_bar.add_child(b)
	return b

func _process(delta: float) -> void:
	# the bar is for the battle; the lobby and the camp have their own buttons
	_bar.visible = game != null and game.started and not game.over
	if _bar.visible:
		for b: Button in _watch:
			b.visible = game.reins == null
		_pause_btn.text = "Play" if game.speed == 0.0 else "Pause"
	if _down.size() == 1 and _mode == "":
		_since += delta
		if _since >= HOLD:
			_mode = "right"
			_mouse_button(MOUSE_BUTTON_RIGHT, true, _start)

func _notification(what: int) -> void:
	# Android's back gesture: let go of the picked company, else back to the menu
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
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
			elif _down.size() == 2:
				_let_go(_start)            # a second finger: stop whatever one finger began
				_mode = "two"
				_two_begin()
		else:
			_down.erase(event.index)
			if _mode == "two":
				if _down.is_empty():
					_mode = ""
				return      # the other finger stays part of the two-finger move until it lifts
			if _down.is_empty():
				if _mode == "":
					_mouse_button(MOUSE_BUTTON_LEFT, true, event.position)
					_mouse_button(MOUSE_BUTTON_LEFT, false, event.position)
				else:
					_let_go(event.position)
				_mode = ""
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if not _down.has(event.index):
			return
		_down[event.index] = event.position
		if _mode == "two":
			_two_move()
		elif _down.size() == 1:
			if _mode == "" and event.position.distance_to(_start) > SLOP:
				_mode = "left"
				_mouse_button(MOUSE_BUTTON_LEFT, true, _start)
			if _mode == "left":
				_mouse_move(event.position, event.relative, MOUSE_BUTTON_MASK_LEFT, false)
			elif _mode == "right":
				_mouse_move(event.position, event.relative, MOUSE_BUTTON_MASK_RIGHT, false)

func _let_go(at: Vector2) -> void:
	if _mode == "left":
		_mouse_button(MOUSE_BUTTON_LEFT, false, at)
	elif _mode == "right":
		_mouse_button(MOUSE_BUTTON_RIGHT, false, at)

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
