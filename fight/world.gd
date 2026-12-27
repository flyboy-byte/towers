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
	var h := hills.get_noise_2d(x, nz) * ((1.8 if map == "meadow" else 1.1) + far * 9.5)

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

	_setup_environment()
	_land_and_fields()
	_build_road_ribbon()
	if map == "village" or map == "sunken_road":
		_build_cross_road()
	if map == "bridge":
		_build_ford_tracks()
	if _has_river():
		_build_stream()
		if map == "bridge":
			_build_stone_bridge()
		else:
			_build_bridge()
	if map == "ford" or map == "bridge":
		_build_ford_markers()
	if map == "meadow":
		_build_farmstead(_farm_pos)
		_build_hay_outpost(_barn_pos)
		_build_ruin(_ruin_pos)
	elif map == "ridge":
		_build_ridge_cairns()
	elif map == "village":
		_build_village()
	elif map == "hillfort":
		_build_hillfort_works()
	elif map == "sunken_road":
		_build_sunken_road_markers()
	elif map == "keep":
		_build_keep_donjon()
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
	env.fog_depth_begin = 48.0 if size_name == "small" else (62.0 if size_name == "medium" else 78.0)
	env.fog_depth_end = 240.0 if size_name == "small" else (275.0 if size_name == "medium" else 315.0)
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
	sun.directional_shadow_max_distance = 55.0 if size_name == "small" else (68.0 if size_name == "medium" else 82.0)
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

# ---------------------------------------------------------------- terrain
func _land_and_fields() -> void:
	var patch := FastNoiseLite.new()
	patch.seed = _noise_seed + 17
	patch.noise_type = FastNoiseLite.TYPE_CELLULAR
	patch.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	patch.frequency = 0.032

	var macro := FastNoiseLite.new()
	macro.seed = _noise_seed + 31
	macro.frequency = 0.015

	var grain := FastNoiseLite.new()
	grain.seed = _noise_seed + 53
	grain.frequency = 0.22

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
	var ridge_grass := Color(0.38, 0.37, 0.16)
	var bank_grass := Color(0.14, 0.27, 0.10)
	var mud_col := Color(0.24, 0.19, 0.13)
	var bed_col := Color(0.20, 0.18, 0.14)
	var ford_gravel := Color(0.54, 0.48, 0.34)
	var forest_floor := Color(0.12, 0.19, 0.08)
	var plaza_col := Color(0.35, 0.28, 0.19)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var cells := 130 if size_name == "small" else (140 if size_name == "medium" else 150)
	var half_span := maxf(half, edge) + 112.0
	var size := half_span * 2.0 / float(cells)
	var stride := cells + 1

	var heights := PackedFloat32Array()
	heights.resize(stride * stride)
	for i in stride:
		var x := i * size - half_span
		for j in stride:
			var z := j * size - half_span
			heights[i * stride + j] = ground(x, z)

	var _cell_color := func(cx: float, cz: float, ch: float, slope: float) -> Color:
		var nz := cz if map == "meadow" else absf(cz)
		var pidx := clampi(int((patch.get_noise_2d(cx, nz) + 1.0) * 3.0), 0, 5)
		var c: Color = palette[pidx]
		if pidx == 3 or pidx == 5:
			var angle := float(pidx) * 0.8 + macro.get_noise_2d(cx * 0.3, nz * 0.3) * 0.5
			var furrow := sin((cx * cos(angle) + nz * sin(angle)) * 1.45)
			c = c.darkened(maxf(0.0, -furrow) * 0.14).lightened(maxf(0.0, furrow) * 0.06)
		var arena_d := maxf(absf(cx) / (half + 4.0), absf(cz) / (edge + 1.0))
		if arena_d < 1.0 and (pidx == 5 or pidx == 3):
			c = c.lerp(Color(0.22, 0.33, 0.10), 0.62)
		var g := grain.get_noise_2d(cx, nz)
		c = c.lightened(g * 0.05) if g > 0.0 else c.darkened(-g * 0.06)

		# Map-specific ground coloring cues so tactics read immediately from the sky
		if map == "ridge":
			var ridge_t := (1.0 - _smoothstep(_ridge_hd * 0.25, _ridge_hd * 1.2, absf(cz))) * (1.0 - _smoothstep(half * 0.65, half * 1.02, absf(cx)))
			c = c.lerp(ridge_grass, ridge_t * 0.58)
		elif map == "wood":
			var wt := _smoothstep(_wood_edge_x(cz) + 2.5, _wood_edge_x(cz) - 5.0, cx)
			c = c.lerp(forest_floor, wt * 0.84)
		elif map == "village":
			var ns := 1.0 - _smoothstep(2.8, 5.2, absf(cx))
			var ew := 1.0 - _smoothstep(2.6, 5.0, absf(cz))
			var plaza := 1.0 - _smoothstep(5.5, 9.5, Vector2(cx, cz).length())
			c = c.lerp(plaza_col, maxf(maxf(ns, ew), plaza) * 0.52)
		elif map == "hillfort":
			var r_hf := Vector2(cx, cz).length()
			var gate_hf := _hf_gate_factor(cx, cz)
			var ditch_t := (1.0 - _smoothstep(0.6, _hf_ditch_hw * 1.15, absf(r_hf - _hf_ditch_r))) * (1.0 - gate_hf)
			var crown_t := (1.0 - _smoothstep(0.5, _hf_hw * 0.95, absf(r_hf - _hf_r))) * (1.0 - gate_hf)
			var garth_t := 1.0 - _smoothstep(_hf_r - _hf_hw * 1.1, _hf_r - 0.5, r_hf)
			c = c.lerp(Color(0.16, 0.23, 0.10), ditch_t * 0.62)
			c = c.lerp(Color(0.42, 0.40, 0.19), crown_t * 0.52)
			c = c.lerp(Color(0.28, 0.35, 0.13), garth_t * 0.36)
			# Exposed pale chalk/subsoil streaks on steep earthen scarp
			if r_hf > _hf_r - 0.5 and r_hf < _hf_ditch_r + 1.0 and gate_hf < 0.7:
				c = c.lerp(Color(0.55, 0.51, 0.40), _smoothstep(0.20, 0.48, slope) * 0.68)
		elif map == "sunken_road":
			var az_sr := absf(cz)
			var gap_sr := _sr_gap_factor(cx)
			var lane_c := 1.0 - _smoothstep(_sr_lane_hw - 0.6, _sr_lane_hw + 0.8, az_sr)
			var hedge_c := (1.0 - _smoothstep(0.5, 2.0, absf(az_sr - _sr_rim_z))) * (1.0 - gap_sr)
			c = c.lerp(mud_col, lane_c * 0.82)
			c = c.lerp(forest_floor, hedge_c * 0.78)
			if az_sr > _sr_lane_hw - 0.4 and az_sr < _sr_rim_z + 0.5 and gap_sr < 0.65:
				c = c.lerp(Color(0.46, 0.39, 0.26), _smoothstep(0.22, 0.52, slope) * 0.72)
		elif map == "keep":
			if absf(cx) < _keep_hw - 0.5 and cz < _keep_wall_z - 0.5 and cz > _keep_donjon_z - 4.0:
				var edge_x := 1.0 - _smoothstep(_keep_hw - 3.5, _keep_hw - 0.5, absf(cx))
				c = c.lerp(Color(0.40, 0.37, 0.31), edge_x * 0.72)
			elif absf(cx) < _keep_hw + 1.0 and absf(cz - (_keep_wall_z + 8.4)) < 2.8 and absf(cx) > _keep_gate_w * 0.75:
				var dt := 1.0 - _smoothstep(0.8, 2.8, absf(cz - (_keep_wall_z + 8.4)))
				c = c.lerp(Color(0.23, 0.19, 0.13), dt * 0.55)

		var rock_t := _smoothstep(0.36 if map == "ridge" else 0.26, 0.66 if map == "ridge" else 0.58, slope)
		var rc := rock_col.lerp(rock_warm, clampf(macro.get_noise_2d(cx, nz) * 0.5 + 0.5, 0.0, 1.0))
		c = c.lerp(rc, rock_t * 0.88)
		c = c.lerp(heather_col, _smoothstep(3.0, 8.5, ch) * 0.48)
		c = c.lerp(rock_col, _smoothstep(7.5, 11.5, ch) * 0.55)

		if map == "meadow" and cz > edge - 1.0:
			var sd := absf(cz - stream_z(cx))
			if sd < 9.5:
				c = c.lerp(bank_grass, (1.0 - _smoothstep(STREAM_HALF_W + 1.0, 9.5, sd)) * 0.65)
			if sd < STREAM_HALF_W + 2.2:
				c = c.lerp(mud_col, (1.0 - _smoothstep(STREAM_HALF_W - 0.3, STREAM_HALF_W + 2.2, sd)) * 0.92)
			if sd < STREAM_HALF_W:
				c = c.lerp(bed_col, (1.0 - _smoothstep(0.0, STREAM_HALF_W, sd)) * 0.75)
		elif map == "ford" or map == "bridge":
			var rhw := _river_hw()
			var sd := absf(cz - stream_z(cx))
			if sd < rhw + 6.8:
				c = c.lerp(bank_grass, (1.0 - _smoothstep(rhw + 1.0, rhw + 6.8, sd)) * 0.68)
			if sd < rhw + 2.6:
				c = c.lerp(mud_col, (1.0 - _smoothstep(rhw - 0.3, rhw + 2.6, sd)) * 0.9)
			if sd < rhw:
				c = c.lerp(bed_col, (1.0 - _smoothstep(0.0, rhw, sd)) * 0.78)
			var fd := minf(absf(cx + _ford_x), absf(cx - _ford_x)) if map == "ford" else absf(cx - _bmap_ford_x)
			var fhw := _ford_hw if map == "ford" else _bmap_ford_hw
			if fd < fhw + 2.6 and sd < rhw + 4.0:
				var ft := (1.0 - _smoothstep(fhw - 0.6, fhw + 2.6, fd)) * (1.0 - _smoothstep(rhw + 0.5, rhw + 4.0, sd))
				c = c.lerp(ford_gravel, ft * 0.92)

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

