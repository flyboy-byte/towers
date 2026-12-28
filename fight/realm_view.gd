class_name RealmView
extends CanvasLayer
# Hand-drawn medieval campaign map screen in pure GDScript (no external assets).
# All external strings (names, letters, chronicle, led models) use plain
# Label.text or CanvasItem.draw_string() — never RichTextLabel or BBCode.

signal finished_intro()
signal length_picked(length: String)
signal human_action(payload: Dictionary, cb: Callable)
signal again_wanted(who: Array, size: String)
signal leave_wanted()

# Four distinct heraldic medieval colors, indexed by lord order in data.lords.
const LORD_COLORS: Array[Color] = [
	Color(0.68, 0.16, 0.15), # Crimson
	Color(0.15, 0.31, 0.57), # Royal sapphire
	Color(0.16, 0.44, 0.26), # Forest emerald
	Color(0.75, 0.47, 0.11), # Burnished ochre
]

# Warm aged-parchment & sepia-ink palette matching Towers' umber/brass aesthetic.
const PARCH_LIGHT := Color(0.95, 0.90, 0.79)
const PARCH_MID := Color(0.89, 0.82, 0.67)
const PARCH_EDGE := Color(0.72, 0.60, 0.43)
const INK := Color(0.19, 0.13, 0.08)
const INK_MID := Color(0.32, 0.23, 0.14)
const INK_SOFT := Color(0.46, 0.35, 0.23)
const INK_FAINT := Color(0.50, 0.39, 0.25, 0.24)
const BRASS := Color(0.73, 0.54, 0.22)
const BRASS_BRIGHT := Color(0.90, 0.73, 0.38)
const UMBER := Color(0.12, 0.085, 0.055)
const WATER := Color(0.47, 0.58, 0.60, 0.36)
const WATER_LINE := Color(0.28, 0.40, 0.44, 0.58)
const MEADOW_WASH := Color(0.56, 0.62, 0.36, 0.16)
const WOOD_WASH := Color(0.33, 0.44, 0.24, 0.20)
const RIDGE_WASH := Color(0.50, 0.40, 0.29, 0.16)
const WAX_RED := Color(0.64, 0.13, 0.12)
const WAX_DARK := Color(0.38, 0.06, 0.06)

const INTRO_DURATION := 1.4
const LETTER_SEAL_TIME := 0.65
const LETTER_UNFOLD_TIME := 0.38
const LETTER_CLOSE_TIME := 0.40
const LETTER_GAP_TIME := 0.25
const MAX_LETTER_QUEUE := 12
const MAX_CHRONICLE_ROWS := 24

var _data: Dictionary = {}
var _lord_order: Array[String] = []
var _lord_indices: Dictionary = {}
var _initialized := false

var _time := 0.0
var _intro_started := false
var _intro_done := false
var _intro_t := 0.0
var _intro_alpha := 0.0

var _parch_tex: ImageTexture
var _title_font: Font
var _body_font: Font
var _italic_font: Font

# Root & layout controls
var _root: Control
var _backdrop: _BackdropCanvas
var _map_canvas: _MapCanvas

# Header controls
var _header_panel: PanelContainer
var _when_label: Label
var _season_label: Label
var _length_row: HBoxContainer
var _short_btn: Button
var _long_btn: Button
var _phase_badge: PanelContainer
var _phase_label: Label
var _timer_badge: PanelContainer
var _timer_label: Label
var _winner_banner: PanelContainer
var _winner_label: Label
var _winner_dot: ColorRect

# Chronicle controls
var _chronicle_panel: PanelContainer
var _chronicle_scroll: ScrollContainer
var _chronicle_list: VBoxContainer
var _chronicle_keys: Array[String] = []
var _chronicle_anim_nodes: Array[Dictionary] = []
var _companies_box: VBoxContainer
var _companies_list: VBoxContainer
var _companies_sig := ""

# Bottom lord cards
var _lords_row: HBoxContainer
var _lord_cards: Dictionary = {}
var _lord_card_signature := ""

# Letter presentation state
var _letter_keys: Array[String] = []
var _letter_queue: Array[Dictionary] = []
var _letter_active: Dictionary = {}
var _letter_phase := "idle" # "idle", "seal", "unfold", "hold", "close", "gap"
var _letter_t := 0.0
var _letter_hold := 4.5
var _letter_layer: Control
var _letter_card: _LetterCard
var _letter_from_lbl: Label
var _letter_to_lbl: Label
var _letter_season_lbl: Label
var _letter_body_lbl: Label
var _letter_queue_lbl: Label
var _letter_progress: ColorRect
var _letter_seal: _WaxSealWidget
var _letter_content: Control
var _letter_pip: ColorRect
var _letter_from_color := WAX_RED
var _letter_open_amount := 0.0
var _letter_seal_crack := 0.0

# Cached layout rects for zero-overlap responsive scaling
var _ui_scale := 1.0
var _map_rect := Rect2(24, 84, 930, 530)

# Animated state diffs
var _last_places_sig := ""
var _last_marched_sig := ""
var _last_pacts_sig := ""
var _last_battle_sig := ""
var _place_flash: Dictionary = {} # place_name -> flash age remaining
var _pledge_flash: Dictionary = {} # place_name -> {"t": float, "kept": bool}
var _last_pledge_status: Dictionary = {} # pledge_id -> status String
var _last_owners: Dictionary = {} # place_name -> owner String
var _events_by_id: Dictionary = {} # event_id -> {season, kind, place}
var _march_reveal := 1.0
var _battle_reveal := 1.0

# End-of-war story panel
var _story_panel: PanelContainer
var _story_headline_lbl: Label
var _story_note_box: PanelContainer
var _story_note_lbl: Label
var _story_promise_lbl: Label
var _story_promise_bar: ColorRect
var _story_order_lbl: Label
var _story_mercy_lbl: Label
var _story_turn_lbl: Label
var _story_again_btn: Button
var _story_menu_btn: Button
var _story_timeline_row: HBoxContainer
var _story_sig := ""
var can_rematch := false

# Pre-battle Command / Watch choice card
var _battle_panel: PanelContainer
var _battle_eyebrow_lbl: Label
var _battle_title_lbl: Label
var _battle_match_lbl: Label
var _battle_stakes_lbl: Label
var _battle_rematch_box: PanelContainer
var _battle_rematch_lbl: Label
var _battle_letter_lbl: Label
var _battle_btn_row: HBoxContainer
var _battle_prompt_id := -1
var _battle_prompt_cb: Callable = Callable()

# Human lord council controls (only visible when waiting_human is non-empty)
var _hc_panel: PanelContainer
var _hc_title_lbl: Label
var _hc_status_lbl: Label
var _hc_muster_lbl: Label
var _hc_muster_opt: OptionButton
var _hc_move_row: HBoxContainer
var _hc_move_lbl: Label
var _hc_count_lbl: Label
var _hc_undo_btn: Button
var _hc_end_btn: Button
var _hc_dialog: PanelContainer
var _hc_dialog_box: VBoxContainer
var _hc_dialog_kind := "" # "", "letter", "pact"
var _hc_lord := ""
var _hc_season := -1
var _hc_busy := false
var _hc_sel_from := ""
var _hc_sel_to := ""
var _hc_send_n := 0
var _hc_staged_moves: Array = [] # [{from, to, count, all, men}]
var _hc_muster: Dictionary = {} # place -> kind
var _hc_last_error := ""


static func lord_color(index: int) -> Color:
	return LORD_COLORS[posmod(index, LORD_COLORS.size())]


func _ready() -> void:
	layer = 20
	_init_fonts()
	_parch_tex = _build_parchment_texture(512, 512)
	_build_ui()
	_root.resized.connect(_update_layout)
	_update_layout()


func show_realm(data: Dictionary) -> void:
	if _root == null:
		return
	var first := not _initialized
	_initialized = true
	_data = data.duplicate(true)

	# Keep deterministic lord ordering for heraldic colors.
	var lords_dict: Dictionary = _get_dict(_data, "lords")
	var new_order: Array[String] = []
	for key in lords_dict.keys():
		new_order.append(str(key))
	if new_order != _lord_order:
		_lord_order = new_order
		_lord_indices.clear()
		for i in _lord_order.size():
			_lord_indices[_lord_order[i]] = i

	if first and not _intro_started:
		_intro_started = true
		_intro_t = 0.0
		_intro_alpha = 0.0

	_update_header()
	_update_lord_cards(first)
	_index_events()
	_diff_map_state(first)
	_diff_chronicle(first)
	_update_companies()
	_diff_letters(first)
	_update_story()

	if _map_canvas != null:
		_map_canvas.sync_data(_data, _lord_order, _lord_indices)
	if _backdrop != null:
		_backdrop.queue_redraw()
	_update_human_council()
	var stage := str(_data.get("stage", "")).to_lower()
	var phase := str(_data.get("phase", "")).to_lower()
	if _battle_panel != null and (phase == "over" or stage not in ["ready", "battle"]):
		_battle_panel.visible = false
		_battle_prompt_id = -1
		_battle_prompt_cb = Callable()


func ask_battle(f: Dictionary, on_pick: Callable) -> void:
	if _battle_panel == null:
		on_pick.call(-1)
		return
	var bid := int(f.get("id", -1))
	if bid == _battle_prompt_id and _battle_panel.visible:
		return
	_battle_prompt_id = bid
	_battle_prompt_cb = on_pick

	# Hide floating letter so the battle choice card is completely unobstructed.
	if _letter_layer != null:
		_letter_layer.visible = false

	var place := str(f.get("place", "the field"))
	var ground := str(f.get("map", "meadow")).replace("_", " ").capitalize()
	var lords_d: Dictionary = _get_dict(f, "lords")
	var red_name := str(lords_d.get("red", "Red"))
	var blue_name := str(lords_d.get("blue", "Blue"))
	var plans_d: Dictionary = _get_dict(f, "plans")
	var red_men := _count_plan_men(_get_dict(plans_d, "red"))
	var blue_men := _count_plan_men(_get_dict(plans_d, "blue"))
	var human_d: Dictionary = _get_dict(f, "human")
	var red_h := bool(human_d.get("red", false))
	var blue_h := bool(human_d.get("blue", false))

	_battle_eyebrow_lbl.text = "BATTLE %d  ·  %s" % [maxi(1, bid), ground.to_upper()]
	_battle_title_lbl.text = "The Battle of %s" % place
	_battle_match_lbl.text = "%s (%d)   vs   %s (%d)" % [red_name, red_men, blue_name, blue_men]
	var stakes := _get_array(f, "stakes")
	if _battle_stakes_lbl != null:
		_battle_stakes_lbl.visible = not stakes.is_empty()
		var s_lines: Array[String] = []
		for st in stakes:
			s_lines.append(str(st))
		_battle_stakes_lbl.text = " · ".join(s_lines)

	# C3: show spared men returning to face their benefactor and the letter that was sent.
	var rematches := _get_array(f, "rematches")
	if rematches.is_empty():
		_battle_rematch_box.visible = false
	else:
		_battle_rematch_box.visible = true
		var lines: Array[String] = []
		var l_lines: Array[String] = []
		for raw_rm in rematches:
			if typeof(raw_rm) != TYPE_DICTIONARY:
				continue
			var rm: Dictionary = raw_rm
			lines.append("%s (%d men) face %s again — spared at %s in Season %d." % [
				str(rm.get("name", "Spared men")),
				int(rm.get("men", 0)),
				str(rm.get("spared_by", "")),
				str(rm.get("place_from", "")),
				int(rm.get("season_spared", 1)),
			])
			var ltr_val: Variant = rm.get("letter", null)
			if typeof(ltr_val) == TYPE_DICTIONARY and str((ltr_val as Dictionary).get("words", "")) != "":
				var ltr: Dictionary = ltr_val
				var to_str := "everyone" if str(ltr.get("to", "all")) == "all" else str(ltr.get("to", ""))
				l_lines.append("Letter from %s to %s (S%d, ruler's own words): “%s”" % [
					str(ltr.get("from", "")), to_str, int(ltr.get("season", 1)), str(ltr.get("words", "")),
				])
			else:
				l_lines.append("No letter was sent before quarter was granted at %s." % str(rm.get("place_from", "")))
		_battle_rematch_lbl.text = "\n".join(lines)
		_battle_letter_lbl.text = "\n".join(l_lines)

	_clear_children(_battle_btn_row)
	if red_h and not blue_h:
		_battle_btn_row.add_child(_mk_battle_btn("Command %s" % red_name, _color_for_lord(red_name), 0))
	elif blue_h and not red_h:
		_battle_btn_row.add_child(_mk_battle_btn("Command %s" % blue_name, _color_for_lord(blue_name), 1))
	else:
		_battle_btn_row.add_child(_mk_battle_btn("Command %s" % red_name, _color_for_lord(red_name), 0))
		_battle_btn_row.add_child(_mk_battle_btn("Command %s" % blue_name, _color_for_lord(blue_name), 1))
	var watch := _mk_battle_btn("Watch", INK_MID, -1)
	_battle_btn_row.add_child(watch)
	if not red_h and not blue_h:
		_watch_soon(watch, bid)

	_battle_panel.visible = true
	_update_battle_geometry()


# a war between computers goes on by itself when nobody picks
func _watch_soon(watch: Button, bid: int) -> void:
	for left in range(20, 0, -1):
		if not is_instance_valid(watch) or bid != _battle_prompt_id or not _battle_panel.visible:
			return
		watch.text = "Watch (%d)" % left
		await get_tree().create_timer(1.0).timeout
	if is_instance_valid(watch) and bid == _battle_prompt_id and _battle_panel.visible:
		_pick_battle_mode(-1)

func _pick_battle_mode(cmd_team: int) -> void:
	var cb := _battle_prompt_cb
	_battle_prompt_cb = Callable()
	if _battle_panel != null:
		_battle_panel.visible = false
	if cb.is_valid():
		cb.call(cmd_team)


func _mk_battle_btn(label: String, tint: Color, cmd_team: int) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_override("font", _title_font)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", PARCH_LIGHT)
	b.add_theme_color_override("font_hover_color", PARCH_LIGHT)
	b.add_theme_stylebox_override("normal", _pill_style(tint, BRASS_BRIGHT, 12, 7))
	b.add_theme_stylebox_override("hover", _pill_style(tint.lightened(0.14), BRASS_BRIGHT, 12, 7))
	b.add_theme_stylebox_override("pressed", _pill_style(tint.darkened(0.14), BRASS_BRIGHT, 12, 7))
	b.pressed.connect(_pick_battle_mode.bind(cmd_team))
	return b


static func _count_plan_men(plan: Dictionary) -> int:
	var total := 0
	for raw in plan.get("units", []):
		if typeof(raw) == TYPE_DICTIONARY:
			total += int((raw as Dictionary).get("count", 0))
	return total


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt

	# Opening reveal then emit finished_intro once.
	if _intro_started and not _intro_done:
		_intro_t += dt
		_intro_alpha = smoothstep(0.0, 0.72, _intro_t)
		_root.modulate.a = _intro_alpha
		if _intro_t >= INTRO_DURATION:
			_intro_done = true
			_root.modulate.a = 1.0
			finished_intro.emit()
	elif _intro_done and _root.modulate.a < 1.0:
		_root.modulate.a = 1.0

	# Map animation ticks (flags, marching arrows, battle swords, owner flashes).
	if _march_reveal < 1.0:
		_march_reveal = minf(1.0, _march_reveal + dt * 2.1)
	if _battle_reveal < 1.0:
		_battle_reveal = minf(1.0, _battle_reveal + dt * 2.6)

	var expired: Array[String] = []
	for p: String in _place_flash.keys():
		var left: float = float(_place_flash[p]) - dt
		if left <= 0.0:
			expired.append(p)
		else:
			_place_flash[p] = left
	for p in expired:
		_place_flash.erase(p)

	var pf_expired: Array[String] = []
	for p: String in _pledge_flash.keys():
		var info: Dictionary = _pledge_flash[p]
		info.t = float(info.t) - dt
		if float(info.t) <= 0.0:
			pf_expired.append(p)
	for p in pf_expired:
		_pledge_flash.erase(p)

	if _map_canvas != null:
		_map_canvas.tick(_time, _march_reveal, _battle_reveal, _place_flash, _pledge_flash)

	# Smoothly fade in newly appended chronicle entries.
	for i in range(_chronicle_anim_nodes.size() - 1, -1, -1):
		var item: Dictionary = _chronicle_anim_nodes[i]
		var node: Control = item.node
		if not is_instance_valid(node):
			_chronicle_anim_nodes.remove_at(i)
			continue
		item.t = float(item.t) + dt
		var frac := clampf(float(item.t) / 0.48, 0.0, 1.0)
		var eased := smoothstep(0.0, 1.0, frac)
		node.modulate.a = eased
		if frac >= 1.0:
			_chronicle_anim_nodes.remove_at(i)

	# Advance wax-sealed letter presentation.
	_tick_letters(dt)


# ---------------------------------------------------------------------------
# Diffing helpers (never restart unchanged animations or queues)
# ---------------------------------------------------------------------------

func _index_events() -> void:
	var events := _get_array(_data, "events")
	for raw in events:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw
		var eid := str(d.get("id", ""))
		if eid == "":
			continue
		_events_by_id[eid] = {
			"season": int(d.get("season", 0)),
			"kind": str(d.get("kind", "note")),
			"place": str(d.get("place", "")) if d.get("place", null) != null else "",
		}


func _diff_map_state(first: bool) -> void:
	var places: Dictionary = _get_dict(_data, "places")
	var places_sig_parts: PackedStringArray = PackedStringArray()
	for p_key in places.keys():
		var pname := str(p_key)
		var pinfo: Dictionary = _get_dict(places, pname)
		var owner := str(pinfo.get("lord", "")) if pinfo.get("lord", null) != null else ""
		var men_total := _sum_men(_get_dict(pinfo, "men"))
		places_sig_parts.append("%s:%s:%d" % [pname, owner, men_total])
		if not first:
			var prev_owner := str(_last_owners.get(pname, ""))
			if prev_owner != owner:
				_place_flash[pname] = 1.6
		_last_owners[pname] = owner
	places_sig_parts.sort()
	var places_sig := "|".join(places_sig_parts)
	if places_sig != _last_places_sig:
		_last_places_sig = places_sig

	# Flash gold/crimson rings when a public pledge resolves
	var pledges := _get_array(_data, "pledges")
	for raw in pledges:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var pl: Dictionary = raw
		var pid := str(pl.get("id", ""))
		var status := str(pl.get("status", "open"))
		var pplace := str(pl.get("place", ""))
		if not first and pid != "" and _last_pledge_status.has(pid):
			var prev_status := str(_last_pledge_status[pid])
			if prev_status == "open" and status in ["kept", "broken"] and pplace != "":
				_pledge_flash[pplace] = {"t": 2.4, "kept": status == "kept"}
		if pid != "":
			_last_pledge_status[pid] = status

	var marched_sig := JSON.stringify(_get_array(_data, "marched"))
	if marched_sig != _last_marched_sig:
		_last_marched_sig = marched_sig
		if not first:
			_march_reveal = 0.0

	var pacts_sig := JSON.stringify(_get_array(_data, "pacts"))
	if pacts_sig != _last_pacts_sig:
		_last_pacts_sig = pacts_sig

	var battle_val: Variant = _data.get("battle", null)
	var battle_sig := JSON.stringify(battle_val) if battle_val != null else "null"
	if battle_sig != _last_battle_sig:
		_last_battle_sig = battle_sig
		if not first and battle_val != null:
			_battle_reveal = 0.0


