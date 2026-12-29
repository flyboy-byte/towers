class_name World
extends Node3D
# Battlefields of varying map types and sizes with fast precomputed rule grids
# for simulation and AI generals. Preserves golden-afternoon low-poly style,
# MultiMesh batching, 2 shadow splits, and adaptive FSR safety valve.

const HALF := 30.0          # kept until fight.gd switches to World.half
const STREAM_Y := -0.45
const RIVER_Y := -0.35
const STREAM_HALF_W := 3.6
const FORD_RIVER_HW := 4.2
const BRIDGE_HALF_W := 3.2
const BRIDGE_HALF_LEN := 6.5

const VALID_MAPS := ["meadow", "ridge", "ford", "wood", "village", "bridge", "hillfort", "sunken_road", "keep"]
const VALID_SIZES := {
	"small": Vector2(30.0, 30.0),
	"medium": Vector2(55.0, 45.0),
	"large": Vector2(90.0, 65.0),
}

static var half := 30.0     # x half-extent of fighting ground
static var edge := 30.0     # z half-extent of fighting ground
static var map := "meadow"
static var size_name := "small"

static var hills: FastNoiseLite
static var copse: FastNoiseLite

# Precomputed rule-grid state
static var _grid_ready := false
static var _explicit_choice := false
static var _noise_seed := 42
static var _copse_seed := 137

# Height grid (covers full terrain span, bilinear interpolation)
static var _h_span := 142.0
static var _h_step := 2.0
static var _h_nx := 0
static var _h_grid := PackedFloat32Array()

# Rule grids (1.0 m resolution inside fighting ground + margin)
static var _r_half := 46.0
static var _r_edge := 46.0
static var _r_step := 1.0
static var _r_nx := 0
static var _r_nz := 0
static var _wood_grid := PackedFloat32Array()
static var _water_grid := PackedFloat32Array()
static var _solid_grid := PackedByteArray()
static var _shut_grid := PackedByteArray()    # solid, or water over 0.9

static var _features: Array = []

# Per-layout cached parameters
static var _stream_base_z := 42.0
static var _farm_pos := Vector2(-39.0, 10.0)
static var _barn_pos := Vector2(18.5, 51.0)
static var _ruin_pos := Vector2(37.5, 31.5)
static var _ford_x := 16.8
static var _ford_hw := 4.2
static var _ridge_h := 4.4
static var _ridge_hd := 8.5
static var _wood_base_x := -6.6
static var _houses: Array = []   # [{name, x, z, w, d, yaw, variant}]
static var _walls: Array = []    # [{name, x, z, w, d}]

# Bridge map parameters (one stone bridge west-of-center, one far east ford)
static var _bmap_river_hw := 5.0
static var _bmap_bridge_x := -7.2
static var _bmap_bridge_hw := 3.0
static var _bmap_bridge_hl := 7.6
static var _bmap_ford_x := 18.6
static var _bmap_ford_hw := 4.6

# Hillfort map parameters (mirrored earthen ringwork & four causeway gates)
static var _hf_r := 9.5
static var _hf_hw := 2.6
static var _hf_ditch_r := 14.2
static var _hf_ditch_hw := 2.6
static var _hf_bank_h := 2.45
static var _hf_inner_h := 1.05
static var _hf_ditch_d := 0.65
static var _hf_gate_ns := 3.4
static var _hf_gate_ew := 2.6

# Sunken road parameters (deep east-west hollowway, hedgerow banks & three gaps)
static var _sr_lane_hw := 2.8
static var _sr_depth := 1.55
static var _sr_rim_z := 4.6
static var _sr_rim_h := 0.55
static var _sr_outer_z := 7.6
static var _sr_c_gap := 3.8
static var _sr_s_gap_x := 17.5
static var _sr_s_gap := 3.2

# Keep siege map parameters (curtain wall, gatehouse, bastion towers, assault ladders, central donjon)
static var _keep_wall_z := -4.5
static var _keep_hw := 21.0
static var _keep_gate_w := 6.0
static var _keep_donjon_z := -23.5
static var _keep_donjon_w := 8.4
static var _keep_donjon_d := 6.4
static var _keep_layout: Array = []

static func keep_layout() -> Array:
	_ensure_grid()
	var out: Array = []
	for item: Dictionary in _keep_layout:
		out.append(item.duplicate())
	return out

# ---------------------------------------------------------------- public API
static func choose(name: String, size: String) -> void:
	var m := name.to_lower().strip_edges()
	var s := size.to_lower().strip_edges()
	map = m if m in VALID_MAPS else "meadow"
	size_name = s if VALID_SIZES.has(s) else "small"
	var ext: Vector2 = VALID_SIZES[size_name]
	half = ext.x
	edge = ext.y
	_explicit_choice = true
	_noise_seed = 42
	_copse_seed = 137
	_apply_noise_seeds()
	_configure_layout()
	_bake_grid()

static func road_x(z: float) -> float:
	if map == "meadow":
		return -7.0 + sin(z * 0.055) * 9.0
	if map == "bridge":
		return _bmap_bridge_x
	return 0.0

# winding stream safely outside the fighting ground on meadow; straight z=0 on ford/bridge
static func stream_z(x: float) -> float:
	if map == "ford" or map == "bridge":
		var out := maxf(0.0, absf(x) - (half + 4.0))
		return sin(out * 0.05) * minf(out * 0.08, 2.8)
	return _stream_base_z + sin(x * 0.042 + 0.45) * 4.2 + clampf(x * 0.055, -3.5, 4.5)

static func _bridge_center() -> Vector2:
	if map == "ford":
		return Vector2.ZERO
	if map == "bridge":
		return Vector2(_bmap_bridge_x, 0.0)
	var x := -1.0
	for _i in 4:
		x = road_x(stream_z(x))
	return Vector2(x, stream_z(x))

static func _sr_gap_factor(x: float) -> float:
	# 1.0 inside any of the 3 crossing gaps (center, west, east); 0.0 on hedgerow banks
	var gc := 1.0 - _smoothstep(_sr_c_gap - 0.6, _sr_c_gap + 1.4, absf(x))
	var gs := 1.0 - _smoothstep(_sr_s_gap - 0.6, _sr_s_gap + 1.4, minf(absf(x + _sr_s_gap_x), absf(x - _sr_s_gap_x)))
	return maxf(gc, gs)

static func _hf_gate_factor(x: float, z: float) -> float:
	# 1.0 inside N/S or E/W gateway causeways; 0.0 along the rampart bank arcs
	var gns := 1.0 - _smoothstep(_hf_gate_ns - 0.6, _hf_gate_ns + 1.6, absf(x))
	var gew := 1.0 - _smoothstep(_hf_gate_ew - 0.6, _hf_gate_ew + 1.5, absf(z))
	return maxf(gns, gew)

static func _river_hw() -> float:
	if map == "bridge":
		return _bmap_river_hw
	if map == "ford":
		return FORD_RIVER_HW
	return STREAM_HALF_W

static func _river_y() -> float:
	return RIVER_Y if (map == "ford" or map == "bridge") else STREAM_Y

static func _has_river() -> bool:
	return map == "meadow" or map == "ford" or map == "bridge"

# O(1) bilinear terrain height lookup
static func ground(x: float, z: float) -> float:
	_ensure_grid()
	var fx := clampf((x + _h_span) / _h_step, 0.0, float(_h_nx - 2) + 0.9999)
	var fz := clampf((z + _h_span) / _h_step, 0.0, float(_h_nx - 2) + 0.9999)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var base := ix * _h_nx + iz
	var h00 := _h_grid[base]
	var h01 := _h_grid[base + 1]
	var h10 := _h_grid[base + _h_nx]
	var h11 := _h_grid[base + _h_nx + 1]
	return lerpf(lerpf(h00, h01, tz), lerpf(h10, h11, tz), tx)

