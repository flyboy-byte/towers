class_name Sound
extends Node3D
# Procedural battle audio: pre-baked 16-bit mono PCM waveforms, pooled 3D foley voices,
# a dedicated 2D event pool for battle-wide cues (horn, break, surrender, rally, breach, keep),
# a limited Battle bus so 200v200 clashes never clip into a wall of noise, and ambience ducking.

const MIX_RATE := 22050
const POOL_SIZE := 18
const EVENT_POOL_SIZE := 4
const BUS_NAME := "Battle"
const KINDS := [
	"swing", "clang", "knock", "hit", "death", "arrow", "charge",
	"horn", "call", "roar", "break", "shaken", "surrender", "rally", "ram", "breach", "keep",
]

# Per-kind tuning: cooldown (s), max concurrent voices, priority, base dB, cull dist (m), global (2D)
const CFG := {
	"swing":     {"cd": 0.13, "cap": 3, "prio": 1, "db": -19.0, "dist": 48.0, "global": false},
	"clang":     {"cd": 0.09, "cap": 4, "prio": 3, "db": -12.5, "dist": 66.0, "global": false},
	"knock":     {"cd": 0.08, "cap": 4, "prio": 3, "db": -10.5, "dist": 68.0, "global": false},
	"hit":       {"cd": 0.10, "cap": 4, "prio": 2, "db": -13.5, "dist": 60.0, "global": false},
	"death":     {"cd": 0.28, "cap": 2, "prio": 4, "db": -11.0, "dist": 74.0, "global": false},
	"arrow":     {"cd": 0.13, "cap": 3, "prio": 2, "db": -16.5, "dist": 60.0, "global": false},
	"charge":    {"cd": 2.40, "cap": 1, "prio": 5, "db":  -8.0, "dist": 130.0, "global": false},
	"call":      {"cd": 3.00, "cap": 1, "prio": 4, "db": -16.0, "dist": 999.0, "global": true},
	"roar":      {"cd": 5.00, "cap": 1, "prio": 6, "db":  -7.0, "dist": 999.0, "global": true},
	"horn":      {"cd": 2.50, "cap": 1, "prio": 6, "db":  -6.5, "dist": 999.0, "global": true},
	"break":     {"cd": 2.20, "cap": 1, "prio": 6, "db":  -6.0, "dist": 999.0, "global": true},
	"shaken":    {"cd": 12.0, "cap": 1, "prio": 5, "db":  -9.5, "dist": 999.0, "global": true},
	"surrender": {"cd": 3.00, "cap": 1, "prio": 6, "db":  -6.5, "dist": 999.0, "global": true},
	"rally":     {"cd": 2.20, "cap": 1, "prio": 6, "db":  -6.0, "dist": 999.0, "global": true},
	"ram":       {"cd": 1.60, "cap": 1, "prio": 5, "db":  -6.0, "dist": 160.0, "global": false},
	"breach":    {"cd": 1.40, "cap": 1, "prio": 6, "db":  -5.5, "dist": 999.0, "global": true},
	"keep":      {"cd": 2.20, "cap": 1, "prio": 6, "db":  -6.5, "dist": 999.0, "global": true},
}

var enabled := false
var intensity := 0.0
var _external_intensity := -1.0

var _banks: Dictionary = {}        # kind -> Array[AudioStreamWAV]
var _pool: Array[AudioStreamPlayer3D] = []
var _voice_kind: Array[String] = []
var _voice_prio: Array[int] = []
var _voice_start: Array[float] = []
var _event_pool: Array[AudioStreamPlayer] = []
var _event_start: Array[float] = []
var _last_play: Dictionary = {}    # kind -> float (time in s)
var _last_dist: Dictionary = {}    # kind -> float (distance from camera in m)
var _clock := 0.0
var _poll_timer := 0.0
var _men_poll_timer := 0.0
var _root: Node
var _duck := 0.0                   # 0..1 temporary dip on bed + foley when a major cue plays

# Tracked battle-state transitions so charges, breaks, surrender, rally, ram & keep are all heard
var _horn_blown := false
var _broken_seen := {}             # company key -> true
var _shaken_seen := {}             # company key -> float (told timestamp)
var _rallied_count := 0
var _gave_up_count := 0
var _yield_count := 0
var _over_seen := false
var _works_broken := {}            # piece index/id -> true
var _ram_seen_swing := {}          # ram index -> last p.swing
var _ram_blow := {}                # ram index -> 0..1 cycle synced with engines.gd (2.4s, hits at 0.78)
var _ram_struck := {}              # ram index -> bool for current swing
var _keep_entered := false
var _keep_overtime := false
var _keep_bell_stage := 0          # 0 none, 1 at >=5s, 2 at >=8s

