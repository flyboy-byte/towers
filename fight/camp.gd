class_name Camp
extends CanvasLayer
# Where a player at this computer buys an army and puts it on the real field with the
# mouse. The war room keeps the prices and limits and has the last word on the plan.

signal done(ready: bool)

const KEPT := "user://camp.json"          # the last army, for next time
const ENTRIES := 96                       # matches fightroom.MOST_ENTRIES
const MAX_UNDO := 30
const ONES := ["ballista", "standard", "drummer", "sergeant", "surgeon", "carpenter"]
const OFFICERS := ["drummer", "sergeant", "standard"]
const RIDERS := ["horse", "lancer", "knight"]

# what a company does by itself; the player can still order it about later
const OPENINGS := [
	["Hold, attack when enemy is close", [{"do": "hold"}, {"do": "charge", "when": {"enemy_within": 12}}]],
	["Hold ground here", [{"do": "hold", "stand": true}]],
	["March forward", [{"do": "advance"}]],
	["Attack at once", [{"do": "charge"}]],
	["Shoot and keep away", [{"do": "skirmish"}]],
	["Hold, attack when enemy wavers", [{"do": "hold"}, {"do": "charge", "when": {"enemy_wavering": true}}]],
	["Flank left, then hit archers", [{"do": "move", "side": -1, "ahead": 4}, {"do": "charge", "target": "archer", "when": {"arrived": true}}]],
	["Flank right, then hit archers", [{"do": "move", "side": 1, "ahead": 4}, {"do": "charge", "target": "archer", "when": {"arrived": true}}]],
	["Wait here, then their captain decides", [{"do": "hold"}]],
]
const WAIT := 8            # the last of them: a place and no promise

const FORM_LABELS := {
	"line": "Line",
	"wall": "Shield wall",
	"loose": "Spread out",
	"wedge": "Wedge",
	"ring": "Ring",
	"column": "Column",
	"roof": "Shield roof",
	"hedge": "Spear hedge",
	"checker": "Checkerboard",
}
const SHAPE_GAPS := {"line": 1.2, "wall": 1.0, "hedge": 0.95, "loose": 2.5, "ring": 1.2, "wedge": 1.2}

const PRESETS := [
	["shield_wall", "Shield wall + bows"],
	["hammer", "Hammer & anvil"],
	["arrows", "Arrow storm"],
	["charge", "Attack & crush"],
]

var game                       # fight.gd
var team := 0
var files: Array = []
var offer := {}                # the shop, as the war room gives it
var units: Array = []
var works: Array = []
var rules: Array = []          # {"who": [group], ...}
var general := "The Captain"

var _sel_units: Array[int] = []
var _sel_work := -1
var _hov_unit := -1
var _hov_work := -1
var _crew: Array = []          # the men of each entry
var _tag_rects: Array = []     # [index, Rect2] for unit tags
var _work_rects: Array = []    # [index, Rect2] for work tags
var plan_board: PlanBoard
var _r_press := Vector2.INF
var _undo: Array = []          # snapshots of {units, works, rules}

var _drag_mode := ""           # "", "move", "move_work", "pan", "box", "line"
var _grab := Vector3.INF       # where on the ground drag started
var _held := {}                # unit index -> starting Vector2(x, z)
var _held_work := Vector2.ZERO
var _drag_delta := Vector2.ZERO
var _box_start := Vector2.ZERO
var _box_cur := Vector2.ZERO
var _line_start := Vector3.INF
var _line_cur := Vector3.INF
var _press_pos := Vector2.ZERO
var _click_unit := -1
var _click_was_sel := false
var _buying := ""              # a troop being dragged from the shop onto the field

var _note: Label
var _over: Control
var _name: LineEdit
var _ready_btn: Button
var _font := ThemeDB.fallback_font

func side() -> float:
	return -1.0 if team == 0 else 1.0

func _primary() -> int:
	return _sel_units[0] if _sel_units.size() == 1 else -1

var screen := CampScreen.new(self)
var marks := CampMarks.new(self)
var sight := CampSight.new(self)
var ready_made := CampReadyMade.new(self)

