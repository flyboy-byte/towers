class_name General
extends RefCounted
# Who commands a side that has no player and no AI: a general of our own, free and offline. It knows only what an AI general
# is told (Command.report: its own companies, and the enemy it can see by kind and wing), sends the same orders by the same
# riders, no oftener than anyone may, and no more of them. What it adds to an army's own plan: it sends idle men to those in
# trouble, picks whom the horse goes for, stands when it shoots better, changes tired men for fresh, and doubts an early rout.
# Five of them (WAYS), told apart by when they commit and how they use their horse, never by stronger men.
# A battle watched again takes its orders from the record, so nothing here is asked twice.

const GAP := Room.ORDER_GAP
const MOST := Room.ORDER_MAX
const POINTS := ["pike", "spearman", "heavy_spear"]
const DREAD := ["pike", "spearman", "heavy_spear", "halberd"]      # what a horse does not come away from
const HORSE := ["horse", "lancer"]
const SHOOTS := ["archer", "crossbow", "ballista"]
const LIGHT := ["javelin", "firepot", "netman"]
const NO_FIGHTERS := ["surgeon", "carpenter", "drummer"]
const TROUBLE := ["outnumbered", "wavering", "uneasy", "cut off", "taken in the flank", "charged in the flank"]
# What each one waits for, and what he risks:
#   careful   shoots from where he stands if he shoots better, else comes on; sounds the horn at the first real losses
#   bold      waits for nothing: horse at once, the foot runs the last stretch, and he is first to believe that you are breaking
#   wide      his foot stands in your sight while his horse sets off round you; then it comes on, so that both strike together
#   stubborn  keeps his ground, horse and all: you must come to him. He helps only a neighbour, sounds no horn and is slow to chase
#   watchful  stands until you send somebody out alone or come to blows, then everyone near falls on it
# None keeps a company back: in four versions (near, early, small) that lost 3 to 5 more men a battle than it won.
const WAYS := ["careful", "bold", "wide", "stubborn", "watchful"]
# A general is known by name, and fights the same way every time. These fight as the army they bring was drawn up to; any other
# name (a lord in a war, an army of your own) gets one that stays with it.
const KNOWN := {
	"Baron Roderic": "bold", "Duke Osric": "bold", "Hrolf the Loud": "bold", "Wat the Miller": "bold", "Captain Aldith": "bold",
	"Marshal Ines": "wide", "Marshal Vane": "wide", "Captain Bramwell": "wide", "Khan Temur": "wide", "Lady Brida of the Heath": "wide",
	"Dame Osanne": "stubborn", "Stewardess Maren": "stubborn", "Sister Aldith": "stubborn", "Bailiff Corwin": "stubborn", "Warden Edric": "stubborn", "Castellan Edda": "stubborn",
	"Grey Ide of the fens": "watchful", "Master Halward": "watchful", "Warden Tamsin": "watchful",
	"Lord Fenwick": "careful", "Lady Ysolde": "careful", "Lady Aldith": "careful", "Lord Aumery": "careful"}
const ALONE := 11.0        # metres to the nearest of their own: too far to be helped in time
const HEAD_START := 6.0    # riders going round need so much longer than foot going straight
const RUN := 20.0          # from here a bold general lets his foot run
const NEIGHBOUR := 14.0    # as far as a stubborn general lets a company leave its ground to help
const BREAKS := 0.35       # so few left standing and a company is done
const LASTS := 15.0        # as long as a line stands once blows begin, for one that has not lost a man yet
const TRICK := 0.12        # so few of them gone and already running: that smells

var game
var team := 0
var sent := 0
var way := "careful"
var met := -1.0            # when the foot first came to blows
var last := -9.0
var busy := {}             # company -> the second until which its order is left to work
var helped := {}           # company in trouble -> the second until which help is under way to it
var counts := {}           # own company -> [[second, men standing], ...] these last ten seconds
var ride := {}             # horse company -> {since, whom} it was last sent
var most := {}             # kind -> the most of them seen at one time
var climbed := false       # he has looked for better ground to stand on: once is enough
var told_foot := ""        # what the line was last told
var rallied := -99.0
var chasing := false
var smelt := false
var fought := 0.0          # the last second any of its men were at blows

