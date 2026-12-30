class_name UnitPoses
extends Figure
# How a soldier holds himself: standing, walking, bracing, in each formation, guarding, tending, down.
# Each fills in one row of numbers and decides nothing. unit.gd stands on top of this and says which one, and when.

# A pose is one flat row of numbers. Everything on screen is eased toward such a
# row, so no change of mind, blow or death can snap a man from one shape to another.
# R*/L* right and left arm, WP/WY where the weapon points (pitch, + is down; yaw,
# + is his left), HIP/KNEE per leg (0 is the right), B* the whole body, EXT how far
# the shaft has slid through the hands, RB/LB how bent each elbow is.
enum { RX, RY, RZ, LX, LY, LZ, WP, WY, LEAN, TWIST, HEADX, HEADY, HIP0, KNEE0, HIP1, KNEE1, BPITCH, BROLL, DROP, LUNGE, EXT, RB, LB, SIZE }

# Shafts held in one hand beside a shield: gripped a third of the way up, point first, the butt behind the elbow.
const SPEARS := ["spearman", "heavy_spear", "netman"]
const CHOKE := {"spearman": -0.62, "heavy_spear": -0.75, "netman": -0.5}
static var now := 0.0             # the battle's clock, for men who move together
var team := 0
var kind := "sword"
var like := "sword"     # whose body and moves he has
var shots := 0
var duck := false       # told to hold, and arrows are coming
var form := ""
var number := 0         # his place in the roll of both armies
var k: Dictionary
var _at_arm := 1.5         # reach, range and whether he ever runs out, out of k: asked all the time
var _at_range := 0.0
var _endless := true
var hp := 100.0
var nerve := 0.5
var morale := 0.75
var stamina := 1.0
var state := "hold"
var timer := 0.0
var strike := -1.0
var walk := 0.0
var target: Unit = null
var foes := 0
var move := ""          # the blow he is in the middle of
var expect_block := false
var blocked := false
var guard := ""         # "high", "front", "left" or "right"
var guard_t := 0.0
var guard_hit := 0.0
var down_t := 0.0
var down_len := 2.0
var _gait := 0.0
var _ahead := 0.0          # ground speed forward and to his left, m/s
var _aside := 0.0
# the stride, worked out afresh each frame and laid over the pose without the joints' lag. Looks only.
var hip_at := [0.0, 0.0]     # thigh and knee of each leg while he steps
var knee_at := [0.0, 0.0]
var out_at := [0.0, 0.0]     # and how far the leg is out to the side
var heel := [0.0, 0.0]       # how far the heel is off the ground, m
var toe_down := [0.0, 0.0]   # tip of the foot: + is toes down
var hop := 0.0               # off the ground between two running steps
var hip_twist := 0.0         # his hips turn against his shoulders
var sway := 0.0              # weight over the foot that bears him
var _strides := 0.0          # how much of his legs the stride has
var _stride_on := 0.0
var _braking := 0.0          # pulling up: the braced pose takes the legs back
var _yaw_was := INF
var _yawing := 0.0           # how fast he is turning, rad/s
const THIGH := 0.431
const SHIN := 0.438
const REACH_LEG := 0.868
const PACE := 0.82           # ground a walking foot covers while it bears him, m
const BOUND := 0.86          # and a running one
const NONE := {}
var _clock := 0.0
var mass := 1.0
var _quirk := 0.0          # his own habits
var _near := true
var _hurt := ""            # where the worst of it is
var _aim_w := 0.0          # how surely the weapon is on its mark
var _aim_at := Vector3.ZERO
var _aim_deep := 0.0
var _accel := 0.0
var _face_down := false

# he has something to shoot or throw
func shoots() -> bool:
	return _at_range > 0.0 and (shots > 0 or _endless)

# down behind his shield, or behind a friend's
func ducks() -> bool:
	return duck and state in ["hold", "wait"]

func reach() -> float:
	return _at_range if shoots() else _at_arm

