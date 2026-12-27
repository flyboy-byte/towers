class_name Crafts
extends RefCounted
# What the mason, the carpenter and the wheelwright each know: walls and arches, battlements, doors, wheels and barrels,
# put together from Mason's pieces. Buildings and WorksView both send for them.

const OAK_OLD := Color(0.86, 0.84, 0.82)       # grey with weather
const OAK_DARK := Color(0.52, 0.46, 0.40)      # smoked, or kept from the rain
const OAK_NEW := Color(1.75, 1.55, 1.20)       # fresh from the axe
const BLACK := Color(0.035, 0.030, 0.026)      # a doorway with nobody at home
const PALE := Color(0.96, 0.93, 0.86)          # a dressed stone
const SIDE := [Color(0.50, 0.060, 0.042), Color(0.055, 0.110, 0.33)]        # whose cloth it is
const GOLD := Color(0.92, 0.62, 0.16)
const WIND := Vector3(0.860, 0.0, 0.510)       # as built.gdshader has it

var under: Node3D
var r := RandomNumberGenerator.new()
var stones := []                               # for Rocks: where, how mossy, how pale

func _mason() -> Mason:
	return Mason.new(r.randi())

func _place(at: Vector2, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, World.ground(at.x, at.y), at.y))

func _stone(p: Vector3, size: float, mossy := 0.6) -> void:
	var b := Basis.from_euler(Vector3(r.randf_range(-0.4, 0.4), r.randf() * TAU, r.randf_range(-0.4, 0.4)))
	stones.append([Transform3D(b.scaled_local(Vector3(size, size * r.randf_range(0.7, 1.2), size * r.randf_range(0.7, 1.15))), p), mossy, r.randf()])

# ---------------------------------------------------------------- rough walls
## a field wall along these points: two faces leaning together, and a row of rough stones set on edge along the top
func _dry_wall(m: Mason, line: PackedVector2Array, tall: float, foot := 0.68, head := 0.44) -> void:
	m.frame = Transform3D.IDENTITY
	m.skip = 0
	var gone := r.randf() * 2.0
	var n := line.size()
	var sides := [[], []]
	var places := [[], []]
	for k in 3:
		for s in 2:
			sides[s].append([])
			places[s].append([])
	var tops: Array[Vector3] = []
	for i in n:
		var p := line[i]
		var way := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
		var out := Vector2(-way.y, way.x)
		if i:
			gone += p.distance_to(line[i - 1])
		var y := World.ground(p.x, p.y)
		# frost and cattle have been at it
		var h := tall * r.randf_range(0.88, 1.06)
		if r.randf() < 0.035 and i > 1 and i < n - 2:
			h *= 0.55
			for k in 7:
				var q := p + out * r.randf_range(0.4, 1.2) * (1.0 if r.randf() < 0.6 else -1.0) + way * r.randf_range(-0.7, 0.7)
				_stone(Vector3(q.x, World.ground(q.x, q.y) + 0.02, q.y), r.randf_range(0.16, 0.36))
		tops.append(Vector3(p.x, y + h, p.y))
		var bulge := r.randf_range(-0.035, 0.05)
		for s in 2:
			var to := out * (1.0 if s else -1.0)
			var half := [foot * 0.5, lerpf(foot, head, 0.5) * 0.5 + bulge, head * 0.5]
			for k in 3:
				var high: float = [-0.25, h * 0.52, h][k]
				var q: Vector2 = p + to * half[k]
				sides[s][k].append(Vector3(q.x, y + high, q.y))
				places[s][k].append(Vector2(gone * (1.0 if s else -1.0), -high))
	m.of(Mason.DRY, Color(1.02, 1.0, 0.98))
	for s in 2:
		if s:                             # seen from outside, one face runs the other way
			for k in 3:
				sides[s][k].reverse()
				places[s][k].reverse()
		m.sheet(sides[s], places[s])
	# the ends
	for e in 2:
		var p := line[0] if e == 0 else line[n - 1]
		var q := line[1] if e == 0 else line[n - 2]
		var way := (p - q).normalized()
		m.of(Mason.ROCK, Color(1.1, 1.05, 0.98), 0.12)
		m.bevel = 0.035
		var h := 0.0
		while h < tall * 0.86:
			var k := r.randf_range(0.13, 0.24)
			var at := p - way * 0.10
			m.lump(Vector3(at.x, World.ground(p.x, p.y) + h + k * 0.5, at.y), Vector3(lerpf(foot, head, h / tall) + 0.03, k, r.randf_range(0.30, 0.42)), Basis(Vector3.UP, atan2(way.x, way.y)), 0.07)
			h += k
	# the cope
	m.bevel = 0.045
	for i in n - 1:
		var a := tops[i]
		var b := tops[i + 1]
		var long := a.distance_to(b)
		var turn := Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z))
		var x := 0.0
		while x < long:
			var thick := r.randf_range(0.09, 0.24)
			var high := r.randf_range(0.17, 0.33)
			if r.randf() > 0.03:
				m.of(Mason.ROCK, Color(1.12, 1.06, 0.98), 0.2)
				m.lump(a.lerp(b, (x + thick * 0.5) / long) + Vector3(0, high * 0.40, 0), Vector3(head + r.randf_range(-0.05, 0.08), high, thick * 1.02), turn * Basis.from_euler(Vector3(r.randf_range(-0.30, 0.10), r.randf_range(-0.12, 0.12), r.randf_range(-0.08, 0.08))), 0.17)
			x += thick

