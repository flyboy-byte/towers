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
	["Fall back", "fall_back", "Give ground while facing the enemy, then hold."],
]
const SHOOTERS := ["archer", "crossbow", "javelin", "firepot", "ballista"]
const MORE := [
	["Fake retreat", "feign", "Pretend to flee ~6 s, then turn and charge pursuers (may scare nearby friends)."],
	["Withdraw & mend (once)", "withdraw", "Once a battle: call everyone back to rest and mend if unchased."],
]
const HERALD := [
	["Accept their offer", "accept", "Accept the enemy's open offer (ends the battle)."],
	["Refuse it", "refuse", "Turn down the enemy's open offer."],
	["Let my men walk away", "ask_quarter", "Offer them the field if your men may leave alive."],
	["Lay down your arms!", "demand_surrender", "Demand the enemy surrender now."],
	["Truce?", "offer_truce", "Offer to end the battle with no winner."],
	["We yield", "yield", "Surrender immediately (no reply needed)."],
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
const WINGS := [
	["Any wing", "", "Attack the target wherever they are."],
	["Left", "left", "Attack only the enemy left wing (as you see it)."],
	["Centre", "centre", "Attack only the enemy centre."],
	["Right", "right", "Attack only the enemy right wing (as you see it)."],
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
const SPEEDS := [
	["Pause", 0.0, "Freeze the battle and runner cooldowns (Space)."],
	["Slow", 0.3, "0.3× speed (- or Alt+1)."],
	["Normal", 1.0, "Normal speed (= or Alt+2)."],
	["Fast", 2.5, "2.5× speed (] or Alt+3)."],
]
const MAX_ORDERS := 40
const ORDER_GAP := 8.0            # battle seconds between runners, as in the war room
const KEYS_TIP := "Drag your men: take them there, by the way you draw (onto an enemy: attack) · Drag the ground: move the view · Shift+drag: box your men · 1-9: a company, twice to look at it · F: whoever is in trouble · V: back to your view · Right-click: move or attack (Ctrl: always move) · Right-drag: draw their line, at any angle · Q/E: turn · C: story camera · Tab: plans"
const SHAPES := ["line", "wall", "hedge", "ring", "wedge", "loose"]      # one press each; under Tactics

var game
var team := 0
var picked := {}                  # group names he has picked
var everyone := false             # the whole army; with neither this nor a pick, an order goes to no one
var man: Unit = null              # read-only soldier bio card when you click a man

var _card: PanelContainer
var _who_is: Label
var _feels: Label
var _bars: Array[ProgressBar] = []
var _groups := {}                 # group -> its button
var _group_order: Array[String] = []
var _type_btns := {}              # kind -> button
var _type_row: HBoxContainer
var _chip_row: HBoxContainer
var _all: Button
var _sel_lbl: Label
var _note: Label
var _orders_lbl: Label
var _runner_bar: ProgressBar
var _runner_lbl: Label
var _waiting_row: HBoxContainer
var _waiting_lbl: Label
var _cancel_wait_btn: Button
var _skirmish_btn: Button
var _rally_btn: Button
var _form_pick: OptionButton
var _target_pick: OptionButton
var _wing_wrap: HBoxContainer
var _wing_pick: OptionButton
var _when_pick: OptionButton
var _guard_menu: PopupMenu
var _relieve_menu: PopupMenu
var _talk_row: HBoxContainer
var _talk_box: LineEdit
var _speed_btns: Array[Button] = []
var _main_btns: Array[Button] = []
var _options: VBoxContainer      # everything behind Tactics
var _more_btn: Button
var panel: Control               # the order panel; speech sits above it
var _hov_foe: Unit = null        # the enemy a right-click would attack
var _riding := []                # orders whose runners are on the way
var _arrived := {}               # group -> [when, what happened to his order]
var _field_lbl: Label            # what he can see of them, and what is killing his men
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
var _alarms := {}                 # company in trouble -> [since when, why]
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
var _path: Array[Vector3] = []    # where the pointer has been since the drag began
var _grab := ""                   # the company he took hold of
var _armed := ""                  # "move" or "attack": the next left press says where, or whom
var _shape := {}                  # company -> the shape last asked of it, for the next line he draws
var _move_btn: Button
var _attack_btn: Button
var _round_btns: Array[Button] = []
var _shape_row: HBoxContainer
var _fit_btn: Button
var _fit := "wall"                # the one shape offered without opening Tactics
var _pace := -1.0                 # the speed before he began to draw a line
var _shape_btns := {}
var _back_btn: Button
var _box_start := Vector2.ZERO
var _box_cur := Vector2.ZERO
var _line_start := Vector3.INF
var _line_cur := Vector3.INF
var _r_press := Vector2.INF
var _hov_group := ""
var _banner_rects: Array = []     # [group_name, Rect2]

func _ready() -> void:
	layer = 6
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.lock_left_drag = true
	cam.lock_right_drag = true
	cam.pan_keys = true
	cam.want = Vector3(0, 0, (-1.0 if team == 0 else 1.0) * (Land.gap() + 2.0))
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.65
	cam.dist = 44.0
	game.hud.hint("")
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	game.command.arrived.connect(_on_arrived)
	add_child(_over)

	var p := PanelContainer.new()
	panel = p
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(9)
	p.add_theme_stylebox_override("panel", s)
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_bottom = -8
	add_child(p)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	p.add_child(col)

	# Row 0: Selection summary + feedback + Runner readiness bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	col.add_child(top)
	_sel_lbl = Camp.text("Pick a company", 14, Lobby.GOLD_BRIGHT)
	top.add_child(_sel_lbl)
	_note = Camp.text("", 13, Lobby.INK_MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.clip_text = true
	top.add_child(_note)
	_orders_lbl = Camp.text("40/40", 12, Lobby.GOLD)
	_orders_lbl.tooltip_text = "Orders remaining this battle (same cap as AI)"
	top.add_child(_orders_lbl)
	_runner_bar = ProgressBar.new()
	_runner_bar.max_value = 1.0
	_runner_bar.value = 1.0
	_runner_bar.show_percentage = false
	_runner_bar.custom_minimum_size = Vector2(60, 10)
	_runner_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rfill := StyleBoxFlat.new()
	rfill.bg_color = Lobby.STATUS_AI
	rfill.set_corner_radius_all(3)
	var rbg := StyleBoxFlat.new()
	rbg.bg_color = Color(1, 1, 1, 0.12)
	rbg.set_corner_radius_all(3)
	_runner_bar.add_theme_stylebox_override("fill", rfill)
	_runner_bar.add_theme_stylebox_override("background", rbg)
	top.add_child(_runner_bar)
	_runner_lbl = Camp.text("Ready", 12, Lobby.STATUS_AI)
	_runner_lbl.custom_minimum_size = Vector2(62, 0)
	top.add_child(_runner_lbl)

	# Queued / Riding / Later bar (with Cancel for queued order)
	_waiting_row = HBoxContainer.new()
	_waiting_row.add_theme_constant_override("separation", 8)
	_waiting_row.visible = false
	col.add_child(_waiting_row)
	_waiting_lbl = Camp.text("", 12, Lobby.GOLD_BRIGHT)
	_waiting_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_waiting_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_waiting_lbl.custom_minimum_size = Vector2(480, 0)
	_waiting_row.add_child(_waiting_lbl)
	_cancel_wait_btn = Camp.button("Cancel queued", func() -> void:
		if not _wait.is_empty():
			var dropped: Dictionary = _wait.pop_back()
			_said = "Cancelled: %s" % _fmt_order(dropped))
	_cancel_wait_btn.custom_minimum_size = Vector2(0, 22)
	_cancel_wait_btn.add_theme_font_size_override("font_size", 11)
	_cancel_wait_btn.tooltip_text = "Cancel the last order still waiting for the runner"
	_waiting_row.add_child(_cancel_wait_btn)

	_offer_row = HBoxContainer.new()
	_offer_row.add_theme_constant_override("separation", 8)
	_offer_row.visible = false
	col.add_child(_offer_row)
	_offer_lbl = Camp.text("", 13, Lobby.GOLD_BRIGHT)
	_offer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offer_row.add_child(_offer_lbl)
	for h: Array in HERALD:
		var answer := Camp.button("Accept" if h[1] == "accept" else "Refuse", _herald.bind(h))
		answer.custom_minimum_size = Vector2(90, 30)
		answer.tooltip_text = h[2]
		_offer_row.add_child(answer)

	# Row 1: Everyone and the companies; row 2: every man of one kind
	_all = Camp.button("Everyone", func() -> void:
		_pick_everyone())
	_all.toggle_mode = true
	_all.custom_minimum_size = Vector2(68, 28)
	_all.add_theme_font_size_override("font_size", 12)
	_all.tooltip_text = "Order your whole army at once (key 0 or `)."
	_chip_row = _strip(col, _all)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 5)
	_options.visible = false
	_feed_lbl = Camp.text("", 12, Lobby.INK)
	_feed_lbl.visible = false
	_options.add_child(_feed_lbl)
	_field_lbl = Camp.text("", 12, Lobby.INK_MUTED)
	_field_lbl.clip_text = true
	_options.add_child(_field_lbl)
	_type_row = _strip(_options, _mini_label("All of a kind"))

	_build_card()
	_enlist()

	# Row 2: Big primary buttons + context-sensitive Shoot / Rally + Tactics
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 6)
	col.add_child(acts)
	_move_btn = _act_button(acts, "Move", func() -> void: _arm("move"), "Then click where to go, or drag the line they should stand on.")
	_attack_btn = _act_button(acts, "Attack", func() -> void: _arm("attack"), "Then click an enemy. Press Attack twice to go for whoever is nearest.")
	for d: Array in DO:
		if d[1] == "advance":
			continue
		var b := Camp.button(d[0], _order.bind({"do": d[1]}), 72)
		b.custom_minimum_size = Vector2(72, 32)
		b.add_theme_font_size_override("font_size", 14)
		b.tooltip_text = d[2]
		acts.add_child(b)
		_main_btns.append(b)
		if d[1] == "fall_back":
			_back_btn = b

	_fit_btn = _act_button(acts, "Shield wall", func() -> void: _form_up(_fit), "The shape these men are best at.")

	# everything else is one press away, under Tactics
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override("separation", 6)
	_options.add_child(ways)
	for way: Array in [["Go round left", -1.0], ["Go round right", 1.0]]:
		var b := _act_button(ways, way[0], _go_round.bind(way[1]), "One order: walk round that end of their line, then charge into its side.")
		_round_btns.append(b)

	# the shape they stand in: one press, where they are
	_shape_row = HBoxContainer.new()
	_shape_row.add_theme_constant_override("separation", 4)
	_shape_row.add_child(_mini_label("Shape"))
	for f: String in SHAPES:
		var b := Camp.button(FORM_INFO[f][0], _form_up.bind(f), 0)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 28)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = FORM_INFO[f][1]
		_shape_row.add_child(b)
		_shape_btns[f] = b
	_options.add_child(_shape_row)

	var extra := HBoxContainer.new()
	extra.add_theme_constant_override("separation", 6)
	_options.add_child(extra)
	var advance := Camp.button("Advance", _order.bind({"do": "advance"}))
	advance.custom_minimum_size = Vector2(0, 30)
	advance.tooltip_text = DO[1][2]
	extra.add_child(advance)

	_skirmish_btn = Camp.button("Shoot & back off", _order.bind({"do": "skirmish"}))
	_skirmish_btn.custom_minimum_size = Vector2(0, 30)
	_skirmish_btn.add_theme_font_size_override("font_size", 14)
	_skirmish_btn.tooltip_text = "Shooters stay 11 m+ away and fire, backing off if chased."
	extra.add_child(_skirmish_btn)

	_rally_btn = Camp.button("Rally!", _order.bind({"do": "rally"}))
	_rally_btn.custom_minimum_size = Vector2(76, 32)
	_rally_btn.add_theme_font_size_override("font_size", 14)
	_rally_btn.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT)
	_rally_btn.tooltip_text = "Once per group: call fleeing/wavering men back; works best near your standard."
	acts.add_child(_rally_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(spacer)
	for sp: Array in SPEEDS:
		var spd: float = sp[1]
		var b := Camp.button(sp[0], func() -> void:
			if spd == 0.0:
				game.pause()      # again to go on, at the speed he had
			else:
				game.speed = spd)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 32)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = sp[2]
		acts.add_child(b)
		_speed_btns.append(b)
	_more_btn = Camp.button("Tactics", func() -> void:
		_options.visible = not _options.visible)
	_more_btn.custom_minimum_size = Vector2(64, 32)
	_more_btn.tooltip_text = "Formations, targets, timing, special orders and heralds."
	acts.add_child(_more_btn)
	extra.add_child(_build_more())
	col.add_child(_options)

	# Row 3: Context controls (Form, Target, Wing only when Target set, When, Talk)
	var strat := HBoxContainer.new()
	strat.add_theme_constant_override("separation", 8)
	_options.add_child(strat)

	strat.add_child(_mini_label("Form"))
	_form_pick = _mini_choice()
	_form_pick.tooltip_text = "Formation to take on the next order."
	_form_pick.add_item("As placed")
	_form_pick.set_item_metadata(0, "")
	_form_pick.set_item_tooltip(0, "Keep their current formation.")
	for f: String in Form.NAMES:
		var idx := _form_pick.item_count
		var info: Array = FORM_INFO.get(f, [f.capitalize(), ""])
		_form_pick.add_item(str(info[0]))
		_form_pick.set_item_metadata(idx, f)
		_form_pick.set_item_tooltip(idx, str(info[1]))
	strat.add_child(_form_pick)

	strat.add_child(_mini_label("Target"))
	_target_pick = _mini_choice()
	_target_pick.tooltip_text = "Enemy soldier kind to go for when you press Attack."
	_target_pick.item_selected.connect(func(_i: int) -> void: _sync_wing())
	strat.add_child(_target_pick)
	_refresh_targets()

	_wing_wrap = HBoxContainer.new()
	_wing_wrap.add_theme_constant_override("separation", 4)
	strat.add_child(_wing_wrap)
	_wing_wrap.add_child(_mini_label("Wing"))
	_wing_pick = _mini_choice()
	_wing_pick.tooltip_text = "Which part of the enemy line to attack."
	for w: Array in WINGS:
		var idx := _wing_pick.item_count
		_wing_pick.add_item(w[0])
		_wing_pick.set_item_metadata(idx, w[1])
		_wing_pick.set_item_tooltip(idx, w[2])
	_wing_wrap.add_child(_wing_pick)
	_sync_wing()

	strat.add_child(_mini_label("When"))
	_when_pick = _mini_choice()
	_when_pick.tooltip_text = "Wait until a moment comes (no extra runner wait when it fires)."
	for w: Array in WHEN_OPTS:
		var idx := _when_pick.item_count
		_when_pick.add_item(w[0])
		_when_pick.set_item_tooltip(idx, w[2])
	strat.add_child(_when_pick)

	var talk_spacer := Control.new()
	talk_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strat.add_child(talk_spacer)

	var talk_btn := Camp.button("Talk…", _toggle_talk)
	talk_btn.custom_minimum_size = Vector2(0, 26)
	talk_btn.add_theme_font_size_override("font_size", 13)
	talk_btn.tooltip_text = "Send words to the enemy. Changes nothing by itself."
	strat.add_child(talk_btn)

	# Inline talk row
	_talk_row = HBoxContainer.new()
	_talk_row.add_theme_constant_override("separation", 6)
	_talk_row.visible = false
	col.add_child(_talk_row)
	_talk_box = LineEdit.new()
	_talk_box.placeholder_text = "Message to the enemy (up to 160 chars)…"
	_talk_box.max_length = 160
	_talk_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talk_box.add_theme_font_size_override("font_size", 13)
	_talk_box.text_submitted.connect(func(_t: String) -> void: _send_talk())
	_talk_box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed and ev.physical_keycode == KEY_ESCAPE:
			_close_talk()
			get_viewport().set_input_as_handled())
	_talk_row.add_child(_talk_box)
	var send_btn := Camp.button("Send", _send_talk)
	send_btn.custom_minimum_size = Vector2(0, 26)
	send_btn.add_theme_font_size_override("font_size", 13)
	_talk_row.add_child(send_btn)
	var cancel_btn := Camp.button("Cancel", _close_talk)
	cancel_btn.custom_minimum_size = Vector2(0, 26)
	cancel_btn.add_theme_font_size_override("font_size", 13)
	_talk_row.add_child(cancel_btn)

	var keys := Camp.text("Hold: move or attack · Hold and drag: line · Two fingers: view, or to call off an order" if Look.touch() else KEYS_TIP, 11, Lobby.INK_MUTED)
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_options.add_child(keys)

