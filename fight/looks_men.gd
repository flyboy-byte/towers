class_name LooksMen
extends RefCounted
# The men who came later: Rome's, and the odd ones. Same joints as anyone else
# (see figure.gd), so every pose works on them; only the meshes differ.

const KINDS := ["legionary", "centurion", "spearman", "netman", "drummer", "berserker", "firepot"]
const BRASS := Color(0.76, 0.58, 0.22)
const BRONZE := Color(0.66, 0.45, 0.19)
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
		"legionary":
			_shield(u, Vector3(0.02, -0.5, 0.21), Figure.made("scutum%d%d" % [team, lot % 2], _scutum.bind(team, lot % 2)))
			u.gear = Gear.new(kind)
			# two throwing spears across his back, gone as he throws them
			for i in 2:
				var p := Figure.piece(u.torso, Vector3(-0.09 + i * 0.13, 0.25, -0.2 - i * 0.02), Figure.made("pilum", _pilum))
				p.rotation = Vector3(-0.06, 0, -0.3 - i * 0.14)
				u.gear.spare.append(p)
		"spearman":
			_shield(u, Vector3(0.06, -0.54, 0.19), Figure.made("aspis%d%d" % [team, lot], _aspis.bind(team, lot)))
		"netman":
			u.gear = Gear.new(kind)
			u.gear.spare.append(Figure.piece(u.elbow_l, Vector3(0, -0.6, 0.02) - u.elbow_l.position, Figure.made("net%d" % team, _net.bind(team))))
		"centurion":
			# the vine stick, mark of his rank
			Figure.piece(u.elbow_l, Vector3(0, -0.6, 0) - u.elbow_l.position, Figure.made("vine", _vine))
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
	if kind in ["legionary", "netman"]:
		type = "bare"
	elif kind in ["centurion", "spearman"]:
		type = "baregreave"
	elif kind == "berserker":
		type = "furleg"
		style = 2
	for i in 2:
		var side := i * 2 - 1
		var lk := "%d%s%d%s" % [team, type, style, str(face) if "bare" in type else ""]
		var hip := Figure.piece(u.body, shift + Vector3(0.11 * side, 0.94, 0), Figure.made("thigh" + lk, Figure._thigh.bind(team, lk, style, face)))
		var shin := Figure.made("shin" + lk, _shin.bind(team, lk, style, face))
		u.legs.append(hip)
		u.knees.append(Figure.piece(hip, Vector3(0, -0.47, 0), shin, false))

