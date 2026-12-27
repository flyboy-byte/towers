class_name Reins
extends CanvasLayer
# How a player at this computer leads the battle: pick companies, click an order, or
# right-click where they should go. Orders take the same road as an agent's.

const DO := [
	["Hold", "hold", "Stand ground; still fights anyone who comes close."],
	["Advance", "advance", "Walk forward in formation and fight."],
	["Charge", "charge", "Run at the enemy. Uses Target and Wing if set."],
	["Fall back", "fall_back", "Give ground while facing the enemy, then hold."],
]
const MORE := [
	["Shoot, keep away", "skirmish", "Shooters stay 11 m+ away and fire, backing off if chased."],
	["Fake retreat", "feign", "Pretend to flee ~6 s, then turn and charge pursuers (may scare nearby friends)."],
	["Rally runaways", "rally", "Once per group: call fleeing men back; works best near your standard."],
	["Withdraw and mend (once)", "withdraw", "Once a battle: call everyone back to rest and mend if unchased."],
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
	"line": "Two ranks; the standard fighting line.",
	"wall": "Shoulder to shoulder; shields/pikes protect, slow, won't break.",
	"loose": "Wide gaps against arrows; weak to horses and melee.",
	"wedge": "Pointed drive; best for riders charging through.",
	"ring": "Faces every way, shooters inside; for being surrounded.",
	"column": "Three wide; moves quickly through a gap.",
	"roof": "Overhead shields stop arrows; slow, weak to heavy blows and fire.",
	"hedge": "Deep pikes/spears; strong front, cannot turn quickly.",
	"checker": "Blocks with gaps so fresh men can step forward.",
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
	["Slow  1", 0.3, "0.3× speed; runner cooldown scales with battle time (1)."],
	["Normal  2", 1.0, "Normal speed (2)."],
	["Fast  3", 2.5, "2.5× speed; runner cooldown scales with battle time (3)."],
]
const MAX_ORDERS := 40

var game
var team := 0
var picked := {}                  # group names; none means everyone
var man: Unit = null              # or one soldier alone
var _card: PanelContainer
var _who_is: Label
var _feels: Label
var _bars: Array[ProgressBar] = []
var _his: Button
var _calm_at := 0.0               # one man at a time, in battle time
var _groups := {}                 # group -> its button
var _all: Button
var _note: Label
var _meta: Label
var _waiting_lbl: Label
var _row: HFlowContainer
var _form_pick: OptionButton
var _target_pick: OptionButton
var _wing_pick: OptionButton
var _when_pick: OptionButton
var _guard_menu: PopupMenu
var _relieve_menu: PopupMenu
var _talk_row: HBoxContainer
var _talk_box: LineEdit
var _speed_btns: Array[Button] = []
var _wait: Array = []             # orders whose runner has not left yet
var _free_at := 0.0               # battle time when the next runner may go
var _orders_left := MAX_ORDERS
var _target_tick := 0.0
var _busy := false
var _said := ""
var _press := Vector2.INF
var _twice := false
var _over: Control

