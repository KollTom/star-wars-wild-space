class_name ModularOutfitter
extends Control

# /unslop Interactive 3D Modular Outfitter Studio.
# Shows a real 3D turntable preview of unlockable Weapons, Ships, Vehicles, Armor, Helmets & Droids.
# Selecting any upgrade part triggers a satisfying magnetic SNAP-IN animation with weld-spark flash!

signal loadout_applied(category: String, loadout_dict: Dictionary, computed_stats: Dictionary)

const COL_PANEL := FrontierTheme.COL_SURFACE
const COL_RAISED := FrontierTheme.COL_SURFACE_RAISED
const COL_HAIRLINE := FrontierTheme.COL_BRASS_DIM
const COL_INK := FrontierTheme.COL_INK
const COL_MUTED := FrontierTheme.COL_INK_MUTED
const COL_ACCENT := FrontierTheme.COL_BRASS

var active_category: String = "weapon"
var active_template_id: String = "dl44_pistol"
var equipped_parts: Dictionary = {}
var sandbox_mode: bool = false
var _hero_ref: HeroController

var _cat_btns: Dictionary = {}
var _tpl_box: VBoxContainer
var _slots_box: VBoxContainer
var _stats_lbl: Label
var _hover_desc_lbl: Label
var _recipe_lbl: RichTextLabel
var _stock_lbl: Label
var _lock_lbl: Label
var _apply_btn: Button
var _preview_vp: SubViewport
var _preview_pivot: Node3D
var _base_mesh_node: Node3D
var _attached_part_nodes: Dictionary = {}
var _preview_cam: Camera3D
var _orbit_yaw: float = 2.55
var _orbit_pitch: float = -0.22
var _orbit_dist: float = 1.4
var _orbit_drag: bool = false
var _auto_spin: bool = true
var _snap_count: int = 0


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_ui()
	if GameEvents != null and not GameEvents.resources_changed.is_connected(_on_resources_changed):
		GameEvents.resources_changed.connect(_on_resources_changed)
	select_category("weapon")


func _on_resources_changed(_res: Dictionary, _cr: int) -> void:
	if visible:
		_refresh_slots_and_stats()


func set_hero(hero: HeroController) -> void:
	_hero_ref = hero
	refresh_from_hero()


func refresh_from_hero() -> void:
	select_category(active_category)


func set_sandbox(on: bool) -> void:
	sandbox_mode = on
	_refresh_all()


func _effective_eng_level() -> int:
	if _hero_ref != null and _hero_ref.stats != null:
		return int(_hero_ref.stats.get_derived()["effective_eng_level"])
	return 1


func _is_unlocked(req_level: int) -> bool:
	if sandbox_mode:
		return true
	if GameSettings != null and GameSettings.dev_mode and GameSettings.dev_unlock_all:
		return true
	return _effective_eng_level() >= req_level


func _owns_template(cat: String, tid: String) -> bool:
	if sandbox_mode:
		return true
	if GameSettings != null and GameSettings.is_dev_unlock_active():
		return true
	if _hero_ref == null or _hero_ref.stats == null:
		return true
	return _hero_ref.stats.owns_studio_template(cat, tid)


func can_apply_current() -> Dictionary:
	if not _owns_template(active_category, active_template_id):
		if active_category == "ship":
			return {"ok": false, "reason": "Not owned — purchase this starship at the Shipyard Broker or earn via missions."}
		if active_category == "vehicle":
			return {"ok": false, "reason": "Not owned — purchase this speeder at the Shipyard Broker or earn via missions."}
		return {"ok": false, "reason": "Schematic locked — earn this Fabrication Schematic from missions, vendors, or exploration."}
	var tpl: Dictionary = ModularCatalog.get_template(active_category, active_template_id)
	var max_req: int = int(tpl.get("req_level", 1))
	for hp in (tpl.get("hardpoints", []) as Array):
		var cid: String = str(equipped_parts.get(str(hp["slot"]), ""))
		if cid == "":
			continue
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == cid:
				max_req = maxi(max_req, int(opt.get("req_level", 1)))
				break
	if not _is_unlocked(max_req):
		return {"ok": false, "reason": "Preview only — requires Eng Lvl %d (or Dev Mode unlock)." % max_req}
	return {"ok": true, "reason": ""}