# O(1) forest density lookup (0.0 open .. 1.0 deep wood)
static func wood(x: float, z: float) -> float:
	_ensure_grid()
	var ix := int(floor((x + _r_half) / _r_step + 0.5))
	var iz := int(floor((z + _r_edge) / _r_step + 0.5))
	if ix < 0 or ix >= _r_nx or iz < 0 or iz >= _r_nz:
		return 0.0
	return _wood_grid[ix * _r_nz + iz]

# O(1) water depth lookup (0.0 dry, 0.3 ford, 1.0 deep)
static func water(x: float, z: float) -> float:
	_ensure_grid()
	var ix := int(floor((x + _r_half) / _r_step + 0.5))
	var iz := int(floor((z + _r_edge) / _r_step + 0.5))
	if ix < 0 or ix >= _r_nx or iz < 0 or iz >= _r_nz:
		return 0.0
	return _water_grid[ix * _r_nz + iz]

# O(1) solid obstacle lookup (houses, stone walls)
static func solid(x: float, z: float) -> bool:
	_ensure_grid()
	var ix := int(floor((x + _r_half) / _r_step + 0.5))
	var iz := int(floor((z + _r_edge) / _r_step + 0.5))
	if ix < 0 or ix >= _r_nx or iz < 0 or iz >= _r_nz:
		return false
	return _solid_grid[ix * _r_nz + iz] != 0

# how high what is built here stands above the grass: for the lens, which would rather not look at thatch from a foot away
static func built(x: float, z: float) -> float:
	for h: Dictionary in _houses:
		var across := absf(sin(float(h.yaw))) > 0.7          # its ridge runs from west to east
		var side := absf(z - h.z) if across else absf(x - h.x)
		var end := absf(x - h.x) if across else absf(z - h.z)
		if side < h.w * 0.5 + 0.8 and end < h.d * 0.5 + 0.8:
			return 2.9 + maxf(0.0, h.w * 0.5 + 0.5 - side) * 1.12
	if map == "keep" and absf(x) < _keep_donjon_w * 0.5 + 1.0 and absf(z - _keep_donjon_z) < _keep_donjon_d * 0.5 + 1.0:
		return 15.0
	return Works.height(x, z)

# nobody can stand there: a house, a wall or deep water
static func shut(x: float, z: float) -> bool:
	if not _grid_ready:
		_ensure_grid()
	var ix := int(floor((x + _r_half) / _r_step + 0.5))
	var iz := int(floor((z + _r_edge) / _r_step + 0.5))
	if ix < 0 or ix >= _r_nx or iz < 0 or iz >= _r_nz:
		return false
	return _shut_grid[ix * _r_nz + iz] != 0

static func features() -> Array:
	_ensure_grid()
	var out: Array = []
	for f: Dictionary in _features:
		out.append(f.duplicate())
	return out

# ---------------------------------------------------------------- grid & layout
static func _ensure_noise() -> void:
	if hills == null:
		hills = FastNoiseLite.new()
		hills.seed = _noise_seed
		hills.frequency = 0.017
		hills.fractal_octaves = 3
	if copse == null:
		copse = FastNoiseLite.new()
		copse.seed = _copse_seed
		copse.frequency = 0.036

static func _apply_noise_seeds() -> void:
	_ensure_noise()
	hills.seed = _noise_seed
	copse.seed = _copse_seed

static func _ensure_grid() -> void:
	if not _grid_ready:
		_ensure_noise()
		_configure_layout()
		_bake_grid()

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func _wood_edge_x(z: float) -> float:
	var az := absf(z)
	return _wood_base_x + sin(az * 0.12) * 2.1 + sin(az * 0.27) * 0.85

