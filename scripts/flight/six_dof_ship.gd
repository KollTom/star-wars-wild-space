class_name SixDofShip
extends CharacterBody3D

# 6-DOF Star Wars starfighter & freighter flight controller.
# Uses local quaternion rotation (rotate_object_local) so pitch loops NEVER gimbal-lock!
# Supports: W/S throttle, Space/Ctrl VTOL vertical, A/D yaw + bank, Q/E roll & double-tap barrel roll,
# Shift boost, X S-foils toggle, F1-F4 Power Routing, V cockpit/chase camera, LMB lasers, RMB torpedoes.

signal flight_telemetry(data: Dictionary)
signal ship_destroyed()

var ship_spec: Dictionary = {}
var power_router: PowerRouter = PowerRouter.new()

var hull: float = 200.0
var max_hull: float = 200.0
var shields: float = 140.0
var max_shields: float = 140.0
var torpedoes: int = 6
var throttle: float = 0.25
var boost_fuel: float = 100.0
var sfoils_open: bool = false
var is_cockpit_cam: bool = false
var controls_locked: bool = false

var _model_root: Node3D
var _sfoil_nodes: Array[Node3D] = []
var _sfoil_angle: float = 0.0
var _chase_cam: Camera3D
var _cockpit_cam: Camera3D
var _engine_audio: AudioStreamPlayer
var _laser_cd: float = 0.0
var _laser_side: int = 1
var _torp_cd: float = 0.0
var _barrel_timer: float = 0.0
var _barrel_dir: float = 1.0
var _last_tap_q: float = -10.0
var _last_tap_e: float = -10.0
var _clock: float = 0.0
var _locked_target: Node3D
var _mouse_pitch_rate: float = 0.0
var _mouse_yaw_rate: float = 0.0


func _ready() -> void:
	collision_layer = 1 << 1
	collision_mask = 1 << 0
	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 4.0
	col.shape = sp
	add_child(col)

	_chase_cam = Camera3D.new()
	_chase_cam.name = "ChaseCamera"
	_chase_cam.fov = 70.0
	_chase_cam.far = 2200.0
	_chase_cam.position = Vector3(0.0, 4.6, 16.0)
	add_child(_chase_cam)

	_cockpit_cam = Camera3D.new()
	_cockpit_cam.name = "CockpitCamera"
	_cockpit_cam.fov = 76.0
	_cockpit_cam.far = 2200.0
	_cockpit_cam.position = Vector3(0.0, 0.9, -0.5)
	add_child(_cockpit_cam)

	_engine_audio = AudioStreamPlayer.new()
	_engine_audio.bus = &"SFX"
	_engine_audio.volume_db = -14.0
	_engine_audio.stream = AudioDirector.get_stream("ship_engine_loop")
	add_child(_engine_audio)
	if _engine_audio.stream != null and not DisplayServer.get_name().begins_with("headless"):
		_engine_audio.play()

	if ship_spec.is_empty():
		load_ship_spec(ShipCatalog.get_spec("xwing"))
	_apply_camera_mode()


func load_ship_spec(spec: Dictionary) -> void:
	ship_spec = spec.duplicate(true)
	max_hull = float(spec.get("hull", 190.0))
	hull = max_hull
	max_shields = float(spec.get("shields", 140.0))
	shields = max_shields
	torpedoes = int(spec.get("torpedoes", 6))
	sfoils_open = false
	_sfoil_angle = 0.0
	_sfoil_nodes.clear()

	if _model_root != null:
		_model_root.queue_free()
		_model_root = null

	var mpath: String = str(spec.get("model_path", ""))
	if spec.has("custom_bp_dict"):
		var bp := VoxelBlueprintData.from_dict(spec["custom_bp_dict"])
		var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
		var mi := MeshInstance3D.new()
		mi.name = "CustomShipMesh"
		mi.mesh = mres["mesh"]
		_model_root = mi
		add_child(_model_root)
	elif mpath != "" and ResourceLoader.exists(mpath):
		var ps := load(mpath) as PackedScene
		if ps != null:
			_model_root = ps.instantiate() as Node3D
			add_child(_model_root)
			for node in _model_root.find_children("SFoil_*", "Node3D", true, false):
				if str(node.name).length() == 8:  # SFoil_TL, SFoil_TR, SFoil_BL, SFoil_BR
					_sfoil_nodes.append(node as Node3D)

	if _chase_cam != null:
		_chase_cam.position = Vector3(0.0, float(spec.get("chase_height", 4.4)), float(spec.get("chase_dist", 15.5)))
	if _cockpit_cam != null:
		_cockpit_cam.position = spec.get("cockpit_pos", Vector3(0.0, 0.85, 0.0))


