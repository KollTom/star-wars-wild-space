class_name GalaxyAstrogationMap
extends Control

# Stylized Original Trilogy / Clone Wars Galactic Astrogation Map modal.
# Matches reference: wild_space_astrogation_map_concept_1798469739829.jpg
# Left 65%: interactive polar star chart, a top view of the real sector. With a hyperdrive any spot on it can be a destination.
# Right 35%: Planetary Dossier with rotating 3D wireframe hologram SubViewport.

signal jump_requested(planet_id: String)
signal closed()

const COL_BACKDROP := Color(0.025, 0.036, 0.056, 0.90)
const COL_FRAME := FrontierTheme.COL_BG_DEEP
const COL_CHART_BG := Color(0.038, 0.055, 0.082, 1.0)
const COL_HAIRLINE := FrontierTheme.COL_BRASS_DIM
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS
const COL_CYAN := Color(0.32, 0.78, 0.96, 0.92)
const COL_LAVA := Color(0.96, 0.38, 0.16, 0.95)
const COL_EMERALD := FrontierTheme.COL_OK

const PLANET_DATA: Dictionary = {
	"kessara": {
		"name": "Kessara",
		"coords": "412.8  -78.4",
		"threat": "MODERATE",
		"terrain": "Arid desert",
		"affiliation": "Unaligned",
		"planet_class": "Terrestrial",
		"desc": "Twin-sun frontier canyon hub. Active spaceport at Mos Vespera with Cantina guild contracts and shipyard drydock.",
		"radius_px": 46.0,
		"holo_col": Color(0.92, 0.68, 0.32),
		"threat_col": Color(0.92, 0.66, 0.24),
	},
	"ignis": {
		"name": "Ignis Prime",
		"coords": "689.2  +14.1",
		"threat": "HIGH",
		"terrain": "Obsidian lava",
		"affiliation": "Imperial",
		"planet_class": "Volcanic",
		"desc": "Molten mining ring rich in raw Beskar ore. Heavy TIE patrols guard the orbital smelter lanes.",
		"radius_px": 42.0,
		"holo_col": Color(0.98, 0.42, 0.18),
		"threat_col": Color(0.94, 0.32, 0.24),
	},
	"virelia": {
		"name": "Virelia",
		"coords": "518.4  -204.7",
		"threat": "LOW",
		"terrain": "Misty kyber",
		"affiliation": "Wild Space",
		"planet_class": "Forest moon",
		"desc": "Fog-veiled sanctuary moon rumored to shelter ancient Force shrines and rare natural kyber outcrops.",
		"radius_px": 38.0,
		"holo_col": Color(0.32, 0.88, 0.74),
		"threat_col": Color(0.36, 0.86, 0.62),
	},
	"death_star": {
		"name": "DS-1 Battle Station",
		"kind": "megastructure",
		"coords": "114.0  +255.0",
		"threat": "EXTREME",
		"terrain": "Armored hull",
		"affiliation": "Imperial",
		"planet_class": "Megastructure",
		"desc": "Moon-sized Imperial battle station. It came out of hyperspace beside Virelia and turns its dish towards the moon. The way in is Docking Bay 327.",
		"radius_px": 30.0,
		"holo_col": Color(0.92, 0.34, 0.28),
		"threat_col": Color(0.98, 0.26, 0.22),
	},
}

const LANES: Array[Dictionary] = [
	{"from": "kessara", "to": "ignis",      "label": "KESSARA RUN",        "curve": Vector2(0.0, -0.14),   "color": Color(0.94, 0.68, 0.28), "dashed": false},
	{"from": "kessara", "to": "virelia",    "label": "OUTER RIM SPUR",     "curve": Vector2(-0.10, 0.12),  "color": Color(0.92, 0.66, 0.28), "dashed": false},
	{"from": "ignis",   "to": "virelia",    "label": "ROUTE SEC-04",       "curve": Vector2(0.11, 0.05),   "color": Color(0.34, 0.82, 0.96), "dashed": true},
	{"from": "virelia", "to": "death_star", "label": "", "curve": Vector2(0.0, 0.0),  "color": Color(0.94, 0.36, 0.28), "dashed": true},
]

