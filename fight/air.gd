class_name Air
extends RefCounted
# Dust, smoke and fire: the pictures they are made of (art/air) and what draws them. A puff or a spark is thrown once and the
# graphics card carries it from there, so a field full of dust costs the battle nothing.

const ART := "res://art/air/"

static var _kept := {}

static func _material(path: String, pictures: Dictionary, order: int) -> ShaderMaterial:
	if not _kept.has(path):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		for what: String in pictures:
			if not _kept.has(pictures[what]):
				_kept[pictures[what]] = Pictures.plain(ART + pictures[what] + ".jpg")
			m.set_shader_parameter(what, _kept[pictures[what]])
		m.render_priority = order            # over the water, which paints out whatever was drawn before it
		_kept[path] = m
	return _kept[path]

static func cloud() -> ShaderMaterial:
	return _material("res://cloud.gdshader", {"puff_a": "puff_a", "puff_b": "puff_b", "puff_c": "puff_c"}, 10)

## how many puffs a cloud is drawn with
static func refine() -> void:
	cloud().set_shader_parameter("share", Quality.PUFFS[Quality.level])

static func flame() -> ShaderMaterial:
	return _material("res://flame.gdshader", {"heat": "flame"}, 11)

static func spark() -> ShaderMaterial:
	return _material("res://spark.gdshader", {}, 12)

static func card(feet := false) -> QuadMesh:
	var key := "card%d" % int(feet)
	if not _kept.has(key):
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		if feet:
			q.center_offset = Vector3(0, 0.5, 0)
		_kept[key] = q
	return _kept[key]

## many of one thing, none of them there yet
static func many(what: Mesh, look: Material, count: int, reach := 120.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = what
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	mm.custom_aabb = AABB(Vector3(-reach, -20, -reach), Vector3(reach * 2, 60, reach * 2))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## a fire: tongues, each [foot, how wide, how high, its moment, which way round]. soft: metres in which it fades into what it meets
static func fire(tongues: Array, soft := 0.25, hot := 1.0) -> MultiMeshInstance3D:
	var node := many(card(true), flame(), tongues.size(), 2.5)
	for i in tongues.size():
		var t: Array = tongues[i]
		node.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(t[1], t[2], t[1])), t[0]))
		node.multimesh.set_instance_custom_data(i, Color(t[3], t[4], hot, soft))
	return node

## the flame on a pot of pitch, or a torch
static func brand(tall: float, wide: float, luck := 0.0) -> MultiMeshInstance3D:
	var tongues := []
	for i in 3:
		tongues.append([Vector3(0, 0, 0).rotated(Vector3.UP, i * 2.1) + Vector3(0.12 * wide, 0, 0).rotated(Vector3.UP, i * 2.1 + luck), wide * (1.0 - 0.15 * i), tall * (1.0 - 0.18 * i), fposmod(luck * 3.7 + i * 0.37, 1.0), i % 2])
	return fire(tongues, 0.03)
