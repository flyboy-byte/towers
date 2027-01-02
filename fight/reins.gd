class_name Reins
extends CanvasLayer
# How a player at this computer leads the battle: box-select, number keys, a few
# orders, right-click to move or attack, right-drag to draw the line they will stand on:
# its length is their width and its angle the way they face. Move and Attack do the same with the left button.
# A company keeps its number all battle: a number never comes to mean somebody else.
# Every order travels the exact same war-room road and limits as an AI general.

const DO := [
	["Hold", "hold", "Stand ground; still fights anyone who comes close. Under arrows they get down behind shields and shoot back."],
	["Advance", "advance", "Walk forward in formation and fight."],
	["Fall back", "fall_back", "Give 9 m, then hold facing the enemy. Again for another 9 m."],
]
const SHOOTERS := ["archer", "crossbow", "javelin", "firepot", "ballista"]
const MORE := [
	["Fake retreat", "feign", "Pretend to flee ~6 s, then turn and charge pursuers (may scare nearby friends)."],
	["Withdraw & mend (once)", "withdraw", "Once a battle: call everyone back to rest and mend if unchased."],
]
const FORM_INFO := {
	"line": ["Line", "Two ranks; the standard fighting line."],
	"wall": ["Shield wall", "Shoulder to shoulder; shields/pikes protect, slow, won't break."],
	"loose": ["Spread out", "Wide gaps against arrows; weak to horses and melee."],
	"wedge": ["Wedge", "Pointed drive; best for riders charging through."],
	"ring": ["Ring", "Faces every way, shooters inside; for being surrounded."],
	"column": ["Column", "Three wide; moves quickly through a gap."],
	"roof": ["Shield roof", "Overhead shields stop arrows; slow, weak to heavy blows and fire."],
	"hedge": ["Spear hedge", "Deep pikes/spears; strong front, cannot turn quickly."],
	"checker": ["Checkerboard", "Blocks with gaps so fresh men can step forward."],
}
const TARGET_KINDS := [
	"archer", "crossbow", "ballista", "javelin", "firepot",
	"horse", "lancer", "knight",
	"shield", "pike", "spearman", "heavy_spear", "sword", "halberd", "axe", "berserker", "netman", "levy",
	"standard", "drummer", "sergeant", "surgeon", "carpenter",
]
const WHEN_OPTS := [
	["Now", {}, "Send as soon as the runner can leave."],
	["When arrived", {"arrived": true}, "Act after they finish their last move order."],
	["A way in opens", {"way_open": true}, "The keep: when the gate is down or a siege tower is at the wall."],
	["Enemy < 12 m", {"enemy_within": 12}, "Wait until an enemy is within 12 m."],
	["Enemy < 20 m", {"enemy_within": 20}, "Wait until an enemy is within 20 m."],
	["Enemy < 35 m", {"enemy_within": 35}, "Wait until an enemy is within 35 m."],
	["Enemy wavering", {"enemy_wavering": true}, "Wait until enemy morale starts breaking."],
	["In 10 s", {"rel_time": 10}, "Wait 10 battle seconds, then act."],
	["In 20 s", {"rel_time": 20}, "Wait 20 battle seconds, then act."],
	["In 30 s", {"rel_time": 30}, "Wait 30 battle seconds, then act."],
	["In 45 s", {"rel_time": 45}, "Wait 45 battle seconds, then act."],
	["After 20% lost", {"losses": 0.2}, "Wait until 20% of your army is lost."],
	["After 35% lost", {"losses": 0.35}, "Wait until 35% of your army is lost."],
	["After 50% lost", {"losses": 0.5}, "Wait until 50% of your army is lost."],
]
const MAX_ORDERS := 120
const ORDER_GAP := 0.5            # battle seconds between runners, as in the war room
const SHAPES := ["line", "wall", "hedge", "ring", "wedge", "loose", "column", "roof", "checker"]      # one press each; under Tactics

var game
var team := 0
var picked := {}                  # group names he has picked
var everyone := false             # the whole army; with neither this nor a pick, an order goes to no one
var man: Unit = null              # read-only soldier bio card when you click a man

var _groups := {}                 # group -> its button
var _group_order: Array[String] = []
var _chip_row: HBoxContainer
var _given := 0                   # orders given: after a few he needs no teaching
var _target_pick: OptionButton
var _wing_pick: OptionButton
var _when_pick: OptionButton
var _talk_row: HBoxContainer
var _talk_box: LineEdit
var _options: VBoxContainer      # everything behind Tactics
var panel: Control               # the order panel; speech sits above it
var _pointer := Vector2.ZERO      # where the hand is, finger or mouse
var _hov_foe: Unit = null        # the enemy a right-click would attack
var _riding := []                # orders whose runners are on the way
var _arrived := {}               # group -> [when, what happened to his order]
var _heard_order := {}           # company -> the last order that reached it
var _player_order := {}          # company -> the last order he gave that reached it
var _captain_order := {}         # company -> the last order its captain gave that reached it
var _feed_lbl: Label             # what his captains report, the same words an AI general reads
var _offer_row: HBoxContainer    # their offer, while it is open
var _offer_lbl: Label
var _offer_at := -100000
var _offer_words := ""

var _wait: Array = []             # orders whose runner has not left yet
var _free_at := 0.0               # battle time when the next runner may go
var _orders_left := MAX_ORDERS
var _target_tick := 0.0
var _busy := false
var _said := "":
	set(words):
		_said = words
		_said_at = Time.get_ticks_msec()
var _said_at := -100000
var _roll := {}                   # company -> how it stands, counted once a frame
var _alarms := {}                 # company in trouble -> [since when, why, last seen so]
var _marching := {}               # company told to move -> [when to look again, where it was]
var _freeable := 0                # prisoners a friend is standing beside
var _can_free := false            # ... that the picked companies could free
var _last_key := [0, -10000]      # the number last pressed, and when: twice looks at the company
var _view := {}                   # the view before he looked away, for V
var _view_at := -100000
var _r_foe: Unit = null           # whom the right button came down on
var _over: Control
var _font := ThemeDB.fallback_font

# Interaction state
var _drag_mode := ""              # "", "pan", "box", "line", "lead"
var _own := {}                    # companies he sent off on a job of their own: moving everyone else leaves them to it
var _marked := {}                 # while joining: the companies ticked to become one
var _wheel: OrderWheel
var _wheel_for := {}               # what the wheel was opened on: place, foe, own company
var _corner_menu: VBoxContainer
var _view_lbl: Label
var _path: Array[Vector3] = []    # where the pointer has been since the drag began
var _grab := ""                   # the company he took hold of
var _armed := ""                  # "move" or "attack": the next left press says where, or whom
var _shape := {}                  # company -> the shape last asked of it, for the next line he draws
var _pace := -1.0                 # the speed before he began to draw a line
var _box_start := Vector2.ZERO
var _box_cur := Vector2.ZERO
var _line_start := Vector3.INF
var _line_cur := Vector3.INF
var _for_drag: Array = []         # whom the drag began with; a later pick does not steal the order
var _answered := ""              # the company in trouble he was last shown
var _ordering := false            # true while that drag's order is being sent
var _r_press := Vector2.INF
var _hov_group := ""
var _banner_rects: Array = []     # [group_name, Rect2]

