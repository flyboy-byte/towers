class_name LooksMen
extends RefCounted
# The men who came later, and the odd ones. All of them medieval. Same joints as anyone else
# (see figure.gd), so every pose works on them; only the meshes differ.

const KINDS := ["heavy_spear", "sergeant", "spearman", "netman", "drummer", "berserker", "firepot", "surgeon", "carpenter"]
const BRASS := Color(0.76, 0.58, 0.22)
const CLAY := Color(0.70, 0.52, 0.30)
const ROPE := Color(0.78, 0.66, 0.42)
const BEAR := Color(0.44, 0.28, 0.14)
const WHITE := Color(0.86, 0.83, 0.74)

# a bright team colour, for the things that must be seen across the field
static func banner(team: int, r: RandomNumberGenerator) -> Color:
	return Figure.TEAM[team].darkened(r.randf_range(0.0, 0.12))

static func dress(u: Figure, team: int, kind: String) -> void:
	var face := randi() % 4
	var lot := randi() % 4
	var k := "%s%d%d" % [kind, team, lot]
	u.mounted = false
	u.seat = 0.94
	u.body = Figure.joint(u.rig, Vector3.ZERO)
	legs(u, team, kind, face, Vector3.ZERO)
	u.torso = Figure.piece(u.body, Vector3(0, 0.94, 0), Figure.made("t" + k + str(face), _torso.bind(team, kind, lot, face)))
	u.head = Figure.piece(u.torso, Vector3(0, 0.64, 0), Figure.made("h" + k + str(face), _head.bind(team, kind, lot, face)))
	arms(u, team, kind, lot, face)
	u.weapon = Figure.joint(u.elbow_r, Vector3(0, -0.6, 0) - u.elbow_r.position)
	Figure.piece(u.weapon, Vector3.ZERO, Figure.made("w" + k, _weapon.bind(team, kind, lot)))

	var tall := randf_range(0.97, 1.04)
	match kind:
		"heavy_spear":
			_shield(u, Vector3(0.02, -0.5, 0.21), Figure.made("pavise%d%d" % [team, lot], _pavise.bind(team, lot)))
			u.gear = Gear.new(kind)
			# two throwing spears across his back, gone as he throws them
			for i in 2:
				var p := Figure.piece(u.torso, Vector3(-0.09 + i * 0.13, 0.25, -0.2 - i * 0.02), Figure.made("dart", _dart))
				p.rotation = Vector3(-0.06, 0, -0.3 - i * 0.14)
				u.gear.spare.append(p)
		"spearman":
			_shield(u, Vector3(0.06, -0.54, 0.19), Figure.made("round%d%d" % [team, lot], _round.bind(team, lot)))
		"netman":
			u.gear = Gear.new(kind)
			u.gear.spare.append(Figure.piece(u.elbow_l, Vector3(0, -0.6, 0.02) - u.elbow_l.position, Figure.made("net%d" % team, _net.bind(team))))
		"sergeant":
			tall *= 1.08
		"drummer":
			u.gear = Gear.new(kind)
			u.gear.spare.append(Figure.piece(u.elbow_l, Vector3(0, -0.6, 0) - u.elbow_l.position, Figure.made("w" + k, _weapon.bind(team, kind, lot))))
		"berserker":
			tall *= 1.12
		"firepot":
			u.gear = Gear.new(kind)
			var flame := MeshInstance3D.new()
			flame.mesh = Figure.made("flame", _flame)
			flame.material_override = fire()
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame.position = Vector3(0, 0.15, 0)
			u.weapon.add_child(flame)
			u.gear.flame = flame
		"surgeon":
			# rolled white linen bandage in his left hand
			Figure.piece(u.elbow_l, Vector3(0, -0.58, 0.03) - u.elbow_l.position, Figure.made("bandage_roll", _bandage_roll))
		"carpenter":
			# heavy work build
			tall *= 1.04
	u.scale = Vector3(tall * 1.14, tall * 1.02, tall * 1.14)