var current_planet: String = "kessara"
var selected_planet: String = "kessara"
var hyperdrive: Hyperdrive  # when set, the map plots a course to any place instead of jumping at once
var _spot: Dictionary = {}  # a chosen place that is no planet or station: {name, pos in the sector, body}
var _hovered_planet: String = ""
var _anim_time: float = 0.0
var _stars: Array[Dictionary] = []

var _chart: Control
var _title_lbl: Label
var _coords_lbl: Label
var _threat_lbl: Label
var _terrain_lbl: Label
var _affil_lbl: Label
var _class_lbl: Label
var _desc_lbl: Label
var _engage_btn: Button
var _close_btn: Button

var _holo_vp: SubViewport
var _holo_pivot: Node3D
var _holo_mat: StandardMaterial3D
var _holo_moons: Node3D
var _holo_dish: MeshInstance3D


func _ready() -> void:
	name = "GalaxyAstrogationMap"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seed_stars()
	_build_ui()
	select_planet(selected_planet)


func _seed_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1980
	_stars.clear()
	for _i in 110:
		_stars.append({
			"uv": Vector2(rng.randf(), rng.randf()),
			"r": rng.randf_range(0.6, 1.8),
			"phase": rng.randf_range(0.0, TAU),
		})


func set_current_planet(planet_id: String) -> void:
	if PLANET_DATA.has(planet_id):
		current_planet = planet_id
	_refresh_dossier()


func select_planet(planet_id: String) -> void:
	if not PLANET_DATA.has(planet_id):
		return
	selected_planet = planet_id
	_spot = {}
	_refresh_dossier()
	if _chart != null:
		_chart.queue_redraw()


func _select_spot(to: Dictionary) -> void:
	if str(to["body"]) != "":
		select_planet(str(to["body"]))
		return
	_spot = to
	_refresh_dossier()


func _confirm() -> void:
	if hyperdrive != null:
		hyperdrive.set_course(Hyperdrive.body_course(selected_planet) if _spot.is_empty() else _spot)
		closed.emit()
	elif selected_planet != current_planet:
		jump_requested.emit(selected_planet)


func grab_initial_focus() -> void:
	_refresh_dossier()
	if _engage_btn != null and not _engage_btn.disabled:
		_engage_btn.grab_focus()
	elif _close_btn != null:
		_close_btn.grab_focus()


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 8, pad: int = 12) -> StyleBoxTexture:
	var _unused_r: int = radius
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.5, pad, pad, bg)


