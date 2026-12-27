class_name Fieldworks
extends Crafts
# Stakes, ditches, barricades, mantlets, wagons and caltrops, and the walls, towers, gates and ladders of a siege. Each is built
# in its own frame: x along it, +z toward home, heights from the ground under every point. Where it stands and how high a man
# walks on it is told by Works.

const FRESH := Color(1.38, 1.20, 0.94)         # cut this week
const STRAW := Color(0.86, 0.78, 0.62)         # rope of twisted straw

var p: Dictionary
var m: Mason
var half := 1.0
var long := 2.0
var deep := 1.0
var flags := []                                # where a flag flies: foot, how tall, how long, how deep, its device

static func show(piece: Dictionary) -> Node3D:
	if Engines.is_one(piece):
		return Engines.raise(piece)
	var b := Fieldworks.new()
	b.p = piece
	b.under = Node3D.new()
	# the same crooked log every time, so that a piece does not change its shape when it is hit
	b.r.seed = hash("%s %.1f %.1f %d" % [piece.type, piece.x, piece.z, piece.team])
	b.half = piece.half
	b.long = b.half * 2.0
	b.deep = piece.deep
	b.m = b._mason()
	var turn: float = signf(piece.along.x * piece.across.y - piece.along.y * piece.across.x)
	b.m.frame = Transform3D(Basis(Vector3(piece.along.x, 0, piece.along.y) * turn, Vector3.UP, Vector3(piece.across.x, 0, piece.across.y)), Vector3(piece.x, World.ground(piece.x, piece.z), piece.z))
	b.m.settle = true
	b.call("_" + piece.type)
	var body := b.m.done(b.under, 0.0 if piece.type in ["wagons", "caltrops", "ladder"] else 0.5)
	if piece.type in ["caltrops", "ditch"]:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if piece.type not in ["caltrops", "wall", "tower", "gate", "ladder"] and not piece.broken:
		b.flags.append([Vector3(b.half, 0, 0.4), 2.5, 0.75, 0.42, ""])
	for f: Array in b.flags:                   # each a node of its own, for the wind takes each in its own time
		var c := b._mason()
		var at: Vector3 = b.m.frame * f[0]
		c.base = Transform3D(Basis.IDENTITY, Vector3(at.x, at.y + World.ground(at.x, at.z) - b.m.frame.origin.y, at.z))
		b._flag(c, Vector3.ZERO, f[1], f[2], f[3], SIDE[piece.team], f[4])
		c.done(b.under, 0.0)
	if b.stones:
		Rocks.lay(b.under, b.stones, b.r)
	return b.under

func _rock(x: float, y: float, z: float, size: float, mossy := 0.2) -> void:
	var w := m.frame * Vector3(x, 0, z)
	_stone(Vector3(w.x, World.ground(w.x, w.z) + y, w.z), size, mossy)

func _rope(a: Vector3, b: Vector3, thick := 0.016) -> void:
	m.of(Mason.HAY, STRAW, 0.1)
	m.pole([a, a.lerp(b, 0.5) + Vector3(0, -0.02, 0), b], [thick, thick, thick], 5, false)

# ---------------------------------------------------------------- what a camp throws up overnight
func _stakes() -> void:
	var many := int(long / 0.42)
	for i in many:
		var x := lerpf(-half + 0.2, half - 0.2, i / maxf(1.0, many - 1.0)) + r.randf_range(-0.08, 0.08)
		var foot := Vector3(x, -0.25, 0.42 + 0.32 * (i % 2) + r.randf_range(-0.06, 0.06))
		var k := r.randf_range(0.050, 0.070)
		var tall := r.randf_range(1.75, 2.15)
		var way := Vector3(r.randf_range(-0.16, 0.16), r.randf_range(0.82, 1.04), -1.0).normalized()
		if p.broken and i % 3:
			foot = Vector3(x + r.randf_range(-0.4, 0.4), 0.06, r.randf_range(-0.9, 0.9))
			way = Vector3(r.randf_range(-1, 1), 0.03, r.randf_range(-1, 1)).normalized()
			tall *= r.randf_range(0.5, 0.9)
		var tip := foot + way * tall
		m.of(Mason.OAK, Color(0.94, 0.84, 0.70), 0.22)
		m.pole([foot, foot.lerp(tip, 0.45) + Vector3(r.randf_range(-0.03, 0.03), r.randf_range(-0.03, 0.03), 0), tip - way * 0.34], [k * 1.1, k, k * 0.9], 8, true)
		m.of(Mason.OAK, FRESH, 0.12)                       # where the axe has been
		m.pole([tip - way * 0.37, tip - way * 0.18, tip], [k * 0.93, k * 0.55, 0.004], 7, false)
	if p.broken:
		return
	var parts := maxi(1, int(long / 2.5))
	for i in parts:
		var a := Vector3(-half + long * i / parts - 0.1, 0.44, 0.10)
		var b := Vector3(-half + long * (i + 1) / parts + 0.1, 0.48, 0.12)
		m.of(Mason.OAK, Color(0.86, 0.78, 0.68), 0.15)
		m.pole([a, a.lerp(b, 0.5) + Vector3(0, r.randf_range(-0.05, 0.03), 0), b], [0.052, 0.048, 0.044], 7)
		for k in 4:
			var at := a.lerp(b, (k + 0.5) / 4.0)
			for q in 3:
				_rope(at + Vector3(-0.05 + q * 0.03, 0.06, -0.05), at + Vector3(-0.02 + q * 0.03, -0.05, 0.07), 0.012)

