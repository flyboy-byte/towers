class_name OrderSight extends RefCounted
# What lies under the pointer, and what a line drawn on the ground means as an order.

var reins: Reins

func _init(of: Reins) -> void:
	reins = of

func _ground(mouse: Vector2) -> Vector3:
	var cam: Camera3D = reins.game.cam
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

func _unit_at(mouse: Vector2, of: int) -> Unit:
	var cam: Camera3D = reins.game.cam
	var best := 30.0
	var hit: Unit = null
	for u: Unit in reins.game.men:
		if u.team == of and u.alive() and not cam.is_position_behind(u.position):
			var far := cam.unproject_position(u.position + Vector3(0, 0.9, 0)).distance_to(mouse)
			if far < best:
				best = far
				hit = u
	return hit

# whoever he can see within a few steps of a place on the ground
func _foe_near(at: Vector3, within := 8.0) -> Unit:
	var best := within
	var hit: Unit = null
	if at != Vector3.INF:
		for u: Unit in reins.game.men:
			if u.team != reins.team and u.alive() and not u.hidden and u.position.distance_to(at) < best:
				best = u.position.distance_to(at)
				hit = u
	return hit

# The enemy he means when he points here, or whose ranks his stroke ends in or has just run through. Near enough will do: men
# move, and a hand is not a needle. On open ground it is nobody, and then no order ever names an enemy. Ctrl: the ground, not them.
const BY_THEM := 4.5
func _meant(mouse: Vector2, path: Array[Vector3] = []) -> Unit:
	if OrderHand.on():
		return reins.hand.foe_at(mouse)
	if reins._armed == "move" or Input.is_key_pressed(KEY_CTRL):
		return null
	var foe := _unit_at(mouse, 1 - reins.team)
	if foe and foe.hidden:
		foe = null
	var at := _ground(mouse)
	if foe == null:
		foe = _foe_near(at, BY_THEM)
	var gone := 0.0
	for i in range(path.size() - 1, 0, -1):
		if foe or gone > 7.0:
			break
		gone += path[i].distance_to(path[i - 1])
		foe = _foe_near(path[i], 2.0)
	return foe

# the attack on those he means: by the way he drew if it bends, else by the way his captains choose
func attack_on(foe: Unit, turns := []) -> Dictionary:
	var o := {"do": "charge", "target": foe.kind, "side": _side(foe.position), "ahead": _ahead(foe.position)}
	if turns:
		o.via = turns.map(func(p: Vector3) -> Array: return [_side(p), _ahead(p)])
	return o

func _side(p: Vector3) -> float:
	return snappedf(clampf(Command.across(reins.team, p.x), -World.half, World.half), 0.1)

func _ahead(p: Vector3) -> float:
	return snappedf(clampf(Command.ahead(reins.team, p.z), 2.0 - World.edge, World.edge - 2.0), 0.1)

func _banner_at(mouse: Vector2) -> String:
	for i in range(reins._banner_rects.size() - 1, -1, -1):
		var entry: Array = reins._banner_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return str(entry[0])
	return ""

# what lies under the pointer: men move while the hand is still, so this is asked every frame
func _aim(mouse: Vector2) -> void:
	reins._hov_foe = null
	if (reins.everyone or not reins.picked.is_empty()) and reins._armed != "move" and not Input.is_key_pressed(KEY_CTRL) and reins.get_viewport().gui_get_hovered_control() == null and not Look.touch():
		reins._hov_foe = _meant(mouse)

