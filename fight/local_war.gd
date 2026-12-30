class_name LocalWar
extends War
# The war room without Python: the same calls the game makes to arena/fightroom.py over HTTP,
# answered by a Room (room.gd) in this process. For a phone, where nothing runs beside the game.
# Everything goes through JSON once, as it would over the wire, so the game sees the same
# shapes (numbers come back as floats) on both roads. Answers arrive a frame later, as a
# request's would.

var room := Room.new()

func _ready() -> void:
	up = true

func _wire(data: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(data))

func _answer_with(data: Dictionary) -> void:
	_got.call_deferred(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), JSON.stringify(data).to_utf8_buffer())

func poll() -> void:
	_answer_with(room.setup())

func poll_minds() -> void:
	pass

func report(red: Dictionary, blue: Dictionary, clock = null, exchange = null, speed = null) -> void:
	var data := {"red": _wire(red), "blue": _wire(blue)}
	if clock != null:
		data["clock"] = float(clock)
	if exchange != null:
		data["exchange"] = _wire(exchange)
	if speed != null:
		data["speed"] = float(speed)
	_answer_with(room.report(data))

func tell(path: String, data: Dictionary) -> void:
	var said: Dictionary = _wire(data)
	match path:
		"phase":
			room.set_phase(str(said.get("phase", "")))
		"land":
			room.set_land(said)
		"about":
			room.about(said)

func ask(what: String, _data: Dictionary, then: Callable) -> void:
	var why := "Whole wars need the computer version for now." if what == "war" else "Not on this device."
	then.call_deferred(false, {"error": why})

func seat(team: int, what: String, data: Variant, then: Callable) -> void:
	var side: String = War.SIDE[team]
	var raw = _wire(data) if data != null else null
	var out := {}
	room.error = ""
	match what:
		"briefing":
			out = room.briefing(side)
		"observe":
			out = room.observe(side)
		"plan":
			out = room.submit_plan(side, raw)
		"order":
			out = room.order(side, raw)
		"parley":
			if typeof(raw) == TYPE_DICTIONARY:
				out = room.parley(side, raw.get("kind"), raw.get("message"), raw.get("terms"))
			else:
				room.error = "parley needs kind and message"
		_:
			room.error = "not found"
	var ok := room.error == ""
	if not then.is_valid():
		return
	then.call_deferred(ok, _wire(out) if ok else {"error": room.error})
