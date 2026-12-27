class_name Scenery
extends Object
# How the land is drawn: grain on the ground, grass that follows the camera, sky,
# far mountains, trees and water. Looks only: World holds the rules (height, wood,
# water, solid) and nothing here is read by the battle. No picture files: every
# texture is baked from Godot's own noise when the field is made.

static var _made := {}      # shaders and baked noise, kept between battles

# colours in the code are written as they look on screen; linear renderers count in light
const LINEAR := """
vec3 to_light(vec3 c) {
	if (OUTPUT_IS_SRGB) {
		return c;
	}
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}
"""

static func grain() -> ImageTexture:
	if not _made.has("grain"):
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.018
		n.fractal_octaves = 5
		n.fractal_gain = 0.62
		var img := n.get_seamless_image(512, 512)
		img.generate_mipmaps()
		_made["grain"] = ImageTexture.create_from_image(img)
	return _made["grain"]

static func _material(what: String, code: String) -> ShaderMaterial:
	if not _made.has(what):
		var s := Shader.new()
		s.code = code.replace("//LINEAR", LINEAR)
		_made[what] = s
	var m := ShaderMaterial.new()
	m.shader = _made[what]
	return m

# ---------------------------------------------------------------- the ground
const GROUND := """
shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D wear : filter_linear, repeat_disable;   // where men have trodden
uniform vec2 wear_span = vec2(1.0);
uniform float road = 0.0;       // 1: a road, with ragged edges
varying vec3 at;
varying vec3 up;
//LINEAR
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
	COLOR.rgb = to_light(COLOR.rgb);
}
void fragment() {
	float big = texture(grain, at.xz * 0.011).r;
	float mid = texture(grain, at.zx * 0.057 + 0.37).r;
	vec2 near = at.xz * 0.41;
	float fine = texture(grain, near).r;
	if (road > 0.5 && COLOR.a < mid * 0.55 + fine * 0.45) {
		discard;
	}
	vec3 col = COLOR.rgb;
	float green = smoothstep(-0.02, 0.05, col.g - col.r) * (1.0 - road);
	// lusher and drier drifts, then clumps, then blades
	col = mix(col, col * vec3(1.28, 1.02, 0.66), smoothstep(0.45, 0.75, big) * green * 0.6);
	col *= 0.30 + 0.52 * mid + 0.66 * fine;
	// bare earth shows through here and there
	vec3 earth = vec3(0.115, 0.078, 0.045) * (0.45 + 1.1 * fine);
	col = mix(col, earth, smoothstep(0.60, 0.72, mid * 0.62 + (1.0 - big) * 0.42) * (0.65 - 0.4 * road));
	// and where they fought, mud
	vec2 w = at.zx / (wear_span * 2.0) + 0.5;
	float trod = texture(wear, w).r * step(max(abs(w.x - 0.5), abs(w.y - 0.5)), 0.499);
	float mud = smoothstep(0.30, 0.62, trod + (mid - 0.5) * 0.5 + (fine - 0.5) * 0.45) * smoothstep(0.03, 0.15, trod);
	col = mix(col, earth * vec3(0.72, 0.68, 0.66), mud * (0.88 - 0.45 * road));
	ALBEDO = col;
	vec2 step_by = vec2(0.012, 0.0);
	vec2 lean = vec2(texture(grain, near + step_by.xy).r - fine, texture(grain, near + step_by.yx).r - fine);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up - vec3(lean.x, 0.0, lean.y) * (2.6 + 2.2 * mud)), 0.0)).xyz);
	ROUGHNESS = mix(0.97, 0.62, mud * (1.0 - fine));
	SPECULAR = 0.18;
}
"""

static func ground_material(wear: Texture2D, span: Vector2, road := false) -> ShaderMaterial:
	var m := _material("ground", GROUND)
	m.set_shader_parameter("grain", grain())
	m.set_shader_parameter("wear", wear)
	m.set_shader_parameter("wear_span", Vector2(span.y, span.x))
	m.set_shader_parameter("road", 1.0 if road else 0.0)
	return m

