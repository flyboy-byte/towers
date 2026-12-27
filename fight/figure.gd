class_name Figure
extends Node3D
# How a man (and his horse) looks: meshes and joints. No behaviour here.
#
# Each joint carries one merged mesh (colour in the vertices, metal/roughness in the
# UVs), built once per variant and shared by every man who drew the same lot.

const TEAM := [Color(0.66, 0.13, 0.17), Color(0.13, 0.27, 0.66)]
const DEVICE := [Color(0.78, 0.72, 0.57), Color(0.79, 0.62, 0.23)]     # each army's second colour

# surfaces: (metallic, roughness, mail rings)
const CLOTH := Vector3(0.0, 0.92, 0.0)
const HIDE := Vector3(0.0, 0.68, 0.0)
const SKIN := Vector3(0.0, 0.62, 0.0)
const STEEL := Vector3(0.68, 0.42, 0.0)
const MAIL := Vector3(0.55, 0.48, 1.0)

const IRON := Color(0.50, 0.52, 0.55)
const DULL := Color(0.36, 0.35, 0.35)
const RINGS := Color(0.40, 0.41, 0.43)
const MUD := Color(0.25, 0.19, 0.12)
const LEATHER := Color(0.27, 0.17, 0.09)
const BLACK := Color(0.07, 0.05, 0.04)
const WOOD := Color(0.45, 0.31, 0.16)
const LINEN := Color(0.72, 0.64, 0.47)
const EARTH := [Color(0.36, 0.27, 0.16), Color(0.42, 0.40, 0.31), Color(0.25, 0.22, 0.20), Color(0.50, 0.38, 0.20), Color(0.30, 0.30, 0.22), Color(0.55, 0.47, 0.34)]
const SKINS := [Color(0.82, 0.60, 0.45), Color(0.74, 0.52, 0.37), Color(0.86, 0.66, 0.52), Color(0.60, 0.41, 0.28)]
const HAIR := [Color(0.16, 0.10, 0.06), Color(0.34, 0.20, 0.09), Color(0.55, 0.40, 0.18), Color(0.08, 0.07, 0.07), Color(0.45, 0.43, 0.40), Color(0.45, 0.18, 0.07)]
const COATS := [Color(0.34, 0.18, 0.09), Color(0.13, 0.10, 0.09), Color(0.52, 0.33, 0.15), Color(0.60, 0.58, 0.55), Color(0.24, 0.12, 0.07)]

static var cache := {}

var rig: Node3D          # carries the body; moved once a frame, not with every step of the battle
var body: Node3D
var torso: Node3D
var head: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arm_r: Node3D
var arm_l: Node3D
var elbow_r: Node3D
var elbow_l: Node3D
var hocks: Array[Node3D] = []      # horse's knees, one per hoof
var weapon: Node3D
var shield_node: Node3D
var mounted := false
var lot := 0.0             # evenly spread through the men of his kind: what matters in the fight goes by this, not by dice
var hooves: Array[Node3D] = []
var seat := 0.94
var gear: Gear                     # whatever he has that moves besides himself

# ---- plain primitives (scenery, arrows, blood use these)
static func mat(color: Color, metal := 0.0) -> StandardMaterial3D:
	var key := "%s:%f" % [color.to_html(), metal]
	if not cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metal
		m.roughness = 0.45 if metal > 0 else 0.9
		cache[key] = m
	return cache[key]

static func part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color, metal := 0.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = at
	n.material_override = mat(color, metal)
	parent.add_child(n)
	return n

static func box(x: float, y: float, z: float) -> BoxMesh:
	var key := "b%.3f,%.3f,%.3f" % [x, y, z]
	if not cache.has(key):
		var m := BoxMesh.new()
		m.size = Vector3(x, y, z)
		cache[key] = m
	return cache[key]

static func cyl(top: float, bottom: float, height: float, sides := 7) -> CylinderMesh:
	var key := "c%.3f,%.3f,%.3f,%d" % [top, bottom, height, sides]
	if not cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = sides
		m.rings = 1
		cache[key] = m
	return cache[key]

