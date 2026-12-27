class_name Planting
extends RefCounted
# Where the trees, hedges, bushes and stones stand. Looks only: World.wood() is the wood the battle knows, and the trees here
# follow it. Round about lies a country of fields, hedges and woods read from art/land/country.jpg, out to the hills.

const NEAR := 78.0             # metres past the field to which trees are trees; beyond they are pictures of trees

# what grows together, and how often
const OAKWOOD := {"oak0": 3.0, "oak1": 3.0, "maple0": 2.0, "beech0": 2.0, "beech1": 0.7}
const PINEWOOD := {"pine0": 3.0, "pine1": 2.5, "fir0": 2.0, "fir1": 2.0, "beech1": 0.5}
const YOUNG := {"oak2": 3.0, "maple1": 2.0, "beech1": 2.5}
const YOUNG_PINE := {"pine2": 3.0, "fir2": 1.6, "fir1": 0.8}
const HEDGE := {"thorn0": 3.0, "thorn2": 3.0, "thorn1": 1.5, "hazel0": 2.0}
const BRUSH := {"thorn1": 2.0, "hazel1": 3.0, "fir2": 0.25}

var under: Node3D
var r := RandomNumberGenerator.new()
var stands := FastNoiseLite.new()
var pines := 0.25
var _taken := {}               # trees by squares of eight metres, so none grows into another
var _pictures := []            # kind, transform

static func plant(world: Node3D) -> void:
	var p := Planting.new()
	p.under = world
	p.r.seed = World._noise_seed * 7 + World.map.hash()
	p.stands.seed = World._noise_seed + 5
	p.stands.frequency = 0.013
	p.pines = 0.5 if World.map in ["ridge", "wood"] else 0.2
	Trees.ready()
	p._in_the_field()
	p._woods()
	p._hedges()
	p._stones()
	Trees.far(world, p._pictures)

func _pick(from: Dictionary) -> String:
	var all := 0.0
	for k: String in from:
		all += from[k]
	var at := r.randf() * all
	for k: String in from:
		at -= from[k]
		if at <= 0.0:
			return k
	return from.keys()[0]

func _free(p: Vector2, gap: float) -> bool:
	var c := Vector2i((p / 8.0).floor())
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for q: Vector2 in _taken.get(c + Vector2i(dx, dz), []):
				if q.distance_squared_to(p) < gap * gap:
					return false
	return true

func _stand(kind: String, p: Vector2, size: float, near := true) -> void:
	var cell := Vector2i((p / 8.0).floor())
	if not _taken.has(cell):
		_taken[cell] = []
	_taken[cell].append(p)
	var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(size, size * r.randf_range(0.93, 1.08), size))
	var at := Transform3D(b, Vector3(p.x, Terrain.height(p.x, p.y) - 0.04, p.y))
	if near:
		Trees.stand(under, kind, at)
	_pictures.append([kind, at])

# is it pine that grows here?
func _pine(p: Vector2) -> bool:
	return stands.get_noise_2d(p.x, p.y) * 1.4 + 0.5 < pines + r.randf_range(-0.08, 0.08)

# roads, water, houses: places a tree has no business in
func _barred(p: Vector2, room: float) -> bool:
	if absf(p.x - World.road_x(p.y)) < 2.6 + room:
		return true
	if World.map in ["village", "sunken_road"] and absf(p.y) < (World._sr_lane_hw if World.map == "sunken_road" else 3.0) + 1.5 + room:
		return true
	if World._has_river() and absf(p.y - World.stream_z(p.x)) < World._river_hw() + 1.6 + room * 0.6:
		return true
	if World.map == "meadow":
		if p.distance_to(World._farm_pos) < 8.5 + room or p.distance_to(World._barn_pos) < 6.5 + room or p.distance_to(World._ruin_pos) < 6.0 + room:
			return true
	return false

func _outside(p: Vector2) -> float:
	return maxf(absf(p.x) - World.half, absf(p.y) - World.edge)

