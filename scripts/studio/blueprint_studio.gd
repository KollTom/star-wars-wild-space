class_name BlueprintStudio
extends CanvasLayer

# /unslop 2D Layer-by-Layer Custom Sculptor & Fabrication Studio.
# Press B anywhere to design on Datapad, or E at the Mos Vespera Workbench to fabricate & equip!
# Features:
#   - 6 categories (Weapon, Helmet, Armor, Device, Machine, Ship) + 6 Starter Templates
#   - 6 geometric stamps, 10 Clone Wars material swatches, category-filtered Functional Cores
#   - Interactive 2D SliceCanvas with onion-skinning, X-mirror, box-fill, conduit wire mode
#   - Live 3D Orbit SubViewport preview (real VoxelPlateMesher greedy ArrayMesh!)
#   - Real-time CoreGraphSolver specs, warnings, HUD chips, 8 gadgets & material recipe

signal studio_closed()
signal fabricate_requested(bp_dict: Dictionary, solved_stats: Dictionary)

const COL_BG := Color(0.055, 0.052, 0.048, 0.96)
const COL_PANEL := Color(0.085, 0.082, 0.076, 0.98)
const COL_RAISED := Color(0.13, 0.124, 0.114, 1.0)
const COL_HAIRLINE := Color(0.92, 0.87, 0.79, 0.14)
const COL_INK := Color(0.93, 0.90, 0.85, 1.0)
const COL_MUTED := Color(0.68, 0.63, 0.56, 0.92)
const COL_ACCENT := Color(0.88, 0.61, 0.24, 1.0)
const COL_WARN := Color(0.88, 0.36, 0.28, 1.0)

var blueprint: VoxelBlueprintData
var sandbox_free_materials: bool = true
var is_workbench_mode: bool = false
var _hero_ref: HeroController
var _last_stats: Dictionary = {}

# UI controls
var _root: Control
var _name_edit: LineEdit
var _cat_opt: OptionButton
var _template_opt: OptionButton
var _saved_opt: OptionButton
var _canvas: SliceCanvas
var _z_label: Label
var _hover_lbl: Label
var _cores_box: VBoxContainer
var _tool_buttons: Array[Button] = []
var _shape_buttons: Array[Button] = []
var _mat_buttons: Array[Button] = []
var _core_buttons: Dictionary[String, Button] = {}
var _mirror_btn: Button
var _rot_btn: Button
var _onion_btn: Button
var _stats_lbl: Label
var _recipe_lbl: RichTextLabel
var _stock_lbl: Label
var _warn_lbl: Label
var _tri_lbl: Label
var _mode_lbl: Label
var _checklist_lbl: Label
var _quality_lbl: Label
var _smith_guide: SmithGuideDialog
var _guide_backdrop: ColorRect
var _fab_btn: Button
var _cols_2d: HBoxContainer
var _modular_outfitter: ModularOutfitter
var _mode_3d_btn: Button
var _mode_2d_btn: Button
var _save_btn: Button
var _studio_toast_lbl: Label
var _studio_toast_timer: float = 0.0
var _sandbox_chk: CheckBox
var _saved_blueprints: Array = []

# Live 3D Orbit Preview
var _preview_vp: SubViewport
var _preview_pivot: Node3D
var _preview_mesh_inst: MeshInstance3D
var _preview_cam: Camera3D
var _orbit_yaw: float = 0.65
var _orbit_pitch: float = -0.35
var _orbit_dist: float = 1.15
var _orbit_dragging: bool = false
var _auto_spin: bool = true


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	blueprint = VoxelBlueprintData.create_template("tracker_helmet")
	_build_ui()
	_refresh_category_cores()
	_refresh_canvas_and_preview()
	_refresh_saved_list()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_hero(hero: HeroController) -> void:
	_hero_ref = hero
	if _modular_outfitter != null:
		_modular_outfitter.set_hero(hero)
	_refresh_tech_locks()


func _effective_eng_level() -> int:
	if _hero_ref != null and _hero_ref.stats != null:
		return int(_hero_ref.stats.get_derived()["effective_eng_level"])
	return 1


func _discovered_materials() -> PackedStringArray:
	if _hero_ref != null and _hero_ref.stats != null:
		return _hero_ref.stats.discovered_materials
	return PackedStringArray(["durasteel", "circuits", "tibanna"])


func _hero_int_stat() -> int:
	if _hero_ref != null and _hero_ref.stats != null:
		return _hero_ref.stats.get_attr("int")
	return 3


func open_mode(workbench_mode: bool) -> void:
	is_workbench_mode = workbench_mode
	sandbox_free_materials = not workbench_mode
	if _sandbox_chk != null:
		_sandbox_chk.set_pressed_no_signal(sandbox_free_materials)
	if _modular_outfitter != null:
		_modular_outfitter.set_sandbox(sandbox_free_materials)
	if _mode_lbl != null:
		_mode_lbl.text = "Workbench" if workbench_mode else "Datapad"
	if _fab_btn != null:
		_fab_btn.text = "Fabricate" if workbench_mode else "Test equip"
	_refresh_tech_locks()
	_refresh_saved_list()
	visible = true
	_sync_preview_update_modes(true)
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _smith_guide != null and _hero_ref != null and _hero_ref.stats != null:
		if _smith_guide.open_unseen(_effective_eng_level(), _hero_ref.stats.seen_studio_guides):
			_guide_backdrop.visible = true


func _make_style(bg: Color, border: Color = COL_HAIRLINE, radius: int = 6, pad_x: int = 8, pad_y: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_btn(text: String, primary: bool = false, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 28)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 11)
	var bg: Color = COL_ACCENT if primary else COL_RAISED
	var fg: Color = Color(0.08, 0.06, 0.04) if primary else COL_INK
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_stylebox_override("normal", _make_style(bg, COL_ACCENT if primary else COL_HAIRLINE, 5, 8, 4))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.08), COL_ACCENT if primary else Color(0.92, 0.87, 0.79, 0.28), 5, 8, 4))
	b.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.10), COL_ACCENT, 5, 8, 4))
	b.add_theme_stylebox_override("pressed", _make_style(bg.lightened(0.14), COL_ACCENT, 5, 8, 4))
	return b


