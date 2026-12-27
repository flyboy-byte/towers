class_name Mason
extends RefCounted
# Builds in stone, oak, plaster and straw. Every face knows what it is made of and how far it stands above the grass;
# built.gdshader weathers it from that. Pieces are cut crooked, and each takes its own place on the photograph.

enum { ASHLAR, RUBBLE, DRY, STONE, PLASTER, OAK, PLANKS, THATCH, HAY, CLOTH, IRON, END, SHINGLE, WATTLE, ROCK, EARTH, GRAVEL }

const LOOKS := ["built/ashlar", "built/rubble", "built/drystone", "built/freestone", "built/plaster", "built/timber", "built/planks", "built/thatch", "built/hay",
	"built/canvas", "built/iron", "built/endgrain", "built/shingle", "built/wattle", "land/rock", "land/earth", "land/gravel"]
# metres across the picture, how rough, how deep its relief, how gladly moss takes to it
const NATURE := [Vector4(2.4, 0.88, 1.15, 0.55), Vector4(2.4, 0.90, 1.1, 0.6), Vector4(2.0, 0.92, 1.1, 1.0), Vector4(1.6, 0.86, 1.0, 0.7), Vector4(2.4, 0.93, 1.0, 0.25),
	Vector4(1.3, 0.80, 1.0, 0.25), Vector4(1.3, 0.84, 1.0, 0.2), Vector4(2.0, 0.95, 1.0, 0.65), Vector4(1.6, 0.96, 1.0, 0.0), Vector4(2.0, 0.95, 0.8, 0.0),
	Vector4(1.0, 0.52, 1.0, 0.0), Vector4(1.0, 0.90, 1.0, 0.0), Vector4(1.6, 0.88, 1.0, 0.8), Vector4(1.2, 0.88, 1.0, 0.15), Vector4(1.7, 0.90, 1.2, 0.8),
	Vector4(2.4, 0.96, 1.0, 0.0), Vector4(2.2, 0.93, 1.0, 0.2)]
# where one course of squared stone ends and the next begins in its picture, as masonry.py laid them
const COURSES := [0.114, 0.2468, 0.3511, 0.4319, 0.5162, 0.6301, 0.7442, 0.8678]
# a wall goes on where its neighbour stops; anything else is a piece of its own, cut along its grain
const LAID := [ASHLAR, RUBBLE, DRY, PLASTER, THATCH, SHINGLE, WATTLE, EARTH, GRAVEL]

# the corners of each side, seen from outside: low left, low right, high left, high right. A corner's number is x + 2 y + 4 z
const SIDES := [[5, 1, 7, 3], [0, 4, 2, 6], [4, 5, 6, 7], [1, 0, 3, 2], [6, 7, 2, 3], [0, 1, 4, 5]]
enum { EAST, WEST, SOUTH, NORTH, TOP, FOOT }
# a side and its neighbour to the right, and where the corner between them lies on top and on the foot
const ROUND := [[SOUTH, EAST, 1, 3], [EAST, NORTH, 3, 1], [NORTH, WEST, 2, 0], [WEST, SOUTH, 0, 2]]

static var skin: ShaderMaterial

var base := Transform3D.IDENTITY        # the node's own place, to know how high above the grass a stone sits
var frame := Transform3D.IDENTITY       # where the next pieces go, seen from the node
var what := ASHLAR
var tint := Color.WHITE                 # times the photograph
var shade := 1.0                        # how much of the sky it sees
var shade_at := Callable()              # the same, asked point by point
var damp := 0.0                         # of cloth: how far it is let fly
var loose_at := Callable()              # the same for cloth, asked point by point
var bevel := 0.02
var step := 0.8                         # faces are cut this fine, so that they can bend
var skip := 0                           # sides nobody sees, a bit for each
var boarded := false                    # planks that go on round the corner, not a piece cut along its grain
var stands := true                      # on the ground, that is: moss and mud climb it
var settle := false                     # every point is so high above the ground under it, not above the middle's
var r := RandomNumberGenerator.new()

var _p := PackedVector3Array()          # as the builder sees them; _v is as the node does
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _t := PackedFloat32Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

static func ready() -> void:
	if skin:
		return
	skin = ShaderMaterial.new()
	skin.shader = load("res://built.gdshader")
	skin.set_shader_parameter("look", Pictures.colors("res://art/", LOOKS))
	Pictures.relief(skin, "shape", "res://art/", LOOKS.map(func(f: String) -> String: return f + "_r"))
	skin.set_shader_parameter("drift", Pictures.plain("res://art/land/drift.jpg"))
	skin.set_shader_parameter("nature", NATURE)
	skin.set_shader_parameter("courses", COURSES)