static func fire() -> StandardMaterial3D:
	if not Figure.cache.has("fire"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		Figure.cache["fire"] = m
	return Figure.cache["fire"]

static func _shield(u: Figure, at: Vector3, m: ArrayMesh) -> void:
	u.shield_node = Figure.piece(u.elbow_l, at - u.elbow_l.position, m)
	u.shield_node.rotation = Vector3(0.65, 0.12, 0)

# `shift` moves the whole man, for one who serves an engine
static func legs(u: Figure, team: int, kind: String, face: int, shift: Vector3) -> void:
	var style := randi() % 6
	var type := "hose"
	if kind == "sergeant":
		type = "plate"
	elif kind == "berserker":
		type = "furleg"
		style = 2
	for i in 2:
		var side := i * 2 - 1
		var lk := "%d%s%d" % [team, type, style]
		var hip := Figure.piece(u.body, shift + Vector3(0.11 * side, 0.94, 0), Figure.made("thigh" + lk, Figure._thigh.bind(team, lk, style, face)))
		# the net man goes rolled to the knee
		var low := "%dbare%d%d" % [team, style, face] if kind == "netman" else lk
		var shin := Figure.made("shin" + low, Figure._shin.bind(team, low, style, face))
		u.legs.append(hip)
		u.knees.append(Figure.piece(hip, Vector3(0, -0.47, 0), shin, false))

static func arms(u: Figure, team: int, kind: String, lot: int, face: int) -> void:
	for side: float in [-1.0, 1.0]:
		var key := "arm%s%d%d%d%s" % [kind, team, lot, face, "r" if side < 0 else "l"]
		var make := _arm.bind(team, kind, face, side)
		var bend := Vector3(side * 0.028, -0.29, -0.022)
		var upper := Figure.piece(u.torso, Vector3(0.23 * side, 0.5, 0), Figure.half(key, make, bend, false), false)
		var fore := Figure.piece(upper, bend, Figure.half(key, make, bend, true), false)
		if side < 0:
			u.arm_r = upper
			u.elbow_r = fore
		else:
			u.arm_l = upper
			u.elbow_l = fore

static func _arm(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, kind: String, face: int, side: float) -> void:
	var skin: Color = Figure.SKINS[face]
	var cloth := banner(team, r)
	var elbow := Vector3(side * 0.028, -0.29, -0.022)
	var wrist := Vector3(side * 0.004, -0.548, -0.002)
	var thick := 1.18 if kind == "berserker" else 1.0
	var top := Vector3(-side * 0.035, 0.052, 0)
	s.tube([[top, 0.025, 0.035], [Vector3(-side * 0.008, 0.02, 0), 0.075 * thick, 0.082 * thick], [Vector3(side * 0.012, -0.07, 0), 0.068 * thick, 0.072 * thick], [Vector3(side * 0.022, -0.18, -0.012), 0.058 * thick, 0.063 * thick], [elbow, 0.046 * thick, 0.05 * thick]], skin, Figure.SKIN, 9, 0.0, TAU, 1)
	s.tube([[elbow, 0.047 * thick, 0.05 * thick], [elbow.lerp(wrist, 0.25), 0.052 * thick, 0.054 * thick], [elbow.lerp(wrist, 0.7), 0.037 * thick, 0.037 * thick], [wrist, 0.029, 0.031]], skin, Figure.SKIN, 9, 0.0, TAU, 0)
	if kind in ["drummer", "firepot", "crew", "netman", "surgeon", "carpenter"]:
		# a coarse sleeve to the elbow
		var wool: Color = Figure.EARTH[1].darkened(0.1) if kind == "netman" else (Figure.EARTH[2].darkened(0.06) if kind == "surgeon" else cloth)
		s.tube([[top, 0.035, 0.045], [Vector3(-side * 0.006, 0.022, 0), 0.085, 0.092], [Vector3(side * 0.014, -0.08, 0), 0.08, 0.083], [Vector3(side * 0.02, -0.165, -0.01), 0.068, 0.072]], wool, Figure.CLOTH, 9, 0.0, TAU, 1, 0.1)
		if kind in ["netman", "surgeon", "carpenter"]:
			var cuff_col: Color = wool.lightened(0.12) if kind == "netman" else (WHITE if kind == "surgeon" else cloth.lightened(0.14))
			s.tube([[Vector3(side * 0.019, -0.14, -0.009), 0.077, 0.081], [Vector3(side * 0.022, -0.19, -0.012), 0.073, 0.077]], cuff_col, Figure.CLOTH, 9, 0.0, TAU, 0)
	s.tube([[wrist, 0.028, 0.027], [Vector3(0, -0.585, 0.004), 0.04, 0.04], [Vector3(0, -0.625, 0.008), 0.041, 0.043], [Vector3(0, -0.655, 0.008), 0.025, 0.028]], skin, Figure.SKIN, 8)
	s.tube([[Vector3(-side * 0.028, -0.57, 0.012), 0.018, 0.018], [Vector3(-side * 0.038, -0.605, 0.042), 0.015, 0.015], [Vector3(-side * 0.02, -0.63, 0.05), 0.01, 0.01]], skin, Figure.SKIN, 5)
	match kind:
		"heavy_spear", "sergeant", "spearman":
			# a whole sleeve: mail for the first two, quilted linen for the spearman
			var mail := kind != "spearman"
			var col: Color = Figure.RINGS if mail else Figure.LINEN.darkened(0.08)
			var m: Vector3 = Figure.MAIL if mail else Figure.CLOTH
			s.tube([[top, 0.035, 0.045], [Vector3(-side * 0.006, 0.022, 0), 0.084, 0.091], [Vector3(side * 0.014, -0.08, 0), 0.077, 0.08], [elbow, 0.058, 0.061], [elbow.lerp(wrist, 0.3), 0.056, 0.058], [elbow.lerp(wrist, 0.9), 0.038, 0.039]], col, m, 9, 0.0, TAU, 1, 0.0 if mail else 0.14)
			s.tube([[elbow.lerp(wrist, 0.55), 0.052, 0.053], [wrist + Vector3(0, 0.012, 0), 0.04, 0.041]], Figure.LEATHER, Figure.HIDE, 9, 0.0, TAU, 0)
			if kind == "sergeant":
				s.tube([[elbow + Vector3(0, 0.055, 0), 0.056, 0.058], [elbow, 0.072, 0.074], [elbow - Vector3(0, 0.055, 0), 0.052, 0.054]], Figure.IRON, Figure.STEEL, 9, 0.0, TAU, 0)
				s.tube([[wrist + Vector3(0, 0.02, 0), 0.042, 0.043], [Vector3(0, -0.62, 0.008), 0.047, 0.049], [Vector3(0, -0.655, 0.008), 0.028, 0.03]], Figure.LEATHER.darkened(0.2), Figure.HIDE, 8)
		"berserker":
			s.tube([[elbow.lerp(wrist, 0.45), 0.058, 0.06], [elbow.lerp(wrist, 0.92), 0.04, 0.041]], Figure.LEATHER, Figure.HIDE, 9, 0.0, TAU, 0)
			# a band of war paint in the army's colour
			s.tube([[Vector3(side * 0.012, -0.08, 0), 0.084, 0.089], [Vector3(side * 0.018, -0.14, -0.008), 0.077, 0.082]], cloth, Figure.SKIN, 9, 0.0, TAU, 0)
		"drummer":
			s.tube([[elbow.lerp(wrist, 0.65), 0.052, 0.052], [wrist, 0.04, 0.041]], Figure.DEVICE[team], Figure.CLOTH, 9, 0.0, TAU, 0)
		"firepot":
			s.tube([[elbow.lerp(wrist, 0.1), 0.06, 0.062], [elbow.lerp(wrist, 0.95), 0.042, 0.043]], Figure.LEATHER.darkened(0.3), Figure.HIDE, 9, 0.0, TAU, 0)
		"surgeon":
			s.tube([[elbow.lerp(wrist, 0.62), 0.050, 0.052], [wrist, 0.038, 0.039]], WHITE, Figure.CLOTH, 9, 0.0, TAU, 0)
		"carpenter":
			s.tube([[elbow.lerp(wrist, 0.50), 0.054, 0.056], [wrist, 0.040, 0.042]], Figure.LEATHER.lightened(0.06), Figure.HIDE, 9, 0.0, TAU, 0)

# ---------------------------------------------------------------- bodies
const TRUNK := [[-0.09, 0.14, 0.1], [0.04, 0.158, 0.113], [0.13, 0.137, 0.102], [0.3, 0.172, 0.13, 0.008], [0.43, 0.197, 0.134, 0.004], [0.52, 0.19, 0.11], [0.585, 0.11, 0.078], [0.61, 0.06, 0.06]]

static func _tunic(s: Figure.Sculpt, col: Color, hem: float) -> void:
	s.lathe(TRUNK, col, Figure.CLOTH, 12)
	s.lathe([[hem, 0.215, 0.168], [-0.1, 0.182, 0.136], [0.04, 0.164, 0.12]], col, Figure.CLOTH, 14, 0.0, TAU, 0, 0.14)

static func _belt(s: Figure.Sculpt) -> void:
	s.lathe([[0.045, 0.19, 0.146], [0.105, 0.178, 0.138]], Figure.LEATHER, Figure.HIDE, 12, 0.0, TAU, 0)
	s.block(Vector3(0, 0.075, 0.147), Vector3(0.06, 0.055, 0.02), BRASS, Figure.STEEL)

static func _cloak(s: Figure.Sculpt, col: Color, low: float) -> void:
	s.lathe([[low, 0.34, 0.11, -0.21], [0.05, 0.27, 0.1, -0.13], [0.35, 0.235, 0.11, -0.075], [0.55, 0.225, 0.125, -0.02], [0.61, 0.11, 0.09]], col, Figure.CLOTH, 10, PI - 1.5, PI + 1.5, 0, 0.18)
	for x in [-0.12, 0.12]:
		s.tube([[Vector3(x, 0.54, 0.11), 0.028, 0.028], [Vector3(x, 0.54, 0.155), 0.02, 0.02]], BRASS, Figure.STEEL, 8)

static func _torso(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, kind: String, lot: int, face: int) -> void:
	var col := banner(team, r)
	var skin: Color = Figure.SKINS[face]
	match kind:
		"heavy_spear":
			# a long mail shirt, a short tabard over it and a mail collar
			s.lathe(TRUNK, Figure.RINGS, Figure.MAIL, 12)
			s.lathe([[-0.34, 0.215, 0.168], [-0.1, 0.182, 0.136], [0.04, 0.164, 0.12]], Figure.RINGS, Figure.MAIL, 14, 0.0, TAU, 0)
			var over := [[-0.24, 0.222, 0.175], [-0.1, 0.19, 0.144], [0.05, 0.172, 0.128], [0.13, 0.15, 0.116], [0.3, 0.186, 0.144, 0.008], [0.43, 0.21, 0.148, 0.004], [0.52, 0.2, 0.122]]
			for side in [0.0, PI]:
				s.lathe(over, col, Figure.CLOTH, 6, side - 1.05, side + 1.05, 0, 0.07)
			s.lathe([[0.47, 0.235, 0.17], [0.55, 0.2, 0.13], [0.62, 0.085, 0.085]], Figure.RINGS.lightened(0.06), Figure.MAIL, 14, 0.0, TAU, 0)
			_belt(s)
		"sergeant":
			# mail, and over it a long surcoat in the army's colour with its band
			s.lathe(TRUNK, Figure.RINGS, Figure.MAIL, 12)
			s.lathe([[-0.36, 0.212, 0.165], [-0.1, 0.182, 0.136], [0.04, 0.164, 0.12]], Figure.RINGS, Figure.MAIL, 14, 0.0, TAU, 0)
			var coat := [[-0.45, 0.245, 0.195], [-0.1, 0.192, 0.146], [0.05, 0.174, 0.13], [0.13, 0.152, 0.118], [0.3, 0.188, 0.146, 0.008], [0.43, 0.212, 0.15, 0.004], [0.53, 0.203, 0.124], [0.595, 0.115, 0.09]]
			for side in [0.0, PI]:
				s.lathe(coat, col, Figure.CLOTH, 8, side - 1.3, side + 1.3, 0, 0.08)
			for side in [0.0, PI]:
				s.lathe([[0.27, 0.19, 0.152, 0.008], [0.37, 0.212, 0.156, 0.006]], Figure.DEVICE[team], Figure.CLOTH, 8, side - 1.25, side + 1.25, 0)
			s.lathe([[-0.45, 0.251, 0.201], [-0.39, 0.241, 0.191]], Figure.DEVICE[team], Figure.CLOTH, 14, 0.0, TAU, 0)
			s.lathe([[0.53, 0.15, 0.108], [0.6, 0.085, 0.082], [0.65, 0.07, 0.072]], Figure.IRON, Figure.STEEL, 10, 0.0, TAU, 0)
			_belt(s)
			_cloak(s, col.darkened(0.25), -0.64)
		"spearman":
			# a quilted coat to mid thigh, parted in the army's colour and undyed linen
			var linen := Figure.LINEN.darkened(r.randf() * 0.14)
			var jack := [[-0.33, 0.228, 0.178], [-0.1, 0.19, 0.144], [0.04, 0.17, 0.126], [0.13, 0.152, 0.116], [0.3, 0.19, 0.146, 0.008], [0.43, 0.213, 0.15, 0.004], [0.52, 0.202, 0.122], [0.59, 0.115, 0.088], [0.63, 0.075, 0.072]]
			s.lathe(jack, col, Figure.CLOTH, 7, 0.0, PI, 0, 0.18)
			s.lathe(jack, linen, Figure.CLOTH, 7, PI, TAU, 0, 0.18)
			_belt(s)
		"netman":
			# an old wool jerkin open at the neck, a sash in the army's colour, a knife
			var wool: Color = Figure.EARTH[3].lerp(Figure.EARTH[0], r.randf())
			s.lathe(TRUNK, wool, Figure.CLOTH, 12, 0.0, TAU, 3, 0.12)
			s.lathe([[-0.24, 0.21, 0.165], [-0.1, 0.18, 0.134], [0.04, 0.166, 0.122]], wool.darkened(0.1), Figure.CLOTH, 12, 0.0, TAU, 0, 0.2)
			s.flat([Vector3(-0.055, 0.6, 0.1), Vector3(0.055, 0.6, 0.1), Vector3(0.0, 0.4, 0.152)], Vector3(0, 0.3, 1).normalized(), skin, Figure.SKIN)
			s.lathe([[0.02, 0.183, 0.14], [0.15, 0.165, 0.128]], col, Figure.CLOTH, 14, 0.0, TAU, 0, 0.2)
			s.tube([[Vector3(0.13, 0.05, 0.13), 0.03, 0.015], [Vector3(0.17, -0.22, 0.17), 0.022, 0.01]], col, Figure.CLOTH, 6)
			# a coil of spare line hung at the hip
			for k in 3:
				var mid := Vector3(0.205 + k * 0.012, -0.08 - k * 0.012, 0.03)
				for n in 12:
					var a := n * TAU / 12.0
					var b := (n + 1) * TAU / 12.0
					s.tube([[mid + Vector3(0, sin(a) * 0.095, cos(a) * 0.075), 0.011, 0.011], [mid + Vector3(0, sin(b) * 0.095, cos(b) * 0.075), 0.011, 0.011]], ROPE.darkened(0.12 * k), Figure.CLOTH, 4)
			s.tube([[Vector3(-0.19, -0.14, 0.06), 0.008, 0.008], [Vector3(-0.19, 0.06, 0.09), 0.028, 0.018]], Figure.BLACK, Figure.HIDE, 6)
			s.tube([[Vector3(-0.19, 0.06, 0.09), 0.015, 0.015], [Vector3(-0.19, 0.15, 0.1), 0.017, 0.017]], Figure.WOOD, Figure.HIDE, 6)
		"drummer":
			_tunic(s, col, -0.34)
			s.lathe([[-0.35, 0.219, 0.172], [-0.29, 0.21, 0.164]], Figure.DEVICE[team], Figure.CLOTH, 14, 0.0, TAU, 0)
			# a fur mantle, and the sling that takes the weight
			s.lathe([[0.42, 0.245, 0.17], [0.54, 0.225, 0.14], [0.61, 0.11, 0.1]], Color(0.56, 0.45, 0.3), Figure.CLOTH, 14, 0.0, TAU, 0, 0.3)
			for x in [-0.14, 0.14]:
				s.tube([[Vector3(x, 0.53, -0.1), 0.025, 0.012], [Vector3(x, 0.6, 0.03), 0.028, 0.012], [Vector3(x * 1.2, 0.42, 0.18), 0.028, 0.012], [Vector3(x, 0.24, 0.24), 0.025, 0.012]], Figure.LEATHER, Figure.HIDE, 6)
			_belt(s)
			_drum(s, team, col)
		"berserker":
			s.lathe([[-0.09, 0.145, 0.102], [0.04, 0.16, 0.115], [0.13, 0.145, 0.11], [0.3, 0.19, 0.142, 0.01], [0.44, 0.23, 0.15, 0.008], [0.53, 0.22, 0.12], [0.59, 0.118, 0.085], [0.615, 0.07, 0.066]], skin, Figure.SKIN, 12)
			for x in [-0.09, 0.09]:
				s.tube([[Vector3(x * 1.4, 0.45, 0.125), 0.06, 0.025], [Vector3(x, 0.43, 0.14), 0.085, 0.035], [Vector3(x * 0.15, 0.45, 0.138), 0.03, 0.02]], skin, Figure.SKIN, 8)
				# claw stripes of war paint
				s.tube([[Vector3(x * 1.5, 0.36, 0.14), 0.006, 0.006], [Vector3(x * 0.8, 0.29, 0.158), 0.016, 0.006], [Vector3(x * 0.2, 0.18, 0.125), 0.006, 0.006]], col, Figure.SKIN, 5)
			# the bear on his back: a thick shaggy cape to the hips, forepaws knotted on the chest
			var fur := bear(lot)
			s.lathe([[0.0, 0.25, 0.12, -0.13], [0.15, 0.25, 0.13, -0.11], [0.33, 0.29, 0.17, -0.07], [0.52, 0.33, 0.2, -0.035], [0.62, 0.22, 0.17, -0.03], [0.67, 0.08, 0.1, -0.02]], fur.darkened(0.2), Figure.CLOTH, 16, PI - 1.9, PI + 1.9, 0)
			# hundreds of fine locks, so it is a pelt and not scales
			var rows := [[0.08, 0.25, 0.13, -0.11], [0.24, 0.27, 0.15, -0.09], [0.42, 0.31, 0.185, -0.05], [0.58, 0.27, 0.19, -0.03]]
			for i in 9:
				var at := i * (rows.size() - 1) / 8.0
				var lo: Array = rows[int(at)]
				var hi: Array = rows[mini(int(at) + 1, rows.size() - 1)]
				var f := at - int(at)
				var y := lerpf(lo[0], hi[0], f)
				var wide := lerpf(lo[1], hi[1], f)
				var deep := lerpf(lo[2], hi[2], f)
				var back := lerpf(lo[3], hi[3], f)
				for j in 24:
					var a := PI - 1.82 + j * 0.158 + r.randf_range(-0.08, 0.08)
					var from := Vector3(sin(a) * wide, y + 0.04 + r.randf_range(-0.03, 0.03), cos(a) * deep + back)
					var drop := r.randf_range(0.11, 0.23)
					var to := Vector3(sin(a + r.randf_range(-0.12, 0.12)) * (wide + 0.018), y + 0.04 - drop, cos(a) * (deep + 0.022) + back)
					_tuft(s, from, to, r.randf_range(0.016, 0.028), fur.lightened(r.randf_range(0.0, 0.09)))
			# the hind paws swing at his hips
			for x in [-1.0, 1.0]:
				s.tube([[Vector3(x * 0.19, 0.05, -0.2), 0.05, 0.035], [Vector3(x * 0.27, -0.2, -0.18), 0.036, 0.03], [Vector3(x * 0.28, -0.28, -0.16), 0.058, 0.035]], fur, Figure.CLOTH, 8)
			for x in [-1.0, 1.0]:
				s.tube([[Vector3(x * 0.19, 0.6, 0.01), 0.08, 0.06], [Vector3(x * 0.14, 0.47, 0.14), 0.055, 0.04], [Vector3(x * 0.05, 0.35, 0.17), 0.04, 0.035], [Vector3(x * 0.04, 0.27, 0.17), 0.05, 0.03]], fur, Figure.CLOTH, 8, 0.0, TAU, 3, 0.25)
				for i in 3:
					s.tube([[Vector3(x * 0.04 + (i - 1) * 0.022, 0.265, 0.19), 0.008, 0.008], [Vector3(x * 0.04 + (i - 1) * 0.028, 0.215, 0.2), 0.001, 0.001]], WHITE, Figure.HIDE, 4)
			s.lathe([[-0.38, 0.225, 0.178], [-0.15, 0.19, 0.147], [0.05, 0.172, 0.128]], col, Figure.CLOTH, 14, 0.0, TAU, 0, 0.2)
			s.lathe([[-0.4, 0.229, 0.182], [-0.34, 0.219, 0.172]], Figure.DEVICE[team], Figure.CLOTH, 14, 0.0, TAU, 0)
			_belt(s)
		"firepot":
			_tunic(s, col, -0.3)
			# scorched leather apron, chin to shin
			var hide := Figure.LEATHER.lightened(0.14).darkened(r.randf() * 0.1)
			s.lathe([[-0.45, 0.235, 0.19], [-0.1, 0.19, 0.147], [0.04, 0.172, 0.127], [0.13, 0.15, 0.116], [0.3, 0.185, 0.143, 0.008], [0.46, 0.19, 0.142]], hide, Figure.HIDE, 8, -0.95, 0.95, 0)
			s.lathe([[0.04, 0.18, 0.135], [0.09, 0.17, 0.129]], Figure.BLACK, Figure.HIDE, 12, 0.0, TAU, 0)
			for i in 3:
				s.tube([[Vector3(-0.08 + i * 0.07, -0.12 - i * 0.09, 0.168 + i * 0.012), 0.04, 0.004], [Vector3(-0.06 + i * 0.07, -0.17 - i * 0.09, 0.172 + i * 0.012), 0.012, 0.004]], Figure.BLACK, Figure.HIDE, 6)
			# the satchel: a basket of stoppered pots on the hip and more on the back
			s.tube([[Vector3(0.17, 0.54, 0.07), 0.02, 0.015], [Vector3(-0.02, 0.36, 0.168), 0.025, 0.012], [Vector3(-0.2, 0.08, 0.11), 0.025, 0.012]], Figure.BLACK, Figure.HIDE, 6)
			for at: Vector3 in [Vector3(-0.27, -0.02, 0.07), Vector3(-0.28, -0.04, -0.1), Vector3(-0.1, 0.19, -0.23), Vector3(0.11, 0.17, -0.23), Vector3(0.0, 0.37, -0.23)]:
				_pot(s, at, 0.095, col)
			s.lathe([[-0.02, 0.19, 0.08, -0.21], [0.09, 0.22, 0.1, -0.21]], Figure.WOOD, Figure.HIDE, 10, 0.0, TAU, 1, 0.3)
			s.tube([[Vector3(-0.28, -0.14, 0.07), 0.05, 0.05], [Vector3(-0.28, -0.06, -0.01), 0.075, 0.12]], Figure.WOOD, Figure.HIDE, 8, 0.0, TAU, 1, 0.3)
		"surgeon":
			# dark wool coat under a crisp white linen barber-surgeon apron with crimson smears
			var coat := Figure.EARTH[2].darkened(0.08)
			_tunic(s, coat, -0.38)
			# white apron down the front + sash tied behind
			s.lathe([[-0.48, 0.238, 0.192], [-0.1, 0.190, 0.148], [0.04, 0.172, 0.128], [0.13, 0.152, 0.118], [0.3, 0.188, 0.146, 0.008], [0.47, 0.192, 0.146]], WHITE, Figure.CLOTH, 10, -1.05, 1.05, 0)
			# bright team shoulder mantle/collar so side reads instantly from battle camera
			s.lathe([[0.46, 0.235, 0.175], [0.55, 0.205, 0.135], [0.61, 0.095, 0.09]], col, Figure.CLOTH, 14, 0.0, TAU, 0, 0.12)
			# waist tie & white bow tails in back
			s.lathe([[0.04, 0.184, 0.142], [0.10, 0.175, 0.135]], Figure.LEATHER, Figure.HIDE, 12, 0.0, TAU, 0)
			s.tube([[Vector3(-0.04, 0.06, -0.145), 0.025, 0.012], [Vector3(-0.08, -0.22, -0.19), 0.020, 0.01]], WHITE, Figure.CLOTH, 5)
			s.tube([[Vector3(0.04, 0.06, -0.145), 0.025, 0.012], [Vector3(0.09, -0.20, -0.19), 0.020, 0.01]], WHITE, Figure.CLOTH, 5)
			# blood stains on apron front
			var crimson := Color(0.50, 0.05, 0.04)
			s.block(Vector3(-0.04, -0.06, 0.160), Vector3(0.10, 0.13, 0.012), crimson, Figure.CLOTH)
			s.block(Vector3(0.06, -0.24, 0.176), Vector3(0.07, 0.08, 0.012), crimson.darkened(0.15), Figure.CLOTH)
			# cross-body leather strap + bulging surgeon satchel with rolled bandages + brass flask
			s.tube([[Vector3(-0.14, 0.52, 0.09), 0.024, 0.012], [Vector3(0.04, 0.28, 0.165), 0.024, 0.012], [Vector3(0.24, 0.04, 0.06), 0.024, 0.012]], Figure.LEATHER, Figure.HIDE, 5)
			s.block(Vector3(0.24, -0.05, 0.01), Vector3(0.11, 0.20, 0.20), Figure.LEATHER.lightened(0.06), Figure.HIDE)
			s.block(Vector3(0.285, 0.02, 0.01), Vector3(0.04, 0.09, 0.21), Figure.LEATHER.darkened(0.15), Figure.HIDE)
			# two white linen bandage rolls peeking out of satchel top + spare roll slung on back
			for z_off in [-0.045, 0.045]:
				s.tube([[Vector3(0.24, 0.04, z_off), 0.034, 0.034], [Vector3(0.24, 0.13, z_off), 0.034, 0.034]], WHITE, Figure.CLOTH, 8)
			s.tube([[Vector3(-0.12, 0.26, -0.19), 0.055, 0.055], [Vector3(0.12, 0.26, -0.19), 0.055, 0.055]], WHITE, Figure.CLOTH, 10)
			# brass medicine flask on left hip
			s.tube([[Vector3(-0.20, -0.06, 0.06), 0.048, 0.048], [Vector3(-0.20, 0.03, 0.06), 0.026, 0.026], [Vector3(-0.20, 0.07, 0.06), 0.032, 0.032]], BRASS, Figure.STEEL, 8)
		"carpenter":
			# team wool tunic under heavy russet leather work apron & tool belt
			_tunic(s, col, -0.34)
			var apron := Figure.LEATHER.lightened(0.18)
			s.lathe([[-0.48, 0.236, 0.190], [-0.1, 0.189, 0.146], [0.04, 0.172, 0.128], [0.13, 0.152, 0.118], [0.3, 0.188, 0.145, 0.008], [0.46, 0.190, 0.144]], apron, Figure.HIDE, 10, -1.0, 1.0, 0)
			# wide leather tool belt + brass buckle + pouches + handsaw & chisel
			s.lathe([[0.03, 0.196, 0.152], [0.115, 0.184, 0.143]], Figure.LEATHER.darkened(0.2), Figure.HIDE, 12, 0.0, TAU, 0)
			s.block(Vector3(0, 0.075, 0.152), Vector3(0.068, 0.06, 0.022), BRASS, Figure.STEEL)
			s.block(Vector3(0.22, -0.03, 0.04), Vector3(0.09, 0.16, 0.15), Figure.LEATHER.darkened(0.1), Figure.HIDE)
			s.block(Vector3(-0.22, -0.03, 0.05), Vector3(0.08, 0.15, 0.14), Figure.LEATHER.darkened(0.1), Figure.HIDE)
			# hanging iron handsaw at left hip
			s.block(Vector3(-0.25, -0.22, -0.03), Vector3(0.015, 0.34, 0.08), Figure.IRON, Figure.STEEL)
			s.block(Vector3(-0.25, -0.02, -0.03), Vector3(0.035, 0.09, 0.06), Figure.WOOD.darkened(0.15), Figure.HIDE)
			# spare chisel/pegs on right hip
			for j in 2:
				s.tube([[Vector3(0.23, 0.04, -0.02 + j * 0.05), 0.014, 0.014], [Vector3(0.23, 0.16, -0.02 + j * 0.05), 0.018, 0.018]], Figure.WOOD.lightened(0.1), Figure.HIDE, 5)
			# THREE pale sawn timber boards lashed diagonally across his back (unmistakable from wide camera!)
			var pine := Color(0.76, 0.60, 0.36)
			var oak_edge := Color(0.58, 0.42, 0.24)
			var tilt := Basis(Vector3(0, 0, 1), -0.34)
			for i in 3:
				var off := Vector3((i - 1) * 0.105, 0.28 + (i % 2) * 0.04, -0.195 - (i % 2) * 0.025)
				s.block(off, Vector3(0.092, 0.96, 0.034), pine if i != 1 else oak_edge.lightened(0.15), Figure.HIDE, tilt)
			# hemp rope lashing across boards and over shoulders
			s.tube([[Vector3(-0.16, 0.50, 0.09), 0.022, 0.014], [Vector3(-0.08, 0.48, -0.19), 0.022, 0.014], [Vector3(0.14, 0.14, -0.22), 0.024, 0.014], [Vector3(0.14, 0.10, 0.12), 0.022, 0.014]], ROPE, Figure.CLOTH, 5)
			s.tube([[Vector3(-0.19, 0.18, -0.21), 0.022, 0.014], [Vector3(0.19, 0.36, -0.21), 0.022, 0.014]], ROPE.darkened(0.1), Figure.CLOTH, 5)
	s.mud(-0.5, -0.15, 0.45)

# brown bear, or for one in four a grey wolf
static func bear(lot: int) -> Color:
	return BEAR.lightened(0.05 * lot) if lot < 3 else Color(0.46, 0.44, 0.41)

# a lock of hair lying down the hide, thin and pointed
static func _tuft(s: Figure.Sculpt, from: Vector3, to: Vector3, w: float, col: Color) -> void:
	var out := Vector3(from.x, 0, from.z).normalized()
	s.tube([[from, w * 0.6, w * 0.6], [from.lerp(to, 0.4) + out * 0.022, w, w * 0.7], [to, 0.001, 0.001]], col, Figure.CLOTH, 3, 0.0, TAU, 0)

# a round clay pot, stoppered with a rag in the army's colour
static func _pot(s: Figure.Sculpt, at: Vector3, size: float, rag: Color) -> void:
	var rows := []
	for row in [[-1.0, 0.45], [-0.6, 0.9], [0.0, 1.05], [0.55, 0.82], [0.85, 0.4], [1.2, 0.46]]:
		rows.append([at + Vector3(0, row[0] * size, 0), row[1] * size, row[1] * size])
	s.tube(rows, CLAY, Figure.HIDE, 10)
	s.tube([[at + Vector3(0, size * 0.02, 0), size * 1.09, size * 1.09], [at + Vector3(0, size * 0.22, 0), size * 1.06, size * 1.06]], Figure.LEATHER, Figure.HIDE, 10, 0.0, TAU, 0)
	s.tube([[at + Vector3(0, size * 0.82, 0), size * 0.47, size * 0.47], [at + Vector3(0, size * 1.0, 0), size * 0.47, size * 0.47]], Figure.LEATHER, Figure.HIDE, 10, 0.0, TAU, 0)
	s.tube([[at + Vector3(0, size * 1.2, 0), size * 0.3, size * 0.3], [at + Vector3(size * 0.2, size * 1.6, 0), size * 0.22, size * 0.22], [at + Vector3(size * 0.6, size * 1.75, 0), 0.006, 0.006]], rag.lerp(WHITE, 0.35), Figure.CLOTH, 6)

# the great drum, slung before him with its painted head tipped up to the sticks
static func _drum(s: Figure.Sculpt, team: int, col: Color) -> void:
	var mid := Vector3(0, 0.02, 0.36)
	var d := Vector3(0, 0.45, 0.89).normalized()
	var R := 0.31
	var at := func(t: float, grow: float, c: Color) -> Array:
		return [mid + d * t, R * grow, R * grow, c]
	s.tube([at.call(-0.17, 1.0, col), at.call(-0.05, 1.05, col), at.call(0.05, 1.05, col), at.call(0.15, 1.0, col)], col, Figure.HIDE, 18)
	for t in [-0.17, 0.13]:
		s.tube([at.call(t, 1.08, Figure.WOOD), at.call(t + 0.045, 1.08, Figure.WOOD)], Figure.WOOD, Figure.HIDE, 18, 0.0, TAU, 0)
	# the skin, and the army's sign on it
	s.tube([at.call(0.16, 0.99, WHITE), at.call(0.172, 0.98, WHITE)], WHITE, Figure.HIDE, 18)
	s.tube([at.call(0.174, 0.55, col), at.call(0.178, 0.55, col)], col, Figure.HIDE, 18)
	s.tube([at.call(0.18, 0.26, Figure.DEVICE[team]), at.call(0.185, 0.22, Figure.DEVICE[team])], col, Figure.HIDE, 8)
	# rope lacing zigzag round the shell
	var u := Vector3.RIGHT
	var w := d.cross(u)
	for i in 14:
		var a := i * TAU / 14.0
		var b := (i + 0.5) * TAU / 14.0
		var c := (i + 1) * TAU / 14.0
		var p := mid + d * -0.14 + (u * sin(a) + w * cos(a)) * R * 1.1
		var q := mid + d * 0.14 + (u * sin(b) + w * cos(b)) * R * 1.1
		var e := mid + d * -0.14 + (u * sin(c) + w * cos(c)) * R * 1.1
		s.tube([[p, 0.01, 0.01], [q, 0.01, 0.01]], ROPE, Figure.CLOTH, 4)
		s.tube([[q, 0.01, 0.01], [e, 0.01, 0.01]], ROPE, Figure.CLOTH, 4)

# ---------------------------------------------------------------- heads
static func _head(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, kind: String, lot: int, face: int) -> void:
	var hair: Color = Figure.pick(r, Figure.HAIR)
	var col := banner(team, r)
	Figure._face(s, r, "coif" if kind == "heavy_spear" else "nasal", face, hair)
	match kind:
		"heavy_spear":
			# mail coif, and an iron cap with a nose guard over it
			Figure._hood(s, Figure.RINGS, Figure.MAIL, 0.0)
			var metal := Figure.IRON if lot < 3 else Figure.DULL
			s.lathe([[0.15, 0.108, 0.124], [0.205, 0.102, 0.116], [0.27, 0.068, 0.078], [0.325, 0.004, 0.005]], metal, Figure.STEEL, 10)
			s.lathe([[0.148, 0.114, 0.13], [0.174, 0.113, 0.129]], metal.darkened(0.3), Figure.STEEL, 14, 0.0, TAU, 0)
			s.block(Vector3(0, 0.118, 0.122), Vector3(0.024, 0.09, 0.012), metal, Figure.STEEL)
		"sergeant":
			Figure._aventail(s, 0.155)
			# a rounded helm with a painted band and one plume, standing up and back
			s.lathe([[0.14, 0.108, 0.124], [0.21, 0.104, 0.118], [0.27, 0.075, 0.087], [0.3, 0.015, 0.018]], Figure.IRON, Figure.STEEL, 12)
			s.lathe([[0.168, 0.112, 0.128], [0.208, 0.109, 0.123]], col, Figure.HIDE, 14, 0.0, TAU, 0)
			s.tube([[Vector3(0, 0.29, -0.01), 0.026, 0.026], [Vector3(0, 0.34, -0.012), 0.022, 0.022]], BRASS, Figure.STEEL, 8)
			s.tube([[Vector3(0, 0.33, -0.012), 0.03, 0.03], [Vector3(0, 0.46, -0.02), 0.065, 0.07], [Vector3(0, 0.53, -0.1), 0.06, 0.075], [Vector3(0, 0.46, -0.23), 0.045, 0.06], [Vector3(0, 0.3, -0.31), 0.006, 0.01]], col.lightened(0.06), Figure.CLOTH, 9, 0.0, TAU, 3, 0.16)
		"spearman":
			# a kettle hat with a wide brim over a cloth hood
			Figure._hood(s, col, Figure.CLOTH, 0.01)
			s.lathe([[0.17, 0.11, 0.125], [0.23, 0.098, 0.11], [0.29, 0.058, 0.066], [0.31, 0.012, 0.014]], Figure.IRON, Figure.STEEL, 12)
			s.lathe([[0.14, 0.21, 0.22], [0.18, 0.11, 0.125]], Figure.IRON, Figure.STEEL, 14, 0.0, TAU, 0)
			s.lathe([[0.133, 0.208, 0.218], [0.173, 0.108, 0.123]], Figure.DULL.darkened(0.4), Figure.STEEL, 14, 0.0, TAU, 0)
		"netman":
			# a sailor's long knitted cap, flopped to one side
			var knit := col.darkened(0.05)
			s.tube([[Vector3(0, 0.17, 0), 0.108, 0.122], [Vector3(0.01, 0.25, -0.005), 0.098, 0.105], [Vector3(0.08, 0.31, -0.03), 0.065, 0.065], [Vector3(0.16, 0.28, -0.05), 0.042, 0.042], [Vector3(0.21, 0.17, -0.06), 0.022, 0.022]], knit, Figure.CLOTH, 11, 0.0, TAU, 3, 0.14)
			s.lathe([[0.165, 0.112, 0.127], [0.195, 0.111, 0.126]], knit.darkened(0.3), Figure.CLOTH, 14, 0.0, TAU, 0, 0.3)
			s.tube([[Vector3(0.21, 0.18, -0.06), 0.012, 0.012], [Vector3(0.22, 0.13, -0.062), 0.034, 0.034], [Vector3(0.22, 0.09, -0.062), 0.008, 0.008]], Figure.DEVICE[team], Figure.CLOTH, 8)
		"drummer":
			s.lathe([[0.17, 0.104, 0.118], [0.24, 0.098, 0.11], [0.3, 0.075, 0.085, -0.015], [0.33, 0.02, 0.025, -0.03]], col, Figure.CLOTH, 12)
			s.lathe([[0.155, 0.112, 0.127], [0.2, 0.11, 0.124]], Color(0.56, 0.45, 0.3), Figure.CLOTH, 14, 0.0, TAU, 0, 0.3)
			# one tall plume, nodding as he marches
			s.tube([[Vector3(0, 0.31, -0.02), 0.022, 0.022], [Vector3(0, 0.44, -0.04), 0.055, 0.06], [Vector3(0, 0.53, -0.11), 0.048, 0.055], [Vector3(0, 0.51, -0.21), 0.012, 0.016]], WHITE, Figure.CLOTH, 9, 0.0, TAU, 3, 0.14)
			s.tube([[Vector3(0, 0.31, -0.02), 0.032, 0.032], [Vector3(0, 0.36, -0.028), 0.028, 0.028]], BRASS, Figure.STEEL, 8)
		"berserker":
			# the bear's own head, drawn over his: ears, muzzle and fangs above the brow
			var fur := bear(lot)
			s.lathe([[0.15, 0.118, 0.132, -0.01], [0.23, 0.13, 0.14, -0.005], [0.3, 0.11, 0.12, -0.005], [0.345, 0.05, 0.055]], fur, Figure.CLOTH, 14, 0.0, TAU, 2, 0.22)
			s.lathe([[-0.03, 0.14, 0.13, -0.05], [0.07, 0.125, 0.13, -0.03], [0.155, 0.118, 0.132, -0.01]], fur, Figure.CLOTH, 14, 1.05, TAU - 1.05, 0, 0.22)
			s.tube([[Vector3(0, 0.27, 0.07), 0.08, 0.065], [Vector3(0, 0.245, 0.16), 0.055, 0.045], [Vector3(0, 0.23, 0.215), 0.038, 0.03]], fur.lightened(0.08), Figure.CLOTH, 9)
			s.tube([[Vector3(0, 0.235, 0.21), 0.026, 0.02], [Vector3(0, 0.235, 0.235), 0.015, 0.012]], Figure.BLACK, Figure.HIDE, 7)
			for x in [-1.0, 1.0]:
				s.tube([[Vector3(x * 0.085, 0.31, -0.01), 0.04, 0.025], [Vector3(x * 0.13, 0.385, -0.02), 0.035, 0.018], [Vector3(x * 0.14, 0.41, -0.02), 0.008, 0.006]], fur, Figure.CLOTH, 7)
				s.block(Vector3(x * 0.045, 0.292, 0.13), Vector3(0.022, 0.018, 0.015), Figure.BLACK, Figure.HIDE)
				s.tube([[Vector3(x * 0.03, 0.212, 0.19), 0.011, 0.011], [Vector3(x * 0.032, 0.155, 0.185), 0.001, 0.001]], WHITE, Figure.HIDE, 4)
			# face paint
			s.block(Vector3(0, 0.122, 0.0965), Vector3(0.13, 0.024, 0.008), col, Figure.SKIN)
			for x in [-1.0, 1.0]:
				s.block(Vector3(x * 0.031, 0.122, 0.1012), Vector3(0.016, 0.009, 0.004), Figure.BLACK, Figure.SKIN)
		"firepot":
			Figure._hood(s, Figure.LEATHER.darkened(0.15), Figure.HIDE, 0.012)
			# scarf over the mouth against the smoke
			s.lathe([[0.0, 0.07, 0.085, 0.015], [0.055, 0.086, 0.105, 0.012], [0.092, 0.092, 0.11, 0.004]], col, Figure.CLOTH, 10, -1.5, 1.5, 0)
		"surgeon":
			# medieval barber-surgeon's soft coif + flat scholar's cap with bright white brow fold
			Figure._hood(s, WHITE, Figure.CLOTH, 0.006)
			s.lathe([[0.175, 0.116, 0.130], [0.215, 0.122, 0.134], [0.275, 0.148, 0.155], [0.325, 0.095, 0.105], [0.345, 0.025, 0.028]], col.darkened(0.1), Figure.CLOTH, 14)
			s.lathe([[0.165, 0.120, 0.134], [0.205, 0.122, 0.135]], WHITE, Figure.CLOTH, 14, 0.0, TAU, 0)
		"carpenter":
			# broad-brimmed brown felt craftsman's hat with team band
			Figure._hood(s, WHITE.darkened(0.12), Figure.CLOTH, 0.004)
			var felt := Figure.EARTH[0].darkened(0.12)
			s.lathe([[0.165, 0.24, 0.25], [0.188, 0.118, 0.132]], felt, Figure.CLOTH, 14, 0.0, TAU, 0)
			s.lathe([[0.185, 0.116, 0.130], [0.255, 0.110, 0.122], [0.305, 0.075, 0.082], [0.325, 0.020, 0.024]], felt, Figure.CLOTH, 12)
			s.lathe([[0.186, 0.121, 0.135], [0.220, 0.118, 0.131]], col, Figure.CLOTH, 14, 0.0, TAU, 0)

# ---------------------------------------------------------------- what they hold
# (grip at the origin, pointing +z)
static func _weapon(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, kind: String, lot: int) -> void:
	var wood := Figure.WOOD.darkened(r.randf_range(0.0, 0.3))
	var steel := Color(0.76, 0.79, 0.84)
	var haft := func(from: float, to: float, thick: float) -> void:
		s.tube([[Vector3(0, 0, from), thick, thick], [Vector3(0, 0, to), thick, thick]], wood, Figure.HIDE, 7)
	match kind:
		"heavy_spear":
			# an arming sword
			s.tube([[Vector3(0, 0, -0.07), 0.018, 0.018], [Vector3(0, 0, 0.075), 0.017, 0.017]], Figure.LEATHER.darkened(0.3), Figure.HIDE, 6)
			s.tube([[Vector3(0, 0, -0.125), 0.012, 0.012], [Vector3(0, 0, -0.095), 0.036, 0.024], [Vector3(0, 0, -0.065), 0.014, 0.012]], Figure.DULL, Figure.STEEL, 8)
			s.tube([[Vector3(-0.12, 0, 0.105), 0.012, 0.012], [Vector3(0, 0, 0.09), 0.02, 0.022], [Vector3(0.12, 0, 0.105), 0.012, 0.012]], Figure.DULL, Figure.STEEL, 6)
			s.tube([[Vector3(0, 0, 0.1), 0.032, 0.01], [Vector3(0, 0, 0.66), 0.026, 0.008], [Vector3(0, 0, 0.82), 0.002, 0.002]], steel, Figure.STEEL, 4)
		"sergeant":
			# a flanged mace
			haft.call(-0.12, 0.6, 0.022)
			s.tube([[Vector3(0, 0, -0.09), 0.026, 0.026], [Vector3(0, 0, 0.1), 0.026, 0.026]], Figure.LEATHER, Figure.HIDE, 7)
			s.tube([[Vector3(0, 0, 0.52), 0.03, 0.03], [Vector3(0, 0, 0.72), 0.03, 0.03], [Vector3(0, 0, 0.79), 0.003, 0.003]], Figure.DULL, Figure.STEEL, 8)
			for i in 6:
				var turn := Basis(Vector3(0, 0, 1), i * TAU / 6)
				s.block(turn * Vector3(0.062, 0, 0) + Vector3(0, 0, 0.62), Vector3(0.07, 0.014, 0.13), Figure.IRON, Figure.STEEL, turn)
		"spearman":
			haft.call(-0.85, 1.75, 0.022)
			s.tube([[Vector3(0, 0, -0.95), 0.004, 0.004], [Vector3(0, 0, -0.83), 0.03, 0.03]], Figure.DULL, Figure.STEEL, 6)
			s.tube([[Vector3(0, 0, 1.72), 0.032, 0.032], [Vector3(0, 0, 1.82), 0.022, 0.022], [Vector3(0, 0, 1.94), 0.07, 0.014], [Vector3(0, 0, 2.2), 0.002, 0.002]], steel, Figure.STEEL, 4)
			# a small pennon in the army's colour below the head
			for x in [-0.006, 0.006]:
				s.flat([Vector3(x, -0.02, 1.7), Vector3(x, -0.02, 1.5), Vector3(x, -0.2, 1.34)], Vector3(signf(x), 0, 0), Figure.TEAM[team], Figure.CLOTH)
		"netman":
			# an eel spear: a long middle tine and two barbed ones close beside it
			haft.call(-0.7, 1.3, 0.022)
			s.tube([[Vector3(0, 0, 1.22), 0.032, 0.032], [Vector3(0, 0, 1.36), 0.028, 0.028]], ROPE, Figure.CLOTH, 8)
			s.tube([[Vector3(-0.085, 0, 1.38), 0.018, 0.018], [Vector3(0, 0, 1.32), 0.024, 0.024], [Vector3(0.085, 0, 1.38), 0.018, 0.018]], Figure.DULL, Figure.STEEL, 6)
			for x: float in [-0.085, 0.0, 0.085]:
				var tip := 1.84 if x == 0.0 else 1.66
				s.tube([[Vector3(x, 0, 1.34), 0.016, 0.016], [Vector3(x, 0, tip - 0.1), 0.012, 0.012], [Vector3(x, 0, tip), 0.002, 0.002]], Figure.IRON, Figure.STEEL, 4)
				for barb: float in ([-1.0, 1.0] if x == 0.0 else [-signf(x)]):
					s.tube([[Vector3(x, 0, tip - 0.04), 0.01, 0.01], [Vector3(x + barb * 0.045, 0, tip - 0.14), 0.002, 0.002]], Figure.IRON, Figure.STEEL, 4)
		"drummer":
			s.tube([[Vector3(0, 0, -0.08), 0.017, 0.017], [Vector3(0, 0, 0.3), 0.014, 0.014]], Figure.LINEN, Figure.HIDE, 6)
			s.tube([[Vector3(0, 0, 0.27), 0.015, 0.015], [Vector3(0, 0, 0.31), 0.045, 0.045], [Vector3(0, 0, 0.36), 0.045, 0.045], [Vector3(0, 0, 0.39), 0.012, 0.012]], Figure.TEAM[team].lightened(0.15), Figure.CLOTH, 8)
		"berserker":
			# two-handed, two-bitted, far too big
			haft.call(-0.6, 1.3, 0.03)
			for z in [-0.08, 0.06, 0.2]:
				s.tube([[Vector3(0, 0, z), 0.035, 0.035], [Vector3(0, 0, z + 0.07), 0.035, 0.035]], Figure.LEATHER, Figure.HIDE, 7)
			s.tube([[Vector3(0, 0, 0.98), 0.045, 0.045], [Vector3(0, 0, 1.34), 0.042, 0.042]], Figure.DULL.darkened(0.3), Figure.STEEL, 8)
			for y: float in [-1.0, 1.0]:
				var big := 1.0 if y < 0 or lot % 2 == 0 else 0.6
				var edge := [Vector2(1.06, y * 0.03), Vector2(0.84, y * 0.3 * big), Vector2(1.0, y * 0.4 * big), Vector2(1.18, y * 0.43 * big), Vector2(1.36, y * 0.39 * big), Vector2(1.5, y * 0.29 * big), Vector2(1.27, y * 0.03)]
				s.cut(edge, 0.028, Figure.DULL.lightened(0.1), Figure.STEEL)
				s.cut([edge[1], edge[2], edge[3], edge[4], edge[5], Vector2(1.34, y * 0.33 * big), Vector2(1.18, y * 0.36 * big), Vector2(1.01, y * 0.33 * big)], 0.034, steel, Figure.STEEL)
			s.tube([[Vector3(0, 0, 1.34), 0.025, 0.025], [Vector3(0, 0, 1.52), 0.002, 0.002]], Figure.DULL, Figure.STEEL, 4)
			s.tube([[Vector3(0, -0.02, 0.96), 0.04, 0.04], [Vector3(0.02, -0.14, 0.86), 0.03, 0.012], [Vector3(0.03, -0.3, 0.8), 0.015, 0.006]], Figure.TEAM[team], Figure.CLOTH, 6)
		"firepot":
			_pot(s, Vector3(0, 0, 0.04), 0.105, Figure.TEAM[team])
		"surgeon":
			# short medieval surgeon's knife / lancet
			s.tube([[Vector3(0, 0, -0.06), 0.016, 0.016], [Vector3(0, 0, 0.07), 0.016, 0.016]], Figure.WOOD.darkened(0.2), Figure.HIDE, 6)
			s.tube([[Vector3(0, 0, 0.07), 0.024, 0.024], [Vector3(0, 0, 0.095), 0.024, 0.024]], BRASS, Figure.STEEL, 6)
			s.cut([Vector2(0.09, -0.018), Vector2(0.32, -0.022), Vector2(0.38, 0.005), Vector2(0.32, 0.022), Vector2(0.09, 0.018)], 0.014, steel, Figure.STEEL)
		"carpenter":
			# chunky oak joiner's mallet bound with iron bands
			haft.call(-0.10, 0.56, 0.022)
			var oak := Color(0.62, 0.44, 0.24)
			s.tube([[Vector3(0, -0.16, 0.54), 0.066, 0.068], [Vector3(0, 0.0, 0.54), 0.072, 0.074], [Vector3(0, 0.16, 0.54), 0.066, 0.068]], oak, Figure.HIDE, 10)
			for y_end: float in [-0.145, 0.11]:
				s.tube([[Vector3(0, y_end, 0.54), 0.070, 0.072], [Vector3(0, y_end + 0.035, 0.54), 0.070, 0.072]], Figure.IRON, Figure.STEEL, 10, 0.0, TAU, 0)

# a rolled white linen bandage held by the surgeon
static func _bandage_roll(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3(-0.075, 0, 0), 0.048, 0.048], [Vector3(0.075, 0, 0), 0.048, 0.048]], WHITE, Figure.CLOTH, 10)
	s.tube([[Vector3(-0.03, 0, 0), 0.052, 0.052], [Vector3(0.03, 0, 0), 0.052, 0.052]], Color(0.62, 0.08, 0.06), Figure.CLOTH, 10, 0.0, TAU, 0)

