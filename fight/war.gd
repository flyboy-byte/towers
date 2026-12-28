class_name War
extends Node
# The line to the war room (arena/warroom.py --fight), which holds the agents'
# seats. The battle runs here; only reports go out, only plans and orders come in.

signal plans(red: Variant, blue: Variant)
signal told(data: Dictionary)      # everything the room says before a battle
signal answered(orders: Dictionary, parley: Array)
signal minds_got(data: Dictionary)
signal champion_orders_got(orders: Array, shouts: Array)
signal sworn(state: Dictionary)      # the accord as the room has it

const SIDE := ["red", "blue"]
var base := ""
var links := ["", ""]
var pages := ["", ""]     # what a friend opens in a browser
var joined := [true, true]      # has the general of this side read the briefing
var hired := ["", ""]     # what the room says about a general it was asked to call
var saved := {}            # the war put down earlier
var purse := 0             # credits a side; 0 when it is not for the start screen to say
var champions := 0         # 0 = off (default), 1 or 2 Haiku champions per side
var captains := 0          # 0 = off (default) to 3 hired wing captains per side
var captain_model := "sonnet"
var deployment_only := false
var study = null           # may the AI see earlier battles; null where no room says (a phone)
var mode := "standard"
var plans_revealed := true
var plan_locked := [false, false]
var session_ceiling := {}
var arms := {}             # side -> whose shield it bears, "" for the shield of its name
var records := {}          # that id -> what they have done, two lines at most
var meetings := {}         # "a|b" -> how the two last met
var minds := {}            # per-side reasoning view from the war room
var summaries := {}        # winner side -> AI battle summary
var awaiting_summary := "" # side currently writing its battle summary
var up := false             # the war room has answered
var _ask: HTTPRequest
var _tell: HTTPRequest
var _minds_ask: HTTPRequest
var _todo: Array = []       # phases still to announce, in order

func _ready() -> void:
	_ask = HTTPRequest.new()
	_tell = HTTPRequest.new()
	_minds_ask = HTTPRequest.new()
	for r: HTTPRequest in [_ask, _tell, _minds_ask]:
		r.timeout = 5.0
		add_child(r)
	_ask.request_completed.connect(_got)
	_minds_ask.request_completed.connect(_got_minds)
	_tell.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		if result == HTTPRequest.RESULT_SUCCESS and code in [200, 400]:
			_todo.pop_front()
		else:
			await get_tree().create_timer(0.5).timeout
		_next())

func _send(r: HTTPRequest, path: String, data: Dictionary) -> void:
	r.request(base + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(data))

func poll() -> void:
	# until the room has heard that this is a new battle, its answer is still about the last one
	if _todo.any(func(t: Array) -> bool: return t[0] == "phase"):
		return
	if _ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_ask.request(base + "/api/host/setup")

func poll_minds() -> void:
	if base != "" and _minds_ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_minds_ask.request(base + "/api/host/minds")