func _stance() -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(SIZE)
	p[RX] = -0.25
	p[RZ] = -0.12
	p[LX] = -0.2
	p[LZ] = 0.12
	p[WP] = -0.4
	p[LEAN] = 0.05
	p[RB] = 0.5
	p[LB] = 0.45
	var fighting := state in ["duel", "strike", "wait", "laststand", "waver"]
	match like:
		"pike":
			p[RX] = -0.35
			p[RB] = 1.0
			p[WP] = -1.45
			if fighting or state == "brace":
				p[RX] = -0.5
				p[WP] = -0.02 if fighting else 0.12
				p[LX] = -1.15
				p[LY] = -0.35
				p[TWIST] = -0.2
		"halberd":
			p[RX] = -0.6
			p[RB] = 0.9
			p[LX] = -0.9
			p[LY] = -0.5
			p[WP] = -0.95 if not fighting else -0.45
		"archer":
			p[WP] = 0.1
			if not mounted and state not in ["flee", "cheer", "yield", "down"]:
				var q1 := fposmod(_quirk * 5.3, 1.0)
				var q2 := fposmod(_quirk * 11.7, 1.0)
				var q3 := fposmod(_quirk * 17.9, 1.0)
				var breath := sin(_clock * (1.2 + q1 * 0.9) + _quirk * TAU)
				var stance := 0.12 + q2 * 0.16
				p[HIP1] = -stance
				p[HIP0] = stance * 0.85
				p[KNEE1] = 0.10 + q1 * 0.14
				p[KNEE0] = 0.08 + q3 * 0.12
				p[DROP] = -0.02 - q2 * 0.03
				p[LEAN] = 0.03 + q1 * 0.07 + breath * 0.015
				p[TWIST] = (q3 - 0.5) * 0.34 - (0.14 if state == "shoot" else 0.0)
				p[HEADX] = (q2 - 0.5) * 0.10 + breath * 0.015
				if state != "shoot":
					p[HEADY] = sin(_clock * (0.45 + q1 * 0.4) + _quirk * TAU) * 0.28 + (q3 - 0.5) * 0.22
					p[RX] = -0.22 - q1 * 0.22
					p[RB] = 0.48 + q2 * 0.35
					p[LX] = -0.28 - q3 * 0.26
					p[LB] = 0.46 + q1 * 0.34
		_:
			if fighting:
				p[RX] = -0.6
				p[RB] = 1.25
				p[WP] = -1.05
				p[TWIST] = -0.15
			if kind in SPEARS:
				p[EXT] = CHOKE[kind]
				var close_foe := target != null and target.alive() and position.distance_squared_to(target.position) < 81.0
				if fighting or state == "brace" or foes > 0 or close_foe:
					p[RX] = -0.34
					p[RZ] = -0.18
					p[RB] = 1.15
					p[WP] = -0.04
					p[WY] = (fposmod(_quirk * 9.7, 1.0) - 0.5) * 0.08
					p[TWIST] = -0.22
				else:      # carried sloped forward at the shoulder
					p[RX] = -0.4
					p[RB] = 1.1
					p[WP] = -1.12
	if shield_node and state not in ["flee", "cheer", "yield"]:
		p[LX] = -0.75 if not fighting else -1.05
		p[LY] = -0.2
		p[LB] = 0.95
	if fighting and not mounted:
		# feet apart, weight low
		p[HIP1] = -0.3
		p[KNEE1] = 0.35
		p[HIP0] = 0.2
		p[KNEE0] = 0.25
		p[DROP] = -0.04
		p[LEAN] = 0.14
		# some stand wide and low, some upright, some with the other foot forward
		var wide := fposmod(_quirk * 7.3, 1.0)
		p[HIP1] -= wide * 0.22
		p[HIP0] += wide * 0.18
		p[KNEE1] += wide * 0.3
		p[DROP] -= wide * 0.05
		p[WP] += (fposmod(_quirk * 13.7, 1.0) - 0.5) * (0.4 if kind not in SPEARS else 0.16)
		p[TWIST] += (fposmod(_quirk * 3.9, 1.0) - 0.5) * 0.3
		if wide < 0.2 and not shield_node:
			p[HIP0] = -0.3
			p[HIP1] = 0.22
	if state == "laststand" and not mounted:
		# unmistakable defiant silhouette from wide camera: planted wide, weapon raised high
		p[HIP1] = -0.52
		p[KNEE1] = 0.58
		p[HIP0] = 0.44
		p[KNEE0] = 0.42
		p[DROP] = -0.12
		p[LEAN] = 0.20 + sin(_clock * 6.5 + _quirk * TAU) * 0.025
		p[TWIST] = -0.28 + sin(_clock * 3.2 + _quirk * TAU) * 0.05
		p[HEADX] = -0.22
		if like == "pike":
			p[RX] = -0.65
			p[WP] = -0.12
			p[RB] = 0.9
		elif like == "halberd":
			p[RX] = -2.15
			p[RZ] = -0.32
			p[RB] = 0.55
			p[WP] = -0.95
			p[LX] = -1.65
			p[LY] = -0.45
		else:
			p[RX] = -2.35
			p[RZ] = -0.55
			p[RB] = 0.45
			p[WP] = -1.35 if kind not in SPEARS else 0.1      # overhand, point at them
		if shield_node:
			p[LX] = -1.32
			p[LY] = -0.30
			p[LB] = 0.68
	elif not mounted and form != "" and state not in ["flee", "cheer", "yield", "down"]:
		_formation_pose(p)
	if not mounted and not fighting and like != "archer" and state in ["hold", "form", "march"]:
		# small per-man variation and a loose ready posture when beside a clash (own dice only)
		var q1 := fposmod(_quirk * 6.7, 1.0)
		var q2 := fposmod(_quirk * 12.9, 1.0)
		var q3 := fposmod(_quirk * 19.3, 1.0)
		var sway := sin(_clock * (1.1 + q1 * 0.8) + _quirk * TAU)
		if state == "hold" or state == "form":
			var wide := 0.08 + q2 * 0.16
			p[HIP1] -= wide
			p[HIP0] += wide * 0.8
			p[KNEE1] += 0.08 + q1 * 0.12
			p[KNEE0] += 0.06 + q3 * 0.10
			p[DROP] -= 0.01 + q2 * 0.03
			p[TWIST] += (q3 - 0.5) * 0.26 + sway * 0.04
			p[LEAN] += (q1 - 0.3) * 0.08 + sway * 0.018
			p[HEADY] += sin(_clock * (0.4 + q2 * 0.35) + _quirk * TAU) * 0.26
		var near_foe := target != null and target.alive() and position.distance_squared_to(target.position) < 64.0
		if near_foe and kind not in SPEARS and like not in ["pike", "halberd"]:
			p[RX] = minf(p[RX], -0.45 - q1 * 0.25)
			p[RB] = maxf(p[RB], 0.95 + q2 * 0.28)
			p[WP] = lerpf(p[WP], -0.82 - q3 * 0.28, 0.7)
			if shield_node:
				p[LX] = minf(p[LX], -0.92 - q2 * 0.18)
				p[LB] = maxf(p[LB], 0.85)
			else:
				p[LX] = minf(p[LX], -0.48 - q3 * 0.20)
				p[LB] = maxf(p[LB], 0.72 + q1 * 0.22)
	if ducks():
		_duck_pose(p)
	elif not mounted and state in ["march", "form", "hold", "wait"]:
		_brace_pose(p)
		if _near and state in ["form", "wait"]:
			_press_pose(p)
	if _near and not mounted and form not in Form.TIGHT and (like == "pike" or like == "halberd") and move == "" and state not in ["flee", "cheer", "yield", "down", "dead"]:
		_clear_shaft(p)
	return p

# Looks only. Raise or choke back long shafts when a friend or foe is too close to level them.
func _clear_shaft(p: PackedFloat32Array) -> void:
	var game := get_parent()
	if game == null or not "grid" in game or game.grid == null:
		return
	var ahead := basis.z.normalized()
	for i in game.grid.near(position, 2.0, team):
		var o: Unit = game.men[i]
		if o == self or not o.alive() or o.state == "down":
			continue
		var to := o.position - position
		to.y = 0.0
		var along := to.dot(ahead)
		if along > 0.30 and along < 2.05 and absf(to.x * ahead.z - to.z * ahead.x) < 0.78:
			p[WP] = minf(p[WP], -1.24 if like == "pike" else -1.18)
			p[EXT] = minf(p[EXT], -0.45 if like == "pike" else -0.35)
			return
	if target != null and target.alive():
		var close_d := 2.1 if like == "pike" else 1.8
		if position.distance_squared_to(target.position) < close_d * close_d:
			p[WP] = minf(p[WP], -0.45 if like == "pike" else -0.78)
			p[EXT] = minf(p[EXT], -0.55 if like == "pike" else -0.40)

# Looks only. Behind a man who is fighting, he sets his shoulder to the back in front.
func _press_pose(p: PackedFloat32Array) -> void:
	var game := get_parent()
	if game == null or not "grid" in game or game.grid == null:
		return
	var ahead := basis.z.normalized()
	for i in game.grid.near(position, 1.5, team):
		var o: Unit = game.men[i]
		if o == self or not o.alive() or o.state not in ["duel", "strike"]:
			continue
		var to := o.position - position
		to.y = 0.0
		if to.dot(ahead) > 0.4 and absf(to.x * ahead.z - to.z * ahead.x) < 0.7:
			p[LEAN] = 0.3 + sin(_clock * 3.0 + _quirk * TAU) * 0.04      # the heave of the press
			p[DROP] = -0.09
			p[HIP1] = -0.55
			p[KNEE1] = 0.55
			p[HIP0] = 0.4
			p[KNEE0] = 0.3
			p[HEADX] = 0.1
			if shield_node:
				p[LX] = -1.35
				p[LB] = 0.6
			return

