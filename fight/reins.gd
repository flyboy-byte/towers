class_name Reins
extends CanvasLayer
# How a player at this computer leads the battle: box-select, number keys, a few
# orders, right-click to move or attack, right-drag to draw a line.
# Every order travels the exact same war-room road and limits as an AI general.

const DO := [
	["Hold", "hold", "Stand ground; still fights anyone who comes close. Under arrows they get down behind shields and shoot back."],
	["Advance", "advance", "Walk forward in formation and fight."],
	["Charge", "charge", "Run at the enemy. Uses Target and Wing if set."],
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
	"hedge": ["Pike hedge", "Deep pikes/spears; strong front, cannot turn quickly."],
	"checker": ["Checkerboard", "Blocks with gaps so fresh men can step forward."],
}
const TARGET_KINDS := [
	"archer", "crossbow", "ballista", "javelin", "firepot",
	"horse", "lancer", "knight",
	"shield", "pike", "spearman", "heavy_spear", "sword", "halberd", "axe", "berserker", "netman", "levy",
	"standard", "drummer", "sergeant", "surgeon", "carpenter",
]
const WINGS := [
	["Any wing", "", "Charge the target wherever they are."],
	["Left", "left", "Charge only the enemy left wing (as you see it)."],
	["Centre", "centre", "Charge only the enemy centre."],
	["Right", "right", "Charge only the enemy right wing (as you see it)."],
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
	["Pause  Space", 0.0, "Freeze the battle and runner cooldowns (Space)."],
	["Slow  -", 0.3, "0.3× speed (- or Alt+1)."],
	["Normal  =", 1.0, "Normal speed (= or Alt+2)."],
	["Fast  ]", 2.5, "2.5× speed (] or Alt+3)."],
]
const MAX_ORDERS := 40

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
var _options: VBoxContainer      # everything behind "More"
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
var _said := ""
var _over: Control
var _font := ThemeDB.fallback_font

# Interaction state
var _drag_mode := ""              # "", "box", "line"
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
	_runner_bar.custom_minimum_size = Vector2(92, 10)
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
	_waiting_lbl.custom_minimum_size = Vector2(680, 0)
	_waiting_row.add_child(_waiting_lbl)
	_cancel_wait_btn = Camp.button("Cancel queued", func() -> void:
		if not _wait.is_empty():
			var dropped: Dictionary = _wait.pop_back()
			_said = "Cancelled: %s" % _fmt_order(dropped))
	_cancel_wait_btn.custom_minimum_size = Vector2(0, 22)
	_cancel_wait_btn.add_theme_font_size_override("font_size", 11)
	_cancel_wait_btn.tooltip_text = "Cancel the last order still waiting for the runner"
	_waiting_row.add_child(_cancel_wait_btn)

	_feed_lbl = Camp.text("", 12, Lobby.INK)
	_feed_lbl.visible = false
	col.add_child(_feed_lbl)
	_field_lbl = Camp.text("", 12, Lobby.INK_MUTED)
	_field_lbl.clip_text = true
	col.add_child(_field_lbl)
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
	_type_row = _strip(_options, _mini_label("All of a kind"))

	_build_card()
	for c in game.companies.values():
		if c.team == team:
			var name: String = c.name
			_group_order.append(name)
			var b := Camp.button(name, func() -> void: _toggle(name, true))
			b.toggle_mode = true
			b.custom_minimum_size = Vector2(0, 26)
			b.add_theme_font_size_override("font_size", 12)
			b.tooltip_text = "Click to add/remove this company. Keys 1–9 pick the first nine."
			_chip_row.add_child(b)
			_groups[name] = b
	_rebuild_type_chips()

	# Row 2: Big primary buttons + context-sensitive Shoot / Rally + More menu
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 6)
	col.add_child(acts)
	for d: Array in DO:
		if d[1] == "advance":
			continue
		var b := Camp.button(d[0], _order.bind({"do": d[1]}), 106)
		b.custom_minimum_size = Vector2(106, 38)
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = d[2]
		acts.add_child(b)
		_main_btns.append(b)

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
	_rally_btn.custom_minimum_size = Vector2(82, 38)
	_rally_btn.add_theme_font_size_override("font_size", 14)
	_rally_btn.add_theme_color_override("font_color", Lobby.GOLD_BRIGHT)
	_rally_btn.tooltip_text = "Once per group: call fleeing/wavering men back; works best near your standard."
	acts.add_child(_rally_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(spacer)
	_more_btn = Camp.button("More", func() -> void:
		_options.visible = not _options.visible)
	_more_btn.custom_minimum_size = Vector2(80, 38)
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
	_form_pick.add_item("Keep")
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
	_target_pick.tooltip_text = "Enemy soldier kind to go for when you press Charge."
	_target_pick.item_selected.connect(func(_i: int) -> void: _sync_wing())
	strat.add_child(_target_pick)
	_refresh_targets()

	_wing_wrap = HBoxContainer.new()
	_wing_wrap.add_theme_constant_override("separation", 4)
	strat.add_child(_wing_wrap)
	_wing_wrap.add_child(_mini_label("Wing"))
	_wing_pick = _mini_choice()
	_wing_pick.tooltip_text = "Which part of the enemy line to charge."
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

	# Footer: Speed buttons + clear controls hint
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	col.add_child(foot)
	for sp: Array in SPEEDS:
		var spd: float = sp[1]
		var b := Camp.button(str(sp[0]).get_slice("  ", 0) if Look.touch() else sp[0], func() -> void: game.speed = spd)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 24)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = sp[2]
		foot.add_child(b)
		_speed_btns.append(b)
	var keys := Camp.text("Hold: move or attack · Hold and drag: line · Two fingers: view" if Look.touch() else "Right-click: move or attack · Right-drag: line · WASD/QE: cam · C: story cam · Tab: plans", 11, Lobby.INK_MUTED)
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(keys)