static func _shin(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, key: String, style: int, face: int) -> void:
	Figure._shin(s, r, team, key, style, face)
	if "baregreave" in key:
		s.lathe([[-0.39, 0.047, 0.052], [-0.28, 0.056, 0.062, -0.002], [-0.13, 0.072, 0.082, -0.01], [-0.04, 0.063, 0.07]], BRASS, Figure.STEEL, 8, -2.1, 2.1, 0)
		s.tube([[Vector3(0, -0.06, 0.04), 0.03, 0.03], [Vector3(0, 0.0, 0.055), 0.06, 0.042], [Vector3(0, 0.06, 0.04), 0.03, 0.03]], BRASS, Figure.STEEL, 7)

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
	var sleeve := kind in ["legionary", "centurion", "spearman", "drummer", "firepot", "crew"]
	var thick := 1.18 if kind == "berserker" else 1.0
	var top := Vector3(-side * 0.035, 0.052, 0)
	s.tube([[top, 0.025, 0.035], [Vector3(-side * 0.008, 0.02, 0), 0.075 * thick, 0.082 * thick], [Vector3(side * 0.012, -0.07, 0), 0.068 * thick, 0.072 * thick], [Vector3(side * 0.022, -0.18, -0.012), 0.058 * thick, 0.063 * thick], [elbow, 0.046 * thick, 0.05 * thick]], skin, Figure.SKIN, 9, 0.0, TAU, 1)
	s.tube([[elbow, 0.047 * thick, 0.05 * thick], [elbow.lerp(wrist, 0.25), 0.052 * thick, 0.054 * thick], [elbow.lerp(wrist, 0.7), 0.037 * thick, 0.037 * thick], [wrist, 0.029, 0.031]], skin, Figure.SKIN, 9, 0.0, TAU, 0)
	if sleeve:
		s.tube([[top, 0.035, 0.045], [Vector3(-side * 0.006, 0.022, 0), 0.085, 0.092], [Vector3(side * 0.014, -0.08, 0), 0.08, 0.083], [Vector3(side * 0.02, -0.165, -0.01), 0.068, 0.072]], cloth, Figure.CLOTH, 9, 0.0, TAU, 1, 0.1)
	s.tube([[wrist, 0.028, 0.027], [Vector3(0, -0.585, 0.004), 0.04, 0.04], [Vector3(0, -0.625, 0.008), 0.041, 0.043], [Vector3(0, -0.655, 0.008), 0.025, 0.028]], skin, Figure.SKIN, 8)
	s.tube([[Vector3(-side * 0.028, -0.57, 0.012), 0.018, 0.018], [Vector3(-side * 0.038, -0.605, 0.042), 0.015, 0.015], [Vector3(-side * 0.02, -0.63, 0.05), 0.01, 0.01]], skin, Figure.SKIN, 5)
	match kind:
		"legionary", "centurion":
			# overlapping shoulder plates
			var steel := BRASS if kind == "centurion" else Figure.IRON
			for i in 3:
				var y := 0.075 - i * 0.055
				var w := 0.088 + i * 0.008
				s.tube([[Vector3(side * 0.004 * i, y, 0), 0.04 + i * 0.022, 0.05 + i * 0.022], [Vector3(side * (0.02 + 0.006 * i), y - 0.075, 0), w, w + 0.012]], steel.darkened(0.07 * i), Figure.STEEL, 10, 0.0, TAU, 0)
		"spearman":
			s.tube([[elbow.lerp(wrist, 0.2), 0.058, 0.06], [elbow.lerp(wrist, 0.88), 0.04, 0.041]], BRONZE, Figure.STEEL, 9, 0.0, TAU, 0)
		"netman":
			if side > 0:
				# the padded and banded arm, with a tall guard above the shoulder
				for i in 8:
					var t := i / 8.0
					var a := Vector3(side * 0.012, -0.03, 0).lerp(wrist, t)
					var b := Vector3(side * 0.012, -0.03, 0).lerp(wrist, t + 0.14)
					var w := lerpf(0.088, 0.046, t)
					s.tube([[a, w, w], [b, w * 0.86, w * 0.86]], BRONZE if i % 2 else BRONZE.darkened(0.25), Figure.STEEL, 9, 0.0, TAU, 0)
				s.tube([[Vector3(side * 0.02, -0.11, 0), 0.105, 0.11], [Vector3(side * 0.04, 0.03, 0), 0.1, 0.12], [Vector3(side * 0.075, 0.13, 0), 0.035, 0.135], [Vector3(side * 0.085, 0.23, 0), 0.012, 0.09]], BRASS, Figure.STEEL, 10, 0.0, TAU, 2)
			else:
				s.tube([[elbow.lerp(wrist, 0.6), 0.047, 0.048], [wrist, 0.036, 0.037]], Figure.LEATHER, Figure.HIDE, 9, 0.0, TAU, 0)
		"berserker":
			s.tube([[elbow.lerp(wrist, 0.45), 0.058, 0.06], [elbow.lerp(wrist, 0.92), 0.04, 0.041]], Figure.LEATHER, Figure.HIDE, 9, 0.0, TAU, 0)
			# a band of war paint in the army's colour
			s.tube([[Vector3(side * 0.012, -0.08, 0), 0.084, 0.089], [Vector3(side * 0.018, -0.14, -0.008), 0.077, 0.082]], cloth, Figure.SKIN, 9, 0.0, TAU, 0)
		"drummer":
			s.tube([[elbow.lerp(wrist, 0.65), 0.052, 0.052], [wrist, 0.04, 0.041]], Figure.DEVICE[team], Figure.CLOTH, 9, 0.0, TAU, 0)
		"firepot":
			s.tube([[elbow.lerp(wrist, 0.1), 0.06, 0.062], [elbow.lerp(wrist, 0.95), 0.042, 0.043]], Figure.LEATHER.darkened(0.3), Figure.HIDE, 9, 0.0, TAU, 0)

# ---------------------------------------------------------------- bodies
const TRUNK := [[-0.09, 0.14, 0.1], [0.04, 0.158, 0.113], [0.13, 0.137, 0.102], [0.3, 0.172, 0.13, 0.008], [0.43, 0.197, 0.134, 0.004], [0.52, 0.19, 0.11], [0.585, 0.11, 0.078], [0.61, 0.06, 0.06]]

static func _tunic(s: Figure.Sculpt, col: Color, hem: float) -> void:
	s.lathe(TRUNK, col, Figure.CLOTH, 12)
	s.lathe([[hem, 0.215, 0.168], [-0.1, 0.182, 0.136], [0.04, 0.164, 0.12]], col, Figure.CLOTH, 14, 0.0, TAU, 0, 0.14)