var _amb: AudioStreamPlayer
var _amb_db := -28.0
var _waiting := false             # the foot stand before the wall
var _beaten := false              # one side is down to a few
var _most := [0, 0]
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 42071
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		enabled = false
		return
	if AudioServer.get_output_device_list().is_empty():
		enabled = false
		return
	_ensure_bus()
	_bake_all()
	_record_all()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.bus = BUS_NAME
		p.unit_size = 11.0
		p.max_distance = 90.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_db = -1.5
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_pool.append(p)
		_voice_kind.append("")
		_voice_prio.append(0)
		_voice_start.append(-99.0)
	for i in EVENT_POOL_SIZE:
		var ep := AudioStreamPlayer.new()
		ep.bus = BUS_NAME
		add_child(ep)
		_event_pool.append(ep)
		_event_start.append(-99.0)
	for k: String in KINDS:
		_last_play[k] = -99.0
	_amb = AudioStreamPlayer.new()
	_amb.bus = BUS_NAME
	_amb.stream = _bake_ambience(6.0)
	_amb.volume_db = _amb_db
	_amb.pitch_scale = 0.96
	add_child(_amb)
	_amb.play()
	enabled = true

func _ensure_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_NAME)
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_NAME)
		AudioServer.set_bus_send(idx, "Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLimiter:
			has_limiter = true
			break
	if not has_limiter:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.5
		lim.threshold_db = -6.0
		lim.soft_clip_db = 2.0
		AudioServer.add_bus_effect(idx, lim)

func _process(delta: float) -> void:
	if not enabled or _amb == null:
		return
	var dt := minf(delta, 0.1)
	_clock += dt
	_duck = maxf(0.0, _duck - dt * 0.75)
	_poll_timer -= dt
	if _poll_timer <= 0.0:
		_poll_timer = 0.12
		_sample_battle_state(0.12)
	var target_db := lerpf(-28.0, -17.0, clampf(intensity, 0.0, 1.0)) - _duck * 5.5
	if _waiting:
		target_db -= 8.0
	_amb_db = lerpf(_amb_db, target_db, minf(1.0, dt * 3.0))
	_amb.volume_db = _amb_db
	_amb.pitch_scale = lerpf(0.95, 1.06, clampf(intensity, 0.0, 1.0)) * (0.86 if _beaten else 1.0)

func set_intensity(value: float) -> void:
	_external_intensity = clampf(value, 0.0, 1.0)
	intensity = _external_intensity

func play(kind: String, at: Vector3) -> void:
	if not enabled or _pool.is_empty() or not CFG.has(kind):
		return
	# fight.gd's _down() calls fx.sound("charge", ...) when a wall/gate breaks; swap to breach
	if kind == "charge" and _is_near_fresh_breach(at):
		kind = "breach"
	var cfg: Dictionary = CFG[kind]
	var is_global: bool = bool(cfg["global"])
	if is_global:
		var last_g: float = _last_play.get(kind, -99.0)
		if _clock - last_g < float(cfg["cd"]):
			return
		_play_event(kind, cfg)
		return
	if not at.is_finite():
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var dist := cam.global_position.distance_to(at) if cam != null else 0.0
	if cam != null and dist > float(cfg["dist"]):
		return
	var last_t: float = _last_play.get(kind, -99.0)
	var last_d: float = _last_dist.get(kind, 999.0)
	var cd := float(cfg["cd"])
	# let a close blow cut through a cooldown set by a distant one
	if dist < 14.0 and last_d > dist + 6.0:
		cd *= 0.35
	if _clock - last_t < cd:
		return
	var active_of_kind := 0
	var free_idx := -1
	var steal_idx := -1
	var steal_prio := 999
	var steal_age := 999999.0
	var want_prio: int = int(cfg["prio"])
	for i in POOL_SIZE:
		var p := _pool[i]
		if p.playing:
			if _voice_kind[i] == kind:
				active_of_kind += 1
			var vp: int = _voice_prio[i]
			var vs: float = _voice_start[i]
			if vp < steal_prio or (vp == steal_prio and vs < steal_age):
				steal_prio = vp
				steal_age = vs
				steal_idx = i
		elif free_idx < 0:
			free_idx = i
	if active_of_kind >= int(cfg["cap"]):
		return
	var idx := free_idx
	if idx < 0:
		if steal_idx >= 0 and steal_prio <= want_prio:
			idx = steal_idx
		else:
			return
	var bank: Array = _banks[kind]
	var stream: AudioStream = bank[_rng.randi_range(0, bank.size() - 1)]
	var player := _pool[idx]
	player.stop()
	player.stream = stream
	player.global_position = at
	var duck_db := -_duck * 3.5 if want_prio <= 3 else 0.0
	player.volume_db = float(cfg["db"]) + _rng.randf_range(-1.8, 1.5) + duck_db
	player.pitch_scale = _rng.randf_range(0.89, 1.13) if want_prio <= 4 else _rng.randf_range(0.95, 1.05)
	player.max_distance = float(cfg["dist"]) * 1.15
	player.unit_size = 32.0 if kind == "charge" else 11.0      # a charge is heard before it is seen
	player.play()
	_voice_kind[idx] = kind
	_voice_prio[idx] = want_prio
	_voice_start[idx] = _clock
	_last_play[kind] = _clock
	_last_dist[kind] = dist
	if want_prio >= 5:
		_duck = maxf(_duck, 0.7)

func _play_event(kind: String, cfg: Dictionary) -> void:
	if _event_pool.is_empty():
		return
	var idx := -1
	var oldest := 999999.0
	for i in _event_pool.size():
		if not _event_pool[i].playing:
			idx = i
			break
		if _event_start[i] < oldest:
			oldest = _event_start[i]
			idx = i
	var bank: Array = _banks[kind]
	var stream: AudioStream = bank[_rng.randi_range(0, bank.size() - 1)]
	var ep := _event_pool[idx]
	ep.stop()
	ep.stream = stream
	ep.volume_db = float(cfg["db"]) + _rng.randf_range(-0.8, 0.8)
	ep.pitch_scale = _rng.randf_range(0.97, 1.03)
	ep.play()
	_event_start[idx] = _clock
	_last_play[kind] = _clock
	_duck = maxf(_duck, 0.95 if int(cfg["prio"]) >= 6 else 0.65)

func _is_near_fresh_breach(at: Vector3) -> bool:
	for i in Works.pieces.size():
		var p: Dictionary = Works.pieces[i]
		if p.get("broken", false) and not _works_broken.has(i) and p.get("type", "") in ["wall", "gate", "tower", "barricade", "belfry", "ram", "mantlet"]:
			var px := float(p.get("x", 0.0))
			var pz := float(p.get("z", 0.0))
			if absf(at.x - px) < 2.5 and absf(at.z - pz) < 2.5:
				_works_broken[i] = true
				return true
	return false

func _sample_battle_state(poll_dt: float) -> void:
	var root := _find_battle_root()
	if root == null:
		return
	var fighting_var: Variant = root.get("fighting")
	var is_fighting: bool = fighting_var is bool and bool(fighting_var)
	var over_var: Variant = root.get("over")
	var is_over: bool = over_var is bool and bool(over_var)

	if not is_fighting and _horn_blown and not is_over:
		# Rematch / reset
		_horn_blown = false
		_broken_seen.clear()
		_shaken_seen.clear()
		_rallied_count = 0
		_gave_up_count = 0
		_yield_count = 0
		_over_seen = false
		_works_broken.clear()
		_ram_seen_swing.clear()
		_ram_blow.clear()
		_ram_struck.clear()
		_keep_entered = false
		_keep_overtime = false
		_keep_bell_stage = 0
		_most = [0, 0]
		_beaten = false

	if is_fighting and not _horn_blown:
		_horn_blown = true
		play("horn", Vector3.ZERO)

	var siege = root.get("siege")
	_waiting = is_fighting and Siege.on and siege != null and siege.open_at < 0.0 and root.battle_time() > 6.0
	if is_fighting:
		var up := [0, 0]
		for u in root.men:
			if u.alive() and u.state != "flee":
				up[u.team] += 1
		_beaten = false
		for team in 2:
			_most[team] = maxi(_most[team], up[team])
			_beaten = _beaten or up[team] <= _most[team] * 0.3
		_poll_companies(root)
		_poll_rally(root)
		_poll_surrender(root, is_over)
		_poll_works_and_siege(root, poll_dt)

	if _external_intensity >= 0.0:
		return
	_men_poll_timer -= poll_dt
	if _men_poll_timer > 0.0:
		return
	_men_poll_timer = 0.35
	var men_var: Variant = root.get("men")
	if not (men_var is Array):
		intensity = 0.45 if is_fighting else 0.1
		return
	var men: Array = men_var
	var alive := 0
	var engaged := 0
	var yielding := 0
	for item: Variant in men:
		if item is Unit:
			var u := item as Unit
			var st := u.state
			if st == "dead" or st == "gone":
				continue
			alive += 1
			if st == "yield":
				yielding += 1
			elif st in ["duel", "strike", "laststand", "down"]:
				engaged += 2
			elif st in ["march", "flee", "shoot"]:
				engaged += 1
		elif item is Node:
			var st_var: Variant = item.get("state")
			var st: String = str(st_var) if st_var != null else ""
			if st == "dead" or st == "gone":
				continue
			alive += 1
			if st == "yield":
				yielding += 1
			elif st in ["duel", "strike", "laststand", "down"]:
				engaged += 2
			elif st in ["march", "flee", "shoot"]:
				engaged += 1
	if is_fighting and yielding > _yield_count:
		play("surrender", Vector3.ZERO)
	_yield_count = yielding
	if alive == 0:
		intensity = 0.08
	else:
		var ratio := clampf(float(engaged) / maxf(24.0, float(alive) * 1.1), 0.0, 1.0)
		intensity = (0.20 + ratio * 0.80) if is_fighting else 0.12

func _poll_companies(root: Node) -> void:
	var comps_var: Variant = root.get("companies")
	if not (comps_var is Dictionary):
		return
	var comps: Dictionary = comps_var
	for key: Variant in comps:
		var c_var: Variant = comps[key]
		if not (c_var is Dictionary):
			continue
		var c: Dictionary = c_var
		if c.get("broken", false) and not _broken_seen.has(key):
			_broken_seen[key] = true
			play("break", Vector3.ZERO)
		var told := float(c.get("told", -99.0))
		if told > -90.0 and told != float(_shaken_seen.get(key, -99.0)):
			_shaken_seen[key] = told
			play("shaken", Vector3.ZERO)

func _poll_rally(root: Node) -> void:
	var cmd_var: Variant = root.get("command")
	if cmd_var == null:
		return
	var ral_var: Variant = cmd_var.get("rallied")
	if ral_var is Dictionary:
		var n := (ral_var as Dictionary).size()
		if n > _rallied_count:
			play("rally", Vector3.ZERO)
		_rallied_count = n

func _poll_surrender(root: Node, is_over: bool) -> void:
	var acc_var: Variant = root.get("accord")
	if acc_var != null:
		var gu_var: Variant = acc_var.get("gave_up")
		if gu_var is Dictionary:
			var n := (gu_var as Dictionary).size()
			if n > _gave_up_count:
				play("surrender", Vector3.ZERO)
			_gave_up_count = n
	if is_over and not _over_seen:
		_over_seen = true
		_poll_end(root)

# Won, or only watched: the men who are left shout, and a horn over them. Lost, or nobody's: the falling horn.
func _poll_end(root: Node) -> void:
	var won := int(root.get("winner"))
	var reins: Variant = root.get("reins")
	if won < 0 or reins != null and int(reins.team) != won:
		play("surrender", Vector3.ZERO)
		return
	_last_play["roar"] = -99.0      # they may have shouted a moment ago, but this one is owed
	play("roar", Vector3.ZERO)
	play("rally", Vector3.ZERO)

func _poll_works_and_siege(root: Node, poll_dt: float) -> void:
	for i in Works.pieces.size():
		var p: Dictionary = Works.pieces[i]
		if p.get("broken", false) and not _works_broken.has(i):
			_works_broken[i] = true
			if p.get("type", "") in ["gate", "wall", "tower", "ram", "belfry", "mantlet", "barricade"]:
				play("breach", Vector3(float(p.get("x", 0.0)), 0.0, float(p.get("z", 0.0))))
	var siege_var: Variant = root.get("siege")
	if siege_var == null:
		return
	var eng_var: Variant = siege_var.get("engines")
	if eng_var is Array:
		var sp_var: Variant = root.get("speed")
		var sp := clampf(float(sp_var), 0.0, 4.0) if (sp_var is float or sp_var is int) else 1.0
		var dt := poll_dt * sp
		for i in (eng_var as Array).size():
			var p_var: Variant = (eng_var as Array)[i]
			if not (p_var is Dictionary):
				continue
			var p: Dictionary = p_var
			if p.get("type", "") != "ram" or p.get("broken", false):
				continue
			var sw := float(p.get("swing", -1.0))
			var prev := float(_ram_seen_swing.get(i, -1.0))
			_ram_seen_swing[i] = sw
			var swinging := sw >= 0.0 and sw != prev
			var blow := float(_ram_blow.get(i, 0.0))
			if swinging or blow > 0.0:
				blow += dt / 2.4
				if not bool(_ram_struck.get(i, false)) and blow >= 0.78:
					_ram_struck[i] = true
					play("ram", Vector3(float(p.get("x", 0.0)), 1.5, float(p.get("z", 0.0))))
				if blow >= 1.0:
					blow = blow - 1.0 if swinging else 0.0
					_ram_struck[i] = false
				_ram_blow[i] = blow
	var inside_v: Variant = siege_var.get("inside")
	var inside := int(inside_v) if inside_v != null else 0
	if inside > 0 and not _keep_entered:
		_keep_entered = true
		play("keep", Vector3.ZERO)
	var overtime_v: Variant = siege_var.get("overtime")
	var overtime := bool(overtime_v) if overtime_v != null else false
	if overtime and not _keep_overtime:
		_keep_overtime = true
		play("keep", Vector3.ZERO)
	var held_v: Variant = siege_var.get("held")
	var held := float(held_v) if held_v != null else 0.0
	if held >= 8.0 and _keep_bell_stage < 2:
		_keep_bell_stage = 2
		play("keep", Vector3.ZERO)
	elif held >= 5.0 and _keep_bell_stage < 1:
		_keep_bell_stage = 1
		play("keep", Vector3.ZERO)

func _find_battle_root() -> Node:
	if _root != null and is_instance_valid(_root):
		return _root
	var p := get_parent()
	if p != null and (p.get("men") != null or p.get("fighting") != null):
		_root = p
		return _root
	if p != null:
		var gp := p.get_parent()
		if gp != null and (gp.get("men") != null or gp.get("fighting") != null):
			_root = gp
			return _root
	return null

# Real recordings where we have them (fight/sounds/PROVENANCE.md); the rest stays made up
const RECORDED := {
	"clang": ["metal_1", "metal_2", "metal_3", "blade_1", "blade_2", "blade_3"],
	"knock": ["wood_1", "wood_2", "wood_3"],
	"swing": ["swish_1", "swish_2", "swish_3"],
	"arrow": ["bow_1"],
	"ram": ["ram_1", "ram_2"],
	"breach": ["fall_1", "fall_2"],
	"roar": ["roar_1", "roar_2"],
}

func _record_all() -> void:
	for kind: String in RECORDED:
		var bank := []
		for name: String in RECORDED[kind]:
			var stream = load("res://sounds/%s.ogg" % name)
			if stream:
				bank.append(stream)
		if not bank.is_empty():
			_banks[kind] = bank

# ---------------------------------------------------------------- baking
func _bake_all() -> void:
	_banks["swing"] = [_bake_swing(0.0), _bake_swing(1.0), _bake_swing(2.0)]
	_banks["clang"] = [_bake_clang(760.0, 0.25), _bake_clang(980.0, 0.0), _bake_clang(620.0, 0.65)]
	_banks["knock"] = [_bake_knock(195.0), _bake_knock(162.0), _bake_knock(230.0)]
	_banks["hit"] = [_bake_hit(0.0), _bake_hit(1.0), _bake_hit(2.0)]
	_banks["death"] = [_bake_death(132.0), _bake_death(108.0)]
	_banks["arrow"] = [_bake_arrow(195.0), _bake_arrow(240.0)]
	_banks["charge"] = [_bake_charge(130.8), _bake_charge(146.8)]
	_banks["horn"] = [_bake_horn(110.0), _bake_horn(123.5)]
	_banks["call"] = [_bake_horn(146.8), _bake_horn(164.8)]
	_banks["break"] = [_bake_break(116.5), _bake_break(103.8)]
	_banks["shaken"] = [_bake_shaken(98.0)]
	_banks["surrender"] = [_bake_surrender(110.0)]
	_banks["rally"] = [_bake_rally(130.8), _bake_rally(146.8)]
	_banks["ram"] = [_bake_ram(62.0), _bake_ram(55.0)]
	_banks["breach"] = [_bake_breach(72.0)]
	_banks["keep"] = [_bake_keep_bell(220.0), _bake_keep_bell(196.0)]

func _make_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var n := samples.size()
	var peak := 0.001
	for i in n:
		var a := absf(samples[i])
		if a > peak:
			peak = a
	var norm := 0.92 / peak if peak > 0.92 else 1.0
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var s := clampf(samples[i] * norm, -1.0, 1.0)
		data.encode_s16(i * 2, int(round(s * 32767.0)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n - 1
	return wav

func _noise() -> float:
	return _rng.randf_range(-1.0, 1.0)

func _soft(x: float) -> float:
	return tanh(x)

func _fade_edges(buf: PackedFloat32Array, in_s: int, out_s: int) -> void:
	var n := buf.size()
	for i in mini(in_s, n):
		buf[i] *= float(i) / float(maxi(1, in_s))
	for i in mini(out_s, n):
		buf[n - 1 - i] *= float(i) / float(maxi(1, out_s))

func _bake_swing(variant: float) -> AudioStreamWAV:
	var dur := 0.22 + variant * 0.03
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var hp_prev := 0.0
	var peak_f := 1150.0 + variant * 210.0
	for i in n:
		var u := float(i) / float(n)
		var env := sin(pow(u, 0.78) * PI)
		var fc := 280.0 + (peak_f - 280.0) * sin(u * PI)
		var alpha := clampf(TAU * fc / MIX_RATE, 0.02, 0.85)
		var x := _noise()
		lp += alpha * (x - lp)
		var bp := lp - hp_prev
		hp_prev = lerpf(hp_prev, lp, 0.06)
		buf[i] = _soft(bp * 2.2) * env * 0.8
	_fade_edges(buf, 80, 260)
	return _make_wav(buf)

func _bake_clang(base_hz: float, wood_mix: float) -> AudioStreamWAV:
	var dur := 0.42 if wood_mix < 0.4 else 0.34
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [1.0, 1.47, 2.09, 2.76, 3.62, 4.91]
	var amps := [0.34, 0.28, 0.24, 0.18, 0.13, 0.08]
	var decays := [6.5, 8.2, 10.5, 13.0, 17.5, 24.0]
	var phases := PackedFloat32Array()
	phases.resize(ratios.size())
	for k in ratios.size():
		phases[k] = _rng.randf_range(0.0, TAU)
	var wood_ph := 0.0
	var hp_last := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var ring := 0.0
		for k in ratios.size():
			var hz := base_hz * float(ratios[k]) * (1.0 + 0.008 * exp(-t * 35.0))
			phases[k] += TAU * hz / MIX_RATE
			ring += sin(phases[k]) * float(amps[k]) * exp(-t * float(decays[k]))
		var x := _noise()
		var hp := x - hp_last
		hp_last = x
		var spark := hp * exp(-t * 95.0) * 0.55
		wood_ph += TAU * lerpf(190.0, 88.0, minf(1.0, t * 14.0)) / MIX_RATE
		var wood := sin(wood_ph) * exp(-t * 28.0) * wood_mix * 0.55
		buf[i] = _soft((ring * (1.0 - wood_mix * 0.38) + spark + wood) * 1.45) * 0.88
	_fade_edges(buf, 16, 420)
	return _make_wav(buf)

func _bake_knock(base_hz: float) -> AudioStreamWAV:
	# Hard wooden shield knock: crisp dry crack over hollow oak thump
	var dur := 0.20
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		ph += TAU * lerpf(base_hz, 78.0, minf(1.0, t * 22.0)) / MIX_RATE
		ph2 += TAU * lerpf(base_hz * 2.15, 160.0, minf(1.0, t * 28.0)) / MIX_RATE
		var body := sin(ph) * exp(-t * 26.0) * 0.85 + sin(ph2) * exp(-t * 42.0) * 0.45
		lp += 0.48 * (_noise() - lp)
		var crack := lp * exp(-t * 68.0) * 0.9
		buf[i] = _soft((body + crack) * 1.45) * 0.9
	_fade_edges(buf, 10, 260)
	return _make_wav(buf)

func _bake_hit(variant: float) -> AudioStreamWAV:
	var dur := 0.22 + variant * 0.025
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp_slap := 0.0
	var lp_wet := 0.0
	var wet_prev := 0.0
	var base_f := 125.0 + variant * 18.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var f := lerpf(base_f, 44.0, minf(1.0, t * 12.0))
		ph += TAU * f / MIX_RATE
		var thump := sin(ph) * exp(-t * 19.0) * 0.9
		var x := _noise()
		lp_slap += 0.22 * (x - lp_slap)
		var slap := lp_slap * exp(-t * 36.0) * 0.65
		var wet_env := exp(-pow((t - 0.045) / 0.048, 2.0))
		var wet_fc := lerpf(1250.0, 320.0, minf(1.0, t * 7.0))
		var wet_a := clampf(TAU * wet_fc / MIX_RATE, 0.03, 0.7)
		lp_wet += wet_a * (_noise() - lp_wet)
		var wet_bp := lp_wet - wet_prev
		wet_prev = lerpf(wet_prev, lp_wet, 0.14)
		var am := 0.65 + 0.35 * sin(t * 92.0 + variant * 2.0)
		var wet := wet_bp * wet_env * am * 1.1
		buf[i] = _soft((thump + slap + wet) * 1.35) * 0.85
	_fade_edges(buf, 20, 300)
	return _make_wav(buf)

func _bake_death(base_hz: float) -> AudioStreamWAV:
	var dur := 0.72
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var thud_ph := 0.0
	var lp1 := 0.0
	var lp2 := 0.0
	var lp_thud := 0.0
	var hp_prev := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var u := t / dur
		var pitch := base_hz * lerpf(1.08, 0.56, pow(u, 0.68)) + sin(t * 28.0) * 2.2
		ph = fmod(ph + pitch / MIX_RATE, 1.0)
		var raw := (ph * 2.0 - 1.0) * 0.55 + _noise() * 0.38
		lp1 += 0.13 * (raw - lp1)
		lp2 += 0.28 * (raw - lp2)
		var groan_bp := (lp1 - hp_prev) * 1.3 + lp2 * 0.35
		hp_prev = lerpf(hp_prev, lp1, 0.08)
		var g_env := sin(clampf(t / 0.48, 0.0, 1.0) * PI) * exp(-t * 2.1)
		var fall_t := t - 0.30
		var fall := 0.0
		if fall_t > 0.0:
			thud_ph += TAU * lerpf(92.0, 36.0, minf(1.0, fall_t * 9.0)) / MIX_RATE
			lp_thud += 0.09 * (_noise() - lp_thud)
			fall = (sin(thud_ph) * 0.75 + lp_thud * 1.1) * exp(-fall_t * 11.5)
		buf[i] = _soft((groan_bp * g_env * 0.9 + fall * 0.85) * 1.25) * 0.88
	_fade_edges(buf, 90, 500)
	return _make_wav(buf)

func _bake_arrow(twang_hz: float) -> AudioStreamWAV:
	var dur := 0.28
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var u := t / dur
		var f := twang_hz * (1.0 + 0.24 * exp(-t * 28.0))
		ph += TAU * f / MIX_RATE
		var twang := (sin(ph) * 0.55 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.12) * exp(-t * 19.0)
		var zip_env := exp(-pow((u - 0.30) / 0.22, 2.0))
		var zip_fc := 1400.0 + 2100.0 * sin(u * PI)
		var a := clampf(TAU * zip_fc / MIX_RATE, 0.08, 0.85)
		lp += a * (_noise() - lp)
		var zip := (lp - hp_prev) * zip_env * 1.15
		hp_prev = lerpf(hp_prev, lp, 0.24)
		buf[i] = _soft((twang * 0.85 + zip) * 1.25) * 0.8
	_fade_edges(buf, 12, 320)
	return _make_wav(buf)

func _bake_charge(root_hz: float) -> AudioStreamWAV:
	var dur := 2.05
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	var ph5 := 0.0
	var lp_horn := 0.0
	var lp_crowd := 0.0
	var crowd_prev := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var h_env := clampf(t / 0.28, 0.0, 1.0) * clampf((dur - t) / 0.55, 0.0, 1.0)
		h_env = pow(h_env, 1.15)
		var f1 := root_hz * (1.0 + 0.004 * sin(t * 5.2))
		var f2 := root_hz * 1.007
		var f5 := root_hz * 1.498
		ph1 = fmod(ph1 + f1 / MIX_RATE, 1.0)
		ph2 = fmod(ph2 + f2 / MIX_RATE, 1.0)
		ph5 = fmod(ph5 + f5 / MIX_RATE, 1.0)
		var brass := ((ph1 * 2.0 - 1.0) * 0.42 + (ph2 * 2.0 - 1.0) * 0.34 + (ph5 * 2.0 - 1.0) * 0.24)
		brass += _noise() * 0.06
		var horn_fc := 320.0 + 820.0 * sin(clampf(t / 1.75, 0.0, 1.0) * PI)
		var ha := clampf(TAU * horn_fc / MIX_RATE, 0.04, 0.65)
		lp_horn += ha * (brass - lp_horn)
		var shout_env := smoothstep(0.32, 0.72, t) * clampf((dur - t) / 0.45, 0.0, 1.0)
		var swell := 0.65 + 0.25 * sin(t * 9.0) + 0.15 * sin(t * 17.0)
		lp_crowd += 0.17 * (_noise() - lp_crowd)
		var crowd := (lp_crowd - crowd_prev) * shout_env * swell * 0.85
		crowd_prev = lerpf(crowd_prev, lp_crowd, 0.06)
		buf[i] = _soft((lp_horn * h_env * 1.35 + crowd * 0.75)) * 0.9
	_fade_edges(buf, 160, 1200)
	return _make_wav(buf)

func _bake_horn(root_hz: float) -> AudioStreamWAV:
	# Opening war-horn: deep brass fifth with warm swell
	var dur := 2.4
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var env := clampf(t / 0.35, 0.0, 1.0) * clampf((dur - t) / 0.75, 0.0, 1.0)
		env = pow(env, 1.1)
		var f := root_hz * (1.0 + 0.005 * sin(t * 4.2))
		ph1 = fmod(ph1 + f / MIX_RATE, 1.0)
		ph2 = fmod(ph2 + (f * 1.5) / MIX_RATE, 1.0)
		var raw := (ph1 * 2.0 - 1.0) * 0.6 + (ph2 * 2.0 - 1.0) * 0.32 + _noise() * 0.05
		var fc := 260.0 + 680.0 * sin(clampf(t / 2.0, 0.0, 1.0) * PI)
		lp += clampf(TAU * fc / MIX_RATE, 0.03, 0.55) * (raw - lp)
		buf[i] = _soft(lp * env * 1.5) * 0.9
	_fade_edges(buf, 160, 1400)
	return _make_wav(buf)

func _bake_break(root_hz: float) -> AudioStreamWAV:
	# Company breaking: urgent double war-drum crack + falling minor brass sigh
	var dur := 1.45
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var dph1 := 0.0
	var dph2 := 0.0
	var lp_h := 0.0
	var lp_d1 := 0.0
	var lp_d2 := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var f := root_hz * lerpf(1.06, 0.74, clampf(t / 1.15, 0.0, 1.0))
		ph = fmod(ph + f / MIX_RATE, 1.0)
		var horn_env := clampf(t / 0.14, 0.0, 1.0) * exp(-t * 1.65)
		lp_h += 0.16 * (((ph * 2.0 - 1.0) * 0.8 + _noise() * 0.08) - lp_h)
		dph1 += TAU * lerpf(96.0, 42.0, minf(1.0, t * 10.0)) / MIX_RATE
		lp_d1 += 0.11 * (_noise() - lp_d1)
		var drum := (sin(dph1) * 0.85 + lp_d1 * 0.8) * exp(-t * 11.0)
		var dt2 := t - 0.22
		if dt2 >= 0.0:
			dph2 += TAU * lerpf(92.0, 40.0, minf(1.0, dt2 * 10.0)) / MIX_RATE
			lp_d2 += 0.11 * (_noise() - lp_d2)
			drum += (sin(dph2) * 0.85 + lp_d2 * 0.8) * exp(-dt2 * 11.0)
		buf[i] = _soft(lp_h * horn_env * 1.2 + drum * 0.95) * 0.9
	_fade_edges(buf, 60, 800)
	return _make_wav(buf)

func _bake_shaken(root_hz: float) -> AudioStreamWAV:
	# Tense muted low horn alert for flanked / cut off
	var dur := 1.1
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var env := clampf(t / 0.20, 0.0, 1.0) * clampf((dur - t) / 0.45, 0.0, 1.0)
		var f := root_hz * (1.0 - 0.04 * (t / dur))
		ph = fmod(ph + f / MIX_RATE, 1.0)
		lp += 0.11 * (((ph * 2.0 - 1.0) * 0.75 + _noise() * 0.06) - lp)
		buf[i] = _soft(lp * env * 1.4) * 0.82
	_fade_edges(buf, 90, 600)
	return _make_wav(buf)

func _bake_surrender(root_hz: float) -> AudioStreamWAV:
	# Solemn descending horn pair + slow muffled drum
	var dur := 2.2
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var dph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var f := root_hz * (1.0 if t < 0.75 else 0.7937) # minor third drop
		ph = fmod(ph + f / MIX_RATE, 1.0)
		var env := clampf(t / 0.18, 0.0, 1.0) * exp(-maxf(0.0, t - 0.25) * 1.05)
		lp += 0.12 * (((ph * 2.0 - 1.0) * 0.7 + _noise() * 0.04) - lp)
		dph += TAU * lerpf(78.0, 38.0, minf(1.0, t * 5.0)) / MIX_RATE
		var drum := sin(dph) * exp(-t * 4.5) * 0.65
		buf[i] = _soft(lp * env * 1.25 + drum) * 0.86
	_fade_edges(buf, 120, 1200)
	return _make_wav(buf)

func _bake_rally(root_hz: float) -> AudioStreamWAV:
	# Rising bright horn fifth + rallying shout swell
	var dur := 1.65
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	var lp_s := 0.0
	var prev_s := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var f := root_hz * (1.0 if t < 0.36 else 1.498)
		ph = fmod(ph + f / MIX_RATE, 1.0)
		var env := clampf(t / 0.12, 0.0, 1.0) * clampf((dur - t) / 0.45, 0.0, 1.0)
		var fc := 420.0 + (760.0 if t >= 0.36 else 220.0)
		lp += clampf(TAU * fc / MIX_RATE, 0.04, 0.6) * (((ph * 2.0 - 1.0) * 0.78 + _noise() * 0.05) - lp)
		var s_env := smoothstep(0.28, 0.55, t) * clampf((dur - t) / 0.5, 0.0, 1.0)
		lp_s += 0.18 * (_noise() - lp_s)
		var shout := (lp_s - prev_s) * s_env * 0.75
		prev_s = lerpf(prev_s, lp_s, 0.07)
		buf[i] = _soft(lp * env * 1.35 + shout) * 0.9
	_fade_edges(buf, 80, 900)
	return _make_wav(buf)

func _bake_ram(root_hz: float) -> AudioStreamWAV:
	# Massive iron-capped timber ram impact + deep gate shudder
	var dur := 0.95
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	var lp_cr := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var f := lerpf(root_hz * 1.6, 28.0, minf(1.0, t * 7.5))
		ph += TAU * f / MIX_RATE
		var boom := sin(ph) * exp(-t * 4.8) * 1.25
		lp += 0.12 * (_noise() - lp)
		var thud := lp * exp(-t * 9.0) * 1.15
		lp_cr += 0.35 * (_noise() - lp_cr)
		var crack := lp_cr * exp(-t * 28.0) * 0.85
		buf[i] = _soft((boom + thud + crack) * 1.25) * 0.95
	_fade_edges(buf, 16, 700)
	return _make_wav(buf)

func _bake_breach(root_hz: float) -> AudioStreamWAV:
	# Crashing gate/wall collapse: heavy boom + splintering wood/stone rumble
	var dur := 1.6
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp_r := 0.0
	var lp_c := 0.0
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var f := lerpf(root_hz * 1.8, 26.0, minf(1.0, t * 5.0))
		ph += TAU * f / MIX_RATE
		var boom := sin(ph) * exp(-t * 3.4) * 1.1
		lp_r += 0.08 * (_noise() - lp_r)
		var rumble := lp_r * exp(-t * 1.8) * 1.2
		var crack_env := exp(-t * 7.5) * (0.65 + 0.35 * sin(t * 42.0))
		lp_c += 0.42 * (_noise() - lp_c)
		var crack := lp_c * crack_env * 0.9
		buf[i] = _soft((boom + rumble + crack) * 1.25) * 0.94
	_fade_edges(buf, 20, 1200)
	return _make_wav(buf)

func _bake_keep_bell(root_hz: float) -> AudioStreamWAV:
	# Low iron alarm bell toll for courtyard entry / overtime / rising capture
	var dur := 2.1
	var n := int(dur * MIX_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ratios := [0.5, 1.0, 1.19, 1.5, 2.0, 2.76]
	var amps := [0.35, 0.42, 0.25, 0.22, 0.16, 0.10]
	var decays := [1.4, 1.9, 2.4, 3.1, 4.2, 5.8]
	var phases := PackedFloat32Array()
	phases.resize(ratios.size())
	for i in n:
		var t := float(i) / float(MIX_RATE)
		var bell := 0.0
		for k in ratios.size():
			phases[k] += TAU * root_hz * float(ratios[k]) / MIX_RATE
			bell += sin(phases[k]) * float(amps[k]) * exp(-t * float(decays[k]))
		var strike := _noise() * exp(-t * 65.0) * 0.35
		buf[i] = _soft((bell + strike) * 1.35) * 0.88
	_fade_edges(buf, 12, 1600)
	return _make_wav(buf)

func _bake_ambience(dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var fade := int(0.45 * MIX_RATE)
	var total := n + fade
	var raw := PackedFloat32Array()
	raw.resize(total)
	var wind_lp := 0.0
	var wind_hp := 0.0
	var roar_lp := 0.0
	var roar_hp := 0.0
	var rum_lp := 0.0
	for i in total:
		var t := float(i) / float(MIX_RATE)
		var x1 := _noise()
		var x2 := _noise()
		var x3 := _noise()
		wind_lp += 0.055 * (x1 - wind_lp)
		var wind := (wind_lp - wind_hp) * (0.55 + 0.32 * sin(TAU * t / dur) + 0.18 * sin(TAU * t * 2.0 / dur + 1.1))
		wind_hp = lerpf(wind_hp, wind_lp, 0.015)
		roar_lp += 0.14 * (x2 - roar_lp)
		var roar_mod := 0.55 + 0.28 * sin(TAU * t * 3.0 / dur + 0.6) + 0.17 * sin(TAU * t * 7.0 / dur)
		var roar := (roar_lp - roar_hp) * roar_mod * 0.72
		roar_hp = lerpf(roar_hp, roar_lp, 0.04)
		rum_lp += 0.018 * (x3 - rum_lp)
		raw[i] = _soft((wind * 0.55 + roar * 0.75 + rum_lp * 1.1) * 1.1) * 0.75
	# Crossfade tail into head for a click-free seamless loop
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i in n:
		if i < fade:
			var w := float(i) / float(fade)
			buf[i] = raw[i] * w + raw[n + i] * (1.0 - w)
		else:
			buf[i] = raw[i]
	return _make_wav(buf, true)