func _ready() -> void:
	layer = 6
	# whoever leads stands behind his own men; C gives the story camera
	var cam: StoryCamera = game.cam
	cam.manual = true
	cam.want = Vector3(0, 0, (-1.0 if team == 0 else 1.0) * (Land.gap() + 2.0))
	cam.yaw = 0.0 if team == 0 else PI
	cam.pitch = 0.62
	cam.dist = 40.0
	game.hud.hint("")
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)

	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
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

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	col.add_child(top)
	_note = Camp.text("", 13, Lobby.INK_MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.clip_text = true
	top.add_child(_note)
	_meta = Camp.text("", 12, Lobby.GOLD)
	top.add_child(_meta)

	_waiting_lbl = Camp.text("", 12, Lobby.GOLD_BRIGHT)
	_waiting_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_waiting_lbl.custom_minimum_size = Vector2(760, 0)
	_waiting_lbl.visible = false
	col.add_child(_waiting_lbl)

	_row = HFlowContainer.new()
	_row.custom_minimum_size = Vector2(760, 0)
	col.add_child(_row)

	_build_card()
	_all = Camp.button("Everyone", func() -> void:
		picked.clear()
		man = null)
	_all.toggle_mode = true
	_all.tooltip_text = "Order your whole army at once."
	_row.add_child(_all)
	for c in game.companies.values():
		if c.team == team:
			var name: String = c.name
			var b := Camp.button(name, func() -> void: _toggle(name, true))
			b.toggle_mode = true
			b.tooltip_text = "Select or deselect this company."
			_row.add_child(b)
			_groups[name] = b

	# Row 1: the four big buttons stay prominent, plus More... menu
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 6)
	col.add_child(acts)
	for d: Array in DO:
		var b := Camp.button(d[0], _order.bind({"do": d[1]}), 106)
		b.custom_minimum_size = Vector2(106, 36)
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = d[2]
		acts.add_child(b)
	acts.add_child(_build_more())

	# Row 2: small clear strategy row
	var strat := HFlowContainer.new()
	strat.add_theme_constant_override("h_separation", 8)
	strat.add_theme_constant_override("v_separation", 4)
	col.add_child(strat)

	strat.add_child(_mini_label("Form"))
	_form_pick = _mini_choice()
	_form_pick.tooltip_text = "Formation to take on the next order."
	_form_pick.add_item("Keep")
	_form_pick.set_item_metadata(0, "")
	_form_pick.set_item_tooltip(0, "Keep their current formation.")
	for f: String in Form.NAMES:
		var idx := _form_pick.item_count
		_form_pick.add_item(f.capitalize())
		_form_pick.set_item_metadata(idx, f)
		_form_pick.set_item_tooltip(idx, str(FORM_INFO.get(f, "")))
	strat.add_child(_form_pick)

	strat.add_child(_mini_label("Target"))
	_target_pick = _mini_choice()
	_target_pick.tooltip_text = "Enemy soldier kind to go for when you press Charge."
	_target_pick.item_selected.connect(func(_i: int) -> void: _sync_wing())
	strat.add_child(_target_pick)
	_refresh_targets()

	strat.add_child(_mini_label("Wing"))
	_wing_pick = _mini_choice()
	_wing_pick.tooltip_text = "Which part of the enemy line to charge (pick a Target first)."
	for w: Array in WINGS:
		var idx := _wing_pick.item_count
		_wing_pick.add_item(w[0])
		_wing_pick.set_item_metadata(idx, w[1])
		_wing_pick.set_item_tooltip(idx, w[2])
	_sync_wing()
	strat.add_child(_wing_pick)

	strat.add_child(_mini_label("When"))
	_when_pick = _mini_choice()
	_when_pick.tooltip_text = "Keep this order until a moment comes (no extra runner wait when it fires)."
	for w: Array in WHEN_OPTS:
		var idx := _when_pick.item_count
		_when_pick.add_item(w[0])
		_when_pick.set_item_tooltip(idx, w[2])
	strat.add_child(_when_pick)

	var talk_btn := Camp.button("Talk…", _toggle_talk)
	talk_btn.custom_minimum_size = Vector2(0, 26)
	talk_btn.add_theme_font_size_override("font_size", 13)
	talk_btn.tooltip_text = "Send words to the enemy. Changes nothing by itself."
	strat.add_child(talk_btn)

	# Optional inline talk row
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

	# Footer: clickable slow / pause buttons with key labels
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	col.add_child(foot)
	for sp: Array in SPEEDS:
		var spd: float = sp[1]
		var b := Camp.button(sp[0], func() -> void: game.speed = spd)
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 24)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = sp[2]
		foot.add_child(b)
		_speed_btns.append(b)
	var keys := Camp.text("drag: turn · wheel: zoom · C: camera · Tab: plans", 12, Lobby.INK_MUTED)
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(keys)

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
	more.text = "More…"
	more.focus_mode = Control.FOCUS_NONE
	more.flat = false
	more.custom_minimum_size = Vector2(86, 36)
	more.add_theme_font_size_override("font_size", 14)
	more.tooltip_text = "Special orders (guard, fake retreat, swap, rally, skirmish, withdraw) and herald."
	Camp.dress(more)
	var menu := more.get_popup()

	_guard_menu = PopupMenu.new()
	_guard_menu.id_pressed.connect(func(id: int) -> void: _order_company_target("guard", id))
	menu.add_child(_guard_menu)

	_relieve_menu = PopupMenu.new()
	_relieve_menu.id_pressed.connect(func(id: int) -> void: _order_company_target("relieve", id))
	menu.add_child(_relieve_menu)

	# Shoot, Fake retreat, Rally
	for i in 3:
		var d: Array = MORE[i]
		menu.add_item(d[0], i)
		menu.set_item_tooltip(menu.get_item_index(i), d[2])
	menu.add_submenu_node_item("Guard a company…", _guard_menu, 10)
	menu.set_item_tooltip(menu.get_item_index(10), "Stay beside one of your companies and fight whoever nears it.")
	menu.add_submenu_node_item("Swap with fresh…", _relieve_menu, 11)
	menu.set_item_tooltip(menu.get_item_index(11), "Pick a tired company first, then choose a fresh one to take its place.")
	menu.add_item(MORE[3][0], 3)
	menu.set_item_tooltip(menu.get_item_index(3), MORE[3][2])

	menu.add_separator("Send a herald")
	menu.add_item("Talk to enemy…", 20)
	menu.set_item_tooltip(menu.get_item_index(20), "Send a short custom message (changes nothing by itself).")
	for i in HERALD.size():
		var h: Array = HERALD[i]
		menu.add_item(h[0], 30 + i)
		menu.set_item_tooltip(menu.get_item_index(30 + i), h[2])

	menu.about_to_popup.connect(_fill_company_menus)
	menu.id_pressed.connect(func(id: int) -> void:
		if id < MORE.size():
			_order({"do": MORE[id][1]})
		elif id == 20:
			_open_talk()
		elif id >= 30 and id < 30 + HERALD.size():
			var h: Array = HERALD[id - 30]
			game.war.seat(team, "parley", {"kind": h[1], "message": h[0]}, func(ok: bool, data: Dictionary) -> void:
				_said = "The herald rides." if ok else str(data.get("error", "no connection"))))
	return more

