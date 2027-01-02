class_name HeroController
extends CharacterBody3D

# Flagship playable hero controller for Star Wars: Wild Space.
# Features:
#  - Dual Camera (V): crisp First-Person rig + collision-safe Third-Person SpringArm3D
#  - Movement: Walk, Sprint, Crouch + Slide, Dodge Roll (0.28s i-frames),
#    Force Double Jump, Jetpack Flight (fuel + particles + audio loop), Grapple Hook (G)
#  - Combat: 3-hit buffered Lightsaber combo, Ignite/Retract (R), Hold Block + Timed Perfect
#    Blaster-Bolt Deflect (RMB) redirecting shots toward aim reticle, Blaster (2), Force Push (F)

const WALK_SPEED: float = 5.6
const SPRINT_SPEED: float = 9.2
const CROUCH_SPEED: float = 2.9
const SLIDE_SPEED: float = 13.8
const SLIDE_DURATION: float = 0.62
const SLIDE_STAMINA: float = 20.0
const SLIDE_COOLDOWN: float = 0.85
const MAX_STEP_HEIGHT: float = 0.58
const CLIMB_UP_SPEED: float = 3.4
const CLIMB_SHIMMY_SPEED: float = 2.4
const CLIMB_WALL_OFFSET: float = 0.44
const CLIMB_MAX_SLOPE_Y: float = 0.62  # 52 degrees, the same as floor_max_angle: whatever is too steep to walk on can be climbed
const CLIMB_MAX_OVERHANG_Y: float = -0.5
const AIR_JUMP_STAMINA: float = 14.0
const LEAN_OFFSET: float = 0.45  # metres the camera and weapon move sideways
const LEAN_ROLL: float = 9.0  # degrees
const ROLL_SPEED: float = 11.8
const JUMP_VEL: float = 7.4
const DOUBLE_JUMP_VEL: float = 7.8
const GRAVITY: float = 20.5
const JETPACK_ACCEL: float = 54.0
const JETPACK_MAX_UP: float = 15.0
const GRAPPLE_RANGE: float = 32.0
const GRAPPLE_SPEED: float = 24.5
const GRAPPLE_STAMINA_COST: float = 18.0
const GRAPPLE_COOLDOWN: float = 2.6
const GRAPPLE_MAX_DURATION: float = 1.65
const PERFECT_DEFLECT_WINDOW: float = 0.26
const COMBO_WINDOW: float = 0.52

enum WeaponMode { LIGHTSABER = 0, BLASTER = 1, UNARMED = 2, GRENADE = 3 }
enum ClimbState { NONE = 0, FREE_CLIMB = 1, LEDGE_HANG = 2, LEDGE_MANTLE = 3 }

@export var mouse_sensitivity: float = 0.0024
@export var max_step_height: float = MAX_STEP_HEIGHT

var weapon_mode: WeaponMode = WeaponMode.LIGHTSABER
var climb_state: ClimbState = ClimbState.NONE
var is_first_person: bool = false
var is_crouching: bool = false
var is_rolling: bool = false
var is_sliding: bool = false
var is_climbing: bool = false
var is_mantling: bool = false
var _live_weapon_hash: int = 0
var is_plunging: bool = false
var is_blocking: bool = false
var is_jetpacking: bool = false
var is_grappling: bool = false
var double_jump_available: bool = true
var _air_jumps_left: int = 0
var _death_tween: Tween
var _plunge_start_y: float = 0.0
var _step_cam_offset: float = 0.0
var _was_on_floor: bool = true
var _prev_vel_y: float = 0.0

var stamina: float = 100.0
var max_stamina: float = 100.0
var stamina_regen_rate: float = 22.0
var jetpack_fuel: float = 100.0
var max_jetpack_fuel: float = 100.0
var is_downed: bool = false
var downed_timer: float = 0.0
var is_sprinting: bool = false
var _sprint_exhausted: bool = false
var _stamina_regen_delay: float = 0.0
var _force_push_bonus: float = 1.0
var _blaster_cd_mult: float = 1.0
var _revive_target_peer: int = -1
var _revive_progress: float = 0.0
var _last_revive_visible: bool = false
var _last_sent_pos: Vector3 = Vector3.ZERO
var _guard_break_timer: float = 0.0
var _base_max_hp: float = 120.0
var _custom_helmet_mesh: MeshInstance3D
var _custom_helmet_root_3p: Node3D
var _custom_armor_mesh: MeshInstance3D
var _custom_armor_root_3p: Node3D
var _custom_weapon_mesh: MeshInstance3D
var _custom_weapon_root_3p: Node3D
var _grenade_mesh_3p: Node3D
var _grenade_arc_mi: MeshInstance3D
var _grenade_arc_mesh: ImmediateMesh
var _grenade_ring_mi: MeshInstance3D
var active_blaster_slot: int = 0
var _custom_weapon_name: String = ""
var _custom_weapon_kind: String = ""  # "" | "blaster" | "lightsaber"
var _custom_dps_mult: float = 1.0
var _custom_fire_rate_mult: float = 1.0
# The machine gun (see "repeater" in ModularCatalog): barrels spin up while the trigger is held, and too much fire overheats it
const REPEATER_COOL_SEC: float = 3.2
const REPEATER_LOCK_SEC: float = 2.4  # from overheated to cold, no shot before that
var repeater: Dictionary = {}  # empty for every other weapon
var repeater_heat: float = 0.0
var repeater_overheated: bool = false
var _repeater_heat_mult: float = 1.0
var _repeater_spin: float = 0.0
var _repeater_hold: float = 0.0
var _repeater_guns: Array[RotaryBarrels] = []  # in the hero's hands and in front of the camera
var _repeater_audio: AudioStreamPlayer
var _custom_crit_bonus: float = 0.0
var _custom_bolt_speed: float = 46.0
var _custom_ads_fov: float = 64.0
var _custom_stun_bolts: bool = false
var _custom_overcharge: bool = false
var _is_scoped_sniper: bool = false
var _sniper_zoom_fov: float = 18.0
var _grapple_claw: Node3D
var _grapple_cable_mi: MeshInstance3D
var _grapple_cable_mesh: ImmediateMesh
var _grapple_launch_t: float = 0.0
var _grapple_latched: bool = false
var _grapple_hand_bone: BoneAttachment3D
var grenade_count: int = 0
var max_grenades: int = 5
var equipped_grenade: Dictionary = {"name": "Thermal Detonator", "kind": "thermal", "damage": 76.0, "radius": 8.5, "fuse": 1.8, "impact_fuse": false}
var _grenade_cd: float = 0.0
var _grenade_regen_t: float = 0.0
var _tk_net_accum: float = 0.0
var stats: HeroStats = HeroStats.new()
var equipped_ship_id: String = "yt1300"
var _move_speed_mult: float = 1.0
var _melee_mult: float = 1.0
var _block_cost_mult: float = 1.0
var _bacta_cooldown: float = 0.0
var _pulse_cooldown: float = 0.0
var _cloak_timer: float = 0.0
var _cloak_cooldown: float = 0.0
var equipped_hud_chips: PackedStringArray = PackedStringArray()
var equipped_gadgets: PackedStringArray = PackedStringArray()
var studio_open: bool = false:
	set(open):
		studio_open = open
		jump_locked = jump_locked or open
var jump_locked: bool = false  # Space was used in a menu or dialogue: no jump until it is released

var _yaw: float = 0.0
var _pitch: float = -0.14
var _roll_timer: float = 0.0
var _roll_dir: Vector3 = Vector3.FORWARD
var _slide_timer: float = 0.0
var _slide_dir: Vector3 = Vector3.FORWARD
var _slide_cooldown: float = 0.0
var _slide_chain_timer: float = 0.0
var _slide_strike_timer: float = 0.0
var _slide_roll_rad: float = 0.0
var _crouch_height_t: float = 0.0
var _mantle_start: Vector3 = Vector3.ZERO
var _mantle_mid: Vector3 = Vector3.ZERO
var _mantle_end: Vector3 = Vector3.ZERO
var _mantle_t: float = 0.0
var _mantle_dur: float = 0.44
var _climb_wall_normal: Vector3 = Vector3.FORWARD
var _climb_wall_pos: Vector3 = Vector3.ZERO
var _climb_ledge_top: Vector3 = Vector3.ZERO
var _climb_lost_t: float = 0.0  # seconds without a surface in reach
var _climb_jump_released: bool = true  # after letting go with jump, the key must come up before grabbing on again
var _lean: float = 0.0  # -1 left .. 1 right
var _climb_regrab_cd: float = 0.0
var _climb_weapon_holstered: bool = false
var _climb_saved_weapon: WeaponMode = WeaponMode.LIGHTSABER
var _climb_saved_ignited: bool = false
var _climb_anim_state: StringName = &"climb_wall_idle"
var _deflect_window_timer: float = 0.0
var _attack_timer: float = 0.0
var _attack_active_end: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _queued_attack: bool = false
var _blaster_cooldown: float = 0.0
var _force_cooldown: float = 0.0
var _saber_throw_cooldown: float = 0.0
var _saber_thrown_out: bool = false
var _custom_grapple_reach_bonus: float = 0.0
var _custom_grapple_cd_mult: float = 1.0
var _double_jump_hint_cd: float = 0.0
var _step_timer: float = 0.0
var _grapple_point: Vector3 = Vector3.ZERO
var _grapple_cooldown: float = 0.0
var _grapple_timer: float = 0.0
var _tk_active: bool = false
var _tk_target: Node3D = null
var _tk_mass_kg: float = 20.0
var _tk_hold_dist: float = 6.5
var _tk_vel: Vector3 = Vector3.ZERO
var _tk_is_ship: bool = false
var _tk_is_vehicle: bool = false
var _tk_beam: MeshInstance3D
var _tk_ring: MeshInstance3D
var _tk_hint_cd: float = 0.0
var _mounted_vehicle: bool = false
var is_sitting: bool = false  # as a passenger, see CrewSeats
var _gravity_ship: Node3D = null
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _spawn_pos: Vector3 = Vector3.ZERO
var _last_deflect_dir: StringName = &"high_left"
var _deflect_count: int = 0
var _last_ui_hp: float = -1.0
var _last_ui_max_hp: float = -1.0
var _last_ui_stam: float = -1.0
var _last_ui_max_stam: float = -1.0
var _last_ui_fuel: float = -1.0
var _last_ui_max_fuel: float = -1.0
var _last_ui_wname: String = ""
var _last_ui_ignited: bool = false
var _last_ui_blocking: bool = false
var _last_ui_perfect: bool = false
var _last_ui_grenade_count: int = -1
var _last_ui_grenade_name: String = ""
var _stamina_buff_timer: float = 0.0
var _hp_regen_buff_timer: float = 0.0

var health: HealthComponent
var collision_shape: CollisionShape3D
var model_root: Node3D
var _loaded_model_path: String = ""
var animator: HeroAnimator
var saber_3p: Lightsaber
var blaster_3p: Node3D
var head_pivot: Node3D
var spring_arm: SpringArm3D
var cam_3p: Camera3D
var cam_1p: Camera3D
var fp_rig: FirstPersonRig
var jetpack_audio: AudioStreamPlayer
var jetpack_fx: GPUParticles3D
var _jetpack_mesh_node: Node3D
var slide_fx: GPUParticles3D
var grapple_beam: MeshInstance3D
var fire: HeroFire
var _tossed: float = 0.0  # seconds since something threw the hero through the air, 0 = on their own feet


func _ready() -> void:
	_spawn_pos = global_position
	floor_snap_length = 0.32
	floor_max_angle = deg_to_rad(52.0)
	collision_layer = 1 << 1  # layer 2: player
	collision_mask = (1 << 0) | (1 << 3)  # world + enemies

	health = get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		health = HealthComponent.new()
		health.name = "HealthComponent"
		health.max_hp = 100.0
		add_child(health)
	health.died.connect(_on_died)

	_build_rig()
	is_first_person = GameSettings.prefer_first_person if GameSettings != null else true
	_apply_camera_mode()
	GameEvents.camera_mode_changed.emit(is_first_person)
	_refresh_derived_stats(true)
	GameEvents.request_shake.connect(add_trauma)
	GameEvents.blueprint_equipped.connect(_on_blueprint_equipped)
	GameEvents.modular_loadout_applied.connect(_on_modular_loadout_applied)
	_emit_ui_state(true)
	_emit_progression_state()
	call_deferred("_ensure_mouse_captured")


func _ensure_mouse_captured() -> void:
	if DisplayServer.get_name().begins_with("headless"):
		return
	if not studio_open and not get_tree().paused and visible:
		GameSettings.capture_mouse_if_focused()


func _exit_tree() -> void:
	strip_loaner_gear("session ended")
	if GameSettings != null:
		GameSettings.release_mouse()


func _build_rig() -> void:
	collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.36
		cap.height = 1.78
		collision_shape.shape = cap
		collision_shape.position = Vector3(0.0, 0.89, 0.0)
		add_child(collision_shape)

	# 3P Blender Hero Model (per-hero-identity GLB)
	_load_hero_model(HeroStats.DEFAULT_MODEL_PATH)

	_grenade_arc_mesh = ImmediateMesh.new()
	_grenade_arc_mi = MeshInstance3D.new()
	_grenade_arc_mi.name = "GrenadeAimArc"
	_grenade_arc_mi.top_level = true
	_grenade_arc_mi.mesh = _grenade_arc_mesh
	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.albedo_color = Color(1.0, 0.72, 0.24, 0.92)
	arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grenade_arc_mi.material_override = arc_mat
	_grenade_arc_mi.visible = false
	add_child(_grenade_arc_mi)

	_grenade_ring_mi = MeshInstance3D.new()
	_grenade_ring_mi.name = "GrenadeAimRing"
	_grenade_ring_mi.top_level = true
	var ring_tm := TorusMesh.new()
	ring_tm.inner_radius = 0.55; ring_tm.outer_radius = 0.70; ring_tm.rings = 24; ring_tm.ring_segments = 6
	ring_tm.material = arc_mat
	_grenade_ring_mi.mesh = ring_tm
	_grenade_ring_mi.visible = false
	add_child(_grenade_ring_mi)

	# Camera Rig: HeadPivot -> (SpringArm3D -> Cam3P) + (Cam1P -> FirstPersonRig)
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.56, 0.0)
	add_child(head_pivot)

	spring_arm = SpringArm3D.new()
	spring_arm.name = "SpringArm3D"
	spring_arm.spring_length = 3.6
	spring_arm.position = Vector3(0.56, 0.22, 0.0)
	spring_arm.collision_mask = 1 << 0  # world only
	var sp := SphereShape3D.new()
	sp.radius = 0.24
	spring_arm.shape = sp
	head_pivot.add_child(spring_arm)

	cam_3p = Camera3D.new()
	cam_3p.name = "Camera3P"
	cam_3p.fov = 68.0
	cam_3p.near = 0.1
	cam_3p.far = 8000.0
	cam_3p.cull_mask = 1  # world + 3P hero only (hides FP rig on layer 2)
	spring_arm.add_child(cam_3p)

	cam_1p = Camera3D.new()
	cam_1p.name = "Camera1P"
	cam_1p.fov = 76.0
	cam_1p.near = 0.06
	cam_1p.far = 8000.0
	cam_1p.cull_mask = (1 << 0) | (1 << 1)  # sees world + FP rig (hides 3P hero body placed on layer 4? wait: use layer 3!)
	# Actually put 3P hero body on layer 1 (shadows cast always) and keep it visible in 3P;
	# in 1P simply hide model_root meshes from cam_1p via visual layer 3 (bit 2 = value 4).
	cam_3p.cull_mask = (1 << 0) | (1 << 2)
	cam_1p.cull_mask = (1 << 0) | (1 << 1)
	head_pivot.add_child(cam_1p)

	if model_root != null:
		for node in model_root.find_children("*", "VisualInstance3D", true, false):
			var vi := node as VisualInstance3D
			if saber_3p != null and (vi == saber_3p.trail or saber_3p.is_ancestor_of(vi)):
				vi.layers = 1 << 2
			else:
				vi.layers = 1 << 2

	fp_rig = FirstPersonRig.new()
	fp_rig.name = "FirstPersonRig"
	cam_1p.add_child(fp_rig)
	fp_rig.set_saber_ignited(true)

	# Jetpack audio + thruster flame particles
	jetpack_audio = AudioStreamPlayer.new()
	jetpack_audio.bus = &"SFX"
	jetpack_audio.volume_db = -8.0
	jetpack_audio.stream = AudioDirector.get_stream("jetpack_loop")
	add_child(jetpack_audio)
	_repeater_audio = AudioStreamPlayer.new()
	_repeater_audio.bus = &"SFX"
	_repeater_audio.stream = AudioDirector.get_stream("repeater_spin_loop")
	add_child(_repeater_audio)

	jetpack_fx = GPUParticles3D.new()
	jetpack_fx.position = Vector3(0.0, 1.15, 0.22)
	jetpack_fx.emitting = false
	jetpack_fx.amount = 28
	jetpack_fx.lifetime = 0.26
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 16.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 7.5
	pm.color = Color(0.42, 0.80, 1.0)
	jetpack_fx.process_material = pm
	var fx_mesh := BoxMesh.new()
	fx_mesh.size = Vector3(0.08, 0.16, 0.08)
	var fx_mat := StandardMaterial3D.new()
	fx_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fx_mat.albedo_color = Color(0.55, 0.90, 1.0)
	fx_mat.emission_enabled = true
	fx_mat.emission = Color(0.28, 0.76, 1.0)
	fx_mat.emission_energy_multiplier = 4.5
	fx_mesh.material = fx_mat
	jetpack_fx.draw_pass_1 = fx_mesh
	add_child(jetpack_fx)

	# Sand / dust slide burst particles at hero feet
	slide_fx = GPUParticles3D.new()
	slide_fx.name = "SlideDustFX"
	slide_fx.position = Vector3(0.0, 0.14, 0.18)
	slide_fx.emitting = false
	slide_fx.amount = 22
	slide_fx.lifetime = 0.34
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 0.42, 1.0)
	spm.spread = 32.0
	spm.initial_velocity_min = 2.6
	spm.initial_velocity_max = 5.4
	spm.gravity = Vector3(0.0, -6.5, 0.0)
	slide_fx.process_material = spm
	var s_mesh := BoxMesh.new()
	s_mesh.size = Vector3(0.11, 0.11, 0.11)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.82, 0.64, 0.44, 0.78)
	s_mat.roughness = 0.95
	s_mesh.material = s_mat
	slide_fx.draw_pass_1 = s_mesh
	add_child(slide_fx)

	# Grapple tether beam visual (kept as fallback) + Mechanical Claw + Braided Tether Cable
	grapple_beam = MeshInstance3D.new()
	grapple_beam.top_level = true
	grapple_beam.visible = false
	grapple_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gcyl := CylinderMesh.new()
	gcyl.top_radius = 0.018
	gcyl.bottom_radius = 0.018
	gcyl.height = 1.0
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.92, 0.76, 0.38)
	gcyl.material = gmat
	grapple_beam.mesh = gcyl
	add_child(grapple_beam)

	_grapple_claw = Node3D.new()
	_grapple_claw.name = "GrappleClaw"
	_grapple_claw.top_level = true
	_grapple_claw.visible = false
	_set_grapple_head("std")
	add_child(_grapple_claw)

	_grapple_cable_mesh = ImmediateMesh.new()
	_grapple_cable_mi = MeshInstance3D.new()
	_grapple_cable_mi.name = "GrappleCable"
	_grapple_cable_mi.top_level = true
	_grapple_cable_mi.visible = false
	_grapple_cable_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cab_mat := StandardMaterial3D.new()
	cab_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cab_mat.albedo_color = Color(0.86, 0.72, 0.40)
	_grapple_cable_mi.material_override = cab_mat
	_grapple_cable_mi.mesh = _grapple_cable_mesh
	add_child(_grapple_cable_mi)

	fire = HeroFire.new()
	fire.health = health
	fire.layers = 1 << 2
	add_child(fire)

	_apply_camera_mode()


func get_active_camera() -> Camera3D:
	return cam_1p if is_first_person else cam_3p


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func toggle_camera_mode() -> void:
	is_first_person = not is_first_person
	if GameSettings != null:
		GameSettings.prefer_first_person = is_first_person
		GameSettings.save_settings()
	_apply_camera_mode()
	GameEvents.camera_mode_changed.emit(is_first_person)


func sync_camera_preference() -> void:
	is_first_person = GameSettings.prefer_first_person if GameSettings != null else true
	_apply_camera_mode()
	GameEvents.camera_mode_changed.emit(is_first_person)


func _apply_camera_mode() -> void:
	if cam_1p != null:
		cam_1p.current = is_first_person
	if cam_3p != null:
		cam_3p.current = not is_first_person
	if fp_rig != null:
		fp_rig.visible = is_first_person and not _mounted_vehicle and not is_sitting and not _climb_weapon_holstered
	_sync_saber_lights()


func _sync_saber_lights() -> void:
	var holstered: bool = _climb_weapon_holstered or weapon_mode == WeaponMode.UNARMED
	var saber_equipped: bool = (weapon_mode == WeaponMode.LIGHTSABER) and has_force_access() and not holstered and not _mounted_vehicle
	var show_3p_light: bool = (not is_first_person) and saber_equipped and saber_3p != null and saber_3p.ignited
	var show_1p_light: bool = is_first_person and saber_equipped and fp_rig != null and fp_rig.visible and fp_rig.saber != null and fp_rig.saber.ignited
	if saber_3p != null and saber_3p.glow_light != null:
		saber_3p.glow_light.visible = show_3p_light
	if fp_rig != null and fp_rig.saber != null and fp_rig.saber.glow_light != null:
		fp_rig.saber.glow_light.visible = show_1p_light


func _load_hero_model(path: String) -> void:
	var target: String = HeroStats.resolve_model_path(path)
	if model_root != null and is_instance_valid(model_root) and _loaded_model_path == target:
		return
	if model_root != null and is_instance_valid(model_root):
		model_root.get_parent().remove_child(model_root)
		model_root.queue_free()
		model_root = null
	if animator != null and is_instance_valid(animator):
		remove_child(animator)
		animator.queue_free()
		animator = null
	saber_3p = null
	blaster_3p = null
	_grenade_mesh_3p = null
	_grapple_hand_bone = null
	_jetpack_mesh_node = null
	_custom_helmet_root_3p = null
	_custom_armor_root_3p = null
	var hero_scene := load(target) as PackedScene
	if hero_scene == null:
		target = HeroStats.DEFAULT_MODEL_PATH
		hero_scene = load(target) as PackedScene
	if hero_scene == null:
		return
	_loaded_model_path = target
	model_root = hero_scene.instantiate() as Node3D
	model_root.name = "HeroModel"
	add_child(model_root)
	animator = HeroAnimator.new()
	animator.name = "HeroAnimator"
	add_child(animator)
	animator.setup(model_root)

	# Attach 3P Lightsaber, Blaster & Grenade to WeaponSocket.R bone
	var skel := model_root.find_children("*", "Skeleton3D", true, false)
	if not skel.is_empty():
		var bone_att := BoneAttachment3D.new()
		bone_att.name = "WeaponSocketAttachment"
		bone_att.bone_name = "WeaponSocket.R"
		(skel[0] as Skeleton3D).add_child(bone_att)

		saber_3p = Lightsaber.new()
		saber_3p.name = "Lightsaber3P"
		saber_3p.set_owner_body(self)
		bone_att.add_child(saber_3p)
		saber_3p.set_ignited(true, true)

		var b_scene := load("res://assets/models/weapons/blaster_dl44.glb") as PackedScene
		if b_scene != null:
			blaster_3p = b_scene.instantiate() as Node3D
			blaster_3p.name = "Blaster3P"
			blaster_3p.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			blaster_3p.visible = false
			bone_att.add_child(blaster_3p)
		_grenade_mesh_3p = _build_grenade_mesh()
		_grenade_mesh_3p.name = "GrenadeHeld3P"
		_grenade_mesh_3p.visible = false
		bone_att.add_child(_grenade_mesh_3p)
		_grapple_hand_bone = bone_att

	# Attach conditional 3D Jetpack to Chest bone (visible ONLY when armor has "jetpack" modifier!)
	if not skel.is_empty():
		var jp_att := BoneAttachment3D.new()
		jp_att.name = "JetpackSocketAttachment"
		jp_att.bone_name = "Chest"
		(skel[0] as Skeleton3D).add_child(jp_att)
		_jetpack_mesh_node = _build_jetpack_mesh()
		jp_att.add_child(_jetpack_mesh_node)
	else:
		_jetpack_mesh_node = _build_jetpack_mesh()
		model_root.add_child(_jetpack_mesh_node)
	_sync_jetpack_visual()
	# Keep 3P model & attachments on layer 3 (1 << 2) so 1P camera never renders own body
	for vi in model_root.find_children("*", "VisualInstance3D", true, false):
		(vi as VisualInstance3D).layers = 1 << 2
	if model_root is VisualInstance3D:
		(model_root as VisualInstance3D).layers = 1 << 2


func get_loaded_model_path() -> String:
	return _loaded_model_path


