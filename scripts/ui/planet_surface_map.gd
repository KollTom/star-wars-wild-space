class_name PlanetSurfaceMap
extends Control

# Zoomable & pannable hand-drawn cartographer's planet surface map (Nano Banana art for Kessara!).
# Aligned 1-to-1 with KessaraTerrainBuilder.REGIONS & WRAP_HALF (720m -> 1440m circumference).
# Scroll wheel zooms toward cursor (0.85x..4.0x), LMB drags to pan, RMB places/clears Waypoint Pin.

signal closed()
signal switch_to_galaxy_requested()

const COL_BG := Color(0.032, 0.028, 0.024, 0.94)
const COL_PANEL := Color(0.088, 0.078, 0.066, 0.98)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.72, 0.66, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_CYAN := Color(0.28, 0.86, 1.0, 0.96)
const COL_SEPIA := Color(0.22, 0.14, 0.08, 0.95)

const MIN_ZOOM: float = 0.85
const MAX_ZOOM: float = 4.0

var planet_id: String = "kessara"
var zoom: float = 1.0
var pan_offset := Vector2.ZERO
var waypoint_active: bool = false
var waypoint_world := Vector2.ZERO

var _map_tex: Texture2D
var _canvas: Control
var _coord_lbl: Label
var _zoom_lbl: Label
var _hover_lbl: Label
var _galaxy_btn: Button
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
	_map_tex = load("res://assets/textures/maps/kessara_surface_map.png") as Texture2D
	_build_ui()


func set_markers(player_pos: Vector3, player_yaw: float, ship_pos: Vector3, has_ship: bool, speeder_pos: Vector3, has_speeder: bool, cur_planet: String = "kessara") -> void:
	_player_pos = player_pos
	_player_yaw = player_yaw
	_ship_pos = ship_pos
	_has_ship = has_ship
	_speeder_pos = speeder_pos
	_has_speeder = has_speeder
	planet_id = cur_planet
	if _coord_lbl != null:
		var wp_txt: String = ""
		if waypoint_active:
			var dist: float = Vector2(player_pos.x, player_pos.z).distance_to(waypoint_world)
			wp_txt = "  ·  Pin: %.0fm" % dist
		_coord_lbl.text = "%s  ·  X %.0f  Z %.0f%s" % [planet_id.capitalize(), wrapf(player_pos.x, -720.0, 720.0), wrapf(player_pos.z, -720.0, 720.0), wp_txt]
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


func _make_style(bg: Color, border: Color, rad: int = 6, pad_x: int = 10, pad_y: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_ui() -> void:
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

	var close_btn := Button.new()
	close_btn.text = "Close [M]"
	close_btn.pressed.connect(func() -> void: closed.emit())
	trow.add_child(close_btn)

	# Clipped Interactive Map Canvas
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.11, 0.08, 1.0), Color(0.88, 0.61, 0.24, 0.34), 8, 4, 4))
	outer.add_child(frame)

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
	_hover_lbl.text = "Scroll to zoom · Drag to pan · Right-click to drop waypoint pin · Planet wraps seamlessly past ±720m"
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
				if waypoint_active and wp.distance_to(waypoint_world) < 42.0:
					waypoint_active = false
					_hover_lbl.text = "Waypoint cleared"
				else:
					waypoint_active = true
					waypoint_world = wp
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
			if planet_id == "kessara":
				for rid in KessaraTerrainBuilder.REGIONS.keys():
					var r: Dictionary = KessaraTerrainBuilder.REGIONS[rid]
					var rp: Vector2 = mr.position + world_to_uv(r["pos"].x, r["pos"].y) * mr.size
					if mm.position.distance_to(rp) < 22.0:
						found = str(rid)
						_hover_lbl.text = "%s — %s" % [str(r["name"]), str(r["desc"])]
						break
			if found != _hovered_region:
				_hovered_region = found
				if found == "":
					_hover_lbl.text = "Scroll to zoom · Drag to pan · Right-click to drop waypoint pin · Planet wraps seamlessly past ±720m"
				_canvas.queue_redraw()


