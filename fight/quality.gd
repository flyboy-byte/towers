class_name Quality
extends RefCounted
# How much the picture may cost. Looks only: a battle goes the same way at every setting. It is what --quality= says, else
# what the player last chose with G, else what suits the graphics card; and unless the player chose it, a card that cannot
# keep up steps down by itself (World._process).

enum { LOW, MEDIUM, HIGH, ULTRA }
const NAMES := ["low", "medium", "high", "ultra"]
const SAVED := "user://looks.cfg"

#                      low    medium  high   ultra
const TREES := [30.0, 48.0, 75.0, 95.0]          # metres within which a tree has every twig
const HERBS := [60.0, 100.0, 165.0, 165.0]       # and a flower is worth drawing
const GRASS := [0.35, 0.65, 1.0, 1.0]            # so much of the grass
const MEN := [40, 55, 70, 90]                    # men with every joint of their own, when there is a crowd
const PUFFS := [0.5, 0.75, 1.0, 1.0]             # so many of the puffs in a cloud of dust or smoke, each the thicker for it
const SHADE := [60.0, 80.0, 110.0, 130.0]        # metres to which things cast shadows
const SHADOW := [2048, 2048, 4096, 8192]         # and how finely
const SCALE := [0.8, 0.77, 1.0, 1.0]             # of the window's own points
const POINTS := [1.6, 1.7, 2.3, 5.0]             # but no more millions of them than this, so a wide screen costs what a common one does
const SMOOTH := [false, true, true, true]        # made out of the last few frames too (FSR 2): twigs and pikes do not flicker
const COARSE := [3.0, 1.7, 1.0, 1.0]             # by how many points a lighter copy may be off

static var level := -1
static var chosen := false         # by the player
static var version := 0            # goes up whenever something in it changed

static func ready() -> void:
	if level >= 0:
		return
	var asked := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			asked = a.trim_prefix("--quality=")
	if asked not in NAMES:
		var kept := ConfigFile.new()
		asked = str(kept.get_value("picture", "quality", "")) if kept.load(SAVED) == OK else ""
	chosen = asked in NAMES
	if chosen:
		level = NAMES.find(asked)
	else:
		level = HIGH if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else LOW

## the player wants the next one
static func turn() -> String:
	level = (level + 1) % NAMES.size()
	chosen = true
	version += 1
	var kept := ConfigFile.new()
	kept.set_value("picture", "quality", NAMES[level])
	kept.save(SAVED)
	return NAMES[level]

## the card cannot keep up
static func ease_off() -> void:
	if level <= LOW:
		return
	level = maxi(level - 1, LOW)
	version += 1

## how many of the window's points, along one side, the scene is worked out for; the rest is filled in
static func scale(window: Vector2i) -> float:
	return clampf(sqrt(POINTS[level] * 1e6 / maxf(window.x * window.y, 1.0)), 0.5, SCALE[level])

static func men() -> int:
	ready()
	return Men.NEAR if level >= HIGH else Men.MID

## what the whole screen is drawn with
static func screen(vp: Viewport) -> void:
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if SMOOTH[level] else Viewport.SCREEN_SPACE_AA_FXAA
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.fsr_sharpness = 0.5
	vp.use_debanding = true
	vp.mesh_lod_threshold = COARSE[level]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][level]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW[level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][level])
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][level], level < ULTRA, 0.5, 2, 50.0, 300.0)

static func air(env: Environment) -> void:
	env.ssao_enabled = level > LOW
	env.glow_enabled = level > LOW
	env.ssil_enabled = level == ULTRA
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.8

static func sun(light: DirectionalLight3D) -> void:
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level == LOW else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance = SHADE[level]
	light.directional_shadow_split_1 = 0.22 if level == LOW else 0.10
	light.directional_shadow_split_2 = 0.24
	light.directional_shadow_split_3 = 0.52
	light.directional_shadow_blend_splits = level > LOW
