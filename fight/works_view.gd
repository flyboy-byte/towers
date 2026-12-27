class_name WorksView
extends Node3D
# Draws the field works and siege works. Looks only: it reads Works and changes nothing.

var _seen := -1
var _made: Array = []

# the courtyard the attackers must take: a ring of stones and a flag
func _ready() -> void:
	if not Siege.on:
		return
	var here := Siege.centre()
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = Siege.RADIUS - 0.25
	torus.outer_radius = Siege.RADIUS
	ring.mesh = torus
	var paint := StandardMaterial3D.new()
	paint.albedo_color = GOLD
	ring.material_override = paint
	ring.scale.y = 0.2
	ring.position = Vector3(here.x, World.ground(here.x, here.z) + 0.08, here.z)
	add_child(ring)

func _process(_delta: float) -> void:
	if _seen == Works.version:
		# the engines roll
		for i in mini(_made.size(), Works.pieces.size()):
			var p: Dictionary = Works.pieces[i]
			if p.get("moves", false) and not p.broken:
				_made[i].position = Vector3(p.x, World.ground(p.x, p.z), p.z)
		return
	_seen = Works.version
	for n: Node in _made:
		n.queue_free()
	_made.clear()
	for p in Works.pieces:
		var n := _piece(p)
		add_child(n)
		_made.append(n)

const WOOD := Color(0.40, 0.28, 0.17)
const WOOD_DARK := Color(0.24, 0.16, 0.09)
const RAW := Color(0.66, 0.52, 0.33)      # fresh cut wood
const EARTH := Color(0.30, 0.21, 0.13)
const PIT := Color(0.09, 0.065, 0.045)
const IRON := Color(0.26, 0.26, 0.29)
const ROPE := Color(0.62, 0.52, 0.34)
const STONE := Color(0.51, 0.48, 0.42)
const STONE_WARM := Color(0.56, 0.51, 0.43)
const STONE_DARK := Color(0.34, 0.33, 0.30)
const STONE_MOSS := Color(0.33, 0.39, 0.26)
const RUBBLE := Color(0.47, 0.44, 0.37)
const SLIT := Color(0.10, 0.09, 0.08)
const TEAM := [Color(0.7, 0.12, 0.12), Color(0.12, 0.25, 0.7)]
const GOLD := Color(0.84, 0.68, 0.24)

static var _skin: ShaderMaterial
var _st: SurfaceTool
var _p: Dictionary
var _n: Node3D

# the same crooked log or stone every time, so a piece does not change shape when hit
func _odd(i: int, k := 0) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233 + _p.x * 3.7 + _p.z * 1.9) * 43758.5453, 1.0) - 0.5

# a point in the piece's own frame, raised to the ground under it: x along, z toward home
func _on(x: float, y: float, z: float) -> Vector3:
	var w: Vector3 = _n.basis * Vector3(x, 0, z) + _n.position
	return Vector3(x, y + World.ground(w.x, w.z) - _n.position.y, z)

func _face(pts: Array, col: Color) -> void:
	var normal: Vector3 = (pts[2] - pts[0]).cross(pts[1] - pts[0]).normalized()
	for t in range(1, pts.size() - 1):
		for q: Vector3 in [pts[0], pts[t], pts[t + 1]]:
			_st.set_color(col)
			_st.set_normal(normal)
			_st.add_vertex(q)

# a log, a pole, an axle: thick at a, thin at b
func _log(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, tip := col, sides := 6) -> void:
	var way := (b - a).normalized()
	var u := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := way.cross(u)
	var ends := [[], []]
	for i in sides:
		var r := u * cos(TAU * i / sides) + v * sin(TAU * i / sides)
		ends[0].append(a + r * ra)
		ends[1].append(b + r * rb)
	for i in sides:
		var j := (i + 1) % sides
		_face([ends[0][j], ends[0][i], ends[1][i], ends[1][j]], col.darkened(0.12 * (i % 2)))
	if rb > 0.02:
		_face(ends[1], tip)
	ends[0].reverse()
	_face(ends[0], tip)

func _board(at: Vector3, size: Vector3, turn: Basis, col: Color) -> void:
	var h := size * 0.5
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var o := Vector3.ZERO
			o[axis] = h[axis] * way
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = h[(axis + 1) % 3]
			var b := Vector3.ZERO
			b[(axis + 2) % 3] = h[(axis + 2) % 3] * way
			_face([at + turn * (o - a - b), at + turn * (o - a + b), at + turn * (o + a + b), at + turn * (o + a - b)], col)

func _stone_col(i: int, row: int) -> Color:
	if row == 0 and fposmod(float(i) * 0.37, 1.0) < 0.45:
		return STONE_MOSS.lightened(_odd(i, row) * 0.08)
	var c := STONE if (i + row) % 3 == 0 else (STONE_WARM if (i + row) % 3 == 1 else STONE_DARK.lightened(0.14))
	var j := _odd(i, row) * 0.07
	return c.lightened(j) if j > 0.0 else c.darkened(-j)

