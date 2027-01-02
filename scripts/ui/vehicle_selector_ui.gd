class_name VehicleSelectorUI
extends PanelContainer

# /unslop Town Vehicle Spawner Terminal with live 3D ModelPreviewViewport.
# Mirrors ShipyardSelectorUI (quiet graphite chrome, hairline borders, Beskar amber accent).

signal deploy_vehicle_requested(vehicle_id: String)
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

var _selected_id: String = "speeder_74z"
var _current_id: String = "speeder_74z"
var _owned_vehicles: PackedStringArray = PackedStringArray()
var _enforce_ownership: bool = false
var _row_buttons: Dictionary = {}
var _list_vbox: VBoxContainer
var _preview: ModelPreviewViewport
var _title_lbl: Label
var _class_lbl: Label
var _stats_vbox: VBoxContainer
var _note_lbl: Label
var _deploy_btn: Button
var _header_sub_lbl: Label


func _init() -> void:
	custom_minimum_size = Vector2(760, 460)
	theme = FrontierTheme.build_global_theme()
	FrontierTheme.apply_panel(self, true, 24, 20)
	_build_ui()


func _make_box(bg: Color, border: Color, radius: int, pad: int = 12, border_w: int = 1) -> StyleBoxTexture:
	var _unused_r: int = radius
	var _unused_w: int = border_w
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.5, pad, pad, bg)


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var h_left := VBoxContainer.new()
	h_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_left.add_theme_constant_override("separation", 2)
	header.add_child(h_left)

	var h_title := Label.new()
	h_title.text = "Speeder & Repulsor Bay"
	h_title.add_theme_font_size_override("font_size", 19)
	h_title.add_theme_color_override("font_color", TEXT_PRIMARY)
	h_left.add_child(h_title)

	_header_sub_lbl = Label.new()
	_header_sub_lbl.text = "Deploy a ground repulsor craft to this town bay"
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

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = BORDER_HAIR
	root.add_child(div)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	_list_vbox = VBoxContainer.new()
	_list_vbox.custom_minimum_size = Vector2(268, 0)
	_list_vbox.add_theme_constant_override("separation", 6)
	body.add_child(_list_vbox)

	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", _make_box(BG_SURFACE, BORDER_HAIR, 8, 16))
	body.add_child(detail)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	detail.add_child(dv)

	var pv_frame := PanelContainer.new()
	pv_frame.custom_minimum_size = Vector2(0, 168)
	pv_frame.add_theme_stylebox_override("panel", _make_box(Color(0.055, 0.058, 0.066), BORDER_HAIR, 6, 4))
	dv.add_child(pv_frame)

	_preview = ModelPreviewViewport.new()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv_frame.add_child(_preview)

	var tcol := HBoxContainer.new()
	tcol.add_theme_constant_override("separation", 8)
	dv.add_child(tcol)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
	tcol.add_child(_title_lbl)

	_class_lbl = Label.new()
	_class_lbl.add_theme_font_size_override("font_size", 12)
	_class_lbl.add_theme_color_override("font_color", ACCENT_AMBER)
	tcol.add_child(_class_lbl)

	_stats_vbox = VBoxContainer.new()
	_stats_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_vbox.add_theme_constant_override("separation", 6)
	dv.add_child(_stats_vbox)

	_note_lbl = Label.new()
	_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_lbl.add_theme_font_size_override("font_size", 11)
	_note_lbl.add_theme_color_override("font_color", TEXT_SECONDARY)
	_note_lbl.visible = false
	dv.add_child(_note_lbl)

	_deploy_btn = Button.new()
	_deploy_btn.text = "Deploy speeder"
	_deploy_btn.custom_minimum_size = Vector2(0, 34)
	_deploy_btn.focus_mode = Control.FOCUS_NONE
	_style_primary_btn(_deploy_btn)
	_deploy_btn.pressed.connect(func() -> void: deploy_vehicle_requested.emit(_selected_id))
	dv.add_child(_deploy_btn)


func _style_primary_btn(btn: Button) -> void:
	btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.09, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.04, 0.04, 0.05, 1.0))
	btn.add_theme_stylebox_override("normal", _make_box(TEXT_PRIMARY, TEXT_PRIMARY, 8, 12, 0))
	btn.add_theme_stylebox_override("hover", _make_box(Color.WHITE, TEXT_PRIMARY, 8, 12, 0))