func _draw_map() -> void:
	var mr: Rect2 = _map_rect()
	var font: Font = ThemeDB.fallback_font

	if planet_id == "kessara" and _map_tex != null:
		_canvas.draw_texture_rect(_map_tex, mr, false)
	else:
		# Clean stylized parchment contour fallback for Ignis Prime / Virelia
		var base_col := Color(0.28, 0.16, 0.14) if planet_id == "ignis" else Color(0.20, 0.34, 0.28)
		_canvas.draw_rect(mr, base_col)
		var ring_col := Color(0.95, 0.42, 0.18, 0.30) if planet_id == "ignis" else Color(0.38, 0.88, 0.78, 0.30)
		for i in 5:
			_canvas.draw_arc(mr.get_center(), mr.size.x * 0.08 * float(i + 1), 0.0, TAU, 48, ring_col, 1.4)

	# Subtle cartographic border around map square
	_canvas.draw_rect(mr, Color(0.28, 0.18, 0.10, 0.85), false, 2.5)

	# Kessara landmark pins
	if planet_id == "kessara":
		for rid in KessaraTerrainBuilder.REGIONS.keys():
			var r: Dictionary = KessaraTerrainBuilder.REGIONS[rid]
			var sp: Vector2 = mr.position + world_to_uv(r["pos"].x, r["pos"].y) * mr.size
			var is_hov: bool = (str(rid) == _hovered_region)
			var pin_col: Color = COL_ACCENT if str(rid) == "mos_vespera" else (COL_CYAN if str(rid) == "shrine_north" or str(rid) == "dune_oasis" else Color(0.76, 0.24, 0.18))
			_canvas.draw_circle(sp, 7.5 if is_hov else 5.5, COL_SEPIA)
			_canvas.draw_circle(sp, 5.2 if is_hov else 3.6, pin_col)
			if font != null and (zoom >= 1.15 or is_hov or str(rid) == "mos_vespera"):
				var nm: String = str(r["name"])
				var tsize: Vector2 = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				var lpos: Vector2 = sp + Vector2(10, 4)
				_canvas.draw_rect(Rect2(lpos + Vector2(-4, -11), tsize + Vector2(8, 15)), Color(0.95, 0.89, 0.76, 0.84 if not is_hov else 0.96))
				_canvas.draw_rect(Rect2(lpos + Vector2(-4, -11), tsize + Vector2(8, 15)), Color(0.28, 0.18, 0.10, 0.55), false, 1.0)
				_canvas.draw_string(font, lpos, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_SEPIA)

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

	# Custom Waypoint Pin
	if waypoint_active:
		var wpp: Vector2 = mr.position + world_to_uv(waypoint_world.x, waypoint_world.y) * mr.size
		_canvas.draw_polyline(PackedVector2Array([
			wpp + Vector2(0, -9), wpp + Vector2(7, 0), wpp + Vector2(0, 9), wpp + Vector2(-7, 0), wpp + Vector2(0, -9)
		]), Color(0.98, 0.28, 0.18), 2.2)

	# Player live facing arrow (Beskar amber!)
	var pp: Vector2 = mr.position + world_to_uv(_player_pos.x, _player_pos.z) * mr.size
	var fwd2 := Vector2(-sin(_player_yaw), -cos(_player_yaw)).normalized()
	var rgt2 := Vector2(-fwd2.y, fwd2.x)
	var tri := PackedVector2Array([pp + fwd2 * 10.0, pp - fwd2 * 6.0 + rgt2 * 6.5, pp - fwd2 * 3.0, pp - fwd2 * 6.0 - rgt2 * 6.5])
	_canvas.draw_colored_polygon(tri, COL_SEPIA)
	var tri_in := PackedVector2Array([pp + fwd2 * 7.5, pp - fwd2 * 4.5 + rgt2 * 4.8, pp - fwd2 * 2.0, pp - fwd2 * 4.5 - rgt2 * 4.8])
	_canvas.draw_colored_polygon(tri_in, COL_ACCENT)
