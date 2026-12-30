class_name RemoteHero
extends Node3D

# Represents a connected Co-op squadmate in Mos Vespera.
# Smoothly interpolates position/yaw, drives HeroAnimator + Lightsaber (matching their
# locked hero's kyber color), and shows a quiet floating nameplate / [DOWNED - Hold E].

var peer_id: int = 0
var display_name: String = "Pilot"
var archetype: String = "Force Exile"
var is_downed: bool = false
var _has_force: bool = true

var _target_pos: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _animator: HeroAnimator
var _model_root: Node3D
var _saber: Lightsaber
var _blaster: Node3D
var _nameplate: Label3D
var _has_state: bool = false


func setup(pid: int, hero_data: Dictionary) -> void:
	peer_id = pid
	display_name = str(hero_data.get("name", "Hero"))
	archetype = str(hero_data.get("archetype", "Force Exile"))
	_has_force = HeroStats.dict_has_force_access(hero_data)
	add_to_group("remote_heroes")

	var model_path: String = HeroStats.resolve_model_path(hero_data)
	var hero_scene := load(model_path) as PackedScene
	if hero_scene == null:
		hero_scene = load(HeroStats.DEFAULT_MODEL_PATH) as PackedScene
	if hero_scene != null:
		_model_root = hero_scene.instantiate() as Node3D
		add_child(_model_root)
		HeroAppearance.apply_to_model(_model_root, hero_data.get("appearance", HeroAppearance.default_appearance()), 1)
		_animator = HeroAnimator.new()
		add_child(_animator)
		_animator.setup(_model_root)

		var skels := _model_root.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			var att := BoneAttachment3D.new()
			att.bone_name = "WeaponSocket.R"
			(skels[0] as Skeleton3D).add_child(att)

			_saber = Lightsaber.new()
			var kcol: Color = AccountStore.get_kyber_color(str(hero_data.get("kyber_id", "cobalt")))
			_saber.blade_color = kcol
			att.add_child(_saber)
			_saber.visible = _has_force
			_saber.set_ignited(_has_force, true)

			var b_scene := load("res://assets/models/weapons/blaster_frontier.glb") as PackedScene
			if b_scene != null:
				_blaster = b_scene.instantiate() as Node3D
				_blaster.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				_blaster.visible = not _has_force
				att.add_child(_blaster)

	_nameplate = Label3D.new()
	_nameplate.position = Vector3(0.0, 2.08, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.font_size = 24
	_nameplate.outline_size = 4
	_nameplate.modulate = Color(0.94, 0.90, 0.84)
	_nameplate.text = "%s · %s" % [display_name, archetype]
	add_child(_nameplate)


func apply_net_state(pos: Vector3, yaw: float, _pitch: float, loco: StringName, weap: int, ignited: bool, _blocking: bool, downed: bool, _hp: float) -> void:
	if not _has_state:
		global_position = pos
		rotation.y = yaw
		_has_state = true
	_target_pos = pos
	_target_yaw = yaw
	is_downed = downed
	if _animator != null:
		_animator.update_locomotion(&"crouch_idle" if downed else loco)
	if _saber != null:
		var show_saber: bool = _has_force and (weap == 0)
		_saber.visible = show_saber
		_saber.set_ignited(show_saber and ignited and not downed)
	if _blaster != null:
		_blaster.visible = (weap == 1) or (not _has_force and weap == 0)
	if _nameplate != null:
		if downed:
			_nameplate.text = "%s · Downed [Hold E]" % display_name
			_nameplate.modulate = Color(0.95, 0.68, 0.24)
		else:
			_nameplate.text = "%s · %s" % [display_name, archetype]
			_nameplate.modulate = Color(0.94, 0.90, 0.84)


func apply_appearance(appearance_raw: Variant, new_kyber_id: String = "") -> void:
	var app: Dictionary = HeroAppearance.sanitize(appearance_raw, new_kyber_id)
	if _model_root != null:
		HeroAppearance.apply_to_model(_model_root, app, 1)
	if _saber != null:
		var kcol: Color = AccountStore.get_kyber_color(str(app["kyber_id"]))
		_saber.blade_color = kcol
		if _saber.blade_mat != null:
			_saber.blade_mat.set_shader_parameter("blade_color", Vector3(kcol.r, kcol.g, kcol.b))
		if _saber.glow_light != null:
			_saber.glow_light.light_color = kcol
		if _saber.trail != null:
			_saber.trail.set_color(kcol)


func play_remote_combat(action_name: StringName) -> void:
	if _animator != null:
		var heavy: bool = action_name == &"saber_swing_3"
		_animator.play_action_oneshot(action_name, heavy, 0.03, 0.14, HeroController.FORCE_PUSH_ANIM_SPEED if action_name == &"force_push" else 1.0)


func _process(delta: float) -> void:
	if not _has_state:
		return
	var t: float = 1.0 - exp(-14.0 * delta)
	global_position = global_position.lerp(_target_pos, t)
	rotation.y = lerp_angle(rotation.y, _target_yaw, t)