# ---------------------------------------------------------------- roads & water
func _build_road_ribbon() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_bridge := _has_river()
	var bc := _bridge_center()
	var z_span := edge + 108.0
	var segs := 280 if (map == "ridge" or map == "sunken_road") else 180
	var offsets := [-2.35, -1.65, -0.82, 0.0, 0.82, 1.65, 2.35]
	var base_lift := 0.055 if (map == "ridge" or map == "hillfort") else 0.0
	var lifts := [0.02, 0.03, 0.03, 0.035, 0.03, 0.03, 0.02] if map == "keep" else [-0.02 + base_lift, 0.05 + base_lift, 0.025 + base_lift, 0.06 + base_lift, 0.025 + base_lift, 0.05 + base_lift, -0.02 + base_lift]
	var cols := [
		Color(0.32, 0.30, 0.27),
		Color(0.45, 0.42, 0.37),
		Color(0.38, 0.36, 0.32),
		Color(0.50, 0.46, 0.40),
		Color(0.38, 0.36, 0.32),
		Color(0.45, 0.42, 0.37),
		Color(0.32, 0.30, 0.27),
	] if map == "keep" else [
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
	var w_scale := 1.45 if map == "village" else 1.0
	for s in segs:
		var za := lerpf(-z_span, z_span, float(s) / segs)
		var zb := lerpf(-z_span, z_span, float(s + 1) / segs)
		var zm := (za + zb) * 0.5
		if has_bridge and absf(zm - bc.y) < ((_bmap_bridge_hl - 0.4) if map == "bridge" else (BRIDGE_HALF_LEN - 0.8 if map == "ford" else 5.1)):
			continue
		if map == "hillfort" and absf(zm) < _hf_r - _hf_hw * 0.9:
			continue
		if map == "sunken_road" and absf(zm) < _sr_lane_hw - 0.55:
			continue
		if map == "keep" and zm < _keep_donjon_z + 1.5:
			continue
		var xa := road_x(za)
		var xb := road_x(zb)
		var dir := Vector2(xb - xa, zb - za).normalized()
		var side := Vector2(dir.y, -dir.x)
		for k in offsets.size() - 1:
			var o0: float = offsets[k] * w_scale
			var o1: float = offsets[k + 1] * w_scale
			var l0: float = lifts[k]
			var l1: float = lifts[k + 1]
			var tint := noise.get_noise_2d(xa, za) * 0.07
			var c0: Color = cols[k].lightened(maxf(0.0, tint)).darkened(maxf(0.0, -tint))
			var c1: Color = cols[k + 1].lightened(maxf(0.0, tint)).darkened(maxf(0.0, -tint))
			var p00 := Vector2(xa, za) + side * o0
			var p10 := Vector2(xa, za) + side * o1
			var p01 := Vector2(xb, zb) + side * o0
			var p11 := Vector2(xb, zb) + side * o1
			st.set_color(c0); st.add_vertex(Vector3(p00.x, ground(p00.x, p00.y) + l0, p00.y))
			st.set_color(c1); st.add_vertex(Vector3(p10.x, ground(p10.x, p10.y) + l1, p10.y))
			st.set_color(c0); st.add_vertex(Vector3(p01.x, ground(p01.x, p01.y) + l0, p01.y))
			st.set_color(c1); st.add_vertex(Vector3(p10.x, ground(p10.x, p10.y) + l1, p10.y))
			st.set_color(c1); st.add_vertex(Vector3(p11.x, ground(p11.x, p11.y) + l1, p11.y))
			st.set_color(c0); st.add_vertex(Vector3(p01.x, ground(p01.x, p01.y) + l0, p01.y))
	st.generate_normals()
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	road.material_override = _make_vcol_mat(0.95, 0.08)
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(road)

# East-west market lane (village) or worn hollowway floor (sunken_road)
func _build_cross_road() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_span := half + 95.0
	var segs := 140
	var hw := (_sr_lane_hw - 0.25) if map == "sunken_road" else 3.2
	var offsets := [-hw, -hw * 0.62, -hw * 0.28, 0.0, hw * 0.28, hw * 0.62, hw]
	var lifts := [-0.01, 0.045, 0.025, 0.06, 0.025, 0.045, -0.01]
	var cols := [
		Color(0.20, 0.14, 0.08),
		Color(0.32, 0.24, 0.14),
		Color(0.24, 0.17, 0.10),
		Color(0.41, 0.31, 0.18),
		Color(0.24, 0.17, 0.10),
		Color(0.32, 0.24, 0.14),
		Color(0.20, 0.14, 0.08),
	] if map == "sunken_road" else [
		Color(0.22, 0.16, 0.09),
		Color(0.36, 0.27, 0.16),
		Color(0.28, 0.20, 0.11),
		Color(0.45, 0.35, 0.21),
		Color(0.28, 0.20, 0.11),
		Color(0.36, 0.27, 0.16),
		Color(0.22, 0.16, 0.09),
	]
	for s in segs:
		var xa := lerpf(-x_span, x_span, float(s) / segs)
		var xb := lerpf(-x_span, x_span, float(s + 1) / segs)
		for k in offsets.size() - 1:
			var o0: float = offsets[k]
			var o1: float = offsets[k + 1]
			var l0: float = lifts[k]
			var l1: float = lifts[k + 1]
			var c0: Color = cols[k]
			var c1: Color = cols[k + 1]
			st.set_color(c0); st.add_vertex(Vector3(xa, ground(xa, o0) + l0, o0))
			st.set_color(c0); st.add_vertex(Vector3(xb, ground(xb, o0) + l0, o0))
			st.set_color(c1); st.add_vertex(Vector3(xa, ground(xa, o1) + l1, o1))
			st.set_color(c0); st.add_vertex(Vector3(xb, ground(xb, o0) + l0, o0))
			st.set_color(c1); st.add_vertex(Vector3(xb, ground(xb, o1) + l1, o1))
			st.set_color(c1); st.add_vertex(Vector3(xa, ground(xa, o1) + l1, o1))
	st.generate_normals()
	var lane := MeshInstance3D.new()
	lane.mesh = st.commit()
	lane.material_override = _make_vcol_mat(0.95, 0.08)
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lane)

# Branching dirt cart tracks from the main road to the far eastern ford (bridge map)
func _build_ford_tracks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := _bmap_bridge_x
	var x1 := _bmap_ford_x
	var z_start := _bmap_bridge_hl + 8.5
	var z_end := _bmap_river_hw + 0.55
	var segs := 32
	var offsets := [-1.95, -1.15, -0.45, 0.0, 0.45, 1.15, 1.95]
	var lifts := [-0.03, 0.035, 0.02, 0.045, 0.02, 0.035, -0.03]
	var cols := [
		Color(0.24, 0.21, 0.11),
		Color(0.36, 0.27, 0.16),
		Color(0.29, 0.21, 0.12),
		Color(0.45, 0.35, 0.21),
		Color(0.29, 0.21, 0.12),
		Color(0.36, 0.27, 0.16),
		Color(0.24, 0.21, 0.11),
	]
	for sz in [-1.0, 1.0]:
		for s in segs:
			var ta := float(s) / segs
			var tb := float(s + 1) / segs
			var pa := Vector2(lerpf(x0, x1, ta), sz * (lerpf(z_start, z_end, _smoothstep(0.0, 1.0, ta)) + sin(ta * PI) * 2.2))
			var pb := Vector2(lerpf(x0, x1, tb), sz * (lerpf(z_start, z_end, _smoothstep(0.0, 1.0, tb)) + sin(tb * PI) * 2.2))
			var dir := (pb - pa).normalized()
			var side := Vector2(dir.y, -dir.x)
			# Taper width and height smoothly into main road and ford gravel at both ends
			var ea := minf(_smoothstep(0.0, 0.12, ta), 1.0 - _smoothstep(0.84, 1.0, ta))
			var eb := minf(_smoothstep(0.0, 0.12, tb), 1.0 - _smoothstep(0.84, 1.0, tb))
			var wa := lerpf(0.68, 1.0, ea)
			var wb := lerpf(0.68, 1.0, eb)
			var ya_fade := lerpf(-0.04, 0.0, ea)
			var yb_fade := lerpf(-0.04, 0.0, eb)
			for k in offsets.size() - 1:
				var o0: float = offsets[k]
				var o1: float = offsets[k + 1]
				var l0: float = lifts[k]
				var l1: float = lifts[k + 1]
				var p00 := pa + side * (o0 * wa)
				var p10 := pa + side * (o1 * wa)
				var p01 := pb + side * (o0 * wb)
				var p11 := pb + side * (o1 * wb)
				st.set_color(cols[k]); st.add_vertex(Vector3(p00.x, ground(p00.x, p00.y) + l0 + ya_fade, p00.y))
				st.set_color(cols[k + 1]); st.add_vertex(Vector3(p10.x, ground(p10.x, p10.y) + l1 + ya_fade, p10.y))
				st.set_color(cols[k]); st.add_vertex(Vector3(p01.x, ground(p01.x, p01.y) + l0 + yb_fade, p01.y))
				st.set_color(cols[k + 1]); st.add_vertex(Vector3(p10.x, ground(p10.x, p10.y) + l1 + ya_fade, p10.y))
				st.set_color(cols[k + 1]); st.add_vertex(Vector3(p11.x, ground(p11.x, p11.y) + l1 + yb_fade, p11.y))
				st.set_color(cols[k]); st.add_vertex(Vector3(p01.x, ground(p01.x, p01.y) + l0 + yb_fade, p01.y))
	st.generate_normals()
	var tracks := MeshInstance3D.new()
	tracks.mesh = st.commit()
	tracks.material_override = _make_vcol_mat(0.95, 0.08)
	tracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracks)

