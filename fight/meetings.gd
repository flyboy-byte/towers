class_name Meetings extends RefCounted
# What happened the last time you met a general, so that he can be greeted as somebody you know. Only battles a person commanded
# count, only what the game saw goes in, and nothing in it changes how anybody fights. It stays on this computer.

const KEPT := "user://meetings.json"
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

static var _all: Variant = null      # rival -> {met, won, day, field, how: 1 won, 0 lost, -1 neither, what: {side, company, why, t}}
static var latest := ""              # whom he fought last since the game was opened

static func _read() -> Dictionary:
	if typeof(_all) != TYPE_DICTIONARY:
		_all = JSON.parse_string(FileAccess.get_file_as_string(KEPT)) if FileAccess.file_exists(KEPT) else {}
		if typeof(_all) != TYPE_DICTIONARY:
			_all = {}
	return _all

static func counts(game: Node) -> bool:
	return game.reins != null and not (game.quick or game.auto or game.drill or WhatIf.on or Fight.realm or Relief.on or Rivalry.round_no > 0)

static func _key(game: Node, team: int) -> String:
	var arms := str(game.war.arms.get(War.SIDE[team], "")) if game.war else ""
	return arms if arms != "" else str(game.armies[team].name)

static func with(game: Node, team: int) -> Dictionary:
	var m: Variant = _read().get(_key(game, team), {})
	return m if typeof(m) == TYPE_DICTIONARY and m.has("day") else {}

static func record(game: Node, won: int, blow: Dictionary) -> void:
	if not counts(game):
		return
	var me: int = game.reins.team
	var key := _key(game, 1 - me)
	var m := with(game, 1 - me)
	var day := Time.get_date_dict_from_system()
	var now := {"met": int(m.get("met", 0)) + 1, "won": int(m.get("won", 0)) + (1 if won == me else 0), "day": "%d %s" % [day.day, MONTHS[day.month - 1]],
		"field": str(World.map).replace("_", " "), "how": -1 if won < 0 else (1 if won == me else 0)}
	if not blow.is_empty():
		now["what"] = {"mine": blow.team == me, "company": str(blow.company), "why": str(blow.why), "t": int(blow.t)}
	_read()[key] = now
	latest = key
	var f := FileAccess.open(KEPT, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_all))

# "you" is the player. he: in the rival's own mouth
static func words(m: Dictionary, he: bool) -> String:
	var out := "%s, the %s." % [m.day, m.field]
	var what: Variant = m.get("what")
	if typeof(what) == TYPE_DICTIONARY and what.has("company"):
		var whose := ("Your" if what.mine else "My") if he else ("Your" if what.mine else "Their")
		out += " %s %s %s %s at %d:%02d," % [whose, what.company, Tide.was(what.company), what.why, int(what.t) / 60, int(what.t) % 60]
	else:
		out += " We fought it out," if he else " You fought it out,"
	match int(m.how):
		1: return out + (" and the day was yours." if he else " and you won.")
		0: return out + (" and the day was mine." if he else " and you lost.")
	return out + " and neither of us won." if he else out + " and neither won."

# is this side led by one of the computer's own generals, and not by somebody with captains under him
static func own(game: Node, team: int) -> bool:
	return game.generals[team] != null and not game.generals[team] is Captains

# As the battle begins. The computer's own generals say it themselves; for an AI of somebody's the game says it: we do not put words in its mouth.
static func greet(game: Node) -> void:
	if not counts(game):
		return
	var foe: int = 1 - game.reins.team
	var m := with(game, foe)
	if m.is_empty():
		return
	if own(game, foe):
		game.hud.say(foe, game.armies[foe].name, words(m, true), "parley")
	else:
		game.hud.say(foe, "", "You have met %s before. %s" % [game.armies[foe].name, words(m, false)], "event")

# one line for the end book, or ""
static func tally(game: Node) -> String:
	if not counts(game):
		return ""
	var m := with(game, 1 - game.reins.team)
	if int(m.get("met", 0)) < 2:
		return ""
	return "You have met %s %d times and won %d." % [game.armies[1 - game.reins.team].name, m.met, m.won]
