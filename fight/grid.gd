class_name Grid
extends RefCounted
# Where every living man is, sorted into squares at the start of each tick, so
# nobody has to look at the whole army to find his neighbours. A man is known by
# his place in the roll (Unit.number, the index into `men`).
#
# The squares are as of the start of the tick: every query reaches SLACK further
# than asked, and the caller still checks the man as he is now (distance, alive).

const CELL := 3.0
const SLACK := 0.75        # further than a man can get in one tick
const BIG := 4             # squares to a side of a block

var men: Array[Unit]
var banners: Array = [[], []]      # standard bearers, by side
var occupied: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]     # squares holding each side
var lo := PackedVector2Array()     # the room the men of a square really take (x, z)
var hi := PackedVector2Array()
# squares gathered into blocks, so a far search can pass over many at once
var blocks: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]      # blocks holding each side
var within: Array[PackedInt32Array] = []      # the occupied squares of a block
var block_lo := PackedVector2Array()
var block_hi := PackedVector2Array()
var _bx := 0
var _bcells := 0

var _nx := 0
var _nz := 0
var _cells := 0            # squares per side; side 1's follow side 0's
var _from := Vector2.ZERO
var _start := PackedInt32Array()
var _ids := PackedInt32Array()
var _of := PackedInt32Array()
# For the men making up their minds, which happens before anyone moves: until then
# these are exact, and a loop over them costs far less than asking each man.
var spots := PackedVector3Array()  # by slot, where each man stood when the grid was built
var fled := PackedByteArray()      # by slot, 1 for a man running away
var slot := PackedInt32Array()     # where to find a man in the two above, by number

func _init(roll: Array[Unit]) -> void:
	men = roll
	_from = Vector2(-World.half - 9.0, -World.edge - 9.0)
	_nx = ceili(-_from.x * 2.0 / CELL)
	_nz = ceili(-_from.y * 2.0 / CELL)
	_cells = _nx * _nz
	_start.resize(_cells * 2 + 1)
	lo.resize(_cells * 2)
	hi.resize(_cells * 2)
	_bx = (_nx + BIG - 1) / BIG
	_bcells = _bx * ((_nz + BIG - 1) / BIG)
	within.resize(_bcells * 2)
	block_lo.resize(_bcells * 2)
	block_hi.resize(_bcells * 2)

func build() -> void:
	var n := men.size()
	_start.fill(0)
	_of.resize(n)
	for team in 2:
		occupied[team].clear()
		banners[team].clear()
		for b in blocks[team]:
			within[b].clear()
		blocks[team].clear()
	var stood := PackedVector3Array()
	stood.resize(n)
	for i in n:
		var u := men[i]
		if u.state == "dead" or u.state == "gone" or u.safe:
			_of[i] = -1
			continue
		var at := u.position
		stood[i] = at
		var p := Vector2(at.x, at.z)
		var c := u.team * _cells + _row(p.y) * _nx + _column(p.x)
		_of[i] = c
		if _start[c + 1] == 0:
			occupied[u.team].append(c)
			lo[c] = p
			hi[c] = p
		else:
			lo[c] = lo[c].min(p)
			hi[c] = hi[c].max(p)
		_start[c + 1] += 1
		if u.kind == "standard":
			banners[u.team].append(u)
	for team in 2:
		for c in occupied[team]:
			var at := c - team * _cells
			var b := team * _bcells + (at / _nx / BIG) * _bx + (at % _nx) / BIG
			if within[b].is_empty():
				blocks[team].append(b)
				block_lo[b] = lo[c]
				block_hi[b] = hi[c]
			else:
				block_lo[b] = block_lo[b].min(lo[c])
				block_hi[b] = block_hi[b].max(hi[c])
			within[b].append(c)
	for c in range(1, _start.size()):
		_start[c] += _start[c - 1]
	_ids.resize(_start[_cells * 2])
	spots.resize(_ids.size())
	fled.resize(_ids.size())
	slot.resize(n)
	var next := _start.duplicate()
	for i in n:
		var c := _of[i]
		if c >= 0:
			var s := next[c]
			_ids[s] = i
			spots[s] = stood[i]
			fled[s] = 1 if men[i].state == "flee" else 0
			slot[i] = s
			next[c] = s + 1

func _column(x: float) -> int:
	return clampi(int((x - _from.x) / CELL), 0, _nx - 1)

