class_name OrbitArena
extends Node3D

# 6-DOF Orbital Dogfight Arena hosting the Unified Wild Space Sector
# (Kessara, Ignis Prime, Virelia & DS-1 Battle Station in one continuous 22km+ sector),
# floating-origin recentering, Rare Space Encounters, Vintage Vector FlightHUD,
# Galactic Astrogation Map, 2.2s Hyperspace Jumps, and Multi-Crew Co-op Turret Stations.

const SHIP_SCENE := preload("res://scenes/ships/player_ship.tscn")
const HUD_SCENE := preload("res://scenes/flight/flight_hud.tscn")

var current_planet: String = "kessara"
var _ship: SixDofShip
var _hud: FlightHUD
var _sector: UnifiedSpaceSector
var _encounter_mgr: SpaceEncounterManager
var _sun: DirectionalLight3D
var _jumping: bool = false
var _turrets: Array[ShipTurretStation] = []
var _ties: Array[AIStarfighter] = []
var _active_turret_idx: int = -1  # -1 = pilot seat
var _net_sync_timer: float = 0.0
var _ship_id: String = "xwing"


func _ready() -> void:
	_setup_space_env()
	_setup_unified_sector()
	_spawn_player_ship()
	_spawn_tie_squadron()
	_wire_coop_ship_sync()
	GameSettings.capture_mouse_if_focused()


func _setup_space_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.018, 0.032)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.44, 0.58)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.62
	env.glow_bloom = 0.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-28.0, -45.0, 0.0)
	_sun.light_energy = 2.6
	_sun.shadow_enabled = true
	add_child(_sun)


func _setup_unified_sector() -> void:
	_sector = UnifiedSpaceSector.new()
	_sector.name = "UnifiedSpaceSector"
	add_child(_sector)
	_sector.build_sector(current_planet, Vector3.ZERO, false)

	_encounter_mgr = SpaceEncounterManager.new()
	_encounter_mgr.name = "SpaceEncounterManager"
	add_child(_encounter_mgr)

	_apply_body_theme(current_planet)


func _apply_body_theme(body_id: String) -> void:
	current_planet = body_id if UnifiedSpaceSector.SECTOR_BODIES.has(body_id) else "kessara"
	var spec: Dictionary = UnifiedSpaceSector.SECTOR_BODIES[current_planet]
	if _sun != null:
		_sun.light_color = spec["sun_color"]
	if _hud != null:
		_hud.set_planet_label(str(spec["name"]), current_planet)


func _spawn_player_ship() -> void:
	_ship = SHIP_SCENE.instantiate() as SixDofShip
	_ship.name = "PlayerShip"
	_ship.position = Vector3.ZERO
	add_child(_ship)

	_ship_id = str(HolonetNet.active_hero.get("equipped_ship", "xwing")) if HolonetNet != null else "xwing"
	var chosen_spec: Dictionary = ShipCatalog.get_spec("xwing")
	if _ship_id.begins_with("custom:") and HolonetNet != null:
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if "custom:" + str(d.get("blueprint_id", "")) == _ship_id:
				chosen_spec = ShipCatalog.from_custom_blueprint(d)
				break
	else:
		chosen_spec = ShipCatalog.get_spec(_ship_id)
	_ship.load_ship_spec(chosen_spec)

	# Mount multi-crew turrets defined on this ship
	_turrets.clear()
	var tlist: Array = chosen_spec.get("turret_seats", [])
	for i in tlist.size():
		var ts := ShipTurretStation.new()
		ts.name = "TurretStation_%d" % i
		_ship.add_child(ts)
		ts.configure(i, tlist[i])
		ts.turret_fired.connect(_on_turret_fired)
		_turrets.append(ts)

	_hud = HUD_SCENE.instantiate() as FlightHUD
	_hud.name = "FlightHUD"
	add_child(_hud)
	_hud.bind_ship(_ship)
	_apply_body_theme(current_planet)
	_hud.jump_planet_requested.connect(_on_jump_planet)
	_hud.main_menu_requested.connect(_on_main_menu)

	# Honor seat selection launched from WalkableShipInterior
	if HolonetNet != null and HolonetNet.pending_orbit_seat_kind == "turret" and not _turrets.is_empty():
		var tidx: int = clampi(HolonetNet.pending_orbit_turret_idx, 0, _turrets.size() - 1)
		_enter_turret_seat(tidx)
		HolonetNet.pending_orbit_seat_kind = "pilot"
		HolonetNet.pending_orbit_turret_idx = -1
	else:
		_enter_pilot_seat()