func _wheel(at: Vector3, across: Vector3, r: float) -> void:
	var u := Vector3.UP
	var v := across.cross(u).normalized()
	for i in 12:
		var a := at + (u * cos(TAU * i / 12.0) + v * sin(TAU * i / 12.0)) * r
		var b := at + (u * cos(TAU * (i + 1) / 12.0) + v * sin(TAU * (i + 1) / 12.0)) * r
		_log(a, b, 0.06, 0.06, WOOD.darkened(0.3), IRON, 4)
		if i % 2 == 0:
			_log(at, a, 0.04, 0.03, WOOD.darkened(0.1), WOOD, 4)
	_log(at - across * 0.12, at + across * 0.12, 0.11, 0.11, WOOD.darkened(0.25), IRON, 8)

func _banner(x: float, y_base: float, z: float, h: float, team: int) -> void:
	_log(_on(x, y_base, z), _on(x, y_base + h, z), 0.055, 0.04, WOOD_DARK, IRON, 6)
	var col: Color = TEAM[team]
	var top := y_base + h - 0.12
	var tip_z := z + 0.14
	_face([_on(x, top, z), _on(x + 1.35, top - 0.24, tip_z), _on(x + 1.05, top - 0.56, tip_z - 0.06), _on(x, top - 0.72, z)], col)
	_board(_on(x, y_base + h + 0.08, z), Vector3(0.14, 0.14, 0.14), Basis.IDENTITY, GOLD)

# Smooth sloping timber-and-stone stairs rising from ground (z = z_far) up to deck (z = z_near, y = h)
func _draw_ramp(half_w: float, z_near: float, z_far: float, h: float) -> void:
	var run := z_far - z_near
	var steps := maxi(6, int(run / 0.42))
	var tread := run / float(steps)
	var w := minf(half_w * 2.0 - 0.5, maxf(3.0, half_w * 1.45))
	for i in steps:
		var t0 := float(i) / float(steps)
		var y_top := h * (1.0 - t0)
		var zc := z_near + (float(i) + 0.5) * tread
		# Solid stone under-mass supporting the stair run
		_board(_on(0.0, y_top * 0.5 - 0.15, zc), Vector3(w, y_top + 0.3, tread + 0.08), Basis.IDENTITY, STONE_DARK if i % 2 == 0 else STONE)
		# Heavy oak step tread slightly proud of the stone
		_board(_on(0.0, y_top - 0.02, zc), Vector3(w + 0.06, 0.09, tread + 0.08), Basis.IDENTITY, WOOD if i % 2 == 0 else WOOD.lightened(0.10))
		# Stepped solid stone side cheeks framing the staircase
		for sx: float in [-1.0, 1.0]:
			_board(_on(sx * (w * 0.5 + 0.18), y_top * 0.5 - 0.1, zc), Vector3(0.32, y_top + 0.45, tread + 0.08), Basis.IDENTITY, STONE_MOSS if i == steps - 1 else (STONE_DARK if i % 2 == 0 else STONE_WARM))
	# Timber handrail posts along the stone stair cheeks
	for sx: float in [-1.0, 1.0]:
		var ex := sx * (w * 0.5 + 0.18)
		var slope_b := Basis(Vector3.RIGHT, atan2(h, run))
		var rail_len := Vector2(run, h).length()
		_board(_on(ex, h * 0.5 + 0.68, (z_near + z_far) * 0.5), Vector3(0.14, 0.14, rail_len), slope_b, WOOD_DARK)
		for k in 3:
			var tk := float(k) / 2.0
			var pz := lerpf(z_near + 0.25, z_far - 0.25, tk)
			var py := lerpf(h, 0.0, tk)
			_board(_on(ex, py + 0.38, pz), Vector3(0.16, 0.72, 0.16), Basis.IDENTITY, WOOD_DARK)