func _init(seed_ := 1) -> void:
	r.seed = seed_

## what the next pieces are made of
func of(kind: int, color := Color.WHITE, vary := 0.0) -> Mason:
	what = kind
	var k := 1.0 + r.randf_range(-vary, vary)
	tint = Color(color.r * k, color.g * k, color.b * k)
	return self

func size() -> int:
	return _i.size() / 3

## crooked: how far out of true it stands. Nothing that moves may lean, or it would swim
func done(under: Node3D, crooked := 1.0) -> MeshInstance3D:
	return null if _i.is_empty() else set_down(mesh(), under, base, crooked)

static func set_down(what_: Mesh, under: Node3D, at := Transform3D.IDENTITY, crooked := 0.0) -> MeshInstance3D:
	ready()
	var m := MeshInstance3D.new()
	m.mesh = what_
	m.material_override = skin
	m.set_instance_shader_parameter("crooked", crooked)
	m.transform = at
	under.add_child(m)
	return m

static var _kept := {}

## a thing made once and used by many. make is handed the Mason that builds it
static func made(key: String, make: Callable) -> ArrayMesh:
	if not _kept.has(key):
		var m := Mason.new(hash(key))
		m.stands = false
		make.call(m)
		_kept[key] = m.mesh()
	return _kept[key]

func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TANGENT] = _t
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var all := ArrayMesh.new()
	all.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return all

# ---------------------------------------------------------------- points and faces
func _above(at: Vector3) -> float:
	if not stands:
		return 9.0
	var w := base * at
	return w.y - World.ground(w.x, w.z)

func _point(p: Vector3, normal: Vector3, t: Vector3, side: float, uv: Vector2, kind: int) -> void:
	var at := frame * p
	if settle:
		var w := base * at
		at.y += World.ground(w.x, w.z) - frame.origin.y - base.origin.y
	_p.append(p)
	_v.append(at)
	_n.append(normal)
	_t.append(t.x)
	_t.append(t.y)
	_t.append(t.z)
	_t.append(side)
	_uv.append(uv)
	_uv2.append(Vector2(kind + 0.5 * (loose_at.call(p) if loose_at.is_valid() else damp), _above(at)))
	_c.append(Color(tint.r * 0.5, tint.g * 0.5, tint.b * 0.5, shade * (shade_at.call(p) if shade_at.is_valid() else 1.0)))

# a flat face between four corners, eu and ev short of its edges. The photograph runs along one way and down the other
func _face(k: Array, nu: int, nv: int, eu: float, ev: float, kind: int, along: Vector3, down: Vector3, zero: Vector2) -> int:
	var first := _v.size()
	var normal: Vector3 = (frame.basis * (k[3] - k[0]).cross(k[2] - k[1])).normalized()
	var t := (frame.basis * along).normalized()
	var side := 1.0 if normal.cross(t).dot(frame.basis * down) >= 0.0 else -1.0
	for j in nv + 1:
		var y := lerpf(ev, 1.0 - ev, float(j) / nv)
		var a: Vector3 = k[0].lerp(k[2], y)
		var b: Vector3 = k[1].lerp(k[3], y)
		for i in nu + 1:
			var p := a.lerp(b, lerpf(eu, 1.0 - eu, float(i) / nu))
			_point(p, normal, t, side, Vector2(p.dot(along), p.dot(down)) + zero, kind)
	for j in nv:
		for i in nu:
			var o := first + j * (nu + 1) + i
			_i.append_array([o, o + nu + 1, o + nu + 2, o, o + nu + 2, o + 1])
	return first