# ---------------------------------------------------------------- built things: stone, plaster, thatch, timber
const BUILT := """
shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float rough = 0.95;
uniform float shine = 0.12;
varying vec3 at;
varying flat vec3 way;
//LINEAR
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = MODEL_NORMAL_MATRIX * NORMAL;
	COLOR.rgb = to_light(COLOR.rgb);
}
void fragment() {
	// floors and roofs from above, walls from the side they face
	vec2 flat_on = abs(way.y) > 0.6 ? at.xz : vec2(abs(way.x) > abs(way.z) ? at.z : at.x, at.y);
	float coarse = texture(grain, flat_on * 0.085).r;
	float fine = texture(grain, flat_on.yx * 0.52).r;
	vec3 col = COLOR.rgb * (0.55 + 0.40 * coarse + 0.52 * fine);
	// whatever is grey and stands upright is a wall: lay it in courses
	float most = max(col.r, max(col.g, col.b));
	float grey = (1.0 - smoothstep(0.34, 0.46, (most - min(col.r, min(col.g, col.b))) / most)) * (1.0 - smoothstep(0.32, 0.40, COLOR.g));
	float wall = grey * (1.0 - smoothstep(0.35, 0.6, abs(way.y)));
	if (wall > 0.01) {
		float along = abs(way.x) > abs(way.z) ? at.z : at.x;
		vec2 brick = vec2(along / 0.86, at.y / 0.40);
		brick.x += 0.5 * mod(floor(brick.y), 2.0) + 0.13 * sin(floor(brick.y) * 7.0);
		vec2 in_it = fract(brick);
		vec2 soft = fwidth(brick) + vec2(0.02, 0.045);
		vec2 gap = smoothstep(vec2(0.0), soft, in_it) * smoothstep(vec2(0.0), soft, 1.0 - in_it);
		float seen = 1.0 - smoothstep(0.12, 0.45, max(soft.x, soft.y));
		float stone = fract(sin(dot(floor(brick), vec2(12.99, 78.23))) * 43758.5453);
		col *= mix(1.0, (0.80 + 0.36 * stone) * mix(0.50, 1.0, gap.x * gap.y), wall * seen);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = shine;
}
"""

static func built_material(rough := 0.95, shine := 0.12, thin := false) -> ShaderMaterial:
	var m := _material("thin", BUILT.replace("diffuse_lambert;", "diffuse_lambert, cull_disabled;")) if thin else _material("built", BUILT)
	m.set_shader_parameter("grain", grain())
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("shine", shine)
	return m

