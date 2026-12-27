class_name LooksEngine
extends RefCounted
# The bolt thrower and the man behind it. He is posed like any other man; the
# engine hangs beside him and Gear winds it. He keeps every joint a man has.

static func dress(u: Figure, team: int) -> void:
	var face := randi() % 4
	u.mounted = false
	u.seat = 0.94
	u.gear = Gear.new("ballista")
	u.body = Figure.joint(u.rig, Vector3.ZERO)
	var back := Vector3(0, 0, -0.95)
	LooksMen.legs(u, team, "crew", face, back)
	u.torso = Figure.piece(u.body, back + Vector3(0, 0.94, 0), Figure.made("tcrew%d" % team, Figure._torso.bind(team, "crossbow", 5)))
	u.head = Figure.piece(u.torso, Vector3(0, 0.64, 0), Figure.made("hcrew%d%d" % [team, face], Figure._head.bind(team, "crossbow", 0, face)))
	LooksMen.arms(u, team, "crew", 0, face)
	u.weapon = Figure.joint(u.elbow_r, Vector3.ZERO)      # his hands are empty

	var machine := Figure.joint(u.rig, Vector3(0, 0, 0.1))
	u.gear.machine = machine
	Figure.piece(machine, Vector3.ZERO, Figure.made("ballista%d" % team, _frame.bind(team)))
	for x in [-1.0, 1.0]:
		u.gear.wheels.append(Figure.piece(machine, Vector3(0.66 * x, 0.52, 0.42), Figure.made("bwheel%d" % team, _wheel.bind(team))))
		# the two halves of the string run from the arm tips to the slider
		u.gear.strings.append(Figure.piece(machine, Vector3(1.12 * x, 1.12, 0.62), Figure.made("bstring", _string), false))
	u.gear.slider = Figure.piece(machine, Vector3(0, 1.12, 0.62), Figure.made("bclaw", _claw), false)
	Figure.piece(u.gear.slider, Vector3.ZERO, Figure.made("bbolt%d" % team, _bolt.bind(team)), false)
	u.scale = Vector3.ONE * 1.12

static func _wheel(s: Figure.Sculpt, _r: RandomNumberGenerator, team: int) -> void:
	var R := 0.52
	for i in 16:
		var a := i * TAU / 16.0
		var b := (i + 1) * TAU / 16.0
		s.tube([[Vector3(0, sin(a) * R, cos(a) * R), 0.055, 0.055], [Vector3(0, sin(b) * R, cos(b) * R), 0.055, 0.055]], Figure.WOOD.darkened(0.12), Figure.HIDE, 6)
		s.tube([[Vector3(0, sin(a) * (R + 0.04), cos(a) * (R + 0.04)), 0.045, 0.02], [Vector3(0, sin(b) * (R + 0.04), cos(b) * (R + 0.04)), 0.045, 0.02]], Figure.DULL.darkened(0.2), Figure.STEEL, 5)
	for i in 8:
		var a := i * TAU / 8.0
		s.tube([[Vector3.ZERO, 0.035, 0.035], [Vector3(0, sin(a) * R, cos(a) * R), 0.028, 0.028]], Figure.WOOD, Figure.HIDE, 6)
	s.tube([[Vector3(-0.1, 0, 0), 0.1, 0.1], [Vector3(0.1, 0, 0), 0.1, 0.1]], Figure.TEAM[team], Figure.HIDE, 10)