# the taken-off edge between two faces: light from both, and the photograph of the first going on over it
func _strip(a: Array, b: Array, turned_ := false) -> void:
	var over := []
	var f: int = a[0]
	var t := Vector3(_t[f * 4], _t[f * 4 + 1], _t[f * 4 + 2])
	var back := frame.basis.inverse()
	var along := (back * t).normalized()
	var down := (back * (_n[f].cross(t) * _t[f * 4 + 3])).normalized()
	for k in b.size():
		var i: int = a[k]
		var j: int = b[k]
		var off := _p[j] - _p[i]
		over.append(_v.size())
		_p.append(_p[j])
		_v.append(_v[j])
		_n.append(_n[j])
		var bent := Quaternion(_n[i], _n[j]) * t               # the grain turns the corner with the face
		_t.append_array([bent.x, bent.y, bent.z, _t[i * 4 + 3]])
		_uv.append(_uv[i] + Vector2(off.dot(along), off.dot(down)))
		_uv2.append(Vector2(_uv2[i].x, _uv2[j].y))
		_c.append(_c[j])
	for k in a.size() - 1:
		if turned_:
			_i.append_array([over[k], a[k], a[k + 1], over[k], a[k + 1], over[k + 1]])
		else:
			_i.append_array([a[k], over[k], over[k + 1], a[k], over[k + 1], a[k + 1]])

## a block between eight corners, its edges taken off. Corners are numbered x + 2 y + 4 z
func hexa(c: Array) -> void:
	var long := [maxf(c[0].distance_to(c[1]), c[6].distance_to(c[7])), maxf(c[0].distance_to(c[2]), c[5].distance_to(c[7])), maxf(c[0].distance_to(c[4]), c[3].distance_to(c[7]))]
	var many := [0, 0, 0]
	for k in 3:
		many[k] = maxi(1, ceili(long[k] / step))
	var off := minf(bevel, minf(long[0], minf(long[1], long[2])) * 0.3)
	var laid := what in LAID or boarded
	var grain := 1 if long[1] >= long[0] and long[1] >= long[2] else (0 if long[0] >= long[2] else 2)
	var place := Vector2(r.randf(), r.randf()) * 7.0
	var first := []
	for f in 6:
		if skip & (1 << f):
			first.append(-1)
			continue
		var k := [c[SIDES[f][0]], c[SIDES[f][1]], c[SIDES[f][2]], c[SIDES[f][3]]]
		var u := 2 if f < 2 else 0                        # which way this side runs, and which way it rises
		var w := 2 if f > 3 else 1
		var right: Vector3 = (k[1] - k[0] + k[3] - k[2]).normalized()
		var rise: Vector3 = (k[2] - k[0] + k[3] - k[1]).normalized()
		if laid:                                           # courses lie level, however the stone they are cut from slopes
			var out := rise.cross(right)
			if absf(out.y) < 0.6 * out.length():
				var level := Vector3(-out.z, 0, out.x).normalized()
				right = level * (1.0 if level.dot(right) >= 0.0 else -1.0)
				var up := out.cross(right).normalized()
				rise = up * (1.0 if up.dot(rise) >= 0.0 else -1.0)
		elif w == grain:                                   # the grain runs true, whatever is sawn off it
			right = (right - rise * right.dot(rise)).normalized()
		else:
			rise = (rise - right * rise.dot(right)).normalized()
		var kind := what
		var along := right
		var down := -rise
		var zero := Vector2.ZERO
		if not laid:
			zero = place + Vector2(0.37 * f, 0.61 * f)
			if u != grain and w != grain and what in [OAK, PLANKS]:
				kind = END
				var mid: Vector3 = (k[0] + k[3]) * 0.5
				var fit := 0.72 / maxf(long[u], long[w])
				along = right * fit
				down = -rise * fit
				zero = Vector2(0.5 - mid.dot(along), 0.5 - mid.dot(down))
			elif w == grain:
				along = rise
				down = right
		first.append(_face(k, many[u], many[w], off / maxf(long[u], 0.001), off / maxf(long[w], 0.001), kind, along, down, zero))
	if off <= 0.0:
		return
	# the edges: a strip between two faces takes its light from both, and so looks round
	var cell := func(f: int, i: int, j: int) -> int:
		return first[f] + j * (many[2 if f < 2 else 0] + 1) + i
	for e: Array in ROUND:
		var a: int = e[0]
		var b: int = e[1]
		var wide: int = many[2 if a < 2 else 0]
		var tall: int = many[1]
		if first[a] < 0:
			continue
		var bars: Array = [[], [], [], []]
		if first[b] >= 0:
			for j in tall + 1:
				bars[0].append(cell.call(b, 0, j))
				bars[1].append(cell.call(a, wide, j))
			_strip(bars[1], bars[0], true)
		for up in [true, false]:
			var lid := TOP if up else FOOT
			if first[lid] < 0:
				continue
			var near := []
			var far := []
			for i in wide + 1:
				near.append(cell.call(a, i, tall if up else 0))
				match [a, up]:
					[SOUTH, true]: far.append(cell.call(lid, i, 0))
					[SOUTH, false]: far.append(cell.call(lid, i, many[2]))
					[NORTH, true]: far.append(cell.call(lid, wide - i, many[2]))
					[NORTH, false]: far.append(cell.call(lid, wide - i, 0))
					[EAST, true]: far.append(cell.call(lid, many[0], i))
					[EAST, false]: far.append(cell.call(lid, many[0], wide - i))
					[WEST, true]: far.append(cell.call(lid, 0, wide - i))
					[WEST, false]: far.append(cell.call(lid, 0, i))
			if up:
				_strip(near, far)
			else:
				_strip(near, far, true)
			if first[b] >= 0:
				var q: int = e[2] if up else e[3]
				var tip: int = cell.call(lid, many[0] if q & 1 else 0, many[2] if q & 2 else 0)
				if up:
					_i.append_array([cell.call(a, wide, tall), tip, cell.call(b, 0, tall)])
				else:
					_i.append_array([cell.call(a, wide, 0), cell.call(b, 0, 0), tip])

