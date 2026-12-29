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
const MAX_ORDERS := 60
const ORDER_GAP := 2.0            # battle seconds between runners, as in the war room
const KEYS := [["R-click", "orders"], ["Shift", "view"], ["Space", "pause"], ["1-9", "pick"], ["0", "all"], ["F", "trouble"]]      # one word each: read in a glance
const KEYS_MORE := "Click: go there or attack\nDrag from your men: lead them by that way\nDrag open ground: draw their line\nShift+click: add a company\nWheel: zoom\nV: back to your view\nTab: show or hide the arrows\nEsc: let go\n\nClick to fold this away."
const SHAPES := ["line", "wall", "hedge", "ring", "wedge", "loose", "column", "roof", "checker"]      # one press each; under Tactics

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
var _all: CompanyCard
var _sel_lbl: Label
var _note: Label
var _orders_lbl: Label
var _waiting_row: HBoxContainer
var _waiting_lbl: Label
var _cancel_wait_btn: Button
var _skirmish_btn: Button
var _rally_btn: Button
var _recall_btn: Button            # those he sent off come back under his hand
var _given := 0                   # orders given: after a few he needs no teaching
var _target_pick: OptionButton
var _wing_wrap: HBoxContainer
var _wing_pick: OptionButton
var _when_pick: OptionButton
var _guard_btn: Button
var _swap_btn: Button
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
var _own := {}                    # companies he sent off on a job of their own: moving everyone else leaves them to it
var _marked := {}                 # while joining: the companies ticked to become one
var _join_do: Button
var _join_btn: Button
var _join_row: HBoxContainer
var _join_lbl: Label
var _heard_last := ""
var _heard_at := -100000
var _wheel: OrderWheel
var _wheel_for := {}               # what the wheel was opened on: place, foe, own company
var _corner: PanelContainer        # speed, starting over, leaving
var _corner_menu: VBoxContainer
var _cards_scroll: ScrollContainer
var _view_lbl: Label
var _path: Array[Vector3] = []    # where the pointer has been since the drag began
var _grab := ""                   # the company he took hold of
var _armed := ""                  # "move" or "attack": the next left press says where, or whom
var _shape := {}                  # company -> the shape last asked of it, for the next line he draws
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

	# What the picked men are doing, and beside it the one thing worth knowing now
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	_sel_lbl = Camp.text("", 16, Lobby.GOLD_BRIGHT)
	top.add_child(_sel_lbl)
	_note = Camp.text("", 13, Lobby.INK_MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.clip_text = true
	top.add_child(_note)
	_rally_btn = Camp.button("Rally", _order.bind({"do": "rally"}), 110)
	_rally_btn.tooltip_text = "Call back men who are running or losing heart, once for each man. Beside prisoners it frees them."
	_recall_btn = Camp.button("Call them back", _pick_all_of_them, 130)
	for b: Button in [_rally_btn, _recall_btn]:
		b.custom_minimum_size.y = 26
		b.add_theme_font_size_override("font_size", 13)
		b.visible = false
		top.add_child(b)
	_orders_lbl = Camp.text("", 12, Lobby.STATUS_WAIT)
	_orders_lbl.tooltip_text = "Orders you have left this battle. The other general has as many."
	top.add_child(_orders_lbl)
	_join_row = HBoxContainer.new()
	_join_row.add_theme_constant_override("separation", 8)
	_join_row.visible = false
	col.add_child(_join_row)
	_join_lbl = Camp.text("", 14, Lobby.GOLD_BRIGHT)
	_join_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_row.add_child(_join_lbl)
	_join_do = Camp.button("Make them one", _join_marked, 150)
	_join_row.add_child(_join_do)
	_join_row.add_child(Camp.button("Cancel", func() -> void: _armed = "", 70))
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
	_cancel_wait_btn = Camp.button("Cancel", func() -> void:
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
	col.add_child(_options)
	col.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	col.add_child(bar)
	_cards_scroll = ScrollContainer.new()
	_cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards_scroll.custom_minimum_size = CompanyCard.SIZE
	bar.add_child(_cards_scroll)
	_chip_row = HBoxContainer.new()
	_chip_row.add_theme_constant_override("separation", 5)
	_cards_scroll.add_child(_chip_row)
	_all = CompanyCard.new(func() -> void: _pick_everyone())
	_all.name_is = "Everyone"
	_all.tooltip_text = "Pick your whole army. Companies you sent off keep their own job, and the card then says Main body; press again to take them too."
	_chip_row.add_child(_all)
	_enlist()

	# Six buttons that never move. The wheel has the rest; Rally stands beside the words when there is somebody to call back.
	var acts := GridContainer.new()
	acts.columns = 3
	acts.add_theme_constant_override("h_separation", 5)
	acts.add_theme_constant_override("v_separation", 4)
	bar.add_child(acts)
	_attack_btn = _act_button(acts, "Attack", func() -> void: _arm("attack"), "Then click an enemy. Press it twice to go for whoever is nearest.")
	_act_button(acts, "Hold", _order.bind({"do": "hold"}), DO[0][2])
	_fit_btn = _act_button(acts, "Shield wall", func() -> void: _form_up(_fit), "The shape these men are best at.")
	_back_btn = _act_button(acts, "Fall back", _order.bind({"do": "fall_back"}), DO[2][2])
	_join_btn = _act_button(acts, "Join…", _join_start, "Make companies one: press this, tick their cards, then Make them one. Or just drag one card onto another.")
	_more_btn = _act_button(acts, "All orders", func() -> void: _options.visible = not _options.visible, "Every order there is. An AI general has these and no others.")
	_main_btns.erase(_more_btn)

	# everything else is one press away, under More
	var ways := HBoxContainer.new()
	ways.add_theme_constant_override("separation", 6)
	_options.add_child(ways)
	_small(ways, "Advance", _order.bind({"do": "advance"}), DO[1][2])
	for way: Array in [["Go round left", -1.0], ["Go round right", 1.0]]:
		var b := _small(ways, way[0], _go_round.bind(way[1]), "One order: walk round that end of their line, then charge into its side.")
		_round_btns.append(b)

	# the shape they stand in: one press, where they are
	_shape_row = HBoxContainer.new()
	_shape_row.add_theme_constant_override("separation", 4)
	_shape_row.add_child(_mini_label("Shape"))
	for f: String in SHAPES:
		var b := Camp.button(FORM_INFO[f][0], _form_up.bind(f), 0)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(76, 50)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 11)
		for look: String in ["normal", "hover", "pressed", "disabled"]:
			var box := (b.get_theme_stylebox(look) as StyleBoxFlat).duplicate()
			box.content_margin_top = 31
			box.content_margin_left = 4
			box.content_margin_right = 4
			b.add_theme_stylebox_override(look, box)
		b.draw.connect(func() -> void: OrderSign.draw(b, f, Vector2(b.size.x / 2.0, 17), Lobby.GOLD_BRIGHT, 0.95))
		b.tooltip_text = FORM_INFO[f][1]
		_shape_row.add_child(b)
		_shape_btns[f] = b
	_options.add_child(_shape_row)

	var extra := ways
	_skirmish_btn = _small(ways, "Shoot & back off", _order.bind({"do": "skirmish"}), "Shooters stay 11 m or more away and shoot, giving ground if chased.")
	_small(ways, "Fake retreat", _order.bind({"do": "feign"}), MORE[0][2])
	_guard_btn = _small(ways, "Guard…", func() -> void: _arm("guard"), "Then click one of your companies: they stay beside it and take on whoever comes near.")
	_swap_btn = _small(ways, "Swap with…", func() -> void: _arm("relieve"), "They are tired: click a fresh company of yours, and the two change places in good order.")
	_small(ways, "Withdraw & mend", _order.bind({"do": "withdraw"}), MORE[1][2])
	_build_corner()

	# Row 3: Context controls (Form, Target, Wing only when Target set, When, Talk)
	var strat := HBoxContainer.new()
	strat.add_theme_constant_override("separation", 8)
	_options.add_child(strat)

	strat.add_child(_mini_label("Attack whom"))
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

	strat.add_child(_mini_label("Do it"))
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

	strat.add_child(_build_herald())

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

	if Look.touch():
		var keys := Camp.text("Tap: go there or attack · Hold: wheel of orders · Hold and drag: line · Two fingers: view, or to call off an order", 11, Lobby.INK_MUTED)
		keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_options.add_child(keys)
	else:
		_build_keys()

func _act_button(row: Container, words: String, then: Callable, tip: String) -> Button:
	var b := Camp.button(words, then, 112)
	b.custom_minimum_size = Vector2(112, 31)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_disabled_color", Color(Lobby.INK_MUTED, 0.4))
	b.tooltip_text = tip
	var sign: String = {"Attack": "attack", "Hold": "hold", "Shield wall": "wall", "Fall back": "fall_back", "Advance": "advance", "Rally": "rally", "Join…": "join", "All orders": "shapes"}.get(words, "")
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.draw.connect(func() -> void: OrderSign.draw(b, _fit if b == _fit_btn else sign, Vector2(17, b.size.y / 2.0), Color(Lobby.INK_MUTED, 0.35) if b.disabled else Lobby.GOLD_BRIGHT, 0.85))
	row.add_child(b)
	_main_btns.append(b)
	return b

# what the mouse and keys do, small, down the left edge; a click on its head folds it away for good
static var keys_open := true
func _build_keys() -> void:
	var box := PanelContainer.new()
	var face := StyleBoxFlat.new()
	face.bg_color = Color(0.07, 0.055, 0.04, 0.72)
	face.set_corner_radius_all(4)
	face.set_content_margin_all(6)
	box.add_theme_stylebox_override("panel", face)
	box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.offset_left = 8
	box.tooltip_text = KEYS_MORE
	add_child(box)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 0)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(grid)
	var folded := Camp.text("Keys", 11, Lobby.INK_MUTED)
	box.add_child(folded)
	grid.visible = keys_open
	folded.visible = not keys_open
	box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			keys_open = not keys_open
			grid.visible = keys_open
			folded.visible = not keys_open
			box.reset_size()
			box.accept_event())
	for k: Array in KEYS:
		var cap := Camp.text(k[0], 12, Lobby.GOLD_BRIGHT)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(cap)
		var says := Camp.text(k[1], 12, Lobby.INK)
		grid.add_child(says)
		if k[0] == "Shift":
			_view_lbl = says

