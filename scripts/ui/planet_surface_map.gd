class_name PlanetSurfaceMap
extends Control

# Zoomable & pannable hand-drawn cartographer's planet surface map (Nano Banana art for Kessara!).
# Aligned 1-to-1 with KessaraTerrainBuilder.REGIONS & WRAP_HALF (720m -> 1440m circumference).
# Scroll wheel zooms toward cursor (0.85x..4.0x), LMB drags to pan, RMB places/clears Waypoint Pin.

signal closed()
signal switch_to_galaxy_requested()
signal waypoint_changed(active: bool, planet_id: String, world_xz: Vector2)

const COL_BG := Color(0.032, 0.044, 0.068, 0.94)
const COL_PANEL := FrontierTheme.COL_SURFACE
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_CYAN := Color(0.32, 0.78, 0.96, 0.96)
const COL_SEPIA := Color(0.22, 0.14, 0.08, 0.95)

const HINT_TEXT: String = "Scroll to zoom · Drag to pan · Right-click to drop waypoint pin"

const MIN_ZOOM: float = 0.85
const MAX_ZOOM: float = 4.0

var planet_id: String = "kessara"
var zoom: float = 1.0
var pan_offset := Vector2.ZERO
var waypoint_active: bool = false
var waypoint_planet: String = ""
var waypoint_world := Vector2.ZERO
var _teammates: Array = []
var _mission_markers: Array = []

var _map_tex: Texture2D
var _map_textures: Dictionary = {}
var _canvas: Control
var _coord_lbl: Label
var _zoom_lbl: Label
var _hover_lbl: Label
var _galaxy_btn: Button
var _mission_box: VBoxContainer
var _dragging: bool = false
var _last_drag_pos := Vector2.ZERO
var _hovered_region: String = ""

var _player_pos := Vector3.ZERO
var _player_yaw: float = 0.0
var _ship_pos := Vector3(26.8, 0.0, 10.6)
var _speeder_pos := Vector3(-6.0, 0.0, 16.4)
var _has_ship: bool = true
var _has_speeder: bool = true


func _ready() -> void:
	name = "PlanetSurfaceMap"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_textures = {
		"kessara": load("res://assets/textures/maps/kessara_surface_map.png") as Texture2D,
		"ignis": load("res://assets/textures/maps/ignis_surface_map.png") as Texture2D if ResourceLoader.exists("res://assets/textures/maps/ignis_surface_map.png") else null,
		"virelia": load("res://assets/textures/maps/virelia_surface_map.png") as Texture2D if ResourceLoader.exists("res://assets/textures/maps/virelia_surface_map.png") else null,
	}
	_map_tex = _map_textures.get("kessara", null) as Texture2D
	_build_ui()


func _get_planet_regions() -> Dictionary:
	if planet_id == "ignis":
		return IgnisTerrainBuilder.REGIONS
	elif planet_id == "virelia":
		return VireliaTerrainBuilder.REGIONS
	return KessaraTerrainBuilder.REGIONS


func reload_map_textures() -> void:
	for pid in ["kessara", "ignis", "virelia"]:
		var path: String = "res://assets/textures/maps/%s_surface_map.png" % pid
		if ResourceLoader.exists(path):
			_map_textures[pid] = load(path) as Texture2D
	_map_tex = _map_textures.get(planet_id, null) as Texture2D


func set_markers(player_pos: Vector3, player_yaw: float, ship_pos: Vector3, has_ship: bool, speeder_pos: Vector3, has_speeder: bool, cur_planet: String = "kessara", teammates: Array = []) -> void:
	_player_pos = player_pos
	_player_yaw = player_yaw
	_ship_pos = ship_pos
	_has_ship = has_ship
	_speeder_pos = speeder_pos
	_has_speeder = has_speeder
	planet_id = cur_planet
	_teammates = teammates
	if _coord_lbl != null:
		var wp_txt: String = ""
		if waypoint_active and waypoint_planet == planet_id:
			var dist: float = Vector2(player_pos.x, player_pos.z).distance_to(waypoint_world)
			wp_txt = "  ·  Pin: %.0fm" % dist
		_coord_lbl.text = "%s  ·  X %.0f  Z %.0f%s" % [planet_id.capitalize(), wrapf(player_pos.x, -720.0, 720.0), wrapf(player_pos.z, -720.0, 720.0), wp_txt]
	if _canvas != null:
		_canvas.queue_redraw()


