class_name StoryCamera
extends Camera3D
# Follows the fighting by itself; drag or scroll to take over, C to hand back.

var yaw := 0.0
var pitch := 0.55
var dist := 30.0
var focus := Vector3.ZERO
var want := Vector3.ZERO
var drift := Vector3.ZERO
var manual := false
var guided := false          # the reveal is pointing it; a hand still takes over
var _dice := RandomNumberGenerator.new()      # the lens never touches the dice of the battle
var _began := [0, 0]      # men a side, when first looked
var _routing := [0, 0]     # men a side running, when last counted
var _counted := 0.0
var _freed := 0
var _events := {}         # key -> a shot that could be taken, good until "until"
var _noticed := -99.0
var _met := false
var lock_left_drag := false
var lock_right_drag := false
var pan_keys := false
var lock_turn_keys := false
var _going := Vector2.ZERO    # how fast the keys carry the view just now: right, forward (m/s)
var _spin := 0.0              # and turn it
var _zoom_left := 0.0         # zoom still to be given, as a logarithm
var _zoom_at := Vector2.INF   # the pointer, which keeps its place on the ground while it zooms
const QUICK := 14.0           # all that a hand does settles this fast: moving, turning and zooming alike
var _held_until := 0         # real time: somebody is aiming, so no cut and no drift

# keep the picture still for so many milliseconds
func hold(ms: int) -> void:
	_held_until = maxi(_held_until, Time.get_ticks_msec() + ms)

func _ready() -> void:
	fov = 40
	dist = 30.0 + Land.gap() * 1.5

var star: Unit = null       # the man the close shot is about
var shot_left := 0.0
var close := false
var turn := 1.0
var low := 0.3              # the height this shot would like
var moment := {}            # active story focus: {"kind", "team", "label", "at", "priority"}
var _moment_co := {}        # company dict tracked by a "break" shot
var _moment_prio := 0
var _shot_age := 0.0
var _seen_at := {}          # moment key -> clock time last framed

func _game() -> Node:
	var p := get_parent()
	return p if p != null and "companies" in p else null

# wide shots tell you how it is going; close ones are what you came for
func follow(delta: float, men: Array[Unit], clock: float, undecided: bool) -> void:
	if pan_keys:
		_keyboard_move(delta)
	if _zoom_left != 0.0:
		_zoom_at = get_viewport().get_mouse_position()
		_zoom(delta)
	# what happens is noted whether or not the camera is free to go and look
	if clock - _noticed >= 0.5:
		_noticed = clock
		_notice(men, _game(), clock)
	if not manual and not guided and Time.get_ticks_msec() >= _held_until:
		shot_left -= delta
		_shot_age += delta
		if star and (not is_instance_valid(star) or not star.alive()) and shot_left > 1.6:
			shot_left = 1.6         # stay with him a moment, then move on
		if star and is_instance_valid(star) and star.state in ["flee", "gone"]:
			shot_left = minf(shot_left, 2.5)
		if close and not star and not _moment_co.is_empty() and _co_up(_moment_co) == 0 and shot_left > 1.6:
			shot_left = 1.6
		# cut early when a clearly bigger turning moment starts
		if undecided and clock > 6.5 and _shot_age >= 2.6 and shot_left > 1.2:
			var urgent := _find_moment(men, clock)
			if not urgent.is_empty() and int(urgent.priority) > _moment_prio:
				_enter_moment(urgent, men, clock)
		if shot_left <= 0.0:
			_next_shot(men, clock, undecided)
		if close:
			if star and is_instance_valid(star):
				if star.visible:
					want = star.position
					if star.target and is_instance_valid(star.target) and star.target.alive() and star.position.distance_to(star.target.position) < 5.0:
						want = star.position.lerp(star.target.position, 0.5)
			elif not moment.is_empty():
				want = _refresh_moment_pos()
				moment.at = want
			yaw += turn * delta * (0.05 if moment.get("kind", "") == "ring" else 0.07)
			# someone has stepped in front of the lens, or a house has: rise over him
			var over := 1.0 if _walled(yaw, low) else 0.75
			var clear := _clutter(men, yaw, low) < 2.0
			pitch = lerpf(pitch, low if clear else over, 1.0 - exp(-delta * (0.8 if clear else 2.5)))
		else:
			_wide(men, delta, clock)
	# the camera has weight: it eases off and eases in
	var pull := 6.0 if manual else (5.0 if close else 2.4)      # he asked to be taken there: be quick
	var off := focus - want
	var step := (drift + off * pull) * delta
	var fade := exp(-pull * delta)
	drift = (drift - step * pull) * fade
	focus = want + (off + step) * fade
	_pose()
	Trees.look_at(focus)
	World.gaze = focus

