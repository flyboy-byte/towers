class_name War
extends Node
# The line to the war room (arena/warroom.py --fight), which holds the agents'
# seats. The battle runs here; only reports go out, only plans and orders come in.

signal plans(red: Variant, blue: Variant)
signal answered(orders: Dictionary, parley: Array)

const SIDE := ["red", "blue"]
var base := ""
var links := ["", ""]
var up := false             # the war room has answered
var _ask: HTTPRequest
var _tell: HTTPRequest
var _todo: Array = []       # phases still to announce, in order

func _ready() -> void:
	_ask = HTTPRequest.new()
	_tell = HTTPRequest.new()
	for r: HTTPRequest in [_ask, _tell]:
		r.timeout = 5.0
		add_child(r)
	_ask.request_completed.connect(_got)
	_tell.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			_todo.pop_front()
		else:
			await get_tree().create_timer(0.5).timeout
		_next())

func _send(r: HTTPRequest, path: String, data: Dictionary) -> void:
	r.request(base + path, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(data))

func poll() -> void:
	if _ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_ask.request(base + "/api/host/setup")

func report(red: Dictionary, blue: Dictionary) -> void:
	if _ask.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_send(_ask, "/api/host/report", {"red": red, "blue": blue})

func phase(what: String) -> void:
	_todo.append(what)
	if _todo.size() == 1:
		_next()

func _next() -> void:
	if _todo:
		_send(_tell, "/api/host/phase", {"phase": _todo[0]})

func _got(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	up = true
	if data.has("plans"):
		for i in 2:
			links[i] = str(data.join[SIDE[i]].mcp)
		plans.emit(data.plans.red, data.plans.blue)
	elif data.has("orders"):
		answered.emit(data.orders, data.get("parley", []))
