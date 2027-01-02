class_name HoverVehicle
extends CharacterBody3D

# Hovering repulsor land vehicle (74-Z Speeder Bike, X-34 Landspeeder, Armored Skiff).
# Uses 4-corner raycast spring-damper hover physics (follows dunes, a short jump with a cooldown, never flies).
# Features live 3D upgrade hardpoints and explosive/fiery/lethal crash physics via VehicleCrashFX.

signal vehicle_destroyed(pilot_killed: bool)
signal pilot_impact_damage(amount: float, lethal: bool)

# The mouse only looks around; the camera eases back behind the speeder after this long without mouse input.
const LOOK_YAW_MAX: float = 2.4
const COCKPIT_FOV: float = 80.0
const LOOK_RECENTER_DELAY: float = 1.4
# How high a speeder jumps is in the VehicleCatalog, how far depends on its speed.
const JUMP_GRAVITY: float = 26.0
const JUMP_COOLDOWN: float = 3.0
const JUMP_MIN_SPEED: float = 4.0  # no hopping on the spot

var vehicle_spec: Dictionary = {}
var vehicle_id: String = "speeder_74z"
var hull: float = 110.0
var max_hull: float = 110.0
var boost_fuel: float = 100.0
var boost_key := BoostKey.new()
var pilot_active: bool = false
var is_cockpit_cam: bool = true
var controls_locked: bool = false
var is_destroyed: bool = false
var current_clearance: float = 1.15
var grounded: bool = true
var jumping: bool = false  # until it hovers over ground again
var jump_cooldown: float = 0.0
var upgrade_speed_mult: float = 1.0
var upgrade_damage_mult: float = 1.0
var has_weapon: bool = false

var _model_root: Node3D
var _upgrade_root: Node3D
var _col_shape: CollisionShape3D
var _chair_shapes: Array[CollisionShape3D] = []
var _chase_cam: Camera3D
var _cockpit_cam: Camera3D
var _thruster_fx: GPUParticles3D
var _crash_cooldown: float = 0.0
var _fire_cd: float = 0.0
var _look_yaw: float = 0.0
var _look_idle_t: float = 0.0
var _aim_pitch: float = 0.0
var _yaw_input: float = 0.0
var _bank_rad: float = 0.0
var _cam_shake: float = 0.0
var _applied_upgrades: Dictionary = {}
var _rider: Node3D = null
var _scoped: bool = false  # the rider looks through a scope, which always is from their eyes


func _ready() -> void:
	add_to_group("force_telekinesis_vehicles")
	add_to_group("targetable_vehicles")
	add_to_group(SaberCuts.GROUP)
	is_cockpit_cam = GameSettings.prefer_first_person if GameSettings != null else true
	collision_layer = 1 << 0
	collision_mask = 1 << 0

	_col_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, 0.9, 2.8)
	_col_shape.shape = bs
	_col_shape.position = Vector3(0.0, 0.45, 0.0)
	add_child(_col_shape)

	_chase_cam = Camera3D.new()
	_chase_cam.name = "VehicleChaseCam"
	_chase_cam.fov = 72.0
	_chase_cam.far = 1600.0
	_chase_cam.position = Vector3(0.0, 2.35, 6.4)
	_chase_cam.cull_mask = (1 << 0) | (1 << 2)
	_chase_cam.current = false
	add_child(_chase_cam)

	_cockpit_cam = Camera3D.new()
	_cockpit_cam.name = "VehicleCockpitCam"
	_cockpit_cam.fov = COCKPIT_FOV
	_cockpit_cam.far = 1600.0
	_cockpit_cam.position = Vector3(0.0, 1.05, -0.35)
	_cockpit_cam.cull_mask = (1 << 0) | (1 << 1)
	_cockpit_cam.current = false
	add_child(_cockpit_cam)

	_thruster_fx = GPUParticles3D.new()
	_thruster_fx.position = Vector3(0.0, 0.35, 1.8)
	_thruster_fx.amount = 20
	_thruster_fx.lifetime = 0.25
	_thruster_fx.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.0, 1.0)
	pm.spread = 14.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 9.0
	pm.gravity = Vector3.ZERO
	_thruster_fx.process_material = pm
	var tm := BoxMesh.new()
	tm.size = Vector3(0.14, 0.14, 0.65)
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.albedo_color = Color(0.95, 0.68, 0.28)
	tm.material = tmat
	_thruster_fx.draw_pass_1 = tm
	add_child(_thruster_fx)

	if vehicle_spec.is_empty():
		load_vehicle_spec(VehicleCatalog.get_spec("speeder_74z"))