func apply_hero_profile(hero_data: Dictionary) -> void:
	if hero_data.is_empty():
		return
	var arch: String = str(hero_data.get("archetype", "Force Exile"))
	var kyber_id: String = str(hero_data.get("kyber_id", "cobalt"))
	var kcol: Color = AccountStore.get_kyber_color(kyber_id)

	stats.load_from_hero_dict(hero_data)
	_load_hero_model(stats.model_path)
	equipped_ship_id = str(hero_data.get("equipped_ship", "yt1300"))
	stats.remove_source("archetype")
	stats.remove_source("custom_armor")

	stamina_regen_rate = 22.0
	max_jetpack_fuel = 100.0
	_force_push_bonus = 1.0
	_blaster_cd_mult = 1.0

	match arch:
		"Force Exile":
			stats.add_modifier("archetype", "max_stamina", "add", 15.0)
			_force_push_bonus = 1.25
		"Slicer / Engineer":
			stamina_regen_rate = 30.0
		"Frontier Hunter":
			stats.add_modifier("archetype", "max_hp", "add", 20.0)
			_blaster_cd_mult = 0.78
		"Ace Drifter":
			max_jetpack_fuel = 125.0

	_refresh_derived_stats(true)
	jetpack_fuel = max_jetpack_fuel
	var raw_app: Variant = hero_data.get("appearance", null)
	var sanitized_app: Dictionary = HeroAppearance.sanitize(raw_app, kyber_id)
	apply_appearance(sanitized_app, false)
	# Restore saved grenades
	if not stats.equipped_grenade.is_empty():
		equipped_grenade = stats.equipped_grenade.duplicate(true)
	grenade_count = clampi(stats.grenade_count, 0, max_grenades)
	active_blaster_slot = clampi(stats.active_blaster_slot, 0, 1)
	_live_weapon_hash = 0
	# Restore saved equipped gear (helmet / armor / weapon / weapon_2 / grenade / special) without duplicating inventory items
	for slot in ["helmet", "armor", "grenade", "special"]:
		var rec: Dictionary = stats.equipped_gear.get(slot, {})
		if rec.is_empty():
			continue
		if rec.has("modular_loadout") and rec["modular_loadout"] is Dictionary:
			var ml: Dictionary = rec["modular_loadout"]
			var msd: Dictionary = ModularCatalog.compute_loadout_stats(str(ml.get("category", slot)), str(ml.get("template_id", "")), ml.get("parts", {}), stats.get_attr("int"))
			_restore_modular_gear(slot, ml, msd)
		elif rec.has("bp_dict") and rec["bp_dict"] is Dictionary and not (rec["bp_dict"] as Dictionary).is_empty():
			equip_custom_blueprint(rec["bp_dict"], false)
	var w_slot_key: String = "weapon_2" if (active_blaster_slot == 1 and not (stats.equipped_gear.get("weapon_2", {}) as Dictionary).is_empty()) else "weapon"
	var w_rec: Dictionary = stats.equipped_gear.get(w_slot_key, {})
	if w_rec.is_empty() and w_slot_key != "weapon":
		active_blaster_slot = 0
		w_rec = stats.equipped_gear.get("weapon", {})
	if not w_rec.is_empty():
		if w_rec.has("modular_loadout") and w_rec["modular_loadout"] is Dictionary:
			var wml: Dictionary = w_rec["modular_loadout"]
			var wmsd: Dictionary = ModularCatalog.compute_loadout_stats("weapon", str(wml.get("template_id", "")), wml.get("parts", {}), stats.get_attr("int"))
			_restore_modular_gear("weapon", wml, wmsd)
		elif w_rec.has("bp_dict") and w_rec["bp_dict"] is Dictionary and not (w_rec["bp_dict"] as Dictionary).is_empty():
			equip_custom_blueprint(w_rec["bp_dict"], false)
	if stats.saved_weapon_mode >= 0 and stats.saved_weapon_mode <= 3:
		var m_rest: WeaponMode = stats.saved_weapon_mode as WeaponMode
		if m_rest == WeaponMode.LIGHTSABER and (not has_force_access() or not has_equipped_saber()):
			m_rest = WeaponMode.UNARMED
		elif m_rest == WeaponMode.BLASTER and not has_equipped_blaster():
			m_rest = WeaponMode.UNARMED
		elif m_rest == WeaponMode.GRENADE and grenade_count <= 0:
			m_rest = WeaponMode.UNARMED
		weapon_mode = m_rest
	else:
		weapon_mode = WeaponMode.UNARMED
	_load_weapon_for_mode()
	if weapon_mode == WeaponMode.LIGHTSABER and has_force_access() and has_equipped_saber():
		if saber_3p != null:
			saber_3p.set_ignited(true, true)
		if fp_rig != null:
			fp_rig.set_saber_ignited(true)
	else:
		if saber_3p != null:
			saber_3p.set_ignited(false, true)
		if fp_rig != null:
			fp_rig.set_saber_ignited(false)
	if fp_rig != null:
		fp_rig.set_weapon_mode(int(weapon_mode))
		fp_rig.set_blocking(false)
	_sync_weapon_visibility()
	_emit_ui_state(true)
	_emit_progression_state()


func _restore_modular_gear(cat: String, loadout: Dictionary, sd: Dictionary) -> void:
	match cat:
		"weapon":
			var kind: String = str(sd.get("kind", "blaster"))
			if kind == "lightsaber" and not has_force_access():
				return
			_custom_weapon_name = str(loadout.get("name", "Custom Weapon"))
			_custom_weapon_kind = kind
			_custom_dps_mult = clampf(maxf(20.0, float(sd.get("dps", 28.0))) / 30.0, 0.75, 3.6)
			_custom_crit_bonus = float(sd.get("crit_bonus", 0.0))
			_custom_bolt_speed = maxf(38.0, float(sd.get("bolt_speed", 46.0)))
			var wm: PackedStringArray = sd.get("weapon_mods", PackedStringArray())
			_custom_stun_bolts = wm.has("stun")
			_custom_overcharge = wm.has("overcharge")
			var parts_d: Dictionary = loadout.get("parts", {})
			var optic_id: String = str(parts_d.get("optic", "std"))
			_custom_ads_fov = 34.0 if optic_id == "long_scope" else (52.0 if optic_id == "holo_sight" else 64.0)
			if _custom_weapon_mesh != null:
				_custom_weapon_mesh.queue_free(); _custom_weapon_mesh = null
			if _custom_weapon_root_3p != null:
				_custom_weapon_root_3p.queue_free(); _custom_weapon_root_3p = null
			var tid: String = str(loadout.get("template_id", "dl44_pistol"))
			_custom_fire_rate_mult = 1.0
			_set_repeater(ModularCatalog.get_template("weapon", tid).get("repeater", {}), 0.65 if str(parts_d.get("barrel", "")) == "cryo_collar" else 1.0)
			if model_root != null:
				var skels := model_root.find_children("*", "Skeleton3D", true, false)
				if not skels.is_empty():
					var att_w := (skels[0] as Skeleton3D).get_node_or_null("WeaponSocketAttachment") as BoneAttachment3D
					if att_w != null:
						_custom_weapon_root_3p = ModularCatalog.build_assembled_mesh("weapon", tid, parts_d)
						_custom_weapon_root_3p.name = "ModularWeapon3P"
						_custom_weapon_root_3p.rotation_degrees = Vector3(90.0, 0.0, 0.0) if kind == "blaster" else Vector3.ZERO
						for ch in _custom_weapon_root_3p.find_children("*", "VisualInstance3D", true, false):
							(ch as VisualInstance3D).layers = 1 << 2
						att_w.add_child(_custom_weapon_root_3p)
			if fp_rig != null:
				fp_rig.set_modular_weapon_node(ModularCatalog.build_assembled_mesh("weapon", tid, parts_d), kind, optic_id)
			if not repeater.is_empty():
				for gun: Node in [_custom_weapon_root_3p, fp_rig.modular_weapon_root if fp_rig != null else null]:
					if gun != null:
						_repeater_guns.append(gun.get_node("RotaryBarrels"))
				if animator != null:
					animator.hold_heavy_gun(_custom_weapon_root_3p)
		"special":
			_custom_grapple_reach_bonus = maxf(0.0, float(sd.get("reach_bonus", 0.0)))
			_custom_grapple_cd_mult = clampf(float(sd.get("cooldown_mult", 1.0)), 0.3, 1.0)
			_set_grapple_head(str((loadout.get("parts", {}) as Dictionary).get("winch", "std")))
		"helmet":
			equipped_hud_chips = sd.get("hud_chips", PackedStringArray())
			_attach_modular_helmet_3d(str(loadout.get("template_id", "scout_visor")), loadout.get("parts", {}))
			GameEvents.helmet_hud_chips_changed.emit(equipped_hud_chips)
		"armor":
			equipped_gadgets = sd.get("armor_gadgets", PackedStringArray())
			_attach_modular_armor_3d(str(loadout.get("template_id", "frontier_rig")), loadout.get("parts", {}))
			_sync_jetpack_visual()
			stats.remove_source("custom_armor")
			stats.add_modifier("custom_armor", "max_hp", "add", float(sd.get("armor_hp_bonus", 0.0)))
			_refresh_derived_stats(false)
			_sync_jetpack_visual()
			GameEvents.armor_gadgets_changed.emit(equipped_gadgets)
		"grenade":
			equipped_grenade = {
				"name": str(loadout.get("name", "Thermal Detonator")),
				"kind": str(sd.get("kind", "thermal")),
				"damage": float(sd.get("dps", 76.0)),
				"radius": float(sd.get("blast_radius", 8.5)),
				"fuse": float(sd.get("fuse", 1.8)),
				"impact_fuse": bool(sd.get("impact_fuse", false)),
			}


func _build_jetpack_mesh() -> Node3D:
	var root_jp := Node3D.new()
	root_jp.name = "EquippedJetpack3D"
	root_jp.visible = false
	var housing_mat := StandardMaterial3D.new()
	housing_mat.albedo_color = Color(0.56, 0.58, 0.62)
	housing_mat.metallic = 0.78
	housing_mat.roughness = 0.34
	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.72, 0.50, 0.24)
	bronze_mat.metallic = 0.72
	bronze_mat.roughness = 0.38
	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = Color(0.18, 0.16, 0.15)
	tip_mat.metallic = 0.65
	tip_mat.roughness = 0.46
	var pack := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.22, 0.26, 0.09)
	pm.material = housing_mat
	pack.mesh = pm
	pack.position = Vector3(0.0, 0.0, -0.17)
	pack.layers = 1 << 2
	root_jp.add_child(pack)
	for sx in [-1.0, 1.0]:
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.036
		cm.bottom_radius = 0.040
		cm.height = 0.22
		cm.radial_segments = 12
		cm.material = bronze_mat
		cyl.mesh = cm
		cyl.position = Vector3(sx * 0.095, -0.01, -0.19)
		cyl.layers = 1 << 2
		root_jp.add_child(cyl)
		var noz := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.026
		nm.bottom_radius = 0.038
		nm.height = 0.045
		nm.radial_segments = 12
		nm.material = tip_mat
		noz.mesh = nm
		noz.position = Vector3(sx * 0.095, -0.14, -0.19)
		noz.layers = 1 << 2
		root_jp.add_child(noz)
	return root_jp


func _sync_jetpack_visual() -> void:
	var has_jp: bool = equipped_gadgets.has("jetpack")
	if _jetpack_mesh_node != null and is_instance_valid(_jetpack_mesh_node):
		_jetpack_mesh_node.visible = has_jp
	if not has_jp and jetpack_fx != null:
		jetpack_fx.emitting = false


func has_force_access() -> bool:
	if GameSettings != null and GameSettings.is_dev_unlock_active():
		return true
	return stats != null and stats.has_force_access()


func apply_appearance(appearance_raw: Variant, persist: bool = true) -> void:
	var app: Dictionary = HeroAppearance.sanitize(appearance_raw, stats.kyber_id)
	stats.appearance = app.duplicate(true)
	stats.kyber_id = str(app["kyber_id"])
	if model_root != null:
		var has_helm: bool = (_custom_helmet_root_3p != null and is_instance_valid(_custom_helmet_root_3p)) or (_custom_helmet_mesh != null and is_instance_valid(_custom_helmet_mesh))
		HeroAppearance.apply_to_model(model_root, app, 1 << 2, has_helm)
	if fp_rig != null:
		fp_rig.apply_appearance(app)
	_apply_saber_color(AccountStore.get_kyber_color(stats.kyber_id))
	if persist:
		commit_hero_progress()
		if HolonetNet != null:
			HolonetNet.broadcast_hero_appearance(stats.appearance, stats.kyber_id)


func _refresh_derived_stats(refill: bool = false) -> void:
	var d: Dictionary = stats.get_derived()
	_base_max_hp = float(d["max_hp"])
	var prev_max_hp: float = health.max_hp if health != null else _base_max_hp
	if health != null:
		health.max_hp = _base_max_hp
		if refill:
			health.reset()
		else:
			health.hp = clampf(health.hp + maxf(0.0, _base_max_hp - prev_max_hp), 1.0, _base_max_hp)
			health.health_changed.emit(health.hp, health.max_hp)
	max_stamina = float(d["max_stamina"])
	stamina = max_stamina if refill else minf(stamina, max_stamina)
	_melee_mult = float(d["melee_mult"])
	_block_cost_mult = float(d["block_cost_mult"])
	_move_speed_mult = float(d["move_speed_mult"])


func grant_reward(xp_amount: int, credits_amount: int = 0, resource_delta: Dictionary = {}, tag: String = "") -> Dictionary:
	var xp_res: Dictionary = stats.grant_xp(xp_amount, tag)
	if credits_amount > 0:
		stats.credits += credits_amount
	if not resource_delta.is_empty():
		var newly_found: PackedStringArray = stats.add_resources(resource_delta)
		for mat_name in newly_found:
			GameEvents.toast_message.emit("Discovered material: %s — unlocked in Studio!" % mat_name.capitalize())
	if bool(xp_res["leveled_up"]):
		_refresh_derived_stats(false)
		GameEvents.hero_leveled_up.emit(int(xp_res["level"]), int(xp_res["unspent_points"]))
		GameEvents.toast_message.emit("Level %d — +%d attribute points [Tab]" % [int(xp_res["level"]), int(xp_res["levels_gained"]) * HeroStats.POINTS_PER_LEVEL])
	_emit_progression_state()
	commit_hero_progress()
	return xp_res


func spend_attribute_point(attr_key: String) -> bool:
	if not stats.spend_attribute_point(attr_key):
		return false
	_refresh_derived_stats(false)
	_emit_progression_state()
	commit_hero_progress()
	return true


func commit_hero_progress() -> void:
	if HolonetNet == null:
		return
	if stats != null:
		stats.equipped_grenade = equipped_grenade.duplicate(true)
		stats.grenade_count = grenade_count
		stats.saved_weapon_mode = int(weapon_mode)
	var prog: Dictionary = stats.to_progress_dict()
	prog["equipped_ship"] = equipped_ship_id
	HolonetNet.save_hero_progress(prog)


func _emit_progression_state() -> void:
	GameEvents.hero_xp_changed.emit(stats.level, stats.xp, HeroStats.xp_to_next(stats.level), stats.unspent_points)
	GameEvents.resources_changed.emit(stats.resources.duplicate(true), stats.credits)


func _apply_saber_color(col: Color) -> void:
	if saber_3p != null:
		saber_3p.blade_color = col
		if saber_3p.blade_mat != null:
			saber_3p.blade_mat.set_shader_parameter("blade_color", Vector3(col.r, col.g, col.b))
		if saber_3p.glow_light != null:
			saber_3p.glow_light.light_color = col
		if saber_3p.trail != null:
			saber_3p.trail.set_color(col)
		if saber_3p.blade_halo != null and saber_3p.blade_halo.material_override is StandardMaterial3D:
			var hm := saber_3p.blade_halo.material_override as StandardMaterial3D
			hm.albedo_color = Color(col.r, col.g, col.b, 0.42)
			hm.emission = col
	if fp_rig != null and fp_rig.saber != null:
		fp_rig.saber.blade_color = col
		if fp_rig.saber.blade_mat != null:
			fp_rig.saber.blade_mat.set_shader_parameter("blade_color", Vector3(col.r, col.g, col.b))
		if fp_rig.saber.glow_light != null:
			fp_rig.saber.glow_light.light_color = col
		if fp_rig.saber.blade_halo != null and fp_rig.saber.blade_halo.material_override is StandardMaterial3D:
			var fhm := fp_rig.saber.blade_halo.material_override as StandardMaterial3D
			fhm.albedo_color = Color(col.r, col.g, col.b, 0.42)
			fhm.emission = col


func spend_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_stamina_regen_delay = 0.55
	if stamina <= 0.0:
		_sprint_exhausted = true


## Thrown through the air by something strong; until they land the hero can hardly steer
func toss(speed: Vector3) -> void:
	if climb_state != ClimbState.NONE:
		_exit_climb()
	if is_grappling:
		_release_grapple()
	if is_rolling:
		is_rolling = false
		health.invulnerable = GameSettings != null and GameSettings.dev_mode and GameSettings.dev_god_mode
	if is_sliding:
		_end_slide()
	is_plunging = false
	velocity = speed
	_tossed = 0.001
	if animator != null:
		animator.play_fullbody_override(&"double_jump_flip", 0.44)


func respawn_at_start(target_pos: Vector3 = Vector3.INF) -> void:
	if fire != null:
		fire.put_out()
	_tossed = 0.0
	var dest: Vector3 = target_pos if target_pos.is_finite() else _spawn_pos
	if is_inside_tree() and get_world_3d() != null and dest.y < 260.0:
		var q_g := PhysicsRayQueryParameters3D.create(dest + Vector3(0.0, 18.0, 0.0), dest + Vector3(0.0, -14.0, 0.0), 1 << 0, [get_rid()])
		var gh: Dictionary = get_world_3d().direct_space_state.intersect_ray(q_g)
		if not gh.is_empty():
			var gy: float = (gh["position"] as Vector3).y
			if dest.y < gy + 0.25:
				dest.y = gy + 0.25
	global_position = dest
	velocity = Vector3.ZERO
	is_downed = false
	downed_timer = 0.0
	studio_open = false
	is_sliding = false
	is_rolling = false
	is_mantling = false
	is_climbing = false
	climb_state = ClimbState.NONE
	_climb_weapon_holstered = false
	_climb_regrab_cd = 0.0
	is_plunging = false
	is_grappling = false
	_grapple_cooldown = 0.0
	_grapple_timer = 0.0
	_mounted_vehicle = false
	is_sitting = false
	set_ship_gravity_frame(null)
	up_direction = Vector3.UP
	global_basis = Basis(Vector3.UP, _yaw)
	rotation.x = 0.0
	rotation.z = 0.0
	rotation.y = _yaw
	is_blocking = false
	is_jetpacking = false
	_sprint_exhausted = false
	_step_cam_offset = 0.0
	_sync_weapon_visibility()
	if fp_rig != null:
		fp_rig.set_blocking(false)
	visible = true
	set_physics_process(true)
	if health != null:
		health.invulnerable = (GameSettings != null and GameSettings.dev_mode and GameSettings.dev_god_mode)
		health.damage_mult = 1.0
		health.reset()
	stamina = max_stamina
	jetpack_fuel = max_jetpack_fuel
	if model_root != null:
		if _death_tween != null and _death_tween.is_valid():
			_death_tween.kill()
		model_root.rotation = Vector3.ZERO
		model_root.position = Vector3.ZERO
	GameEvents.player_death_state_changed.emit(false, 0.0, false)
	reset_physics_interpolation()
	GameSettings.capture_mouse_if_focused()
	GameEvents.toast_message.emit("Returned to Mos Vespera Plaza")


func revive_from_downed() -> void:
	if not is_downed:
		return
	is_downed = false
	downed_timer = 0.0
	health.is_dead = false
	health.hp = maxf(health.max_hp * 0.5, 40.0)
	health.health_changed.emit(health.hp, health.max_hp)
	if model_root != null:
		if _death_tween != null and _death_tween.is_valid():
			_death_tween.kill()
		model_root.rotation = Vector3.ZERO
		model_root.position = Vector3.ZERO
	GameEvents.player_death_state_changed.emit(false, 0.0, false)
	GameEvents.toast_message.emit("Revived by squadmate")