func _make_section_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", COL_MUTED)
	return l


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "StudioRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = COL_BG
	_root.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_root.add_child(margin)

	var outer := VBoxContainer.new()
	outer.clip_contents = true
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)

	# ---- TOP BAR ----
	var top := PanelContainer.new()
	top.clip_contents = true
	top.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 8, 6))
	outer.add_child(top)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 4)
	top.add_child(trow)

	_mode_lbl = Label.new()
	_mode_lbl.text = "Datapad"
	_mode_lbl.clip_text = true
	_mode_lbl.custom_minimum_size = Vector2(72, 0)
	_mode_lbl.add_theme_font_size_override("font_size", 12)
	_mode_lbl.add_theme_color_override("font_color", COL_ACCENT)
	trow.add_child(_mode_lbl)

	_name_edit = LineEdit.new()
	_name_edit.text = blueprint.name
	_name_edit.custom_minimum_size = Vector2(112, 28)
	_name_edit.add_theme_font_size_override("font_size", 11)
	_name_edit.add_theme_color_override("font_color", COL_INK)
	_name_edit.add_theme_stylebox_override("normal", _make_style(Color(0.055, 0.052, 0.048), COL_HAIRLINE, 5, 6, 4))
	_name_edit.text_changed.connect(func(t: String) -> void: blueprint.name = t)
	trow.add_child(_name_edit)

	_cat_opt = OptionButton.new()
	_cat_opt.custom_minimum_size = Vector2(72, 28)
	_cat_opt.clip_text = true
	_cat_opt.add_theme_font_size_override("font_size", 11)
	for cat_id in VoxelBlueprintData.CATEGORY_ORDER:
		_cat_opt.add_item(str(VoxelBlueprintData.CATEGORY_SPECS[cat_id]["label"]))
		_cat_opt.set_item_metadata(_cat_opt.item_count - 1, cat_id)
	_cat_opt.select(1)  # helmet matches starter template
	_cat_opt.item_selected.connect(_on_category_selected)
	trow.add_child(_cat_opt)

	_template_opt = OptionButton.new()
	_template_opt.custom_minimum_size = Vector2(114, 28)
	_template_opt.clip_text = true
	_template_opt.add_theme_font_size_override("font_size", 11)
	for tpl in VoxelBlueprintData.get_template_ids():
		_template_opt.add_item(str(tpl["label"]))
		_template_opt.set_item_metadata(_template_opt.item_count - 1, str(tpl["id"]))
	_template_opt.select(3)
	_template_opt.item_selected.connect(_on_load_template)
	trow.add_child(_template_opt)

	_saved_opt = OptionButton.new()
	_saved_opt.custom_minimum_size = Vector2(86, 28)
	_saved_opt.clip_text = true
	_saved_opt.add_theme_font_size_override("font_size", 11)
	_saved_opt.item_selected.connect(_on_load_saved)
	trow.add_child(_saved_opt)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(top_sp)

	_mode_3d_btn = _make_btn("3D", true)
	_mode_3d_btn.tooltip_text = "3D Modular Outfitter"
	_mode_3d_btn.pressed.connect(func() -> void: _set_studio_tab(true))
	trow.add_child(_mode_3d_btn)

	_mode_2d_btn = _make_btn("2D")
	_mode_2d_btn.tooltip_text = "2D Voxel Sculptor"
	_mode_2d_btn.pressed.connect(func() -> void: _set_studio_tab(false))
	trow.add_child(_mode_2d_btn)

	var guide_btn := _make_btn("Guide")
	guide_btn.pressed.connect(func() -> void:
		if _smith_guide != null:
			_smith_guide.open_full_manual(_effective_eng_level())
			_guide_backdrop.visible = true)
	trow.add_child(guide_btn)

	var save_btn := _make_btn("Save")
	save_btn.pressed.connect(_on_save_blueprint)
	trow.add_child(save_btn)
	_save_btn = save_btn

	_fab_btn = _make_btn("Test equip", true)
	_fab_btn.pressed.connect(_on_fabricate_equip)
	trow.add_child(_fab_btn)

	var close_btn := _make_btn("Close")
	close_btn.pressed.connect(_on_close)
	trow.add_child(close_btn)

	# ---- 3D MODULAR OUTFITTER (Default primary view with turntable & snap FX!) ----
	_modular_outfitter = ModularOutfitter.new()
	_modular_outfitter.name = "ModularOutfitter"
	_modular_outfitter.visible = true
	_modular_outfitter.loadout_applied.connect(_on_modular_loadout_applied)
	outer.add_child(_modular_outfitter)

	# ---- MAIN 3-COLUMN 2D SCULPTOR WORKSPACE ----
	var cols := HBoxContainer.new()
	cols.visible = false
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	outer.add_child(cols)
	_cols_2d = cols

	# LEFT DOCK (216px, scrollable vertically so 1152x648 & 1280x720 never clip!)
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(216, 0)
	left_panel.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 10, 10))
	cols.add_child(left_panel)

	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)

	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 8)
	left_scroll.add_child(lv)

	lv.add_child(_make_section_label("Tools (RMB erase)"))
	var tool_grid := GridContainer.new()
	tool_grid.columns = 2
	tool_grid.add_theme_constant_override("h_separation", 4)
	tool_grid.add_theme_constant_override("v_separation", 4)
	lv.add_child(tool_grid)
	for pair in [["Paint", 0], ["Box fill", 1], ["Wire", 2], ["Dropper", 3]]:
		var tb := _make_btn(pair[0])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tid: int = pair[1]
		tb.pressed.connect(func() -> void: _set_tool(tid))
		tool_grid.add_child(tb)
		_tool_buttons.append(tb)

	var mod_grid := GridContainer.new()
	mod_grid.columns = 2
	mod_grid.add_theme_constant_override("h_separation", 4)
	mod_grid.add_theme_constant_override("v_separation", 4)
	lv.add_child(mod_grid)
	_mirror_btn = _make_btn("Mirror X: On")
	_mirror_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mirror_btn.pressed.connect(func() -> void:
		_canvas.mirror_x = not _canvas.mirror_x
		_mirror_btn.text = "Mirror X: On" if _canvas.mirror_x else "Mirror X: Off"
		_canvas.queue_redraw())
	mod_grid.add_child(_mirror_btn)

	_rot_btn = _make_btn("Rot (R): 0°")
	_rot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rot_btn.pressed.connect(_rotate_stamp)
	mod_grid.add_child(_rot_btn)

	var undo_btn := _make_btn("Undo")
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_btn.pressed.connect(func() -> void:
		if blueprint.undo(): _refresh_canvas_and_preview())
	mod_grid.add_child(undo_btn)

	var redo_btn := _make_btn("Redo")
	redo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	redo_btn.pressed.connect(func() -> void:
		if blueprint.redo(): _refresh_canvas_and_preview())
	mod_grid.add_child(redo_btn)

	lv.add_child(_make_section_label("Shapes"))
	var sh_grid := GridContainer.new()
	sh_grid.columns = 2
	sh_grid.add_theme_constant_override("h_separation", 4)
	sh_grid.add_theme_constant_override("v_separation", 4)
	lv.add_child(sh_grid)
	for i in VoxelBlueprintData.SHAPE_NAMES.size():
		var sb := _make_btn(VoxelBlueprintData.SHAPE_NAMES[i])
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sidx: int = i
		sb.pressed.connect(func() -> void: _set_shape(sidx))
		sh_grid.add_child(sb)
		_shape_buttons.append(sb)

	lv.add_child(_make_section_label("Materials"))
	var mat_grid := GridContainer.new()
	mat_grid.columns = 5
	mat_grid.add_theme_constant_override("h_separation", 4)
	mat_grid.add_theme_constant_override("v_separation", 4)
	lv.add_child(mat_grid)
	for i in VoxelBlueprintData.MATERIALS.size():
		var minfo: Dictionary = VoxelBlueprintData.MATERIALS[i]
		var mb := Button.new()
		mb.custom_minimum_size = Vector2(36, 26)
		mb.tooltip_text = str(minfo["name"])
		var mcol: Color = minfo["color"]
		mb.add_theme_stylebox_override("normal", _make_style(mcol, COL_HAIRLINE, 4, 2, 2))
		mb.add_theme_stylebox_override("hover", _make_style(mcol.lightened(0.1), Color.WHITE, 4, 2, 2))
		mb.add_theme_stylebox_override("focus", _make_style(mcol, COL_ACCENT, 4, 2, 2))
		var midx: int = i
		mb.pressed.connect(func() -> void: _set_material(midx))
		mat_grid.add_child(mb)
		_mat_buttons.append(mb)

	lv.add_child(_make_section_label("Functional cores"))
	_cores_box = VBoxContainer.new()
	_cores_box.add_theme_constant_override("separation", 4)
	lv.add_child(_cores_box)

	# CENTER WORKSPACE (SliceCanvas + vertical Z-scrubber)
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 8, 8))
	cols.add_child(center_panel)

	var center_h := HBoxContainer.new()
	center_h.add_theme_constant_override("separation", 8)
	center_panel.add_child(center_h)

	var canvas_v := VBoxContainer.new()
	canvas_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_v.add_theme_constant_override("separation", 4)
	center_h.add_child(canvas_v)

	_canvas = SliceCanvas.new()
	_canvas.set_blueprint(blueprint)
	_canvas.active_z = 6
	_canvas.blueprint_modified.connect(_refresh_canvas_and_preview)
	_canvas.cell_eyedropped.connect(_on_eyedropped)
	_canvas.hover_cell_changed.connect(_on_hover_cell)
	canvas_v.add_child(_canvas)

	_hover_lbl = Label.new()
	_hover_lbl.text = "LMB paint · RMB erase · Wire tool links cores · [ / ] change layer"
	_hover_lbl.add_theme_font_size_override("font_size", 11)
	_hover_lbl.add_theme_color_override("font_color", COL_MUTED)
	canvas_v.add_child(_hover_lbl)

	# Vertical Z-Layer Scrubber column
	var z_col := VBoxContainer.new()
	z_col.custom_minimum_size = Vector2(66, 0)
	z_col.alignment = BoxContainer.ALIGNMENT_CENTER
	z_col.add_theme_constant_override("separation", 6)
	center_h.add_child(z_col)

	var z_up := _make_btn("Z +")
	z_up.pressed.connect(func() -> void: _step_z(1))
	z_col.add_child(z_up)

	_z_label = Label.new()
	_z_label.text = "Z 6/13"
	_z_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_z_label.add_theme_font_size_override("font_size", 12)
	_z_label.add_theme_color_override("font_color", COL_ACCENT)
	z_col.add_child(_z_label)

	var z_dn := _make_btn("Z -")
	z_dn.pressed.connect(func() -> void: _step_z(-1))
	z_col.add_child(z_dn)

	var copy_btn := _make_btn("Copy-")
	copy_btn.tooltip_text = "Copy layer Z-1 into active layer"
	copy_btn.pressed.connect(func() -> void:
		if _canvas.active_z > 0:
			blueprint.copy_layer(_canvas.active_z - 1, _canvas.active_z)
			_refresh_canvas_and_preview())
	z_col.add_child(copy_btn)

	var clr_btn := _make_btn("Clear")
	clr_btn.pressed.connect(func() -> void:
		blueprint.clear_layer(_canvas.active_z)
		_refresh_canvas_and_preview())
	z_col.add_child(clr_btn)

	_onion_btn = _make_btn("Onion")
	_onion_btn.pressed.connect(func() -> void:
		_canvas.onion_skin = not _canvas.onion_skin
		_onion_btn.text = "Onion" if _canvas.onion_skin else "No skin"
		_canvas.queue_redraw())
	z_col.add_child(_onion_btn)

	# RIGHT DOCK (256px: live 3D SubViewport + Specs + Recipe)
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(256, 0)
	right_panel.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 10, 10))
	cols.add_child(right_panel)

	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)

	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 8)
	right_scroll.add_child(rv)

	rv.add_child(_make_section_label("Live 3D preview (drag to orbit)"))
	_build_3d_preview(rv)

	_tri_lbl = Label.new()
	_tri_lbl.text = "Greedy mesh: 0 tris"
	_tri_lbl.add_theme_font_size_override("font_size", 11)
	_tri_lbl.add_theme_color_override("font_color", COL_MUTED)
	rv.add_child(_tri_lbl)

	rv.add_child(_make_section_label("Design checklist"))
	_checklist_lbl = Label.new()
	_checklist_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_checklist_lbl.add_theme_font_size_override("font_size", 11)
	_checklist_lbl.add_theme_color_override("font_color", COL_INK)
	rv.add_child(_checklist_lbl)

	_quality_lbl = Label.new()
	_quality_lbl.add_theme_font_size_override("font_size", 11)
	_quality_lbl.add_theme_color_override("font_color", COL_ACCENT)
	rv.add_child(_quality_lbl)

	rv.add_child(_make_section_label("Engineering specs"))
	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 11)
	_stats_lbl.add_theme_color_override("font_color", COL_INK)
	rv.add_child(_stats_lbl)

	_warn_lbl = Label.new()
	_warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warn_lbl.add_theme_font_size_override("font_size", 11)
	_warn_lbl.add_theme_color_override("font_color", COL_WARN)
	_warn_lbl.visible = false
	rv.add_child(_warn_lbl)

	rv.add_child(_make_section_label("Materials needed"))
	_recipe_lbl = RichTextLabel.new()
	_recipe_lbl.name = "MaterialsNeededList2D"
	_recipe_lbl.bbcode_enabled = true
	_recipe_lbl.fit_content = true
	_recipe_lbl.scroll_active = false
	_recipe_lbl.add_theme_font_size_override("normal_font_size", 11)
	_recipe_lbl.add_theme_color_override("default_color", COL_INK)
	rv.add_child(_recipe_lbl)

	rv.add_child(_make_section_label("Your materials"))
	_stock_lbl = Label.new()
	_stock_lbl.name = "MaterialsAvailableList2D"
	_stock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stock_lbl.add_theme_font_size_override("font_size", 11)
	_stock_lbl.add_theme_color_override("font_color", COL_MUTED)
	rv.add_child(_stock_lbl)

	_sandbox_chk = CheckBox.new()
	_sandbox_chk.text = "Sandbox (free mats & unlocks)"
	_sandbox_chk.button_pressed = true
	_sandbox_chk.add_theme_font_size_override("font_size", 11)
	_sandbox_chk.add_theme_color_override("font_color", COL_ACCENT)
	_sandbox_chk.toggled.connect(func(on: bool) -> void:
		sandbox_free_materials = on
		_refresh_tech_locks()
		_refresh_canvas_and_preview())
	rv.add_child(_sandbox_chk)

	_set_tool(0)
	_set_shape(0)
	_set_material(0)

	# Forge-Smith Vek Marr Guide Dialog overlay (hidden by default; auto-opens on unseen milestones!)
	_guide_backdrop = ColorRect.new()
	_guide_backdrop.name = "SmithGuideBackdrop"
	_guide_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_guide_backdrop.color = Color(0.03, 0.028, 0.026, 0.62)
	_guide_backdrop.visible = false
	_root.add_child(_guide_backdrop)
	var gcenter := CenterContainer.new()
	gcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_guide_backdrop.add_child(gcenter)
	_smith_guide = SmithGuideDialog.new()
	_smith_guide.name = "SmithGuideDialog"
	_smith_guide.closed.connect(_on_smith_guide_closed)
	gcenter.add_child(_smith_guide)

	# Inline toast label rendered above Studio (layer 12) so messages are never hidden behind modal!
	_studio_toast_lbl = Label.new()
	_studio_toast_lbl.name = "StudioToast"
	_studio_toast_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_studio_toast_lbl.offset_top = 56
	_studio_toast_lbl.offset_left = -260
	_studio_toast_lbl.offset_right = 260
	_studio_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_studio_toast_lbl.add_theme_font_size_override("font_size", 13)
	_studio_toast_lbl.add_theme_color_override("font_color", COL_ACCENT)
	_studio_toast_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.025, 0.02, 0.95))
	_studio_toast_lbl.add_theme_constant_override("outline_size", 3)
	_studio_toast_lbl.modulate.a = 0.0
	_studio_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_studio_toast_lbl)
	if not GameEvents.toast_message.is_connected(_on_studio_toast):
		GameEvents.toast_message.connect(_on_studio_toast)

	_set_studio_tab(true)
	close_btn.grab_focus()


