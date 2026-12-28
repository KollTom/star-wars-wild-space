class_name FlightHUD
extends CanvasLayer

# /unslop Vintage Vector Starfighter HUD + 3D Spherical Holo-Radar SubViewport
# + Target Lock Diamond & Crimson Lead Pip + M Galaxy Holo-Map + Hyperspace Jump Tunnel.

signal jump_planet_requested(planet_id: String)
signal land_requested()

const COL_BG := Color(0.06, 0.058, 0.055, 0.72)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.16)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_CYAN := Color(0.28, 0.84, 1.0, 0.90)
const COL_RED := Color(0.96, 0.28, 0.22, 0.95)
const COL_SHD := Color(0.30, 0.72, 0.95, 0.95)

var _root: Control
var _vector_layer: Control
var _loc_lbl: Label
var _ship_lbl: Label
var _spd_lbl: Label
var _hdg_lbl: Label
var _power_lbl: Label
var _torp_lbl: Label
var _hull_bar: ProgressBar
var _shd_bar: ProgressBar
var _bst_bar: ProgressBar
var _map_backdrop: ColorRect
var _map_close_btn: Button
var _hyperspace_rect: ColorRect
var _hyperspace_mat: ShaderMaterial

# 3D Spherical Holo-Radar SubViewport
var _radar_vp: SubViewport
var _radar_blips_root: Node3D
var _ship_ref: SixDofShip
var _telemetry: Dictionary = {}
var _map_open: bool = false
var _toast_lbl: Label
var _toast_timer: float = 0.0


func _ready() -> void:
	layer = 6
	_build_ui()
	GameEvents.toast_message.connect(_show_toast)


func bind_ship(ship: SixDofShip) -> void:
	_ship_ref = ship
	if ship != null and not ship.flight_telemetry.is_connected(_on_telemetry):
		ship.flight_telemetry.connect(_on_telemetry)


func set_planet_label(planet_name: String) -> void:
	if _loc_lbl != null:
		_loc_lbl.text = "%s · Orbit" % planet_name


func play_hyperspace_effect(duration: float = 2.2) -> void:
	if _hyperspace_mat == null:
		return
	AudioDirector.play_sfx("hyperspace_jump", -1.5, 0.0)
	_hyperspace_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_hyperspace_mat, "shader_parameter/intensity", 1.0, 0.35).from(0.0)
	tw.tween_interval(maxf(0.4, duration - 0.7))
	tw.tween_property(_hyperspace_mat, "shader_parameter/intensity", 0.0, 0.35)
	tw.tween_callback(func() -> void: _hyperspace_rect.visible = false)


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 8, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.7
	sb.content_margin_bottom = pad * 0.7
	return sb


func _make_bar(col: Color, w: float, h: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(w, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.06, 0.65)
	bg.border_color = COL_HAIRLINE
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "FlightHUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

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

	# Expand spacer
	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(mid_sp)

	# BOTTOM ROW: Left flight data | Center 3D Spherical Holo-Radar | Right Hull/Shd/Power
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
	bot_l.add_child(_spd_lbl)

	_bst_bar = _make_bar(COL_ACCENT, 180.0, 5.0)
	_bst_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bot_l.add_child(_bst_bar)

	var hint_l := Label.new()
	hint_l.text = "W/S Thr · Q/E Roll · V Cam · X S-Foils · M Map · L Land"
	hint_l.add_theme_font_size_override("font_size", 11)
	hint_l.add_theme_color_override("font_color", COL_MUTED)
	bot_l.add_child(hint_l)

	# CENTER: 3D Spherical Holographic Radar Orb (SubViewport)
	var radar_holder := PanelContainer.new()
	radar_holder.name = "SphericalRadarPanel"
	radar_holder.custom_minimum_size = Vector2(124, 124)
	radar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_holder.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.08, 0.68), Color(0.28, 0.84, 1.0, 0.35), 62, 4))
	bot.add_child(radar_holder)

	var rpc := SubViewportContainer.new()
	rpc.custom_minimum_size = Vector2(114, 114)
	rpc.stretch = true
	rpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_holder.add_child(rpc)

	_radar_vp = SubViewport.new()
	_radar_vp.size = Vector2i(114, 114)
	_radar_vp.own_world_3d = true
	_radar_vp.transparent_bg = true
	_radar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	rpc.add_child(_radar_vp)

	_build_radar_world()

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
	bot_r.add_child(_power_lbl)

	_torp_lbl = Label.new()
	_torp_lbl.text = "TORP: 6"
	_torp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_torp_lbl.add_theme_font_size_override("font_size", 11)
	_torp_lbl.add_theme_color_override("font_color", COL_MUTED)
	bot_r.add_child(_torp_lbl)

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

	_build_galaxy_map()


func _build_radar_world() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.45, 2.35)
	cam.fov = 44.0
	cam.current = true
	_radar_vp.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.24, 0.80, 1.0, 0.55)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for rot_deg in [Vector3.ZERO, Vector3(90, 0, 0), Vector3(0, 0, 90)]:
		var torus := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.78
		tm.outer_radius = 0.81
		tm.rings = 24
		tm.ring_segments = 6
		tm.material = ring_mat
		torus.mesh = tm
		torus.rotation_degrees = rot_deg
		_radar_vp.add_child(torus)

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