func load_vehicle_spec(spec: Dictionary) -> void:
	SaberCuts.clear(self)
	vehicle_spec = spec.duplicate(true)
	var next_id: String = str(spec.get("id", "speeder_74z"))
	if next_id != vehicle_id:
		_applied_upgrades = {}
		upgrade_speed_mult = 1.0
		upgrade_damage_mult = 1.0
		has_weapon = false
	vehicle_id = next_id
	var old_fire := find_child("VehicleFirePlume", true, false)
	if old_fire != null:
		old_fire.get_parent().remove_child(old_fire)
		old_fire.queue_free()
	max_hull = float(spec.get("hull", 110.0))
	hull = max_hull
	is_destroyed = false
	boost_fuel = 100.0
	jumping = false
	jump_cooldown = 0.0
	velocity = Vector3.ZERO
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null
	if _upgrade_root != null:
		_upgrade_root.queue_free()
		_upgrade_root = null
	_model_root = _build_hull_visual(vehicle_id)
	add_child(_model_root)
	for shape in _chair_shapes:
		shape.queue_free()
	_chair_shapes.clear()
	for seat: Dictionary in spec.get("passenger_seats", []):
		if seat.has("chair"):
			_model_root.add_child(CrewSeats.chair(seat))
			_chair_shapes.append(CrewSeats.chair_shape(seat))
			add_child(_chair_shapes[-1])
	_upgrade_root = Node3D.new()
	_upgrade_root.name = "VehicleUpgrades"
	add_child(_upgrade_root)

	var hw: float = float(spec.get("half_w", 0.55))
	var hl: float = float(spec.get("half_l", 1.45))
	(_col_shape.shape as BoxShape3D).size = Vector3(hw * 2.0, 0.95, hl * 2.0)
	_chase_cam.position = Vector3(0.0, float(spec.get("chase_height", 2.35)), float(spec.get("chase_dist", 6.4)))
	_cockpit_cam.position = spec.get("cockpit_pos", Vector3(0.0, 1.05, -0.35))
	_thruster_fx.position = Vector3(0.0, 0.35, hl + 0.25)
	if not _applied_upgrades.is_empty():
		apply_modular_upgrades(_applied_upgrades)


func _build_hull_visual(vid: String) -> Node3D:
	var mpath: String = str(vehicle_spec.get("model_path", ""))
	if mpath != "" and ResourceLoader.exists(mpath):
		var ps := load(mpath) as PackedScene
		if ps != null:
			var inst := ps.instantiate() as Node3D
			inst.name = "SpeederGLB_" + vid
			return inst
	var root := Node3D.new()
	var body_col := Color(0.46, 0.30, 0.20)
	if vid == "landspeeder_x34":
		body_col = Color(0.76, 0.42, 0.28)
	elif vid == "repulsor_skiff":
		body_col = Color(0.32, 0.34, 0.38)
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = body_col
	hull_mat.metallic = 0.35
	hull_mat.roughness = 0.48
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.14, 0.16)
	dark_mat.metallic = 0.6
	dark_mat.roughness = 0.4
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(0.30, 0.84, 1.0)

	if vid == "speeder_74z":
		_add_box(root, Vector3(0.55, 0.42, 1.65), Vector3(0.0, 0.45, 0.35), hull_mat)
		_add_box(root, Vector3(0.34, 0.20, 1.55), Vector3(0.0, 0.46, -1.05), dark_mat)
		for sx in [-0.32, 0.32]:
			_add_box(root, Vector3(0.14, 0.12, 0.65), Vector3(sx, 0.44, -1.75), hull_mat)
		_add_box(root, Vector3(0.86, 0.08, 0.08), Vector3(0.0, 0.82, -0.35), dark_mat)
		_add_box(root, Vector3(0.38, 0.14, 0.12), Vector3(0.0, 0.40, 1.22), glow_mat)
	elif vid == "landspeeder_x34":
		_add_box(root, Vector3(1.95, 0.56, 3.45), Vector3(0.0, 0.42, 0.0), hull_mat)
		_add_box(root, Vector3(1.62, 0.22, 0.10), Vector3(0.0, 0.78, -0.78), glow_mat)
		for sx in [-1.25, 1.25]:
			_add_box(root, Vector3(0.46, 0.44, 1.15), Vector3(sx, 0.52, 0.95), dark_mat)
			_add_box(root, Vector3(0.32, 0.28, 0.10), Vector3(sx, 0.52, 1.54), glow_mat)
		_add_box(root, Vector3(0.42, 0.46, 0.95), Vector3(0.0, 0.72, 1.18), dark_mat)
	else:
		_add_box(root, Vector3(2.8, 0.62, 4.9), Vector3(0.0, 0.45, 0.0), hull_mat)
		_add_box(root, Vector3(2.5, 0.28, 0.25), Vector3(0.0, 0.88, -2.35), dark_mat)
		for sx in [-1.35, 1.35]:
			_add_box(root, Vector3(0.16, 0.65, 4.5), Vector3(sx, 0.95, 0.0), dark_mat)
		_add_box(root, Vector3(1.8, 0.22, 0.12), Vector3(0.0, 0.42, 2.5), glow_mat)
	return root


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)