func _init(of, whose: int) -> void:
	game = of
	team = whose
	var name: String = of.armies[whose].name
	way = KNOWN.get(name, WAYS[hash(name) % WAYS.size()])
	for a: String in OS.get_cmdline_user_args():      # --way=wide,bold: red's and blue's, to try them
		if a.begins_with("--way="):
			way = (a.trim_prefix("--way=") + "," + way).split(",")[mini(whose, a.count(","))]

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
	_count(own, now)
	var bows := own.filter(func(c: Dictionary) -> bool: return _part(c, SHOOTS) > 0.5)
	var horse := own.filter(func(c: Dictionary) -> bool: return _part(c, HORSE) > 0.5)
	var foot := own.filter(func(c: Dictionary) -> bool: return c not in bows and c not in horse)
	# at blows, not at arrows: one engine that shot all day once kept a whole army standing for ten minutes
	if (foot + horse).any(func(c: Dictionary) -> bool: return c.fighting):
		fought = now
	if met < 0.0 and (foot.any(func(c: Dictionary) -> bool: return c.fighting) or bows.any(func(c: Dictionary) -> bool: return _set_upon(c, foes))):
		met = now
	for what: Callable in [
		func() -> Dictionary: return _end_it(own, up, running, first, now),
		func() -> Dictionary: return _help(own, foot, foes, now),
		func() -> Dictionary: return _cover(foot, bows, foes, now),
		func() -> Dictionary: return _ride(horse, foot, foes, now),
		func() -> Dictionary: return _pounce(foot, foes, now),
		func() -> Dictionary: return _strike(foot, foes, now),
		func() -> Dictionary: return _draw_off(own, up, now),
		func() -> Dictionary: return _call_back(r.own, foes, now),
		func() -> Dictionary: return _change(foot, now),
		func() -> Dictionary: return _line(foot, bows, horse, foes, now)]:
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
	if chasing or running < maxf(4.0, up * {"bold": 0.3, "stubborn": 0.6}.get(way, 0.4)) and up - running > first * 0.3:
		return {}
	if way != "bold" and 1.0 - float(up) / maxf(first, 1.0) < TRICK:
		if smelt:
			return {}
		smelt = true
		return _told(own.filter(func(c: Dictionary) -> bool: return not c.fighting).map(func(c: Dictionary) -> String: return c.name), now, 5.0,
			{"do": "hold", "say": "Stand! They run too soon.", "why": "Hardly one of them has fallen. They want us to follow."}) if own.any(func(c: Dictionary) -> bool: return not c.fighting) else {}
	chasing = true
	return {"who": ["all"], "do": "charge", "say": "They break! After them!", "why": "Their line is going. Now everyone counts."}

# Friends hard pressed: whoever stands idle and can still be there in time. Men sent to a company that is gone when they arrive
# are lost to the line they left, so a rescue nobody can reach is not begun, and nobody walks after riders. Of the rescues that
# can be made the one that matters most is made, and not the easiest one: what is lost if that company goes, and whom it would
# leave open, against how sure it is and who is sent.
func _help(own: Array, foot: Array, foes: Array, now: float) -> Dictionary:
	var best := {}
	var most_worth := 0.0
	var sure: float = {"bold": 2.0, "careful": 6.0}.get(way, 4.0)      # seconds in hand at which he stops worrying
	for c: Dictionary in own:
		if c.mood not in TROUBLE or not c.fighting or c.men < 3 or _part(c, HORSE) > 0.5 or helped.get(c.name, -1.0) > now:
			continue
		var left := _left(c, now)
		var stake := 0.0
		for k: String in c.kinds:
			stake += c.kinds[k] * Fight.price(k)
		for n: Dictionary in own:
			if n != c and not n.fighting and _part(n, SHOOTS) > 0.5 and _at(n).distance_to(_at(c)) < 14.0:
				stake *= 1.5      # with them gone the shooters stand open
				break
		for o: Dictionary in foot:
			if o == c or o.fighting or o.men < 3 or o.mood in TROUBLE or not _free(o, now) or way == "stubborn" and _at(o).distance_to(_at(c)) >= NEIGHBOUR:
				continue
			var spare := left - _walk(o, _at(o).distance_to(_at(c)))
			if spare <= 0.0:
				continue
			var worth: float = stake * minf(1.0, spare / sure) * {"fresh": 1.0, "tired": 0.8}.get(o.breath, 0.5) * minf(1.0, float(o.men) / c.men + 0.4) * (0.6 if o.order == "guard" else 1.0)
			if worth > most_worth:
				most_worth = worth
				best = {"c": c, "o": o}
	if best.is_empty():
		return {}
	var c: Dictionary = best.c
	var e := _near(_at(c), foes)
	var who: String = best.o.name
	helped[c.name] = now + 14.0
	return _told([who], now, 14.0, {"do": "charge", "target": e.kind, "wing": e.wing, "say": "%s, to the %s!" % [who.capitalize(), c.name], "why": "The %s are %s. You have nobody before you: go." % [c.name, c.mood]})