## points a stride apart between two corners
func _line(a: Vector2, b: Vector2, stride := 1.1) -> PackedVector2Array:
	var many := maxi(2, int(a.distance_to(b) / stride))
	var out := PackedVector2Array()
	for i in many + 1:
		out.append(a.lerp(b, float(i) / many) + Vector2(r.randf_range(-0.05, 0.05), r.randf_range(-0.05, 0.05)))
	return out

## broken masonry between two lines of points, outside and in: every column as high as its number, loose stones along the top
func _broken(m: Mason, outer: Array, inner: Array, highs: Array, kind: int, closed := false) -> void:
	var n := outer.size()
	var gone := 0.0
	var out_rows := []
	var out_at := []
	var in_rows := []
	var in_at := []
	var levels := [0.0, 0.12, 0.3, 0.55, 0.8, 1.0]
	for k in levels.size():
		out_rows.append([])
		out_at.append([])
		in_rows.append([])
		in_at.append([])
	for i in n:
		if i:
			gone += outer[i].distance_to(outer[i - 1])
		var stands: Vector3 = m.frame * outer[i]
		var foot := minf(-0.6, World.ground(stands.x, stands.z) - stands.y - 0.5)        # on a slope it goes down further
		for k in levels.size():
			var y := lerpf(foot, highs[i], levels[k])
			var flare := 0.42 * pow(maxf(0.0, 1.0 - (y - foot) / 2.0), 1.6)
			var o: Vector3 = outer[i]
			var q: Vector3 = inner[i]
			var to := (o - q).normalized()
			out_rows[k].append(o + to * flare + Vector3(0, y, 0))
			out_at[k].append(Vector2(gone, -y))
			in_rows[k].append(q + Vector3(0, y, 0))
			in_at[k].append(Vector2(-gone, -y))
	m.of(kind)
	m.sheet(out_rows, out_at, closed)
	for k in levels.size():
		in_rows[k].reverse()
		in_at[k].reverse()
	m.shade = 0.8
	m.sheet(in_rows, in_at, closed)
	m.shade = 1.0
	for row: Array in in_rows:
		row.reverse()
	var top: Array = out_rows[-1]
	var back: Array = in_rows[-1]
	m.of(Mason.RUBBLE, Color(0.86, 0.85, 0.82))
	m.damp = 0.7
	m.sheet([top, back], [top.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z)), back.map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z))])
	m.damp = 0.0
	if not closed:
		m.of(Mason.RUBBLE, Color(0.9, 0.89, 0.86))
		for e: int in [0, n - 1]:
			var rows := []
			var at := []
			for k in levels.size():
				var row := [out_rows[k][e], in_rows[k][e]]
				if e == 0:
					row.reverse()
				rows.append(row)
				at.append([Vector2(0.0, -row[0].y), Vector2(row[0].distance_to(row[1]), -row[1].y)])
			m.sheet(rows, at)
	# what is left of the next course or two
	m.bevel = 0.025
	for i in n - 1:
		var a: Vector3 = top[i]
		var b: Vector3 = top[i + 1]
		var c: Vector3 = back[i]
		var d: Vector3 = back[i + 1]
		var way := (b - a).normalized()
		var turn := Basis(Vector3.UP, atan2(way.x, way.z) - PI * 0.5)
		var thick := a.distance_to(c)
		var low := minf(a.y, b.y)
		for side in 2:
			var tall := r.randf_range(0.18, 0.30)
			var high := low
			var most := int(ceil((maxf(a.y, b.y) - low) / 0.25)) + (1 if r.randf() < 0.55 else 0)
			for k in most:
				if r.randf() < 0.16:
					break
				var mid := (a + b) * 0.5 if side == 0 else (c + d) * 0.5
				var in_ := ((c + d) - (a + b)).normalized() * (0.17 if side == 0 else -0.17)
				m.of(Mason.STONE, Color(0.94, 0.92, 0.88), 0.16)
				m.damp = 0.35
				m.lump(Vector3(mid.x + in_.x, high + tall * 0.5 - 0.03, mid.z + in_.z), Vector3(a.distance_to(b) * r.randf_range(0.82, 1.02), tall, minf(thick * 0.5, 0.42)), turn * Basis(Vector3.UP, r.randf_range(-0.07, 0.07)), 0.05)
				high += tall
				m.damp = 0.0

