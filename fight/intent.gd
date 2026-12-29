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
const DOING := {"advance": "advancing", "hold": "holding", "charge": "attacking", "fall_back": "falling back", "move": "moving", "guard": "guarding", "feign": "fake retreat", "skirmish": "skirmishing", "rally": "rallying", "relieve": "relieving", "join": "joining", "withdraw": "withdrawing", "own judgement": "own judgement"}
const FORM_LABELS := {
	"line": "Line", "wall": "Shield wall", "loose": "Spread out", "wedge": "Wedge",
	"ring": "Ring", "column": "Column", "roof": "Shield roof", "hedge": "Spear hedge", "checker": "Checkerboard",
}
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
var _captain_pick: OptionButton # the same, with which model beside it
var _captain_model: OptionButton
var _active_until := [0.0, 0.0] # clock time until each side's panel stays visible
var _panel_alpha := [0.0, 0.0]
var _last_order_t := [-1, -1]
var _last_thought_t := [-1, -1]
var _callouts := [{}, {}]       # latest beside-the-action reason callout per side
var _memory_note := ["", ""]    # what a returning general already told us it remembers
var _memory_announced := false

func _ready() -> void:
	if Look.touch():
		mind_mode = 0        # a small screen: who is doing what, without the reasoning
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
		box.bg_color = Color(0.065, 0.05, 0.038, 0.78)
		box.border_color = Color(COLOR[team], 0.62)
		box.border_width_left = 3 if team == 0 else 1
		box.border_width_right = 1 if team == 0 else 3
		box.border_width_top = 1
		box.border_width_bottom = 1
		box.set_corner_radius_all(3)
		box.set_content_margin_all(6)
		panel.add_theme_stylebox_override("panel", box)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT if team == 0 else Control.PRESET_TOP_RIGHT)
		panel.grow_horizontal = Control.GROW_DIRECTION_END if team == 0 else Control.GROW_DIRECTION_BEGIN
		panel.offset_top = 92      # under the scrolls of the battle bar
		panel.offset_left = 10 if team == 0 else -10
		panel.offset_right = panel.offset_left
		panel.custom_minimum_size = Vector2(212, 0)
		panel.visible = false
		add_child(panel)

		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		panel.add_child(col)

		var head := _label(12, COLOR[team])
		var meta := _label(10, MUTED)
		var expects := _wrapped(11, PARCHMENT, 200.0)
		var says := _wrapped(11, MUTED, 200.0)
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
		sep.color = Color(0.58, 0.45, 0.24, 0.34)
		sep.custom_minimum_size = Vector2(0, 1)
		var rows := VBoxContainer.new()
		rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_theme_constant_override("separation", 1)
		var footer := _label(9, Color(0.75, 0.70, 0.58, 0.62))
		footer.text = "M: compact · Tab: hide"
		footer.visible = not Look.touch()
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
			_active_until[0] = maxf(_active_until[0], float(game.clock) + 4.0)
			_active_until[1] = maxf(_active_until[1], float(game.clock) + 4.0)
			_refresh()

# who is behind this army, so nobody wonders whether that was an AI
func _led(team: int) -> String:
	if game.realm or not game.war:
		return "AI · " if game.armies[team].get("agent", false) else "Computer · "
	return ["AI · " if game.led[team] else "Computer · ", "You · ", "Friend · ", "AI · ", "Sol · ", "Sonnet · ", "Opus · "][Lobby.leads[team]]

# a player who leads one side must not read the other general's mind
func _secret(team: int) -> bool:
	return game.reins != null and team != game.reins.team

func _is_ai_team(team: int) -> bool:
	if not game or not game.war:
		return false
	if game.realm:
		return bool(game.armies[team].get("agent", false))
	return Lobby.leads[team] in [3, 4, 5, 6]

