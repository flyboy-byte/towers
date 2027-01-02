extends SceneTree
# Impatient-player input exercise: drives real InputEvent mouse and keyboard
# events through Input.parse_input_event across both F2 schemes.
# Never loaded by the game.
# Run:
#   TOWERS_NO_MODELS=1 XDG_DATA_HOME=$(mktemp -d) nice -n 10 \
#     godot --headless --resolution 1600x900 --path fight --script ../scripts/try_input.gd \
#     -- --quick --seed=7 res://armies/wall.json res://armies/hammer.json

var game
var reins: Reins
var _frames := 0
var _phase := "boot"
var _scheme := "one_stroke"
var _ops: Array = []
var _wait_frames := 0
var _failures: Array[String] = []
var _notes: Array[String] = []
var _snap := {}
var _field_a := Vector2(520, 420)
var _field_b := Vector2(960, 420)
var _panel_pt := Vector2(800, 860)
var _started_at := 0

func _init() -> void:
	_started_at = Time.get_ticks_msec()

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	root.size = Vector2i(1600, 900)
	root.content_scale_size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var packed: PackedScene = load("res://main.tscn")
	game = packed.instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	_frames += 1
	if Time.get_ticks_msec() - _started_at > 60000:
		print("TIMEOUT phase=%s ops_left=%d" % [_phase, _ops.size()])
		_finish()
		return true
	if _wait_frames > 0:
		_wait_frames -= 1
		return false
	if _phase == "boot":
		if _frames < 60 or not game or not game.fighting:
			if _frames > 800:
				print("ERROR: game never started fighting")
				return true
			return false
		_seat()
		_build_ops()
		_phase = "run"
		_wait_frames = 6
		return false
	if _phase == "run":
		if _ops.is_empty():
			if _scheme == "one_stroke":
				_scheme = "strategy"
				_key(KEY_F2, true)
				_ops.append({"fn": func(): _key(KEY_F2, false), "wait": 4})
				_build_ops()
			else:
				_phase = "done"
			return false
		var op: Dictionary = _ops.pop_front()
		op.fn.call()
		_wait_frames = int(op.get("wait", 1))
		return false
	_finish()
	return true

func _do(fn: Callable, wait := 1) -> void:
	_ops.append({"fn": fn, "wait": wait})

func _seat() -> void:
	Lobby.leads[0] = 1
	game.led[0] = true
	if game.war == null:
		var lw := LocalWar.new()
		game.war = lw
		game.add_child(lw)
		lw.plans.connect(game._plans)
		lw.answered.connect(game._answer)
		lw.phase("battle")
		var red_groups := {}
		for c: Dictionary in game.companies.values():
			if c.team == 0:
				red_groups[c.name] = {Command.wing_of(Command.across(0, game.centre(0, c.name).x)): true}
		lw.room.groups["red"] = red_groups
	if not game.reins:
		game.reins = Reins.new()
		game.reins.game = game
		game.reins.team = 0
		game.add_child(game.reins)
	reins = game.reins
	game.speed = 0.0
	if OrderHand.on():
		reins.swap_controls()
	_reset_cam()
	print("SEATED team=0 frames=%d clock=%.2f viewport=%s groups=%s" % [
		_frames, game.clock, str(root.get_visible_rect().size), str(reins._group_order)
	])

func _reset_cam() -> void:
	game.cam.manual = true
	game.cam.want = Vector3(0, 0, -10.0)
	game.cam.focus = game.cam.want
	game.cam.drift = Vector3.ZERO
	game.cam.yaw = 0.0
	game.cam.pitch = 0.65
	game.cam.dist = 44.0

func _release_all() -> void:
	for k: int in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_SHIFT, KEY_CTRL, KEY_ALT]:
		if Input.is_key_pressed(k) or Input.is_physical_key_pressed(k):
			_key(k, false)
	for b: int in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if Input.is_mouse_button_pressed(b):
			_mbtn(b, false, reins._pointer)