func _ready() -> void:
	layer = 5
	WorksView.hide_teams[team] = false
	screen._build()
	plan_board = PlanBoard.new(self)
	add_child(plan_board)
	add_child(plan_board.wheel)
	_note.text = "Opening the shop…"
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.lock_left_drag = true
	cam.lock_right_drag = true
	cam.pan_keys = true
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.78
	cam.dist = 44.0
	# in the middle of what the shop leaves open, not half behind it
	var metre := get_viewport().get_visible_rect().size.y / (2.0 * cam.dist * tan(deg_to_rad(cam.fov / 2.0)))
	var stand := Vector3(-side() * CampScreen.SHOP_WIDE / 2.0 / maxf(metre, 1.0), 0, side() * (Land.gap() + 11.0))
	stand.y = World.ground(stand.x, stand.z)
	cam.want = stand
	cam.focus = stand
	game.war.seat(team, "briefing", null, func(ok: bool, data: Dictionary) -> void:
		if not ok:
			_note.text = "The war room does not answer: " + str(data.get("error", "no connection"))
			return
		offer = data.your_army
		offer.types = data.types
		offer.forms = data.forms
		screen._fill_shop()
		var kept = JSON.parse_string(FileAccess.get_file_as_string(KEPT)) if FileAccess.file_exists(KEPT) else null
		if WhatIf.on:       # as it stood in the battle just fought
			_take(WhatIf.opening(team))
			WhatIf.showing(team, army())
		elif typeof(data.get("your_plan")) == TYPE_DICTIONARY:
			_take(data.your_plan)
		elif typeof(kept) == TYPE_DICTIONARY and _fits(kept):
			_take(kept)
			_say_who_waits.call_deferred()
		elif _fixed():
			_everyone()
		else:
			_take({})
		if WhatIf.on:
			var whose_army := "Your army" if WhatIf.kept.player == team else "Their army"
			if WhatIf.last.has(team):
				_note.text = "Your last try. Build on it, or press Original to start over. Same field, same enemy."
			else:
				_note.text = "%s as it stood. Change one thing, then READY: the field and the enemy are the same." % whose_army
			return
		_note.text = ("Tap a troop to buy it, or drag it sideways onto the field." if Look.touch() else "Drag a troop from the left onto the field (Shift: block of 40), or pick a ready-made formation above.") if units.is_empty() else ("Your last army is back. Drag to move, hold then drag to draw a line." if Look.touch() else "Your last army is back. Drag a company to move it, right-drag to set its line and angle.")
		var met: Dictionary = Meetings.with(game, 1 - team) if Meetings.latest != "" and Meetings.latest == Meetings._key(game, 1 - team) else {}
		if not met.is_empty():      # he has just fought this one: no secret who it is, and this is the time to think of it
			_note.text = "%s again. %s\n%s" % [game.armies[1 - team].name, Meetings.words(met, false), _note.text])

func _exit_tree() -> void:
	if game and game.cam:
		game.cam.lock_left_drag = false
		game.cam.lock_right_drag = false
		game.cam.pan_keys = false
		game.cam.lock_turn_keys = false
	if game and game is Fight:
		game.evening._sync_secret_visibility()

func _reset_view() -> void:
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.78
	cam.dist = 44.0
	# in the middle of what the shop leaves open, not half behind it
	var metre := get_viewport().get_visible_rect().size.y / (2.0 * cam.dist * tan(deg_to_rad(cam.fov / 2.0)))
	var stand := Vector3(-side() * CampScreen.SHOP_WIDE / 2.0 / maxf(metre, 1.0), 0, side() * (Land.gap() + 11.0))
	stand.y = World.ground(stand.x, stand.z)
	cam.want = stand
	cam.focus = stand

# ---------------------------------------------------------------- undo
func _snap() -> void:
	_undo.append({
		"units": units.duplicate(true),
		"works": works.duplicate(true),
		"rules": rules.duplicate(true),
	})
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()

func _do_undo() -> void:
	if _undo.is_empty():
		return
	var st: Dictionary = _undo.pop_back()
	units = st.units
	works = st.works
	rules = st.rules
	_sel_units.clear()
	_sel_work = -1
	_drag_mode = ""
	_show()
	_say("Undone.")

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

func _budget() -> int:
	return int(offer.get("credits_for_works", 0) if _fixed() else offer.credits)

func _cost(w: Dictionary) -> int:
	var each: bool = offer.works_limits.fixed_lengths.has(w.type)
	return ceili(float(offer.works_price_per_metre[w.type]) * (1.0 if each else float(w.length)))

# on a keep, engines and works have a pot of their own
func _build_left() -> int:
	if not offer.has("build_credits"):
		return _left()
	var left := int(offer.build_credits)
	for w in works:
		left -= _cost(w)
	return left

func _left() -> int:
	var spent := 0
	if not offer.has("build_credits"):
		for w in works:
			spent += _cost(w)
	for u in units:
		spent += _price(u.type) * int(u.count)
	return _budget() - spent

# how many more of a kind he may still have
func _room(kind: String) -> int:
	if _fixed():
		return int(offer.men.get(kind, 0)) - _have(kind)
	var n := mini(int(offer.men_max) - _have(), int(_left() / float(maxi(1, _price(kind)))))
	if offer.most_of_a_kind.has(kind):
		n = mini(n, int(offer.most_of_a_kind[kind]) - _have(kind))
	return maxi(0, n)

func _batch_size(kind: String) -> int:
	if kind in ONES or (not _fixed() and offer.get("most_of_a_kind", {}).has(kind)):
		return 1
	if kind in RIDERS:
		return 6
	return 10

func _fits(army_data: Dictionary) -> bool:
	if typeof(army_data.get("units")) != TYPE_ARRAY or army_data.units.size() > ENTRIES:
		return false
	if offer.has("works_limits") and not army_data.get("works", []).all(func(w: Dictionary) -> bool: return offer.works_price_per_metre.has(w.get("type"))):
		return false
	var was := [units, works]
	units = army_data.units
	works = army_data.get("works", [])
	var fine: bool = units.all(func(u: Dictionary) -> bool: return offer.types.has(u.get("type"))) and (works.is_empty() or offer.has("works_limits"))
	if fine:
		fine = _left() >= 0 and _build_left() >= 0
		for u in units:
			fine = fine and (_have(u.type) <= int(offer.men.get(u.type, 0)) if _fixed() else _have(u.type) <= int(offer.most_of_a_kind.get(u.type, offer.men_max)))
		if not _fixed():
			fine = fine and _have() <= int(offer.men_max)
	units = was[0]
	works = was[1]
	return fine

