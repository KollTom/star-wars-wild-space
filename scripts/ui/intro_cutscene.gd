class_name IntroCutscene
extends CanvasLayer

# Skippable letterbox camera flights: the intro for first-time heroes (M7.3) and the short mission scenes (play()).
# Sweeps across Kessara canyon rim, Mos Vespera bazaar, Badlands horizon, and Exile Quarters,
# then invokes the finish callback so the hero spawns inside Exile Quarters with Starter Mission 1 active.

signal cutscene_finished(was_skipped: bool)

const BOTTOM: float = 134.0  # height of the bar with the text
const BEATS: Array[Dictionary] = [
	{
		"secs": 5.0,
		"from_pos": KessaraPlaces.CITY["intro_shots"][0][0],
		"to_pos": KessaraPlaces.CITY["intro_shots"][0][1],
		"look_from": KessaraPlaces.CITY["intro_shots"][0][2],
		"look_to": KessaraPlaces.CITY["intro_shots"][0][3],
		"caption": "Beyond the Core Worlds lies Wild Space — a frontier of forgotten shrines, scavenged steel, and twin-moon skies.",
	},
	{
		"secs": 5.0,
		"from_pos": KessaraPlaces.CITY["intro_shots"][1][0],
		"to_pos": KessaraPlaces.CITY["intro_shots"][1][1],
		"look_from": KessaraPlaces.CITY["intro_shots"][1][2],
		"look_to": KessaraPlaces.CITY["intro_shots"][1][3],
		"caption": "In Mos Vespera, every drifter and exile survives on grit, rumor, and whatever they can forge at a workbench.",
	},
	{
		"secs": 5.0,
		"from_pos": KessaraPlaces.CITY["intro_shots"][2][0],
		"to_pos": KessaraPlaces.CITY["intro_shots"][2][1],
		"look_from": KessaraPlaces.CITY["intro_shots"][2][2],
		"look_to": KessaraPlaces.CITY["intro_shots"][2][3],
		"caption": "You were fleeing with sixty others on the Meridian Star when Imperial fighters shot her down. You got out in an escape pod.",
	},
	{
		"secs": 5.0,
		"from_pos": KessaraPlaces.CITY["intro_shots"][3][0],
		"to_pos": KessaraPlaces.CITY["intro_shots"][3][1],
		"look_from": KessaraPlaces.CITY["intro_shots"][3][2],
		"look_to": KessaraPlaces.CITY["intro_shots"][3][3],
		"caption": "A stall owner found you and gave you this room. Now find the other survivors, before the Empire does.",
	},
]

var _playing: bool = false
var _elapsed: float = 0.0
var _beat_idx: int = 0
var _cam: Camera3D
var _prev_cam: Camera3D
var _on_finish_cb: Callable = Callable()
var _shots: Array = []
var _total: float = 0.0
var _fades: bool = true
var _view: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # where the player's camera was and what it looked at

# Overlay controls
var _root: Control
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _caption_lbl: Label
var _skip_lbl: Label
var _fade_rect: ColorRect


func _ready() -> void:
	name = "IntroCutscene"
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_overlay()


func _build_overlay() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade_rect)

	_top_bar = ColorRect.new()
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 86.0
	_top_bar.color = Color(0.01, 0.012, 0.018, 0.96)
	_root.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = -BOTTOM
	_bot_bar.color = Color(0.01, 0.012, 0.018, 0.96)
	_root.add_child(_bot_bar)

	var bot_v := VBoxContainer.new()
	bot_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bot_v.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_v.add_theme_constant_override("separation", 6)
	_bot_bar.add_child(bot_v)

	_caption_lbl = Label.new()
	_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_lbl.custom_minimum_size = Vector2(1080, 0)
	_caption_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_caption_lbl.add_theme_font_override("font", FrontierTheme.make_book_font())
	_caption_lbl.add_theme_font_size_override("font_size", 27)
	_caption_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	bot_v.add_child(_caption_lbl)

	_skip_lbl = Label.new()
	_skip_lbl.text = "" if GameSettings.touch else "Press Space or Esc to skip"
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.add_theme_font_size_override("font_size", 14)
	_skip_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS)
	bot_v.add_child(_skip_lbl)


func start_cutscene(world_root: Node3D, _hero: Node = null, on_finish_cb: Callable = Callable()) -> void:
	play(world_root, BEATS, on_finish_cb, true)
	_cam.far = 900.0
	if AudioDirector != null:
		AudioDirector.play_music("music_kessara", 1.8, -5.5)


# Time to look at the picture and read a caption without hurry, about 13 letters a second
static func read_secs(caption: String) -> float:
	return 2.0 + caption.length() / 13.0 if caption != "" else 0.0


