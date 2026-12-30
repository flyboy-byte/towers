class_name Sinew
extends RefCounted
# Bends a man's one mesh with the few stiff joints unit.gd moves, and fills in what lies between them: a back that
# curves, shoulders that lift, wrists that turn to the weapon and feet that stay flat. Looks only.

# his bones, in the order art/make wrote them
enum { PELVIS, SPINE, CHEST, NECK, HEAD, SHOULDER_R, UPPER_R, FORE_R, HAND_R, SHOULDER_L, UPPER_L, FORE_L, HAND_L,
	THIGH_R, SHIN_R, FOOT_R, THIGH_L, SHIN_L, FOOT_L, WEAPON, SHIELD, HELD, SIZE }

# where his joints are, measured on the body the clothes were cut for
const HIP := Vector3(0.110, 0.0, 0.0)              # from the seat
const KNEE := Vector3(0.0, -0.431, 0.0)
const ANKLE := 0.438                               # below the knee
const SOLE := 0.071                                # below the ankle
const SHOULDER := Vector3(0.187, 0.460, 0.019)     # from the seat
const ELBOW := Vector3(0.0, -0.2536, 0.0)
const WRIST := Vector3(0.0, -0.2536, 0.0)
const SKULL := Vector3(0.0, 0.656, 0.043)          # from the seat
const PALM := Vector3(0.025, -0.089, 0.002)        # from the wrist to the middle of what he holds, right hand
const LINEN := 12                                 # the part of a man's mesh that is his bandage
const GRIP := 0.343                                # from the elbow to the middle of the fist
const UPPER_ARM := 0.254

var node: MeshInstance3D
var state := Vector4.ZERO          # what the shader knows of him: palette row, parts he has lost, blood
var _bones: RID
var _said := Vector4(-1, 0, 0, 0)

func _init(u: Figure, m: ArrayMesh, row: int) -> void:
	node = MeshInstance3D.new()
	node.mesh = m
	state.x = row
	state.y = 1 << LINEN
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

func joint(i: int) -> Transform3D:
	return RenderingServer.skeleton_bone_get_transform(_bones, i)

func lose(part: int) -> void:
	state.y = int(state.y) | (1 << part)

func keep(part: int) -> void:
	state.y = int(state.y) & ~(1 << part)

## the medics' linen is on everybody, unseen until they have wound it
func bind_up() -> void:
	keep(LINEN)

## how a fist sits on a shaft that runs along `along`, seen from the elbow with the arm hanging. The forearm rolls and
## the wrist bends as far as they go; past that the shaft lies slack in the hand.
static func fist(along: Vector3, side: float) -> Basis:
	var flat := Vector2(along.x, along.z)
	var roll := clampf(atan2(flat.x, flat.y), -1.9, 1.9) * smoothstep(0.08, 0.45, flat.length())
	var bend := clampf(asin(clampf(-along.y, -1.0, 1.0)), -0.75, 1.05)
	return Basis(Vector3.UP, roll) * Basis(Vector3.RIGHT, bend - 0.17) * Basis(Vector3.UP, -side * 0.028)

## the middle of that fist, from the elbow
static func grip(turn: Basis, side: float) -> Vector3:
	return WRIST + turn * Vector3(PALM.x * -side, PALM.y, PALM.z)

