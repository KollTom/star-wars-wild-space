class_name ShipyardSelectorUI
extends PanelContainer

# Unslop Mos Vespera Shipyard Fleet Terminal.
# Quiet graphite chrome, 4px grid, hairline borders, single Beskar amber accent.
# Lists all core vessels, massive capital ships (64m/105m/185m), and custom M3 blueprints.

signal deploy_requested(ship_id: String)
signal closed()

const BG_PANEL := FrontierTheme.COL_BG_DEEP
const BG_SURFACE := FrontierTheme.COL_SURFACE
const BG_ROW_ACTIVE := FrontierTheme.COL_SURFACE_RAISED
const BORDER_HAIR := FrontierTheme.COL_BRASS_DIM
const BORDER_STRONG := FrontierTheme.COL_BRASS
const TEXT_PRIMARY := FrontierTheme.COL_INK
const TEXT_SECONDARY := FrontierTheme.COL_INK_MUTED
const TEXT_MUTED := FrontierTheme.COL_INK_SUBTLE
const ACCENT_AMBER := FrontierTheme.COL_BRASS
const ACCENT_AMBER_DIM := Color(0.79, 0.60, 0.29, 0.18)

var _current_ship_id: String = "yt1300"
var _selected_id: String = "yt1300"
var _capital_moored_name: String = ""
var _terminal_mode: String = "standard" # "standard" | "capital"
var _owned_ships: PackedStringArray = PackedStringArray()
var _enforce_ownership: bool = false
var _specs_by_id: Dictionary = {}
var _row_buttons: Dictionary = {}

var _h_title_lbl: Label
var _list_vbox: VBoxContainer
var _title_lbl: Label
var _class_lbl: Label
var _meta_lbl: Label
var _deploy_note_lbl: Label
var _stats_vbox: VBoxContainer
var _preview: ModelPreviewViewport
var _deploy_btn: Button
var _header_sub_lbl: Label


func _init() -> void:
	custom_minimum_size = Vector2(860, 560)
	theme = FrontierTheme.build_global_theme()
	FrontierTheme.apply_panel(self, true, 24, 20)
	_build_ui()


func _make_box(bg: Color, border: Color, radius: int, pad: int = 12, border_w: int = 1) -> StyleBoxTexture:
	var _unused_r: int = radius
	var _unused_w: int = border_w
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.5, pad, pad, bg)


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	# Header bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var h_left := VBoxContainer.new()
	h_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_left.add_theme_constant_override("separation", 2)
	header.add_child(h_left)

	_h_title_lbl = Label.new()
	_h_title_lbl.text = "Mos Vespera Shipyard"
	_h_title_lbl.add_theme_font_size_override("font_size", 20)
	_h_title_lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
	h_left.add_child(_h_title_lbl)

	_header_sub_lbl = Label.new()
	_header_sub_lbl.text = "Select a vessel to stage on Pad 1 or moor over the eastern gorge"
	_header_sub_lbl.add_theme_font_size_override("font_size", 12)
	_header_sub_lbl.add_theme_color_override("font_color", TEXT_SECONDARY)
	h_left.add_child(_header_sub_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(72, 32)
	close_btn.focus_mode = Control.FOCUS_NONE
	_style_secondary_btn(close_btn)
	close_btn.pressed.connect(func() -> void: closed.emit())
	header.add_child(close_btn)

	# Thin divider
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = BORDER_HAIR
	root.add_child(div)

	# Main split: vessel list (left 340) + detail inspector (right expand)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 20)
	root.add_child(body)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(336, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_vbox)

	# Right inspector card
	var detail_card := PanelContainer.new()
	detail_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_card.add_theme_stylebox_override("panel", _make_box(BG_SURFACE, BORDER_HAIR, 8, 20))
	body.add_child(detail_card)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail_card.add_child(dv)

	var pv_frame := PanelContainer.new()
	pv_frame.custom_minimum_size = Vector2(0, 168)
	pv_frame.add_theme_stylebox_override("panel", _make_box(Color(0.055, 0.058, 0.066), BORDER_HAIR, 6, 4))
	dv.add_child(pv_frame)

	_preview = ModelPreviewViewport.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv_frame.add_child(_preview)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	dv.add_child(title_row)

	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 4)
	title_row.add_child(tcol)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
	tcol.add_child(_title_lbl)

	_class_lbl = Label.new()
	_class_lbl.add_theme_font_size_override("font_size", 12)
	_class_lbl.add_theme_color_override("font_color", ACCENT_AMBER)
	tcol.add_child(_class_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_meta_lbl.add_theme_font_size_override("font_size", 12)
	_meta_lbl.add_theme_color_override("font_color", TEXT_MUTED)
	title_row.add_child(_meta_lbl)

	var d_div := ColorRect.new()
	d_div.custom_minimum_size = Vector2(0, 1)
	d_div.color = BORDER_HAIR
	dv.add_child(d_div)

	_stats_vbox = VBoxContainer.new()
	_stats_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_vbox.add_theme_constant_override("separation", 8)
	dv.add_child(_stats_vbox)

	_deploy_note_lbl = Label.new()
	_deploy_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deploy_note_lbl.add_theme_font_size_override("font_size", 12)
	_deploy_note_lbl.add_theme_color_override("font_color", TEXT_SECONDARY)
	dv.add_child(_deploy_note_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	dv.add_child(actions)

	_deploy_btn = Button.new()
	_deploy_btn.text = "Deploy vessel"
	_deploy_btn.custom_minimum_size = Vector2(168, 36)
	_deploy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deploy_btn.focus_mode = Control.FOCUS_NONE
	_style_primary_btn(_deploy_btn)
	_deploy_btn.pressed.connect(func() -> void:
		if _selected_id != "":
			deploy_requested.emit(_selected_id))
	actions.add_child(_deploy_btn)


func _style_primary_btn(btn: Button) -> void:
	btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.09, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.05, 0.05, 0.06, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.05, 0.05, 0.06, 1.0))
	btn.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", _make_box(TEXT_PRIMARY, TEXT_PRIMARY, 8, 12, 0))
	btn.add_theme_stylebox_override("hover", _make_box(Color(1.0, 1.0, 1.0, 1.0), TEXT_PRIMARY, 8, 12, 0))
	btn.add_theme_stylebox_override("pressed", _make_box(Color(0.84, 0.85, 0.87, 1.0), TEXT_PRIMARY, 8, 12, 0))
	btn.add_theme_stylebox_override("disabled", _make_box(BG_ROW_ACTIVE, BORDER_HAIR, 8, 12, 1))