func _on_died() -> void:
	if is_downed:
		return
	is_downed = true
	var is_coop: bool = HolonetNet.is_online_coop()
	downed_timer = 18.0 if is_coop else 3.2
	studio_open = false
	visible = true
	set_physics_process(true)
	_mounted_vehicle = false
	is_sitting = false
	strip_loaner_gear("defeated")
	set_ship_gravity_frame(null)
	is_blocking = false
	is_rolling = false
	is_sprinting = false
	release_telekinesis()
	if saber_3p != null and saber_3p.ignited:
		saber_3p.set_ignited(false)
	if fp_rig != null:
		fp_rig.set_saber_ignited(false)
		fp_rig.set_blocking(false)
	_sync_saber_lights()
	if animator != null:
		animator.cancel_action_and_override()
		animator.update_locomotion(&"crouch_idle")
	if model_root != null and is_inside_tree():
		if _death_tween != null and _death_tween.is_valid():
			_death_tween.kill()
		_death_tween = create_tween().set_parallel(true)
		_death_tween.tween_property(model_root, "rotation:x", deg_to_rad(-86.0), 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_death_tween.tween_property(model_root, "position:y", 0.14, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	AudioDirector.play_sfx("dodge_roll", -2.0, 0.04, 0.58)
	GameEvents.player_death_state_changed.emit(true, downed_timer, is_coop)
	if is_coop:
		GameEvents.toast_message.emit("Downed — Hold R to extract or wait for revive")
	else:
		GameEvents.toast_message.emit("Defeated — returning to plaza")


func can_lean() -> bool:
	return is_blocking and weapon_mode == WeaponMode.BLASTER and not _mounted_vehicle and not studio_open and not is_downed and climb_state == ClimbState.NONE


# Q and E lean only while aiming a blaster; the press must then not swap the weapon or interact as well.
func _input(event: InputEvent) -> void:
	if visible and can_lean() and (event.is_action_pressed("lean_left") or event.is_action_pressed("lean_right")):
		get_viewport().set_input_as_handled()


func _tick_lean(delta: float) -> void:
	var want: float = Input.get_axis("lean_left", "lean_right") if can_lean() else 0.0
	if want != 0.0:
		# Only as far as there is room next to the head
		var from: Vector3 = head_pivot.global_position
		var side: Vector3 = global_basis.x * signf(want)
		var q := PhysicsRayQueryParameters3D.create(from, from + side * (LEAN_OFFSET + 0.2))
		q.collision_mask = 1 << 0
		q.exclude = [get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			want *= clampf((from.distance_to(hit["position"]) - 0.2) / LEAN_OFFSET, 0.0, 1.0)
	_lean = lerpf(_lean, want, 1.0 - exp(-12.0 * delta))
	if animator != null:
		animator.set_lean(_lean)


# The mouse wheel zooms while looking through a scope
func _scope_wheel(event: InputEvent) -> bool:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed or not is_scoping() or wheel.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return false
	_sniper_zoom_fov = clampf(_sniper_zoom_fov + (-3.5 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 3.5), 9.0, 36.0)
	get_viewport().set_input_as_handled()
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _mounted_vehicle:
		if studio_open or is_downed or get_tree().paused:
			return
		if event.is_action_pressed("weapon_saber"):
			switch_weapon(WeaponMode.UNARMED if weapon_mode == WeaponMode.LIGHTSABER else WeaponMode.LIGHTSABER)
		elif event.is_action_pressed("weapon_blaster"):
			if weapon_mode == WeaponMode.BLASTER:
				var w2_r: Dictionary = stats.equipped_gear.get("weapon_2", {}) if stats != null else {}
				if not w2_r.is_empty():
					swap_blaster_slot()
				else:
					switch_weapon(WeaponMode.UNARMED)
			else:
				switch_weapon(WeaponMode.BLASTER)
		elif event.is_action_pressed("throw_grenade") and not event.is_echo():
			switch_weapon(WeaponMode.UNARMED if weapon_mode == WeaponMode.GRENADE else WeaponMode.GRENADE)
		elif event.is_action_pressed("weapon_unarmed"):
			switch_weapon(WeaponMode.UNARMED)
		elif event.is_action_pressed("weapon_swap"):
			if has_force_access():
				switch_weapon(((int(weapon_mode) + 1) % 4) as WeaponMode)
			else:
				switch_weapon(WeaponMode.UNARMED if weapon_mode == WeaponMode.BLASTER else WeaponMode.BLASTER)
		elif event.is_action_pressed("saber_ignite") and weapon_mode == WeaponMode.LIGHTSABER:
			toggle_saber_ignition()
		elif event.is_action_pressed("block_deflect"):
			_start_block()
		elif event.is_action_released("block_deflect"):
			_end_block()
		elif event.is_action_pressed("attack_primary") and not event.is_echo() and weapon_mode != WeaponMode.UNARMED and GameSettings.mouse_captured():
			_handle_primary_attack()
		else:
			_scope_wheel(event)
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if not studio_open and not get_tree().paused and not DisplayServer.get_name().begins_with("headless") and not GameSettings.mouse_captured():
			GameSettings.capture_mouse_if_focused()
	if event is InputEventMouseButton and _tk_active:
		var mbt := event as InputEventMouseButton
		if mbt.pressed and mbt.button_index == MOUSE_BUTTON_WHEEL_UP:
			_tk_hold_dist = clampf(_tk_hold_dist + 1.2, 3.2, 22.0)
			get_viewport().set_input_as_handled()
			return
		elif mbt.pressed and mbt.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_tk_hold_dist = clampf(_tk_hold_dist - 1.2, 3.2, 22.0)
			get_viewport().set_input_as_handled()
			return
	if _scope_wheel(event):
		return
	if event is InputEventMouseMotion and GameSettings.mouse_captured():
		apply_look_delta((event as InputEventMouseMotion).screen_relative)
		return

	if is_downed:
		var max_t: float = 18.0 if HolonetNet.is_online_coop() else 3.2
		if (event.is_action_pressed("saber_ignite") or event.is_action_pressed("jump") or event.is_action_pressed("ui_accept")) and downed_timer <= max_t - 0.35:
			respawn_at_start()
		return
	if event.is_action_pressed("camera_toggle"):
		toggle_camera_mode()
	elif studio_open or is_sitting:
		return
	elif event.is_action_pressed("gadget_pulse"):
		trigger_sensor_pulse()
	elif event.is_action_pressed("gadget_cloak"):
		trigger_thermal_cloak()
	elif event.is_action_pressed("weapon_saber"):
		if has_force_access():
			if weapon_mode == WeaponMode.LIGHTSABER:
				switch_weapon(WeaponMode.UNARMED)
			else:
				switch_weapon(WeaponMode.LIGHTSABER)
		else:
			# Slot 1 for non-Force heroes is Primary Blaster (no lightsaber error!)
			if active_blaster_slot != 0:
				swap_blaster_slot()
			switch_weapon(WeaponMode.BLASTER)
	elif event.is_action_pressed("weapon_blaster"):
		if has_force_access():
			if weapon_mode == WeaponMode.BLASTER:
				var w2_f: Dictionary = stats.equipped_gear.get("weapon_2", {}) if stats != null else {}
				if not w2_f.is_empty():
					swap_blaster_slot()
				else:
					switch_weapon(WeaponMode.UNARMED)
			else:
				switch_weapon(WeaponMode.BLASTER)
		else:
			# Slot 2 for non-Force heroes is Secondary Blaster
			var w2_nf: Dictionary = stats.equipped_gear.get("weapon_2", {}) if stats != null else {}
			if not w2_nf.is_empty() and active_blaster_slot != 1:
				swap_blaster_slot()
			switch_weapon(WeaponMode.BLASTER)
	elif event.is_action_pressed("weapon_unarmed"):
		# Key [3]: Secondary Blaster (empty-hand keybind removed; press active slot to holster)
		var w2_s3: Dictionary = stats.equipped_gear.get("weapon_2", {}) if stats != null else {}
		if not w2_s3.is_empty():
			if weapon_mode == WeaponMode.BLASTER and active_blaster_slot == 1:
				switch_weapon(WeaponMode.UNARMED)
			else:
				if active_blaster_slot != 1:
					swap_blaster_slot()
				switch_weapon(WeaponMode.BLASTER)
	elif event.is_action_pressed("weapon_swap"):
		if has_force_access():
			var next_m: int = (int(weapon_mode) + 1) % 4
			switch_weapon(next_m as WeaponMode)
		else:
			switch_weapon(WeaponMode.UNARMED if weapon_mode == WeaponMode.BLASTER else WeaponMode.BLASTER)
	elif event.is_action_pressed("saber_ignite") and weapon_mode == WeaponMode.LIGHTSABER:
		toggle_saber_ignition()
	elif event.is_action_pressed("attack_primary") and not event.is_echo() and GameSettings.mouse_captured():
		_handle_primary_attack()
	elif event.is_action_pressed("block_deflect") and GameSettings.mouse_captured():
		_start_block()
	elif event.is_action_released("block_deflect"):
		_end_block()
	elif event.is_action_pressed("force_push"):
		trigger_force_push()
	elif event.is_action_pressed("force_telekinesis") and not event.is_echo():
		try_begin_telekinesis()
	elif event.is_action_released("force_telekinesis"):
		release_telekinesis()
	elif event.is_action_pressed("saber_throw"):
		try_saber_throw()
	elif event.is_action_pressed("throw_grenade") and not event.is_echo():
		switch_weapon(WeaponMode.UNARMED if weapon_mode == WeaponMode.GRENADE else WeaponMode.GRENADE)
	elif event.is_action_pressed("slide") and not event.is_echo():
		var iv_sl: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var wdir_sl: Vector3 = (global_basis * Vector3(iv_sl.x, 0.0, iv_sl.y)).normalized()
		try_slide(wdir_sl)
	elif event.is_action_pressed("grapple") and not event.is_echo():
		if is_grappling:
			_release_grapple()
		else:
			try_grapple()


func _is_record_saber(rec: Variant) -> bool:
	return HeroStats.is_saber_record(rec)


func has_equipped_saber() -> bool:
	if stats == null or stats.hero_id == "":
		return has_force_access()
	if GameSettings != null and GameSettings.dev_mode:
		return has_force_access()
	return not (stats.equipped_gear.get("saber", {}) as Dictionary).is_empty()


func has_equipped_blaster(slot: int = -1) -> bool:
	if stats == null or stats.hero_id == "":
		return true
	if GameSettings != null and GameSettings.dev_mode:
		return true
	if slot == 0:
		var r0: Variant = stats.equipped_gear.get("weapon", {})
		return r0 is Dictionary and not (r0 as Dictionary).is_empty()
	if slot == 1:
		var r1: Variant = stats.equipped_gear.get("weapon_2", {})
		return r1 is Dictionary and not (r1 as Dictionary).is_empty()
	return has_equipped_blaster(0) or has_equipped_blaster(1)


func switch_weapon(new_mode: WeaponMode) -> void:
	if new_mode == WeaponMode.LIGHTSABER and (not has_force_access() or not has_equipped_saber()):
		if stats != null and stats.hero_id != "" and has_force_access():
			GameEvents.toast_message.emit("No lightsaber equipped — craft one at a Fabrication Workbench")
		new_mode = WeaponMode.UNARMED
	elif new_mode == WeaponMode.BLASTER and not has_equipped_blaster():
		GameEvents.toast_message.emit("No blaster equipped — craft or pick up a blaster first")
		new_mode = WeaponMode.UNARMED
	elif new_mode == WeaponMode.GRENADE and grenade_count <= 0 and stats != null and stats.hero_id != "":
		GameEvents.toast_message.emit("No grenades carried")
		new_mode = WeaponMode.UNARMED
	if weapon_mode == new_mode:
		_load_weapon_for_mode()
		_sync_weapon_visibility()
		return
	weapon_mode = new_mode
	_load_weapon_for_mode()
	is_blocking = false
	var use_saber: bool = (weapon_mode == WeaponMode.LIGHTSABER) and has_force_access() and has_equipped_saber()
	_sync_weapon_visibility()
	if use_saber and saber_3p != null and saber_3p.ignited and animator != null:
		animator.play_action_oneshot(&"saber_ignite")
	if fp_rig != null:
		fp_rig.set_weapon_mode(int(weapon_mode))
		fp_rig.set_blocking(false)
	_emit_ui_state(true)


# The saber and both blasters share one custom mesh and stat set, so load the record of what is in hand.
func _load_weapon_for_mode() -> void:
	if stats == null or not (weapon_mode in [WeaponMode.LIGHTSABER, WeaponMode.BLASTER]):
		return
	var slot: String = "saber" if weapon_mode == WeaponMode.LIGHTSABER else ("weapon_2" if active_blaster_slot == 1 else "weapon")
	var rec: Dictionary = stats.equipped_gear.get(slot, {})
	if rec.is_empty() and stats.hero_id == "":
		return
	if rec.hash() != _live_weapon_hash:
		_apply_blaster_record(rec)


func _sync_weapon_visibility() -> void:
	var holstered: bool = _climb_weapon_holstered or weapon_mode == WeaponMode.UNARMED
	var show_grenade: bool = (weapon_mode == WeaponMode.GRENADE) and not holstered
	var use_saber: bool = (weapon_mode == WeaponMode.LIGHTSABER) and has_force_access() and has_equipped_saber() and not holstered and not _saber_thrown_out
	var show_blaster: bool = (weapon_mode == WeaponMode.BLASTER) and has_equipped_blaster() and not holstered
	var show_custom_saber: bool = use_saber and _custom_weapon_kind == "lightsaber" and (_custom_weapon_mesh != null or _custom_weapon_root_3p != null)
	var show_custom_blaster: bool = show_blaster and _custom_weapon_kind == "blaster" and (_custom_weapon_mesh != null or _custom_weapon_root_3p != null)
	if saber_3p != null:
		saber_3p.visible = use_saber
		if saber_3p.hilt_node != null:
			saber_3p.hilt_node.visible = not show_custom_saber
	if blaster_3p != null:
		blaster_3p.visible = show_blaster and not show_custom_blaster
	if _grenade_mesh_3p != null:
		_grenade_mesh_3p.visible = show_grenade and grenade_count > 0
	if not show_grenade:
		_hide_grenade_aim_arc()
	if _custom_weapon_mesh != null:
		_custom_weapon_mesh.visible = (show_custom_saber or show_custom_blaster) and _custom_weapon_root_3p == null
	if _custom_weapon_root_3p != null:
		_custom_weapon_root_3p.visible = show_custom_saber or show_custom_blaster
	if animator != null:
		animator.set_armed(not holstered)
		if _mounted_vehicle:
			animator.update_locomotion(&"blaster_idle_aim" if show_blaster else &"idle_unarmed")
	_sync_saber_lights()


## As a passenger: looks around and does nothing else, CrewSeats moves the hero
func set_sitting(on: bool) -> void:
	set_mounted_vehicle_pose(on)
	_mounted_vehicle = false
	is_sitting = on
	is_crouching = false
	_crouch_height_t = 0.0
	head_pivot.position.y = 1.56
	set_physics_process(not on)
	velocity = Vector3.ZERO
	_apply_camera_mode()


func set_mounted_vehicle_pose(mounted: bool) -> void:
	_mounted_vehicle = mounted
	if collision_shape != null:
		collision_shape.disabled = mounted
	if fp_rig != null:
		fp_rig.visible = (not mounted) and is_first_person
	if mounted:
		_release_grapple()
		release_telekinesis()
		is_blocking = false
		# A mantle, climb or roll frozen by mounting would resume on exit and drag the hero back to the mount spot.
		is_mantling = false
		is_climbing = false
		is_rolling = false
		is_sliding = false
		is_plunging = false
		is_jetpacking = false
		climb_state = ClimbState.NONE
		_climb_weapon_holstered = false
		set_ship_gravity_frame(null)
		if health != null:
			health.invulnerable = (GameSettings != null and GameSettings.dev_mode and GameSettings.dev_god_mode)
			health.damage_mult = 1.0
		switch_weapon(WeaponMode.UNARMED)
		if animator != null:
			animator.cancel_action_and_override()
			animator.update_locomotion(&"crouch_idle")
	_sync_weapon_visibility()


func toggle_saber_ignition() -> void:
	if saber_3p == null or not has_force_access():
		return
	var next: bool = not saber_3p.ignited
	saber_3p.set_ignited(next)
	if fp_rig != null:
		fp_rig.set_saber_ignited(next)
	_sync_saber_lights()
	if next and animator != null:
		animator.play_action_oneshot(&"saber_ignite")
	_emit_ui_state(true)


func _handle_primary_attack() -> void:
	if _tk_active:
		throw_telekinesis()
		return
	if weapon_mode == WeaponMode.UNARMED:
		return
	if weapon_mode == WeaponMode.GRENADE:
		try_throw_grenade()
		return
	if weapon_mode == WeaponMode.LIGHTSABER:
		if not _mounted_vehicle and not is_on_floor() and not is_rolling and not is_mantling and not is_plunging and _ground_clearance() >= 1.1:
			trigger_aerial_plunge()
		else:
			queue_saber_attack()
	else:
		fire_blaster()


func _ground_clearance() -> float:
	if not is_inside_tree() or get_world_3d() == null:
		return 0.0
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.25, 0.0), global_position + Vector3(0.0, -24.0, 0.0))
	q.collision_mask = 1 << 0
	q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 24.0
	return maxf(0.0, global_position.y - (hit["position"] as Vector3).y)


func trigger_aerial_plunge() -> bool:
	if is_plunging or is_downed or is_rolling or is_mantling or weapon_mode != WeaponMode.LIGHTSABER or not has_force_access():
		return false
	if saber_3p != null and not saber_3p.ignited:
		saber_3p.set_ignited(true)
		if fp_rig != null:
			fp_rig.set_saber_ignited(true)
		_sync_saber_lights()
	is_plunging = true
	is_blocking = false
	is_jetpacking = false
	is_climbing = false
	_plunge_start_y = global_position.y
	velocity.y = minf(velocity.y, -18.5)
	var fwd: Vector3 = -global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
		velocity.x = fwd.x * 4.8
		velocity.z = fwd.z * 4.8
	if fp_rig != null:
		fp_rig.play_plunge_pose(true)
	if saber_3p != null:
		saber_3p.begin_swing(115.0 * _melee_mult, true)
	if animator != null:
		animator.play_action_oneshot(&"saber_swing_3", true, 0.03, 0.14)
	AudioDirector.play_sfx("saber_swing_heavy", 0.0, 0.04, 0.86)
	return true


func _execute_plunge_impact() -> void:
	is_plunging = false
	var fall_h: float = maxf(1.0, _plunge_start_y - global_position.y)
	var dmg: float = clampf(95.0 + fall_h * 14.0, 95.0, 170.0) * _melee_mult
	if fp_rig != null:
		fp_rig.play_plunge_pose(false)
		fp_rig.trigger_landing_dip(18.0)
	if saber_3p != null:
		saber_3p.end_swing()

	var hit_any: bool = false
	var impact_pos: Vector3 = global_position + (-global_basis.z * 0.9)
	for node in get_tree().get_nodes_in_group("force_pushable"):
		var t := node as Node3D
		if t == null or t == self:
			continue
		if t is FrontierNPC:
			var fn := t as FrontierNPC
			if fn.role != FrontierNPC.Role.RAIDER_ENEMY and fn.role != FrontierNPC.Role.TRAINING_TURRET:
				continue
		var diff: Vector3 = t.global_position - global_position
		var hdist: float = Vector2(diff.x, diff.z).length()
		if hdist <= 3.1 and absf(diff.y) <= 2.4:
			var hc := t.get_node_or_null("HealthComponent") as HealthComponent
			if hc != null:
				hc.take_damage(dmg, true, t.global_position + Vector3(0.0, 1.1, 0.0), "saber_plunge")
				GameEvents.player_damaged_target.emit(t, int(round(dmg)))
				hit_any = true
			if t.has_method("apply_combat_knockback"):
				var kb: Vector3 = diff.normalized() if diff.length_squared() > 0.01 else -global_basis.z
				t.call("apply_combat_knockback", kb * 7.5 + Vector3(0.0, 2.5, 0.0))

	# Expanding plasma shockwave ring on the ground
	var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	if parent_n != null:
		var bcol: Color = saber_3p.blade_color if saber_3p != null else Color(0.22, 0.78, 1.0)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.45
		torus.outer_radius = 0.65
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = Color(bcol.r, bcol.g, bcol.b, 0.85)
		torus.material = rm
		ring.mesh = torus
		parent_n.add_child(ring)
		ring.global_position = impact_pos + Vector3(0.0, 0.14, 0.0)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector3(5.2, 1.0, 5.2), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rm, "albedo_color:a", 0.0, 0.36)
		tw.chain().tween_callback(ring.queue_free)

	AudioDirector.play_sfx("saber_clash_hit", 1.5, 0.04, 0.78)
	HitStopManager.hit_stop(0.065)
	add_trauma(0.58)
	if hit_any:
		GameEvents.hit_confirmed.emit(true)
		GameEvents.toast_message.emit("Overhead cleave!")


func queue_saber_attack() -> void:
	if is_rolling or not has_force_access():
		return
	if _attack_timer > 0.08:
		_queued_attack = true
		return
	_execute_saber_swing()


func _execute_saber_swing() -> void:
	if saber_3p != null and not saber_3p.ignited:
		saber_3p.set_ignited(true)
		if fp_rig != null:
			fp_rig.set_saber_ignited(true)
		_sync_saber_lights()
	is_blocking = false
	if fp_rig != null:
		fp_rig.set_blocking(false)
	_combo_step = (_combo_step % 3) + 1
	_combo_reset_timer = COMBO_WINDOW + (0.62 if _combo_step == 3 else 0.44)

	var dmg: float = 34.0
	var dur: float = 0.46
	var active_dur: float = 0.28
	var clip: StringName = &"saber_swing_1"
	var sfx: String = "saber_swing_1"
	var is_heavy: bool = false

	if _combo_step == 2:
		dmg = 38.0
		dur = 0.46
		clip = &"saber_swing_2"
		sfx = "saber_swing_2"
	elif _combo_step == 3:
		dmg = 64.0
		dur = 0.66
		active_dur = 0.40
		clip = &"saber_swing_3"
		sfx = "saber_swing_heavy"
		is_heavy = true

	_attack_timer = dur
	_attack_active_end = dur - active_dur
	if is_heavy:
		spend_stamina(3.0)
	var slide_bonus: float = 1.0
	if _slide_strike_timer > 0.0:
		slide_bonus = 1.35
		_slide_strike_timer = 0.0
		GameEvents.toast_message.emit("Slide strike!")
	if saber_3p != null:
		saber_3p.begin_swing(dmg * _melee_mult * slide_bonus * (_custom_dps_mult if _custom_weapon_kind == "lightsaber" else 1.0), is_heavy or slide_bonus > 1.0)
	if animator != null:
		var h_spd: float = Vector2(velocity.x, velocity.z).length()
		var use_fullbody: bool = is_heavy or (is_on_floor() and h_spd < 1.6)
		animator.play_action_oneshot(clip, use_fullbody, 0.03, 0.14)
	if fp_rig != null:
		fp_rig.play_swing(_combo_step)
	AudioDirector.play_sfx(sfx, -1.5, 0.05)
	if HolonetNet.is_online_coop():
		HolonetNet.send_combat_event(clip, global_position, -global_basis.z)

	# Forward combat lunge for snappy Clone Wars swordplay feel
	var lunge_dir: Vector3 = -global_basis.z
	lunge_dir.y = 0.0
	if lunge_dir.length_squared() > 0.01:
		velocity += lunge_dir.normalized() * (5.2 if is_heavy else 3.2)


func _start_block() -> void:
	if weapon_mode == WeaponMode.UNARMED:
		return
	# Immediately cancel any active attack, plunge, queued combo, or grapple so blocking feels razor-sharp!
	_attack_timer = 0.0
	_attack_active_end = 0.0
	_queued_attack = false
	if is_plunging:
		is_plunging = false
	if is_grappling:
		_release_grapple()
	if saber_3p != null:
		saber_3p.end_swing()
	if animator != null:
		animator.cancel_action_and_override()
	is_blocking = true
	if weapon_mode == WeaponMode.LIGHTSABER and has_force_access():
		if saber_3p != null and not saber_3p.ignited:
			saber_3p.set_ignited(true)
			if fp_rig != null:
				fp_rig.set_saber_ignited(true)
			_sync_saber_lights()
		var fspec: Dictionary = ForceTraining.get_mastery_profile(stats)
		_deflect_window_timer = float(fspec["deflect_window"])
		if animator != null:
			animator.update_locomotion(&"saber_block_idle")
	if fp_rig != null:
		fp_rig.set_blocking(true)
	_emit_ui_state(true)


func _end_block() -> void:
	is_blocking = false
	if fp_rig != null:
		fp_rig.set_blocking(false)
	_emit_ui_state(true)