func _own_names() -> Array:
	var out: Array = []
	for c in game.companies.values():
		if c.team == team:
			out.append(str(c.name))
	return out

func _living_in(name: String) -> int:
	var key := "%d:%s" % [team, name]
	if not game.companies.has(key):
		return 0
	var n := 0
	for u: Unit in game.companies[key].men:
		n += 1 if u.alive() and u.state != "flee" else 0
	return n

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
	var no_target := _selected_target() == ""
	_wing_pick.disabled = no_target
	if no_target:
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

# what he would say if you asked him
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

func _build_card() -> void:
	_card = PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Lobby.UMBER_DEEP
	s.border_color = Lobby.GOLD_DIM
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(10)
	_card.add_theme_stylebox_override("panel", s)
	_card.visible = false
	add_child(_card)
	var col := VBoxContainer.new()
	_card.add_child(col)
	_who_is = Camp.text("", 15, Lobby.GOLD_BRIGHT)
	col.add_child(_who_is)
	_feels = Camp.text("", 14)
	col.add_child(_feels)
	for b: Array in [["Health", Color(0.75, 0.2, 0.17)], ["Breath", Color(0.35, 0.6, 0.8)], ["Courage", Color(0.85, 0.68, 0.3)]]:
		var line := HBoxContainer.new()
		var l := Camp.text(b[0], 12, Lobby.INK_MUTED)
		l.custom_minimum_size = Vector2(58, 0)
		line.add_child(l)
		var bar := ProgressBar.new()
		bar.max_value = 1.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 9)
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
	_his = Camp.button("Take his whole company", func() -> void:
		if man:
			_toggle(man.group, false))
	col.add_child(_his)