static func _belt(s: Figure.Sculpt) -> void:
	s.lathe([[0.045, 0.19, 0.146], [0.105, 0.178, 0.138]], Figure.LEATHER, Figure.HIDE, 12, 0.0, TAU, 0)
	s.block(Vector3(0, 0.075, 0.147), Vector3(0.06, 0.055, 0.02), BRASS, Figure.STEEL)

# hanging leather straps with brass ends
static func _straps(s: Figure.Sculpt, col: Color, around: bool) -> void:
	for i in (14 if around else 5):
		var a := i * TAU / 14.0 if around else (i - 2) * 0.17
		var out := Vector3(sin(a) * 0.19, 0, cos(a) * 0.148)
		var from := out + Vector3(0, 0.05, 0)
		var to := out * 1.17 + Vector3(0, -0.22, 0)
		s.tube([[from, 0.022, 0.012], [to, 0.022, 0.012]], col, Figure.HIDE, 5)
		s.tube([[to, 0.024, 0.015], [to + Vector3(0, -0.035, 0), 0.024, 0.015]], BRASS, Figure.STEEL, 5)

static func _cloak(s: Figure.Sculpt, col: Color, low: float) -> void:
	s.lathe([[low, 0.34, 0.11, -0.21], [0.05, 0.27, 0.1, -0.13], [0.35, 0.235, 0.11, -0.075], [0.55, 0.225, 0.125, -0.02], [0.61, 0.11, 0.09]], col, Figure.CLOTH, 10, PI - 1.5, PI + 1.5, 0, 0.18)
	for x in [-0.12, 0.12]:
		s.tube([[Vector3(x, 0.54, 0.11), 0.028, 0.028], [Vector3(x, 0.54, 0.155), 0.02, 0.02]], BRASS, Figure.STEEL, 8)