func get_aim_point(max_dist: float = 120.0) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if (_mounted_vehicle and get_viewport() != null) else get_active_camera()
	var origin: Vector3 = cam.global_position if cam != null else global_position + Vector3(0, 1.5, 0)
	var dir: Vector3 = -cam.global_basis.z if cam != null else -global_basis.z
	# A camera behind the hero must not aim at what stands between the two, or at the hero's own speeder
	var start: Vector3 = origin
	if cam != null and (_mounted_vehicle or not is_first_person):
		start += dir * clampf((global_position + Vector3(0.0, 1.38, 0.0) - origin).dot(dir), 0.0, max_dist * 0.5)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(start, origin + dir * max_dist)
	q.collision_mask = (1 << 0) | (1 << 3)
	q.exclude = [get_rid()]
	if _mounted_vehicle and get_parent() is CollisionObject3D:
		q.exclude = [get_rid(), (get_parent() as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	return origin + dir * max_dist


func try_deflect_bolt(bolt: BlasterBolt, hit_pos: Vector3) -> bool:
	if not has_force_access() or weapon_mode != WeaponMode.LIGHTSABER or saber_3p == null or not saber_3p.ignited:
		return false
	if not is_blocking and _deflect_window_timer <= 0.0:
		return false
	# Check Force-rank horizontal deflection cone (untrained Rank 0 requires tight frontal aim!)
	var fspec: Dictionary = ForceTraining.get_mastery_profile(stats)
	var to_bolt: Vector3 = hit_pos - global_position
	to_bolt.y = 0.0
	if to_bolt.length_squared() > 0.0001:
		to_bolt = to_bolt.normalized()
	else:
		to_bolt = -global_basis.z
	var forward: Vector3 = -global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	if forward.dot(to_bolt) < float(fspec["block_cone_dot"]):
		return false

	var is_perfect: bool = _deflect_window_timer > 0.0
	var target_dir: Vector3
	if is_perfect:
		target_dir = (get_aim_point(90.0) - hit_pos).normalized()
	else:
		# Held block returns bolt loosely along forward aim with slight spread
		var base_dir: Vector3 = (get_aim_point(60.0) - hit_pos).normalized()
		target_dir = (base_dir + Vector3(randf_range(-0.08, 0.08), randf_range(-0.06, 0.06), randf_range(-0.08, 0.08))).normalized()

	bolt.deflect(target_dir, self, is_perfect)
	_deflect_count += 1

	# Pick crisp directional deflect animation alternating sides + height!
	var local_hit: Vector3 = to_local(hit_pos)
	var deflect_dir: StringName = &"high_left"
	if local_hit.y < 1.15:
		deflect_dir = &"low"
	elif local_hit.x > 0.08 or (_deflect_count % 2 == 0 and absf(local_hit.x) <= 0.08):
		deflect_dir = &"high_right"
	_last_deflect_dir = deflect_dir

	var clip: StringName = &"saber_deflect_high_left"
	if deflect_dir == &"high_right":
		clip = &"saber_deflect_high_right"
	elif deflect_dir == &"low":
		clip = &"saber_deflect_low"

	if animator != null:
		animator.play_action_oneshot(clip, false, 0.02, 0.12)
	if fp_rig != null:
		fp_rig.play_deflect(deflect_dir)
	if saber_3p != null:
		saber_3p.trigger_deflect_flash(hit_pos, is_perfect)
	if stats != null:
		stats.record_force_trial("bolts_deflected", 1)
	if is_perfect:
		stamina = minf(max_stamina, stamina + 12.0)
		grant_force_xp(25)
	else:
		var base_block: float = 7.0 if equipped_gadgets.has("buckler") else float(fspec["block_stamina"])
		var block_cost: float = base_block * _block_cost_mult
		spend_stamina(block_cost)
		if stamina <= 0.0:
			is_blocking = false
			_guard_break_timer = 0.55
			if fp_rig != null:
				fp_rig.set_blocking(false)
			GameEvents.toast_message.emit("Guard broken")
	if HolonetNet.is_online_coop():
		HolonetNet.send_combat_event(clip, hit_pos, target_dir)

	AudioDirector.play_sfx("saber_deflect_perfect" if is_perfect else "saber_deflect_block", 0.0, 0.06)
	HitStopManager.hit_stop(0.052 if is_perfect else 0.028)
	add_trauma(0.45 if is_perfect else 0.22)
	GameEvents.saber_deflect.emit(hit_pos, is_perfect, deflect_dir)
	if is_perfect:
		GameEvents.toast_message.emit("Perfect deflect")
	return true


func _set_repeater(data: Dictionary, heat_mult: float = 1.0) -> void:
	repeater = data
	_repeater_heat_mult = heat_mult
	_repeater_guns.clear()
	if animator != null:
		animator.hold_heavy_gun(null)
	_repeater_spin = 0.0
	_repeater_hold = 0.0


func _tick_repeater(delta: float) -> void:
	if animator != null:
		animator.set_aim_pitch(_pitch)
	# A hot gun cools down in the holster too, so swapping weapons does not reset it
	if repeater_overheated:
		repeater_heat = maxf(0.0, repeater_heat - delta / REPEATER_LOCK_SEC)
		repeater_overheated = repeater_heat > 0.0
	elif _repeater_hold <= 0.0:
		repeater_heat = maxf(0.0, repeater_heat - delta / REPEATER_COOL_SEC)
	_repeater_hold = maxf(0.0, _repeater_hold - delta) if weapon_mode == WeaponMode.BLASTER else 0.0
	_repeater_spin = move_toward(_repeater_spin, 1.0 if _repeater_hold > 0.0 else 0.0, delta / (float(repeater["spin_up"]) if _repeater_hold > 0.0 else 1.3)) if not repeater.is_empty() else 0.0
	for gun in _repeater_guns:
		gun.spin = _repeater_spin
		gun.heat = repeater_heat
		gun.overheated = repeater_overheated
	if _repeater_audio == null or _repeater_audio.stream == null:
		return
	if _repeater_audio.playing != (_repeater_spin > 0.02):
		_repeater_audio.playing = _repeater_spin > 0.02
	_repeater_audio.pitch_scale = lerpf(0.35, 1.0, _repeater_spin)
	_repeater_audio.volume_db = lerpf(-34.0, -15.0, _repeater_spin)


# The gun as the player sees it now: in front of the camera, or in the hero's hand
func _gun_in_sight() -> Node3D:
	var guns: Array = [_custom_weapon_root_3p, _custom_weapon_mesh, blaster_3p]
	if fp_rig != null and is_first_person and not _mounted_vehicle:
		guns = [fp_rig.modular_weapon_root, fp_rig.custom_weapon_node, fp_rig.blaster_node]
	for g: Variant in guns:
		if is_instance_valid(g) and (g as Node3D).is_visible_in_tree():
			return g
	return null


func fire_blaster() -> void:
	if weapon_mode != WeaponMode.BLASTER or _blaster_cooldown > 0.0:
		return
	if not repeater.is_empty():
		if repeater_overheated:
			return
		_repeater_hold = 0.15
		if _repeater_spin < 0.35:
			return
	var scene_root: Node = get_tree().current_scene if get_tree() != null else null
	if scene_root == null:
		return
	var late: float = _blaster_cooldown
	_blaster_cooldown = (0.20 * _blaster_cd_mult) / maxf(0.4, _custom_fire_rate_mult)
	if not repeater.is_empty():
		# what the last frame was late counts for the next shot, or the rate would jump with the frame rate
		_blaster_cooldown = late + lerpf(0.17, float(repeater["interval"]), _repeater_spin) * _blaster_cd_mult
	var cam: Camera3D = (get_viewport().get_camera_3d() if (_mounted_vehicle and get_viewport() != null) else get_active_camera())
	var aim_p: Vector3 = get_aim_point(100.0)
	var base_orig: Vector3
	var eye: Vector3 = cam.global_position if is_first_person and cam != null and not _mounted_vehicle else global_position + Vector3(0.0, 1.38, 0.0)
	if eye.distance_to(aim_p) < 1.5:
		base_orig = eye  # anything further ahead could already be behind the wall
	elif _mounted_vehicle:
		base_orig = eye
		if cam != null:  # on the line of sight, next to the rider and not back at the camera
			base_orig = cam.global_position - cam.global_basis.z * maxf(0.0, (eye - cam.global_position).dot(-cam.global_basis.z))
	elif is_first_person and cam != null:
		base_orig = cam.global_position + (-cam.global_basis.z) * 0.65
	else:
		base_orig = global_position + Vector3(0.0, 1.38, 0.0) + (-global_basis.z) * 0.78 + global_basis.x * (_lean * LEAN_OFFSET)
	var dir: Vector3 = (aim_p - base_orig).normalized()
	if not repeater.is_empty():
		var off: float = deg_to_rad(float(repeater["spread"])) * (0.35 if is_blocking else 1.0) * (0.7 if is_crouching else 1.0) * lerpf(0.5, 1.0, repeater_heat) * sqrt(randf())
		var side: Vector3 = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		dir = dir.rotated(side.rotated(dir, randf() * TAU), off)
	var origin: Vector3 = base_orig + dir * (1.35 if _mounted_vehicle and base_orig != eye else 0.0)
	var bolt := BlasterBolt.new()
	var slide_crit: bool = (_slide_strike_timer > 0.0)
	var lucky_crit: bool = randf() < float(stats.get_derived()["crit_chance"]) + _custom_crit_bonus
	if slide_crit:
		_slide_strike_timer = 0.0
		GameEvents.toast_message.emit("Slide strike!")
	var dmg_mult: float = _custom_dps_mult * (1.25 if _custom_overcharge else 1.0) * (1.35 if slide_crit else 1.0) * (HeroStats.CRIT_DAMAGE_MULT if lucky_crit else 1.0)
	bolt.is_stun = _custom_stun_bolts
	bolt.is_crit_bolt = slide_crit or lucky_crit or _custom_overcharge
	bolt.is_repeater = not repeater.is_empty()
	if bolt.is_repeater:
		dmg_mult *= float(repeater["shot"])
	scene_root.add_child(bolt)
	var shooter_excl: Node = get_parent() if (_mounted_vehicle and get_parent() != null and get_parent().has_method("get_rid")) else self
	bolt.setup(origin, dir, false, 24.0 * dmg_mult, shooter_excl, maxf(38.0, _custom_bolt_speed))
	var gun: Node3D = _gun_in_sight()
	if gun != null:
		bolt.leave_from(ModularCatalog.muzzle_of(gun))
	if animator != null:
		animator.play_action_oneshot(&"blaster_fire_recoil", false, 0.02, 0.10)
	if not repeater.is_empty():
		_after_repeater_shot()
		return
	if fp_rig != null and not _mounted_vehicle:
		fp_rig.play_blaster_recoil()
	AudioDirector.play_sfx("blaster_fire", -2.5, 0.05)
	add_trauma(0.14)


func _after_repeater_shot() -> void:
	for gun in _repeater_guns:
		gun.flash(0.45 if is_blocking and is_first_person else 1.0)  # small enough to see the target over the sights
	if fp_rig != null and not _mounted_vehicle:
		fp_rig.play_blaster_recoil(randf_range(0.16, 0.30))
	AudioDirector.play_sfx("repeater_fire", -4.0, 0.05)
	_trauma = maxf(_trauma, 0.30 if is_blocking else 0.38)
	repeater_heat += float(repeater["interval"]) / float(repeater["heat_sec"]) * _repeater_heat_mult
	if repeater_heat >= 1.0:
		repeater_heat = 1.0
		repeater_overheated = true
		_repeater_hold = 0.0
		AudioDirector.play_sfx("repeater_overheat", -3.0, 0.03)


const FORCE_PUSH_ANIM_SPEED: float = 2.6
const FORCE_PUSH_REACH_TIME: float = 0.38  # when the "force_push" clip has the arm stretched out


func trigger_force_push() -> void:
	if not has_force_access():
		return
	var dev_unlock: bool = GameSettings != null and GameSettings.is_dev_unlock_active()
	if not dev_unlock and stats != null and stats.hero_id != "" and stats.force_rank < 1:
		GameEvents.toast_message.emit("Meditate at a Force Shrine first to unlock Force Push")
		return
	if _force_cooldown > 0.0 or stamina < 20.0:
		return
	_force_cooldown = 1.15
	spend_stamina(20.0)
	if animator != null:
		animator.play_action_oneshot(&"force_push", false, 0.04, 0.16, FORCE_PUSH_ANIM_SPEED)
	get_tree().create_timer(FORCE_PUSH_REACH_TIME / FORCE_PUSH_ANIM_SPEED, false).timeout.connect(_release_force_push)


# The push itself, when the hand is fully stretched out
func _release_force_push() -> void:
	if is_downed or not is_inside_tree():
		return
	AudioDirector.play_sfx("force_push", 0.0, 0.04)
	add_trauma(0.32)
	if HolonetNet.is_online_coop():
		HolonetNet.send_combat_event(&"force_push", global_position + Vector3(0, 1.1, 0), -global_basis.z)

	var fspec: Dictionary = ForceTraining.get_mastery_profile(stats)
	var push_rng: float = float(fspec["push_range"])
	var push_mult: float = float(fspec["push_mult"])
	var fwd: Vector3 = -global_basis.z
	var origin: Vector3 = global_position + Vector3(0, 1.1, 0)
	var hit_any: bool = false
	for node in get_tree().get_nodes_in_group("force_pushable"):
		var target := node as Node3D
		if target == null or target == self:
			continue
		var diff: Vector3 = target.global_position - origin
		var dist: float = diff.length()
		if dist > push_rng or dist < 0.01:
			continue
		var dir: Vector3 = diff / dist
		if fwd.dot(dir) < 0.48:
			continue
		hit_any = true
		var push_vec: Vector3 = (dir + Vector3(0, 0.30, 0)).normalized() * (14.5 * push_mult * _force_push_bonus * (1.0 - dist / (push_rng + 2.5)))
		if target.has_method("apply_combat_knockback"):
			target.call("apply_combat_knockback", push_vec)
		var hc := target.get_node_or_null("HealthComponent") as HealthComponent
		if hc != null:
			var push_dmg: float = 18.0 * push_mult * _force_push_bonus
			hc.take_damage(push_dmg, false, target.global_position + Vector3(0, 1.1, 0), "force_push")
			GameEvents.player_damaged_target.emit(target, int(round(push_dmg)))
	if hit_any:
		if stats != null:
			stats.record_force_trial("push_hits", 1)
		grant_force_xp(18)

	# Quick Force ripple visual ring
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.40
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.55, 0.85, 1.0, 0.72)
	rmat.emission_enabled = true
	rmat.emission = Color(0.45, 0.82, 1.0)
	rmat.emission_energy_multiplier = 3.5
	torus.material = rmat
	ring.mesh = torus
	var ring_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	ring_parent.add_child(ring)
	ring.global_position = origin + fwd * 1.1
	ring.look_at(ring.global_position + fwd, Vector3.UP)
	ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(6.5, 6.5, 6.5), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "global_position", origin + fwd * 8.2, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rmat, "albedo_color:a", 0.0, 0.34)
	tw.chain().tween_callback(ring.queue_free)


func try_dodge_roll() -> bool:
	return try_slide()


func get_eye_position() -> Vector3:
	return global_position + up_direction * (1.12 if is_crouching else 1.62)


func _get_grenade_launch_params() -> Dictionary:
	var cam: Camera3D = (get_viewport().get_camera_3d() if (_mounted_vehicle and get_viewport() != null) else get_active_camera())
	var dir: Vector3 = (-cam.global_basis.z if cam != null else -global_basis.z).normalized()
	var origin: Vector3 = (cam.global_position + dir * 1.15) if (_mounted_vehicle and cam != null) else (get_eye_position() + dir * 0.55 + global_basis.x * 0.22)
	var throw_spd: float = 26.0 if is_blocking else 20.0
	var launch_vel: Vector3 = dir * throw_spd + Vector3(0.0, 4.6 if is_blocking else 3.8, 0.0)
	return {"origin": origin, "vel": launch_vel}


func _build_grenade_mesh() -> Node3D:
	var root_g := Node3D.new()
	var gs := MeshInstance3D.new()
	var gsm := SphereMesh.new(); gsm.radius = 0.085; gsm.height = 0.17; gsm.radial_segments = 12; gsm.rings = 8
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color(0.56, 0.58, 0.62); gmat.metallic = 0.85; gmat.roughness = 0.28
	gsm.material = gmat; gs.mesh = gsm; gs.layers = 1 << 2
	root_g.add_child(gs)
	var gband := MeshInstance3D.new()
	var gbm := TorusMesh.new(); gbm.inner_radius = 0.068; gbm.outer_radius = 0.090; gbm.rings = 14; gbm.ring_segments = 6
	var gbmat := StandardMaterial3D.new(); gbmat.albedo_color = Color(0.18, 0.18, 0.20); gbmat.metallic = 0.72; gbmat.roughness = 0.45
	gbm.material = gbmat; gband.mesh = gbm; gband.layers = 1 << 2
	root_g.add_child(gband)
	var gled := MeshInstance3D.new()
	var glm := SphereMesh.new(); glm.radius = 0.026; glm.height = 0.052
	var glmat := StandardMaterial3D.new(); glmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glmat.albedo_color = Color(1.0, 0.44, 0.16)
	glm.material = glmat; gled.mesh = glm; gled.position = Vector3(0.0, 0.084, 0.0); gled.layers = 1 << 2
	root_g.add_child(gled)
	return root_g


func _hide_grenade_aim_arc() -> void:
	if _grenade_arc_mi != null:
		_grenade_arc_mi.visible = false
	if _grenade_ring_mi != null:
		_grenade_ring_mi.visible = false


func _update_grenade_aim_arc() -> void:
	if _grenade_arc_mi == null or _grenade_arc_mesh == null or _grenade_ring_mi == null:
		return
	if weapon_mode != WeaponMode.GRENADE or grenade_count <= 0 or studio_open or is_downed or not (is_blocking or _mounted_vehicle):
		_hide_grenade_aim_arc()
		return
	if not is_inside_tree() or get_world_3d() == null:
		_hide_grenade_aim_arc()
		return
	var lp: Dictionary = _get_grenade_launch_params()
	var p: Vector3 = lp["origin"]
	var v: Vector3 = lp["vel"]
	var g_acc: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var dt: float = 0.065
	var space := get_world_3d().direct_space_state
	_grenade_arc_mesh.clear_surfaces()
	_grenade_arc_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var hit_pt: Vector3 = p
	var hit_n := Vector3.UP
	var landed: bool = false
	_grenade_arc_mesh.surface_add_vertex(p)
	for i in 26:
		var nxt_v: Vector3 = v + Vector3(0.0, -g_acc * dt, 0.0)
		var nxt_p: Vector3 = p + (v + nxt_v) * 0.5 * dt
		var q := PhysicsRayQueryParameters3D.create(p, nxt_p)
		q.collision_mask = (1 << 0) | (1 << 3)
		q.exclude = [get_rid()]
		var h: Dictionary = space.intersect_ray(q)
		if not h.is_empty():
			hit_pt = h["position"]
			hit_n = (h["normal"] as Vector3).normalized()
			_grenade_arc_mesh.surface_add_vertex(hit_pt)
			landed = true
			break
		_grenade_arc_mesh.surface_add_vertex(nxt_p)
		p = nxt_p
		v = nxt_v
		hit_pt = p
	_grenade_arc_mesh.surface_end()
	_grenade_arc_mi.visible = true
	_grenade_ring_mi.visible = landed
	if landed:
		_grenade_ring_mi.global_position = hit_pt + hit_n * 0.06


func try_throw_grenade() -> bool:
	if is_downed or studio_open or _grenade_cd > 0.0:
		return false
	if grenade_count <= 0:
		GameEvents.toast_message.emit("No grenades — resupply at the Munitions Quartermaster or craft at a Workbench")
		return false
	var scene_root: Node = (get_tree().current_scene if get_tree().current_scene != null else get_tree().root) if get_tree() != null else null
	if scene_root == null:
		return false
	grenade_count -= 1
	_grenade_cd = 0.65
	var lp: Dictionary = _get_grenade_launch_params()
	var g := GrenadeProjectile.new()
	scene_root.add_child(g)
	var spec: Dictionary = equipped_grenade.duplicate()
	spec["damage"] = float(spec.get("damage", 72.0)) * _melee_mult
	g.setup(lp["origin"], lp["vel"], spec, self)
	if animator != null:
		animator.play_action_oneshot(&"force_push", false, 0.04, 0.14)
	AudioDirector.play_sfx("jump_whoosh", -3.0, 0.06, 1.15)
	_sync_weapon_visibility()
	_emit_ui_state(true)
	return true


func grant_force_xp(amount: int) -> void:
	if amount <= 0 or stats == null:
		return
	stats.force_xp += amount
	var mres: Dictionary = ForceTraining.add_mastery(stats, float(amount) * 0.55, true)
	if bool(mres.get("ok", false)):
		var unlocked: Array = mres.get("newly_unlocked", [])
		if not unlocked.is_empty():
			GameEvents.force_rank_changed.emit(stats.force_rank, ForceTraining.get_rank_title(stats.force_mastery))
			GameEvents.toast_message.emit("Force Unlocked: %s!" % ", ".join(unlocked))
	commit_hero_progress()


func eat_food_item(item_id: String) -> bool:
	for i in stats.gear_inventory.size():
		var item: Dictionary = stats.gear_inventory[i]
		if str(item.get("item_id", "")) == item_id and item.has("food"):
			stats.gear_inventory.remove_at(i)
			apply_food_buff(str(item["food"]))
			GameEvents.inventory_changed.emit()
			commit_hero_progress()
			GameEvents.toast_message.emit("Enjoyed %s!" % str(item.get("name", "Food")))
			return true
	return false


func apply_food_buff(kind: String) -> void:
	match kind:
		"jerky":
			_stamina_buff_timer = 180.0
			stamina = max_stamina
		"milk":
			_hp_regen_buff_timer = 45.0
		"bacta":
			if health != null:
				health.reset()


func refill_grenades(kind: String, pack_qty: int) -> int:
	var g_presets: Dictionary = {
		"thermal": {"name": "Thermal Detonator", "kind": "thermal", "damage": 76.0, "radius": 8.5, "fuse": 1.8, "impact_fuse": false},
		"ion_emp": {"name": "Ion EMP Grenade", "kind": "ion_emp", "damage": 58.0, "radius": 9.5, "fuse": 1.6, "impact_fuse": false},
		"cryo": {"name": "Cryo Concussion Charge", "kind": "cryo", "damage": 50.0, "radius": 10.0, "fuse": 1.7, "impact_fuse": false},
	}
	if g_presets.has(kind) and (equipped_grenade.is_empty() or str(equipped_grenade.get("kind", "")) != kind):
		equipped_grenade = (g_presets[kind] as Dictionary).duplicate(true)
	grenade_count = clampi(grenade_count + maxi(1, pack_qty), 0, max_grenades)
	if stats != null:
		stats.equipped_grenade = equipped_grenade.duplicate(true)
		stats.grenade_count = grenade_count
	commit_hero_progress()
	_sync_weapon_visibility()
	_emit_ui_state(true)
	return grenade_count


func try_saber_throw() -> bool:
	if not has_force_access():
		return false
	var fspec: Dictionary = ForceTraining.get_mastery_profile(stats)
	if not bool(fspec["saber_throw"]):
		GameEvents.toast_message.emit("Train Force Mastery to 650 (Hero Lvl 13) for Saber Throw")
		return false
	if _saber_throw_cooldown > 0.0 or _saber_thrown_out or stamina < 22.0 or weapon_mode != WeaponMode.LIGHTSABER:
		return false
	_saber_throw_cooldown = 1.6
	_saber_thrown_out = true
	spend_stamina(22.0)
	AudioDirector.play_sfx("saber_swing_heavy", -1.0, 0.04, 1.2)
	var origin: Vector3 = global_position + Vector3(0.0, 1.25, 0.0)
	var fwd: Vector3 = (get_aim_point(24.0) - origin).normalized()
	var max_dist: float = 18.0
	# Stop at walls so saber throw never passes through solid geometry!
	var space := get_world_3d().direct_space_state
	var wq := PhysicsRayQueryParameters3D.create(origin, origin + fwd * max_dist)
	wq.collision_mask = (1 << 0) | (1 << 6)
	wq.exclude = [get_rid()]
	var whit: Dictionary = space.intersect_ray(wq)
	var actual_dist: float = max_dist
	if not whit.is_empty():
		actual_dist = maxf(0.8, origin.distance_to(whit["position"]) - 0.35)
	var end_p: Vector3 = origin + fwd * actual_dist

	# Hide lightsaber in player's hand while thrown
	if saber_3p != null:
		saber_3p.visible = false
	_sync_weapon_visibility()
	if fp_rig != null:
		fp_rig.set_weapon_mode(int(WeaponMode.UNARMED))

	# Use the real spinning Lightsaber model instead of a flat disc
	var bcol: Color = saber_3p.blade_color if saber_3p != null else Color(0.22, 0.78, 1.0)
	var thrown := Lightsaber.new()
	thrown.blade_color = bcol
	thrown.set_owner_body(self)
	var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent_n.add_child(thrown)
	thrown.global_position = origin
	thrown.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	thrown.set_ignited(true, true)

	FightSync.tell_shot("saber", origin, end_p)
	var out_dur: float = clampf(actual_dist / 42.0, 0.14, 0.36)
	var ret_dur: float = clampf(actual_dist / 45.0, 0.14, 0.34)
	var tw := thrown.create_tween()
	var throw_dmg: float = 58.0 * _melee_mult
	tw.set_parallel(true)
	tw.tween_property(thrown, "global_position", end_p, out_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(thrown, "rotation_degrees:y", 1080.0, out_dur).from(0.0)
	tw.chain().tween_callback(func() -> void:
		if not is_instance_valid(self) or not is_inside_tree() or get_tree() == null:
			return
		SaberCuts.throw_at(origin, fwd, actual_dist + 1.0, get_tree())
		for node in get_tree().get_nodes_in_group("force_pushable"):
			var t := node as Node3D
			if not is_instance_valid(t) or t == self:
				continue
			var rel: Vector3 = t.global_position + Vector3(0, 1.1, 0) - origin
			var proj: float = rel.dot(fwd)
			if proj >= 0.0 and proj <= actual_dist + 0.8 and (rel - fwd * proj).length() <= 2.4:
				var hc := t.get_node_or_null("HealthComponent") as HealthComponent
				if hc != null:
					hc.take_damage(throw_dmg, true, t.global_position + Vector3(0, 1.2, 0), "saber_throw")
					GameEvents.player_damaged_target.emit(t, int(round(throw_dmg))))
	tw.chain().set_parallel(true)
	tw.tween_property(thrown, "global_position", origin, ret_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(thrown, "rotation_degrees:y", 2160.0, ret_dur)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(thrown):
			thrown.queue_free()
		if is_instance_valid(self):
			_saber_thrown_out = false
			if fp_rig != null:
				fp_rig.set_weapon_mode(int(weapon_mode))
			_sync_weapon_visibility())
	return true


func try_grapple() -> bool:
	if is_downed or is_mantling:
		return false
	if _grapple_cooldown > 0.0:
		GameEvents.toast_message.emit("Grapple recharging (%.1fs)" % _grapple_cooldown)
		return false
	if stamina < GRAPPLE_STAMINA_COST:
		GameEvents.toast_message.emit("Not enough stamina for grapple")
		return false
	var cam: Camera3D = get_active_camera()
	var origin: Vector3 = cam.global_position if cam != null else global_position + Vector3(0, 1.5, 0)
	var dir: Vector3 = -cam.global_basis.z if cam != null else -global_basis.z
	var space := get_world_3d().direct_space_state
	var g_range: float = GRAPPLE_RANGE + _custom_grapple_reach_bonus
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * g_range)
	q.collision_mask = (1 << 0) | (1 << 6)
	q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		# Slight upward aim-assist ray makes catching ledges & roof lips much smoother!
		var up_dir: Vector3 = (dir + Vector3(0.0, 0.14, 0.0)).normalized()
		var q2 := PhysicsRayQueryParameters3D.create(origin, origin + up_dir * g_range)
		q2.collision_mask = (1 << 0) | (1 << 6)
		q2.exclude = [get_rid()]
		hit = space.intersect_ray(q2)
	if hit.is_empty():
		return false
	_grapple_point = hit["position"]
	is_grappling = true
	_grapple_timer = GRAPPLE_MAX_DURATION
	_grapple_cooldown = GRAPPLE_COOLDOWN * _custom_grapple_cd_mult
	_grapple_launch_t = 0.0
	_grapple_latched = false
	spend_stamina(GRAPPLE_STAMINA_COST)
	double_jump_available = true
	AudioDirector.play_sfx("grapple_fire", -1.5, 0.04)
	_update_grapple_beam()
	return true


func apply_look_delta(delta_xy: Vector2) -> void:
	var g_sens: float = GameSettings.ground_sensitivity if GameSettings != null else 1.0
	var fov_scale: float = 1.0
	if _is_scoped_sniper:
		var sc_cam: Camera3D = get_active_camera()
		fov_scale = clampf((sc_cam.fov if sc_cam != null else _sniper_zoom_fov) / 76.0, 0.12, 1.0)
	var sens: float = mouse_sensitivity * g_sens * fov_scale
	_yaw -= delta_xy.x * sens
	_pitch = clampf(_pitch - delta_xy.y * sens, deg_to_rad(-88.0), deg_to_rad(88.0))
	if fp_rig != null:
		fp_rig.add_sway(delta_xy * fov_scale)


func has_sniper_optic() -> bool:
	return _custom_weapon_kind == "blaster" and _custom_ads_fov <= 40.0


func is_scoping() -> bool:
	return is_blocking and weapon_mode == WeaponMode.BLASTER and has_sniper_optic() and not studio_open and not is_downed


## How far the view zooms in while aiming a gun, 0 when not aiming. Speeders and riding animals ask for it too, their cameras show the view then.
func aim_fov() -> float:
	if is_scoping():
		return _sniper_zoom_fov
	return minf(GameSettings.fov_deg - 18.0, _custom_ads_fov) if is_blocking and weapon_mode == WeaponMode.BLASTER else 0.0


## Show the equipped winch option's hook on the flying cable.
func _set_grapple_head(winch_id: String) -> void:
	for ch in _grapple_claw.get_children():
		ch.queue_free()
	for opt in (ModularCatalog.get_template("special", "grappling_hook")["hardpoints"][0]["options"] as Array):
		if str(opt["id"]) == winch_id:
			var head: Node3D = ModularCatalog.build_part_mesh(str(opt["style"]))
			head.scale = Vector3.ONE * 1.6 # reads at cable range
			_grapple_claw.add_child(head)


func _release_grapple() -> void:
	is_grappling = false
	_grapple_timer = 0.0
	_grapple_launch_t = 0.0
	_grapple_latched = false
	if grapple_beam != null:
		grapple_beam.visible = false
	if _grapple_claw != null:
		_grapple_claw.visible = false
	if _grapple_cable_mesh != null:
		_grapple_cable_mesh.clear_surfaces()
	if _grapple_cable_mi != null:
		_grapple_cable_mi.visible = false


func set_ship_gravity_frame(ship: Node3D) -> void:
	if ship != null and is_instance_valid(ship):
		_gravity_ship = ship
		up_direction = ship.global_basis.y.normalized()
		floor_snap_length = 0.28
		floor_max_angle = deg_to_rad(52.0)
	else:
		_gravity_ship = null
		up_direction = Vector3.UP
		floor_snap_length = 0.12
		global_basis = Basis(Vector3.UP, _yaw)
		rotation.x = 0.0
		rotation.z = 0.0
		rotation.y = _yaw