var board := OrderPanel.new(self)
var field := OrderField.new(self)
var sight := OrderSight.new(self)
var wording := OrderWords.new(self)
var hand := OrderHand.new(self)      # the mouse as strategy games have it, when he has chosen that

func _ready() -> void:
	layer = 6
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.lock_left_drag = true
	cam.lock_right_drag = true
	cam.pan_keys = true
	var stand := Vector3(0, 0, (-1.0 if team == 0 else 1.0) * (Land.gap() + 2.0))
	stand.y = World.ground(stand.x, stand.z)
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.65
	cam.dist = 44.0
	game.hud.hint("")
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(field._draw_over)
	game.command.arrived.connect(_on_arrived)
	add_child(_over)

	board._build_panel()
	stand = _field_stand(stand)
	cam.want = stand
	cam.focus = stand

# Attack was pressed: the next click on the field finishes the order
func _arm(what: String) -> void:
	if _armed == what:
		_armed = ""
		if what == "attack":
			_order({"do": "charge"})
		return
	_armed = what

func _form_up(form: String) -> void:
	_order({"do": "hold", "form": form})
	_remember(form)

func _remember(form: String) -> void:
	for name: String in _group_order:
		if everyone or picked.has(name):
			_shape[name] = form

# the shape a company stands in, or was last told to take
func _shape_of(name: String) -> String:
	if _shape.has(name):
		return _shape[name]
	for u: Unit in game.companies["%d:%s" % [team, name]].men:
		if u.alive() and u.form != "":
			return u.form
	return "line"

# the shape these men are best at: what most of them carry decides
func _fitting() -> String:
	var votes := {"wall": 0, "hedge": 0, "loose": 0, "wedge": 0}
	for name: String in _group_order:
		if not everyone and not picked.has(name):
			continue
		for u: Unit in game.companies["%d:%s" % [team, name]].men:
			if u.alive():
				votes["loose" if u.kind in SHOOTERS else ("wedge" if u.mounted else ("hedge" if u.kind in ["pike", "spearman"] else "wall"))] += 1
	var best := "wall"
	for f: String in votes:
		if votes[f] > votes[best]:
			best = f
	return best

# past the end of the line he can see, level with it, and into its side
func _go_round(way: float) -> void:
	var end := -INF
	var deep := 0.0
	var n := 0
	for u: Unit in game.men:
		if u.team != team and u.alive() and not u.safe and u.state != "flee" and game.command._seen(team, u):
			end = maxf(end, Command.across(team, u.position.x) * way)
			deep += Command.ahead(team, u.position.z)
			n += 1
	if n == 0:
		_said = "They cannot see anyone to go round."
		return
	_order({"do": "move", "side": snappedf(clampf((end + 9.0) * way, -World.half, World.half), 0.1),
		"ahead": snappedf(clampf(deep / n, 2.0 - World.edge, World.edge - 2.0), 0.1), "turn": roundi(-90.0 * way), "then": "charge"})
	_said = "Round their %s, then into them." % ("right" if way > 0.0 else "left")

# a button for every company, and for one that comes to the field later
func _enlist() -> void:
	var fresh := false
	for c in game.companies.values():
		if c.team != team or _groups.has(c.name):
			continue
		var name: String = c.name
		fresh = true
		_group_order.append(name)
		var b := CompanyCard.new(func() -> void:
			man = null
			_toggle(name, Look.touch() or Input.is_key_pressed(KEY_SHIFT)))
		b.raw = name
		b.join = func(who: String, into: String) -> void:
			_join([who], into)
		b.tooltip_text = "Pick this company. Shift+click adds it to those you have. Drag it onto another card to make the two one company. The bars are their heart, green to red, and their breath, blue."
		_chip_row.add_child(b)
		_groups[name] = b
	if fresh:
		board._rebuild_type_chips()
		_count()

# how each company stands: men who can obey, men running, prisoners
func _count() -> void:
	_roll.clear()
	for name: String in _group_order:
		var r := {"up": 0, "running": 0, "held": 0, "callable": 0, "shaken": 0, "morale": 0.0, "breath": 0.0, "mid": Vector3.ZERO, "kinds": {}, "why": ""}
		_roll[name] = r
		var c: Dictionary = game.companies.get("%d:%s" % [team, name], {})
		if c.is_empty():
			continue
		var away := Vector3.ZERO
		for u: Unit in c.men:
			if not u.alive():
				continue
			if u.safe or u.state == "yield":
				if game.accord.held.has(u):
					r.held += 1
					away += u.position
				continue
			var fleeing := u.state == "flee" and not u.feigning()
			if fleeing or u.state == "waver":
				r.shaken += 1
				r.callable += 0 if game.command.rallied.has(u) else 1
			if fleeing:
				r.running += 1
				away += u.position
				continue
			r.up += 1
			r.morale += u.morale
			r.breath += u.stamina
			r.mid += u.position
			r.kinds[u.kind] = int(r.kinds.get(u.kind, 0)) + 1
		if r.up:
			r.mid /= r.up
			r.morale /= r.up
			r.breath /= r.up
		elif r.running + r.held:
			r.mid = away / (r.running + r.held)
		if r.up and float(c.shaken) > game.clock:
			r.why = c.why
		elif r.up == 0 and r.running:
			r.why = "running"
		elif r.up >= 4 and FightNerve.hard_pressed(c, r.morale):
			r.why = "hard pressed"
		elif FightNerve.outnumbered(c, r.up):
			r.why = "%d against %d" % [r.up, c.coming]

func _slot(name: String) -> int:
	return _group_order.find(name) + 1

# "up", "running", "held" or "gone"
func _state(name: String) -> String:
	var r: Dictionary = _roll.get(name, {})
	if r.is_empty():
		return "gone"
	return "up" if r.up else ("running" if r.running else ("held" if r.held else "gone"))

# nothing open or picked, so Escape would leave the battle
func idle() -> bool:
	return _drag_mode == "" and _armed == "" and not _wheel.visible and not _options.visible and not _talk_row.visible and not everyone and picked.is_empty() and man == null

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if game and game.command and game.command.arrived.is_connected(_on_arrived):
		game.command.arrived.disconnect(_on_arrived)
	if game and game.cam:
		game.cam.lock_left_drag = false
		game.cam.lock_right_drag = false
		game.cam.pan_keys = false

