class_name GameAudioManager
extends Node
## Procedural 16-bit PCM WAV synthesizer and pooled 3D/2D SFX manager listening to EventBus.sfx_requested.

const SAMPLE_RATE: int = 22050
const POOL_3D_SIZE: int = 12
const POOL_GLOBAL_SIZE: int = 4

const GLOBAL_EVENTS: Array[StringName] = [
	&"knight_heal",
	&"knight_death",
	&"checkpoint_rest",
]

@export var enabled: bool = true
@export_range(0.0, 1.0, 0.05) var master_volume_scale: float = 0.85

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_global: Array[AudioStreamPlayer] = []
var _cursor_3d: int = 0
var _cursor_global: int = 0
var _rng := RandomNumberGenerator.new()
var _sfx_bus: StringName = &"Master"
var _last_played_msec: Dictionary[StringName, int] = {}
var _event_bus: GameEventBus


func _ready() -> void:
	_rng.seed = 42197
	_setup_audio_bus()
	_synthesize_all_streams()
	_create_player_pools()

	_event_bus = get_node_or_null("/root/EventBus") as GameEventBus
	if _event_bus and not _event_bus.sfx_requested.is_connected(_on_sfx_requested):
		_event_bus.sfx_requested.connect(_on_sfx_requested)


func _exit_tree() -> void:
	if _event_bus and _event_bus.sfx_requested.is_connected(_on_sfx_requested):
		_event_bus.sfx_requested.disconnect(_on_sfx_requested)
	for p3d: AudioStreamPlayer3D in _pool_3d:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream = null
	for pg: AudioStreamPlayer in _pool_global:
		if is_instance_valid(pg):
			pg.stop()
			pg.stream = null
	_pool_3d.clear()
	_pool_global.clear()
	_streams.clear()


func _setup_audio_bus() -> void:
	var idx: int = AudioServer.get_bus_index("SFX")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.get_bus_count() - 1
		if idx > 0:
			AudioServer.set_bus_name(idx, "SFX")
			AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("SFX") >= 0:
		_sfx_bus = &"SFX"
	else:
		_sfx_bus = &"Master"


func _create_player_pools() -> void:
	for i: int in POOL_3D_SIZE:
		var p3d := AudioStreamPlayer3D.new()
		p3d.name = "SFX3D_%d" % i
		p3d.bus = _sfx_bus
		p3d.unit_size = 5.5
		p3d.max_distance = 32.0
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p3d)
		_pool_3d.append(p3d)

	for i: int in POOL_GLOBAL_SIZE:
		var pg := AudioStreamPlayer.new()
		pg.name = "SFXGlobal_%d" % i
		pg.bus = _sfx_bus
		add_child(pg)
		_pool_global.append(pg)


func _on_sfx_requested(event_name: StringName, world_pos: Vector3) -> void:
	play_sfx(event_name, world_pos)


func play_sfx(event_name: StringName, world_pos: Vector3 = Vector3.ZERO) -> void:
	if not enabled or not _streams.has(event_name):
		return
	var now_msec: int = Time.get_ticks_msec()
	if event_name == &"spider_step":
		var prev_msec: int = int(_last_played_msec.get(event_name, -999))
		if now_msec - prev_msec < 65:
			return
	_last_played_msec[event_name] = now_msec

	var stream: AudioStreamWAV = _streams[event_name]
	var gain_scale: float = _event_volume_db(event_name)
	var pitch_jit: float = _event_pitch_scale(event_name)

	if event_name in GLOBAL_EVENTS or world_pos == Vector3.ZERO and _pool_3d.is_empty():
		if _pool_global.is_empty():
			return
		var player: AudioStreamPlayer = _pool_global[_cursor_global]
		_cursor_global = (_cursor_global + 1) % _pool_global.size()
		player.stream = stream
		player.volume_db = gain_scale + linear_to_db(maxf(0.01, master_volume_scale))
		player.pitch_scale = pitch_jit
		if is_inside_tree():
			player.play()
		return

	if _pool_3d.is_empty():
		return
	var p3d: AudioStreamPlayer3D = _pool_3d[_cursor_3d]
	_cursor_3d = (_cursor_3d + 1) % _pool_3d.size()
	p3d.stream = stream
	p3d.volume_db = gain_scale + linear_to_db(maxf(0.01, master_volume_scale))
	p3d.pitch_scale = pitch_jit
	if p3d.is_inside_tree():
		p3d.global_position = world_pos
		p3d.play()
	else:
		p3d.position = world_pos