# Looks only. Long points come down as the enemy nears; men with a horse bearing down on them set their feet.
func _brace_pose(p: PackedFloat32Array) -> void:
	# coming up to a manned wall: shields go up
	var game := get_parent()
	if Siege.on and team == Siege.ATK and shield_node and state in ["march", "form"] and game != null and "siege" in game and game.siege != null:
		var out: float = position.z - World._keep_wall_z
		if out > 1.0 and out < 34.0:
			p[LX] = -2.55
			p[LY] = -0.3
			p[LB] = 0.45
			p[HEADX] = 0.3
			p[LEAN] += 0.12
			return
	if target == null or not target.alive():
		return
	var far := position.distance_to(target.position)
	if target.mounted and target.run_up > 0.2 and far < 14.0:
		p[DROP] = -0.14
		p[HIP1] = -0.62
		p[KNEE1] = 0.7
		p[HIP0] = 0.3
		p[KNEE0] = 0.45
		p[LEAN] = 0.26
		if shield_node:
			p[LX] = -1.3
			p[LY] = -0.4
			p[LB] = 0.75
		if like == "pike" or kind in SPEARS:
			p[RX] = -0.6
			p[WP] = 0.1
			p[RB] = 1.0
	elif (like == "pike" or kind in SPEARS) and far < 9.0:
		var down := clampf((9.0 - far) / 5.0, 0.0, 1.0)
		p[RX] = lerpf(p[RX], -0.55, down)
		p[WP] = lerpf(p[WP], -0.02, down)
		p[LEAN] += 0.1 * down

# low, head down, and whatever shield there is up in front of it
func _duck_pose(p: PackedFloat32Array) -> void:
	p[LEAN] = 0.24
	p[HEADX] = 0.32
	if shield_node:
		p[DROP] = -0.2
		p[HIP1] = -0.95
		p[KNEE1] = 1.0
		p[HIP0] = 0.05
		p[KNEE0] = 0.85
		p[LX] = -1.5
		p[LY] = -0.42
		p[LB] = 0.75
	else:
		p[DROP] = -0.43
		p[HIP1] = -1.42
		p[KNEE1] = 1.48
		p[HIP0] = 0.1
		p[KNEE0] = 1.55

# read-only visual rank inside tight formations (0 = front row, 1 = second, 2+ = rear)
func _form_rank() -> int:
	var game := get_parent()
	if game == null:
		return 0
	var grid_var: Variant = game.get("grid")
	var men_var: Variant = game.get("men")
	if grid_var == null or not (men_var is Array):
		return 0
	var fwd := basis.z.normalized()
	var ahead_n := 0
	for i in grid_var.near(position, 3.2, team):
		var o: Unit = men_var[i]
		if o != self and o.alive() and o.form == form:
			var to := o.position - position
			to.y = 0.0
			var along := to.dot(fwd)
			var side_d := absf(to.x * fwd.z - to.z * fwd.x)
			if along > 0.45 and side_d < 0.72:
				ahead_n += 1
	return ahead_n

# distinct silhouettes for wall, roof, hedge and ring
func _formation_pose(p: PackedFloat32Array) -> void:
	match form:
		"wall":
			p[HIP1] = -0.28
			p[KNEE1] = 0.30
			p[HIP0] = 0.18
			p[KNEE0] = 0.24
			p[DROP] = -0.04
			p[LEAN] = 0.16
			p[HEADX] = 0.14
			if shield_node:
				p[LX] = -1.20
				p[LY] = -0.22 if kind in SPEARS else -0.44
				p[LB] = 0.80
				p[RX] = -0.58 if kind in SPEARS else -0.78
				p[RZ] = -0.18 if kind in SPEARS else -0.06
				p[RB] = 1.12
				p[WP] = -0.04 if kind in SPEARS else -0.18
			elif like == "pike":
				p[RX] = -0.60
				p[WP] = -0.06
				p[RB] = 0.95
		"roof":
			var rk := _form_rank()
			p[DROP] = -0.06
			p[HIP1] = -0.28
			p[KNEE1] = 0.34
			p[HIP0] = 0.20
			p[KNEE0] = 0.26
			p[LEAN] = 0.14 if rk == 0 else 0.08
			p[HEADX] = 0.26
			# tucked weapons stay under the canopy
			p[RX] = -0.32
			p[RZ] = -0.14
			p[RB] = 1.15
			p[WP] = -0.08 if kind in SPEARS else 0.55
			if shield_node:
				if rk == 0:
					# front wall of shields locked tightly upright
					p[LX] = -1.24
					p[LY] = -0.34
					p[LZ] = 0.02
					p[LB] = 0.72
				else:
					# rear ranks hoist shields slightly angled forward like overlapping shingles
					p[LX] = -2.68
					p[LY] = -0.26
					p[LZ] = 0.06
					p[LB] = 0.26
		"hedge":
			var rk := _form_rank()
			if rk == 0:
				# front rank crouches braced, feet planted, shield pushed LEFT so spear clears rim
				p[DROP] = -0.10
				p[HIP1] = -0.58
				p[KNEE1] = 0.66
				p[HIP0] = 0.22
				p[KNEE0] = 0.42
				p[LEAN] = 0.22
				p[HEADX] = -0.06
				if shield_node:
					p[LX] = -1.04
					p[LY] = 0.16
					p[LZ] = 0.34
					p[LB] = 0.90
				if like == "pike" or kind in SPEARS:
					p[RX] = -0.62
					p[RY] = -0.06
					p[RZ] = -0.34
					p[RB] = 1.05
					p[WP] = 0.12
					p[WY] = 0.0
			elif rk == 1:
				# second rank levels horizontally over front shoulders
				p[DROP] = -0.05
				p[HIP1] = -0.34
				p[KNEE1] = 0.38
				p[HIP0] = 0.22
				p[KNEE0] = 0.28
				p[LEAN] = 0.16
				if shield_node:
					p[LX] = -1.02
					p[LY] = 0.12
					p[LZ] = 0.26
					p[LB] = 0.90
				if like == "pike" or kind in SPEARS:
					p[RX] = -0.96
					p[RZ] = -0.26
					p[RB] = 0.88
					p[WP] = -0.04
					p[WY] = 0.0
			else:
				# rear ranks angle points forward-upward (bristling schiltron, never vertical poles)
				p[DROP] = -0.03
				p[HIP1] = -0.26
				p[KNEE1] = 0.30
				p[HIP0] = 0.18
				p[KNEE0] = 0.22
				p[LEAN] = 0.12
				if shield_node:
					p[LX] = -1.02
					p[LY] = 0.10
					p[LZ] = 0.22
					p[LB] = 0.88
				if like == "pike" or kind in SPEARS:
					p[RX] = -0.82
					p[RZ] = -0.22
					p[RB] = 0.82
					p[WP] = -0.58 if rk == 2 else -0.82
					p[WY] = 0.0
		"ring":
			var rk := _form_rank()
			p[DROP] = -0.04
			p[HIP1] = -0.28
			p[KNEE1] = 0.30
			p[HIP0] = 0.18
			p[KNEE0] = 0.24
			p[LEAN] = 0.16
			if shield_node:
				p[LX] = -1.10
				p[LY] = 0.02 if kind == "spearman" else -0.40
				p[LZ] = 0.16 if kind == "spearman" else 0.0
				p[LB] = 0.84
			if like == "pike" or kind in SPEARS:
				p[RX] = -0.78
				p[RZ] = -0.26
				p[RB] = 0.92
				p[WP] = 0.04 if rk == 0 else -0.38

