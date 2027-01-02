class_name WildSpaceHUD
extends CanvasLayer

signal reset_character_requested()
signal dev_action_requested(action_id: String)
signal planet_map_requested()

# /unslop Direction:
#   Product:   Stylized Star Wars frontier sandbox HUD for Kessara & co-op play.
#   Character: sparse, tactile, frontier-instrument
#   World:     riveted durasteel graphite, weathered parchment ink, one Beskar amber accent
#   Moments:   slim precision vitals center-bottom, contextual jetpack gauge, floating crit popups
#   Signature: 1px hairline keycaps (H, R, Q, E)
#
# Controls panel is HIDDEN by default (toggle with H). Zero boxes around vitals or weapon text.

const COL_GRAPHITE := FrontierTheme.COL_SURFACE
const COL_HAIRLINE := FrontierTheme.COL_BRASS_DIM
const COL_INK_PRIMARY := FrontierTheme.COL_INK
const COL_INK_MUTED := FrontierTheme.COL_INK_MUTED
const COL_INK_SUBTLE := FrontierTheme.COL_INK_SUBTLE
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_HP := FrontierTheme.COL_HP
const COL_STAMINA := FrontierTheme.COL_STAM

var _root: Control
var _popup_layer: Control
var _hp_bar: ProgressBar
var _stamina_bar: ProgressBar
var _fuel_bar: ProgressBar
var _vehicle_boost_row: HBoxContainer
var _filter_row: HBoxContainer
var _filter_bar: ProgressBar
var _filter_lbl: Label
var _vehicle_boost_bar: ProgressBar
var _vehicle_jump_lbl: Label
var _weapon_label: Label
var _weapon_state_label: Label
var _loc_label: Label
var _cam_label: Label
var _fps_label: Label
var _room_label: Label
var _toast_label: Label
var _requirement_label: Label
var _requirement_tween: Tween
var _toast_timer: float = 0.0
var _crosshair: Control
var _crosshair_color: Color = Color(0.93, 0.90, 0.85, 0.78)
var _hit_marker_timer: float = 0.0
var _pause_backdrop: ColorRect
const COL_MISSION := Color(0.45, 0.80, 1.0)
var _pause_panel: PanelContainer
var _journal: JournalUI
var _pause_settings: SettingsPanel
var _pause_resume_btn: Button
var _pause_dev_btn: Button
var _dev_panel: PanelContainer
var _pause_code_row: HBoxContainer
var _pause_code_lbl: Label
var _revive_box: VBoxContainer
var _revive_label: Label
var _revive_bar: ProgressBar
var _interact_banner: PanelContainer
var _interact_lbl: Label
var _hp_num_lbl: Label
var _stam_num_lbl: Label
var _credits_lbl: Label
var _dialogue_box: DialogueBoxUI
var _bottom_hud_row: Control
var _waypoint_blockers: Array[Control] = []
var _last_hp_txt: String = ""
var _last_stam_txt: String = ""
var _chip_overlay: Control
var _radar: Control
var _range_lbl: Label
const TRACKER_MAX_RANGE: float = 95.0
const TRACKER_SHIP_MAX_RANGE: float = 200.0
const XRAY_MAX_RANGE: float = 38.0
const HUD_POLL_INTERVAL: float = 0.066
const FPS_UPDATE_INTERVAL: float = 0.5

var _crosshair_dirty: bool = true
var _last_heat: float = 0.0
var _fps_accum: float = FPS_UPDATE_INTERVAL
var _hud_tick_accum: float = 0.0
var _keycap_style: StyleBoxFlat
var _bar_bg_style: StyleBoxFlat
var _last_death_text: String = ""

var _hud_chips: PackedStringArray = PackedStringArray()
var _chip_enabled: Dictionary = {
	"threat_tracker": true,
	"thermal_xray": true,
	"rangefinder": true,
	"minimap": true,
	"weakspot": true,
}
var _helmet_wheel: HelmetAbilityWheel
var _wheel_open: bool = false
var _weapon_wheel: WeaponWheel
var _weapon_wheel_open: bool = false
var _swap_hold_t: float = 0.0
var _swap_held: bool = false
var _sniper_scope_layer: Control
var _sniper_scope_active: bool = false
var _sniper_scope_zoom: float = 1.0
var _sniper_scope_range: float = -1.0
var _grenade_lbl: Label
var _interact_key_lbl: Label
var _key_strip_caps: Array[Dictionary] = []
var _level_up_banner: LevelUpBannerUI
var _armor_gadgets: PackedStringArray = PackedStringArray()
var _pulse_reveal_timer: float = 0.0
var _mission_wp_active: bool = false
var _wrecks: Array = []  # ShipWrecks.markers()
var _mission_wp_pos := Vector3.ZERO
var _surface_wp_active: bool = false
var _surface_wp_pos := Vector3.ZERO
var _surface_wp_label: String = "Pin"
var _paused: bool = false
var _sheet_open: bool = false
var _lvl_label: Label
var _sheet_backdrop: ColorRect
var _sheet_title_lbl: Label
var _sheet_xp_bar: ProgressBar
var _sheet_xp_lbl: Label
var _sheet_pts_lbl: Label
var _sheet_attr_rows: Dictionary = {}
var _sheet_derived_lbl: Label
var _sheet_res_lbl: Label
var _sheet_close_btn: Button
var _sheet_tab_stats_btn: Button
var _sheet_tab_inv_btn: Button
var _sheet_stats_box: VBoxContainer
var _sheet_inv_box: VBoxContainer
var _sheet_equipped_box: VBoxContainer
var _sheet_bag_box: VBoxContainer
var _sheet_inv_mats_lbl: Label
var _sheet_active_tab: int = 0  # 0 stats, 1 inventory
var _heat_lbl: Label
var _mission_lbl: Label
var _manual_overlay: FieldManualBook
var _death_overlay: ColorRect
var _death_sub_lbl: Label
var _death_respawn_btn: Button
var _death_timer: float = 0.0
var _death_coop: bool = false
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
	GameEvents.mission_requirement_met.connect(_show_requirement_met)
	GameEvents.revive_prompt_changed.connect(_on_revive_prompt)
	GameEvents.session_info_changed.connect(_on_session_info)
	GameEvents.helmet_hud_chips_changed.connect(_on_hud_chips_changed)
	GameEvents.armor_gadgets_changed.connect(_on_armor_gadgets_changed)
	GameEvents.interact_prompt_changed.connect(_on_interact_prompt)
	GameEvents.sensor_pulse_triggered.connect(_on_sensor_pulse)
	GameEvents.hero_xp_changed.connect(_on_xp_changed)
	GameEvents.resources_changed.connect(_on_resources_changed)
	GameEvents.inventory_changed.connect(_on_inventory_changed)
	GameEvents.heat_changed.connect(_on_heat_changed)
	GameEvents.player_death_state_changed.connect(_on_player_death_state_changed)
	GameEvents.sniper_scope_changed.connect(_on_sniper_scope_changed)
	GameEvents.dialogue_requested.connect(_on_dialogue_requested)
	GameEvents.dialogue_choice_requested.connect(_on_dialogue_requested)
	GameEvents.hero_leveled_up.connect(_on_hero_leveled_up)
	GameEvents.missions_updated.connect(_on_missions_updated)
	if GameSettings != null and not GameSettings.keybindings_changed.is_connected(_refresh_keybind_prompts):
		GameSettings.keybindings_changed.connect(_refresh_keybind_prompts)

	_refresh_keybind_prompts()
	GameSettings.capture_mouse_if_focused()


func set_hero(hero: HeroController) -> void:
	_hero_ref = hero
	if hero != null and hero.stats != null:
		if _credits_lbl != null:
			_credits_lbl.text = "%d cr" % hero.stats.credits
		if not hero.stats.helmet_chip_toggles.is_empty():
			for cid in hero.stats.helmet_chip_toggles.keys():
				_chip_enabled[str(cid)] = bool(hero.stats.helmet_chip_toggles[cid])
			_refresh_chip_visibility()
		# The hero loads its profile before this HUD exists, so replay the state it already announced.
		hero._emit_ui_state(true)
		hero._emit_progression_state()


func set_location_label(loc_text: String) -> void:
	if _loc_label != null:
		_loc_label.text = loc_text


func set_mission_waypoint(active: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	_mission_wp_active = active
	_mission_wp_pos = world_pos
	if active and not _chip_overlay.visible:
		_update_chip_overlay_visibility()


func set_wrecks(marks: Array) -> void:
	if marks == _wrecks:
		return
	_wrecks = marks
	_update_chip_overlay_visibility()


func set_surface_waypoint(active: bool, world_pos: Vector3, label: String = "Pin") -> void:
	_surface_wp_active = active
	_surface_wp_pos = world_pos
	_surface_wp_label = label
	_update_chip_overlay_visibility()
	if _chip_overlay != null and _chip_overlay.visible:
		_chip_overlay.queue_redraw()


func _make_panel_style(bg: Color = COL_GRAPHITE, border: Color = COL_HAIRLINE, radius: int = 8) -> StyleBoxTexture:
	var _unused_r: int = radius
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.6, 16, 12, bg)


func _make_slim_bar(fill_col: Color, width: float, height: float, max_v: float = 100.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = max_v
	bar.value = max_v
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, height)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	FrontierTheme.apply_bar(bar, fill_col)
	return bar


## Called by CanyonGas. left: seconds until it is full, at the speed it fills up right now
func set_gas_filter(shown: bool, air: float, left: float, in_gas: bool) -> void:
	_filter_row.visible = shown
	if not shown:
		return
	_filter_bar.value = air
	_filter_lbl.text = "%d:%02d" % [int(left) / 60, int(left) % 60]
	var low: bool = left < CanyonGas.LOW_AIR_SEC and in_gas
	_filter_lbl.add_theme_color_override("font_color", FrontierTheme.COL_HP if low and fmod(left, 1.0) > 0.4 else COL_INK_PRIMARY)


func _make_keycap(key_text: String) -> Label:
	var lbl := Label.new()
	lbl.text = key_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(20, 18)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", COL_INK_PRIMARY)
	lbl.add_theme_stylebox_override("normal", FrontierTheme.keycap_style())
	return lbl