# the corner: how fast time runs, how to move the view, starting over and leaving
func _build_corner() -> void:
	_wheel = OrderWheel.new()
	add_child(_wheel)
	_wheel.chosen.connect(_from_wheel)
	_wheel.timed.connect(func(i: int) -> void: _when_pick.select(i))
	_corner = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	_corner.add_theme_stylebox_override("panel", s)
	_corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.offset_right = -8
	_corner.offset_bottom = -8
	add_child(_corner)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	_corner.add_child(rows)
	_corner_menu = VBoxContainer.new()
	_corner_menu.add_theme_constant_override("separation", 5)
	_corner_menu.visible = false
	rows.add_child(_corner_menu)
	if not game.realm:
		if not WhatIf.kept.is_empty():
			var again := Camp.button("Start this battle over", func() -> void: game._after("tweak"))
			again.tooltip_text = "Same field, same enemy, your army back in your hands to place. The enemy keeps the plan it began with, so no AI is asked."
			_corner_menu.add_child(again)
		var fresh := Camp.button("New battle", func() -> void: game._after("again"))
		fresh.tooltip_text = "Leave this one and set up another. If an AI leads the enemy, it is asked for a new plan."
		_corner_menu.add_child(fresh)
		_corner_menu.add_child(Camp.button("Leave to the menu", func() -> void: game._after("menu")))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	rows.add_child(line)
	for sp: Array in SPEEDS:
		var spd: float = sp[1]
		var b := Camp.button(sp[0], func() -> void:
			if spd == 0.0:
				game.pause()      # again to go on, at the speed he had
			else:
				game.speed = spd)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 30)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = sp[2]
		line.add_child(b)
		_speed_btns.append(b)
	if _corner_menu.get_child_count():
		var menu := Camp.button("Restart…", func() -> void: _corner_menu.visible = not _corner_menu.visible)
		menu.add_theme_font_size_override("font_size", 12)
		menu.tooltip_text = "Start over, or leave the battle."
		line.add_child(menu)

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
		_rebuild_type_chips()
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

