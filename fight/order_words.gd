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

# every why a card or a tag can be given. A new why goes here, or it is not said.
const WHY := {
	"taken in the flank": "flank",
	"charged in the flank": "flank",
	"hard pressed": "pressed",
	"cut off": "cut off",
	"running": "running",
}

func _why_word(why: String) -> String:
	if WHY.has(why):
		return str(WHY[why])
	if " against " in why:
		return "pressed"
	return ""

# the alert on the news slip, while it stands
func _alert() -> Dictionary:
	if reins.game.herald == null:
		return {}
	var threat: Dictionary = reins.game.herald._threat
	return threat if typeof(threat) == TYPE_DICTIONARY else {}

func _alert_company() -> String:
	var threat := _alert()
	return "" if threat.is_empty() else str(threat.get("raw_company", ""))

func _alert_word(name: String) -> String:
	if _alert_company() != name:
		return ""
	var key := str(_alert().get("key", ""))
	if key.begins_with("cutoff"):
		return "cut off"
	if key.begins_with("bows"):
		return "unguarded"
	if key.begins_with("front"):
		return "pressed"
	if key.begins_with("flank"):
		return "flank"
	return ""

# a company the card and the tag must mark: an alarm, or the company the alert names
func _marked(name: String) -> bool:
	return reins._alarms.has(name) or (_alert_company() == name and reins._state(name) == "up")

# the one company whose tag keeps the odds and the key
func _urgent() -> String:
	var named := _alert_company()
	if named != "" and reins._state(named) == "up":
		return named
	var newest := ""
	for name: String in reins._alarms:
		if newest == "" or float(reins._alarms[name][0]) > float(reins._alarms[newest][0]):
			newest = name
	return newest

func _odds(name: String) -> String:
	if reins._alarms.has(name):
		var why := str(reins._alarms[name][1])
		if " against " in why:
			return why
	var c: Dictionary = reins.game.companies.get("%d:%s" % [reins.team, name], {})
	var up: int = int(reins._roll.get(name, {}).get("up", 0))
	if up <= 0:
		return ""
	var coming := int(c.get("coming", 0))
	if coming > 0:
		return "%d against %d" % [up, coming]      # ours first, here and everywhere
	var foes := int(c.get("near_foes", 0))
	if foes > 0:
		return "%d against %d" % [up, foes]
	return ""

# one word for the card, and for a tag in trouble. Odds stay off the card.
func _state_word(name: String) -> String:
	var how := reins._state(name)
	if how != "up":
		return how
	if reins._alarms.has(name):
		var word := _why_word(str(reins._alarms[name][1]))
		if word != "":
			return word
	var told := _alert_word(name)
	if told != "":
		return told
	return str(_doing([name])[0])

# the number in brackets; a picked or pointed tag may add the name; trouble adds one word.
# Only the most urgent tag keeps the odds and the key.
func _field_tag(name: String, named: bool) -> String:
	var tag := "[%d]" % reins._slot(name)
	if named:
		tag += " " + _nice(name)
	if _marked(name) and reins._roll[name].up:
		var word := _state_word(name)
		if name == _urgent():
			tag += " " + word
			var odds := _odds(name)
			if odds != "":
				tag += ", " + odds
			tag += " (F)"
		else:
			tag += " · " + word
	elif reins._state(name) != "up":
		tag += " · " + reins._state(name)
	if _captain_apart(name):
		tag += " · on his own"
	return tag

# the latest order this company heard, kept when that order arrived
func _last_order(name: String) -> Dictionary:
	return reins._heard_order.get(name, {})

# the captain's latest order is not the order the player last gave this company
func _captain_apart(name: String) -> bool:
	var last := _last_order(name)
	if last.is_empty() or str(last.get("by", "")) != "captain":
		return false
	var mine: Dictionary = reins._player_order.get(name, {})
	if mine.is_empty():
		return false
	return str(mine.get("do", "")) != str(last.get("do", "")) or str(mine.get("target", "")) != str(last.get("target", ""))

func _captain_charge(name: String) -> bool:
	var last := _last_order(name)
	return not last.is_empty() and str(last.get("by", "")) == "captain" and str(last.get("do", "")) == "charge"

