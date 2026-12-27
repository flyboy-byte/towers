class_name Missiles
extends RefCounted
# What flies: arrows, quarrels, the engine's bolts, javelins, pots of fire and nets. Nose along -z, the way a node looks.
# Looks only: no dice, and no rule asks where any of it is.

const NOSE := 0.24                   # from the node to an arrow's point: so far it goes into whatever stops it
const GOOSE := [Color(1.02, 0.98, 0.90), Color(0.62, 0.58, 0.52)]
const ROPE := Color(0.60, 0.49, 0.34)
const LEAD := Color(0.42, 0.44, 0.47)

static var _nets := {}

# ---------------------------------------------------------------- as it leaves the hand
static func of(u: Unit) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if not Men.on:
		return node
	match u.kind:
		"firepot":
			_child(node, Men.loose("w_firepot"))
			var flame := Air.brand(0.46, 0.24, u.number)
			flame.position = Vector3(0, 0.15, 0)
			node.add_child(flame)
		"netman":
			Mason.set_down(net("flying"), node)
		"ballista":
			Mason.set_down(Mason.made("engine bolt", _bolt), node)
		"crossbow":
			Mason.set_down(Mason.made("quarrel", _quarrel), node)
		"archer":
			Mason.set_down(Mason.made("arrow%d" % (u.number % 2), _arrow.bind(u.number % 2)), node)
		_:
			_child(node, Men.loose("w_javelin"), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, Men.reach("w_javelin") - 0.34)))
	return node

static func _child(under: Node3D, mesh: Mesh, at := Transform3D.IDENTITY) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.transform = at
	under.add_child(m)

## caught on a shield: only its head has gone through
static func lodge(node: Node3D, shield: Node3D) -> void:
	node.reparent(shield)
	if not Men.on:
		return
	var way := -node.basis.z.normalized()
	if way.z < -0.15:                # it came at the face of it
		var at := node.position + way * ((0.01 - node.position.z) / way.z)
		at = Vector3(clampf(at.x, -0.19, 0.19), clampf(at.y, -0.24, 0.24), 0.01)
		node.position = at - way * (NOSE - 0.07)

# ---------------------------------------------------------------- shafts
# three feathers glued and bound behind the nock, the edge of each cut low in front
static func _feathers(m: Mason, tail: float, long: float, high: float, color: Color, many := 3) -> void:
	for i in many:
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * i / many + 0.5)
		m.of(Mason.CLOTH, color if i else color * 0.62, 0.1)
		var rows := []
		var places := []
		for v in 2:
			var row := []
			var place := []
			for u in 5:
				var x := u / 4.0
				var far := lerpf(0.004, high * sin(minf(x * 1.25, 1.0) * PI * 0.5) * (1.0 - 0.35 * smoothstep(0.85, 1.0, x)), v)
				row.append(out * far + out.cross(Vector3.BACK) * far * 0.12 + Vector3(0, 0, tail - long * (1.0 - x) - 0.03))
				place.append(Vector2(x * long, v * high))
			rows.append(row)
			places.append(place)
		m.cloth(rows, places)

static func _arrow(m: Mason, lot: int) -> void:
	const TAIL := 0.52
	m.of(Mason.OAK, LooksEngine.ASH, 0.08)
	m.pole([Vector3(0, 0, TAIL), Vector3(0, 0, 0.2), Vector3(0, 0, -NOSE + 0.07)], [0.0058, 0.0068, 0.0062], 6)
	m.of(Mason.IRON, Color(0.80, 0.79, 0.78))
	m.pole([Vector3(0, 0, -NOSE + 0.10), Vector3(0, 0, -NOSE + 0.06), Vector3(0, 0, -NOSE + 0.045), Vector3(0, 0, -NOSE)], [0.0078, 0.0078, 0.0098, 0.0006], 4, false)
	m.of(Mason.HAY, Color(0.75, 0.32, 0.22))
	for z: float in [TAIL - 0.03, TAIL - 0.205]:
		m.pole([Vector3(0, 0, z), Vector3(0, 0, z - 0.012)], [0.0074, 0.0074], 6, false)
	_feathers(m, TAIL, 0.17, 0.021, GOOSE[lot])

