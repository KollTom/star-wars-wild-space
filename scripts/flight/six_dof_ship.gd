class_name SixDofShip
extends CharacterBody3D

# 6-DOF Star Wars starfighter & freighter flight controller.
# Upgrades:
#   - Unobstructed 1P Cockpit Camera (layer 3 hides opaque canopy meshes; layer 2 shows crisp corner struts & dash!)
#   - Responsive angular-velocity steering (0.022 base * GameSettings.flight_sensitivity, optional Invert Y & Auto-Bank)
#   - Throttle maneuverability sweet-spot, boost-drift inertial slip, dynamic chase-cam lag & FOV kick, ion trails
#   - Remote-driven mode for co-op passengers & turret gunners riding on a friend's ship!

signal flight_telemetry(data: Dictionary)
signal ship_destroyed()

const BASE_MOUSE_SENS: float = 0.022
const CANOPY_KEYWORDS: PackedStringArray = [
	"Canopy", "CockpitPod", "Viewport", "CockpitDome", "CockpitCone", "CockpitTube", "ForwardDeck", "CustomShipMesh"
]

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
var remote_driven: bool = false

var _model_root: Node3D
var _sfoil_nodes: Array[Node3D] = []
var _sfoil_angle: float = 0.0
var _chase_cam: Camera3D
var _cockpit_cam: Camera3D
var _cockpit_frame: Node3D
var _chase_base_pos := Vector3(0.0, 4.4, 15.5)
var _engine_audio: AudioStreamPlayer
var _trail_fx: GPUParticles3D
var _laser_cd: float = 0.0
var _laser_side: int = 1
var _torp_cd: float = 0.0
var _barrel_timer: float = 0.0
var _barrel_dir: float = 1.0
var _last_tap_q: float = -10.0
var _last_tap_e: float = -10.0
var _clock: float = 0.0
var _locked_target: Node3D

# Smooth angular velocities for snappy yet weighty Star Wars flight feel
var _pitch_input: float = 0.0
var _yaw_input: float = 0.0
var _pitch_vel: float = 0.0
var _yaw_vel: float = 0.0
var _roll_vel: float = 0.0
var _cam_shake: float = 0.0

# Remote interpolation targets (when riding as co-op passenger/gunner)
var _remote_target_pos: Vector3 = Vector3.ZERO
var _remote_target_rot: Quaternion = Quaternion.IDENTITY
var _remote_target_vel: Vector3 = Vector3.ZERO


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
	_chase_cam.cull_mask = (1 << 0) | (1 << 2)  # World + exterior canopy (hides 1P struts on layer 2)
	_chase_cam.position = _chase_base_pos
	add_child(_chase_cam)

	_cockpit_cam = Camera3D.new()
	_cockpit_cam.name = "CockpitCamera"
	_cockpit_cam.fov = 76.0
	_cockpit_cam.near = 0.08
	_cockpit_cam.far = 2200.0
	_cockpit_cam.cull_mask = (1 << 0) | (1 << 1)  # World + nose/wings + 1P struts (HIDES canopy meshes on layer 3!)
	_cockpit_cam.position = Vector3(0.0, 1.05, -0.35)
	add_child(_cockpit_cam)

	_trail_fx = GPUParticles3D.new()
	_trail_fx.name = "EngineTrailFX"
	_trail_fx.position = Vector3(0.0, 0.0, 3.8)
	_trail_fx.amount = 36
	_trail_fx.lifetime = 0.45
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.0, 1.0)
	pm.spread = 8.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 12.0
	pm.gravity = Vector3.ZERO
	_trail_fx.process_material = pm
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(0.18, 0.18, 1.2)
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.albedo_color = Color(0.45, 0.85, 1.0, 0.8)
	tmat.emission_enabled = true
	tmat.emission = Color(0.32, 0.78, 1.0)
	tmat.emission_energy_multiplier = 3.2
	tmesh.material = tmat
	_trail_fx.draw_pass_1 = tmesh
	add_child(_trail_fx)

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
		mi.layers = 1 << 2  # Hide from 1P cockpit camera so player never sits inside solid voxel hull
		_model_root = mi
		add_child(_model_root)
	elif mpath != "" and ResourceLoader.exists(mpath):
		var ps := load(mpath) as PackedScene
		if ps != null:
			_model_root = ps.instantiate() as Node3D
			add_child(_model_root)
			for node in _model_root.find_children("*", "VisualInstance3D", true, false):
				var vi := node as VisualInstance3D
				var nm: String = str(vi.name)
				for kw in CANOPY_KEYWORDS:
					if nm.contains(kw):
						vi.layers = 1 << 2  # Layer 3 = visible in 3P Chase, HIDDEN in 1P Cockpit!
						break
			for node in _model_root.find_children("SFoil_*", "Node3D", true, false):
				if str(node.name).length() == 8:
					_sfoil_nodes.append(node as Node3D)

	_chase_base_pos = Vector3(0.0, float(spec.get("chase_height", 4.4)), float(spec.get("chase_dist", 15.5)))
	if _chase_cam != null:
		_chase_cam.position = _chase_base_pos
	if _cockpit_cam != null:
		_cockpit_cam.position = spec.get("cockpit_pos", Vector3(0.0, 1.05, -0.35))
		_build_cockpit_frame(str(spec.get("cockpit_style", "fighter")))


