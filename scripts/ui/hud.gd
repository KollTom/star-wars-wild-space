class_name WildSpaceHUD
extends CanvasLayer

# /unslop Direction:
#   Product:   Stylized Star Wars frontier sandbox HUD for Kessara & co-op play.
#   Character: sparse, tactile, frontier-instrument
#   World:     riveted durasteel graphite, weathered parchment ink, one Beskar amber accent
#   Moments:   slim precision vitals center-bottom, contextual jetpack gauge, floating crit popups
#   Signature: 1px hairline keycaps (H, R, Q, E)
#
# Controls panel is HIDDEN by default (toggle with H). Zero boxes around vitals or weapon text.

const COL_GRAPHITE := Color(0.07, 0.068, 0.064, 0.72)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.14)
const COL_INK_PRIMARY := Color(0.93, 0.90, 0.85, 1.0)
const COL_INK_MUTED := Color(0.68, 0.63, 0.56, 0.90)
const COL_INK_SUBTLE := Color(0.50, 0.46, 0.41, 0.85)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_HP := Color(0.79, 0.27, 0.22, 0.95)
const COL_STAMINA := Color(0.30, 0.66, 0.81, 0.95)

var _root: Control
var _popup_layer: Control
var _hp_bar: ProgressBar
var _stamina_bar: ProgressBar
var _fuel_bar: ProgressBar
var _weapon_label: Label
var _weapon_state_label: Label
var _cam_label: Label
var _fps_label: Label
var _room_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0
var _crosshair: Control
var _crosshair_color: Color = Color(0.93, 0.90, 0.85, 0.78)
var _hit_marker_timer: float = 0.0
var _controls_drawer: PanelContainer
var _pause_backdrop: ColorRect
var _pause_panel: PanelContainer
var _pause_resume_btn: Button
var _pause_code_row: HBoxContainer
var _pause_code_lbl: Label
var _revive_box: VBoxContainer
var _revive_label: Label
var _revive_bar: ProgressBar
var _paused: bool = false
var _hero_ref: HeroController
var _active_room_code: String = ""
var _fuel_ratio_current: float = 1.0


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
	GameEvents.revive_prompt_changed.connect(_on_revive_prompt)
	GameEvents.session_info_changed.connect(_on_session_info)

	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_hero(hero: HeroController) -> void:
	_hero_ref = hero


func _make_panel_style(bg: Color = COL_GRAPHITE, border: Color = COL_HAIRLINE, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


func _make_slim_bar(fill_col: Color, width: float, height: float, max_v: float = 100.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = max_v
	bar.value = max_v
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, height)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.055, 0.56)
	bg.border_color = Color(0.92, 0.87, 0.79, 0.14)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _make_keycap(key_text: String) -> Label:
	var lbl := Label.new()
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(20, 18)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", COL_INK_PRIMARY)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.085, 0.08, 0.70)
	sb.border_color = Color(0.92, 0.87, 0.79, 0.22)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	lbl.add_theme_stylebox_override("normal", sb)
	return lbl