func _make_menu_btn(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(240, 36)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 13)
	FrontierTheme.apply_button(btn, false, 14, 7)
	return btn


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "HUDRoot"
	_root.theme = FrontierTheme.build_global_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Floating 3D-projected Damage Popup Layer
	_popup_layer = Control.new()
	_popup_layer.name = "PopupLayer"
	_popup_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_popup_layer)

	# Diegetic Helmet Threat Tracker Overlay (only draws when chip_threat_tracker equipped OR sensor pulse!)
	_chip_overlay = Control.new()
	_chip_overlay.name = "ChipOverlay"
	_chip_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chip_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_overlay.visible = false
	_chip_overlay.draw.connect(_draw_chip_overlay)
	_root.add_child(_chip_overlay)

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

	# ---- TOP ROW: Quiet Location Pill (top-left) + Status Pill & Holo-Radar (top-right) ----
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 12)
	frame.add_child(top_row)

	var loc_pill := PanelContainer.new()
	loc_pill.name = "LocationPill"
	loc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FrontierTheme.apply_panel(loc_pill, false, 14, 6)
	top_row.add_child(loc_pill)

	var lp_h := HBoxContainer.new()
	lp_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lp_h.add_theme_constant_override("separation", 10)
	loc_pill.add_child(lp_h)

	_loc_label = Label.new()
	_loc_label.text = "Mos Vespera · Kessara"
	_loc_label.add_theme_font_size_override("font_size", 13)
	_loc_label.add_theme_color_override("font_color", COL_INK_PRIMARY)
	lp_h.add_child(_loc_label)

	_cam_label = Label.new()
	_cam_label.text = "1P" if (GameSettings == null or GameSettings.prefer_first_person) else "3P"
	_cam_label.add_theme_font_size_override("font_size", 11)
	_cam_label.add_theme_color_override("font_color", COL_ACCENT)
	lp_h.add_child(_cam_label)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spacer)

	var top_right_v := VBoxContainer.new()
	top_right_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_v.alignment = BoxContainer.ALIGNMENT_END
	top_right_v.add_theme_constant_override("separation", 8)
	top_row.add_child(top_right_v)

	var status_pill := PanelContainer.new()
	status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FrontierTheme.apply_panel(status_pill, false, 12, 6)
	top_right_v.add_child(status_pill)

	var sp_h := HBoxContainer.new()
	sp_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp_h.add_theme_constant_override("separation", 10)
	status_pill.add_child(sp_h)

	_room_label = Label.new()
	_room_label.text = ""
	_room_label.add_theme_font_size_override("font_size", 12)
	_room_label.add_theme_color_override("font_color", COL_ACCENT)
	_room_label.visible = false
	sp_h.add_child(_room_label)

	_mission_lbl = Label.new()
	_mission_lbl.name = "ActiveMissionLabel"
	_mission_lbl.text = ""
	_mission_lbl.add_theme_font_size_override("font_size", 11)
	_mission_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	_mission_lbl.visible = false
	sp_h.add_child(_mission_lbl)

	_heat_lbl = Label.new()
	_heat_lbl.name = "ImperialHeatPips"
	_heat_lbl.text = ""
	_heat_lbl.add_theme_font_size_override("font_size", 12)
	_heat_lbl.add_theme_color_override("font_color", COL_HP)
	_heat_lbl.visible = false
	sp_h.add_child(_heat_lbl)

	_fps_label = Label.new()
	_fps_label.text = "60 fps"
	_fps_label.add_theme_font_size_override("font_size", 12)
	_fps_label.add_theme_color_override("font_color", COL_INK_MUTED)
	sp_h.add_child(_fps_label)

	# Diegetic Holographic Minimap Radar (visible ONLY when Helmet has chip_minimap!)
	_radar = Control.new()
	_radar.name = "HoloRadar"
	_radar.custom_minimum_size = Vector2(124, 124)
	_radar.size_flags_horizontal = Control.SIZE_SHRINK_END
	_radar.visible = false
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radar.draw.connect(_draw_radar)
	top_right_v.add_child(_radar)
	_waypoint_blockers.assign([loc_pill, status_pill, _radar])

	# ---- MIDDLE SPACER (clean unobstructed playfield!) ----
	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(mid_spacer)

	# ---- BOTTOM ROW: Centered prominent [E] Interact Banner + Framed Weapon Loadout Plaque (bottom-right) ----
	var bot_row := HBoxContainer.new()
	_bottom_hud_row = bot_row
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 18)
	frame.add_child(bot_row)

	var bot_left_wrap := VBoxContainer.new()
	bot_left_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_left_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_left_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_child(bot_left_wrap)

	var vitals_plaque := PanelContainer.new()
	vitals_plaque.name = "HeroVitalsPlaque"
	vitals_plaque.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vitals_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_plaque.custom_minimum_size = Vector2(328, 0)
	FrontierTheme.apply_panel(vitals_plaque, true, 16, 12)
	bot_left_wrap.add_child(vitals_plaque)

	var vp_h := HBoxContainer.new()
	vp_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_h.add_theme_constant_override("separation", 12)
	vitals_plaque.add_child(vp_h)

	var avatar := FrontierTheme.CrestAvatar.new("E")
	avatar.custom_minimum_size = Vector2(44, 44)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vp_h.add_child(avatar)

	var vp_v := VBoxContainer.new()
	vp_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_v.add_theme_constant_override("separation", 5)
	vp_h.add_child(vp_v)

	_lvl_label = Label.new()
	_lvl_label.text = "Lvl 1 · Eng 1"
	_lvl_label.add_theme_font_size_override("font_size", 12)
	_lvl_label.add_theme_color_override("font_color", COL_ACCENT)
	vp_v.add_child(_lvl_label)

	var hp_row := HBoxContainer.new()
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation", 8)
	vp_v.add_child(hp_row)
	_hp_bar = _make_slim_bar(COL_HP, 196.0, 14.0, 120.0)
	_hp_bar.name = "VitalityBar"
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(_hp_bar)
	_hp_num_lbl = Label.new()
	_hp_num_lbl.text = "120"
	_hp_num_lbl.custom_minimum_size = Vector2(36, 0)
	_hp_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_num_lbl.add_theme_font_size_override("font_size", 11)
	_hp_num_lbl.add_theme_color_override("font_color", COL_INK_PRIMARY)
	hp_row.add_child(_hp_num_lbl)

	var st_row := HBoxContainer.new()
	st_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st_row.add_theme_constant_override("separation", 8)
	vp_v.add_child(st_row)
	_stamina_bar = _make_slim_bar(COL_STAMINA, 196.0, 10.0, 100.0)
	_stamina_bar.name = "StaminaBar"
	_stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_row.add_child(_stamina_bar)
	_stam_num_lbl = Label.new()
	_stam_num_lbl.text = "100"
	_stam_num_lbl.custom_minimum_size = Vector2(36, 0)
	_stam_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stam_num_lbl.add_theme_font_size_override("font_size", 10)
	_stam_num_lbl.add_theme_color_override("font_color", COL_INK_MUTED)
	st_row.add_child(_stam_num_lbl)

	_fuel_bar = _make_slim_bar(COL_ACCENT, 236.0, 7.0, 100.0)
	_fuel_bar.name = "JetpackBar"
	_fuel_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fuel_bar.modulate.a = 0.0
	_fuel_bar.visible = false
	vp_v.add_child(_fuel_bar)

	# Speeder repulsor boost gauge (same read as the ship HUD's boost bar), only while riding
	_vehicle_boost_row = HBoxContainer.new()
	_vehicle_boost_row.name = "VehicleBoostRow"
	_vehicle_boost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vehicle_boost_row.add_theme_constant_override("separation", 6)
	_vehicle_boost_row.visible = false
	var boost_lbl := Label.new()
	boost_lbl.text = "BOOST"
	boost_lbl.add_theme_font_size_override("font_size", 10)
	boost_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_vehicle_boost_row.add_child(boost_lbl)
	_vehicle_boost_bar = _make_slim_bar(COL_ACCENT, 180.0, 9.0, 100.0)
	_vehicle_boost_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vehicle_boost_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vehicle_boost_row.add_child(_vehicle_boost_bar)
	_vehicle_jump_lbl = Label.new()  # dim until the speeder can jump again
	_vehicle_jump_lbl.add_theme_font_size_override("font_size", 10)
	_vehicle_jump_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_vehicle_boost_row.add_child(_vehicle_jump_lbl)
	vp_v.add_child(_vehicle_boost_row)

	# What is left in the gas filter, only while it is in use or clearing
	_filter_row = HBoxContainer.new()
	_filter_row.name = "GasFilterRow"
	_filter_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_row.add_theme_constant_override("separation", 6)
	_filter_row.visible = false
	var filter_name := Label.new()
	filter_name.text = "GAS FILTER"
	filter_name.add_theme_font_size_override("font_size", 10)
	filter_name.add_theme_color_override("font_color", COL_ACCENT)
	_filter_row.add_child(filter_name)
	_filter_bar = _make_slim_bar(Color(0.62, 0.78, 0.22), 120.0, 9.0, 1.0)
	_filter_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_filter_row.add_child(_filter_bar)
	_filter_lbl = Label.new()
	_filter_lbl.custom_minimum_size = Vector2(36, 0)
	_filter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_filter_lbl.add_theme_font_size_override("font_size", 11)
	_filter_row.add_child(_filter_lbl)
	vp_v.add_child(_filter_row)

	var bot_center := VBoxContainer.new()
	bot_center.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_center.alignment = BoxContainer.ALIGNMENT_END
	bot_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_center.add_theme_constant_override("separation", 8)
	bot_row.add_child(bot_center)

	_revive_box = VBoxContainer.new()
	_revive_box.visible = false
	_revive_box.add_theme_constant_override("separation", 4)
	bot_center.add_child(_revive_box)
	_revive_label = Label.new()
	_revive_label.text = "Hold %s to revive" % InputPromptHelper.key_label(&"interact", "E")
	_revive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive_label.add_theme_font_size_override("font_size", 14)
	_revive_label.add_theme_color_override("font_color", COL_ACCENT)
	_revive_box.add_child(_revive_label)
	_revive_bar = _make_slim_bar(COL_ACCENT, 220.0, 8.0, 1.0)
	_revive_bar.value = 0.0
	_revive_box.add_child(_revive_bar)

	# Prominent, unmissable yellow-orange accented [E] Interact Banner!
	_interact_banner = PanelContainer.new()
	_interact_banner.name = "InteractPromptBanner"
	_interact_banner.visible = false
	_interact_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_banner.add_theme_stylebox_override("panel", FrontierTheme.panel_style(true, 18, 10, Color(0.085, 0.095, 0.130, 0.96)))
	bot_center.add_child(_interact_banner)

	var i_row := HBoxContainer.new()
	i_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i_row.alignment = BoxContainer.ALIGNMENT_CENTER
	i_row.add_theme_constant_override("separation", 12)
	_interact_banner.add_child(i_row)

	_interact_key_lbl = Label.new()
	_interact_key_lbl.text = InputPromptHelper.key_label(&"interact", "E")
	_interact_key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_interact_key_lbl.custom_minimum_size = Vector2(32, 30)
	_interact_key_lbl.add_theme_font_size_override("font_size", 15)
	_interact_key_lbl.add_theme_color_override("font_color", FrontierTheme.COL_INK_DARK)
	var e_sb := StyleBoxFlat.new()
	e_sb.bg_color = Color(1.0, 0.74, 0.16, 1.0)
	e_sb.border_color = Color(1.0, 0.92, 0.62, 1.0)
	e_sb.set_border_width_all(2)
	e_sb.set_corner_radius_all(4)
	_interact_key_lbl.add_theme_stylebox_override("normal", e_sb)
	i_row.add_child(_interact_key_lbl)

	_interact_lbl = Label.new()
	_interact_lbl.text = "Interact"
	_interact_lbl.add_theme_font_size_override("font_size", 16)
	_interact_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42, 1.0))
	i_row.add_child(_interact_lbl)

	var bot_right_wrap := VBoxContainer.new()
	bot_right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_right_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	bot_right_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_right_wrap.alignment = BoxContainer.ALIGNMENT_END
	bot_right_wrap.add_theme_constant_override("separation", 8)
	bot_row.add_child(bot_right_wrap)

	# Bottom-Right Credits / Money Overlay Plaque
	var credits_plaque := PanelContainer.new()
	credits_plaque.name = "CreditsPlaque"
	credits_plaque.size_flags_horizontal = Control.SIZE_SHRINK_END
	credits_plaque.custom_minimum_size = Vector2(168, 0)
	credits_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FrontierTheme.apply_panel(credits_plaque, false, 14, 7)
	bot_right_wrap.add_child(credits_plaque)

	var cr_h := HBoxContainer.new()
	cr_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr_h.alignment = BoxContainer.ALIGNMENT_END
	cr_h.add_theme_constant_override("separation", 8)
	credits_plaque.add_child(cr_h)

	var coin_pip := ColorRect.new()
	coin_pip.custom_minimum_size = Vector2(12, 12)
	coin_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_pip.rotation_degrees = 45.0
	coin_pip.pivot_offset = Vector2(6, 6)
	coin_pip.color = FrontierTheme.COL_BRASS_BRIGHT
	coin_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr_h.add_child(coin_pip)

	_credits_lbl = Label.new()
	_credits_lbl.name = "CreditsAmountLabel"
	_credits_lbl.text = "250 cr"
	_credits_lbl.add_theme_font_override("font", FrontierTheme.make_title_font())
	_credits_lbl.add_theme_font_size_override("font_size", 16)
	_credits_lbl.add_theme_color_override("font_color", FrontierTheme.COL_BRASS_BRIGHT)
	cr_h.add_child(_credits_lbl)

	var loadout_plaque := PanelContainer.new()
	loadout_plaque.name = "WeaponLoadoutPlaque"
	loadout_plaque.size_flags_horizontal = Control.SIZE_SHRINK_END
	loadout_plaque.custom_minimum_size = Vector2(268, 0)
	loadout_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FrontierTheme.apply_panel(loadout_plaque, true, 16, 12)
	bot_right_wrap.add_child(loadout_plaque)

	var bot_right := VBoxContainer.new()
	bot_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_right.add_theme_constant_override("separation", 5)
	loadout_plaque.add_child(bot_right)

	var w_top := HBoxContainer.new()
	w_top.alignment = BoxContainer.ALIGNMENT_END
	w_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_top.add_theme_constant_override("separation", 8)
	bot_right.add_child(w_top)

	_weapon_label = Label.new()
	_weapon_label.text = "Lightsaber"
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_override("font", FrontierTheme.make_title_font())
	_weapon_label.add_theme_font_size_override("font_size", 19)
	_weapon_label.add_theme_color_override("font_color", COL_INK_PRIMARY)
	w_top.add_child(_weapon_label)

	var w_sub := HBoxContainer.new()
	w_sub.alignment = BoxContainer.ALIGNMENT_END
	w_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_sub.add_theme_constant_override("separation", 6)
	bot_right.add_child(w_sub)

	_weapon_state_label = Label.new()
	_weapon_state_label.text = "Ignited · Guard ready"
	_weapon_state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_state_label.add_theme_font_size_override("font_size", 12)
	_weapon_state_label.add_theme_color_override("font_color", COL_INK_MUTED)
	w_sub.add_child(_weapon_state_label)

	_grenade_lbl = Label.new()
	_grenade_lbl.name = "GrenadeStatusLabel"
	_grenade_lbl.text = "· %s Thermal x3" % InputPromptHelper.bracket(&"throw_grenade", "4")
	_grenade_lbl.add_theme_font_size_override("font_size", 12)
	_grenade_lbl.add_theme_color_override("font_color", COL_ACCENT)
	w_sub.add_child(_grenade_lbl)

	var key_strip := HBoxContainer.new()
	key_strip.alignment = BoxContainer.ALIGNMENT_END
	key_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_strip.add_theme_constant_override("separation", 6)
	bot_right.add_child(key_strip)
	_key_strip_caps.clear()
	for pair in [[&"weapon_wheel", "B", "Wheel"], [&"character_sheet", "Tab", "Hero"], [&"inventory", "I", "Bag"], [&"galaxy_map", "M", "Map"]]:
		var cap := _make_keycap(InputPromptHelper.key_label(pair[0], pair[1]))
		key_strip.add_child(cap)
		_key_strip_caps.append({"action": pair[0], "fallback": pair[1], "label": cap})
		var kl := Label.new()
		kl.text = pair[2]
		kl.add_theme_font_size_override("font_size", 10)
		kl.add_theme_color_override("font_color", COL_INK_MUTED)
		key_strip.add_child(kl)

	if GameSettings.touch:  # the thumbs cover the lower corners
		frame.move_child(bot_row, 1)
		frame.add_theme_constant_override("separation", 20)
		bot_left_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		bot_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		bot_right_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		key_strip.visible = false

	_waypoint_blockers.append_array([vitals_plaque, _interact_banner, loadout_plaque, credits_plaque])

	# Center Dynamic Crosshair
	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_root.add_child(_crosshair)

	_range_lbl = Label.new()
	_range_lbl.name = "RangefinderLabel"
	_range_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_range_lbl.offset_left = -40
	_range_lbl.offset_right = 40
	_range_lbl.offset_top = 18
	_range_lbl.offset_bottom = 36
	_range_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_range_lbl.visible = false
	_range_lbl.add_theme_font_size_override("font_size", 10)
	_range_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.62, 0.90))
	_range_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_range_lbl)

	# Quiet Toast Notification Banner (top center)
	_toast_label = Label.new()
	_toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_top = 68
	_toast_label.offset_left = -260
	_toast_label.offset_right = 260
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_toast_label.add_theme_constant_override("shadow_offset_y", 1)
	var toast_sb := StyleBoxFlat.new()
	toast_sb.bg_color = Color(0.05, 0.06, 0.09, 0.82)
	toast_sb.border_color = Color(0.92, 0.72, 0.34, 0.85)
	toast_sb.set_border_width_all(1)
	toast_sb.set_corner_radius_all(6)
	toast_sb.content_margin_left = 14
	toast_sb.content_margin_right = 14
	toast_sb.content_margin_top = 6
	toast_sb.content_margin_bottom = 6
	_toast_label.add_theme_stylebox_override("normal", toast_sb)
	_toast_label.modulate.a = 0.0
	_toast_label.visible = false
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toast_label)

	# Own line under the toast, so a loot or kill toast in the same moment can't replace it
	_requirement_label = _toast_label.duplicate()
	_requirement_label.offset_top = 106
	_requirement_label.add_theme_color_override("font_color", FrontierTheme.COL_OK)
	_root.add_child(_requirement_label)

	# Escape Pause Overlay (bigger, darker blurred backdrop, NO Quit button, full-screen Settings!)
	_pause_backdrop = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.84), 3.4)
	_pause_backdrop.name = "GroundPauseMenu"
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
	ptitle.text = "Paused"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_override("font", FrontierTheme.make_title_font())
	ptitle.add_theme_font_size_override("font_size", 26)
	ptitle.add_theme_color_override("font_color", COL_INK_PRIMARY)
	pv.add_child(ptitle)
	pv.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS, true))

	_pause_code_row = HBoxContainer.new()
	_pause_code_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_code_row.add_theme_constant_override("separation", 8)
	_pause_code_row.visible = false
	pv.add_child(_pause_code_row)
	_pause_code_lbl = Label.new()
	_pause_code_lbl.text = "Invite code: —"
	_pause_code_lbl.add_theme_font_size_override("font_size", 13)
	_pause_code_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_pause_code_row.add_child(_pause_code_lbl)
	var copy_btn := Button.new()
	copy_btn.text = "Copy"
	FrontierTheme.apply_button(copy_btn, false, 12, 5)
	copy_btn.pressed.connect(_on_copy_invite)
	_pause_code_row.add_child(copy_btn)

	_pause_resume_btn = _make_menu_btn("Resume")
	_pause_resume_btn.custom_minimum_size = Vector2(360, 44)
	_pause_resume_btn.add_theme_font_size_override("font_size", 15)
	_pause_resume_btn.pressed.connect(_on_resume)
	pv.add_child(_pause_resume_btn)

	var manual_btn := _make_menu_btn("Field manual")
	manual_btn.custom_minimum_size = Vector2(360, 44)
	manual_btn.add_theme_font_size_override("font_size", 15)
	manual_btn.pressed.connect(func() -> void:
		if _manual_overlay != null:
			_manual_overlay.refresh_for_hero(_hero_ref.stats if _hero_ref != null else null)
			_manual_overlay.visible = true
			_pause_panel.visible = false)
	pv.add_child(manual_btn)

	var journal_btn := _make_menu_btn("Journal: dialogues and missions")
	journal_btn.custom_minimum_size = Vector2(360, 44)
	journal_btn.add_theme_font_size_override("font_size", 15)
	journal_btn.pressed.connect(func() -> void:
		_pause_panel.visible = false
		_journal.visible = true
		_journal.open(_hero_ref.stats, get_tree().get_first_node_in_group("mission_director")))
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
	menu_btn.pressed.connect(_on_main_menu)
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
	_pause_settings.name = "GroundSettingsPanel"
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

	_dev_panel = _build_dev_panel()
	pcenter.add_child(_dev_panel)
	_journal = JournalUI.new()
	_journal.visible = false
	_journal.closed.connect(_close_journal)
	pcenter.add_child(_journal)

	_build_character_sheet()

	_helmet_wheel = HelmetAbilityWheel.new()
	_helmet_wheel.name = "HelmetAbilityWheel"
	_helmet_wheel.ability_toggled.connect(_on_helmet_ability_toggled)
	_root.add_child(_helmet_wheel)

	_weapon_wheel = WeaponWheel.new()
	_weapon_wheel.name = "WeaponWheel"
	_weapon_wheel.weapon_selected.connect(_on_weapon_wheel_selected)
	_root.add_child(_weapon_wheel)

	_sniper_scope_layer = Control.new()
	_sniper_scope_layer.name = "SniperScopeOverlay"
	_sniper_scope_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sniper_scope_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sniper_scope_layer.visible = false
	_sniper_scope_layer.draw.connect(_draw_sniper_scope)
	_root.add_child(_sniper_scope_layer)

	_dialogue_box = DialogueBoxUI.new()
	_dialogue_box.name = "DialogueBoxOverlay"
	_dialogue_box.dialogue_finished.connect(func() -> void:
		if _bottom_hud_row != null:
			_bottom_hud_row.visible = true
		if not DisplayServer.get_name().begins_with("headless") and not _paused and not _sheet_open:
			GameSettings.capture_mouse_if_focused())
	_root.add_child(_dialogue_box)
	_root.move_child(_dialogue_box, _pause_backdrop.get_index())  # the Escape menu covers it

	_level_up_banner = LevelUpBannerUI.new()
	_level_up_banner.name = "LevelUpBannerUI"
	_root.add_child(_level_up_banner)

	_manual_overlay = FieldManualBook.new()
	_manual_overlay.name = "InGameFieldManualOverlay"
	_manual_overlay.visible = false
	_manual_overlay.closed.connect(func() -> void:
		if _paused and _pause_panel != null:
			_pause_panel.visible = true
			if _pause_resume_btn != null:
				_pause_resume_btn.grab_focus())
	_root.add_child(_manual_overlay)

	# Full-screen Death Overlay ("Defeated" + live countdown + clickable Respawn button)
	_death_overlay = ColorRect.new()
	_death_overlay.name = "DeathOverlay"
	_death_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_overlay.color = Color(0.11, 0.03, 0.03, 0.76)
	_death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.visible = false
	_root.add_child(_death_overlay)
	var d_center := CenterContainer.new()
	d_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_overlay.add_child(d_center)
	var d_card := PanelContainer.new()
	d_card.custom_minimum_size = Vector2(360, 0)
	FrontierTheme.apply_panel(d_card, true, 28, 24)
	d_center.add_child(d_card)
	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 12)
	d_card.add_child(d_vb)
	var d_title := Label.new()
	d_title.text = "Defeated"
	d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_title.add_theme_font_size_override("font_size", 36)
	d_title.add_theme_color_override("font_color", FrontierTheme.COL_HP.lightened(0.18))
	d_title.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02, 0.92))
	d_title.add_theme_constant_override("outline_size", 4)
	d_vb.add_child(d_title)
	d_vb.add_child(FrontierTheme.make_ornate_divider(FrontierTheme.COL_BRASS_DIM, true))
	_death_sub_lbl = Label.new()
	_death_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_sub_lbl.add_theme_font_size_override("font_size", 14)
	_death_sub_lbl.add_theme_color_override("font_color", COL_INK_PRIMARY)
	d_vb.add_child(_death_sub_lbl)
	_death_respawn_btn = Button.new()
	_death_respawn_btn.name = "RespawnNowButton"
	_death_respawn_btn.text = "Respawn now"
	_death_respawn_btn.custom_minimum_size = Vector2(200, 40)
	_death_respawn_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_death_respawn_btn.add_theme_font_size_override("font_size", 14)
	FrontierTheme.apply_button(_death_respawn_btn, true, 20, 10)
	_death_respawn_btn.pressed.connect(_on_death_respawn_pressed)
	d_vb.add_child(_death_respawn_btn)


