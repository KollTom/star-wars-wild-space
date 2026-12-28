class_name SixDofShip
extends CharacterBody3D

# Seamless 6-DOF Star Wars starfighter & walkable freighter controller.
# Supports ONE unified world:
#   - Parked / unmanned: detailed trimesh hull & cabin colliders enabled (layer 1) so player walks up BoardingRamp into cabin!
#   - Seated in Pilot Seat (landed): stationary at 0 m/s until manual liftoff (Space or W throttle >= 0.22)!
#   - Airborne: fast outer collision sphere, animated ramp closing, responsive angular-velocity flight,
#     throttle sweet-spot, auto-bank, boost-drift, FOV kick, ion trails, and seamless raycast touchdown!
#   - Exits cleanly back into the cabin on walkable ships (even hovering in orbit!), and refuses mid-air exit on fighters!

signal flight_telemetry(data: Dictionary)
signal landed_changed(is_landed: bool)
signal ship_destroyed()
signal pilot_impact_damage(amount: float, lethal: bool)

const BASE_PITCH_SENS: float = 0.0135
const BASE_YAW_SENS: float = 0.0068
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
var throttle: float = 0.0
var boost_fuel: float = 100.0
var sfoils_open: bool = false
var is_cockpit_cam: bool = true
var controls_locked: bool = false
var remote_driven: bool = false
var is_landed: bool = true
var pilot_active: bool = false
var coupled_mode: bool = true
var gear_down: bool = true
var cruise_active: bool = false
var cruise_velocity: Vector3 = Vector3.ZERO
var last_frame_delta: Vector3 = Vector3.ZERO
var bottom_offset: float = 0.0
var _crash_cooldown: float = 0.0
var _aoa_deg: float = 0.0
var _air_density: float = 1.0
var _stall_warning: bool = false
var _atmo_phase: String = "surface"
var _reentry_heat: float = 0.0
var _atmo_veil: float = 0.0
var _gear_hint_shown: bool = false
var _applied_upgrades: Dictionary = {}
var _upgrade_root: Node3D
var _upgrade_spd_mult: float = 1.0
var _upgrade_dmg_mult: float = 1.0
var _base_hull_val: float = 200.0
var _base_shd_val: float = 140.0

var turrets: Array[ShipTurretStation] = []
var _model_root: Node3D
var _boarding_ramp: Node3D
var _ramp_angle: float = 0.0
var _sfoil_nodes: Array[Node3D] = []
var _sfoil_angle: float = 0.0
var _solid_hull_bodies: Array[StaticBody3D] = []
var _outer_col_shape: CollisionShape3D
var _chase_cam: Camera3D
var _cockpit_cam: Camera3D
var _cockpit_frame: Node3D
var _cabin_lights: Node3D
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
var _liftoff_grace: float = 0.0

# Smooth angular velocities for snappy yet weighty Star Wars flight feel
var _pitch_input: float = 0.0
var _yaw_input: float = 0.0
var _pitch_vel: float = 0.0
var _yaw_vel: float = 0.0
var _roll_vel: float = 0.0
var _cam_shake: float = 0.0

# Remote interpolation targets (for co-op passengers/gunners)
var _remote_target_pos: Vector3 = Vector3.ZERO
var _remote_target_rot: Quaternion = Quaternion.IDENTITY
var _remote_target_vel: Vector3 = Vector3.ZERO


func _ready() -> void:
	is_cockpit_cam = GameSettings.prefer_first_person if GameSettings != null else true
	collision_layer = 0
	collision_mask = 1 << 0

	_outer_col_shape = CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 4.0
	_outer_col_shape.shape = sp
	_outer_col_shape.disabled = true
	add_child(_outer_col_shape)

	_chase_cam = Camera3D.new()
	_chase_cam.name = "ChaseCamera"
	_chase_cam.fov = 70.0
	_chase_cam.far = 3200.0
	_chase_cam.cull_mask = (1 << 0) | (1 << 2)
	_chase_cam.position = _chase_base_pos
	_chase_cam.current = false
	add_child(_chase_cam)

	_cockpit_cam = Camera3D.new()
	_cockpit_cam.name = "CockpitCamera"
	_cockpit_cam.fov = 76.0
	_cockpit_cam.near = 0.08
	_cockpit_cam.far = 3200.0
	_cockpit_cam.cull_mask = (1 << 0) | (1 << 1)
	_cockpit_cam.position = Vector3(0.0, 1.55, -4.45)
	_cockpit_cam.current = false
	add_child(_cockpit_cam)

	_trail_fx = GPUParticles3D.new()
	_trail_fx.name = "EngineTrailFX"
	_trail_fx.position = Vector3(0.0, 1.4, 6.2)
	_trail_fx.amount = 36
	_trail_fx.lifetime = 0.45
	_trail_fx.emitting = false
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

	if ship_spec.is_empty():
		load_ship_spec(ShipCatalog.get_spec("xwing"))
	_sync_collision_mode()