func _build_galaxy_map() -> void:
	_map_backdrop = ColorRect.new()
	_map_backdrop.name = "GalaxyMapModal"
	_map_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_backdrop.color = Color(0.03, 0.04, 0.06, 0.78)
	_map_backdrop.visible = false
	_root.add_child(_map_backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_backdrop.add_child(cc)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.07, 0.08, 0.10, 0.96), Color(0.28, 0.84, 1.0, 0.35), 10, 18))
	cc.add_child(panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	panel.add_child(mv)

	var title := Label.new()
	title.text = "Wild Space Astrogation Map"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", COL_CYAN)
	mv.add_child(title)

	for pinfo in [
		["kessara", "Kessara — Mos Vespera", "Twin-sun canyon spaceport · Moderate trade"],
		["ignis", "Ignis Prime — Volcanic Foundry", "Obsidian magma rings · Beskar mining orbit"],
		["virelia", "Virelia — Kyber Moon", "Mist-shrouded Force temple · Rare crystals"],
	]:
		var btn := Button.new()
		btn.text = "%s  (%s)" % [pinfo[1], pinfo[2]]
		btn.custom_minimum_size = Vector2(0, 38)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var pid: String = pinfo[0]
		btn.pressed.connect(func() -> void:
			_set_map_open(false)
			jump_planet_requested.emit(pid))
		mv.add_child(btn)

	var land_btn := Button.new()
	land_btn.text = "Land at Mos Vespera Spaceport"
	land_btn.custom_minimum_size = Vector2(0, 36)
	land_btn.pressed.connect(func() -> void:
		_set_map_open(false)
		land_requested.emit())
	mv.add_child(land_btn)

	_map_close_btn = Button.new()
	_map_close_btn.text = "Close [M]"
	_map_close_btn.pressed.connect(func() -> void: _set_map_open(false))
	mv.add_child(_map_close_btn)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("galaxy_map"):
		_set_map_open(not _map_open)
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_L:
		land_requested.emit()
	elif _map_open and event.is_action_pressed("pause_menu"):
		_set_map_open(false)


func _set_map_open(open: bool) -> void:
	_map_open = open
	if _map_backdrop != null:
		_map_backdrop.visible = open
	if _ship_ref != null:
		_ship_ref.controls_locked = open
	if open and _map_close_btn != null:
		_map_close_btn.grab_focus()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _on_telemetry(data: Dictionary) -> void:
	_telemetry = data
	_ship_lbl.text = str(data.get("ship_name", "Starfighter"))
	_hdg_lbl.text = "HDG %03d°" % int(round(float(data.get("heading_deg", 0.0))))
	_spd_lbl.text = "SPD %.0f · THR %d%% · ALT %.0fm" % [
		float(data.get("speed", 0.0)),
		int(round(float(data.get("throttle", 0.0)) * 100.0)),
		float(data.get("altitude", 0.0)),
	]
	_bst_bar.value = float(data.get("boost", 100.0))
	_hull_bar.max_value = float(data.get("max_hull", 100.0))
	_hull_bar.value = float(data.get("hull", 100.0))
	_shd_bar.max_value = float(data.get("max_shields", 100.0))
	_shd_bar.value = float(data.get("shields", 100.0))
	_power_lbl.text = "PWR: %s · F1 WEP F2 ENG F3 SHD F4 BAL" % str(data.get("power_mode", "BAL"))
	_torp_lbl.text = "TORP: %d" % int(data.get("torpedoes", 0))


func _draw_vectors() -> void:
	var sz: Vector2 = _vector_layer.size
	var ctr: Vector2 = sz * 0.5
	var c_vec := Color(0.93, 0.90, 0.85, 0.55)
	# Center boresight reticle
	_vector_layer.draw_arc(ctr, 10.0, 0.0, TAU, 20, c_vec, 1.3)
	_vector_layer.draw_line(ctr + Vector2(-22, 0), ctr + Vector2(-12, 0), c_vec, 1.4)
	_vector_layer.draw_line(ctr + Vector2(12, 0), ctr + Vector2(22, 0), c_vec, 1.4)

	# Vintage Pitch Ladder lines
	var pitch_deg: float = float(_telemetry.get("pitch_deg", 0.0))
	for step_deg in [-20, -10, 0, 10, 20]:
		var dy: float = (pitch_deg - float(step_deg)) * 3.2
		if absf(dy) > 110.0:
			continue
		var w: float = 48.0 if step_deg == 0 else 28.0
		_vector_layer.draw_line(ctr + Vector2(-w - 28, dy), ctr + Vector2(-28, dy), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.35), 1.2)
		_vector_layer.draw_line(ctr + Vector2(28, dy), ctr + Vector2(w + 28, dy), Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.35), 1.2)

	# Target Lock Diamond + Crimson Lead-Prediction Pip
	var cam: Camera3D = get_viewport().get_camera_3d()
	if bool(_telemetry.get("has_target", false)) and cam != null:
		var tgt: Node3D = _telemetry.get("target_node", null)
		if tgt != null and is_instance_valid(tgt) and not cam.is_position_behind(tgt.global_position):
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


func _update_3d_radar() -> void:
	if _radar_blips_root == null or _ship_ref == null:
		return
	for c in _radar_blips_root.get_children():
		c.queue_free()

	var inv_b: Basis = _ship_ref.global_basis.inverse()
	var s_pos: Vector3 = _ship_ref.global_position
	var max_r: float = 280.0
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = COL_RED
	var sp_mesh := SphereMesh.new()
	sp_mesh.radius = 0.055
	sp_mesh.height = 0.11
	sp_mesh.material = bmat

	for node in get_tree().get_nodes_in_group("enemy_starfighters"):
		var e := node as Node3D
		if e == null or not e.visible:
			continue
		var rel: Vector3 = inv_b * (e.global_position - s_pos)
		var p: Vector3 = rel / max_r * 0.72
		if p.length() > 0.72:
			p = p.normalized() * 0.72
		var blip := MeshInstance3D.new()
		blip.mesh = sp_mesh
		blip.position = p
		_radar_blips_root.add_child(blip)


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
	_vector_layer.queue_redraw()
	_update_3d_radar()