func _style_secondary_btn(btn: Button) -> void:
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_stylebox_override("normal", _make_box(BG_ROW_ACTIVE, BORDER_HAIR, 8, 12, 1))
	btn.add_theme_stylebox_override("hover", _make_box(Color(0.20, 0.21, 0.23, 1.0), BORDER_STRONG, 8, 12, 1))
	btn.add_theme_stylebox_override("pressed", _make_box(Color(0.13, 0.14, 0.15, 1.0), BORDER_STRONG, 8, 12, 1))


func _is_ship_owned(sid: String) -> bool:
	if not _enforce_ownership or sid.begins_with("custom:"):
		return true
	if GameSettings != null and GameSettings.is_dev_unlock_active():
		return true
	return _owned_ships.has(sid)


func open_terminal(current_ship_id: String, capital_moored_name: String = "", terminal_mode: String = "standard", owned_ships: PackedStringArray = PackedStringArray(), enforce_ownership: bool = false) -> void:
	_current_ship_id = current_ship_id
	_selected_id = current_ship_id
	_capital_moored_name = capital_moored_name
	_terminal_mode = terminal_mode
	_owned_ships = owned_ships
	_enforce_ownership = enforce_ownership
	_rebuild_list()
	if not _specs_by_id.has(_selected_id):
		_selected_id = "cr90_corvette" if _terminal_mode == "capital" else ("xwing" if _terminal_mode == "hangar" else "yt1300")
	_select_ship(_selected_id)
	if _h_title_lbl != null:
		if _terminal_mode == "capital":
			_h_title_lbl.text = "Capital Fleet Drydock"
			_header_sub_lbl.text = "Deploy capital warships directly onto the East Drydock apron — walk aboard up the ramp"
		elif _terminal_mode == "hangar":
			_h_title_lbl.text = "Hangar Bay Launcher"
			_header_sub_lbl.text = "Pick a small starfighter to launch from this ship's hangar bay"
		else:
			_h_title_lbl.text = "Mos Vespera Shipyard"
			_header_sub_lbl.text = "Stage fighters & freighters on Pad 1 · Capital ships launch from East Drydock"