static func _configure_layout() -> void:
	_houses.clear()
	_walls.clear()
	_features.clear()

	# Meadow landmark positions scale with arena extents (exact original values on small)
	_stream_base_z = 42.0 if size_name == "small" else (edge + 12.0)
	_farm_pos = Vector2(-half - 9.0, 10.0)
	_barn_pos = Vector2(18.5, _stream_base_z + 9.0)
	_ruin_pos = Vector2(half + 7.5, edge + 1.5)

	# Ridge parameters
	if size_name == "small":
		_ridge_h = 4.4
		_ridge_hd = 8.5
	elif size_name == "medium":
		_ridge_h = 5.6
		_ridge_hd = 11.5
	else:
		_ridge_h = 6.8
		_ridge_hd = 15.5

	# Ford parameters
	_ford_x = half * 0.56
	if size_name == "small":
		_ford_hw = 4.2
	elif size_name == "medium":
		_ford_hw = 6.0
	else:
		_ford_hw = 7.5

	# Wood flank edge
	_wood_base_x = -maxf(6.6, half * 0.22)

	# Bridge parameters: deep river, one stone bridge west-of-center, one far east ford
	_bmap_bridge_x = -half * 0.24
	_bmap_ford_x = half * 0.62
	if size_name == "small":
		_bmap_river_hw = 5.0
		_bmap_bridge_hw = 3.0
		_bmap_ford_hw = 4.6
	elif size_name == "medium":
		_bmap_river_hw = 6.2
		_bmap_bridge_hw = 3.5
		_bmap_ford_hw = 6.2
	else:
		_bmap_river_hw = 7.2
		_bmap_bridge_hw = 4.0
		_bmap_ford_hw = 7.8
	_bmap_bridge_hl = _bmap_river_hw + 2.6

	# Hillfort parameters: turf ringwork with outer ditch and four smooth gateway causeways
	if size_name == "small":
		_hf_r = 9.5
		_hf_hw = 2.6
		_hf_ditch_r = 14.2
		_hf_ditch_hw = 2.6
		_hf_bank_h = 2.45
		_hf_inner_h = 1.05
		_hf_ditch_d = 0.65
		_hf_gate_ns = 3.4
		_hf_gate_ew = 2.6
	elif size_name == "medium":
		_hf_r = 14.8
		_hf_hw = 3.2
		_hf_ditch_r = 20.6
		_hf_ditch_hw = 3.0
		_hf_bank_h = 3.25
		_hf_inner_h = 1.45
		_hf_ditch_d = 0.85
		_hf_gate_ns = 4.6
		_hf_gate_ew = 3.5
	else:
		_hf_r = 21.5
		_hf_hw = 3.8
		_hf_ditch_r = 28.5
		_hf_ditch_hw = 3.5
		_hf_bank_h = 3.95
		_hf_inner_h = 1.85
		_hf_ditch_d = 1.05
		_hf_gate_ns = 6.0
		_hf_gate_ew = 4.6

	# Sunken road parameters: deep east-west hollowway, hedgerow banks & 3 crossing gaps
	if size_name == "small":
		_sr_lane_hw = 2.8
		_sr_depth = 1.55
		_sr_rim_z = 4.6
		_sr_rim_h = 0.55
		_sr_outer_z = 7.6
		_sr_c_gap = 3.8
		_sr_s_gap_x = 17.5
		_sr_s_gap = 3.2
	elif size_name == "medium":
		_sr_lane_hw = 4.0
		_sr_depth = 1.95
		_sr_rim_z = 6.6
		_sr_rim_h = 0.70
		_sr_outer_z = 11.4
		_sr_c_gap = 4.8
		_sr_s_gap_x = 31.0
		_sr_s_gap = 4.2
	else:
		_sr_lane_hw = 4.8
		_sr_depth = 2.25
		_sr_rim_z = 8.0
		_sr_rim_h = 0.80
		_sr_outer_z = 13.8
		_sr_c_gap = 6.0
		_sr_s_gap_x = 50.0
		_sr_s_gap = 5.2

	# Village cottages & garden walls (strictly symmetric around z = 0)
	if map == "village":
		_build_village_layout()

	# Castle keep layout (walls, gatehouse, towers, assault ladders, central donjon)
	_keep_layout.clear()
	if map == "keep":
		_build_keep_layout()

	# Features list for AI generals
	match map:
		"meadow":
			var bc := _bridge_center()
			_features = [
				{"name": "road", "kind": "road", "x": -7.0, "z": 0.0, "w": 4.8, "d": edge * 2.0},
				{"name": "stream", "kind": "river", "x": 0.0, "z": _stream_base_z, "w": half * 2.0, "d": STREAM_HALF_W * 2.0},
				{"name": "bridge", "kind": "bridge", "x": bc.x, "z": bc.y, "w": 4.4, "d": 13.2},
				{"name": "farmstead", "kind": "house", "x": _farm_pos.x, "z": _farm_pos.y, "w": 11.0, "d": 12.0},
				{"name": "ruin", "kind": "ruin", "x": _ruin_pos.x, "z": _ruin_pos.y, "w": 9.0, "d": 9.0},
			]
		"ridge":
			_features = [
				{"name": "ridge", "kind": "hill", "x": 0.0, "z": 0.0, "w": half * 1.65, "d": _ridge_hd * 1.8},
				{"name": "road", "kind": "road", "x": 0.0, "z": 0.0, "w": 4.8, "d": edge * 2.0},
				{"name": "west_flank", "kind": "flank", "x": -half * 0.88, "z": 0.0, "w": half * 0.24, "d": edge * 0.9},
				{"name": "east_flank", "kind": "flank", "x": half * 0.88, "z": 0.0, "w": half * 0.24, "d": edge * 0.9},
			]
		"ford":
			_features = [
				{"name": "river", "kind": "river", "x": 0.0, "z": 0.0, "w": half * 2.0, "d": FORD_RIVER_HW * 2.0},
				{"name": "bridge", "kind": "bridge", "x": 0.0, "z": 0.0, "w": BRIDGE_HALF_W * 2.0, "d": BRIDGE_HALF_LEN * 2.0},
				{"name": "west_ford", "kind": "ford", "x": -_ford_x, "z": 0.0, "w": _ford_hw * 2.0, "d": FORD_RIVER_HW * 2.0},
				{"name": "east_ford", "kind": "ford", "x": _ford_x, "z": 0.0, "w": _ford_hw * 2.0, "d": FORD_RIVER_HW * 2.0},
				{"name": "road", "kind": "road", "x": 0.0, "z": 0.0, "w": 4.8, "d": edge * 2.0},
			]
		"wood":
			var wood_w := half + _wood_base_x
			var clear_w := half - _wood_base_x
			_features = [
				{"name": "west_wood", "kind": "wood", "x": -half + wood_w * 0.5, "z": 0.0, "w": wood_w, "d": edge * 2.0},
				{"name": "clearing", "kind": "clearing", "x": _wood_base_x + clear_w * 0.5, "z": 0.0, "w": clear_w, "d": edge * 2.0},
				{"name": "road", "kind": "road", "x": 0.0, "z": 0.0, "w": 4.8, "d": edge * 2.0},
			]
		"village":
			_features = [
				{"name": "main_street", "kind": "road", "x": 0.0, "z": 0.0, "w": 9.0, "d": edge * 2.0},
				{"name": "cross_lane", "kind": "road", "x": 0.0, "z": 0.0, "w": half * 2.0, "d": 8.4},
			]
			for h: Dictionary in _houses:
				_features.append({"name": h.name, "kind": "house", "x": h.x, "z": h.z, "w": h.w, "d": h.d})
			for w: Dictionary in _walls:
				_features.append({"name": w.name, "kind": "wall", "x": w.x, "z": w.z, "w": w.w, "d": w.d})
		"bridge":
			_features = [
				{"name": "river", "kind": "river", "x": 0.0, "z": 0.0, "w": half * 2.0, "d": _bmap_river_hw * 2.0},
				{"name": "stone_bridge", "kind": "bridge", "x": _bmap_bridge_x, "z": 0.0, "w": _bmap_bridge_hw * 2.0, "d": _bmap_bridge_hl * 2.0},
				{"name": "far_ford", "kind": "ford", "x": _bmap_ford_x, "z": 0.0, "w": _bmap_ford_hw * 2.0, "d": _bmap_river_hw * 2.0},
				{"name": "road", "kind": "road", "x": _bmap_bridge_x, "z": 0.0, "w": 4.8, "d": edge * 2.0},
			]
		"hillfort":
			_features = [
				{"name": "ring_fort", "kind": "hill", "x": 0.0, "z": 0.0, "w": _hf_ditch_r * 2.0, "d": _hf_ditch_r * 2.0},
				{"name": "north_gate", "kind": "gap", "x": 0.0, "z": -_hf_r, "w": _hf_gate_ns * 2.0, "d": 6.0},
				{"name": "south_gate", "kind": "gap", "x": 0.0, "z": _hf_r, "w": _hf_gate_ns * 2.0, "d": 6.0},
				{"name": "west_gate", "kind": "gap", "x": -_hf_r, "z": 0.0, "w": 6.0, "d": _hf_gate_ew * 2.0},
				{"name": "east_gate", "kind": "gap", "x": _hf_r, "z": 0.0, "w": 6.0, "d": _hf_gate_ew * 2.0},
				{"name": "road", "kind": "road", "x": 0.0, "z": 0.0, "w": 4.8, "d": edge * 2.0},
			]
		"sunken_road":
			_features = [
				{"name": "sunken_lane", "kind": "road", "x": 0.0, "z": 0.0, "w": half * 2.0, "d": _sr_lane_hw * 2.0},
				{"name": "center_gap", "kind": "gap", "x": 0.0, "z": 0.0, "w": _sr_c_gap * 2.0, "d": _sr_outer_z * 2.0},
				{"name": "west_gap", "kind": "gap", "x": -_sr_s_gap_x, "z": 0.0, "w": _sr_s_gap * 2.0, "d": _sr_outer_z * 2.0},
				{"name": "east_gap", "kind": "gap", "x": _sr_s_gap_x, "z": 0.0, "w": _sr_s_gap * 2.0, "d": _sr_outer_z * 2.0},
				{"name": "north_hedge", "kind": "wood", "x": 0.0, "z": -_sr_rim_z, "w": half * 2.0, "d": 3.4},
				{"name": "south_hedge", "kind": "wood", "x": 0.0, "z": _sr_rim_z, "w": half * 2.0, "d": 3.4},
			]
		"keep":
			_features = [
				{"name": "curtain_wall", "kind": "wall", "x": 0.0, "z": _keep_wall_z, "w": _keep_hw * 2.0, "d": 3.2},
				{"name": "bailey_gate", "kind": "gate", "x": 0.0, "z": _keep_wall_z, "w": _keep_gate_w, "d": 2.8},
				{"name": "courtyard", "kind": "clearing", "x": 0.0, "z": _keep_wall_z - 10.0, "w": _keep_hw * 1.85, "d": 18.0},
				{"name": "keep", "kind": "house", "x": 0.0, "z": _keep_donjon_z, "w": _keep_donjon_w, "d": _keep_donjon_d},
				{"name": "approach_road", "kind": "road", "x": 0.0, "z": _keep_wall_z * 0.5 + 10.0, "w": 5.2, "d": edge},
			]
			for item: Dictionary in _keep_layout:
				if item.type == "tower" or item.type == "ladder":
					_features.append({"name": str(item.get("label", item.type)), "kind": item.type, "x": item.x, "z": item.z, "w": float(item.get("length", 2.4)), "d": 4.0})

