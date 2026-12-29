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
	"blaster_impact": "res://assets/audio/blaster_impact.wav",
	"force_push": "res://assets/audio/force_push.wav",
	"footstep_sand": "res://assets/audio/footstep_sand.wav",
	"jump_whoosh": "res://assets/audio/jump_whoosh.wav",
	"force_double_jump": "res://assets/audio/force_double_jump.wav",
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
	"sfoil_actuate": "res://assets/audio/sfoil_actuate.wav",
	"hyperspace_jump": "res://assets/audio/hyperspace_jump.ogg",
}

var _cache: Dictionary[String, AudioStream] = {}
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _ambience_player: AudioStreamPlayer


func _ready() -> void:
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
		if key.ends_with("_loop") or key == "mos_vespera_ambience" or key == "cantina_groove":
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


func set_bus_volume_linear(bus_name: StringName, value_0_to_1: float) -> void:
	var bus: int = AudioServer.get_bus_index(bus_name)
	if bus == -1:
		push_error("AudioDirector: unknown bus '%s'" % bus_name)
		return
	AudioServer.set_bus_mute(bus, value_0_to_1 <= 0.001)
	if value_0_to_1 > 0.001:
		AudioServer.set_bus_volume_linear(bus, clampf(value_0_to_1, 0.0, 1.0))