func _make_style(bg: Color, border: Color = COL_HAIRLINE, rad: int = 6, pad_x: int = 8, pad_y: int = 6) -> StyleBoxTexture:
	var _unused_r: int = rad
	return FrontierTheme.panel_style(border.r > 0.72 and border.a > 0.6, pad_x, pad_y, bg)


func _build_ui() -> void:
	theme = FrontierTheme.build_global_theme()
	var cols := HBoxContainer.new()
	cols.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 8)
	add_child(cols)

	# LEFT DOCK: Categories & Unlockable Base Templates
	var left_p := PanelContainer.new()
	left_p.custom_minimum_size = Vector2(218, 0)
	left_p.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 10, 10))
	cols.add_child(left_p)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_p.add_child(ls)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 8)
	ls.add_child(lv)

	var cl := Label.new()
	cl.text = "Categories"
	cl.add_theme_font_size_override("font_size", 11)
	cl.add_theme_color_override("font_color", COL_MUTED)
	lv.add_child(cl)

	var cgrid := GridContainer.new()
	cgrid.columns = 2
	cgrid.add_theme_constant_override("h_separation", 4)
	cgrid.add_theme_constant_override("v_separation", 4)
	lv.add_child(cgrid)
	for cid in ModularCatalog.CATEGORY_ORDER:
		var b := Button.new()
		b.text = str(ModularCatalog.CATEGORY_LABELS[cid])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 11)
		var cid_cap: String = str(cid)
		b.pressed.connect(func() -> void: select_category(cid_cap))
		cgrid.add_child(b)
		_cat_btns[cid_cap] = b

	var tl := Label.new()
	tl.text = "Base templates"
	tl.add_theme_font_size_override("font_size", 11)
	tl.add_theme_color_override("font_color", COL_MUTED)
	lv.add_child(tl)
	_tpl_box = VBoxContainer.new()
	_tpl_box.add_theme_constant_override("separation", 5)
	lv.add_child(_tpl_box)

	# CENTER: Big Interactive 3D Turntable SubViewport
	var center_p := PanelContainer.new()
	center_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_p.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 8, 8))
	cols.add_child(center_p)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	center_p.add_child(cv)

	var vpc := SubViewportContainer.new()
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.stretch = true
	vpc.gui_input.connect(_on_vp_input)
	cv.add_child(vpc)

	_preview_vp = SubViewport.new()
	_preview_vp.size = Vector2i(640, 480)
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = false
	_preview_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vpc.add_child(_preview_vp)
	_build_3d_stage()

	var hint := Label.new()
	hint.text = "Drag to orbit 3D preview · Scroll to zoom · Click any upgrade on the right to snap it on!"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", COL_MUTED)
	cv.add_child(hint)

	# RIGHT DOCK: Upgrade Hardpoints (scroll) + Pinned Specs & Apply Button
	var right_p := PanelContainer.new()
	right_p.custom_minimum_size = Vector2(256, 0)
	right_p.add_theme_stylebox_override("panel", _make_style(COL_PANEL, COL_HAIRLINE, 8, 10, 10))
	cols.add_child(right_p)
	var right_outer := VBoxContainer.new()
	right_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_outer.add_theme_constant_override("separation", 6)
	right_p.add_child(right_outer)

	var rs := ScrollContainer.new()
	rs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_outer.add_child(rs)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 5)
	rs.add_child(rv)

	var sl := Label.new()
	sl.text = "Hardpoint upgrades"
	sl.add_theme_font_size_override("font_size", 11)
	sl.add_theme_color_override("font_color", COL_MUTED)
	rv.add_child(sl)
	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 4)
	rv.add_child(_slots_box)

	var stl := Label.new()
	stl.text = "Final specs"
	stl.add_theme_font_size_override("font_size", 11)
	stl.add_theme_color_override("font_color", COL_MUTED)
	right_outer.add_child(stl)

	# Style the hover tooltip popup to match Final specs box, with higher transparency
	var t_panel := StyleBoxFlat.new()
	t_panel.bg_color = Color(0.06, 0.08, 0.12, 0.72)
	t_panel.border_color = COL_HAIRLINE
	t_panel.set_border_width_all(1)
	t_panel.set_corner_radius_all(5)
	t_panel.content_margin_left = 10
	t_panel.content_margin_right = 10
	t_panel.content_margin_top = 7
	t_panel.content_margin_bottom = 7
	if theme == null:
		theme = Theme.new()
	theme.set_stylebox("panel", "TooltipPanel", t_panel)
	theme.set_color("font_color", "TooltipLabel", COL_INK)
	theme.set_font_size("font_size", "TooltipLabel", 11)

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 11)
	_stats_lbl.add_theme_color_override("font_color", COL_INK)
	right_outer.add_child(_stats_lbl)

	_recipe_lbl = RichTextLabel.new()
	_recipe_lbl.name = "MaterialsNeededList"
	_recipe_lbl.bbcode_enabled = true
	_recipe_lbl.fit_content = true
	_recipe_lbl.scroll_active = false
	_recipe_lbl.add_theme_font_size_override("normal_font_size", 11)
	_recipe_lbl.add_theme_color_override("default_color", COL_INK)
	right_outer.add_child(_recipe_lbl)

	var stkl_h := Label.new()
	stkl_h.text = "Your materials"
	stkl_h.add_theme_font_size_override("font_size", 11)
	stkl_h.add_theme_color_override("font_color", COL_MUTED)
	right_outer.add_child(stkl_h)

	_stock_lbl = Label.new()
	_stock_lbl.name = "MaterialsAvailableList"
	_stock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stock_lbl.add_theme_font_size_override("font_size", 11)
	_stock_lbl.add_theme_color_override("font_color", COL_MUTED)
	right_outer.add_child(_stock_lbl)

	_lock_lbl = Label.new()
	_lock_lbl.name = "OutfitterLockBanner"
	_lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_lbl.add_theme_font_size_override("font_size", 11)
	_lock_lbl.add_theme_color_override("font_color", Color(0.95, 0.44, 0.30))
	_lock_lbl.visible = false
	right_outer.add_child(_lock_lbl)

	_apply_btn = Button.new()
	_apply_btn.text = "Build & Equip"
	_apply_btn.custom_minimum_size = Vector2(0, 34)
	_apply_btn.add_theme_stylebox_override("normal", _make_style(COL_ACCENT, COL_ACCENT, 6, 10, 6))
	_apply_btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04))
	_apply_btn.pressed.connect(_on_apply_pressed)
	right_outer.add_child(_apply_btn)