static func _add_house_pair(idx_ref: Array, tag: String, x: float, z: float, w: float, d: float, variant: int) -> void:
	for sz in [-1.0, 1.0]:
		var side := "n" if sz < 0.0 else "s"
		idx_ref[0] += 1
		_houses.append({
			"name": "house_%s_%s_%d" % [tag, side, idx_ref[0]],
			"x": x,
			"z": z * sz,
			"w": w,
			"d": d,
			"yaw": (0.0 if sz < 0.0 else PI) + (PI * 0.5 if variant % 2 == 1 else 0.0),
			"variant": variant,
		})

static func _add_wall_pair(idx_ref: Array, x: float, z: float, w: float, d: float) -> void:
	for sz in [-1.0, 1.0]:
		idx_ref[0] += 1
		_walls.append({
			"name": "wall_%d" % idx_ref[0],
			"x": x,
			"z": z * sz,
			"w": w,
			"d": d,
		})

static func _build_village_layout() -> void:
	var idx := [0]
	var widx := [0]
	if size_name == "small":
		# Keeps default wall.json / hammer.json army spawn areas completely unobstructed
		# while framing both wide N-S street and E-W cross lane symmetrically.
		_add_house_pair(idx, "wf", -19.5, 5.5, 5.0, 4.0, 0)
		_add_house_pair(idx, "ef", 19.5, 5.5, 5.0, 4.0, 0)
		_add_house_pair(idx, "wb", -13.0, 19.5, 5.4, 5.6, 0)
		_add_house_pair(idx, "eb", 13.0, 19.5, 5.4, 5.6, 0)
		# Low garden walls beside outer cottage yards (well clear of lanes & spawns)
		_add_wall_pair(widx, -24.2, 5.8, 0.7, 4.6)
		_add_wall_pair(widx, 24.2, 5.8, 0.7, 4.6)
		_add_wall_pair(widx, -19.5, 20.0, 5.6, 0.7)
		_add_wall_pair(widx, 19.5, 20.0, 5.6, 0.7)
	elif size_name == "medium":
		# Classic crossroads hamlet centered on z=0 with wide 10m+ N-S street & E-W cross lane.
		_add_house_pair(idx, "wi", -8.8, 8.2, 5.6, 6.4, 0)
		_add_house_pair(idx, "ei", 8.8, 8.2, 5.6, 6.4, 0)
		_add_house_pair(idx, "wo", -24.5, 8.4, 6.2, 6.4, 1)
		_add_house_pair(idx, "eo", 24.5, 8.4, 6.2, 6.4, 1)
		# Low dry-stone yard walls with generous flanking openings (>= 7m)
		_add_wall_pair(widx, -14.2, 4.9, 4.4, 0.7)
		_add_wall_pair(widx, 14.2, 4.9, 4.4, 0.7)
		_add_wall_pair(widx, -30.2, 5.0, 4.4, 0.7)
		_add_wall_pair(widx, 30.2, 5.0, 4.4, 0.7)
		_add_wall_pair(widx, -16.8, 12.2, 0.7, 4.8)
		_add_wall_pair(widx, 16.8, 12.2, 0.7, 4.8)
	else:
		# Full medieval market village with two tiers of symmetric cottages and wide lanes.
		_add_house_pair(idx, "wi", -9.0, 8.6, 5.8, 6.8, 0)
		_add_house_pair(idx, "ei", 9.0, 8.6, 5.8, 6.8, 0)
		_add_house_pair(idx, "wm", -26.0, 8.8, 6.4, 6.4, 1)
		_add_house_pair(idx, "em", 26.0, 8.8, 6.4, 6.4, 1)
		_add_house_pair(idx, "wo", -44.0, 8.8, 6.2, 6.8, 0)
		_add_house_pair(idx, "eo", 44.0, 8.8, 6.2, 6.8, 0)
		_add_house_pair(idx, "wb", -17.5, 22.0, 6.0, 6.4, 1)
		_add_house_pair(idx, "eb", 17.5, 22.0, 6.0, 6.4, 1)
		# Garden walls along the market lane and back yards
		_add_wall_pair(widx, -15.0, 5.0, 5.2, 0.7)
		_add_wall_pair(widx, 15.0, 5.0, 5.2, 0.7)
		_add_wall_pair(widx, -34.5, 5.0, 6.0, 0.7)
		_add_wall_pair(widx, 34.5, 5.0, 6.0, 0.7)
		_add_wall_pair(widx, -26.0, 22.2, 6.0, 0.7)
		_add_wall_pair(widx, 26.0, 22.2, 6.0, 0.7)
		_add_wall_pair(widx, -9.0, 18.2, 0.7, 5.0)
		_add_wall_pair(widx, 9.0, 18.2, 0.7, 5.0)

