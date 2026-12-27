class_name Buildings
extends Crafts
# The bridges, houses, walls, fences and ruins of the nine fields. Looks only: where a wall stands and how high is World's
# business, and everything here keeps to it. Mason does the building.

static func raise(world: Node3D) -> void:
	var b := Buildings.new()
	b.under = world
	b.r.seed = World._noise_seed * 3 + World.map.hash()
	match World.map:
		"meadow":
			b._timber_bridge()
			b._farmstead(World._farm_pos)
			b._hay_barn(World._barn_pos)
			b._ruin(World._ruin_pos)
			b._wayside_cross()
		"ford":
			b._timber_bridge()
			b._ford_posts()
		"bridge":
			b._stone_bridge()
			b._ford_posts()
		"village":
			b._village()
		"keep":
			b._donjon()
		"hillfort":
			b._ringwork()
		"sunken_road":
			b._lane_posts()
		"ridge":
			b._cairns()
	b._boundaries()
	if b.stones:
		Rocks.lay(world, b.stones, b.r)

# ---------------------------------------------------------------- post and rail
func _fence(m: Mason, line: PackedVector2Array) -> void:
	m.frame = Transform3D.IDENTITY
	m.skip = 0
	m.bevel = 0.012
	var heads := []
	for p in line:
		var y := World.ground(p.x, p.y)
		var lean := Vector3(r.randf_range(-0.07, 0.07), 0, r.randf_range(-0.07, 0.07))
		var tall := r.randf_range(1.05, 1.22)
		m.of(Mason.OAK, OAK_OLD, 0.18)
		m.beam(Vector3(p.x, y - 0.3, p.y), Vector3(p.x, y + tall, p.y) + lean, r.randf_range(0.13, 0.17), r.randf_range(0.10, 0.13), Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized(), 0.14)
		heads.append([Vector3(p.x, y, p.y), lean])
	for i in heads.size() - 1:
		var a: Vector3 = heads[i][0]
		var b: Vector3 = heads[i + 1][0]
		var way := (b - a).normalized()
		for high: float in [0.34, 0.66, 0.95]:
			if r.randf() < 0.03:
				continue
			var from: Vector3 = a + heads[i][1] * high + Vector3(0, high + r.randf_range(-0.05, 0.05), 0) - way * 0.12
			var to: Vector3 = b + heads[i + 1][1] * high + Vector3(0, high + r.randf_range(-0.05, 0.05), 0) + way * 0.12
			if r.randf() < 0.03:
				to.y = b.y + 0.06                  # one end has dropped
			var mid := from.lerp(to, r.randf_range(0.4, 0.6)) + Vector3(r.randf_range(-0.03, 0.03), r.randf_range(-0.05, 0.02), r.randf_range(-0.03, 0.03))
			m.of(Mason.OAK, OAK_OLD, 0.22)
			var k := r.randf_range(0.040, 0.056)
			m.pole([from, mid, to], [k, k * 1.08, k * 0.86], 5, true, 1.35)

func _boundaries() -> void:
	var bx := World.half + 3.5
	var bz := World.edge + 1.8
	var river := World.map in ["ford", "bridge"]
	var lane := 0.0
	if World.map in ["village", "sunken_road"]:
		lane = World._sr_lane_hw + 2.0 if World.map == "sunken_road" else 5.0
	# a wall or fence is let go wherever a road, a river or a farm lies across it
	var open := func(p: Vector2) -> bool:
		if absf(p.x - World.road_x(p.y)) < 3.8:
			return true
		if river and absf(p.y) < World._river_hw() + 2.5:
			return true
		if World.map == "meadow" and absf(p.y - World.stream_z(p.x)) < World.STREAM_HALF_W + 2.2:
			return true
		return lane > 0.0 and absf(p.y) < lane
	var runs := func(a: Vector2, b: Vector2, stride: float, shut: Callable) -> Array:
		var out := []
		var now := PackedVector2Array()
		for p in _line(a, b, stride):
			if shut.call(p):
				if now.size() > 2:
					out.append(now)
				now = PackedVector2Array()
			else:
				now.append(p)
		if now.size() > 2:
			out.append(now)
		return out
	var farm := func(p: Vector2) -> bool:
		return open.call(p) or World.map == "meadow" and p.distance_to(World._farm_pos) < 9.5
	for side: Array in [[Vector2(-bx, -bz), Vector2(-bx, bz)], [Vector2(-bx, bz), Vector2(bx, bz)]]:
		var m := _mason()
		for run: PackedVector2Array in runs.call(side[0], side[1], 1.15, farm):
			_dry_wall(m, run, 0.86)
		m.done(under, 1.6)
	for side: Array in [[Vector2(bx, -bz), Vector2(bx, bz - (4.0 if World.map == "meadow" else 0.0))], [Vector2(-bx, -bz - 0.4), Vector2(bx, -bz - 0.4)]]:
		var m := _mason()
		for run: PackedVector2Array in runs.call(side[0], side[1], 2.6, open):
			_fence(m, run)
		m.done(under, 0.6)

# ---------------------------------------------------------------- roofs
## thatch a foot thick over a house whose ridge runs along z. half: from its middle to the wall, plate: how high the wall
## head is, rise: how much higher the ridge
func _thatch(m: Mason, half: float, long: float, plate: float, rise: float, out := 0.46, gable := 0.42, color := Color.WHITE) -> void:
	var slope := atan2(rise, half)
	var down := Vector2(cos(slope), -sin(slope))
	var up := Vector2(sin(slope), cos(slope))
	var thick := 0.34
	var eave := Vector2(half, plate) + down * out / cos(slope)
	var length := eave.distance_to(Vector2(0, plate + rise))
	# the outline of one side, from under the eaves up to the ridge: how far in from it, and how thick
	var profile := [[eave - down * 0.55, 0.0, 0.55], [eave, 0.02, 0.0], [eave + down * 0.05, thick * 0.45, -0.05], [eave - down * 0.06, thick * 0.92, -0.3]]
	var rows := 6
	for k in rows:
		var t := float(k + 1) / rows
		profile.append([eave - down * length * t, thick + 0.07 * sin(PI * t) + (0.06 if k == rows - 1 else 0.0), -0.3 - length * t])
	var along := maxi(6, int(long / 0.75))
	var z0 := long * 0.5 + gable
	var sag := []
	for i in along + 1:
		sag.append(-0.13 * sin(PI * i / along) + r.randf_range(-0.03, 0.03))
	m.step = 0.9
	for side: float in [1.0, -1.0]:
		var points := []
		var places := []
		var shift := r.randf() * 2.0
		for j in profile.size():
			var p: Vector2 = profile[j][0] + up * profile[j][1]
			var row := []
			var place := []
			for i in along + 1:
				var t := float(i) / along
				var edge := 1.0 if i in [0, along] else 0.0                 # the ends are combed round and down
				var q := p + up * (r.randf_range(-0.022, 0.022) - edge * (0.05 if j > 2 else -0.02)) + down * (r.randf_range(-0.035, 0.035) if j in [1, 2, 3] else 0.0)
				row.append(Vector3(q.x * side, q.y + sag[i if side > 0.0 else along - i] * clampf((q.y - plate) / rise, 0.0, 1.0), (z0 - (z0 * 2.0) * t) * side))
				place.append(Vector2((z0 * 2.0) * t + shift, -profile[j][2]) if j else Vector2((z0 * 2.0) * t + shift, -0.55))
			points.append(row)
			places.append(place)
		m.of(Mason.THATCH, color)
		m.shade = 1.0
		m.sheet(points.slice(1), places.slice(1))
		m.shade = 0.32
		m.sheet(points.slice(0, 2), places.slice(0, 2))
		# the cut ends over the gables
		for e: float in [1.0, -1.0]:
			var i := 0 if e == side else along
			var line := []
			var inner := []
			var at := []
			var at_in := []
			for j in range(1, profile.size()):
				var o: Vector3 = points[j][i]
				line.append(o)
				at.append(Vector2(o.x * 1.3, -o.y))
				var below: Vector2 = eave - down * maxf(0.0, -profile[j][2] - 0.3) if j > 3 else eave
				var q := Vector3(below.x * side, below.y + (o.y - (profile[j][0].y + up.y * profile[j][1])), o.z - e * 0.03)
				inner.append(q)
				at_in.append(Vector2(q.x * 1.3, -q.y))
			if side * e > 0.0:
				line.reverse()
				inner.reverse()
				at.reverse()
				at_in.reverse()
			m.shade = 0.8
			m.of(Mason.THATCH, color * Color(0.74, 0.72, 0.70))
			m.sheet([inner, line], [at_in, at])
			# and what is seen of it from below, where it runs out past the wall
			m.shade = 0.3
			var back := inner.map(func(q: Vector3) -> Vector3: return Vector3(q.x, q.y, e * (long * 0.5 - 0.05)))
			m.cloth([back, inner], [inner.map(func(q: Vector3) -> Vector2: return Vector2(0.0, -q.y)), inner.map(func(q: Vector3) -> Vector2: return Vector2(gable, -q.y))])
	# a second layer over the ridge, cut to a pattern and pinned down with hazel
	var cap := []
	var cap_at := []
	var top := plate + rise + thick / cos(slope)
	var lap := 0.62
	for j in 7:
		var s := (j / 3.0 - 1.0) * lap
		var row := []
		var place := []
		for i in along * 2 + 1:
			var t := i / (along * 2.0)
			var wide := s * (1.0 + (0.16 * absf(sin(t * long * 2.2)) if j in [0, 6] else 0.0))
			var lift := 0.10 if j not in [0, 6] else 0.045
			var y := top - absf(wide) * sin(slope) + lift - (0.10 if j == 3 else 0.0)
			row.append(Vector3(-wide * cos(slope), y + lerpf(sag[int(t * along)], sag[mini(int(t * along) + 1, along)], fmod(t * along, 1.0)), z0 * 1.01 - z0 * 2.02 * t))
			place.append(Vector2(z0 * 2.0 * t, s))
		cap.append(row)
		cap_at.append(place)
	m.shade = 1.0
	m.of(Mason.THATCH, color * Color(0.98, 0.93, 0.84))
	m.sheet(cap, cap_at)
	m.shade = 0.6
	for e in 2:
		var over := []
		var beneath := []
		for j in 7:
			var q: Vector3 = cap[j][0 if e == 0 else along * 2]
			over.append(q)
			beneath.append(q - Vector3(0, 0.24, (0.10 if e == 0 else -0.10)))
		if e:
			m.sheet([beneath, over], [beneath.map(func(q: Vector3) -> Vector2: return Vector2(q.x, -q.y)), over.map(func(q: Vector3) -> Vector2: return Vector2(q.x, -q.y))])
		else:
			over.reverse()
			beneath.reverse()
			m.sheet([beneath, over], [beneath.map(func(q: Vector3) -> Vector2: return Vector2(-q.x, -q.y)), over.map(func(q: Vector3) -> Vector2: return Vector2(-q.x, -q.y))])
	m.shade = 1.0
	for j in [1, 2, 4, 5]:
		m.of(Mason.OAK, OAK_DARK)
		for i in range(0, along * 2, 2):
			m.pole([cap[j][i] + Vector3(0, 0.012, 0), cap[j][i + 2] + Vector3(0, 0.012, 0)], [0.011, 0.011], 3, false)
	for j in [1, 4]:
		for i in range(0, along * 2):
			var a: Vector3 = cap[j + i % 2][i]
			var b: Vector3 = cap[j + (i + 1) % 2][i + 1]
			m.pole([a + Vector3(0, 0.016, 0), b + Vector3(0, 0.016, 0)], [0.008, 0.008], 3, false)
	m.step = 0.8

