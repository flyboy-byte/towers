class_name Rocks
extends RefCounted
# Loose stones, cobbles and boulders: three scanned rocks, turned and stretched so no two look alike.

const ART := "res://art/rock/"
const PLOT := 24.0                 # stones this near each other are drawn together, so that those out of sight are not

static var _data := []
static var _meshes := {}
static var look: ShaderMaterial

static func ready() -> void:
	if _data:
		return
	_data = Men.read(ART + "rocks.bin").rocks
	look = ShaderMaterial.new()
	look.shader = load("res://rock.gdshader")
	var names := ["rock0", "rock1", "rock2"]
	look.set_shader_parameter("look", Pictures.colors(ART, names))
	Pictures.relief(look, "shape", ART, names.map(func(n: String) -> String: return n + "_r"))
	look.set_shader_parameter("drift", Pictures.plain("res://art/land/drift.jpg"))

static func _mesh(which: int, how: String) -> ArrayMesh:
	var d: Dictionary = _data[which][how]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = d.v
	a[Mesh.ARRAY_NORMAL] = d.n
	a[Mesh.ARRAY_TANGENT] = d.t
	a[Mesh.ARRAY_TEX_UV] = d.uv
	a[Mesh.ARRAY_INDEX] = d.i
	var cut := ImporterMesh.new()
	cut.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	cut.generate_lods(25.0, 60.0, [])
	return cut.get_mesh()

## stones: where each lies (a stone a metre long before it is scaled), how mossy, how pale
static func lay(under: Node3D, stones: Array, r: RandomNumberGenerator) -> void:
	ready()
	var heaps := {}
	for s: Array in stones:
		var at: Transform3D = s[0]
		var size := at.basis.get_scale().x
		var b := at.basis
		var o := at.origin
		var key := [2 if size > 0.9 and r.randf() < 0.6 else r.randi() % 2, "near" if size > 0.45 else "far", floori(o.x / PLOT), floori(o.z / PLOT)]
		if not heaps.has(key):
			heaps[key] = PackedFloat32Array()
		heaps[key].append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, float(key[0]), World.ground(o.x, o.z), s[1], s[2]])
	for key: Array in heaps:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		var stone := [key[0], key[1]]
		if not _meshes.has(stone):
			_meshes[stone] = _mesh(key[0], key[1])
		many.mesh = _meshes[stone]
		many.instance_count = heaps[key].size() / 16
		many.buffer = heaps[key]
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[1] == "near" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		under.add_child(node)