func _make_menu_btn(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(240, 36)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", COL_INK_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	var normal := _make_panel_style(Color(0.11, 0.105, 0.10, 0.90), COL_HAIRLINE, 6)
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := _make_panel_style(Color(0.17, 0.16, 0.145, 0.96), Color(0.92, 0.87, 0.79, 0.28), 6)
	hover.content_margin_top = 6
	hover.content_margin_bottom = 6
	var focus := _make_panel_style(Color(0.18, 0.15, 0.11, 0.98), COL_ACCENT, 6)
	focus.content_margin_top = 6
	focus.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", focus)
	btn.add_theme_stylebox_override("focus", focus)
	return btn


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Floating 3D-projected Damage Popup Layer
	_popup_layer = Control.new()
	_popup_layer.name = "PopupLayer"
	_popup_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_popup_layer)

	# Edge-safe MarginContainer keeping all HUD chrome cleanly inside viewport at every aspect!
	var margin := MarginContainer.new()
	margin.name = "SafeMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_root.add_child(margin)

	var frame := VBoxContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_constant_override("separation", 12)
	margin.add_child(frame)

	# ---- TOP ROW (quiet unboxed location + session info) ----
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 12)
	frame.add_child(top_row)

	var loc := Label.new()
	loc.text = "Mos Vespera · Kessara"
	loc.add_theme_font_size_override("font_size", 13)
	loc.add_theme_color_override("font_color", COL_INK_PRIMARY)
	loc.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	loc.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(loc)

	_cam_label = Label.new()
	_cam_label.text = "3P"
	_cam_label.add_theme_font_size_override("font_size", 12)
	_cam_label.add_theme_color_override("font_color", COL_INK_PRIMARY)
	_cam_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.70))
	_cam_label.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(_cam_label)

	_fps_label = Label.new()
	_fps_label.text = "60 fps"
	_fps_label.add_theme_font_size_override("font_size", 12)
	_fps_label.add_theme_color_override("font_color", COL_INK_MUTED)
	_fps_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.70))
	_fps_label.add_theme_constant_override("shadow_offset_y", 1)
	top_row.add_child(_fps_label)

	_room_label = Label.new()
	_room_label.text = ""
	_room_label.add_theme_font_size_override("font_size", 12)
	_room_label.add_theme_color_override("font_color", COL_ACCENT)
	_room_label.visible = false
	top_row.add_child(_room_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spacer)

	# ---- MIDDLE ROW (toast + hidden-by-default Controls drawer on right) ----
	var mid_row := HBoxContainer.new()
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(mid_row)

	var mid_left := Control.new()
	mid_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_row.add_child(mid_left)

	_controls_drawer = PanelContainer.new()
	_controls_drawer.name = "ControlsDrawer"
	_controls_drawer.visible = false  # HIDDEN BY DEFAULT per user request!
	_controls_drawer.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_controls_drawer.add_theme_stylebox_override("panel", _make_panel_style(COL_GRAPHITE, COL_HAIRLINE, 8))
	mid_row.add_child(_controls_drawer)

	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 4)
	_controls_drawer.add_child(cbox)

	var ctitle := Label.new()
	ctitle.text = "Controls"
	ctitle.add_theme_font_size_override("font_size", 12)
	ctitle.add_theme_color_override("font_color", COL_INK_PRIMARY)
	cbox.add_child(ctitle)

	for row_data in [
		["WASD", "Move"],
		["Shift", "Sprint (uses stamina)"],
		["Space", "Jump / Flip / Jetpack"],
		["C / Ctrl", "Crouch / Slide"],
		["Alt", "Dodge roll"],
		["G", "Grapple hook"],
		["V", "1P / 3P camera"],
		["1 / 2 / Q", "Saber / Blaster"],
		["R", "Ignite / stow blade"],
		["LMB", "3-hit combo / Fire"],
		["RMB", "Block / Perfect deflect"],
		["F", "Force push"],
		["E", "Revive ally"],
		["T", "Comms push-to-talk"],
		["H", "Toggle this panel"],
	]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		var k := Label.new()
		k.text = row_data[0]
		k.custom_minimum_size = Vector2(68, 0)
		k.add_theme_font_size_override("font_size", 11)
		k.add_theme_color_override("font_color", COL_ACCENT)
		var d := Label.new()
		d.text = row_data[1]
		d.add_theme_font_size_override("font_size", 11)
		d.add_theme_color_override("font_color", COL_INK_MUTED)
		r.add_child(k)
		r.add_child(d)
		cbox.add_child(r)

	# ---- BOTTOM ROW (spread across full width, NOT crumbled in one corner!) ----
	var bot_row := HBoxContainer.new()
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 24)
	frame.add_child(bot_row)

	# Bottom-Left: whisper-quiet [H] Controls keycap + contextual revive prompt
	var bot_left := VBoxContainer.new()
	bot_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_left.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_left.add_theme_constant_override("separation", 6)
	bot_row.add_child(bot_left)

	_revive_box = VBoxContainer.new()
	_revive_box.visible = false
	_revive_box.add_theme_constant_override("separation", 4)
	bot_left.add_child(_revive_box)
	_revive_label = Label.new()
	_revive_label.text = "Hold E to revive"
	_revive_label.add_theme_font_size_override("font_size", 12)
	_revive_label.add_theme_color_override("font_color", COL_ACCENT)
	_revive_box.add_child(_revive_label)
	_revive_bar = _make_slim_bar(COL_ACCENT, 140.0, 4.0, 1.0)
	_revive_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_revive_bar.value = 0.0
	_revive_box.add_child(_revive_bar)

	var hint_row := HBoxContainer.new()
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_theme_constant_override("separation", 8)
	bot_left.add_child(hint_row)
	hint_row.add_child(_make_keycap("H"))
	var hlbl := Label.new()
	hlbl.text = "Controls"
	hlbl.add_theme_font_size_override("font_size", 11)
	hlbl.add_theme_color_override("font_color", COL_INK_MUTED)
	hint_row.add_child(hlbl)

	# Bottom-Center: unboxed slim instrument bars (Health, Stamina, contextual Jetpack)
	var bot_center := VBoxContainer.new()
	bot_center.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_center.alignment = BoxContainer.ALIGNMENT_END
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_center.add_theme_constant_override("separation", 6)
	bot_row.add_child(bot_center)

	_hp_bar = _make_slim_bar(COL_HP, 224.0, 6.0, 120.0)
	_hp_bar.name = "VitalityBar"
	bot_center.add_child(_hp_bar)

	_stamina_bar = _make_slim_bar(COL_STAMINA, 184.0, 4.0, 100.0)
	_stamina_bar.name = "StaminaBar"
	bot_center.add_child(_stamina_bar)

	_fuel_bar = _make_slim_bar(COL_ACCENT, 120.0, 4.0, 100.0)
	_fuel_bar.name = "JetpackBar"
	_fuel_bar.modulate.a = 0.0  # Contextual: hidden when full!
	bot_center.add_child(_fuel_bar)

	# Bottom-Right: quiet unboxed weapon readout + hairline keycaps
	var bot_right := VBoxContainer.new()
	bot_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_right.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_right.add_theme_constant_override("separation", 4)
	bot_row.add_child(bot_right)

	var w_top := HBoxContainer.new()
	w_top.alignment = BoxContainer.ALIGNMENT_END
	w_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_top.add_theme_constant_override("separation", 8)
	bot_right.add_child(w_top)

	_weapon_label = Label.new()
	_weapon_label.text = "Lightsaber"
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_size_override("font_size", 15)
	_weapon_label.add_theme_color_override("font_color", COL_INK_PRIMARY)
	_weapon_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_weapon_label.add_theme_constant_override("shadow_offset_y", 1)
	w_top.add_child(_weapon_label)

	var w_sub := HBoxContainer.new()
	w_sub.alignment = BoxContainer.ALIGNMENT_END
	w_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_sub.add_theme_constant_override("separation", 6)
	bot_right.add_child(w_sub)

	_weapon_state_label = Label.new()
	_weapon_state_label.text = "Ignited · Guard ready"
	_weapon_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_state_label.add_theme_font_size_override("font_size", 11)
	_weapon_state_label.add_theme_color_override("font_color", COL_INK_PRIMARY)
	_weapon_state_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_weapon_state_label.add_theme_constant_override("shadow_offset_y", 1)
	w_sub.add_child(_weapon_state_label)
	w_sub.add_child(_make_keycap("R"))
	w_sub.add_child(_make_keycap("Q"))

	# Center Dynamic Crosshair
	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)

	# Quiet Toast Notification Banner (top center)
	_toast_label = Label.new()
	_toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_top = 56
	_toast_label.offset_left = -220
	_toast_label.offset_right = 220
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", COL_ACCENT)
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.70))
	_toast_label.add_theme_constant_override("shadow_offset_y", 1)
	_toast_label.modulate.a = 0.0
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast_label)

	# Escape Pause Overlay
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.color = Color(0.04, 0.038, 0.035, 0.55)
	_pause_backdrop.visible = false
	_root.add_child(_pause_backdrop)

	var pcenter := CenterContainer.new()
	pcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pcenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_backdrop.add_child(pcenter)

	_pause_panel = PanelContainer.new()
	_pause_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.085, 0.08, 0.96), Color(0.92, 0.87, 0.79, 0.18), 10))
	pcenter.add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(pv)

	var ptitle := Label.new()
	ptitle.text = "Paused"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 18)
	ptitle.add_theme_color_override("font_color", COL_INK_PRIMARY)
	pv.add_child(ptitle)

	_pause_code_row = HBoxContainer.new()
	_pause_code_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_code_row.add_theme_constant_override("separation", 8)
	_pause_code_row.visible = false
	pv.add_child(_pause_code_row)
	_pause_code_lbl = Label.new()
	_pause_code_lbl.text = "Invite code: —"
	_pause_code_lbl.add_theme_font_size_override("font_size", 12)
	_pause_code_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_pause_code_row.add_child(_pause_code_lbl)
	var copy_btn := Button.new()
	copy_btn.text = "Copy"
	copy_btn.pressed.connect(_on_copy_invite)
	_pause_code_row.add_child(copy_btn)

	_pause_resume_btn = _make_menu_btn("Resume")
	_pause_resume_btn.pressed.connect(_on_resume)
	pv.add_child(_pause_resume_btn)

	var cam_btn := _make_menu_btn("Toggle 1P / 3P camera")
	cam_btn.pressed.connect(_on_toggle_cam)
	pv.add_child(cam_btn)

	var respawn_btn := _make_menu_btn("Return to Mos Vespera plaza")
	respawn_btn.pressed.connect(_on_respawn)
	pv.add_child(respawn_btn)

	var menu_btn := _make_menu_btn("Main menu")
	menu_btn.pressed.connect(_on_main_menu)
	pv.add_child(menu_btn)

	var quit_btn := _make_menu_btn("Quit")
	quit_btn.pressed.connect(_on_quit)
	pv.add_child(quit_btn)


