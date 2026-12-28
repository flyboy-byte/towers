class_name Crowd
extends RefCounted
# The men far off. Everyone who is dressed alike is drawn in one go, and the graphics card bends each of them from a
# book of poses: a page is every joint of a man in one moment of a stride, a blow or a fall, copied from a real man put
# into it. So a crowd walks, strikes and falls in step with its battle for next to no work. Looks only.

const PAGES := 2048
const WIDE := Sinew.SIZE * 3
const STEPS := 8                   # pages to a stride
const WALK := ["pace1.0", "pace1.1", "pace1.2", "pace1.3", "pace1.4", "pace1.5", "pace1.6", "pace1.7"]
const RUN := ["pace2.0", "pace2.1", "pace2.2", "pace2.3", "pace2.4", "pace2.5", "pace2.6", "pace2.7"]

class Stand:                       # one man's place in the crowd
	var many: MultiMesh
	var at := 0
	var patch := 0
	var shown := false
	var lies := false              # dead, and past needing a patch of shade
	var was := Transform3D()       # where he was put last
	var dark := Vector3.INF        # and his patch of shade
	var up := 0.0                  # how far above that he is drawn
	var pages := {}                # what he does -> its page, so that the book is asked but once
	var own_page := -1             # cached corpse pose page so leaving/entering near never leaks a page
	var from := 0                  # turning from one page to another
	var to := 0
	var part := 1.0
	var custom := Color(-1.0, -1.0, -1.0, -1.0)

var _book: Image
var _print: ImageTexture
var _new := false
var _pages := {}                   # what a page shows -> its number
var _next := 0                     # shared pages fill from the front, those of the dead from the back
var _last := PAGES
var _skin: ShaderMaterial
var _groups := {}                  # clothes -> [MultiMesh, how many places are taken]
var _nodes: Array[Node] = []
var _stands: Array[Stand] = []
var _shade: MultiMeshInstance3D    # a soft dark patch under each, where they cast no shadow
var _cast := false

func forget() -> void:
	for n in _nodes:
		n.queue_free()
	if _shade:
		_shade.queue_free()
		_shade = null
	_nodes.clear()
	_groups.clear()
	_stands.clear()
	_last = PAGES

func _open() -> void:
	_book = Image.create(WIDE, PAGES, false, Image.FORMAT_RGBAH)
	_print = ImageTexture.create_from_image(_book)
	_skin = ShaderMaterial.new()
	_skin.shader = load("res://soldier_far.gdshader")
	for p: Dictionary in _skin.shader.get_shader_uniform_list():
		_skin.set_shader_parameter(p.name, Men.skin.get_shader_parameter(p.name))
	_skin.set_shader_parameter("poses", _print)
	_cast = _casts()

func flush() -> void:
	if _new:
		_new = false
		_print.update(_book)

# ---------------------------------------------------------------- places
func _stand(u: Unit) -> Stand:
	if u.stand_in:
		return u.stand_in
	if _book == null:
		_open()
	var s := Stand.new()
	var key := "+".join(u.wears)
	if not _groups.has(key):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = Men.mesh(u.wears, Men.FAR)
		var node := _over_all(many, u)
		node.material_override = _skin
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_nodes.append(node)
		_groups[key] = [many, 0]
	if _shade == null:
		_shade = _over_all(_patches(), u)
		_shade.visible = not _cast
	var g: Array = _groups[key]
	s.many = g[0]
	s.at = g[1]
	g[1] += 1
	_room(s.many, g[1])
	s.patch = _stands.size()
	_room(_shade.multimesh, s.patch + 1)
	_stands.append(s)
	u.stand_in = s
	return s

# it holds men from all over the field
static func _over_all(many: MultiMesh, u: Unit) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	many.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 300, 1000))
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u.get_parent().add_child(node)
	return node

# room for so many; what stood there has to be put back
static func _room(many: MultiMesh, count: int) -> void:
	if many.instance_count < count:
		var had := many.buffer
		many.instance_count = maxi(8, count * 2)
		if had:
			had.resize(many.instance_count * (16 if many.use_custom_data else 12))
			many.buffer = had
	many.visible_instance_count = count

static func _patches() -> MultiMesh:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.0)])
	fade.offsets = PackedFloat32Array([0.35, 1.0])
	var round_fade := GradientTexture2D.new()
	round_fade.gradient = fade
	round_fade.fill = GradientTexture2D.FILL_RADIAL
	round_fade.fill_from = Vector2(0.5, 0.5)
	round_fade.fill_to = Vector2(0.5, 0.0)
	var dark := StandardMaterial3D.new()
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_texture = round_fade
	var flat := PlaneMesh.new()
	flat.size = Vector2(1.1, 1.1)
	flat.material = dark
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = flat
	return many

