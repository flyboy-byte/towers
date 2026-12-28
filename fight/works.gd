class_name Works
# Field works and siege works: what a general builds before the battle out of the
# same credits as his men, or the walls and gate of a keep. This is what they do
# to the fight; works_view.gd is how they look.
#
# A piece is a straight strip: x, z its middle, "length" along it, "turn" in degrees
# (0 lies along the line). Everything here is asked many times a tick: keep it cheap.

# deep: metres across. tough: what it takes to break it (0: cannot be). cover: how
# much of what is shot at a man just behind it stops in it. foot, horse: how fast
# they cross; 0 is not at all. height: top elevation (m) for walls and towers.
const KINDS := {
	"stakes": {"deep": 1.4, "tough": 160.0, "cover": 0.0, "foot": 0.45, "horse": 0.0},
	"ditch": {"deep": 2.4, "tough": 0.0, "cover": 0.3, "foot": 0.35, "horse": 0.0},
	"barricade": {"deep": 1.2, "tough": 420.0, "cover": 0.7, "foot": 0.0, "horse": 0.0},
	"mantlet": {"deep": 0.6, "tough": 240.0, "cover": 0.85, "foot": 0.0, "horse": 0.0},
	"wagons": {"deep": 2.0, "tough": 1100.0, "cover": 0.85, "foot": 0.0, "horse": 0.0},
	"caltrops": {"deep": 3.0, "tough": 0.0, "cover": 0.0, "foot": 0.6, "horse": 0.45},
	"wall": {"deep": 3.2, "tough": 900.0, "cover": 0.65, "foot": 0.0, "horse": 0.0, "height": 3.0, "ramp": 3.8, "breach_h": 0.65},
	"tower": {"deep": 5.0, "tough": 1600.0, "cover": 0.72, "foot": 0.0, "horse": 0.0, "height": 3.4, "ramp": 4.2, "breach_h": 0.75},
	"gate": {"deep": 2.8, "tough": 380.0, "cover": 0.0, "foot": 0.0, "horse": 0.0},
	"ladder": {"deep": 4.0, "tough": 160.0, "cover": 0.0, "foot": 0.62, "horse": 0.0, "height": 3.0},
	# siege engines: pushed by the men, roofed against arrows, and nobody is stopped by them
	"ram": {"deep": 4.6, "tough": 2400.0, "cover": 0.8, "foot": 1.0, "horse": 1.0},
	"belfry": {"deep": 3.2, "tough": 1250.0, "cover": 0.75, "foot": 1.0, "horse": 1.0},
}
const BANK := 1.6          # behind a ditch, metres of earth thrown up
const WALL_FACE := 0.85    # solid outer parapet face on walls and towers (m)
const GATE_JAMB := 0.85    # solid stone pier at each end of a gate (m)
const LADDER_W := 2.6      # wide enough for AStar clearance with 0.6 m padding
const MOST := 12           # bought pieces a side (map keep pieces do not count)

static var pieces: Array = []      # {type, team, x, z, half, deep, along, across, hp, tough, broken, found, ...}
static var version := 0            # goes up when one is built or broken
static var _box := Rect2()         # nothing to ask about outside this

# Fast subsets rebuilt in _measure() so 500 men skip irrelevant pieces
static var _bars: Array = []
static var _ladders: Array = []
static var _heights: Array = []
static var _covers: Array = []
static var _spikes: Array = []
# The same again by square of ground, so a man only asks about what stands near him. Rolling
# engines are left out: nobody is stopped, slowed or lifted by one.
const SQUARE := 3.0
const REACH := 1.5         # the most room anyone asks for round a piece, and a bit
static var _lo := Vector2.ZERO
static var _wide := 0
static var _long := 0
static var _here: Array = []       # by square: null, or [bars, ladders, heights, all], each in the order of `pieces`

static func clear(team := -1) -> void:
	if team < 0:
		pieces.clear()
	else:
		pieces = pieces.filter(func(p: Dictionary) -> bool: return p.team != team or p.get("keep", false))
	_measure()