func _diff_chronicle(first: bool) -> void:
	var entries := _get_array(_data, "chronicle")
	var new_keys: Array[String] = []
	var clean_entries: Array[Dictionary] = []
	for raw in entries:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw
		var s := int(d.get("season", 0))
		var w := str(d.get("words", ""))
		var eid := str(d.get("id", ""))
		var kind := str(d.get("kind", "note"))
		var links := _get_array(d, "links")
		new_keys.append("%s|%d|%s" % [eid, s, w])
		clean_entries.append({"season": s, "words": w, "id": eid, "kind": kind, "links": links})

	if new_keys == _chronicle_keys:
		return

	var start_idx := 0
	if not first and not _chronicle_keys.is_empty():
		var overlap := _sequence_overlap(_chronicle_keys, new_keys)
		start_idx = overlap
		# Full replacement only if there is zero overlap and list shrank/reset.
		if overlap == 0 and new_keys.size() < _chronicle_keys.size():
			_clear_children(_chronicle_list)
			_chronicle_anim_nodes.clear()
	elif first:
		_clear_children(_chronicle_list)
		_chronicle_anim_nodes.clear()
		start_idx = maxi(0, clean_entries.size() - MAX_CHRONICLE_ROWS)

	var prev_season := -1
	if _chronicle_list.get_child_count() > 0:
		var last_meta: Variant = _chronicle_list.get_child(_chronicle_list.get_child_count() - 1).get_meta("season", -1)
		prev_season = int(last_meta)

	for idx in range(start_idx, clean_entries.size()):
		var entry: Dictionary = clean_entries[idx]
		var season: int = int(entry.season)
		var words: String = str(entry.words)
		if prev_season != -1 and season != prev_season:
			var sep := _make_chronicle_sep()
			sep.set_meta("season", season)
			_chronicle_list.add_child(sep)
		prev_season = season

		var link_note := _format_link_note(_get_array(entry, "links"))
		var row := _make_chronicle_row(season, words, str(entry.get("kind", "note")), link_note)
		row.set_meta("season", season)
		_chronicle_list.add_child(row)
		if not first:
			row.modulate.a = 0.0
			_chronicle_anim_nodes.append({"node": row, "t": 0.0})

	while _chronicle_list.get_child_count() > MAX_CHRONICLE_ROWS * 2:
		var oldest := _chronicle_list.get_child(0)
		_chronicle_list.remove_child(oldest)
		oldest.queue_free()

	_chronicle_keys = new_keys
	call_deferred("_scroll_chronicle_to_end")


func _format_link_note(links: Array) -> String:
	if links.is_empty():
		return ""
	var labels: Array[String] = []
	for raw_id in links:
		var lid := str(raw_id)
		if not _events_by_id.has(lid):
			continue
		var info: Dictionary = _events_by_id[lid]
		var kind_name := str(info.get("kind", "")).replace("_", " ")
		if kind_name == "pledge kept":
			kind_name = "vow kept"
		elif kind_name == "pledge broken":
			kind_name = "vow broken"
		var tag := "S%d %s" % [int(info.get("season", 0)), kind_name]
		if not labels.has(tag):
			labels.append(tag)
		if labels.size() >= 2:
			break
	if labels.is_empty():
		return ""
	return "↳ " + " · ".join(labels)


func _update_companies() -> void:
	if _companies_box == null:
		return
	var comps := _get_array(_data, "companies")
	var spared := _get_array(_data, "spared")
	var sig := JSON.stringify([comps, spared])
	if sig == _companies_sig:
		return
	_companies_sig = sig
	_clear_children(_companies_list)
	var shown := 0
	for raw in spared:
		if typeof(raw) != TYPE_DICTIONARY or shown >= 3:
			continue
		var s: Dictionary = raw
		var hist := _get_array(s, "history")
		var note := str((hist[hist.size() - 1] as Dictionary).get("words", "")) if not hist.is_empty() and typeof(hist[hist.size() - 1]) == TYPE_DICTIONARY else "Spared S%d" % int(s.get("season", 1))
		var row := _make_chronicle_row(int(s.get("season", 1)), "%s (%d) — %s" % [str(s.get("name", "Spared")), int(s.get("men_now", 0)), note], "mercy", "")
		_companies_list.add_child(row)
		shown += 1
	for raw in comps:
		if typeof(raw) != TYPE_DICTIONARY or shown >= 6:
			continue
		var c: Dictionary = raw
		var hist := _get_array(c, "history")
		var note := str(hist[hist.size() - 1]) if not hist.is_empty() else "%d win(s)" % int(c.get("wins", 1))
		var row := _make_chronicle_row(int(_data.get("season", 1)), "%s (%d, %dw) — %s" % [str(c.get("name", "Company")), int(c.get("men_now", 0)), int(c.get("wins", 1)), note], "order", "")
		_companies_list.add_child(row)
		shown += 1
	_companies_box.visible = shown > 0


func _scroll_chronicle_to_end() -> void:
	if is_instance_valid(_chronicle_scroll):
		var bar := _chronicle_scroll.get_v_scroll_bar()
		if is_instance_valid(bar):
			_chronicle_scroll.scroll_vertical = int(bar.max_value)


func _diff_letters(first: bool) -> void:
	# Once the war ends, clear the letter overlay so the Story of the War is unobstructed.
	if str(_data.get("phase", "")).to_lower() == "over":
		_letter_queue.clear()
		_letter_phase = "idle"
		if _letter_layer != null:
			_letter_layer.visible = false
		return
	var raw_letters := _get_array(_data, "letters")
	var new_keys: Array[String] = []
	var parsed: Array[Dictionary] = []
	for raw in raw_letters:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = raw
		var sender := str(d.get("from", ""))
		var recip := str(d.get("to", "all"))
		var season := int(d.get("season", 0))
		var words := str(d.get("words", ""))
		if words.strip_edges() == "":
			continue
		new_keys.append("%s|%s|%d|%s" % [sender, recip, season, words])
		parsed.append({"from": sender, "to": recip, "season": season, "words": words})

	if new_keys == _letter_keys:
		return

	var to_enqueue: Array[Dictionary] = []
	if first:
		# On opening load, show letters from the latest season (max 4) so the
		# audience immediately sees current diplomacy without an old backlog.
		if not parsed.is_empty():
			var latest_season := 0
			for item in parsed:
				latest_season = maxi(latest_season, int(item.season))
			var season_items: Array[Dictionary] = []
			for item in parsed:
				if int(item.season) == latest_season:
					season_items.append(item)
			var take_from := maxi(0, season_items.size() - 4)
			for i in range(take_from, season_items.size()):
				to_enqueue.append(season_items[i])
	else:
		var overlap := _sequence_overlap(_letter_keys, new_keys)
		for i in range(overlap, parsed.size()):
			to_enqueue.append(parsed[i])

	_letter_keys = new_keys

	for item in to_enqueue:
		if _letter_queue.size() >= MAX_LETTER_QUEUE:
			_letter_queue.pop_front()
		_letter_queue.append(item)

	if _letter_phase == "idle" and not _letter_queue.is_empty():
		_start_next_letter()
	elif _letter_phase != "idle":
		_refresh_letter_queue_badge()


static func _sequence_overlap(prev: Array[String], curr: Array[String]) -> int:
	# Longest suffix of prev matching a prefix of curr (handles sliding windows).
	var max_len := mini(prev.size(), curr.size())
	for k in range(max_len, 0, -1):
		var matched := true
		var offset := prev.size() - k
		for i in k:
			if prev[offset + i] != curr[i]:
				matched = false
				break
		if matched:
			return k
	return 0


# ---------------------------------------------------------------------------
# Letter presentation animation (THE STAR)
# ---------------------------------------------------------------------------

func _start_next_letter() -> void:
	if _letter_queue.is_empty():
		_letter_phase = "idle"
		_letter_layer.visible = false
		return
	_letter_active = _letter_queue.pop_front()
	var sender := str(_letter_active.get("from", ""))
	var recip := str(_letter_active.get("to", "all"))
	var season := int(_letter_active.get("season", 0))
	var words := str(_letter_active.get("words", ""))

	_letter_from_color = _color_for_lord(sender)
	_letter_pip.color = _letter_from_color
	_letter_from_lbl.text = sender
	_letter_from_lbl.add_theme_color_override("font_color", _letter_from_color.darkened(0.18))
	_letter_to_lbl.text = "All Lords of the Realm" if recip == "all" else recip
	_letter_season_lbl.text = _season_tag(season)
	_letter_body_lbl.text = "“%s”" % words
	_letter_progress.color = _letter_from_color
	_letter_progress.anchor_right = 1.0
	_letter_seal.set_wax_color(_letter_from_color, sender.left(1).to_upper())
	_letter_card.set_accent(_letter_from_color)

	# Generous reading time scaled to text length (~4.2s - 6.4s).
	_letter_hold = clampf(3.3 + float(words.length()) * 0.042, 4.2, 6.4)
	_refresh_letter_queue_badge()

	_letter_phase = "seal"
	_letter_t = 0.0
	_letter_open_amount = 0.0
	_letter_seal_crack = 0.0
	_letter_layer.visible = true
	_letter_layer.modulate.a = 0.0
	_letter_content.modulate.a = 0.0
	_letter_seal.visible = true
	_letter_seal.modulate.a = 1.0
	_letter_seal.set_crack(0.0)
	_letter_card.set_open_amount(0.28)
	_update_letter_geometry()


func _refresh_letter_queue_badge() -> void:
	if _letter_queue.is_empty():
		_letter_queue_lbl.text = "SEALED LETTER"
	else:
		_letter_queue_lbl.text = "+%d waiting" % _letter_queue.size()


func _tick_letters(dt: float) -> void:
	if _letter_layer == null:
		return
	match _letter_phase:
		"idle":
			if not _letter_queue.is_empty():
				_start_next_letter()
		"seal":
			_letter_t += dt
			var p := clampf(_letter_t / LETTER_SEAL_TIME, 0.0, 1.0)
			_letter_layer.modulate.a = smoothstep(0.0, 0.35, p)
			# Wax seal rests prominently, then cracks and parts at the end.
			_letter_seal_crack = smoothstep(0.45, 1.0, p)
			_letter_seal.set_crack(_letter_seal_crack)
			var pop := 1.0 + 0.06 * sin(p * PI)
			_letter_seal.scale = Vector2(pop, pop)
			_letter_card.set_open_amount(lerpf(0.24, 0.34, p))
			_letter_content.modulate.a = 0.0
			if p >= 1.0:
				_letter_phase = "unfold"
				_letter_t = 0.0
		"unfold":
			_letter_t += dt
			var p := clampf(_letter_t / LETTER_UNFOLD_TIME, 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - p, 3.0)
			_letter_open_amount = lerpf(0.34, 1.0, eased)
			_letter_card.set_open_amount(_letter_open_amount)
			_letter_seal.modulate.a = 1.0 - smoothstep(0.0, 0.55, p)
			_letter_seal.set_crack(1.0 + p * 0.6)
			_letter_content.modulate.a = smoothstep(0.25, 0.95, p)
			if p >= 1.0:
				_letter_seal.visible = false
				_letter_open_amount = 1.0
				_letter_card.set_open_amount(1.0)
				_letter_content.modulate.a = 1.0
				_letter_phase = "hold"
				_letter_t = 0.0
		"hold":
			_letter_t += dt
			var left := clampf(1.0 - _letter_t / maxf(_letter_hold, 0.1), 0.0, 1.0)
			_letter_progress.anchor_right = left
			if _letter_t >= _letter_hold:
				_letter_phase = "close"
				_letter_t = 0.0
		"close":
			_letter_t += dt
			var p := clampf(_letter_t / LETTER_CLOSE_TIME, 0.0, 1.0)
			_letter_layer.modulate.a = 1.0 - smoothstep(0.0, 1.0, p)
			_letter_card.set_open_amount(lerpf(1.0, 0.85, p))
			if p >= 1.0:
				_letter_layer.visible = false
				_letter_active = {}
				if not _letter_queue.is_empty():
					_letter_phase = "gap"
					_letter_t = 0.0
				else:
					_letter_phase = "idle"
		"gap":
			_letter_t += dt
			if _letter_t >= LETTER_GAP_TIME:
				_start_next_letter()


# ---------------------------------------------------------------------------
# Header & Lord Legend Updates
# ---------------------------------------------------------------------------

func _update_header() -> void:
	var when_str := str(_data.get("when", "")).strip_edges()
	if when_str == "":
		_when_label.text = "The Realm"
	else:
		_when_label.text = when_str.capitalize()

	var season := int(_data.get("season", 1))
	var seasons := int(_data.get("seasons", 5))
	var played_n := int(_data.get("played_battles", 0))
	var auto_n := int(_data.get("auto_battles", 0))
	var stxt := "Season %d of %d" % [season, seasons]
	if played_n > 0:
		stxt += " · %d fought" % played_n
	if auto_n > 0:
		stxt += " · %d %s" % [auto_n, "skirmish" if auto_n == 1 else "skirmishes"]
	_season_label.text = stxt

	var stage := str(_data.get("stage", "")).to_lower()
	var length_name := str(_data.get("length", "short")).to_lower()
	var phase := str(_data.get("phase", "council")).to_lower()
	if _length_row != null:
		_length_row.visible = season == 1 and phase == "council" and stage == "council"
		_short_btn.add_theme_stylebox_override("normal", _pill_style(BRASS.darkened(0.12) if length_name == "short" else Color(0.82, 0.75, 0.62, 0.8), BRASS, 8, 3))
		_short_btn.add_theme_color_override("font_color", PARCH_LIGHT if length_name == "short" else INK_MID)
		_long_btn.add_theme_stylebox_override("normal", _pill_style(BRASS.darkened(0.12) if length_name == "long" else Color(0.82, 0.75, 0.62, 0.8), BRASS, 8, 3))
		_long_btn.add_theme_color_override("font_color", PARCH_LIGHT if length_name == "long" else INK_MID)
	var phase_color := BRASS
	var phase_text := phase.to_upper()
	if phase == "council":
		phase_color = Color(0.24, 0.44, 0.30)
		phase_text = "COUNCIL"
	elif phase == "war":
		phase_color = Color(0.60, 0.16, 0.14)
		phase_text = "WAR"
	elif phase == "over":
		phase_color = Color(0.62, 0.44, 0.14)
		phase_text = "DRAW" if _data.get("draw", []) else "VICTORY"
	_phase_label.text = phase_text
	_phase_badge.add_theme_stylebox_override("panel", _pill_style(phase_color, BRASS_BRIGHT, 12, 4))

	if _data.has("seconds_left") and _data.get("seconds_left", null) != null:
		var secs := maxi(0, int(round(float(_data.get("seconds_left", 0)))))
		_timer_badge.visible = true
		_timer_label.text = "%ds" % secs
		var urgent := secs <= 15
		var bg := Color(0.58, 0.15, 0.13) if urgent else Color(0.22, 0.16, 0.10, 0.90)
		var border := Color(0.95, 0.65, 0.42) if urgent else BRASS
		_timer_badge.add_theme_stylebox_override("panel", _pill_style(bg, border, 11, 4))
	else:
		_timer_badge.visible = false

	var winner_raw: Variant = _data.get("winner", null)
	if winner_raw != null and str(winner_raw).strip_edges() != "":
		var wname := str(winner_raw)
		_winner_banner.visible = true
		_winner_dot.color = _color_for_lord(wname)
		_winner_label.text = "%s rules the realm" % wname
	elif _data.get("draw", []):
		_winner_banner.visible = true
		_winner_dot.color = BRASS
		_winner_label.text = "%s end level" % " and ".join(_data.draw)
	else:
		_winner_banner.visible = false


func _update_lord_cards(force: bool) -> void:
	var lords_dict: Dictionary = _get_dict(_data, "lords")
	var led_dict: Dictionary = _get_dict(_data, "led")
	var win_goal := maxi(1, int(_data.get("win_places", 6)))
	var sig_parts := PackedStringArray()
	sig_parts.append("goal:%d" % win_goal)
	for name in _lord_order:
		var info: Dictionary = _get_dict(lords_dict, name)
		var model := str(led_dict.get(name, "")).strip_edges()
		sig_parts.append("%s|%d|%d|%d|%d|%s|%s|%s" % [
			name,
			int(info.get("places", 0)),
			int(info.get("men", 0)),
			int(info.get("oaths_broken", 0)),
			int(info.get("oaths_kept", 0)),
			str(bool(info.get("out", false))),
			str(bool(info.get("ready", false))),
			model,
		])
	var sig := ";".join(sig_parts)
	if not force and sig == _lord_card_signature:
		return
	_lord_card_signature = sig

	if _lord_cards.size() != _lord_order.size():
		_clear_children(_lords_row)
		_lord_cards.clear()
		for i in _lord_order.size():
			var lname := _lord_order[i]
			var card := _build_lord_card(lname, lord_color(i))
			_lords_row.add_child(card.root)
			_lord_cards[lname] = card

	var phase := str(_data.get("phase", "council")).to_lower()
	for i in _lord_order.size():
		var lname := _lord_order[i]
		var card: Dictionary = _lord_cards[lname]
		var info: Dictionary = _get_dict(lords_dict, lname)
		var places_n := int(info.get("places", 0))
		var men_n := int(info.get("men", 0))
		var broken := int(info.get("oaths_broken", 0))
		var kept := int(info.get("oaths_kept", 0))
		var is_out := bool(info.get("out", false))
		var is_ready := bool(info.get("ready", false))
		var raw_model := str(led_dict.get(lname, "")).strip_edges()
		var led_text := raw_model if raw_model != "" else "Computer lord"

		var name_lbl: Label = card.name_lbl
		var led_lbl: Label = card.led_lbl
		var stat_lbl: Label = card.stat_lbl
		var status_lbl: Label = card.status_lbl
		var oath_badge: Control = card.oath_badge
		var oath_lbl: Label = card.oath_lbl
		var kept_badge: Control = card.kept_badge
		var kept_lbl: Label = card.kept_lbl
		var goal_fill: ColorRect = card.goal_fill
		var root_panel: PanelContainer = card.root

		name_lbl.text = lname
		led_lbl.text = led_text
		stat_lbl.text = "%d/%d · %d men" % [places_n, win_goal, men_n]
		goal_fill.anchor_right = clampf(float(places_n) / float(win_goal), 0.0, 1.0)
		goal_fill.color = BRASS_BRIGHT if places_n >= win_goal - 1 and not is_out else lord_color(i)

		if is_out:
			status_lbl.text = "OUT"
			status_lbl.add_theme_color_override("font_color", Color(0.55, 0.25, 0.22))
			root_panel.modulate.a = 0.62
		elif phase == "council" and is_ready:
			status_lbl.text = "READY"
			status_lbl.add_theme_color_override("font_color", Color(0.18, 0.48, 0.26))
			root_panel.modulate.a = 1.0
		else:
			status_lbl.text = ""
			root_panel.modulate.a = 1.0

		if kept > 0:
			kept_badge.visible = true
			kept_lbl.text = "✓ %d" % kept
		else:
			kept_badge.visible = false

		if broken > 0:
			oath_badge.visible = true
			oath_lbl.text = "✕ %d" % broken
		else:
			oath_badge.visible = false


