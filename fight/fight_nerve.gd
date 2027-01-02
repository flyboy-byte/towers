class_name FightNerve extends RefCounted
# Companies: who is in them, who steps into a gap, and how their courage holds.

var game: Fight

func _init(of: Fight) -> void:
	game = of

# where each company's line is, and whether it still is one
func _muster() -> void:
	if (game.quick or game.war) and game.ticks % 300 == 0:
		var sum := []
		for u in game.men:
			sum.append([u.position if u.alive() else Vector3.ZERO, u.hp, u.morale, u.stamina, u.state, u.order, u.heard])
		var ck := hash([sum, game.command.runners.size(), game.combat.arrows.size()])
		if game.replay_checks.size() < 120:
			game.replay_checks.append({"tick": game.ticks, "hash": ck})
		if WhatIf.watching and not game._parted and WhatIf.parted(game) >= 0:
			game._parted = true
			game.hud.say(0, "", "This is no longer the battle that was fought: the replay has gone another way.", "event")
		if game.quick:
			print("CHECK ", game.ticks, " ", ck)
	if game.quick and int(game.clock * 2.0) % 40 == 0:
		var now := {}
		for u in game.men:
			var w := "%d %s %s" % [u.team, u.kind, u.state]
			if u.alive():
				now[w] = now.get(w, 0) + 1
		print("AT ", int(game.clock), " ", now)
	for c in game.companies.values():
		var up := 0
		var sum := 0.0
		for u: Unit in c.men:
			if u.alive() and not u.safe and (u.state != "flee" or u.feigning()):
				up += 1
				sum += u.position.dot(c.drawn)
		c.front = sum / maxi(up, 1)
		_dress(c)
		if not c.broken and not game.over and up <= c.men.size() * 0.35:
			c.broken = true
			c.broke_tick = game.ticks      # companies checked together broke together, whatever their order
			var fate: String = "%s's %s %s" % [game.armies[c.team].name, c.name, "cut down!" if up == 0 else "breaking!"]
			game.hud.say(c.team, "", "%s %s" % [_card(c), "cut down" if up == 0 else "breaking"], "event")
			if not game.first_break.has(c.team):
				game.first_break[c.team] = [c.name, int(game.battle_time())]
				if game.hud.chronicle:
					game.hud.chronicle.record_break(c, int(game.battle_time()))
			for team in 2:
				game.command.news(team, fate)
			for u: Unit in c.men:
				u.morale -= 0.12 * (1.2 - u.nerve)
	_hearts()
	_fall()

# Fall back: once a look, mean ground won toward home. Over when they have arrived, or gained has not grown since the last look.
func _fall() -> void:
	for c: Dictionary in game.companies.values():
		if not c.has("fall_order"):
			continue
		var n := 0
		var gained := 0.0
		var home := 0.0
		var there := true
		var heard := true
		var from: Dictionary = c.get("fall_from", {})
		var back := -1.0 if int(c.team) == 0 else 1.0      # team 0's home is -z
		for u: Unit in c.men:
			if not u.alive() or u.safe or u.state == "down" or (u.state == "flee" and not u.feigning()):
				continue
			if u.order != "fall_back":
				heard = false
				continue
			var way: Vector3 = u.goal - u.position
			way.y = 0.0
			if not game.soldier._fall_there(u, way) and not game.soldier._no_farther(u, way):
				there = false
			if u.state == "strike":
				continue      # a blow in progress cannot give ground yet
			var start: float = float(from[u]) if from.has(u) else Command.ahead(u.team, u.position.z)
			gained += start - Command.ahead(u.team, u.position.z)
			home += u.vel.z * back
			n += 1
		if n > 0:
			var mean := gained / n
			c.fall_mean = mean
			# Still turning: mean gained is negative and their feet still go toward the enemy.
			# Stopped: last look exists, feet are not going home, and they are not still turning.
			# Separation can creep the mean by less than a step while they stand; that is not giving ground.
			var turning: bool = mean < 0.0 and home / n < 0.0
			var stalled: bool = c.has("fall_gained") and not turning and home / n <= 0.0
			c.fall_gained = mean
			if heard and (there or stalled):
				_end_fall(c)
		elif heard and there:
			_end_fall(c)

