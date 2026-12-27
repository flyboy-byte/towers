class_name LooksMen
extends RefCounted
# The men who came later, and the odd ones. All of them medieval. Same joints as anyone else
# (see figure.gd), so every pose works on them; only the meshes differ.

const KINDS := ["heavy_spear", "sergeant", "spearman", "netman", "drummer", "berserker", "firepot", "surgeon", "carpenter"]

# a bright team colour, for the things that must be seen across the field
static func banner(team: int, r: RandomNumberGenerator) -> Color:
	return Figure.TEAM[team].darkened(r.randf_range(0.0, 0.12))

static func dress(u: Figure, team: int, kind: String) -> void:
	# thrown for the battle's sake, like the dice in Figure.dress
	for i in 3:
		randi()
	u.mounted = false
	u.seat = 0.94
	u.body = Figure.joint(u.rig, Vector3.ZERO)
	u._joints(Vector3(0, u.seat, 0))
	var tall := randf_range(0.97, 1.04)
	var shape := ""
	match kind:
		"heavy_spear":
			shape = "pavise"
			u.gear = Gear.new(kind)
			# two throwing spears across his back, gone as he throws them
			for i in 2:
				var dart := _hold(u.torso, "w_javelin")
				dart.position = Vector3(-0.09 + i * 0.13, 0.25, -0.215 - i * 0.02)
				dart.basis = Basis.from_euler(Vector3(-0.06, 0, -0.3 - i * 0.14)) * Basis(Vector3.RIGHT, -PI / 2)
				u.gear.spare.append(dart)
		"spearman":
			shape = "great_round"
		"netman":
			u.gear = Gear.new(kind)
			var net := Node3D.new()
			net.position = Vector3(0, -Sinew.GRIP, 0.02)
			u.elbow_l.add_child(net)
			if Men.on:
				Mason.set_down(Missiles.net("held"), net)
			u.gear.spare.append(net)
		"sergeant":
			tall *= 1.08
		"drummer":
			u.gear = Gear.new(kind)
			var stick := _hold(u.elbow_l, "w_drumstick")
			stick.position = Vector3(0, -Sinew.GRIP, 0)
			u.gear.spare.append(stick)
		"berserker":
			tall *= 1.12
		"firepot":
			u.gear = Gear.new(kind)
			var flame := Air.brand(0.30, 0.17, u.get_instance_id() % 97) if Men.on else Node3D.new()
			flame.position = Vector3(0, 0.15, 0)
			u.weapon.add_child(flame)
			u.gear.flame = flame
		"surgeon":
			# rolled white linen bandage in his left hand
			Missiles.roll(u.elbow_l, Vector3(0, -Sinew.GRIP + 0.02, 0.03))
		"carpenter":
			# heavy work build
			tall *= 1.04
	if shape:
		u._carry_shield(shape)
	u.scale = Vector3(tall * 1.14, tall * 1.02, tall * 1.14)
	u._clothe(kind, shape, team)

# a thing he holds that comes and goes: a mesh of its own on a joint of its own
static func _hold(on: Node3D, piece: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if Men.on:
		Men.ready()
		node.mesh = Men.loose(piece)
	on.add_child(node)
	return node
