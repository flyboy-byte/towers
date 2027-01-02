class_name OrderField extends RefCounted
# What a commander sees drawn over the field: names, rings, ways, flags, the line he is drawing and why his captains go round.

var reins: Reins

func _init(of: Reins) -> void:
	reins = of

# where on the edge of what he can see a place lies, or INF when it is in view
func _edge_of(at: Vector3) -> Vector2:
	var cam: Camera3D = reins.game.cam
	var seen: Rect2 = reins.board.field()
	var size := reins._over.size
	var left := seen.position.x + 8.0
	var room := Rect2(left, 96, maxf(seen.end.x - left - 90.0, 10.0), maxf(size.y - 136 - reins.panel.size.y, 10.0))
	var there := cam.global_transform.affine_inverse() * at
	var way := Vector2(there.x, absf(there.y) + there.z)      # behind the lens: down, and to its side
	if there.z < 0.0:
		var p := cam.unproject_position(at)
		if seen.has_point(p) and room.grow(60).has_point(p):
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
	for name: String in reins._group_order:
		if reins._state(name) == "gone":
			continue
		var r: Dictionary = reins._roll[name]
		var is_sel := reins.picked.has(name)
		var is_hov := name == reins._hov_group
		var trouble: bool = reins.wording._marked(name)
		if is_sel or is_hov:
			for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
				if u.alive() and not u.safe and not cam.is_position_behind(u.position):
					reins._over.draw_circle(cam.unproject_position(u.position), 5.0 if is_sel else 4.0, Color(Lobby.GOLD_BRIGHT, 0.9 if is_sel else 0.5), false, 1.8 if is_sel else 1.2)
		var tag: String
		if Look.touch():
			tag = reins.wording._tag_of(name) if is_sel or is_hov or trouble or reins._state(name) != "up" or reins._slot(name) > 9 else "[%d]" % reins._slot(name)
			if reins._own.has(name):
				tag += " · sent off"
			if trouble and r.up:
				var why := str(reins._alarms[name][1]) if reins._alarms.has(name) else reins.wording._alert_word(name)
				if why != "":
					tag += " · %s" % why
		else:
			tag = reins.wording._field_tag(name, is_sel or is_hov)
		var edge := _edge_of(r.mid)
		if edge != Vector2.INF:      # out of sight: those he holds or who need him, and any company behind the rail
			var behind := not Look.touch() and not cam.is_position_behind(r.mid) and cam.unproject_position(r.mid).x < reins.board.field().position.x
			if is_sel or trouble or behind:
				var wide := 12.0 + reins._font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				edge.x = maxf(edge.x, reins.board.field().position.x + wide / 2.0 + 4.0)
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
		var receipt := reins._receipt(name) if is_sel else reins._word_on_way(name)
		var small := tag == "[%d]" % reins._slot(name)
		p = _clear_of(p, "[00]" if small else tag, receipt)
		var rect := _draw_mark(p, name, r.morale, alpha) if small else _draw_banner(p, tag, r.morale, is_sel, is_hov, alpha)
		if trouble:
			reins._over.draw_rect(rect.grow(2.0), Color(1.0, 0.4, 0.2, alpha), false, 2.0)
		reins._banner_rects.append([name, rect])
		if receipt != "":
			reins._banner_rects.append([name, _draw_banner(p + Vector2(0, -22), receipt, 1.0, true, false, 1.0)])

	_draw_foes()
	if reins.man and reins.man.alive() and not cam.is_position_behind(reins.man.position):
		reins._over.draw_circle(cam.unproject_position(reins.man.position), 9.0, Lobby.GOLD_BRIGHT, false, 2.2)

	_draw_jobs()
	reins.hand.draw()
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
		var n := 0
		for u: Unit in reins.game.companies["%d:%s" % [1 - reins.team, reins._hov_foe.group]].men:
			if u.alive() and not u.hidden and not u.safe:
				n += 1
				if not cam.is_position_behind(u.position):
					reins._over.draw_circle(cam.unproject_position(u.position), 7.0, ATTACK, false, 2.4)
		var bends := not reins.sight._turns_of(reins._path).is_empty() if reins._drag_mode in ["line", "lead"] else false      # a stroke that bends
		_say("%s: %s%s their %s (%d)%s" % [_who(), "go round and " if bends else "", "shoot" if _all_shoot() else "attack", reins.game.PLURAL.get(reins._hov_foe.kind, reins._hov_foe.kind), n, _odds()], ATTACK)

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
		var drawn: bool = reins._path.size() > 1 and prev.get("length", 0.0) > 1.5
		if not reins.everyone and reins.picked.is_empty():
			_say("Pick a company first", Lobby.INK)
		elif not prev.is_empty() and prev.length <= 1.5 and reins._hov_foe == null:
			_say("%s: go here" % _who(), Lobby.GOLD_BRIGHT)
		elif is_instance_valid(reins._hov_foe):
			if drawn:
				_draw_way(reins._path, ATTACK, 5.0)
		elif prev.has("order"):
			if prev.get("pulled", false):
				_draw_way(reins._path, Color(Lobby.GOLD_BRIGHT, 0.9), 5.0)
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
			_say("%s: %s" % [_who(), "stand along this line" if prev.order.has("turn") else ("go here, then %s their %s" % ["shoot" if _all_shoot() else "attack", reins.game.PLURAL.get(prev.after, prev.after)] if prev.has("after") else "go here")], ATTACK if prev.has("after") else Lobby.GOLD_BRIGHT)