func toggle_sfoils() -> bool:
	if not bool(ship_spec.get("has_sfoils", false)):
		return false
	sfoils_open = not sfoils_open
	AudioDirector.play_sfx("sfoil_actuate", -2.5, 0.03)
	GameEvents.toast_message.emit("S-Foils locked in attack position" if sfoils_open else "S-Foils closed for cruise")
	return sfoils_open


func set_power_mode(m: PowerRouter.Mode) -> void:
	power_router.set_mode(m)
	GameEvents.toast_message.emit("Power routed: %s" % power_router.get_label())


func toggle_camera() -> void:
	is_cockpit_cam = not is_cockpit_cam
	_apply_camera_mode()


func _apply_camera_mode() -> void:
	if _cockpit_cam != null:
		_cockpit_cam.current = is_cockpit_cam
	if _chase_cam != null:
		_chase_cam.current = not is_cockpit_cam


func trigger_barrel_roll(dir: float) -> void:
	if _barrel_timer > 0.0:
		return
	_barrel_timer = 0.56
	_barrel_dir = signf(dir)
	AudioDirector.play_sfx("jump_whoosh", -3.0, 0.06, 0.85)


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		_mouse_yaw_rate = clampf(-mm.screen_relative.x * 0.0085, -2.5, 2.5)
		_mouse_pitch_rate = clampf(-mm.screen_relative.y * 0.0085, -2.5, 2.5)
		return
	if event.is_action_pressed("camera_toggle"):
		toggle_camera()
	elif event.is_action_pressed("gadget_pulse"):  # X key doubles as S-Foils in flight!
		toggle_sfoils()
	elif event.is_action_pressed("power_wep"):
		set_power_mode(PowerRouter.Mode.WEP)
	elif event.is_action_pressed("power_eng"):
		set_power_mode(PowerRouter.Mode.ENG)
	elif event.is_action_pressed("power_shd"):
		set_power_mode(PowerRouter.Mode.SHD)
	elif event.is_action_pressed("power_bal"):
		set_power_mode(PowerRouter.Mode.BAL)
	elif event.is_action_pressed("weapon_swap"):
		if _clock - _last_tap_q < 0.30:
			trigger_barrel_roll(1.0)
		_last_tap_q = _clock
	elif event.is_action_pressed("interact"):
		if _clock - _last_tap_e < 0.30:
			trigger_barrel_roll(-1.0)
		_last_tap_e = _clock
	elif event.is_action_pressed("attack_primary") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		fire_laser()
	elif event.is_action_pressed("block_deflect") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		fire_torpedo()


func get_active_camera() -> Camera3D:
	return _cockpit_cam if is_cockpit_cam else _chase_cam