static func _build_keep_layout() -> void:
	var z_gap := (edge - 30.0) * 0.8
	_keep_wall_z = -(4.5 + z_gap)
	if size_name == "small":
		_keep_hw = 21.0
		_keep_gate_w = 6.0
		_keep_donjon_z = -(23.5 + z_gap)
		_keep_donjon_w = 8.4
		_keep_donjon_d = 6.4
		# Walls and towers FIRST so assault ladders snap cleanly onto them
		_keep_layout = [
			{"type": "gate", "team": 0, "x": 0.0, "z": _keep_wall_z, "length": 6.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": -9.0, "z": _keep_wall_z, "length": 12.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": 9.0, "z": _keep_wall_z, "length": 12.0, "turn": 0.0},
			{"type": "tower", "team": 0, "x": -18.0, "z": _keep_wall_z, "length": 6.0, "turn": 0.0, "label": "west_tower"},
			{"type": "tower", "team": 0, "x": 18.0, "z": _keep_wall_z, "length": 6.0, "turn": 0.0, "label": "east_tower"},
			{"type": "wall", "team": 0, "x": -21.0, "z": _keep_wall_z - 13.0, "length": 12.0, "turn": 90.0},
			{"type": "wall", "team": 0, "x": 21.0, "z": _keep_wall_z - 13.0, "length": 12.0, "turn": -90.0},
			{"type": "ladder", "team": 1, "x": -11.6, "z": _keep_wall_z + 2.0, "label": "west_ladder"},
			{"type": "ladder", "team": 1, "x": 11.6, "z": _keep_wall_z + 2.0, "label": "east_ladder"},
		]
	elif size_name == "medium":
		_keep_hw = 36.5
		_keep_gate_w = 7.0
		_keep_donjon_z = -(25.0 + z_gap)
		_keep_donjon_w = 11.0
		_keep_donjon_d = 8.4
		_keep_layout = [
			{"type": "gate", "team": 0, "x": 0.0, "z": _keep_wall_z, "length": 7.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": -10.5, "z": _keep_wall_z, "length": 14.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": 10.5, "z": _keep_wall_z, "length": 14.0, "turn": 0.0},
			{"type": "tower", "team": 0, "x": -21.0, "z": _keep_wall_z, "length": 7.0, "turn": 0.0, "label": "west_tower"},
			{"type": "tower", "team": 0, "x": 21.0, "z": _keep_wall_z, "length": 7.0, "turn": 0.0, "label": "east_tower"},
			{"type": "wall", "team": 0, "x": -30.5, "z": _keep_wall_z, "length": 12.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": 30.5, "z": _keep_wall_z, "length": 12.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": -36.5, "z": _keep_wall_z - 11.0, "length": 18.0, "turn": 90.0},
			{"type": "wall", "team": 0, "x": 36.5, "z": _keep_wall_z - 11.0, "length": 18.0, "turn": -90.0},
			{"type": "ladder", "team": 1, "x": -10.5, "z": _keep_wall_z + 2.0, "label": "west_ladder"},
			{"type": "ladder", "team": 1, "x": 10.5, "z": _keep_wall_z + 2.0, "label": "east_ladder"},
		]
	else:
		_keep_hw = 44.0
		_keep_gate_w = 8.0
		_keep_donjon_z = -(28.0 + z_gap)
		_keep_donjon_w = 13.0
		_keep_donjon_d = 10.0
		_keep_layout = [
			{"type": "gate", "team": 0, "x": 0.0, "z": _keep_wall_z, "length": 8.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": -12.0, "z": _keep_wall_z, "length": 16.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": 12.0, "z": _keep_wall_z, "length": 16.0, "turn": 0.0},
			{"type": "tower", "team": 0, "x": -24.0, "z": _keep_wall_z, "length": 8.0, "turn": 0.0, "label": "west_tower"},
			{"type": "tower", "team": 0, "x": 24.0, "z": _keep_wall_z, "length": 8.0, "turn": 0.0, "label": "east_tower"},
			{"type": "wall", "team": 0, "x": -36.0, "z": _keep_wall_z, "length": 16.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": 36.0, "z": _keep_wall_z, "length": 16.0, "turn": 0.0},
			{"type": "wall", "team": 0, "x": -44.0, "z": _keep_wall_z - 12.0, "length": 20.0, "turn": 90.0},
			{"type": "wall", "team": 0, "x": 44.0, "z": _keep_wall_z - 12.0, "length": 20.0, "turn": -90.0},
			{"type": "ladder", "team": 1, "x": -12.0, "z": _keep_wall_z + 2.0, "label": "west_ladder"},
			{"type": "ladder", "team": 1, "x": 12.0, "z": _keep_wall_z + 2.0, "label": "east_ladder"},
			{"type": "ladder", "team": 1, "x": -36.0, "z": _keep_wall_z + 2.0, "label": "far_west_ladder"},
			{"type": "ladder", "team": 1, "x": 36.0, "z": _keep_wall_z + 2.0, "label": "far_east_ladder"},
		]

static func _raw_ground(x: float, z: float) -> float:
	# Mirror noise in z on tactical maps so Team 0 (-z) and Team 1 (+z) have strictly fair ground.
	var nz := z if map == "meadow" else absf(z)
	var dist := Vector2(x * 0.82, nz).length()
	var arena_r := maxf(half, edge)
	var far := clampf((dist - (arena_r - 5.0)) / 52.0, 0.0, 1.0)
	var roll := hills.get_noise_2d(x, nz)
	if map == "meadow":
		# the same rise and fall for both armies where they fight, the land as it lies beyond: the field once sloped up to one side
		var fought := 1.0 - _smoothstep(edge, edge + 14.0, absf(z))
		roll = lerpf(roll, (roll + hills.get_noise_2d(x, -z)) * 0.5, fought)
	var h := roll * ((1.8 if map == "meadow" else 1.1) + far * 9.5)

	match map:
		"meadow":
			var farm_d := Vector2(x - _farm_pos.x, z - _farm_pos.y).length()
			h += (1.0 - _smoothstep(5.0, 17.0, farm_d)) * 1.35
			var ruin_d := Vector2(x - _ruin_pos.x, z - _ruin_pos.y).length()
			h += (1.0 - _smoothstep(4.5, 16.0, ruin_d)) * 2.1
			var stream_fade_start := edge - 1.0
			if z > stream_fade_start:
				var sd := absf(z - stream_z(x))
				var arena_fade := _smoothstep(stream_fade_start, stream_fade_start + 5.0, z)
				if sd < 12.5:
					var valley := (1.0 - _smoothstep(STREAM_HALF_W + 1.0, 12.5, sd)) * arena_fade
					h = lerpf(h, STREAM_Y + 0.55, valley * 0.88)
					if sd < STREAM_HALF_W + 1.8:
						var bed := 1.0 - _smoothstep(STREAM_HALF_W * 0.45, STREAM_HALF_W + 1.8, sd)
						h = lerpf(h, STREAM_Y - 0.85, bed)
		"ridge":
			# Broad flat-crowned tactical ridge running east-west along z = 0, gentle fair slopes both sides.
			var z_prof := 1.0 - _smoothstep(_ridge_hd * 0.28, _ridge_hd * 1.95, absf(z))
			var x_taper := 1.0 - _smoothstep(half * 0.64, half * 1.12, absf(x))
			h = h * 0.55 + z_prof * x_taper * _ridge_h
			# Subtle low saddle along the road so the central approach reads carved & worn
			var road_dip := (1.0 - _smoothstep(1.8, 5.2, absf(x))) * z_prof * x_taper
			h -= road_dip * 0.45
		"ford":
			# Flat-ish meadow approaches leading to carved river channel along z = 0
			h = h * 0.52 + (0.65 if far > 0.0 else 0.0) * far
			var rz := stream_z(x)
			var sd := absf(z - rz)
			if sd < 14.0:
				var bank := 1.0 - _smoothstep(FORD_RIVER_HW + 1.2, 14.0, sd)
				h = lerpf(h, RIVER_Y + 0.72, bank * 0.86)
			if sd < FORD_RIVER_HW + 2.4:
				var bed := 1.0 - _smoothstep(FORD_RIVER_HW * 0.45, FORD_RIVER_HW + 2.4, sd)
				h = lerpf(h, RIVER_Y - 1.25, bed)
			# Raise shallow gravel ramps across the two flanking fords
			var fd := minf(absf(x + _ford_x), absf(x - _ford_x))
			if fd < _ford_hw + 3.2 and sd < FORD_RIVER_HW + 5.2:
				var fx_t := 1.0 - _smoothstep(_ford_hw - 0.8, _ford_hw + 3.2, fd)
				var fz_t := 1.0 - _smoothstep(FORD_RIVER_HW + 0.6, FORD_RIVER_HW + 5.2, sd)
				h = lerpf(h, RIVER_Y - 0.14, fx_t * fz_t * 0.94)
			# Smooth bridge deck elevation so soldiers walk cleanly ON the central bridge planks
			if absf(x) <= BRIDGE_HALF_W and sd <= BRIDGE_HALF_LEN:
				var t := clampf(z / (BRIDGE_HALF_LEN - 0.5), -1.0, 1.0)
				var arch := (1.0 - t * t) * 1.15
				var deck_y := RIVER_Y + 0.78 + arch
				var edge_blend := 1.0 - _smoothstep(BRIDGE_HALF_W - 0.35, BRIDGE_HALF_W + 0.1, absf(x))
				h = lerpf(h, deck_y, edge_blend)
		"wood":
			# Gentle forest rise under the west woods, open flat pasture on east clearing
			var wx := _wood_edge_x(z)
			var in_wood := _smoothstep(wx + 4.0, wx - 16.0, x)
			h = h * 0.62 + in_wood * 0.85
		"village":
			# Nearly flat drained crossroads plateau inside the hamlet so houses & walls seat cleanly
			var flat := 1.0 - _smoothstep(maxf(half, edge) * 0.62, maxf(half, edge) + 12.0, Vector2(x, nz).length())
			h = h * lerpf(1.0, 0.20, flat)
		"bridge":
			# Level meadow approaches rising slightly along both riverbanks overlooking the deep channel
			h = h * 0.48 + (0.65 if far > 0.0 else 0.0) * far
			var rz := stream_z(x)
			var sd := absf(z - rz)
			if sd < _bmap_river_hw + 9.5:
				var bank := 1.0 - _smoothstep(_bmap_river_hw + 1.1, _bmap_river_hw + 9.5, sd)
				h = lerpf(h, RIVER_Y + 0.85, bank * 0.88)
			if sd < _bmap_river_hw + 2.6:
				var bed := 1.0 - _smoothstep(_bmap_river_hw * 0.42, _bmap_river_hw + 2.6, sd)
				h = lerpf(h, RIVER_Y - 1.55, bed)
			# Shallow gravel ramp across the single far eastern ford
			var fd := absf(x - _bmap_ford_x)
			if fd < _bmap_ford_hw + 3.4 and sd < _bmap_river_hw + 5.6:
				var fx_t := 1.0 - _smoothstep(_bmap_ford_hw - 0.8, _bmap_ford_hw + 3.4, fd)
				var fz_t := 1.0 - _smoothstep(_bmap_river_hw + 0.6, _bmap_river_hw + 5.6, sd)
				h = lerpf(h, RIVER_Y - 0.14, fx_t * fz_t * 0.95)
			# Smooth stone bridge approach ramps & arched masonry deck
			var bx_d := absf(x - _bmap_bridge_x)
			if bx_d <= _bmap_bridge_hw + 1.8 and sd <= _bmap_bridge_hl + 4.5:
				var ramp_t := 1.0 - _smoothstep(_bmap_bridge_hl - 0.3, _bmap_bridge_hl + 4.5, sd)
				var bx_blend := 1.0 - _smoothstep(_bmap_bridge_hw - 0.3, _bmap_bridge_hw + 1.8, bx_d)
				h = lerpf(h, RIVER_Y + 0.85, ramp_t * bx_blend * 0.92)
			if bx_d <= _bmap_bridge_hw + 0.2 and sd <= _bmap_bridge_hl:
				var t := clampf(z / (_bmap_bridge_hl - 0.5), -1.0, 1.0)
				var arch := (1.0 - t * t) * 1.15
				var deck_y := RIVER_Y + 0.85 + arch
				var edge_blend := 1.0 - _smoothstep(_bmap_bridge_hw - 0.25, _bmap_bridge_hw + 0.15, bx_d)
				h = lerpf(h, deck_y, edge_blend)
		"hillfort":
			# Ancient turf-and-chalk ringwork: raised flat garth, steep earthen bank, shallow outer ditch
			var r := Vector2(x, nz).length()
			var flat_hf := 1.0 - _smoothstep(_hf_ditch_r + 3.0, _hf_ditch_r + 16.0, r)
			h = h * lerpf(1.0, 0.26, flat_hf)
			var gate := _hf_gate_factor(x, nz)
			# Rampart & ditch profile without gate cut
			var ring_h := 0.0
			if r <= _hf_r - _hf_hw:
				ring_h = _hf_inner_h
			elif r <= _hf_r:
				var t := _smoothstep(_hf_r - _hf_hw, _hf_r - 0.5, r)
				ring_h = lerpf(_hf_inner_h, _hf_bank_h, t)
			elif r <= _hf_ditch_r:
				var t := _smoothstep(_hf_r + 0.55, _hf_ditch_r - 0.6, r)
				ring_h = lerpf(_hf_bank_h, -_hf_ditch_d, t)
			elif r <= _hf_ditch_r + _hf_ditch_hw * 1.65:
				var t := _smoothstep(_hf_ditch_r + 0.5, _hf_ditch_r + _hf_ditch_hw * 1.65, r)
				ring_h = lerpf(-_hf_ditch_d, 0.0, t)
			# Smooth causeway profile through the 4 gateways
			var cause_h := _hf_inner_h * (1.0 - _smoothstep(_hf_r - _hf_hw, _hf_ditch_r + _hf_ditch_hw * 1.4, r))
			h += lerpf(ring_h, cause_h, gate)
		"sunken_road":
			# Deep east-west hollowway flanked by raised hedgerow banks, cut by 3 wide level gaps
			var az := absf(z)
			var flat_sr := 1.0 - _smoothstep(_sr_outer_z + 2.0, _sr_outer_z + 16.0, az)
			h = h * lerpf(1.0, 0.30, flat_sr)
			var gap := _sr_gap_factor(x)
			if az < _sr_outer_z + 1.5:
				var lane_t := 1.0 - _smoothstep(_sr_lane_hw - 0.5, _sr_lane_hw + 1.4, az)
				var rim_up := _smoothstep(_sr_lane_hw - 0.2, _sr_rim_z - 0.4, az)
				var rim_dn := 1.0 - _smoothstep(_sr_rim_z + 0.6, _sr_outer_z + 1.0, az)
				var bank_prof := -_sr_depth * lane_t + _sr_rim_h * (rim_up * rim_dn)
				# Inside gaps, ramp gently down from flat meadow to the sunken lane floor
				var gap_t := 1.0 - _smoothstep(_sr_lane_hw - 0.5, _sr_outer_z + 0.6, az)
				var gap_prof := -_sr_depth * gap_t
				h += lerpf(bank_prof, gap_prof, gap)
		"keep":
			# Razor-flat ground across the fortress footprint so masonry, stairs & ladders seat cleanly;
			# subtle dry outer ditch in front (skipping road & ladder approaches) and gentle knoll under keep.
			var flat_k := 1.0 - _smoothstep(maxf(half, edge) * 0.72, maxf(half, edge) + 14.0, Vector2(x, z).length())
			h = h * lerpf(1.0, 0.04, flat_k)
			var d_ditch_z := z - (_keep_wall_z + 8.4)
			if absf(x) < _keep_hw + 1.0 and absf(x) > _keep_gate_w * 0.75 and absf(d_ditch_z) < 2.6:
				var near_ladder := absf(absf(x) - (11.6 if size_name == "small" else (10.5 if size_name == "medium" else 12.0))) < 2.4
				if size_name == "large" and absf(absf(x) - 36.0) < 2.4:
					near_ladder = true
				if not near_ladder:
					var dt := 1.0 - _smoothstep(0.9, 2.6, absf(d_ditch_z))
					var xt := 1.0 - _smoothstep(_keep_hw - 2.0, _keep_hw + 1.0, absf(x))
					h -= 0.42 * dt * xt
			var dk := Vector2(x, z - _keep_donjon_z).length()
			if dk < 11.0:
				h += (1.0 - _smoothstep(5.0, 11.0, dk)) * 0.45
	# Gently sink extreme far corners of the terrain square below the mountain foothills
	var outer_r := Vector2(x, z).length()
	var sink_start := maxf(half, edge) + 86.0
	if outer_r > sink_start:
		var st := _smoothstep(sink_start, sink_start + 55.0, outer_r)
		h = lerpf(h, -3.5, st * 0.85)
	return h

static func _raw_water(x: float, z: float) -> float:
	if map == "ford":
		var rz := stream_z(x)
		var sd := absf(z - rz)
		if sd > FORD_RIVER_HW + 0.35:
			return 0.0
		# Central bridge is dry
		if absf(x) <= BRIDGE_HALF_W:
			return 0.0
		# Two wide shallow gravel fords
		if absf(x + _ford_x) <= _ford_hw or absf(x - _ford_x) <= _ford_hw:
			return 0.3
		return 1.0
	if map == "bridge":
		var rz := stream_z(x)
		var sd := absf(z - rz)
		if sd > _bmap_river_hw + 0.35:
			return 0.0
		# Single arched stone bridge west of center is dry
		if absf(x - _bmap_bridge_x) <= _bmap_bridge_hw:
			return 0.0
		# Single far shallow gravel ford on east flank
		if absf(x - _bmap_ford_x) <= _bmap_ford_hw:
			return 0.3
		return 1.0
	if map == "meadow":
		if z > edge - 0.5 and absf(z - stream_z(x)) < STREAM_HALF_W:
			var bc := _bridge_center()
			if absf(x - bc.x) < 2.6 and absf(z - bc.y) < 7.0:
				return 0.0
			return 1.0
	return 0.0

static func _raw_wood(x: float, z: float) -> float:
	if map == "wood":
		# Keep the fighting-line road edge clear; dense woods across -x flank (symmetric in z)
		if absf(x - road_x(z)) < 2.8:
			return 0.0
		var wx := _wood_edge_x(z)
		return _smoothstep(wx + 2.0, wx - 4.8, x)
	if map == "sunken_road":
		# Dense hawthorn hedgerows along both north & south rims outside the 3 crossing gaps
		if absf(x) > half + 2.5:
			return 0.0
		var az := absf(z)
		var band_in := _sr_lane_hw + 0.45
		var band_out := _sr_rim_z + 1.55
		if az < band_in or az > band_out:
			return 0.0
		if absf(x) < _sr_c_gap + 0.4:
			return 0.0
		if minf(absf(x + _sr_s_gap_x), absf(x - _sr_s_gap_x)) < _sr_s_gap + 0.4:
			return 0.0
		var rim_fade := _smoothstep(band_in, band_in + 0.85, az) * (1.0 - _smoothstep(band_out - 0.85, band_out, az))
		return rim_fade * 0.92
	if map == "ridge" or map == "hillfort" or map == "keep":
		# Light decorative flank copses only near extreme left/right borders
		if absf(x) > half * 0.88 and absf(z) < edge * 0.9:
			return _smoothstep(half * 0.88, half * 1.02, absf(x)) * 0.65
		return 0.0
	return 0.0

static func _raw_solid(x: float, z: float) -> bool:
	if map == "village":
		for h: Dictionary in _houses:
			var hw := float(h.w) * 0.5
			var hd := float(h.d) * 0.5
			# Account for rotated houses (yaw ~= PI/2 swaps w and d)
			var rot_swap := absf(sin(float(h.yaw))) > 0.7
			var rx := hd if rot_swap else hw
			var rz := hw if rot_swap else hd
			if absf(x - float(h.x)) <= rx and absf(z - float(h.z)) <= rz:
				return true
		for w: Dictionary in _walls:
			if absf(x - float(w.x)) <= float(w.w) * 0.5 + 0.25 and absf(z - float(w.z)) <= float(w.d) * 0.5 + 0.25:
				return true
	if map == "keep":
		if absf(x) <= _keep_donjon_w * 0.5 + 0.35 and absf(z - _keep_donjon_z) <= _keep_donjon_d * 0.5 + 0.35:
			return true
	return false

static func _bake_grid() -> void:
	# Height grid covering the whole world mesh span
	_h_span = maxf(half, edge) + 114.0
	_h_step = 2.0 if size_name == "small" else (2.2 if size_name == "medium" else 2.5)
	_h_nx = int(ceil(_h_span * 2.0 / _h_step)) + 1
	_h_span = float(_h_nx - 1) * _h_step * 0.5
	_h_grid.resize(_h_nx * _h_nx)
	for i in _h_nx:
		var x := -_h_span + float(i) * _h_step
		var col := i * _h_nx
		for j in _h_nx:
			var z := -_h_span + float(j) * _h_step
			_h_grid[col + j] = _raw_ground(x, z)

	# Crisp 1.0 m rule grids inside arena + margin
	_r_half = half + 16.0
	_r_edge = edge + 16.0
	_r_step = 1.0
	_r_nx = int(round(_r_half * 2.0 / _r_step)) + 1
	_r_nz = int(round(_r_edge * 2.0 / _r_step)) + 1
	var total := _r_nx * _r_nz
	_wood_grid.resize(total)
	_water_grid.resize(total)
	_solid_grid.resize(total)
	_shut_grid.resize(total)
	for i in _r_nx:
		var x := -_r_half + float(i) * _r_step
		var col := i * _r_nz
		for j in _r_nz:
			var z := -_r_edge + float(j) * _r_step
			_wood_grid[col + j] = _raw_wood(x, z)
			_water_grid[col + j] = _raw_water(x, z)
			_solid_grid[col + j] = 1 if _raw_solid(x, z) else 0
			_shut_grid[col + j] = 1 if _solid_grid[col + j] or _water_grid[col + j] > 0.9 else 0

	_grid_ready = true

# ---------------------------------------------------------------- lifecycle
func _ready() -> void:
	_build_world()

func _build_world() -> void:
	if not _explicit_choice:
		_noise_seed = randi()
		_copse_seed = randi()
	_apply_noise_seeds()
	_configure_layout()
	_bake_grid()
	if not Men.on:                     # nobody is watching, and the rules are all in the grid
		set_process(false)
		return
	Quality.ready()
	get_viewport().size_changed.connect(_resized)
	_setup_environment()
	_start_wear()
	Gore.start(half, edge)
	_land_and_fields()
	if _has_river():
		add_child(Terrain.stream())
	Buildings.raise(self)
	_build_foliage()
	Mason.ready()
	Rocks.ready()
	for m: ShaderMaterial in [Mason.skin, Rocks.look]:
		Gore.tell(m)
	_build_grass()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_refine()

const OPEN_AIR := 1.35                 # how wide the eye stands open in daylight
static var gaze := Vector3.ZERO        # what the camera is looking at
var _air: Environment

# under trees it opens wider, and what light there is there has come through leaves
func _adapt(delta: float) -> void:
	var lens := get_viewport().get_camera_3d()
	var dark := 0.0
	if map == "wood" and lens != null:
		dark = (wood(gaze.x, gaze.z) + wood(lens.global_position.x, lens.global_position.z)) * 0.5
	var t := 1.0 - exp(-delta * 1.1)
	_air.tonemap_exposure = lerpf(_air.tonemap_exposure, OPEN_AIR * (1.0 + 0.85 * dark), t)
	_air.ambient_light_sky_contribution = lerpf(_air.ambient_light_sky_contribution, 1.0 - 0.6 * dark, t)

func _setup_environment() -> void:
	var env := Environment.new()
	_air = env
	env.background_mode = Environment.BG_SKY
	env.sky = Terrain.sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.ambient_light_color = Color(0.62, 0.66, 0.50)

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = OPEN_AIR
	env.tonemap_agx_contrast = 1.5
	env.tonemap_agx_white = 9.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06

	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 1.8
	env.ssao_light_affect = 0.15

	# flames and the sun on a helmet spill over a little, as they do in a lens
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = 0.7
	env.glow_strength = 0.9
	env.glow_hdr_threshold = 2.0

	# air between here and there, the colour of the sky behind it
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.62, 0.70, 0.80)
	env.fog_light_energy = 0.62
	env.fog_density = 0.0006
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.10

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# an afternoon sun from the side, where the photographed sky has it
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43.0, -125.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 2.7
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.6     # more than this eats holes in the shadows of arms and legs
	add_child(sun)
	_sun = sun