func apply_modular_upgrades(upgrades: Dictionary) -> void:
	_applied_upgrades = upgrades.duplicate(true)
	if _upgrade_root == null:
		return
	for ch in _upgrade_root.get_children():
		ch.queue_free()
	upgrade_speed_mult = 1.0
	upgrade_damage_mult = 1.0
	has_weapon = false
	var base_hull: float = float(vehicle_spec.get("hull", 110.0))
	max_hull = base_hull

	var thruster_id: String = str(upgrades.get("thrusters", "std"))
	if thruster_id != "std" and thruster_id != "":
		upgrade_speed_mult = 1.28 if thruster_id == "afterburner" else 1.16
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.28, 0.86, 1.0)
		tmat.emission_enabled = true
		tmat.emission = Color(0.24, 0.82, 1.0)
		tmat.emission_energy_multiplier = 2.6
		for sx in [-0.55, 0.55]:
			_add_box(_upgrade_root, Vector3(0.24, 0.24, 0.72), Vector3(sx, 0.52, float(vehicle_spec.get("half_l", 1.45)) - 0.1), tmat)

	var weapon_id: String = str(upgrades.get("weapon", "none"))
	if weapon_id != "none" and weapon_id != "":
		has_weapon = true
		upgrade_damage_mult = 1.35 if weapon_id == "stun_repeater" else 1.0
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.22, 0.24, 0.26)
		wmat.metallic = 0.75
		_add_box(_upgrade_root, Vector3(0.16, 0.16, 0.95), Vector3(0.0, 0.34, -float(vehicle_spec.get("half_l", 1.45)) - 0.2), wmat)

	var chassis_id: String = str(upgrades.get("chassis", "std"))
	if chassis_id == "crash_bumper":
		max_hull = base_hull * 1.45
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.58, 0.62, 0.68)
		bmat.metallic = 0.85
		_add_box(_upgrade_root, Vector3(float(vehicle_spec.get("half_w", 0.55)) * 2.2, 0.28, 0.32), Vector3(0.0, 0.38, -float(vehicle_spec.get("half_l", 1.45)) - 0.15), bmat)
	hull = minf(hull + maxf(0.0, max_hull - base_hull), max_hull)


func get_rider_seat_local_transform() -> Transform3D:
	var seat_xf: Transform3D = CrewSeats.feet(vehicle_spec["seat"])
	if _model_root != null:
		seat_xf.basis = Basis(Vector3.BACK, _bank_rad)
	return seat_xf


func get_rider_seat_transform() -> Transform3D:
	return global_transform * get_rider_seat_local_transform()