func _build_dev_panel() -> PanelContainer:
	var dp := PanelContainer.new()
	dp.name = "DevToolsPanel"
	dp.visible = false
	dp.custom_minimum_size = Vector2(360, 0)
	FrontierTheme.apply_panel(dp, true, 20, 16)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dp.add_child(dv)
	var dt := Label.new()
	dt.text = "Developer Tools (Temporary Alpha)"
	dt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dt.add_theme_font_size_override("font_size", 14)
	dt.add_theme_color_override("font_color", COL_ACCENT)
	dv.add_child(dt)
	for entry in [
		["Unlock All Schematics, Vehicles & Ships", "unlock_all"],
		["Unlock All Missions & Bounties", "unlock_missions"],
		["+1000 XP", "add_xp"],
		["Max Level (Lvl 30 + 20 Attr Pts)", "max_level"],
		["Unlock All Force / Jedi Training (Rank 4)", "max_force"],
		["+5000 Credits & +50 All Materials", "grant_mats"],
		["God Mode (Invulnerable)", "god_mode"],
		["Free Flying [F10]", "free_fly"],
		["Refill HP / Stamina / Jetpack", "refill_vitals"],
		["Clear Imperial Heat", "clear_heat"],
		["Repair & Recall Ship to Pad", "repair_ship"],
	]:
		var b := _make_menu_btn(entry[0])
		b.custom_minimum_size = Vector2(320, 30)
		var aid: String = entry[1]
		var refresh := func() -> void: b.text = GameSettings.dev_button_text(entry[0], aid)
		dp.visibility_changed.connect(refresh)
		b.pressed.connect(func() -> void:
			dev_action_requested.emit(aid)
			refresh.call())
		dv.add_child(b)
	var back := _make_menu_btn("Back")
	back.custom_minimum_size = Vector2(320, 32)
	back.pressed.connect(func() -> void:
		_dev_panel.visible = false
		_pause_panel.visible = true
		if _pause_resume_btn != null:
			_pause_resume_btn.grab_focus())
	dv.add_child(back)
	return dp