# how good a picture (quality.gd), and what is taken off it when the card is late
var _sun: DirectionalLight3D
var _fine := -1
var _perf_acc := 0.0
var _perf_frames := 0
var _perf_card := 0.0          # milliseconds the graphics card worked
var _perf_scale := 1.0
var _perf_late := 0            # how often in a row the least it can be asked for was still too much

func _refine() -> void:
	_fine = Quality.version
	Quality.screen(get_viewport())
	Quality.air(_air)
	Quality.sun(_sun)
	Trees.refine(get_tree())
	Herbs.refine(get_tree())
	Terrain.refine()
	Air.refine()
	_perf_late = 0
	_coarsen(1.0)

# fewer points to work out, and fewer blades of grass
func _coarsen(to: float) -> void:
	_perf_scale = to
	for patch in _grass:
		patch.multimesh.visible_instance_count = int(patch.multimesh.instance_count * Quality.GRASS[Quality.level] * clampf((to - 0.7) / 0.3, 0.35, 1.0))
	var vp := get_viewport()
	var points := Quality.scale(get_window().size) * to
	if Quality.SMOOTH[Quality.level]:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if points < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = points

func _resized() -> void:
	_coarsen(_perf_scale)

func _process(delta: float) -> void:
	_tread()
	_adapt(delta)
	if _dug != Works.version or _pitched != _camps.size():
		_mark()
	if _fine != Quality.version:
		_refine()
	# Adaptive FSR safety valve: stays at the full picture unless sustained FPS dips under 50.
	if delta <= 0.0 or delta > 0.25:
		return
	_perf_acc += delta
	_perf_frames += 1
	_perf_card += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if _perf_acc < 1.5:
		return
	var fps := float(_perf_frames) / _perf_acc
	var card := _perf_card / _perf_frames          # 0 where it cannot be told
	_perf_acc = 0.0
	_perf_frames = 0
	_perf_card = 0.0
	# the men's thinking takes as long however they are drawn: only what the card is late with is worth a poorer picture
	if fps < 50.0 and (card <= 0.0 or card > 13.0):
		if _perf_scale > 0.751:
			_coarsen(maxf(0.75, _perf_scale - 0.1))
		elif not Quality.chosen and Quality.level > Quality.LOW:
			_perf_late += 1
			if _perf_late > 1:
				Quality.ease_off()
	elif fps > 58.0:
		_perf_late = 0
		if _perf_scale < 0.999:
			_coarsen(minf(1.0, _perf_scale + 0.05))