func _on_studio_toast(msg: String) -> void:
	if not visible or _studio_toast_lbl == null:
		return
	_studio_toast_lbl.text = msg
	_studio_toast_lbl.modulate.a = 1.0
	_studio_toast_timer = 2.1


func _on_modular_loadout_applied(cat: String, loadout: Dictionary, stats: Dictionary) -> void:
	if _hero_ref != null and _hero_ref.stats != null:
		_hero_ref.stats.modular_loadouts[cat] = loadout.duplicate(true)
		_hero_ref.grant_reward(45, 0, {}, "craft")
	GameEvents.modular_loadout_applied.emit(cat, loadout, stats)
	_on_close()


func _set_studio_tab(use_3d: bool) -> void:
	if _modular_outfitter != null:
		_modular_outfitter.visible = use_3d
	if _cols_2d != null:
		_cols_2d.visible = not use_3d
	# Hide 2D-only top bar controls when on the 3D Outfitter tab so dropdowns never appear disconnected!
	for ctrl in [_name_edit, _cat_opt, _template_opt, _saved_opt, _save_btn, _fab_btn]:
		if ctrl != null:
			ctrl.visible = not use_3d
	if _mode_3d_btn != null:
		_mode_3d_btn.add_theme_stylebox_override("normal", _make_style(COL_ACCENT if use_3d else COL_RAISED, COL_ACCENT if use_3d else COL_HAIRLINE, 5, 8, 4))
		_mode_3d_btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if use_3d else COL_INK)
	if _mode_2d_btn != null:
		_mode_2d_btn.add_theme_stylebox_override("normal", _make_style(COL_ACCENT if not use_3d else COL_RAISED, COL_ACCENT if not use_3d else COL_HAIRLINE, 5, 8, 4))
		_mode_2d_btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if not use_3d else COL_INK)


