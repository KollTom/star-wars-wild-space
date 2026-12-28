class_name FirstPersonRig
extends Node3D

# Crisp First-Person weapon rig parented to Camera3D.
# Features a 3-phase quaternion-slerped Jedi kata state machine (Anticipation -> Whip-Snap -> Follow-Through),
# glowing 1P SaberTrail3D plasma ribbon on layer 2, subtle camera slash kick, and Form III guard pose.

const SABER_REST_POS := Vector3(0.30, -0.34, -0.52)
const SABER_REST_ROT := Vector3(14.0, 18.0, 22.0)
const SABER_BLOCK_POS := Vector3(0.05, -0.14, -0.44)
const SABER_BLOCK_ROT := Vector3(8.0, 14.0, 60.0)

const BLASTER_REST_POS := Vector3(0.28, -0.26, -0.48)
const BLASTER_REST_ROT := Vector3(2.0, 180.0, 0.0)
const BLASTER_ADS_POS := Vector3(0.0, -0.18, -0.34)

var saber: Lightsaber
var blaster_node: Node3D
var custom_weapon_node: MeshInstance3D
var _custom_weapon_kind: String = ""  # "" | "blaster" | "lightsaber"
var _weapon_mode: int = 0  # 0 saber, 1 blaster
var _blocking: bool = false
var _ads: bool = false
var _sway: Vector2 = Vector2.ZERO
var _bob_phase: float = 0.0
var _blaster_recoil: float = 0.0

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

	var blaster_scene := load("res://assets/models/weapons/blaster_frontier.glb") as PackedScene
	if blaster_scene != null:
		blaster_node = blaster_scene.instantiate() as Node3D
		blaster_node.position = BLASTER_REST_POS
		blaster_node.rotation_degrees = BLASTER_REST_ROT
		add_child(blaster_node)
		for node in blaster_node.find_children("*", "VisualInstance3D", true, false):
			(node as VisualInstance3D).layers = 2
	set_weapon_mode(0)


func set_weapon_mode(mode: int) -> void:
	_weapon_mode = mode
	var show_custom_saber: bool = (mode == 0 and _custom_weapon_kind == "lightsaber" and custom_weapon_node != null)
	var show_custom_blaster: bool = (mode == 1 and _custom_weapon_kind == "blaster" and custom_weapon_node != null)
	if saber != null:
		saber.visible = (mode == 0)
		if saber.hilt_node != null:
			saber.hilt_node.visible = not show_custom_saber
	if blaster_node != null:
		blaster_node.visible = (mode == 1) and not show_custom_blaster
	if custom_weapon_node != null:
		custom_weapon_node.visible = show_custom_saber or show_custom_blaster


func set_custom_weapon_mesh(mesh: ArrayMesh, kind: String) -> void:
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


func set_blocking(blocking: bool) -> void:
	_blocking = blocking
	_ads = blocking


func add_sway(mouse_delta: Vector2) -> void:
	_sway += mouse_delta * 0.0012
	_sway.x = clampf(_sway.x, -0.048, 0.048)
	_sway.y = clampf(_sway.y, -0.038, 0.038)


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
	# 3-phase timing: 0..0.18 anticipation -> 0.18..0.52 whip-snap slash -> 0.52..1.0 follow-through recovery
	var p_wind := Vector3(0.38, 0.24, -0.44)
	var r_wind := Vector3(-24.0, -32.0, -68.0)
	var p_end := Vector3(-0.46, -0.22, -0.64)
	var r_end := Vector3(48.0, 54.0, 118.0)
	var kick_apex := Vector2(deg_to_rad(-1.2), deg_to_rad(2.1))

	if step == 2:
		# Rising backhand: low-left -> high-right
		p_wind = Vector3(-0.40, -0.26, -0.46)
		r_wind = Vector3(32.0, 44.0, 110.0)
		p_end = Vector3(0.38, 0.26, -0.62)
		r_end = Vector3(-28.0, -40.0, -72.0)
		kick_apex = Vector2(deg_to_rad(1.0), deg_to_rad(-2.0))
	elif step == 3:
		# Heavy overhead cleave straight through center
		p_wind = Vector3(0.04, 0.36, -0.40)
		r_wind = Vector3(-62.0, 4.0, -10.0)
		p_end = Vector3(-0.08, -0.34, -0.68)
		r_end = Vector3(68.0, 8.0, 22.0)
		kick_apex = Vector2(deg_to_rad(-2.2), deg_to_rad(0.8))

	var q_rest := Quaternion.from_euler(SABER_REST_ROT * (PI / 180.0))
	var q_wind := Quaternion.from_euler(r_wind * (PI / 180.0))
	var q_end := Quaternion.from_euler(r_end * (PI / 180.0))

	if u < 0.18:
		var k: float = smoothstep(0.0, 1.0, u / 0.18)
		return {"pos": SABER_REST_POS.lerp(p_wind, k), "quat": q_rest.slerp(q_wind, k), "kick": Vector2.ZERO, "trail": false}
	elif u < 0.52:
		var k: float = (u - 0.18) / 0.34
		# Fast whip-snap easing (cubic out) with slight forward arc bow across center crosshair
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

	var bob_amp: float = clampf(speed / 7.5, 0.0, 1.0) * (0.016 if on_floor else 0.004)
	_bob_phase += delta * (3.8 + speed * 1.15)
	var bob := Vector3(cos(_bob_phase * 0.5) * bob_amp, absf(sin(_bob_phase)) * bob_amp * 0.85, 0.0)
	var sway_off := Vector3(-_sway.x, _sway.y, 0.0)
	var sway_q := Quaternion.from_euler(Vector3(_sway.y * 1.4, -_sway.x * 1.8, 0.0))

	if saber != null and _weapon_mode == 0:
		if _swing_active:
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
		var t_b: float = 1.0 - exp(-14.0 * delta)
		var b_base: Vector3 = BLASTER_ADS_POS if _ads else BLASTER_REST_POS
		var b_tgt: Vector3 = b_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.09)
		blaster_node.position = blaster_node.position.lerp(b_tgt, t_b)
		blaster_node.rotation_degrees = BLASTER_REST_ROT + Vector3(-_blaster_recoil * 16.0, 0.0, 0.0)

	if custom_weapon_node != null and custom_weapon_node.visible:
		if _custom_weapon_kind == "blaster":
			var t_cb: float = 1.0 - exp(-14.0 * delta)
			var cb_base: Vector3 = BLASTER_ADS_POS if _ads else BLASTER_REST_POS
			var cb_tgt: Vector3 = cb_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.09)
			custom_weapon_node.position = custom_weapon_node.position.lerp(cb_tgt, t_cb)
			custom_weapon_node.rotation_degrees = Vector3(-90.0 + _blaster_recoil * 16.0, 0.0, 0.0)
		else:
			custom_weapon_node.position = _cur_saber_pos
			custom_weapon_node.quaternion = _cur_saber_quat