func _show_man() -> void:
	_card.visible = man != null
	if man == null:
		return
	var mine := man.team == team
	_who_is.text = "%s · %s%s" % [name_of(man), man.kind.replace("_", " "), " · %d killed" % man.kills if man.kills else ""]
	_feels.text = _feeling(man) if mine or not man.alive() else ("He looks badly hurt." if man.hp < man.k.hp * 0.4 else "The enemy.")
	for i in 3:
		_bars[i].get_parent().visible = mine and man.alive()
		_bars[i].value = clampf([man.hp / man.k.hp, man.stamina, man.morale][i], 0.0, 1.0)
	_his.visible = mine and man.alive()
	_card.reset_size()
	var cam: Camera3D = game.cam
	var view := get_viewport().get_visible_rect().size
	var p := cam.unproject_position(man.position + Vector3(0, 1.6, 0)) + Vector2(34, -70)
	if cam.is_position_behind(man.position):
		_card.visible = false
	_card.position = Vector2(clampf(p.x, 8, view.x - _card.size.x - 8), clampf(p.y, 84, view.y - _card.size.y - 210))

func _toggle(name: String, more: bool) -> void:
	man = null
	if picked.has(name) and more:
		picked.erase(name)
	else:
		if not more:
			picked.clear()
		picked[name] = true

func _who() -> Array:
	return ["all"] if picked.is_empty() else picked.keys()

func _apply_extras(o: Dictionary) -> void:
	var verb := str(o.get("do", ""))
	if verb == "withdraw":
		o.erase("form")
		o.erase("target")
		o.erase("wing")
	else:
		if verb not in ["rally", "relieve", "guard", "feign"]:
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

func _order(o: Dictionary) -> void:
	o = o.duplicate()
	if man and o.get("do") != "withdraw":
		_tell_man(o)
		return
	_apply_extras(o)
	o.who = ["all"] if o.get("do") == "withdraw" else _who()
	# a newer word to the same men replaces one that has not left
	_wait = _wait.filter(func(w: Dictionary) -> bool: return w.who != o.who)
	_wait.append(o)
	_said = ""
	if _wait.size() > 4:
		var lost: Dictionary = _wait.pop_front()
		_said = "Too many waiting. Dropped: %s." % _fmt_order(lost)

# one man is told by word of mouth; the general's runners are for companies
func _tell_man(o: Dictionary) -> void:
	if man.team != team or not man.alive():
		_said = "He does not answer to you."
		return
	if man.state == "flee":
		_said = "%s is running and hears nobody." % name_of(man)
		return
	var now: float = game.battle_time()
	if now < _calm_at:
		_said = "One moment, he is still listening."
		return
	_calm_at = now + 1.5
	var single := {"who": ["#%d" % man.number], "do": o.do}
	for key: String in ["side", "ahead", "target"]:
		if o.has(key):
			single[key] = o[key]
	game.command.send(team, Command.clean(single))
	var told := {"who": [name_of(man), "#%d" % man.number], "do": single.do}
	for key: String in ["side", "ahead", "target"]:
		if single.has(key):
			told[key] = single[key]
	game.war.tell("about", {"one_man": {"side": War.SIDE[team], "order": told}})
	_said = "%s: %s." % [name_of(man), str(single.do).replace("_", " ")]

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
	if w.has("arrived"):
		parts.append("arrived")
	return ", ".join(parts)

func _fmt_order(o: Dictionary) -> String:
	var who := ", ".join(o.get("who", ["all"]))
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

