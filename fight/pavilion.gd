class_name Pavilion
extends Crafts
# Where the medics work: a canvas roof on poles, open all round so that a man can be carried in from any side, straw to lie on,
# and a ring of little flags as far as its peace reaches. Where it stands and what it protects is told by Accord.

const CANVAS := Color(0.98, 0.94, 0.85)
const RIDGE := 1.35            # half the ridge
const OUT := 2.45              # from the ridge to the eaves
const HIGH := 3.35
const EAVES := 2.12
const ROPES := 12

var m: Mason

static func pitch(team: int, at: Vector3, reach: float) -> Node3D:
	var b := Pavilion.new()
	b.r.seed = 41 + team
	b.under = Node3D.new()
	b.under.position = at
	if not Men.on:
		return b.under
	b.m = b._mason()
	b.m.base = Transform3D(Basis(Vector3.UP, 0.12 if team == 0 else PI - 0.10), at)
	b.m.settle = true
	b._roof(SIDE[team])
	b._inside()
	b._place_at(b.m, at).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	# the pennons and the flag, each in its own wind
	var many := 14
	for i in many:
		var a := TAU * i / many + 0.1
		var foot := Vector3(sin(a), 0, cos(a)) * reach
		b._wand(at + foot, SIDE[team] if i % 2 == 0 else CANVAS)
	var c := b._mason()
	c.base = Transform3D(Basis.IDENTITY, b._on_grass(at + b.m.base.basis * Vector3(-RIDGE - 1.75, 0, 1.75)))
	b._flag(c, Vector3.ZERO, 5.0, 1.55, 0.98, CANVAS, "cross", SIDE[team])
	b._place_at(c, at)
	World.trample(b.under, OUT + 1.0, 0.5)
	return b.under

func _on_grass(w: Vector3) -> Vector3:
	return Vector3(w.x, World.ground(w.x, w.z), w.z)

# Mason thinks in the field's own metres, the tent's node in metres from where it stands
func _place_at(c: Mason, at: Vector3) -> MeshInstance3D:
	var node := c.done(under, 0.0)
	node.position -= at
	return node

# a point of the roof: which way from the ridge, and how far out from it toward the eaves
func _over(a: float, out: float) -> Vector3:
	var way := Vector3(sin(a), 0, cos(a))
	var from := Vector3(clampf(way.x * 9.0, -1.0, 1.0) * RIDGE, 0, 0)
	# the canvas hangs in between its ropes, and drops steeply from the ridge before it spreads
	var taut := absf(cos(a * ROPES * 0.5))
	var p := from + way * out * OUT * (1.0 - 0.055 * (1.0 - taut) * out)
	p.y = EAVES + (HIGH - EAVES) * pow(1.0 - out, 1.28) - 0.07 * (1.0 - taut) * out + 0.012 * sin(a * 31.0) * out
	return p

# so many turns that the steps between them along the eaves are equal
func _paced(many: int) -> PackedFloat32Array:
	const FINE := 720
	var gone := [0.0]
	for i in FINE:
		gone.append(gone[-1] + _over(TAU * i / FINE, 1.0).distance_to(_over(TAU * (i + 1) / FINE, 1.0)))
	var turns := PackedFloat32Array()
	var k := 0
	for i in many + 1:
		var want: float = gone[-1] * i / many
		while k < FINE - 1 and gone[k + 1] < want:
			k += 1
		turns.append(TAU * (k + (want - gone[k]) / (gone[k + 1] - gone[k])) / FINE)
	return turns