func _land_and_fields() -> void:
	_looks = Terrain.plan(_wear)
	var land := MeshInstance3D.new()
	land.mesh = Terrain.mesh()
	land.material_override = Terrain.ground_material(_looks)
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	_land = land

func _build_foliage() -> void:
	Planting.plant(self)
	Herbs.plant(self, _looks)

# ---------------------------------------------------------------- grass, and what the battle does to it
const WEAR_CELL := 0.5
var _wear: ImageTexture        # how trodden each half metre of the field is, and how deep inside a ditch it lies
var _wear_img: Image
var _wear_px := PackedByteArray()
var _wear_nx := 0
var _wear_nz := 0
var _wear_at := 0.0
var _dice := RandomNumberGenerator.new()       # its own, so marks in the grass disturb nobody's
var _looks := {}               # what the ground and the grass are told of this field
var _grass: Array[MultiMeshInstance3D] = []

func _start_wear() -> void:
	_camps.clear()
	_wear_nx = int(half * 2.0 / WEAR_CELL)
	_wear_nz = int(edge * 2.0 / WEAR_CELL)
	_wear_px.resize(_wear_nx * _wear_nz * 2)
	_wear_img = Image.create_from_data(_wear_nz, _wear_nx, false, Image.FORMAT_RG8, _wear_px)
	_wear = ImageTexture.create_from_image(_wear_img)

