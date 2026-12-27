class_name Lod
extends RefCounted
# How much of each man is drawn. A few near the camera have all their joints and
# are posed every frame; the rest of a big battle are one mesh each, swapped
# between a handful of stances and shared with everyone who looks alike.
# Looks only: the camera decides it, so nothing here may touch the battle.

const ALL := 120           # this few men on the field are all drawn in full
const NEAR := 70           # otherwise at most about this many
const REACH := 24.0        # and only this close to the camera

const MOTION := ["_aim_w", "_jar", "_jarv", "_give", "_givev", "_sag", "_shove", "_air", "_air_v", "_lift", "_lift_to", "_tilt", "_tilt_to"]

enum { STAND, STEP_A, STEP_B, GUARD, STRIKE, LYING, CHEER }

var near := {}             # man -> true while he is drawn in full
var _far := {}             # man -> the single mesh standing in for him
var _meshes := {}          # "look stance" -> mesh
var _frames := 0
var _shade: MultiMesh      # a soft dark patch under each man who casts no shadow
var _shaded := 0

func forget() -> void:
	for u: Unit in _far:
		if is_instance_valid(u):
			_restore(u)        # whoever stays on the field gets his own parts back
			_far[u].free()
	near.clear()
	_far.clear()
	_meshes.clear()
	_frames = 0
	if _shade:
		_shade.visible_instance_count = 0

func draw(men: Array[Unit], cam: Camera3D, delta: float) -> void:
	if _frames % 8 == 0:
		_choose(men, cam)
	_frames += 1
	if _shade == null:
		_shade = _patches(cam.get_parent())
	if _shade.instance_count < men.size():
		_shade.instance_count = men.size()
	_shaded = 0
	for u in men:
		if near.has(u):
			u.pose(delta)
		else:
			_stand_in(u, delta)
			if u.state != "dead" and u.state != "gone":
				var at := u.position
				var wide := 1.7 if u.mounted else 1.0
				_shade.set_instance_transform(_shaded, Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3(at.x, at.y + 0.04, at.z)))
				_shaded += 1
	_shade.visible_instance_count = _shaded

func _patches(under: Node) -> MultiMesh:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.0)])
	fade.offsets = PackedFloat32Array([0.35, 1.0])
	var round_fade := GradientTexture2D.new()
	round_fade.gradient = fade
	round_fade.fill = GradientTexture2D.FILL_RADIAL
	round_fade.fill_from = Vector2(0.5, 0.5)
	round_fade.fill_to = Vector2(0.5, 0.0)
	var dark := StandardMaterial3D.new()
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_texture = round_fade
	var flat := PlaneMesh.new()
	flat.size = Vector2(1.1, 1.1)
	flat.material = dark
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = flat
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(node)
	return many

# who is close enough to be worth his joints
func _choose(men: Array[Unit], cam: Camera3D) -> void:
	var far := PackedFloat32Array()
	far.resize(men.size())
	var eye := cam.position
	var ahead := -cam.basis.z
	for i in men.size():
		var to := men[i].position - eye
		var d := to.length()
		if d > 4.0 and to.dot(ahead) < d * 0.7:
			d += 1000.0         # out of the picture
		far[i] = d
	var cut := 1e9
	if men.size() > ALL:
		var order := far.duplicate()
		order.sort()
		cut = minf(order[NEAR - 1], REACH)
	for i in men.size():
		var u := men[i]
		# a man with an engine is too odd to stand in for, and there are few
		var full := u.kind == "ballista" or far[i] <= cut * (1.15 if near.has(u) else 1.0)
		if full and not near.has(u):
			near[u] = true
			_restore(u)
		elif not full:
			near.erase(u)

func _restore(u: Unit) -> void:
	var one: MeshInstance3D = _far.get(u)
	if one == null or not one.visible:
		return
	one.visible = false
	for n: Node3D in u.rig.get_children():
		if n != one:
			n.visible = true

# the man as one mesh: keep his clock and footing going, and pick a stance
func _stand_in(u: Unit, delta: float) -> void:
	var one: MeshInstance3D = _far.get(u)
	var fresh := one == null or not one.visible
	if not fresh:
		if u.settled:
			return
		# his stance is looked at every third frame; he still moves every frame
		if (u.number + _frames) % 3 != 0:
			u.rig.transform = u.transform
			return
		delta *= 3.0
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
		if u.mounted and u.alive():
			u._charge_sound()
	var stance := STAND
	if u.state == "dead":
		if not u.settled:
			u.dead_t += delta
		stance = LYING
		# give him a moment on his feet, then down, and he is done
		if u.dead_t < 0.45 and not u.settled:
			stance = GUARD
		elif not u.settled:
			_lay(u)
	elif u.state == "down":
		stance = LYING
	elif u.state == "cheer":
		stance = CHEER
	elif u.move != "" and u.swing > u.move_hit * 0.6 and u.swing < u.move_hit * 1.4:
		stance = STRIKE
	elif u._gait > 0.25:
		stance = STEP_A if sin(u.walk) > 0.0 else STEP_B
	elif u.state in ["duel", "strike", "laststand", "wait", "waver", "shoot"]:
		stance = GUARD
	if one == null:
		one = MeshInstance3D.new()
		one.material_override = Figure.skin_material()
		one.visible = false
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		u.rig.add_child(one)
		_far[u] = one
	var mesh := _mesh(u, stance)
	if one.mesh != mesh:
		one.mesh = mesh
	if fresh:
		for n: Node3D in u.rig.get_children():
			n.visible = n == one
	u.rig.transform = u.transform
	one.position.y = u._lift / u.scale.y       # up on whoever he fell across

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
	u.rig.transform = u.transform
	u._splash()        # the stain, and his place on the heap
	_still(u)
	u._lift = u._lift_to
	u._tilt = u._tilt_to
	u._die_on(2.0)
	u.settled = true

