class_name WildSpaceHUD
extends CanvasLayer

# Tactile Anti-Slop durasteel-graphite & oxidized brass HUD with warm Beskar amber readouts,
# dynamic Perfect-Deflect crosshair, floating 3D->2D damage popups ("78!"), controls sheet (H),
# FPS readout, and Escape Pause Menu.

var _hp_bar: ProgressBar
var _stamina_bar: ProgressBar
var _fuel_bar: ProgressBar
var _weapon_label: Label
var _saber_state_label: Label
var _cam_label: Label
var _fps_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0
var _crosshair: Control
var _crosshair_color: Color = Color(0.95, 0.78, 0.45, 0.88)
var _hit_marker_timer: float = 0.0
var _hints_panel: PanelContainer
var _pause_panel: PanelContainer
var _popup_layer: Control
var _paused: bool = false
var _hero_ref: HeroController


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

	GameEvents.player_vitals_changed.connect(_on_vitals)
	GameEvents.player_weapon_changed.connect(_on_weapon)
	GameEvents.camera_mode_changed.connect(_on_cam_mode)
	GameEvents.damage_dealt.connect(_on_damage_dealt)
	GameEvents.hit_confirmed.connect(_on_hit_confirmed)
	GameEvents.toast_message.connect(_show_toast)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_hero(hero: HeroController) -> void:
	_hero_ref = hero


