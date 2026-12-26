class_name Fx
extends Node3D
# Blood and sparks.

var stains: Array[MeshInstance3D] = []
var blood: StandardMaterial3D

func _ready() -> void:
	blood = StandardMaterial3D.new()
	blood.albedo_color = Color(0.45, 0.03, 0.03)
	blood.roughness = 0.35

func stain(at: Vector3, r: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Unit.cyl(1.0, 1.0, 0.004, 9)
	m.material_override = blood
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.position = Vector3(at.x, World.ground(at.x, at.z) + 0.05 + randf() * 0.01, at.z)
	m.rotation.y = randf() * TAU
	m.scale = Vector3(r * 0.3, 1, r * 0.2)
	create_tween().tween_property(m, "scale", Vector3(r, 1, r * randf_range(0.6, 1.0)), 2.0)
	stains.append(m)
	if stains.size() > 400:
		stains.pop_front().queue_free()

func burst(at: Vector3, dir: Vector3, n: int, color: Color, v: float, size: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = Unit.box(size * 2, size * 2, size * 2)
	p.material_override = Unit.mat(color)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = 0.5
	p.direction = dir + Vector3(0, 0.6, 0)
	p.spread = 35
	p.initial_velocity_min = v * 0.4
	p.initial_velocity_max = v
	p.gravity = Vector3(0, -11, 0)
	add_child(p)
	p.position = at
	p.emitting = true
	get_tree().create_timer(0.9).timeout.connect(p.queue_free)

# kind: "swing", "clang", "hit", "death", "arrow", "charge". Sound lives here.
func sound(_kind: String, _at: Vector3) -> void:
	pass