# nothing left shaking, flying or reaching
func _still(u: Unit) -> void:
	for what in MOTION:
		if what not in ["_lift", "_lift_to", "_tilt", "_tilt_to"]:
			u.set(what, Vector2.ZERO if what == "_sag" else (Vector3.ZERO if what in ["_jar", "_jarv", "_give", "_givev"] else 0.0))

# ---------------------------------------------------------------- making the meshes
# one for all who share side, kind and stance (two sorts of each, so ranks are not clones)
func _mesh(u: Unit, stance: int) -> ArrayMesh:
	var key := "%d %s %d %d" % [u.team, u.kind, u.number % 2, stance]
	if stance == LYING:
		key += " %s %d" % [u.death, int(u.side)]
	var mesh: ArrayMesh = _meshes.get(key)
	if mesh == null:
		mesh = _bake(u, stance)
		_meshes[key] = mesh
	return mesh

# put this man into the stance, copy what he looks like, and put him back
func _bake(u: Unit, stance: int) -> ArrayMesh:
	var state := u.state
	var move := u.move
	var now := u._now.duplicate()
	var speed := u._speed.duplicate()
	var gait := u._gait
	var walk := u.walk
	var settled := u.settled
	var dead := state == "dead"
	var near_was := u._near
	var motion := MOTION.map(func(what: String) -> Variant: return u.get(what))
	_still(u)
	u._lift = 0.0
	u._lift_to = 0.0
	u._tilt = 0.0
	u._tilt_to = 0.0
	u._near = false
	var hooves := []
	for h in u.hooves:
		hooves.append(h.rotation)
	u.move = ""
	u.state = "duel" if stance in [GUARD, STRIKE] else "march"
	u._gait = 1.0 if stance in [STEP_A, STEP_B] else 0.0
	u.walk = PI / 4.0 if stance == STEP_A else 5.0 * PI / 4.0
	var p := u._stance()
	match stance:
		STEP_A, STEP_B:
			u._walking(p)
		STRIKE:
			var blow: String = {"pike": "pike", "halberd": "chop", "horse": "mslash", "archer": "shoot", "shield": "thrust"}.get(u.like, "slash_r")
			u.move = blow
			u._keyed(p, Unit.MOVES[blow].keys, 1.0, Unit.MOVES[blow].end)
		LYING:
			var how: String = u.death if u.death else "back"
			var keys: Array = Unit.DEATHS[how]
			u._keyed(p, keys, keys[keys.size() - 1][0], keys[keys.size() - 1][0])
			p[Unit.BROLL] *= u.side
		CHEER:
			p[Unit.RX] = -2.75
			p[Unit.RZ] = -0.25
			p[Unit.WP] = -1.5
	# mounted men who have fallen: tip horse and rider over together
	u._apply(p, 10.0, 16.0)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var tip := Transform3D.IDENTITY
	if u.mounted and stance == LYING:
		tip = Transform3D(Basis(Vector3.BACK, u.side * 1.45), Vector3(0, 0.35, 0))
	var skin := Figure.skin_material()
	var walk_tree: Array = []
	for child: Node3D in u.rig.get_children():
		if child != _far.get(u):
			walk_tree.append([child, tip * child.transform])
	while not walk_tree.is_empty():
		var at: Array = walk_tree.pop_back()
		var node: Node3D = at[0]
		var xf: Transform3D = at[1]
		# the dead have let go of their weapons; arrows and the like are not him
		if dead and node == u.weapon:
			continue
		for child in node.get_children():
			if child is Node3D and (child as Node3D).visible:
				walk_tree.append([child, xf * (child as Node3D).transform])
		var part := node as MeshInstance3D
		if part == null or not part.mesh is ArrayMesh or part.material_override != skin:
			continue
		var a := part.mesh.surface_get_arrays(0)
		var first := v.size()
		v.append_array(xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		var turn := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
		n.append_array(turn * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		c.append_array(a[Mesh.ARRAY_COLOR])
		uv.append_array(a[Mesh.ARRAY_TEX_UV])
		uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var from := idx.size()
		idx.resize(from + ids.size())
		for i in ids.size():
			idx[from + i] = ids[i] + first
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_TEX_UV2] = uv2
	all[Mesh.ARRAY_INDEX] = idx
	# the engine thins the triangles of whoever is far enough off
	var thin := ImporterMesh.new()
	thin.add_surface(Mesh.PRIMITIVE_TRIANGLES, all)
	thin.generate_lods(60.0, 60.0, [])
	var out := thin.get_mesh()
	u.state = state
	u.move = move
	u._gait = gait
	u.walk = walk
	u.settled = settled
	u._apply(now, 10.0, 16.0)
	for i in MOTION.size():
		u.set(MOTION[i], motion[i])
	u._near = near_was
	u._now = now
	u._speed = speed
	for i in hooves.size():
		u.hooves[i].rotation = hooves[i]
	return out