# ---------------------------------------------------------------- grass
# One patch of tufts, moved under the camera by the graphics card: each tuft jumps to
# its nearest repeat, stands on the height map and takes the colour of the ground
# there. The battle's thread never touches it.
const GRASS := """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float height_span = 1.0;
uniform float height_cells = 2.0;
uniform sampler2D ground_col : source_color, filter_linear, repeat_disable;
uniform float col_span = 1.0;
uniform float col_cells = 2.0;
uniform sampler2D room : filter_linear, repeat_disable;     // where grass may grow
uniform float room_span = 1.0;
uniform sampler2D wear : filter_linear, repeat_disable;
uniform vec2 wear_span = vec2(1.0);
uniform float tile = 30.0;
uniform float inner = 0.0;      // leave this much round the middle to the finer patch
varying float high;

vec2 cell(vec2 p, float span, float cells) {
	return (p.yx / (2.0 * span) + 0.5) * ((cells - 1.0) / cells) + 0.5 / cells;
}
void vertex() {
	vec2 home = MODEL_MATRIX[3].xz;
	vec3 local = VERTEX - MODEL_MATRIX[3].xyz;
	vec2 ahead = -INV_VIEW_MATRIX[2].xz;
	vec2 mid = CAMERA_POSITION_WORLD.xz + ahead * tile * 0.40;
	vec2 p = home + tile * round((mid - home) / tile);
	float far = length(p - mid) / (tile * 0.5);
	float grown = 1.0 - smoothstep(0.72, 1.0, far);
	if (inner > 0.0) {
		vec2 fine_mid = CAMERA_POSITION_WORLD.xz + ahead * inner * 0.40;
		grown *= smoothstep(0.30, 0.48, length(p - fine_mid) / inner);
	}
	float may = texture(room, p.yx / (2.0 * room_span) + 0.5).r * step(max(abs(p.x), abs(p.y)), room_span);
	vec2 w = p.yx / (wear_span * 2.0) + 0.5;
	float trod = texture(wear, w).r * step(max(abs(w.x - 0.5), abs(w.y - 0.5)), 0.499);
	may *= 1.0 - smoothstep(0.08, 0.6, trod);
	grown *= smoothstep(INSTANCE_CUSTOM.x * 0.8, INSTANCE_CUSTOM.x * 0.8 + 0.2, may);
	high = UV.y;
	float gust = sin(TIME * 1.5 + p.x * 0.28 + p.y * 0.21) + 0.5 * sin(TIME * 2.7 + p.x * 0.9);
	local.xz += vec2(0.86, 0.51) * gust * 0.035 * high * high;
	local *= grown * mix(0.65, 1.0, may);
	VERTEX = vec3(p.x, texture(heights, cell(p, height_span, height_cells)).r - 0.03, p.y) + local;
	if (grown < 0.02) {
		VERTEX = vec3(0.0, -500.0, 0.0);
	}
	NORMAL = normalize(vec3(local.x * 0.5, 1.0, local.z * 0.5));
	vec3 col = texture(ground_col, cell(p, col_span, col_cells)).rgb;
	col = mix(col, vec3(0.085, 0.145, 0.030), 0.45);
	col *= mix(vec3(0.42, 0.46, 0.40), vec3(1.45, 1.42, 1.00), high) * (0.78 + 0.44 * INSTANCE_CUSTOM.y);
	COLOR.rgb = mix(col, col * vec3(1.35, 1.10, 0.75), INSTANCE_CUSTOM.z);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = COLOR.rgb * 0.25 * high;
}
"""

# blades: how many in a tuft; wide: how far they stand apart
static func _tuft(blades: int, wide: float, tall: float, thick: float, bent: bool) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = blades
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_color(Color.WHITE)
	for i in blades:
		var a := TAU * (i + r.randf() * 0.7) / blades
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a + r.randf() - 0.5), 0, cos(a)).normalized() * thick * 0.5
		var foot := out * wide * sqrt(r.randf())
		var h := tall * r.randf_range(0.6, 1.0)
		var tip := foot + out * h * r.randf_range(0.15, 0.6) + Vector3.UP * h
		if bent:
			var knee := foot.lerp(tip, 0.55) + Vector3.UP * h * 0.12
			for v: Array in [[foot - side, 0.0], [foot + side, 0.0], [knee - side * 0.7, 0.6], [foot + side, 0.0], [knee + side * 0.7, 0.6], [knee - side * 0.7, 0.6], [knee - side * 0.7, 0.6], [knee + side * 0.7, 0.6], [tip, 1.0]]:
				st.set_uv(Vector2(0, v[1]))
				st.add_vertex(v[0])
		else:
			for v: Array in [[foot - side, 0.0], [foot + side, 0.0], [tip, 1.0]]:
				st.set_uv(Vector2(0, v[1]))
				st.add_vertex(v[0])
	return st.commit()