func _build_character_sheet() -> void:
	_sheet_backdrop = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.84), 3.4)
	_sheet_backdrop.name = "CharacterSheet"
	_sheet_backdrop.visible = false
	_root.add_child(_sheet_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet_backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	FrontierTheme.apply_panel(panel, true, 22, 18)
	center.add_child(panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	panel.add_child(sv)

	var head := HBoxContainer.new()
	sv.add_child(head)
	_sheet_title_lbl = Label.new()
	_sheet_title_lbl.text = "Hero · Level 1"
	_sheet_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_title_lbl.add_theme_font_size_override("font_size", 16)
	_sheet_title_lbl.add_theme_color_override("font_color", COL_INK_PRIMARY)
	head.add_child(_sheet_title_lbl)

	_sheet_close_btn = Button.new()
	_sheet_close_btn.text = "Close"
	_sheet_close_btn.pressed.connect(func() -> void: _set_sheet_open(false))
	head.add_child(_sheet_close_btn)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	sv.add_child(tab_row)
	_sheet_tab_stats_btn = Button.new()
	_sheet_tab_stats_btn.text = "Hero & Stats" if GameSettings.touch else "Hero & Stats [Tab]"
	_sheet_tab_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_tab_stats_btn.pressed.connect(func() -> void: _set_sheet_tab(0))
	tab_row.add_child(_sheet_tab_stats_btn)
	_sheet_tab_inv_btn = Button.new()
	_sheet_tab_inv_btn.text = "Inventory" if GameSettings.touch else "Inventory [I]"
	_sheet_tab_inv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_tab_inv_btn.pressed.connect(func() -> void: _set_sheet_tab(1))
	tab_row.add_child(_sheet_tab_inv_btn)

	_sheet_stats_box = VBoxContainer.new()
	_sheet_stats_box.add_theme_constant_override("separation", 8)
	sv.add_child(_sheet_stats_box)

	_sheet_xp_bar = _make_slim_bar(COL_ACCENT, 420.0, 6.0, 120.0)
	_sheet_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_stats_box.add_child(_sheet_xp_bar)

	var xp_row := HBoxContainer.new()
	_sheet_stats_box.add_child(xp_row)
	_sheet_xp_lbl = Label.new()
	_sheet_xp_lbl.text = "XP 0 / 120"
	_sheet_xp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_xp_lbl.add_theme_font_size_override("font_size", 11)
	_sheet_xp_lbl.add_theme_color_override("font_color", COL_INK_MUTED)
	xp_row.add_child(_sheet_xp_lbl)
	_sheet_pts_lbl = Label.new()
	_sheet_pts_lbl.text = "Unspent points: 0"
	_sheet_pts_lbl.add_theme_font_size_override("font_size", 11)
	_sheet_pts_lbl.add_theme_color_override("font_color", COL_ACCENT)
	xp_row.add_child(_sheet_pts_lbl)

	var attr_box := VBoxContainer.new()
	attr_box.add_theme_constant_override("separation", 5)
	_sheet_stats_box.add_child(attr_box)
	for ak in HeroStats.ATTR_KEYS:
		var ak_cap: String = str(ak)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		attr_box.add_child(row)

		var name_l := Label.new()
		name_l.text = str(HeroStats.ATTR_LABELS[ak_cap])
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.add_theme_font_size_override("font_size", 12)
		name_l.add_theme_color_override("font_color", COL_INK_PRIMARY)
		row.add_child(name_l)

		var val_l := Label.new()
		val_l.text = "2"
		val_l.custom_minimum_size = Vector2(32, 0)
		val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_l.add_theme_font_size_override("font_size", 13)
		val_l.add_theme_color_override("font_color", COL_ACCENT)
		row.add_child(val_l)

		var add_b := Button.new()
		add_b.text = "+1"
		add_b.custom_minimum_size = Vector2(40, 26)
		add_b.pressed.connect(func() -> void:
			if _hero_ref != null and _hero_ref.spend_attribute_point(ak_cap):
				_refresh_character_sheet())
		row.add_child(add_b)
		_sheet_attr_rows[ak_cap] = {"row": row, "val": val_l, "btn": add_b}

	_sheet_derived_lbl = Label.new()
	_sheet_derived_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_derived_lbl.add_theme_font_size_override("font_size", 11)
	_sheet_derived_lbl.add_theme_color_override("font_color", COL_INK_MUTED)
	_sheet_stats_box.add_child(_sheet_derived_lbl)

	var res_head := Label.new()
	res_head.text = "Materials & credits"
	res_head.add_theme_font_size_override("font_size", 12)
	res_head.add_theme_color_override("font_color", COL_INK_PRIMARY)
	_sheet_stats_box.add_child(res_head)

	_sheet_res_lbl = Label.new()
	_sheet_res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_res_lbl.add_theme_font_size_override("font_size", 11)
	_sheet_res_lbl.add_theme_color_override("font_color", COL_INK_MUTED)
	_sheet_stats_box.add_child(_sheet_res_lbl)

	# ---- INVENTORY TAB (Equipped Slots + Backpack + Drop to Friends) ----
	_sheet_inv_box = VBoxContainer.new()
	_sheet_inv_box.name = "InventoryTabBox"
	_sheet_inv_box.visible = false
	_sheet_inv_box.add_theme_constant_override("separation", 8)
	sv.add_child(_sheet_inv_box)

	var eq_head := Label.new()
	eq_head.text = "Equipped gear"
	eq_head.add_theme_font_size_override("font_size", 12)
	eq_head.add_theme_color_override("font_color", COL_ACCENT)
	_sheet_inv_box.add_child(eq_head)

	_sheet_inv_mats_lbl = Label.new()
	_sheet_inv_mats_lbl.name = "InventoryMaterialsLabel"
	_sheet_inv_mats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sheet_inv_mats_lbl.add_theme_font_size_override("font_size", 11)
	_sheet_inv_mats_lbl.add_theme_color_override("font_color", COL_INK_MUTED)
	_sheet_inv_box.add_child(_sheet_inv_mats_lbl)

	_sheet_equipped_box = VBoxContainer.new()
	_sheet_equipped_box.add_theme_constant_override("separation", 5)
	_sheet_inv_box.add_child(_sheet_equipped_box)

	var bag_head := Label.new()
	bag_head.text = "Backpack (drop gear to share with friends)"
	bag_head.add_theme_font_size_override("font_size", 12)
	bag_head.add_theme_color_override("font_color", COL_ACCENT)
	_sheet_inv_box.add_child(bag_head)

	var bag_scroll := ScrollContainer.new()
	bag_scroll.custom_minimum_size = Vector2(0, 170)
	bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet_inv_box.add_child(bag_scroll)

	_sheet_bag_box = VBoxContainer.new()
	_sheet_bag_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet_bag_box.add_theme_constant_override("separation", 5)
	bag_scroll.add_child(_sheet_bag_box)


func _draw_crosshair() -> void:
	var c := _crosshair_color
	var gap: float = 5.0
	var len_l: float = 6.0
	_crosshair.draw_line(Vector2(-gap - len_l, 0), Vector2(-gap, 0), c, 1.5)
	_crosshair.draw_line(Vector2(gap, 0), Vector2(gap + len_l, 0), c, 1.5)
	_crosshair.draw_line(Vector2(0, -gap - len_l), Vector2(0, -gap), c, 1.5)
	_crosshair.draw_line(Vector2(0, gap), Vector2(0, gap + len_l), c, 1.5)
	_crosshair.draw_circle(Vector2.ZERO, 1.5, c)
	# Heat of the machine gun: a ring that closes around the crosshair, red and blinking once it overheats
	if _last_heat > 0.0 and _hero_ref != null:
		var hot: bool = _hero_ref.repeater_overheated
		var ring: Color = Color(1.0, 0.16, 0.10, 0.55 + 0.40 * sin(Time.get_ticks_msec() * 0.018)) if hot else Color(1.0, 0.80, 0.34, 0.85).lerp(Color(1.0, 0.30, 0.12, 0.95), _last_heat)
		_crosshair.draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 48, Color(0.0, 0.0, 0.0, 0.28), 3.5, true)
		_crosshair.draw_arc(Vector2.ZERO, 21.0, -PI / 2.0, -PI / 2.0 + TAU * _last_heat, 48, ring, 2.5, true)
	if _hit_marker_timer > 0.0:
		var hc := Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, clampf(_hit_marker_timer / 0.16, 0.0, 1.0))
		_crosshair.draw_line(Vector2(-9, -9), Vector2(-4, -4), hc, 2.0)
		_crosshair.draw_line(Vector2(9, -9), Vector2(4, -4), hc, 2.0)
		_crosshair.draw_line(Vector2(-9, 9), Vector2(-4, 4), hc, 2.0)
		_crosshair.draw_line(Vector2(9, 9), Vector2(4, 4), hc, 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _dialogue_box != null and _dialogue_box.is_open() and not _paused:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
			_dialogue_box.advance()
			if _hero_ref != null:
				_hero_ref.jump_locked = true
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pause_menu"):
			_dialogue_box.close_dialogue()
			get_viewport().set_input_as_handled()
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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F10 and not _paused:
		dev_action_requested.emit("free_fly")
		return
	if event.is_action_pressed("helmet_wheel") and not event.is_echo() and not _paused and not _sheet_open:
		if _hero_ref != null and _hero_ref.studio_open:
			return
		_open_helmet_wheel()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("helmet_wheel") and _wheel_open:
		_close_helmet_wheel(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("weapon_wheel") and not event.is_echo() and not _paused and not _sheet_open:
		if _hero_ref != null and _hero_ref.studio_open:
			return
		_open_weapon_wheel()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("weapon_wheel") and _weapon_wheel_open:
		_close_weapon_wheel(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("weapon_swap") and not event.is_echo() and not _paused and not _sheet_open:
		if _hero_ref != null and _hero_ref.studio_open:
			return
		_swap_held = true
		_swap_hold_t = 0.0
	elif event.is_action_released("weapon_swap"):
		_swap_held = false
		if _weapon_wheel_open:
			_close_weapon_wheel(true)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("galaxy_map") and not _paused and not _sheet_open:
		if _hero_ref != null and _hero_ref.studio_open:
			return
		planet_map_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("character_sheet") and not _paused:
		if _hero_ref != null and _hero_ref.studio_open and not _sheet_open:
			return
		if _sheet_open and _sheet_active_tab == 0:
			_set_sheet_open(false)
		else:
			_set_sheet_tab(0)
			_set_sheet_open(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory") and not _paused:
		if _hero_ref != null and _hero_ref.studio_open and not _sheet_open:
			return
		if _sheet_open and _sheet_active_tab == 1:
			_set_sheet_open(false)
		else:
			_set_sheet_tab(1)
			_set_sheet_open(true)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause_menu"):
		if _sheet_open:
			_set_sheet_open(false)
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
		elif _hero_ref != null and _hero_ref.studio_open and not bool(_hero_ref.get("_mounted_vehicle")) and not _paused:
			# Let higher-layer custom GUI (Studio / Sabacc / Vendor / Shrine / Planet Map) close itself!
			return
		else:
			_set_paused(not _paused)
		get_viewport().set_input_as_handled()


func _close_journal() -> void:
	_journal.visible = false
	_pause_panel.visible = true
	_pause_resume_btn.grab_focus()


func _set_sheet_tab(tab_idx: int) -> void:
	_sheet_active_tab = tab_idx
	if _sheet_stats_box != null:
		_sheet_stats_box.visible = (tab_idx == 0)
	if _sheet_inv_box != null:
		_sheet_inv_box.visible = (tab_idx == 1)
	if _sheet_open:
		_refresh_character_sheet()


func _on_inventory_changed() -> void:
	if _sheet_open:
		_refresh_inventory_panel()


func _on_heat_changed(pips: int, _decay: float) -> void:
	if _heat_lbl == null:
		return
	_heat_lbl.visible = pips > 0
	if pips > 0:
		_heat_lbl.text = "HEAT " + "■".repeat(pips) + "□".repeat(maxi(0, 5 - pips))


func _on_missions_updated(active_missions: Array, _completed: PackedStringArray) -> void:
	if _mission_lbl == null:
		return
	if active_missions.is_empty():
		_mission_lbl.visible = false
		return
	var m: Dictionary = active_missions[0]
	var cur_txt: String = str(m.get("title", "Mission"))
	for s_var in (m.get("steps", []) as Array):
		var s: Dictionary = s_var
		if int(s.get("progress", 0)) < int(s.get("target", 1)):
			cur_txt = "%s: %s" % [str(m.get("title", "Mission")), str(s.get("label", ""))]
			if int(s.get("target", 1)) > 1:
				cur_txt += " (%d/%d)" % [int(s.get("progress", 0)), int(s.get("target", 1))]
			break
	_mission_lbl.text = "◆ " + cur_txt
	_mission_lbl.visible = true


func _set_sheet_open(open: bool) -> void:
	_sheet_open = open
	if _sheet_backdrop != null:
		_sheet_backdrop.visible = open
	if _hero_ref != null:
		_hero_ref.studio_open = open
	if open:
		_refresh_character_sheet()
		if _sheet_close_btn != null:
			_sheet_close_btn.grab_focus()
	if not DisplayServer.get_name().begins_with("headless"):
		if open:
			GameSettings.release_mouse()
		else:
			GameSettings.capture_mouse_if_focused()


func _refresh_character_sheet() -> void:
	if _hero_ref == null or _hero_ref.stats == null:
		return
	var st: HeroStats = _hero_ref.stats
	var d: Dictionary = st.get_derived()
	var xp_next: int = HeroStats.xp_to_next(st.level)
	var hname: String = str(HolonetNet.active_hero.get("name", "Hero")) if HolonetNet != null else "Hero"
	_sheet_title_lbl.text = "%s · Level %d" % [hname, st.level]
	_sheet_xp_bar.max_value = float(xp_next)
	_sheet_xp_bar.value = float(st.xp)
	_sheet_xp_lbl.text = "XP %d / %d" % [st.xp, xp_next]
	_sheet_pts_lbl.text = "Unspent points: %d" % st.unspent_points
	var has_force: bool = st.has_force_access()
	for ak in HeroStats.ATTR_KEYS:
		var row_d: Dictionary = _sheet_attr_rows[str(ak)]
		if str(ak) == "for" and row_d.has("row"):
			(row_d["row"] as Control).visible = has_force
		(row_d["row"] as Control).tooltip_text = HeroStats.attr_help(str(ak), has_force)
		(row_d["val"] as Label).text = str(st.get_attr(str(ak)))
		(row_d["btn"] as Button).disabled = (st.unspent_points <= 0)
	_sheet_derived_lbl.text = "HP %.0f · Stamina %.0f · Power x%.2f · Crit %d%% · Speed x%.2f · Studio XP x%.2f · Eng Lvl %d" % [
		float(d["max_hp"]), float(d["max_stamina"]), float(d["melee_mult"]),
		int(round(float(d["crit_chance"]) * 100.0)), float(d["move_speed_mult"]),
		float(d["studio_xp_mult"]), int(d["effective_eng_level"]),
	]
	if has_force:
		_sheet_derived_lbl.text += " · Force Rank %d (%s)" % [st.force_rank, str(ForceTraining.get_rank_spec(st.force_rank)["title"])]
	_sheet_res_lbl.text = "%d cr  ·  Durasteel: %d  ·  Circuits: %d  ·  Tibanna: %d  ·  Beskar: %d  ·  Kyber: %d" % [
		st.credits,
		int(st.resources.get("durasteel", 0)),
		int(st.resources.get("circuits", 0)),
		int(st.resources.get("tibanna", 0)),
		int(st.resources.get("beskar", 0)),
		int(st.resources.get("kyber", 0)),
	]
	_refresh_inventory_panel()


func _refresh_inventory_panel() -> void:
	if _hero_ref == null or _hero_ref.stats == null or _sheet_equipped_box == null or _sheet_bag_box == null:
		return
	for ch in _sheet_equipped_box.get_children():
		ch.queue_free()
	for ch in _sheet_bag_box.get_children():
		ch.queue_free()

	if _sheet_inv_mats_lbl != null and _hero_ref.stats != null:
		var rm: Dictionary = _hero_ref.stats.resources
		_sheet_inv_mats_lbl.text = "Materials:  Durasteel %d  ·  Circuits %d  ·  Tibanna %d  ·  Beskar %d  ·  Kyber %d" % [
			int(rm.get("durasteel", 0)), int(rm.get("circuits", 0)), int(rm.get("tibanna", 0)),
			int(rm.get("beskar", 0)), int(rm.get("kyber", 0))
		]

	for slot_def in [["weapon", "Primary"], ["weapon_2", "Blaster 2"], ["saber", "Lightsaber"], ["helmet", "Helmet"], ["armor", "Armor"], ["grenade", "Grenade"], ["special", "Special"]]:
		var slot: String = str(slot_def[0])
		var slot_title: String = str(slot_def[1])
		var rec: Dictionary = _hero_ref.stats.equipped_gear.get(slot, {})
		if slot == "saber" and rec.is_empty() and not _hero_ref.has_force_access():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_sheet_equipped_box.add_child(row)

		var slbl := Label.new()
		slbl.text = slot_title
		slbl.custom_minimum_size = Vector2(72, 0)
		slbl.add_theme_font_size_override("font_size", 11)
		slbl.add_theme_color_override("font_color", COL_INK_MUTED)
		row.add_child(slbl)

		var nlbl := Label.new()
		nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nlbl.add_theme_font_size_override("font_size", 12)
		if rec.is_empty():
			nlbl.text = "Empty" if slot in ["weapon_2", "saber", "helmet", "armor", "special"] else "Standard issue"
			nlbl.add_theme_color_override("font_color", COL_INK_SUBTLE)
			row.add_child(nlbl)
		else:
			var is_loaned_eq: bool = bool(rec.get("loaner", false))
			var eq_prefix: String = "[Loaned] " if is_loaned_eq else ""
			nlbl.text = "%s%s (%s)" % [eq_prefix, str(rec.get("name", "Gear")), str(rec.get("stats_summary", ""))]
			nlbl.add_theme_color_override("font_color", Color(0.45, 0.86, 0.98) if is_loaned_eq else COL_INK_PRIMARY)
			row.add_child(nlbl)
			if slot == "saber":
				continue
			var slot_cap: String = slot
			var ubtn := Button.new()
			ubtn.text = "Unequip"
			ubtn.custom_minimum_size = Vector2(68, 24)
			ubtn.pressed.connect(func() -> void:
				_hero_ref.unequip_gear_slot(slot_cap)
				_refresh_inventory_panel())
			row.add_child(ubtn)
			var dbtn := Button.new()
			dbtn.text = "Drop"
			dbtn.custom_minimum_size = Vector2(52, 24)
			dbtn.pressed.connect(func() -> void:
				_hero_ref.drop_gear_item(slot_cap, true)
				_refresh_inventory_panel())
			row.add_child(dbtn)

	var inv: Array[Dictionary] = _hero_ref.stats.gear_inventory
	if inv.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No spare custom gear yet — craft at a Fabrication Workbench %s or pick up dropped gear." % InputPromptHelper.bracket(&"interact", "E")
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.add_theme_font_size_override("font_size", 11)
		empty_l.add_theme_color_override("font_color", COL_INK_SUBTLE)
		_sheet_bag_box.add_child(empty_l)
	else:
		var food_counts: Dictionary = {}
		for item in inv:
			if item.has("food"):
				food_counts[item["food"]] = int(food_counts.get(item["food"], 0)) + 1
		for item in inv:
			var food_n: int = int(food_counts.get(item["food"], 0)) if item.has("food") else 1
			if food_n == 0:
				continue  # already listed with its count
			if item.has("food"):
				food_counts.erase(item["food"])
			var iid: String = str(item.get("item_id", ""))
			var icat: String = str(item.get("category", ""))
			var is_blaster_item: bool = false
			if icat == "weapon" and item.has("modular_loadout") and item["modular_loadout"] is Dictionary:
				var ml_i: Dictionary = item["modular_loadout"]
				var tpl_i: Dictionary = ModularCatalog.get_template("weapon", str(ml_i.get("template_id", "")))
				is_blaster_item = (str(tpl_i.get("kind", "blaster")) == "blaster")
			var brow := HBoxContainer.new()
			brow.add_theme_constant_override("separation", 5)
			_sheet_bag_box.add_child(brow)
			var ilbl := Label.new()
			var is_loaned_it: bool = bool(item.get("loaner", false))
			var it_prefix: String = "[Loaned] " if is_loaned_it else ""
			ilbl.text = "%s%s%s · %s" % [it_prefix, str(item.get("name", "Item")), " x%d" % food_n if food_n > 1 else "", str(item.get("stats_summary", icat.capitalize()))]
			ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ilbl.add_theme_font_size_override("font_size", 11)
			ilbl.add_theme_color_override("font_color", Color(0.45, 0.86, 0.98) if is_loaned_it else COL_INK_PRIMARY)
			brow.add_child(ilbl)
			if str(item.get("food", "")) == "fodder":
				pass  # for animals
			elif item.has("food"):
				var eat_btn := Button.new()
				eat_btn.text = "Eat"
				eat_btn.custom_minimum_size = Vector2(56, 24)
				eat_btn.pressed.connect(func() -> void:
					_hero_ref.eat_food_item(iid)
					_refresh_inventory_panel())
				brow.add_child(eat_btn)
			elif is_blaster_item:
				var eq1_btn := Button.new()
				eq1_btn.text = "#1"
				eq1_btn.tooltip_text = "Equip as Primary Blaster"
				eq1_btn.custom_minimum_size = Vector2(36, 24)
				eq1_btn.pressed.connect(func() -> void:
					_hero_ref.equip_inventory_item_to_slot(iid, "weapon")
					_refresh_inventory_panel())
				brow.add_child(eq1_btn)
				var eq2_btn := Button.new()
				eq2_btn.text = "#2"
				eq2_btn.tooltip_text = "Equip as Secondary Blaster"
				eq2_btn.custom_minimum_size = Vector2(36, 24)
				eq2_btn.pressed.connect(func() -> void:
					_hero_ref.equip_inventory_item_to_slot(iid, "weapon_2")
					_refresh_inventory_panel())
				brow.add_child(eq2_btn)
			elif not item.has("tool"):
				var eq_btn := Button.new()
				eq_btn.text = "Equip"
				eq_btn.custom_minimum_size = Vector2(56, 24)
				eq_btn.pressed.connect(func() -> void:
					_hero_ref.equip_inventory_item_to_slot(iid, icat if icat in ["helmet", "armor", "grenade", "special"] else "weapon")
					_refresh_inventory_panel())
				brow.add_child(eq_btn)
			var dr_btn := Button.new()
			dr_btn.text = "Drop"
			dr_btn.custom_minimum_size = Vector2(50, 24)
			dr_btn.pressed.connect(func() -> void:
				_hero_ref.drop_gear_item(iid, false)
				_refresh_inventory_panel())
			brow.add_child(dr_btn)


func _on_xp_changed(level: int, _xp: int, _xp_next: int, unspent: int) -> void:
	var eng: int = int(_hero_ref.stats.get_derived()["effective_eng_level"]) if (_hero_ref != null and _hero_ref.stats != null) else level
	if _lvl_label != null:
		_lvl_label.text = ("Lvl %d · Eng %d (+%d)" % [level, eng, unspent]) if unspent > 0 else ("Lvl %d · Eng %d" % [level, eng])
	if _sheet_open:
		_refresh_character_sheet()


func _on_dialogue_requested(speaker: String, role: String, lines: PackedStringArray, answers := PackedStringArray(), picked := Callable()) -> void:
	if _dialogue_box == null:
		return
	if _interact_banner != null:
		_interact_banner.visible = false
	if _bottom_hud_row != null:
		_bottom_hud_row.visible = false
	_dialogue_box.open_dialogue(speaker, role, lines, answers, picked)
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.release_mouse()


func _on_resources_changed(_res: Dictionary, credits: int) -> void:
	if _credits_lbl != null:
		_credits_lbl.text = "%d cr" % credits
	if _sheet_open:
		_refresh_character_sheet()


# The game window lost focus: stop everything and show the Escape menu, also above an open shop or terminal.
func is_wheel_open() -> bool:
	return _wheel_open or _weapon_wheel_open


func pause_for_focus_loss() -> void:
	if _paused:
		return
	if _wheel_open:
		_close_helmet_wheel(false)
	if _weapon_wheel_open:
		_close_weapon_wheel(false)
	_set_paused(true)


func _set_paused(p: bool) -> void:
	_paused = p
	layer = 50 if p else 5
	_pause_backdrop.visible = p
	if _pause_dev_btn != null:
		_pause_dev_btn.visible = (GameSettings != null and GameSettings.dev_mode)
	if not p:
		if _pause_settings != null:
			_pause_settings.visible = false
		if _dev_panel != null:
			_dev_panel.visible = false
		_pause_panel.visible = true
	get_tree().paused = p
	if p and _pause_resume_btn != null:
		_pause_resume_btn.grab_focus()
	if not DisplayServer.get_name().begins_with("headless"):
		if p:
			GameSettings.release_mouse()
		elif not is_dialogue_open() and not (_hero_ref != null and _hero_ref.studio_open):
			GameSettings.capture_mouse_if_focused()


func _on_resume() -> void:
	_set_paused(false)


func _on_copy_invite() -> void:
	if _active_room_code != "":
		DisplayServer.clipboard_set(_active_room_code)
		_show_toast("Copied invite code %s" % _active_room_code)


func _on_main_menu() -> void:
	_set_paused(false)
	HolonetNet.disconnect_session()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_quit() -> void:
	get_tree().quit()


func _on_vitals(hp: float, max_hp: float, stam: float, max_stam: float, fuel: float, max_fuel: float) -> void:
	if absf(_hp_bar.max_value - max_hp) > 0.05:
		_hp_bar.max_value = max_hp
	if absf(_hp_bar.value - hp) > 0.05:
		_hp_bar.value = hp
	if _hp_num_lbl != null:
		var htxt: String = "%d" % int(ceilf(hp))
		if htxt != _last_hp_txt:
			_last_hp_txt = htxt
			_hp_num_lbl.text = htxt
	if absf(_stamina_bar.max_value - max_stam) > 0.05:
		_stamina_bar.max_value = max_stam
	if absf(_stamina_bar.value - stam) > 0.05:
		_stamina_bar.value = stam
	if _stam_num_lbl != null:
		var stxt: String = "%d" % int(ceilf(stam))
		if stxt != _last_stam_txt:
			_last_stam_txt = stxt
			_stam_num_lbl.text = stxt
	if absf(_fuel_bar.max_value - max_fuel) > 0.05:
		_fuel_bar.max_value = max_fuel
	if absf(_fuel_bar.value - fuel) > 0.05:
		_fuel_bar.value = fuel
	_fuel_ratio_current = fuel / maxf(1.0, max_fuel)


func _on_weapon(wname: String, ignited: bool, blocking: bool, perfect: bool) -> void:
	var next_label: String = wname
	var next_state: String = ""
	var next_crosshair_col: Color = _crosshair_color
	if wname == "LIGHTSABER":
		next_label = "Lightsaber"
		if perfect:
			next_state = "Perfect deflect"
			next_crosshair_col = COL_ACCENT
		elif blocking:
			next_state = "Guard raised"
			next_crosshair_col = COL_STAMINA
		elif ignited:
			next_state = "Ignited · Guard ready"
			next_crosshair_col = Color(0.93, 0.90, 0.85, 0.78)
		else:
			next_state = "Stowed"
			next_crosshair_col = Color(0.68, 0.63, 0.56, 0.68)
	elif wname.begins_with("GRENADE:"):
		next_label = wname.substr(8)
		var gcnt: int = _hero_ref.grenade_count if _hero_ref != null else 0
		next_state = ("Aiming arc · LMB Throw (x%d)" % gcnt) if blocking else ("LMB Throw · RMB Aim (x%d)" % gcnt)
		next_crosshair_col = Color(1.0, 0.44, 0.16, 0.92)
	elif wname == "UNARMED":
		next_label = "Unarmed"
		next_state = "Holstered"
		next_crosshair_col = Color(0.76, 0.72, 0.66, 0.60)
	elif wname == "DL-44 BLASTER":
		next_label = "DL-44 Blaster"
		next_state = "Ready · ADS on RMB"
		next_crosshair_col = Color(0.88, 0.44, 0.28, 0.88)
	else:
		var spd_tag: String = ("%.0f m/s" % _hero_ref._custom_bolt_speed) if (_hero_ref != null and _hero_ref._custom_weapon_kind == "blaster") else "Custom"
		next_state = ("ADS Zoom · %s" % spd_tag) if blocking else ("Ready · %s" % spd_tag)
		next_crosshair_col = Color(0.28, 0.86, 1.0, 0.90) if (_hero_ref != null and _hero_ref._custom_stun_bolts) else Color(0.95, 0.56, 0.22, 0.90)
	if _weapon_label.text != next_label:
		_weapon_label.text = next_label
	if _weapon_state_label.text != next_state:
		_weapon_state_label.text = next_state
	if _crosshair_color != next_crosshair_col:
		_crosshair_color = next_crosshair_col
		_crosshair_dirty = true
	if _grenade_lbl != null and _hero_ref != null:
		var gname: String = str(_hero_ref.equipped_grenade.get("name", "Thermal")).split(" ")[0]
		var gtxt: String = "· %s %s x%d" % [InputPromptHelper.bracket(&"throw_grenade", "4"), gname, _hero_ref.grenade_count]
		if _grenade_lbl.text != gtxt:
			_grenade_lbl.text = gtxt


func _refresh_keybind_prompts() -> void:
	if _interact_key_lbl != null:
		_interact_key_lbl.text = InputPromptHelper.key_label(&"interact", "E")
	for entry in _key_strip_caps:
		var cap := entry["label"] as Label
		if cap != null:
			cap.text = InputPromptHelper.key_label(entry["action"], str(entry["fallback"]))
	if _grenade_lbl != null and _hero_ref != null:
		var gname: String = str(_hero_ref.equipped_grenade.get("name", "Thermal")).split(" ")[0]
		_grenade_lbl.text = "· %s %s x%d" % [InputPromptHelper.bracket(&"throw_grenade", "4"), gname, _hero_ref.grenade_count]
	elif _grenade_lbl != null:
		_grenade_lbl.text = "· %s Thermal x3" % InputPromptHelper.bracket(&"throw_grenade", "4")


func _on_hero_leveled_up(new_level: int, unspent_points: int) -> void:
	if AudioDirector != null:
		AudioDirector.play_level_up_fanfare()
	var new_pages := PackedStringArray()
	var eng_lvl: int = 1
	if _hero_ref != null and _hero_ref.stats != null:
		eng_lvl = int(_hero_ref.stats.get_derived().get("effective_eng_level", 1))
		new_pages = FieldManualBook.sync_progression_unlocks(_hero_ref.stats, true)
	if _level_up_banner != null:
		var has_force: bool = (_hero_ref != null and _hero_ref.has_force_access())
		_level_up_banner.show_level_up(maxi(1, new_level - 1), new_level, unspent_points, has_force, eng_lvl, new_pages)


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
		_revive_label.text = "Hold %s to revive %s" % [InputPromptHelper.key_label(&"interact", "E"), ally_name]
		_revive_bar.value = progress


func _on_hit_confirmed(_is_crit: bool) -> void:
	_hit_marker_timer = 0.18
	_crosshair_dirty = true


func is_chip_active(chip_id: String) -> bool:
	return _hud_chips.has(chip_id) and bool(_chip_enabled.get(chip_id, true))


func set_chip_enabled(chip_id: String, enabled: bool) -> void:
	_chip_enabled[chip_id] = enabled
	_refresh_chip_visibility()


func _update_chip_overlay_visibility() -> void:
	if _chip_overlay != null:
		_chip_overlay.visible = _mission_wp_active or _surface_wp_active or not _wrecks.is_empty() or is_chip_active("threat_tracker") or is_chip_active("thermal_xray") or _pulse_reveal_timer > 0.0


func _refresh_chip_visibility() -> void:
	if _radar != null:
		_radar.visible = is_chip_active("minimap")
	if _range_lbl != null:
		_range_lbl.visible = is_chip_active("rangefinder")
	_update_chip_overlay_visibility()
	if _chip_overlay != null and _chip_overlay.visible:
		_chip_overlay.queue_redraw()


func _open_helmet_wheel() -> void:
	if _helmet_wheel == null:
		return
	_wheel_open = true
	if _hero_ref != null:
		_hero_ref.studio_open = true
	_helmet_wheel.open_wheel(_hud_chips, _chip_enabled)
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.release_mouse()


func _close_helmet_wheel(commit_hovered: bool = true) -> void:
	_wheel_open = false
	if _helmet_wheel != null:
		_helmet_wheel.close_wheel(commit_hovered)
	if _hero_ref != null and not _sheet_open:
		_hero_ref.studio_open = false
	if not DisplayServer.get_name().begins_with("headless") and not _paused and not _sheet_open:
		GameSettings.capture_mouse_if_focused()


func _open_weapon_wheel() -> void:
	if _weapon_wheel == null or _hero_ref == null:
		return
	_weapon_wheel_open = true
	_hero_ref.studio_open = true
	var kcol := Color(0.32, 0.80, 1.0)
	if _hero_ref.saber_3p != null:
		kcol = _hero_ref.saber_3p.blade_color
	var gname: String = str(_hero_ref.equipped_grenade.get("name", "Thermal"))
	var w1_d: Dictionary = _hero_ref.stats.equipped_gear.get("weapon", {}) if _hero_ref.stats != null else {}
	var w2_d: Dictionary = _hero_ref.stats.equipped_gear.get("weapon_2", {}) if _hero_ref.stats != null else {}
	var b1_name: String = str(w1_d.get("name", _hero_ref._custom_weapon_name)) if not w1_d.is_empty() else ""
	var b2_name: String = str(w2_d.get("name", "")) if not w2_d.is_empty() else ""
	_weapon_wheel.open_wheel(_hero_ref.has_force_access(), int(_hero_ref.weapon_mode), b1_name, gname, _hero_ref.grenade_count, kcol, b2_name, _hero_ref.active_blaster_slot, not w1_d.is_empty())
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.release_mouse()


func _close_weapon_wheel(commit_hovered: bool = true) -> void:
	_weapon_wheel_open = false
	if _weapon_wheel != null:
		_weapon_wheel.close_wheel(commit_hovered)
	if _hero_ref != null and not _sheet_open and not _wheel_open:
		_hero_ref.studio_open = false
	if not DisplayServer.get_name().begins_with("headless") and not _paused and not _sheet_open and not _wheel_open:
		GameSettings.capture_mouse_if_focused()


func _on_weapon_wheel_selected(action_id: String) -> void:
	if _hero_ref == null:
		return
	match action_id:
		"lightsaber":
			_hero_ref.switch_weapon(HeroController.WeaponMode.LIGHTSABER)
		"blaster":
			_hero_ref.switch_weapon(HeroController.WeaponMode.BLASTER)
		"blaster_1":
			if _hero_ref.active_blaster_slot != 0:
				_hero_ref.swap_blaster_slot()
			_hero_ref.switch_weapon(HeroController.WeaponMode.BLASTER)
		"blaster_2":
			if _hero_ref.active_blaster_slot != 1:
				_hero_ref.swap_blaster_slot()
			_hero_ref.switch_weapon(HeroController.WeaponMode.BLASTER)
		"unarmed":
			_hero_ref.switch_weapon(HeroController.WeaponMode.UNARMED)
		"grenade":
			_hero_ref.switch_weapon(HeroController.WeaponMode.GRENADE)


func _on_sniper_scope_changed(active: bool, zoom_x: float, range_m: float) -> void:
	_sniper_scope_active = active
	_sniper_scope_zoom = zoom_x
	_sniper_scope_range = range_m
	if _sniper_scope_layer != null:
		_sniper_scope_layer.visible = active
		if active:
			_sniper_scope_layer.queue_redraw()
	if _crosshair != null:
		_crosshair.visible = not active


func _draw_sniper_scope() -> void:
	if _sniper_scope_layer == null or not _sniper_scope_active:
		return
	var sz: Vector2 = _sniper_scope_layer.size
	var ctr: Vector2 = sz * 0.5
	var rad: float = minf(sz.x, sz.y) * 0.43
	# Crisp dark optical aperture mask built as outer ring polygon band + top/bottom/side shutters
	var mask_col := Color(0.015, 0.018, 0.024, 0.96)
	var segs: int = 64
	var outer_r: float = maxf(sz.x, sz.y) * 0.95
	for i in segs:
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var p_in0 := ctr + Vector2(cos(a0), sin(a0)) * rad
		var p_in1 := ctr + Vector2(cos(a1), sin(a1)) * rad
		var p_out0 := ctr + Vector2(cos(a0), sin(a0)) * outer_r
		var p_out1 := ctr + Vector2(cos(a1), sin(a1)) * outer_r
		_sniper_scope_layer.draw_colored_polygon(PackedVector2Array([p_in0, p_out0, p_out1, p_in1]), mask_col)
	# Subtle lens bevel rings & precision mil-dot crosshair
	var cyan_s := Color(0.28, 0.88, 1.0, 0.62)
	_sniper_scope_layer.draw_arc(ctr, rad, 0.0, TAU, 64, Color(0.88, 0.61, 0.24, 0.72), 2.4)
	_sniper_scope_layer.draw_arc(ctr, rad - 10.0, 0.0, TAU, 64, cyan_s, 1.2)
	_sniper_scope_layer.draw_line(ctr + Vector2(-rad + 14.0, 0.0), ctr + Vector2(rad - 14.0, 0.0), Color(0.18, 0.92, 0.98, 0.78), 1.2)
	_sniper_scope_layer.draw_line(ctr + Vector2(0.0, -rad + 14.0), ctr + Vector2(0.0, rad - 14.0), Color(0.18, 0.92, 0.98, 0.78), 1.2)
	for step in [26.0, 52.0, 78.0, 110.0, 148.0]:
		var tk: float = 8.0 if int(step) % 52 == 0 else 4.5
		_sniper_scope_layer.draw_line(ctr + Vector2(step, -tk), ctr + Vector2(step, tk), COL_ACCENT, 1.3)
		_sniper_scope_layer.draw_line(ctr + Vector2(-step, -tk), ctr + Vector2(-step, tk), COL_ACCENT, 1.3)
		_sniper_scope_layer.draw_line(ctr + Vector2(-tk, step), ctr + Vector2(tk, step), COL_ACCENT, 1.3)
		_sniper_scope_layer.draw_line(ctr + Vector2(-tk, -step * 0.75), ctr + Vector2(tk, -step * 0.75), cyan_s, 1.1)
	_sniper_scope_layer.draw_circle(ctr, 2.4, Color(1.0, 0.36, 0.24, 0.95))
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var ztxt: String = "OPTICS %.1fx  [Scroll Zoom]" % _sniper_scope_zoom
		var zsz: Vector2 = font.get_string_size(ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		_sniper_scope_layer.draw_string(font, ctr + Vector2(-zsz.x * 0.5, rad - 22.0), ztxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_ACCENT)
		if _sniper_scope_range >= 0.0:
			var rtxt: String = "RNG %.0fm" % _sniper_scope_range
			_sniper_scope_layer.draw_string(font, ctr + Vector2(38.0, -10.0), rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.50, 0.96, 0.66))


func _on_helmet_ability_toggled(chip_id: String, enabled: bool) -> void:
	_chip_enabled[chip_id] = enabled
	_refresh_chip_visibility()
	if _hero_ref != null and _hero_ref.stats != null:
		_hero_ref.stats.helmet_chip_toggles = _chip_enabled.duplicate(true)
		_hero_ref.commit_hero_progress()
	var nice_name: String = chip_id.replace("threat_tracker", "Tactical Tracker").replace("thermal_xray", "Thermal X-Ray").replace("rangefinder", "Rangefinder").replace("minimap", "Holo Minimap").replace("weakspot", "Weakspot Scan")
	GameEvents.toast_message.emit("%s: %s" % [nice_name, "ON" if enabled else "OFF"])


func _on_hud_chips_changed(chips: PackedStringArray) -> void:
	_hud_chips = chips
	_refresh_chip_visibility()


func _on_armor_gadgets_changed(gadgets: PackedStringArray) -> void:
	_armor_gadgets = gadgets


func _on_interact_prompt(show: bool, prompt_text: String) -> void:
	if _interact_banner != null:
		_interact_banner.visible = show
	if _interact_lbl != null and prompt_text != "":
		_interact_lbl.text = prompt_text


func _on_sensor_pulse(_origin: Vector3, _radius: float) -> void:
	_pulse_reveal_timer = 5.5
	_update_chip_overlay_visibility()
	if _chip_overlay != null and _chip_overlay.visible:
		_chip_overlay.queue_redraw()


func _draw_tracker_marker(sp: Vector2, col: Color, tag: String, shape_kind: String, occluded: bool, font: Font) -> void:
	var r: float = 9.0 if shape_kind != "ship" else 12.0
	match shape_kind:
		"ally":
			_chip_overlay.draw_arc(sp, r, 0.0, TAU, 16, col, 1.8)
			_chip_overlay.draw_circle(sp, 2.5, col)
		"turret":
			_chip_overlay.draw_rect(Rect2(sp.x - r, sp.y - r, r * 2.0, r * 2.0), col, false, 1.7)
		"ship":
			_chip_overlay.draw_polyline(PackedVector2Array([
				sp + Vector2(-r, -5), sp + Vector2(0, -r), sp + Vector2(r, -5),
				sp + Vector2(r, 5), sp + Vector2(0, r), sp + Vector2(-r, 5), sp + Vector2(-r, -5)
			]), col, 1.7)
		_:
			_chip_overlay.draw_polyline(PackedVector2Array([
				sp + Vector2(0, -r), sp + Vector2(r, 0), sp + Vector2(0, r), sp + Vector2(-r, 0), sp + Vector2(0, -r)
			]), col, 1.6)
	if occluded:
		var ro: float = r + 4.5
		_chip_overlay.draw_polyline(PackedVector2Array([
			sp + Vector2(0, -ro), sp + Vector2(ro, 0), sp + Vector2(0, ro), sp + Vector2(-ro, 0), sp + Vector2(0, -ro)
		]), Color(col.r, col.g, col.b, 0.48), 1.1)
	if font != null:
		_chip_overlay.draw_string(font, sp + Vector2(r + 5.0, 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)


# Moves a marker (with its label above it) out from under HUD panels: up from the bottom ones, down from the top ones.
# Panels nearest to the screen edge come first.
static func clear_of_panels(p: Vector2, label_w: float, panels: Array[Rect2], screen: Vector2) -> Vector2:
	for panel in panels:
		var left: float = clampf(p.x - label_w * 0.5, 8.0, maxf(8.0, screen.x - label_w - 8.0))
		if panel.intersects(Rect2(left - 4.0, p.y - 28.0, label_w + 8.0, 40.0)):
			p.y = panel.end.y + 34.0 if panel.get_center().y < screen.y * 0.5 else panel.position.y - 16.0
	return p


func _draw_waypoint(cam: Camera3D, font: Font, vsz: Vector2, pos: Vector3, label: String, col: Color) -> void:
	var proj_w: Dictionary = FlightHUD.project_waypoint_to_edge(cam, pos, vsz, 38.0, 44.0, 88.0)
	var eye_ref: Vector3 = _hero_ref.get_eye_position() if _hero_ref != null else cam.global_position
	var wtxt: String = "%s · %.0fm" % [label, eye_ref.distance_to(pos)]
	var wsz: Vector2 = font.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11) if font != null else Vector2.ZERO
	var panels: Array[Rect2] = []
	for blocker in _waypoint_blockers:
		if blocker.is_visible_in_tree():
			panels.append(blocker.get_global_rect())
	var spw: Vector2 = clear_of_panels(proj_w["pos"], wsz.x, panels, vsz)
	if bool(proj_w["on_screen"]):
		_chip_overlay.draw_circle(spw, 9.0, Color(col, 0.22))
		_chip_overlay.draw_polyline(PackedVector2Array([
			spw + Vector2(0, -10), spw + Vector2(10, 0), spw + Vector2(0, 10), spw + Vector2(-10, 0), spw + Vector2(0, -10)
		]), col, 2.0)
	else:
		var nd: Vector2 = (proj_w["dir"] as Vector2).normalized()
		var np := Vector2(-nd.y, nd.x)
		_chip_overlay.draw_colored_polygon(PackedVector2Array([spw + nd * 10.0, spw - nd * 6.0 + np * 7.0, spw - nd * 6.0 - np * 7.0]), col)
	if font != null:
		var lx: float = clampf(spw.x - wsz.x * 0.5, 8.0, maxf(8.0, vsz.x - wsz.x - 8.0))
		var ly: float = clampf(spw.y - 16.0 if spw.y > 42.0 else spw.y + 22.0, 18.0, maxf(18.0, vsz.y - 12.0))
		_chip_overlay.draw_rect(Rect2(lx - 4.0, ly - 11.0, wsz.x + 8.0, 15.0), Color(0.06, 0.05, 0.04, 0.84), true)
		_chip_overlay.draw_string(font, Vector2(lx, ly), wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


func _draw_chip_overlay() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var font: Font = ThemeDB.fallback_font
	var vsz: Vector2 = _chip_overlay.size
	if _mission_wp_active:
		_draw_waypoint(cam, font, vsz, _mission_wp_pos, "Mission", COL_MISSION)
	for w: Dictionary in _wrecks:
		_draw_waypoint(cam, font, vsz, w["pos"] + Vector3.UP * 3.0, w["label"], ShipWrecks.COL)
	if _surface_wp_active:
		_draw_waypoint(cam, font, vsz, _surface_wp_pos, _surface_wp_label, COL_ACCENT)

	var has_xray: bool = is_chip_active("thermal_xray") or _pulse_reveal_timer > 0.0
	var has_optical: bool = is_chip_active("threat_tracker")
	if not has_optical and not has_xray:
		return

	var eye_pos: Vector3 = _hero_ref.get_eye_position() if _hero_ref != null else cam.global_position
	var space: PhysicsDirectSpaceState3D = cam.get_world_3d().direct_space_state if cam.get_world_3d() != null else null
	var seen_ids: Dictionary = {}
	var track_groups: Array[Dictionary] = [
		{"group": "remote_heroes",              "kind": "ally"},
		{"group": "companion_droids",           "kind": "droid"},
		{"group": "enemy_turrets",              "kind": "turret"},
		{"group": "enemy_starfighters",         "kind": "fighter"},
		{"group": "targetable_ships",           "kind": "ship"},
		{"group": "force_telekinesis_vehicles", "kind": "vehicle"},
		{"group": "force_pushable",             "kind": "auto_npc"},
	]

	for spec in track_groups:
		var grp: String = str(spec["group"])
		var gkind: String = str(spec["kind"])
		for node in get_tree().get_nodes_in_group(grp):
			var nd := node as Node3D
			if nd == null or nd == _hero_ref or not nd.visible or seen_ids.has(nd.get_instance_id()):
				continue
			if nd.get("is_dead") == true:
				continue
			seen_ids[nd.get_instance_id()] = true

			var y_off: float = 1.55
			var max_r: float = TRACKER_MAX_RANGE
			var shape_k: String = "npc"
			var col := Color(0.28, 0.88, 0.58, 0.90)
			var label_prefix: String = "NPC"

			match gkind:
				"ally":
					col = Color(0.24, 0.64, 1.0, 0.96)
					label_prefix = "ALLY"
					shape_k = "ally"
				"droid":
					col = Color(0.32, 0.90, 0.72, 0.92)
					label_prefix = "DROID"
					y_off = 0.9
				"turret":
					col = Color(1.0, 0.48, 0.16, 0.95)
					label_prefix = "TURRET"
					shape_k = "turret"
					y_off = 1.2
				"fighter":
					col = Color(0.98, 0.18, 0.44, 0.95)
					label_prefix = "FIGHTER"
					shape_k = "ship"
					max_r = TRACKER_SHIP_MAX_RANGE
					y_off = 0.5
				"ship":
					var is_enemy_ship: bool = nd.is_in_group("enemy_starfighters") or (str(nd.name).to_lower().find("tie") >= 0 and nd != _hero_ref)
					col = Color(0.98, 0.18, 0.44, 0.95) if is_enemy_ship else Color(0.95, 0.78, 0.28, 0.90)
					label_prefix = "FIGHTER" if is_enemy_ship else "SHIP"
					shape_k = "ship"
					max_r = TRACKER_SHIP_MAX_RANGE
					y_off = 1.6
				"vehicle":
					col = Color(0.92, 0.74, 0.30, 0.88)
					label_prefix = "SPEEDER"
					shape_k = "ship"
					y_off = 0.85
				"auto_npc":
					var is_enemy: bool = (nd is CollisionObject3D) and (((nd as CollisionObject3D).collision_layer & (1 << 3)) != 0)
					var nm_l: String = str(nd.name).to_lower()
					if is_enemy and nm_l.find("turret") >= 0:
						col = Color(1.0, 0.48, 0.16, 0.95)
						label_prefix = "TURRET"
						shape_k = "turret"
					elif is_enemy:
						col = Color(0.96, 0.24, 0.20, 0.94)
						label_prefix = "HOSTILE"
					else:
						col = Color(0.28, 0.88, 0.58, 0.88)
						label_prefix = "NPC"

			var target_pos: Vector3 = nd.global_position + Vector3(0.0, y_off, 0.0)
			if cam.is_position_behind(target_pos):
				continue
			var dist: float = eye_pos.distance_to(target_pos)
			if dist > max_r:
				continue
			var occluded: bool = false
			if space != null and dist > 2.2:
				var q := PhysicsRayQueryParameters3D.create(eye_pos, target_pos)
				q.collision_mask = 1 << 0
				if _hero_ref != null:
					q.exclude = [_hero_ref.get_rid()]
				var hit: Dictionary = space.intersect_ray(q)
				occluded = not hit.is_empty()
			if occluded and (not has_xray or dist > XRAY_MAX_RANGE):
				continue
			if not occluded and not has_optical and not has_xray:
				continue
			var sp: Vector2 = cam.unproject_position(target_pos)
			var tag: String = ("%s · XRAY %.0fm" % [label_prefix, dist]) if occluded else ("%s · %.0fm" % [label_prefix, dist])
			_draw_tracker_marker(sp, col, tag, shape_k, occluded, font)


func _draw_radar() -> void:
	if _hero_ref == null or not _radar.visible:
		return
	var ctr: Vector2 = _radar.size * 0.5
	var rad: float = minf(ctr.x, ctr.y) - 4.0
	var max_range: float = 36.0
	_radar.draw_circle(ctr, rad, Color(0.06, 0.075, 0.085, 0.72))
	_radar.draw_arc(ctr, rad, 0.0, TAU, 36, Color(0.28, 0.82, 0.98, 0.45), 1.5)
	_radar.draw_arc(ctr, rad * 0.5, 0.0, TAU, 28, Color(0.28, 0.82, 0.98, 0.20), 1.0)
	_radar.draw_line(ctr + Vector2(-rad, 0), ctr + Vector2(rad, 0), Color(0.28, 0.82, 0.98, 0.16), 1.0)
	_radar.draw_line(ctr + Vector2(0, -rad), ctr + Vector2(0, rad), Color(0.28, 0.82, 0.98, 0.16), 1.0)

	var hpos: Vector3 = _hero_ref.global_position
	var hyaw: float = _hero_ref.rotation.y
	var rot_c: float = cos(-hyaw)
	var rot_s: float = sin(-hyaw)

	for node in get_tree().get_nodes_in_group("force_pushable"):
		var n := node as Node3D
		if n == null:
			continue
		var rel: Vector3 = n.global_position - hpos
		var dx: float = rel.x * rot_c - rel.z * rot_s
		var dz: float = rel.x * rot_s + rel.z * rot_c
		var p2 := Vector2(dx, dz) / max_range * rad
		if p2.length() > rad - 5.0:
			p2 = p2.normalized() * (rad - 5.0)
		var is_enemy: bool = (n is CollisionObject3D) and (((n as CollisionObject3D).collision_layer & (1 << 3)) != 0)
		_radar.draw_circle(ctr + p2, 3.2 if is_enemy else 2.2, Color(0.95, 0.34, 0.24) if is_enemy else Color(0.86, 0.82, 0.72, 0.75))

	# Show co-op teammates (cyan dots) & waypoint pin (amber diamond) on helmet minimap!
	for tn in get_tree().get_nodes_in_group("remote_heroes"):
		var rh := tn as Node3D
		if rh == null or not rh.visible:
			continue
		var rel_t: Vector3 = rh.global_position - hpos
		var pt := Vector2(rel_t.x * rot_c - rel_t.z * rot_s, rel_t.x * rot_s + rel_t.z * rot_c) / max_range * rad
		if pt.length() > rad - 5.0:
			pt = pt.normalized() * (rad - 5.0)
		_radar.draw_circle(ctr + pt, 3.8, Color(0.24, 0.90, 0.96, 0.95))

	if _mission_wp_active:
		var rel_m: Vector3 = _mission_wp_pos - hpos
		var pm := (Vector2(rel_m.x * rot_c - rel_m.z * rot_s, rel_m.x * rot_s + rel_m.z * rot_c) / max_range * rad).limit_length(rad - 5.0)
		_radar.draw_colored_polygon(PackedVector2Array([ctr + pm + Vector2(0, -6), ctr + pm + Vector2(6, 0), ctr + pm + Vector2(0, 6), ctr + pm + Vector2(-6, 0)]), COL_MISSION)
	if _surface_wp_active:
		var rel_w: Vector3 = _surface_wp_pos - hpos
		var pw := Vector2(rel_w.x * rot_c - rel_w.z * rot_s, rel_w.x * rot_s + rel_w.z * rot_c) / max_range * rad
		if pw.length() > rad - 6.0:
			pw = pw.normalized() * (rad - 6.0)
		var wcp: Vector2 = ctr + pw
		_radar.draw_polyline(PackedVector2Array([wcp + Vector2(0, -4), wcp + Vector2(4, 0), wcp + Vector2(0, 4), wcp + Vector2(-4, 0), wcp + Vector2(0, -4)]), COL_ACCENT, 1.5)

	# Player chevron at center pointing forward (-Z = up on radar)
	_radar.draw_colored_polygon(PackedVector2Array([ctr + Vector2(0, -6), ctr + Vector2(4, 4), ctr + Vector2(-4, 4)]), COL_ACCENT)


func _show_requirement_met(label: String) -> void:
	_requirement_label.text = "Requirement met: %s" % label
	_requirement_label.modulate.a = 1.0
	_requirement_label.visible = true
	if _requirement_tween != null:
		_requirement_tween.kill()
	_requirement_tween = create_tween()
	_requirement_tween.tween_interval(4.0)
	_requirement_tween.tween_property(_requirement_label, "modulate:a", 0.0, 0.5)
	_requirement_tween.tween_callback(_requirement_label.hide)


# Keeps toasts below the mission objective panel; 0 puts them back at the top
func set_messages_below(y: float) -> void:
	_toast_label.offset_top = maxf(68.0, y)
	_requirement_label.offset_top = _toast_label.offset_top + 38.0


# A window the radio must not be drawn over
func is_level_up_open() -> bool:
	return _level_up_banner != null and _level_up_banner.visible


func is_dialogue_open() -> bool:
	return _dialogue_box != null and _dialogue_box.is_open()


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 1.0
	_toast_label.visible = true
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


func _on_death_respawn_pressed() -> void:
	if _hero_ref != null and _hero_ref.has_method("respawn_at_start"):
		_hero_ref.respawn_at_start()
	else:
		_on_player_death_state_changed(false, 0.0, false)


func _on_player_death_state_changed(is_dead: bool, timer_sec: float, is_coop: bool) -> void:
	_death_coop = is_coop
	_death_timer = maxf(0.0, timer_sec)
	if _death_overlay != null:
		_death_overlay.visible = is_dead
		_death_overlay.mouse_filter = Control.MOUSE_FILTER_STOP if is_dead else Control.MOUSE_FILTER_IGNORE
	if _death_respawn_btn != null:
		_death_respawn_btn.text = "Extract now" if is_coop else "Respawn now"
	if not DisplayServer.get_name().begins_with("headless"):
		if is_dead:
			GameSettings.release_mouse()
		elif not _paused and not _sheet_open and not _weapon_wheel_open and not _wheel_open:
			GameSettings.capture_mouse_if_focused()
	if is_dead and _death_sub_lbl != null:
		var dtxt: String = ("Waiting for squad revive · %.1fs · %s" if is_coop else "Respawning in %.1fs · %s") % [_death_timer, "Tap Jump" if GameSettings.touch else "Press [R] or Space"]
		_last_death_text = dtxt
		_death_sub_lbl.text = dtxt


func _process(delta: float) -> void:
	if _swap_held and not _weapon_wheel_open and not _paused and not _sheet_open:
		_swap_hold_t += delta
		if _swap_hold_t >= 0.18:
			_open_weapon_wheel()
	_fps_accum += delta
	if _fps_accum >= FPS_UPDATE_INTERVAL:
		_fps_accum = 0.0
		var fps_txt: String = "%d fps" % Engine.get_frames_per_second()
		if _fps_label.text != fps_txt:
			_fps_label.text = fps_txt
	if _death_overlay != null and _death_overlay.visible:
		_death_timer = maxf(0.0, _death_timer - delta)
		if _death_sub_lbl != null:
			var dtxt: String = ("Waiting for squad revive · %.1fs · %s" if _death_coop else "Respawning in %.1fs · %s") % [_death_timer, "Tap Jump" if GameSettings.touch else "Press [R] or Space"]
			if dtxt != _last_death_text:
				_last_death_text = dtxt
				_death_sub_lbl.text = dtxt
	if _pulse_reveal_timer > 0.0:
		_pulse_reveal_timer = maxf(0.0, _pulse_reveal_timer - delta)
		if _pulse_reveal_timer <= 0.0:
			_update_chip_overlay_visibility()
	var ridden: HoverVehicle = (_hero_ref.get_parent() as HoverVehicle) if is_instance_valid(_hero_ref) else null
	if _vehicle_boost_row.visible != (ridden != null):
		_vehicle_boost_row.visible = ridden != null
		_vehicle_jump_lbl.text = "JUMP %s" % InputPromptHelper.bracket(&"jump", "Space")
	if ridden != null:
		_vehicle_jump_lbl.modulate.a = 1.0 if ridden.can_jump() else 0.3
	if ridden != null and absf(_vehicle_boost_bar.value - ridden.boost_fuel) > 0.05:
		_vehicle_boost_bar.value = ridden.boost_fuel
	# Contextual jetpack fuel gauge: fade in only when below 99%
	var target_a: float = 1.0 if _fuel_ratio_current < 0.99 else 0.0
	if absf(_fuel_bar.modulate.a - target_a) > 0.001:
		var next_a: float = move_toward(_fuel_bar.modulate.a, target_a, delta * 3.8)
		_fuel_bar.modulate.a = next_a
		var should_vis: bool = next_a > 0.005
		if _fuel_bar.visible != should_vis:
			_fuel_bar.visible = should_vis
	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
		_crosshair_dirty = true
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer < 0.4:
			_toast_label.modulate.a = clampf(_toast_timer / 0.4, 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast_label.visible = false
	var heat: float = _hero_ref.repeater_heat if _hero_ref != null and not _hero_ref.repeater.is_empty() else 0.0
	if heat != _last_heat:
		_last_heat = heat
		_crosshair_dirty = true
	if _crosshair_dirty and _crosshair != null:
		_crosshair_dirty = false
		_crosshair.queue_redraw()
	_hud_tick_accum += delta
	if _hud_tick_accum >= HUD_POLL_INTERVAL:
		_hud_tick_accum = 0.0
		if _chip_overlay != null and _chip_overlay.visible:
			_chip_overlay.queue_redraw()
		if _radar != null and _radar.visible:
			_radar.queue_redraw()
		if _range_lbl != null and _range_lbl.visible and _hero_ref != null:
			var aim_p: Vector3 = _hero_ref.get_aim_point(120.0)
			var dist: float = _hero_ref.get_eye_position().distance_to(aim_p)
			var rtxt: String = "%.1f m" % dist
			if _range_lbl.text != rtxt:
				_range_lbl.text = rtxt