func _ditch() -> void:
	var stops := [deep + Works.BANK + 0.45, deep + Works.BANK + 0.1, deep + 1.35, deep + 1.05, deep + 0.8, deep + 0.5, deep + 0.22, deep, deep * 0.82, deep * 0.64, deep * 0.4, 0.0, -deep * 0.4, -deep * 0.64, -deep * 0.82, -deep, -deep - 0.14, -deep - 0.4]
	var parts := maxi(4, int(long / 0.55))
	var rows := []
	var where := []
	var east := 9.0 if _runs_on(1.0) else 0.0
	var west := 9.0 if _runs_on(-1.0) else 0.0
	for a: float in stops:
		var row := []
		var place := []
		for i in parts + 1:
			var x := lerpf(-half - 0.1, half + 0.1, float(i) / parts)
			var end := smoothstep(0.0, 0.45, minf(x + half + 0.1 + west, half + 0.1 + east - x))
			var y := -0.10
			var loose := 0.0
			var lumpy := (sin(x * 1.7 + p.x) + sin(x * 3.1 + a * 2.0) * 0.6 + sin(x * 0.7 - a * 1.3 + p.z)) * 0.05
			if absf(a) <= deep:
				y = -0.7 * smoothstep(deep, deep * 0.4, absf(a)) * end + (0.02 if absf(a) == deep else -0.02)
				loose = 0.05
			elif a > deep and a < deep + Works.BANK:
				y = (0.8 * sin((a - deep) / Works.BANK * PI) + lumpy) * lerpf(0.35, 1.0, end) + 0.03
				loose = 0.07
			elif a < -deep and a > -deep - 0.2:
				y = 0.05
				loose = 0.03
			row.append(Vector3(x + r.randf_range(-0.06, 0.06), y + r.randf_range(-loose, loose) * float(absf(a) != deep), a + (0.0 if absf(a) == deep else r.randf_range(-0.07, 0.07) + lumpy * 1.5)))
			place.append(Vector2(row[-1].x, a))
		rows.append(row)
		where.append(place)
	m.shade_at = func(q: Vector3) -> float: return lerpf(1.0, 0.42, smoothstep(0.0, -0.65, q.y))
	m.of(Mason.EARTH, Color(0.80, 0.77, 0.74))
	m.stands = false
	m.sheet(rows, where)
	m.shade_at = Callable()
	for i in int(long * 15.0):                             # clods off the spade
		var a := r.randf_range(deep + 0.1, deep + Works.BANK + 0.5) if r.randf() < 0.8 else r.randf_range(-deep * 0.6, deep * 0.6)
		var y := 0.8 * sin((a - deep) / Works.BANK * PI) if a > deep and a < deep + Works.BANK else (-0.7 if absf(a) < deep else 0.0)
		var k := 0.05 + 0.15 * pow(r.randf(), 2.5)
		m.of(Mason.EARTH, Color(0.92, 0.88, 0.84), 0.2)
		m.bevel = k * 0.3
		m.lump(Vector3(r.randf_range(-half, half), y + k * 0.12, a), Vector3(k * 1.4, k * 0.8, k), Basis.from_euler(Vector3(r.randf_range(-0.5, 0.5), r.randf() * TAU, r.randf_range(-0.5, 0.5))), 0.24)
	m.stands = true
	for i in int(long * 0.7):
		var a := r.randf_range(deep + 0.2, deep + Works.BANK + 0.3)
		_rock(r.randf_range(-half, half), 0.8 * maxf(0.0, sin((a - deep) / Works.BANK * PI)) - 0.03, a, r.randf_range(0.08, 0.20), -0.6)

# whether another ditch goes on where this one ends
func _runs_on(s: float) -> bool:
	var end := m.frame * Vector3(s * half, 0, 0)
	for o: Dictionary in Works.pieces:
		if o.type != "ditch" or (o.x == p.x and o.z == p.z):
			continue
		for e: float in [-1.0, 1.0]:
			if Vector2(o.x + o.along.x * o.half * e - end.x, o.z + o.along.y * o.half * e - end.z).length() < 1.0:
				return true
	return false

func _sack(at: Vector3, big: float) -> void:
	m.of(Mason.CLOTH, Color(0.62, 0.53, 0.40), 0.18)
	m.turned(at, [Vector2(big * 0.92, 0.0), Vector2(big * 1.10, big * 0.22), Vector2(big * 1.04, big * 0.66), Vector2(big * 0.80, big * 1.08), Vector2(big * 0.34, big * 1.34), Vector2(big * 0.19, big * 1.44), Vector2(big * 0.36, big * 1.66)], 14, true, 0.13, 1, big * 0.05)

func _hurdle(at: Vector3, wide: float, tall: float, turn: Basis) -> void:
	m.bevel = 0.0
	m.of(Mason.WATTLE, Color.WHITE, 0.1)
	m.box(at, Vector3(wide, tall, 0.055), turn)
	m.of(Mason.OAK, OAK_DARK * 1.3, 0.15)
	for k in 4:
		var x := (k / 3.0 - 0.5) * wide * 0.94
		m.pole([at + turn * Vector3(x, -tall * 0.5 - 0.12, 0), at + turn * Vector3(x + r.randf_range(-0.02, 0.02), tall * 0.5 + 0.12, 0)], [0.026, 0.020], 6)

func _barricade() -> void:
	var many := int(long / 0.85)
	for i in many:
		var x := -half + 0.45 + i * 0.85 + r.randf_range(-0.05, 0.05)
		if p.broken:
			for k in 2:
				m.of(Mason.PLANKS, OAK_OLD, 0.2)
				m.bevel = 0.004
				m.box(Vector3(x + r.randf_range(-0.4, 0.4), r.randf_range(0.05, 0.16), r.randf_range(-0.6, 0.6)), Vector3(r.randf_range(0.5, 1.1), 0.035, r.randf_range(0.11, 0.2)), Basis.from_euler(Vector3(r.randf_range(-0.2, 0.2), r.randf() * TAU, r.randf_range(-0.16, 0.16))))
			if i % 3 == 1:
				_sack(Vector3(x, 0, r.randf_range(-0.4, 0.4)), 0.2)
			continue
		match (i + int(absf(p.x))) % 4:
			0:
				_barrel(m, Vector3(x, 0, 0.05), 0.35, 0.95)
			1:
				var turn := Basis(Vector3.UP, r.randf_range(-0.25, 0.25))
				m.bevel = 0.006
				m.of(Mason.PLANKS, OAK_OLD, 0.1)
				m.boarded = true
				m.box(Vector3(x, 0.35, 0.0), Vector3(0.76, 0.70, 0.64), turn)
				m.boarded = false
				m.of(Mason.OAK, OAK_DARK * 1.2, 0.1)
				for e in 4:
					m.box(Vector3(x, 0.35, 0.0) + turn * Vector3(0.36 * (1 if e & 1 else -1), 0, 0.30 * (1 if e & 2 else -1)), Vector3(0.09, 0.73, 0.09), turn)
				_sack(Vector3(x - 0.12, 0.70, 0.03), 0.20)
				_sack(Vector3(x + 0.22, 0.70, -0.06), 0.16)
			2:
				_hurdle(Vector3(x, 0.56, -0.18), 0.98, 1.02, Basis(Vector3.RIGHT, 0.16))
				m.of(Mason.OAK, Color(0.90, 0.80, 0.68), 0.1)
				m.pole([Vector3(x, 0.0, 0.62), Vector3(x, 0.86, -0.08)], [0.045, 0.040], 7)
			3:
				_sack(Vector3(x - 0.18, 0, 0.02), 0.27)
				_sack(Vector3(x + 0.24, 0, 0.08), 0.24)
				_sack(Vector3(x + 0.02, 0.36, 0.02), 0.25)
		if i % 2:
			var foot := Vector3(x + 0.4, -0.2, -0.36)
			var tip := foot + Vector3(r.randf_range(-0.2, 0.2), r.randf_range(1.25, 1.45), r.randf_range(-1.0, -0.8))
			m.of(Mason.OAK, Color(0.90, 0.80, 0.66), 0.18)
			m.pole([foot, foot.lerp(tip, 0.8)], [0.048, 0.042], 8)
			m.of(Mason.OAK, FRESH, 0.1)
			m.pole([foot.lerp(tip, 0.78), tip], [0.042, 0.004], 7, false)
	if not p.broken:
		m.bevel = 0.02
		m.of(Mason.OAK, Color(0.86, 0.78, 0.68), 0.1)
		var line := []
		var thick := []
		for k in maxi(2, int(long / 1.4)) + 1:
			var t := float(k) / maxi(2, int(long / 1.4))
			line.append(Vector3(lerpf(-half - 0.1, half + 0.1, t), 1.03 + 0.04 * sin(k * 1.7), -0.34))
			thick.append(lerpf(0.075, 0.055, t))
		m.pole(line, thick, 8)

