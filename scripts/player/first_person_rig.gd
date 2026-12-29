class_name FirstPersonRig
extends Node3D

# Crisp First-Person weapon rig parented to Camera3D.
# Features:
#   - Stylized Clone Wars gloved hands & sleeves on layer 2 (anatomically verified thumb/finger orientation!)
#   - Raised eye-level ADS / Scope aiming alignment
#   - 3-phase quaternion-slerped Jedi kata state machine + Aerial Plunge overhead cleave pose
#   - Smooth figure-8 walk/sprint weapon & camera head-bobbing + landing thud dip

const SABER_REST_POS := Vector3(0.28, -0.29, -0.48)
const SABER_REST_ROT := Vector3(14.0, 18.0, 22.0)
const SABER_BLOCK_POS := Vector3(0.05, -0.14, -0.44)
const SABER_BLOCK_ROT := Vector3(8.0, 14.0, 60.0)
const SABER_PLUNGE_POS := Vector3(0.02, 0.18, -0.42)
const SABER_PLUNGE_ROT := Vector3(-48.0, 2.0, -4.0)

const BLASTER_REST_POS := Vector3(0.24, -0.20, -0.44)
const BLASTER_REST_ROT := Vector3(2.0, 0.0, 0.0)
const BLASTER_ADS_POS := Vector3(0.0, -0.095, -0.38)

var saber: Lightsaber
var blaster_node: Node3D
var custom_weapon_node: MeshInstance3D
var modular_weapon_root: Node3D
var _saber_hand: Node3D
var _blaster_hand_r: Node3D
var _blaster_hand_l: Node3D
var _grenade_1p: Node3D
var _grenade_hand_r: Node3D
var _fp_glove_mat: StandardMaterial3D
var _fp_cuff_mat: StandardMaterial3D
var _fp_sleeve_mat: StandardMaterial3D
var _optic_style: String = "std"
var _custom_weapon_kind: String = ""  # "" | "blaster" | "lightsaber"
var _weapon_mode: int = 0  # 0 saber, 1 blaster, 2 unarmed, 3 grenade
var _blocking: bool = false
var _ads: bool = false
var _plunge_active: bool = false
var _sway: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _blaster_recoil: float = 0.0
var _cam_bob_offset := Vector3.ZERO
var _cam_bob_roll: float = 0.0
var _land_dip: float = 0.0
var _land_dip_vel: float = 0.0

# 3-phase quaternion kata state machine
var _swing_active: bool = false
var _swing_step: int = 1
var _swing_elapsed: float = 0.0
var _swing_duration: float = 0.44
var _deflect_timer: float = 0.0
var _deflect_pos := Vector3.ZERO
var _deflect_quat := Quaternion.IDENTITY
var _cam_kick := Vector2.ZERO  # x = pitch rad, y = roll rad
var _cur_saber_pos := SABER_REST_POS
var _cur_saber_quat := Quaternion.IDENTITY