static func _flame(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	var m := Vector3(0, 1, 0)
	s.tube([[Vector3(0, -0.03, 0), 0.03, 0.03], [Vector3(0, 0.02, 0), 0.075, 0.075, Color(1.0, 0.36, 0.04)], [Vector3(0.015, 0.11, 0), 0.05, 0.05, Color(1.0, 0.55, 0.06)], [Vector3(-0.02, 0.19, 0), 0.022, 0.022, Color(1.0, 0.75, 0.15)], [Vector3(0.01, 0.27, 0), 0.002, 0.002, Color(1.0, 0.9, 0.4)]], Color(1.0, 0.3, 0.03), m, 8)
	s.tube([[Vector3(0.05, 0.01, 0.03), 0.035, 0.035], [Vector3(0.09, 0.1, 0.04), 0.002, 0.002]], Color(1.0, 0.6, 0.1), m, 6)

# a light throwing spear with a leaf head
static func _dart(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3(0, -0.55, 0), 0.016, 0.016], [Vector3(0, 0.76, 0), 0.016, 0.016]], Figure.WOOD, Figure.HIDE, 6)
	s.tube([[Vector3(0, 0.74, 0), 0.02, 0.02], [Vector3(0, 0.84, 0), 0.04, 0.01], [Vector3(0, 0.99, 0), 0.002, 0.002]], Figure.IRON, Figure.STEEL, 4)