func _build_3d_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.14, 0.15, 0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.72, 0.78)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	_preview_vp.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	key.light_color = Color(1.0, 0.90, 0.76)
	key.light_energy = 2.4
	_preview_vp.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18.0, 145.0, 0.0)
	rim.light_color = Color(0.45, 0.82, 1.0)
	rim.light_energy = 1.6
	_preview_vp.add_child(rim)

	# Subtle turntable ring under the previewed item
	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.0
	pm.bottom_radius = 1.05
	pm.height = 0.03
	pm.radial_segments = 32
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.20, 0.21, 0.24)
	pmat.metallic = 0.45
	pmat.roughness = 0.62
	pm.material = pmat
	plinth.mesh = pm
	plinth.name = "TurntablePlinth"
	plinth.position = Vector3(0.0, -0.35, 0.0)
	_preview_vp.add_child(plinth)

	_preview_pivot = Node3D.new()
	_preview_vp.add_child(_preview_pivot)

	_preview_cam = Camera3D.new()
	_preview_cam.current = true
	_preview_cam.fov = 40.0
	_preview_vp.add_child(_preview_cam)
	_update_cam()


func _update_cam() -> void:
	if _preview_cam == null:
		return
	_preview_cam.position = Vector3(
		cos(_orbit_pitch) * sin(_orbit_yaw) * _orbit_dist,
		-sin(_orbit_pitch) * _orbit_dist,
		cos(_orbit_pitch) * cos(_orbit_yaw) * _orbit_dist
	)
	_preview_cam.look_at(Vector3.ZERO, Vector3.UP)


func _on_vp_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_orbit_drag = mb.pressed
			if mb.pressed:
				_auto_spin = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_orbit_dist = maxf(0.45, _orbit_dist * 0.88)
			_update_cam()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_orbit_dist = minf(28.0, _orbit_dist * 1.12)
			_update_cam()
	elif event is InputEventMouseMotion and _orbit_drag:
		var mm := event as InputEventMouseMotion
		_orbit_yaw -= mm.relative.x * 0.012
		_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.012, -1.2, 1.2)
		_update_cam()


