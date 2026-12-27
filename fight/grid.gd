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
var _x := PackedFloat32Array()     # by slot, where each man stood when the grid was built
var _z := PackedFloat32Array()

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
	for i in n:
		var u := men[i]
		if not u.alive():
			_of[i] = -1
			continue
		var p := Vector2(u.position.x, u.position.z)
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
	_x.resize(_ids.size())
	_z.resize(_ids.size())
	var next := _start.duplicate()
	for i in n:
		var c := _of[i]
		if c >= 0:
			var s := next[c]
			_ids[s] = i
			_x[s] = men[i].position.x
			_z[s] = men[i].position.z
			next[c] = s + 1

func _column(x: float) -> int:
	return clampi(int((x - _from.x) / CELL), 0, _nx - 1)

func _row(z: float) -> int:
	return clampi(int((z - _from.y) / CELL), 0, _nz - 1)

# The men of one square (in roll order) who may be within far of a place; this
# looks only at where they stood, so it is the cheap way to leave most of them out.
func close(c: int, x: float, z: float, far: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	far += SLACK
	var square := far * far
	for s in range(_start[c], _start[c + 1]):
		var dx := _x[s] - x
		var dz := _z[s] - z
		if dx * dx + dz * dz <= square:
			out.append(_ids[s])
	return out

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

# as near(), for both sides, but already sieved by where they stood
func around(at: Vector3, r: float) -> PackedInt32Array:
	var x := at.x
	var z := at.z
	r += SLACK
	var square := r * r
	var x0 := _column(x - r)
	var x1 := _column(x + r)
	var out := PackedInt32Array()
	for team in 2:
		for row in range(_row(z - r), _row(z + r) + 1):
			var from := team * _cells + row * _nx
			for s in range(_start[from + x0], _start[from + x1 + 1]):
				var dx := _x[s] - x
				var dz := _z[s] - z
				if dx * dx + dz * dz <= square:
					out.append(_ids[s])
	return out

# is any living man of that side closer than far?
func any_within(team: int, at: Vector3, far: float) -> bool:
	var square := far * far
	for c in occupied[team]:
		if gap(c, at.x, at.z) < far:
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
