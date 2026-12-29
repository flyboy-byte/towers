class_name Steed
extends RefCounted
# Bends a horse's one mesh. unit.gd says how fast he goes, when he rears and how he falls; where each hoof is set down,
# how the legs fold over it and how neck and tail swing is worked out here. Looks only.

# his bones, in the order art/make wrote them
enum { TRUNK, CROUP, NECK, NAPE, HEAD, TAIL0, TAIL1, TAIL2, ARM_R, FORE_R, SHANK_R, TOE_R, ARM_L, FORE_L, SHANK_L, TOE_L,
	THIGH_R, GASKIN_R, CANNON_R, FOOT_R, THIGH_L, GASKIN_L, CANNON_L, FOOT_L, SIZE }

# Legs are counted as unit.gd counts them: 0 right hind, 1 right fore, 2 left hind, 3 left fore. Pairs of up and along.
const FIRST := [THIGH_R, ARM_R, THIGH_L, ARM_L]
const LINKS := [[Vector2(-0.210, 0.158), Vector2(-0.393, -0.328), Vector2(-0.339, -0.006)], [Vector2(-0.385, 0.085), Vector2(-0.440, 0.046), Vector2(-0.269, 0.001)]]
# how far the second and third part of a leg turn as it folds
const FOLD := [Vector2(1.0, -0.10), Vector2(-0.80, 1.10)]
const LEAST := [-0.55, 0.0]
const MOST := [1.25, 1.45]
const STEPS := 40
const TOE := [Vector3(0.130, 0.0, -0.560), Vector3(0.137, 0.0, 0.612)]       # the front of the hoof, on the left
const FETLOCK := [Vector3(0.130, 0.243, -0.706), Vector3(0.137, 0.236, 0.462)]
# when each hoof comes down, as a share of the stride: walk, trot, canter, gallop
const BEATS := [[0.50, 0.50, 0.30, 0.10], [0.75, 1.0, 0.58, 0.47], [0.0, 0.0, 0.0, 0.0], [0.25, 0.50, 0.32, 0.35]]
const SPAN := 0.92                                  # metres a hoof goes back under him while it bears

static var turns: PackedVector3Array
static var _reach := [PackedFloat32Array(), PackedFloat32Array()]           # how long a leg is by how far it is folded
static var _way := [PackedFloat32Array(), PackedFloat32Array()]             # and which way its end lies

var node: MeshInstance3D
var state := Vector4.ZERO                           # as with a man: palette row, parts he has lost, blood
var _bones: RID
var _turning := 0.0                                 # rad/s
var _said := Vector4(-1, 0, 0, 0)
var _lead := 1.0                                    # which fore leg goes first in a canter
var _own := 0.0                                     # no two horses nod together
var _walk := INF
var _phase := 0.0
var _speed := 0.0
var _yaw := INF
var _was_clock := -1.0
var _bend := 0.0
var _rested := 0.0

static func ready() -> void:
	if not turns.is_empty():
		return
	turns = Men.data.turns
	for end in 2:
		for i in STEPS + 1:
			var f := lerpf(LEAST[end], MOST[end], i / float(STEPS))
			var to: Vector2 = LINKS[end][0] + _turned(LINKS[end][1], f * FOLD[end].x) + _turned(LINKS[end][2], f * FOLD[end].y)
			_reach[end].append(to.length())
			_way[end].append(atan2(to.y, -to.x))

# a part of a leg turned back by an angle; x is up, y along
static func _turned(p: Vector2, by: float) -> Vector2:
	return Vector2(p.x * cos(by) - p.y * sin(by), p.x * sin(by) + p.y * cos(by))

func _init(u: Figure, m: ArrayMesh, row: int) -> void:
	ready()
	node = MeshInstance3D.new()
	node.mesh = m
	state.x = row
	_own = u.lot * 40.0
	_lead = 1.0 if fmod(_own, 2.0) < 1.0 else -1.0
	_phase = fmod(_own, 1.0)
	u.rig.add_child(node)
	_bones = RenderingServer.skeleton_create()
	RenderingServer.skeleton_allocate_data(_bones, SIZE)
	for i in SIZE:
		RenderingServer.skeleton_bone_set_transform(_bones, i, Transform3D.IDENTITY)
	if node.is_inside_tree():
		_hang()
	node.tree_entered.connect(_hang)