func _act_button(row: HBoxContainer, words: String, then: Callable, tip: String) -> Button:
	var b := Camp.button(words, then, 72)
	b.custom_minimum_size = Vector2(72, 32)
	b.add_theme_font_size_override("font_size", 14)
	b.tooltip_text = tip
	row.add_child(b)
	_main_btns.append(b)
	return b

# Move or Attack was pressed: the next click on the field finishes the order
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
	_when_pick.select(0)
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
		var b := Camp.button(name, func() -> void: _toggle(name, true))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 26)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = "Click to add or remove this company. Its number stays its own all battle."
		_chip_row.add_child(b)
		_groups[name] = b
	if fresh:
		_rebuild_type_chips()
		_count()

# how each company stands: men who can obey, men running, prisoners
func _count() -> void:
	_roll.clear()
	for name: String in _group_order:
		var r := {"up": 0, "running": 0, "held": 0, "callable": 0, "shaken": 0, "morale": 0.0, "mid": Vector3.ZERO, "kinds": {}, "why": ""}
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
			r.mid += u.position
			r.kinds[u.kind] = int(r.kinds.get(u.kind, 0)) + 1
		if r.up:
			r.mid /= r.up
			r.morale /= r.up
		elif r.running + r.held:
			r.mid = away / (r.running + r.held)
		if r.up and float(c.shaken) > game.clock:
			r.why = c.why
		elif r.up == 0 and r.running:
			r.why = "running"

