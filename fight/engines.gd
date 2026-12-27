class_name Engines
extends Fieldworks
# What men push up to a keep: the ram under its roof of hides, the siege tower, and mantlets on wheels; and the ring in the
# yard they come for. Each is built about its own middle, +z toward home. One that rolls follows Works from tick to tick.

const HIDES := [Color(0.270, 0.180, 0.122), Color(0.205, 0.150, 0.116), Color(0.345, 0.262, 0.190), Color(0.140, 0.114, 0.098)]      # raw, and wetted against fire
const GREY := Color(0.94, 0.86, 0.76)          # sawn this month
const HANG := 1.52                             # how long the ropes of a ram are

var home: Transform3D
var wheels := []                               # each, and how big it is
var hung := []                                 # what swings

static func is_one(piece: Dictionary) -> bool:
	return piece.type in ["ram", "belfry"] or piece.get("belfry", false) or (piece.get("moves", false) and not piece.broken)

static func raise(piece: Dictionary) -> Node3D:
	var b := Engines.new()
	var rolls: bool = piece.get("moves", false) and not piece.broken
	b.p = piece
	b.under = Roller.new() if rolls else Node3D.new()
	b.r.seed = hash("%s %d" % [piece.type, piece.team])
	b.half = piece.half
	b.long = b.half * 2.0
	b.deep = piece.deep
	var turn: float = signf(piece.along.x * piece.across.y - piece.along.y * piece.across.x)
	b.home = Transform3D(Basis(Vector3(piece.along.x, 0, piece.along.y) * turn, Vector3.UP, Vector3(piece.across.x, 0, piece.across.y)), Vector3(piece.x, World.ground(piece.x, piece.z), piece.z))
	b.m = b._part(Vector3.ZERO)
	b.call("_docked" if piece.get("belfry", false) else "_" + piece.type)
	b.m.done(b.under, 0.0)
	for f: Array in b.flags:
		var c := b._part(f[0])
		b._flag(c, Vector3.ZERO, f[1], f[2], f[3], SIDE[piece.team], f[4])
		c.done(b.under, 0.0)
	# the whole of it moves as one
	for c: Node3D in b.under.get_children():
		c.transform = b.home.affine_inverse() * c.transform
	b.under.transform = b.home
	if rolls:
		var one: Roller = b.under
		one.p = piece
		one.at = Vector2(piece.x, piece.z)
		one.wheels = b.wheels
		one.hung = b.hung.map(func(h: Array) -> Array: return [h[0], h[0].transform, h[1]])
	return b.under

## an engine on the move: its wheels turn as far as it goes, and the ram swings for as long as men are at it
class Roller extends Node3D:
	var p: Dictionary
	var at: Vector2
	var wheels := []
	var hung := []                             # what, how it hangs at rest, and whether it is the beam
	var far := 0.0
	var blow := 0.0                            # how far through its swing
	var seen := -1.0
	var idle := 9.0

	func _process(delta: float) -> void:
		var to := Vector2(p.x, p.z)
		var was := at
		at = at.lerp(to, 1.0 - exp(-delta * 9.0)) if at.distance_to(to) < 2.5 else to
		var side := Vector3(p.along.x, 0, p.along.y) * signf(p.along.x * p.across.y - p.along.y * p.across.x)
		var back := Vector3(p.across.x, 0, p.across.y)
		var left := World.ground(at.x - side.x, at.y - side.z)
		var right := World.ground(at.x + side.x, at.y + side.z)
		var fore := World.ground(at.x - back.x * 1.6, at.y - back.z * 1.6)
		var aft := World.ground(at.x + back.x * 1.6, at.y + back.z * 1.6)
		side.y = (right - left) * 0.5
		back.y = (aft - fore) / 3.2
		transform = Transform3D(Basis(side, back.cross(side), back).orthonormalized(), Vector3(at.x, (left + right + fore + aft) * 0.25, at.y))
		far += (was - at).dot(p.across)
		for w: Array in wheels:
			w[0].rotation.x = -far / w[1]
		if hung.is_empty():
			return
		idle = 0.0 if p.get("swing", -1.0) != seen else idle + delta
		seen = p.get("swing", -1.0)
		if idle < 0.4 or blow > 0.0:
			blow += delta / 2.4
			if blow >= 1.0:
				blow = blow - 1.0 if idle < 0.4 else 0.0
		# drawn back slowly, let go, and it shudders where it strikes
		var a := 0.0
		if blow > 0.0:
			a = lerpf(-0.17, 0.32, smoothstep(0.0, 0.62, blow)) if blow < 0.62 else 0.32 - 0.49 * pow((blow - 0.62) / 0.16, 2.0) if blow < 0.78 else -0.17 + 0.05 * sin((blow - 0.78) / 0.22 * PI)
		for h: Array in hung:
			h[0].transform = h[1] * (Transform3D(Basis.IDENTITY, Vector3(0, HANG * (1.0 - cos(a)), HANG * sin(a))) if h[2] else Transform3D(Basis(Vector3.RIGHT, -a), Vector3.ZERO))