func follow(u: Unit) -> void:
	var b := _bones
	var un := Men.unbind
	var hold := (u.torso.get_parent() as Node3D).transform
	# ---- legs first: the lower foot decides how high he stands
	var thigh_r := hold * u.legs[0].transform
	var thigh_l := hold * u.legs[1].transform
	var shin_r := thigh_r * u.knees[0].transform
	var shin_l := thigh_l * u.knees[1].transform
	var ankle_r := shin_r.origin - shin_r.basis.y * ANKLE
	var ankle_l := shin_l.origin - shin_l.basis.y * ANKLE
	var ground := u.footing()
	var up := 0.0
	var do_ground := false
	if u.on_his_feet():
		# a raised heel stands on its toes, and a running man leaves the ground
		up = ground - minf(minf(ankle_r.y - u.heel[0], ankle_l.y - u.heel[1]) - SOLE, minf(shin_r.origin.y, shin_l.origin.y) - 0.055) + u.hop
		do_ground = true
	elif not u.mounted and u._air <= 0.0 and u.state in ["down", "dead"]:
		# rest fallen and knocked-down bodies onto the ground instead of hovering on DROP
		var p_chest := hold * u.torso.transform
		var p_skull := p_chest * u.head.transform
		var p_mid := (p_chest * Vector3(0.0, 0.36, 0.0)).y
		var low := minf(minf(ankle_r.y - SOLE, ankle_l.y - SOLE), minf(shin_r.origin.y - 0.055, shin_l.origin.y - 0.055))
		low = minf(low, minf(p_chest.origin.y - 0.09, minf(p_mid - 0.10, p_skull.origin.y - 0.09)))
		up = ground - low
		do_ground = true
	if do_ground:
		u.body.position.y += up
		hold.origin.y += up
		thigh_r.origin.y += up
		thigh_l.origin.y += up
		shin_r.origin.y += up
		shin_l.origin.y += up
		ankle_r.y += up
		ankle_l.y += up
	RenderingServer.skeleton_bone_set_transform(b, THIGH_R, thigh_r * un[THIGH_R])
	RenderingServer.skeleton_bone_set_transform(b, THIGH_L, thigh_l * un[THIGH_L])
	RenderingServer.skeleton_bone_set_transform(b, SHIN_R, shin_r * un[SHIN_R])
	RenderingServer.skeleton_bone_set_transform(b, SHIN_L, shin_l * un[SHIN_L])
	# a foot lies flat while it bears him, and trails the shin once it is off the ground or he is
	var foot_r := shin_r.basis
	var foot_l := shin_l.basis
	var upright := clampf(hold.basis.y.y * 2.0 - 0.6, 0.0, 1.0)
	if upright > 0.0:
		var level := Basis(Vector3.UP, atan2(hold.basis.z.x, hold.basis.z.z))
		if u.mounted:
			ground = INF
		foot_r = foot_r.orthonormalized().slerp(level, upright * clampf(0.94 - (ankle_r.y - SOLE - ground) * 2.6, 0.12, 0.94))
		foot_l = foot_l.orthonormalized().slerp(level, upright * clampf(0.94 - (ankle_l.y - SOLE - ground) * 2.6, 0.12, 0.94))
	foot_r = foot_r * Basis(Vector3.RIGHT, u.toe_down[0])
	foot_l = foot_l * Basis(Vector3.RIGHT, u.toe_down[1])
	RenderingServer.skeleton_bone_set_transform(b, FOOT_R, Transform3D(foot_r, ankle_r) * un[FOOT_R])
	RenderingServer.skeleton_bone_set_transform(b, FOOT_L, Transform3D(foot_l, ankle_l) * un[FOOT_L])
	# ---- the trunk
	var chest := hold * u.torso.transform
	var skull := chest * u.head.transform
	var pelvis := hold.basis * Basis(Vector3.UP, u.hip_twist)
	RenderingServer.skeleton_bone_set_transform(b, PELVIS, Transform3D(pelvis, chest.origin) * un[PELVIS])
	RenderingServer.skeleton_bone_set_transform(b, SPINE, Transform3D(pelvis.orthonormalized().slerp(chest.basis.orthonormalized(), 0.5), chest.origin) * un[SPINE])
	RenderingServer.skeleton_bone_set_transform(b, CHEST, chest * un[CHEST])
	RenderingServer.skeleton_bone_set_transform(b, NECK, Transform3D(chest.basis.orthonormalized().slerp(skull.basis.orthonormalized(), 0.45), skull.origin) * un[NECK])
	RenderingServer.skeleton_bone_set_transform(b, HEAD, skull * un[HEAD])
	# ---- arms, and what they carry
	var upper_r := chest * u.arm_r.transform
	var fore_r := upper_r * u.elbow_r.transform
	var upper_l := chest * u.arm_l.transform
	var fore_l := upper_l * u.elbow_l.transform
	var strapped := u.shield_node != null and u.shield_node.get_parent() == u.elbow_l
	var held := u.weapon.get_parent() == u.elbow_r
	var shaft := u.weapon.basis.z.normalized() if held and u.armed else Vector3.BACK
	_arm(chest, upper_r, fore_r, shaft, -1.0, SHOULDER_R)
	if strapped:
		var board := fore_l * u.shield_node.transform
		_behind(board, chest, upper_l.origin, "s_round" in u.wears or "s_great_round" in u.wears or "s_buckler" in u.wears)
		RenderingServer.skeleton_bone_set_transform(b, SHIELD, board)
	elif u.both_hands() and held:
		shaft = (fore_l.basis.inverse() * (fore_r.basis * shaft)).normalized()
		_arm(chest, upper_l, fore_l, shaft if shaft.z > 0.0 else -shaft, 1.0, SHOULDER_L)
	else:
		_arm(chest, upper_l, fore_l, u.gear.spare[0].basis.z if u.gear and u.gear.kind == "drummer" else Vector3.BACK, 1.0, SHOULDER_L)
	RenderingServer.skeleton_bone_set_transform(b, HELD, fore_l)
	if held:
		RenderingServer.skeleton_bone_set_transform(b, WEAPON, fore_r * u.weapon.transform)
	# what he has bled stays in his clothes, whoever binds him up
	var hurt := roundf((1.0 - u.hp / u.k.hp) * 24.0) / 24.0
	if hurt > state.z:
		state.z = minf(hurt, 1.0)
	if state != _said:
		_said = state
		node.set_instance_shader_parameter("state", state)