static func _make(raw: Dictionary, team: int, is_keep := false, world_coords := false) -> Dictionary:
	var kind := str(raw.get("type"))
	var k: Dictionary = KINDS[kind]
	var side := -1.0 if team == 0 else 1.0
	var turn := deg_to_rad(clampf(float(raw.get("turn", 0.0)), -90.0, 90.0))
	var long := clampf(float(raw.get("length", 4.0)), 2.0, 20.0)
	match kind:
		"mantlet": long = 2.0
		"ladder": long = LADDER_W
		"ram": long = 2.6
		"belfry": long = 3.2
		"gate": long = clampf(float(raw.get("length", 6.0)), 4.0, 10.0)
		"tower": long = clampf(float(raw.get("length", 6.0)), 4.0, 10.0)
		"wall": long = clampf(float(raw.get("length", 10.0)), 3.0, 20.0)
	# at the keep only the storming side rolls its engines; on an open field either side rolls its mantlets
	var moves: bool = not is_keep and Siege.ENGINES.has(kind) and (team == Siege.ATK if Siege.on else kind == "mantlet")
	var tough: float = k.tough if kind == "ladder" or moves else (k.tough * long / 4.0)
	var px: float
	var pz: float
	var along: Vector2
	var across: Vector2
	if world_coords:
		px = float(raw.get("x", 0.0))
		pz = float(raw.get("z", 0.0))
		along = Vector2(cos(turn), sin(turn))
		across = Vector2(-sin(turn), cos(turn)) * side
	else:
		var z_raw := float(raw.get("z", 6.0))
		# Attackers may place a ladder right against the enemy's wall across the centre line
		var z_clamped := clampf(z_raw, -28.0, 28.0) if kind == "ladder" else clampf(z_raw, Siege.zone(team).lo if moves and Siege.on else 0.0, 28.0)
		px = clampf(float(raw.get("x", 0.0)), -World.half, World.half) * side
		pz = (z_clamped + Land.gap()) * side
		along = Vector2(cos(turn), sin(turn))
		across = Vector2(-sin(turn), cos(turn)) * side
	var p := {
		"type": kind, "team": team, "deep": k.deep * 0.5, "half": long * 0.5,
		"x": px, "z": pz, "along": along, "across": across,
		"hp": tough, "tough": tough, "broken": false, "found": is_keep,
		"keep": is_keep,
		"height": float(k.get("height", 0.0)),
		"ramp": float(k.get("ramp", 0.0)),
		"breach_h": float(k.get("breach_h", 0.0)),
		"cover": float(k.get("cover", 0.0)),
		"foot": float(k.get("foot", 1.0)),
		"horse": float(k.get("horse", 1.0)),
	}
	if moves:
		p.moves = true
		p.foot = 1.0
		p.horse = 1.0
	if kind == "ladder":
		_snap_ladder(p)
	return p

# Snap a siege ladder flush against the nearest wall/tower face and orient across
# uphill toward that wall's home side, no matter which team placed the ladder.
static func _snap_ladder(l: Dictionary) -> void:
	var best: Dictionary = {}
	var best_d := 8.0
	for p in pieces:
		if p.broken or p.type not in ["wall", "tower"]:
			continue
		var d := Vector2(l.x - p.x, l.z - p.z)
		var al := d.dot(p.along)
		if absf(al) > p.half + 0.5:
			continue
		var ac := d.dot(p.across)
		var front_dist := absf(ac - (-p.deep))
		if front_dist < best_d:
			best_d = front_dist
			best = p
	if best.is_empty():
		return
	var al_clamped := clampf(Vector2(l.x - best.x, l.z - best.z).dot(best.along), -best.half + l.half + 0.3, best.half - l.half - 0.3)
	var top_ac: float = -best.deep + WALL_FACE + 0.12
	var center_ac: float = top_ac - l.deep
	var anchor: Vector2 = Vector2(best.x, best.z) + best.along * al_clamped + best.across * center_ac
	l.x = anchor.x
	l.z = anchor.y
	l.along = best.along
	l.across = best.across
	l.height = best.height