static func _torso(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, kind: String, lot: int, face: int) -> void:
	var col := banner(team, r)
	var skin: Color = Figure.SKINS[face]
	match kind:
		"legionary":
			_tunic(s, col, -0.27)
			# the banded plate: hoop over hoop, each with its own shadow line
			for i in 6:
				var y := 0.1 + i * 0.062
				var w: float = [0.165, 0.167, 0.18, 0.198, 0.21, 0.213][i]
				var d: float = [0.125, 0.128, 0.138, 0.15, 0.152, 0.148][i]
				s.lathe([[y, w + 0.008, d + 0.008, 0.004], [y + 0.055, w, d, 0.004]], Figure.IRON.darkened(0.04 * (i % 2)), Figure.STEEL, 14, 0.0, TAU, 0)
				s.lathe([[y - 0.008, w - 0.002, d - 0.002, 0.004], [y, w + 0.008, d + 0.008, 0.004]], Figure.DULL.darkened(0.4), Figure.STEEL, 14, 0.0, TAU, 0)
			s.lathe([[0.47, 0.221, 0.155, 0.004], [0.55, 0.19, 0.125], [0.6, 0.1, 0.092]], Figure.IRON, Figure.STEEL, 14, 0.0, TAU, 0)
			s.lathe([[0.585, 0.092, 0.084], [0.64, 0.066, 0.068]], col, Figure.CLOTH, 10, 0.0, TAU, 0)
			_belt(s)
			_straps(s, Figure.LEATHER, false)
		"centurion":
			_tunic(s, col, -0.27)
			# scale shirt and the medals of old campaigns
			for i in 8:
				var y := 0.08 + i * 0.062
				var row: Array = [[0.163, 0.122], [0.168, 0.127], [0.18, 0.138], [0.196, 0.15], [0.21, 0.152], [0.213, 0.146], [0.2, 0.128], [0.145, 0.105]][i]
				s.lathe([[y - 0.008, row[0] + 0.012, row[1] + 0.012], [y + 0.062, row[0] - 0.004, row[1] - 0.004]], BRONZE, Figure.STEEL, 18, 0.0, TAU, 0, 0.28)
			for at in [Vector2(-0.07, 0.4), Vector2(0.07, 0.4), Vector2(0.0, 0.29), Vector2(-0.07, 0.19), Vector2(0.07, 0.19)]:
				var z := 0.17 - absf(at.x) * 0.22 - (0.012 if at.y < 0.25 else 0.0)
				s.tube([[Vector3(at.x, at.y, z - 0.03), 0.047, 0.047], [Vector3(at.x, at.y, z), 0.045, 0.045], [Vector3(at.x, at.y, z + 0.012), 0.015, 0.015]], Color(0.85, 0.84, 0.8), Figure.STEEL, 10)
			_belt(s)
			_straps(s, col.lerp(Figure.LINEN, 0.6), true)
			_cloak(s, col, -0.62)
		"spearman":
			_tunic(s, col, -0.3)
			# stiff linen armour, pale against the tunic
			var linen := Figure.LINEN.lightened(0.18).darkened(r.randf() * 0.12)
			s.lathe([[0.03, 0.18, 0.136], [0.13, 0.157, 0.122], [0.3, 0.19, 0.147, 0.008], [0.43, 0.215, 0.15, 0.004], [0.52, 0.205, 0.124], [0.59, 0.12, 0.09]], linen, Figure.CLOTH, 14, 0.0, TAU, 0)
			for x in [-0.1, 0.1]:
				s.tube([[Vector3(x, 0.55, -0.1), 0.04, 0.02], [Vector3(x, 0.6, 0.02), 0.042, 0.02], [Vector3(x, 0.4, 0.148), 0.035, 0.012]], col, Figure.CLOTH, 6)
			s.lathe([[0.27, 0.19, 0.147, 0.008], [0.31, 0.196, 0.152, 0.008]], col, Figure.CLOTH, 14, 0.0, TAU, 0)
			_belt(s)
			_straps(s, linen.darkened(0.08), true)
		"netman":
			s.lathe(TRUNK, skin, Figure.SKIN, 12)
			# a kilted cloth, high belt, and nothing else
			s.lathe([[-0.33, 0.215, 0.17], [-0.12, 0.185, 0.14], [0.08, 0.162, 0.12]], col, Figure.CLOTH, 14, 0.0, TAU, 0, 0.18)
			s.lathe([[-0.35, 0.219, 0.174], [-0.31, 0.213, 0.168]], Figure.DEVICE[team], Figure.CLOTH, 14, 0.0, TAU, 0)
			s.lathe([[0.04, 0.173, 0.133], [0.15, 0.155, 0.12]], Figure.LEATHER, Figure.HIDE, 12, 0.0, TAU, 0)
			s.lathe([[0.075, 0.178, 0.137], [0.11, 0.172, 0.133]], BRASS, Figure.STEEL, 12, 0.0, TAU, 0)
			for x in [-0.075, 0.075]:
				s.tube([[Vector3(x * 1.3, 0.44, 0.11), 0.05, 0.025], [Vector3(x, 0.43, 0.128), 0.07, 0.03], [Vector3(x * 0.2, 0.44, 0.125), 0.03, 0.02]], skin, Figure.SKIN, 8)
			s.tube([[Vector3(0.17, 0.55, 0.06), 0.025, 0.015], [Vector3(0.0, 0.36, 0.158), 0.026, 0.012], [Vector3(-0.15, 0.15, 0.11), 0.026, 0.012]], Figure.LEATHER, Figure.HIDE, 6)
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
			# lock over lock, so it is a hide and not a sheet
			var rows := [[0.08, 0.25, 0.13, -0.11], [0.24, 0.27, 0.15, -0.09], [0.42, 0.31, 0.185, -0.05], [0.58, 0.27, 0.19, -0.03]]
			for i in rows.size():
				var row: Array = rows[i]
				for j in 9:
					var a := PI - 1.75 + (j + 0.5 * (i % 2)) * 0.42 + r.randf_range(-0.1, 0.1)
					var from := Vector3(sin(a) * row[1], row[0] + 0.06, cos(a) * row[2] + row[3])
					var to := Vector3(sin(a) * (row[1] + 0.035), row[0] - 0.11 - r.randf() * 0.15, cos(a) * (row[2] + 0.04) + row[3])
					_tuft(s, from, to, r.randf_range(0.045, 0.072), fur.lightened(r.randf_range(0.0, 0.18)) if i < 3 else fur.lightened(0.14))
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
	s.mud(-0.5, -0.15, 0.45)

# brown bear, or for one in four a grey wolf
static func bear(lot: int) -> Color:
	return BEAR.lightened(0.05 * lot) if lot < 3 else Color(0.46, 0.44, 0.41)

