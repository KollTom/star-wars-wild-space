extends Node

# Manages SFX pooling, seamless loops, and volume routing across default_bus_layout.tres.

const SFX_PATHS: Dictionary[String, String] = {
	"saber_ignite": "res://assets/audio/saber_ignite.wav",
	"saber_retract": "res://assets/audio/saber_retract.wav",
	"saber_hum_loop": "res://assets/audio/saber_hum_loop.ogg",
	"saber_swing_1": "res://assets/audio/saber_swing_1.wav",
	"saber_swing_2": "res://assets/audio/saber_swing_2.wav",
	"saber_swing_heavy": "res://assets/audio/saber_swing_heavy.wav",
	"saber_clash_hit": "res://assets/audio/saber_clash_hit.wav",
	"saber_deflect_perfect": "res://assets/audio/saber_deflect_perfect.wav",
	"saber_deflect_block": "res://assets/audio/saber_deflect_block.wav",
	"blaster_fire": "res://assets/audio/blaster_fire.wav",
	"blaster_enemy_fire": "res://assets/audio/blaster_enemy_fire.wav",
	"repeater_fire": "res://assets/audio/repeater_fire.wav",
	"repeater_spin_loop": "res://assets/audio/repeater_spin_loop.ogg",
	"repeater_overheat": "res://assets/audio/repeater_overheat.wav",
	"blaster_impact": "res://assets/audio/blaster_impact.wav",
	"force_push": "res://assets/audio/force_push.wav",
	"footstep_sand": "res://assets/audio/footstep_sand.wav",
	"jump_whoosh": "res://assets/audio/jump_whoosh.wav",
	"force_double_jump": "res://assets/audio/force_double_jump.wav",
	"crystal_chime": "res://assets/audio/crystal_chime.wav",
	"animal_whistle": "res://assets/audio/creatures/animal_whistle.wav",
	"dodge_roll": "res://assets/audio/dodge_roll.wav",
	"jetpack_loop": "res://assets/audio/jetpack_loop.ogg",
	"grapple_fire": "res://assets/audio/grapple_fire.wav",
	"mos_vespera_ambience": "res://assets/audio/mos_vespera_ambience.ogg",
	"cantina_groove": "res://assets/audio/cantina_groove.ogg",
	"ship_engine_loop": "res://assets/audio/ship_engine_loop.ogg",
	"ship_laser": "res://assets/audio/ship_laser.wav",
	"torpedo_lock": "res://assets/audio/torpedo_lock.wav",
	"torpedo_fire": "res://assets/audio/torpedo_fire.wav",
	"ship_explosion": "res://assets/audio/ship_explosion.wav",
	"lava_fountain": "res://assets/audio/lava_fountain.wav",
	"lava_rumble": "res://assets/audio/lava_rumble.wav",
	"filter_breath": "res://assets/audio/filter_breath.wav",
	"valve_hiss": "res://assets/audio/valve_hiss.wav",
	"sfoil_actuate": "res://assets/audio/sfoil_actuate.wav",
	"hyperspace_jump": "res://assets/audio/hyperspace_jump.ogg",
	"music_main_menu": "res://assets/audio/music_main_menu.ogg",
	"music_kessara": "res://assets/audio/music_kessara.ogg",
	"music_ignis": "res://assets/audio/music_ignis.ogg",
	"music_virelia": "res://assets/audio/music_virelia.ogg",
	"music_space": "res://assets/audio/music_space.ogg",
}

var _cache: Dictionary[String, AudioStream] = {}
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _ambience_player: AudioStreamPlayer
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active_a: bool = true
var _current_music_key: String = ""
var _music_fade_tw: Tween
var _music_duck_tw: Tween
var _level_up_wav: AudioStreamWAV


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		p.max_polyphony = 2
		add_child(p)
		_pool_2d.append(p)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = &"Ambience"
	_ambience_player.volume_db = -6.0
	add_child(_ambience_player)

	_music_a = AudioStreamPlayer.new()
	_music_a.bus = &"Music"
	_music_a.volume_db = -40.0
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = &"Music"
	_music_b.volume_db = -40.0
	add_child(_music_b)


func get_stream(key: String) -> AudioStream:
	if _cache.has(key):
		return _cache[key]
	if not SFX_PATHS.has(key):
		return null
	var path: String = SFX_PATHS[key]
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream != null:
		if key.ends_with("_loop") or key == "mos_vespera_ambience" or key == "cantina_groove" or key.begins_with("music_"):
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
		elif stream is AudioStreamWAV:
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
		_cache[key] = stream
	return stream


func play_sfx(key: String, volume_db: float = 0.0, pitch_jitter: float = 0.06, base_pitch: float = 1.0) -> void:
	var stream: AudioStream = get_stream(key)
	if stream == null or _pool_2d.is_empty():
		return
	var p: AudioStreamPlayer = _pool_2d[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool_2d.size()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.25, base_pitch + randf_range(-pitch_jitter, pitch_jitter))
	p.play()


func play_sfx_3d(key: String, world_pos: Vector3, volume_db: float = 0.0, pitch_jitter: float = 0.06, max_dist: float = 48.0) -> void:
	var stream: AudioStream = get_stream(key)
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"SFX"
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.25, 1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.max_distance = max_dist
	p.unit_size = 6.0
	add_child(p)
	p.global_position = world_pos
	p.finished.connect(p.queue_free)
	p.play()