# Jagged rubble breach mound matching Works.height() when a wall or tower falls
func _draw_breach(half: float, deep: float, breach_h: float, wall_h: float, broken_stubs := true) -> void:
	var gap_half := maxf(1.2, half - 1.35)
	if broken_stubs:
		# Broken masonry stumps left standing at each end of the breach
		for sx: float in [-1.0, 1.0]:
			var stub_x := sx * (half - 0.55)
			var sh := wall_h * (0.78 + _odd(int(sx * 7.0), 3) * 0.2)
			_board(_on(stub_x, sh * 0.5 - 0.25, -deep * 0.35), Vector3(1.15, sh + 0.5, deep * 1.1), Basis.IDENTITY, STONE_DARK)
			_board(_on(stub_x - sx * 0.35, sh * 0.32 - 0.2, -deep * 0.25), Vector3(0.8, sh * 0.64 + 0.4, deep * 0.9), Basis.IDENTITY, STONE)
			_board(_on(stub_x, sh + 0.25, -deep + 0.45), Vector3(0.9, 0.65, 0.72), Basis(Vector3.BACK, -sx * 0.18), STONE_WARM)
	# Sloping pale rubble core matching walkable mound
	var segs := maxi(4, int(gap_half * 2.0 / 1.2))
	var z_pts := [-deep - 0.9, -deep * 0.3, 0.0, deep * 0.3, deep + 0.9]
	var y_pts := [0.02, breach_h * 0.78, breach_h, breach_h * 0.78, 0.02]
	for i in segs:
		var x0 := lerpf(-gap_half - 0.6, gap_half + 0.6, float(i) / segs)
		var x1 := lerpf(-gap_half - 0.6, gap_half + 0.6, float(i + 1) / segs)
		for j in z_pts.size() - 1:
			var r0 := _odd(i, j) * 0.08
			var r1 := _odd(i + 1, j + 1) * 0.08
			var pts := [
				_on(x0, maxf(0.02, y_pts[j] + r0), z_pts[j]),
				_on(x1, maxf(0.02, y_pts[j] + r1), z_pts[j]),
				_on(x1, maxf(0.02, y_pts[j + 1] + r0), z_pts[j + 1]),
				_on(x0, maxf(0.02, y_pts[j + 1] + r1), z_pts[j + 1]),
			]
			pts.reverse()
			_face(pts, RUBBLE.lightened(0.09 * _odd(i + j, 4)))
	# Scattered tumbled ashlar blocks & fallen merlon caps
	var chunks := maxi(10, int(half * 4.5))
	for i in chunks:
		var rx := _odd(i, 11) * (half * 1.9)
		var rz := _odd(i, 13) * (deep * 2.6)
		var ry := breach_h * maxf(0.0, 1.0 - absf(rz) / (deep + 0.9))
		var b := Basis.from_euler(Vector3(_odd(i, 1) * 0.7, _odd(i, 2) * TAU, _odd(i, 3) * 0.7))
		var sz := Vector3(0.45 + absf(_odd(i, 5)) * 0.8, 0.28 + absf(_odd(i, 6)) * 0.42, 0.4 + absf(_odd(i, 7)) * 0.7)
		_board(_on(rx, ry + sz.y * 0.22, rz), sz, b, _stone_col(i, 0 if i % 4 == 0 else 1))