# a lock of fur, root to point
static func _tuft(s: Figure.Sculpt, from: Vector3, to: Vector3, w: float, col: Color) -> void:
	var out := Vector3(from.x, 0, from.z).normalized()
	s.tube([[from, w, w * 0.6], [from.lerp(to, 0.45) + out * w * 0.5, w * 0.85, w * 0.45], [to, 0.003, 0.003]], col, Figure.CLOTH, 5, 0.0, TAU, 0)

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
	var bald := kind in ["legionary", "centurion"]
	Figure._face(s, r, "coif" if bald else "nasal", face, hair)
	match kind:
		"legionary", "centurion":
			var metal: Color = BRASS if kind == "centurion" else Figure.IRON
			s.lathe([[0.15, 0.105, 0.12], [0.21, 0.102, 0.117], [0.265, 0.07, 0.083], [0.29, 0.015, 0.018]], metal, Figure.STEEL, 12)
			s.lathe([[0.152, 0.111, 0.127], [0.177, 0.11, 0.126]], BRASS if kind == "legionary" else Figure.IRON, Figure.STEEL, 14, 0.0, TAU, 0)
			# neck guard behind, cheek plates before
			s.lathe([[0.07, 0.16, 0.175, -0.015], [0.155, 0.105, 0.12]], metal, Figure.STEEL, 12, PI - 1.5, PI + 1.5, 0)
			for x in [-1.0, 1.0]:
				s.tube([[Vector3(0.1 * x, 0.165, 0.035), 0.012, 0.035], [Vector3(0.096 * x, 0.085, 0.052), 0.012, 0.036], [Vector3(0.078 * x, 0.02, 0.07), 0.01, 0.022]], metal.darkened(0.08), Figure.STEEL, 7)
			if kind == "centurion":
				# the crest goes ear to ear, so he is known from the front
				for i in 17:
					var a := -1.35 + i * (2.7 / 16.0)
					var root := Vector3(sin(a) * 0.09, 0.25 + cos(a) * 0.04, 0.0)
					var tip := Vector3(sin(a) * 0.3, 0.27 + cos(a) * 0.22, 0.0)
					s.tube([[root, 0.03, 0.028], [root.lerp(tip, 0.75), 0.036, 0.032], [tip, 0.022, 0.02]], col.lightened(0.05), Figure.CLOTH, 6)
					s.tube([[tip, 0.023, 0.021], [tip + (tip - root).normalized() * 0.035, 0.008, 0.008]], WHITE, Figure.CLOTH, 6)
				s.block(Vector3(0, 0.29, 0), Vector3(0.14, 0.04, 0.05), BRASS, Figure.STEEL)
			elif lot < 2:
				s.cut([Vector2(0.1, 0.27), Vector2(0.07, 0.36), Vector2(-0.04, 0.4), Vector2(-0.13, 0.35), Vector2(-0.16, 0.22), Vector2(-0.09, 0.23)], 0.045, col, Figure.CLOTH)
				s.tube([[Vector3(0, 0.27, 0), 0.015, 0.09], [Vector3(0, 0.3, 0), 0.02, 0.1]], BRASS, Figure.STEEL, 6)
			else:
				s.tube([[Vector3(0, 0.28, 0), 0.018, 0.018], [Vector3(0, 0.33, 0), 0.028, 0.028], [Vector3(0, 0.35, 0), 0.006, 0.006]], BRASS, Figure.STEEL, 8)
		"spearman":
			# closed bronze helm: only the eyes and beard show
			s.lathe([[0.155, 0.107, 0.122], [0.215, 0.102, 0.116], [0.265, 0.072, 0.085, -0.01], [0.305, 0.015, 0.02, -0.02]], BRONZE, Figure.STEEL, 12)
			s.lathe([[0.02, 0.1, 0.105, -0.015], [0.09, 0.108, 0.12, -0.005], [0.16, 0.108, 0.123]], BRONZE, Figure.STEEL, 12, 0.55, TAU - 0.55, 0)
			s.block(Vector3(0, 0.12, 0.121), Vector3(0.022, 0.1, 0.012), BRONZE.lightened(0.1), Figure.STEEL)
			s.lathe([[0.15, 0.111, 0.126], [0.178, 0.11, 0.125]], BRONZE.lightened(0.12), Figure.STEEL, 14, 0.0, TAU, 0)
			# a low stripe of horsehair front to back
			s.cut([Vector2(0.09, 0.265), Vector2(0.02, 0.335), Vector2(-0.09, 0.325), Vector2(-0.15, 0.24), Vector2(-0.07, 0.27)], 0.022, col, Figure.CLOTH)
		"netman":
			s.lathe([[0.165, 0.096, 0.112], [0.198, 0.096, 0.112]], col, Figure.CLOTH, 12, 0.0, TAU, 0)
			s.tube([[Vector3(0, 0.18, -0.11), 0.016, 0.012], [Vector3(0.04, 0.02, -0.17), 0.018, 0.008]], col, Figure.CLOTH, 4)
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
			s.lathe([[0.158, 0.11, 0.128], [0.182, 0.11, 0.127]], Figure.BLACK, Figure.HIDE, 14, 0.0, TAU, 0)
			for x in [-1.0, 1.0]:
				s.tube([[Vector3(x * 0.042, 0.17, 0.115), 0.032, 0.032], [Vector3(x * 0.042, 0.17, 0.14), 0.028, 0.028]], BRASS, Figure.STEEL, 9)