func _on_smith_guide_closed(seen_stage_ids: PackedStringArray) -> void:
	if _guide_backdrop != null:
		_guide_backdrop.visible = false
	if _hero_ref != null and _hero_ref.stats != null:
		var added: bool = false
		for sid in seen_stage_ids:
			if not _hero_ref.stats.seen_studio_guides.has(sid):
				_hero_ref.stats.seen_studio_guides.append(sid)
				added = true
		if added:
			_hero_ref.commit_hero_progress()


func _build_3d_preview(parent_v: VBoxContainer) -> void:
	var vpc := SubViewportContainer.new()
	vpc.custom_minimum_size = Vector2(246, 210)
	vpc.stretch = true
	vpc.gui_input.connect(_on_preview_input)
	parent_v.add_child(vpc)

	_preview_vp = SubViewport.new()
	_preview_vp.size = Vector2i(246, 210)
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = false
	_preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vpc.add_child(_preview_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.065, 0.060, 0.056)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.62, 0.68)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	_preview_vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.72)
	sun.light_energy = 2.0
	_preview_vp.add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15.0, 145.0, 0.0)
	rim.light_color = Color(0.45, 0.74, 1.0)
	rim.light_energy = 0.8
	_preview_vp.add_child(rim)

	_preview_pivot = Node3D.new()
	_preview_vp.add_child(_preview_pivot)

	_preview_mesh_inst = MeshInstance3D.new()
	_preview_pivot.add_child(_preview_mesh_inst)

	_preview_cam = Camera3D.new()
	_preview_cam.current = true
	_preview_cam.fov = 42.0
	_preview_vp.add_child(_preview_cam)
	_update_preview_cam()


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_orbit_dragging = mb.pressed
			if mb.pressed:
				_auto_spin = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_dist = maxf(0.25, _orbit_dist * 0.88)
			_update_preview_cam()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_dist = minf(16.0, _orbit_dist * 1.12)
			_update_preview_cam()
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm := event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.012
		_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.012, -1.25, 1.25)
		_update_preview_cam()


