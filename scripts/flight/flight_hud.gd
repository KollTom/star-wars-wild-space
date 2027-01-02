class_name FlightHUD
extends CanvasLayer

# /unslop Vintage Vector Starfighter HUD + 3D Spherical Holo-Radar SubViewport
# + Target Lock Diamond & Crimson Lead Pip + Galactic Astrogation Map + Escape Pause Menu & Settings.

signal jump_planet_requested(planet_id: String)
signal main_menu_requested()
signal reset_character_requested()
signal dev_action_requested(action_id: String)
signal surface_map_requested()

const COL_BG := FrontierTheme.COL_SURFACE
const COL_HAIRLINE := FrontierTheme.COL_BRASS_DIM
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_CYAN := Color(0.28, 0.84, 1.0, 0.90)
const COL_RED := FrontierTheme.COL_HP
const COL_SHD := FrontierTheme.COL_SHIELD
const SCAN_RANGE: float = 6000.0
const HORIZON_FADE_START: float = 900.0  # the atmosphere ends at 960 m
const HORIZON_FADE_END: float = 1300.0

var _root: Control
var _vector_layer: Control
var _loc_lbl: Label
var _ship_lbl: Label
var _seat_lbl: Label
var _spd_lbl: Label
var _hint_lbl: Label
var _hdg_lbl: Label
var _power_lbl: Label
var _torp_lbl: Label
var _hull_bar: ProgressBar
var _damage_lbl: Label
var _shd_bar: ProgressBar
var _bst_bar: ProgressBar
var _galaxy_map: GalaxyAstrogationMap
var _pause_backdrop: ColorRect
var _pause_panel: PanelContainer
var _pause_settings: SettingsPanel
var _journal: JournalUI
var _pause_resume_btn: Button
var _pause_dev_btn: Button
var _dev_panel: PanelContainer
var _hyperspace_rect: ColorRect
var _is_landed_state: bool = false
var _flight_phase_label: String = "Orbit"
var _hyperspace_mat: ShaderMaterial
var _atmo_veil_rect: ColorRect
var _atmo_veil_mat: ShaderMaterial
var _sim_status_lbl: Label
var _warning_lbl: Label
var _action_lbl: Label  # something the pilot can do here, e.g. hack a ship nearby

# 3D Spherical Holo-Radar SubViewport
var _radar_vp: SubViewport
var _radar_holder: PanelContainer
var _radar_blips_root: Node3D
var _radar_accum: float = 0.0
var _radar_blip_pool: Array[MeshInstance3D] = []
var _radar_stalk_pool: Array[MeshInstance3D] = []
var _radar_foot_pool: Array[MeshInstance3D] = []
var _radar_sp_mesh: SphereMesh
var _radar_stalk_mesh: CylinderMesh
var _radar_foot_mesh: SphereMesh
var _ship_ref: SixDofShip
var _active_cam_override: Camera3D
var _active_turret_ref: ShipTurretStation
var _telemetry: Dictionary = {}
var _orbital_waypoints: Array[Dictionary] = []
var _surface_wp_active: bool = false
var wrecks: Array = []  # ShipWrecks.markers()
var _surface_wp_pos := Vector3.ZERO
var _surface_wp_label: String = "Pin"
var _map_open: bool = false
var _paused: bool = false
var _is_turret_mode: bool = false
var _toast_lbl: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_refresh_keybind_prompts()
	if GameSettings != null and not GameSettings.keybindings_changed.is_connected(_refresh_keybind_prompts):
		GameSettings.keybindings_changed.connect(_refresh_keybind_prompts)
	GameEvents.toast_message.connect(_show_toast)
	GameEvents.mission_requirement_met.connect(func(label: String) -> void: _show_toast("Requirement met: %s" % label))


func bind_ship(ship: SixDofShip) -> void:
	_ship_ref = ship
	if ship != null and not ship.flight_telemetry.is_connected(_on_telemetry):
		ship.flight_telemetry.connect(_on_telemetry)
	if ship != null and _radar_vp != null:
		ship.set_radar_texture(_radar_vp.get_texture())
	_refresh_hint_label()


func get_radar_texture() -> ViewportTexture:
	return _radar_vp.get_texture() if _radar_vp != null else null


func set_camera_override(cam: Camera3D) -> void:
	_active_cam_override = cam


func set_turret_ref(turret: ShipTurretStation) -> void:
	_active_turret_ref = turret


func set_flight_phase(phase_label: String, is_landed: bool) -> void:
	_flight_phase_label = phase_label
	_is_landed_state = is_landed
	if _loc_lbl != null:
		_loc_lbl.text = phase_label
	_refresh_hint_label()


func set_seat_mode(is_turret: bool, seat_label: String = "") -> void:
	_is_turret_mode = is_turret
	if _seat_lbl != null:
		_seat_lbl.visible = is_turret
		_seat_lbl.text = seat_label.to_upper() if seat_label != "" else "TURRET GUNNER"
	_refresh_hint_label()


func _refresh_hint_label() -> void:
	if _hint_lbl == null:
		return
	var k_exit: String = InputPromptHelper.key_label(&"force_push", "F")
	var k_gear: String = InputPromptHelper.key_label(&"grapple", "G")
	var k_cam: String = InputPromptHelper.key_label(&"camera_toggle", "V")
	var k_map: String = InputPromptHelper.key_label(&"galaxy_map", "M")
	var k_fwd: String = InputPromptHelper.key_label(&"move_forward", "W")
	var k_back: String = InputPromptHelper.key_label(&"move_back", "S")
	var k_left: String = InputPromptHelper.key_label(&"move_left", "A")
	var k_right: String = InputPromptHelper.key_label(&"move_right", "D")
	var k_boost: String = InputPromptHelper.key_label(&"sprint", "Shift")
	var k_fire: String = InputPromptHelper.key_label(&"attack_primary", "LMB")
	var k_zoom: String = InputPromptHelper.key_label(&"block_deflect", "RMB")
	var k: Callable = func(act: StringName, fb: String) -> String: return InputPromptHelper.key_label(act, fb)
	var switches: String = "%s Lights · %s%s Hyperdrive · %s Scan · %s Repair" % [
		k.call(&"ship_lights", "L"), ("%s %s · " % [k.call(&"ship_ramp", "O"), "Hangar door" if _ship_ref.hangar_door != null or is_instance_valid(_ship_ref.systems.bay) else "Ramp"]) if _ship_ref != null and (_ship_ref.systems.has_ramp() or is_instance_valid(_ship_ref.systems.bay)) else "",
		k.call(&"ship_hyperdrive", "N"), k.call(&"ship_scan", "U"), k.call(&"ship_repair", "K")]
	if _is_turret_mode:
		_hint_lbl.text = "Mouse Aim · %s Hold Zoom (Scroll) · %s Fire · %s Exit Turret · Esc Menu" % [k_zoom, k_fire, k_exit]
	elif _is_landed_state:
		_hint_lbl.text = "Hold %s Fly off · %s Rise · %s Gear · %s 1P/3P · %s Exit · %s Map · Esc Menu" % [k_fwd, k.call(&"jump", "Space"), k_gear, k_cam, k_exit, k_map] + "\n" + switches
	else:
		_hint_lbl.text = "Hold %s Gas · %s Brake · Look where you want to fly · %s/%s Up/Down · %s/%s twice: Roll · %s Boost · %s Gear · %s Exit · %s Map" % [k_fwd, k_back, k.call(&"jump", "Space"), k.call(&"crouch", "Ctrl"), k_left, k_right, k_boost, k_gear, k_exit, k_map] + "\n" + switches + " · %s Land · Mouse wheel Camera distance" % k.call(&"ship_land", "Enter")