func _hang() -> void:
	RenderingServer.instance_attach_skeleton(node.get_instance(), _bones)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _bones.is_valid():
		RenderingServer.free_rid(_bones)
		if state.x >= 0.0:           # no function of his own can be called any more
			Men.leave(int(state.x))

func strip() -> void:
	if state.x >= 0.0:
		Men.leave(int(state.x))
		state.x = -1.0

func _put(bone: int, at: Vector3, turn: Basis) -> void:
	RenderingServer.skeleton_bone_set_transform(_bones, bone, Transform3D(turn, at - turn * turns[bone]))

func follow(u: Unit) -> void:
	# ---- how far he has come since last time, and how fast that is for him
	var size := u.scale.x
	if _walk == INF:
		_walk = u.walk
	var way := (u.walk - _walk) * 0.6875 / size
	_walk = u.walk
	var fast := u._gait * 2.2 / size
	var tick := clampf(u._clock - _was_clock, 0.0, 0.1) if _was_clock >= 0.0 else 0.016
	_was_clock = u._clock
	_speed = lerpf(_speed, fast, 1.0 - exp(-8.0 * tick))
	var yaw := u.rotation.y
	if _yaw == INF:
		_yaw = yaw
	var alive := u.state != "dead"
	var turning := angle_difference(_yaw, yaw) / maxf(tick, 0.001) if alive else 0.0
	_turning = lerpf(_turning, clampf(turning, -4.0, 4.0), 1.0 - exp(-8.0 * tick))
	_yaw = yaw
	var round_on := smoothstep(0.35, 1.4, absf(_turning)) * (1.0 - smoothstep(0.3, 0.9, fast))
	var on := maxf(smoothstep(0.08, 0.7, fast), round_on)
	# a battle's horses cover less ground than real ones: marching is a walk, and a charge (about 3.6 m/s here) a gallop
	var trot := smoothstep(1.85, 2.35, _speed)
	var canter := smoothstep(2.55, 2.95, _speed)
	var gallop := smoothstep(3.05, 3.5, _speed)
	var stride := lerpf(lerpf(lerpf(1.05 + 0.3 * _speed, 2.0, trot), 2.1, canter), 2.3, gallop)
	_phase = fposmod(_phase + way / stride + minf(absf(_turning), 3.0) * round_on * tick * 0.3, 1.0)
	_rested = 0.0 if on > 0.0 or u.foes > 0 else _rested + tick
	var beat := _phase * TAU
	var t := u._clock * 0.6 + _own
	# ---- his body: a trot throws it up twice a stride, a canter rocks it once
	_bend = lerpf(_bend, clampf(_turning * 0.3, -0.5, 0.5), 1.0 - exp(-7.0 * tick))
	var body := u.body.transform
	var up := asin(clampf(body.basis.z.y, -1.0, 1.0))
	var rear := clampf((up - 0.16) / 0.34, 0.0, 1.0) if alive else 0.0
	var run := on * (1.0 - rear)
	var rock := 0.0
	var ground := [0.0, 0.0, 0.0, 0.0]
	if alive:
		rock = sin(beat - 1.9) * (0.065 * canter - 0.02 * gallop) * run
		var lift := (-cos(beat * 2.0 + 0.6) * 0.022 * trot * (1.0 - canter) + sin(beat * 2.0) * 0.008 * (1.0 - trot) - cos(beat - 0.5) * 0.045 * canter - 0.030 * trot) * run
		var fall := 0.0
		if World._grid_ready:
			# he may stand on a bridge, so what counts is how the field falls away around him
			var here := World.ground(u.position.x, u.position.z) + Terrain.overhang(u.position.x, u.position.z)
			for i in 4:
				var rest: Vector3 = TOE[i % 2]
				var at := u.transform * Vector3(rest.x * (-1.0 if i < 2 else 1.0), 0.0, rest.z)
				ground[i] = clampf((World.ground(at.x, at.z) + Terrain.overhang(at.x, at.z) - here) / size, -0.4, 0.4)
			lift += (ground[0] + ground[1] + ground[2] + ground[3]) * 0.25
			fall = atan((ground[1] + ground[3] - ground[0] - ground[2]) * 0.5 / 1.17)
		var turn := Basis(Vector3.RIGHT, rock - fall * (1.0 - rear))
		var pivot := Vector3(0.0, 1.2, -0.05)
		body = Transform3D(turn, pivot - turn * pivot + Vector3(0.0, lift, 0.0)) * body
		# he banks into a turn taken at speed, about the ground under him
		body = Transform3D(Basis(Vector3.BACK, -clampf(_turning * _speed * 0.03, -0.2, 0.2) * (1.0 - rear)), Vector3.ZERO) * body
		u.body.transform = body
		u.torso.rotation.x -= rock * 0.6
		_ride(u, beat, run, trot * (1.0 - canter), canter * (1.0 - gallop), gallop, rear)
	var b := body.basis
	_put(TRUNK, body * turns[TRUNK], b)
	var loin := b * Basis(Vector3.RIGHT, (-rock * 0.8 + sin(beat + 0.4) * 0.05 * gallop) * run)
	_put(CROUP, body * turns[CROUP], loin)
	# ---- legs
	if alive:
		var bears := SPAN / stride
		var ahead := 1.0 if u._ahead >= -0.1 else -1.0
		var drift := clampf(u._aside / maxf(u._gait * 2.2, 0.4), -1.0, 1.0) * 0.18 * on
		for i in 4:
			var end := i % 2
			var side := -1.0 if i < 2 else 1.0
			var beats: Array = BEATS[i if _lead > 0.0 else (i + 2) % 4]
			var own: float = lerpf(lerpf(lerpf(beats[0], beats[1], trot), beats[2], canter), beats[3], gallop)
			var q := fposmod(_phase - own, 1.0)
			var toe: Vector3 = TOE[end]
			toe.x *= side
			var heel := 0.0                          # how far the hoof is tipped onto its toe
			var over := 0.0
			var z := 0.0
			if q < bears:
				q /= bears
				z = (0.52 if end == 1 else 0.44) - q * SPAN
				heel = smoothstep(0.74, 1.0, q) * 0.75
			else:
				q = (q - bears) / (1.0 - bears)
				var e := q * q * (3.0 - 2.0 * q)
				z = (0.52 if end == 1 else 0.44) - SPAN * (1.0 - lerpf(q, e, 0.75))
				over = sin(PI * pow(q, 0.8)) * lerpf(0.10, 0.26 if end == 1 else 0.20, maxf(trot * 0.6, canter))
				heel = lerpf(0.75, 1.30, smoothstep(0.0, 0.35, q)) * (1.0 - smoothstep(0.45, 0.94, q)) - 0.10 * smoothstep(0.7, 0.95, q) * (1.0 - smoothstep(0.95, 1.0, q))
			toe.z += z * run * ahead
			toe.x += z * drift
			toe.x -= side * 0.045 * canter * run
			toe.y = ground[i] + over * run
			heel *= run
			if on == 0.0 and _rested > 2.5 and end == 0 and int(_own) % 4 == i:
				heel = 0.62 * smoothstep(2.5, 4.0, _rested)       # he rests one hind leg
				toe.z += 0.05
			if rear > 0.0 and end == 1:
				var paw := sin(u._clock * 9.0 + i * 1.3) * 0.5 + 0.5
				toe = toe.lerp(body * Vector3(toe.x, 0.42 + paw * 0.16, 0.66 + paw * 0.18), rear)
				heel = lerpf(heel, 1.5 - up, rear)
			_leg(i, end, side, body, loin if end == 0 else b, toe, heel)
	else:
		_limp(u, body)
	# ---- neck and head: he nods as he walks, stretches as he runs and is never quite still
	var nod := sin(beat * 2.0 + 1.0) * 0.055 * (1.0 - trot) * run + sin(beat - 0.6) * 0.075 * canter * run
	var low := 0.10 * sin(t * 0.37) + 0.05 * sin(t * 0.93 + 1.0) + 0.05
	var gaze := (sin(t * 0.29 + 2.0) * 0.16 + sin(t * 0.71) * 0.07) * (1.0 - run) + _bend
	var neck := nod + low * (1.0 - run) + (0.10 * trot + 0.18 * canter) * run - rear * 0.18
	var poll := -nod * 0.5 - (0.10 * canter + 0.10 * gallop) * run + rear * 0.35 + 0.04 * sin(t * 1.7)
	var tip := 0.0
	if not alive:
		# he goes down with his neck stretched out along the ground
		var gone := smoothstep(0.3, 1.1, u.dead_t)
		neck = lerpf(-0.25, 0.42, gone)
		poll = lerpf(0.2, -0.30, gone)
		gaze = 0.0
		tip = u.side * 0.20 * gone
	var turned := b * Basis(Vector3.BACK, tip) * Basis(Vector3.UP, gaze * 0.55) * Basis(Vector3.RIGHT, neck * 0.6)
	var at := body * turns[NECK]
	_put(NECK, at, turned)
	at += turned * (turns[NAPE] - turns[NECK])
	turned = turned * Basis(Vector3.BACK, tip * 0.5) * Basis(Vector3.UP, gaze * 0.5) * Basis(Vector3.RIGHT, neck * 0.4)
	_put(NAPE, at, turned)
	at += turned * (turns[HEAD] - turns[NAPE])
	_put(HEAD, at, turned * Basis(Vector3.BACK, -tip * 0.4) * Basis(Vector3.UP, gaze * 0.35) * Basis(Vector3.RIGHT, poll))
	# ---- the tail streams behind him, or hangs and flicks
	var flick := pow(maxf(0.0, sin(t * 0.83 + 3.0)), 6.0) * (1.0 - run * 0.7)
	var sway := sin(t * 1.9) * 0.06 + sin(t * 9.0) * 0.45 * flick
	var stream := (0.16 * trot + 0.42 * canter + 0.16 * gallop) * run
	turned = loin * Basis(Vector3.RIGHT, stream + 0.05 + sin(beat * 2.0) * 0.05 * run) * Basis(Vector3.BACK, sway * 0.5)
	at = body * turns[TAIL0]
	_put(TAIL0, at, turned)
	at += turned * (turns[TAIL1] - turns[TAIL0])
	turned = turned * Basis(Vector3.RIGHT, stream * 0.7 + sin(beat * 2.0 - 0.8) * 0.08 * run - up * 0.5) * Basis(Vector3.BACK, sway)
	_put(TAIL1, at, turned)
	at += turned * (turns[TAIL2] - turns[TAIL1])
	_put(TAIL2, at, turned * Basis(Vector3.RIGHT, -stream * 0.35 + sin(beat * 2.0 - 1.6) * 0.12 * run) * Basis(Vector3.BACK, sway * 1.2))
	if state != _said:
		_said = state
		node.set_instance_shader_parameter("state", state)