func load_ship_spec(spec: Dictionary) -> void:
	ship_spec = spec.duplicate(true)
	max_hull = float(spec.get("hull", 190.0))
	_base_hull_val = max_hull
	hull = max_hull
	max_shields = float(spec.get("shields", 140.0))
	_base_shd_val = max_shields
	shields = max_shields
	_upgrade_spd_mult = 1.0
	_upgrade_dmg_mult = 1.0
	if _upgrade_root != null:
		_upgrade_root.queue_free()
		_upgrade_root = null
	torpedoes = int(spec.get("torpedoes", 6))
	sfoils_open = false
	_sfoil_angle = 0.0
	_sfoil_nodes.clear()
	_solid_hull_bodies.clear()
	_boarding_ramp = null
	bottom_offset = 0.0

	for t in turrets:
		if is_instance_valid(t):
			t.queue_free()
	turrets.clear()

	if _cabin_lights != null:
		_cabin_lights.queue_free()
		_cabin_lights = null
	if _model_root != null:
		_model_root.queue_free()
		_model_root = null

	var ship_id_s: String = str(spec.get("id", ""))
	var is_hollow_yt: bool = (ship_id_s == "yt1300")
	var mpath: String = str(spec.get("model_path", ""))
	var min_y: float = 0.0
	var has_bounds: bool = false

	if spec.has("custom_bp_dict"):
		var bp := VoxelBlueprintData.from_dict(spec["custom_bp_dict"])
		var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
		var root_c := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.name = "CustomShipMesh"
		mi.mesh = mres["mesh"]
		mi.layers = 1 << 2
		root_c.add_child(mi)
		var sb := StaticBody3D.new()
		sb.collision_layer = 1 << 0
		sb.collision_mask = 0
		for cinfo in (VoxelPlateMesher.build_compound_colliders(bp) as Array):
			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = cinfo["size"]
			cs.shape = bshape
			cs.position = cinfo["center"]
			sb.add_child(cs)
		root_c.add_child(sb)
		_solid_hull_bodies.append(sb)
		var b: AABB = mres["bounds"]
		min_y = b.position.y
		has_bounds = true
		_model_root = root_c
		add_child(_model_root)
	elif mpath != "" and ResourceLoader.exists(mpath):
		var ps := load(mpath) as PackedScene
		if ps != null:
			_model_root = ps.instantiate() as Node3D
			add_child(_model_root)
			var inv_root: Transform3D = _model_root.global_transform.affine_inverse()
			for node in _model_root.find_children("*", "VisualInstance3D", true, false):
				var vi := node as VisualInstance3D
				var nm: String = str(vi.name)
				# Hide opaque canopy shells from 1P on compact fighters (keep real hollow YT-1300 window!)
				if not is_hollow_yt:
					for kw in CANOPY_KEYWORDS:
						if nm.contains(kw):
							vi.layers = 1 << 2
							break
				if vi is MeshInstance3D:
					var mi := vi as MeshInstance3D
					if mi.mesh != null:
						var aabb: AABB = mi.get_aabb()
						var to_loc: Transform3D = inv_root * mi.global_transform
						for cx in 2:
							for cy in 2:
								for cz in 2:
									var pt := to_loc * Vector3(
										aabb.position.x + aabb.size.x * float(cx),
										aabb.position.y + aabb.size.y * float(cy),
										aabb.position.z + aabb.size.z * float(cz)
									)
									if not has_bounds or pt.y < min_y:
										min_y = pt.y
										has_bounds = true
						mi.create_trimesh_collision()
						for child in mi.get_children():
							if child is StaticBody3D:
								var sb_g := child as StaticBody3D
								sb_g.collision_layer = 1 << 0
								sb_g.collision_mask = 0
								_solid_hull_bodies.append(sb_g)
			for node in _model_root.find_children("SFoil_*", "Node3D", true, false):
				if str(node.name).length() == 8:
					_sfoil_nodes.append(node as Node3D)
			_boarding_ramp = _model_root.find_child("BoardingRamp", true, false) as Node3D

	bottom_offset = maxf(0.0, -min_y) if has_bounds else 0.0

	# Interior warm/accent lighting & thick solid cabin floor collider travel WITH the ship!
	if is_hollow_yt:
		var floor_sb := StaticBody3D.new()
		floor_sb.name = "CabinFloorBox"
		floor_sb.collision_layer = 1 << 0
		floor_sb.collision_mask = 0
		var floor_cs := CollisionShape3D.new()
		var floor_box := BoxShape3D.new()
		floor_box.size = Vector3(7.8, 0.50, 11.2)
		floor_cs.shape = floor_box
		floor_cs.position = Vector3(0.0, -0.03, 0.0)
		floor_sb.add_child(floor_cs)
		_model_root.add_child(floor_sb)
		_solid_hull_bodies.append(floor_sb)

		_cabin_lights = Node3D.new()
		_cabin_lights.name = "CabinLights"
		add_child(_cabin_lights)
		for lspec in [
			[Vector3(0.0, 2.5, -4.4), Color(0.32, 0.84, 1.0), 1.35, 8.0],
			[Vector3(-1.9, 2.1, -0.8), Color(1.0, 0.72, 0.36), 1.55, 9.0],
			[Vector3(2.6, 1.9, -1.4), Color(0.24, 0.92, 0.66), 1.25, 7.0],
			[Vector3(-2.4, 1.9, 3.2), Color(0.28, 0.84, 1.0), 1.45, 8.0],
			[Vector3(2.6, 2.0, 1.8), Color(1.0, 0.68, 0.28), 1.25, 7.0],
		]:
			var ol := OmniLight3D.new()
			ol.position = lspec[0]
			ol.light_color = lspec[1]
			ol.light_energy = float(lspec[2])
			ol.omni_range = float(lspec[3])
			ol.shadow_enabled = false
			_cabin_lights.add_child(ol)

	# Mount multi-crew turrets defined on this ship
	var tlist: Array = spec.get("turret_seats", [])
	for i in tlist.size():
		var ts := ShipTurretStation.new()
		ts.name = "TurretStation_%d" % i
		add_child(ts)
		ts.configure(i, tlist[i])
		turrets.append(ts)

	_chase_base_pos = Vector3(0.0, float(spec.get("chase_height", 4.4)), float(spec.get("chase_dist", 15.5)))
	if _chase_cam != null:
		_chase_cam.position = _chase_base_pos
	if _cockpit_cam != null:
		_cockpit_cam.position = spec.get("cockpit_pos", Vector3(0.0, 1.22, -0.35))
		_build_cockpit_frame(str(spec.get("cockpit_style", "fighter")), is_hollow_yt)
	_upgrade_root = Node3D.new()
	_upgrade_root.name = "ShipUpgradePods"
	add_child(_upgrade_root)
	if not _applied_upgrades.is_empty():
		apply_modular_upgrades(_applied_upgrades)
	_sync_collision_mode()


