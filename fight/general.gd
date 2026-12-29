class_name General
extends RefCounted
# Who commands a side that has no player and no AI: a general of our own, free and offline. It knows only what an AI general
# is told (Command.report: its own companies, and the enemy it can see by kind and wing), sends the same orders by the same
# riders, no oftener than anyone may, and no more of them. What it adds to an army's own plan: it sends idle men to those in
# trouble, picks whom the horse goes for, stands when it shoots better, changes tired men for fresh, and doubts an early rout.
# It keeps the army together on purpose. Tried and dropped, 24 battles each, because they lost far more than they won: a company
# held in reserve, horse or foot sent wide by themselves, horse called out again, everyone thrown at one end.
# A battle watched again takes its orders from the record, so nothing here is asked twice.

const GAP := Room.ORDER_GAP
const MOST := Room.ORDER_MAX
const POINTS := ["pike", "spearman", "heavy_spear"]
const HORSE := ["horse", "lancer"]
const SHOOTS := ["archer", "crossbow", "ballista"]
const LIGHT := ["javelin", "firepot", "netman"]
const NO_FIGHTERS := ["surgeon", "carpenter", "drummer"]
const TROUBLE := ["wavering", "uneasy", "cut off", "taken in the flank", "charged in the flank"]
const TRICK := 0.12        # so few of them gone and already running: that smells

var game
var team := 0
var sent := 0
var bold := 0.5            # 0 waits for them, 1 goes at once
var last := -9.0
var busy := {}             # company -> the second until which its order is left to work
var ride := {}             # horse company -> {since, whom} it was last sent
var most := {}             # kind -> the most of them seen at one time
var told_foot := ""        # what the line was last told
var rallied := -99.0
var chasing := false
var smelt := false
var fought := 0.0          # the last second any of its men were at blows

func _init(of, whose: int) -> void:
	game = of
	team = whose
	# one general is not another: the same battle always has the same one
	bold = float(hash([of.luck_seed, whose, "general"]) % 100) / 100.0

# once a second
func tick() -> void:
	if sent >= MOST or game.battle_time() - last < GAP or game.lull.back[team]:
		return
	var o := _think(game.command.report(team))
	if o.is_empty():
		return
	last = game.battle_time()
	sent += 1
	o["by"] = "general"
	game.input_log.append({"tick": game.ticks, "side": War.SIDE[team], "kind": "order", "order_no": game.command.sent_count + 1, "data": o})
	game.command.send(team, Command.clean(o))
	if game.quick:
		print("GENERAL t=%d %s: %s %s %s %s" % [last, War.SIDE[team], o.who, o.do, o.get("target", ""), o.get("why", "")])

# ---------------------------------------------------------------- what it sees
static func _at(c: Dictionary) -> Vector2:
	return Vector2(c.side, c.ahead)

static func _part(c: Dictionary, kinds: Array) -> float:
	var n := 0.0
	var all := 0.0
	for k: String in c.kinds:
		all += c.kinds[k]
		n += c.kinds[k] if k in kinds else 0
	return n / maxf(all, 1.0)

static func _near(at: Vector2, foes: Array) -> Dictionary:
	var best := {}
	var least := INF
	for e: Dictionary in foes:
		if _at(e).distance_to(at) < least:
			least = _at(e).distance_to(at)
			best = e
	return best

func _free(c: Dictionary, now: float) -> bool:
	if busy.get(c.name, -1.0) > now:
		return false
	# the plan the army came with goes first: a company with orders still to come is left to them
	for r: Dictionary in game.command.rules[team]:
		if not r.done and (c.name in r.who or "all" in r.who or c.kinds.keys().any(func(k: String) -> bool: return k in r.who)):
			return now > 45.0
	return true

