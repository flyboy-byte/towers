extends SceneTree
# Impatient-player placing exercise: real mouse and key events in the camp, then Ready.
# Never loaded by the game.
# Run:
#   TOWERS_NO_MODELS=1 XDG_DATA_HOME=$(mktemp -d) nice -n 10 \
#     godot --headless --resolution 1600x900 --path fight --script ../scripts/try_camp.gd \
#     -- --local --seed=7

var game
var camp: Camp
var _frames := 0
var _phase := "boot"
var _scheme := "one_stroke"
var _ops: Array = []
var _wait_frames := 0
var _failures: Array[String] = []
var _notes: Array[String] = []
var _snap := {}
var _started_at := 0
var _shop_pt := Vector2(80, 220)

func _init() -> void:
	_started_at = Time.get_ticks_msec()

func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	root.size = Vector2i(1600, 900)
	root.content_scale_size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	game = load("res://main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	_frames += 1
	if Time.get_ticks_msec() - _started_at > 120000:
		print("TIMEOUT phase=%s ops_left=%d started=%s fighting=%s camp=%s" % [_phase, _ops.size(), str(game.started), str(game.fighting), str(game.camp != null)])
		_finish()
		return true
	if _wait_frames > 0:
		_wait_frames -= 1
		return false
	if _phase == "boot":
		if _frames < 40 or game.lobby == null or game.war == null:
			if _frames > 400:
				print("ERROR: lobby never opened")
				return true
			return false
		_open_camp()
		_phase = "shop"
		_wait_frames = 8
		return false
	if _phase == "shop":
		if game.camp == null or game.camp.offer.is_empty():
			if _frames > 700:
				print("ERROR: camp never opened")
				return true
			return false
		camp = game.camp
		_build_ops()
		_phase = "run"
		_wait_frames = 6
		return false
	if _phase == "run":
		if camp != null and not _alive() and _scheme == "one_stroke":
			print("ERROR: camp closed during exercise")
			_finish()
			return true
		if _ops.is_empty():
			if _scheme == "one_stroke":
				_scheme = "strategy"
				_key(KEY_F2, true)
				_ops.append({"fn": func(): _key(KEY_F2, false), "wait": 4})
				_build_scheme_ops()
			else:
				_phase = "ready"
			return false
		var op: Dictionary = _ops.pop_front()
		op.fn.call()
		_wait_frames = int(op.get("wait", 1))
		return false
	if _phase == "ready":
		_ready_and_face()
		_phase = "battle"
		_wait_frames = 4
		return false
	if _phase == "battle":
		if not game.started or game.reins == null:
			return false
		_check_battle_face()
		_finish()
		return true
	_finish()
	return true

func _do(fn: Callable, wait := 1) -> void:
	_ops.append({"fn": fn, "wait": wait})

func _alive() -> bool:
	return camp != null and is_instance_valid(camp) and game.camp == camp

func _open_camp() -> void:
	if game.front:
		Front.seen = true
		Front.going = true
		game.front.queue_free()
		game.front = null
	game.lobby.visible = true
	Lobby.leads[0] = 1
	Lobby.leads[1] = 0
	game.evening._tell_leads()
	game.evening.flowing = true
	game.lobby.camp.emit(0)

func _flush() -> void:
	Input.flush_buffered_events()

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
	_flush()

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
	_flush()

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
	_flush()

func _click(pos: Vector2, shift := false) -> void:
	_move(pos, Vector2.ZERO, 0, shift)
	_mbtn(MOUSE_BUTTON_LEFT, true, pos, shift)
	_mbtn(MOUSE_BUTTON_LEFT, false, pos, shift)

func _shop_click(kind: String) -> void:
	var b: Button = camp.screen._rows.get(kind)
	if b == null:
		print("NO SHOP ", kind)
		return
	_scroll_to(b)
	_click(b.get_global_rect().get_center())

func _work_btn(kind: String) -> Button:
	var tip := str(camp.offer.works.get(kind, ""))
	var found: Array[Button] = []
	_walk_btns(camp, found)
	for b in found:
		if b.tooltip_text == tip:
			return b
	return null

func _scroll_to(c: Control) -> void:
	var n: Node = c
	while n:
		if n is ScrollContainer:
			(n as ScrollContainer).ensure_control_visible(c)
			return
		n = n.get_parent()

func _walk_btns(n: Node, found: Array[Button]) -> void:
	if n is Button:
		found.append(n)
	for c in n.get_children():
		_walk_btns(c, found)

func _unit_pt(idx: int) -> Vector2:
	if idx < 0 or idx >= camp._crew.size() or camp._crew[idx].is_empty():
		return Vector2(800, 450)
	var u: Unit = camp._crew[idx][camp._crew[idx].size() / 2]
	return game.cam.unproject_position(u.position + Vector3(0, 0.9, 0))

func _bring_into_view() -> void:
	if camp._crew.is_empty():
		return
	var mid := Vector3.ZERO
	var n := 0
	for i in mini(2, camp._crew.size()):
		for u: Unit in camp._crew[i]:
			mid += u.position
			n += 1
	if n == 0:
		return
	mid /= float(n)
	game.cam.want = mid
	game.cam.focus = mid
	game.cam.manual = true
	game.cam._pose()

func _open_pt(prefer := Vector2(780, 500)) -> Vector2:
	for y in range(int(prefer.y), 220, -20):
		for x in range(int(prefer.x), 1500, 30):
			var p := Vector2(x, y)
			if camp.sight._hit_unit(p) < 0 and camp.sight._hit_work(p) < 0 and camp.sight._ground(p) != Vector3.INF:
				_move(p, Vector2.ZERO, 0)
				if root.gui_get_hovered_control() == null:
					return p
	return prefer

func _army_mark() -> String:
	return JSON.stringify({"units": camp.units, "works": camp.works, "rules": camp.rules})

func _pick_two() -> void:
	_bring_into_view()
	var ids: Array[int] = []
	for i in camp.units.size():
		var p := _unit_pt(i)
		if p.x > 280.0 and p.x < 1520.0 and p.y > 70.0 and p.y < 840.0 and camp.sight._hit_unit(p) == i:
			ids.append(i)
		if ids.size() == 2:
			break
	if ids.size() < 2:
		_bring_into_view()
		ids.clear()
		for i in camp.units.size():
			var p := _unit_pt(i)
			if p.x > 280.0 and p.x < 1520.0 and p.y > 70.0 and p.y < 840.0:
				ids.append(i)
			if ids.size() == 2:
				break
	if ids.size() < 2:
		ids = [0, mini(1, camp.units.size() - 1)]
	_click(_unit_pt(ids[0]))
	_click(_unit_pt(ids[1]), true)

func _build_ops() -> void:
	_do(func(): print("\n=== CAMP SCHEME: %s (OrderHand=%s) units=%d ===" % [_scheme, str(OrderHand.on()), camp.units.size()]), 1)
	_do(func():
		_shop_click("shield")
		_shop_click("spearman"), 3)
	_do(func():
		_log("shop adds two companies", "units=%d groups=%s" % [camp.units.size(), str(camp.units.map(func(u): return u.group))], camp.units.size() < 2), 1)
	_build_scheme_ops()

func _build_scheme_ops() -> void:
	_do(func():
		camp._reset_view()
		_bring_into_view()
		print("\n=== CAMP SCHEME: %s (OrderHand=%s) units=%s ===" % [_scheme, str(OrderHand.on()), str(camp.units.map(func(u): return u.group))]), 3)

	_do(func():
		_click(_unit_pt(0)), 2)
	_do(func():
		_click(_unit_pt(1), true), 2)
	_do(func():
		_log("pick two companies", "sel=%s hits=%s,%s" % [str(camp._sel_units), str(camp.sight._hit_unit(_unit_pt(0))), str(camp.sight._hit_unit(_unit_pt(1)))], camp._sel_units.size() < 2), 1)

	_do(func():
		_pick_two()
		_snap = {"mark": _army_mark(), "pt": _unit_pt(0)}
		_move(_snap.pt, Vector2.ZERO, 0)
		_mbtn(MOUSE_BUTTON_LEFT, true, _snap.pt)
		_move(_snap.pt + Vector2(5, 2), Vector2(5, 2), MOUSE_BUTTON_MASK_LEFT)
		_mbtn(MOUSE_BUTTON_LEFT, false, _snap.pt + Vector2(5, 2)), 2)
	_do(func():
		_log("click with a small jitter", "moved=%s" % str(_army_mark() != _snap.mark), _army_mark() != _snap.mark), 1)

	_do(func():
		_pick_two()
		var a := _open_pt(Vector2(700, 520))
		var b := a + Vector2(80, 200)
		_snap = {"before": _army_mark(), "a": a, "b": b, "yaw": game.cam.yaw, "dist": game.cam.dist}
		_move(a, Vector2.ZERO, 0)
		_mbtn(MOUSE_BUTTON_RIGHT, true, a), 1)
	_do(func():
		_move(_snap.b, _snap.b - _snap.a, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		_snap["mode"] = camp._drag_mode
		_snap["preview0"] = camp.sight._line_preview()
		_snap["end_before"] = camp._line_cur
		_mbtn(MOUSE_BUTTON_WHEEL_UP, true, _snap.b)
		_mbtn(MOUSE_BUTTON_WHEEL_UP, false, _snap.b)
		_key(KEY_W, true), 12)
	_do(func():
		_key(KEY_W, false), 40)
	_do(func():
		_snap["end_after"] = camp._line_cur
		_mbtn(MOUSE_BUTTON_MIDDLE, true, _snap.b)
		_move(_snap.b + Vector2(50, 0), Vector2(50, 0), MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE), 2)
	_do(func():
		_snap["yaw_moved"] = absf(game.cam.yaw - float(_snap.yaw))
		_snap["pin_end"] = camp._line_cur
		_mbtn(MOUSE_BUTTON_MIDDLE, false, _snap.b + Vector2(50, 0)), 4)
	_do(func():
		_snap["rested"] = camp._line_cur.distance_to(_snap.pin_end)
		_move(_snap.b + Vector2(80, 0), Vector2(30, 0), MOUSE_BUTTON_MASK_RIGHT), 3)
	_do(func():
		_snap["aimed"] = camp._line_cur.distance_to(_snap.pin_end)
		_snap["preview"] = camp.sight._line_preview()
		_mbtn(MOUSE_BUTTON_RIGHT, false, _snap.b + Vector2(80, 0)), 2)
	_do(func():
		var prev: Dictionary = _snap.preview
		var turn := float(prev.get("turn", 0.0))
		var stood := true
		if prev.has("entries"):
			for e: Dictionary in prev.entries:
				if absf(float(camp.units[e.idx].get("turn", 0.0)) - float(e.turn)) > 1.5:
					stood = false
				if Vector2(camp.units[e.idx].x, camp.units[e.idx].z).distance_to(Vector2(e.x, e.z)) > 0.3:
					stood = false
		else:
			stood = false
		var end_follows: bool = _snap.end_before != Vector3.INF and _snap.end_after != Vector3.INF and _snap.end_before.distance_to(_snap.end_after) > 0.4
		_snap["drew_turn"] = turn
		_log("angled line, zoom/pan/orbit while drawing",
			"mode=%s turn=%.1f stood=%s end_follows=%s yaw_moved=%.3f rested=%.2f aimed=%.2f dist=%.1f->%.1f" % [
				_snap.mode, turn, str(stood), str(end_follows), _snap.yaw_moved, _snap.rested, _snap.aimed, _snap.dist, game.cam.dist],
			_snap.mode != "line" or absf(turn) < 5.0 or not stood or not end_follows or _snap.yaw_moved < 0.05 or float(_snap.rested) > 0.05 or float(_snap.aimed) < 0.3), 1)

	_do(func():
		_snap = {"mark": _army_mark()}
		_pick_two()
		var a: Vector2 = _snap.get("a", Vector2(700, 520))
		var b: Vector2 = _snap.get("b", Vector2(920, 610))
		_mbtn(MOUSE_BUTTON_RIGHT, true, a)
		_move(b, b - a, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		if camp._drag_mode != "":
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
		_mbtn(MOUSE_BUTTON_RIGHT, false, _snap.get("b", Vector2(920, 610))), 2)
	_do(func():
		_log("Esc cancels a line", "mode=%s same=%s" % [camp._drag_mode, str(_army_mark() == _snap.mark)], camp._drag_mode != "" or _army_mark() != _snap.mark), 1)

	_do(func():
		_pick_two()
		var a: Vector2 = _snap.get("a", Vector2(700, 520))
		var b: Vector2 = _snap.get("b", Vector2(920, 610))
		_mbtn(MOUSE_BUTTON_RIGHT, true, a)
		_move(b, b - a, MOUSE_BUTTON_MASK_RIGHT), 1)
	_do(func():
		_move(_shop_pt, _shop_pt - Vector2(920, 610), MOUSE_BUTTON_MASK_RIGHT), 1)
	_do(func():
		_snap = {"mode": camp._drag_mode, "hover": str(root.gui_get_hovered_control())}
		_mbtn(MOUSE_BUTTON_RIGHT, false, _shop_pt), 2)
	_do(func():
		_log("release line over shop", "mode=%s->%s hover=%s" % [_snap.mode, camp._drag_mode, _snap.hover], camp._drag_mode != "" or _snap.mode != "line"), 1)

	_do(func():
		_pick_two()
		var a: Vector2 = Vector2(700, 520)
		var b: Vector2 = Vector2(920, 610)
		_mbtn(MOUSE_BUTTON_RIGHT, true, a)
		_move(b, b - a, MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		_snap = {"mode": camp._drag_mode, "mark": _army_mark()}
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		root.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT), 3)
	_do(func():
		var stuck: bool = camp._drag_mode != ""
		_mbtn(MOUSE_BUTTON_RIGHT, false, Vector2(920, 610))
		_log("focus lost mid-drag", "mode=%s->%s stuck=%s same=%s" % [_snap.mode, camp._drag_mode, str(stuck), str(_army_mark() == _snap.mark)],
			_snap.mode != "line" or stuck), 1)

	_do(func():
		_pick_two()
		_snap = {"mark": _army_mark(), "groups": camp.units.map(func(u): return [u.group, u.type]), "sel": camp._sel_units.duplicate()}, 2)
	_do(func():
		_snap["sel"] = camp._sel_units.duplicate()
		if camp.screen._multi_join_btn and camp.screen._multi_join_btn.is_visible_in_tree():
			_click(camp.screen._multi_join_btn.get_global_rect().get_center())
		else:
			camp._join_selected(), 2)
	_do(func():
		_snap["merged_mark"] = _army_mark()
		_snap["merged"] = camp.units.map(func(u): return u.group)
		if camp.screen._multi_join_btn:
			_click(camp.screen._multi_join_btn.get_global_rect().get_center())
		else:
			camp._join_selected()
		_snap["split"] = camp.units.map(func(u): return u.group)
		_key(KEY_CTRL, true, false, false, true)
		_key(KEY_Z, true, false, false, true)
		_key(KEY_Z, false, false, false, true)
		_key(KEY_CTRL, false), 2)
	_do(func():
		var undo_split: bool = _army_mark() == _snap.merged_mark
		_key(KEY_CTRL, true, false, false, true)
		_key(KEY_Z, true, false, false, true)
		_key(KEY_Z, false, false, false, true)
		_key(KEY_CTRL, false)
		var merged_ok: bool = _snap.sel.size() >= 2 and _snap.merged.size() > int(_snap.sel[0]) and _snap.merged[int(_snap.sel[0])] == _snap.merged[int(_snap.sel[1])]
		var split_ok: bool = _snap.split.size() >= 2 and _snap.split[0] != _snap.split[1]
		_log("merge, split, undo",
			"sel=%s before=%s merged=%s split=%s undo_split=%s undo_merge=%s" % [str(_snap.sel), str(_snap.groups), str(_snap.merged), str(_snap.split), str(undo_split), str(_army_mark() == _snap.mark)],
			not merged_ok or not split_ok or not undo_split or _army_mark() != _snap.mark), 1)

	_do(func():
		_snap = {"n": camp.units.size(), "works": camp.works.size()}
		_shop_click("archer")
		if _work_btn("stakes") == null and camp.screen._works_head:      # the field works are folded until wanted
			_scroll_to(camp.screen._works_head), 3)
	_do(func():
		if _work_btn("stakes") == null and camp.screen._works_head:
			_click(camp.screen._works_head.get_global_rect().get_center()), 3)
	_do(func():
		var sb := _work_btn("stakes")
		if sb:
			_scroll_to(sb), 3)
	_do(func():
		var sb := _work_btn("stakes")
		if sb:
			_scroll_to(sb)
			_click(sb.get_global_rect().get_center()), 3)
	_do(func():
		if camp.works.is_empty():
			_log("shop adds men and stakes", "units=%d works=%d" % [camp.units.size(), camp.works.size()], true)
			return
		camp._sel_work = camp.works.size() - 1
		camp._sel_units.clear()
		_snap["turn0"] = float(camp.works.back().turn)
		_key(KEY_E, true)
		_key(KEY_E, false), 2)
	_do(func():
		if camp.works.is_empty():
			return
		var turned := absf(float(camp.works.back().turn) - float(_snap.get("turn0", 0.0))) > 1.0
		_log("shop adds men and stakes, E turns stakes",
			"units=%d->%d works=%d turn=%.1f" % [_snap.n, camp.units.size(), camp.works.size(), float(camp.works.back().turn)],
			camp.works.is_empty() or not turned or (camp.units.size() <= int(_snap.n) and int(_snap.n) < 4)), 1)

	_do(func():
		_bring_into_view()
		_pick_two()
		if camp._sel_units.size() > 1:
			camp._sel_units.assign([camp._sel_units[0]])
		var open := _open_pt(Vector2(760, 540))
		_snap = {"open": open}
		_mbtn(MOUSE_BUTTON_LEFT, true, open)
		_move(open + Vector2(80, 40), Vector2(80, 40), MOUSE_BUTTON_MASK_LEFT), 2)
	_do(func():
		_snap["left_mode"] = camp._drag_mode
		_mbtn(MOUSE_BUTTON_LEFT, false, _snap.open + Vector2(80, 40))
		_bring_into_view()
		_pick_two()
		if camp._sel_units.size() > 1:
			camp._sel_units.assign([camp._sel_units[0]])
		_mbtn(MOUSE_BUTTON_RIGHT, true, _snap.open)
		_move(_snap.open + Vector2(80, 40), Vector2(80, 40), MOUSE_BUTTON_MASK_RIGHT), 2)
	_do(func():
		var right_mode := camp._drag_mode
		_mbtn(MOUSE_BUTTON_RIGHT, false, _snap.open + Vector2(80, 40))
		var left_draws: bool = _snap.left_mode == "line"
		var want_left: bool = not OrderHand.on()
		_log("line gesture",
			"left_mode=%s right_mode=%s want_left_line=%s" % [_snap.left_mode, right_mode, str(want_left)],
			left_draws != want_left or right_mode != "line"), 1)

func _ready_and_face() -> void:
	_snap["camp_turns"] = camp.units.map(func(u): return float(u.get("turn", 0.0)))
	_snap["camp_groups"] = camp.units.map(func(u): return str(u.group))
	_snap["camp_face"] = []
	for i in camp._crew.size():
		if camp._crew[i].is_empty():
			continue
		_snap.camp_face.append(camp._crew[i][0].facing)
	var kept: Dictionary = camp.army()
	var f := FileAccess.open(Camp.KEPT, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(kept))
		f.close()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(Camp.KEPT))
	var fits: bool = typeof(parsed) == TYPE_DICTIONARY and camp._fits(parsed)
	if fits:
		camp._take(parsed)
	_log("saved army loads again", "fits=%s units=%d" % [str(fits), camp.units.size()], not fits or camp.units.is_empty())
	if camp._ready_btn:
		_click(camp._ready_btn.get_global_rect().get_center())
	else:
		camp._send()

func _check_battle_face() -> void:
	var detail := []
	var seen := {}
	var mismatch := 0
	for u: Unit in game.men:
		if u.team != 0 or seen.has(u.group):
			continue
		seen[u.group] = true
		var i: int = _snap.camp_groups.find(u.group)
		var want := 0.0
		if i >= 0:
			want = deg_to_rad(float(_snap.camp_turns[i]))
		var to := Command.facing(0, want)
		detail.append("%s face=%.2f want=%.2f" % [u.group, u.facing, atan2(to.x, to.z)])
		if i >= 0:
			var face := Command.facing(0, deg_to_rad(float(_snap.camp_turns[i])))
			var got := Vector3(sin(u.facing), 0, cos(u.facing))
			if got.dot(face) < 0.95:
				mismatch += 1
	var angled := 0
	for t in _snap.camp_turns:
		if absf(float(t)) >= 5.0:
			angled += 1
	_log("Ready: angled line faces that way in battle",
		"camp_turns=%s battle=%s angled=%d mismatch=%d" % [str(_snap.camp_turns), str(detail), angled, mismatch],
		angled < 1 or mismatch > 0)

	if game.reins:
		_battle_gesture("strategy" if OrderHand.on() else "one_stroke")
		_key(KEY_F2, true)
		_key(KEY_F2, false)
		_battle_gesture("strategy" if OrderHand.on() else "one_stroke")
	else:
		_log("battle line gesture matches camp", "no reins started=%s fighting=%s" % [str(game.started), str(game.fighting)], true)

func _battle_gesture(scheme: String) -> void:
	var reins: Reins = game.reins
	reins.call_off()
	reins._clear_pick()
	if not reins._group_order.is_empty():
		reins.picked[reins._group_order[0]] = true
	var a := Vector2(700, 420)
	var b := Vector2(980, 520)
	_move(a, Vector2.ZERO, 0)
	if OrderHand.on():
		_mbtn(MOUSE_BUTTON_RIGHT, true, a)
		_move(b, b - a, MOUSE_BUTTON_MASK_RIGHT)
		_snap["battle_mode"] = reins._drag_mode
		_mbtn(MOUSE_BUTTON_RIGHT, false, b)
	else:
		_mbtn(MOUSE_BUTTON_LEFT, true, a)
		_move(b, b - a, MOUSE_BUTTON_MASK_LEFT)
		_snap["battle_mode"] = reins._drag_mode
		_mbtn(MOUSE_BUTTON_LEFT, false, b)
	_scheme = scheme
	_log("battle line gesture matches camp",
		"scheme=%s battle_mode=%s OrderHand=%s" % [scheme, _snap.battle_mode, str(OrderHand.on())],
		_snap.battle_mode != "line" and not (OrderHand.on() and _snap.battle_mode == "form"))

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