func apply_modular_upgrades(upgrades: Dictionary) -> void:
	_applied_upgrades = upgrades.duplicate(true)
	if _upgrade_root != null:
		for ch in _upgrade_root.get_children():
			ch.queue_free()
	_upgrade_spd_mult = 1.0
	_upgrade_dmg_mult = 1.0
	max_hull = _base_hull_val
	max_shields = _base_shd_val

	var thr_id: String = str(upgrades.get("thrusters", "std"))
	if thr_id != "std" and thr_id != "":
		_upgrade_spd_mult = 1.28 if thr_id == "vector_boosters" else 1.15
		if _upgrade_root != null:
			var tm := StandardMaterial3D.new()
			tm.albedo_color = Color(0.28, 0.86, 1.0)
			tm.emission_enabled = true
			tm.emission = Color(0.24, 0.82, 1.0)
			tm.emission_energy_multiplier = 2.5
			for sx in [-2.2, 2.2]:
				var pod := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.28
				cm.bottom_radius = 0.34
				cm.height = 1.6
				cm.material = tm
				pod.mesh = cm
				pod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				pod.position = Vector3(sx, 0.3, 3.2)
				_upgrade_root.add_child(pod)

	var wep_id: String = str(upgrades.get("weapons", "std"))
	if wep_id == "heavy_quad":
		_upgrade_dmg_mult = 1.38
	elif wep_id == "torpedo_pods":
		torpedoes = maxi(torpedoes, 12)

	var util_id: String = str(upgrades.get("utility", "std"))
	if util_id == "shield_dome":
		max_shields = _base_shd_val * 1.45
	elif util_id == "dorsal_turret" and turrets.is_empty():
		var ts := ShipTurretStation.new()
		ts.name = "UpgradeDorsalTurret"
		add_child(ts)
		ts.configure(0, {"label": "Upgraded Dorsal Turret", "pos": Vector3(0.0, 2.15, 0.0), "dir": 1})
		turrets.append(ts)

	var hull_id: String = str(upgrades.get("hull", "std"))
	if hull_id == "beskar_plate":
		max_hull = _base_hull_val * 1.42
	hull = minf(hull + maxf(0.0, max_hull - _base_hull_val), max_hull)
	shields = max_shields


func toggle_coupled_mode() -> bool:
	coupled_mode = not coupled_mode
	GameEvents.toast_message.emit("Flight Assist: COUPLED (Stabilized)" if coupled_mode else "Flight Assist: DECOUPLED (Newtonian Drift)")
	return coupled_mode


func toggle_landing_gear() -> bool:
	if is_landed:
		gear_down = true
		return true
	gear_down = not gear_down
	AudioDirector.play_sfx("sfoil_actuate", -4.0, 0.04, 0.8)
	GameEvents.toast_message.emit("Landing gear deployed — VTOL hover assist" if gear_down else "Landing gear retracted — aero flight")
	return gear_down