func _roof(color: Color) -> void:
	var around := ROPES * 6
	var rows := []
	var places := []
	const DOWN := 7
	for j in DOWN + 1:
		var row := []
		var place := []
		for i in around + 1:
			var a := TAU * i / around
			row.append(_over(a, 1.0 - float(j) / DOWN))
			place.append(Vector2(float(i) / around * 20.0, float(j) / DOWN * 2.8))
		rows.append(row)
		places.append(place)
	m.of(Mason.CLOTH, CANVAS)
	m.cloth(rows, places)
	# a dagged edge in the side's colour, and a band of it along the ridge
	var top := []
	var foot := []
	var tp := []
	var fp := []
	var dags := ROPES * 14
	var turns := _paced(dags)
	for i in dags + 1:
		var a: float = turns[i]
		var p := _over(a, 1.0) * Vector3(1.004, 1.0, 1.004)
		top.append(p + Vector3(0, 0.015, 0))
		foot.append(p + Vector3(0, -0.30 if i % 2 else -0.15, 0) + Vector3(sin(a), 0, cos(a)) * 0.02)
		tp.append(Vector2(i * 0.12, 0.0))
		fp.append(Vector2(i * 0.12, 0.3))
	m.of(Mason.CLOTH, color)
	m.cloth([foot, top], [fp, tp])
	var bands := []
	var bp := []
	for j in 3:
		var row := []
		var place := []
		for i in around + 1:
			var p := _over(TAU * i / around, 0.075 * (2 - j) / 2.0)
			row.append(p + Vector3(0, 0.012, 0))
			place.append(Vector2(i * 0.05, j * 0.1))
		bands.append(row)
		bp.append(place)
	m.sheet(bands, bp)
	# seams: ropes sewn into the cloth from the ridge to every pole
	for i in ROPES:
		var a := TAU * i / ROPES
		var line := []
		for j in 6:
			line.append(_over(a, j / 5.0) + Vector3(0, 0.008, 0))
		m.of(Mason.HAY, Fieldworks.STRAW, 0.05)
		m.pole(line, [0.012, 0.012, 0.012, 0.012, 0.012, 0.012], 5, false)
		var edge := _over(a, 1.0)
		var way := Vector3(sin(a), 0, cos(a))
		# the pole under it, the rope beyond it, and the peg that holds the rope
		m.of(Mason.OAK, OAK_OLD, 0.12)
		m.pole([Vector3(edge.x, -0.2, edge.z) + way * 0.03, edge * Vector3(1, 0.5, 1) + way * 0.02, edge + Vector3(0, 0.05, 0)], [0.030, 0.028, 0.024], 7)
		var peg := Vector3(edge.x, 0.10, edge.z) + way * r.randf_range(1.25, 1.5)
		m.of(Mason.HAY, Fieldworks.STRAW, 0.05)
		m.pole([edge + Vector3(0, 0.02, 0), edge.lerp(peg, 0.5) + Vector3(0, -0.05, 0), peg], [0.009, 0.009, 0.009], 4, false)
		m.of(Mason.OAK, OAK_DARK * 1.4, 0.15)
		m.beam(peg + way * -0.10 + Vector3(0, -0.25, 0), peg + way * 0.05 + Vector3(0, 0.08, 0), 0.045, 0.035)
	# the two poles that carry it, and the ridge between them
	m.of(Mason.OAK, OAK_OLD)
	for x: float in [-RIDGE, RIDGE]:
		m.pole([Vector3(x, -0.2, 0), Vector3(x, HIGH * 0.5, 0), Vector3(x, HIGH + 0.18, 0)], [0.062, 0.058, 0.045], 9)
	m.beam(Vector3(-RIDGE - 0.12, HIGH - 0.06, 0), Vector3(RIDGE + 0.12, HIGH - 0.06, 0), 0.075, 0.09)