func set_mission_markers(markers: Array) -> void:
	_mission_markers = markers.duplicate(true)
	if _canvas != null:
		_canvas.queue_redraw()


func show_hint(text: String) -> void:
	_hover_lbl.text = text


func _build_mission_panel() -> PanelContainer:
	# Read-only progress list: rewards are only claimed at a Mission Table
	var panel := PanelContainer.new()
	panel.name = "MissionProgressPanel"
	panel.custom_minimum_size = Vector2(270, 0)
	panel.add_theme_stylebox_override("panel", _make_style(COL_PANEL, Color(0.88, 0.61, 0.24, 0.28), 8, 12, 10))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	_mission_box = VBoxContainer.new()
	_mission_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_mission_box)
	GameEvents.missions_updated.connect(func(active: Array, _completed: Variant) -> void: set_missions(active))
	set_missions([])
	return panel


func set_missions(missions: Array) -> void:
	for ch in _mission_box.get_children():
		_mission_box.remove_child(ch)
		ch.queue_free()
	if missions.is_empty():
		_add_mission_line("No mission in progress", 14, COL_ACCENT)
		_add_mission_line("Pick one up at a Mission Table.", 12, COL_MUTED)
		return
	for m_var in missions:
		var m: Dictionary = m_var
		_add_mission_line(str(m.get("title", "Mission")), 15, COL_ACCENT)
		for s_var in (m.get("steps", []) as Array):
			var s: Dictionary = s_var
			var tgt: int = maxi(1, int(s.get("target", 1)))
			var prog: int = mini(int(s.get("progress", 0)), tgt)
			var done: bool = prog >= tgt
			_add_mission_line("%s %s (%d/%d)" % ["[x]" if done else "[  ]", str(s.get("label", "Objective")), prog, tgt], 12, FrontierTheme.COL_OK if done else COL_INK)
		if bool(m.get("ready_to_claim", false)):
			_add_mission_line("All done. Return to a Mission Table for your reward.", 11, COL_MUTED)


