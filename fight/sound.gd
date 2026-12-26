class_name Sound
extends Node3D
# Procedural battle audio: pre-baked 16-bit mono PCM waveforms, pooled 3D voices,
# per-kind cooldowns/caps, and a looping ambience bed that swells with the fight.

const MIX_RATE := 22050
const POOL_SIZE := 18
const KINDS := ["swing", "clang", "hit", "death", "arrow", "charge"]

# Per-kind tuning: cooldown (s), max concurrent voices, priority, base dB, cull dist (m)
const CFG := {
	"swing":  {"cd": 0.09, "cap": 4, "prio": 1, "db": -16.0, "dist": 52.0},
	"clang":  {"cd": 0.07, "cap": 5, "prio": 3, "db": -11.0, "dist": 68.0},
	"hit":    {"cd": 0.08, "cap": 5, "prio": 2, "db": -12.0, "dist": 62.0},
	"death":  {"cd": 0.24, "cap": 3, "prio": 4, "db": -10.0, "dist": 76.0},
	"arrow":  {"cd": 0.10, "cap": 4, "prio": 2, "db": -15.0, "dist": 64.0},
	"charge": {"cd": 1.60, "cap": 1, "prio": 5, "db":  -7.0, "dist": 120.0},
}

var enabled := false
var intensity := 0.0
var _external_intensity := -1.0

var _banks: Dictionary = {}        # kind -> Array[AudioStreamWAV]
var _pool: Array[AudioStreamPlayer3D] = []
var _voice_kind: Array[String] = []
var _voice_prio: Array[int] = []
var _voice_start: Array[float] = []
var _last_play: Dictionary = {}    # kind -> float (time in s)
var _clock := 0.0
var _poll_timer := 0.0
var _horn_blown := false

var _amb: AudioStreamPlayer
var _amb_db := -26.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 42071
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		enabled = false
		return
	if AudioServer.get_output_device_list().is_empty():
		enabled = false
		return
	_bake_all()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 10.0
		p.max_distance = 85.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.max_db = -1.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		_pool.append(p)
		_voice_kind.append("")
		_voice_prio.append(0)
		_voice_start.append(-99.0)
	for k: String in KINDS:
		_last_play[k] = -99.0
	_amb = AudioStreamPlayer.new()
	_amb.stream = _bake_ambience(6.0)
	_amb.volume_db = _amb_db
	_amb.pitch_scale = 0.96
	add_child(_amb)
	_amb.play()
	enabled = true

func _process(delta: float) -> void:
	if not enabled or _amb == null:
		return
	_clock += delta
	_poll_timer -= delta
	if _poll_timer <= 0.0:
		_poll_timer = 0.25
		_sample_battle_state()
	var target_db := lerpf(-26.0, -14.5, clampf(intensity, 0.0, 1.0))
	_amb_db = lerpf(_amb_db, target_db, minf(1.0, delta * 2.2))
	_amb.volume_db = _amb_db
	_amb.pitch_scale = lerpf(0.95, 1.08, clampf(intensity, 0.0, 1.0))

func set_intensity(value: float) -> void:
	_external_intensity = clampf(value, 0.0, 1.0)
	intensity = _external_intensity

func play(kind: String, at: Vector3) -> void:
	if not enabled or _pool.is_empty() or not CFG.has(kind):
		return
	var cfg: Dictionary = CFG[kind]
	var last_t: float = _last_play.get(kind, -99.0)
	if _clock - last_t < float(cfg["cd"]):
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and cam.global_position.distance_to(at) > float(cfg["dist"]):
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
	var stream: AudioStreamWAV = bank[_rng.randi_range(0, bank.size() - 1)]
	var player := _pool[idx]
	player.stop()
	player.stream = stream
	player.global_position = at
	player.volume_db = float(cfg["db"]) + _rng.randf_range(-2.0, 1.8)
	player.pitch_scale = _rng.randf_range(0.89, 1.13) if kind != "charge" else _rng.randf_range(0.95, 1.05)
	player.max_distance = float(cfg["dist"]) * 1.15
	player.play()
	_voice_kind[idx] = kind
	_voice_prio[idx] = want_prio
	_voice_start[idx] = _clock
	_last_play[kind] = _clock

func _sample_battle_state() -> void:
	if _external_intensity >= 0.0:
		return
	var root := _find_battle_root()
	if root == null:
		return
	var fighting_var: Variant = root.get("fighting")
	var is_fighting: bool = fighting_var is bool and bool(fighting_var)
	if is_fighting and not _horn_blown:
		_horn_blown = true
		var horn_pos := Vector3(0.0, 2.0, -10.0)
		var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam != null:
			horn_pos = cam.global_position + (-cam.global_transform.basis.z * 28.0)
			horn_pos.y = 2.0
		play("charge", horn_pos)
	var men_var: Variant = root.get("men")
	if not (men_var is Array):
		intensity = 0.45 if is_fighting else 0.1
		return
	var men: Array = men_var
	var alive := 0
	var engaged := 0
	for item: Variant in men:
		if not (item is Node):
			continue
		var st_var: Variant = item.get("state")
		var st: String = str(st_var) if st_var != null else ""
		if st == "dead" or st == "gone":
			continue
		alive += 1
		if st in ["duel", "strike", "laststand", "down"]:
			engaged += 2
		elif st in ["march", "flee", "shoot"]:
			engaged += 1
	if alive == 0:
		intensity = 0.08
	else:
		var ratio := clampf(float(engaged) / maxf(24.0, float(alive) * 1.1), 0.0, 1.0)
		intensity = (0.22 + ratio * 0.78) if is_fighting else 0.12

func _find_battle_root() -> Node:
	var p := get_parent()
	if p != null and (p.get("men") != null or p.get("fighting") != null):
		return p
	if p != null:
		var gp := p.get_parent()
		if gp != null and (gp.get("men") != null or gp.get("fighting") != null):
			return gp
	return null

# ---------------------------------------------------------------- baking
func _bake_all() -> void:
	_banks["swing"] = [_bake_swing(0.0), _bake_swing(1.0), _bake_swing(2.0)]
	_banks["clang"] = [_bake_clang(760.0, 0.25), _bake_clang(980.0, 0.0), _bake_clang(620.0, 0.65)]
	_banks["hit"] = [_bake_hit(0.0), _bake_hit(1.0), _bake_hit(2.0)]
	_banks["death"] = [_bake_death(132.0), _bake_death(108.0)]
	_banks["arrow"] = [_bake_arrow(195.0), _bake_arrow(240.0)]
	_banks["charge"] = [_bake_charge(130.8), _bake_charge(146.8)]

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