func _mantlet() -> void:
	var lean := Basis(Vector3.RIGHT, 0.20)
	var mid := Vector3(0, 0.95, 0.0)
	if p.broken:
		lean = Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 1.47)
		mid = Vector3(0, 0.13, 0)
	m.bevel = 0.006
	for i in 6:
		m.of(Mason.PLANKS, OAK_OLD * Color(1.04, 0.98, 0.92), 0.2)
		m.box(mid + lean * Vector3(-0.80 + i * 0.32, r.randf_range(-0.05, 0.05), 0), Vector3(0.305, 1.86 + r.randf_range(-0.08, 0.08), 0.055), lean)
	m.of(Mason.OAK, OAK_DARK * 1.2, 0.1)
	for y: float in [-0.5, 0.52]:
		m.box(mid + lean * Vector3(0, y, 0.06), Vector3(1.92, 0.13, 0.065), lean)
		for i in 12:
			m.of(Mason.IRON)
			m.box(mid + lean * Vector3(-0.88 + i * 0.16, y, -0.032), Vector3(0.026, 0.026, 0.014), lean)
		m.of(Mason.OAK, OAK_DARK * 1.2, 0.1)
	if not p.broken:
		for x: float in [-0.65, 0.65]:
			m.of(Mason.OAK, Color(0.90, 0.80, 0.68), 0.1)
			m.pole([Vector3(x, 0.0, 0.98), Vector3(x, 1.30, 0.16)], [0.05, 0.045], 7)
		_loop_hole(mid + lean * Vector3(0, 0.42, -0.03), lean)

func _loop_hole(at: Vector3, turn: Basis) -> void:
	m.of(Mason.OAK, BLACK)
	m.box(at, Vector3(0.24, 0.07, 0.012), turn)

func _wagons() -> void:
	var many := maxi(1, int(long / 3.0))
	var home := m.frame
	for i in many:
		var x := (i - (many - 1) * 0.5) * 3.0
		var turn := Basis(Vector3.UP, r.randf_range(-0.04, 0.04) + (PI if r.randf() < 0.5 else 0.0))
		if p.broken:
			turn = turn * Basis(Vector3.RIGHT, 0.32) * Basis(Vector3.BACK, r.randf_range(-0.1, 0.1))
		m.frame = home * Transform3D(turn, Vector3(x, -0.24 if p.broken else 0.0, 0))
		_wagon(p.broken)
	m.frame = home

# a long wagon with boarded sides that lean out, and canvas over bent hazel
func _wagon(wrecked: bool) -> void:
	m.bevel = 0.008
	for s: float in [-1.0, 1.0]:
		m.of(Mason.OAK, OAK_OLD, 0.1)
		m.beam(Vector3(-1.35, 0.78, s * 0.40), Vector3(1.35, 0.78, s * 0.40), 0.12, 0.13, Vector3.UP)
		for x: float in [-1.28, -0.43, 0.43, 1.28]:
			m.of(Mason.OAK, OAK_DARK * 1.3, 0.12)
			m.beam(Vector3(x, 0.74, s * 0.66), Vector3(x, 1.50, s * 0.785), 0.07, 0.06, Vector3(0, 0, s))
		for y in 4:
			if wrecked and r.randf() < 0.4:
				continue
			m.of(Mason.PLANKS, OAK_OLD * Color(1.02, 0.98, 0.94), 0.2)
			var up := 0.93 + y * 0.19
			m.box(Vector3(r.randf_range(-0.02, 0.02), up, s * (0.63 + (up - 0.74) * 0.165)), Vector3(2.74, 0.178, 0.03), Basis(Vector3.RIGHT, s * 0.165))
		for x: float in [-0.88, 0.88]:
			if wrecked and s * x > 0.0:
				continue
			_wheel(m, Vector3(x, 0.56, s * 0.90), Vector3(0, 0, s), 0.56)
	for x: float in [-0.88, 0.88]:
		m.of(Mason.OAK, OAK_DARK, 0.1)
		m.beam(Vector3(x, 0.58, -0.86), Vector3(x, 0.58, 0.86), 0.12, 0.12, Vector3.UP)
	for k in 7:
		m.of(Mason.PLANKS, OAK_OLD, 0.18)
		m.box(Vector3(0, 0.86, -0.54 + k * 0.18), Vector3(2.66, 0.032, 0.172))
	m.of(Mason.OAK, OAK_OLD, 0.1)
	m.pole([Vector3(1.3, 0.70, 0), Vector3(1.9, 0.42, 0.04), Vector3(2.35, 0.10, 0.02)], [0.055, 0.05, 0.042], 8)
	if wrecked:
		return
	var hoops := 5
	for i in hoops:
		var x := lerpf(-1.24, 1.24, i / float(hoops - 1))
		var line := []
		for j in 9:
			var a := PI * j / 8.0
			line.append(Vector3(x, 1.50 + sin(a) * 0.70, cos(a) * 0.79))
		m.of(Mason.OAK, FRESH * 0.9)
		m.pole(line, line.map(func(_q: Vector3) -> float: return 0.016), 5, false)
	var rows := []
	var where := []
	for j in 13:
		var a := PI * j / 12.0
		var row := []
		var place := []
		for i in 17:
			var t := i / 16.0
			var sag := 0.045 * pow(absf(sin(t * PI * (hoops - 1))), 1.4) * (0.4 + 0.6 * sin(a))
			row.append(Vector3(lerpf(-1.36, 1.36, t), 1.50 + (sin(a) if j not in [0, 12] else -0.20) * (0.735 - sag) + r.randf_range(-0.006, 0.006), cos(a) * (0.875 - sag * sin(a))))
			place.append(Vector2(t * 2.72, j * 0.21))
		rows.append(row)
		where.append(place)
	m.of(Mason.CLOTH, Color(0.95, 0.90, 0.79), 0.06)
	m.cloth(rows, where)
	for e: float in [-1.0, 1.0]:                           # drawn together at the ends
		var ring := []
		var mid := []
		var at := []
		var at_mid := []
		for j in 13:
			var q: Vector3 = rows[j][0 if e < 0.0 else 16]
			ring.append(q)
			mid.append(Vector3(e * 1.27, 1.80 + (q.y - 1.80) * 0.36, q.z * 0.36))
			at.append(Vector2(j * 0.21, 0.0))
			at_mid.append(Vector2(j * 0.21, 0.42))
		m.shade = 0.8
		m.cloth([ring, mid], [at, at_mid])
		m.shade = 1.0

