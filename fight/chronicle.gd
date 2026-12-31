class_name Chronicle
extends Control
# The chronicle owns a small, read-only record of the battle. It lays out and draws only after the verdict.
signal after(what: String)
signal to_field        # back to look at the field

var _starts: Array[Dictionary] = []
var _breaks := [{}, {}]
var _yields := [{}, {}]
var _rescues := [{}, {}]
var _exchanges: Array[Dictionary] = []
var _heroes: Array[Dictionary] = []
var _game: Node
var _stands := [{}, {}]
var _last: Dictionary
var _blow := {}        # the company that lost most after it was taken at a disadvantage, and how
var _blow_by_team := [{}, {}]
var _how := ""
var _names: Array[String] = []
var _entries: Array[Dictionary] = []
var _losses: Array[String] = []
var _result: Dictionary
var _field: FieldDrawing

var _summary := ""
var _summary_who := ""
var _waiting := false
var _score := ""
var _rival := ""
var _war_end := false
var _full_tally := false
var _spread := false
var _book: PanelContainer
var _illustration: VBoxContainer
var _notes: VBoxContainer
var _tally: VBoxContainer
var _right_scroll: ScrollContainer
var _summary_text: Label
var _summary_by: Label
var _score_label: Label
var _rival_button: Button
var _choices: Container
var _rare: Array[Button] = []
var _war_note: Label
var _tally_button: Button
var _restore_touch := false
var _has_field := false
var _field_button: Button

func record_opening(game: Node) -> void:
	_game = game
	for army: Dictionary in game.armies:
		_names.append(army.name)
	for company: Dictionary in game.companies.values():
		var points := PackedVector2Array()
		for u: Unit in company.men:
			points.append(_point(u))
		_starts.append({"name": company.name, "team": company.team, "men": points, "at": _centre(company.men)})

func record_break(company: Dictionary, time: int) -> void:
	var standing: Array = []
	for u: Unit in company.men:
		if u.alive() and not u.safe and (u.state != "flee" or u.feigning()):
			standing.append(u)
	var team: int = company.team
	var cname := _plain(company.name)
	_breaks[team] = {"kind": "break", "t": time, "team": team, "company": cname,
		"at": _centre(company.men if standing.is_empty() else standing),
		"words": "%s’s %s broke." % [_names[team], cname]}

func record_yield(u: Unit, time: int) -> void:
	if _yields[u.team].is_empty():
		_yields[u.team] = {"kind": "yield", "team": u.team, "t": time, "at": _point(u),
			"words": "A man of %s’s %s yielded." % [_names[u.team], _plain(u.group)]}

func record_stand(u: Unit, time: int) -> void:
	_stands[u.team] = {"kind": "stand", "team": u.team, "t": time, "at": _point(u),
		"words": "%s of %s’s %s made a last stand." % [Heroes.name_of(_game, u), _names[u.team], _plain(u.group)]}

# Accord tells these as they happen, while the men are still where it happened. The first of each is kept.
func record_rescue(team: int, freed: Array, time: int) -> void:
	if _rescues[team].is_empty():
		_rescues[team] = {"kind": "freed", "team": team, "t": time, "at": _centre(freed),
			"words": "%s’s troops rescued %d of their own from %s." % [_names[team], freed.size(), _names[1 - team]]}

func record_exchange(home: Array, time: int, words: String) -> void:
	if not _exchanges.is_empty():
		return
	for side in 2:
		var men := home.filter(func(u: Unit) -> bool: return u.team == side)
		if not men.is_empty():
			_exchanges.append({"kind": "swap", "team": side, "t": time, "at": _centre(men), "words": words + "."})

func record_final_positions(game: Node, won: int, how: String) -> void:
	# The verdict changes unit states (cheer, yield, flee). Read positions before that happens.
	_how = how
	_heroes = Heroes.pick(game)
	var most := 2
	var most_team := [2, 2]
	for c: Dictionary in game.companies.values():
		if c.turn.is_empty():
			continue
		var lost_here: int = c.turn.up - game.nerve._up(c)
		var cname := _plain(c.name)
		var spare: Dictionary = c.turn.get("spare", {})
		var spare_txt := ""
		if not spare.is_empty() and spare.far < 60.0:
			spare_txt = " At that moment %s, %d strong, stood %d m away and out of the fight." % [_plain(spare.name), spare.men, roundi(spare.far)]
		var entry := {"team": c.team, "t": c.turn.t, "company": cname, "why": str(c.turn.why),
			"up": int(c.turn.up), "lost": lost_here, "left": game.nerve._up(c), "spare": spare,
			"words": "%s’s %s, %d strong, %s %s. %s%s" % [_names[c.team], cname, c.turn.up, Tide.was(cname), c.turn.why,
				"None were left standing." if game.nerve._up(c) == 0 else "%d more were lost." % lost_here, spare_txt]}
		if lost_here > most_team[c.team]:
			most_team[c.team] = lost_here
			_blow_by_team[c.team] = entry
		if lost_here > most:
			most = lost_here
			_blow = entry
	if how in ["keep", "time"]:
		var at := Siege.centre()
		_last = {"kind": "end", "team": won, "at": Vector2(at.x, at.z)}
	elif how == "surrender":
		var yielding: Array = game.men.filter(func(u: Unit) -> bool:
			return u.team != won and u.alive() and not u.safe and u.state != "flee")
		if not yielding.is_empty():
			_last = {"kind": "yield", "team": 1 - won, "at": _centre(yielding)}