# ---------------------------------------------------------------- dressed stone
## squared stones end to end through these points: a coping, a string course, a sill
func _course(m: Mason, line: Array, across: float, high: float, color := PALE, longest := 0.75, rough := 0.025) -> void:
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var long := a.distance_to(b)
		if long < 0.05:
			continue
		var way := (b - a) / long
		var over := way.cross(Vector3.UP).normalized()
		var up := over.cross(way)
		var turn := Basis(way, up, way.cross(up))
		var cuts := [0.0]
		var many := maxi(1, roundi(long / longest))
		for k in range(1, many):
			cuts.append((k + r.randf_range(-0.22, 0.22)) / many)
		cuts.append(1.0)
		for k in many:
			m.of(Mason.STONE, color, 0.11)
			m.lump(a.lerp(b, (cuts[k] + cuts[k + 1]) * 0.5), Vector3(long * (cuts[k + 1] - cuts[k]) - 0.012, high * r.randf_range(0.96, 1.04), across * r.randf_range(0.97, 1.03)), turn, rough)

## wedge stones in half an ellipse over an opening. at: the middle of the line they spring from, out: the way the wall looks,
## half and rise: the opening, ring: how deep the stones are, proud: how far they stand out
func _arch(m: Mason, at: Vector3, out: Vector3, half: float, rise: float, ring: float, proud: float, many: int, sunk := 0.2, color := PALE) -> void:
	var side := out.cross(Vector3.UP).normalized()
	for k in many:
		var c := []
		c.resize(8)
		var deep := ring * r.randf_range(0.94, 1.06)
		var far := proud + r.randf_range(-0.008, 0.012)
		for e in 2:
			var a := PI * (1.0 - (k + (0.985 if e else 0.015)) / many)
			var foot := side * cos(a) * half + Vector3.UP * sin(a) * rise
			var n := (side * cos(a) * rise + Vector3.UP * sin(a) * half).normalized()
			for j in 2:
				for i in 2:
					c[i + 2 * j + 4 * e] = at + foot + n * deep * j + out * (far if i else -sunk)
		m.of(Mason.STONE, color, 0.13)
		m.hexa(c)