func _refresh_keybind_prompts() -> void:
	_refresh_hint_label()
	if _power_lbl != null:
		var k_w: String = InputPromptHelper.key_label(&"power_wep", "F1")
		var k_e: String = InputPromptHelper.key_label(&"power_eng", "F2")
		var k_s: String = InputPromptHelper.key_label(&"power_shd", "F3")
		var k_b: String = InputPromptHelper.key_label(&"power_bal", "F4")
		var cur_prefix: String = _power_lbl.text.split("·")[0].strip_edges() if _power_lbl.text.contains("·") else "PWR: BAL"
		_power_lbl.text = cur_prefix if GameSettings.touch else "%s · %s WEP %s ENG %s SHD %s BAL" % [cur_prefix, k_w, k_e, k_s, k_b]


func set_action_hint(text: String) -> void:
	if _action_lbl.text != text:
		_action_lbl.text = text


func set_planet_label(planet_name: String, planet_id: String = "") -> void:
	if _loc_lbl != null:
		_loc_lbl.text = "%s · Orbit" % planet_name
	if _galaxy_map != null and planet_id != "":
		_galaxy_map.set_current_planet(planet_id)


func play_hyperspace_effect(duration: float = 2.2) -> void:
	if _hyperspace_mat == null:
		return
	AudioDirector.play_sfx("hyperspace_jump", -1.5, 0.0)
	if GameSettings != null and not GameSettings.flash_effects_enabled:
		return
	_hyperspace_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_hyperspace_mat, "shader_parameter/intensity", 1.0, 0.35).from(0.0)
	tw.tween_interval(maxf(0.4, duration - 0.7))
	tw.tween_property(_hyperspace_mat, "shader_parameter/intensity", 0.0, 0.35)
	tw.tween_callback(func() -> void: _hyperspace_rect.visible = false)


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 8, pad: int = 12) -> StyleBoxTexture:
	var _unused_r: int = radius
	var _unused_b: Color = border
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.6, pad, int(maxf(4.0, pad * 0.7)), bg)


