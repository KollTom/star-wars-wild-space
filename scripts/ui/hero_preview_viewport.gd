class_name HeroPreviewViewport
extends SubViewportContainer

# Live 3D drag-to-orbit hero turntable preview (used in Main Menu Hero Creator
# and the In-World Wardrobe Mirror Locker). Renders hero_exile.glb inside a rich
# Mos Vespera Twilight Hangar / Terrace Alcove diorama with sky shader, carved
# sandstone archway, warm lanterns, canyon mesas, dust motes, and Force-gated weapon!

var _vp: SubViewport
var _world_root: Node3D
var _turntable: Node3D
var _model_root: Node3D
var _animator: HeroAnimator
var _saber: Lightsaber
var _blaster: Node3D
var _preview_helmet: Node3D
var _preview_armor: Node3D
var _preview_jetpack: Node3D
var _cam: Camera3D
var _zoom_btn: Button
var _hint_lbl: Label

var _yaw_deg: float = 166.0
var _dragging: bool = false
var _closeup: bool = false
var _has_force: bool = true
var _current_app: Dictionary = HeroAppearance.default_appearance()
var _current_equipped_gear: Dictionary = {}
var _loaded_model_path: String = ""


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(260, 320)

	_vp = SubViewport.new()
	_vp.size = Vector2i(560, 640)
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	visibility_changed.connect(_sync_vp_active)
	call_deferred("_sync_vp_active")

	_build_studio_stage()

	_zoom_btn = Button.new()
	_zoom_btn.text = "Close-up"
	_zoom_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_zoom_btn.offset_left = -92.0
	_zoom_btn.offset_top = -34.0
	_zoom_btn.offset_right = -10.0
	_zoom_btn.offset_bottom = -8.0
	_zoom_btn.add_theme_font_size_override("font_size", 11)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.08, 0.075, 0.07, 0.86)
	bs.border_color = Color(0.92, 0.87, 0.79, 0.24)
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(5)
	_zoom_btn.add_theme_stylebox_override("normal", bs)
	_zoom_btn.add_theme_stylebox_override("hover", bs)
	_zoom_btn.add_theme_color_override("font_color", Color(0.93, 0.90, 0.85))
	_zoom_btn.pressed.connect(toggle_closeup)
	add_child(_zoom_btn)

	_hint_lbl = Label.new()
	_hint_lbl.text = "Drag to rotate"
	_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_lbl.offset_left = 10.0
	_hint_lbl.offset_top = -28.0
	_hint_lbl.offset_right = 140.0
	_hint_lbl.offset_bottom = -8.0
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	_hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.76, 0.88))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_lbl)

	set_appearance(_current_app)
	set_has_force(_has_force)


