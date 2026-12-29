class_name OrderField extends RefCounted
# What a commander sees drawn over the field: names, rings, ways, flags, the line he is drawing and why his captains go round.

var reins: Reins

func _init(of: Reins) -> void:
	reins = of

# where on the edge of the screen a place lies, or INF when it is in view
func _edge_of(at: Vector3) -> Vector2:
	var cam: Camera3D = reins.game.cam
	var size := reins._over.size
	var room := Rect2(90, 96, maxf(size.x - 180, 10.0), maxf(size.y - 136 - reins.panel.size.y, 10.0))
	var there := cam.global_transform.affine_inverse() * at
	var way := Vector2(there.x, absf(there.y) + there.z)      # behind the lens: down, and to its side
	if there.z < 0.0:
		var p := cam.unproject_position(at)
		if room.grow(60).has_point(p):
			return Vector2.INF
		way = p - room.get_center()
	if way.length() < 0.01:
		way = Vector2.DOWN
	var half := room.size / 2.0
	return room.get_center() + way * minf(half.x / maxf(absf(way.x), 0.001), half.y / maxf(absf(way.y), 0.001))

func _draw_over() -> void:
	reins._banner_rects.clear()
	var cam: Camera3D = reins.game.cam
	if cam == null or reins.game.over:
		return
	var far := clampf((reins.game.cam.dist - 10.0) / 5.0, 0.0, 1.0)
	var newest := ""
	for name: String in reins._alarms:
		if newest == "" or reins._alarms[name][0] > reins._alarms[newest][0]:
			newest = name
	for name: String in reins._group_order:
		if reins._state(name) == "gone":
			continue
		var r: Dictionary = reins._roll[name]
		var is_sel := reins.picked.has(name)
		var is_hov := name == reins._hov_group
		var trouble: bool = reins._alarms.has(name)
		if is_sel or is_hov:
			for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
				if u.alive() and not u.safe and not cam.is_position_behind(u.position):
					reins._over.draw_circle(cam.unproject_position(u.position), 5.0 if is_sel else 4.0, Color(Lobby.GOLD_BRIGHT, 0.9 if is_sel else 0.5), false, 1.8 if is_sel else 1.2)
		var tag := reins.wording._tag_of(name) if is_sel or is_hov or trouble or reins._state(name) != "up" or reins._slot(name) > 9 or Look.touch() else str(reins._slot(name))
		if reins._own.has(name):
			tag += " · sent off"
		# in trouble: say why on the banner, while there is still time to answer
		if trouble and r.up:
			tag += " · %s" % reins._alarms[name][1]
		if name == newest and not Look.touch():
			tag += "  (F)"
		var edge := _edge_of(r.mid)
		if edge != Vector2.INF:      # out of sight: only those he holds or who need him
			if is_sel or trouble:
				for other: Array in reins._banner_rects:      # two on one spot: one below the other
					if other[1].grow(4.0).has_point(edge):
						edge.y = other[1].end.y + 18.0
				var out := (edge - reins._over.size / 2.0).normalized()
				var side := out.orthogonal() * 8.0
				var col := Color(1.0, 0.4, 0.2) if trouble else Lobby.GOLD_BRIGHT
				reins._over.draw_colored_polygon(PackedVector2Array([edge + out * 32.0, edge + out * 17.0 + side, edge + out * 17.0 - side]), col)
				var mark := _draw_banner(edge, tag, r.morale, is_sel, is_hov, 1.0)
				reins._over.draw_rect(mark.grow(2.0), col, false, 1.5)
				reins._banner_rects.append([name, mark])
			continue
		var alpha := 1.0 if is_sel or trouble else far
		if alpha < 0.05 or cam.is_position_behind(r.mid + Vector3(0, 2.8, 0)):
			continue
		var p := cam.unproject_position(r.mid + Vector3(0, 2.8, 0)) - Vector2(0, 22)
		var receipt := reins._receipt(name) if is_sel else ""
		p = _clear_of(p, tag, receipt)
		var rect := _draw_banner(p, tag, r.morale, is_sel, is_hov, alpha)
		if trouble:
			reins._over.draw_rect(rect.grow(2.0), Color(1.0, 0.4, 0.2, alpha), false, 2.0)
		reins._banner_rects.append([name, rect])
		if receipt != "":
			reins._banner_rects.append([name, _draw_banner(p + Vector2(0, -22), receipt, 1.0, true, false, 1.0)])

	if reins.man and reins.man.alive() and not cam.is_position_behind(reins.man.position):
		reins._over.draw_circle(cam.unproject_position(reins.man.position), 9.0, Lobby.GOLD_BRIGHT, false, 2.2)

	# where they were told to go: hollow while waiting for the runner, solid while he rides
	for o: Dictionary in reins._wait:
		_draw_move(o, false)
	for o: Dictionary in reins._riding:
		_draw_move(o, true)

	# those on the march: the way their captains are taking them
	for no: int in reins.game.march.bodies:
		var b: Dictionary = reins.game.march.bodies[no]
		if b.team == reins.team and b.mid != Vector3.ZERO and b.mid.distance_to(b.goal) > 3.0:
			_draw_way([b.mid] + b.way + [b.goal], Color(Lobby.GOLD_BRIGHT, 0.4))
			if b.has("why") and b.way and not cam.is_position_behind(b.way[0]):      # not the way he would think: say why, at the bend
				_draw_banner(cam.unproject_position(b.way[0]), "Going round: %s" % b.why, 1.0, false, true, 1.0)

	# whom a right-click would attack
	if is_instance_valid(reins._hov_foe) and reins._hov_foe.alive():
		var side := Command.wing_of(Command.across(reins.team, reins._hov_foe.position.x))
		var n := 0
		for u: Unit in reins.game.men:
			if u.team != reins.team and u.alive() and not u.hidden and u.kind == reins._hov_foe.kind and Command.wing_of(Command.across(reins.team, u.position.x)) == side and not cam.is_position_behind(u.position):
				reins._over.draw_circle(cam.unproject_position(u.position), 6.0, Color(1.0, 0.3, 0.25, 0.9), false, 1.8)
				n += 1
		if not cam.is_position_behind(reins._hov_foe.position):
			_draw_banner(cam.unproject_position(reins._hov_foe.position) + Vector2(0, -44), "Attack %s %s (%d)" % [side, reins.game.PLURAL.get(reins._hov_foe.kind, reins._hov_foe.kind), n], 1.0, false, true, 1.0)

	# Box-select marquee
	if reins._drag_mode == "box" and reins._box_start.distance_to(reins._box_cur) > 6.0:
		var rect := Rect2(reins._box_start, reins._box_cur - reins._box_start).abs()
		reins._over.draw_rect(rect, Color(Lobby.GOLD, 0.16), true)
		reins._over.draw_rect(rect, Lobby.GOLD_BRIGHT, false, 2.0)

	# the closed lines he has picked show which way their points and shields are
	if reins._drag_mode == "" and not reins.everyone:
		for name: String in reins.picked:
			if not reins._roll.has(name) or reins._roll[name].up == 0 or reins._shape_of(name) not in ["wall", "hedge", "roof"]:
				continue
			var c: Dictionary = reins.game.companies["%d:%s" % [reins.team, name]]
			var arc := PackedVector2Array()
			for step in [[-3.0, 1.6], [0.0, 2.8], [3.0, 1.6]]:
				var at: Vector3 = c.mid + c.face * step[1] + c.face.cross(Vector3.UP) * step[0]
				at.y = World.ground(at.x, at.z) + 0.1
				if not cam.is_position_behind(at):
					arc.append(cam.unproject_position(at))
			if arc.size() == 3:
				reins._over.draw_polyline(arc, Color(Lobby.GOLD_BRIGHT, 0.75), 3.0, true)

	# Right-drag line preview (shows exact midpoint + chosen formation)
	if reins._drag_mode in ["line", "lead"] and reins._line_start != Vector3.INF and reins._line_cur != Vector3.INF:
		var prev := reins.sight._line_order_preview()
		if not reins.everyone and reins.picked.is_empty():
			_draw_banner(reins.get_viewport().get_mouse_position() + Vector2(0, -50), "Pick a company first", 0.0, false, true, 1.0)
		elif not prev.is_empty() and prev.length <= 1.5 and reins._hov_foe == null:
			_draw_banner(reins.get_viewport().get_mouse_position() + Vector2(0, -50), "Move here", 1.0, true, false, 1.0)
		elif reins._drag_mode == "lead" and is_instance_valid(reins._hov_foe):
			_draw_way(reins._path, Color(1.0, 0.35, 0.3, 0.9))
		elif prev.has("order"):
			if prev.get("pulled", false):
				_draw_way(reins._path, Color(Lobby.GOLD_BRIGHT, 0.8))
			var feet: Array[Vector2] = []
			for u: Unit in prev.spots:      # each man where he will stand
				var at: Vector3 = reins.game.on_field(prev.spots[u][0])
				at.y = World.ground(at.x, at.z) + 0.05
				if not cam.is_position_behind(at):
					var head := cam.unproject_position(at + Vector3(0, 1.5, 0))
					var foot := cam.unproject_position(at)
					reins._over.draw_line(foot, head, Color(Lobby.GOLD_BRIGHT, 0.35), clampf((foot.y - head.y) * 0.3, 2.0, 14.0))
					reins._over.draw_circle(head, clampf((foot.y - head.y) * 0.16, 1.5, 7.0), Color(Lobby.GOLD_BRIGHT, 0.5))
					feet.append(foot)
			if feet.size() > 2:
				var hull := Geometry2D.convex_hull(PackedVector2Array(feet))
				if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
					reins._over.draw_colored_polygon(hull.slice(0, -1), Color(Lobby.GOLD, 0.14))
			# an arrow on the ground, the way they will face
			var tail: Vector3 = prev.mid + prev.front * 1.5
			var tip: Vector3 = prev.mid + prev.front * 5.5
			var wing: Vector3 = prev.front.cross(Vector3.UP) * 1.1
			var marks := PackedVector2Array()
			for at: Vector3 in [tail, tip, tip - prev.front * 1.6 + wing, tip - prev.front * 1.6 - wing]:
				at.y = World.ground(at.x, at.z) + 0.1
				if cam.is_position_behind(at):
					break
				marks.append(cam.unproject_position(at))
			if marks.size() == 4:
				reins._over.draw_line(marks[0], marks[1], Lobby.GOLD_BRIGHT, 4.0)
				reins._over.draw_line(marks[2], marks[1], Lobby.GOLD_BRIGHT, 4.0)
				reins._over.draw_line(marks[3], marks[1], Lobby.GOLD_BRIGHT, 4.0)
			var words: String = Reins.FORM_INFO[prev.order.form][0] if prev.order.has("form") else "Together, as they stand"
			if not prev.order.has("turn"):
				var foe := _foe_ahead(prev.mid, prev.front)
				words = ("Bring them here" if prev.get("pulled", false) else "Move here") + (", facing their %s" % foe if foe != "" else "")
			_draw_banner(reins.get_viewport().get_mouse_position() + Vector2(0, -50), "%s · %d m wide" % [words, roundi(prev.length)] if prev.order.has("form") else words, 1.0, true, false, 1.0)