func _make_bar(col: Color, w: float, h: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(w, h)
	FrontierTheme.apply_bar(bar, col)
	return bar


func _make_keycap_unused() -> void:
	pass


func _make_menu_btn(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(248, 36)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	FrontierTheme.apply_button(btn, false, 14, 7)
	return btn


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "FlightHUDRoot"
	_root.theme = FrontierTheme.build_global_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Fullscreen Atmospheric Exit / Re-Entry Cloud Veil & Heat Glow Overlay
	_atmo_veil_rect = ColorRect.new()
	_atmo_veil_rect.name = "AtmoTransitionOverlay"
	_atmo_veil_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_atmo_veil_rect.visible = false
	_atmo_veil_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var as_sh := load("res://assets/shaders/atmo_transition.gdshader") as Shader
	if as_sh != null:
		_atmo_veil_mat = ShaderMaterial.new()
		_atmo_veil_mat.shader = as_sh
		_atmo_veil_mat.set_shader_parameter("veil_intensity", 0.0)
		_atmo_veil_mat.set_shader_parameter("reentry_heat", 0.0)
		_atmo_veil_rect.material = _atmo_veil_mat
	_root.add_child(_atmo_veil_rect)

	# Fullscreen Hyperspace Tunnel Overlay
	_hyperspace_rect = ColorRect.new()
	_hyperspace_rect.name = "HyperspaceOverlay"
	_hyperspace_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hyperspace_rect.visible = false
	_hyperspace_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hs := load("res://assets/shaders/hyperspace_tunnel.gdshader") as Shader
	if hs != null:
		_hyperspace_mat = ShaderMaterial.new()
		_hyperspace_mat.shader = hs
		_hyperspace_mat.set_shader_parameter("intensity", 0.0)
		_hyperspace_rect.material = _hyperspace_mat
	_root.add_child(_hyperspace_rect)

	# Vintage Vector Overlay (pitch ladder, reticle, target lock diamond, lead pip)
	_vector_layer = Control.new()
	_vector_layer.name = "VectorLayer"
	_vector_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vector_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vector_layer.draw.connect(_draw_vectors)
	_root.add_child(_vector_layer)

	var margin := MarginContainer.new()
	margin.name = "FlightMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_root.add_child(margin)

	var frame := VBoxContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(frame)

	# TOP ROW: planet | heading tape readout | ship name
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 18)
	frame.add_child(top)

	_loc_lbl = Label.new()
	_loc_lbl.text = "Kessara · Orbit"
	_loc_lbl.add_theme_font_size_override("font_size", 13)
	_loc_lbl.add_theme_color_override("font_color", COL_INK)
	top.add_child(_loc_lbl)

	var t_sp1 := Control.new()
	t_sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(t_sp1)

	_hdg_lbl = Label.new()
	_hdg_lbl.text = "HDG 000°"
	_hdg_lbl.add_theme_font_size_override("font_size", 13)
	_hdg_lbl.add_theme_color_override("font_color", COL_ACCENT)
	top.add_child(_hdg_lbl)

	var t_sp2 := Control.new()
	t_sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(t_sp2)

	_ship_lbl = Label.new()
	_ship_lbl.text = "T-65 X-Wing"
	_ship_lbl.add_theme_font_size_override("font_size", 13)
	_ship_lbl.add_theme_color_override("font_color", COL_INK)
	top.add_child(_ship_lbl)

	_seat_lbl = Label.new()
	_seat_lbl.text = "DORSAL TURRET"
	_seat_lbl.visible = false
	_seat_lbl.add_theme_font_size_override("font_size", 11)
	_seat_lbl.add_theme_color_override("font_color", COL_ACCENT)
	top.add_child(_seat_lbl)

	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(mid_sp)

	# BOTTOM ROW
	var bot := HBoxContainer.new()
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 20)
	frame.add_child(bot)

	var bot_l := VBoxContainer.new()
	bot_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_l.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_l.add_theme_constant_override("separation", 4)
	bot.add_child(bot_l)

	_spd_lbl = Label.new()
	_spd_lbl.text = "SPD 0 · THR 25% · ALT 80m"
	_spd_lbl.add_theme_font_size_override("font_size", 12)
	_spd_lbl.add_theme_color_override("font_color", COL_INK)
	_spd_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_spd_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_l.add_child(_spd_lbl)

	_sim_status_lbl = Label.new()
	_sim_status_lbl.text = "GEAR DOWN · COUPLED · VSI +0.0 · AoA 0°"
	_sim_status_lbl.add_theme_font_size_override("font_size", 11)
	_sim_status_lbl.add_theme_color_override("font_color", COL_CYAN)
	_sim_status_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_sim_status_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_l.add_child(_sim_status_lbl)

	_bst_bar = _make_bar(COL_ACCENT, 180.0, 5.0)
	_bst_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bot_l.add_child(_bst_bar)

	_hint_lbl = Label.new()
	_hint_lbl.text = "W/S Thr · Q/E Roll · V Cam · X S-Foils · M Map · Esc Menu"
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	_hint_lbl.add_theme_color_override("font_color", COL_INK)
	_hint_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_hint_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_l.add_child(_hint_lbl)

	# CENTER: 3D Spherical Holographic Radar Orb (SubViewport lives on HUD root so 3D cockpit screen stays live even when 2D orb hides in 1P!)
	_radar_holder = PanelContainer.new()
	_radar_holder.name = "SphericalRadarPanel"
	_radar_holder.custom_minimum_size = Vector2(124, 124)
	_radar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_holder.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.08, 0.68), Color(0.28, 0.84, 1.0, 0.35), 62, 4))
	bot.add_child(_radar_holder)

	_radar_vp = SubViewport.new()
	_radar_vp.size = Vector2i(256, 256)
	_radar_vp.own_world_3d = true
	_radar_vp.transparent_bg = true
	_radar_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_radar_vp)
	visibility_changed.connect(_sync_radar_vp_active)
	call_deferred("_sync_radar_vp_active")
	_build_radar_world()

	var rpc := TextureRect.new()
	rpc.custom_minimum_size = Vector2(114, 114)
	rpc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rpc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rpc.texture = _radar_vp.get_texture()
	rpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar_holder.add_child(rpc)

	# RIGHT: Hull / Shield / Torpedoes / Power Router
	var bot_r := VBoxContainer.new()
	bot_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_r.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_r.alignment = BoxContainer.ALIGNMENT_END
	bot_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_r.add_theme_constant_override("separation", 5)
	bot.add_child(bot_r)

	var shd_row := HBoxContainer.new()
	shd_row.alignment = BoxContainer.ALIGNMENT_END
	shd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_r.add_child(shd_row)
	var shd_l := Label.new()
	shd_l.text = "SHD "
	shd_l.add_theme_font_size_override("font_size", 11)
	shd_l.add_theme_color_override("font_color", COL_SHD)
	shd_row.add_child(shd_l)
	_shd_bar = _make_bar(COL_SHD, 160.0, 5.0)
	_shd_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	shd_row.add_child(_shd_bar)

	_damage_lbl = Label.new()
	_damage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_damage_lbl.add_theme_font_size_override("font_size", 12)
	_damage_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.32))
	_damage_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_damage_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_r.add_child(_damage_lbl)

	var hull_row := HBoxContainer.new()
	hull_row.alignment = BoxContainer.ALIGNMENT_END
	hull_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_r.add_child(hull_row)
	var hull_l := Label.new()
	hull_l.text = "HULL "
	hull_l.add_theme_font_size_override("font_size", 11)
	hull_l.add_theme_color_override("font_color", COL_INK)
	hull_row.add_child(hull_l)
	_hull_bar = _make_bar(Color(0.84, 0.34, 0.24), 160.0, 5.0)
	_hull_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	hull_row.add_child(_hull_bar)

	_power_lbl = Label.new()
	_power_lbl.text = "PWR: BAL · F1 WEP F2 ENG F3 SHD F4 BAL"
	_power_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_power_lbl.add_theme_font_size_override("font_size", 10)
	_power_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_power_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_power_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_r.add_child(_power_lbl)

	_torp_lbl = Label.new()
	_torp_lbl.text = "TORP: 6"
	_torp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_torp_lbl.add_theme_font_size_override("font_size", 11)
	_torp_lbl.add_theme_color_override("font_color", COL_INK)
	_torp_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	_torp_lbl.add_theme_constant_override("shadow_offset_y", 1)
	bot_r.add_child(_torp_lbl)

	if GameSettings.touch:  # the thumbs cover the lower corners, and the buttons carry their names
		frame.move_child(bot, 1)
		for part: Control in [bot_l, bot_r, _radar_holder]:
			part.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_hint_lbl.visible = false

	# Toast Banner
	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.offset_top = 48
	_toast_lbl.offset_left = -220
	_toast_lbl.offset_right = 220
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_toast_lbl.modulate.a = 0.0
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast_lbl)

	_warning_lbl = Label.new()
	_warning_lbl.name = "FlightWarningBanner"
	_warning_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_warning_lbl.offset_top = 86
	_warning_lbl.offset_left = -180
	_warning_lbl.offset_right = 180
	_warning_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_lbl.add_theme_font_size_override("font_size", 15)
	_warning_lbl.add_theme_color_override("font_color", COL_RED)
	_warning_lbl.visible = false
	_warning_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_warning_lbl)
	_action_lbl = Label.new()
	_action_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_action_lbl.offset_top = 140
	_action_lbl.offset_left = -360
	_action_lbl.offset_right = 360
	_action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_action_lbl.add_theme_font_size_override("font_size", 16)
	_action_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	_action_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_action_lbl)

	# Galactic Astrogation Map Modal
	_galaxy_map = GalaxyAstrogationMap.new()
	_galaxy_map.visible = false
	_galaxy_map.jump_requested.connect(func(pid: String) -> void:
		_set_map_open(false)
		jump_planet_requested.emit(pid))
	_galaxy_map.closed.connect(func() -> void: _set_map_open(false))
	_root.add_child(_galaxy_map)

	_build_pause_menu()


func _build_radar_world() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.45, 2.35)
	cam.fov = 44.0
	cam.current = true
	_radar_vp.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.24, 0.86, 0.92, 0.58)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for rot_deg in [Vector3.ZERO, Vector3(90, 0, 0), Vector3(0, 0, 90), Vector3(0, 45, 90), Vector3(0, -45, 90)]:
		var torus := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.78
		tm.outer_radius = 0.805
		tm.rings = 28
		tm.ring_segments = 6
		tm.material = ring_mat
		torus.mesh = tm
		torus.rotation_degrees = rot_deg
		_radar_vp.add_child(torus)

	# Equatorial disc concentric range rings (concept_04 spherical tactical orb!)
	for r_ring in [0.28, 0.52]:
		var eq := MeshInstance3D.new()
		var em := TorusMesh.new()
		em.inner_radius = r_ring - 0.012
		em.outer_radius = r_ring + 0.012
		em.rings = 28
		em.ring_segments = 5
		em.material = ring_mat
		eq.mesh = em
		_radar_vp.add_child(eq)

	var me := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.08
	cone.height = 0.16
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = COL_ACCENT
	cone.material = mm
	me.mesh = cone
	me.rotation_degrees = Vector3(-90, 0, 0)
	_radar_vp.add_child(me)

	_radar_blips_root = Node3D.new()
	_radar_vp.add_child(_radar_blips_root)


