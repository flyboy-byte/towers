class_name WorksView
extends Node3D
# Shows the field works, siege works and engines. Looks only: it reads Works and changes nothing. What did not change is
# left standing, and what rolls on wheels finds its own way after Works from frame to frame.

var _seen := -1
var _made := {}                # how a piece is, and the node that shows it
var bought: Array = []
var keeps: Array = []
static var hide_teams := [false, false]

func _ready() -> void:
	if Siege.on and Men.on:
		add_child(Engines.yard(Siege.centre(), Siege.RADIUS, Siege.DEF))

func _process(_delta: float) -> void:
	sync()

func sync() -> void:
	var stamp := Works.version * 4 + (1 if hide_teams[0] else 0) + (2 if hide_teams[1] else 0)
	if _seen == stamp or not Men.on:
		return
	_seen = stamp
	var now := {}
	bought.clear()
	keeps.clear()
	for p: Dictionary in Works.pieces:
		if not p.get("keep", false) and hide_teams[clampi(int(p.team), 0, 1)]:
			continue
		var rolls: bool = p.get("moves", false) and not p.broken
		var key := "%s %d %s %s %.2f %.2f %.3f %.3f %.3f %.2f" % [p.type, p.team, p.broken, rolls or p.get("belfry", false), p.half, p.deep, p.along.x, p.along.y, p.across.y, p.height]
		if not rolls:
			key += " %.2f %.2f" % [p.x, p.z]
		if p.type in ["wall", "tower"]:
			key += str(Fieldworks.ladders(p))
		while now.has(key):
			key += "+"
		if _made.has(key):
			now[key] = _made[key]
			_made.erase(key)
		else:
			now[key] = Fieldworks.show(p)
			add_child(now[key])
		if rolls:
			now[key].p = p
		if not p.get("keep", false) and not p.broken:
			bought.append([p, now[key]])
		elif p.get("keep", false) and not p.broken:
			keeps.append([p, now[key]])
	for gone: Node in _made.values():
		gone.hide()
		gone.queue_free()
	_made = now