func _caltrops() -> void:
	m.bevel = 0.0
	for i in int(long * 4.0):
		var at := Vector3(r.randf_range(-half, half), 0.045, r.randf_range(-deep, deep))
		var turn := Basis.from_euler(Vector3(r.randf_range(-0.2, 0.2), r.randf() * TAU, r.randf_range(-0.2, 0.2)))
		m.of(Mason.IRON, Color(1.1, 1.05, 1.0), 0.2)
		for d: Vector3 in [Vector3(0, 1, 0), Vector3(0.94, -0.33, 0), Vector3(-0.47, -0.33, 0.82), Vector3(-0.47, -0.33, -0.82)]:
			m.pole([at, at + turn * d * 0.13], [0.013, 0.002], 4, false)

# ---------------------------------------------------------------- walls
# a stair on the home side, from the ground at far up to the walk at near
func _stair(wide: float, near: float, far: float, high: float) -> void:
	var run := far - near
	var many := maxi(6, roundi(run / 0.36))
	var tread := run / many
	for i in many:
		var top := high * (1.0 - (i + 0.5) / many)
		var z := near + (i + 0.5) * tread
		m.of(Mason.ASHLAR, Color(0.94, 0.93, 0.90))
		m.bevel = 0.0
		m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP) | (1 << Mason.NORTH)
		m.box(Vector3(0, (top - 0.10 - 0.8) * 0.5, z), Vector3(wide, top - 0.10 + 0.8, tread))
		m.skip = 0
		m.bevel = 0.018
		_course(m, [Vector3(-wide * 0.5 - 0.02, top - 0.055, z + 0.015), Vector3(wide * 0.5 + 0.02, top - 0.055, z + 0.015)], tread + 0.05, 0.11, Color(0.92, 0.90, 0.85), 1.1, 0.012)
	for s: float in [-1.0, 1.0]:
		var x := s * (wide * 0.5 + 0.18)
		var c := Mason.corners(Vector3(x, 0, (near + far) * 0.5), Vector3(0.34, 1.0, run))
		for k in 8:
			var at_near: bool = not k & 4
			c[k].y = (high + 0.10 if at_near else 0.28) if k & 2 else -0.8
		m.of(Mason.ASHLAR, Color(0.96, 0.95, 0.92))
		m.bevel = 0.0
		m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
		m.hexa(c)
		m.skip = 0
		m.bevel = 0.02
		_course(m, [Vector3(x, 0.33, far + 0.04), Vector3(x, high + 0.15, near)], 0.44, 0.11, PALE, 0.7)
		m.of(Mason.OAK, OAK_OLD, 0.12)
		var tops := []
		for k in 4:
			var t := k / 3.0
			var foot := Vector3(x, lerpf(high + 0.15, 0.33, t), lerpf(near + 0.2, far - 0.2, t))
			m.beam(foot, foot + Vector3(0, 0.80, 0), 0.11, 0.10, Vector3(s, 0, 0))
			tops.append(foot + Vector3(0, 0.80, 0))
		m.pole(tops, [0.048, 0.050, 0.050, 0.046], 7)

# what is left when it has been battered down: a stump at each end, and between them a slope of stone a man can climb
func _breach(high: float) -> void:
	var mound: float = p.breach_h
	var span := deep + 0.9
	var lie := func(x: float, a: float) -> float:
		var rough := sin(x * 1.9 + a * 1.1 + p.x) * 0.5 + sin(x * 0.8 - a * 2.3 + p.z) * 0.35 + sin(x * 3.7 + a * 3.1) * 0.25
		return mound * (1.0 - absf(a) / span) + rough * 0.13
	for s: float in [-1.0, 1.0]:
		_stump(s, high, minf(half * 0.62, 2.1), 0.45)
	var rows := []
	var where := []
	var parts := maxi(8, int(long / 0.5))
	for j in 17:
		var a := lerpf(span + 0.9, -span - 0.9, j / 16.0)
		var row := []
		var place := []
		for i in parts + 1:
			var x := lerpf(-half - 0.3, half + 0.3, float(i) / parts)
			var end := smoothstep(0.0, 1.0, minf(x + half + 0.3, half + 0.3 - x)) if absf(a) > deep else 1.0
			row.append(Vector3(x, minf(lie.call(x, a), lerpf(-0.12, 9.0, end)) + r.randf_range(-0.04, 0.04), a))
			place.append(Vector2(x, a))
		rows.append(row)
		where.append(place)
	m.of(Mason.GRAVEL, Color(0.88, 0.85, 0.79))
	m.stands = false
	m.sheet(rows, where)
	for i in int(half * 16.0):
		var x := r.randf_range(-half, half)
		var a := clampf(r.randfn(-0.4, deep * 0.72), -deep - 2.2, deep + 1.9)
		var k := r.randf_range(0.6, 1.25) * (0.7 if absf(a) > deep else 1.0)
		var size := Vector3(r.randf_range(0.34, 0.74), r.randf_range(0.24, 0.36), r.randf_range(0.26, 0.46)) * k
		m.of(Mason.STONE, Color(0.96, 0.93, 0.87), 0.22)
		m.bevel = 0.03
		m.damp = r.randf_range(0.0, 0.25)
		m.lump(Vector3(x, maxf(0.0, lie.call(x, a)) + size.y * r.randf_range(-0.05, 0.22), a), size, Basis.from_euler(Vector3(r.randf_range(-0.6, 0.6), r.randf() * TAU, r.randf_range(-0.6, 0.6))), 0.11)
	m.damp = 0.0
	m.stands = true
	for i in int(half * 26.0):
		var x := r.randf_range(-half, half)
		var a := clampf(r.randfn(-0.3, deep * 0.85), -deep - 2.6, deep + 2.4)
		_rock(x, maxf(0.0, lie.call(x, a)) - 0.02, a, r.randf_range(0.10, 0.34), 0.0)