# ---------------------------------------------------------------- what they hold
# (grip at the origin, pointing +z)
static func _weapon(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, kind: String, lot: int) -> void:
	var wood := Figure.WOOD.darkened(r.randf_range(0.0, 0.3))
	var steel := Color(0.76, 0.79, 0.84)
	var haft := func(from: float, to: float, thick: float) -> void:
		s.tube([[Vector3(0, 0, from), thick, thick], [Vector3(0, 0, to), thick, thick]], wood, Figure.HIDE, 7)
	match kind:
		"legionary", "centurion":
			# the short broad sword
			s.tube([[Vector3(0, 0, -0.07), 0.02, 0.02], [Vector3(0, 0, 0.06), 0.019, 0.019]], Figure.WOOD, Figure.HIDE, 6)
			s.tube([[Vector3(0, 0, -0.13), 0.02, 0.02], [Vector3(0, 0, -0.095), 0.045, 0.036], [Vector3(0, 0, -0.065), 0.02, 0.018]], BRASS, Figure.STEEL, 8)
			s.tube([[Vector3(0, 0, 0.055), 0.05, 0.028], [Vector3(0, 0, 0.095), 0.075, 0.025], [Vector3(0, 0, 0.11), 0.05, 0.014]], BRASS, Figure.STEEL, 8)
			s.tube([[Vector3(0, 0, 0.1), 0.048, 0.012], [Vector3(0, 0, 0.42), 0.042, 0.011], [Vector3(0, 0, 0.55), 0.046, 0.011], [Vector3(0, 0, 0.7), 0.002, 0.002]], steel, Figure.STEEL, 4)
		"spearman":
			haft.call(-0.85, 1.75, 0.022)
			s.tube([[Vector3(0, 0, -0.95), 0.004, 0.004], [Vector3(0, 0, -0.83), 0.03, 0.03]], BRONZE, Figure.STEEL, 6)
			s.tube([[Vector3(0, 0, 1.72), 0.032, 0.032], [Vector3(0, 0, 1.82), 0.022, 0.022], [Vector3(0, 0, 1.94), 0.085, 0.014], [Vector3(0, 0, 2.2), 0.002, 0.002]], steel, Figure.STEEL, 4)
			# a tassel in the army's colour below the head
			s.tube([[Vector3(0, 0, 1.7), 0.03, 0.03], [Vector3(0, -0.11, 1.6), 0.055, 0.035], [Vector3(0, -0.19, 1.56), 0.008, 0.008]], Figure.TEAM[team], Figure.CLOTH, 7)
		"netman":
			haft.call(-0.7, 1.3, 0.022)
			s.tube([[Vector3(0, 0, -0.82), 0.004, 0.004], [Vector3(0, 0, -0.68), 0.032, 0.032]], BRONZE, Figure.STEEL, 6)
			s.tube([[Vector3(0, 0, 1.24), 0.034, 0.034], [Vector3(0, 0, 1.36), 0.03, 0.03]], BRONZE, Figure.STEEL, 8)
			s.tube([[Vector3(-0.17, 0, 1.4), 0.022, 0.022], [Vector3(0, 0, 1.34), 0.028, 0.028], [Vector3(0.17, 0, 1.4), 0.022, 0.022]], BRONZE, Figure.STEEL, 6)
			for x: float in [-0.17, 0.0, 0.17]:
				var tip := 1.86 if x == 0.0 else 1.76
				s.tube([[Vector3(x, 0, 1.36), 0.02, 0.02], [Vector3(x, 0, tip - 0.14), 0.014, 0.014], [Vector3(x, 0, tip - 0.11), 0.034, 0.012], [Vector3(x, 0, tip), 0.002, 0.002]], steel, Figure.STEEL, 4)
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

