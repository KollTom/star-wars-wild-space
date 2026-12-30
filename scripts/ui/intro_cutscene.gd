class_name IntroCutscene
extends CanvasLayer

# Skippable ~20s letterbox intro cutscene for first-time heroes (M7.3).
# Sweeps across Kessara canyon rim, Mos Vespera bazaar, Badlands horizon, and Exile Quarters,
# then invokes the finish callback so the hero spawns inside Exile Quarters with Starter Mission 1 active.

signal cutscene_finished(was_skipped: bool)

const TOTAL_DURATION: float = 20.0
const BEATS: Array[Dictionary] = [
	{
		"start": 0.0,
		"end": 5.0,
		"from_pos": Vector3(-28.0, 24.0, 34.0),
		"to_pos": Vector3(-6.0, 17.5, 28.0),
		"look_from": Vector3(0.0, 3.0, -4.0),
		"look_to": Vector3(2.0, 2.5, -2.0),
		"caption": "Beyond the Core Worlds lies Wild Space — a frontier of forgotten shrines, scavenged steel, and twin-moon skies.",
	},
	{
		"start": 5.0,
		"end": 10.0,
		"from_pos": Vector3(-16.0, 9.5, 24.0),
		"to_pos": Vector3(14.0, 8.2, 22.0),
		"look_from": Vector3(0.0, 2.2, 2.0),
		"look_to": Vector3(2.0, 2.0, -2.0),
		"caption": "In Mos Vespera, every drifter and exile survives on grit, rumor, and whatever they can forge at a workbench.",
	},
	{
		"start": 10.0,
		"end": 15.0,
		"from_pos": Vector3(38.0, 16.0, 32.0),
		"to_pos": Vector3(52.0, 19.0, 10.0),
		"look_from": Vector3(18.0, 2.0, 6.0),
		"look_to": Vector3(12.0, 2.0, -2.0),
		"caption": "Imperial patrols tighten their grip on the shipping lanes. No ship waits for you on the pad — you must earn your wings.",
	},
	{
		"start": 15.0,
		"end": 20.0,
		"from_pos": Vector3(20.0, 6.5, 4.0),
		"to_pos": Vector3(14.5, 3.2, -0.4),
		"look_from": Vector3(11.0, 1.8, -1.5),
		"look_to": Vector3(11.0, 1.6, -1.5),
		"caption": "Your exile begins here, inside your quarters. Gather scrap, craft your first blaster, and chart your own legend.",
	},
]

var _playing: bool = false
var _elapsed: float = 0.0
var _beat_idx: int = 0
var _cam: Camera3D
var _prev_cam: Camera3D
var _on_finish_cb: Callable = Callable()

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
	_bot_bar.offset_top = -112.0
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
	_caption_lbl.custom_minimum_size = Vector2(920, 0)
	_caption_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_caption_lbl.add_theme_font_override("font", FrontierTheme.make_book_font())
	_caption_lbl.add_theme_font_size_override("font_size", 18)
	_caption_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	bot_v.add_child(_caption_lbl)

	_skip_lbl = Label.new()
	_skip_lbl.text = "Press Space or Esc to skip"
	_skip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_lbl.add_theme_font_size_override("font_size", 11)
	_skip_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS)
	bot_v.add_child(_skip_lbl)


func start_cutscene(world_root: Node3D, _hero: Node = null, on_finish_cb: Callable = Callable()) -> void:
	_playing = true
	_elapsed = 0.0
	_beat_idx = 0
	_on_finish_cb = on_finish_cb
	visible = true

	var vp := get_viewport()
	if vp != null:
		_prev_cam = vp.get_camera_3d()
	if _cam != null and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = Camera3D.new()
	_cam.name = "IntroCutsceneCam"
	_cam.fov = 52.0
	_cam.far = 900.0
	_cam.cull_mask = (1 << 0) | (1 << 2)  # like Camera3P: world + 3P hero, never the first-person hands and saber
	if world_root != null:
		world_root.add_child(_cam)
	else:
		add_child(_cam)
	_cam.current = true

	_apply_beat_frame(0.0)
	if AudioDirector != null:
		AudioDirector.play_music("music_kessara", 1.8, -5.5)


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
	var idx: int = BEATS.size() - 1
	for i in BEATS.size():
		if t >= float(BEATS[i]["start"]) and t < float(BEATS[i]["end"]):
			idx = i
			break
	_beat_idx = idx
	var b: Dictionary = BEATS[idx]
	var dur: float = maxf(0.1, float(b["end"]) - float(b["start"]))
	var alpha: float = clampf((t - float(b["start"])) / dur, 0.0, 1.0)
	var ease_a: float = smoothstep(0.0, 1.0, alpha)

	var pos: Vector3 = (b["from_pos"] as Vector3).lerp(b["to_pos"] as Vector3, ease_a)
	var look: Vector3 = (b["look_from"] as Vector3).lerp(b["look_to"] as Vector3, ease_a)
	if _cam != null and is_instance_valid(_cam):
		_cam.global_position = pos
		_cam.look_at(look, Vector3.UP)
	if _caption_lbl != null:
		_caption_lbl.text = str(b["caption"])
	if _fade_rect != null:
		var fade_in: float = clampf(1.0 - t / 0.9, 0.0, 1.0)
		var fade_out: float = clampf((t - (TOTAL_DURATION - 0.9)) / 0.9, 0.0, 1.0)
		_fade_rect.color.a = maxf(fade_in, fade_out)


func advance_for_test(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	if _elapsed >= TOTAL_DURATION:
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