## split oak shingles on a pitched roof, or on one side of one (lean = true: from high to low toward +z)
func _shingles(m: Mason, half: float, long: float, plate: float, rise: float, out := 0.35, gable := 0.3) -> void:
	var slope := atan2(rise, half)
	var down := Vector2(cos(slope), -sin(slope))
	var up := Vector2(sin(slope), cos(slope))
	var eave := Vector2(half, plate) + down * out / cos(slope)
	var length := eave.distance_to(Vector2(0, plate + rise))
	var along := maxi(4, int(long / 0.9))
	var z0 := long * 0.5 + gable
	var sag := []
	for i in along + 1:
		sag.append(-0.09 * sin(PI * i / along) + r.randf_range(-0.02, 0.02))
	for side: float in [1.0, -1.0]:
		var points := []
		var places := []
		for j in 7:
			var t := maxf(0.0, (j - 1) / 5.0)
			var p := eave - down * length * t + up * (0.07 if j else 0.0)
			var row := []
			var place := []
			for i in along + 1:
				var x := float(i) / along
				row.append(Vector3(p.x * side, p.y + sag[i if side > 0.0 else along - i] * t + r.randf_range(-0.012, 0.012), (z0 - z0 * 2.0 * x) * side))
				place.append(Vector2(z0 * 2.0 * x, -length * t + (0.05 if j == 0 else 0.0)))
			points.append(row)
			places.append(place)
		m.of(Mason.SHINGLE)
		m.sheet(points, places)
		# boards under the edge, and a rafter foot here and there
		for e: float in [1.0, -1.0]:
			m.of(Mason.OAK, OAK_OLD, 0.1)
			m.beam(Vector3((eave.x) * side, eave.y - 0.02, z0 * e), Vector3(0, plate + rise - 0.02, z0 * e), 0.17, 0.05, Vector3(0, 0, e))
		m.of(Mason.OAK, OAK_DARK, 0.1)
		for i in along + 1:
			var z := lerpf(-long * 0.5, long * 0.5, float(i) / along)
			var foot := Vector2(half, plate) + down * (out - 0.05) / cos(slope) - up * 0.06
			var in_ := Vector2(half, plate) - down * 0.3 - up * 0.06
			m.beam(Vector3(in_.x * side, in_.y, z), Vector3(foot.x * side, foot.y, z), 0.09, 0.12, Vector3(0, 1, 0))
	m.of(Mason.OAK, OAK_OLD)
	m.beam(Vector3(0, plate + rise + 0.09, -z0), Vector3(0, plate + rise + 0.09, z0), 0.30, 0.07, Vector3.UP)

# ---------------------------------------------------------------- houses
## a run of framing on one wall: from a to b seen from outside, left to right
func _framing(m: Mason, a: Vector2, b: Vector2, low: float, high: float, bays: int, gaps := []) -> void:
	var way := (b - a).normalized()
	var out := Vector3(-way.y, 0, way.x)
	var at := func(x: float, y: float) -> Vector3:
		return Vector3(a.x + way.x * x, y, a.y + way.y * x)
	var long := a.distance_to(b)
	var cut := func(x: float, y: float) -> bool:
		for g: Array in gaps:
			if x > g[0] - 0.05 and x < g[1] + 0.05 and y > g[2] and y < g[3]:
				return true
		return false
	var timber := func(p: Vector3, q: Vector3, broad: float) -> void:
		m.of(Mason.OAK, OAK_DARK, 0.16)
		m.beam(p, q, broad, 0.10, out, 0.08)
	timber.call(at.call(-0.06, high - 0.09), at.call(long + 0.06, high - 0.09), 0.19)
	if gaps.is_empty():
		timber.call(at.call(-0.06, low + 0.08), at.call(long + 0.06, low + 0.08), 0.18)
	else:
		timber.call(at.call(-0.06, low + 0.08), at.call(gaps[0][0], low + 0.08), 0.18)
		timber.call(at.call(gaps[0][1], low + 0.08), at.call(long + 0.06, low + 0.08), 0.18)
	var mid := lerpf(low, high, 0.52)
	for i in bays + 1:
		var x := long * i / bays
		var lean := r.randf_range(-0.03, 0.03)
		if not cut.call(x, mid):
			timber.call(at.call(x, low), at.call(x + lean, high), 0.20 if i in [0, bays] else 0.16)
		if i == bays:
			break
		var x1 := long * (i + 1) / bays
		if not cut.call((x + x1) * 0.5, mid):
			timber.call(at.call(x, mid + r.randf_range(-0.03, 0.03)), at.call(x1, mid + r.randf_range(-0.03, 0.03)), 0.13)
			if long / bays > 1.25:
				timber.call(at.call((x + x1) * 0.5 + r.randf_range(-0.06, 0.06), low), at.call((x + x1) * 0.5, high), 0.12)
	# braces that keep it from racking, bent as the branch grew
	for e in 2:
		var x := 0.0 if e == 0 else long
		var to := (long / bays * 0.92) * (1.0 if e == 0 else -1.0)
		var foot: Vector3 = at.call(x, high - 0.15)
		var tip: Vector3 = at.call(x + to, low + 0.14)
		var bow: Vector3 = foot.lerp(tip, 0.5) + (at.call(x, low) - foot).normalized() * 0.13
		timber.call(foot, bow, 0.14)
		timber.call(bow, tip, 0.14)

func _window(m: Mason, at: Vector3, out: Vector3, wide: float, tall: float) -> void:
	var side := out.cross(Vector3.UP).normalized()
	var turn := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	m.of(Mason.OAK, BLACK)
	m.box(at + out * 0.012, Vector3(wide, tall, 0.04), turn)
	m.of(Mason.OAK, OAK_DARK, 0.12)
	for s: float in [-1.0, 1.0]:
		m.beam(at + side * s * wide * 0.5 + out * 0.04 - Vector3(0, tall * 0.5 + 0.05, 0), at + side * s * wide * 0.5 + out * 0.04 + Vector3(0, tall * 0.5 + 0.05, 0), 0.09, 0.09, out)
		m.beam(at - side * (wide * 0.5 + 0.09) + out * 0.045 + Vector3(0, s * tall * 0.5, 0), at + side * (wide * 0.5 + 0.09) + out * 0.045 + Vector3(0, s * tall * 0.5, 0), 0.10, 0.11, out)
	m.bevel = 0.005
	for k in 3:
		m.beam(at + side * wide * (k * 0.25 - 0.25) + out * 0.03 - Vector3(0, tall * 0.5, 0), at + side * wide * (k * 0.25 - 0.25) + out * 0.03 + Vector3(0, tall * 0.5, 0), 0.035, 0.035, (out + side).normalized())
	# the shutter, thrown back against the wall
	m.of(Mason.PLANKS, OAK_DARK * 1.25, 0.15)
	m.box(at + side * (wide + 0.02) + out * 0.05, Vector3(wide * 0.94, tall * 1.02, 0.035), turn)
	m.of(Mason.OAK, OAK_DARK)
	for s: float in [-0.3, 0.3]:
		m.box(at + side * (wide + 0.02) + out * 0.078 + Vector3(0, s * tall, 0), Vector3(wide * 0.88, 0.07, 0.025), turn)
	m.bevel = 0.02