func _build_pause_menu() -> void:
	_pause_backdrop = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.84), 3.4)
	_pause_backdrop.name = "FlightPauseMenu"
	_pause_backdrop.visible = false
	_root.add_child(_pause_backdrop)

	var pcenter := CenterContainer.new()
	pcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pcenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_backdrop.add_child(pcenter)

	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(440, 0)
	FrontierTheme.apply_panel(_pause_panel, true, 32, 26)
	pcenter.add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pv)

	var ptitle := Label.new()
	ptitle.text = "Paused — Flight"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_override("font", FrontierTheme.make_title_font())
	ptitle.add_theme_font_size_override("font_size", 26)
	ptitle.add_theme_color_override("font_color", COL_INK)
	pv.add_child(ptitle)
	pv.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS, true))

	_pause_resume_btn = _make_menu_btn("Resume flight")
	_pause_resume_btn.custom_minimum_size = Vector2(360, 44)
	_pause_resume_btn.add_theme_font_size_override("font_size", 15)
	_pause_resume_btn.pressed.connect(func() -> void: _set_paused(false))
	pv.add_child(_pause_resume_btn)

	_journal = JournalUI.new()
	_journal.visible = false
	_journal.closed.connect(_close_journal)
	pcenter.add_child(_journal)
	var journal_btn := _make_menu_btn("Journal: dialogues and missions")
	journal_btn.custom_minimum_size = Vector2(360, 44)
	journal_btn.add_theme_font_size_override("font_size", 15)
	journal_btn.pressed.connect(func() -> void:
		var director := get_tree().get_first_node_in_group("mission_director") as MissionDirector
		if director == null:
			return
		_pause_panel.visible = false
		_journal.visible = true
		_journal.open(director.world._hero.stats, director))
	pv.add_child(journal_btn)

	var settings_btn := _make_menu_btn("Settings")
	settings_btn.custom_minimum_size = Vector2(360, 44)
	settings_btn.add_theme_font_size_override("font_size", 15)
	settings_btn.pressed.connect(func() -> void:
		_pause_panel.visible = false
		_pause_settings.sync_from_settings()
		_pause_settings.visible = true
		_pause_settings.grab_initial_focus())
	pv.add_child(settings_btn)

	var reset_btn := _make_menu_btn("Reset character")
	reset_btn.custom_minimum_size = Vector2(360, 44)
	reset_btn.add_theme_font_size_override("font_size", 15)
	reset_btn.pressed.connect(func() -> void:
		_set_paused(false)
		reset_character_requested.emit())
	pv.add_child(reset_btn)

	_pause_dev_btn = _make_menu_btn("Developer tools [F9]")
	_pause_dev_btn.custom_minimum_size = Vector2(360, 44)
	_pause_dev_btn.add_theme_font_size_override("font_size", 15)
	_pause_dev_btn.visible = (GameSettings != null and GameSettings.dev_mode)
	_pause_dev_btn.pressed.connect(func() -> void:
		_pause_panel.visible = false
		_dev_panel.visible = true)
	pv.add_child(_pause_dev_btn)

	var menu_btn := _make_menu_btn("Main menu")
	menu_btn.custom_minimum_size = Vector2(360, 44)
	menu_btn.add_theme_font_size_override("font_size", 15)
	menu_btn.pressed.connect(func() -> void:
		_set_paused(false)
		main_menu_requested.emit())
	pv.add_child(menu_btn)

	var s_margin := MarginContainer.new()
	s_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_margin.add_theme_constant_override("margin_left", 36)
	s_margin.add_theme_constant_override("margin_right", 36)
	s_margin.add_theme_constant_override("margin_top", 28)
	s_margin.add_theme_constant_override("margin_bottom", 28)
	_pause_backdrop.add_child(s_margin)

	_pause_settings = SettingsPanel.new()
	_pause_settings.name = "FlightSettingsPanel"
	_pause_settings.visible = false
	_pause_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_settings.closed.connect(func() -> void:
		_pause_settings.visible = false
		_pause_panel.visible = true
		if _pause_dev_btn != null:
			_pause_dev_btn.visible = (GameSettings != null and GameSettings.dev_mode)
		if _pause_resume_btn != null:
			_pause_resume_btn.grab_focus())
	s_margin.add_child(_pause_settings)

	_dev_panel = PanelContainer.new()
	_dev_panel.visible = false
	FrontierTheme.apply_panel(_dev_panel, true, 20, 16)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	_dev_panel.add_child(dv)
	for entry in [
		["Unlock All Schematics, Vehicles & Ships", "unlock_all"],
		["Unlock All Missions & Bounties", "unlock_missions"],
		["+1000 XP", "add_xp"],
		["Max Level (Lvl 30 + 20 Attr Pts)", "max_level"],
		["Unlock All Force Training (Rank 4)", "max_force"],
		["+5000 Credits & +50 All Materials", "grant_mats"],
		["God Mode", "god_mode"],
		["Clear Imperial Heat", "clear_heat"],
		["Repair & Recall Ship to Pad", "repair_ship"],
	]:
		var db := _make_menu_btn(entry[0])
		db.custom_minimum_size = Vector2(280, 30)
		var aid: String = entry[1]
		var refresh := func() -> void: db.text = GameSettings.dev_button_text(entry[0], aid)
		_dev_panel.visibility_changed.connect(refresh)
		db.pressed.connect(func() -> void:
			dev_action_requested.emit(aid)
			refresh.call())
		dv.add_child(db)
	var dback := _make_menu_btn("Back")
	dback.custom_minimum_size = Vector2(280, 32)
	dback.pressed.connect(func() -> void:
		_dev_panel.visible = false
		_pause_panel.visible = true)
	dv.add_child(dback)
	pcenter.add_child(_dev_panel)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == KEY_F9:
		if GameSettings != null and GameSettings.dev_mode:
			if not _paused:
				_set_paused(true)
			_pause_panel.visible = false
			_pause_settings.visible = false
			_dev_panel.visible = true
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause_menu"):
		if _map_open:
			_set_map_open(false)
		elif _paused and _journal.visible:
			_close_journal()
		elif _paused and _dev_panel != null and _dev_panel.visible:
			_dev_panel.visible = false
			_pause_panel.visible = true
			if _pause_resume_btn != null:
				_pause_resume_btn.grab_focus()
		elif _paused and _pause_settings != null and _pause_settings.visible:
			_pause_settings.visible = false
			_pause_panel.visible = true
			if _pause_dev_btn != null:
				_pause_dev_btn.visible = (GameSettings != null and GameSettings.dev_mode)
			if _pause_resume_btn != null:
				_pause_resume_btn.grab_focus()
		else:
			_set_paused(not _paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("galaxy_map") and not _paused:
		if not _map_open and float(_telemetry.get("altitude", 0.0)) < 220.0:
			surface_map_requested.emit()
		else:
			_set_map_open(not _map_open)
		get_viewport().set_input_as_handled()


func _close_journal() -> void:
	_journal.visible = false
	_pause_panel.visible = true
	_pause_resume_btn.grab_focus()


func _set_paused(p: bool) -> void:
	_paused = p
	if _pause_backdrop != null:
		_pause_backdrop.visible = p
	if _pause_dev_btn != null:
		_pause_dev_btn.visible = (GameSettings != null and GameSettings.dev_mode)
	if not p:
		if _pause_settings != null:
			_pause_settings.visible = false
		if _dev_panel != null:
			_dev_panel.visible = false
		_pause_panel.visible = true
	if _ship_ref != null:
		_ship_ref.controls_locked = p or _map_open or _is_turret_mode
	get_tree().paused = p
	if p and _pause_resume_btn != null:
		_pause_resume_btn.grab_focus()
	if not DisplayServer.get_name().begins_with("headless"):
		if p or _map_open:
			GameSettings.release_mouse()
		else:
			GameSettings.capture_mouse_if_focused()


func _set_map_open(open: bool) -> void:
	_map_open = open
	if _galaxy_map != null:
		_galaxy_map.visible = open
		if open:
			_galaxy_map.grab_initial_focus()
	if _ship_ref != null:
		_ship_ref.controls_locked = open or _paused or _is_turret_mode
	if not DisplayServer.get_name().begins_with("headless"):
		if open or _paused:
			GameSettings.release_mouse()
		else:
			GameSettings.capture_mouse_if_focused()


func set_atmo_veil_color(col: Color) -> void:
	if _atmo_veil_mat != null:
		_atmo_veil_mat.set_shader_parameter("veil_color", Vector3(col.r, col.g, col.b))


func set_orbital_waypoints(waypoints: Array[Dictionary]) -> void:
	_orbital_waypoints = waypoints


func set_surface_waypoint(active: bool, world_pos: Vector3, label: String = "Pin") -> void:
	_surface_wp_active = active
	_surface_wp_pos = world_pos
	_surface_wp_label = label


func _on_telemetry(data: Dictionary) -> void:
	_telemetry = data
	_ship_lbl.text = str(data.get("ship_name", "Starfighter"))
	_hdg_lbl.text = "HDG %03d°" % int(round(float(data.get("heading_deg", 0.0))))
	_spd_lbl.text = "SPD %.0f m/s · ALT %.0fm" % [
		float(data.get("speed", 0.0)),
		float(data.get("altitude", 0.0)),
	]
	if _radar_holder != null:
		var hide_2d_radar: bool = (_ship_ref != null and _ship_ref.is_cockpit_cam and not _is_turret_mode)
		_radar_holder.modulate.a = 0.0 if hide_2d_radar else 1.0
	if _sim_status_lbl != null:
		var g_txt: String = "GEAR DOWN" if bool(data.get("gear_down", false)) else "GEAR UP"
		var vsi: float = float(data.get("vsi", 0.0))
		var aoa: float = float(data.get("aoa_deg", 0.0))
		var foil_txt: String = ""
		if bool(data.get("has_sfoils", false)):
			foil_txt = " · S-FOILS OPEN" if bool(data.get("sfoils_open", false)) else " · S-FOILS CLOSED"
		_sim_status_lbl.text = "%s%s · VSI %+.1f · AoA %.0f°%s" % [g_txt, " · HOVERING" if bool(data.get("still", false)) else "", vsi, aoa, foil_txt]
		if _ship_ref != null:
			var door_of: SixDofShip = _ship_ref.systems.bay if is_instance_valid(_ship_ref.systems.bay) else _ship_ref
			if door_of.systems.has_ramp():
				_sim_status_lbl.text += " · %s %s" % ["RAMP" if door_of.hangar_door == null else "HANGAR", "OPEN" if door_of.systems.ramp_open else "SHUT"]
			if _ship_ref.systems.lights_on:
				_sim_status_lbl.text += " · LIGHTS"
			if _ship_ref.systems.repairing:
				_sim_status_lbl.text += " · DROID REPAIRS %d%%" % int(_ship_ref.systems.repair_done * 100.0) if _ship_ref.systems.has_repair_droid() else " · FIRE EXTINGUISHER ON"
			if _ship_ref.systems.landing_assist:
				_sim_status_lbl.text += " · LANDING ASSIST"
	if _atmo_veil_rect != null and _atmo_veil_mat != null:
		var flash_on: bool = (GameSettings == null or GameSettings.flash_effects_enabled)
		var veil: float = float(data.get("atmo_veil", 0.0)) if flash_on else 0.0
		var heat: float = float(data.get("reentry_heat", 0.0)) if flash_on else 0.0
		_atmo_veil_rect.visible = (veil > 0.02 or heat > 0.02)
		_atmo_veil_mat.set_shader_parameter("veil_intensity", veil)
		_atmo_veil_mat.set_shader_parameter("reentry_heat", heat)
		_atmo_veil_mat.set_shader_parameter("pitch_norm", clampf(float(data.get("pitch_deg", 0.0)) / 85.0, -1.0, 1.0))
		_atmo_veil_mat.set_shader_parameter("roll_rad", float(data.get("roll_rad", 0.0)))
	if _warning_lbl != null:
		var fcnt: int = int(data.get("fire_count", 0))
		if _ship_ref != null and _ship_ref.damage.falling:
			_warning_lbl.visible = true
			_warning_lbl.text = "OUT OF CONTROL · REACTOR BURNING" if _ship_ref.damage._drifting else "ENGINES OUT · KEEP SPEED, PULL UP LATE"
		elif fcnt > 0:
			_warning_lbl.visible = true
			_warning_lbl.text = "HULL FIRE (%d)" % fcnt
		elif bool(data.get("stall_warning", false)):
			_warning_lbl.visible = true
			_warning_lbl.text = "STALL — NOSE DOWN / THROTTLE UP"
		elif float(data.get("reentry_heat", 0.0)) > 0.35:
			_warning_lbl.visible = true
			_warning_lbl.text = "RE-ENTRY HEAT — REDUCE DESCENT"
		elif float(data.get("altitude", 100.0)) < 26.0 and float(data.get("vsi", 0.0)) < -11.0 and not bool(data.get("gear_down", false)):
			_warning_lbl.visible = true
			_warning_lbl.text = "PULL UP — DEPLOY GEAR [G]"
		elif _ship_ref != null and not _ship_ref.is_landed and _ship_ref.systems.has_ramp() and _ship_ref.systems.ramp_open:
			_warning_lbl.visible = true
			_warning_lbl.text = ("RAMP" if _ship_ref.hangar_door == null else "HANGAR") + " OPEN [%s]" % InputPromptHelper.key_label(&"ship_ramp", "O")
		else:
			_warning_lbl.visible = false
	_bst_bar.value = float(data.get("boost", 100.0))
	_damage_lbl.text = _damage_text()
	_hull_bar.max_value = float(data.get("max_hull", 100.0))
	_hull_bar.value = float(data.get("hull", 100.0))
	_shd_bar.max_value = float(data.get("max_shields", 100.0))
	_shd_bar.value = float(data.get("shields", 100.0))
	_power_lbl.text = ("PWR: %s" if GameSettings.touch else "PWR: %s · F1 WEP F2 ENG F3 SHD F4 BAL") % str(data.get("power_mode", "BAL"))
	_torp_lbl.text = "TORP: %d" % int(data.get("torpedoes", 0))


func _damage_text() -> String:
	if _ship_ref == null:
		return ""
	var d: ShipDamage = _ship_ref.damage
	var out: PackedStringArray = []
	for p in ShipDamage.PARTS:
		var v: float = d.parts[p]
		if v < 0.95:
			out.append("%s %s" % [str(ShipDamage.NAMES[p]).to_upper(), "OUT" if v <= 0.0 else "%d%%" % int(v * 100.0)])
	if d.temporary and d.flight_left > 0.0:
		out.append("PATCHES HOLD %d:%02d" % [int(d.flight_left) / 60, int(d.flight_left) % 60])
	return "\n".join(out)


static func project_waypoint_to_edge(cam: Camera3D, wpos: Vector3, sz: Vector2, pad_x: float = 48.0, pad_top: float = 48.0, pad_bot: float = 96.0) -> Dictionary:
	# Exact camera-space bearing projection: never flips or glitches behind camera or near z=0!
	var loc: Vector3 = cam.global_transform.affine_inverse() * wpos
	var min_x: float = pad_x
	var max_x: float = maxf(pad_x + 4.0, sz.x - pad_x)
	var min_y: float = pad_top
	var max_y: float = maxf(pad_top + 4.0, sz.y - pad_bot)
	if loc.z < -0.25:
		var sp: Vector2 = cam.unproject_position(wpos)
		if sp.x >= min_x and sp.x <= max_x and sp.y >= min_y and sp.y <= max_y:
			return {"pos": sp, "on_screen": true, "dir": Vector2.ZERO}
	var d2 := Vector2(loc.x, -loc.y)
	if d2.length_squared() < 1e-6:
		d2 = Vector2(0.0, 1.0)
	d2 = d2.normalized()
	var rect_ctr := Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)
	var half_w: float = maxf(2.0, (max_x - min_x) * 0.5)
	var half_h: float = maxf(2.0, (max_y - min_y) * 0.5)
	var tx: float = half_w / maxf(absf(d2.x), 1e-5)
	var ty: float = half_h / maxf(absf(d2.y), 1e-5)
	var t: float = minf(tx, ty)
	return {"pos": rect_ctr + d2 * t, "on_screen": false, "dir": d2}


