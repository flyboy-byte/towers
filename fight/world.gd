class_name World
extends Node3D
# The country: sky, light, terrain, road, woods, rocks, mountains.

const HALF := 30.0          # half width of the fighting ground

func _ready() -> void:
	_build_world()

func _build_world() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.55, 0.78)
	sm.sky_horizon_color = Color(0.80, 0.86, 0.86)
	sm.ground_horizon_color = Color(0.72, 0.74, 0.62)
	sm.ground_bottom_color = Color(0.45, 0.45, 0.36)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 2.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.82, 0.78)
	env.fog_density = 0.002
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 58, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	_land_and_fields()
	for i in 1100:
		var p := Vector3(randf_range(-110, 110), 0, randf_range(-110, 110))
		# woods thicken away from the fighting ground
		if absf(p.x) < HALF + 5 and absf(p.z) < 32 or absf(p.x - road_x(p.z)) < 3.0:
			continue
		if copse.get_noise_2d(p.x, p.z) < 0.08 and randf() < 0.93:
			continue
		_tree(Vector3(p.x, ground(p.x, p.z), p.z))
	for i in 90:
		var p := Vector3(randf_range(-HALF - 14, HALF + 14), 0, randf_range(-38, 38))
		p.y = ground(p.x, p.z) + 0.05
		var rock := SphereMesh.new()
		rock.radial_segments = 6
		rock.rings = 3
		var r := Unit.part(self, rock, p, Color(0.50, 0.49, 0.45))
		r.scale = Vector3.ONE * (randf_range(0.08, 0.3) if absf(p.x) < HALF else randf_range(0.3, 1.1))
		r.rotation = Vector3(randf(), randf() * TAU, randf())
	for i in 22:
		var angle := i / 22.0 * TAU + randf() * 0.2
		var h := randf_range(28, 60)
		var at := Vector3(cos(angle), 0, sin(angle)) * randf_range(170, 210)
		Unit.part(self, Unit.cyl(0.0, snappedf(h * randf_range(1.1, 1.8), 1.0), snappedf(h, 1.0), 6), at + Vector3(0, h * 0.4, 0), Color(0.36, 0.43, 0.48)).rotation.y = randf() * TAU

static var hills: FastNoiseLite
static var copse: FastNoiseLite

static func road_x(z: float) -> float:
	return -7.0 + sin(z * 0.055) * 9.0

# gentle under the armies, bigger further out
static func ground(x: float, z: float) -> float:
	var far := clampf((Vector2(x * 0.8, z).length() - 25.0) / 50.0, 0.0, 1.0)
	return hills.get_noise_2d(x, z) * (2.2 + far * 9.0)

func _land_and_fields() -> void:
	hills = FastNoiseLite.new()
	hills.seed = randi()
	hills.frequency = 0.018
	copse = FastNoiseLite.new()
	copse.seed = randi()
	copse.frequency = 0.035
	var patch := FastNoiseLite.new()
	patch.seed = randi()
	patch.noise_type = FastNoiseLite.TYPE_CELLULAR
	patch.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	patch.frequency = 0.035
	var grain := FastNoiseLite.new()
	grain.frequency = 0.25
	var fields := [Color(0.20, 0.31, 0.10), Color(0.25, 0.37, 0.12), Color(0.33, 0.40, 0.14), Color(0.52, 0.45, 0.17), Color(0.30, 0.24, 0.13)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)          # flat facets
	var cells := 150
	var size := 2.0
	for i in cells:
		for j in cells:
			var x0 := (i - cells / 2) * size
			var z0 := (j - cells / 2) * size
			var cx := x0 + size / 2
			var cz := z0 + size / 2
			var c: Color = fields[clampi(int((patch.get_noise_2d(cx, cz) + 1.0) * 2.5), 0, 4)]
			c = c.lightened(grain.get_noise_2d(cx, cz) * 0.08)
			var road := absf(cx - road_x(cz))
			if road < 2.0:
				c = Color(0.45, 0.33, 0.20).lightened(grain.get_noise_2d(cz, cx) * 0.1)
			st.set_color(c)
			for p in [[x0, z0], [x0 + size, z0], [x0, z0 + size], [x0 + size, z0], [x0 + size, z0 + size], [x0, z0 + size]]:
				st.add_vertex(Vector3(p[0], ground(p[0], p[1]), p[1]))
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	var land := MeshInstance3D.new()
	land.mesh = st.commit()
	land.material_override = m
	add_child(land)
	var blade := PrismMesh.new()
	blade.size = Vector3(0.18, 0.16, 0.01)
	var grass := Unit.mat(Color(0.24, 0.34, 0.11))
	blade.material = grass
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = 7000
	for i in mm.instance_count:
		var p := Vector3(randf_range(-HALF - 10, HALF + 10), 0, randf_range(-36, 36))
		p.y = ground(p.x, p.z) + 0.05 if absf(p.x - road_x(p.z)) > 2.4 else -20.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.6, 1.5)), p))
	var tufts := MultiMeshInstance3D.new()
	tufts.multimesh = mm
	add_child(tufts)

func _tree(p: Vector3) -> void:
	var h: float = snappedf(randf_range(2.5, 5.5), 0.5)
	Unit.part(self, Unit.cyl(0.12, 0.18, 1.2, 5), p + Vector3(0, 0.5, 0), Color(0.28, 0.19, 0.11))
	var green: Color = [Color(0.14, 0.27, 0.15), Color(0.19, 0.33, 0.14), Color(0.27, 0.38, 0.13), Color(0.45, 0.33, 0.10)].pick_random()
	if randf() < 0.6:
		for tier in 3:
			Unit.part(self, Unit.cyl(0.0, snappedf(h * (0.34 - tier * 0.07), 0.1), snappedf(h * 0.42, 0.1), 6), p + Vector3(0, 1.1 + tier * h * 0.22, 0), green)
	else:
		var crown := SphereMesh.new()
		crown.radial_segments = 6
		crown.rings = 3
		var c := Unit.part(self, crown, p + Vector3(0, 1.0 + h * 0.3, 0), green)
		c.scale = Vector3(h * 0.6, h * 0.7, h * 0.6)