func _build_cockpit_frame(style: String) -> void:
	if _cockpit_frame != null:
		_cockpit_frame.queue_free()
		_cockpit_frame = null
	if _cockpit_cam == null:
		return

	_cockpit_frame = Node3D.new()
	_cockpit_frame.name = "Cockpit1PFrame"
	_cockpit_cam.add_child(_cockpit_frame)

	var strut_mat := StandardMaterial3D.new()
	strut_mat.albedo_color = Color(0.11, 0.12, 0.14)
	strut_mat.metallic = 0.55
	strut_mat.roughness = 0.45

	var glow_cyan := StandardMaterial3D.new()
	glow_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_cyan.albedo_color = Color(0.28, 0.84, 1.0)

	var glow_amber := StandardMaterial3D.new()
	glow_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_amber.albedo_color = Color(0.95, 0.66, 0.24)

	# Low-profile lower instrument dash (leaves center 80%+ completely unobstructed!)
	_add_frame_box(Vector3(1.18, 0.12, 0.28), Vector3(0.0, -0.44, -0.68), Vector3(14.0, 0.0, 0.0), strut_mat)
	_add_frame_box(Vector3(0.32, 0.025, 0.02), Vector3(-0.24, -0.38, -0.58), Vector3(-16.0, 0.0, 0.0), glow_cyan)
	_add_frame_box(Vector3(0.22, 0.025, 0.02), Vector3(0.26, -0.38, -0.58), Vector3(-16.0, 0.0, 0.0), glow_amber)

	if style == "tie":
		# Classic octagonal TIE corner frame leaving crisp clear center glass
		for sx in [-1.0, 1.0]:
			_add_frame_box(Vector3(0.04, 0.85, 0.04), Vector3(sx * 0.58, 0.05, -0.78), Vector3(0.0, 0.0, sx * 12.0), strut_mat)
			_add_frame_box(Vector3(0.03, 0.52, 0.03), Vector3(sx * 0.36, 0.38, -0.78), Vector3(0.0, 0.0, sx * 52.0), strut_mat)
		_add_frame_box(Vector3(0.68, 0.035, 0.04), Vector3(0.0, 0.48, -0.78), Vector3.ZERO, strut_mat)
	elif style == "freighter":
		# Wide panoramic freighter side pillars + upper brow
		for sx in [-1.0, 1.0]:
			_add_frame_box(Vector3(0.055, 0.92, 0.055), Vector3(sx * 0.72, 0.06, -0.76), Vector3(-8.0, 0.0, sx * 16.0), strut_mat)
		_add_frame_box(Vector3(1.48, 0.05, 0.06), Vector3(0.0, 0.48, -0.74), Vector3.ZERO, strut_mat)
	else:
		# Sleek X-Wing / Starfighter angled canopy side rails
		for sx in [-1.0, 1.0]:
			_add_frame_box(Vector3(0.036, 0.86, 0.036), Vector3(sx * 0.54, 0.06, -0.74), Vector3(-12.0, 0.0, sx * 24.0), strut_mat)
		_add_frame_box(Vector3(0.76, 0.03, 0.04), Vector3(0.0, 0.46, -0.72), Vector3.ZERO, strut_mat)


