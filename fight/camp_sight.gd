class_name CampSight extends RefCounted
# Where things lie while placing: what is under the pointer, how much room a company takes, where a drawn line puts its men.

var camp: Camp

func _init(of: Camp) -> void:
	camp = of

# an end brought near the end of another piece joins it, so a fence has no hole by accident
func _join_ends(which: int, x: float, z: float) -> Vector2:
	var fences := ["stakes", "ditch", "barricade", "wagons", "mantlet"]
	var at := Vector2(x, z)
	if camp.works[which].type not in fences:
		return at
	var best := 1.0
	var shift := Vector2.ZERO
	for i in camp.works.size():
		if i == which or camp.works[i].type not in fences:
			continue
		for a in [-0.5, 0.5]:
			for b in [-0.5, 0.5]:
				var mine: Vector2 = at + _reach_of(camp.works[which]) * a
				var its: Vector2 = Vector2(camp.works[i].x, camp.works[i].z) + _reach_of(camp.works[i]) * b
				if mine.distance_to(its) < best:
					best = mine.distance_to(its)
					shift = its - mine
	return at + shift

# from one end of a piece to the other, in the general's own metres
func _reach_of(w: Dictionary) -> Vector2:
	var rad := deg_to_rad(float(w.get("turn", 0.0)))
	return Vector2(cos(rad) * camp.side(), sin(rad) * camp.side()) * float(w.length)

# Lay out each company's preview men in its opening shape so Ring, Wedge, Spear hedge, etc. read immediately.
func _shape_slots(u: Dictionary, form_name: String) -> Array:
	var n := int(u.count)
	var mounted: bool = u.type in Camp.RIDERS
	var slots := Form.slots(n, form_name, mounted)
	var mean_y := 0.0
	for s: Vector2 in slots:
		mean_y += s.y / maxf(1.0, float(slots.size()))
	var turn_rad := deg_to_rad(float(u.get("turn", 0.0)))
	var front := Command.facing(camp.team, turn_rad)
	var along := Command.facing(camp.team, turn_rad + PI / 2.0)
	var pivot := _world(float(u.x), float(u.z))
	var out: Array = []
	for s: Vector2 in slots:
		var wp := pivot + along * s.x - front * (s.y - mean_y)
		wp.y = World.ground(wp.x, wp.z)
		out.append(wp)
	return out

func _ground(mouse: Vector2) -> Vector3:
	var cam: Camera3D = camp.game.cam
	if cam is StoryCamera:
		return (cam as StoryCamera).ground_at(mouse)
	var from := cam.project_ray_origin(mouse)
	var way := cam.project_ray_normal(mouse)
	if way.y > -0.02:
		return Vector3.INF
	var y := 0.0
	var at := Vector3.ZERO
	for i in 4:
		at = from + way * ((y - from.y) / way.y)
		y = World.ground(at.x, at.z)
	return at

func _hit_unit(mouse: Vector2) -> int:
	# Check company tag rects first (easy clicking!)
	for i in range(camp._tag_rects.size() - 1, -1, -1):
		var entry: Array = camp._tag_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return int(entry[0])
	var cam: Camera3D = camp.game.cam
	var best := 28.0
	var hit := -1
	for i in camp._crew.size():
		for u: Unit in camp._crew[i]:
			if cam.is_position_behind(u.position):
				continue
			var p := cam.unproject_position(u.position + Vector3(0, 0.9, 0))
			if p.distance_to(mouse) < best:
				best = p.distance_to(mouse)
				hit = i
	return hit

func _hit_work(mouse: Vector2) -> int:
	for i in range(camp._work_rects.size() - 1, -1, -1):
		var entry: Array = camp._work_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return int(entry[0])
	var at := _ground(mouse)
	if at == Vector3.INF:
		return -1
	var close := 2.0
	var hit := -1
	for i in camp.works.size():
		var w: Dictionary = camp.works[i]
		var c := _world(w.x, w.z)
		var along := Vector3(cos(deg_to_rad(w.turn)), 0, sin(deg_to_rad(w.turn)))
		var off := at - c
		var gone := (off - along * clampf(off.dot(along), -w.length / 2.0, w.length / 2.0)) * Vector3(1, 0, 1)
		if gone.length() < close:
			close = gone.length()
			hit = i
	return hit

func _world(x: float, z: float) -> Vector3:
	var at := Vector3(x * camp.side(), 0, camp.side() * (z + Land.gap()))
	at.y = World.ground(at.x, at.z)
	return at

func _company_bounds(u: Dictionary, offset := Vector2.ZERO) -> Rect2:
	var cols := clampi(int(World.half * 2.0 / maxf(0.9, float(u.gap))) + 1, 1, int(u.count))
	var rows := ceili(float(u.count) / cols)
	var wide := maxf(1.6, (mini(cols, int(u.count)) - 1) * float(u.gap) + 1.2)
	var deep := maxf(1.4, (rows - 1) * float(u.gap) + 1.2)
	var cx := float(u.x) + offset.x
	var cz := float(u.z) + offset.y
	return Rect2(cx - wide / 2.0, cz - 0.6, wide, deep)