## the squared stones that hold a corner, long and short by turns. at: the corner where it leaves the ground, a and b: the ways its
## two walls look
func _quoins(m: Mason, at: Vector3, a: Vector3, b: Vector3, top: float, proud := 0.02, color := PALE, big := 0.60) -> void:
	var ta := -(b - a * a.dot(b)).normalized()             # away from the corner, along the one wall and along the other
	var tb := -(a - b * a.dot(b)).normalized()
	var tip := at + (a + b) * proud / (1.0 + a.dot(b))
	var right := a.cross(Vector3.UP).dot(b) > 0.0
	var y := at.y
	var k := r.randi() % 2
	while y < top - 0.12:
		var high := minf(r.randf_range(0.27, 0.38), top - y)
		var la := big * r.randf_range(0.9, 1.1) * (1.0 if k % 2 else 0.55)
		var lb := big * r.randf_range(0.9, 1.1) * (0.55 if k % 2 else 1.0)
		var plan := [ta * la + tb * lb, ta * la, tb * lb, Vector3.ZERO]
		if not right:
			plan = [plan[0], plan[2], plan[1], plan[3]]
		var c := []
		c.resize(8)
		for q in 4:
			for up in 2:
				var p: Vector3 = tip + plan[q]
				c[(q & 1) + 2 * up + 4 * (q >> 1)] = Vector3(p.x, y + (high - 0.012) * up, p.z)
		m.of(Mason.STONE, color, 0.12)
		m.hexa(c)
		y += high
		k += 1

## a slit to shoot through, with its dressed jambs. at: its middle, out: the way the wall looks
func _loop(m: Mason, at: Vector3, out: Vector3, tall := 1.1, cross_ := false) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	m.of(Mason.STONE, BLACK)
	m.box(at + out * 0.012, Vector3(0.10, tall, 0.04), turn)
	if cross_:
		m.box(at + out * 0.013 + Vector3(0, tall * 0.08, 0), Vector3(0.42, 0.09, 0.04), turn)
	var rows := maxi(2, roundi(tall / 0.36))
	for s: float in [-1.0, 1.0]:
		for j in rows:
			var y := (float(j) + 0.5) / rows * tall - tall * 0.5
			if cross_ and absf(y - tall * 0.08) < 0.12:
				continue
			var wide := 0.38 if j % 2 else 0.25
			m.of(Mason.STONE, PALE, 0.10)
			m.lump(at + side * s * (0.055 + wide * 0.5) + Vector3(0, y, 0) - out * 0.02, Vector3(wide, tall / rows - 0.012, 0.13), turn, 0.02)
	m.of(Mason.STONE, PALE, 0.10)
	m.lump(at + Vector3(0, tall * 0.5 + 0.12, 0) - out * 0.02, Vector3(0.62, 0.23, 0.14), turn, 0.02)
	m.lump(at - Vector3(0, tall * 0.5 + 0.09, 0) - out * 0.01, Vector3(0.52, 0.17, 0.16), turn, 0.02)