func _build_stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 140 if size_name == "small" else 160
	var x_span := half + 112.0
	var river_hw := _river_hw()
	var water_y := _river_y()
	var hw := river_hw + 1.15
	for i in segs:
		var xa := lerpf(-x_span, x_span, float(i) / segs)
		var xb := lerpf(-x_span, x_span, float(i + 1) / segs)
		var za := stream_z(xa)
		var zb := stream_z(xb)
		var u0 := float(i) / segs * 24.0
		var u1 := float(i + 1) / segs * 24.0
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(Vector3(xa, water_y, za - hw))
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(Vector3(xb, water_y, zb - hw))
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(Vector3(xa, water_y, za + hw))
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(Vector3(xb, water_y, zb - hw))
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(Vector3(xb, water_y, zb + hw))
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(Vector3(xa, water_y, za + hw))

	var sh := Shader.new()
	if map == "ford" or map == "bridge":
		sh.code = """
shader_type spatial;
render_mode blend_mix, specular_schlick_ggx, cull_back;

uniform vec3 shallow_col : source_color = vec3(0.32, 0.50, 0.44);
uniform vec3 deep_col : source_color = vec3(0.07, 0.21, 0.31);
uniform vec3 sky_tint : source_color = vec3(0.55, 0.72, 0.88);
uniform float ford_x = 16.8;
uniform float ford_hw = 4.2;
uniform float x_span = 142.0;
uniform float two_fords = 1.0;

void fragment() {
	float wx = (UV.x / 24.0 * 2.0 - 1.0) * x_span;
	float edge = abs(UV.y - 0.5) * 2.0;
	float fd = mix(abs(wx - ford_x), min(abs(wx + ford_x), abs(wx - ford_x)), two_fords);
	float is_ford = 1.0 - smoothstep(ford_hw - 1.0, ford_hw + 1.0, fd);
	float w1 = sin(UV.x * 5.2 + UV.y * 9.0 + TIME * 2.1);
	float w2 = cos(UV.x * 8.4 - UV.y * 6.5 + TIME * 1.65);
	float ripple = (w1 + w2) * 0.5;
	vec3 col = mix(deep_col, shallow_col, max(smoothstep(0.2, 0.92, edge), is_ford * 0.88));
	float foam = (smoothstep(0.76, 0.96, edge) + is_ford * 0.38) * smoothstep(0.18, 0.82, ripple + 0.35);
	col = mix(col, vec3(0.80, 0.84, 0.82), clamp(foam * 0.38, 0.0, 0.5));
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	col = mix(col, sky_tint, fresnel * 0.42);
	ALBEDO = col;
	NORMAL = normalize(vec3(w1 * 0.09, 1.0, w2 * 0.09));
	ROUGHNESS = 0.09 + foam * 0.25;
	SPECULAR = 0.75;
	ALPHA = smoothstep(1.0, 0.68, edge) * mix(0.88, 0.54, is_ford);
}
"""
	else:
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
	if map == "ford" or map == "bridge":
		wm.set_shader_parameter("ford_x", _ford_x if map == "ford" else _bmap_ford_x)
		wm.set_shader_parameter("ford_hw", _ford_hw if map == "ford" else _bmap_ford_hw)
		wm.set_shader_parameter("two_fords", 1.0 if map == "ford" else 0.0)
		wm.set_shader_parameter("x_span", x_span)
	var water_mesh := MeshInstance3D.new()
	water_mesh.mesh = st.commit()
	water_mesh.material_override = wm
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mesh)

func _build_bridge() -> void:
	var bc := _bridge_center()
	var z0 := bc.y - 1.5
	var z1 := bc.y + 1.5
	var dir := Vector3(road_x(z1) - road_x(z0), 0.0, 3.0).normalized()
	var yaw := atan2(dir.x, dir.z)
	var base_y := RIVER_Y if map == "ford" else STREAM_Y
	var root := Transform3D(Basis(Vector3.UP, yaw), Vector3(bc.x, base_y, bc.y))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.45, 0.43, 0.39)
	var stone_dark := Color(0.32, 0.31, 0.28)
	var stone_moss := Color(0.31, 0.36, 0.26)
	var oak := Color(0.34, 0.23, 0.13)
	var oak_light := Color(0.43, 0.30, 0.17)
	var width := (BRIDGE_HALF_W * 2.0) if map == "ford" else 4.4
	var half_len := BRIDGE_HALF_LEN if map == "ford" else 6.6

	for s in [-1.0, 1.0]:
		var az: float = s * (half_len - 1.2)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, az)), Vector3(width + 0.9, 2.3, 2.8), stone_dark)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.15, az + s * 0.4)), Vector3(width + 0.7, 0.35, 2.2), stone)
		for side in [-1.0, 1.0]:
			_add_box(st, root * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(side * (width * 0.5 + 0.35), 0.25, az - s * 1.15)), Vector3(1.1, 1.9, 1.1), stone_moss)

	var planks := 18
	var arch_h := 1.15 if map == "ford" else 1.22
	for i in planks:
		var t := (float(i) + 0.5) / planks * 2.0 - 1.0
		var z := t * (half_len - 0.5)
		var arch := (1.0 - t * t) * arch_h
		var slope := -2.0 * t * arch_h / (half_len - 0.5)
		var tilt := Basis(Vector3.RIGHT, -atan(slope))
		var plank_col := oak_light if i % 2 == 0 else oak
		_add_box(st, root * Transform3D(tilt, Vector3(0, 0.72 + arch, z)), Vector3(width, 0.16, 0.62), plank_col)
		for side in [-1.0, 1.0]:
			_add_box(st, root * Transform3D(tilt, Vector3(side * (width * 0.5 - 0.18), 0.42 + arch, z)), Vector3(0.42, 0.52, 0.76), stone if i % 3 == 0 else stone_dark)
			_add_box(st, root * Transform3D(tilt, Vector3(side * (width * 0.5 - 0.22), 0.90 + arch, z)), Vector3(0.28, 0.20, 0.68), stone_moss if i % 4 == 0 else oak)

	var posts := 7
	for side in [-1.0, 1.0]:
		var sx: float = side * (width * 0.5 - 0.18)
		for i in posts:
			var t := float(i) / (posts - 1) * 2.0 - 1.0
			var z := t * (half_len - 0.55)
			var arch := (1.0 - t * t) * arch_h
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx, 1.38 + arch, z)), Vector3(0.22, 1.15, 0.22), oak)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx, 1.98 + arch, z)), Vector3(0.28, 0.12, 0.28), stone)
			if i < posts - 1:
				var tn := float(i + 1) / (posts - 1) * 2.0 - 1.0
				var zn := tn * (half_len - 0.55)
				var an := (1.0 - tn * tn) * arch_h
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

# Heavy medieval ashlar stone bridge with V-cutwater piers & stone parapets (bridge map)
func _build_stone_bridge() -> void:
	var root := Transform3D(Basis.IDENTITY, Vector3(_bmap_bridge_x, RIVER_Y, 0.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.49, 0.46, 0.40)
	var stone_dark := Color(0.32, 0.30, 0.27)
	var stone_moss := Color(0.30, 0.37, 0.25)
	var cobble := Color(0.44, 0.41, 0.36)
	var cobble_warm := Color(0.51, 0.46, 0.38)
	var width := _bmap_bridge_hw * 2.0
	var half_len := _bmap_bridge_hl
	var arch_h := 1.15

	# Splayed stone abutments anchoring both riverbanks
	for s in [-1.0, 1.0]:
		var az: float = s * (half_len - 1.1)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, -0.45, az)), Vector3(width + 1.4, 2.2, 2.8), stone_dark)
		for side in [-1.0, 1.0]:
			var wing_b := Basis(Vector3.UP, side * s * 0.42)
			_add_box(st, root * Transform3D(wing_b, Vector3(side * (width * 0.5 + 1.05), 0.35, az + s * 1.15)), Vector3(0.82, 1.45, 2.3), stone_dark)
			_add_box(st, root * Transform3D(wing_b, Vector3(side * (width * 0.5 + 1.05), 1.12, az + s * 1.15)), Vector3(0.94, 0.18, 2.4), stone)
			# Entrance bollard pier framing the stone bridge mouth
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.46), 1.42, az + s * 1.05)), Vector3(0.96, 1.55, 0.96), stone)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.46), 2.28, az + s * 1.05)), Vector3(1.16, 0.22, 1.16), stone_dark)

	# River cutwater piers splitting the east-west current (1 center on small, 2 on medium/large)
	var pier_zs: Array = [0.0] if size_name == "small" else [-_bmap_river_hw * 0.38, _bmap_river_hw * 0.38]
	for pz: float in pier_zs:
		var t := clampf(pz / (half_len - 0.5), -1.0, 1.0)
		var deck_y := 0.85 + (1.0 - t * t) * arch_h
		var pier_top := deck_y - 0.16
		var pier_bot := -1.8
		var pier_h := pier_top - pier_bot
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, (pier_top + pier_bot) * 0.5, pz)), Vector3(width + 1.0, pier_h, 1.32), stone_dark)
		# Pointed V-shaped cutwaters on upstream/downstream flanks (-x and +x)
		for side in [-1.0, 1.0]:
			var cb := Basis(Vector3.UP, PI * 0.25)
			_add_box(st, root * Transform3D(cb, Vector3(side * (width * 0.5 + 0.55), -0.05, pz)), Vector3(1.12, 2.05, 1.12), stone_moss)
			_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.58), 1.12, pz)), 0.10, 0.64, 0.46, 4, stone)
			# Small masonry refuge buttress along the parapet above each pier
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.50), deck_y + 0.58, pz)), Vector3(0.66, 1.28, 1.32), stone)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(side * (width * 0.5 + 0.50), deck_y + 1.28, pz)), Vector3(0.76, 0.18, 1.44), stone_dark)

	# Arched cobblestone roadway, spandrel masonry & solid low stone parapets
	var segs := 20
	var dz_step := (half_len * 2.0 - 0.8) / float(segs)
	for i in segs:
		var t := (float(i) + 0.5) / segs * 2.0 - 1.0
		var z := t * (half_len - 0.5)
		var arch := (1.0 - t * t) * arch_h
		var slope := -2.0 * t * arch_h / (half_len - 0.5)
		var tilt := Basis(Vector3.RIGHT, -atan(slope))
		var top_y := 0.94 + arch
		_add_box(st, root * Transform3D(tilt, Vector3(0, top_y - 0.16, z)), Vector3(width + 0.16, 0.32, dz_step + 0.18), cobble if i % 2 == 0 else cobble_warm)
		# Deep stone deck skirt / arch ring along both sides
		for side in [-1.0, 1.0]:
			var sx: float = side * (width * 0.5 + 0.34)
			var wall_col := stone_moss if i % 4 == 0 else (stone if i % 2 == 0 else stone_dark)
			_add_box(st, root * Transform3D(tilt, Vector3(sx, top_y - 0.62, z)), Vector3(0.56, 0.92, dz_step + 0.16), stone_dark)
			# Solid low stone parapet with crenellated coping stones
			_add_box(st, root * Transform3D(tilt, Vector3(sx, top_y + 0.40, z)), Vector3(0.62, 0.92, dz_step + 0.10), wall_col)
			if i % 2 == 0:
				_add_box(st, root * Transform3D(tilt, Vector3(sx, top_y + 0.94, z)), Vector3(0.72, 0.22, dz_step * 0.92), stone_dark)

	st.generate_normals()
	var bridge := MeshInstance3D.new()
	bridge.mesh = st.commit()
	bridge.material_override = _make_vcol_mat(0.93, 0.10)
	bridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(bridge)