# who stands, second by second: _left goes by it
func _count(own: Array, now: float) -> void:
	for c: Dictionary in own:
		counts[c.name] = counts.get(c.name, []).filter(func(old: Array) -> bool: return now - old[0] <= 10.0) + [[now, c.men]]

# shooters with the enemy in among them, who are at blows and not at their work
func _set_upon(c: Dictionary, foes: Array) -> bool:
	return c.fighting and not foes.is_empty() and _at(_near(_at(c), foes)).distance_to(_at(c)) < 6.0

# seconds until a company breaks, if it goes on losing men as it has these last seconds
func _left(c: Dictionary, now: float) -> float:
	for old: Array in counts.get(c.name, []):
		if now - old[0] <= 8.0 and old[1] > c.men and now > old[0]:
			return maxf(0.0, c.men - c.of * BREAKS) / ((old[1] - c.men) / (now - old[0]))
	return LASTS

# seconds until these are there: the runner, then their own legs
func _walk(o: Dictionary, far: float) -> float:
	var pace := INF
	for k: String in o.kinds:
		if o.kinds[k] > 0:
			pace = minf(pace, float(Unit.KINDS[k].speed))
	return game.command._ride(team, [o.name]) + maxf(0.0, far - 3.0) / pace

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

# somebody of theirs wavers and one of ours stands idle near by
func _strike(foot: Array, foes: Array, now: float) -> Dictionary:
	if way not in ["watchful", "careful"]:
		return {}
	for e: Dictionary in foes:
		if e.mood != "wavering" or e.men < 3:
			continue
		for c: Dictionary in foot:
			if not c.fighting and c.mood not in TROUBLE and _at(c).distance_to(_at(e)) < 20.0 and _free(c, now):
				return _told([c.name], now, 14.0, {"do": "charge", "target": e.kind, "wing": e.wing, "say": "%s, now! They waver!" % c.name.capitalize(), "why": "One push and that part of their line is gone."})
	return {}

# watchful: a company of theirs that has come out by itself, before the lines have met: the two of ours that stand nearest
func _pounce(foot: Array, foes: Array, now: float) -> Dictionary:
	if way != "watchful" or met >= 0.0:
		return {}
	for e: Dictionary in foes:
		if e.men < 3 or e.kind in HORSE or foes.any(func(o: Dictionary) -> bool: return o != e and o.men >= 3 and _at(o).distance_to(_at(e)) < ALONE):
			continue
		var near := foot.filter(func(c: Dictionary) -> bool: return not c.fighting and _free(c, now) and _at(c).distance_to(_at(e)) < 26.0)
		if near.is_empty():
			continue
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _at(a).distance_to(_at(e)) < _at(b).distance_to(_at(e)))
		return _told(near.slice(0, 2).map(func(c: Dictionary) -> String: return c.name), now, 14.0,
			{"do": "charge", "target": e.kind, "wing": e.wing, "say": "Those %s are alone. Take them!" % game.PLURAL.get(e.kind, e.kind), "why": "They stand too far from their friends to be helped."})
	return {}