func _add_frame_box(sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = 1 << 1  # Layer 2 = ONLY visible to CockpitCamera!
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_frame.add_child(mi)


func apply_remote_state(pos: Vector3, rot: Quaternion, vel: Vector3, thr: float, sfoils: bool) -> void:
	_remote_target_pos = pos
	_remote_target_rot = rot
	_remote_target_vel = vel
	throttle = thr
	sfoils_open = sfoils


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
	if _cockpit_frame != null:
		_cockpit_frame.visible = is_cockpit_cam


func trigger_barrel_roll(dir: float) -> void:
	if _barrel_timer > 0.0:
		return
	_barrel_timer = 0.56
	_barrel_dir = signf(dir)
	AudioDirector.play_sfx("jump_whoosh", -3.0, 0.06, 0.85)


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked or remote_driven:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		var sens_mult: float = GameSettings.flight_sensitivity if GameSettings != null else 1.0
		var inv_y: float = -1.0 if (GameSettings != null and GameSettings.flight_invert_y) else 1.0
		_yaw_input = clampf(_yaw_input - mm.screen_relative.x * BASE_MOUSE_SENS * sens_mult, -3.5, 3.5)
		_pitch_input = clampf(_pitch_input - mm.screen_relative.y * BASE_MOUSE_SENS * sens_mult * inv_y, -3.5, 3.5)
		return
	if event.is_action_pressed("camera_toggle"):
		toggle_camera()
	elif event.is_action_pressed("gadget_pulse"):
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
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 3.8)

	var mults: Dictionary = power_router.get_multipliers()
	shields = minf(max_shields, shields + 6.5 * float(mults["shd"]) * delta)

	if remote_driven:
		global_position = global_position.lerp(_remote_target_pos, 1.0 - exp(-10.0 * delta))
		var cur_q: Quaternion = global_basis.get_rotation_quaternion()
		global_basis = Basis(cur_q.slerp(_remote_target_rot, 1.0 - exp(-10.0 * delta)))
		velocity = _remote_target_vel
		_animate_sfoils(delta)
		_pick_lock_target()
		_emit_telemetry()
		return

	var turn_rate: float = float(ship_spec.get("turn_rate", 2.1))
	var boosting: bool = false
	if not controls_locked:
		if Input.is_action_pressed("move_forward"):
			throttle = minf(1.0, throttle + 0.65 * delta)
		if Input.is_action_pressed("move_back"):
			throttle = maxf(-0.18, throttle - 0.65 * delta)

		# Throttle maneuverability sweet-spot (~55% throttle turns 30% tighter!)
		var sweet_spot: float = 1.0 + 0.30 * (1.0 - clampf(absf(throttle - 0.55) / 0.55, 0.0, 1.0))
		var key_yaw: float = Input.get_axis("move_right", "move_left") * 1.15
		var target_yaw: float = (_yaw_input + key_yaw) * turn_rate * sweet_spot
		var target_pitch: float = _pitch_input * turn_rate * sweet_spot

		var target_roll: float = 0.0
		if Input.is_action_pressed("weapon_swap"):
			target_roll += 2.2 * turn_rate
		if Input.is_action_pressed("interact"):
			target_roll -= 2.2 * turn_rate
		elif GameSettings == null or GameSettings.flight_auto_bank:
			target_roll += -_yaw_vel * 0.42  # Cinema auto-bank into turns!

		if _barrel_timer > 0.0:
			_barrel_timer = maxf(0.0, _barrel_timer - delta)
			target_roll = _barrel_dir * 7.2

		var ang_blend: float = 1.0 - exp(-12.0 * delta)
		_yaw_vel = lerpf(_yaw_vel, target_yaw, ang_blend)
		_pitch_vel = lerpf(_pitch_vel, target_pitch, ang_blend)
		_roll_vel = lerpf(_roll_vel, target_roll, ang_blend)

		# Decay accumulated mouse impulse smoothly so flight stays crisp & controllable
		_yaw_input = move_toward(_yaw_input, 0.0, delta * 11.5)
		_pitch_input = move_toward(_pitch_input, 0.0, delta * 11.5)

		rotate_object_local(Vector3.RIGHT, _pitch_vel * delta)
		rotate_object_local(Vector3.UP, _yaw_vel * delta)
		rotate_object_local(Vector3.BACK, _roll_vel * delta)

		boosting = Input.is_action_pressed("sprint") and boost_fuel > 4.0
		if boosting:
			boost_fuel = maxf(0.0, boost_fuel - 24.0 * delta)
			_cam_shake = maxf(_cam_shake, 0.14)
		else:
			boost_fuel = minf(100.0, boost_fuel + 18.0 * float(mults["eng"]) * delta)

		var base_spd: float = float(ship_spec.get("boost_speed", 106.0)) if boosting else float(ship_spec.get("speed", 64.0))
		var target_spd: float = throttle * base_spd * float(mults["eng"])
		var fwd: Vector3 = -global_basis.z
		var vtol_y: float = 0.0
		if Input.is_action_pressed("jump"):
			vtol_y = 20.0
		elif Input.is_action_pressed("crouch"):
			vtol_y = -20.0
		var desired_vel: Vector3 = fwd * target_spd + global_basis.y * vtol_y

		# Inertial boost-drift & sharp turn slip!
		var turning_hard: bool = (absf(_yaw_vel) + absf(_pitch_vel)) > 1.35
		var accel: float = 2.4 if (boosting or turning_hard) else 5.2
		velocity = velocity.lerp(desired_vel, 1.0 - exp(-accel * delta))
		move_and_slide()

		if Input.is_action_pressed("attack_primary") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			fire_laser()

	# Dynamic chase-camera spring offset + FOV kick + micro-shake
	if _chase_cam != null:
		var lag_offset := Vector3(clampf(-_yaw_vel * 0.55, -2.2, 2.2), clampf(_pitch_vel * 0.45, -1.5, 1.5), 1.4 if boosting else 0.0)
		var shake_vec := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * (_cam_shake * 0.35)
		_chase_cam.position = _chase_cam.position.lerp(_chase_base_pos + lag_offset + shake_vec, 1.0 - exp(-8.0 * delta))
		var target_fov: float = 84.0 if boosting else (70.0 + clampf(absf(throttle), 0.0, 1.0) * 4.0)
		_chase_cam.fov = lerpf(_chase_cam.fov, target_fov, 1.0 - exp(-6.0 * delta))

	if _trail_fx != null:
		_trail_fx.emitting = absf(throttle) > 0.12 or boosting

	_animate_sfoils(delta)
	if _engine_audio != null and _engine_audio.playing:
		_engine_audio.pitch_scale = clampf(0.75 + absf(throttle) * 0.65 + (0.22 if boosting else 0.0), 0.7, 1.75)

	_pick_lock_target()
	_emit_telemetry()


func _animate_sfoils(delta: float) -> void:
	var target_sfoil: float = deg_to_rad(16.0) if sfoils_open else 0.0
	_sfoil_angle = move_toward(_sfoil_angle, target_sfoil, delta * 1.4)
	for n in _sfoil_nodes:
		var nm: String = str(n.name)
		var sx: float = -1.0 if nm.contains("L") else 1.0
		var sz: float = 1.0 if nm.contains("T") else -1.0
		n.rotation.z = sx * sz * _sfoil_angle


func _pick_lock_target() -> void:
	var best: Node3D = null
	var best_dot: float = 0.60
	var cam: Camera3D = get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_basis.z if cam != null else -global_basis.z
	var orig: Vector3 = cam.global_position if cam != null else global_position
	for node in get_tree().get_nodes_in_group("enemy_starfighters"):
		var e := node as Node3D
		if e == null or not e.visible:
			continue
		var d_vec: Vector3 = (e.global_position - orig).normalized()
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
	_cam_shake = maxf(_cam_shake, 0.09)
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
	_cam_shake = maxf(_cam_shake, 0.24)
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