# Weathered timber guide posts & pale gravel stepping boulders framing shallow fords
func _build_ford_markers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var oak := Color(0.36, 0.25, 0.14)
	var cap := Color(0.76, 0.68, 0.48)
	var stone := Color(0.56, 0.52, 0.43)
	var rhw := _river_hw()
	var fhw := _ford_hw if map == "ford" else _bmap_ford_hw
	var fxs: Array = [-_ford_x, _ford_x] if map == "ford" else [_bmap_ford_x]
	for fx: float in fxs:
		for sx in [-1.0, 1.0]:
			var px: float = fx + sx * (fhw + 0.35)
			for sz in [-1.0, 1.0]:
				var pz: float = sz * (rhw + 1.05)
				var py := ground(px, pz)
				_add_box(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 0.72, pz)), Vector3(0.26, 2.0, 0.26), oak)
				_add_box(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 1.62, pz)), Vector3(0.36, 0.22, 0.36), cap)
				# Low boulder anchoring each ford stake
				_add_box(st, Transform3D(Basis(Vector3.UP, 0.6), Vector3(px + sx * 0.55, py + 0.12, pz)), Vector3(0.75, 0.55, 0.65), stone)
	st.generate_normals()
	var markers := MeshInstance3D.new()
	markers.mesh = st.commit()
	markers.material_override = _make_vcol_mat(0.93, 0.10)
	markers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(markers)

# Turf-and-timber gateway posts, scarp revetment boulders, and central hearth stones (hillfort)
func _build_hillfort_works() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var stone := Color(0.47, 0.45, 0.40)
	var stone_dark := Color(0.32, 0.30, 0.27)
	var stone_moss := Color(0.30, 0.37, 0.23)
	var oak := Color(0.34, 0.23, 0.13)
	var oak_dark := Color(0.24, 0.16, 0.09)
	var ash := Color(0.22, 0.20, 0.18)

	# Heavy timber gateway cheek-posts flanking the 4 causeway openings (outside walkable gap)
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var px: float = sx * (_hf_gate_ns + 0.85)
			var pz: float = sz * (_hf_r + 0.4)
			var py := ground(px, pz)
			_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 1.1, pz)), 0.22, 0.28, 2.7, 6, oak)
			_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 2.52, pz)), 0.08, 0.24, 0.35, 6, oak_dark)
			_add_box(st, Transform3D(Basis(Vector3.UP, 0.3 * sx), Vector3(px + sx * 0.65, py + 0.22, pz)), Vector3(1.1, 0.72, 0.9), stone_moss)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = sx * (_hf_r + 0.4)
			var pz: float = sz * (_hf_gate_ew + 0.85)
			var py := ground(px, pz)
			_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 0.95, pz)), 0.20, 0.26, 2.35, 6, oak)
			_add_box(st, Transform3D(Basis(Vector3.UP, 0.5 * sz), Vector3(px, py + 0.18, pz + sz * 0.62)), Vector3(0.85, 0.65, 1.0), stone_dark)

	# Low half-buried weathered dry-stone revetment slabs hugging the outer scarp
	var slabs := 24 if size_name == "small" else (32 if size_name == "medium" else 40)
	for i in slabs:
		var ang := float(i) / slabs * TAU
		var sx := cos(ang) * (_hf_r + 1.55)
		var sz := sin(ang) * (_hf_r + 1.55)
		if _hf_gate_factor(sx, sz) > 0.25:
			continue
		var sy := ground(sx, sz)
		var tilt := Basis(Vector3.FORWARD, -0.52)
		var b := Basis(Vector3.UP, -ang) * tilt
		b = b.scaled(Vector3(0.62, 0.48, 1.75 + float(i % 3) * 0.25))
		var col := stone_moss if i % 3 == 0 else (stone if i % 2 == 0 else stone_dark)
		_add_box(st, Transform3D(b, Vector3(sx, sy - 0.02, sz)), Vector3.ONE, col)

	# Flat mossy beacon-hearth flagstone ring at exact heart of the enclosure
	var cy := ground(0.0, 0.0)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, cy + 0.02, 0)), 2.15, 2.35, 0.14, 10, stone_dark)
	_add_cyl(st, Transform3D(Basis.IDENTITY, Vector3(0, cy + 0.05, 0)), 0.95, 1.15, 0.12, 8, ash)
	for i in 8:
		var a := float(i) / 8.0 * TAU
		_add_box(st, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 1.15, cy + 0.10, sin(a) * 1.15)), Vector3(0.42, 0.22, 0.58), stone if i % 2 == 0 else stone_moss)

	st.generate_normals()
	var works := MeshInstance3D.new()
	works.mesh = st.commit()
	works.material_override = _make_vcol_mat(0.95, 0.08)
	works.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(works)

# Weathered gate posts & dry-stone bank piers framing the 3 crossing gaps (sunken_road)
func _build_sunken_road_markers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var oak := Color(0.35, 0.24, 0.13)
	var stone := Color(0.46, 0.44, 0.39)
	var stone_moss := Color(0.31, 0.36, 0.24)
	var gaps := [[0.0, _sr_c_gap], [-_sr_s_gap_x, _sr_s_gap], [_sr_s_gap_x, _sr_s_gap]]
	for g in gaps:
		var gx: float = g[0]
		var ghw: float = g[1]
		for sx in [-1.0, 1.0]:
			var px: float = gx + sx * (ghw + 0.45)
			for sz in [-1.0, 1.0]:
				var pz: float = sz * (_sr_lane_hw + 1.15)
				var py := ground(px, pz)
				_add_box(st, Transform3D(Basis.IDENTITY, Vector3(px, py + 0.65, pz)), Vector3(0.28, 1.8, 0.28), oak)
				_add_box(st, Transform3D(Basis(Vector3.UP, 0.2 * sx), Vector3(px + sx * 0.65, py + 0.28, pz)), Vector3(1.15, 0.78, 0.85), stone_moss if sz < 0.0 else stone)
	st.generate_normals()
	var markers := MeshInstance3D.new()
	markers.mesh = st.commit()
	markers.material_override = _make_vcol_mat(0.94, 0.08)
	markers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(markers)

# Heroic medieval stone keep (donjon) standing behind the bailey courtyard
func _build_keep_donjon() -> void:
	var cy := ground(0.0, _keep_donjon_z)
	var root := Transform3D(Basis.IDENTITY, Vector3(0.0, cy, _keep_donjon_z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.50, 0.47, 0.41)
	var stone_warm := Color(0.56, 0.51, 0.43)
	var stone_dark := Color(0.33, 0.32, 0.29)
	var stone_moss := Color(0.32, 0.38, 0.25)
	var slate := Color(0.22, 0.25, 0.30)
	var oak := Color(0.25, 0.16, 0.09)
	var iron := Color(0.24, 0.24, 0.27)
	var slit := Color(0.09, 0.08, 0.07)
	var crimson := Color(0.70, 0.12, 0.12)
	var gold := Color(0.84, 0.68, 0.24)

	var kw := _keep_donjon_w
	var kd := _keep_donjon_d
	var kh := 10.5 if size_name == "small" else (12.5 if size_name == "medium" else 14.5)

	# Heavy battered stone plinth
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), Vector3(kw + 0.9, 2.4, kd + 0.9), stone_dark)
	# Main ashlar donjon body
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, kh * 0.5, 0)), Vector3(kw, kh, kd), stone)
	# Four massive corner turret buttresses
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var tx := sx * (kw * 0.5 - 0.3)
			var tz := sz * (kd * 0.5 - 0.3)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(tx, kh * 0.52, tz)), Vector3(1.6, kh + 0.6, 1.6), stone_dark)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(tx, 0.65, tz)), Vector3(1.68, 1.3, 1.68), stone_moss if sz < 0 else stone_dark)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(tx, kh + 1.25, tz)), Vector3(1.9, 1.0, 1.9), stone_warm)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(tx, kh + 1.85, tz)), Vector3(2.05, 0.22, 2.05), stone_dark)
	# Horizontal stone stringcourses dividing stories
	for sy: float in [kh * 0.38, kh * 0.72, kh]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, sy, 0)), Vector3(kw + 0.45, 0.34, kd + 0.45), stone_dark)
	# Deep-set arrow slits facing the courtyard (+z) and flanks
	for fy: float in [kh * 0.48, kh * 0.80]:
		for ax: float in [-kw * 0.28, 0.0, kw * 0.28]:
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(ax, fy, kd * 0.5 + 0.04)), Vector3(0.22, 1.15, 0.12), slit)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(ax, fy, kd * 0.5 + 0.02)), Vector3(0.54, 0.18, 0.10), slit)
	# Arched great hall entrance facing the bailey (+z) with stone steps
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.45, kd * 0.5 + 0.14)), Vector3(2.2, 2.9, 0.45), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.35, kd * 0.5 + 0.22)), Vector3(1.55, 2.55, 0.32), oak)
	for hy: float in [0.65, 1.85]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, hy, kd * 0.5 + 0.38)), Vector3(1.50, 0.14, 0.08), iron)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.18, kd * 0.5 + 0.85)), Vector3(2.6, 0.42, 1.2), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, kd * 0.5 + 1.55)), Vector3(3.0, 0.24, 0.9), stone_dark)
	# Overhanging battlement parapet & crenellations
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, kh + 0.55, 0)), Vector3(kw + 0.6, 1.0, kd + 0.6), stone)
	var m_cnt := 4 if size_name == "small" else 5
	for i in m_cnt:
		var mx := lerpf(-kw * 0.36, kw * 0.36, float(i) / float(m_cnt - 1))
		for sz: float in [-1.0, 1.0]:
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(mx, kh + 1.38, sz * (kd * 0.5 + 0.18))), Vector3(0.95, 0.72, 0.52), stone_warm)
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(mx, kh + 1.80, sz * (kd * 0.5 + 0.18))), Vector3(1.06, 0.14, 0.62), stone_dark)
	# Pitched slate-and-timber roof inside the battlements
	_add_prism_roof(st, root * Transform3D(Basis.IDENTITY, Vector3(0, kh + 1.95, 0)), kw - 1.1, 2.8, kd - 0.9, slate)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, kh + 3.42, 0)), Vector3(0.32, 0.24, kd - 0.7), stone_dark)
	# Tall royal flagstaff flying the defender's banner high over the battlefield
	_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, kh + 5.6, 0)), 0.06, 0.10, 4.8, 6, oak)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, kh + 8.08, 0)), Vector3(0.24, 0.24, 0.24), gold)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(1.35, kh + 7.25, 0.0)), Vector3(2.6, 1.18, 0.08), crimson)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(1.35, kh + 7.25, 0.0)), Vector3(0.22, 1.18, 0.10), gold)

	st.generate_normals()
	var donjon := MeshInstance3D.new()
	donjon.mesh = st.commit()
	donjon.material_override = _make_vcol_mat(0.92, 0.12)
	donjon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(donjon)

