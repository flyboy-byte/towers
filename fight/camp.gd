class_name Camp
extends CanvasLayer
# Where a player at this computer buys an army and puts it on the real field with the
# mouse. The war room keeps the prices and limits and has the last word on the plan.

signal done(ready: bool)

const KEPT := "user://camp.json"          # the last army, for next time
const ENTRIES := 24
const ONES := ["ballista", "standard", "drummer", "sergeant", "surgeon", "carpenter"]      # bought one by one
# what a company does by itself; the player can still order it about later
const OPENINGS := [
	["Hold, charge when they come close", [{"do": "hold"}, {"do": "charge", "when": {"enemy_within": 12}}]],
	["Hold here", [{"do": "hold"}]],
	["Advance", [{"do": "advance"}]],
	["Charge at once", [{"do": "charge"}]],
	["Shoot and keep away", [{"do": "skirmish"}]],
	["Hold, charge when they waver", [{"do": "hold"}, {"do": "charge", "when": {"enemy_wavering": true}}]],
	["Go round the left, then hit their archers", [{"do": "move", "side": -1, "ahead": 4}, {"do": "charge", "target": "archer", "when": {"arrived": true}}]],
	["Go round the right, then hit their archers", [{"do": "move", "side": 1, "ahead": 4}, {"do": "charge", "target": "archer", "when": {"arrived": true}}]],
]
const SPACING := [["Tight", 1.05], ["Normal", 1.4], ["Loose", 2.2]]

var game                       # fight.gd
var team := 0
var files: Array = []
var offer := {}                # the shop, as the war room gives it
var units: Array = []
var works: Array = []
var rules: Array = []          # {"who": [group], ...}
var general := "The Captain"

var _unit := -1                # which entry is picked, or -1
var _work := -1
var _crew: Array = []          # the men of each entry
var _grab := Vector3.INF       # where on the ground the mouse took hold
var _held := Vector2.ZERO      # where the piece stood then
var _shop: VBoxContainer
var _rows := {}
var _purse: Label
var _note: Label
var _card: PanelContainer
var _title: Label
var _open_pick: OptionButton
var _form_pick: OptionButton
var _gap_pick: OptionButton
var _company_row: Control
var _work_row: Control
var _over: Control
var _name: LineEdit
var _ready_btn: Button
var _font := ThemeDB.fallback_font

func side() -> float:
	return -1.0 if team == 0 else 1.0

func _ready() -> void:
	layer = 5
	_build()
	_note.text = "Opening the shop…"
	game.war.seat(team, "briefing", null, func(ok: bool, data: Dictionary) -> void:
		if not ok:
			_note.text = "The war room does not answer: " + str(data.get("error", "no connection"))
			return
		offer = data.your_army
		offer.types = data.types
		offer.forms = data.forms
		_fill_shop()
		var kept = JSON.parse_string(FileAccess.get_file_as_string(KEPT)) if FileAccess.file_exists(KEPT) else null
		if typeof(data.get("your_plan")) == TYPE_DICTIONARY:
			_take(data.your_plan)
		elif typeof(kept) == TYPE_DICTIONARY and _fits(kept):
			_take(kept)
		elif _fixed():
			_everyone()
		else:
			_take({})
		_note.text = "Pick soldiers on the left. Drag them where you want them." if units.is_empty() else "Your last army is back. Drag men to move them.")
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.want = Vector3(0, 0, side() * (Land.gap() + 9.0))
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.8
	cam.dist = 34.0

# ---------------------------------------------------------------- the army
func _fixed() -> bool:
	return offer.has("men")

func _price(kind: String) -> int:
	return 0 if _fixed() else int(offer.prices.get(kind, 0))

func _have(kind := "") -> int:
	var n := 0
	for u in units:
		n += int(u.count) if kind == "" or u.type == kind else 0
	return n

func _cost(w: Dictionary) -> int:
	var each: bool = offer.works_limits.fixed_lengths.has(w.type)
	return ceili(float(offer.works_price_per_metre[w.type]) * (1.0 if each else float(w.length)))

