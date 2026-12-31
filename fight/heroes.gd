class_name Heroes
extends RefCounted
# The men worth remembering after a battle. It only reads what happened: no dice, no
# bonuses, nothing a soldier or a general ever sees while the fight is on.

const SIDE_MOST := 2       # from each army
const WORTH := 5           # a lesser day than this is not told
const KILLS := 3           # fewer than this is no feat

# A champion keeps the name he fought under; any other man has the one the player sees on picking him.
static func name_of(game: Node, u: Unit) -> String:
	if game.intent:
		for seat: String in game.intent._champs:
			if game.intent._champs[seat].unit == u:
				return game.intent._champs[seat].name
	return Reins.name_of(u)

# Called before the verdict changes anyone's state, so his end is how the fighting left him.
static func pick(game: Node) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for u: Unit in game.men:
		var dead := u.state == "dead"
		var held: bool = game.accord.held.has(u)
		var ran := u.state == "flee" and not u.feigning()
		var stayed := not (dead or held or ran)
		var deeds: Array[String] = []
		var score := 0
		if u.kills >= KILLS:
			deeds.append("killed %d" % u.kills)
			score += u.kills * 2
		if game.soldier.last_stands.has(u):
			deeds.append("made a last stand alone")
			score += 5
		if stayed and game.accord.rescued.has(u):
			deeds.append("was freed from captivity and took up arms again")
			score += 5
		if stayed and game.care.returned.has(u):
			deeds.append("came back from a bad wound")
			score += 4
		if stayed and u.kind == "standard" and game.up[u.team] <= game.began[u.team] / 2:
			deeds.append("still held the standard when half the army was gone")
			score += 5
		if deeds.is_empty():
			continue
		score += 1 if stayed else 0
		if score < WORTH:
			continue
		var told := deeds[0]
		if deeds.size() > 1:
			told = ", ".join(deeds.slice(0, -1)) + " and " + deeds[-1]
		var end: String = "He fell." if dead else "He ended the day a prisoner." if held else "He ran." if ran else "He lived."
		found.append({"team": u.team, "score": score, "number": u.number, "unit": u, "name": name_of(game, u), "deeds": told, "end": end,
			"words": "%s, %s of %s, %s. %s" % [name_of(game, u), Unit.KINDS[u.kind].label.to_lower(), game.armies[u.team].name, told, end]})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.score > b.score if a.score != b.score else a.number < b.number)
	var from := [0, 0]
	var out: Array[Dictionary] = []
	for man in found:
		if from[man.team] < SIDE_MOST:
			from[man.team] += 1
			out.append(man)
	return out