## a round-headed window of one or two lights
func _light(m: Mason, at: Vector3, out: Vector3, wide: float, tall: float, two := false) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	var many := 2 if two else 1
	var each := wide / many
	for k in many:
		var mid := at + side * (k - (many - 1) * 0.5) * each
		var half := each * 0.5 - (0.05 if two else 0.0)
		m.of(Mason.STONE, BLACK)
		m.box(mid + out * 0.010, Vector3(half * 2.0, tall, 0.04), turn)
		_dark_head(m, mid + Vector3(0, tall * 0.5, 0) + out * 0.030, out, half, half)
		_arch(m, mid + Vector3(0, tall * 0.5, 0), out, half, half, 0.17, 0.055, 5, 0.1)
	if two:
		m.of(Mason.STONE, PALE, 0.06)
		m.pole([at + out * 0.05 - Vector3(0, tall * 0.5, 0), at + out * 0.05 + Vector3(0, tall * 0.5 - 0.08, 0)], [0.055, 0.052], 8)
		m.box(at + out * 0.05 + Vector3(0, tall * 0.5 - 0.03, 0), Vector3(0.17, 0.11, 0.13), turn)
	var rows := maxi(2, roundi(tall / 0.34))
	for s: float in [-1.0, 1.0]:
		for j in rows:
			var w := 0.34 if j % 2 else 0.22
			m.of(Mason.STONE, PALE, 0.10)
			m.lump(at + side * s * (wide * 0.5 + w * 0.5) + Vector3(0, (float(j) + 0.5) / rows * tall - tall * 0.5, 0) - out * 0.015, Vector3(w, tall / rows - 0.012, 0.13), turn, 0.02)
	m.of(Mason.STONE, PALE, 0.08)
	m.lump(at - Vector3(0, tall * 0.5 + 0.07, 0) + out * 0.03, Vector3(wide + 0.5, 0.14, 0.22), turn, 0.015)

# the dark under a round head
func _dark_head(m: Mason, at: Vector3, out: Vector3, half: float, rise: float, color := BLACK, kind := Mason.STONE) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var rows := [[], []]
	var where := [[], []]
	for k in 9:
		var a := PI * k / 8.0                              # side points to the left of whoever looks at the wall
		var p := side * cos(a) * half
		var q := p + Vector3(0, maxf(0.0, sin(a)) * rise, 0)
		rows[0].append(at + p)
		rows[1].append(at + q + Vector3(0, 0.0005, 0))
		where[0].append(Vector2(p.dot(side), 0))
		where[1].append(Vector2(p.dot(side), -q.y))
	m.of(kind, color)
	m.sheet(rows, where)

## a wall-walk's outer wall between two points: breast-high, then merlon and gap by turns, all under sloping copes
func _battlement(m: Mason, a: Vector3, b: Vector3, thick: float, low: float, high: float, merlon := 1.15, gap := 0.75, kind := Mason.ASHLAR, color := Color.WHITE, gone := []) -> void:
	var long := a.distance_to(b)
	var way := (b - a) / long
	var turn := Basis(way, Vector3.UP, way.cross(Vector3.UP))
	var bevel := m.bevel
	var skip := m.skip
	m.bevel = 0.02
	var many := maxi(1, roundi((long + gap) / (merlon + gap)))
	for s: Array in _runs(long, gone):
		m.of(kind, color)
		m.skip = 1 << Mason.FOOT
		m.box(a + way * (s[0] + s[1]) * 0.5 + Vector3(0, low * 0.5 - 0.02, 0), Vector3(s[1] - s[0], low + 0.04, thick), turn)
		m.skip = skip
		var from: float = s[0]
		for k in many + 1:
			var x := merlon * 0.5 + (long - merlon) * k / maxi(1, many - 1) if many > 1 else long * 0.5
			var over: float = s[1]                             # how far the low part goes on before the next one stands up
			if k < many:
				if x - merlon * 0.5 < s[0] - 0.05 or x + merlon * 0.5 > s[1] + 0.05:
					continue
				over = x - merlon * 0.5
				m.of(kind, color, 0.04)
				m.skip = 1 << Mason.FOOT
				m.box(a + way * x + Vector3(0, low + high * 0.5 - 0.03, 0), Vector3(merlon, high + 0.06, thick), turn)
				m.skip = skip
				var top := a + way * x + Vector3(0, low + high + 0.055, 0)
				_course(m, [top - way * (merlon * 0.5 + 0.05), top + way * (merlon * 0.5 + 0.05)], thick + 0.13, 0.13, PALE, 0.62)
			if over > from + 0.08:
				var sill := a + Vector3(0, low + 0.045, 0)
				_course(m, [sill + way * from, sill + way * over], thick + 0.10, 0.11, PALE, 0.5)
			from = x + merlon * 0.5
	m.bevel = bevel

