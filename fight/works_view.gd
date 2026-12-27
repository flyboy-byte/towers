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

const WOOD := Color(0.36, 0.25, 0.15)
const EARTH := Color(0.27, 0.19, 0.12)
const TEAM := [Color(0.7, 0.12, 0.12), Color(0.12, 0.25, 0.7)]

func _bit(to: Node3D, size: Vector3, at: Vector3, col: Color, tilt := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Unit.box(size.x, size.y, size.z)
	m.material_override = Unit.mat(col)
	m.position = at
	m.rotation = tilt
	to.add_child(m)

# in its own frame x runs along it and +z is home
func _piece(p: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(p.x, World.ground(p.x, p.z), p.z)
	n.basis = Basis(Vector3(p.along.x, 0, p.along.y) * signf(p.along.x * p.across.y - p.along.y * p.across.x), Vector3.UP, Vector3(p.across.x, 0, p.across.y))
	var long: float = p.half * 2.0
	var broken: bool = p.broken
	match p.type:
		"stakes":
			for i in int(long / 0.55):
				_bit(n, Vector3(0.1, 1.9, 0.1), Vector3(-p.half + 0.3 + i * 0.55, 0.1 if broken else 0.6, 0.2 * (i % 2)), WOOD, Vector3(-1.5 if broken else -0.85, 0.0, 0.0))
		"ditch":
			_bit(n, Vector3(long, 0.06, p.deep * 1.9), Vector3(0, 0.0, 0), EARTH.darkened(0.45))
			_bit(n, Vector3(long, 0.7, 1.1), Vector3(0, 0.12, p.deep + 0.8), EARTH, Vector3(PI / 4, 0, 0))
		"barricade":
			for i in int(long / 0.9):
				_bit(n, Vector3(0.8, 0.35 if broken else 1.0 + 0.15 * (i % 2), 0.7), Vector3(-p.half + 0.5 + i * 0.9, 0.1 if broken else 0.5, 0), WOOD.lightened(0.08 * (i % 3)), Vector3(0, 0.4 * (i % 2), 0.0))
			if not broken:
				_bit(n, Vector3(long, 0.14, 0.14), Vector3(0, 1.1, -0.35), WOOD)
		"mantlet":
			_bit(n, Vector3(1.9, 1.8, 0.12), Vector3(0, 0.1 if broken else 0.95, 0), WOOD.lightened(0.1), Vector3(-1.5 if broken else 0.18, 0, 0))
		"wagons":
			for i in maxi(1, int(long / 3.0)):
				var x: float = (i - (maxi(1, int(long / 3.0)) - 1) / 2.0) * 3.0
				_bit(n, Vector3(2.8, 0.4 if broken else 1.5, 1.5), Vector3(x, 0.3 if broken else 1.25, 0), WOOD.lightened(0.05 * (i % 2)))
				for w in [-0.9, 0.9]:
					_bit(n, Vector3(0.9, 0.9, 0.12), Vector3(x + w, 0.45, -0.8), WOOD.darkened(0.4))
		"caltrops":
			for i in int(long * 5.0):
				_bit(n, Vector3(0.09, 0.09, 0.09), Vector3(fposmod(i * 0.618, 1.0) * long - p.half, 0.05, (fposmod(i * 0.755, 1.0) - 0.5) * p.deep * 2.0), Color(0.25, 0.25, 0.28), Vector3(i, i * 2.0, 0))
	if p.type != "caltrops" and not broken:
		_bit(n, Vector3(0.05, 2.4, 0.05), Vector3(p.half, 1.2, 0.4), WOOD)
		_bit(n, Vector3(0.5, 0.3, 0.03), Vector3(p.half - 0.25, 2.2, 0.4), TEAM[p.team])
	return n