func _draw_crosshair() -> void:
	var c := _crosshair_color
	var gap: float = 5.0
	var len_l: float = 6.0
	_crosshair.draw_line(Vector2(-gap - len_l, 0), Vector2(-gap, 0), c, 1.5)
	_crosshair.draw_line(Vector2(gap, 0), Vector2(gap + len_l, 0), c, 1.5)
	_crosshair.draw_line(Vector2(0, -gap - len_l), Vector2(0, -gap), c, 1.5)
	_crosshair.draw_line(Vector2(0, gap), Vector2(0, gap + len_l), c, 1.5)
	_crosshair.draw_circle(Vector2.ZERO, 1.5, c)
	if _hit_marker_timer > 0.0:
		var hc := Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, clampf(_hit_marker_timer / 0.16, 0.0, 1.0))
		_crosshair.draw_line(Vector2(-9, -9), Vector2(-4, -4), hc, 2.0)
		_crosshair.draw_line(Vector2(9, -9), Vector2(4, -4), hc, 2.0)
		_crosshair.draw_line(Vector2(-9, 9), Vector2(-4, 4), hc, 2.0)
		_crosshair.draw_line(Vector2(9, 9), Vector2(4, 4), hc, 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_hints"):
		_controls_drawer.visible = not _controls_drawer.visible
	elif event.is_action_pressed("pause_menu"):
		_set_paused(not _paused)


func _set_paused(p: bool) -> void:
	_paused = p
	_pause_backdrop.visible = p
	get_tree().paused = p
	if p and _pause_resume_btn != null:
		_pause_resume_btn.grab_focus()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED


func _on_resume() -> void:
	_set_paused(false)


func _on_copy_invite() -> void:
	if _active_room_code != "":
		DisplayServer.clipboard_set(_active_room_code)
		_show_toast("Copied invite code %s" % _active_room_code)


func _on_toggle_cam() -> void:
	if _hero_ref != null:
		_hero_ref.toggle_camera_mode()
	_set_paused(false)


func _on_respawn() -> void:
	if _hero_ref != null:
		_hero_ref.respawn_at_start()
	_set_paused(false)


func _on_main_menu() -> void:
	_set_paused(false)
	HolonetNet.disconnect_session()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_quit() -> void:
	get_tree().quit()


func _on_vitals(hp: float, max_hp: float, stam: float, max_stam: float, fuel: float, max_fuel: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_stamina_bar.max_value = max_stam
	_stamina_bar.value = stam
	_fuel_bar.max_value = max_fuel
	_fuel_bar.value = fuel
	_fuel_ratio_current = fuel / maxf(1.0, max_fuel)


func _on_weapon(wname: String, ignited: bool, blocking: bool, perfect: bool) -> void:
	if wname == "LIGHTSABER":
		_weapon_label.text = "Lightsaber"
		if perfect:
			_weapon_state_label.text = "Perfect deflect"
			_crosshair_color = COL_ACCENT
		elif blocking:
			_weapon_state_label.text = "Guard raised"
			_crosshair_color = COL_STAMINA
		elif ignited:
			_weapon_state_label.text = "Ignited · Guard ready"
			_crosshair_color = Color(0.93, 0.90, 0.85, 0.78)
		else:
			_weapon_state_label.text = "Stowed"
			_crosshair_color = Color(0.68, 0.63, 0.56, 0.68)
	else:
		_weapon_label.text = "DL-44 Blaster"
		_weapon_state_label.text = "Ready · ADS on RMB"
		_crosshair_color = Color(0.88, 0.44, 0.28, 0.88)


func _on_cam_mode(is_1p: bool) -> void:
	_cam_label.text = "1P" if is_1p else "3P"


func _on_session_info(mode_label: String, room_code: String, peer_count: int) -> void:
	_active_room_code = room_code
	if mode_label == "Co-op" and room_code != "":
		_room_label.text = "·  %s  (%d online)" % [room_code, peer_count]
		_room_label.visible = true
		_pause_code_lbl.text = "Invite code: %s" % room_code
		_pause_code_row.visible = true
	else:
		_room_label.visible = false
		_pause_code_row.visible = false


func _on_revive_prompt(show: bool, ally_name: String, progress: float) -> void:
	_revive_box.visible = show
	if show:
		_revive_label.text = "Hold E to revive %s" % ally_name
		_revive_bar.value = progress


func _on_hit_confirmed(_is_crit: bool) -> void:
	_hit_marker_timer = 0.18


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 1.0
	_toast_timer = 1.65


func _on_damage_dealt(world_pos: Vector3, amount: int, is_crit: bool, _src: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(world_pos):
		return
	var screen_p: Vector2 = cam.unproject_position(world_pos + Vector3(randf_range(-0.18, 0.18), 0.35, randf_range(-0.18, 0.18)))
	var lbl := Label.new()
	lbl.text = ("%d!" % amount) if is_crit else str(amount)
	lbl.add_theme_font_size_override("font_size", 26 if is_crit else 18)
	lbl.add_theme_color_override("font_color", COL_ACCENT if is_crit else COL_INK_PRIMARY)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.92))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.position = screen_p - Vector2(18, 18)
	lbl.pivot_offset = Vector2(20, 14)
	lbl.scale = Vector2(0.4, 0.4)
	_popup_layer.add_child(lbl)

	var tw := lbl.create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(lbl, "scale", Vector2(1.14, 1.14) if is_crit else Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - 48.0, 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.34).set_delay(0.34)
	tw.chain().tween_callback(lbl.queue_free)


func _process(delta: float) -> void:
	_fps_label.text = "%d fps" % Engine.get_frames_per_second()
	# Contextual jetpack fuel gauge: fade in only when below 99%
	var target_a: float = 1.0 if _fuel_ratio_current < 0.99 else 0.0
	_fuel_bar.modulate.a = move_toward(_fuel_bar.modulate.a, target_a, delta * 3.8)
	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer < 0.4:
			_toast_label.modulate.a = clampf(_toast_timer / 0.4, 0.0, 1.0)
	_crosshair.queue_redraw()