func _left() -> int:
	var spent := 0
	for w in works:
		spent += _cost(w)
	for u in units:
		spent += _price(u.type) * int(u.count)
	return int(offer.get("credits_for_works", 0) if _fixed() else offer.credits) - spent

# how many more of a kind he may still have
func _room(kind: String) -> int:
	if _fixed():
		return int(offer.men.get(kind, 0)) - _have(kind)
	var n := mini(int(offer.men_max) - _have(), int(_left() / float(maxi(1, _price(kind)))))
	if offer.most_of_a_kind.has(kind):
		n = mini(n, int(offer.most_of_a_kind[kind]) - _have(kind))
	return maxi(0, n)

func _fits(army: Dictionary) -> bool:
	if typeof(army.get("units")) != TYPE_ARRAY or army.units.size() > ENTRIES:
		return false
	var was := [units, works]
	units = army.units
	works = army.get("works", [])
	var fine: bool = units.all(func(u: Dictionary) -> bool: return offer.types.has(u.get("type"))) and (works.is_empty() or offer.has("works_limits"))
	if fine:
		fine = _left() >= 0
		for u in units:
			fine = fine and (_have(u.type) <= int(offer.men.get(u.type, 0)) if _fixed() else _have(u.type) <= int(offer.most_of_a_kind.get(u.type, offer.men_max)))
		if not _fixed():
			fine = fine and _have() <= int(offer.men_max)
	units = was[0]
	works = was[1]
	return fine

func _take(army: Dictionary) -> void:
	var copy: Dictionary = army.duplicate(true)
	units = copy.get("units", [])
	works = copy.get("works", [])
	rules = []
	for u in units:
		u.count = int(u.get("count", 1))
		u.group = str(u.get("group", u.type))
		for key: String in ["x", "z", "gap"]:
			u[key] = float(u.get(key, {"x": 0.0, "z": 9.0, "gap": 1.3}[key]))
	for r: Dictionary in copy.get("rules", []) if copy.get("rules") else []:
		r.who = r.who if typeof(r.who) == TYPE_ARRAY else [r.who]
		rules.append(r)
	for u in units:
		if not rules.any(func(r: Dictionary) -> bool: return u.group in r.who or "all" in r.who or u.type in r.who):
			_set_opening(u.group, _usual(u.type))
	if copy.get("commander"):
		general = str(copy.commander)
		_name.text = general
	_unit = -1
	_work = -1
	_show()

func _everyone() -> void:
	_take({})
	for kind: String in offer.men:
		while _room(kind) > 0 and units.size() < ENTRIES:
			_hire(kind, mini(20, _room(kind)))

func _usual(kind: String) -> int:
	if kind in ["archer", "crossbow", "javelin", "firepot"]:
		return 4
	if kind in ["ballista", "standard", "drummer", "sergeant", "surgeon", "carpenter"]:
		return 1
	return 7 if kind in ["horse", "lancer"] else 0

func _hire(kind: String, many: int) -> void:
	many = mini(many, _room(kind))
	if many < 1 or units.size() >= ENTRIES:
		_say("No room for more of those." if units.size() < ENTRIES else "That is as many companies as you can lead.")
		return
	var n := 1
	var label := kind.replace("_", " ")
	while units.any(func(u: Dictionary) -> bool: return u.group == "%s %d" % [label, n]):
		n += 1
	# shooters and riders behind, foot in front, each in the first free place
	var row := 14.0 if kind in ["archer", "crossbow", "firepot", "ballista", "surgeon", "carpenter"] else (12.0 if kind in ["horse", "lancer", "drummer"] else 8.0)
	var gap := 1.9 if kind in ["horse", "lancer"] else (6.0 if kind == "ballista" else 1.3)
	var wide := (many - 1) * gap / 2.0 + 1.0
	var spot := Vector2(0, row)
	var least := 1e9
	for z in [row, row + 3.0, row + 6.0, row - 3.0]:
		for i in 13:
			var x := (i + 1) / 2 * 4.0 * (1.0 if i % 2 else -1.0)
			if absf(x) + wide > World.half or z > 28.0:
				continue
			var clash := absf(x) * 0.02 + absf(z - row) * 0.05
			for u in units:
				var half: float = (u.count - 1) * u.gap / 2.0 + 1.0
				if absf(u.z - z) < 2.0:
					clash += maxf(0.0, half + wide - absf(u.x - x))
			if clash < least:
				least = clash
				spot = Vector2(x, z)
	units.append({"type": kind, "group": "%s %d" % [label, n], "count": many, "gap": gap, "x": spot.x, "z": spot.y})
	_set_opening(units[-1].group, _usual(kind))
	_unit = units.size() - 1
	_work = -1
	_show()