func _clamp_block_delta(raw_delta: Vector2) -> Vector2:
	var d := raw_delta
	for idx in camp._held:
		var start: Vector2 = camp._held[idx]
		var want_x := clampf(start.x + d.x, -World.half, World.half)
		var want_z := clampf(start.y + d.y, 3.0, 28.0)
		d.x = want_x - start.x
		d.y = want_z - start.y
	return Vector2(snappedf(d.x, 0.5), snappedf(d.y, 0.5))

func _line_preview() -> Dictionary:
	# Total War style right-drag line: length sets width, angle sets facing (always toward enemy side).
	if camp._sel_units.is_empty() or camp._line_start == Vector3.INF or camp._line_cur == Vector3.INF:
		return {}
	var mid := (camp._line_start + camp._line_cur) / 2.0
	var run := Vector3(camp._line_cur.x - camp._line_start.x, 0.0, camp._line_cur.z - camp._line_start.z)
	var out := {"mid": mid, "length": run.length(), "entries": [], "spots": {}, "turn": 0.0, "front": Command.facing(camp.team, 0.0)}
	if run.length() < 1.5:
		return out
	var front := run.normalized().rotated(Vector3.UP, PI / 2.0)
	var to_foe := Command.facing(camp.team, 0.0)
	if front.dot(to_foe) < 0.0 and not OrderHand.on():      # there the hand alone says which way
		front = -front
	var turn_deg := rad_to_deg(atan2(front.dot(Command.facing(camp.team, PI / 2.0)), front.dot(Command.facing(camp.team, 0.0))))
	var turn_rad := deg_to_rad(turn_deg)
	var along := Command.facing(camp.team, turn_rad + PI / 2.0)
	var zone := Siege.zone(camp.team)
	var max_z := maxf(28.0, World.edge - Land.gap() - 1.0)
	var sorted := camp._sel_units.duplicate()
	sorted.sort_custom(func(i: int, j: int) -> bool: return camp.units[i].x < camp.units[j].x)
	var total_men := 0
	for idx in sorted:
		total_men += int(camp.units[idx].count)
	var gaps_total := maxi(1, total_men - sorted.size())
	var line_len := run.length()
	var avg_gap := clampf(line_len / float(maxi(1, gaps_total)), 0.9, 6.0)
	var total_span := 0.0
	for idx in sorted:
		var u: Dictionary = camp.units[idx]
		var g := 5.0 if u.type == "ballista" else (clampf(avg_gap, 1.9, 4.5) if u.type in Camp.RIDERS else clampf(avg_gap, 0.9, 3.5))
		total_span += maxf(1.0, (int(u.count) - 1) * g)
	total_span += 1.6 * maxi(0, sorted.size() - 1)
	var origin := mid - along * (total_span / 2.0)
	var cursor := 0.0
	var entries: Array = []
	var spots := {}
	for idx in sorted:
		var u: Dictionary = camp.units[idx]
		var many := int(u.count)
		var g := 5.0 if u.type == "ballista" else (clampf(avg_gap, 1.9, 4.5) if u.type in Camp.RIDERS else clampf(avg_gap, 0.9, 3.5))
		var span := maxf(1.0, (many - 1) * g)
		var center_w := origin + along * (cursor + span / 2.0)
		var cx := snappedf(clampf(center_w.x * camp.side(), -zone.half, zone.half), 0.1)
		var cz := snappedf(clampf(center_w.z * camp.side() - Land.gap(), zone.lo, max_z), 0.1)
		var g_snap := snappedf(clampf(g, 0.9, 6.0), 0.05)
		var t_snap := snappedf(turn_deg, 1.0)
		entries.append({"idx": idx, "x": cx, "z": cz, "gap": g_snap, "turn": t_snap, "count": many, "type": str(u.type), "form": camp._form_of(u.group)})
		var pivot := _world(cx, cz)
		var men_spots: Array = []
		var cols := clampi(int(zone.half * 2.0 / g_snap) + 1, 1, many)
		for m in many:
			var rank := m / cols
			var dx := (m % cols - (mini(cols, many - rank * cols) - 1) / 2.0) * g_snap
			var dz := rank * g_snap
			var at := pivot + along * dx - front * dz
			at.y = World.ground(at.x, at.z)
			men_spots.append(at)
		spots[idx] = men_spots
		cursor += span + 1.6
	out.turn = snappedf(turn_deg, 1.0)
	out.front = front
	out.entries = entries
	out.spots = spots
	return out

func _apply_line_preview(prev: Dictionary) -> void:
	if not prev.has("spots"):
		return
	var front: Vector3 = prev.front
	var face_y := atan2(front.x, front.z)
	for idx in prev.spots:
		if idx >= camp._crew.size():
			continue
		var men_spots: Array = prev.spots[idx]
		for m in mini(men_spots.size(), camp._crew[idx].size()):
			var u: Unit = camp._crew[idx][m]
			u.position = men_spots[m]
			u.rotation.y = face_y
			u.facing = face_y