func _herald(h: Array) -> void:
	_offer_at = -100000
	game.war.seat(team, "parley", {"kind": h[1], "message": h[0]}, func(ok: bool, data: Dictionary) -> void:
		_said = "The herald rides." if ok else str(data.get("error", "no connection")))

# the enemy has offered something: it lapses on its own, so count it down where he can answer
func offered(words: String) -> void:
	_offer_words = words
	_offer_at = Time.get_ticks_msec()

func _clear_pick() -> void:
	picked.clear()
	everyone = false
	man = null

func _pick_everyone() -> void:
	if everyone:      # again: those with a job of their own as well
		_own.clear()
	_clear_pick()
	everyone = true

func _pick_all_of_them() -> void:
	_own.clear()
	_clear_pick()
	everyone = true
	_said = "Everyone answers to your next order."

func _pick_by_type(kind: String, add: bool) -> void:
	man = null
	if not add or everyone:
		everyone = false
		picked.clear()
	for name: String in _group_order:
		if _roll[name].kinds.has(kind):
			picked[name] = true

func _own_names() -> Array:
	return _group_order.duplicate()

func _living_in(name: String) -> int:
	return int(_roll[name].up) if _roll.has(name) else 0

func _selected_stats() -> Dictionary:
	var out := {"men": 0, "shooters": false, "shaken": 0, "callable": 0}
	for name: String in _group_order:
		if not _told(name):
			continue
		var r: Dictionary = _roll[name]
		out.men += r.up
		out.shaken += r.shaken
		out.callable += r.callable
		for k: String in r.kinds:
			out.shooters = out.shooters or k in SHOOTERS
	return out

func _open_talk() -> void:
	_talk_row.visible = true
	_talk_box.grab_focus()

func _close_talk() -> void:
	_talk_row.visible = false
	_talk_box.release_focus()

func _send_talk() -> void:
	var clean := ""
	for i in _talk_box.text.length():
		var code := _talk_box.text.unicode_at(i)
		if code >= 32 and code != 127:
			clean += _talk_box.text[i]
	clean = clean.strip_edges().left(160)
	if clean == "":
		_said = "Write a short message first."
		return
	game.war.seat(team, "parley", {"kind": "talk", "message": clean}, func(ok: bool, data: Dictionary) -> void:
		if ok:
			_said = "The herald rides with your words."
			_talk_box.text = ""
			_close_talk()
		else:
			_said = str(data.get("error", "no connection")))

func _selected_target() -> String:
	var idx := _target_pick.selected
	if idx < 0 or idx >= _target_pick.item_count:
		return ""
	return str(_target_pick.get_item_metadata(idx))

const NAMES := ["Wat", "Hob", "Tom", "Perkin", "Alaric", "Odo", "Giles", "Hugh", "Ralf", "Adam", "Simon", "Piers", "Walter", "Edric", "Godwin", "Osbert", "Tancred", "Baldwin", "Emeric", "Fulk", "Gervase", "Harold", "Ivo", "Joscelin", "Lambert", "Miles", "Nicol", "Oswin", "Rainald", "Swithin", "Thurstan", "Warin", "Anselm", "Bertram", "Colin", "Drogo", "Everard"]
const OF := ["the Red", "of the Mill", "the Tall", "Smith", "of Ashby", "the Quiet", "Carter", "of the Ford", "the Younger", "Fletcher", "the Lame", "of Redmoor", "Cooper", "the Bold", "of the Wood", "Miller", "the Grey", "Thatcher", "of Millford"]

static func name_of(u: Unit) -> String:
	return "%s %s" % [NAMES[u.number % NAMES.size()], OF[(u.number * 7 + u.number / NAMES.size()) % OF.size()]]

# ---------------------------------------------------------------- the wheel
# Right-click: the orders that make sense for what he points at, round the mouse
func _open_wheel(mouse: Vector2) -> void:
	var foe := sight._unit_at(mouse, 1 - team)
	if foe and foe.hidden:
		foe = null
	var own := sight._own_at(mouse) if foe == null else ""
	if not everyone and picked.is_empty():
		if own == "" or _state(own) != "up":
			_said = "Pick your men first: click them or their card."
			return
		picked[own] = true
	var here := sight._ground(mouse)
	_wheel_for = {"mouse": mouse, "place": here, "foe": foe, "own": own if own != "" and not _told(own) else ""}
	var items: Array
	var words := "Go here"
	var shoots: bool = _selected_stats().shooters
	if foe:
		words = str(game.PLURAL.get(foe.kind, foe.kind)).capitalize()
		items = [["attack", "attack", "Attack", "Charge these men."]]
		if not everyone and not Siege.on:
			items.append(["right", "right", "Round right", "Walk round the right end of their line, then charge into its side."])
		items.append(["advance", "advance", "Advance", DO[1][2]])
		if shoots:
			items.append(["skirmish", "skirmish", "Shoot, back off", "Shooters stay 11 m or more away and shoot, giving ground if chased. Men who cannot shoot stand where they are."])
		items.append(["feign", "feign", "Fake retreat", "Pretend to run, then turn on whoever follows."])
		items.append(["fall_back", "fall_back", "Fall back", DO[2][2]])
		if not everyone and not Siege.on:
			items.append(["left", "left", "Round left", "Walk round the left end of their line, then charge into its side."])
	elif _wheel_for.own != "":
		words = wording._nice(own)
		items = [["guard", "guard", "Guard them", "Stay beside this company and take on whoever comes near it."],
			["relieve", "relieve", "Swap places", "This fresh company takes the place of your tired or losing men."],
			["pick", "pick", "Pick them", "Take hold of this company instead."]]
		if everyone:
			items = [items.back()]
	elif own != "":
		words = "Your men"
		items = [["hold", "hold", "Hold", DO[0][2]], ["shapes", "shapes", "Shape…", "How they stand, right where they are."],
			["advance", "advance", "Advance", DO[1][2]], ["rally", "rally", "Rally", "Call back men who run or lose heart, once for each man. Beside prisoners it frees them."],
			["feign", "feign", "Fake retreat", "Pretend to run, then turn on whoever follows."], ["withdraw", "withdraw", "Withdraw", MORE[1][2]],
			["fall_back", "fall_back", "Fall back", DO[2][2]]]
		if shoots:
			items.append(["skirmish", "skirmish", "Shoot, back off", "Shooters stay 11 m or more away and shoot, giving ground if chased. Men who cannot shoot stand where they are."])
	else:
		items = [["go", "go", "Go here", "Walk there. The captains choose how they stand."], ["shapes", "shapes", "Shape here…", "Go there and stand in a shape you choose."],
			["go_charge", "go_charge", "Go, then charge", "Walk to this place, then charge whoever is nearest."], ["advance", "advance", "Advance", DO[1][2]],
			["fall_back", "fall_back", "Fall back", DO[2][2]], ["hold", "hold", "Hold", "Stay where they are now."]]
	_wheel.show_at(mouse, items, _wheel_whens(), _when_pick.selected, words)

