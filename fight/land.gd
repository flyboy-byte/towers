class_name Land
# What the ground does to men: where they cannot walk, how to get round it, what
# slows them, and how a general is told about it.

static var rough := false           # is there anything on this field to walk round?
static var woods := false
static var _nav: AStarGrid2D
static var _ride: AStarGrid2D       # horses are stopped by more than men are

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
	_ride = null
	_natural = rough
	if World.map == "keep":
		Works.build_keep(World.keep_layout())
	works()

# what the generals have built, or what is left of it; asked again when that changes
static var _natural := false
static var _works_seen := -1
static func works_stale() -> bool:
	return _works_seen != Works.version

static func works() -> void:
	_works_seen = Works.version
	rough = _natural or not Works.pieces.is_empty()
	if _ride or Works.pieces:
		_fence()

# kept apart from works(): in one function with its early return, Godot 4.8 crashed
static func _fence() -> void:
	var w := int(World.half) + 3
	var d := int(World.edge) + 3
	if _ride == null:
		_ride = AStarGrid2D.new()
		_ride.region = Rect2i(-w, -d, w * 2 + 1, d * 2 + 1)
		_ride.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_ride.update()
	for x in range(-w, w + 1):
		for z in range(-d, d + 1):
			var cell := Vector2i(x, z)
			var closed := World.solid(x, z) or World.water(x, z) > 0.9
			_nav.set_point_solid(cell, closed or Works.bar(x, z, false, 0.6) != null)
			_ride.set_point_solid(cell, closed or Works.bar(x, z, true, 0.6) != null)
			var slow := 1.6 if World.water(x, z) > 0.1 else 1.0
			_ride.set_point_weight_scale(cell, slow)
			_nav.set_point_weight_scale(cell, slow / Works.pace(x, z, false))

static func shut(x: float, z: float, mounted := false) -> bool:
	return World.shut(x, z) or Works.pieces and Works.bar(x, z, mounted) != null

static func pace(at: Vector3, mounted: bool, team := -1) -> float:
	var slow := 1.0 - 1.4 * minf(World.water(at.x, at.z), 0.4)
	if woods:
		slow *= 1.0 - World.wood(at.x, at.z) * (0.5 if mounted else 0.15)
	return slow if Works.pieces.is_empty() else slow * Works.pace(at.x, at.z, mounted, team)

static func straight(a: Vector3, b: Vector3, mounted := false) -> bool:
	var far := Vector2(b.x - a.x, b.z - a.z).length()
	var n := ceili(far * (1.0 if Works.pieces.is_empty() else 2.0))
	for i in range(1, n):
		var t := float(i) / n
		if shut(lerpf(a.x, b.x, t), lerpf(a.z, b.z, t), mounted):
			return false
	return true

static func open_near(at: Vector3, mounted := false) -> Vector3:
	if not rough or not shut(at.x, at.z, mounted):
		return at
	for r in range(1, 14):
		for i in 12:
			var p := at + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 12.0)
			if absf(p.x) < World.half and absf(p.z) < World.edge and not shut(p.x, p.z, mounted):
				return p
	return at

# the next stretch toward a place he cannot walk straight to; ZERO if he can
static func way(a: Vector3, b: Vector3, mounted := false) -> Vector3:
	if not rough or straight(a, b, mounted):
		return Vector3.ZERO
	var from := open_near(Vector3(roundf(a.x), 0, roundf(a.z)), mounted)
	var to := open_near(Vector3(roundf(b.x), 0, roundf(b.z)), mounted)
	var path := (_ride if mounted and _ride else _nav).get_id_path(_cell(from), _cell(to), true)
	if path.size() < 2:
		return Vector3.ZERO
	for i in range(mini(path.size() - 1, 16), 0, -3):
		var p := Vector3(path[i].x, 0, path[i].y)
		if i <= 3 or straight(a, p, mounted):
			return Vector3(p.x - a.x, 0, p.z - a.z)
	return Vector3.ZERO

static func _cell(at: Vector3) -> Vector2i:
	var r := _nav.region
	return Vector2i(clampi(roundi(at.x), r.position.x, r.end.x - 1), clampi(roundi(at.z), r.position.y, r.end.y - 1))

# how much further back than usual the armies start
static func gap() -> float:
	return (World.edge - 30.0) * 0.8

# the field as a general of that side sees it
static func told(team: int) -> Dictionary:
	var out := []
	for f: Dictionary in World.features():
		out.append({"name": str(f.name), "kind": str(f.kind), "side": roundi(Command.across(team, f.x)), "ahead": roundi(Command.ahead(team, f.z)), "width": roundi(f.w), "depth": roundi(f.d)})
	return {"map": World.map, "half_width": int(World.half), "half_depth": int(World.edge), "your_z_0_is_ahead": -roundi(gap()), "features": out.slice(0, 24)}