# Ancient dry-stone cairn beacons framing the ends of the central ridge crest
func _build_ridge_cairns() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var stone := Color(0.47, 0.45, 0.40)
	var stone_dark := Color(0.32, 0.31, 0.28)
	var stone_moss := Color(0.30, 0.36, 0.23)
	for sx in [-1.0, 1.0]:
		var cx: float = sx * (half + 4.8)
		var cz := 0.0
		var cy := ground(cx, cz)
		var root := Transform3D(Basis(Vector3.UP, 0.4 * sx), Vector3(cx, cy, cz))
		_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.35, 0)), 1.9, 2.5, 1.6, 7, stone_dark)
		_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), 1.15, 1.65, 1.3, 7, stone)
		_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 2.75, 0)), 0.35, 0.95, 1.5, 6, stone_moss)
		_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.25), Vector3(sx * -2.8, 0.45, 1.2)), Vector3(2.4, 1.2, 0.75), stone_dark)
		_add_box(st, root * Transform3D(Basis(Vector3.UP, -0.35), Vector3(sx * -2.6, 0.45, -1.4)), Vector3(2.1, 1.1, 0.7), stone)
	st.generate_normals()
	var cairns := MeshInstance3D.new()
	cairns.mesh = st.commit()
	cairns.material_override = _make_vcol_mat(0.95, 0.08)
	cairns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(cairns)

# ---------------------------------------------------------------- buildings
func _add_cottage(st: SurfaceTool, root: Transform3D, w: float, d: float, variant: int) -> void:
	var stone := Color(0.45, 0.43, 0.39)
	var stone_dark := Color(0.30, 0.29, 0.26)
	var plaster := Color(0.76, 0.69, 0.56) if variant == 0 else Color(0.70, 0.64, 0.52)
	var timber := Color(0.28, 0.18, 0.10)
	var thatch := Color(0.56, 0.44, 0.22) if variant == 0 else Color(0.47, 0.36, 0.18)
	var thatch_dark := Color(0.40, 0.31, 0.15)
	var door_col := Color(0.24, 0.14, 0.08)
	var win_col := Color(0.16, 0.14, 0.12)

	# Sunk stone plinth so cottages stay grounded on subtle slopes
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)), Vector3(w + 0.25, 2.2, d + 0.25), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0)), Vector3(w, 1.25, d), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 2.75, 0)), Vector3(w + 0.14, 1.65, d + 0.14), plaster)
	# Timber framing posts & beams
	var hx := w * 0.5 + 0.08
	var hz := d * 0.5 + 0.08
	for sx in [-1.0, 1.0]:
		for sz_t in [-1.0, 0.0, 1.0]:
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * hx, 2.75, sz_t * hz * 0.96)), Vector3(0.20, 1.75, 0.20), timber)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * hx, 1.98, 0)), Vector3(0.20, 0.18, d + 0.22), timber)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * hx, 3.55, 0)), Vector3(0.20, 0.18, d + 0.22), timber)
	# Pitched thatch roof with overhanging eaves
	_add_prism_roof(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 4.72, 0)), w + 1.25, 2.35, d + 1.1, thatch)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 5.92, 0)), Vector3(0.42, 0.26, d + 1.15), thatch_dark)
	for sz in [-1.0, 1.0]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 4.02, sz * (d * 0.5 + 0.04))), Vector3(w * 0.72, 0.76, 0.18), plaster)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 4.72, sz * (d * 0.5 + 0.04))), Vector3(w * 0.40, 0.76, 0.18), plaster)
	# Stone chimney
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-w * 0.36, 3.65, -d * 0.36)), Vector3(0.95, 5.8, 1.05), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-w * 0.36, 6.62, -d * 0.36)), Vector3(1.18, 0.24, 1.28), stone_dark)
	# Front doorway & shuttered windows facing street
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(hx + 0.02, 1.25, 0.0)), Vector3(0.16, 1.75, 0.95), door_col)
	for wz in [-d * 0.26, d * 0.26]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(hx + 0.03, 2.75, wz)), Vector3(0.14, 0.78, 0.78), win_col)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(hx + 0.05, 2.32, wz)), Vector3(0.22, 0.12, 0.96), timber)

func _build_village() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var stone := Color(0.42, 0.40, 0.36)
	var stone_dark := Color(0.31, 0.30, 0.27)
	var stone_moss := Color(0.31, 0.36, 0.24)
	var hay := Color(0.66, 0.53, 0.19)

	for h: Dictionary in _houses:
		var hx := float(h.x)
		var hz := float(h.z)
		var hy := ground(hx, hz)
		var root := Transform3D(Basis(Vector3.UP, float(h.yaw)), Vector3(hx, hy, hz))
		_add_cottage(st, root, float(h.w), float(h.d), int(h.variant))
		# Small hay bale tucked flush against gable end (inside footprint)
		_add_cyl(st, root * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-float(h.w) * 0.32, 0.48, float(h.d) * 0.42)), 0.44, 0.44, 0.85, 7, hay)

	# Solid low dry-stone garden walls matching the rule grid
	for w: Dictionary in _walls:
		var wx := float(w.x)
		var wz := float(w.z)
		var ww := float(w.w)
		var wd := float(w.d)
		var wy := ground(wx, wz)
		var col := stone if int(absf(wx + wz)) % 3 == 0 else (stone_dark if int(absf(wx)) % 2 == 0 else stone_moss)
		_add_box(st, Transform3D(Basis.IDENTITY, Vector3(wx, wy + 0.38, wz)), Vector3(ww, 1.38, wd), col)
		_add_box(st, Transform3D(Basis.IDENTITY, Vector3(wx, wy + 1.10, wz)), Vector3(ww + 0.12, 0.14, wd + 0.12), stone_dark)

	st.generate_normals()
	var vil := MeshInstance3D.new()
	vil.mesh = st.commit()
	vil.material_override = _make_vcol_mat(0.93, 0.10)
	vil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(vil)

# Medieval stone farmstead overlooking the meadow from the -X ridge
func _build_farmstead(pos: Vector2) -> void:
	var y := ground(pos.x, pos.y)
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

	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Vector3(5.6, 2.5, 8.6), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), Vector3(5.3, 1.35, 8.2), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 3.05, 0)), Vector3(5.45, 1.85, 8.35), plaster)
	for sx in [-1.0, 1.0]:
		for sz in [-4.18, -1.4, 1.4, 4.18]:
			_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * 2.74, 3.05, sz)), Vector3(0.22, 1.95, 0.22), timber)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * 2.74, 2.18, 0)), Vector3(0.22, 0.22, 8.55), timber)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(sx * 2.74, 3.92, 0)), Vector3(0.22, 0.22, 8.55), timber)
	_add_prism_roof(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 5.15, 0)), 6.7, 2.7, 9.4, thatch)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 6.52, 0)), Vector3(0.45, 0.30, 9.5), thatch_dark)
	for sz in [-4.12, 4.12]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 4.35, sz)), Vector3(4.1, 0.85, 0.22), plaster)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 5.15, sz)), Vector3(2.2, 0.85, 0.22), plaster)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-2.1, 4.2, -3.5)), Vector3(1.15, 6.5, 1.25), stone)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-2.1, 7.55, -3.5)), Vector3(1.42, 0.28, 1.52), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(2.74, 1.55, 0.6)), Vector3(0.18, 1.9, 1.1), door_col)
	for wz in [-2.3, 2.4]:
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(2.76, 3.05, wz)), Vector3(0.16, 0.85, 0.85), win_col)
		_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(2.76, 2.58, wz)), Vector3(0.26, 0.14, 1.05), timber)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.25, 5.6)), Vector3(3.6, 2.1, 2.9), stone_dark)
	_add_box(st, root * Transform3D(Basis.IDENTITY, Vector3(-0.3, 1.95, 5.6)), Vector3(3.4, 1.65, 2.7), timber)
	_add_box(st, root * Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(-0.3, 2.95, 5.65)), Vector3(4.0, 0.22, 3.4), thatch_dark)
	for hb in [Vector3(2.8, 0.65, 5.3), Vector3(2.8, 0.65, 6.5), Vector3(2.6, 1.48, 5.9), Vector3(4.0, 0.65, 5.8)]:
		_add_cyl(st, root * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hb), 0.55, 0.55, 1.05, 8, hay)
	var cart := root * Transform3D(Basis(Vector3.UP, 0.45), Vector3(5.6, 0.72, -1.8))
	_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), Vector3(1.5, 0.18, 2.6), timber)
	for sx in [-0.7, 0.7]:
		_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(sx, 0.48, 0)), Vector3(0.12, 0.48, 2.6), timber)
		_add_cyl(st, cart * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx * 1.25, 0.0, 0)), 0.62, 0.62, 0.16, 10, timber)
	_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 1.85)), Vector3(0.14, 0.12, 1.5), timber)
	_add_box(st, cart * Transform3D(Basis.IDENTITY, Vector3(0, 0.56, -0.1)), Vector3(1.22, 0.52, 2.1), hay)

	var yard_pts := [
		Vector2(6.8, -5.5), Vector2(8.5, -2.5), Vector2(8.5, 4.5), Vector2(5.5, 8.2),
		Vector2(-3.5, 8.2), Vector2(-5.5, 4.0), Vector2(-5.2, -5.8), Vector2(2.5, -6.2),
	]
	for i in yard_pts.size():
		if i == 1:
			continue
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