# Horse goes in when the foot is at blows, not before: alone it is caught and eaten. What the general adds is whom they go for.
func _ride(horse: Array, foot: Array, foes: Array, now: float) -> Dictionary:
	for h: Dictionary in horse:
		var s: Dictionary = ride.get_or_add(h.name, {"since": -99.0, "whom": ""})
		if not _free(h, now) or h.fighting:
			if s.since < 0.0:
				s.merge({"since": now, "whom": "plan"}, true)      # the plan has its own way round for them: not twice
			continue
		if way == "wide" and s.since < 0.0 and not foot.is_empty():
			s.merge({"since": now, "whom": "round"}, true)
			return _round(h, foes, now)
		if met < 0.0 and not foot.is_empty() and way != "bold":
			continue
		var prey := _prey(h, foot, foes)
		if prey.is_empty() or prey.at.kind + prey.at.wing == s.whom and now - s.since < 25.0:
			continue
		s.merge({"since": now, "whom": prey.at.kind + prey.at.wing}, true)
		return _told([h.name], now, 8.0, {"do": "charge", "target": prey.at.kind, "wing": prey.at.wing, "say": "%s, the %s! Ride!" % [h.name.capitalize(), game.PLURAL.get(prey.at.kind, prey.at.kind)], "why": prey.why})
	return {}

# round the end of their line and in from behind, by the side the riders already stand on
func _round(h: Dictionary, foes: Array, now: float) -> Dictionary:
	var mid := Vector2.ZERO
	var men := 0
	for e: Dictionary in foes:
		mid += _at(e) * e.men
		men += e.men
	mid /= maxf(men, 1.0)
	var by := 1.0 if h.side >= mid.x else -1.0
	var edge := 0.0
	for e: Dictionary in foes:
		edge = maxf(edge, (e.side - mid.x) * by)
	var wide := clampf(mid.x + by * (edge + 14.0), -40.0, 40.0)
	return _told([h.name], now, 16.0, {"do": "move", "side": roundi(wide), "ahead": roundi(mid.y + 5.0), "via": [[roundi(wide), roundi((h.ahead + mid.y) / 2.0)]], "then": "charge",
		"say": "%s, round them!" % h.name.capitalize(), "why": "Our foot will hold their eyes. We come from behind."})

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
			if o.kind in DREAD and o.mood != "running" and _at(o).distance_to(_at(e)) < 7.0:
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

# It goes badly but not yet hopelessly: back to where we began, rest, and meet them again. They may follow, or be glad of it too.
func _draw_off(own: Array, up: int, now: float) -> Dictionary:
	if way not in ["careful", "wide"] or chasing or game.lull.blown[team] or game.lull.by >= 0 or Siege.on or met < 0.0 or now - met < 12.0:
		return {}
	var ours := 0
	for c: Dictionary in own:
		ours += c.men
	if ours > game.began[team] * (0.85 if way == "careful" else 0.75) or ours < game.began[team] * 0.35 or up < ours * 1.1:
		return {}
	return {"who": ["all"], "do": "withdraw", "say": "Sound the horn! Back to our ground!", "why": "We are losing this one. Rested, we can win the next."}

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

# the line: stand, or go
func _line(foot: Array, bows: Array, horse: Array, foes: Array, now: float) -> Dictionary:
	if chasing:
		return {}
	var idle := foot.filter(func(c: Dictionary) -> bool: return not c.fighting and _free(c, now))
	if idle.is_empty():
		return {}
	var why := _waits_for(foot, bows, horse, foes, now)
	if why:
		var up := {} if way not in ["stubborn", "watchful"] else _higher(idle, idle + bows.filter(func(c: Dictionary) -> bool: return _free(c, now)), foes, now)
		if not up.is_empty():
			return up
		if told_foot != "stand":
			told_foot = "stand"
			if way in ["stubborn", "watchful"] and met < 0.0:      # these keep their riders by them too
				idle += horse.filter(func(c: Dictionary) -> bool: return not c.fighting and _free(c, now))
			return _told(idle.map(func(c: Dictionary) -> String: return c.name), now, 6.0, {"do": "hold", "say": "Stand. Let them come.", "why": why})
		return {}
	if way == "bold":      # the last stretch at a run, into them
		for c: Dictionary in idle:
			var e := _near(_at(c), foes)
			if c.order != "charge" and _at(e).distance_to(_at(c)) < RUN:
				return _told([c.name], now, 14.0, {"do": "charge", "target": e.kind, "wing": e.wing, "say": "At them!", "why": "Give them no time to think."})
	# whoever has nothing to do goes
	var go := idle.filter(func(c: Dictionary) -> bool: return c.order not in ["advance", "charge", "own judgement", "move"])
	if go.is_empty():
		return {}
	told_foot = "go"
	return _told(go.map(func(c: Dictionary) -> String: return c.name), now, 10.0, {"do": "advance", "say": "Forward!", "why": "The horse is on its way. Now they must look both ways." if way == "wide" and met < 0.0 else "Waiting wins us nothing here."})

