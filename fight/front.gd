class_name Front
extends CanvasLayer
# The front page: what do you want to do? A few big choices, each of which leads
# straight into its battle. The full start screen stays for setting things up by hand.
# Built from Look, so its appearance changes with the palette named there.

signal go(leads: Array)                  # set up and start as soon as everyone is ready
signal first_crossing(leads: Array, deploy_only: bool)
signal by_hand                           # the full start screen
signal war_wanted(what: Dictionary)      # a whole war: {"who", "size"} or {"resume"}

const AI := [["GPT Sol", 4], ["Claude Sonnet", 5], ["Claude Opus", 6], ["An AI I connect", 3]]
const ANYONE := [["The computer", 0]] + AI
const LORDS := ["Lady Aldith", "Baron Roderic", "Duke Osric", "Marshal Ines"]
const LEAD_A_WAR := [["Me", "me"], ["The computer", "computer"], ["GPT Sol", "sol"], ["Claude Sonnet", "sonnet"], ["Claude Opus", "opus"], ["An AI I connect", "agent"]]

static var seen := false        # already chosen; back with "Main menu"
static var going := false       # start by itself when everyone is ready
static var phone := false        # the game runs alone on a phone: no war room, so no AI generals yet
static var purse := 0           # credits asked for; 0 is whatever the war room says
static var land := 0            # 0: a different field each time
static var study := true        # true: AI sees your earlier battles; false: fresh opponent

var maps: Array = []
var labels: Array = []
var records := {}       # from the war room: what each lasting general has done
var meetings := {}
var saved := {}:                # the war put down earlier, if there is one
	set(v):
		if v != saved:
			saved = v
			if _at_home:
				home()
var _at_home := false
var _root: Control
var _veil: TextureRect
var _place: MarginContainer
var _scroll: ScrollContainer
var _frame: PanelContainer
var _left: VBoxContainer        # the facing page of an open book, or null
var _box: VBoxContainer         # where the choices are written
var _note: Label
var _current := Callable()      # draws the page we are on, again after the screen changes shape
var _compact := false
var _number := 0                # entries written in the table of contents so far
var _busy := false
var _rivals := [0, 0]
var _fc_rivals := [0, 0]
var _fc_deploy_only := true
var _lords := ["sol", "computer", "computer"]

func _ready() -> void:
	layer = 12
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = Look.theme()
	add_child(_root)
	# the battlefield and its drawn-up armies go on living behind the page
	_veil = TextureRect.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_root.add_child(_veil)
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(_scroll)
	_place = MarginContainer.new()
	_place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_place.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_top", "margin_bottom"]:
		_place.add_theme_constant_override(side, 12)
	_scroll.add_child(_place)
	_compact = Look.compact(_root.size)
	_root.resized.connect(_fit)
	_fit()
	home()

func _fit() -> void:
	var view := _root.size
	var compact := Look.compact(view)
	var shade := Gradient.new()
	var dark := Look.col("ground")
	# a book lies in the middle; the other looks stand to one side so the army shows
	var middle := compact or Look.shape() == "book"
	shade.offsets = PackedFloat32Array([0.0, 0.34, 0.75])
	shade.colors = PackedColorArray([Color(dark, 0.6), Color(dark, 0.4), Color(dark, 0.6)] if middle else [Color(dark, 0.9), Color(dark, 0.55), Color(dark, 0.05)])
	var picture := GradientTexture2D.new()
	picture.gradient = shade
	picture.width = 256
	picture.height = 4
	_veil.texture = picture
	_place.add_theme_constant_override("margin_left", 0 if middle else int(view.x * 0.05))
	if compact != _compact:
		_compact = compact
		if _current.is_valid():
			_current.call()
	else:
		_measure()

# the size of the book or case on this screen
func _measure() -> void:
	if not _frame:
		return
	var view := _root.size
	var open := _left != null
	_frame.custom_minimum_size = Vector2(minf(1040.0, view.x - 60.0), minf(660.0, view.y - 30.0)) if open else Vector2(minf(520.0, view.x - 24.0), 0)
	var middle := _compact or Look.shape() == "book"
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if middle else Control.SIZE_SHRINK_BEGIN
	_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# a clean page (or two)
func _clear() -> void:
	_at_home = false
	_busy = false
	_number = 0
	if _frame:
		_place.remove_child(_frame)
		_frame.queue_free()
	var spread := Look.spread(not _compact)
	_frame = spread.root
	_left = spread.left
	_box = spread.right
	_place.add_child(_frame)
	_scroll.scroll_vertical = 0
	_measure()
	_note = Look.label("", "small", "mark")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func say(words: String) -> void:
	_note.text = words

