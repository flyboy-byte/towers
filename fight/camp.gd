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
const SHOOTERS := ["archer", "crossbow", "javelin", "firepot", "ballista"]

const SHOP_GROUPS := [
	["FRONT LINE", ["shield", "pike", "spearman", "heavy_spear", "sword", "halberd", "axe", "berserker", "netman", "levy"]],
	["BOWS & THROWN", ["archer", "crossbow", "javelin", "firepot", "ballista"]],
	["RIDERS", ["horse", "lancer", "knight"]],
	["OFFICERS & SUPPORT", ["standard", "drummer", "sergeant", "surgeon", "carpenter"]],
]

const OFFICER_HELP := {
	"standard": "Boosts courage & rallying within 9 m. Joins the nearest company (<14 m) when battle starts.",
	"drummer": "Faster march, breath & orders within 14 m. Joins the nearest company (<14 m) when battle starts.",
	"sergeant": "Slower tiring & swaps spent front men. Joins the nearest company (<14 m) when battle starts.",
	"surgeon": "Tends badly hurt men resting behind the line (up to 4 at once). Hardly fights.",
	"carpenter": "Repairs damaged field works when the enemy is not close. Hardly fights.",
	"ballista": "Long-range bolt pierces a whole file. Very slow to load & move; keep foot in front.",
}

# what a company does by itself; the player can still order it about later
const OPENINGS := [
	["Hold, attack when enemy is close", [{"do": "hold"}, {"do": "charge", "when": {"enemy_within": 12}}]],
	["Hold ground here", [{"do": "hold"}]],
	["March forward", [{"do": "advance"}]],
	["Attack at once", [{"do": "charge"}]],
	["Shoot and keep away", [{"do": "skirmish"}]],
	["Hold, attack when enemy wavers", [{"do": "hold"}, {"do": "charge", "when": {"enemy_wavering": true}}]],
	["Flank left, then hit archers", [{"do": "move", "side": -1, "ahead": 4}, {"do": "charge", "target": "archer", "when": {"arrived": true}}]],
	["Flank right, then hit archers", [{"do": "move", "side": 1, "ahead": 4}, {"do": "charge", "target": "archer", "when": {"arrived": true}}]],
]
const SPACING := [["Tight", 1.05], ["Normal", 1.4], ["Loose", 2.2]]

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
const SHAPES := ["line", "wall", "hedge", "ring", "wedge", "loose"]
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
var _works_head: Label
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

var _shop: VBoxContainer
var _rows := {}
var _purse: Label
var _purse_bar: ProgressBar
var _army_stat: Label
var _note: Label
var _card: PanelContainer
var _title: Label
var _sub_note: Label
var _company_row: Control
var _multi_row: Control
var _work_row: Control
var _idle_row: Control
var _size_btns: Array[Button] = []
var _turn_btns: Array[Button] = []
var _shape_row: Control
var _shape_btns := {}
var _copy_btn: Button
var _work_copy_btn: Button
var _gap_lbl: Label
var _gap_pick: OptionButton
var _form_lbl: Label
var _form_pick: OptionButton
var _open_pick: OptionButton
var _multi_gap_pick: OptionButton
var _multi_open_pick: OptionButton
var _work_len_btns: Array[Button] = []
var _undo_btn: Button
var _preset_pick: OptionButton
var _over: Control
var _name: LineEdit
var _ready_btn: Button
var _font := ThemeDB.fallback_font

func side() -> float:
	return -1.0 if team == 0 else 1.0

func _primary() -> int:
	return _sel_units[0] if _sel_units.size() == 1 else -1

func _ready() -> void:
	layer = 5
	WorksView.hide_teams[team] = false
	_build()
	plan_board = PlanBoard.new(self)
	add_child(plan_board)
	add_child(plan_board.wheel)
	_note.text = "Opening the shop…"
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.lock_left_drag = true
	cam.lock_right_drag = true
	cam.pan_keys = true
	cam.want = Vector3(0, 0, side() * (Land.gap() + 11.0))
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.78
	cam.dist = 42.0
	game.war.seat(team, "briefing", null, func(ok: bool, data: Dictionary) -> void:
		if not ok:
			_note.text = "The war room does not answer: " + str(data.get("error", "no connection"))
			return
		offer = data.your_army
		offer.types = data.types
		offer.forms = data.forms
		_fill_shop()
		var kept = JSON.parse_string(FileAccess.get_file_as_string(KEPT)) if FileAccess.file_exists(KEPT) else null
		if WhatIf.on:       # as it stood in the battle just fought
			_take(WhatIf.opening(team))
			WhatIf.showing(team, army())
		elif typeof(data.get("your_plan")) == TYPE_DICTIONARY:
			_take(data.your_plan)
		elif typeof(kept) == TYPE_DICTIONARY and _fits(kept):
			_take(kept)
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
		_note.text = ("Tap a troop to buy it, or drag it sideways onto the field." if Look.touch() else "Drag a troop from the left onto the field (Shift: block of 40), or pick a ready-made formation above.") if units.is_empty() else ("Your last army is back. Drag to move, hold then drag to draw a line." if Look.touch() else "Your last army is back. Drag a company to move it, right-drag to set its line and angle."))

func _exit_tree() -> void:
	if game and game.cam:
		game.cam.lock_left_drag = false
		game.cam.lock_right_drag = false
		game.cam.pan_keys = false
		game.cam.lock_turn_keys = false
	if game and game.has_method("_sync_secret_visibility"):
		game._sync_secret_visibility()

func _reset_view() -> void:
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.want = Vector3(0, 0, side() * (Land.gap() + 11.0))
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.78
	cam.dist = 42.0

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
		return 1
	return 7 if kind in RIDERS else 0

# every part of the company this one belongs to
func _same(idx: int) -> Array:
	return range(units.size()).filter(func(i: int) -> bool: return units[i].group == units[idx].group)

func _one_group(sel: Array) -> bool:
	return sel.all(func(i: int) -> bool: return units[i].group == units[sel[0]].group)

# Make one company of several: one press, and Undo takes it back.
var _multi_join_btn: Button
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
			_refresh()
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
	var at := _ground(mouse)
	if mouse.x < 290.0 or at == Vector3.INF:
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
	_say("Added %d %s. Drag it to move, or right-drag to draw a line." % [many, plural(kind) if many > 1 else kind.replace("_", " ")])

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
func _apply_preset(preset_id: String) -> void:
	if offer.is_empty():
		return
	_snap()
	units = []
	works = []
	rules = []
	var avail_works := _fixed() and _budget() > 0
	if _fixed():
		_preset_fixed(preset_id)
	else:
		_preset_credits(preset_id)
	if avail_works or (not _fixed() and offer.has("works_limits") and preset_id == "arrows"):
		_add_preset_stakes()
	_sel_units.clear()
	_sel_work = -1
	_show()
	var label := preset_id.replace("_", " ").capitalize()
	for p: Array in PRESETS:
		if p[0] == preset_id:
			label = p[1]
	_say("Ready-made '%s' placed (%d men). Drag anything to tweak it, or Ctrl+Z to undo." % [label, _have()])