func attach_rider(hero: Node3D) -> void:
	if hero == null:
		return
	_rider = hero
	if hero.get_parent() != self:
		hero.reparent(self, false)
	hero.transform = get_rider_seat_local_transform()
	hero.reset_physics_interpolation()


func get_exit_world_position() -> Vector3:
	return global_transform * Vector3(-float(vehicle_spec.get("half_w", 0.55)) - 1.35, 0.45, 0.0)


func detach_rider(world_parent: Node, override_pos: Vector3 = Vector3.INF) -> Vector3:
	var exit_pos: Vector3 = override_pos if override_pos.is_finite() else get_exit_world_position()
	exit_vehicle()
	if _rider != null and is_instance_valid(_rider):
		if world_parent != null and _rider.get_parent() != world_parent:
			_rider.reparent(world_parent, true)
		_rider.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), exit_pos)
		_rider.reset_physics_interpolation()
		_rider = null
	return exit_pos


func get_tk_mass_kg() -> float:
	if vehicle_id == "repulsor_skiff":
		return 1100.0
	if vehicle_id == "landspeeder_x34":
		return 760.0
	return 480.0


func enter_vehicle() -> void:
	if is_destroyed:
		return
	pilot_active = true
	controls_locked = false
	_look_yaw = 0.0
	_aim_pitch = 0.0
	collision_layer = 1 << 1
	sync_camera_preference()
	GameSettings.capture_mouse_if_focused()
	GameEvents.toast_message.emit("%s online — W/S gas & brake · A/D steer · Mouse look · %s boost · %s jump · %s exit" % [str(vehicle_spec.get("name", "Speeder")), InputPromptHelper.key_label(&"sprint", "Shift"), InputPromptHelper.key_label(&"jump", "Space"), InputPromptHelper.key_label(&"force_push", "F")])


func exit_vehicle() -> Vector3:
	pilot_active = false
	controls_locked = false
	_look_yaw = 0.0
	_aim_pitch = 0.0
	collision_layer = 1 << 0
	_scoped = false
	if _cockpit_cam != null:
		_cockpit_cam.fov = COCKPIT_FOV
		_cockpit_cam.current = false
	if _chase_cam != null:
		_chase_cam.current = false
	return get_exit_world_position()


func sync_camera_preference() -> void:
	is_cockpit_cam = GameSettings.prefer_first_person if GameSettings != null else true
	_show_view()


func toggle_camera() -> void:
	is_cockpit_cam = not is_cockpit_cam
	if GameSettings != null:
		GameSettings.prefer_first_person = is_cockpit_cam
		GameSettings.save_settings()
	_show_view()


func _show_view() -> void:
	if pilot_active:
		_cockpit_cam.current = is_cockpit_cam or _scoped
		_chase_cam.current = not _cockpit_cam.current


# Zooms in while the rider aims a gun. chase_fov is the view from behind without aiming.
func _zoom(delta: float, chase_fov: float) -> void:
	var aim: float = float(_rider.call("aim_fov")) if is_instance_valid(_rider) and _rider.has_method("aim_fov") else 0.0
	var scoped: bool = aim > 0.0 and bool(_rider.call("is_scoping"))
	if scoped != _scoped:
		_scoped = scoped
		_show_view()
	if aim > 0.0:
		_look_idle_t = 0.0  # the view stays on the target
	_cockpit_cam.fov = lerpf(_cockpit_cam.fov, aim if aim > 0.0 else COCKPIT_FOV, 1.0 - exp(-14.0 * delta))
	_chase_cam.fov = lerpf(_chase_cam.fov, aim + 4.0 if aim > 0.0 and not scoped else chase_fov, 1.0 - exp(-(6.0 if aim <= 0.0 else 10.0) * delta))


func get_aim_pitch() -> float:
	return _aim_pitch