func record_ending(game: Node, result: Dictionary) -> void:
	_result = result
	var breaks := _present(_breaks)
	breaks.sort_custom(_earlier)
	var yields := _present(_yields)
	yields.sort_custom(_earlier)
	var stands := _present(_stands)
	stands.sort_custom(_earlier)
	# The lead changing hands, help in time and the end of the last company say most; then the first break and rescues.
	var tide: Array = game.herald.tide.turns.filter(func(w: Dictionary) -> bool: return w.kind != "alone")
	tide.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Tide._rank(a) > Tide._rank(b))
	for w: Dictionary in tide.slice(0, 2):
		_entries.append({"t": w.t, "words": Tide.words(game, w, -1)})
	if not _blow.is_empty():        # why it turned says more than that it broke
		_entries.append(_blow)
		breaks = breaks.filter(func(b: Dictionary) -> bool: return b.team != _blow.team or b.company != _blow.company)
	if not breaks.is_empty():
		_entries.append(breaks.pop_front())
	var turns := _present(_rescues) + yields.slice(0, 1) + breaks + stands.slice(-1) + _exchanges.slice(0, 1)
	for event: Dictionary in turns:
		if _entries.size() >= 4:
			break
		_entries.append(event)
	_entries.sort_custom(_earlier)
	_entries.append({"t": int(game.battle_time()), "words": result.why + "."})

	for team in 2:
		var roster: Dictionary = game.accord.roster(team)
		var losses := ["%d dead" % result.dead[team], "%d fled" % roster.fled, "%d hurt" % roster.hurt]
		if roster.lost > roster.slain_held:
			losses.append("%d held" % (roster.lost - roster.slain_held))
		_losses.append(", ".join(losses))
	_field = FieldDrawing.new()
	_field.map_name = World.map
	_field.features = World.features()
	_field.half = World.half
	_field.edge = World.edge
	_field.keep = World.keep_layout() if World.map == "keep" else []
	_field.starts = _starts
	_field.events = _present(_breaks + _yields + _rescues + _exchanges + stands.slice(-1) + [_last])
	_field.clip_contents = true
	_fit()
	show()

static func _point(u: Unit) -> Vector2:
	return Vector2(u.position.x, u.position.z)

static func _centre(men: Array) -> Vector2:
	var sum := Vector2.ZERO
	for u: Unit in men:
		sum += _point(u)
	return sum / maxi(1, men.size())

static func _present(events: Array) -> Array:
	return events.filter(func(event: Dictionary) -> bool: return not event.is_empty())

static func _earlier(a: Dictionary, b: Dictionary) -> bool:
	return a.t < b.t

var _room := Rect2()        # where the page lies on the screen

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil := ColorRect.new()
	veil.color = Look.col("ground", 0.59)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	resized.connect(_fit)

# During the battle Touch turns a drag into mouse orders. On a page, let Godot scroll it.
func use_native_touch() -> void:
	_restore_touch = not Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true

func _exit_tree() -> void:
	if _restore_touch:
		Input.emulate_mouse_from_touch = false

func _fit() -> void:
	if _result.is_empty():
		return
	var spread := not Look.compact(size) and Look.shape() == "book"
	if not _book or spread != _spread and is_instance_valid(_game):      # its battle may be gone (MomentBook): then it keeps its shape
		_spread = spread
		_build()
	var wide := minf(size.x - (48.0 if spread else 16.0), 1220.0 if spread else 594.0)
	var high := minf(size.y - (48.0 if spread else 16.0), 812.0)
	var origin := (size - Vector2(wide, high)) / 2.0
	_book.position = origin
	_book.size = Vector2(wide, high)
	_room = Rect2(origin, Vector2(wide, high))
	_field.custom_minimum_size.y = maxf(246.0, high - 295.0) if spread else clampf(high - 470.0, 210.0, 350.0)
	_field.queue_redraw()

func _settle() -> void:
	if _book and _room.has_area():
		_book.position = _room.position
		_book.size = _room.size

func _build() -> void:
	if _book:
		_field.get_parent().remove_child(_field)
		remove_child(_book)
		_book.queue_free()
	var pages := Look.spread(_spread)
	_book = pages.root
	add_child(_book)
	# text knows its height only once it has wrapped: until then the page asks for far too much and its buttons lie off the screen
	_book.minimum_size_changed.connect(_settle, CONNECT_DEFERRED)
	var right: VBoxContainer = pages.right
	var left: VBoxContainer = pages.left if _spread else right
	var left_scroll := _scroll(left)
	_right_scroll = _scroll(right) if _spread else left_scroll
	var left_body := _column(left_scroll)
	_illustration = _column(left_body)
	var right_body := _column(_right_scroll) if _spread else left_body
	_notes = _column(right_body)
	_tally = _column(right_body)
	_illustrate()
	_write()
	_write_tally()
	_make_footer(right)
	_refresh_tally()
	_refresh_summary()
	_refresh_actions()