static func _flame(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	var m := Vector3(0, 1, 0)
	s.tube([[Vector3(0, -0.03, 0), 0.03, 0.03], [Vector3(0, 0.02, 0), 0.075, 0.075, Color(1.0, 0.36, 0.04)], [Vector3(0.015, 0.11, 0), 0.05, 0.05, Color(1.0, 0.55, 0.06)], [Vector3(-0.02, 0.19, 0), 0.022, 0.022, Color(1.0, 0.75, 0.15)], [Vector3(0.01, 0.27, 0), 0.002, 0.002, Color(1.0, 0.9, 0.4)]], Color(1.0, 0.3, 0.03), m, 8)
	s.tube([[Vector3(0.05, 0.01, 0.03), 0.035, 0.035], [Vector3(0.09, 0.1, 0.04), 0.002, 0.002]], Color(1.0, 0.6, 0.1), m, 6)

static func _vine(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3(0, -0.3, -0.02), 0.02, 0.02], [Vector3(0.008, -0.05, 0.02), 0.026, 0.026], [Vector3(-0.006, 0.2, 0.05), 0.022, 0.022], [Vector3(0.01, 0.4, 0.07), 0.028, 0.028], [Vector3(0, 0.46, 0.08), 0.008, 0.008]], Color(0.52, 0.36, 0.17), Figure.HIDE, 7)

static func _pilum(s: Figure.Sculpt, _r: RandomNumberGenerator) -> void:
	s.tube([[Vector3(0, -0.55, 0), 0.016, 0.016], [Vector3(0, 0.45, 0), 0.016, 0.016]], Figure.WOOD, Figure.HIDE, 6)
	s.block(Vector3(0, 0.47, 0), Vector3(0.05, 0.07, 0.05), Figure.DULL, Figure.STEEL)
	s.tube([[Vector3(0, 0.5, 0), 0.008, 0.008], [Vector3(0, 0.82, 0), 0.008, 0.008], [Vector3(0, 0.86, 0), 0.026, 0.008], [Vector3(0, 0.98, 0), 0.002, 0.002]], Figure.IRON, Figure.STEEL, 4)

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
# the legion's: a tall slab bent round the body
static func _scutum(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, style: int) -> void:
	var field := banner(team, r)
	var cols := 10
	var rows := 8
	var w := 0.34
	var h := 0.56
	var spot := func(i: float, j: float, back: float) -> Vector3:
		var x := i / cols * 2.0 - 1.0
		return Vector3(x * w, h - j / rows * h * 2.0, -0.17 * x * x - back)
	var normal := func(i: float) -> Vector3:
		var x := i / cols * 2.0 - 1.0
		return Vector3(2.0 * 0.17 * x / w, 0, 1).normalized()
	for i in cols:
		for j in rows:
			var base := s.v.size()
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				s.point(spot.call(q[0], q[1], 0.0), normal.call(q[0]), field, Figure.CLOTH)
			s.quad(base, base + 1, base + 2, base + 3)
			base = s.v.size()
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				s.point(spot.call(q[0], q[1], 0.035), -normal.call(q[0]), Figure.wood_back(i), Figure.HIDE)
			s.quad(base, base + 1, base + 2, base + 3)
	# a shape on the face, corners as (across -1..1, up in metres)
	var paint := func(pts: Array, col: Color) -> void:
		var at := func(t: float, a: Vector2, b: Vector2) -> Array:
			var p := a.lerp(b, t)
			return [Vector3(p.x * w, p.y, -0.17 * p.x * p.x + 0.006), Vector3(2.0 * 0.17 * p.x / w, 0, 1).normalized()]
		for k in 6:
			var base := s.v.size()
			for q in [at.call(k / 6.0, pts[0], pts[1]), at.call((k + 1) / 6.0, pts[0], pts[1]), at.call((k + 1) / 6.0, pts[3], pts[2]), at.call(k / 6.0, pts[3], pts[2])]:
				s.point(q[0], q[1], col, Figure.HIDE)
			s.quad(base, base + 1, base + 2, base + 3)
	var bar := func(a: Vector2, b: Vector2, thick: float, col: Color) -> void:
		var side := Vector2(-(b.y - a.y), (b.x - a.x) * w).normalized() * thick
		side.x /= w
		paint.call([a + side, b + side * 0.4, b - side * 0.4, a - side], col)
	var gold := BRASS.lightened(0.2)
	for x in [-1.0, 1.0]:
		bar.call(Vector2(x * 0.91, h), Vector2(x * 0.91, -h), 0.035, BRASS)
		for y in [-1.0, 1.0]:
			if style == 0:
				# wings spread from the boss, and thunderbolts
				for f in 3:
					bar.call(Vector2(x * 0.25, y * (0.02 + f * 0.025)), Vector2(x * (0.78 - f * 0.08), y * (0.07 + f * 0.085)), 0.03, gold)
				bar.call(Vector2(0, y * 0.11), Vector2(x * 0.3, y * 0.28), 0.02, gold)
				bar.call(Vector2(x * 0.3, y * 0.28), Vector2(x * 0.12, y * 0.3), 0.02, gold)
				bar.call(Vector2(x * 0.12, y * 0.3), Vector2(x * 0.5, y * 0.46), 0.02, gold)
			else:
				bar.call(Vector2(x * 0.15, y * 0.08), Vector2(x * 0.7, y * 0.43), 0.052, WHITE)
				bar.call(Vector2(x * 0.7, y * 0.43), Vector2(x * 0.25, y * 0.43), 0.036, WHITE)
	for y in [-1.0, 1.0]:
		paint.call([Vector2(-1, y * h), Vector2(1, y * h), Vector2(1, y * (h - 0.06)), Vector2(-1, y * (h - 0.06))], BRASS)
		bar.call(Vector2(0, y * 0.1), Vector2(0, y * 0.46), 0.032, gold if style == 0 else WHITE)
	for i in cols:
		for j in [0, rows]:
			s.flat([spot.call(i, j, 0.035), spot.call(i + 1, j, 0.035), spot.call(i + 1, j, -0.004), spot.call(i, j, -0.004)], Vector3(0, 1 if j == 0 else -1, 0), BRASS, Figure.STEEL)
	for j in rows:
		for i in [0, cols]:
			s.flat([spot.call(i, j, 0.035), spot.call(i, j + 1, 0.035), spot.call(i, j + 1, -0.004), spot.call(i, j, -0.004)], Vector3(-1 if i == 0 else 1, 0, 0), BRASS, Figure.STEEL)
	s.tube([[Vector3(0, 0, 0.0), 0.11, 0.11], [Vector3(0, 0, 0.03), 0.085, 0.085], [Vector3(0, 0, 0.085), 0.045, 0.045], [Vector3(0, 0, 0.1), 0.006, 0.006]], BRASS, Figure.STEEL, 12)

