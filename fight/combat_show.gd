class_name CombatShow
extends RefCounted
# What is seen and heard of the blows in combat.gd: blood, sparks, sounds, weapons flying. Looks only: nothing here may
# change a man, or roll the battle's dice.

const BLOOD := Color(0.55, 0.02, 0.02)
const SPARK := Color(1.0, 0.85, 0.45)

var fx: Fx

func _init(combat: Combat, effects: Fx) -> void:
	fx = effects
	combat.turned.connect(_turned)
	combat.thud.connect(func(at: Vector3) -> void: fx.sound("hit", at))
	combat.rode_into.connect(func(v: Unit) -> void: fx.sound("charge", v.position))
	combat.wounded.connect(func(at: Vector3, away: Vector3, damage: float) -> void: fx.burst(at, away, 8 + int(damage * 0.15), BLOOD, 3.5, 0.03))
	combat.scraped.connect(func(at: Vector3, away: Vector3) -> void: fx.burst(at, away, 6, BLOOD, 2.5, 0.03))
	combat.bled.connect(func(at: Vector3, size: float) -> void: fx.stain(at, size))
	combat.died.connect(_died)
	combat.dropped.connect(func(weapon: Node3D, speed: Vector3) -> void: fx.toss(weapon, speed, 0.04, Vector3.ZERO))
	combat.loosed.connect(func(at: Vector3) -> void: fx.sound("arrow", at))

func _turned(at: Vector3, back: Vector3, hard: bool) -> void:
	fx.burst(at, back, 6 if hard else 4, SPARK, 3.0 if hard else 2.5, 0.018 if hard else 0.015)
	fx.sound("clang", at)

func _died(v: Unit, at: Vector3, away: Vector3, heavy: bool) -> void:
	fx.sound("death", v.position + Vector3(0, 1.2, 0))
	fx.burst(at, away + Vector3(0, 0.3, 0), 14 if heavy else 8, BLOOD, 5.0 if heavy else 3.5, 0.035)