# whom a line at this place would look at: the nearest in front of it
func _foe_ahead(at: Vector3, front: Vector3) -> String:
	var near := 60.0
	var kind := ""
	for u: Unit in reins.game.men:
		if u.team != reins.team and u.alive() and not u.safe and u.state != "flee" and reins.game.command._seen(reins.team, u):
			var to := u.position - at
			if to.length() < near and to.normalized().dot(front) > 0.6:
				near = to.length()
				kind = u.kind
	return str(reins.game.PLURAL.get(kind, kind))

# a way over the ground
func _draw_way(places: Array, col: Color) -> void:
	var line := PackedVector2Array()
	for p: Vector3 in places:
		var at := Vector3(p.x, World.ground(p.x, p.z) + 0.1, p.z)
		if reins.game.cam.is_position_behind(at):
			return
		line.append(reins.game.cam.unproject_position(at))
	if line.size() > 1:
		reins._over.draw_polyline(line, col, 3.0, true)

# a flag where a company was told to move, and the way there
func _draw_move(o: Dictionary, sent: bool) -> void:
	var cam: Camera3D = reins.game.cam
	var charge: bool = o.get("do") == "charge" and str(o.get("target", "")) != ""
	var to := Vector3.ZERO
	if charge:
		var n := 0
		for u: Unit in reins.game.men:
			if u.team != reins.team and u.alive() and not u.hidden and u.kind == o.target and (str(o.get("wing", "")) == "" or Command.wing_of(Command.across(reins.team, u.position.x)) == o.wing):
				to += u.position
				n += 1
		if n == 0:
			return
		to /= n
	elif o.get("do") == "move" and o.has("side") and o.has("ahead"):
		to = Vector3(Command.across(reins.team, float(o.side)), 0.0, Command.ahead(reins.team, float(o.ahead)))
	else:
		return
	to.y = World.ground(to.x, to.z) + 0.3
	if cam.is_position_behind(to):
		return
	var sp := cam.unproject_position(to)
	var col := Color(Color(1.0, 0.35, 0.3) if charge else Lobby.GOLD_BRIGHT, 0.95 if sent else 0.55)
	for name: String in reins._group_order:
		var key := "%d:%s" % [reins.team, name]
		if not ("all" in o.who or name in o.who) or not reins.game.companies.has(key):
			continue
		var mid := Vector3.ZERO
		var up := 0
		for u: Unit in reins.game.companies[key].men:
			if u.alive() and u.state != "flee":
				mid += u.position
				up += 1
		if up and not cam.is_position_behind(mid / up):
			reins._over.draw_dashed_line(cam.unproject_position(mid / up), sp, Color(col, col.a * 0.6), 1.5, 8.0)
	reins._over.draw_line(sp, sp + Vector2(0, -20), col, 2.0)
	var flag := PackedVector2Array([sp + Vector2(0, -20), sp + Vector2(13, -16), sp + Vector2(0, -12)])
	if sent:
		reins._over.draw_colored_polygon(flag, col)
	else:
		reins._over.draw_polyline(flag, col, 1.5)