func _enter_pilot_seat() -> void:
	_active_turret_idx = -1
	for t in _turrets:
		t.set_active(false)
	if _ship != null:
		_ship.controls_locked = false
		_ship.is_landed = false
		_ship.enter_pilot_seat()
	if _hud != null:
		_hud.set_camera_override(null)
		_hud.set_seat_mode(false)
	if HolonetNet != null and HolonetNet.is_online_coop():
		HolonetNet.request_claim_ship_seat(_ship_id, "pilot", -1)


func _enter_turret_seat(idx: int) -> void:
	if idx < 0 or idx >= _turrets.size():
		return
	_active_turret_idx = idx
	if _ship != null:
		_ship.controls_locked = true
	for i in _turrets.size():
		_turrets[i].set_active(i == idx)
	var active_t: ShipTurretStation = _turrets[idx]
	if _hud != null:
		_hud.set_camera_override(active_t.get_camera())
		_hud.set_seat_mode(true, active_t.seat_label)
	if HolonetNet != null and HolonetNet.is_online_coop():
		HolonetNet.request_claim_ship_seat(_ship_id, "turret", idx)


func _cycle_seat() -> void:
	if _turrets.is_empty():
		return
	if _active_turret_idx == -1:
		_enter_turret_seat(0)
	elif _active_turret_idx + 1 < _turrets.size():
		_enter_turret_seat(_active_turret_idx + 1)
	else:
		_enter_pilot_seat()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_C:
		if not _turrets.is_empty():
			_cycle_seat()


func _on_turret_fired(seat_idx: int, origin: Vector3, dir: Vector3) -> void:
	if HolonetNet != null and HolonetNet.is_online_coop():
		HolonetNet.send_turret_fire(seat_idx, origin, dir)


func _wire_coop_ship_sync() -> void:
	if HolonetNet == null or not HolonetNet.is_online_coop():
		return
	HolonetNet.ship_state_received.connect(_on_remote_ship_state)
	HolonetNet.turret_aim_received.connect(_on_remote_turret_aim)
	HolonetNet.turret_fire_received.connect(_on_remote_turret_fire)


func _on_remote_ship_state(pos: Vector3, rot: Quaternion, vel: Vector3, thr: float, sfoils: bool) -> void:
	if _ship != null and _active_turret_idx != -1:
		_ship.remote_driven = true
		_ship.apply_remote_state(pos, rot, vel, thr, sfoils)


func _on_remote_turret_aim(_peer_id: int, seat_idx: int, yaw: float, pitch: float) -> void:
	if seat_idx >= 0 and seat_idx < _turrets.size() and seat_idx != _active_turret_idx:
		_turrets[seat_idx].apply_remote_aim(yaw, pitch)


func _on_remote_turret_fire(_peer_id: int, seat_idx: int, origin: Vector3, dir: Vector3) -> void:
	if seat_idx >= 0 and seat_idx < _turrets.size() and seat_idx != _active_turret_idx:
		_turrets[seat_idx].spawn_visual_bolt(origin, dir, false)


