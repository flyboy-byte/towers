class_name OrderWords extends RefCounted
# Companies and orders as a person would say them.

var reins: Reins

func _init(of: Reins) -> void:
	reins = of

# the company as its button, banner and messages call it
func _title(name: String) -> String:
	var at := reins._slot(name)
	return "[%d] %s" % [at, _nice(name)] if at <= 9 else _nice(name)

func _tag_of(name: String) -> String:
	var r: Dictionary = reins._roll[name]
	match reins._state(name):
		"running": return "%s · %d running" % [_title(name), r.running]
		"held": return "%s · %d held" % [_title(name), r.held]
	return "%s · %d" % [_title(name), r.up]

# a company as he would say it: "Halberd", and "Halberd 2" only if there is more than one
func _nice(name: String) -> String:
	var at := name.rfind(" ")
	if at > 0 and name.substr(at + 1).is_valid_int():
		var base := name.left(at)
		if reins._group_order.filter(func(n: String) -> bool: return n == base or n.begins_with(base + " ")).size() == 1:
			name = base
		if reins.game.PLURAL.has(base.replace(" ", "_")):
			name = str(reins.game.PLURAL[base.replace(" ", "_")]) + name.substr(base.length())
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
	var pressed := 0
	var fire := false
	for name: String in names:
		var c: Dictionary = reins.game.companies["%d:%s" % [reins.team, name]]
		fire = fire or reins.game.clock - float(c.fire) < 3.0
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
				if u.target and u.target.alive() and u.position.distance_to(u.target.position) < 4.0:
					pressed += 1
			elif u.state == "shoot":
				count.shooting += 1
			elif u.order in ["charge", "advance"]:
				count.attacking += 1
	var most := "standing"
	for what: String in [["running", 2], ["fighting", 4], ["walking", 3], ["attacking", 3], ["shooting", 3]].filter(func(w: Array) -> bool: return count[w[0]] * w[1] > n).map(func(w: Array) -> String: return w[0]).slice(0, 1):
		most = what
	if most == "walking" and pressed * 3 > count.walking:
		most = "breaking off"
	return [most, left / maxf(1.0, count.walking), fire]

func _fmt_when(w: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in w:
		match key:
			"time": parts.append("in %d s" % maxi(0, roundi(float(w.time) - reins.game.battle_time())))
			"enemy_within": parts.append("when an enemy is within %d m" % int(w.enemy_within))
			"enemy_wavering": parts.append("when they waver")
			"losses": parts.append("when %d%% are lost" % roundi(float(w.losses) * 100.0))
			"arrived": parts.append("once they arrive")
			"way_open": parts.append("when a way in opens")
	return ", ".join(parts)

func _fmt_order(o: Dictionary) -> String:
	var form := str(o.get("form", ""))
	var shape: String = Reins.FORM_INFO[form][0].to_lower() if Reins.FORM_INFO.has(form) else ""
	var target := str(o.get("target", ""))
	var act := str(o.get("do", "")).replace("_", " ")
	match str(o.get("do", "")):
		"move": act = ("go there, then attack the %s" % reins.game.PLURAL.get(o.target, o.target) if str(o.get("target", "")) != "" else "go round, then attack") if o.get("then", "") != "" else ("take that line" if o.has("turn") else "go there as they stand" if o.get("keep", false) else ("go there: %s" % shape if shape else "go there"))
		"hold": act = "form up: %s" % shape if shape else "stand and hold"
		"charge":
			act = ("go round and " if o.has("via") else "") + "attack " + ("whoever is nearest" if target == "" else "the %s%s" % [reins.game.PLURAL.get(target, target), " on the " + str(o.wing) if o.get("wing", "") in ["left", "right"] else ""])
		"advance": act = "walk forward and fight"
		"skirmish": act = "shoot and keep away"
		"rally": act = "come back and stand"
		"guard": act = "guard %s" % _nice(target)
		"relieve": act = "change places with %s" % _nice(target)
		"join": act = "join %s" % _nice(target)
	var who := _list(_words(o.get("who", ["all"])))
	if reins.everyone and not reins._own.is_empty() and "all" not in _words(o.get("who", ["all"])):
		who = "Main body"
	var w = o.get("when", {})
	return "%s: %s%s" % [who, act, " (%s)" % _fmt_when(w) if typeof(w) == TYPE_DICTIONARY and not w.is_empty() else ""]

func _words(who: Variant) -> Array:
	return who if typeof(who) == TYPE_ARRAY else [who]

func _short(list: Array) -> String:
	return " · ".join(list.slice(0, 3)) + (" · +%d more" % (list.size() - 3) if list.size() > 3 else "")

func _waiting_text() -> String:
	var chunks: Array = []
	if reins._wait:
		var q: Array = []
		for o: Dictionary in reins._wait:
			q.append(_fmt_order(o))
		chunks.append("Next: " + _short(q))
	var later: Array = []
	for r: Dictionary in reins.game.command.rules[reins.team]:
		if not r.get("done", false):
			later.append(_fmt_order(r))
	if later and reins._options.visible:
		chunks.append("Later: " + _short(later))
	return "   |   ".join(chunks)