# put the lens where yaw, pitch, dist and focus say
func _pose() -> void:
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	position = focus + back * dist
	position.y = maxf(position.y, World.ground(position.x, position.z) + _stone(position.x, position.z) + 0.9)
	look_at(focus + Vector3(0, 0.95 if close else 0.7, 0))

func _co_up(c: Dictionary) -> int:
	var n := 0
	for u: Unit in c.get("men", []):
		if is_instance_valid(u) and u.alive() and not u.safe and u.state != "flee":
			n += 1
	return n

func _co_pos(c: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for u: Unit in c.get("men", []):
		if is_instance_valid(u) and u.alive() and not u.safe and u.state != "flee":
			sum += u.position
			n += 1
	if n > 0:
		return sum / n
	return c.get("mid", Vector3.ZERO)

func _refresh_moment_pos() -> Vector3:
	if moment.get("kind", "") == "ring":
		return Siege.centre()
	if not _moment_co.is_empty():
		var p := _co_pos(_moment_co)
		if p != Vector3.ZERO:
			return p
	return moment.get("at", want)

# find the single most important moment on the field: contested ring, landing charge, or breaking company
func _find_moment(men: Array[Unit], clock: float) -> Dictionary:
	var g := _game()
	var best := {}
	var best_score := 0.0

	# 0. what a watcher would be sorry to miss
	for m: Dictionary in _turns(clock):
		var sc := float(m.priority) * 10.0 + 5.0
		if sc > best_score:
			best_score = sc
			best = m

	# 1. Siege ring contested
	if Siege.on and g != null and "siege" in g and g.siege != null:
		var centre := Siege.centre()
		var atk := 0
		var def := 0
		for u in men:
			if not u.alive() or u.safe or u.state in ["flee", "down", "yield"]:
				continue
			if Vector2(u.position.x - centre.x, u.position.z - centre.z).length() < Siege.RADIUS + 3.0:
				if u.team == Siege.ATK:
					atk += 1
				else:
					def += 1
		var held := float(g.siege.held)
		var overtime := bool(g.siege.overtime)
		if atk > 0 and (def > 0 or held > 0.25 or overtime):
			var cool := 8.0 if overtime else 14.0
			if clock - float(_seen_at.get("ring", -99.0)) >= cool:
				var prio := 4 if overtime or held >= Siege.HOLD * 0.5 else (2 if atk >= Siege.MIN_ATK else 1)
				var sc := prio * 10.0 + held + atk * 0.4
				if sc > best_score:
					best_score = sc
					best = {
						"key": "ring", "kind": "ring", "team": Siege.ATK,
						"label": "Ring in overtime" if overtime else "Keep ring contested",
						"at": centre, "priority": prio,
						"dist": _dice.randf_range(11.5, 14.5), "low": _dice.randf_range(0.50, 0.60),
						"dur": _dice.randf_range(6.0, 8.5), "unit": null, "co": {},
					}

	# 2. Cavalry charge landing
	for u in men:
		if not u.alive() or u.safe or u.state == "flee" or not u.mounted:
			continue
		var near_foe: Unit = u.target if u.target and is_instance_valid(u.target) and u.target.alive() else null
		if u.run_up > 0.35 and near_foe and u.position.distance_to(near_foe.position) < 11.0:
			var key := "charge:%d:%s" % [u.team, u.group]
			if clock - float(_seen_at.get(key, -99.0)) >= 10.0:
				var mid := u.position.lerp(near_foe.position, 0.45)
				var sc := 30.0 + u.run_up * 4.0 + minf(u.foes, 4) * 0.8
				if sc > best_score:
					best_score = sc
					best = {
						"key": key, "kind": "charge", "team": u.team,
						"label": "Charge landing", "at": mid, "priority": 3,
						"dist": _dice.randf_range(7.0, 9.5), "low": _dice.randf_range(0.24, 0.36),
						"dur": _dice.randf_range(5.5, 7.5), "unit": u, "co": {},
					}

	# 3. Company about to break or freshly struck in the flank
	if g != null:
		for c: Dictionary in g.companies.values():
			var total: int = c.get("men", []).size()
			var up := _co_up(c)
			if total == 0 or up == 0:
				continue
			var shaken_left := float(c.get("shaken", 0.0)) - clock
			var why_s := str(c.get("why", ""))
			var engaged := int(c.get("engaged", 0))
			var pressed := bool(c.get("pressed", false))
			var broken := bool(c.get("broken", false))
			var ratio := float(up) / maxf(float(total), 1.0)
			var flank_charge := why_s == "charged in the flank" and shaken_left > 4.0
			var troubled := shaken_left > 0.0 or (broken and engaged > 0) or (ratio <= 0.55 and engaged >= 1 and (pressed or int(c.get("near_foes", 0)) >= int(c.get("near_allies", 0))))
			if not flank_charge and not troubled:
				continue
			var key := "break:%d:%s" % [int(c.team), str(c.name)]
			var cool := 10.0 if flank_charge else 14.0
			if clock - float(_seen_at.get(key, -99.0)) < cool:
				continue
			var prio := 3 if flank_charge or shaken_left > 5.0 or (broken and engaged > 0) else 2
			var sc := prio * 10.0 + (1.0 - ratio) * 6.0 + minf(float(engaged), 6.0) * 0.6
			if flank_charge:
				sc += 4.0
			if sc > best_score:
				best_score = sc
				var lbl := "Flank charge" if flank_charge else ("%s · %s" % [str(c.name), why_s if shaken_left > 0.0 and why_s != "" else "breaking"])
				best = {
					"key": key, "kind": "charge" if flank_charge else "break",
					"team": int(c.team), "label": lbl, "at": _co_pos(c), "priority": prio,
					"dist": clampf(9.0 + sqrt(float(up)) * 0.65, 8.5, 13.5),
					"low": _dice.randf_range(0.30, 0.44), "dur": _dice.randf_range(5.5, 8.0),
					"unit": null, "co": c,
				}
	return best

func _shot(key: String, label: String, at: Vector3, priority: int, far: float, height: float, last: float, team := 0) -> Dictionary:
	return {"key": key, "kind": key, "team": team, "label": label, "at": at, "priority": priority, "dist": far, "low": height, "dur": last, "unit": null, "co": {}}

# Noting what happens and choosing what to show are kept apart: an event that loses to a
# bigger one stays on the list for as long as it is worth seeing. Only showing it, or time, takes it off.
func _hold(shot: Dictionary, until: float) -> void:
	shot["until"] = until
	_events[shot.key] = shot

# the day has turned (Tide): worth going to see, unless a hand is on the camera
func turning(kind: String, at: Vector3, team: int, clock: float) -> void:
	_hold(_shot("turning " + kind, "", at, 5, 9.0 if kind == "alone" else 16.0, 0.4, 6.0, team), clock + 5.0)

# what could be shown now
func _turns(clock: float) -> Array:
	var out := []
	for key: String in _events.keys():
		if float(_events[key].until) < clock:
			_events.erase(key)
		else:
			out.append(_events[key])
	return out

# the gate, the assault, the first blows and the last men: each framed wide enough to see what is happening
func _notice(men: Array[Unit], g: Node, clock: float) -> void:
	if g == null:
		return
	var lasting := clock + 0.75      # true now; noted again next time if it still is
	if Siege.on and g.siege != null:
		var gate: Dictionary = g.siege._gate()
		if not gate.is_empty():
			var at := Vector3(gate.x, 0, gate.z)
			if gate.broken:
				if not _seen_at.has("gate down"):
					_hold(_shot("gate down", "The gate is down", at, 5, 17.0, 0.34, 6.5, Siege.ATK), lasting)
			elif gate.hp < gate.tough * 0.35 and clock - float(_seen_at.get("gate going", -99.0)) >= 18.0:
				_hold(_shot("gate going", "The gate is giving way", at, 4, 12.0, 0.26, 6.0, Siege.ATK), lasting)
		if g.siege.open_at >= 0.0 and not _seen_at.has("assault") and g.battle_time() < g.siege.open_at + 4.0:
			var there := Vector3.ZERO
			var n := 0
			for u in men:
				if u.team == Siege.ATK and u.alive() and not u.safe and not u.shoots():
					there += u.position
					n += 1
			if n:
				_hold(_shot("assault", "The assault", there / n, 4, 26.0, 0.42, 7.0, Siege.ATK), lasting)
	var count := [0, 0]
	var sum := [Vector3.ZERO, Vector3.ZERO]
	for u in men:
		if not u.alive() or u.safe or u.state == "flee":
			continue
		count[u.team] += 1
		sum[u.team] += u.position
		if not _met and u.state == "strike" and not u.shoots() and u.target and u.target.alive() and u.position.distance_to(u.target.position) < 4.0:
			_met = true
			_hold(_shot("contact", "First blows", u.position.lerp(u.target.position, 0.5), 3, 12.0, 0.3, 6.0, u.team), clock + 8.0)
	# a late rescue, and fresh men arriving
	if "accord" in g and g.accord != null and g.accord.rescued.size() > _freed:
		var man: Unit = g.accord.rescued.keys().back()
		_freed = g.accord.rescued.size()
		if is_instance_valid(man):
			_hold(_shot("rescue %d" % _freed, "Freed, and fighting again", man.position, 5, 9.0, 0.3, 6.0, man.team), clock + 10.0)
	if Relief.on and g.relief != null and g.relief.arrived and not _seen_at.has("relief"):
		var from := Vector3(0, 0, -(World.edge - 8.0))
		for u in men:
			if u.team == Siege.DEF and u.alive() and u.position.z < from.z + 12.0:
				from = u.position
				break
		_hold(_shot("relief", "Relief is here", from, 5, 16.0, 0.34, 6.5, Siege.DEF), lasting)
	# surrounded
	for c: Dictionary in g.companies.values():
		if str(c.get("why", "")) == "cut off" and float(c.get("shaken", 0.0)) > clock and _co_up(c) >= 4:
			var key := "ringed %d:%s" % [int(c.team), str(c.name)]
			if not _seen_at.has(key):
				_hold(_shot(key, "%s is cut off" % str(c.name), _co_pos(c), 4, 13.0, 0.55, 6.5, int(c.team)), lasting)
	# a line giving way all at once
	if clock - _counted >= 2.0:
		_counted = clock
		for team in 2:
			var n := 0
			var there := Vector3.ZERO
			for u in men:
				if u.team == team and u.alive() and u.state == "flee":
					n += 1
					there += u.position
			if n - int(_routing[team]) >= maxi(6, _began[team] / 8) and clock - float(_seen_at.get("rout %d" % team, -99.0)) > 20.0:
				_hold(_shot("rout %d" % team, "The line is going", there / n, 4, 17.0, 0.38, 6.5, team), clock + 8.0)
			_routing[team] = n
	for team in 2:
		_began[team] = maxi(_began[team], count[team])
		var key := "last %d" % team
		if count[team] >= 3 and _began[team] >= 24 and count[team] <= _began[team] * 0.2 and not _seen_at.has(key):
			_hold(_shot(key, "The last of them", sum[team] / count[team], 4, 13.0, 0.3, 7.0, team), lasting)

func _enter_moment(m: Dictionary, men: Array[Unit], clock: float) -> void:
	_seen_at[str(m.key)] = clock
	_events.erase(str(m.key))
	close = true
	star = m.unit
	_moment_co = m.co
	_moment_prio = int(m.priority)
	_shot_age = 0.0
	moment = {"kind": str(m.kind), "team": int(m.team), "label": str(m.label), "at": m.at, "priority": _moment_prio}
	turn = 1.0 if _dice.randf() < 0.5 else -1.0
	dist = float(m.dist)
	focus = m.at
	want = m.at
	drift = Vector3.ZERO
	low = float(m.low)
	var least := 1e9
	for i in 16:
		var y := TAU * i / 16.0 + _dice.randf() * 0.2
		var mess := _clutter(men, y, low) + absf(cos(y)) * 0.8      # rather from the side
		if mess < least:
			least = mess
			yaw = y
	if least > 4.0:
		low = maxf(low, 0.6)
	pitch = low
	shot_left = float(m.dur)

func _next_shot(men: Array[Unit], clock: float, undecided: bool) -> void:
	var was := close
	close = false
	star = null
	_moment_co = {}
	_moment_prio = 0
	moment = {}
	_shot_age = 0.0
	if undecided and clock > 7.5:
		var m := _find_moment(men, clock)
		if not m.is_empty() and (not was or int(m.priority) >= 3):
			_enter_moment(m, men, clock)
			return
	if not was and undecided and clock > 9.0:
		var best := 1.5
		for u in men:
			if not u.alive() or u.state == "flee":
				continue
			var v := _dice.randf() * 2.0 + minf(u.foes, 4) * 0.5
			match u.state:
				"laststand": v += 6.0
				"strike", "duel": v += 1.5
				"waver": v += 2.0
			if u.state == "ride" or u.mounted and u.run_up > 0.4:
				v += 5.0
			if u.kind in ["knight", "halberd", "axe", "standard"]:
				v += 0.8
			if v > best:
				best = v
				star = u
	if star:
		# a cut, not a glide: drop in beside the fight, looking along the line
		close = true
		var is_charge := star.state == "ride" or (star.mounted and star.run_up > 0.4)
		_moment_prio = 2 if (star.state == "laststand" or is_charge) else 1
		moment = {
			"kind": "charge" if is_charge else ("stand" if star.state == "laststand" else "duel"),
			"team": star.team,
			"label": "Charge landing" if is_charge else ("Last stand" if star.state == "laststand" else ""),
			"at": star.position,
			"priority": _moment_prio,
		}
		turn = 1.0 if _dice.randf() < 0.5 else -1.0
		dist = _dice.randf_range(5.5, 8.0)
		focus = star.position
		drift = Vector3.ZERO
		low = _dice.randf_range(0.2, 0.36)
		var least := 1e9
		for i in 16:
			var y := TAU * i / 16.0 + _dice.randf() * 0.2
			var mess := _clutter(men, y, low) + absf(cos(y)) * 0.8      # rather from the side
			if mess < least:
				least = mess
				yaw = y
		if least > 4.0:
			low = 0.6
		pitch = low
		shot_left = _dice.randf_range(6.0, 9.0)
	else:
		if was:
			yaw = 0.9 if yaw > 0.0 else -0.9
			pitch = 0.46
			dist = 19.0
			focus = _middle(men)
			drift = Vector3.ZERO
		shot_left = 5.5 if clock > 9.0 else 9.0 - clock

# how much stands between the lens and what it is looking at
func _clutter(men: Array[Unit], y: float, p: float) -> float:
	var mess := 0.0
	var back := Vector3(sin(y) * cos(p), 0, -cos(y) * cos(p)) * dist
	var lens := focus + back
	for u in men:
		if u.state == "dead" or u.state == "gone":
			continue
		var at := Vector3(u.position.x, 0, u.position.z)
		var wide := 1.1 if u.mounted else 0.6
		var off := at.distance_to(Vector3(lens.x, 0, lens.z))
		if off < 1.6 + wide:
			mess += 4.0
		elif off < dist * 0.65:
			var along := clampf((at - Vector3(lens.x, 0, lens.z)).dot(-back) / back.length_squared(), 0.0, 1.0)
			if at.distance_to(Vector3(lens.x, 0, lens.z) - back * along) < wide:
				mess += 1.5 * (1.0 - along)
	return mess + (9.0 if _walled(y, p) else 0.0)

# how high castle work stands here, battlements included (they rise above the walk the men stand on)
func _stone(x: float, z: float) -> float:
	var high := 0.0
	for off: Vector2 in [Vector2.ZERO, Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
		high = maxf(high, Works.height(x + off.x, z + off.y))
	return high + 1.4 if high > 0.5 else high

# does a house or a castle wall stand between the lens and what it is looking at, or right behind the lens
func _walled(y: float, p: float) -> bool:
	for k in range(1, 10):
		var out := dist * k / 8.0
		var x := focus.x + sin(y) * cos(p) * out
		var z := focus.z - cos(y) * cos(p) * out
		if World.ground(x, z) + World.built(x, z) + _stone(x, z) > focus.y + 0.95 + sin(p) * out:
			return true
	return false

func _middle(men: Array[Unit]) -> Vector3:
	var sum := Vector3.ZERO
	var weight := 0.0
	for u in men:
		if u.alive() and u.state != "flee":
			var w := 4.0 if u.state in ["duel", "strike", "laststand", "down"] else 1.0
			sum += u.position * w
			weight += w
	return sum / maxf(weight, 1.0)

func _wide(men: Array[Unit], delta: float, clock: float) -> void:
	want = _middle(men)
	var spread := 0.0
	for u in men:
		if u.alive() and u.state != "flee":
			spread = maxf(spread, u.position.distance_to(want))
	# before they meet, both lines belong in the picture
	var far := 28.0 + Land.gap() * 1.5 if clock < 7.0 else clampf(spread * 0.85, 10.0, World.half * 0.7)
	dist = lerpf(dist, far, delta * 0.5)
	if clock < 9.0:
		yaw = lerpf(yaw, 0.5, delta * 0.12)
		pitch = lerpf(pitch, 0.4, delta * 0.2)
	else:
		yaw += turn * delta * 0.04
		if _walled(yaw, 0.46):
			pitch = lerpf(pitch, 0.9, 1.0 - exp(-delta))
		else:
			pitch = lerpf(pitch, minf(pitch, 0.46), 1.0 - exp(-delta * 0.5))

# He went to another window. Told, never asked: some desktops say a window has no focus while it is being played in.
var _away := false
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_away = true
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_away = false

func _keyboard_move(delta: float) -> void:
	if _away:
		_going = Vector2.ZERO
		_spin = 0.0
		return
	var focus_ctrl := get_viewport().gui_get_focus_owner()
	if focus_ctrl is LineEdit or focus_ctrl is TextEdit or Input.is_key_pressed(KEY_CTRL):
		_going = Vector2.ZERO
		_spin = 0.0
		return      # Ctrl+A and Ctrl+D are the camp's
	var forward := 0.0
	var right := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		forward += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		forward -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		right += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		right -= 1.0
	var ease := 1.0 - exp(-QUICK * delta)
	_going = _going.lerp(Vector2(right, forward).limit_length() * maxf(8.0, dist * 0.85), ease)
	if _going.length() > 0.05:
		var fwd := -Vector3(sin(yaw), 0.0, -cos(yaw))
		var rgt := Vector3(cos(yaw), 0.0, sin(yaw))
		_carry((fwd * _going.y + rgt * _going.x) * delta)
	var round_ := 0.0
	if not lock_turn_keys:
		if Input.is_physical_key_pressed(KEY_Q):
			round_ += 1.35
		if Input.is_physical_key_pressed(KEY_E):
			round_ -= 1.35
	_spin = lerpf(_spin, round_, ease)
	if absf(_spin) > 0.01:
		_turn(_spin * delta, get_viewport().get_mouse_position() if pan_keys else Vector2.INF)

# A hand moves the view at once, and with it the point it turns about. Until 1 January 2027 moving trailed half a second
# behind while turning and zooming did not, so whoever did two of them together turned about a point that was still sliding.
func _carry(by: Vector3) -> void:
	manual = true
	var to := focus + by
	to.x = clampf(to.x, -World.half * 1.15, World.half * 1.15)
	to.z = clampf(to.z, -World.edge * 1.15, World.edge * 1.15)
	to.y = World.ground(to.x, to.z)
	focus = to
	want = to
	drift = Vector3.ZERO
	_pose()

# where the pointer meets the ground, same pick the orders use
func ground_at(at: Vector2) -> Vector3:
	var from := project_ray_origin(at)
	var way := project_ray_normal(at)
	if way.y > -0.02:
		return Vector3.INF
	var y := World.ground(focus.x, focus.z)
	var hit := Vector3.ZERO
	for i in 5:
		var t := (y - from.y) / way.y
		if t < 0.0 or t > dist * 2.5:
			return Vector3.INF
		hit = from + way * t
		y = World.ground(hit.x, hit.z)
	hit.y = y
	return hit

func _under(at: Vector2) -> Vector3:
	return ground_at(at)

# shift the view until this ground is under that pixel again
func _keep(hold: Vector3, at: Vector2) -> void:
	if hold == Vector3.INF:
		return
	for i in 5:
		var now := ground_at(at)
		if now == Vector3.INF:
			return
		var slip := (hold - now) * Vector3(1, 0, 1)
		if slip.length() < 0.02:
			return
		_carry(slip)

# turn, and keep the ground under the pointer where it is
func _turn(dyaw: float, at: Vector2, dpitch := 0.0) -> void:
	manual = true
	var hold := ground_at(at) if at != Vector2.INF else Vector3.INF
	yaw += dyaw
	if dpitch != 0.0:
		pitch = clampf(pitch + dpitch, 0.08, 1.45)
	_pose()
	_keep(hold, at)

# take hold of the ground and pull it along: what was under the pointer stays under it
func slide(by: Vector2, at: Vector2) -> void:
	var metre := 2.0 * dist * tan(deg_to_rad(fov / 2.0)) / maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var hold := ground_at(at - by)
	if hold != Vector3.INF:
		_keep(hold, at)
		return
	_carry((basis.x * -by.x + (basis.z * Vector3(1, 0, 1)).normalized() * -by.y) * metre)

func _wheel(way: float, at: Vector2) -> void:
	manual = true
	_zoom_left = clampf(_zoom_left + way, -1.2, 1.2)
	_zoom_at = at

# nearer or farther, toward the spot he points at
func _zoom(delta: float) -> void:
	var part := _zoom_left * (1.0 - exp(-QUICK * delta))
	_zoom_left -= part
	if absf(_zoom_left) < 0.002:
		part += _zoom_left
		_zoom_left = 0.0
	if not manual:
		_zoom_left = 0.0
		return
	var far := clampf(dist * exp(part), 4.0, 86.0)
	var hold := ground_at(_zoom_at)
	dist = far
	_pose()
	if hold != Vector3.INF and want.distance_to(focus) < 1.0:      # not while it is on its way to a company
		_keep(hold, _zoom_at)

# A line being drawn stays on its ground while he turns the view, also after he lets the wheel go, until he points, moves or
# zooms again. Battle and camp both ask here; unpin() when a new line begins.
var _pinned_at := Vector2.INF
func pinned(at: Vector2) -> bool:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) and not (Input.is_key_pressed(KEY_SHIFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_pinned_at = at
		return true
	if _pinned_at != Vector2.INF and (_pinned_at.distance_to(at) > 3.0 or _going.length() > 0.5 or _zoom_left != 0.0):
		_pinned_at = Vector2.INF
	return _pinned_at != Vector2.INF

func unpin() -> void:
	_pinned_at = Vector2.INF

# Commander and camp: middle turns, Shift+middle moves. Seen in _input so a line drag cannot swallow it.
func _hand_nav(event: InputEventMouseMotion) -> void:
	var middle: bool = (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0
	var left: bool = (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	var right: bool = (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0
	if middle:
		if event.shift_pressed and not left:
			slide(event.relative, event.position)
		else:
			_turn(-event.relative.x * 0.006, event.position, event.relative.y * 0.004)
	elif event.alt_pressed and left:
		_turn(-event.relative.x * 0.006, event.position, event.relative.y * 0.004)
	elif right and event.shift_pressed and not OrderHand.on():
		slide(event.relative, event.position)

func _input(event: InputEvent) -> void:
	if _away and event.is_pressed():      # a key or a click that reaches us: he is back, whatever the desktop said
		_away = false
	if lock_right_drag and event is InputEventMouseMotion:
		_hand_nav(event)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not lock_right_drag:
		var orbit: bool = (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0 \
			or ((event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and (not lock_left_drag or event.alt_pressed))
		var pan: bool = (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 and (not lock_right_drag or event.shift_pressed)
		if orbit:
			_turn(-event.relative.x * 0.006, event.position, event.relative.y * 0.004)
		elif pan:
			slide(event.relative, event.position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wheel(-0.105, event.position)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wheel(0.105, event.position)