func _process(delta: float) -> void:
	if visible and _auto_spin and _preview_pivot != null:
		_preview_pivot.rotation.y += delta * 0.42


func _load_saved_parts_for(cat: String, tid: String) -> Dictionary:
	if _hero_ref == null or _hero_ref.stats == null:
		return {}
	var key: String = "%s:%s" % [cat, tid]
	var cfg: Variant = _hero_ref.stats.modular_template_configs.get(key, {})
	if cfg is Dictionary and not (cfg as Dictionary).is_empty():
		return (cfg as Dictionary).duplicate(true)
	var ml: Variant = _hero_ref.stats.modular_loadouts.get(cat, {})
	if ml is Dictionary and str((ml as Dictionary).get("template_id", "")) == tid:
		var mp: Variant = (ml as Dictionary).get("parts", {})
		if mp is Dictionary and not (mp as Dictionary).is_empty():
			return (mp as Dictionary).duplicate(true)
	if cat in ["weapon", "helmet", "armor", "grenade"]:
		var eq: Variant = _hero_ref.stats.equipped_gear.get("saber" if tid == "exile_saber" else cat, {})
		if eq is Dictionary and (eq as Dictionary).has("modular_loadout"):
			var eml: Dictionary = (eq as Dictionary)["modular_loadout"]
			if str(eml.get("template_id", "")) == tid:
				return (eml.get("parts", {}) as Dictionary).duplicate(true)
	return {}


func _is_vehicle_part_owned(cat: String, tid: String, slot: String, part_id: String) -> bool:
	if not (cat in ["ship", "vehicle"]):
		return false
	var tpl: Dictionary = ModularCatalog.get_template(cat, tid)
	for hp in (tpl.get("hardpoints", []) as Array):
		if str(hp["slot"]) != slot:
			continue
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == part_id:
				var c: Dictionary = opt.get("cost", {})
				if c.is_empty():
					return true
				break
	if _hero_ref == null or _hero_ref.stats == null:
		return false
	return bool(_hero_ref.stats.purchased_vehicle_upgrades.get("%s:%s:%s:%s" % [cat, tid, slot, part_id], false))


func _compute_incremental_cost(cat: String, tid: String, parts: Dictionary, full_stats: Dictionary) -> Dictionary:
	if not (cat in ["ship", "vehicle"]):
		return (full_stats.get("recipe", {}) as Dictionary).duplicate(true)
	var inc: Dictionary = {}
	var tpl: Dictionary = ModularCatalog.get_template(cat, tid)
	for hp in (tpl.get("hardpoints", []) as Array):
		var slot: String = str(hp["slot"])
		var opts: Array = hp.get("options", [])
		if opts.is_empty():
			continue
		var chosen: String = str(parts.get(slot, str((opts[0] as Dictionary)["id"])))
		if _is_vehicle_part_owned(cat, tid, slot, chosen):
			continue
		for opt in opts:
			if str(opt["id"]) == chosen:
				var oc: Dictionary = opt.get("cost", {})
				for rk in oc.keys():
					inc[rk] = int(inc.get(rk, 0)) + int(oc[rk])
				break
	return inc


func _apply_saved_parts_to_preview() -> void:
	if equipped_parts.is_empty():
		return
	var tpl: Dictionary = ModularCatalog.get_template(active_category, active_template_id)
	for hp in (tpl.get("hardpoints", []) as Array):
		var slot: String = str(hp["slot"])
		if not equipped_parts.has(slot):
			continue
		var pid: String = str(equipped_parts[slot])
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == pid:
				_snap_part_3d(slot, opt, hp["pos"], hp["normal"], false)
				break


