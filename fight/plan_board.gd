class_name PlanBoard extends PanelContainer
# The opening plan of the company he has picked while placing: what they do, and when, with nobody telling them.
# Right-click on the field adds to it by pointing; here he reads it and changes it. It can say all that an AI general's plan can.

const WORDS := {"hold": "stand and hold", "advance": "walk forward and fight", "charge": "attack", "fall_back": "fall back", "skirmish": "shoot, keep away",
	"feign": "fake a retreat", "rally": "rally", "withdraw": "withdraw and mend", "guard": "guard", "relieve": "swap with", "join": "join"}
const MOMENTS := [["at the start", {}], ["once they arrive", {"arrived": true}], ["enemy within 12 m", {"enemy_within": 12}], ["enemy within 20 m", {"enemy_within": 20}],
	["enemy within 35 m", {"enemy_within": 35}], ["the enemy wavers", {"enemy_wavering": true}], ["after 10 s", {"time": 10}], ["after 20 s", {"time": 20}], ["after 30 s", {"time": 30}],
	["after 45 s", {"time": 45}], ["after 60 s", {"time": 60}], ["after 90 s", {"time": 90}], ["20% are lost", {"losses": 0.2}], ["35% are lost", {"losses": 0.35}], ["50% are lost", {"losses": 0.5}],
	["a way in opens", {"way_open": true}]]
const MARKS := [[0, "start"], [1, "arrived"], [3, "foe 20 m"], [5, "they waver"], [7, "20 s"], [13, "35% lost"]]

var camp: Camp
var wheel: OrderWheel
var _rows: VBoxContainer
var _head: Label
var _when := 0
var _spot := {}           # what the wheel was opened on
var _font := ThemeDB.fallback_font
static var wanted := false      # kept for the evening: who opened it keeps it open

func _init(of: Camp) -> void:
	camp = of
	add_theme_stylebox_override("panel", Page.leaf())
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -12
	offset_top = 74
	visible = false
	set_process_input(true)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	add_child(col)
	_head = Page.words("", 18, "title", "title")
	col.add_child(_head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	Page.slim(scroll)
	col.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 5)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_rows.minimum_size_changed.connect(func() -> void:
		scroll.custom_minimum_size = Vector2(330, minf(_rows.get_combined_minimum_size().y, 300.0))
		reset_size.call_deferred())
	var foot := Page.words("Hold on the field: add an order" if Look.touch() else "Right-click the field: add an order", 15, "soft", "italic")
	col.add_child(foot)
	wheel = OrderWheel.new()
	wheel.chosen.connect(_chose)
	wheel.timed.connect(func(i: int) -> void: _when = i)

# ---------------------------------------------------------------- whose plan
func groups() -> Array:
	var out := []
	for i: int in camp._sel_units:
		if camp.units[i].group not in out:
			out.append(camp.units[i].group)
	return out

func _nice(group: String) -> String:
	return group.left(1).to_upper() + group.substr(1)

# every order that is meant for this company, those it shares with others too
func steps(group: String) -> Array:
	var kinds := camp.units.filter(func(u: Dictionary) -> bool: return u.group == group).map(func(u: Dictionary) -> String: return u.type)
	return camp.rules.filter(func(r: Dictionary) -> bool: return r.who.any(func(w: String) -> bool: return w == group or w == "all" or w in kinds))

static func at_start(r: Dictionary) -> bool:
	return r.get("when") == null or r.when.is_empty()

func show_plan() -> void:
	var who := groups()
	visible = wanted and not who.is_empty()
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	if who.is_empty():
		return
	if who.size() > 1:
		_head.text = "Plan: %d companies" % who.size()
		_rows.add_child(_openings(who))
		_rows.add_child(Page.words("Right-click gives them all the same order.\nPick one company to see its plan.", 15, "ink"))
		_place.call_deferred()
		return
	var parts: Array = camp.units.filter(func(u: Dictionary) -> bool: return u.group == who[0])
	var many: int = parts.reduce(func(n: int, u: Dictionary) -> int: return n + int(u.count), 0)
	var kinds := {}
	for u: Dictionary in parts:
		kinds[u.type] = true
	_head.text = "Plan: %d %s" % [many, "men together" if kinds.size() > 1 else (camp.plural(parts[0].type) if many > 1 else str(parts[0].type).replace("_", " "))]
	_rows.add_child(_openings(who))
	var mine := steps(who[0])
	for i in mine.size():
		_rows.add_child(_row(i, mine[i], who[0]))
	if mine.is_empty():
		_rows.add_child(Page.words("No orders: they use their own judgement.", 15, "ink"))
	_place.call_deferred()