# the nearest free place above the others for a banner and the receipt over it
func _clear_of(p: Vector2, words: String, over := "") -> Vector2:
	var wide := 12.0 + maxf(reins._font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, reins._font.get_string_size(over, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
	var high := 0.0 if over == "" else 22.0
	for tries in 12:
		var mine := Rect2(p - Vector2(wide / 2.0, 10 + high), Vector2(wide, 21 + high))
		var hit := false
		for other: Array in reins._banner_rects:
			if other[1].intersects(mine):
				p.y = other[1].position.y - 13.0
				hit = true
				break
		if not hit:
			break
	return p

func _draw_banner(p: Vector2, words: String, morale: float, sel: bool, hov: bool, alpha: float) -> Rect2:
	var size := reins._font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var rect := Rect2(p - Vector2(size.x / 2.0 + 6, 10), Vector2(size.x + 12, 18))
	reins._over.draw_rect(rect, Color(0.06, 0.05, 0.04, (0.90 if sel else (0.78 if hov else 0.56)) * alpha))
	var bar_col := Color(0.50, 0.85, 0.45) if morale > 0.6 else (Color(0.95, 0.72, 0.25) if morale > 0.42 else Color(1.0, 0.35, 0.3))
	reins._over.draw_rect(Rect2(rect.position + Vector2(0, 18), Vector2(rect.size.x * clampf(morale, 0.0, 1.0), 2.5)), Color(bar_col, alpha))
	if sel or hov:
		reins._over.draw_rect(rect, Color(Lobby.GOLD_BRIGHT if sel else Lobby.GOLD, alpha), false, 1.5)
	reins._over.draw_string(reins._font, p + Vector2(-size.x / 2.0, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Lobby.GOLD_BRIGHT if sel else Lobby.INK, alpha))
	return rect