# two short lines under the cards: who, what they do and whom they face, then who helps and since when
func _lines(paused: bool) -> Array:
	var name := _spoken()
	if name == "":
		return ["Paused" if paused else "Pick a company", ""]
	var doing := str(_doing([name])[0])
	var face := _faces(name)
	var who := _nice(name)
	if reins.picked.size() > 1 and not _marked(name):
		who = "%d companies" % reins.picked.size()
	var first := "%s: %s" % [who, doing]
	if face != "" and doing != "walking":      # a man walks somewhere, he does not walk their knights
		first = "%s: %s %s" % [who, {"standing": "facing", "running": "running from", "breaking off": "breaking off from"}.get(doing, doing), face]
	var second := _help(name)
	if reins._alarms.has(name):
		var since := maxf(0.0, float(reins._alarms[name][0]) - 4.0)
		var held := "%s since %d:%02d" % [_state_word(name).capitalize(), int(since) / 60, int(since) % 60]
		second = held if second == "" else held + ". " + second
	elif _alert_company() == name:
		var told := "Nobody near to help" if _alert_word(name) == "unguarded" else _alert_word(name).capitalize()
		second = told if second == "" else told + ". " + second
	var why_now := _why_now(name)
	if why_now != "":
		second = why_now
	if _captain_apart(name) and second == "":
		second = "On his own."
	return [first, second]

func _spoken() -> String:
	if reins.picked.size() == 1:
		return str(reins.picked.keys()[0])
	if not reins.picked.is_empty():
		for name: String in reins._group_order:
			if reins.picked.has(name) and _marked(name):
				return name
		for name: String in reins._group_order:
			if reins.picked.has(name):
				return name
	var urgent := _urgent()
	if urgent != "":
		return urgent
	return ""

# whom they are fighting or shooting, by the enemy company most of them face
func _faces(name: String) -> String:
	var prey := {}
	var ours := 0
	for u: Unit in reins.game.companies["%d:%s" % [reins.team, name]].men:
		if not u.alive() or u.safe:
			continue
		var busy: bool = u.state in ["duel", "strike", "laststand", "ride", "shoot"] or (u.target != null and u.target.alive())
		if not busy:
			continue
		var foe: Unit = u.target if u.target != null and u.target.alive() and u.target.team != u.team else null
		if foe == null:
			var near := 999.0
			for e: Unit in reins.game.men:
				if e.team == u.team or not e.alive() or e.safe or e.state == "flee":
					continue
				if not reins.game.command._seen(reins.team, e):
					continue
				var d: float = u.position.distance_to(e.position)
				if d < near:
					near = d
					foe = e
			if foe == null or near > (38.0 if u.shoots() else 8.0):
				continue
		var whom := str(foe.group)
		prey[whom] = int(prey.get(whom, 0)) + 1
		ours += 1
	var best := ""
	var most := 0
	for whom: String in prey:
		if int(prey[whom]) > most:
			most = int(prey[whom])
			best = whom
	if best == "":
		return ""
	var theirs := 0
	var kinds := {}
	var foe_co: Dictionary = reins.game.companies.get("%d:%s" % [1 - reins.team, best], {})
	for e: Unit in foe_co.get("men", []):
		if e.alive() and not e.safe and e.state != "flee":
			theirs += 1
			kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
	var kind := ""
	for k: String in kinds:
		if kind == "" or int(kinds[k]) > int(kinds[kind]):
			kind = k
	var face := "their " + str(reins.game.PLURAL.get(kind, best)).replace("_", " ")      # what they are; what their general calls them says nothing
	var up: int = int(reins._roll.get(name, {}).get("up", 0))
	var odds := _odds(name) if name == _urgent() else ""      # the tag says it too: one number for one thing
	if odds != "":
		face += ", " + odds
	elif up > 0 and theirs > 0:
		face += ", %d against %d" % [up, theirs]
	return face

func _help(name: String) -> String:
	var c: Dictionary = reins.game.companies["%d:%s" % [reins.team, name]]
	if not bool(c.get("aid", false)):
		return ""
	var at: Vector3 = c.get("aid_at", Vector3.INF)
	if at == Vector3.INF:
		return ""
	var best := ""
	var near := 999.0
	for other: String in reins._group_order:
		if other == name or reins._state(other) != "up":
			continue
		var d: float = reins._roll[other].mid.distance_to(at)
		if d < near:
			near = d
			best = other
	if best == "":
		return ""
	if near < 3.0:
		return "%s beside them" % _nice(best)
	return "%s %d m off" % [_nice(best), roundi(near)]

# the captain's reason, while it is still the reason for this company
func _why_now(name: String) -> String:
	var intent = reins.game.intent
	if intent == null:
		return ""
	var call: Dictionary = intent._callouts[reins.team]
	if call.is_empty() or float(reins.game.clock) >= float(call.get("until", 0.0)):
		return ""
	var head := str(call.get("head", ""))
	if name in head or _nice(name) in head or name.replace("_", " ") in head:
		return str(call.get("text", ""))
	return ""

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
		chunks.append("Later: " + str(later[0]) + (" · +%d more" % (later.size() - 1) if later.size() > 1 else ""))
	return "   |   ".join(chunks)