func _slot(name: String) -> int:
	return _group_order.find(name) + 1

# the company as its button, banner and messages call it
func _title(name: String) -> String:
	var at := _slot(name)
	return "[%d] %s" % [at, name] if at <= 9 else name

# "up", "running", "held" or "gone"
func _state(name: String) -> String:
	var r: Dictionary = _roll.get(name, {})
	if r.is_empty():
		return "gone"
	return "up" if r.up else ("running" if r.running else ("held" if r.held else "gone"))

func _tag_of(name: String) -> String:
	var r: Dictionary = _roll[name]
	match _state(name):
		"running": return "%s · %d running" % [_title(name), r.running]
		"held": return "%s · %d held" % [_title(name), r.held]
	return "%s · %d" % [_title(name), r.up]

# nothing open or picked, so Escape would leave the battle
func idle() -> bool:
	return _drag_mode == "" and _armed == "" and not _options.visible and not _talk_row.visible and not everyone and picked.is_empty() and man == null

func _exit_tree() -> void:
	if game and game.command and game.command.arrived.is_connected(_on_arrived):
		game.command.arrived.disconnect(_on_arrived)
	if game and game.cam:
		game.cam.lock_left_drag = false
		game.cam.lock_right_drag = false
		game.cam.pan_keys = false

# a label or button, then a row that scrolls sideways
func _strip(col: VBoxContainer, lead: Control) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	col.add_child(line)
	line.add_child(lead)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(560, 34)
	line.add_child(scroll)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	scroll.add_child(inner)
	return inner

func _mini_label(words: String) -> Label:
	var l := Camp.text(words, 12, Lobby.INK_MUTED)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _mini_choice() -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(0, 26)
	o.add_theme_font_size_override("font_size", 13)
	Camp.dress(o)
	return o

func _build_more() -> MenuButton:
	var more := MenuButton.new()
	more.text = "Special orders…"
	more.focus_mode = Control.FOCUS_NONE
	more.flat = false
	more.custom_minimum_size = Vector2(0, 30)
	more.add_theme_font_size_override("font_size", 14)
	more.tooltip_text = "Special orders (fake retreat, guard, swap, withdraw) and herald."
	Camp.dress(more)
	var menu := more.get_popup()

	_guard_menu = PopupMenu.new()
	_guard_menu.id_pressed.connect(func(id: int) -> void: _order_company_target("guard", id))
	menu.add_child(_guard_menu)

	_relieve_menu = PopupMenu.new()
	_relieve_menu.id_pressed.connect(func(id: int) -> void: _order_company_target("relieve", id))
	menu.add_child(_relieve_menu)

	menu.add_item(MORE[0][0], 0)
	menu.set_item_tooltip(menu.get_item_index(0), MORE[0][2])
	menu.add_submenu_node_item("Guard a company…", _guard_menu, 10)
	menu.set_item_tooltip(menu.get_item_index(10), "Stay beside one of your companies and fight whoever nears it.")
	menu.add_submenu_node_item("Swap with fresh…", _relieve_menu, 11)
	menu.set_item_tooltip(menu.get_item_index(11), "Pick a tired company first, then choose a fresh one to take its place.")
	menu.add_item(MORE[1][0], 1)
	menu.set_item_tooltip(menu.get_item_index(1), MORE[1][2])

	menu.add_separator("Send a herald")
	menu.add_item("Talk to enemy…", 20)
	menu.set_item_tooltip(menu.get_item_index(20), "Send a short custom message (changes nothing by itself).")
	for i in HERALD.size():
		var h: Array = HERALD[i]
		menu.add_item(h[0], 30 + i)
		menu.set_item_tooltip(menu.get_item_index(30 + i), h[2])

	menu.about_to_popup.connect(func() -> void:
		_fill_company_menus()
		menu.set_item_disabled(menu.get_item_index(11), picked.is_empty()))
	menu.id_pressed.connect(func(id: int) -> void:
		if id < MORE.size():
			_order({"do": MORE[id][1]})
		elif id == 20:
			_open_talk()
		elif id >= 30 and id < 30 + HERALD.size():
			_herald(HERALD[id - 30]))
	return more

func _herald(h: Array) -> void:
	_offer_at = -100000
	game.war.seat(team, "parley", {"kind": h[1], "message": h[0]}, func(ok: bool, data: Dictionary) -> void:
		_said = "The herald rides." if ok else str(data.get("error", "no connection")))

# the enemy has offered something: it lapses on its own, so count it down where he can answer
func offered(words: String) -> void:
	_offer_words = words
	_offer_at = Time.get_ticks_msec()

# what he can see of them, and what has killed the most of his
func _tell_field() -> void:
	var r: Dictionary = game.command.report(team)
	var seen := {}
	for e: Dictionary in r.enemy:
		seen[e.kind] = int(seen.get(e.kind, 0)) + int(e.men)
	var parts := []
	for pair: Array in [[seen, "You see", 4], [r.your_dead_by, "Killing you", 2]]:
		var d: Dictionary = pair[0]
		var keys := d.keys()
		keys.sort_custom(func(a, b) -> bool: return d[a] > d[b])
		var bits := []
		for k in keys.slice(0, pair[2]):
			bits.append("%d %s" % [d[k], game.PLURAL.get(k, k)] if pair[1] == "You see" else "%s %d" % [k, d[k]])
		if bits:
			parts.append("%s: %s" % [pair[1], " · ".join(bits)])
	_field_lbl.text = "     |     ".join(parts)

func _rebuild_type_chips() -> void:
	for c in _type_row.get_children():
		c.queue_free()
	_type_btns.clear()
	var seen := {}
	for c in game.companies.values():
		if c.team == team:
			for u: Unit in c.men:
				seen[u.kind] = true
	for k: String in TARGET_KINDS:
		if not seen.has(k):
			continue
		var kind := k
		var nice: String = game.PLURAL.get(kind, kind).capitalize()
		var b := Camp.button(nice, func() -> void: _pick_by_type(kind, Input.is_key_pressed(KEY_SHIFT)))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 26)
		b.add_theme_font_size_override("font_size", 11)
		b.tooltip_text = "Select all living %s (Shift to add)." % nice.to_lower()
		_type_row.add_child(b)
		_type_btns[kind] = b

func _clear_pick() -> void:
	picked.clear()
	everyone = false
	man = null

func _pick_everyone() -> void:
	_clear_pick()
	everyone = true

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
		if not everyone and not picked.has(name):
			continue
		var r: Dictionary = _roll[name]
		out.men += r.up
		out.shaken += r.shaken
		out.callable += r.callable
		for k: String in r.kinds:
			out.shooters = out.shooters or k in SHOOTERS
	return out

func _fill_company_menus() -> void:
	var names := _own_names()
	for pair: Array in [[_guard_menu, "Guard"], [_relieve_menu, "Swap with"]]:
		var sub: PopupMenu = pair[0]
		sub.clear()
		for i in names.size():
			var n := _living_in(names[i])
			sub.add_item("%s %s (%d)" % [pair[1], names[i], n], i)
			sub.set_item_disabled(i, n == 0)

func _order_company_target(verb: String, idx: int) -> void:
	var names := _own_names()
	if idx < 0 or idx >= names.size():
		return
	var target: String = names[idx]
	if verb == "relieve" and picked.is_empty():
		_said = "Pick a tired company first, then choose who replaces it."
		return
	if picked.size() == 1 and picked.has(target):
		_said = "A company cannot %s itself." % ("guard" if verb == "guard" else "swap with")
		return
	_order({"do": verb, "target": target})

func _toggle_talk() -> void:
	if _talk_row.visible:
		_close_talk()
	else:
		_open_talk()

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

func _sync_wing() -> void:
	if _wing_wrap == null:
		return
	var has_target := _selected_target() != ""
	_wing_wrap.visible = has_target
	if not has_target:
		_wing_pick.select(0)