# ---------------------------------------------------------------------------
# UI Construction
# ---------------------------------------------------------------------------

func _init_fonts() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray([
		"Cinzel", "EB Garamond", "Palatino", "Georgia",
		"Liberation Serif", "DejaVu Serif", "serif",
	])
	serif.font_weight = 700
	serif.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_title_font = serif

	var italic := SystemFont.new()
	italic.font_names = PackedStringArray([
		"EB Garamond", "Palatino", "Georgia",
		"Liberation Serif", "DejaVu Serif", "serif",
	])
	italic.font_italic = true
	italic.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_italic_font = italic

	var sans := SystemFont.new()
	sans.font_names = PackedStringArray([
		"Inter", "Liberation Sans", "Noto Sans", "DejaVu Sans", "sans-serif",
	])
	sans.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_body_font = sans


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_backdrop = _BackdropCanvas.new(_parch_tex)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_backdrop)

	# Header bar
	_header_panel = PanelContainer.new()
	_header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_panel.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.95, 0.90, 0.80, 0.82), Color(0.42, 0.30, 0.17, 0.70), 1, 3, 16, 6))
	_root.add_child(_header_panel)

	var hrow := HBoxContainer.new()
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 16)
	_header_panel.add_child(hrow)

	var left_meta := HBoxContainer.new()
	left_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_meta.add_theme_constant_override("separation", 8)
	hrow.add_child(left_meta)

	var realm_tag := _mk_label("TOWERS  ·  CAMPAIGN", 11, INK_SOFT, _body_font, HORIZONTAL_ALIGNMENT_LEFT)
	realm_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_meta.add_child(realm_tag)

	_length_row = HBoxContainer.new()
	_length_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_length_row.add_theme_constant_override("separation", 4)
	_length_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_short_btn = _mk_length_btn("Short (5s)", "short")
	_long_btn = _mk_length_btn("Long (10s)", "long")
	_length_row.add_child(_short_btn)
	_length_row.add_child(_long_btn)
	left_meta.add_child(_length_row)

	_winner_banner = PanelContainer.new()
	_winner_banner.visible = false
	_winner_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_winner_banner.add_theme_stylebox_override("panel", _pill_style(Color(0.89, 0.80, 0.58, 0.92), BRASS, 10, 3))
	left_meta.add_child(_winner_banner)
	var wbox := HBoxContainer.new()
	wbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wbox.add_theme_constant_override("separation", 6)
	_winner_banner.add_child(wbox)
	_winner_dot = ColorRect.new()
	_winner_dot.custom_minimum_size = Vector2(9, 9)
	_winner_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wbox.add_child(_winner_dot)
	_winner_label = _mk_label("", 12, INK, _title_font, HORIZONTAL_ALIGNMENT_LEFT)
	wbox.add_child(_winner_label)

	var title_col := VBoxContainer.new()
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	title_col.add_theme_constant_override("separation", 0)
	hrow.add_child(title_col)

	_when_label = _mk_label("The Realm", 22, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	title_col.add_child(_when_label)
	_season_label = _mk_label("Season 1 of 10", 11, INK_SOFT, _body_font, HORIZONTAL_ALIGNMENT_CENTER)
	title_col.add_child(_season_label)

	var right_meta := HBoxContainer.new()
	right_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_meta.alignment = BoxContainer.ALIGNMENT_END
	right_meta.add_theme_constant_override("separation", 8)
	hrow.add_child(right_meta)

	_phase_badge = PanelContainer.new()
	_phase_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_phase_label = _mk_label("COUNCIL", 11, PARCH_LIGHT, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	_phase_badge.add_child(_phase_label)
	right_meta.add_child(_phase_badge)

	_timer_badge = PanelContainer.new()
	_timer_badge.visible = false
	_timer_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer_label = _mk_label("60s", 13, PARCH_LIGHT, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	_timer_badge.add_child(_timer_label)
	right_meta.add_child(_timer_badge)

	# Main interactive-free hand-drawn map canvas
	_map_canvas = _MapCanvas.new(_title_font, _body_font, _italic_font)
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_map_canvas)

	# Right chronicle side-scroll
	_chronicle_panel = PanelContainer.new()
	_chronicle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chronicle_panel.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.92, 0.86, 0.72, 0.90), Color(0.38, 0.27, 0.16, 0.85), 2, 4, 12, 10))
	_root.add_child(_chronicle_panel)

	var c_col := VBoxContainer.new()
	c_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_col.add_theme_constant_override("separation", 6)
	_chronicle_panel.add_child(c_col)

	var c_head := _mk_label("CHRONICLE", 14, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	c_col.add_child(c_head)

	var c_rule := ColorRect.new()
	c_rule.color = Color(0.38, 0.27, 0.16, 0.55)
	c_rule.custom_minimum_size = Vector2(0, 1)
	c_col.add_child(c_rule)

	_chronicle_scroll = ScrollContainer.new()
	_chronicle_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chronicle_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_chronicle_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_chronicle_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_col.add_child(_chronicle_scroll)

	_chronicle_list = VBoxContainer.new()
	_chronicle_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chronicle_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chronicle_list.add_theme_constant_override("separation", 5)
	_chronicle_scroll.add_child(_chronicle_list)

	_companies_box = VBoxContainer.new()
	_companies_box.visible = false
	_companies_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_companies_box.add_theme_constant_override("separation", 4)
	c_col.add_child(_companies_box)
	var co_rule := ColorRect.new()
	co_rule.color = Color(0.38, 0.27, 0.16, 0.45)
	co_rule.custom_minimum_size = Vector2(0, 1)
	_companies_box.add_child(co_rule)
	_companies_box.add_child(_mk_label("COMPANIES", 11, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER))
	_companies_list = VBoxContainer.new()
	_companies_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_companies_list.add_theme_constant_override("separation", 3)
	_companies_box.add_child(_companies_list)

	# Bottom lord legend strip
	_lords_row = HBoxContainer.new()
	_lords_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lords_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_lords_row.add_theme_constant_override("separation", 10)
	_root.add_child(_lords_row)

	# Dramatic wax-sealed letter overlay
	_build_letter_overlay()

	# End-of-war story epilogue overlay
	_build_story_overlay()

	# Pre-battle Command / Watch prompt overlay
	_build_battle_prompt()

	# Human lord council bar & modal drawer
	_build_human_council()
	_map_canvas.place_clicked.connect(_on_map_place_clicked)


func _mk_length_btn(label: String, len_name: String) -> Button:
	var b := Button.new()
	b.text = label
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", _body_font)
	b.add_theme_font_size_override("font_size", 10)
	b.add_theme_color_override("font_color", INK_MID)
	b.add_theme_stylebox_override("normal", _pill_style(Color(0.82, 0.75, 0.62, 0.8), BRASS, 8, 3))
	b.add_theme_stylebox_override("hover", _pill_style(BRASS, BRASS_BRIGHT, 8, 3))
	b.add_theme_stylebox_override("pressed", _pill_style(BRASS.darkened(0.18), BRASS_BRIGHT, 8, 3))
	b.pressed.connect(func() -> void: length_picked.emit(len_name))
	return b


func _build_battle_prompt() -> void:
	_battle_panel = PanelContainer.new()
	_battle_panel.visible = false
	_battle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_battle_panel.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.96, 0.91, 0.80, 0.98), Color(0.32, 0.22, 0.12, 0.95), 2, 6, 22, 16))
	_root.add_child(_battle_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_battle_panel.add_child(col)

	_battle_eyebrow_lbl = _mk_label("BATTLE", 10, BRASS.darkened(0.15), _body_font, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_battle_eyebrow_lbl)

	_battle_title_lbl = _mk_label("", 24, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_battle_title_lbl)

	_battle_match_lbl = _mk_label("", 15, INK_MID, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(_battle_match_lbl)

	_battle_stakes_lbl = _mk_label("", 12, Color(0.55, 0.22, 0.14), _italic_font, HORIZONTAL_ALIGNMENT_CENTER)
	_battle_stakes_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_battle_stakes_lbl.visible = false
	col.add_child(_battle_stakes_lbl)

	_battle_rematch_box = PanelContainer.new()
	_battle_rematch_box.visible = false
	_battle_rematch_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battle_rematch_box.add_theme_stylebox_override("panel", _pill_style(Color(0.89, 0.83, 0.69, 0.92), Color(0.38, 0.48, 0.22, 0.85), 12, 8))
	col.add_child(_battle_rematch_box)

	var rcol := VBoxContainer.new()
	rcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rcol.add_theme_constant_override("separation", 4)
	_battle_rematch_box.add_child(rcol)
	rcol.add_child(_mk_label("SPARED MEN RETURN", 10, Color(0.28, 0.38, 0.16), _title_font, HORIZONTAL_ALIGNMENT_LEFT))
	_battle_rematch_lbl = _mk_label("", 13, INK, _body_font, HORIZONTAL_ALIGNMENT_LEFT)
	_battle_rematch_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(_battle_rematch_lbl)
	_battle_letter_lbl = _mk_label("", 12, INK_MID, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
	_battle_letter_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rcol.add_child(_battle_letter_lbl)

	_battle_btn_row = HBoxContainer.new()
	_battle_btn_row.add_theme_constant_override("separation", 8)
	col.add_child(_battle_btn_row)

	var hint := _mk_label("Command gives you hand controls for this battle only; Watch lets the generals fight.", 11, INK_SOFT, _italic_font, HORIZONTAL_ALIGNMENT_CENTER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)


func _build_lord_card(lname: String, color: Color) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.95, 0.90, 0.79, 0.92), Color(0.38, 0.27, 0.16, 0.78), 1, 4, 0, 0))

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 0)
	panel.add_child(row)

	var ribbon := ColorRect.new()
	ribbon.color = color
	ribbon.custom_minimum_size = Vector2(8, 0)
	ribbon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(ribbon)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	row.add_child(pad)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	pad.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 6)
	col.add_child(top)

	var name_lbl := _mk_label(lname, 16, INK, _title_font, HORIZONTAL_ALIGNMENT_LEFT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_lbl)

	var kept_badge := PanelContainer.new()
	kept_badge.visible = false
	kept_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kept_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kept_badge.add_theme_stylebox_override("panel", _pill_style(Color(0.18, 0.44, 0.27), Color(0.84, 0.72, 0.36), 6, 1))
	var kept_lbl := _mk_label("✓ 1", 10, PARCH_LIGHT, _body_font, HORIZONTAL_ALIGNMENT_CENTER)
	kept_badge.add_child(kept_lbl)
	top.add_child(kept_badge)

	var oath_badge := PanelContainer.new()
	oath_badge.visible = false
	oath_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oath_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	oath_badge.add_theme_stylebox_override("panel", _pill_style(Color(0.60, 0.12, 0.11), Color(0.86, 0.45, 0.35), 6, 1))
	var oath_lbl := _mk_label("✕ 1", 10, PARCH_LIGHT, _body_font, HORIZONTAL_ALIGNMENT_CENTER)
	oath_badge.add_child(oath_lbl)
	top.add_child(oath_badge)

	var status_lbl := _mk_label("", 10, Color(0.18, 0.48, 0.26), _body_font, HORIZONTAL_ALIGNMENT_RIGHT)
	status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(status_lbl)

	var bot := HBoxContainer.new()
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.add_theme_constant_override("separation", 6)
	col.add_child(bot)

	var led_lbl := _mk_label("Computer lord", 11, INK_SOFT, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
	led_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	led_lbl.clip_text = true
	led_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bot.add_child(led_lbl)

	var stat_lbl := _mk_label("0/6 · 0 men", 12, INK_MID, _body_font, HORIZONTAL_ALIGNMENT_RIGHT)
	bot.add_child(stat_lbl)

	var goal_track := ColorRect.new()
	goal_track.color = Color(0.38, 0.27, 0.16, 0.18)
	goal_track.custom_minimum_size = Vector2(0, 4)
	goal_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(goal_track)

	var goal_fill := ColorRect.new()
	goal_fill.color = color
	goal_fill.anchor_left = 0.0
	goal_fill.anchor_right = 0.0
	goal_fill.anchor_top = 0.0
	goal_fill.anchor_bottom = 1.0
	goal_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_track.add_child(goal_fill)

	return {
		"root": panel,
		"name_lbl": name_lbl,
		"led_lbl": led_lbl,
		"stat_lbl": stat_lbl,
		"status_lbl": status_lbl,
		"oath_badge": oath_badge,
		"oath_lbl": oath_lbl,
		"kept_badge": kept_badge,
		"kept_lbl": kept_lbl,
		"goal_fill": goal_fill,
	}


func _build_letter_overlay() -> void:
	_letter_layer = Control.new()
	_letter_layer.visible = false
	_letter_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_letter_layer)

	_letter_card = _LetterCard.new(_parch_tex)
	_letter_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_layer.add_child(_letter_card)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 18)
	_letter_card.add_child(margin)

	_letter_content = VBoxContainer.new()
	_letter_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_content.add_theme_constant_override("separation", 10)
	margin.add_child(_letter_content)

	# Eyebrow row
	var eyebrow_row := HBoxContainer.new()
	eyebrow_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eyebrow_row.add_theme_constant_override("separation", 8)
	_letter_content.add_child(eyebrow_row)

	_letter_queue_lbl = _mk_label("SEALED LETTER", 10, INK_SOFT, _body_font, HORIZONTAL_ALIGNMENT_LEFT)
	_letter_queue_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eyebrow_row.add_child(_letter_queue_lbl)

	_letter_season_lbl = _mk_label("", 10, INK_SOFT, _body_font, HORIZONTAL_ALIGNMENT_RIGHT)
	eyebrow_row.add_child(_letter_season_lbl)

	# Sender -> Recipient line
	var addr_row := HBoxContainer.new()
	addr_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	addr_row.add_theme_constant_override("separation", 8)
	_letter_content.add_child(addr_row)

	_letter_pip = ColorRect.new()
	_letter_pip.custom_minimum_size = Vector2(10, 22)
	_letter_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	addr_row.add_child(_letter_pip)

	_letter_from_lbl = _mk_label("", 20, INK, _title_font, HORIZONTAL_ALIGNMENT_LEFT)
	addr_row.add_child(_letter_from_lbl)

	var arrow_lbl := _mk_label("→", 18, BRASS, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	addr_row.add_child(arrow_lbl)

	_letter_to_lbl = _mk_label("", 18, INK_MID, _title_font, HORIZONTAL_ALIGNMENT_LEFT)
	_letter_to_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_letter_to_lbl.clip_text = true
	_letter_to_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	addr_row.add_child(_letter_to_lbl)

	var div := ColorRect.new()
	div.color = Color(0.42, 0.29, 0.16, 0.45)
	div.custom_minimum_size = Vector2(0, 1)
	_letter_content.add_child(div)

	# Quote body (plain Label.text, never BBCode)
	_letter_body_lbl = _mk_label("", 21, INK, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
	_letter_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_letter_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_letter_body_lbl.add_theme_constant_override("line_spacing", 4)
	_letter_content.add_child(_letter_body_lbl)

	# Reading timer bar
	var track := ColorRect.new()
	track.color = Color(0.42, 0.30, 0.18, 0.20)
	track.custom_minimum_size = Vector2(0, 3)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_letter_content.add_child(track)

	_letter_progress = ColorRect.new()
	_letter_progress.color = WAX_RED
	_letter_progress.anchor_left = 0.0
	_letter_progress.anchor_right = 1.0
	_letter_progress.anchor_top = 0.0
	_letter_progress.anchor_bottom = 1.0
	track.add_child(_letter_progress)

	# Wax seal centered over the folded letter during crack animation
	_letter_seal = _WaxSealWidget.new(_title_font)
	_letter_seal.custom_minimum_size = Vector2(96, 96)
	_letter_seal.size = Vector2(96, 96)
	_letter_seal.pivot_offset = Vector2(48, 48)
	_letter_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_layer.add_child(_letter_seal)


func _make_chronicle_sep() -> Control:
	var c := ColorRect.new()
	c.color = Color(0.45, 0.33, 0.20, 0.30)
	c.custom_minimum_size = Vector2(0, 1)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func _kind_color(kind: String) -> Color:
	match kind:
		"pledge":
			return Color(0.68, 0.48, 0.14)
		"pledge_kept":
			return Color(0.16, 0.46, 0.26)
		"pledge_broken", "oath_break":
			return Color(0.64, 0.13, 0.12)
		"mercy":
			return Color(0.38, 0.48, 0.22)
		"battle":
			return Color(0.56, 0.18, 0.14)
		"order":
			return Color(0.20, 0.30, 0.52)
		"capture":
			return Color(0.42, 0.28, 0.14)
		_:
			return Color(0.55, 0.39, 0.20)


func _make_chronicle_row(season: int, words: String, kind: String = "note", link_note: String = "") -> Control:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)

	var bar := ColorRect.new()
	bar.color = _kind_color(kind)
	bar.custom_minimum_size = Vector2(3, 0)
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)

	var tag := _mk_label("S%d" % season, 10, _kind_color(kind), _title_font, HORIZONTAL_ALIGNMENT_RIGHT)
	tag.custom_minimum_size = Vector2(20, 0)
	tag.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	h.add_child(tag)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 1)
	h.add_child(col)

	var lbl := _mk_label(words, 12, INK, _body_font, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_constant_override("line_spacing", 2)
	col.add_child(lbl)

	if link_note != "":
		var l_lbl := _mk_label(link_note, 10, INK_SOFT, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
		l_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l_lbl)
	return h


func _build_story_overlay() -> void:
	_story_panel = PanelContainer.new()
	_story_panel.visible = false
	_story_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_story_panel.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.96, 0.91, 0.80, 0.99), Color(0.32, 0.22, 0.12, 0.95), 2, 6, 22, 16))
	_root.add_child(_story_panel)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	_story_panel.add_child(col)

	var eyebrow := _mk_label("THE WAR IS OVER", 10, BRASS.darkened(0.15), _body_font, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(eyebrow)

	var title := _mk_label("STORY OF THE WAR", 24, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(title)

	var rule := ColorRect.new()
	rule.color = BRASS
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule)

	_story_headline_lbl = _mk_label("", 15, INK_MID, _italic_font, HORIZONTAL_ALIGNMENT_CENTER)
	_story_headline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_story_headline_lbl)

	_story_note_box = PanelContainer.new()
	_story_note_box.visible = false
	_story_note_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_note_box.add_theme_stylebox_override("panel", _pill_style(Color(0.86, 0.79, 0.64, 0.85), Color(0.55, 0.43, 0.28, 0.7), 12, 6))
	col.add_child(_story_note_box)
	_story_note_lbl = _mk_label("", 12, INK_MID, _italic_font, HORIZONTAL_ALIGNMENT_CENTER)
	_story_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_note_box.add_child(_story_note_lbl)

	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 8)
	col.add_child(rows)

	var tb_row := _make_story_entry("TURNING BATTLE", Color(0.56, 0.18, 0.14))
	_story_turn_lbl = tb_row.lbl
	rows.add_child(tb_row.root)

	var p_row := _make_story_entry("PROMISE", Color(0.68, 0.48, 0.14))
	_story_promise_bar = p_row.bar
	_story_promise_lbl = p_row.lbl
	rows.add_child(p_row.root)

	var o_row := _make_story_entry("ORDER", Color(0.20, 0.30, 0.52))
	_story_order_lbl = o_row.lbl
	rows.add_child(o_row.root)

	var m_row := _make_story_entry("MERCY", Color(0.32, 0.46, 0.22))
	_story_mercy_lbl = m_row.lbl
	rows.add_child(m_row.root)

	var t_rule := ColorRect.new()
	t_rule.color = Color(0.42, 0.30, 0.18, 0.35)
	t_rule.custom_minimum_size = Vector2(0, 1)
	t_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(t_rule)

	var t_head := _mk_label("LINKED TIMELINE", 10, INK_SOFT, _body_font, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(t_head)

	_story_timeline_row = HBoxContainer.new()
	_story_timeline_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_timeline_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_story_timeline_row.add_theme_constant_override("separation", 6)
	col.add_child(_story_timeline_row)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 10)
	col.add_child(act_row)
	_story_again_btn = _mk_hc_btn("Again with the same lords", Color(0.60, 0.18, 0.14), func() -> void:
		var wl := _get_array(_data, "who_list")
		var sz := str(_data.get("size", "medium"))
		again_wanted.emit(wl, sz))
	_story_again_btn.custom_minimum_size = Vector2(210, 34)
	act_row.add_child(_story_again_btn)
	_story_menu_btn = _mk_hc_btn("Main menu", INK_MID, func() -> void: leave_wanted.emit())
	_story_menu_btn.custom_minimum_size = Vector2(120, 34)
	act_row.add_child(_story_menu_btn)


