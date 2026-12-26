class_name Figure
extends Node3D
# How a man (and his horse) looks: meshes and joints. No behaviour here.

const TEAM := [Color(0.66, 0.13, 0.17), Color(0.13, 0.27, 0.66)]
static var cache := {}

var body: Node3D
var torso: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arm_r: Node3D
var arm_l: Node3D
var weapon: Node3D
var shield_node: Node3D
var mounted := false
var hooves: Array[Node3D] = []
var seat := 0.94

static func mat(color: Color, metal := 0.0) -> StandardMaterial3D:
	var key := "%s:%f" % [color.to_html(), metal]
	if not cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metal
		m.roughness = 0.45 if metal > 0 else 0.9
		cache[key] = m
	return cache[key]

static func part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color, metal := 0.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.material_override = mat(color, metal)
	parent.add_child(n)
	return n

static func box(x: float, y: float, z: float) -> BoxMesh:
	var key := "b%.3f,%.3f,%.3f" % [x, y, z]
	if not cache.has(key):
		var m := BoxMesh.new()
		m.size = Vector3(x, y, z)
		cache[key] = m
	return cache[key]

static func cyl(top: float, bottom: float, height: float, sides := 7) -> CylinderMesh:
	var key := "c%.3f,%.3f,%.3f,%d" % [top, bottom, height, sides]
	if not cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = sides
		m.rings = 1
		cache[key] = m
	return cache[key]