# as written in a plan, from that side's own point of view
static func add(raw: Dictionary, team: int) -> bool:
	var kind: Variant = raw.get("type")
	if not KINDS.has(kind) or kind in ["ram", "belfry"] and not (Siege.on and team == Siege.ATK):
		return false
	var bought := 0
	for p in pieces:
		if p.team == team and not p.get("keep", false):
			bought += 1
	if bought >= MOST:
		return false
	pieces.append(_make(raw, team, false, false))
	_measure()
	return true

# Called by Land.survey() on siege maps (e.g. "keep"). Keep pieces survive
# _deploy()'s per-team clear and do not spend credits or MOST slots.
static func build_keep(layout: Array) -> void:
	pieces = pieces.filter(func(p: Dictionary) -> bool: return not p.get("keep", false))
	for item: Dictionary in layout:
		if KINDS.has(item.get("type")):
			pieces.append(_make(item, int(item.get("team", 0)), true, true))
	_measure()

static func _measure() -> void:
	version += 1
	_box = Rect2()
	_bars.clear()
	_ladders.clear()
	_heights.clear()
	_covers.clear()
	_spikes.clear()
	for p in pieces:
		var t: String = p.type
		if t == "ditch" or t == "wall" or t == "tower":
			_heights.append(p)
		if t == "caltrops":
			_spikes.append(p)
		if not p.broken:
			if t == "ladder":
				_ladders.append(p)
			if p.foot == 0.0 or p.horse == 0.0:
				_bars.append(p)
			if p.cover > 0.0:
				_covers.append(p)
		elif t == "gate":
			# Broken gate still has solid flanking stone piers
			_bars.append(p)
		var extra: float = BANK + float(p.get("ramp", 0.0)) + 3.0
		var r: float = p.half + p.deep + extra + (200.0 if p.get("moves", false) else 0.0)
		var b := Rect2(p.x - r, p.z - r, r * 2.0, r * 2.0)
		_box = b if _box.size == Vector2.ZERO else _box.merge(b)
	_squares()

# what a piece can touch, as a box along the axes
static func _reach(p: Dictionary) -> Rect2:
	var side: float = p.half + REACH
	var deep: float = p.deep + maxf(float(p.get("ramp", 0.0)), BANK) + REACH
	var r := Vector2(absf(p.along.x) * side + absf(p.across.x) * deep, absf(p.along.y) * side + absf(p.across.y) * deep)
	return Rect2(Vector2(p.x, p.z) - r, r * 2.0)

static func _squares() -> void:
	_here = []
	_wide = 0
	_long = 0
	var all := Rect2()
	for p in pieces:
		if not p.get("moves", false):
			all = _reach(p) if all.size == Vector2.ZERO else all.merge(_reach(p))
	if all.size == Vector2.ZERO:
		return
	_lo = all.position
	_wide = int(all.size.x / SQUARE) + 1
	_long = int(all.size.y / SQUARE) + 1
	_here.resize(_wide * _long)
	for p in pieces:
		if p.get("moves", false):
			continue
		var lists := [_has(_bars, p), _has(_ladders, p), _has(_heights, p), true]
		var r := _reach(p)
		for ix in range(int((r.position.x - _lo.x) / SQUARE), mini(int((r.end.x - _lo.x) / SQUARE), _wide - 1) + 1):
			for iz in range(int((r.position.y - _lo.y) / SQUARE), mini(int((r.end.y - _lo.y) / SQUARE), _long - 1) + 1):
				var c := ix * _long + iz
				if _here[c] == null:
					_here[c] = [[], [], [], []]
				for k in 4:
					if lists[k]:
						_here[c][k].append(p)

static func _has(list: Array, p: Dictionary) -> bool:
	return list.any(func(o: Dictionary) -> bool: return is_same(o, p))

