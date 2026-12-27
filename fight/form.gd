class_name Form
# Where each man of a company stands. x is along the line, y is how far back.

const NAMES := ["line", "wall", "loose", "wedge", "ring", "column"]
# who belongs in front
const FRONT := {"shield": 0, "knight": 1, "lancer": 1, "axe": 2, "halberd": 2, "sword": 2, "horse": 2, "levy": 3, "pike": 4, "standard": 5, "javelin": 6, "crossbow": 7, "archer": 8}

static func slots(n: int, form: String, mounted: bool) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var gap := 1.2
	match form:
		"wall": gap = 1.0
		"loose": gap = 2.5
	if mounted:
		gap = maxf(gap * 1.6, 1.9)
	if form == "wedge":
		var row := 0
		while out.size() < n:
			var wide := mini(row * 2 + 1, n - out.size())
			for i in wide:
				out.append(Vector2((i - (wide - 1) / 2.0) * gap, row * gap))
			row += 1
	elif form == "ring":
		var left := n
		var radius := maxf(1.3, n * 0.62 * gap / TAU)
		while left > 0:
			var here := mini(left, maxi(1, int(TAU * radius / gap)))
			for i in here:
				var turn := TAU * i / here
				out.append(Vector2(sin(turn) * radius, radius - cos(turn) * radius) if radius > 0.6 else Vector2(0, radius))
			left -= here
			radius = maxf(0.4, radius - gap * 1.1)
	else:
		var ranks := 1 if n <= 7 else (3 if form == "wall" and n > 24 else 2)
		var wide := 3 if form == "column" else ceili(float(n) / ranks)
		for i in n:
			var row := i / wide
			var here := mini(wide, n - row * wide)
			var shift := gap * 0.5 if form == "loose" and row % 2 else 0.0
			out.append(Vector2((i % wide - (here - 1) / 2.0) * gap + shift, row * gap * (1.0 if form == "loose" else 1.15)))
	return out

# give every man a place: the right men in front, and nobody crossing over needlessly
static func assign(men: Array[Unit], form: String, right: float) -> Dictionary:
	var places := slots(men.size(), form, men[0].mounted)
	var order: Array[Unit] = men.duplicate()
	order.sort_custom(func(a: Unit, b: Unit) -> bool:
		var fa: int = FRONT.get(a.kind, 2)
		var fb: int = FRONT.get(b.kind, 2)
		return fa < fb if fa != fb else a.position.x * right < b.position.x * right)
	var out := {}
	if form == "ring":
		return _round(order, places)
	var i := 0
	while i < order.size():
		# one rank at a time, left to right
		var j := i
		while j < order.size() and is_equal_approx(places[j].y, places[i].y):
			j += 1
		var rank := order.slice(i, j)
		rank.sort_custom(func(a: Unit, b: Unit) -> bool: return a.position.x * right < b.position.x * right)
		for n in rank.size():
			out[rank[n]] = places[i + n]
		i = j
	return out

# shields and points outside, everyone else within, each going to the side he is nearest
static func _round(order: Array[Unit], places: Array[Vector2]) -> Dictionary:
	var out := {}
	var middle := Vector3.ZERO
	for u in order:
		middle += u.position / order.size()
	var far := 0.0
	for p in places:
		far = maxf(far, p.y)
	var hub := far / 2.0
	var i := 0
	while i < order.size():
		var radius := Vector2(places[i].x, places[i].y - hub).length()
		var j := i
		while j < order.size() and absf(Vector2(places[j].x, places[j].y - hub).length() - radius) < 0.1:
			j += 1
		var here := order.slice(i, j)
		var spots := places.slice(i, j)
		var face := 1.0 if order[0].team == 0 else -1.0
		here.sort_custom(func(a: Unit, b: Unit) -> bool: return _angle(a.position - middle, face) < _angle(b.position - middle, face))
		spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return atan2(a.x, hub - a.y) < atan2(b.x, hub - b.y))
		for n in here.size():
			out[here[n]] = spots[n]
		i = j
	return out

static func _angle(off: Vector3, face: float) -> float:
	return atan2(-off.x * face, off.z * face)
