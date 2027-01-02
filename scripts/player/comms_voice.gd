class_name CommsVoice
extends CanvasLayer

# Voice chat of the co-op group: sends what the microphone hears while the player holds the talk key, or whenever they
# are loud enough (GameSettings.push_to_talk, mic_threshold), and plays what the others say. A microphone symbol shows while this
# player's voice is really sent, and over the head of every friend who talks.
#
# A packet holds 50 ms as QOA, the sound format Godot can pack and unpack itself: 336 bytes, a fifth of plain sound.
# shortcut: always the system's default microphone, add a choice when somebody has two

const SAMPLE_RATE: int = 16000
const CHUNKS_PER_SEC: int = 20
const CHUNK_SAMPLES: int = SAMPLE_RATE / CHUNKS_PER_SEC
const QOA_HEADER: String = "716f61660000032001003e8003200158"  # the same for every packet, so it is not sent
const HOLD_CHUNKS: int = 10  # speak activation goes on this long after the last loud sound, for the pauses between words
const ICON: Texture2D = preload("res://assets/textures/ui/microphone.svg")

static var level: float = 0.0  # how loud the microphone is, on the scale of mic_threshold; 0 while it is off

var _ptt_active: bool = false
var _ptt_used: bool = false
var _mic_on: bool = false
var _hold: int = 0
var _before := PackedVector2Array()  # the chunk before the last one
var _sent_at: int = -1000
var _heard_at: Dictionary[int, int] = {}
var _peer_players: Dictionary[int, AudioStreamPlayer] = {}
var _symbol: TextureRect


func _ready() -> void:
	_setup_radio_bus_effect()
	_symbol = TextureRect.new()
	_symbol.texture = ICON
	_symbol.modulate = FrontierTheme.COL_BRASS_BRIGHT
	_symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_symbol.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_symbol.offset_left = -72.0
	_symbol.offset_right = -24.0
	_symbol.offset_top = 64.0
	_symbol.offset_bottom = 112.0
	_symbol.visible = false
	add_child(_symbol)
	HolonetNet.voice_packet_received.connect(_on_voice_packet)
	HolonetNet.peer_left_room.connect(_on_peer_left)


func _exit_tree() -> void:
	_set_mic(false)


func _setup_radio_bus_effect() -> void:
	var bus_idx: int = AudioServer.get_bus_index(&"Voice")
	if bus_idx == -1 or AudioServer.get_bus_effect_count(bus_idx) > 0:
		return
	var bp := AudioEffectBandPassFilter.new()
	bp.cutoff_hz = 1350.0
	bp.resonance = 0.65
	AudioServer.add_bus_effect(bus_idx, bp)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("voice_ptt"):
		_ptt_active = true
		_ptt_used = true


func is_transmitting() -> bool:
	return Time.get_ticks_msec() - _sent_at < 150


func _process(_delta: float) -> void:
	if not Input.is_action_pressed("voice_ptt"):  # a menu may have swallowed the release
		_ptt_active = false
	# With push-to-talk the microphone stays off until the key is first used: some headsets sound worse while it is on
	_set_mic(HolonetNet.is_online_coop() and (_ptt_used or not GameSettings.push_to_talk))
	if _mic_on:
		var chunk: int = int(AudioServer.get_input_mix_rate()) / CHUNKS_PER_SEC
		while AudioServer.get_input_frames_available() >= chunk:
			hear(AudioServer.get_input_frames(chunk), chunk * CHUNKS_PER_SEC)
	_symbol.visible = is_transmitting()
	for friend: RemoteHero in get_tree().get_nodes_in_group("remote_heroes"):
		friend.show_talking(Time.get_ticks_msec() - _heard_at.get(friend.peer_id, -1000) < 250)


func _set_mic(on: bool) -> void:
	if on == _mic_on:
		return
	_mic_on = on
	level = 0.0
	if AudioServer.set_input_device_active(on) != OK and on:
		GameEvents.toast_message.emit("Voice chat: no microphone found")


## 50 ms from the microphone
func hear(frames: PackedVector2Array, rate: int) -> void:
	var sum: float = 0.0
	for i in range(0, frames.size(), 8):
		sum += frames[i].length_squared() * 0.5
	level = clampf(linear_to_db(sqrt(sum * 8.0 / frames.size())) / 60.0 + 1.0, 0.0, 1.0)
	if GameSettings.push_to_talk:
		_hold = 1 if _ptt_active else 0
	elif level >= GameSettings.mic_threshold:
		if _hold == 0 and not _before.is_empty():
			_send(_before, rate)  # the first sound of a word is quieter than the rest
		_hold = HOLD_CHUNKS
	if _hold > 0:
		_hold -= 1
		_send(frames, rate)
		_before.clear()
	else:
		_before = frames


func _send(frames: PackedVector2Array, rate: int) -> void:
	_sent_at = Time.get_ticks_msec()
	HolonetNet.send_voice_packet(pack(frames, rate))


static func pack(frames: PackedVector2Array, rate: int) -> PackedByteArray:
	var sound: PackedByteArray = frames.to_byte_array()
	var wav := StreamPeerBuffer.new()
	wav.put_data("RIFF".to_ascii_buffer())
	wav.put_u32(36 + sound.size())
	wav.put_data("WAVEfmt ".to_ascii_buffer())
	wav.put_u32(16)
	wav.put_u16(3)  # float
	wav.put_u16(2)  # stereo
	wav.put_u32(rate)
	wav.put_u32(rate * 8)
	wav.put_u16(8)
	wav.put_u16(32)
	wav.put_data("data".to_ascii_buffer())
	wav.put_u32(sound.size())
	wav.put_data(sound)
	return AudioStreamWAV.load_from_buffer(wav.data_array, {"compress/mode": 2, "force/mono": true, "force/max_rate": true, "force/max_rate_hz": SAMPLE_RATE, "edit/trim": false, "edit/normalize": false}).data.slice(QOA_HEADER.length() / 2)


static func unpack(packet: PackedByteArray) -> PackedVector2Array:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_QOA
	wav.mix_rate = SAMPLE_RATE
	wav.data = QOA_HEADER.hex_decode() + packet
	# Godot's resampler starts two samples late and stops early at the end, a loop gives it the samples it misses
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = CHUNK_SAMPLES
	var playback: AudioStreamPlayback = wav.instantiate_playback()
	playback.start()
	return playback.mix_audio(AudioServer.get_mix_rate() / SAMPLE_RATE, CHUNK_SAMPLES + 2).slice(2)


func _on_voice_packet(peer_id: int, packet: PackedByteArray) -> void:
	if packet.size() != HolonetNet.VOICE_PACKET_BYTES:
		return
	var pb: AudioStreamGeneratorPlayback = _get_or_create_player(peer_id).get_stream_playback()
	if Time.get_ticks_msec() - _heard_at.get(peer_id, -1000) > 250:
		var wait := PackedVector2Array()
		wait.resize(CHUNK_SAMPLES * 2)
		pb.push_buffer(wait)  # 0.1 s in reserve, so a late packet leaves no gap
	_heard_at[peer_id] = Time.get_ticks_msec()
	pb.push_buffer(unpack(packet))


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
	_heard_at.erase(peer_id)
	if _peer_players.has(peer_id):
		var p: AudioStreamPlayer = _peer_players[peer_id]
		_peer_players.erase(peer_id)
		p.queue_free()