# What letting go would do, by the pointer and big enough to read without looking for it. What it says is what is sent.
const ATTACK := Color(1.0, 0.42, 0.34)
func _say(words: String, col: Color) -> void:
	var size := reins._font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
	var room := reins._over.size
	var p := (reins._pointer if reins._drag_mode != "" else reins.get_viewport().get_mouse_position()) + Vector2(-size.x / 2.0, -46)
	var left := 14.0
	var keys: KeyList = reins.board._keys
	if keys and Rect2(keys.position, keys.size).grow(30.0).has_point(Vector2(minf(p.x, keys.size.x), p.y)):
		left = keys.position.x + keys.size.x + 18.0      # not under the list of keys
	p = Vector2(clampf(p.x, left, maxf(left, room.x - size.x - 14.0)), maxf(p.y, 30.0))
	var box := Look.tool(0)
	box.shadow_size = 0
	box.border_color = col
	reins._over.draw_style_box(box, Rect2(p + Vector2(-10, -20), Vector2(size.x + 20, 28)))
	reins._over.draw_string(reins._font, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)

func _all_shoot() -> bool:
	var any := false
	for name: String in reins._group_order:
		if reins._told(name):
			for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
				if u.alive() and u.state != "flee":
					if not u.shoots():
						return false
					any = true
	return any

# A captain sent at men far stronger than his own would say so before he goes. Strength is what they cost, less their wounds.
func _odds() -> String:
	if _all_shoot():
		return ""
	var sides := [0.0, 0.0]
	for u: Unit in reins.game.men:
		if u.alive() and not u.safe and not u.hidden and u.state != "flee" and (reins._told(u.group) if u.team == reins.team else u.group == reins._hov_foe.group):
			sides[0 if u.team == reins.team else 1] += Fight.price(u.kind) * u.hp / u.k.hp
	if sides[0] <= 0.0 or sides[1] < sides[0] * 1.6:
		return ""
	return ": %s as strong as you" % ("twice" if sides[1] < sides[0] * 2.5 else "%d times" % roundi(sides[1] / sides[0]))

func _who() -> String:
	if reins.everyone:
		return "Everyone" if reins._own.is_empty() else "Main body"
	return reins.wording._list(reins.picked.keys())

# What his men are about, for as long as they are about it: gold footprints where they will stand, red to those they go for.
# Without it he could not tell an order obeyed from an order lost, and gave it again.
func _draw_jobs() -> void:
	var cam: Camera3D = reins.game.cam
	for name: String in reins._group_order:
		if reins._state(name) != "up":
			continue
		var held := reins._told(name) or name == reins._hov_group
		var prey := {}
		var n := 0
		var captain := reins.wording._captain_charge(name)
		for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
			if not u.alive() or u.safe or u.state == "flee":
				continue
			if u.order == "charge" and u.prey != "":
				prey[u.prey] = prey.get(u.prey, 0) + 1
			elif captain and u.order == "charge" and u.target != null and u.target.alive() and u.target.team != u.team:
				prey[u.target.group] = prey.get(u.target.group, 0) + 1
			elif u.order == "move" and u.position.distance_to(u.goal) > 2.0:
				var at := Vector3(u.goal.x, World.ground(u.goal.x, u.goal.z) + 0.05, u.goal.z)
				if not cam.is_position_behind(at):
					reins._over.draw_circle(cam.unproject_position(at), 3.5, Color(Lobby.GOLD_BRIGHT, 0.75 if held else 0.35))
					n += 1
		for whom: String in prey:
			var c: Dictionary = reins.game.companies["%d:%s" % [1 - reins.team, whom]]
			if c.men.any(func(e: Unit) -> bool: return e.alive() and not e.safe and not e.hidden and e.state != "flee"):
				_draw_arrow(reins._roll[name].mid, c.mid, Color(ATTACK, 0.85 if held else 0.4), reins.wording._captain_charge(name))