func _update_preview_cam() -> void:
	if _preview_cam == null:
		return
	var pos := Vector3(
		cos(_orbit_pitch) * sin(_orbit_yaw) * _orbit_dist,
		-sin(_orbit_pitch) * _orbit_dist,
		cos(_orbit_pitch) * cos(_orbit_yaw) * _orbit_dist
	)
	_preview_cam.position = pos
	_preview_cam.look_at(Vector3.ZERO, Vector3.UP)


func _process(delta: float) -> void:
	if visible and _auto_spin and _preview_pivot != null:
		_preview_pivot.rotation.y += delta * 0.55
	if _studio_toast_timer > 0.0 and _studio_toast_lbl != null:
		_studio_toast_timer = maxf(0.0, _studio_toast_timer - delta)
		if _studio_toast_timer < 0.45:
			_studio_toast_lbl.modulate.a = clampf(_studio_toast_timer / 0.45, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("open_studio"):
		if _guide_backdrop != null and _guide_backdrop.visible:
			_on_smith_guide_closed(PackedStringArray())
		else:
			_on_close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_BRACKETRIGHT:
			_step_z(1)
		elif kc == KEY_BRACKETLEFT:
			_step_z(-1)
		elif kc == KEY_R and not _name_edit.has_focus():
			_rotate_stamp()


func _set_tool(tid: int) -> void:
	var tkey: String = ["paint", "box_fill", "wire", "dropper"][clampi(tid, 0, 3)]
	if not StudioTechTree.is_unlocked("tool", tkey, _effective_eng_level(), sandbox_free_materials):
		GameEvents.toast_message.emit("Unlocks at Eng Lvl %d" % StudioTechTree.required_level("tool", tkey))
		return
	_canvas.active_tool = tid as SliceCanvas.Tool
	for i in _tool_buttons.size():
		var active: bool = (i == tid)
		_tool_buttons[i].add_theme_stylebox_override("normal", _make_style(COL_ACCENT if active else COL_RAISED, COL_ACCENT if active else COL_HAIRLINE, 5, 8, 4))
		_tool_buttons[i].add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if active else COL_INK)


func _set_shape(sidx: int) -> void:
	if not StudioTechTree.is_unlocked("shape", sidx, _effective_eng_level(), sandbox_free_materials):
		GameEvents.toast_message.emit("Shape unlocks at Eng Lvl %d" % StudioTechTree.required_level("shape", sidx))
		return
	_canvas.active_shape = sidx
	for i in _shape_buttons.size():
		var active: bool = (i == sidx)
		_shape_buttons[i].add_theme_stylebox_override("normal", _make_style(Color(0.20, 0.17, 0.12) if active else COL_RAISED, COL_ACCENT if active else COL_HAIRLINE, 5, 8, 4))