func select_category(cat: String) -> void:
	active_category = cat
	var tpls: Array = ModularCatalog.get_templates(cat)
	var chosen_tid: String = str((tpls[0] as Dictionary)["id"]) if not tpls.is_empty() else ""
	if _hero_ref != null and _hero_ref.stats != null:
		var saved_tid: String = ""
		var ml: Variant = _hero_ref.stats.modular_loadouts.get(cat, {})
		if ml is Dictionary:
			saved_tid = str((ml as Dictionary).get("template_id", ""))
		if saved_tid == "" and cat in ["weapon", "helmet", "armor", "grenade"]:
			var eq: Variant = _hero_ref.stats.equipped_gear.get(cat, {})
			if eq is Dictionary and (eq as Dictionary).has("modular_loadout"):
				saved_tid = str(((eq as Dictionary)["modular_loadout"] as Dictionary).get("template_id", ""))
		if saved_tid != "":
			for t in tpls:
				if str(t["id"]) == saved_tid:
					chosen_tid = saved_tid
					break
	active_template_id = chosen_tid
	equipped_parts = _load_saved_parts_for(active_category, active_template_id)
	_orbit_dist = 14.0 if cat == "ship" else (5.8 if cat == "vehicle" else 1.25)
	if _preview_vp != null:
		var plinth := _preview_vp.get_node_or_null("TurntablePlinth") as Node3D
		if plinth != null:
			var sc: float = 5.4 if cat == "ship" else (2.2 if cat == "vehicle" else 0.45)
			plinth.scale = Vector3(sc, 1.0, sc)
			plinth.position.y = -2.2 if cat == "ship" else (-0.85 if cat == "vehicle" else -0.28)
	_rebuild_preview_model()
	_apply_saved_parts_to_preview()
	_refresh_all()


func select_template(template_id: String) -> void:
	var tpl: Dictionary = ModularCatalog.get_template(active_category, template_id)
	active_template_id = str(tpl["id"])
	equipped_parts = _load_saved_parts_for(active_category, active_template_id)
	_rebuild_preview_model()
	_apply_saved_parts_to_preview()
	_refresh_all()
	var req: int = int(tpl.get("req_level", 1))
	if not _owns_template(active_category, active_template_id):
		var tag_s: String = "not owned yet" if (active_category in ["ship", "vehicle"]) else "schematic not unlocked"
		GameEvents.toast_message.emit("Previewing %s — %s" % [str(tpl.get("name", "item")), tag_s])
	elif not _is_unlocked(req):
		GameEvents.toast_message.emit("Previewing %s — unlocks at Eng Lvl %d" % [str(tpl.get("name", "item")), req])


func attach_part(slot_id: String, part_id: String, animate: bool = true) -> bool:
	var tpl: Dictionary = ModularCatalog.get_template(active_category, active_template_id)
	for hp in (tpl.get("hardpoints", []) as Array):
		if str(hp["slot"]) != slot_id:
			continue
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == part_id:
				equipped_parts[slot_id] = part_id
				_snap_part_3d(slot_id, opt, hp["pos"], hp["normal"], animate)
				_refresh_slots_and_stats()
				var req: int = int(opt.get("req_level", 1))
				if not _is_unlocked(req):
					GameEvents.toast_message.emit("Previewing %s — unlocks at Eng Lvl %d" % [str(opt.get("label", "part")), req])
				return true
	return false


func get_snap_count() -> int:
	return _snap_count


func _rebuild_preview_model() -> void:
	if _preview_pivot == null:
		return
	for ch in _preview_pivot.get_children():
		ch.queue_free()
	_attached_part_nodes.clear()
	_base_mesh_node = ModularCatalog.build_base_preview_mesh(active_category, active_template_id)
	_preview_pivot.add_child(_base_mesh_node)
	# Auto-center & auto-frame camera distance from real combined MeshInstance3D AABB!
	var has_b: bool = false
	var min_v := Vector3.ZERO
	var max_v := Vector3.ZERO
	var root_inv: Transform3D = _base_mesh_node.transform.affine_inverse()
	for node in _base_mesh_node.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var aabb: AABB = mi.get_aabb()
		var xform: Transform3D = Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != _base_mesh_node:
			if cur is Node3D:
				xform = (cur as Node3D).transform * xform
			cur = cur.get_parent()
		xform = root_inv * xform
		for cx in 2:
			for cy in 2:
				for cz in 2:
					var pt: Vector3 = xform * Vector3(
						aabb.position.x + aabb.size.x * float(cx),
						aabb.position.y + aabb.size.y * float(cy),
						aabb.position.z + aabb.size.z * float(cz)
					)
					if not has_b:
						min_v = pt; max_v = pt; has_b = true
					else:
						min_v = min_v.min(pt); max_v = max_v.max(pt)
	if has_b:
		var ctr: Vector3 = (min_v + max_v) * 0.5
		var span: float = maxf(0.32, (max_v - min_v).length())
		_base_mesh_node.position = -ctr
		_orbit_dist = clampf(span * (2.15 if active_category == "grenade" else 1.45), 0.85 if active_category == "grenade" else 0.55, 28.0)
		if _preview_vp != null:
			var plinth := _preview_vp.get_node_or_null("TurntablePlinth") as Node3D
			if plinth != null:
				var pr: float = clampf(span * 0.36, 0.28, 7.5)
				plinth.scale = Vector3(pr, 1.0, pr)
				plinth.position.y = -(max_v.y - min_v.y) * 0.5 - 0.05
	_update_cam()


