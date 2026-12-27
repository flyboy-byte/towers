class_name LooksEngine
extends RefCounted
# The bolt thrower and the man behind it. He is posed like any other man; the
# engine hangs beside him and Gear winds it. He keeps every joint a man has.

const PAINT := [Color(0.80, 0.13, 0.085), Color(0.13, 0.25, 0.60)]     # oil paint on boards
const ROPE := Color(0.80, 0.70, 0.52)
const ASH := Color(1.25, 1.10, 0.86)

static func dress(u: Figure, team: int) -> void:
	randi()
	u.mounted = false
	u.seat = 0.94
	u.gear = Gear.new("ballista")
	randi()                                # both thrown for the battle's sake, like the dice in Figure.dress
	u.body = Figure.joint(u.rig, Vector3.ZERO)
	u._joints(Vector3(0, u.seat, -0.95))
	u.armed = false
	u._clothe("crew", "", team)

	var machine := Figure.joint(u.rig, Vector3(0, 0, 0.1))
	u.gear.machine = machine
	_part(machine, Vector3.ZERO, "engine%d" % team, _frame.bind(team))
	for x in [-1.0, 1.0]:
		u.gear.wheels.append(_part(machine, Vector3(0.66 * x, 0.52, 0.42), "engine wheel", _wheel))
		# the two halves of the string run from the arm tips to the slider
		u.gear.strings.append(_part(machine, Vector3(1.12 * x, 1.12, 0.62), "engine string", _string.bind(0.0085)))
	# and a rope from the winch pulls the slider home
	u.gear.strings.append(_part(machine, Vector3(0, 1.075, -0.46), "engine rope", _string.bind(0.0115)))
	u.gear.slider = _part(machine, Vector3(0, 1.12, 0.62), "engine claw", _claw)
	_part(u.gear.slider, Vector3.ZERO, "engine bolt", _bolt)
	u.gear.pennon = _part(machine, Vector3(0.49, 1.44, 1.08), "engine pennon%d" % team, _pennon.bind(team))
	u.scale = Vector3.ONE * 1.12

static func _part(under: Node3D, at: Vector3, key: String, make: Callable) -> Node3D:
	if not Men.on:
		return Figure.joint(under, at)
	return Mason.set_down(Mason.made(key, make), under, Transform3D(Basis.IDENTITY, at))

static func _wheel(m: Mason) -> void:
	Crafts.new()._wheel(m, Vector3.ZERO, Vector3.RIGHT, 0.50)
	# an iron pin through the hub, and nails in the tyre
	m.of(Mason.IRON, Color(0.8, 0.8, 0.8))
	m.pole([Vector3(-0.19, 0, 0), Vector3(0.19, 0, 0)], [0.030, 0.030], 8)

