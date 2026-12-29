class_name LoadingScreen
extends Control

# Temporary minimal /unslop loading screen with progress bar.
# Polished with hand-painted preview art & lore tips in M6.5 / M7.

const LOADING_SCENE_PATH := "res://scenes/ui/loading_screen.tscn"
const DEFAULT_TARGET_SCENE := "res://scenes/worlds/kessara/mos_vespera.tscn"

const COL_BG := Color(0.055, 0.052, 0.048, 1.0)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.16)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)

static var pending_target_scene: String = DEFAULT_TARGET_SCENE

var _bar: ProgressBar
var _stage_lbl: Label
var _pct_lbl: Label
var _target_path: String = DEFAULT_TARGET_SCENE
var _progress_arr: Array = []
var _display_pct: float = 0.0
var _done: bool = false


static func load_scene(tree: SceneTree, target_path: String = DEFAULT_TARGET_SCENE) -> void:
	if tree == null:
		return
	pending_target_scene = target_path
	# Headless automated tests skip the threaded UI screen so runs remain instant.
	if DisplayServer.get_name().begins_with("headless"):
		tree.change_scene_to_file.call_deferred(target_path)
		return
	tree.change_scene_to_file.call_deferred(LOADING_SCENE_PATH)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_target_path = pending_target_scene if pending_target_scene != "" else DEFAULT_TARGET_SCENE
	_build_ui()
	var err: Error = ResourceLoader.load_threaded_request(_target_path)
	if err != OK:
		get_tree().change_scene_to_file.call_deferred(_target_path)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COL_BG
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "STAR WARS: WILD SPACE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", COL_INK)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Entering Kessara System"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", COL_ACCENT)
	box.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	box.add_child(spacer)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(460, 8)
	var bg_s := StyleBoxFlat.new()
	bg_s.bg_color = Color(0.11, 0.105, 0.098, 1.0)
	bg_s.border_color = COL_HAIRLINE
	bg_s.set_border_width_all(1)
	bg_s.set_corner_radius_all(3)
	var fg_s := StyleBoxFlat.new()
	fg_s.bg_color = COL_ACCENT
	fg_s.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", bg_s)
	_bar.add_theme_stylebox_override("fill", fg_s)
	box.add_child(_bar)

	var meta := HBoxContainer.new()
	box.add_child(meta)

	_stage_lbl = Label.new()
	_stage_lbl.text = "Loading terrain & textures..."
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.add_theme_font_size_override("font_size", 11)
	_stage_lbl.add_theme_color_override("font_color", COL_MUTED)
	meta.add_child(_stage_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "0%"
	_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_lbl.add_theme_font_size_override("font_size", 11)
	_pct_lbl.add_theme_color_override("font_color", COL_ACCENT)
	meta.add_child(_pct_lbl)


func _process(delta: float) -> void:
	if _done:
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, _progress_arr)
	var loaded_now: bool = (status == ResourceLoader.THREAD_LOAD_LOADED)
	var raw_pct: float = 100.0 if loaded_now else (float(_progress_arr[0]) * 100.0 if not _progress_arr.is_empty() else 0.0)
	var ramp_spd: float = 420.0 if loaded_now else maxf(65.0, (raw_pct - _display_pct) * 6.0)
	_display_pct = move_toward(_display_pct, maxf(_display_pct, raw_pct), ramp_spd * delta)
	if _bar != null:
		_bar.value = _display_pct
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % int(round(_display_pct))
	if _stage_lbl != null:
		if _display_pct < 38.0:
			_stage_lbl.text = "Loading scene resources..."
		elif _display_pct < 78.0:
			_stage_lbl.text = "Preparing Kessara sector..."
		else:
			_stage_lbl.text = "Initializing world builder..."

	if loaded_now and _display_pct >= 99.0:
		_done = true
		var packed := ResourceLoader.load_threaded_get(_target_path) as PackedScene
		if packed != null:
			get_tree().change_scene_to_packed(packed)
		else:
			get_tree().change_scene_to_file(_target_path)
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_done = true
		get_tree().change_scene_to_file(_target_path)
