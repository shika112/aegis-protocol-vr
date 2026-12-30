extends Node
## Procedural multi-layered 16-bit PCM spatial audio & adaptive tactical synthwave music engine.

const MIX_RATE := 44100

var _streams := {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d_idx: int = 0
var _pool_2d_idx: int = 0
var _bgm_player: AudioStreamPlayer
var _combat_intensity: float = 0.0

func _ready() -> void:
	_synthesize_all_sfx()
	_init_pools()
	_start_ambient_bgm()

func _process(delta: float) -> void:
	if _bgm_player and _bgm_player.playing:
		var target_db := -4.5 if (GameData.in_run and _combat_intensity > 0.1) else -8.5
		_bgm_player.volume_db = lerpf(_bgm_player.volume_db, target_db, delta * 2.0)
	_combat_intensity = maxf(0.0, _combat_intensity - delta * 0.25)

func pulse_combat_intensity() -> void:
	_combat_intensity = 1.0

func _init_pools() -> void:
	for i in range(24):
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 5.5
		p3.max_distance = 36.0
		p3.attenuation_filter_cutoff_hz = 16000.0
		p3.bus = &"SFX"
		add_child(p3)
		_pool_3d.append(p3)

	for i in range(10):
		var p2 := AudioStreamPlayer.new()
		p2.bus = &"UI"
		add_child(p2)
		_pool_2d.append(p2)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = &"Music"
	_bgm_player.volume_db = -8.5
	add_child(_bgm_player)

func play_3d(sfx_name: String, world_pos: Vector3, volume_db: float = 0.0, pitch_jitter: float = 0.05, bus_name: StringName = &"SFX") -> void:
	if not _streams.has(sfx_name) or _pool_3d.is_empty():
		return
	var p := _pool_3d[_pool_3d_idx]
	_pool_3d_idx = (_pool_3d_idx + 1) % _pool_3d.size()
	p.stop()
	p.stream = _streams[sfx_name]
	p.global_position = world_pos
	p.volume_db = volume_db
	p.bus = bus_name
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	p.play()

func play_2d(sfx_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not _streams.has(sfx_name) or _pool_2d.is_empty():
		return
	var p := _pool_2d[_pool_2d_idx]
	_pool_2d_idx = (_pool_2d_idx + 1) % _pool_2d.size()
	p.stop()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()

func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(samples[i] * 32760.0), -32767, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _synthesize_all_sfx() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261228

	# 1. Carbine Shot (Punchy sub-thump + supersonic crack + metallic bolt)
	_streams["shot_carbine"] = _synth_gunshot(rng, 0.24, 155.0, 46.0, 0.58, 0.78, 2200.0)
	# 2. Shotgun Blast (Massive chest punch + wide blast tail)
	_streams["shot_shotgun"] = _synth_gunshot(rng, 0.42, 115.0, 34.0, 0.88, 0.95, 1450.0)
	# 3. SMG Pulse Shot (Snappy high-tech crack)
	_streams["shot_smg"] = _synth_gunshot(rng, 0.16, 220.0, 68.0, 0.45, 0.65, 3400.0)
	# 4. Pistol Shot (Crisp 9mm tactical pop)
	_streams["shot_pistol"] = _synth_gunshot(rng, 0.20, 185.0, 58.0, 0.50, 0.72, 2600.0)

	# 5. Mechanical Gun Handling
	_streams["dry_fire"] = _synth_click_seq(rng, [0.0], [3400.0], 0.045, 0.65)
	_streams["mag_out"] = _synth_click_seq(rng, [0.0, 0.055], [1400.0, 920.0], 0.14, 0.65)
	_streams["mag_in"] = _synth_click_seq(rng, [0.0, 0.042], [950.0, 2150.0], 0.15, 0.85)
	_streams["bolt_rack"] = _synth_click_seq(rng, [0.0, 0.075], [1850.0, 2750.0], 0.19, 0.92)
	_streams["casing_drop"] = _synth_metallic_ping(rng, 0.11, 4600.0, 6900.0, 0.32)

	# 6. Combat Impacts & Satisfaction Feedback
	_streams["hit_armor"] = _synth_click_seq(rng, [0.0], [540.0], 0.09, 0.75)
	_streams["hit_headshot"] = _synth_headshot_ding(rng)
	_streams["shield_hit"] = _synth_sci_sweep(rng, 0.16, 980.0, 320.0, 0.65)
	_streams["shield_break"] = _synth_shield_shatter(rng)
	_streams["player_hit"] = _synth_gunshot(rng, 0.22, 95.0, 32.0, 0.85, 0.5, 800.0)

	# 7. Grenade & Explosions
	_streams["grenade_pin"] = _synth_metallic_ping(rng, 0.14, 3100.0, 4800.0, 0.6)
	_streams["grenade_beep"] = _synth_tone(0.065, 2450.0, 0.55)
	_streams["explosion"] = _synth_explosion(rng, 0.75)
	_streams["emp_blast"] = _synth_sci_sweep(rng, 0.55, 1600.0, 55.0, 0.95)

	# 8. Enemy Spatial Telegraphs & UI
	_streams["enemy_fire"] = _synth_sci_sweep(rng, 0.19, 1350.0, 240.0, 0.78)
	_streams["sniper_charge"] = _synth_sci_sweep(rng, 0.52, 420.0, 2100.0, 0.72)
	_streams["enemy_down"] = _synth_sci_sweep(rng, 0.28, 620.0, 95.0, 0.75)
	_streams["ui_click"] = _synth_tone(0.045, 1480.0, 0.42)
	_streams["ui_upgrade"] = _synth_chord([523.25, 659.25, 783.99, 1046.5], 0.36, 0.55)
	_streams["room_clear"] = _synth_chord([440.0, 554.37, 659.25, 880.0], 0.58, 0.65)

	# 9. Zero-attenuation 2D Hitmarkers, Kill Confirmation, Heartbeat & Relic SFX
	_streams["hitmarker_tick"] = _synth_click_seq(rng, [0.0], [2680.0], 0.032, 0.55)
	_streams["hitmarker_crit"] = _synth_metallic_ping(rng, 0.085, 3150.0, 4720.0, 0.72)
	_streams["kill_confirm"] = _synth_headshot_ding(rng)
	_streams["low_hp_heartbeat"] = _synth_click_seq(rng, [0.0, 0.19], [78.0, 62.0], 0.36, 0.85)
	_streams["coin_chime"] = _synth_metallic_ping(rng, 0.22, 3950.0, 5920.0, 0.68)
	_streams["chrono_slow"] = _synth_sci_sweep(rng, 0.42, 920.0, 140.0, 0.78)

func _synth_gunshot(rng: RandomNumberGenerator, dur: float, f_start: float, f_end: float, sub_amp: float, noise_amp: float, cutoff_hz: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lp := 0.0
	var rc := 1.0 / (TAU * cutoff_hz)
	var dt := 1.0 / float(MIX_RATE)
	var alpha := dt / (rc + dt)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var prog := t / dur
		var freq := lerpf(f_start, f_end, minf(1.0, prog * 4.5))
		phase += TAU * freq * dt
		var sub := sin(phase) * exp(-t * 24.0) * sub_amp
		var transient := (1.0 if t < 0.0035 else 0.0) * sin(t * TAU * 3600.0) * 0.75
		var raw_noise := rng.randf_range(-1.0, 1.0)
		lp += alpha * (raw_noise - lp)
		var crack := lp * exp(-t * (11.5 / dur * 0.25 + 9.0)) * noise_amp * 2.1
		var bolt := sin(TAU * 2350.0 * t) * exp(-absf(t - 0.055) * 95.0) * 0.22
		out[i] = tanh((sub + transient + crack + bolt) * 1.45) * 0.92
	return _make_wav(out)

func _synth_click_seq(rng: RandomNumberGenerator, offsets: Array, freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var v := 0.0
		for k in range(offsets.size()):
			var dt_k := t - float(offsets[k])
			if dt_k >= 0.0:
				var f := float(freqs[k])
				v += (sin(TAU * f * dt_k) * 0.65 + rng.randf_range(-0.6, 0.6)) * exp(-dt_k * 85.0)
		out[i] = clampf(v * amp, -0.95, 0.95)
	return _make_wav(out)

func _synth_metallic_ping(rng: RandomNumberGenerator, dur: float, f1: float, f2: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var s := (sin(TAU * f1 * t) * 0.6 + sin(TAU * f2 * t) * 0.4 + rng.randf_range(-0.15, 0.15) * exp(-t * 90.0)) * exp(-t * 36.0)
		out[i] = clampf(s * amp, -0.95, 0.95)
	return _make_wav(out)

func _synth_headshot_ding(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 0.24
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var crunch := rng.randf_range(-1.0, 1.0) * exp(-t * 65.0) * 0.65
		var ring := (sin(TAU * 2349.3 * t) * 0.55 + sin(TAU * 3520.0 * t) * 0.45) * exp(-t * 16.5)
		out[i] = tanh((crunch + ring) * 1.25) * 0.88
	return _make_wav(out)

func _synth_sci_sweep(rng: RandomNumberGenerator, dur: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var dt := 1.0 / float(MIX_RATE)
	for i in range(n):
		var t := float(i) * dt
		var f := lerpf(f0, f1, t / dur)
		ph += TAU * f * dt
		var env := sin(minf(1.0, t / 0.012) * PI * 0.5) * exp(-t * (3.8 / dur))
		var sig := (sin(ph) * 0.72 + sin(ph * 2.01) * 0.28 + rng.randf_range(-0.18, 0.18)) * env
		out[i] = clampf(sig * amp, -0.95, 0.95)
	return _make_wav(out)

func _synth_shield_shatter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 0.38
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var chime := (sin(TAU * 1950.0 * t) + sin(TAU * 2870.0 * t) + sin(TAU * 4120.0 * t)) * 0.28 * exp(-t * 14.0)
		var crackle := rng.randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.75
		out[i] = tanh((chime + crackle) * 1.3) * 0.9
	return _make_wav(out)

func _synth_explosion(rng: RandomNumberGenerator, dur: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var ph := 0.0
	var dt := 1.0 / float(MIX_RATE)
	for i in range(n):
		var t := float(i) * dt
		var f := lerpf(92.0, 26.0, minf(1.0, t * 2.5))
		ph += TAU * f * dt
		var sub := sin(ph) * exp(-t * 4.8) * 0.95
		var raw := rng.randf_range(-1.0, 1.0)
		lp += 0.08 * (raw - lp)
		var rumble := lp * exp(-t * 3.6) * 2.4
		out[i] = tanh((sub + rumble) * 1.5) * 0.95
	return _make_wav(out)

func _synth_tone(dur: float, freq: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var env := exp(-t * (28.0 * (0.1 / maxf(0.03, dur))))
		out[i] = sin(TAU * freq * t) * env * amp
	return _make_wav(out)

func _synth_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(MIX_RATE)
		var s := 0.0
		for k in range(freqs.size()):
			var delay := float(k) * 0.035
			if t >= delay:
				var dt_k := t - delay
				s += sin(TAU * float(freqs[k]) * dt_k) * exp(-dt_k * 5.5)
		out[i] = clampf(s / float(freqs.size()) * 1.8 * amp, -0.92, 0.92)
	return _make_wav(out)

func _start_ambient_bgm() -> void:
	# Seamless 8-second (16-beat at 120 BPM) dark tactical sci-fi pulse bass + atmospheric pad
	var dur := 8.0
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var bass_notes := [55.0, 55.0, 65.41, 55.0, 49.0, 49.0, 61.74, 55.0] # A1, C2, G1, B1
	var dt := 1.0 / float(MIX_RATE)
	var bass_ph := 0.0
	for i in range(n):
		var t := float(i) * dt
		var bar_idx := int(t) % 8
		var eighth_t := fmod(t, 0.25)
		var bf := float(bass_notes[bar_idx])
		bass_ph += TAU * bf * dt
		var pulse_env := exp(-eighth_t * 11.5) * minf(1.0, eighth_t / 0.008)
		var bass := (sin(bass_ph) * 0.72 + tanh(sin(bass_ph * 2.0) * 1.6) * 0.28) * pulse_env * 0.34
		var pad := (sin(TAU * 110.0 * t) + sin(TAU * 164.81 * t) * 0.7 + sin(TAU * 220.0 * t + sin(TAU * 0.25 * t)) * 0.45) * 0.075
		out[i] = clampf(bass + pad, -0.85, 0.85)
	_bgm_player.stream = _make_wav(out, true)
	_bgm_player.play()