func _rebuild_list() -> void:
	for ch in _list_vbox.get_children():
		ch.queue_free()
	_specs_by_id.clear()
	_row_buttons.clear()

	var core_ids: Array[String] = []
	var cap_ids: Array[String] = []
	for sid in ShipCatalog.ORDER:
		var id_str: String = str(sid)
		var spec: Dictionary = ShipCatalog.get_spec(id_str)
		if bool(spec.get("capital_class", false)):
			if _terminal_mode == "capital":
				_specs_by_id[id_str] = spec
				cap_ids.append(id_str)
		elif _terminal_mode == "hangar":
			if not bool(spec.get("walkable", false)):
				_specs_by_id[id_str] = spec
				core_ids.append(id_str)
		elif _terminal_mode != "capital":
			_specs_by_id[id_str] = spec
			core_ids.append(id_str)

	if _terminal_mode == "capital":
		_add_section_label("Capital fleet warships", true)
		for sid in cap_ids:
			_add_ship_row(sid, _specs_by_id[sid])
	else:
		_add_section_label("Hangar starfighters" if _terminal_mode == "hangar" else "Fighters & freighters", true)
		for sid in core_ids:
			_add_ship_row(sid, _specs_by_id[sid])

		if HolonetNet != null:
			var custom_specs: Array[Dictionary] = []
			for bp_var in HolonetNet.get_blueprints():
				var d: Dictionary = bp_var
				if str(d.get("category", "")) == "ship":
					custom_specs.append(ShipCatalog.from_custom_blueprint(d))
			if not custom_specs.is_empty():
				_add_section_label("Custom sculpted", false)
				for cspec in custom_specs:
					var cid: String = str(cspec.get("id", ""))
					_specs_by_id[cid] = cspec
					_add_ship_row(cid, cspec)


func _add_section_label(text: String, is_first: bool) -> void:
	if not is_first:
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 12)
		_list_vbox.add_child(sp)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", TEXT_MUTED)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 8)
	pad.add_theme_constant_override("margin_bottom", 4)
	pad.add_child(lbl)
	_list_vbox.add_child(pad)


func _add_ship_row(sid: String, spec: Dictionary) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 40)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 10
	hb.offset_right = -10
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	btn.add_child(hb)

	var dot := ColorRect.new()
	dot.name = "Dot"
	dot.custom_minimum_size = Vector2(6, 6)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.color = ACCENT_AMBER if sid == _current_ship_id else Color(1.0, 1.0, 1.0, 0.14)
	hb.add_child(dot)

	var nlbl := Label.new()
	nlbl.text = str(spec.get("name", sid))
	nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nlbl.clip_text = true
	nlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nlbl.add_theme_font_size_override("font_size", 13)
	nlbl.add_theme_color_override("font_color", TEXT_PRIMARY if sid == _current_ship_id else TEXT_SECONDARY)
	hb.add_child(nlbl)

	var rlbl := Label.new()
	var is_cap: bool = bool(spec.get("capital_class", false))
	var is_owned: bool = _is_ship_owned(sid)
	var tag: String = "%dm" % int(round(float(spec.get("ship_length", 0.0)))) if is_cap else ("Walk" if bool(spec.get("walkable", false)) else "1P")
	if not is_owned:
		tag = "Locked"
	elif sid == _current_ship_id:
		tag = "Active"
	rlbl.text = tag
	rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rlbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rlbl.add_theme_font_size_override("font_size", 11)
	rlbl.add_theme_color_override("font_color", Color(0.92, 0.44, 0.34) if not is_owned else (ACCENT_AMBER if sid == _current_ship_id or is_cap else TEXT_MUTED))
	hb.add_child(rlbl)

	btn.pressed.connect(func() -> void: _select_ship(sid))
	_list_vbox.add_child(btn)
	_row_buttons[sid] = btn