# nothing open or picked, so Escape would leave the battle
func idle() -> bool:
	return _drag_mode == "" and not _options.visible and not _talk_row.visible and not everyone and picked.is_empty() and man == null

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
	scroll.custom_minimum_size = Vector2(720, 34)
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
	var free: int = game.accord.reachable(team).size()
	if free > 0:
		parts.push_front("%d of yours can be freed: pick the company beside them and press Rally" % free)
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
		var key := "%d:%s" % [team, name]
		if not game.companies.has(key):
			continue
		var has := false
		for u: Unit in game.companies[key].men:
			if u.alive() and u.state != "flee" and u.kind == kind:
				has = true
				break
		if has:
			picked[name] = true

func _own_names() -> Array:
	return _group_order.duplicate()

func _living_in(name: String) -> int:
	var key := "%d:%s" % [team, name]
	if not game.companies.has(key):
		return 0
	var n := 0
	for u: Unit in game.companies[key].men:
		n += 1 if u.alive() and u.state != "flee" else 0
	return n

func _selected_stats() -> Dictionary:
	var out := {"men": 0, "companies": 0, "shooters": false, "shaken": 0, "kinds": {}}
	var use_all := everyone
	for name: String in _group_order:
		if not use_all and not picked.has(name):
			continue
		var key := "%d:%s" % [team, name]
		if not game.companies.has(key):
			continue
		var any_alive := false
		for u: Unit in game.companies[key].men:
			if not u.alive():
				continue
			if u.state in ["flee", "waver"]:
				out.shaken += 1
				continue
			any_alive = true
			out.men += 1
			out.kinds[u.kind] = true
			if u.kind in SHOOTERS:
				out.shooters = true
		if any_alive:
			out.companies += 1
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
	_target_pick.set_item_tooltip(0, "Charge the nearest enemy.")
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
	var wi := _when_pick.selected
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
	if later:
		chunks.append("Later: " + _short(later))
	return "   |   ".join(chunks)

