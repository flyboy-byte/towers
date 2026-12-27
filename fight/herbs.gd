class_name Herbs
extends RefCounted
# What grows among the grass and at the water's edge: reeds, flowers, nettles, brambles, ferns. Their pictures are sixteen on
# a page (art/land/herbs.jpg) and stand on crossed cards; fern leaves are strips that bow over. Looks only: nothing here is in
# anybody's way, and men tread it down as they do the grass.

enum { REED, REEDMACE, IRIS, RUSH, DAISY, BUTTERCUP, PARSLEY, POPPY, THISTLE, DOCK, NETTLE, BRAMBLE, BRACKEN, FERN, IVY, SAPLING }
const METRES := [2.3, 2.1, 1.2, 0.95, 0.66, 0.62, 1.15, 0.66, 1.05, 1.0, 1.15, 1.35, 1.25, 0.95, 0.9, 1.5]      # a picture's height
const REACH := [150.0, 150.0, 90.0, 80.0, 48.0, 48.0, 75.0, 50.0, 70.0, 75.0, 90.0, 100.0, 80.0, 60.0, 45.0, 90.0]      # seen from so far
const SHADED := [REED, REEDMACE, BRAMBLE, BRACKEN, SAPLING, NETTLE]
const SQUARE := 24.0

var r := RandomNumberGenerator.new()
var drifts := FastNoiseLite.new()
var _set := {}                 # square, shape and shaded: sixteen numbers a plant

static func plant(under: Node3D, looks: Dictionary) -> void:
	var h := Herbs.new()
	h.r.seed = World._noise_seed * 11 + World.map.hash()
	h.drifts.seed = World._noise_seed + 31
	h.drifts.frequency = 0.045
	h._banks()
	h._meadow()
	h._edges()
	h._woods()
	h._lay(under, looks)

func _put(kind: int, p: Vector2, size: float, tone := 1.0) -> void:
	var shape := 0
	if kind == BRACKEN:
		shape = 1
	elif kind == FERN:
		shape = 2
	elif kind == IVY:
		shape = 3
	var key := [Vector2i((p / SQUARE).floor()), shape, kind in SHADED]
	if not _set.has(key):
		_set[key] = []
	if kind == THISTLE:
		tone *= 0.7                       # its down is nearly white in the picture
	var k: float = METRES[kind] * size
	var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(k, k * r.randf_range(0.86, 1.12), k))
	_set[key].append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, Terrain.height(p.x, p.y) - 0.02, b.x.z, b.y.z, b.z.z, p.y,
			float(kind), tone * r.randf_range(0.82, 1.16), r.randf(), REACH[kind]])

func _drift(p: Vector2, of: int) -> float:
	return drifts.get_noise_2d(p.x + of * 311.0, p.y - of * 173.0) * 1.6

func _any(of: Dictionary) -> int:
	var all := 0.0
	for k: int in of:
		all += of[k]
	var at := r.randf() * all
	for k: int in of:
		at -= of[k]
		if at <= 0.0:
			return k
	return of.keys()[0]

# grass there, and nothing else?
func _open(p: Vector2, room := 0.0) -> bool:
	if absf(p.x - World.road_x(p.y)) < 1.7 + room:
		return false
	if World.map in ["village", "sunken_road"] and absf(p.y) < (World._sr_lane_hw if World.map == "sunken_road" else 3.0) + 0.6 + room:
		return false
	if World._has_river() and absf(p.y - World.stream_z(p.x)) < World._river_hw() + 0.5 + room:
		return false
	if World.map == "meadow" and (p.distance_to(World._farm_pos) < 8.0 or p.distance_to(World._barn_pos) < 5.5):
		return false
	return not World.solid(p.x, p.y)

func _wooded(p: Vector2) -> float:
	if maxf(absf(p.x) - World.half, absf(p.y) - World.edge) < 6.0:
		return World.wood(p.x, p.y)
	var plot := Terrain.plot(p.x, p.y)
	return 1.0 if plot.r > Terrain.wooded() and plot.g > 0.05 else 0.0