# Match command._seen() so the dropdown never reveals hidden enemies.
func _refresh_targets() -> void:
	if _target_pick == null or _target_pick.get_popup().visible:
		return
	var keep := _selected_target()
	var seen := {}
	for u: Unit in game.men:
		if u.team != team and u.alive() and game.command._seen(team, u):
			seen[u.kind] = seen.get(u.kind, 0) + 1
	var ordered: Array = []
	for k: String in TARGET_KINDS:
		if seen.has(k):
			ordered.append(k)
	for k: String in TARGET_KINDS:
		if not seen.has(k):
			ordered.append(k)
	_target_pick.clear()
	_target_pick.add_item("Nearest")
	_target_pick.set_item_metadata(0, "")
	_target_pick.set_item_tooltip(0, "Attack the nearest enemy.")
	var pick_idx := 0
	for k: String in ordered:
		var idx := _target_pick.item_count
		var nice := k.replace("_", " ").capitalize()
		var label := "%s (%d seen)" % [nice, seen[k]] if seen.has(k) else nice
		_target_pick.add_item(label)
		_target_pick.set_item_metadata(idx, k)
		_target_pick.set_item_tooltip(idx, "Spotted on the field." if seen.has(k) else "Not spotted yet; runners still look for them.")
		if k == keep:
			pick_idx = idx
	_target_pick.select(pick_idx)
	_sync_wing()

const NAMES := ["Wat", "Hob", "Tom", "Perkin", "Alaric", "Odo", "Giles", "Hugh", "Ralf", "Adam", "Simon", "Piers", "Walter", "Edric", "Godwin", "Osbert", "Tancred", "Baldwin", "Emeric", "Fulk", "Gervase", "Harold", "Ivo", "Joscelin", "Lambert", "Miles", "Nicol", "Oswin", "Rainald", "Swithin", "Thurstan", "Warin", "Anselm", "Bertram", "Colin", "Drogo", "Everard"]
const OF := ["the Red", "of the Mill", "the Tall", "Smith", "of Ashby", "the Quiet", "Carter", "of the Ford", "the Younger", "Fletcher", "the Lame", "of Redmoor", "Cooper", "the Bold", "of the Wood", "Miller", "the Grey", "Thatcher", "of Millford"]

static func name_of(u: Unit) -> String:
	return "%s %s" % [NAMES[u.number % NAMES.size()], OF[(u.number * 7 + u.number / NAMES.size()) % OF.size()]]

func _feeling(u: Unit) -> String:
	if not u.alive():
		return "Dead."
	if u.feigning():
		return "Pretending to run."
	match u.state:
		"flee": return "Running for his life."
		"waver": return "About to break."
		"laststand": return "Nothing left to lose. He will not run."
		"down": return "Knocked down, trying to get up."
		"cheer": return "We won!"
	if game.care.rest.has(u):
		return "Badly hurt. Binding his wounds." if game.care.rest[u].there else "Badly hurt. Getting out of the line."
	if game.care.helps.has(u):
		return "Helping a hurt friend."
	var hurt: bool = u.hp < u.k.hp * 0.4
	if u.foes > 2 and u.allies < 2:
		return "Surrounded and " + ("afraid." if u.morale < 0.55 else "fighting on.")
	if u.morale < 0.4:
		return "Hurt and frightened." if hurt else "Frightened. Wants to go home."
	if u.stamina < 0.3:
		return "Worn out. Arms like lead."
	if hurt:
		return "Hurt, but standing."
	if u.morale < 0.6:
		return "Uneasy."
	if u.foes > 0:
		return "In the thick of it, holding his nerve."
	return "Eager." if u.morale > 0.85 else "Steady."

# Read-only soldier bio card (orders always go to his company via the AI road)
func _build_card() -> void:
	_card = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER_DEEP
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(9)
	_card.add_theme_stylebox_override("panel", s)
	_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_card.offset_left = 12
	_card.offset_top = 82
	_card.visible = false
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	_card.add_child(col)
	_who_is = Camp.text("", 14, Lobby.GOLD_BRIGHT)
	col.add_child(_who_is)
	_feels = Camp.text("", 12)
	col.add_child(_feels)
	for b: Array in [["Health", Color(0.75, 0.2, 0.17)], ["Breath", Color(0.35, 0.6, 0.8)], ["Courage", Color(0.85, 0.68, 0.3)]]:
		var line := HBoxContainer.new()
		var l := Camp.text(b[0], 11, Lobby.INK_MUTED)
		l.custom_minimum_size = Vector2(54, 0)
		line.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(138, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := StyleBoxFlat.new()
		fill.bg_color = b[1]
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.1)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		line.add_child(bar)
		col.add_child(line)
		_bars.append(bar)

func _show_man() -> void:
	_card.visible = man != null and not game.intent.visible
	if man == null:
		return
	var mine := man.team == team
	_who_is.text = "%s · %s%s" % [name_of(man), man.kind.replace("_", " "), " · %d killed" % man.kills if man.kills else ""]
	_feels.text = _feeling(man) if mine or not man.alive() else ("He looks badly hurt." if man.hp < man.k.hp * 0.4 else "The enemy.")
	for i in 3:
		_bars[i].get_parent().visible = mine and man.alive()
		_bars[i].value = clampf([man.hp / man.k.hp, man.stamina, man.morale][i], 0.0, 1.0)
	_card.reset_size()

func _toggle(name: String, more: bool) -> void:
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
		_said = "%s: nobody left to command." % _title(name)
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
		_said = "%s is running. Only Rally can reach them." % _title(name) if _roll[name].callable else "%s is running, and has been rallied once already." % _title(name)
	elif _state(name) == "held":
		_said = "%s is held. A company beside them can free them with Rally." % _title(name)

# go and look at a company, keeping the way he was looking
func _look(name: String) -> void:
	var cam: StoryCamera = game.cam
	if _view.is_empty() or Time.get_ticks_msec() - _view_at > 20000:
		_view = {"manual": cam.manual, "yaw": cam.yaw, "pitch": cam.pitch, "dist": cam.dist, "want": cam.want}
	_view_at = Time.get_ticks_msec()
	cam.manual = true
	cam.want = _roll[name].mid
	cam.dist = clampf(cam.dist, 18.0, 34.0)
	cam.pitch = maxf(cam.pitch, 0.5)

# back to the view he left, the story camera included; with none, over his own army
func _look_back() -> void:
	var cam: StoryCamera = game.cam
	if _view.is_empty():
		cam.manual = true
		cam.want = Vector3(0, 0, (-1.0 if team == 0 else 1.0) * (Land.gap() + 2.0))
		cam.yaw = 0.0 if team == 0 else PI
		cam.pitch = 0.65
		cam.dist = 44.0
		return
	for part: String in ["yaw", "pitch", "dist", "want", "manual"]:
		cam.set(part, _view[part])
	_view = {}

# the newest trouble first; again for the next
func _answer_trouble() -> void:
	var names := _alarms.keys()
	if names.is_empty():
		_said = "No company is in trouble."
		return
	names.sort_custom(func(a: String, b: String) -> bool: return _alarms[a][0] > _alarms[b][0])
	var name: String = names[0]
	if picked.size() == 1 and not everyone:
		name = names[(names.find(picked.keys()[0]) + 1) % names.size()]
	_clear_pick()
	picked[name] = true
	if _edge_of(_roll[name].mid) != Vector2.INF or game.cam.dist < 14.0:
		_look(name)
	_said = "%s: %s." % [_title(name), _alarms[name][1]]

func _watch_trouble() -> void:
	for name: String in _group_order:
		var r: Dictionary = _roll[name]
		var why: String = r.why
		if r.up + r.running < 3 or (why == "running" and r.callable == 0):
			why = ""      # nothing left to save, or nothing he could do
		if why == "":
			_alarms.erase(name)
		elif not _alarms.has(name):
			_alarms[name] = [game.clock, why]
		else:
			_alarms[name][1] = why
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
			_said = "%s has the order but is locked in the fight." % _title(name)
		_marching.erase(name)

# where an order to this company has got to
func _receipt(name: String) -> String:
	var mark: Array = _arrived.get(name, [-10000, ""])
	if Time.get_ticks_msec() - int(mark[0]) < 2000:
		return mark[1]
	for i in _wait.size():
		if name in _wait[i].who:
			return "Order staged" if game.speed <= 0.0 else "Runner leaves in %d s" % ceili(maxf(0.0, _free_at - game.battle_time()) + ORDER_GAP * i)
	for o: Dictionary in _riding:
		if name in o.who:
			return "Runner on the way"
	if picked.has(name):
		for o: Dictionary in game.command.rules[team]:
			if not o.done and o.get("kept", false) and name in o.who:
				return "Waits: %s, then %s" % [_fmt_when(o.when), str(o.do).replace("_", " ")]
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

