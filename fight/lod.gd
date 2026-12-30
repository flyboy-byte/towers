class_name Lod
extends RefCounted
# How much of each man is drawn. A few near the camera have all their joints and are posed every frame; the rest of a
# big battle stand in the crowd (crowd.gd), which turns the pages of a book of poses.
# Looks only: the camera decides it, so nothing here may touch the battle.

const ALL := 120           # this few men on the field are all drawn in full
const REACH := 24.0        # and only this close to the camera

const MOTION := ["_aim_w", "_jar", "_jarv", "_give", "_givev", "_sag", "_shove", "_air", "_air_v", "_lift", "_lift_to", "_tilt", "_tilt_to", "_accel", "_ahead", "_aside", "_grip", "hp", "stamina"]

var near := {}             # man -> true while he is drawn in full
var crowd := Crowd.new()
var _frames := 0
var _fine := Quality.version
var _far := PackedFloat32Array()
var _order := PackedFloat32Array()

## the men of one side leave the field, or are drawn up anew. Whoever stays has his own body again until the camera decides
func forget(men: Array[Unit], leaving: int) -> void:
	crowd.forget()
	near.clear()
	_frames = 0
	for u in men:
		u.stand_in = null
		u.rig.visible = true
		if u.team == leaving:
			u.strip()

func draw(men: Array[Unit], cam: Camera3D, delta: float) -> void:
	if _fine != Quality.version:
		_fine = Quality.version
		for u in men:
			u.refit()
		crowd.refine()
	if _frames % 8 == 0:
		_choose(men, cam)
	_frames += 1
	for u in men:
		if not u.visible:       # lying in wait among trees, for all the player knows
			crowd.hide(u)
		elif near.has(u):
			u.pose(delta)
		else:
			_stand_in(u, delta)
	crowd.flush()
	Men.flush()

# who is close enough to be worth his joints
func _choose(men: Array[Unit], cam: Camera3D) -> void:
	var n := men.size()
	if _far.size() != n:
		_far.resize(n)
	var eye := cam.position
	var ahead := -cam.basis.z
	for i in n:
		var u := men[i]
		var to := u.position - eye
		var d := to.length()
		if d > 4.0 and to.dot(ahead) < d * 0.7:
			d += 1000.0         # out of the picture
		if u.settled:
			d += 500.0          # settled corpses yield full-rig slots to living fighters
		_far[i] = d
	var cut := 1e9
	if n > ALL:
		if _order.size() != n:
			_order.resize(n)
		for i in n:
			_order[i] = _far[i]
		_order.sort()
		cut = minf(_order[Quality.MEN[Quality.level] - 1], REACH)       # otherwise at most about so many
	for i in n:
		var u := men[i]
		# a horse or an engine is too odd to stand in for, and there are few
		var full := u.kind == "ballista" or u.mounted or (not u.settled and _far[i] <= cut * (1.15 if near.has(u) else 1.0))
		if full and not near.has(u):
			near[u] = true
			u.rig.visible = true
			crowd.hide(u)
		elif not full:
			near.erase(u)

# one of the crowd: keep his clock and footing going, and turn to the page that shows what he does
func _stand_in(u: Unit, delta: float) -> void:
	if not u.rig.visible:
		if u.settled:
			return
		# what he does is looked at every third frame; he still moves every frame
		if (u.number + _frames) % 3 != 0:
			crowd.move(u)
			return
		delta *= 3.0
	u.rig.visible = false
	if delta > 0.0 and not u.settled:
		u.flinch += delta
		u._clock += delta
		if not u.alive() and u.knock.length_squared() > 0.01:
			u.position += u.knock * delta
			u.knock *= exp(-7.0 * delta)
		u._ground(delta)
		u.guard = ""
		if u.move != "" and not u._swung and u.move not in ["shoot", "feint", "throw"] and u.swing / u.move_hit > 0.72:
			u._swung = true
			if u.fx:
				u.fx.sound("swing", u.position + Vector3(0, 1.3, 0))
	if u.foes > 0 or u.state == "dead":
		u.stand()           # someone may be aiming at him
	if u.state == "dead":
		_fall(u, delta)
	elif u.flesh:
		if u.move != "" and Unit.MOVES.has(u.move):
			var how: Dictionary = Unit.MOVES[u.move]
			_through(u, "blow." + u.move, how.keys, u.swing / u.move_hit, how.end, "guard")
		elif u._gait > 0.25 and u.state != "down":
			crowd.stride(u, delta)
		elif u.state == "down":
			crowd.turn(u, crowd.page(u, "down"), delta)
		elif u.state in ["cheer", "yield"]:
			crowd.turn(u, crowd.page(u, u.state), delta)
		elif u.state in ["duel", "strike", "laststand", "wait", "waver", "shoot"]:
			crowd.turn(u, crowd.page(u, "guard"), delta)
		else:
			crowd.turn(u, crowd.page(u, "stand"), delta, 3.0)

func _fall(u: Unit, delta: float) -> void:
	if not u.settled:
		u.dead_t += delta
		var how: String = u.death if u.death else "back"
		var keys: Array = Unit.DEATHS[how]
		var last: float = keys[keys.size() - 1][0]
		if u.dead_t < last + 0.1:
			if u.flesh:
				_through(u, "fall.%s.%d" % [how, int(u.side)], keys, u.dead_t, last + 0.2, "")
			return
		_lay(u)
	if u.flesh:
		var own := crowd.own(u)
		crowd.show(u, own, own, 0.0)