# ---------------------------------------------------------------- by the water
func _banks() -> void:
	if not World._has_river():
		return
	var hw := World._river_hw()
	var span := World.half + 85.0
	var x := -span
	while x < span:
		x += 0.42
		var z := World.stream_z(x)
		# where men cross, the banks are bare
		var bare := absf(x - World.road_x(z)) - 3.2
		if World.map == "ford":
			bare = minf(absf(x) - World.BRIDGE_HALF_W - 1.8, minf(absf(x + World._ford_x), absf(x - World._ford_x)) - World._ford_hw - 1.0)
		elif World.map == "bridge":
			bare = minf(absf(x - World._bmap_bridge_x) - World._bmap_bridge_hw - 2.0, absf(x - World._bmap_ford_x) - World._bmap_ford_hw - 1.2)
		if bare < 0.0:
			continue
		for side: float in [-1.0, 1.0]:
			var bed := _drift(Vector2(x * 1.3, side * 40.0), 1) + smoothstep(World.half, World.half + 30.0, absf(x)) * 0.25
			if bed > 0.22:
				var kind := REEDMACE if _drift(Vector2(x, side * 90.0), 2) > 0.18 else REED
				_put(kind, Vector2(x + r.randf_range(-0.3, 0.3), z + side * (hw + r.randf_range(-0.75, 0.55))), r.randf_range(0.62, 0.92))
			elif bed > 0.02 and r.randf() < 0.55:
				_put(IRIS, Vector2(x, z + side * (hw + r.randf_range(-0.35, 0.45))), r.randf_range(0.65, 1.0))
			if r.randf() < 0.24 + 0.3 * bed:
				_put(RUSH, Vector2(x, z + side * (hw + r.randf_range(0.15, 1.0 + 2.2 * r.randf()))), r.randf_range(0.6, 1.05))
			if r.randf() < 0.10:
				_put(_any({NETTLE: 2.0, DOCK: 2.0, PARSLEY: 1.5}), Vector2(x, z + side * (hw + r.randf_range(1.2, 3.4))), r.randf_range(0.6, 0.95))

# ---------------------------------------------------------------- in the open
func _meadow() -> void:
	var out := Vector2(World.half + 48.0, World.edge + 48.0)
	var rough := World.map in ["ridge", "hillfort", "keep"]
	for i in int(out.x * out.y * 4.0 * 0.34):
		var p := Vector2(r.randf_range(-out.x, out.x), r.randf_range(-out.y, out.y))
		var beyond := maxf(absf(p.x) - World.half, absf(p.y) - World.edge)
		if beyond > 5.0:
			var plot := Terrain.plot(p.x, p.y)
			if plot.b > 0.625 and Terrain.tilled() and plot.r < Terrain.wooded():
				# corn has been cut here; its weeds stand at the edges
				if plot.g * 16.0 < 4.5 and r.randf() < 0.5 and _open(p, 0.4):
					_put(POPPY, p, r.randf_range(0.7, 1.05))
				continue
		if _wooded(p) > 0.25:
			continue
		var pick := -1
		if _drift(p, 3) > 0.30 and r.randf() < 0.75:
			pick = BUTTERCUP
		elif _drift(p, 4) > 0.36 and r.randf() < 0.7:
			pick = DAISY
		elif r.randf() < 0.045:
			pick = _any({BUTTERCUP: 1.0, DAISY: 1.0, DOCK: 0.7, THISTLE: 0.8, RUSH: 0.9})
		if rough and pick in [BUTTERCUP, DAISY] and r.randf() < 0.6:
			pick = THISTLE if r.randf() < 0.12 else -1
		if pick >= 0 and _open(p, 0.3):
			_put(pick, p, r.randf_range(0.62, 1.0))