func _think(r: Dictionary) -> Dictionary:
	var now := float(r.time)
	var own: Array = r.own.filter(func(c: Dictionary) -> bool: return c.men > 0 and c.mood not in ["destroyed", "running"] and _part(c, NO_FIGHTERS) < 0.5)
	var foes: Array = r.enemy.filter(func(e: Dictionary) -> bool: return e.kind not in NO_FIGHTERS)
	if own.is_empty() or foes.is_empty():
		return {}
	var seen := {}
	var up := 0
	var running := 0.0      # by the look of them: nobody counts backs
	for e: Dictionary in foes:
		seen[e.kind] = seen.get(e.kind, 0) + e.men
		up += e.men
		running += e.men * (0.8 if e.mood == "running" else (0.4 if e.mood == "wavering" else 0.0))
	var first := 0
	for k: String in seen:
		most[k] = maxi(most.get(k, 0), seen[k])
	for k: String in most:
		first += most[k]
	var bows := own.filter(func(c: Dictionary) -> bool: return _part(c, SHOOTS) > 0.5)
	var horse := own.filter(func(c: Dictionary) -> bool: return _part(c, HORSE) > 0.5)
	var foot := own.filter(func(c: Dictionary) -> bool: return c not in bows and c not in horse)
	# at blows, not at arrows: one engine that shot all day once kept a whole army standing for ten minutes
	if (foot + horse).any(func(c: Dictionary) -> bool: return c.fighting):
		fought = now
	for what: Callable in [
		func() -> Dictionary: return _end_it(own, up, running, first, now),
		func() -> Dictionary: return _help(own, foot, foes, now),
		func() -> Dictionary: return _cover(foot, bows, foes, now),
		func() -> Dictionary: return _ride(horse, foot, foes, now),
		func() -> Dictionary: return _call_back(r.own, foes, now),
		func() -> Dictionary: return _change(foot, now),
		func() -> Dictionary: return _line(foot, bows, foes, now)]:
		var o: Dictionary = what.call()
		if not o.is_empty():
			return o
	return {}

func _told(names: Array, now: float, for_s: float, o: Dictionary) -> Dictionary:
	for n: String in names:
		busy[n] = now + for_s
	o.who = names
	return o

# ---------------------------------------------------------------- what it does about it
# they are breaking: everyone after them. But men who run before anyone has died may only be leading you on.
func _end_it(own: Array, up: int, running: float, first: int, now: float) -> Dictionary:
	if chasing or running < maxf(4.0, up * 0.4) and up - running > first * 0.3:
		return {}
	if 1.0 - float(up) / maxf(first, 1.0) < TRICK:
		if smelt:
			return {}
		smelt = true
		return _told(own.filter(func(c: Dictionary) -> bool: return not c.fighting).map(func(c: Dictionary) -> String: return c.name), now, 5.0,
			{"do": "hold", "say": "Stand! They run too soon.", "why": "Hardly one of them has fallen. They want us to follow."}) if own.any(func(c: Dictionary) -> bool: return not c.fighting) else {}
	chasing = true
	return {"who": ["all"], "do": "charge", "say": "They break! After them!", "why": "Their line is going. Now everyone counts."}

# friends hard pressed: whoever stands idle, first of all the company kept back for this
func _help(own: Array, foot: Array, foes: Array, now: float) -> Dictionary:
	for c: Dictionary in own:
		if c.mood not in TROUBLE or not c.fighting or c.men < 3:
			continue
		var idle := foot.filter(func(o: Dictionary) -> bool: return o != c and not o.fighting and o.men >= 3 and o.mood not in TROUBLE and _free(o, now))
		if idle.is_empty():
			return {}
		idle.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return _at(a).distance_to(_at(c)) < _at(b).distance_to(_at(c)))
		var e := _near(_at(c), foes)
		var who: String = idle[0].name
		return _told([who], now, 14.0, {"do": "charge", "target": e.kind, "wing": e.wing, "say": "%s, to the %s!" % [who.capitalize(), c.name], "why": "The %s are %s. You have nobody before you: go." % [c.name, c.mood]})
	return {}

# their horse is loose near the shooters: points in between
func _cover(foot: Array, bows: Array, foes: Array, now: float) -> Dictionary:
	for b: Dictionary in bows:
		for e: Dictionary in foes:
			if e.kind not in HORSE or e.men < 3 or e.mood == "running" or _at(e).distance_to(_at(b)) > 26.0:
				continue
			var points := foot.filter(func(c: Dictionary) -> bool: return _part(c, POINTS) > 0.4 and not c.fighting and _free(c, now) and _at(c).distance_to(_at(b)) < 24.0)
			if points.is_empty() or points.size() == foot.size() and foot.size() == 1:
				continue
			points.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.men < y.men)
			return _told([points[0].name], now, 25.0, {"do": "guard", "target": b.name, "say": "Points to the %s!" % b.name, "why": "Their horse is looking at my shooters."})
	return {}

