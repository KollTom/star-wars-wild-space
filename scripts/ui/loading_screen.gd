class_name LoadingScreen
extends Control

# Hytale-inspired hand-crafted Loading Screen featuring:
#   - Full-bleed crossfading painted art slideshow with gentle Ken Burns drift
#   - Top-right engraved Callsign Crest Badge
#   - Bottom atmospheric scrim + engraved diamond-flanked hairline rule
#   - Custom-drawn chamfered brass hexagonal progress bar
#   - Rotating frontier gameplay tips + working Cancel button

const LOADING_SCENE_PATH := "res://scenes/ui/loading_screen.tscn"
const DEFAULT_TARGET_SCENE := "res://scenes/worlds/kessara/mos_vespera.tscn"

const SLIDE_PATHS: PackedStringArray = [
	"res://assets/textures/ui/loading/slide_kessara_vista.jpg",
	"res://assets/textures/ui/loading/slide_ignis_harbor.jpg",
	"res://assets/textures/ui/loading/slide_virelia_spire.jpg",
	"res://assets/textures/ui/loading/slide_virelia_vista.jpg",
	"res://assets/textures/ui/loading/slide_kessara_drydock.jpg",
	"res://assets/textures/ui/loading/slide_virelia_wilds.jpg",
	"res://assets/textures/ui/loading/slide_ignis_citadel.jpg",
	"res://assets/textures/ui/loading/slide_ignis_wilds.jpg",
	"res://assets/textures/ui/loading/slide_virelia_terraces.jpg",
	"res://assets/textures/ui/loading/slide_kessara_oasis.jpg",
	"res://assets/textures/ui/loading/slide_ignis_bastion.jpg",
	"res://assets/textures/ui/loading/slide_virelia_mistwood.jpg",
	"res://assets/textures/ui/loading/slide_canyon_sunset.jpg",
	"res://assets/textures/ui/loading/slide_ignis_volcano.jpg",
	"res://assets/textures/ui/loading/slide_virelia_lagoon.jpg",
	"res://assets/textures/ui/loading/slide_kessara_gorge.jpg",
	"res://assets/textures/ui/loading/slide_ignis_shipyard.jpg",
	"res://assets/textures/ui/loading/slide_virelia_vault.jpg",
	"res://assets/textures/ui/loading/slide_kessara_bone_dunes.jpg",
	"res://assets/textures/ui/loading/slide_ignis_sanctum.jpg",
	"res://assets/textures/ui/loading/slide_virelia_monoliths.jpg",
	"res://assets/textures/ui/loading/slide_ignis_rider.jpg",
	"res://assets/textures/ui/loading/slide_ignis_refinery.jpg",
	"res://assets/textures/ui/loading/slide_virelia_observatory.jpg",
	"res://assets/textures/ui/loading/slide_ignis_salvage.jpg",
	"res://assets/textures/ui/loading/slide_ignis_lookout.jpg",
]

const TIPS: PackedStringArray = [
	"Hold B or Q to open the radial Weapon Wheel; hold Y to toggle Helmet abilities.",
	"Press X while flying an X-Wing to open or close S-foils into attack formation.",
	"Press Tab to spend attribute points and inspect your equipped gear and backpack.",
	"Press M on a planet to open the hand-drawn map and drop temporary waypoints.",
	"Hold right-click with a scoped rifle and scroll the mouse wheel for variable zoom.",
	"Press F to enter or exit starships, turrets, and speeder bikes across every town.",
	"Hold 4 to lift props and light ships with Force Telekinesis as your mastery grows.",
	"Visit a Fabrication Workbench and press E to open the Studio and craft custom gear.",
]

const TOUCH_TIPS: PackedStringArray = [
	"Left thumb walks, right thumb looks around. Push the stick to the edge to sprint.",
	"Tap Aim once to keep aiming, or hold it and let go to stop.",
	"Keep your thumb on Fire and slide it to aim while you shoot.",
	"Tap Weapons at the top and pick a slice to change your weapon.",
	"Tap Force to push, hold it to lift things. Crouch turns into Slide while you sprint.",
	"In a ship the stick is gas and brake. Push it to the side for a barrel roll.",
	"More holds everything you need less often: hero, camera, grenades, helmet and scanner.",
	"Spread two fingers on a map to zoom. Tap twice to set a marker.",
	"Use boards ships, turrets and speeder bikes, Exit gets you out again.",
	"Visit a Fabrication Workbench and tap Use to open the Studio and craft custom gear.",
]

static var pending_target_scene: String = DEFAULT_TARGET_SCENE

var _tips: PackedStringArray = TIPS
var external_progress_mode: bool = false
var _external_ratio: float = 0.0
var _slides: Array[TextureRect] = []
var _slide_idx: int = 0
var _slide_timer: float = 0.0
var _tip_idx: int = 0
var _tip_timer: float = 0.0
var _stage_lbl: Label
var _tip_lbl: Label
var _cancel_btn: Button
var _bar_draw: _ChamferProgressBar
var _target_path: String = DEFAULT_TARGET_SCENE
var _progress_arr: Array = []
var _display_pct: float = 0.0
var _done: bool = false