func _place_bulk(kind: String, total: int, x_center: float, z_row: float, gap: float, opening_idx: int, form_name := "") -> void:
	var rem := mini(total, _room(kind))
	if rem <= 0:
		return
	var chunk_max := 24 if kind not in RIDERS else 12
	var chunks: Array[int] = []
	while rem > 0 and units.size() + chunks.size() < ENTRIES:
		var c := mini(chunk_max, rem)
		chunks.append(c)
		rem -= c
	var step := 0.0
	var widths: Array[float] = []
	for c in chunks:
		var w := maxf(2.0, (c - 1) * gap + 1.6)
		widths.append(w)
		step += w
	step += 1.6 * maxi(0, chunks.size() - 1)
	var cur_x := x_center - step / 2.0
	for i in chunks.size():
		var c := chunks[i]
		var w := widths[i]
		var ux := snappedf(clampf(cur_x + w / 2.0, -World.half + 1.5, World.half - 1.5), 0.5)
		var uz := snappedf(clampf(z_row, 4.0, 27.0), 0.5)
		var g := _new_group_name(kind)
		units.append({"type": kind, "group": g, "count": c, "gap": gap, "x": ux, "z": uz})
		_set_opening(g, opening_idx)
		if form_name:
			_set_form(g, form_name)
		cur_x += w + 1.6

func _preset_credits(preset_id: String) -> void:
	var scale := maxf(1.0, float(_budget()) / 1000.0)
	match preset_id:
		"shield_wall":
			_place_bulk("standard", 1, 0.0, 9.5, 1.3, 1)
			_place_bulk("drummer", 1, -4.0, 10.5, 1.3, 1)
			_place_bulk("shield", roundi(14 * scale), 0.0, 7.0, 1.05, 0, "wall")
			_place_bulk("pike", roundi(10 * scale), 0.0, 9.0, 1.1, 0, "wall")
			_place_bulk("archer", roundi(14 * scale), 0.0, 15.0, 1.5, 4)
			_place_bulk("horse", roundi(6 * scale), 18.0, 11.0, 1.9, 6)
			_place_bulk("sword", roundi(6 * scale), -14.0, 8.5, 1.25, 0)
		"hammer":
			_place_bulk("standard", 1, 0.0, 10.0, 1.3, 1)
			_place_bulk("shield", roundi(12 * scale), 0.0, 7.0, 1.05, 1, "wall")
			_place_bulk("halberd", roundi(8 * scale), 0.0, 9.2, 1.2, 0)
			_place_bulk("archer", roundi(8 * scale), 0.0, 15.0, 1.5, 4)
			_place_bulk("horse", roundi(6 * scale), -18.0, 11.0, 1.9, 6)
			_place_bulk("horse", roundi(6 * scale), 18.0, 11.0, 1.9, 7)
			_place_bulk("knight", roundi(2 * scale), 0.0, 11.5, 2.0, 2)
		"arrows":
			_place_bulk("standard", 1, 0.0, 12.5, 1.3, 1)
			_place_bulk("crossbow", roundi(12 * scale), 0.0, 14.0, 1.45, 4)
			_place_bulk("archer", roundi(18 * scale), 0.0, 17.0, 1.55, 4)
			_place_bulk("pike", roundi(12 * scale), 0.0, 9.0, 1.05, 1, "wall")
			_place_bulk("shield", roundi(10 * scale), -14.0, 9.5, 1.1, 1, "wall")
			_place_bulk("shield", roundi(10 * scale), 14.0, 9.5, 1.1, 1, "wall")
		"charge":
			_place_bulk("standard", 1, 0.0, 12.0, 1.3, 2)
			_place_bulk("drummer", 1, 3.0, 12.5, 1.3, 2)
			_place_bulk("lancer", roundi(4 * scale), -13.0, 9.5, 2.0, 3, "wedge")
			_place_bulk("knight", roundi(4 * scale), 0.0, 8.0, 2.0, 3, "wedge")
			_place_bulk("lancer", roundi(4 * scale), 13.0, 9.5, 2.0, 3, "wedge")
			_place_bulk("axe", roundi(10 * scale), 0.0, 11.5, 1.25, 3)
			_place_bulk("sword", roundi(12 * scale), 0.0, 14.0, 1.25, 2)

func _preset_fixed(preset_id: String) -> void:
	var front_z := 7.0
	var mid_z := 10.0
	var back_z := 15.0
	var flank_sign := 1.0
	for kind: String in offer.men:
		var n := int(offer.men[kind])
		if n <= 0:
			continue
		if kind in SHOOTERS:
			_place_bulk(kind, n, 0.0, 11.5 if preset_id == "arrows" else back_z, 1.5, 4)
		elif kind in RIDERS:
			var side_x := (16.0 if preset_id != "charge" else 8.0) * flank_sign
			flank_sign *= -1.0
			_place_bulk(kind, n, side_x, 8.0 if preset_id == "charge" else mid_z, 1.9, 3 if preset_id == "charge" else (6 if side_x < 0 else 7), "wedge" if preset_id == "charge" else "")
		elif kind in OFFICERS:
			_place_bulk(kind, n, 0.0, front_z + 2.0, 1.3, 1)
		else:
			_place_bulk(kind, n, 0.0, front_z if preset_id != "arrows" else 9.0, 1.05 if preset_id == "shield_wall" else 1.25, 3 if preset_id == "charge" else (1 if preset_id == "arrows" else 0), "wall" if preset_id == "shield_wall" and kind in ["shield", "pike", "spearman", "heavy_spear"] else "")

func _add_preset_stakes() -> void:
	if not offer.has("works_limits") or not offer.works_price_per_metre.has("stakes"):
		return
	var lim: Dictionary = offer.works_limits
	var long := clampf(8.0, float(lim.bounds.length[0]), float(lim.bounds.length[1]))
	for x in [-9.0, 9.0]:
		var w := {"type": "stakes", "x": x, "z": 5.0, "length": long, "turn": 0.0}
		if works.size() < int(lim.pieces) and _cost(w) <= _build_left():
			works.append(w)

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
	game.war.seat(team, "plan", plan, func(ok: bool, data: Dictionary) -> void:
		_ready_btn.disabled = false
		if not ok:
			_say("Not accepted: " + str(data.get("error", "no connection")))
			return
		var f := FileAccess.open(KEPT, FileAccess.WRITE) if not WhatIf.on else null
		if f:
			f.store_string(JSON.stringify(army()))
		done.emit(true))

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
	_refresh()

# an end brought near the end of another piece joins it, so a fence has no hole by accident
func _join_ends(which: int, x: float, z: float) -> Vector2:
	var fences := ["stakes", "ditch", "barricade", "wagons", "mantlet"]
	var at := Vector2(x, z)
	if works[which].type not in fences:
		return at
	var best := 1.0
	var shift := Vector2.ZERO
	for i in works.size():
		if i == which or works[i].type not in fences:
			continue
		for a in [-0.5, 0.5]:
			for b in [-0.5, 0.5]:
				var mine: Vector2 = at + _reach_of(works[which]) * a
				var its: Vector2 = Vector2(works[i].x, works[i].z) + _reach_of(works[i]) * b
				if mine.distance_to(its) < best:
					best = mine.distance_to(its)
					shift = its - mine
	return at + shift

# from one end of a piece to the other, in the general's own metres
func _reach_of(w: Dictionary) -> Vector2:
	var rad := deg_to_rad(float(w.get("turn", 0.0)))
	return Vector2(cos(rad) * side(), sin(rad) * side()) * float(w.length)