func _take(army_data: Dictionary) -> void:
	var copy: Dictionary = army_data.duplicate(true)
	units = copy.get("units", [])
	works = copy.get("works", [])
	rules = []
	for u in units:
		u.count = clampi(int(u.get("count", 1)), 1, 40)
		u.group = str(u.get("group", u.type)).to_lower().left(16).strip_edges()
		for key: String in ["x", "z", "gap"]:
			u[key] = float(u.get(key, {"x": 0.0, "z": 9.0, "gap": 1.3}[key]))
		if u.has("turn") and u.turn != null:
			var t := clampf(float(u.turn), -180.0, 180.0)
			if absf(t) > 0.01:
				u.turn = t
			else:
				u.erase("turn")
	for w in works:
		var def_len := 4.0
		if offer.has("works_limits"):
			def_len = float(offer.works_limits.fixed_lengths.get(w.type, offer.works_limits.bounds.length[2]))
		w.x = float(w.get("x", 0.0))
		w.z = float(w.get("z", 6.0))
		w.length = float(w.get("length", def_len))
		w.turn = clampf(float(w.get("turn", 0.0)), -90.0, 90.0)
	for r: Dictionary in copy.get("rules", []) if copy.get("rules") else []:
		r.who = r.who if typeof(r.who) == TYPE_ARRAY else [r.who]
		rules.append(r)
	for u in units:
		if not rules.any(func(r: Dictionary) -> bool: return u.group in r.who or "all" in r.who or u.type in r.who):
			_set_opening(u.group, _usual(u.type))
	if copy.get("commander"):
		general = str(copy.commander)
		_name.text = general
	_sel_units.clear()
	_sel_work = -1
	_drag_mode = ""
	_show()

func _everyone() -> void:
	_take({})
	for kind: String in offer.men:
		while _room(kind) > 0 and units.size() < ENTRIES:
			_hire(kind, mini(20, _room(kind)), false)

func _usual(kind: String) -> int:
	if kind in ["archer", "crossbow", "javelin", "firepot"]:
		return 4
	if kind in ["ballista", "standard", "drummer", "sergeant", "surgeon", "carpenter"]:
		return WAIT
	return 7 if kind in RIDERS else 0

# every part of the company this one belongs to
func _same(idx: int) -> Array:
	return range(units.size()).filter(func(i: int) -> bool: return units[i].group == units[idx].group)

func _one_group(sel: Array) -> bool:
	return sel.all(func(i: int) -> bool: return units[i].group == units[sel[0]].group)

var _joining := -1      # the company that is to join whichever he clicks next
func _join_selected() -> void:
	if _sel_units.is_empty():
		return
	if _one_group(_sel_units):
		if _same(_sel_units[0]).size() > 1:      # one company of several parts: apart again
			_snap()
			var parts := _same(_sel_units[0])
			for i in parts.slice(1):
				var old: String = units[i].group
				var form := _form_of(old)
				units[i].group = _new_group_name(units[i].type)
				_set_opening(units[i].group, _usual(units[i].type))
				if form:
					_set_form(units[i].group, form)
			_sel_units.assign([parts[0]])
			_show()
			_say("Apart again: %d companies." % parts.size())
		else:
			_joining = _sel_units[0]
			screen._refresh()
			_say("Now click the company they should join.")
		return
	_snap()
	var big: int = _sel_units[0]
	for i in _sel_units:
		if int(units[i].count) > int(units[big].count):
			big = i
	var into: String = units[big].group
	for i in _sel_units:
		if units[i].group != into:
			_drop_rules(units[i].group)
			for part in _same(i):
				units[part].group = into
	_sel_units.assign(_same(big))
	_show()
	_say("One company now, and they take orders together. Undo or Split up parts them.")

func _new_group_name(kind: String) -> String:
	var label := kind.replace("_", " ").left(12).strip_edges()
	var n := 1
	while units.any(func(u: Dictionary) -> bool: return u.group == ("%s %d" % [label, n]).left(16)):
		n += 1
	return ("%s %d" % [label, n]).left(16)

func _default_row(kind: String) -> float:
	if kind in ["archer", "crossbow", "firepot", "ballista", "surgeon", "carpenter"]:
		return 15.0
	if kind in RIDERS or kind == "drummer":
		return 11.5
	return 7.5

func _default_gap(kind: String) -> float:
	if kind in RIDERS:
		return 1.9
	if kind == "ballista":
		return 5.0
	return 1.25

func _free_spot(many: int, gap: float, row: float, preferred_x := 0.0) -> Vector2:
	var wide := (many - 1) * gap / 2.0 + 1.0
	var spot := Vector2(preferred_x, row)
	var least := 1e9
	for z in [row, row + 3.5, row + 7.0, maxf(4.0, row - 3.0), row + 10.5]:
		if z > 27.0:
			continue
		for i in 19:
			var x := preferred_x if i == 0 else clampf(preferred_x + ((i + 1) / 2) * 3.5 * (1.0 if i % 2 else -1.0), -World.half + wide, World.half - wide)
			if absf(x) + wide > World.half:
				continue
			var clash := absf(x - preferred_x) * 0.03 + absf(z - row) * 0.06
			for u in units:
				var half: float = (u.count - 1) * u.gap / 2.0 + 1.0
				if absf(u.z - z) < 2.2:
					clash += maxf(0.0, half + wide - absf(u.x - x)) * 2.0
			if clash < least:
				least = clash
				spot = Vector2(snappedf(x, 0.5), snappedf(z, 0.5))
	return spot

# a click buys one company, Shift a full block of forty
func _block(kind: String) -> int:
	return 40 if Input.is_key_pressed(KEY_SHIFT) and _batch_size(kind) > 1 else _batch_size(kind)