func _wheel_whens() -> Array:
	var out := []
	for pair: Array in [[0, "now"], [1, "arrived"], [4, "foe 20 m"], [6, "they waver"], [8, "in 20 s"], [12, "35% lost"]] + ([[2, "way in"]] if Siege.on else []):
		var i: int = pair[0]
		out.append([i, pair[1], "%s: %s" % [WHEN_OPTS[i][0], WHEN_OPTS[i][2]]])
	return out

func _from_wheel(what: String) -> void:
	var here: Vector3 = _wheel_for.place
	var go := {}
	if here != Vector3.INF:
		go = {"do": "move", "side": snappedf(clampf(Command.across(team, here.x), -World.half, World.half), 0.1),
			"ahead": snappedf(clampf(Command.ahead(team, here.z), 2.0 - World.edge, World.edge - 2.0), 0.1)}
	if what == "shapes":
		var items := []
		for f: String in SHAPES:
			items.append(["shape:" + f, f, FORM_INFO[f][0], FORM_INFO[f][1]])
		_wheel.show_at(_wheel_for.mouse, items, _wheel_whens(), _when_pick.selected, "Shape")
		return
	if what.begins_with("shape:"):
		var form := what.trim_prefix("shape:")
		if sight._own_at(_wheel_for.mouse) != "" or go.is_empty():
			_form_up(form)
		else:
			go.form = form
			_order(go)
			_remember(form)
		return
	match what:
		"go", "go_charge":
			if go.is_empty():
				return
			if what == "go_charge":
				go.then = "charge"
			_order(go)
		"attack":
			var foe = _wheel_for.foe
			if is_instance_valid(foe) and foe.alive():
				_order(sight.attack_on(foe))
			else:
				_order({"do": "charge"})
		"left": _go_round(-1.0)
		"right": _go_round(1.0)
		"guard", "relieve": _order({"do": what, "target": _wheel_for.own})
		"pick":
			_clear_pick()
			picked[_wheel_for.own] = true
		_: _order({"do": what})

# clicking the one company he already holds lets go of it
func _toggle_field(name: String, more: bool) -> void:
	if _armed == "join":      # joining is done on the cards, so a click among the men cannot do it
		return
	if not more and _armed == "" and not everyone and picked.size() == 1 and picked.has(name):
		_clear_pick()
	else:
		_toggle(name, more)

func _toggle(name: String, more: bool) -> void:
	if _state(name) == "gone":
		return
	if _armed == "join":
		if not _marked.erase(name) and _state(name) == "up":
			_marked[name] = true
		return
	if _armed in ["guard", "relieve"]:
		if not picked.has(name) and _state(name) == "up":
			var what := _armed
			_armed = ""
			_order({"do": what, "target": name})
		return
	if everyone:
		everyone = false
		picked.clear()
	if picked.has(name) and more:
		picked.erase(name)
	else:
		if not more:
			picked.clear()
		picked[name] = true

# A number whose company cannot answer lets go of the last pick, so that the next order
# goes to nobody rather than to whoever happened to be picked before.
func _pick_slot(at: int, more: bool) -> void:
	if at > _group_order.size():
		return
	var name := _group_order[at - 1]
	man = null
	if _state(name) == "gone":
		if not more:
			_clear_pick()
		_said = "%s: nobody left to command." % wording._title(name)
		return
	var now := Time.get_ticks_msec()
	var twice: bool = _last_key[0] == at and now - int(_last_key[1]) < 400
	_last_key = [at, now]
	if twice:
		if more:
			picked[name] = true
		else:
			_clear_pick()
			picked[name] = true
		_look(name)
	else:
		_toggle(name, more)
	if _state(name) == "running":
		_said = "%s is running. Only Rally can reach them." % wording._title(name) if _roll[name].callable else "%s is running, and has been rallied once already." % wording._title(name)
	elif _state(name) == "held":
		_said = "%s is held. A company beside them can free them with Rally." % wording._title(name)

# keep the view he is leaving, so V can put it back
func _keep_view() -> void:
	var cam: StoryCamera = game.cam
	if _view.is_empty() or Time.get_ticks_msec() - _view_at > 20000:
		_view = {"manual": cam.manual, "yaw": cam.yaw, "pitch": cam.pitch, "dist": cam.dist, "want": cam.want, "focus": cam.focus}
	_view_at = Time.get_ticks_msec()

# in the middle of what the rail leaves open, not half behind it
func _field_stand(at: Vector3) -> Vector3:
	var cam: StoryCamera = game.cam
	cam._pose()
	var seen := board.field()
	var vp := get_viewport().get_visible_rect()
	var metre := vp.size.y / (2.0 * cam.dist * tan(deg_to_rad(cam.fov / 2.0)))
	var right := cam.global_transform.basis.x
	right.y = 0.0
	if right.length_squared() > 0.0001:
		at -= right.normalized() * ((seen.get_center().x - vp.get_center().x) / maxf(metre, 1.0))
	at.y = World.ground(at.x, at.z)
	return at

# go and look at a company, keeping the way he was looking
func _look(name: String) -> void:
	var cam: StoryCamera = game.cam
	_keep_view()
	cam.manual = true
	cam.dist = clampf(cam.dist, 18.0, 34.0)
	cam.pitch = maxf(cam.pitch, 0.5)
	cam.want = _field_stand(_roll[name].mid)

# back to the view he left, the story camera included; with none, over his own army
func _look_back() -> void:
	var cam: StoryCamera = game.cam
	if _view.is_empty():
		cam.manual = true
		cam.yaw = 0.0 if team == 0 else PI
		cam.pitch = 0.65
		cam.dist = 44.0
		var stand := Vector3(0, 0, (-1.0 if team == 0 else 1.0) * (Land.gap() + 2.0))
		cam.want = _field_stand(stand)
		return
	for part: String in ["yaw", "pitch", "dist", "want", "manual"]:
		cam.set(part, _view[part])
	if _view.has("focus"):
		cam.focus = _view.focus
	_view = {}

# the newest trouble first; again for the next
func _trouble_names() -> Array:
	var names: Array = _alarms.keys()
	var named: String = wording._alert_company()
	if named != "" and named not in names and _state(named) == "up":
		names.append(named)
	names.sort_custom(func(a: String, b: String) -> bool:
		var at_a: float = float(_alarms[a][0]) if _alarms.has(a) else float(game.clock)
		var at_b: float = float(_alarms[b][0]) if _alarms.has(b) else float(game.clock)
		return at_a > at_b)
	return names