# a gathered throwing net hanging from the fist, leaded round the hem
static func _net(s: Figure.Sculpt, _r: RandomNumberGenerator, team: int) -> void:
	var rows := [[0.0, 0.02], [-0.16, 0.14], [-0.34, 0.23], [-0.52, 0.29], [-0.66, 0.26]]
	var n := 11
	var at := func(i: int, j: float) -> Vector3:
		var a := j * TAU / n
		var fold := 1.0 + 0.16 * sin(a * 3.0)
		return Vector3(sin(a) * rows[i][1] * fold + 0.02 * i, rows[i][0] + 0.03 * sin(a * 4.0) * i / 4.0, cos(a) * rows[i][1] * 0.6 * fold)
	for i in rows.size() - 1:
		for j in n:
			var o := 0.5 * (i % 2)
			s.tube([[at.call(i, j + o), 0.009, 0.009], [at.call(i + 1, j + o - 0.5), 0.009, 0.009]], ROPE, Figure.CLOTH, 3)
			s.tube([[at.call(i, j + o), 0.009, 0.009], [at.call(i + 1, j + o + 0.5), 0.009, 0.009]], ROPE, Figure.CLOTH, 3)
	for j in n:
		var p: Vector3 = at.call(rows.size() - 1, j)
		s.tube([[p, 0.012, 0.012], [at.call(rows.size() - 1, j + 1), 0.012, 0.012]], Figure.TEAM[team], Figure.CLOTH, 4)
		s.block(p + Vector3(0, -0.02, 0), Vector3(0.035, 0.05, 0.035), Figure.DULL, Figure.STEEL)