func _chimney(m: Mason, at: Vector3, wide: Vector2, top: float) -> void:
	m.of(Mason.RUBBLE)
	m.bevel = 0.0
	m.skip = 1 << Mason.FOOT
	m.box(Vector3(at.x, (at.y + top) * 0.5, at.z), Vector3(wide.x, top - at.y, wide.y))
	m.skip = 0
	m.bevel = 0.03
	m.of(Mason.STONE, Color(0.86, 0.84, 0.80), 0.1)
	m.box(Vector3(at.x, top + 0.05, at.z), Vector3(wide.x + 0.16, 0.11, wide.y + 0.16))
	for s: float in [-1.0, 1.0]:
		m.lump(Vector3(at.x + s * wide.x * 0.36, top + 0.21, at.z), Vector3(0.24, 0.22, wide.y * 0.9), Basis.IDENTITY, 0.05)
	m.of(Mason.STONE, Color(0.8, 0.8, 0.77), 0.1)
	m.lump(Vector3(at.x, top + 0.37, at.z), Vector3(wide.x + 0.05, 0.09, wide.y), Basis(Vector3.BACK, 0.05), 0.04)

# split logs against a wall: from this end, along, how many across and high
func _woodpile(m: Mason, at: Vector3, along: Vector3, out: Vector3, long: float, high: float) -> void:
	var y := 0.09
	var row := 0
	while y < high:
		var x := (row % 2) * 0.08
		while x < long - y * 0.25:
			var k := r.randf_range(0.055, 0.092)
			m.of(Mason.OAK, OAK_OLD * Color(0.80, 0.78, 0.76), 0.25)
			var p := at + along * (x + y * 0.12) + Vector3(0, y, 0) + out * r.randf_range(-0.02, 0.03)
			m.pole([p, p + out * r.randf_range(0.30, 0.36)], [k, k * 0.97], 6)
			x += k * 2.0 + 0.012
		y += 0.145
		row += 1

## stone to the knee, oak and plaster above, thatch over all. The ridge runs along z and the door looks to +x
func _cottage(m: Mason, w: float, d: float, variant: int) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	var foot := 0.72
	var plate := 2.72
	var rise := hx * 1.12
	m.shade_at = func(p: Vector3) -> float:
		return lerpf(1.0, 0.62, smoothstep(plate - 1.1, plate, p.y) * float(absf(p.x) > hx - 0.05))
	m.bevel = 0.0
	m.skip = 1 << Mason.FOOT
	m.of(Mason.RUBBLE)
	m.box(Vector3(0, foot * 0.5 - 0.6, 0), Vector3(w + 0.16, foot + 1.2, d + 0.16))
	var wash: Color = [Color(1.34, 1.30, 1.20), Color(1.22, 1.08, 0.88), Color(1.40, 1.37, 1.30), Color(1.16, 1.10, 1.00)][r.randi() % 4]
	m.of(Mason.PLASTER, wash)
	m.bevel = 0.0
	m.step = 0.6
	m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
	m.box(Vector3(0, (foot + plate) * 0.5, 0), Vector3(w - 0.03, plate - foot, d - 0.03))
	m.skip = 0
	# the gables
	for s: float in [1.0, -1.0]:
		var z := s * (hz - 0.015)
		var a := Vector3(-hx * s, plate, z)
		var b := Vector3(hx * s, plate, z)
		var tip := Vector3(0, plate + rise, z)
		m.of(Mason.PLASTER, wash)
		m._face([a, b, tip, tip], 5, 5, 0.0, 0.0, Mason.PLASTER, Vector3(s, 0, 0), Vector3.DOWN, Vector2.ZERO)
		var out := Vector3(0, 0, s)
		m.bevel = 0.02
		var timber := func(p: Vector3, q: Vector3, broad: float) -> void:
			m.of(Mason.OAK, OAK_DARK, 0.16)
			m.beam(p + out * 0.02, q + out * 0.02, broad, 0.10, out, 0.08)
		var collar := plate + rise * 0.46
		var in_ := hx * 0.54
		timber.call(Vector3(-in_, collar, z), Vector3(in_, collar, z), 0.17)
		timber.call(Vector3(0, plate, z), Vector3(0, collar, z), 0.16)
		for e: float in [-1.0, 1.0]:
			timber.call(Vector3(e * hx, plate - 0.05, z), Vector3(e * 0.05, plate + rise - 0.08, z), 0.19)
			timber.call(Vector3(e * hx * 0.5, plate, z), Vector3(e * hx * 0.5, plate + rise * 0.5, z), 0.13)
			timber.call(Vector3(e * 0.08, plate + 0.1, z), Vector3(e * in_ * 0.85, collar - 0.05, z), 0.12)
		timber.call(Vector3(0, collar, z), Vector3(0, plate + rise - 0.2, z), 0.12)
	# the frame, wall by wall
	var door := Vector2(hz - 0.10 - 0.52, hz - 0.10 + 0.52) if variant % 2 else Vector2(hz - 0.52, hz + 0.52)
	_framing(m, Vector2(hx, hz), Vector2(hx, -hz), foot, plate, 4, [[door.x, door.y, 0.0, 2.3]])
	_framing(m, Vector2(-hx, -hz), Vector2(-hx, hz), foot, plate, 4)
	_framing(m, Vector2(-hx, hz), Vector2(hx, hz), foot, plate, 3)
	_framing(m, Vector2(hx, -hz), Vector2(-hx, -hz), foot, plate, 3)
	_door(m, Vector3(hx + 0.09, 0.0, hz - (door.x + door.y) * 0.5), Vector3.RIGHT, 0.94, 1.92, r.randf() < 0.3)
	for z: float in [-d * 0.27, d * 0.27]:
		_window(m, Vector3(hx + 0.03, 1.72, z), Vector3.RIGHT, 0.58, 0.62)
	_window(m, Vector3(-hx * 0.3, 1.75, hz + 0.03), Vector3.BACK, 0.5, 0.55)
	m.of(Mason.STONE, Color(0.8, 0.78, 0.74), 0.08)
	m.lump(Vector3(hx + 0.38, 0.03, hz - (door.x + door.y) * 0.5), Vector3(0.62, 0.17, 1.25), Basis.IDENTITY, 0.05)
	m.shade_at = Callable()
	_thatch(m, hx, d, plate, rise, 0.46, 0.42, Color(1.0, 0.98, 0.94) if variant % 2 == 0 else Color(0.82, 0.80, 0.76))
	if variant % 2:
		_chimney(m, Vector3(-hx * 0.72, 1.0, -hz * 0.72), Vector2(0.85, 0.95), plate + rise + 0.75)
	else:
		_woodpile(m, Vector3(-hx - 0.08, 0.0, -hz * 0.55), Vector3.BACK, Vector3.LEFT, 1.7, 0.95)

func _haycock(m: Mason, at: Vector3, wide: float, tall: float) -> void:
	m.of(Mason.HAY, Color(1.0, 0.97, 0.92), 0.08)
	m.turned(at, [Vector2(wide * 0.93, -0.15), Vector2(wide * 1.02, tall * 0.12), Vector2(wide * 0.98, tall * 0.32), Vector2(wide * 0.80, tall * 0.56), Vector2(wide * 0.52, tall * 0.78), Vector2(wide * 0.22, tall * 0.94), Vector2(0.03, tall * 1.02)], 20, false, 0.07, 1, 0.07)
	m.of(Mason.OAK, OAK_OLD)
	m.pole([at + Vector3(0, tall * 0.9, 0), at + Vector3(0.03, tall * 1.02 + 0.45, 0.02)], [0.035, 0.028], 6)

func _cart(m: Mason, load: bool) -> void:
	m.bevel = 0.01
	m.of(Mason.OAK, OAK_OLD, 0.1)
	for s: float in [-0.42, 0.42]:
		m.beam(Vector3(s, 0.72, -1.25), Vector3(s, 0.72, 1.3), 0.09, 0.11, Vector3.UP)
		m.pole([Vector3(s, 0.72, 1.2), Vector3(s * 0.95, 0.60, 2.1), Vector3(s * 0.9, 0.26, 2.95)], [0.045, 0.042, 0.03], 6)
	m.beam(Vector3(-0.72, 0.62, 0), Vector3(0.72, 0.62, 0), 0.11, 0.11, Vector3.UP)
	for i in 6:
		m.of(Mason.OAK, OAK_OLD, 0.2)
		m.box(Vector3(-0.525 + i * 0.21, 0.80, 0.0), Vector3(0.20, 0.035, 2.5))
	for s: float in [-1.0, 1.0]:
		for k in 5:
			m.of(Mason.OAK, OAK_OLD, 0.15)
			m.beam(Vector3(s * 0.62, 0.76, -1.15 + k * 0.575), Vector3(s * 0.72, 1.35, -1.15 + k * 0.575), 0.05, 0.05, Vector3(s, 0, 0))
		for y: float in [0.95, 1.13, 1.31]:
			m.of(Mason.OAK, OAK_OLD, 0.2)
			m.beam(Vector3(s * (0.615 + (y - 0.76) * 0.17), y, -1.25), Vector3(s * (0.615 + (y - 0.76) * 0.17), y, 1.25), 0.13, 0.025, Vector3(s, 0, 0))
		_wheel(m, Vector3(s * 0.80, 0.62, 0), Vector3(s, 0, 0), 0.62)
	if load:
		m.of(Mason.HAY)
		var rows := []
		var at := []
		for j in 7:
			var a := PI * j / 6.0
			var row := []
			var place := []
			for i in 8:
				var z := 1.25 - i * 2.5 / 7.0
				row.append(Vector3(cos(a) * (0.74 + r.randf_range(-0.06, 0.06)), 0.95 + sin(a) * (0.85 + r.randf_range(-0.09, 0.09)) * (1.0 - 0.35 * absf(i - 3.5) / 3.5), z * (1.0 + r.randf_range(-0.05, 0.05))))
				place.append(Vector2(i * 0.36, j * 0.4))
			rows.append(row)
			at.append(place)
		m.sheet(rows, at)
		for e in 2:
			var ring := []
			var where := []
			var mids := []
			var mid_at := []
			for j in 7:
				var p: Vector3 = rows[j][0 if e == 0 else 7]
				ring.append(p)
				where.append(Vector2(p.x, -p.y))
				mids.append(Vector3(0, 1.0, p.z + (0.12 if e == 0 else -0.12)))
				mid_at.append(Vector2(0, -1.0))
			if e:
				ring.reverse()
				where.reverse()
			m.sheet([mids, ring], [mid_at, where]) if e else m.sheet([ring, mids], [where, mid_at])