func _build_ruin(pos: Vector2) -> void:
	var y := ground(pos.x, pos.y)
	var root := Transform3D(Basis(Vector3.UP, 0.55), Vector3(pos.x, y, pos.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var stone := Color(0.46, 0.44, 0.40)
	var stone_dark := Color(0.31, 0.30, 0.27)
	var stone_moss := Color(0.28, 0.35, 0.22)

	_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, -0.35, 0)), 3.2, 3.7, 2.6, 8, stone_dark)
	var segs := 8
	var heights := [7.4, 8.2, 6.1, 3.4, 1.9, 4.3, 6.8, 7.9]
	for i in segs:
		var a := float(i) / segs * TAU
		var h: float = heights[i]
		var b := Basis(Vector3.UP, -a)
		var p := Vector3(cos(a) * 2.55, h * 0.5 + 0.35, sin(a) * 2.55)
		var col := stone_moss if i in [2, 3, 5] else (stone if i % 2 == 0 else stone_dark)
		_add_box(st, root * Transform3D(b, p), Vector3(1.15, h, 2.15), col)
		if h > 6.5:
			_add_box(st, root * Transform3D(b, Vector3(cos(a) * 2.55, h + 0.9, sin(a) * 2.55)), Vector3(1.15, 1.15, 0.95), stone)
	_add_cyl(st, root * Transform3D(Basis.IDENTITY, Vector3(0, 2.8, 0)), 2.2, 2.2, 0.45, 8, stone_dark)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-5.2, 1.8, 2.0)), Vector3(0.95, 4.6, 0.95), stone_moss)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-5.2, 4.1, 2.0)), Vector3(1.2, 0.3, 1.2), stone)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, 0.65), Vector3(4.5, 0.9, -2.5)), Vector3(3.8, 2.5, 0.85), stone_dark)
	_add_box(st, root * Transform3D(Basis(Vector3.UP, -0.35), Vector3(-3.2, 0.7, -4.8)), Vector3(3.4, 2.1, 0.8), stone)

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

# ---------------------------------------------------------------- boundaries & foliage
func _build_boundaries() -> void:
	var post_xf: Array[Transform3D] = []
	var post_col: Array[Color] = []
	var rail_xf: Array[Transform3D] = []
	var rail_col: Array[Color] = []
	var wall_xf: Array[Transform3D] = []
	var wall_col: Array[Color] = []

	var wood_pal := [Color(0.32, 0.22, 0.12), Color(0.28, 0.19, 0.11), Color(0.37, 0.26, 0.15)]
	var stone_pal := [Color(0.42, 0.40, 0.36), Color(0.35, 0.34, 0.31), Color(0.32, 0.36, 0.24)]

	var bx := half + 3.5
	var bz := edge + 1.8

	var add_fence := func(a: Vector2, b: Vector2) -> void:
		var seg_len := a.distance_to(b)
		var count := maxi(2, int(seg_len / 2.6))
		for i in count:
			var p0 := a.lerp(b, float(i) / count)
			var p1 := a.lerp(b, float(i + 1) / count)
			var mid := (p0 + p1) * 0.5
			if absf(mid.x - road_x(mid.y)) < 3.8:
				continue
			if (map == "ford" or map == "bridge") and absf(mid.y) < _river_hw() + 2.5:
				continue
			if (map == "village" or map == "sunken_road") and absf(mid.y) < (_sr_lane_hw + 2.0 if map == "sunken_road" else 5.0):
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

	var add_stone_wall := func(a: Vector2, b: Vector2) -> void:
		var seg_len := a.distance_to(b)
		var count := maxi(2, int(seg_len / 2.3))
		for i in count:
			var p0 := a.lerp(b, float(i) / count)
			var p1 := a.lerp(b, float(i + 1) / count)
			var mid := (p0 + p1) * 0.5
			if absf(mid.x - road_x(mid.y)) < 3.8:
				continue
			if map == "meadow" and mid.distance_to(_farm_pos) < 9.5:
				continue
			if (map == "ford" or map == "bridge") and absf(mid.y) < _river_hw() + 2.5:
				continue
			if (map == "village" or map == "sunken_road") and absf(mid.y) < (_sr_lane_hw + 2.0 if map == "sunken_road" else 5.0):
				continue
			var y := ground(mid.x, mid.y)
			var d := p1 - p0
			var yaw := atan2(d.x, d.y)
			var b3 := Basis(Vector3.UP, yaw).scaled_local(Vector3(randf_range(0.55, 0.72), randf_range(0.75, 1.02), d.length() * 1.04))
			wall_xf.append(Transform3D(b3, Vector3(mid.x, y + 0.30, mid.y)))
			wall_col.append(stone_pal.pick_random())

	add_stone_wall.call(Vector2(-bx, -bz), Vector2(-bx, bz))
	add_stone_wall.call(Vector2(-bx, bz), Vector2(bx, bz))
	add_fence.call(Vector2(bx, -bz), Vector2(bx, bz - (4.0 if map == "meadow" else 0.0)))
	add_fence.call(Vector2(-bx, -bz - 0.4), Vector2(bx, -bz - 0.4))

	var mat := _make_vcol_mat(0.95, 0.08)
	var post_m := BoxMesh.new()
	post_m.size = Vector3(0.16, 1.15, 0.16)
	_make_multimesh(post_m, post_xf, post_col, mat, false)

	var rail_m := BoxMesh.new()
	rail_m.size = Vector3(0.09, 0.11, 1.0)
	_make_multimesh(rail_m, rail_xf, rail_col, mat, false)

	var wall_m := BoxMesh.new()
	wall_m.size = Vector3(1.0, 1.0, 1.0)
	_make_multimesh(wall_m, wall_xf, wall_col, mat, false)

	if map == "meadow":
		var mx := road_x(edge + 4.2) - 3.6
		var mz := edge + 4.2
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