func _build_studio_stage() -> void:
	_world_root = Node3D.new()
	_vp.add_child(_world_root)

	# Rich Kessara Twilight Panorama Sky (amber horizon, dusk indigo zenith, twin moons)
	var env := Environment.new()
	var sky_sh := load("res://assets/shaders/kessara_sky.gdshader") as Shader
	var sky_tex := load("res://assets/textures/kessara/sky_kessara_twilight.png") as Texture2D
	if sky_sh != null and sky_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = sky_sh
		sm.set_shader_parameter("panorama_tex", sky_tex)
		sm.set_shader_parameter("haze_color", Vector3(0.76, 0.46, 0.36))
		sm.set_shader_parameter("deep_haze_color", Vector3(0.30, 0.18, 0.16))
		sm.set_shader_parameter("energy_multiplier", 1.12)
		sm.set_shader_parameter("space_fade", 0.0)
		var sky_res := Sky.new()
		sky_res.sky_material = sm
		env.sky = sky_res
		env.sky_rotation = Vector3(0.0, deg_to_rad(28.0), 0.0)
		env.background_mode = Environment.BG_SKY
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.24, 0.16, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.42, 0.34)
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.46, 0.28)
	env.fog_density = 0.0020
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	# Three-point cinematic twilight lighting with soft grounded pedestal shadow
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-24.0, -36.0, 0.0)
	key.light_color = Color(1.0, 0.84, 0.64)
	key.light_energy = 1.95
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 18.0
	_world_root.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-16.0, 148.0, 0.0)
	rim.light_color = Color(0.42, 0.64, 1.0)
	rim.light_energy = 1.25
	_world_root.add_child(rim)

	_cam = Camera3D.new()
	_cam.fov = 39.0
	_cam.position = Vector3(0.0, 0.98, 3.35)
	_cam.look_at_from_position(_cam.position, Vector3(0.0, 0.98, 0.0), Vector3.UP)
	_cam.current = true
	_world_root.add_child(_cam)

	# --- Mos Vespera Open Twilight Terrace Balcony (frames the painted skybox & twin moons!) ---
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.32, 0.22, 0.17)
	stone_mat.roughness = 0.92
	var dark_stone_mat := StandardMaterial3D.new()
	dark_stone_mat.albedo_color = Color(0.18, 0.13, 0.11)
	dark_stone_mat.roughness = 0.94
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.16, 0.17, 0.20)
	metal_mat.metallic = 0.72
	metal_mat.roughness = 0.44
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.56, 0.26)
	brass_mat.metallic = 0.80
	brass_mat.roughness = 0.30
	var lantern_glow_mat := StandardMaterial3D.new()
	lantern_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern_glow_mat.albedo_color = Color(1.0, 0.78, 0.38)

	# Grated terrace deck floor
	var deck := MeshInstance3D.new()
	var dbox := BoxMesh.new()
	dbox.size = Vector3(12.0, 0.24, 9.0)
	dbox.material = metal_mat
	deck.mesh = dbox
	deck.position = Vector3(0.0, -0.22, -0.6)
	_world_root.add_child(deck)

	# Low sandstone terrace curb + slender iron rail framing the wide twilight vista
	var curb := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(10.0, 0.30, 0.38)
	cbox.material = stone_mat
	curb.mesh = cbox
	curb.position = Vector3(0.0, 0.04, -3.4)
	_world_root.add_child(curb)

	var rail := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(9.8, 0.045, 0.045)
	rbox.material = brass_mat
	rail.mesh = rbox
	rail.position = Vector3(0.0, 0.62, -3.4)
	_world_root.add_child(rail)

	for rx in [-3.2, -1.6, 0.0, 1.6, 3.2]:
		var post := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.06, 0.48, 0.06)
		pbm.material = metal_mat
		post.mesh = pbm
		post.position = Vector3(rx, 0.38, -3.4)
		_world_root.add_child(post)

	# Wide-set shaded sandstone framing pillars with hanging amber lanterns (sky stays wide open!)
	for sx in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.62, 4.4, 0.62)
		pm.material = stone_mat
		pillar.mesh = pm
		pillar.position = Vector3(sx * 2.58, 2.08, -3.35)
		_world_root.add_child(pillar)

		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.80, 0.20, 0.80)
		cm.material = dark_stone_mat
		cap.mesh = cm
		cap.position = Vector3(sx * 2.58, 4.30, -3.35)
		_world_root.add_child(cap)

		# Subtle warm hanging lantern
		var lbox := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.14, 0.22, 0.14)
		lm.material = lantern_glow_mat
		lbox.mesh = lm
		lbox.position = Vector3(sx * 2.05, 2.15, -3.05)
		_world_root.add_child(lbox)

		var larm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.56, 0.05, 0.05)
		am.material = metal_mat
		larm.mesh = am
		larm.position = Vector3(sx * 2.30, 2.30, -3.12)
		_world_root.add_child(larm)

		var pl := OmniLight3D.new()
		pl.position = Vector3(sx * 1.98, 2.05, -2.75)
		pl.light_color = Color(1.0, 0.68, 0.30)
		pl.light_energy = 1.25
		pl.omni_range = 6.0
		_world_root.add_child(pl)

	# Upper dusk arch lintel & brass inlay positioned high so full sky + twin moons read behind hero!
	var lintel := MeshInstance3D.new()
	var lmesh := BoxMesh.new()
	lmesh.size = Vector3(6.2, 0.42, 0.68)
	lmesh.material = dark_stone_mat
	lintel.mesh = lmesh
	lintel.position = Vector3(0.0, 4.46, -3.35)
	_world_root.add_child(lintel)

	var arch_trim := MeshInstance3D.new()
	var atmesh := BoxMesh.new()
	atmesh.size = Vector3(5.9, 0.07, 0.72)
	atmesh.material = brass_mat
	arch_trim.mesh = atmesh
	arch_trim.position = Vector3(0.0, 4.24, -3.35)
	_world_root.add_child(arch_trim)

	# Soft glowing twin crescent moons framed high in the upper-right twilight sky
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.98, 0.90, 0.78)
	moon_mat.disable_fog = true
	for ms in [[Vector3(3.8, 5.4, -22.0), 1.45], [Vector3(5.2, 6.2, -20.5), 0.50]]:
		var mo := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = float(ms[1]); sm.height = float(ms[1]) * 2.0
		sm.radial_segments = 24; sm.rings = 14; sm.material = moon_mat
		mo.mesh = sm; mo.position = ms[0]
		_world_root.add_child(mo)

	# Soft golden desert dust motes drifting across the twilight beam
	var dust := GPUParticles3D.new()
	dust.amount = 36
	dust.lifetime = 5.5
	dust.position = Vector3(0.0, 1.4, -0.8)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.8, 1.8, 1.6)
	pm.direction = Vector3(1.0, 0.15, 0.0)
	pm.spread = 24.0
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.22
	pm.gravity = Vector3.ZERO
	dust.process_material = pm
	var dm := SphereMesh.new()
	dm.radius = 0.014; dm.height = 0.028; dm.radial_segments = 4; dm.rings = 2
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.84, 0.56, 0.72)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.material = dmat
	dust.draw_pass_1 = dm
	_world_root.add_child(dust)

	# --- Turntable + Ornate Multi-Tier Sandstone & Brass Pedestal ---
	_turntable = Node3D.new()
	_turntable.rotation_degrees = Vector3(0.0, _yaw_deg, 0.0)
	_world_root.add_child(_turntable)

	var base_plinth := MeshInstance3D.new()
	var bpcyl := CylinderMesh.new()
	bpcyl.top_radius = 0.78; bpcyl.bottom_radius = 0.88; bpcyl.height = 0.10; bpcyl.radial_segments = 32
	bpcyl.material = dark_stone_mat
	base_plinth.mesh = bpcyl
	base_plinth.position = Vector3(0.0, -0.10, 0.0)
	_turntable.add_child(base_plinth)

	var plinth := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.64; pcyl.bottom_radius = 0.72; pcyl.height = 0.10; pcyl.radial_segments = 32
	pcyl.material = stone_mat
	plinth.mesh = pcyl
	plinth.position = Vector3(0.0, -0.05, 0.0)
	_turntable.add_child(plinth)

	var brass_ring := MeshInstance3D.new()
	var tring := TorusMesh.new()
	tring.inner_radius = 0.63; tring.outer_radius = 0.67; tring.rings = 36; tring.ring_segments = 6
	tring.material = brass_mat
	brass_ring.mesh = tring
	brass_ring.position = Vector3(0.0, 0.0, 0.0)
	_turntable.add_child(brass_ring)

	set_model_path(HeroStats.resolve_model_path("luke_skywalker"))