func _farmstead(pos: Vector2) -> void:
	var m := _mason()
	m.base = Transform3D.IDENTITY
	m.frame = _place(pos, 1.32)
	_cottage(m, 5.3, 8.2, 1)
	# a byre against the gable, boarded, under shingles
	m.frame = _place(pos, 1.32) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.3, 0, 5.62))
	_byre(m, 2.9, 3.6)
	var cart := _place(pos, 1.32) * Transform3D(Basis(Vector3.UP, 0.45), Vector3(5.6, 0, -1.8))
	m.frame = Transform3D(cart.basis, Vector3(cart.origin.x, World.ground(cart.origin.x, cart.origin.z), cart.origin.z))
	_cart(m, true)
	m.frame = _place(pos, 1.32)
	for p: Vector3 in [Vector3(3.4, 0, 5.6), Vector3(5.6, 0, 6.0)]:
		var w := m.frame * p
		_haycock(m, Vector3(p.x, World.ground(w.x, w.z) - m.frame.origin.y, p.z), r.randf_range(0.95, 1.15), r.randf_range(1.8, 2.2))
	m.done(under, 2.4)
	var yard := [Vector2(6.8, -5.5), Vector2(8.5, -2.5), Vector2(8.5, 4.5), Vector2(5.5, 8.2), Vector2(-3.5, 8.2), Vector2(-5.5, 4.0), Vector2(-5.2, -5.8), Vector2(2.5, -6.2)]
	var root := _place(pos, 1.32)
	var w := _mason()
	var line := PackedVector2Array()
	for i in range(2, yard.size() + 2):
		var a: Vector3 = root * Vector3(yard[i % yard.size()].x, 0, yard[i % yard.size()].y)
		var b: Vector3 = root * Vector3(yard[(i + 1) % yard.size()].x, 0, yard[(i + 1) % yard.size()].y)
		if i == yard.size() + 1:
			line.append(Vector2(a.x, a.z))
			break
		line.append_array(_line(Vector2(a.x, a.z), Vector2(b.x, b.z)).slice(0, -1))
	_dry_wall(w, line, 0.80, 0.62, 0.40)
	w.done(under, 1.6)

# boards on posts, half open to the front (+x), shingles over it
func _byre(m: Mason, w: float, d: float) -> void:
	var hx := w * 0.5
	var hz := d * 0.5
	var plate := 2.1
	var rise := hx * 0.85
	m.skip = 1 << Mason.FOOT
	m.of(Mason.RUBBLE)
	m.box(Vector3(0, -0.4, 0), Vector3(w + 0.1, 1.5, d + 0.1))
	m.of(Mason.PLANKS, Color(0.92, 0.90, 0.88))
	m.bevel = 0.0
	m.shade_at = func(p: Vector3) -> float: return lerpf(1.0, 0.6, smoothstep(plate - 0.9, plate, p.y))
	m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
	m.boarded = true
	m.box(Vector3(0, (0.35 + plate) * 0.5, 0), Vector3(w, plate - 0.35, d))
	m.boarded = false
	m.skip = 0
	for s: float in [1.0, -1.0]:
		var tip := Vector3(0, plate + rise, s * hz)
		m._face([Vector3(-hx * s, plate, s * hz), Vector3(hx * s, plate, s * hz), tip, tip], 3, 3, 0.0, 0.0, Mason.PLANKS, Vector3(s, 0, 0), Vector3.DOWN, Vector2.ZERO)
	m.bevel = 0.02
	for x: float in [-hx, hx]:
		for z: float in [-hz, 0.0, hz]:
			m.of(Mason.OAK, OAK_OLD, 0.12)
			m.beam(Vector3(x, 0.2, z), Vector3(x, plate, z), 0.17, 0.17, Vector3(signf(x), 0, 0))
	m.of(Mason.OAK, BLACK)
	m.box(Vector3(hx + 0.01, 1.05, -hz * 0.48), Vector3(0.03, 1.75, hz * 0.8))
	m.shade_at = Callable()
	_shingles(m, hx, d, plate, rise)

func _hay_barn(pos: Vector2) -> void:
	var m := _mason()
	m.frame = _place(pos, -0.42)
	var hx := 2.0
	var hz := 2.75
	var plate := 2.9
	var rise := 2.1
	m.skip = 1 << Mason.FOOT
	m.of(Mason.RUBBLE)
	m.box(Vector3(0, -0.25, 0), Vector3(4.2, 1.7, 5.8))
	m.of(Mason.PLANKS, Color(0.95, 0.93, 0.91))
	m.shade_at = func(p: Vector3) -> float: return lerpf(1.0, 0.6, smoothstep(plate - 0.9, plate, p.y))
	m.bevel = 0.0
	m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
	m.boarded = true
	m.box(Vector3(0, (0.6 + plate) * 0.5, 0), Vector3(hx * 2.0, plate - 0.6, hz * 2.0))
	m.boarded = false
	m.skip = 0
	for s: float in [1.0, -1.0]:
		var tip := Vector3(0, plate + rise, s * hz)
		m._face([Vector3(-hx * s, plate, s * hz), Vector3(hx * s, plate, s * hz), tip, tip], 4, 4, 0.0, 0.0, Mason.PLANKS, Vector3(s, 0, 0), Vector3.DOWN, Vector2.ZERO)
	m.bevel = 0.02
	for x: float in [-hx, hx]:
		for k in 4:
			m.of(Mason.OAK, OAK_OLD, 0.12)
			m.beam(Vector3(x * 1.015, 0.5, lerpf(-hz, hz, k / 3.0)), Vector3(x * 1.015, plate, lerpf(-hz, hz, k / 3.0)), 0.18, 0.14, Vector3(signf(x), 0, 0))
		m.beam(Vector3(x * 1.02, plate - 0.06, -hz - 0.1), Vector3(x * 1.02, plate - 0.06, hz + 0.1), 0.18, 0.14, Vector3(signf(x), 0, 0))
	# the great doors stand open on the dark, hay spilling out
	m.of(Mason.OAK, BLACK)
	m.box(Vector3(0, 1.55, hz + 0.012), Vector3(1.9, 2.3, 0.03))
	m.of(Mason.PLANKS, OAK_DARK * 1.3)
	m.box(Vector3(-1.32, 1.5, hz + 0.42), Vector3(0.98, 2.25, 0.05), Basis(Vector3.UP, 1.0))
	m.box(Vector3(1.40, 1.5, hz + 0.32), Vector3(0.98, 2.25, 0.05), Basis(Vector3.UP, -0.7))
	m.of(Mason.OAK, OAK_OLD)
	m.beam(Vector3(-1.1, 2.78, hz + 0.05), Vector3(1.1, 2.78, hz + 0.05), 0.2, 0.14, Vector3.BACK)
	m.shade_at = Callable()
	_thatch(m, hx, hz * 2.0, plate, rise, 0.42, 0.38, Color(0.92, 0.90, 0.86))
	for p: Vector3 in [Vector3(3.6, 0, -1.2), Vector3(4.6, 0, 1.2)]:
		var w := m.frame * p
		_haycock(m, Vector3(p.x, World.ground(w.x, w.z) - m.frame.origin.y, p.z), r.randf_range(1.15, 1.3), r.randf_range(2.3, 2.7))
	m.done(under, 2.2)