func _process(delta: float) -> void:
	visible = not game.over
	_show_man()
	_over.queue_redraw()
	if game.over:
		return
	_target_tick -= delta
	if _target_tick <= 0.0:
		_target_tick = 0.5
		_refresh_targets()
		_tell_field()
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
				_free_at = game.battle_time() + float(data.get("next_order_in_seconds", 8.0))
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
	_runner_bar.value = 1.0 if ready else clampf(1.0 - left_f / 8.0, 0.0, 1.0)
	var rfill := _runner_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if rfill:
		rfill.bg_color = Lobby.STATUS_AI if ready else (Color(0.45, 0.68, 0.92) if paused else Lobby.STATUS_WAIT)
	_runner_lbl.text = "Paused" if paused else ("Ready" if ready else "Wait %ds" % ceili(left_f))
	_runner_lbl.add_theme_color_override("font_color", Color(0.6, 0.8, 1.0) if paused else (Lobby.STATUS_AI if ready else Lobby.STATUS_WAIT))
	_orders_lbl.text = "%d/%d left" % [_orders_left, MAX_ORDERS]

	# Selection header & context-sensitive buttons
	var st := _selected_stats()
	var some := everyone or not picked.is_empty()
	var sel_name := "Everyone" if everyone else (str(picked.keys()[0]) if picked.size() == 1 else "%d companies" % picked.size())
	_sel_lbl.text = ("%s · %d men" % [sel_name, st.men] + (" · %d shaken" % st.shaken if st.shaken > 0 else "")) if some else "Pick a company"
	for b: Button in _main_btns:
		b.visible = some
	for name: String in picked:
		var c: Dictionary = game.companies.get("%d:%s" % [team, name], {})
		if not c.is_empty() and float(c.shaken) > game.clock:
			_sel_lbl.text += " · %s %s: Fall back to get out, or send help" % [name, c.why]
			break
	_skirmish_btn.visible = st.shooters
	_rally_btn.visible = some and (st.shaken > 0 or not game.accord.reachable(team, _who()).is_empty())

	var wait_line := _waiting_text()
	_waiting_lbl.text = wait_line
	_waiting_row.visible = wait_line != ""
	_cancel_wait_btn.visible = not _wait.is_empty()
	_watch_runners()
	_note.text = _said if _said else ("Tap a company, then hold where to go or whom to attack." if Look.touch() else "Click a company, then right-click where to go or whom to attack.")

	for i in SPEEDS.size():
		_speed_btns[i].set_pressed_no_signal(absf(game.speed - float(SPEEDS[i][1])) < 0.05)
	_all.set_pressed_no_signal(everyone)

	# Number living companies 1..9 cleanly
	var live_idx := 0
	for name: String in _group_order:
		var btn: Button = _groups[name]
		var n := _living_in(name)
		btn.visible = n > 0
		if n == 0:
			picked.erase(name)
			continue
		live_idx += 1
		btn.set_pressed_no_signal(picked.has(name))
		btn.text = ("[%d] %s %d" % [live_idx, name, n]) if live_idx <= 9 else ("%s %d" % [name, n])

	# Type chip highlights
	var live_types := {}
	for name: String in _group_order:
		var key := "%d:%s" % [team, name]
		if game.companies.has(key):
			for u: Unit in game.companies[key].men:
				if u.alive() and u.state != "flee":
					live_types[u.kind] = live_types.get(u.kind, 0) + 1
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

func _banner_at(mouse: Vector2) -> String:
	for i in range(_banner_rects.size() - 1, -1, -1):
		var entry: Array = _banner_rects[i]
		if (entry[1] as Rect2).has_point(mouse):
			return str(entry[0])
	return ""