## what is left of so many metres when these stretches, [from, to], are gone
func _runs(long: float, gone: Array) -> Array:
	var runs := [[0.0, long]]
	for o: Array in gone:
		var next := []
		for s: Array in runs:
			if minf(o[0], s[1]) > s[0] + 0.15:
				next.append([s[0], minf(o[0], s[1])])
			if maxf(o[1], s[0]) < s[1] - 0.15:
				next.append([maxf(o[1], s[0]), s[1]])
		runs = next
	return runs

## staves and hoops
func _barrel(m: Mason, at: Vector3, big := 0.30, tall := 0.86) -> void:
	var b := m.bevel
	m.of(Mason.PLANKS, OAK_DARK * 1.45, 0.16)
	m.turned(at, [Vector2(big * 0.84, 0.0), Vector2(big * 0.95, tall * 0.22), Vector2(big, tall * 0.5), Vector2(big * 0.95, tall * 0.78), Vector2(big * 0.84, tall), Vector2(big * 0.76, tall), Vector2(big * 0.75, tall - 0.05), Vector2(0.01, tall - 0.05)], 14, true, 0.0, 2)
	m.of(Mason.IRON, Color(0.8, 0.72, 0.66))
	for y: float in [0.06, 0.24, 0.72, 0.90]:
		var wide := big * (1.0 - 0.16 * pow(absf(y * 2.0 - 1.0), 2.0)) + 0.004
		m.turned(at + Vector3(0, tall * y, 0), [Vector2(wide, 0.0), Vector2(wide + 0.007, 0.004), Vector2(wide + 0.007, 0.040), Vector2(wide, 0.044)], 14)
	m.bevel = b

## a flag on its pole, flying down the wind. device: a "cross" or a "pale" of another colour
func _flag(m: Mason, foot: Vector3, tall: float, long: float, deep: float, color: Color, device := "", second := GOLD) -> void:
	m.of(Mason.OAK, OAK_OLD, 0.1)
	m.pole([foot, foot + Vector3(0, tall * 0.5, 0), foot + Vector3(0, tall, 0)], [0.055, 0.050, 0.036], 7)
	m.of(Mason.IRON, Color(2.4, 1.7, 0.7))
	m.turned(foot + Vector3(0, tall - 0.01, 0), [Vector2(0.02, 0.0), Vector2(0.055, 0.03), Vector2(0.060, 0.075), Vector2(0.035, 0.12), Vector2(0.005, 0.22)], 8)
	var way := (m.base.basis * m.frame.basis).inverse() * WIND
	var cut_x: Array = {"cross": [0.0, 0.27, 0.42, 1.0], "pale": [0.0, 0.36, 0.64, 1.0]}.get(device, [0.0, 1.0])
	var cut_y: Array = {"cross": [0.0, 0.38, 0.62, 1.0]}.get(device, [0.0, 1.0])
	m.loose_at = func(p: Vector3) -> float: return clampf((p - foot).dot(way) / long, 0.0, 1.0)
	for i in cut_x.size() - 1:
		for j in cut_y.size() - 1:
			m.of(Mason.CLOTH, second if i == 1 or j == 1 else color)
			var nu := maxi(1, roundi((cut_x[i + 1] - cut_x[i]) * 14.0))
			var nv := maxi(1, roundi((cut_y[j + 1] - cut_y[j]) * 5.0))
			var rows := []
			var places := []
			for v in nv + 1:
				var row := []
				var place := []
				for u in nu + 1:
					var x := lerpf(cut_x[i], cut_x[i + 1], float(u) / nu)
					var y := lerpf(cut_y[j + 1], cut_y[j], float(v) / nv)
					# it sags away from the pole, and the fly is a little narrower than the hoist
					row.append(foot + Vector3(0, tall - 0.12 - deep * (y * (1.0 - 0.14 * x) + 0.07 * x) - 0.09 * long * x * x, 0) + way * (0.045 + x * long))
					place.append(Vector2(x * long, y * deep))
				rows.append(row)
				places.append(place)
			m.cloth(rows, places)
	m.loose_at = Callable()