func _ruin(pos: Vector2) -> void:
	var m := _mason()
	m.frame = _place(pos, 0.55)
	m.step = 0.6
	var corners := [7.4, 8.2, 6.1, 3.4, 1.9, 4.3, 6.8, 7.9]
	var n := 44
	var outer := []
	var inner := []
	var highs := []
	for i in n + 1:
		# seen from outside the tower runs to the right as this angle falls
		var t := 8.0 * (n - i % n) / n
		var k := int(t) % 8
		var h := lerpf(corners[k], corners[(k + 1) % 8], smoothstep(0.25, 0.75, fmod(t, 1.0))) + r.randf_range(-0.35, 0.35)
		var a := TAU * t / 8.0
		outer.append(Vector3(cos(a) * 3.12, 0, sin(a) * 3.12))
		inner.append(Vector3(cos(a) * 1.98, 0, sin(a) * 1.98))
		highs.append(h if i < n else highs[0])
	_broken(m, outer, inner, highs, Mason.ASHLAR, true)
	# loops for a bowman, and a hole for every beam of the floor that burned
	for k: Array in [[0.35, 2.6], [1.5, 4.6], [5.9, 2.8], [7.0, 5.4]]:
		var a: float = TAU * k[0] / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		var at := out * 3.13 + Vector3(0, k[1], 0)
		m.of(Mason.STONE, BLACK)
		m.box(at, Vector3(0.10, 1.05, 0.05), Basis(side, Vector3.UP, side.cross(Vector3.UP)))
		m.of(Mason.STONE, Color(1.02, 1.0, 0.95), 0.08)
		for s: float in [-1.0, 1.0]:
			for j in 3:
				m.lump(at + side * s * (0.20 if j % 2 else 0.24) + Vector3(0, (j - 1) * 0.37, 0) - out * 0.02, Vector3(0.30 if j % 2 else 0.38, 0.35, 0.12), Basis(side, Vector3.UP, side.cross(Vector3.UP)), 0.02)
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		var out := Vector3(cos(a), 0, sin(a))
		m.of(Mason.STONE, BLACK)
		m.box(out * 1.985 + Vector3(0, 3.1, 0), Vector3(0.24, 0.26, 0.05), Basis(Vector3.UP, -a + PI * 0.5))
	# the hall that leaned on it
	var part := func(at: Vector3, yaw: float, long: float, thick: float, tops: Array) -> void:
		m.frame = _place(pos, 0.55) * Transform3D(Basis(Vector3.UP, yaw), at)
		var many := maxi(3, int(long / 0.42))
		var a := []
		var b := []
		var h := []
		for i in many + 1:
			var x := lerpf(-long * 0.5, long * 0.5, float(i) / many)
			a.append(Vector3(x, 0, thick * 0.5))
			b.append(Vector3(x, 0, -thick * 0.5))
			var t := float(i) / many * (tops.size() - 1)
			h.append(lerpf(tops[int(t)], tops[mini(int(t) + 1, tops.size() - 1)], fmod(t, 1.0)) + r.randf_range(-0.2, 0.2))
		_broken(m, a, b, h, Mason.RUBBLE)
	part.call(Vector3(4.5, 0, -2.5), 0.65, 3.8, 0.85, [2.1, 2.4, 1.2, 0.5])
	part.call(Vector3(-3.2, 0, -4.8), -0.35, 3.4, 0.8, [0.6, 1.3, 1.9, 1.7])
	part.call(Vector3(-5.2, 0, 2.0), 0.2, 1.05, 0.95, [4.2, 4.5, 3.9])
	m.done(under, 1.2)
	var root := _place(pos, 0.55)
	for i in 70:
		var a := r.randf_range(0.6, 3.9)
		var far := 2.2 + absf(r.randfn(0.0, 2.0))
		var p := root * Vector3(cos(a) * far, 0, sin(a) * far)
		_stone(Vector3(p.x, World.ground(p.x, p.z) + 0.03, p.z), r.randf_range(0.16, 0.62) * (1.0 if far < 4.5 else 0.7), 0.7)
	var f := _mason()
	f.bevel = 0.03
	for i in 26:
		var a := r.randf_range(0.8, 3.6)
		var far := r.randf_range(3.3, 6.8)
		var p := root * Vector3(cos(a) * far, 0, sin(a) * far)
		f.of(Mason.STONE, Color(0.92, 0.90, 0.86), 0.16)
		f.damp = 0.5
		f.lump(Vector3(p.x, World.ground(p.x, p.z) + 0.08, p.z), Vector3(r.randf_range(0.35, 0.75), r.randf_range(0.22, 0.34), r.randf_range(0.28, 0.45)), Basis.from_euler(Vector3(r.randf_range(-0.35, 0.35), r.randf() * TAU, r.randf_range(-0.35, 0.35))), 0.07)
	f.done(under, 0.6)

func _wayside_cross() -> void:
	var z := World.edge + 4.2
	var m := _mason()
	m.frame = _place(Vector2(World.road_x(z) - 3.6, z), 0.25)
	m.of(Mason.STONE, Color(0.86, 0.85, 0.80))
	m.damp = 0.5
	m.lump(Vector3(0, 0.0, 0), Vector3(1.35, 0.44, 1.35), Basis.IDENTITY, 0.03)
	m.lump(Vector3(0, 0.33, 0), Vector3(0.88, 0.34, 0.88), Basis(Vector3.UP, 0.04), 0.03)
	m.damp = 0.3
	m.bevel = 0.05
	m.beam(Vector3(0, 0.4, 0), Vector3(0.03, 2.35, 0.02), 0.27, 0.22, Vector3.BACK, 0.05)
	m.beam(Vector3(-0.50, 1.76, 0.015), Vector3(0.52, 1.80, 0.015), 0.23, 0.21, Vector3.BACK, 0.05)
	m.done(under, 1.0)

# ---------------------------------------------------------------- bridges and fords
## trestles in the stream, great logs from bank to bank, cross-planks worn by carts
func _timber_bridge() -> void:
	var bc := World._bridge_center()
	var way := Vector3(World.road_x(bc.y + 1.5) - World.road_x(bc.y - 1.5), 0.0, 3.0).normalized()
	var ford := World.map == "ford"
	var m := _mason()
	m.frame = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), Vector3(bc.x, World.RIVER_Y if ford else World.STREAM_Y, bc.y))
	var wide := World.BRIDGE_HALF_W * 2.0 if ford else 4.4
	var half := World.BRIDGE_HALF_LEN if ford else 6.6
	var hump := 1.15 if ford else 1.22
	var deck := func(z: float) -> float:                    # where the logs meet the planks; men walk nine centimetres higher
		var t := z / (half - 0.5)
		return (0.69 if ford else 0.80) + (1.0 - t * t) * hump
	for s: float in [-1.0, 1.0]:
		var az := s * (half - 1.0)
		m.of(Mason.RUBBLE)
		m.step = 0.7
		m.bevel = 0.05
		m.skip = 1 << Mason.FOOT
		m.box(Vector3(0, -0.45, az), Vector3(wide + 0.8, 2.36, 2.4))
		for e: float in [-1.0, 1.0]:
			m.box(Vector3(e * (wide * 0.5 + 0.62), -0.35, az + s * 0.9), Vector3(0.75, 2.4, 2.6), Basis(Vector3.UP, e * s * 0.5))
		m.skip = 0
		for k in 9:
			m.of(Mason.STONE, Color(0.86, 0.84, 0.80), 0.12)
			m.lump(Vector3(lerpf(-wide * 0.5 - 0.25, wide * 0.5 + 0.25, k / 8.0), 0.80, az - s * 1.02), Vector3(wide / 8.0 + 0.04, 0.24, 0.52), Basis.IDENTITY, 0.05)
	# trestles
	for z: float in ([-half * 0.42, 0.0, half * 0.42] if ford else [-half * 0.33, half * 0.33]):
		var top: float = deck.call(z) - 0.50
		m.bevel = 0.02
		for x: float in [-wide * 0.42, 0.0, wide * 0.42]:
			m.of(Mason.OAK, OAK_DARK, 0.15)
			m.damp = 0.5
			m.pole([Vector3(x * 1.18, -2.0, z), Vector3(x * 1.06, -0.4, z), Vector3(x, top, z)], [0.17, 0.165, 0.15], 9)
		m.damp = 0.0
		m.of(Mason.OAK, OAK_OLD, 0.1)
		m.beam(Vector3(-wide * 0.5 - 0.15, top + 0.09, z), Vector3(wide * 0.5 + 0.15, top + 0.09, z), 0.26, 0.24, Vector3.UP)
		m.of(Mason.OAK, OAK_DARK, 0.12)
		m.beam(Vector3(-wide * 0.47, -0.25, z + 0.18), Vector3(wide * 0.40, top - 0.15, z + 0.18), 0.17, 0.07, Vector3.BACK)
		m.beam(Vector3(wide * 0.47, -0.25, z - 0.18), Vector3(-wide * 0.40, top - 0.15, z - 0.18), 0.17, 0.07, Vector3.BACK)
	# the logs it all rests on
	for x: float in [-wide * 0.42, -wide * 0.14, wide * 0.14, wide * 0.42]:
		m.of(Mason.OAK, OAK_DARK, 0.12)
		var line := []
		var thick := []
		for k in 9:
			var z := lerpf(-half + 0.7, half - 0.7, k / 8.0)
			line.append(Vector3(x, deck.call(z) - 0.27, z))
			thick.append(0.15 + 0.012 * sin(k * 2.0 + x))
		m.pole(line, thick, 8)
	# planks, no two the same width
	var z := -half + 0.32
	m.bevel = 0.014
	while z < half - 0.32:
		var k := r.randf_range(0.21, 0.36)
		var y: float = deck.call(z + k * 0.5)
		var tilt := atan2(deck.call(z + k) - deck.call(z), k)
		m.of(Mason.OAK, OAK_OLD * Color(1.06, 1.03, 0.98), 0.20)
		m.box(Vector3(r.randf_range(-0.05, 0.05), y + 0.025 + r.randf_range(-0.012, 0.012), z + k * 0.5), Vector3(wide + r.randf_range(-0.1, 0.16), 0.10, k - 0.018), Basis(Vector3.RIGHT, -tilt) * Basis(Vector3.BACK, r.randf_range(-0.006, 0.006)))
		z += k
	# a kerb each side to keep the wheels on, and rails
	for s: float in [-1.0, 1.0]:
		var x := s * (wide * 0.5 - 0.10)
		var kerb := []
		for k in 9:
			var at := lerpf(-half + 0.45, half - 0.45, k / 8.0)
			kerb.append(Vector3(x - s * 0.05, deck.call(at) + 0.15, at))
		m.of(Mason.OAK, OAK_OLD, 0.1)
		m.pole(kerb, kerb.map(func(_p: Vector3) -> float: return 0.085), 7)
		var posts := 6
		var tops := []
		for i in posts + 1:
			var at := lerpf(-half + 0.55, half - 0.55, float(i) / posts)
			var y: float = deck.call(at)
			m.of(Mason.OAK, OAK_OLD, 0.14)
			m.beam(Vector3(x + s * 0.10, y - 0.35, at), Vector3(x + s * 0.14, y + 1.10, at), 0.16, 0.14, Vector3(s, 0, 0), 0.08)
			tops.append(Vector3(x + s * 0.13, y, at))
			if i in [1, 3, 5]:                  # a strut out to a longer plank
				m.beam(Vector3(x + s * 0.55, y - 0.18, at), Vector3(x + s * 0.16, y + 0.72, at), 0.10, 0.08, Vector3.BACK)
		for i in posts:
			for high: float in [0.55, 1.02]:
				m.of(Mason.OAK, OAK_OLD, 0.18)
				var a: Vector3 = tops[i] + Vector3(0, high, 0)
				var b: Vector3 = tops[i + 1] + Vector3(0, high, 0)
				m.pole([a - (b - a) * 0.06, a.lerp(b, 0.5) + Vector3(0, 0.03, r.randf_range(-0.02, 0.02)), b + (b - a) * 0.06], [0.055, 0.058, 0.05], 6)
	m.done(under, 1.0)