func _add_mission_line(text: String, font_size: int, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	_mission_box.add_child(lbl)


func clear_waypoint() -> void:
	if not waypoint_active:
		return
	waypoint_active = false
	waypoint_planet = ""
	waypoint_changed.emit(false, planet_id, Vector2.ZERO)
	if _hover_lbl != null:
		_hover_lbl.text = "Waypoint cleared"
	if _canvas != null:
		_canvas.queue_redraw()


func world_to_uv(wx: float, wz: float) -> Vector2:
	var xw: float = wrapf(wx, -KessaraTerrainBuilder.WRAP_HALF, KessaraTerrainBuilder.WRAP_HALF)
	var zw: float = wrapf(wz, -KessaraTerrainBuilder.WRAP_HALF, KessaraTerrainBuilder.WRAP_HALF)
	return Vector2(
		(xw + KessaraTerrainBuilder.WRAP_HALF) / KessaraTerrainBuilder.WORLD_SIZE,
		(zw + KessaraTerrainBuilder.WRAP_HALF) / KessaraTerrainBuilder.WORLD_SIZE
	)


func uv_to_world(uv: Vector2) -> Vector2:
	return Vector2(
		uv.x * KessaraTerrainBuilder.WORLD_SIZE - KessaraTerrainBuilder.WRAP_HALF,
		uv.y * KessaraTerrainBuilder.WORLD_SIZE - KessaraTerrainBuilder.WRAP_HALF
	)


func _make_style(bg: Color, border: Color, rad: int = 6, pad_x: int = 10, pad_y: int = 6) -> StyleBoxTexture:
	var _unused_r: int = rad
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.4, pad_x, pad_y, bg)


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COL_BG
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)

	# Top Bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _make_style(COL_PANEL, Color(0.88, 0.61, 0.24, 0.28), 8, 12, 6))
	outer.add_child(top)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	top.add_child(trow)

	var s_tab := Button.new()
	s_tab.text = "Surface Map"
	s_tab.add_theme_stylebox_override("normal", _make_style(COL_ACCENT, COL_ACCENT, 5, 10, 4))
	s_tab.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04))
	trow.add_child(s_tab)

	_galaxy_btn = Button.new()
	_galaxy_btn.text = "Galaxy Astrogation"
	_galaxy_btn.pressed.connect(func() -> void: switch_to_galaxy_requested.emit())
	trow.add_child(_galaxy_btn)

	_coord_lbl = Label.new()
	_coord_lbl.text = "Kessara  ·  X 0  Z 0"
	_coord_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coord_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coord_lbl.add_theme_font_size_override("font_size", 12)
	_coord_lbl.add_theme_color_override("font_color", COL_INK)
	trow.add_child(_coord_lbl)

	var z_out := Button.new()
	z_out.text = "−"
	z_out.custom_minimum_size = Vector2(30, 28)
	z_out.pressed.connect(func() -> void: _set_zoom(zoom * 0.8))
	trow.add_child(z_out)

	_zoom_lbl = Label.new()
	_zoom_lbl.text = "100%"
	_zoom_lbl.custom_minimum_size = Vector2(46, 0)
	_zoom_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_lbl.add_theme_font_size_override("font_size", 11)
	_zoom_lbl.add_theme_color_override("font_color", COL_ACCENT)
	trow.add_child(_zoom_lbl)

	var z_in := Button.new()
	z_in.text = "+"
	z_in.custom_minimum_size = Vector2(30, 28)
	z_in.pressed.connect(func() -> void: _set_zoom(zoom * 1.25))
	trow.add_child(z_in)

	var ctr_btn := Button.new()
	ctr_btn.text = "Center"
	ctr_btn.pressed.connect(func() -> void: center_on_player())
	trow.add_child(ctr_btn)

	var clr_btn := Button.new()
	clr_btn.text = "Clear Pin"
	clr_btn.pressed.connect(func() -> void: clear_waypoint())
	trow.add_child(clr_btn)

	var close_btn := Button.new()
	close_btn.text = "Close [M]"
	close_btn.pressed.connect(func() -> void: closed.emit())
	trow.add_child(close_btn)

	# Clipped Interactive Map Canvas
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.11, 0.08, 1.0), Color(0.88, 0.61, 0.24, 0.34), 8, 4, 4))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	outer.add_child(body)
	body.add_child(_build_mission_panel())
	body.add_child(frame)

	_canvas = Control.new()
	_canvas.name = "SurfaceMapCanvas"
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_canvas_input)
	frame.add_child(_canvas)

	# Bottom Info Strip
	_hover_lbl = Label.new()
	_hover_lbl.text = HINT_TEXT
	_hover_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_lbl.add_theme_font_size_override("font_size", 11)
	_hover_lbl.add_theme_color_override("font_color", COL_MUTED)
	outer.add_child(_hover_lbl)


func _set_zoom(next_z: float) -> void:
	zoom = clampf(next_z, MIN_ZOOM, MAX_ZOOM)
	if _zoom_lbl != null:
		_zoom_lbl.text = "%d%%" % int(round(zoom * 100.0))
	if _canvas != null:
		_canvas.queue_redraw()


func center_on_player() -> void:
	if _canvas == null:
		return
	var base_sz: float = minf(_canvas.size.x, _canvas.size.y) * zoom
	var puv: Vector2 = world_to_uv(_player_pos.x, _player_pos.z)
	pan_offset = (Vector2(0.5, 0.5) - puv) * base_sz
	_canvas.queue_redraw()


func _map_rect() -> Rect2:
	var sz: Vector2 = _canvas.size
	var side: float = minf(sz.x, sz.y) * 0.96 * zoom
	var top_left: Vector2 = (sz - Vector2(side, side)) * 0.5 + pan_offset
	return Rect2(top_left, Vector2(side, side))


