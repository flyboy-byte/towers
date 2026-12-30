extends RefCounted
# Optional headless replay driver (--replay=<inputs.json>): injects recorded
# orders and parley endings at the exact simulation ticks they took effect,
# with no war room and no model calls.

var inputs: Array = []
var active := false
var _cursor := 0
# Back to one moment of a battle: only what the players ordered is taken from the record. The captains and the computer's general
# think for themselves from the first second, so at that moment they know and intend what they did then, and go on from there.
var live := false
var until := -1

static func load_file(path: String) -> RefCounted:
	var r := new()
	if not FileAccess.file_exists(path):
		push_error("replay file not found: " + path)
		return r
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var raw: Variant = parsed.get("inputs") if typeof(parsed) == TYPE_DICTIONARY else parsed
	if typeof(raw) != TYPE_ARRAY:
		push_error("replay file has no inputs array: " + path)
		return r
	r.take(raw)
	return r

# orders given on the same tick keep the order they were recorded in: sort_custom alone does not promise that
func take(raw: Array) -> void:
	for at in raw.size():
		var item: Variant = raw[at]
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var kind := str(item.get("kind", ""))
		var side := str(item.get("side", ""))
		var data = item.get("data")
		if kind not in ["order", "parley"] or side not in ["red", "blue"] or typeof(data) != TYPE_DICTIONARY:
			continue
		inputs.append({
			"tick": maxi(0, int(item.get("tick", 0))),
			"nth": inputs.size(),
			"side": side,
			"kind": kind,
			"data": data,
			"at": at,
		})
	inputs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.nth < b.nth if a.tick == b.tick else a.tick < b.tick)
	active = true

# everything the players ordered before the one at this place in the record
func up_to(nth: int, tick: int) -> void:
	live = true
	until = tick
	inputs = inputs.filter(func(e: Dictionary) -> bool: return e.at < nth and e.data.get("by", "") not in ["general", "captain"] and e.data.get("end") == null)

# run on without showing it: up to the moment, or to the end once it has been seen
func seeking(game) -> bool:
	return active and game.ticks < until and not game.over

# called when a tick is done: an order was recorded with the last tick finished before it arrived
func step(game) -> void:
	while _cursor < inputs.size() and int(inputs[_cursor].tick) <= game.ticks:
		var e: Dictionary = inputs[_cursor]
		_cursor += 1
		var team := War.SIDE.find(str(e.side))
		if team < 0:
			continue
		if e.kind == "order":
			var clean := Command.clean(e.data)
			if e.data.get("by", "") == "captain":      # his word binds nobody as the general's does
				clean.by = "captain"
			if clean.when.is_empty():
				game.command.send(team, clean)
			else:
				game.command.keep(team, clean)
			if live:
				game.input_log.append({"tick": game.ticks, "side": e.side, "kind": "order", "order_no": game.command.sent_count if clean.when.is_empty() else 0, "data": e.data})
		elif e.kind == "parley":
			var end = e.data.get("end")
			if typeof(end) == TYPE_DICTIONARY:
				game.verdict._finish(War.SIDE.find(str(end.winner)) if end.get("winner") else -1, str(end.get("how", "surrender")))
				return
	if live and game.ticks >= until:
		active = false
		game.evening._handed_over()