# ---------------------------------------------------------------- on the field itself
func _in_the_field() -> void:
	var half := World.half
	var edge := World.edge
	match World.map:
		"wood":
			# room for a line of men to pass between the trunks
			var step := 4.1
			for i in int((half * 2.0) / step) + 2:
				for j in int((edge * 2.0) / step) + 1:
					var p := Vector2(-half - 1.0 + i * step, -edge + j * step) + Vector2(r.randf_range(-1.6, 1.6), r.randf_range(-1.6, 1.6))
					var wood := World.wood(p.x, p.y)
					if wood < 0.25 or r.randf() > wood * 0.85 or _barred(p, 0.6) or not _free(p, 2.6):
						continue
					_stand(_pick(YOUNG_PINE if _pine(p) else YOUNG), p, r.randf_range(0.85, 1.2))
			for k in int(half * edge / 16.0):
				var p := Vector2(r.randf_range(-half, half), r.randf_range(-edge, edge))
				if World.wood(p.x, p.y) > 0.3 and not _barred(p, 0.4) and _free(p, 1.6):
					_stand(_pick(BRUSH), p, r.randf_range(0.5, 0.95))
			for i in int(edge * 1.1):
				var z := lerpf(-edge, edge, i / (edge * 1.1))
				var p := Vector2(World._wood_edge_x(z) + r.randf_range(-2.4, 0.6), z)
				if not _barred(p, 0.5) and r.randf() < 0.75:
					_stand(_pick(BRUSH), p, r.randf_range(0.6, 1.1))
		"ridge", "hillfort", "keep":
			for k in 260:
				var side := -1.0 if r.randf() < 0.5 else 1.0
				var p := Vector2(side * r.randf_range(half * 0.88, half + 2.0), r.randf_range(-edge + 2.0, edge - 2.0))
				if World.wood(p.x, p.y) > 0.15 and _free(p, 3.2):
					_stand(_pick(YOUNG_PINE if _pine(p) else YOUNG), p, r.randf_range(0.8, 1.15))
		"sunken_road":
			var x := -half + 4.0
			while x < half - 4.0:
				for side: float in [-1.0, 1.0]:
					var p := Vector2(x + r.randf_range(-2.2, 2.2), side * (World._sr_rim_z + r.randf_range(0.05, 0.85)))
					if World.wood(p.x, p.y) > 0.45:
						_stand(_pick({"oak2": 3.0, "maple1": 1.0}), p, r.randf_range(0.8, 1.15))
				x += 13.5
			x = -half
			while x <= half:
				for side: float in [-1.0, 1.0]:
					var p := Vector2(x + r.randf_range(-0.3, 0.3), side * (World._sr_rim_z + r.randf_range(-0.4, 0.4)))
					if World.wood(p.x, p.y) > 0.35:
						_stand(_pick({"thorn1": 3.0, "thorn2": 3.0, "hazel1": 1.0}), p, r.randf_range(0.62, 0.95))
				x += 1.5

# ---------------------------------------------------------------- round about
func _woods() -> void:
	var from := Terrain.wooded()
	# close by every tree, further off one for several
	for ring: Array in [[0.0, 165.0, 6.2, 1.0], [165.0, 430.0, 8.6, 1.12], [430.0, 950.0, 15.0, 1.35]]:
		var step: float = ring[2]
		var n := int(ring[1] / step)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var p := Vector2(i, j) * step + Vector2(r.randf_range(-0.36, 0.36), r.randf_range(-0.36, 0.36)) * step
				var d := maxf(absf(p.x), absf(p.y))
				if d < ring[0] or d >= ring[1]:
					continue
				var out := _outside(p)
				if out < 7.0:
					continue
				var plot := Terrain.plot(p.x, p.y)
				if plot.r < from or plot.g < 0.16:
					continue
				var near := out < NEAR
				if _barred(p, 2.0) or near and not _free(p, 3.6):
					continue
				# at a wood's edge the lower, wider trees; and those by the field are kept from hanging over it
				var kind := _pick(PINEWOOD if _pine(p) else OAKWOOD)
				var size: float = r.randf_range(0.82, 1.12) * ring[3]
				if out < 13.0:
					kind = _pick(YOUNG_PINE if _pine(p) else YOUNG)
					size = r.randf_range(0.85, 1.2)
				_stand(kind, p, size, near)
				if near and plot.g < 0.6 and r.randf() < 0.55:
					var q := p + Vector2.from_angle(r.randf() * TAU) * r.randf_range(1.6, 3.0)
					if not _barred(q, 0.5) and _outside(q) > 4.0:
						_stand(_pick(BRUSH), q, r.randf_range(0.7, 1.25))