func _jump_just_pressed() -> bool:
	return not jump_locked and Input.is_action_just_pressed("jump")


func _jump_held() -> bool:
	return not jump_locked and Input.is_action_pressed("jump")


func is_dev_flying() -> bool:
	return GameSettings != null and GameSettings.dev_mode and GameSettings.dev_free_fly


# Developer mode: fly where the camera looks. Walls still stop the hero, gravity doesn't.
func _tick_dev_flight(delta: float) -> void:
	if climb_state != ClimbState.NONE:
		_exit_climb(false)
	if is_grappling:
		_release_grapple()
	is_mantling = false
	is_climbing = false
	is_rolling = false
	is_sliding = false
	is_plunging = false
	is_jetpacking = false
	is_crouching = false
	is_sprinting = false
	var dir := Vector3.ZERO
	if not studio_open:
		var iv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = global_basis * Basis(Vector3.RIGHT, _pitch) * Vector3(iv.x, 0.0, iv.y)
		dir += up_direction * (float(_jump_held()) - Input.get_action_strength("crouch"))
	velocity = velocity.lerp(dir.limit_length() * (70.0 if Input.is_action_pressed("sprint") else 18.0), 1.0 - exp(-10.0 * delta))
	move_and_slide()
	_update_body_height_and_cam(delta)
	_update_locomotion_anim(0.0, false)