func toggle() -> void:
	wanted = not wanted
	show_plan()

func close_board() -> void:
	wanted = false
	visible = false

func line_for(group: String) -> String:
	var mine := steps(group)
	if mine.is_empty():
		return "No orders: they use their own judgement."
	var bits: PackedStringArray = []
	for r: Dictionary in mine:
		bits.append(_step_words(r, mine.size()))
	var line := bits[0].left(1).to_upper() + bits[0].substr(1)
	for i in range(1, bits.size()):
		line += ", then " + bits[i]
	return line

func _step_words(r: Dictionary, many: int) -> String:
	var bit := str(WORDS.get(r.do, r.do))
	if r.do == "hold":
		if r.get("stand"):
			bit = "hold this ground"
		elif many == 1 and at_start(r):
			bit = "hold, then captain decides"
		else:
			bit = "hold"
	elif r.do == "move":
		var side := float(r.get("side", 0.0) if r.get("side") != null else 0.0)
		bit = "go left" if side < -1.0 else ("go right" if side > 1.0 else "go there")
		if r.get("then"):
			bit += ", then charge"
	elif r.do == "charge":
		bit = "attack"
		if r.get("target"):
			bit += " " + camp.plural(str(r.target))
	elif r.do in ["guard", "relieve", "join"] and r.get("target"):
		bit += " " + _nice(str(r.target))
	if r.get("when") and not r.when.is_empty():
		var when := _when_words(r.when)
		bit += (" " if when.begins_with("once ") or when.begins_with("after ") or when.begins_with("at ") else " when ") + when
	return bit

func line_now() -> String:
	var who := groups()
	if who.is_empty():
		return ""
	if who.size() == 1:
		return line_for(who[0])
	var first := line_for(who[0])
	for g: String in who:
		if line_for(g) != first:
			return "%d companies, plans differ" % who.size()
	return first

func _when_words(when: Dictionary) -> String:
	for m: Array in MOMENTS:
		if m[1].is_empty():
			continue
		var key: String = m[1].keys()[0]
		if when.has(key) and (typeof(when[key]) == TYPE_BOOL or is_equal_approx(float(m[1].values()[0]), float(when[key]))):
			return str(m[0])
	return str(when.keys()[0]) if not when.is_empty() else ""

func _openings(who: Array) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(Page.words("Starts by", 13, "soft", "title"))
	var now := camp._opening_of(str(who[0]))
	if who.size() > 1:
		for g: String in who:
			if camp._opening_of(g) != now:
				now = -1
				break
	var names: Array = Camp.OPENINGS.map(func(o: Array) -> String: return o[0])
	if now < 0:
		names.append("Custom plan")
	var pick := Page.pick(names, func(i: int) -> void:
		if i >= Camp.OPENINGS.size():
			return
		camp._snap()
		for g: String in who:
			camp._set_opening(g, i)
		camp._show(), "What this company does by itself at the start", 14)
	pick.fit_to_longest_item = false
	pick.custom_minimum_size = Vector2(300, 28)
	pick.select(now if now >= 0 else names.size() - 1)
	box.add_child(pick)
	return box

# one home: right side, standing on the bottom card
func _place() -> void:
	if not visible:
		return
	reset_size()
	var view := camp.get_viewport().get_visible_rect().size
	var tall := maxf(size.y, 80.0)
	var wide := maxf(size.x, 330.0)
	var card_top := view.y - 12.0
	if camp.screen._card:
		card_top = camp.screen._card.get_global_rect().position.y
	var top := maxf(74.0, card_top - 8.0 - tall)
	var left := view.x - 12.0 - wide
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	grow_horizontal = Control.GROW_DIRECTION_END
	offset_left = left
	offset_top = top
	offset_right = left + wide
	offset_bottom = top + tall

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if camp.offer.is_empty():
		return
	if event.keycode == KEY_T:
		if camp._sel_units.is_empty():
			return
		toggle()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and visible:
		if wheel.visible:
			return
		close_board()
		get_viewport().set_input_as_handled()

func _pick(items: Array, now: int, then: Callable, wide := 0) -> OptionButton:
	var o := Page.pick(items, then, "", 14)
	o.custom_minimum_size = Vector2(wide, 24)
	o.fit_to_longest_item = false
	o.select(now)
	return o

