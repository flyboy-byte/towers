class_name Gear
extends RefCounted
# The odd extra for a man who carries something that moves: a drum to beat, a
# net to throw, a flame, an engine to wind. Looks only: nothing here may change
# who wins, so it never moves him and never touches the Luck.

var kind := ""
var spare: Array[Node3D] = []      # what he holds besides his weapon
var flame: Node3D
var machine: Node3D
var wheels: Array[Node3D] = []
var strings: Array[Node3D] = []
var slider: Node3D
var pennon: Node3D                 # on the engine: it flies down the wind however the engine stands
var _clock := randf() * 10.0
var _wound := 1.0                  # how far the engine is wound back

func _init(what := "") -> void:
	kind = what

# every frame, alive or dead
func tick(u: Unit, delta: float) -> void:
	_clock += delta
	if machine:
		_engine(u, delta)
	if flame and u.state == "dead":
		flame.visible = false

# laid over the man's pose once it is on his joints
func after(u: Unit) -> void:
	var busy := u.move != "" or u.guard != "" or u.state in ["flee", "down", "yield", "cheer"]
	match kind:
		"heavy_spear":
			for i in spare.size():
				spare[i].visible = u.shots > i
		"netman":
			spare[0].visible = u.shots > 0
		"firepot":
			flame.visible = u.shots > 0
			# the flame stands up however the pot is held
			flame.global_basis = Basis.IDENTITY
		"drummer":
			if busy:
				spare[0].rotation = Vector3(PI / 2, 0, 0)
				return
			# sticks up and down on the drum in turn
			for i in 2:
				var side := i * 2 - 1
				var beat := maxf(0.0, sin(_clock * 7.0 + i * PI))
				var arm: Node3D = [u.arm_r, u.arm_l][i]
				var elbow: Node3D = [u.elbow_r, u.elbow_l][i]
				arm.rotation = Vector3(-0.45 - beat * 0.2, 0, side * 0.3)
				elbow.rotation = Vector3(-1.15 - beat * 0.65, 0, 0)
				var stick: Node3D = u.weapon if i == 0 else spare[0]
				stick.basis = (arm.basis * elbow.basis).orthonormalized().inverse() * Basis.from_euler(Vector3(0.55 - beat * 0.7, -side * 0.4, 0))
		"ballista":
			if u.state in ["flee", "cheer", "yield", "down"]:
				return
			# both hands on the winch
			var turn := sin(_clock * 6.0) * (0.3 if _wound < 1.0 else 0.0)
			u.torso.rotation.x = 0.28 + turn * 0.3
			u.arm_r.rotation = Vector3(-0.95 - turn, 0, 0.05)
			u.arm_l.rotation = Vector3(-0.95 + turn, 0, -0.05)
			u.elbow_r.rotation.x = -0.45 + turn
			u.elbow_l.rotation.x = -0.45 - turn

# ---------------------------------------------------------------- the engine
func _engine(u: Unit, delta: float) -> void:
	var w := 1.0 - exp(-6.0 * delta)
	pennon.global_basis = machine.global_basis if u.state == "dead" else Basis.from_scale(machine.global_basis.get_scale())
	for wheel in wheels:
		wheel.rotation.x += u._ahead * delta / 0.55
	var loosed: bool = u.move == "shoot" and u.swing >= u.move_hit
	var want := 1.0
	if loosed:
		want = 0.0
	elif u.move != "shoot" and u.cooldown > 0.0:
		want = clampf(1.0 - u.cooldown / maxf(u.k.pause, 0.1), 0.0, 1.0)
	_wound = want if loosed else move_toward(_wound, want, delta * 1.5)
	var dead: bool = u.state == "dead"
	if dead:
		_wound = 0.0
		# the engine is wrecked with its man: down on one wheel
		machine.rotation.z = lerpf(machine.rotation.z, 0.3 * u.side, w)
		machine.rotation.x = lerpf(machine.rotation.x, 0.08, w)
		machine.position.y = lerpf(machine.position.y, -0.12, w)
	var at := Vector3(0, 1.12, lerpf(0.62, -0.28, _wound))
	slider.position = at
	# the bolt is laid on once the string is most of the way back
	slider.get_child(0).visible = not dead and not loosed and _wound > 0.7
	for s in strings:
		var d := at - s.position
		s.basis = Basis.looking_at(-d.normalized(), Vector3.UP).scaled_local(Vector3(1, 1, d.length()))