func _build_cockpit_frame(style: String, is_hollow_yt: bool) -> void:
	if _cockpit_frame != null:
		_cockpit_frame.queue_free()
		_cockpit_frame = null
	if _cockpit_cam == null or is_hollow_yt:
		# Hollow YT-1300 uses its REAL modeled cabin window, struts & console!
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

	_add_frame_box(Vector3(1.18, 0.12, 0.28), Vector3(0.0, -0.44, -0.68), Vector3(14.0, 0.0, 0.0), strut_mat)
	_add_frame_box(Vector3(0.32, 0.025, 0.02), Vector3(-0.24, -0.38, -0.58), Vector3(-16.0, 0.0, 0.0), glow_cyan)
	_add_frame_box(Vector3(0.22, 0.025, 0.02), Vector3(0.26, -0.38, -0.58), Vector3(-16.0, 0.0, 0.0), glow_amber)

	if style == "tie":
		for sx in [-1.0, 1.0]:
			_add_frame_box(Vector3(0.04, 0.85, 0.04), Vector3(sx * 0.58, 0.05, -0.78), Vector3(0.0, 0.0, sx * 12.0), strut_mat)
			_add_frame_box(Vector3(0.03, 0.52, 0.03), Vector3(sx * 0.36, 0.38, -0.78), Vector3(0.0, 0.0, sx * 52.0), strut_mat)
		_add_frame_box(Vector3(0.68, 0.035, 0.04), Vector3(0.0, 0.48, -0.78), Vector3.ZERO, strut_mat)
	elif style == "freighter":
		for sx in [-1.0, 1.0]:
			_add_frame_box(Vector3(0.055, 0.92, 0.055), Vector3(sx * 0.72, 0.06, -0.76), Vector3(-8.0, 0.0, sx * 16.0), strut_mat)
		_add_frame_box(Vector3(1.48, 0.05, 0.06), Vector3(0.0, 0.48, -0.74), Vector3.ZERO, strut_mat)
	else:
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
	mi.layers = 1 << 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cockpit_frame.add_child(mi)


func _sync_collision_mode() -> void:
	var use_flight_col: bool = pilot_active
	if _outer_col_shape != null:
		_outer_col_shape.disabled = not use_flight_col
	collision_layer = (1 << 1) if use_flight_col else 0
	for sb in _solid_hull_bodies:
		if is_instance_valid(sb):
			sb.collision_layer = 0 if use_flight_col else (1 << 0)


func enter_pilot_seat() -> void:
	pilot_active = true
	controls_locked = false
	if cruise_active:
		velocity = cruise_velocity
		cruise_active = false
	_pitch_input = 0.0
	_yaw_input = 0.0
	_pitch_vel = 0.0
	_yaw_vel = 0.0
	_roll_vel = 0.0
	_sync_collision_mode()
	sync_camera_preference()
	if _engine_audio != null and _engine_audio.stream != null and not _engine_audio.playing and not DisplayServer.get_name().begins_with("headless"):
		_engine_audio.play()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if is_landed:
		GameEvents.toast_message.emit("Systems ready — hold Space or W to lift off")


func exit_pilot_seat() -> Dictionary:
	var is_walkable: bool = bool(ship_spec.get("walkable", false))
	if not is_walkable and not is_landed:
		return {"ok": false, "reason": "Land ship before exiting fighter cockpit", "exit_pos": global_position}
	pilot_active = false
	controls_locked = false
	_pitch_input = 0.0
	_yaw_input = 0.0
	_pitch_vel = 0.0
	_yaw_vel = 0.0
	_roll_vel = 0.0
	if is_landed:
		velocity = Vector3.ZERO
		throttle = 0.0
		cruise_active = false
		cruise_velocity = Vector3.ZERO
	elif is_walkable:
		cruise_active = true
		if velocity.length() >= 8.0:
			cruise_velocity = velocity
		else:
			var spd: float = maxf(14.0, throttle * float(ship_spec.get("speed", 52.0)))
			cruise_velocity = -global_basis.z * spd
		var keep_yaw: float = rotation.y
		rotation = Vector3(0.0, keep_yaw, 0.0)
	_sync_collision_mode()
	if _cockpit_cam != null:
		_cockpit_cam.current = false
	if _chase_cam != null:
		_chase_cam.current = false
	if _cockpit_frame != null:
		_cockpit_frame.visible = false
	var local_exit: Vector3 = Vector3(0.0, 0.48, -2.35) if is_walkable else Vector3(-4.2, 0.5, 0.5)
	return {"ok": true, "reason": "", "exit_pos": global_transform * local_exit}


func sync_camera_preference() -> void:
	is_cockpit_cam = GameSettings.prefer_first_person if GameSettings != null else true
	if pilot_active:
		_apply_camera_mode()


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
	if GameSettings != null:
		GameSettings.prefer_first_person = is_cockpit_cam
		GameSettings.save_settings()
	_apply_camera_mode()


func _apply_camera_mode() -> void:
	if _cockpit_cam != null:
		_cockpit_cam.current = pilot_active and is_cockpit_cam
	if _chase_cam != null:
		_chase_cam.current = pilot_active and not is_cockpit_cam
	if _cockpit_frame != null:
		_cockpit_frame.visible = pilot_active and is_cockpit_cam