# Whoever means to take them where he stands (not one who shoots and waits: he needs the distance) stands on the best ground he can reach before they do: the crest a few steps on instead of the slope
# below it. So a hill is worth a race, and an enemy who only waits gives it away.
const CLIMB := 0.5         # metres of height worth leaving a place for: a blow down such a slope is a tenth heavier

func _higher(idle: Array, all: Array, foes: Array, now: float) -> Dictionary:
	if climbed or met >= 0.0 or Siege.on:
		return {}
	climbed = true
	var mid := Vector2.ZERO
	var men := 0.0
	for c: Dictionary in idle:
		mid += _at(c) * c.men
		men += c.men
	mid /= men
	var foe := _near(mid, foes)
	var here := _height(mid.x, mid.y)
	var best := here + CLIMB
	var to := INF
	for step in range(1, 25):
		var y := mid.y + step
		if foe.ahead - y < step + 1.0:      # they would be there as soon as we
			break
		var h := _height(mid.x, y)
		if h > best + 0.1:
			best = h
			to = y
	if to == INF:
		return {}
	told_foot = ""
	return _told(all.map(func(c: Dictionary) -> String: return c.name), now, 4.0 + (to - mid.y) / 1.2, {"do": "move", "side": roundi(mid.x), "ahead": roundi(to), "say": "Up there, and stand!", "why": "Whoever comes at us has to climb."})

# how high the ground lies there, over the width of a company
func _height(side: float, ahead: float) -> float:
	var sum := 0.0
	for x in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		sum += World.ground(Command.across(team, side + x), ahead if team == 0 else -ahead) / 5.0
	return sum

# why the line should stay where it is, or nothing: then it goes. This is what tells one general from another at first sight.
func _waits_for(foot: Array, bows: Array, horse: Array, foes: Array, now: float) -> String:
	var waits := now - fought
	match way:
		"careful":
			var ours := 0.0
			var theirs := 0.0
			for b: Dictionary in bows:
				for k: String in b.kinds:
					ours += b.kinds[k] * Fight.price(k)
			for e: Dictionary in foes:
				theirs += e.men * Fight.price(e.kind) if e.kind in SHOOTS else 0
			return "We shoot better than they do. Time is ours." if met < 0.0 and waits < 45.0 and ours > theirs * 1.15 else ""
		"wide":
			# until the riders are well on their way round: those he sent, or those the plan he came with has yet to send in
			var out := horse.any(func(h: Dictionary) -> bool: return ride.get(h.name, {}).get("whom", "") == "round" and busy.get(h.name, -1.0) > now or not _free(h, now) and not h.fighting)
			return "Let them look at us. The horse is on its way round." if met < 0.0 and waits < HEAD_START and out else ""
		"stubborn":
			# he stands though it costs him, but not for ever: bled from afar, or left alone, he goes too
			var up := 0
			for c: Dictionary in foot + bows + horse:
				up += c.men
			return "This is our ground. They must come to us." if waits < 60.0 and (met >= 0.0 or up > game.began[team] * 0.85) else ""
		"watchful":
			return "Wait. They will make a mistake." if met < 0.0 and waits < 45.0 else ""
	return ""