static func joint(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	parent.add_child(n)
	return n

# ---------------------------------------------------------------- the mesh maker
class Sculpt:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()

	func point(p: Vector3, normal: Vector3, col: Color, m: Vector3) -> int:
		v.append(p)
		n.append(normal)
		c.append(col)
		uv.append(Vector2(m.x, m.y))
		uv2.append(Vector2(m.z, 0))
		return v.size() - 1

	# winding follows the normals, so no shape can come out inside out
	func tri(a: int, b: int, d: int) -> void:
		var face := (v[b] - v[a]).cross(v[d] - v[a])
		if face.length_squared() < 1e-12:
			return
		if face.dot(n[a] + n[b] + n[d]) > 0.0:
			idx.append_array([a, d, b])
		else:
			idx.append_array([a, b, d])

	func quad(a: int, b: int, d: int, e: int) -> void:
		tri(a, b, d)
		tri(a, d, e)

	func flat(p: Array, normal: Vector3, col: Color, m: Vector3) -> void:
		var at := v.size()
		for q in p:
			point(q, normal, col, m)
		for i in range(1, p.size() - 1):
			tri(at, at + i, at + i + 1)

	# A skin over a row of ellipses. Each ring is [centre, half width, half depth, colour?].
	# Angle 0 is the front of an upright ring; a0..a1 cuts an open shell out of it.
	# stripe darkens every other face (quilting, folds).
	func tube(rings: Array, col: Color, m := Vector3(0, 0.9, 0), sides := 8, a0 := 0.0, a1 := TAU, caps := 3, stripe := 0.0) -> void:
		var count := rings.size()
		var frames := []
		for i in count:
			var d: Vector3 = (rings[mini(i + 1, count - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
			if d == Vector3.ZERO:
				d = Vector3.UP
			var u := (Vector3.RIGHT - d * d.x).normalized()
			if absf(d.x) > 0.95:
				u = (Vector3.UP - d * d.y).normalized()
			var w := u.cross(d)
			var lo: Array = rings[maxi(i - 1, 0)]
			var hi: Array = rings[mini(i + 1, count - 1)]
			var run: float = maxf((hi[0] - lo[0]).length(), 0.004)
			var slope := clampf(-((hi[1] + hi[2]) - (lo[1] + lo[2])) * 0.5 / run, -2.5, 2.5)
			frames.append([u, w, d, slope])
		var at := func(i: int, j: int) -> Array:
			var r: Array = rings[i]
			var f: Array = frames[i]
			var a := a0 + (a1 - a0) * j / sides
			var p: Vector3 = r[0] + f[0] * (sin(a) * r[1]) + f[1] * (cos(a) * r[2])
			var out: Vector3 = (f[0] * (sin(a) * r[2]) + f[1] * (cos(a) * r[1])).normalized()
			return [p, (out + f[2] * f[3]).normalized(), r[3] if r.size() > 3 else col]
		if stripe > 0.0:
			for j in sides:
				var shade := stripe if j % 2 else 0.0
				var base := v.size()
				for i in count:
					for k in 2:
						var q: Array = at.call(i, j + k)
						point(q[0], q[1], (q[2] as Color).darkened(shade), m)
				for i in count - 1:
					quad(base + i * 2, base + i * 2 + 1, base + i * 2 + 3, base + i * 2 + 2)
		else:
			var base := v.size()
			for i in count:
				for j in sides + 1:
					var q: Array = at.call(i, j)
					point(q[0], q[1], q[2], m)
			var row := sides + 1
			for i in count - 1:
				for j in sides:
					var a := base + i * row + j
					quad(a, a + 1, a + row + 1, a + row)
		for end in 2:
			if caps & (1 << end) == 0:
				continue
			var i := 0 if end == 0 else count - 1
			var out: Vector3 = frames[i][2] * (-1.0 if end == 0 else 1.0)
			var rim := []
			for j in sides:
				rim.append(at.call(i, j)[0])
			flat(rim, out, rings[i][3] if rings[i].size() > 3 else col, m)

	# upright tube from [y, half width, half depth, z?, x?] rows
	func lathe(rows: Array, col: Color, m := Vector3(0, 0.9, 0), sides := 8, a0 := 0.0, a1 := TAU, caps := 3, stripe := 0.0) -> void:
		var rings := []
		for r in rows:
			rings.append([Vector3(r[4] if r.size() > 4 else 0.0, r[0], r[3] if r.size() > 3 else 0.0), r[1], r[2]])
		tube(rings, col, m, sides, a0, a1, caps, stripe)

	func block(at: Vector3, size: Vector3, col: Color, m := Vector3(0, 0.9, 0), turn := Basis.IDENTITY) -> void:
		var h := size * 0.5
		for axis in 3:
			for s in [-1.0, 1.0]:
				var out := Vector3.ZERO
				out[axis] = s
				var a := (axis + 1) % 3
				var b := (axis + 2) % 3
				var face := []
				for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p := out * h[axis]
					p[a] = k[0] * h[a]
					p[b] = k[1] * h[b]
					face.append(at + turn * p)
				flat(face, turn * out, col, m)

	# a flat piece cut from an outline of (z, y) points, standing fore-and-aft
	func cut(outline: Array, thick: float, col: Color, m := Vector3(0, 0.9, 0), x := 0.0) -> void:
		var pts := PackedVector2Array(outline)
		var t := Geometry2D.triangulate_polygon(pts)
		for s in [-1.0, 1.0]:
			var base := v.size()
			for p in pts:
				point(Vector3(x + s * thick * 0.5, p.y, p.x), Vector3(s, 0, 0), col, m)
			for i in range(0, t.size(), 3):
				tri(base + t[i], base + t[i + 1], base + t[i + 2])
		var mid := Vector2.ZERO
		for p in pts:
			mid += p / pts.size()
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var side := Vector2(b.y - a.y, a.x - b.x).normalized()
			if side.dot((a + b) * 0.5 - mid) < 0:
				side = -side
			var h := thick * 0.5
			flat([Vector3(x - h, a.y, a.x), Vector3(x + h, a.y, a.x), Vector3(x + h, b.y, b.x), Vector3(x - h, b.y, b.x)], Vector3(0, side.y, side.x), col.lightened(0.1), m)

	# caked mud, heaviest at `low` and gone by `high`
	func mud(low: float, high: float, amount: float) -> void:
		for i in v.size():
			var h := clampf((high - v[i].y) / (high - low), 0.0, 1.0)
			if h > 0.0:
				var patch := 0.65 + 0.35 * sin(v[i].x * 71.0 + v[i].z * 53.0 + v[i].y * 29.0)
				c[i] = c[i].lerp(MUD, h * amount * patch)

	# keep only what lies above (or below) a joint; the lower half is moved to hang from it
	func split(at: Vector3, below: bool) -> void:
		var near := 0
		for i in v.size():
			if v[i].distance_squared_to(at) < v[near].distance_squared_to(at):
				near = i
		var ball := c[near]
		var stuff := Vector3(uv[near].x, uv[near].y, uv2[near].x)
		var size := v[near].distance_to(at)
		var old := [v, n, c, uv, uv2, idx]
		v = PackedVector3Array()
		n = PackedVector3Array()
		c = PackedColorArray()
		uv = PackedVector2Array()
		uv2 = PackedVector2Array()
		idx = PackedInt32Array()
		var moved := {}
		for t in range(0, old[5].size(), 3):
			var mid: float = (old[0][old[5][t]].y + old[0][old[5][t + 1]].y + old[0][old[5][t + 2]].y) / 3.0
			if (mid < at.y) != below:
				continue
			for k in 3:
				var i: int = old[5][t + k]
				if not moved.has(i):
					moved[i] = v.size()
					v.append(old[0][i] - (at if below else Vector3.ZERO))
					n.append(old[1][i])
					c.append(old[2][i])
					uv.append(old[3][i])
					uv2.append(old[4][i])
				idx.append(moved[i])
		if not below:
			# a rounded joint, so a bend never opens a gap
			var r := size * 0.98
			tube([[at + Vector3(0, r, 0), 0.004, 0.004], [at + Vector3(0, r * 0.7, 0), r * 0.71, r * 0.71], [at, r, r], [at - Vector3(0, r * 0.7, 0), r * 0.71, r * 0.71], [at - Vector3(0, r, 0), 0.004, 0.004]], ball, stuff, 8)

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_INDEX] = idx
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return out

static func skin_material() -> ShaderMaterial:
	if not cache.has("figure"):
		var s := Shader.new()
		s.code = """
shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	// wear and grime, and the rings of mail when close enough to see them
	float near = 1.0 - smoothstep(0.012, 0.05, length(fwidth(at)));
	col *= 0.72 + 0.34 * noise(at * 11.0) + 0.18 * noise(at * 37.0);
	float rings = step(0.45, fract(at.y * 70.0 + 0.5 * step(0.5, fract((at.x + at.z) * 62.0))));
	col *= mix(1.0, mix(0.9, 0.72 + 0.5 * rings, near), UV2.x);
	ALBEDO = col;
	METALLIC = UV.x;
	ROUGHNESS = UV.y;
	SPECULAR = 0.35;
}
"""
		var m := ShaderMaterial.new()
		m.shader = s
		cache["figure"] = m
	return cache["figure"]

# the shared mesh for this key, built on first use
static func made(key: String, make: Callable) -> ArrayMesh:
	if not cache.has(key):
		var s := Sculpt.new()
		var r := RandomNumberGenerator.new()
		r.seed = hash(key)
		make.call(s, r)
		cache[key] = s.mesh()
	return cache[key]

# one half of a limb, cut at a joint; both halves share a seed so they match
static func _half(s: Sculpt, r: RandomNumberGenerator, key: String, make: Callable, at: Vector3, below: bool) -> void:
	r.seed = hash(key)
	make.call(s, r)
	s.split(at, below)

static func half(key: String, make: Callable, at: Vector3, below: bool) -> ArrayMesh:
	return made(key + ("lo" if below else "up"), _half.bind(key, make, at, below))

static func piece(parent: Node3D, at: Vector3, m: ArrayMesh, cast_shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = m
	node.material_override = skin_material()
	node.position = at
	if not cast_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

static func pick(r: RandomNumberGenerator, from: Array) -> Variant:
	return from[r.randi() % from.size()]

static func cloth_of(team: int, r: RandomNumberGenerator) -> Color:
	# dyed wool: every man's has faded and soiled differently
	var col: Color = TEAM[team].lerp(Color(0.33, 0.26, 0.21), r.randf_range(0.12, 0.32))
	return col.darkened(r.randf_range(0.0, 0.18))

# ---------------------------------------------------------------- putting him together
func dress(team_id: int, what: String, calling := "") -> void:
	rig = joint(self, Vector3.ZERO)
	rig.top_level = true
	if calling in LooksMen.KINDS:
		LooksMen.dress(self, team_id, calling)
		return
	if calling == "ballista":
		LooksEngine.dress(self, team_id)
		return
	var role := calling if calling in ["crossbow", "javelin", "axe", "lancer", "levy", "standard"] else what
	mounted = what == "horse"
	seat = 1.62 if mounted else 0.94
	var face := randi() % 4                              # skin and hair go together on head and hands
	var k := "%d%s" % [team_id, role]
	var outfit := randi() % 6
	var legwear := randi() % 6
	body = joint(rig, Vector3.ZERO)
	for i in 2:
		var side := i * 2 - 1
		var at := Vector3(0.27 * side, seat, -0.05) if mounted else Vector3(0.11 * side, 0.94, 0)
		var ltype := "hose"
		if what == "knight" or role == "lancer":
			ltype = "plate"
		elif role == "javelin":
			ltype = "bare"
		elif role == "axe":
			ltype = "furleg"
		elif role == "levy":
			ltype = "levyhose"
		elif what == "halberd" and legwear < 3:
			ltype = "greave"
		var lk := "%d%s%d%s" % [team_id, ltype, legwear, str(face) if ltype == "bare" else ""]
		var hip := piece(body, at, made("thigh" + lk, _thigh.bind(team_id, lk, legwear, face)))
		var knee := piece(hip, Vector3(0, -0.47, 0), made("shin" + lk, _shin.bind(team_id, lk, legwear, face)), false)
		legs.append(hip)
		knees.append(knee)
	if mounted:
		_mount(team_id, role == "lancer")
	torso = piece(body, Vector3(0, seat, 0), made("torso%s%d" % [k, outfit], _torso.bind(team_id, role, outfit)))
	var hv := randi() % 8
	head = piece(torso, Vector3(0, 0.64, 0), made("head%s%d%d" % [k, hv, face], _head.bind(team_id, role, hv, face)))
	var av := randi() % 3
	for side: float in [-1.0, 1.0]:
		var ak := "arm%s%s%d%d%d" % ["r" if side < 0 else "l", k, outfit, av, face]
		var make := _arm.bind(team_id, role, outfit, av, face, side)
		var bend := Vector3(side * 0.028, -0.29, -0.022)
		var upper := piece(torso, Vector3(0.23 * side, 0.5, 0), half(ak, make, bend, false), false)
		var fore := piece(upper, bend, half(ak, make, bend, true), false)
		if side < 0:
			arm_r = upper
			elbow_r = fore
		else:
			arm_l = upper
			elbow_l = fore

	var arm_kind := what
	if role == "javelin":
		arm_kind = "javelin"
	elif role == "axe":
		arm_kind = "dane_axe"
	elif role == "lancer":
		arm_kind = "lance"
	elif role == "levy":
		arm_kind = ["pitchfork", "flail", "cleaver", "hayfork"][randi() % 4]
	elif role == "standard":
		arm_kind = "blade"
	elif what in ["sword", "shield", "horse"]:
		arm_kind = ["blade", "blade", "blade", "axe", "mace"][randi() % 5]
	elif what == "knight":
		arm_kind = "longsword" if randf() < 0.7 else "mace"
	var wv := randi() % 3
	weapon = joint(elbow_r, Vector3(0, -0.6, 0) - elbow_r.position)         # an archer's right hand holds nothing
	if what != "archer":
		var wteam := team_id if arm_kind == "lance" else -1
		piece(weapon, Vector3.ZERO, made("weapon%s%s%d%d" % [arm_kind, what == "horse", wv, wteam], _weapon.bind(arm_kind, what == "horse", wv, team_id)))

	var shape := ""
	if what == "shield":
		shape = "tower"
	elif what in ["knight", "horse"] or role in ["lancer", "standard"]:
		shape = "heater"
	elif role == "javelin":
		shape = "buckler"
	elif role == "sword" and lot < 0.7:
		shape = "round" if randf() < 0.6 else "heater"
	if shape:
		var style := randi() % 6
		var at := Vector3(0.0, -0.56, 0.2) if shape == "tower" else (Vector3(0.04, -0.55, 0.145) if shape == "buckler" else Vector3(0.04, -0.54, 0.165))
		shield_node = piece(elbow_l, at - elbow_l.position, made("shield%d%s%d" % [team_id, shape, style], _shield.bind(team_id, shape, style)))
		shield_node.rotation = Vector3(0.65, 0.12 if shape == "tower" else 0.3, 0)

	var tall := randf_range(0.96, 1.05) * (1.08 if what == "knight" or role == "lancer" else (1.04 if role == "axe" else (0.96 if role == "levy" else 1.0)))
	scale = Vector3(tall * 1.14, tall * 1.02, tall * 1.14)
	if mounted:
		scale = Vector3.ONE * tall * 1.1

# ---------------------------------------------------------------- legs
static func _thigh(s: Sculpt, r: RandomNumberGenerator, team: int, key: String, style: int, face := 0) -> void:
	if "bare" in key:
		s.lathe([[-0.49, 0.054, 0.056], [-0.38, 0.063, 0.068], [-0.2, 0.082, 0.088], [-0.04, 0.09, 0.098], [0.04, 0.07, 0.075]], SKINS[face], SKIN)
		return
	var hose: Color = EARTH[style].darkened(0.15) if ("levy" in key or "furleg" in key or style % 3 != 0) else cloth_of(team, r).darkened(0.35)
	s.lathe([[-0.49, 0.054, 0.056], [-0.38, 0.063, 0.068], [-0.2, 0.082, 0.088], [-0.04, 0.09, 0.098], [0.04, 0.07, 0.075]], hose, CLOTH)
	if "plate" in key:
		s.lathe([[-0.46, 0.064, 0.068], [-0.3, 0.078, 0.084], [-0.1, 0.093, 0.1]], IRON, STEEL, 8, -2.0, 2.0, 0)

static func _shin(s: Sculpt, r: RandomNumberGenerator, team: int, key: String, style: int, face := 0) -> void:
	if "bare" in key:
		var skin: Color = SKINS[face]
		s.lathe([[-0.42, 0.038, 0.042], [-0.28, 0.046, 0.05, -0.004], [-0.13, 0.062, 0.07, -0.012], [-0.02, 0.054, 0.06], [0.04, 0.045, 0.05]], skin, SKIN)
		# strapped leather sandals and bare-ish foot
		s.lathe([[-0.445, 0.044, 0.05], [-0.39, 0.043, 0.048]], LEATHER, HIDE, 8, 0.0, TAU, 0)
		s.lathe([[-0.34, 0.046, 0.051], [-0.315, 0.048, 0.053]], LEATHER.darkened(0.15), HIDE, 8, 0.0, TAU, 0)
		s.tube([[Vector3(0, -0.425, -0.065), 0.034, 0.034], [Vector3(0, -0.428, -0.025), 0.053, 0.042], [Vector3(0, -0.437, 0.075), 0.052, 0.032], [Vector3(0, -0.45, 0.16), 0.03, 0.017]], skin.darkened(0.08), SKIN, 8)
		s.block(Vector3(0, -0.464, 0.04), Vector3(0.092, 0.018, 0.2), LEATHER.darkened(0.25), HIDE)
		s.block(Vector3(0, -0.426, 0.08), Vector3(0.098, 0.022, 0.032), LEATHER, HIDE)
		s.mud(-0.46, -0.1, 0.7)
		return
	var hose: Color = EARTH[style].darkened(0.15) if ("levy" in key or "furleg" in key or style % 3 != 0) else cloth_of(team, r).darkened(0.35)
	var hide := DULL.darkened(0.2) if "plate" in key else LEATHER.darkened(r.randf_range(0.0, 0.45))
	s.lathe([[-0.42, 0.038, 0.042], [-0.28, 0.046, 0.05, -0.004], [-0.13, 0.062, 0.07, -0.012], [-0.02, 0.054, 0.06], [0.04, 0.045, 0.05]], hose, CLOTH)
	# boot: shaft, foot and sole
	var top: float = -0.2 if style % 2 else -0.29
	s.lathe([[-0.45, 0.05, 0.056], [-0.38, 0.047, 0.052], [top, 0.062, 0.07, -0.01]], hide, HIDE, 8, 0.0, TAU, 1)
	s.lathe([[top - 0.01, 0.068, 0.076, -0.01], [top + 0.025, 0.067, 0.075, -0.01]], hide.lightened(0.12), HIDE, 8, 0.0, TAU, 0)
	if "furleg" in key:
		var fur: Color = (EARTH[style % EARTH.size()] as Color).darkened(0.18)
		s.lathe([[top - 0.025, 0.078, 0.086, -0.01], [top + 0.045, 0.074, 0.082, -0.01]], fur, CLOTH, 9, 0.0, TAU, 0, 0.25)
	s.tube([[Vector3(0, -0.425, -0.065), 0.035, 0.035], [Vector3(0, -0.428, -0.025), 0.056, 0.045], [Vector3(0, -0.437, 0.075), 0.056, 0.035], [Vector3(0, -0.45, 0.165), 0.032, 0.018]], hide, HIDE, 8)
	s.block(Vector3(0, -0.465, 0.04), Vector3(0.095, 0.018, 0.2), BLACK, HIDE)
	if "plate" in key or "greave" in key:
		var steel := IRON if "plate" in key else DULL
		s.lathe([[-0.39, 0.05, 0.055], [-0.15, 0.07, 0.078, -0.008], [-0.05, 0.063, 0.07]], steel, STEEL, 8, -2.2, 2.2, 0)
		s.tube([[Vector3(0, -0.075, 0.035), 0.03, 0.03], [Vector3(0, -0.0, 0.05), 0.07, 0.045], [Vector3(0, 0.07, 0.035), 0.03, 0.03]], steel.lightened(0.08), STEEL, 7)
		if "plate" in key:
			s.tube([[Vector3(0, -0.425, -0.02), 0.064, 0.054], [Vector3(0, -0.437, 0.08), 0.064, 0.042], [Vector3(0, -0.45, 0.182), 0.028, 0.022]], IRON.darkened(0.1), STEEL, 8)
	s.mud(-0.46, -0.08, 0.75)

# ---------------------------------------------------------------- body
# what is worn under, and over, by kind and lot
static func _coat_of(team: int, what: String, outfit: int, r: RandomNumberGenerator) -> Array:
	# [surface, colour, quilted]
	if what in ["knight", "lancer"]:
		return [STEEL, IRON, false]
	if what == "levy":
		var col: Color = LINEN.darkened(r.randf_range(0.06, 0.24)) if outfit % 2 == 0 else EARTH[(outfit + r.randi() % 2) % EARTH.size()]
		return [CLOTH, col, false]
	if what == "javelin":
		var col: Color = LINEN.darkened(r.randf_range(0.0, 0.16)) if outfit % 3 == 0 else EARTH[outfit % EARTH.size()]
		return [CLOTH, col, false]
	if what == "axe":
		return [HIDE, EARTH[(outfit + 2) % EARTH.size()].darkened(0.2), false]
	if what in ["halberd", "horse", "standard"] or outfit == 1 or outfit == 4:
		return [MAIL, RINGS, false]
	var col: Color = EARTH[(outfit + r.randi() % 2) % EARTH.size()]
	if outfit == 0:
		col = LINEN
	elif outfit == 5 or (what in ["archer", "crossbow"] and outfit == 3):
		col = cloth_of(team, r).lerp(EARTH[0], 0.25)
	return [CLOTH, col, true]

static func _torso(s: Sculpt, r: RandomNumberGenerator, team: int, what: String, outfit: int) -> void:
	var team_col := cloth_of(team, r)
	var dev: Color = DEVICE[team]
	if what == "axe":
		_axe_torso(s, r, team_col, dev, outfit)
		return
	var coat := _coat_of(team, what, outfit, r)
	var m: Vector3 = coat[0]
	var col: Color = coat[1]
	var quilt := 0.16 if coat[2] else 0.0
	var trunk := [[-0.09, 0.14, 0.1], [0.04, 0.158, 0.113], [0.13, 0.137, 0.102], [0.3, 0.172, 0.13, 0.008], [0.43, 0.197, 0.134, 0.004], [0.52, 0.19, 0.11], [0.585, 0.11, 0.078], [0.61, 0.06, 0.06]]
	s.lathe(trunk, col, m, 12, 0.0, TAU, 3, quilt)
	# skirt of the coat over the hips
	var hem := -0.22 if what == "javelin" else (-0.2 if what in ["archer", "crossbow"] else -0.27)
	if what in ["knight", "lancer"]:
		s.lathe([[hem, 0.19, 0.145], [-0.1, 0.17, 0.126], [0.04, 0.162, 0.118]], RINGS, MAIL, 12, 0.0, TAU, 0)
	else:
		s.lathe([[hem, 0.195, 0.148], [-0.1, 0.174, 0.128], [0.04, 0.163, 0.118]], col.darkened(0.08), m, 12, 0.0, TAU, 1 if what == "javelin" else 0, quilt)
	# tabard or surcoat in the army's colour (levy wears NO team livery)
	var wears := what in ["knight", "lancer", "horse", "pike", "shield", "halberd", "standard", "crossbow"] or (what not in ["levy", "javelin"] and outfit != 5)
	if wears:
		var heavy := what in ["knight", "lancer"]
		var long := heavy or (what == "shield" and outfit % 2 == 0)
		var low := -0.42 if long else -0.29
		var over := []
		for row in [[low, 0.215, 0.17], [-0.1, 0.186, 0.14], [0.05, 0.172, 0.127], [0.13, 0.149, 0.115], [0.3, 0.185, 0.143, 0.008], [0.43, 0.208, 0.147, 0.004], [0.525, 0.199, 0.122], [0.592, 0.117, 0.087]]:
			over.append(row)
		var wide := 1.45 if heavy else (0.95 if what in ["archer", "crossbow"] else 1.12)
		for side in [0.0, PI]:
			s.lathe(over, team_col, CLOTH, 6, side - wide, side + wide, 0, 0.07)
		# the device: a stripe, a band or a cross, the same colour throughout the army
		var lifted := []
		for row in over:
			lifted.append([row[0], row[1] + 0.006, row[2] + 0.006, row[3] if row.size() > 3 else 0.0])
		match (outfit + (2 if heavy else 0)) % 4:
			0:
				s.lathe(lifted.slice(0, 7), dev, CLOTH, 2, -0.24, 0.24, 0)
				s.lathe(lifted.slice(0, 7), dev, CLOTH, 2, PI - 0.24, PI + 0.24, 0)
			1:
				s.lathe(lifted.slice(3, 7), dev, CLOTH, 2, -0.2, 0.2, 0)
				s.lathe([[0.31, 0.193, 0.151, 0.008], [0.39, 0.207, 0.152, 0.005]], dev, CLOTH, 6, -0.85, 0.85, 0)
			2:
				s.lathe(lifted.slice(0, 2), dev, CLOTH, 6, -wide, wide, 0)
			_:
				s.lathe(lifted.slice(3, 7), dev, CLOTH, 4, 0.1, 0.85, 0)
	elif what in ["archer", "sword", "javelin"]:
		# a strip of the army's colour across the chest for the man without a tabard
		var sash := []
		for i in 6:
			var t := i / 5.0
			var y := 0.53 - t * 0.43
			sash.append(Vector3(0.13 - t * 0.25, y, 0.14 if y > 0.25 else 0.125))
		for i in 5:
			var a: Vector3 = sash[i]
			var b: Vector3 = sash[i + 1]
			s.flat([a + Vector3(0.045, 0.02, 0), a - Vector3(0.045, 0.02, 0), b - Vector3(0.045, 0.02, 0), b + Vector3(0.045, 0.02, 0)], Vector3(0, 0, 1), team_col, CLOTH)
	# belt (rope for levy), buckle, pouch, knife
	if what == "levy":
		s.lathe([[0.06, 0.178, 0.135], [0.105, 0.168, 0.128]], Color(0.60, 0.50, 0.30), CLOTH, 10, 0.0, TAU, 0, 0.22)
		s.tube([[Vector3(0.04, 0.08, 0.132), 0.014, 0.014], [Vector3(0.06, -0.06, 0.155), 0.012, 0.012]], Color(0.58, 0.48, 0.28), CLOTH, 5)
		s.tube([[Vector3(0.01, 0.08, 0.132), 0.014, 0.014], [Vector3(-0.02, -0.09, 0.15), 0.011, 0.011]], Color(0.58, 0.48, 0.28), CLOTH, 5)
	else:
		s.lathe([[0.055, 0.183, 0.139], [0.11, 0.172, 0.132]], LEATHER, HIDE, 12, 0.0, TAU, 0)
		s.block(Vector3(0.015, 0.083, 0.138), Vector3(0.05, 0.05, 0.02), Color(0.66, 0.53, 0.24), STEEL)
	var bag := 1.0 if r.randf() < 0.5 else -1.0
	s.tube([[Vector3(0.155 * bag, -0.085, 0.085), 0.025, 0.018], [Vector3(0.155 * bag, -0.05, 0.095), 0.05, 0.035], [Vector3(0.152 * bag, 0.055, 0.092), 0.036, 0.022]], LEATHER.lightened(0.1), HIDE, 7)
	if what != "levy":
		s.tube([[Vector3(-0.17 * bag, -0.2, 0.03), 0.008, 0.008], [Vector3(-0.175 * bag, 0.04, 0.07), 0.026, 0.018]], BLACK, HIDE, 6)
		s.tube([[Vector3(-0.175 * bag, 0.04, 0.07), 0.014, 0.014], [Vector3(-0.18 * bag, 0.13, 0.085), 0.016, 0.016]], WOOD, HIDE, 6)
	# collar, or a steel gorget and breastplate
	if what in ["knight", "lancer", "halberd"]:
		s.lathe([[0.53, 0.15, 0.108], [0.6, 0.082, 0.08], [0.64, 0.07, 0.072]], IRON, STEEL, 10, 0.0, TAU, 0)
		if what == "halberd" and outfit % 2 == 0:
			s.lathe([[0.11, 0.158, 0.125], [0.3, 0.196, 0.158, 0.01], [0.44, 0.215, 0.158, 0.006], [0.54, 0.19, 0.12]], DULL, STEEL, 10, -1.5, 1.5, 0)
			s.lathe([[0.11, 0.158, 0.125], [0.3, 0.19, 0.147], [0.54, 0.19, 0.12]], DULL, STEEL, 8, PI - 1.3, PI + 1.3, 0)
	else:
		s.lathe([[0.565, 0.095, 0.082], [0.63, 0.064, 0.064]], col.darkened(0.2), m, 10, 0.0, TAU, 0)
	# cloak
	if what in ["knight", "lancer"] or (what == "horse" and outfit % 2 == 0) or (what == "sword" and outfit == 2):
		var cape: Color = team_col.darkened(0.2) if what != "sword" else EARTH[2]
		var low := -0.42 if what not in ["horse", "lancer"] else -0.14
		s.lathe([[low, 0.29, 0.1, -0.17], [0.05, 0.24, 0.09, -0.11], [0.35, 0.22, 0.11, -0.055], [0.55, 0.21, 0.12, -0.012], [0.6, 0.11, 0.09]], cape, CLOTH, 8, PI - 1.45, PI + 1.45, 0, 0.18)
		s.block(Vector3(-0.1, 0.555, 0.105), Vector3(0.04, 0.04, 0.02), Color(0.66, 0.53, 0.24), STEEL)
	s.mud(-0.45, -0.1, 0.55)
	if what == "archer":
		# quiver across the back with fletchings showing
		var foot := Vector3(-0.13, -0.05, -0.19)
		var mouth := Vector3(0.14, 0.48, -0.2)
		s.tube([[foot, 0.04, 0.04], [mouth, 0.06, 0.06]], LEATHER, HIDE, 8)
		for i in 5:
			var o := Vector3((i - 2) * 0.018, 0, (i % 2) * 0.025 - 0.012)
			var tip := mouth + o + Vector3(0.07, 0.14, 0)
			s.tube([[mouth + o, 0.005, 0.005], [tip, 0.005, 0.005]], WOOD, CLOTH, 4)
			s.tube([[tip - Vector3(0.03, 0.06, 0), 0.02, 0.005], [tip, 0.008, 0.004]], Color(0.85, 0.82, 0.74), CLOTH, 4)
	elif what == "crossbow":
		# compact bolt case on the right hip, clear of the skirt
		s.tube([[Vector3(-0.21, -0.05, -0.05), 0.038, 0.034], [Vector3(-0.23, 0.18, -0.07), 0.05, 0.038]], LEATHER, HIDE, 7)
		for i in 4:
			var o := Vector3(-0.23 + (i % 2) * 0.022, 0.18, -0.07 + (i / 2 - 0.5) * 0.026)
			s.tube([[o, 0.006, 0.006], [o + Vector3(-0.01, 0.11, -0.02), 0.006, 0.006]], WOOD, CLOTH, 4)
			s.tube([[o + Vector3(-0.006, 0.065, -0.01), 0.016, 0.004], [o + Vector3(-0.01, 0.11, -0.02), 0.007, 0.004]], Color(0.85, 0.82, 0.74), CLOTH, 4)
		# optional tall rectangular pavise carried on the back
		if outfit < 4:
			_pavise_back(s, team_col, dev, outfit)
	elif what == "javelin":
		# leather bundle and 3 spare javelins fanned across the back above the shoulder
		s.tube([[Vector3(-0.15, -0.04, -0.17), 0.045, 0.038], [Vector3(0.11, 0.37, -0.19), 0.058, 0.048]], LEATHER, HIDE, 7)
		for side_x in [-1.0, 1.0]:
			s.tube([[Vector3(side_x * 0.16, 0.51, 0.06), 0.016, 0.012], [Vector3(side_x * 0.12, 0.44, -0.16), 0.016, 0.012]], LEATHER.darkened(0.2), HIDE, 5)
		for i in 3:
			var spread := (i - 1) * 0.095
			var base := Vector3(-0.2 + spread * 0.35, -0.18 - i * 0.02, -0.19 - (i % 2) * 0.018)
			var tip := Vector3(0.28 + spread, 1.06 + (1 - absf(i - 1)) * 0.09, -0.24 - (i % 2) * 0.018)
			var dir := (tip - base).normalized()
			s.tube([[base, 0.01, 0.01], [tip - dir * 0.16, 0.01, 0.01]], WOOD, HIDE, 5)
			s.tube([[tip - dir * 0.16, 0.013, 0.013], [tip - dir * 0.11, 0.028, 0.008], [tip, 0.002, 0.002]], Color(0.75, 0.78, 0.82), STEEL, 4)
	elif what == "standard":
		_banner_back(s, team_col, dev)

static func _axe_torso(s: Sculpt, r: RandomNumberGenerator, team_col: Color, dev: Color, outfit: int) -> void:
	var bare_chest := outfit % 2 == 0
	var skin: Color = SKINS[r.randi() % 4]
	var fur: Color = EARTH[(outfit + 2) % EARTH.size()].lerp(Color(0.24, 0.18, 0.13), 0.45)
	var trunk := [[-0.09, 0.145, 0.102], [0.04, 0.16, 0.115], [0.13, 0.14, 0.106], [0.3, 0.182, 0.138, 0.01], [0.44, 0.215, 0.146, 0.008], [0.53, 0.205, 0.118], [0.59, 0.112, 0.08], [0.615, 0.064, 0.062]]
	if bare_chest:
		s.lathe(trunk, skin, SKIN, 12, 0.0, TAU, 3)
		# shaggy fur pelt draped across upper back and shoulders (open at chest)
		s.lathe([[0.18, 0.215, 0.16, -0.028], [0.36, 0.232, 0.172, -0.022], [0.50, 0.242, 0.168, -0.012], [0.58, 0.175, 0.125]], fur, CLOTH, 12, 0.95, TAU - 0.95, 0, 0.28)
		s.lathe([[0.505, 0.222, 0.158], [0.57, 0.135, 0.105]], fur.darkened(0.08), CLOTH, 12, -1.15, -0.5, 0, 0.24)
		s.lathe([[0.505, 0.222, 0.158], [0.57, 0.135, 0.105]], fur.darkened(0.08), CLOTH, 12, 0.5, 1.15, 0, 0.24)
		# diagonal leather baldric across the bare chest
		for i in 5:
			var t0 := i / 5.0
			var t1 := (i + 1) / 5.0
			var a := Vector3(0.15 - t0 * 0.28, 0.54 - t0 * 0.44, 0.152 if t0 < 0.6 else 0.132)
			var b := Vector3(0.15 - t1 * 0.28, 0.54 - t1 * 0.44, 0.152 if t1 < 0.6 else 0.132)
			s.flat([a + Vector3(0.032, 0.015, 0.006), a - Vector3(0.032, 0.015, -0.006), b - Vector3(0.032, 0.015, -0.006), b + Vector3(0.032, 0.015, 0.006)], Vector3(0, 0, 1), LEATHER.darkened(0.15), HIDE)
			s.flat([a + Vector3(0.032, 0.015, -0.295), a - Vector3(0.032, 0.015, -0.285), b - Vector3(0.032, 0.015, -0.285), b + Vector3(0.032, 0.015, -0.295)], Vector3(0, 0, -1), LEATHER.darkened(0.2), HIDE)
	else:
		# shaggy wolf/bear fur jerkin
		s.lathe(trunk, fur, CLOTH, 12, 0.0, TAU, 3, 0.26)
		s.lathe([[0.48, 0.232, 0.162], [0.56, 0.145, 0.11]], fur.darkened(0.18), CLOTH, 12, 0.0, TAU, 0, 0.26)
		s.lathe([[0.565, 0.095, 0.082], [0.63, 0.064, 0.064]], skin, SKIN, 10, 0.0, TAU, 0)
	# team-coloured wool kilt with jagged fur over-skirt so army allegiance reads at 25m
	s.lathe([[-0.34, 0.22, 0.172], [-0.15, 0.19, 0.145], [0.05, 0.172, 0.128]], team_col, CLOTH, 12, 0.0, TAU, 0, 0.16)
	s.lathe([[-0.36, 0.224, 0.176], [-0.28, 0.214, 0.168]], dev, CLOTH, 12, 0.0, TAU, 0)
	s.lathe([[-0.18, 0.21, 0.16], [-0.02, 0.188, 0.144], [0.07, 0.178, 0.136]], fur.darkened(0.12), CLOTH, 10, 0.0, TAU, 0, 0.28)
	# broad studded belt
	s.lathe([[0.05, 0.188, 0.145], [0.125, 0.178, 0.138]], LEATHER.darkened(0.2), HIDE, 12, 0.0, TAU, 0)
	s.block(Vector3(0.0, 0.088, 0.145), Vector3(0.075, 0.06, 0.022), Color(0.66, 0.53, 0.24), STEEL)
	s.mud(-0.36, -0.06, 0.55)

static func _pavise_back(s: Sculpt, team_col: Color, dev: Color, outfit: int) -> void:
	var rows := [[0.62, 0.26], [0.4, 0.265], [0.15, 0.26], [-0.1, 0.255], [-0.32, 0.24]]
	var cols := 6
	var back_at := func(row: Array, j: int, thick: float) -> Vector3:
		var u := (j / float(cols)) * 2.0 - 1.0
		var arch := 0.055 * (1.0 - u * u)
		return Vector3(u * row[1], row[0], -0.205 - arch - thick)
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in cols:
			var u := ((j + 0.5) / cols) * 2.0 - 1.0
			var t := i / float(rows.size() - 1)
			var two: bool = absf(u) < 0.24 if outfit % 2 == 0 else (absf(u) < 0.2 or absf(t - 0.35) < 0.16)
			var p0: Vector3 = back_at.call(a, j, 0.03)
			var p1: Vector3 = back_at.call(a, j + 1, 0.03)
			var p2: Vector3 = back_at.call(b, j + 1, 0.03)
			var p3: Vector3 = back_at.call(b, j, 0.03)
			s.flat([p0, p1, p2, p3], Vector3(u * 0.25, 0, -1).normalized(), dev if two else team_col, CLOTH)
			s.flat([back_at.call(a, j, 0.0), back_at.call(b, j, 0.0), back_at.call(b, j + 1, 0.0), back_at.call(a, j + 1, 0.0)], Vector3(0, 0, 1), wood_back(j), HIDE)
		for edge in [0, cols]:
			var sx := -1.0 if edge == 0 else 1.0
			s.flat([back_at.call(a, edge, 0.0), back_at.call(b, edge, 0.0), back_at.call(b, edge, 0.034), back_at.call(a, edge, 0.034)], Vector3(sx, 0, 0), DULL, STEEL)
	for end in [rows[0], rows[rows.size() - 1]]:
		var sy := 1.0 if end == rows[0] else -1.0
		for j in cols:
			s.flat([back_at.call(end, j, 0.0), back_at.call(end, j + 1, 0.0), back_at.call(end, j + 1, 0.034), back_at.call(end, j, 0.034)], Vector3(0, sy, 0), DULL, STEEL)
	# shoulder straps holding the pavise
	for sx in [-1.0, 1.0]:
		s.tube([[Vector3(0.14 * sx, 0.54, 0.08), 0.015, 0.01], [Vector3(0.17 * sx, 0.45, -0.2), 0.015, 0.01]], LEATHER.darkened(0.15), HIDE, 4)

static func _banner_back(s: Sculpt, team_col: Color, dev: Color) -> void:
	# brass back-socket and harness straps
	for sx in [-1.0, 1.0]:
		s.tube([[Vector3(0.13 * sx, 0.54, 0.08), 0.016, 0.012], [Vector3(0.05 * sx, 0.42, -0.17), 0.016, 0.012]], LEATHER.darkened(0.2), HIDE, 4)
		s.tube([[Vector3(0.16 * sx, 0.09, 0.02), 0.015, 0.012], [Vector3(0.04 * sx, 0.16, -0.17), 0.015, 0.012]], LEATHER.darkened(0.2), HIDE, 4)
	s.tube([[Vector3(0, 0.12, -0.18), 0.042, 0.042], [Vector3(0, 0.48, -0.18), 0.044, 0.044]], Color(0.68, 0.54, 0.22), STEEL, 8)
	# tall 3.0m wooden pole rising high above the crowd
	s.tube([[Vector3(0, -0.12, -0.18), 0.026, 0.026], [Vector3(0, 2.88, -0.18), 0.022, 0.022]], WOOD.darkened(0.1), HIDE, 7)
	# spear-point brass finial at the top
	s.tube([[Vector3(0, 2.84, -0.18), 0.032, 0.032], [Vector3(0, 2.94, -0.18), 0.048, 0.02], [Vector3(0, 3.16, -0.18), 0.003, 0.003]], Color(0.76, 0.60, 0.22), STEEL, 6)
	# short top collar ring attaching the waving banner
	s.tube([[Vector3(0, 2.7, -0.18), 0.032, 0.032], [Vector3(0, 2.76, -0.18), 0.032, 0.032]], Color(0.70, 0.55, 0.22), STEEL, 6)
	# waving double-sided swallowtail banner streaming back (-z) with S-wave in x
	var segs := 10
	var rows := 7
	var length := 1.28
	var top_y := 2.74
	var height := 0.84
	var cloth_pt := func(i: int, j: int, side_n: float) -> Array:
		var u := i / float(segs)
		var v := j / float(rows)
		# swallowtail notch cuts forward near the middle of the trailing edge
		var notch := 0.0
		if i == segs:
			notch = (1.0 - absf(v * 2.0 - 1.0)) * 0.28
		var z := -0.18 - u * length + notch
		var wave := sin(u * PI * 2.1) * (0.04 + u * 0.14)
		var sag := u * u * 0.07
		var y := top_y - v * height - sag
		var nx := 1.0
		var nz := cos(u * PI * 2.1) * 0.45
		var norm := Vector3(nx, 0.0, nz).normalized() * side_n
		return [Vector3(wave, y, z) + norm * 0.006, norm, u, v]
	for i in segs:
		for j in rows:
			# predominantly team-coloured field with a bold heraldic DEVICE cross & hoist edge
			var border := i == 0
			var cross := j == 3 or i == 4
			var col: Color = dev if (border or cross) else team_col
			for side_n in [-1.0, 1.0]:
				var q0: Array = cloth_pt.call(i, j, side_n)
				var q1: Array = cloth_pt.call(i + 1, j, side_n)
				var q2: Array = cloth_pt.call(i + 1, j + 1, side_n)
				var q3: Array = cloth_pt.call(i, j + 1, side_n)
				var base := s.v.size()
				for q in [q0, q1, q2, q3]:
					s.point(q[0], q[1], col, CLOTH)
				s.quad(base, base + 1, base + 2, base + 3)

# ---------------------------------------------------------------- head
static func _head(s: Sculpt, r: RandomNumberGenerator, team: int, what: String, lot: int, face: int) -> void:
	var skin: Color = SKINS[face]
	var hair: Color = pick(r, HAIR)
	var hats: Dictionary = {
		"knight": ["great", "great", "great", "bascinet", "bascinet", "sallet", "great", "sallet"],
		"halberd": ["sallet", "kettle", "bascinet", "sallet", "kettle", "nasal", "bascinet", "sallet"],
		"pike": ["kettle", "kettle", "kettle", "sallet", "nasal", "coif", "cap", "kettle"],
		"shield": ["nasal", "nasal", "kettle", "coif", "bascinet", "nasal", "kettle", "sallet"],
		"sword": ["nasal", "coif", "cap", "bare", "kettle", "hood", "nasal", "bascinet"],
		"archer": ["hood", "hood", "hood", "cap", "bare", "kettle", "hood", "cap"],
		"horse": ["nasal", "bascinet", "nasal", "sallet", "coif", "bascinet", "nasal", "kettle"],
		"crossbow": ["kettle", "kettle", "kettle", "kettle", "kettle", "kettle", "kettle", "kettle"],
		"javelin": ["bare", "headband", "bare", "cap", "headband", "bare", "headband", "hood"],
		"axe": ["wild", "wild", "wild", "wild", "wild", "wild", "wild", "wild"],
		"lancer": ["great", "great", "great", "great", "great", "great", "great", "great"],
		"levy": ["straw", "straw", "bare", "straw", "straw", "bare", "straw", "cap"],
		"standard": ["bascinet", "sallet", "nasal", "bascinet", "sallet", "bascinet", "nasal", "sallet"],
	}
	var hat: String = hats[what][lot]
	_face(s, r, hat, face, hair)
	var steel: Color = IRON if r.randf() < 0.6 else DULL.lerp(Color(0.3, 0.22, 0.16), r.randf() * 0.5)
	match hat:
		"nasal":
			s.lathe([[0.148, 0.097, 0.112], [0.2, 0.092, 0.107], [0.25, 0.062, 0.072], [0.285, 0.022, 0.026], [0.3, 0.005, 0.006]], steel, STEEL, 10)
			s.lathe([[0.146, 0.103, 0.118], [0.172, 0.102, 0.117]], steel.darkened(0.25), STEEL, 10, 0.0, TAU, 0)
			s.block(Vector3(0, 0.122, 0.115), Vector3(0.022, 0.085, 0.012), steel, STEEL)
			if r.randf() < 0.5:
				_aventail(s, 0.155)
		"kettle":
			s.lathe([[0.165, 0.098, 0.112], [0.215, 0.09, 0.103], [0.255, 0.058, 0.066], [0.272, 0.015, 0.018]], steel, STEEL, 12)
			s.lathe([[0.132, 0.178, 0.188], [0.172, 0.098, 0.112]], steel, STEEL, 12, 0.0, TAU, 0)
			s.lathe([[0.126, 0.176, 0.186], [0.166, 0.097, 0.111]], steel.darkened(0.45), STEEL, 12, 0.0, TAU, 0)
			s.lathe([[0.17, 0.1, 0.114], [0.188, 0.097, 0.111]], LEATHER, HIDE, 12, 0.0, TAU, 0)
		"bascinet":
			s.lathe([[0.155, 0.099, 0.114], [0.215, 0.092, 0.106, -0.006], [0.275, 0.056, 0.064, -0.016], [0.325, 0.006, 0.008, -0.03]], steel, STEEL, 10)
			s.lathe([[0.04, 0.094, 0.104, -0.008], [0.16, 0.102, 0.117]], steel, STEEL, 8, 1.25, TAU - 1.25, 0)
			_aventail(s, 0.155)
		"sallet":
			s.lathe([[0.155, 0.101, 0.116], [0.215, 0.095, 0.11], [0.258, 0.062, 0.075], [0.278, 0.012, 0.016]], steel, STEEL, 12)
			s.lathe([[0.07, 0.115, 0.15, -0.045], [0.12, 0.108, 0.128, -0.02], [0.16, 0.102, 0.117]], steel, STEEL, 10, 1.3, TAU - 1.3, 0)
			s.lathe([[0.15, 0.107, 0.122], [0.168, 0.106, 0.121]], steel.lightened(0.1), STEEL, 12, 0.0, TAU, 0)
			if r.randf() < 0.5:
				s.lathe([[-0.015, 0.07, 0.08, 0.02], [0.03, 0.088, 0.1, 0.018], [0.085, 0.095, 0.113, 0.006]], steel, STEEL, 8, -1.45, 1.45, 0)
		"great":
			var top := 0.27
			s.lathe([[-0.005, 0.108, 0.12], [0.12, 0.112, 0.126], [0.24, 0.11, 0.122], [top, 0.085, 0.095], [top + 0.012, 0.02, 0.022]], steel, STEEL, 12)
			s.lathe([[0.135, 0.115, 0.13], [0.153, 0.115, 0.13]], BLACK, HIDE, 10, -1.15, 1.15, 0)
			var gold := Color(0.70, 0.55, 0.20)
			s.block(Vector3(0, 0.145, 0.131), Vector3(0.018, 0.2, 0.006), gold, STEEL)
			s.block(Vector3(0, 0.168, 0.129), Vector3(0.12, 0.014, 0.008), gold, STEEL)
			for i in 6:
				s.block(Vector3((1 if i < 3 else -1) * (0.035 + (i % 3) * 0.018), 0.07 - (i % 2) * 0.02, 0.122 - (i % 3) * 0.009), Vector3(0.009, 0.014, 0.008), BLACK, HIDE)
			# crest or plume so he can be found from anywhere
			var crest := cloth_of(team, r).lightened(0.08)
			if lot % 2:
				s.tube([[Vector3(0, top, 0), 0.02, 0.02], [Vector3(0, top + 0.14, -0.02), 0.065, 0.07], [Vector3(0, top + 0.22, -0.11), 0.05, 0.06], [Vector3(0, top + 0.17, -0.23), 0.012, 0.02]], crest, CLOTH, 8, 0.0, TAU, 3, 0.15)
			else:
				s.cut([Vector2(0.09, top), Vector2(0.06, top + 0.09), Vector2(-0.05, top + 0.13), Vector2(-0.17, top + 0.07), Vector2(-0.11, top - 0.02)], 0.03, crest, CLOTH)
				s.lathe([[0.245, 0.113, 0.126], [0.262, 0.1, 0.112]], DEVICE[team], CLOTH, 12, 0.0, TAU, 0)
		"coif":
			_hood(s, RINGS, MAIL, 0.0)
		"hood":
			var col: Color = cloth_of(team, r) if r.randf() < 0.55 else EARTH[r.randi() % EARTH.size()]
			_hood(s, col, CLOTH, 0.012)
			s.tube([[Vector3(0, 0.2, -0.09), 0.05, 0.05], [Vector3(0, 0.12, -0.17), 0.028, 0.028], [Vector3(0, -0.02, -0.19), 0.012, 0.012]], col.darkened(0.1), CLOTH, 6)
		"cap":
			var col: Color = LINEN.darkened(r.randf() * 0.4) if what == "levy" else (cloth_of(team, r) if r.randf() < 0.5 else LINEN.darkened(r.randf() * 0.4))
			s.lathe([[0.165, 0.096, 0.111], [0.215, 0.093, 0.108, -0.006], [0.255, 0.065, 0.075, -0.02], [0.27, 0.015, 0.02, -0.035]], col, CLOTH, 10)
			s.lathe([[0.158, 0.101, 0.116], [0.183, 0.101, 0.116]], col.darkened(0.3), CLOTH, 10, 0.0, TAU, 0)
		"headband":
			s.lathe([[0.162, 0.093, 0.108], [0.195, 0.093, 0.108]], cloth_of(team, r), CLOTH, 10, 0.0, TAU, 0)
			s.tube([[Vector3(0, 0.175, -0.112), 0.016, 0.012], [Vector3(0.03, 0.06, -0.165), 0.014, 0.008]], cloth_of(team, r).darkened(0.1), CLOTH, 4)
		"straw":
			var straw := Color(0.76, 0.64, 0.34).darkened(r.randf() * 0.18)
			# wide rustic brim + conical woven crown, no team colour
			s.lathe([[0.155, 0.245, 0.255], [0.192, 0.104, 0.118]], straw, CLOTH, 12, 0.0, TAU, 0, 0.1)
			s.lathe([[0.148, 0.242, 0.252], [0.185, 0.102, 0.116]], straw.darkened(0.25), CLOTH, 12, 0.0, TAU, 0)
			s.lathe([[0.185, 0.104, 0.118], [0.245, 0.088, 0.098], [0.305, 0.038, 0.044], [0.325, 0.012, 0.014]], straw, CLOTH, 12, 0.0, TAU, 3, 0.12)
			s.lathe([[0.19, 0.106, 0.12], [0.214, 0.102, 0.116]], LEATHER.darkened(0.15), CLOTH, 12, 0.0, TAU, 0)
		"wild":
			# big wild shaggy hair fanned out and back + team headband
			s.lathe([[0.168, 0.096, 0.11], [0.198, 0.096, 0.11]], cloth_of(team, r), CLOTH, 10, 0.0, TAU, 0)
			for i in 7:
				var ang := -1.8 + i * 0.6
				var sx := sin(ang)
				var cz := -cos(ang)
				var root := Vector3(sx * 0.085, 0.215, cz * 0.095)
				var tip := Vector3(sx * 0.175, 0.16 + (i % 2) * 0.085, cz * 0.195 - 0.03)
				s.tube([[root, 0.042, 0.036], [root.lerp(tip, 0.55) + Vector3(0, 0.045, 0), 0.038, 0.03], [tip, 0.01, 0.01]], hair, CLOTH, 6)
			for i in 4:
				var sx := (i - 1.5) * 0.055
				s.tube([[Vector3(sx, 0.24, 0.01), 0.045, 0.04], [Vector3(sx * 1.45, 0.315 + (i % 2) * 0.03, -0.09), 0.03, 0.025], [Vector3(sx * 1.75, 0.255, -0.18), 0.01, 0.01]], hair.lightened(0.06), CLOTH, 5)
			for sx in [-1.0, 1.0]:
				s.tube([[Vector3(sx * 0.088, 0.15, -0.02), 0.038, 0.035], [Vector3(sx * 0.145, 0.04, -0.07), 0.04, 0.032], [Vector3(sx * 0.165, -0.05, -0.1), 0.014, 0.014]], hair.darkened(0.08), CLOTH, 6)

# neck, face, beard and hair; the hat goes over it
static func _face(s: Sculpt, r: RandomNumberGenerator, hat: String, face: int, hair: Color) -> void:
	var skin: Color = SKINS[face]
	s.lathe([[-0.07, 0.056, 0.06, -0.005], [0.03, 0.05, 0.055, 0.0], [0.08, 0.052, 0.055, 0.0]], skin.darkened(0.12), SKIN, 8, 0.0, TAU, 0)
	if hat != "great":
		s.lathe([[0.022, 0.028, 0.03, 0.052], [0.05, 0.064, 0.072, 0.018], [0.1, 0.082, 0.095, 0.006], [0.145, 0.087, 0.1], [0.195, 0.078, 0.092], [0.232, 0.045, 0.055], [0.243, 0.012, 0.015]], skin, SKIN, 10)
		s.tube([[Vector3(0, 0.138, 0.096), 0.009, 0.006], [Vector3(0, 0.095, 0.116), 0.015, 0.012], [Vector3(0, 0.082, 0.102), 0.011, 0.007]], skin.lightened(0.04), SKIN, 5)
		for side in [-1.0, 1.0]:
			s.block(Vector3(0.031 * side, 0.122, 0.0985), Vector3(0.016, 0.009, 0.008), BLACK, SKIN)
			s.block(Vector3(0.033 * side, 0.139, 0.097), Vector3(0.038, 0.008, 0.012), hair.darkened(0.2), CLOTH)
			s.tube([[Vector3(0.086 * side, 0.09, -0.005), 0.006, 0.012], [Vector3(0.094 * side, 0.135, -0.008), 0.01, 0.02]], skin.darkened(0.08), SKIN, 5)
		s.block(Vector3(0, 0.06, 0.092), Vector3(0.038, 0.009, 0.008), skin.darkened(0.4), SKIN)
		var beard := 0 if hat == "wild" and r.randf() < 0.75 else r.randi() % 4
		if beard == 0:
			s.lathe([[-0.015, 0.02, 0.02, 0.065], [0.03, 0.058, 0.06, 0.034], [0.052, 0.07, 0.078, 0.018], [0.09, 0.083, 0.096, 0.004]], hair, CLOTH, 8, -1.4, 1.4, 1, 0.12)
		elif beard == 1:
			s.lathe([[0.02, 0.035, 0.04, 0.052], [0.05, 0.068, 0.077, 0.018]], hair, CLOTH, 8, -1.3, 1.3, 0)
		if beard < 2:
			s.block(Vector3(0, 0.072, 0.099), Vector3(0.062, 0.014, 0.014), hair, CLOTH)
		# hair round the back and sides
		var long := 0.02 if r.randf() < 0.4 else 0.09
		s.lathe([[long, 0.085, 0.09, -0.012], [0.11, 0.092, 0.104, -0.004], [0.165, 0.093, 0.107], [0.2, 0.085, 0.099]], hair, CLOTH, 10, 1.45, TAU - 1.45, 0, 0.1)
		if hat in ["bare", "nasal", "kettle", "sallet", "headband", "wild", "straw"]:
			s.lathe([[0.19, 0.088, 0.103], [0.228, 0.066, 0.08], [0.252, 0.015, 0.02]], hair, CLOTH, 10, 0.0, TAU, 0, 0.08)

static func _aventail(s: Sculpt, top: float) -> void:
	s.lathe([[-0.075, 0.175, 0.135], [-0.01, 0.105, 0.1], [0.07, 0.09, 0.1, -0.004], [top, 0.097, 0.112]], RINGS, MAIL, 12, 0.95, TAU - 0.95, 0)
	s.lathe([[-0.085, 0.165, 0.133], [-0.02, 0.09, 0.093], [0.035, 0.055, 0.066, 0.03]], RINGS, MAIL, 8, -0.95, 0.95, 0)

# coif or cloth hood with its shoulder cape, open at the face
static func _hood(s: Sculpt, col: Color, m: Vector3, grow: float) -> void:
	s.lathe([[-0.01, 0.092 + grow, 0.095 + grow], [0.07, 0.097 + grow, 0.108 + grow, -0.004], [0.17, 0.101 + grow, 0.116 + grow], [0.195, 0.097 + grow, 0.113 + grow]], col, m, 10, 0.85, TAU - 0.85, 0)
	s.lathe([[0.176, 0.098 + grow, 0.114 + grow], [0.235, 0.075 + grow, 0.088 + grow, -0.004], [0.266, 0.018, 0.022, -0.012]], col, m, 12)
	s.lathe([[-0.11, 0.21 + grow, 0.155 + grow], [-0.07, 0.19 + grow, 0.14 + grow], [-0.01, 0.092 + grow, 0.095 + grow], [0.03, 0.078 + grow, 0.084 + grow, 0.005]], col.darkened(0.06), m, 12, 0.0, TAU, 0)

# ---------------------------------------------------------------- arms
static func _arm(s: Sculpt, r: RandomNumberGenerator, team: int, what: String, outfit: int, lot: int, face: int, side: float) -> void:
	var coat := _coat_of(team, what, outfit, r)
	var m: Vector3 = coat[0]
	var col: Color = coat[1]
	var quilt := 0.14 if coat[2] else 0.0
	var skin: Color = SKINS[face]
	var elbow := Vector3(side * 0.028, -0.29, -0.022)
	var wrist := Vector3(side * 0.004, -0.548, -0.002)
	var bare_upper := what == "axe"
	var ucol: Color = skin if bare_upper else col
	var um: Vector3 = SKIN if bare_upper else m
	var sh_in := -side * 0.044 if what in ["levy", "archer", "crossbow", "javelin"] else -side * 0.035
	var sh_r := 0.068 if what == "levy" else 0.075
	s.tube([[Vector3(sh_in, 0.044, 0), 0.032, 0.042], [Vector3(-side * 0.012, 0.015, 0), sh_r, sh_r + 0.007], [Vector3(side * 0.010, -0.07, 0), 0.066, 0.070], [Vector3(side * 0.022, -0.18, -0.012), 0.056, 0.06], [elbow, 0.048, 0.051]], ucol, um, 9, 0.0, TAU, 1, 0.0 if bare_upper else quilt)
	var bare: bool = bare_upper or what == "javelin" or (what not in ["knight", "lancer", "halberd", "standard"] and coat[2] and lot == 0)
	var fore: Color = skin if bare else col
	s.tube([[elbow, 0.049, 0.052], [elbow.lerp(wrist, 0.25), 0.052, 0.054], [elbow.lerp(wrist, 0.7), 0.038, 0.038], [wrist, 0.029, 0.031]], fore, SKIN if bare else m, 9, 0.0, TAU, 0, 0.0 if bare else quilt)
	if bare and not bare_upper:
		s.tube([[elbow + Vector3(0, 0.035, 0), 0.056, 0.058], [elbow - Vector3(0, 0.03, 0), 0.058, 0.06]], col.lightened(0.08), m, 9, 0.0, TAU, 0)
	# cuff, then a hand closed round the haft
	var glove := what in ["knight", "lancer", "halberd", "horse", "standard"] or (what not in ["axe", "levy"] and lot == 2)
	var heavy_hand := what in ["knight", "lancer"]
	var hand: Color = (IRON if heavy_hand else LEATHER.lightened(0.05)) if glove else skin
	var hm := STEEL if heavy_hand else (HIDE if glove else SKIN)
	if glove:
		s.tube([[Vector3(side * 0.008, -0.47, -0.004), 0.048, 0.05], [wrist, 0.034, 0.036]], hand.darkened(0.1), hm, 9, 0.0, TAU, 0)
	elif what == "axe" or not bare:
		s.tube([[wrist + Vector3(0, 0.058, 0), 0.039, 0.04], [wrist, 0.035, 0.036]], LEATHER, HIDE, 9, 0.0, TAU, 0)
	s.tube([[wrist, 0.028, 0.027], [Vector3(0, -0.585, 0.004), 0.04, 0.04], [Vector3(0, -0.625, 0.008), 0.041, 0.043], [Vector3(0, -0.655, 0.008), 0.025, 0.028]], hand, hm, 8)
	s.tube([[Vector3(-side * 0.028, -0.57, 0.012), 0.018, 0.018], [Vector3(-side * 0.038, -0.605, 0.042), 0.015, 0.015], [Vector3(-side * 0.02, -0.63, 0.05), 0.01, 0.01]], hand.darkened(0.06), hm, 5)
	# levy: simple coloured armband on the upper arm, no other team livery
	if what == "levy":
		var band: Color = TEAM[team].lerp(Color(0.35, 0.28, 0.22), 0.1)
		s.tube([[Vector3(side * 0.012, -0.065, 0), 0.077, 0.08], [Vector3(side * 0.02, -0.155, -0.008), 0.065, 0.069]], band, CLOTH, 9, 0.0, TAU, 0)
		return
	# shoulder cloth in army colour on some, steel on the heavy men
	if what in ["knight", "lancer"] or (what in ["halberd", "standard"] and outfit % 3 != 0) or (what in ["horse", "shield"] and outfit == 4):
		var steel := IRON if what in ["knight", "lancer"] else DULL
		s.tube([[Vector3(-side * 0.04, 0.085, 0), 0.02, 0.03], [Vector3(side * 0.008, 0.058, 0), 0.082, 0.095], [Vector3(side * 0.028, -0.005, 0), 0.097, 0.108], [Vector3(side * 0.035, -0.075, 0), 0.086, 0.092]], steel, STEEL, 10, 0.0, TAU, 1)
		s.tube([[Vector3(side * 0.033, -0.065, 0), 0.093, 0.099], [Vector3(side * 0.035, -0.13, -0.005), 0.076, 0.08]], steel.darkened(0.15), STEEL, 10, 0.0, TAU, 0)
		s.tube([[elbow + Vector3(0, 0.07, 0), 0.052, 0.054], [elbow + Vector3(side * 0.006, 0, -0.012), 0.072, 0.072], [elbow - Vector3(0, 0.07, -0.004), 0.05, 0.052]], steel.lightened(0.08), STEEL, 9, 0.0, TAU, 0)
		s.tube([[elbow.lerp(wrist, 0.3), 0.058, 0.06], [elbow.lerp(wrist, 0.88), 0.04, 0.041]], steel, STEEL, 9, 0.0, TAU, 0)
	elif outfit % 2 == 0 and what not in ["archer", "crossbow", "axe", "javelin"]:
		s.tube([[Vector3(-side * 0.02, 0.058, 0), 0.03, 0.045], [Vector3(side * 0.0, 0.026, 0), 0.085, 0.092], [Vector3(side * 0.014, -0.07, 0), 0.08, 0.083], [Vector3(side * 0.018, -0.13, -0.005), 0.07, 0.073]], cloth_of(team, r), CLOTH, 9, 0.0, TAU, 1)
	if what == "archer":
		if side > 0:
			# bracer and the bow in the left hand
			s.tube([[elbow.lerp(wrist, 0.35), 0.053, 0.055], [elbow.lerp(wrist, 0.92), 0.036, 0.037]], LEATHER, HIDE, 9, 0.0, TAU, 0)
			var bow: Color = Color(0.55, 0.35, 0.15).darkened(r.randf() * 0.3)
			var tips := []
			for end in [-1.0, 1.0]:
				var a := Vector3(0, -0.6, 0.012)
				var b: Vector3 = a + Vector3(0, -0.035, end * 0.38)
				var t: Vector3 = a + Vector3(0, 0.075, end * 0.74)
				s.tube([[a, 0.022, 0.022], [a.lerp(b, 0.55) + Vector3(0, -0.012, 0), 0.02, 0.018], [b, 0.015, 0.014], [t, 0.008, 0.008]], bow, HIDE, 5)
				tips.append(t)
			s.tube([[tips[0], 0.004, 0.004], [tips[1], 0.004, 0.004]], Color(0.80, 0.76, 0.66), CLOTH, 3)
		else:
			s.tube([[Vector3(0, -0.605, 0.02), 0.043, 0.02], [Vector3(0, -0.645, 0.02), 0.032, 0.015]], LEATHER, HIDE, 6)
	elif what == "crossbow":
		if side > 0:
			# crossbow held in left hand (kept below y=-0.29 so all of it stays on elbow_l)
			# when aiming (LX=-1.58), local -Y points forward (+Z), local +Z is up (+Y), local +-X is horizontal
			var stock := WOOD.darkened(0.22)
			s.block(Vector3(0, -0.71, 0.028), Vector3(0.038, 0.74, 0.056), stock, HIDE)
			s.block(Vector3(0, -0.44, 0.006), Vector3(0.034, 0.22, 0.042), stock.darkened(0.1), HIDE)
			# trigger lever underneath and nut/latch on top
			s.block(Vector3(0, -0.58, -0.02), Vector3(0.012, 0.16, 0.014), DULL, STEEL)
			s.block(Vector3(0, -0.62, 0.062), Vector3(0.026, 0.034, 0.018), IRON, STEEL)
			# wide horizontal steel prod (bow)
			var tips := []
			for end in [-1.0, 1.0]:
				var a := Vector3(0, -1.03, 0.038)
				var b := Vector3(end * 0.26, -0.995, 0.042)
				var t := Vector3(end * 0.46, -0.90, 0.05)
				s.tube([[a, 0.022, 0.026], [b, 0.018, 0.021], [t, 0.011, 0.012]], IRON, STEEL, 6)
				tips.append(t)
				# taut bowstring back to the latch
				s.tube([[t, 0.005, 0.005], [Vector3(0, -0.62, 0.056), 0.005, 0.005]], Color(0.84, 0.80, 0.70), CLOTH, 4)
			# iron binding collar at the prod mount
			s.block(Vector3(0, -1.03, 0.034), Vector3(0.068, 0.052, 0.072), DULL.darkened(0.2), STEEL)
			# iron foot stirrup at the front nose
			s.tube([[Vector3(-0.025, -1.08, 0.034), 0.01, 0.01], [Vector3(-0.078, -1.16, 0.034), 0.009, 0.009], [Vector3(0.0, -1.215, 0.034), 0.01, 0.01], [Vector3(0.078, -1.16, 0.034), 0.009, 0.009], [Vector3(0.025, -1.08, 0.034), 0.01, 0.01]], DULL, STEEL, 5)
			# loaded iron-tipped bolt resting on top of the stock
			s.tube([[Vector3(0, -0.64, 0.066), 0.006, 0.006], [Vector3(0, -1.09, 0.066), 0.006, 0.006]], WOOD.lightened(0.1), CLOTH, 4)
			s.tube([[Vector3(0, -1.07, 0.066), 0.014, 0.008], [Vector3(0, -1.15, 0.066), 0.002, 0.002]], Color(0.76, 0.80, 0.84), STEEL, 4)
		else:
			s.tube([[Vector3(0, -0.605, 0.02), 0.043, 0.02], [Vector3(0, -0.645, 0.02), 0.032, 0.015]], LEATHER, HIDE, 6)

# ---------------------------------------------------------------- arms of war (grip at the origin, pointing +z)
static func _weapon(s: Sculpt, r: RandomNumberGenerator, kind: String, riding: bool, lot: int, team := 0) -> void:
	var brass := Color(0.62, 0.50, 0.22)
	var fitting := brass if lot == 0 else DULL.darkened(0.2)
	var wood := WOOD.darkened(r.randf_range(0.0, 0.35))
	var haft := func(from: float, to: float, thick: float) -> void:
		s.tube([[Vector3(0, 0, from), thick, thick], [Vector3(0, 0, to), thick, thick]], wood, HIDE, 6)
	match kind:
		"blade", "longsword":
			var length := 1.0 if kind == "longsword" else (0.92 if riding else 0.72 + lot * 0.05)
			s.tube([[Vector3(0, 0, -0.07), 0.018, 0.018], [Vector3(0, 0, 0.075), 0.017, 0.017]], LEATHER.darkened(0.3), HIDE, 6)
			s.tube([[Vector3(0, 0, -0.125), 0.012, 0.012], [Vector3(0, 0, -0.095), 0.036, 0.024], [Vector3(0, 0, -0.065), 0.014, 0.012]], fitting, STEEL, 8)
			s.tube([[Vector3(-0.12, 0, 0.105), 0.012, 0.012], [Vector3(0, 0, 0.09), 0.02, 0.022], [Vector3(0.12, 0, 0.105), 0.012, 0.012]], fitting, STEEL, 6)
			s.tube([[Vector3(0, 0, 0.1), 0.032, 0.01], [Vector3(0, 0, length * 0.82), 0.026, 0.008], [Vector3(0, 0, length + 0.09), 0.002, 0.002]], Color(0.74, 0.77, 0.81), STEEL, 4)
		"axe":
			haft.call(-0.12, 0.68, 0.019)
			s.cut([Vector2(0.55, -0.015), Vector2(0.65, -0.015), Vector2(0.7, -0.17), Vector2(0.6, -0.14), Vector2(0.5, -0.17)], 0.018, IRON, STEEL)
			s.tube([[Vector3(0, 0, 0.55), 0.028, 0.028], [Vector3(0, 0, 0.66), 0.028, 0.028]], DULL.darkened(0.2), STEEL, 6)
			s.cut([Vector2(0.57, 0.02), Vector2(0.64, 0.02), Vector2(0.605, 0.085)], 0.018, DULL, STEEL)
		"dane_axe":
			# big two-handed bearded Dane axe with flared curved edge and deep neck cutout
			haft.call(-0.68, 1.48, 0.024)
			s.tube([[Vector3(0, 0, -0.08), 0.028, 0.028], [Vector3(0, 0, 0.12), 0.028, 0.028]], LEATHER.darkened(0.2), HIDE, 6)
			s.tube([[Vector3(0, 0, 1.24), 0.034, 0.034], [Vector3(0, 0, 1.50), 0.034, 0.034]], DULL.darkened(0.2), STEEL, 6)
			s.cut([Vector2(1.31, -0.02), Vector2(1.46, -0.02), Vector2(1.49, -0.14), Vector2(1.66, -0.25), Vector2(1.56, -0.36), Vector2(1.32, -0.38), Vector2(1.04, -0.32), Vector2(1.16, -0.21), Vector2(1.29, -0.14)], 0.022, IRON, STEEL)
			s.cut([Vector2(1.59, -0.22), Vector2(1.66, -0.25), Vector2(1.56, -0.36), Vector2(1.32, -0.38), Vector2(1.04, -0.32), Vector2(1.11, -0.27), Vector2(1.33, -0.33), Vector2(1.53, -0.31)], 0.024, Color(0.78, 0.81, 0.86), STEEL)
			s.cut([Vector2(1.34, 0.02), Vector2(1.44, 0.02), Vector2(1.39, 0.10)], 0.02, DULL, STEEL)
		"mace":
			haft.call(-0.1, 0.6, 0.019)
			s.tube([[Vector3(0, 0, 0.55), 0.025, 0.025], [Vector3(0, 0, 0.6), 0.055, 0.055], [Vector3(0, 0, 0.66), 0.045, 0.045], [Vector3(0, 0, 0.7), 0.012, 0.012]], DULL, STEEL, 8)
			for i in 6:
				var turn := Basis(Vector3(0, 0, 1), i * TAU / 6)
				s.block(turn * Vector3(0.06, 0, 0) + Vector3(0, 0, 0.61), Vector3(0.035, 0.012, 0.085), IRON, STEEL, turn)
		"pike":
			haft.call(-0.95, 2.62, 0.019)
			s.tube([[Vector3(0, 0, 2.52), 0.025, 0.025], [Vector3(0, 0, 2.66), 0.017, 0.017], [Vector3(0, 0, 2.75), 0.048, 0.012], [Vector3(0, 0, 2.95), 0.002, 0.002]], Color(0.70, 0.72, 0.76), STEEL, 4)
		"halberd":
			haft.call(-0.75, 1.68, 0.024)
			s.tube([[Vector3(0, 0, 1.2), 0.03, 0.03], [Vector3(0, 0, 1.7), 0.03, 0.03]], DULL.darkened(0.25), STEEL, 6)
			s.cut([Vector2(1.38, 0.02), Vector2(1.68, 0.02), Vector2(1.78, 0.23), Vector2(1.64, 0.18), Vector2(1.45, 0.19), Vector2(1.31, 0.25)], 0.018, IRON, STEEL)
			s.cut([Vector2(1.47, -0.02), Vector2(1.6, -0.02), Vector2(1.49, -0.17), Vector2(1.5, -0.07)], 0.018, IRON, STEEL)
			s.tube([[Vector3(0, 0, 1.68), 0.028, 0.02], [Vector3(0, 0, 2.02), 0.002, 0.002]], IRON, STEEL, 4)
		"javelin":
			# slender throwing spear balanced at grip
			haft.call(-0.62, 1.04, 0.012)
			s.tube([[Vector3(0, 0, -0.08), 0.016, 0.016], [Vector3(0, 0, 0.08), 0.016, 0.016]], LEATHER.darkened(0.2), HIDE, 6)
			s.tube([[Vector3(0, 0, 1.02), 0.015, 0.015], [Vector3(0, 0, 1.09), 0.032, 0.009], [Vector3(0, 0, 1.25), 0.002, 0.002]], Color(0.75, 0.78, 0.82), STEEL, 4)
		"lance":
			# long heavy couched lance (~3.7m total) with conical vamplate and waving team pennon
			s.tube([[Vector3(0, 0, -0.88), 0.036, 0.036], [Vector3(0, 0, -0.22), 0.044, 0.044], [Vector3(0, 0, 0.06), 0.024, 0.024]], wood, HIDE, 8)
			s.tube([[Vector3(0, 0, -0.92), 0.04, 0.04], [Vector3(0, 0, -0.82), 0.042, 0.042]], DULL, STEEL, 8)
			# conical steel vamplate hand guard
			s.tube([[Vector3(0, 0, 0.06), 0.135, 0.135], [Vector3(0, 0, 0.28), 0.036, 0.036]], IRON, STEEL, 10)
			s.tube([[Vector3(0, 0, 0.28), 0.034, 0.034], [Vector3(0, 0, 2.55), 0.019, 0.019]], wood.lightened(0.08), HIDE, 7)
			s.tube([[Vector3(0, 0, 2.52), 0.024, 0.024], [Vector3(0, 0, 2.66), 0.036, 0.014], [Vector3(0, 0, 2.86), 0.002, 0.002]], Color(0.78, 0.81, 0.85), STEEL, 5)
			# waving forked pennon in team colours hanging beneath the lance shaft
			var pcol: Color = TEAM[team].lerp(Color(0.35, 0.28, 0.22), 0.08)
			var pdev: Color = DEVICE[team]
			var segs := 6
			var rows := 3
			var pt := func(i: int, j: int, sn: float) -> Array:
				var u := i / float(segs)
				var v := j / float(rows)
				var z := 2.48 - u * 0.72 + (1.0 - absf(v * 2.0 - 1.0)) * (0.24 if i == segs else 0.0)
				var y := -0.02 - v * 0.34 * (1.0 - u * 0.25)
				var x := sin(u * PI * 2.0) * (0.02 + u * 0.06)
				var nrm := Vector3(sn, 0.0, cos(u * PI * 2.0) * 0.3 * sn).normalized()
				return [Vector3(x, y, z) + nrm * 0.005, nrm]
			for i in segs:
				for j in rows:
					var col_p := pdev if j == 1 else pcol
					for sn in [-1.0, 1.0]:
						var q0: Array = pt.call(i, j, sn)
						var q1: Array = pt.call(i + 1, j, sn)
						var q2: Array = pt.call(i + 1, j + 1, sn)
						var q3: Array = pt.call(i, j + 1, sn)
						var base := s.v.size()
						for q in [q0, q1, q2, q3]:
							s.point(q[0], q[1], col_p, CLOTH)
						s.quad(base, base + 1, base + 2, base + 3)
		"pitchfork":
			# long pole with 3 spread iron tines
			haft.call(-0.55, 1.28, 0.017)
			s.tube([[Vector3(0, 0, 1.24), 0.024, 0.024], [Vector3(0, 0, 1.32), 0.022, 0.022]], DULL, STEEL, 6)
			s.tube([[Vector3(-0.11, 0, 1.32), 0.011, 0.011], [Vector3(0.11, 0, 1.32), 0.011, 0.011]], DULL, STEEL, 5)
			for tx in [-0.105, 0.0, 0.105]:
				s.tube([[Vector3(tx, 0, 1.32), 0.01, 0.01], [Vector3(tx, 0.02, 1.54), 0.008, 0.008], [Vector3(tx, 0.03, 1.72), 0.002, 0.002]], IRON, STEEL, 4)
		"hayfork":
			# rustic wooden two-prong forked pole
			haft.call(-0.55, 1.26, 0.018)
			for side_x in [-1.0, 1.0]:
				s.tube([[Vector3(0, 0, 1.20), 0.016, 0.016], [Vector3(side_x * 0.10, 0.015, 1.44), 0.013, 0.013], [Vector3(side_x * 0.085, 0.04, 1.72), 0.005, 0.005]], wood.lightened(0.08), HIDE, 5)
		"flail":
			# agricultural threshing flail: long handle, iron links, swinging wooden beater
			haft.call(-0.25, 0.92, 0.019)
			s.tube([[Vector3(0, 0, 0.90), 0.024, 0.024], [Vector3(0, 0, 0.96), 0.022, 0.022]], DULL, STEEL, 6)
			s.tube([[Vector3(0, 0, 0.96), 0.01, 0.01], [Vector3(0, -0.1, 1.12), 0.01, 0.01]], DULL.darkened(0.1), STEEL, 5)
			var f0 := Vector3(0, -0.1, 1.12)
			var f1 := Vector3(0, -0.34, 1.48)
			s.tube([[f0, 0.028, 0.028], [f1, 0.036, 0.036]], wood.darkened(0.15), HIDE, 7)
			for t in [0.32, 0.68, 0.92]:
				var a_pt := f0.lerp(f1, t)
				var b_pt := f0.lerp(f1, t + 0.07)
				var rr := lerpf(0.032, 0.04, t)
				s.tube([[a_pt, rr, rr], [b_pt, rr + 0.001, rr + 0.001]], DULL, STEEL, 7, 0.0, TAU, 0)
		"cleaver":
			# heavy broad butcher's cleaver
			haft.call(-0.12, 0.16, 0.02)
			s.cut([Vector2(0.12, 0.02), Vector2(0.68, 0.02), Vector2(0.70, -0.13), Vector2(0.24, -0.125), Vector2(0.12, -0.04)], 0.016, DULL.lightened(0.1), STEEL)
			s.cut([Vector2(0.68, -0.095), Vector2(0.70, -0.13), Vector2(0.24, -0.125), Vector2(0.24, -0.095)], 0.018, Color(0.72, 0.74, 0.76), STEEL)

# ---------------------------------------------------------------- shields (face +z)
static func _shield(s: Sculpt, r: RandomNumberGenerator, team: int, shape: String, style: int) -> void:
	var field := cloth_of(team, r)
	var dev: Color = DEVICE[team]
	var rows := []                    # [y, half width]
	var high := 0.5
	var low := -0.5
	var curve := 0.07
	match shape:
		"tower":
			rows = [[0.5, 0.2], [0.47, 0.265], [0.4, 0.29], [0.22, 0.3], [0.05, 0.29], [-0.14, 0.255], [-0.32, 0.19], [-0.45, 0.115], [-0.54, 0.02]]
			low = -0.54
		"heater":
			rows = [[0.3, 0.22], [0.2, 0.235], [0.08, 0.23], [-0.04, 0.215], [-0.15, 0.18], [-0.25, 0.13], [-0.33, 0.07], [-0.38, 0.01]]
			high = 0.3
			low = -0.38
			curve = 0.055
		"round":
			for i in 11:
				var a := PI * i / 10.0
				rows.append([cos(a) * 0.3, maxf(sin(a) * 0.3, 0.02)])
			high = 0.3
			low = -0.3
			curve = 0.045
		"buckler":
			for i in 11:
				var a := PI * i / 10.0
				rows.append([cos(a) * 0.21, maxf(sin(a) * 0.21, 0.02)])
			high = 0.21
			low = -0.21
			curve = 0.035
	var cols := 8
	var spot := func(row: Array, j: int, back: float) -> Vector3:
		var x := (j / float(cols)) * 2.0 - 1.0
		return Vector3(x * row[1], row[0], -curve * x * x - back)
	var normal := func(row: Array, j: int) -> Vector3:
		var x := (j / float(cols)) * 2.0 - 1.0
		return Vector3(2.0 * curve * x / maxf(row[1], 0.05), 0, 1).normalized()
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for j in cols:
			var u := ((j + 0.5) / cols) * 2.0 - 1.0
			var t: float = 1.0 - ((a[0] + b[0]) * 0.5 - low) / (high - low)     # 0 top, 1 foot
			var two := false
			match style:
				0: two = absf(u) < 0.26
				1: two = absf(t - 0.42 - absf(u) * 0.28) < 0.11
				2: two = (u < 0.0) != (t < 0.45)
				3: two = absf(u) < 0.2 or absf(t - 0.33) < 0.09
				4: two = absf(u * 0.55 + 0.5 - t * 1.05) < 0.13
				5: two = t < 0.3
			var base := s.v.size()
			for q in [[a, j], [a, j + 1], [b, j + 1], [b, j]]:
				s.point(spot.call(q[0], q[1], 0.0), normal.call(q[0], q[1]), dev if two else field, CLOTH)
			s.quad(base, base + 1, base + 2, base + 3)
			base = s.v.size()
			for q in [[a, j], [a, j + 1], [b, j + 1], [b, j]]:
				s.point(spot.call(q[0], q[1], 0.03), -normal.call(q[0], q[1]), wood_back(j), HIDE)
			s.quad(base, base + 1, base + 2, base + 3)
		# iron rim down both sides
		for edge in [0, cols]:
			var out := Vector3(-1 if edge == 0 else 1, 0, 0)
			var lip := Vector3(0, 0, 0.008)
			s.flat([spot.call(a, edge, 0.035), spot.call(b, edge, 0.035), spot.call(b, edge, 0.0) + lip + out * 0.012, spot.call(a, edge, 0.0) + lip + out * 0.012], (out + Vector3(0, 0, -0.3)).normalized(), DULL, STEEL)
			var in_a: Vector3 = spot.call(a, 1 if edge == 0 else cols - 1, -0.006)
			var in_b: Vector3 = spot.call(b, 1 if edge == 0 else cols - 1, -0.006)
			s.flat([spot.call(a, edge, 0.0) + lip + out * 0.012, spot.call(b, edge, 0.0) + lip + out * 0.012, (spot.call(b, edge, -0.006) as Vector3).lerp(in_b, 0.25), (spot.call(a, edge, -0.006) as Vector3).lerp(in_a, 0.25)], Vector3(out.x * 0.3, 0, 1).normalized(), DULL, STEEL)
	for end in [rows[0], rows[rows.size() - 1]]:
		var up := 1.0 if end == rows[0] else -1.0
		for j in cols:
			s.flat([spot.call(end, j, 0.03), spot.call(end, j + 1, 0.03), spot.call(end, j + 1, -0.008), spot.call(end, j, -0.008)], Vector3(0, up, 0), DULL, STEEL)
	if shape in ["round", "buckler"] or (shape == "tower" and style in [1, 2, 4, 5]):
		var br := 0.068 if shape == "buckler" else 0.085
		s.tube([[Vector3(0, 0, 0.002), br, br], [Vector3(0, 0, 0.035), br * 0.76, br * 0.76], [Vector3(0, 0, 0.065), 0.018, 0.018]], IRON, STEEL, 10)

static func wood_back(j: int) -> Color:
	return WOOD.darkened(0.25 + 0.15 * (j % 2))

# ---------------------------------------------------------------- the horse
func _mount(team: int, heavy := false) -> void:
	var coat := randi() % COATS.size()
	var trim := 0 if heavy else randi() % 5
	var hk := ("hvyhorse%d%d%d" if heavy else "horse%d%d%d") % [team, coat, trim]
	piece(body, Vector3.ZERO, made(hk, _horse_body.bind(team, coat, trim, heavy)))
	var socks := randi() % 2
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			var fore: bool = end > 0
			var white: bool = socks == 1 and fore == (side > 0)
			var lk := "hleg%d%s%s" % [coat, fore, white]
			var make := _horse_leg.bind(coat, fore, white)
			var bend := Vector3(0, -0.53, 0.01) if fore else Vector3(0, -0.52, -0.12)
			var hip := piece(body, Vector3(0.18 * side, 1.08, 0.5 * end), half(lk, make, bend, false), false)
			hocks.append(piece(hip, bend, half(lk, make, bend, true), false))
			hooves.append(hip)

static func _horse_leg(s: Sculpt, _r: RandomNumberGenerator, coat: int, fore: bool, white: bool) -> void:
	var hide: Color = COATS[coat]
	var low: Color = Color(0.82, 0.78, 0.70) if white else hide.darkened(0.4)
	var path: Array
	if fore:
		path = [[0.17, 0.0, 0.065, 0.11, hide], [-0.02, 0.01, 0.095, 0.13, hide], [-0.22, 0.01, 0.072, 0.095, hide], [-0.45, 0.0, 0.045, 0.056, hide], [-0.53, 0.01, 0.058, 0.064, hide], [-0.62, 0.0, 0.036, 0.042, low], [-0.88, 0.0, 0.033, 0.042, low], [-0.95, 0.01, 0.048, 0.055, low], [-1.01, 0.035, 0.04, 0.046, low]]
	else:
		path = [[0.2, 0.04, 0.07, 0.13, hide], [0.02, 0.02, 0.115, 0.185, hide], [-0.2, 0.04, 0.09, 0.14, hide], [-0.4, -0.06, 0.05, 0.08, hide], [-0.52, -0.12, 0.05, 0.068, hide], [-0.62, -0.105, 0.036, 0.046, low], [-0.89, -0.055, 0.034, 0.042, low], [-0.95, -0.04, 0.048, 0.055, low], [-1.01, -0.005, 0.04, 0.046, low]]
	var rings := []
	for p in path:
		rings.append([Vector3(0, p[0], p[1]), p[2], p[3], p[4]])
	s.tube(rings, hide, HIDE, 9, 0.0, TAU, 1)
	var z := 0.045 if fore else 0.01
	s.tube([[Vector3(0, -0.985, z), 0.05, 0.056], [Vector3(0, -1.085, z + 0.025), 0.07, 0.083]], Color(0.6, 0.55, 0.45) if white else Color(0.11, 0.09, 0.08), HIDE, 9)
	s.mud(-1.09, -0.6, 0.7)

static func _horse_body(s: Sculpt, r: RandomNumberGenerator, team: int, coat: int, trim: int, heavy := false) -> void:
	var hide: Color = COATS[coat]
	var mane := hide.darkened(0.65) if coat != 2 else Color(0.80, 0.68, 0.45)
	var team_col := cloth_of(team, r)
	var dev: Color = DEVICE[team]
	# barrel: rump to chest, [height, along, half width, half height]
	var barrel := [[1.29, -0.82, 0.07, 0.1], [1.27, -0.73, 0.22, 0.235], [1.25, -0.52, 0.3, 0.29], [1.2, -0.24, 0.27, 0.265], [1.16, 0.06, 0.285, 0.29], [1.2, 0.34, 0.295, 0.315], [1.22, 0.58, 0.255, 0.295], [1.2, 0.73, 0.16, 0.2], [1.19, 0.8, 0.05, 0.07]]
	var rings := []
	for p in barrel:
		rings.append([Vector3(0, p[0], p[1]), p[2], p[3]])
	s.tube(rings, hide, HIDE, 14)
	# neck and head
	s.tube([[Vector3(0, 1.2, 0.46), 0.17, 0.24], [Vector3(0, 1.45, 0.66), 0.13, 0.22], [Vector3(0, 1.67, 0.8), 0.092, 0.16], [Vector3(0, 1.84, 0.9), 0.075, 0.12], [Vector3(0, 1.93, 0.93), 0.055, 0.08]], hide, HIDE, 11)
	s.tube([[Vector3(0, 1.93, 0.9), 0.06, 0.06], [Vector3(0, 1.88, 0.98), 0.1, 0.115], [Vector3(0, 1.77, 1.07), 0.092, 0.125], [Vector3(0, 1.66, 1.14), 0.064, 0.08], [Vector3(0, 1.56, 1.2), 0.056, 0.062], [Vector3(0, 1.5, 1.235), 0.052, 0.052], [Vector3(0, 1.47, 1.25), 0.025, 0.025]], hide, HIDE, 10)
	s.tube([[Vector3(0, 1.585, 1.183), 0.059, 0.066], [Vector3(0, 1.47, 1.25), 0.052, 0.052]], hide.darkened(0.45), HIDE, 10)
	if coat == 0 or coat == 4:
		s.tube([[Vector3(0, 1.89, 1.072), 0.006, 0.004], [Vector3(0, 1.8, 1.172), 0.022, 0.006], [Vector3(0, 1.66, 1.224), 0.01, 0.004]], Color(0.72, 0.67, 0.60), HIDE, 6)
	for side in [-1.0, 1.0]:
		s.tube([[Vector3(0.052 * side, 1.93, 0.92), 0.028, 0.022], [Vector3(0.072 * side, 2.01, 0.92), 0.022, 0.012], [Vector3(0.078 * side, 2.07, 0.93), 0.003, 0.003]], hide.darkened(0.2), HIDE, 6)
		s.block(Vector3(0.094 * side, 1.845, 1.035), Vector3(0.018, 0.028, 0.038), BLACK, SKIN)
		s.block(Vector3(0.042 * side, 1.515, 1.267), Vector3(0.018, 0.022, 0.014), BLACK, SKIN)
	s.cut([Vector2(0.96, 1.98), Vector2(0.84, 1.99), Vector2(0.69, 1.86), Vector2(0.54, 1.7), Vector2(0.36, 1.52), Vector2(0.44, 1.46), Vector2(0.62, 1.63), Vector2(0.75, 1.8), Vector2(0.88, 1.92)], 0.045, mane, CLOTH)
	s.tube([[Vector3(0, 1.965, 0.955), 0.04, 0.015], [Vector3(0, 1.9, 1.075), 0.025, 0.01], [Vector3(0.015, 1.83, 1.12), 0.004, 0.004]], mane, CLOTH, 6)
	s.tube([[Vector3(0, 1.4, -0.78), 0.045, 0.045], [Vector3(0, 1.34, -0.95), 0.085, 0.085], [Vector3(0, 1.03, -1.05), 0.095, 0.08], [Vector3(0, 0.72, -1.02), 0.06, 0.05], [Vector3(0, 0.55, -0.98), 0.008, 0.008]], mane, CLOTH, 9, 0.0, TAU, 1, 0.18)
	# tack
	var strap := func(from: Vector3, to: Vector3, w: float) -> void:
		s.tube([[from, w, w], [to, w, w]], LEATHER.darkened(0.25), HIDE, 4)
	for side in [-1.0, 1.0]:
		strap.call(Vector3(0.063 * side, 1.56, 1.21), Vector3(0.102 * side, 1.89, 0.98), 0.012)
		strap.call(Vector3(0.105 * side, 1.86, 0.98), Vector3(0.05 * side, 1.95, 0.9), 0.012)
		strap.call(Vector3(0.068 * side, 1.58, 1.2), Vector3(0.2 * side, 1.66, 0.55), 0.008)
		strap.call(Vector3(0.2 * side, 1.66, 0.55), Vector3(0.07 * side, 1.58, 0.2), 0.008)
		strap.call(Vector3(0.3 * side, 1.5, 0.02), Vector3(0.36 * side, 1.0, 0.33), 0.012)
		s.block(Vector3(0.37 * side, 0.97, 0.35), Vector3(0.07, 0.02, 0.1), DULL, STEEL)
	s.tube([[Vector3(0, 1.585, 1.185), 0.063, 0.069], [Vector3(0, 1.63, 1.158), 0.067, 0.077]], LEATHER.darkened(0.25), HIDE, 10, 0.0, TAU, 0)
	# cloths follow the barrel; angle PI is the spine
	var over := func(from: int, to: int, grow: float, arc: float, col: Color, stripe: float) -> void:
		var out := []
		for i in range(from, to + 1):
			var p: Array = barrel[i]
			out.append([Vector3(0, p[0], p[1]), p[2] + grow, p[3] + grow])
		s.tube(out, col, CLOTH, 12, PI - arc, PI + arc, 0, stripe)
	if trim < 2:
		# full caparison: covers him to the knees, open at the neck
		over.call(0, 7, 0.022, 2.0, team_col, 0.08)
		over.call(4, 5, 0.03, 2.0, dev, 0.0)
		for side in [-1.0, 1.0]:
			for i in range(1, 7):
				var a: Array = barrel[i]
				var b: Array = barrel[i + 1]
				var top_a := Vector3(side * (a[2] + 0.015), a[0] - (a[3] * 0.33), a[1])
				var top_b := Vector3(side * (b[2] + 0.015), b[0] - (b[3] * 0.33), b[1])
				var flare_a := Vector3(side * (a[2] + 0.085), 0.78 + (i % 2) * 0.04, a[1])
				var flare_b := Vector3(side * (b[2] + 0.085), 0.78 + ((i + 1) % 2) * 0.04, b[1])
				var col := team_col.darkened(0.12 if i % 2 else 0.0)
				s.flat([top_a, top_b, flare_b, flare_a], Vector3(side, 0.15, 0).normalized(), col, CLOTH)
				s.flat([top_a, top_b, flare_b, flare_a], Vector3(-side, 0, 0), col.darkened(0.4), CLOTH)
				s.flat([flare_a.lerp(top_a, 0.16) + Vector3(0.008 * side, 0, 0), flare_b.lerp(top_b, 0.16) + Vector3(0.008 * side, 0, 0), flare_b + Vector3(0.008 * side, 0, 0), flare_a + Vector3(0.008 * side, 0, 0)], Vector3(side, 0, 0), dev, CLOTH)
	else:
		over.call(2, 5, 0.018, 1.7 if trim < 4 else 1.25, team_col, 0.0)
		over.call(2, 3, 0.024, 1.75 if trim < 4 else 1.3, dev, 0.0)
		for side in [-1.0, 1.0]:
			strap.call(Vector3(0.27 * side, 1.27, 0.57), Vector3(0.0, 1.05, 0.82), 0.022)
			strap.call(Vector3(0.3 * side, 1.3, -0.55), Vector3(0.12 * side, 1.36, -0.82), 0.02)
	s.mud(0.75, 1.1, 0.5)
	# saddle with pommel and cantle
	s.tube([[Vector3(0, 1.45, -0.27), 0.12, 0.05], [Vector3(0, 1.5, -0.2), 0.17, 0.085], [Vector3(0, 1.47, 0.0), 0.17, 0.065], [Vector3(0, 1.49, 0.18), 0.14, 0.07], [Vector3(0, 1.5, 0.25), 0.05, 0.05]], LEATHER, HIDE, 10)
	s.tube([[Vector3(0, 1.54, -0.22), 0.13, 0.04], [Vector3(0, 1.68, -0.27), 0.09, 0.025]], LEATHER.darkened(0.3), HIDE, 8)
	s.tube([[Vector3(0, 1.52, 0.2), 0.07, 0.04], [Vector3(0, 1.66, 0.25), 0.03, 0.025]], LEATHER.darkened(0.3), HIDE, 8)
	if trim == 0 or heavy:
		# chanfron
		s.tube([[Vector3(0, 1.93, 0.975), 0.07, 0.035], [Vector3(0, 1.82, 1.125), 0.075, 0.035], [Vector3(0, 1.66, 1.205), 0.042, 0.022], [Vector3(0, 1.57, 1.245), 0.025, 0.015]], IRON, STEEL, 8)
		s.tube([[Vector3(0, 1.87, 1.1), 0.018, 0.018], [Vector3(0, 1.93, 1.22), 0.002, 0.002]], IRON.lightened(0.1), STEEL, 6)
	if heavy:
		# crinet neck armor, cheek plates, and steel peytral chest plate
		for i in 4:
			var y := 1.48 + i * 0.13
			var z := 0.56 + i * 0.115
			s.tube([[Vector3(0, y, z), 0.135 - i * 0.015, 0.21 - i * 0.025], [Vector3(0, y + 0.09, z + 0.06), 0.12 - i * 0.015, 0.18 - i * 0.02]], IRON, STEEL, 9, PI - 1.35, PI + 1.35, 0)
		s.tube([[Vector3(0, 1.06, 0.72), 0.23, 0.14], [Vector3(0, 1.22, 0.68), 0.275, 0.16], [Vector3(0, 1.36, 0.60), 0.24, 0.14]], IRON, STEEL, 10, -1.5, 1.5, 0)
		s.tube([[Vector3(0, 1.06, 0.73), 0.235, 0.145], [Vector3(0, 1.10, 0.73), 0.24, 0.148]], Color(0.70, 0.55, 0.22), STEEL, 10, -1.4, 1.4, 0)
		for side in [-1.0, 1.0]:
			s.block(Vector3(0.088 * side, 1.77, 1.05), Vector3(0.02, 0.12, 0.1), DULL, STEEL)