func _order_spot(team: int, o: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for u: Unit in game.men:
		if u.team == team and u.alive() and u.state != "flee" and game.command.listens(u, o.who):
			sum += u.position
			n += 1
	var from: Vector3 = sum / n if n > 0 else Vector3(0, 0, -10.0 if team == 0 else 10.0)
	if o.do == "move" and o.has("spot"):
		return from.lerp(Vector3(Command.across(team, o.spot.x), 0, Command.ahead(team, o.spot.y)), 0.5)
	if o.do == "guard" and o.get("target", "") != "":
		return from.lerp(game.centre(team, o.target), 0.5)
	return from

func heard(team: int, o: Dictionary) -> void:
	if o.why:
		why[team] = o.why
	var brief := "%s: %s" % [", ".join(o.who), _say(o.do, o.form, o.target)]
	last[team] = brief
	arrows.append([team, o, 6.0])
	if game:
		_active_until[team] = maxf(_active_until[team], float(game.clock) + 8.0)
		var text := str(o.why).strip_edges()
		if text != "":
			_callouts[team] = {
				"team": team,
				"head": "%s · %s" % [game.armies[team].name, brief],
				"text": text,
				"at": _order_spot(team, o),
				"until": float(game.clock) + 7.0,
			}

static func _say(what: String, form: String, target: String) -> String:
	var s: String = DOING.get(what, what)
	if target:
		s += " → " + target.replace("_", " ")
	if form and form != "as placed":
		s += " (%s)" % str(FORM_LABELS.get(form, form.capitalize()))
	return s

func _hook_war() -> void:
	if _war_hooked or not game or not game.war:
		return
	_war_hooked = true
	game.war.champion_orders_got.connect(_on_champion_orders)

func _announce_memory() -> void:
	if _memory_announced or not game or not game.started or not game.war:
		return
	_memory_announced = true
	for team in 2:
		var note := str(game.war.hired[team])
		var idx := note.find("studied your last")
		if idx >= 0:
			var said := note.substr(idx).strip_edges()
			_memory_note[team] = "Remembers: " + said.trim_prefix("studied ")
			_active_until[team] = maxf(_active_until[team], float(game.clock) + 10.0)
			if game.hud:
				game.hud.say(team, game.armies[team].name, "Has %s." % said, "event")

func _process(delta: float) -> void:
	_hook_war()
	_offer_champions()
	_offer_captains()
	if game and game.started and game.war:
		_announce_memory()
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
	for team in 2:
		var p: PanelContainer = _boards[team].panel
		var want_a := 1.0 if p.get_meta("want_show", false) else 0.0
		_panel_alpha[team] = lerpf(_panel_alpha[team], want_a, 1.0 - exp(-9.0 * minf(delta, 0.05)))
		if absf(_panel_alpha[team] - want_a) < 0.015:
			_panel_alpha[team] = want_a
		p.modulate.a = _panel_alpha[team]
		p.visible = _panel_alpha[team] > 0.02
	_field.queue_redraw()

func _tick_post_battle(delta: float) -> void:
	if Duel.deploy_only or (game.war != null and game.war.deployment_only):
		return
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
	if Duel.deploy_only or game.war.deployment_only:
		if is_instance_valid(_champ_pick):
			_champ_pick.get_parent().visible = false
		return
	if is_instance_valid(_champ_pick):
		_champ_pick.get_parent().visible = true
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

const CAPTAIN_MODELS := ["sonnet", "haiku"]

# wing captains, beside the champions pick and hidden with it
func _offer_captains() -> void:
	if not game or game.started or game.realm or not game.war or not game.war.up or not game.lobby:
		return
	var off: bool = Duel.deploy_only or game.war.deployment_only
	if not is_instance_valid(_captain_pick):
		if off:
			return
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		var name_l := _label(12, BRASS)
		name_l.text = "CAPTAINS"
		box.add_child(name_l)
		_captain_pick = OptionButton.new()
		_captain_pick.custom_minimum_size = Vector2(96, 30)
		for item: String in ["Off", "1 a side", "2 a side", "3 a side"]:
			_captain_pick.add_item(item)
		_captain_pick.tooltip_text = "An AI for each wing, under the general. Spends your Claude plan."
		_captain_pick.item_selected.connect(func(i: int) -> void:
			game.war.captains = i
			game.war.tell("about", {"captains": i}))
		box.add_child(_captain_pick)
		_captain_model = OptionButton.new()
		_captain_model.custom_minimum_size = Vector2(88, 30)
		for item: String in CAPTAIN_MODELS:
			_captain_model.add_item(item.capitalize())
		_captain_model.tooltip_text = "Which Claude model the captains are. Haiku costs less."
		_captain_model.item_selected.connect(func(i: int) -> void:
			game.war.captain_model = CAPTAIN_MODELS[i]
			game.war.tell("about", {"captain_model": CAPTAIN_MODELS[i]}))
		box.add_child(_captain_model)
		game.lobby._purse_box.get_parent().add_child(box)
	_captain_pick.get_parent().visible = not off
	_captain_model.visible = game.war.captains > 0
	if _captain_pick.selected != game.war.captains:
		_captain_pick.select(game.war.captains)
	var at := maxi(0, CAPTAIN_MODELS.find(game.war.captain_model))
	if _captain_model.selected != at:
		_captain_model.select(at)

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
	if game.war.champions <= 0 or Duel.deploy_only or game.war.deployment_only:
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
		if not is_instance_valid(c.unit):      # the armies were set down again: choose afresh
			_champs.clear()
			_champs_picked = false
			return
		var u: Unit = c.unit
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
		var flank := bool(game.nerve.shaken(u))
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
		game.input_log.append({"tick": game.ticks, "side": War.SIDE[team], "kind": "order", "order_no": game.command.sent_count, "data": cmd})

# ---------------------------------------------------------------- panel rendering
func _set_list(box: VBoxContainer, lines: Array) -> void:
	var wrap_w := 240.0 if mind_mode == 2 else (196.0 if mind_mode == 1 else 176.0)
	while box.get_child_count() < lines.size():
		box.add_child(_wrapped(10 if mind_mode < 2 else 11, PARCHMENT, wrap_w))
	while box.get_child_count() > lines.size():
		var last_c := box.get_child(box.get_child_count() - 1)
		box.remove_child(last_c)
		last_c.queue_free()
	for i in lines.size():
		var lbl: Label = box.get_child(i)
		lbl.text = str(lines[i][0])
		lbl.add_theme_color_override("font_color", lines[i][1])
		lbl.custom_minimum_size.x = wrap_w

func _urgency(r: Dictionary) -> int:
	if r.mood in SHAKEN or r.mood == "running":
		return 4
	if r.mood == "wavering" or r.mood == "destroyed":
		return 3
	if r.mood == "uneasy" or int(r.hurt_resting) > 0:
		return 2
	if r.order not in ["", "own judgement", "hold"]:
		return 1
	return 0

func _refresh() -> void:
	_tags.clear()
	var minds: Dictionary = game.war.minds if game.war else {}
	var vp_h := get_viewport().get_visible_rect().size.y
	var max_rows := 4 if mind_mode == 0 else (5 if mind_mode == 1 else 6)
	if vp_h < 760.0 and mind_mode == 2:
		max_rows = 5
	var mode_name: String = ["minimal", "compact", "full"][mind_mode]
	for team in 2:
		var b: Dictionary = _boards[team]
		var w := 256.0 if mind_mode == 2 else (212.0 if mind_mode == 1 else 192.0)
		b.panel.custom_minimum_size.x = w
		b.expects.custom_minimum_size.x = w - 12.0
		b.says.custom_minimum_size.x = w - 12.0
		b.footer.text = "M: %s · Tab: hide" % mode_name
		var side_key: String = War.SIDE[team]
		var m: Dictionary = minds.get(side_key, {}) if typeof(minds.get(side_key)) == TYPE_DICTIONARY else {}
		var is_ai := _is_ai_team(team)
		b.head.text = "%s%s" % [_led(team), game.armies[team].name]
		var wakes := int(m.get("wakes", 0))
		var orders: Array = m.get("orders", []) if typeof(m.get("orders")) == TYPE_ARRAY else []
		var thoughts: Array = m.get("thoughts", []) if typeof(m.get("thoughts")) == TYPE_ARRAY else []
		var champs: Array = m.get("champions", []) if typeof(m.get("champions")) == TYPE_ARRAY else []
		if not orders.is_empty() and typeof(orders[0]) == TYPE_DICTIONARY:
			var ot := int(orders[0].get("t", -1))
			if ot > _last_order_t[team]:
				_last_order_t[team] = ot
				_active_until[team] = maxf(_active_until[team], float(game.clock) + 8.5)
				var ow := str(orders[0].get("why", "")).strip_edges()
				if ow != "" and (game.reins == null or game.reins.team == team):
					why[team] = ow
					if _callouts[team].is_empty() or float(game.clock) >= float(_callouts[team].get("until", 0.0)):
						var o_who := ", ".join(orders[0].get("who", [])) if typeof(orders[0].get("who")) == TYPE_ARRAY else str(orders[0].get("who", ""))
						_callouts[team] = {
							"team": team,
							"head": "%s · %s: %s" % [("Captain " + str(orders[0].by)) if orders[0].has("by") else str(game.armies[team].name), o_who, str(orders[0].get("do", ""))],
							"text": ow,
							"at": game.centre(team, o_who.get_slice(",", 0).strip_edges()),
							"until": float(game.clock) + 7.5,
						}
		if not thoughts.is_empty() and typeof(thoughts[0]) == TYPE_DICTIONARY:
			var tt := int(thoughts[0].get("t", -1))
			if tt > _last_thought_t[team]:
				_last_thought_t[team] = tt
				_active_until[team] = maxf(_active_until[team], float(game.clock) + 8.5)

		var meta_parts: Array[String] = []
		if is_ai and mind_mode > 0:
			meta_parts.append("Wakes %d · Orders %d" % [wakes, orders.size()])
		if _memory_note[team] != "":
			meta_parts.append(_memory_note[team])
		b.meta.visible = not meta_parts.is_empty()
		b.meta.text = " · ".join(meta_parts)

		var plan_says := str(m.get("says", "") if m.get("says") else game.armies[team].says)
		var plan_exp := str(m.get("expects", "") if m.get("expects") else game.armies[team].expects)
		b.expects.visible = mind_mode > 0 and plan_exp != "" and (mind_mode == 2 or game.clock < 8.5)
		b.expects.text = "Expects: %s" % plan_exp
		if mind_mode == 0:
			b.says.visible = why[team] != ""
			b.says.text = why[team]
		else:
			b.says.visible = plan_says != "" and (mind_mode == 2 or game.clock < 8.5)
			b.says.text = "Plan: %s" % plan_says

		var t_lines: Array = []
		if mind_mode == 1 and not thoughts.is_empty():
			var th: Dictionary = thoughts[0]
			t_lines.append(["%ds: %s" % [int(th.get("t", 0)), str(th.get("text", ""))], THOUGHT_COL])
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
				var who_s := (", ".join(od.get("who", [])) if typeof(od.get("who")) == TYPE_ARRAY else str(od.get("who", ""))).replace("_", " ")
				var do_s := str(od.get("do", ""))
				var head_s := "%ds %s: %s" % [int(od.get("t", 0)), who_s, str(DOING.get(do_s, do_s.replace("_", " ")))]
				if od.has("by"):
					head_s = "%s · %s" % [str(od.by), head_s]
				if od.get("target"):
					head_s += " → " + str(od.get("target")).replace("_", " ")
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
		var captain_of := {}      # wing -> his name, for the banner of that wing
		for cap in m.get("captains", []):
			if typeof(cap) != TYPE_DICTIONARY:
				continue
			var gone: bool = cap.get("gone", false)
			if not gone:
				captain_of[str(cap.get("wing", ""))] = str(cap.get("name", ""))
			if mind_mode == 0:
				continue
			var txt := "⚑ %s, %s wing%s" % [str(cap.get("name", "")), str(cap.get("wing", "")), " (gone quiet)" if gone else ""]
			if cap.get("words"):
				txt += "\n  “%s”" % str(cap.words)
			elif cap.get("goal"):
				txt += "\n  " + str(cap.goal)
			c_lines.append([txt, MOOD["destroyed"] if gone else CHAMP_COL])
		b.champs.visible = not c_lines.is_empty()
		_set_list(b.champs, c_lines)

		# gather and prioritize urgent companies so nothing vital is clipped
		var list := []
		var any_trouble := false
		for c in game.companies.values():
			if c.team != team:
				continue
			var r: Dictionary = game.command._company(team, c)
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
			var urg := _urgency(r)
			if urg >= 3:
				any_trouble = true
			if r.men > 0:
				var led_by: String = captain_of.get(r.wing, "")      # one banner a wing carries his name
				captain_of.erase(r.wing)
				var draw_tag: bool = mind_mode == 2 or urg >= 2 or (mind_mode == 1 and (r.order not in ["", "own judgement", "hold"] or r.men < r.of)) or r.order == "charge"
				if draw_tag or led_by != "":
					_tags.append([c, "%s%s · %s" % ["Capt. %s · " % led_by if led_by else "", str(r.name).replace("_", " "), r.mood if r.mood in SHAKEN else doing], COLOR[team], MOOD.get(r.mood, Color.WHITE), float(r.men) / maxi(r.of, 1)])
			list.append({"r": r, "doing": doing, "urg": urg})
		list.sort_custom(func(a: Dictionary, bb: Dictionary) -> bool:
			if a.urg != bb.urg:
				return a.urg > bb.urg
			return str(a.r.name) < str(bb.r.name))

		var rows: VBoxContainer = b.rows
		var n := 0
		for item: Dictionary in list:
			if n >= max_rows:
				break
			if mind_mode == 0 and int(item.urg) < 3:
				continue
			if mind_mode == 1 and int(item.urg) == 0 and game.clock >= 8.5:
				continue
			var r: Dictionary = item.r
			while rows.get_child_count() <= n:
				rows.add_child(_label(11, Color.WHITE))
			var row: Label = rows.get_child(n)
			n += 1
			var extra := ""
			if r.men > 0:
				if r.breath in ["tired", "spent"]:
					extra += " · %s" % r.breath
				if r.hurt_resting > 0:
					extra += " · %d hurt" % r.hurt_resting
			row.text = "%s  %d/%d  %s%s" % [str(r.name).replace("_", " "), r.men, r.of, item.doing, extra]
			row.add_theme_color_override("font_color", MOOD.get(r.mood, Color.WHITE))
		while rows.get_child_count() > n:
			var rc := rows.get_child(rows.get_child_count() - 1)
			rows.remove_child(rc)
			rc.queue_free()
		b.sep.visible = n > 0
		b.rows.visible = n > 0

		# hide side panels while nothing is happening (unless Full mode)
		var show_panel := false
		if not game.over:
			if game.reins != null:      # his own order panel says it already; M to Full for the list
				show_panel = mind_mode == 2 and not _secret(team)
			elif mind_mode == 2:
				show_panel = true
			elif any_trouble or game.clock < _active_until[team] or (mind_mode == 1 and game.clock < 7.5):
				show_panel = true
		b.panel.set_meta("want_show", show_panel)

func _spot(at: Vector3, up := 0.1) -> Vector3:
	return Vector3(at.x, World.ground(at.x, at.z) + up, at.z)

func _draw_field() -> void:
	var cam: Camera3D = game.cam
	if game.over or cam == null or (is_instance_valid(game.raising) and game.raising._lens):
		return      # while the works go up the picture is not taken from where this camera stands
	var far := clampf((game.cam.dist - 9.0) / 4.0, 0.0, 1.0)
	if far > 0.0:
		for a in arrows:
			if _secret(a[0]):
				continue
			_arrow(cam, a[0], a[1], minf(1.0, a[2]) * far)
		for t in _tags:
			if game.reins != null:
				break      # his companies wear his own banners; theirs he must judge by eye
			var at := _spot(game.centre(t[0].team, t[0].name), 2.9)
			if cam.is_position_behind(at):
				continue
			var p := cam.unproject_position(at)
			var size := _font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var box := Rect2(p - Vector2(size.x / 2.0 + 5, 11), Vector2(size.x + 10, 18))
			_field.draw_rect(box, Color(0.06, 0.05, 0.04, 0.62 * far))
			_field.draw_rect(Rect2(box.position + Vector2(0, 18), Vector2(box.size.x * t[4], 3)), Color(t[3], far))
			_field.draw_string(_font, box.position + Vector2(5, 13), t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(t[2], far))
	_draw_reason_callout(cam)

func _wrap_text(text: String, max_w: float, font_size: int, max_lines: int) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word: String in text.split(" ", false):
		var trial := word if line == "" else (line + " " + word)
		if _font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_w:
			line = trial
		else:
			if line != "":
				out.append(line)
			if out.size() >= max_lines - 1:
				var tail := word
				while tail.length() > 1 and _font.get_string_size(tail + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w:
					tail = tail.left(tail.length() - 1)
				out.append(tail + "…")
				return out
			line = word
	if line != "":
		out.append(line)
	return out

# place the general's reason beside the active moment or latest order, without covering it
func _draw_reason_callout(cam: Camera3D) -> void:
	var pick := {}
	var mom: Dictionary = cam.moment if "moment" in cam and typeof(cam.moment) == TYPE_DICTIONARY else {}
	var watching: bool = game.reins == null
	var best_t := -1.0
	for team in 2:
		if not watching and team != game.reins.team:
			continue
		var c: Dictionary = _callouts[team]
		if not c.is_empty() and float(game.clock) < float(c.until) and float(c.until) > best_t:
			best_t = float(c.until)
			pick = c.duplicate()
	if not mom.is_empty() and str(mom.get("label", "")) != "" and watching:
		var m_team := clampi(int(mom.get("team", 0)), 0, 1)
		if pick.is_empty():
			var reason: String = str(why[m_team]) if str(why[m_team]) != "" else str(why[1 - m_team])
			var who_t: int = m_team if str(why[m_team]) != "" else (1 - m_team)
			if reason != "":
				pick = {
					"team": who_t,
					"head": "%s · %s" % [str(mom.label), game.armies[who_t].name],
					"text": reason,
					"at": mom.at,
					"until": float(game.clock) + 2.0,
				}
		else:
			pick["at"] = mom.at
	if pick.is_empty():
		return
	var at := _spot(pick.at, 2.4)
	if cam.is_position_behind(at):
		return
	var p := cam.unproject_position(at)
	var vp := get_viewport().get_visible_rect().size
	var text_w := 206.0
	var lines := _wrap_text(str(pick.text), text_w, 11, 3)
	var head := str(pick.head)
	var head_w := _font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var body_w := head_w
	for ln: String in lines:
		body_w = maxf(body_w, _font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
	var box_w := clampf(body_w + 18.0, 130.0, 232.0)
	var box_h := 22.0 + float(lines.size()) * 14.0
	var right_clear := vp.x - p.x - 56.0
	var left_clear := p.x - 56.0
	var place_right := right_clear >= box_w or right_clear >= left_clear
	# avoid overlapping a visible side panel when possible
	if place_right and _boards[1].panel.visible and p.x + 56.0 + box_w > vp.x - _boards[1].panel.size.x - 16.0 and left_clear >= box_w:
		place_right = false
	elif not place_right and _boards[0].panel.visible and p.x - 56.0 - box_w < _boards[0].panel.size.x + 16.0 and right_clear >= box_w:
		place_right = true
	var bx := (p.x + 52.0) if place_right else (p.x - 52.0 - box_w)
	var by := p.y - box_h * 0.5 - 12.0
	# between the corner panels, never under them
	var from: float = _boards[0].panel.size.x + 18.0 if _boards[0].panel.visible else 12.0
	var to: float = vp.x - box_w - (_boards[1].panel.size.x + 18.0 if _boards[1].panel.visible else 12.0)
	bx = clampf(bx, from, maxf(from, to))
	by = clampf(by, 92.0, maxf(92.0, vp.y - box_h - 78.0))
	var alpha := clampf(float(pick.until) - float(game.clock), 0.0, 1.0)
	if alpha <= 0.02:
		return
	var team := clampi(int(pick.team), 0, 1)
	var col := Color(COLOR[team], 0.92 * alpha)
	var rect := Rect2(bx, by, box_w, box_h)
	# subtle leader line stopping well short of the action point so nothing covers the fight
	var anchor := Vector2(rect.position.x if place_right else rect.end.x, rect.position.y + box_h * 0.5)
	var dir := (p - anchor)
	var dist_px := dir.length()
	if dist_px > 34.0:
		var tip := p - dir.normalized() * 24.0
		_field.draw_line(anchor, tip, Color(COLOR[team], 0.55 * alpha), 1.5, true)
		_field.draw_circle(tip, 2.5, Color(COLOR[team], 0.72 * alpha))
	_field.draw_rect(rect, Color(0.06, 0.048, 0.036, 0.84 * alpha))
	_field.draw_rect(Rect2(rect.position.x if place_right else rect.end.x - 3.0, rect.position.y, 3.0, rect.size.y), col)
	_field.draw_string(_font, rect.position + Vector2(9, 13), head, HORIZONTAL_ALIGNMENT_LEFT, int(box_w - 16), 10, col)
	for i in lines.size():
		_field.draw_string(_font, rect.position + Vector2(9, 28 + i * 14), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(PARCHMENT, 0.95 * alpha))

# a place part of the way along a bent path
static func _along(places: Array, t: float) -> Vector3:
	var all := 0.0
	for i in range(1, places.size()):
		all += places[i].distance_to(places[i - 1])
	var left := all * t
	for i in range(1, places.size()):
		var bit: float = places[i].distance_to(places[i - 1])
		if left <= bit or i == places.size() - 1:
			return places[i - 1].lerp(places[i], clampf(left / maxf(bit, 0.001), 0.0, 1.0))
		left -= bit
	return places[-1]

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
	# by the way they are really going; what the other side has in mind is not for a commander to see
	var places := [from, to]
	var b = game.march.bodies.get(int(o.get("no", -1)))
	if o.do == "move" and b != null and (game.reins == null or game.reins.team == team):
		places = [from] + b.way + [to]
	var bow := (to - from).cross(Vector3.UP) * (0.12 if places.size() == 2 else 0.0)
	var line := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		var at := _spot(_along(places, t) + bow * sin(t * PI), 0.25)
		if cam.is_position_behind(at):
			return
		line.append(cam.unproject_position(at))
	var color := Color(COLOR[team], 0.8 * seen)
	_field.draw_polyline(line, Color(0, 0, 0, 0.45 * seen), 9.0, true)
	_field.draw_polyline(line, color, 5.0, true)
	var tip := line[16]
	var back := (line[14] - tip).normalized() * 18.0
	_field.draw_colored_polygon(PackedVector2Array([tip - back * 0.4, tip + back.rotated(0.5), tip + back.rotated(-0.5)]), color)
