class_name Tide extends RefCounted
# How the day is going, told once when it changes and to everybody alike: help that came while there was still somebody to help,
# the lead changing hands, an army down to its last quarter or with no whole company left, the last man. It only looks on: no dice, nothing written on a man
# or a company. It says what was seen and in what order, never that one thing caused another, for the game cannot know that.

const APART := 7.0       # battle seconds between two of them, so that the first can be read
const STALE := 6.0       # one that had to wait longer than this is for the chronicle only
const AHEAD := 1.25      # the men still standing are worth so much more than theirs: a lead anybody can see
const COMPANY := 5       # fewer men than this were never a company: an engine, a surgeon
const STOOD := 5.0       # so long after help came they must still stand before anybody calls it help

var turns: Array[Dictionary] = []      # {t, kind, team, at, a, b, n, m}: what happened, in order
var by := {}             # company -> the enemy company beside or behind it when it was taken at a disadvantage
var _taken := {}
var _met := false
var _behind := [-1, -1]  # when each side was last seen clearly behind
var _need := {}          # company losing where it stands -> {at, far: friends who were not there}
var _came := {}          # company -> {t, who}
var _helped := 0
var _ran := {}           # company -> true while it only pretends to run
var _gone := [false, false]
var _alone := [false, false]
var _wait: Array[Dictionary] = []
var _said := -99.0

# twice a second. viewer: the side whose player is told, or -1 for those who only watch
func tick(game: Node, viewer: int) -> void:
	var now: float = game.battle_time()
	var up := [0, 0]
	var worth := [0.0, 0.0]
	var last: Array = [null, null]
	for u: Unit in game.men:
		if _fit(u):
			up[u.team] += 1
			worth[u.team] += Fight.price(u.kind)
			last[u.team] = u
	var whole := [0, 0]
	var had := [0, 0]
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.engaged >= 2:
			_met = true
		if not c.turn.is_empty() and not _taken.has(key):
			_taken[key] = true
			by[key] = _beside(game, c)
		if c.men.size() >= COMPANY:
			had[c.team] += 1
			whole[c.team] += 0 if c.broken else 1
	if not _met:
		return
	_help(game, now)
	_feints(game, now)
	for team in 2:
		var foe := 1 - team
		if worth[team] * AHEAD <= worth[foe]:
			_behind[team] = int(now)
		elif worth[team] >= worth[foe] * AHEAD and _behind[team] >= 0 and up[foe] > 0:
			_add(game, now, {"kind": "reversal", "team": team, "at": _middle(game, team), "since": _behind[team], "n": up[team], "m": up[foe]})
			_behind = [-1, -1]
		var few: bool = up[team] * 4 <= game.began[team] and up[team] * 3 <= up[foe] and game.began[team] >= 10
		if (had[team] and whole[team] == 0 or few) and not _gone[team] and up[team] > 1 and up[foe] > 0:
			_gone[team] = true
			_add(game, now, {"kind": "collapse", "team": team, "at": _middle(game, team), "n": up[team], "m": up[foe], "of": game.began[team], "whole": whole[team] > 0, "both": whole[foe] == 0 and had[foe] > 0 and whole[team] == 0})
		if up[team] == 1 and up[foe] >= COMPANY and not _alone[team] and game.began[team] >= 10:
			_alone[team] = true
			var man: Unit = last[team]
			_add(game, now, {"kind": "alone", "team": team, "at": man.position, "man": man, "a": Heroes.name_of(game, man), "b": "at the ballista" if man.kind == "ballista" else Unit.KINDS[man.kind].label.to_lower(), "m": up[foe]})
	_tell(game, now, viewer)

func _add(game: Node, now: float, what: Dictionary) -> void:
	what["t"] = int(now)
	what["clock"] = now
	turns.append(what)
	_wait.append(what)
	if game.quick:
		print("TURN %d:%02d %s %s" % [int(now) / 60, int(now) % 60, what.kind, words(game, what, -1)])

func _tell(game: Node, now: float, viewer: int) -> void:
	_wait = _wait.filter(func(w: Dictionary) -> bool: return now - w.clock <= STALE)
	if _wait.is_empty() or now - _said < APART:
		return
	# running past it on the way to somewhere else, or a moment shown with captions of its own
	if not WhatIf.clip.is_empty() or game.replay and game.replay.seeking(game):
		_wait.clear()
		return
	_wait.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _rank(x) > _rank(y))
	var w: Dictionary = _wait.pop_front()
	_said = now
	game.hud.say_turning_point(words(game, w, viewer), int(w.team), w.at)
	game.cam.turning(w.kind, w.at, int(w.team), game.clock)
	game.fx.sound({"relief": "rally", "reversal": "horn", "collapse": "roar", "feint": "horn", "alone": "shaken"}[w.kind], w.at)

# is there room for one more line at the top of the screen? If so it is taken
func room(now: float) -> bool:
	if now - _said < APART:
		return false
	_said = now
	return true

static func _rank(w: Dictionary) -> int:
	return ["alone", "feint", "relief", "collapse", "reversal"].find(w.kind)

# the one worth remembering when all is over: the lead changing hands before help that came in time
func best(won: int) -> Dictionary:
	var top := {}
	for w: Dictionary in turns:
		if w.kind in ["relief", "reversal"] and w.team == won and (top.is_empty() or _rank(w) > _rank(top)):
			top = w
	return top

