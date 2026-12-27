class_name WorksView
extends Node3D
# Draws the field works. Looks only: it reads Works and changes nothing.

var _seen := -1
var _made: Array = []

func _process(_delta: float) -> void:
	if _seen == Works.changed:
		return
	_seen = Works.changed
	for n: Node in _made:
		n.queue_free()
	_made.clear()
	for p in Works.pieces:
		var n := _piece(p)
		add_child(n)
		_made.append(n)

const WOOD := Color(0.40, 0.28, 0.17)
const RAW := Color(0.66, 0.52, 0.33)      # fresh cut wood
const EARTH := Color(0.30, 0.21, 0.13)
const PIT := Color(0.09, 0.065, 0.045)
const IRON := Color(0.30, 0.30, 0.33)
const ROPE := Color(0.62, 0.52, 0.34)
const TEAM := [Color(0.7, 0.12, 0.12), Color(0.12, 0.25, 0.7)]

static var _skin: StandardMaterial3D
var _st: SurfaceTool
var _p: Dictionary
var _n: Node3D

# the same crooked log every time, so a piece does not change shape when it is hit
func _odd(i: int, k := 0) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233 + _p.x * 3.7) * 43758.5453, 1.0) - 0.5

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
			# from the enemy's lip, down into the dark, up the bank and home
			var shape := [[-1.25, 0.03, EARTH.lightened(0.08)], [-0.95, 0.05, PIT], [0.75, 0.05, PIT], [1.0, 0.12, EARTH.darkened(0.2)], [1.5, 0.62, EARTH], [1.95, 0.55, EARTH.lightened(0.05)], [2.7, 0.0, EARTH.darkened(0.1)]]
			for i in parts:
				for j in shape.size() - 1:
					var pts := []
					for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var s: Array = shape[c[1]]
						var end := 0.25 if c[0] in [0, parts] else 1.0
						var rough := _odd(c[0], c[1]) * (0.22 if s[1] > 0.3 else 0.06)
						pts.append(_on(-half + long * c[0] / parts, maxf(0.03, (s[1] + rough) * (end if s[1] > 0.3 else 1.0)), s[0] * p.deep + rough))
					pts.reverse()
					_face(pts, (shape[j][2] as Color).lightened(0.12 * maxf(0.0, _odd(i, j))))
		"barricade":
			for i in int(long / 0.85):
				var x := -half + 0.45 + i * 0.85
				if broken:
					_board(_on(x, 0.14, _odd(i, 1)), Vector3(0.9, 0.09, 0.25), Basis(Vector3.UP, _odd(i) * 3.0), WOOD.lightened(0.15 * _odd(i, 2)))
					continue
				match i % 3:
					0:      # a barrel
						_log(_on(x, 0.0, 0.05), _on(x, 0.48, 0.05), 0.30, 0.37, WOOD.lightened(0.08), RAW, 10)
						_log(_on(x, 0.48, 0.05), _on(x, 0.95, 0.05), 0.37, 0.30, WOOD.lightened(0.04), RAW, 10)
						_log(_on(x, 0.22, 0.05), _on(x, 0.28, 0.05), 0.35, 0.36, IRON, IRON, 10)
						_log(_on(x, 0.68, 0.05), _on(x, 0.74, 0.05), 0.36, 0.35, IRON, IRON, 10)
					1:      # a crate with a sack on it
						_board(_on(x, 0.36, 0.0), Vector3(0.78, 0.72, 0.68), Basis(Vector3.UP, _odd(i) * 0.5), RAW.darkened(0.25))
						_log(_on(x - 0.3, 0.86, 0.0), _on(x + 0.3, 0.88, 0.05), 0.17, 0.2, ROPE.darkened(0.1), ROPE, 8)
					2:      # a trestle table on its side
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
					# a cloth over hoops, and a pole to the next one
					for h in 5:
						var a := PI * h / 5.0
						var b := PI * (h + 1) / 5.0
						_face([_on(x - 1.3, 1.5 + sin(a) * 0.7, -cos(a) * 0.66), _on(x + 1.3, 1.5 + sin(a) * 0.7, -cos(a) * 0.66), _on(x + 1.3, 1.5 + sin(b) * 0.7, -cos(b) * 0.66), _on(x - 1.3, 1.5 + sin(b) * 0.7, -cos(b) * 0.66)], Color(0.78, 0.72, 0.58).darkened(0.05 * (h % 2)))
					_log(_on(x + 1.3, 0.8, 0), _on(x + 1.75, 0.75, 0), 0.05, 0.05, WOOD, RAW)
		"caltrops":
			for i in int(long * 4.0):
				var at := _on(fposmod(i * 0.618, 1.0) * long - half, 0.05, (fposmod(i * 0.755, 1.0) - 0.5) * p.deep * 2.0)
				var turn := Basis(Vector3.UP, i * 1.3)
				for d: Vector3 in [Vector3(0, 1, 0), Vector3(0.9, -0.33, 0), Vector3(-0.45, -0.33, 0.8), Vector3(-0.45, -0.33, -0.8)]:
					_log(at, at + turn * d * 0.13, 0.018, 0.003, IRON.lightened(0.15), IRON, 3)
	if p.type != "caltrops" and not broken:
		_log(_on(half, 0, 0.4), _on(half, 2.5, 0.4), 0.035, 0.025, WOOD, RAW, 5)
		_face([_on(half, 2.45, 0.4), _on(half - 0.75, 2.27, 0.46), _on(half, 2.0, 0.4)], TEAM[p.team])
	var m := MeshInstance3D.new()
	m.mesh = _st.commit()
	if not _skin:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.vertex_color_is_srgb = true
		_skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		_skin.roughness = 0.95
	m.material_override = _skin
	if p.type in ["caltrops", "ditch"]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_n.add_child(m)
	return _n