# between two key poses of a blow or a fall
func _through(u: Unit, what: String, keys: Array, t: float, end: float, rest: String) -> void:
	var i := 0
	while i < keys.size() and t > keys[i][0]:
		i += 1
	var stance := "guard" if u.state != "march" else "stand"
	var from := crowd.page(u, "%s.%d" % [what, i - 1] if i > 0 else stance)
	var to := crowd.page(u, "%s.%d" % [what, i] if i < keys.size() else (rest if rest else "%s.%d" % [what, i - 1]))
	var t1: float = keys[i - 1][0] if i > 0 else 0.0
	var t2: float = keys[i][0] if i < keys.size() else end
	crowd.show(u, from, to, smoothstep(0.0, 1.0, clampf((t - t1) / maxf(t2 - t1, 0.001), 0.0, 1.0)))

# a man who died far off: put his joints as they would have ended up, so he is
# right if the camera comes to him
func _lay(u: Unit) -> void:
	u.stumble = 0.0
	u.crawl = 0.0
	u.knock = Vector3.ZERO
	_still(u)
	u._landed = true
	u.dead_t = 8.0
	u._die_on(2.0)
	u.stand()
	u._splash()        # the stain, and his place on the heap
	_still(u)
	u._lift = u._lift_to
	u._tilt = u._tilt_to
	u._die_on(2.0)
	if u.flesh:
		u.flesh.follow(u)      # or the book saves him as he last stood
	u.settled = true

# nothing left shaking, flying or reaching
static func _still(u: Unit) -> void:
	for what in ["_aim_w", "_shove", "_air", "_air_v"]:
		u.set(what, 0.0)
	for what in ["_jar", "_jarv", "_give", "_givev"]:
		u.set(what, Vector3.ZERO)
	u._sag = Vector2.ZERO

# ---------------------------------------------------------------- posing for the book
## put this man into a pose, copy his joints, and put him back as he was
static func pose_as(u: Unit, what: String, copy: Callable) -> void:
	var state := u.state
	var move := u.move
	var now := u._now.duplicate()
	var speed := u._speed.duplicate()
	var gait := u._gait
	var walk := u.walk
	var settled := u.settled
	var near_was := u._near
	var dropped := u._dropped
	var motion := MOTION.map(func(n: String) -> Variant: return u.get(n))
	var at := u.body.position
	var strides := u._strides
	var yawing := u._yawing
	u._no_stride()
	u._yawing = 0.0
	u._strides = 1.0 if what.begins_with("pace") else 0.0
	_still(u)
	u._lift = 0.0
	u._lift_to = 0.0
	u._tilt = 0.0
	u._tilt_to = 0.0
	u._accel = 0.0
	u._ahead = 0.0
	u._aside = 0.0
	u.hp = u.k.hp
	u.stamina = 1.0
	u._near = false
	u.move = ""
	u._gait = 0.0
	var how := what.split(".")
	u.state = "march"
	if how[0] in ["guard", "blow"]:
		u.state = "duel"
	elif how[0] in ["cheer", "yield"]:
		u.state = how[0]
	var grip := not (how[0] in ["cheer", "yield", "fall", "down"])
	u._grip = 1.0 if grip and u._grip > 0.0 else 0.0
	if how[0].begins_with("pace"):
		u._gait = 1.0 if how[0] == "pace1" else 1.9
		u._ahead = u._gait * 1.5
		u.walk = float(how[1]) / Crowd.STEPS * TAU
	var p := u._stance()
	match how[0]:
		"pace1", "pace2":
			u._walking(p)
		"blow":
			u.move = how[1]
			var keys: Array = Unit.MOVES[how[1]].keys
			u._keyed(p, keys, keys[int(how[2])][0], Unit.MOVES[how[1]].end)
		"fall":
			u.state = "dead"
			var keys: Array = Unit.DEATHS[how[1]]
			var t: float = keys[int(how[3])][0]
			u._keyed(p, keys, t, maxf(t, keys[keys.size() - 1][0]))
			p[Unit.BROLL] *= float(how[2])
		"down":
			p[Unit.DROP] = -0.45
			p[Unit.KNEE0] = 1.55
			p[Unit.HIP1] = -1.2
			p[Unit.KNEE1] = 1.4
			p[Unit.LEAN] = 0.5
			p[Unit.HEADX] = 0.4
		"cheer":
			p[Unit.RX] = -2.75
			p[Unit.RZ] = -0.25
			p[Unit.WP] = -1.5
		"yield":
			p[Unit.DROP] = -0.45
			p[Unit.HIP0] = 0.0
			p[Unit.HIP1] = 0.0
			p[Unit.KNEE0] = 1.55
			p[Unit.KNEE1] = 1.55
			p[Unit.LEAN] = 0.12
			p[Unit.HEADX] = 0.45
			p[Unit.RX] = -2.5
			p[Unit.LX] = -2.5
			p[Unit.RB] = 1.3
			p[Unit.LB] = 1.3
	u._apply(p, 10.0, 16.0)
	u.flesh.follow(u)
	copy.call()
	u.state = state
	u.move = move
	u._gait = gait
	u.walk = walk
	u.settled = settled
	u._dropped = dropped
	u._apply(now, 10.0, 16.0)
	for i in MOTION.size():
		u.set(MOTION[i], motion[i])
	u._near = near_was
	u._strides = strides
	u._yawing = yawing
	u._no_stride()
	u._now = now
	u._speed = speed
	u.body.position = at