func _slot(name: String) -> int:
	return _group_order.find(name) + 1

# the company as its button, banner and messages call it
func _title(name: String) -> String:
	var at := _slot(name)
	return "[%d] %s" % [at, _nice(name)] if at <= 9 else _nice(name)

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
	return _drag_mode == "" and _armed == "" and not _wheel.visible and not _options.visible and not _talk_row.visible and not everyone and picked.is_empty() and man == null

func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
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

func _small(row: Container, words: String, then: Callable, tip: String) -> Button:
	var b := Camp.button(words, then)
	b.custom_minimum_size = Vector2(0, 28)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_disabled_color", Color(Lobby.INK_MUTED, 0.4))
	b.tooltip_text = tip
	row.add_child(b)
	return b

# words and offers to the enemy
func _build_herald() -> MenuButton:
	var more := MenuButton.new()
	more.text = "Send a herald…"
	more.focus_mode = Control.FOCUS_NONE
	more.flat = false
	more.custom_minimum_size = Vector2(0, 28)
	more.add_theme_font_size_override("font_size", 12)
	more.tooltip_text = "Talk, offer terms, answer theirs, or yield."
	Camp.dress(more)
	var menu := more.get_popup()
	menu.add_item("Say something…", 20)
	menu.set_item_tooltip(0, "Your own words. They change nothing by themselves.")
	for i in HERALD.size():
		menu.add_item(HERALD[i][0], 30 + i)
		menu.set_item_tooltip(menu.get_item_index(30 + i), HERALD[i][2])
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 20:
			_open_talk()
		else:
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