func _change(r: Dictionary, how: Callable) -> void:
	# undo keeps copies, so the live rule is found by its place
	var i := camp.rules.find(r)
	camp._snap()
	how.call(camp.rules[i])
	camp._show()

func _row(i: int, r: Dictionary, group: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	box.add_child(top)
	top.add_child(Page.words(str(i + 1), 17, "mark", "title"))
	var when: Dictionary = r.when if r.get("when") != null else {}
	var keys := when.keys()
	# every condition must hold; one more can always be added
	for k in keys.size() + (1 if keys.size() < 3 else 0):
		var names := MOMENTS.map(func(m: Array) -> String: return m[0])
		var now := 0
		if k < keys.size():
			now = -1
			for m in MOMENTS.size():
				if MOMENTS[m][1].size() and MOMENTS[m][1].keys()[0] == keys[k] and (typeof(when[keys[k]]) == TYPE_BOOL or is_equal_approx(float(MOMENTS[m][1].values()[0]), float(when[keys[k]]))):
					now = m
			if now < 0:      # a number of somebody else's choosing
				now = names.size()
				names.append({"time": "after %s s", "enemy_within": "enemy within %s m", "losses": "%s of them lost"}.get(keys[k], keys[k] + " %s") % str(when[keys[k]]))
		if k > 0:
			names[0] = "and…"
		var was: String = keys[k] if k < keys.size() else ""
		top.add_child(_pick(names, now, func(m: int) -> void:
			if m < MOMENTS.size():
				_change(r, func(x: Dictionary) -> void:
					var w: Dictionary = x.when.duplicate() if x.get("when") != null else {}
					w.erase(was)
					w.merge(MOMENTS[m][1], true)
					x.when = w), 118 if keys.size() < 2 else 88))
		if keys.is_empty():
			break
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var out := Page.button("✕", func() -> void:
		camp._snap()
		camp.rules.erase(r)
		camp._show())
	out.custom_minimum_size = Vector2(24, 24)
	out.tooltip_text = "Take this order out."
	top.add_child(out)

	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 5)
	box.add_child(low)
	var sign := Control.new()
	sign.custom_minimum_size = Vector2(30, 24)
	sign.draw.connect(func() -> void: OrderSign.draw(sign, _sign(r), Vector2(20, 12), Look.col("ink"), 0.8))
	low.add_child(sign)
	var shared := "" if r.who == [group] else ("everyone: " if "all" in r.who else "with others: ")
	if r.do == "move":
		low.add_child(Page.words(shared + "go there, then", 15))
		low.add_child(_pick(["captain decides", "hold there", "charge"], 2 if r.get("then") else (1 if r.get("stand") or r.get("width") else 0), func(m: int) -> void:
			_change(r, func(x: Dictionary) -> void:
				x.erase("then")
				x.erase("stand")
				if m == 2: x.then = "charge"
				elif m == 1: x.stand = true
				else: x.erase("width")), 112))      # a line of that width is ground to hold
		for t: Array in [["⟲", -15.0], ["⟳", 15.0]]:
			var b := Page.button(t[0], func() -> void:
				_change(r, func(x: Dictionary) -> void:
					x.turn = wrapf(float(x.get("turn", 0.0) if x.get("turn") != null else 0.0) + t[1], -180.0, 180.0)))
			b.custom_minimum_size = Vector2(24, 24)
			b.tooltip_text = "Set the way they face when they stand there (now %s)." % ("%d°" % roundi(float(r.turn)) if r.get("turn") != null else "as they judge best")
			low.add_child(b)
		if r.get("turn") != null:
			var wide := [0, 6, 10, 15, 20, 30, 45, 60]
			var at := 0
			for m in wide.size():
				if r.get("width") != null and absf(wide[m] - float(r.width)) < absf(wide[at] - float(r.width)):
					at = m
			low.add_child(_pick(wide.map(func(w: int) -> String: return "%d m wide" % w if w else "any width"), at, func(m: int) -> void:
				_change(r, func(x: Dictionary) -> void:
					if m: x.width = wide[m]
					else: x.erase("width")), 80))
	else:
		low.add_child(Page.words(shared + str(WORDS.get(r.do, r.do)) + (" " + _nice(str(r.target)) if r.do in ["guard", "relieve", "join"] else ""), 15))
	if r.do == "hold" and at_start(r):
		low.add_child(_pick(["then captain decides", "until told otherwise"], 1 if r.get("stand") else 0, func(m: int) -> void:
			_change(r, func(x: Dictionary) -> void:
				if m: x.stand = true
				else: x.erase("stand")), 140))
	if r.do == "charge":
		var foes: Array = [""] + Reins.TARGET_KINDS
		low.add_child(_pick(foes.map(func(k: String) -> String: return camp.plural(k) if k else "the nearest"), maxi(0, foes.find(str(r.get("target", "") if r.get("target") != null else ""))), func(m: int) -> void:
			_change(r, func(x: Dictionary) -> void:
				x.erase("wing")
				if m: x.target = foes[m]
				else: x.erase("target")), 100))
		if r.get("target"):
			var wings := ["", "left", "centre", "right"]
			low.add_child(_pick(["anywhere", "on the left", "in the centre", "on the right"], maxi(0, wings.find(str(r.get("wing", "")))), func(m: int) -> void:
				_change(r, func(x: Dictionary) -> void:
					if m: x.wing = wings[m]
					else: x.erase("wing")), 84))
	elif r.do in ["move", "hold", "advance", "fall_back", "skirmish"]:
		var forms: Array = [""] + Reins.SHAPES
		low.add_child(_pick(forms.map(func(f: String) -> String: return Reins.FORM_INFO[f][0] if f else "as they are"), maxi(0, forms.find(str(r.get("form", "") if r.get("form") != null else ""))), func(m: int) -> void:
			_change(r, func(x: Dictionary) -> void:
				if m: x.form = forms[m]
				else: x.erase("form")), 92))
	return box