# where on his own ground the mouse points, or INF off the field or over the shop
func _drop_spot() -> Vector2:
	var mouse := get_viewport().get_mouse_position()
	var at := sight._ground(mouse)
	if mouse.x < CampScreen.SHOP_WIDE + 4.0 or at == Vector3.INF:
		return Vector2.INF
	return Vector2(snappedf(clampf(at.x * side(), -World.half, World.half), 0.5), snappedf(clampf(at.z * side() - Land.gap(), 3.0, 28.0), 0.5))

func _hire(kind: String, many: int, record := true, where := Vector2.INF) -> void:
	many = mini(many, _room(kind))
	if many < 1 or units.size() >= ENTRIES:
		_say("Out of credits or at the limit." if units.size() < ENTRIES else "That is the maximum of %d companies." % ENTRIES)
		return
	if record:
		_snap()
	var gap := _default_gap(kind)
	var spot := where if where != Vector2.INF else _free_spot(many, gap, _default_row(kind))
	var g := _new_group_name(kind)
	units.append({"type": kind, "group": g, "count": many, "gap": gap, "x": spot.x, "z": spot.y})
	_set_opening(g, _usual(kind))
	_sel_units = [units.size() - 1]
	_sel_work = -1
	_show()
	_say("Added %d %s. Drag it to move, or drag open ground to draw its line." % [many, plural(kind) if many > 1 else kind.replace("_", " ")])

func _copy_selected() -> void:
	if _sel_work >= 0 and _sel_units.is_empty():
		_copy_work()
		return
	if _sel_units.is_empty():
		return
	_snap()
	var added: Array[int] = []
	for idx in _sel_units:
		if units.size() >= ENTRIES:
			_say("Reached %d companies." % ENTRIES)
			break
		var src: Dictionary = units[idx]
		var room := _room(src.type)
		if room < 1:
			continue
		var count := mini(int(src.count), room)
		var g := _new_group_name(src.type)
		var spot := _free_spot(count, float(src.gap), float(src.z), float(src.x) + 4.0)
		var u := {"type": src.type, "group": g, "count": count, "gap": float(src.gap), "x": spot.x, "z": spot.y}
		if src.has("turn") and absf(float(src.turn)) > 0.01:
			u.turn = float(src.turn)
		units.append(u)
		var op := _opening_of(src.group)
		_set_opening(g, op if op >= 0 else _usual(src.type))
		var fm := _form_of(src.group)
		if fm:
			_set_form(g, fm)
		added.append(units.size() - 1)
	if added.is_empty():
		_undo.pop_back()
		_say("Not enough credits or cap left to copy.")
		return
	_sel_units = added
	_sel_work = -1
	_show()
	_say("Copied %d %s." % [added.size(), "company" if added.size() == 1 else "companies"])

func _copy_work() -> void:
	if _sel_work < 0 or not offer.has("works_limits"):
		return
	var src: Dictionary = works[_sel_work]
	var lim: Dictionary = offer.works_limits
	var w := src.duplicate(true)
	w.x = snappedf(clampf(float(src.x) + 4.0, -World.half + 1.0, World.half - 1.0), 0.25)
	while works.any(func(o: Dictionary) -> bool: return absf(o.x - w.x) < 2.5 and absf(o.z - w.z) < 1.2) and w.x < World.half - 4.0:
		w.x += 4.0
	if works.size() >= int(lim.pieces) or _cost(w) > _build_left():
		_say("Not enough credits left." if works.size() < int(lim.pieces) else "That is the maximum of %d field works." % int(lim.pieces))
		return
	_snap()
	works.append(w)
	_sel_work = works.size() - 1
	_sel_units.clear()
	_show()
	_say("Copied %s. Drag to move, Q/E to turn." % w.type.capitalize())

func _build_work(kind: String) -> void:
	var lim: Dictionary = offer.works_limits
	var long: float = lim.fixed_lengths.get(kind, lim.bounds.length[2])
	var w := {"type": kind, "x": 0.0, "z": float(lim.bounds.z[2]), "length": long, "turn": 0.0}
	while works.any(func(o: Dictionary) -> bool: return absf(o.x - w.x) < 4.0 and absf(o.z - w.z) < 1.5) and w.x < World.half - 6.0:
		w.x += 7.0
	if works.size() >= int(lim.pieces) or _cost(w) > _build_left():
		_say("Not enough credits left." if works.size() < int(lim.pieces) else "That is the maximum of %d field works." % int(lim.pieces))
		return
	_snap()
	works.append(w)
	_sel_work = works.size() - 1
	_sel_units.clear()
	_show()
	_say("Placed %s. Drag to move, Q/E to turn." % kind.capitalize())

func _count(by: int) -> void:
	var p := _primary()
	if p < 0:
		return
	var u: Dictionary = units[p]
	var n := clampi(int(u.count) + mini(by, _room(u.type)), 0, 40)
	if n == int(u.count) and by > 0:
		_say("No more of those: out of credits or at the limit (40 per company).")
		return
	_snap()
	u.count = n
	if n == 0:
		_remove_no_snap()
	else:
		_show()

func _remove() -> void:
	if _sel_units.is_empty() and _sel_work < 0:
		return
	_snap()
	_remove_no_snap()