# what stands near this spot, or null
static func _by(x: float, z: float) -> Variant:
	var ix := floori((x - _lo.x) / SQUARE)
	var iz := floori((z - _lo.y) / SQUARE)
	return _here[ix * _long + iz] if ix >= 0 and iz >= 0 and ix < _wide and iz < _long else null

static func none_at(x: float, z: float) -> bool:
	return pieces.is_empty() or not _box.has_point(Vector2(x, z))

static func _in(p: Dictionary, x: float, z: float, room := 0.0) -> bool:
	var d := Vector2(x - p.x, z - p.z)
	return absf(d.dot(p.along)) <= p.half + room and absf(d.dot(p.across)) <= p.deep + room

static func _on_ladder(ladders: Array, x: float, z: float, room := 0.0) -> bool:
	for l in ladders:
		var d := Vector2(x - l.x, z - l.z)
		if absf(d.dot(l.along)) <= l.half and absf(d.dot(l.across)) <= l.deep + room:
			return true
	return false

# the piece a man cannot step through here, or null.
# optional team lets a future fight.gd hook allow defenders out their own closed gate.
static func bar(x: float, z: float, mounted: bool, room := 0.0, team := -1) -> Variant:
	var by = _by(x, z)
	if by == null or by[0].is_empty():
		return null
	if not mounted and not by[1].is_empty() and _on_ladder(by[1], x, z, room):
		return null
	for p in by[0]:
		var t: String = p.type
		var d := Vector2(x - p.x, z - p.z)
		var al := d.dot(p.along)
		var ac := d.dot(p.across)
		if t == "wall" or t == "tower":
			if absf(al) <= p.half + room:
				if mounted:
					# Horses cannot climb stairs or ride along battlements
					if ac >= -p.deep - room and ac <= p.deep + p.ramp + room:
						return p
				else:
					# Only the outer stone parapet face blocks foot soldiers; the wall-walk is open
					if ac >= -p.deep - room and ac <= -p.deep + WALL_FACE + room:
						return p
			continue
		if t == "gate":
			if absf(ac) <= p.deep + room and absf(al) <= p.half + room:
				var in_jamb: bool = absf(al) >= p.half - GATE_JAMB - (room * 0.5 if p.broken else 0.0)
				if in_jamb:
					return p
				if not p.broken and (team < 0 or team != p.team or mounted):
					return p
			continue
		if (p.horse if mounted else p.foot) == 0.0 and absf(al) <= p.half + room and absf(ac) <= p.deep + room:
			return p
	return null

# his own side left itself room to step through; breaches are rubble
static func pace(x: float, z: float, mounted: bool, team := -1) -> float:
	var by = _by(x, z)
	if by == null:
		return 1.0
	for l in by[1]:
		if not mounted and _in(l, x, z):
			return 0.85 if l.get("belfry", false) else (0.8 if l.team == team else 0.62)
	var rubble := 1.0
	for p in by[3]:
		var t: String = p.type
		if p.broken:
			if (t == "wall" or t == "tower") and _in(p, x, z, 0.5):
				rubble = minf(rubble, 0.35 if mounted else 0.65)
			continue
		if (t == "wall" or t == "tower") and _in(p, x, z):
			return 1.0
		if t == "ladder":
			continue
		if _in(p, x, z):
			return maxf(p.horse if mounted else p.foot, 0.8 if p.team == team and not mounted else 0.3)
	return rubble