func _select_ship(sid: String) -> void:
	_selected_id = sid
	for k in _row_buttons.keys():
		var b: Button = _row_buttons[k]
		var active: bool = (k == _selected_id)
		var bg := BG_ROW_ACTIVE if active else Color(0, 0, 0, 0)
		var brd := ACCENT_AMBER if active else Color(0, 0, 0, 0)
		b.add_theme_stylebox_override("normal", _make_box(bg, brd, 8, 4, 1 if active else 0))
		b.add_theme_stylebox_override("hover", _make_box(BG_ROW_ACTIVE, BORDER_HAIR if not active else ACCENT_AMBER, 8, 4, 1))
		b.add_theme_stylebox_override("pressed", _make_box(BG_ROW_ACTIVE, ACCENT_AMBER, 8, 4, 1))

	var spec: Dictionary = _specs_by_id.get(sid, {})
	if spec.is_empty():
		return
	var is_cap: bool = bool(spec.get("capital_class", false))
	var length_m: float = float(spec.get("ship_length", 0.0))
	var seats: int = (spec.get("turret_seats", []) as Array).size()

	_title_lbl.text = str(spec.get("name", sid))
	_class_lbl.text = str(spec.get("class_label", "Vessel"))
	if _preview != null:
		if spec.has("custom_bp_dict"):
			var bp := VoxelBlueprintData.from_dict(spec["custom_bp_dict"])
			var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
			_preview.show_mesh(mres.get("mesh", null))
		else:
			_preview.show_glb(str(spec.get("model_path", "")))
	var meta_parts: PackedStringArray = []
	if length_m > 0.0:
		meta_parts.append("Length %dm" % int(round(length_m)))
	if bool(spec.get("walkable", false)):
		meta_parts.append("Walkable interior")
	if seats > 0:
		meta_parts.append("%d turret%s" % [seats, "s" if seats != 1 else ""])
	_meta_lbl.text = "\n".join(meta_parts)

	for ch in _stats_vbox.get_children():
		ch.queue_free()

	var hull_max: float = 5200.0 if is_cap else 420.0
	var sh_max: float = 4200.0 if is_cap else 320.0
	_add_stat_bar("Hull integrity", float(spec.get("hull", 120.0)), hull_max, "%d" % int(round(float(spec.get("hull", 120.0)))), false)
	_add_stat_bar("Shields", float(spec.get("shields", 60.0)), sh_max, "%d" % int(round(float(spec.get("shields", 60.0)))), false)
	_add_stat_bar("Cruise speed", float(spec.get("speed", 120.0)), 210.0, "%d m/s" % int(round(float(spec.get("speed", 120.0)))), true)
	_add_stat_bar("Boost speed", float(spec.get("boost_speed", 220.0)), 360.0, "%d m/s" % int(round(float(spec.get("boost_speed", 220.0)))), false)
	_add_stat_bar("Primary damage", float(spec.get("laser_damage", 20.0)), 140.0 if is_cap else 55.0, "%d" % int(round(float(spec.get("laser_damage", 20.0)))), false)
	_add_stat_row("Turn rate", "%.2f rad/s" % float(spec.get("turn_rate", 1.5)))
	_add_stat_row("Ordnance", "%d proton torpedoes" % int(spec.get("torpedoes", 4)))

	var is_owned: bool = _is_ship_owned(sid)
	if not is_owned:
		_deploy_note_lbl.text = "Buy it at the Shipyard & Speeder Broker." if BountyVendorUI.SHOP_SHIPS.has(sid) else "Not for sale. Earn it in the mission \"%s\"." % MissionCatalog.mission_giving("ships", sid)
		_deploy_btn.text = "Not Owned"
		_deploy_btn.disabled = true
	else:
		if is_cap:
			_deploy_note_lbl.text = "Deploys directly onto the Badlands Capital Drydock apron. Walk aboard up the rear Boarding Ramp"
		elif _terminal_mode == "hangar":
			_deploy_note_lbl.text = "Waits for you in this ship's hangar bay. Fly out or land back anytime"
		else:
			_deploy_note_lbl.text = "Stages directly on Mos Vespera Pad 1"

		if sid == _current_ship_id:
			_deploy_btn.text = "Repair and recall"
			_deploy_note_lbl.text += ", with a repaired hull"
			_deploy_btn.disabled = false
		else:
			_deploy_btn.text = "Deploy capital ship" if is_cap else "Deploy to pad"
			_deploy_btn.disabled = false


func _add_stat_bar(label: String, value: float, max_val: float, text_val: String, highlight: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_stats_vbox.add_child(row)

	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(116, 0)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", TEXT_SECONDARY)
	row.add_child(l)

	var track := ColorRect.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.custom_minimum_size = Vector2(0, 6)
	track.color = Color(1.0, 1.0, 1.0, 0.07)
	row.add_child(track)

	var fill := ColorRect.new()
	fill.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	fill.anchor_right = clampf(value / maxf(max_val, 1.0), 0.02, 1.0)
	fill.offset_right = 0
	fill.color = ACCENT_AMBER if highlight else Color(0.76, 0.78, 0.82, 0.88)
	track.add_child(fill)

	var v := Label.new()
	v.text = text_val
	v.custom_minimum_size = Vector2(72, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 12)
	v.add_theme_color_override("font_color", TEXT_PRIMARY)
	row.add_child(v)


func _add_stat_row(label: String, text_val: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_stats_vbox.add_child(row)

	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", TEXT_SECONDARY)
	row.add_child(l)

	var v := Label.new()
	v.text = text_val
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 12)
	v.add_theme_color_override("font_color", TEXT_PRIMARY)
	row.add_child(v)