func _remove_no_snap() -> void:
	if not _sel_units.is_empty():
		var sorted := _sel_units.duplicate()
		sorted.sort()
		sorted.reverse()
		for idx in sorted:
			var group: String = units[idx].group
			units.remove_at(idx)
			# an officer sent in with a company shares its group, and its orders stay
			if not units.any(func(u: Dictionary) -> bool: return u.group == group):
				_drop_rules(group)
	elif _sel_work >= 0:
		works.remove_at(_sel_work)
	_sel_units.clear()
	_sel_work = -1
	_show()

func _line_up_selected() -> void:
	if _sel_units.size() < 2:
		return
	_snap()
	var sum := Vector2.ZERO
	for idx in _sel_units:
		sum += Vector2(units[idx].x, units[idx].z)
	var center := sum / _sel_units.size()
	var sorted := _sel_units.duplicate()
	sorted.sort_custom(func(a: int, b: int) -> bool: return units[a].x < units[b].x)
	var widths: Array[float] = []
	var total := 0.0
	for idx in sorted:
		var u: Dictionary = units[idx]
		var w: float = maxf(2.0, (int(u.count) - 1) * float(u.gap) + 1.4)
		widths.append(w)
		total += w
	total += 1.6 * (sorted.size() - 1)
	var x := center.x - total / 2.0
	var z := snappedf(clampf(center.y, 4.0, 27.0), 0.5)
	for i in sorted.size():
		var u: Dictionary = units[sorted[i]]
		var w := widths[i]
		u.x = snappedf(clampf(x + w / 2.0, -World.half + 1.0, World.half - 1.0), 0.5)
		u.z = z
		x += w + 1.6
	_show()
	_say("Lined up %d companies." % sorted.size())

# ---------------------------------------------------------------- ready-made scaled formations

# ---------------------------------------------------------------- rules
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

# an army from before says "hold" without saying whether it is a promise
func _say_who_waits() -> void:
	var fighting := {}
	for u: Dictionary in units:
		if u.type not in ONES and _opening_of(u.group) == WAIT:
			fighting[u.group] = true
	if fighting:
		_say("%s: wait here, then the captain decides. To keep them there, choose “Hold ground here”." % ", ".join(fighting.keys().slice(0, 3).map(plan_board._nice) + (["and %d more" % (fighting.size() - 3)] if fighting.size() > 3 else [])))

func _opening_of(group: String) -> int:
	var mine := _rules_of(group)
	for i in OPENINGS.size():
		var want: Array = OPENINGS[i][1]
		if want.size() != mine.size():
			continue
		var same := true
		for j in want.size():
			same = same and mine[j].do == want[j].do and (mine[j].get("stand") == true) == want[j].get("stand", false) and mine[j].get("target") == want[j].get("target") and str(mine[j].get("when", {}).keys()) == str(want[j].get("when", {}).keys())
			if want[j].has("side"):
				same = same and signf(mine[j].get("side", 0)) == signf(want[j].side)
		if same:
			return i
	return -1

func _form_of(group: String) -> String:
	for r in _rules_of(group):
		if r.get("form") and PlanBoard.at_start(r):      # later steps of the plan have shapes of their own
			return r.form
	return ""

func _set_form(group: String, form: String) -> void:
	var mine := _rules_of(group).filter(PlanBoard.at_start)
	for r in mine:
		r.erase("form")
	if form and mine.is_empty():
		mine = [{"who": [group], "do": "hold", "when": {}}]
		rules.append(mine[0])
	if form:
		mine[0].form = form

func _nearest_combat_for_officer(idx: int) -> int:
	var o: Dictionary = units[idx]
	if o.type not in OFFICERS:
		return -1
	var best := -1
	var least := 14.0
	for i in units.size():
		if i == idx or units[i].type in ONES:
			continue
		var d := Vector2(o.x - units[i].x, o.z - units[i].z).length()
		if d < least:
			least = d
			best = i
	return best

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
		if u.type not in OFFICERS or types_in[u.group].size() > 1:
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
		if good.size() >= ENTRIES:
			break
		var o := r.duplicate(true)
		o.who = o.who.filter(func(w: String) -> bool: return w in groups or w in Command.WINGS or w == "all" or offer.types.has(w))
		if o.who and (o.do not in ["guard", "relieve", "join"] or o.get("target") in groups):
			good.append(o)
	_ready_btn.disabled = true
	_say("Sending your plan…")
	var plan := {"general": general, "says": "I placed every man myself.", "expects": "We win.", "army": plan_units, "works": works, "rules": good}
	var said := claim(plan_units)
	if not said.is_empty():
		plan.expects = CLAIMS[foretold] + "."
		plan["predict"] = said
	game.war.seat(team, "plan", plan, func(ok: bool, data: Dictionary) -> void:
		_ready_btn.disabled = false
		if not ok:
			_say("Not accepted: " + str(data.get("error", "no connection")))
			return
		var f := FileAccess.open(KEPT, FileAccess.WRITE) if not WhatIf.on else null
		if f:
			f.store_string(JSON.stringify(army()))
		done.emit(true))

# What a player can foretell before the battle; the chronicle says afterwards whether it came true (Duel._eval_prediction).
const CLAIMS := ["Foretell nothing", "They break first", "We win within 2 minutes", "We lose under a third", "They lose over half", "My main line stands a minute", "We take one of theirs in the flank"]
static var foretold := 0      # kept from one battle to the next