static func _frame(s: Figure.Sculpt, r: RandomNumberGenerator, team: int) -> void:
	var col := LooksMen.banner(team, r)
	var dev: Color = Figure.DEVICE[team]
	var oak := Figure.WOOD.darkened(0.1)
	var beam := func(a: Vector3, b: Vector3, thick: float, c: Color) -> void:
		s.tube([[a, thick, thick], [b, thick, thick]], c, Figure.HIDE, 6)
	# axle, post and trail
	beam.call(Vector3(-0.66, 0.52, 0.42), Vector3(0.66, 0.52, 0.42), 0.06, oak.darkened(0.2))
	beam.call(Vector3(0, 0.52, 0.42), Vector3(0, 1.0, 0.5), 0.11, oak)
	beam.call(Vector3(0, 0.55, 0.38), Vector3(0, 0.03, -0.55), 0.08, oak)
	for x in [-0.3, 0.3]:
		beam.call(Vector3(0, 0.95, 0.5), Vector3(x, 0.52, 0.42), 0.045, oak)
	# the long stock the bolt runs on, and the winch at its tail
	s.block(Vector3(0, 1.02, 0.3), Vector3(0.18, 0.13, 1.75), oak.darkened(0.15), Figure.HIDE)
	beam.call(Vector3(-0.24, 1.02, -0.48), Vector3(0.24, 1.02, -0.48), 0.055, Figure.DULL)
	for x: float in [-0.24, 0.24]:
		for i in 4:
			var a := i * TAU / 4.0 + 0.4
			beam.call(Vector3(x, 1.02, -0.48), Vector3(x, 1.02 + sin(a) * 0.17, -0.48 + cos(a) * 0.17), 0.022, oak)
	# the head: a heavy frame holding two twisted skeins
	for y in [0.9, 1.36]:
		s.block(Vector3(0, y, 1.08), Vector3(1.0, 0.1, 0.24), oak, Figure.HIDE)
		for x in [-0.34, 0.34]:
			s.tube([[Vector3(x, y - 0.075, 1.08), 0.1, 0.1], [Vector3(x, y + 0.075, 1.08), 0.1, 0.1]], Figure.IRON, Figure.STEEL, 10)
	for x: float in [-1.0, 1.0]:
		beam.call(Vector3(x * 0.48, 0.88, 1.08), Vector3(x * 0.48, 1.4, 1.08), 0.06, oak)
		beam.call(Vector3(x * 0.16, 0.88, 1.08), Vector3(x * 0.16, 1.4, 1.08), 0.045, oak)
		s.tube([[Vector3(x * 0.34, 0.92, 1.08), 0.075, 0.075], [Vector3(x * 0.34, 1.13, 1.08), 0.06, 0.06], [Vector3(x * 0.34, 1.34, 1.08), 0.075, 0.075]], LooksMen.ROPE, Figure.CLOTH, 9, 0.0, TAU, 0, 0.25)
		# the arm, swept out and back
		s.tube([[Vector3(x * 0.34, 1.12, 1.08), 0.07, 0.085], [Vector3(x * 0.78, 1.12, 0.93), 0.05, 0.065], [Vector3(x * 1.14, 1.12, 0.6), 0.028, 0.035]], oak.lightened(0.1), Figure.HIDE, 8)
		s.tube([[Vector3(x * 0.72, 1.12, 0.96), 0.064, 0.082], [Vector3(x * 0.84, 1.12, 0.88), 0.06, 0.076]], Figure.DULL, Figure.STEEL, 8, 0.0, TAU, 0)
		# painted front plates in the army's colour
		s.block(Vector3(x * 0.34, 1.13, 1.22), Vector3(0.3, 0.6, 0.045), col, Figure.HIDE)
		s.block(Vector3(x * 0.34, 1.13, 1.248), Vector3(0.09, 0.42, 0.012), dev, Figure.HIDE)
		for y: float in [0.86, 1.4]:
			s.block(Vector3(x * 0.34, y, 1.249), Vector3(0.31, 0.05, 0.014), Figure.DULL, Figure.STEEL)
	# a little standard on the frame
	beam.call(Vector3(0.48, 1.4, 1.08), Vector3(0.48, 2.2, 1.08), 0.022, oak)
	for x in [-0.007, 0.007]:
		s.flat([Vector3(0.48 + x, 2.18, 1.08), Vector3(0.48 + x, 1.82, 1.08), Vector3(0.48 + x, 1.98, 0.5)], Vector3(signf(x), 0, 0), col, Figure.CLOTH)
	# spare bolts laid by
	for i in 3:
		var x := 0.34 + i * 0.07
		beam.call(Vector3(x, 0.05, -0.3), Vector3(x + 0.02, 0.07, 0.7), 0.022, Figure.WOOD)
		beam.call(Vector3(x + 0.02, 0.07, 0.7), Vector3(x + 0.023, 0.073, 0.85), 0.032, Figure.IRON)

# one unit of string along +z, stretched and aimed each frame
static func _string(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3.ZERO, 0.014, 0.014], [Vector3(0, 0, 1), 0.014, 0.014]], LooksMen.WHITE, Figure.CLOTH, 4)

static func _claw(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.block(Vector3(0, -0.01, 0), Vector3(0.11, 0.08, 0.1), Figure.IRON, Figure.STEEL)

static func _bolt(s: Figure.Sculpt, _r: RandomNumberGenerator, team: int) -> void:
	s.tube([[Vector3(0, 0.035, 0.02), 0.024, 0.024], [Vector3(0, 0.035, 1.08), 0.022, 0.022]], Figure.WOOD.lightened(0.15), Figure.HIDE, 6)
	s.tube([[Vector3(0, 0.035, 1.06), 0.038, 0.038], [Vector3(0, 0.035, 1.12), 0.065, 0.03], [Vector3(0, 0.035, 1.3), 0.002, 0.002]], Color(0.78, 0.81, 0.86), Figure.STEEL, 4)
	for y in [Vector3(0.075, 0, 0), Vector3(-0.075, 0, 0), Vector3(0, 0.075, 0)]:
		s.flat([Vector3(0, 0.035, 0.07), Vector3(0, 0.035, 0.28), Vector3(0, 0.035, 0.1) + y], Vector3(y.y, -y.x, 0).normalized(), Figure.TEAM[team], Figure.CLOTH)
		s.flat([Vector3(0, 0.035, 0.07), Vector3(0, 0.035, 0.28), Vector3(0, 0.035, 0.1) + y], Vector3(-y.y, y.x, 0).normalized(), Figure.TEAM[team], Figure.CLOTH)