func _unhandled_input(event: InputEvent) -> void:
	if not pilot_active or controls_locked or is_destroyed:
		return
	if event is InputEventMouseMotion and GameSettings.mouse_captured():
		var mm := event as InputEventMouseMotion
		var g_sens: float = GameSettings.ground_sensitivity if GameSettings != null else 1.0
		if _scoped:
			g_sens *= clampf(_cockpit_cam.fov / COCKPIT_FOV, 0.12, 1.0)
		_look_yaw = clampf(_look_yaw - mm.screen_relative.x * 0.0028 * g_sens, -LOOK_YAW_MAX, LOOK_YAW_MAX)
		_look_idle_t = 0.0
		var inv_y: float = -1.0 if (GameSettings != null and GameSettings.flight_invert_y) else 1.0
		_aim_pitch = clampf(_aim_pitch - mm.screen_relative.y * 0.0026 * g_sens * inv_y, deg_to_rad(-38.0), deg_to_rad(52.0))
	elif event.is_action_pressed("camera_toggle"):
		toggle_camera()
	elif event.is_action_pressed("jump"):
		jump()
	elif event.is_action_pressed("attack_primary") and not event.is_echo() and has_weapon:
		if _rider == null or not is_instance_valid(_rider) or int(_rider.get("weapon_mode")) == 2:
			fire_cannon()


func fire_cannon() -> void:
	if not has_weapon or _fire_cd > 0.0:
		return
	_fire_cd = 0.24
	var orig: Vector3 = global_position + (-global_basis.z * (float(vehicle_spec.get("half_l", 1.45)) + 0.8)) + Vector3(0.0, 0.45, 0.0)
	var bolt := BlasterBolt.new()
	var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent_n.add_child(bolt)
	bolt.setup(orig, -global_basis.z, false, 24.0 * upgrade_damage_mult, self, 58.0)
	AudioDirector.play_sfx("blaster_fire", -3.0, 0.05)


# Over small cliffs and gaps
func can_jump() -> bool:
	return grounded and not jumping and jump_cooldown <= 0.0 and not is_destroyed and Vector2(velocity.x, velocity.z).length() >= JUMP_MIN_SPEED


func jump() -> bool:
	if not can_jump():
		return false
	jumping = true
	jump_cooldown = JUMP_COOLDOWN
	velocity.y = jump_speed(vehicle_spec)
	AudioDirector.play_sfx("jump_whoosh", -4.0, 0.05)
	return true


## Thrown up by something strong, like a jump without a choice
func toss(speed: Vector3) -> void:
	if is_destroyed:
		return
	jumping = true
	jump_cooldown = JUMP_COOLDOWN
	velocity += speed
	velocity.y = speed.y


static func jump_speed(spec: Dictionary) -> float:
	return sqrt(2.0 * JUMP_GRAVITY * float(spec.get("jump_height", 2.0)))


func compute_hover_force(clearance: float, vertical_vel: float, target_height: float) -> float:
	var comp: float = clampf(target_height - clearance, -1.5, 2.0)
	return comp * 28.0 - vertical_vel * 8.5


func apply_crash_impact(col_normal: Vector3, hit_pos: Vector3, impact_speed: float, pre_vel: Vector3 = Vector3.ZERO) -> Dictionary:
	_crash_cooldown = 0.50
	var n: Vector3 = col_normal.normalized() if col_normal.length_squared() > 0.001 else Vector3.UP
	var in_v: Vector3 = pre_vel if pre_vel.length_squared() > 0.01 else velocity
	velocity = in_v.bounce(n) * 0.36 + n * 4.5
	_cam_shake = clampf(impact_speed / 24.0, 0.35, 1.0)

	var dmg: float = clampf((impact_speed - 10.0) * 3.8, 8.0, 160.0)
	hull = maxf(0.0, hull - dmg)
	var sev: String = VehicleCrashFX.compute_severity(impact_speed, false, hull)
	var p_dmg: float = VehicleCrashFX.compute_pilot_damage(impact_speed, false, hull)

	if is_inside_tree():
		var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		VehicleCrashFX.spawn_impact_vfx(parent_n, hit_pos, sev)
	if sev == "hard" or hull < max_hull * 0.55:
		VehicleCrashFX.attach_fire_plume(self, Vector3(0.0, 0.65, 0.0))
	AudioDirector.play_sfx("ship_explosion", -3.0 if sev != "catastrophic" else 0.0, 0.06)

	if p_dmg > 0.0:
		pilot_impact_damage.emit(p_dmg, false)
	if sev == "catastrophic":
		if _model_root != null:
			_model_root.visible = false
		if is_inside_tree():
			var p_brk: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else get_tree().root
			if p_brk != null:
				VehicleCrashFX.spawn_wreckage_breakup(p_brk, global_transform, in_v, Color(0.55, 0.34, 0.22), 0.58)
		is_destroyed = true
		pilot_active = false
		vehicle_destroyed.emit(false)
	return {"severity": sev, "hull_damage": dmg, "pilot_damage": p_dmg}