func _physics_process(delta: float) -> void:
	if _sector != null and _ship != null:
		var dyn_nodes: Array = []
		for t in _ties:
			if is_instance_valid(t):
				dyn_nodes.append(t)
		var shift: Vector3 = _sector.check_and_recenter(_ship, dyn_nodes)
		if shift != Vector3.ZERO and _encounter_mgr != null:
			_encounter_mgr.apply_origin_shift(shift)

	if HolonetNet == null or not HolonetNet.is_online_coop():
		return
	_net_sync_timer += delta
	if _net_sync_timer < 0.05:
		return
	_net_sync_timer = 0.0
	if _active_turret_idx == -1 and _ship != null:
		HolonetNet.send_ship_state(_ship.global_position, _ship.global_basis.get_rotation_quaternion(), _ship.velocity, _ship.throttle, _ship.sfoils_open)
	elif _active_turret_idx >= 0 and _active_turret_idx < _turrets.size():
		var t: ShipTurretStation = _turrets[_active_turret_idx]
		HolonetNet.send_turret_aim(_active_turret_idx, t.aim_yaw, t.aim_pitch)


func _process(delta: float) -> void:
	if _ship == null or _sector == null:
		return
	var sun_dir: Vector3 = _sun.global_basis.z if _sun != null else Vector3(0.55, 0.36, 0.75)
	_sector.update_visuals(delta, _ship.global_position, sun_dir)
	if _encounter_mgr != null:
		_encounter_mgr.tick_sublight(delta, _ship, true)
	var nearest: String = _sector.get_nearest_body_id(_ship.global_position)
	if nearest != current_planet and _sector.get_body_distance(nearest, _ship.global_position) < 3400.0:
		_apply_body_theme(nearest)
		GameEvents.toast_message.emit("Entered %s sector" % str(UnifiedSpaceSector.SECTOR_BODIES[nearest]["name"]))
	if _hud != null:
		var wps: Array[Dictionary] = _sector.get_waypoint_list(_ship.global_position, 2800.0)
		if _encounter_mgr != null:
			for ewp in _encounter_mgr.get_active_waypoints(_ship.global_position):
				wps.append(ewp)
		_hud.set_orbital_waypoints(wps)


func _spawn_tie_squadron() -> void:
	_ties.clear()
	for i in 4:
		var tie := AIStarfighter.new()
		tie.name = "TIE_%d" % i
		tie.orbit_radius = 95.0 + float(i) * 28.0
		tie.orbit_height = -18.0 + float(i) * 14.0
		tie.position = Vector3(cos(i * 1.5) * 120.0, tie.orbit_height, -120.0 + sin(i * 1.5) * 120.0)
		add_child(tie)
		tie.set_target(_ship, self)
		_ties.append(tie)


func _on_jump_planet(planet_id: String) -> void:
	if _jumping:
		return
	_jumping = true
	if _hud != null:
		_hud.play_hyperspace_effect(2.2)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if is_instance_valid(self):
			var target_id: String = planet_id if UnifiedSpaceSector.SECTOR_BODIES.has(planet_id) else "kessara"
			if _sector != null:
				_sector.recenter_to_body(target_id)
			if _encounter_mgr != null:
				_encounter_mgr.clear_all()
			if _ship != null:
				_ship.global_position = Vector3.ZERO
				_ship.reset_physics_interpolation()
			for i in _ties.size():
				var tie := _ties[i]
				if is_instance_valid(tie):
					tie.patrol_center = Vector3.ZERO
					tie.global_position = Vector3(cos(i * 1.5) * 120.0, tie.orbit_height, -120.0 + sin(i * 1.5) * 120.0)
					tie.reset_physics_interpolation()
			_apply_body_theme(target_id)
			GameEvents.toast_message.emit("Arrived at %s" % str(UnifiedSpaceSector.SECTOR_BODIES[current_planet]["name"])))
	get_tree().create_timer(2.25).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_jumping = false)


func _on_land() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/worlds/kessara/mos_vespera.tscn")


func _on_enter_cabin() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ships/walkable_ship_interior.tscn")


func _on_main_menu() -> void:
	get_tree().paused = false
	if HolonetNet != null:
		HolonetNet.disconnect_session()
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
