class_name Front
extends CanvasLayer
# The front page: what do you want to do? A few big choices, each of which leads
# straight into its battle. The full start screen stays for setting things up by hand.

signal go(leads: Array)                  # set up and start as soon as everyone is ready
signal first_crossing(leads: Array, deploy_only: bool)
signal by_hand                           # the full start screen
signal war_wanted(what: Dictionary)      # a whole war: {"who", "size"} or {"resume"}

const AI := [["GPT Sol", 4], ["Claude Sonnet", 5], ["Claude Opus", 6]]
const ANYONE := [["The computer", 0], ["GPT Sol", 4], ["Claude Sonnet", 5], ["Claude Opus", 6]]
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
var saved := {}:                # the war put down earlier, if there is one
	set(v):
		if v != saved:
			saved = v
			if _at_home:
				home()
var _at_home := false
var _box: VBoxContainer
var _note: Label
var _busy := false
var _rivals := [0, 0]
var _fc_rivals := [0, 0]
var _fc_deploy_only := true
var _lords := ["sol", "computer", "computer"]

func _ready() -> void:
	layer = 12
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.03, 0.02, 0.55)
	add_child(dim)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var card := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER_DEEP
	s.border_color = Lobby.GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", s)
	middle.add_child(card)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(520, 0)
	_box.add_theme_constant_override("separation", 9)
	card.add_child(_box)
	home()