func set_preview_active(on: bool) -> void:
	if _preview_vp != null:
		_preview_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


func _snap_part_3d(slot_id: String, opt: Dictionary, target_pos: Vector3, normal: Vector3, animate: bool) -> void:
	if _attached_part_nodes.has(slot_id):
		var old_n: Node3D = _attached_part_nodes[slot_id]
		if is_instance_valid(old_n):
			old_n.queue_free()
		_attached_part_nodes.erase(slot_id)
	var style: String = str(opt.get("style", "none"))
	var attach_parent: Node3D = _base_mesh_node if (_base_mesh_node != null and is_instance_valid(_base_mesh_node)) else _preview_pivot
	if style == "none" or attach_parent == null:
		return
	var part_node: Node3D = ModularCatalog.build_part_mesh(style)
	attach_parent.add_child(part_node)
	_attached_part_nodes[slot_id] = part_node
	_snap_count += 1

	var offset_dist: float = 1.6 if active_category == "ship" else (0.95 if active_category == "vehicle" else 0.24)
	var n_dir: Vector3 = normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	if animate and is_inside_tree():
		part_node.position = target_pos + n_dir * offset_dist
		part_node.scale = Vector3(1.22, 1.22, 1.22)
		var tw := part_node.create_tween().set_parallel(true)
		tw.tween_property(part_node, "position", target_pos, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(part_node, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_spawn_snap_spark(target_pos)
		AudioDirector.play_sfx("sfoil_actuate", -4.5, 0.06, 1.25)
	else:
		part_node.position = target_pos
		part_node.scale = Vector3.ONE


func _spawn_snap_spark(local_pos: Vector3) -> void:
	var attach_parent: Node3D = _base_mesh_node if (_base_mesh_node != null and is_instance_valid(_base_mesh_node)) else _preview_pivot
	if attach_parent == null:
		return
	var flash := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05 if active_category == "weapon" else (0.09 if active_category != "ship" else 0.42)
	sm.height = sm.radius * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.78, 0.28, 0.90)
	sm.material = mat
	flash.mesh = sm
	flash.position = local_pos
	attach_parent.add_child(flash)
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3(2.8, 2.8, 2.8), 0.20)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.20)
	tw.chain().tween_callback(flash.queue_free)


func _refresh_all() -> void:
	for k in _cat_btns.keys():
		var active: bool = (k == active_category)
		FrontierTheme.apply_button(_cat_btns[k] as Button, active, 12, 5)

	for ch in _tpl_box.get_children():
		ch.queue_free()
	var eng: int = _effective_eng_level()
	for t in ModularCatalog.get_templates(active_category):
		var tid: String = str(t["id"])
		var req: int = int(t.get("req_level", 1))
		var owned_t: bool = _owns_template(active_category, tid)
		var ok: bool = owned_t and _is_unlocked(req)
		var b := Button.new()
		if not owned_t:
			var unowned_tag: String = "[Unowned]" if (active_category in ["ship", "vehicle"]) else "[No Schematic]"
			b.text = "%s %s" % [str(t["name"]), unowned_tag]
		else:
			b.text = str(t["name"]) if ok else "%s [L%d]" % [str(t["name"]), req]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 11)
		b.modulate.a = 1.0 if ok else (0.50 if not owned_t else 0.55)
		var active_t: bool = (tid == active_template_id)
		FrontierTheme.apply_button(b, active_t, 14, 5)
		b.pressed.connect(func() -> void: select_template(tid))
		_tpl_box.add_child(b)

	_refresh_slots_and_stats()


