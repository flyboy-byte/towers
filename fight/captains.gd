class_name Captains extends General
# Every company has a captain. The general, a person or an AI, gives a few orders; the captain carries each one out, and when it
# is done he does not wait to be told again: he goes to a neighbour in trouble, puts his points between horse and the bowmen,
# rides at shooters nobody guards, hits whoever wavers, brings his bows within reach. What he never does is decide the battle:
# he does not send the line forward, sound the horn, or touch a company that was given a line to stand on or told to hold, guard, fall back or keep away.
# Both sides have them. The computer's own general does this work itself.

const NEAR := 24.0      # as far as a company on foot leaves the ground it was sent to

var bound := {}         # company -> the general's last order to it, which comes first

func _init(of, whose: int) -> void:
	super(of, whose)
	way = "watchful"
	game.command.sent.connect(_on_sent)

# sent somewhere, got there, and free to act: nobody told him to stay
func has_choice(name: String) -> bool:
	return bound.get(name, "") == "move" and _free({"name": name, "fighting": false, "order": "hold", "kinds": {}}, game.battle_time())

func _on_sent(t: int, o: Dictionary) -> void:
	if t != team or o.do in ["rally", "relieve", "join", "withdraw"] or o.get("by", "") == "captain":
		return
	for c: Dictionary in game.companies.values():
		if c.team == team and c.men.any(func(u: Unit) -> bool: return game.command.listens(u, o.who)):
			# how they stand at the start is where they wait for the battle, not an order to watch it
			var does: String = "place" if Command.opening(o) and o.do in ["hold", "skirmish"] else o.do
			if o.do == "move" and (o.width > 0.0 or o.get("stand", false)) and o.then == "":
				does = "line"      # he drew the very line they are to stand on: they hold it
			bound[c.name] = does
			busy.erase(c.name)

func tick() -> void:
	if game.lull.back[team] or game.battle_time() < 3.0:
		return
	var o := _think(game.command.report(team))
	if o.is_empty():
		return
	o.by = "captain"
	game.input_log.append({"tick": game.ticks, "side": War.SIDE[team], "kind": "order", "order_no": game.command.sent_count + 1, "data": o})
	var plain := Command.clean(o)
	plain.by = "captain"
	game.command.send(team, plain)
	game.command.news(team, "%s, on his own: %s" % [", ".join(o.who), o.why])

func _free(c: Dictionary, now: float) -> bool:
	if busy.get(c.name, -1.0) > now or c.fighting:
		return false
	for r: Array in game.command.runners:      # a word from the general is on its way to them
		if r[1] == team and _meant(c, r[2].who):
			return false
	for r: Dictionary in game.command.rules[team]:
		if not r.done and _meant(c, r.who):
			return false
	match bound.get(c.name, ""):
		"", "place": return true
		"move": return c.order != "move"          # they are there
		"charge": return c.order != "charge" or _lost(c)
		"advance", "feign": return c.order not in ["advance", "feign"]
	return false

# is any man of this company named, by the company's name, his kind, his wing or his number?
func _meant(c: Dictionary, who: Array) -> bool:
	return game.companies["%d:%s" % [team, c.name]].men.any(func(u: Unit) -> bool: return u.alive() and game.command.listens(u, who))

# those he was sent after are dead or gone
func _lost(c: Dictionary) -> bool:
	for u: Unit in game.companies["%d:%s" % [team, c.name]].men:
		if u.alive() and u.prey != "":
			return not game.companies["%d:%s" % [1 - team, u.prey]].men.any(func(e: Unit) -> bool: return e.alive() and not e.safe and e.state != "flee")
	return false

func _think(r: Dictionary) -> Dictionary:
	var now := float(r.time)
	var own: Array = r.own.filter(func(c: Dictionary) -> bool: return c.men > 0 and c.mood not in ["destroyed", "running"] and _part(c, NO_FIGHTERS) < 0.5)
	var foes: Array = r.enemy.filter(func(e: Dictionary) -> bool: return e.kind not in NO_FIGHTERS and e.mood != "running")
	if own.is_empty() or foes.is_empty():
		return {}
	_count(own, now)
	var bows := own.filter(func(c: Dictionary) -> bool: return _part(c, SHOOTS) > 0.5)
	var horse := own.filter(func(c: Dictionary) -> bool: return _part(c, HORSE) > 0.5)
	var foot := own.filter(func(c: Dictionary) -> bool: return c not in bows and c not in horse)
	if met < 0.0 and own.any(func(c: Dictionary) -> bool: return c.fighting and c not in bows):
		met = now
	for what: Callable in [
		func() -> Dictionary: return _help(own, foot.filter(func(c: Dictionary) -> bool: return _within(c, own)), foes, now),
		func() -> Dictionary: return _cover(foot, bows, foes, now),
		func() -> Dictionary: return _ride(horse, foot, foes, now),
		func() -> Dictionary: return _strike(foot, foes, now),
		func() -> Dictionary: return _join_in(foot, own, foes, now),
		func() -> Dictionary: return _in_reach(bows, foes, now)]:
		var o: Dictionary = what.call()
		if not o.is_empty():
			return o
	return {}

# is anybody of ours in trouble near enough for him to go?
func _within(c: Dictionary, own: Array) -> bool:
	return own.any(func(o: Dictionary) -> bool: return o != c and o.fighting and o.mood in TROUBLE and _at(o).distance_to(_at(c)) < NEAR + 10.0)

# The foot beside them is at blows and they have nobody before them: in at the side of it. Not for skirmishers or riders, who
# come and go: a line that follows those is pulled apart. Shooters the enemy has got in among are another matter.
func _join_in(foot: Array, own: Array, foes: Array, now: float) -> Dictionary:
	for c: Dictionary in foot:
		if not _free(c, now) or c.mood in TROUBLE:
			continue
		for o: Dictionary in own:
			if o == c or not o.fighting or _part(o, LIGHT + HORSE) > 0.5 or _part(o, SHOOTS) > 0.5 and not _set_upon(o, foes) or _at(o).distance_to(_at(c)) > NEAR:
				continue
			var e := _near(_at(o), foes)
			if _at(e).distance_to(_at(c)) < NEAR + 6.0:
				return _told([c.name], now, 14.0, {"do": "charge", "target": e.kind, "wing": e.wing, "say": "", "why": "%s is at blows beside us, we go in with them" % o.name})
	return {}

# bows that reach nobody, once the armies have met
func _in_reach(bows: Array, foes: Array, now: float) -> Dictionary:
	if met < 0.0:
		return {}
	for b: Dictionary in bows:
		if _part(b, ["ballista"]) > 0.5 or not _free(b, now):
			continue
		var e := _near(_at(b), foes)
		if _at(e).distance_to(_at(b)) > 40.0:
			return _told([b.name], now, 12.0, {"do": "charge", "target": e.kind, "wing": e.wing, "say": "", "why": "nobody in reach from here, we go nearer"})
	return {}