func _make_plate_style(border_col: Color = Color(0.62, 0.45, 0.24, 0.85)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.10, 0.09, 0.84)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _make_bar(fill_col: Color, max_v: float = 100.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = max_v
	bar.value = max_v
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(210, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.06, 0.92)
	bg.border_color = Color(0.35, 0.28, 0.20, 0.8)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _build_ui() -> void:
	# Floating 3D-projected Damage Popup Layer
	_popup_layer = Control.new()
	_popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_popup_layer)

	# Bottom-Left Vitals Plate
	var vitals_panel := PanelContainer.new()
	vitals_panel.add_theme_stylebox_override("panel", _make_plate_style())
	vitals_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	vitals_panel.offset_left = 20
	vitals_panel.offset_top = -112
	vitals_panel.offset_right = 260
	vitals_panel.offset_bottom = -18
	add_child(vitals_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	vitals_panel.add_child(vbox)

	var lbl_hp := Label.new()
	lbl_hp.text = "VITALITY"
	lbl_hp.add_theme_font_size_override("font_size", 10)
	lbl_hp.add_theme_color_override("font_color", Color(0.92, 0.72, 0.42))
	vbox.add_child(lbl_hp)
	_hp_bar = _make_bar(Color(0.84, 0.28, 0.20), 120.0)
	vbox.add_child(_hp_bar)

	var lbl_st := Label.new()
	lbl_st.text = "FORCE / STAMINA"
	lbl_st.add_theme_font_size_override("font_size", 10)
	lbl_st.add_theme_color_override("font_color", Color(0.60, 0.85, 0.98))
	vbox.add_child(lbl_st)
	_stamina_bar = _make_bar(Color(0.24, 0.72, 0.96), 100.0)
	vbox.add_child(_stamina_bar)

	var lbl_jp := Label.new()
	lbl_jp.text = "JETPACK THRUST"
	lbl_jp.add_theme_font_size_override("font_size", 10)
	lbl_jp.add_theme_color_override("font_color", Color(0.95, 0.70, 0.28))
	vbox.add_child(lbl_jp)
	_fuel_bar = _make_bar(Color(0.94, 0.64, 0.22), 100.0)
	vbox.add_child(_fuel_bar)

	# Bottom-Right Weapon Readout Plate
	var weap_panel := PanelContainer.new()
	weap_panel.add_theme_stylebox_override("panel", _make_plate_style())
	weap_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weap_panel.offset_left = -246
	weap_panel.offset_top = -90
	weap_panel.offset_right = -20
	weap_panel.offset_bottom = -18
	add_child(weap_panel)

	var wbox := VBoxContainer.new()
	wbox.alignment = BoxContainer.ALIGNMENT_CENTER
	weap_panel.add_child(wbox)

	_weapon_label = Label.new()
	_weapon_label.text = "LIGHTSABER"
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_size_override("font_size", 17)
	_weapon_label.add_theme_color_override("font_color", Color(0.96, 0.76, 0.36))
	wbox.add_child(_weapon_label)

	_saber_state_label = Label.new()
	_saber_state_label.text = "BLADE IGNITED  •  [RMB] DEFLECT"
	_saber_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_saber_state_label.add_theme_font_size_override("font_size", 10)
	_saber_state_label.add_theme_color_override("font_color", Color(0.76, 0.86, 0.92))
	wbox.add_child(_saber_state_label)

	# Top-Left Location & FPS Badge
	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _make_plate_style(Color(0.45, 0.34, 0.20, 0.75)))
	top_panel.position = Vector2(20, 16)
	add_child(top_panel)

	var tbox := HBoxContainer.new()
	tbox.add_theme_constant_override("separation", 14)
	top_panel.add_child(tbox)

	var loc := Label.new()
	loc.text = "KESSARA  •  MOS VESPERA"
	loc.add_theme_font_size_override("font_size", 12)
	loc.add_theme_color_override("font_color", Color(0.95, 0.74, 0.38))
	tbox.add_child(loc)

	_cam_label = Label.new()
	_cam_label.text = "[3P]"
	_cam_label.add_theme_font_size_override("font_size", 11)
	_cam_label.add_theme_color_override("font_color", Color(0.84, 0.80, 0.74))
	tbox.add_child(_cam_label)

	_fps_label = Label.new()
	_fps_label.text = "60 FPS"
	_fps_label.add_theme_font_size_override("font_size", 11)
	_fps_label.add_theme_color_override("font_color", Color(0.68, 0.88, 0.62))
	tbox.add_child(_fps_label)

	# Top-Right Toggleable Controls Cheat-Sheet (H)
	_hints_panel = PanelContainer.new()
	_hints_panel.add_theme_stylebox_override("panel", _make_plate_style(Color(0.48, 0.36, 0.22, 0.8)))
	_hints_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hints_panel.offset_left = -268
	_hints_panel.offset_top = 16
	_hints_panel.offset_right = -20
	_hints_panel.offset_bottom = 228
	add_child(_hints_panel)

	var h_lbl := Label.new()
	h_lbl.text = "CONTROLS  [H to hide]\nWASD  Move  •  Shift  Sprint\nSpace  Jump / Force Flip / Jetpack\nC / Ctrl  Crouch / Slide\nAlt  Dodge Roll (i-frames)\nG  Grapple Hook  •  V  1P / 3P\n1 / 2 / Q  Saber / Blaster\nR  Ignite / Retract Blade\nLMB  3-Hit Slash / Fire\nRMB  Block & Perfect Deflect\nF  Force Push  •  Esc  Pause"
	h_lbl.add_theme_font_size_override("font_size", 11)
	h_lbl.add_theme_color_override("font_color", Color(0.88, 0.82, 0.72))
	_hints_panel.add_child(h_lbl)

	# Center Dynamic Crosshair
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	add_child(_crosshair)

	# Toast banner
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_top = 64
	_toast_label.offset_left = -220
	_toast_label.offset_right = 220
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.34))
	_toast_label.modulate.a = 0.0
	add_child(_toast_label)

	# Escape Pause Menu
	_pause_panel = PanelContainer.new()
	_pause_panel.add_theme_stylebox_override("panel", _make_plate_style(Color(0.84, 0.62, 0.30)))
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -150
	_pause_panel.offset_top = -120
	_pause_panel.offset_right = 150
	_pause_panel.offset_bottom = 120
	_pause_panel.visible = false
	add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(pv)

	var ptitle := Label.new()
	ptitle.text = "PAUSED"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 20)
	ptitle.add_theme_color_override("font_color", Color(0.95, 0.74, 0.36))
	pv.add_child(ptitle)

	for pair in [
		["Resume", "_on_resume"],
		["Toggle 1P / 3P Camera (V)", "_on_toggle_cam"],
		["Return to Mos Vespera Plaza", "_on_respawn"],
		["Quit Game", "_on_quit"],
	]:
		var btn := Button.new()
		btn.text = pair[0]
		btn.pressed.connect(Callable(self, pair[1]))
		pv.add_child(btn)