func _build_work(kind: String) -> void:
	var lim: Dictionary = offer.works_limits
	var long: float = lim.fixed_lengths.get(kind, lim.bounds.length[2])
	var w := {"type": kind, "x": 0.0, "z": float(lim.bounds.z[2]), "length": long, "turn": 0.0}
	while works.any(func(o: Dictionary) -> bool: return absf(o.x - w.x) < 4.0 and absf(o.z - w.z) < 1.5) and w.x < World.half - 6.0:
		w.x += 7.0
	if works.size() >= int(lim.pieces) or _cost(w) > _left():
		_say("Not enough credits left." if works.size() < int(lim.pieces) else "That is as many works as there is time for.")
		return
	works.append(w)
	_work = works.size() - 1
	_unit = -1
	_show()

func _count(by: int) -> void:
	if _unit < 0:
		return
	var u: Dictionary = units[_unit]
	var n := clampi(u.count + mini(by, _room(u.type)), 0, 40)
	if n == u.count and by > 0:
		_say("No more of those: out of credits or at the limit.")
	u.count = n
	if n == 0:
		_remove()
	else:
		_show()

func _remove() -> void:
	if _unit >= 0:
		units.remove_at(_unit)
	elif _work >= 0:
		works.remove_at(_work)
	_unit = -1
	_work = -1
	_show()

func _rules_of(group: String) -> Array:
	return rules.filter(func(r: Dictionary) -> bool: return r.who == [group])

func _drop_rules(group: String) -> void:
	for r in rules:
		r.who = r.who.filter(func(w: String) -> bool: return w != group)
	rules = rules.filter(func(r: Dictionary) -> bool: return not r.who.is_empty())

func _set_opening(group: String, which: int) -> void:
	var form := _form_of(group)
	_drop_rules(group)
	for part: Dictionary in OPENINGS[which][1]:
		var r := part.duplicate(true)
		if r.has("side"):
			r.side = signf(r.side) * (World.half - 3.0)
		r.who = [group]
		rules.append(r)
	if form:
		_set_form(group, form)

func _opening_of(group: String) -> int:
	var mine := _rules_of(group)
	for i in OPENINGS.size():
		var want: Array = OPENINGS[i][1]
		if want.size() != mine.size():
			continue
		var same := true
		for j in want.size():
			same = same and mine[j].do == want[j].do and mine[j].get("target") == want[j].get("target") and str(mine[j].get("when", {}).keys()) == str(want[j].get("when", {}).keys())
			if want[j].has("side"):
				same = same and signf(mine[j].get("side", 0)) == signf(want[j].side)
		if same:
			return i
	return -1

func _form_of(group: String) -> String:
	for r in _rules_of(group):
		if r.get("form"):
			return r.form
	return ""

func _set_form(group: String, form: String) -> void:
	var mine := _rules_of(group)
	for r in mine:
		r.erase("form")
	if form and mine:
		mine[0].form = form

func army() -> Dictionary:
	return {"commander": general, "says": "", "expects": "", "units": units, "works": works, "rules": rules}