# along walls, fences and houses, where no scythe comes
func _edges() -> void:
	var rank := {NETTLE: 3.0, PARSLEY: 2.4, DOCK: 1.4, THISTLE: 1.0, BRAMBLE: 1.6}
	var bx := World.half + 3.5
	var bz := World.edge + 1.8
	for line: Array in [[Vector2(-bx, -bz), Vector2(-bx, bz)], [Vector2(-bx, bz), Vector2(bx, bz)], [Vector2(bx, bz), Vector2(bx, -bz)], [Vector2(bx, -bz), Vector2(-bx, -bz)]]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var out := (b - a).normalized().rotated(PI * 0.5)
		for i in int(a.distance_to(b) / 0.7):
			var p := a.lerp(b, i * 0.7 / a.distance_to(b)) + out * (r.randf_range(0.5, 1.5) if r.randf() < 0.75 else r.randf_range(-0.9, -0.5))
			var thick := _drift(p, 5)
			if r.randf() < 0.28 + thick and _open(p, 1.2) and _wooded(p) < 0.5:
				_put(_any(rank) if _drift(p, 6) < 0.25 else NETTLE, p, r.randf_range(0.6, 0.95))
	for h: Dictionary in World._houses:
		var turn := Transform3D(Basis(Vector3.UP, h.yaw), Vector3(h.x, 0.0, h.z))
		for i in int((h.w + h.d) * 2.0 / 0.8):
			var side := r.randi() % 3                      # never before the door
			var at := Vector3(r.randf_range(-0.5, 0.5) * h.w, 0.0, (h.d * 0.5 + 0.35) * (1.0 if side == 0 else -1.0)) if side < 2 else Vector3(-h.w * 0.5 - 0.3, 0.0, r.randf_range(-0.5, 0.5) * h.d)
			var p3 := turn * at
			var p := Vector2(p3.x, p3.z)
			if r.randf() < 0.5 and absf(p.y) > 3.6:
				_put(_any({NETTLE: 2.0, DOCK: 2.0, PARSLEY: 0.6}), p, r.randf_range(0.45, 0.75))
	for w: Dictionary in World._walls:
		var long := maxf(w.w, w.d)
		for i in int(long / 0.8):
			var s := r.randf_range(-0.5, 0.5) * long
			var t := (minf(w.w, w.d) * 0.5 + 0.3) * (1.0 if r.randf() < 0.5 else -1.0)
			var p := Vector2(w.x + s, w.z + t) if w.w > w.d else Vector2(w.x + t, w.z + s)
			if r.randf() < 0.55:
				_put(_any({NETTLE: 2.0, DOCK: 1.5, PARSLEY: 1.0}), p, r.randf_range(0.45, 0.8))
	# the feet of the hedges round about
	var far := Vector2(World.half + 60.0, World.edge + 60.0)
	for i in int(far.x * far.y * 4.0 * 0.11):
		var p := Vector2(r.randf_range(-far.x, far.x), r.randf_range(-far.y, far.y))
		if maxf(absf(p.x) - World.half, absf(p.y) - World.edge) < 5.0:
			continue
		var off: float = Terrain.plot(p.x, p.y).g * 16.0
		if off < 2.6 and off > 0.8 and _open(p, 0.8):
			_put(_any(rank), p, r.randf_range(0.65, 1.05))

# ---------------------------------------------------------------- under the trees
func _woods() -> void:
	var out := Vector2(World.half + 55.0, World.edge + 55.0)
	for i in int(out.x * out.y * 4.0 * 0.70):
		var p := Vector2(r.randf_range(-out.x, out.x), r.randf_range(-out.y, out.y))
		var deep := _wooded(p)
		if deep < 0.2 or not _open(p, 0.5):
			continue
		var a := _drift(p, 7)
		var b := _drift(p, 8)
		if a > 0.10:
			if r.randf() < 0.85:
				_put(BRACKEN, p, r.randf_range(0.60, 0.95))
		elif b > 0.20:
			if r.randf() < 0.5:
				_put(FERN, p, r.randf_range(0.7, 1.15))
		elif b < -0.28:
			if r.randf() < 0.62:
				_put(BRAMBLE, p, r.randf_range(0.5, 0.85))
		elif r.randf() < 0.55:
			_put(IVY, p, r.randf_range(0.9, 1.9))
		elif r.randf() < 0.08:
			_put(_any({FERN: 2.0, SAPLING: 2.0, NETTLE: 0.6}), p, r.randf_range(0.6, 1.0))