# ---------------------------------------------------------------- the wheel
# Right-click: the orders that make sense for what he points at, round the mouse
func _open_wheel(mouse: Vector2) -> void:
	var foe := _unit_at(mouse, 1 - team)
	if foe and foe.hidden:
		foe = null
	var own := _own_at(mouse) if foe == null else ""
	if not everyone and picked.is_empty():
		if own == "" or _state(own) != "up":
			_said = "Pick your men first: click them or their card."
			return
		picked[own] = true
	var here := _ground(mouse)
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
			items.append(["skirmish", "skirmish", "Shoot, back off", "Shooters stay 11 m or more away and shoot, giving ground if chased."])
		items.append(["feign", "feign", "Fake retreat", "Pretend to run, then turn on whoever follows."])
		items.append(["fall_back", "fall_back", "Fall back", DO[2][2]])
		if not everyone and not Siege.on:
			items.append(["left", "left", "Round left", "Walk round the left end of their line, then charge into its side."])
	elif _wheel_for.own != "":
		words = _nice(own)
		items = [["guard", "guard", "Guard them", "Stay beside this company and take on whoever comes near it."],
			["relieve", "relieve", "Swap places", "This fresh company takes the place of your tired men."],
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
			items.append(["skirmish", "skirmish", "Shoot, back off", "Shooters stay 11 m or more away and shoot, giving ground if chased."])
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
		if _own_at(_wheel_for.mouse) != "" or go.is_empty():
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
				_order({"do": "charge", "target": foe.kind, "wing": Command.wing_of(Command.across(team, foe.position.x))})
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
				return "%s %s" % [str(o.do).replace("_", " ").capitalize(), _fmt_when(o.when)]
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

# is this company among those he is speaking to?
func _told(name: String) -> bool:
	return (not _own.has(name) or _state(name) != "up") if everyone else picked.has(name)

func _riders(name: String) -> bool:
	return _roll.has(name) and _roll[name].kinds.keys().any(func(k: String) -> bool: return k in Camp.RIDERS)

# Men sent off by themselves have a job of their own: horse always, foot when they go round, attack, or go far
# from the others. It ends with their next plain order, or when he calls everyone to hold or attack.
func _note_job(o: Dictionary) -> void:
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

# a company as he would say it: "Halberd", and "Halberd 2" only if there is more than one
func _nice(name: String) -> String:
	var at := name.rfind(" ")
	if at > 0 and name.substr(at + 1).is_valid_int():
		var base := name.left(at)
		if _group_order.filter(func(n: String) -> bool: return n == base or n.begins_with(base + " ")).size() == 1:
			name = base
		if game.PLURAL.has(base.replace(" ", "_")):
			name = str(game.PLURAL[base.replace(" ", "_")]) + name.substr(base.length())
	return name.left(1).to_upper() + name.substr(1)

func _list(names: Array) -> String:
	if "all" in names:
		return "Everyone"
	if names.size() > 3:
		return "%d companies" % names.size()
	return " and ".join(names.map(_nice))

# what these companies are doing, in a word or two, and how far those on the march still have to go
func _doing(names: Array) -> Array:
	var n := 0
	var count := {"running": 0, "fighting": 0, "walking": 0, "attacking": 0, "shooting": 0}
	var left := 0.0
	var fire := false
	for name: String in names:
		var c: Dictionary = game.companies["%d:%s" % [team, name]]
		fire = fire or game.clock - float(c.fire) < 3.0
		for u: Unit in c.men:
			if not u.alive() or u.safe:
				continue
			n += 1
			if u.state == "flee":
				count.running += 1
			elif u.state in ["duel", "strike", "laststand", "ride"]:
				count.fighting += 1
			elif u.order == "move" and u.state == "form" and u.position.distance_to(u.goal) > 1.5:
				count.walking += 1
				left += u.position.distance_to(u.goal)
			elif u.state == "shoot":
				count.shooting += 1
			elif u.order in ["charge", "advance"]:
				count.attacking += 1
	var most := "standing"
	for what: String in [["running", 2], ["fighting", 4], ["walking", 3], ["attacking", 3], ["shooting", 3]].filter(func(w: Array) -> bool: return count[w[0]] * w[1] > n).map(func(w: Array) -> String: return w[0]).slice(0, 1):
		most = what
	return [most, left / maxf(1.0, count.walking), fire]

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
			if o.has("target") and not o.has("wing"):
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
	_wait.append(o)
	_given += 1
	_said = _fmt_order(o)

func _fmt_when(w: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in w:
		match key:
			"time": parts.append("in %d s" % maxi(0, roundi(float(w.time) - game.battle_time())))
			"enemy_within": parts.append("when an enemy is within %d m" % int(w.enemy_within))
			"enemy_wavering": parts.append("when they waver")
			"losses": parts.append("when %d%% are lost" % roundi(float(w.losses) * 100.0))
			"arrived": parts.append("once they arrive")
			"way_open": parts.append("when a way in opens")
	return ", ".join(parts)

func _fmt_order(o: Dictionary) -> String:
	var form := str(o.get("form", ""))
	var shape: String = FORM_INFO[form][0].to_lower() if FORM_INFO.has(form) else ""
	var target := str(o.get("target", ""))
	var act := str(o.get("do", "")).replace("_", " ")
	match str(o.get("do", "")):
		"move": act = "go round, then attack" if o.get("then", "") != "" else ("take that line" if o.has("turn") else ("go there: %s" % shape if shape else "go there"))
		"hold": act = "form up: %s" % shape if shape else "stand and hold"
		"charge":
			act = "attack " + ("whoever is nearest" if target == "" else "the %s%s" % [game.PLURAL.get(target, target), " on the " + str(o.wing) if o.get("wing", "") in ["left", "right"] else ""])
		"advance": act = "walk forward and fight"
		"skirmish": act = "shoot and keep away"
		"rally": act = "come back and stand"
		"guard": act = "guard %s" % _nice(target)
		"relieve": act = "change places with %s" % _nice(target)
		"join": act = "join %s" % _nice(target)
	var who := _list(_words(o.get("who", ["all"])))
	if everyone and not _own.is_empty() and "all" not in _words(o.get("who", ["all"])):
		who = "Main body"
	var w = o.get("when", {})
	return "%s: %s%s" % [who, act, " (%s)" % _fmt_when(w) if typeof(w) == TYPE_DICTIONARY and not w.is_empty() else ""]

func _words(who: Variant) -> Array:
	return who if typeof(who) == TYPE_ARRAY else [who]

func _short(list: Array) -> String:
	return " · ".join(list.slice(0, 3)) + (" · +%d more" % (list.size() - 3) if list.size() > 3 else "")

func _waiting_text() -> String:
	var chunks: Array = []
	if _wait:
		var q: Array = []
		for o: Dictionary in _wait:
			q.append(_fmt_order(o))
		chunks.append("Next: " + _short(q))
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
	draws = draws or _wheel.visible      # and while he looks at the wheel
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
	# The view stays where he put it: only Shift, the wheel or a key moves it. Everything else he does with the mouse is for his men.
	var looking := _looks()
	Input.set_default_cursor_shape(Input.CURSOR_MOVE if looking else Input.CURSOR_ARROW)
	if _view_lbl:
		_view_lbl.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT if looking else Lobby.INK)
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
				_said = _fmt_order(o)
			else:
				var err := str(data.get("error", "no connection"))
				if "still out" in err:
					_wait.push_front(o)
					_free_at = game.battle_time() + 0.6
				else:
					_said = err)

	_orders_lbl.visible = _orders_left <= 15
	_orders_lbl.text = "%d orders left" % _orders_left

	# Selection header & context-sensitive buttons
	var st := _selected_stats()
	var some := everyone or not picked.is_empty()
	var mine: Array = _group_order.filter(func(n: String) -> bool: return _told(n) and _state(n) != "gone")
	if some:
		var who := ("Everyone" if _own.is_empty() else "Main body, without %s" % _list(_own.keys())) if everyone else _list(picked.keys())
		var now_doing := _doing(mine)
		var words := "%s, %d m to go" % [now_doing[0], roundi(now_doing[1])] if now_doing[0] == "walking" and now_doing[1] > 1.0 else str(now_doing[0])
		_sel_lbl.text = "%s: %s%s" % [who, words, ", under arrows" if now_doing[2] else ""]
	else:
		_sel_lbl.text = "Paused" if paused else "Pick a company"
	for b: Button in _main_btns:
		b.disabled = not some
	if not some:
		_armed = ""
	_attack_btn.set_pressed_no_signal(_armed == "attack")
	_more_btn.set_pressed_no_signal(_options.visible)
	for b in _round_btns:
		b.disabled = not some or everyone or Siege.on
	for pair: Array in [[_guard_btn, "guard"], [_swap_btn, "relieve"]]:
		pair[0].toggle_mode = true
		pair[0].disabled = not some or everyone
		pair[0].set_pressed_no_signal(_armed == pair[1])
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
			_sel_lbl.text = "%s: %s" % [_nice(name), _roll[name].why] if picked.size() == 1 else _sel_lbl.text + ". %s: %s" % [_nice(name), _roll[name].why]
			break
	_skirmish_btn.disabled = not st.shooters
	_rally_btn.visible = some and (st.callable > 0 or _can_free)      # each man answers it once
	_rally_btn.text = "Rally %d" % st.callable if st.callable > 0 else "Free them"
	_recall_btn.visible = everyone and not _own.is_empty()
	_recall_btn.tooltip_text = "Take %s back: your next order is for everyone." % _list(_own.keys())

	var wait_line := _waiting_text()
	_waiting_lbl.text = wait_line
	_waiting_row.visible = wait_line != "" and (_free_at - bt > 0.8 or paused or _options.visible)
	_cancel_wait_btn.visible = not _wait.is_empty()
	_watch_runners()
	var heard: Array = game.command.heard[team]
	if not heard.is_empty() and heard.back() != _heard_last:
		_heard_last = heard.back()
		_heard_at = Time.get_ticks_msec()
	for name: String in _own.keys():
		if _state(name) == "gone" or _state(name) == "held":
			_own.erase(name)
	if _armed != "join":
		_marked.clear()
	for name: String in _marked.keys():
		if _state(name) != "up":
			_marked.erase(name)
	_join_row.visible = _armed == "join"
	_join_do.disabled = _marked.size() < 2
	var sum := 0
	for name: String in _marked:
		sum += _roll[name].up
	_join_do.text = "Make them one (%d men)" % sum if _marked.size() > 1 else "Make them one"
	_join_lbl.text = "Click the cards you want as one company" if _marked.size() < 2 else "%s become one" % _list(_marked.keys())
	_join_btn.disabled = not _group_order.filter(func(n: String) -> bool: return _state(n) == "up").size() > 1
	_join_btn.set_pressed_no_signal(_armed == "join")
	if _armed == "attack":
		_note.text = "Click the enemy to attack, or press Attack again for the nearest"
	elif _armed == "join":
		_note.text = ""
	elif _armed == "guard":
		_note.text = "Click the company of yours they should guard (Escape: never mind)"
	elif _armed == "relieve":
		_note.text = "Click the fresh company that takes their place (Escape: never mind)"
	elif Time.get_ticks_msec() - _said_at < 3500:
		_note.text = _said
	elif Time.get_ticks_msec() - _heard_at < 5000:
		_note.text = _heard_last
	elif _freeable > 0:
		_note.text = "%d of yours are prisoners: pick the company beside them, then Rally" % _freeable
	elif not some:
		_note.text = "Tap your men, or their card" if Look.touch() else "Click your men or their card, or drag over several"
	else:
		_note.text = "Click where they should go, or an enemy to attack. Right-click: every other order" if _given < 3 else ""
	_note.tooltip_text = _note.text

	for i in SPEEDS.size():
		_speed_btns[i].set_pressed_no_signal(absf(game.speed - float(SPEEDS[i][1])) < 0.05)
	_all.set_pressed_no_signal(everyone)
	_all.name_is = "Everyone" if _own.is_empty() else "Main body"
	_all.men = 0
	_all.heart = 0.0

	var live_types := {}
	for name: String in _group_order:
		var btn: CompanyCard = _groups[name]
		var how := _state(name)
		btn.visible = how != "gone"
		if how == "gone":
			if picked.erase(name):
				_said = "%s: nobody left to command." % _title(name)
			continue
		var r: Dictionary = _roll[name]
		btn.set_pressed_no_signal(_armed != "join" and (picked.has(name) or (everyone and _told(name))))
		btn.ticking = _armed == "join" and how == "up"
		btn.ticked = _marked.has(name)
		btn.name_is = _nice(name)
		btn.at = _slot(name)
		btn.men = r.up if how == "up" else (r.running if how == "running" else r.held)
		btn.heart = r.morale if how == "up" else 0.0
		btn.breath = r.breath
		btn.doing = _doing([name])[0] if how == "up" else how
		btn.alarm = _alarms.has(name)
		btn.can_join = how == "up"
		btn.own_job = _own.has(name)
		var most := 0
		for k: String in r.kinds:
			if r.kinds[k] > most:
				most = r.kinds[k]
				btn.kind = k
		btn.show_it()
		if not _own.has(name):      # the card counts those who would answer to it
			_all.men += r.up
			_all.heart += r.morale * r.up
		for k: String in _roll[name].kinds:
			live_types[k] = live_types.get(k, 0) + _roll[name].kinds[k]
	_all.heart /= maxf(1.0, _all.men)
	_all.show_it()
	# as many cards as fit beside the buttons and the corner; the rest scroll
	var wide := _over.size.x
	var beside := wide >= 1240.0
	_corner.offset_bottom = -8.0 if beside else -16.0 - panel.size.y
	var cards := _chip_row.get_combined_minimum_size().x
	var taken := _corner.size.x + 16.0 if beside else 0.0
	var broad := panel.get_combined_minimum_size().x
	panel.offset_left = -taken / 2.0 - broad / 2.0
	panel.offset_right = -taken / 2.0 + broad / 2.0
	var room := wide - 390.0 - taken - 24.0
	_cards_scroll.custom_minimum_size = Vector2(minf(cards, room), CompanyCard.SIZE.y + (0.0 if cards <= room else 10.0))
	var spread := false
	for k: String in _type_btns:
		var b: Button = _type_btns[k]
		var cnt: int = int(live_types.get(k, 0))
		b.visible = cnt > 0
		spread = spread or _group_order.filter(func(n: String) -> bool: return _state(n) == "up" and _roll[n].kinds.has(k)).size() > 1
		b.text = "%s %d" % [game.PLURAL.get(k, k).capitalize(), cnt]
	(_type_row.get_parent().get_parent() as Control).visible = spread      # one company of each kind: the cards do it