func _ford_posts() -> void:
	var m := _mason()
	var deep := World._river_hw() + 1.05
	var ford := World.map == "ford"
	var half := World._ford_hw if ford else World._bmap_ford_hw
	m.damp = 0.3
	for x: float in ([-World._ford_x, World._ford_x] if ford else [World._bmap_ford_x]):
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var p := Vector2(x + sx * (half + 0.35), sz * deep)
				var y := World.ground(p.x, p.y)
				m.of(Mason.OAK, OAK_OLD, 0.12)
				m.beam(Vector3(p.x, y - 0.4, p.y), Vector3(p.x + r.randf_range(-0.06, 0.06), y + 1.75, p.y + r.randf_range(-0.06, 0.06)), 0.24, 0.22, Vector3(1, 0, 0), 0.1)
				for k in 4:
					_stone(Vector3(p.x + sx * r.randf_range(0.2, 0.8), y + 0.05, p.y + r.randf_range(-0.6, 0.6)), r.randf_range(0.25, 0.6), 0.5)
	m.done(under, 0.6)

## arches on piers that split the stream, each pier carried up past the road as a place to stand aside for a cart
func _stone_bridge() -> void:
	var m := _mason()
	m.frame = Transform3D(Basis.IDENTITY, Vector3(World._bmap_bridge_x, World.RIVER_Y, 0.0))
	var half := World._bmap_bridge_hl
	var wide := World._bmap_bridge_hw + 1.0                # to the outer face of its walls: room for a horse that turns
	var deck := func(z: float) -> float:
		var t := clampf(z / (half - 0.5), -1.0, 1.0)
		return 0.85 + (1.0 - t * t) * 1.15
	const PIER := 0.62
	const TALL := 0.84                                     # of the parapet
	const FOOT := -0.15                                    # where the arches spring from
	var bank := half - 2.0
	var piers := [0.0] if World.size_name == "small" else [-World._bmap_river_hw * 0.38, World._bmap_river_hw * 0.38]
	var spans := []
	for k in piers.size() + 1:
		spans.append([-bank if k == 0 else piers[k - 1] + PIER, bank if k == piers.size() else piers[k] - PIER])
	m.step = 0.8
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0, 0)
		# seen from outside, the wall runs to the right as z falls on the east side and as it grows on the west
		var wall := func(columns: Array) -> void:          # each: x, z, foot, head
			var rows := [[], [], [], [], []]
			var where := [[], [], [], [], []]
			var gone := 0.0
			for i in columns.size():
				var c: Array = columns[i]
				if i:
					gone += Vector2(c[0] - columns[i - 1][0], c[1] - columns[i - 1][1]).length()
				for j in 5:
					var y := lerpf(c[2], c[3], j / 4.0)
					rows[j].append(Vector3(c[0], y, c[1]))
					where[j].append(Vector2(-s * (gone + columns[0][1]), -y))
			if s > 0.0:
				for j in 5:
					rows[j].reverse()
					where[j].reverse()
			m.of(Mason.RUBBLE, Color(0.98, 0.96, 0.92))
			m.sheet(rows, where)
		for span: Array in spans:
			var c: float = (span[0] + span[1]) * 0.5
			var h: float = (span[1] - span[0]) * 0.5
			var rise := minf(h * 1.05, deck.call(c) - 0.56 - FOOT)
			var columns := []
			for i in 19:
				var a := PI * i / 18.0
				var z := c - h * cos(a)
				columns.append([s * wide, z, FOOT + rise * sin(a), deck.call(z) + TALL])
			wall.call(columns)
			_arch(m, Vector3(s * wide, FOOT, c), out, h, rise, 0.38, 0.05, roundi((h + rise) * 1.6 / 0.24), 0.3)
			if s > 0.0:                                    # the vault, seen from the water
				var rows := []
				var where := []
				var gone := 0.0
				for i in 17:
					var a := PI * clampf((i - 1) / 14.0, 0.0, 1.0)
					var p := Vector3(0, FOOT + rise * sin(a) if i in range(1, 16) else -2.2, c - h * cos(a))
					if i:
						gone += p.distance_to(rows[-1][0] * Vector3(0, 1, 1))
					var row := []
					var place := []
					for k in 9:
						var x := lerpf(-wide, wide, k / 8.0)
						row.append(p + Vector3(x, 0, 0))
						place.append(Vector2(x, gone))
					rows.append(row)
					where.append(place)
				m.of(Mason.RUBBLE, Color(0.90, 0.88, 0.84))
				m.damp = 0.35
				m.shade_at = func(p: Vector3) -> float: return lerpf(0.34, 0.85, smoothstep(wide - 2.0, wide, absf(p.x)))
				m.sheet(rows, where)
				m.shade_at = Callable()
				m.damp = 0.0
		# the piers: a sharp nose to the stream, up to the top of the wall
		for p: float in piers:
			var nose := wide + 0.98
			for e: float in [-1.0, 1.0]:
				var columns := []
				for i in 5:
					var t := i / 4.0 if e < 0.0 else 1.0 - i / 4.0
					var z := p + e * PIER * (1.0 - t)
					columns.append([s * lerpf(wide, nose, t), z, -2.2, deck.call(p) + TALL])
				wall.call(columns)
			_quoins(m, Vector3(s * nose, -1.0, p), Vector3(s * PIER, 0, 0.98).normalized(), Vector3(s * PIER, 0, -0.98).normalized(), deck.call(p) + TALL - 0.02, 0.012, PALE, 0.46)
			# a place to stand
			var floor_ := [Vector3(s * (wide - 0.5), deck.call(p), p + PIER), Vector3(s * (nose - 0.2), deck.call(p), p), Vector3(s * (wide - 0.5), deck.call(p), p - PIER)]
			if s < 0.0:
				floor_.reverse()
			m._face([floor_[0], floor_[1], floor_[2], floor_[2]], 1, 1, 0.0, 0.0, Mason.GRAVEL, Vector3.RIGHT, Vector3.BACK, Vector2.ZERO)
		# the banks: the wall goes on, then turns away from the road and sinks
		for e: float in [-1.0, 1.0]:
			var line := []
			for k in 9:
				var t := k / 8.0
				var z := lerpf(bank, half + 2.0, t)
				var x := wide + 1.15 * pow(maxf(0.0, (z - half + 0.6) / 2.6), 1.7)
				var low := smoothstep(half - 0.4, half + 2.0, z)
				line.append([s * x, z * e, -2.2, deck.call(z) + TALL * (1.0 - 0.45 * low)])
			if e < 0.0:
				line.reverse()
			wall.call(line)
		# the side toward the road, and the cope
		var inner := []
		var cope := []
		var marks := []
		var z := -half - 2.0
		while z < half + 2.01:
			marks.append(z)
			z += (half * 2.0 + 4.0) / 34.0
		for p: float in piers:
			marks = marks.filter(func(q: float) -> bool: return absf(q - p) > PIER + 0.12)
			marks.append_array([p - PIER, p, p + PIER])
		marks.sort()
		for q: float in marks:
			var x := wide
			var a := absf(q)
			var low := smoothstep(half - 0.4, half + 2.0, a)
			var top: float = deck.call(q) + TALL * (1.0 - 0.45 * low)
			if a > half - 0.6:
				x += 1.15 * pow((a - half + 0.6) / 2.6, 1.7)
			if q in piers:
				inner.append([s * (wide + 0.44), q, top])
				cope.append(Vector3(s * (wide + 0.72), top + 0.08, q))
			else:
				inner.append([s * (x - 0.42), q, top])
				cope.append(Vector3(s * (x - 0.21), top + 0.08, q))
		var rows := [[], [], []]
		var where := [[], [], []]
		for c: Array in inner:
			for j in 3:
				var y := lerpf(deck.call(c[1]) - 0.35, c[2], j / 2.0)
				rows[j].append(Vector3(c[0], y, c[1]))
				where[j].append(Vector2(s * c[1], -y))
		if s < 0.0:
			for j in 3:
				rows[j].reverse()
				where[j].reverse()
		m.of(Mason.RUBBLE, Color(0.98, 0.96, 0.92))
		m.shade = 0.85
		m.sheet(rows, where)
		m.shade = 1.0
		m.bevel = 0.03
		m.damp = 0.3
		_course(m, cope, 0.56, 0.17, Color(0.90, 0.88, 0.82), 0.62, 0.035)
		m.damp = 0.0
		# a string of stones where the road lies behind the wall
		m.bevel = 0.02
		var string := []
		for k in 25:
			var at := lerpf(-half + 0.4, half - 0.4, k / 24.0)
			string.append(Vector3(s * (wide + 0.02), deck.call(at) - 0.06, at))
		_course(m, string, 0.22, 0.14, PALE, 0.7)
		for e: float in [-1.0, 1.0]:                       # and a squat pillar at each end
			var at := Vector3(s * (wide + 1.15), 0.4, e * (half + 2.15))
			m.of(Mason.STONE, Color(0.92, 0.90, 0.85))
			m.bevel = 0.04
			m.lump(at + Vector3(0, 0.45, 0), Vector3(0.62, 1.7, 0.62), Basis.IDENTITY, 0.02)
			m.lump(at + Vector3(0, 1.36, 0), Vector3(0.76, 0.18, 0.76), Basis.IDENTITY, 0.03)
	# the road, trodden hollow
	var rows := []
	var where := []
	for k in 37:
		var z := lerpf(half + 1.9, -half - 1.9, k / 36.0)
		var row := []
		var place := []
		for i in 9:
			var x := lerpf(-1.0, 1.0, i / 8.0)
			var worn := -0.035 * exp(-pow((absf(x) * wide - 0.75) / 0.28, 2.0))
			row.append(Vector3(x * (wide - 0.16), deck.call(z) + worn + 0.02 * pow(absf(x), 6.0) + r.randf_range(-0.008, 0.008) - 0.22 * smoothstep(half - 0.1, half + 1.9, absf(z)), z))
			place.append(Vector2(row[-1].x, z))
		rows.append(row)
		where.append(place)
	m.of(Mason.GRAVEL, Color(0.92, 0.89, 0.84))
	m.stands = false
	m.sheet(rows, where)
	m.stands = true
	m.done(under, 1.0)

