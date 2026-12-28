class_name FirstPersonRig
extends Node3D

# Crisp First-Person weapon rig parented to Camera3D.
# Mirrors 3P lightsaber holding, ignition, 3-hit directional slashes, guard, and
# blaster-bolt deflection parries with juicy bob & mouse sway.

const SABER_REST_POS := Vector3(0.32, -0.34, -0.56)
const SABER_REST_ROT := Vector3(12.0, 22.0, 26.0)
const SABER_BLOCK_POS := Vector3(0.06, -0.16, -0.46)
const SABER_BLOCK_ROT := Vector3(4.0, 12.0, 62.0)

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
var _action_tween: Tween
var _saber_offset_pos: Vector3 = Vector3.ZERO
var _saber_offset_rot: Vector3 = Vector3.ZERO
var _blaster_recoil: float = 0.0


func _ready() -> void:
	saber = Lightsaber.new()
	saber.is_first_person = true
	saber.position = SABER_REST_POS
	saber.rotation_degrees = SABER_REST_ROT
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
		# Custom voxel weapons extend along +Y in grid space; rotate -90° around X so barrel aims down -Z
		custom_weapon_node.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	else:
		custom_weapon_node.position = SABER_REST_POS
		custom_weapon_node.rotation_degrees = SABER_REST_ROT
	add_child(custom_weapon_node)
	set_weapon_mode(_weapon_mode)


func set_saber_ignited(ignited: bool) -> void:
	if saber != null:
		saber.set_ignited(ignited)


func set_blocking(blocking: bool) -> void:
	_blocking = blocking
	_ads = blocking


func add_sway(mouse_delta: Vector2) -> void:
	_sway += mouse_delta * 0.0014
	_sway.x = clampf(_sway.x, -0.055, 0.055)
	_sway.y = clampf(_sway.y, -0.045, 0.045)


