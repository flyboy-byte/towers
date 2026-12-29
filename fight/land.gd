class_name Land
# What the ground does to men: where they cannot walk, how to get round it, what
# slows them, and how a general is told about it.

static var rough := false           # is there anything on this field to walk round?
static var woods := false
static var _nav: AStarGrid2D
static var _ride: AStarGrid2D       # horses are stopped by more than men are
# The same field turned over, for whoever walks toward -z. Between two ways just as long the search takes the first it meets,
# which on one grid is not the same way for both sides: at the bridge one army came to the crossing better than the other.
static var _nav_over: AStarGrid2D
static var _ride_over: AStarGrid2D

static func _grid() -> AStarGrid2D:
	var w := int(World.half) + 3
	var d := int(World.edge) + 3
	var nav := AStarGrid2D.new()
	nav.region = Rect2i(-w, -d, w * 2 + 1, d * 2 + 1)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	return nav

static func survey() -> void:
	rough = false
	woods = false
	_nav = _grid()
	_nav_over = _grid()
	var w := int(World.half) + 3
	var d := int(World.edge) + 3
	for x in range(-w, w + 1):
		for z in range(-d, d + 1):
			if shut(x, z):
				rough = true
				_nav.set_point_solid(Vector2i(x, z))
				_nav_over.set_point_solid(Vector2i(x, -z))
			elif World.water(x, z) > 0.1:
				_nav.set_point_weight_scale(Vector2i(x, z), 1.6)
				_nav_over.set_point_weight_scale(Vector2i(x, -z), 1.6)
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
		_ride = _grid()
		_ride_over = _grid()
	for x in range(-w, w + 1):
		for z in range(-d, d + 1):
			var cell := Vector2i(x, z)
			var closed := World.solid(x, z) or World.water(x, z) > 0.9
			var over := Vector2i(x, -z)
			var no_foot: bool = closed or Works.bar(x, z, false, 0.6) != null
			var no_horse: bool = closed or Works.bar(x, z, true, 0.6) != null
			var slow := 1.6 if World.water(x, z) > 0.1 else 1.0
			var trudge := slow / Works.pace(x, z, false)
			_nav.set_point_solid(cell, no_foot)
			_nav_over.set_point_solid(over, no_foot)
			_ride.set_point_solid(cell, no_horse)
			_ride_over.set_point_solid(over, no_horse)
			_ride.set_point_weight_scale(cell, slow)
			_ride_over.set_point_weight_scale(over, slow)
			_nav.set_point_weight_scale(cell, trudge)
			_nav_over.set_point_weight_scale(over, trudge)

static func shut(x: float, z: float, mounted := false, team := -1) -> bool:
	return World.shut(x, z) or Works.pieces and Works.bar(x, z, mounted, 0.0, team) != null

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

# nearest cell open in both the world and the padded A* grid, staying on this side of walls
static func _nav_open(at: Vector3, mounted: bool, nav: AStarGrid2D, up := 1.0) -> Vector3:
	var c := _cell(at)
	if not rough or (not nav.is_point_solid(c) and not shut(c.x, c.y, mounted)):
		return Vector3(c.x, 0, c.y)
	var fallback := Vector3.INF
	for r in range(1, 14):
		for i in 12:
			var p := Vector3(c.x, 0, c.y) + Vector3(r, 0, 0).rotated(Vector3.UP, TAU * i / 12.0 * up)
			if absf(p.x) >= World.half or absf(p.z) >= World.edge:
				continue
			var pc := _cell(p)
			if nav.is_point_solid(pc) or shut(pc.x, pc.y, mounted):
				continue
			var cp := Vector3(pc.x, 0, pc.y)
			if straight(at, cp, mounted):
				return cp
			if fallback == Vector3.INF:
				fallback = cp
	return fallback if fallback != Vector3.INF else Vector3(c.x, 0, c.y)

# the next stretch toward a place he cannot walk straight to; ZERO if he can
static func way(a: Vector3, b: Vector3, mounted := false) -> Vector3:
	if not rough or straight(a, b, mounted):
		return Vector3.ZERO
	var nav := _ride if mounted and _ride else _nav
	var up := -1.0 if a.z > b.z else 1.0
	var from := _nav_open(a, mounted, nav, up)
	var to := _nav_open(b, mounted, nav, up)
	var path := walk(_cell(from), _cell(to), mounted)
	if path.size() < 2:
		return Vector3.ZERO
	var last := mini(path.size() - 1, 16)
	for i in range(last, 0, -2):
		var p := Vector3(path[i].x, 0, path[i].y)
		if straight(a, p, mounted):
			return Vector3(p.x - a.x, 0, p.z - a.z)
	var first := Vector3(path[1].x, 0, path[1].y)
	if not straight(a, first, mounted) and _cell(from) != _cell(a):
		return Vector3(from.x - a.x, 0, from.z - a.z)
	return Vector3(first.x - a.x, 0, first.z - a.z)

# the cheapest cells from one to another, the same for a man going up the field as for one coming down it
static func walk(from: Vector2i, to: Vector2i, mounted := false) -> Array[Vector2i]:
	var horse := mounted and _ride != null
	if from.y <= to.y:
		return (_ride if horse else _nav).get_id_path(from, to, true)
	var path := (_ride_over if horse else _nav_over).get_id_path(Vector2i(from.x, -from.y), Vector2i(to.x, -to.y), true)
	for i in path.size():
		path[i].y = -path[i].y
	return path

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
	var told_siege := {}
	if Siege.on:
		var zone := Siege.zone(team)
		told_siege = {"role": Siege.role(team), "purse_times": Siege.PURSE if team == Siege.ATK else 1.0,
			"your_z": [snappedf(zone.lo, 0.5), zone.hi], "your_x": roundi(zone.half), "time_limit": int(Siege.LIMIT), "hold_seconds": int(Siege.HOLD),
			"courtyard": {"side": 0, "ahead": roundi(Command.ahead(team, Siege.centre().z)), "radius": int(Siege.RADIUS)}}
	var told_relief := Relief.told(team)
	return {"siege": told_siege, "relief": told_relief, "map": World.map, "half_width": int(World.half), "half_depth": int(World.edge), "your_z_0_is_ahead": -roundi(gap()), "features": out.slice(0, 24)}