# how much of the cycle each foot is on the ground: most of it at a walk, little of it at a run
func _duty(run: float) -> float:
	return lerpf(0.62, 0.36, run)

# ground covered in one whole cycle, so that a bearing foot stays where it was put
func _cycle() -> float:
	var run := clampf((_gait - 1.0) / 0.45, 0.0, 1.0)
	var bear := lerpf(PACE, BOUND, run) * clampf(0.45 + 0.55 * _gait, 0.5, 1.0)
	return bear / _duty(run) * scale.y * (0.95 + _quirk * 0.1)

# thigh and knee that put the ankle so far ahead of the hip and so far under it
func _leg_to(i: int, ahead: float, under: float) -> void:
	var far := clampf(Vector2(ahead, under).length(), 0.3, REACH_LEG)
	var fold := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - far * far) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	var lift := acos(clampf((THIGH * THIGH + far * far - SHIN * SHIN) / (2.0 * THIGH * far), -1.0, 1.0))
	hip_at[i] = -(atan2(ahead, under) + lift)
	knee_at[i] = fold

# Where each foot is: set down in front, left where it is while he passes over it,
# rolled off the toe and swung through. The knees follow from that.
func _stride(limp: float) -> void:
	var run := clampf((_gait - 1.0) / 0.45, 0.0, 1.0)
	var go := smoothstep(0.03, 0.22, _gait)
	var spin_step := smoothstep(0.7, 2.2, absf(_yawing)) * (1.0 - go)
	_stride_on = maxf(go, spin_step)
	if _stride_on <= 0.0:
		return
	var duty := _duty(run)
	var bear := _cycle() * duty / scale.y * go
	var v := maxf(sqrt(_ahead * _ahead + _aside * _aside), 0.001)
	var way := -1.0 if _ahead < -0.1 else 1.0
	var fore := _ahead / v * way
	var across := _aside / v * way
	var ahead := [0.0, 0.0]
	var up := [0.0, 0.0]
	var reach := [1.0, 1.0]        # the lowest the hips must be for this foot
	for i in 2:
		var c := fposmod(walk / TAU - 0.25 + 0.5 * i, 1.0)
		var z := 0.0
		if c < duty:
			var t := c / duty
			z = bear * (0.5 - t)
			# the heel comes down first and leaves first
			var off := smoothstep(0.62, 1.0, t)
			heel[i] = off * lerpf(0.09, 0.12, run) * go
			toe_down[i] = (off * 0.75 - (1.0 - smoothstep(0.0, 0.22, t)) * 0.28 * (1.0 - run)) * go
			up[i] = heel[i]
			reach[i] = up[i] + sqrt(maxf(REACH_LEG * REACH_LEG - pow(z * fore, 2.0), 0.09))
		else:
			var t := (c - duty) / (1.0 - duty)
			var e := t * t * (3.0 - 2.0 * t)
			z = bear * (e - 0.5)
			var high := lerpf(0.11, 0.38, run) * (limp if i == 1 else 1.0) * (1.0 - spin_step * 0.4)
			up[i] = sin(PI * pow(t, lerpf(0.9, 0.7, run))) * high * maxf(go, spin_step) + 0.09 * (1.0 - smoothstep(0.0, 0.3, t)) * go
			heel[i] = 0.0
			toe_down[i] = lerpf(0.75, -0.28 * (1.0 - run), smoothstep(0.0, 0.85, t)) * go
		ahead[i] = z
	# a running man sinks into each step; a walking one is highest passing over his foot
	var hips := minf(REACH_LEG - lerpf(0.012, 0.075, run) * go, minf(reach[0], reach[1]))
	for i in 2:
		_leg_to(i, ahead[i] * fore, hips - up[i])
		out_at[i] = atan2(ahead[i] * across, hips)
	var c0 := fposmod(walk / TAU - 0.25, 1.0)
	# off the ground between the steps of a run
	var half := fposmod(c0, 0.5)
	hop = sin(PI * clampf((half - duty) / maxf(0.5 - duty, 0.01), 0.0, 1.0)) * 0.07 * run * go
	var bearing := sin(TAU * (c0 - duty * 0.5 + 0.25))
	sway = -bearing * 0.028 * go * (1.0 - run)
	hip_twist = cos(TAU * c0) * (0.11 + 0.07 * run) * go * fore