func _reset_state() -> void:
	_release_all()
	reins.call_off()
	reins._wait.clear()
	reins._clear_pick()
	reins._view = {}
	reins._alarms.clear()
	reins._pace = -1.0
	reins.hand._chain.clear()
	game.speed = 0.0
	_reset_cam()
	if reins.panel:
		_panel_pt = reins.panel.get_global_rect().get_center()
	_move(_field_a, Vector2.ZERO, 0)

func _key(kc: int, pressed: bool, shift := false, alt := false, ctrl := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc as Key
	ev.physical_keycode = kc as Key
	ev.pressed = pressed
	ev.echo = false
	ev.shift_pressed = shift
	ev.alt_pressed = alt
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)

func _mbtn(btn: int, pressed: bool, pos: Vector2, shift := false, alt := false, ctrl := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn as MouseButton
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	ev.shift_pressed = shift
	ev.alt_pressed = alt
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)

func _move(pos: Vector2, rel: Vector2, mask: int, shift := false, alt := false, ctrl := false) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	ev.relative = rel
	ev.button_mask = mask as MouseButtonMask
	ev.shift_pressed = shift
	ev.alt_pressed = alt
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)

func _queue_reset() -> void:
	_do(_reset_state, 2)

func _queue_pick_two() -> void:
	_do(func():
		_key(KEY_1, true)
		_key(KEY_1, false), 1)
	_do(func():
		_key(KEY_SHIFT, true)
		_key(KEY_2, true, true)
		_key(KEY_2, false, true)
		_key(KEY_SHIFT, false), 2)

func _queue_start_drag(from_pt := _field_a, to_pt := _field_b) -> void:
	_do(func(): _move(from_pt, Vector2.ZERO, 0), 1)
	_do(func(): _mbtn(MOUSE_BUTTON_RIGHT, true, from_pt), 1)
	_do(func(): _move(to_pt, to_pt - from_pt, MOUSE_BUTTON_MASK_RIGHT), 2)

func _drag_end() -> Vector3:
	return reins.hand._to if OrderHand.on() else reins._line_cur

func _drag_start() -> Vector3:
	return reins.hand._from if OrderHand.on() else reins._line_start

