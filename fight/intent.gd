class_name Intent
extends CanvasLayer
# What each general is up to, for the people watching: a side panel per side with
# its plan, expectations, orders with their why, short thoughts, and company status;
# tags over the companies and arrows on the field when orders go out. Also hosts
# Haiku champion soldier bindings and winner-summary polling.
# Tab hides the overlay; M cycles minds detail (Compact / Full / Minimal).
# All words are plain text, never markup.

const COLOR := [Color(1.0, 0.54, 0.49), Color(0.56, 0.71, 1.0)]
const MOOD := {
	"steady": Color(0.62, 0.85, 0.5),
	"uneasy": Color(0.95, 0.85, 0.4),
	"wavering": Color(1.0, 0.6, 0.25),
	"cut off": Color(1.0, 0.48, 0.22),
	"taken in the flank": Color(1.0, 0.42, 0.2),
	"charged in the flank": Color(1.0, 0.36, 0.2),
	"running": Color(1.0, 0.35, 0.3),
	"destroyed": Color(0.5, 0.5, 0.5),
}
const SHAKEN := ["cut off", "taken in the flank", "charged in the flank"]
const DOING := {"advance": "advancing", "hold": "holding", "charge": "charging", "fall_back": "falling back", "move": "moving", "guard": "guarding", "feign": "fake retreat", "skirmish": "skirmishing", "rally": "rallying", "relieve": "relieving", "withdraw": "withdrawing", "own judgement": "own judgement"}
const BRASS := Color(0.79, 0.62, 0.30, 0.88)
const PARCHMENT := Color(0.95, 0.90, 0.78)
const MUTED := Color(0.78, 0.73, 0.62, 0.92)
const THOUGHT_COL := Color(0.86, 0.80, 0.66, 0.94)
const CHAMP_COL := Color(0.95, 0.80, 0.42)
const CHAMP_NAMES := ["Alden", "Bram", "Corin", "Edric", "Gareth", "Hale", "Oswin", "Rowan", "Tamsin", "Wulfric", "Maren", "Soren"]
const CHAMP_PREF := ["sergeant", "standard", "knight", "heavy_spear", "halberd", "sword", "spearman", "shield", "axe", "horse"]

var game                    # fight.gd
var why := ["", ""]
var last := ["", ""]
var arrows := []            # [team, order, time left]
var mind_mode := 1          # 0 minimal, 1 compact reasoning, 2 full minds drawer
var _boards: Array = []     # per side UI refs
var _field: Control
var _tags := []
var _wait := 0.0
var _font: Font
var _war_hooked := false
var _end_reported := false
var _summary_poll := 0.0
var _summary_wait_total := 0.0
var _summary_shown := false
var _champs := {}           # seat -> {team, slot, unit, name, dead_sent, last_hp, last_flank, last_order, news}
var _champs_picked := false
var _champ_wait := 0.0
var _champ_pick: OptionButton   # on the start screen only; champions spend the owner's Claude plan