func _end_fall(c: Dictionary) -> void:
	var why: String = game.soldier._fall_why(c)
	var heard: Dictionary = c.fall_order
	for u: Unit in c.men:
		if u.alive() and not u.safe and u.order == "fall_back":
			u.hold_here()
			if u.state not in ["down", "duel", "strike"]:
				u.state = "hold"
	c.erase("fall_order")
	c.erase("fall_from")
	c.erase("fall_gained")
	c.erase("fall_mean")
	c.erase("fall_no")
	if why != "":
		game.command.arrived.emit(int(c.team), heard, "ok", why)
		game.command.news(int(c.team), "%s: %s" % [c.name, why])

# More of them go for this company than it has men, and the blows have begun or are about to. Nothing is lost yet, and that is the
# point: 16 against 22 with 10 in reserve, help sent within 4 s of the first blow won 9 of 10, after 6 s 5 of 10, on "hard
# pressed" 1 of 12. Friends who stand near and do nothing are not counted in: they are the help.
static func outnumbered(c: Dictionary, up: int) -> bool:
	return up >= 4 and c.get("coming", 0) >= 5 and c.coming >= up * 1.25 and not c.broken

# Losing where it stands, though nobody is behind it yet: more of them than of us at the front, or nearly as many and hearts
# sinking. A line breaks some 15 s after the blows begin and help needs 6 s to come, so this has to be said before men waver.
# In 11 battles it came before 37 of 42 breaks, 11 s ahead, and for 2 of the 15 companies that held.
static func hard_pressed(c: Dictionary, heart: float) -> bool:
	var odds: float = c.get("near_foes", 0) / maxf(c.get("near_allies", 0) + c.get("at_hand", 0.0), 1.0)
	return c.engaged >= 2 and (odds >= 1.2 or heart < 0.62 and odds >= 0.8)

# who could have come: the nearest company of his own side still out of the fight, for the chronicle to name
func _spare(c: Dictionary) -> Dictionary:
	var best := {}
	for o: Dictionary in game.companies.values():
		if o.team != c.team or o.name == c.name or o.engaged > 0 or o.shaken > game.clock:
			continue
		var free: Array = o.men.filter(func(u: Unit) -> bool: return u.alive() and not u.safe and u.state != "flee" and not u.shoots() and u.k.get("dmg", [0, 0])[1] > 0)
		if free.size() < 4:
			continue
		var far: float = Vector2(o.mid.x - c.mid.x, o.mid.z - c.mid.z).length()
		if best.is_empty() or far < best.far:
			best = {"name": o.name, "men": free.size(), "far": far}
	return best

# After a fight the ranks are dressed. A company told to hold knows where it stood before they came; once nobody has been
# near it for three seconds its men go back there, the places in front first, so the dead leave no hole in the line.
func _dress(c: Dictionary) -> void:
	var men: Array[Unit] = []
	for u: Unit in c.men:
		if u.alive() and not u.safe and u.state not in ["flee", "laststand"] and not u.shoots():
			men.append(u)
	var posts: Array = c.get("posts", [])
	for u in men:
		if u.order != "hold" or not posts.is_empty() and u.heard > c.posts_no:
			c.posts = []       # sent somewhere, or told something new: what was before does not count
			c.met = false
			return
	if men.is_empty():
		return
	var near: bool = c.engaged > 0
	for u in men:
		near = near or game.grid.any_within(1 - c.team, u.position, 12.0)
	if posts.is_empty():
		c.posts = men.map(func(u: Unit) -> Array:
			var at := u.goal if u.state == "form" and game.clock < u.form_until else (u.post if u.post != Vector3.INF else u.position)      # still taking his place, or pushed off it by those who came after
			return [at, u.kind, at.dot(c.face)])
		c.posts_no = men.reduce(func(no: int, u: Unit) -> int: return maxi(no, u.heard), 0)
		c.posts_n = men.size()
		c.met = near or men.any(func(u: Unit) -> bool: return u.post != Vector3.INF and u.position.distance_to(u.post) > 0.7)
		c.calm = 0 if near else 4      # nobody to fear: straighten the line at once
		return
	if near:
		c.met = true
		c.calm = 0
		return
	if men.size() > c.posts_n:
		c.met = true       # one who ran has come back
	c.posts_n = men.size()
	if not c.met:
		return
	c.calm += 1
	if c.calm < 6:
		return
	c.met = false
	posts.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var left := men.duplicate()
	for post: Array in posts:
		var best: Unit = null
		var least := INF
		for u: Unit in left:
			var far: float = u.position.distance_to(post[0]) + (0.0 if u.kind == post[1] else 100.0)
			if far < least:
				least = far
				best = u
		if best == null:
			break
		left.erase(best)
		var way := best.position.distance_to(post[0])
		if way > 0.7 and way < 30.0 and not Works.between(best.position, post[0]):
			best.step = post[0]