func receive_projectile_hit(dmg: float, hit_pos: Vector3, source_kind: String = "small_arms") -> void:
	if is_destroyed or dmg <= 0.0:
		return
	hull = maxf(0.0, hull - dmg)
	GameEvents.damage_dealt.emit(hit_pos, int(round(dmg)), false, source_kind)
	if is_inside_tree():
		var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		VehicleCrashFX.spawn_impact_vfx(parent_n, hit_pos, "light" if hull > 0.0 else "catastrophic")
	if hull > 0.0 and hull < max_hull * 0.55:
		VehicleCrashFX.attach_fire_plume(self, Vector3(0.0, 0.65, 0.0))
	AudioDirector.play_sfx_3d("blaster_impact" if hull > 0.0 else "ship_explosion", hit_pos, -2.0, 0.08)
	if hull <= 0.0:
		if _model_root != null:
			_model_root.visible = false
		if is_inside_tree():
			var p_brk: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else get_tree().root
			if p_brk != null:
				VehicleCrashFX.spawn_wreckage_breakup(p_brk, global_transform, velocity, Color(0.55, 0.34, 0.22), 0.58)
		is_destroyed = true
		pilot_active = false
		vehicle_destroyed.emit(false)


# Cut in two by a lightsaber. The halves are lying around already.
func fall_apart() -> void:
	hull = 0.0
	is_destroyed = true
	pilot_active = false
	collision_layer = 0
	vehicle_destroyed.emit(false)