func _sync_works_live() -> void:
	WorksView.hide_teams[team] = false
	Works.clear(team)
	for w in works:
		Works.add(w, team)
	if game.works_view:
		game.works_view.sync()

# Lay out each company's preview men in its opening shape so Ring, Wedge, Spear hedge, etc. read immediately.
func _shape_slots(u: Dictionary, form_name: String) -> Array:
	var n := int(u.count)
	var mounted: bool = u.type in RIDERS
	var slots := Form.slots(n, form_name, mounted)
	var mean_y := 0.0
	for s: Vector2 in slots:
		mean_y += s.y / maxf(1.0, float(slots.size()))
	var turn_rad := deg_to_rad(float(u.get("turn", 0.0)))
	var front := Command.facing(team, turn_rad)
	var along := Command.facing(team, turn_rad + PI / 2.0)
	var pivot := _world(float(u.x), float(u.z))
	var out: Array = []
	for s: Vector2 in slots:
		var wp := pivot + along * s.x - front * (s.y - mean_y)
		wp.y = World.ground(wp.x, wp.z)
		out.append(wp)
	return out

func _preview_forms() -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		if u.type in ONES or i >= _crew.size():
			continue
		var fm := _form_of(u.group)
		if fm == "" or fm not in Form.NAMES:
			continue
		var spots := _shape_slots(u, fm)
		var turn_rad := deg_to_rad(float(u.get("turn", 0.0)))
		var front := Command.facing(team, turn_rad)
		var pivot := _world(float(u.x), float(u.z))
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

func _hit_unit(mouse: Vector2) -> int:
	# Check company tag rects first (easy clicking!)
	for i in range(_tag_rects.size() - 1, -1, -1):
		var entry: Array = _tag_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return int(entry[0])
	var cam: Camera3D = game.cam
	var best := 28.0
	var hit := -1
	for i in _crew.size():
		for u: Unit in _crew[i]:
			if cam.is_position_behind(u.position):
				continue
			var p := cam.unproject_position(u.position + Vector3(0, 0.9, 0))
			if p.distance_to(mouse) < best:
				best = p.distance_to(mouse)
				hit = i
	return hit

func _hit_work(mouse: Vector2) -> int:
	for i in range(_work_rects.size() - 1, -1, -1):
		var entry: Array = _work_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return int(entry[0])
	var at := _ground(mouse)
	if at == Vector3.INF:
		return -1
	var close := 2.0
	var hit := -1
	for i in works.size():
		var w: Dictionary = works[i]
		var c := _world(w.x, w.z)
		var along := Vector3(cos(deg_to_rad(w.turn)), 0, sin(deg_to_rad(w.turn)))
		var off := at - c
		var gone := (off - along * clampf(off.dot(along), -w.length / 2.0, w.length / 2.0)) * Vector3(1, 0, 1)
		if gone.length() < close:
			close = gone.length()
			hit = i
	return hit

func _world(x: float, z: float) -> Vector3:
	var at := Vector3(x * side(), 0, side() * (z + Land.gap()))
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
	for idx in _held:
		var start: Vector2 = _held[idx]
		var want_x := clampf(start.x + d.x, -World.half, World.half)
		var want_z := clampf(start.y + d.y, 3.0, 28.0)
		d.x = want_x - start.x
		d.y = want_z - start.y
	return Vector2(snappedf(d.x, 0.5), snappedf(d.y, 0.5))

func _line_preview() -> Dictionary:
	# Total War style right-drag line: length sets width, angle sets facing (always toward enemy side).
	if _sel_units.is_empty() or _line_start == Vector3.INF or _line_cur == Vector3.INF:
		return {}
	var mid := (_line_start + _line_cur) / 2.0
	var run := Vector3(_line_cur.x - _line_start.x, 0.0, _line_cur.z - _line_start.z)
	var out := {"mid": mid, "length": run.length(), "entries": [], "spots": {}, "turn": 0.0, "front": Command.facing(team, 0.0)}
	if run.length() < 1.5:
		return out
	var front := run.normalized().rotated(Vector3.UP, PI / 2.0)
	var to_foe := Command.facing(team, 0.0)
	if front.dot(to_foe) < 0.0:
		front = -front
	var turn_deg := rad_to_deg(atan2(front.dot(Command.facing(team, PI / 2.0)), front.dot(Command.facing(team, 0.0))))
	var turn_rad := deg_to_rad(turn_deg)
	var along := Command.facing(team, turn_rad + PI / 2.0)
	var zone := Siege.zone(team)
	var max_z := maxf(28.0, World.edge - Land.gap() - 1.0)
	var sorted := _sel_units.duplicate()
	sorted.sort_custom(func(i: int, j: int) -> bool: return units[i].x < units[j].x)
	var total_men := 0
	for idx in sorted:
		total_men += int(units[idx].count)
	var gaps_total := maxi(1, total_men - sorted.size())
	var line_len := run.length()
	var avg_gap := clampf(line_len / float(maxi(1, gaps_total)), 0.9, 6.0)
	var total_span := 0.0
	for idx in sorted:
		var u: Dictionary = units[idx]
		var g := 5.0 if u.type == "ballista" else (clampf(avg_gap, 1.9, 4.5) if u.type in RIDERS else clampf(avg_gap, 0.9, 3.5))
		total_span += maxf(1.0, (int(u.count) - 1) * g)
	total_span += 1.6 * maxi(0, sorted.size() - 1)
	var origin := mid - along * (total_span / 2.0)
	var cursor := 0.0
	var entries: Array = []
	var spots := {}
	for idx in sorted:
		var u: Dictionary = units[idx]
		var many := int(u.count)
		var g := 5.0 if u.type == "ballista" else (clampf(avg_gap, 1.9, 4.5) if u.type in RIDERS else clampf(avg_gap, 0.9, 3.5))
		var span := maxf(1.0, (many - 1) * g)
		var center_w := origin + along * (cursor + span / 2.0)
		var cx := snappedf(clampf(center_w.x * side(), -zone.half, zone.half), 0.1)
		var cz := snappedf(clampf(center_w.z * side() - Land.gap(), zone.lo, max_z), 0.1)
		var g_snap := snappedf(clampf(g, 0.9, 6.0), 0.05)
		var t_snap := snappedf(turn_deg, 1.0)
		entries.append({"idx": idx, "x": cx, "z": cz, "gap": g_snap, "turn": t_snap, "count": many, "type": str(u.type), "form": _form_of(u.group)})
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
		if idx >= _crew.size():
			continue
		var men_spots: Array = prev.spots[idx]
		for m in mini(men_spots.size(), _crew[idx].size()):
			var u: Unit = _crew[idx][m]
			u.position = men_spots[m]
			u.rotation.y = face_y
			u.facing = face_y