# the ragged end of a wall that stood here: course over course, each broken off where it would. s: at which end
func _stump(s: float, high: float, foot: float, head: float) -> void:
	var many := maxi(4, roundi(high / 0.34))
	var step := high / many
	var last := foot * 1.1
	var end := Mason.WEST if s > 0.0 else Mason.EAST
	var joint := Mason.EAST if s > 0.0 else Mason.WEST
	for k in many:
		var t := (k + 0.5) / many
		var far := minf(lerpf(foot, head, pow(t, 0.8)) * r.randf_range(0.82, 1.16), last + 0.10)
		last = far
		var low := -0.8 if k == 0 else step * k
		var mid := Vector3(s * (half - far * 0.5), (low + step * (k + 1)) * 0.5, 0)
		var size := Vector3(far, step * (k + 1) - low, deep * 2.0)
		m.bevel = 0.0
		m.of(Mason.ASHLAR)
		m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP) | (1 << end)
		m.box(mid, size)
		m.of(Mason.RUBBLE, Color(0.84, 0.80, 0.74))
		m.skip = (1 << Mason.FOOT) | (1 << Mason.NORTH) | (1 << Mason.SOUTH) | (1 << joint)
		m.box(mid, size)
		m.skip = 0
		m.bevel = 0.025
		for side: float in [-1.0, 1.0]:                    # the facing stones hang on longer than what they faced
			var long_ := r.randf_range(0.42, 0.78)
			m.of(Mason.STONE, Color(0.95, 0.93, 0.89), 0.16)
			m.lump(Vector3(s * (half - far - long_ * r.randf_range(-0.25, 0.30)), step * (k + 0.5), side * (deep - 0.21)), Vector3(long_, step - 0.012, 0.44), Basis(Vector3.UP, r.randf_range(-0.05, 0.05)), 0.03)
		for q in 2:
			var big := r.randf_range(0.22, 0.42)
			m.of(Mason.STONE, Color(0.86, 0.83, 0.77), 0.18)
			m.lump(Vector3(s * (half - far - r.randf_range(-0.2, 0.08)), step * (k + 0.55), r.randf_range(-0.7, 0.7) * deep), Vector3(big, big * 0.7, big * 1.2), Basis.from_euler(Vector3(r.randf_range(-0.4, 0.4), r.randf() * TAU, r.randf_range(-0.4, 0.4))), 0.12)

# its foot spreads to throw back what is dropped on it, and to keep the ram off
func _foot(wide: float, thick: float, high: float, spread: float) -> void:
	var c := Mason.corners(Vector3(0, high * 0.5 - 0.4, 0), Vector3(wide, high + 0.8, thick))
	for k in [0, 1]:
		c[k].z -= spread
	m.of(Mason.ASHLAR, Color(0.92, 0.91, 0.88))
	m.bevel = 0.0
	m.skip = 1 << Mason.FOOT
	m.hexa(c)
	m.skip = 0
	m.bevel = 0.025
	_course(m, [Vector3(-wide * 0.5, high + 0.02, -thick * 0.5 - 0.01), Vector3(wide * 0.5, high + 0.02, -thick * 0.5 - 0.01)], 0.16, 0.16)

# where ladders lean on it the head of a wall has been knocked away: metres along it, from its left end as its men look out
static func ladders(p: Dictionary) -> Array:
	var out := []
	var turn: float = signf(p.along.x * p.across.y - p.along.y * p.across.x)
	for l: Dictionary in Works.pieces:
		if l.type == "ladder":
			var d := Vector2(l.x - p.x, l.z - p.z)
			var x := d.dot(p.along) * turn
			if absf(x) < p.half + 0.6 and absf(d.dot(p.across) + p.deep + l.deep - Works.WALL_FACE - 0.12) < 0.5:
				out.append([snappedf(p.half + x - l.half + 0.05, 0.01), snappedf(p.half + x + l.half - 0.05, 0.01)])
	return out

const NOTCH := 0.97            # how far in from its face, and how far down

# the body of a wall or a tower, and its walk. Says where its head is gone
func _body(high: float, wide: float) -> Array:
	var gone := ladders(p)
	var sides := (1 << Mason.FOOT) | (1 << Mason.TOP)
	m.step = 1.0
	m.bevel = 0.0
	for s: Array in _runs(wide, gone):
		m.of(Mason.ASHLAR)
		m.skip = sides
		m.box(Vector3((s[0] + s[1] - wide) * 0.5, high * 0.5 - 0.4, 0), Vector3(s[1] - s[0], high + 0.8, deep * 2.0))
	for g: Array in gone:
		var x: float = (g[0] + g[1] - wide) * 0.5
		var broad: float = g[1] - g[0]
		m.of(Mason.ASHLAR)
		m.skip = sides | (1 << Mason.NORTH) | (1 << Mason.EAST) | (1 << Mason.WEST)
		m.box(Vector3(x, high * 0.5 - 0.4, 0), Vector3(broad, high + 0.8, deep * 2.0))
		m.skip = sides | (1 << Mason.SOUTH) | (1 << Mason.EAST) | (1 << Mason.WEST)
		m.box(Vector3(x, high * 0.5 - 0.4 - NOTCH * 0.4, -deep + NOTCH * 0.5), Vector3(broad, high + 0.8 - NOTCH * 0.8, NOTCH))
		m.skip = 0
		var rows := []                                 # the core of the wall, laid bare
		var where := []
		for j in 5:
			var t := j / 4.0
			var row := []
			var place := []
			for i in 8:
				var at := Vector3(lerpf(x - broad * 0.5, x + broad * 0.5, i / 7.0), high - 0.02 - t * NOTCH * 0.8, lerpf(-deep + NOTCH, -deep - 0.02, t))
				if j not in [0, 4] and i not in [0, 7]:
					at += Vector3(r.randf_range(-0.05, 0.05), r.randf_range(-0.10, 0.02), r.randf_range(-0.05, 0.05))
				row.append(at)
				place.append(Vector2(at.x, at.z))
			rows.append(row)
			where.append(place)
		m.of(Mason.GRAVEL, Color(0.86, 0.82, 0.76))
		m.sheet(rows, where)
		m.bevel = 0.02
		for k in 16:
			var t := r.randf()
			var size := Vector3(r.randf_range(0.16, 0.42), r.randf_range(0.10, 0.22), r.randf_range(0.14, 0.30))
			var side := x + (r.randf_range(-0.5, 0.5) if k % 2 else signf(r.randf() - 0.5) * r.randf_range(0.42, 0.50)) * broad
			m.of(Mason.STONE, Color(0.98, 0.95, 0.90), 0.14)
			m.lump(Vector3(side, high - 0.04 - t * NOTCH * 0.8, lerpf(-deep + NOTCH + 0.1, -deep + 0.08, t)), size, Basis.from_euler(Vector3(r.randf_range(-0.5, 0.2), r.randf_range(-0.5, 0.5), r.randf_range(-0.3, 0.3))), 0.08)
		m.bevel = 0.0
	m.skip = 0
	_walk(high, wide, deep - NOTCH, deep)
	for s: Array in _runs(wide, gone):
		_walk(high, s[1] - s[0], deep, -deep + NOTCH, (s[0] + s[1] - wide) * 0.5)
	for z: float in [-deep - 0.02, deep + 0.02]:
		for s: Array in _runs(wide, gone if z < 0.0 else []):
			_course(m, [Vector3(s[0] - wide * 0.5, high - 0.13, z), Vector3(s[1] - wide * 0.5, high - 0.13, z)], 0.24, 0.20)
	return gone