# ---------------------------------------------------------------- its parts
# a mason for something that turns or swings by itself about this place
func _part(at: Vector3) -> Mason:
	var c := _mason()
	c.base = home * Transform3D(Basis.IDENTITY, at)
	return c

func _timber(a: Vector3, b: Vector3, broad := 0.16, thick := 0.16, color := OAK_OLD, side := Vector3.ZERO) -> void:
	m.bevel = 0.012
	m.of(Mason.OAK, color, 0.14)
	m.beam(a, b, broad, thick, side)

func _board(a: Vector3, b: Vector3, broad: float, looks: Vector3, color := GREY, thick := 0.034) -> void:
	m.bevel = 0.005
	m.of(Mason.PLANKS, color, 0.24)
	m.beam(a, b, broad, thick, looks, 0.03)

# a wheel sawn from planks, with an iron tyre
func _solid(at: Vector3, big: float, thick := 0.13, flat := Basis.IDENTITY) -> void:
	var c := _part(at)
	c.frame = Transform3D(flat, Vector3.ZERO)
	var spin := Basis(Vector3.RIGHT, r.randf() * TAU)
	c.frame = c.frame * Transform3D(spin, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		var rows := []
		var where := []
		for k in 13:
			var a := PI * (k / 12.0 - 0.5)
			var y := sin(a) * big
			var z := maxf(cos(a) * big, 0.004) * s
			rows.append([Vector3(s * thick * 0.5, y, z), Vector3(s * thick * 0.5, y, 0), Vector3(s * thick * 0.5, y, -z)])
			where.append([Vector2(-z * s, -y + 3.0 * s), Vector2(0, -y + 3.0 * s), Vector2(z * s, -y + 3.0 * s)])
		c.of(Mason.PLANKS, OAK_OLD * Color(0.98, 0.92, 0.86), 0.1)
		c.sheet(rows, where)
		c.bevel = 0.008
		for y: float in [-0.44, 0.44]:
			c.of(Mason.OAK, OAK_DARK * 1.3, 0.12)
			c.box(Vector3(s * (thick * 0.5 + 0.018), 0.0, y * big), Vector3(0.036, big * 1.62, big * 0.20))
		c.of(Mason.IRON)
		for q in 8:
			c.box(Vector3(s * (thick * 0.5 + 0.040), (q % 4 - 1.5) * big * 0.42, (0.44 if q > 3 else -0.44) * big), Vector3(0.014, 0.03, 0.03))
	var ring := []
	var lies := []
	var gone := 0.0
	for o: Vector2 in [Vector2(-0.004, -0.55), Vector2(0.020, -0.52), Vector2(0.022, 0.0), Vector2(0.020, 0.52), Vector2(-0.004, 0.55)]:
		var row := []
		var place := []
		for i in 25:
			var a := TAU * i / 24.0
			row.append(Vector3(o.y * thick, cos(a) * (big + o.x), sin(a) * (big + o.x)))
			place.append(Vector2(a * big, gone))
		gone += thick * 0.3
		ring.append(row)
		lies.append(place)
	c.of(Mason.IRON, Color(0.86, 0.78, 0.70))
	c.sheet(ring, lies, true)
	c.of(Mason.OAK, OAK_DARK)
	c.pole([Vector3(-0.17, 0, 0), Vector3(-0.10, 0, 0), Vector3(0.10, 0, 0), Vector3(0.17, 0, 0)], [0.075, 0.105, 0.105, 0.075], 10)
	wheels.append([c.done(under, 0.0), big])

# a raw hide hung over something. path: the line it lies along, from one end to the other. wide: across that line, toward side
func _hide(path: Array, wide: float, side: Vector3, color: Color) -> void:
	const MANY := 15
	var rows := []
	var where := []
	var gone := 0.0
	var luck := r.randf() * 40.0
	for j in path.size():
		var at: Vector3 = path[j]
		if j:
			gone += at.distance_to(path[j - 1])
		var t := float(j) / (path.size() - 1)
		var way: Vector3 = (path[mini(j + 1, path.size() - 1)] - path[maxi(j - 1, 0)]).normalized()
		var out := way.cross(side).normalized()
		var row := []
		var place := []
		for i in MANY:
			var u := i / (MANY - 1.0) * 2.0 - 1.0
			# cut as the beast was: broad at the belly, a flap for every leg, a stump of neck and of tail
			var k := 0.86 + 0.08 * cos((t - 0.5) * 5.0) + 0.05 * sin(t * 9.0 + luck * signf(u) + luck)
			var pull := Vector3.ZERO
			if j == 0 or j == path.size() - 1:
				var far := 0.17 * smoothstep(0.50, 0.80, absf(u)) - 0.10 * smoothstep(0.80, 1.0, absf(u)) + 0.11 * smoothstep(0.30, 0.05, absf(u)) + 0.03 * sin(u * 5.0 + luck + j)
				pull = way * far * (1.0 if j else -1.0)
			row.append(at + side * u * wide * 0.5 * k + out * (0.016 * sin(u * 7.0 + j * 1.1 + luck) + 0.010 * sin(u * 15.0 - j * 0.7)) + pull)
			place.append(Vector2(u * wide * 0.5, gone) * 3.0)               # too fine to see: a skin has no weave
		rows.append(row)
		where.append(place)
	m.of(Mason.CLOTH, color, 0.12)
	m.cloth(rows, where)

# ---------------------------------------------------------------- the ram
const EAVE := Vector2(1.60, 1.84)
const RIDGE := 3.06

func _slope(s: float, t: float, off: float) -> Vector3:            # on the roof, t of the way from the eave to the ridge
	var out := Vector2(RIDGE - EAVE.y, EAVE.x).normalized() * off
	return Vector3(s * (EAVE.x * (1.0 - t) + out.x), lerpf(EAVE.y, RIDGE, t) + out.y, 0)

func _roof(s: float, whole := 1.0) -> void:
	for k in 7:
		var t := (k + 0.5) / 7.0
		var z := -2.55
		while z < 2.5:
			var on := minf(z + r.randf_range(1.5, 2.9), 2.55 + r.randf_range(-0.05, 0.05))
			if 2.55 - on < 0.6:
				on = 2.55 + r.randf_range(-0.04, 0.04)
			if r.randf() < whole:
				var q := _slope(s, t, 0.085 + r.randf_range(-0.006, 0.006))
				_board(q + Vector3(0, 0, z + 0.006), q + Vector3(0, 0, on - 0.006), 0.32, Vector3(s * (RIDGE - EAVE.y), EAVE.x, 0).normalized())
			z = on

func _ram() -> void:
	if p.broken:
		_ram_wreck()
		return
	for s: float in [-1.0, 1.0]:
		_timber(Vector3(s * 1.08, 0.68, -2.45), Vector3(s * 1.08, 0.68, 2.45), 0.20, 0.22)
		_timber(Vector3(s * 1.08, 2.10, -2.50), Vector3(s * 1.08, 2.10, 2.50), 0.17, 0.17)
		for z: float in [-2.15, -0.72, 0.72, 2.15]:
			_timber(Vector3(s * 1.08, 0.76, z), Vector3(s * 1.08, 2.04, z), 0.15, 0.15)
		for z: float in [-2.15, 2.15]:
			_timber(Vector3(s * 1.08, 1.12, z - signf(z) * 0.03), Vector3(s * 1.08, 2.02, z - signf(z) * 0.80), 0.10, 0.09)
		for k in 6:
			var z := -2.42 + k * 0.968
			_timber(_slope(s, -0.04, 0.0) + Vector3(0, 0, z), _slope(s, 1.0, 0.0) + Vector3(0, 0, z), 0.10, 0.11)
		_roof(s)
		for z: float in [-1.72, 1.72]:
			_solid(Vector3(s * 1.38, 0.47, z), 0.47)
		m.of(Mason.OAK, OAK_DARK)
		for z: float in [-1.72, 1.72]:
			m.pole([Vector3(s * 0.96, 0.50, z), Vector3(s * 1.50, 0.47, z)], [0.055, 0.050], 8)
	for z: float in [-2.30, 2.34]:
		_timber(Vector3(-1.12, 0.68, z), Vector3(1.12, 0.68, z), 0.18, 0.17)
	for z: float in [-2.15, -0.72, 0.72, 2.15]:
		_timber(Vector3(-1.2, 2.22, z), Vector3(1.2, 2.22, z), 0.13, 0.12)
	_timber(Vector3(0, RIDGE - 0.09, -2.62), Vector3(0, RIDGE - 0.09, 2.62), 0.13, 0.17)
	# its brow, boarded down to where the beam comes out
	for k in 10:
		var x := -1.26 + k * 0.28
		var top := RIDGE - absf(x) / EAVE.x * (RIDGE - EAVE.y) - 0.10
		_board(Vector3(x, 1.94 + r.randf_range(-0.05, 0.05), -2.50), Vector3(x, top, -2.50), 0.27, Vector3.FORWARD)
	# hides over the ridge, each lapping the next
	for k in 5:
		var z := -2.02 + k * 1.0 + r.randf_range(-0.10, 0.10)
		var left := r.randf_range(-0.24, 0.42)
		var right := r.randf_range(-0.24, 0.42)
		var path := []
		var off := 0.142 + 0.022 * (k % 2)
		for j in 7:
			path.append(_slope(-1.0, lerpf(left, 0.96, j / 6.0), off) + Vector3(0, 0, z))
		path.append(Vector3(0, RIDGE + off + 0.03, z))
		for j in 7:
			path.append(_slope(1.0, lerpf(0.96, right, j / 6.0), off) + Vector3(0, 0, z))
		_hide(path, r.randf_range(1.12, 1.36), Vector3(0, 0, 1), HIDES[(k * 3 + 1) % 4])
	# the tree itself, on its ropes
	var low := RIDGE - 0.28 - HANG
	var c := _part(Vector3(0, low, 0))
	_beam(c)
	hung.append([c.done(under, 0.0), true])
	for z: float in [-1.18, 1.18]:
		var rope := _part(Vector3(0, RIDGE - 0.28, z))
		rope.of(Mason.HAY, STRAW, 0.1)
		for s: float in [-1.0, 1.0]:
			rope.pole([Vector3(s * 0.10, 0.10, 0), Vector3(s * 0.19, -HANG * 0.5, 0), Vector3(s * 0.225, -HANG, 0)], [0.022, 0.022, 0.022], 6, false)
			rope.pole([Vector3(s * 0.10, 0.10, 0.05), Vector3(s * 0.20, -HANG * 0.5, 0.045), Vector3(s * 0.228, -HANG, 0.04)], [0.020, 0.020, 0.020], 6, false)
		hung.append([rope.done(under, 0.0), false])
	flags.append([Vector3(0, RIDGE - 0.1, 2.35), 1.35, 0.95, 0.55, ""])

# an oak trunk, shod with iron
func _beam(c: Mason) -> void:
	c.of(Mason.OAK, Color(0.92, 0.80, 0.66), 0.05)
	c.pole([Vector3(0, 0, 2.45), Vector3(0.01, 0.01, 1.0), Vector3(-0.01, 0, -0.8), Vector3(0, 0, -2.62)], [0.165, 0.185, 0.200, 0.205], 12)
	c.of(Mason.IRON, Color(0.92, 0.84, 0.76))
	c.pole([Vector3(0, 0, -2.42), Vector3(0, 0, -2.50), Vector3(0, 0, -2.72), Vector3(0, 0, -2.88), Vector3(0, 0, -2.96)], [0.214, 0.240, 0.246, 0.200, 0.110], 12)
	for z: float in [-2.05, -1.62, -0.30, 0.95, 2.30]:
		c.pole([Vector3(0, 0, z + 0.036), Vector3(0, 0, z - 0.036)], [0.212, 0.212], 12)
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var out := Vector3(cos(a), sin(a), 0)
		c.bevel = 0.005
		c.beam(out * 0.205 + Vector3(0, 0, -2.46), out * 0.205 + Vector3(0, 0, -1.62), 0.06, 0.014, out)
	c.of(Mason.HAY, STRAW, 0.1)                            # where it hangs, and what they haul on
	for z: float in [-1.18, -1.13, 1.18, 1.23]:
		var ring := []
		for k in 13:
			ring.append(Vector3(sin(TAU * k / 12.0) * 0.216, cos(TAU * k / 12.0) * 0.216, z))
		c.pole(ring, ring.map(func(_q: Vector3) -> float: return 0.021), 5, false)
	for z: float in [-0.9, 0.1, 0.65, 1.7]:
		for s: float in [-1.0, 1.0]:
			c.pole([Vector3(s * 0.17, 0.08, z - 0.13), Vector3(s * 0.30, -0.10, z - 0.10), Vector3(s * 0.33, -0.17, z), Vector3(s * 0.30, -0.10, z + 0.10), Vector3(s * 0.17, 0.08, z + 0.13)], [0.014, 0.014, 0.014, 0.014, 0.014], 5, false)

func _litter(many: int, wide: float, far: float, color := GREY) -> void:
	for i in many:
		var at := Vector3(r.randfn(0.0, wide * 0.5), 0.03 + 0.16 * r.randf() * r.randf(), r.randfn(0.0, far * 0.5))
		var turn := Basis.from_euler(Vector3(r.randf_range(-0.18, 0.18), r.randf() * TAU, r.randf_range(-0.12, 0.12)))
		var on := turn * Vector3(r.randf_range(0.25, 0.85), 0, 0)
		_board(at - on, at + on, r.randf_range(0.12, 0.30), turn.y, color * r.randf_range(0.8, 1.1))

# its back is broken: one side of the roof lies over the beam, the other in pieces
func _ram_wreck() -> void:
	_timber(Vector3(-1.25, 0.14, -2.2), Vector3(-0.95, 0.16, 2.5), 0.20, 0.22)
	_timber(Vector3(1.30, 0.13, -2.5), Vector3(0.80, 0.34, 2.1), 0.20, 0.22)
	for q: Array in [[-1.1, -2.0, 1.25, 0.18], [-1.0, 1.9, 1.62, -0.22], [1.15, -0.6, 0.72, 0.30], [0.9, 1.7, 1.18, 0.10]]:
		_timber(Vector3(q[0], 0.1, q[1]), Vector3(q[0] + q[3], q[2], q[1] + 0.12), 0.15, 0.15)
	var c := _part(Vector3(0.15, 0.24, 0.1))
	c.frame = Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, 0.045), Vector3.ZERO)
	_beam(c)
	c.done(under, 0.0)
	m.frame = Transform3D(Basis(Vector3.BACK, 0.46) * Basis(Vector3.UP, 0.10), Vector3(-0.35, -1.28, 0.15))
	_roof(-1.0, 0.86)
	for k in 3:
		var z := -1.5 + k * 1.35
		var path := []
		for j in 8:
			path.append(_slope(-1.0, lerpf(-0.1, 1.0, j / 7.0), 0.13) + Vector3(0, 0, z))
		_hide(path, 1.25, Vector3(0, 0, 1), HIDES[k])
	m.frame = Transform3D.IDENTITY
	_litter(34, 2.4, 3.2)
	_solid(Vector3(-1.45, 0.45, -1.6), 0.47, 0.13, Basis(Vector3.BACK, 0.20))
	_solid(Vector3(1.75, 0.09, -1.1), 0.47, 0.13, Basis(Vector3.BACK, 1.50))
	_solid(Vector3(1.55, 0.42, 1.9), 0.47, 0.13, Basis(Vector3.BACK, -0.42))