# ---------------------------------------------------------------- the village
func _village() -> void:
	for h: Dictionary in World._houses:
		var m := _mason()
		m.frame = _place(Vector2(h.x, h.z), h.yaw)
		_cottage(m, h.w, h.d, h.variant)
		if r.randf() < 0.7:                                # against the gable, out of everybody's way
			var side := 1.0 if r.randf() < 0.5 else -1.0
			for k in r.randi_range(1, 3):
				_barrel(m, Vector3(-h.w * 0.30 + k * 0.62, 0.0, side * (h.d * 0.5 + 0.36)), r.randf_range(0.24, 0.31), r.randf_range(0.70, 0.92))
		m.done(under, 2.4)
	for w: Dictionary in World._walls:
		var m := _mason()
		var long := maxf(w.w, w.d) * 0.5
		var way := Vector2.RIGHT if w.w > w.d else Vector2.DOWN
		_dry_wall(m, _line(Vector2(w.x, w.z) - way * long, Vector2(w.x, w.z) + way * long), 0.98, 0.70, 0.46)
		m.done(under, 1.4)

# ---------------------------------------------------------------- the great tower of the keep
func _donjon() -> void:
	var m := _mason()
	var kw := World._keep_donjon_w
	var kd := World._keep_donjon_d
	var kh := 10.5 if World.size_name == "small" else (12.5 if World.size_name == "medium" else 14.5)
	var hx := kw * 0.5
	var hz := kd * 0.5
	m.frame = _place(Vector2(0.0, World._keep_donjon_z), 0.0)
	m.step = 1.1
	m.bevel = 0.0
	m.of(Mason.ASHLAR)
	m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
	m.box(Vector3(0, kh * 0.5, 0), Vector3(kw, kh + 0.4, kd))
	# it stands on a sloping foot
	var foot := func(x: float, z: float, w: float, d: float, high: float, spread: float) -> void:
		var c := Mason.corners(Vector3(x, high * 0.5 - 0.5, z), Vector3(w, high + 1.0, d))
		for k in [0, 1, 4, 5]:
			c[k] += Vector3(spread * (1.0 if k & 1 else -1.0), 0, spread * (1.0 if k & 4 else -1.0))
		m.hexa(c)
	m.of(Mason.ASHLAR, Color(0.94, 0.93, 0.90))
	foot.call(0.0, 0.0, kw, kd, 1.5, 0.55)
	const T := 1.75                                        # how broad a corner turret is
	var top := kh + 3.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var tx := sx * (hx - T * 0.5 + 0.38)
			var tz := sz * (hz - T * 0.5 + 0.38)
			m.of(Mason.ASHLAR, Color(0.98, 0.97, 0.94))
			m.skip = (1 << Mason.FOOT) | (1 << Mason.TOP)
			m.box(Vector3(tx, top * 0.5, tz), Vector3(T, top, T))
			foot.call(tx, tz, T, T, 1.6, 0.30)
			m.skip = 0
			m.bevel = 0.018
			var c := Vector3(tx + sx * T * 0.5, 1.6, tz + sz * T * 0.5)
			_quoins(m, c, Vector3(sx, 0, 0), Vector3(0, 0, sz), top)
			_quoins(m, c - Vector3(sx * T, 0, 0), Vector3(-sx, 0, 0), Vector3(0, 0, sz), top, 0.02, PALE, 0.42)
			_quoins(m, c - Vector3(0, 0, sz * T), Vector3(sx, 0, 0), Vector3(0, 0, -sz), top, 0.02, PALE, 0.42)
			# its own small battlements over a course of stone
			var ring := [Vector3(tx - T * 0.5, top, tz + T * 0.5), Vector3(tx + T * 0.5, top, tz + T * 0.5), Vector3(tx + T * 0.5, top, tz - T * 0.5), Vector3(tx - T * 0.5, top, tz - T * 0.5)]
			m.bevel = 0.03
			for k in 4:
				var a: Vector3 = ring[k]
				var b: Vector3 = ring[(k + 1) % 4]
				_course(m, [a + (a - b).normalized() * 0.06, b + (b - a).normalized() * 0.06], 0.30, 0.20)
				var in_: Vector3 = (ring[(k + 3) % 4] - a).normalized() * 0.20
				_battlement(m, a + in_ + Vector3(0, 0.1, 0), b + in_ + Vector3(0, 0.1, 0), 0.36, 0.46, 0.52, 0.62, 0.50)
			m.of(Mason.PLANKS, OAK_DARK)
			m.box(Vector3(tx, top + 0.12, tz), Vector3(T - 0.3, 0.06, T - 0.3))
			m.bevel = 0.0
	m.skip = 0
	# courses that mark the floors, and flat piers up the long walls
	m.bevel = 0.03
	for y: float in [kh * 0.38, kh * 0.72, kh]:
		for s: float in [-1.0, 1.0]:
			_course(m, [Vector3(-hx, y, s * hz), Vector3(hx, y, s * hz)], 0.22, 0.20)
			_course(m, [Vector3(s * hx, y, -hz), Vector3(s * hx, y, hz)], 0.22, 0.20)
	for s: float in [-1.0, 1.0]:
		m.of(Mason.ASHLAR, Color(0.98, 0.97, 0.94))
		m.box(Vector3(s * hx, kh * 0.5, 0), Vector3(0.36, kh, 1.15))
		_quoins(m, Vector3(s * (hx + 0.18), 0.6, 0.575), Vector3(s, 0, 0), Vector3(0, 0, 1), kh, 0.015, PALE, 0.36)
		_quoins(m, Vector3(s * (hx + 0.18), 0.6, -0.575), Vector3(s, 0, 0), Vector3(0, 0, -1), kh, 0.015, PALE, 0.36)
	# loops low down, lights where the lord lives
	var out := Vector3.BACK
	for x: float in [-kw * 0.24, kw * 0.24]:
		_loop(m, Vector3(x, kh * 0.24, hz), out, 1.05)
		_light(m, Vector3(x, kh * 0.54, hz), out, 0.95, 1.05, true)
		_light(m, Vector3(x, kh * 0.86, hz), out, 0.52, 0.72)
	_light(m, Vector3(0, kh * 0.56, hz), out, 1.05, 1.25, true)
	for s: float in [-1.0, 1.0]:
		for z: float in [-kd * 0.24, kd * 0.24]:
			_loop(m, Vector3(s * hx, kh * 0.25, z), Vector3(s, 0, 0), 1.05)
			_light(m, Vector3(s * hx, kh * 0.55, z), Vector3(s, 0, 0), 0.52, 0.85)
			_light(m, Vector3(s * hx, kh * 0.86, z), Vector3(s, 0, 0), 0.52, 0.72)
	# the door under two rings of stone, and steps up to it
	var sill := 0.42
	var jamb := 1.95
	var at := Vector3(0, sill, hz)
	m.of(Mason.STONE, BLACK)
	m.box(at + Vector3(0, jamb * 0.5, 0.012), Vector3(1.62, jamb, 0.05))
	_dark_head(m, at + Vector3(0, jamb, 0.04), out, 0.81, 0.81)
	m.bevel = 0.006
	m.of(Mason.PLANKS, OAK_DARK * 1.1)
	m.box(at + Vector3(0, jamb * 0.5, 0.06), Vector3(1.56, jamb, 0.06))
	_dark_head(m, at + Vector3(0, jamb, 0.092), out, 0.78, 0.78, OAK_DARK * 1.1, Mason.PLANKS)
	m.of(Mason.IRON)
	for y: float in [0.35, 1.05, 1.80]:
		m.box(at + Vector3(0, y, 0.10), Vector3(1.50, 0.07, 0.016))
		for x in 9:
			m.box(at + Vector3((x - 4) * 0.17, y, 0.112), Vector3(0.035, 0.035, 0.02), Basis(Vector3.BACK, PI * 0.25))
	m.bevel = 0.02
	_arch(m, at + Vector3(0, jamb, 0), out, 0.82, 0.82, 0.30, 0.12, 11, 0.1)
	_arch(m, at + Vector3(0, jamb, 0), out, 1.14, 1.14, 0.30, 0.26, 15, 0.1)
	for s: float in [-1.0, 1.0]:
		for ring: Array in [[0.97, 0.30, 0.12], [1.29, 0.30, 0.26]]:
			var y := 0.0
			while y < jamb - 0.05:
				var k := minf(r.randf_range(0.28, 0.40), jamb - y)
				m.of(Mason.STONE, PALE, 0.1)
				m.lump(at + Vector3(s * ring[0], y + k * 0.5, ring[2] * 0.5 - 0.05), Vector3(ring[1], k - 0.012, ring[2] + 0.1), Basis.IDENTITY, 0.015)
				y += k
			m.of(Mason.STONE, PALE, 0.06)
			m.box(at + Vector3(s * ring[0], jamb - 0.07, ring[2] * 0.5), Vector3(ring[1] + 0.10, 0.14, ring[2] + 0.12))
	for k in 3:
		_course(m, [Vector3(-1.5 - k * 0.22, sill - 0.10 - k * 0.20, hz + 0.55 + k * 0.40), Vector3(1.5 + k * 0.22, sill - 0.10 - k * 0.20, hz + 0.55 + k * 0.40)], 0.62 if k else 1.0, 0.21, Color(0.86, 0.84, 0.79), 0.8)
	# the walk along the top
	m.bevel = 0.0
	var lift := kh + 0.05
	for s: float in [-1.0, 1.0]:
		var a := hx - T + 0.30
		var b := hz - T + 0.30
		_battlement(m, Vector3(-a * s, lift, s * (hz - 0.10)), Vector3(a * s, lift, s * (hz - 0.10)), 0.46, 1.0, 0.72, 0.95, 0.70)
		_battlement(m, Vector3(s * (hx - 0.10), lift, b * s), Vector3(s * (hx - 0.10), lift, -b * s), 0.46, 1.0, 0.72, 0.95, 0.70)
		for k in 9:                                        # it rests on a row of corbels
			var x := lerpf(-a + 0.3, a - 0.3, k / 8.0)
			m.of(Mason.STONE, Color(0.86, 0.84, 0.79), 0.1)
			m.lump(Vector3(x, kh - 0.24, s * (hz + 0.10)), Vector3(0.20, 0.28, 0.26), Basis.IDENTITY, 0.04)
	var roof := m.frame
	m.frame = roof * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
	_shingles(m, hz - 1.0, kw - 2.4, kh + 0.75, (hz - 1.0) * 0.95, 0.1, 0.1)
	m.bevel = 0.0
	for s: float in [1.0, -1.0]:
		var z := s * (kw - 2.4) * 0.5
		var tip := Vector3(0, kh + 0.75 + (hz - 1.0) * 0.95, z)
		m._face([Vector3(-(hz - 1.0) * s, kh + 0.75, z), Vector3((hz - 1.0) * s, kh + 0.75, z), tip, tip], 3, 3, 0.0, 0.0, Mason.PLANKS, Vector3(s, 0, 0), Vector3.DOWN, Vector2.ZERO)
	m.of(Mason.PLANKS, OAK_DARK)
	m.frame = roof
	m.box(Vector3(0, kh + 0.02, 0), Vector3(kw - 0.6, 0.08, kd - 0.6))
	_flag(m, Vector3(hx - T * 0.5 + 0.38, top + 0.1, hz - T * 0.5 + 0.38), 5.2, 2.9, 1.35, SIDE[0], "cross")
	m.done(under, 0.7)