static func _quarrel(m: Mason) -> void:
	const TAIL := 0.16
	m.of(Mason.OAK, LooksEngine.ASH * 0.8, 0.08)
	m.pole([Vector3(0, 0, TAIL), Vector3(0, 0, 0.0), Vector3(0, 0, -NOSE + 0.06)], [0.0072, 0.0086, 0.0066], 6)
	m.of(Mason.IRON, Color(0.80, 0.79, 0.78))
	m.pole([Vector3(0, 0, -NOSE + 0.10), Vector3(0, 0, -NOSE + 0.055), Vector3(0, 0, -NOSE + 0.045), Vector3(0, 0, -NOSE)], [0.0090, 0.0090, 0.0125, 0.0008], 4, false)
	_feathers(m, TAIL + 0.02, 0.10, 0.017, Color(0.55, 0.42, 0.27), 2)

static func _bolt(m: Mason) -> void:
	m.frame = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.92))
	LooksEngine._shaft(m, 1.08)

# ---------------------------------------------------------------- nets
## how: man, rider, flying or held. art/make/nets.py let one fall over each and kept where the knots came to lie
static func net(how: String) -> ArrayMesh:
	if _nets.is_empty():
		_nets = Men.read(Air.ART + "nets.bin")
	return Mason.made("net " + how, _tie.bind(how))

static func _tie(m: Mason, how: String) -> void:
	var at: PackedVector3Array = _nets[how]
	var cords: PackedInt32Array = _nets.cords
	var rim: PackedInt32Array = _nets.rim
	for c in range(0, cords.size(), 2):
		m.of(Mason.HAY, ROPE, 0.16)
		m.pole([at[cords[c]], at[cords[c + 1]]], [0.0042, 0.0042], 3, false)
	for i in rim.size():
		var a := at[rim[i]]
		var b := at[rim[(i + 1) % rim.size()]]
		m.of(Mason.HAY, ROPE * 0.8, 0.1)
		m.pole([a, b], [0.0075, 0.0075], 4, false)
		if i % 2 == 0:
			m.of(Mason.IRON, LEAD)
			var hang := Vector3(0, -0.018, 0) if a.y > 0.05 else Vector3(0.015, 0, 0)
			m.pole([a - hang, a, a + hang * 1.6], [0.007, 0.0145, 0.010], 6)

## what lies over a man caught in it, or over his horse and him
static func over(v: Unit) -> Node3D:
	var node := Node3D.new()
	if Men.on:
		Mason.set_down(net("rider" if v.mounted else "man"), node)
	return node

## linen rolled up, the end hanging
static func _roll(m: Mason) -> void:
	m.of(Mason.CLOTH, Color(1.35, 1.28, 1.12))
	m.pole([Vector3(-0.052, 0, 0), Vector3(0.052, 0, 0)], [0.036, 0.036], 14)
	m.pole([Vector3(-0.054, 0, 0), Vector3(0.054, 0, 0)], [0.012, 0.012], 8)
	var rows := []
	var places := []
	for j in 7:
		var u := j / 6.0
		var p := Vector3(0, -0.24 * (1.0 - u), 0.036 + 0.014 * sin((1.0 - u) * 5.0))
		rows.append([p + Vector3(-0.048, 0, 0), p + Vector3(0.048, 0.004, 0)])
		places.append([Vector2(0, u * 0.24), Vector2(0.1, u * 0.24)])
	m.cloth(rows, places)

static func roll(under: Node3D, at: Vector3) -> void:
	if Men.on:
		Mason.set_down(Mason.made("bandage", _roll), under, Transform3D(Basis.IDENTITY, at))