func set_model_path(path: String) -> void:
	var target: String = HeroStats.resolve_model_path(path)
	if _model_root != null and is_instance_valid(_model_root) and _loaded_model_path == target:
		return
	if _model_root != null and is_instance_valid(_model_root):
		_turntable.remove_child(_model_root)
		_model_root.queue_free()
		_model_root = null
	if _animator != null and is_instance_valid(_animator):
		_turntable.remove_child(_animator)
		_animator.queue_free()
		_animator = null
	_saber = null
	_blaster = null
	_preview_helmet = null
	_preview_armor = null
	_preview_jetpack = null

	var hero_scene := load(target) as PackedScene
	if hero_scene == null:
		target = HeroStats.DEFAULT_MODEL_PATH
		hero_scene = load(target) as PackedScene
	if hero_scene == null or _turntable == null:
		return
	_loaded_model_path = target
	_model_root = hero_scene.instantiate() as Node3D
	_turntable.add_child(_model_root)
	_animator = HeroAnimator.new()
	_turntable.add_child(_animator)
	_animator.setup(_model_root)
	_animator.update_locomotion(&"saber_idle_hold" if _has_force else &"blaster_idle_aim")

	var skels := _model_root.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		var att := BoneAttachment3D.new()
		att.bone_name = "WeaponSocket.R"
		(skels[0] as Skeleton3D).add_child(att)
		_saber = Lightsaber.new()
		att.add_child(_saber)
		_saber.glow_light.omni_range = 0.6  # tints the hands, not the face
		_saber.visible = _has_force
		_saber.set_ignited(_has_force, true)

		var b_scene := load("res://assets/models/weapons/blaster_dl44.glb") as PackedScene
		if b_scene != null:
			_blaster = b_scene.instantiate() as Node3D
			_blaster.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_blaster.visible = not _has_force
			att.add_child(_blaster)
	set_appearance(_current_app)
	set_has_force(_has_force)
	if not _current_equipped_gear.is_empty():
		set_equipped_gear(_current_equipped_gear)