func _walking(p: PackedFloat32Array) -> void:
	var limp := 1.0 - 0.5 * clampf(1.0 - hp / (k.hp * 0.5), 0.0, 1.0)
	var run := clampf(_gait - 1.0, 0.0, 1.0) * (1.0 if _ahead > 0.0 else 0.0)
	var on := smoothstep(0.03, 0.3, _gait)
	var v := maxf(_gait * (2.2 if mounted else 1.5), 0.01)
	var fore := _ahead / v
	var s := sin(walk)
	var swing_of := _span() * on
	p[LEAN] += run * 0.25 + on * 0.04
	# weight: pitches into a start, rocks back off a stop
	if mounted:
		p[BPITCH] -= clampf(_accel * 0.012, -0.12, 0.12)
	else:
		p[LEAN] += clampf(_accel * 0.07 * mass, -0.34, 0.38)
		# pulling up: front foot planted out, knees taking it
		var stop := clampf((-_accel - 1.0) * 0.25, 0.0, 1.0)
		if stop > 0.0:
			p[HIP1] -= 0.5 * stop
			p[KNEE1] += 0.3 * stop
			p[KNEE0] += 0.55 * stop
			p[DROP] -= 0.1 * stop
			_braking = stop
		# no two men carry themselves alike on the march: a roll of the shoulders, a heavier step
		p[BROLL] += sin(walk + _quirk * TAU) * swing_of * (0.03 + fposmod(_quirk * 5.7, 1.0) * 0.07)
		p[LEAN] += sin(walk * 2.0 + _quirk * 9.0) * swing_of * 0.05
		p[HEADY] += sin(walk * 0.31 + _quirk * 17.0) * 0.18 * on
		# badly hurt: stooped, and every so often he nearly goes down
		var bad := clampf(1.0 - hp / (k.hp * 0.45), 0.0, 1.0)
		if bad > 0.0:
			var trip := pow(maxf(0.0, sin(_clock * 1.7 + _quirk * TAU)), 12.0) * on
			p[LEAN] += bad * 0.25 + trip * 0.4
			p[HEADX] += bad * 0.3
			p[DROP] -= bad * 0.05 + trip * 0.16
		# and leans in to a turn
		p[BROLL] -= clampf(_yawing * v * 0.022, -0.13, 0.13)
		_stride(limp)
	p[RB] += run * 0.6
	p[LB] += run * 0.6
	p[TWIST] -= s * swing_of * fore * (0.2 + run * 0.1)
	# a free arm swings against the leg; one with a weapon or a shield hardly does
	if like in ["sword", "horse", "knight", "archer"] and state in ["march", "flee", "hold", "form"] and not mounted:
		p[RX] += s * swing_of * fore * (0.55 + run * 0.5)
		p[RB] += maxf(0.0, -s) * swing_of * (0.5 + run)
	if not shield_node and like not in ["pike", "halberd"] and not mounted:
		p[LX] -= s * swing_of * fore * (0.6 + run * 0.5)
		p[LB] += maxf(0.0, s) * swing_of * (0.5 + run)
	# standing, he shifts his weight from one leg to the other
	if not mounted and on < 1.0 and state in ["hold", "wait", "form"] and foes == 0:
		var rest := (1.0 - on) * (1.0 - _strides)
		var lean_on := sin(_clock * (0.33 + _quirk * 0.2) + _quirk * TAU)
		lean_on = lean_on * lean_on * lean_on
		sway = lean_on * 0.032 * rest
		p[KNEE0] += maxf(0.0, lean_on) * 0.16 * rest
		p[HIP0] -= maxf(0.0, lean_on) * 0.07 * rest
		p[KNEE1] += maxf(0.0, -lean_on) * 0.16 * rest
		p[HIP1] -= maxf(0.0, -lean_on) * 0.07 * rest
		p[HEADY] += sin(_clock * (0.21 + _quirk * 0.1) + _quirk * 11.0) * 0.28 * rest

# nothing of the last stride left over
func _no_stride() -> void:
	_stride_on = 0.0
	_braking = 0.0
	hop = 0.0
	hip_twist = 0.0
	sway = 0.0
	for i in 2:
		heel[i] = 0.0
		toe_down[i] = 0.0
		out_at[i] = 0.0

func _mood(p: PackedFloat32Array) -> void:
	# spent: bent, guard sagging, heaving for breath
	var tired := clampf((0.6 - stamina) / 0.6, 0.0, 1.0)
	p[LEAN] += tired * 0.3 + sin(_clock * (2.2 + tired * 4.0)) * (0.012 + tired * 0.05)
	p[HEADX] += tired * 0.25
	p[RX] += tired * 0.25
	p[RB] -= tired * 0.4
	if shield_node:
		p[LX] += tired * 0.5
		p[LB] -= tired * 0.35
	if like != "pike":
		p[WP] += tired * (0.15 if kind in SPEARS else 0.65)
	var wound := clampf(1.0 - hp / (k.hp * 0.6), 0.0, 1.0)
	p[LEAN] += wound * 0.18
	if wound > 0.2 and state != "strike":
		match _hurt:
			"leg":
				# drops onto the bad leg every other step and hurries off it
				var dip := maxf(0.0, sin(walk)) * clampf(_gait * 2.0, 0.0, 1.0)
				p[DROP] -= (0.03 + dip * 0.11) * wound
				p[BROLL] += (0.06 + dip * 0.2) * wound
				p[KNEE1] += 0.35 * wound
			"head":
				p[HEADX] += 0.45 * wound
				p[HEADY] += sin(_clock * 1.9) * 0.35 * wound
				p[BROLL] += sin(_clock * 1.3) * 0.07 * wound
			_:
				if not shield_node and like != "pike" and like != "halberd":
					# holds it
					p[LX] = -0.75
					p[LY] = -0.85 if _hurt == "gut" else -1.3
					p[LB] = 1.5
				p[LEAN] += 0.2 * wound if _hurt == "gut" else 0.0
				p[TWIST] += 0.0 if _hurt == "gut" else 0.3 * wound
	# afraid: leaning away, shoulders up, looking round for a way out
	var fear := clampf((0.6 - morale) / 0.4, 0.0, 1.0)
	if state == "waver" and not mounted:
		# unmistakable cowering/hesitant posture from battle camera
		var tremor := sin(_clock * 14.0 + _quirk * TAU) * 0.045
		p[DROP] -= 0.14
		p[HIP0] = 0.34
		p[KNEE0] = 0.56
		p[HIP1] = -0.52
		p[KNEE1] = 0.44
		p[LEAN] = -0.26 + sin(_clock * 3.2 + _quirk * TAU) * 0.04
		p[TWIST] += sin(_clock * 2.8 + nerve * 20.0) * 0.14 + tremor
		p[BROLL] += tremor * 0.8
		p[HEADX] = 0.32
		p[HEADY] = sin(_clock * 3.6 + _quirk * TAU) * 0.72
		p[RX] = -0.28 + tremor * 2.0
		p[RZ] = -0.32
		p[RB] = 1.48
		p[WP] = -0.06 if kind in SPEARS else 0.42
		p[WY] = 0.14 if kind in SPEARS else 0.58
		if shield_node:
			p[LX] = -1.32
			p[LY] = -0.42
			p[LB] = 1.05
		else:
			p[LX] = -1.82
			p[LY] = -0.58
			p[LB] = 1.56
	elif state != "flee" and state != "cheer" and state != "laststand":
		p[LEAN] -= fear * 0.16
		p[HEADX] += fear * 0.15
		var glance := sin(_clock * 1.7 + nerve * 31.0)
		if fear > 0.4 and glance > 0.55:
			p[HEADY] += signf(sin(_clock * 0.43 + nerve * 9.0)) * 1.1

# between blows nobody stands still: weight from foot to foot, the point circling,
# a twitch that might have been a blow, and two shields leaning on each other
func _footwork(p: PackedFloat32Array) -> void:
	var t := _clock * (1.8 + _quirk) + _quirk * TAU
	p[DROP] += sin(t * 1.7) * 0.022
	p[TWIST] += sin(t * 0.6) * 0.1
	p[KNEE0] += maxf(0.0, sin(t * 1.1)) * 0.2
	p[KNEE1] += maxf(0.0, -sin(t * 1.1)) * 0.2
	if like != "pike" and kind not in SPEARS:
		p[WP] += sin(t * 1.3) * 0.14
		p[WY] += cos(t * 1.3) * 0.18
	elif kind in SPEARS:
		# steady bristling point wall, small breathing drift only
		p[WP] += sin(t * 1.2) * 0.035
		p[WY] += cos(t * 0.9) * 0.035
	if sin(t * 0.43) > 0.9:
		var jab := sin(t * 5.0)
		p[RX] -= maxf(0.0, jab) * 0.45
		p[HIP1] -= maxf(0.0, jab) * 0.3
		p[LEAN] += jab * 0.1
	var e := target
	if shield_node == null or e == null or e.shield_node == null or e.state != "duel" or e.move != "":
		return
	var gap := Vector2(e.position.x - position.x, e.position.z - position.z).length()
	if gap > 1.7 or sin(now * 1.3 + (number + e.number) * 2.4) < 0.55:
		return
	var heave := sin(now * 7.0 + _quirk * TAU) * 0.06
	p[LX] = -1.5
	p[LY] = -0.45
	p[LB] = 0.85
	p[LEAN] = 0.4 + heave
	p[TWIST] = -0.25
	p[HIP1] = -0.75
	p[KNEE1] = 0.8
	p[HIP0] = 0.55
	p[KNEE0] = 0.35
	p[DROP] = -0.1
	p[LUNGE] += clampf((gap - 0.75) * 0.5, 0.0, 0.45) + heave