func _refresh_slots_and_stats() -> void:
	for ch in _slots_box.get_children():
		ch.queue_free()
	var tpl: Dictionary = ModularCatalog.get_template(active_category, active_template_id)
	var eng: int = _effective_eng_level()
	for hp in (tpl.get("hardpoints", []) as Array):
		var slot: String = str(hp["slot"])
		var hl := Label.new()
		hl.text = str(hp["label"])
		hl.add_theme_font_size_override("font_size", 11)
		hl.add_theme_color_override("font_color", COL_ACCENT)
		_slots_box.add_child(hl)
		var cur_id: String = str(equipped_parts.get(slot, str(((hp["options"] as Array)[0] as Dictionary)["id"])))
		for opt in (hp["options"] as Array):
			var oid: String = str(opt["id"])
			var req: int = int(opt.get("req_level", 1))
			var ok: bool = _is_unlocked(req)
			var is_owned: bool = (active_category in ["ship", "vehicle"]) and _is_vehicle_part_owned(active_category, active_template_id, slot, oid) and not (opt.get("cost", {}) as Dictionary).is_empty()
			var b := Button.new()
			var lbl_txt: String = str(opt["label"])
			if is_owned:
				lbl_txt += " [Owned]"
			elif not ok:
				lbl_txt += " [L%d]" % req
			b.text = lbl_txt
			b.tooltip_text = ModularCatalog.get_option_description(opt)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 11)
			b.modulate.a = 1.0 if ok else 0.55
			var sel: bool = (oid == cur_id)
			FrontierTheme.apply_button(b, sel, 14, 4)
			b.pressed.connect(func() -> void: attach_part(slot, oid, true))
			_slots_box.add_child(b)

	var int_val: int = _hero_ref.stats.get_attr("int") if (_hero_ref != null and _hero_ref.stats != null) else 3
	var stats: Dictionary = ModularCatalog.compute_loadout_stats(active_category, active_template_id, equipped_parts, int_val)
	var lines: PackedStringArray = [str(stats["name"])]
	if active_category == "special":
		lines.append("Reach: %.0fm · Cooldown: %.0f%%" % [float(stats.get("grapple_reach", 32.0)), float(stats.get("cooldown_mult", 1.0)) * 100.0])
	elif active_category == "grenade":
		lines.append("Blast: %.0f dmg · %.1fm radius · %s" % [float(stats["dps"]), float(stats.get("blast_radius", 8.0)), "Impact" if bool(stats.get("impact_fuse", false)) else ("%.1fs fuse" % float(stats.get("fuse", 1.8)))])
	elif float(stats["dps"]) > 0.0:
		lines.append("DPS: %.0f  ·  Crit: +%d%%" % [float(stats["dps"]), int(round(float(stats["crit_bonus"]) * 100.0))])
		if str(stats.get("kind", "")) == "blaster":
			lines.append("Bolt speed: %.0f m/s" % float(stats.get("bolt_speed", 46.0)))
	if float(stats["hull"]) > 0.0: lines.append("Hull: %.0f  ·  Shields: %.0f" % [float(stats["hull"]), float(stats["shields"])])
	if float(stats["speed"]) > 0.0: lines.append("Speed: %.0f m/s" % float(stats["speed"]))
	if float(stats["armor_hp_bonus"]) > 0.0: lines.append("Armor bonus: +%.0f HP" % float(stats["armor_hp_bonus"]))
	if float(stats["scan_range"]) > 0.0: lines.append("Scan range: %.0f m" % float(stats["scan_range"]))
	if not (stats["hud_chips"] as PackedStringArray).is_empty(): lines.append("HUD chips: %s" % ", ".join(stats["hud_chips"]))
	if not (stats["armor_gadgets"] as PackedStringArray).is_empty(): lines.append("Gadgets: %s" % ", ".join(stats["armor_gadgets"]))
	if bool(stats["has_turret"]): lines.append("Co-op turret: Mounted")
	_stats_lbl.text = "\n".join(lines)

	var rec: Dictionary = _compute_incremental_cost(active_category, active_template_id, equipped_parts, stats)
	var res_inv: Dictionary = _hero_ref.stats.resources if (_hero_ref != null and _hero_ref.stats != null) else {}
	var rparts: PackedStringArray = []
	for k in ["durasteel", "circuits", "tibanna", "beskar", "kyber"]:
		var amt: int = int(rec.get(k, 0))
		if amt > 0:
			var have: int = int(res_inv.get(k, 0))
			var col_hex: String = "#6ee088" if (sandbox_mode or have >= amt) else "#f26450"
			var mark: String = "OK" if (sandbox_mode or have >= amt) else "NEED"
			rparts.append("[color=%s]%s: %d (have %d) [%s][/color]" % [col_hex, k.capitalize(), amt, have, mark])
	var is_veh: bool = (active_category in ["ship", "vehicle"])
	var header_tag: String = "[color=#e09b3d]Needed (Sandbox free)[/color]\n" if sandbox_mode else ("Upgrade cost (pay once):\n" if is_veh else "Needed:\n")
	var empty_msg: String = "[color=#6ee088]All selected upgrades already owned — Save is free[/color]" if is_veh else "None"
	_recipe_lbl.text = header_tag + (" · ".join(rparts) if not rparts.is_empty() else empty_msg)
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

	var max_req: int = int(tpl.get("req_level", 1))
	for hp in (tpl.get("hardpoints", []) as Array):
		var cid: String = str(equipped_parts.get(str(hp["slot"]), ""))
		if cid == "":
			continue
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == cid:
				max_req = maxi(max_req, int(opt.get("req_level", 1)))
				break
	var owned_cur: bool = _owns_template(active_category, active_template_id)
	var apply_chk: Dictionary = can_apply_current()
	var can_apply: bool = bool(apply_chk["ok"])
	if _lock_lbl != null:
		_lock_lbl.visible = not can_apply
		_lock_lbl.text = str(apply_chk["reason"])
	if _apply_btn != null:
		_apply_btn.disabled = not can_apply
		if not owned_cur:
			_apply_btn.text = "Not Owned" if (active_category in ["ship", "vehicle"]) else "Schematic Locked"
		elif not can_apply:
			_apply_btn.text = "Locked [Eng Lvl %d]" % max_req
		else:
			_apply_btn.text = "Save" if (active_category in ["ship", "vehicle"]) else "Build & Equip"


