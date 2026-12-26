# One man: what he sees, how brave he is, and what his body is doing.
class_name Soldier
extends Node3D

var team := 0
var hp := 100.0
var nerve := 0.5          # 0 coward .. 1 iron
var morale := 0.75
var stamina := 1.0
var state := "march"
var timer := 0.0          # time left in the current action
var cooldown := 0.0
var strike := -1.0        # time until the blow lands, or -1
var target: Soldier = null
var attackers := 0
var allies := 0
var foes := 0
var shield := false
var banner := false
var anim: AnimationPlayer
var gear: Array[MeshInstance3D] = []

func alive() -> bool:
	return state != "dead"

func play(name: String, speed := 1.0, blend := 0.18) -> void:
	if anim.current_animation != name:
		anim.play(name, blend, speed)

func once(name: String, speed := 1.0) -> float:
	anim.stop()
	anim.play(name, 0.12, speed)
	return anim.get_animation(name).length / speed

func face(point: Vector3, delta: float, rate := 9.0) -> void:
	var d := point - position
	if d.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * rate))