# the man goes with the horse: rising to the trot, swinging to the canter, up out of the saddle at the gallop
func _ride(u: Unit, beat: float, run: float, trot: float, canter: float, gallop: float, rear: float) -> void:
	var rise := (maxf(0.0, sin(beat + 0.3)) * 0.085 * trot + (0.5 + 0.5 * sin(beat - 1.2)) * 0.025 * canter + (0.075 + sin(beat * 1.0 - 1.0) * 0.015) * gallop) * run
	var fight := 1.0 if u.move != "" or u.guard != "" else 0.0
	u.torso.position.y += rise
	u.torso.rotation.x += (0.1 * trot + 0.06 * canter + 0.32 * gallop) * run * (1.0 - fight * 0.6) + sin(beat - 0.9) * 0.05 * canter * run - rear * 0.15
	u.head.rotation.x -= (0.08 * trot + 0.26 * gallop) * run * (1.0 - fight * 0.6)
	for i in 2:
		u.legs[i].position.y = u.seat + rise
		u.knees[i].rotation.x -= rise * 2.6
	# the rein hand follows the horse's neck
	u.arm_l.rotation.x -= (sin(beat * 2.0 + 1.0) * 0.05 * (1.0 - trot - canter - gallop) + sin(beat - 0.6) * 0.1 * (canter + gallop)) * run