# shoulder to fingers. shaft: which way the thing in his hand points, seen from the elbow
func _arm(chest: Transform3D, upper: Transform3D, fore: Transform3D, shaft: Vector3, side: float, first: int) -> void:
	var b := _bones
	var un := Men.unbind
	var rest := chest.basis * Men.bind[first].basis
	RenderingServer.skeleton_bone_set_transform(b, first, Transform3D(rest.orthonormalized().slerp(upper.basis.orthonormalized(), 0.5), upper.origin) * un[first])
	RenderingServer.skeleton_bone_set_transform(b, first + 1, upper * un[first + 1])
	var turn := fist(shaft, side)
	# the forearm takes half the roll of the hand
	RenderingServer.skeleton_bone_set_transform(b, first + 2, Transform3D(fore.basis * Basis(Vector3.UP, atan2(turn.z.x, turn.z.z) * 0.5), fore.origin) * un[first + 2])
	RenderingServer.skeleton_bone_set_transform(b, first + 3, Transform3D(fore.basis * turn, fore * WRIST) * un[first + 3])

# the arm behind a shield: his fist at its grip, his elbow wherever that leaves it
func _behind(board: Transform3D, chest: Transform3D, at: Vector3, by_the_middle: bool) -> void:
	var hand := board * (Vector3(0, 0, -0.045) if by_the_middle else Vector3(-0.085, 0.035, -0.070))
	var pole := chest.basis * Vector3(0.60, -0.76, -0.25)
	var goal := hand
	var upper: Transform3D
	var fore: Transform3D
	var shaft: Vector3
	for i in 2:
		var to := goal - at
		var far := clampf(to.length(), 0.17, UPPER_ARM + GRIP - 0.005)
		var bend := PI - acos(clampf((UPPER_ARM * UPPER_ARM + GRIP * GRIP - far * far) / (2.0 * UPPER_ARM * GRIP), -1.0, 1.0))
		var y := -to.normalized()
		var z := (y * y.dot(pole) - pole).normalized()
		upper = Transform3D(Basis(y.cross(z), y, z) * Basis(Vector3.RIGHT, atan2(GRIP * sin(bend), UPPER_ARM + GRIP * cos(bend))), at)
		fore = upper * Transform3D(Basis(Vector3.RIGHT, -bend), ELBOW)
		# he grips across his forearm, in the plane of the boards
		shaft = (fore.basis.inverse() * board.basis.z.cross(fore.basis.y)).normalized()
		if shaft.z < 0.0:
			shaft = -shaft
		goal += hand - fore * grip(fist(shaft, 1.0), 1.0)
	_arm(chest, upper, fore, shaft, 1.0, SHOULDER_L)