func _draw_arrow(from: Vector3, to: Vector3, col: Color, own := false) -> void:
	var cam: Camera3D = reins.game.cam
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	if way.length() < 5.0:
		return
	var a := from + way.normalized() * 1.5
	var z := to - way.normalized() * 1.5
	a.y = World.ground(a.x, a.z) + 0.2
	z.y = World.ground(z.x, z.z) + 0.2
	if cam.is_position_behind(a) or cam.is_position_behind(z):
		return
	var tip := cam.unproject_position(z)
	var tail := cam.unproject_position(a)
	var back := (tail - tip).normalized() * 15.0
	if own:      # his captain's charge: a broken line and an open head, not the solid arrow of an order he gave
		var span := tip - tail
		var steps := maxi(2, int(span.length() / 10.0))
		for i in steps:
			if i % 2 == 1:
				continue
			var dash_a := tail + span * (float(i) / steps)
			var dash_b := tail + span * (float(i + 1) / steps)
			reins._over.draw_line(dash_a, dash_b, col, 2.0, true)
		reins._over.draw_line(tip, tip + back.rotated(0.55), col, 2.0, true)
		reins._over.draw_line(tip, tip + back.rotated(-0.55), col, 2.0, true)
		return
	reins._over.draw_line(tail, tip + back * 0.8, col, 3.0, true)
	reins._over.draw_colored_polygon(PackedVector2Array([tip, tip + back.rotated(0.45), tip + back.rotated(-0.45)]), col)

# a company he does not hold: what they carry and the key that picks them
# What an AI general is told of the enemy, on the field: every company in sight of his men, what they are, how many, and
# whether they waver. Counted twice a second by the same rule (Command._seen); those out of the picture wait at its edge.
var _foes: Array = []        # [kind, men, mood, the men]
var _counted := -1

func _count_foes() -> void:
	_counted = reins.game.ticks
	_foes = []
	for c: Dictionary in reins.game.companies.values():
		if c.team == reins.team:
			continue
		var kinds := {}      # pikes among the shields are a word of their own, as they are to an AI
		for u: Unit in c.men:
			if u.alive() and not u.safe and reins.game.command._seen(reins.team, u):
				kinds.get_or_add(u.kind, []).append(u)
		for kind: String in kinds:
			var men: Array = kinds[kind]
			var shy := men.filter(func(u: Unit) -> bool: return u.state in ["flee", "waver"]).size()
			_foes.append([kind, men.size(), "running" if shy > men.size() * 0.6 else ("wavering" if shy > men.size() * 0.25 else ""), men])

func _draw_foes() -> void:
	if _counted < 0 or absi(reins.game.ticks - _counted) >= 15:
		_count_foes()
	var cam: Camera3D = reins.game.cam
	var taken: Array = reins._banner_rects.map(func(b: Array) -> Rect2: return b[1])
	var font: Font = reins._font
	for f: Array in _foes:
		var mid := Vector3.ZERO
		for u: Unit in f[3]:
			mid += u.position / f[3].size()
		var edge := _edge_of(mid)
		var out := edge != Vector2.INF
		if not out and cam.is_position_behind(mid + Vector3(0, 2.8, 0)):
			continue
		var words: String = str(f[1]) + ("" if f[2] == "" else " " + f[2])
		var wide := 30.0 + font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var p := edge if out else cam.unproject_position(mid + Vector3(0, 2.8, 0)) - Vector2(0, 18)
		var rect := Rect2(p - Vector2(wide / 2.0, 9), Vector2(wide, 18))
		var list: KeyList = reins.board._keys
		if is_instance_valid(list) and list.get_global_rect().grow(4.0).intersects(rect):      # never behind the list of keys: beside it, pointing in
			rect.position.x = list.get_global_rect().end.x + 18.0
			edge = Vector2(0.0, rect.get_center().y)
			out = true
		rect.position.y = maxf(rect.position.y, 50.0)      # nor under what is written along the top
		for tries in 12:
			var hit := taken.filter(func(o: Rect2) -> bool: return o.intersects(rect))
			if hit.is_empty():
				break
			rect.position.y = hit[0].end.y + 3.0 if out or hit[0].position.y < 72.0 else hit[0].position.y - 21.0
		taken.append(rect)
		reins._over.draw_rect(rect, Color(0.09, 0.14, 0.27, 0.8))
		if out:      # which way to look
			var way := Vector2.LEFT if edge.x == 0.0 else (edge - reins._over.size / 2.0).normalized()
			var side := way.orthogonal() * 6.0
			var tip := rect.get_center() + way * (absf(way.x) * wide / 2.0 + absf(way.y) * 9.0)
			reins._over.draw_colored_polygon(PackedVector2Array([tip + way * 13.0, tip + way * 3.0 + side, tip + way * 3.0 - side]), Color(0.55, 0.7, 1.0, 0.9))
		reins._over.draw_set_transform(rect.position + Vector2(12, 9), 0.0, Vector2(0.7, 0.7))
		CompanyCard.badge(reins._over, f[0], Vector2.ZERO, Color(0.8, 0.88, 1.0))
		reins._over.draw_set_transform(Vector2.ZERO)
		reins._over.draw_string(font, rect.position + Vector2(24, 13.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.75, 0.35) if f[2] else Color(0.88, 0.93, 1.0))