# ---------------------------------------------------------------- shields (face +z)
# the heavy man's: a tall wooden pavise, arched at the head, with a raised spine
static func _pavise(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, style: int) -> void:
	var field := banner(team, r)
	var dev: Color = Figure.DEVICE[team]
	var cols := 10
	var w := 0.32
	var foot := -0.56
	var head := func(x: float) -> float:
		return 0.42 + 0.15 * (1.0 - x * x)
	var spot := func(x: float, y: float, back: float) -> Vector3:
		var spine := 0.04 * maxf(0.0, 1.0 - absf(x) / 0.25)
		return Vector3(x * w * (1.0 - 0.08 * clampf(-y / 0.56, 0.0, 1.0)), y, -0.05 * x * x + spine - back)
	var normal := func(x: float) -> Vector3:
		return Vector3(2.0 * 0.05 * x / w, 0, 1).normalized()
	var rows := 8
	for i in cols:
		var x0 := i / float(cols) * 2.0 - 1.0
		var x1 := (i + 1) / float(cols) * 2.0 - 1.0
		var top0: float = head.call(x0)
		var top1: float = head.call(x1)
		for j in rows:
			var a := j / float(rows)
			var b := (j + 1) / float(rows)
			# for a chevron the lines between the boards of paint are peaked
			var peak := func(x: float, t: float) -> float:
				return (0.5 - absf(x)) * 0.2 if style == 3 and t > 0.0 and t < 1.0 else 0.0
			var q := [[x0, lerpf(top0, foot, a) + peak.call(x0, a)], [x1, lerpf(top1, foot, a) + peak.call(x1, a)], [x1, lerpf(top1, foot, b) + peak.call(x1, b)], [x0, lerpf(top0, foot, b) + peak.call(x0, b)]]
			var mx := absf((x0 + x1) * 0.5)
			var two := false
			match style:
				0: two = mx < 0.3                                  # a pale down the middle
				1: two = j == 2 or j == 3                          # a broad band
				2: two = (x0 + x1 < 0.0) != (j < 4)                # quartered
				_: two = j == 2 or j == 3                          # a chevron
			var base := s.v.size()
			for p in q:
				s.point(spot.call(p[0], p[1], 0.0), normal.call(p[0]), dev if two else field, Figure.CLOTH)
			s.quad(base, base + 1, base + 2, base + 3)
			base = s.v.size()
			for p in q:
				s.point(spot.call(p[0], p[1], 0.04), -normal.call(p[0]), Figure.wood_back(i), Figure.HIDE)
			s.quad(base, base + 1, base + 2, base + 3)
		# rim along the arch and the foot
		for end in [[top0, top1, 1.0], [foot, foot, -1.0]]:
			s.flat([spot.call(x0, end[0], 0.045), spot.call(x1, end[1], 0.045), spot.call(x1, end[1], -0.008), spot.call(x0, end[0], -0.008)], Vector3(0, end[2], 0), Figure.DULL, Figure.STEEL)
			s.tube([[spot.call(x0, end[0], -0.004), 0.018, 0.018], [spot.call(x1, end[1], -0.004), 0.018, 0.018]], Figure.DULL, Figure.STEEL, 5)
	for x: float in [-1.0, 1.0]:
		s.tube([[spot.call(x, head.call(x), -0.002), 0.018, 0.018], [spot.call(x, 0.0, -0.002), 0.018, 0.018], [spot.call(x, foot, -0.002), 0.018, 0.018]], Figure.DULL, Figure.STEEL, 5)
	for y in [0.4, -0.42]:
		s.tube([[Vector3(0, y, 0.035), 0.022, 0.022], [Vector3(0, y, 0.06), 0.006, 0.006]], Figure.IRON, Figure.STEEL, 8)