func get_loaded_model_path() -> String:
	return _loaded_model_path


func set_has_force(has_force: bool) -> void:
	_has_force = has_force
	if _saber != null:
		_saber.visible = has_force
		_saber.set_ignited(has_force, true)
	if _blaster != null:
		_blaster.visible = not has_force
	if _animator != null:
		_animator.update_locomotion(&"saber_idle_hold" if has_force else &"blaster_idle_aim")


func set_equipped_gear(equipped_gear: Dictionary) -> void:
	_current_equipped_gear = equipped_gear.duplicate(true)
	if _preview_helmet != null and is_instance_valid(_preview_helmet):
		_preview_helmet.queue_free(); _preview_helmet = null
	if _preview_armor != null and is_instance_valid(_preview_armor):
		_preview_armor.queue_free(); _preview_armor = null
	if _preview_jetpack != null and is_instance_valid(_preview_jetpack):
		_preview_jetpack.queue_free(); _preview_jetpack = null
	if _model_root == null:
		return
	var skels := _model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	var h_rec: Dictionary = equipped_gear.get("helmet", {}) if equipped_gear.get("helmet", {}) is Dictionary else {}
	var has_helm: bool = h_rec.has("modular_loadout") and h_rec["modular_loadout"] is Dictionary
	if has_helm:
		var hml: Dictionary = h_rec["modular_loadout"]
		var hat := skel.get_node_or_null("HelmetSocket") as BoneAttachment3D
		if hat == null:
			hat = BoneAttachment3D.new(); hat.name = "HelmetSocket"; hat.bone_name = "Head"; skel.add_child(hat)
		_preview_helmet = ModularCatalog.build_assembled_mesh("helmet", str(hml.get("template_id", "scout_visor")), hml.get("parts", {}))
		_preview_helmet.name = "ModularHelmet3P"
		_preview_helmet.position = Vector3(0.0, 0.10, 0.0)
		_preview_helmet.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		_preview_helmet.scale = Vector3(0.84, 0.84, 0.84)
		hat.add_child(_preview_helmet)
	HeroAppearance.set_helmet_hair_hidden(_model_root, has_helm, _current_app)
	var a_rec: Dictionary = equipped_gear.get("armor", {}) if equipped_gear.get("armor", {}) is Dictionary else {}
	var has_armor: bool = a_rec.has("modular_loadout") and a_rec["modular_loadout"] is Dictionary
	HeroAppearance.set_armor_worn(_model_root, has_armor)
	if has_armor:
		var aml: Dictionary = a_rec["modular_loadout"]
		var a_parts: Dictionary = (aml.get("parts", {}) as Dictionary).duplicate(true)
		var has_jp: bool = str(a_parts.get("back", "")) == "jetpack"
		if has_jp:
			a_parts["back"] = "std"
		var aat := skel.get_node_or_null("ArmorSocket") as BoneAttachment3D
		if aat == null:
			aat = BoneAttachment3D.new(); aat.name = "ArmorSocket"; aat.bone_name = "Chest"; skel.add_child(aat)
		_preview_armor = ModularCatalog.build_assembled_mesh("armor", str(aml.get("template_id", "frontier_rig")), a_parts)
		_preview_armor.name = "ModularArmor3P"
		_preview_armor.position = Vector3(0.0, 0.03, 0.0)
		_preview_armor.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		_preview_armor.scale = Vector3(0.76, 0.76, 0.76)
		aat.add_child(_preview_armor)
		if has_jp:
			_preview_jetpack = ModularCatalog.build_part_mesh("jetpack")
			_preview_jetpack.name = "EquippedJetpackPreview"
			_preview_jetpack.position = Vector3(0.0, 0.0, -0.16)
			_preview_jetpack.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			_preview_jetpack.scale = Vector3(0.85, 0.85, 0.85)
			aat.add_child(_preview_jetpack)