func _clear(title: String) -> void:
	_at_home = false
	_busy = false
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var t := Camp.text(title, 34, Lobby.GOLD_BRIGHT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(t)
	_note = Camp.text("", 14, Lobby.STATUS_WAIT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func say(words: String) -> void:
	_note.text = words

func _big(words: String, under: String, what: Callable) -> void:
	var b := Camp.button("%s\n%s" % [words, under], what)
	b.custom_minimum_size = Vector2(0, 62)
	b.add_theme_font_size_override("font_size", 17)
	_box.add_child(b)

func _row(parts: Array) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", 10)
	for p: Control in parts:
		r.add_child(p)
	_box.add_child(r)
	return r

func home() -> void:
	_clear("TOWERS")
	_at_home = true
	_big("First Crossing", "3,000 credits at the ford · secret plans · 10 s reveal", _first_crossing)
	_big("Fight the computer", "You buy and place an army, then lead it", func() -> void: go.emit([1, 0]))
	if phone:
		# AI generals, wars and friends' seats live in the computer's war room
		_big("Watch a battle", "The computer on both sides", func() -> void: go.emit([0, 0]))
	else:
		_big("Fight an AI general", "Against GPT Sol or Claude; uses your own plan with them", _pick_rival)
		_big("Watch a battle", "The computer or AI generals on both sides", _pick_two)
		if saved:
			_big("Continue war", _saved_summary(), func() -> void: _start_war({"resume": true}))
		_big("A whole war", "Start a new short war (or long) with 2 to 4 lords" if saved else "2 to 4 lords, letters, pacts, and every battle fought out", _war)
		_big("Set it up myself", "Friends, your own AI, armies, field, size", func() -> void: by_hand.emit())
	var where := Camp.choice(["A different field each time"] + labels, func(i: int) -> void: land = i)
	where.select(mini(land, labels.size()))
	var sums := Lobby.PURSES
	var much := Camp.choice(sums.map(func(n: int) -> String: return "%d credits" % n), func(i: int) -> void: purse = sums[i])
	much.select(maxi(0, sums.find(purse if purse else Lobby.purse)))
	_row([where, much, Camp.button("Quit", func() -> void: get_tree().quit())])
	_box.add_child(_note)

func _back() -> Button:
	return Camp.button("Back", home, 90)

func _war_url() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--war="):
			return a.trim_prefix("--war=")
	return ""

func _send_study(then: Callable = Callable()) -> void:
	var url := _war_url()
	if url == "":
		if then.is_valid():
			then.call()
		return
	var r := HTTPRequest.new()
	r.timeout = 5.0
	add_child(r)
	r.request_completed.connect(func(_res: int, _code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		r.queue_free()
		if then.is_valid():
			then.call())
	var err := r.request(url + "/api/host/about", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"study": study}))
	if err != OK:
		r.queue_free()
		if then.is_valid():
			then.call()

func _pick_rival() -> void:
	_clear("WHO DO YOU FIGHT?")
	var mode := Camp.choice(["Studied opponent (knows your earlier battles)", "Fresh opponent (fair match)"], func(i: int) -> void:
		study = i == 0
		_send_study())
	mode.select(0 if study else 1)
	_row([mode])
	for a: Array in AI:
		var lead_id: int = a[1]
		_big(a[0], "Plans while you place your men", func() -> void:
			if _busy:
				return
			_busy = true
			_send_study(func() -> void: go.emit([1, lead_id])))
	_box.add_child(_note)
	_row([_back()])

func _names(of: Array) -> Array:
	return of.map(func(a: Array) -> String: return a[0])

func _first_crossing() -> void:
	_clear("FIRST CROSSING")
	var sub := Camp.text("Ford (medium) · 3,000 credits each · both plans hidden until locked", 13, Lobby.INK_MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(sub)
	var choices := [["Scripted rival", 0], ["Me", 1]] + (AI if not phone else [])
	var picks := []
	for i in 2:
		var o := Camp.choice(_names(choices), func(n: int) -> void: _fc_rivals[i] = n)
		o.select(mini(_fc_rivals[i], choices.size() - 1))
		picks.append(o)
	_row([picks[0], Camp.text("against", 15), picks[1]])
	var dep := Camp.choice(["Deployment-only (0 model calls after lock)", "Live orders allowed"], func(i: int) -> void: _fc_deploy_only = i == 0)
	dep.select(0 if _fc_deploy_only else 1)
	_row([dep])
	_big("Start First Crossing", "Secret plans → 10 s skippable reveal → battle", func() -> void:
		var r0: int = choices[mini(_fc_rivals[0], choices.size() - 1)][1]
		var r1: int = choices[mini(_fc_rivals[1], choices.size() - 1)][1]
		first_crossing.emit([r0, r1], _fc_deploy_only))
	_box.add_child(_note)
	_row([_back()])

func _pick_two() -> void:
	_clear("WHO FIGHTS WHOM?")
	var picks := []
	for i in 2:
		var o := Camp.choice(_names(ANYONE), func(n: int) -> void: _rivals[i] = n)
		o.select(_rivals[i])
		picks.append(o)
	_row([picks[0], Camp.text("against", 15), picks[1]])
	_big("Start", "Begins as soon as both have a plan", func() -> void: go.emit([ANYONE[_rivals[0]][1], ANYONE[_rivals[1]][1]]))
	_box.add_child(_note)
	_row([_back()])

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
	_clear("A WHOLE WAR")
	if saved:
		_big("Continue war", _saved_summary(), func() -> void: _start_war({"resume": true}))
	for i in _lords.size():
		var o := Camp.choice(_names(LEAD_A_WAR), func(n: int) -> void: _lords[i] = LEAD_A_WAR[n][1])
		o.select(LEAD_A_WAR.map(func(a: Array) -> String: return a[1]).find(_lords[i]))
		var name := Camp.text(LORDS[i], 16)
		name.custom_minimum_size = Vector2(150, 0)
		_row([name, o])
	var more := Camp.button("Another lord", func() -> void:
		_lords.append("computer")
		_war())
	more.disabled = _lords.size() >= 4
	var fewer := Camp.button("One less", func() -> void:
		_lords.pop_back()
		_war())
	fewer.disabled = _lords.size() <= 2
	_row([more, fewer])
	_big("Start a new war", "Pick Me to rule a lord on the map, or watch" + ("; replaces the saved one" if saved else ""), func() -> void: _start_war({"who": _lords.duplicate(), "size": "medium"}))
	_box.add_child(_note)
	_row([_back()])

func _start_war(what: Dictionary) -> void:
	say("Calling the lords together…")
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