func _flail(p: PackedFloat32Array) -> void:
	# unmistakable panicked sprint silhouette from battle camera, arms clear of body
	var ph := walk if _gait > 0.2 else _clock * 10.0 + _quirk * TAU
	var s := sin(ph)
	p[LEAN] = 0.42
	p[DROP] = -0.05 + absf(cos(ph)) * 0.06
	p[RX] = 0.18 + s * 0.68
	p[RY] = 0.0
	p[RZ] = -0.68
	p[RB] = 1.15
	p[WP] = -0.35 if kind == "levy" else 0.85
	p[WY] = -0.35
	if shield_node:
		p[LX] = -0.38 - s * 0.35
		p[LY] = 0.32
		p[LZ] = 0.48
		p[LB] = 0.88
	else:
		p[LX] = -1.95 - s * 0.62
		p[LY] = 0.18
		p[LZ] = 0.62
		p[LB] = 1.25
	p[HEADX] = -0.14
	p[HEADY] = sin(_clock * 2.8 + nerve * 8.0) * 1.15
	if _gait < 0.2:
		p[HIP0] = -s * 0.55
		p[HIP1] = s * 0.55
		p[KNEE0] = 0.35 + maxf(0.0, cos(ph)) * 0.85
		p[KNEE1] = 0.35 + maxf(0.0, -cos(ph)) * 0.85

# Move the pose row p along the keys of a blow or a death, as one curve through
# them. It rests at the windup and wherever a joint turns back, nowhere else.
func _keyed(p: PackedFloat32Array, keys: Array, t: float, end: float) -> void:
	var last := keys.size() - 1
	var i := 0
	while i <= last and t > keys[i][0]:
		i += 1
	var blow: bool = last > 0 and keys[1][0] == 1.0
	var t1: float = keys[i - 1][0] if i > 0 else 0.0
	var t2: float = keys[i][0] if i <= last else end
	var gap := maxf(t2 - t1, 0.001)
	var x := clampf((t - t1) / gap, 0.0, 1.0)
	var x2 := x * x
	var x3 := x2 * x
	var from: Dictionary = keys[i - 1][1] if i > 0 else NONE
	var to: Dictionary = keys[i][1] if i <= last else NONE
	for n in SIZE:
		if not (from.has(n) or to.has(n)):
			continue
		var a: float = from.get(n, p[n])
		var b: float = to.get(n, p[n])
		var slope := (b - a) / gap
		var m1 := 0.0
		var m2 := 0.0
		if i > 0 and not (blow and i == 1):
			var t0: float = keys[i - 2][0] if i > 1 else 0.0
			m1 = _through((a - (keys[i - 2][1].get(n, p[n]) if i > 1 else p[n])) / maxf(t1 - t0, 0.001), slope)
		if i <= last and not (blow and i == 0):
			var t3: float = keys[i + 1][0] if i < last else end
			m2 = _through(slope, ((keys[i + 1][1].get(n, p[n]) if i < last else p[n]) - b) / maxf(t3 - t2, 0.001))
		p[n] = (2.0 * x3 - 3.0 * x2 + 1.0) * a + (x3 - 2.0 * x2 + x) * gap * m1 + (3.0 * x2 - 2.0 * x3) * b + (x3 - x2) * gap * m2

static func _through(before: float, after: float) -> float:
	return 2.0 * before * after / (before + after) if before * after > 0.0 else 0.0

# choose the exact spot the steel is meant for: his shield, his guard, or him
func _seek(p: PackedFloat32Array, t: float, low: bool, other: float) -> void:
	var v := target
	if v == null or not _near or move in ["shoot", "feint", "throw", "trample"] or position.distance_squared_to(v.position) > 30.0:
		return
	var stab := move == "thrust" or move == "pike"
	var skewered := stab and not blocked and t > 1.0 and v.state == "dead"
	var hold := 1.55 if skewered else (1.22 if stab else 1.05)
	if blocked:
		hold = 1.12 if stab else 1.08
	var w := smoothstep(0.6, 0.97, t) * (1.0 - smoothstep(hold, hold + 0.22, t))
	if w <= 0.001:
		return
	_aim_w = w
	var back := position - v.position
	back.y = 0.0
	back = back.normalized()
	if expect_block and v.state != "down":
		_aim_deep = -0.06 if tip > 1.3 else -0.02
		if v.shield_node:
			var n := v._shield_normal(back)
			var thick := 0.06 if "s_pavise" in v.wears else 0.025
			_aim_at = v.shield_node.global_position + n * thick + Vector3(0, 0.12 if move in ["overhead", "chop", "mslash"] else 0.04, 0)
		else:
			_aim_at = v.weapon.global_position + v.weapon.global_basis.z.normalized() * 0.3
	else:
		_aim_deep = 0.18 if stab else 0.12
		var x := 0.0
		var y := 0.3
		match move:
			"slash_r":
				x = 0.14
				y = 0.42
			"slash_l":
				x = -0.14
				y = 0.42
			"overhead", "chop", "mslash":
				x = 0.14 * (other - 0.5)
				y = 0.64
			"thrust", "pike":
				x = 0.18 * (other - 0.5)
				y = 0.14 if other < 0.45 else 0.38
		_aim_at = v.torso.to_global(Vector3(x, 0.25 if low else y, 0.0))
	if stab and t > hold - 0.05:
		# wrench it back out, leaning away from whatever holds it
		var out := smoothstep(hold - 0.05, hold + 0.2, t)
		_aim_deep = lerpf(_aim_deep, -0.3, out)
		if skewered:
			p[LEAN] -= 0.45 * out
			p[HIP1] -= 0.3 * out
			p[KNEE0] += 0.5 * out
			p[RB] += 0.7 * out