func _who() -> Array:
	return ["all"] if everyone else picked.keys()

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
		if not o.has("form") and verb not in ["rally", "relieve", "guard", "feign"]:
			var form := str(_form_pick.get_item_metadata(_form_pick.selected))
			if form != "":
				o["form"] = form
		if verb == "charge":
			if not o.has("target"):
				var t := _selected_target()
				if t != "":
					o["target"] = t
			if o.has("target") and not o.has("wing"):
				var w := str(_wing_pick.get_item_metadata(_wing_pick.selected))
				if w != "":
					o["wing"] = w
		elif verb not in ["guard", "relieve"]:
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
	if o.who.is_empty():
		_said = "Pick a company first."
		return
	if o.do not in ["rally", "withdraw"] and _selected_stats().men == 0:
		_said = "They cannot hear that now: only Rally can bring them back."
		return
	# a newer order takes the place of a waiting one, but "later" never pushes out "now"
	var kept := _wait.filter(func(w: Dictionary) -> bool: return w.has("when") != o.has("when") or not _covers(o.who, w.who))
	if kept.size() >= 4:
		_said = "Four orders are already waiting. Cancel one first."
		return
	_wait = kept
	_wait.append(o)
	_said = "Queued: %s" % _fmt_order(o)

func _fmt_when(w: Dictionary) -> String:
	var parts: Array = []
	if w.has("time"):
		parts.append("at %ds" % int(w.time))
	if w.has("enemy_within"):
		parts.append("enemy <%dm" % int(w.enemy_within))
	if w.has("enemy_wavering"):
		parts.append("enemy wavering")
	if w.has("losses"):
		parts.append("%d%% lost" % roundi(float(w.losses) * 100.0))
	if w.has("way_open"):
		parts.append("a way in opens")
	if w.has("arrived"):
		parts.append("arrived")
	return ", ".join(parts)

func _fmt_order(o: Dictionary) -> String:
	var names: Array = o.get("who", ["all"])
	var who: String = ", ".join(names) if names.size() <= 3 else "%d companies" % names.size()
	var act := str(o.get("do", "")).replace("_", " ")
	var t := str(o.get("target", ""))
	if t != "":
		act += " " + t.replace("_", " ")
	var wing := str(o.get("wing", ""))
	if wing != "":
		act += " (%s)" % wing
	var form := str(o.get("form", ""))
	if form != "":
		act += " [%s]" % form
	if o.get("then", "") != "":
		act += ", then attack"
	var w = o.get("when", {})
	if typeof(w) == TYPE_DICTIONARY and not w.is_empty():
		act += " {%s}" % _fmt_when(w)
	return "%s→%s" % [who, act]

func _short(list: Array) -> String:
	return " · ".join(list.slice(0, 3)) + (" · +%d more" % (list.size() - 3) if list.size() > 3 else "")

func _waiting_text() -> String:
	var chunks: Array = []
	if _wait:
		var q: Array = []
		for o: Dictionary in _wait:
			q.append(_fmt_order(o))
		chunks.append("Queued: " + _short(q))
	var riding: Array = []
	for r: Array in game.command.runners:
		if r[1] == team:
			riding.append(_fmt_order(r[2]))
	if riding:
		chunks.append("Riding: " + _short(riding))
	var later: Array = []
	for r: Dictionary in game.command.rules[team]:
		if not r.get("done", false):
			later.append(_fmt_order(r))
	if later and _options.visible:
		chunks.append("Later: " + _short(later))
	return "   |   ".join(chunks)

func _process(delta: float) -> void:
	visible = not game.over
	_enlist()
	_count()
	_show_man()
	_over.queue_redraw()
	if game.over:
		return
	# time runs slowly while he draws a line, and goes back to what it was
	var draws := _drag_mode in ["line", "lead"] and _line_start != Vector3.INF and _line_cur != Vector3.INF and _line_start.distance_to(_line_cur) > 1.5
	if draws and _pace < 0.0 and game.speed > 0.3:
		_pace = game.speed
		game.speed = 0.3
	elif not draws and _pace >= 0.0:
		if is_equal_approx(game.speed, 0.3):
			game.speed = _pace
		_pace = -1.0
	_target_tick -= delta
	if _target_tick <= 0.0:
		_target_tick = 0.5
		if _options.visible:
			_refresh_targets()
			_tell_field()
		_freeable = game.accord.reachable(team).size()
		_can_free = _freeable > 0 and (everyone or not picked.is_empty()) and not game.accord.reachable(team, _who()).is_empty()
	_watch_trouble()
	# the picture holds still while he aims or plans
	game.cam.lock_right_drag = everyone or not picked.is_empty()      # with nobody picked it moves the view
	if _drag_mode != "" or _armed != "" or game.speed <= 0.0:
		game.cam.hold(400)
	if _drag_mode not in ["line", "lead"]:
		_aim(get_viewport().get_mouse_position())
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
				_said = "Runner sent: %s" % _fmt_order(o)
			else:
				var err := str(data.get("error", "no connection"))
				if "still out" in err:
					_wait.push_front(o)
					_free_at = game.battle_time() + 0.6
					_said = "Runner still out; holding order."
				else:
					_said = err)

	# Runner progress bar
	var left_f := maxf(0.0, _free_at - bt)
	var ready := left_f <= 0.0
	_runner_bar.value = 1.0 if ready else clampf(1.0 - left_f / ORDER_GAP, 0.0, 1.0)
	var rfill := _runner_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if rfill:
		rfill.bg_color = Lobby.STATUS_AI if ready else (Color(0.45, 0.68, 0.92) if paused else Lobby.STATUS_WAIT)
	_runner_lbl.text = "Paused" if paused else ("Ready" if ready else "Wait %ds" % ceili(left_f))
	_runner_lbl.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0) if paused else (Lobby.STATUS_AI if ready else Lobby.STATUS_WAIT))
	_orders_lbl.text = "%d/%d left" % [_orders_left, MAX_ORDERS]

	# Selection header & context-sensitive buttons
	var st := _selected_stats()
	var some := everyone or not picked.is_empty()
	var sel_name := "Everyone" if everyone else (_title(picked.keys()[0]) if picked.size() == 1 else "%d companies" % picked.size())
	_sel_lbl.text = ("%s · %d men" % [sel_name, st.men] + (" · %d shaken" % st.shaken if st.shaken > 0 else "")) if some else "Pick a company"
	for b: Button in _main_btns:
		b.visible = some
	if not some:
		_armed = ""
	_move_btn.set_pressed_no_signal(_armed == "move")
	_attack_btn.set_pressed_no_signal(_armed == "attack")
	_back_btn.visible = some and (_options.visible or st.shaken > 0 or picked.keys().any(func(n: String) -> bool: return _roll[n].why != ""))
	for b in _round_btns:
		b.visible = some and not everyone and not Siege.on
	_shape_row.visible = some
	if some:
		var now := ""
		var points := false
		for name: String in _group_order:
			if (everyone or picked.has(name)) and _roll[name].up:
				var its := _shape_of(name)
				now = its if now == "" or now == its else "mixed"
				points = points or _roll[name].kinds.has("pike") or _roll[name].kinds.has("spearman")
		for f: String in _shape_btns:
			_shape_btns[f].set_pressed_no_signal(f == now)
		_shape_btns.hedge.visible = points
		_fit = _fitting()
		_fit_btn.text = "Spear hedge" if _fit == "hedge" else FORM_INFO[_fit][0]
		_fit_btn.tooltip_text = FORM_INFO[_fit][1]
		_fit_btn.set_pressed_no_signal(now == _fit)
	for name: String in picked:
		if _roll[name].up and _roll[name].why != "":
			_sel_lbl.text += " · %s %s: Fall back to get out, or send help" % [name, _roll[name].why]
			break
	_skirmish_btn.visible = st.shooters
	_rally_btn.visible = some and (st.shaken > 0 or _can_free)
	_rally_btn.disabled = st.callable == 0 and not _can_free      # each man answers it once

	var wait_line := _waiting_text()
	_waiting_lbl.text = wait_line
	_waiting_row.visible = wait_line != ""
	_cancel_wait_btn.visible = not _wait.is_empty()
	_watch_runners()
	var heard: Array = game.command.heard[team]
	if _armed != "":
		_note.text = "Click a place, or drag their line" if _armed == "move" else "Click an enemy, or press again: nearest"
	elif Time.get_ticks_msec() - _said_at < 6000:
		_note.text = _said
	elif _freeable > 0:
		_note.text = "%d of yours can be freed: pick the company beside them, then Rally" % _freeable
	elif not heard.is_empty():
		_note.text = heard.back()
	elif not some:
		_note.text = "Tap your men, then Move, Attack or a shape" if Look.touch() else "Pick men, then Move, Attack or a shape"
	else:
		_note.text = "Drag them where you want" if Look.touch() else "Drag them where you want them"
	_note.tooltip_text = _note.text

	for i in SPEEDS.size():
		_speed_btns[i].set_pressed_no_signal(absf(game.speed - float(SPEEDS[i][1])) < 0.05)
	_all.set_pressed_no_signal(everyone)

	var live_types := {}
	for name: String in _group_order:
		var btn: Button = _groups[name]
		var how := _state(name)
		btn.visible = how != "gone"
		if how == "gone":
			if picked.erase(name):
				_said = "%s: nobody left to command." % _title(name)
			continue
		btn.set_pressed_no_signal(picked.has(name))
		btn.text = _tag_of(name)
		btn.modulate = Color.WHITE if how == "up" else Color(1.0, 0.62, 0.5)
		for k: String in _roll[name].kinds:
			live_types[k] = live_types.get(k, 0) + _roll[name].kinds[k]
	for k: String in _type_btns:
		var b: Button = _type_btns[k]
		var cnt: int = int(live_types.get(k, 0))
		b.visible = cnt > 0
		b.text = "%s %d" % [game.PLURAL.get(k, k).capitalize(), cnt]