func _waiting_text() -> String:
	var chunks: Array = []
	if _wait:
		var q: Array = []
		for o: Dictionary in _wait:
			q.append(_fmt_order(o))
		chunks.append("Queued: " + " · ".join(q))
	var riding: Array = []
	for r: Array in game.command.runners:
		if r[1] == team:
			riding.append(_fmt_order(r[2]))
	if riding:
		chunks.append("Riding: " + " · ".join(riding))
	var later: Array = []
	for r: Dictionary in game.command.rules[team]:
		if not r.get("done", false):
			later.append(_fmt_order(r))
	if later:
		chunks.append("Later: " + " · ".join(later))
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
	# Runner cooldown uses battle time so pause freezes it and slow/fast stay fair.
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
				_said = "The runner is off: %s." % _fmt_order(o)
			else:
				var err := str(data.get("error", "no connection"))
				if "still out" in err:
					_wait.push_front(o)
					_free_at = game.battle_time() + 0.6
					_said = "Runner still out; holding order."
				else:
					_said = err)
	var left := ceili(_free_at - bt)
	var meta_parts: Array = ["%d left" % _orders_left]
	if paused:
		meta_parts.append("paused (runner %ds)" % left if left > 0 else "paused")
	elif left > 0:
		meta_parts.append("next runner in %ds" % left)
	_meta.text = " · ".join(meta_parts)
	var wait_line := _waiting_text()
	_waiting_lbl.text = wait_line
	_waiting_lbl.visible = wait_line != ""
	_note.text = _said if _said else "Click a man, double-click for his company. Pick an order, or right-click ground or enemy."
	for i in SPEEDS.size():
		_speed_btns[i].set_pressed_no_signal(absf(game.speed - float(SPEEDS[i][1])) < 0.05)
	_all.set_pressed_no_signal(picked.is_empty() and (man == null or man.team != team))
	for name: String in _groups:
		_groups[name].set_pressed_no_signal(picked.has(name))
		var n := _living_in(name)
		_groups[name].text = "%s  %d" % [name, n]
		_groups[name].disabled = n == 0
		if n == 0:
			picked.erase(name)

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

# a click is a press and a release in one place; dragging still moves the camera
func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if event.pressed:
		_press = event.position
		_twice = event.double_click
		return
	if _press.distance_to(event.position) > 7.0 or game.over:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _unit_at(event.position, team)
		if hit and (_twice or event.shift_pressed):
			_toggle(hit.group, event.shift_pressed)
		else:
			picked.clear()
			man = hit if hit else _unit_at(event.position, 1 - team)
			if man and man.hidden and man.team != team:
				man = null
		return
	var foe := _unit_at(event.position, 1 - team)
	if foe and not foe.hidden:
		_order({"do": "charge", "target": foe.kind, "wing": Command.wing_of(Command.across(team, foe.position.x))})
		return
	var cam: Camera3D = game.cam
	var from := cam.project_ray_origin(event.position)
	var way := cam.project_ray_normal(event.position)
	if way.y > -0.02:
		return
	var y := 0.0
	var at := Vector3.ZERO
	for i in 4:
		at = from + way * ((y - from.y) / way.y)
		y = World.ground(at.x, at.z)
	_order({"do": "move", "side": snappedf(clampf(Command.across(team, at.x), -World.half, World.half), 0.1),
		"ahead": snappedf(clampf(Command.ahead(team, at.z), 2.0 - World.edge, World.edge - 2.0), 0.1)})

func _draw_over() -> void:
	var cam: Camera3D = game.cam
	if cam == null or game.over:
		return
	if man and man.alive() and not cam.is_position_behind(man.position):
		_over.draw_circle(cam.unproject_position(man.position), 9.0, Lobby.GOLD_BRIGHT, false, 2.0)
	if picked.is_empty():
		return
	for u: Unit in game.men:
		if u.team == team and picked.has(u.group) and u.alive() and u.state != "flee" and not cam.is_position_behind(u.position):
			_over.draw_circle(cam.unproject_position(u.position), 4.0, Color(Lobby.GOLD_BRIGHT, 0.8), false, 1.5)