func _ready() -> void:
	_cur_saber_quat = Quaternion.from_euler(SABER_REST_ROT * (PI / 180.0))

	saber = Lightsaber.new()
	saber.is_first_person = true
	saber.position = SABER_REST_POS
	saber.quaternion = _cur_saber_quat
	add_child(saber)
	saber.set_visual_layer(2)  # Layer 2 = First-Person camera only!

	# Stylized right gloved hand + forearm sleeve gripping the Lightsaber hilt cleanly
	_saber_hand = _build_gloved_hand(false)
	_saber_hand.name = "SaberRightHand1P"
	# Saber local +Y points up toward blade tip; wrap palm tightly flush around grip at y = 0.0
	_saber_hand.position = Vector3(0.008, -0.008, 0.012)
	_saber_hand.rotation_degrees = Vector3(8.0, -6.0, -4.0)
	saber.add_child(_saber_hand)

	var blaster_scene := load("res://assets/models/weapons/blaster_frontier.glb") as PackedScene
	if blaster_scene != null:
		blaster_node = blaster_scene.instantiate() as Node3D
		blaster_node.position = BLASTER_REST_POS
		blaster_node.rotation_degrees = BLASTER_REST_ROT
		add_child(blaster_node)
		for node in blaster_node.find_children("*", "VisualInstance3D", true, false):
			(node as VisualInstance3D).layers = 2
		# blaster_frontier.glb barrel already points along local -Z (forward in Godot!)
		_blaster_hand_r = _build_gloved_hand(false)
		_blaster_hand_r.name = "BlasterRightHand1P"
		_blaster_hand_r.position = Vector3(0.008, -0.068, 0.015)
		_blaster_hand_r.rotation_degrees = Vector3(12.0, 0.0, 0.0)
		blaster_node.add_child(_blaster_hand_r)

		_blaster_hand_l = _build_gloved_hand(true)
		_blaster_hand_l.name = "BlasterLeftBraceHand1P"
		_blaster_hand_l.position = Vector3(-0.014, -0.056, -0.105)
		_blaster_hand_l.rotation_degrees = Vector3(-18.0, -8.0, 18.0)
		_blaster_hand_l.scale = Vector3(0.86, 0.86, 0.86)
		_blaster_hand_l.visible = false
		blaster_node.add_child(_blaster_hand_l)
	_grenade_1p = Node3D.new()
	_grenade_1p.name = "Grenade1P"
	_grenade_1p.position = Vector3(0.24, -0.22, -0.40)
	_grenade_1p.visible = false
	var gs := MeshInstance3D.new()
	var gsm := SphereMesh.new(); gsm.radius = 0.068; gsm.height = 0.136; gsm.radial_segments = 14; gsm.rings = 8
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color(0.56, 0.58, 0.62); gmat.metallic = 0.85; gmat.roughness = 0.28
	gsm.material = gmat; gs.mesh = gsm; gs.layers = 2
	_grenade_1p.add_child(gs)
	var gband := MeshInstance3D.new()
	var gbm := TorusMesh.new(); gbm.inner_radius = 0.056; gbm.outer_radius = 0.072; gbm.rings = 14; gbm.ring_segments = 6
	var gbmat := StandardMaterial3D.new(); gbmat.albedo_color = Color(0.18, 0.18, 0.20); gbmat.metallic = 0.72; gbmat.roughness = 0.45
	gbm.material = gbmat; gband.mesh = gbm; gband.layers = 2
	_grenade_1p.add_child(gband)
	var gled := MeshInstance3D.new()
	var glm := SphereMesh.new(); glm.radius = 0.022; glm.height = 0.044
	var glmat := StandardMaterial3D.new(); glmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glmat.albedo_color = Color(1.0, 0.44, 0.16)
	glm.material = glmat; gled.mesh = glm; gled.position = Vector3(0.0, 0.066, 0.0); gled.layers = 2
	_grenade_1p.add_child(gled)
	_grenade_hand_r = _build_gloved_hand(false)
	_grenade_hand_r.name = "GrenadeRightHand1P"
	_grenade_hand_r.position = Vector3(0.02, -0.058, 0.018)
	_grenade_hand_r.rotation_degrees = Vector3(14.0, -10.0, 0.0)
	_grenade_1p.add_child(_grenade_hand_r)
	add_child(_grenade_1p)
	set_weapon_mode(0)