static func _casts() -> bool:
	return Quality.level >= Quality.HIGH

## where the card can take it they cast shadows of their own; elsewhere there is a patch under each
func refine() -> void:
	_cast = _casts()
	for n: GeometryInstance3D in _nodes:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _shade:
		_shade.visible = not _cast
	for s in _stands:
		s.dark = Vector3.INF

const AWAY := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -50, 0))

func hide(u: Unit) -> void:
	var s := u.stand_in
	if s and s.shown:
		s.shown = false
		s.many.set_instance_transform(s.at, AWAY)
		_shade.multimesh.set_instance_transform(s.patch, AWAY)

## put him where he is. Most of the time this is all that is done for a man of the crowd
func move(u: Unit) -> void:
	var s := u.stand_in
	var t := u.transform
	if s == null or t == s.was:      # no place in it: nobody is watching this battle
		return
	s.was = t
	t = t.scaled_local(Figure.SLIM)
	t.origin.y += s.up
	s.many.set_instance_transform(s.at, t)

## and on these pages of the book
func show(u: Unit, from: int, to: int, part: float) -> void:
	var s := _stand(u)
	var up := u._lift + Terrain.overhang(u.position.x, u.position.z)
	if up != s.up or not s.shown:
		s.up = up
		s.was = Transform3D()
		s.dark = Vector3.INF
	s.shown = true
	move(u)
	if u.state == "dead":
		if not s.lies:
			s.lies = true
			_shade.multimesh.set_instance_transform(s.patch, AWAY)
	elif not _cast and s.dark != u.position:
		s.dark = u.position
		_shade.multimesh.set_instance_transform(s.patch, Transform3D(Basis.IDENTITY, s.dark + Vector3(0, 0.04, 0)))
	var how := u.flesh.state
	var packed := Color(from, to, part, how.x + 1024.0 * (int(how.y) & 255) + 262144.0 * roundf(clampf(how.z, 0.0, 1.0) * 31.0))
	if packed != s.custom:
		s.custom = packed
		s.many.set_instance_custom_data(s.at, packed)

## turn to a page and stay there
func turn(u: Unit, page: int, delta: float, quick := 7.0) -> void:
	var s := _stand(u)
	if s.to != page:
		s.from = s.to if s.shown else page
		s.to = page
		s.part = 0.0 if s.shown else 1.0
	s.part = minf(1.0, s.part + delta * quick)
	show(u, s.from, s.to, smoothstep(0.0, 1.0, s.part))

## walk: two pages of the stride, and how far he is between them
func stride(u: Unit, delta: float) -> void:
	var s := _stand(u)
	var at := fposmod(u.walk / TAU, 1.0) * STEPS
	var pace: Array = WALK if u._gait < 1.45 else RUN
	var a := page(u, pace[int(at) % STEPS])
	var b := page(u, pace[(int(at) + 1) % STEPS])
	s.from = a
	s.to = b if at - floorf(at) > 0.5 else a
	s.part = 1.0
	show(u, a, b, at - floorf(at))

# ---------------------------------------------------------------- pages
## the page that shows a man of this kind doing this, written the first time it is asked for
func page(u: Unit, what: String) -> int:
	var s := _stand(u)
	var at: int = s.pages.get(what, -1)
	if at < 0:
		var key := "%s%d %s" % [u.kind, u.number % 2, what]
		at = _pages.get(key, -1)
		if at < 0:
			at = _next % PAGES
			_next += 1
			_pages[key] = at
			Lod.pose_as(u, what, write.bind(u, at))
		s.pages[what] = at
	return at

## a page of his own, for a man who has come to rest
func own(u: Unit) -> int:
	if _book == null:
		_open()
	var s := _stand(u)
	if s.own_page >= 0:
		return s.own_page
	_last -= 1
	if _last <= _next:
		_last = PAGES - 1          # more dead than the book has pages: the first of them share
	s.own_page = _last
	write(u, _last)
	return _last

func write(u: Unit, at: int) -> void:
	for i in Sinew.SIZE:
		var t := u.flesh.joint(i)
		var b := t.basis
		_book.set_pixel(i * 3, at, Color(b.x.x, b.y.x, b.z.x, t.origin.x))
		_book.set_pixel(i * 3 + 1, at, Color(b.x.y, b.y.y, b.z.y, t.origin.y))
		_book.set_pixel(i * 3 + 2, at, Color(b.x.z, b.y.z, b.z.z, t.origin.z))
	_new = true