func trigger_barrel_roll(dir: float) -> void:
	if _barrel_timer > 0.0 or is_landed:
		return
	_barrel_timer = 0.56
	_barrel_dir = signf(dir)
	AudioDirector.play_sfx("jump_whoosh", -3.0, 0.06, 0.85)


func _unhandled_input(event: InputEvent) -> void:
	if not pilot_active or controls_locked or remote_driven:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if not get_tree().paused and not DisplayServer.get_name().begins_with("headless") and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_landed:
		var mm := event as InputEventMouseMotion
		var sens_mult: float = GameSettings.flight_sensitivity if GameSettings != null else 0.65
		var inv_y: float = -1.0 if (GameSettings != null and GameSettings.flight_invert_y) else 1.0
		_yaw_input = clampf(_yaw_input - mm.screen_relative.x * BASE_YAW_SENS * sens_mult, -2.2, 2.2)
		_pitch_input = clampf(_pitch_input - mm.screen_relative.y * BASE_PITCH_SENS * sens_mult * inv_y, -2.2, 2.2)
		return
	if event.is_action_pressed("camera_toggle"):
		toggle_camera()
	elif event.is_action_pressed("grapple"):
		toggle_landing_gear()
	elif event.is_action_pressed("gadget_cloak"):
		toggle_coupled_mode()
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
	elif event.is_action_pressed("attack_primary") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_landed:
		fire_laser()
	elif event.is_action_pressed("block_deflect") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not is_landed:
		fire_torpedo()


func get_active_camera() -> Camera3D:
	return _cockpit_cam if is_cockpit_cam else _chase_cam


func trigger_liftoff() -> void:
	if not is_landed:
		return
	is_landed = false
	_liftoff_grace = 0.85
	gear_down = true
	velocity.y = 11.5
	throttle = maxf(throttle, 0.28)
	AudioDirector.play_sfx("jump_whoosh", -2.0, 0.04, 0.65)
	if _engine_audio != null and _engine_audio.stream != null and not _engine_audio.playing and not DisplayServer.get_name().begins_with("headless"):
		_engine_audio.play()
	landed_changed.emit(false)
	GameEvents.toast_message.emit("Liftoff — climb high for orbit or fly across Kessara")


func _check_touchdown() -> void:
	if _liftoff_grace > 0.0 or is_landed or not pilot_active:
		return
	var alt_est: float = maxf(0.0, global_position.y - bottom_offset)
	if alt_est > 55.0 and gear_down and velocity.y > 6.0:
		gear_down = false
		if not _gear_hint_shown:
			_gear_hint_shown = true
			GameEvents.toast_message.emit("Gear auto-retracted — press G to deploy for landing")

	# 3-Point downward raycast landing gear suspension probe (nose, left main, right main)
	var space := get_world_3d().direct_space_state
	var ray_len: float = bottom_offset + 2.35
	var hits: int = 0
	var max_hit_y: float = -9999.0
	for pt in [Vector3(0.0, 0.6, -2.4), Vector3(-2.1, 0.6, 1.4), Vector3(2.1, 0.6, 1.4)]:
		var orig: Vector3 = global_transform * pt
		var q := PhysicsRayQueryParameters3D.create(orig, orig + Vector3(0.0, -ray_len, 0.0))
		q.collision_mask = 1 << 0
		q.exclude = [get_rid()]
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			hits += 1
			max_hit_y = maxf(max_hit_y, (hit["position"] as Vector3).y)
	if hits == 0:
		return

	var clearance: float = global_position.y - bottom_offset - max_hit_y
	var vsi: float = velocity.y
	var bank_deg: float = absf(rad_to_deg(rotation.z))
	var pitch_deg: float = absf(rad_to_deg(rotation.x))

	# Gear-down precision spring-damper cushion near ground
	if gear_down and clearance < 1.35 and vsi < 2.0:
		if vsi < -12.0 or bank_deg > 28.0 or pitch_deg > 28.0:
			apply_crash_impact(Vector3.UP, Vector3(global_position.x, max_hit_y, global_position.z), maxf(absf(vsi) * 1.45, velocity.length() * 0.65), velocity)
			return
		var comp: float = clampf(1.35 - clearance, 0.0, 1.35)
		velocity.y += comp * 18.0 * 0.016
		velocity.x *= 0.88
		velocity.z *= 0.88
		if clearance <= 0.35 and absf(vsi) <= 8.5 and (throttle <= 0.25 or Input.is_action_pressed("crouch")):
			var keep_yaw: float = rotation.y
			rotation = Vector3(0.0, keep_yaw, 0.0)
			global_position.y = max_hit_y + bottom_offset + 0.02
			velocity = Vector3.ZERO
			throttle = 0.0
			_pitch_vel = 0.0
			_yaw_vel = 0.0
			_roll_vel = 0.0
			is_landed = true
			landed_changed.emit(true)
			AudioDirector.play_sfx("footstep_sand", -2.0, 0.05, 0.55)
			GameEvents.toast_message.emit("Smooth touchdown — press F to exit seat")
	elif not gear_down and clearance <= 0.25 and vsi < -4.0:
		# Gear-up belly slam triggers real crash physics!
		apply_crash_impact(Vector3.UP, Vector3(global_position.x, max_hit_y, global_position.z), maxf(absf(vsi) * 1.8, velocity.length() * 0.72), velocity)