class _ChamferProgressBar extends Control:
	var ratio: float = 0.0:
		set(v):
			ratio = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(520, 22)
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var ch: float = h * 0.45
		var outer := PackedVector2Array([
			Vector2(ch, 0.0), Vector2(w - ch, 0.0), Vector2(w, h * 0.5),
			Vector2(w - ch, h), Vector2(ch, h), Vector2(0.0, h * 0.5),
		])
		draw_colored_polygon(outer, Color(0.04, 0.055, 0.082, 0.90))
		if ratio > 0.005:
			var pad: float = 3.0
			var iw: float = maxf(2.0, (w - pad * 2.0) * ratio)
			var ich: float = minf(ch - 1.5, iw * 0.45)
			var x1: float = pad + iw
			var fill_pts := PackedVector2Array([
				Vector2(pad + ich, pad),
				Vector2(maxf(pad + ich, x1 - ich), pad),
				Vector2(x1, h * 0.5),
				Vector2(maxf(pad + ich, x1 - ich), h - pad),
				Vector2(pad + ich, h - pad),
				Vector2(pad, h * 0.5),
			])
			draw_colored_polygon(fill_pts, FrontierTheme.COL_BRASS)
			# Crisp warm leading specular band
			var top_pts := PackedVector2Array([
				Vector2(pad + ich, pad),
				Vector2(maxf(pad + ich, x1 - ich), pad),
				Vector2(x1, h * 0.45),
				Vector2(pad, h * 0.45),
			])
			draw_colored_polygon(top_pts, Color(0.99, 0.88, 0.58, 0.42))
		var closed := PackedVector2Array(outer)
		closed.append(outer[0])
		draw_polyline(closed, FrontierTheme.COL_BRASS_BRIGHT, 1.8)
		# Small flanking engraved diamond end-pins
		for px in [-10.0, w + 10.0]:
			var cy: float = h * 0.5
			draw_colored_polygon(PackedVector2Array([
				Vector2(px, cy - 4.0), Vector2(px + 4.0, cy), Vector2(px, cy + 4.0), Vector2(px - 4.0, cy)
			]), FrontierTheme.COL_BRASS)


static func load_scene(tree: SceneTree, target_path: String = DEFAULT_TARGET_SCENE) -> void:
	if tree == null:
		return
	pending_target_scene = target_path
	if DisplayServer.get_name().begins_with("headless"):
		tree.change_scene_to_file.call_deferred(target_path)
		return
	tree.change_scene_to_file.call_deferred(LOADING_SCENE_PATH)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = FrontierTheme.build_global_theme()
	_target_path = pending_target_scene if pending_target_scene != "" else DEFAULT_TARGET_SCENE
	_build_ui()
	if not external_progress_mode:
		var err: Error = ResourceLoader.load_threaded_request(_target_path)
		if err != OK:
			get_tree().change_scene_to_file.call_deferred(_target_path)


func set_external_progress(ratio: float, stage_text: String) -> void:
	_external_ratio = clampf(ratio, 0.0, 1.0)
	if _stage_lbl != null and stage_text != "":
		_stage_lbl.text = stage_text
	if _bar_draw != null and _external_ratio >= 0.99:
		_display_pct = 1.0
		_bar_draw.ratio = 1.0


func set_cancel_visible(show_cancel: bool) -> void:
	if _cancel_btn != null:
		_cancel_btn.visible = show_cancel


