class_name World
extends Node3D
# The country: golden afternoon sky, layered terrain, dirt road, winding stream
# with timber-and-stone bridge, farmstead, ruin watchtower, hedges, walls,
# wildflowers, batched woods, and aerial-perspective mountains.

const HALF := 30.0          # half width of the fighting ground
const STREAM_Y := -0.45
const STREAM_HALF_W := 3.6
const FARM_POS := Vector2(-39.0, 10.0)
const BARN_POS := Vector2(18.5, 51.0)
const RUIN_POS := Vector2(37.5, 31.5)

static var hills: FastNoiseLite
static var copse: FastNoiseLite

static func _ensure_noise() -> void:
	if hills == null:
		hills = FastNoiseLite.new()
		hills.seed = 42
		hills.frequency = 0.017
		hills.fractal_octaves = 3
	if copse == null:
		copse = FastNoiseLite.new()
		copse.seed = 137
		copse.frequency = 0.036

static func road_x(z: float) -> float:
	return -7.0 + sin(z * 0.055) * 9.0

# winding stream safely outside the fighting ground (always z >= 34.3)
static func stream_z(x: float) -> float:
	return 42.0 + sin(x * 0.042 + 0.45) * 4.2 + clampf(x * 0.055, -3.5, 4.5)

static func _bridge_center() -> Vector2:
	var x := -1.0
	for _i in 4:
		x = road_x(stream_z(x))
	return Vector2(x, stream_z(x))

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

# gentle under the armies, bigger further out; carved trough for the stream
static func ground(x: float, z: float) -> float:
	_ensure_noise()
	var dist := Vector2(x * 0.82, z).length()
	var far := clampf((dist - 25.0) / 52.0, 0.0, 1.0)
	var h := hills.get_noise_2d(x, z) * (1.8 + far * 9.5)
	# subtle broad knolls under the farmstead and ruin silhouettes
	var farm_d := Vector2(x - FARM_POS.x, z - FARM_POS.y).length()
	h += (1.0 - _smoothstep(5.0, 17.0, farm_d)) * 1.35
	var ruin_d := Vector2(x - RUIN_POS.x, z - RUIN_POS.y).length()
	h += (1.0 - _smoothstep(4.5, 16.0, ruin_d)) * 2.1
	# keep the fighting arena completely untouched by stream valley carving
	if z > 29.0:
		var sd := absf(z - stream_z(x))
		var arena_fade := _smoothstep(29.0, 34.0, z)
		if sd < 12.5:
			var valley := (1.0 - _smoothstep(STREAM_HALF_W + 1.0, 12.5, sd)) * arena_fade
			h = lerpf(h, STREAM_Y + 0.55, valley * 0.88)
			if sd < STREAM_HALF_W + 1.8:
				var bed := 1.0 - _smoothstep(STREAM_HALF_W * 0.45, STREAM_HALF_W + 1.8, sd)
				h = lerpf(h, STREAM_Y - 0.85, bed)
	return h

func _ready() -> void:
	_build_world()

func _build_world() -> void:
	hills = FastNoiseLite.new()
	hills.seed = randi()
	hills.frequency = 0.017
	hills.fractal_octaves = 3
	copse = FastNoiseLite.new()
	copse.seed = randi()
	copse.frequency = 0.036

	_setup_environment()
	_land_and_fields()
	_build_road_ribbon()
	_build_stream()
	_build_bridge()
	_build_farmstead(FARM_POS)
	_build_hay_outpost(BARN_POS)
	_build_ruin(RUIN_POS)
	_build_boundaries()
	_build_foliage()
	_build_mountains()

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.18, 0.36, 0.68)
	sm.sky_horizon_color = Color(0.84, 0.72, 0.54)
	sm.sky_curve = 0.18
	sm.sun_angle_max = 18.0
	sm.sun_curve = 0.08
	sm.ground_horizon_color = Color(0.46, 0.44, 0.36)
	sm.ground_bottom_color = Color(0.20, 0.22, 0.16)
	sky.sky_material = sm

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.90)
	env.ambient_light_energy = 0.8
	env.ambient_light_sky_contribution = 0.85

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.02
	env.adjustment_saturation = 0.95

	env.ssao_enabled = false

	# depth fog keeps foreground soldiers crisp while giving distant ridges aerial perspective
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.68, 0.74, 0.82)
	env.fog_depth_begin = 42.0
	env.fog_depth_end = 240.0
	env.fog_depth_curve = 1.35
	env.fog_sky_affect = 0.18
	env.fog_sun_scatter = 0.22

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# warm golden afternoon 3/4 side-key (~28 deg elevation) for dramatic depth and shadows
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46.0, -125.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.70)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.directional_shadow_blend_splits = false
	add_child(sun)

var _perf_acc := 0.0
var _perf_frames := 0
var _perf_scale := 1.0

func _process(delta: float) -> void:
	# Adaptive FSR safety valve: stays at native 1.0 unless sustained FPS dips under 50.
	if delta <= 0.0 or delta > 0.25:
		return
	_perf_acc += delta
	_perf_frames += 1
	if _perf_acc < 1.5:
		return
	var fps := float(_perf_frames) / _perf_acc
	_perf_acc = 0.0
	_perf_frames = 0
	var next := _perf_scale
	if fps < 50.0:
		next = maxf(0.75, _perf_scale - 0.1)
	elif fps > 58.0:
		next = minf(1.0, _perf_scale + 0.05)
	if absf(next - _perf_scale) > 0.001:
		_perf_scale = next
		var vp := get_viewport()
		if vp != null:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if _perf_scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = _perf_scale