# own company '[2] Archers', the player's enemy 'Their horsemen', nobody's side 'Baron Roderic's horsemen'
static func card(game: Node, viewer: int, team: int, raw_name: Variant) -> String:
	var name := str(raw_name)
	var plain := name.replace("_", " ")
	if viewer >= 0 and viewer == team and game.reins != null and int(game.reins.team) == team:
		var nice: String = game.reins.wording._nice(name)
		var at: int = game.reins._slot(name)
		if at >= 1 and at <= 9:
			return "[%d] %s" % [at, nice]
		return nice
	if viewer >= 0 and viewer != team:
		return "Their %s" % plain
	return "%s's %s" % [game.armies[team].name, plain]

static func whose(game: Node, viewer: int, team: int, name := "") -> String:
	var who := "%s’s" % game.armies[team].name if viewer < 0 else ("your" if viewer == team else "their")
	return who + (" " + name.replace("_", " ") if name != "" else "")

# "the riders were", "the wall was"
static func was(name: String) -> String:
	return "were" if name.ends_with("s") or name.get_slice(" ", name.get_slice_count(" ") - 1) in ["foot", "horse", "men", "footmen", "horsemen"] else "was"

static func big(words_: String) -> String:
	return words_.left(1).to_upper() + words_.substr(1)

static func words(game: Node, w: Dictionary, viewer: int) -> String:
	var team := int(w.team)
	var side: String = game.armies[team].name if viewer < 0 else ("You" if viewer == team else "They")
	var many: bool = viewer >= 0      # "you have", "they have", but "Marshal Ines has"
	match str(w.kind):
		"relief":
			var held := "%s %s losing ground to more men." % [big(card(game, viewer, team, w.a)), was(str(w.a))]
			var beside := card(game, viewer, team, w.b)
			if beside.begins_with("Their "):
				beside = "their " + beside.substr(6)
			return "%s Then %s came up beside them, and they still stand." % [held, beside]
		"feint":
			return "%s turn about. They only pretended to run." % big(card(game, viewer, team, w.a))
		"reversal":
			return "The day has turned. %s %s behind at %d:%02d and %s ahead now: %d standing against %d." % [side, "were" if many else "was", w.since / 60, w.since % 60, "are" if many else "is", w.n, w.m]
		"collapse":
			if w.whole:
				return "%s %s %d of %d men left, against %d." % [side, "have" if many else "has", w.n, w.of, w.m]
			if w.both:
				return "Neither army has a whole company left: %d men against %d." % [w.n, w.m]
			return "%s %s no whole company left. %d fight on, against %d." % [side, "have" if many else "has", w.n, w.m]
		"alone":
			return "%s, %s, is the last of %s men, alone against %d." % [w.a, w.b, whose(game, viewer, team), w.m]
	return ""

# A company losing where it stands, a friend who was not there and then is, and five seconds later it still stands and the
# numbers round it no longer tell against it.
func _help(game: Node, now: float) -> void:
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if c.men.size() < COMPANY or c.broken or c.engaged < 2 and not _came.has(key):
			_need.erase(key)
			_came.erase(key)
			continue
		if _came.has(key):
			if now - _came[key].t < STOOD:
				continue
			if _helped < 2 and c.near_foes <= c.near_allies and c.shaken <= game.clock:
				_helped += 1
				_add(game, now, {"kind": "relief", "team": c.team, "at": c.mid, "a": c.name, "b": _came[key].who})
			_came.erase(key)
			_need.erase(key)
			continue
		if not _need.has(key):
			if c.near_foes >= c.near_allies * 1.2 or c.shaken > game.clock:
				var far := {}
				for other: String in game.companies:
					var o: Dictionary = game.companies[other]
					if other != key and o.team == c.team and o.men.size() >= COMPANY and not o.broken and o.engaged == 0 and o.mid.distance_to(c.mid) > 10.0:
						far[other] = true
				_need[key] = {"at": now, "far": far}
			continue
		if now - _need[key].at > 25.0:
			_need.erase(key)      # that was another fight
			continue
		for other: String in _need[key].far:
			var o: Dictionary = game.companies[other]
			if o.engaged >= 2 and o.mid.distance_to(c.mid) < 9.0:
				_came[key] = {"t": now, "who": o.name}
				break

# A company that ran on purpose and now turns on whoever followed. Until then nobody is told: it looks like running, as it should.
func _feints(game: Node, now: float) -> void:
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		var up := 0
		var pretend := 0
		for u: Unit in c.men:
			if _fit(u):
				up += 1
				pretend += 1 if u.feigning() else 0
		if up >= COMPANY and pretend * 2 > up:
			_ran[key] = true
		elif _ran.has(key) and pretend == 0:
			_ran.erase(key)
			if up >= COMPANY and not c.broken:
				_add(game, now, {"kind": "feint", "team": c.team, "at": c.mid, "a": c.name})

static func _fit(u: Unit) -> bool:
	return u.alive() and not u.safe and (u.state != "flee" or u.feigning()) and u.state != "yield"

static func _middle(game: Node, team: int) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for u: Unit in game.men:
		if u.team == team and _fit(u):
			sum += u.position
			n += 1
	return sum / maxi(1, n)

# which enemy company has most men within reach of this one and not in front of it
static func _beside(game: Node, c: Dictionary) -> String:
	var n := {}
	for u: Unit in game.men:
		if u.team == c.team or not _fit(u):
			continue
		var to: Vector3 = u.position - c.mid
		to.y = 0.0
		if to.length() < 9.0 and to.normalized().dot(c.face) < 0.5:
			n[u.group] = n.get(u.group, 0) + 1
	var top := ""
	for who: String in n:
		if n[who] >= 3 and (top == "" or n[who] > n[top]):
			top = who
	return top