func _send() -> void:
	if units.is_empty():
		_say("Buy some soldiers first.")
		return
	general = _name.text.strip_edges() if _name.text.strip_edges() else "The Captain"
	var plan_units: Array = units.duplicate(true)
	# Attach solo officers (drummer, sergeant, standard) to the nearest combat company
	# within 14 m so rear-keeping and rank-swaps work without breaking camp dragging.
	var types_in := {}
	for u: Dictionary in plan_units:
		types_in.get_or_add(u.group, {})[u.type] = true
	for u: Dictionary in plan_units:
		if u.type not in ["drummer", "sergeant", "standard"] or types_in[u.group].size() > 1:
			continue
		var best_group := ""
		var least := 14.0
		for o: Dictionary in plan_units:
			if o.type in ONES or o.group == u.group:
				continue
			var d := Vector2(u.x - o.x, u.z - o.z).length()
			if d < least:
				least = d
				best_group = o.group
		if best_group:
			u.group = best_group
	var groups := plan_units.map(func(u: Dictionary) -> String: return u.group)
	var good := []
	for r: Dictionary in rules:
		var o := r.duplicate(true)
		o.who = o.who.filter(func(w: String) -> bool: return w in groups or w in Command.WINGS or w == "all" or offer.types.has(w))
		if o.who and (o.do not in ["guard", "relieve"] or o.get("target") in groups):
			good.append(o)
	_ready_btn.disabled = true
	_say("Sending your plan…")
	var plan := {"general": general, "says": "I placed every man myself.", "expects": "We win.", "army": plan_units, "works": works, "rules": good}
	game.war.seat(team, "plan", plan, func(ok: bool, data: Dictionary) -> void:
		_ready_btn.disabled = false
		if not ok:
			_say("Not accepted: " + str(data.get("error", "no connection")))
			return
		var f := FileAccess.open(KEPT, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(army()))
		done.emit(true))

# ---------------------------------------------------------------- on the field
# put everyone where the plan says and remember who belongs to which company
func _show() -> void:
	game._deploy(team, army())
	_crew.clear()
	var mine: Array = game.men.filter(func(u: Unit) -> bool: return u.team == team)
	var at := 0
	for u in units:
		_crew.append(mine.slice(at, at + int(u.count)))
		at += int(u.count)
	_refresh()

func _ground(mouse: Vector2) -> Vector3:
	var cam: Camera3D = game.cam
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

func _near(mouse: Vector2) -> bool:
	var cam: Camera3D = game.cam
	var best := 34.0
	var hit := -1
	for i in _crew.size():
		for u: Unit in _crew[i]:
			var p := cam.unproject_position(u.position + Vector3(0, 0.9, 0))
			if p.distance_to(mouse) < best and not cam.is_position_behind(u.position):
				best = p.distance_to(mouse)
				hit = i
	if hit >= 0:
		_unit = hit
		_work = -1
		return true
	var at := _ground(mouse)
	var close := 1.8
	for i in works.size():
		var w: Dictionary = works[i]
		var c := _world(w.x, w.z)
		var along := Vector3(cos(deg_to_rad(w.turn)), 0, sin(deg_to_rad(w.turn)))
		var off := at - c
		var gone := (off - along * clampf(off.dot(along), -w.length / 2.0, w.length / 2.0)) * Vector3(1, 0, 1)
		if gone.length() < close:
			close = gone.length()
			hit = i
	if hit >= 0:
		_work = hit
		_unit = -1
	return hit >= 0

func _world(x: float, z: float) -> Vector3:
	var at := Vector3(x * side(), 0, side() * (z + Land.gap()))
	at.y = World.ground(at.x, at.z)
	return at