func _build_gloved_hand(is_left: bool) -> Node3D:
	# Smooth sculpted Clone Wars gloved hand + cuff + tapered forearm sleeve (CapsuleMesh/CylinderMesh).
	# Local frame: +Y = up/toward blade, -Z = forward/toward target, +Z = back toward shoulder.
	# Right hand medial (thumb) side = -X; Left hand medial (thumb) side = +X.
	var root := Node3D.new()
	var sgn: float = 1.0 if is_left else -1.0

	if _fp_glove_mat == null:
		_fp_glove_mat = StandardMaterial3D.new()
		_fp_glove_mat.albedo_color = Color(0.20, 0.14, 0.10)
		_fp_glove_mat.roughness = 0.90
		_fp_glove_mat.metallic = 0.04
	if _fp_cuff_mat == null:
		_fp_cuff_mat = StandardMaterial3D.new()
		_fp_cuff_mat.albedo_color = Color(0.32, 0.22, 0.14)
		_fp_cuff_mat.roughness = 0.88
	if _fp_sleeve_mat == null:
		_fp_sleeve_mat = StandardMaterial3D.new()
		_fp_sleeve_mat.albedo_color = Color(0.46, 0.34, 0.24)
		_fp_sleeve_mat.roughness = 0.94
	var glove_mat: StandardMaterial3D = _fp_glove_mat
	var cuff_mat: StandardMaterial3D = _fp_cuff_mat
	var sleeve_mat: StandardMaterial3D = _fp_sleeve_mat
	var knuckle_mat := StandardMaterial3D.new()
	knuckle_mat.albedo_color = Color(0.28, 0.25, 0.22)
	knuckle_mat.metallic = 0.18
	knuckle_mat.roughness = 0.78

	# Rounded palm core hugging the outer heel of the grip
	_hcap(root, 0.030, 0.088, Vector3(-sgn * 0.022, 0.0, 0.010), Vector3(0.0, 0.0, 0.0), glove_mat)
	# Subtle leather knuckle strap
	_hpart(root, Vector3(0.010, 0.068, 0.038), Vector3(-sgn * 0.038, 0.004, -0.006), Vector3.ZERO, knuckle_mat)

	# 4 smoothly rounded curled fingers wrapping cleanly around front (-Z) of grip
	for i in 4:
		var fy: float = 0.028 - float(i) * 0.020
		_hcap(root, 0.010, 0.056, Vector3(-sgn * 0.006, fy, -0.022), Vector3(90.0, sgn * 16.0, 0.0), glove_mat)
		_hcap(root, 0.009, 0.038, Vector3(sgn * 0.016, fy, -0.036), Vector3(0.0, 0.0, 90.0), glove_mat)

	# Anatomically curved thumb on the MEDIAL side wrapping upward along hilt/grip
	_hcap(root, 0.011, 0.050, Vector3(sgn * 0.022, 0.034, 0.004), Vector3(-20.0, 0.0, -sgn * 18.0), glove_mat)
	_hcap(root, 0.0095, 0.034, Vector3(sgn * 0.012, 0.060, -0.008), Vector3(-32.0, 0.0, -sgn * 34.0), glove_mat)

	# Tapered rounded wrist cuff + fabric forearm sleeve receding cleanly off screen corner
	_hcyl(root, 0.036, 0.044, 0.095, Vector3(-sgn * 0.028, -0.036, 0.082), Vector3(68.0, 0.0, -sgn * 10.0), cuff_mat)
	_hcyl(root, 0.043, 0.054, 0.34, Vector3(-sgn * 0.058, -0.105, 0.258), Vector3(66.0, 0.0, -sgn * 14.0), sleeve_mat)
	return root


