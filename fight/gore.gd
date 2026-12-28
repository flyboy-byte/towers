class_name Gore
extends RefCounted
# What a battle spills and burns stays on the ground: one picture of the whole field, red for blood and green for ashes, that
# the ground, the grass, the stones and the planks all read. Nothing here is ever taken away again.

const CELL := 0.2                    # metres to a dot
const ROOM := 6.0                    # metres kept beyond the edges of the field
const PAUSE := 0.16                  # seconds between two looks at it

static var _dots := PackedByteArray()
static var _img: Image
static var seen: ImageTexture
static var _nx := 0
static var _nz := 0
static var span := Vector2.ONE
static var _new := false
static var _wait := 0.0

static func start(half: float, edge: float) -> void:
	span = Vector2(half + ROOM, edge + ROOM)
	_nx = int(round(span.x * 2.0 / CELL))
	_nz = int(round(span.y * 2.0 / CELL))
	_dots = PackedByteArray()
	_dots.resize(_nx * _nz * 2)
	_img = Image.create_from_data(_nz, _nx, false, Image.FORMAT_RG8, _dots)
	seen = ImageTexture.create_from_image(_img)
	_new = false
	_wait = 0.0

static func tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("gore", seen)
	m.set_shader_parameter("gore_span", span)

## a pool of blood `r` metres across its half, or a drop if it is small
static func spill(at: Vector3, r: float) -> void:
	_lay(at, r + CELL * 0.6, minf(0.50 + r * 0.9, 1.0), 0)

## burnt black out to `r`
static func burn(at: Vector3, r: float) -> void:
	_lay(at, r * 1.25, 1.6, 1)

# highest in the middle and nothing at the rim: the shaders fray it
static func _lay(at: Vector3, r: float, full: float, which: int) -> void:
	if _dots.is_empty():
		return
	var x := (at.x + span.x) / CELL - 0.5
	var z := (at.z + span.y) / CELL - 0.5
	var far := r / CELL
	var far2 := far * far
	var inv_far := 1.0 / maxf(far, 0.0001)
	for i in range(maxi(0, ceili(x - far)), mini(_nx, floori(x + far) + 1)):
		var dx := i - x
		var dx2 := dx * dx
		var row := i * _nz
		for j in range(maxi(0, ceili(z - far)), mini(_nz, floori(z + far) + 1)):
			var dz := j - z
			var d2 := dx2 + dz * dz
			if d2 >= far2:
				continue
			var in_ := 1.0 - sqrt(d2) * inv_far
			var k := (row + j) * 2 + which
			var v := int(255.0 * minf(in_ * full, 1.0))
			if v > _dots[k]:
				_dots[k] = v
	_new = true

static func show(delta: float) -> void:
	_wait -= delta
	if not _new or _wait > 0.0:
		return
	_wait = PAUSE
	_new = false
	_img.set_data(_nz, _nx, false, Image.FORMAT_RG8, _dots)
	seen.update(_img)