# elbows fold in the windup and drive straight into the blow
func _bend(p: PackedFloat32Array, t: float, end: float) -> void:
	if move == "shoot":
		var out := smoothstep(0.0, 0.3, t)
		p[LB] = lerpf(p[LB], 0.06, out * (1.0 - smoothstep(1.1, end, t)))
		p[RB] = lerpf(p[RB], 0.35 + 1.85 * smoothstep(0.35, 0.95, t), out * (1.0 - smoothstep(1.0, end, t)))
		return
	var fold := 1.7 if move != "trample" else 0.9
	var arm := LB if move == "bash" else RB
	var b := lerpf(p[arm], fold, smoothstep(0.0, 0.6, t))
	b = lerpf(b, 0.12, pow(clampf((t - 0.65) / 0.35, 0.0, 1.0), 1.5))
	p[arm] = lerpf(b, p[arm], smoothstep(1.25, end, t))

# make the weapon arrive where the man is: step in if short, slide the shaft if long
func _aim(p: PackedFloat32Array, t: float) -> void:
	if target == null or move in ["shoot", "feint", "trample", "throw"]:
		return
	var len: float = (tip + float(CHOKE.get(kind, 0.0))) if tip > 0.0 else float({"pike": 2.8, "halberd": 1.7, "knight": 1.0, "horse": 1.0}.get(like, 1.55 if kind in SPEARS else 0.75))
	var lean := 0.4
	var reach := 0.5 * sin(lean) + 0.62 * 0.95 + len * 0.95
	if move == "bash":
		reach = 0.7
	reach *= rig.basis.z.length()
	var want := Vector2(target.position.x - position.x, target.position.z - position.z).length() - reach
	want -= 0.45 if expect_block else 0.12
	var w := clampf(1.0 - absf(t - 1.0) / 0.65, 0.0, 1.0)
	if mounted:
		p[LEAN] += clampf(want, 0.0, 0.8) * 0.4 * w
		return
	if tip > 1.3 or like == "pike" or like == "halberd" or kind in SPEARS:
		var spear := kind in SPEARS
		p[EXT] += clampf(want, -1.1 if spear else -1.4, 0.35 if spear else 0.0) * w
		p[LUNGE] += clampf(want, 0.0, 0.45 if spear else 0.7) * w
	else:
		p[LUNGE] += clampf(want, -0.3, 0.75) * w

func _guard_pose(p: PackedFloat32Array, delta: float) -> void:
	guard_t += delta
	var out := guard_hit + 0.3
	if guard_t > out + 0.2:
		guard = ""
		return
	var w := smoothstep(0.0, guard_hit * 0.75, guard_t) * (1.0 - smoothstep(out, out + 0.2, guard_t))
	var g := p.duplicate()
	if shield_node:
		g[LB] = 0.75
		g[LX] = -2.15 if guard == "high" else -1.3
		g[LY] = {"left": 0.15, "right": -0.85, "high": -0.2, "front": -0.4}[guard]
		g[RX] = -0.38 if kind in SPEARS else -0.4
		g[WP] = -1.2 if kind not in SPEARS else -0.06
		g[HEADX] += 0.2
	elif like == "pike" or like == "halberd":
		# the shaft across the line of the blow
		g[RX] = -2.2 if guard == "high" else -1.2
		g[RB] = 0.8
		g[LX] = g[RX]
		g[RY] = 0.45
		g[LY] = -0.55
		g[WY] = 1.45
		g[WP] = -0.15
	else:
		g[RB] = 1.0
		match guard:
			"high":
				g[RX] = -2.35
				g[RY] = 0.35
				g[WP] = -0.25
				g[WY] = 1.35
			"left":
				g[RX] = -1.2
				g[RY] = 0.85
				g[WP] = -1.35
				g[WY] = 0.5
				g[TWIST] = 0.35
			"right":
				g[RX] = -1.1
				g[RY] = -0.6
				g[WP] = -1.35
				g[WY] = -0.4
				g[TWIST] = -0.35
			_:
				g[RX] = -1.05
				g[RY] = 0.7
				g[WP] = -0.75
				g[WY] = 0.7
	g[KNEE0] += 0.2
	g[KNEE1] += 0.2
	g[DROP] -= 0.07
	var shock := maxf(0.0, 1.0 - absf(guard_t - guard_hit - 0.08) / 0.14)
	g[LEAN] -= shock * 0.25
	for n in SIZE:
		p[n] = lerpf(p[n], g[n], w)

func _down_pose(p: PackedFloat32Array, delta: float) -> void:
	down_t += delta
	var up := maxf(down_len - 1.1, 0.7)
	var keys := [
		[0.45, {BPITCH: -1.45, DROP: 0.12, LEAN: -0.1, RX: -1.6, RZ: -0.9, LX: -1.2, LZ: 0.8, HIP0: -0.4, KNEE0: 0.7, HIP1: -0.15}],
		[up, {BPITCH: -1.45, DROP: 0.12, LEAN: 0.2, HEADX: 0.5, RX: -0.9, RZ: -0.7, LX: -1.3, LZ: 0.4, HIP0: -0.55, KNEE0: 1.05, HIP1: -0.25, KNEE1: 0.45}],
		# up onto one knee first
		[up + 0.55, {DROP: -0.4, LEAN: 0.55, HEADX: -0.2, HIP1: -1.5, KNEE1: 1.5, HIP0: 0.1, KNEE0: 1.5, RX: -0.3}]]
	if _face_down:
		keys = [
			[0.4, {BPITCH: 1.45, DROP: 0.13, LEAN: -0.15, HEADX: -0.4, RX: -2.5, RZ: -0.5, LX: -2.3, LZ: 0.6, KNEE0: 0.5, HIP1: -0.3}],
			[up, {BPITCH: 1.45, DROP: 0.13, LEAN: -0.35, HEADX: -0.5, RX: -2.0, LX: -2.0, KNEE0: 0.9, KNEE1: 0.4}],
			[up + 0.55, {BPITCH: 0.3, DROP: -0.4, LEAN: 0.5, HIP1: -1.3, KNEE1: 1.5, KNEE0: 1.5, RX: -1.0, LX: -1.1}]]
	_keyed(p, keys, down_t, up + 1.1)
	if down_t > 0.5 and down_t < up:
		# winded, legs stirring
		var stir := sin(down_t * 5.0 + _quirk * TAU)
		p[HIP0] += stir * 0.25
		p[KNEE1] += maxf(0.0, -stir) * 0.6
		p[HEADY] += stir * 0.4

func _span() -> float:
	return 0.5 * sqrt(clampf(_gait, 0.02, 1.9))