func _physics_process(delta: float) -> void:
	if _crash_cooldown > 0.0:
		_crash_cooldown = maxf(0.0, _crash_cooldown - delta)
	if jump_cooldown > 0.0:
		jump_cooldown = maxf(0.0, jump_cooldown - delta)
	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 4.0)

	if is_destroyed:
		return

	var target_h: float = float(vehicle_spec.get("hover_height", 1.15))
	var hw: float = float(vehicle_spec.get("half_w", 0.55))
	var hl: float = float(vehicle_spec.get("half_l", 1.45))

	# 4-Corner raycast repulsor hover cushion (max hop clearance capped so speeders stay ground-bound!)
	var space := get_world_3d().direct_space_state
	var hits: int = 0
	var avg_dist: float = 0.0
	var avg_n := Vector3.ZERO
	for corner in [Vector3(-hw, 0.3, -hl), Vector3(hw, 0.3, -hl), Vector3(-hw, 0.3, hl), Vector3(hw, 0.3, hl)]:
		var orig: Vector3 = global_transform * corner
		var q := PhysicsRayQueryParameters3D.create(orig, orig + Vector3(0.0, -(target_h + 2.4), 0.0))
		q.collision_mask = 1 << 0
		q.exclude = [get_rid()]
		var h: Dictionary = space.intersect_ray(q)
		if not h.is_empty():
			hits += 1
			avg_dist += orig.y - (h["position"] as Vector3).y - 0.3
			avg_n += h["normal"]

	if hits > 0:
		current_clearance = avg_dist / float(hits)
		grounded = current_clearance <= target_h + 0.85
		avg_n = (avg_n / float(hits)).normalized()
		var lift: float = compute_hover_force(current_clearance, velocity.y, target_h)
		if jumping and velocity.y <= 0.0 and grounded:
			jumping = false
		if jumping:
			velocity.y -= JUMP_GRAVITY * delta
		else:
			velocity.y += lift * delta if current_clearance < target_h + 1.1 else -18.0 * delta
		if current_clearance < target_h * 0.45:
			velocity.y = maxf(velocity.y, 2.5)
	else:
		grounded = false
		current_clearance = 9.0
		velocity.y -= (JUMP_GRAVITY if jumping else 18.0) * delta

	var boosting: bool = false
	if pilot_active and not controls_locked:
		var fwd_in: float = Input.get_axis("move_back", "move_forward")
		var turn_in: float = Input.get_axis("move_right", "move_left") * 1.15
		var turn_rate: float = float(vehicle_spec.get("turn_rate", 2.4))
		rotation.y += turn_in * turn_rate * delta
		_look_idle_t += delta
		if _look_idle_t > LOOK_RECENTER_DELAY and Vector2(velocity.x, velocity.z).length() > 3.0:
			_look_yaw = lerpf(_look_yaw, 0.0, 1.0 - exp(-3.0 * delta))

		boosting = boost_key.wants_boost(boost_fuel) and not jumping and fwd_in > 0.0
		if boosting:
			boost_fuel = maxf(0.0, boost_fuel - 26.0 * delta)
		else:
			boost_fuel = minf(100.0, boost_fuel + 18.0 * delta)

		var spd_cap: float = (float(vehicle_spec.get("boost_speed", 46.0)) if boosting else float(vehicle_spec.get("max_speed", 30.0))) * upgrade_speed_mult
		var wish_v: Vector3 = (-global_basis.z) * (fwd_in * spd_cap)
		# Car-like gas pedal: strong accel on W, natural coast on release, strong braking on S!
		var accel_k: float = 5.6 if fwd_in > 0.05 else (7.8 if fwd_in < -0.05 else 1.45)
		velocity.x = lerpf(velocity.x, wish_v.x, 1.0 - exp(-accel_k * delta))
		velocity.z = lerpf(velocity.z, wish_v.z, 1.0 - exp(-accel_k * delta))

		# Ground-hugging repulsor cushion: only a jump lifts it off
		if not jumping and current_clearance > target_h + 0.85 and velocity.y > 0.0:
			velocity.y = minf(velocity.y, 0.0)

		var target_bank: float = clampf(-turn_in * deg_to_rad(float(vehicle_spec.get("bank_angle", 20.0))), -0.6, 0.6)
		_bank_rad = lerpf(_bank_rad, target_bank, 1.0 - exp(-8.0 * delta))
		if _model_root != null:
			_model_root.rotation.z = _bank_rad
		if _rider != null and is_instance_valid(_rider) and _rider.get_parent() == self:
			_rider.transform = get_rider_seat_local_transform()
	else:
		velocity.x = move_toward(velocity.x, 0.0, 9.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 9.0 * delta)
		if _model_root != null:
			_model_root.rotation.z = lerpf(_model_root.rotation.z, 0.0, 1.0 - exp(-8.0 * delta))

	if _thruster_fx != null:
		_thruster_fx.emitting = pilot_active and (Vector2(velocity.x, velocity.z).length() > 3.5 or boosting)

	if _cockpit_cam != null and pilot_active:
		_cockpit_cam.rotation = Vector3(_aim_pitch, _look_yaw, 0.0)
	if _chase_cam != null and pilot_active:
		var chase_h: float = float(vehicle_spec.get("chase_height", 2.35))
		var chase_d: float = float(vehicle_spec.get("chase_dist", 6.4))
		_chase_cam.position = Vector3(0.0, chase_h - sin(_aim_pitch) * chase_d * 0.48, cos(_aim_pitch) * chase_d).rotated(Vector3.UP, _look_yaw)
		_chase_cam.rotation = Vector3(_aim_pitch, _look_yaw, 0.0)
		_zoom(delta, 86.0 if boosting else 72.0)
		_chase_cam.h_offset = randf_range(-1.0, 1.0) * _cam_shake * 0.16
		_chase_cam.v_offset = randf_range(-1.0, 1.0) * _cam_shake * 0.16

	var pre_vel: Vector3 = velocity
	move_and_slide()
	for ci in get_slide_collision_count():
		var col: KinematicCollision3D = get_slide_collision(ci)
		var cn: Vector3 = col.get_normal()
		if cn.y > 0.72:
			continue
		var impact_spd: float = maxf(0.0, -pre_vel.dot(cn))
		if _crash_cooldown <= 0.0 and impact_spd >= 11.5:
			apply_crash_impact(cn, col.get_position(), impact_spd, pre_vel)
			break