func _set_material(midx: int) -> void:
	var chk: Dictionary = StudioTechTree.check_unlock("material", midx, _effective_eng_level(), _discovered_materials(), sandbox_free_materials)
	if not bool(chk["ok"]):
		GameEvents.toast_message.emit(str(chk["reason"]))
		return
	_canvas.active_mat = midx
	for i in _mat_buttons.size():
		var mcol: Color = VoxelBlueprintData.MATERIALS[i]["color"]
		var active: bool = (i == midx)
		_mat_buttons[i].add_theme_stylebox_override("normal", _make_style(mcol, COL_ACCENT if active else COL_HAIRLINE, 4, 2, 2))


func _refresh_tech_locks() -> void:
	var eng: int = _effective_eng_level()
	var disc: PackedStringArray = _discovered_materials()
	if _cat_opt != null:
		for i in _cat_opt.item_count:
			var cid: String = str(_cat_opt.get_item_metadata(i))
			var base_lbl: String = str(VoxelBlueprintData.CATEGORY_SPECS[cid]["label"])
			var ok: bool = StudioTechTree.is_unlocked("category", cid, eng, sandbox_free_materials)
			_cat_opt.set_item_text(i, base_lbl if ok else "%s [Lvl %d]" % [base_lbl, StudioTechTree.required_level("category", cid)])
	if _template_opt != null:
		var tpls: Array[Dictionary] = VoxelBlueprintData.get_template_ids()
		for i in mini(_template_opt.item_count, tpls.size()):
			var tid: String = str(tpls[i]["id"])
			var tlbl: String = str(tpls[i]["label"])
			var tchk: Dictionary = StudioTechTree.check_unlock("template", tid, eng, disc, sandbox_free_materials)
			_template_opt.set_item_text(i, tlbl if bool(tchk["ok"]) else "%s [L%d]" % [tlbl, int(tchk["req_level"])])
	for i in _shape_buttons.size():
		var base_s: String = VoxelBlueprintData.SHAPE_NAMES[i]
		var ok_s: bool = StudioTechTree.is_unlocked("shape", i, eng, sandbox_free_materials)
		_shape_buttons[i].text = base_s if ok_s else "%s [L%d]" % [base_s, StudioTechTree.required_level("shape", i)]
		_shape_buttons[i].modulate.a = 1.0 if ok_s else 0.55
	for i in _mat_buttons.size():
		var minfo: Dictionary = VoxelBlueprintData.MATERIALS[i]
		var mchk: Dictionary = StudioTechTree.check_unlock("material", i, eng, disc, sandbox_free_materials)
		var ok_m: bool = bool(mchk["ok"])
		_mat_buttons[i].tooltip_text = str(minfo["name"]) if ok_m else "%s (%s)" % [str(minfo["name"]), str(mchk["reason"])]
		_mat_buttons[i].modulate.a = 1.0 if ok_m else 0.40
	var tool_keys: Array[String] = ["paint", "box_fill", "wire", "dropper"]
	var tool_labels: Array[String] = ["Paint", "Box fill", "Wire", "Dropper"]
	for i in _tool_buttons.size():
		var ok_t: bool = StudioTechTree.is_unlocked("tool", tool_keys[i], eng, sandbox_free_materials)
		_tool_buttons[i].text = tool_labels[i] if ok_t else "%s [L%d]" % [tool_labels[i], StudioTechTree.required_level("tool", tool_keys[i])]
		_tool_buttons[i].modulate.a = 1.0 if ok_t else 0.55
	if _mirror_btn != null:
		var ok_mx: bool = StudioTechTree.is_unlocked("tool", "mirror_x", eng, sandbox_free_materials)
		_mirror_btn.modulate.a = 1.0 if ok_mx else 0.55
	for ck in _core_buttons.keys():
		if ck == "":
			continue
		var cinfo: Dictionary = VoxelBlueprintData.CORE_CATALOG[ck]
		var cchk: Dictionary = StudioTechTree.check_unlock("core", ck, eng, disc, sandbox_free_materials)
		var ok_c: bool = bool(cchk["ok"])
		if ok_c:
			_core_buttons[ck].text = "[%s] %s" % [str(cinfo["short"]), str(cinfo["label"])]
		elif str(cchk["missing_material"]) != "":
			_core_buttons[ck].text = "[Find %s] %s" % [str(cchk["missing_material"]).capitalize(), str(cinfo["label"])]
		else:
			_core_buttons[ck].text = "[L%d] %s" % [int(cchk["req_level"]), str(cinfo["label"])]
		_core_buttons[ck].modulate.a = 1.0 if ok_c else 0.55


func _rotate_stamp() -> void:
	_canvas.active_rot = (_canvas.active_rot + 1) % 4
	_rot_btn.text = "Rot (R): %d°" % (_canvas.active_rot * 90)


func _step_z(delta_z: int) -> void:
	_canvas.active_z = clampi(_canvas.active_z + delta_z, 0, blueprint.grid_size.z - 1)
	_z_label.text = "Z %d/%d" % [_canvas.active_z, blueprint.grid_size.z - 1]
	_canvas.queue_redraw()


func _on_eyedropped(shape: int, mat: int, rot: int, core: String) -> void:
	_set_shape(shape)
	_set_material(mat)
	_canvas.active_rot = rot
	_rot_btn.text = "Rot (R): %d°" % (rot * 90)
	_select_core(core)
	_set_tool(0)


func _on_hover_cell(cell: Vector3i, valid: bool) -> void:
	if valid:
		_hover_lbl.text = "Cell (%d, %d, %d)  ·  LMB paint  ·  RMB erase  ·  [ / ] layer" % [cell.x, cell.y, cell.z]
	else:
		_hover_lbl.text = "LMB paint · RMB erase · Wire tool links cores · [ / ] change layer"