func _physics_process(delta: float) -> void:
	if _gravity_ship != null and is_instance_valid(_gravity_ship):
		up_direction = _gravity_ship.global_basis.y.normalized()
		global_basis = _gravity_ship.global_basis * Basis(Vector3.UP, _yaw)
	else:
		if _gravity_ship != null:
			_gravity_ship = null
		up_direction = Vector3.UP
		if climb_state == ClimbState.NONE:
			rotation.x = 0.0
			rotation.z = 0.0
			rotation.y = _yaw

	if not studio_open and not Input.is_action_pressed("jump") and not Input.is_action_just_pressed("jump"):
		jump_locked = false
	if not Input.is_action_pressed("jump"):
		_climb_jump_released = true

	# Timers
	if _grapple_cooldown > 0.0:
		_grapple_cooldown = maxf(0.0, _grapple_cooldown - delta)
	if _climb_regrab_cd > 0.0:
		_climb_regrab_cd = maxf(0.0, _climb_regrab_cd - delta)
	if _slide_cooldown > 0.0:
		_slide_cooldown = maxf(0.0, _slide_cooldown - delta)
	if _slide_chain_timer > 0.0:
		_slide_chain_timer = maxf(0.0, _slide_chain_timer - delta)
	if _slide_strike_timer > 0.0:
		_slide_strike_timer = maxf(0.0, _slide_strike_timer - delta)
	if _guard_break_timer > 0.0:
		_guard_break_timer = maxf(0.0, _guard_break_timer - delta)
	if _bacta_cooldown > 0.0:
		_bacta_cooldown = maxf(0.0, _bacta_cooldown - delta)
	if _pulse_cooldown > 0.0:
		_pulse_cooldown = maxf(0.0, _pulse_cooldown - delta)
	if _cloak_cooldown > 0.0:
		_cloak_cooldown = maxf(0.0, _cloak_cooldown - delta)
	if _cloak_timer > 0.0:
		_cloak_timer = maxf(0.0, _cloak_timer - delta)
		if _cloak_timer <= 0.0 and model_root != null:
			model_root.visible = true
	if equipped_gadgets.has("bacta") and _bacta_cooldown <= 0.0 and health != null and not is_downed and health.hp < health.max_hp * 0.30:
		_bacta_cooldown = 18.0
		health.heal(35.0)
		GameEvents.toast_message.emit("Bacta auto-injector triggered")
	if _deflect_window_timer > 0.0:
		_deflect_window_timer = maxf(0.0, _deflect_window_timer - delta)
	if _blaster_cooldown > 0.0:
		_blaster_cooldown -= delta
	if _force_cooldown > 0.0:
		_force_cooldown = maxf(0.0, _force_cooldown - delta)
	if _saber_throw_cooldown > 0.0:
		_saber_throw_cooldown = maxf(0.0, _saber_throw_cooldown - delta)
	if _grenade_cd > 0.0:
		_grenade_cd = maxf(0.0, _grenade_cd - delta)
	if _stamina_buff_timer > 0.0:
		_stamina_buff_timer = maxf(0.0, _stamina_buff_timer - delta)
	if _hp_regen_buff_timer > 0.0:
		_hp_regen_buff_timer = maxf(0.0, _hp_regen_buff_timer - delta)
		if health != null and not is_downed and health.hp < health.max_hp:
			health.heal(4.0 * delta)
	if _double_jump_hint_cd > 0.0:
		_double_jump_hint_cd = maxf(0.0, _double_jump_hint_cd - delta)
	if _tk_hint_cd > 0.0:
		_tk_hint_cd = maxf(0.0, _tk_hint_cd - delta)
	_tick_force_telekinesis(delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			_combo_step = 0
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		if _attack_timer <= _attack_active_end and saber_3p != null:
			saber_3p.end_swing()
		if _attack_timer <= 0.08 and _queued_attack:
			_queued_attack = false
			_execute_saber_swing()

	if is_grappling or climb_state != ClimbState.NONE:
		_tossed = 0.0

	var up_n: Vector3 = up_direction.normalized()
	if is_downed:
		downed_timer -= delta
		var v_up_d: float = velocity.dot(up_n)
		var v_pl_d: Vector3 = (velocity - up_n * v_up_d).move_toward(Vector3.ZERO, 16.0 * delta)
		if not is_on_floor():
			v_up_d -= GRAVITY * delta
		velocity = v_pl_d + up_n * v_up_d
		move_and_slide()
		if downed_timer <= 0.0:
			respawn_at_start()
		return

	if is_dev_flying():
		_tick_dev_flight(delta)
		return

	var input_vec: Vector2 = Vector2.ZERO if studio_open else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var raw_wish: Vector3 = global_basis * Vector3(input_vec.x, 0.0, input_vec.y)
	var wish_dir: Vector3 = raw_wish - up_n * raw_wish.dot(up_n)
	if wish_dir.length_squared() > 0.0001:
		wish_dir = wish_dir.normalized()
	else:
		wish_dir = Vector3.ZERO
	var want_crouch: bool = false if studio_open else Input.is_action_pressed("crouch")
	var just_crouched: bool = false if studio_open else Input.is_action_just_pressed("crouch")
	if not Input.is_action_pressed("sprint"):  # like BoostKey: an empty bar needs a new press
		_sprint_exhausted = false
	var want_sprint: bool = (not studio_open) and Input.is_action_pressed("sprint") and not is_blocking and not is_crouching and not _sprint_exhausted and input_vec.length_squared() > 0.04 and stamina > 0.0 and _repeater_hold <= 0.0
	is_sprinting = want_sprint and is_on_floor() and not is_rolling and not is_sliding and not is_mantling and not is_climbing

	# Smooth Crouch (CTRL only — C triggers unified Slide / Evade!)
	var can_stand: bool = not _has_ceiling_above()
	if want_crouch:
		is_crouching = not is_rolling and not is_mantling
	elif not is_sliding and can_stand:
		is_crouching = false

	if is_mantling or climb_state == ClimbState.LEDGE_MANTLE:
		_tick_ledge_mantle(delta)
		_update_body_height_and_cam(delta)
		_update_locomotion_anim(0.0, false)
		return

	if climb_state == ClimbState.LEDGE_HANG:
		_tick_ledge_hang(delta)
		_update_body_height_and_cam(delta)
		_update_locomotion_anim(0.0, false)
		return

	if climb_state == ClimbState.FREE_CLIMB:
		_tick_free_climb(delta)
		_update_body_height_and_cam(delta)
		_update_locomotion_anim(0.0, false)
		return

	if is_grappling:
		is_climbing = false
		_grapple_timer -= delta
		_grapple_launch_t = minf(1.0, _grapple_launch_t + delta / 0.11)
		if _jump_just_pressed():
			_release_grapple()
			velocity.y = maxf(velocity.y, 7.6)
		elif Input.is_action_just_pressed("crouch") or _grapple_timer <= 0.0:
			_release_grapple()
		else:
			if _grapple_launch_t >= 0.85 and not _grapple_latched:
				_grapple_latched = true
				AudioDirector.play_sfx("saber_clash_hit", -6.0, 0.06, 1.85)
			var to_anchor: Vector3 = _grapple_point - (global_position + Vector3(0, 1.1, 0))
			var dist: float = to_anchor.length()
			if _grapple_launch_t >= 0.65:
				if dist < 2.2:
					_release_grapple()
					velocity.y = maxf(velocity.y, 5.2)
					try_ledge_mantle()
				else:
					velocity = (to_anchor.normalized() + Vector3(0.0, 0.12, 0.0)).normalized() * GRAPPLE_SPEED
			if is_grappling:
				_update_grapple_beam()
	elif is_rolling:
		is_climbing = false
		_roll_timer -= delta
		var v_up_r: float = velocity.dot(up_n)
		var roll_p: Vector3 = _roll_dir - up_n * _roll_dir.dot(up_n)
		roll_p = roll_p.normalized() if roll_p.length_squared() > 0.0001 else Vector3.ZERO
		if not is_on_floor():
			v_up_r -= GRAVITY * delta
		velocity = roll_p * ROLL_SPEED + up_n * v_up_r
		if _roll_timer <= 0.0:
			is_rolling = false
			health.invulnerable = false
	elif is_sliding:
		is_climbing = false
		_slide_timer -= delta
		_slide_strike_timer = 0.40
		if health != null:
			health.damage_mult = 0.65
		var slope_n: Vector3 = get_floor_normal()
		var downhill_dot: float = slope_n.dot(_slide_dir) if is_on_floor() else 0.0
		var v_up_s: float = velocity.dot(up_n)
		var cur_spd: float = (velocity - up_n * v_up_s).length()
		if downhill_dot > 0.08:
			cur_spd = minf(SLIDE_SPEED * 1.18 * _move_speed_mult, cur_spd + 9.0 * delta)
		else:
			var t_slide: float = clampf(1.0 - _slide_timer / SLIDE_DURATION, 0.0, 1.0)
			cur_spd = maxf(0.0, cur_spd - (5.5 + t_slide * 14.0) * delta)
		var slide_p: Vector3 = _slide_dir - up_n * _slide_dir.dot(up_n)
		slide_p = slide_p.normalized() if slide_p.length_squared() > 0.0001 else Vector3.ZERO
		if not is_on_floor():
			v_up_s -= GRAVITY * delta
		velocity = slide_p * cur_spd + up_n * v_up_s
		if _jump_just_pressed() and is_on_floor():
			# Satisfying slide-jump momentum launch!
			_end_slide()
			velocity = slide_p * (cur_spd * 1.05) + up_n * (JUMP_VEL * 1.04)
			AudioDirector.play_sfx("jump_whoosh", -3.0, 0.05, 1.12)
		elif _slide_timer <= 0.0 or cur_spd < 3.0 or (not want_crouch and _slide_timer < SLIDE_DURATION - 0.24):
			_end_slide()
	elif is_plunging:
		velocity -= up_n * (26.0 * delta)
		var v_up_pl: float = velocity.dot(up_n)
		if v_up_pl > -18.5:
			velocity += up_n * (-18.5 - v_up_pl)
	else:
		if health != null and health.damage_mult != 1.0:
			health.damage_mult = 1.0
		var speed_tgt: float = (CROUCH_SPEED if is_crouching else (SPRINT_SPEED if want_sprint else WALK_SPEED)) * _move_speed_mult * (0.62 if _repeater_hold > 0.0 else 1.0)
		if is_blocking:
			speed_tgt *= 0.62
		var v_up: float = velocity.dot(up_n)
		var v_planar: Vector3 = velocity - up_n * v_up
		var accel: float = 14.0 if is_on_floor() else 5.5
		if _tossed > 0.0:
			_tossed = 0.0 if is_on_floor() and _tossed > 0.15 or is_jetpacking else _tossed + delta
			accel = 0.45
		v_planar = v_planar.lerp(wish_dir * speed_tgt, 1.0 - exp(-accel * delta))
		var jp_override_3d: bool = false

		# Jump / Force Double Jump / Wall-Climb / Ledge-Mantle / Jetpack Flight
		if is_on_floor():
			is_climbing = false
			_air_jumps_left = int(ForceTraining.get_mastery_profile(stats)["air_jumps"])
			double_jump_available = _air_jumps_left > 0
			jetpack_fuel = minf(max_jetpack_fuel, jetpack_fuel + 36.0 * delta)
			is_jetpacking = false
			if _jump_just_pressed():
				v_up = JUMP_VEL
				AudioDirector.play_sfx("jump_whoosh", -4.0, 0.05)
				if animator != null:
					animator.play_fullbody_override(&"jump_start", 0.25)
			elif _gravity_ship != null:
				v_up = maxf(v_up, -1.5)
		else:
			var want_climb: bool = (not studio_open) and _climb_jump_released and _jump_held() and Input.is_action_pressed("move_forward")
			if want_climb and _climb_regrab_cd <= 0.0 and try_ledge_mantle():
				return
			elif want_climb and _climb_regrab_cd <= 0.0 and stamina > 6.0 and try_enter_climb():
				return
			else:
				is_climbing = false
				var fprof: Dictionary = ForceTraining.get_mastery_profile(stats)
				var has_djump: bool = bool(fprof["double_jump"])
				if _jump_just_pressed():
					if _air_jumps_left > 0 and stamina >= AIR_JUMP_STAMINA:
						spend_stamina(AIR_JUMP_STAMINA)
						var is_triple: bool = bool(fprof["triple_jump"]) and _air_jumps_left == 1
						_air_jumps_left -= 1
						double_jump_available = _air_jumps_left > 0
						v_up = float(fprof["air_jump_vel"])
						AudioDirector.play_sfx("force_double_jump", -1.2, 0.04, 1.22 if is_triple else 1.0)
						if animator != null:
							animator.play_fullbody_override(&"double_jump_flip", 0.44)
						ForceTraining.add_mastery(stats, 3.0)
					elif not has_djump and has_force_access() and _double_jump_hint_cd <= 0.0:
						_double_jump_hint_cd = 4.0
						GameEvents.toast_message.emit("Train Force Mastery to 200 (Hero Lvl 4) for Force Double Jump")
				elif _jump_held() and (_air_jumps_left <= 0 or stamina < AIR_JUMP_STAMINA) and jetpack_fuel > 4.0 and equipped_gadgets.has("jetpack"):
					is_jetpacking = true
					var flight_mode: bool = (GameSettings == null or GameSettings.jetpack_flight_mode)
					if flight_mode:
						jp_override_3d = true
						var turbo: bool = Input.is_action_pressed("sprint") and jetpack_fuel > 8.0
						jetpack_fuel = maxf(0.0, jetpack_fuel - (24.0 if turbo else 16.0) * delta)
						var cam_jp: Camera3D = get_active_camera()
						var look_fwd: Vector3 = -cam_jp.global_basis.z if cam_jp != null else -global_basis.z
						var look_right: Vector3 = cam_jp.global_basis.x if cam_jp != null else global_basis.x
						var iv_jp: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
						# Strictly follow camera pitch + strafe (no forced upward climb when flying level!)
						var jp_dir: Vector3 = look_fwd * (1.0 if iv_jp.y <= 0.15 else -0.45) + look_right * (iv_jp.x * 0.85)
						if jp_dir.length_squared() < 0.01:
							jp_dir = look_fwd
						jp_dir = jp_dir.normalized()
						var jp_spd: float = 52.0 if turbo else 34.0
						velocity = velocity.lerp(jp_dir * jp_spd, 1.0 - exp(-8.5 * delta))
						if model_root != null:
							model_root.rotation.x = lerpf(model_root.rotation.x, deg_to_rad(-28.0), 1.0 - exp(-8.0 * delta))
					else:
						jetpack_fuel = maxf(0.0, jetpack_fuel - 30.0 * delta)
						v_up = minf(JETPACK_MAX_UP, v_up + (JETPACK_ACCEL - GRAVITY) * delta)
						if model_root != null:
							model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
				else:
					is_jetpacking = false
					v_up -= GRAVITY * delta
					if model_root != null and not is_downed:
						model_root.rotation.x = lerpf(model_root.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
		if not jp_override_3d:
			velocity = v_planar + up_n * v_up

	# Stamina drain (sprinting) & delayed regeneration
	if _stamina_regen_delay > 0.0:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
	var air_sprint: bool = want_sprint and not is_on_floor() and not (is_rolling or is_sliding or is_plunging or is_jetpacking or is_grappling)
	if is_sprinting or air_sprint:
		spend_stamina(18.0 * delta)
	elif not is_rolling and not is_sliding and not is_climbing and not is_blocking and _stamina_regen_delay <= 0.0:
		var s_regen_mult: float = 1.15 if _stamina_buff_timer > 0.0 else 1.0
		stamina = minf(max_stamina, stamina + stamina_regen_rate * s_regen_mult * delta)

	if _gravity_ship == null:
		_try_stair_step_up(delta)
	var pre_up_vel: float = velocity.dot(up_n)
	move_and_slide()
	if is_plunging and is_on_floor():
		_execute_plunge_impact()
	elif not _was_on_floor and is_on_floor() and pre_up_vel < -4.2 and fp_rig != null:
		fp_rig.trigger_landing_dip(absf(pre_up_vel))
	_was_on_floor = is_on_floor()
	_prev_vel_y = velocity.dot(up_n)
	_update_body_height_and_cam(delta)
	_tick_coop_revive(delta)

	# Fell out of the world (the floor of Kessara's canyon, full of gas, lies at -58)
	if _gravity_ship == null and global_position.y < -80.0:
		respawn_at_start()

	# Jetpack & Slide Dust FX
	if jetpack_fx != null:
		jetpack_fx.emitting = is_jetpacking
	if slide_fx != null:
		slide_fx.emitting = is_sliding and is_on_floor()
	if jetpack_audio != null and jetpack_audio.stream != null:
		if is_jetpacking and not jetpack_audio.playing:
			jetpack_audio.play()
		elif not is_jetpacking and jetpack_audio.playing:
			jetpack_audio.stop()

	# Footstep cadence
	var h_speed: float = (velocity - up_n * velocity.dot(up_n)).length()
	if is_on_floor() and h_speed > 1.8 and not is_rolling and not is_sliding:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = clampf(0.46 - h_speed * 0.022, 0.22, 0.44)
			AudioDirector.play_sfx("footstep_sand", -8.0, 0.12)

	if weapon_mode == WeaponMode.BLASTER and not _tk_active and not studio_open and not is_downed and climb_state == ClimbState.NONE and Input.is_action_pressed("attack_primary") and GameSettings.mouse_captured():
		fire_blaster()
	_update_grenade_aim_arc()
	_update_locomotion_anim(h_speed, want_sprint)


func _on_blueprint_equipped(_cat: String, bp_dict: Dictionary, _stats: Dictionary) -> void:
	equip_custom_blueprint(bp_dict, true)


func _set_head_accessories_visible(vis: bool) -> void:
	if model_root == null:
		return
	var app_raw: Variant = stats.appearance if stats != null else null
	HeroAppearance.set_helmet_hair_hidden(model_root, not vis, app_raw)


func _attach_modular_helmet_3d(tid: String, parts: Dictionary) -> void:
	if _custom_helmet_mesh != null:
		_custom_helmet_mesh.queue_free(); _custom_helmet_mesh = null
	if _custom_helmet_root_3p != null:
		_custom_helmet_root_3p.queue_free(); _custom_helmet_root_3p = null
	if model_root == null:
		return
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	var att := skel.get_node_or_null("HelmetSocket") as BoneAttachment3D
	if att == null:
		att = BoneAttachment3D.new()
		att.name = "HelmetSocket"
		att.bone_name = "Head"
		skel.add_child(att)
	_custom_helmet_root_3p = ModularCatalog.build_assembled_mesh("helmet", tid, parts)
	_custom_helmet_root_3p.name = "ModularHelmet3P"
	_custom_helmet_root_3p.position = Vector3(0.0, 0.10, 0.0)
	_custom_helmet_root_3p.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_custom_helmet_root_3p.scale = Vector3(0.84, 0.84, 0.84)
	for ch in _custom_helmet_root_3p.find_children("*", "VisualInstance3D", true, false):
		(ch as VisualInstance3D).layers = 1 << 2
	att.add_child(_custom_helmet_root_3p)
	_set_head_accessories_visible(false)


func _attach_modular_armor_3d(tid: String, parts: Dictionary) -> void:
	if _custom_armor_mesh != null:
		_custom_armor_mesh.queue_free(); _custom_armor_mesh = null
	if _custom_armor_root_3p != null:
		_custom_armor_root_3p.queue_free(); _custom_armor_root_3p = null
	if model_root == null:
		return
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	var att_a := skel.get_node_or_null("ArmorSocket") as BoneAttachment3D
	if att_a == null:
		att_a = BoneAttachment3D.new()
		att_a.name = "ArmorSocket"
		att_a.bone_name = "Chest"
		skel.add_child(att_a)
	var armor_parts: Dictionary = parts.duplicate(true)
	if str(armor_parts.get("back", "")) == "jetpack":
		armor_parts["back"] = "std"
	_custom_armor_root_3p = ModularCatalog.build_assembled_mesh("armor", tid, armor_parts)
	_custom_armor_root_3p.name = "ModularArmor3P"
	_custom_armor_root_3p.position = Vector3(0.0, 0.03, 0.0)
	_custom_armor_root_3p.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_custom_armor_root_3p.scale = Vector3(0.76, 0.76, 0.76)
	for ch in _custom_armor_root_3p.find_children("*", "VisualInstance3D", true, false):
		(ch as VisualInstance3D).layers = 1 << 2
	att_a.add_child(_custom_armor_root_3p)
	HeroAppearance.set_armor_worn(model_root, true)


func swap_blaster_slot(target_slot: int = -1) -> void:
	if stats == null:
		return
	var next_slot: int = (1 - active_blaster_slot) if target_slot < 0 else clampi(target_slot, 0, 1)
	var slot_key: String = "weapon_2" if next_slot == 1 else "weapon"
	var rec: Dictionary = stats.equipped_gear.get(slot_key, {})
	if next_slot == 1 and rec.is_empty():
		return
	active_blaster_slot = next_slot
	stats.active_blaster_slot = active_blaster_slot
	_apply_blaster_record(rec)
	switch_weapon(WeaponMode.BLASTER)
	_emit_ui_state(true)
	commit_hero_progress()
	var nm: String = str(rec.get("name", "DL-44 Blaster")) if not rec.is_empty() else "DL-44 Blaster"
	GameEvents.toast_message.emit("Switched to %s (Blaster %d)" % [nm, active_blaster_slot + 1])


func _apply_blaster_record(rec: Dictionary) -> void:
	_live_weapon_hash = rec.hash()
	if not (rec.get("modular_loadout") is Dictionary) and not (rec.get("bp_dict") is Dictionary):
		if _custom_weapon_mesh != null:
			_custom_weapon_mesh.queue_free(); _custom_weapon_mesh = null
		if _custom_weapon_root_3p != null:
			_custom_weapon_root_3p.queue_free(); _custom_weapon_root_3p = null
		_custom_weapon_name = ""
		_custom_weapon_kind = ""
		_custom_dps_mult = 1.0
		_custom_crit_bonus = 0.0
		_custom_bolt_speed = 46.0
		_custom_ads_fov = 64.0
		_custom_stun_bolts = false
		_custom_overcharge = false
		_set_repeater({})
		if fp_rig != null:
			fp_rig.set_custom_weapon_mesh(null, "")
		_sync_weapon_visibility()
		return
	if rec.has("modular_loadout") and rec["modular_loadout"] is Dictionary:
		var ml: Dictionary = rec["modular_loadout"]
		var msd: Dictionary = ModularCatalog.compute_loadout_stats("weapon", str(ml.get("template_id", "")), ml.get("parts", {}), stats.get_attr("int") if stats != null else 3)
		_restore_modular_gear("weapon", ml, msd)
	elif rec.has("bp_dict") and rec["bp_dict"] is Dictionary:
		equip_custom_blueprint(rec["bp_dict"], false)


func _on_modular_loadout_applied(cat: String, loadout: Dictionary, sd: Dictionary, target_slot: String = "", stash_old: bool = true, source_meta: Dictionary = {}) -> void:
	var tid: String = str(loadout.get("template_id", ""))
	var parts_d: Dictionary = loadout.get("parts", {})
	var is_loaner: bool = bool(source_meta.get("loaner", false))
	var owner_hid: String = str(source_meta.get("owner_hero_id", ""))
	if stats != null and tid != "" and not is_loaner:
		stats.modular_template_configs["%s:%s" % [cat, tid]] = parts_d.duplicate(true)
		stats.modular_loadouts[cat] = loadout.duplicate(true)
	match cat:
		"weapon":
			var kind: String = str(sd.get("kind", "blaster"))
			if kind == "lightsaber" and not has_force_access():
				GameEvents.toast_message.emit("Only Force-sensitive heroes can wield a lightsaber")
				return
			var eq_slot: String = "saber" if kind == "lightsaber" else (target_slot if target_slot != "" else "weapon")
			if stats != null:
				if stash_old:
					var prev_w: Dictionary = stats.equipped_gear.get(eq_slot, {})
					if eq_slot == "saber" and source_meta.is_empty() and prev_w.get("modular_loadout") is Dictionary:
						# A saber is no bag item: building a new one takes the old one apart again
						if not bool(prev_w.get("loaner", false)):
							var prev_ml: Dictionary = prev_w["modular_loadout"]
							var prev_sd: Dictionary = ModularCatalog.compute_loadout_stats("weapon", str(prev_ml.get("template_id", "")), prev_ml.get("parts", {}))
							stats.add_resources(prev_sd["recipe"])
							GameEvents.resources_changed.emit(stats.resources.duplicate(true), stats.credits)
					elif not prev_w.is_empty():
						stats.gear_inventory.append(prev_w.duplicate(true))
				var new_w := {
					"item_id": "mod_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)],
					"name": str(loadout.get("name", "Custom Weapon")),
					"category": "weapon",
					"modular_loadout": loadout.duplicate(true),
					"stats_summary": "%.0f DPS · %.0f m/s" % [float(sd.get("dps", 28.0)), maxf(38.0, float(sd.get("bolt_speed", 46.0)))],
				}
				if is_loaner:
					new_w["loaner"] = true
				if owner_hid != "":
					new_w["owner_hero_id"] = owner_hid
				stats.equipped_gear[eq_slot] = new_w
				_live_weapon_hash = new_w.hash()
				if eq_slot == "weapon_2":
					active_blaster_slot = 1
					stats.active_blaster_slot = 1
				elif eq_slot == "weapon":
					active_blaster_slot = 0
					stats.active_blaster_slot = 0
				GameEvents.inventory_changed.emit()
				commit_hero_progress()
			_restore_modular_gear("weapon", loadout, sd)
			switch_weapon(WeaponMode.LIGHTSABER if kind == "lightsaber" else WeaponMode.BLASTER)
			_sync_weapon_visibility()
			_emit_ui_state(true)
			GameEvents.toast_message.emit("Built & equipped %s (%.0f DPS · %.0f m/s)" % [_custom_weapon_name, float(sd.get("dps", 28.0)), _custom_bolt_speed])
		"grenade":
			if stats != null and stash_old:
				var prev_g: Dictionary = stats.equipped_gear.get("grenade", {})
				if not prev_g.is_empty():
					stats.gear_inventory.append(prev_g.duplicate(true))
			equipped_grenade = {
				"name": str(loadout.get("name", "Thermal Detonator")),
				"kind": str(sd.get("kind", "thermal")),
				"damage": float(sd.get("dps", 76.0)),
				"radius": float(sd.get("blast_radius", 8.5)),
				"fuse": float(sd.get("fuse", 1.8)),
				"impact_fuse": bool(sd.get("impact_fuse", false)),
			}
			grenade_count = max_grenades
			if stats != null:
				stats.equipped_grenade = equipped_grenade.duplicate(true)
				stats.grenade_count = grenade_count
				var g_rec := {
					"item_id": "mod_grd_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)],
					"name": str(equipped_grenade["name"]),
					"category": "grenade",
					"modular_loadout": loadout.duplicate(true),
					"stats_summary": "%.0f dmg · %.1fm" % [float(equipped_grenade["damage"]), float(equipped_grenade["radius"])],
				}
				if is_loaner:
					g_rec["loaner"] = true
				if owner_hid != "":
					g_rec["owner_hero_id"] = owner_hid
				stats.equipped_gear["grenade"] = g_rec
				GameEvents.inventory_changed.emit()
			commit_hero_progress()
			_emit_ui_state(true)
			GameEvents.toast_message.emit("Built & equipped %s x%d [Press 6]" % [str(equipped_grenade["name"]), grenade_count])
		"special":
			_custom_grapple_reach_bonus = maxf(0.0, float(sd.get("reach_bonus", 0.0)))
			_custom_grapple_cd_mult = clampf(float(sd.get("cooldown_mult", 1.0)), 0.3, 1.0)
			_set_grapple_head(str((loadout.get("parts", {}) as Dictionary).get("winch", "std")))
		"helmet":
			equipped_hud_chips = sd.get("hud_chips", PackedStringArray())
			_attach_modular_helmet_3d(tid if tid != "" else "scout_visor", parts_d)
			if stats != null:
				if stash_old:
					var prev_h: Dictionary = stats.equipped_gear.get("helmet", {})
					if not prev_h.is_empty():
						stats.gear_inventory.append(prev_h.duplicate(true))
				var h_rec := {
					"item_id": "mod_hlm_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)],
					"name": str(loadout.get("name", "Helmet")),
					"category": "helmet",
					"modular_loadout": loadout.duplicate(true),
					"stats_summary": _summarize_gear_stats("helmet", sd),
				}
				if is_loaner:
					h_rec["loaner"] = true
				if owner_hid != "":
					h_rec["owner_hero_id"] = owner_hid
				stats.equipped_gear["helmet"] = h_rec
				GameEvents.inventory_changed.emit()
			commit_hero_progress()
			GameEvents.helmet_hud_chips_changed.emit(equipped_hud_chips)
			GameEvents.toast_message.emit("Built & equipped helmet '%s'" % str(loadout.get("name", "Helmet")))
		"armor":
			equipped_gadgets = sd.get("armor_gadgets", PackedStringArray())
			_attach_modular_armor_3d(tid if tid != "" else "frontier_rig", parts_d)
			_sync_jetpack_visual()
			stats.remove_source("custom_armor")
			stats.add_modifier("custom_armor", "max_hp", "add", float(sd.get("armor_hp_bonus", 0.0)))
			if stash_old:
				var prev_a: Dictionary = stats.equipped_gear.get("armor", {})
				if not prev_a.is_empty():
					stats.gear_inventory.append(prev_a.duplicate(true))
			var a_rec := {
				"item_id": "mod_arm_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)],
				"name": str(loadout.get("name", "Armor")),
				"category": "armor",
				"modular_loadout": loadout.duplicate(true),
				"stats_summary": _summarize_gear_stats("armor", sd),
			}
			if is_loaner:
				a_rec["loaner"] = true
			if owner_hid != "":
				a_rec["owner_hero_id"] = owner_hid
			stats.equipped_gear["armor"] = a_rec
			_refresh_derived_stats(false)
			GameEvents.inventory_changed.emit()
			commit_hero_progress()
			GameEvents.armor_gadgets_changed.emit(equipped_gadgets)
			GameEvents.toast_message.emit("Built & equipped armor '%s'" % str(loadout.get("name", "Armor")))


func _build_gear_record(bp_dict: Dictionary, stats_dict: Dictionary) -> Dictionary:
	return {
		"item_id": "gear_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)],
		"name": str(bp_dict.get("name", "Custom gear")),
		"category": str(bp_dict.get("category", "weapon")),
		"bp_dict": bp_dict.duplicate(true),
		"stats_summary": _summarize_gear_stats(str(bp_dict.get("category", "weapon")), stats_dict),
	}


func _summarize_gear_stats(cat: String, sd: Dictionary) -> String:
	var parts: PackedStringArray = []
	match cat:
		"weapon":
			parts.append("%.0f DPS" % float(sd.get("dps", 0.0)))
			for wm in (sd.get("weapon_mods", PackedStringArray()) as PackedStringArray):
				parts.append(str(wm).capitalize())
		"special":
			_custom_grapple_reach_bonus = maxf(0.0, float(sd.get("reach_bonus", 0.0)))
			_custom_grapple_cd_mult = clampf(float(sd.get("cooldown_mult", 1.0)), 0.3, 1.0)
		"helmet":
			for ch in (sd.get("hud_chips", PackedStringArray()) as PackedStringArray):
				parts.append(str(ch).replace("_", " ").capitalize())
		"armor":
			parts.append("+%.0f HP" % float(sd.get("armor_hp_bonus", 0.0)))
			for g in (sd.get("armor_gadgets", PackedStringArray()) as PackedStringArray):
				parts.append(str(g).replace("_", " ").capitalize())
	var qr: String = str(sd.get("quality_rating", ""))
	if qr != "" and qr != "Standard":
		parts.append(qr)
	return " · ".join(parts) if not parts.is_empty() else cat.capitalize()


func add_item_to_inventory(item: Dictionary) -> void:
	if item.is_empty():
		return
	var copy: Dictionary = item.duplicate(true)
	if str(copy.get("item_id", "")) == "":
		copy["item_id"] = "item_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)]
	stats.gear_inventory.append(copy)
	GameEvents.inventory_changed.emit()
	commit_hero_progress()


func has_tool(tool: String) -> bool:
	return stats != null and stats.gear_inventory.any(func(i: Dictionary) -> bool: return str(i.get("tool", "")) == tool)


func equip_inventory_item(item_id: String) -> bool:
	return equip_inventory_item_to_slot(item_id, "")


func pickup_world_item(item_data: Dictionary) -> Dictionary:
	if item_data.is_empty():
		return {}
	var copy: Dictionary = item_data.duplicate(true)
	var owner_id: String = str(copy.get("owner_hero_id", ""))
	if owner_id != "" and stats != null and stats.hero_id != "" and owner_id != stats.hero_id:
		copy["loaner"] = true
	elif owner_id != "" and stats != null and owner_id == stats.hero_id:
		copy.erase("loaner")
	# Auto-equip picked-up blasters into the first free blaster slot!
	if stats != null and str(copy.get("category", "")) == "weapon" and (not _is_record_saber(copy) or has_force_access()):
		var free_slot: String = ""
		if _is_record_saber(copy):
			free_slot = "saber" if (stats.equipped_gear.get("saber", {}) as Dictionary).is_empty() else ""
		elif (stats.equipped_gear.get("weapon", {}) as Dictionary).is_empty():
			free_slot = "weapon"
		elif (stats.equipped_gear.get("weapon_2", {}) as Dictionary).is_empty():
			free_slot = "weapon_2"
		if free_slot != "":
			if copy.has("modular_loadout") and copy["modular_loadout"] is Dictionary:
				var ml_p: Dictionary = copy["modular_loadout"]
				var msd_p: Dictionary = ModularCatalog.compute_loadout_stats("weapon", str(ml_p.get("template_id", "")), ml_p.get("parts", {}), stats.get_attr("int"))
				var smeta := {"loaner": bool(copy.get("loaner", false)), "owner_hero_id": owner_id}
				_on_modular_loadout_applied("weapon", ml_p, msd_p, free_slot, false, smeta)
				return copy
			else:
				stats.equipped_gear[free_slot] = copy.duplicate(true)
				if free_slot != "saber":
					active_blaster_slot = 1 if free_slot == "weapon_2" else 0
					stats.active_blaster_slot = active_blaster_slot
				switch_weapon(WeaponMode.LIGHTSABER if free_slot == "saber" else WeaponMode.BLASTER)
				GameEvents.inventory_changed.emit()
				commit_hero_progress()
				return copy
	add_item_to_inventory(copy)
	return copy


func strip_loaner_gear(reason: String = "") -> int:
	if stats == null:
		return 0
	var removed: int = 0
	for i in range(stats.gear_inventory.size() - 1, -1, -1):
		if bool((stats.gear_inventory[i] as Dictionary).get("loaner", false)):
			stats.gear_inventory.remove_at(i)
			removed += 1
	for slot in ["weapon", "weapon_2", "saber", "helmet", "armor", "grenade", "special"]:
		var eq: Variant = stats.equipped_gear.get(slot, {})
		if eq is Dictionary and bool((eq as Dictionary).get("loaner", false)):
			var loaner_id: String = str((eq as Dictionary).get("item_id", ""))
			unequip_gear_slot(slot)
			for i in range(stats.gear_inventory.size() - 1, -1, -1):
				var gi: Dictionary = stats.gear_inventory[i]
				if bool(gi.get("loaner", false)) or (loaner_id != "" and str(gi.get("item_id", "")) == loaner_id):
					stats.gear_inventory.remove_at(i)
					removed += 1
					break
	if removed > 0:
		GameEvents.inventory_changed.emit()
		commit_hero_progress()
		if reason != "":
			GameEvents.toast_message.emit("Borrowed gear returned")
	return removed


func equip_inventory_item_to_slot(item_id: String, target_slot: String = "") -> bool:
	for i in stats.gear_inventory.size():
		var rec: Dictionary = stats.gear_inventory[i]
		if str(rec.get("item_id", "")) == item_id:
			if _is_record_saber(rec) and not has_force_access():
				GameEvents.toast_message.emit("Only Force-sensitive heroes can wield a lightsaber")
				return false
			stats.gear_inventory.remove_at(i)
			if rec.has("modular_loadout"):
				var ml: Dictionary = rec["modular_loadout"]
				var cat_m: String = str(ml.get("category", "weapon"))
				var msd: Dictionary = ModularCatalog.compute_loadout_stats(cat_m, str(ml.get("template_id", "")), ml.get("parts", {}), stats.get_attr("int"))
				var smeta := {"loaner": bool(rec.get("loaner", false)), "owner_hero_id": str(rec.get("owner_hero_id", ""))}
				_on_modular_loadout_applied(cat_m, ml, msd, target_slot, true, smeta)
			else:
				equip_custom_blueprint(rec.get("bp_dict", {}), true, rec)
			return true
	return false


func unequip_gear_slot(slot: String) -> bool:
	if not stats.equipped_gear.has(slot):
		return false
	var old_rec: Dictionary = stats.equipped_gear[slot]
	if old_rec.is_empty():
		return false
	stats.equipped_gear[slot] = {}
	stats.gear_inventory.append(old_rec)
	match slot:
		"special":
			_custom_grapple_reach_bonus = 0.0
			_custom_grapple_cd_mult = 1.0
			_set_grapple_head("std")
		"helmet":
			if _custom_helmet_mesh != null:
				_custom_helmet_mesh.queue_free(); _custom_helmet_mesh = null
			if _custom_helmet_root_3p != null:
				_custom_helmet_root_3p.queue_free(); _custom_helmet_root_3p = null
			_set_head_accessories_visible(true)
			equipped_hud_chips = PackedStringArray()
			GameEvents.helmet_hud_chips_changed.emit(equipped_hud_chips)
		"armor":
			if _custom_armor_mesh != null:
				_custom_armor_mesh.queue_free(); _custom_armor_mesh = null
			if _custom_armor_root_3p != null:
				_custom_armor_root_3p.queue_free(); _custom_armor_root_3p = null
			HeroAppearance.set_armor_worn(model_root, false)
			equipped_gadgets = PackedStringArray()
			_sync_jetpack_visual()
			stats.remove_source("custom_armor")
			_refresh_derived_stats(false)
			GameEvents.armor_gadgets_changed.emit(equipped_gadgets)
		"grenade":
			equipped_grenade = {"name": "Thermal Detonator", "kind": "thermal", "damage": 76.0, "radius": 8.5, "fuse": 1.8, "impact_fuse": false}
			if weapon_mode == WeaponMode.GRENADE:
				switch_weapon(WeaponMode.UNARMED)
		"saber":
			if weapon_mode == WeaponMode.LIGHTSABER:
				_clear_active_weapon_meshes()
				switch_weapon(WeaponMode.UNARMED)
			_emit_ui_state(true)
		"weapon", "weapon_2":
			var is_active_slot: bool = (slot == "weapon" and active_blaster_slot == 0) or (slot == "weapon_2" and active_blaster_slot == 1)
			if is_active_slot:
				var fallback_slot: String = "weapon_2" if slot == "weapon" else "weapon"
				var fb: Dictionary = stats.equipped_gear.get(fallback_slot, {})
				if not fb.is_empty():
					active_blaster_slot = 1 if fallback_slot == "weapon_2" else 0
					stats.active_blaster_slot = active_blaster_slot
					_load_weapon_for_mode()
				else:
					active_blaster_slot = 0
					stats.active_blaster_slot = 0
					if weapon_mode != WeaponMode.LIGHTSABER:
						_clear_active_weapon_meshes()
						_apply_blaster_record({})
					if weapon_mode == WeaponMode.BLASTER:
						switch_weapon(WeaponMode.UNARMED)
			_sync_weapon_visibility()
			_emit_ui_state(true)
	GameEvents.inventory_changed.emit()
	commit_hero_progress()
	return true


func drop_gear_item(id_or_slot: String, from_equipped: bool = false) -> bool:
	var dropped: Dictionary = {}
	if from_equipped:
		if not stats.equipped_gear.has(id_or_slot):
			return false
		dropped = (stats.equipped_gear[id_or_slot] as Dictionary).duplicate(true)
		if dropped.is_empty():
			return false
		unequip_gear_slot(id_or_slot)
		# Remove the unequipped record we just put in backpack
		for i in range(stats.gear_inventory.size() - 1, -1, -1):
			if str((stats.gear_inventory[i] as Dictionary).get("item_id", "")) == str(dropped.get("item_id", "")):
				stats.gear_inventory.remove_at(i)
				break
	else:
		for i in stats.gear_inventory.size():
			var rec: Dictionary = stats.gear_inventory[i]
			if str(rec.get("item_id", "")) == id_or_slot:
				dropped = rec.duplicate(true)
				stats.gear_inventory.remove_at(i)
				break
	if dropped.is_empty():
		return false
	if str(dropped.get("owner_hero_id", "")) == "" and stats != null and stats.hero_id != "":
		dropped["owner_hero_id"] = stats.hero_id
	var drop_pos: Vector3 = global_position + (-global_basis.z * 1.65) + Vector3(0.0, 0.35, 0.0)
	GameEvents.inventory_changed.emit()
	GameEvents.item_drop_requested.emit(dropped, drop_pos)
	commit_hero_progress()
	GameEvents.toast_message.emit("Dropped '%s'" % str(dropped.get("name", "Gear")))
	return true


func equip_custom_blueprint(bp_dict: Dictionary, track_in_inventory: bool = true, existing_record: Dictionary = {}) -> Dictionary:
	var bp := VoxelBlueprintData.from_dict(bp_dict)
	var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
	var stats_dict: Dictionary = CoreGraphSolver.solve(bp, stats.get_attr("int"))
	var mesh: ArrayMesh = mres["mesh"]
	var cat: String = bp.category

	if track_in_inventory and cat in ["weapon", "helmet", "armor"]:
		var slot: String = "saber" if str(stats_dict.get("weapon_kind", "")) == "lightsaber" else cat
		if slot == "saber" and not has_force_access():
			GameEvents.toast_message.emit("Only Force-sensitive heroes can wield a lightsaber")
			return stats_dict
		var prev: Dictionary = stats.equipped_gear.get(slot, {})
		if not prev.is_empty():
			stats.gear_inventory.append(prev.duplicate(true))
		var rec: Dictionary = existing_record.duplicate(true) if not existing_record.is_empty() else _build_gear_record(bp_dict, stats_dict)
		stats.equipped_gear[slot] = rec
		if cat == "weapon":
			_live_weapon_hash = rec.hash()
		GameEvents.inventory_changed.emit()

	if model_root == null:
		return stats_dict
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return stats_dict
	var skel := skels[0] as Skeleton3D

	match cat:
		"helmet":
			if _custom_helmet_mesh != null:
				_custom_helmet_mesh.queue_free()
			var att := skel.get_node_or_null("HelmetSocket") as BoneAttachment3D
			if att == null:
				att = BoneAttachment3D.new()
				att.name = "HelmetSocket"
				att.bone_name = "Head"
				skel.add_child(att)
			_custom_helmet_mesh = MeshInstance3D.new()
			_custom_helmet_mesh.mesh = mesh
			_custom_helmet_mesh.position = Vector3(0.0, 0.14, 0.02)
			_custom_helmet_mesh.layers = 1 << 2
			att.add_child(_custom_helmet_mesh)
			equipped_hud_chips = stats_dict["hud_chips"]
			GameEvents.helmet_hud_chips_changed.emit(equipped_hud_chips)
			GameEvents.toast_message.emit("Equipped helmet '%s'" % bp.name)

		"armor":
			if _custom_armor_mesh != null:
				_custom_armor_mesh.queue_free()
			var att_a := skel.get_node_or_null("ArmorSocket") as BoneAttachment3D
			if att_a == null:
				att_a = BoneAttachment3D.new()
				att_a.name = "ArmorSocket"
				att_a.bone_name = "Chest"
				skel.add_child(att_a)
			_custom_armor_mesh = MeshInstance3D.new()
			_custom_armor_mesh.mesh = mesh
			_custom_armor_mesh.position = Vector3(0.0, 0.08, 0.0)
			_custom_armor_mesh.layers = 1 << 2
			att_a.add_child(_custom_armor_mesh)
			HeroAppearance.set_armor_worn(model_root, true)
			equipped_gadgets = stats_solved_gadgets(stats_dict)
			_sync_jetpack_visual()
			var bonus: float = float(stats_dict["armor_hp_bonus"])
			stats.remove_source("custom_armor")
			stats.add_modifier("custom_armor", "max_hp", "add", bonus)
			_refresh_derived_stats(false)
			GameEvents.armor_gadgets_changed.emit(equipped_gadgets)
			GameEvents.toast_message.emit("Equipped armor '%s' (+%.0f HP)" % [bp.name, bonus])

		"weapon":
			var w_kind: String = str(stats_dict["weapon_kind"])
			if w_kind == "none":
				w_kind = "blaster"
			if w_kind == "lightsaber" and not has_force_access():
				GameEvents.toast_message.emit("Only Force-sensitive heroes can wield a lightsaber")
				return stats_dict
			if _custom_weapon_mesh != null:
				_custom_weapon_mesh.queue_free()
				_custom_weapon_mesh = null
			if _custom_weapon_root_3p != null:
				_custom_weapon_root_3p.queue_free()
				_custom_weapon_root_3p = null
			_custom_weapon_name = bp.name
			_custom_weapon_kind = w_kind
			var wmods: PackedStringArray = stats_dict.get("weapon_mods", PackedStringArray())
			_custom_stun_bolts = wmods.has("stun")
			_custom_overcharge = wmods.has("overcharge")
			_set_repeater({})
			_custom_bolt_speed = maxf(38.0, float(stats_dict.get("bolt_speed", 46.0)))
			_custom_ads_fov = 38.0 if float(stats_dict.get("crit_bonus", 0.0)) >= 0.16 else 64.0
			var att_w := skel.get_node_or_null("WeaponSocketAttachment") as BoneAttachment3D
			if att_w != null:
				_custom_weapon_mesh = MeshInstance3D.new()
				_custom_weapon_mesh.name = "CustomWeapon3P"
				_custom_weapon_mesh.mesh = mesh
				_custom_weapon_mesh.layers = 1 << 2
				# Custom voxel weapons extend along +Y in grid space; align barrel to match WeaponSocket.R (-Z -> +Y after +90 X)
				_custom_weapon_mesh.rotation_degrees = Vector3(180.0, 0.0, 0.0) if w_kind == "blaster" else Vector3.ZERO
				att_w.add_child(_custom_weapon_mesh)
			if fp_rig != null:
				fp_rig.set_custom_weapon_mesh(mesh, w_kind)
			_custom_dps_mult = clampf(maxf(20.0, float(stats_dict["dps"])) / 34.0, 0.7, 3.6)
			_custom_fire_rate_mult = clampf(float(stats_dict["fire_rate"]), 0.6, 2.5)
			_custom_crit_bonus = float(stats_dict["crit_bonus"])
			if w_kind == "blaster":
				switch_weapon(WeaponMode.BLASTER)
			else:
				switch_weapon(WeaponMode.LIGHTSABER)
			_sync_weapon_visibility()
			_emit_ui_state(true)
			GameEvents.toast_message.emit("Equipped weapon '%s' (%.0f DPS · %.0f m/s)" % [bp.name, float(stats_dict["dps"]), _custom_bolt_speed])
		"grenade":
			equipped_grenade = {
				"name": bp.name,
				"kind": str(stats_dict.get("grenade_kind", "thermal")),
				"damage": float(stats_dict.get("blast_damage", 72.0)),
				"radius": float(stats_dict.get("blast_radius", 8.5)),
				"fuse": 1.8,
				"impact_fuse": bool(stats_dict.get("impact_fuse", false)),
			}
			grenade_count = max_grenades
			_emit_ui_state(true)
			GameEvents.toast_message.emit("Equipped grenade '%s' x%d [Press 6]" % [bp.name, grenade_count])
		"droid":
			stats.has_companion_droid = true
			stats.companion_droid_bp = bp_dict.duplicate(true)
			commit_hero_progress()
			GameEvents.toast_message.emit("Activated companion droid '%s'!" % bp.name)
		_:
			GameEvents.toast_message.emit("Fabricated '%s' saved to blueprint locker" % bp.name)

	if track_in_inventory:
		commit_hero_progress()
	return stats_dict


func stats_solved_gadgets(solved: Dictionary) -> PackedStringArray:
	return solved["armor_gadgets"]


func trigger_sensor_pulse() -> void:
	if not equipped_gadgets.has("sensor_pulse") or _pulse_cooldown > 0.0:
		return
	_pulse_cooldown = 4.0
	AudioDirector.play_sfx("force_push", -4.0, 0.08, 1.45)
	GameEvents.sensor_pulse_triggered.emit(global_position, 36.0)
	GameEvents.toast_message.emit("Sensor pulse active")
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.28, 0.88, 1.0, 0.75)
	rm.emission_enabled = true
	rm.emission = Color(0.24, 0.84, 1.0)
	rm.emission_energy_multiplier = 3.0
	torus.material = rm
	ring.mesh = torus
	var ring_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	ring_parent.add_child(ring)
	ring.global_position = global_position + Vector3(0, 0.6, 0)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(26.0, 1.0, 26.0), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rm, "albedo_color:a", 0.0, 0.72)
	tw.chain().tween_callback(ring.queue_free)