func _draw_waypoint_badge(pos: Vector2, on_screen: bool, dir: Vector2, label_txt: String, col: Color, sz: Vector2) -> void:
	if on_screen:
		var dr: float = 10.0
		_vector_layer.draw_polyline(PackedVector2Array([
			pos + Vector2(0, -dr), pos + Vector2(dr, 0), pos + Vector2(0, dr), pos + Vector2(-dr, 0), pos + Vector2(0, -dr)
		]), Color(col.r, col.g, col.b, 0.90), 1.7)
	else:
		# Crisp outward directional chevron pinned right on viewport edge
		var n := dir.normalized() if dir.length_squared() > 0.001 else Vector2.UP
		var perp := Vector2(-n.y, n.x)
		var tip: Vector2 = pos + n * 10.0
		var b1: Vector2 = pos - n * 6.0 + perp * 7.0
		var b2: Vector2 = pos - n * 6.0 - perp * 7.0
		_vector_layer.draw_colored_polygon(PackedVector2Array([tip, b1, b2]), Color(col.r, col.g, col.b, 0.95))
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var tsz: Vector2 = font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var lx: float = clampf(pos.x - tsz.x * 0.5, 10.0, maxf(10.0, sz.x - tsz.x - 10.0))
		var ly: float = pos.y - 18.0 if pos.y > 46.0 else pos.y + 24.0
		ly = clampf(ly, 18.0, maxf(18.0, sz.y - 14.0))
		_vector_layer.draw_rect(Rect2(lx - 5.0, ly - 11.0, tsz.x + 10.0, 15.0), Color(0.04, 0.04, 0.05, 0.82), true)
		_vector_layer.draw_string(font, Vector2(lx, ly), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col.lightened(0.26))