func _make_btn(label_text: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(0, 36)
	b.add_theme_font_size_override("font_size", 12)
	FrontierTheme.apply_button(b, primary, 12, 8)
	return b


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COL_BACKDROP
	add_child(bg)

	var margin := MarginContainer.new()
	margin.name = "MapMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var frame := PanelContainer.new()
	frame.name = "MapFrame"
	frame.add_theme_stylebox_override("panel", _make_style(COL_FRAME, Color(0.55, 0.65, 0.78, 0.28), 10, 14))
	margin.add_child(frame)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	frame.add_child(hbox)

	# LEFT 65%: Interactive Polar Astrogation Chart
	var chart_wrap := PanelContainer.new()
	chart_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_wrap.size_flags_stretch_ratio = 1.85
	chart_wrap.add_theme_stylebox_override("panel", _make_style(COL_CHART_BG, Color(0.32, 0.82, 0.96, 0.22), 8, 4))
	hbox.add_child(chart_wrap)

	_chart = Control.new()
	_chart.name = "PolarStarChart"
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.mouse_filter = Control.MOUSE_FILTER_STOP
	_chart.draw.connect(_draw_chart)
	_chart.gui_input.connect(_on_chart_input)
	chart_wrap.add_child(_chart)

	# RIGHT 35%: Planetary Dossier Panel
	var dossier := PanelContainer.new()
	dossier.name = "PlanetaryDossier"
	dossier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier.size_flags_stretch_ratio = 1.0
	dossier.custom_minimum_size = Vector2(300, 0)
	dossier.add_theme_stylebox_override("panel", _make_style(Color(0.055, 0.068, 0.086, 0.96), Color(0.32, 0.82, 0.96, 0.28), 8, 16))
	hbox.add_child(dossier)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	dossier.add_child(dv)

	var eyebrow := Label.new()
	eyebrow.text = "DESTINATION"
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", COL_CYAN)
	dv.add_child(eyebrow)

	_title_lbl = Label.new()
	_title_lbl.text = "KESSARA"
	_title_lbl.add_theme_font_size_override("font_size", 26)
	_title_lbl.add_theme_color_override("font_color", COL_INK)
	dv.add_child(_title_lbl)

	_coords_lbl = Label.new()
	_coords_lbl.add_theme_font_size_override("font_size", 11)
	_coords_lbl.add_theme_color_override("font_color", COL_MUTED)
	dv.add_child(_coords_lbl)

	_threat_lbl = Label.new()
	_threat_lbl.add_theme_font_size_override("font_size", 11)
	_threat_lbl.add_theme_color_override("font_color", COL_ACCENT)
	dv.add_child(_threat_lbl)

	var meta_grid := GridContainer.new()
	meta_grid.columns = 3
	meta_grid.add_theme_constant_override("h_separation", 8)
	dv.add_child(meta_grid)

	_terrain_lbl = _make_meta_cell(meta_grid, "TERRAIN")
	_affil_lbl = _make_meta_cell(meta_grid, "AFFILIATION")
	_class_lbl = _make_meta_cell(meta_grid, "CLASS")

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 11)
	_desc_lbl.add_theme_color_override("font_color", COL_MUTED)
	dv.add_child(_desc_lbl)

	# Rotating 3D Wireframe Hologram SubViewport
	var holo_box := PanelContainer.new()
	holo_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holo_box.custom_minimum_size = Vector2(0, 150)
	holo_box.add_theme_stylebox_override("panel", _make_style(Color(0.030, 0.042, 0.062, 0.90), Color(0.76, 0.84, 0.92, 0.12), 6, 4))
	dv.add_child(holo_box)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holo_box.add_child(vpc)

	_holo_vp = SubViewport.new()
	_holo_vp.size = Vector2i(260, 170)
	_holo_vp.own_world_3d = true
	_holo_vp.transparent_bg = true
	_holo_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vpc.add_child(_holo_vp)
	visibility_changed.connect(func() -> void:
		if _holo_vp != null:
			_holo_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED)
	_build_holo_orb()

	_engage_btn = _make_btn("ENGAGE HYPERDRIVE", true)
	_engage_btn.pressed.connect(_confirm)
	dv.add_child(_engage_btn)

	_close_btn = _make_btn("Close" if GameSettings.touch else "Close [M]")
	_close_btn.pressed.connect(func() -> void: closed.emit())
	dv.add_child(_close_btn)


func _make_meta_cell(parent: GridContainer, header: String) -> Label:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	var h := Label.new()
	h.text = header
	h.add_theme_font_size_override("font_size", 9)
	h.add_theme_color_override("font_color", Color(0.55, 0.62, 0.70))
	v.add_child(h)
	var val := Label.new()
	val.add_theme_font_size_override("font_size", 11)
	val.add_theme_color_override("font_color", COL_INK)
	v.add_child(val)
	return val