func _physics_process(delta: float) -> void:
	_clock += delta
	if _laser_cd > 0.0:
		_laser_cd = maxf(0.0, _laser_cd - delta)
	if _torp_cd > 0.0:
		_torp_cd = maxf(0.0, _torp_cd - delta)

	var mults: Dictionary = power_router.get_multipliers()
	shields = minf(max_shields, shields + 6.5 * float(mults["shd"]) * delta)

	var turn_rate: float = float(ship_spec.get("turn_rate", 2.0))
	if not controls_locked:
		if Input.is_action_pressed("move_forward"):
			throttle = minf(1.0, throttle + 0.55 * delta)
		if Input.is_action_pressed("move_back"):
			throttle = maxf(-0.15, throttle - 0.55 * delta)

		var yaw_in: float = Input.get_axis("move_right", "move_left") * 0.8 + _mouse_yaw_rate
		var roll_in: float = 0.0
		if Input.is_action_pressed("weapon_swap"):
			roll_in += 1.0
		if Input.is_action_pressed("interact"):
			roll_in -= 1.0
		if _barrel_timer > 0.0:
			_barrel_timer = maxf(0.0, _barrel_timer - delta)
			roll_in = _barrel_dir * 4.4

		# Pure local quaternion rotations -> ZERO gimbal lock!
		rotate_object_local(Vector3.RIGHT, _mouse_pitch_rate * turn_rate * delta * 3.0)
		rotate_object_local(Vector3.UP, yaw_in * turn_rate * delta * 1.35)
		rotate_object_local(Vector3.BACK, roll_in * turn_rate * delta * 1.8)
		_mouse_pitch_rate = move_toward(_mouse_pitch_rate, 0.0, delta * 9.0)
		_mouse_yaw_rate = move_toward(_mouse_yaw_rate, 0.0, delta * 9.0)

		var boosting: bool = Input.is_action_pressed("sprint") and boost_fuel > 4.0
		if boosting:
			boost_fuel = maxf(0.0, boost_fuel - 26.0 * delta)
		else:
			boost_fuel = minf(100.0, boost_fuel + 16.0 * float(mults["eng"]) * delta)

		var base_spd: float = float(ship_spec.get("boost_speed", 100.0)) if boosting else float(ship_spec.get("speed", 62.0))
		var target_spd: float = throttle * base_spd * float(mults["eng"])
		var fwd: Vector3 = -global_basis.z
		var vtol_y: float = 0.0
		if Input.is_action_pressed("jump"):
			vtol_y = 18.0
		elif Input.is_action_pressed("crouch"):
			vtol_y = -18.0
		var desired_vel: Vector3 = fwd * target_spd + global_basis.y * vtol_y
		velocity = velocity.lerp(desired_vel, 1.0 - exp(-3.8 * delta))
		move_and_slide()

		if Input.is_action_pressed("attack_primary") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			fire_laser()

	# Animate X-Wing S-Foils smoothly (attack X shape: +-16 degrees)
	var target_sfoil: float = deg_to_rad(16.0) if sfoils_open else 0.0
	_sfoil_angle = move_toward(_sfoil_angle, target_sfoil, delta * 1.4)
	for n in _sfoil_nodes:
		var nm: String = str(n.name)
		var sx: float = -1.0 if nm.contains("L") else 1.0
		var sz: float = 1.0 if nm.contains("T") else -1.0
		n.rotation.z = sx * sz * _sfoil_angle

	# Update engine pitch dynamically
	if _engine_audio != null and _engine_audio.playing:
		_engine_audio.pitch_scale = clampf(0.75 + absf(throttle) * 0.65, 0.7, 1.55)

	_pick_lock_target()
	_emit_telemetry()


func _pick_lock_target() -> void:
	var best: Node3D = null
	var best_dot: float = 0.65
	var fwd: Vector3 = -global_basis.z
	for node in get_tree().get_nodes_in_group("enemy_starfighters"):
		var e := node as Node3D
		if e == null or not e.visible:
			continue
		var d_vec: Vector3 = (e.global_position - global_position).normalized()
		var dp: float = fwd.dot(d_vec)
		if dp > best_dot:
			best_dot = dp
			best = e
	_locked_target = best


func fire_laser() -> void:
	if _laser_cd > 0.0:
		return
	var mults: Dictionary = power_router.get_multipliers()
	_laser_cd = 0.16 / maxf(0.6, float(mults["wep"]))
	_laser_side = -_laser_side
	var fwd: Vector3 = -global_basis.z
	var muzzle: Vector3 = global_position + global_basis.x * (2.6 * _laser_side) + fwd * 3.8
	var dmg: float = float(ship_spec.get("laser_damage", 24.0)) * float(mults["wep"])
	_spawn_laser_bolt(muzzle, fwd, dmg)
	AudioDirector.play_sfx("ship_laser", -4.0, 0.06)