func _build_foliage() -> void:
	var foliage_mat := _make_vcol_mat(0.92, 0.10)
	var grass_mat := _make_vcol_mat(0.90, 0.08)
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tuft_mat := _make_grass_material()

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

	var add_tree := func(px: float, pz: float, sc: float, pine_prob: float) -> void:
		var py := ground(px, pz)
		var yaw := randf() * TAU
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * randf_range(0.92, 1.2), sc)), Vector3(px, py - 0.15, pz))
		if randf() < pine_prob:
			pt_xf.append(xf); pt_col.append(bark_pal.pick_random())
			pc_xf.append(xf); pc_col.append(pine_pal.pick_random())
		else:
			ot_xf.append(xf); ot_col.append(bark_pal.pick_random())
			oc_xf.append(xf); oc_col.append(oak_pal.pick_random())

	# Map-specific interior woods (fair, symmetric in z, matching wood(x, z) rule grid)
	if map == "wood":
		var cap := 520 if size_name == "small" else (720 if size_name == "medium" else 900)
		var placed := 0
		var tries := cap * 4
		for _i in tries:
			if placed >= cap:
				break
			var px := randf_range(-half - 1.5, _wood_base_x + 2.0)
			var pz := randf_range(-edge - 1.0, edge + 1.0)
			var wv := wood(px, pz)
			if wv < 0.25 or randf() > wv:
				continue
			add_tree.call(px, pz, randf_range(0.92, 1.58), 0.52)
			placed += 1
	elif map == "ridge" or map == "hillfort" or map == "keep":
		# Light decorative edge copses on far flanks
		for _i in 120:
			var side := -1.0 if randf() < 0.5 else 1.0
			var px := side * randf_range(half * 0.89, half + 2.0)
			var pz := randf_range(-edge + 2.0, edge - 2.0)
			if wood(px, pz) > 0.15:
				add_tree.call(px, pz, randf_range(0.78, 1.25), 0.62)
	elif map == "sunken_road":
		# Gnarled boundary oaks silhouetted along the hedgerow banks (outside gaps & lane)
		var oak_step := 12.5 if size_name == "small" else (14.5 if size_name == "medium" else 17.0)
		var x_cur := -half + 4.0
		while x_cur <= half - 4.0:
			for sz in [-1.0, 1.0]:
				var tx := x_cur + randf_range(-2.2, 2.2)
				var tz: float = sz * (_sr_rim_z + randf_range(0.05, 0.85))
				if wood(tx, tz) > 0.45:
					add_tree.call(tx, tz, randf_range(0.95, 1.38), 0.0)
			x_cur += oak_step

	# Outer framing woods around the battlefield perimeter
	var outer_span := maxf(half, edge) + 102.0
	var tree_tries := 1900 if size_name == "small" else (2100 if size_name == "medium" else 2250)
	for _i in tree_tries:
		var px := randf_range(-outer_span, outer_span)
		var pz := randf_range(-outer_span, outer_span)
		if absf(px) < half + 6.0 and absf(pz) < edge + 4.0:
			continue
		if absf(px - road_x(pz)) < 4.2:
			continue
		if (map == "village" or map == "sunken_road") and absf(pz) < (_sr_lane_hw + 3.0 if map == "sunken_road" else 5.5):
			continue
		if map == "meadow" and pz > edge - 1.0 and absf(pz - stream_z(px)) < STREAM_HALF_W + 3.2:
			continue
		if (map == "ford" or map == "bridge") and absf(pz - stream_z(px)) < _river_hw() + 3.4:
			continue
		if map == "meadow":
			if Vector2(px, pz).distance_to(_farm_pos) < 11.5:
				continue
			if Vector2(px, pz).distance_to(_barn_pos) < 8.5:
				continue
			if Vector2(px, pz).distance_to(_ruin_pos) < 8.5:
				continue
		if copse.get_noise_2d(px, pz) < 0.02 and randf() < 0.88:
			continue
		add_tree.call(px, pz, randf_range(0.8, 1.85), 0.56)

	var tree_shadows := size_name != "large"
	_make_multimesh(pine_trunk, pt_xf, pt_col, foliage_mat, tree_shadows)
	_make_multimesh(pine_crown, pc_xf, pc_col, foliage_mat, tree_shadows)
	_make_multimesh(oak_trunk, ot_xf, ot_col, foliage_mat, tree_shadows)
	_make_multimesh(oak_crown, oc_xf, oc_col, foliage_mat, tree_shadows)

	# Hedgerows lining boundaries and forest verge
	var bush_xf: Array[Transform3D] = []
	var bush_col: Array[Color] = []
	var bush_pal := [Color(0.15, 0.28, 0.10), Color(0.20, 0.34, 0.11), Color(0.27, 0.36, 0.12), Color(0.42, 0.34, 0.12)]
	var bx := half + 4.8
	var bz := edge + 2.8
	for line in [
		[Vector2(-bx, -edge), Vector2(-bx, edge), 24],
		[Vector2(-half - 2.0, bz), Vector2(half + 1.0, bz), 26],
		[Vector2(bx, -edge + 1.0), Vector2(bx, edge - 4.0), 22],
	]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var n: int = line[2]
		for i in n:
			var p := a.lerp(b, (float(i) + randf_range(-0.3, 0.3)) / n)
			if absf(p.x - road_x(p.y)) < 4.5:
				continue
			if (map == "ford" or map == "bridge") and absf(p.y) < _river_hw() + 2.5:
				continue
			if (map == "village" or map == "sunken_road") and absf(p.y) < (_sr_lane_hw + 2.5 if map == "sunken_road" else 5.5):
				continue
			if map == "meadow" and (p.distance_to(_farm_pos) < 10.5 or p.distance_to(_ruin_pos) < 7.0):
				continue
			var sc := randf_range(0.75, 1.45)
			bush_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc * 1.15, sc * randf_range(0.75, 1.15), sc)), Vector3(p.x + randf_range(-0.6, 0.6), ground(p.x, p.y) - 0.08, p.y + randf_range(-0.6, 0.6))))
			bush_col.append(bush_pal.pick_random())
	if map == "wood":
		for i in 65:
			var pz := lerpf(-edge, edge, float(i) / 64.0)
			var px := _wood_edge_x(pz) + randf_range(-1.8, 0.6)
			if absf(px - road_x(pz)) < 3.0:
				continue
			var sc := randf_range(0.65, 1.15)
			bush_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * sc), Vector3(px, ground(px, pz) - 0.08, pz)))
			bush_col.append(bush_pal.pick_random())
	elif map == "sunken_road":
		# Dense hawthorn hedgerows crowning both north & south sunken-lane rims (skipping 3 gaps)
		var hedge_step := 1.65 if size_name == "small" else (1.85 if size_name == "medium" else 2.2)
		var hx_cur := -half
		while hx_cur <= half:
			for sz in [-1.0, 1.0]:
				var px := hx_cur + randf_range(-0.32, 0.32)
				var pz: float = sz * (_sr_rim_z + randf_range(-0.42, 0.42))
				if wood(px, pz) > 0.35:
					var sc := randf_range(0.88, 1.38)
					bush_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc * 1.18, sc * randf_range(0.95, 1.28), sc * 0.92)), Vector3(px, ground(px, pz) - 0.06, pz)))
					bush_col.append(bush_pal.pick_random())
			hx_cur += hedge_step
	for _i in 200:
		var px := randf_range(-(half + 62.0), half + 62.0)
		var pz := randf_range(-(edge + 58.0), edge + 62.0)
		if absf(px) < half + 4.0 and absf(pz) < edge + 2.5:
			continue
		if absf(px - road_x(pz)) < 3.8:
			continue
		if _has_river() and absf(pz - stream_z(px)) < _river_hw() + 1.8:
			continue
		var sc := randf_range(0.7, 1.6)
		bush_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * sc), Vector3(px, ground(px, pz) - 0.1, pz)))
		bush_col.append(bush_pal.pick_random())
	_make_multimesh(bush_mesh, bush_xf, bush_col, foliage_mat, false, 130.0 if size_name == "large" else 0.0)

	# Rocks, ridge outcrops & river pebbles
	var rock_xf: Array[Transform3D] = []
	var rock_col: Array[Color] = []
	var rock_pal := [Color(0.45, 0.44, 0.41), Color(0.36, 0.36, 0.34), Color(0.48, 0.44, 0.37), Color(0.33, 0.38, 0.27)]
	for _i in 190:
		var px := randf_range(-(half + 35.0), half + 35.0)
		var pz := randf_range(-(edge + 24.0), edge + 32.0)
		if absf(px - road_x(pz)) < 3.0:
			continue
		if map == "village" and solid(px, pz):
			continue
		if (map == "ford" or map == "bridge") and absf(pz) < _river_hw() + 1.0:
			continue
		var in_arena := absf(px) < half and absf(pz) < edge - 1.0
		var sc := randf_range(0.10, 0.26) if in_arena else randf_range(0.35, 1.35)
		var b := Basis.from_euler(Vector3(randf() * 0.6, randf() * TAU, randf() * 0.6)).scaled(Vector3(sc * randf_range(0.8, 1.4), sc * randf_range(0.55, 0.9), sc * randf_range(0.8, 1.3)))
		rock_xf.append(Transform3D(b, Vector3(px, ground(px, pz) + sc * 0.12, pz)))
		rock_col.append(rock_pal.pick_random())
	if map == "ridge":
		# Dramatic low rocky shoulder stones highlighting the crest slopes (non-blocking)
		for _i in 85:
			var px := randf_range(-half * 0.92, half * 0.92)
			if absf(px) < 4.0:
				continue
			var sz := -1.0 if randf() < 0.5 else 1.0
			var pz := sz * randf_range(_ridge_hd * 0.55, _ridge_hd * 1.12)
			var sc := randf_range(0.28, 0.68)
			var b := Basis.from_euler(Vector3(randf() * 0.4, randf() * TAU, randf() * 0.4)).scaled(Vector3(sc * 1.4, sc * 0.5, sc * 1.1))
			rock_xf.append(Transform3D(b, Vector3(px, ground(px, pz) + 0.04, pz)))
			rock_col.append(rock_pal.pick_random())
	if _has_river():
		var rhw := _river_hw()
		var rspan := half + 48.0
		for _i in 180:
			var px := randf_range(-rspan, rspan)
			if map == "ford" and absf(px) < BRIDGE_HALF_W + 0.8:
				continue
			if map == "bridge" and absf(px - _bmap_bridge_x) < _bmap_bridge_hw + 0.8:
				continue
			var side := -1.0 if randf() < 0.5 else 1.0
			var pz := stream_z(px) + side * randf_range(rhw - 0.6, rhw + 2.4)
			var sc := randf_range(0.18, 0.55)
			var b := Basis.from_euler(Vector3(randf() * 0.4, randf() * TAU, randf() * 0.4)).scaled(Vector3(sc * 1.25, sc * 0.55, sc))
			rock_xf.append(Transform3D(b, Vector3(px, ground(px, pz) + 0.02, pz)))
			rock_col.append(rock_pal.pick_random())
	_make_multimesh(rock_mesh, rock_xf, rock_col, foliage_mat, false, 115.0 if size_name == "large" else 0.0)

	# Stream / river reeds & cattails (with clear openings at bridge & fords)
	if _has_river():
		var reed_xf: Array[Transform3D] = []
		var reed_col: Array[Color] = []
		var reed_pal := [Color(0.24, 0.34, 0.13), Color(0.33, 0.38, 0.15), Color(0.45, 0.39, 0.17)]
		var rhw := _river_hw()
		var rspan := half + 46.0
		for _i in 260:
			var px := randf_range(-rspan, rspan)
			if map == "meadow" and absf(px - road_x(stream_z(px))) < 3.4:
				continue
			if map == "ford":
				if absf(px) < BRIDGE_HALF_W + 1.4:
					continue
				if absf(px + _ford_x) < _ford_hw + 0.8 or absf(px - _ford_x) < _ford_hw + 0.8:
					continue
			if map == "bridge":
				if absf(px - _bmap_bridge_x) < _bmap_bridge_hw + 1.6:
					continue
				if absf(px - _bmap_ford_x) < _bmap_ford_hw + 0.9:
					continue
			var side := -1.0 if randf() < 0.5 else 1.0
			var pz := stream_z(px) + side * randf_range(rhw - 0.4, rhw + 1.5)
			var sc := randf_range(0.75, 1.45)
			reed_xf.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc * 0.9, sc * 1.35, sc * 0.9)), Vector3(px, ground(px, pz) - 0.06, pz)))
			reed_col.append(reed_pal.pick_random())
		_make_multimesh(_build_grass_clump_mesh(0.28, 0.95), reed_xf, reed_col, grass_mat, false, 95.0 if size_name == "large" else 0.0)

	# Multi-blade arched grass tufts in noise-driven drifts
	var drift_noise := FastNoiseLite.new()
	drift_noise.seed = _noise_seed + 71
	drift_noise.frequency = 0.068
	drift_noise.fractal_octaves = 2

	var clump_noise := FastNoiseLite.new()
	clump_noise.seed = _noise_seed + 97
	clump_noise.frequency = 0.23
	clump_noise.fractal_octaves = 2

	var grass_xf: Array[Transform3D] = []
	var grass_col: Array[Color] = []
	var grass_meadow_pal := [Color(0.22, 0.34, 0.11), Color(0.27, 0.38, 0.12), Color(0.32, 0.41, 0.14), Color(0.41, 0.42, 0.16)]
	var grass_dry_pal := [Color(0.37, 0.40, 0.15), Color(0.46, 0.42, 0.18), Color(0.50, 0.43, 0.19), Color(0.30, 0.36, 0.13)]
	var grass_bank_pal := [Color(0.19, 0.33, 0.12), Color(0.23, 0.36, 0.13), Color(0.29, 0.39, 0.14)]
	var max_tufts := 2300 if size_name == "small" else (2600 if size_name == "medium" else 2800)

	var add_tuft := func(px: float, pz: float, sc: float, h_mult: float, pal: Array) -> void:
		if grass_xf.size() >= max_tufts:
			return
		if absf(px - road_x(pz)) < 2.75:
			return
		if map == "village" and (absf(pz) < 3.6 or solid(px, pz)):
			return
		if map == "keep" and ((absf(px) < _keep_hw + 0.5 and pz < _keep_wall_z + 3.0 and pz > _keep_donjon_z - 5.0) or solid(px, pz)):
			return
		if map == "meadow" and pz > edge - 1.0 and absf(pz - stream_z(px)) < STREAM_HALF_W + 0.65:
			return
		if (map == "ford" or map == "bridge") and absf(pz - stream_z(px)) < _river_hw() + 0.8:
			return
		if map == "sunken_road" and absf(pz) < _sr_lane_hw + 0.4:
			return
		if map == "meadow":
			var pos2 := Vector2(px, pz)
			if pos2.distance_to(_farm_pos) < 6.0 or pos2.distance_to(_barn_pos) < 4.2 or pos2.distance_to(_ruin_pos) < 4.0:
				return
		var py := ground(px, pz)
		var b := Basis.from_euler(Vector3(randf_range(-0.05, 0.05), randf() * TAU, randf_range(-0.05, 0.05))).scaled(Vector3(sc, sc * h_mult, sc))
		grass_xf.append(Transform3D(b, Vector3(px, py - 0.015, pz)))
		var base_col: Color = pal.pick_random()
		var jitter := randf_range(-0.035, 0.035)
		grass_col.append(base_col.lightened(jitter) if jitter > 0.0 else base_col.darkened(-jitter))

	# 1) Dense drifts hugging perimeter walls & fences
	for line in [
		[Vector2(-bx + 1.3, -bz + 1.0), Vector2(-bx + 1.3, bz - 1.0), 100, Vector2(1.0, 0.0)],
		[Vector2(-half - 2.0, bz - 1.0), Vector2(half + 2.0, bz - 1.0), 100, Vector2(0.0, 1.0)],
		[Vector2(bx - 1.3, -bz + 1.0), Vector2(bx - 1.3, bz - 1.0), 90, Vector2(1.0, 0.0)],
		[Vector2(-half - 2.0, -bz + 1.0), Vector2(half + 2.0, -bz + 1.0), 90, Vector2(0.0, 1.0)],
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
			var gp := p + perp * (side * randf_range(0.45, 2.35)) + Vector2(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
			add_tuft.call(gp.x, gp.y, randf_range(0.95, 1.45), randf_range(0.9, 1.25), grass_dry_pal if randf() < 0.32 else grass_meadow_pal)

	# 2) Lush taller grass drifts lining water banks
	if _has_river():
		var rhw := _river_hw()
		var rspan := half + 42.0
		for _i in 320:
			var px := randf_range(-rspan, rspan)
			var side := -1.0 if randf() < 0.5 else 1.0
			var pz := stream_z(px) + side * randf_range(rhw + 0.75, rhw + 4.8)
			if drift_noise.get_noise_2d(px, pz) < -0.38 and randf() < 0.65:
				continue
			add_tuft.call(px, pz, randf_range(1.0, 1.50), randf_range(0.95, 1.32), grass_bank_pal)

	# 3) Grass skirts nestled around larger boulders
	for rxf in rock_xf:
		var r_scale := rxf.basis.x.length()
		if r_scale < 0.34:
			continue
		var r_pos := rxf.origin
		var r_rad := r_scale * 0.72
		for _j in (2 if r_scale < 0.75 else 3):
			var ang := randf() * TAU
			var dist := r_rad + randf_range(0.12, 0.58)
			add_tuft.call(r_pos.x + cos(ang) * dist, r_pos.z + sin(ang) * dist, randf_range(0.88, 1.38), randf_range(0.9, 1.25), grass_dry_pal if randf() < 0.35 else grass_meadow_pal)

	# 4) Organic meadow drifts across the battlefield (sparse in combat center)
	var gx_span := half + 26.0
	var gz_span := edge + 24.0
	for _i in 4400:
		if grass_xf.size() >= max_tufts:
			break
		var px := randf_range(-gx_span, gx_span)
		var pz := randf_range(-gz_span, gz_span)
		var center_d := Vector2(px / (half * 0.72), pz / (edge * 0.65)).length()
		var wear := _smoothstep(0.32, 1.15, center_d)
		var drift := clampf((drift_noise.get_noise_2d(px, pz) + 0.22) * 1.15, 0.0, 1.0)
		var clump := clampf((clump_noise.get_noise_2d(px, pz) + 0.15) * 1.25, 0.0, 1.0)
		var density := drift * 0.62 + clump * 0.38
		if density < 0.34 or randf() > lerpf(0.14, 1.0, wear) * density:
			continue
		var py := ground(px, pz)
		var pal := grass_dry_pal if (drift_noise.get_noise_2d(px + 37.0, pz - 19.0) > 0.18 or py > 2.2) else grass_meadow_pal
		var sc := lerpf(randf_range(0.60, 0.88), randf_range(0.86, 1.34), wear)
		var h_mult := lerpf(randf_range(0.68, 0.88), randf_range(0.85, 1.22), wear)
		add_tuft.call(px, pz, sc, h_mult, pal)

	var grass_vis_end := 78.0 if size_name == "small" else (88.0 if size_name == "medium" else 96.0)
	_make_multimesh(_build_grass_tuft_mesh(), grass_xf, grass_col, tuft_mat, false, grass_vis_end)

	# Wildflower clusters
	var flower_xf: Array[Transform3D] = []
	var flower_col: Array[Color] = []
	var flower_pal := [Color(0.92, 0.78, 0.16), Color(0.92, 0.90, 0.80), Color(0.84, 0.24, 0.18), Color(0.34, 0.48, 0.84)]
	for _i in 65:
		var cx := randf_range(-(half + 18.0), half + 18.0)
		var cz := randf_range(-(edge + 10.0), edge + 18.0)
		if absf(cx - road_x(cz)) < 3.0:
			continue
		if _has_river() and absf(cz - stream_z(cx)) < _river_hw() + 1.0:
			continue
		if map == "sunken_road" and absf(cz) < _sr_lane_hw + 1.2:
			continue
		if map == "village" and (absf(cz) < 4.5 or solid(cx, cz)):
			continue
		if map == "keep" and ((absf(cx) < _keep_hw + 1.0 and cz < _keep_wall_z + 3.5 and cz > _keep_donjon_z - 5.5) or solid(cx, cz)):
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
	_make_multimesh(_build_grass_clump_mesh(0.11, 0.14), flower_xf, flower_col, grass_mat, false, 68.0 if size_name == "large" else 0.0)

func _build_mountains() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var extra_r := maxf(half, edge) - 30.0
	for i in 26:
		var ang := float(i) / 26.0 * TAU + randf_range(-0.08, 0.08)
		var rad := randf_range(138.0, 165.0) + extra_r
		var h := randf_range(18.0, 32.0)
		var w := h * randf_range(1.9, 2.6)
		var col := Color(0.24, 0.34, 0.27).lerp(Color(0.30, 0.39, 0.36), randf())
		var xf := Transform3D(Basis(Vector3.UP, randf() * TAU), Vector3(cos(ang) * rad, h * 0.28 - 5.0, sin(ang) * rad))
		_add_cyl(st, xf, 0.0, w, h, 7, col)
	for i in 30:
		var ang := float(i) / 30.0 * TAU + randf_range(-0.07, 0.07)
		var rad := randf_range(185.0, 232.0) + extra_r
		var h := randf_range(40.0, 74.0)
		var w := h * randf_range(1.4, 2.05)
		var base_col := Color(0.30, 0.38, 0.48).lerp(Color(0.38, 0.45, 0.54), randf())
		var peak_col := base_col.lerp(Color(0.76, 0.80, 0.86), 0.55 if h > 54.0 else 0.18)
		var at := Vector3(cos(ang) * rad, h * 0.28 - 9.0, sin(ang) * rad)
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
func _make_multimesh(mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color], mat: Material, cast_shadow: bool, vis_end := 0.0) -> void:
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
	if vis_end > 0.0:
		inst.visibility_range_end = vis_end
		inst.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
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

func _build_grass_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_root := Color(0.50, 0.47, 0.36)
	var col_mid := Color(0.84, 0.86, 0.75)
	var col_tip := Color(1.0, 0.99, 0.84)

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

		emit.call(r_l, n_root, col_root, 0.0)
		emit.call(m_l, n_mid, col_mid, 0.55)
		emit.call(r_r, n_root, col_root, 0.0)
		emit.call(r_r, n_root, col_root, 0.0)
		emit.call(m_l, n_mid, col_mid, 0.55)
		emit.call(m_r, n_mid, col_mid, 0.55)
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
	var faces := [
		[4, 6, 5, 4, 7, 6],
		[1, 3, 0, 1, 2, 3],
		[5, 2, 1, 5, 6, 2],
		[0, 7, 4, 0, 3, 7],
		[7, 2, 6, 7, 3, 2],
		[0, 5, 1, 0, 4, 5],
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
		st.add_vertex(b0); st.add_vertex(t0); st.add_vertex(b1)
		if r_top > 0.001:
			st.add_vertex(b1); st.add_vertex(t0); st.add_vertex(t1)
			st.add_vertex(xf * Vector3(0, hh, 0)); st.add_vertex(t0); st.add_vertex(t1)
		st.add_vertex(xf * Vector3(0, -hh, 0)); st.add_vertex(b1); st.add_vertex(b0)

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
	st.add_vertex(fl); st.add_vertex(ft); st.add_vertex(fr)
	st.add_vertex(br); st.add_vertex(bt); st.add_vertex(bl)
	st.add_vertex(bl); st.add_vertex(ft); st.add_vertex(fl)
	st.add_vertex(bl); st.add_vertex(bt); st.add_vertex(ft)
	st.add_vertex(fr); st.add_vertex(bt); st.add_vertex(br)
	st.add_vertex(fr); st.add_vertex(ft); st.add_vertex(bt)
	st.add_vertex(fl); st.add_vertex(br); st.add_vertex(bl)
	st.add_vertex(fl); st.add_vertex(fr); st.add_vertex(br)