static func grass(looks: Dictionary, tile: float, inner: float, count: int, mesh: ArrayMesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var r := RandomNumberGenerator.new()
	r.seed = count
	# in no order, so drawing fewer thins the whole patch
	for i in count:
		var s := r.randf_range(0.7, 1.25)
		var b := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.8, 1.2), s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(r.randf() * tile, 0, r.randf() * tile)))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), pow(r.randf(), 3.0), 0))
	var m := _material("grass", GRASS)
	for what: String in looks:
		m.set_shader_parameter(what, looks[what])
	m.set_shader_parameter("tile", tile)
	m.set_shader_parameter("inner", inner)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 100, 800))
	return node

static func near_tuft() -> ArrayMesh:
	return _tuft(7, 0.18, 0.27, 0.030, true)

# tall, thin and stiff, for the water's edge; white, so the instance colours it
static func reeds() -> ArrayMesh:
	return _tuft(8, 0.16, 1.0, 0.032, true)

static func far_tuft() -> ArrayMesh:
	return _tuft(6, 0.42, 0.32, 0.075, false)

# ---------------------------------------------------------------- sky
const SKY := """
shader_type sky;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 high : source_color = vec3(0.20, 0.39, 0.68);
uniform vec3 mid : source_color = vec3(0.50, 0.66, 0.84);
uniform vec3 low : source_color = vec3(0.80, 0.77, 0.71);
uniform vec3 under : source_color = vec3(0.36, 0.38, 0.32);
// The clouds stand still on purpose: a sky that moves is redrawn into the reflections every frame.
void sky() {
	float y = EYEDIR.y;
	vec3 col = mix(low, mid, smoothstep(0.0, 0.20, y));
	col = mix(col, high, smoothstep(0.12, 0.75, y));
	float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	col += LIGHT0_COLOR * (pow(sun, 7.0) * 0.16 + pow(sun, 90.0) * 0.35);
	if (y > 0.015) {
		vec2 p = EYEDIR.xz / (y + 0.16);
		float a = textureLod(grain, p * 0.085, 0.0).r;
		float b = textureLod(grain, p * 0.31 + 0.4, 0.0).r;
		float c = a * 0.72 + b * 0.28;
		float cloud = smoothstep(0.50, 0.70, c) * smoothstep(0.015, 0.14, y);
		// lit on the side towards the sun
		float lit = textureLod(grain, (p + LIGHT0_DIRECTION.xz * 0.35) * 0.085, 0.0).r;
		vec3 puff = mix(vec3(0.60, 0.62, 0.68), vec3(1.0, 0.955, 0.88), clamp(0.62 + (a - lit) * 3.2, 0.0, 1.0));
		col = mix(col, puff, cloud * 0.88);
	}
	col = mix(col, under, smoothstep(0.0, -0.12, y));
	COLOR = col;
	if (!AT_CUBEMAP_PASS) {     // the lamp already shines; twice would whiten every wet thing
		COLOR += LIGHT0_COLOR * smoothstep(0.9994, 0.9997, sun) * 4.0;
	}
}
"""

static func sky() -> Sky:
	var out := Sky.new()
	out.sky_material = _material("sky", SKY)
	out.sky_material.set_shader_parameter("grain", grain())
	out.process_mode = Sky.PROCESS_MODE_QUALITY
	out.radiance_size = Sky.RADIANCE_SIZE_128
	return out