# an order got there, or did not: say so over the companies it was meant for
func _on_arrived(t: int, o: Dictionary, status: String, detail: String) -> void:
	if t != team:
		return
	var words := "Order received" if status == "ok" else ("Too late" if status == "stale" else "Not done")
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
		if not _told(name):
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
	if (front.dot(to_foe) < 0.0) != Input.is_key_pressed(KEY_CTRL):      # Ctrl turns their backs to him: a flank refused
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
# is the mouse moving the view just now? Then it orders nobody
func _looks() -> bool:
	return _drag_mode == "pan" or (_drag_mode == "" and Input.is_key_pressed(KEY_SHIFT) and get_viewport().gui_get_hovered_control() == null)

func _own_at(mouse: Vector2) -> String:
	var name := _banner_at(mouse)
	if name == "":
		var held := _unit_at(mouse, team)
		name = held.group if held and held.state != "flee" else ""
	return name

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
			var bg := _banner_at(event.position)
			if bg != "":
				_hov_group = bg
			else:
				var hu := _unit_at(event.position, team)
				_hov_group = hu.group if hu else ""
	elif event is InputEventMouseButton:
		var button: int = event.button_index
		# with men picked, the left button orders them just as the right one does, unless he presses on men of his own
		var some := everyone or not picked.is_empty()
		var by_hand: bool = button == MOUSE_BUTTON_LEFT and (_drag_mode == "line" if not event.pressed else (_drag_mode == "" and not event.shift_pressed and not event.alt_pressed
			and (_armed == "attack" or (some and _armed == "" and _own_at(event.position) == ""))))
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
				var mine := _own_at(event.position)
				var from := _ground(event.position)
				if mine != "" and not event.shift_pressed and _armed == "" and from != Vector3.INF:      # he has hold of his men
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
						_toggle_field(bg, event.shift_pressed)
						if _edge_of(_roll[bg].mid) != Vector2.INF:
							_look(bg)
					else:
						var hit := _unit_at(event.position, team)
						if hit:
							man = hit
							_toggle_field(hit.group, event.shift_pressed)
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
		elif button == MOUSE_BUTTON_RIGHT and (_drag_mode == "lead" or (_drag_mode == "line" and event.pressed)):      # the other button: think better of it
			if event.pressed:
				call_off()
				_said = "Called off."
				get_viewport().set_input_as_handled()
		elif button == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
			if event.pressed and not some:
				_open_wheel(event.position)
				get_viewport().set_input_as_handled()
				return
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
				elif not by_hand:
					call_off()
					_open_wheel(event.position)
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
		var tag := _tag_of(name) if is_sel or is_hov or trouble or _state(name) != "up" or _slot(name) > 9 or Look.touch() else str(_slot(name))
		if _own.has(name):
			tag += " · sent off"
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
		var receipt := _receipt(name) if is_sel else ""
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
			if b.has("why") and b.way and not cam.is_position_behind(b.way[0]):      # not the way he would think: say why, at the bend
				_draw_banner(cam.unproject_position(b.way[0]), "Going round: %s" % b.why, 1.0, false, true, 1.0)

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
				var foe := _foe_ahead(prev.mid, prev.front)
				words = ("Bring them here" if prev.get("pulled", false) else "Move here") + (", facing their %s" % foe if foe != "" else "")
			_draw_banner(get_viewport().get_mouse_position() + Vector2(0, -50), "%s · %d m wide" % [words, roundi(prev.length)] if prev.order.has("form") else words, 1.0, true, false, 1.0)

# whom a line at this place would look at: the nearest in front of it
func _foe_ahead(at: Vector3, front: Vector3) -> String:
	var near := 60.0
	var kind := ""
	for u: Unit in game.men:
		if u.team != team and u.alive() and not u.safe and u.state != "flee" and game.command._seen(team, u):
			var to := u.position - at
			if to.length() < near and to.normalized().dot(front) > 0.6:
				near = to.length()
				kind = u.kind
	return str(game.PLURAL.get(kind, kind))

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