func play_ambience(key: String, volume_db: float = -7.0) -> void:
	var stream: AudioStream = get_stream(key)
	if stream == null or _ambience_player == null:
		return
	if _ambience_player.stream == stream and _ambience_player.playing:
		return
	_ambience_player.stream = stream
	_ambience_player.volume_db = volume_db
	_ambience_player.play()


func play_music(key: String, fade_sec: float = 1.4, volume_db: float = -7.0) -> void:
	if key == "" or key == _current_music_key:
		return
	var stream: AudioStream = get_stream(key)
	if stream == null or _music_a == null or _music_b == null:
		return
	_current_music_key = key
	if DisplayServer.get_name().begins_with("headless"):
		return
	var incoming: AudioStreamPlayer = _music_b if _music_active_a else _music_a
	var outgoing: AudioStreamPlayer = _music_a if _music_active_a else _music_b
	_music_active_a = not _music_active_a
	incoming.stream = stream
	incoming.volume_db = -42.0
	incoming.play()
	if _music_fade_tw != null and _music_fade_tw.is_valid():
		_music_fade_tw.kill()
	_music_fade_tw = create_tween().set_parallel(true)
	_music_fade_tw.tween_property(incoming, "volume_db", volume_db, maxf(0.1, fade_sec))
	if outgoing.playing:
		_music_fade_tw.tween_property(outgoing, "volume_db", -42.0, maxf(0.1, fade_sec))
		_music_fade_tw.chain().tween_callback(outgoing.stop)


func stop_music(fade_sec: float = 0.8) -> void:
	_current_music_key = ""
	if _music_fade_tw != null and _music_fade_tw.is_valid():
		_music_fade_tw.kill()
	if _music_a == null or _music_b == null:
		return
	_music_fade_tw = create_tween().set_parallel(true)
	if _music_a.playing:
		_music_fade_tw.tween_property(_music_a, "volume_db", -42.0, maxf(0.05, fade_sec))
	if _music_b.playing:
		_music_fade_tw.tween_property(_music_b, "volume_db", -42.0, maxf(0.05, fade_sec))
	_music_fade_tw.chain().tween_callback(func() -> void:
		_music_a.stop()
		_music_b.stop())


func get_current_music_key() -> String:
	return _current_music_key


func _build_level_up_fanfare_wav() -> AudioStreamWAV:
	if _level_up_wav != null:
		return _level_up_wav
	var sample_rate: int = 22050
	var dur: float = 1.65
	var count: int = int(sample_rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	# Warm celebratory brass/chime chord progression (C4 -> E4 -> G4 -> C5 -> E5)
	var notes := [
		[0.00, 0.42, 261.63, 0.24],
		[0.14, 0.48, 329.63, 0.24],
		[0.28, 0.56, 392.00, 0.26],
		[0.44, 1.15, 523.25, 0.30],
		[0.48, 1.12, 659.25, 0.16],
		[0.54, 1.05, 783.99, 0.12],
	]
	for i in count:
		var t: float = float(i) / float(sample_rate)
		var s: float = 0.0
		for n in notes:
			var t0: float = float(n[0])
			var len_s: float = float(n[1])
			if t < t0 or t > t0 + len_s:
				continue
			var lt: float = t - t0
			var env: float = minf(1.0, lt / 0.025) * exp(-lt * (2.6 / maxf(0.2, len_s)))
			var freq: float = float(n[2])
			var amp: float = float(n[3])
			var wave: float = sin(TAU * freq * lt) * 0.72 + sin(TAU * freq * 2.0 * lt) * 0.20 + sin(TAU * freq * 3.0 * lt) * 0.08
			s += wave * env * amp
		s = clampf(s, -0.95, 0.95)
		var pcm: int = int(s * 32767.0)
		data.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	_level_up_wav = wav
	return wav


func play_level_up_fanfare() -> void:
	if DisplayServer.get_name().begins_with("headless"):
		return
	# Light music ducking while fanfare plays
	var active_music: AudioStreamPlayer = _music_a if _music_active_a else _music_b
	if active_music != null and active_music.playing:
		var base_db: float = active_music.volume_db
		if _music_duck_tw != null and _music_duck_tw.is_valid():
			_music_duck_tw.kill()
		_music_duck_tw = create_tween()
		_music_duck_tw.tween_property(active_music, "volume_db", base_db - 7.0, 0.20)
		_music_duck_tw.tween_interval(1.8)
		_music_duck_tw.tween_property(active_music, "volume_db", base_db, 0.90)
	if not _pool_2d.is_empty():
		var p: AudioStreamPlayer = _pool_2d[_pool_idx]
		_pool_idx = (_pool_idx + 1) % _pool_2d.size()
		p.stream = _build_level_up_fanfare_wav()
		p.bus = &"SFX"
		p.volume_db = -3.0
		p.pitch_scale = 1.0
		p.play()


func set_bus_volume_linear(bus_name: StringName, value_0_to_1: float) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus == -1:
		push_error("AudioDirector: unknown bus '%s'" % bus_name)
		return
	AudioServer.set_bus_mute(bus, value_0_to_1 <= 0.001)
	if value_0_to_1 > 0.001:
		AudioServer.set_bus_volume_linear(bus, clampf(value_0_to_1, 0.0, 1.0))