func _ready() -> void:
	layer = 0
	_font = ThemeDB.fallback_font
	_field = Control.new()
	_field.set_anchors_preset(Control.PRESET_FULL_RECT)
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.draw.connect(_draw_field)
	add_child(_field)
	for team in 2:
		var panel := PanelContainer.new()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.065, 0.05, 0.038, 0.80)
		box.border_color = Color(COLOR[team], 0.68)
		box.border_width_left = 3 if team == 0 else 1
		box.border_width_right = 1 if team == 0 else 3
		box.border_width_top = 1
		box.border_width_bottom = 1
		box.set_corner_radius_all(3)
		box.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", box)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if team == 0 else Control.PRESET_TOP_RIGHT)
		panel.grow_horizontal = Control.GROW_DIRECTION_END if team == 0 else Control.GROW_DIRECTION_BEGIN
		panel.offset_top = 12
		panel.offset_left = 12 if team == 0 else -12
		panel.offset_right = panel.offset_left
		panel.custom_minimum_size = Vector2(268, 0)
		add_child(panel)

		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 3)
		panel.add_child(col)

		var head := _label(14, COLOR[team])
		var meta := _label(11, MUTED)
		var expects := _wrapped(12, PARCHMENT, 252.0)
		var says := _wrapped(12, MUTED, 252.0)
		var thought_box := VBoxContainer.new()
		thought_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thought_box.add_theme_constant_override("separation", 1)
		var order_box := VBoxContainer.new()
		order_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		order_box.add_theme_constant_override("separation", 2)
		var champ_box := VBoxContainer.new()
		champ_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		champ_box.add_theme_constant_override("separation", 1)
		var sep := ColorRect.new()
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sep.color = Color(0.58, 0.45, 0.24, 0.38)
		sep.custom_minimum_size = Vector2(0, 1)
		var rows := VBoxContainer.new()
		rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_theme_constant_override("separation", 1)
		var footer := _label(10, Color(0.75, 0.70, 0.58, 0.65))
		footer.text = "M: minds · Tab: hide"
		for n: Control in [head, meta, expects, says, thought_box, order_box, champ_box, sep, rows, footer]:
			col.add_child(n)
		_boards.append({
			"panel": panel, "head": head, "meta": meta, "expects": expects,
			"says": says, "thoughts": thought_box, "orders": order_box,
			"champs": champ_box, "sep": sep, "rows": rows, "footer": footer,
		})
	visible = false

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _wrapped(size: int, color: Color, width: float) -> Label:
	var l := _label(size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		if game and game.started:
			mind_mode = (mind_mode + 1) % 3
			visible = true
			_refresh()

# who is behind this army, so nobody wonders whether that was an AI
func _led(team: int) -> String:
	if game.realm or not game.war:
		return "AI · " if game.armies[team].get("agent", false) else "Computer · "
	return ["AI · " if game.led[team] else "Computer · ", "You · ", "Friend · ", "AI · ", "Sol · ", "Sonnet · ", "Opus · "][Lobby.leads[team]]

func _is_ai_team(team: int) -> bool:
	if not game or not game.war:
		return false
	if game.realm:
		return bool(game.armies[team].get("agent", false))
	return Lobby.leads[team] in [3, 4, 5, 6]

func heard(team: int, o: Dictionary) -> void:
	if o.why:
		why[team] = o.why
	last[team] = "%s: %s" % [", ".join(o.who), _say(o.do, o.form, o.target)]
	arrows.append([team, o, 6.0])

static func _say(what: String, form: String, target: String) -> String:
	var s: String = DOING.get(what, what)
	if target:
		s += " → " + target
	if form and form != "as placed":
		s += " (%s)" % form
	return s

func _hook_war() -> void:
	if _war_hooked or not game or not game.war:
		return
	_war_hooked = true
	game.war.champion_orders_got.connect(_on_champion_orders)

func _process(delta: float) -> void:
	_hook_war()
	_offer_champions()
	if game and game.started and game.war:
		_tick_champions(delta)
		if game.over:
			_tick_post_battle(delta)
	if not visible:
		return
	for i in range(arrows.size() - 1, -1, -1):
		arrows[i][2] -= delta
		if arrows[i][2] <= 0.0:
			arrows.remove_at(i)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		_refresh()
	_field.queue_redraw()

func _tick_post_battle(delta: float) -> void:
	if not _end_reported:
		_end_reported = true
		var losses := {"red": {}, "blue": {}}
		var fled := {"red": {}, "blue": {}}
		for u: Unit in game.men:
			var side: String = War.SIDE[u.team]
			if u.state == "dead":
				losses[side][u.kind] = int(losses[side].get(u.kind, 0)) + 1
			elif u.state == "gone":
				fled[side][u.kind] = int(fled[side].get(u.kind, 0)) + 1
		game.war.tell("about", {"losses_by_kind": {"dead": losses, "fled": fled}})
		_summary_poll = 0.4
	if _summary_shown or game.winner < 0:
		return
	var win_side: String = War.SIDE[game.winner]
	if game.war.summaries.has(win_side) and str(game.war.summaries[win_side]).strip_edges() != "":
		_summary_shown = true
		game.hud.set_summary(game.armies[game.winner].name, str(game.war.summaries[win_side]), false)
		return
	if not _is_ai_team(game.winner):
		return
	if _summary_wait_total > 45.0:
		game.hud.set_summary("", "", false)
		_summary_shown = true
		return
	game.hud.set_summary(game.armies[game.winner].name, "", true)
	_summary_wait_total += delta
	_summary_poll -= delta
	if _summary_poll <= 0.0:
		_summary_poll = 1.0
		game.war.poll_minds()

# ---------------------------------------------------------------- Haiku champions
# the pick sits beside map and credits on the start screen, and nowhere else
func _offer_champions() -> void:
	if not game or game.started or game.realm or not game.war or not game.war.up or not game.lobby:
		return
	if not is_instance_valid(_champ_pick):
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		var name_l := _label(12, BRASS)
		name_l.text = "HAIKU CHAMPIONS"
		box.add_child(name_l)
		_champ_pick = OptionButton.new()
		_champ_pick.custom_minimum_size = Vector2(96, 30)
		for item: String in ["Off", "1 a side", "2 a side"]:
			_champ_pick.add_item(item)
		_champ_pick.tooltip_text = "One small AI inside one soldier. Spends your Claude plan."
		_champ_pick.item_selected.connect(func(i: int) -> void:
			game.war.champions = i
			game.war.tell("about", {"champions": i}))
		box.add_child(_champ_pick)
		game.lobby._purse_box.get_parent().add_child(box)
	if _champ_pick.selected != game.war.champions:
		_champ_pick.select(game.war.champions)

func _pick_champions() -> void:
	_champs_picked = true
	var count: int = game.war.champions
	if count <= 0:
		return
	for team in 2:
		var side: String = War.SIDE[team]
		var pool: Array[Unit] = []
		for u: Unit in game.men:
			if u.team == team and u.alive():
				pool.append(u)
		pool.sort_custom(func(a: Unit, b: Unit) -> bool:
			var ia := CHAMP_PREF.find(a.kind)
			var ib := CHAMP_PREF.find(b.kind)
			ia = ia if ia >= 0 else 99
			ib = ib if ib >= 0 else 99
			if ia != ib:
				return ia < ib
			return a.number < b.number)
		for slot in range(1, mini(count, pool.size()) + 1):
			var u: Unit = pool[slot - 1]
			var seat := "%s-champ-%d" % [side, slot]
			var cname: String = CHAMP_NAMES[(u.number + team * 5) % CHAMP_NAMES.size()]
			_champs[seat] = {
				"team": team, "slot": slot, "unit": u, "name": cname,
				"dead_sent": false, "last_hp": 100, "last_flank": false,
				"last_order": u.order, "news": ["battle begins"],
			}

func _tick_champions(delta: float) -> void:
	if game.war.champions <= 0:
		return
	if not _champs_picked:
		_pick_champions()
	if _champs.is_empty():
		return
	_champ_wait -= delta
	if _champ_wait > 0.0:
		return
	_champ_wait = 2.0
	var reports := {}
	for seat: String in _champs:
		var c: Dictionary = _champs[seat]
		var u: Unit = c.unit
		if not is_instance_valid(u):
			continue
		var alive := u.alive()
		if not alive:
			if c.dead_sent:
				continue
			c.dead_sent = true
			reports[seat] = {
				"num": u.number, "name": c.name, "kind": u.kind, "group": u.group,
				"alive": false, "hp_pct": 0, "news": ["you have fallen"],
			}
			continue
		var hp_pct := clampi(roundi(100.0 * u.hp / maxf(u.k.hp, 1.0)), 0, 100)
		var flank := bool(game.shaken(u))
		var news: Array = c.news
		if hp_pct <= 40 and c.last_hp > 40:
			news.append("badly wounded (%d%% hp)" % hp_pct)
		elif c.last_hp - hp_pct >= 18:
			news.append("struck hard (%d%% hp)" % hp_pct)
		if flank and not c.last_flank:
			news.append("your line is shaken (%s)" % str(game.of[u].why if game.of.has(u) else "flanked"))
		if u.order != c.last_order:
			news.append("order for you: %s" % u.order)
		c.last_hp = hp_pct
		c.last_flank = flank
		c.last_order = u.order
		if news.size() > 5:
			news = news.slice(-5)
			c.news = news
		var allies := 0
		var foes := 0
		var enemies_near: Array = []
		for i: int in game.grid.just(u.position, 22.0):
			var o: Unit = game.men[i]
			if o == u or not o.alive():
				continue
			var d := u.position.distance_to(o.position)
			if o.team == u.team:
				if d <= 10.0:
					allies += 1
			else:
				if o.hidden and d > 8.0:
					continue
				if d <= 10.0:
					foes += 1
				var dx := Command.across(u.team, o.position.x - u.position.x)
				var dz := Command.ahead(u.team, o.position.z - u.position.z)
				var bearing := "ahead" if absf(dz) >= absf(dx) and dz >= 0 else ("behind" if absf(dz) >= absf(dx) else ("right" if dx > 0 else "left"))
				enemies_near.append({"kind": o.kind, "dist": d, "bearing": bearing, "hp_pct": clampi(roundi(100.0 * o.hp / maxf(o.k.hp, 1.0)), 0, 100), "state": o.state})
		enemies_near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
		var mood := "steady" if u.morale >= 0.55 else ("uneasy" if u.morale >= 0.42 else "wavering")
		if u.state == "flee":
			mood = "running"
		elif flank:
			mood = "shaken"
		reports[seat] = {
			"num": u.number, "name": c.name, "kind": u.kind, "group": u.group,
			"alive": true, "hp_pct": hp_pct,
			"breath": "spent" if u.stamina < 0.35 else ("tired" if u.stamina < 0.65 else "fresh"),
			"mood": mood, "state": u.state, "order": u.order if u.order else "own judgement",
			"allies_near": allies, "foes_near": foes, "flanked": flank,
			"ahead": roundi(Command.ahead(u.team, u.position.z)),
			"side": roundi(Command.across(u.team, u.position.x)),
			"enemies_near": enemies_near.slice(0, 6),
			"news": news.duplicate(),
		}
	if not reports.is_empty():
		game.war.tell("about", {"champion_reports": reports})

func _on_champion_orders(orders: Array, shouts: Array) -> void:
	for s in shouts:
		if typeof(s) != TYPE_DICTIONARY:
			continue
		var team := War.SIDE.find(str(s.get("side", "")))
		if team >= 0:
			game.hud.say(team, str(s.get("name", "Champion")), str(s.get("words", "")), "order")
	for o in orders:
		if typeof(o) != TYPE_DICTIONARY:
			continue
		var seat := str(o.get("seat", ""))
		if not _champs.has(seat):
			continue
		var c: Dictionary = _champs[seat]
		var u: Unit = c.unit
		var team: int = c.team
		if not is_instance_valid(u) or not u.alive() or u.number != int(o.get("num", -1)):
			continue
		var act := str(o.get("action", "stay"))
		if act == "stay":
			continue
		var cmd := {"who": ["#%d" % u.number], "say": ""}
		match act:
			"move":
				var sx := clampf(float(o.get("side_m", 0.0)), -15.0, 15.0)
				var az := clampf(float(o.get("ahead_m", 0.0)), -15.0, 15.0)
				cmd["do"] = "move"
				cmd["side"] = Command.across(team, u.position.x) + sx
				cmd["ahead"] = Command.ahead(team, u.position.z) + az
			"strike":
				cmd["do"] = "charge"
				cmd["target"] = str(o.get("target", ""))
			"guard":
				cmd["do"] = "hold"
			"fall_back":
				cmd["do"] = "fall_back"
			_:
				continue
		game.command.send(team, Command.clean(cmd))

# ---------------------------------------------------------------- panel rendering
func _set_list(box: VBoxContainer, lines: Array) -> void:
	while box.get_child_count() < lines.size():
		box.add_child(_wrapped(11, PARCHMENT, 268.0 if mind_mode == 2 else 252.0))
	while box.get_child_count() > lines.size():
		var last_c := box.get_child(box.get_child_count() - 1)
		box.remove_child(last_c)
		last_c.queue_free()
	for i in lines.size():
		var lbl: Label = box.get_child(i)
		lbl.text = str(lines[i][0])
		lbl.add_theme_color_override("font_color", lines[i][1])
		lbl.custom_minimum_size.x = 278.0 if mind_mode == 2 else 252.0

func _refresh() -> void:
	_tags.clear()
	var minds: Dictionary = game.war.minds if game.war else {}
	var vp_h := get_viewport().get_visible_rect().size.y
	var max_rows := 10 if mind_mode == 0 else (7 if mind_mode == 1 else 6)
	if vp_h < 760.0 and mind_mode == 2:
		max_rows = 5
	for team in 2:
		var b: Dictionary = _boards[team]
		var w := 296.0 if mind_mode == 2 else 268.0
		b.panel.custom_minimum_size.x = w
		b.expects.custom_minimum_size.x = w - 16.0
		b.says.custom_minimum_size.x = w - 16.0
		var side_key: String = War.SIDE[team]
		var m: Dictionary = minds.get(side_key, {}) if typeof(minds.get(side_key)) == TYPE_DICTIONARY else {}
		var is_ai := _is_ai_team(team)
		b.head.text = "%s%s" % [_led(team), game.armies[team].name]
		var wakes := int(m.get("wakes", 0))
		var orders: Array = m.get("orders", []) if typeof(m.get("orders")) == TYPE_ARRAY else []
		var thoughts: Array = m.get("thoughts", []) if typeof(m.get("thoughts")) == TYPE_ARRAY else []
		var champs: Array = m.get("champions", []) if typeof(m.get("champions")) == TYPE_ARRAY else []
		b.meta.visible = is_ai and mind_mode > 0
		if b.meta.visible:
			b.meta.text = "Wakes: %d · Orders: %d%s" % [wakes, orders.size(), " · Full" if mind_mode == 2 else ""]

		var plan_says := str(m.get("says", "") if m.get("says") else game.armies[team].says)
		var plan_exp := str(m.get("expects", "") if m.get("expects") else game.armies[team].expects)
		b.expects.visible = mind_mode > 0 and plan_exp != ""
		b.expects.text = "Expects: %s" % plan_exp
		if mind_mode == 0:
			b.says.visible = true
			b.says.text = why[team] if why[team] else plan_says
		else:
			b.says.visible = plan_says != ""
			b.says.text = "Plan: %s" % plan_says

		var t_lines: Array = []
		if mind_mode == 1 and not thoughts.is_empty():
			var th: Dictionary = thoughts[0]
			t_lines.append(["Thought (%ds): %s" % [int(th.get("t", 0)), str(th.get("text", ""))], THOUGHT_COL])
		elif mind_mode == 2:
			for th in thoughts.slice(0, 4):
				if typeof(th) == TYPE_DICTIONARY:
					t_lines.append(["• %ds: %s" % [int(th.get("t", 0)), str(th.get("text", ""))], THOUGHT_COL])
		b.thoughts.visible = not t_lines.is_empty()
		_set_list(b.thoughts, t_lines)

		var o_lines: Array = []
		if mind_mode > 0:
			var limit := 1 if mind_mode == 1 else 6
			if orders.is_empty() and why[team] != "":
				o_lines.append(["Why: %s" % why[team], PARCHMENT])
			for od in orders.slice(0, limit):
				if typeof(od) != TYPE_DICTIONARY:
					continue
				var who_s := ", ".join(od.get("who", [])) if typeof(od.get("who")) == TYPE_ARRAY else str(od.get("who", ""))
				var head_s := "%ds %s: %s" % [int(od.get("t", 0)), who_s, str(od.get("do", ""))]
				if od.get("target"):
					head_s += " → " + str(od.get("target"))
				var w_s := str(od.get("why", ""))
				o_lines.append([head_s + ("\n  " + w_s if w_s else ""), PARCHMENT])
		b.orders.visible = not o_lines.is_empty()
		_set_list(b.orders, o_lines)

		var c_lines: Array = []
		if mind_mode > 0 and not champs.is_empty():
			for ch in champs:
				if typeof(ch) != TYPE_DICTIONARY:
					continue
				var status := "alive" if ch.get("alive", true) else "fallen"
				var txt := "★ %s (%s, %s)" % [str(ch.get("name", "")), str(ch.get("kind", "")), status]
				if ch.get("last"):
					txt += " · " + str(ch.get("last"))
				if ch.get("shout"):
					txt += "\n  “%s”" % str(ch.get("shout"))
				if mind_mode == 2 and ch.get("why"):
					txt += "\n  " + str(ch.get("why"))
				c_lines.append([txt, CHAMP_COL if ch.get("alive", true) else MOOD["destroyed"]])
		b.champs.visible = not c_lines.is_empty()
		_set_list(b.champs, c_lines)

		var rows: VBoxContainer = b.rows
		var n := 0
		for c in game.companies.values():
			if c.team != team or n >= max_rows:
				continue
			var r: Dictionary = game.command._company(team, c)
			while rows.get_child_count() <= n:
				rows.add_child(_label(12, Color.WHITE))
			var row: Label = rows.get_child(n)
			n += 1
			var one: Unit = null
			for u: Unit in c.men:
				if u.alive() and u.state != "flee":
					one = u
					break
			var doing := _say(r.order, r.form, (one.hunt + one.charge_of) if one else "")
			if r.mood in ["destroyed", "running"]:
				doing = r.mood
			elif r.mood in SHAKEN:
				doing = r.mood if doing == "own judgement" else "%s · %s" % [doing, r.mood]
			var extra := ""
			if r.men > 0:
				if r.breath in ["tired", "spent"]:
					extra += " · %s" % r.breath
				if r.hurt_resting > 0:
					extra += " · %d hurt" % r.hurt_resting
			row.text = "%s  %d/%d  %s%s" % [r.name, r.men, r.of, doing, extra]
			row.add_theme_color_override("font_color", MOOD.get(r.mood, Color.WHITE))
			if r.men > 0:
				_tags.append([c, "%s · %s" % [r.name, r.mood if r.mood in SHAKEN else doing], COLOR[team], MOOD.get(r.mood, Color.WHITE), float(r.men) / maxi(r.of, 1)])
		while rows.get_child_count() > n:
			var rc := rows.get_child(rows.get_child_count() - 1)
			rows.remove_child(rc)
			rc.queue_free()

func _spot(at: Vector3, up := 0.1) -> Vector3:
	return Vector3(at.x, World.ground(at.x, at.z) + up, at.z)

func _draw_field() -> void:
	var cam: Camera3D = game.cam
	if game.over or cam == null:
		return
	var far := clampf((game.cam.dist - 9.0) / 4.0, 0.0, 1.0)
	if far <= 0.0:
		return
	for a in arrows:
		_arrow(cam, a[0], a[1], minf(1.0, a[2]) * far)
	for t in _tags:
		var at := _spot(game.centre(t[0].team, t[0].name), 2.9)
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		var size := _font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var box := Rect2(p - Vector2(size.x / 2.0 + 6, 12), Vector2(size.x + 12, 20))
		_field.draw_rect(box, Color(0.06, 0.05, 0.04, 0.62 * far))
		_field.draw_rect(Rect2(box.position + Vector2(0, 20), Vector2(box.size.x * t[4], 3)), Color(t[3], far))
		_field.draw_string(_font, box.position + Vector2(6, 15), t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(t[2], far))

func _arrow(cam: Camera3D, team: int, o: Dictionary, seen: float) -> void:
	var from := Vector3.ZERO
	var n := 0
	for u: Unit in game.men:
		if u.team == team and u.alive() and u.state != "flee" and game.command.listens(u, o.who):
			from += u.position
			n += 1
	if n == 0:
		return
	from /= n
	var to := from
	match o.do:
		"move": to = Vector3(Command.across(team, o.spot.x), 0, Command.ahead(team, o.spot.y))
		"guard": to = game.centre(team, o.target)
		"fall_back", "feign": to.z -= Command.ahead(team, 9.0)
		"advance", "charge", "skirmish":
			var near := 1e9
			for u: Unit in game.men:
				if u.team != team and u.alive() and u.state != "flee":
					var d := u.position.distance_to(from) - (60.0 if o.target and u.kind == o.target else 0.0)
					if d < near:
						near = d
						to = u.position
	if from.distance_to(to) < 3.0:
		return
	var bow := (to - from).cross(Vector3.UP) * 0.12
	var line := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		var at := _spot(from.lerp(to, t) + bow * sin(t * PI), 0.25)
		if cam.is_position_behind(at):
			return
		line.append(cam.unproject_position(at))
	var color := Color(COLOR[team], 0.8 * seen)
	_field.draw_polyline(line, Color(0, 0, 0, 0.45 * seen), 9.0, true)
	_field.draw_polyline(line, color, 5.0, true)
	var tip := line[16]
	var back := (line[14] - tip).normalized() * 18.0
	_field.draw_colored_polygon(PackedVector2Array([tip - back * 0.4, tip + back.rotated(0.5), tip + back.rotated(-0.5)]), color)