# down in the ditch, up on the bank behind it, climbing a ladder, on a wall-walk, or over rubble
static func height(x: float, z: float) -> float:
	var by = _by(x, z)
	if by == null:
		return 0.0
	# Ladders override wall edge height for a smooth climb up from the ground
	for l in by[1]:
		var d := Vector2(x - l.x, z - l.z)
		if absf(d.dot(l.along)) <= l.half:
			var ac := d.dot(l.across)
			if ac >= -l.deep and ac <= l.deep:
				return clampf((ac + l.deep) / (l.deep * 2.0), 0.0, 1.0) * l.height
	var best := 0.0
	var ditch := 0.0
	for p in by[2]:
		var d := Vector2(x - p.x, z - p.z)
		if absf(d.dot(p.along)) > p.half + (0.4 if p.broken else 0.0):
			continue
		var a := d.dot(p.across)
		if p.type == "ditch":
			if absf(a) <= p.deep:
				ditch = -0.7 * smoothstep(p.deep, p.deep * 0.4, absf(a))
			elif a > p.deep and a < p.deep + BANK:
				ditch = maxf(ditch, 0.8 * sin((a - p.deep) / BANK * PI))
			continue
		# wall or tower
		if p.broken:
			var span: float = p.deep + 0.9
			if absf(a) <= span:
				var mound: float = p.breach_h * (1.0 - absf(a) / span)
				best = maxf(best, mound)
		else:
			if a >= -p.deep and a <= p.deep:
				best = maxf(best, p.height)
			elif a > p.deep and a < p.deep + p.ramp:
				best = maxf(best, p.height * (1.0 - (a - p.deep) / p.ramp))
	return best if best > 0.0 else ditch

# an enemy's works have him by the legs
static func caught(u: Unit) -> bool:
	return not pieces.is_empty() and pace(u.position.x, u.position.z, u.mounted, u.team) < 0.8

# a strewn patch underfoot
static func spikes(x: float, z: float) -> Variant:
	if _spikes.is_empty() or none_at(x, z):
		return null
	for p in _spikes:
		if _in(p, x, z):
			return p
	return null

# the best thing a man has between himself and whoever is shooting, close in front of him
static func cover(from: Vector3, to: Vector3) -> Variant:
	if _covers.is_empty() or none_at(to.x, to.z):
		return null
	var best = null
	var back := Vector2(from.x - to.x, from.z - to.z).limit_length(2.6)
	for p in _covers:
		if best and p.cover <= best.cover:
			continue
		if p.type == "wall" or p.type == "tower":
			# Only protect defenders behind the outer parapet, never attackers exposed below it
			var dt := Vector2(to.x - p.x, to.z - p.z)
			var df := Vector2(from.x - p.x, from.z - p.z)
			var to_ac := dt.dot(p.across)
			var from_ac := df.dot(p.across)
			if absf(dt.dot(p.along)) <= p.half and to_ac >= -p.deep + 0.45 and to_ac <= p.deep + 1.0 and from_ac < -p.deep + 0.45:
				best = p
			continue
		# under the roof of a ram or a siege tower
		if (p.type == "ram" or p.type == "belfry") and _in(p, to.x, to.z, 0.6) and not _in(p, from.x, from.z, 0.6):
			best = p
		elif _crosses(p, Vector2(to.x, to.z), back):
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
		if not p.broken and p.type != "caltrops" and p.type != "ladder" and not p.get("moves", false) and _crosses(p, Vector2(a.x, a.z), step):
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
	# Collapse any assault ladder leaning against a breached wall or tower
	if p.type == "wall" or p.type == "tower":
		for l in _ladders:
			if l.broken:
				continue
			var d := Vector2(l.x - p.x, l.z - p.z)
			if absf(d.dot(p.along)) <= p.half + 0.6 and absf(d.dot(p.across) - (-p.deep - l.deep + WALL_FACE)) < 2.2:
				l.broken = true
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
			var info := {
				"type": p.type,
				"whose": "yours" if p.team == team else "enemy",
				"side": roundi(Command.across(team, p.x)),
				"ahead": roundi(Command.ahead(team, p.z)),
				"length": roundi(p.half * 2.0),
				"state": "broken" if p.broken else ("damaged" if p.tough > 0.0 and p.hp < p.tough * 0.6 else "whole"),
			}
			if p.height > 0.0 and not p.broken:
				info["height"] = roundi(p.height)
			out.append(info)
	return out