func _answer_trouble() -> void:
	var names := _trouble_names()
	if names.is_empty():
		_said = "No company is in trouble."
		return
	var urgent: String = wording._urgent()
	var name: String = urgent if urgent in names else str(names[0])
	if Time.get_ticks_msec() - _view_at < 20000:      # again: the next one
		name = names[(names.find(_answered) + 1) % names.size()]
	_answered = name
	_keep_view()      # looking never changes the pick; V puts the framing back even if they were already on screen
	if field._edge_of(_roll[name].mid) != Vector2.INF or game.cam.dist < 14.0:
		_look(name)
	var why: String = str(_alarms[name][1]) if _alarms.has(name) else wording._alert_word(name)
	_said = "%s: %s." % [wording._title(name), why]

func _watch_trouble() -> void:
	for name: String in _group_order:
		var r: Dictionary = _roll[name]
		var why: String = r.why
		if r.up + r.running < 3 or (why == "running" and r.callable == 0):
			why = ""      # nothing left to save, or nothing he could do
		if why == "":
			if r.up < 3 or game.clock - float(_alarms.get(name, [0.0, "", -9.0])[2]) > 3.0:      # not on and off with every step
				_alarms.erase(name)
		elif not _alarms.has(name):
			_alarms[name] = [game.clock, why, game.clock]
		else:
			_alarms[name][1] = why
			_alarms[name][2] = game.clock
	# told to march, and still where they stood: say why
	for name: String in _marching.keys():
		if game.clock < float(_marching[name][0]):
			continue
		var c: Dictionary = game.companies["%d:%s" % [team, name]]
		var left := 0.0
		var n := 0
		var busy := 0
		for u: Unit in c.men:
			if u.alive() and not u.safe and u.order == "move":
				left += Vector2(u.goal.x - u.position.x, u.goal.z - u.position.z).length()
				busy += 1 if u.state in ["duel", "strike", "laststand"] else 0
				n += 1
		if n and left / n > 4.0 and busy * 3 >= n and _roll[name].mid.distance_to(_marching[name][1]) < 1.5:
			_arrived[name] = [Time.get_ticks_msec(), "Locked in the fight"]
			_said = "%s has the order but is locked in the fight." % wording._title(name)
		_marching.erase(name)

# what stands for this company, and where a newer word to it has got to: "Holding · Rally on way"
func _receipt(name: String) -> String:
	var word := _word_on_way(name)
	var c: Dictionary = game.companies["%d:%s" % [team, name]]
	var men: Array = c.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe and u.state != "flee")
	var stay := men.filter(func(u: Unit) -> bool: return u.order == "hold" and u.told_ground != Vector3.INF).size() * 2 > men.size()
	var stands := "Holding" if stay else ""
	if not stay and word == "" and c.engaged == 0 and game.generals[team] is Captains and game.generals[team].has_choice(name) and men.all(func(u: Unit) -> bool: return u.order != "move"):
		stands = "There. Their captain decides"
	return stands + (" · " if stands and word else "") + word

func _word_on_way(name: String) -> String:
	for i in _wait.size():
		if name in _wait[i].who:
			return "Order staged" if game.speed <= 0.0 else "Runner leaves in %d s" % ceili(maxf(0.0, _free_at - game.battle_time()) + ORDER_GAP * i)
	for o: Dictionary in _riding:
		if name in o.who or "all" in o.who:
			return "Rally on way" if o.do == "rally" else "Runner on the way"
	var mark: Array = _arrived.get(name, [-10000, ""])
	if Time.get_ticks_msec() - int(mark[0]) < 2000:
		return mark[1]
	if picked.has(name):
		for o: Dictionary in game.command.rules[team]:
			if not o.done and not o.when.is_empty() and (name in o.who or "all" in o.who):      # armed: this will send them by itself
				return "%s %s" % [str(o.do).replace("_", " ").capitalize(), wording._fmt_when(o.when)]
	return ""

# let go of whatever the hand was drawing; nothing is ordered
func call_off() -> void:
	_drag_mode = ""
	_armed = ""
	_line_start = Vector3.INF
	_line_cur = Vector3.INF
	_path.clear()
	_r_press = Vector2.INF
	_r_foe = null
	_hov_foe = null
	if not _ordering:
		_for_drag = []
	hand.let_go()

func swap_controls() -> void:
	call_off()
	OrderHand.swap()
	_own.clear()
	hand._chain.clear()
	board._build_keys()
	_said = "Mouse: strategy-game style. Right-click goes, right-drag draws the line." if OrderHand.on() else "Mouse: one stroke. Draw to an enemy, or to where they should go."

func _who() -> Array:
	if not _for_drag.is_empty() and (_ordering or _drag_mode in ["line", "lead", "form"]):
		return _for_drag
	return ["all"] if everyone else picked.keys()

func _pinning() -> bool:
	return game.cam.pinned(_pointer if Look.touch() else get_viewport().get_mouse_position())

func _hold_drag() -> void:
	game.cam.unpin()
	_for_drag = ["all"] if everyone else picked.keys()

# is this company among those he is speaking to?
func _told(name: String) -> bool:
	return (not _own.has(name) or _state(name) != "up") if everyone else picked.has(name)

func _riders(name: String) -> bool:
	return _roll.has(name) and _roll[name].kinds.keys().any(func(k: String) -> bool: return k in Camp.RIDERS)

# Men sent off by themselves have a job of their own: horse always, foot when they go round, attack, or go far
# from the others. It ends with their next plain order, or when he calls everyone to hold or attack.
func _note_job(o: Dictionary) -> void:
	if OrderHand.on():      # there, everyone is everyone
		_own.clear()
		return
	if everyone:
		if o.do not in ["move", "rally"] and not (o.do == "hold" and o.has("form")):
			_own.clear()
		return
	if o.do == "join" or o.has("when"):
		return
	var rest := Vector3.ZERO
	var n := 0
	for name: String in _group_order:
		if not picked.has(name) and not _own.has(name) and _roll[name].up:
			rest += _roll[name].mid * _roll[name].up
			n += _roll[name].up
	for name: String in picked:
		var off: bool = n > 0 and o.do in ["move", "charge", "skirmish"] and (_riders(name) or o.has("via") or o.has("then"))
		if n > 0 and o.do == "move" and not off:
			off = Vector3(Command.across(team, float(o.side)), 0, Command.ahead(team, float(o.ahead))).distance_to(rest / n) > 16.0
		if off:
			_own[name] = true
		else:
			_own.erase(name)