func _got_minds(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	if typeof(data.get("minds")) == TYPE_DICTIONARY:
		minds = data.minds
	if typeof(data.get("summaries")) == TYPE_DICTIONARY:
		summaries = data.summaries
	if typeof(data.get("session_ceiling")) == TYPE_DICTIONARY:
		session_ceiling = data.session_ceiling
	if data.has("deployment_only"):
		deployment_only = bool(data.deployment_only)
	study = data.get("study", study)
	awaiting_summary = str(data.get("awaiting_summary", "")) if data.get("awaiting_summary") else ""
	minds_got.emit(minds)

func report(red: Dictionary, blue: Dictionary, clock = null, exchange = null, speed = null) -> void:
	if _ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		var body := {"red": red, "blue": blue}
		if clock != null:
			body["clock"] = float(clock)
		if exchange != null:
			body["exchange"] = exchange
		if speed != null:
			body["speed"] = float(speed)
		_send(_ask, "/api/host/report", body)

func phase(what: String) -> void:
	tell("phase", {"phase": what})

# once, with an answer
func ask(what: String, data: Dictionary, then: Callable) -> void:
	var r := HTTPRequest.new()
	r.timeout = 15.0
	add_child(r)
	r.request_completed.connect(func(_result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		r.queue_free()
		var said = JSON.parse_string(body.get_string_from_utf8()) if body else null
		then.call(code == 200, said if typeof(said) == TYPE_DICTIONARY else {}))
	_send(r, "/api/host/" + what, data)

# what a player at this computer does goes in by the same door as an agent's: his own seat
func seat(team: int, what: String, data: Variant, then: Callable) -> void:
	var r := HTTPRequest.new()
	r.timeout = 5.0
	add_child(r)
	r.request_completed.connect(func(_result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		r.queue_free()
		var said = JSON.parse_string(body.get_string_from_utf8()) if body else null
		if then.is_valid():
			then.call(code == 200, said if typeof(said) == TYPE_DICTIONARY else {}))
	var head := ["Content-Type: application/json", "Authorization: Bearer " + pages[team].get_slice("#", 1)]
	var where := base + "/api/seat/" + what
	if data == null:
		r.request(where, head)
	else:
		r.request(where, head, HTTPClient.METHOD_POST, JSON.stringify(data))

# said once and in order, and repeated until the room has heard it
func tell(path: String, data: Dictionary) -> void:
	_todo.append([path, data])
	if _todo.size() == 1:
		_next()

func _next() -> void:
	if _todo:
		_send(_tell, "/api/host/" + _todo[0][0], _todo[0][1])

func _got(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	up = true
	for field: String in ["arms", "records", "meetings"]:
		if typeof(data.get(field)) == TYPE_DICTIONARY:
			set(field, data[field])
	if data.has("accord"):
		sworn.emit(data.accord)
	if data.has("plans"):
		if data.has("realm"):
			told.emit(data)
			return
		for i in 2:
			links[i] = str(data.join[SIDE[i]].mcp)
			pages[i] = str(data.join[SIDE[i]].page)
			var h = data.get("hired", {}).get(SIDE[i])
			hired[i] = str(h) if h else ""
			joined[i] = bool(data.get("joined", {}).get(SIDE[i], true))
			var n := int(data.get("studied", {}).get(SIDE[i], 0))
			if n > 0 and "ready" in hired[i]:
				hired[i] += ", and has studied your last %s" % ("battle" if n == 1 else "%d battles" % n)
		saved = data.saved_war if data.get("saved_war") else {}
		purse = int(data.credits) if data.get("credits") else 0
		champions = int(data.get("champions", 0))
		captains = int(data.get("captains", 0))
		captain_model = str(data.get("captain_model", "sonnet"))
		deployment_only = bool(data.get("deployment_only", false))
		mode = str(data.get("mode", "standard"))
		plans_revealed = bool(data.get("plans_revealed", true))
		var pl = data.get("plan_locked", {})
		if typeof(pl) == TYPE_DICTIONARY:
			plan_locked = [bool(pl.get("red", false)), bool(pl.get("blue", false))]
		if typeof(data.get("session_ceiling")) == TYPE_DICTIONARY:
			session_ceiling = data.session_ceiling
		plans.emit(data.plans.red, data.plans.blue)
	elif data.has("orders"):
		if typeof(data.get("minds")) == TYPE_DICTIONARY:
			minds = data.minds
			minds_got.emit(minds)
		if typeof(data.get("summaries")) == TYPE_DICTIONARY:
			summaries = data.summaries
		if typeof(data.get("session_ceiling")) == TYPE_DICTIONARY:
			session_ceiling = data.session_ceiling
		if data.has("deployment_only"):
			deployment_only = bool(data.deployment_only)
		awaiting_summary = str(data.get("awaiting_summary", "")) if data.get("awaiting_summary") else ""
		var ch_orders: Array = data.get("champion_orders", []) if typeof(data.get("champion_orders")) == TYPE_ARRAY else []
		var shouts: Array = data.get("shouts", []) if typeof(data.get("shouts")) == TYPE_ARRAY else []
		if not ch_orders.is_empty() or not shouts.is_empty():
			champion_orders_got.emit(ch_orders, shouts)
		answered.emit(data.orders, data.get("parley", []))