func _build_ui() -> void:
	var base := ColorRect.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.color = FrontierTheme.COL_BG_DEEP
	add_child(base)

	# Full-bleed crossfading painted art slideshow container
	var art_clip := Control.new()
	art_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art_clip.clip_contents = true
	art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_clip)

	_slide_idx = randi() % SLIDE_PATHS.size()
	for i in SLIDE_PATHS.size():
		var tr := TextureRect.new()
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.pivot_offset = Vector2(640.0, 360.0)
		tr.modulate.a = 1.0 if i == _slide_idx else 0.0
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_clip.add_child(tr)
		_slides.append(tr)
	load_slide(_slides, _slide_idx)

	# Calm bottom gradient scrim so typography & brass bar sit cleanly over any painted vista
	var scrim_grad := Gradient.new()
	scrim_grad.colors = PackedColorArray([
		Color(0.035, 0.048, 0.072, 0.0),
		Color(0.035, 0.048, 0.072, 0.56),
		Color(0.035, 0.048, 0.072, 0.94),
	])
	scrim_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = scrim_grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.0)
	gtex.fill_to = Vector2(0.0, 1.0)
	var scrim := TextureRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	scrim.offset_top = -300.0
	scrim.texture = gtex
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	# Top-right Hytale Callsign Crest Badge
	var callsign: String = "Wanderer"
	var sub_txt: String = "Solo Frontier"
	if HolonetNet != null:
		if not HolonetNet.active_hero.is_empty():
			callsign = str(HolonetNet.active_hero.get("name", callsign))
			sub_txt = str(HolonetNet.active_hero.get("archetype", sub_txt))
		elif HolonetNet.active_account.has("username"):
			callsign = str(HolonetNet.active_account.get("display_name", HolonetNet.active_account.get("username", callsign)))
			sub_txt = "Holonet Pilot"
	var badge := FrontierTheme.make_callsign_badge(callsign, sub_txt)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -220.0
	badge.offset_right = -24.0
	badge.offset_top = 20.0
	badge.offset_bottom = 68.0
	add_child(badge)

	# Bottom Hytale engraved loading assembly
	var bot := MarginContainer.new()
	bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_top = -176.0
	bot.add_theme_constant_override("margin_left", 48)
	bot.add_theme_constant_override("margin_right", 48)
	bot.add_theme_constant_override("margin_bottom", 24)
	add_child(bot)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 10)
	bot.add_child(vb)

	_stage_lbl = Label.new()
	_stage_lbl.text = "Entering Kessara sector  ·  0%"
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_lbl.add_theme_font_size_override("font_size", 15)
	_stage_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK)
	vb.add_child(_stage_lbl)

	vb.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS_DIM, false))

	_bar_draw = _ChamferProgressBar.new()
	vb.add_child(_bar_draw)

	_tip_lbl = Label.new()
	_tips = TOUCH_TIPS if GameSettings.touch else TIPS
	_tip_lbl.text = _tips[0]
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.add_theme_font_size_override("font_size", 12)
	_tip_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK_MUTED)
	vb.add_child(_tip_lbl)

	var btn_row := CenterContainer.new()
	vb.add_child(btn_row)
	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(124, 34)
	FrontierTheme.apply_button(_cancel_btn, false, 16, 6)
	_cancel_btn.pressed.connect(func() -> void:
		_done = true
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	btn_row.add_child(_cancel_btn)


## Pictures are read when their turn comes, so many of them don't slow the start.
static func load_slide(slides: Array[TextureRect], i: int) -> void:
	if slides[i].texture == null:
		slides[i].texture = load(SLIDE_PATHS[i]) as Texture2D


func _process(delta: float) -> void:
	# Smooth Ken Burns drift & crossfading painted slideshow
	if not _slides.is_empty():
		_slide_timer += delta
		if _slide_timer >= 5.5 and _slides.size() > 1:
			_slide_timer = 0.0
			_slide_idx = (_slide_idx + 1) % _slides.size()
			load_slide(_slides, _slide_idx)
		for i in _slides.size():
			var tr: TextureRect = _slides[i]
			var target_a: float = 1.0 if i == _slide_idx else 0.0
			tr.modulate.a = move_toward(tr.modulate.a, target_a, delta * 0.9)
			var zoom: float = 1.0 + clampf(_slide_timer / 5.5, 0.0, 1.0) * 0.055 if i == _slide_idx else tr.scale.x
			tr.scale = Vector2(zoom, zoom)
			tr.pivot_offset = tr.size * 0.5

	_tip_timer += delta
	if _tip_timer >= 5.0 and _tip_lbl != null:
		_tip_timer = 0.0
		_tip_idx = (_tip_idx + 1) % _tips.size()
		if _tips[_tip_idx].contains("Force") and HolonetNet != null and not HolonetNet.active_hero.is_empty() and not HeroStats.dict_has_force_access(HolonetNet.active_hero):
			_tip_idx = (_tip_idx + 1) % _tips.size()
		_tip_lbl.text = _tips[_tip_idx]

	if _done:
		return
	if external_progress_mode:
		var target_pct: float = _external_ratio * 100.0
		_display_pct = move_toward(_display_pct, maxf(_display_pct, target_pct), maxf(90.0, (target_pct - _display_pct) * 8.0) * delta)
		if _bar_draw != null:
			_bar_draw.ratio = _display_pct / 100.0
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, _progress_arr)
	var loaded_now: bool = (status == ResourceLoader.THREAD_LOAD_LOADED)
	var raw_pct: float = 100.0 if loaded_now else (float(_progress_arr[0]) * 100.0 if not _progress_arr.is_empty() else 0.0)
	var ramp_spd: float = 420.0 if loaded_now else maxf(65.0, (raw_pct - _display_pct) * 6.0)
	_display_pct = move_toward(_display_pct, maxf(_display_pct, raw_pct), ramp_spd * delta)
	if _bar_draw != null:
		_bar_draw.ratio = _display_pct / 100.0
	if _stage_lbl != null:
		var stage_txt: String = "Loading frontier worlds"
		if _display_pct >= 38.0 and _display_pct < 78.0:
			stage_txt = "Preparing starship hangars & towns"
		elif _display_pct >= 78.0:
			stage_txt = "Entering Kessara sector"
		_stage_lbl.text = "%s  ·  %d%%" % [stage_txt, int(round(_display_pct))]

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