func _wall() -> void:
	var high: float = p.height
	if p.broken:
		_breach(high)
		return
	var gone := _body(high, long)
	_foot(long, deep * 2.0, 0.95, 0.34)
	var piers := maxi(2, int(long / 6.0) + 1)
	for i in piers:
		var x := lerpf(-half + 0.8, half - 0.8, i / maxf(1.0, piers - 1.0))
		if gone.any(func(g: Array) -> bool: return x + half + 0.6 > g[0] and x + half - 0.6 < g[1]):
			continue
		m.of(Mason.ASHLAR, Color(0.97, 0.96, 0.93))
		m.bevel = 0.0
		m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
		m.box(Vector3(x, high * 0.38 - 0.4, -deep - 0.22), Vector3(0.80, high * 0.76 + 0.8, 0.48))
		m.skip = 0
		m.bevel = 0.02
		for s: float in [-1.0, 1.0]:
			_quoins(m, Vector3(x + s * 0.40, -0.3, -deep - 0.46), Vector3(s, 0, 0), Vector3(0, 0, -1), high * 0.76, 0.015, PALE, 0.38)
		m.of(Mason.STONE, PALE, 0.05)                      # a sloping cap that sheds the rain
		var c := Mason.corners(Vector3(x, high * 0.76 + 0.2, -deep - 0.22), Vector3(0.88, 0.44, 0.56))
		c[2].y -= 0.34
		c[3].y -= 0.34
		m.hexa(c)
	_battlement(m, Vector3(-half, high, -deep + 0.38), Vector3(half, high, -deep + 0.38), 0.72, 0.70, 0.66, 1.12, 0.72, Mason.ASHLAR, Color.WHITE, gone)
	var many := maxi(1, roundi((long + 0.72) / (1.12 + 0.72)))
	for k in many:
		var x := 0.56 + (long - 1.12) / maxi(1, many - 1) * k
		if k % 2 == 0 and many > 1 and not gone.any(func(g: Array) -> bool: return x + 0.6 > g[0] and x - 0.6 < g[1]):
			_loop(m, Vector3(x - half, high + 0.98, -deep + 0.02), Vector3.FORWARD, 0.55)
	_course(m, [Vector3(-half, high + 0.12, deep - 0.13), Vector3(half, high + 0.12, deep - 0.13)], 0.26, 0.26, Color(0.92, 0.90, 0.86))
	_stair(minf(long - 0.5, maxf(3.0, half * 1.45)), deep, deep + p.ramp, high)

# the flagged walk, from so far out to so far home of the middle
func _walk(high: float, wide: float, out: float, home: float, mid := 0.0) -> void:
	var rows := []
	var where := []
	var deep_ := maxi(1, int((home + out) / 0.9))
	for j in deep_ + 1:
		var z := lerpf(home, -out, float(j) / deep_)
		var row := []
		var place := []
		var many := maxi(2, int(wide / 0.9))
		for i in many + 1:
			var x := mid + lerpf(-wide * 0.5, wide * 0.5, float(i) / many)
			row.append(Vector3(x, high + r.randf_range(-0.012, 0.012), z))
			place.append(Vector2(x, z))
		rows.append(row)
		where.append(place)
	m.of(Mason.ASHLAR, Color(0.98, 0.95, 0.90))
	m.sheet(rows, where)

func _tower() -> void:
	var high: float = p.height
	if p.broken:
		_breach(high)
		return
	var gone := _body(high, long + 0.10)
	_foot(long + 0.10, deep * 2.0, 1.1, 0.42)
	for sx: float in [-1.0, 1.0]:
		_quoins(m, Vector3(sx * (half + 0.05), 1.15, -deep), Vector3(sx, 0, 0), Vector3(0, 0, -1), high - 0.25, 0.02, PALE, 0.72)
		_quoins(m, Vector3(sx * (half + 0.05), -0.2, deep), Vector3(sx, 0, 0), Vector3(0, 0, 1), high - 0.25, 0.02, PALE, 0.72)
	for x: float in [-half * 0.5, 0.0, half * 0.5]:
		_loop(m, Vector3(x, high * 0.60, -deep), Vector3.FORWARD, 1.05, true)
	# the head of it juts out over a row of corbels
	var many := int(long / 0.62)
	for k in many + 1:
		var x := lerpf(-half + 0.1, half - 0.1, float(k) / many)
		if gone.any(func(g: Array) -> bool: return x + half + 0.15 > g[0] and x + half - 0.15 < g[1]):
			continue
		m.of(Mason.STONE, Color(0.90, 0.88, 0.83), 0.1)
		m.lump(Vector3(x, high - 0.40, -deep - 0.10), Vector3(0.21, 0.30, 0.28), Basis.IDENTITY, 0.03)
	for s: Array in _runs(long + 0.28, gone):
		_course(m, [Vector3(s[0] - half - 0.14, high - 0.15, -deep - 0.10), Vector3(s[1] - half - 0.14, high - 0.15, -deep - 0.10)], 0.42, 0.22)
	for s: float in [-1.0, 1.0]:
		_course(m, [Vector3(s * (half + 0.08), high - 0.15, -deep), Vector3(s * (half + 0.08), high - 0.15, deep)], 0.24, 0.22)
	_battlement(m, Vector3(-half - 0.05, high, -deep + 0.24), Vector3(half + 0.05, high, -deep + 0.24), 0.70, 0.78, 0.74, 1.0, 0.68, Mason.ASHLAR, Color.WHITE, gone)
	for s: float in [-1.0, 1.0]:
		var x := s * (half - 0.28)
		_battlement(m, Vector3(x, high, -deep + 0.60), Vector3(x, high, -deep + 1.75), 0.62, 0.72, 0.74, 1.15, 0.6)
	flags.append([Vector3(half - 0.72, high, -deep + 1.0), 4.4, 1.9, 0.95, "cross"])
	_stair(minf(long - 0.5, maxf(3.0, half * 1.45)), deep, deep + p.ramp, high)