# the spear wall's: a great round dish
static func _aspis(s: Figure.Sculpt, r: RandomNumberGenerator, team: int, style: int) -> void:
	var field := banner(team, r)
	var R := 0.45
	var ring := func(z: float, f: float, c: Color) -> Array:
		return [Vector3(0, 0, z), R * f, R * f, c]
	s.tube([ring.call(-0.045, 1.0, BRONZE), ring.call(0.0, 1.0, BRONZE), ring.call(0.015, 0.87, BRONZE)], BRONZE, Figure.STEEL, 24, 0.0, TAU, 0)
	s.tube([ring.call(0.012, 0.87, field), ring.call(0.05, 0.62, field), ring.call(0.07, 0.3, field), ring.call(0.076, 0.01, field)], field, Figure.CLOTH, 24, 0.0, TAU, 0)
	s.tube([ring.call(-0.043, 0.98, Figure.WOOD), ring.call(-0.05, 0.02, Figure.WOOD)], Figure.WOOD, Figure.HIDE, 24, 0.0, TAU, 0)
	var sign: Color = Figure.DEVICE[team].lightened(0.1)
	var bar := func(a: Vector2, b: Vector2) -> void:
		s.tube([[Vector3(a.x, a.y, 0.072), 0.035, 0.02], [Vector3(b.x, b.y, 0.072), 0.035, 0.02]], sign, Figure.HIDE, 6)
	match style:
		0:
			bar.call(Vector2(-0.16, -0.17), Vector2(0, 0.19))
			bar.call(Vector2(0.16, -0.17), Vector2(0, 0.19))
		1:
			for i in 6:
				var a := i * TAU / 6.0
				bar.call(Vector2.ZERO, Vector2(sin(a), cos(a)) * 0.24)
		2:
			for y in [-0.09, 0.09]:
				bar.call(Vector2(-0.2, y - 0.07), Vector2(0, y + 0.06))
				bar.call(Vector2(0, y + 0.06), Vector2(0.2, y - 0.07))
		_:
			s.tube([ring.call(0.04, 0.5, sign), ring.call(0.062, 0.46, sign), ring.call(0.085, 0.01, sign)], sign, Figure.HIDE, 16, 0.0, TAU, 0)
