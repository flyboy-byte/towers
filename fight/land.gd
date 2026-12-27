class_name Land
# What the ground does to men: where they cannot walk, how to get round it, what
# slows them, and how a general is told about it.

static var rough := false           # is there anything on this field to walk round?
static var woods := false
static var _nav: AStarGrid2D

static func survey() -> void:
	rough = false
	woods = false
	_nav = AStarGrid2D.new()
	var w := int(World.half) + 3
	var d := int(World.edge) + 3
	_nav.region = Rect2i(-w, -d, w * 2 + 1, d * 2 + 1)
	_nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav.update()
	for x in range(-w, w + 1):
		for z in range(-d, d + 1):
			if shut(x, z):
				rough = true
				_nav.set_point_solid(Vector2i(x, z))
			elif World.water(x, z) > 0.1:
				_nav.set_point_weight_scale(Vector2i(x, z), 1.6)
			if World.wood(x, z) > 0.4:
				woods = true

static func shut(x: float, z: float) -> bool:
	return World.solid(x, z) or World.water(x, z) > 0.9

static func pace(at: Vector3, mounted: bool) -> float:
	var slow := 1.0 - 1.4 * minf(World.water(at.x, at.z), 0.4)
	if woods:
		slow *= 1.0 - World.wood(at.x, at.z) * (0.5 if mounted else 0.15)
	return slow

static func straight(a: Vector3, b: Vector3) -> bool:
	var far := Vector2(b.x - a.x, b.z - a.z).length()
	var n := ceili(far)
	for i in range(1, n):
		var t := float(i) / n
		if shut(lerpf(a.x, b.x, t), lerpf(a.z, b.z, t)):
			return false
	return true

static func open_near(at: Vector3) -> Vector3:
	if not rough or not shut(at.x, at.z):
		return at
	for r in range(1, 14):
		for i in 12:
			var p := at + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 12.0)
			if absf(p.x) < World.half and absf(p.z) < World.edge and not shut(p.x, p.z):
				return p
	return at

# the next stretch toward a place he cannot walk straight to; ZERO if he can
static func way(a: Vector3, b: Vector3) -> Vector3:
	if not rough or straight(a, b):
		return Vector3.ZERO
	var from := open_near(Vector3(roundf(a.x), 0, roundf(a.z)))
	var to := open_near(Vector3(roundf(b.x), 0, roundf(b.z)))
	var path := _nav.get_id_path(_cell(from), _cell(to), true)
	if path.size() < 2:
		return Vector3.ZERO
	for i in range(mini(path.size() - 1, 16), 0, -3):
		var p := Vector3(path[i].x, 0, path[i].y)
		if i <= 3 or straight(a, p):
			return Vector3(p.x - a.x, 0, p.z - a.z)
	return Vector3.ZERO

static func _cell(at: Vector3) -> Vector2i:
	var r := _nav.region
	return Vector2i(clampi(roundi(at.x), r.position.x, r.end.x - 1), clampi(roundi(at.z), r.position.y, r.end.y - 1))

# how much further back than usual the armies start
static func gap() -> float:
	return (World.edge - 30.0) * 0.6

# the field as a general of that side sees it
static func told(team: int) -> Dictionary:
	var out := []
	for f: Dictionary in World.features():
		out.append({"name": str(f.name), "kind": str(f.kind), "side": roundi(Command.across(team, f.x)), "ahead": roundi(Command.ahead(team, f.z)), "width": roundi(f.w), "depth": roundi(f.d)})
	return {"map": World.map, "half_width": int(World.half), "half_depth": int(World.edge), "your_z_0_is_ahead": -roundi(gap()), "features": out.slice(0, 24)}