# read-only visual poses for care.gd states: resting/binding wounds, limping with helper, helping a friend, pulling a downed man up
func _care_pose(p: PackedFloat32Array) -> bool:
	var game := get_parent()
	if game == null:
		return false
	var care_var: Variant = game.get("care")
	if care_var != null:
		var rest: Dictionary = care_var.get("rest")
		if rest.has(self):
			var r: Dictionary = rest[self]
			if bool(r.get("there", false)):
				# kneeling on one knee, binding wounds, weapon planted low
				var bind := sin(_clock * 3.4 + _quirk * TAU)
				p[DROP] = -0.43
				p[HIP1] = -1.42
				p[KNEE1] = 1.48
				p[HIP0] = 0.10
				p[KNEE0] = 1.55
				p[LEAN] = 0.42 + bind * 0.04
				p[HEADX] = 0.50
				p[HEADY] = bind * 0.10
				p[RX] = -0.42
				p[RZ] = -0.34
				p[RB] = 0.95
				p[WP] = 1.18
				if shield_node:
					# swing shield to side so knee clears it and bandage shows
					p[LX] = -1.16
					p[LY] = 0.25
					p[LZ] = 0.36
					p[LB] = 0.90
				else:
					p[LX] = -0.82 + bind * 0.12
					p[LY] = -0.92
					p[LZ] = 0.05
					p[LB] = 1.62 + cos(_clock * 3.4 + _quirk * TAU) * 0.14
				return false
			# hurt man leaving the line: deep hunched limp, clutching wound
			var limp_dip := maxf(0.0, sin(walk)) * clampf(_gait * 2.0, 0.0, 1.0)
			p[DROP] = -0.10 - limp_dip * 0.09
			p[LEAN] = 0.40
			p[BROLL] = 0.12 + limp_dip * 0.08
			p[HEADX] = 0.36
			p[KNEE1] = maxf(p[KNEE1], 0.32)
			p[RX] = -0.05
			p[RZ] = -0.22
			p[RB] = 0.95
			p[WP] = 0.92
			if shield_node:
				p[LX] = -0.48
				p[LY] = 0.22
				p[LZ] = 0.18
				p[LB] = 0.62
			else:
				p[LX] = -0.78
				p[LY] = -0.95
				p[LB] = 1.68
			return false
		var helps: Dictionary = care_var.get("helps")
		if helps.has(self):
			var v: Unit = helps[self]
			if is_instance_valid(v):
				var local_to := basis.orthonormalized().inverse() * (v.position - position)
				var on_right := local_to.x < 0.0
				p[LEAN] = 0.20
				p[BROLL] = -0.14 if on_right else 0.14
				p[HEADY] = -0.45 if on_right else 0.45
				p[HEADX] = 0.16
				if on_right:
					p[RX] = -1.18
					p[RY] = -0.58
					p[RZ] = -0.28
					p[RB] = 0.72
					p[WP] = 0.55
				else:
					p[LX] = -1.18
					p[LY] = 0.58
					p[LZ] = 0.28
					p[LB] = 0.72
				return false
	# surgeon kneeling to tend hurt men; carpenter kneeling to hammer damaged field works
	if not _near or state not in ["wait", "hold", "march", "form"]:
		return false
	var grid_var: Variant = game.get("grid")
	var men_var: Variant = game.get("men")
	if foes == 0 and state in ["wait", "hold", "form"]:
		if kind == "surgeon" and care_var != null and grid_var != null and men_var is Array:
			var rest_d: Dictionary = care_var.get("rest")
			var lull_var: Variant = game.get("lull")
			var calm: bool = lull_var != null and bool(lull_var.get("calm"))
			var reach_s := 7.0 if calm else 4.5
			for i in grid_var.near(position, reach_s, team):
				var v: Unit = men_var[i]
				if v != self and v.alive() and v.foes == 0 and v.hp < v.k.hp * 0.85 and (calm or (rest_d.has(v) and bool(rest_d[v].get("there", false)))) and v.position.distance_squared_to(position) <= reach_s * reach_s:
					var work := sin(_clock * 4.2 + _quirk * TAU)
					p[DROP] = -0.43
					p[HIP1] = -1.42
					p[KNEE1] = 1.48
					p[HIP0] = 0.10
					p[KNEE0] = 1.55
					p[LEAN] = 0.44 + work * 0.04
					p[HEADX] = 0.48
					p[HEADY] = work * 0.10
					p[LX] = -1.12 + work * 0.14
					p[LY] = -0.32
					p[LB] = 1.12 + cos(_clock * 4.2 + _quirk * TAU) * 0.14
					p[RX] = -1.04 - work * 0.10
					p[RY] = 0.25
					p[RB] = 1.16
					p[WP] = 0.55
					return false
		if kind == "carpenter":
			for wk: Dictionary in Works.pieces:
				if wk.team == team and wk.tough > 0.0 and wk.hp < wk.tough and Vector2(wk.x - position.x, wk.z - position.z).length() < wk.half + 3.2:
					var strike := pow(maxf(0.0, sin(_clock * 5.2 + _quirk * TAU)), 0.65)
					p[DROP] = -0.43
					p[HIP1] = -1.42
					p[KNEE1] = 1.48
					p[HIP0] = 0.10
					p[KNEE0] = 1.55
					p[LEAN] = 0.40 + (1.0 - strike) * 0.08
					p[HEADX] = 0.46
					p[LX] = -1.18
					p[LY] = -0.24
					p[LB] = 0.92
					p[RX] = -0.85 - strike * 1.15
					p[RZ] = -0.10
					p[RB] = 0.65 + strike * 0.55
					p[WP] = 0.22 - strike * 1.05
					return false
	# helper stooping to pull a downed ally to his feet
	if grid_var == null or not (men_var is Array):
		return false
	for i in grid_var.near(position, 1.9, team):
		var o: Unit = men_var[i]
		if o != self and o.alive() and o.state == "down" and o.timer > 0.25:
			p[DROP] = -0.10
			p[HIP1] = -0.42
			p[KNEE1] = 0.56
			p[HIP0] = 0.20
			p[KNEE0] = 0.44
			p[LEAN] = 0.58
			p[HEADX] = 0.36
			if shield_node:
				# weapon arm reaches down to help him up
				p[RX] = -1.42
				p[RY] = 0.12
				p[RB] = 0.25
				p[WP] = 0.85
			else:
				p[LX] = -1.42
				p[LY] = -0.18
				p[LZ] = 0.18
				p[LB] = 0.25
				p[RX] = -0.35
				p[RZ] = -0.36
				p[WP] = -1.65 if like in ["halberd", "pike"] else -0.65
			return true
	return false

# downed man reaches up when an ally stands close pulling him to his feet
func _pullup_reach(p: PackedFloat32Array) -> void:
	if not _near or timer <= 0.25:
		return
	var game := get_parent()
	if game == null:
		return
	var grid_var: Variant = game.get("grid")
	var men_var: Variant = game.get("men")
	if grid_var == null or not (men_var is Array):
		return
	for i in grid_var.near(position, 1.9, team):
		var o: Unit = men_var[i]
		if o != self and o.alive() and o.state in ["wait", "hold", "march", "form"]:
			p[LX] = -2.25
			p[LY] = -0.15
			p[LZ] = 0.30
			p[LB] = 0.28
			p[HEADX] = -0.35
			return