func _draw_crosshair() -> void:
	var c := _crosshair_color
	var gap: float = 5.0
	var len_l: float = 7.0
	_crosshair.draw_line(Vector2(-gap - len_l, 0), Vector2(-gap, 0), c, 2.0)
	_crosshair.draw_line(Vector2(gap, 0), Vector2(gap + len_l, 0), c, 2.0)
	_crosshair.draw_line(Vector2(0, -gap - len_l), Vector2(0, -gap), c, 2.0)
	_crosshair.draw_line(Vector2(0, gap), Vector2(0, gap + len_l), c, 2.0)
	_crosshair.draw_circle(Vector2.ZERO, 1.8, c)
	if _hit_marker_timer > 0.0:
		var hc := Color(1.0, 0.85, 0.32, clampf(_hit_marker_timer / 0.16, 0.0, 1.0))
		_crosshair.draw_line(Vector2(-10, -10), Vector2(-4, -4), hc, 2.2)
		_crosshair.draw_line(Vector2(10, -10), Vector2(4, -4), hc, 2.2)
		_crosshair.draw_line(Vector2(-10, 10), Vector2(-4, 4), hc, 2.2)
		_crosshair.draw_line(Vector2(10, 10), Vector2(4, 4), hc, 2.2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hints"):
		_hints_panel.visible = not _hints_panel.visible
	elif event.is_action_pressed("pause_menu"):
		_set_paused(not _paused)


func _set_paused(p: bool) -> void:
	_paused = p
	_pause_panel.visible = p
	get_tree().paused = p
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED


func _on_resume() -> void:
	_set_paused(false)


func _on_toggle_cam() -> void:
	if _hero_ref != null:
		_hero_ref.toggle_camera_mode()
	_set_paused(false)


func _on_respawn() -> void:
	if _hero_ref != null:
		_hero_ref.respawn_at_start()
	_set_paused(false)


func _on_quit() -> void:
	get_tree().quit()


func _on_vitals(hp: float, max_hp: float, stam: float, max_stam: float, fuel: float, max_fuel: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_stamina_bar.max_value = max_stam
	_stamina_bar.value = stam
	_fuel_bar.max_value = max_fuel
	_fuel_bar.value = fuel


func _on_weapon(wname: String, ignited: bool, blocking: bool, perfect: bool) -> void:
	_weapon_label.text = wname
	if wname == "LIGHTSABER":
		if perfect:
			_saber_state_label.text = "PERFECT DEFLECT WINDOW!"
			_crosshair_color = Color(1.0, 0.88, 0.28, 1.0)
		elif blocking:
			_saber_state_label.text = "GUARD RAISED"
			_crosshair_color = Color(0.32, 0.86, 1.0, 1.0)
		elif ignited:
			_saber_state_label.text = "BLADE IGNITED  •  [RMB] DEFLECT"
			_crosshair_color = Color(0.95, 0.78, 0.45, 0.88)
		else:
			_saber_state_label.text = "STOWED  •  [R] IGNITE"
			_crosshair_color = Color(0.75, 0.72, 0.68, 0.75)
	else:
		_saber_state_label.text = "READY  •  [RMB] ADS ZOOM"
		_crosshair_color = Color(0.95, 0.48, 0.28, 0.92)


func _on_cam_mode(is_1p: bool) -> void:
	_cam_label.text = "[1P]" if is_1p else "[3P]"


func _on_hit_confirmed(_is_crit: bool) -> void:
	_hit_marker_timer = 0.18


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 1.0
	_toast_timer = 1.55


func _on_damage_dealt(world_pos: Vector3, amount: int, is_crit: bool, _src: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(world_pos):
		return
	var screen_p: Vector2 = cam.unproject_position(world_pos + Vector3(randf_range(-0.18, 0.18), 0.35, randf_range(-0.18, 0.18)))
	var lbl := Label.new()
	lbl.text = ("%d!" % amount) if is_crit else str(amount)
	lbl.add_theme_font_size_override("font_size", 28 if is_crit else 20)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.24) if is_crit else Color(0.96, 0.93, 0.86))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.position = screen_p - Vector2(18, 18)
	lbl.pivot_offset = Vector2(20, 14)
	lbl.scale = Vector2(0.4, 0.4)
	_popup_layer.add_child(lbl)

	var tw := lbl.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(lbl, "scale", Vector2(1.18, 1.18) if is_crit else Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 54.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.38).set_delay(0.36)
	tw.chain().tween_callback(lbl.queue_free)


func _process(delta: float) -> void:
	_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer < 0.4:
			_toast_label.modulate.a = clampf(_toast_timer / 0.4, 0.0, 1.0)
	_crosshair.queue_redraw()