# ---------------------------------------------------------------- the siege tower
const WIDE := 1.62                             # from its middle to its corner posts
const DECK := 4.50

func _belfry() -> void:
	if p.broken:
		_belfry_wreck(-deep, 1.0)
	else:
		_tower_body(-deep, 1.0, false)

# up against the wall, which stands three hands past the middle of the ladder it has become
func _docked() -> void:
	var face := deep - Works.WALL_FACE - 0.12
	if p.broken:
		_belfry_wreck(face, -1.0)
	else:
		_tower_body(face, -1.0, true)

# z: where its front is. f: which way is back from there. down: is its bridge on the wall?
func _tower_body(z: float, f: float, down: bool) -> void:
	var at := func(x: float, y: float, d: float) -> Vector3: return Vector3(x, y, z + f * d)
	var front := Vector3(0, 0, -f)
	var climb := func(d: float) -> float: return 2.27 - d * 0.75           # as Works has a man climb
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		_timber(at.call(s * WIDE, 0.70, -0.06), at.call(s * WIDE, 0.70, 3.28), 0.24, 0.24)
		_timber(at.call(s * WIDE, 0.70, 0.12), at.call(s * (WIDE - 0.08), 5.62, 0.16), 0.20, 0.20)
		_timber(at.call(s * WIDE, 0.70, 3.08), at.call(s * (WIDE - 0.08), 5.62, 3.02), 0.20, 0.20)
		_timber(at.call(s * WIDE, 0.70, 1.60), at.call(s * WIDE, DECK, 1.60), 0.15, 0.15)
		for y: float in [2.42, DECK - 0.10]:
			_timber(at.call(s * WIDE, y, 0.0), at.call(s * WIDE, y, 3.20), 0.15, 0.15)
		_timber(at.call(s * WIDE, 0.85, 1.70), at.call(s * WIDE, 2.36, 3.00), 0.11, 0.10)
		_timber(at.call(s * WIDE, 2.55, 3.00), at.call(s * WIDE, 4.30, 1.70), 0.11, 0.10)
		# boarded in, a hand's breadth lapping the next
		var y := 0.44
		while y < 5.40:
			var short := y > 1.0 and r.randf() < 0.14
			var tilt := Basis(Vector3(0, 0, 1), -s * 0.09) * out
			var x := s * (WIDE + 0.135)
			_board(at.call(x, y + 0.13, -0.04 + r.randf_range(-0.03, 0.03)), at.call(x, y + 0.13, (r.randf_range(1.9, 2.7) if short else 3.24) + r.randf_range(-0.05, 0.05)), 0.285, tilt)
			y += 0.262
		for k in 2:
			var d := 0.86 + k * 1.52 + r.randf_range(-0.12, 0.12)
			var top := 4.72 - k * 0.30
			var path := []
			for j in 9:
				path.append(at.call(s * (WIDE + 0.200 + 0.012 * k), lerpf(top, top - r.randf_range(2.3, 2.9), j / 8.0), d))
			_hide(path, r.randf_range(1.35, 1.65), Vector3(0, 0, 1), HIDES[(k * 2 + int(s > 0.0)) % 4])
		for d: float in [0.60, 2.62]:
			_solid(at.call(s * (WIDE + 0.34), 0.53, d), 0.53, 0.15)
			m.of(Mason.OAK, OAK_DARK)
			m.pole([at.call(s * (WIDE - 0.12), 0.56, d), at.call(s * (WIDE + 0.48), 0.53, d)], [0.062, 0.056], 8)
	_timber(at.call(-WIDE, 0.70, 0.12), at.call(WIDE, 0.70, 0.12), 0.22, 0.20)
	for y: float in [2.16, DECK - 0.10]:
		_timber(at.call(-WIDE, y, 0.12), at.call(WIDE, y, 0.12), 0.17, 0.16)
	_timber(at.call(-WIDE, DECK - 0.10, 3.05), at.call(WIDE, DECK - 0.10, 3.05), 0.17, 0.16)
	_timber(at.call(-WIDE, 2.42, 3.05), at.call(WIDE, 2.42, 3.05), 0.15, 0.14)
	# its breast
	var y := 0.42
	while y < 2.10:
		_board(at.call(-WIDE - 0.14, y + 0.13, -0.05), at.call(WIDE + 0.14, y + 0.13, -0.05), 0.285, (front + Vector3(0, 0.09, 0)).normalized())
		y += 0.262
	for k in 13:                                           # the breastwork round the deck
		var x := -WIDE - 0.10 + k * (WIDE * 2.0 + 0.20) / 12.0
		var tall := 5.72 if k % 4 != 2 else 5.18
		_board(at.call(x, DECK - 0.20, -0.05), at.call(x, tall + r.randf_range(-0.04, 0.04), -0.05), 0.275, front)
	m.of(Mason.OAK, OAK_OLD, 0.1)
	for k in 11:
		_board(at.call(-WIDE, DECK + 0.02, 0.26 + k * 0.275), at.call(WIDE, DECK + 0.02, 0.26 + k * 0.275), 0.265, Vector3.UP)
	# the stair inside; on the road its foot is drawn up
	var from := 3.03 if down else 2.05
	for s: float in [-1.0, 0.0, 1.0]:
		_timber(at.call(s * 1.42, climb.call(from) - 0.12, from), at.call(s * 1.42, climb.call(0.05) - 0.12, 0.05), 0.08, 0.18, OAK_OLD, Vector3.UP)
	var steps := int(from / 0.27)
	for k in steps:
		var d := 0.13 + k * 0.27
		_board(at.call(-1.52, climb.call(d) - 0.02, d), at.call(1.52, climb.call(d) - 0.02, d), 0.25, Vector3.UP, OAK_OLD, 0.045)
	# the bridge: a gate of boards that falls on the wall
	var foot: Vector3 = at.call(0, 2.24, 0.02)
	var head: Vector3 = at.call(0, 3.02, -1.04) if down else at.call(0, 4.30, -0.12)
	var way := (head - foot).normalized()
	var face := way.cross(Vector3.RIGHT).normalized()
	if face.dot(front if not down else Vector3.UP) < 0.0:
		face = -face
	for k in 12:
		var x := -1.46 + k * 2.92 / 11.0
		_board(foot + Vector3(x, 0, 0), head + Vector3(x, 0, 0) + way * r.randf_range(-0.04, 0.05), 0.258, face)
	for t: float in [0.12, 0.5, 0.88]:
		_timber(foot.lerp(head, t) + Vector3(-1.54, 0, 0) + face * 0.05, foot.lerp(head, t) + Vector3(1.54, 0, 0) + face * 0.05, 0.10, 0.05, OAK_DARK * 1.4, face)
	for s: float in [-1.0, 1.0]:
		var pin: Vector3 = at.call(s * 1.50, 4.34, -0.10)
		var hold := foot.lerp(head, 0.92) + Vector3(s * 1.50, 0, 0) + face * 0.06
		m.of(Mason.HAY, STRAW, 0.1)
		m.pole([pin, pin.lerp(hold, 0.5) + Vector3(0, -0.10 if down else 0.0, 0), hold], [0.024, 0.024, 0.024], 6, false)
	if not down:                                           # a wet hide over the hinge, where fire would hurt most
		var path := []
		for j in 7:
			path.append(at.call(-0.35, lerpf(2.75, 1.15, j / 6.0), -0.20))
		_hide(path, 2.1, Vector3(1, 0, 0), HIDES[1])
	flags.append([at.call(WIDE - 0.22, DECK, 2.80), 3.3, 1.7, 0.90, "cross"])