# Horse goes in when the line does, not before and not after: whoever comes alone is eaten alone, and whoever waits is late
# (tried both ways). What the general adds is whom they go for.
func _ride(horse: Array, foot: Array, foes: Array, now: float) -> Dictionary:
	var gap := INF
	for c: Dictionary in foot:
		gap = minf(gap, _at(c).distance_to(_at(_near(_at(c), foes))))
	for h: Dictionary in horse:
		if not _free(h, now) or h.fighting:
			continue
		var s: Dictionary = ride.get_or_add(h.name, {"since": -99.0, "whom": ""})
		if s.since < 0.0 and gap > 30.0 and not foot.is_empty():
			continue
		var prey := _prey(h, foot, foes)
		if prey.is_empty() or prey.at.kind + prey.at.wing == s.whom and now - s.since < 25.0:
			continue
		s.merge({"since": now, "whom": prey.at.kind + prey.at.wing}, true)
		return _told([h.name], now, 8.0, {"do": "charge", "target": prey.at.kind, "wing": prey.at.wing, "say": "%s, the %s! Ride!" % [h.name.capitalize(), game.PLURAL.get(prey.at.kind, prey.at.kind)], "why": prey.why})
	return {}

# what horse should go for now, or nothing
func _prey(h: Dictionary, foot: Array, foes: Array) -> Dictionary:
	var best := {}
	var score := 0.0
	for e: Dictionary in foes:
		if e.men < 2:
			continue
		var held := foot.any(func(c: Dictionary) -> bool: return c.fighting and _at(c).distance_to(_at(e)) < 8.0)
		var points := 0
		for o: Dictionary in foes:
			if o.kind in POINTS and o.mood == "fighting on" and _at(o).distance_to(_at(e)) < 7.0:
				points += o.men
		var worth := 1.0 - _at(h).distance_to(_at(e)) * 0.02
		var why := "They stand open."
		if e.kind in SHOOTS or e.kind in LIGHT:
			worth += 1.6
			why = "Shooters with nobody before them."
		elif held:
			worth += 1.2
			why = "Our foot has them by the front. We take the back."
		elif e.kind in HORSE:
			worth -= 0.6
		else:
			worth -= 0.9      # formed foot, face to face
		if e.mood != "fighting on":
			worth += 0.4
		worth -= minf(points / maxf(h.men, 1.0), 1.5) * (0.5 if held else 1.4)
		if worth > score:
			score = worth
			best = {"at": e, "why": why}
	return best

func _call_back(all: Array, foes: Array, now: float) -> Dictionary:
	if now - rallied < 25.0:
		return {}
	var gone := 0
	for c: Dictionary in all:
		gone += c.running
	if gone < 4:
		return {}
	rallied = now
	return {"who": ["all"], "do": "rally", "say": "To me! Turn and stand!", "why": "%d men are running. Some will still listen." % gone}

# worn men out, fresh men in
func _change(foot: Array, now: float) -> Dictionary:
	for c: Dictionary in foot:
		if c.breath != "spent" or not c.fighting or c.men < 4:
			continue
		for f: Dictionary in foot:
			if f != c and not f.fighting and f.breath == "fresh" and f.men >= c.men * 0.6 and _free(f, now) and _at(f).distance_to(_at(c)) < 20.0:
				busy[f.name] = now + 20.0
				return _told([c.name], now, 20.0, {"do": "relieve", "target": f.name, "say": "Change! Fresh men forward!", "why": "The %s can hardly lift their arms." % c.name})
	return {}

# the line: stand and shoot, or go
func _line(foot: Array, bows: Array, foes: Array, now: float) -> Dictionary:
	if chasing:
		return {}
	var ours := 0.0
	var theirs := 0.0
	for b: Dictionary in bows:
		for k: String in b.kinds:
			ours += b.kinds[k] * Fight.price(k)
	for e: Dictionary in foes:
		theirs += e.men * Fight.price(e.kind) if e.kind in SHOOTS else 0
	var idle := foot.filter(func(c: Dictionary) -> bool: return not c.fighting and _free(c, now))
	if idle.is_empty():
		return {}
	var waits := now - fought
	var stand: bool = ours > theirs * 1.15 and waits < 30.0 + 30.0 * (1.0 - bold) or theirs < ours + 1.0 and bold < 0.35 and now < 25.0
	if stand:
		if told_foot != "stand":
			told_foot = "stand"
			return _told(idle.map(func(c: Dictionary) -> String: return c.name), now, 6.0,
				{"do": "hold", "say": "Stand. Let them come.", "why": "We shoot better than they do. Time is ours." if ours > theirs else "Let us see what they do first."})
		return {}
	# whoever has nothing to do goes
	var go := idle.filter(func(c: Dictionary) -> bool: return c.order not in ["advance", "charge", "own judgement", "move"])
	if go.is_empty():
		return {}
	told_foot = "go"
	return _told(go.map(func(c: Dictionary) -> String: return c.name), now, 10.0, {"do": "advance", "say": "Forward!", "why": "Waiting wins us nothing here."})
