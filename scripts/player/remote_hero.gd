class_name RemoteHero
extends Node3D

# Represents a connected Co-op squadmate in Mos Vespera.
# Smoothly interpolates position/yaw, drives HeroAnimator + Lightsaber (matching their
# locked hero's kyber color), and shows a quiet floating nameplate / [DOWNED - Hold E].

var peer_id: int = 0
var coop: CoopSync  # turns what a friend sends into positions of this world; without it they are used as they are
var place: String = ""
var display_name: String = "Pilot"
var archetype: String = "Force Exile"
var is_downed: bool = false
var _has_force: bool = true

var _target_pos: Vector3 = Vector3.ZERO
var _target_yaw: float = 0.0
var _pos: Vector3 = Vector3.ZERO  # smoothed, still relative to place
var _yaw: float = 0.0
var _target_lean: float = 0.0
var _lean: float = 0.0
var _animator: HeroAnimator
var _model_root: Node3D
var _saber: Lightsaber
var _blaster: Node3D
var _machine_gun: RotaryBarrels
var _nameplate: Label3D
var _talk_symbol: Sprite3D
var _has_state: bool = false
var fire: HeroFire
var seat: Array = []  # what CrewSeats got from them


func setup(pid: int, hero_data: Dictionary) -> void:
	peer_id = pid
	display_name = str(hero_data.get("name", "Hero"))
	archetype = str(hero_data.get("archetype", "Force Exile"))
	_has_force = HeroStats.dict_has_force_access(hero_data)
	add_to_group("remote_heroes")
	process_physics_priority = 10  # after the ship they may be in has moved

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

			var b_scene := load("res://assets/models/weapons/blaster_dl44.glb") as PackedScene
			if b_scene != null:
				_blaster = b_scene.instantiate() as Node3D
				_blaster.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				_blaster.visible = not _has_force
				att.add_child(_blaster)

	fire = HeroFire.new()
	add_child(fire)

	_nameplate = Label3D.new()
	_nameplate.position = Vector3(0.0, 2.08, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.font_size = 24
	_nameplate.outline_size = 4
	_nameplate.modulate = Color(0.94, 0.90, 0.84)
	_nameplate.text = "%s · %s" % [display_name, archetype]
	add_child(_nameplate)

	_talk_symbol = Sprite3D.new()
	_talk_symbol.texture = CommsVoice.ICON
	_talk_symbol.modulate = FrontierTheme.COL_BRASS_BRIGHT
	_talk_symbol.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_talk_symbol.pixel_size = 0.0035
	_talk_symbol.position = Vector3(0.0, 2.36, 0.0)
	_talk_symbol.visible = false
	add_child(_talk_symbol)


func apply_net_state(pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, _blocking: bool, downed: bool, _hp: float, new_place: String = "", lean: float = 0.0) -> void:
	# New ground under the feet, or a jump (teleport, edge of the wrapped world): no gliding there
	var jumped: bool = not _has_state or new_place != place or pos.distance_to(_target_pos) > 40.0
	place = new_place
	_target_pos = pos
	_target_yaw = yaw
	_target_lean = lean
	is_downed = downed
	if jumped:
		_pos = pos
		_yaw = yaw
		_has_state = true
		_place_model()
		reset_physics_interpolation()
	if _animator != null:
		_animator.set_aim_pitch(pitch)
		var sits: bool = not seat.is_empty() and seat[0] == place and not downed
		var how: StringName = loco if loco in [&"seated", &"astride"] else &""
		if sits and (how != &"" or seat[1] == &"helm"):
			how = seat[1]
		_animator.set_sitting(how, seat[4] if sits else 0.45)
		_animator.set_look(seat[5] if sits and seat[3] < 0 else 0.0, seat[6] if sits else 0.0)
		_animator.set_armed(how != &"" and weap != HeroController.WeaponMode.UNARMED)
		_animator.update_locomotion(&"crouch_idle" if downed else (loco if how == &"" else (&"blaster_idle_aim" if weap == HeroController.WeaponMode.BLASTER else &"idle_unarmed")))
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


func show_talking(on: bool) -> void:
	_talk_symbol.visible = on


## The friend's own game says for how long they still burn
func show_fire(sec: float) -> void:
	if sec <= 0.0:
		fire.put_out()
	elif _animator != null:
		fire.ignite(0.1, _animator)
		fire.left = minf(sec, 20.0)


# Their shots tell which gun they hold: the machine gun replaces the pistol in their hand until they fire another one
func show_shot_gun(repeater: bool) -> void:
	if repeater == (_machine_gun != null) or _blaster == null:
		if _machine_gun != null:
			_machine_gun.flash()
		return
	var hand: Node = _blaster.get_parent()
	var gun: Node3D = ModularCatalog.build_assembled_mesh("weapon", "z6_repeater" if repeater else "dl44_pistol", {})
	gun.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	gun.visible = _blaster.visible
	_blaster.queue_free()
	_blaster = gun
	hand.add_child(gun)
	_machine_gun = gun.get_node_or_null("RotaryBarrels")
	if _animator != null:
		_animator.hold_heavy_gun(gun if repeater else null)


func play_remote_combat(action_name: StringName) -> void:
	if _animator != null:
		var heavy: bool = action_name == &"saber_swing_3"
		_animator.play_action_oneshot(action_name, heavy, 0.03, 0.14, HeroController.FORCE_PUSH_ANIM_SPEED if action_name == &"force_push" else 1.0)


# Out and back, only to look at: the damage is done in their own game
func throw_saber(from: Vector3, to: Vector3) -> void:
	if _saber == null or not _saber.visible:
		return
	var thrown := Lightsaber.new()
	thrown.blade_color = _saber.blade_color
	get_parent().add_child(thrown)
	thrown.global_position = from
	thrown.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	thrown.set_ignited(true, true)
	var sec: float = clampf(from.distance_to(to) / 42.0, 0.14, 0.36)
	var tw := thrown.create_tween()
	tw.tween_property(thrown, "global_position", to, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(thrown, "rotation_degrees:y", 2160.0, sec * 2.0)
	tw.tween_property(thrown, "global_position", from, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(thrown.queue_free)
	play_remote_combat(&"force_push")


func _physics_process(delta: float) -> void:
	if not _has_state:
		return
	var t: float = 1.0 - exp(-14.0 * delta)
	_pos = _pos.lerp(_target_pos, t)
	_yaw = lerp_angle(_yaw, _target_yaw, t)
	_lean = lerpf(_lean, _target_lean, t)
	if _animator != null:
		_animator.set_lean(_lean)
	if _machine_gun != null:
		_machine_gun.follow_shots(delta)
	_place_model()


func _place_model() -> void:
	var xf: Variant = Transform3D(Basis(Vector3.UP, _yaw), _pos)
	if coop != null:
		xf = coop.to_world(peer_id, place, xf)
	visible = xf != null
	if xf == null:
		return
	# The nearest copy of the wrapped world changed
	var far: bool = is_inside_tree() and global_position.distance_to(xf.origin) > 200.0
	global_transform = xf
	if far:
		reset_physics_interpolation()