func _on_apply_pressed() -> void:
	var apply_chk: Dictionary = can_apply_current()
	if not bool(apply_chk["ok"]):
		GameEvents.toast_message.emit(str(apply_chk["reason"]))
		return
	var int_val: int = _hero_ref.stats.get_attr("int") if (_hero_ref != null and _hero_ref.stats != null) else 3
	var stats: Dictionary = ModularCatalog.compute_loadout_stats(active_category, active_template_id, equipped_parts, int_val)
	var is_veh: bool = (active_category in ["ship", "vehicle"])
	var cost: Dictionary = _compute_incremental_cost(active_category, active_template_id, equipped_parts, stats)
	var dev_free: bool = (GameSettings != null and GameSettings.is_dev_unlock_active())
	if not sandbox_mode and not dev_free and _hero_ref != null and _hero_ref.stats != null and not cost.is_empty():
		if not _hero_ref.stats.consume_resources(cost):
			GameEvents.toast_message.emit("Not enough materials — gather ore or buy at vendor")
			return
	if _hero_ref != null and _hero_ref.stats != null:
		if is_veh:
			var tpl: Dictionary = ModularCatalog.get_template(active_category, active_template_id)
			for hp in (tpl.get("hardpoints", []) as Array):
				var slot: String = str(hp["slot"])
				var opts: Array = hp.get("options", [])
				if opts.is_empty():
					continue
				var pid: String = str(equipped_parts.get(slot, str((opts[0] as Dictionary)["id"])))
				for opt in opts:
					if str(opt["id"]) == pid and not (opt.get("cost", {}) as Dictionary).is_empty():
						_hero_ref.stats.purchased_vehicle_upgrades["%s:%s:%s:%s" % [active_category, active_template_id, slot, pid]] = true
		_hero_ref.stats.modular_template_configs["%s:%s" % [active_category, active_template_id]] = equipped_parts.duplicate(true)
	var loadout := {
		"category": active_category,
		"template_id": active_template_id,
		"parts": equipped_parts.duplicate(true),
		"name": str(stats["name"]),
	}
	loadout_applied.emit(active_category, loadout, stats)
	GameEvents.toast_message.emit(("Saved upgrades for %s!" if is_veh else "Built & equipped %s!") % str(stats["name"]))