static func corners(mid: Vector3, size: Vector3, turn := Basis.IDENTITY) -> Array:
	var c := []
	for k in 8:
		c.append(mid + turn * (size * Vector3((k & 1) - 0.5, (k >> 1 & 1) - 0.5, (k >> 2 & 1) - 0.5)))
	return c

func box(mid: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	hexa(corners(mid, size, turn))

## a stone nobody has squared
func lump(mid: Vector3, size: Vector3, turn := Basis.IDENTITY, rough := 0.16) -> void:
	var c := corners(mid, size, turn)
	for k in 8:
		c[k] += turn * (size * Vector3(r.randf_range(-rough, rough), r.randf_range(-rough, rough), r.randf_range(-rough, rough)))
	hexa(c)

## a squared timber from here to there, thinner at one end and never quite straight. side: which way its broad face looks
func beam(a: Vector3, b: Vector3, broad: float, deep: float, side := Vector3.ZERO, off := 0.06) -> void:
	var way := (b - a).normalized()
	var x := side
	if x == Vector3.ZERO:
		x = Vector3.UP if absf(way.y) < 0.8 else Vector3.BACK
	var y := way.cross(x).normalized()
	x = y.cross(way)
	var c := []
	c.resize(8)
	for e in 2:
		var at := b if e else a
		var k := 1.0 + r.randf_range(-off, off)
		for i in 2:
			for j in 2:
				c[i + 2 * e + 4 * j] = at + x * (j - 0.5) * deep * k + y * (i - 0.5) * broad * k
	hexa(c)

## a round pole through these points
func pole(points: Array, thick: Array, sides := 8, ends := true, round_ := 1.0) -> void:
	var rows := points.size()
	var place := Vector2(r.randf(), r.randf()) * 7.0
	var way: Vector3 = (points[1] - points[0]).normalized()
	var x := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var first := _v.size()
	var gone := 0.0
	for j in rows:
		var to: Vector3 = (points[mini(j + 1, rows - 1)] - points[maxi(j - 1, 0)]).normalized()
		x = (x - to * x.dot(to)).normalized()
		var y := to.cross(x)
		if j:
			gone += points[j].distance_to(points[j - 1])
		var slim: float = (thick[mini(j + 1, rows - 1)] - thick[maxi(j - 1, 0)]) / maxf(points[mini(j + 1, rows - 1)].distance_to(points[maxi(j - 1, 0)]), 0.001)
		for i in sides + 1:
			var a := TAU * i / sides
			var out := x * cos(a) + y * sin(a) * round_
			var n := (frame.basis * (out - to * slim)).normalized()
			var t := (frame.basis * to).normalized()
			var side := 1.0 if n.cross(t).dot(frame.basis * (y * cos(a) - x * sin(a))) >= 0.0 else -1.0
			_point(points[j] + out * thick[j], n, t, side, place + Vector2(gone, a * maxf(thick[0], 0.02)), what)
	for j in rows - 1:
		for i in sides:
			var o := first + j * (sides + 1) + i
			_i.append_array([o, o + sides + 1, o + sides + 2, o, o + sides + 2, o + 1])
	if not ends:
		return
	var cut := END if what in [OAK, PLANKS] else what
	for e in 2:
		var j := (rows - 1) * e
		if thick[j] < 0.012:
			continue
		var to: Vector3 = (points[1] - points[0] if e == 0 else points[j] - points[j - 1]).normalized() * (1.0 if e else -1.0)
		var o := _v.size()
		var n := (frame.basis * to).normalized()
		var t := (frame.basis * x).normalized()
		_point(points[j], n, t, 1.0, Vector2(0.5, 0.5), cut)
		for i in sides + 1:
			var a := TAU * i / sides
			_point(_p[first + j * (sides + 1) + i], n, t, 1.0, Vector2(0.5 + cos(a) * 0.46, 0.5 + sin(a) * 0.46), cut)
		for i in sides:
			_i.append_array([o, o + 2 + i, o + 1 + i] if e else [o, o + 1 + i, o + 2 + i])

## a bent sheet through rows of points, seen from outside: along each row to the right, row over row upwards. places: where
## each point lies on the photograph, in metres
func sheet(points: Array, places: Array, round_ := false) -> void:
	var nv := points.size() - 1
	var nu: int = points[0].size() - 1
	var first := _v.size()
	for j in nv + 1:
		for i in nu + 1:
			var i0 := i - 1
			var i1 := i + 1
			if round_:
				i0 = nu - 1 if i == 0 else i0
				i1 = 1 if i == nu else i1
			i0 = maxi(i0, 0)
			i1 = mini(i1, nu)
			var j0 := maxi(j - 1, 0)
			var j1 := mini(j + 1, nv)
			var pu: Vector3 = points[j][i1] - points[j][i0]
			var pv: Vector3 = points[j1][i] - points[j0][i]
			var n := pu.cross(pv)
			if n.length_squared() < 1e-12:                         # a pole of a dome
				n = points[j][i] - points[nv / 2][i] if nv > 1 else Vector3.UP
			var a: Vector2 = places[j][mini(i + 1, nu)] - places[j][maxi(i - 1, 0)]
			var b: Vector2 = places[j1][i] - places[j0][i]
			var pa: Vector3 = points[j][mini(i + 1, nu)] - points[j][maxi(i - 1, 0)]
			var det := a.x * b.y - a.y * b.x
			var t := (pa * b.y - pv * a.y) * signf(det)
			var down := (pv * a.x - pa * b.x) * signf(det)
			n = (frame.basis * n).normalized()
			t = frame.basis * t
			t = (t - n * t.dot(n)).normalized() if t.length_squared() > 1e-12 else n.cross(Vector3.UP).normalized()
			_point(points[j][i], n, t, 1.0 if n.cross(t).dot(frame.basis * down) >= 0.0 else -1.0, places[j][i], what)
	for j in nv:
		for i in nu:
			var o := first + j * (nu + 1) + i
			_i.append_array([o, o + nu + 1, o + nu + 2, o, o + nu + 2, o + 1])

## a sheet closed into rings about an upright line: towers, barrels, haycocks. outline: how wide and how high, from the foot up
func turned(mid: Vector3, outline: Array, sides := 16, upright := false, wild := 0.0, dense := 1, ragged := 0.0) -> void:
	var rows := []
	var places := []
	var widest := 0.0
	for o: Vector2 in outline:
		widest = maxf(widest, o.x)
	var tile: float = NATURE[what].x
	var around := maxf(1.0, roundf(TAU * widest / tile * 0.96)) * tile * dense         # so that the ends of the picture meet
	var gone := r.randf() * tile
	var off: Array = range(sides).map(func(_k: int) -> float: return r.randf_range(-wild, wild))
	for j in outline.size():
		var o: Vector2 = outline[j]
		if j:
			gone += o.distance_to(outline[j - 1])
		var row := []
		var place := []
		var rag: Array = range(sides).map(func(_k: int) -> float: return r.randf_range(-ragged, ragged) * minf(1.0, o.x * 4.0))
		for i in sides + 1:
			var a := TAU * i / sides
			var k: float = o.x + off[i % sides] * o.x + rag[i % sides]
			row.append(mid + Vector3(sin(a) * k, o.y, cos(a) * k))
			place.append(Vector2(gone, float(i) / sides * around) if upright else Vector2(float(i) / sides * around, -gone))
		rows.append(row)
		places.append(place)
	sheet(rows, places, true)

## cloth, which has two sides
func cloth(points: Array, places: Array) -> void:
	sheet(points, places)
	var other := points.map(func(row: Array) -> Array: var b := row.duplicate(); b.reverse(); return b)
	sheet(other, places)