static func joint(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n

func dress(team_id: int, what: String) -> void:
	var cloth: Color = TEAM[team_id].lightened(randf_range(-0.0, 0.08))
	var dark: Color = cloth.darkened(0.45)
	var skin := Color(0.80, 0.60, 0.45).darkened(randf_range(0.0, 0.35))
	var steel := Color(0.55, 0.57, 0.60)
	var leather := Color(0.24, 0.15, 0.09)
	var wood := Color(0.42, 0.28, 0.14)
	body = joint(self, Vector3.ZERO)
	for side in [-1.0, 1.0]:
		var hip := joint(body, Vector3(0.11 * side, 0.94, 0))
		part(hip, cyl(0.085, 0.065, 0.48), Vector3(0, -0.23, 0), dark)
		var knee := joint(hip, Vector3(0, -0.47, 0))
		part(knee, cyl(0.064, 0.05, 0.46), Vector3(0, -0.22, 0), leather)
		part(knee, box(0.11, 0.07, 0.23), Vector3(0, -0.45, 0.05), leather)
		legs.append(hip)
		knees.append(knee)
	mounted = what == "horse"
	if mounted:
		seat = 1.62
		for i in 2:
			legs[i].position = Vector3(0.27 * (i * 2 - 1), seat, -0.05)
		_horse(cloth)
	torso = joint(body, Vector3(0, seat, 0))
	var heavy := what == "knight" or what == "halberd"
	part(torso, cyl(0.2, 0.14, 0.52), Vector3(0, 0.3, 0), steel if what == "knight" else cloth, 0.6 if what == "knight" else 0.0).scale = Vector3(1.0, 1.0, 0.68)
	part(torso, cyl(0.15, 0.19, 0.2), Vector3(0, -0.01, 0), cloth).scale = Vector3(1.0, 1.0, 0.75)
	part(torso, box(0.3, 0.06, 0.21), Vector3(0, 0.07, 0), leather)
	head = joint(torso, Vector3(0, 0.64, 0))
	part(head, cyl(0.05, 0.055, 0.1), Vector3(0, -0.02, 0), skin)
	part(head, cyl(0.095, 0.075, 0.2, 8), Vector3(0, 0.1, 0), skin)
	match what:
		"knight":
			part(head, cyl(0.11, 0.115, 0.24, 8), Vector3(0, 0.12, 0), steel, 0.7)
			part(head, box(0.15, 0.025, 0.02), Vector3(0, 0.14, 0.112), Color.BLACK)
			part(head, box(0.04, 0.14, 0.2), Vector3(0, 0.3, -0.02), cloth)
		"archer":
			part(head, cyl(0.02, 0.13, 0.2), Vector3(0, 0.18, -0.02), dark)
		"pike", "shield":
			part(head, cyl(0.02, 0.115, 0.13), Vector3(0, 0.23, 0), steel, 0.6)
			part(head, cyl(0.15, 0.15, 0.025, 10), Vector3(0, 0.17, 0), steel, 0.6)
		_:
			part(head, cyl(0.07, 0.112, 0.11), Vector3(0, 0.21, 0), steel, 0.6)
			part(head, box(0.025, 0.11, 0.02), Vector3(0, 0.12, 0.095), steel, 0.6)
	if heavy:
		for side in [-1.0, 1.0]:
			part(torso, cyl(0.05, 0.11, 0.11), Vector3(0.22 * side, 0.52, 0), steel, 0.7)
	if what == "knight" or (what == "sword" and randf() < 0.4):
		part(torso, box(0.34, 0.85, 0.03), Vector3(0, 0.06, -0.16), cloth.darkened(0.15)).rotation.x = 0.1
	arm_r = joint(torso, Vector3(-0.23, 0.5, 0))
	arm_l = joint(torso, Vector3(0.23, 0.5, 0))
	for arm: Node3D in [arm_r, arm_l]:
		part(arm, cyl(0.062, 0.048, 0.32), Vector3(0, -0.15, 0), cloth)
		part(arm, cyl(0.046, 0.036, 0.3), Vector3(0, -0.44, 0), steel if heavy else skin, 0.6 if heavy else 0.0)
	weapon = joint(arm_r, Vector3(0, -0.6, 0))
	match what:
		"sword", "shield", "knight", "horse":
			var length := 0.95 if what in ["knight", "horse"] else 0.7
			part(weapon, box(0.05, 0.016, length), Vector3(0, 0, length * 0.5 + 0.08), steel, 0.8)
			part(weapon, box(0.2, 0.035, 0.035), Vector3(0, 0, 0.09), leather)
		"pike":
			part(weapon, cyl(0.018, 0.018, 3.4, 5), Vector3(0, 0, 0.9), wood).rotation.x = PI / 2
			part(weapon, cyl(0.0, 0.045, 0.22, 4), Vector3(0, 0, 2.7), steel, 0.8).rotation.x = PI / 2
		"halberd":
			part(weapon, cyl(0.022, 0.022, 2.4, 5), Vector3(0, 0, 0.5), wood).rotation.x = PI / 2
			part(weapon, box(0.02, 0.3, 0.24), Vector3(0, 0.1, 1.55), steel, 0.8)
			part(weapon, cyl(0.0, 0.035, 0.26, 4), Vector3(0, 0, 1.83), steel, 0.8).rotation.x = PI / 2
		"archer":
			var bow := joint(arm_l, Vector3(0, -0.6, 0.02))
			for side in [-1.0, 1.0]:
				part(bow, box(0.025, 0.025, 0.62), Vector3(0, side * 0.04, side * 0.28), wood).rotation.x = side * 0.22
			part(torso, cyl(0.07, 0.055, 0.45), Vector3(0.1, 0.3, -0.19), leather).rotation.z = 0.4
	if what == "shield":
		shield_node = joint(arm_l, Vector3(0.02, -0.42, 0.16))
		part(shield_node, box(0.62, 1.05, 0.06), Vector3.ZERO, cloth)
		part(shield_node, box(0.64, 0.05, 0.07), Vector3(0, 0.5, 0), steel, 0.6)
		part(shield_node, cyl(0.09, 0.11, 0.08), Vector3(0, 0, 0.05), steel, 0.7).rotation.x = PI / 2
	elif what in ["knight", "horse"] or (what == "sword" and randf() < 0.6):
		shield_node = joint(arm_l, Vector3(0.1, -0.45, 0.08))
		part(shield_node, cyl(0.3, 0.3, 0.05, 9), Vector3.ZERO, cloth).rotation.x = PI / 2
		part(shield_node, cyl(0.07, 0.09, 0.07), Vector3(0, 0, 0.04), steel, 0.7).rotation.x = PI / 2
	var tall := randf_range(0.97, 1.05) * (1.12 if what == "knight" else 1.0)
	scale = Vector3(tall * 1.3, tall, tall * 1.25)
	if mounted:
		scale = Vector3.ONE * tall * 1.12

func _horse(cloth: Color) -> void:
	var coat: Color = [Color(0.30, 0.17, 0.09), Color(0.13, 0.09, 0.07), Color(0.48, 0.32, 0.16), Color(0.62, 0.60, 0.56), Color(0.22, 0.12, 0.08)].pick_random()
	var mane := coat.darkened(0.55)
	part(body, cyl(0.3, 0.34, 1.35, 9), Vector3(0, 1.22, 0), coat).rotation.x = PI / 2
	var neck := joint(body, Vector3(0, 1.36, 0.62))
	neck.rotation.x = 0.72
	part(neck, cyl(0.12, 0.2, 0.72), Vector3(0, 0.3, 0), coat)
	part(neck, box(0.06, 0.66, 0.09), Vector3(0, 0.32, -0.16), mane)
	var muzzle := joint(neck, Vector3(0, 0.66, 0.02))
	muzzle.rotation.x = 0.9
	part(muzzle, cyl(0.07, 0.13, 0.46), Vector3(0, 0.16, 0), coat)
	for side in [-1.0, 1.0]:
		part(muzzle, cyl(0.0, 0.04, 0.13, 4), Vector3(0.07 * side, -0.04, -0.12), mane)
		for end in [-1.0, 1.0]:
			var hip := joint(body, Vector3(0.21 * side, 1.08, 0.5 * end))
			part(hip, cyl(0.11, 0.07, 0.55), Vector3(0, -0.25, 0), coat)
			part(hip, cyl(0.065, 0.045, 0.55), Vector3(0, -0.75, 0), coat)
			part(hip, cyl(0.07, 0.08, 0.1), Vector3(0, -1.03, 0), mane)
			hooves.append(hip)
	part(body, cyl(0.02, 0.13, 0.75), Vector3(0, 1.1, -0.84), mane).rotation.x = -0.4
	part(body, box(0.68, 0.34, 0.6), Vector3(0, 1.32, -0.02), cloth)