# The man behind steps into the gap, and the man behind him into his.
func _step_up(c: Dictionary, gap: Vector3) -> void:
	for ranks in 8:
		var next: Unit = null
		var best := 2.6
		for o: Unit in c.men:
			if not o.alive() or o.safe or o.order not in ["hold", ""] or o.state not in ["hold", "wait"] or o.step != Vector3.INF or o.form in Form.NO_RANKS or o.shoots():
				continue
			var way := gap - o.position
			way.y = 0.0
			var deep: float = way.dot(c.face)
			if deep > 0.6 and way.length() < best and (way - c.face * deep).length() < 0.9:
				best = way.length()
				next = o
		if next == null:
			return
		next.step = gap
		gap = next.position

func _track() -> void:
	if game.quick or game.ticks % 60 != 0 or game.tracks.size() > 4000:
		return
	for c: Dictionary in game.companies.values():
		var n := 0
		var mid := Vector3.ZERO
		var left := 0.0
		var foe := 999.0
		var doing := {}
		for u: Unit in c.men:
			if not u.alive() or u.safe:
				continue
			n += 1
			mid += u.position
			left += u.position.distance_to(u.goal) if u.order == "move" else 0.0
			if u.target and u.target.alive():
				foe = minf(foe, u.position.distance_to(u.target.position))
			var what: String = ("walk" if u.order == "move" else "form") if u.state == "form" else ("fight" if u.state in ["duel", "strike", "laststand", "ride"] else u.state)
			doing[what] = doing.get(what, 0) + 1
		if n:
			game.tracks.append([int(game.battle_time()), War.SIDE[c.team], c.name, n, snappedf(Command.across(c.team, mid.x / n), 0.1), snappedf(Command.ahead(c.team, mid.z / n), 0.1),
				snappedf(left / n, 0.1), snappedf(foe, 0.1), doing, game.clock - c.fire < 3.0])

# A company loses heart together when it is taken in flank or rear, or is cut off
# among more enemies than friends; with friends fighting beside it, it finds it again.
func _hearts() -> void:
	_track()
	for c: Dictionary in game.companies.values():
		var sum := Vector3.ZERO
		var look := Vector3.ZERO
		var at_them := Vector3.ZERO
		var n := 0
		var engaged := 0
		var seen_allies := {}
		var seen_foes := {}
		var behind := 0      # enemies past the line, at its back
		var counted := PackedByteArray()      # men stand close: each neighbour is met many times, and counts once
		counted.resize(game.men.size())
		for u: Unit in c.men:
			if not u.alive() or u.safe or u.state == "flee":
				if not u.missed:
					u.missed = true
					_step_up(c, u.fell if u.fell != Vector3.INF else u.position)
				continue
			n += 1
			sum += u.position
			look += u.basis.z
			seen_allies[u.number] = true
			for i: int in game.grid.just(u.position, 4.0):
				if counted[i]:
					continue
				var o := game.men[i]
				if not o.alive() or o.state == "flee" or u.position.distance_squared_to(o.position) >= 16.0:
					continue
				counted[i] = 1
				if o.team == c.team:
					seen_allies[o.number] = true
				else:
					seen_foes[o.number] = true
					if c.mid != Vector3.ZERO and (o.position - c.mid).dot(c.face) < -2.0:
						behind += 1
			if u.state in ["duel", "strike", "laststand"] and u.target and u.target.alive():      # not towards a body, which may still crawl
				engaged += 1
				at_them += (u.target.position - u.position).normalized()
		c.engaged = engaged
		c.flank *= 0.85
		c.near_allies = seen_allies.size()
		c.near_foes = seen_foes.size()
		c.foes_behind = behind
		if n == 0:
			c.aid = false
			c.aid_at = Vector3.INF
			c.pressed = false
			if c.gone < 0 and not c.turn.is_empty():
				c.gone = int(game.battle_time())
			continue
		c.mid = sum / n
		# its front turns towards whom it is fighting, but not all at once
		var way: Vector3 = at_them if engaged >= 2 else look
		way.y = 0.0
		if way.length() > 0.1:
			c.face = c.face.slerp(way.normalized(), 0.08 if engaged >= 2 else 0.4).normalized()
		c.pressed = engaged >= 2 and c.near_foes > c.near_allies * 0.6
	var coming := {}      # company -> how many of them go for its men and are nearly there or there already
	for o: Unit in game.men:
		if o.alive() and not o.safe and not o.shoots() and o.state not in ["flee", "down", "yield"] and o.target and o.target.alive() and game.of.has(o.target) and o.position.distance_to(o.target.position) < 9.0:
			var whom: Dictionary = game.of[o.target]
			var key := "%d:%s" % [whom.team, whom.name]
			coming[key] = coming.get(key, 0) + 1
	for c: Dictionary in game.companies.values():
		var up_now := _up(c)
		c.coming = coming.get("%d:%s" % [c.team, c.name], 0)
		if up_now == 0:
			continue
		var behind := 0 # steady friends of other companies within 20 m who are not at blows
		var other_near := 0 # friends of other companies within 12 m
		var aid := false
		var aid_at := Vector3.INF
		var aid_d := 15.0
		for o: Dictionary in game.companies.values():
			if o.team != c.team:
				continue
			if o != c and (o.pressed or o.shaken > game.clock):
				var od: float = c.mid.distance_to(o.mid)
				if od < aid_d and (o.pressed or _up(o) > 0):
					aid = true
					aid_d = od
					aid_at = o.mid
			if o != c:
				for u: Unit in o.men:
					if not u.alive() or u.safe or u.state in ["flee", "waver"]:
						continue
					var far: float = u.position.distance_squared_to(c.mid)
					if far < 144.0:
						other_near += 1
					if far < 400.0 and u.state not in ["duel", "strike", "laststand"]:
						behind += 1
		c.at_hand = minf(behind * 0.5, 4.0)
		c.aid = aid
		c.aid_at = aid_at
		if game.siege.bold(c.team):
			pass
		elif c.engaged >= 2 and c.near_foes >= 4 and c.near_foes > c.near_allies and other_near < 3 and c.foes_behind >= maxf(3.0, up_now * 0.25):      # more of them is not enough: they must be behind
			shake(c, "cut off")
		elif c.flank >= maxf(2.5, minf(5.0, up_now * 0.2)):
			shake(c, "taken in the flank")
		elif other_near >= 6 and c.shaken > game.clock + 3.0:
			c.shaken = game.clock + 3.0