func _build_holo_orb() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.9, 3.1)
	cam.fov = 40.0
	cam.current = true
	_holo_vp.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)

	_holo_pivot = Node3D.new()
	_holo_vp.add_child(_holo_pivot)

	_holo_mat = StandardMaterial3D.new()
	_holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_holo_mat.albedo_color = COL_ACCENT
	_holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var sphere_mi := MeshInstance3D.new()
	sphere_mi.mesh = _build_wire_sphere(0.86, 12, 16)
	sphere_mi.material_override = _holo_mat
	_holo_pivot.add_child(sphere_mi)

	# Equatorial orbit ring
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = _build_wire_ring(1.22, 48)
	ring_mi.material_override = _holo_mat
	ring_mi.rotation_degrees = Vector3(14.0, 0.0, -10.0)
	_holo_pivot.add_child(ring_mi)

	_holo_moons = Node3D.new()
	_holo_pivot.add_child(_holo_moons)
	for m_pos in [Vector3(1.22, 0.14, 0.0), Vector3(-1.02, -0.10, 0.66)]:
		var m_mi := MeshInstance3D.new()
		m_mi.mesh = _build_wire_sphere(0.14, 6, 8)
		m_mi.material_override = _holo_mat
		m_mi.position = m_pos
		_holo_moons.add_child(m_mi)

	_holo_dish = MeshInstance3D.new()
	_holo_dish.mesh = _build_wire_ring(0.24, 24)
	_holo_dish.material_override = _holo_mat
	_holo_dish.position = Vector3(0.28, 0.36, 0.72)
	_holo_dish.rotation_degrees = Vector3(62.0, 22.0, 0.0)
	_holo_dish.visible = false
	_holo_pivot.add_child(_holo_dish)