func _sign(r: Dictionary) -> String:
	if r.do == "move":
		return "go_charge" if r.get("then") else "go"
	return "attack" if r.do == "charge" else str(r.do)

# ---------------------------------------------------------------- adding by pointing
func open(mouse: Vector2) -> void:
	var over := camp.sight._hit_unit(mouse)
	if camp._sel_units.is_empty():
		if over < 0:
			camp._say("Pick a company first, then right-click where it should go.")
			return
		camp._sel_units.assign(camp._same(over))
		camp.screen._refresh()
	wanted = true
	show_plan()
	var other: String = camp.units[over].group if over >= 0 and camp.units[over].group not in groups() else ""
	_spot = {"mouse": mouse, "place": camp.sight._ground(mouse), "other": other}
	# a second place to go is meant for when they have reached the first
	_when = 1 if groups().any(func(g: String) -> bool: return steps(g).any(func(r: Dictionary) -> bool: return r.do == "move")) else 0
	if other != "":
		wheel.show_at(mouse, [["join", "join", "Join them", "Make the two one company, now."], ["guard", "guard", "Guard them", "Stay beside this company and take on whoever comes near it."],
			["relieve", "relieve", "Swap places", "Change places with this company when the moment comes."]], _marks(), _when, _nice(other))
	else:
		wheel.show_at(mouse, [["go", "go", "Go here", "Walk to this place."], ["shapes", "shapes", "Shape here…", "Go there and stand in a shape you choose."],
			["go_charge", "go_charge", "Go, then charge", "Walk to this place, then charge whoever is nearest."], ["charge", "attack", "Attack", "Attack. Whom, you choose in the plan at the right."],
			["advance", "advance", "Advance", "Walk forward and fight."], ["more", "rally", "More…", "Shoot and keep away, fake retreat, rally, withdraw."], ["fall_back", "fall_back", "Fall back", "Give ground facing the enemy, then hold."], ["hold", "hold", "Hold", "Stand where they are."]],
			_marks(), _when, "Plan")

func _marks() -> Array:
	var out := []
	for m: Array in MARKS + ([[15, "way in"]] if Siege.on else []):
		out.append([m[0], m[1], "When: %s. Finer choices are in the plan at the right." % MOMENTS[m[0]][0]])
	return out

