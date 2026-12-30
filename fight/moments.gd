class_name Moments extends RefCounted
# What a watcher could have seen happen to a company before it wavered: arrows from the side, a charge in the flank. It only
# looks on; nothing here reaches the battle. After it the end screen can show the best of them again (WhatIf.show): the captions
# name what was seen, in order, and each appears only if the replay sees it too. None of them says that one thing caused another.

const LOOK := 360            # ticks before the wavering in which something counts as leading up to it
const ENOUGH := 4            # so many arrows from the side are worth a word

var game: Fight
var hits: Array = []         # [tick, shooters, struck] of arrows that came past the front of a line
var seen := {}               # what happened -> the tick
var _up := {}                # company -> men standing when it wavered
var clip := {}               # the one being shown
var _told := 0
var _closing := false

func _init(of: Fight) -> void:
	game = of
	game.combat.shot.connect(_on_shot)

func _on_shot(by: Unit, v: Unit, from: Vector3) -> void:
	if by.team == v.team:
		return
	var c: Dictionary = game.companies.get("%d:%s" % [v.team, v.group], {})
	var way := Vector2(from.x - v.position.x, from.z - v.position.z).normalized()
	if c.is_empty() or c.face == Vector3.ZERO or Vector2(c.face.x, c.face.z).normalized().dot(way) > 0.5:
		return
	hits.append([game.ticks, "%d:%s" % [by.team, by.group], "%d:%s" % [v.team, v.group]])

# twice a second
func tick() -> void:
	for key: String in game.companies:
		var c: Dictionary = game.companies[key]
		if not c.turn.is_empty():
			seen.get_or_add("turn " + key, game.ticks)
		if c.broken:
			seen.get_or_add("broke " + key, game.ticks)
		if seen.has("waver " + key):
			continue
		var up := 0
		var shy := 0
		for u: Unit in c.men:
			if u.alive() and not u.safe and not u.feigning():
				up += 1
				shy += 1 if u.state in ["waver", "flee"] else 0
		if shy >= 3 and shy >= up * 0.25:
			seen["waver " + key] = game.ticks
			_up[key] = up
		elif c.men.size() >= 6 and up <= c.men.size() * 0.67 and not seen.has("third " + key):      # some never waver: they fall where they stand
			seen["third " + key] = game.ticks
			_up[key] = up

func _name(key: String) -> String:
	var kind: String = game.companies[key].men[0].kind
	return "%s’s %s" % [game.armies[int(key.left(1))].name, game.PLURAL.get(kind, kind)]

# the moment most worth seeing again, as plain data, or {}
func best() -> Dictionary:
	var top := {}
	for what: String in seen:
		var fell := what.begins_with("third ")
		if not fell and not what.begins_with("waver "):
			continue
		var key := what.substr(6)
		if fell and seen.has("waver " + key):
			continue
		var at: int = seen[what]
		var by := {}      # shooters -> [arrows from the side, the first of them]
		for h: Array in hits:
			if h[2] == key and h[0] <= at and h[0] > at - LOOK:
				var b: Array = by.get_or_add(h[1], [0, h[0]])
				b[0] += 1
		var lines := []
		var other := ""
		var most := 0
		for who: String in by:
			if by[who][0] >= ENOUGH and by[who][0] > most:
				most = by[who][0]
				other = who
		if other != "":
			lines.append({"tick": by[other][1], "is": "shot", "by": other, "of": key, "words": "%s hit %s from the side." % [_name(other), _name(key)]})
		if seen.get("turn " + key, -LOOK) > at - LOOK and seen["turn " + key] <= at:
			lines.append({"tick": seen["turn " + key], "is": "turn " + key, "words": "%s: %s." % [_name(key), game.companies[key].turn.why]})
		if lines.is_empty():
			continue
		lines.append({"tick": at, "is": what, "words": ("A third of %s are down." if fell else "%s waver.") % _name(key)})
		var broke: int = seen.get("broke " + key, 0)
		if broke > at and broke < at + 300:
			lines.append({"tick": broke, "is": "broke " + key, "words": "%s break." % _name(key)})
		lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tick < b.tick)
		var worth: float = _up[key] + most * 1.5
		if worth > top.get("worth", 0.0):
			top = {"worth": worth, "of": key, "by": other, "lines": lines, "t": at / 30.0 - 4.0,
				"from": maxi(1, maxi(lines[0].tick, at - 240) - 90), "to": lines[-1].tick + 90,
				"label": ("See %s fall" if fell else "See %s waver") % game.PLURAL.get(game.companies[key].men[0].kind, "them")}
	return top

# ---------------------------------------------------------------- shown again
func _middle(key: String) -> Vector3:
	return game.centre(int(key.left(1)), key.substr(2))

func _nearest_foe(key: String) -> String:
	var best_one := ""
	var least := INF
	for o: String in game.companies:
		if o.left(1) != key.left(1) and game.nerve._up(game.companies[o]) > 0:
			var far := _middle(o).distance_to(_middle(key))
			if far < least:
				least = far
				best_one = o
	return best_one

func show(what: Dictionary) -> void:
	clip = what
	if clip.by == "":
		clip.by = _nearest_foe(clip.of)
	_aim(true)

# wide enough for both of them, seen from beside the way between them
func _aim(at_once := false) -> void:
	if game.cam.manual or clip.by == "":
		return
	var a := _middle(clip.of)
	var b := _middle(clip.by)
	var way := Vector2(b.x - a.x, b.z - a.z)
	game.cam.guided = true
	game.cam.close = false
	game.cam.want = (a + b) / 2.0
	if at_once:
		var from: int = maxi(0, WhatIf.side)
		var y := atan2(way.y, way.x)
		game.cam.yaw = y if absf(wrapf(y - from * PI, -PI, PI)) <= PI / 2 else y + PI
		game.cam.pitch = 0.6
		game.cam.focus = game.cam.want
		game.cam.drift = Vector3.ZERO
		game.cam.dist = clampf((way.length() / 2.0 + 11.0) / 0.6, 24.0, 70.0)

func _again(line: Dictionary) -> bool:
	if line.is == "shot":
		return hits.any(func(h: Array) -> bool: return h[0] == line.tick and h[1] == line.by and h[2] == line.of)
	return seen.get(line.is, -1) == line.tick

# every frame while it is shown; true when it is over
func play() -> bool:
	if clip.is_empty() or _closing:
		return false
	_aim()
	while _told < clip.lines.size() and game.ticks >= clip.lines[_told].tick:
		var line: Dictionary = clip.lines[_told]
		_told += 1
		if _again(line):
			game.hud.say_turning_point(line.words, int(clip.of.left(1)), _middle(clip.of))
	_closing = game.ticks >= clip.to
	return _closing