func _hedges() -> void:
	# hedges, with a tree left to grow here and there
	for ring: Array in [[0.0, 130.0, 1.7, 1.0], [130.0, 480.0, 4.6, 1.5]]:
		var step: float = ring[2]
		var n := int(ring[1] / step)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var x := i * step
				var z := j * step
				var d := maxf(absf(x), absf(z))
				if d < ring[0] or d >= ring[1] or maxf(absf(x) - World.half, absf(z) - World.edge) < 5.0:
					continue
				if Terrain.plot(x, z).g * 16.0 > step * 0.42:
					continue
				var p := Vector2(x, z) + Vector2(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3)) * step
				if _barred(p, 0.6):
					continue
				var near := _outside(p) < NEAR
				if r.randf() < 0.055 * step / 1.7 and _outside(p) > 9.0 and (not near or _free(p, 5.0)):
					_stand(_pick({"oak1": 2.0, "oak2": 2.0, "maple0": 1.0, "maple1": 1.0, "beech1": 1.0}), p, r.randf_range(0.8, 1.05), near)
				elif r.randf() < 0.86:
					_stand(_pick(HEDGE), p, r.randf_range(0.75, 1.1) * ring[3], near)
	# and along the edge of the field, broken, so one can see in and ride out
	var bx := World.half + 4.8
	var bz := World.edge + 3.4
	for line: Array in [[Vector2(-bx, -World.edge), Vector2(-bx, World.edge)], [Vector2(-World.half, bz), Vector2(World.half, bz)], [Vector2(bx, -World.edge), Vector2(bx, World.edge)]]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var n := int(a.distance_to(b) / 1.9)
		var gaps := r.randf() * 10.0
		for i in n:
			var p := a.lerp(b, float(i) / n) + Vector2(r.randf_range(-0.5, 0.5), r.randf_range(-0.5, 0.5))
			if sin(i * 0.33 + gaps) < -0.15 or _barred(p, 1.0):
				continue
			_stand(_pick(BRUSH if r.randf() < 0.5 else HEDGE), p, r.randf_range(0.55, 0.95))

# ---------------------------------------------------------------- stones
var _stones_laid := []

func _stone(p: Vector2, size: float, mossy: float, flat := 1.0) -> void:
	var b := Basis.from_euler(Vector3(r.randf_range(-0.22, 0.22), r.randf() * TAU, r.randf_range(-0.22, 0.22)))
	b = b.scaled_local(Vector3(size, size * r.randf_range(0.75, 1.25) * flat, size * r.randf_range(0.75, 1.2)))
	var steep := Vector2(World.ground(p.x + 0.4, p.y) - World.ground(p.x - 0.4, p.y), World.ground(p.x, p.y + 0.4) - World.ground(p.x, p.y - 0.4)).length()
	_stones_laid.append([Transform3D(b, Vector3(p.x, World.ground(p.x, p.y) + size * 0.02 - steep * size * 0.2, p.y)), mossy, r.randf()])

# one big one and what has come off it
func _heap(p: Vector2, size: float, count: int, mossy: float, flat := 1.0) -> void:
	_stone(p, size, mossy, flat)
	for i in count:
		var q := p + Vector2.from_angle(r.randf() * TAU) * size * r.randf_range(0.45, 1.5)
		_stone(q, size * r.randf_range(0.10, 0.38), mossy, flat)

func _stones() -> void:
	var half := World.half
	var edge := World.edge
	# turned up by the plough, or never cleared
	for i in int(half * edge / 95.0):
		var p := Vector2(r.randf_range(-half, half), r.randf_range(-edge, edge))
		if not World.solid(p.x, p.y) and absf(p.x - World.road_x(p.y)) > 2.6 and not (World._has_river() and absf(p.y - World.stream_z(p.x)) < World._river_hw() + 1.0):
			_heap(p, r.randf_range(0.14, 0.30), r.randi_range(0, 3), 0.45, 0.8)
	for i in 46:
		var p := Vector2(r.randf_range(-half - 45.0, half + 45.0), r.randf_range(-edge - 45.0, edge + 45.0))
		if _outside(p) > 4.0 and not _barred(p, 1.0) and Terrain.plot(p.x, p.y).r > Terrain.wooded():
			_heap(p, r.randf_range(0.45, 1.7), r.randi_range(1, 5), 0.75)
	if World.map == "ridge":
		# the bones of the hill, along its shoulders; none so high that a man could not step over it
		for i in 34:
			var x := r.randf_range(-half * 0.95, half * 0.95)
			if absf(x - World.road_x(0.0)) > 4.5:
				var z := (-1.0 if r.randf() < 0.5 else 1.0) * r.randf_range(World._ridge_hd * 0.5, World._ridge_hd * 1.12)
				_heap(Vector2(x, z), r.randf_range(0.7, 1.7), r.randi_range(3, 8), 0.35, 0.55)
	if World._has_river():
		var span := half + 60.0
		for i in 210:
			var x := r.randf_range(-span, span)
			var ford := World.map == "ford" and minf(absf(x + World._ford_x), absf(x - World._ford_x)) < World._ford_hw or World.map == "bridge" and absf(x - World._bmap_ford_x) < World._bmap_ford_hw
			if absf(x - World.road_x(World.stream_z(x))) < 2.6:
				continue
			var z := World.stream_z(x) + (-1.0 if r.randf() < 0.5 else 1.0) * (World._river_hw() + r.randf_range(-1.0, 1.1))
			_heap(Vector2(x, z), r.randf_range(0.16, 0.30 if ford else 0.75), r.randi_range(1, 4), 0.35, 0.8)
	Rocks.lay(under, _stones_laid, r)