func _chose(what: String) -> void:
	if what == "shapes":
		wheel.show_at(_spot.mouse, Reins.SHAPES.map(func(f: String) -> Array: return ["shape:" + f, f, Reins.FORM_INFO[f][0], Reins.FORM_INFO[f][1]]), _marks(), _when, "Shape")
		return
	if what == "more":
		wheel.show_at(_spot.mouse, [["skirmish", "skirmish", "Shoot, back off", "Shooters stay 11 m or more away and shoot."], ["feign", "feign", "Fake retreat", "Pretend to run, then turn on whoever follows."],
			["rally", "rally", "Rally", "Call back those who run, once for each man."], ["withdraw", "withdraw", "Withdraw", "Everyone goes back to rest and mend, once a battle."]], _marks(), _when, "More")
		return
	if what == "join":
		camp._sel_units.append_array(camp._same(range(camp.units.size()).filter(func(i: int) -> bool: return camp.units[i].group == _spot.other)[0]))
		camp._join_selected()
		return
	var goes := what in ["go", "go_charge"] or what.begins_with("shape:")
	if goes and _spot.place == Vector3.INF:
		return
	camp._snap()
	var who := groups()
	# several companies keep their places beside each other
	var mids := {}
	var all := Vector2.ZERO
	for g: String in who:
		var parts := camp.units.filter(func(u: Dictionary) -> bool: return u.group == g)
		mids[g] = Vector2.ZERO
		for u: Dictionary in parts:
			mids[g] += Vector2(u.x, u.z) / parts.size()
		all += mids[g] / who.size()
	for g: String in [who[0]] if what == "withdraw" else who:
		var r := {"who": ["all"] if what == "withdraw" else [g], "do": "move" if goes else what, "when": MOMENTS[_when][1].duplicate()}
		if goes:
			var off := camp.sight._world(mids[g].x, mids[g].y) - camp.sight._world(all.x, all.y)
			r.side = snappedf(clampf(Command.across(camp.team, _spot.place.x + off.x), -World.half, World.half), 0.1)
			r.ahead = snappedf(clampf(Command.ahead(camp.team, _spot.place.z + off.z), 2.0 - World.edge, World.edge - 2.0), 0.1)
			if what == "go_charge":
				r.then = "charge"
			elif what != "go":
				r.form = what.trim_prefix("shape:")
		elif what == "hold":      # he said so himself; a shape alone promises nothing
			r.stand = true
		elif what in ["guard", "relieve"]:
			r.target = _spot.other
		if at_start(r) and what != "withdraw":      # they can do only one thing at the start: this instead of that
			var shape := camp._form_of(g)
			camp.rules = camp.rules.filter(func(x: Dictionary) -> bool: return not (x.who == [g] and at_start(x)))
			if shape and not r.has("form") and r.do not in ["guard", "relieve", "feign", "rally", "charge"]:
				r.form = shape
			camp.rules.insert(0, r)
		else:
			camp.rules.append(r)
	camp._show()

# ---------------------------------------------------------------- on the field
# where the plan takes them: a numbered way for the company he has picked, a faint one for the others
func draw_on(over: Control) -> void:
	var cam: Camera3D = camp.game.cam
	var mine := groups()
	var done := []
	for u: Dictionary in camp.units:
		if u.group in done:
			continue
		done.append(u.group)
		var lit: bool = u.group in mine
		var was := camp.sight._world(u.x, u.z)
		var plan := steps(u.group)
		for i in plan.size():
			var r: Dictionary = plan[i]
			if r.do != "move":
				continue
			var to := Vector3(Command.across(camp.team, float(r.side)), 0, Command.ahead(camp.team, float(r.ahead)))
			to.y = World.ground(to.x, to.z)
			var line := PackedVector2Array()
			for k in 13:
				var at := was.lerp(to, k / 12.0)
				at.y = World.ground(at.x, at.z) + 0.1
				if not cam.is_position_behind(at):
					line.append(cam.unproject_position(at))
			if line.size() > 1:
				over.draw_polyline(line, Color(Lobby.GOLD_BRIGHT, 0.85) if lit else Color(Lobby.GOLD, 0.28), 2.5 if lit else 1.5, true)
			if lit and not cam.is_position_behind(to):
				var p := cam.unproject_position(to)
				if r.get("turn") != null:
					camp.marks._draw_face_arrow(cam, to, Command.facing(camp.team, deg_to_rad(float(r.turn))), 3.8, Lobby.GOLD_BRIGHT, 2.8)
				over.draw_circle(p, 11.0, Color(0.07, 0.055, 0.04, 0.95), true, -1.0, true)
				over.draw_arc(p, 11.0, 0, TAU, 24, Lobby.GOLD_BRIGHT, 1.5, true)
				over.draw_string(_font, p + Vector2(-3.5, 4.5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Lobby.GOLD_BRIGHT)
				if r.get("then"):
					OrderSign.draw(over, "attack", p + Vector2(22, 0), Lobby.GOLD_BRIGHT, 0.7)
			was = to