static func _frame(m: Mason, team: int) -> void:
	var old := Crafts.OAK_OLD
	var dark := Crafts.OAK_DARK * 1.25
	m.bevel = 0.008
	m.step = 0.6
	# axle, and the two cheeks that stand on it
	m.of(Mason.OAK, dark, 0.08)
	m.box(Vector3(0, 0.52, 0.42), Vector3(1.12, 0.12, 0.13))
	for x: float in [-1.0, 1.0]:
		m.of(Mason.OAK, old, 0.08)
		m.beam(Vector3(0.105 * x, 0.50, 0.50), Vector3(0.105 * x, 0.99, 0.54), 0.07, 0.20, Vector3.BACK)
		m.of(Mason.OAK, old, 0.10)
		m.beam(Vector3(0.40 * x, 0.56, 0.42), Vector3(0.13 * x, 0.95, 0.50), 0.055, 0.065)
		m.of(Mason.OAK, old, 0.10)
		m.beam(Vector3(0.085 * x, 0.36, -0.10), Vector3(0.085 * x, 0.97, -0.14), 0.045, 0.10, Vector3.BACK)
	# the trail it rests on, shod with iron
	m.of(Mason.OAK, old, 0.06)
	m.beam(Vector3(0, 0.62, 0.62), Vector3(0, 0.07, -0.86), 0.12, 0.15, Vector3.UP, 0.02)
	_iron(m)
	m.beam(Vector3(0, 0.155, -0.63), Vector3(0, 0.045, -0.92), 0.135, 0.165, Vector3.UP, 0.02)
	# the long stock the bolt runs on: a trough between two rails, with a rack of iron down each side
	m.of(Mason.OAK, old, 0.05)
	m.box(Vector3(0, 1.015, 0.29), Vector3(0.17, 0.13, 1.86))
	for x: float in [-1.0, 1.0]:
		m.of(Mason.OAK, ASH * 0.8, 0.05)
		m.box(Vector3(0.056 * x, 1.092, 0.34), Vector3(0.042, 0.036, 1.70))
		_iron(m)
		m.box(Vector3(0.089 * x, 1.05, 0.10), Vector3(0.010, 0.034, 1.12))
		for i in 7:
			m.box(Vector3(0.094 * x, 1.05, -0.42 + i * 0.17), Vector3(0.014, 0.020, 0.020))
		# the winch, its bearings and its bars
		m.of(Mason.OAK, old, 0.08)
		m.box(Vector3(0.125 * x, 1.045, -0.50), Vector3(0.045, 0.25, 0.20))
		m.of(Mason.OAK, dark, 0.05)
		m.pole([Vector3(0.15 * x, 1.06, -0.50), Vector3(0.34 * x, 1.06, -0.50)], [0.050, 0.046], 10)
		_iron(m)
		m.pole([Vector3(0.315 * x, 1.06, -0.50), Vector3(0.350 * x, 1.06, -0.50)], [0.052, 0.052], 10)
		for i in 4:
			var a := i * TAU / 4.0 + 0.4
			m.of(Mason.OAK, ASH * 0.75, 0.10)
			m.pole([Vector3(0.265 * x, 1.06, -0.50), Vector3(0.265 * x, 1.06 + sin(a) * 0.27, -0.50 + cos(a) * 0.27)], [0.015, 0.018], 7)
	m.of(Mason.HAY, ROPE, 0.04)
	m.pole([Vector3(-0.10, 1.06, -0.50), Vector3(0.10, 1.06, -0.50)], [0.054, 0.054], 9)
	m.of(Mason.OAK, dark)
	m.pole([Vector3(-0.16, 1.06, -0.50), Vector3(0.16, 1.06, -0.50)], [0.044, 0.044], 9)
	# the head: a heavy frame, bound with iron, holding two twisted skeins
	for y: float in [0.885, 1.375]:
		m.of(Mason.OAK, old, 0.06)
		m.box(Vector3(0, y, 1.08), Vector3(1.10, 0.105, 0.27))
		_iron(m)
		for x: float in [-0.505, -0.02, 0.505]:
			m.box(Vector3(x, y, 1.08), Vector3(0.046, 0.119, 0.284))
	for x: float in [-1.0, 1.0]:
		for u: float in [0.485, 0.165]:
			m.of(Mason.OAK, old, 0.08)
			m.box(Vector3(u * x, 1.13, 1.08), Vector3(0.085, 0.40, 0.20))
		_skein(m, Vector3(0.325 * x, 1.13, 1.08), x)
		# the arm of ash, swept out and back, bound with cord where it would split
		var arm := [Vector3(0.265 * x, 1.12, 1.125), Vector3(0.46 * x, 1.12, 1.045), Vector3(0.80 * x, 1.12, 0.885), Vector3(1.03 * x, 1.12, 0.715), Vector3(1.145 * x, 1.12, 0.595)]
		m.of(Mason.OAK, ASH, 0.05)
		m.pole(arm, [0.044, 0.047, 0.038, 0.029, 0.021], 9, true, 1.25)
		for e in 3:
			var at: Vector3 = arm[1 + e]
			var to: Vector3 = (arm[2 + e] - at).normalized()
			var k: float = [0.050, 0.041, 0.032][e]
			m.of(Mason.HAY, ROPE, 0.08)
			m.pole([at, at + to * 0.035, at + to * 0.07], [k, k * 1.04, k * 0.97], 9, false, 1.25)
		_iron(m)
		m.pole([arm[3].lerp(arm[4], 0.62), arm[4] + (arm[4] - arm[3]).normalized() * 0.03], [0.026, 0.022], 8, true, 1.2)
		# boards on its brow, painted in the army's colour, with one pale stripe
		m.boarded = true
		m.of(Mason.PLANKS, PAINT[team], 0.05)
		m.box(Vector3(0.325 * x, 1.13, 1.232), Vector3(0.36, 0.56, 0.030))
		m.of(Mason.PLANKS, Color(1.45, 1.36, 1.10), 0.05)
		m.box(Vector3(0.325 * x, 1.13, 1.244), Vector3(0.085, 0.56, 0.012))
		m.boarded = false
		_iron(m)
		for y: float in [0.875, 1.385]:
			m.box(Vector3(0.325 * x, y, 1.250), Vector3(0.38, 0.036, 0.010))
			for i in 3:
				m.box(Vector3(0.325 * x + (i - 1) * 0.15, y, 1.257), Vector3(0.018, 0.018, 0.012))
	# bolts to hand in a box hung on the axle
	m.boarded = true
	m.of(Mason.PLANKS, old, 0.10)
	for e: Array in [[Vector3(0, 0, 0.075), Vector3(0.24, 0.42, 0.018)], [Vector3(0, 0, -0.075), Vector3(0.24, 0.42, 0.018)], [Vector3(0.12, 0, 0), Vector3(0.018, 0.42, 0.15)], [Vector3(-0.12, 0, 0), Vector3(0.018, 0.42, 0.15)], [Vector3(0, -0.2, 0), Vector3(0.24, 0.018, 0.15)]]:
		m.box(Vector3(-0.36, 0.60, 0.24) + e[0], e[1])
	m.boarded = false
	for i in 5:
		var at := Vector3(-0.36 + (i - 2) * 0.04, 0.42, 0.22 + 0.03 * (i % 2))
		var over := Basis.from_euler(Vector3(-PI / 2 + m.r.randf_range(-0.10, 0.04), m.r.randf_range(-0.08, 0.08), m.r.randf_range(-1.0, 1.0)))
		m.frame = Transform3D(over, at + over * Vector3(0, 0, 0.0))
		_shaft(m, 0.86)
	m.frame = Transform3D.IDENTITY