# ---------------------------------------------------------------- wood and iron
## boards on a frame, straps of iron: at the foot in the middle, out: the way it looks
func _door(m: Mason, at: Vector3, out: Vector3, wide: float, tall: float, ajar := false) -> void:
	var side := out.cross(Vector3.UP).normalized()
	m.of(Mason.OAK, BLACK)
	m.box(at + Vector3(0, tall * 0.5, 0) + out * 0.01, Vector3(wide, tall, 0.04), Basis(side, Vector3.UP, side.cross(Vector3.UP)))
	m.of(Mason.PLANKS, OAK_DARK * 1.2, 0.1)
	m.bevel = 0.006
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	var leaf := at + Vector3(0, tall * 0.5, 0) + out * 0.045
	if ajar:
		leaf = at + side * wide * 0.5 + Vector3(0, tall * 0.5, 0) + (out * 0.9 - side * 0.35).normalized() * wide * 0.5
		turn = Basis(Vector3.UP, 1.15) * turn
	m.box(leaf, Vector3(wide * 0.97, tall * 0.98, 0.045), turn)
	m.of(Mason.IRON)
	for y: float in [0.2, 0.8]:
		m.box(leaf + Vector3(0, (y - 0.5) * tall, 0) + turn * Vector3(-wide * 0.06, 0, 0.028 * signf((turn * Vector3.BACK).dot(out))), Vector3(wide * 0.82, 0.05, 0.012), turn)
	m.bevel = 0.02
	m.of(Mason.OAK, OAK_DARK, 0.1)
	for s: float in [-1.0, 1.0]:
		m.beam(at + side * s * (wide * 0.5 + 0.07) + out * 0.05 - Vector3(0, 0.1, 0), at + side * s * (wide * 0.5 + 0.07) + out * 0.05 + Vector3(0, tall + 0.02, 0), 0.15, 0.13, out)
	m.beam(at - side * (wide * 0.5 + 0.2) + out * 0.05 + Vector3(0, tall + 0.08, 0), at + side * (wide * 0.5 + 0.2) + out * 0.05 + Vector3(0, tall + 0.08, 0), 0.17, 0.14, out)

func _wheel(m: Mason, at: Vector3, across: Vector3, big: float) -> void:
	var up := Vector3.UP
	var side := across.cross(up).normalized()
	up = side.cross(across).normalized()
	var spin := r.randf()
	var way := func(a: float) -> Vector3: return up * cos(a) + side * sin(a)
	m.bevel = 0.008
	# the rim: ash felloes, and a tyre of iron
	for part: Array in [[Mason.OAK, OAK_OLD, [[-0.036, -0.040], [-0.036, 0.040], [0.036, 0.040], [0.036, -0.040], [-0.036, -0.040]]], [Mason.IRON, Color.WHITE, [[0.032, -0.034], [0.046, -0.034], [0.046, 0.034], [0.032, 0.034]]]]:
		var rows := []
		var where := []
		var gone := 0.0
		var outline: Array = part[2]
		for j in outline.size():
			var o: Array = outline[j]
			if j:
				gone += Vector2(o[0], o[1]).distance_to(Vector2(outline[j - 1][0], outline[j - 1][1]))
			var row := []
			var place := []
			for i in 25:
				var a := TAU * i / 24.0
				row.append(at + way.call(a) * (big + o[0]) + across * o[1])
				place.append(Vector2(a * big, gone))
			rows.append(row)
			where.append(place)
		m.of(part[0], part[1], 0.10)
		m.sheet(rows, where, true)
	for i in 10:
		m.of(Mason.OAK, OAK_OLD, 0.12)
		m.beam(at, at + way.call(TAU * i / 10.0 + spin) * (big - 0.03), 0.055, 0.035, across)
	m.of(Mason.OAK, OAK_DARK)
	m.pole([at - across * 0.14, at - across * 0.05, at + across * 0.05, at + across * 0.14], [0.075, 0.105, 0.105, 0.07], 12)
	m.bevel = 0.02