# shots: {from_pos, to_pos, look_from, look_to, secs (longer when the caption needs it)}, optional "who" and "caption", "call" (run when the shot starts).
# A position that is left out is the player's own view, so a scene can fly out of it and back into it.
func play(world_root: Node3D, shots: Array, on_finish_cb: Callable, fades: bool = false) -> void:
	var timed: Array = []
	var t: float = 0.0
	for s: Dictionary in shots:
		var b: Dictionary = s.duplicate()
		b["start"] = t
		t += maxf(float(s["secs"]), read_secs(str(s.get("caption", ""))))
		b["end"] = t
		timed.append(b)
	_run_shots(world_root, timed, fades, on_finish_cb)


func _run_shots(world_root: Node3D, shots: Array, fades: bool, on_finish_cb: Callable) -> void:
	_shots = shots
	_total = float(shots[-1]["end"])
	_fades = fades
	_beat_idx = -1
	_playing = true
	_elapsed = 0.0
	_on_finish_cb = on_finish_cb
	visible = true

	var vp := get_viewport()
	if vp != null:
		_prev_cam = vp.get_camera_3d()
	if _prev_cam != null:
		_view = [_prev_cam.global_position, _prev_cam.global_position - _prev_cam.global_basis.z * 20.0]
	if _cam != null and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = Camera3D.new()
	_cam.name = "IntroCutsceneCam"
	_cam.fov = 52.0
	_cam.far = 900.0 if _prev_cam == null else _prev_cam.far
	_cam.cull_mask = (1 << 0) | (1 << 2) | MeditationVision.LAYER  # like Camera3P: world + 3P hero, never the first-person hands and saber
	if world_root != null:
		world_root.add_child(_cam)
	else:
		add_child(_cam)
	_cam.current = true

	_apply_beat_frame(0.0)


func is_playing() -> bool:
	return _playing


func get_beat_index() -> int:
	return _beat_idx


func get_elapsed() -> float:
	return _elapsed


func skip() -> void:
	if not _playing:
		return
	_finish(true)


func _finish(was_skipped: bool) -> void:
	_playing = false
	visible = false
	if _cam != null and is_instance_valid(_cam):
		_cam.current = false
		_cam.queue_free()
		_cam = null
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	_prev_cam = null
	var cb: Callable = _on_finish_cb
	_on_finish_cb = Callable()
	if cb.is_valid():
		cb.call(was_skipped)
	cutscene_finished.emit(was_skipped)


func _apply_beat_frame(t: float) -> void:
	var idx: int = _shots.size() - 1
	for i in _shots.size():
		if t >= float(_shots[i]["start"]) and t < float(_shots[i]["end"]):
			idx = i
			break
	var b: Dictionary = _shots[idx]
	if idx != _beat_idx and b.has("call"):
		(b["call"] as Callable).call()
	_beat_idx = idx
	var dur: float = maxf(0.1, float(b["end"]) - float(b["start"]))
	var alpha: float = clampf((t - float(b["start"])) / dur, 0.0, 1.0)
	var ease_a: float = smoothstep(0.0, 1.0, alpha)

	var pos: Vector3 = (b.get("from_pos", _view[0]) as Vector3).lerp(b.get("to_pos", _view[0]) as Vector3, ease_a)
	var look: Vector3 = (b.get("look_from", _view[1]) as Vector3).lerp(b.get("look_to", _view[1]) as Vector3, ease_a)
	if _cam != null and is_instance_valid(_cam):
		_cam.global_position = pos
		_cam.look_at(look, Vector3.UP)
	if _caption_lbl != null:
		var who: String = str(b.get("who", ""))
		_caption_lbl.text = ("%s:  %s" % [who, str(b["caption"])]) if who != "" else str(b.get("caption", ""))
		_caption_lbl.modulate.a = clampf(minf(t - float(b["start"]), float(b["end"]) - t) / 0.4, 0.0, 1.0)  # a short gap shows that a new line begins
	_bars(minf(minf(t, _total - t) / 0.5, 1.0) if not _fades else 1.0)
	if _fade_rect != null:
		var fade_in: float = clampf(1.0 - t / 0.9, 0.0, 1.0)
		var fade_out: float = clampf((t - (_total - 0.9)) / 0.9, 0.0, 1.0)
		_fade_rect.color.a = maxf(fade_in, fade_out) if _fades else 0.0


# Black bars slide in and out when a scene starts from the player's own view
func _bars(shown: float) -> void:
	_top_bar.offset_top = -86.0 * (1.0 - shown)
	_top_bar.offset_bottom = 86.0 * shown
	_bot_bar.offset_top = -BOTTOM * shown
	_bot_bar.offset_bottom = BOTTOM * (1.0 - shown)


func advance_for_test(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	if _elapsed >= _total:
		_finish(false)
	else:
		_apply_beat_frame(_elapsed)


func _process(delta: float) -> void:
	if not _playing:
		return
	advance_for_test(delta)


func _input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ESCAPE or kc == KEY_ENTER:
			skip()
			get_viewport().set_input_as_handled()