# in its own frame x runs along it and +z is home
func _piece(p: Dictionary) -> Node3D:
	_p = p
	_n = Node3D.new()
	_n.position = Vector3(p.x, World.ground(p.x, p.z), p.z)
	_n.basis = Basis(Vector3(p.along.x, 0, p.along.y) * signf(p.along.x * p.across.y - p.along.y * p.across.x), Vector3.UP, Vector3(p.across.x, 0, p.across.y))
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = p.half
	var long := half * 2.0
	var deep: float = p.deep
	var broken: bool = p.broken
	match p.type:
		"stakes":
			var many := int(long / 0.5)
			for i in many:
				var x := -half + 0.25 + i * 0.5 + _odd(i) * 0.14
				var foot := _on(x, -0.1, 0.45 + 0.22 * (i % 2))
				if broken and i % 3:
					_log(foot, foot + Vector3(_odd(i, 1) * 1.8, 0.16, _odd(i, 2) * 1.4 - 0.4), 0.07, 0.05, WOOD, RAW)
					continue
				var way := Vector3(_odd(i, 1) * 0.3, 0.92 + _odd(i, 2) * 0.16, -1.0).normalized()
				_log(foot, foot + way * 1.45, 0.075, 0.06, WOOD.lightened(0.1 * _odd(i, 3)), RAW)
				_log(foot + way * 1.45, foot + way * 1.85, 0.06, 0.004, RAW)
			if not broken:
				for i in maxi(1, int(long / 2.5)):
					var a := -half + long * i / maxi(1, int(long / 2.5))
					_log(_on(a, 0.42, 0.12), _on(a + long / maxi(1, int(long / 2.5)), 0.46, 0.12), 0.05, 0.05, WOOD.darkened(0.15), RAW)
		"ditch":
			var parts := maxi(2, int(long / 0.8))
			var shape := [[-1.25, 0.03, EARTH.lightened(0.08)], [-0.95, 0.05, PIT], [0.75, 0.05, PIT], [1.0, 0.12, EARTH.darkened(0.2)], [1.5, 0.62, EARTH], [1.95, 0.55, EARTH.lightened(0.05)], [2.7, 0.0, EARTH.darkened(0.1)]]
			for i in parts:
				for j in shape.size() - 1:
					var pts := []
					for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var s: Array = shape[c[1]]
						var end := 0.25 if c[0] in [0, parts] else 1.0
						var rough := _odd(c[0], c[1]) * (0.22 if s[1] > 0.3 else 0.06)
						pts.append(_on(-half + long * c[0] / parts, maxf(0.03, (s[1] + rough) * (end if s[1] > 0.3 else 1.0)), s[0] * deep + rough))
					pts.reverse()
					_face(pts, (shape[j][2] as Color).lightened(0.12 * maxf(0.0, _odd(i, j))))
		"barricade":
			for i in int(long / 0.85):
				var x := -half + 0.45 + i * 0.85
				if broken:
					_board(_on(x, 0.14, _odd(i, 1)), Vector3(0.9, 0.09, 0.25), Basis(Vector3.UP, _odd(i) * 3.0), WOOD.lightened(0.15 * _odd(i, 2)))
					continue
				match i % 3:
					0:
						_log(_on(x, 0.0, 0.05), _on(x, 0.48, 0.05), 0.30, 0.37, WOOD.lightened(0.08), RAW, 10)
						_log(_on(x, 0.48, 0.05), _on(x, 0.95, 0.05), 0.37, 0.30, WOOD.lightened(0.04), RAW, 10)
						_log(_on(x, 0.22, 0.05), _on(x, 0.28, 0.05), 0.35, 0.36, IRON, IRON, 10)
						_log(_on(x, 0.68, 0.05), _on(x, 0.74, 0.05), 0.36, 0.35, IRON, IRON, 10)
					1:
						_board(_on(x, 0.36, 0.0), Vector3(0.78, 0.72, 0.68), Basis(Vector3.UP, _odd(i) * 0.5), RAW.darkened(0.25))
						_log(_on(x - 0.3, 0.86, 0.0), _on(x + 0.3, 0.88, 0.05), 0.17, 0.2, ROPE.darkened(0.1), ROPE, 8)
					2:
						_board(_on(x, 0.55, -0.12), Vector3(0.95, 1.05, 0.08), Basis(Vector3.RIGHT, -0.18), WOOD.lightened(0.12))
						_log(_on(x, 0.0, 0.7), _on(x, 0.85, 0.0), 0.05, 0.05, WOOD, RAW)
				_log(_on(x, 0.0, -0.3), _on(x + _odd(i, 3), 1.15, -0.62), 0.04, 0.03, WOOD, RAW)
			if not broken:
				_log(_on(-half, 1.05, -0.3), _on(half, 1.12, -0.3), 0.07, 0.06, WOOD, RAW)
		"mantlet":
			var lean := Basis(Vector3.RIGHT, -1.45 if broken else 0.2)
			for i in 6:
				_board(_on(-0.8 + i * 0.32, 0.1 if broken else 0.95 + _odd(i) * 0.08, 0.0), Vector3(0.3, 1.85, 0.09), lean, WOOD.lightened(0.2 + 0.15 * _odd(i, 1)))
			if not broken:
				for y: float in [0.5, 1.45]:
					_board(_on(0, y, 0.1 - (0.95 - y) * 0.2), Vector3(1.9, 0.13, 0.07), lean, WOOD.darkened(0.2))
				for x: float in [-0.65, 0.65]:
					_log(_on(x, 0.02, 0.95), _on(x, 1.25, 0.12), 0.05, 0.05, WOOD, RAW)
		"ram":
			var lift := 0.18 if broken else 0.0
			for x: float in [-half, half]:
				for z: float in [-1.7, 1.7]:
					_wheel(_on(x, 0.45 - lift, z), Vector3.RIGHT, 0.45)
					_log(_on(x * 0.85, 0.4, z), _on(x * 0.85, 0.7 if broken else 2.0, z), 0.09, 0.08, WOOD_DARK, RAW)
				_log(_on(x * 0.85, 0.45, -2.3), _on(x * 0.85, 0.45, 2.3), 0.11, 0.11, WOOD, RAW)
			if not broken:
				for side: float in [-1.0, 1.0]:
					_face([_on(0, 2.75, -2.4), _on(0, 2.75, 2.4), _on(side * (half + 0.2), 1.9, 2.4), _on(side * (half + 0.2), 1.9, -2.4)] if side > 0 else [_on(side * (half + 0.2), 1.9, -2.4), _on(side * (half + 0.2), 1.9, 2.4), _on(0, 2.75, 2.4), _on(0, 2.75, -2.4)], WOOD.darkened(0.1))
				# the great beam on its chains, iron head to the gate (local -z)
				_log(_on(0, 1.15, 2.2), _on(0, 1.15, -2.6), 0.28, 0.28, WOOD.lightened(0.1), RAW, 10)
				_log(_on(0, 1.15, -2.6), _on(0, 1.15, -3.2), 0.33, 0.14, IRON, IRON, 8)
				for z: float in [-1.0, 1.0]:
					_log(_on(0, 2.7, z), _on(0, 1.4, z), 0.04, 0.04, IRON)
			_banner(0.0, 2.7, 2.3, 0.9, p.team)
		"belfry":
			var top := 1.3 if broken else 4.6
			for x: float in [-half, half]:
				for z: float in [-1.4, 1.4]:
					_wheel(_on(x, 0.5, z), Vector3.RIGHT, 0.5)
					_log(_on(x * 0.9, 0.5, z), _on(x * 0.75, top, z * 0.75), 0.13, 0.1, WOOD_DARK, RAW)
			for y in 5:
				if y * 0.85 + 0.9 < top:
					_board(_on(0, y * 0.85 + 0.9, -1.25 + y * 0.05), Vector3(half * 1.9 - y * 0.1, 0.8, 0.12), Basis.IDENTITY, WOOD.lightened(0.08 * (y % 3)))
			if not broken:
				_board(_on(0, top, 0), Vector3(half * 1.8, 0.16, 2.4), Basis.IDENTITY, WOOD)
				_banner(0.0, top, 0.6, 1.2, p.team)
		"wagons":
			var many := maxi(1, int(long / 3.0))
			for i in many:
				var x := (i - (many - 1) / 2.0) * 3.0
				var slope := Basis(Vector3.BACK, 0.35 if broken else 0.0)
				var up := 0.45 if broken else 0.85
				_board(_on(x, up, 0), Vector3(2.7, 0.12, 1.3), slope, WOOD)
				for side: float in [-1.0, 1.0]:
					for y in 3:
						_board(_on(x, up + 0.22 + y * 0.24, side * 0.66), Vector3(2.75, 0.2, 0.06), slope, WOOD.lightened(0.18 + 0.1 * _odd(i * 3 + y)))
					for w: float in [-0.85, 0.85]:
						if not broken or w * side > 0:
							_wheel(_on(x + w, 0.5, side * 0.82), Vector3.BACK, 0.48)
				if not broken:
					for h in 5:
						var a := PI * h / 5.0
						var b := PI * (h + 1) / 5.0
						_face([_on(x - 1.3, 1.5 + sin(a) * 0.7, -cos(a) * 0.66), _on(x + 1.3, 1.5 + sin(a) * 0.7, -cos(a) * 0.66), _on(x + 1.3, 1.5 + sin(b) * 0.7, -cos(b) * 0.66), _on(x - 1.3, 1.5 + sin(b) * 0.7, -cos(b) * 0.66)], Color(0.78, 0.72, 0.58).darkened(0.05 * (h % 2)))
					_log(_on(x + 1.3, 0.8, 0), _on(x + 1.75, 0.75, 0), 0.05, 0.05, WOOD, RAW)
		"caltrops":
			for i in int(long * 4.0):
				var at := _on(fposmod(i * 0.618, 1.0) * long - half, 0.05, (fposmod(i * 0.755, 1.0) - 0.5) * deep * 2.0)
				var turn := Basis(Vector3.UP, i * 1.3)
				for d: Vector3 in [Vector3(0, 1, 0), Vector3(0.9, -0.33, 0), Vector3(-0.45, -0.33, 0.8), Vector3(-0.45, -0.33, -0.8)]:
					_log(at, at + turn * d * 0.13, 0.018, 0.003, IRON.lightened(0.15), IRON, 3)
		"wall":
			var wall_h: float = p.height
			if broken:
				_draw_breach(half, deep, float(p.breach_h), wall_h, true)
			else:
				# Damp battered stone plinth sunk into the turf
				_board(_on(0.0, 0.05, 0.0), Vector3(long + 0.16, 1.35, deep * 2.0 + 0.42), Basis.IDENTITY, STONE_DARK)
				# Main curtain wall body in coursed ashlar bands
				var segs := maxi(3, int(long / 2.2))
				var seg_w := long / float(segs)
				for i in segs:
					var sx := -half + (float(i) + 0.5) * seg_w
					for row in 3:
						var ry := 0.55 + float(row) * 0.88
						_board(_on(sx, ry, 0.0), Vector3(seg_w + 0.04, 0.90, deep * 2.0 + (0.08 if row == 0 else 0.0)), Basis.IDENTITY, _stone_col(i, row))
				# Heavy stone buttresses on the enemy face
				var buts := maxi(2, int(long / 6.0) + 1)
				for i in buts:
					var bx := lerpf(-half + 0.8, half - 0.8, float(i) / maxf(1.0, float(buts - 1)))
					_board(_on(bx, wall_h * 0.36 - 0.15, -deep - 0.24), Vector3(0.68, wall_h * 0.72 + 0.35, 0.55), Basis.IDENTITY, STONE_DARK)
					_board(_on(bx, wall_h * 0.72 + 0.12, -deep - 0.18), Vector3(0.74, 0.22, 0.48), Basis(Vector3.RIGHT, 0.45), STONE_WARM)
				# Overhanging stone stringcourse & flagstone wall-walk deck
				_board(_on(0.0, wall_h - 0.14, -0.05), Vector3(long + 0.12, 0.28, deep * 2.0 + 0.26), Basis.IDENTITY, STONE_DARK)
				_board(_on(0.0, wall_h - 0.02, 0.18), Vector3(long + 0.06, 0.10, deep * 2.0 - 0.32), Basis.IDENTITY, STONE_WARM)
				# Enemy-side breastwork + crenellated merlons with coping caps
				var par_z := -deep + Works.WALL_FACE * 0.45
				_board(_on(0.0, wall_h + 0.34, par_z), Vector3(long + 0.06, 0.68, Works.WALL_FACE * 0.88), Basis.IDENTITY, STONE)
				var merlons := maxi(2, int(long / 1.9))
				var m_step := long / float(merlons)
				for i in merlons:
					var mx := -half + (float(i) + 0.5) * m_step
					var mw := m_step * 0.56
					_board(_on(mx, wall_h + 0.96, par_z), Vector3(mw, 0.62, Works.WALL_FACE * 0.88), Basis.IDENTITY, _stone_col(i, 2))
					_board(_on(mx, wall_h + 1.32, par_z), Vector3(mw + 0.10, 0.14, Works.WALL_FACE * 0.96), Basis.IDENTITY, STONE_DARK)
					if i % 2 == 0:
						_board(_on(mx, wall_h + 0.92, -deep - 0.01), Vector3(0.12, 0.48, 0.08), Basis.IDENTITY, SLIT)
				# Low inner lip rail along the home edge of the wall-walk
				_board(_on(0.0, wall_h + 0.16, deep - 0.12), Vector3(long, 0.28, 0.24), Basis.IDENTITY, STONE_DARK)
				# Home-side stone-and-timber access stair ramp
				_draw_ramp(half, deep, deep + float(p.ramp), wall_h)
		"tower":
			var th: float = p.height
			if broken:
				_draw_breach(half, deep, float(p.breach_h), th, true)
			else:
				# Deep battered plinth & heavy bastion body
				_board(_on(0.0, 0.1, 0.0), Vector3(long + 0.38, 1.5, deep * 2.0 + 0.48), Basis.IDENTITY, STONE_DARK)
				_board(_on(0.0, th * 0.5, 0.0), Vector3(long + 0.08, th, deep * 2.0), Basis.IDENTITY, STONE)
				# Corner quoin piers & recessed arrow slits facing the attacker
				for sx: float in [-1.0, 1.0]:
					var qx := sx * (half - 0.25)
					for sz: float in [-1.0, 1.0]:
						_board(_on(qx, th * 0.5, sz * (deep - 0.2)), Vector3(0.72, th + 0.15, 0.72), Basis.IDENTITY, STONE_DARK if sz < 0 else STONE_WARM)
				for ax: float in [-half * 0.5, 0.0, half * 0.5]:
					_board(_on(ax, th * 0.58, -deep - 0.02), Vector3(0.16, 0.92, 0.08), Basis.IDENTITY, SLIT)
					_board(_on(ax, th * 0.58, -deep + 0.02), Vector3(0.42, 0.14, 0.08), Basis.IDENTITY, SLIT)
				# Corbel overhang & flat fighting deck
				_board(_on(0.0, th - 0.18, 0.0), Vector3(long + 0.42, 0.32, deep * 2.0 + 0.44), Basis.IDENTITY, STONE_DARK)
				_board(_on(0.0, th - 0.02, 0.0), Vector3(long + 0.24, 0.12, deep * 2.0 + 0.24), Basis.IDENTITY, STONE_WARM)
				# Crenellated front parapet & partial side return merlons (leaves wall-walk sides open)
				var par_z := -deep + Works.WALL_FACE * 0.45
				_board(_on(0.0, th + 0.38, par_z), Vector3(long + 0.26, 0.76, Works.WALL_FACE * 0.9), Basis.IDENTITY, STONE)
				var merlons := maxi(3, int(long / 1.65))
				var m_step := long / float(merlons)
				for i in merlons:
					var mx := -half + (float(i) + 0.5) * m_step
					var mw := m_step * 0.58
					_board(_on(mx, th + 1.04, par_z), Vector3(mw, 0.66, Works.WALL_FACE * 0.9), Basis.IDENTITY, _stone_col(i, 2))
					_board(_on(mx, th + 1.42, par_z), Vector3(mw + 0.10, 0.16, Works.WALL_FACE), Basis.IDENTITY, STONE_DARK)
				# Side corner crenellation teeth near the enemy face
				for sx: float in [-1.0, 1.0]:
					_board(_on(sx * (half - 0.35), th + 0.66, -deep + 1.35), Vector3(0.68, 1.28, 0.85), Basis.IDENTITY, STONE_DARK)
					_board(_on(sx * (half - 0.35), th + 1.36, -deep + 1.35), Vector3(0.78, 0.16, 0.95), Basis.IDENTITY, STONE_WARM)
				# Tall banner waving over the bastion
				_banner(half - 0.65, th + 0.04, -deep + 0.85, 3.6, p.team)
				# Home-side stair ramp
				_draw_ramp(half, deep, deep + float(p.ramp), th)
		"gate":
			var jamb_w := Works.GATE_JAMB
			var clear_w := maxf(1.6, long - jamb_w * 2.0)
			var arch_y := 3.6
			var pier_h := 4.8
			# Flanking battered stone gatehouse piers (stay standing even after doors break)
			for sx: float in [-1.0, 1.0]:
				var px := sx * (half - jamb_w * 0.5)
				_board(_on(px, 0.15, 0.0), Vector3(jamb_w + 0.48, 1.55, deep * 2.0 + 0.62), Basis.IDENTITY, STONE_DARK)
				# Coursed ashlar pier tiers for medieval stone texture
				for row in 4:
					var ry := 0.85 + float(row) * 1.05
					_board(_on(px, ry, 0.0), Vector3(jamb_w + 0.26, 1.02, deep * 2.0 + 0.32), Basis.IDENTITY, _stone_col(row + (1 if sx > 0 else 0), row))
				_board(_on(px, pier_h - 0.1, 0.0), Vector3(jamb_w + 0.52, 0.34, deep * 2.0 + 0.56), Basis.IDENTITY, STONE_DARK)
				# Front vertical slit on each gate pier
				_board(_on(px, 2.5, -deep - 0.17), Vector3(0.14, 0.82, 0.08), Basis.IDENTITY, SLIT)
				_board(_on(px, 2.5, deep + 0.17), Vector3(0.14, 0.68, 0.08), Basis.IDENTITY, SLIT)
				# Twin corner merlons crowning each pier
				for mz: float in [-deep * 0.62, deep * 0.62]:
					_board(_on(px, pier_h + 0.42, mz), Vector3(jamb_w + 0.34, 0.72, 0.76), Basis.IDENTITY, STONE_WARM)
					_board(_on(px, pier_h + 0.84, mz), Vector3(jamb_w + 0.44, 0.16, 0.86), Basis.IDENTITY, STONE_DARK)
				_banner(px, pier_h + 0.05, 0.0, 3.0, p.team)
			# Overhead battlemented gatehouse bridge spanning above the archway
			var br_segs := maxi(3, int(clear_w / 1.4))
			for i in br_segs:
				var bx := lerpf(-clear_w * 0.5, clear_w * 0.5, (float(i) + 0.5) / float(br_segs))
				_board(_on(bx, arch_y + 0.55, 0.0), Vector3(clear_w / float(br_segs) + 0.08, 1.15, deep * 2.0 + 0.14), Basis.IDENTITY, _stone_col(i, 1))
			# Corbelled stone trim bands on both faces of the gatehouse bridge
			for fz: float in [-deep - 0.12, deep + 0.12]:
				_board(_on(0.0, arch_y + 1.05, fz), Vector3(clear_w + 0.52, 0.24, 0.34), Basis.IDENTITY, STONE_DARK)
				_board(_on(0.0, arch_y + 0.04, fz * 0.96), Vector3(clear_w + 0.42, 0.18, 0.28), Basis.IDENTITY, STONE_DARK)
			# Clean arched stone trim framing both doorway openings (no poking blocks)
			var arch_r := clear_w * 0.5
			var v_cnt := 9
			for fz: float in [-deep - 0.04, deep + 0.04]:
				for i in v_cnt:
					var ang := lerpf(0.08, PI - 0.08, float(i) / float(v_cnt - 1))
					var vx := cos(ang) * arch_r
					var vy := arch_y - 0.55 + sin(ang) * 0.58
					var vb := Basis(Vector3.BACK, ang - PI * 0.5)
					_board(_on(vx, vy, fz), Vector3(0.46, 0.30, 0.24), vb, STONE_DARK if i == v_cnt / 2 else STONE_WARM)
			var br_merlons := maxi(2, int(clear_w / 1.4))
			for i in br_merlons:
				var mx := lerpf(-clear_w * 0.4, clear_w * 0.4, float(i) / maxf(1.0, float(br_merlons - 1)))
				_board(_on(mx, arch_y + 1.52, -deep + 0.2), Vector3(0.75, 0.68, 0.58), Basis.IDENTITY, _stone_col(i, 2))
				_board(_on(mx, arch_y + 1.92, -deep + 0.2), Vector3(0.84, 0.16, 0.68), Basis.IDENTITY, STONE_DARK)
				_board(_on(mx, arch_y + 1.42, deep - 0.2), Vector3(0.75, 0.48, 0.52), Basis.IDENTITY, _stone_col(i + 1, 1))
				_board(_on(mx, arch_y + 1.72, deep - 0.2), Vector3(0.84, 0.14, 0.62), Basis.IDENTITY, STONE_DARK)
			# Raised iron portcullis teeth tucked under the stone arch
			var teeth := maxi(4, int(clear_w / 0.55))
			for i in teeth:
				var tx := lerpf(-clear_w * 0.44, clear_w * 0.44, float(i) / maxf(1.0, float(teeth - 1)))
				_log(_on(tx, arch_y - 0.65, -deep * 0.55), _on(tx, arch_y + 0.02, -deep * 0.55), 0.045, 0.055, IRON, IRON, 4)
			_board(_on(0.0, arch_y - 0.22, -deep * 0.55), Vector3(clear_w, 0.12, 0.10), Basis.IDENTITY, IRON)
			if broken:
				# Shattered oak gate leaves flung inward against the piers, wide clear archway
				for sx: float in [-1.0, 1.0]:
					var leaf_b := Basis(Vector3.UP, sx * -1.18) * Basis(Vector3.BACK, sx * 0.16)
					_board(_on(sx * (clear_w * 0.44), 1.35, 0.95), Vector3(clear_w * 0.46, 2.75, 0.24), leaf_b, WOOD_DARK)
					for ry: float in [0.55, 1.45, 2.25]:
						_board(_on(sx * (clear_w * 0.44), ry, 0.95), Vector3(clear_w * 0.45, 0.10, 0.28), leaf_b, IRON)
				for i in 8:
					_board(_on(_odd(i, 9) * clear_w * 0.75, 0.07, 0.5 + _odd(i, 10) * 1.4), Vector3(0.95, 0.08, 0.18), Basis(Vector3.UP, _odd(i) * 3.1), WOOD if i % 2 == 0 else RAW)
			else:
				# Heavy intact iron-bound oak double doors sealing the archway
				for sx: float in [-1.0, 1.0]:
					var dx := sx * (clear_w * 0.25)
					_board(_on(dx, 1.80, -0.15), Vector3(clear_w * 0.49, 3.60, 0.28), Basis.IDENTITY, WOOD_DARK)
					# Vertical oak plank seams
					for k in 3:
						_board(_on(dx + (k - 1) * clear_w * 0.14, 1.80, -0.30), Vector3(clear_w * 0.11, 3.52, 0.06), Basis.IDENTITY, WOOD.darkened(0.08 * (k % 2)))
					# Forged iron strap hinges
					for ry: float in [0.65, 1.75, 2.85]:
						_board(_on(dx, ry, -0.31), Vector3(clear_w * 0.48, 0.14, 0.08), Basis.IDENTITY, IRON)
					# Iron ring knocker
					_log(_on(sx * 0.35, 1.45, -0.36), _on(sx * 0.35, 1.25, -0.36), 0.11, 0.11, IRON, IRON, 8)
		"ladder" when p.get("belfry", false):
			var h: float = p.height + 0.15
			for x: float in [-half, half]:
				for z: float in [-deep, -0.2]:
					_wheel(_on(x, 0.5, z), Vector3.RIGHT, 0.5)
					_log(_on(x, 0.4, z), _on(x * 0.85, h + 1.4, z), 0.13, 0.1, WOOD_DARK, RAW)
				_log(_on(x, h + 1.0, -deep), _on(x, h + 1.0, deep - 0.6), 0.07, 0.07, WOOD, RAW)
			for k in 10:
				var t := (k + 0.5) / 10.0
				_board(_on(0, t * h, -deep + t * deep * 2.0), Vector3(half * 1.9, 0.12, deep * 0.22), Basis.IDENTITY, WOOD.lightened(0.1 * (k % 2)))
			_banner(0.0, h + 1.2, -0.2, 1.1, p.team)
		"ladder":
			var lh: float = p.height
			if broken:
				for i in 6:
					var side_x := -0.75 if i < 3 else 0.75
					_log(_on(side_x + _odd(i, 1) * 0.4, 0.08, -1.4 + _odd(i, 2) * 1.2), _on(side_x + _odd(i, 3) * 0.6, 0.10, 0.5 + _odd(i, 4) * 1.2), 0.055, 0.05, WOOD, RAW)
			else:
				# Twin lashed oak assault ladders spanning cleanly up the wall face (-deep -> +deep)
				for sub: float in [-0.66, 0.66]:
					for rail: float in [-0.38, 0.38]:
						var rx := sub + rail
						_log(_on(rx, 0.04, -deep - 0.26), _on(rx, lh + 0.62, deep - 0.20), 0.075, 0.065, WOOD_DARK, RAW, 6)
						# Forged iron grappling hook biting over the stone parapet
						_log(_on(rx, lh + 0.62, deep - 0.20), _on(rx, lh + 0.68, deep + 0.44), 0.05, 0.042, IRON, IRON, 5)
						_log(_on(rx, lh + 0.68, deep + 0.44), _on(rx, lh + 0.28, deep + 0.48), 0.042, 0.03, IRON, IRON, 5)
					var rungs := maxi(8, int(lh / 0.32))
					for i in rungs:
						var t := (float(i) + 0.5) / float(rungs)
						var ry := t * lh + 0.06
						var rz := lerpf(-deep - 0.26, deep - 0.20, t)
						_log(_on(sub - 0.40, ry, rz), _on(sub + 0.40, ry, rz), 0.045, 0.045, RAW.darkened(0.16 + 0.1 * _odd(i, 3)), RAW, 5)
				# Cross-lashings tying the twin assault ladders together
				for t: float in [0.22, 0.55, 0.88]:
					_log(_on(-1.08, t * lh + 0.06, lerpf(-deep - 0.26, deep - 0.20, t)), _on(1.08, t * lh + 0.06, lerpf(-deep - 0.26, deep - 0.20, t)), 0.052, 0.052, ROPE, ROPE, 5)
	if p.type not in ["caltrops", "wall", "tower", "gate", "ladder", "ram", "belfry"] and not broken:
		_log(_on(half, 0, 0.4), _on(half, 2.5, 0.4), 0.035, 0.025, WOOD, RAW, 5)
		_face([_on(half, 2.45, 0.4), _on(half - 0.75, 2.27, 0.46), _on(half, 2.0, 0.4)], TEAM[p.team])
	var m := MeshInstance3D.new()
	m.mesh = _st.commit()
	if not _skin:
		_skin = Scenery.built_material(0.95, 0.12, true)
	m.material_override = _skin
	if p.type in ["caltrops", "ditch"]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_n.add_child(m)
	return _n
