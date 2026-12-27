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
var lock_left_drag := false
var lock_right_drag := false
var pan_keys := false
var lock_turn_keys := false

func _ready() -> void:
	fov = 40
	dist = 30.0 + Land.gap() * 1.5

var star: Unit = null       # the man the close shot is about
var shot_left := 0.0
var close := false
var turn := 1.0
var low := 0.3              # the height this shot would like

# wide shots tell you how it is going; close ones are what you came for
func follow(delta: float, men: Array[Unit], clock: float, undecided: bool) -> void:
	if pan_keys:
		_keyboard_move(delta)
	if not manual:
		shot_left -= delta
		if star and not star.alive() and shot_left > 1.6:
			shot_left = 1.6         # stay with him a moment, then move on
		if star and star.state in ["flee", "gone"]:
			shot_left = minf(shot_left, 2.5)
		if shot_left <= 0.0:
			_next_shot(men, clock, undecided)
		if close:
			if star.visible:
				want = star.position
				if star.target and star.target.alive() and star.position.distance_to(star.target.position) < 5.0:
					want = star.position.lerp(star.target.position, 0.5)
			yaw += turn * delta * 0.07
			# someone has stepped in front of the lens, or a house has: rise over him
			var over := 1.0 if _walled(yaw, low) else 0.75
			var clear := _clutter(men, yaw, low) < 2.0
			pitch = lerpf(pitch, low if clear else over, 1.0 - exp(-delta * (0.8 if clear else 2.5)))
		else:
			_wide(men, delta, clock)
	# the camera has weight: it eases off and eases in
	var pull := 5.0 if close else 2.4
	var off := focus - want
	var step := (drift + off * pull) * delta
	var fade := exp(-pull * delta)
	drift = (drift - step * pull) * fade
	focus = want + (off + step) * fade
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	position = focus + back * dist
	position.y = maxf(position.y, World.ground(position.x, position.z) + Works.height(position.x, position.z) + 0.9)
	look_at(focus + Vector3(0, 0.95 if close else 0.7, 0))
	Trees.look_at(focus)
	World.gaze = focus

func _next_shot(men: Array[Unit], clock: float, undecided: bool) -> void:
	var was := close
	close = false
	star = null
	if not was and undecided and clock > 9.0:
		var best := 1.5
		for u in men:
			if not u.alive() or u.state == "flee":
				continue
			var v := randf() * 2.0 + minf(u.foes, 4) * 0.5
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
		turn = 1.0 if randf() < 0.5 else -1.0
		dist = randf_range(5.5, 8.0)
		focus = star.position
		drift = Vector3.ZERO
		low = randf_range(0.2, 0.36)
		var least := 1e9
		for i in 16:
			var y := TAU * i / 16.0 + randf() * 0.2
			var mess := _clutter(men, y, low) + absf(cos(y)) * 0.8      # rather from the side
			if mess < least:
				least = mess
				yaw = y
		if least > 4.0:
			low = 0.6
		pitch = low
		shot_left = randf_range(6.0, 9.0)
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

# does a house or a castle wall stand between the lens and what it is looking at, or right behind the lens
func _walled(y: float, p: float) -> bool:
	for k in range(1, 10):
		var out := dist * k / 8.0
		var x := focus.x + sin(y) * cos(p) * out
		var z := focus.z - cos(y) * cos(p) * out
		if World.ground(x, z) + World.built(x, z) > focus.y + 0.95 + sin(p) * out:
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

func _keyboard_move(delta: float) -> void:
	var focus_ctrl := get_viewport().gui_get_focus_owner()
	if focus_ctrl is LineEdit or focus_ctrl is TextEdit or Input.is_key_pressed(KEY_CTRL):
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
	if forward != 0.0 or right != 0.0:
		manual = true
		var fwd := -Vector3(sin(yaw), 0.0, -cos(yaw))
		var rgt := Vector3(cos(yaw), 0.0, sin(yaw))
		var move := (fwd * forward + rgt * right).normalized() * maxf(16.0, dist * 0.85) * delta
		want += move
		var lim_x := World.half * 1.15
		var lim_z := World.edge * 1.15
		want.x = clampf(want.x, -lim_x, lim_x)
		want.z = clampf(want.z, -lim_z, lim_z)
	if not lock_turn_keys:
		if Input.is_physical_key_pressed(KEY_Q):
			manual = true
			yaw += delta * 1.35
		if Input.is_physical_key_pressed(KEY_E):
			manual = true
			yaw -= delta * 1.35

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var orbit: bool = (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0 \
			or ((event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and (not lock_left_drag or event.alt_pressed))
		var pan: bool = (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0 and (not lock_right_drag or event.shift_pressed)
		if orbit:
			manual = true
			yaw -= event.relative.x * 0.006
			pitch = clampf(pitch + event.relative.y * 0.004, 0.08, 1.45)
		elif pan:
			manual = true
			want += (basis.x * -event.relative.x + basis.z * -event.relative.y) * Vector3(1, 0, 1) * dist * 0.0015
			var lim_x := World.half * 1.15
			var lim_z := World.edge * 1.15
			want.x = clampf(want.x, -lim_x, lim_x)
			want.z = clampf(want.z, -lim_z, lim_z)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			manual = true
			dist = maxf(4.0, dist * 0.9)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			manual = true
			dist = minf(86.0, dist * 1.1)