func _make_vcol_mat(roughness := 0.96, specular := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	m.metallic_specular = specular
	return m

func _land_and_fields() -> void:
	var patch := FastNoiseLite.new()
	patch.seed = randi()
	patch.noise_type = FastNoiseLite.TYPE_CELLULAR
	patch.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	patch.frequency = 0.032

	var macro := FastNoiseLite.new()
	macro.seed = randi()
	macro.frequency = 0.015

	var grain := FastNoiseLite.new()
	grain.seed = randi()
	grain.frequency = 0.22

	# painterly medieval palette: moss, clover, pasture, wheat, barley, turned loam
	var palette := [
		Color(0.14, 0.24, 0.08),
		Color(0.19, 0.31, 0.09),
		Color(0.27, 0.35, 0.11),
		Color(0.54, 0.43, 0.14),
		Color(0.42, 0.35, 0.12),
		Color(0.22, 0.16, 0.09),
	]
	var rock_col := Color(0.36, 0.35, 0.32)
	var rock_warm := Color(0.43, 0.39, 0.31)
	var heather_col := Color(0.24, 0.28, 0.14)
	var bank_grass := Color(0.14, 0.27, 0.10)
	var mud_col := Color(0.24, 0.19, 0.13)
	var bed_col := Color(0.20, 0.18, 0.14)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var cells := 130
	var size := 2.2
	var half_span := cells * size * 0.5
	# pre-sample height grid so we only call noise once per grid vertex
	var stride := cells + 1
	var heights := PackedFloat32Array()
	heights.resize(stride * stride)
	for i in stride:
		var x := i * size - half_span
		for j in stride:
			var z := j * size - half_span
			heights[i * stride + j] = ground(x, z)

	var _cell_color := func(cx: float, cz: float, ch: float, slope: float) -> Color:
		var pidx := clampi(int((patch.get_noise_2d(cx, cz) + 1.0) * 3.0), 0, 5)
		var c: Color = palette[pidx]
		if pidx == 3 or pidx == 5:
			var angle := float(pidx) * 0.8 + macro.get_noise_2d(cx * 0.3, cz * 0.3) * 0.5
			var furrow := sin((cx * cos(angle) + cz * sin(angle)) * 1.45)
			c = c.darkened(maxf(0.0, -furrow) * 0.14).lightened(maxf(0.0, furrow) * 0.06)
		var arena_d := maxf(absf(cx) / (HALF + 4.0), absf(cz) / 31.0)
		if arena_d < 1.0 and (pidx == 5 or pidx == 3):
			c = c.lerp(Color(0.22, 0.33, 0.10), 0.62)
		var g := grain.get_noise_2d(cx, cz)
		c = c.lightened(g * 0.05) if g > 0.0 else c.darkened(-g * 0.06)
		var rock_t := _smoothstep(0.26, 0.58, slope)
		var rc := rock_col.lerp(rock_warm, clampf(macro.get_noise_2d(cx, cz) * 0.5 + 0.5, 0.0, 1.0))
		c = c.lerp(rc, rock_t * 0.88)
		c = c.lerp(heather_col, _smoothstep(3.0, 8.5, ch) * 0.48)
		c = c.lerp(rock_col, _smoothstep(7.5, 11.5, ch) * 0.55)
		if cz > 29.0:
			var sd := absf(cz - stream_z(cx))
			if sd < 9.5:
				c = c.lerp(bank_grass, (1.0 - _smoothstep(STREAM_HALF_W + 1.0, 9.5, sd)) * 0.65)
			if sd < STREAM_HALF_W + 2.2:
				c = c.lerp(mud_col, (1.0 - _smoothstep(STREAM_HALF_W - 0.3, STREAM_HALF_W + 2.2, sd)) * 0.92)
			if sd < STREAM_HALF_W:
				c = c.lerp(bed_col, (1.0 - _smoothstep(0.0, STREAM_HALF_W, sd)) * 0.75)
		var rd := absf(cx - road_x(cz))
		if rd < 3.1:
			c = c.lerp(Color(0.23, 0.17, 0.10), (1.0 - _smoothstep(1.7, 3.1, rd)) * 0.6)
		return c

	var vcols: Array[Color] = []
	vcols.resize(stride * stride)
	for i in stride:
		var vx := i * size - half_span
		for j in stride:
			var vz := j * size - half_span
			var vh := heights[i * stride + j]
			var il := maxi(0, i - 1)
			var ir := mini(cells, i + 1)
			var jd := maxi(0, j - 1)
			var ju := mini(cells, j + 1)
			var sx := heights[ir * stride + j] - heights[il * stride + j]
			var sz := heights[i * stride + ju] - heights[i * stride + jd]
			var vslope := clampf(Vector2(sx, sz).length() / (size * 2.0), 0.0, 1.0)
			vcols[i * stride + j] = _cell_color.call(vx, vz, vh, vslope)

	for i in cells:
		var x0 := i * size - half_span
		var x1 := x0 + size
		for j in cells:
			var z0 := j * size - half_span
			var z1 := z0 + size
			var h00 := heights[i * stride + j]
			var h10 := heights[(i + 1) * stride + j]
			var h01 := heights[i * stride + j + 1]
			var h11 := heights[(i + 1) * stride + j + 1]
			var c00 := vcols[i * stride + j]
			var c10 := vcols[(i + 1) * stride + j]
			var c01 := vcols[i * stride + j + 1]
			var c11 := vcols[(i + 1) * stride + j + 1]

			st.set_color(c00); st.add_vertex(Vector3(x0, h00, z0))
			st.set_color(c10); st.add_vertex(Vector3(x1, h10, z0))
			st.set_color(c01); st.add_vertex(Vector3(x0, h01, z1))
			st.set_color(c10); st.add_vertex(Vector3(x1, h10, z0))
			st.set_color(c11); st.add_vertex(Vector3(x1, h11, z1))
			st.set_color(c01); st.add_vertex(Vector3(x0, h01, z1))

	st.generate_normals()
	var land := MeshInstance3D.new()
	land.mesh = st.commit()
	land.material_override = _make_vcol_mat(0.96, 0.14)
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)

# Dedicated smooth ribbon mesh for the dirt road with wheel ruts and dark mud edges
func _build_road_ribbon() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bc := _bridge_center()
	var segs := 180
	var z_min := -138.0
	var z_max := 138.0
	# cross-section offsets and colors: shoulder -> rut -> crown -> rut -> shoulder
	var offsets := [-2.35, -1.65, -0.82, 0.0, 0.82, 1.65, 2.35]
	var lifts := [-0.02, 0.05, 0.025, 0.06, 0.025, 0.05, -0.02]
	var cols := [
		Color(0.22, 0.16, 0.09),
		Color(0.36, 0.27, 0.16),
		Color(0.28, 0.20, 0.11),
		Color(0.45, 0.35, 0.21),
		Color(0.28, 0.20, 0.11),
		Color(0.36, 0.27, 0.16),
		Color(0.22, 0.16, 0.09),
	]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.18
	for s in segs:
		var za := lerpf(z_min, z_max, float(s) / segs)
		var zb := lerpf(z_min, z_max, float(s + 1) / segs)
		var zm := (za + zb) * 0.5
		# let the timber bridge deck take over across the water channel
		if absf(zm - bc.y) < 5.1:
			continue
		var xa := road_x(za)
		var xb := road_x(zb)
		var dir := Vector2(xb - xa, zb - za).normalized()
		var side := Vector2(dir.y, -dir.x)
		for k in offsets.size() - 1:
			var o0: float = offsets[k]
			var o1: float = offsets[k + 1]
			var l0: float = lifts[k]
			var l1: float = lifts[k + 1]
			var tint := noise.get_noise_2d(xa, za) * 0.07
			var c0: Color = cols[k].lightened(maxf(0.0, tint)).darkened(maxf(0.0, -tint))
			var c1: Color = cols[k + 1].lightened(maxf(0.0, tint)).darkened(maxf(0.0, -tint))
			var p00 := Vector2(xa, za) + side * o0
			var p10 := Vector2(xa, za) + side * o1
			var p01 := Vector2(xb, zb) + side * o0
			var p11 := Vector2(xb, zb) + side * o1
			var v00 := Vector3(p00.x, ground(p00.x, p00.y) + l0, p00.y)
			var v10 := Vector3(p10.x, ground(p10.x, p10.y) + l1, p10.y)
			var v01 := Vector3(p01.x, ground(p01.x, p01.y) + l0, p01.y)
			var v11 := Vector3(p11.x, ground(p11.x, p11.y) + l1, p11.y)
			st.set_color(c0)
			st.add_vertex(v00)
			st.set_color(c1)
			st.add_vertex(v10)
			st.set_color(c0)
			st.add_vertex(v01)
			st.set_color(c1)
			st.add_vertex(v10)
			st.set_color(c1)
			st.add_vertex(v11)
			st.set_color(c0)
			st.add_vertex(v01)
	st.generate_normals()
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	road.material_override = _make_vcol_mat(0.95, 0.08)
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)

# Winding translucent shimmering stream ribbon along z >= 34.3
func _build_stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 140
	var x_min := -142.0
	var x_max := 142.0
	var hw := STREAM_HALF_W + 1.15
	for i in segs:
		var xa := lerpf(x_min, x_max, float(i) / segs)
		var xb := lerpf(x_min, x_max, float(i + 1) / segs)
		var za := stream_z(xa)
		var zb := stream_z(xb)
		var u0 := float(i) / segs * 24.0
		var u1 := float(i + 1) / segs * 24.0
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(Vector3(xa, STREAM_Y, za - hw))
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(Vector3(xb, STREAM_Y, zb - hw))
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(Vector3(xa, STREAM_Y, za + hw))
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(Vector3(xb, STREAM_Y, zb - hw))
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(Vector3(xb, STREAM_Y, zb + hw))
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(Vector3(xa, STREAM_Y, za + hw))

	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, specular_schlick_ggx, cull_back;

uniform vec3 shallow_col : source_color = vec3(0.24, 0.44, 0.42);
uniform vec3 deep_col : source_color = vec3(0.08, 0.22, 0.30);
uniform vec3 sky_tint : source_color = vec3(0.55, 0.72, 0.88);