# ---------------------------------------------------------------- old works of earth and stone
func _ringwork() -> void:
	var m := _mason()
	var gate := func(at: Vector2, tall: float, out: Vector2) -> void:
		var y := World.ground(at.x, at.y)
		var p := Vector3(at.x, y, at.y)
		m.of(Mason.OAK, OAK_OLD * Color(0.86, 0.84, 0.80), 0.1)
		var k := tall / 2.6
		var lean := Vector3(r.randf_range(-0.12, 0.12), 0, r.randf_range(-0.12, 0.12))
		m.pole([p - Vector3(0, 0.4, 0), p + lean * 0.2 + Vector3(0, tall * 0.33, 0), p + lean * 0.7 + Vector3(0, tall * 0.7, 0), p + lean + Vector3(0, tall * 0.97, 0), p + lean + Vector3(0.03, tall * 1.02, 0.02)], [0.20 * k, 0.185 * k, 0.17 * k, 0.155 * k, 0.06], 12, true, r.randf_range(0.85, 1.12))
		m.of(Mason.OAK, OAK_OLD * Color(0.80, 0.78, 0.75), 0.15)         # a lesser one behind it, broken short
		var q0 := Vector3(at.x + out.x * 0.46, 0, at.y + out.y * 0.46)
		q0.y = World.ground(q0.x, q0.z)
		m.pole([q0 - Vector3(0, 0.3, 0), q0 + lean * 0.4 + Vector3(0, tall * 0.3, 0), q0 + lean + Vector3(0, tall * r.randf_range(0.42, 0.66), 0)], [0.14 * k, 0.13 * k, 0.10 * k], 9, true, 0.9)
		# rope where a hurdle used to hang, and stones rammed about the foot
		for q in 9:
			var a := r.randf() * TAU
			var w := at + Vector2(cos(a), sin(a)) * r.randf_range(0.30, 0.75) + out * 0.35
			_stone(Vector3(w.x, World.ground(w.x, w.y) + 0.04, w.y), r.randf_range(0.28, 0.72), 0.55)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			gate.call(Vector2(sx * (World._hf_gate_ns + 0.85), sz * (World._hf_r + 0.4)), 2.6, Vector2(sx, 0))
			gate.call(Vector2(sx * (World._hf_r + 0.4), sz * (World._hf_gate_ew + 0.85)), 2.3, Vector2(0, sz))
	# what is left of the wall that held the bank
	var around := int(TAU * (World._hf_r + 1.55) / 0.34)
	for i in around:
		var a := TAU * i / around
		for row in 2:
			var far := World._hf_r + 1.35 + row * 0.42 + r.randf_range(-0.16, 0.16)
			var p := Vector2(cos(a), sin(a)) * far
			if World._hf_gate_factor(p.x, p.y) > 0.25 or r.randf() < 0.42:
				continue
			_stone(Vector3(p.x, World.ground(p.x, p.y) + 0.02, p.y), r.randf_range(0.26, 0.68), 0.55)
	# the hearth
	var y := World.ground(0, 0)
	m.of(Mason.PLASTER, Color(0.36, 0.355, 0.36))
	m.stands = false
	m.turned(Vector3(0, y, 0), [Vector2(1.35, 0.005), Vector2(0.9, 0.05), Vector2(0.4, 0.09), Vector2(0.02, 0.10)], 18, false, 0.06)
	m.stands = true
	for i in 15:
		var a := TAU * i / 15.0
		_stone(Vector3(cos(a) * 1.35, y + 0.06, sin(a) * 1.35), r.randf_range(0.34, 0.50), 0.35)
	for i in 6:
		var a := r.randf() * TAU
		var way := Vector3(cos(a), 0.05, sin(a))
		var at := Vector3(r.randf_range(-0.3, 0.3), y + 0.13, r.randf_range(-0.3, 0.3))
		m.of(Mason.OAK, Color(0.10, 0.095, 0.09))
		m.pole([at - way * 0.4, at, at + way * r.randf_range(0.25, 0.5)], [0.06, 0.065, 0.03], 7)
	m.done(under, 0.6)

func _lane_posts() -> void:
	var m := _mason()
	for g: Array in [[0.0, World._sr_c_gap], [-World._sr_s_gap_x, World._sr_s_gap], [World._sr_s_gap_x, World._sr_s_gap]]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var x: float = g[0] + sx * (g[1] + 0.45)
				var z := sz * (World._sr_lane_hw + 1.15)
				var y := World.ground(x, z)
				m.of(Mason.OAK, OAK_OLD, 0.12)
				m.beam(Vector3(x, y - 0.4, z), Vector3(x + r.randf_range(-0.09, 0.09), y + r.randf_range(1.35, 1.6), z + r.randf_range(-0.09, 0.09)), 0.26, 0.24, Vector3.BACK, 0.05)
				for high: float in [0.55, 0.95, 1.3]:        # the slots its bars drop into
					m.of(Mason.OAK, BLACK)
					m.box(Vector3(x - sx * 0.125, y + high, z), Vector3(0.02, 0.13, 0.08))
				for k in 11:                               # the bank is held with stone where carts turn in
					var p := Vector2(x + sx * r.randf_range(0.25, 1.7), z + r.randf_range(-0.6, 0.6))
					_stone(Vector3(p.x, World.ground(p.x, p.y) + 0.05, p.y), r.randf_range(0.25, 0.70), 0.8)
	m.done(under, 0.8)

func _cairns() -> void:
	for sx: float in [-1.0, 1.0]:
		var at := Vector2(sx * (World.half + 4.8), 0.0)
		var y := World.ground(at.x, at.y)
		var m := _mason()
		m.frame = Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(at.x, y, at.y))
		m.of(Mason.DRY)
		m.turned(Vector3.ZERO, [Vector2(1.95, -0.6), Vector2(1.72, 0.5), Vector2(1.42, 1.3), Vector2(1.05, 2.1), Vector2(0.62, 2.75), Vector2(0.24, 3.15), Vector2(0.02, 3.2)], 22, false, 0.05, 1, 0.05)
		m.done(under, 1.4)
		for i in 210:
			var up := pow(r.randf(), 1.25)
			var a := r.randf() * TAU
			var far := lerpf(1.86, 0.18, pow(up, 0.9)) + r.randf_range(-0.10, 0.16)
			var p := at + Vector2(cos(a), sin(a)) * far
			_stone(Vector3(p.x, y + up * 3.1, p.y), lerpf(r.randf_range(0.42, 0.80), r.randf_range(0.26, 0.44), up), 0.45)
		for i in 60:                                       # and those that have rolled off
			var a := r.randf() * TAU
			var far := 1.9 + absf(r.randfn(0.0, 1.1))
			var p := at + Vector2(cos(a), sin(a)) * far
			_stone(Vector3(p.x, World.ground(p.x, p.y) + 0.03, p.y), r.randf_range(0.16, 0.55), 0.6)