func _gate() -> void:
	const HEAD := 4.75
	const SPRING := 2.30
	const CROWN := 3.68
	var jamb := Works.GATE_JAMB
	var clear := maxf(1.6, long - jamb * 2.0)
	var open := clear * 0.5
	var thick := deep + 0.14
	m.step = 1.0
	for s: float in [-1.0, 1.0]:
		var x := s * (half - jamb * 0.5 + 0.10)
		m.bevel = 0.0
		m.of(Mason.ASHLAR)
		m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
		m.box(Vector3(x, HEAD * 0.5 - 0.4, 0), Vector3(jamb + 0.20, HEAD + 0.8, thick * 2.0))
		m.skip = 0
		var c := Mason.corners(Vector3(x, 0.15, 0), Vector3(jamb + 0.20, 1.9, thick * 2.0))
		for k in [0, 1, 4, 5]:
			c[k].z += 0.34 if k & 4 else -0.34
			if (1.0 if k & 1 else -1.0) == s:
				c[k].x += s * 0.26
		m.of(Mason.ASHLAR, Color(0.92, 0.91, 0.88))
		m.hexa(c)
		m.bevel = 0.018
		for sz: float in [-1.0, 1.0]:
			_quoins(m, Vector3(x + s * (jamb * 0.5 + 0.10), 1.1, sz * thick), Vector3(s, 0, 0), Vector3(0, 0, sz), HEAD - 0.1, 0.02, PALE, 0.62)
			_quoins(m, Vector3(x - s * (jamb * 0.5 + 0.10), 0.0, sz * thick), Vector3(-s, 0, 0), Vector3(0, 0, sz), SPRING, 0.02, PALE, 0.46)
			_loop(m, Vector3(x + s * 0.05, 2.75, sz * thick), Vector3(0, 0, sz), 0.85)
		flags.append([Vector3(x, HEAD, 0.0), 4.2, 1.7, 0.85, "pale"])
	# the wall over the arch, before and behind
	for sz: float in [-1.0, 1.0]:
		var rows := [[], [], [], []]
		var where := [[], [], [], []]
		for i in 25:
			var a := PI * i / 24.0
			var x := -cos(a) * open * (-sz)                # to the right as it is seen
			for j in 4:
				var y := lerpf(SPRING + sin(a) * (CROWN - SPRING), HEAD, j / 3.0)
				rows[j].append(Vector3(x, y, sz * thick))
				where[j].append(Vector2(x * sz, -y))
		if sz > 0.0:
			for j in 4:
				rows[j].reverse()
				where[j].reverse()
		m.of(Mason.ASHLAR)
		m.sheet(rows, where) if _faces(rows, sz) else m.sheet(rows.map(_back), where.map(_back))
		_arch(m, Vector3(0, SPRING, sz * thick), Vector3(0, 0, sz), open, CROWN - SPRING, 0.42, 0.05, 23, 0.4)
		if sz < 0.0:
			_arch(m, Vector3(0, SPRING, sz * thick), Vector3(0, 0, sz), open + 0.42, CROWN - SPRING + 0.42, 0.16, 0.12, 27, 0.1)
	# the vault a rider passes under
	var rows := []
	var where := []
	var gone := 0.0
	for i in 21:
		var a := PI * i / 20.0
		var row := []
		var place := []
		var q := Vector2(cos(a) * open, SPRING + sin(a) * (CROWN - SPRING))
		if i:
			gone += q.distance_to(Vector2(rows[-1][0].x, rows[-1][0].y))
		for k in 7:
			var z := lerpf(-thick, thick, k / 6.0)
			row.append(Vector3(q.x, q.y, z))
			place.append(Vector2(z, gone))
		rows.append(row)
		where.append(place)
	m.of(Mason.ASHLAR, Color(0.90, 0.88, 0.85))
	m.shade_at = func(at: Vector3) -> float: return lerpf(0.40, 0.85, smoothstep(thick - 1.2, thick, absf(at.z)))
	m.sheet(rows, where)
	m.shade_at = Callable()
	# its head
	var top := long * 0.5 + 0.10
	var deck := []
	var deck_at := []
	for z: float in [thick, 0.0, -thick]:
		deck.append([Vector3(-top, HEAD, z), Vector3(0, HEAD, z), Vector3(top, HEAD, z)])
		deck_at.append([Vector2(-top, z), Vector2(0, z), Vector2(top, z)])
	m.of(Mason.ASHLAR, Color(0.98, 0.95, 0.90))
	m.sheet(deck, deck_at)
	m.bevel = 0.025
	for sz: float in [-1.0, 1.0]:
		var many := int(long / 0.60)
		for k in many + 1:
			m.of(Mason.STONE, Color(0.90, 0.88, 0.83), 0.1)
			m.lump(Vector3(lerpf(-half + 0.1, half - 0.1, float(k) / many), HEAD - 0.32, sz * (thick + 0.09)), Vector3(0.21, 0.30, 0.26), Basis.IDENTITY, 0.03)
		_course(m, [Vector3(-top - 0.06, HEAD - 0.09, sz * (thick + 0.08)), Vector3(top + 0.06, HEAD - 0.09, sz * (thick + 0.08))], 0.36, 0.20)
		_battlement(m, Vector3(-top, HEAD, sz * (thick - 0.14)), Vector3(top, HEAD, sz * (thick - 0.14)), 0.56, 0.50 if sz < 0.0 else 0.34, 0.70 if sz < 0.0 else 0.50, 0.92, 0.66)
	for s: float in [-1.0, 1.0]:
		_battlement(m, Vector3(s * (top - 0.24), HEAD, -thick + 0.4), Vector3(s * (top - 0.24), HEAD, thick - 0.4), 0.44, 0.40, 0.60, 0.80, 0.60)
	# the grating, drawn up out of the way
	m.bevel = 0.006
	var z := -deep * 0.55
	var bars := maxi(5, int(clear / 0.34))
	for i in bars:
		var x := lerpf(-open + 0.14, open - 0.14, i / (bars - 1.0))
		var over := SPRING + (CROWN - SPRING) * sqrt(maxf(0.0, 1.0 - pow(x / open, 2.0)))
		m.of(Mason.IRON, Color(0.9, 0.86, 0.82), 0.1)
		m.beam(Vector3(x, over + 0.2, z), Vector3(x, over - 0.42, z), 0.055, 0.045, Vector3.BACK)
		m.pole([Vector3(x, over - 0.40, z), Vector3(x, over - 0.58, z)], [0.036, 0.003], 4, false)
	# the doors
	for s: float in [-1.0, 1.0]:
		var home := m.frame
		if p.broken:                                       # flung back off one hinge
			m.frame = home * Transform3D(Basis(Vector3.UP, s * 1.30) * Basis(Vector3.BACK, s * 0.10), Vector3(s * open * 0.98, 0.0, -0.1)) * Transform3D(Basis.IDENTITY, Vector3(-s * open, 0, 0.15))
		_leaf(s, open - 0.02, SPRING, CROWN - SPRING - 0.03, -0.15)
		m.frame = home
	if p.broken:
		for i in 14:
			m.of(Mason.PLANKS, OAK_DARK * 1.4, 0.3)
			m.box(Vector3(r.randf_range(-open, open) * 0.9, 0.05, r.randf_range(-0.4, 2.4)), Vector3(r.randf_range(0.4, 1.3), 0.05, r.randf_range(0.08, 0.2)), Basis.from_euler(Vector3(0, r.randf() * TAU, r.randf_range(-0.08, 0.08))))