func _on_canvas_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			var old_z: float = zoom
			_set_zoom(zoom * 1.16)
			var factor: float = zoom / maxf(0.01, old_z)
			pan_offset = mb.position - (mb.position - pan_offset) * factor + (_canvas.size * 0.5) * (factor - 1.0)
			_canvas.queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_set_zoom(zoom * 0.86)
			if zoom <= 1.01:
				pan_offset = pan_offset.lerp(Vector2.ZERO, 0.45)
			_canvas.queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_last_drag_pos = mb.position
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			var mr: Rect2 = _map_rect()
			if mr.has_point(mb.position):
				var uv: Vector2 = (mb.position - mr.position) / mr.size
				var wp: Vector2 = uv_to_world(uv)
				if waypoint_active and waypoint_planet == planet_id and wp.distance_to(waypoint_world) < 42.0:
					clear_waypoint()
				else:
					waypoint_active = true
					waypoint_planet = planet_id
					waypoint_world = wp
					waypoint_changed.emit(true, planet_id, wp)
					_hover_lbl.text = "Waypoint pinned at X %.0f, Z %.0f (right-click again to clear)" % [wp.x, wp.y]
				_canvas.queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			pan_offset += mm.position - _last_drag_pos
			_last_drag_pos = mm.position
			_canvas.queue_redraw()
		else:
			var mr: Rect2 = _map_rect()
			var found: String = ""
			var regs: Dictionary = _get_planet_regions()
			for m_var in _mission_markers:
				if not (m_var is Dictionary):
					continue
				var md: Dictionary = m_var
				if str(md.get("planet", planet_id)).to_lower() != planet_id:
					continue
				var mp_v: Vector2 = md.get("pos", Vector2.ZERO)
				var mp: Vector2 = mr.position + world_to_uv(mp_v.x, mp_v.y) * mr.size
				if mm.position.distance_to(mp) < 22.0:
					found = "mission:" + str(md.get("label", ""))
					_hover_lbl.text = "Mission: %s — %s" % [str(md.get("label", "Objective")), str(md.get("desc", ""))]
					break
			if found == "":
				for rid in regs.keys():
					var r: Dictionary = regs[rid]
					var rp: Vector2 = mr.position + world_to_uv(r["pos"].x, r["pos"].y) * mr.size
					if mm.position.distance_to(rp) < 22.0:
						found = str(rid)
						_hover_lbl.text = "%s — %s" % [str(r["name"]), str(r["desc"])]
						break
			if found != _hovered_region:
				_hovered_region = found
				if found == "":
					_hover_lbl.text = HINT_TEXT
				_canvas.queue_redraw()