func set_appearance(appearance_raw: Variant) -> void:
	_current_app = HeroAppearance.sanitize(appearance_raw)
	if _model_root != null:
		var has_helm: bool = (_preview_helmet != null and is_instance_valid(_preview_helmet))
		HeroAppearance.apply_to_model(_model_root, _current_app, 1, has_helm)
	if _saber != null:
		var kcol: Color = AccountStore.get_kyber_color(str(_current_app["kyber_id"]))
		_saber.blade_color = kcol
		if _saber.blade_mat != null:
			_saber.blade_mat.set_shader_parameter("blade_color", Vector3(kcol.r, kcol.g, kcol.b))
		if _saber.glow_light != null:
			_saber.glow_light.light_color = kcol
		if _saber.trail != null:
			_saber.trail.set_color(kcol)


func set_closeup(on: bool) -> void:
	_closeup = on
	if _zoom_btn != null:
		_zoom_btn.text = "Full body" if _closeup else "Close-up"


func toggle_closeup() -> void:
	set_closeup(not _closeup)


func set_yaw_deg(deg: float) -> void:
	_yaw_deg = deg
	if _turntable != null:
		_turntable.rotation_degrees.y = _yaw_deg


func set_empty(empty: bool) -> void:
	if _turntable != null:
		_turntable.visible = not empty
	if _zoom_btn != null:
		_zoom_btn.visible = not empty
	if _hint_lbl != null:
		_hint_lbl.visible = not empty


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_closeup(true)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_closeup(false)
	elif event is InputEventMouseMotion and _dragging:
		_yaw_deg += (event as InputEventMouseMotion).relative.x * 0.72
		if _turntable != null:
			_turntable.rotation_degrees.y = _yaw_deg


func _sync_vp_active() -> void:
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if _cam == null or not is_visible_in_tree():
		return
	var target_pos: Vector3 = Vector3(0.0, 1.56, 1.38) if _closeup else Vector3(0.0, 1.06, 3.20)
	var target_look: Vector3 = Vector3(0.0, 1.48, 0.0) if _closeup else Vector3(0.0, 0.94, 0.0)
	_cam.position = _cam.position.lerp(target_pos, 1.0 - exp(-9.0 * delta))
	_cam.look_at(target_look, Vector3.UP)
	if not _dragging and _turntable != null:
		_turntable.rotation_degrees.y = lerp(_turntable.rotation_degrees.y, _yaw_deg, 1.0 - exp(-10.0 * delta))
