class_name Form
# Formations: where each man stands in one, and what standing so does to him. To tune a shape, start here.
# Nothing in this file draws, or needs a scene. In slots(), x is along the line and y is how far back.

const NAMES := ["line", "wall", "loose", "wedge", "ring", "column", "roof", "hedge", "checker"]
const TIGHT := ["wall", "ring", "roof", "hedge"]     # men who let the enemy come to them
const CLOSED := ["wall", "roof", "hedge"]            # shoulder to shoulder: it has a front, and nobody rushes out of it
const STAYS := ["ring", "roof", "hedge"]             # does not leave its ground to help a neighbour
const PLODS := ["roof", "hedge"]                     # cannot go at the double
const NO_RANKS := ["ring", "loose", "wedge"]         # no man straight behind to step into a gap

# What a shape changes, where it differs from the usual given at the place that asks.
const DOES := {
	"wall": {"double": 1.35},                        # its pace when it hurries
	"roof": {
		"pace": 0.55, "between_blows": 1.3,
		"heavy_blow": 1.3, "heavy_guard": 0.4,       # a heavy weapon goes through a roof held up by tired arms
		"fire": 1.7},                                # no getting out from under each other
	"hedge": {"pace": 0.75},
	"wedge": {"rides_through": 5},                   # men one horse can go through before it is spent
	"checker": {"swaps": 6, "swap_reach": 8.0},      # tired men fall back through the gaps
}

static func does(form: String, what: String, usual: float) -> float:
	return DOES[form].get(what, usual) if DOES.has(form) else usual

# who belongs in front
const FRONT := {"shield": 0, "knight": 1, "lancer": 1, "axe": 2, "halberd": 2, "sword": 2, "horse": 2, "levy": 3, "pike": 4, "standard": 5, "javelin": 6, "crossbow": 7, "archer": 8,
	"heavy_spear": 0, "sergeant": 1, "spearman": 1, "berserker": 1, "netman": 3, "drummer": 5, "firepot": 7, "surgeon": 8, "carpenter": 8, "ballista": 9}

# width: metres from one end to the other, for the shapes that have ends; 0 leaves it to the shape
static func slots(n: int, form: String, mounted: bool, width := 0.0) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var gap := 1.2
	match form:
		"wall": gap = 1.0
		"loose": gap = 2.5
		"roof": gap = 0.9
		"hedge": gap = 0.95
	if mounted:
		gap = maxf(gap * 1.6, 1.9)
	# as wide as he was told, but never deeper than eight
	var told := clampi(roundi(width / gap) + 1, ceili(n / 8.0), n) if width > 0.0 else 0
	if form == "roof" or form == "hedge":
		# a square under one roof of shields, or a deep block of points
		var wide := maxi(3, ceili(sqrt(n))) if form == "roof" else maxi(4, ceili(n / 4.0))
		wide = told if told else wide
		for i in n:
			var row := i / wide
			var here := mini(wide, n - row * wide)
			out.append(Vector2((i % wide - (here - 1) / 2.0) * gap, row * gap))
	elif form == "checker":
		# blocks of six with a block's width between, the second row standing behind the gaps
		var blocks := ceili(n / 6.0)
		var front := ceili(blocks / 2.0)
		var left := n
		for line in 2:
			var here := front if line == 0 else blocks - front
			for rank in 2:
				for b in here:
					for i in 3:
						if left > 0:
							out.append(Vector2((b - (front - 1) / 2.0) * 4.6 + (2.3 if line else 0.0) + (i - 1) * gap, line * 3.0 + rank * gap))
							left -= 1
	elif form == "wedge":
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
		# a big company stands deeper, not wider than 36 m
		var wide := 3 if form == "column" else mini(ceili(float(n) / ranks), int(36.0 / gap) + 1)
		if told and form != "column":
			wide = told
		for i in n:
			var row := i / wide
			var here := mini(wide, n - row * wide)
			var shift := gap * 0.5 if form == "loose" and row % 2 else 0.0
			out.append(Vector2((i % wide - (here - 1) / 2.0) * gap + shift, row * gap * (1.0 if form == "loose" else 1.15)))
	return out

# give every man a place: the right men in front, and nobody crossing over needlessly
# along: which way the line runs, from his left to his right, when it is not square to the field
static func assign(men: Array[Unit], form: String, right: float, width := 0.0, along := Vector3.ZERO) -> Dictionary:
	var places := slots(men.size(), form, men[0].mounted, width)
	var way := along if along != Vector3.ZERO else Vector3(right, 0, 0)
	var order: Array[Unit] = men.duplicate()
	order.sort_custom(func(a: Unit, b: Unit) -> bool:
		var fa: int = FRONT.get(a.kind, 2)
		var fb: int = FRONT.get(b.kind, 2)
		return fa < fb if fa != fb else a.position.dot(way) < b.position.dot(way))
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
		rank.sort_custom(func(a: Unit, b: Unit) -> bool: return a.position.dot(way) < b.position.dot(way))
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