func _spawn_laser_bolt(origin: Vector3, dir: Vector3, dmg: float) -> void:
	var bolt := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.18
	bm.bottom_radius = 0.18
	bm.height = 7.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.28, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.26, 0.18)
	mat.emission_energy_multiplier = 4.5
	bm.material = mat
	bolt.mesh = bm
	get_tree().current_scene.add_child(bolt)
	bolt.global_position = origin
	bolt.look_at(origin + dir, Vector3.UP)
	bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	# Instant forward hitscan check against enemy starfighters for crisp dogfight registration
	var best_hit: AIStarfighter = null
	var best_dist: float = 280.0
	for node in get_tree().get_nodes_in_group("enemy_starfighters"):
		var e := node as AIStarfighter
		if e == null or e.is_dead:
			continue
		var rel: Vector3 = e.global_position - origin
		var proj: float = rel.dot(dir)
		if proj < 0.0 or proj > best_dist:
			continue
		var perp: float = (rel - dir * proj).length()
		if perp <= 7.8:
			best_dist = proj
			best_hit = e
	var end_p: Vector3 = origin + dir * (best_dist if best_hit != null else 260.0)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", end_p, maxf(0.06, best_dist / 320.0))
	tw.tween_callback(func() -> void:
		if best_hit != null and is_instance_valid(best_hit):
			best_hit.apply_damage(dmg)
			GameEvents.hit_confirmed.emit(false)
		bolt.queue_free())


func fire_torpedo() -> void:
	if _torp_cd > 0.0 or torpedoes <= 0:
		return
	torpedoes -= 1
	_torp_cd = 1.15
	AudioDirector.play_sfx("torpedo_fire", -1.5, 0.04)
	if _locked_target != null and is_instance_valid(_locked_target):
		AudioDirector.play_sfx("torpedo_lock", -3.0, 0.02)
		var tgt: Node3D = _locked_target
		var torp := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.45
		sp.height = 0.9
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.65, 0.25)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.56, 0.20)
		mat.emission_energy_multiplier = 5.0
		sp.material = mat
		torp.mesh = sp
		get_tree().current_scene.add_child(torp)
		torp.global_position = global_position + (-global_basis.z * 5.0)
		var tw := torp.create_tween()
		tw.tween_property(torp, "global_position", tgt.global_position, 0.55)
		tw.tween_callback(func() -> void:
			if tgt is AIStarfighter and is_instance_valid(tgt):
				(tgt as AIStarfighter).apply_damage(110.0)
				GameEvents.hit_confirmed.emit(true)
			torp.queue_free())
	else:
		GameEvents.toast_message.emit("Torpedo fired (no target lock)")


func _emit_telemetry() -> void:
	var fwd: Vector3 = -global_basis.z
	var heading_deg: float = fmod(rad_to_deg(atan2(-fwd.x, -fwd.z)) + 360.0, 360.0)
	var pitch_deg: float = rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0)))
	var lead_pt := Vector3.ZERO
	var has_target: bool = (_locked_target != null and is_instance_valid(_locked_target))
	if has_target:
		var tvel: Vector3 = (_locked_target as CharacterBody3D).velocity if _locked_target is CharacterBody3D else Vector3.ZERO
		lead_pt = LeadComputer.compute_lead_point(global_position, 320.0, _locked_target.global_position, tvel)

	flight_telemetry.emit({
		"ship_name": str(ship_spec.get("name", "Starfighter")),
		"speed": velocity.length(),
		"throttle": throttle,
		"boost": boost_fuel,
		"altitude": maxf(0.0, global_position.y + 80.0),
		"hull": hull,
		"max_hull": max_hull,
		"shields": shields,
		"max_shields": max_shields,
		"torpedoes": torpedoes,
		"power_mode": power_router.get_label(),
		"heading_deg": heading_deg,
		"pitch_deg": pitch_deg,
		"sfoils_open": sfoils_open,
		"has_target": has_target,
		"target_node": _locked_target,
		"lead_world_pos": lead_pt,
	})