func _hcap(parent: Node3D, rad: float, h: float, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = rad; cm.height = h; cm.radial_segments = 10; cm.rings = 4
	cm.material = mat
	mi.mesh = cm; mi.position = pos; mi.rotation_degrees = rot_deg
	mi.layers = 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _hcyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = 12
	cm.material = mat
	mi.mesh = cm; mi.position = pos; mi.rotation_degrees = rot_deg
	mi.layers = 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _hpart(parent: Node3D, sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func set_optic_style(style: String) -> void:
	_optic_style = style


func _get_ads_pos() -> Vector3:
	# Eye-level sight alignment with full blaster + scope nicely framed in front of crosshair!
	if _optic_style == "scope":
		return Vector3(0.0, -0.115, -0.32)
	if _optic_style == "holo_sight":
		return Vector3(0.0, -0.110, -0.34)
	return BLASTER_ADS_POS


func set_weapon_mode(mode: int) -> void:
	_weapon_mode = mode
	var show_custom_saber: bool = (mode == 0 and _custom_weapon_kind == "lightsaber" and (custom_weapon_node != null or modular_weapon_root != null))
	var show_custom_blaster: bool = (mode == 1 and _custom_weapon_kind == "blaster" and (custom_weapon_node != null or modular_weapon_root != null))
	if saber != null:
		saber.visible = (mode == 0)
		if saber.hilt_node != null:
			saber.hilt_node.visible = not show_custom_saber
		if mode != 0 and saber.trail != null:
			saber.trail.emitting = false
	if _saber_hand != null:
		_saber_hand.visible = (mode == 0)
	if blaster_node != null:
		blaster_node.visible = (mode == 1) and not show_custom_blaster
	if _blaster_hand_r != null:
		_blaster_hand_r.visible = (mode == 1)
	if _blaster_hand_l != null:
		_blaster_hand_l.visible = (mode == 1) and _ads
	if custom_weapon_node != null:
		custom_weapon_node.visible = (show_custom_saber or show_custom_blaster) and modular_weapon_root == null
	if modular_weapon_root != null:
		modular_weapon_root.visible = show_custom_saber or show_custom_blaster
	if _grenade_1p != null:
		_grenade_1p.visible = (mode == 3)
	if _grenade_hand_r != null:
		_grenade_hand_r.visible = (mode == 3)


func set_modular_weapon_node(node: Node3D, kind: String, optic: String = "std") -> void:
	if modular_weapon_root != null:
		modular_weapon_root.queue_free()
		modular_weapon_root = null
	if custom_weapon_node != null:
		custom_weapon_node.queue_free()
		custom_weapon_node = null
	_optic_style = optic
	_custom_weapon_kind = ""
	if node == null or kind == "" or kind == "none":
		set_weapon_mode(_weapon_mode)
		return
	_custom_weapon_kind = kind
	modular_weapon_root = node
	modular_weapon_root.name = "ModularWeapon1P"
	for ch in modular_weapon_root.find_children("*", "VisualInstance3D", true, false):
		(ch as VisualInstance3D).layers = 2
	if kind == "blaster":
		# ModularCatalog GLB blasters point -Z forward natively in Godot!
		modular_weapon_root.position = BLASTER_REST_POS
		modular_weapon_root.rotation_degrees = Vector3(2.0, 0.0, 0.0)
	else:
		modular_weapon_root.position = _cur_saber_pos
		modular_weapon_root.quaternion = _cur_saber_quat
	add_child(modular_weapon_root)
	set_weapon_mode(_weapon_mode)


func set_custom_weapon_mesh(mesh: ArrayMesh, kind: String) -> void:
	if modular_weapon_root != null:
		modular_weapon_root.queue_free()
		modular_weapon_root = null
	if custom_weapon_node != null:
		custom_weapon_node.queue_free()
		custom_weapon_node = null
	_custom_weapon_kind = ""
	if mesh == null or kind == "" or kind == "none":
		set_weapon_mode(_weapon_mode)
		return
	_custom_weapon_kind = kind
	custom_weapon_node = MeshInstance3D.new()
	custom_weapon_node.name = "CustomWeapon1P"
	custom_weapon_node.mesh = mesh
	custom_weapon_node.layers = 2
	if kind == "blaster":
		custom_weapon_node.position = BLASTER_REST_POS
		custom_weapon_node.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	else:
		custom_weapon_node.position = _cur_saber_pos
		custom_weapon_node.quaternion = _cur_saber_quat
	add_child(custom_weapon_node)
	set_weapon_mode(_weapon_mode)


func set_saber_ignited(ignited: bool) -> void:
	if saber != null:
		saber.set_ignited(ignited)


func apply_appearance(appearance_raw: Variant) -> void:
	var app: Dictionary = HeroAppearance.sanitize(appearance_raw)
	var glove_col: Color = HeroAppearance.get_color(HeroAppearance.GLOVE_SWATCHES, str(app["glove_color"]))
	var sleeve_key: String = str(app["outfit_accent"]) if bool(app["show_poncho"]) else str(app["outfit_primary"])
	var sleeve_table: Dictionary = HeroAppearance.OUTFIT_ACCENT_SWATCHES if bool(app["show_poncho"]) else HeroAppearance.OUTFIT_PRIMARY_SWATCHES
	var sleeve_col: Color = HeroAppearance.get_color(sleeve_table, sleeve_key)
	if _fp_glove_mat != null:
		_fp_glove_mat.albedo_color = glove_col
	if _fp_cuff_mat != null:
		_fp_cuff_mat.albedo_color = glove_col.lightened(0.16)
	if _fp_sleeve_mat != null:
		_fp_sleeve_mat.albedo_color = sleeve_col


func set_blocking(blocking: bool) -> void:
	_blocking = blocking
	_ads = blocking
	if blocking:
		_swing_active = false
		_plunge_active = false
		_deflect_timer = 0.0
		if saber != null and saber.trail != null:
			saber.trail.emitting = false


func play_plunge_pose(active: bool) -> void:
	_plunge_active = active
	if active:
		_swing_active = false
		_deflect_timer = 0.0
		if saber != null and saber.trail != null:
			saber.trail.clear_trail()
			saber.trail.emitting = true
	else:
		play_swing(3)


func trigger_landing_dip(impact_speed: float) -> void:
	_land_dip_vel = minf(-0.35, -clampf(impact_speed / 16.0, 0.25, 1.35))


func get_camera_bob_offset() -> Vector3:
	return _cam_bob_offset + Vector3(0.0, _land_dip, 0.0)


func get_camera_bob_roll() -> float:
	return _cam_bob_roll


func add_sway(mouse_delta: Vector2) -> void:
	_sway += mouse_delta * 0.0011
	_sway.x = clampf(_sway.x, -0.044, 0.044)
	_sway.y = clampf(_sway.y, -0.036, 0.036)


func get_camera_kick() -> Vector2:
	return _cam_kick


func play_swing(combo_step: int) -> void:
	_swing_active = true
	_swing_step = clampi(combo_step, 1, 3)
	_swing_elapsed = 0.0
	_swing_duration = 0.56 if _swing_step == 3 else 0.42
	_deflect_timer = 0.0
	if saber != null and saber.trail != null:
		saber.trail.clear_trail()
		saber.trail.emitting = true


func play_deflect(direction: StringName) -> void:
	_swing_active = false
	_deflect_timer = 0.24
	var d_rot := Vector3(-16.0, 14.0, 52.0)
	_deflect_pos = Vector3(-0.14, -0.02, -0.46)
	if direction == &"high_right":
		_deflect_pos = Vector3(0.18, -0.02, -0.46)
		d_rot = Vector3(-14.0, -18.0, -52.0)
	elif direction == &"low":
		_deflect_pos = Vector3(-0.04, -0.26, -0.44)
		d_rot = Vector3(24.0, 0.0, 108.0)
	_deflect_quat = Quaternion.from_euler(d_rot * (PI / 180.0))
	_cam_kick = Vector2(deg_to_rad(1.4), deg_to_rad(-1.6 if direction == &"high_right" else 1.6))
	if saber != null and saber.trail != null:
		saber.trail.emitting = true
		if saber.emitter_marker != null and saber.tip_marker != null:
			saber.trail.sample_blade(saber.emitter_marker.global_position, saber.tip_marker.global_position)


func play_blaster_recoil() -> void:
	_blaster_recoil = 1.0


func _kata_pose(step: int, u: float) -> Dictionary:
	var p_wind := Vector3(0.36, 0.22, -0.42)
	var r_wind := Vector3(-24.0, -32.0, -68.0)
	var p_end := Vector3(-0.42, -0.20, -0.60)
	var r_end := Vector3(48.0, 54.0, 118.0)
	var kick_apex := Vector2(deg_to_rad(-1.2), deg_to_rad(2.1))

	if step == 2:
		p_wind = Vector3(-0.38, -0.24, -0.44)
		r_wind = Vector3(32.0, 44.0, 110.0)
		p_end = Vector3(0.36, 0.24, -0.58)
		r_end = Vector3(-28.0, -40.0, -72.0)
		kick_apex = Vector2(deg_to_rad(1.0), deg_to_rad(-2.0))
	elif step == 3:
		p_wind = Vector3(0.04, 0.34, -0.38)
		r_wind = Vector3(-62.0, 4.0, -10.0)
		p_end = Vector3(-0.06, -0.30, -0.64)
		r_end = Vector3(68.0, 8.0, 22.0)
		kick_apex = Vector2(deg_to_rad(-2.4), deg_to_rad(0.8))

	var q_rest := Quaternion.from_euler(SABER_REST_ROT * (PI / 180.0))
	var q_wind := Quaternion.from_euler(r_wind * (PI / 180.0))
	var q_end := Quaternion.from_euler(r_end * (PI / 180.0))

	if u < 0.18:
		var k: float = smoothstep(0.0, 1.0, u / 0.18)
		return {"pos": SABER_REST_POS.lerp(p_wind, k), "quat": q_rest.slerp(q_wind, k), "kick": Vector2.ZERO, "trail": false}
	elif u < 0.52:
		var k: float = (u - 0.18) / 0.34
		var e: float = 1.0 - pow(1.0 - k, 3.0)
		var arc_bow := Vector3(0.0, sin(k * PI) * 0.08, -sin(k * PI) * 0.12)
		return {"pos": p_wind.lerp(p_end, e) + arc_bow, "quat": q_wind.slerp(q_end, e), "kick": kick_apex * sin(k * PI), "trail": true}
	else:
		var k: float = smoothstep(0.0, 1.0, (u - 0.52) / 0.48)
		return {"pos": p_end.lerp(SABER_REST_POS, k), "quat": q_end.slerp(q_rest, k), "kick": Vector2.ZERO, "trail": u < 0.64}


func update_motion(delta: float, speed: float, on_floor: bool) -> void:
	var t_sway: float = 1.0 - exp(-11.0 * delta)
	_sway = _sway.lerp(Vector2.ZERO, t_sway)
	_blaster_recoil = maxf(0.0, _blaster_recoil - delta * 6.5)

	# Spring-damper landing dip
	_land_dip_vel += (-_land_dip * 110.0 - _land_dip_vel * 14.0) * delta
	_land_dip = clampf(_land_dip + _land_dip_vel * delta, -0.14, 0.04)

	var moving_norm: float = clampf(speed / 6.5, 0.0, 1.35)
	var bob_amp: float = moving_norm * (0.022 if on_floor else 0.005)
	if _ads:
		bob_amp *= 0.25
	_bob_phase += delta * (3.2 + speed * 1.32)
	var bob := Vector3(cos(_bob_phase * 0.5) * bob_amp, absf(sin(_bob_phase)) * bob_amp * 0.92, 0.0)
	var sway_off := Vector3(-_sway.x, _sway.y, 0.0)
	var sway_q := Quaternion.from_euler(Vector3(_sway.y * 1.4, -_sway.x * 1.8, 0.0))

	# Camera head-bobbing (respects GameSettings.fp_head_bob toggle)
	var want_head_bob: bool = (GameSettings == null or GameSettings.fp_head_bob)
	if want_head_bob and on_floor and speed > 0.6:
		var cam_amp: float = clampf(speed / 8.0, 0.0, 1.25) * (0.028 if not _ads else 0.008)
		var target_cb := Vector3(cos(_bob_phase * 0.5) * cam_amp * 0.72, sin(_bob_phase) * cam_amp, 0.0)
		var target_roll: float = cos(_bob_phase * 0.5) * deg_to_rad(0.85) * clampf(speed / 8.0, 0.0, 1.1) * (0.25 if _ads else 1.0)
		_cam_bob_offset = _cam_bob_offset.lerp(target_cb, 1.0 - exp(-12.0 * delta))
		_cam_bob_roll = lerpf(_cam_bob_roll, target_roll, 1.0 - exp(-10.0 * delta))
	else:
		_cam_bob_offset = _cam_bob_offset.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
		_cam_bob_roll = lerpf(_cam_bob_roll, 0.0, 1.0 - exp(-10.0 * delta))

	if saber != null and _weapon_mode == 0:
		if _plunge_active:
			var pq := Quaternion.from_euler(SABER_PLUNGE_ROT * (PI / 180.0))
			var kp: float = 1.0 - exp(-16.0 * delta)
			_cur_saber_pos = _cur_saber_pos.lerp(SABER_PLUNGE_POS, kp)
			_cur_saber_quat = _cur_saber_quat.slerp(pq, kp)
			_cam_kick = _cam_kick.lerp(Vector2(deg_to_rad(2.2), 0.0), kp)
			saber.position = _cur_saber_pos
			saber.quaternion = _cur_saber_quat
			if saber.trail != null and saber.ignited:
				saber.trail.emitting = true
				if saber.emitter_marker != null and saber.tip_marker != null:
					saber.trail.sample_blade(saber.emitter_marker.global_position, saber.tip_marker.global_position)
		elif _swing_active:
			_swing_elapsed += delta
			var u: float = clampf(_swing_elapsed / maxf(0.1, _swing_duration), 0.0, 1.0)
			var pose: Dictionary = _kata_pose(_swing_step, u)
			_cur_saber_pos = pose["pos"]
			_cur_saber_quat = pose["quat"]
			_cam_kick = _cam_kick.lerp(pose["kick"], 1.0 - exp(-18.0 * delta))
			saber.position = _cur_saber_pos + bob * 0.35 + sway_off * 0.4
			saber.quaternion = _cur_saber_quat
			if saber.trail != null:
				var emit_on: bool = bool(pose["trail"]) and saber.ignited
				saber.trail.emitting = emit_on
				if emit_on and saber.emitter_marker != null and saber.tip_marker != null:
					saber.trail.sample_blade(saber.emitter_marker.global_position, saber.tip_marker.global_position)
			if u >= 1.0:
				_swing_active = false
				if saber.trail != null:
					saber.trail.emitting = false
		elif _deflect_timer > 0.0:
			_deflect_timer = maxf(0.0, _deflect_timer - delta)
			var dk: float = 1.0 - exp(-22.0 * delta)
			_cur_saber_pos = _cur_saber_pos.lerp(_deflect_pos, dk)
			_cur_saber_quat = _cur_saber_quat.slerp(_deflect_quat, dk)
			_cam_kick = _cam_kick.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
			saber.position = _cur_saber_pos
			saber.quaternion = _cur_saber_quat
			if saber.trail != null and _deflect_timer <= 0.08:
				saber.trail.emitting = false
		else:
			var base_p: Vector3 = SABER_BLOCK_POS if _blocking else SABER_REST_POS
			var base_q := Quaternion.from_euler((SABER_BLOCK_ROT if _blocking else SABER_REST_ROT) * (PI / 180.0))
			var t_pose: float = 1.0 - exp(-14.0 * delta)
			_cur_saber_pos = _cur_saber_pos.lerp(base_p + bob + sway_off, t_pose)
			_cur_saber_quat = _cur_saber_quat.slerp(base_q * sway_q, t_pose)
			_cam_kick = _cam_kick.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))
			saber.position = _cur_saber_pos
			saber.quaternion = _cur_saber_quat

	if blaster_node != null and _weapon_mode == 1:
		var t_b: float = 1.0 - exp(-16.0 * delta)
		var b_base: Vector3 = _get_ads_pos() if _ads else BLASTER_REST_POS
		var sprint_cant: float = -12.0 if (not _ads and on_floor and speed > 7.2) else 0.0
		var b_tgt: Vector3 = b_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.075)
		blaster_node.position = blaster_node.position.lerp(b_tgt, t_b)
		blaster_node.rotation_degrees = BLASTER_REST_ROT + Vector3(_blaster_recoil * 14.0, sprint_cant, 0.0)
		if _blaster_hand_l != null:
			_blaster_hand_l.visible = _ads

	if custom_weapon_node != null and custom_weapon_node.visible:
		if _custom_weapon_kind == "blaster":
			var t_cb: float = 1.0 - exp(-16.0 * delta)
			var cb_base: Vector3 = _get_ads_pos() if _ads else BLASTER_REST_POS
			var cb_tgt: Vector3 = cb_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.075)
			custom_weapon_node.position = custom_weapon_node.position.lerp(cb_tgt, t_cb)
			custom_weapon_node.rotation_degrees = Vector3(-90.0 + _blaster_recoil * 14.0, 0.0, 0.0)
		else:
			custom_weapon_node.position = _cur_saber_pos
			custom_weapon_node.quaternion = _cur_saber_quat

	if modular_weapon_root != null and modular_weapon_root.visible:
		if _custom_weapon_kind == "blaster":
			var t_mb: float = 1.0 - exp(-16.0 * delta)
			var mb_base: Vector3 = _get_ads_pos() if _ads else BLASTER_REST_POS
			var mb_tgt: Vector3 = mb_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.075)
			modular_weapon_root.position = modular_weapon_root.position.lerp(mb_tgt, t_mb)
			modular_weapon_root.rotation_degrees = Vector3(2.0 + _blaster_recoil * 14.0, 0.0, 0.0)
		else:
			modular_weapon_root.position = _cur_saber_pos
			modular_weapon_root.quaternion = _cur_saber_quat

	if _grenade_1p != null and _grenade_1p.visible:
		var g_tgt: Vector3 = Vector3(0.18, -0.15, -0.34) if _ads else Vector3(0.24, -0.22, -0.40)
		_grenade_1p.position = _grenade_1p.position.lerp(g_tgt + bob + sway_off, 1.0 - exp(-14.0 * delta))