# Pitch lines, level with the real horizon however the ship rolls. Space has no up or down, so they fade out there.
func _draw_horizon(ctr: Vector2, font: Font) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var a: float = 1.0 - smoothstep(HORIZON_FADE_START, HORIZON_FADE_END, float(_telemetry.get("altitude", 0.0)))
	if cam == null or a <= 0.0:
		return
	var pitch_deg: float = rad_to_deg(asin(clampf(-cam.global_basis.z.y, -1.0, 1.0)))
	_vector_layer.draw_set_transform(ctr, atan2(cam.global_basis.x.y, cam.global_basis.y.y))
	for step_deg: int in range(-90, 91, 15):
		var y: float = (pitch_deg - float(step_deg)) * 3.1
		if absf(y) > 135.0:
			continue
		var w: float = 68.0 if step_deg == 0 else 30.0
		var thick: float = 2.0 if step_deg == 0 else 1.5
		var col := Color(COL_CYAN if step_deg >= 0 else COL_ACCENT, a)
		for side: float in [-1.0, 1.0]:
			var from := Vector2(side * 30.0, y)
			var to := Vector2(side * (30.0 + w), y)
			_vector_layer.draw_line(from, to, Color(0.0, 0.0, 0.0, 0.35 * a), thick + 1.6, true)
			_vector_layer.draw_line(from, to, col, thick, true)
		if font != null and (absi(step_deg) == 45 or absi(step_deg) == 90):
			_vector_layer.draw_string(font, Vector2(w + 36.0, y + 4.0), "%+d°" % step_deg, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
	_vector_layer.draw_set_transform(Vector2.ZERO)


func _draw_vectors() -> void:
	var sz: Vector2 = _vector_layer.size
	var ctr: Vector2 = sz * 0.5
	var font_hud: Font = ThemeDB.fallback_font
	if _is_turret_mode:
		# Crisp gunner turret crosshair ring + sniper magnification scope readout
		var zoom_x: float = _active_turret_ref.get_zoom_factor() if (_active_turret_ref != null and is_instance_valid(_active_turret_ref)) else 1.0
		var is_zoomed: bool = zoom_x > 1.35
		if is_zoomed:
			_vector_layer.draw_arc(ctr, 148.0, 0.0, TAU, 56, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.38), 1.5)
			_vector_layer.draw_arc(ctr, 76.0, 0.0, TAU, 40, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.52), 1.2)
			for sgn in [-1.0, 1.0]:
				_vector_layer.draw_line(ctr + Vector2(sgn * 16.0, 0.0), ctr + Vector2(sgn * 140.0, 0.0), Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.60), 1.1)
				for tick in [40.0, 72.0, 104.0]:
					_vector_layer.draw_line(ctr + Vector2(sgn * tick, -5.0), ctr + Vector2(sgn * tick, 5.0), COL_ACCENT, 1.2)
			_vector_layer.draw_line(ctr + Vector2(0.0, 16.0), ctr + Vector2(0.0, 128.0), Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.55), 1.1)
		_vector_layer.draw_arc(ctr, 22.0, 0.0, TAU, 32, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.78), 1.6)
		_vector_layer.draw_line(ctr + Vector2(-36, 0), ctr + Vector2(-12, 0), COL_ACCENT, 1.5)
		_vector_layer.draw_line(ctr + Vector2(12, 0), ctr + Vector2(36, 0), COL_ACCENT, 1.5)
		_vector_layer.draw_line(ctr + Vector2(0, -36), ctr + Vector2(0, -12), COL_ACCENT, 1.5)
		_vector_layer.draw_line(ctr + Vector2(0, 12), ctr + Vector2(0, 36), COL_ACCENT, 1.5)
		_vector_layer.draw_circle(ctr, 2.0, COL_ACCENT)
		if font_hud != null:
			var ztxt: String = "ZOOM %.1fx  [RMB · Scroll]" % zoom_x if is_zoomed else "OPTICS 1.0x  [Hold RMB Zoom]"
			var zsz: Vector2 = font_hud.get_string_size(ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			_vector_layer.draw_string(font_hud, ctr + Vector2(-zsz.x * 0.5, 56.0 if not is_zoomed else 166.0), ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_ACCENT)
	else:
		# White dot in the middle: where the pilot looks and the ship flies to. Blue crosshair: where the guns point.
		var rc: Vector2 = ctr + (_telemetry.get("aim_reticle_offset", Vector2.ZERO) as Vector2)
		if _ship_ref == null or not _ship_ref.is_landed:
			if rc.distance_to(ctr) > 24.0:
				_vector_layer.draw_line(ctr + ctr.direction_to(rc) * 6.0, rc - ctr.direction_to(rc) * 14.0, Color(1.0, 1.0, 1.0, 0.22), 1.2, true)
			_vector_layer.draw_circle(ctr, 3.0, Color(1.0, 1.0, 1.0, 0.95))
		var rcol := Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.90)
		_vector_layer.draw_arc(rc, 11.0, 0.0, TAU, 24, rcol, 1.7)
		_vector_layer.draw_line(rc + Vector2(-22, 0), rc + Vector2(-11, 0), rcol, 1.6)
		_vector_layer.draw_line(rc + Vector2(11, 0), rc + Vector2(22, 0), rcol, 1.6)
		_vector_layer.draw_line(rc + Vector2(0, -18), rc + Vector2(0, -11), rcol, 1.6)
		_vector_layer.draw_circle(rc, 2.2, rcol)

		_draw_horizon(ctr, font_hud)

		# Clear Atmosphere ↔ Orbit orientation banner & zenith/nadir cues
		var alt_m: float = float(_telemetry.get("altitude", 0.0))
		var vsi_m: float = float(_telemetry.get("vsi", 0.0))
		if alt_m >= 360.0 and alt_m <= 1250.0 and font_hud != null:
			var up_txt: String = "▲ ORBIT / SPACE (+90°)"
			var up_sz: Vector2 = font_hud.get_string_size(up_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			_vector_layer.draw_rect(Rect2(ctr.x - up_sz.x * 0.5 - 8.0, 92.0, up_sz.x + 16.0, 20.0), Color(0.03, 0.06, 0.12, 0.78), true)
			_vector_layer.draw_string(font_hud, Vector2(ctr.x - up_sz.x * 0.5, 106.0), up_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_CYAN)

			var dn_txt: String = "▼ PLANET SURFACE (-90°)"
			var dn_sz: Vector2 = font_hud.get_string_size(dn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			var dn_y: float = sz.y - 166.0
			_vector_layer.draw_rect(Rect2(ctr.x - dn_sz.x * 0.5 - 8.0, dn_y - 14.0, dn_sz.x + 16.0, 20.0), Color(0.12, 0.07, 0.03, 0.78), true)
			_vector_layer.draw_string(font_hud, Vector2(ctr.x - dn_sz.x * 0.5, dn_y), dn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_ACCENT)

			var p_txt: String = ("CLIMBING TO ORBIT · %.0fm / 980m" % alt_m) if vsi_m >= -2.0 else ("DESCENDING TO SURFACE · %.0fm" % alt_m)
			var p_col: Color = COL_CYAN if vsi_m >= -2.0 else COL_ACCENT
			var p_sz: Vector2 = font_hud.get_string_size(p_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			_vector_layer.draw_rect(Rect2(ctr.x - p_sz.x * 0.5 - 8.0, 118.0, p_sz.x + 16.0, 18.0), Color(0.04, 0.04, 0.06, 0.76), true)
			_vector_layer.draw_string(font_hud, Vector2(ctr.x - p_sz.x * 0.5, 131.0), p_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, p_col)

	var cam: Camera3D = _active_cam_override if _active_cam_override != null else get_viewport().get_camera_3d()

	# Target Lock Diamond + Crimson Lead-Prediction Pip (Pilot mode)
	if not _is_turret_mode and bool(_telemetry.get("has_target", false)) and cam != null:
		var tgt: Variant = _telemetry.get("target_node", null)  # may just have been freed
		if is_instance_valid(tgt) and not cam.is_position_behind(tgt.global_position):
			var sp: Vector2 = cam.unproject_position(tgt.global_position)
			var r: float = 16.0
			_vector_layer.draw_polyline(PackedVector2Array([
				sp + Vector2(0, -r), sp + Vector2(r, 0), sp + Vector2(0, r), sp + Vector2(-r, 0), sp + Vector2(0, -r)
			]), COL_ACCENT, 1.8)
			var lead_p: Vector3 = _telemetry.get("lead_world_pos", tgt.global_position)
			if not cam.is_position_behind(lead_p):
				var lp: Vector2 = cam.unproject_position(lead_p)
				_vector_layer.draw_arc(lp, 9.0, 0.0, TAU, 18, COL_RED, 1.8)
				_vector_layer.draw_line(sp, lp, Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.45), 1.1)

	# Turret mode or a running scan: mark ALL spaceships (hostile red + lead pip, friendly/neutral cyan)
	var scanning: bool = _ship_ref != null and _ship_ref.systems.scan_left > 0.0
	if (_is_turret_mode or scanning) and cam != null and get_tree() != null:
		var hostiles: Array = get_tree().get_nodes_in_group("enemy_starfighters")
		var all_ships: Array = get_tree().get_nodes_in_group("targetable_ships")
		var seen_ids: Dictionary = {}
		var best_hostile: Node3D = null
		var best_ctr_dist: float = 1e9
		for node in hostiles:
			var e := node as Node3D
			if e == null or e == _ship_ref or not is_instance_valid(e) or not e.is_visible_in_tree():
				continue
			if e.get("is_dead") == true:
				continue
			var eid: int = e.get_instance_id()
			seen_ids[eid] = true
			var d_m: float = cam.global_position.distance_to(e.global_position)
			if d_m > (SCAN_RANGE if scanning else 1800.0):
				continue
			var proj_e: Dictionary = FlightHUD.project_waypoint_to_edge(cam, e.global_position, sz, 44.0, 44.0, 108.0)
			var ename: String = "HOSTILE"
			if e.get("display_name") != null and str(e.get("display_name")) != "":
				ename = str(e.get("display_name")).to_upper()
			elif e.get("ship_spec") is Dictionary:
				ename = str((e.get("ship_spec") as Dictionary).get("name", "FIGHTER")).to_upper()
			_draw_waypoint_badge(proj_e["pos"], bool(proj_e["on_screen"]), proj_e["dir"], "%s · %.0fm" % [ename, d_m], COL_RED, sz)
			if bool(proj_e["on_screen"]):
				var cd: float = (proj_e["pos"] as Vector2).distance_to(ctr)
				if cd < best_ctr_dist:
					best_ctr_dist = cd
					best_hostile = e
		if best_hostile != null and _is_turret_mode:
			var hvel := Vector3.ZERO
			if best_hostile is CharacterBody3D:
				hvel = (best_hostile as CharacterBody3D).velocity
			elif best_hostile.get("velocity") is Vector3:
				hvel = best_hostile.get("velocity")
			var t_flight: float = clampf(cam.global_position.distance_to(best_hostile.global_position) / 330.0, 0.0, 2.2)
			var lead_w: Vector3 = best_hostile.global_position + hvel * t_flight
			if not cam.is_position_behind(lead_w) and not cam.is_position_behind(best_hostile.global_position):
				var sp_h: Vector2 = cam.unproject_position(best_hostile.global_position)
				var lp_h: Vector2 = cam.unproject_position(lead_w)
				_vector_layer.draw_arc(lp_h, 9.5, 0.0, TAU, 18, COL_RED, 1.9)
				_vector_layer.draw_line(sp_h, lp_h, Color(COL_RED.r, COL_RED.g, COL_RED.b, 0.50), 1.1)
		for node in all_ships:
			var s := node as Node3D
			if s == null or s == _ship_ref or not is_instance_valid(s) or not s.is_visible_in_tree():
				continue
			if seen_ids.has(s.get_instance_id()) or s.get("is_dead") == true:
				continue
			var dm_s: float = cam.global_position.distance_to(s.global_position)
			if dm_s > (SCAN_RANGE if scanning else 2200.0):
				continue
			var proj_s: Dictionary = FlightHUD.project_waypoint_to_edge(cam, s.global_position, sz, 44.0, 44.0, 108.0)
			var sname: String = "VESSEL"
			if s.get("ship_spec") is Dictionary:
				sname = str((s.get("ship_spec") as Dictionary).get("name", "SHIP")).to_upper()
			elif s.name != "":
				sname = str(s.name).to_upper()
			_draw_waypoint_badge(proj_s["pos"], bool(proj_s["on_screen"]), proj_s["dir"], "%s · %.0fm" % [sname, dm_s], COL_CYAN, sz)

	# Diegetic Interplanetary Corridor Waypoint Diamonds / Edge Chevrons in High Orbit
	if cam != null and not _orbital_waypoints.is_empty():
		for wp in _orbital_waypoints:
			var wpos: Vector3 = wp["pos"]
			var pname: String = str(wp["name"]).to_upper()
			var dist_m: float = float(wp["dist"])
			var wcol: Color = wp["color"]
			var proj: Dictionary = FlightHUD.project_waypoint_to_edge(cam, wpos, sz, 48.0, 48.0, 112.0)
			var dist_txt: String = "%.1fkm" % (dist_m / 1000.0) if dist_m >= 1000.0 else "%.0fm" % dist_m
			_draw_waypoint_badge(proj["pos"], bool(proj["on_screen"]), proj["dir"], "%s · %s" % [pname, dist_txt], wcol, sz)

	# Temporary Surface Map Waypoint Pin (visible in-flight on same planet!)
	for w: Dictionary in wrecks if cam != null else []:
		var proj_k: Dictionary = FlightHUD.project_waypoint_to_edge(cam, w["pos"], sz, 42.0, 42.0, 108.0)
		_draw_waypoint_badge(proj_k["pos"], bool(proj_k["on_screen"]), proj_k["dir"], "%s · %.0fm" % [w["label"], cam.global_position.distance_to(w["pos"])], ShipWrecks.COL, sz)
	if cam != null and _surface_wp_active:
		var proj_w: Dictionary = FlightHUD.project_waypoint_to_edge(cam, _surface_wp_pos, sz, 42.0, 42.0, 108.0)
		var dm_w: float = cam.global_position.distance_to(_surface_wp_pos)
		_draw_waypoint_badge(proj_w["pos"], bool(proj_w["on_screen"]), proj_w["dir"], "%s · %.0fm" % [_surface_wp_label, dm_w], COL_ACCENT, sz)


func _sync_radar_vp_active() -> void:
	if _radar_vp != null:
		_radar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if (visible and is_inside_tree()) else SubViewport.UPDATE_DISABLED


func _update_3d_radar() -> void:
	if _radar_blips_root == null or _ship_ref == null:
		return
	if _radar_sp_mesh == null:
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = COL_ACCENT
		var stalk_mat := StandardMaterial3D.new()
		stalk_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		stalk_mat.albedo_color = Color(0.95, 0.68, 0.24, 0.78)
		stalk_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_radar_sp_mesh = SphereMesh.new()
		_radar_sp_mesh.radius = 0.062
		_radar_sp_mesh.height = 0.124
		_radar_sp_mesh.radial_segments = 8
		_radar_sp_mesh.rings = 4
		_radar_sp_mesh.material = bmat
		_radar_stalk_mesh = CylinderMesh.new()
		_radar_stalk_mesh.top_radius = 0.011
		_radar_stalk_mesh.bottom_radius = 0.011
		_radar_stalk_mesh.height = 1.0
		_radar_stalk_mesh.radial_segments = 5
		_radar_stalk_mesh.material = stalk_mat
		_radar_foot_mesh = SphereMesh.new()
		_radar_foot_mesh.radius = 0.024
		_radar_foot_mesh.height = 0.048
		_radar_foot_mesh.radial_segments = 6
		_radar_foot_mesh.rings = 3
		_radar_foot_mesh.material = stalk_mat

	var inv_b: Basis = _ship_ref.global_basis.inverse()
	var s_pos: Vector3 = _ship_ref.global_position
	var max_r: float = 280.0
	var b_idx: int = 0
	var s_idx: int = 0

	for node in get_tree().get_nodes_in_group("enemy_starfighters"):
		var e := node as Node3D
		if e == null or not e.visible:
			continue
		var rel: Vector3 = inv_b * (e.global_position - s_pos)
		var p: Vector3 = rel / max_r * 0.72
		if p.length() > 0.72:
			p = p.normalized() * 0.72
		if b_idx >= _radar_blip_pool.size():
			var new_blip := MeshInstance3D.new()
			new_blip.mesh = _radar_sp_mesh
			_radar_blips_root.add_child(new_blip)
			_radar_blip_pool.append(new_blip)
		var blip := _radar_blip_pool[b_idx]
		blip.visible = true
		blip.position = p
		b_idx += 1

		var h_abs: float = absf(p.y)
		if h_abs > 0.03:
			if s_idx >= _radar_stalk_pool.size():
				var new_stalk := MeshInstance3D.new()
				new_stalk.mesh = _radar_stalk_mesh
				_radar_blips_root.add_child(new_stalk)
				_radar_stalk_pool.append(new_stalk)
				var new_foot := MeshInstance3D.new()
				new_foot.mesh = _radar_foot_mesh
				_radar_blips_root.add_child(new_foot)
				_radar_foot_pool.append(new_foot)
			var stalk := _radar_stalk_pool[s_idx]
			stalk.visible = true
			stalk.position = Vector3(p.x, p.y * 0.5, p.z)
			stalk.scale = Vector3(1.0, h_abs, 1.0)
			var foot := _radar_foot_pool[s_idx]
			foot.visible = true
			foot.position = Vector3(p.x, 0.0, p.z)
			s_idx += 1

	for i in range(b_idx, _radar_blip_pool.size()):
		_radar_blip_pool[i].visible = false
	for i in range(s_idx, _radar_stalk_pool.size()):
		_radar_stalk_pool[i].visible = false
		_radar_foot_pool[i].visible = false


func _show_toast(text: String) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = text
	_toast_lbl.modulate.a = 1.0
	_toast_timer = 1.8


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer < 0.4:
			_toast_lbl.modulate.a = clampf(_toast_timer / 0.4, 0.0, 1.0)
	if not visible:
		return
	_vector_layer.queue_redraw()
	_radar_accum += delta
	if _radar_accum >= 0.066:
		_radar_accum = 0.0
		_update_3d_radar()