# ---- companies into one: all of it on the bottom row, and never by accident.
# Join… turns the cards into boxes to tick, and only the button beside them does it. A card let go on another card does it at once.
func _join_start() -> void:
	if _armed == "join":
		_armed = ""
		return
	_marked.clear()
	if not everyone:
		for name: String in picked:
			if _state(name) == "up":
				_marked[name] = true
	_armed = "join"

func _biggest(names: Array) -> String:
	var big := ""
	for name: String in names:
		if big == "" or _roll[name].up > _roll[big].up:
			big = name
	return big

func _join_marked() -> void:
	if _marked.size() > 1:
		var into := _biggest(_marked.keys())
		_join(_marked.keys().filter(func(n: String) -> bool: return n != into), into)

func _join(who: Array, into: String) -> void:
	_armed = ""
	everyone = false
	picked.clear()
	for name: String in who:
		picked[name] = true
		_own.erase(name)
	_order({"do": "join", "target": into})
	picked = {into: true}

# does a new order to these replace a waiting one to those?
func _covers(new: Array, old: Array) -> bool:
	return "all" in new or ("all" not in old and old.all(func(n: String) -> bool: return n in new))

func _apply_extras(o: Dictionary) -> void:
	var verb := str(o.get("do", ""))
	if verb == "withdraw":
		o.erase("form")
		o.erase("target")
		o.erase("wing")
	else:
		if verb == "charge":
			if not o.has("target"):
				var t := _selected_target()
				if t != "":
					o["target"] = t
			if o.has("target") and not o.has("wing") and not o.has("side"):
				var w := str(_wing_pick.get_item_metadata(_wing_pick.selected))
				if w != "":
					o["wing"] = w
		elif verb not in ["guard", "relieve", "join"]:
			o.erase("target")
			o.erase("wing")
		else:
			o.erase("wing")
	var wi := _when_pick.selected if not o.has("when") else 0
	if wi > 0 and wi < WHEN_OPTS.size():
		var raw_when: Dictionary = WHEN_OPTS[wi][1]
		var w := {}
		if raw_when.has("rel_time"):
			w["time"] = roundi(game.battle_time() + float(raw_when.rel_time))
		else:
			w = raw_when.duplicate()
		o["when"] = w
		_when_pick.select(0)

# Strictly same road and limits as an AI general
func _order(o: Dictionary) -> void:
	o = o.duplicate()
	_apply_extras(o)
	o.who = ["all"] if o.get("do") == "withdraw" else _who()
	var had := _own.duplicate()
	_note_job(o)
	if everyone and not _own.is_empty() and o.do != "withdraw":
		var rest: Array = _group_order.filter(func(n: String) -> bool: return _told(n) and _state(n) != "gone")
		if rest and rest.size() <= 24:
			o.who = rest
	if o.who.is_empty():
		_own = had
		_said = "Pick a company first."
		return
	if o.do not in ["rally", "withdraw"] and _selected_stats().men == 0:
		_own = had
		_said = "They cannot hear that now: only Rally can bring them back."
		return
	# a newer order takes the place of a waiting one, but "later" never pushes out "now"
	var kept := _wait.filter(func(w: Dictionary) -> bool: return w.has("when") != o.has("when") or not _covers(o.who, w.who))
	if kept.size() >= 4:
		_own = had      # an order never given changes nobody's job
		_said = "Four orders are already waiting. Cancel one first."
		return
	_wait = kept
	hand.forget(o.who)
	_wait.append(o)
	preload("res://capture.gd").note_order(game, o)
	_given += 1
	_said = wording._fmt_order(o)

# He sees into a wood from above, but no more than an AI general is told of it: men lying in wait there show themselves
# when one of his is near enough to notice them (Command._seen).
# How slowly time runs while he draws an order, and under Slow: his choice, kept. 1 is not at all.
# Never between two people: one of them drawing would hold up the other.
static var _slow := -1.0
static func slow() -> float:
	if Lobby.leads[0] in [1, 2] and Lobby.leads[1] in [1, 2]:
		return 1.0
	if _slow < 0.0:
		var kept := ConfigFile.new()
		kept.load(OrderHand.KEPT)
		_slow = clampf(float(kept.get_value("time", "slow", 0.3)), 0.1, 1.0)
	return _slow

static func set_slow(to: float) -> void:
	_slow = clampf(to, 0.1, 1.0)
	var kept := ConfigFile.new()
	kept.load(OrderHand.KEPT)
	kept.set_value("time", "slow", _slow)
	kept.save(OrderHand.KEPT)

var _veiled := false
func _veil(on: bool) -> void:
	_veiled = on
	for u: Unit in game.men:
		if u.team != team:
			u.visible = u.state != "gone" and (not on or not u.hidden or not u.alive() or game.command._seen(team, u))

func _process(delta: float) -> void:
	visible = not game.over
	if game.over and _veiled:
		_veil(false)
	_enlist()
	_count()
	board._show_man()
	_over.queue_redraw()
	if game.over:
		return
	# time runs slowly while he draws a line, and goes back to what it was
	var draws := _drag_mode in ["line", "lead"] and _line_start != Vector3.INF and _line_cur != Vector3.INF and _line_start.distance_to(_line_cur) > 1.5
	draws = draws or _drag_mode == "form" and hand.dragging()
	hand.tick()
	draws = draws or _wheel.visible      # and while he looks at the wheel
	if draws and _pace < 0.0 and game.speed > slow():
		_pace = game.speed
		game.speed = slow()
	elif not draws and _pace >= 0.0:
		if is_equal_approx(game.speed, slow()):
			game.speed = _pace
		_pace = -1.0
	_target_tick -= delta
	if _target_tick <= 0.0:
		_target_tick = 0.5
		if Land.woods:
			_veil(true)
		if _options.visible:
			board._refresh_targets()
			board._tell_field()
		_freeable = game.accord.reachable(team).size()
		_can_free = _freeable > 0 and (everyone or not picked.is_empty()) and not game.accord.reachable(team, _who()).is_empty()
	_watch_trouble()
	# the picture holds still while he aims or plans
	# The view stays where he put it: only Shift, the wheel or a key moves it. Everything else he does with the mouse is for his men.
	var looking := _looks()
	Input.set_default_cursor_shape(Input.CURSOR_MOVE if looking else Input.CURSOR_ARROW)
	if _view_lbl:
		_view_lbl.add_theme_color_override("font_color", Look.col("mark") if looking else Look.col("ink"))
	if _drag_mode != "" or _armed != "" or game.speed <= 0.0:
		game.cam.hold(400)
	if _drag_mode not in ["line", "lead"]:
		sight._aim(get_viewport().get_mouse_position())
	elif not _pinning():
		# the camera may have moved under a still pointer: the free end is whatever is under it now, and the first point stays
		if not Look.touch():      # a finger sends its own events and leaves the mouse where it was
			_pointer = get_viewport().get_mouse_position()
		var at := sight._ground(_pointer)
		if at != Vector3.INF:
			_line_cur = at
			if _path.is_empty():
				_path.append(at)
			else:
				_path[-1] = at
		if _path.size() > 1:      # asked anew every frame, so that what is lit up is what letting go will attack
			_hov_foe = sight._meant(_pointer, _path)
	if OrderHand.on() and _drag_mode == "form" and not _pinning():
		var form_at := sight._ground(get_viewport().get_mouse_position())
		if form_at != Vector3.INF:
			hand._to = form_at
	var left := 25 - int((Time.get_ticks_msec() - _offer_at) / 1000)      # OFFER_LIFE in the war room
	_offer_row.visible = left > 0
	_offer_lbl.text = "Their offer: “%s” · %d s" % [_offer_words, left]
	var bt: float = game.battle_time()
	var paused: bool = game.speed <= 0.0
	if _wait and not _busy and not paused and bt >= _free_at and game.fighting:
		_busy = true
		var o: Dictionary = _wait.pop_front()
		game.war.seat(team, "order", o, func(ok: bool, data: Dictionary) -> void:
			_busy = false
			if ok:
				if data.has("orders_left"):
					_orders_left = int(data.orders_left)
				_free_at = game.battle_time() + float(data.get("next_order_in_seconds", ORDER_GAP))
				_said = wording._fmt_order(o)
				# the runner sets off now, not when the game next happens to ask the room
				game.war.report(game.command.report(0), game.command.report(1), game.battle_time(), game.accord.exchange_wire(), game.speed)
			else:
				var err := str(data.get("error", "no connection"))
				if "still out" in err or "is paused" in err:      # the room hears a moment late that he plays on
					_wait.push_front(o)
					_free_at = game.battle_time() + 0.6
				else:
					_said = err)
	board._show_panel(bt, paused)