func _draw_map() -> void:
	var mr: Rect2 = _map_rect()
	var font: Font = ThemeDB.fallback_font

	var active_tex: Texture2D = _map_textures.get(planet_id, null) as Texture2D
	if active_tex != null:
		_canvas.draw_texture_rect(active_tex, mr, false)
	else:
		# Clean stylized parchment contour fallback if a map texture has not been imported yet
		var base_col := Color(0.28, 0.16, 0.14) if planet_id == "ignis" else Color(0.20, 0.34, 0.28)
		_canvas.draw_rect(mr, base_col)
		var ring_col := Color(0.95, 0.42, 0.18, 0.30) if planet_id == "ignis" else Color(0.38, 0.88, 0.78, 0.30)
		for i in 5:
			_canvas.draw_arc(mr.get_center(), mr.size.x * 0.08 * float(i + 1), 0.0, TAU, 48, ring_col, 1.4)

	# Subtle cartographic border around map square
	_canvas.draw_rect(mr, Color(0.28, 0.18, 0.10, 0.85), false, 2.5)

	# All-planet landmark pins aligned 1-to-1 with REGIONS!
	var regs: Dictionary = _get_planet_regions()
	for rid in regs.keys():
		var r: Dictionary = regs[rid]
		var sp: Vector2 = mr.position + world_to_uv(r["pos"].x, r["pos"].y) * mr.size
		var is_hov: bool = (str(rid) == _hovered_region)
		var rkind: String = str(r.get("kind", ""))
		var pin_col: Color = COL_ACCENT if rkind == "city" else (Color(0.28, 0.92, 0.78) if rkind == "town" else (COL_CYAN if rkind in ["shrine", "oasis", "lagoon"] else Color(0.78, 0.26, 0.18)))
		_canvas.draw_circle(sp, 7.5 if is_hov else 5.5, COL_SEPIA)
		_canvas.draw_circle(sp, 5.2 if is_hov else 3.6, pin_col)
		if font != null and (zoom >= 1.12 or is_hov or rkind in ["city", "town"]):
			var nm: String = str(r["name"])
			var tsize: Vector2 = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var lpos: Vector2 = sp + Vector2(10, 4)
			var bsz := Vector2(tsize.x + 8.0, 16.0)
			_canvas.draw_rect(Rect2(lpos + Vector2(-4, -12), bsz), Color(0.95, 0.89, 0.76, 0.88 if not is_hov else 0.96))
			_canvas.draw_rect(Rect2(lpos + Vector2(-4, -12), bsz), Color(0.28, 0.18, 0.10, 0.55), false, 1.0)
			_canvas.draw_string(font, lpos, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_SEPIA)

	if planet_id == "kessara":
		# Capital Fleet Drydock pin (open desert field south-west of Mos Vespera)
		var cd_p: Vector2 = mr.position + world_to_uv(-190.0, 220.0) * mr.size
		_canvas.draw_rect(Rect2(cd_p - Vector2(6, 6), Vector2(12, 12)), Color(0.14, 0.22, 0.28, 0.94))
		_canvas.draw_rect(Rect2(cd_p - Vector2(6, 6), Vector2(12, 12)), COL_CYAN, false, 1.8)
		if font != null and zoom >= 0.95:
			_canvas.draw_string(font, cd_p + Vector2(10, 4), "Capital Drydock", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_CYAN)

	# Active Ship & Speeder icons
	if _has_ship:
		var spp: Vector2 = mr.position + world_to_uv(_ship_pos.x, _ship_pos.z) * mr.size
		_canvas.draw_colored_polygon(PackedVector2Array([spp + Vector2(0, -7), spp + Vector2(6, 5), spp + Vector2(-6, 5)]), COL_CYAN)
		if font != null:
			var slpos: Vector2 = spp + Vector2(-12, 18)
			_canvas.draw_rect(Rect2(slpos + Vector2(-3, -9), Vector2(28, 12)), Color(0.08, 0.14, 0.18, 0.82))
			_canvas.draw_string(font, slpos, "Ship", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_CYAN)
	if _has_speeder:
		var vpp: Vector2 = mr.position + world_to_uv(_speeder_pos.x, _speeder_pos.z) * mr.size
		_canvas.draw_circle(vpp, 4.0, Color(0.95, 0.72, 0.24))

	# Active Mission Objective & Collect Reward Markers (current planet only)
	for m_var in _mission_markers:
		if not (m_var is Dictionary):
			continue
		var md: Dictionary = m_var
		if str(md.get("planet", planet_id)).to_lower() != planet_id:
			continue
		var mp_v: Vector2 = md.get("pos", Vector2.ZERO)
		var m_kind: String = str(md.get("kind", "objective"))
		var m_col: Color = Color(0.24, 0.86, 0.48) if m_kind == "ready" else Color(0.32, 0.68, 1.0)
		var mp: Vector2 = mr.position + world_to_uv(mp_v.x, mp_v.y) * mr.size
		_canvas.draw_circle(mp, 13.0, Color(m_col.r, m_col.g, m_col.b, 0.26))
		_canvas.draw_colored_polygon(PackedVector2Array([
			mp + Vector2(0, -9), mp + Vector2(9, 0), mp + Vector2(0, 9), mp + Vector2(-9, 0)
		]), m_col)
		_canvas.draw_polyline(PackedVector2Array([
			mp + Vector2(0, -9), mp + Vector2(9, 0), mp + Vector2(0, 9), mp + Vector2(-9, 0), mp + Vector2(0, -9)
		]), Color.WHITE, 1.6)
		if font != null:
			var mlbl: String = str(md.get("label", "Objective"))
			var msz: Vector2 = font.get_string_size(mlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var mlp: Vector2 = mp + Vector2(12, 4)
			_canvas.draw_rect(Rect2(mlp + Vector2(-3, -10), Vector2(msz.x + 6, 14)), Color(0.06, 0.10, 0.16, 0.90))
			_canvas.draw_string(font, mlp, mlbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, m_col.lightened(0.25))

	# Custom temporary Waypoint Pin (only shown on the planet it was pinned on!)
	if waypoint_active and waypoint_planet == planet_id:
		var wpp: Vector2 = mr.position + world_to_uv(waypoint_world.x, waypoint_world.y) * mr.size
		_canvas.draw_circle(wpp, 11.0, Color(0.98, 0.28, 0.18, 0.22))
		_canvas.draw_polyline(PackedVector2Array([
			wpp + Vector2(0, -10), wpp + Vector2(8, 0), wpp + Vector2(0, 10), wpp + Vector2(-8, 0), wpp + Vector2(0, -10)
		]), Color(0.98, 0.34, 0.20), 2.4)
		if font != null:
			_canvas.draw_string(font, wpp + Vector2(12, 4), "Pin", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.45, 0.32))

	# Co-op Teammate markers (large, bright cyan-emerald chevron + white halo + name badge!)
	for tm in _teammates:
		if not (tm is Dictionary):
			continue
		var tpos: Vector3 = tm.get("pos", Vector3.ZERO)
		var tyaw: float = float(tm.get("yaw", 0.0))
		var tname: String = str(tm.get("name", "Ally"))
		var tp: Vector2 = mr.position + world_to_uv(tpos.x, tpos.z) * mr.size
		var tfwd := Vector2(-sin(tyaw), -cos(tyaw)).normalized()
		var trgt := Vector2(-tfwd.y, tfwd.x)
		_canvas.draw_circle(tp, 17.5, Color(0.18, 0.92, 0.80, 0.24))
		var t_halo := PackedVector2Array([tp + tfwd * 18.0, tp - tfwd * 11.0 + trgt * 11.5, tp - tfwd * 6.0, tp - tfwd * 11.0 - trgt * 11.5])
		_canvas.draw_colored_polygon(t_halo, Color.WHITE)
		var t_in := PackedVector2Array([tp + tfwd * 14.5, tp - tfwd * 8.5 + trgt * 8.8, tp - tfwd * 4.5, tp - tfwd * 8.5 - trgt * 8.8])
		_canvas.draw_colored_polygon(t_in, Color(0.16, 0.90, 0.78))
		if font != null:
			var tts: Vector2 = font.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			var tlp: Vector2 = tp + Vector2(-tts.x * 0.5, -24.0)
			_canvas.draw_rect(Rect2(tlp + Vector2(-4, -11), Vector2(tts.x + 8, 16)), Color(0.05, 0.14, 0.14, 0.92))
			_canvas.draw_string(font, tlp, tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 1.0, 0.92))

	# Player live facing arrow — MUCH larger & unmistakable with white halo + dark outline + Beskar amber!
	var pp: Vector2 = mr.position + world_to_uv(_player_pos.x, _player_pos.z) * mr.size
	var fwd2 := Vector2(-sin(_player_yaw), -cos(_player_yaw)).normalized()
	var rgt2 := Vector2(-fwd2.y, fwd2.x)
	_canvas.draw_circle(pp, 20.0, Color(0.95, 0.68, 0.24, 0.26))
	var tri_halo := PackedVector2Array([pp + fwd2 * 20.0, pp - fwd2 * 12.5 + rgt2 * 13.0, pp - fwd2 * 6.5, pp - fwd2 * 12.5 - rgt2 * 13.0])
	_canvas.draw_colored_polygon(tri_halo, Color.WHITE)
	var tri := PackedVector2Array([pp + fwd2 * 17.5, pp - fwd2 * 10.5 + rgt2 * 10.8, pp - fwd2 * 5.2, pp - fwd2 * 10.5 - rgt2 * 10.8])
	_canvas.draw_colored_polygon(tri, COL_SEPIA)
	var tri_in := PackedVector2Array([pp + fwd2 * 14.5, pp - fwd2 * 8.2 + rgt2 * 8.6, pp - fwd2 * 3.8, pp - fwd2 * 8.2 - rgt2 * 8.6])
	_canvas.draw_colored_polygon(tri_in, COL_ACCENT)
	if font != null:
		var ysz: Vector2 = font.get_string_size("You", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		var ylp: Vector2 = pp + Vector2(-ysz.x * 0.5, -26.0)
		_canvas.draw_rect(Rect2(ylp + Vector2(-4, -11), Vector2(ysz.x + 8, 16)), Color(0.08, 0.06, 0.04, 0.92))
		_canvas.draw_string(font, ylp, "You", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.80, 0.42))