# the spearman's: a round plank shield, iron rimmed
static func _round(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, style: int) -> void:
	var field := banner(team, r)
	var R := 0.42
	var ring := func(z: float, f: float, c: Color) -> Array:
		return [Vector3(0, 0, z), R * f, R * f, c]
	s.tube([ring.call(-0.035, 1.0, Figure.DULL), ring.call(0.01, 1.0, Figure.DULL), ring.call(0.018, 0.9, Figure.DULL)], Figure.DULL, Figure.STEEL, 24, 0.0, TAU, 0)
	s.tube([ring.call(0.016, 0.9, field), ring.call(0.04, 0.55, field), ring.call(0.05, 0.01, field)], field, Figure.CLOTH, 24, 0.0, TAU, 0)
	s.tube([ring.call(-0.033, 0.98, Figure.WOOD), ring.call(-0.04, 0.02, Figure.WOOD)], Figure.WOOD, Figure.HIDE, 24, 0.0, TAU, 0)
	var sign: Color = Figure.DEVICE[team].lightened(0.1)
	var bar := func(a: Vector2, b: Vector2) -> void:
		s.tube([[Vector3(a.x, a.y, 0.046), 0.045, 0.012], [Vector3(b.x, b.y, 0.046), 0.045, 0.012]], sign, Figure.HIDE, 6)
	match style:
		0:
			bar.call(Vector2(0, -0.34), Vector2(0, 0.34))
			bar.call(Vector2(-0.34, 0), Vector2(0.34, 0))
		1:
			bar.call(Vector2(-0.24, -0.24), Vector2(0.24, 0.24))
			bar.call(Vector2(-0.24, 0.24), Vector2(0.24, -0.24))
		2:
			bar.call(Vector2(-0.34, 0.09), Vector2(0.34, 0.09))
			bar.call(Vector2(-0.34, -0.09), Vector2(0.34, -0.09))
		_:
			# gyronny: every other eighth painted
			for i in 4:
				var a := i * TAU / 4.0
				s.flat([Vector3(0, 0, 0.056), Vector3(sin(a) * 0.36, cos(a) * 0.36, 0.035), Vector3(sin(a + 0.78) * 0.36, cos(a + 0.78) * 0.36, 0.035)], Vector3(0, 0, 1), sign, Figure.CLOTH)
	s.tube([ring.call(0.04, 0.22, Figure.IRON), ring.call(0.085, 0.17, Figure.IRON), ring.call(0.11, 0.02, Figure.IRON)], Figure.IRON, Figure.STEEL, 12)