func _physics_process(delta: float) -> void:
	_clock += delta
	last_frame_delta = Vector3.ZERO
	if _crash_cooldown > 0.0:
		_crash_cooldown = maxf(0.0, _crash_cooldown - delta)
	if _liftoff_grace > 0.0:
		_liftoff_grace = maxf(0.0, _liftoff_grace - delta)
	if _laser_cd > 0.0:
		_laser_cd = maxf(0.0, _laser_cd - delta)
	if _torp_cd > 0.0:
		_torp_cd = maxf(0.0, _torp_cd - delta)
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 3.8)

	# Animate rear boarding ramp smoothly (open when landed, closed in flight)
	if _boarding_ramp != null:
		var target_ramp: float = 0.0 if is_landed else deg_to_rad(-58.0)
		_ramp_angle = move_toward(_ramp_angle, target_ramp, delta * 1.45)
		_boarding_ramp.rotation.x = _ramp_angle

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

	if not pilot_active:
		# Autopilot cruise keeps moving smoothly along heading while player walks inside cabin!
		if cruise_active and not is_landed and cruise_velocity.length_squared() > 0.01:
			var prev_pos: Vector3 = global_position
			var motion: Vector3 = cruise_velocity * delta
			var blocked: bool = false
			if _outer_col_shape != null and _outer_col_shape.shape != null:
				var params := PhysicsTestMotionParameters3D.new()
				params.from = global_transform
				params.motion = motion
				var excl: Array[RID] = [get_rid()]
				for sb in _solid_hull_bodies:
					if is_instance_valid(sb):
						excl.append(sb.get_rid())
				params.exclude_bodies = excl
				var res := PhysicsTestMotionResult3D.new()
				if PhysicsServer3D.body_test_motion(get_rid(), params, res):
					blocked = true
					var impact_spd: float = maxf(0.0, -cruise_velocity.dot(res.get_collision_normal()))
					if impact_spd >= 8.0:
						apply_crash_impact(res.get_collision_normal(), res.get_collision_point(), impact_spd)
					cruise_active = false
					cruise_velocity = Vector3.ZERO
			if not blocked:
				global_position += motion
			last_frame_delta = global_position - prev_pos
		if _trail_fx != null:
			_trail_fx.emitting = not is_landed
		_animate_sfoils(delta)
		return

	var turn_rate: float = float(ship_spec.get("turn_rate", 2.1))
	var boosting: bool = false
	if not controls_locked:
		if is_landed:
			if Input.is_action_pressed("move_forward"):
				throttle = minf(1.0, throttle + 0.55 * delta)
			else:
				throttle = maxf(0.0, throttle - 0.55 * delta)
			if Input.is_action_pressed("jump") or throttle >= 0.22:
				trigger_liftoff()
			else:
				velocity = Vector3.ZERO
		else:
			if Input.is_action_pressed("move_forward"):
				throttle = minf(1.0, throttle + 0.65 * delta)
			if Input.is_action_pressed("move_back"):
				throttle = maxf(-0.18, throttle - 0.65 * delta)

			var sweet_spot: float = 1.0 + 0.30 * (1.0 - clampf(absf(throttle - 0.55) / 0.55, 0.0, 1.0))
			var key_yaw: float = Input.get_axis("move_right", "move_left") * 0.75
			var target_yaw: float = (_yaw_input + key_yaw) * turn_rate * sweet_spot
			var target_pitch: float = _pitch_input * turn_rate * sweet_spot

			var target_roll: float = 0.0
			if Input.is_action_pressed("weapon_swap"):
				target_roll += 2.2 * turn_rate
			if Input.is_action_pressed("interact"):
				target_roll -= 2.2 * turn_rate
			elif GameSettings == null or GameSettings.flight_auto_bank:
				target_roll += -_yaw_vel * 0.24

			if _barrel_timer > 0.0:
				_barrel_timer = maxf(0.0, _barrel_timer - delta)
				target_roll = _barrel_dir * 7.2

			var ang_blend: float = 1.0 - exp(-12.0 * delta)
			_yaw_vel = lerpf(_yaw_vel, target_yaw, ang_blend)
			_pitch_vel = lerpf(_pitch_vel, target_pitch, ang_blend)
			_roll_vel = lerpf(_roll_vel, target_roll, ang_blend)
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

			var base_spd: float = (float(ship_spec.get("boost_speed", 106.0)) if boosting else float(ship_spec.get("speed", 64.0))) * _upgrade_spd_mult
			if gear_down and maxf(0.0, global_position.y - bottom_offset) < 28.0:
				base_spd = minf(base_spd, 24.0)
			var target_spd: float = throttle * base_spd * float(mults["eng"])
			var fwd: Vector3 = -global_basis.z
			var up_b: Vector3 = global_basis.y
			var spd_now: float = velocity.length()

			# Atmosphere density, real AoA, Lift, Induced Drag & Re-entry Turbulence!
			var alt_agl: float = maxf(0.0, global_position.y - bottom_offset)
			_air_density = clampf(1.0 - smoothstep(40.0, 340.0, alt_agl), 0.0, 1.0)
			if alt_agl > 350.0:
				_atmo_phase = "orbit"
			elif alt_agl > 150.0:
				_atmo_phase = "reentry" if velocity.y < -8.0 else "exit"
			else:
				_atmo_phase = "surface"

			var veil_band: float = 1.0 - clampf(absf(alt_agl - 260.0) / 105.0, 0.0, 1.0)
			_atmo_veil = smoothstep(0.0, 1.0, veil_band)
			_reentry_heat = clampf(veil_band * clampf(-velocity.y / 28.0, 0.0, 1.0), 0.0, 1.0) if _atmo_phase == "reentry" else 0.0
			if _atmo_veil > 0.15:
				_cam_shake = maxf(_cam_shake, _atmo_veil * (0.28 + _reentry_heat * 0.42))

			var vtol_y: float = 0.0
			if Input.is_action_pressed("jump"):
				vtol_y = 28.0
			elif Input.is_action_pressed("crouch"):
				vtol_y = -24.0

			if coupled_mode:
				var desired_vel: Vector3 = fwd * target_spd + Vector3(0.0, vtol_y, 0.0)
				var turning_hard: bool = (absf(_yaw_vel) + absf(_pitch_vel)) > 1.35
				var accel: float = (2.1 if (boosting or turning_hard) else 4.8) * (0.85 + _air_density * 0.35)
				velocity = velocity.lerp(desired_vel, 1.0 - exp(-accel * delta))
			else:
				# Decoupled Newtonian 6-DOF: thrust adds force along nose without erasing drift!
				velocity += (fwd * (throttle * 44.0 * float(mults["eng"])) + Vector3(0.0, vtol_y * 1.15, 0.0)) * delta
				if boosting:
					velocity += fwd * 36.0 * delta
				var drag_k: float = 0.18 + _air_density * 0.22
				velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-drag_k * delta))
				if velocity.length() > base_spd * 1.45:
					velocity = velocity.normalized() * (base_spd * 1.45)

			# Real aerodynamic Angle of Attack, Lift, Induced Drag & Pre-Stall Buffet!
			_stall_warning = false
			if spd_now > 2.0:
				var air_dir: Vector3 = velocity / spd_now
				_aoa_deg = rad_to_deg(asin(clampf(-air_dir.dot(up_b), -1.0, 1.0)))
				if _air_density > 0.15 and not gear_down:
					var aoa_rad: float = deg_to_rad(_aoa_deg)
					var stalled: bool = absf(_aoa_deg) > 19.0 and spd_now < 20.0
					_stall_warning = stalled
					var cl: float = clampf(aoa_rad * 2.1, -1.2, 1.2) * (0.35 if stalled else 1.0)
					var cd: float = 0.018 + 0.055 * cl * cl
					var q_dyn: float = 0.5 * _air_density * spd_now * spd_now * 0.0022
					var lift_dir: Vector3 = air_dir.cross(global_basis.x).normalized()
					velocity += (lift_dir * (q_dyn * cl) - air_dir * (q_dyn * cd)) * delta
					if stalled:
						_cam_shake = maxf(_cam_shake, 0.32)
						rotate_object_local(Vector3.RIGHT, -0.35 * delta)
					# Light atmospheric gravity pull counteracted naturally by speed/lift or VTOL gear
					velocity.y -= 6.5 * _air_density * delta * (0.2 if absf(vtol_y) > 0.1 else 1.0)
			else:
				_aoa_deg = 0.0

			var pre_vel: Vector3 = velocity
			move_and_slide()
			for ci in get_slide_collision_count():
				var col: KinematicCollision3D = get_slide_collision(ci)
				var cn: Vector3 = col.get_normal()
				var impact_spd: float = maxf(0.0, -pre_vel.dot(cn))
				var is_soft_ground: bool = (gear_down and cn.y > 0.65 and impact_spd < 10.5 and throttle <= 0.25)
				if is_soft_ground:
					continue
				if _crash_cooldown <= 0.0 and (impact_spd >= 11.5 or (cn.y < 0.65 and impact_spd >= 8.5)):
					apply_crash_impact(cn, col.get_position(), impact_spd, pre_vel)
					break
			_check_touchdown()

			if Input.is_action_pressed("attack_primary") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				fire_laser()

	if _chase_cam != null:
		var lag_offset := Vector3(clampf(-_yaw_vel * 0.55, -2.2, 2.2), clampf(_pitch_vel * 0.45, -1.5, 1.5), 1.4 if boosting else 0.0)
		var shake_vec := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * (_cam_shake * 0.35)
		_chase_cam.position = _chase_cam.position.lerp(_chase_base_pos + lag_offset + shake_vec, 1.0 - exp(-8.0 * delta))
		var target_fov: float = 84.0 if boosting else (70.0 + clampf(absf(throttle), 0.0, 1.0) * 4.0)
		_chase_cam.fov = lerpf(_chase_cam.fov, target_fov, 1.0 - exp(-6.0 * delta))

	if _trail_fx != null:
		_trail_fx.emitting = (not is_landed) and (absf(throttle) > 0.10 or boosting)

	_animate_sfoils(delta)
	if _engine_audio != null and _engine_audio.playing:
		_engine_audio.pitch_scale = clampf(0.68 + absf(throttle) * 0.72 + (0.22 if boosting else 0.0), 0.65, 1.75)

	_pick_lock_target()
	_emit_telemetry()