func _style_secondary_btn(btn: Button) -> void:
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_box(BG_ROW_ACTIVE, BORDER_HAIR, 8, 12, 1))
	btn.add_theme_stylebox_override("hover", _make_box(Color(0.20, 0.21, 0.23, 1.0), BORDER_STRONG, 8, 12, 1))


func _is_vehicle_owned(vid: String) -> bool:
	if not _enforce_ownership:
		return true
	if GameSettings != null and GameSettings.is_dev_unlock_active():
		return true
	return _owned_vehicles.has(vid)


func open_terminal(current_vehicle_id: String, bay_label: String = "Mos Vespera", owned_vehicles: PackedStringArray = PackedStringArray(), enforce_ownership: bool = false) -> void:
	_current_id = current_vehicle_id
	_owned_vehicles = owned_vehicles
	_enforce_ownership = enforce_ownership
	_selected_id = current_vehicle_id if VehicleCatalog.VEHICLES.has(current_vehicle_id) else "speeder_74z"
	if _header_sub_lbl != null:
		_header_sub_lbl.text = "Deploy a ground repulsor craft to %s" % bay_label
	for ch in _list_vbox.get_children():
		ch.queue_free()
	_row_buttons.clear()
	for vid in VehicleCatalog.ORDER:
		var id_s: String = str(vid)
		var spec: Dictionary = VehicleCatalog.get_spec(id_s)
		var owned_v: bool = _is_vehicle_owned(id_s)
		var btn := Button.new()
		btn.text = "%s%s\n%s · %.0f m/s" % [str(spec["name"]), "" if owned_v else " [Locked]", str(spec["class_label"]), float(spec["max_speed"])]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 48)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		btn.modulate.a = 1.0 if owned_v else 0.62
		btn.pressed.connect(func() -> void: _select_vehicle(id_s))
		_list_vbox.add_child(btn)
		_row_buttons[id_s] = btn
	_select_vehicle(_selected_id)


func _select_vehicle(vid: String) -> void:
	_selected_id = vid
	var spec: Dictionary = VehicleCatalog.get_spec(vid)
	for k in _row_buttons.keys():
		var active: bool = (str(k) == vid)
		var b: Button = _row_buttons[k]
		b.add_theme_stylebox_override("normal", _make_box(BG_ROW_ACTIVE if active else BG_SURFACE, ACCENT_AMBER if active else BORDER_HAIR, 8, 10, 1))
		b.add_theme_color_override("font_color", TEXT_PRIMARY if active else TEXT_SECONDARY)
	_title_lbl.text = str(spec["name"])
	_class_lbl.text = str(spec["class_label"])
	if _preview != null:
		_preview.show_glb(str(spec.get("model_path", "")))
	for ch in _stats_vbox.get_children():
		ch.queue_free()
	for pair in [
		["Top speed", "%.0f m/s" % float(spec["max_speed"])],
		["Boost speed", "%.0f m/s" % float(spec["boost_speed"])],
		["Hull integrity", "%.0f" % float(spec["hull"])],
		["Hover height", "%.2f m" % float(spec["hover_height"])],
	]:
		var r := HBoxContainer.new()
		var k_lbl := Label.new()
		k_lbl.text = pair[0]
		k_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		k_lbl.add_theme_font_size_override("font_size", 12)
		k_lbl.add_theme_color_override("font_color", TEXT_SECONDARY)
		r.add_child(k_lbl)
		var v_lbl := Label.new()
		v_lbl.text = pair[1]
		v_lbl.add_theme_font_size_override("font_size", 12)
		v_lbl.add_theme_color_override("font_color", TEXT_PRIMARY)
		r.add_child(v_lbl)
		_stats_vbox.add_child(r)
	var owned_v: bool = _is_vehicle_owned(vid)
	if _note_lbl != null:
		_note_lbl.visible = not owned_v
		_note_lbl.text = "Buy it at the Shipyard & Speeder Broker." if BountyVendorUI.SHOP_VEHICLES.has(vid) else "Not for sale. Earn it in the mission \"%s\"." % MissionCatalog.mission_giving("vehicles", vid)
	_deploy_btn.disabled = not owned_v
	if not owned_v:
		_deploy_btn.text = "Not Owned"
	else:
		_deploy_btn.text = "Recall / Redeploy vehicle" if vid == _current_id else "Deploy %s" % str(spec["name"])