func _refresh_category_cores() -> void:
	for c in _cores_box.get_children():
		c.queue_free()
	_core_buttons.clear()

	var none_btn := _make_btn("None (structural plate)")
	none_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	none_btn.pressed.connect(func() -> void: _select_core(""))
	_cores_box.add_child(none_btn)
	_core_buttons[""] = none_btn

	for cid in VoxelBlueprintData.get_cores_for_category(blueprint.category):
		var cinfo: Dictionary = VoxelBlueprintData.CORE_CATALOG[cid]
		var btn := _make_btn("[%s] %s" % [str(cinfo["short"]), str(cinfo["label"])])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var core_key: String = str(cid)
		btn.pressed.connect(func() -> void: _select_core(core_key))
		_cores_box.add_child(btn)
		_core_buttons[core_key] = btn
	_select_core("")


func _select_core(core_id: String) -> void:
	if core_id != "":
		var cchk: Dictionary = StudioTechTree.check_unlock("core", core_id, _effective_eng_level(), _discovered_materials(), sandbox_free_materials)
		if not bool(cchk["ok"]):
			GameEvents.toast_message.emit(str(cchk["reason"]))
			return
	_canvas.active_core = core_id
	for k in _core_buttons.keys():
		var active: bool = (k == core_id)
		_core_buttons[k].add_theme_stylebox_override("normal", _make_style(Color(0.20, 0.16, 0.10) if active else COL_RAISED, COL_ACCENT if active else COL_HAIRLINE, 5, 8, 4))


func _on_category_selected(idx: int) -> void:
	var cat_id: String = str(_cat_opt.get_item_metadata(idx))
	if not StudioTechTree.is_unlocked("category", cat_id, _effective_eng_level(), sandbox_free_materials):
		GameEvents.toast_message.emit("%s unlocks at Eng Lvl %d" % [cat_id.capitalize(), StudioTechTree.required_level("category", cat_id)])
		return
	blueprint.configure_category(cat_id, true)
	blueprint.name = "Custom %s" % str(VoxelBlueprintData.CATEGORY_SPECS[cat_id]["label"])
	_name_edit.text = blueprint.name
	_canvas.active_z = blueprint.grid_size.z / 2
	_canvas.set_blueprint(blueprint)
	_refresh_category_cores()
	_refresh_tech_locks()
	_refresh_canvas_and_preview()


func _on_load_template(idx: int) -> void:
	var tid: String = str(_template_opt.get_item_metadata(idx))
	var tchk: Dictionary = StudioTechTree.check_unlock("template", tid, _effective_eng_level(), _discovered_materials(), sandbox_free_materials)
	if not bool(tchk["ok"]):
		GameEvents.toast_message.emit(str(tchk["reason"]))
		return
	blueprint = VoxelBlueprintData.create_template(tid)
	_name_edit.text = blueprint.name
	for i in _cat_opt.item_count:
		if str(_cat_opt.get_item_metadata(i)) == blueprint.category:
			_cat_opt.select(i)
			break
	_canvas.active_z = blueprint.grid_size.z / 2
	_canvas.set_blueprint(blueprint)
	_refresh_category_cores()
	_refresh_canvas_and_preview()


func _refresh_saved_list() -> void:
	if _saved_opt == null or HolonetNet == null:
		return
	_saved_blueprints = HolonetNet.get_blueprints()
	_saved_opt.clear()
	_saved_opt.add_item("Saved (%d)" % _saved_blueprints.size())
	for bp_var in _saved_blueprints:
		var d: Dictionary = bp_var
		_saved_opt.add_item(str(d.get("name", "Blueprint")))


func _on_load_saved(idx: int) -> void:
	if idx <= 0 or idx - 1 >= _saved_blueprints.size():
		return
	var d: Dictionary = _saved_blueprints[idx - 1]
	blueprint = VoxelBlueprintData.from_dict(d)
	_name_edit.text = blueprint.name
	for i in _cat_opt.item_count:
		if str(_cat_opt.get_item_metadata(i)) == blueprint.category:
			_cat_opt.select(i)
			break
	_canvas.active_z = blueprint.grid_size.z / 2
	_canvas.set_blueprint(blueprint)
	_refresh_category_cores()
	_refresh_canvas_and_preview()