func play_swing(combo_step: int) -> void:
	if _action_tween != null:
		_action_tween.kill()
	_action_tween = create_tween()
	match combo_step:
		1:
			# Forehand Right-High -> Left-Low slash
			_action_tween.tween_method(_set_saber_pose, Vector3(0.28, 0.22, -0.04), Vector3(0.28, 0.22, -0.04), 0.01)
			_saber_offset_pos = Vector3(0.28, 0.22, -0.04)
			_saber_offset_rot = Vector3(-18.0, -24.0, -48.0)
			_action_tween.tween_property(self, "_saber_offset_pos", Vector3(-0.46, -0.22, -0.10), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_action_tween.parallel().tween_property(self, "_saber_offset_rot", Vector3(38.0, 48.0, 96.0), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		2:
			# Backhand Left-Low -> Right-High rising slash
			_saber_offset_pos = Vector3(-0.42, -0.20, -0.06)
			_saber_offset_rot = Vector3(26.0, 38.0, 88.0)
			_action_tween.tween_property(self, "_saber_offset_pos", Vector3(0.28, 0.24, -0.10), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_action_tween.parallel().tween_property(self, "_saber_offset_rot", Vector3(-22.0, -34.0, -56.0), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_:
			# Heavy overhead cleave!
			_saber_offset_pos = Vector3(-0.08, 0.36, -0.06)
			_saber_offset_rot = Vector3(-56.0, 0.0, -18.0)
			_action_tween.tween_property(self, "_saber_offset_pos", Vector3(-0.16, -0.32, -0.14), 0.20).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			_action_tween.parallel().tween_property(self, "_saber_offset_rot", Vector3(58.0, 12.0, 26.0), 0.20).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	_action_tween.tween_property(self, "_saber_offset_pos", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(self, "_saber_offset_rot", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_deflect(direction: StringName) -> void:
	if _action_tween != null:
		_action_tween.kill()
	_action_tween = create_tween()
	var d_pos := Vector3(-0.18, 0.14, 0.02)
	var d_rot := Vector3(-16.0, 12.0, 42.0)
	if direction == &"high_right":
		d_pos = Vector3(0.20, 0.12, 0.02)
		d_rot = Vector3(-14.0, -18.0, -48.0)
	elif direction == &"low":
		d_pos = Vector3(-0.04, -0.16, 0.04)
		d_rot = Vector3(24.0, 0.0, 108.0)
	_saber_offset_pos = d_pos
	_saber_offset_rot = d_rot
	_action_tween.tween_property(self, "_saber_offset_pos", Vector3.ZERO, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_action_tween.parallel().tween_property(self, "_saber_offset_rot", Vector3.ZERO, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_blaster_recoil() -> void:
	_blaster_recoil = 1.0


func _set_saber_pose(p: Vector3) -> void:
	_saber_offset_pos = p


func update_motion(delta: float, speed: float, on_floor: bool) -> void:
	var t_sway: float = 1.0 - exp(-10.0 * delta)
	_sway = _sway.lerp(Vector2.ZERO, t_sway)
	_blaster_recoil = maxf(0.0, _blaster_recoil - delta * 6.5)

	var bob_amp: float = clampf(speed / 7.5, 0.0, 1.0) * (0.018 if on_floor else 0.004)
	_bob_phase += delta * (4.0 + speed * 1.15)
	var bob := Vector3(cos(_bob_phase * 0.5) * bob_amp, absf(sin(_bob_phase)) * bob_amp, 0.0)

	var t_pose: float = 1.0 - exp(-14.0 * delta)
	if saber != null and _weapon_mode == 0:
		var base_p: Vector3 = SABER_BLOCK_POS if _blocking else SABER_REST_POS
		var base_r: Vector3 = SABER_BLOCK_ROT if _blocking else SABER_REST_ROT
		var tgt_p: Vector3 = base_p + _saber_offset_pos + bob + Vector3(-_sway.x, _sway.y, 0.0)
		var tgt_r: Vector3 = base_r + _saber_offset_rot + Vector3(_sway.y * 85.0, -_sway.x * 110.0, 0.0)
		saber.position = saber.position.lerp(tgt_p, t_pose)
		saber.rotation_degrees = saber.rotation_degrees.lerp(tgt_r, t_pose)

	if blaster_node != null and _weapon_mode == 1:
		var b_base: Vector3 = BLASTER_ADS_POS if _ads else BLASTER_REST_POS
		var b_tgt: Vector3 = b_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.09)
		blaster_node.position = blaster_node.position.lerp(b_tgt, t_pose)
		blaster_node.rotation_degrees = BLASTER_REST_ROT + Vector3(-_blaster_recoil * 16.0, 0.0, 0.0)

	if custom_weapon_node != null and custom_weapon_node.visible:
		if _custom_weapon_kind == "blaster":
			var cb_base: Vector3 = BLASTER_ADS_POS if _ads else BLASTER_REST_POS
			var cb_tgt: Vector3 = cb_base + bob + Vector3(-_sway.x, _sway.y, _blaster_recoil * 0.09)
			custom_weapon_node.position = custom_weapon_node.position.lerp(cb_tgt, t_pose)
			custom_weapon_node.rotation_degrees = Vector3(-90.0 + _blaster_recoil * 16.0, 0.0, 0.0)
		else:
			var cs_base: Vector3 = SABER_BLOCK_POS if _blocking else SABER_REST_POS
			var cs_rot: Vector3 = SABER_BLOCK_ROT if _blocking else SABER_REST_ROT
			var cs_tgt: Vector3 = cs_base + _saber_offset_pos + bob + Vector3(-_sway.x, _sway.y, 0.0)
			var cs_rtgt: Vector3 = cs_rot + _saber_offset_rot + Vector3(_sway.y * 85.0, -_sway.x * 110.0, 0.0)
			custom_weapon_node.position = custom_weapon_node.position.lerp(cs_tgt, t_pose)
			custom_weapon_node.rotation_degrees = custom_weapon_node.rotation_degrees.lerp(cs_rtgt, t_pose)