func claim(army_units: Array) -> Dictionary:
	match foretold:
		1: return {"kind": "first_break", "side": "enemy"}
		2: return {"kind": "win_by", "within": 120}
		3: return {"kind": "losses_under", "pct": 33}
		4: return {"kind": "enemy_casualties", "pct": 50}
		5:
			var sizes := {}
			for u: Dictionary in army_units:
				sizes[u.group] = sizes.get(u.group, 0) + int(u.count)
			var main := ""
			for g: String in sizes:
				if main == "" or sizes[g] > sizes[main]:
					main = g
			return {"kind": "hold_line", "group": main, "seconds": 60}
		6: return {"kind": "flank", "within": 90}
	return {}

# ---------------------------------------------------------------- on the field
func _show() -> void:
	WorksView.hide_teams[team] = false
	var zone := Siege.zone(team)
	for u in units:
		u.z = clampf(float(u.z), zone.lo, zone.hi)
		u.x = clampf(float(u.x), -zone.half, zone.half)
	game._deploy(team, army())
	if game.works_view:
		game.works_view.sync()
	_crew.clear()
	var mine: Array = game.men.filter(func(u: Unit) -> bool: return u.team == team)
	var at := 0
	for u in units:
		_crew.append(mine.slice(at, at + int(u.count)))
		at += int(u.count)
	_preview_forms()
	_sel_units = _sel_units.filter(func(i: int) -> bool: return i >= 0 and i < units.size())
	if _sel_work >= works.size():
		_sel_work = -1
	screen._refresh()

func _sync_works_live() -> void:
	WorksView.hide_teams[team] = false
	Works.clear(team)
	for w in works:
		Works.add(w, team)
	if game.works_view:
		game.works_view.sync()

func _preview_forms() -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		if u.type in ONES or i >= _crew.size():
			continue
		var fm := _form_of(u.group)
		if fm == "" or fm not in Form.NAMES:
			continue
		var spots := sight._shape_slots(u, fm)
		var turn_rad := deg_to_rad(float(u.get("turn", 0.0)))
		var front := Command.facing(team, turn_rad)
		var pivot := sight._world(float(u.x), float(u.z))
		for m in mini(spots.size(), _crew[i].size()):
			var wp: Vector3 = spots[m]
			var unit: Unit = _crew[i][m]
			unit.position = wp
			if fm == "ring":
				var out_dir := Vector3(wp.x - pivot.x, 0.0, wp.z - pivot.z)
				if out_dir.length_squared() > 0.01:
					unit.rotation.y = atan2(out_dir.x, out_dir.z)
			else:
				unit.rotation.y = atan2(front.x, front.z)
			unit.facing = unit.rotation.y

func _apply_shape(shape_name: String) -> void:
	var p := _primary()
	if p < 0:
		return
	var u: Dictionary = units[p]
	if u.type in ONES:
		return
	_snap()
	_set_form(u.group, shape_name)
	var base_gap := float(SHAPE_GAPS.get(shape_name, 1.2))
	if u.type in RIDERS:
		base_gap = maxf(base_gap * 1.6, 1.9)
	u.gap = snappedf(clampf(base_gap, 0.9, 6.0), 0.05)
	_show()
	_say("%s set (%s).%s" % [str(FORM_LABELS.get(shape_name, shape_name)), "battle starts in this shape" if shape_name in ["ring", "wedge", "hedge"] else "ready", ""])

func _turn_units(by: float) -> void:
	if _sel_units.is_empty():
		return
	_snap()
	for idx in _sel_units:
		var t := wrapf(float(units[idx].get("turn", 0.0)) + by, -180.0, 180.0)
		if absf(t) < 0.5:
			units[idx].erase("turn")
		else:
			units[idx].turn = snappedf(t, 1.0)
	_show()
	var p := _primary()
	if p >= 0:
		var ang := roundi(float(units[p].get("turn", 0.0)))
		_say("Facing %d°." % ang if ang != 0 else "Facing the enemy straight on.")

func _pinning() -> bool:
	return game.cam.pinned(get_viewport().get_mouse_position())

func _call_off() -> void:
	var restore := _drag_mode in ["line", "move_work"]
	if _drag_mode == "move_work" and _sel_work >= 0 and _sel_work < works.size():
		works[_sel_work].x = _held_work.x
		works[_sel_work].z = _held_work.y
	_drag_mode = ""
	_drag_delta = Vector2.ZERO
	_line_start = Vector3.INF
	_line_cur = Vector3.INF
	_click_unit = -1
	game.cam.unpin()
	if restore:
		_show.call_deferred()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if _drag_mode != "":
			_call_off()