func trigger_thermal_cloak() -> void:
	if not equipped_gadgets.has("cloak") or _cloak_cooldown > 0.0:
		return
	_cloak_cooldown = 10.0
	_cloak_timer = 4.5
	if model_root != null:
		model_root.visible = false
	GameEvents.toast_message.emit("Thermal cloak engaged")


func _tick_coop_revive(delta: float) -> void:
	if not HolonetNet.is_online_coop():
		if _last_revive_visible:
			_last_revive_visible = false
			GameEvents.revive_prompt_changed.emit(false, "", 0.0)
		return
	var found_peer: int = -1
	var found_name: String = ""
	for node in get_tree().get_nodes_in_group("remote_heroes"):
		var rh := node as Node3D
		if rh == null or not bool(rh.get("is_downed")):
			continue
		if rh.global_position.distance_to(global_position) <= 3.6:
			found_peer = int(rh.get("peer_id"))
			found_name = str(rh.get("display_name"))
			break
	if found_peer == -1:
		_revive_target_peer = -1
		_revive_progress = 0.0
		if _last_revive_visible:
			_last_revive_visible = false
			GameEvents.revive_prompt_changed.emit(false, "", 0.0)
		return
	_last_revive_visible = true
	if Input.is_action_pressed("interact") and not can_lean():
		if _revive_target_peer != found_peer:
			_revive_target_peer = found_peer
			_revive_progress = 0.0
		_revive_progress = minf(1.0, _revive_progress + delta / 3.0)
		if _revive_progress >= 1.0:
			HolonetNet.request_revive_peer(found_peer)
			_revive_progress = 0.0
	else:
		_revive_progress = maxf(0.0, _revive_progress - delta * 1.8)
	GameEvents.revive_prompt_changed.emit(true, found_name, _revive_progress)


func _clear_active_weapon_meshes() -> void:
	_custom_weapon_kind = ""
	_set_repeater({})
	if _custom_weapon_mesh != null:
		_custom_weapon_mesh.queue_free()
		_custom_weapon_mesh = null
	if _custom_weapon_root_3p != null:
		_custom_weapon_root_3p.queue_free()
		_custom_weapon_root_3p = null
	if saber_3p != null:
		saber_3p.set_ignited(false, true)
		saber_3p.visible = false
	if blaster_3p != null:
		blaster_3p.visible = false
	if fp_rig != null:
		fp_rig.set_saber_ignited(false)
		fp_rig.set_weapon_mode(int(WeaponMode.UNARMED))


func _update_grapple_beam() -> void:
	if not is_grappling:
		return
	var start: Vector3
	if not is_first_person and _grapple_hand_bone != null and is_instance_valid(_grapple_hand_bone):
		start = _grapple_hand_bone.global_position
	elif cam_1p != null:
		start = cam_1p.global_position + cam_1p.global_basis.x * 0.24 - cam_1p.global_basis.y * 0.20 - cam_1p.global_basis.z * 0.36
	else:
		start = global_position + Vector3(0.0, 1.25, 0.0)
	var u: float = clampf(_grapple_launch_t, 0.0, 1.0)
	var claw_pos: Vector3 = start.lerp(_grapple_point, 1.0 - pow(1.0 - u, 3.0))
	if _grapple_claw != null:
		_grapple_claw.visible = true
		_grapple_claw.global_position = claw_pos
		if claw_pos.distance_squared_to(start) > 0.01:
			var fdir: Vector3 = (claw_pos - start).normalized()
			if absf(fdir.dot(Vector3.UP)) < 0.99:
				_grapple_claw.look_at(claw_pos + fdir, Vector3.UP)
	if _grapple_cable_mesh != null and _grapple_cable_mi != null:
		_grapple_cable_mi.visible = true
		_grapple_cable_mesh.clear_surfaces()
		var segs: int = 10
		var span: Vector3 = claw_pos - start
		var right_v: Vector3 = span.cross(Vector3.UP)
		if right_v.length_squared() < 0.001:
			right_v = Vector3.RIGHT
		else:
			right_v = right_v.normalized()
		var whip_amp: float = (1.0 - u) * 0.28
		var prev_p: Vector3 = start
		_grapple_cable_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(1, segs + 1):
			var t: float = float(i) / float(segs)
			var pt: Vector3 = start.lerp(claw_pos, t) + right_v * (sin(t * PI * 2.0) * whip_amp) + Vector3.DOWN * ((1.0 - u) * 0.16 * sin(t * PI))
			var th: Vector3 = right_v * 0.016
			_grapple_cable_mesh.surface_add_vertex(prev_p - th)
			_grapple_cable_mesh.surface_add_vertex(prev_p + th)
			_grapple_cable_mesh.surface_add_vertex(pt + th)
			_grapple_cable_mesh.surface_add_vertex(prev_p - th)
			_grapple_cable_mesh.surface_add_vertex(pt + th)
			_grapple_cable_mesh.surface_add_vertex(pt - th)
			prev_p = pt
		_grapple_cable_mesh.surface_end()
		if grapple_beam != null:
			grapple_beam.visible = false
	elif grapple_beam != null:
		grapple_beam.visible = true
		var mid: Vector3 = (start + claw_pos) * 0.5
		var dist: float = start.distance_to(claw_pos)
		grapple_beam.global_position = mid
		grapple_beam.scale = Vector3(1.0, maxf(0.1, dist), 1.0)
		var dir: Vector3 = (claw_pos - start).normalized()
		if absf(dir.dot(Vector3.UP)) < 0.99:
			grapple_beam.look_at(claw_pos, Vector3.UP)
			grapple_beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)


func _update_locomotion_anim(h_speed: float, sprinting: bool) -> void:
	if animator == null:
		return
	var target: StringName = &"idle_unarmed"
	if climb_state == ClimbState.LEDGE_MANTLE or is_mantling:
		target = &"ledge_mantle"
	elif climb_state == ClimbState.LEDGE_HANG:
		target = &"ledge_hang"
	elif climb_state == ClimbState.FREE_CLIMB:
		target = _climb_anim_state
	elif not is_on_floor():
		target = &"jetpack_hover" if is_jetpacking else &"fall"
	elif is_crouching:
		target = &"crouch_walk" if h_speed > 0.6 else &"crouch_idle"
	elif weapon_mode == WeaponMode.LIGHTSABER and has_force_access() and saber_3p != null and saber_3p.ignited:
		if is_blocking:
			target = &"saber_block_idle"
		elif h_speed > 1.2:
			target = &"saber_run_hold"
		else:
			target = &"saber_idle_hold"
	elif weapon_mode == WeaponMode.BLASTER or (weapon_mode != WeaponMode.UNARMED and not has_force_access()):
		target = &"run_unarmed" if h_speed > 1.4 else &"blaster_idle_aim"
	else:
		if sprinting and h_speed > 5.0:
			target = &"sprint"
		elif h_speed > 1.2:
			target = &"run_unarmed"
		else:
			target = &"idle_unarmed"
	animator.update_locomotion(target)


func _process(delta: float) -> void:
	_tick_lean(delta)
	_tick_repeater(delta)
	# Whoever fights leaves the flames alone
	fire.calm = 1.0 if _attack_timer > 0.0 or is_blocking or is_climbing or is_mantling or is_downed else (0.5 if weapon_mode == WeaponMode.BLASTER else 0.0)
	fire.screen = is_first_person and not _mounted_vehicle
	if _mounted_vehicle:
		if _blaster_cooldown > 0.0:
			_blaster_cooldown -= delta
		if _grenade_cd > 0.0:
			_grenade_cd = maxf(0.0, _grenade_cd - delta)
		if _attack_timer > 0.0:
			_attack_timer = maxf(0.0, _attack_timer - delta)
			if _attack_timer <= _attack_active_end and saber_3p != null:
				saber_3p.end_swing()
		if weapon_mode == WeaponMode.BLASTER and not studio_open and not is_downed and not get_tree().paused:
			if Input.is_action_pressed("attack_primary") and GameSettings.mouse_captured() and _blaster_cooldown <= 0.0:
				fire_blaster()
	var h_speed: float = Vector2(velocity.x, velocity.z).length()
	if fp_rig != null:
		fp_rig.update_motion(delta, h_speed, is_on_floor())
		if cam_1p != null:
			var kick: Vector2 = fp_rig.get_camera_kick()
			var bob_pos: Vector3 = fp_rig.get_camera_bob_offset()
			var bob_roll: float = fp_rig.get_camera_bob_roll()
			cam_1p.position = bob_pos + Vector3(_lean * LEAN_OFFSET, -0.05 * absf(_lean), 0.0)
			cam_1p.rotation = Vector3(kick.x, 0.0, kick.y + bob_roll - _lean * deg_to_rad(LEAN_ROLL))
	if spring_arm != null:
		# Leaning left also swaps the shoulder the camera looks over
		spring_arm.position.x = 0.56 + _lean * (LEAN_OFFSET if _lean > 0.0 else 1.12)

	# Dynamic FOV kick on sprint / slide / jetpack / grapple (driven by GameSettings.fov_deg!)
	var base_fov_1p: float = GameSettings.fov_deg if GameSettings != null else 76.0
	var base_fov_3p: float = clampf(base_fov_1p - 8.0, 56.0, 97.0)
	var target_fov_3p: float = base_fov_3p + (10.0 if is_sliding else (7.0 if (h_speed > 7.5 or is_jetpacking or is_grappling) else 0.0))
	var target_fov_1p: float = base_fov_1p + (11.0 if is_sliding else (8.0 if (h_speed > 7.5 or is_jetpacking or is_grappling) else 0.0))
	var want_scope: bool = is_scoping()
	if want_scope:
		target_fov_3p = _sniper_zoom_fov
		target_fov_1p = _sniper_zoom_fov
	elif is_blocking and weapon_mode == WeaponMode.BLASTER:
		target_fov_3p = minf(base_fov_3p - 14.0, _custom_ads_fov + 4.0)
		target_fov_1p = minf(base_fov_1p - 18.0, _custom_ads_fov)
	var t_fov: float = 1.0 - exp(-(14.0 if want_scope else 8.0) * delta)
	if cam_3p != null:
		cam_3p.fov = lerpf(cam_3p.fov, target_fov_3p, t_fov)
	if cam_1p != null:
		cam_1p.fov = lerpf(cam_1p.fov, target_fov_1p, t_fov)
	if want_scope != _is_scoped_sniper:
		_is_scoped_sniper = want_scope
		if fp_rig != null:
			fp_rig.visible = is_first_person and not _is_scoped_sniper and not _mounted_vehicle
		if model_root != null and not is_first_person:
			model_root.visible = not _is_scoped_sniper
		if not _is_scoped_sniper:
			GameEvents.sniper_scope_changed.emit(false, 1.0, -1.0)
	if _is_scoped_sniper:
		var act_cam: Camera3D = get_viewport().get_camera_3d() if _mounted_vehicle else get_active_camera()
		var z_fov: float = act_cam.fov if act_cam != null else _sniper_zoom_fov
		var zoom_x: float = 76.0 / maxf(8.0, z_fov)
		var rng_m: float = get_eye_position().distance_to(get_aim_point(260.0))
		GameEvents.sniper_scope_changed.emit(true, zoom_x, rng_m)

	_slide_roll_rad = lerpf(_slide_roll_rad, deg_to_rad(6.5) if is_sliding else 0.0, 1.0 - exp(-12.0 * delta))
	if head_pivot != null:
		head_pivot.rotation.x = _pitch
		head_pivot.rotation.z = _slide_roll_rad

	# Trauma camera shake (real-time decay so shake stays fluid during hit-stop; respects accessibility toggle!)
	var shake_on: bool = (GameSettings == null or GameSettings.camera_shake_enabled)
	if _trauma > 0.0 and shake_on:
		var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
		_trauma = maxf(0.0, _trauma - 1.8 * real_dt)
		_shake_time += real_dt * 34.0
		var shake: float = _trauma * _trauma
		var offset := Vector3(
			sin(_shake_time * 1.7) * 0.14 * shake,
			sin(_shake_time * 2.3) * 0.11 * shake,
			0.0
		)
		if cam_3p != null:
			cam_3p.h_offset = offset.x
			cam_3p.v_offset = offset.y
		if cam_1p != null:
			cam_1p.h_offset = offset.x * 0.5
			cam_1p.v_offset = offset.y * 0.5
	else:
		if not shake_on:
			_trauma = 0.0
		if cam_3p != null:
			cam_3p.h_offset = 0.0
			cam_3p.v_offset = 0.0
		if cam_1p != null:
			cam_1p.h_offset = 0.0
			cam_1p.v_offset = 0.0

	_emit_ui_state()


func _emit_ui_state(force: bool = false) -> void:
	if health != null:
		var hp: float = health.hp
		var mhp: float = health.max_hp
		if force or absf(hp - _last_ui_hp) > 0.05 or absf(mhp - _last_ui_max_hp) > 0.05 or absf(stamina - _last_ui_stam) > 0.05 or absf(max_stamina - _last_ui_max_stam) > 0.05 or absf(jetpack_fuel - _last_ui_fuel) > 0.05 or absf(max_jetpack_fuel - _last_ui_max_fuel) > 0.05:
			_last_ui_hp = hp
			_last_ui_max_hp = mhp
			_last_ui_stam = stamina
			_last_ui_max_stam = max_stamina
			_last_ui_fuel = jetpack_fuel
			_last_ui_max_fuel = max_jetpack_fuel
			GameEvents.player_vitals_changed.emit(hp, mhp, stamina, max_stamina, jetpack_fuel, max_jetpack_fuel)
	var wname: String = "UNARMED"
	if weapon_mode == WeaponMode.LIGHTSABER and has_force_access():
		wname = _custom_weapon_name if (_custom_weapon_name != "" and _custom_weapon_kind == "lightsaber") else "LIGHTSABER"
	elif weapon_mode == WeaponMode.GRENADE:
		wname = "GRENADE:%s" % str(equipped_grenade.get("name", "Thermal Detonator"))
	elif weapon_mode == WeaponMode.BLASTER:
		var base_bn: String = _custom_weapon_name if (_custom_weapon_name != "" and _custom_weapon_kind == "blaster") else "DL-44 BLASTER"
		var has_w2: bool = stats != null and not (stats.equipped_gear.get("weapon_2", {}) as Dictionary).is_empty()
		wname = ("%s [#%d]" % [base_bn, active_blaster_slot + 1]) if has_w2 else base_bn
	var ignited: bool = weapon_mode == WeaponMode.LIGHTSABER and has_force_access() and saber_3p != null and saber_3p.ignited
	var perfect: bool = _deflect_window_timer > 0.0
	var gname: String = str(equipped_grenade.get("name", "Thermal"))
	if force or wname != _last_ui_wname or ignited != _last_ui_ignited or is_blocking != _last_ui_blocking or perfect != _last_ui_perfect or grenade_count != _last_ui_grenade_count or gname != _last_ui_grenade_name:
		_last_ui_wname = wname
		_last_ui_ignited = ignited
		_last_ui_blocking = is_blocking
		_last_ui_perfect = perfect
		_last_ui_grenade_count = grenade_count
		_last_ui_grenade_name = gname
		GameEvents.player_weapon_changed.emit(wname, ignited, is_blocking, perfect)


func try_slide(dir_override: Vector3 = Vector3.ZERO) -> bool:
	if is_sliding or is_rolling or is_downed or is_mantling or is_climbing:
		return false
	var fspec: Dictionary = ForceTraining.get_mastery_profile(stats)
	var is_force_dash: bool = bool(fspec["force_dash"])
	var stam_cost: float = 15.0 if is_force_dash else SLIDE_STAMINA
	if _slide_cooldown > 0.0 or stamina < stam_cost:
		return false
	var dir: Vector3 = dir_override
	if dir.length_squared() < 0.01:
		dir = Vector3(velocity.x, 0.0, velocity.z)
	if dir.length_squared() < 0.01:
		dir = -global_basis.z
	dir.y = 0.0
	_slide_dir = dir.normalized()
	var chain_mult: float = 0.80 if _slide_chain_timer > 0.0 else 1.0
	var dash_mult: float = 1.28 if is_force_dash else 1.0
	var burst_spd: float = SLIDE_SPEED * _move_speed_mult * chain_mult * dash_mult
	velocity.x = _slide_dir.x * burst_spd
	velocity.z = _slide_dir.z * burst_spd
	is_sliding = true
	is_crouching = true
	_slide_timer = SLIDE_DURATION
	_slide_strike_timer = 0.42
	if health != null:
		health.invulnerable = true
		health.damage_mult = 0.65
		if is_inside_tree():
			get_tree().create_timer(0.26).timeout.connect(func() -> void:
				if is_instance_valid(self) and health != null:
					health.invulnerable = false)
	spend_stamina(stam_cost)
	AudioDirector.play_sfx("force_double_jump" if is_force_dash else "jump_whoosh", -2.5, 0.06, 1.22 if is_force_dash else 0.78)
	add_trauma(0.14)
	return true


func _end_slide() -> void:
	is_sliding = false
	_slide_cooldown = SLIDE_COOLDOWN
	_slide_chain_timer = 1.85
	if health != null:
		health.invulnerable = false
		health.damage_mult = 1.0


func _try_stair_step_up(delta: float) -> void:
	if not is_on_floor() or is_rolling or is_mantling or is_plunging or is_climbing or climb_state != ClimbState.NONE:
		return
	var h_vel := Vector3(velocity.x, 0.0, velocity.z)
	if h_vel.length_squared() < 0.05:
		return
	var motion: Vector3 = h_vel * maxf(delta, 0.016)
	var col_ahead := KinematicCollision3D.new()
	if not test_move(global_transform, motion, col_ahead):
		return
	# Step over curbs, risers, ship boarding ramps, and low steps cleanly
	if absf(col_ahead.get_normal().y) >= 0.78:
		return
	var fwd_dir: Vector3 = h_vel.normalized()
	var fwd_extra: Vector3 = fwd_dir * maxf(motion.length() + 0.18, 0.28)
	var probe_heights: Array[float] = [0.20, 0.38, max_step_height]
	for sh in probe_heights:
		if sh > max_step_height + 0.001:
			continue
		var step_up_xf: Transform3D = global_transform
		if test_move(step_up_xf, Vector3(0.0, sh, 0.0)):
			continue
		step_up_xf.origin.y += sh
		if test_move(step_up_xf, fwd_extra):
			continue
		step_up_xf.origin += fwd_extra
		var col_down := KinematicCollision3D.new()
		if not test_move(step_up_xf, Vector3(0.0, -(sh + 0.12), 0.0), col_down):
			continue
		if col_down.get_normal().y < 0.55:
			continue
		var rise: float = sh + col_down.get_travel().y
		if rise > 0.025 and rise <= max_step_height + 0.02:
			global_position.y += rise
			_step_cam_offset = clampf(_step_cam_offset - rise, -max_step_height, 0.0)
			return


func _update_body_height_and_cam(delta: float) -> void:
	var target_t: float = 1.0 if is_sliding else (0.70 if is_crouching else 0.0)
	_crouch_height_t = lerpf(_crouch_height_t, target_t, 1.0 - exp(-14.0 * delta))
	_step_cam_offset = lerpf(_step_cam_offset, 0.0, 1.0 - exp(-18.0 * delta))
	if head_pivot != null:
		head_pivot.position.y = lerpf(1.56, 0.84, _crouch_height_t) + _step_cam_offset
	if collision_shape != null and collision_shape.shape is CapsuleShape3D:
		var cap := collision_shape.shape as CapsuleShape3D
		var target_h: float = lerpf(1.78, 1.06, _crouch_height_t)
		cap.height = target_h
		collision_shape.position.y = target_h * 0.5


func _has_ceiling_above() -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.9, 0.0), global_position + Vector3(0.0, 1.86, 0.0))
	q.collision_mask = 1 << 0
	q.exclude = [get_rid()]
	return not space.intersect_ray(q).is_empty()


func _holster_for_climb() -> void:
	if _climb_weapon_holstered:
		return
	_climb_weapon_holstered = true
	_climb_saved_weapon = weapon_mode
	_climb_saved_ignited = saber_3p != null and saber_3p.ignited
	is_blocking = false
	if saber_3p != null:
		saber_3p.set_ignited(false, true)
	if fp_rig != null:
		fp_rig.set_saber_ignited(false)
		fp_rig.visible = false
	_sync_weapon_visibility()


func _unholster_after_climb() -> void:
	if not _climb_weapon_holstered:
		return
	_climb_weapon_holstered = false
	if _climb_saved_weapon == WeaponMode.LIGHTSABER and has_force_access():
		if saber_3p != null and _climb_saved_ignited:
			saber_3p.set_ignited(true, true)
		if fp_rig != null:
			fp_rig.set_saber_ignited(_climb_saved_ignited)
	if fp_rig != null:
		fp_rig.visible = is_first_person
	_sync_weapon_visibility()


func _is_climbable(normal: Vector3) -> bool:
	return normal.y < CLIMB_MAX_SLOPE_Y and normal.y > CLIMB_MAX_OVERHANG_Y


# Chest first, then waist, head and both shoulders, so one hole or bump in a rock doesn't lose the wall.
func _probe_climb_wall(dist: float = 0.92, y_offset: float = 1.15) -> Dictionary:
	if not is_inside_tree():
		return {}
	var fwd: Vector3 = -global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return {}
	return _probe_climb_surface(fwd.normalized(), dist, y_offset)


func _probe_climb_surface(fwd: Vector3, dist: float, y_offset: float) -> Dictionary:
	var side: Vector3 = fwd.cross(Vector3.UP)
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3.ZERO, Vector3.DOWN * 0.45, Vector3.UP * 0.45, side * 0.28, side * -0.28]:
		var origin: Vector3 = global_position + Vector3(0.0, y_offset, 0.0) + off
		# A slope leans away from the chest, so the upper rays reach further
		var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * (dist + maxf(0.0, off.y)))
		q.collision_mask = 1 << 0
		q.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and _is_climbable(hit["normal"]):
			return hit
	return {}


func _probe_ledge_above(wall_hit: Dictionary) -> Dictionary:
	if wall_hit.is_empty() or not is_inside_tree():
		return {}
	var wn: Vector3 = wall_hit["normal"]
	wn.y = 0.0
	if wn.length_squared() < 0.001:
		return {}
	wn = wn.normalized()
	var hit_p: Vector3 = wall_hit["position"]
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = [get_rid()]
	# Verify overhead wall face ends above chest/head
	var q_clear := PhysicsRayQueryParameters3D.create(
		Vector3(global_position.x, global_position.y + 2.48, global_position.z),
		Vector3(global_position.x, global_position.y + 2.48, global_position.z) - wn * 1.05
	)
	q_clear.collision_mask = 1 << 0
	q_clear.exclude = excl
	if not space.intersect_ray(q_clear).is_empty():
		return {}
	# Downward ray finds top surface of the ledge (retry slightly higher/deeper for eaves & trim!)
	var top_hit: Dictionary = {}
	for attempt in [[0.44, 1.55], [0.68, 1.90]]:
		var down_orig: Vector3 = (hit_p - wn * float(attempt[0])) + Vector3(0.0, float(attempt[1]), 0.0)
		var q_down := PhysicsRayQueryParameters3D.create(down_orig, down_orig + Vector3(0.0, -2.15, 0.0))
		q_down.collision_mask = 1 << 0
		q_down.exclude = excl
		var cand: Dictionary = space.intersect_ray(q_down)
		if not cand.is_empty() and (cand["normal"] as Vector3).y >= 0.68:
			top_hit = cand
			break
	if top_hit.is_empty():
		return {}
	var ledge_top: Vector3 = top_hit["position"]
	# Verify standing headroom on the ledge
	var q_room := PhysicsRayQueryParameters3D.create(ledge_top + Vector3(0.0, 0.16, 0.0), ledge_top + Vector3(0.0, 1.88, 0.0))
	q_room.collision_mask = 1 << 0
	q_room.exclude = excl
	if not space.intersect_ray(q_room).is_empty():
		return {}
	return {"position": ledge_top, "normal": top_hit["normal"], "wall_normal": wn}


func _has_wall_ahead(dist: float = 0.78) -> bool:
	return not _probe_climb_wall(dist, 1.15).is_empty()


func try_enter_climb() -> bool:
	if is_downed or is_mantling or _climb_regrab_cd > 0.0 or stamina < 6.0:
		return false
	var wall_hit: Dictionary = _probe_climb_wall(0.95, 1.15)
	if wall_hit.is_empty():
		return false
	_climb_wall_normal = Vector3((wall_hit["normal"] as Vector3).x, 0.0, (wall_hit["normal"] as Vector3).z).normalized()
	_climb_wall_pos = wall_hit["position"]
	_climb_lost_t = 0.0
	_holster_for_climb()
	is_climbing = true
	is_jetpacking = false
	velocity = Vector3.ZERO
	# If lip is immediately overhead, drop cleanly into LEDGE_HANG first!
	var ledge: Dictionary = _probe_ledge_above(wall_hit)
	if not ledge.is_empty():
		_climb_ledge_top = ledge["position"]
		climb_state = ClimbState.LEDGE_HANG
		_climb_anim_state = &"ledge_hang"
	else:
		climb_state = ClimbState.FREE_CLIMB
		_climb_anim_state = &"climb_wall_idle"
	AudioDirector.play_sfx("footstep_sand", -4.0, 0.08, 0.85)
	return true