# ---------------------------------------------------------------- mountains
const FAR := """
shader_type spatial;
render_mode fog_disabled, diffuse_lambert;
uniform vec3 haze : source_color = vec3(0.60, 0.69, 0.80);
uniform float from = 120.0;
uniform float to = 420.0;
varying float away;
//LINEAR
void vertex() {
	away = distance(CAMERA_POSITION_WORLD, VERTEX);
	COLOR.rgb = to_light(COLOR.rgb);
}
void fragment() {
	float h = clamp((away - from) / (to - from), 0.0, 1.0);
	h = 0.10 + 0.52 * h;
	ALBEDO = COLOR.rgb * (1.0 - h);
	EMISSION = haze * h * 0.85;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

# one crumpled ring of land climbing away from the field; inner: where it starts
static func mountains(inner: float, seed_: int) -> MeshInstance3D:
	var ridge := FastNoiseLite.new()
	ridge.seed = seed_
	ridge.frequency = 0.0062
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 3
	ridge.fractal_gain = 0.28
	var swell := FastNoiseLite.new()
	swell.seed = seed_ + 9
	swell.frequency = 0.0045
	const ROUND := 170
	const OUT := 24
	var pts: Array[PackedVector3Array] = []
	for j in OUT:
		var t := float(j) / (OUT - 1)
		var line := PackedVector3Array()
		for i in ROUND:
			# every other ring is turned half a step, or the slopes comb
			var a := TAU * (i + 0.5 * (j % 2)) / ROUND
			var rad := inner + 250.0 * t
			var x := cos(a) * rad
			var z := sin(a) * rad
			var rise := smoothstep(0.0, 0.75, t)
			var peak := clampf(ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
			var h := -7.0 + rise * (9.0 + 62.0 * pow(peak, 1.7) * (0.75 + 0.7 * swell.get_noise_2d(x, z)))
			line.append(Vector3(x, h, z))
		pts.append(line)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var woods := Color(0.17, 0.25, 0.15)
	var heath := Color(0.36, 0.36, 0.24)
	var rock := Color(0.40, 0.39, 0.40)
	var snow := Color(0.93, 0.94, 0.97)
	for j in OUT - 1:
		for i in ROUND:
			var k := (i + 1) % ROUND
			var quad := [pts[j][i], pts[j][k], pts[j + 1][i], pts[j + 1][k]]
			var tris := [[0, 2, 1], [1, 2, 3]] if j % 2 == 0 else [[0, 3, 1], [0, 2, 3]]
			for tri: Array in tris:
				var a: Vector3 = quad[tri[0]]
				var b: Vector3 = quad[tri[1]]
				var c: Vector3 = quad[tri[2]]
				var y := (a.y + b.y + c.y) / 3.0
				var flat_ := absf((b - a).cross(c - a).normalized().y)
				var tint := swell.get_noise_2d(a.x * 7.0, a.z * 7.0)
				var col := woods.lerp(heath, smoothstep(4.0, 18.0, y + tint * 12.0)).lerp(rock, smoothstep(16.0, 32.0, y + (1.0 - flat_) * 18.0 + tint * 8.0))
				if y + tint * 9.0 > 40.0 and flat_ > 0.42:
					col = snow
				st.set_color(col.lightened(maxf(tint, 0.0) * 0.12).darkened(maxf(-tint, 0.0) * 0.16))
				for v: Vector3 in [a, b, c]:
					st.add_vertex(v)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = _material("far", FAR)
	node.material_override.set_shader_parameter("from", inner - 40.0)
	node.material_override.set_shader_parameter("to", inner + 260.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# ---------------------------------------------------------------- trees and bushes
const LEAVES := """
shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert, cull_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 at;
//LINEAR
void vertex() {
	at = VERTEX;
	float up = max(VERTEX.y - MODEL_MATRIX[3].y, 0.0);
	float gust = sin(TIME * 1.1 + MODEL_MATRIX[3].x * 0.21 + MODEL_MATRIX[3].z * 0.17);
	VERTEX.xz += vec2(0.86, 0.51) * (gust * 0.010 * up + sin(TIME * 2.6 + at.x * 1.7 + at.y * 2.1) * 0.006 * up);
	COLOR.rgb = to_light(COLOR.rgb);
}
void fragment() {
	float leaf = texture(grain, vec2(at.x + at.z * 0.7, at.y + at.z * 0.4) * 0.36).r;
	ALBEDO = COLOR.rgb * (0.35 + 1.30 * leaf);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = COLOR.rgb * 0.18;
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}
"""

static func leaf_material() -> ShaderMaterial:
	var m := _material("leaves", LEAVES)
	m.set_shader_parameter("grain", grain())
	return m

# lumps of leaves, dark below and light on top, with sprigs sticking out so the edge is ragged
static func crown(lobes: Array, segments: int, rings: int, sprigs: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = lobes.size() * 31 + sprigs
	var ball := SphereMesh.new()
	ball.radial_segments = segments
	ball.rings = rings
	ball.radius = 1.0
	ball.height = 2.0
	var from := ball.get_mesh_arrays()
	var verts: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	var low := 1e9
	var top := -1e9
	for lobe: Array in lobes:
		low = minf(low, lobe[0].y - lobe[1].y)
		top = maxf(top, lobe[0].y + lobe[1].y)
	var shade := func(v: Vector3) -> Color:
		var t := clampf((v.y - low) / (top - low), 0.0, 1.0)
		return Color(1, 1, 1).darkened(0.52 * (1.0 - t) * (1.0 - t * 0.4))
	var lump := FastNoiseLite.new()
	lump.frequency = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lobe: Array in lobes:
		var mid: Vector3 = lobe[0]
		var size: Vector3 = lobe[1]
		for k in range(0, idx.size(), 3):
			var p: Array[Vector3] = []
			for n in 3:
				var v := verts[idx[k + n]]
				p.append(v * size * (1.0 + 0.55 * lump.get_noise_3dv(v * 1.6 + mid * 3.0)) + mid)
			var face := (p[2] - p[0]).cross(p[1] - p[0])
			if face.length_squared() < 1e-8:
				continue
			face = face.normalized()
			for v in p:
				# half the facet, half the round of the lump
				st.set_normal((face + ((v - mid) / size).normalized()).normalized())
				st.set_color(shade.call(v))
				st.add_vertex(v)
	for i in sprigs:
		var lobe: Array = lobes[r.randi() % lobes.size()]
		var out := Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 1), r.randf_range(-1, 1)).normalized()
		var at: Vector3 = lobe[0] + out * (lobe[1] as Vector3) * 0.98
		var side := out.cross(Vector3(r.randf_range(-1, 1), r.randf(), r.randf_range(-1, 1))).normalized() * r.randf_range(0.16, 0.30)
		var col: Color = shade.call(at)
		col = col.lightened(0.12) if r.randf() < 0.5 else col.darkened(0.18)
		for v: Vector3 in [at - side, at + side, at + out * r.randf_range(0.22, 0.42) + side * r.randf_range(-0.8, 0.8)]:
			st.set_normal((out + Vector3.UP * 0.4).normalized())
			st.set_color(col)
			st.add_vertex(v)
	return st.commit()

# skirts of drooping boughs, long and short by turns
static func pine(tiers: int, points: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = tiers
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tiers:
		var f := float(t) / tiers
		var foot := lerpf(1.15, 5.0, f)
		var wide := lerpf(1.78, 0.46, pow(f, 0.85))
		var peak := Vector3(0, foot + lerpf(1.75, 1.05, f), 0)
		var turn := r.randf() * TAU
		var rim: Array[Vector3] = []
		for i in points * 2:
			var a := turn + PI * i / points
			var out := wide * (r.randf_range(0.9, 1.08) if i % 2 == 0 else r.randf_range(0.60, 0.72))
			rim.append(Vector3(cos(a) * out, foot + (0.0 if i % 2 == 0 else 0.24) + r.randf_range(-0.05, 0.05), sin(a) * out))
		for i in rim.size():
			var a := rim[i]
			var b := rim[(i + 1) % rim.size()]
			var face := (peak - a).cross(b - a).normalized()
			if face.y < 0.0:
				face = -face
			for v: Vector3 in [a, b, peak]:
				var out := Vector3(v.x, 0.35, v.z).normalized()
				st.set_normal((face + out).normalized())
				# the inside of the tree is dark, the tips catch the light
				st.set_color(Color(0.50, 0.52, 0.55) if v == peak and t < tiers - 1 else Color(1, 1, 1).darkened(0.24 * (1.0 - f)))
				st.add_vertex(v)
	return st.commit()

# a stalk and five petals; the petals take the colour of the instance
static func flower() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for f: Array in [[Vector3(0, 0, 0), 0.24], [Vector3(0.13, 0, 0.06), 0.18], [Vector3(-0.06, 0, 0.13), 0.21]]:
		var foot: Vector3 = f[0]
		var head: Vector3 = foot + Vector3(foot.x * 0.4, f[1], foot.z * 0.4)
		st.set_color(Color(0.22, 0.34, 0.12))
		for v: Vector3 in [foot - Vector3(0.007, 0, 0), foot + Vector3(0.007, 0, 0), head]:
			st.add_vertex(v)
		for i in 5:
			var a := TAU * i / 5.0
			st.set_color(Color.WHITE)
			st.add_vertex(head + Vector3(cos(a - 0.5) * 0.042, 0.016, sin(a - 0.5) * 0.042))
			st.add_vertex(head + Vector3(cos(a + 0.5) * 0.042, 0.016, sin(a + 0.5) * 0.042))
			st.set_color(Color(0.62, 0.56, 0.38))
			st.add_vertex(head)
	return st.commit()

# ---------------------------------------------------------------- water
const WATER := """
shader_type spatial;
render_mode blend_mix, diffuse_lambert, specular_schlick_ggx, cull_back;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.26, 0.36, 0.28);
uniform vec3 deep : source_color = vec3(0.06, 0.17, 0.21);
uniform vec3 sky_tint : source_color = vec3(0.62, 0.74, 0.86);
uniform float ford_x = 16.8;
uniform float ford_hw = 0.0;        // 0: no ford
uniform float two_fords = 0.0;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float bank = abs(UV.y - 0.5) * 2.0;
	float fd = mix(abs(at.x - ford_x), min(abs(at.x + ford_x), abs(at.x - ford_x)), two_fords);
	float ford = ford_hw > 0.0 ? 1.0 - smoothstep(ford_hw - 1.5, ford_hw + 1.5, fd) : 0.0;
	// two sheets of ripples sliding downstream at different speeds
	vec2 a = at.xz * vec2(0.075, 0.16) + vec2(-TIME * 0.045, TIME * 0.006);
	vec2 b = at.xz * vec2(0.19, 0.31) + vec2(-TIME * 0.085, -TIME * 0.012);
	float ha = texture(grain, a).r;
	float hb = texture(grain, b).r;
	vec2 slope = vec2(texture(grain, a + vec2(0.01, 0.0)).r - ha + texture(grain, b + vec2(0.01, 0.0)).r - hb,
		texture(grain, a + vec2(0.0, 0.01)).r - ha + texture(grain, b + vec2(0.0, 0.01)).r - hb);
	vec3 up = normalize(vec3(-slope.x * (0.9 + 1.0 * ford), 1.0, -slope.y * (0.9 + 1.0 * ford)));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float depth = (1.0 - smoothstep(0.35, 0.95, bank)) * (1.0 - 0.75 * ford);
	vec3 col = mix(shallow, deep, depth) * (0.8 + 0.4 * ha);
	float foam = smoothstep(0.66, 0.82, hb * 0.7 + ha * 0.3 + 0.16 * smoothstep(0.62, 0.92, bank) + 0.10 * ford);
	col = mix(col, vec3(0.80, 0.83, 0.80), foam * (0.10 + 0.40 * max(ford, smoothstep(0.6, 0.9, bank))));
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(col, sky_tint, glance * 0.55);
	ROUGHNESS = 0.08 + foam * 0.4;
	SPECULAR = 0.6;
	ALPHA = smoothstep(1.0, 0.80, bank) * mix(0.62, 0.93, depth);
}
"""

static func water_material() -> ShaderMaterial:
	var m := _material("water", WATER)
	m.set_shader_parameter("grain", grain())
	return m