func _refresh_canvas_and_preview() -> void:
	_z_label.text = "Z %d/%d" % [_canvas.active_z, blueprint.grid_size.z - 1]
	_canvas.queue_redraw()

	var mres: Dictionary = VoxelPlateMesher.build_mesh(blueprint)
	_preview_mesh_inst.mesh = mres["mesh"]
	var b: AABB = mres["bounds"]
	var radius: float = maxf(0.16, b.size.length() * 0.58)
	_orbit_dist = clampf(radius * 2.15, 0.35, 14.0)
	_update_preview_cam()

	var saved_pct: int = 0
	var naive: int = int(mres["naive_triangle_count"])
	var actual: int = int(mres["triangle_count"])
	if naive > 0:
		saved_pct = maxi(0, int(round((1.0 - float(actual) / float(naive)) * 100.0)))
	_tri_lbl.text = "Mesh: %d tris (-%d%% vs naive) · %d surf" % [actual, saved_pct, int(mres["surface_count"])]

	_last_stats = CoreGraphSolver.solve(blueprint, _hero_int_stat())
	if _checklist_lbl != null:
		var cl_lines: PackedStringArray = []
		for item in (_last_stats.get("checklist", []) as Array):
			var mark: String = "[OK]" if bool(item["ok"]) else "[MISSING]"
			cl_lines.append("%s %s" % [mark, str(item["label"])])
		_checklist_lbl.text = "\n".join(cl_lines) if not cl_lines.is_empty() else "Ready"
	if _quality_lbl != null:
		var q_str: String = str(_last_stats.get("quality_rating", "Standard"))
		var q_mult: float = float(_last_stats.get("quality_mult", 1.0))
		_quality_lbl.text = "Quality: %s (x%.2f)" % [q_str, q_mult]
		_quality_lbl.add_theme_color_override("font_color", COL_WARN if q_str == "Incomplete" else COL_ACCENT)
	var lines: PackedStringArray = [
		"Mass: %.1f kg   Voxels: %d" % [float(_last_stats["mass_kg"]), int(_last_stats["voxel_count"])],
		"Power: %d W gen / %d W draw" % [int(_last_stats["power_gen"]), int(_last_stats["power_draw"])],
		"Cooling: %d" % int(_last_stats["cooling"]),
	]
	if str(_last_stats["weapon_kind"]) != "none":
		lines.append("Weapon: %s · %.0f DPS · %.0f m/s · +%d%% crit" % [str(_last_stats["weapon_kind"]).capitalize(), float(_last_stats["dps"]), float(_last_stats.get("bolt_speed", 46.0)), int(round(float(_last_stats["crit_bonus"]) * 100.0))])
	if blueprint.category == "grenade":
		lines.append("Grenade: %s · %.0f dmg · %.1fm · %s" % [str(_last_stats.get("grenade_kind", "thermal")).to_upper(), float(_last_stats.get("blast_damage", 0.0)), float(_last_stats.get("blast_radius", 8.0)), "Impact" if bool(_last_stats.get("impact_fuse", false)) else "Timed"])
	if blueprint.category == "armor":
		lines.append("Armor bonus: +%.0f HP" % float(_last_stats["armor_hp_bonus"]))
	var chips: PackedStringArray = _last_stats["hud_chips"]
	if not chips.is_empty():
		lines.append("HUD chips: %s" % ", ".join(chips))
	var gadgets: PackedStringArray = _last_stats["armor_gadgets"]
	if not gadgets.is_empty():
		lines.append("Gadgets: %s" % ", ".join(gadgets))
	if int(_last_stats["machine_tier"]) > 0:
		lines.append("Fabricator tier: %d" % int(_last_stats["machine_tier"]))
	if int(_last_stats["ship_thrust"]) > 0 or int(_last_stats["ship_firepower"]) > 0:
		lines.append("Ship: %d thrust · %d firepower" % [int(_last_stats["ship_thrust"]), int(_last_stats["ship_firepower"])])
	_stats_lbl.text = "\n".join(lines)

	var warns: PackedStringArray = _last_stats["warnings"]
	_warn_lbl.visible = not warns.is_empty()
	_warn_lbl.text = "\n".join(warns)

	var rec: Dictionary = _last_stats["recipe"]
	if _hero_ref != null and _hero_ref.stats != null and not sandbox_free_materials:
		rec = _hero_ref.stats.scaled_recipe(rec)
	var res_inv: Dictionary = _hero_ref.stats.resources if (_hero_ref != null and _hero_ref.stats != null) else {}
	var r_parts: PackedStringArray = []
	for k in ["durasteel", "beskar", "kyber", "circuits", "tibanna"]:
		var amt: int = int(rec.get(k, 0))
		if amt > 0:
			var have: int = int(res_inv.get(k, 0))
			var col_hex: String = "#6ee088" if (sandbox_free_materials or have >= amt) else "#f26450"
			var mark: String = "OK" if (sandbox_free_materials or have >= amt) else "NEED"
			r_parts.append("[color=%s]%s: %d (have %d) [%s][/color]" % [col_hex, k.capitalize(), amt, have, mark])
	_recipe_lbl.text = " · ".join(r_parts) if not r_parts.is_empty() else "Empty"
	if _stock_lbl != null:
		var cr_val: int = _hero_ref.stats.credits if (_hero_ref != null and _hero_ref.stats != null) else 0
		_stock_lbl.text = "Durasteel %d · Circuits %d · Tibanna %d · Beskar %d · Kyber %d · %d cr" % [
			int(res_inv.get("durasteel", 0)),
			int(res_inv.get("circuits", 0)),
			int(res_inv.get("tibanna", 0)),
			int(res_inv.get("beskar", 0)),
			int(res_inv.get("kyber", 0)),
			cr_val,
		]


func _on_save_blueprint() -> void:
	var d: Dictionary = blueprint.to_dict()
	if HolonetNet != null:
		HolonetNet.save_blueprint(d)
	_refresh_saved_list()
	GameEvents.toast_message.emit("Saved blueprint '%s'" % blueprint.name)


func _on_fabricate_equip() -> void:
	if not sandbox_free_materials and _hero_ref != null and _hero_ref.stats != null:
		var eng: int = _effective_eng_level()
		if not StudioTechTree.is_unlocked("category", blueprint.category, eng, false):
			GameEvents.toast_message.emit("Requires Eng Lvl %d" % StudioTechTree.required_level("category", blueprint.category))
			return
		if not bool(_last_stats.get("design_valid", true)):
			var warns_arr: PackedStringArray = _last_stats.get("warnings", PackedStringArray())
			GameEvents.toast_message.emit(warns_arr[0] if not warns_arr.is_empty() else "Design incomplete — check checklist")
			return
		var cost: Dictionary = _hero_ref.stats.scaled_recipe(_last_stats["recipe"])
		if not _hero_ref.stats.consume_resources(cost):
			GameEvents.toast_message.emit("Not enough materials — loot salvage crates")
			return
	var d: Dictionary = blueprint.to_dict()
	if HolonetNet != null:
		HolonetNet.save_blueprint(d)
	_refresh_saved_list()
	if _hero_ref != null:
		_hero_ref.grant_reward(45, 0, {}, "craft")
	fabricate_requested.emit(d, _last_stats)
	GameEvents.blueprint_equipped.emit(blueprint.category, d, _last_stats)
	_on_close()


func _sync_preview_update_modes(active: bool) -> void:
	if _preview_vp != null:
		_preview_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _modular_outfitter != null and _modular_outfitter.has_method("set_preview_active"):
		_modular_outfitter.set_preview_active(active)


func _on_close() -> void:
	visible = false
	_sync_preview_update_modes(false)
	studio_closed.emit()