func _unhandled_input(event: InputEvent) -> void:
	if offer.is_empty():
		return
	if event is InputEventMouseMotion:
		if _drag_mode == "move":
			var at := _ground(event.position)
			if at != Vector3.INF:
				_drag_delta = _clamp_block_delta(Vector2((at.x - _grab.x) * side(), (at.z - _grab.z) * side()))
			get_viewport().set_input_as_handled()
		elif _drag_mode == "move_work" and _sel_work >= 0:
			var at := _ground(event.position)
			if at != Vector3.INF:
				var w: Dictionary = works[_sel_work]
				var least := -28.0 if w.type == "ladder" else float(offer.works_limits.bounds.z[0])
				var nx := snappedf(clampf(_held_work.x + (at.x - _grab.x) * side(), -World.half, World.half), 0.25)
				var nz := snappedf(clampf(_held_work.y + (at.z - _grab.z) * side(), least, 28.0), 0.25)
				var joined := _join_ends(_sel_work, nx, nz)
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
				game.cam.slide(event.relative)
			get_viewport().set_input_as_handled()
		elif _drag_mode == "box":
			_box_cur = event.position
			get_viewport().set_input_as_handled()
		elif _drag_mode == "line":
			var at := _ground(event.position)
			if at != Vector3.INF:
				_line_cur = at
				_apply_line_preview(_line_preview())
			get_viewport().set_input_as_handled()
		else:
			_hov_unit = _hit_unit(event.position)
			_hov_work = -1 if _hov_unit >= 0 else _hit_work(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.alt_pressed:
				return # camera orbit
			if event.pressed:
				_press_pos = event.position
				var hu := _hit_unit(event.position)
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
					_grab = _ground(event.position)
					_drag_delta = Vector2.ZERO
					_held.clear()
					for idx in _sel_units:
						_held[idx] = Vector2(units[idx].x, units[idx].z)
					_refresh()
					get_viewport().set_input_as_handled()
					return
				var hw := _hit_work(event.position)
				if hw >= 0:
					_sel_work = hw
					_sel_units.clear()
					_drag_mode = "move_work"
					_grab = _ground(event.position)
					_held_work = Vector2(works[hw].x, works[hw].z)
					_refresh()
					get_viewport().set_input_as_handled()
					return
				_drag_mode = "pan" if event.shift_pressed or Look.touch() else "box"      # as in battle: Shift moves the view
				_box_start = event.position
				_box_cur = event.position
				get_viewport().set_input_as_handled()
			elif _drag_mode != "":
				var mode := _drag_mode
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
						_refresh()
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
						_refresh()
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
								var wp := _world(works[i].x, works[i].z)
								if not cam.is_position_behind(wp) and rect.has_point(cam.unproject_position(wp)):
									_sel_work = i
									break
					_refresh()
				get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
			if event.pressed and not _sel_units.is_empty():
				var at := _ground(event.position)
				if at != Vector3.INF:
					_r_press = event.position
					_drag_mode = "line"
					_line_start = at
					_line_cur = at
					get_viewport().set_input_as_handled()
			elif not event.pressed and _drag_mode == "line":
				var prev := _line_preview()
				var dragged := _line_start.distance_to(_line_cur) >= 1.5
				_drag_mode = ""
				_line_start = Vector3.INF
				_line_cur = Vector3.INF
				if dragged and prev.has("entries") and not prev.entries.is_empty():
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
					var ang := roundi(float(prev.turn))
					_say("Lined up %d %s · %d m%s." % [prev.entries.size(), "company" if prev.entries.size() == 1 else "companies", roundi(float(prev.length)), (" · %+d°" % ang) if ang != 0 else ""])
				else:
					_show()
					if _r_press.distance_to(event.position) < 18.0:
						plan_board.open(event.position)
				get_viewport().set_input_as_handled()
			elif event.pressed:
				plan_board.open(event.position)
				get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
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
					_refresh()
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
					var was_line := _drag_mode == "line"
					_drag_mode = ""
					_drag_delta = Vector2.ZERO
					_line_start = Vector3.INF
					_line_cur = Vector3.INF
					if was_line:
						_show()
				elif not _sel_units.is_empty() or _sel_work >= 0:
					_sel_units.clear()
					_sel_work = -1
					_refresh()
				else:
					done.emit(false)
			KEY_R, KEY_SPACE, KEY_TAB:
				pass
			_:
				return
		get_viewport().set_input_as_handled()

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

func _panel(at: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(10)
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

	# Left Shop Panel
	var left := _panel(Control.PRESET_LEFT_WIDE)
	left.offset_left = 12
	left.offset_top = 12
	left.offset_bottom = -46
	left.offset_right = 286
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	left.add_child(col)
	col.add_child(text(["YOUR CAMP", "YOU HOLD THE KEEP", "YOU STORM THE KEEP"][team + 1 if Siege.on else 0], 18, Lobby.GOLD_BRIGHT))
	if Siege.on:
		var goal := text("Hold out %d minutes. The engines are theirs." % int(Siege.LIMIT / 60.0) if team == Siege.DEF else "Hold the courtyard %d s within %d minutes. Buy a ram, siege towers and mantlets below; your men push them." % [int(Siege.HOLD), int(Siege.LIMIT / 60.0)], 12, Lobby.INK_MUTED)
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(goal)
	_purse = text("", 16, Lobby.INK)
	col.add_child(_purse)
	_purse_bar = ProgressBar.new()
	_purse_bar.max_value = 1.0
	_purse_bar.show_percentage = false
	_purse_bar.custom_minimum_size = Vector2(0, 6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Lobby.GOLD
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(3)
	_purse_bar.add_theme_stylebox_override("fill", fill)
	_purse_bar.add_theme_stylebox_override("background", bg)
	col.add_child(_purse_bar)
	_army_stat = text("", 12, Lobby.INK_MUTED)
	col.add_child(_army_stat)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_shop = VBoxContainer.new()
	_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop.add_theme_constant_override("separation", 3)
	scroll.add_child(_shop)

	# Tiny camera hint pinned under the shop
	var cam_hint := text("Two fingers: move, zoom, turn" if Look.touch() else "Hold Shift: move the view · Drag over men: pick several · Right-drag: line and angle · Right-click: plan what they do", 11, Lobby.INK_MUTED)
	cam_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cam_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	cam_hint.offset_left = 14
	cam_hint.offset_bottom = -14
	cam_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	cam_hint.add_theme_constant_override("outline_size", 4)
	add_child(cam_hint)

	# Top Right Action Bar
	var top := _panel(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_right = -12
	top.offset_top = 12
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 7)
	top.add_child(bar)
	_name = LineEdit.new()
	_name.text = general
	_name.max_length = 40
	_name.custom_minimum_size = Vector2(138, 34)
	_name.tooltip_text = "Your general's name on the field"
	bar.add_child(_name)

	_preset_pick = choice(["Formations…"], Callable())
	_preset_pick.custom_minimum_size = Vector2(168, 34)
	_preset_pick.tooltip_text = "Start from a ready-made army scaled to your credits"
	dress(_preset_pick)
	for p: Array in PRESETS:
		_preset_pick.add_item(p[1])
		_preset_pick.set_item_metadata(_preset_pick.item_count - 1, "preset:" + p[0])
	if not files.is_empty():
		_preset_pick.get_popup().add_separator("Saved armies")
		for f: String in files:
			_preset_pick.add_item(f.get_file().get_basename().replace("_", " ").capitalize())
			_preset_pick.set_item_metadata(_preset_pick.item_count - 1, "file:" + f)
	_preset_pick.item_selected.connect(func(i: int) -> void:
		if i > 0 and not offer.is_empty():
			var meta := str(_preset_pick.get_item_metadata(i))
			if meta.begins_with("preset:"):
				_apply_preset(meta.trim_prefix("preset:"))
			elif meta.begins_with("file:"):
				var a: Dictionary = game._load_army(meta.trim_prefix("file:"))
				if _fits(a):
					_snap()
					a.commander = _name.text
					_take(a)
					_say("Loaded preset. Drag anything to adjust it.")
				else:
					_say("That saved army does not fit your credits or limits.")
		_preset_pick.select(0))
	bar.add_child(_preset_pick)

	_undo_btn = button("Undo", _do_undo, 66)
	_undo_btn.custom_minimum_size = Vector2(66, 34)
	_undo_btn.tooltip_text = "Undo last change (Ctrl+Z)"
	bar.add_child(_undo_btn)

	var clear_btn := button("Clear", func() -> void:
		if not offer.is_empty() and (not units.is_empty() or not works.is_empty()):
			_snap()
			_take({})
			_say("Cleared. Press Undo (Ctrl+Z) to bring it back."), 62)
	clear_btn.custom_minimum_size = Vector2(62, 34)
	clear_btn.tooltip_text = "Remove everything from the field (undoable)"
	bar.add_child(clear_btn)

	if WhatIf.on and WhatIf.last.has(team):
		var first_btn := button("Original", func() -> void:
			if not offer.is_empty():
				_snap()
				_take(WhatIf.kept.armies[team])
				_say("Back to the army as it was first deployed. Undo brings your last try back."), 82)
		first_btn.custom_minimum_size = Vector2(82, 34)
		first_btn.tooltip_text = "Start over from the original opening"
		bar.add_child(first_btn)

	var back_btn := button("Back", func() -> void: done.emit(false), 62)
	back_btn.custom_minimum_size = Vector2(62, 34)
	bar.add_child(back_btn)

	_ready_btn = button("READY", _send, 108)
	_ready_btn.custom_minimum_size = Vector2(108, 34)
	_ready_btn.add_theme_font_size_override("font_size", 15)
	_ready_btn.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT)
	var ready_style := StyleBoxFlat.new()
	ready_style.bg_color = Color(0.36, 0.14, 0.09, 0.96)
	ready_style.border_color = Lobby.GOLD
	ready_style.set_border_width_all(2)
	ready_style.set_corner_radius_all(4)
	ready_style.content_margin_left = 12
	ready_style.content_margin_right = 12
	_ready_btn.add_theme_stylebox_override("normal", ready_style)
	bar.add_child(_ready_btn)

	# Bottom Context Card (centered over the battlefield area beside the left shop)
	_card = _panel(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -12
	_card.offset_left = 140
	_card.offset_right = 140
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	_card.add_child(rows)
	_note = text("", 13, Lobby.INK_MUTED)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_note)
	_title = text("", 16, Lobby.GOLD_BRIGHT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	_sub_note = text("", 12, Lobby.INK_MUTED)
	_sub_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_sub_note)

	_idle_row = HBoxContainer.new()
	_idle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_idle_row.add_theme_constant_override("separation", 8)
	rows.add_child(_idle_row)
	var reset_btn := button("Reset camera", _reset_view)
	reset_btn.custom_minimum_size = Vector2(0, 26)
	reset_btn.add_theme_font_size_override("font_size", 12)
	_idle_row.add_child(reset_btn)

	# Single company controls (three clean rows: adjust/turn, gap/rules, one-click shapes)
	var company_box := VBoxContainer.new()
	company_box.add_theme_constant_override("separation", 5)
	_company_row = company_box
	rows.add_child(company_box)
	var c_row1 := HBoxContainer.new()
	c_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row1.add_theme_constant_override("separation", 5)
	company_box.add_child(c_row1)
	for by: int in [-5, -1, 1, 5]:
		var b := button("%+d" % by, _count.bind(by), 44)
		b.tooltip_text = "Remove or add men in this company"
		c_row1.add_child(b)
		_size_btns.append(b)
	_copy_btn = button("Copy", _copy_selected, 58)
	_copy_btn.tooltip_text = "Duplicate this company beside it (Ctrl+D)"
	c_row1.add_child(_copy_btn)
	for turn_spec: Array in [["⟲ 15°", -15.0, "Turn left 15°"], ["⟳ 15°", 15.0, "Turn right 15°"]]:
		var tb := button(turn_spec[0], _turn_units.bind(turn_spec[1]), 54)
		tb.tooltip_text = turn_spec[2]
		c_row1.add_child(tb)
		_turn_btns.append(tb)
	var rm_btn := button("Remove", _remove, 72)
	rm_btn.tooltip_text = "Delete this company and refund credits (Del)"
	var join_btn := button("Join…", _join_selected, 58)
	join_btn.tooltip_text = "Make this and another one company: press, then click the other"
	c_row1.add_child(join_btn)
	c_row1.add_child(rm_btn)

	var c_row2 := HBoxContainer.new()
	c_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row2.add_theme_constant_override("separation", 6)
	company_box.add_child(c_row2)
	_gap_lbl = text("Gap:", 12, Lobby.INK_MUTED)
	_gap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_row2.add_child(_gap_lbl)
	_gap_pick = choice(SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		var p := _primary()
		if p >= 0:
			_snap()
			units[p].gap = SPACING[i][1] + (0.5 if units[p].type in RIDERS else 0.0)
			_show())
	_gap_pick.tooltip_text = "How tightly the men stand side by side"
	dress(_gap_pick)
	c_row2.add_child(_gap_pick)
	_form_lbl = text("More:", 12, Lobby.INK_MUTED)
	_form_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_row2.add_child(_form_lbl)
	_form_pick = choice(["As placed"], func(i: int) -> void:
		var p := _primary()
		if p >= 0:
			_snap()
			_set_form(units[p].group, "" if i == 0 else str(_form_pick.get_item_metadata(i)))
			_show())
	_form_pick.set_item_metadata(0, "")
	_form_pick.tooltip_text = "Shape they take when the battle starts"
	dress(_form_pick)
	c_row2.add_child(_form_pick)
	_open_pick = choice(OPENINGS.map(func(o: Array) -> String: return o[0]) + ["Custom plan"], func(i: int) -> void:
		var p := _primary()
		if p >= 0 and i < OPENINGS.size():
			_snap()
			_set_opening(units[p].group, i)
			_refresh())
	_open_pick.tooltip_text = "What this company does by itself at the start"
	dress(_open_pick)
	c_row2.add_child(_open_pick)

	# One-click shapes row (matches battle Reins panel)
	_shape_row = HBoxContainer.new()
	_shape_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_shape_row.add_theme_constant_override("separation", 5)
	rows.add_child(_shape_row)
	var shape_lbl := text("Shape:", 12, Lobby.INK_MUTED)
	shape_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shape_row.add_child(shape_lbl)
	for f: String in SHAPES:
		var sb := button(str(FORM_LABELS.get(f, f.capitalize())), _apply_shape.bind(f))
		sb.toggle_mode = true
		sb.custom_minimum_size = Vector2(0, 26)
		sb.add_theme_font_size_override("font_size", 12)
		sb.tooltip_text = "Lay men out in %s and start battle in this shape" % str(FORM_LABELS.get(f, f))
		_shape_row.add_child(sb)
		_shape_btns[f] = sb

	# Multi-company controls
	_multi_row = HFlowContainer.new()
	_multi_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_multi_row.add_theme_constant_override("h_separation", 6)
	_multi_row.add_theme_constant_override("v_separation", 4)
	rows.add_child(_multi_row)
	var line_btn := button("Line up", _line_up_selected, 78)
	line_btn.tooltip_text = "Arrange selected companies neatly in one horizontal line"
	_multi_row.add_child(line_btn)
	_multi_join_btn = button("Join", _join_selected, 78)
	_multi_row.add_child(_multi_join_btn)
	_multi_row.add_child(button("Copy all", _copy_selected, 78))
	_multi_gap_pick = choice(["Gap…"] + SPACING.map(func(s: Array) -> String: return s[0]), func(i: int) -> void:
		if i > 0 and not _sel_units.is_empty():
			_snap()
			for idx in _sel_units:
				units[idx].gap = SPACING[i - 1][1] + (0.5 if units[idx].type in RIDERS else 0.0)
			_show()
		_multi_gap_pick.select(0))
	dress(_multi_gap_pick)
	_multi_row.add_child(_multi_gap_pick)
	_multi_open_pick = choice(["Starts by…"] + OPENINGS.map(func(o: Array) -> String: return o[0]), func(i: int) -> void:
		if i > 0 and not _sel_units.is_empty():
			_snap()
			for idx in _sel_units:
				_set_opening(units[idx].group, i - 1)
			_refresh()
		_multi_open_pick.select(0))
	dress(_multi_open_pick)
	_multi_row.add_child(_multi_open_pick)
	_multi_row.add_child(button("Remove all", _remove, 86))

	# Work controls
	_work_row = HBoxContainer.new()
	_work_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_work_row.add_theme_constant_override("separation", 6)
	rows.add_child(_work_row)
	var shorter := button("Shorter", func() -> void: _longer(-2.0))
	var longer := button("Longer", func() -> void: _longer(2.0))
	_work_len_btns = [shorter, longer]
	_work_row.add_child(shorter)
	_work_row.add_child(longer)
	_work_row.add_child(button("Turn left" if Look.touch() else "Turn left (Q)", func() -> void: _turn(-15.0)))
	_work_row.add_child(button("Turn right" if Look.touch() else "Turn right (E)", func() -> void: _turn(15.0)))
	_work_copy_btn = button("Duplicate", _copy_work, 82)
	_work_copy_btn.tooltip_text = "Duplicate this field work beside it (Ctrl+D)"
	_work_row.add_child(_work_copy_btn)
	_work_row.add_child(button("Remove", _remove, 72))

	_title.visible = false
	_sub_note.visible = false
	_company_row.visible = false
	_shape_row.visible = false
	_multi_row.visible = false
	_work_row.visible = false

func _fill_shop() -> void:
	for c in _shop.get_children():
		c.queue_free()
	_rows.clear()
	var pool: Dictionary = offer.men if _fixed() else offer.prices
	var placed := {}
	for group: Array in SHOP_GROUPS:
		var kinds := (group[1] as Array).filter(func(k: String) -> bool: return pool.has(k))
		if kinds.is_empty():
			continue
		var hdr := text(str(group[0]), 11, Lobby.GOLD)
		hdr.custom_minimum_size = Vector2(0, 20)
		hdr.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_shop.add_child(hdr)
		for kind: String in kinds:
			placed[kind] = true
			_add_shop_btn(kind)
	for kind: String in pool:
		if not placed.has(kind):
			_add_shop_btn(kind)
	if offer.has("works_limits"):
		var hdr := text("FIELD WORKS", 11, Lobby.GOLD)
		_works_head = hdr
		hdr.custom_minimum_size = Vector2(0, 22)
		hdr.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_shop.add_child(hdr)
		for kind: String in offer.works_price_per_metre:
			var each: bool = offer.works_limits.fixed_lengths.has(kind)
			var b := button("%s   %d%s" % [kind.capitalize(), int(offer.works_price_per_metre[kind]), " ea" if each else "/m"], _build_work.bind(kind))
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size = Vector2(0, 28)
			b.add_theme_font_size_override("font_size", 13)
			b.tooltip_text = str(offer.works[kind])
			_shop.add_child(b)
	_form_pick.clear()
	_form_pick.add_item("As placed")
	_form_pick.set_item_metadata(0, "")
	for f: String in offer.forms:
		var idx := _form_pick.item_count
		_form_pick.add_item(str(FORM_LABELS.get(f, f.capitalize())))
		_form_pick.set_item_metadata(idx, f)
		_form_pick.set_item_tooltip(idx, str(offer.forms[f]))

func _add_shop_btn(kind: String) -> void:
	var b := button("", func() -> void:
		_buying = ""           # a plain click: nothing left to drop
		_hire(kind, _block(kind)))
	b.button_down.connect(func() -> void:
		_buying = kind
		b.tooltip_text = "")   # or it covers the spot he is aiming at
	b.button_up.connect(func() -> void:
		# let go on the field: buy it and put it right there
		var spot := _drop_spot()
		if _buying == kind and spot != Vector2.INF and not b.disabled:
			_hire(kind, _block(kind), true, spot)
		_buying = ""
		_refresh())
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_size_override("font_size", 13)
	b.tooltip_text = str(offer.types.get(kind, ""))
	_shop.add_child(b)
	_rows[kind] = b

func _refresh() -> void:
	if plan_board:
		plan_board.show_plan()
	var budget := _budget()
	var left := _left()
	if _fixed():
		_purse.text = "%d men placed" % _have()
		_purse_bar.value = 1.0
		_army_stat.text = "%d / %d companies" % [units.size(), ENTRIES]
	else:
		_purse.text = "%d credits left" % left
		_purse_bar.value = clampf(float(budget - left) / maxf(1.0, float(budget)), 0.0, 1.0)
		_army_stat.text = "%d / %d men · %d / %d companies" % [_have(), int(offer.get("men_max", 80)), units.size(), ENTRIES]
	if _works_head and offer.has("build_credits"):
		_works_head.text = "ENGINES AND WORKS  ·  %d build credits left" % _build_left()
	_undo_btn.disabled = _undo.is_empty()
	_undo_btn.tooltip_text = "Undo last change (Ctrl+Z)" if _undo.is_empty() else "Undo (%d steps · Ctrl+Z)" % _undo.size()
	for kind: String in _rows:
		var room := _room(kind)
		var have := _have(kind)
		var batch := mini(_batch_size(kind), maxi(1, room))
		var label := plural(kind).capitalize()
		var b: Button = _rows[kind]
		if _fixed():
			b.text = "%d× %s   (%d left)" % [batch, label, room] if room > 0 else "%s   (all placed)" % label
		else:
			var price_batch := batch * _price(kind)
			b.text = "%d× %s  ·  %d%s" % [batch, label, price_batch, "  (%d)" % have if have else ""]
		b.disabled = room < 1 or units.size() >= ENTRIES
		var tip := str(offer.types.get(kind, ""))
		if not _fixed() and offer.get("most_of_a_kind", {}).has(kind):
			tip += "\nLimit: %d / %d allowed." % [have, int(offer.most_of_a_kind[kind])]
		elif not _fixed():
			tip += "\n%d credits each." % _price(kind)
		tip += "\nClick to buy %d, or drag onto the field to place them." % _batch_size(kind)
		if _batch_size(kind) > 1:
			tip += " Hold Shift for a block of 40."
		b.tooltip_text = tip

	var p := _primary()
	var multi := _sel_units.size() > 1
	var has_work := _sel_work >= 0
	if game and game.cam:
		game.cam.lock_turn_keys = has_work
	_title.visible = p >= 0 or multi or has_work
	_sub_note.visible = false
	_company_row.visible = p >= 0
	_shape_row.visible = p >= 0 and not (units[p].type in ONES)
	_multi_row.visible = multi
	_work_row.visible = has_work
	_idle_row.visible = p < 0 and not multi and not has_work
	_note.visible = p < 0 and not multi and not has_work

	if p >= 0:
		var u: Dictionary = units[p]
		var is_one: bool = u.type in ONES
		var ang := roundi(float(u.get("turn", 0.0)))
		var ang_s := ("  ·  %+d°" % ang) if ang != 0 else ""
		_title.text = "%d %s%s%s" % [int(u.count), plural(u.type) if int(u.count) > 1 else u.type.replace("_", " "), "" if _fixed() else "  ·  %d credits" % (int(u.count) * _price(u.type)), ang_s]
		if OFFICER_HELP.has(u.type):
			var msg := str(OFFICER_HELP[u.type])
			if u.type in OFFICERS:
				var near := _nearest_combat_for_officer(p)
				msg = ("Joins '%s' at start. " % units[near].group if near >= 0 else "Move within 14 m of a company! ") + msg
			_sub_note.text = msg
			_sub_note.visible = true
		var hide_gap: bool = is_one
		_gap_lbl.visible = not hide_gap
		_gap_pick.visible = not hide_gap
		_form_lbl.visible = not is_one
		_form_pick.visible = not is_one
		var opening := _opening_of(u.group)
		_open_pick.select(opening if opening >= 0 else OPENINGS.size())
		_gap_pick.select(0 if float(u.gap) < 1.2 else (1 if float(u.gap) < 2.0 else 2))
		var fm := _form_of(u.group)
		for f: String in _shape_btns:
			_shape_btns[f].set_pressed_no_signal(f == fm)
		_form_pick.select(0)
		for i in _form_pick.item_count:
			if fm and str(_form_pick.get_item_metadata(i)) == fm:
				_form_pick.select(i)
	elif multi:
		var men_sum := 0
		var cred_sum := 0
		for idx in _sel_units:
			men_sum += int(units[idx].count)
			cred_sum += int(units[idx].count) * _price(units[idx].type)
		var one := _one_group(_sel_units)
		_multi_join_btn.text = "Split up" if one else "Join"
		_multi_join_btn.tooltip_text = "Make them separate companies again" if one else "Make them one company that takes orders together"
		var names := {}
		for idx in _sel_units:
			names[units[idx].group] = true
		_title.text = "%s  ·  %d men%s" % ["One company" if one else "%d companies" % names.size(), men_sum, "" if _fixed() else "  ·  %d credits" % cred_sum]
		_sub_note.text = "Drag one to move them all, or %s to draw a line & angle." % ("hold then drag" if Look.touch() else "right-drag")
		_sub_note.visible = true
	elif has_work:
		var w: Dictionary = works[_sel_work]
		var fixed_len: bool = offer.works_limits.fixed_lengths.has(w.type)
		var wang := roundi(float(w.get("turn", 0.0)))
		var wang_s := ("  ·  %+d°" % wang) if wang != 0 else ""
		_title.text = "%s  ·  %d m%s  ·  %d credits" % [w.type.capitalize(), int(w.length), wang_s, _cost(w)]
		for b: Button in _work_len_btns:
			b.visible = not fixed_len
	_card.reset_size()

func _process(_delta: float) -> void:
	_over.queue_redraw()

func _draw_over() -> void:
	_tag_rects.clear()
	_work_rects.clear()
	var cam: Camera3D = game.cam
	if cam == null or offer.is_empty():
		return
	plan_board.draw_on(_over)
	# Forward deployment line
	var was := Vector2.INF
	for i in 25:
		var at := _world(lerpf(-World.half, World.half, i / 24.0), 2.2)
		var p := cam.unproject_position(at) if not cam.is_position_behind(at) else Vector2.INF
		if p != Vector2.INF and was != Vector2.INF and i % 2:
			_over.draw_line(was, p, Color(Lobby.GOLD, 0.72), 2.0)
		was = p
	if Siege.on:
		var zone := Siege.zone(team)
		_draw_ground_rect(cam, Rect2(-zone.half, zone.lo, zone.half * 2.0, zone.hi - zone.lo), Color(Lobby.GOLD, 0.05), Color(Lobby.GOLD, 0.8), 2.0)
	var front_mid := _world(0.0, 1.0)
	if not cam.is_position_behind(front_mid):
		var fp := cam.unproject_position(front_mid)
		_over.draw_string(_font, fp + Vector2(-58, 0), "ENEMY THIS WAY ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Lobby.GOLD_BRIGHT, 0.72))

	# Draw footprint rectangles & officer join links
	for i in units.size():
		var u: Dictionary = units[i]
		var is_sel := i in _sel_units
		var is_hov := i == _hov_unit
		var col: Color = Lobby.GOLD_BRIGHT if is_sel else (Color(Lobby.GOLD, 0.85) if is_hov else Unit.TEAM[team].lightened(0.25))
		var fm := _form_of(u.group)
		var turn_rad := deg_to_rad(float(u.get("turn", 0.0)))
		var front := Command.facing(team, turn_rad)
		var along := Command.facing(team, turn_rad + PI / 2.0)
		var r := _company_bounds(u)
		var pivot := _world(float(u.x), float(u.z))
		var box_mid := pivot - front * (r.size.y * 0.5 - 0.6)
		var fill_c := Color(col, 0.16 if is_sel else (0.10 if is_hov else 0.04))
		var edge_c := Color(col, 0.9 if is_sel else (0.6 if is_hov else 0.25))
		var line_w := 2.2 if is_sel else 1.2
		if _drag_mode == "line" and is_sel:
			pass
		elif fm in ["ring", "wedge", "hedge", "wall", "loose"] and not (u.type in ONES):
			var spots := _shape_slots(u, fm)
			var feet := PackedVector2Array()
			for wp: Vector3 in spots:
				if not cam.is_position_behind(wp):
					var foot := cam.unproject_position(wp)
					feet.append(foot)
					if is_sel:
						_over.draw_circle(foot, 5.5, Color(Lobby.GOLD_BRIGHT, 0.85), false, 1.8)
			if feet.size() > 2:
				var hull := Geometry2D.convex_hull(feet)
				if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
					_over.draw_colored_polygon(hull.slice(0, -1), fill_c)
					_over.draw_polyline(hull, edge_c, line_w, true)
		else:
			_draw_rotated_rect(cam, box_mid, along, front, r.size.x * 0.5, r.size.y * 0.5, fill_c, edge_c, line_w)
		if is_sel and _drag_mode != "line" and absf(float(u.get("turn", 0.0))) > 0.5:
			_draw_face_arrow(cam, pivot, front, 3.8, Lobby.GOLD_BRIGHT, 2.8)
		if u.type in OFFICERS:
			var near := _nearest_combat_for_officer(i)
			if near >= 0:
				var a3 := _world(u.x, u.z) + Vector3(0, 0.4, 0)
				var b3 := _world(units[near].x, units[near].z) + Vector3(0, 0.4, 0)
				if not cam.is_position_behind(a3) and not cam.is_position_behind(b3):
					_over.draw_dashed_line(cam.unproject_position(a3), cam.unproject_position(b3), Color(Lobby.GOLD, 0.65 if is_sel else 0.35), 1.5, 5.0)
		if i < _crew.size() and _crew[i].size() > 0:
			var mid := Vector3.ZERO
			for m: Unit in _crew[i]:
				mid += m.position / _crew[i].size()
				if is_sel and not cam.is_position_behind(m.position) and not (_drag_mode == "line"):
					_over.draw_circle(cam.unproject_position(m.position), 5.0, Color(Lobby.GOLD_BRIGHT, 0.88), false, 1.8)
			if not cam.is_position_behind(mid):
				var label := "%d %s" % [int(u.count), plural(u.type) if int(u.count) > 1 else u.type.replace("_", " ")]
				if fm != "" and fm != "line" and is_sel:
					label += " · %s" % str(FORM_LABELS.get(fm, fm))
				if u.type in OFFICERS and _nearest_combat_for_officer(i) < 0:
					label += " (!)"
				var rect := _tag(cam.unproject_position(mid + Vector3(0, 2.9, 0)), label, is_sel or is_hov)
				_tag_rects.append([i, rect])

	for i in works.size():
		var w: Dictionary = works[i]
		var is_sel := i == _sel_work
		var is_hov := i == _hov_work
		var mid := _world(w.x, w.z)
		if is_sel or is_hov:
			var rad := deg_to_rad(float(w.get("turn", 0.0)))
			var w_along := Vector3(cos(rad), 0.0, sin(rad))
			var w_across := Vector3(-sin(rad), 0.0, cos(rad)) * side()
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
			_work_rects.append([i, rect])

	# Ghost preview while moving selected block
	if _drag_mode == "move" and _drag_delta.length() > 0.1:
		for idx in _held:
			var u: Dictionary = units[idx]
			var off := Vector2(_held[idx].x - float(u.x), _held[idx].y - float(u.z)) + _drag_delta
			var gr := _company_bounds(u, off)
			var clash := false
			for j in units.size():
				if j not in _held and _company_bounds(units[j]).intersects(gr):
					clash = true
					break
			var gc := Color(1.0, 0.35, 0.28) if clash else Lobby.GOLD_BRIGHT
			_draw_ground_rect(cam, gr, Color(gc, 0.25), Color(gc, 0.95), 2.5)
			var arrow_from := _world(gr.position.x + gr.size.x / 2.0, gr.position.y + gr.size.y / 2.0)
			var arrow_to := _world(gr.position.x + gr.size.x / 2.0, gr.position.y - 1.5)
			if not cam.is_position_behind(arrow_from) and not cam.is_position_behind(arrow_to):
				_over.draw_line(cam.unproject_position(arrow_from), cam.unproject_position(arrow_to), gc, 2.5)

	# Ghost preview while right-dragging a line (matches battle Reins look & feel)
	if _drag_mode == "line" and _line_start != Vector3.INF and _line_cur != Vector3.INF:
		var prev := _line_preview()
		if prev.has("entries") and not prev.entries.is_empty():
			var feet := PackedVector2Array()
			for idx in prev.spots:
				for at: Vector3 in prev.spots[idx]:
					if not cam.is_position_behind(at):
						var foot := cam.unproject_position(at)
						var head := cam.unproject_position(at + Vector3(0, 1.5, 0))
						_over.draw_line(foot, head, Color(Lobby.GOLD_BRIGHT, 0.38), clampf((foot.y - head.y) * 0.3, 2.0, 14.0))
						_over.draw_circle(head, clampf((foot.y - head.y) * 0.16, 1.5, 7.0), Color(Lobby.GOLD_BRIGHT, 0.55))
						feet.append(foot)
			if feet.size() > 2:
				var hull := Geometry2D.convex_hull(feet)
				if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
					_over.draw_colored_polygon(hull.slice(0, -1), Color(Lobby.GOLD, 0.14))
			var front: Vector3 = prev.front
			var mid_w: Vector3 = prev.mid
			_draw_face_arrow(cam, mid_w + front * 1.2, front, 4.3, Lobby.GOLD_BRIGHT, 4.0)
			var ang := roundi(float(prev.turn))
			var badge := "%d m%s" % [roundi(float(prev.length)), (" · %+d°" % ang) if ang != 0 else ""]
			if not cam.is_position_behind(mid_w):
				_tag(cam.unproject_position(mid_w) + Vector2(0, -48), badge, true)

	# the company being dragged out of the shop
	if _buying != "":
		var spot := _drop_spot()
		var many := mini(_block(_buying), _room(_buying))
		if spot != Vector2.INF and many > 0:
			var ghost := {"count": many, "gap": _default_gap(_buying), "x": spot.x, "z": spot.y}
			_draw_ground_rect(cam, _company_bounds(ghost), Color(Lobby.GOLD_BRIGHT, 0.25), Lobby.GOLD_BRIGHT, 2.5)
			_tag(get_viewport().get_mouse_position() + Vector2(0, -22), "%d %s" % [many, plural(_buying)], true)

	# Box-select marquee
	if _drag_mode == "box" and _box_start.distance_to(_box_cur) > 4.0:
		var rect := Rect2(_box_start, _box_cur - _box_start).abs()
		_over.draw_rect(rect, Color(Lobby.GOLD, 0.16), true)
		_over.draw_rect(rect, Lobby.GOLD_BRIGHT, false, 2.0)

func _draw_face_arrow(cam: Camera3D, origin: Vector3, front: Vector3, length: float, col: Color, width: float) -> void:
	var tip := origin + front * length
	var wing := front.cross(Vector3.UP) * (length * 0.25)
	var marks := PackedVector2Array()
	for at: Vector3 in [origin, tip, tip - front * (length * 0.36) + wing, tip - front * (length * 0.36) - wing]:
		at.y = World.ground(at.x, at.z) + 0.12
		if cam.is_position_behind(at):
			return
		marks.append(cam.unproject_position(at))
	_over.draw_line(marks[0], marks[1], col, width)
	_over.draw_line(marks[2], marks[1], col, width)
	_over.draw_line(marks[3], marks[1], col, width)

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
	_over.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	_over.draw_polyline(pts, stroke, width, true)

func _draw_ground_rect(cam: Camera3D, r: Rect2, fill: Color, stroke: Color, width: float) -> void:
	var corners := [
		_world(r.position.x, r.position.y),
		_world(r.position.x + r.size.x, r.position.y),
		_world(r.position.x + r.size.x, r.position.y + r.size.y),
		_world(r.position.x, r.position.y + r.size.y),
	]
	var pts := PackedVector2Array()
	for c: Vector3 in corners:
		if cam.is_position_behind(c):
			return
		pts.append(cam.unproject_position(c))
	_over.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	_over.draw_polyline(pts, stroke, width, true)

func _tag(p: Vector2, words: String, bright: bool) -> Rect2:
	var size := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var rect := Rect2(p - Vector2(size.x / 2.0 + 6, 11), Vector2(size.x + 12, 19))
	for tries in 8:      # above whatever is written there already
		var under := (_tag_rects + _work_rects).filter(func(e: Array) -> bool: return e[1].intersects(rect))
		if under.is_empty():
			break
		rect.position.y = under[0][1].position.y - 20.0
	p.y = rect.position.y + 11.0
	_over.draw_rect(rect, Color(0.06, 0.05, 0.04, 0.90 if bright else 0.58))
	if bright:
		_over.draw_rect(rect, Lobby.GOLD_BRIGHT, false, 1.5)
	_over.draw_string(_font, p + Vector2(-size.x / 2.0, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Lobby.GOLD_BRIGHT if bright else Lobby.INK)
	return rect