func _words(to: VBoxContainer, words: String, kind := "small", colour := "soft") -> Label:
	var l := Look.label(words, kind, colour, _root.size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	to.add_child(l)
	return l

# a page's heading: on the facing page when the book is open. Returns that page.
func _head(title: String, under := "") -> VBoxContainer:
	var to := _left if _left else _box
	_words(to, title, "title", "title")
	if under != "":
		_words(to, under)
	to.add_child(Look.divider())
	return to

func _gap(to: VBoxContainer) -> void:
	var g := Control.new()
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	to.add_child(g)

func _choice(words: String, under: String, what: Callable, lead := false) -> Button:
	if Look.shape() == "book":
		_number += 1
		return Look.entry(words, under, _number, what, lead)
	return Look.choice(words, under, what, "lead" if lead else "plate")

func _big(words: String, under: String, what: Callable, lead := false) -> void:
	_box.add_child(_choice(words, under, what, lead))

# the one button that starts a battle
func _start(to: VBoxContainer, words: String, under: String, what: Callable) -> void:
	to.add_child(Look.choice(words, under, what, "lead"))

func _row(parts: Array, to: VBoxContainer = null) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", Look.GAP.gap)
	for p: Control in parts:
		r.add_child(p)
	(to if to else _box).add_child(r)
	return r

func _march(then: Callable) -> void:
	Look.cue("march", self)
	then.call()

# the facing page of the front: the title, and a small painting of two hosts meeting
func _title_page() -> void:
	_gap(_left)
	_words(_left, "Here beginneth the book of", "small", "mark")
	_words(_left, "Towers", "display", "title")
	var painting := Control.new()
	painting.custom_minimum_size = Vector2(0, 230)
	painting.draw.connect(func() -> void:
		var w := minf(painting.size.x, 340.0)
		var frame := Rect2((painting.size.x - w) / 2.0, 8, w, 210)
		painting.draw_rect(frame, Look.col("plate"))
		painting.draw_rect(frame, Look.col("gold"), false, 5.0)
		painting.draw_rect(frame.grow(7), Look.col("plate_edge"), false, 1.5)
		var mid := frame.get_center()
		for side in 2:
			var flip := -1.0 if side == 0 else 1.0
			painting.draw_line(mid + Vector2(-flip * 62, 70), mid + Vector2(flip * 40, -84), Look.col("plate_edge"), 4.0, true)
			var pennon := mid + Vector2(flip * 40, -84)
			painting.draw_colored_polygon(PackedVector2Array([pennon, pennon + Vector2(flip * 54, 10), pennon + Vector2(-flip * 9, 24)]), Look.col("red" if side == 0 else "blue"))
		for side in 2:
			var flip := -1.0 if side == 0 else 1.0
			Look.Banner.paint(painting, LORDS[side], mid + Vector2(flip * 66 - 44, -44), 88.0, side))
	_left.add_child(painting)
	_words(_left, "Of those who met upon the field,\nand what came of it.")
	_gap(_left)

func home() -> void:
	_current = home
	_clear()
	_at_home = true
	if _left:
		_title_page()
		_words(_box, "The table of contents", "small", "mark")
	else:
		_words(_box, "Towers", "display", "title")
		_box.add_child(Look.divider())
	var going_on := not phone and not saved.is_empty()
	if going_on:
		_big("Continue war", _saved_summary(), func() -> void: _start_war({"resume": true}), true)
	_big("Quick battle", "You against the computer: buy, place, lead", func() -> void: _march(func() -> void: go.emit([1, 0])), not going_on)
	# AI generals, wars and friends' seats live in the computer's war room, which a phone alone has not got
	if phone:
		_big("Watch a battle", "The computer on both sides", func() -> void: _march(func() -> void: go.emit([0, 0])))
	else:
		_big("Challenge an AI", "GPT Sol, Claude, or any AI you connect", _pick_rival)
		_big("Watch a battle", "Computer or AI generals on both sides", _pick_two)
	_big("First Crossing", "3,000 credits at the ford, secret plans", _first_crossing)
	if not phone:
		_big("A whole war", "A new war of 2 to 4 lords" if going_on else "2 to 4 lords: letters, pacts, every battle fought", _war)
		_big("Place armies by hand", "Friends, your own AI, armies, field, size", func() -> void: by_hand.emit())
	_gap(_box)
	_box.add_child(Look.divider())
	var where := Look.options(["A different field each time"] + labels, func(i: int) -> void: land = i)
	where.select(mini(land, labels.size()))
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sums := Lobby.PURSES
	var much := Look.options(sums.map(func(n: int) -> String: return "%d credits" % n), func(i: int) -> void: purse = sums[i])
	much.select(maxi(0, sums.find(purse if purse else Lobby.purse)))
	much.clip_text = false
	_row([where, much, Look.button("Quit", func() -> void: get_tree().quit(), "back", 70)])
	_box.add_child(_note)
	_words(_box, "Version " + str(ProjectSettings.get_setting("application/config/version")))
	Look.enter(_box.get_children())

func _back(to: VBoxContainer = null) -> void:
	_row([Look.button("Back", home, "back", 110)], to)

func _pick_rival() -> void:
	_current = _pick_rival
	_clear()
	var head := _head("Who do you fight?", "Your rival plans while you place your men")
	var mode := Look.options(["Studied opponent (knows your earlier battles)", "Fresh opponent (shown no earlier battles)"], func(i: int) -> void:
		study = i == 0)
	mode.select(0 if study else 1)
	mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row([mode], head)
	if _left:
		_gap(_box)
	for a: Array in AI:
		var lead_id: int = a[1]
		var pick := _choice(a[0], _about(lead_id), func() -> void:
			if _busy:
				return
			_busy = true
			_march(func() -> void: go.emit([1, lead_id])))
		_row([Look.banner(a[0], 42), pick])
		var past := str(records.get(str(Look.Banner.PLAYERS.get(a[0], "")), ""))
		if past != "":
			_words(_box, past)
	_box.add_child(_note)
	if _left:
		_gap(_box)
		_gap(_left)
	_back(head)
	Look.enter(_box.get_children())

func _names(of: Array) -> Array:
	return of.map(func(a: Array) -> String: return a[0])

# what is true of each kind of general
func _about(who: int) -> String:
	if who == 0:
		return "Scripted, costs nothing"
	if who == 1:
		return "You buy, place and lead"
	if who == 3:
		return "Any MCP client or local model"
	return "Uses your Codex plan" if who == 4 else "Uses your Claude plan"

# one general under arms: shield, name, what he is, and who else it could be
func _general(of: Array, chosen: Array, i: int, credits: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pick: Array = of[mini(chosen[i], of.size() - 1)]
	var arms := Look.banner(pick[0], 110 if _left else 58)
	arms.field = i      # red against blue, whoever they are
	column.add_child(Look.label("The red host" if i == 0 else "The blue host", "small", "red" if i == 0 else "blue"))
	column.add_child(arms)
	var name := Look.label(pick[0], "title" if _left else "head", "title")
	name.clip_text = true
	column.add_child(name)
	var about := Look.label(_about(pick[1]), "small", "soft")
	about.clip_text = true
	column.add_child(about)
	var past := Look.label("", "small", "soft")
	past.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(past)
	_tell_past(past, pick, of, chosen, i)
	var o := Look.options(_names(of), func(n: int) -> void:
		chosen[i] = n
		_tell_past(past, of[n], of, chosen, i)
		arms.who = of[n][0]
		name.text = of[n][0]
		about.text = _about(of[n][1]))
	o.select(mini(chosen[i], of.size() - 1))
	column.add_child(o)
	if _left:
		column.add_child(Look.divider())
		column.add_child(Look.label("Purse for this day: %d credits" % credits, "body", "ink"))
		column.add_child(Look.divider())
	return column

# the record of the general picked, and under the second how the two last met; nothing for a newcomer
func _tell_past(label: Label, pick: Array, of: Array, chosen: Array, i: int) -> void:
	var cid := str(Look.Banner.PLAYERS.get(pick[0], ""))
	var words := str(records.get(cid, ""))
	var pair := [cid, str(Look.Banner.PLAYERS.get(of[mini(chosen[1 - i], of.size() - 1)][0], ""))]
	pair.sort()
	if i == 1 and meetings.has("|".join(pair)):
		words += ("\n" if words != "" else "") + str(meetings["|".join(pair)])
	label.text = words
	label.visible = words != ""

# two generals face to face: a page each when the book is open
func _versus(title: String, of: Array, chosen: Array, credits: int) -> void:
	if not _left:
		_words(_box, title, "title", "title")
		var middle := VBoxContainer.new()
		middle.alignment = BoxContainer.ALIGNMENT_CENTER
		middle.add_child(Look.seal("v", 52))
		_row([_general(of, chosen, 0, credits), middle, _general(of, chosen, 1, credits)])
		return
	_words(_left, title, "title", "title")
	_left.add_child(_general(of, chosen, 0, credits))
	_words(_box, "against", "title", "mark")
	_box.add_child(_general(of, chosen, 1, credits))
	# the seal sits across the binding
	var over := MarginContainer.new()
	over.add_theme_constant_override("margin_top", 120)
	over.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(Look.seal("v", 76))
	_frame.add_child(over)

func _first_crossing() -> void:
	_current = _first_crossing
	_clear()
	var choices := [["Scripted rival", 0], ["Me", 1]] + (AI if not phone else [])
	_versus("First Crossing", choices, _fc_rivals, Duel.PRESET_CREDITS)
	var foot := _left if _left else _box
	if _left:
		_gap(_left)
		_gap(_box)
	_words(foot, "At the Ford (medium). Both plans stay hidden until both are locked.")
	var dep := Look.options(["Deployment-only (0 model calls after lock)", "Live orders allowed"], func(i: int) -> void: _fc_deploy_only = i == 0)
	dep.select(0 if _fc_deploy_only else 1)
	dep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row([dep])
	_start(_box, "Start First Crossing", "Plans, a short reveal you can pause or skip, then battle", func() -> void:
		var r0: int = choices[mini(_fc_rivals[0], choices.size() - 1)][1]
		var r1: int = choices[mini(_fc_rivals[1], choices.size() - 1)][1]
		_march(func() -> void: first_crossing.emit([r0, r1], _fc_deploy_only)))
	_box.add_child(_note)
	_back(foot)
	Look.enter(_box.get_children())

func _pick_two() -> void:
	_current = _pick_two
	_clear()
	_versus("Watch a battle", ANYONE, _rivals, purse if purse else Lobby.purse)
	var foot := _left if _left else _box
	if _left:
		_gap(_left)
		_gap(_box)
	_words(foot, "%s. Begins as soon as both have a plan." % (labels[land - 1] if land > 0 and land <= labels.size() else "A different field each time"))
	_start(_box, "Start", "", func() -> void: _march(func() -> void: go.emit([ANYONE[_rivals[0]][1], ANYONE[_rivals[1]][1]])))
	_box.add_child(_note)
	_back(foot)
	Look.enter(_box.get_children())

func _saved_summary() -> String:
	var s := int(saved.get("season", 1))
	var max_s := int(saved.get("seasons", 10))
	var parts: Array[String] = []
	var places_d: Dictionary = saved.get("places", {}) if typeof(saved.get("places")) == TYPE_DICTIONARY else {}
	var who_d: Dictionary = saved.get("who", {}) if typeof(saved.get("who")) == TYPE_DICTIONARY else {}
	var names_a: Array = saved.get("names", []) if typeof(saved.get("names")) == TYPE_ARRAY else []
	for raw_n in names_a:
		var n := str(raw_n)
		var short_n := n.get_slice(" ", 1) if " " in n else n
		var pl := int(places_d.get(n, 0))
		var ld := str(who_d.get(n, "computer"))
		parts.append("%s %d (%s)" % [short_n, pl, "Me" if ld == "me" else ld])
	var head := "Season %d of %d" % [s, max_s]
	return head + (" · " + ", ".join(parts) if not parts.is_empty() else " · %d lords" % int(saved.get("lords", 2)))

func _war() -> void:
	_current = _war
	_clear()
	var head := _head("A whole war", "2 to 4 lords: letters, pacts, and every battle fought out")
	if saved:
		head.add_child(_choice("Continue war", _saved_summary(), func() -> void: _start_war({"resume": true})))
	if _left:
		_gap(_left)
		_gap(_box)
	for i in _lords.size():
		var o := Look.options(_names(LEAD_A_WAR), func(n: int) -> void: _lords[i] = LEAD_A_WAR[n][1])
		o.select(LEAD_A_WAR.map(func(a: Array) -> String: return a[1]).find(_lords[i]))
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name := Look.label(LORDS[i], "body", "ink")
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name.custom_minimum_size = Vector2(132, 0)
		_row([Look.banner(LORDS[i], 30), name, o])
	var more := Look.button("Another lord", func() -> void:
		_lords.append("computer")
		_war())
	more.disabled = _lords.size() >= 4
	var fewer := Look.button("One less", func() -> void:
		_lords.pop_back()
		_war())
	fewer.disabled = _lords.size() <= 2
	_row([more, fewer])
	_start(_box, "Start a new war", "Pick Me to rule a lord, or watch" + ("; replaces the saved one" if saved else ""), func() -> void: _start_war({"who": _lords.duplicate(), "size": "medium"}))
	_box.add_child(_note)
	if _left:
		_gap(_box)
	_back(head)

func _start_war(what: Dictionary) -> void:
	say("Calling the lords together…")
	Look.cue("march", self)
	war_wanted.emit(what)

func _unhandled_input(event: InputEvent) -> void:
	# nothing behind this page hears a key
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			if _at_home:
				get_tree().quit()
			else:
				home()
		get_viewport().set_input_as_handled()