func _up(c: Dictionary) -> int:
	var n := 0
	for u: Unit in c.men:
		n += 1 if u.alive() and not u.safe and (u.state != "flee" or u.feigning()) else 0
	return n

func shake(c: Dictionary, why: String) -> void:
	var up_now := _up(c)
	if up_now == 0 or game.over:
		return
	var any_shakeable := false
	for u: Unit in c.men:
		if u.alive() and (u.state != "flee" or u.feigning()) and u.kind not in Fight.SWORN:
			any_shakeable = true
			break
	if not any_shakeable:
		return
	var fresh: bool = c.shaken <= game.clock
	c.shaken = game.clock + 8.0
	c.why = why
	if "flank" in why:
		c.get_or_add("flank_tick", game.ticks)      # for a general who foretold it
	if c.turn.is_empty():
		c.turn = {"t": int(game.battle_time()), "why": why, "up": up_now, "men": c.men.size(), "spare": _spare(c)}
	if fresh and game.clock > c.get("told", -99.0) + 20.0:
		c.told = game.clock
		var base := "%s's %s %s!" % [game.armies[c.team].name, c.name, why]
		var answers := []
		if why == "cut off":
			answers.append("open a retreat")
		if c.men.any(func(u: Unit) -> bool: return u.alive() and not game.command.rallied.has(u)):
			answers.append("rally available")
		var fate := base if answers.is_empty() else "%s (%s)" % [base, ", ".join(answers)]
		game.hud.say(c.team, "", _shake_words(c, why), "event")      # what can be done about it is for generals: a commander's own marks say it, a watcher can do nothing
		game.command.news(c.team, fate)
		game.command.news(1 - c.team, base)

func _card(c: Dictionary) -> String:
	var viewer := int(game.reins.team) if game.reins != null else -1
	return Tide.card(game, viewer, int(c.team), c.name)

func _shake_words(c: Dictionary, why: String) -> String:
	if why == "cut off":
		return "%s cut off" % _card(c)
	if why == "charged in the flank":
		return "%s charged from the side" % _card(c)
	return "%s hit from the side" % _card(c)

# sworn men keep their heart whatever happens to the others
func shaken(u: Unit) -> bool:
	return game.of.has(u) and game.of[u].shaken > game.clock and u.kind not in Fight.SWORN