void fragment() {
	float edge = abs(UV.y - 0.5) * 2.0;
	float w1 = sin(UV.x * 5.2 + UV.y * 9.0 + TIME * 2.1);
	float w2 = cos(UV.x * 8.4 - UV.y * 6.5 + TIME * 1.65);
	float ripple = (w1 + w2) * 0.5;
	vec3 col = mix(deep_col, shallow_col, smoothstep(0.2, 0.92, edge));
	// foam wisps near banks
	float foam = smoothstep(0.76, 0.96, edge) * smoothstep(0.25, 0.85, ripple + 0.35);
	col = mix(col, vec3(0.78, 0.84, 0.84), foam * 0.35);
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	col = mix(col, sky_tint, fresnel * 0.45);
	ALBEDO = col;
	NORMAL = normalize(vec3(w1 * 0.09, 1.0, w2 * 0.09));
	ROUGHNESS = 0.09 + foam * 0.28;
	SPECULAR = 0.75;
	ALPHA = smoothstep(1.0, 0.68, edge) * 0.86;
}
"""
	var wm := ShaderMaterial.new()
	wm.shader = sh
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	water.material_override = wm
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

# Timber-and-stone arch bridge spanning the stream where the road crosses
func _build_bridge() -> void:
	var bc := _bridge_center()
	var z0 := bc.y - 1.5
	var z1 := bc.y + 1.5
	var dir := Vector3(road_x(z1) - road_x(z0), 0.0, 3.0).normalized()
	var yaw := atan2(dir.x, dir.z)
	var root := Transform3D(Basis(Vector3.UP, yaw), Vector3(bc.x, STREAM_Y, bc.y))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.45, 0.43, 0.39)
	var stone_dark := Color(0.32, 0.31, 0.28)
	var stone_moss := Color(0.31, 0.36, 0.26)
	var oak := Color(0.34, 0.23, 0.13)
	var oak_light := Color(0.43, 0.30, 0.17)
	var width := 4.4
	var half_len := 6.6

	# stone abutments sunk deep into banks
	for s in [-1.0, 1.0]:
		var az: float = s * (half_len - 1.2)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, az)), Vector3(width + 0.9, 2.3, 2.8), stone_dark)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.15, az + s * 0.4)), Vector3(width + 0.7, 0.35, 2.2), stone)
		# angled cutwater piers on the stream sides
		for side in [-1.0, 1.0]:
			_add_box(st, root * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(side * (width * 0.5 + 0.35), 0.25, az - s * 1.15)), Vector3(1.1, 1.9, 1.1), stone_moss)

	# arched masonry side ribs & timber deck planks
	var planks := 18
	for i in planks:
		var t := (float(i) + 0.5) / planks * 2.0 - 1.0
		var z := t * (half_len - 0.5)
		var arch := (1.0 - t * t) * 1.22
		var slope := -2.0 * t * 1.22 / (half_len - 0.5)
		var tilt := Basis(Vector3.RIGHT, -atan(slope))
		var plank_col := oak_light if i % 2 == 0 else oak
		_add_box(st, root * Transform3D(tilt, Vector3(0, 0.72 + arch, z)), Vector3(width, 0.16, 0.56), plank_col)
		# heavy arch beams under the deck
		for side in [-1.0, 1.0]:
			_add_box(st, root * Transform3D(tilt, Vector3(side * (width * 0.5 - 0.18), 0.42 + arch, z)), Vector3(0.42, 0.52, 0.72), stone if i % 3 == 0 else stone_dark)
			# curb timbers
			_add_box(st, root * Transform3D(tilt, Vector3(side * (width * 0.5 - 0.22), 0.90 + arch, z)), Vector3(0.28, 0.20, 0.64), stone_moss if i % 4 == 0 else oak)

	# wooden railing posts & top rails on both sides
	var posts := 7
	for side in [-1.0, 1.0]:
		var sx: float = side * (width * 0.5 - 0.18)
		for i in posts:
			var t := float(i) / (posts - 1) * 2.0 - 1.0
			var z := t * (half_len - 0.55)
			var arch := (1.0 - t * t) * 1.22
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx, 1.38 + arch, z)), Vector3(0.22, 1.15, 0.22), oak)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx, 1.98 + arch, z)), Vector3(0.28, 0.12, 0.28), stone)
			if i < posts - 1:
				var tn := float(i + 1) / (posts - 1) * 2.0 - 1.0
				var zn := tn * (half_len - 0.55)
				var an := (1.0 - tn * tn) * 1.22
				var dz := zn - z
				var dy := an - arch
				var seg_len := Vector2(dz, dy).length()
				var seg_b := Basis(Vector3.RIGHT, -atan2(dy, dz))
				_add_box(st, root * Transform3D(seg_b, Vector3(sx, 1.72 + (arch + an) * 0.5, (z + zn) * 0.5)), Vector3(0.14, 0.14, seg_len + 0.08), oak_light)
				_add_box(st, root * Transform3D(seg_b, Vector3(sx, 1.30 + (arch + an) * 0.5, (z + zn) * 0.5)), Vector3(0.10, 0.10, seg_len + 0.08), oak)

	st.generate_normals()
	var bridge := MeshInstance3D.new()
	bridge.mesh = st.commit()
	bridge.material_override = _make_vcol_mat(0.92, 0.12)
	bridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(bridge)

# Medieval stone farmstead overlooking the battlefield from the -X ridge
func _build_farmstead(pos: Vector2) -> void:
	var y := ground(pos.x, pos.y)
	# face slightly toward the road & fighting ground
	var root := Transform3D(Basis(Vector3.UP, 1.32), Vector3(pos.x, y, pos.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.45, 0.43, 0.39)
	var stone_dark := Color(0.30, 0.29, 0.26)
	var plaster := Color(0.76, 0.69, 0.56)
	var timber := Color(0.28, 0.18, 0.10)
	var thatch := Color(0.56, 0.44, 0.22)
	var thatch_dark := Color(0.42, 0.33, 0.16)
	var hay := Color(0.68, 0.55, 0.20)
	var door_col := Color(0.24, 0.14, 0.08)
	var win_col := Color(0.16, 0.14, 0.12)

	# cottage foundation plinth sunk deep into hill slope
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Vector3(5.6, 2.5, 8.6), stone_dark)
	# lower stone walls & upper wattle-and-daub plaster story
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), Vector3(5.3, 1.35, 8.2), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 3.05, 0)), Vector3(5.45, 1.85, 8.35), plaster)
	# timber corner posts and cross beams (Tudor/medieval silhouette)
	for sx in [-1.0, 1.0]:
		for sz in [-4.18, -1.4, 1.4, 4.18]:
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * 2.74, 3.05, sz)), Vector3(0.22, 1.95, 0.22), timber)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * 2.74, 2.18, 0)), Vector3(0.22, 0.22, 8.55), timber)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * 2.74, 3.92, 0)), Vector3(0.22, 0.22, 8.55), timber)
	# heavy pitched thatched roof with overhanging eaves
	_add_prism_roof(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 5.15, 0)), 6.7, 2.7, 9.4, thatch)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 6.52, 0)), Vector3(0.45, 0.30, 9.5), thatch_dark)
	# gable plaster triangles tucked under roof (approximated with stepped boxes)
	for sz in [-4.12, 4.12]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 4.35, sz)), Vector3(4.1, 0.85, 0.22), plaster)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 5.15, sz)), Vector3(2.2, 0.85, 0.22), plaster)
	# stone chimney stack & cap
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-2.1, 4.2, -3.5)), Vector3(1.15, 6.5, 1.25), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-2.1, 7.55, -3.5)), Vector3(1.42, 0.28, 1.52), stone_dark)
	# front doorway & shuttered windows
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(2.74, 1.55, 0.6)), Vector3(0.18, 1.9, 1.1), door_col)
	for wz in [-2.3, 2.4]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(2.76, 3.05, wz)), Vector3(0.16, 0.85, 0.85), win_col)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(2.76, 2.58, wz)), Vector3(0.26, 0.14, 1.05), timber)
	# attached wooden lean-to shed
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.25, 5.6)), Vector3(3.6, 2.1, 2.9), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.95, 5.6)), Vector3(3.4, 1.65, 2.7), timber)
	_add_box(st, root * Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(-0.3, 2.95, 5.65)), Vector3(4.0, 0.22, 3.4), thatch_dark)
	# stacked golden hay bales beside shed
	for hb in [Vector3(2.8, 0.65, 5.3), Vector3(2.8, 0.65, 6.5), Vector3(2.6, 1.48, 5.9), Vector3(4.0, 0.65, 5.8)]:
		_add_cyl(st, root * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hb), 0.55, 0.55, 1.05, 8, hay)
	# wooden farm cart parked in the yard
	var cart := root * Transform3D(Basis(Vector3.UP, 0.45), Vector3(5.6, 0.72, -1.8))
	_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), Vector3(1.5, 0.18, 2.6), timber)
	for sx in [-0.7, 0.7]:
		_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(sx, 0.48, 0)), Vector3(0.12, 0.48, 2.6), timber)
		_add_cyl(st, cart * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * 1.25, 0.0, 0)), 0.62, 0.62, 0.16, 10, timber)
	_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 1.85)), Vector3(0.14, 0.12, 1.5), timber)
	_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(0, 0.56, -0.1)), Vector3(1.22, 0.52, 2.1), hay)

	# low yard stone wall & wood fence posts around farmstead
	var yard_pts := [
		Vector2(6.8, -5.5), Vector2(8.5, -2.5), Vector2(8.5, 4.5), Vector2(5.5, 8.2),
		Vector2(-3.5, 8.2), Vector2(-5.5, 4.0), Vector2(-5.2, -5.8), Vector2(2.5, -6.2),
	]
	for i in yard_pts.size():
		if i == 1:
			continue # yard gate opening facing road
		var a: Vector2 = yard_pts[i]
		var b: Vector2 = yard_pts[(i + 1) % yard_pts.size()]
		var mid := (a + b) * 0.5
		var seg := b - a
		var ang := -atan2(seg.y, seg.x)
		_add_box(st, root * Transform3D(Basis(Vector3.UP, ang), Vector3(mid.x, 0.18, mid.y)), Vector3(seg.length(), 1.25, 0.48), stone)

	st.generate_normals()
	var farm := MeshInstance3D.new()
	farm.mesh = st.commit()
	farm.material_override = _make_vcol_mat(0.93, 0.10)
	farm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(farm)

# Small barn-shed and haystacks on the far side of the stream for depth in the opening shot
func _build_hay_outpost(pos: Vector2) -> void:
	var y := ground(pos.x, pos.y)
	var root := Transform3D(Basis(Vector3.UP, -0.42), Vector3(pos.x, y, pos.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var stone_dark := Color(0.32, 0.30, 0.27)
	var timber := Color(0.30, 0.20, 0.11)
	var thatch := Color(0.54, 0.42, 0.21)
	var hay := Color(0.66, 0.53, 0.19)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), Vector3(4.2, 2.0, 5.8), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.9, 0)), Vector3(4.0, 2.1, 5.5), timber)
	_add_prism_roof(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 3.85, 0)), 4.9, 2.0, 6.4, thatch)
	for hp in [Vector3(3.6, 0.0, -1.2), Vector3(4.6, 0.0, 1.2)]:
		_add_cyl(st, root * Transform3D(Basis.IDENTITY, hp + Vector3(0, 0.85, 0)), 0.7, 1.25, 1.9, 7, hay)
		_add_cyl(st, root * Transform3D(Basis.IDENTITY, hp + Vector3(0, 2.1, 0)), 0.0, 0.85, 1.1, 7, hay)
	st.generate_normals()
	var barn := MeshInstance3D.new()
	barn.mesh = st.commit()
	barn.material_override = _make_vcol_mat(0.94, 0.08)
	barn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(barn)

# Ancient ruined stone watchtower stump with jagged battlements, mossy pillars & rubble
func _build_ruin(pos: Vector2) -> void:
	var y := ground(pos.x, pos.y)
	var root := Transform3D(Basis(Vector3.UP, 0.55), Vector3(pos.x, y, pos.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.46, 0.44, 0.40)
	var stone_dark := Color(0.31, 0.30, 0.27)
	var stone_moss := Color(0.28, 0.35, 0.22)

	# heavy buried base plinth
	_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, -0.35, 0)), 3.2, 3.7, 2.6, 8, stone_dark)
	# broken cylindrical wall segments rising to uneven jagged heights
	var segs := 8
	var heights := [7.4, 8.2, 6.1, 3.4, 1.9, 4.3, 6.8, 7.9]
	for i in segs:
		var a := float(i) / segs * TAU
		var h: float = heights[i]
		var b := Basis(Vector3.UP, -a)
		var p := Vector3(cos(a) * 2.55, h * 0.5 + 0.35, sin(a) * 2.55)
		var col := stone_moss if i in [2, 3, 5] else (stone if i % 2 == 0 else stone_dark)
		_add_box(st, root * Transform3D(b, p), Vector3(1.15, h, 2.15), col)
		# jagged crenellation tooth on taller sections
		if h > 6.5:
			_add_box(st, root * Transform3D(b, Vector3(cos(a) * 2.55, h + 0.9, sin(a) * 2.55)), Vector3(1.15, 1.15, 0.95), stone)
	# interior broken stone floor ledge
	_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 2.8, 0)), 2.2, 2.2, 0.45, 8, stone_dark)
	# mossy standing pillar & low ruined perimeter wall outside tower
	_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-5.2, 1.8, 2.0)), Vector3(0.95, 4.6, 0.95), stone_moss)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-5.2, 4.1, 2.0)), Vector3(1.2, 0.3, 1.2), stone)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.65), Vector3(4.5, 0.9, -2.5)), Vector3(3.8, 2.5, 0.85), stone_dark)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, -0.35), Vector3(-3.2, 0.7, -4.8)), Vector3(3.4, 2.1, 0.8), stone)

	# fallen masonry rubble blocks scattered around the breach
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in 18:
		var ang := rng.randf_range(0.8, 3.6)
		var rad := rng.randf_range(3.2, 6.8)
		var rp := Vector3(cos(ang) * rad, 0.25, sin(ang) * rad)
		var rsz := Vector3(rng.randf_range(0.5, 1.2), rng.randf_range(0.35, 0.8), rng.randf_range(0.5, 1.1))
		var rb := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		var rc := stone_moss if rng.randf() < 0.3 else stone_dark
		_add_box(st, root * Transform3D(rb, rp), rsz, rc)

	st.generate_normals()
	var ruin := MeshInstance3D.new()
	ruin.mesh = st.commit()
	ruin.material_override = _make_vcol_mat(0.95, 0.08)
	ruin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(ruin)

# Dry-stone walls, split-rail fences, and a wayside stone cross marker framing the field
func _build_boundaries() -> void:
	var post_xf: Array[Transform3D] = []
	var post_col: Array[Color] = []
	var rail_xf: Array[Transform3D] = []
	var rail_col: Array[Color] = []
	var wall_xf: Array[Transform3D] = []
	var wall_col: Array[Color] = []

	var wood_pal := [Color(0.32, 0.22, 0.12), Color(0.28, 0.19, 0.11), Color(0.37, 0.26, 0.15)]
	var stone_pal := [Color(0.42, 0.40, 0.36), Color(0.35, 0.34, 0.31), Color(0.32, 0.36, 0.24)]

	# split-rail fences along the east and south margins (with road & flank gaps)
	var add_fence := func(a: Vector2, b: Vector2) -> void:
		var seg_len := a.distance_to(b)
		var count := maxi(2, int(seg_len / 2.6))
		for i in count:
			var t0 := float(i) / count
			var t1 := float(i + 1) / count
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var mid := (p0 + p1) * 0.5
			if absf(mid.x - road_x(mid.y)) < 3.4:
				continue
			var y0 := ground(p0.x, p0.y)
			var y1 := ground(p1.x, p1.y)
			var lean := randf_range(-0.06, 0.06)
			post_xf.append(Transform3D(Basis.from_euler(Vector3(lean, randf() * TAU, lean * 0.7)), Vector3(p0.x, y0 + 0.5, p0.y)))
			post_col.append(wood_pal.pick_random())
			var d := Vector3(p1.x - p0.x, y1 - y0, p1.y - p0.y)
			var yaw := atan2(d.x, d.z)
			var pitch := -atan2(d.y, Vector2(d.x, d.z).length())
			var rb := Basis.from_euler(Vector3(pitch, yaw, 0.0))
			for rh in [0.42, 0.80]:
				rail_xf.append(Transform3D(rb.scaled_local(Vector3(1.0, 1.0, d.length())), Vector3(mid.x, (y0 + y1) * 0.5 + rh, mid.y)))
				rail_col.append(wood_pal.pick_random())

	# dry-stone low walls framing the north & west edges of the field
	var add_stone_wall := func(a: Vector2, b: Vector2) -> void:
		var seg_len := a.distance_to(b)
		var count := maxi(2, int(seg_len / 2.3))
		for i in count:
			var p0 := a.lerp(b, float(i) / count)
			var p1 := a.lerp(b, float(i + 1) / count)
			var mid := (p0 + p1) * 0.5
			if absf(mid.x - road_x(mid.y)) < 3.6:
				continue
			if mid.distance_to(FARM_POS) < 9.5:
				continue
			var y := ground(mid.x, mid.y)
			var d := p1 - p0
			var yaw := atan2(d.x, d.y)
			var b3 := Basis(Vector3.UP, yaw).scaled_local(Vector3(randf_range(0.55, 0.72), randf_range(0.75, 1.02), d.length() * 1.04))
			wall_xf.append(Transform3D(b3, Vector3(mid.x, y + 0.30, mid.y)))
			wall_col.append(stone_pal.pick_random())

	add_stone_wall.call(Vector2(-33.5, -31.5), Vector2(-33.5, 31.0))
	add_stone_wall.call(Vector2(-33.5, 31.8), Vector2(32.0, 31.8))
	add_fence.call(Vector2(33.5, -31.5), Vector2(33.5, 27.5))
	add_fence.call(Vector2(-33.5, -32.2), Vector2(33.5, -32.2))

	var mat := _make_vcol_mat(0.95, 0.08)
	var post_m := BoxMesh.new()
	post_m.size = Vector3(0.16, 1.15, 0.16)
	_make_multimesh(post_m, post_xf, post_col, mat, false)

	var rail_m := BoxMesh.new()
	rail_m.size = Vector3(0.09, 0.11, 1.0)
	_make_multimesh(rail_m, rail_xf, rail_col, mat, false)

	var wall_m := BoxMesh.new()
	wall_m.size = Vector3(1.0, 1.0, 1.0)
	_make_multimesh(wall_m, wall_xf, wall_col, mat, true)

	# wayside stone cross / milestone beside the road approaching the bridge
	var mx := road_x(34.2) - 3.6
	var mz := 34.2
	var mst := SurfaceTool.new()
	mst.begin(Mesh.PRIMITIVE_TRIANGLES)
	mst.set_smooth_group(-1)
	var mroot := Transform3D(Basis(Vector3.UP, 0.25), Vector3(mx, ground(mx, mz), mz))
	_add_box(mst, mroot * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Vector3(1.1, 0.9, 1.1), Color(0.35, 0.34, 0.31))
	_add_box(mst, mroot * Transform3D(Basis.IDENTITY, Vector3(0, 1.25, 0)), Vector3(0.34, 1.85, 0.28), Color(0.47, 0.45, 0.41))
	_add_box(mst, mroot * Transform3D(Basis.IDENTITY, Vector3(0, 1.72, 0)), Vector3(1.05, 0.28, 0.26), Color(0.47, 0.45, 0.41))
	mst.generate_normals()
	var marker := MeshInstance3D.new()
	marker.mesh = mst.commit()
	marker.material_override = mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(marker)

# Batched MultiMeshInstance3D foliage: woods, hedgerows, rocks, reeds, grass, wildflowers
func _build_foliage() -> void:
	var foliage_mat := _make_vcol_mat(0.92, 0.10)
	var grass_mat := _make_vcol_mat(0.90, 0.08)
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tuft_mat := _make_grass_material()

	# Build shared compound low-poly meshes once
	var pine_trunk := _build_trunk_mesh(0.16, 0.26, 2.2)
	var pine_crown := _build_pine_crown_mesh()
	var oak_trunk := _build_oak_trunk_mesh()
	var oak_crown := _build_cluster_mesh([
		[Vector3(0.0, 2.6, 0.0), Vector3(1.55, 1.35, 1.5)],
		[Vector3(0.9, 2.2, 0.5), Vector3(1.05, 0.95, 1.0)],
		[Vector3(-0.85, 2.35, -0.45), Vector3(1.1, 1.0, 1.05)],
		[Vector3(0.1, 3.4, -0.25), Vector3(1.15, 0.95, 1.05)],
	])
	var bush_mesh := _build_cluster_mesh([
		[Vector3(0.0, 0.45, 0.0), Vector3(0.85, 0.62, 0.8)],
		[Vector3(0.55, 0.36, 0.25), Vector3(0.62, 0.48, 0.58)],
		[Vector3(-0.5, 0.38, -0.2), Vector3(0.58, 0.45, 0.55)],
	])
	var rock_mesh := SphereMesh.new()
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 3
	rock_mesh.radius = 0.65
	rock_mesh.height = 1.05

	var pt_xf: Array[Transform3D] = []
	var pt_col: Array[Color] = []
	var pc_xf: Array[Transform3D] = []
	var pc_col: Array[Color] = []
	var ot_xf: Array[Transform3D] = []
	var ot_col: Array[Color] = []
	var oc_xf: Array[Transform3D] = []
	var oc_col: Array[Color] = []

	var bark_pal := [Color(0.27, 0.18, 0.11), Color(0.22, 0.15, 0.10), Color(0.32, 0.22, 0.14)]
	var pine_pal := [Color(0.11, 0.23, 0.13), Color(0.14, 0.27, 0.14), Color(0.17, 0.30, 0.15), Color(0.13, 0.21, 0.12)]
	var oak_pal := [Color(0.16, 0.30, 0.11), Color(0.23, 0.35, 0.12), Color(0.33, 0.37, 0.12), Color(0.50, 0.35, 0.10), Color(0.55, 0.28, 0.10)]

	# Rich woods framing the entire valley outside combat, road, stream & landmarks
	for _i in 1900:
		var px := randf_range(-132.0, 132.0)
		var pz := randf_range(-132.0, 132.0)
		if absf(px) < HALF + 6.0 and pz > -34.0 and pz < 33.5:
			continue
		if absf(px - road_x(pz)) < 4.2:
			continue
		if pz > 29.0 and absf(pz - stream_z(px)) < STREAM_HALF_W + 3.2:
			continue
		if Vector2(px, pz).distance_to(FARM_POS) < 11.5:
			continue
		if Vector2(px, pz).distance_to(BARN_POS) < 8.5:
			continue
		if Vector2(px, pz).distance_to(RUIN_POS) < 8.5:
			continue
		if copse.get_noise_2d(px, pz) < 0.02 and randf() < 0.88:
			continue
		var py := ground(px, pz)
		var sc := randf_range(0.8, 1.85)
		var yaw := randf() * TAU
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * randf_range(0.92, 1.2), sc)), Vector3(px, py - 0.15, pz))
		if randf() < 0.56:
			pt_xf.append(xf)
			pt_col.append(bark_pal.pick_random())
			pc_xf.append(xf)
			pc_col.append(pine_pal.pick_random())
		else:
			ot_xf.append(xf)
			ot_col.append(bark_pal.pick_random())
			oc_xf.append(xf)
			oc_col.append(oak_pal.pick_random())

	_make_multimesh(pine_trunk, pt_xf, pt_col, foliage_mat, true)
	_make_multimesh(pine_crown, pc_xf, pc_col, foliage_mat, true)
	_make_multimesh(oak_trunk, ot_xf, ot_col, foliage_mat, true)
	_make_multimesh(oak_crown, oc_xf, oc_col, foliage_mat, true)

	# Hedgerows lining the dry-stone walls, stream edges, and scattered copses
	var bush_xf: Array[Transform3D] = []
	var bush_col: Array[Color] = []
	var bush_pal := [Color(0.15, 0.28, 0.10), Color(0.20, 0.34, 0.11), Color(0.27, 0.36, 0.12), Color(0.42, 0.34, 0.12)]
	for line in [
		[Vector2(-34.8, -30.0), Vector2(-34.8, 30.0), 26],
		[Vector2(-32.0, 32.8), Vector2(31.0, 32.8), 28],
		[Vector2(34.6, -29.0), Vector2(34.6, 26.0), 22],
	]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var n: int = line[2]
		for i in n:
			var p := a.lerp(b, (float(i) + randf_range(-0.3, 0.3)) / n)
			if absf(p.x - road_x(p.y)) < 4.5 or p.distance_to(FARM_POS) < 10.5 or p.distance_to(RUIN_POS) < 7.0:
				continue
			var sc := randf_range(0.75, 1.45)
			var xf := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc * 1.15, sc * randf_range(0.75, 1.15), sc)), Vector3(p.x + randf_range(-0.6, 0.6), ground(p.x, p.y) - 0.08, p.y + randf_range(-0.6, 0.6)))
			bush_xf.append(xf)
			bush_col.append(bush_pal.pick_random())
	for _i in 220:
		var px := randf_range(-92.0, 92.0)
		var pz := randf_range(-88.0, 92.0)
		if absf(px) < HALF + 4.0 and pz > -32.5 and pz < 32.0:
			continue
		if absf(px - road_x(pz)) < 3.8:
			continue
		if pz > 29.0 and absf(pz - stream_z(px)) < STREAM_HALF_W + 1.8:
			continue
		var sc := randf_range(0.7, 1.6)
		bush_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * sc), Vector3(px, ground(px, pz) - 0.1, pz)))
		bush_col.append(bush_pal.pick_random())
	_make_multimesh(bush_mesh, bush_xf, bush_col, foliage_mat, false)

	# Rocks, boulders & stream-bank river pebbles
	var rock_xf: Array[Transform3D] = []
	var rock_col: Array[Color] = []
	var rock_pal := [Color(0.45, 0.44, 0.41), Color(0.36, 0.36, 0.34), Color(0.48, 0.44, 0.37), Color(0.33, 0.38, 0.27)]
	for _i in 190:
		var px := randf_range(-65.0, 65.0)
		var pz := randf_range(-52.0, 62.0)
		if absf(px - road_x(pz)) < 3.0:
			continue
		var in_arena := absf(px) < HALF and absf(pz) < 29.0
		var sc := randf_range(0.10, 0.26) if in_arena else randf_range(0.35, 1.35)
		var b := Basis.from_euler(Vector3(randf() * 0.6, randf() * TAU, randf() * 0.6)).scaled(Vector3(sc * randf_range(0.8, 1.4), sc * randf_range(0.55, 0.9), sc * randf_range(0.8, 1.3)))
		rock_xf.append(Transform3D(b, Vector3(px, ground(px, pz) + sc * 0.12, pz)))
		rock_col.append(rock_pal.pick_random())
	# pebbles tightly hugging both stream banks
	for _i in 180:
		var px := randf_range(-78.0, 78.0)
		var side := -1.0 if randf() < 0.5 else 1.0
		var pz := stream_z(px) + side * randf_range(STREAM_HALF_W - 0.6, STREAM_HALF_W + 2.4)
		var sc := randf_range(0.18, 0.55)
		var b := Basis.from_euler(Vector3(randf() * 0.4, randf() * TAU, randf() * 0.4)).scaled(Vector3(sc * 1.25, sc * 0.55, sc))
		rock_xf.append(Transform3D(b, Vector3(px, ground(px, pz) + 0.02, pz)))
		rock_col.append(rock_pal.pick_random())
	_make_multimesh(rock_mesh, rock_xf, rock_col, foliage_mat, false)

	# Stream reeds & cattails hugging both banks
	var reed_xf: Array[Transform3D] = []
	var reed_col: Array[Color] = []
	var reed_pal := [Color(0.24, 0.34, 0.13), Color(0.33, 0.38, 0.15), Color(0.45, 0.39, 0.17)]
	for _i in 260:
		var px := randf_range(-76.0, 76.0)
		if absf(px - road_x(stream_z(px))) < 3.4:
			continue
		var side := -1.0 if randf() < 0.5 else 1.0
		var pz := stream_z(px) + side * randf_range(STREAM_HALF_W - 0.4, STREAM_HALF_W + 1.5)
		var sc := randf_range(0.75, 1.45)
		reed_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc * 0.9, sc * 1.35, sc * 0.9)), Vector3(px, ground(px, pz) - 0.06, pz)))
		reed_col.append(reed_pal.pick_random())
	_make_multimesh(_build_grass_clump_mesh(0.28, 0.95), reed_xf, reed_col, grass_mat, false)

	# Multi-blade arched grass tufts in noise-driven organic drifts (thin & worn in combat center)
	var drift_noise := FastNoiseLite.new()
	drift_noise.seed = randi()
	drift_noise.frequency = 0.068
	drift_noise.fractal_octaves = 2

	var clump_noise := FastNoiseLite.new()
	clump_noise.seed = randi()
	clump_noise.frequency = 0.23
	clump_noise.fractal_octaves = 2

	var grass_xf: Array[Transform3D] = []
	var grass_col: Array[Color] = []
	var grass_meadow_pal := [
		Color(0.22, 0.34, 0.11), # deep moss-olive
		Color(0.27, 0.38, 0.12), # clover meadow
		Color(0.32, 0.41, 0.14), # warm pasture
		Color(0.41, 0.42, 0.16), # olive-straw
	]
	var grass_dry_pal := [
		Color(0.37, 0.40, 0.15), # fescue
		Color(0.46, 0.42, 0.18), # dry straw
		Color(0.50, 0.43, 0.19), # warm golden edge
		Color(0.30, 0.36, 0.13), # muted olive
	]
	var grass_bank_pal := [
		Color(0.19, 0.33, 0.12), # lush bank green
		Color(0.23, 0.36, 0.13), # moist sage
		Color(0.29, 0.39, 0.14), # sunlit bank
	]
	var max_tufts := 2300

	var add_tuft := func(px: float, pz: float, sc: float, h_mult: float, pal: Array) -> void:
		if grass_xf.size() >= max_tufts:
			return
		if absf(px - road_x(pz)) < 2.75:
			return
		if pz > 29.0 and absf(pz - stream_z(px)) < STREAM_HALF_W + 0.65:
			return
		var pos2 := Vector2(px, pz)
		if pos2.distance_to(FARM_POS) < 6.0 or pos2.distance_to(BARN_POS) < 4.2 or pos2.distance_to(RUIN_POS) < 4.0:
			return
		var py := ground(px, pz)
		var b := Basis.from_euler(Vector3(randf_range(-0.05, 0.05), randf() * TAU, randf_range(-0.05, 0.05))).scaled(Vector3(sc, sc * h_mult, sc))
		grass_xf.append(Transform3D(b, Vector3(px, py - 0.015, pz)))
		var base_col: Color = pal.pick_random()
		var jitter := randf_range(-0.035, 0.035)
		grass_col.append(base_col.lightened(jitter) if jitter > 0.0 else base_col.darkened(-jitter))

	# 1) Dense drifts hugging dry-stone walls, split-rail fences, and hedgerows
	for line in [
		[Vector2(-33.5, -31.5), Vector2(-33.5, 31.0), 110, Vector2(1.0, 0.0)],
		[Vector2(-33.5, 31.8), Vector2(32.0, 31.8), 105, Vector2(0.0, 1.0)],
		[Vector2(33.5, -31.5), Vector2(33.5, 27.5), 95, Vector2(1.0, 0.0)],
		[Vector2(-33.5, -32.2), Vector2(33.5, -32.2), 95, Vector2(0.0, 1.0)],
	]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var count: int = line[2]
		var perp: Vector2 = line[3]
		for i in count:
			var t := (float(i) + randf_range(-0.35, 0.35)) / count
			var p := a.lerp(b, clampf(t, 0.0, 1.0))
			if clump_noise.get_noise_2d(p.x, p.y) < -0.32:
				continue
			var side := -1.0 if randf() < 0.5 else 1.0
			var off := side * randf_range(0.45, 2.35)
			var gp := p + perp * off + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
			var pal := grass_dry_pal if randf() < 0.32 else grass_meadow_pal
			add_tuft.call(gp.x, gp.y, randf_range(0.95, 1.45), randf_range(0.9, 1.25), pal)

	# 2) Lush taller grass drifts lining both stream banks
	for _i in 320:
		var px := randf_range(-72.0, 72.0)
		var side := -1.0 if randf() < 0.5 else 1.0
		var pz := stream_z(px) + side * randf_range(STREAM_HALF_W + 0.75, STREAM_HALF_W + 4.8)
		if drift_noise.get_noise_2d(px, pz) < -0.38 and randf() < 0.65:
			continue
		add_tuft.call(px, pz, randf_range(1.0, 1.50), randf_range(0.95, 1.32), grass_bank_pal)

	# 3) Grass skirts nestled tightly around larger boulders so rocks feel rooted in turf
	for rxf in rock_xf:
		var r_scale := rxf.basis.x.length()
		if r_scale < 0.34:
			continue
		var r_pos := rxf.origin
		var r_rad := r_scale * 0.72
		var n_skirt := 2 if r_scale < 0.75 else 3
		for _j in n_skirt:
			var ang := randf() * TAU
			var dist := r_rad + randf_range(0.12, 0.58)
			var pal := grass_bank_pal if (r_pos.z > 29.0 and absf(r_pos.z - stream_z(r_pos.x)) < 8.0) else (grass_dry_pal if randf() < 0.35 else grass_meadow_pal)
			add_tuft.call(r_pos.x + cos(ang) * dist, r_pos.z + sin(ang) * dist, randf_range(0.88, 1.38), randf_range(0.9, 1.25), pal)

	# 4) Organic noise-driven meadow drifts (explicitly sparse & worn in the central fight zone)
	for _i in 4200:
		if grass_xf.size() >= max_tufts:
			break
		var px := randf_range(-56.0, 56.0)
		var pz := randf_range(-44.0, 58.0)
		var center_d := Vector2(px / 22.0, pz / 19.0).length()
		var wear := _smoothstep(0.32, 1.15, center_d)
		var drift := clampf((drift_noise.get_noise_2d(px, pz) + 0.22) * 1.15, 0.0, 1.0)
		var clump := clampf((clump_noise.get_noise_2d(px, pz) + 0.15) * 1.25, 0.0, 1.0)
		var density := drift * 0.62 + clump * 0.38
		if density < 0.34:
			continue
		# Thin & trampled in the center where the armies march and clash
		var keep_prob := lerpf(0.14, 1.0, wear) * density
		if randf() > keep_prob:
			continue
		var py := ground(px, pz)
		var pal := grass_meadow_pal
		if pz > 29.0 and absf(pz - stream_z(px)) < 8.5:
			pal = grass_bank_pal
		elif drift_noise.get_noise_2d(px + 37.0, pz - 19.0) > 0.18 or py > 2.2:
			pal = grass_dry_pal
		var sc := lerpf(randf_range(0.60, 0.88), randf_range(0.86, 1.34), wear)
		var h_mult := lerpf(randf_range(0.68, 0.88), randf_range(0.85, 1.22), wear)
		add_tuft.call(px, pz, sc, h_mult, pal)
		# Cohesive sub-clump neighbor inside richer outer drifts
		if drift > 0.58 and wear > 0.55 and randf() < 0.55:
			var ang := randf() * TAU
			var dist := randf_range(0.24, 0.62)
			add_tuft.call(px + cos(ang) * dist, pz + sin(ang) * dist, sc * randf_range(0.82, 1.12), h_mult * randf_range(0.85, 1.15), pal)

	_make_multimesh(_build_grass_tuft_mesh(), grass_xf, grass_col, tuft_mat, false)

	# Wildflower clusters in buttercup, chamomile, poppy & cornflower patches
	var flower_xf: Array[Transform3D] = []
	var flower_col: Array[Color] = []
	var flower_pal := [
		Color(0.92, 0.78, 0.16), # buttercup
		Color(0.92, 0.90, 0.80), # chamomile
		Color(0.84, 0.24, 0.18), # poppy
		Color(0.34, 0.48, 0.84), # cornflower
	]
	for _i in 65:
		var cx := randf_range(-48.0, 48.0)
		var cz := randf_range(-38.0, 54.0)
		if absf(cx - road_x(cz)) < 3.0:
			continue
		if cz > 29.0 and absf(cz - stream_z(cx)) < STREAM_HALF_W + 1.0:
			continue
		var patch_col: Color = flower_pal.pick_random()
		for _j in randi_range(6, 14):
			var px := cx + randf_range(-2.6, 2.6)
			var pz := cz + randf_range(-2.6, 2.6)
			if absf(px - road_x(pz)) < 2.6:
				continue
			var sc := randf_range(0.55, 0.95)
			flower_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * sc), Vector3(px, ground(px, pz) + 0.04, pz)))
			flower_col.append(patch_col.lightened(randf_range(-0.06, 0.08)))
	var flower_mesh := _build_grass_clump_mesh(0.11, 0.14)
	_make_multimesh(flower_mesh, flower_xf, flower_col, grass_mat, false)

# Layered rolling foothills + distant alpine peak ring merged into 2 crisp draw calls
func _build_mountains() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# inner rolling foothills (warm blue-green)
	for i in 26:
		var ang := float(i) / 26.0 * TAU + randf_range(-0.08, 0.08)
		var rad := randf_range(138.0, 165.0)
		var h := randf_range(16.0, 30.0)
		var w := h * randf_range(1.6, 2.3)
		var col := Color(0.24, 0.34, 0.27).lerp(Color(0.30, 0.39, 0.36), randf())
		var xf := Transform3D(Basis(Vector3.UP, randf() * TAU), Vector3(cos(ang) * rad, h * 0.28 - 4.0, sin(ang) * rad))
		_add_cyl(st, xf, 0.0, w, h, 7, col)
	# outer jagged alpine peaks (cool aerial-perspective slate-blue with pale ridge caps)
	for i in 30:
		var ang := float(i) / 30.0 * TAU + randf_range(-0.07, 0.07)
		var rad := randf_range(185.0, 232.0)
		var h := randf_range(38.0, 74.0)
		var w := h * randf_range(1.15, 1.75)
		var base_col := Color(0.30, 0.38, 0.48).lerp(Color(0.38, 0.45, 0.54), randf())
		var peak_col := base_col.lerp(Color(0.76, 0.80, 0.86), 0.55 if h > 54.0 else 0.18)
		var at := Vector3(cos(ang) * rad, h * 0.32 - 6.0, sin(ang) * rad)
		var xf := Transform3D(Basis(Vector3.UP, randf() * TAU), at)
		_add_cyl(st, xf, w * 0.28, w, h * 0.68, 7, base_col)
		_add_cyl(st, Transform3D(xf.basis, at + Vector3(0, h * 0.50, 0)), 0.0, w * 0.31, h * 0.38, 7, peak_col)
	st.generate_normals()
	var mtns := MeshInstance3D.new()
	mtns.mesh = st.commit()
	mtns.material_override = _make_vcol_mat(0.98, 0.04)
	mtns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mtns)

# ---------------------------------------------------------------- mesh helpers
func _make_multimesh(mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color], mat: Material, cast_shadow: bool) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

func _build_trunk_mesh(r_top: float, r_bot: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, height * 0.5, 0)), r_top, r_bot, height, 6, Color.WHITE)
	st.generate_normals()
	return st.commit()

func _build_oak_trunk_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, 1.15, 0)), 0.17, 0.29, 2.3, 6, Color.WHITE)
	_add_cyl(st, Transform3D(Basis.from_euler(Vector3(0.45, 0.4, 0.35)), Vector3(0.32, 2.1, 0.18)), 0.08, 0.14, 1.1, 5, Color.WHITE)
	_add_cyl(st, Transform3D(Basis.from_euler(Vector3(-0.35, -0.3, -0.45)), Vector3(-0.3, 2.0, -0.15)), 0.08, 0.13, 1.0, 5, Color.WHITE)
	st.generate_normals()
	return st.commit()

func _build_pine_crown_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, 2.3, 0)), 0.0, 1.75, 2.5, 7, Color.WHITE)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0)), 0.0, 1.38, 2.3, 7, Color.WHITE)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, 4.8, 0)), 0.0, 0.96, 2.0, 7, Color.WHITE)
	st.generate_normals()
	return st.commit()

func _build_cluster_mesh(lobes: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var sph := SphereMesh.new()
	sph.radial_segments = 6
	sph.rings = 3
	sph.radius = 1.0
	sph.height = 2.0
	var arrays := sph.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	st.set_color(Color.WHITE)
	for lobe in lobes:
		var offset: Vector3 = lobe[0]
		var sc: Vector3 = lobe[1]
		for k in idx:
			st.add_vertex(verts[k] * sc + offset)
	st.generate_normals()
	return st.commit()

func _make_grass_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength : hint_range(0.0, 0.20) = 0.05;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.55;
uniform vec2 wind_dir = vec2(0.86, 0.51);

varying float v_height;
varying vec3 v_world_normal;

void vertex() {
	v_height = clamp(UV.y, 0.0, 1.0);
	float gust = sin(TIME * wind_speed + VERTEX.x * 0.28 + VERTEX.z * 0.21);
	VERTEX.xz += wind_dir * (gust * wind_strength * v_height * v_height);
	v_world_normal = normalize(NORMAL);
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(
			pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)),
			COLOR.rgb * (1.0 / 12.92),
			lessThan(COLOR.rgb, vec3(0.04045))
		);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_world_normal, 0.0)).xyz);
	ROUGHNESS = 0.84;
	SPECULAR = 0.16;
	BACKLIGHT = COLOR.rgb * (0.09 * v_height);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

# 7 slender arching blades fanning outward with root-to-tip vertex color gradient and upward foliage normals
func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_root := Color(0.50, 0.47, 0.36)
	var col_mid := Color(0.84, 0.86, 0.75)
	var col_tip := Color(1.0, 0.99, 0.84)

	# [angle_rad, base_offset, height, width, lean, twist_deg, mid_lift]
	var blades := [
		[0.10, 0.015, 0.34, 0.040, 0.065, 9.0, 0.56],
		[1.02, 0.048, 0.29, 0.036, 0.145, -15.0, 0.58],
		[1.94, 0.038, 0.25, 0.038, 0.180, 12.0, 0.60],
		[2.86, 0.056, 0.21, 0.034, 0.205, -10.0, 0.62],
		[3.78, 0.042, 0.30, 0.039, 0.155, 16.0, 0.57],
		[4.66, 0.052, 0.23, 0.035, 0.190, -13.0, 0.61],
		[5.52, 0.032, 0.27, 0.036, 0.125, 11.0, 0.58],
	]

	var emit := func(pos: Vector3, nrm: Vector3, col: Color, v_uv: float) -> void:
		st.set_normal(nrm)
		st.set_color(col)
		st.set_uv(Vector2(0.0, v_uv))
		st.add_vertex(pos)

	for spec in blades:
		var ang: float = spec[0]
		var base_off: float = spec[1]
		var h: float = spec[2]
		var w: float = spec[3]
		var lean: float = spec[4]
		var twist: float = deg_to_rad(spec[5])
		var mid_lift: float = spec[6]

		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side_raw := Vector3(-sin(ang), 0.0, cos(ang))
		var side := (Basis(Vector3.UP, twist) * side_raw).normalized()

		var base := out * base_off + Vector3(0.0, -0.028, 0.0)
		var mid := Vector3(base.x, h * mid_lift, base.z) + out * (lean * 0.36)
		var tip := Vector3(base.x, h, base.z) + out * lean

		var r_l := base - side * (w * 0.5)
		var r_r := base + side * (w * 0.5)
		var m_l := mid - side * (w * 0.30)
		var m_r := mid + side * (w * 0.30)

		var n_root := (out * 0.28 + Vector3.UP * 0.96).normalized()
		var n_mid := (out * 0.22 + Vector3.UP * 0.975).normalized()
		var n_tip := (out * 0.14 + Vector3.UP * 0.99).normalized()

		# lower quad (2 tris)
		emit.call(r_l, n_root, col_root, 0.0)
		emit.call(m_l, n_mid, col_mid, 0.55)
		emit.call(r_r, n_root, col_root, 0.0)

		emit.call(r_r, n_root, col_root, 0.0)
		emit.call(m_l, n_mid, col_mid, 0.55)
		emit.call(m_r, n_mid, col_mid, 0.55)

		# upper tapered point (1 tri)
		emit.call(m_l, n_mid, col_mid, 0.55)
		emit.call(tip, n_tip, col_tip, 1.0)
		emit.call(m_r, n_mid, col_mid, 0.55)

	return st.commit()

func _build_grass_clump_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	for i in 3:
		var ang := float(i) * PI / 3.0
		var b := Basis(Vector3.UP, ang)
		var r := b * Vector3(width * 0.5, 0.0, 0.0)
		var tip := b * Vector3(width * 0.08, height, 0.03)
		st.set_normal(b * Vector3.BACK)
		st.add_vertex(-r)
		st.add_vertex(r)
		st.add_vertex(tip)
	return st.commit()

func _add_box(st: SurfaceTool, xf: Transform3D, sz: Vector3, col: Color) -> void:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var c := [
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz),
		Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
	]
	# Godot front faces are clockwise when viewed from outside.
	var faces := [
		[4, 6, 5, 4, 7, 6], # +Z
		[1, 3, 0, 1, 2, 3], # -Z
		[5, 2, 1, 5, 6, 2], # +X
		[0, 7, 4, 0, 3, 7], # -X
		[7, 2, 6, 7, 3, 2], # +Y
		[0, 5, 1, 0, 4, 5], # -Y
	]
	st.set_color(col)
	for f in faces:
		for k in f:
			st.add_vertex(xf * c[k])

func _add_cyl(st: SurfaceTool, xf: Transform3D, r_top: float, r_bot: float, height: float, sides: int, col: Color) -> void:
	var hh := height * 0.5
	st.set_color(col)
	for i in sides:
		var a0 := float(i) / sides * TAU
		var a1 := float(i + 1) / sides * TAU
		var b0 := xf * Vector3(cos(a0) * r_bot, -hh, sin(a0) * r_bot)
		var b1 := xf * Vector3(cos(a1) * r_bot, -hh, sin(a1) * r_bot)
		var t0 := xf * Vector3(cos(a0) * r_top, hh, sin(a0) * r_top)
		var t1 := xf * Vector3(cos(a1) * r_top, hh, sin(a1) * r_top)
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(b1)
		if r_top > 0.001:
			st.add_vertex(b1)
			st.add_vertex(t0)
			st.add_vertex(t1)
			st.add_vertex(xf * Vector3(0, hh, 0))
			st.add_vertex(t0)
			st.add_vertex(t1)
		st.add_vertex(xf * Vector3(0, -hh, 0))
		st.add_vertex(b1)
		st.add_vertex(b0)

func _add_prism_roof(st: SurfaceTool, xf: Transform3D, width: float, height: float, length: float, col: Color) -> void:
	var hw := width * 0.5
	var hh := height * 0.5
	var hl := length * 0.5
	var fl := xf * Vector3(-hw, -hh, hl)
	var fr := xf * Vector3(hw, -hh, hl)
	var ft := xf * Vector3(0, hh, hl)
	var bl := xf * Vector3(-hw, -hh, -hl)
	var br := xf * Vector3(hw, -hh, -hl)
	var bt := xf * Vector3(0, hh, -hl)
	st.set_color(col)
	# gables (clockwise from outside)
	st.add_vertex(fl); st.add_vertex(ft); st.add_vertex(fr)
	st.add_vertex(br); st.add_vertex(bt); st.add_vertex(bl)
	# left & right slopes
	st.add_vertex(bl); st.add_vertex(ft); st.add_vertex(fl)
	st.add_vertex(bl); st.add_vertex(bt); st.add_vertex(ft)
	st.add_vertex(fr); st.add_vertex(bt); st.add_vertex(br)
	st.add_vertex(fr); st.add_vertex(ft); st.add_vertex(bt)
	# underside
	st.add_vertex(fl); st.add_vertex(br); st.add_vertex(bl)
	st.add_vertex(fl); st.add_vertex(fr); st.add_vertex(br)