func has_sound(event_name: StringName) -> bool:
	return _streams.has(event_name)


func get_stream_count() -> int:
	return _streams.size()


func get_active_3d_count() -> int:
	var c: int = 0
	for p: AudioStreamPlayer3D in _pool_3d:
		if is_instance_valid(p) and p.playing:
			c += 1
	return c


func _event_volume_db(event_name: StringName) -> float:
	match event_name:
		&"spider_step":
			return -11.0
		&"knight_step":
			return -9.0
		&"knight_dodge":
			return -6.0
		&"mace_swing":
			return -5.0
		&"spider_bite_telegraph":
			return -4.0
		&"mace_hit", &"mace_hit_armor":
			return -1.5
		&"knight_death":
			return -1.0
		_:
			return -3.0


func _event_pitch_scale(event_name: StringName) -> float:
	match event_name:
		&"knight_death", &"checkpoint_rest":
			return _rng.randf_range(0.98, 1.02)
		&"spider_step", &"knight_step":
			return _rng.randf_range(0.88, 1.14)
		_:
			return _rng.randf_range(0.93, 1.07)


func _synthesize_all_streams() -> void:
	_streams[&"mace_swing"] = _synth_whoosh(0.18, 340.0, 115.0, 0.55)
	_streams[&"mace_hit"] = _synth_impact(0.20, 125.0, 44.0, 0.35, 0.85)
	_streams[&"mace_hit_armor"] = _synth_metallic_clang(0.26, 610.0, 945.0, 0.82)
	_streams[&"knight_step"] = _synth_tap(0.075, 165.0, 0.52)
	_streams[&"knight_dodge"] = _synth_whoosh(0.22, 420.0, 150.0, 0.48)
	_streams[&"knight_hit"] = _synth_impact(0.19, 105.0, 38.0, 0.48, 0.82)
	_streams[&"knight_heal"] = _synth_heal_chime(0.55)
	_streams[&"knight_death"] = _synth_death_gong(0.95)
	_streams[&"spider_step"] = _synth_chitin_tick(0.036, 1780.0, 0.46)
	_streams[&"spider_bite_telegraph"] = _synth_chitin_hiss(0.28)
	_streams[&"spider_bite"] = _synth_impact(0.14, 240.0, 82.0, 0.55, 0.80)
	_streams[&"spider_spit"] = _synth_acid_spit(0.20)
	_streams[&"venom_impact"] = _synth_venom_splash(0.26)
	_streams[&"checkpoint_rest"] = _synth_bonfire_rest(0.85)