# The order a drawn line means, and where every man would stand. The line's length is their width, its
# angle the way they face; of its two sides they face the one the nearest danger is on.
func _line_order_preview() -> Dictionary:
	if reins._line_start == Vector3.INF or reins._line_cur == Vector3.INF:
		return {}
	var mid := (reins._line_start + reins._line_cur) / 2.0
	var run := Vector3(reins._line_cur.x - reins._line_start.x, 0, reins._line_cur.z - reins._line_start.z)
	var out := {"mid": mid, "length": run.length(), "spots": {}, "shapes": {}}
	if run.length() < 1.5:
		return out
	var told := {}
	var all := Vector3.ZERO
	var n := 0
	for name: String in reins._group_order:
		if not reins._told(name):
			continue
		var men: Array[Unit] = []
		for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
			if u.alive() and not u.safe and u.state != "flee":
				men.append(u)
				all += u.position
				n += 1
		if men:
			told[name] = men
			out.shapes[reins._shape_of(name)] = true
	if n == 0:
		return out
	all /= n
	# A stroke that begins among his men and leaves them pulls them along it. One too short for so many to stand
	# on is only a place. Either way the captains choose how they stand there.
	# So does one that runs on away from them, wherever it began. Only a stroke across their way is a line to stand on.
	var off := reins._line_cur - all
	var along := Vector2(run.x, run.z).normalized().dot(Vector2(off.x, off.z).normalized())
	var pulled := reins._drag_mode == "lead" or reins._line_start.distance_to(all) < minf(mid.distance_to(all), 6.0) or along > 0.85
	if pulled or run.length() < n / 4.0:
		var to := reins._line_cur if pulled else mid
		var rough := {"do": "move", "side": snappedf(clampf(Command.across(reins.team, to.x), -World.half, World.half), 0.1),
			"ahead": snappedf(clampf(Command.ahead(reins.team, to.z), 2.0 - World.edge, World.edge - 2.0), 0.1)}
		if pulled:
			var turns := _turns_of(reins._path)
			if turns:
				rough.via = turns.map(func(p: Vector3) -> Array: return [snappedf(clampf(Command.across(reins.team, p.x), -World.half, World.half), 0.1), snappedf(clampf(Command.ahead(reins.team, p.z), 2.0 - World.edge, World.edge - 2.0), 0.1)])
		var after := _after(told, to)
		if after != "":
			rough.then = "charge"
			rough.target = after
			out.after = after
		var plain := March.sense(reins.game, reins.team, Command.clean(rough), told, all)
		out.order = rough
		out.pulled = pulled
		out.mid = to
		out.front = Command.facing(reins.team, plain.turn)
		out.spots = Command.places(reins.team, plain, told, all)
		return out
	var to_foe := March.threat(reins.game, reins.team, mid)      # the near ones count most: riders far behind do not turn the whole line round
	var front := run.normalized().rotated(Vector3.UP, PI / 2)
	if (front.dot(to_foe) < 0.0) != Input.is_key_pressed(KEY_CTRL):      # Ctrl turns their backs to him: a flank refused
		front = -front
	var turn := rad_to_deg(atan2(front.dot(Command.facing(reins.team, PI / 2)), front.dot(Command.facing(reins.team, 0.0))))
	var o := {"do": "move", "turn": roundi(turn), "width": snappedf(clampf(run.length(), 2.0, 60.0), 0.1),
		"side": snappedf(clampf(Command.across(reins.team, mid.x), -World.half, World.half), 0.1),
		"ahead": snappedf(clampf(Command.ahead(reins.team, mid.z), 2.0 - World.edge, World.edge - 2.0), 0.1)}
	if out.shapes.size() == 1:
		o.form = out.shapes.keys()[0]
	out.order = o
	out.front = front
	out.spots = Command.places(reins.team, Command.clean(o), told, all / 1.0)
	return out

# Whom they are after already, all of them the same kind, if going there brings them no further from it: then the stroke is the
# way there and they attack at the end of it. The words by the pointer say so. Led away from them, they are being called off.
func _after(told: Dictionary, to: Vector3) -> String:
	var kind := ""
	for g in told:
		var u: Unit = told[g][0]
		var mine := u.hunt if u.order == "charge" else ""
		var prey := u.prey if u.order == "charge" else ""
		for r: Dictionary in reins.game.command.rules[reins.team]:
			if not r.done and r.do == "charge" and g in r.who and (r.get("after", false) or mine == "" and prey == ""):
				mine = r.target
				prey = r.get("prey", "")
		if prey != "":
			for e: Unit in reins.game.companies["%d:%s" % [1 - reins.team, prey]].men:
				if e.alive() and e.state != "flee":
					mine = e.kind
					break
		if mine == "" or kind != "" and kind != mine:
			return ""
		kind = mine
	var now := INF
	var then := INF
	for e: Unit in reins.game.men:
		if e.team != reins.team and e.kind == kind and e.alive() and not e.safe and e.state != "flee" and reins.game.command._seen(reins.team, e):
			now = minf(now, e.position.distance_to(told[told.keys()[0]][0].position))
			then = minf(then, e.position.distance_to(to))
	return kind if then < INF and then <= now + 2.0 else ""

# the corners of a stroke, at most four: what is left when the shaking of the hand is taken out
func _turns_of(path: Array[Vector3]) -> Array:
	for slack in [2.0, 3.0, 4.5, 7.0]:
		var kept := _bends(path, slack)
		if kept.size() <= 4:
			return kept
	return []

func _bends(path: Array, slack: float) -> Array:
	if path.size() < 3:
		return []
	var a := Vector2(path[0].x, path[0].z)
	var z := Vector2(path[-1].x, path[-1].z)
	var worst := slack
	var at := -1
	for i in range(1, path.size() - 1):
		var p := Vector2(path[i].x, path[i].z)
		var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, z))
		if off > worst:
			worst = off
			at = i
	if at < 0:
		return []
	return _bends(path.slice(0, at + 1), slack) + [path[at]] + _bends(path.slice(at), slack)

func _own_at(mouse: Vector2) -> String:
	var name := _banner_at(mouse)
	# in a crowd the men he already holds come first: a drag among them must not take hold of the neighbour who stands nearer
	if name == "" and not reins.everyone and not reins.picked.is_empty():
		var cam: Camera3D = reins.game.cam
		var best := 45.0
		for u: Unit in reins.game.men:
			if u.team == reins.team and reins.picked.has(u.group) and u.alive() and not u.safe and u.state != "flee" and not cam.is_position_behind(u.position):
				var far := cam.unproject_position(u.position + Vector3(0, 0.9, 0)).distance_to(mouse)
				if far < best:
					best = far
					name = u.group
	if name == "":
		var held := _unit_at(mouse, reins.team)
		name = held.group if held and held.state != "flee" else ""
	return name
