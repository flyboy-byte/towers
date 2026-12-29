class_name CampMarks extends RefCounted
# What is drawn over the field while placing: footprints, names, the line being drawn, works and their ends.

var camp: Camp

func _init(of: Camp) -> void:
	camp = of

func _draw_over() -> void:
	camp._tag_rects.clear()
	camp._work_rects.clear()
	var cam: Camera3D = camp.game.cam
	if cam == null or camp.offer.is_empty():
		return
	camp.plan_board.draw_on(camp._over)
	# Forward deployment line
	var was := Vector2.INF
	for i in 25:
		var at := camp.sight._world(lerpf(-World.half, World.half, i / 24.0), 2.2)
		var p := cam.unproject_position(at) if not cam.is_position_behind(at) else Vector2.INF
		if p != Vector2.INF and was != Vector2.INF and i % 2:
			camp._over.draw_line(was, p, Color(Lobby.GOLD, 0.72), 2.0)
		was = p
	if Siege.on:
		var zone := Siege.zone(camp.team)
		_draw_ground_rect(cam, Rect2(-zone.half, zone.lo, zone.half * 2.0, zone.hi - zone.lo), Color(Lobby.GOLD, 0.05), Color(Lobby.GOLD, 0.8), 2.0)
	var front_mid := camp.sight._world(0.0, 1.0)
	if not cam.is_position_behind(front_mid):
		var fp := cam.unproject_position(front_mid)
		camp._over.draw_string(camp._font, fp + Vector2(-58, 0), "ENEMY THIS WAY ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Lobby.GOLD_BRIGHT, 0.72))

	# Draw footprint rectangles & officer join links
	for i in camp.units.size():
		var u: Dictionary = camp.units[i]
		var is_sel := i in camp._sel_units
		var is_hov := i == camp._hov_unit
		var col: Color = Lobby.GOLD_BRIGHT if is_sel else (Color(Lobby.GOLD, 0.85) if is_hov else Unit.TEAM[camp.team].lightened(0.25))
		var fm := camp._form_of(u.group)
		var turn_rad := deg_to_rad(float(u.get("turn", 0.0)))
		var front := Command.facing(camp.team, turn_rad)
		var along := Command.facing(camp.team, turn_rad + PI / 2.0)
		var r := camp.sight._company_bounds(u)
		var pivot := camp.sight._world(float(u.x), float(u.z))
		var box_mid := pivot - front * (r.size.y * 0.5 - 0.6)
		var fill_c := Color(col, 0.16 if is_sel else (0.10 if is_hov else 0.04))
		var edge_c := Color(col, 0.9 if is_sel else (0.6 if is_hov else 0.25))
		var line_w := 2.2 if is_sel else 1.2
		if camp._drag_mode == "line" and is_sel:
			pass
		elif fm in ["ring", "wedge", "hedge", "wall", "loose"] and not (u.type in Camp.ONES):
			var spots := camp.sight._shape_slots(u, fm)
			var feet := PackedVector2Array()
			for wp: Vector3 in spots:
				if not cam.is_position_behind(wp):
					var foot := cam.unproject_position(wp)
					feet.append(foot)
					if is_sel:
						camp._over.draw_circle(foot, 5.5, Color(Lobby.GOLD_BRIGHT, 0.85), false, 1.8)
			if feet.size() > 2:
				var hull := Geometry2D.convex_hull(feet)
				if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
					camp._over.draw_colored_polygon(hull.slice(0, -1), fill_c)
					camp._over.draw_polyline(hull, edge_c, line_w, true)
		else:
			_draw_rotated_rect(cam, box_mid, along, front, r.size.x * 0.5, r.size.y * 0.5, fill_c, edge_c, line_w)
		if is_sel and camp._drag_mode != "line" and absf(float(u.get("turn", 0.0))) > 0.5:
			_draw_face_arrow(cam, pivot, front, 3.8, Lobby.GOLD_BRIGHT, 2.8)
		if u.type in Camp.OFFICERS:
			var near := camp._nearest_combat_for_officer(i)
			if near >= 0:
				var a3 := camp.sight._world(u.x, u.z) + Vector3(0, 0.4, 0)
				var b3 := camp.sight._world(camp.units[near].x, camp.units[near].z) + Vector3(0, 0.4, 0)
				if not cam.is_position_behind(a3) and not cam.is_position_behind(b3):
					camp._over.draw_dashed_line(cam.unproject_position(a3), cam.unproject_position(b3), Color(Lobby.GOLD, 0.65 if is_sel else 0.35), 1.5, 5.0)
		if i < camp._crew.size() and camp._crew[i].size() > 0:
			var mid := Vector3.ZERO
			for m: Unit in camp._crew[i]:
				mid += m.position / camp._crew[i].size()
				if is_sel and not cam.is_position_behind(m.position) and not (camp._drag_mode == "line"):
					camp._over.draw_circle(cam.unproject_position(m.position), 5.0, Color(Lobby.GOLD_BRIGHT, 0.88), false, 1.8)
			if not cam.is_position_behind(mid):
				var label := "%d %s" % [int(u.count), camp.plural(u.type) if int(u.count) > 1 else u.type.replace("_", " ")]
				if fm != "" and fm != "line" and is_sel:
					label += " · %s" % str(Camp.FORM_LABELS.get(fm, fm))
				if u.type in Camp.OFFICERS and camp._nearest_combat_for_officer(i) < 0:
					label += " (!)"
				var rect := _tag(cam.unproject_position(mid + Vector3(0, 2.9, 0)), label, is_sel or is_hov)
				camp._tag_rects.append([i, rect])

	for i in camp.works.size():
		var w: Dictionary = camp.works[i]
		var is_sel := i == camp._sel_work
		var is_hov := i == camp._hov_work
		var mid := camp.sight._world(w.x, w.z)
		if is_sel or is_hov:
			var rad := deg_to_rad(float(w.get("turn", 0.0)))
			var w_along := Vector3(cos(rad), 0.0, sin(rad))
			var w_across := Vector3(-sin(rad), 0.0, cos(rad)) * camp.side()
			var half_l := float(w.length) * 0.5 + 0.35
			var half_d := float(Works.KINDS.get(w.type, {}).get("deep", 1.4)) * 0.5 + 0.35
			var wcol := Lobby.GOLD_BRIGHT if is_sel else Lobby.GOLD
			_draw_rotated_rect(cam, mid, w_along, w_across, half_l, half_d, Color(wcol, 0.24 if is_sel else 0.12), wcol, 3.0 if is_sel else 1.8)
		if not cam.is_position_behind(mid):
			var wlabel := str(w.type).capitalize()
			if is_sel:
				var wang := roundi(float(w.get("turn", 0.0)))
				wlabel += " · %dm%s" % [int(w.length), (" %+d°" % wang) if wang != 0 else ""]
			var rect := _tag(cam.unproject_position(mid + Vector3(0, 2.2 if is_sel else 1.8, 0)), wlabel, is_sel or is_hov)
			camp._work_rects.append([i, rect])

	# Ghost preview while moving selected block
	if camp._drag_mode == "move" and camp._drag_delta.length() > 0.1:
		for idx in camp._held:
			var u: Dictionary = camp.units[idx]
			var off := Vector2(camp._held[idx].x - float(u.x), camp._held[idx].y - float(u.z)) + camp._drag_delta
			var gr := camp.sight._company_bounds(u, off)
			var clash := false
			for j in camp.units.size():
				if j not in camp._held and camp.sight._company_bounds(camp.units[j]).intersects(gr):
					clash = true
					break
			var gc := Color(1.0, 0.35, 0.28) if clash else Lobby.GOLD_BRIGHT
			_draw_ground_rect(cam, gr, Color(gc, 0.25), Color(gc, 0.95), 2.5)
			var arrow_from := camp.sight._world(gr.position.x + gr.size.x / 2.0, gr.position.y + gr.size.y / 2.0)
			var arrow_to := camp.sight._world(gr.position.x + gr.size.x / 2.0, gr.position.y - 1.5)
			if not cam.is_position_behind(arrow_from) and not cam.is_position_behind(arrow_to):
				camp._over.draw_line(cam.unproject_position(arrow_from), cam.unproject_position(arrow_to), gc, 2.5)

	# Ghost preview while right-dragging a line (matches battle Reins look & feel)
	if camp._drag_mode == "line" and camp._line_start != Vector3.INF and camp._line_cur != Vector3.INF:
		var prev := camp.sight._line_preview()
		if prev.has("entries") and not prev.entries.is_empty():
			var feet := PackedVector2Array()
			for idx in prev.spots:
				for at: Vector3 in prev.spots[idx]:
					if not cam.is_position_behind(at):
						var foot := cam.unproject_position(at)
						var head := cam.unproject_position(at + Vector3(0, 1.5, 0))
						camp._over.draw_line(foot, head, Color(Lobby.GOLD_BRIGHT, 0.38), clampf((foot.y - head.y) * 0.3, 2.0, 14.0))
						camp._over.draw_circle(head, clampf((foot.y - head.y) * 0.16, 1.5, 7.0), Color(Lobby.GOLD_BRIGHT, 0.55))
						feet.append(foot)
			if feet.size() > 2:
				var hull := Geometry2D.convex_hull(feet)
				if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
					camp._over.draw_colored_polygon(hull.slice(0, -1), Color(Lobby.GOLD, 0.14))
			var front: Vector3 = prev.front
			var mid_w: Vector3 = prev.mid
			_draw_face_arrow(cam, mid_w + front * 1.2, front, 4.3, Lobby.GOLD_BRIGHT, 4.0)
			var ang := roundi(float(prev.turn))
			var badge := "%d m%s" % [roundi(float(prev.length)), (" · %+d°" % ang) if ang != 0 else ""]
			if not cam.is_position_behind(mid_w):
				_tag(cam.unproject_position(mid_w) + Vector2(0, -48), badge, true)

	# the company being dragged out of the shop
	if camp._buying != "":
		var spot := camp._drop_spot()
		var many := mini(camp._block(camp._buying), camp._room(camp._buying))
		if spot != Vector2.INF and many > 0:
			var ghost := {"count": many, "gap": camp._default_gap(camp._buying), "x": spot.x, "z": spot.y}
			_draw_ground_rect(cam, camp.sight._company_bounds(ghost), Color(Lobby.GOLD_BRIGHT, 0.25), Lobby.GOLD_BRIGHT, 2.5)
			_tag(camp.get_viewport().get_mouse_position() + Vector2(0, -22), "%d %s" % [many, camp.plural(camp._buying)], true)

	# Box-select marquee
	if camp._drag_mode == "box" and camp._box_start.distance_to(camp._box_cur) > 4.0:
		var rect := Rect2(camp._box_start, camp._box_cur - camp._box_start).abs()
		camp._over.draw_rect(rect, Color(Lobby.GOLD, 0.16), true)
		camp._over.draw_rect(rect, Lobby.GOLD_BRIGHT, false, 2.0)

func _draw_face_arrow(cam: Camera3D, origin: Vector3, front: Vector3, length: float, col: Color, width: float) -> void:
	var tip := origin + front * length
	var wing := front.cross(Vector3.UP) * (length * 0.25)
	var marks := PackedVector2Array()
	for at: Vector3 in [origin, tip, tip - front * (length * 0.36) + wing, tip - front * (length * 0.36) - wing]:
		at.y = World.ground(at.x, at.z) + 0.12
		if cam.is_position_behind(at):
			return
		marks.append(cam.unproject_position(at))
	camp._over.draw_line(marks[0], marks[1], col, width)
	camp._over.draw_line(marks[2], marks[1], col, width)
	camp._over.draw_line(marks[3], marks[1], col, width)

func _draw_rotated_rect(cam: Camera3D, center: Vector3, along: Vector3, across: Vector3, half_w: float, half_d: float, fill: Color, stroke: Color, width: float) -> void:
	var corners := [
		center - along * half_w - across * half_d,
		center + along * half_w - across * half_d,
		center + along * half_w + across * half_d,
		center - along * half_w + across * half_d,
	]
	var pts := PackedVector2Array()
	for c: Vector3 in corners:
		c.y = World.ground(c.x, c.z) + 0.08
		if cam.is_position_behind(c):
			return
		pts.append(cam.unproject_position(c))
	camp._over.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	camp._over.draw_polyline(pts, stroke, width, true)

func _draw_ground_rect(cam: Camera3D, r: Rect2, fill: Color, stroke: Color, width: float) -> void:
	var corners := [
		camp.sight._world(r.position.x, r.position.y),
		camp.sight._world(r.position.x + r.size.x, r.position.y),
		camp.sight._world(r.position.x + r.size.x, r.position.y + r.size.y),
		camp.sight._world(r.position.x, r.position.y + r.size.y),
	]
	var pts := PackedVector2Array()
	for c: Vector3 in corners:
		if cam.is_position_behind(c):
			return
		pts.append(cam.unproject_position(c))
	camp._over.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	camp._over.draw_polyline(pts, stroke, width, true)

func _tag(p: Vector2, words: String, bright: bool) -> Rect2:
	var size := camp._font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var rect := Rect2(p - Vector2(size.x / 2.0 + 6, 11), Vector2(size.x + 12, 19))
	for tries in 8:      # above whatever is written there already
		var under := (camp._tag_rects + camp._work_rects).filter(func(e: Array) -> bool: return e[1].intersects(rect))
		if under.is_empty():
			break
		rect.position.y = under[0][1].position.y - 20.0
	p.y = rect.position.y + 11.0
	camp._over.draw_rect(rect, Color(0.06, 0.05, 0.04, 0.90 if bright else 0.58))
	if bright:
		camp._over.draw_rect(rect, Lobby.GOLD_BRIGHT, false, 1.5)
	camp._over.draw_string(camp._font, p + Vector2(-size.x / 2.0, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Lobby.GOLD_BRIGHT if bright else Lobby.INK)
	return rect