func _build_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i: int in n:
		var clamped: float = clampf(samples[i], -1.0, 1.0)
		var pcm: int = int(roundf(clamped * 32767.0))
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_whoosh(dur: float, f_start: float, f_end: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = sin(PI * pow(u, 0.7)) * amp
		var noise: float = _rng.randf_range(-1.0, 1.0)
		var cutoff: float = clampf(lerpf(f_start, f_end, u) / (SAMPLE_RATE * 0.45), 0.02, 0.65)
		lp = lerpf(lp, noise, cutoff)
		phase += TAU * lerpf(f_start * 0.55, f_end * 0.55, u) / SAMPLE_RATE
		out[i] = (lp * 0.78 + sin(phase) * 0.22) * env
	return _build_wav(out)


func _synth_impact(dur: float, f_start: float, f_end: float, noise_mix: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var body_env: float = exp(-u * 9.5)
		var snap_env: float = exp(-u * 38.0)
		var freq: float = lerpf(f_start, f_end, minf(1.0, u * 3.0))
		phase += TAU * freq / SAMPLE_RATE
		var thud: float = sin(phase) * body_env
		var crack: float = _rng.randf_range(-1.0, 1.0) * snap_env * noise_mix
		out[i] = clampf((thud + crack) * amp, -1.0, 1.0)
	return _build_wav(out)


func _synth_metallic_clang(dur: float, f1: float, f2: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	var p_sub: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = exp(-u * 7.5)
		var sub_env: float = exp(-u * 14.0)
		p1 += TAU * f1 / SAMPLE_RATE
		p2 += TAU * f2 / SAMPLE_RATE
		p_sub += TAU * 120.0 / SAMPLE_RATE
		var ring: float = (sin(p1) * 0.50 + sin(p2) * 0.35 + sin(p2 * 1.41) * 0.20) * env
		var punch: float = (sin(p_sub) * 0.65 + _rng.randf_range(-0.35, 0.35)) * sub_env
		out[i] = (ring * 0.62 + punch * 0.38) * amp
	return _build_wav(out)


func _synth_tap(dur: float, freq: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = exp(-u * 26.0)
		phase += TAU * lerpf(freq, freq * 0.55, u) / SAMPLE_RATE
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.25)
		out[i] = (sin(phase) * 0.55 + lp * 0.45) * env * amp
	return _build_wav(out)


func _synth_chitin_tick(dur: float, freq: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = exp(-u * 42.0)
		phase += TAU * lerpf(freq, freq * 0.68, u) / SAMPLE_RATE
		out[i] = (sin(phase) * 0.72 + _rng.randf_range(-0.28, 0.28)) * env * amp
	return _build_wav(out)


func _synth_chitin_hiss(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var p: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = sin(PI * u) * 0.45
		var fm: float = 1200.0 + sin(u * TAU * 7.0) * 420.0 + u * 450.0
		p += TAU * fm / SAMPLE_RATE
		out[i] = (sin(p) * 0.45 + _rng.randf_range(-0.55, 0.55) * 0.6) * env
	return _build_wav(out)


func _synth_acid_spit(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var p: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = sin(PI * pow(u, 0.55)) * exp(-u * 2.2) * 0.62
		var f: float = lerpf(280.0, 920.0, u)
		p += TAU * f / SAMPLE_RATE
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.32)
		out[i] = (sin(p) * 0.45 + lp * 0.55) * env
	return _build_wav(out)


func _synth_venom_splash(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var p: float = 0.0
	var prev_n: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var sizzle_env: float = exp(-u * 6.5) * 0.60
		var bloop_env: float = exp(-u * 14.0) * 0.50
		p += TAU * lerpf(540.0, 160.0, u) / SAMPLE_RATE
		var n: float = _rng.randf_range(-1.0, 1.0)
		var hp_n: float = n - prev_n * 0.72
		prev_n = n
		out[i] = clampf(hp_n * sizzle_env * 0.65 + sin(p) * bloop_env, -1.0, 1.0)
	return _build_wav(out)


func _synth_heal_chime(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var freqs: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	var phases: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = minf(1.0, u * 18.0) * exp(-u * 3.6) * 0.52
		var sum_sig: float = 0.0
		for j: int in freqs.size():
			phases[j] += TAU * (freqs[j] + sin(u * TAU * 3.0) * 2.5) / SAMPLE_RATE
			sum_sig += sin(phases[j]) * (1.0 / float(j + 1))
		out[i] = sum_sig * env
	return _build_wav(out)


func _synth_death_gong(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var env: float = minf(1.0, u * 24.0) * exp(-u * 2.8) * 0.78
		p1 += TAU * lerpf(84.0, 68.0, u) / SAMPLE_RATE
		p2 += TAU * lerpf(126.0, 102.0, u) / SAMPLE_RATE
		p3 += TAU * 212.0 / SAMPLE_RATE
		out[i] = (sin(p1) * 0.58 + sin(p2) * 0.28 + sin(p3) * 0.14) * env
	return _build_wav(out)


func _synth_bonfire_rest(dur: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var lp: float = 0.0
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(maxi(count - 1, 1))
		var whoosh_env: float = sin(PI * minf(1.0, u * 1.4)) * exp(-u * 2.5) * 0.48
		var chord_env: float = minf(1.0, u * 8.0) * exp(-u * 2.6) * 0.36
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.14)
		p1 += TAU * 220.0 / SAMPLE_RATE
		p2 += TAU * 329.63 / SAMPLE_RATE
		p3 += TAU * 440.0 / SAMPLE_RATE
		var chord: float = (sin(p1) * 0.45 + sin(p2) * 0.35 + sin(p3) * 0.25) * chord_env
		out[i] = clampf(lp * whoosh_env + chord, -1.0, 1.0)
	return _build_wav(out)