func _scroll(page: VBoxContainer) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	return scroll

func _column(parent: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", Look.GAP.gap)
	parent.add_child(col)
	return col

func _words(parent: Control, words: String, kind := "body", ink := "ink",
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Look.label(words, kind, ink)
	label.horizontal_alignment = align
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _illustrate() -> void:
	var centre := HORIZONTAL_ALIGNMENT_CENTER
	_words(_illustration, "Chronicle of the %s" % World.map.replace("_", " ").capitalize(), "small", "mark", centre)
	_words(_illustration, _result.title, "title", "title", centre)
	_words(_illustration, _result.why, "body", "soft", centre)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 16)
	_illustration.add_child(sides)
	for team in 2:
		var side := HBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_theme_constant_override("separation", 8)
		sides.add_child(side)
		side.add_child(Look.banner(_names[team], 32))
		var name := _words(side, _names[team], "body", _ink(team))
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var met := Meetings.tally(_game)
	if met != "":
		_words(_illustration, met, "small", "mark", centre)
	if _game.war != null:      # what each brought to this field, for those who keep a record
		for team in 2:
			var past := str(_game.war.records.get(str(_game.war.arms.get(War.SIDE[team], "")), ""))
			if past != "":
				_words(_illustration, "%s before today: %s" % [_names[team], past.replace("\n", " ")], "small", _ink(team))
	_illustration.add_child(_field)
	var legend: Array[String] = []
	for key: String in ["break", "yield", "freed", "swap", "stand", "end"]:
		if _field.events.any(func(event: Dictionary) -> bool: return event.kind == key):
			legend.append("%s %s" % [FieldDrawing.SIGNS[key], {"break": "First break", "yield": "Yielded",
				"freed": "Rescued", "swap": "Exchanged", "stand": "Last stand", "end": "Courtyard"}[key]])
	var key := "Pennants · opening companies"
	if not legend.is_empty():
		key += "\n" + "    ".join(legend)
	_words(_illustration, key, "small", "soft", centre)

func _plain_why() -> Dictionary:
	var won: int = int(_game.winner)
	var viewer: int = WhatIf.side if WhatIf.on else (int(WhatIf.kept.get("player", -1)) if not WhatIf.kept.is_empty() and int(WhatIf.kept.get("player", -1)) >= 0 else (int(_game.reins.team) if _game.reins else -1))
	var dead: Array[int] = [int(_result.dead[0]), int(_result.dead[1])]
	var began: Array[int] = [int(_game.began[0]), int(_game.began[1])]
	var can_tweak: bool = bool(_result.get("what_if", false)) and not bool(_result.get("choosing", false))
	var cta := " (Change one decision, below)" if can_tweak else ""
	var head := "Why it ended"
	if won >= 0 and viewer >= 0:
		head = "Why you won" if won == viewer else "Why you lost"
	elif won >= 0:
		head = "Why %s won" % _names[won]

	if won < 0:
		var reason := str(_result.why) + "."
		if _how in ["truce", "standoff", "draw"]:
			return {"head": head, "why": "%s (%d dead to %d.)" % [reason, dead[0], dead[1]],
				"try_next": "Try next: shift one company forward to force contact.%s" % cta}
		return {"head": head, "why": reason, "try_next": ""}

	var loser := 1 - won
	var viewer_won: bool = viewer == won
	var viewer_lost: bool = viewer == loser
	if _how in ["keep", "time", "overrun", "relieved", "quarter", "surrender"]:
		var ending := str(_result.why) + ". %d dead under %s, %d under %s." % [dead[0], _names[0], dead[1], _names[1]]
		var tip := ""
		if viewer_lost:
			tip = "Try next: adjust one company’s starting spot or timing.%s" % cta
		elif viewer_won:
			tip = "Try next: see if your plan holds from the other side, or tweak one decision.%s" % cta
		return {"head": head, "why": ending, "try_next": tip}

	var blocked: Array[int] = [0, 0]
	if _game.combat != null:
		for who: String in _game.combat.support:
			var t := int(who.get_slice(" ", 0))
			if t >= 0 and t < 2:
				blocked[t] += roundi(float(_game.combat.support[who].get("blocked", 0.0)))

	var shooter_kinds := ["archer", "crossbow", "javelin", "firepot", "ballista"]
	var total_kills: Array[int] = [0, 0]
	var shooter_kills: Array[int] = [0, 0]
	var top_kind: Array[String] = ["", ""]
	var top_kills: Array[int] = [0, 0]
	if _game.combat != null:
		var by_kind := [{}, {}]
		for key: String in _game.combat.tally:
			var t := int(key.get_slice(" ", 0))
			var k := key.get_slice(" ", 1)
			var n := int(_game.combat.tally[key][1])
			if t >= 0 and t < 2 and n > 0:
				total_kills[t] += n
				if k in shooter_kinds:
					shooter_kills[t] += n
				by_kind[t][k] = int(by_kind[t].get(k, 0)) + n
		for t in 2:
			for k: String in by_kind[t]:
				if int(by_kind[t][k]) > top_kills[t]:
					top_kills[t] = int(by_kind[t][k])
					top_kind[t] = k

	var l_blow: Dictionary = _blow_by_team[loser]
	var l_break: Dictionary = _breaks[loser]
	var big_blow: bool = not l_blow.is_empty() and (int(l_blow.lost) >= 4 or int(l_blow.lost) * 100 >= maxi(1, int(l_blow.up)) * 35)
	var outnumbered: bool = maxi(began[0], began[1]) >= mini(began[0], began[1]) * 1.25 and absi(began[0] - began[1]) >= 6
	var shield_gap: bool = blocked[won] >= 400 and blocked[won] >= maxi(1, blocked[loser]) * 2
	var ranged_won: bool = shooter_kills[won] >= 6 and shooter_kills[won] * 2 >= maxi(1, total_kills[won])
	var win_left: int = _game.standing(won)
	var close: bool = (maxi(dead[0], dead[1]) > 0 and absi(dead[0] - dead[1]) * 4 <= maxi(dead[0], dead[1])) or (began[won] > 0 and win_left * 4 <= began[won])

	if big_blow:
		var cname := ("Your %s" % str(l_blow.company)) if viewer_lost else (("Their %s" % str(l_blow.company)) if viewer_won else ("%s’s %s" % [_names[loser], str(l_blow.company)]))
		var how_lbl := "hit from the side" if "flank" in str(l_blow.why) else str(l_blow.why)
		var spare: Dictionary = l_blow.get("spare", {})
		var s := "%s %s %s at %d s and lost %d men." % [cname, Tide.was(cname), how_lbl, int(l_blow.t), int(l_blow.lost)]
		if not spare.is_empty() and float(spare.far) < 45.0:
			var sname := _plain(spare.name)
			s += " %s (%d strong) stood %d m away out of the fight." % [sname.left(1).to_upper() + sname.substr(1), int(spare.men), roundi(float(spare.far))]
		var tip := ""
		if viewer_lost:
			var when := "%d:%02d" % [int(l_blow.t) / 60, int(l_blow.t) % 60]
			if not spare.is_empty() and float(spare.far) < 60.0:
				tip = "Try next: have your %s standing beside your %s before %s.%s" % [_plain(spare.name), str(l_blow.company), when, cta]
			else:
				tip = "Try next: nobody close by was free to help at %s. Hold one company back for your %s, or form a Ring.%s" % [when, str(l_blow.company), cta]
		elif viewer_won:
			tip = "Try next: test whether your attack still works if they guard that flank.%s" % cta
		return {"head": head, "why": s, "try_next": tip}

	if shield_gap:
		var line_lead := "Your front line" if viewer_won else ("Their front line" if viewer_lost else "%s’s front line" % _names[won])
		var s := "%s turned aside far more blows than the other side" % line_lead
		if not l_break.is_empty():
			var broke_name := ("their %s" % str(l_break.company)) if viewer_won else (("your %s" % str(l_break.company)) if viewer_lost else ("%s’s %s" % [_names[loser], str(l_break.company)]))
			s += ", and %s broke first at %d s." % [broke_name, int(l_break.t)]
		else:
			s += "."
		if top_kind[won] != "" and top_kills[won] >= 3:
			var k_word := str(_game.PLURAL.get(top_kind[won], top_kind[won]))
			s += " %s killed the most (%d)." % [k_word.left(1).to_upper() + k_word.substr(1), top_kills[won]]
		var tip := ""
		if viewer_lost:
			tip = "Try next: go round their front instead of attacking shields head-on, or swap in halberds or bows.%s" % cta
		elif viewer_won:
			tip = "Try next: try cracking your own line with their army, or change one company.%s" % cta
		return {"head": head, "why": s, "try_next": tip}

	if ranged_won:
		var side_word := "Your" if viewer_won else ("Their" if viewer_lost else "%s’s" % _names[won])
		var s := "%s bows and thrown weapons accounted for %d of the %d kills." % [side_word, shooter_kills[won], total_kills[won]]
		var tip := "Try next: close the gap faster, use Spread out, or send riders at their shooters.%s" % cta if viewer_lost else "Try next: test your shooters against a faster advance.%s" % cta
		return {"head": head, "why": s, "try_next": tip}

	if outnumbered:
		var bigger := 0 if began[0] > began[1] else 1
		var s := ""
		if viewer_lost and bigger == won:
			s = "Simply outnumbered: you started with %d against %d (%d dead to %d)." % [began[loser], began[won], dead[loser], dead[won]]
		elif viewer_won and bigger == won:
			s = "You outnumbered them %d to %d (%d dead to %d)." % [began[won], began[loser], dead[won], dead[loser]]
		else:
			s = "Numbers played a big part: %d against %d (%d dead to %d)." % [began[won], began[loser], dead[won], dead[loser]]
		var tip := "Try next: keep your line tighter or hit one side instead of spreading out.%s" % cta if viewer_lost else "Try next: swap one company for a tougher test.%s" % cta
		return {"head": head, "why": s, "try_next": tip}

	if close:
		var s := "It was a close fight (%d dead under %s, %d under %s)." % [dead[0], _names[0], dead[1], _names[1]]
		if not l_break.is_empty():
			s += " %s’s %s broke first at %d s." % [_names[loser], str(l_break.company), int(l_break.t)]
		return {"head": head, "why": s, "try_next": "Try next: move one company’s starting spot or timing.%s" % cta}

	return {"head": head, "why": "No single turning point stood out (%d dead under %s, %d under %s)." % [dead[0], _names[0], dead[1], _names[1]],
		"try_next": "Try next: shift one company’s starting spot or formation.%s" % cta}

func _write() -> void:
	if _result.replayed != "":
		_words(_notes, _result.replayed, "body", "mark")
		_notes.add_child(Look.divider())
	var why_info := _plain_why()
	var card := Look.panel("plate")
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	card.add_child(inner)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(4.0, 0.0)
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var win_col := "mark" if int(_game.winner) < 0 else _ink(int(_game.winner))
	bar.color = Look.col(win_col)
	inner.add_child(bar)
	var ccol := _column(inner)
	ccol.add_theme_constant_override("separation", 4)
	_words(ccol, why_info.head, "small", "mark")
	_words(ccol, why_info.why, "body", "ink")
	if why_info.try_next != "":
		_words(ccol, why_info.try_next, "small", "soft")
	if WhatIf.kept.get("clip") and _result.can_watch and not _war_end:      # see it happen, beside the reason it matters
		var see := Look.button("%s (%s)" % [WhatIf.kept.clip.label, WhatIf._at(WhatIf.kept.clip.t)], after.emit.bind("moment"))
		see.add_theme_font_size_override("font_size", Look.SIZES.small)
		see.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		ccol.add_child(see)
	_notes.add_child(card)
	if not _result.ledger.is_empty():
		_write_ledger()
	_words(_notes, "The course of battle", "head", "title")
	_notes.add_child(Look.divider())
	for entry in _entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		_notes.add_child(row)
		var date := Look.label("%d:%02d" % [entry.t / 60, entry.t % 60], "body", "mark")
		date.custom_minimum_size.x = 43
		date.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		date.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(date)
		_words(row, entry.words)
	_notes.add_child(Look.divider())
	if not _heroes.is_empty():
		_words(_notes, "Remembered", "head", "title")
		for man in _heroes:
			_words(_notes, man.words, "small", _ink(man.team))
		_notes.add_child(Look.divider())
	_words(_notes, "Predictions", "head", "title")
	for team in 2:
		var line := "%s · Not checked (no prediction)" % _names[team]
		for c: Dictionary in _result.predictions:
			if c.team == team:
				var status: String = {"TRUE": "Confirmed", "FALSE": "Failed", "TIE": "Both at once"}.get(c.status, "Not checked")
				line = "%s · %s" % [_names[team], status]
				if c.claim != "":
					line += "\n%s (%s)" % [str(c.claim).left(1).to_upper() + str(c.claim).substr(1), c.evidence]
				if c.said != "":
					line += "\nThey said: “%s”" % c.said
		_words(_notes, line, "small", _ink(team))
	var mine: Dictionary = _result.get("call", {})
	if int(mine.get("winner", -1)) >= 0 or str(mine.get("decider", "")) != "":
		var said := []
		if int(mine.winner) >= 0:
			said.append("%s to win: %s" % [_names[mine.winner], "you called it" if mine.won == mine.winner else "not so"])
		if mine.decider != "":
			said.append("%s to decide it: you judge" % str(mine.decider).capitalize())
		_words(_notes, "Your call · " + " · ".join(said), "small", "soft")
	_words(_notes, "Losses", "head", "title")
	for team in 2:
		_words(_notes, "%s · %s" % [_names[team], _losses[team]], "small", _ink(team))
	_summary_by = _words(_notes, "", "small", "mark")
	_summary_text = _words(_notes, "", "small", "ink")

# "What if?": the first battle and the latest tries, one under another so a narrow page holds them
func _write_ledger() -> void:
	_words(_notes, _result.heading, "head", "title")
	for row: Dictionary in _result.ledger:
		var entry := _column(_notes)
		entry.add_theme_constant_override("separation", 0)
		_words(entry, row.changed, "small", "ink" if row.now else "soft")
		_words(entry, row.result, "small", "mark" if row.now else "soft")
	_words(_notes, _result.note, "small", "soft")
	_notes.add_child(Look.divider())

func _write_tally() -> void:
	_words(_tally, "The full tally", "head", "title")
	_tally.add_child(Look.divider())
	if _result.siege != "":
		_words(_tally, _result.siege, "body", "mark")
	for side: Dictionary in _result.worth:
		_words(_tally, "%s · %d of %d credits in men alive, %d lost" % [side.name, side.had - side.lost, side.had, side.lost], "small")
	for line: String in _result.duel:
		_words(_tally, line)
	if _result.ceiling != "":
		_words(_tally, _result.ceiling, "small", "soft")
	_tally.add_child(Look.divider())
	for line: String in _result.story:
		_words(_tally, line, "small", "soft")

func _make_footer(page: VBoxContainer) -> void:
	_rare = []
	page.add_child(Look.divider())
	_score_label = _words(page, "", "small", "mark", HORIZONTAL_ALIGNMENT_CENTER)
	var links := HFlowContainer.new()
	links.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(links)
	_tally_button = Look.button("The full tally", func() -> void:
		_full_tally = not _full_tally
		_refresh_tally()
		_right_scroll.set_deferred("scroll_vertical", 0))
	links.add_child(_tally_button)
	_rival_button = Look.button("", func() -> void: after.emit("rivalry"))
	_rival_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_rival_button.clip_text = true
	_rival_button.custom_minimum_size.x = 216
	links.add_child(_rival_button)
	if _spread:
		var row := HFlowContainer.new()
		row.alignment = FlowContainer.ALIGNMENT_CENTER
		_choices = row
	else:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", Look.GAP.gap)
		grid.add_theme_constant_override("v_separation", Look.GAP.tight)
		_choices = grid
	page.add_child(_choices)
	# another try first: change this army, or take another. Rarer choices are small, up with the tally.
	var actions := []
	if _result.what_if and not _result.choosing:
		actions.append(["Change one decision", "tweak"])
	var turn := WhatIf.commitment()
	if not turn.is_empty() and not _war_end:
		actions.append(["Back to %s, before the last big order" % WhatIf._at(turn.t), "back"])
	if _result.what_if:
		for take: Array in _result.takes:
			actions.append([take[0], "take:%d" % take[1]])
	actions.append(["Rematch (R)", "again"])
	actions.append(["Main menu (Esc)", "menu"])
	for action: Array in actions:
		var button := Look.button(action[0], after.emit.bind(action[1]), "lead" if action == actions[0] else "plate")
		if not _spread:
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.add_theme_font_size_override("font_size", Look.SIZES.small)
		_choices.add_child(button)
	var small := [["Swap sides", "swap"], ["Watch again", "watch"]]
	for action: Array in small:
		if action[1] == "watch" and not _result.can_watch:
			continue
		var button := Look.button(action[0], after.emit.bind(action[1]))
		button.add_theme_font_size_override("font_size", Look.SIZES.small)
		button.visible = not _war_end
		links.add_child(button)
		_rare.append(button)
	_field_button = Look.button("Look at the field", to_field.emit)
	_field_button.add_theme_font_size_override("font_size", Look.SIZES.small)
	_field_button.visible = _has_field
	links.add_child(_field_button)
	if _result.usage != "":
		_words(page, _result.usage, "small", "soft", HORIZONTAL_ALIGNMENT_CENTER)
	_war_note = _words(page, "Returning to the war map…", "small", "soft", HORIZONTAL_ALIGNMENT_CENTER)

func _refresh_tally() -> void:
	_illustration.visible = _spread or not _full_tally
	_notes.visible = not _full_tally
	_tally.visible = _full_tally
	_tally_button.text = "Back to chronicle" if _full_tally else "The full tally"

func rivalry(score: String, button: String) -> void:
	_score = score
	_rival = button
	if _book:
		_refresh_actions()

# whether the battlefield behind the book can still be looked at
func field_open(yes: bool) -> void:
	_has_field = yes
	if _field_button:
		_field_button.visible = yes

func no_choice() -> void:
	_war_end = true
	if _book:
		_refresh_actions()

func _refresh_actions() -> void:
	_score_label.text = _score
	_score_label.visible = _score != ""
	_rival_button.text = _rival
	_rival_button.tooltip_text = _rival
	_rival_button.visible = _rival != ""
	_choices.visible = not _war_end
	for button in _rare:
		button.visible = not _war_end
	_war_note.visible = _war_end

func set_summary(who: String, summary: String, waiting: bool) -> void:
	if who == _summary_who and summary == _summary and waiting == _waiting:
		return
	_summary_who = who
	_summary = summary
	_waiting = waiting
	if _book:
		_refresh_summary()

func _refresh_summary() -> void:
	var has_words := _summary.strip_edges() != ""
	_summary_by.text = "In %s’s own words" % _summary_who if has_words else "%s is writing a battle summary…" % _summary_who
	_summary_by.visible = has_words or (_waiting and _summary_who != "")
	_summary_text.text = "“%s”" % _summary
	_summary_text.visible = has_words

static func _ink(team: int) -> String:
	return "red" if team == 0 else "blue"

static func _plain(raw_name: Variant) -> String:
	return str(raw_name).replace("_", " ")

class FieldDrawing extends Control:
	const SIGNS := {"break": "×", "yield": "◇", "freed": "+", "swap": "=", "stand": "✦", "end": "◎"}

	var map_name := ""
	var features: Array
	var keep: Array
	var starts: Array[Dictionary]
	var events: Array
	var half: float
	var edge: float
	var _plot: Rect2
	var _metres: Rect2
	var _labels: Array[Rect2] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x < 40 or size.y < 40:
			return
		_plot = Rect2(Vector2(18, 18), size - Vector2(36, 36))
		_metres = Rect2(-half - 4, -edge - 4, 2 * half + 8, 2 * edge + 8)
		if map_name == "meadow":
			_metres.end.y = maxf(_metres.end.y, World.stream_z(half) + 6.0)
		var sheet := Look.col("sheet")
		draw_rect(Rect2(Vector2.ZERO, size), sheet.lerp(Look.col("gold"), 0.11))
		draw_rect(Rect2(Vector2.ONE * 2, size - Vector2.ONE * 4), Look.col("plate_edge"), false, 1.0)
		draw_rect(Rect2(Vector2.ONE * 6, size - Vector2.ONE * 12), Look.col("gold", 0.8), false, 1.0)
		_ground()
		_terrain()
		_labels.clear()
		for company: Dictionary in starts:
			_company(company)
		for event: Dictionary in events:
			_mark(event)
		for company: Dictionary in starts:
			_caption(company)

	func _paper(at: Vector2) -> Vector2:
		return _plot.position + (at - _metres.position) / _metres.size * _plot.size

	func _ground() -> void:
		var rim := PackedVector2Array()
		var at := _plot.get_center()
		for i in 80:
			var t := TAU * i / 80.0
			var ray := Vector2.from_angle(t)
			var rounded := Vector2(signf(ray.x) * pow(absf(ray.x), 0.29), signf(ray.y) * pow(absf(ray.y), 0.29))
			rim.append(at + rounded * (_plot.size / 2.0) * (0.97 + sin(t * 9.0) * 0.017 + cos(t * 17.0) * 0.009))
		draw_colored_polygon(rim, Look.col("sheet").lerp(Look.col("gold"), 0.20))
		rim.append(rim[0])
		draw_polyline(rim, Look.col("soft", 0.58), 1.2, true)
		for i in range(0, 80, 2):
			var p := rim[i]
			draw_line(p, p.lerp(at, 0.045), Look.col("soft", 0.33), 1.0, true)
		# Small engraved turf strokes. The marks are decorative and use no random numbers.
		for i in 82:
			var p := Vector2(fmod(i * 0.61803399, 1.0), fmod(i * 0.41421356, 1.0))
			p = _plot.position + _plot.size * (Vector2(0.04, 0.04) + p * 0.92)
			var brown := Look.col("soft", 0.32)
			draw_polyline(PackedVector2Array([p + Vector2(-5, -2), p, p + Vector2(2, -5)]), brown, 1.0, true)
			draw_line(p + Vector2(3, 1), p + Vector2(8, -2), brown, 1.0, true)
		for corner: Vector2 in [Vector2(10, 10), Vector2(size.x - 10, 10), size - Vector2(10, 10), Vector2(10, size.y - 10)]:
			draw_set_transform(corner, PI / 4)
			draw_rect(Rect2(-3, -3, 6, 6), Look.col("mark"))
		draw_set_transform(Vector2.ZERO)

	func _terrain() -> void:
		for f: Dictionary in features:
			var at := Vector2(f.x, f.z)
			var rc := Rect2(_paper(at - Vector2(f.w, f.d) / 2.0), Vector2(f.w, f.d) / _metres.size * _plot.size)
			match str(f.kind):
				"river":
					_river(f.d / 2.0)
				"road":
					if map_name == "meadow":
						var track := PackedVector2Array()
						for i in 33:
							var z := lerpf(-edge, _metres.end.y - 4.0, i / 32.0)
							track.append(_paper(Vector2(World.road_x(z), z)))
						draw_polyline(track, Look.col("soft", 0.34), maxf(3.0, rc.size.x * 0.58), true)
						draw_polyline(track, Look.col("sheet", 0.9), maxf(1.0, rc.size.x * 0.43), true)
					else:
						draw_rect(rc, Look.col("soft", 0.16))
				"bridge", "ford":
					draw_rect(rc, Look.col("sheet", 0.84))
					draw_rect(rc, Look.col("soft", 0.55), false, 1.0)
				"house", "ruin", "wall", "tower":
					if map_name != "keep" or f.kind == "house":
						var bounds := rc.intersection(_plot)
						if bounds.size.x > 3 and bounds.size.y > 3:
							_masonry(bounds, f.kind == "house")
				"hill":
					for i in 3:
						var oval := PackedVector2Array()
						for j in 49:
							oval.append(rc.get_center() + Vector2.from_angle(TAU * j / 48.0) * rc.size * (0.46 - i * 0.09))
						draw_polyline(oval, Look.col("soft", 0.42), 1.1, true)
				"wood":
					for i in 28:
						var p := rc.position + rc.size * Vector2(fmod(i * 0.618 + 0.07, 0.95), fmod(i * 0.414 + 0.05, 0.95))
						draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 3), p + Vector2(0, -6), p + Vector2(4, 3)]), Look.col("green", 0.65))
		for piece: Dictionary in keep:
			if piece.type not in ["wall", "gate", "tower"]:
				continue
			var metres := Vector2(piece.length, 3.2 if piece.type != "tower" else piece.length)
			if absf(piece.turn) > 45.0:
				metres = Vector2(metres.y, metres.x)
			var rc := Rect2(_paper(Vector2(piece.x, piece.z) - metres / 2.0), metres / _metres.size * _plot.size)
			if piece.type == "gate":
				draw_rect(rc.grow(-1.0), Look.col("mark", 0.28))
				draw_line(rc.position, rc.end, Look.col("soft"), 1.2, true)
				draw_line(Vector2(rc.end.x, rc.position.y), Vector2(rc.position.x, rc.end.y), Look.col("soft"), 1.2, true)
			else:
				_masonry(rc, piece.type == "tower")

	func _river(width: float) -> void:
		var banks := PackedVector2Array()
		for side in [1, -1]:
			for i in 41:
				var x := lerpf(-half, half, (i if side > 0 else 40 - i) / 40.0)
				banks.append(_paper(Vector2(x, World.stream_z(x) + width * side)))
		draw_colored_polygon(banks, Look.col("sheet").lerp(Look.col("blue"), 0.34))
		banks.append(banks[0])
		draw_polyline(banks, Look.col("blue", 0.68), 1.3, true)
		for i in 12:
			var x := lerpf(-half, half, (i + 0.25) / 12.0)
			var z := World.stream_z(x) + sin(i * 3.1) * width * 0.52
			var p := _paper(Vector2(x, z))
			draw_polyline(PackedVector2Array([p, p + Vector2(5, -1.5), p + Vector2(11, 0.5)]), Look.col("blue", 0.65), 1.1, true)

	func _masonry(rc: Rect2, tower: bool) -> void:
		draw_rect(rc, Look.col("soft", 0.29))
		draw_rect(rc, Look.col("ink", 0.76), false, 1.6)
		if tower:
			draw_rect(rc.grow(-3), Look.col("ink", 0.62), false, 1.0)
		var across := rc.size.x > rc.size.y
		var long := rc.size.x if across else rc.size.y
		for i in range(5, int(long), 7):
			var p := rc.position + (Vector2(i, 1) if across else Vector2(1, i))
			draw_line(p, p + (Vector2(0, rc.size.y * 0.5) if across else Vector2(rc.size.x * 0.5, 0)), Look.col("ink", 0.52), 1.0, true)

	func _company(company: Dictionary) -> void:
		var dye := Look.col(Chronicle._ink(company.team))
		var p := _paper(company.at)
		for at: Vector2 in company.men:
			var pos := _paper(at)
			draw_circle(pos, 1.85, Color(dye, 0.77), true, -1, true)
		draw_line(p + Vector2(0, 4), p - Vector2(0, 11), dye, 1.5, true)
		draw_colored_polygon(PackedVector2Array([p - Vector2(0, 11), p + Vector2(11, -8), p - Vector2(0, 4)]), dye)
		_labels.append(Rect2(p - Vector2(4, 12), Vector2(17, 19)))

	func _caption(company: Dictionary) -> void:
		var f := Look.font("italic")
		var px := 13 if size.x < 440 else 15
		var p := _paper(company.at)
		var title: String = company.name
		var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 6.0
		var offsets: Array[Vector2] = [Vector2(-w / 2, 8), Vector2(-w / 2, -30),
			Vector2(14, -10), Vector2(-w - 7, -10), Vector2(-w / 2, 26), Vector2(-w / 2, -47),
			Vector2(16, 17), Vector2(-w - 16, 17), Vector2(16, -42), Vector2(-w - 16, -42),
			Vector2(-w / 2, 46), Vector2(-w / 2, -65)]
		for offset in offsets:
			var rc := Rect2(p + offset, Vector2(w, px + 3))
			if not _plot.encloses(rc) or _labels.any(func(other: Rect2) -> bool: return other.intersects(rc)):
				continue
			_labels.append(rc)
			draw_line(p, rc.get_center(), Look.col(Chronicle._ink(company.team), 0.38), 1.0, true)
			draw_rect(rc, Look.col("sheet", 0.96))
			draw_string(f, rc.position + Vector2(3, px - 1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Look.col(Chronicle._ink(company.team)))
			return

	func _mark(event: Dictionary) -> void:
		var origin := _paper(event.at)
		origin = origin.clamp(_plot.position + Vector2(8, 8), _plot.end - Vector2(8, 8))
		var p := origin
		var dye := Look.col(Chronicle._ink(event.team))
		for offset: Vector2 in [Vector2.ZERO, Vector2(23, -10), Vector2(-23, 10), Vector2(0, 26), Vector2(0, -26)]:
			p = (origin + offset).clamp(_plot.position + Vector2(11, 11), _plot.end - Vector2(11, 11))
			if not _labels.any(func(rc: Rect2) -> bool: return rc.grow(9).has_point(p)):
				break
		_labels.append(Rect2(p - Vector2(11, 11), Vector2(22, 22)))
		draw_line(origin, p, dye, 1.1, true)
		draw_circle(origin, 2.1, dye, true, -1, true)
		draw_circle(p, 10.5, Look.col("sheet"), true, -1, true)
		draw_circle(p, 10.5, dye, false, 1.2, true)
		var f := Look.font("body")
		var mark: String = SIGNS[event.kind]
		var w := f.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(f, p + Vector2(-w / 2.0, 5), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, dye)
