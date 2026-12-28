class_name CommsVoice
extends Node

# Push-to-talk (T) squad commlink VoIP relay with graceful headless/no-mic fallback.
# Routes decoded voice frames to the existing Voice audio bus with a subtle radio bandpass filter.

const SAMPLE_RATE: int = 16000
const CHUNK_SAMPLES: int = 800

var _ptt_active: bool = false
var _peer_players: Dictionary[int, AudioStreamPlayer] = {}
var _radio_filter_ready: bool = false


func _ready() -> void:
	_setup_radio_bus_effect()
	if HolonetNet != null:
		HolonetNet.voice_packet_received.connect(_on_voice_packet)
		HolonetNet.peer_left_room.connect(_on_peer_left)


func _setup_radio_bus_effect() -> void:
	var bus_idx: int = AudioServer.get_bus_index(&"Voice")
	if bus_idx == -1 or _radio_filter_ready:
		return
	for i in AudioServer.get_bus_effect_count(bus_idx):
		if AudioServer.get_bus_effect(bus_idx, i) is AudioEffectBandPassFilter:
			_radio_filter_ready = true
			return
	var bp := AudioEffectBandPassFilter.new()
	bp.cutoff_hz = 1350.0
	bp.resonance = 0.65
	AudioServer.add_bus_effect(bus_idx, bp)
	_radio_filter_ready = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("voice_ptt"):
		_ptt_active = true
	elif event.is_action_released("voice_ptt"):
		_ptt_active = false


func is_transmitting() -> bool:
	return _ptt_active and HolonetNet.is_online_coop()


func _on_voice_packet(peer_id: int, pcm_bytes: PackedByteArray, _spatial_mode: bool, _world_pos: Vector3) -> void:
	if pcm_bytes.is_empty():
		return
	var player: AudioStreamPlayer = _get_or_create_player(peer_id)
	var pb := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var sample_count: int = pcm_bytes.size() / 2
	for i in sample_count:
		var s: int = pcm_bytes.decode_s16(i * 2)
		var f: float = clampf(float(s) / 32768.0, -1.0, 1.0)
		pb.push_frame(Vector2(f, f))


func _get_or_create_player(peer_id: int) -> AudioStreamPlayer:
	if _peer_players.has(peer_id):
		return _peer_players[peer_id]
	var p := AudioStreamPlayer.new()
	p.bus = &"Voice"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = float(SAMPLE_RATE)
	gen.buffer_length = 0.35
	p.stream = gen
	add_child(p)
	p.play()
	_peer_players[peer_id] = p
	return p


func _on_peer_left(peer_id: int) -> void:
	if _peer_players.has(peer_id):
		var p: AudioStreamPlayer = _peer_players[peer_id]
		_peer_players.erase(peer_id)
		p.queue_free()