func _make_story_entry(heading: String, bar_col: Color) -> Dictionary:
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", _pill_style(Color(0.92, 0.86, 0.72, 0.72), Color(0.50, 0.38, 0.24, 0.35), 0, 0))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	box.add_child(h)
	var bar := ColorRect.new()
	bar.color = bar_col
	bar.custom_minimum_size = Vector2(5, 0)
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 7)
	pad.add_theme_constant_override("margin_bottom", 7)
	h.add_child(pad)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	pad.add_child(v)
	var head := _mk_label(heading, 10, bar_col.darkened(0.15), _title_font, HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(head)
	var lbl := _mk_label("", 13, INK, _body_font, HORIZONTAL_ALIGNMENT_LEFT)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl)
	return {"root": box, "bar": bar, "lbl": lbl}


func _build_human_council() -> void:
	_hc_panel = PanelContainer.new()
	_hc_panel.visible = false
	_hc_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_hc_panel.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.95, 0.90, 0.79, 0.96), BRASS, 2, 5, 12, 7))
	_root.add_child(_hc_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_hc_panel.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)

	_hc_title_lbl = _mk_label("YOUR COUNCIL", 12, INK, _title_font, HORIZONTAL_ALIGNMENT_LEFT)
	_hc_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_hc_title_lbl)

	_hc_status_lbl = _mk_label("Click one of your places, then a neighbour.", 11, INK_MID, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
	_hc_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hc_status_lbl.clip_text = true
	_hc_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hc_status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_hc_status_lbl)

	_hc_muster_lbl = _mk_label("Raise:", 11, INK_SOFT, _body_font, HORIZONTAL_ALIGNMENT_RIGHT)
	_hc_muster_lbl.visible = false
	top.add_child(_hc_muster_lbl)

	_hc_muster_opt = OptionButton.new()
	_hc_muster_opt.visible = false
	_hc_muster_opt.focus_mode = Control.FOCUS_NONE
	_hc_muster_opt.custom_minimum_size = Vector2(108, 26)
	_hc_muster_opt.item_selected.connect(_on_hc_muster_picked)
	top.add_child(_hc_muster_opt)

	_hc_undo_btn = _mk_hc_btn("Undo", INK_SOFT, _on_hc_undo)
	_hc_undo_btn.visible = false
	top.add_child(_hc_undo_btn)

	top.add_child(_mk_hc_btn("Letter", Color(0.32, 0.25, 0.17), func() -> void: _open_hc_dialog("letter")))
	top.add_child(_mk_hc_btn("Pact", Color(0.24, 0.40, 0.30), func() -> void: _open_hc_dialog("pact")))
	_hc_end_btn = _mk_hc_btn("End season", Color(0.62, 0.20, 0.14), _on_hc_end_season)
	top.add_child(_hc_end_btn)

	_hc_move_row = HBoxContainer.new()
	_hc_move_row.visible = false
	_hc_move_row.add_theme_constant_override("separation", 6)
	col.add_child(_hc_move_row)

	_hc_move_lbl = _mk_label("", 12, INK, _body_font, HORIZONTAL_ALIGNMENT_LEFT)
	_hc_move_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hc_move_row.add_child(_hc_move_lbl)
	_hc_move_row.add_child(_mk_hc_btn("-", INK_MID, func() -> void: _hc_step_send(-5)))
	_hc_count_lbl = _mk_label("0", 12, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
	_hc_count_lbl.custom_minimum_size = Vector2(36, 0)
	_hc_move_row.add_child(_hc_count_lbl)
	_hc_move_row.add_child(_mk_hc_btn("+", INK_MID, func() -> void: _hc_step_send(5)))
	_hc_move_row.add_child(_mk_hc_btn("Half", Color(0.38, 0.30, 0.20), func() -> void: _hc_set_half()))
	_hc_move_row.add_child(_mk_hc_btn("All", Color(0.38, 0.30, 0.20), func() -> void: _hc_set_all()))
	_hc_move_row.add_child(_mk_hc_btn("Add move", Color(0.18, 0.44, 0.26), _on_hc_add_move))
	_hc_move_row.add_child(_mk_hc_btn("Cancel", INK_SOFT, func() -> void:
		_hc_sel_to = ""
		_hc_move_row.visible = false
		_sync_hc_highlights()))

	_hc_dialog = PanelContainer.new()
	_hc_dialog.visible = false
	_hc_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_hc_dialog.add_theme_stylebox_override("panel", _parch_panel_style(Color(0.96, 0.91, 0.80, 0.98), Color(0.32, 0.22, 0.12, 0.95), 2, 6, 18, 14))
	_root.add_child(_hc_dialog)
	_hc_dialog_box = VBoxContainer.new()
	_hc_dialog_box.add_theme_constant_override("separation", 8)
	_hc_dialog.add_child(_hc_dialog_box)


func _mk_hc_btn(label: String, tint: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.custom_minimum_size = Vector2(0, 26)
	b.add_theme_font_override("font", _title_font)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", PARCH_LIGHT)
	b.add_theme_color_override("font_hover_color", PARCH_LIGHT)
	b.add_theme_stylebox_override("normal", _pill_style(tint, BRASS_BRIGHT, 9, 4))
	b.add_theme_stylebox_override("hover", _pill_style(tint.lightened(0.14), BRASS_BRIGHT, 9, 4))
	b.add_theme_stylebox_override("pressed", _pill_style(tint.darkened(0.14), BRASS_BRIGHT, 9, 4))
	b.pressed.connect(cb)
	return b


func _hc_human_view() -> Dictionary:
	var hv := _get_dict(_data, "human_view")
	return _get_dict(hv, _hc_lord)


func _hc_left_men(place: String) -> Dictionary:
	var hv := _hc_human_view()
	var pl := _get_dict(_get_dict(hv, "places"), place)
	var base := _get_dict(pl, "men").duplicate()
	for mv in _hc_staged_moves:
		if str(mv.get("from", "")) == place:
			var mm: Dictionary = mv.get("men", {})
			for k in mm.keys():
				base[k] = maxi(0, int(base.get(k, 0)) - int(mm[k]))
	var clean := {}
	for k in base.keys():
		if int(base[k]) > 0:
			clean[str(k)] = int(base[k])
	return clean


func _hc_pick_men(avail: Dictionary, want: int) -> Dictionary:
	var total := _sum_men(avail)
	if want >= total:
		return avail.duplicate()
	var picked := {}
	var left := maxi(1, want)
	var keys := avail.keys()
	keys.sort()
	for k in keys:
		if left <= 0:
			break
		var take := mini(int(avail[k]), left)
		if take > 0:
			picked[str(k)] = take
			left -= take
	return picked


func _update_human_council() -> void:
	if _hc_panel == null:
		return
	var stage := str(_data.get("stage", "")).to_lower()
	var phase := str(_data.get("phase", "")).to_lower()
	var waiting := _get_array(_data, "waiting_human")
	var season := int(_data.get("season", 1))
	if stage != "council" or phase != "council" or waiting.is_empty():
		_hc_panel.visible = false
		_hc_dialog.visible = false
		_hc_dialog_kind = ""
		_hc_move_row.visible = false
		_map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_canvas.set_selection("", "", [], [])
		return

	var next_lord := str(waiting[0])
	if next_lord != _hc_lord or season != _hc_season:
		_hc_lord = next_lord
		_hc_season = season
		_hc_sel_from = ""
		_hc_sel_to = ""
		_hc_staged_moves.clear()
		_hc_muster.clear()
		_hc_last_error = ""
		_hc_busy = false
		_hc_dialog.visible = false
		_hc_dialog_kind = ""
		var hv := _hc_human_view()
		var hplaces := _get_dict(hv, "places")
		for pname in hplaces.keys():
			var pd := _get_dict(hplaces, str(pname))
			if str(pd.get("lord", "")) == _hc_lord:
				var raises := _get_array(pd, "raises")
				if not raises.is_empty():
					_hc_muster[str(pname)] = str(raises[0])

	_hc_panel.visible = true
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_hc_title_lbl.text = "%s · S%d" % [_hc_lord, season]
	_hc_title_lbl.add_theme_color_override("font_color", _color_for_lord(_hc_lord).darkened(0.18))
	_hc_undo_btn.visible = not _hc_staged_moves.is_empty()
	_hc_end_btn.disabled = _hc_busy

	var hv_now := _hc_human_view()
	var offers := _get_array(hv_now, "pact_offers_to_you")
	if _hc_last_error != "":
		_hc_status_lbl.text = _hc_last_error
	elif _hc_sel_from != "" and _hc_sel_to == "":
		var left_n := _sum_men(_hc_left_men(_hc_sel_from))
		_hc_status_lbl.text = "%s (%d ready) — click a neighbour road to march, or pick another place." % [_hc_sel_from, left_n]
	elif not _hc_staged_moves.is_empty():
		var parts: Array[String] = []
		for mv in _hc_staged_moves:
			parts.append("%s→%s (%d)" % [str(mv.from), str(mv.to), int(mv.count)])
		_hc_status_lbl.text = "Moves: " + ", ".join(parts)
	elif not offers.is_empty():
		_hc_status_lbl.text = "Pact offer from %s — open Pact to answer, or click a place to march." % str(offers[0])
	else:
		_hc_status_lbl.text = "Click one of your places to march or raise troops. Defaults hold ground."

	_refresh_hc_muster_ui()
	_sync_hc_highlights()
	_update_hc_geometry()


func _refresh_hc_muster_ui() -> void:
	var hv := _hc_human_view()
	var pd := _get_dict(_get_dict(hv, "places"), _hc_sel_from)
	if _hc_sel_from == "" or str(pd.get("lord", "")) != _hc_lord:
		_hc_muster_lbl.visible = false
		_hc_muster_opt.visible = false
		return
	var raises := _get_array(pd, "raises")
	if raises.is_empty():
		_hc_muster_lbl.visible = false
		_hc_muster_opt.visible = false
		return
	_hc_muster_lbl.visible = true
	_hc_muster_opt.visible = true
	_hc_muster_opt.clear()
	var cur := str(_hc_muster.get(_hc_sel_from, str(raises[0])))
	var sel_idx := 0
	for i in raises.size():
		var kind := str(raises[i])
		_hc_muster_opt.add_item(kind.replace("_", " ").capitalize())
		_hc_muster_opt.set_item_metadata(i, kind)
		if kind == cur:
			sel_idx = i
	_hc_muster_opt.select(sel_idx)


func _on_hc_muster_picked(idx: int) -> void:
	if _hc_sel_from == "":
		return
	var kind := str(_hc_muster_opt.get_item_metadata(idx))
	_hc_muster[_hc_sel_from] = kind


func _sync_hc_highlights() -> void:
	var nbrs: Array = []
	if _hc_sel_from != "":
		var pd := _get_dict(_get_dict(_hc_human_view(), "places"), _hc_sel_from)
		nbrs = _get_array(pd, "roads_to")
	_map_canvas.set_selection(_hc_sel_from, _hc_sel_to, nbrs, _hc_staged_moves)


func _on_map_place_clicked(pname: String) -> void:
	if _hc_panel == null or not _hc_panel.visible or _hc_dialog.visible or _hc_busy:
		return
	_hc_last_error = ""
	var hv := _hc_human_view()
	var pd := _get_dict(_get_dict(hv, "places"), pname)
	var is_mine := str(pd.get("lord", "")) == _hc_lord
	if _hc_sel_from != "":
		var nbrs := _get_array(_get_dict(_get_dict(hv, "places"), _hc_sel_from), "roads_to")
		if pname != _hc_sel_from and nbrs.has(pname):
			var avail_n := _sum_men(_hc_left_men(_hc_sel_from))
			if avail_n <= 0:
				_hc_last_error = "No men left in %s to send." % _hc_sel_from
				_update_human_council()
				return
			_hc_sel_to = pname
			_hc_send_n = avail_n
			_hc_move_lbl.text = "%s → %s (%d available):" % [_hc_sel_from, _hc_sel_to, avail_n]
			_hc_count_lbl.text = str(_hc_send_n)
			_hc_move_row.visible = true
			_sync_hc_highlights()
			_update_hc_geometry()
			return
	if is_mine:
		_hc_sel_from = pname
		_hc_sel_to = ""
		_hc_move_row.visible = false
	else:
		_hc_sel_from = ""
		_hc_sel_to = ""
		_hc_move_row.visible = false
	_update_human_council()


func _hc_step_send(delta: int) -> void:
	var avail_n := _sum_men(_hc_left_men(_hc_sel_from))
	_hc_send_n = clampi(_hc_send_n + delta, 1, maxi(1, avail_n))
	_hc_count_lbl.text = str(_hc_send_n)


func _hc_set_half() -> void:
	var avail_n := _sum_men(_hc_left_men(_hc_sel_from))
	_hc_send_n = clampi(int(ceil(float(avail_n) * 0.5)), 1, maxi(1, avail_n))
	_hc_count_lbl.text = str(_hc_send_n)


func _hc_set_all() -> void:
	var avail_n := _sum_men(_hc_left_men(_hc_sel_from))
	_hc_send_n = maxi(1, avail_n)
	_hc_count_lbl.text = str(_hc_send_n)


func _on_hc_add_move() -> void:
	var avail := _hc_left_men(_hc_sel_from)
	var total := _sum_men(avail)
	if total <= 0:
		return
	var send_all := _hc_send_n >= total
	var men_pick := _hc_pick_men(avail, _hc_send_n)
	var cnt := _sum_men(men_pick)
	if cnt <= 0:
		return
	_hc_staged_moves.append({"from": _hc_sel_from, "to": _hc_sel_to, "count": cnt, "all": send_all, "men": men_pick})
	_hc_sel_to = ""
	_hc_move_row.visible = false
	_update_human_council()


func _on_hc_undo() -> void:
	if not _hc_staged_moves.is_empty():
		_hc_staged_moves.pop_back()
		_hc_last_error = ""
		_update_human_council()


func _on_hc_end_season() -> void:
	if _hc_busy or _hc_lord == "":
		return
	_hc_busy = true
	_hc_last_error = ""
	_hc_end_btn.disabled = true
	var moves_wire: Array = []
	for mv in _hc_staged_moves:
		var item := {"from": str(mv.from), "to": str(mv.to)}
		if not bool(mv.all):
			item["men"] = mv.men
		moves_wire.append(item)
	var payload := {"human_orders": {"lord": _hc_lord, "moves": moves_wire, "muster": _hc_muster}}
	human_action.emit(payload, func(ok: bool, resp: Dictionary) -> void:
		_hc_busy = false
		if not ok:
			_hc_last_error = str(resp.get("error", "Orders rejected."))
		else:
			_hc_staged_moves.clear()
			_hc_sel_from = ""
			_hc_sel_to = ""
			_hc_move_row.visible = false
		_update_human_council())


func _open_hc_dialog(kind: String) -> void:
	if _hc_lord == "" or _hc_busy:
		return
	_hc_dialog_kind = kind
	_hc_dialog.visible = true
	if _letter_layer != null:
		_letter_layer.visible = false
	_clear_children(_hc_dialog_box)

	var lords_d := _get_dict(_data, "lords")
	var alive_others: Array[String] = []
	for n in _lord_order:
		if n != _hc_lord and not bool(_get_dict(lords_d, n).get("out", false)):
			alive_others.append(n)

	if kind == "letter":
		_hc_dialog_box.add_child(_mk_label("SEND A LETTER", 14, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER))
		var to_opt := OptionButton.new()
		to_opt.add_item("All lords (open letter)")
		to_opt.set_item_metadata(0, "all")
		for i in alive_others.size():
			to_opt.add_item(alive_others[i])
			to_opt.set_item_metadata(i + 1, alive_others[i])
		_hc_dialog_box.add_child(to_opt)

		var edit := LineEdit.new()
		edit.placeholder_text = "Write up to 240 chars (or PLEDGE: take/hold/spare <Place> by season N)"
		edit.max_length = 240
		edit.custom_minimum_size = Vector2(400, 32)
		_hc_dialog_box.add_child(edit)

		var err_lbl := _mk_label("", 11, WAX_RED, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hc_dialog_box.add_child(err_lbl)

		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 8)
		_hc_dialog_box.add_child(row)
		row.add_child(_mk_hc_btn("Cancel", INK_SOFT, func() -> void:
			_hc_dialog.visible = false
			_hc_dialog_kind = ""))
		row.add_child(_mk_hc_btn("Send", Color(0.18, 0.44, 0.26), func() -> void:
			var words := edit.text.strip_edges()
			if words == "":
				err_lbl.text = "Write a few words first."
				return
			var to_who := str(to_opt.get_item_metadata(to_opt.selected))
			human_action.emit({"human_letter": {"lord": _hc_lord, "to": to_who, "words": words}}, func(ok: bool, resp: Dictionary) -> void:
				if not ok:
					err_lbl.text = str(resp.get("error", "Could not send letter."))
					return
				_hc_dialog.visible = false
				_hc_dialog_kind = ""
				_hc_last_error = "Letter sent."
				_update_human_council())))
	elif kind == "pact":
		_hc_dialog_box.add_child(_mk_label("OFFER OR ACCEPT A PACT", 14, INK, _title_font, HORIZONTAL_ALIGNMENT_CENTER))
		var hv := _hc_human_view()
		var offers := _get_array(hv, "pact_offers_to_you")
		var note := _mk_label("A pact lasts 3 seasons. Marching on a partner breaks your oath.", 11, INK_SOFT, _italic_font, HORIZONTAL_ALIGNMENT_CENTER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hc_dialog_box.add_child(note)
		var err_lbl := _mk_label("", 11, WAX_RED, _italic_font, HORIZONTAL_ALIGNMENT_LEFT)
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if alive_others.size() < 2:
			_hc_dialog_box.add_child(_mk_label("Only two lords remain; there can be no peace.", 12, INK_MID, _body_font, HORIZONTAL_ALIGNMENT_CENTER))
		else:
			for other in alive_others:
				var is_offer := offers.has(other)
				var btxt := "Accept pact with %s" % other if is_offer else "Offer pact to %s" % other
				var btint := Color(0.18, 0.48, 0.26) if is_offer else Color(0.24, 0.36, 0.52)
				_hc_dialog_box.add_child(_mk_hc_btn(btxt, btint, func() -> void:
					human_action.emit({"human_pact": {"lord": _hc_lord, "to": other}}, func(ok: bool, resp: Dictionary) -> void:
						if not ok:
							err_lbl.text = str(resp.get("error", "Could not offer pact."))
							return
						_hc_dialog.visible = false
						_hc_dialog_kind = ""
						_hc_last_error = str(resp.get("note", "Pact sent."))
						_update_human_council())))
		_hc_dialog_box.add_child(err_lbl)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		_hc_dialog_box.add_child(row)
		row.add_child(_mk_hc_btn("Close", INK_SOFT, func() -> void:
			_hc_dialog.visible = false
			_hc_dialog_kind = ""))
	_update_hc_geometry()


func _update_hc_geometry() -> void:
	if _hc_panel == null:
		return
	var pw := maxf(360.0, _map_rect.size.x - 16.0)
	_hc_panel.custom_minimum_size = Vector2(pw, 0.0)
	_hc_panel.size = Vector2(pw, 0.0)
	var ph := _hc_panel.get_combined_minimum_size().y
	_hc_panel.position = Vector2(_map_rect.position.x + 8.0, _map_rect.end.y - ph - 8.0)
	if _hc_dialog != null and _hc_dialog.visible:
		var dw := clampf(_map_rect.size.x * 0.60, 420.0, 560.0)
		_hc_dialog.custom_minimum_size = Vector2(dw, 0.0)
		var dh := _hc_dialog.get_combined_minimum_size().y
		_hc_dialog.position = Vector2(
			_map_rect.position.x + (_map_rect.size.x - dw) * 0.5,
			_map_rect.position.y + (_map_rect.size.y - dh) * 0.45,
		)


func _update_story() -> void:
	if _story_panel == null:
		return
	var phase := str(_data.get("phase", "")).to_lower()
	var story_val: Variant = _data.get("story", null)
	if phase != "over" or typeof(story_val) != TYPE_DICTIONARY:
		_story_panel.visible = false
		return
	var story: Dictionary = story_val
	var sig := JSON.stringify(story)
	if sig == _story_sig:
		_story_panel.visible = true
		return
	_story_sig = sig
	_story_panel.visible = true

	_story_headline_lbl.text = str(story.get("headline", ""))
	var dramatic := bool(story.get("dramatic", false))
	var note_val: Variant = story.get("note", null)
	if not dramatic and note_val != null and str(note_val) != "":
		_story_note_box.visible = true
		_story_note_lbl.text = str(note_val)
	else:
		_story_note_box.visible = false

	if _story_again_btn != null:
		_story_again_btn.visible = can_rematch
	if _story_menu_btn != null:
		_story_menu_btn.visible = can_rematch
	var tb_val: Variant = story.get("turning_battle", null)
	if _story_turn_lbl != null:
		if typeof(tb_val) == TYPE_DICTIONARY:
			var tbd: Dictionary = tb_val
			var tag := "S%d%s: " % [int(tbd.get("season", 1)), " (skirmish)" if bool(tbd.get("auto", false)) else ""]
			_story_turn_lbl.text = tag + str(tbd.get("words", ""))
		else:
			_story_turn_lbl.text = "No decisive battle was fought."
	var promise_val: Variant = story.get("promise", null)
	if typeof(promise_val) == TYPE_DICTIONARY:
		var pr: Dictionary = promise_val
		var st := str(pr.get("status", "open"))
		_story_promise_bar.color = Color(0.16, 0.46, 0.26) if st == "kept" else (Color(0.64, 0.13, 0.12) if st == "broken" else Color(0.68, 0.48, 0.14))
		_story_promise_lbl.text = str(pr.get("words", ""))
	else:
		_story_promise_bar.color = INK_SOFT
		_story_promise_lbl.text = "No pledge was sworn during this war."

	var order_val: Variant = story.get("order", null)
	if typeof(order_val) == TYPE_DICTIONARY:
		var od: Dictionary = order_val
		var otxt := str(od.get("words", ""))
		var outcome := str(od.get("outcome", "")).strip_edges()
		if outcome != "":
			otxt += " — " + outcome
		_story_order_lbl.text = otxt
	else:
		_story_order_lbl.text = "No battle order stood out."

	var mercy_val: Variant = story.get("mercy", null)
	if typeof(mercy_val) == TYPE_DICTIONARY:
		var md: Dictionary = mercy_val
		var mtxt := str(md.get("words", ""))
		var mltr: Variant = md.get("letter", null)
		if typeof(mltr) == TYPE_DICTIONARY and str((mltr as Dictionary).get("words", "")) != "":
			var ld: Dictionary = mltr
			mtxt += " (Letter from %s, S%d, ruler's own words: “%s”)" % [str(ld.get("from", "")), int(ld.get("season", 1)), str(ld.get("words", ""))]
		_story_mercy_lbl.text = mtxt
	else:
		_story_mercy_lbl.text = "No quarter was granted."

	_clear_children(_story_timeline_row)
	var timeline := _get_array(story, "timeline")
	if timeline.is_empty():
		var empty_lbl := _mk_label("No linked turning points recorded.", 11, INK_SOFT, _italic_font, HORIZONTAL_ALIGNMENT_CENTER)
		_story_timeline_row.add_child(empty_lbl)
	else:
		var shown := mini(timeline.size(), 6)
		for i in shown:
			var item: Variant = timeline[i]
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var d: Dictionary = item
			var k := str(d.get("kind", "note"))
			var s := int(d.get("season", 0))
			var pretty := k.replace("_", " ").capitalize()
			if k == "pledge_kept":
				pretty = "Kept"
			elif k == "pledge_broken":
				pretty = "Broken"
			elif k == "war_end":
				pretty = "End"
			var pill := PanelContainer.new()
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill.add_theme_stylebox_override("panel", _pill_style(_kind_color(k), BRASS_BRIGHT, 8, 3))
			var plbl := _mk_label("S%d %s" % [s, pretty], 10, PARCH_LIGHT, _title_font, HORIZONTAL_ALIGNMENT_CENTER)
			pill.add_child(plbl)
			_story_timeline_row.add_child(pill)
			if i < shown - 1:
				var arr := _mk_label("→", 11, BRASS.darkened(0.1), _title_font, HORIZONTAL_ALIGNMENT_CENTER)
				_story_timeline_row.add_child(arr)
	_update_story_geometry()


func _update_layout() -> void:
	if _root == null:
		return
	var vp := _root.size
	if vp.x < 100.0 or vp.y < 100.0:
		return

	_ui_scale = clampf(vp.y / 720.0, 0.85, 1.6)
	var outer := roundf(18.0 * _ui_scale)
	var gap := roundf(12.0 * _ui_scale)
	var header_h := roundf(60.0 * _ui_scale)
	var lords_h := roundf(68.0 * _ui_scale)
	var chron_w := roundf(clampf(vp.x * 0.215, 250.0, 380.0))

	_header_panel.position = Vector2(outer + 6.0, outer + 4.0)
	_header_panel.size = Vector2(vp.x - (outer + 6.0) * 2.0, header_h)

	var mid_top := _header_panel.position.y + header_h + gap
	var mid_bottom := vp.y - outer - 4.0 - lords_h - gap
	var mid_h := maxf(200.0, mid_bottom - mid_top)

	_chronicle_panel.position = Vector2(vp.x - outer - 6.0 - chron_w, mid_top)
	_chronicle_panel.size = Vector2(chron_w, mid_h)

	var map_x := outer + 6.0
	var map_w := maxf(300.0, _chronicle_panel.position.x - gap - map_x)
	_map_rect = Rect2(map_x, mid_top, map_w, mid_h)
	_map_canvas.position = _map_rect.position
	_map_canvas.size = _map_rect.size
	_map_canvas.set_scale_hint(_ui_scale)

	_lords_row.position = Vector2(outer + 6.0, mid_bottom + gap)
	_lords_row.size = Vector2(vp.x - (outer + 6.0) * 2.0, lords_h)

	# Responsive typography bump for larger screens (1080p looks crisp & airy).
	_when_label.add_theme_font_size_override("font_size", int(round(20.0 * _ui_scale)))
	_season_label.add_theme_font_size_override("font_size", int(round(11.0 * _ui_scale)))
	_letter_from_lbl.add_theme_font_size_override("font_size", int(round(19.0 * _ui_scale)))
	_letter_to_lbl.add_theme_font_size_override("font_size", int(round(17.0 * _ui_scale)))
	_letter_body_lbl.add_theme_font_size_override("font_size", int(round(20.0 * _ui_scale)))

	_update_letter_geometry()
	_update_story_geometry()
	_update_battle_geometry()
	_update_hc_geometry()
	_backdrop.queue_redraw()


func _update_battle_geometry() -> void:
	if _battle_panel == null:
		return
	var bw := clampf(_map_rect.size.x * 0.66, 420.0, 660.0)
	_battle_panel.custom_minimum_size = Vector2(bw, 0.0)
	_battle_panel.size = Vector2(bw, 0.0)
	call_deferred("_recenter_battle_panel", bw)


func _recenter_battle_panel(bw: float) -> void:
	if not is_instance_valid(_battle_panel):
		return
	var min_h := _battle_panel.get_combined_minimum_size().y
	var max_h := maxf(180.0, _map_rect.size.y - 24.0)
	var bh := minf(min_h, max_h)
	_battle_panel.size = Vector2(bw, bh)
	_battle_panel.position = Vector2(
		_map_rect.position.x + (_map_rect.size.x - bw) * 0.5,
		_map_rect.position.y + (_map_rect.size.y - bh) * 0.5,
	)


func _update_story_geometry() -> void:
	if _story_panel == null:
		return
	var sw := clampf(_map_rect.size.x * 0.74, 460.0, 740.0)
	_story_panel.custom_minimum_size = Vector2(sw, 0.0)
	_story_panel.size = Vector2(sw, 0.0)
	# Defer re-center so PanelContainer shrinks cleanly to wrapped label content height.
	call_deferred("_recenter_story_panel", sw)


func _recenter_story_panel(sw: float) -> void:
	if not is_instance_valid(_story_panel):
		return
	var min_h := _story_panel.get_combined_minimum_size().y
	var max_h := maxf(220.0, _map_rect.size.y - 24.0)
	var sh := minf(min_h, max_h)
	_story_panel.size = Vector2(sw, sh)
	_story_panel.position = Vector2(
		_map_rect.position.x + (_map_rect.size.x - sw) * 0.5,
		_map_rect.position.y + (_map_rect.size.y - sh) * 0.5,
	)


func _update_letter_geometry() -> void:
	if _letter_card == null:
		return
	var cw := clampf(_map_rect.size.x * 0.60, 440.0, 680.0)
	var words := str(_letter_active.get("words", ""))
	var est_lines := maxi(2, int(ceil(float(words.length()) / maxf(cw / (10.5 * _ui_scale), 28.0))))
	var ch := clampf(118.0 * _ui_scale + float(est_lines) * 30.0 * _ui_scale, 168.0 * _ui_scale, 280.0 * _ui_scale)
	var cx := _map_rect.position.x + (_map_rect.size.x - cw) * 0.5
	# Position slightly below map center so northern places & battle clashes stay visible.
	var cy := _map_rect.position.y + _map_rect.size.y * 0.68 - ch * 0.5
	cy = clampf(cy, _map_rect.position.y + 18.0, _map_rect.end.y - ch - 12.0)

	_letter_card.position = Vector2(cx, cy)
	_letter_card.size = Vector2(cw, ch)
	_letter_seal.position = Vector2(cx + cw * 0.5 - 48.0, cy + ch * 0.5 - 48.0)


# ---------------------------------------------------------------------------
# Small style & data helpers
# ---------------------------------------------------------------------------

func _color_for_lord(name: String) -> Color:
	if _lord_indices.has(name):
		return lord_color(int(_lord_indices[name]))
	return INK_SOFT


static func _season_tag(season: int) -> String:
	if season <= 0:
		return ""
	const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
	return "%s · Year %d" % [SEASONS[(season - 1) % 4], (season - 1) / 4 + 1]


static func _sum_men(men: Dictionary) -> int:
	var total := 0
	for v in men.values():
		total += int(v)
	return total


static func _get_dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, null)
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func _get_array(d: Dictionary, key: String) -> Array:
	var v: Variant = d.get(key, null)
	return v if typeof(v) == TYPE_ARRAY else []


static func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _mk_label(txt: String, font_size: int, col: Color, fnt: Font, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", fnt)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _parch_panel_style(bg: Color, border: Color, bw: int, radius: int, px: int, py: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	sb.shadow_color = Color(0.18, 0.11, 0.05, 0.18)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	return sb


func _pill_style(bg: Color, border: Color, px: int, py: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb


# Procedural laid-paper & tea-stain grain texture generated once in _ready().
static func _build_parchment_texture(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		var fiber_y := sin(float(y) * 1.15) * 0.012
		for x in w:
			var n1 := _hash2(x * 0.031, y * 0.031, 17)
			var n2 := _hash2(x * 0.09, y * 0.09, 53)
			var n3 := _hash2(x * 0.42, y * 0.42, 91)
			var speck := (n1 * 0.48 + n2 * 0.30 + n3 * 0.22 - 0.5) * 0.11
			var val := clampf(0.92 + speck + fiber_y, 0.72, 1.0)
			# Slightly warmer sepia grain in darker spots
			var warm := (1.0 - val) * 0.12
			img.set_pixel(x, y, Color(val, val - warm * 0.42, val - warm * 0.95, 1.0))
	return ImageTexture.create_from_image(img)


static func _hash2(x: float, y: float, seed_val: int) -> float:
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - float(ix)
	var fy := y - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := _pt_hash(ix, iy, seed_val)
	var b := _pt_hash(ix + 1, iy, seed_val)
	var c := _pt_hash(ix, iy + 1, seed_val)
	var d := _pt_hash(ix + 1, iy + 1, seed_val)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _pt_hash(x: int, y: int, s: int) -> float:
	var n := x * 374761393 + y * 668265263 + s * 1442695041
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7FFFFFFF) / float(0x7FFFFFFF)


static func _str_hash(text: String) -> int:
	var h := 2166136261
	for i in text.length():
		h = ((h ^ text.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return h


# ---------------------------------------------------------------------------
# Inner Canvas: Aged Parchment Background, Vignette, Double-Ruled Atlas Border
# ---------------------------------------------------------------------------
class _BackdropCanvas extends Control:
	var _tex: ImageTexture

	func _init(tex: ImageTexture) -> void:
		_tex = tex

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 10.0 or r.size.y < 10.0:
			return

		# Base warm parchment wash modulated with procedural laid-paper grain.
		if _tex != null:
			draw_texture_rect(_tex, r, true, Color(0.97, 0.92, 0.80))
		else:
			draw_rect(r, PARCH_MID)

		# Radial cream-to-aged-umber gradient vignette (concentric translucent bands).
		var center := r.size * 0.5
		var max_rad := center.length()
		for i in 12:
			var t := float(i) / 11.0
			var outer_rad := max_rad * (0.48 + t * 0.62)
			var col := Color(0.35, 0.22, 0.11, t * t * 0.13)
			draw_arc(center, outer_rad, 0.0, TAU, 72, col, max_rad * 0.09, true)

		# Soft tea-stain blooms in corners for authentic antique paper feel.
		var stains: Array = [
			[Vector2(r.size.x * 0.12, r.size.y * 0.16), r.size.y * 0.24, Color(0.58, 0.41, 0.22, 0.07)],
			[Vector2(r.size.x * 0.86, r.size.y * 0.18), r.size.y * 0.22, Color(0.54, 0.37, 0.19, 0.06)],
			[Vector2(r.size.x * 0.72, r.size.y * 0.86), r.size.y * 0.28, Color(0.52, 0.35, 0.17, 0.08)],
			[Vector2(r.size.x * 0.20, r.size.y * 0.84), r.size.y * 0.25, Color(0.58, 0.40, 0.20, 0.07)],
		]
		for st in stains:
			draw_circle(st[0], st[1], st[2])

		# Double-ruled sepia atlas border with nautical degree ticks.
		var m := clampf(r.size.y * 0.017, 10.0, 18.0)
		var outer := Rect2(m, m, r.size.x - m * 2.0, r.size.y - m * 2.0)
		var inner := outer.grow(-5.5)
		draw_rect(outer, Color(0.24, 0.16, 0.09, 0.88), false, 2.2)
		draw_rect(inner, Color(0.32, 0.22, 0.12, 0.78), false, 1.1)

		# Alternating degree bar segments along top & bottom edges.
		var step := 64.0
		var x := inner.position.x
		var toggle := false
		while x < inner.end.x - 4.0:
			var seg_w := minf(step, inner.end.x - x)
			if toggle:
				draw_rect(Rect2(x, outer.position.y + 1.0, seg_w, 4.5), Color(0.28, 0.19, 0.11, 0.55))
				draw_rect(Rect2(x, inner.end.y, seg_w, 4.5), Color(0.28, 0.19, 0.11, 0.55))
			x += seg_w
			toggle = not toggle

		# Ornate square diamond flourishes at all 4 border corners.
		var corners: Array[Vector2] = [
			outer.position,
			Vector2(outer.end.x, outer.position.y),
			outer.end,
			Vector2(outer.position.x, outer.end.y),
		]
		for c in corners:
			draw_circle(c, 5.2, PARCH_LIGHT)
			draw_circle(c, 4.4, Color(0.28, 0.18, 0.10, 0.90))
			draw_circle(c, 2.0, BRASS_BRIGHT)


# ---------------------------------------------------------------------------
# Inner Canvas: Hand-Drawn Campaign Map (roads, terrain, places, banners,
# compass rose, pacts, marching arrows, crossed battle swords, broken oaths)
# ---------------------------------------------------------------------------
class _MapCanvas extends Control:
	signal place_clicked(pname: String)

	var _title_font: Font
	var _body_font: Font
	var _italic_font: Font
	var _data: Dictionary = {}
	var _lord_order: Array[String] = []
	var _lord_indices: Dictionary = {}
	var _time := 0.0
	var _march_reveal := 1.0
	var _battle_reveal := 1.0
	var _place_flash: Dictionary = {}
	var _pledge_flash: Dictionary = {}
	var _s := 1.0
	var _last_pos_map: Dictionary = {}
	var _sel_from := ""
	var _sel_to := ""
	var _sel_nbrs: Array = []
	var _staged_moves: Array = []

	func set_selection(from_p: String, to_p: String, nbrs: Array, staged: Array) -> void:
		_sel_from = from_p
		_sel_to = to_p
		_sel_nbrs = nbrs
		_staged_moves = staged
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var best := ""
			var best_d := 34.0 * _s
			for pname: String in _last_pos_map.keys():
				var d: float = (event.position - (_last_pos_map[pname] as Vector2)).length()
				if d < best_d:
					best_d = d
					best = pname
			if best != "":
				place_clicked.emit(best)
				accept_event()

	func _init(tf: Font, bf: Font, itf: Font) -> void:
		_title_font = tf
		_body_font = bf
		_italic_font = itf

	func set_scale_hint(s: float) -> void:
		_s = s
		queue_redraw()

	func sync_data(d: Dictionary, order: Array[String], indices: Dictionary) -> void:
		_data = d
		_lord_order = order
		_lord_indices = indices
		queue_redraw()

	func tick(t: float, march_rev: float, battle_rev: float, flash: Dictionary, pledge_flash: Dictionary) -> void:
		_time = t
		_march_reveal = march_rev
		_battle_reveal = battle_rev
		_place_flash = flash
		_pledge_flash = pledge_flash
		queue_redraw()

	func _lord_col(name: String) -> Color:
		if _lord_indices.has(name):
			return RealmView.lord_color(int(_lord_indices[name]))
		return INK_SOFT

	func _place_bounds() -> Rect2:
		var places: Dictionary = RealmView._get_dict(_data, "places")
		if places.is_empty():
			return Rect2(0, 0, 100, 60)
		var min_x := 1e9
		var max_x := -1e9
		var min_y := 1e9
		var max_y := -1e9
		for k in places.keys():
			var p: Dictionary = RealmView._get_dict(places, str(k))
			var px := float(p.get("x", 50))
			var py := float(p.get("y", 30))
			min_x = minf(min_x, px)
			max_x = maxf(max_x, px)
			min_y = minf(min_y, py)
			max_y = maxf(max_y, py)
		if max_x - min_x < 1.0:
			max_x = min_x + 1.0
		if max_y - min_y < 1.0:
			max_y = min_y + 1.0
		return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)

	func _to_px(gx: float, gy: float, bounds: Rect2) -> Vector2:
		var pad_l := 68.0 * _s
		var pad_r := 68.0 * _s
		var pad_t := 62.0 * _s
		var pad_b := 52.0 * _s
		var inner_w := maxf(80.0, size.x - pad_l - pad_r)
		var inner_h := maxf(80.0, size.y - pad_t - pad_b)
		var nx := (gx - bounds.position.x) / bounds.size.x
		var ny := (gy - bounds.position.y) / bounds.size.y
		return Vector2(pad_l + nx * inner_w, pad_t + ny * inner_h)

	func _draw() -> void:
		if size.x < 40.0 or size.y < 40.0:
			return
		# Subtle inner parchment map frame
		var frame := Rect2(Vector2.ZERO, size)
		draw_rect(frame, Color(0.95, 0.90, 0.78, 0.24))
		draw_rect(frame, Color(0.36, 0.25, 0.14, 0.45), false, 1.4)
		draw_rect(frame.grow(-3.5), Color(0.46, 0.34, 0.20, 0.24), false, 0.9)

		var bounds := _place_bounds()
		var places: Dictionary = RealmView._get_dict(_data, "places")
		var lords: Dictionary = RealmView._get_dict(_data, "lords")
		var pos_map: Dictionary = {}
		for k in places.keys():
			var pname := str(k)
			var p: Dictionary = RealmView._get_dict(places, pname)
			pos_map[pname] = _to_px(float(p.get("x", 50)), float(p.get("y", 30)), bounds)
		_last_pos_map = pos_map

		# 1. Faint sea/coastline accents + compass rose + rhumb lines
		_draw_atlas_underlay()

		# 2. Territory watercolor washes & terrain hachures around places
		_draw_terrain_washes(places, pos_map)

		# 3. Winding river passing through "ford" places
		_draw_ford_river(places, pos_map)

		# 4. Hand-drawn jittered sepia roads
		_draw_roads(places, pos_map)

		# 5. Pact woven ribbons between allied lords
		_draw_pacts(places, pos_map)

		# 6. Animated marching arrows along roads + staged human move previews
		_draw_marches(pos_map)
		_draw_selection(pos_map)

		# 7. Drawn medieval places, banners, men shields, names & broken-oath marks
		var sorted_names := pos_map.keys()
		sorted_names.sort_custom(func(a: String, b: String) -> bool:
			return (pos_map[a] as Vector2).y < (pos_map[b] as Vector2).y)
		for pname: String in sorted_names:
			var p: Dictionary = RealmView._get_dict(places, pname)
			var owner := str(p.get("lord", "")) if p.get("lord", null) != null else ""
			var broken := int(RealmView._get_dict(lords, owner).get("oaths_broken", 0)) if owner != "" else 0
			var is_winner := (str(_data.get("winner", "")) == owner and owner != "")
			_draw_place(pname, pos_map[pname], p, owner, broken, is_winner)

		# 7b. Public pledge vow tags & spared-men home markers
		_draw_spared_marks(pos_map)
		_draw_pledges(pos_map)

		# 8. Crossed swords clash emblem on active battle place
		_draw_battle(pos_map)

	func _draw_atlas_underlay() -> void:
		# Subtle sea/marsh wash along far left & lower borders with faint ripples
		var left_wash := PackedVector2Array([
			Vector2(2, size.y * 0.44),
			Vector2(26 * _s, size.y * 0.56),
			Vector2(20 * _s, size.y * 0.72),
			Vector2(38 * _s, size.y * 0.90),
			Vector2(18 * _s, size.y - 2),
			Vector2(2, size.y - 2),
		])
		draw_colored_polygon(left_wash, Color(0.45, 0.56, 0.58, 0.14))
		for i in 4:
			var wy := size.y * (0.60 + i * 0.085)
			var pts := PackedVector2Array()
			for j in 6:
				var wx := 6.0 * _s + float(j) * 4.5 * _s
				pts.append(Vector2(wx, wy + sin(float(j) * 1.6 + float(i)) * 1.6 * _s))
			draw_polyline(pts, Color(0.28, 0.40, 0.44, 0.25), 1.0, true)

		# Delicate compass rose tucked into the quiet open pocket beneath Kestrel/Millford
		var rose_c := Vector2(size.x * 0.22, size.y * 0.66)
		var rose_r := 36.0 * _s
		# Faint rhumb lines radiating subtly across the parchment
		for i in 8:
			var ang := float(i) * PI * 0.25
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(rose_c + dir * rose_r * 1.15, rose_c + dir * (size.length() * 0.65), Color(0.36, 0.25, 0.14, 0.055), 0.9, true)
		_draw_compass_rose(rose_c, rose_r)

		# Decorative mountain ridge sketch doodles in quiet far upper-left & bottom-right corners
		_draw_mini_hills(Vector2(size.x * 0.81, size.y * 0.19), 0.95 * _s, 11)
		_draw_mini_hills(Vector2(size.x * 0.16, size.y * 0.34), 0.72 * _s, 23)
		_draw_mini_hills(Vector2(size.x * 0.60, size.y * 0.14), 0.68 * _s, 37)

	func _draw_compass_rose(c: Vector2, r: float) -> void:
		draw_arc(c, r * 0.86, 0.0, TAU, 36, Color(0.32, 0.22, 0.13, 0.32), 1.1, true)
		draw_arc(c, r * 0.76, 0.0, TAU, 36, Color(0.32, 0.22, 0.13, 0.20), 0.8, true)
		# Intercardinal points
		for i in 4:
			var ang := float(i) * PI * 0.5 + PI * 0.25
			var tip := c + Vector2(cos(ang), sin(ang)) * r * 0.62
			var l := c + Vector2(cos(ang - 0.32), sin(ang - 0.32)) * r * 0.16
			var ri := c + Vector2(cos(ang + 0.32), sin(ang + 0.32)) * r * 0.16
			draw_colored_polygon(PackedVector2Array([c, tip, l]), Color(0.34, 0.24, 0.14, 0.28))
			draw_colored_polygon(PackedVector2Array([c, tip, ri]), Color(0.95, 0.90, 0.78, 0.38))
		# Cardinal points
		for i in 4:
			var ang := float(i) * PI * 0.5 - PI * 0.5
			var tip := c + Vector2(cos(ang), sin(ang)) * r
			var l := c + Vector2(cos(ang - 0.38), sin(ang - 0.38)) * r * 0.22
			var ri := c + Vector2(cos(ang + 0.38), sin(ang + 0.38)) * r * 0.22
			draw_colored_polygon(PackedVector2Array([c, tip, l]), Color(0.28, 0.18, 0.10, 0.42))
			draw_colored_polygon(PackedVector2Array([c, tip, ri]), Color(0.84, 0.68, 0.40, 0.35))
			draw_polyline(PackedVector2Array([l, tip, ri]), Color(0.25, 0.16, 0.09, 0.44), 0.9, true)
		draw_circle(c, 3.2 * _s, Color(0.66, 0.47, 0.19, 0.50))
		if _title_font != null:
			var n_pos := c + Vector2(-4.5 * _s, -r - 4.0 * _s)
			draw_string(_title_font, n_pos, "N", HORIZONTAL_ALIGNMENT_CENTER, -1, int(round(11.0 * _s)), Color(0.28, 0.18, 0.10, 0.52))

	func _draw_mini_hills(origin: Vector2, sc: float, seed_val: int) -> void:
		for i in 3:
			var ox := origin.x + (float(i) - 1.0) * 14.0 * sc
			var oy := origin.y + float((seed_val + i) % 3) * 3.0 * sc
			var hw := (10.0 + float((seed_val + i * 5) % 4)) * sc
			var hh := (7.0 + float((seed_val + i * 3) % 4)) * sc
			var pts := PackedVector2Array([
				Vector2(ox - hw, oy),
				Vector2(ox - hw * 0.25, oy - hh),
				Vector2(ox + hw * 0.12, oy - hh * 0.88),
				Vector2(ox + hw, oy),
			])
			draw_polyline(pts, Color(0.38, 0.27, 0.16, 0.22), 1.0, true)
			# Classic right-side slope hachure lines
			for h in 3:
				var hx := ox + float(h) * 2.8 * sc
				draw_line(Vector2(hx, oy - hh * (0.78 - float(h) * 0.18)), Vector2(hx + 3.4 * sc, oy - 1.0 * sc), Color(0.38, 0.27, 0.16, 0.16), 0.8, true)

	func _draw_terrain_washes(places: Dictionary, pos_map: Dictionary) -> void:
		for pname: String in pos_map.keys():
			var p: Dictionary = RealmView._get_dict(places, pname)
			var pos: Vector2 = pos_map[pname]
			var ground := str(p.get("ground", "meadow"))
			var owner := str(p.get("lord", "")) if p.get("lord", null) != null else ""
			var seed_v := RealmView._str_hash(pname)

			# Soft ground tint wash
			var wash := MEADOW_WASH
			if ground == "wood":
				wash = WOOD_WASH
			elif ground == "ridge":
				wash = RIDGE_WASH
			elif ground == "ford":
				wash = Color(0.42, 0.54, 0.55, 0.16)
			elif ground == "village":
				wash = Color(0.62, 0.49, 0.30, 0.13)
			_draw_blob(pos + Vector2(0, 2 * _s), 44.0 * _s, 30.0 * _s, seed_v, wash)

			# Gentle owner territory halo wash so spheres of influence read at a glance
			if owner != "":
				var lc := _lord_col(owner)
				var terr := Color(lc.r, lc.g, lc.b, 0.085)
				_draw_blob(pos, 60.0 * _s, 42.0 * _s, seed_v + 97, terr)
				draw_arc(pos, 32.0 * _s, 0.0, TAU, 28, Color(lc.r, lc.g, lc.b, 0.18), 1.0, true)

			# Flash ring when ownership changes
			if _place_flash.has(pname):
				var left := float(_place_flash[pname])
				var prog := 1.0 - clampf(left / 1.6, 0.0, 1.0)
				var lc := _lord_col(owner) if owner != "" else BRASS_BRIGHT
				draw_arc(pos, (24.0 + prog * 44.0) * _s, 0.0, TAU, 36, Color(lc.r, lc.g, lc.b, (1.0 - prog) * 0.72), 2.8 * _s, true)

			# Flash ring when a pledge naming this place is kept (emerald/gold) or broken (crimson)
			if _pledge_flash.has(pname):
				var pf: Dictionary = _pledge_flash[pname]
				var pleft := float(pf.get("t", 0.0))
				var pprog := 1.0 - clampf(pleft / 2.4, 0.0, 1.0)
				var pcol := Color(0.18, 0.56, 0.30) if bool(pf.get("kept", false)) else WAX_RED
				draw_arc(pos, (20.0 + pprog * 52.0) * _s, 0.0, TAU, 40, Color(pcol.r, pcol.g, pcol.b, (1.0 - pprog) * 0.85), 3.2 * _s, true)

	func _draw_blob(center: Vector2, rx: float, ry: float, seed_v: int, col: Color) -> void:
		var pts := PackedVector2Array()
		var segs := 14
		for i in segs:
			var ang := float(i) * TAU / float(segs)
			var wobble := 0.84 + 0.30 * RealmView._pt_hash(i, seed_v & 255, 31)
			pts.append(center + Vector2(cos(ang) * rx * wobble, sin(ang) * ry * wobble))
		draw_colored_polygon(pts, col)

	func _draw_ford_river(places: Dictionary, pos_map: Dictionary) -> void:
		var fords: Array[Vector2] = []
		for pname: String in pos_map.keys():
			var p: Dictionary = RealmView._get_dict(places, pname)
			if str(p.get("ground", "")) == "ford":
				fords.append(pos_map[pname])
		if fords.is_empty():
			return
		# Draw a meandering pale-water ribbon through each ford crossing
		for i in fords.size():
			var fp := fords[i]
			var pts := PackedVector2Array()
			for j in 9:
				var t := (float(j) / 8.0) * 2.0 - 1.0
				var dx := t * 40.0 * _s
				var dy := sin(t * PI * 0.9 + float(i) * 0.7) * 14.0 * _s - t * 18.0 * _s
				pts.append(fp + Vector2(dx, dy))
			draw_polyline(pts, Color(0.38, 0.50, 0.52, 0.24), 10.0 * _s, true)
			draw_polyline(pts, Color(0.28, 0.42, 0.46, 0.34), 4.0 * _s, true)

	func _road_curve(a: Vector2, b: Vector2, key_seed: int, offset_px: float = 0.0) -> PackedVector2Array:
		var d := b - a
		var dist := maxf(d.length(), 1.0)
		var normal := Vector2(-d.y, d.x) / dist
		var arch := (RealmView._pt_hash(key_seed, 7, 13) - 0.5) * 24.0 * _s
		var ctrl := (a + b) * 0.5 + normal * (arch + offset_px)
		var pts := PackedVector2Array()
		var steps := 14
		for i in range(steps + 1):
			var t := float(i) / float(steps)
			var u := 1.0 - t
			var pt := u * u * a + 2.0 * u * t * ctrl + t * t * b
			# Subtle hand-drawn sepia wobble (zero at endpoints)
			var wobble := sin(t * PI) * (RealmView._pt_hash(i, key_seed & 511, 71) - 0.5) * 3.5 * _s
			pts.append(pt + normal * wobble)
		return pts

	func _draw_roads(places: Dictionary, pos_map: Dictionary) -> void:
		var roads := RealmView._get_array(_data, "roads")
		for raw in roads:
			if typeof(raw) != TYPE_ARRAY:
				continue
			var r: Array = raw
			if r.size() < 2:
				continue
			var a_name := str(r[0])
			var b_name := str(r[1])
			if not pos_map.has(a_name) or not pos_map.has(b_name):
				continue
			var pair_key := a_name + "|" + b_name if a_name < b_name else b_name + "|" + a_name
			var pts := _road_curve(pos_map[a_name], pos_map[b_name], RealmView._str_hash(pair_key))
			var owner_a := str(RealmView._get_dict(places, a_name).get("lord", ""))
			var owner_b := str(RealmView._get_dict(places, b_name).get("lord", ""))

			# Soft warm halo underneath inked road
			var halo := Color(0.55, 0.43, 0.27, 0.16)
			if owner_a != "" and owner_a == owner_b:
				var lc := _lord_col(owner_a)
				halo = Color(lc.r, lc.g, lc.b, 0.18)
			draw_polyline(pts, halo, 5.2 * _s, true)
			# Crisp dashed sepia cartographer road
			for i in range(0, pts.size() - 1):
				if i % 2 == 0:
					draw_line(pts[i], pts[i + 1], Color(0.32, 0.22, 0.13, 0.62), 1.65 * _s, true)
				else:
					draw_line(pts[i], pts[i + 1], Color(0.42, 0.30, 0.18, 0.30), 1.0 * _s, true)

	func _lord_anchor(lord_name: String, places: Dictionary, pos_map: Dictionary) -> Vector2:
		var sum := Vector2.ZERO
		var count := 0
		for pname: String in pos_map.keys():
			var p: Dictionary = RealmView._get_dict(places, pname)
			if str(p.get("lord", "")) == lord_name:
				sum += pos_map[pname]
				count += 1
		if count == 0:
			return Vector2.ZERO
		# Pick the held place closest to that lord's centroid for tidy ribbon attachment
		var avg := sum / float(count)
		var best := Vector2.ZERO
		var best_d := 1e9
		for pname: String in pos_map.keys():
			var p: Dictionary = RealmView._get_dict(places, pname)
			if str(p.get("lord", "")) == lord_name:
				var dist: float = (pos_map[pname] as Vector2).distance_to(avg)
				if dist < best_d:
					best_d = dist
					best = pos_map[pname]
		return best

	func _draw_pacts(places: Dictionary, pos_map: Dictionary) -> void:
		var pacts := RealmView._get_array(_data, "pacts")
		for raw in pacts:
			if typeof(raw) != TYPE_ARRAY:
				continue
			var pact: Array = raw
			if pact.size() < 2:
				continue
			var la := str(pact[0])
			var lb := str(pact[1])
			var until := int(pact[2]) if pact.size() >= 3 else 0
			var pa := _lord_anchor(la, places, pos_map)
			var pb := _lord_anchor(lb, places, pos_map)
			if pa == Vector2.ZERO or pb == Vector2.ZERO:
				continue
			var mid := (pa + pb) * 0.5
			var normal := Vector2(-(pb - pa).y, (pb - pa).x).normalized()
			var ctrl := mid + normal * -42.0 * _s
			var ca := _lord_col(la)
			var cb := _lord_col(lb)
			var steps := 24
			for i in steps:
				var t0 := float(i) / float(steps)
				var t1 := float(i + 1) / float(steps)
				var p0 := (1 - t0) * (1 - t0) * pa + 2 * (1 - t0) * t0 * ctrl + t0 * t0 * pb
				var p1 := (1 - t1) * (1 - t1) * pa + 2 * (1 - t1) * t1 * ctrl + t1 * t1 * pb
				var col := ca if i % 2 == 0 else cb
				draw_line(p0, p1, Color(BRASS_BRIGHT.r, BRASS_BRIGHT.g, BRASS_BRIGHT.b, 0.55), 5.6 * _s, true)
				draw_line(p0, p1, Color(col.r, col.g, col.b, 0.85), 3.0 * _s, true)

			# Gold pact knot clasp at apex
			var apex := 0.25 * pa + 0.5 * ctrl + 0.25 * pb
			var knot_r := 9.0 * _s
			draw_circle(apex, knot_r + 1.5 * _s, INK)
			draw_circle(apex, knot_r, BRASS_BRIGHT)
			draw_arc(apex, knot_r * 0.65, 0.0, TAU, 16, INK_MID, 1.1 * _s, true)
			if until > 0 and _body_font != null:
				var tag := "Pact S%d" % until
				var tw := _body_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_CENTER, -1, int(round(9.5 * _s))).x
				var bg := Rect2(apex.x - tw * 0.5 - 5.0 * _s, apex.y + knot_r + 2.0 * _s, tw + 10.0 * _s, 14.0 * _s)
				draw_rect(bg, Color(0.95, 0.90, 0.78, 0.90))
				draw_rect(bg, BRASS, false, 1.0)
				draw_string(_body_font, Vector2(bg.position.x + 5.0 * _s, bg.end.y - 3.5 * _s), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(9.5 * _s)), INK)

	func _draw_marches(pos_map: Dictionary) -> void:
		var marches := RealmView._get_array(_data, "marched")
		if marches.is_empty():
			return
		# Detect opposing pairs on the same edge so opposing arrows separate cleanly.
		var edge_seen: Dictionary = {}
		for idx in marches.size():
			var raw: Variant = marches[idx]
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var m: Dictionary = raw
			var lord := str(m.get("lord", ""))
			var from_name := str(m.get("from", ""))
			var to_name := str(m.get("to", ""))
			var men := int(m.get("men", 0))
			if not pos_map.has(from_name) or not pos_map.has(to_name):
				continue
			var pair_key := from_name + "|" + to_name if from_name < to_name else to_name + "|" + from_name
			var seen_count := int(edge_seen.get(pair_key, 0))
			edge_seen[pair_key] = seen_count + 1
			var lane_off := (10.0 * _s) * (1.0 if seen_count % 2 == 0 else -1.0) if seen_count > 0 else 0.0

			var a: Vector2 = pos_map[from_name]
			var b: Vector2 = pos_map[to_name]
			var pts := _road_curve(a, b, RealmView._str_hash(pair_key), lane_off)
			# Trim endpoints slightly so arrows frame places instead of piercing roofs.
			var trim := _trim_polyline(pts, 20.0 * _s, 22.0 * _s)
			if trim.size() < 2:
				continue
			var col := _lord_col(lord)
			var reveal := clampf(_march_reveal, 0.0, 1.0)
			var draw_col := Color(col.r, col.g, col.b, 0.86 * reveal)

			# Soft colored path highlight along marched road
			draw_polyline(trim, Color(col.r, col.g, col.b, 0.22 * reveal), 6.4 * _s, true)
			draw_polyline(trim, Color(col.r, col.g, col.b, 0.72 * reveal), 2.3 * _s, true)

			# Moving chevrons gliding along the road in the lord's color
			var phase_base := fmod(_time * 0.42 + float(idx) * 0.27, 1.0)
			for c in 2:
				var u := fmod(phase_base + float(c) * 0.5, 1.0)
				u = lerpf(0.08, 0.94, u)
				var sample := _sample_polyline(trim, u)
				_draw_arrowhead(sample[0], sample[1], 7.0 * _s, draw_col)

			# Crisp fixed arrowhead pointing into destination
			var end_sample := _sample_polyline(trim, 0.98)
			_draw_arrowhead(end_sample[0], end_sample[1], 8.8 * _s, Color(col.r, col.g, col.b, 0.96 * reveal))

			# Small compact troop-count badge near the midpoint of the march
			if men > 0 and _body_font != null:
				var mid_sample := _sample_polyline(trim, 0.52)
				var mp: Vector2 = mid_sample[0] + Vector2(0, -2.0 * _s)
				var txt := str(men)
				var tw := _body_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, int(round(9.5 * _s))).x
				var bw := maxf(18.0 * _s, tw + 8.0 * _s)
				var bh := 14.0 * _s
				var br := Rect2(mp.x - bw * 0.5, mp.y - bh * 0.5, bw, bh)
				draw_rect(br, Color(col.r, col.g, col.b, 0.95 * reveal))
				draw_rect(br, Color(0.95, 0.90, 0.78, 0.92 * reveal), false, 1.1)
				draw_string(_body_font, Vector2(br.position.x + (bw - tw) * 0.5, br.end.y - 3.2 * _s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(9.5 * _s)), PARCH_LIGHT)

	func _draw_arrowhead(pos: Vector2, dir: Vector2, sz: float, col: Color) -> void:
		var d := dir.normalized()
		var n := Vector2(-d.y, d.x)
		var tip := pos + d * sz * 0.65
		var l := pos - d * sz * 0.65 + n * sz * 0.62
		var r := pos - d * sz * 0.65 - n * sz * 0.62
		var notch := pos - d * sz * 0.25
		var poly := PackedVector2Array([tip, l, notch, r])
		draw_colored_polygon(poly, col)
		draw_polyline(PackedVector2Array([l, tip, r]), INK, 1.1, true)

	func _draw_place(pname: String, pos: Vector2, p: Dictionary, owner: String, broken: int, is_winner: bool) -> void:
		var ground := str(p.get("ground", "meadow"))
		var men_total := RealmView._sum_men(RealmView._get_dict(p, "men"))
		var owner_col := _lord_col(owner) if owner != "" else INK_SOFT
		var sc := _s

		# Soft contact shadow beneath place vignette
		_draw_blob(pos + Vector2(1.5 * sc, 5.5 * sc), 19.0 * sc, 8.5 * sc, RealmView._str_hash(pname), Color(0.24, 0.16, 0.08, 0.18))

		# Draw miniature hand-inked illustration by ground type
		match ground:
			"village":
				_draw_village_icon(pos, sc, owner_col if owner != "" else Color(0.55, 0.34, 0.23))
			"wood":
				_draw_wood_icon(pos, sc, RealmView._str_hash(pname))
			"ridge":
				_draw_ridge_icon(pos, sc)
			"ford":
				_draw_ford_icon(pos, sc)
			_:
				_draw_meadow_icon(pos, sc, RealmView._str_hash(pname))

		# Heraldic pennant banner fluttering at owned places
		if owner != "":
			_draw_banner(pos + Vector2(13.0 * sc, -2.0 * sc), sc, owner_col, pname, is_winner)

		# Cracked red wax seal mark for oath-breakers
		if owner != "" and broken > 0:
			var bx := pos.x - 19.0 * sc
			var by := pos.y - 16.0 * sc
			draw_circle(Vector2(bx, by), 6.2 * sc, WAX_RED)
			draw_arc(Vector2(bx, by), 6.2 * sc, 0.0, TAU, 16, INK, 1.0, true)
			draw_line(Vector2(bx - 3.0 * sc, by - 3.0 * sc), Vector2(bx + 3.0 * sc, by + 3.0 * sc), PARCH_LIGHT, 1.4 * sc, true)
			draw_line(Vector2(bx + 3.0 * sc, by - 3.0 * sc), Vector2(bx - 3.0 * sc, by + 3.0 * sc), PARCH_LIGHT, 1.4 * sc, true)

		# Readable men-count heater shield badge
		if owner != "" and men_total > 0:
			_draw_shield_badge(pos + Vector2(-17.0 * sc, 2.0 * sc), sc, owner_col, str(men_total))

		# Crisp place name label with subtle parchment halo underneath
		if _title_font != null:
			var fs := int(round(12.2 * sc))
			var tw := _title_font.get_string_size(pname, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var ly := pos.y + 24.0 * sc
			var lx := pos.x - tw * 0.5
			var bg := Rect2(lx - 4.0 * sc, ly - fs + 1.0 * sc, tw + 8.0 * sc, fs + 4.0 * sc)
			draw_rect(bg, Color(0.95, 0.90, 0.79, 0.78))
			draw_string(_title_font, Vector2(lx, ly), pname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)

	func _draw_village_icon(pos: Vector2, sc: float, roof_col: Color) -> void:
		var wall := Color(0.94, 0.89, 0.79)
		var roof := roof_col.lerp(Color(0.55, 0.31, 0.21), 0.35)
		# Central stone tower
		var tower := Rect2(pos.x - 5.5 * sc, pos.y - 16.0 * sc, 11.0 * sc, 20.0 * sc)
		draw_rect(tower, wall)
		draw_rect(tower, INK, false, 1.3 * sc)
		var spire := PackedVector2Array([
			Vector2(tower.position.x - 2.0 * sc, tower.position.y),
			Vector2(pos.x, tower.position.y - 9.0 * sc),
			Vector2(tower.end.x + 2.0 * sc, tower.position.y),
		])
		draw_colored_polygon(spire, roof)
		draw_polyline(spire, INK, 1.3 * sc, true)
		# Side cottage left
		var c1 := Rect2(pos.x - 14.0 * sc, pos.y - 6.0 * sc, 9.5 * sc, 9.5 * sc)
		draw_rect(c1, wall)
		draw_rect(c1, INK, false, 1.2 * sc)
		var r1 := PackedVector2Array([
			Vector2(c1.position.x - 1.5 * sc, c1.position.y),
			Vector2(c1.position.x + c1.size.x * 0.5, c1.position.y - 6.5 * sc),
			Vector2(c1.end.x + 1.5 * sc, c1.position.y),
		])
		draw_colored_polygon(r1, roof.darkened(0.08))
		draw_polyline(r1, INK, 1.2 * sc, true)
		# Side cottage right
		var c2 := Rect2(pos.x + 4.5 * sc, pos.y - 5.0 * sc, 9.0 * sc, 8.5 * sc)
		draw_rect(c2, wall)
		draw_rect(c2, INK, false, 1.2 * sc)
		var r2 := PackedVector2Array([
			Vector2(c2.position.x - 1.2 * sc, c2.position.y),
			Vector2(c2.position.x + c2.size.x * 0.5, c2.position.y - 5.8 * sc),
			Vector2(c2.end.x + 1.2 * sc, c2.position.y),
		])
		draw_colored_polygon(r2, roof.lightened(0.06))
		draw_polyline(r2, INK, 1.2 * sc, true)
		# Tiny arched door
		draw_rect(Rect2(pos.x - 2.0 * sc, pos.y - 2.0 * sc, 4.0 * sc, 6.0 * sc), INK_MID)

	func _draw_wood_icon(pos: Vector2, sc: float, seed_v: int) -> void:
		var offsets: Array[Vector2] = [
			Vector2(-10, -4), Vector2(8, -5), Vector2(0, -10),
			Vector2(-6, 1), Vector2(6, 2), Vector2(0, -2),
		]
		for i in offsets.size():
			var tp: Vector2 = pos + offsets[i] * sc
			var r := (6.2 + float((seed_v + i * 3) % 3)) * sc
			draw_line(tp + Vector2(0, 2 * sc), tp + Vector2(0, 7.5 * sc), INK, 1.6 * sc, true)
			var leaf := Color(0.30, 0.45, 0.23).lerp(Color(0.46, 0.57, 0.29), float(i % 3) * 0.4)
			draw_circle(tp, r, leaf)
			draw_arc(tp, r, -PI * 0.9, PI * 0.3, 14, Color(0.56, 0.67, 0.38, 0.45), 1.4 * sc, true)
			draw_arc(tp, r, 0.0, TAU, 16, INK, 1.15 * sc, true)

	func _draw_ridge_icon(pos: Vector2, sc: float) -> void:
		var peaks: Array = [
			[Vector2(-10, 4), 11.0, 15.0, Color(0.68, 0.58, 0.44)],
			[Vector2(9, 4), 10.5, 13.5, Color(0.63, 0.53, 0.40)],
			[Vector2(0, 5), 14.5, 22.0, Color(0.75, 0.65, 0.51)],
		]
		for pk in peaks:
			var bp: Vector2 = pos + pk[0] * sc
			var hw: float = float(pk[1]) * sc
			var hh: float = float(pk[2]) * sc
			var left_poly := PackedVector2Array([
				bp + Vector2(-hw, 0),
				bp + Vector2(0, -hh),
				bp + Vector2(0, 0),
			])
			var right_poly := PackedVector2Array([
				bp + Vector2(0, -hh),
				bp + Vector2(hw, 0),
				bp + Vector2(0, 0),
			])
			draw_colored_polygon(left_poly, pk[3])
			draw_colored_polygon(right_poly, (pk[3] as Color).darkened(0.22))
			# Cartographic hachures along right shaded face
			for h in 3:
				var f := 0.25 + float(h) * 0.24
				var top_p := bp + Vector2(0, -hh * (1.0 - f * 0.65))
				var bot_p := bp + Vector2(hw * f, 0)
				draw_line(top_p, bot_p, Color(0.22, 0.14, 0.08, 0.42), 0.9 * sc, true)
			draw_polyline(PackedVector2Array([bp + Vector2(-hw, 0), bp + Vector2(0, -hh), bp + Vector2(hw, 0)]), INK, 1.35 * sc, true)

	func _draw_ford_icon(pos: Vector2, sc: float) -> void:
		# Stone arched bridge / stepping stones over river bend
		var bridge := Rect2(pos.x - 14.0 * sc, pos.y - 6.0 * sc, 28.0 * sc, 10.0 * sc)
		draw_rect(Rect2(pos.x - 16.0 * sc, pos.y - 2.0 * sc, 32.0 * sc, 8.0 * sc), WATER)
		var arch_top := PackedVector2Array([
			Vector2(bridge.position.x, pos.y + 3.0 * sc),
			Vector2(pos.x - 6.0 * sc, pos.y - 7.0 * sc),
			Vector2(pos.x + 6.0 * sc, pos.y - 7.0 * sc),
			Vector2(bridge.end.x, pos.y + 3.0 * sc),
		])
		draw_colored_polygon(arch_top, Color(0.84, 0.78, 0.67))
		draw_polyline(arch_top, INK, 1.4 * sc, true)
		# Dark arch opening showing water below
		draw_arc(Vector2(pos.x, pos.y + 4.0 * sc), 6.2 * sc, PI, TAU, 16, INK, 1.6 * sc, true)
		draw_circle(Vector2(pos.x, pos.y + 4.0 * sc), 4.6 * sc, Color(0.32, 0.46, 0.50, 0.75))
		# Stepping stones & tiny ripples
		for i in 3:
			var sy := pos.y + (6.5 + float(i) * 2.5) * sc
			draw_line(Vector2(pos.x - (10.0 - i * 2.0) * sc, sy), Vector2(pos.x + (10.0 - i * 2.0) * sc, sy), WATER_LINE, 1.1 * sc, true)

	func _draw_meadow_icon(pos: Vector2, sc: float, seed_v: int) -> void:
		# Open rolling field furrows + grass tufts + low drystone marker
		var field := Rect2(pos.x - 14.0 * sc, pos.y - 6.0 * sc, 28.0 * sc, 12.0 * sc)
		draw_rect(field, Color(0.75, 0.74, 0.48, 0.55))
		for i in 5:
			var fx := field.position.x + (3.0 + float(i) * 5.2) * sc
			draw_line(Vector2(fx, field.position.y + 1.5 * sc), Vector2(fx + 2.5 * sc, field.end.y - 1.5 * sc), Color(0.46, 0.44, 0.22, 0.55), 1.0 * sc, true)
		draw_rect(field, Color(0.38, 0.30, 0.16, 0.58), false, 1.0 * sc)
		# Tiny inked grass tufts
		for t in 3:
			var gx := pos.x + (float(t) - 1.0) * 11.0 * sc
			var gy := pos.y - (7.0 + float((seed_v + t) % 3) * 2.5) * sc
			draw_line(Vector2(gx, gy), Vector2(gx - 2.5 * sc, gy - 4.0 * sc), Color(0.30, 0.42, 0.20), 1.1 * sc, true)
			draw_line(Vector2(gx, gy), Vector2(gx + 0.5 * sc, gy - 5.0 * sc), Color(0.30, 0.42, 0.20), 1.1 * sc, true)
			draw_line(Vector2(gx, gy), Vector2(gx + 3.0 * sc, gy - 3.6 * sc), Color(0.30, 0.42, 0.20), 1.1 * sc, true)

	func _draw_banner(base: Vector2, sc: float, col: Color, seed_text: String, is_winner: bool) -> void:
		var pole_h := 28.0 * sc
		var top := base + Vector2(0, -pole_h)
		draw_line(base + Vector2(0, 4.0 * sc), top, INK, 1.8 * sc, true)
		draw_circle(top, 2.3 * sc, BRASS_BRIGHT if is_winner else BRASS)

		# Gentle fluttering swallowtail medieval pennant
		var wave := sin(_time * 2.8 + float(RealmView._str_hash(seed_text) % 100) * 0.1) * 2.1 * sc
		var fw := 19.0 * sc
		var fh := 11.5 * sc
		var flag := PackedVector2Array([
			top + Vector2(0, 1.0 * sc),
			top + Vector2(fw, 2.0 * sc + wave),
			top + Vector2(fw * 0.72, fh * 0.52 + wave * 0.7),
			top + Vector2(fw, fh + wave * 0.9),
			top + Vector2(0, fh),
		])
		draw_colored_polygon(flag, col)
		# Crisp gold/cream heraldic stripe across pennant
		draw_line(top + Vector2(2.0 * sc, fh * 0.52), top + Vector2(fw * 0.68, fh * 0.52 + wave * 0.65), Color(0.95, 0.88, 0.68, 0.85), 1.8 * sc, true)
		draw_polyline(flag, INK, 1.05 * sc, true)
		draw_line(flag[4], flag[0], INK, 1.05 * sc, true)

	func _draw_shield_badge(center: Vector2, sc: float, col: Color, text: String) -> void:
		var hw := 10.5 * sc
		var hh := 10.0 * sc
		var shield := PackedVector2Array([
			center + Vector2(-hw, -hh * 0.8),
			center + Vector2(hw, -hh * 0.8),
			center + Vector2(hw * 0.88, hh * 0.25),
			center + Vector2(0, hh * 1.08),
			center + Vector2(-hw * 0.88, hh * 0.25),
		])
		draw_colored_polygon(shield, col)
		draw_polyline(shield, PARCH_LIGHT, 2.2 * sc, true)
		draw_polyline(shield, INK, 1.05 * sc, true)
		if _body_font != null:
			var fs := int(round(10.0 * sc))
			var tw := _body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			draw_string(_body_font, Vector2(center.x - tw * 0.5, center.y + fs * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PARCH_LIGHT)

	func _draw_pledges(pos_map: Dictionary) -> void:
		var pledges := RealmView._get_array(_data, "pledges")
		if pledges.is_empty() or _body_font == null:
			return
		var stacks: Dictionary = {}
		for raw in pledges:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var pl: Dictionary = raw
			var status := str(pl.get("status", "open"))
			if status != "open":
				continue
			var pname := str(pl.get("place", ""))
			if not pos_map.has(pname):
				continue
			var idx := int(stacks.get(pname, 0))
			stacks[pname] = idx + 1
			var lord := str(pl.get("lord", ""))
			var kind := str(pl.get("kind", "take"))
			var by_s := int(pl.get("by_season", 0))
			var col := _lord_col(lord)
			var tag := "%s S%d" % [kind.capitalize(), by_s]
			var fs := int(round(9.5 * _s))
			var tw := _body_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var pw := tw + 18.0 * _s
			var ph := 15.0 * _s
			var base: Vector2 = pos_map[pname]
			var px := clampf(base.x + 12.0 * _s, 4.0, maxf(4.0, size.x - pw - 4.0))
			var py := clampf(base.y - 34.0 * _s - float(idx) * (ph + 3.0 * _s), 4.0, maxf(4.0, size.y - ph - 4.0))
			var rect := Rect2(px, py, pw, ph)
			# Subtle leader line down to the place
			if idx == 0:
				draw_line(Vector2(rect.position.x + 4.0 * _s, rect.end.y), base + Vector2(8.0 * _s, -10.0 * _s), Color(col.r, col.g, col.b, 0.55), 1.1 * _s, true)
			draw_rect(rect, Color(0.96, 0.91, 0.80, 0.94))
			draw_rect(rect, col, false, 1.4 * _s)
			# Tiny wax seal dot on left edge
			draw_circle(Vector2(rect.position.x + 6.5 * _s, rect.position.y + ph * 0.5), 3.6 * _s, col)
			draw_circle(Vector2(rect.position.x + 6.5 * _s, rect.position.y + ph * 0.5), 1.4 * _s, BRASS_BRIGHT)
			draw_string(_body_font, Vector2(rect.position.x + 13.0 * _s, rect.end.y - 3.6 * _s), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)

	func _draw_spared_marks(pos_map: Dictionary) -> void:
		var spared := RealmView._get_array(_data, "spared")
		if spared.is_empty() or _body_font == null:
			return
		var totals: Dictionary = {}
		for raw in spared:
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var s: Dictionary = raw
			if str(s.get("status", "")) != "home":
				continue
			var where := RealmView._get_dict(s, "where")
			for pname_raw in where.keys():
				var pname := str(pname_raw)
				var cnt := int(where[pname_raw])
				if cnt > 0 and pos_map.has(pname):
					totals[pname] = int(totals.get(pname, 0)) + cnt
		for pname: String in totals.keys():
			var n := int(totals[pname])
			var base: Vector2 = pos_map[pname]
			var txt := "spared %d" % n
			var fs := int(round(8.8 * _s))
			var tw := _body_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var pw := tw + 10.0 * _s
			var ph := 13.0 * _s
			var px := clampf(base.x - pw * 0.5, 4.0, maxf(4.0, size.x - pw - 4.0))
			var py := clampf(base.y + 30.0 * _s, 4.0, maxf(4.0, size.y - ph - 4.0))
			var rect := Rect2(px, py, pw, ph)
			draw_rect(rect, Color(0.28, 0.42, 0.21, 0.88))
			draw_rect(rect, Color(0.88, 0.78, 0.45, 0.85), false, 1.0 * _s)
			draw_string(_body_font, Vector2(rect.position.x + 5.0 * _s, rect.end.y - 3.0 * _s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PARCH_LIGHT)
		var comps := RealmView._get_array(_data, "companies")
		var c_marks: Dictionary = {}
		for raw_c in comps:
			if typeof(raw_c) != TYPE_DICTIONARY:
				continue
			var c: Dictionary = raw_c
			var loc := str(c.get("location", ""))
			if pos_map.has(loc) and not c_marks.has(loc):
				c_marks[loc] = str(c.get("name", ""))
		for loc: String in c_marks.keys():
			var base: Vector2 = pos_map[loc]
			var ctxt := "★ " + str(c_marks[loc])
			var cfs := int(round(8.6 * _s))
			var ctw := _body_font.get_string_size(ctxt, HORIZONTAL_ALIGNMENT_CENTER, -1, cfs).x
			var cpw := ctw + 10.0 * _s
			var cph := 13.0 * _s
			var y_off := 44.0 * _s if totals.has(loc) else 30.0 * _s
			var crect := Rect2(clampf(base.x - cpw * 0.5, 4.0, maxf(4.0, size.x - cpw - 4.0)), clampf(base.y + y_off, 4.0, maxf(4.0, size.y - cph - 4.0)), cpw, cph)
			draw_rect(crect, Color(0.24, 0.20, 0.14, 0.88))
			draw_rect(crect, BRASS_BRIGHT, false, 1.0 * _s)
			draw_string(_body_font, Vector2(crect.position.x + 5.0 * _s, crect.end.y - 3.0 * _s), ctxt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, PARCH_LIGHT)

	func _draw_selection(pos_map: Dictionary) -> void:
		for mv in _staged_moves:
			var fp := str(mv.get("from", ""))
			var tp := str(mv.get("to", ""))
			if pos_map.has(fp) and pos_map.has(tp):
				var a: Vector2 = pos_map[fp]
				var b: Vector2 = pos_map[tp]
				var pts := _road_curve(a, b, RealmView._str_hash(fp + "|" + tp), 4.0 * _s)
				draw_polyline(pts, Color(BRASS_BRIGHT.r, BRASS_BRIGHT.g, BRASS_BRIGHT.b, 0.90), 3.4 * _s, true)
				if pts.size() >= 2:
					var tip := pts[pts.size() - 1]
					var dir := (tip - pts[pts.size() - 2]).normalized()
					var perp := Vector2(-dir.y, dir.x)
					draw_colored_polygon(PackedVector2Array([tip, tip - dir * 10.0 * _s + perp * 5.0 * _s, tip - dir * 10.0 * _s - perp * 5.0 * _s]), BRASS_BRIGHT)
		if _sel_from != "" and pos_map.has(_sel_from):
			var c: Vector2 = pos_map[_sel_from]
			var pulse := 1.0 + 0.08 * sin(_time * 4.5)
			draw_arc(c, 26.0 * _s * pulse, 0.0, TAU, 36, BRASS_BRIGHT, 3.0 * _s, true)
			for nb in _sel_nbrs:
				var nb_name := str(nb)
				if pos_map.has(nb_name):
					var nc: Vector2 = pos_map[nb_name]
					draw_arc(nc, 21.0 * _s, 0.0, TAU, 28, Color(BRASS.r, BRASS.g, BRASS.b, 0.85), 2.0 * _s, true)
					if nb_name == _sel_to:
						draw_line(c, nc, BRASS_BRIGHT, 2.8 * _s, true)

	func _draw_battle(pos_map: Dictionary) -> void:
		var battle_val: Variant = _data.get("battle", null)
		if typeof(battle_val) != TYPE_DICTIONARY:
			return
		var b: Dictionary = battle_val
		var place_name := str(b.get("place", ""))
		var bpos := Vector2.ZERO
		if pos_map.has(place_name):
			bpos = pos_map[place_name]
		elif place_name.begins_with("the road from ") and place_name.contains(" to "):
			var rest := place_name.substr(14)
			var parts := rest.split(" to ")
			if parts.size() == 2 and pos_map.has(parts[0]) and pos_map.has(parts[1]):
				bpos = ((pos_map[parts[0]] as Vector2) + (pos_map[parts[1]] as Vector2)) * 0.5
			else:
				return
		else:
			return

		var sc := _s
		var pulse := 0.5 + 0.5 * sin(_time * 4.2)
		var ring_r := (26.0 + pulse * 10.0) * sc
		draw_arc(bpos, ring_r, 0.0, TAU, 36, Color(0.76, 0.16, 0.14, (0.55 - pulse * 0.25) * _battle_reveal), 2.4 * sc, true)
		draw_arc(bpos, ring_r - 5.5 * sc, 0.0, TAU, 36, Color(0.90, 0.72, 0.34, 0.45 * _battle_reveal), 1.4 * sc, true)

		# Gleaming crossed broadswords floating above the battle settlement
		var scenter := bpos + Vector2(0, -28.0 * sc)
		var clash := sin(_time * 5.2) * 0.11
		draw_circle(scenter, 15.0 * sc, Color(0.96, 0.90, 0.77, 0.90 * _battle_reveal))
		draw_arc(scenter, 15.0 * sc, 0.0, TAU, 28, WAX_RED, 2.0 * sc, true)
		_draw_sword(scenter, -0.78 - clash, 16.0 * sc)
		_draw_sword(scenter, 0.78 + clash, 16.0 * sc)

		# Compact clash pill directly above swords showing opposing lords & men
		var red: Dictionary = RealmView._get_dict(b, "red")
		var blue: Dictionary = RealmView._get_dict(b, "blue")
		var rname := str(red.get("lord", ""))
		var bname := str(blue.get("lord", ""))
		if _title_font != null and rname != "" and bname != "":
			var label_txt := "%s (%d)  vs  %s (%d)" % [rname, int(red.get("men", 0)), bname, int(blue.get("men", 0))]
			var fs := int(round(10.5 * sc))
			var tw := _title_font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var pr := Rect2(scenter.x - tw * 0.5 - 8.0 * sc, scenter.y - 34.0 * sc, tw + 16.0 * sc, 17.0 * sc)
			# Keep pill comfortably inside map bounds even for edge settlements like Crowmere/Winterhold
			pr.position.x = clampf(pr.position.x, 6.0, maxf(6.0, size.x - pr.size.x - 6.0))
			pr.position.y = clampf(pr.position.y, 6.0, maxf(6.0, size.y - pr.size.y - 6.0))
			draw_rect(pr, Color(0.18, 0.11, 0.07, 0.92 * _battle_reveal))
			draw_rect(pr, BRASS_BRIGHT, false, 1.2)
			draw_string(_title_font, Vector2(pr.position.x + 8.0 * sc, pr.end.y - 4.5 * sc), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PARCH_LIGHT)
			var stakes := RealmView._get_array(b, "stakes")
			if not stakes.is_empty() and _italic_font != null:
				var stake_txt := str(stakes[0])
				if stakes.size() > 1:
					stake_txt += " · " + str(stakes[1])
				var sfs := int(round(9.5 * sc))
				var stw := _italic_font.get_string_size(stake_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sfs).x
				var spr := Rect2(bpos.x - stw * 0.5 - 7.0 * sc, bpos.y + 38.0 * sc, stw + 14.0 * sc, 15.0 * sc)
				spr.position.x = clampf(spr.position.x, 6.0, maxf(6.0, size.x - spr.size.x - 6.0))
				spr.position.y = clampf(spr.position.y, 6.0, maxf(6.0, size.y - spr.size.y - 6.0))
				draw_rect(spr, Color(0.96, 0.91, 0.79, 0.94 * _battle_reveal))
				draw_rect(spr, WAX_RED, false, 1.1)
				draw_string(_italic_font, Vector2(spr.position.x + 7.0 * sc, spr.end.y - 3.6 * sc), stake_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, INK)

	func _draw_sword(center: Vector2, angle: float, len_px: float) -> void:
		var dir := Vector2(sin(angle), -cos(angle))
		var n := Vector2(-dir.y, dir.x)
		var tip := center + dir * len_px * 0.78
		var hilt := center - dir * len_px * 0.34
		var pommel := center - dir * len_px * 0.68
		# Steel blade
		var blade := PackedVector2Array([
			hilt + n * 2.2 * _s,
			tip,
			hilt - n * 2.2 * _s,
		])
		draw_colored_polygon(blade, Color(0.86, 0.88, 0.90))
		draw_polyline(blade, INK, 1.05 * _s, true)
		# Brass crossguard
		draw_line(hilt + n * 5.2 * _s, hilt - n * 5.2 * _s, BRASS_BRIGHT, 2.6 * _s, true)
		draw_line(hilt + n * 5.2 * _s, hilt - n * 5.2 * _s, INK, 1.0 * _s, true)
		# Grip & pommel
		draw_line(hilt, pommel, Color(0.38, 0.22, 0.12), 2.5 * _s, true)
		draw_circle(pommel, 2.1 * _s, BRASS_BRIGHT)

	static func _trim_polyline(pts: PackedVector2Array, start_trim: float, end_trim: float) -> PackedVector2Array:
		var total := 0.0
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		if total <= start_trim + end_trim + 6.0:
			return pts
		var out := PackedVector2Array()
		var s := start_trim
		var e := total - end_trim
		var acc := 0.0
		for i in range(pts.size() - 1):
			var seg_len := pts[i].distance_to(pts[i + 1])
			var next_acc := acc + seg_len
			if next_acc >= s and acc <= e and seg_len > 0.001:
				var t0 := clampf((s - acc) / seg_len, 0.0, 1.0)
				var t1 := clampf((e - acc) / seg_len, 0.0, 1.0)
				if out.is_empty():
					out.append(pts[i].lerp(pts[i + 1], t0))
				out.append(pts[i].lerp(pts[i + 1], t1))
			acc = next_acc
		return out

	static func _sample_polyline(pts: PackedVector2Array, u: float) -> Array:
		var total := 0.0
		for i in range(pts.size() - 1):
			total += pts[i].distance_to(pts[i + 1])
		var target := clampf(u, 0.0, 1.0) * total
		var acc := 0.0
		for i in range(pts.size() - 1):
			var seg_len := pts[i].distance_to(pts[i + 1])
			if acc + seg_len >= target and seg_len > 0.001:
				var t := (target - acc) / seg_len
				var p := pts[i].lerp(pts[i + 1], t)
				var d := (pts[i + 1] - pts[i]).normalized()
				return [p, d]
			acc += seg_len
		return [pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()]


# ---------------------------------------------------------------------------
# Letter Parchment Sheet (drawn with drop shadow, fold creases, ink rule border)
# ---------------------------------------------------------------------------
class _LetterCard extends Control:
	var _tex: ImageTexture
	var _accent := WAX_RED
	var _open := 1.0

	func _init(tex: ImageTexture) -> void:
		_tex = tex

	func set_accent(c: Color) -> void:
		_accent = c
		queue_redraw()

	func set_open_amount(a: float) -> void:
		_open = clampf(a, 0.2, 1.0)
		queue_redraw()

	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		var h := full.size.y * _open
		var r := Rect2(0.0, (full.size.y - h) * 0.5, full.size.x, h)

		# Deep soft drop shadow beneath floating letter
		for i in 4:
			var grow := float(i + 1) * 4.5
			draw_rect(Rect2(r.position.x - grow * 0.5, r.position.y + 5.0 + grow * 0.4, r.size.x + grow, r.size.y + grow * 0.5), Color(0.08, 0.05, 0.02, 0.09))

		# Aged parchment sheet
		if _tex != null:
			draw_texture_rect(_tex, r, true, Color(0.99, 0.95, 0.85))
		else:
			draw_rect(r, PARCH_LIGHT)

		# Subtle envelope fold crease shading when partially closed
		if _open < 0.98:
			var flap := PackedVector2Array([
				r.position,
				Vector2(r.end.x, r.position.y),
				Vector2(r.size.x * 0.5, r.position.y + r.size.y * 0.52),
			])
			draw_colored_polygon(flap, Color(0.68, 0.56, 0.39, 0.35 * (1.0 - _open)))
			draw_polyline(flap, Color(0.36, 0.25, 0.14, 0.55), 1.4, true)

		# Sender heraldic top trim strip
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.0), _accent)

		# Double sepia border with brass corner dots
		draw_rect(r, Color(0.28, 0.18, 0.10, 0.92), false, 2.2)
		if r.size.y > 24.0:
			draw_rect(r.grow(-6.0), Color(0.46, 0.33, 0.18, 0.45), false, 1.0)
			for c: Vector2 in [r.position + Vector2(6, 6), Vector2(r.end.x - 6, r.position.y + 6), r.end - Vector2(6, 6), Vector2(r.position.x + 6, r.end.y - 6)]:
				draw_circle(c, 2.2, BRASS)


# ---------------------------------------------------------------------------
# Scalloped Wax Seal Widget with Embossed Initial & Dramatic Crack Animation
# ---------------------------------------------------------------------------
class _WaxSealWidget extends Control:
	var _font: Font
	var _color := WAX_RED
	var _glyph := "R"
	var _crack := 0.0

	func _init(fnt: Font) -> void:
		_font = fnt

	func set_wax_color(c: Color, glyph: String) -> void:
		_color = c.lerp(WAX_RED, 0.32)
		_glyph = glyph
		queue_redraw()

	func set_crack(amount: float) -> void:
		_crack = amount
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.38
		var split := maxf(0.0, _crack - 0.55) * 14.0

		for half in [-1, 1]:
			var off := Vector2(float(half) * split, -absf(float(half)) * split * 0.15)
			var cc := c + off
			# Scalloped wax outer blob
			var pts := PackedVector2Array()
			var segs := 20
			for i in segs:
				var a := float(i) * TAU / float(segs)
				var wobble := 1.0 + 0.09 * sin(a * 7.0)
				pts.append(cc + Vector2(cos(a) * rad * wobble, sin(a) * rad * wobble))
			# Draw shadow only once per half
			draw_circle(cc + Vector2(0, 3.0), rad * 0.98, Color(0.08, 0.04, 0.02, 0.25))
			draw_colored_polygon(pts, _color)
			draw_arc(cc, rad * 0.78, 0.0, TAU, 24, _color.darkened(0.38), 2.4, true)
			draw_arc(cc, rad * 0.72, -PI * 0.85, -PI * 0.15, 14, _color.lightened(0.28), 1.6, true)
			if _crack > 0.02 and half == -1:
				break # before cracking completes, render whole intact seal cleanly

		if _crack <= 0.02 and _font != null:
			var fs := 30
			var tw := _font.get_string_size(_glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			draw_string(_font, Vector2(c.x - tw * 0.5, c.y + fs * 0.34), _glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.88, 0.72, 0.92))

		# Jagged crack flash across the wax seal
		if _crack > 0.05:
			var jag := PackedVector2Array([
				c + Vector2(-4.0, -rad * 1.05),
				c + Vector2(5.0, -rad * 0.42),
				c + Vector2(-6.0, 2.0),
				c + Vector2(6.0, rad * 0.46),
				c + Vector2(-3.0, rad * 1.05),
			])
			draw_polyline(jag, PARCH_LIGHT, 2.2 + minf(_crack, 1.0) * 1.8, true)