func _back(row: Array) -> Array:
	var b := row.duplicate()
	b.reverse()
	return b

# whether these rows, as they lie, are seen from that side
func _faces(rows: Array, sz: float) -> bool:
	var a: Vector3 = rows[0][12]
	return (rows[0][13] - a).cross(rows[3][12] - a).z * sz > 0.0

# one half of a great door: boards up to the arch, straps and nails across them. s: which half, from its middle outward
func _leaf(s: float, open: float, spring: float, rise: float, z: float) -> void:
	var boards := maxi(5, int(open / 0.27))
	for k in boards:
		var x0 := open * k / boards
		var x1 := open * (k + 1) / boards
		var head := func(x: float) -> float: return spring + rise * sqrt(maxf(0.0, 1.0 - pow(x / open, 2.0)))
		var c := []
		c.resize(8)
		var a := s * (x0 + 0.006)
		var b := s * (x1 - 0.004)
		if s < 0.0:
			a = s * (x1 - 0.004)
			b = s * (x0 + 0.006)
		for q in 8:
			var x := b if q & 1 else a
			c[q] = Vector3(x, head.call(absf(x)) if q & 2 else 0.04, z + (0.05 if q & 4 else -0.05) + r.randf_range(-0.004, 0.004))
		m.bevel = 0.010
		m.of(Mason.PLANKS, OAK_DARK * Color(1.16, 1.12, 1.08), 0.16)
		m.hexa(c)
	m.bevel = 0.006
	for y: float in [0.42, 1.25, 2.10]:
		m.of(Mason.IRON, Color(0.86, 0.80, 0.76))
		m.box(Vector3(s * open * 0.52, y, z - 0.060), Vector3(open * 0.92, 0.10, 0.018))
		m.pole([Vector3(s * open * 0.055, y, z - 0.062), Vector3(s * open * 0.01, y + 0.05, z - 0.062)], [0.02, 0.012], 5)
		for k in 9:
			m.of(Mason.IRON, Color(1.0, 0.95, 0.9))
			m.turned(Vector3(s * open * (0.10 + k * 0.105), y - 0.026, z - 0.072), [Vector2(0.004, 0.0), Vector2(0.026, 0.014), Vector2(0.026, 0.038), Vector2(0.004, 0.052)], 6)
		m.of(Mason.OAK, OAK_DARK, 0.1)
		m.box(Vector3(s * open * 0.5, y + 0.02, z + 0.085), Vector3(open * 0.96, 0.19, 0.07))
	var ring := []
	for k in 13:
		ring.append(Vector3(s * 0.26 + sin(TAU * k / 12.0) * 0.10, 1.52 + cos(TAU * k / 12.0) * 0.10, z - 0.085))
	m.of(Mason.IRON)
	m.pole(ring, ring.map(func(_q: Vector3) -> float: return 0.012), 5, false)

func _ladder() -> void:
	var high: float = p.height
	if p.broken:
		for i in 14:
			m.of(Mason.OAK, FRESH * 0.9, 0.2)
			var at := Vector3(r.randf_range(-1.1, 1.1), 0.07, r.randf_range(-1.6, 1.6))
			var a := r.randf() * TAU
			var far := r.randf_range(0.25, 1.0) * (1.0 if i < 5 else 0.4)
			m.pole([at - Vector3(cos(a), 0, sin(a)) * far, at + Vector3(cos(a), 0.05, sin(a)) * far], [0.045, 0.040] if i < 5 else [0.026, 0.024], 7)
		return
	# the rungs lie where Works.height has a climbing man's feet
	var rung := func(x: float, z: float) -> Vector3: return Vector3(x, high * (z + deep) / (deep * 2.0) - 0.03, z)
	var foot := -deep - 0.22
	var head := deep + 0.10
	for sub: float in [-0.64, 0.64]:
		for rail: float in [-0.40, 0.40]:
			var x := sub + rail
			var line := []
			for t: float in [0.0, 0.35, 0.7, 1.0]:
				line.append(rung.call(x * (1.0 - 0.02 * t), lerpf(foot, head, t)) + Vector3(0, r.randf_range(-0.02, 0.01), 0))
			m.of(Mason.OAK, FRESH * Color(0.92, 0.90, 0.88), 0.1)
			m.pole(line, [0.062, 0.058, 0.054, 0.048], 9)
		var rungs := maxi(8, int(deep * 2.0 / 0.27))
		for i in rungs:
			var z := lerpf(foot + 0.25, head - 0.12, i / (rungs - 1.0))
			m.of(Mason.OAK, FRESH, 0.14)
			m.pole([rung.call(sub - 0.47, z) + Vector3(0, r.randf_range(-0.012, 0.012), 0), rung.call(sub + 0.47, z) + Vector3(0, r.randf_range(-0.012, 0.012), 0)], [0.027, 0.025], 7)
	for t: float in [0.2, 0.55, 0.80]:
		var at: Vector3 = rung.call(0.0, lerpf(foot, head, t)) + Vector3(0, -0.07, 0.05)
		m.of(Mason.OAK, FRESH * 0.85, 0.1)
		m.pole([at + Vector3(-1.15, 0, 0), at + Vector3(1.15, 0.03, 0)], [0.036, 0.032], 7)
		for x: float in [-1.04, -0.24, 0.24, 1.04]:
			for k in 3:
				_rope(at + Vector3(x - 0.04 + k * 0.035, 0.13, -0.05), at + Vector3(x - 0.02 + k * 0.035, -0.05, 0.03), 0.011)