func apply_crash_impact(col_normal: Vector3, hit_pos: Vector3, impact_speed: float, pre_vel: Vector3 = Vector3.ZERO) -> float:
	_crash_cooldown = 0.45
	var n: Vector3 = col_normal.normalized() if col_normal.length_squared() > 0.001 else Vector3.UP
	var in_vel: Vector3 = pre_vel if pre_vel.length_squared() > 0.01 else velocity
	velocity = in_vel.bounce(n) * 0.42 + n * 5.5
	throttle *= 0.35
	_pitch_vel += randf_range(-1.8, 1.8)
	_yaw_vel += randf_range(-1.6, 1.6)
	_roll_vel += randf_range(-2.6, 2.6)
	_cam_shake = clampf(impact_speed / 32.0, 0.38, 1.0)

	var raw_dmg: float = clampf((impact_speed - 8.0) * 2.6, 8.0, 180.0)
	var shd_abs: float = minf(shields, raw_dmg)
	shields -= shd_abs
	var hull_dmg: float = raw_dmg - shd_abs
	hull = maxf(0.0, hull - hull_dmg)
	var sev: String = VehicleCrashFX.compute_severity(impact_speed, true, hull)
	var p_dmg: float = VehicleCrashFX.compute_pilot_damage(impact_speed, true, hull)

	if is_inside_tree():
		var parent_node: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else (get_tree().root if get_tree() != null else null)
		if parent_node != null:
			VehicleCrashFX.spawn_impact_vfx(parent_node, hit_pos, sev)
	if sev == "hard" or hull < max_hull * 0.50:
		VehicleCrashFX.attach_fire_plume(self, Vector3(0.0, 1.4, 1.2))
	AudioDirector.play_sfx("ship_explosion", -3.0 if sev != "catastrophic" else 0.0, 0.08)
	GameEvents.toast_message.emit("Hull impact! -%d (%s)" % [int(round(raw_dmg)), sev.to_upper()])

	if p_dmg > 0.0:
		pilot_impact_damage.emit(p_dmg, sev == "catastrophic")
	if sev == "catastrophic" or hull <= 0.0:
		cruise_active = false
		cruise_velocity = Vector3.ZERO
		velocity = Vector3.ZERO
		ship_destroyed.emit()
	return raw_dmg