func _unhandled_input(event: InputEvent) -> void:
	if offer.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _near(event.position):
			_grab = _ground(event.position)
			var it: Dictionary = units[_unit] if _unit >= 0 else works[_work]
			_held = Vector2(it.x, it.z)
			_refresh()
			get_viewport().set_input_as_handled()
		elif not event.pressed and _grab != Vector3.INF:
			_grab = Vector3.INF
			_show()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _grab != Vector3.INF:
		get_viewport().set_input_as_handled()
		var at := _ground(event.position)
		if at == Vector3.INF:
			return
		var it: Dictionary = units[_unit] if _unit >= 0 else works[_work]
		var was := Vector2(it.x, it.z)
		var least := 3.0 if _unit >= 0 else (-28.0 if it.type == "ladder" else float(offer.works_limits.bounds.z[0]))      # ladders go to their wall
		it.x = snappedf(clampf(_held.x + (at.x - _grab.x) * side(), -World.half, World.half), 0.1)
		it.z = snappedf(clampf(_held.y + (at.z - _grab.z) * side(), least, 28.0), 0.1)
		if _unit >= 0:
			var by := Vector3((it.x - was.x) * side(), 0, (it.z - was.y) * side())
			for u: Unit in _crew[_unit]:
				u.position += by
				u.position.y = World.ground(u.position.x, u.position.z)
				u.at = u.position
				u.old_at = u.position
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_DELETE, KEY_BACKSPACE:
				_remove()
			KEY_Q, KEY_E:
				if _work < 0:
					return
				_turn(-15.0 if event.keycode == KEY_Q else 15.0)
			KEY_ESCAPE:
				done.emit(false)
			KEY_R, KEY_SPACE, KEY_TAB:
				pass            # they mean something else in a battle
			_:
				return
		get_viewport().set_input_as_handled()

func _turn(by: float) -> void:
	works[_work].turn = wrapf(works[_work].turn + by, -90.0, 90.0)
	_show()

func _longer(by: float) -> void:
	var w: Dictionary = works[_work]
	var lim: Dictionary = offer.works_limits
	if lim.fixed_lengths.has(w.type):
		return
	var was: float = w.length
	w.length = clampf(was + by, lim.bounds.length[0], lim.bounds.length[1])
	if _left() < 0:
		w.length = was
		_say("Not enough credits left.")
	_show()

# ---------------------------------------------------------------- the screen
func _say(words: String) -> void:
	_note.text = words

func _panel(at: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", s)
	p.set_anchors_preset(at)
	add_child(p)
	return p

func plural(kind: String) -> String:
	return game.PLURAL.get(kind, kind)

static func text(words: String, size := 14, col := Lobby.INK) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func dress(b: Button) -> void:
	for look: String in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Lobby.UMBER_LIGHT, "hover": Color(0.29, 0.22, 0.14, 0.96), "pressed": Color(0.42, 0.30, 0.14), "disabled": Color(0.1, 0.09, 0.08, 0.6)}[look]
		s.border_color = Lobby.GOLD if look == "pressed" else Lobby.GOLD_DIM
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.content_margin_left = 9
		s.content_margin_right = 9
		b.add_theme_stylebox_override(look, s)
	b.add_theme_color_override("font_color", Lobby.INK)

static func button(words: String, what: Callable, wide := 0) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(wide, 30)
	b.add_theme_font_size_override("font_size", 14)
	dress(b)
	b.pressed.connect(what)
	return b