# the companies an order was for, by the men who would hear it
func _heard_names(o: Dictionary) -> Array:
	var names: Array = []
	var who: Array = o.who if typeof(o.get("who", [])) == TYPE_ARRAY else [o.get("who", "")]
	for name: String in _group_order:
		var c: Dictionary = game.companies.get("%d:%s" % [team, name], {})
		for u: Unit in c.get("men", []):
			if u.alive() and game.command.listens(u, who):
				names.append(name)
				break
	return names

# an order got there, or did not: say so over the companies it was meant for
func _on_arrived(t: int, o: Dictionary, status: String, detail: String) -> void:
	if t != team:
		return
	var words := "Order received" if status == "ok" else ("Too late" if status == "stale" else "Not done")
	if status == "ok" and detail != "":
		words = detail
	if status != "ok":
		_said = "%s: %s (%s)" % [words, wording._fmt_order(o), detail]
	if o.do == "rally":
		words = "%s returned" % detail.get_slice(" ", 0) if status == "ok" and not detail.begins_with("0 ") else "nobody was running"
	var by := str(o.get("by", ""))
	for name: String in _heard_names(o):
		_arrived[name] = [Time.get_ticks_msec(), words]
		if status == "ok":
			_heard_order[name] = o
			if by == "captain":
				_captain_order[name] = o
			elif by in ["", "player"]:
				_player_order[name] = o
		if status == "ok" and o.do == "move":
			_marching[name] = [game.clock + 4.0, _roll[name].mid]
		else:
			_marching.erase(name)

# the orders on the road, and what the captains report
func _watch_runners() -> void:
	_riding = []
	for r: Array in game.command.runners:
		if r[1] == team:
			_riding.append(r[2])
	var heard: Array = game.command.heard[team]
	_feed_lbl.visible = not heard.is_empty()
	_feed_lbl.text = "\n".join(PackedStringArray(heard.slice(-3)))

# ---------------------------------------------------------------- world helpers

# he lets go: on an enemy they go for him, by the way he drew; on the ground they go there
func _let_go(at: Vector2) -> void:
	var prev := sight._line_order_preview()
	var foe := _hov_foe if is_instance_valid(_hov_foe) else sight._meant(at, _path)
	var turns := sight._turns_of(_path)
	_ordering = true
	call_off()
	if foe:
		_order(sight.attack_on(foe, turns))
	elif prev.has("order"):
		if prev.order.has("form"):
			_remember(prev.order.form)
		_order(prev.order)
	_ordering = false
	_for_drag = []

# ---------------------------------------------------------------- input
# is the mouse moving the view just now? Then it orders nobody
func _looks() -> bool:
	return _drag_mode == "pan" or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE) \
		or (_drag_mode == "" and Input.is_key_pressed(KEY_SHIFT) and get_viewport().gui_get_hovered_control() == null)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if _drag_mode != "":
			call_off()