func _build_wire_sphere(radius: float, lat_steps: int, lon_steps: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for i in range(1, lat_steps):
		var phi: float = PI * float(i) / float(lat_steps) - PI * 0.5
		var y: float = sin(phi) * radius
		var r: float = cos(phi) * radius
		for j in lon_steps:
			var a0: float = TAU * float(j) / float(lon_steps)
			var a1: float = TAU * float(j + 1) / float(lon_steps)
			st.add_vertex(Vector3(cos(a0) * r, y, sin(a0) * r))
			st.add_vertex(Vector3(cos(a1) * r, y, sin(a1) * r))
	for j in lon_steps:
		var theta: float = TAU * float(j) / float(lon_steps)
		var ct: float = cos(theta)
		var st_t: float = sin(theta)
		for i in lat_steps:
			var p0: float = PI * float(i) / float(lat_steps) - PI * 0.5
			var p1: float = PI * float(i + 1) / float(lat_steps) - PI * 0.5
			st.add_vertex(Vector3(ct * cos(p0) * radius, sin(p0) * radius, st_t * cos(p0) * radius))
			st.add_vertex(Vector3(ct * cos(p1) * radius, sin(p1) * radius, st_t * cos(p1) * radius))
	return st.commit()


func _build_wire_ring(radius: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for i in segs:
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		st.add_vertex(Vector3(cos(a0) * radius, 0.0, sin(a0) * radius))
		st.add_vertex(Vector3(cos(a1) * radius, 0.0, sin(a1) * radius))
	return st.commit()


func _refresh_dossier() -> void:
	if _title_lbl == null:
		return
	if not _spot.is_empty():
		_show_spot()
		return
	var d: Dictionary = PLANET_DATA[selected_planet]
	_title_lbl.text = str(d["name"]).to_upper()
	_coords_lbl.text = "COORDINATES:   %s" % str(d["coords"])
	_threat_lbl.text = "THREAT LEVEL:  %s" % str(d["threat"])
	_threat_lbl.add_theme_color_override("font_color", d["threat_col"])
	_terrain_lbl.text = str(d["terrain"])
	_affil_lbl.text = str(d["affiliation"])
	_class_lbl.text = str(d["planet_class"])
	_desc_lbl.text = str(d["desc"])

	if _holo_mat != null:
		var hc: Color = d["holo_col"]
		_holo_mat.albedo_color = Color(hc.r, hc.g, hc.b, 0.85)
	if _holo_moons != null:
		_holo_moons.visible = (selected_planet == "kessara")
	if _holo_dish != null:
		_holo_dish.visible = (selected_planet == "death_star")

	var is_here: bool = selected_planet == _here()
	_engage_btn.disabled = is_here
	_engage_btn.text = "CURRENT ORBIT" if is_here else ("SET COURSE" if hyperdrive != null else "»  ENGAGE HYPERDRIVE  «")


func _show_spot() -> void:
	var pos: Vector3 = _spot["pos"]
	var is_target: bool = bool(_spot.get("target", false))
	var km: float = pos.distance_to(hyperdrive.ship_sector_pos()) / 1000.0
	_title_lbl.text = str(_spot["name"]).to_upper()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coords_lbl.text = "COORDINATES:   %.1f  %+.1f" % [pos.x / 100.0, pos.z / 100.0]
	_threat_lbl.text = "DISTANCE:  %.1f km" % km
	_threat_lbl.add_theme_color_override("font_color", COL_CYAN)
	_terrain_lbl.text = "Open space"
	_affil_lbl.text = "Mission" if is_target else "None"
	_class_lbl.text = "Signal" if is_target else "Free point"
	_desc_lbl.text = "A mission target. The jump ends a short flight away from it." if is_target else "Empty space between the worlds. Patrols and freighters pass through here."
	_holo_mat.albedo_color = Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, 0.35)
	_holo_moons.visible = false
	_holo_dish.visible = false
	_engage_btn.disabled = km * 1000.0 < Hyperdrive.MIN_JUMP
	_engage_btn.text = "YOU ARE HERE" if _engage_btn.disabled else "SET COURSE"


func _here() -> String:
	return hyperdrive.body_here() if hyperdrive != null else current_planet


# Sector metres (top view) to chart pixels and back
func _sector_to_chart(pos: Vector3, sz: Vector2) -> Vector2:
	return Vector2(0.45 + pos.x / 60000.0, 0.46 + pos.z / 48000.0) * sz


func _chart_to_sector(px: Vector2, sz: Vector2) -> Vector3:
	return Vector3((px.x / sz.x - 0.45) * 60000.0, 0.0, (px.y / sz.y - 0.46) * 48000.0)


func _planet_screen_pos(planet_id: String, sz: Vector2) -> Vector2:
	return _sector_to_chart(UnifiedSpaceSector.SECTOR_BODIES[planet_id]["sector_pos"], sz)


func _on_chart_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = (event as InputEventMouseMotion).position
		var sz: Vector2 = _chart.size
		var hit: String = ""
		for pid in UnifiedSpaceSector.body_ids():
			var p: Vector2 = _planet_screen_pos(str(pid), sz)
			var r: float = float(PLANET_DATA[pid]["radius_px"]) + 18.0
			if mpos.distance_to(p) <= r:
				hit = str(pid)
				break
		if hit != _hovered_planet:
			_hovered_planet = hit
			_chart.queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_open_menu(mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var to: Dictionary = _place_at(mb.position)
			if not to.is_empty():
				_select_spot(to)


# The mission target, planet or free spot under the mouse, or {}
func _place_at(px: Vector2) -> Dictionary:
	var sz: Vector2 = _chart.size
	if hyperdrive != null:
		for m in hyperdrive.mission_points():
			if px.distance_to(_sector_to_chart(m["pos"], sz)) <= 14.0:
				return m
	for pid in UnifiedSpaceSector.body_ids():
		if px.distance_to(_planet_screen_pos(str(pid), sz)) <= float(PLANET_DATA[pid]["radius_px"]) + 18.0:
			return Hyperdrive.body_course(str(pid))
	return Hyperdrive.point_course(_chart_to_sector(px, sz)) if hyperdrive != null else {}


# Right-click menu: jump destination for a pilot in space, teleport in developer mode. Without either, nothing opens.
func _open_menu(px: Vector2) -> void:
	var to: Dictionary = _place_at(px)
	if to.is_empty():
		return
	var menu := PopupMenu.new()
	menu.name = "PlaceMenu"
	if hyperdrive != null and hyperdrive.course_block_reason(to) == "":
		menu.add_item("Set hyperspace destination: %s" % str(to["name"]), 0)
	if GameSettings.dev_mode and str(to["body"]) != "":
		menu.add_item("Teleport to %s" % str(to["name"]), 1)
	if menu.item_count == 0:
		menu.free()
		return
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 0:
			_select_spot(to)
			_confirm()
		else:
			closed.emit()
			jump_requested.emit(str(to["body"])))
	menu.popup_hide.connect(menu.queue_free, CONNECT_DEFERRED)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(_chart.get_screen_transform() * px), Vector2i.ZERO))