func _belfry_wreck(z: float, f: float) -> void:
	var at := func(x: float, y: float, d: float) -> Vector3: return Vector3(x, y, z + f * d)
	for s: float in [-1.0, 1.0]:
		_timber(at.call(s * WIDE, 0.34, 0.0), at.call(s * (WIDE + 0.12), 0.26, 3.3), 0.24, 0.24)
		for d: float in [0.12, 1.6, 3.05]:
			_timber(at.call(s * WIDE, 0.30, d), at.call(s * (WIDE + r.randf_range(-0.35, 0.20)), r.randf_range(1.1, 2.9), d + r.randf_range(-0.25, 0.25)), 0.19, 0.19)
		var y := 0.24
		while y < 1.75:
			if r.randf() < 0.95 - y * 0.32:
				var a := r.randf_range(0.0, 1.1) * minf(1.0, y)
				_board(at.call(s * (WIDE + 0.13), y + 0.13, a), at.call(s * (WIDE + 0.13), y + 0.13 + r.randf_range(-0.10, 0.06), 3.2 - r.randf_range(0.0, 1.4) * minf(1.0, y)), 0.285, Vector3(s, 0, 0))
			y += 0.262
	for i in 9:                                            # what stood on top lies within
		var a := Vector3(r.randf_range(-1.4, 1.4), r.randf_range(0.10, 0.5), 0)
		var b := Vector3(r.randf_range(-1.7, 1.7), r.randf_range(0.5, 1.9), 0)
		_timber(at.call(a.x, a.y, r.randf_range(0.2, 3.2)), at.call(b.x, b.y, r.randf_range(-0.2, 3.6)), 0.17, 0.16)
	m.frame = Transform3D(Basis.IDENTITY, at.call(0, 0, 1.7))
	_litter(58, 2.9, 3.4)
	m.frame = Transform3D(Basis.IDENTITY, at.call(0, 0.35, 1.5))
	_litter(20, 1.6, 1.8)
	m.frame = Transform3D.IDENTITY
	for k in 3:
		var path := []
		var x := -1.0 + k * 1.05
		for j in 8:
			var d := 0.5 + k * 0.5 + j * 0.24
			path.append(at.call(x + 0.05 * j, 0.62 + 0.30 * sin(j * 0.9 + k) * (1.0 - j / 9.0), d))
		_hide(path, 1.2, Vector3(1, 0, 0), HIDES[k])
	_solid(at.call(-WIDE - 0.34, 0.50, 0.7), 0.53, 0.15, Basis(Vector3.BACK, 0.16))
	_solid(at.call(WIDE + 0.75, 0.10, 0.9), 0.53, 0.15, Basis(Vector3.BACK, 1.52))
	_solid(at.call(WIDE + 0.36, 0.47, 2.7), 0.53, 0.15, Basis(Vector3.BACK, -0.30))