# a drag finishes even over the panel: the GUI would otherwise eat the release or the cancel
func _input(event: InputEvent) -> void:
	if game.over or _drag_mode == "":
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_unhandled_input(event)
		if get_viewport().is_input_handled():
			return
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if game.over:
		return
	if event is InputEventMouse:
		_pointer = event.position
		if OrderHand.on():
			if hand.mouse(event):
				get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		if event.alt_pressed:
			match event.physical_keycode:
				KEY_1:
					game.speed = slow()
					get_viewport().set_input_as_handled()
					return
				KEY_2:
					game.speed = 1.0
					get_viewport().set_input_as_handled()
					return
				KEY_3:
					game.speed = 2.5
					get_viewport().set_input_as_handled()
					return
		# Number keys 1..9 pick living companies 1..9; 0 or ` picks Everyone
		var kc: int = event.physical_keycode
		if kc in [KEY_0, KEY_QUOTELEFT]:
			if _drag_mode not in ["line", "lead", "form"]:
				_pick_everyone()
			get_viewport().set_input_as_handled()
			return
		if kc >= KEY_1 and kc <= KEY_9:
			if _drag_mode not in ["line", "lead", "form"]:
				_pick_slot(kc - KEY_1 + 1, event.shift_pressed)
				game.cam.hold(2500)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_F2:
			swap_controls()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_T:      # every order that makes sense for what he points at
			call_off()
			_open_wheel(_pointer)
			get_viewport().set_input_as_handled()
			return
		match kc:
			KEY_MINUS, KEY_BRACKETLEFT:
				game.speed = slow()
			KEY_EQUAL:
				game.speed = 1.0
			KEY_BRACKETRIGHT:
				game.speed = 2.5
			KEY_F:
				_answer_trouble()
			KEY_V:
				_look_back()
			KEY_ESCAPE:
				if _wheel.visible:
					_wheel.close()
				elif _drag_mode != "":
					call_off()
				elif _corner_menu.visible:
					_corner_menu.visible = false
				elif _options.visible:
					_options.visible = false
				elif _armed != "":
					_armed = ""
				elif everyone or not picked.is_empty() or man != null:
					_clear_pick()
				else:
					return
			_:
				return
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		if _drag_mode in ["box", "pan"]:
			_box_cur = event.position
			if _drag_mode == "pan" and _box_start.distance_to(_box_cur) >= 8.0:
				game.cam.slide(event.relative, event.position)
			get_viewport().set_input_as_handled()
		elif _drag_mode in ["line", "lead"]:
			if _pinning():
				get_viewport().set_input_as_handled()
				return
			var at := sight._ground(event.position)
			if at != Vector3.INF:
				_line_cur = at
				if _path.is_empty() or _path[-1].distance_to(at) > 1.0:
					_path.append(at)
			if _drag_mode == "lead":
				_box_cur = event.position
				if _grab != "" and _box_start.distance_to(_box_cur) >= 8.0:
					_armed = ""
					# he took hold of men he had not picked; and with everyone picked, horse or men on their own job are meant alone
					if everyone and (_own.has(_grab) or _riders(_grab)) and _roll.values().any(func(r: Dictionary) -> bool: return r.up > 0 and not r.kinds.keys().any(func(k: String) -> bool: return k in Camp.RIDERS)):
						_clear_pick()
						picked[_grab] = true
					elif not everyone and not picked.has(_grab):
						_toggle(_grab, event.shift_pressed)
					_grab = ""
			get_viewport().set_input_as_handled()
		else:
			if everyone or not picked.is_empty():
				game.cam.hold(1500)
			var bg := sight._banner_at(event.position)
			if bg != "":
				_hov_group = bg
			else:
				var hu := sight._unit_at(event.position, team)
				_hov_group = hu.group if hu else ""
	elif event is InputEventMouseButton:
		var button: int = event.button_index
		# with men picked, the left button orders them just as the right one does, unless he presses on men of his own
		var some := everyone or not picked.is_empty()
		var by_hand: bool = button == MOUSE_BUTTON_LEFT and (_drag_mode == "line" if not event.pressed else (_drag_mode == "" and not event.shift_pressed and not event.alt_pressed
			and (_armed == "attack" or (some and _armed == "" and sight._own_at(event.position) == ""))))
		if by_hand:
			button = MOUSE_BUTTON_RIGHT
		if button == MOUSE_BUTTON_LEFT and not event.alt_pressed:
			if event.pressed and _drag_mode in ["line", "lead"]:      # the other button: think better of it
				call_off()
				_said = "Called off."
				get_viewport().set_input_as_handled()
			elif event.pressed:
				_drag_mode = "pan" if event.shift_pressed or Look.touch() else "box"
				_box_start = event.position
				_box_cur = event.position
				var mine := sight._own_at(event.position)
				var from := sight._ground(event.position)
				if mine != "" and not event.shift_pressed and _armed == "" and from != Vector3.INF:      # he has hold of his men
					_drag_mode = "lead"
					_grab = mine
					_line_start = from
					_line_cur = from
					_path.assign([from])
					_hold_drag()
				get_viewport().set_input_as_handled()
			elif _drag_mode == "lead" and _box_start.distance_to(event.position) >= 8.0:
				_let_go(event.position)
				get_viewport().set_input_as_handled()
			elif _drag_mode in ["box", "pan", "lead"]:
				if _drag_mode == "lead":
					call_off()
				var boxed := _drag_mode == "box"
				_drag_mode = ""
				if _box_start.distance_to(_box_cur) < 8.0:
					# Single click selects a whole company (plus read-only soldier bio card if directly on a man)
					var bg := sight._banner_at(event.position)
					if bg != "":
						man = null
						_toggle_field(bg, event.shift_pressed)
						if field._edge_of(_roll[bg].mid) != Vector2.INF:
							_look(bg)
					else:
						var hit := sight._unit_at(event.position, team)
						if hit:
							man = hit
							_toggle_field(hit.group, event.shift_pressed)
						else:
							var foe := sight._unit_at(event.position, 1 - team)
							if foe and not foe.hidden:
								man = foe
							elif not event.shift_pressed:
								_clear_pick()
				elif boxed:
					var rect := Rect2(_box_start, _box_cur - _box_start).abs()
					var cam: Camera3D = game.cam
					if everyone:
						_clear_pick()
					man = null
					for u: Unit in game.men:
						if u.team == team and u.alive() and u.state != "flee" and not cam.is_position_behind(u.position):
							if rect.has_point(cam.unproject_position(u.position + Vector3(0, 0.7, 0))):
								picked[u.group] = true
				get_viewport().set_input_as_handled()
		elif button == MOUSE_BUTTON_RIGHT and (_drag_mode == "lead" or (_drag_mode == "line" and event.pressed)):      # the other button: think better of it
			if event.pressed:
				call_off()
				_said = "Called off."
				get_viewport().set_input_as_handled()
		elif button == MOUSE_BUTTON_RIGHT:
			if event.pressed and event.shift_pressed:
				return
			if event.pressed and not some:
				_open_wheel(event.position)
				get_viewport().set_input_as_handled()
				return
			if event.pressed:
				if not by_hand:
					_armed = ""
				_r_press = event.position
				_r_foe = sight._meant(event.position)
				if _armed == "attack" and _r_foe == null:
					_r_foe = sight._foe_near(sight._ground(event.position))
					if _r_foe == null:
						_r_press = Vector2.INF
						_said = "Nobody there. Click nearer to an enemy."
						get_viewport().set_input_as_handled()
						return
				_hov_foe = _r_foe if everyone or not picked.is_empty() else null
				var at := sight._ground(event.position)
				if at != Vector3.INF:
					_drag_mode = "line"
					_line_start = at
					_line_cur = at
					_path.assign([at])
					_hold_drag()
				get_viewport().set_input_as_handled()
			elif _r_press != Vector2.INF:
				var dragged := _r_press.distance_to(event.position) > 18.0 and _armed != "attack"
				_r_press = Vector2.INF
				if dragged:
					_let_go(event.position)
				elif not by_hand:
					call_off()
					_open_wheel(event.position)
				else:
					var foe := _r_foe      # whom he pressed on, though they have run on since
					call_off()
					if is_instance_valid(foe) and foe.alive() and not foe.hidden:
						_order(sight.attack_on(foe))
					elif sight._ground(event.position) != Vector3.INF:
						var to := sight._ground(event.position)
						_order({
							"do": "move",
							"side": snappedf(clampf(Command.across(team, to.x), -World.half, World.half), 0.1),
							"ahead": snappedf(clampf(Command.ahead(team, to.z), 2.0 - World.edge, World.edge - 2.0), 0.1),
						})
				get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- drawing

