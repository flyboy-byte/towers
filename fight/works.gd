class_name Works
# Field works: what a general builds before the battle out of the same credits as
# his men. This is what they do to the fight; works_view.gd is how they look.
#
# A piece is a straight strip: x, z its middle, "length" along it, "turn" in degrees
# (0 lies along the line). Everything here is asked many times a tick: keep it cheap.

# deep: metres across. tough: what it takes to break it (0: cannot be). cover: how
# much of what is shot at a man just behind it stops in it. foot, horse: how fast
# they cross; 0 is not at all.
const KINDS := {
	"stakes": {"deep": 1.4, "tough": 160.0, "cover": 0.0, "foot": 0.45, "horse": 0.0},
	"ditch": {"deep": 2.4, "tough": 0.0, "cover": 0.3, "foot": 0.35, "horse": 0.0},
	"barricade": {"deep": 1.2, "tough": 420.0, "cover": 0.7, "foot": 0.0, "horse": 0.0},
	"mantlet": {"deep": 0.6, "tough": 180.0, "cover": 0.85, "foot": 0.0, "horse": 0.0},
	"wagons": {"deep": 2.0, "tough": 1100.0, "cover": 0.85, "foot": 0.0, "horse": 0.0},
	"caltrops": {"deep": 3.0, "tough": 0.0, "cover": 0.0, "foot": 0.6, "horse": 0.45},
}
const BANK := 1.6          # behind a ditch, metres of earth thrown up
const MOST := 12           # pieces a side

static var pieces: Array = []      # {type, team, x, z, half, deep, along, across, hp, tough, broken, found}
static var version := 0            # goes up when one is built or broken
static var _box := Rect2()         # nothing to ask about outside this

static func clear(team := -1) -> void:
	pieces = pieces.filter(func(p: Dictionary) -> bool: return team >= 0 and p.team != team)
	_measure()

# as written in a plan, from that side's own point of view
static func add(raw: Dictionary, team: int) -> bool:
	if not KINDS.has(raw.get("type")) or pieces.filter(func(p: Dictionary) -> bool: return p.team == team).size() >= MOST:
		return false
	var k: Dictionary = KINDS[raw.type]
	var side := -1.0 if team == 0 else 1.0
	var turn := deg_to_rad(clampf(float(raw.get("turn", 0.0)), -90.0, 90.0))
	var long := 2.0 if raw.type == "mantlet" else clampf(float(raw.get("length", 4.0)), 2.0, 20.0)
	var tough: float = k.tough * long / 4.0
	pieces.append({"type": str(raw.type), "team": team, "deep": k.deep * 0.5, "half": long * 0.5,
		"x": clampf(float(raw.get("x", 0.0)), -World.half, World.half) * side, "z": (clampf(float(raw.get("z", 6.0)), 0.0, 28.0) + Land.gap()) * side,
		"along": Vector2(cos(turn), sin(turn)), "across": Vector2(-sin(turn), cos(turn)) * side,      # across points home
		"hp": tough, "tough": tough, "broken": false, "found": false})
	_measure()
	return true

static func _measure() -> void:
	version += 1
	_box = Rect2()
	for p in pieces:
		if not p.broken:
			var r: float = p.half + p.deep + BANK + 3.0
			var b := Rect2(p.x - r, p.z - r, r * 2.0, r * 2.0)
			_box = b if _box.size == Vector2.ZERO else _box.merge(b)

static func none_at(x: float, z: float) -> bool:
	return pieces.is_empty() or not _box.has_point(Vector2(x, z))

static func _in(p: Dictionary, x: float, z: float, room := 0.0) -> bool:
	var d := Vector2(x - p.x, z - p.z)
	return absf(d.dot(p.along)) <= p.half + room and absf(d.dot(p.across)) <= p.deep + room

# the piece a man cannot step through here, or null
static func bar(x: float, z: float, mounted: bool, room := 0.0) -> Variant:
	if none_at(x, z):
		return null
	for p in pieces:
		if not p.broken and KINDS[p.type]["horse" if mounted else "foot"] == 0.0 and _in(p, x, z, room):
			return p
	return null

# his own side left itself room to step through
static func pace(x: float, z: float, mounted: bool, team := -1) -> float:
	if none_at(x, z):
		return 1.0
	for p in pieces:
		if not p.broken and _in(p, x, z):
			return maxf(KINDS[p.type]["horse" if mounted else "foot"], 0.8 if p.team == team and not mounted else 0.3)
	return 1.0

# down in the ditch, or up on the bank behind it
static func height(x: float, z: float) -> float:
	if none_at(x, z):
		return 0.0
	for p in pieces:
		if p.type == "ditch":
			var d := Vector2(x - p.x, z - p.z)
			if absf(d.dot(p.along)) <= p.half:
				var a := d.dot(p.across)
				if absf(a) <= p.deep:
					return -0.7 * smoothstep(p.deep, p.deep * 0.4, absf(a))
				if a > p.deep and a < p.deep + BANK:
					return 0.8 * sin((a - p.deep) / BANK * PI)
	return 0.0

# an enemy's works have him by the legs
static func caught(u: Unit) -> bool:
	return not pieces.is_empty() and pace(u.position.x, u.position.z, u.mounted, u.team) < 0.8

# a strewn patch underfoot
static func spikes(x: float, z: float) -> Variant:
	if none_at(x, z):
		return null
	for p in pieces:
		if p.type == "caltrops" and _in(p, x, z):
			return p
	return null

# the best thing a man has between himself and whoever is shooting, close in front of him
static func cover(from: Vector3, to: Vector3) -> Variant:
	if none_at(to.x, to.z):
		return null
	var best = null
	var back := Vector2(from.x - to.x, from.z - to.z).limit_length(2.6)
	for p in pieces:
		if p.broken or KINDS[p.type].cover == 0.0 or best and KINDS[best.type].cover >= KINDS[p.type].cover:
			continue
		if _crosses(p, Vector2(to.x, to.z), back):
			best = p
	return best

# does the step from a go through it?
static func _crosses(p: Dictionary, a: Vector2, step: Vector2) -> bool:
	var d := a - Vector2(p.x, p.z)
	var a0 := d.dot(p.across)
	var a1 := (d + step).dot(p.across)
	if a0 * a1 > 0.0 or a0 == a1:
		return false
	return absf(lerpf(d.dot(p.along), (d + step).dot(p.along), a0 / (a0 - a1))) <= p.half

# is there one between two men?
static func between(a: Vector3, b: Vector3) -> bool:
	if pieces.is_empty():
		return false
	var step := Vector2(b.x - a.x, b.z - a.z)
	for p in pieces:
		if not p.broken and p.type != "caltrops" and _crosses(p, Vector2(a.x, a.z), step):
			return true
	return false

# true when this blow brings it down
static func strike(p: Dictionary, force: float) -> bool:
	if p.broken or p.tough <= 0.0:
		return false
	p.hp -= force
	if p.hp > 0.0:
		return false
	p.broken = true
	_measure()
	return true

# put up again by the men around it
static func mend(p: Dictionary) -> void:
	p.broken = false
	_measure()

# as a general sees them: his own, and those of the enemy he has found
static func told(team: int) -> Array:
	var out := []
	for p in pieces:
		if p.team == team or p.found:
			out.append({"type": p.type, "whose": "yours" if p.team == team else "enemy", "side": roundi(Command.across(team, p.x)), "ahead": roundi(Command.ahead(team, p.z)),
				"length": roundi(p.half * 2.0), "state": "broken" if p.broken else ("damaged" if p.tough > 0.0 and p.hp < p.tough * 0.6 else "whole")})
	return out