static func _iron(m: Mason) -> void:
	m.of(Mason.IRON, Color(0.92, 0.90, 0.88), 0.06)

# strands wound round each other between two washers
static func _skein(m: Mason, mid: Vector3, side: float) -> void:
	for k in 7:
		var line := []
		for j in 11:
			var y := lerpf(-0.30, 0.30, j / 10.0)
			var a := TAU * k / 7.0 + y * 7.5 * side
			var far := 0.032 + 0.020 * absf(y) / 0.30
			line.append(mid + Vector3(cos(a) * far, y, sin(a) * far))
		m.of(Mason.HAY, ROPE, 0.06)
		m.pole(line, [0.023, 0.023, 0.023, 0.023, 0.023, 0.023, 0.023, 0.023, 0.023, 0.023, 0.023], 6, false)
	for y: float in [-0.318, 0.303]:
		_iron(m)
		m.turned(mid + Vector3(0, y, 0), [Vector2(0.062, 0.0), Vector2(0.092, 0.0), Vector2(0.092, 0.022), Vector2(0.066, 0.034), Vector2(0.056, 0.020)], 14)
		m.box(mid + Vector3(0, y + (0.030 if y > 0.0 else -0.004), 0), Vector3(0.155, 0.018, 0.026))

# one unit of string along +z, stretched and aimed each frame
static func _string(m: Mason, thick: float) -> void:
	m.of(Mason.HAY, Color(1.0, 0.93, 0.76))
	m.pole([Vector3.ZERO, Vector3(0, 0, 1)], [thick, thick], 6, false)

static func _claw(m: Mason) -> void:
	m.bevel = 0.006
	_iron(m)
	m.box(Vector3(0, -0.012, -0.045), Vector3(0.070, 0.050, 0.13))
	for x in [-0.022, 0.022]:
		m.beam(Vector3(x, 0.005, -0.03), Vector3(x, 0.036, 0.014), 0.012, 0.016)

# a shaft with its point toward +z
static func _shaft(m: Mason, long: float, lift := 0.0) -> void:
	var up := Vector3(0, lift, 0)
	m.of(Mason.OAK, ASH, 0.08)
	m.pole([up + Vector3(0, 0, 0.0), up + Vector3(0, 0, long * 0.5), up + Vector3(0, 0, long)], [0.017, 0.0195, 0.016], 8)
	_iron(m)
	m.pole([up + Vector3(0, 0, long - 0.07), up + Vector3(0, 0, long + 0.02), up + Vector3(0, 0, long + 0.05), up + Vector3(0, 0, long + 0.22)], [0.0205, 0.021, 0.030, 0.0015], 4, false)
	for i in 3:                                  # vanes of thin wood
		var out := Vector3(0, 1, 0).rotated(Vector3.BACK, TAU * i / 3.0)
		var side := out.cross(Vector3.BACK) * 0.002
		m.of(Mason.PLANKS, Color(1.1, 0.95, 0.72), 0.1)
		var c := []
		for k in 8:
			var far := 0.012 if k & 2 == 0 else 0.066
			var z := (0.03 if k & 2 == 0 else 0.05) if k & 4 == 0 else (0.27 if k & 2 == 0 else 0.20)
			c.append(up + out * far + side * (1.0 if k & 1 else -1.0) * -1.0 + Vector3(0, 0, z))
		m.bevel = 0.0
		m.hexa(c)
		m.bevel = 0.008

static func _bolt(m: Mason) -> void:
	_shaft(m, 1.08, 0.035)

static func _pennon(m: Mason, team: int) -> void:
	m.of(Mason.OAK, Crafts.OAK_OLD)
	m.pole([Vector3(0, -0.06, 0), Vector3(0, 0.80, 0)], [0.015, 0.011], 6)
	m.of(Mason.CLOTH, Crafts.SIDE[team])
	const LONG := 0.62
	m.loose_at = func(p: Vector3) -> float: return clampf(p.dot(Crafts.WIND) / LONG, 0.0, 1.0) * 0.6
	var rows := []
	var places := []
	for v in 3:
		var row := []
		var place := []
		for u in 7:
			var x := u / 6.0
			row.append(Vector3(0, 0.62 - (0.16 - 0.16 * v) * (1.0 - x * 0.92) - 0.09 * x * x, 0) + Crafts.WIND * (0.008 + x * LONG))
			place.append(Vector2(x * LONG, v * 0.16))
		rows.append(row)
		places.append(place)
	m.cloth(rows, places)
	m.loose_at = Callable()