# sets one hoof down: toe is where its front edge stands, heel how far it is tipped onto that edge
func _leg(i: int, end: int, side: float, body: Transform3D, upper: Basis, toe: Vector3, heel: float) -> void:
	var first: int = FIRST[i]
	var level := Basis(Vector3.UP, atan2(body.basis.z.x, body.basis.z.z)) * Basis(Vector3.RIGHT, heel)
	var rest: Vector3 = FETLOCK[end] - TOE[end]
	var foot := toe + level * rest
	var root := body * turns[first]
	var to := upper.inverse() * (foot - root)
	var drop := turns[first + 3].x - turns[first].x
	var out := atan2(to.x, -to.y) - atan2(drop, 0.95)
	var flat := Vector2(-Vector2(to.x, to.y).length() * signf(-to.y), to.z)
	var far := flat.length()
	# how much he has to fold it to be just that long
	var reach: PackedFloat32Array = _reach[end]
	var way: PackedFloat32Array = _way[end]
	var lo := 0
	var hi := STEPS
	if far >= reach[0]:
		# past his reach: the shoulder gives a little, and the hoof leaves the ground if that is not enough
		root += (foot - root).normalized() * minf(far - reach[0], 0.07)
		hi = 0
	elif far <= reach[STEPS]:
		lo = STEPS
	else:
		while hi - lo > 1:
			var mid := (lo + hi) >> 1
			if reach[mid] > far:
				lo = mid
			else:
				hi = mid
	var part := 0.0 if hi <= lo else (reach[lo] - far) / maxf(reach[lo] - reach[hi], 0.00001)
	var fold := lerpf(LEAST[end], MOST[end], (lo + part) / STEPS)
	var lies := lerpf(way[lo], way[maxi(hi, lo)], part)
	var turn := lies - atan2(flat.y, -flat.x)
	var plane := upper * Basis(Vector3.BACK, out)
	var one := plane * Basis(Vector3.RIGHT, turn)
	var two := plane * Basis(Vector3.RIGHT, turn + fold * FOLD[end].x)
	var three := plane * Basis(Vector3.RIGHT, turn + fold * FOLD[end].y)
	_put(first, root, one)
	root += one * (turns[first + 1] - turns[first])
	_put(first + 1, root, two)
	root += two * (turns[first + 2] - turns[first + 1])
	_put(first + 2, root, three)
	root += three * (turns[first + 3] - turns[first + 2])
	_put(first + 3, root, level)

# legs that bear nothing any more go where unit.gd swings them
func _limp(u: Unit, body: Transform3D) -> void:
	for i in 4:
		var end := i % 2
		var first: int = FIRST[i]
		var swing: float = u.hooves[i].rotation.x
		var fold: float = u.hocks[i].rotation.x
		var one := body.basis * Basis(Vector3.RIGHT, swing * (0.45 if end == 1 else 0.7))
		var two := body.basis * Basis(Vector3.RIGHT, swing * (1.0 if end == 1 else 0.7) - (0.0 if end == 1 else fold * 0.9))
		var three := two * Basis(Vector3.RIGHT, fold)
		var root := body * turns[first]
		_put(first, root, one)
		root += one * (turns[first + 1] - turns[first])
		_put(first + 1, root, two)
		root += two * (turns[first + 2] - turns[first + 1])
		_put(first + 2, root, three)
		root += three * (turns[first + 3] - turns[first + 2])
		_put(first + 3, root, three * Basis(Vector3.RIGHT, 0.5 + 0.3 * absf(fold)))