# ---------------------------------------------------------------- a mantlet that rolls
func _mantlet() -> void:
	m.frame = Transform3D(Basis.IDENTITY, Vector3(0, 0.10, 0))
	super()
	m.frame = Transform3D.IDENTITY
	m.of(Mason.OAK, OAK_DARK)
	m.pole([Vector3(-1.16, 0.31, 0.24), Vector3(1.16, 0.31, 0.24)], [0.045, 0.045], 8)
	_timber(Vector3(-0.72, 1.02, 0.92), Vector3(0.72, 1.02, 0.92), 0.07, 0.07)
	for s: float in [-1.0, 1.0]:
		_timber(Vector3(s * 0.65, 1.02, 0.94), Vector3(s * 0.65, 0.92, 0.22), 0.07, 0.07)
		_solid(Vector3(s * 1.08, 0.31, 0.24), 0.31, 0.09)
	var path := []
	for j in 8:
		var y := lerpf(1.92, 0.75, j / 7.0)
		path.append(Vector3(0.18, y + 0.10, -0.075 + (y - 0.95) * 0.20))
	_hide(path, 1.25, Vector3(1, 0, 0), HIDES[int(absf(p.x)) % 4])

# ---------------------------------------------------------------- the yard
## what the storming side comes for: a ring of limewashed stones about the garrison's flag
static func yard(mid: Vector3, wide: float, team: int) -> Node3D:
	var b := Engines.new()
	b.under = Node3D.new()
	b.r.seed = 41
	var c := b._mason()
	c.frame = Transform3D(Basis.IDENTITY, Vector3(mid.x, World.ground(mid.x, mid.z), mid.z))
	c.settle = true
	c.stands = false                               # they were washed for this, and no moss is on them yet
	c.bevel = 0.035
	var many := int(TAU * wide / 0.62)
	for i in many:
		var a := TAU * (i + b.r.randf_range(-0.2, 0.2)) / many
		var size := Vector3(b.r.randf_range(0.30, 0.46), b.r.randf_range(0.20, 0.30), b.r.randf_range(0.24, 0.34))
		c.of(Mason.STONE, Color(1.50, 1.46, 1.36), 0.14)
		c.lump(Vector3(cos(a), 0, sin(a)) * (wide - 0.12 + b.r.randf_range(-0.06, 0.06)) + Vector3(0, size.y * 0.24, 0), size, Basis.from_euler(Vector3(b.r.randf_range(-0.14, 0.14), -a + PI * 0.5 + b.r.randf_range(-0.4, 0.4), b.r.randf_range(-0.14, 0.14))), 0.17)
	for i in 9:
		var a := TAU * i / 9.0
		c.of(Mason.STONE, Color(1.05, 1.0, 0.92), 0.16)
		c.lump(Vector3(cos(a) * 0.30, 0.10, sin(a) * 0.30), Vector3(0.30, 0.26, 0.26), Basis(Vector3.UP, -a + b.r.randf_range(-0.4, 0.4)), 0.16)
	c.done(b.under, 0.0)
	var f := b._mason()
	f.base = Transform3D(Basis.IDENTITY, Vector3(mid.x, World.ground(mid.x, mid.z), mid.z))
	b._flag(f, Vector3.ZERO, 6.2, 2.3, 1.25, SIDE[team], "cross")
	f.done(b.under, 0.0)
	return b.under