func _draw_mark(p: Vector2, name: String, morale: float, alpha: float) -> Rect2:
	var most := 0
	var kind := ""
	for k: String in reins._roll[name].kinds:
		if reins._roll[name].kinds[k] > most:
			most = reins._roll[name].kinds[k]
			kind = k
	var rect := Rect2(p - Vector2(24, 13), Vector2(48, 22))
	_wood(rect, alpha)
	reins._over.draw_set_transform(rect.position + Vector2(12, 11), 0.0, Vector2(0.8, 0.8))
	CompanyCard.badge(reins._over, kind, Vector2.ZERO, Color(Look.col("lead_ink"), alpha))
	reins._over.draw_set_transform(Vector2.ZERO)
	reins._over.draw_string(reins._font, rect.position + Vector2(24, 16), "[%d]" % reins._slot(name), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Look.col("lead_ink"), alpha))
	var bar := Color(0.50, 0.85, 0.45) if morale > 0.6 else (Color(0.95, 0.72, 0.25) if morale > 0.42 else Color(1.0, 0.35, 0.3))
	reins._over.draw_rect(Rect2(rect.position + Vector2(0, 22), Vector2(48.0 * clampf(morale, 0.0, 1.0), 2.5)), Color(bar, alpha))
	return rect

# a way over the ground
func _draw_way(places: Array, col: Color, thick := 3.0) -> void:
	var line := PackedVector2Array()
	for p: Vector3 in places:
		var at := Vector3(p.x, World.ground(p.x, p.z) + 0.1, p.z)
		if reins.game.cam.is_position_behind(at):
			return
		line.append(reins.game.cam.unproject_position(at))
	if line.size() > 1:
		reins._over.draw_polyline(line, col, thick, true)

# a flag where a company was told to move, and the way there
func _draw_move(o: Dictionary, sent: bool) -> void:
	var cam: Camera3D = reins.game.cam
	var charge: bool = o.get("do") == "charge" and str(o.get("target", "")) != ""
	var to := Vector3.ZERO
	if charge and o.has("side") and o.has("ahead"):
		to = Vector3(Command.across(reins.team, float(o.side)), 0.0, Command.ahead(reins.team, float(o.ahead)))
	elif charge:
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

func _wood(rect: Rect2, alpha: float, sel := false, hov := false) -> void:
	var box := Look.tool(0)
	box.shadow_size = 0
	box.bg_color.a *= alpha
	if sel or hov:
		box.border_color = Color(Lobby.GOLD_BRIGHT if sel else Look.col("gold"), alpha)
	else:
		box.border_color.a *= alpha
	if sel:
		box.set_border_width_all(2)
	reins._over.draw_style_box(box, rect)

func _draw_banner(p: Vector2, words: String, morale: float, sel: bool, hov: bool, alpha: float) -> Rect2:
	var size := reins._font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var rect := Rect2(p - Vector2(size.x / 2.0 + 6, 10), Vector2(size.x + 12, 18))
	_wood(rect, (0.90 if sel else (0.78 if hov else 0.70)) * alpha, sel, hov)
	var bar_col := Color(0.50, 0.85, 0.45) if morale > 0.6 else (Color(0.95, 0.72, 0.25) if morale > 0.42 else Color(1.0, 0.35, 0.3))
	reins._over.draw_rect(Rect2(rect.position + Vector2(0, 18), Vector2(rect.size.x * clampf(morale, 0.0, 1.0), 2.5)), Color(bar_col, alpha))
	reins._over.draw_string(reins._font, p + Vector2(-size.x / 2.0, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Lobby.GOLD_BRIGHT if sel else Look.col("lead_ink"), alpha))
	return rect