static func choice(items: Array, what: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.add_theme_font_size_override("font_size", 14)
	for i in items:
		o.add_item(str(i))
	if what.is_valid():
		o.item_selected.connect(what)
	return o

func _build() -> void:
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)

	var left := _panel(Control.PRESET_LEFT_WIDE)
	left.offset_left = 14
	left.offset_top = 14
	left.offset_bottom = -14
	left.offset_right = 254
	var col := VBoxContainer.new()
	left.add_child(col)
	col.add_child(text("YOUR CAMP", 20, Lobby.GOLD_BRIGHT))
	_purse = text("", 15)
	col.add_child(_purse)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_shop = VBoxContainer.new()
	_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_shop)

	var top := _panel(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_right = -14
	top.offset_top = 14
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	top.add_child(bar)
	_name = LineEdit.new()
	_name.text = general
	_name.max_length = 40
	_name.custom_minimum_size = Vector2(150, 30)
	_name.tooltip_text = "Your name on the field"
	bar.add_child(_name)
	var ready: Array = files.map(func(f: String) -> String: return f.get_file().get_basename().replace("_", " ").capitalize())
	var from := choice(["Start from a ready-made army"] + ready, Callable())
	from.item_selected.connect(func(i: int) -> void:
		if i > 0 and not offer.is_empty():
			var a: Dictionary = game._load_army(files[i - 1])
			if _fits(a):
				a.commander = _name.text
				_take(a)
				_say("Change anything you like.")
			else:
				_say("That army does not fit what you have.")
		from.select(0))
	bar.add_child(from)
	bar.add_child(button("Clear", func() -> void:
		if not offer.is_empty():
			_take({})))
	bar.add_child(button("Back", func() -> void: done.emit(false)))
	_ready_btn = button("READY", _send, 110)
	_ready_btn.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT)
	bar.add_child(_ready_btn)

	_card = _panel(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -14
	_card.offset_left = 120
	_card.offset_right = 120
	var rows := VBoxContainer.new()
	_card.add_child(rows)
	_note = text("", 14, Lobby.INK_MUTED)
	rows.add_child(_note)
	_title = text("", 17, Lobby.GOLD_BRIGHT)
	rows.add_child(_title)
	_company_row = HBoxContainer.new()
	_company_row.add_theme_constant_override("separation", 6)
	rows.add_child(_company_row)
	for by: int in [-5, -1, 1, 5]:
		_company_row.add_child(button("%+d" % by, _count.bind(by), 42))
	_gap_pick = choice(SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		units[_unit].gap = SPACING[i][1] + (0.5 if units[_unit].type in ["horse", "lancer"] else 0.0)
		_show())
	_gap_pick.tooltip_text = "How close they stand"
	_company_row.add_child(_gap_pick)
	_form_pick = choice(["As placed"], func(i: int) -> void: _set_form(units[_unit].group, "" if i == 0 else _form_pick.get_item_text(i).to_lower()))
	_form_pick.tooltip_text = "Formation"
	_company_row.add_child(_form_pick)
	_open_pick = choice(OPENINGS.map(func(o: Array) -> String: return o[0]) + ["As the ready-made plan says"], func(i: int) -> void:
		if i < OPENINGS.size():
			_set_opening(units[_unit].group, i)
		_refresh())
	_open_pick.tooltip_text = "What they do by themselves when the battle starts"
	_company_row.add_child(_open_pick)
	_company_row.add_child(button("Remove", _remove))
	_work_row = HBoxContainer.new()
	_work_row.add_theme_constant_override("separation", 6)
	rows.add_child(_work_row)
	_work_row.add_child(button("Shorter", func() -> void: _longer(-2.0)))
	_work_row.add_child(button("Longer", func() -> void: _longer(2.0)))
	_work_row.add_child(button("Turn left (Q)", func() -> void: _turn(-15.0)))
	_work_row.add_child(button("Turn right (E)", func() -> void: _turn(15.0)))
	_work_row.add_child(button("Remove", _remove))
	_title.visible = false
	_company_row.visible = false
	_work_row.visible = false

func _fill_shop() -> void:
	for kind: String in (offer.men if _fixed() else offer.prices):
		var b := button("", func() -> void: _hire(kind, 1 if offer.get("most_of_a_kind", {}).has(kind) or kind in ONES else 8))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = str(offer.types.get(kind, ""))
		_shop.add_child(b)
		_rows[kind] = b
	if offer.has("works_limits"):
		_shop.add_child(text("FIELD WORKS", 14, Lobby.GOLD_BRIGHT))
		for kind: String in offer.works_price_per_metre:
			var each: bool = offer.works_limits.fixed_lengths.has(kind)
			var b := button("%s   %d%s" % [kind.capitalize(), int(offer.works_price_per_metre[kind]), "" if each else " a metre"], _build_work.bind(kind))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.tooltip_text = str(offer.works[kind])
			_shop.add_child(b)
	for f: String in offer.forms:
		_form_pick.add_item(f.capitalize())
		_form_pick.set_item_tooltip(_form_pick.item_count - 1, str(offer.forms[f]))

func _refresh() -> void:
	_purse.text = "%d men" % _have() if _fixed() else "%d credits left · %d men" % [_left(), _have()]
	for kind: String in _rows:
		var n := _have(kind)
		var label := plural(kind).capitalize()
		_rows[kind].text = "%s   %d left" % [label, _room(kind)] if _fixed() else "%s   %d%s" % [label, _price(kind), "   (%d)" % n if n else ""]
		_rows[kind].disabled = _room(kind) < 1
	_title.visible = _unit >= 0 or _work >= 0
	_company_row.visible = _unit >= 0
	_work_row.visible = _work >= 0
	if _unit >= 0:
		var u: Dictionary = units[_unit]
		_title.text = "%d %s%s" % [u.count, plural(u.type) if u.count > 1 else u.type.replace("_", " "), "" if _fixed() else " · %d credits" % (u.count * _price(u.type))]
		var opening := _opening_of(u.group)
		_open_pick.select(opening if opening >= 0 else OPENINGS.size())
		_gap_pick.select(0 if u.gap < 1.2 else (1 if u.gap < 2.0 else 2))
		var form := _form_of(u.group)
		_form_pick.select(0)
		for i in _form_pick.item_count:
			if form and _form_pick.get_item_text(i).to_lower() == form:
				_form_pick.select(i)
	elif _work >= 0:
		_title.text = "%s · %d m · %d credits" % [works[_work].type.capitalize(), int(works[_work].length), _cost(works[_work])]
	# the card grows upward from the bottom, and shrinks again
	_card.reset_size()

func _process(_delta: float) -> void:
	_over.queue_redraw()

func _draw_over() -> void:
	var cam: Camera3D = game.cam
	if cam == null or offer.is_empty():
		return
	# as far forward as men may start
	var was := Vector2.INF
	for i in 25:
		var at := _world(lerpf(-World.half, World.half, i / 24.0), 2.2)
		var p := cam.unproject_position(at) if not cam.is_position_behind(at) else Vector2.INF
		if p != Vector2.INF and was != Vector2.INF and i % 2:
			_over.draw_line(was, p, Color(Lobby.GOLD, 0.7), 2.0)
		was = p
	for i in units.size():
		var mid := Vector3.ZERO
		for u: Unit in _crew[i]:
			mid += u.position / _crew[i].size()
			if i == _unit and not cam.is_position_behind(u.position):
				_over.draw_circle(cam.unproject_position(u.position), 5.0, Color(Lobby.GOLD_BRIGHT, 0.9), false, 2.0)
		if not cam.is_position_behind(mid):
			_tag(cam.unproject_position(mid + Vector3(0, 2.9, 0)), "%d %s" % [units[i].count, plural(units[i].type) if units[i].count > 1 else units[i].type.replace("_", " ")], i == _unit)
	for i in works.size():
		var w: Dictionary = works[i]
		var mid := _world(w.x, w.z)
		if not cam.is_position_behind(mid):
			_tag(cam.unproject_position(mid + Vector3(0, 1.8, 0)), w.type, i == _work)

func _tag(p: Vector2, words: String, bright: bool) -> void:
	var size := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	_over.draw_rect(Rect2(p - Vector2(size.x / 2.0 + 6, 12), Vector2(size.x + 12, 20)), Color(0.06, 0.05, 0.04, 0.85 if bright else 0.55))
	_over.draw_string(_font, p + Vector2(-size.x / 2.0, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Lobby.GOLD_BRIGHT if bright else Lobby.INK)