func _build_ops() -> void:
	_do(func(): print("\n=== SCHEME: %s (OrderHand=%s) ===" % [_scheme, str(OrderHand.on())]), 1)

	# ----------------------------------------------------------
	# 1. Pan + orbit simultaneously
	# ----------------------------------------------------------
	_queue_reset()
	_do(func():
		_snap = {"focus": game.cam.focus, "yaw": game.cam.yaw, "pitch": game.cam.pitch}
		if OrderHand.on():
			_mbtn(MOUSE_BUTTON_MIDDLE, true, _field_a)
		else:
			_key(KEY_SHIFT, true)
			_mbtn(MOUSE_BUTTON_LEFT, true, _field_a, true)
			_mbtn(MOUSE_BUTTON_MIDDLE, true, _field_a, true), 1)
	_do(func():
		if OrderHand.on():
			_move(_field_a + Vector2(60, 0), Vector2(60, 0), MOUSE_BUTTON_MASK_MIDDLE)
		else:
			_move(_field_a + Vector2(80, 40), Vector2(80, 40), MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE, true), 2)
	_do(func():
		_snap["mid_mode"] = reins._drag_mode
		if OrderHand.on():
			_snap["pan_focus"] = game.cam.focus
			_snap["pan_yaw"] = game.cam.yaw
			_key(KEY_ALT, true)
			_move(_field_a + Vector2(120, 30), Vector2(60, 30), MOUSE_BUTTON_MASK_MIDDLE, false, true)
		else:
			_snap["df"] = game.cam.focus.distance_to(_snap.focus)
			_snap["dy"] = absf(game.cam.yaw - _snap.yaw)
			_mbtn(MOUSE_BUTTON_MIDDLE, false, _field_a + Vector2(80, 40), true)
			_mbtn(MOUSE_BUTTON_LEFT, false, _field_a + Vector2(80, 40), true)
			_key(KEY_SHIFT, false), 2)
	_do(func():
		if OrderHand.on():
			var pan_df: float = _snap.pan_focus.distance_to(_snap.focus)
			var alt_df: float = game.cam.focus.distance_to(_snap.pan_focus)
			var alt_dy: float = absf(game.cam.yaw - _snap.pan_yaw)
			_key(KEY_ALT, false)
			_mbtn(MOUSE_BUTTON_MIDDLE, false, _field_a + Vector2(120, 30))
			_log("pan+orbit (MMB then Alt+MMB)", "pan_focus=%.2fm alt_focus=%.2fm alt_yaw=%.3frad" % [pan_df, alt_df, alt_dy], pan_df > 0.5 and alt_df < 0.05 and alt_dy > 0.05)
		else:
			_log("pan+orbit (Shift+LMB + MMB)", "focus_moved=%.2fm yaw_moved=%.3frad drag_mode=%s" % [_snap.df, _snap.dy, _snap.mid_mode], _snap.df > 0.5 and _snap.dy < 0.001), 1)

	# 1b. Orbit (MMB) while dragging a line
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func():
		_snap = {"yaw": game.cam.yaw, "mode": reins._drag_mode}
		_mbtn(MOUSE_BUTTON_MIDDLE, true, _field_b), 1)
	_do(func():
		_move(_field_b + Vector2(80, 0), Vector2(80, 0), MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE), 2)
	_do(func():
		var dy: float = absf(game.cam.yaw - _snap.yaw)
		_snap.dy = dy
		_snap.end = _drag_end()
		_mbtn(MOUSE_BUTTON_MIDDLE, false, _field_b + Vector2(80, 0)), 1)
	_do(func():
		_snap.rested = _drag_end().distance_to(_snap.end)      # the wheel let go, the mouse still: the line must not move
		_move(_field_b + Vector2(110, 0), Vector2(30, 0), MOUSE_BUTTON_MASK_RIGHT), 4)
	_do(func():
		var again: float = _drag_end().distance_to(_snap.end)
		_mbtn(MOUSE_BUTTON_RIGHT, false, _field_b + Vector2(110, 0))
		_log("MMB orbit during line drag", "drag_mode=%s yaw_moved=%.3frad end_moved_at_rest=%.2fm after_aiming_again=%.2fm" % [_snap.mode, _snap.dy, _snap.rested, again], _snap.mode != "" and (_snap.dy < 0.001 or _snap.rested > 0.05 or again < 0.3)), 2)

	# ----------------------------------------------------------
	# 2. WASD during a line drag with a still pointer
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func():
		_snap = {
			"picked": reins.picked.keys(),
			"mode": reins._drag_mode,
			"start": _drag_start(),
			"end_before": _drag_end(),
			"ground_before": reins.sight._ground(_field_b),
			"focus_before": game.cam.focus,
		}
		_key(KEY_W, true)
		_key(KEY_D, true), 20)
	_do(func():
		_key(KEY_W, false)
		_key(KEY_D, false)
		_snap["focus_moved"] = game.cam.focus.distance_to(_snap.focus_before)
		_snap["ground_after"] = reins.sight._ground(_field_b)
		_snap["end_after"] = _drag_end()
		_mbtn(MOUSE_BUTTON_RIGHT, false, _field_b), 2)
	_do(func():
		var g_shift: float = _snap.ground_after.distance_to(_snap.ground_before)
		var e_shift: float = _snap.end_after.distance_to(_snap.end_before)
		var ord: Dictionary = reins._wait[0] if not reins._wait.is_empty() else {}
		var stale: bool = _snap.end_before != Vector3.INF and g_shift > 1.0 and e_shift < 0.1
		_log("WASD mid-drag (still pointer)",
			"mode=%s focus_moved=%.1fm ground_under_ptr_moved=%.1fm preview_end_moved=%.2fm ord_mid=(%s,%s) wait_n=%d" % [
				_snap.mode, _snap.focus_moved, g_shift, e_shift, str(ord.get("side", "?")), str(ord.get("ahead", "?")), reins._wait.size()],
			stale), 1)

	# ----------------------------------------------------------
	# 3. Wheel zoom during a line drag with a still pointer
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func():
		_snap = {
			"mode": reins._drag_mode,
			"dist_before": game.cam.dist,
			"end_before": _drag_end(),
			"ground_before": reins.sight._ground(_field_b),
		}
		for i in 5:
			_mbtn(MOUSE_BUTTON_WHEEL_UP, true, _field_b)
			_mbtn(MOUSE_BUTTON_WHEEL_UP, false, _field_b), 18)
	_do(func():
		_snap["d_dist"] = game.cam.dist - _snap.dist_before
		_snap["ground_after"] = reins.sight._ground(_field_b)
		_snap["end_after"] = _drag_end()
		_mbtn(MOUSE_BUTTON_RIGHT, false, _field_b), 2)
	_do(func():
		var g_shift: float = _snap.ground_after.distance_to(_snap.ground_before)
		var e_shift: float = _snap.end_after.distance_to(_snap.end_before)
		_log("wheel zoom mid-drag (still pointer)",
			"mode=%s d_dist=%.1fm ground_under_ptr_moved=%.1fm preview_end_moved=%.2fm wait_n=%d" % [
				_snap.mode, _snap.d_dist, g_shift, e_shift, reins._wait.size()],
			_snap.end_before != Vector3.INF and g_shift > 0.5 and e_shift < 0.1), 1)

	# ----------------------------------------------------------
	# 4. Release or cancel over bottom order panel
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func():
		_move(_panel_pt, _panel_pt - _field_b, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		var hov := root.gui_get_hovered_control()
		_snap = {
			"mode_before": reins._drag_mode,
			"hovered": str(hov.get_class()) if hov else "none",
			"panel_rect": str(reins.panel.get_global_rect()) if reins.panel else "null",
		}
		_mbtn(MOUSE_BUTTON_RIGHT, false, _panel_pt), 2)
	_do(func():
		_log("release line drag over panel",
			"panel_pt=%s hovered=%s mode=%s->%s wait_n=%d" % [
				str(_panel_pt), _snap.hovered, _snap.mode_before, reins._drag_mode, reins._wait.size()],
			_snap.mode_before != "" and reins._drag_mode != ""), 1)

	# 4b. Left-click cancel over panel while dragging line
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func(): _move(_panel_pt, _panel_pt - _field_b, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		_snap = {"mode_before": reins._drag_mode}
		_mbtn(MOUSE_BUTTON_LEFT, true, _panel_pt)
		_mbtn(MOUSE_BUTTON_LEFT, false, _panel_pt), 2)
	_do(func():
		_log("LMB cancel drag over panel",
			"mode=%s->%s wait_n=%d" % [_snap.mode_before, reins._drag_mode, reins._wait.size()],
			_snap.mode_before != "" and reins._drag_mode != ""), 1)

	# 4c. Release LMB drag (one_stroke by-hand) over panel Button
	_queue_reset()
	_queue_pick_two()
	_do(func():
		if OrderHand.on():
			return
		_move(_field_a, Vector2.ZERO, 0), 1)
	_do(func():
		if OrderHand.on():
			return
		_mbtn(MOUSE_BUTTON_LEFT, true, _field_a), 1)
	_do(func():
		if OrderHand.on():
			return
		_move(_field_b, _field_b - _field_a, MOUSE_BUTTON_MASK_LEFT), 1)
	_do(func():
		if OrderHand.on():
			return
		_move(_panel_pt, _panel_pt - _field_b, MOUSE_BUTTON_MASK_LEFT), 2)
	_do(func():
		if OrderHand.on():
			return
		_snap = {"mode_before": reins._drag_mode}
		_mbtn(MOUSE_BUTTON_LEFT, false, _panel_pt), 2)
	_do(func():
		if OrderHand.on():
			return
		_log("release LMB line drag over panel",
			"mode=%s->%s wait_n=%d" % [_snap.mode_before, reins._drag_mode, reins._wait.size()],
			_snap.mode_before != "" and reins._drag_mode != ""), 1)

	# 4d. F2 mid-drag cleans up drag & speed
	_queue_reset()
	_queue_pick_two()
	_do(func(): game.speed = 1.0, 2)
	_queue_start_drag()
	_do(func():
		_snap = {"mode_before": reins._drag_mode, "speed_before": game.speed}
		_key(KEY_F2, true)
		_key(KEY_F2, false), 2)
	_do(func():
		var after_mode := reins._drag_mode
		var after_speed: float = game.speed
		# Swap back so subsequent tests stay in the current scheme
		_key(KEY_F2, true)
		_key(KEY_F2, false)
		_log("F2 mid-drag cleanup",
			"mode=%s->%s speed=%.2f->%.2f" % [_snap.mode_before, after_mode, _snap.speed_before, after_speed],
			after_mode != "" or absf(after_speed - 1.0) > 0.05), 2)

	# ----------------------------------------------------------
	# 5. Window focus lost mid-drag
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_do(func(): game.speed = 1.0, 2)
	_queue_start_drag()
	_do(func():
		_snap = {"mode_before": reins._drag_mode, "speed_before": game.speed, "pace_before": reins._pace}
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT), 3)
	_do(func():
		_log("focus lost mid-drag",
			"mode=%s->%s speed=%.2f->%.2f pace=%.2f->%.2f wait_n=%d" % [
				_snap.mode_before, reins._drag_mode, _snap.speed_before, game.speed, _snap.pace_before, reins._pace, reins._wait.size()],
			reins._drag_mode != ""), 1)

	# ----------------------------------------------------------
	# 6. Hold Shift mid-drag, then release drag
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func():
		_snap = {"mode_before": reins._drag_mode}
		_key(KEY_SHIFT, true), 1)
	_do(func():
		_mbtn(MOUSE_BUTTON_RIGHT, false, _field_b, true), 1)
	_do(func():
		_key(KEY_SHIFT, false)
		_log("hold Shift then release RMB drag",
			"mode=%s->%s wait_n=%d chain_n=%d" % [_snap.mode_before, reins._drag_mode, reins._wait.size(), reins.hand._chain.size()],
			reins._drag_mode != ""), 1)

	# ----------------------------------------------------------
	# 7. Number key (3) mid-drag switches target company
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_queue_start_drag()
	_do(func():
		_snap = {"picked_before": reins.picked.keys(), "mode_before": reins._drag_mode}
		_key(KEY_3, true)
		_key(KEY_3, false), 1)
	_do(func():
		_snap["picked_after_3"] = reins.picked.keys()
		_snap["mode_after_3"] = reins._drag_mode
		_mbtn(MOUSE_BUTTON_RIGHT, false, _field_b), 2)
	_do(func():
		var who: Array = reins._wait[0].who if not reins._wait.is_empty() else []
		_log("press 3 mid-drag",
			"picked=%s->%s mode=%s->%s ordered_who=%s" % [
				str(_snap.picked_before), str(_snap.picked_after_3), _snap.mode_before, _snap.mode_after_3, str(who)],
			not who.is_empty() and who != _snap.picked_before), 1)

	# ----------------------------------------------------------
	# 8. F (jump to trouble) and V (back), off-screen and on-screen
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_do(func():
		var grp: String = reins._group_order[2]
		reins._alarms[grp] = [game.clock, "12 against 6", game.clock]
		var mid: Vector3 = reins._roll[grp].mid
		game.cam.want = mid + Vector3(55, 0, 35)
		game.cam.focus = game.cam.want
		game.cam.dist = 20.0
		_snap = {"grp": grp, "mid": mid, "want_before": game.cam.want, "picked_before": reins.picked.keys()}, 2)
	_do(func():
		_key(KEY_F, true)
		_key(KEY_F, false), 2)
	_do(func():
		_snap["want_after_f"] = game.cam.want
		_snap["view_saved"] = not reins._view.is_empty()
		_snap["picked_after_f"] = reins.picked.keys()
		_key(KEY_V, true)
		_key(KEY_V, false), 2)
	_do(func():
		var moved_f: float = _snap.want_after_f.distance_to(_snap.want_before)
		var back_err: float = game.cam.want.distance_to(_snap.want_before)
		_log("F jump (off-screen) & V return",
			"grp=%s view_saved=%s moved_f=%.1fm back_err=%.2fm picked=%s->%s" % [
				_snap.grp, str(_snap.view_saved), moved_f, back_err, str(_snap.picked_before), str(_snap.picked_after_f)],
			moved_f < 1.0 or back_err > 0.5), 1)

	# 8b. F while company IS on screen, then V
	_queue_reset()
	_do(func():
		var grp: String = reins._group_order[0]
		reins._alarms[grp] = [game.clock, "hard pressed", game.clock]
		var mid: Vector3 = reins._roll[grp].mid
		game.cam.want = mid + Vector3(4, 0, -2)
		game.cam.focus = game.cam.want
		game.cam.dist = 44.0
		_snap = {"grp": grp, "want_before": game.cam.want}, 2)
	_do(func():
		_key(KEY_F, true)
		_key(KEY_F, false), 2)
	_do(func():
		_snap["moved_f"] = game.cam.want.distance_to(_snap.want_before)
		_snap["view_saved"] = not reins._view.is_empty()
		_key(KEY_V, true)
		_key(KEY_V, false), 2)
	_do(func():
		var v_jump: float = game.cam.want.distance_to(_snap.want_before)
		_log("F (on-screen) then V",
			"moved_f=%.1fm view_saved=%s V_jumped=%.1fm" % [_snap.moved_f, str(_snap.view_saved), v_jump],
			_snap.moved_f < 0.1 and v_jump > 1.0), 1)

	# 8c. F mid-drag switches picked and sends wrong company
	_queue_reset()
	_queue_pick_two()
	_do(func():
		var grp: String = reins._group_order[2]
		reins._alarms[grp] = [game.clock, "12 against 6", game.clock]
		_snap = {"grp": grp, "picked_before": reins.picked.keys()}, 1)
	_queue_start_drag()
	_do(func():
		_key(KEY_F, true)
		_key(KEY_F, false), 1)
	_do(func():
		_snap["picked_after_f"] = reins.picked.keys()
		_snap["mode_after_f"] = reins._drag_mode
		_mbtn(MOUSE_BUTTON_RIGHT, false, _field_b), 2)
	_do(func():
		var who: Array = reins._wait[0].who if not reins._wait.is_empty() else []
		_log("F mid-drag then release",
			"picked=%s->%s mode=%s ordered_who=%s" % [str(_snap.picked_before), str(_snap.picked_after_f), _snap.mode_after_f, str(who)],
			who == [_snap.grp]), 1)

	# ----------------------------------------------------------
	# 9. Clean line order -> game.input_log (unpaused delivery check)
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_do(func(): _snap = {"log_before": game.input_log.size(), "bt_start": game.battle_time()}, 1)
	_queue_start_drag()
	_do(func(): _mbtn(MOUSE_BUTTON_RIGHT, false, _field_b), 2)
	_do(func():
		_snap["wait_n"] = reins._wait.size()
		game.speed = 1.0, 2)
	_do(_poll_input_log, 2)

	# ----------------------------------------------------------
	# 10. C1-a: Still-mouse line drag, WASD until enemy under pointer,
	#     compare preview vs submitted order
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_do(func():
		var foe := _find_enemy()
		var foe_pos: Vector3 = foe.position
		# Frame camera so foe is clearly north (ahead on screen) of centre; drag stays on open ground south of foe.
		game.cam.manual = true
		game.cam.yaw = 0.0
		game.cam.pitch = 0.65
		game.cam.dist = 34.0
		game.cam.want = Vector3(foe_pos.x, 0.0, foe_pos.z - 10.0)
		game.cam.focus = game.cam.want
		game.cam.drift = Vector3.ZERO
		_snap = {"foe": foe, "drag_a": Vector2(560, 450), "drag_b": Vector2(800, 450), "polls": 0}, 3)
	_do(func(): _move(_snap.drag_a, Vector2.ZERO, 0), 1)
	_do(func(): _mbtn(MOUSE_BUTTON_RIGHT, true, _snap.drag_a), 1)
	_do(func(): _move(_snap.drag_b, _snap.drag_b - _snap.drag_a, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		_snap["end_before"] = _drag_end()
		_snap["hov_before"] = reins._hov_foe != null
		_snap["preview_before"] = _preview_kind()
		_key(KEY_W, true), 1)
	_do(_poll_enemy_under_ptr, 2)

	# ----------------------------------------------------------
	# 11. C1-b: Stroke ending 3.5m beside enemy (open ground),
	#     and stroke passing 1.5m near enemy then continuing 5.5m past
	# ----------------------------------------------------------
	_queue_reset()
	_queue_pick_two()
	_do(func():
		var foe := _find_enemy()
		var p: Vector3 = foe.position
		game.cam.manual = true
		game.cam.yaw = 0.0
		game.cam.pitch = 0.65
		game.cam.dist = 34.0
		game.cam.want = p
		game.cam.focus = p
		game.cam.drift = Vector3.ZERO
		_snap = {"foe": foe}, 3)
	_do(func():
		var p: Vector3 = _snap.foe.position
		var cam: Camera3D = game.cam
		_snap["pt_start"] = cam.unproject_position(p + Vector3(-12.0, 0.0, 0.0))
		_snap["pt_beside"] = cam.unproject_position(p + Vector3(-3.5, 0.0, 0.0))
		_move(_snap.pt_start, Vector2.ZERO, 0), 1)
	_do(func(): _mbtn(MOUSE_BUTTON_RIGHT, true, _snap.pt_start), 1)
	_do(func(): _move(_snap.pt_beside, _snap.pt_beside - _snap.pt_start, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		_snap["hov_foe"] = reins._hov_foe != null
		_snap["dist_to_foe"] = reins.sight._ground(_snap.pt_beside).distance_to(_snap.foe.position)
		_mbtn(MOUSE_BUTTON_RIGHT, false, _snap.pt_beside), 2)
	_do(func():
		var ord: Dictionary = reins._wait[0] if not reins._wait.is_empty() else {}
		_log("stroke ending 3.5m beside enemy",
			"dist=%.2fm hov_foe=%s ord_do=%s ord=%s" % [
				float(_snap.dist_to_foe), str(_snap.hov_foe), str(ord.get("do", "none")), str(ord)],
			str(ord.get("do", "")) == "charge"), 1)

	# 11b. Pass 1.5m near enemy, continue 5.5m past (total end dist > 4.5m BY_THEM)
	_queue_reset()
	_queue_pick_two()
	_do(func():
		var foe := _find_enemy()
		var p: Vector3 = foe.position
		game.cam.manual = true
		game.cam.yaw = 0.0
		game.cam.pitch = 0.65
		game.cam.dist = 34.0
		game.cam.want = p
		game.cam.focus = p
		game.cam.drift = Vector3.ZERO
		_snap = {"foe": foe}, 3)
	_do(func():
		var p: Vector3 = _snap.foe.position
		var cam: Camera3D = game.cam
		_snap["pt_start"] = cam.unproject_position(p + Vector3(-10.0, 0.0, 1.5))
		_snap["pt_near"] = cam.unproject_position(p + Vector3(0.0, 0.0, 1.5))
		_snap["pt_past"] = cam.unproject_position(p + Vector3(5.5, 0.0, 1.5))
		_move(_snap.pt_start, Vector2.ZERO, 0), 1)
	_do(func(): _mbtn(MOUSE_BUTTON_RIGHT, true, _snap.pt_start), 1)
	_do(func(): _move(_snap.pt_near, _snap.pt_near - _snap.pt_start, MOUSE_BUTTON_MASK_RIGHT), 1)
	_do(func(): _move(_snap.pt_past, _snap.pt_past - _snap.pt_near, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		_snap["hov_foe"] = reins._hov_foe != null
		_snap["end_dist"] = reins.sight._ground(_snap.pt_past).distance_to(_snap.foe.position)
		_mbtn(MOUSE_BUTTON_RIGHT, false, _snap.pt_past), 2)
	_do(func():
		var ord: Dictionary = reins._wait[0] if not reins._wait.is_empty() else {}
		_log("stroke passing 1.5m near enemy, ending 5.7m past",
			"end_dist=%.2fm hov_foe=%s ord_do=%s ord=%s" % [
				float(_snap.end_dist), str(_snap.hov_foe), str(ord.get("do", "none")), str(ord)],
			str(ord.get("do", "")) == "charge"), 1)

func _find_enemy() -> Unit:
	# Pick an isolated enemy (edge of line) so distance tests are clean.
	var best: Unit = null
	for u: Unit in game.men:
		if u.team == 1 and u.alive() and not u.hidden and u.state != "flee":
			if best == null or u.position.x < best.position.x:
				best = u
	return best

func _preview_kind() -> String:
	if OrderHand.on():
		if reins.hand.dragging():
			return "line"
		return "attack" if reins.hand._foe != null else "move"
	if reins._hov_foe != null:
		return "attack"
	var p: Dictionary = reins.sight._line_order_preview()
	return str(p.get("order", {}).get("do", "none"))

func _poll_enemy_under_ptr() -> void:
	var foe: Unit = _snap.foe
	var cam: Camera3D = game.cam
	var pt: Vector2 = _snap.drag_b
	var sp: Vector2 = cam.unproject_position(foe.position + Vector3(0, 0.9, 0))
	var d_px: float = sp.distance_to(pt)
	var polls: int = int(_snap.get("polls", 0))
	if d_px > 24.0 and polls < 80:
		# Steer toward foe with W/S? Camera yaw=0 looks toward +Z, so W moves focus toward +Z.
		_snap["polls"] = polls + 1
		_ops.push_front({"fn": _poll_enemy_under_ptr, "wait": 2})
		return
	_key(KEY_W, false)
	var ground_now: Vector3 = reins.sight._ground(pt)
	var end_now: Vector3 = _drag_end()
	var hov_now: bool = reins._hov_foe != null
	var prev_now: String = _preview_kind()
	_mbtn(MOUSE_BUTTON_RIGHT, false, pt)
	_snap["d_px"] = d_px
	_snap["ground_now"] = ground_now
	_snap["end_now"] = end_now
	_snap["hov_now"] = hov_now
	_snap["prev_now"] = prev_now
	_ops.push_front({"fn": _report_c1a, "wait": 2})

func _report_c1a() -> void:
	var ord: Dictionary = reins._wait[0] if not reins._wait.is_empty() else {}
	var end_drift: float = _snap.end_now.distance_to(_snap.end_before)
	var g_drift: float = _snap.ground_now.distance_to(_snap.end_before)
	var mismatch: bool = (_snap.prev_now == "attack" and str(ord.get("do", "")) != "charge") \
		or (_snap.prev_now in ["move", "line"] and str(ord.get("do", "")) == "charge") \
		or (g_drift > 2.0 and end_drift < 0.1)
	_log("C1-a WASD to enemy mid-drag",
		"foe_d=%.1fpx g_shift=%.1fm drag_end_shift=%.2fm hov=%s->%s prev=%s->%s ord=%s" % [
			float(_snap.d_px), g_drift, end_drift, str(_snap.hov_before), str(_snap.hov_now),
			_snap.preview_before, _snap.prev_now, str(ord)],
		mismatch)

func _poll_input_log() -> void:
	var added: int = game.input_log.size() - int(_snap.log_before)
	var polls: int = int(_snap.get("polls", 0))
	if added < 1 and polls < 120:
		_snap["polls"] = polls + 1
		_ops.push_front({"fn": _poll_input_log, "wait": 10})
		return
	game.speed = 0.0
	var last = game.input_log[-1] if added > 0 else {}
	_log("clean line order -> input_log",
		"wait_had=%d bt_delta=%.2fs input_log_added=%d last=%s" % [_snap.wait_n, game.battle_time() - float(_snap.bt_start), added, str(last)],
		_snap.wait_n != 1 or added < 1)

func _log(label: String, detail: String, hit: bool) -> void:
	var tag := "HIT " if hit else "INFO"
	var line := "[%s][%s] %s: %s" % [_scheme, tag, label, detail]
	print(line)
	if hit:
		_failures.append(line)
	else:
		_notes.append(line)

func _finish() -> void:
	print("\n=== SUMMARY: %d HIT(s) ===" % _failures.size())
	for f in _failures:
		print("  " + f)
	quit(0)