func _spawn_crash_burst(hit_pos: Vector3, large: bool) -> void:
	var burst := GPUParticles3D.new()
	burst.top_level = true
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 36 if large else 18
	burst.lifetime = 0.55 if large else 0.38
	var pm := ParticleProcessMaterial.new()
	pm.spread = 180.0
	pm.initial_velocity_min = 6.0
	pm.initial_velocity_max = 18.0 if large else 12.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	burst.process_material = pm
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.28, 0.28) if large else Vector3(0.16, 0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.62, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.12)
	mat.emission_energy_multiplier = 4.5
	bm.material = mat
	burst.draw_pass_1 = bm
	var parent_node: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else (get_tree().root if get_tree() != null else null)
	if parent_node == null:
		burst.free()
		return
	parent_node.add_child(burst)
	burst.global_position = hit_pos
	burst.emitting = true
	get_tree().create_timer(0.85).timeout.connect(func() -> void:
		if is_instance_valid(burst):
			burst.queue_free())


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
	var dmg: float = float(ship_spec.get("laser_damage", 24.0)) * float(mults["wep"]) * _upgrade_dmg_mult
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
		if (rel - dir * proj).length() <= 7.8:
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

	var fp_world: Vector3 = global_position + (velocity.normalized() * 200.0 if velocity.length() > 1.5 else fwd * 200.0)
	flight_telemetry.emit({
		"ship_name": str(ship_spec.get("name", "Starfighter")),
		"speed": velocity.length(),
		"throttle": throttle,
		"boost": boost_fuel,
		"altitude": maxf(0.0, global_position.y - bottom_offset),
		"vsi": velocity.y,
		"aoa_deg": _aoa_deg,
		"air_density": _air_density,
		"coupled_mode": coupled_mode,
		"gear_down": gear_down,
		"stall_warning": _stall_warning,
		"atmo_phase": _atmo_phase,
		"atmo_veil": _atmo_veil,
		"reentry_heat": _reentry_heat,
		"flight_path_world_pos": fp_world,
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