# an order got there, or did not: say so over the companies it was meant for
func _on_arrived(t: int, o: Dictionary, status: String, detail: String) -> void:
	if t != team:
		return
	var words := "Order received" if status == "ok" else ("Too late" if status == "stale" else "Order lapsed")
	if status != "ok":
		_said = "%s: %s (%s)" % [words, _fmt_order(o), detail]
	for name: String in _group_order:
		if "all" in o.who or name in o.who:
			_arrived[name] = [Time.get_ticks_msec(), words]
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

func _unit_at(mouse: Vector2, of: int) -> Unit:
	var cam: Camera3D = game.cam
	var best := 30.0
	var hit: Unit = null
	for u: Unit in game.men:
		if u.team == of and u.alive() and not cam.is_position_behind(u.position):
			var far := cam.unproject_position(u.position + Vector3(0, 0.9, 0)).distance_to(mouse)
			if far < best:
				best = far
				hit = u
	return hit

# whoever he can see within a few steps of a place on the ground
func _foe_near(at: Vector3) -> Unit:
	var best := 8.0
	var hit: Unit = null
	if at != Vector3.INF:
		for u: Unit in game.men:
			if u.team != team and u.alive() and not u.hidden and u.position.distance_to(at) < best:
				best = u.position.distance_to(at)
				hit = u
	return hit

func _banner_at(mouse: Vector2) -> String:
	for i in range(_banner_rects.size() - 1, -1, -1):
		var entry: Array = _banner_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return str(entry[0])
	return ""

# where on the edge of the screen a place lies, or INF when it is in view
func _edge_of(at: Vector3) -> Vector2:
	var cam: Camera3D = game.cam
	var size := _over.size
	var room := Rect2(90, 96, maxf(size.x - 180, 10.0), maxf(size.y - 136 - panel.size.y, 10.0))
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

# what lies under the pointer: men move while the hand is still, so this is asked every frame
func _aim(mouse: Vector2) -> void:
	_hov_foe = null
	if (everyone or not picked.is_empty()) and _armed != "move" and not Input.is_key_pressed(KEY_CTRL) and get_viewport().gui_get_hovered_control() == null and not Look.touch():
		var foe := _unit_at(mouse, 1 - team)
		_hov_foe = foe if foe and not foe.hidden else null

# The order a drawn line means, and where every man would stand. The line's length is their width, its
# angle the way they face; of its two sides they face the one the enemy is on.
func _line_order_preview() -> Dictionary:
	if _line_start == Vector3.INF or _line_cur == Vector3.INF:
		return {}
	var mid := (_line_start + _line_cur) / 2.0
	var run := Vector3(_line_cur.x - _line_start.x, 0, _line_cur.z - _line_start.z)
	var out := {"mid": mid, "length": run.length(), "spots": {}, "shapes": {}}
	if run.length() < 1.5:
		return out
	var told := {}
	var all := Vector3.ZERO
	var n := 0
	for name: String in _group_order:
		if not everyone and not picked.has(name):
			continue
		var men: Array[Unit] = []
		for u: Unit in game.companies["%d:%s" % [team, name]].men:
			if u.alive() and not u.safe and u.state != "flee":
				men.append(u)
				all += u.position
				n += 1
		if men:
			told[name] = men
			out.shapes[_shape_of(name)] = true
	if n == 0:
		return out
	all /= n
	# A stroke that begins among his men and leaves them pulls them along it. One too short for so many to stand
	# on is only a place. Either way the captains choose how they stand there.
	var pulled := _drag_mode == "lead" or _line_start.distance_to(all) < minf(mid.distance_to(all), 6.0)
	if pulled or run.length() < n / 4.0:
		var to := _line_cur if pulled else mid
		var rough := {"do": "move", "side": snappedf(clampf(Command.across(team, to.x), -World.half, World.half), 0.1),
			"ahead": snappedf(clampf(Command.ahead(team, to.z), 2.0 - World.edge, World.edge - 2.0), 0.1)}
		if pulled:
			var turns := _turns_of(_path)
			if turns:
				rough.via = turns.map(func(p: Vector3) -> Array: return [snappedf(clampf(Command.across(team, p.x), -World.half, World.half), 0.1), snappedf(clampf(Command.ahead(team, p.z), 2.0 - World.edge, World.edge - 2.0), 0.1)])
		var plain := March.sense(game, team, Command.clean(rough), told, all)
		out.order = rough
		out.pulled = pulled
		out.mid = to
		out.front = Command.facing(team, plain.turn)
		out.spots = Command.places(team, plain, told, all)
		return out
	var foe := Vector3.ZERO
	var seen := 0
	for u: Unit in game.men:
		if u.team != team and u.alive() and not u.safe and u.state != "flee" and game.command._seen(team, u):
			foe += u.position
			seen += 1
	var to_foe := foe / seen - mid if seen else Command.facing(team, 0.0)
	var front := run.normalized().rotated(Vector3.UP, PI / 2)
	if (front.dot(to_foe) < 0.0) != Input.is_key_pressed(KEY_SHIFT):      # Shift turns their backs to him: a flank refused
		front = -front
	var turn := rad_to_deg(atan2(front.dot(Command.facing(team, PI / 2)), front.dot(Command.facing(team, 0.0))))
	var o := {"do": "move", "turn": roundi(turn), "width": snappedf(clampf(run.length(), 2.0, 60.0), 0.1),
		"side": snappedf(clampf(Command.across(team, mid.x), -World.half, World.half), 0.1),
		"ahead": snappedf(clampf(Command.ahead(team, mid.z), 2.0 - World.edge, World.edge - 2.0), 0.1)}
	if out.shapes.size() == 1:
		o.form = out.shapes.keys()[0]
	out.order = o
	out.front = front
	out.spots = Command.places(team, Command.clean(o), told, all / 1.0)
	return out

# the corners of a stroke, at most four: what is left when the shaking of the hand is taken out
func _turns_of(path: Array[Vector3]) -> Array:
	for slack in [2.0, 3.0, 4.5, 7.0]:
		var kept := _bends(path, slack)
		if kept.size() <= 4:
			return kept
	return []

func _bends(path: Array, slack: float) -> Array:
	if path.size() < 3:
		return []
	var a := Vector2(path[0].x, path[0].z)
	var z := Vector2(path[-1].x, path[-1].z)
	var worst := slack
	var at := -1
	for i in range(1, path.size() - 1):
		var p := Vector2(path[i].x, path[i].z)
		var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, z))
		if off > worst:
			worst = off
			at = i
	if at < 0:
		return []
	return _bends(path.slice(0, at + 1), slack) + [path[at]] + _bends(path.slice(at), slack)

# he lets go: on an enemy they go for him, by the way he drew; on the ground they go there
func _let_go(at: Vector2) -> void:
	var prev := _line_order_preview()
	var foe := _unit_at(at, 1 - team)
	var turns := _turns_of(_path)
	call_off()
	if foe and foe.alive() and not foe.hidden:
		if turns:
			var last: Vector3 = turns.pop_back()
			var o := {"do": "move", "side": snappedf(clampf(Command.across(team, last.x), -World.half, World.half), 0.1),
				"ahead": snappedf(clampf(Command.ahead(team, last.z), 2.0 - World.edge, World.edge - 2.0), 0.1), "then": "charge"}
			if turns:
				o.via = turns.map(func(p: Vector3) -> Array: return [snappedf(clampf(Command.across(team, p.x), -World.half, World.half), 0.1), snappedf(clampf(Command.ahead(team, p.z), 2.0 - World.edge, World.edge - 2.0), 0.1)])
			_order(o)
		else:
			_order({"do": "charge", "target": foe.kind, "wing": Command.wing_of(Command.across(team, foe.position.x))})
	elif prev.has("order"):
		_order(prev.order)

# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if game.over:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var focus := get_viewport().gui_get_focus_owner()
		if focus is LineEdit or focus is TextEdit:
			return
		if event.alt_pressed:
			match event.physical_keycode:
				KEY_1:
					game.speed = 0.3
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
			_pick_everyone()
			get_viewport().set_input_as_handled()
			return
		if kc >= KEY_1 and kc <= KEY_9:
			_pick_slot(kc - KEY_1 + 1, event.shift_pressed)
			game.cam.hold(2500)
			get_viewport().set_input_as_handled()
			return
		match kc:
			KEY_MINUS, KEY_BRACKETLEFT:
				game.speed = 0.3
			KEY_EQUAL:
				game.speed = 1.0
			KEY_BRACKETRIGHT:
				game.speed = 2.5
			KEY_F:
				_answer_trouble()
			KEY_V:
				_look_back()
			KEY_ESCAPE:
				if _drag_mode != "":
					call_off()
				elif _options.visible:
					_options.visible = false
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
				game.cam.slide(event.relative)
			get_viewport().set_input_as_handled()
		elif _drag_mode in ["line", "lead"]:
			var at := _ground(event.position)
			if at != Vector3.INF:
				_line_cur = at
				if _path.is_empty() or _path[-1].distance_to(at) > 1.0:
					_path.append(at)
			if _drag_mode == "lead":
				_box_cur = event.position
				if _grab != "" and _box_start.distance_to(_box_cur) >= 8.0:
					if not everyone and not picked.has(_grab):      # he took hold of men he had not picked
						_toggle(_grab, event.shift_pressed)
					_grab = ""
			get_viewport().set_input_as_handled()
		else:
			if everyone or not picked.is_empty():
				game.cam.hold(1500)
			var bg := _banner_at(event.position)
			if bg != "":
				_hov_group = bg
			else:
				var hu := _unit_at(event.position, team)
				_hov_group = hu.group if hu else ""
	elif event is InputEventMouseButton:
		var button: int = event.button_index
		# after Move or Attack the left button does what the right one always does
		var by_hand: bool = _armed != "" and button == MOUSE_BUTTON_LEFT and (event.pressed or _drag_mode == "line")
		if by_hand:
			button = MOUSE_BUTTON_RIGHT
		if button == MOUSE_BUTTON_LEFT and not event.alt_pressed:
			if event.pressed and _drag_mode in ["line", "lead"]:      # the other button: think better of it
				call_off()
				_said = "Called off."
				get_viewport().set_input_as_handled()
			elif event.pressed:
				_drag_mode = "box" if event.shift_pressed else "pan"
				_box_start = event.position
				_box_cur = event.position
				var mine := _banner_at(event.position)
				if mine == "":
					var held := _unit_at(event.position, team)
					mine = held.group if held and held.state != "flee" else ""
				var from := _ground(event.position)
				if mine != "" and _drag_mode == "pan" and from != Vector3.INF:      # he has hold of his men
					_drag_mode = "lead"
					_grab = mine
					_line_start = from
					_line_cur = from
					_path.assign([from])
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
					var bg := _banner_at(event.position)
					if bg != "":
						man = null
						_toggle(bg, event.shift_pressed)
						if _edge_of(_roll[bg].mid) != Vector2.INF:
							_look(bg)
					else:
						var hit := _unit_at(event.position, team)
						if hit:
							man = hit
							_toggle(hit.group, event.shift_pressed)
						else:
							var foe := _unit_at(event.position, 1 - team)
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
		elif button == MOUSE_BUTTON_RIGHT and _drag_mode == "lead":      # the other button: think better of it
			if event.pressed:
				call_off()
				_said = "Called off."
				get_viewport().set_input_as_handled()
		elif button == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
			if event.pressed and not everyone and picked.is_empty():
				_said = "Pick your men first: click them, or press a number."
				return      # the camera's
			if event.pressed:
				if not by_hand:
					_armed = ""
				_r_press = event.position
				_r_foe = null if event.ctrl_pressed or _armed == "move" else _unit_at(event.position, 1 - team)
				if _r_foe and _r_foe.hidden:
					_r_foe = null
				if _armed == "attack" and _r_foe == null:
					_r_foe = _foe_near(_ground(event.position))
					if _r_foe == null:
						_r_press = Vector2.INF
						_said = "Nobody there. Click nearer to an enemy."
						get_viewport().set_input_as_handled()
						return
				_hov_foe = _r_foe if everyone or not picked.is_empty() else null
				var at := _ground(event.position)
				if at != Vector3.INF:
					_drag_mode = "line"
					_line_start = at
					_line_cur = at
					_path.assign([at])
				get_viewport().set_input_as_handled()
			elif _r_press != Vector2.INF:
				var dragged := _r_press.distance_to(event.position) > 18.0 and _armed != "attack"
				_r_press = Vector2.INF
				if dragged:
					var prev := _line_order_preview()
					call_off()
					if prev.has("order"):
						if prev.order.has("form"):
							_remember(prev.order.form)
						_order(prev.order)
				else:
					var foe := _r_foe      # whom he pressed on, though they have run on since
					call_off()
					if is_instance_valid(foe) and foe.alive() and not foe.hidden:
						_order({"do": "charge", "target": foe.kind, "wing": Command.wing_of(Command.across(team, foe.position.x))})
					elif _ground(event.position) != Vector3.INF:
						var to := _ground(event.position)
						_order({
							"do": "move",
							"side": snappedf(clampf(Command.across(team, to.x), -World.half, World.half), 0.1),
							"ahead": snappedf(clampf(Command.ahead(team, to.z), 2.0 - World.edge, World.edge - 2.0), 0.1),
						})
				get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- drawing