# ---------------------------------------------------------------- shapes, all one metre high
class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()

	func dot(at: Vector3, out: Vector3, side: Vector3, on: Vector2) -> void:
		v.append(at)
		n.append(out)
		t.append_array([side.x, side.y, side.z, 1.0])
		uv.append(on)

	func rows(first: int, wide: int, many: int) -> void:
		for j in many - 1:
			for k in wide - 1:
				var a := first + j * wide + k
				i.append_array([a, a + wide, a + 1, a + 1, a + wide, a + wide + 1])

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = t
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = i
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return out

static func _cards() -> ArrayMesh:
	var s := Shape.new()
	for k in 3:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0 + 0.12)
		var out := side.cross(Vector3.UP)
		var first := s.v.size()
		for j in 3:
			for e in 2:
				s.dot(side * (e - 0.5) * (1.0 if k % 2 == 0 else -1.0) + Vector3.UP * j * 0.5 + out * (k - 1) * 0.07, out, side, Vector2(e, 1.0 - j * 0.5))
		s.rows(first, 2, 3)
	return s.mesh()

# leaves that spread from the middle and bow over. stalk: how much bare stalk is under each, lean: how far it stands from
# upright at the foot, where the leaf begins, and at the tip
static func _fronds(many: int, stalk: float, lean: Vector3, apart: float) -> ArrayMesh:
	var s := Shape.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = many * 7
	for k in many:
		var turn := k * TAU / many + dice.randf_range(-0.3, 0.3)
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn)
		var side := Vector3.UP.cross(way)
		var at := way * apart * dice.randf_range(0.3, 1.0)
		var long := dice.randf_range(0.72, 1.0)
		var bow := dice.randf_range(0.88, 1.12)
		var first := s.v.size()
		const FOOT := 0.15                                  # so much of the picture is stalk
		for j in 9:
			var f := maxf(j - 1.0, 0.0) / 7.0                 # along the leaf
			var a := lerpf(lean.x, lean.y, minf(j / 1.0, 1.0)) if j < 2 else lerpf(lean.y, lean.z * bow, pow(f, 0.8))
			var on := way * sin(a) + Vector3.UP * cos(a)
			var up := on.cross(side) * -1.0
			for e in 3:
				var u := e / 2.0 - 0.5
				s.dot(at + side * u * long - up * absf(u) * 0.16, (up + side * u * 0.5).normalized(), side, Vector2(e * 0.5, 1.0 if j == 0 else 1.0 - FOOT - (1.0 - FOOT) * f))
			at += on * (stalk * dice.randf_range(0.8, 1.2) if j == 0 else long * (1.0 - FOOT) / 7.0)
		s.rows(first, 3, 9)
	return s.mesh()

static func _mat() -> ArrayMesh:
	var s := Shape.new()
	for j in 4:
		for e in 4:
			var u := Vector2(e, j) / 3.0
			s.dot(Vector3(u.x - 0.5, 0.0, 0.5 - u.y), Vector3.UP, Vector3.RIGHT, Vector2(u.x, 1.0 - u.y))
	s.rows(0, 4, 4)
	return s.mesh()

func _lay(under: Node3D, looks: Dictionary) -> void:
	var m := Terrain.herbs(looks)
	var shapes := [_cards(), _fronds(5, 0.42, Vector3(0.12, 1.05, 1.85), 0.36), _fronds(9, 0.12, Vector3(0.35, 0.62, 1.95), 0.03), _mat()]
	for key: Array in _set:
		var all := PackedFloat32Array(_set[key])
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = shapes[key[1]]
		many.instance_count = all.size() / 16
		many.buffer = all
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_to_group("herbs")
		under.add_child(node)

static func refine(tree: SceneTree) -> void:
	for node: MultiMeshInstance3D in tree.get_nodes_in_group("herbs"):
		node.visibility_range_end = Quality.HERBS[Quality.level]