func _inside() -> void:
	m.shade = 0.8
	# straw strewn deep enough to lie on
	m.stands = false
	for i in 8:
		var a := i * 2.4 + 0.5
		var at := Vector3(sin(a) * 1.7, 0, cos(a) * 1.25) * minf(i, 1.0)
		m.of(Mason.HAY, Color(0.92, 0.84, 0.66), 0.12)
		m.turned(at + Vector3(0, -0.02, 0), [Vector2(1.05, 0.0), Vector2(0.92, 0.055), Vector2(0.55, 0.085), Vector2(0.02, 0.09)], 13, false, 0.22, 2, 0.05)
	m.stands = true
	# a trestle table with what they need by one end, a tub and a barrel
	var t := Vector3(RIDGE + 0.55, 0, -0.95)
	m.of(Mason.PLANKS, OAK_OLD, 0.1)
	m.boarded = true
	m.box(t + Vector3(0, 0.80, 0), Vector3(0.62, 0.045, 1.35))
	m.boarded = false
	m.of(Mason.OAK, OAK_OLD, 0.1)
	for z in [-0.48, 0.48]:
		for x in [-1.0, 1.0]:
			m.beam(t + Vector3(0.27 * x, -0.05, z), t + Vector3(-0.06 * x, 0.79, z), 0.05, 0.05)
	m.of(Mason.CLOTH, Color(1.02, 0.99, 0.93))
	for i in 4:                                     # linen, rolled
		var z := -0.45 + i * 0.13
		m.pole([t + Vector3(-0.16, 0.86, z), t + Vector3(0.02 + 0.03 * i, 0.86, z + 0.01)], [0.042, 0.040], 9)
	m.of(Mason.OAK, OAK_DARK * 1.3)
	m.turned(t + Vector3(0.05, 0.825, 0.36), [Vector2(0.08, 0.0), Vector2(0.15, 0.05), Vector2(0.165, 0.10), Vector2(0.14, 0.095), Vector2(0.02, 0.05)], 14)
	_barrel(m, Vector3(-RIDGE - 0.75, 0, -1.05), 0.25, 0.72)
	_barrel(m, Vector3(-RIDGE - 0.20, 0, -1.55), 0.20, 0.34)
	# a litter leaning on the ridge pole's foot, blankets of the baggage wool on it
	var a := Vector3(-0.55, 0.10, -1.95)
	m.of(Mason.OAK, OAK_OLD, 0.1)
	for z in [0.0, 0.52]:
		m.pole([a + Vector3(-1.1, 0.02, -z), a + Vector3(1.1, 0.0, -z)], [0.024, 0.022], 6)
	m.of(Mason.CLOTH, Color(0.80, 0.74, 0.62))
	var rows := []
	var places := []
	for j in 4:
		var row := []
		var place := []
		for i in 6:
			row.append(a + Vector3(-0.85 + i * 0.34, 0.03 - 0.05 * sin(PI * j / 3.0), -0.52 * j / 3.0))
			place.append(Vector2(i * 0.34, j * 0.17))
		rows.append(row)
		places.append(place)
	m.cloth(rows, places)
	m.shade = 1.0

# a hazel wand with a pennon on it
func _wand(at: Vector3, color: Color) -> void:
	var c := _mason()
	c.base = Transform3D(Basis.IDENTITY, _on_grass(at))
	c.of(Mason.OAK, OAK_NEW * 0.7, 0.15)
	var tall := r.randf_range(1.18, 1.30)
	var tip := Vector3(r.randf_range(-0.06, 0.06), tall, r.randf_range(-0.06, 0.06))
	c.pole([Vector3(0, -0.2, 0), tip * 0.55, tip], [0.016, 0.014, 0.010], 6)
	c.of(Mason.CLOTH, color)
	const LONG := 0.52
	c.loose_at = func(p: Vector3) -> float: return clampf((p - tip).dot(WIND) / LONG, 0.0, 1.0) * 0.55
	var rows := []
	var places := []
	for v in 3:
		var row := []
		var place := []
		for u in 6:
			var x := u / 5.0
			row.append(tip + Vector3(0, -0.02 - 0.14 - (0.14 - 0.14 * v) * (1.0 - x * 0.94) - 0.10 * x * x, 0) + WIND * (0.01 + x * LONG))
			place.append(Vector2(x * LONG, v * 0.14))
		rows.append(row)
		places.append(place)
	c.cloth(rows, places)
	_place_at(c, under.position)