func _line_order_preview() -> Dictionary:
	if _line_start == Vector3.INF or _line_cur == Vector3.INF:
		return {}
	var mid := (_line_start + _line_cur) / 2.0
	var drag_len := Vector2(_line_cur.x - _line_start.x, _line_cur.z - _line_start.z).length()
	var st := _selected_stats()
	var n := maxi(1, int(st.men))
	var chosen_form := "line"
	if drag_len < maxi(3.5, n * 0.25):
		chosen_form = "column"
	elif drag_len < n * 0.55:
		chosen_form = "wall"
	elif drag_len > n * 1.15:
		chosen_form = "loose"
	var side_m := snappedf(clampf(Command.across(team, mid.x), -World.half, World.half), 0.1)
	var ahead_m := snappedf(clampf(Command.ahead(team, mid.z), 2.0 - World.edge, World.edge - 2.0), 0.1)
	return {"mid": mid, "length": drag_len, "form": chosen_form, "side": side_m, "ahead": ahead_m, "men": n}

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
			var want: int = kc - KEY_1
			var seen := 0
			for name: String in _group_order:
				if _living_in(name) > 0:
					if seen == want:
						_toggle(name, event.shift_pressed)
						man = null
						break
					seen += 1
			get_viewport().set_input_as_handled()
			return
		match kc:
			KEY_MINUS, KEY_BRACKETLEFT:
				game.speed = 0.3
			KEY_EQUAL:
				game.speed = 1.0
			KEY_BRACKETRIGHT:
				game.speed = 2.5
			KEY_ESCAPE:
				if _drag_mode != "":
					_drag_mode = ""
					_line_start = Vector3.INF
					_line_cur = Vector3.INF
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
		if _drag_mode == "box":
			_box_cur = event.position
			get_viewport().set_input_as_handled()
		elif _drag_mode == "line":
			var at := _ground(event.position)
			if at != Vector3.INF:
				_line_cur = at
			get_viewport().set_input_as_handled()
		else:
			var foe := _unit_at(event.position, 1 - team)
			_hov_foe = foe if foe and not foe.hidden and (everyone or not picked.is_empty()) else null
			var bg := _banner_at(event.position)
			if bg != "":
				_hov_group = bg
			else:
				var hu := _unit_at(event.position, team)
				_hov_group = hu.group if hu else ""
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.alt_pressed:
			if event.pressed:
				_drag_mode = "box"
				_box_start = event.position
				_box_cur = event.position
				get_viewport().set_input_as_handled()
			elif _drag_mode == "box":
				_drag_mode = ""
				if _box_start.distance_to(_box_cur) < 8.0:
					# Single click selects a whole company (plus read-only soldier bio card if directly on a man)
					var bg := _banner_at(event.position)
					if bg != "":
						man = null
						_toggle(bg, event.shift_pressed)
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
				else:
					var rect := Rect2(_box_start, _box_cur - _box_start).abs()
					var cam: Camera3D = game.cam
					if not event.shift_pressed or everyone:
						_clear_pick()
					man = null
					for u: Unit in game.men:
						if u.team == team and u.alive() and u.state != "flee" and not cam.is_position_behind(u.position):
							if rect.has_point(cam.unproject_position(u.position + Vector3(0, 0.7, 0))):
								picked[u.group] = true
				get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not event.shift_pressed:
			if event.pressed:
				_r_press = event.position
				var at := _ground(event.position)
				if at != Vector3.INF:
					_drag_mode = "line"
					_line_start = at
					_line_cur = at
				get_viewport().set_input_as_handled()
			elif _drag_mode == "line" or _r_press != Vector2.INF:
				var dragged := _r_press.distance_to(event.position) > 18.0
				_r_press = Vector2.INF
				if dragged:
					var prev := _line_order_preview()
					_drag_mode = ""
					_line_start = Vector3.INF
					_line_cur = Vector3.INF
					if not prev.is_empty():
						_order({"do": "move", "side": prev.side, "ahead": prev.ahead, "form": prev.form})
				else:
					_drag_mode = ""
					_line_start = Vector3.INF
					_line_cur = Vector3.INF
					var foe := _unit_at(event.position, 1 - team)
					if foe and not foe.hidden:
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
	var live_idx := 0
	for name: String in _group_order:
		var key := "%d:%s" % [team, name]
		if not game.companies.has(key):
			continue
		var c: Dictionary = game.companies[key]
		var up := 0
		var morale := 0.0
		var mid := Vector3.ZERO
		for u: Unit in c.men:
			if u.alive() and u.state != "flee":
				up += 1
				morale += u.morale
				mid += u.position
		if up == 0:
			continue
		live_idx += 1
		mid /= up
		morale /= up
		var is_sel := picked.has(name)
		var is_hov := name == _hov_group
		var mark: Array = _arrived.get(name, [-10000, ""])
		if Time.get_ticks_msec() - int(mark[0]) < 2000 and not cam.is_position_behind(mid + Vector3(0, 2.8, 0)):
			_draw_banner(cam.unproject_position(mid + Vector3(0, 2.8, 0)) + Vector2(0, -42), str(mark[1]), 1.0, true, false, 1.0)
		if is_sel or is_hov:
			for u: Unit in c.men:
				if u.alive() and u.state != "flee" and not cam.is_position_behind(u.position):
					_over.draw_circle(cam.unproject_position(u.position), 5.0 if is_sel else 4.0, Color(Lobby.GOLD_BRIGHT, 0.9 if is_sel else 0.5), false, 1.8 if is_sel else 1.2)
		if far > 0.05 and not cam.is_position_behind(mid + Vector3(0, 2.8, 0)):
			var p := cam.unproject_position(mid + Vector3(0, 2.8, 0)) - Vector2(0, 22)
			var tag := ("[%d] %s %d" % [live_idx, name, up]) if live_idx <= 9 else ("%s %d" % [name, up])
			# in trouble: say why on the banner, while there is still time to answer
			var trouble: bool = float(c.shaken) > game.clock
			if trouble:
				tag += " · %s" % c.why
			var rect := _draw_banner(p, tag, morale, is_sel, is_hov, far)
			if trouble:
				_over.draw_rect(rect.grow(2.0), Color(1.0, 0.4, 0.2, far), false, 2.0)
			_banner_rects.append([name, rect])

	if man and man.alive() and not cam.is_position_behind(man.position):
		_over.draw_circle(cam.unproject_position(man.position), 9.0, Lobby.GOLD_BRIGHT, false, 2.2)

	# where they were told to go: hollow while waiting for the runner, solid while he rides
	for o: Dictionary in _wait:
		_draw_move(o, false)
	for o: Dictionary in _riding:
		_draw_move(o, true)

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

	# Right-drag line preview (shows exact midpoint + chosen formation)
	if _drag_mode == "line" and _line_start != Vector3.INF and _line_cur != Vector3.INF:
		var prev := _line_order_preview()
		if not prev.is_empty() and prev.length > 1.5:
			var a := cam.unproject_position(_line_start) if not cam.is_position_behind(_line_start) else Vector2.INF
			var b := cam.unproject_position(_line_cur) if not cam.is_position_behind(_line_cur) else Vector2.INF
			if a != Vector2.INF and b != Vector2.INF:
				_over.draw_line(a, b, Lobby.GOLD_BRIGHT, 3.0)
				# the company as it will stand: the same places the captains will give them
				var mid_v: Vector3 = prev.mid
				var back := Vector3(0, 0, -1.0 if team == 0 else 1.0)
				var places := Form.slots(mini(150, int(prev.men)), str(prev.form), false)
				var feet: Array[Vector2] = []
				for v: Vector2 in places:
					var at := mid_v + Vector3(v.x, 0, 0) + back * v.y
					at.y = World.ground(at.x, at.z) + 0.05
					if not cam.is_position_behind(at):
						var head := cam.unproject_position(at + Vector3(0, 1.5, 0))
						var foot := cam.unproject_position(at)
						_over.draw_line(foot, head, Color(Lobby.GOLD_BRIGHT, 0.3), clampf((foot.y - head.y) * 0.3, 2.0, 14.0))
						_over.draw_circle(head, clampf((foot.y - head.y) * 0.16, 1.5, 7.0), Color(Lobby.GOLD_BRIGHT, 0.45))
						feet.append(foot)
				if feet.size() > 2:
					var hull := Geometry2D.convex_hull(PackedVector2Array(feet))
					if hull.size() > 3 and not Geometry2D.triangulate_polygon(hull.slice(0, -1)).is_empty():
						_over.draw_colored_polygon(hull.slice(0, -1), Color(Lobby.GOLD, 0.14))
				var dir_f := Vector3(0, 0, 1.0 if team == 0 else -1.0)
				var tip_v := mid_v + dir_f * 4.5
				if not cam.is_position_behind(mid_v) and not cam.is_position_behind(tip_v):
					var ms := cam.unproject_position(mid_v)
					var ts := cam.unproject_position(tip_v)
					_over.draw_line(ms, ts, Lobby.GOLD_BRIGHT, 3.0)
					var fl: String = str(FORM_INFO.get(prev.form, [prev.form, ""])[0])
					_draw_banner(ms + Vector2(0, -18), "Move · %s" % fl, 1.0, true, false, 1.0)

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