# a drag finishes even over the shop: the GUI would otherwise eat the release
func _input(event: InputEvent) -> void:
	if offer.is_empty() or _drag_mode == "":
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_unhandled_input(event)
		if get_viewport().is_input_handled():
			return
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if offer.is_empty():
		return
	if event is InputEventMouseMotion:
		if _drag_mode == "move":
			if _press_pos.distance_to(event.position) >= 8.0:      # as pan: less is a click
				var at := sight._ground(event.position)
				if at != Vector3.INF:
					_drag_delta = sight._clamp_block_delta(Vector2((at.x - _grab.x) * side(), (at.z - _grab.z) * side()))
			get_viewport().set_input_as_handled()
		elif _drag_mode == "move_work" and _sel_work >= 0:
			var at := sight._ground(event.position) if _press_pos.distance_to(event.position) >= 8.0 else Vector3.INF
			if at != Vector3.INF:
				var w: Dictionary = works[_sel_work]
				var least := -28.0 if w.type == "ladder" else float(offer.works_limits.bounds.z[0])
				var nx := snappedf(clampf(_held_work.x + (at.x - _grab.x) * side(), -World.half, World.half), 0.25)
				var nz := snappedf(clampf(_held_work.y + (at.z - _grab.z) * side(), least, 28.0), 0.25)
				var joined := sight._join_ends(_sel_work, nx, nz)
				nx = clampf(joined.x, -World.half, World.half)
				nz = clampf(joined.y, least, 28.0)
				if nx != float(w.x) or nz != float(w.z):
					w.x = nx
					w.z = nz
					_sync_works_live()
			get_viewport().set_input_as_handled()
		elif _drag_mode == "pan":
			_box_cur = event.position
			if _box_start.distance_to(_box_cur) >= 8.0:
				game.cam.slide(event.relative, event.position)
			get_viewport().set_input_as_handled()
		elif _drag_mode == "box":
			_box_cur = event.position
			get_viewport().set_input_as_handled()
		elif _drag_mode == "line":
			if _pinning():
				get_viewport().set_input_as_handled()
			else:
				var at := sight._ground(event.position)
				if at != Vector3.INF:
					_line_cur = at
					sight._apply_line_preview(sight._line_preview())
				get_viewport().set_input_as_handled()
		else:
			_hov_unit = sight._hit_unit(event.position)
			_hov_work = -1 if _hov_unit >= 0 else sight._hit_work(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.alt_pressed:
				return # camera orbit
			if event.pressed:
				_press_pos = event.position
				var hu := sight._hit_unit(event.position)
				if hu >= 0:
					_click_unit = hu
					_click_was_sel = hu in _sel_units
					if event.shift_pressed:
						if hu in _sel_units:
							_sel_units.erase(hu)
						else:
							_sel_units.append(hu)
					elif _joining >= 0 and _joining < units.size() and units[_joining].group != units[hu].group:
						_sel_units.assign(_same(_joining) + _same(hu))
						_join_selected()
						_joining = -1
						_click_unit = -1
						get_viewport().set_input_as_handled()
						return
					elif not _click_was_sel:
						_sel_units.assign(_same(hu))
					_joining = -1
					_sel_work = -1
					_drag_mode = "move"
					_grab = sight._ground(event.position)
					_drag_delta = Vector2.ZERO
					_held.clear()
					for idx in _sel_units:
						_held[idx] = Vector2(units[idx].x, units[idx].z)
					screen._refresh()
					get_viewport().set_input_as_handled()
					return
				var hw := sight._hit_work(event.position)
				if hw >= 0:
					_sel_work = hw
					_sel_units.clear()
					_drag_mode = "move_work"
					_grab = sight._ground(event.position)
					_held_work = Vector2(works[hw].x, works[hw].z)
					screen._refresh()
					get_viewport().set_input_as_handled()
					return
				var open_at := sight._ground(event.position)
				if not OrderHand.on() and not event.shift_pressed and not Look.touch() and not _sel_units.is_empty() and open_at != Vector3.INF:      # as in battle: with men picked, a drag draws their line
					_drag_mode = "line"
					_line_start = open_at
					_line_cur = open_at
					game.cam.unpin()
					get_viewport().set_input_as_handled()
					return
				_drag_mode = "pan" if event.shift_pressed and not OrderHand.on() or Look.touch() else "box"      # as in battle: Shift moves the view
				_box_start = event.position
				_box_cur = event.position
				get_viewport().set_input_as_handled()
			elif _drag_mode != "":
				var mode := _drag_mode
				if mode == "line":
					if not _finish_line():      # only a click: he lets go of them
						_sel_units.clear()
						_sel_work = -1
						screen._refresh()
					get_viewport().set_input_as_handled()
					return
				_drag_mode = ""
				if mode == "move":
					if _drag_delta.length() > 0.1:
						_snap()
						for idx in _held:
							units[idx].x = snappedf(clampf(_held[idx].x + _drag_delta.x, -World.half, World.half), 0.1)
							units[idx].z = snappedf(clampf(_held[idx].y + _drag_delta.y, 3.0, 28.0), 0.1)
						_drag_delta = Vector2.ZERO
						_show()
					elif _click_unit >= 0 and _click_was_sel and not event.shift_pressed and _sel_units.size() > 1:
						_sel_units = [_click_unit]
						screen._refresh()
					_click_unit = -1
				elif mode == "move_work":
					if _sel_work >= 0 and Vector2(works[_sel_work].x, works[_sel_work].z).distance_to(_held_work) > 0.1:
						var new_x: float = works[_sel_work].x
						var new_z: float = works[_sel_work].z
						works[_sel_work].x = _held_work.x
						works[_sel_work].z = _held_work.y
						_snap()
						works[_sel_work].x = new_x
						works[_sel_work].z = new_z
					_show()
				elif mode == "pan":
					if _box_start.distance_to(_box_cur) < 8.0:
						_sel_units.clear()
						_sel_work = -1
						screen._refresh()
				elif mode == "box":
					if _box_start.distance_to(_box_cur) < 8.0:
						if not event.shift_pressed:
							_sel_units.clear()
							_sel_work = -1
					else:
						var rect := Rect2(_box_start, _box_cur - _box_start).abs()
						var cam: Camera3D = game.cam
						if not event.shift_pressed:
							_sel_units.clear()
							_sel_work = -1
						for i in _crew.size():
							var inside := false
							for u: Unit in _crew[i]:
								if not cam.is_position_behind(u.position) and rect.has_point(cam.unproject_position(u.position + Vector3(0, 0.7, 0))):
									inside = true
									break
							if inside and i not in _sel_units:
								_sel_units.append(i)
						if _sel_units.is_empty():
							for i in works.size():
								var wp := sight._world(works[i].x, works[i].z)
								if not cam.is_position_behind(wp) and rect.has_point(cam.unproject_position(wp)):
									_sel_work = i
									break
					screen._refresh()
				get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and event.shift_pressed:
				return
			if event.pressed and not _sel_units.is_empty():
				var at := sight._ground(event.position)
				if at != Vector3.INF:
					_r_press = event.position
					_drag_mode = "line"
					_line_start = at
					_line_cur = at
					game.cam.unpin()
					get_viewport().set_input_as_handled()
			elif not event.pressed and _drag_mode == "line":
				var where := _line_start
				if not _finish_line() and _r_press.distance_to(event.position) < 18.0:
					if OrderHand.on():
						_stand_at(where)
					else:
						plan_board.open(event.position)
				get_viewport().set_input_as_handled()
			elif event.pressed:
				plan_board.open(event.position)
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		if event.keycode == KEY_F2 or event.keycode == KEY_T:
			if event.keycode == KEY_T:
				plan_board.open(get_viewport().get_mouse_position())
			else:
				OrderHand.swap()
				screen._build_keys()
			get_viewport().set_input_as_handled()
			return
		if event.ctrl_pressed:
			match event.keycode:
				KEY_Z:
					_do_undo()
					get_viewport().set_input_as_handled()
					return
				KEY_D:
					_copy_selected()
					get_viewport().set_input_as_handled()
					return
				KEY_A:
					_sel_units.clear()
					for i in units.size():
						_sel_units.append(i)
					_sel_work = -1
					screen._refresh()
					get_viewport().set_input_as_handled()
					return
		match event.keycode:
			KEY_DELETE, KEY_BACKSPACE:
				_remove()
			KEY_Q, KEY_E:
				if _sel_work < 0:
					return # let camera turn
				_turn(-15.0 if event.keycode == KEY_Q else 15.0)
			KEY_ESCAPE:
				if plan_board.wheel.visible:
					plan_board.wheel.close()
				elif _drag_mode != "":
					_call_off()
				elif not _sel_units.is_empty() or _sel_work >= 0:
					_sel_units.clear()
					_sel_work = -1
					screen._refresh()
				else:
					done.emit(false)
			KEY_R, KEY_SPACE, KEY_TAB:
				pass
			_:
				return
		get_viewport().set_input_as_handled()

# those he holds, set down round this place as they stand
func _stand_at(where: Vector3) -> void:
	if where == Vector3.INF or _sel_units.is_empty():
		return
	var mid := Vector2.ZERO
	for i in _sel_units:
		mid += Vector2(units[i].x, units[i].z) / _sel_units.size()
	_held.clear()
	for i in _sel_units:
		_held[i] = Vector2(units[i].x, units[i].z)
	var by := sight._clamp_block_delta(Vector2(where.x * side() - mid.x, where.z * side() - Land.gap() - mid.y))
	_snap()
	for i in _sel_units:
		units[i].x = snappedf(clampf(_held[i].x + by.x, -World.half, World.half), 0.1)
		units[i].z = snappedf(clampf(_held[i].y + by.y, 3.0, 28.0), 0.1)
	_show()

# the line he drew is where they stand; false when it was too short to be one
func _finish_line() -> bool:
	var prev := sight._line_preview()
	var dragged: bool = _line_start.distance_to(_line_cur) >= 1.5 and prev.has("entries") and not prev.entries.is_empty()
	_drag_mode = ""
	_line_start = Vector3.INF
	_line_cur = Vector3.INF
	game.cam.unpin()
	if dragged:
		_snap()
		for p: Dictionary in prev.entries:
			units[p.idx].x = p.x
			units[p.idx].z = p.z
			units[p.idx].gap = p.gap
			if absf(float(p.turn)) < 0.5:
				units[p.idx].erase("turn")
			else:
				units[p.idx].turn = float(p.turn)
	_show()
	if dragged:
		var ang := roundi(float(prev.turn))
		_say("Lined up %d %s · %d m%s." % [prev.entries.size(), "company" if prev.entries.size() == 1 else "companies", roundi(float(prev.length)), (" · %+d°" % ang) if ang != 0 else ""])
	return dragged

func _turn(by: float) -> void:
	if _sel_work < 0:
		return
	_snap()
	works[_sel_work].turn = wrapf(works[_sel_work].turn + by, -90.0, 90.0)
	_show()

func _longer(by: float) -> void:
	if _sel_work < 0:
		return
	var w: Dictionary = works[_sel_work]
	var lim: Dictionary = offer.works_limits
	if lim.fixed_lengths.has(w.type):
		return
	var was: float = w.length
	var want := clampf(was + by, lim.bounds.length[0], lim.bounds.length[1])
	if is_equal_approx(want, was):
		return
	_snap()
	w.length = want
	if _left() < 0 or _build_left() < 0:
		w.length = was
		_undo.pop_back()
		_say("Not enough credits left.")
		return
	_show()

# ---------------------------------------------------------------- the screen
func _say(words: String) -> void:
	_note.text = words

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

func _process(_delta: float) -> void:
	if _drag_mode == "line" and not _pinning():
		var at := sight._ground(get_viewport().get_mouse_position())
		if at != Vector3.INF:
			_line_cur = at
			sight._apply_line_preview(sight._line_preview())
	_over.queue_redraw()