# five times a second every man leaves his mark, a horse twice that
func _tread() -> void:
	var game := get_parent()
	var clock: float = game.clock
	if clock - _wear_at < 0.2:
		return
	_wear_at = clock
	for u: Unit in game.men:
		if not u.alive():
			continue
		var i := int((u.position.x + half + _dice.randf_range(-0.4, 0.4)) / WEAR_CELL)
		var j := int((u.position.z + edge + _dice.randf_range(-0.4, 0.4)) / WEAR_CELL)
		if i < 0 or j < 0 or i >= _wear_nx or j >= _wear_nz:
			continue
		var at := (i * _wear_nz + j) * 2
		var press := (16 if u._gait > 0.25 else 4) * (2 if u.mounted else 1)
		_wear_px[at] = mini(255, _wear_px[at] + press)
	_wear_img.set_data(_wear_nz, _wear_nx, false, Image.FORMAT_RG8, _wear_px)
	_wear.update(_wear_img)

# Tents and works have worn the ground about them, and a ditch is a hole: the turf ends at its lip. That is kept as metres
# inside it, 128 on the lip itself. While the armies are still being drawn up all of it can be moved or taken away again,
# and then the marks are made anew; once somebody has set foot on the field they stay.
static var _camps := []        # [tent, metres it has worn about it, how much]
var _pitched := 0              # how many of them have left their mark
var _dug := 0
var _holes := false
var _worn := {}                # and which works have
var _land: MeshInstance3D

static func trample(tent: Node3D, wide: float, press: float) -> void:
	_camps.append([tent, wide, press])

func _mark() -> void:
	_dug = Works.version
	var works := {}
	for p: Dictionary in Works.pieces:
		if p.type != "caltrops":
			works["%s %.1f %.1f %.2f %.2f %.1f %s" % [p.type, p.x, p.z, p.along.x, p.along.y, p.half, p.broken]] = p
	var stands := func(c: Array) -> bool: return is_instance_valid(c[0]) and not c[0].is_queued_for_deletion()
	if _wear_at == 0.0 and not (works.has_all(_worn.keys()) and _camps.all(stands)):
		_wear_px.fill(0)
		_worn.clear()
		_camps = _camps.filter(stands)
		_pitched = 0
	for c: Array in _camps.slice(_pitched):
		var at: Vector3 = c[0].position
		var wide: float = c[1]
		for i in range(maxi(0, int((at.x - wide + half) / WEAR_CELL)), mini(_wear_nx, int((at.x + wide + half) / WEAR_CELL) + 1)):
			for j in range(maxi(0, int((at.z - wide + edge) / WEAR_CELL)), mini(_wear_nz, int((at.z + wide + edge) / WEAR_CELL) + 1)):
				var d := Vector2((i + 0.5) * WEAR_CELL - half - at.x, (j + 0.5) * WEAR_CELL - edge - at.z).length() / wide
				var k := (i * _wear_nz + j) * 2
				_wear_px[k] = maxi(_wear_px[k], int(255.0 * c[2] * smoothstep(1.0, 0.35, d) * (0.65 + 0.35 * _uneven(i, j))))
	_pitched = _camps.size()
	for key: String in works:
		if _worn.has(key):
			continue
		_worn[key] = true
		var p: Dictionary = works[key]
		var hole: bool = p.type == "ditch"
		if hole and not _holes:
			_holes = true
			Terrain.dug(_land.material_override)
		var press := 0.55 if p.broken else (0.20 if p.type == "mantlet" else 0.32)
		var near := 2.6 if p.broken else 1.3
		var far: float = p.half + p.deep + 3.0
		for i in range(maxi(0, int((p.x - far + half) / WEAR_CELL)), mini(_wear_nx, int((p.x + far + half) / WEAR_CELL) + 1)):
			for j in range(maxi(0, int((p.z - far + edge) / WEAR_CELL)), mini(_wear_nz, int((p.z + far + edge) / WEAR_CELL) + 1)):
				var d := Vector2((i + 0.5) * WEAR_CELL - half - p.x, (j + 0.5) * WEAR_CELL - edge - p.z)
				var home := d.dot(p.across)
				var in_ := minf(p.half - absf(d.dot(p.along)), p.deep - absf(home) + (0.12 if home > 0.0 else 0.0))
				var at := (i * _wear_nz + j) * 2
				var worn := clampf(1.0 + in_ / near, 0.0, 1.0)
				_wear_px[at] = maxi(_wear_px[at], int(255.0 * press * worn * (0.55 + 0.45 * _uneven(i, j))))
				if hole:
					_wear_px[at + 1] = maxi(_wear_px[at + 1], clampi(int(128.0 + in_ * 64.0), 0, 255))
	_wear_img.set_data(_wear_nz, _wear_nx, false, Image.FORMAT_RG8, _wear_px)
	_wear.update(_wear_img)

static func _uneven(i: int, j: int) -> float:
	return fposmod(sin(i * 12.99 + j * 78.23) * 43758.5, 1.0)

func _build_grass() -> void:
	_grass = Terrain.grass(_looks)
	for patch in _grass:
		add_child(patch)