func _draw_chart() -> void:
	var sz: Vector2 = _chart.size
	var ctr: Vector2 = sz * 0.5
	var max_r: float = minf(sz.x, sz.y) * 0.44
	var font: Font = ThemeDB.fallback_font

	# Star dots with subtle twinkle
	for s in _stars:
		var uv: Vector2 = s["uv"]
		var tw: float = 0.45 + 0.45 * sin(_anim_time * 1.4 + float(s["phase"]))
		_chart.draw_circle(Vector2(uv.x * sz.x, uv.y * sz.y), float(s["r"]), Color(0.78, 0.88, 1.0, tw * 0.65))

	# Concentric polar rings & radial sector lines
	var grid_col := Color(0.45, 0.66, 0.82, 0.14)
	for frac in [0.25, 0.50, 0.75, 1.0]:
		_chart.draw_arc(ctr, max_r * frac, 0.0, TAU, 72, grid_col, 1.2 if frac == 1.0 else 1.0)
	for i in 12:
		var ang: float = TAU * float(i) / 12.0 - PI * 0.5
		_chart.draw_line(ctr, ctr + Vector2(cos(ang), sin(ang)) * max_r, grid_col, 1.0)

	# Outer compass ticks (0..350 every 10 deg, label every 30 deg)
	for deg in range(0, 360, 10):
		var ang: float = deg_to_rad(float(deg)) - PI * 0.5
		var dvec := Vector2(cos(ang), sin(ang))
		var major: bool = (deg % 30 == 0)
		var r_in: float = max_r - (9.0 if major else 4.0)
		_chart.draw_line(ctr + dvec * r_in, ctr + dvec * max_r, Color(0.64, 0.80, 0.94, 0.45 if major else 0.22), 1.2 if major else 1.0)
		if major and font != null:
			var lpos: Vector2 = ctr + dvec * (max_r + 14.0) + Vector2(-10, 4)
			_chart.draw_string(font, lpos, "%d" % deg, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.64, 0.74, 0.84, 0.72))

	# Curved Bezier Hyperspace Lanes
	for lane in LANES:
		if str(lane["to"]) == "death_star" and not UnifiedSpaceSector.station_here:
			continue
		var p0: Vector2 = _planet_screen_pos(str(lane["from"]), sz)
		var p2: Vector2 = _planet_screen_pos(str(lane["to"]), sz)
		var mid: Vector2 = (p0 + p2) * 0.5
		var ctrl: Vector2 = mid + (lane["curve"] as Vector2) * sz
		var base_col: Color = lane["color"]
		var is_active: bool = (str(lane["from"]) == selected_planet or str(lane["to"]) == selected_planet)
		var pts := PackedVector2Array()
		var segs: int = 28
		for i in range(segs + 1):
			var t: float = float(i) / float(segs)
			var omt: float = 1.0 - t
			pts.append(omt * omt * p0 + 2.0 * omt * t * ctrl + t * t * p2)
		if bool(lane["dashed"]):
			for i in range(0, pts.size() - 1, 2):
				_chart.draw_line(pts[i], pts[i + 1], Color(base_col.r, base_col.g, base_col.b, 0.75 if is_active else 0.40), 1.8)
		else:
			_chart.draw_polyline(pts, Color(base_col.r, base_col.g, base_col.b, 0.24 if is_active else 0.12), 7.0)
			_chart.draw_polyline(pts, Color(base_col.r, base_col.g, base_col.b, 0.92 if is_active else 0.48), 2.2)
		# Animated pulse dot traveling along active lane
		if is_active:
			var pt_t: float = fmod(_anim_time * 0.36, 1.0)
			var omt_p: float = 1.0 - pt_t
			var pulse_p: Vector2 = omt_p * omt_p * p0 + 2.0 * omt_p * pt_t * ctrl + pt_t * pt_t * p2
			_chart.draw_circle(pulse_p, 4.0, Color(1.0, 0.95, 0.80, 0.95))
		if font != null:
			var lp: Vector2 = (p0 + 2.0 * ctrl + p2) * 0.25 + Vector2(-28, -22 if str(lane["label"]) == "KESSARA RUN" else -10)
			_chart.draw_string(font, lp, str(lane["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(base_col.r, base_col.g, base_col.b, 0.86))

	# Planet Nodes
	for pid_var in UnifiedSpaceSector.body_ids():
		var pid: String = str(pid_var)
		var pd: Dictionary = PLANET_DATA[pid]
		var center: Vector2 = _planet_screen_pos(pid, sz)
		var rad: float = float(pd["radius_px"])
		_draw_planet_node(pid, center, rad, font)
	if hyperdrive != null:
		_draw_course(sz, font)


# Own ship, mission targets and the line to the chosen place
func _draw_course(sz: Vector2, font: Font) -> void:
	for m in hyperdrive.mission_points():
		var mp: Vector2 = _sector_to_chart(m["pos"], sz)
		_chart.draw_colored_polygon(PackedVector2Array([mp + Vector2(0, -7), mp + Vector2(7, 0), mp + Vector2(0, 7), mp + Vector2(-7, 0)]), FrontierTheme.COL_BRASS_BRIGHT)
		_chart.draw_string(font, mp + Vector2(11, 16), str(m["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, FrontierTheme.COL_BRASS_BRIGHT)
	var me: Vector2 = _sector_to_chart(hyperdrive.ship_sector_pos(), sz)
	var to: Vector2 = _planet_screen_pos(selected_planet, sz) if _spot.is_empty() else _sector_to_chart(_spot["pos"], sz)
	if me.distance_to(to) > 20.0:
		_chart.draw_dashed_line(me, to, COL_CYAN, 2.0, 9.0)
	if not _spot.is_empty():
		_chart.draw_arc(to, 13.0, 0.0, TAU, 28, COL_ACCENT, 2.0)
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_chart.draw_line(to + dir * 8.0, to + dir * 19.0, COL_ACCENT, 2.0)
	var h: Vector3 = hyperdrive.ship_heading()
	var f: Vector2 = Vector2(h.x, h.z).normalized() if Vector2(h.x, h.z).length() > 0.05 else Vector2.UP
	var side := Vector2(-f.y, f.x)
	_chart.draw_circle(me, 13.0, Color(0.02, 0.03, 0.05, 0.75))
	_chart.draw_colored_polygon(PackedVector2Array([me + f * 11.0, me - f * 7.0 + side * 7.0, me - f * 3.0, me - f * 7.0 - side * 7.0]), Color.WHITE)
	_chart.draw_string(font, me + Vector2(-60, 27), "YOUR SHIP", HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color.WHITE)


func _draw_planet_node(pid: String, c: Vector2, r: float, font: Font) -> void:
	var is_sel: bool = pid == selected_planet and _spot.is_empty()
	var is_hov: bool = (pid == _hovered_planet)
	var is_cur: bool = pid == _here()

	if pid == "kessara":
		_chart.draw_circle(c, r * 1.38, Color(0.95, 0.68, 0.28, 0.10))
		_chart.draw_circle(c, r, Color(0.84, 0.60, 0.32))
		_chart.draw_circle(c + Vector2(-r * 0.16, -r * 0.18), r * 0.78, Color(0.94, 0.74, 0.44, 0.62))
		_chart.draw_arc(c + Vector2(r * 0.08, r * 0.12), r * 0.72, 0.2, 2.5, 16, Color(0.56, 0.34, 0.16, 0.45), 6.0)
		_chart.draw_circle(c + Vector2(r * 0.30, r * 0.18), r * 0.68, Color(0.18, 0.10, 0.05, 0.28))
		# Twin orbiting moons
		_chart.draw_arc(c, r * 1.30, -0.35, 2.85, 28, Color(0.92, 0.80, 0.56, 0.34), 1.0)
		_chart.draw_circle(c + Vector2(cos(_anim_time * 0.6) * r * 1.28, sin(_anim_time * 0.6) * r * 0.45), 6.0, Color(0.88, 0.82, 0.74))
		_chart.draw_circle(c + Vector2(cos(_anim_time * 0.45 + 3.1) * r * 1.22, sin(_anim_time * 0.45 + 3.1) * r * 0.42), 4.0, Color(0.76, 0.66, 0.56))
	elif pid == "ignis":
		_chart.draw_circle(c, r * 1.42, Color(0.98, 0.36, 0.14, 0.16))
		_chart.draw_circle(c, r, Color(0.14, 0.09, 0.09))
		_chart.draw_arc(c, r * 0.92, -0.8, 2.2, 24, Color(0.98, 0.40, 0.14, 0.75), 3.0)
		# Lava fissure veins
		_chart.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.20), c + Vector2(-r * 0.10, r * 0.06), c + Vector2(r * 0.55, -r * 0.32)]), COL_LAVA, 2.6)
		_chart.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.28, r * 0.58), c + Vector2(r * 0.12, r * 0.10), c + Vector2(r * 0.62, r * 0.40)]), Color(1.0, 0.62, 0.18, 0.92), 2.2)
	elif pid == "death_star":
		var pulse: float = 0.14 + 0.08 * sin(_anim_time * 3.0)
		_chart.draw_circle(c, r * 1.48, Color(0.95, 0.28, 0.22, pulse))
		_chart.draw_circle(c, r, Color(0.42, 0.45, 0.50))
		_chart.draw_circle(c + Vector2(-r * 0.16, -r * 0.16), r * 0.72, Color(0.58, 0.61, 0.66, 0.45))
		_chart.draw_line(c + Vector2(-r * 0.98, 0.0), c + Vector2(r * 0.98, 0.0), Color(0.14, 0.16, 0.20, 0.92), 3.0)
		_chart.draw_circle(c + Vector2(r * 0.28, -r * 0.34), r * 0.28, Color(0.22, 0.24, 0.28))
		_chart.draw_arc(c + Vector2(r * 0.28, -r * 0.34), r * 0.28, 0.0, TAU, 20, Color(0.45, 0.95, 0.48, 0.72), 1.4)
		_chart.draw_circle(c + Vector2(r * 0.28, -r * 0.34), r * 0.07, Color(0.42, 1.0, 0.48, 0.92))
	else:
		_chart.draw_circle(c, r * 1.45, Color(0.28, 0.86, 0.72, 0.16))
		_chart.draw_circle(c, r, Color(0.16, 0.48, 0.42))
		_chart.draw_circle(c + Vector2(-r * 0.18, -r * 0.16), r * 0.72, Color(0.42, 0.86, 0.74, 0.55))
		_chart.draw_arc(c, r * 1.24, 0.0, TAU, 36, Color(0.42, 0.92, 0.80, 0.42), 2.0)

	# Segmented rotating targeting reticle
	var ret_col: Color = COL_ACCENT if is_sel else (COL_CYAN if is_hov else Color(0.68, 0.78, 0.88, 0.42))
	var ret_r: float = r + (14.0 if is_sel else 10.0)
	var spin: float = _anim_time * 0.42 if is_sel else 0.0
	for k in 4:
		var a0: float = spin + float(k) * PI * 0.5 + 0.18
		var a1: float = a0 + 1.12
		_chart.draw_arc(c, ret_r, a0, a1, 16, ret_col, 2.4 if is_sel else 1.4)
	# Crosshair ticks
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_chart.draw_line(c + dir * (ret_r - 4.0), c + dir * (ret_r + 8.0), ret_col, 1.6)

	# Leader line + name callout
	if font != null:
		var name_txt: String = str(PLANET_DATA[pid]["name"]).to_upper()
		var off := Vector2(r + 16.0, -r - 8.0)
		_chart.draw_line(c + Vector2(r * 0.72, -r * 0.72), c + off, ret_col, 1.3)
		_chart.draw_line(c + off, c + off + Vector2(96.0, 0.0), ret_col, 1.3)
		_chart.draw_string(font, c + off + Vector2(4.0, -6.0), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_INK if is_sel else COL_MUTED)
		if is_cur:
			_chart.draw_string(font, c + off + Vector2(4.0, -24.0), "CURRENT ORBIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COL_CYAN)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	if _chart != null:
		_chart.queue_redraw()
	if _holo_pivot != null:
		_holo_pivot.rotation.y += delta * 0.45