func _row(z: float) -> int:
	return clampi(int((z - _from.y) / CELL), 0, _nz - 1)

# how far off the nearest man of a square can be, at the least
func gap(c: int, x: float, z: float) -> float:
	var a := lo[c]
	var b := hi[c]
	var dx := maxf(maxf(a.x - x, x - b.x), 0.0)
	var dz := maxf(maxf(a.y - z, z - b.y), 0.0)
	return sqrt(dx * dx + dz * dz) - SLACK

# Everyone who may be within r of a place: a few more than that, never fewer.
# team -1 is both sides. In square order; sort() it if the order of the roll matters.
func near(at: Vector3, r: float, team := -1) -> PackedInt32Array:
	r += SLACK
	var x0 := _column(at.x - r)
	var x1 := _column(at.x + r)
	var z0 := _row(at.z - r)
	var z1 := _row(at.z + r)
	var out := PackedInt32Array()
	for t in (2 if team < 0 else 1):
		var base := (t if team < 0 else team) * _cells
		for z in range(z0, z1 + 1):
			var a := _start[base + z * _nx + x0]
			var b := _start[base + z * _nx + x1 + 1]
			if b > a:
				out.append_array(_ids.slice(a, b))
	return out

# as near(), but nobody further off than r. Only while men make up their minds: see `spots`.
func just(at: Vector3, r: float, team := -1) -> PackedInt32Array:
	r += 0.01
	var x0 := _column(at.x - r)
	var x1 := _column(at.x + r) + 1
	var z0 := _row(at.z - r) * _nx
	var z1 := _row(at.z + r) * _nx + 1
	var out := PackedInt32Array()
	for t in (2 if team < 0 else 1):
		var base := (t if team < 0 else team) * _cells
		for row in range(base + z0, base + z1, _nx):
			for s in range(_start[row + x0], _start[row + x1]):
				if at.distance_to(spots[s]) < r:
					out.append(_ids[s])
	return out

# The friends and foes on their feet within 4 m of a man, and the friends running
# within 6 m. Only while men make up their minds: see `spots`.
func about(u: Unit) -> Vector3i:
	var at := u.position
	var x0 := _column(at.x - 6.01)
	var x1 := _column(at.x + 6.01) + 1
	var z0 := _row(at.z - 6.01)
	var z1 := _row(at.z + 6.01)
	var allies := 0
	var foes := 0
	var running := 0
	var own := u.team * _cells
	for row in range(own + z0 * _nx, own + z1 * _nx + 1, _nx):
		for s in range(_start[row + x0], _start[row + x1]):
			var d := at.distance_to(spots[s])
			if d < 4.0 and not fled[s]:
				allies += 1
			elif d < 6.0 and fled[s]:
				running += 1
	# he is not his own company
	if fled[slot[u.number]]:
		running -= 1
	else:
		allies -= 1
	x0 = _column(at.x - 4.01)
	x1 = _column(at.x + 4.01) + 1
	var other := (1 - u.team) * _cells
	for row in range(other + _row(at.z - 4.01) * _nx, other + _row(at.z + 4.01) * _nx + 1, _nx):
		for s in range(_start[row + x0], _start[row + x1]):
			if at.distance_to(spots[s]) < 4.0 and not fled[s]:
				foes += 1
	return Vector3i(allies, foes, running)

# is any living man of that side closer than far?
func any_within(team: int, at: Vector3, far: float) -> bool:
	var square := far * far
	var x := at.x
	var z := at.z
	var room := far + SLACK
	for b in blocks[team]:
		var a := block_lo[b]
		var e := block_hi[b]
		if a.x - x >= room or x - e.x >= room or a.y - z >= room or z - e.y >= room:
			continue
		for c in within[b]:
			if gap(c, x, z) < far:
				for s in range(_start[c], _start[c + 1]):
					var u := men[_ids[s]]
					if u.alive() and u.position.distance_squared_to(at) < square:
						return true
	return false

# the closest living man of that side within far, or null
func nearest(team: int, at: Vector3, far := 1e9) -> Unit:
	var best: Unit = null
	var least := far
	for c in occupied[team]:
		if gap(c, at.x, at.z) < least:
			for s in range(_start[c], _start[c + 1]):
				var u := men[_ids[s]]
				if u.alive():
					var d := u.position.distance_to(at)
					if d < least:
						least = d
						best = u
	return best
