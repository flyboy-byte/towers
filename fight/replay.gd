extends RefCounted
# Optional headless replay driver (--replay=<inputs.json>): injects recorded
# orders and parley endings at the exact simulation ticks they took effect,
# with no war room and no model calls.

var inputs: Array = []
var active := false
var _cursor := 0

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
	for item in raw:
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
		})
	inputs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.nth < b.nth if a.tick == b.tick else a.tick < b.tick)
	active = true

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
			if e.data.get("by", "") != "":
				clean.by = e.data.by      # whose word it was changes how the men take it
			if clean.when.is_empty():
				game.command.send(team, clean)
			else:
				game.command.keep(team, clean)
		elif e.kind == "parley":
			var end = e.data.get("end")
			if typeof(end) == TYPE_DICTIONARY:
				game.verdict._finish(War.SIDE.find(str(end.winner)) if end.get("winner") else -1, str(end.get("how", "surrender")))
				return