func _snap_to_climb_wall() -> void:
	var target_xz: Vector3 = _climb_wall_pos + _climb_wall_normal * CLIMB_WALL_OFFSET
	global_position.x = target_xz.x
	global_position.z = target_xz.z


func _exit_climb(kick_away: bool = false) -> void:
	climb_state = ClimbState.NONE
	is_climbing = false
	is_mantling = false
	_climb_regrab_cd = 0.28
	_yaw = rotation.y
	_unholster_after_climb()
	if kick_away:
		velocity = _climb_wall_normal * 4.8 + Vector3(0.0, 6.8, 0.0)
		double_jump_available = true
		AudioDirector.play_sfx("jump_whoosh", -2.5, 0.05, 1.08)
		if animator != null:
			animator.play_fullbody_override(&"jump_start", 0.25)


# Floating mode slides along steep and overhanging rock without treating any of it as floor
func _climb_move(v: Vector3) -> void:
	velocity = v
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	move_and_slide()
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED


func _let_go_with_jump(leap: bool) -> void:
	_exit_climb(leap)
	_climb_jump_released = false
	if not leap:
		velocity = _climb_wall_normal * 2.0


func _tick_free_climb(delta: float) -> void:
	if is_downed or stamina <= 1.0:
		_exit_climb(false)
		return
	# Release climb if player turns the camera away from the wall (past ~105 deg)
	var look_fwd: Vector3 = Vector3(-sin(_yaw), 0.0, -cos(_yaw)).normalized()
	if look_fwd.dot(-_climb_wall_normal) < -0.25:
		_exit_climb(false)
		return
	var iv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Input.is_action_just_pressed("crouch"):
		_exit_climb(false)
		return
	if _jump_just_pressed():
		_let_go_with_jump(iv.y > 0.2)
		return

	# Turn towards the surface, which may bend while climbing
	var face_yaw: float = atan2(_climb_wall_normal.x, _climb_wall_normal.z)
	var turn: float = wrapf(face_yaw - rotation.y, -PI, PI) * (1.0 - exp(-6.0 * delta))
	rotation.y += turn
	_yaw += turn

	# Wall-plane axes: right along wall surface, up vertical
	var right_axis: Vector3 = Vector3.UP.cross(_climb_wall_normal).normalized()
	var move_v: Vector3 = Vector3.UP * (-iv.y * CLIMB_UP_SPEED) + right_axis * (iv.x * CLIMB_SHIMMY_SPEED)
	var moving: bool = move_v.length_squared() > 0.04
	if moving:
		spend_stamina(18.0 * delta)
	else:
		spend_stamina(4.0 * delta)

	# Keep facing and snapped to wall plane
	var space := get_world_3d().direct_space_state
	# Smooth overhang / protruding architectural trim clearance when climbing upward!
	if iv.y < -0.15:
		var q_head := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0.0, 1.55, 0.0),
			global_position + Vector3(0.0, 2.08, 0.0)
		)
		q_head.collision_mask = 1 << 0
		q_head.exclude = [get_rid()]
		if not space.intersect_ray(q_head).is_empty():
			for step_out in [0.28, 0.52, 0.78]:
				var side_orig: Vector3 = global_position + _climb_wall_normal * float(step_out) + Vector3(0.0, 1.72, 0.0)
				var q_up_clear := PhysicsRayQueryParameters3D.create(side_orig, side_orig + Vector3(0.0, 0.45, 0.0))
				q_up_clear.collision_mask = 1 << 0
				q_up_clear.exclude = [get_rid()]
				if not space.intersect_ray(q_up_clear).is_empty():
					continue
				var upper_orig: Vector3 = global_position + _climb_wall_normal * float(step_out) + Vector3(0.0, 1.90, 0.0)
				var q_upper := PhysicsRayQueryParameters3D.create(upper_orig, upper_orig - _climb_wall_normal * (1.28 + float(step_out)))
				q_upper.collision_mask = 1 << 0
				q_upper.exclude = [get_rid()]
				var upper_hit: Dictionary = space.intersect_ray(q_upper)
				if not upper_hit.is_empty():
					var un: Vector3 = upper_hit["normal"]
					if _is_climbable(un):
						_climb_wall_normal = Vector3(un.x, 0.0, un.z).normalized()
						_climb_wall_pos = upper_hit["position"]
						global_position = global_position.lerp(global_position + _climb_wall_normal * float(step_out) + Vector3(0.0, 0.34, 0.0), clampf(delta * 10.0, 0.25, 1.0))
						_snap_to_climb_wall()
						_climb_anim_state = &"climb_wall_up"
						return
				else:
					var lip_probe := _probe_ledge_above({"position": _climb_wall_pos - _climb_wall_normal * 0.12 + Vector3(0.0, 0.45, 0.0), "normal": _climb_wall_normal})
					if not lip_probe.is_empty():
						_begin_ledge_mantle(lip_probe["position"])
						return
	var wall_hit: Dictionary = _probe_climb_surface(-_climb_wall_normal, 1.18, 1.15)
	if wall_hit.is_empty():
		# Check if climbing past the top lip -> hang/mantle!
		var lip_check := _probe_climb_wall(1.1, 0.55)
		if not lip_check.is_empty():
			var ledge := _probe_ledge_above(lip_check)
			if not ledge.is_empty():
				_climb_ledge_top = ledge["position"]
				climb_state = ClimbState.LEDGE_HANG
				_climb_anim_state = &"ledge_hang"
				return
		# Over a rounded top: walk on. Across a gap or hollow: keep going for a moment before falling.
		_climb_lost_t += delta
		if _climb_lost_t > 0.35 or _ground_clearance() < 0.25:
			_exit_climb(false)
			velocity = -_climb_wall_normal * WALK_SPEED * float(iv.y < -0.15)
			return
		_climb_move(move_v - _climb_wall_normal * 2.5)
		return
	_climb_lost_t = 0.0
	var wn: Vector3 = wall_hit["normal"]
	var flat_n := Vector3(wn.x, 0.0, wn.z).normalized()
	# Smoothed, so single rough faces don't throw the hero around
	_climb_wall_normal = _climb_wall_normal.lerp(flat_n, 1.0 - exp(-12.0 * delta)).normalized()
	_climb_wall_pos = wall_hit["position"]
	if iv.y < -0.2:
		var ledge_up := _probe_ledge_above(wall_hit)
		if not ledge_up.is_empty():
			var top_y: float = (ledge_up["position"] as Vector3).y
			if top_y - global_position.y <= 1.75:
				_climb_ledge_top = ledge_up["position"]
				climb_state = ClimbState.LEDGE_HANG
				_climb_anim_state = &"ledge_hang"
				if Input.is_action_pressed("move_forward"):
					_begin_ledge_mantle(_climb_ledge_top)
				return
	# Move along the surface itself, and let the collision slide the body over bumps instead of placing it
	var up_axis: Vector3 = (Vector3.UP - wn * wn.y).normalized()
	var side_v: Vector3 = right_axis * (iv.x * CLIMB_SHIMMY_SPEED)
	var gap: float = (global_position - _climb_wall_pos).dot(_climb_wall_normal) - CLIMB_WALL_OFFSET
	var pull: Vector3 = -_climb_wall_normal * clampf(gap * 10.0, -3.0, 3.0)
	_climb_move(up_axis * (-iv.y * CLIMB_UP_SPEED) + side_v + pull)
	if iv.y > 0.25:
		for i in get_slide_collision_count():
			if get_slide_collision(i).get_normal().y > CLIMB_MAX_SLOPE_Y:
				_exit_climb(false)
				return
	if absf(iv.x) > absf(iv.y) and absf(iv.x) > 0.15:
		_climb_anim_state = &"climb_shimmy_right" if iv.x > 0.0 else &"climb_shimmy_left"
	elif absf(iv.y) > 0.15:
		_climb_anim_state = &"climb_wall_up"
	else:
		_climb_anim_state = &"climb_wall_idle"


func _tick_ledge_hang(delta: float) -> void:
	if is_downed or stamina <= 1.0:
		_exit_climb(false)
		return
	velocity = Vector3.ZERO
	spend_stamina(3.5 * delta)
	# Hang pose puts hands at ledge top
	global_position.y = lerpf(global_position.y, _climb_ledge_top.y - 1.56, 1.0 - exp(-16.0 * delta))
	_snap_to_climb_wall()
	_climb_anim_state = &"ledge_hang"
	var iv: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _jump_just_pressed():
		_let_go_with_jump(iv.y > 0.2)
		return
	if Input.is_action_just_pressed("crouch") or iv.y > 0.55:
		_exit_climb(false)
		return
	if iv.y < -0.35:
		_begin_ledge_mantle(_climb_ledge_top)
		return
	if absf(iv.x) > 0.25:
		var right_axis: Vector3 = Vector3.UP.cross(_climb_wall_normal).normalized()
		var shim_step: Vector3 = right_axis * (iv.x * CLIMB_SHIMMY_SPEED * 0.72 * delta)
		var q_check := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0.0, 1.15, 0.0) + shim_step,
			global_position + Vector3(0.0, 1.15, 0.0) + shim_step - _climb_wall_normal * 1.15
		)
		q_check.collision_mask = 1 << 0
		q_check.exclude = [get_rid()]
		var wh: Dictionary = get_world_3d().direct_space_state.intersect_ray(q_check)
		if not wh.is_empty() and not _probe_ledge_above(wh).is_empty():
			_climb_wall_pos = wh["position"]
			_climb_anim_state = &"climb_shimmy_right" if iv.x > 0.0 else &"climb_shimmy_left"


func _begin_ledge_mantle(ledge_top: Vector3) -> void:
	_holster_for_climb()
	is_climbing = false
	is_mantling = true
	is_jetpacking = false
	climb_state = ClimbState.LEDGE_MANTLE
	_mantle_start = global_position
	_mantle_mid = Vector3(global_position.x, ledge_top.y + 0.14, global_position.z)
	_mantle_end = ledge_top + Vector3(0.0, 0.06, 0.0)
	_mantle_t = 0.0
	_mantle_dur = 0.44
	velocity = Vector3.ZERO
	_climb_anim_state = &"ledge_mantle"
	if animator != null:
		animator.play_fullbody_override(&"ledge_mantle", _mantle_dur)
	AudioDirector.play_sfx("jump_whoosh", -3.0, 0.05, 0.90)


func _tick_ledge_mantle(delta: float) -> void:
	_mantle_t = minf(1.0, _mantle_t + delta / _mantle_dur)
	# 2-phase cubic-eased climb-over curve: vertical pull-up -> forward vault onto ledge
	if _mantle_t < 0.56:
		var u: float = _mantle_t / 0.56
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		global_position = _mantle_start.lerp(_mantle_mid, e)
		_step_cam_offset = lerpf(_step_cam_offset, -0.14, 1.0 - exp(-10.0 * delta))
	else:
		var u: float = (_mantle_t - 0.56) / 0.44
		var e: float = smoothstep(0.0, 1.0, u)
		global_position = _mantle_mid.lerp(_mantle_end, e)
		_step_cam_offset = lerpf(_step_cam_offset, 0.0, 1.0 - exp(-12.0 * delta))
	velocity = Vector3.ZERO
	if _mantle_t >= 1.0:
		is_mantling = false
		is_climbing = false
		climb_state = ClimbState.NONE
		double_jump_available = true
		_yaw = rotation.y
		_unholster_after_climb()


func get_tk_capacity_kg() -> float:
	return float(ForceTraining.get_mastery_profile(stats)["tk_capacity_kg"])


func _ensure_tk_fx() -> void:
	if _tk_beam == null:
		_tk_beam = MeshInstance3D.new()
		_tk_beam.name = "ForceTKBeam"
		_tk_beam.top_level = true
		_tk_beam.visible = false
		_tk_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bm := CylinderMesh.new()
		bm.top_radius = 0.035
		bm.bottom_radius = 0.022
		bm.height = 1.0
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(0.32, 0.86, 1.0, 0.58)
		bmat.emission_enabled = true
		bmat.emission = Color(0.28, 0.82, 1.0)
		bmat.emission_energy_multiplier = 3.2
		bm.material = bmat
		_tk_beam.mesh = bm
		add_child(_tk_beam)
	if _tk_ring == null:
		_tk_ring = MeshInstance3D.new()
		_tk_ring.name = "ForceTKRing"
		_tk_ring.top_level = true
		_tk_ring.visible = false
		_tk_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tm := TorusMesh.new()
		tm.inner_radius = 0.55
		tm.outer_radius = 0.63
		var tmat := StandardMaterial3D.new()
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.albedo_color = Color(0.88, 0.68, 0.28, 0.72)
		tmat.emission_enabled = true
		tmat.emission = Color(0.88, 0.61, 0.24)
		tmat.emission_energy_multiplier = 2.8
		tm.material = tmat
		_tk_ring.mesh = tm
		add_child(_tk_ring)


func _resolve_tk_candidate(node: Node) -> Dictionary:
	var walk: Node = node
	for _d in 5:
		if walk == null:
			break
		if walk == self:
			return {}
		if walk.is_in_group("targetable_ships") and walk is Node3D:
			var sm: float = float(walk.call("get_tk_mass_kg")) if walk.has_method("get_tk_mass_kg") else 8500.0
			return {"target": walk as Node3D, "mass": sm, "is_ship": true, "is_vehicle": false}
		if walk.is_in_group("force_telekinesis_vehicles") and walk is Node3D:
			var vm: float = float(walk.call("get_tk_mass_kg")) if walk.has_method("get_tk_mass_kg") else 620.0
			return {"target": walk as Node3D, "mass": vm, "is_ship": false, "is_vehicle": true}
		if walk.is_in_group("force_telekinesis_structures") and walk is Node3D:
			var stm: float = float(walk.get_meta("tk_mass_kg", 1800.0))
			return {"target": walk as Node3D, "mass": stm, "is_ship": false, "is_vehicle": false}
		if walk.is_in_group("force_telekinesis_props") and walk is Node3D:
			var pm: float = float((walk as RigidBody3D).mass) if walk is RigidBody3D else 28.0
			return {"target": walk as Node3D, "mass": maxf(4.0, pm), "is_ship": false, "is_vehicle": false}
		if walk.is_in_group("world_pickups") and walk is Node3D:
			return {"target": walk as Node3D, "mass": 8.0, "is_ship": false, "is_vehicle": false}
		if walk.is_in_group("force_pushable") and walk is Node3D:
			return {"target": walk as Node3D, "mass": 95.0, "is_ship": false, "is_vehicle": false}
		walk = walk.get_parent()
	return {}


func try_begin_telekinesis(target_override: Node3D = null) -> Dictionary:
	if not has_force_access():
		return {"ok": false, "reason": "no_force"}
	if stamina < 8.0:
		return {"ok": false, "reason": "low_stamina"}

	var picked: Dictionary = {}
	if target_override != null:
		picked = _resolve_tk_candidate(target_override)
	else:
		var cam: Camera3D = get_active_camera()
		if cam != null and get_world_3d() != null:
			var orig: Vector3 = cam.global_position
			var dir: Vector3 = -cam.global_basis.z
			var q := PhysicsRayQueryParameters3D.create(orig, orig + dir * 42.0)
			q.collision_mask = (1 << 0) | (1 << 1) | (1 << 2) | (1 << 3) | (1 << 5)
			q.exclude = [get_rid()]
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				picked = _resolve_tk_candidate(hit["collider"])
			if picked.is_empty():
				# Aim-assist cone scan for small props/pickups/ships
				var best_dot: float = 0.88
				for grp in ["force_telekinesis_props", "world_pickups", "force_pushable", "force_telekinesis_vehicles", "force_telekinesis_structures", "targetable_ships"]:
					for n in get_tree().get_nodes_in_group(grp):
						var nd := n as Node3D
						if nd == null or not nd.is_visible_in_tree():
							continue
						var rel: Vector3 = nd.global_position - orig
						var dist: float = rel.length()
						var max_d: float = 42.0 if grp == "targetable_ships" else 24.0
						if dist < 1.2 or dist > max_d:
							continue
						var dp: float = dir.dot(rel / dist)
						if dp > best_dot:
							best_dot = dp
							picked = _resolve_tk_candidate(nd)

	if picked.is_empty():
		return {"ok": false, "reason": "no_target"}

	var tgt := picked["target"] as Node3D
	var mass_kg: float = float(picked["mass"])
	var cap: float = get_tk_capacity_kg()
	if mass_kg >= 100000.0:
		if _tk_hint_cd <= 0.0:
			_tk_hint_cd = 2.5
			GameEvents.toast_message.emit("Capital vessel is far too massive to lift")
		return {"ok": false, "reason": "capital_too_heavy", "mass_kg": mass_kg, "capacity_kg": cap}
	if mass_kg > cap:
		if _tk_hint_cd <= 0.0:
			_tk_hint_cd = 2.5
			GameEvents.toast_message.emit("Too heavy (%dkg / %dkg) — train at a Force Shrine" % [int(round(mass_kg)), int(round(cap))])
		return {"ok": false, "reason": "too_heavy", "mass_kg": mass_kg, "capacity_kg": cap}

	_tk_active = true
	_tk_target = tgt
	_tk_mass_kg = mass_kg
	_tk_is_ship = bool(picked["is_ship"])
	_tk_is_vehicle = bool(picked["is_vehicle"])
	if _tk_is_ship and tgt is SixDofShip:
		tgt.set_meta("_tk_held", true)
	_tk_vel = Vector3.ZERO
	var cam_d: Camera3D = get_active_camera()
	var d_now: float = cam_d.global_position.distance_to(tgt.global_position) if cam_d != null else 6.5
	_tk_hold_dist = clampf(d_now, 3.2, 20.0 if not _tk_is_ship else 28.0)
	_ensure_tk_fx()
	AudioDirector.play_sfx("force_push", -6.0, 0.04, 0.72)
	return {"ok": true, "target": tgt, "mass_kg": mass_kg, "capacity_kg": cap, "is_ship": _tk_is_ship}


func release_telekinesis() -> void:
	if _tk_target != null and is_instance_valid(_tk_target):
		if _tk_target is SixDofShip:
			var sh := _tk_target as SixDofShip
			sh.set_meta("_tk_held", false)
			sh.velocity = _tk_vel
		if HolonetNet != null and HolonetNet.is_online_coop() and _tk_target.has_meta("net_sync_id"):
			HolonetNet.send_object_transform(str(_tk_target.get_meta("net_sync_id")), _tk_target.global_position, _tk_target.global_basis.get_rotation_quaternion(), _tk_vel, true)
	_tk_active = false
	_tk_target = null
	_tk_vel = Vector3.ZERO
	_tk_net_accum = 0.0
	if _tk_beam != null:
		_tk_beam.visible = false
	if _tk_ring != null:
		_tk_ring.visible = false


func throw_telekinesis() -> void:
	if not _tk_active or _tk_target == null or not is_instance_valid(_tk_target):
		release_telekinesis()
		return
	var cam: Camera3D = get_active_camera()
	var dir: Vector3 = -cam.global_basis.z if cam != null else -global_basis.z
	var cap: float = maxf(1.0, get_tk_capacity_kg())
	var weight_ratio: float = clampf(_tk_mass_kg / cap, 0.08, 1.0)
	var throw_spd: float = lerpf(22.0, 3.2, weight_ratio)
	var final_v: Vector3 = dir * throw_spd + Vector3(0.0, 2.2, 0.0)
	if _tk_target is RigidBody3D:
		(_tk_target as RigidBody3D).linear_velocity = final_v
	elif _tk_target.has_method("apply_combat_knockback"):
		_tk_target.call("apply_combat_knockback", dir * throw_spd + Vector3(0.0, 3.5, 0.0))
	elif _tk_target is CharacterBody3D and not _tk_is_ship:
		(_tk_target as CharacterBody3D).velocity = dir * throw_spd * 0.65 + Vector3(0.0, 2.0, 0.0)
	_tk_vel = final_v
	AudioDirector.play_sfx("force_push", -2.0, 0.05, 1.08)
	spend_stamina(8.0 + 12.0 * weight_ratio)
	release_telekinesis()


func get_tk_state() -> Dictionary:
	return {
		"active": _tk_active,
		"target": _tk_target,
		"mass_kg": _tk_mass_kg,
		"hold_dist": _tk_hold_dist,
		"vel": _tk_vel,
		"capacity_kg": get_tk_capacity_kg(),
	}


func _tick_force_telekinesis(delta: float) -> void:
	if not _tk_active:
		return
	if _tk_target == null or not is_instance_valid(_tk_target) or is_downed or studio_open:
		release_telekinesis()
		return
	if _tk_is_ship and _tk_target is SixDofShip and (_tk_target as SixDofShip).pilot_active:
		release_telekinesis()
		return

	var cap: float = maxf(1.0, get_tk_capacity_kg())
	var weight_ratio: float = clampf(_tk_mass_kg / cap, 0.08, 1.0)
	var drain: float = (5.0 + 19.0 * weight_ratio) * delta
	spend_stamina(drain)
	if stamina <= 1.0:
		release_telekinesis()
		return

	var cam: Camera3D = get_active_camera()
	var anchor: Vector3 = cam.global_position if cam != null else (global_position + Vector3(0.0, 1.5, 0.0))
	var fwd: Vector3 = -cam.global_basis.z if cam != null else -global_basis.z
	var desired_pos: Vector3 = anchor + fwd * _tk_hold_dist
	# Slight subtle Force-strain wobble scaled by object weight
	var t_now: float = float(Time.get_ticks_msec()) * 0.001
	var wobble_amp: float = 0.04 + 0.16 * weight_ratio
	desired_pos += Vector3(sin(t_now * 7.3) * wobble_amp, cos(t_now * 5.9) * wobble_amp, sin(t_now * 4.7) * wobble_amp)

	var stiff: float = lerpf(16.0, 2.0, weight_ratio)
	var damp: float = lerpf(6.5, 2.4, weight_ratio)
	var max_spd: float = 4.2 if _tk_is_ship else lerpf(16.0, 2.2, weight_ratio)
	var err: Vector3 = desired_pos - _tk_target.global_position
	var accel: Vector3 = err * stiff - _tk_vel * damp
	_tk_vel += accel * delta
	if _tk_vel.length() > max_spd:
		_tk_vel = _tk_vel.normalized() * max_spd

	if _tk_target is RigidBody3D:
		var rb := _tk_target as RigidBody3D
		rb.sleeping = false
		rb.linear_velocity = rb.linear_velocity.lerp(_tk_vel, clampf(delta * 10.0, 0.0, 1.0))
		rb.angular_velocity = rb.angular_velocity.lerp(Vector3(0.25, 0.45, 0.15) * (1.0 - weight_ratio * 0.5), clampf(delta * 4.0, 0.0, 1.0))
	elif _tk_is_ship:
		var next_p: Vector3 = _tk_target.global_position + _tk_vel * delta
		if _tk_target is SixDofShip:
			var sh_tk := _tk_target as SixDofShip
			if next_p.y > sh_tk.global_position.y + 0.01 or next_p.y > sh_tk.bottom_offset + 0.85:
				sh_tk.is_landed = false
				sh_tk.holds_still = false
		_tk_target.global_position = next_p
	elif _tk_target is CharacterBody3D:
		var cb := _tk_target as CharacterBody3D
		cb.velocity = _tk_vel
		cb.move_and_slide()
	else:
		_tk_target.global_position += _tk_vel * delta

	# Broadcast moved object transform to co-op friends at ~18 Hz!
	_tk_net_accum += delta
	if _tk_net_accum >= 0.055 and HolonetNet != null and HolonetNet.is_online_coop() and _tk_target.has_meta("net_sync_id"):
		_tk_net_accum = 0.0
		HolonetNet.send_object_transform(str(_tk_target.get_meta("net_sync_id")), _tk_target.global_position, _tk_target.global_basis.get_rotation_quaternion(), _tk_vel, false)

	# Update translucent Force tether beam & orbiting amber halo
	if _tk_beam != null and _tk_ring != null:
		var hand_pos: Vector3 = global_position + Vector3(0.0, 1.35, 0.0) + global_basis.x * 0.35 + fwd * 0.45
		var span: Vector3 = _tk_target.global_position - hand_pos
		var slen: float = maxf(0.1, span.length())
		_tk_beam.visible = true
		_tk_beam.global_position = hand_pos + span * 0.5
		_tk_beam.scale = Vector3(1.0, slen, 1.0)
		var up_d: Vector3 = span / slen
		_tk_beam.global_basis = Basis(Quaternion(Vector3.UP, up_d))
		_tk_ring.visible = true
		_tk_ring.global_position = _tk_target.global_position
		var rsc: float = 4.2 if _tk_is_ship else (2.2 if _tk_is_vehicle else clampf(0.65 + _tk_mass_kg * 0.008, 0.65, 1.8))
		_tk_ring.scale = Vector3(rsc, rsc, rsc)
		_tk_ring.rotate_y(delta * 2.2)


func try_ledge_mantle() -> bool:
	if is_mantling or climb_state == ClimbState.LEDGE_MANTLE or is_downed or not is_inside_tree() or stamina < 8.0:
		return false
	var wall_hit: Dictionary = _probe_climb_wall(0.92, 1.15)
	if wall_hit.is_empty():
		return false
	var ledge: Dictionary = _probe_ledge_above(wall_hit)
	if ledge.is_empty():
		return false
	_climb_wall_normal = ledge["wall_normal"]
	_climb_wall_pos = wall_hit["position"]
	_climb_ledge_top = ledge["position"]
	spend_stamina(8.0)
	_begin_ledge_mantle(_climb_ledge_top)
	return true