func _draw_over() -> void:
	_banner_rects.clear()
	var cam: Camera3D = game.cam
	if cam == null or game.over:
		return
	var far := clampf((game.cam.dist - 10.0) / 5.0, 0.0, 1.0)
	var newest := ""
	for name: String in _alarms:
		if newest == "" or _alarms[name][0] > _alarms[newest][0]:
			newest = name
	for name: String in _group_order:
		if _state(name) == "gone":
			continue
		var r: Dictionary = _roll[name]
		var is_sel := picked.has(name)
		var is_hov := name == _hov_group
		var trouble: bool = _alarms.has(name)
		if is_sel or is_hov:
			for u: Unit in game.companies["%d:%s" % [team, name]].men:
				if u.alive() and not u.safe and not cam.is_position_behind(u.position):
					_over.draw_circle(cam.unproject_position(u.position), 5.0 if is_sel else 4.0, Color(Lobby.GOLD_BRIGHT, 0.9 if is_sel else 0.5), false, 1.8 if is_sel else 1.2)
		var tag := _tag_of(name)
		# in trouble: say why on the banner, while there is still time to answer
		if trouble and r.up:
			tag += " · %s" % _alarms[name][1]
		if name == newest and not Look.touch():
			tag += "  (F)"
		var edge := _edge_of(r.mid)
		if edge != Vector2.INF:      # out of sight: only those he holds or who need him
			if is_sel or trouble:
				for other: Array in _banner_rects:      # two on one spot: one below the other
					if other[1].grow(4.0).has_point(edge):
						edge.y = other[1].end.y + 18.0
				var out := (edge - _over.size / 2.0).normalized()
				var side := out.orthogonal() * 8.0
				var col := Color(1.0, 0.4, 0.2) if trouble else Lobby.GOLD_BRIGHT
				_over.draw_colored_polygon(PackedVector2Array([edge + out * 32.0, edge + out * 17.0 + side, edge + out * 17.0 - side]), col)
				var mark := _draw_banner(edge, tag, r.morale, is_sel, is_hov, 1.0)
				_over.draw_rect(mark.grow(2.0), col, false, 1.5)
				_banner_rects.append([name, mark])
			continue
		var alpha := 1.0 if is_sel or trouble else far
		if alpha < 0.05 or cam.is_position_behind(r.mid + Vector3(0, 2.8, 0)):
			continue
		var p := cam.unproject_position(r.mid + Vector3(0, 2.8, 0)) - Vector2(0, 22)
		var receipt := _receipt(name)
		p = _clear_of(p, tag, receipt)
		var rect := _draw_banner(p, tag, r.morale, is_sel, is_hov, alpha)
		if trouble:
			_over.draw_rect(rect.grow(2.0), Color(1.0, 0.4, 0.2, alpha), false, 2.0)
		_banner_rects.append([name, rect])
		if receipt != "":
			_banner_rects.append([name, _draw_banner(p + Vector2(0, -22), receipt, 1.0, true, false, 1.0)])

	if man and man.alive() and not cam.is_position_behind(man.position):
		_over.draw_circle(cam.unproject_position(man.position), 9.0, Lobby.GOLD_BRIGHT, false, 2.2)

	# where they were told to go: hollow while waiting for the runner, solid while he rides
	for o: Dictionary in _wait:
		_draw_move(o, false)
	for o: Dictionary in _riding:
		_draw_move(o, true)

	# those on the march: the way their captains are taking them
	for no: int in game.march.bodies:
		var b: Dictionary = game.march.bodies[no]
		if b.team == team and b.mid != Vector3.ZERO and b.mid.distance_to(b.goal) > 3.0:
			_draw_way([b.mid] + b.way + [b.goal], Color(Lobby.GOLD_BRIGHT, 0.4))

	# whom a right-click would attack
	if is_instance_valid(_hov_foe) and _hov_foe.alive():
		var side := Command.wing_of(Command.across(team, _hov_foe.position.x))
		var n := 0
		for u: Unit in game.men:
			if u.team != team and u.alive() and not u.hidden and u.kind == _hov_foe.kind and Command.wing_of(Command.across(team, u.position.x)) == side and not cam.is_position_behind(u.position):
				_over.draw_circle(cam.unproject_position(u.position), 6.0, Color(1.0, 0.3, 0.25, 0.9), false, 1.8)
				n += 1
		if not cam.is_position_behind(_hov_foe.position):
			_draw_banner(cam.unproject_position(_hov_foe.position) + Vector2(0, -44), "Attack %s %s (%d)" % [side, game.PLURAL.get(_hov_foe.kind, _hov_foe.kind), n], 1.0, false, true, 1.0)

	# Box-select marquee
	if _drag_mode == "box" and _box_start.distance_to(_box_cur) > 6.0:
		var rect := Rect2(_box_start, _box_cur - _box_start).abs()
		_over.draw_rect(rect, Color(Lobby.GOLD, 0.16), true)
		_over.draw_rect(rect, Lobby.GOLD_BRIGHT, false, 2.0)

	# the closed lines he has picked show which way their points and shields are
	if _drag_mode == "" and not everyone:
		for name: String in picked:
			if not _roll.has(name) or _roll[name].up == 0 or _shape_of(name) not in ["wall", "hedge", "roof"]:
				continue
			var c: Dictionary = game.companies["%d:%s" % [team, name]]
			var arc := PackedVector2Array()
			for step in [[-3.0, 1.6], [0.0, 2.8], [3.0, 1.6]]:
				var at: Vector3 = c.mid + c.face * step[1] + c.face.cross(Vector3.UP) * step[0]
				at.y = World.ground(at.x, at.z) + 0.1
				if not cam.is_position_behind(at):
					arc.append(cam.unproject_position(at))
			if arc.size() == 3:
				_over.draw_polyline(arc, Color(Lobby.GOLD_BRIGHT, 0.75), 3.0, true)

	# Right-drag line preview (shows exact midpoint + chosen formation)
	if _drag_mode in ["line", "lead"] and _line_start != Vector3.INF and _line_cur != Vector3.INF:
		var prev := _line_order_preview()
		if not everyone and picked.is_empty():
			_draw_banner(get_viewport().get_mouse_position() + Vector2(0, -50), "Pick a company first", 0.0, false, true, 1.0)
		elif not prev.is_empty() and prev.length <= 1.5 and _hov_foe == null:
			_draw_banner(get_viewport().get_mouse_position() + Vector2(0, -50), "Move here", 1.0, true, false, 1.0)
		elif _drag_mode == "lead" and is_instance_valid(_hov_foe):
			_draw_way(_path, Color(1.0, 0.35, 0.3, 0.9))
		elif prev.has("order"):
			if prev.get("pulled", false):
				_draw_way(_path, Color(Lobby.GOLD_BRIGHT, 0.8))
			var feet: Array[Vector2] = []
			for u: Unit in prev.spots:      # each man where he will stand
				var at: Vector3 = game.on_field(prev.spots[u][0])
				at.y = World.ground(at.x, at.z) + 0.05
				if not cam.is_position_behind(at):
					var head := cam.unproject_position(at + Vector3(0, 1.5, 0))
					var foot := cam.unproject_position(at)
					_over.draw_line(foot, head, Color(Lobby.GOLD_BRIGHT, 0.35), clampf((foot.y - head.y) * 0.3, 2.0, 14.0))
					_over.draw_circle(head, clampf((foot.y - head.y) * 0.16, 1.5, 7.0), Color(Lobby.GOLD_BRIGHT, 0.5))
					feet.append(foot)
			if feet.size() > 2:
				var hull := Geometry2D.convex_hull(PackedVector2Array(feet))
				if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
					_over.draw_colored_polygon(hull.slice(0, -1), Color(Lobby.GOLD, 0.14))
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
				_over.draw_line(marks[0], marks[1], Lobby.GOLD_BRIGHT, 4.0)
				_over.draw_line(marks[2], marks[1], Lobby.GOLD_BRIGHT, 4.0)
				_over.draw_line(marks[3], marks[1], Lobby.GOLD_BRIGHT, 4.0)
			var words: String = FORM_INFO[prev.order.form][0] if prev.order.has("form") else "Together, as they stand"
			if not prev.order.has("turn"):
				words = "Bring them here" if prev.get("pulled", false) else "Move here"
			_draw_banner(get_viewport().get_mouse_position() + Vector2(0, -50), "%s · %d m wide" % [words, roundi(prev.length)] if prev.order.has("form") else words, 1.0, true, false, 1.0)

# a way over the ground
func _draw_way(places: Array, col: Color) -> void:
	var line := PackedVector2Array()
	for p: Vector3 in places:
		var at := Vector3(p.x, World.ground(p.x, p.z) + 0.1, p.z)
		if game.cam.is_position_behind(at):
			return
		line.append(game.cam.unproject_position(at))
	if line.size() > 1:
		_over.draw_polyline(line, col, 3.0, true)

# a flag where a company was told to move, and the way there
func _draw_move(o: Dictionary, sent: bool) -> void:
	var cam: Camera3D = game.cam
	var charge: bool = o.get("do") == "charge" and str(o.get("target", "")) != ""
	var to := Vector3.ZERO
	if charge:
		var n := 0
		for u: Unit in game.men:
			if u.team != team and u.alive() and not u.hidden and u.kind == o.target and (str(o.get("wing", "")) == "" or Command.wing_of(Command.across(team, u.position.x)) == o.wing):
				to += u.position
				n += 1
		if n == 0:
			return
		to /= n
	elif o.get("do") == "move" and o.has("side") and o.has("ahead"):
		to = Vector3(Command.across(team, float(o.side)), 0.0, Command.ahead(team, float(o.ahead)))
	else:
		return
	to.y = World.ground(to.x, to.z) + 0.3
	if cam.is_position_behind(to):
		return
	var sp := cam.unproject_position(to)
	var col := Color(Color(1.0, 0.35, 0.3) if charge else Lobby.GOLD_BRIGHT, 0.95 if sent else 0.55)
	for name: String in _group_order:
		var key := "%d:%s" % [team, name]
		if not ("all" in o.who or name in o.who) or not game.companies.has(key):
			continue
		var mid := Vector3.ZERO
		var up := 0
		for u: Unit in game.companies[key].men:
			if u.alive() and u.state != "flee":
				mid += u.position
				up += 1
		if up and not cam.is_position_behind(mid / up):
			_over.draw_dashed_line(cam.unproject_position(mid / up), sp, Color(col, col.a * 0.6), 1.5, 8.0)
	_over.draw_line(sp, sp + Vector2(0, -20), col, 2.0)
	var flag := PackedVector2Array([sp + Vector2(0, -20), sp + Vector2(13, -16), sp + Vector2(0, -12)])
	if sent:
		_over.draw_colored_polygon(flag, col)
	else:
		_over.draw_polyline(flag, col, 1.5)

# the nearest free place above the others for a banner and the receipt over it
func _clear_of(p: Vector2, words: String, over := "") -> Vector2:
	var wide := 12.0 + maxf(_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x, _font.get_string_size(over, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
	var high := 0.0 if over == "" else 22.0
	for tries in 12:
		var mine := Rect2(p - Vector2(wide / 2.0, 10 + high), Vector2(wide, 21 + high))
		var hit := false
		for other: Array in _banner_rects:
			if other[1].intersects(mine):
				p.y = other[1].position.y - 13.0
				hit = true
				break
		if not hit:
			break
	return p

func _draw_banner(p: Vector2, words: String, morale: float, sel: bool, hov: bool, alpha: float) -> Rect2:
	var size := _font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	var rect := Rect2(p - Vector2(size.x / 2.0 + 6, 10), Vector2(size.x + 12, 18))
	_over.draw_rect(rect, Color(0.06, 0.05, 0.04, (0.90 if sel else (0.78 if hov else 0.56)) * alpha))
	var bar_col := Color(0.50, 0.85, 0.45) if morale > 0.6 else (Color(0.95, 0.72, 0.25) if morale > 0.42 else Color(1.0, 0.35, 0.3))
	_over.draw_rect(Rect2(rect.position + Vector2(0, 18), Vector2(rect.size.x * clampf(morale, 0.0, 1.0), 2.5)), Color(bar_col, alpha))
	if sel or hov:
		_over.draw_rect(rect, Color(Lobby.GOLD_BRIGHT if sel else Lobby.GOLD, alpha), false, 1.5)
	_over.draw_string(_font, p + Vector2(-size.x / 2.0, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(Lobby.GOLD_BRIGHT if sel else Lobby.INK, alpha))
	return rect
