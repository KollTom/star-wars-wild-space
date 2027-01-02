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

const BASE_MOUSE_RAD_PER_PX: float = 0.0032
const LOW_SPEED_GRAV_FULL: float = 14.0
const LOW_SPEED_GRAV_ZERO: float = 34.0
const CANOPY_KEYWORDS: PackedStringArray = [
	"Canopy", "CockpitPod", "Viewport", "CockpitDome", "CockpitCone", "CockpitTube", "ForwardDeck", "CustomShipMesh"
]

var ship_spec: Dictionary = {}
var power_router: PowerRouter = PowerRouter.new()

var hull: float = 200.0
var max_hull: float = 200.0
var moored: bool = false  # waits at a mission ship: stray shots must not wreck the only way home
var shields: float = 140.0
var max_shields: float = 140.0
var torpedoes: int = 6
var throttle: float = 0.0
var forward_speed: float = 0.0
var steering := ShipSteering.new(self)  # mouse, turning, leaning, cameras and where the guns point
var boost_fuel: float = 100.0
var boost_key := BoostKey.new()
var sfoils_open: bool = false
var is_cockpit_cam: bool = true
var controls_locked: bool = false
var remote_driven: bool = false
var is_landed: bool = true
var _footprint := Vector2(2.0, 2.0)  # half width and half length of the hull
var is_destroyed: bool = false
var pilot_active: bool = false
var coupled_mode: bool = true
var holds_still: bool = false  # nobody flies it, but its engines keep it in the air where it was left
var _ap_hold_pos := Vector3.ZERO
var _ap_hold_yaw: float = 0.0
var _ap_noise_t: float = 0.0
var _rise_hold: float = 0.0
var still: bool = false  # hovers with a pilot who gives no gas
var _roll_center := Vector3.ZERO  # middle of the hull, the ship rolls around it
var ground_look_up: float = 6.0  # ground up to this high above the middle counts, less in a hangar with a roof close by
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
var hangar_door: HangarDoor
var systems := ShipSystems.new()  # lights, ramp, scan, repairs, landing assist
var damage := ShipDamage.new()  # broken engines, weapons and steering, going down, wrecks
var _sfoil_nodes: Array[Node3D] = []
var _sfoil_t: float = 0.0
var _sfoil_angle: float = 0.0
var _solid_hull_bodies: Array[StaticBody3D] = []
var _capital_flight_cols: Array[CollisionShape3D] = []
var _capital_interior_root: Node3D
var _capital_interior_bodies: Array[StaticBody3D] = []
var _interior_deck_active: bool = false
var _active_fires: Array[Dictionary] = []
var last_hit_local := Vector3.INF  # where the hull was hit last, for the repairs
var _outer_col_shape: CollisionShape3D
var _chase_cam: Camera3D
var _cockpit_cam: Camera3D
var _cockpit_frame: Node3D
var _stick_l: Node3D
var _stick_r: Node3D
var _throttle_lever: Node3D
var _radar_tex: ViewportTexture
var _cabin_lights: Node3D
var _chase_base_pos := Vector3(0.0, 4.4, 15.5)
var _chase_offset := _chase_base_pos
var _engine_audio: AudioStreamPlayer
var _trail_fx: GPUParticles3D
var _laser_cd: float = 0.0
var _laser_side: int = 1
var _torp_cd: float = 0.0
var _barrel_timer: float = 0.0
var _barrel_dir: float = 1.0
var _last_tap := {"move_left": -10.0, "move_right": -10.0}
var _clock: float = 0.0
var _locked_target: Node3D
var _liftoff_grace: float = 0.0

# Direct per-frame mouse delta accumulators (guarantees 100% consistent user sensitivity!)
var _mouse_dx: float = 0.0
var _mouse_dy: float = 0.0
var _pitch_vel: float = 0.0
var _yaw_vel: float = 0.0
var _roll_vel: float = 0.0
var _cam_shake: float = 0.0

# Remote interpolation targets (for co-op passengers/gunners)
var _remote_target_pos: Vector3 = Vector3.ZERO
var _remote_target_rot: Quaternion = Quaternion.IDENTITY
var _remote_target_vel: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group("targetable_ships")
	add_to_group(SaberCuts.GROUP)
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
	_chase_cam.far = 60000.0
	_chase_cam.cull_mask = (1 << 0) | (1 << 2)
	_chase_cam.position = _chase_base_pos
	_chase_cam.current = false
	add_child(_chase_cam)

	_cockpit_cam = Camera3D.new()
	_cockpit_cam.name = "CockpitCamera"
	_cockpit_cam.fov = 76.0
	_cockpit_cam.near = 0.08
	_cockpit_cam.far = 60000.0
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

	systems.name = "ShipSystems"
	systems.ship = self
	add_child(systems)
	damage.name = "ShipDamage"
	damage.ship = self
	damage.reset()
	add_child(damage)

	if ship_spec.is_empty():
		load_ship_spec(ShipCatalog.get_spec("xwing"))
	_sync_collision_mode()


func load_ship_spec(spec: Dictionary) -> void:
	SaberCuts.clear(self)
	ship_spec = spec.duplicate(true)
	is_destroyed = false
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
	_sfoil_t = 0.0
	_sfoil_angle = 0.0
	_sfoil_nodes.clear()
	_solid_hull_bodies.clear()
	for cfc in _capital_flight_cols:
		if is_instance_valid(cfc):
			cfc.queue_free()
	_capital_flight_cols.clear()
	_capital_interior_bodies.clear()
	if _capital_interior_root != null:
		_capital_interior_root.queue_free()
		_capital_interior_root = null
	_interior_deck_active = false
	_clear_hull_fires()
	_boarding_ramp = null
	hangar_door = null
	last_hit_local = Vector3.INF
	bottom_offset = 0.0
	_footprint = Vector2(2.0, 2.0)
	damage.reset()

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
	var existing_fire := find_child("VehicleFirePlume", true, false)
	if existing_fire != null:
		existing_fire.queue_free()

	var ship_id_s: String = str(spec.get("id", ""))
	var is_capital: bool = bool(spec.get("capital_class", false))
	var is_hollow_walkable: bool = bool(spec.get("walkable", false)) and not is_capital
	var is_hollow_yt: bool = (ship_id_s == "yt1300")
	var col_r: float = float(spec.get("outer_col_radius", 4.0))
	if _outer_col_shape != null and _outer_col_shape.shape is SphereShape3D:
		(_outer_col_shape.shape as SphereShape3D).radius = col_r
	var mpath: String = str(spec.get("model_path", ""))
	var min_y: float = 0.0
	var max_y: float = 0.0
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
		max_y = b.end.y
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
				# Hide opaque canopy shells from 1P on compact fighters (keep real hollow cabins & capital ship bow!)
				if not is_hollow_walkable and not is_capital:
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
									_footprint = _footprint.max(Vector2(absf(pt.x), absf(pt.z)))
									if not has_bounds or pt.y > max_y:
										max_y = pt.y
									has_bounds = true
						# Small dressing on capital ships (plating, pipes, lamps) stays out of the collision world
						if nm.begins_with("Detail"):
							continue
						# Every other mesh part on EVERY ship (including 96-185m capital ships) gets its own
						# exact static BVH trimesh collider with backface_collision so wings/prows/decks are 100% solid!
						mi.create_trimesh_collision()
						for child in mi.get_children():
							if child is StaticBody3D:
								var sb_g := child as StaticBody3D
								sb_g.collision_layer = 1 << 0
								sb_g.collision_mask = 0
								for cs_g in sb_g.get_children():
									if cs_g is CollisionShape3D and (cs_g as CollisionShape3D).shape is ConcavePolygonShape3D:
										((cs_g as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
								_solid_hull_bodies.append(sb_g)
			for node in _model_root.find_children("SFoil_*", "Node3D", true, false):
				if str(node.name).length() == 8:
					_sfoil_nodes.append(node as Node3D)
			_boarding_ramp = _model_root.find_child("BoardingRamp", true, false) as Node3D
			if spec.has("hangar_door"):
				hangar_door = HangarDoor.build(_model_root, spec["hangar_door"], float(spec["hangar_bay"]["bounds_min"].y))
				_solid_hull_bodies.append(hangar_door.body)
	if is_capital and _model_root != null:
		var compounds: Array = spec.get("capital_compounds", [])
		if compounds.is_empty():
			var slen: float = float(spec.get("ship_length", 64.0))
			compounds = [{"size": Vector3(slen * 0.42, slen * 0.14, slen * 0.90), "pos": Vector3(0.0, slen * 0.08, 0.0)}]
		for cp in compounds:
			var csz: Vector3 = cp["size"]
			var cpos: Vector3 = cp["pos"]
			var crot: Vector3 = cp.get("rot_deg", Vector3.ZERO)
			# Flight CharacterBody3D swept compound hitbox (enabled only while piloting)
			var fsh := CollisionShape3D.new()
			var fbx := BoxShape3D.new()
			fbx.size = csz
			fsh.shape = fbx
			fsh.position = cpos
			fsh.rotation_degrees = crot
			fsh.disabled = true
			add_child(fsh)
			_capital_flight_cols.append(fsh)
		# Built-in warm Hangar Bay, Grand Ramp, Reactor & Command Bridge lighting!
		_cabin_lights = Node3D.new()
		_cabin_lights.name = "CapitalCabinLights"
		add_child(_cabin_lights)
		for lspec in [
			[Vector3(0.0, 9.5, 14.0), Color(0.76, 0.88, 1.0), 6.5, 36.0],
			[Vector3(0.0, 6.2, -5.0), Color(1.0, 0.78, 0.44), 2.4, 18.0],
			[Vector3(0.0, 9.5, -31.0), Color(0.38, 0.88, 1.0), 3.0, 26.0],
			[Vector3(-8.8, 7.6, -19.0), Color(1.0, 0.74, 0.38), 2.2, 16.0],
			[Vector3(9.0, 8.2, -23.0), Color(0.28, 0.88, 1.0), 3.2, 18.0],
		]:
			var ol := OmniLight3D.new()
			ol.position = lspec[0]
			ol.light_color = lspec[1]
			ol.light_energy = float(lspec[2])
			ol.omni_range = float(lspec[3])
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 28.0
			ol.distance_fade_length = 12.0
			ol.shadow_enabled = false
			_cabin_lights.add_child(ol)
		# Floating glowing Hangar Ship Spawner kiosk beacon inside the Hangar Bay!
		var sp_lbl := Label3D.new()
		sp_lbl.name = "HangarSpawnerLabel"
		sp_lbl.text = "HANGAR SHIP SPAWNER [E]"
		sp_lbl.position = Vector3(-9.5, 2.95, 14.0)
		sp_lbl.font_size = 42
		sp_lbl.pixel_size = 0.012
		sp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp_lbl.modulate = Color(0.28, 0.88, 1.0, 0.95)
		sp_lbl.no_depth_test = false
		_cabin_lights.add_child(sp_lbl)
		var sp_holo := MeshInstance3D.new()
		var sp_bm := BoxMesh.new()
		sp_bm.size = Vector3(1.25, 0.72, 0.08)
		var sp_mat := StandardMaterial3D.new()
		sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp_mat.albedo_color = Color(0.24, 0.86, 1.0)
		sp_bm.material = sp_mat
		sp_holo.mesh = sp_bm
		sp_holo.position = Vector3(-9.5, 2.05, 14.0)
		_cabin_lights.add_child(sp_holo)
		# Crew droids stationed around capital hangar bay & command bridge deck (clear of walls, parked fighters, stations & mission spots)
		for d_spec: Array in [
			[false, "Hangar droid", Vector3(10.5, 0.36, 17.0), 90.0, "CapitalAstromech_Hangar"],
			[true, "Power droid", Vector3(-10.0, 0.36, 23.0), -90.0, "CapitalGonk_Hangar"],
			[false, "Bridge droid", Vector3(9.4, 5.11, -29.8), 90.0, "CapitalAstromech_Bridge"],
		]:
			_add_droid(d_spec[0], d_spec[1], d_spec[2], d_spec[3], d_spec[4])

	bottom_offset = maxf(0.0, -min_y) if has_bounds else 0.0
	if _outer_col_shape != null and _outer_col_shape.shape is SphereShape3D:
		var eff_r: float = col_r if is_capital else minf(col_r, maxf(1.8, bottom_offset + 0.6))
		(_outer_col_shape.shape as SphereShape3D).radius = eff_r
		_outer_col_shape.position.y = eff_r - bottom_offset
	if _model_root != null:
		_model_root.visible = true

	# Interior warm/accent lighting & thick solid cabin floor collider travel WITH walkable ships!
	if is_hollow_walkable and _model_root != null:
		var cb: Dictionary = spec.get("cabin_bounds", {})
		var fsz: Vector3 = cb.get("floor_size", Vector3(5.4, 0.45, 7.0))
		var fpos: Vector3 = cb.get("floor_pos", Vector3(0.0, 0.02, 0.0))
		var floor_sb := StaticBody3D.new()
		floor_sb.name = "CabinFloorBox"
		floor_sb.collision_layer = 1 << 0
		floor_sb.collision_mask = 0
		var floor_cs := CollisionShape3D.new()
		var floor_box := BoxShape3D.new()
		floor_box.size = fsz
		floor_cs.shape = floor_box
		floor_cs.position = fpos
		floor_sb.add_child(floor_cs)
		_model_root.add_child(floor_sb)
		_solid_hull_bodies.append(floor_sb)

		_cabin_lights = Node3D.new()
		_cabin_lights.name = "CabinLights"
		add_child(_cabin_lights)
		var lspecs: Array = [
			[Vector3(0.0, 2.5, -4.4), Color(0.32, 0.84, 1.0), 1.45, 9.0],
			[Vector3(-1.5, 2.2, -1.0), Color(1.0, 0.72, 0.36), 1.65, 9.5],
			[Vector3(2.6, 1.9, -2.3), Color(0.24, 0.92, 0.66), 1.35, 7.5],
			[Vector3(2.6, 1.9, 2.2), Color(0.28, 0.84, 1.0), 1.65, 8.5],
			[Vector3(-2.6, 2.0, 2.0), Color(1.0, 0.68, 0.28), 1.45, 8.0],
		] if is_hollow_yt else [
			[Vector3(0.0, 2.1, -1.8), Color(0.32, 0.84, 1.0), 1.35, 7.5],
			[Vector3(0.0, 2.0, 1.2), Color(1.0, 0.74, 0.38), 1.55, 8.5],
		]
		for lspec in lspecs:
			var ol := OmniLight3D.new()
			ol.position = lspec[0]
			ol.light_color = lspec[1]
			ol.light_energy = float(lspec[2])
			ol.omni_range = float(lspec[3])
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 28.0
			ol.distance_fade_length = 12.0
			ol.shadow_enabled = false
			_cabin_lights.add_child(ol)
		# Add an onboard astromech droid on medium walkable ships (YT-1300 / freighters)
		if is_hollow_yt:
			_add_droid(false, "Ship droid", Vector3(-2.65, 0.28, -0.35), -90.0, "ShipAstromechDroid")

	if _model_root != null:
		_add_seats(spec)
	# Mount multi-crew turrets defined on this ship — clamp dorsal turrets strictly ON TOP of hull AABB!
	var tlist: Array = spec.get("turret_seats", [])
	for i in tlist.size():
		var ts := ShipTurretStation.new()
		ts.name = "TurretStation_%d" % i
		add_child(ts)
		var tspec: Dictionary = (tlist[i] as Dictionary).duplicate(true)
		var tpos: Vector3 = tspec.get("pos", Vector3(0.0, 2.2, 0.0))
		if int(tspec.get("dir", 1)) >= 0 and has_bounds and not is_capital:
			tpos.y = maxf(tpos.y, max_y - 0.55)
		tspec["pos"] = tpos
		tspec["chair"] = not spec.has("gunner_seats")
		ts.configure(i, tspec)
		turrets.append(ts)

	_roll_center = _find_roll_center()
	_chase_base_pos = Vector3(0.0, float(spec.get("chase_height", 4.4)), float(spec.get("chase_dist", 15.5)))
	if _chase_cam != null:
		_chase_cam.position = _chase_base_pos
		_chase_offset = _chase_base_pos * _zoom()
	if _cockpit_cam != null:
		_cockpit_cam.position = spec.get("cockpit_pos", Vector3(0.0, 1.22, -0.35))
		_build_cockpit_frame(str(spec.get("cockpit_style", "fighter")), is_hollow_yt)
		if _radar_tex != null:
			_apply_radar_texture_to_screens()
	_upgrade_root = Node3D.new()
	_upgrade_root.name = "ShipUpgradePods"
	add_child(_upgrade_root)
	if not _applied_upgrades.is_empty():
		apply_modular_upgrades(_applied_upgrades)
	systems.ship = self
	systems.rebuild()
	_sync_collision_mode()


# The height where the wings are, or the hull of a ship without any: an X-Wing stays in its place while it rolls
func _find_roll_center() -> Vector3:
	var box := AABB()
	var inv: Transform3D = global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
	for mi: MeshInstance3D in _model_root.find_children("*", "MeshInstance3D", true, false) if _model_root != null and is_inside_tree() else []:
		if mi.mesh == null or not mi.visible or _boarding_ramp != null and _boarding_ramp.is_ancestor_of(mi):
			continue
		var b: AABB = inv * mi.global_transform * mi.mesh.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return Vector3(0.0, box.get_center().y, 0.0)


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
	GameEvents.toast_message.emit("Flight assist on: the ship steadies itself" if coupled_mode else "Flight assist off: the ship keeps drifting")
	return coupled_mode


func stay_here() -> void:
	_ap_hold_pos = global_position
	_ap_hold_yaw = rotation.y
	_ap_noise_t = 0.0


# How fast a ship gets slower by itself, without gas
static func coast_drag(speed: float) -> float:
	return 24.0 + 0.4 * speed


func toggle_landing_gear() -> bool:
	if is_landed:
		gear_down = true
		return true
	gear_down = not gear_down
	AudioDirector.play_sfx("sfoil_actuate", -4.0, 0.04, 0.8)
	GameEvents.toast_message.emit("Landing gear deployed — VTOL hover assist" if gear_down else "Landing gear retracted — aero flight")
	return gear_down


func set_radar_texture(tex: ViewportTexture) -> void:
	_radar_tex = tex
	_apply_radar_texture_to_screens()


func _apply_radar_texture_to_screens() -> void:
	if _radar_tex == null:
		return
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_texture = _radar_tex
	rmat.albedo_color = Color(0.95, 1.0, 0.98)
	rmat.emission_enabled = true
	rmat.emission_texture = _radar_tex
	rmat.emission_energy_multiplier = 1.4
	for root_n in [_cockpit_frame, _model_root]:
		if root_n == null:
			continue
		var scr := root_n.find_child("CockpitRadarScreen", true, false) as MeshInstance3D
		if scr != null:
			scr.material_override = rmat
			scr.set_meta("no_curve", true)


func _build_cockpit_frame(style: String, is_hollow_yt: bool) -> void:
	if _cockpit_frame != null:
		_cockpit_frame.queue_free()
		_cockpit_frame = null
	_stick_l = null
	_stick_r = null
	_throttle_lever = null
	if _cockpit_cam == null or is_hollow_yt:
		return

	var c_path: String = "res://assets/models/cockpits/cockpit_%s.glb" % style
	if not ResourceLoader.exists(c_path):
		c_path = "res://assets/models/cockpits/cockpit_fighter.glb"
	if not ResourceLoader.exists(c_path):
		return
	var cps := load(c_path) as PackedScene
	if cps == null:
		return
	_cockpit_frame = cps.instantiate() as Node3D
	_cockpit_frame.name = "Cockpit1PFrame"
	_cockpit_frame.set_meta("no_curve", true)
	_cockpit_frame.visible = pilot_active and is_cockpit_cam
	_cockpit_cam.add_child(_cockpit_frame)

	for node in _cockpit_frame.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		gi.layers = 1 << 1
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.set_meta("no_curve", true)

	_stick_l = _cockpit_frame.find_child("FlightStickL", true, false) as Node3D
	_stick_r = _cockpit_frame.find_child("FlightStickR", true, false) as Node3D
	_throttle_lever = _cockpit_frame.find_child("ThrottleLever", true, false) as Node3D

	# Dedicated layer-2 cockpit lighting (never leaks onto planet or exterior hull!)
	for ls in [
		[Vector3(0.0, 0.10, -0.30), Color(0.72, 0.88, 1.0), 0.42, 2.6],
		[Vector3(-0.42, 0.10, -0.25), Color(1.0, 0.80, 0.55), 0.26, 2.2],
		[Vector3(0.42, 0.10, -0.25), Color(1.0, 0.80, 0.55), 0.26, 2.2],
	]:
		var l := OmniLight3D.new()
		l.position = ls[0]
		l.light_color = ls[1]
		l.light_energy = float(ls[2])
		l.omni_range = float(ls[3])
		l.light_cull_mask = 1 << 1
		l.shadow_enabled = false
		_cockpit_frame.add_child(l)
	_apply_radar_texture_to_screens()


func _add_seats(spec: Dictionary) -> void:
	for seat: Dictionary in [spec.get("pilot_seat", {})] + spec.get("passenger_seats", []):
		if seat.has("chair"):
			_model_root.add_child(CrewSeats.chair(seat))
			if not is_same(seat, spec.get("pilot_seat")):  # nobody walks up to that one
				var solid := StaticBody3D.new()
				solid.collision_mask = 0
				solid.add_child(CrewSeats.chair_shape(seat))
				_model_root.add_child(solid)
				_solid_hull_bodies.append(solid)
	# The canopy glass of the models is solid, but whoever sits behind it must be visible
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.35, 0.48, 0.55, 0.28)
	glass.roughness = 0.08
	for mi: MeshInstance3D in _model_root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count() if mi.mesh != null else 0:
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name == "CanopyGlass":
				mi.set_surface_override_material(i, glass)


func _add_droid(gonk: bool, title: String, at: Vector3, yaw: float, called: String) -> void:
	var d := ShipDroid.make(gonk, title, str(ship_spec.get("id", "")))
	d.name = called
	d.position = at
	d.rotation_degrees.y = yaw
	_cabin_lights.add_child(d)
	_solid_hull_bodies.append(d.make_body())


func _sync_collision_mode() -> void:
	var use_flight_col: bool = pilot_active
	var is_cap_c: bool = bool(ship_spec.get("capital_class", false))
	if _outer_col_shape != null:
		_outer_col_shape.disabled = (not use_flight_col) or (not _capital_flight_cols.is_empty())
	for cfc in _capital_flight_cols:
		if is_instance_valid(cfc):
			cfc.disabled = not use_flight_col
	collision_layer = (1 << 1) if use_flight_col else 0
	for sb in _solid_hull_bodies:
		if is_instance_valid(sb):
			sb.collision_layer = 0 if (use_flight_col or (is_cap_c and _interior_deck_active)) else (1 << 0)
	for ib in _capital_interior_bodies:
		if is_instance_valid(ib):
			ib.collision_layer = (1 << 0) if _interior_deck_active else 0


func _build_capital_interior(spec: Dictionary) -> void:
	var ipath: String = "res://assets/models/ships/ship_interior_capital.glb"
	if not ResourceLoader.exists(ipath):
		return
	var ips := load(ipath) as PackedScene
	if ips == null:
		return
	_capital_interior_root = Node3D.new()
	_capital_interior_root.name = "CapitalInteriorDeck"
	_capital_interior_root.position = spec.get("capital_interior_offset", Vector3.ZERO)
	_capital_interior_root.visible = false
	_capital_interior_root.set_meta("no_curve", true)
	add_child(_capital_interior_root)

	var deck_inst := ips.instantiate() as Node3D
	deck_inst.set_meta("no_curve", true)
	_capital_interior_root.add_child(deck_inst)

	# Solid deck floor & containment walls so hero walks safely on board in orbit or atmosphere!
	var col_sb := StaticBody3D.new()
	col_sb.name = "CapitalInteriorFloorCol"
	col_sb.collision_layer = 0
	col_sb.collision_mask = 0
	for box_spec in [
		[Vector3(14.4, 0.5, 24.4), Vector3(0.0, -0.25, 0.0)],
		[Vector3(0.5, 4.8, 24.4), Vector3(-7.0, 2.4, 0.0)],
		[Vector3(0.5, 4.8, 24.4), Vector3(7.0, 2.4, 0.0)],
		[Vector3(14.4, 4.8, 0.5), Vector3(0.0, 2.4, -11.7)],
		[Vector3(14.4, 4.8, 0.5), Vector3(0.0, 2.4, 11.7)],
	]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = box_spec[0]
		cs.shape = bx
		cs.position = box_spec[1]
		col_sb.add_child(cs)
	_capital_interior_root.add_child(col_sb)
	_capital_interior_bodies.append(col_sb)

	for lspec in [
		[Vector3(0.0, 3.8, -7.8), Color(0.66, 0.88, 1.0), 2.2, 16.0],
		[Vector3(0.0, 2.2, -5.8), Color(0.32, 0.86, 1.0), 1.8, 11.0],
		[Vector3(-5.0, 2.8, -1.8), Color(1.0, 0.76, 0.36), 1.9, 11.0],
		[Vector3(5.2, 2.8, -2.0), Color(0.28, 0.88, 1.0), 2.4, 12.0],
		[Vector3(0.0, 3.6, 8.2), Color(1.0, 0.78, 0.42), 2.0, 14.0],
	]:
		var ol := OmniLight3D.new()
		ol.position = lspec[0]
		ol.light_color = lspec[1]
		ol.light_energy = float(lspec[2])
		ol.omni_range = float(lspec[3])
		ol.shadow_enabled = false
		_capital_interior_root.add_child(ol)


func set_interior_deck_active(_active: bool) -> void:
	# Hollow capital ship interior & open Hangar Bay are ALWAYS live, solid & seamless inside _model_root!
	_interior_deck_active = false
	if _model_root != null:
		_model_root.visible = true
	_sync_collision_mode()


func get_ramp_bodies() -> Array[Node]:
	return _boarding_ramp.find_children("*", "CollisionObject3D", true, false) if _boarding_ramp != null else []


func has_capital_interior() -> bool:
	return bool(ship_spec.get("capital_class", false))


func get_tk_mass_kg() -> float:
	return float(ship_spec.get("mass_kg", 8500.0))


func get_active_fire_count() -> int:
	return _active_fires.size()


func put_out_fire() -> void:
	var f: Dictionary = _active_fires.pop_front()
	if is_instance_valid(f["node"]):
		(f["node"] as Node).queue_free()


func _clear_hull_fires() -> void:
	for f in _active_fires:
		var fn: Node = f.get("node", null)
		if fn != null and is_instance_valid(fn):
			fn.queue_free()
	_active_fires.clear()


func receive_projectile_hit(raw_damage: float, world_hit_pos: Vector3, calibre: String = "small_arms") -> Dictionary:
	if remote_driven or moored:
		return {"effective_damage": 0.0, "hull_damage": 0.0, "ignited": false, "fire_count": 0, "destroyed": false}  # a friend's ship in co-op: its owner decides about damage
	var is_cap: bool = bool(ship_spec.get("capital_class", false))
	var is_med: bool = (not is_cap and max_hull > 220.0)
	var dmg_mult: float = 1.0
	var ign_chance: float = 0.0
	var max_fires: int = 2
	var fire_scale: float = 0.9

	if is_cap:
		max_fires = 6
		fire_scale = 2.6
		if calibre == "small_arms":
			dmg_mult = 0.03
			ign_chance = 0.0 if shields > 0.0 else 0.015
		elif calibre == "fighter_laser":
			dmg_mult = 0.85
			ign_chance = 0.16
		else:
			dmg_mult = 1.15
			ign_chance = 0.32
	elif is_med:
		max_fires = 3
		fire_scale = 1.3
		if calibre == "small_arms":
			dmg_mult = 0.18
			ign_chance = 0.09
		elif calibre == "fighter_laser":
			dmg_mult = 1.0
			ign_chance = 0.24
		else:
			dmg_mult = 1.35
			ign_chance = 0.36
	else:
		max_fires = 2
		fire_scale = 0.9
		if calibre == "small_arms":
			dmg_mult = 0.35
			ign_chance = 0.18
		elif calibre == "fighter_laser":
			dmg_mult = 1.0
			ign_chance = 0.32
		else:
			dmg_mult = 1.6
			ign_chance = 0.42

	last_hit_local = to_local(world_hit_pos)
	var eff_dmg: float = maxf(0.1, raw_damage * dmg_mult)
	var shd_abs: float = minf(shields, eff_dmg)
	shields -= shd_abs
	var hull_dmg: float = eff_dmg - shd_abs
	if hull_dmg > 0.0:
		hull = maxf(0.0, hull - hull_dmg)
		damage.hit(last_hit_local, hull_dmg)
	elif calibre != "small_arms" or not is_cap:
		ign_chance *= 0.35

	var ignited: bool = false
	if _active_fires.size() < max_fires and randf() < ign_chance:
		ignited = _ignite_fire_at(to_local(world_hit_pos), fire_scale)

	if hull <= 0.0:
		damage.hull_gone(world_hit_pos)
	return {"effective_damage": eff_dmg, "hull_damage": hull_dmg, "ignited": ignited, "fire_count": _active_fires.size(), "destroyed": hull <= 0.0}


func _ignite_fire_at(local_pos: Vector3, scale_mult: float) -> bool:
	var fn: Node3D = VehicleCrashFX.spawn_local_fire_node(self, local_pos, scale_mult)
	_active_fires.append({
		"node": fn,
		"local_pos": local_pos,
		"scale": scale_mult,
		"age": 0.0,
		"extinguish_time": randf_range(4.5, 9.5),
		"tick_timer": 1.5,
	})
	if pilot_active:
		GameEvents.toast_message.emit("Hull fire detected! (%d active)" % _active_fires.size())
	return true


func _tick_hull_fires(delta: float) -> void:
	if _active_fires.is_empty():
		return
	var is_cap: bool = bool(ship_spec.get("capital_class", false))
	var max_fires: int = 6 if is_cap else (3 if max_hull > 220.0 else 2)
	var burn_dps: float = 10.0 if is_cap else (4.5 if max_hull > 220.0 else 3.5)
	var to_remove: Array[int] = []
	var spread_spots: Array[Dictionary] = []

	for i in _active_fires.size():
		var f: Dictionary = _active_fires[i]
		f["age"] = float(f["age"]) + delta
		f["tick_timer"] = float(f["tick_timer"]) - delta
		if float(f["tick_timer"]) <= 0.0:
			f["tick_timer"] = 1.5
			hull = maxf(0.0, hull - burn_dps)
			if hull <= 0.0:
				damage.hull_gone(global_position)
				if is_destroyed:
					return
		if float(f["age"]) >= float(f["extinguish_time"]):
			var roll: float = randf()
			if roll < 0.72:
				# Most fires self-extinguish safely without blowing up the ship!
				to_remove.append(i)
			elif roll < 0.90:
				# Smolders slightly longer
				f["extinguish_time"] = float(f["age"]) + randf_range(3.0, 6.0)
			else:
				# Small chance to spread (or detonate critical hull if heavily damaged & multiple fires!)
				f["extinguish_time"] = float(f["age"]) + randf_range(3.5, 6.5)
				if _active_fires.size() + spread_spots.size() < max_fires:
					var lp: Vector3 = (f["local_pos"] as Vector3) + Vector3(randf_range(-2.5, 2.5), randf_range(-0.6, 0.8), randf_range(-2.5, 2.5))
					spread_spots.append({"pos": lp, "scale": float(f["scale"])})
				if hull < max_hull * 0.35 and _active_fires.size() >= 2 and randf() < 0.12:
					damage.hull_gone(global_position)
					if is_destroyed:
						return

	for ri in range(to_remove.size() - 1, -1, -1):
		var idx: int = to_remove[ri]
		var fn: Node = _active_fires[idx].get("node", null)
		if fn != null and is_instance_valid(fn):
			fn.queue_free()
		_active_fires.remove_at(idx)
	if not to_remove.is_empty() and _active_fires.is_empty() and pilot_active:
		GameEvents.toast_message.emit("Hull fires extinguished")
	for sp in spread_spots:
		_ignite_fire_at(sp["pos"], float(sp["scale"]))


func _trigger_catastrophic_destroy(hit_pos: Vector3) -> void:
	if is_destroyed:
		return
	is_destroyed = true
	pilot_active = false
	controls_locked = true
	is_landed = true
	_clear_hull_fires()
	if is_inside_tree():
		var parent_node: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else (get_tree().root if get_tree() != null else null)
		if parent_node != null:
			VehicleCrashFX.spawn_impact_vfx(parent_node, hit_pos, "catastrophic")
			VehicleCrashFX.spawn_wreckage_breakup(parent_node, global_transform, velocity, Color(0.56, 0.54, 0.50), 1.8 if bool(ship_spec.get("capital_class", false)) else (1.35 if bool(ship_spec.get("walkable", false)) else 0.95))
	if _model_root != null:
		_model_root.visible = false
	cruise_active = false
	cruise_velocity = Vector3.ZERO
	holds_still = false
	velocity = Vector3.ZERO
	ship_destroyed.emit()


func set_parked_collision_state() -> void:
	pilot_active = false
	controls_locked = false
	_mouse_dx = 0.0
	_mouse_dy = 0.0
	_pitch_vel = 0.0
	_yaw_vel = 0.0
	_roll_vel = 0.0
	if _model_root != null:
		_model_root.visible = true
	_sync_collision_mode()


func enter_pilot_seat() -> void:
	pilot_active = true
	controls_locked = false
	if cruise_active:
		velocity = cruise_velocity
		cruise_active = false
	_mouse_dx = 0.0
	_mouse_dy = 0.0
	_pitch_vel = 0.0
	_yaw_vel = 0.0
	_roll_vel = 0.0
	steering.look_ahead()
	_sync_collision_mode()
	sync_camera_preference()
	if _engine_audio != null and _engine_audio.stream != null and not _engine_audio.playing and not DisplayServer.get_name().begins_with("headless"):
		_engine_audio.play()
	GameSettings.capture_mouse_if_focused()
	if is_landed:
		GameEvents.toast_message.emit("Systems ready. Hold %s to fly off or %s to rise" % [InputPromptHelper.key_label(&"move_forward", "W"), InputPromptHelper.key_label(&"jump", "Space")])


func exit_pilot_seat() -> Dictionary:
	var is_walkable: bool = bool(ship_spec.get("walkable", false))
	if not is_walkable and not is_landed:
		# Fail-safe ground check: if resting nearly still right above solid ground, finalize touchdown and exit!
		var space := get_world_3d().direct_space_state if is_inside_tree() else null
		if space != null and velocity.length() <= 5.5:
			var excl: Array[RID] = [get_rid()]
			for sb in _solid_hull_bodies:
				if is_instance_valid(sb):
					excl.append(sb.get_rid())
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.5, 0.0), global_position + Vector3(0.0, -(bottom_offset + 3.2), 0.0), 1 << 0, excl)
			var h: Dictionary = space.intersect_ray(q)
			if not h.is_empty():
				var keep_yaw: float = rotation.y
				rotation = Vector3(0.0, keep_yaw, 0.0)
				global_position.y = (h["position"] as Vector3).y + bottom_offset + 0.02
				velocity = Vector3.ZERO
				throttle = 0.0
				gear_down = true
				is_landed = true
				if bool(ship_spec.get("has_sfoils", false)) and sfoils_open:
					set_sfoils_open(false, true)
				landed_changed.emit(true)
		if not is_landed:
			return {"ok": false, "reason": "Land ship before exiting fighter cockpit", "exit_pos": global_position}
	pilot_active = false
	controls_locked = false
	_mouse_dx = 0.0
	_mouse_dy = 0.0
	_pitch_vel = 0.0
	_yaw_vel = 0.0
	_roll_vel = 0.0
	if is_landed:
		velocity = Vector3.ZERO
		throttle = 0.0
		cruise_active = false
		cruise_velocity = Vector3.ZERO
	elif damage.sink() < 0.5:
		stay_here()
		holds_still = true
		cruise_active = true
		cruise_velocity = velocity if velocity.length() >= 4.0 else Vector3.ZERO
	else:
		cruise_active = false
		cruise_velocity = Vector3.ZERO
	_sync_collision_mode()
	if _cockpit_cam != null:
		_cockpit_cam.current = false
	if _chase_cam != null:
		_chase_cam.current = false
	if _cockpit_frame != null:
		_cockpit_frame.visible = false
	var cb_exit: Dictionary = ship_spec.get("cabin_bounds", {})
	var local_exit: Vector3 = cb_exit.get("exit_local", Vector3(0.0, 0.48, -2.35) if is_walkable else Vector3(-4.2, 0.5, 0.5))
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


func set_sfoils_open(open: bool, silent: bool = false) -> bool:
	if not bool(ship_spec.get("has_sfoils", false)):
		return false
	if sfoils_open == open:
		return sfoils_open
	sfoils_open = open
	if not silent:
		AudioDirector.play_sfx("sfoil_actuate", -2.5, 0.03)
		GameEvents.toast_message.emit("S-Foils locked in attack position" if sfoils_open else "S-Foils closed for cruise")
	return sfoils_open


func toggle_sfoils() -> bool:
	return set_sfoils_open(not sfoils_open, false)


func set_power_mode(m: PowerRouter.Mode) -> void:
	power_router.set_mode(m)
	GameEvents.toast_message.emit("Power routed: %s" % power_router.get_label())


func toggle_camera() -> void:
	is_cockpit_cam = not is_cockpit_cam
	if GameSettings != null:
		GameSettings.prefer_first_person = is_cockpit_cam
		GameSettings.save_settings()
	_apply_camera_mode()


# steps: above 0 is further away. Every ship remembers its own distance.
func zoom_camera(steps: int) -> void:
	GameSettings.ship_zoom[ship_spec.get("id", "")] = clampf(_zoom() * pow(1.12, steps), 0.6, 2.5)
	GameSettings.save_settings()


func _zoom() -> float:
	return float(GameSettings.ship_zoom.get(ship_spec.get("id", ""), 1.0))


func _apply_camera_mode() -> void:
	var in_fp: bool = pilot_active and is_cockpit_cam
	if _cockpit_cam != null:
		_cockpit_cam.current = in_fp
	if _chase_cam != null:
		_chase_cam.current = pilot_active and not is_cockpit_cam
	if _cockpit_frame != null:
		_cockpit_frame.visible = in_fp
	if _model_root != null:
		var is_cap: bool = bool(ship_spec.get("capital_class", false))
		var is_walk: bool = bool(ship_spec.get("walkable", false))
		for ch in _model_root.find_children("*", "MeshInstance3D", true, false):
			var nm: String = str(ch.name)
			if nm == "Canopy" or nm == "CockpitDome" or (not is_cap and not is_walk and nm == "XWingFuselage"):
				(ch as MeshInstance3D).visible = not in_fp


func trigger_barrel_roll(dir: float) -> void:
	if _barrel_timer > 0.0 or is_landed:
		return
	_barrel_timer = ShipSteering.BARREL_SEC
	_barrel_dir = signf(dir)
	AudioDirector.play_sfx("jump_whoosh", -3.0, 0.06, 0.85)


func _unhandled_input(event: InputEvent) -> void:
	if is_destroyed or not pilot_active or controls_locked or remote_driven:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if not get_tree().paused and not DisplayServer.get_name().begins_with("headless") and not GameSettings.mouse_captured():
			GameSettings.capture_mouse_if_focused()
	if event is InputEventMouseMotion and GameSettings.mouse_captured() and not is_landed:
		var mm := event as InputEventMouseMotion
		_mouse_dx += mm.screen_relative.x
		_mouse_dy += mm.screen_relative.y
		return
	if event is InputEventMouseButton and not is_cockpit_cam and GameSettings.mouse_captured():
		var turn: int = int(event.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(event.button_index == MOUSE_BUTTON_WHEEL_UP)
		if turn != 0:
			if event.pressed:
				zoom_camera(turn)
			return
	for side: String in _last_tap:
		if event.is_action_pressed(side):
			if _clock - float(_last_tap[side]) < 0.30:
				trigger_barrel_roll(1.0 if side == "move_left" else -1.0)
			_last_tap[side] = _clock
			return
	if event.is_action_pressed("camera_toggle"):
		toggle_camera()
	elif event.is_action_pressed("grapple"):
		toggle_landing_gear()
	elif event.is_action_pressed("gadget_cloak"):
		toggle_coupled_mode()
	elif event.is_action_pressed("gadget_pulse"):
		if is_landed and bool(ship_spec.get("has_sfoils", false)) and not sfoils_open:
			GameEvents.toast_message.emit("Cannot open S-Foils while landed — take off first")
		else:
			toggle_sfoils()
	elif event.is_action_pressed("power_wep"):
		set_power_mode(PowerRouter.Mode.WEP)
	elif event.is_action_pressed("power_eng"):
		set_power_mode(PowerRouter.Mode.ENG)
	elif event.is_action_pressed("power_shd"):
		set_power_mode(PowerRouter.Mode.SHD)
	elif event.is_action_pressed("power_bal"):
		set_power_mode(PowerRouter.Mode.BAL)
	elif event.is_action_pressed("attack_primary") and not event.is_echo() and GameSettings.mouse_captured() and not is_landed:
		fire_laser()
	elif event.is_action_pressed("block_deflect") and GameSettings.mouse_captured() and not is_landed:
		fire_torpedo()


func get_active_camera() -> Camera3D:
	return _cockpit_cam if is_cockpit_cam else _chase_cam


# level: straight up, without flying forward
func trigger_liftoff(level: bool = false) -> void:
	if not is_landed:
		return
	is_landed = false
	_rise_hold = 0.0
	damage.lying = false
	_liftoff_grace = 1.6
	gear_down = true
	# Out of the ground first, in case the ship sank in
	global_position.y = maxf(global_position.y, _ground_top_y() + _ground_pad() + 0.1)
	velocity = Vector3(0.0, 7.0, 0.0)
	if not level:
		velocity -= global_basis.z * 14.0
		forward_speed = maxf(forward_speed, 22.0)
		throttle = maxf(throttle, 0.25)
	AudioDirector.play_sfx("jump_whoosh", -2.0, 0.04, 0.65)
	if _engine_audio != null and _engine_audio.stream != null and not _engine_audio.playing and not DisplayServer.get_name().begins_with("headless"):
		_engine_audio.play()
	landed_changed.emit(false)
	if bool(ship_spec.get("has_sfoils", false)) and not sfoils_open:
		set_sfoils_open(true, false)
	GameEvents.toast_message.emit("Liftoff — hold %s for gas, %s to brake" % [InputPromptHelper.key_label(&"move_forward", "W"), InputPromptHelper.key_label(&"move_back", "S")])


func _ground_pad() -> float:
	return bottom_offset + (0.32 if bool(ship_spec.get("capital_class", false)) else 0.15)


# Highest ground below the hull, from 9 rays over the whole footprint, or -INF
func _ground_top_y() -> float:
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = [get_rid()]
	for sb in _solid_hull_bodies:
		if is_instance_valid(sb):
			excl.append(sb.get_rid())
	var half := _footprint * 0.85
	# Small ships look down from just above, so roofs and pad arms over them don't count as ground
	var start_y: float = bottom_offset + 14.0 if bool(ship_spec.get("capital_class", false)) else ground_look_up
	var ray_len: float = start_y + bottom_offset + 28.0
	var top: float = -INF
	var yaw_basis := Basis(Vector3.UP, rotation.y)
	for x in [-half.x, 0.0, half.x]:
		for z in [-half.y, 0.0, half.y]:
			var orig: Vector3 = global_position + yaw_basis * Vector3(x, start_y, z)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(orig, orig + Vector3.DOWN * ray_len, 1 << 0, excl))
			while not hit.is_empty() and _stands_in_hangar(hit["collider"]):
				excl.append(hit["rid"])
				hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(orig, orig + Vector3.DOWN * ray_len, 1 << 0, excl))
			if not hit.is_empty():
				top = maxf(top, (hit["position"] as Vector3).y)
	return top


# A ship on the deck of this one is no ground below it
func _stands_in_hangar(what: Object) -> bool:
	if not ship_spec.has("hangar_bay"):
		return false
	var n := what as Node
	while n != null and not n is SixDofShip:
		n = n.get_parent()
	if n == null or n == self:
		return false
	var hb: Dictionary = ship_spec["hangar_bay"]
	return AABB(hb["bounds_min"], hb["bounds_max"] - hb["bounds_min"]).grow(3.0).has_point(to_local((n as SixDofShip).global_position))


# Stands level on the highest ground below the hull
func _touch_down(msg: String) -> void:
	rotation = Vector3(0.0, rotation.y, 0.0)
	var top: float = _ground_top_y()
	if top != -INF:
		global_position.y = top + _ground_pad()
	velocity = Vector3.ZERO
	throttle = 0.0
	forward_speed = 0.0
	_mouse_dx = 0.0
	_mouse_dy = 0.0
	_pitch_vel = 0.0
	_yaw_vel = 0.0
	_roll_vel = 0.0
	gear_down = true
	is_landed = true
	if bool(ship_spec.get("has_sfoils", false)) and sfoils_open:
		set_sfoils_open(false, false)
	landed_changed.emit(true)
	AudioDirector.play_sfx("footstep_sand", -2.0, 0.05, 0.55)
	GameEvents.toast_message.emit(msg)


func _check_touchdown() -> void:
	if _liftoff_grace > 0.0 or is_landed or not pilot_active:
		return
	var alt_est: float = maxf(0.0, global_position.y - bottom_offset)
	if alt_est > 55.0 and gear_down and velocity.y > 6.0:
		gear_down = false
		if not _gear_hint_shown:
			_gear_hint_shown = true
			GameEvents.toast_message.emit("Gear auto-retracted — press %s to deploy for landing" % InputPromptHelper.key_label(&"grapple", "G"))

	var max_hit_y: float = _ground_top_y()
	if max_hit_y == -INF:
		return
	var min_ground_pad: float = _ground_pad()

	var clearance: float = global_position.y - min_ground_pad - max_hit_y
	var vsi: float = velocity.y
	var bank_deg: float = absf(rad_to_deg(rotation.z))
	var pitch_deg: float = absf(rad_to_deg(rotation.x))

	# Hard anti-burial floor clamp so wings/prow/keel can never sink beneath terrain!
	if global_position.y < max_hit_y + min_ground_pad and velocity.y <= 0.0:
		global_position.y = max_hit_y + min_ground_pad
		clearance = 0.0

	# Gentle low-speed arrival auto-deploys landing gear for reliable touchdown
	if not gear_down and clearance <= 2.8 and velocity.length() <= 11.5 and absf(vsi) <= 6.5 and throttle <= 0.25 and bank_deg <= 32.0 and pitch_deg <= 32.0:
		gear_down = true
		GameEvents.toast_message.emit("Landing gear auto-deployed")

	# Gas means take off, so the ship never lands or gets braked by the ground then
	if gear_down and Input.is_action_pressed("move_forward") and not controls_locked:
		if clearance < 3.0:
			velocity.y = maxf(velocity.y, 4.0)
		return

	# Gear-down precision spring-damper cushion near ground
	if gear_down and clearance < 2.2 and vsi < 2.5:
		if vsi < -12.5 or bank_deg > 34.0 or pitch_deg > 34.0:
			apply_crash_impact(Vector3.UP, Vector3(global_position.x, max_hit_y, global_position.z), maxf(absf(vsi) * 1.45, velocity.length() * 0.65), velocity)
			return
		var comp: float = clampf(1.5 - clearance, 0.0, 1.5)
		velocity.y += comp * 18.0 * 0.016
		velocity.x *= 0.88
		velocity.z *= 0.88
		if (clearance <= 1.8 or is_on_floor()) and velocity.length() <= 8.5 and absf(vsi) <= 8.5 and (throttle <= 0.25 or Input.is_action_pressed("crouch")):
			_touch_down("Smooth touchdown — press %s to exit seat" % InputPromptHelper.key_label(&"force_push", "F"))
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

	var mults: Dictionary = power_router.get_multipliers()
	shields = minf(max_shields, shields + 6.5 * float(mults["shd"]) * delta)
	_tick_hull_fires(delta)

	if remote_driven:
		global_position = global_position.lerp(_remote_target_pos, 1.0 - exp(-10.0 * delta))
		var cur_q: Quaternion = global_basis.get_rotation_quaternion()
		global_basis = Basis(cur_q.slerp(_remote_target_rot, 1.0 - exp(-10.0 * delta)))
		velocity = _remote_target_vel
		_animate_sfoils(delta)
		_pick_lock_target()
		_emit_telemetry()
		return

	if damage.falling:
		damage.tick_fall(delta)
	elif not pilot_active:
		if bool(get_meta("_tk_held", false)) or bool(get_meta("_docked_in_capital", false)):  # somebody else moves it
			if _trail_fx != null:
				_trail_fx.emitting = false
			_animate_sfoils(delta)
			return
		# If an unboarded non-capital ship was moved into mid-air (e.g. Force TK / pushed off cliff), release landing lock so it falls!
		if is_landed and not damage.lying and not bool(ship_spec.get("capital_class", false)):
			var space_chk: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
			if space_chk != null and global_position.y > bottom_offset + 0.85:
				var excl_chk: Array[RID] = [get_rid()]
				for sb_c in _solid_hull_bodies:
					if is_instance_valid(sb_c):
						excl_chk.append(sb_c.get_rid())
				var q_chk := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * (bottom_offset + 0.95), 1 << 0, excl_chk)
				if space_chk.intersect_ray(q_chk).is_empty():
					is_landed = false
					holds_still = false
					landed_changed.emit(false)
		if not is_landed:
			var prev_pos: Vector3 = global_position
			_air_density = clampf(1.0 - smoothstep(45.0, 340.0, maxf(0.0, global_position.y - bottom_offset)), 0.0, 1.0)
			if holds_still:
				# Slows down, then stays where it is and sways a little
				_ap_noise_t += delta
				var t_ap: float = _ap_noise_t
				if cruise_active:
					_ap_hold_pos += cruise_velocity * delta
					cruise_velocity = cruise_velocity.move_toward(Vector3.ZERO, coast_drag(cruise_velocity.length()) * delta)
				var drift := Vector3(
					sin(t_ap * 0.41) * 0.34 + cos(t_ap * 0.19) * 0.18,
					sin(t_ap * 0.53) * 0.22 + cos(t_ap * 0.27) * 0.10,
					cos(t_ap * 0.37) * 0.30 + sin(t_ap * 0.17) * 0.14
				)
				var target_p: Vector3 = _ap_hold_pos + drift
				var desired_motion: Vector3 = (target_p - global_position) * clampf(delta * 4.5, 0.0, 1.0)
				global_position += desired_motion
				var ap_pitch: float = deg_to_rad(sin(t_ap * 0.47) * 1.15)
				var ap_roll: float = deg_to_rad(cos(t_ap * 0.39) * 1.35 + sin(t_ap * 0.21) * 0.65)
				var ap_yaw: float = _ap_hold_yaw + deg_to_rad(sin(t_ap * 0.29) * 0.85)
				rotation = Vector3(
					lerp_angle(rotation.x, ap_pitch, 1.0 - exp(-4.0 * delta)),
					lerp_angle(rotation.y, ap_yaw, 1.0 - exp(-3.5 * delta)),
					lerp_angle(rotation.z, ap_roll, 1.0 - exp(-4.0 * delta))
				)
			elif _air_density > 0.05:
				# Engines off: falls under real planetary gravity!
				# Uses a dynamic 9-point hull footprint probe scaled to ship length so big ships never bury underground.
				velocity.y = maxf(velocity.y - 9.8 * _air_density * delta, -48.0)
				velocity.x *= (1.0 - 0.18 * delta)
				velocity.z *= (1.0 - 0.18 * delta)
				var motion: Vector3 = velocity * delta
				var blocked: bool = false
				var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
				var slen_f: float = float(ship_spec.get("ship_length", 14.0))
				var half_zf: float = clampf(slen_f * 0.40, 2.4, 68.0)
				var half_xf: float = clampf(slen_f * 0.18, 2.1, 24.0)
				var start_yf: float = maxf(16.0, bottom_offset + 14.0)
				var min_pad_f: float = bottom_offset + (0.32 if bool(ship_spec.get("capital_class", false)) else 0.15)
				var hit_found: bool = false
				var best_hit_y: float = -100000.0
				var best_normal := Vector3.UP
				var best_pos := global_position
				if space != null:
					var excl: Array[RID] = [get_rid()]
					for sb in _solid_hull_bodies:
						if is_instance_valid(sb):
							excl.append(sb.get_rid())
					var ray_len: float = start_yf + bottom_offset + maxf(24.0, absf(motion.y) + 12.0)
					var yb_f := Basis(Vector3.UP, rotation.y)
					for off in [
						Vector3.ZERO,
						Vector3(-half_xf, 0.0, -half_zf), Vector3(half_xf, 0.0, -half_zf),
						Vector3(-half_xf, 0.0, half_zf), Vector3(half_xf, 0.0, half_zf),
						Vector3(0.0, 0.0, -half_zf), Vector3(0.0, 0.0, half_zf),
						Vector3(-half_xf, 0.0, 0.0), Vector3(half_xf, 0.0, 0.0),
					]:
						var origin_p: Vector3 = global_position + yb_f * off + Vector3(0.0, start_yf, 0.0)
						var q := PhysicsRayQueryParameters3D.create(origin_p, origin_p + Vector3.DOWN * ray_len, 1 << 0, excl)
						var h: Dictionary = space.intersect_ray(q)
						if not h.is_empty():
							var hp: Vector3 = h["position"]
							if hp.y > best_hit_y:
								hit_found = true
								best_hit_y = hp.y
								best_normal = h["normal"]
								best_pos = hp
				# Level pitch & roll cleanly near the ground so bow never dives into terrain!
				var dist_g: float = (global_position.y - min_pad_f - best_hit_y) if hit_found else 999.0
				if dist_g < 14.0:
					rotation.x = lerp_angle(rotation.x, 0.0, 1.0 - exp(-6.0 * delta))
					rotation.z = lerp_angle(rotation.z, 0.0, 1.0 - exp(-6.0 * delta))
				else:
					rotation.x = lerp_angle(rotation.x, deg_to_rad(-8.0), delta * 0.35)
				if hit_found and velocity.y <= 0.0:
					var next_y: float = global_position.y + motion.y
					var clearance: float = next_y - (best_hit_y + min_pad_f)
					if clearance <= 0.18:
						blocked = true
						var impact_spd: float = absf(velocity.y)
						global_position.y = best_hit_y + min_pad_f
						rotation.x = 0.0
						rotation.z = 0.0
						if impact_spd >= 11.5 or (not gear_down and impact_spd >= 6.5):
							apply_crash_impact(best_normal, best_pos, impact_spd, velocity)
						else:
							is_landed = true
							velocity = Vector3.ZERO
							throttle = 0.0
							landed_changed.emit(true)
				if not blocked:
					global_position += motion
					if hit_found and global_position.y < best_hit_y + min_pad_f:
						global_position.y = best_hit_y + min_pad_f
						rotation.x = 0.0
						rotation.z = 0.0
			elif cruise_active and cruise_velocity.length_squared() > 0.01:
				global_position += cruise_velocity * delta
			last_frame_delta = global_position - prev_pos
		if _trail_fx != null:
			_trail_fx.emitting = not is_landed and (holds_still or velocity.length() > 2.0)
	if not pilot_active:
		_animate_sfoils(delta)
		return

	var boosting: bool = false
	still = false
	if not controls_locked and not damage.falling:
		if is_landed:
			_yaw_vel = 0.0
			_pitch_vel = 0.0
			_roll_vel = 0.0
			rotation.x = 0.0
			rotation.z = 0.0
			velocity = Vector3.ZERO
			if (Input.is_action_pressed("move_forward") or Input.is_action_pressed("jump")) and not damage.can_take_off():
				if Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("jump"):
					GameEvents.toast_message.emit("The engines are broken. Get out and patch the ship up")
			elif Input.is_action_pressed("move_forward"):
				forward_speed = minf(26.0, forward_speed + 42.0 * delta)
			else:
				forward_speed = maxf(0.0, forward_speed - 50.0 * delta)
			throttle = clampf(forward_speed / 26.0, 0.0, 1.0)
			if forward_speed >= 10.0:
				trigger_liftoff()
			elif Input.is_action_pressed("jump") and damage.can_take_off():
				_rise_hold += delta
				if _rise_hold > 0.35:  # held, not just tapped
					trigger_liftoff(true)
			else:
				_rise_hold = 0.0
		else:
			# Direct W/S gas & brake pedal — directly drives forward_speed (NO separate throttle state!)
			var gas_held: bool = Input.is_action_pressed("move_forward")
			var brake_held: bool = Input.is_action_pressed("move_back")
			var alt_agl_p: float = maxf(0.0, global_position.y - bottom_offset)
			boosting = boost_key.wants_boost(boost_fuel)
			var max_fly_spd: float = (float(ship_spec.get("boost_speed", 285.0)) if boosting else float(ship_spec.get("speed", 162.0))) * _upgrade_spd_mult * damage.thrust()
			if alt_agl_p > 1080.0:
				max_fly_spd *= (2.4 if boosting else 1.65)
			if gear_down and alt_agl_p < 32.0:
				max_fly_spd = minf(max_fly_spd, 34.0)
			var accel_rate: float = (135.0 if alt_agl_p > 1080.0 else 72.0) * float(mults["eng"]) * damage.thrust()
			var brake_rate: float = 115.0
			var cur_fwd_spd: float = maxf(0.0, velocity.dot(-global_basis.z))
			if gas_held:
				forward_speed = minf(max_fly_spd, cur_fwd_spd + accel_rate * delta)
			elif brake_held:
				forward_speed = maxf(0.0, cur_fwd_spd - brake_rate * delta)
			else:
				forward_speed = maxf(0.0, cur_fwd_spd - coast_drag(cur_fwd_spd) * delta)
			throttle = clampf(forward_speed / maxf(max_fly_spd, 1.0), 0.0, 1.0)

			steering.look(delta)
			steering.turn(delta, 1.0, damage.yaw_pull() * throttle)

			if boosting:
				boost_fuel = maxf(0.0, boost_fuel - 24.0 * delta)
				_cam_shake = maxf(_cam_shake, 0.14)
			else:
				boost_fuel = minf(100.0, boost_fuel + 18.0 * float(mults["eng"]) * delta)

			var alt_agl: float = maxf(0.0, global_position.y - bottom_offset)
			var base_spd: float = (float(ship_spec.get("boost_speed", 285.0)) if boosting else float(ship_spec.get("speed", 162.0))) * _upgrade_spd_mult * damage.thrust()
			# Deep-space supercruise multiplier above the wide atmosphere band!
			if alt_agl > 1080.0:
				base_spd *= (2.4 if boosting else 1.65)
			if gear_down and alt_agl < 32.0:
				base_spd = minf(base_spd, 34.0)
			var target_spd: float = forward_speed
			var fwd: Vector3 = -global_basis.z
			var up_b: Vector3 = global_basis.y
			var spd_now: float = velocity.length()

			# Atmosphere density, real AoA, Lift, Induced Drag & Re-entry Turbulence
			_air_density = clampf(1.0 - smoothstep(140.0, 960.0, alt_agl), 0.0, 1.0)
			if alt_agl > 1120.0:
				_atmo_phase = "orbit"
			elif alt_agl > 480.0:
				_atmo_phase = "reentry" if velocity.y < -8.0 else "exit"
			else:
				_atmo_phase = "surface"

			var veil_band: float = 1.0 - clampf(absf(alt_agl - 900.0) / 260.0, 0.0, 1.0)
			_atmo_veil = smoothstep(0.0, 1.0, veil_band)
			_reentry_heat = clampf(veil_band * clampf(-velocity.y / 28.0, 0.0, 1.0), 0.0, 1.0) if _atmo_phase == "reentry" else 0.0
			if _atmo_veil > 0.15:
				_cam_shake = maxf(_cam_shake, _atmo_veil * (0.22 + _reentry_heat * 0.36))

			var vtol_y: float = 0.0
			# With the gear out the ship brakes its own fall near the ground
			var sink_max: float = clampf(systems.ground_gap() * 0.8, 4.0, 45.0) if gear_down else 45.0
			if Input.is_action_pressed("crouch"):
				vtol_y = -minf(24.0, sink_max)
			elif Input.is_action_pressed("jump"):
				vtol_y = 24.0 if not gear_down else clampf(systems.ground_gap() * 0.8, 6.0, 24.0)
			# +28% Orbital Ascent Thrust Assist when pitched steeply skyward so entering orbit is effortless!
			var vertical_climb: bool = (fwd.y > 0.45 and (gas_held or boosting))
			var ascent_mult: float = 1.28 if vertical_climb else 1.0
			# Car-style direct gas/brake pedal response (influences velocity directly, zero throttle lag!)
			if gas_held:
				var tgt_v_gas := fwd * (max_fly_spd * ascent_mult)
				velocity.x = move_toward(velocity.x, tgt_v_gas.x, accel_rate * ascent_mult * delta)
				velocity.z = move_toward(velocity.z, tgt_v_gas.z, accel_rate * ascent_mult * delta)
				if absf(fwd.y) > 0.02:
					velocity.y = move_toward(velocity.y, tgt_v_gas.y, accel_rate * ascent_mult * delta)
				if vertical_climb:
					velocity = velocity.lerp(tgt_v_gas, 1.0 - exp(-2.4 * delta))
			elif brake_held:
				velocity = velocity.move_toward(Vector3.ZERO, brake_rate * delta)
				forward_speed = maxf(0.0, velocity.dot(fwd))
				throttle = clampf(forward_speed / maxf(max_fly_spd, 1.0), 0.0, 1.0)
			elif coupled_mode:
				# The engines stop the ship. With broken ones it glides on.
				var slower: Vector3 = velocity.limit_length(coast_drag(velocity.length()) * (1.0 - damage.sink()) * delta)
				velocity -= slower if is_zero_approx(vtol_y) else Vector3(slower.x, 0.0, slower.z)

			var fwd_spd: float = maxf(0.0, velocity.dot(fwd))
			var flight_spd: float = maxf(fwd_spd, Vector2(velocity.x, velocity.z).length())
			# The engines carry a slow ship. Only broken ones let it sink.
			var grav_factor: float = (1.0 - smoothstep(LOW_SPEED_GRAV_FULL, LOW_SPEED_GRAV_ZERO, flight_spd)) * damage.sink()
			still = not gas_held and not boosting and is_zero_approx(vtol_y) and velocity.length() < 2.5

			if coupled_mode:
				var desired_vel: Vector3 = fwd * target_spd + Vector3(0.0, vtol_y, 0.0)
				var turning_hard: bool = (absf(_yaw_vel) + absf(_pitch_vel)) > 1.35
				var accel: float = (2.1 if (boosting or turning_hard) else 4.8) * (0.85 + _air_density * 0.35)
				var blend_k: float = 1.0 - exp(-accel * delta)
				if still and grav_factor <= 0.001:
					# Hangs in the air (or in space) and sways a little
					_ap_noise_t += delta
					var t_ap: float = _ap_noise_t
					var ap_wobble := Vector3(sin(t_ap * 0.41) * 0.45, sin(t_ap * 0.53) * 0.35, cos(t_ap * 0.37) * 0.40)
					velocity = velocity.lerp(ap_wobble, 1.0 - exp(-4.2 * delta))
				else:
					velocity.x = lerpf(velocity.x, desired_vel.x, blend_k)
					velocity.z = lerpf(velocity.z, desired_vel.z, blend_k)
					if grav_factor <= 0.001 or vtol_y > 0.1 or _air_density <= 0.05:
						velocity.y = lerpf(velocity.y, desired_vel.y, blend_k)
					elif desired_vel.y > 1.5:
						velocity.y = lerpf(velocity.y, desired_vel.y, blend_k)
						velocity.y -= 9.8 * _air_density * grav_factor * delta
					else:
						velocity.y = maxf(velocity.y - 9.8 * _air_density * grav_factor * delta, -45.0)
			else:
				# Decoupled Newtonian 6-DOF: thrust adds force along nose without erasing drift!
				velocity += (fwd * (throttle * 68.0 * float(mults["eng"])) + Vector3(0.0, vtol_y * 1.15, 0.0)) * delta
				if boosting:
					velocity += fwd * 54.0 * delta
				var drag_k: float = 0.18 + _air_density * 0.22
				velocity.x = lerpf(velocity.x, 0.0, 1.0 - exp(-drag_k * delta))
				velocity.z = lerpf(velocity.z, 0.0, 1.0 - exp(-drag_k * delta))
				if grav_factor <= 0.001 or _air_density <= 0.05 or vtol_y > 0.1:
					velocity.y = lerpf(velocity.y, 0.0, 1.0 - exp(-drag_k * delta))
				else:
					velocity.y = maxf(velocity.y - 9.8 * _air_density * grav_factor * delta, -45.0)
				if velocity.length() > base_spd * 1.45:
					velocity = velocity.normalized() * (base_spd * 1.45)

			# Real aerodynamic Angle of Attack, Lift, Induced Drag & Pre-Stall Buffet!
			_stall_warning = false
			if spd_now > 2.0:
				var air_dir: Vector3 = velocity / spd_now
				_aoa_deg = rad_to_deg(asin(clampf(-air_dir.dot(up_b), -1.0, 1.0)))
				if _air_density > 0.15 and not gear_down:
					var stalled: bool = grav_factor > 0.1 and absf(_aoa_deg) > 19.0 and spd_now < 20.0
					_stall_warning = stalled
					if absf(_aoa_deg) >= 6.0 or stalled:
						var aoa_rad: float = deg_to_rad(_aoa_deg)
						var cl: float = clampf(aoa_rad * 2.1, -1.2, 1.2) * (0.35 if stalled else 1.0)
						var cd: float = 0.018 + 0.055 * cl * cl
						var q_dyn: float = 0.5 * _air_density * spd_now * spd_now * 0.0022
						var lift_dir: Vector3 = air_dir.cross(global_basis.x).normalized()
						velocity += (lift_dir * (q_dyn * cl) - air_dir * (q_dyn * cd)) * delta
					if stalled and not gas_held and not boosting and fwd.y <= 0.30:
						_cam_shake = maxf(_cam_shake, 0.32)
						rotate_object_local(Vector3.RIGHT, -0.35 * delta)
			else:
				_aoa_deg = 0.0

			if _liftoff_grace > 0.0:
				velocity.y = maxf(velocity.y, 6.0)
			elif gear_down and velocity.y < -sink_max and velocity.length() < 40.0:
				velocity.y = move_toward(velocity.y, -sink_max, 60.0 * delta)
			var pre_vel: Vector3 = velocity
			move_and_slide()
			for ci in get_slide_collision_count():
				var col: KinematicCollision3D = get_slide_collision(ci)
				var cn: Vector3 = col.get_normal()
				var impact_spd: float = maxf(0.0, -pre_vel.dot(cn))
				var collider := col.get_collider() as Node
				if collider != null and collider != self and (collider.has_method("apply_ship_collision") or collider.has_method("receive_projectile_hit")):
					if _crash_cooldown <= 0.0 and impact_spd >= 6.0:
						if collider.has_method("apply_ship_collision"):
							collider.call("apply_ship_collision", impact_spd, col.get_position())
						elif collider.has_method("receive_projectile_hit"):
							collider.call("receive_projectile_hit", clampf(impact_spd * 3.5, 25.0, 220.0), col.get_position(), "heavy_cannon")
						apply_crash_impact(cn, col.get_position(), impact_spd, pre_vel)
						break
				# Planet ground contact: NEVER bounce off planets! Either land softly or take real damage & skid/settle.
				if cn.y > 0.55:
					if impact_spd < 18.0 and (gas_held or _liftoff_grace > 0.0):
						velocity = pre_vel.slide(cn) + Vector3.UP * 5.0
						break
					velocity.y = minf(velocity.y, 0.0)
					if impact_spd < 18.0:
						gear_down = true
						velocity.x *= 0.72
						velocity.z *= 0.72
						rotation.x = lerp_angle(rotation.x, 0.0, 0.35)
						rotation.z = lerp_angle(rotation.z, 0.0, 0.35)
						if velocity.length() <= 14.0:
							_touch_down("Touchdown — press %s to exit seat" % InputPromptHelper.key_label(&"force_push", "F"))
						break
					if _crash_cooldown <= 0.0:
						apply_crash_impact(cn, col.get_position(), impact_spd, pre_vel)
						break
					continue
				if _crash_cooldown <= 0.0 and impact_spd >= 9.5:
					apply_crash_impact(cn, col.get_position(), impact_spd, pre_vel)
					break
			_check_touchdown()

			if Input.is_action_pressed("attack_primary") and GameSettings.mouse_captured():
				fire_laser()

	if is_landed or systems.landing_assist:
		steering.follow(delta)
	if _chase_cam != null:
		var lag_offset := Vector3(clampf(-_yaw_vel * 0.55, -2.2, 2.2), clampf(_pitch_vel * 0.45, -1.5, 1.5), 1.4 if boosting else 0.0)
		var shake_on: bool = (GameSettings == null or GameSettings.camera_shake_enabled)
		var shake_vec := (Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * (_cam_shake * 0.35)) if shake_on else Vector3.ZERO
		_chase_offset = _chase_offset.lerp(_chase_base_pos * _zoom() + lag_offset + shake_vec, 1.0 - exp(-8.0 * delta))
		steering.place_cameras(_chase_offset, damage.out_of_control())
		var base_ship_fov: float = clampf((GameSettings.fov_deg - 6.0) if GameSettings != null else 70.0, 58.0, 99.0)
		var target_fov: float = (base_ship_fov + 22.0) if boosting else (base_ship_fov + clampf(absf(throttle), 0.0, 1.0) * 10.0)
		_chase_cam.fov = lerpf(_chase_cam.fov, target_fov, 1.0 - exp(-6.0 * delta))
	if _cockpit_cam != null and GameSettings != null:
		_cockpit_cam.fov = lerpf(_cockpit_cam.fov, GameSettings.fov_deg + (6.0 if boosting else 0.0), 1.0 - exp(-6.0 * delta))

	if _trail_fx != null:
		_trail_fx.emitting = (not is_landed) and (absf(throttle) > 0.10 or boosting)

	# Animate physical 1P cockpit sticks & throttle lever smoothly!
	if _stick_l != null:
		_stick_l.rotation.x = clampf(_pitch_vel * 0.16, -0.28, 0.28)
		_stick_l.rotation.z = clampf(_roll_vel * 0.14, -0.26, 0.26)
	if _stick_r != null:
		_stick_r.rotation.x = clampf(_pitch_vel * 0.16, -0.28, 0.28)
		_stick_r.rotation.z = clampf(_roll_vel * 0.14, -0.26, 0.26)
	if _throttle_lever != null:
		_throttle_lever.rotation.x = lerpf(0.26, -0.32, clampf(throttle, 0.0, 1.0))

	_animate_sfoils(delta)
	if _engine_audio != null and _engine_audio.playing:
		var is_cap_a: bool = bool(ship_spec.get("capital_class", false))
		var base_p: float = 0.44 if is_cap_a else 0.68
		_engine_audio.pitch_scale = clampf(base_p + absf(throttle) * (0.30 if is_cap_a else 0.72) + (0.14 if boosting else 0.0), 0.38, 1.75)

	_pick_lock_target()
	_emit_telemetry()


func apply_crash_impact(col_normal: Vector3, hit_pos: Vector3, impact_speed: float, pre_vel: Vector3 = Vector3.ZERO) -> float:
	_crash_cooldown = 0.45
	var n: Vector3 = col_normal.normalized() if col_normal.length_squared() > 0.001 else Vector3.UP
	var in_vel: Vector3 = pre_vel if pre_vel.length_squared() > 0.01 else velocity
	var loc_hit: Vector3 = to_local(hit_pos)
	var head_on: float = absf(in_vel.normalized().dot(n)) if in_vel.length() > 1.0 else 0.5
	var is_cap_c: bool = bool(ship_spec.get("capital_class", false))
	var wing_thresh: float = 12.0 if is_cap_c else (4.2 if bool(ship_spec.get("walkable", false)) else 2.1)
	var is_wing_scrape: bool = absf(loc_hit.x) >= wing_thresh or head_on < 0.42

	if n.y > 0.55:
		# Planet ground impact: absorb vertical velocity completely — never bounce skyward!
		velocity = Vector3(in_vel.x, 0.0, in_vel.z) * 0.32
		forward_speed *= 0.25
		throttle *= 0.25
		rotation.x = lerp_angle(rotation.x, 0.0, 0.45)
		rotation.z = lerp_angle(rotation.z, 0.0, 0.45)
		_pitch_vel = 0.0
		_roll_vel = 0.0
	else:
		velocity = in_vel.bounce(n) * (0.28 if is_wing_scrape else 0.22)
		velocity.y = minf(velocity.y, 0.0)
		forward_speed *= (0.62 if is_wing_scrape else 0.30)
		throttle *= (0.62 if is_wing_scrape else 0.30)
		if is_wing_scrape:
			var side_s: float = signf(loc_hit.x) if absf(loc_hit.x) > 0.1 else 1.0
			_roll_vel += side_s * 3.0
			_yaw_vel -= side_s * 1.6
		else:
			_pitch_vel += randf_range(-1.2, 1.2)
			_yaw_vel += randf_range(-1.2, 1.2)
			_roll_vel += randf_range(-1.8, 1.8)
	_cam_shake = clampf(impact_speed / (42.0 if is_wing_scrape else 32.0), 0.28, 1.0)

	var base_dmg: float = clampf((impact_speed - 8.0) * 2.6, 8.0, 180.0)
	var raw_dmg: float = base_dmg * (0.30 if is_wing_scrape else 1.0)
	var shd_abs: float = minf(shields, raw_dmg)
	shields -= shd_abs
	var hull_dmg: float = raw_dmg - shd_abs
	hull = maxf(0.0, hull - hull_dmg)
	damage.hit(loc_hit, hull_dmg)
	# Used up, but not smashed: a slow crash leaves a wreck, a scrape in the air sends the ship down
	var wreck: bool = hull <= 0.0 and not is_cap_c and not is_landed and impact_speed < ShipDamage.HARD_IMPACT and n.y > 0.55
	if hull <= 0.0 and not wreck and impact_speed < ShipDamage.HARD_IMPACT and damage.can_go_down():
		damage.start_fall()
	var sev: String = VehicleCrashFX.compute_severity(impact_speed, true, 1.0 if wreck else hull)
	if is_wing_scrape and hull > 0.0 and sev == "catastrophic":
		sev = "hard"
	var p_dmg: float = 0.0 if (is_wing_scrape and hull > 0.0) else VehicleCrashFX.compute_pilot_damage(impact_speed, true, hull)

	if is_inside_tree():
		var parent_node: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else (get_tree().root if get_tree() != null else null)
		if parent_node != null:
			VehicleCrashFX.spawn_impact_vfx(parent_node, hit_pos, sev)
	if (sev == "hard" and not is_wing_scrape) or hull < max_hull * 0.50:
		VehicleCrashFX.attach_fire_plume(self, Vector3(0.0, 1.4, 1.2))
	AudioDirector.play_sfx("ship_explosion", -6.0 if is_wing_scrape else (-3.0 if sev != "catastrophic" else 0.0), 0.08)
	GameEvents.toast_message.emit(("Wingtip scrape! -%d" if is_wing_scrape else "Hull impact! -%d (%s)") % ([int(round(raw_dmg))] if is_wing_scrape else [int(round(raw_dmg)), sev.to_upper()]))

	if p_dmg > 0.0:
		pilot_impact_damage.emit(p_dmg, (not is_wing_scrape) and sev == "catastrophic" and impact_speed >= 58.0)
	if (sev == "catastrophic" and not is_wing_scrape) or hull <= 0.0 and not wreck:
		if is_destroyed:
			return raw_dmg
		is_destroyed = true
		pilot_active = false
		controls_locked = true
		is_landed = true
		_clear_hull_fires()
		if _model_root != null:
			_model_root.visible = false
		if is_inside_tree():
			var p_wreck: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else (get_tree().root if get_tree() != null else null)
			if p_wreck != null:
				VehicleCrashFX.spawn_wreckage_breakup(p_wreck, global_transform, in_vel, Color(0.56, 0.54, 0.50), 1.35 if bool(ship_spec.get("walkable", false)) else 0.95)
		cruise_active = false
		cruise_velocity = Vector3.ZERO
		holds_still = false
		velocity = Vector3.ZERO
		ship_destroyed.emit()
	elif wreck:
		damage.crash_land()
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
	var target_t: float = 1.0 if sfoils_open else 0.0
	_sfoil_t = move_toward(_sfoil_t, target_t, delta * 0.95)
	var eased: float = _sfoil_t * _sfoil_t * (3.0 - 2.0 * _sfoil_t)
	_sfoil_angle = deg_to_rad(16.0) * eased
	_turn_sfoils(_sfoil_nodes, _sfoil_angle)


## The open wings of a computer-flown ship: they only close on the ground. Other ships have no such parts.
static func open_sfoils(model: Node) -> void:
	_turn_sfoils(model.find_children("SFoil_??", "Node3D", true, false), deg_to_rad(16.0))


static func _turn_sfoils(foils: Array, angle: float) -> void:
	for n: Node3D in foils:
		var nm: String = str(n.name)
		var sx: float = -1.0 if nm.contains("L") else 1.0
		var sz: float = 1.0 if nm.contains("T") else -1.0
		n.rotation.z = sx * sz * angle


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
	if is_destroyed or not pilot_active or controls_locked or remote_driven or _laser_cd > 0.0:
		return
	if bool(ship_spec.get("has_sfoils", false)) and not is_landed and not sfoils_open:
		set_sfoils_open(true, false)
	if damage.weapons_out():
		_laser_cd = 1.5
		GameEvents.toast_message.emit("Weapons are out, only torpedoes work")
		return
	var mults: Dictionary = power_router.get_multipliers()
	_laser_cd = 0.16 / maxf(0.6, float(mults["wep"])) / lerpf(0.4, 1.0, float(damage.parts["weapons"]))
	_laser_side = -_laser_side
	_cam_shake = maxf(_cam_shake, 0.09)
	var fwd: Vector3 = steering.gun_dir()
	var is_cap_f: bool = bool(ship_spec.get("capital_class", false))
	var slen_f: float = float(ship_spec.get("ship_length", 10.0))
	var spread_x: float = (slen_f * 0.16) if is_cap_f else 2.6
	var cp_z: float = absf((ship_spec.get("cockpit_pos", Vector3.ZERO) as Vector3).z)
	var fwd_off: float = maxf(cp_z + 2.6, (slen_f * 0.42) if is_cap_f else 4.2)
	var muzzle: Vector3 = global_position + global_basis.x * (spread_x * _laser_side) + fwd * fwd_off
	var dmg: float = float(ship_spec.get("laser_damage", 24.0)) * float(mults["wep"]) * _upgrade_dmg_mult
	_spawn_laser_bolt(muzzle, fwd, dmg, is_cap_f)
	FightSync.tell_shot("laser", muzzle, fwd, is_cap_f)
	AudioDirector.play_sfx("ship_laser", -2.5 if is_cap_f else -4.0, 0.06, 0.65 if is_cap_f else 1.0)


# dmg 0: only drawn, the shot of a friend
func _spawn_laser_bolt(origin: Vector3, dir: Vector3, dmg: float, is_heavy: bool = false) -> void:
	var bolt := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.48 if is_heavy else 0.18
	bm.bottom_radius = 0.48 if is_heavy else 0.18
	bm.height = 18.0 if is_heavy else 7.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bcol: Color = Color(0.28, 0.88, 1.0) if is_heavy else Color(1.0, 0.28, 0.22)
	mat.albedo_color = bcol
	mat.emission_enabled = true
	mat.emission = bcol
	mat.emission_energy_multiplier = 5.5 if is_heavy else 4.5
	bm.material = mat
	bolt.mesh = bm
	var bolt_parent: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	bolt_parent.add_child(bolt)
	bolt.global_position = origin
	bolt.look_at(origin + dir, Vector3.UP)
	bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var best_hit: Node3D = null
	var best_dist: float = 340.0 if is_heavy else 280.0
	var targets: Array = get_tree().get_nodes_in_group("targetable_ships")
	if targets.is_empty():
		targets = get_tree().get_nodes_in_group("enemy_starfighters")
	for node in targets:
		var e := node as Node3D
		if e == null or e == self or not e.visible:
			continue
		if e.get("is_dead") == true:
			continue
		var rel: Vector3 = e.global_position - origin
		var proj: float = rel.dot(dir)
		if proj < 0.0 or proj > best_dist:
			continue
		var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 7.8
		if (rel - dir * proj).length() <= hit_r:
			best_dist = proj
			best_hit = e
	var end_p: Vector3 = origin + dir * (best_dist if best_hit != null else 260.0)
	var tw := bolt.create_tween()
	var bolt_spd: float = maxf(340.0, velocity.length() + 260.0)
	tw.tween_property(bolt, "global_position", end_p, maxf(0.06, best_dist / bolt_spd))
	tw.tween_callback(func() -> void:
		if best_hit != null and is_instance_valid(best_hit) and dmg > 0.0:
			var cal: String = "heavy_cannon" if is_heavy else "fighter_laser"
			if best_hit.has_method("receive_projectile_hit"):
				best_hit.call("receive_projectile_hit", dmg, end_p, cal)
			elif best_hit.has_method("apply_damage"):
				best_hit.call("apply_damage", dmg)
			GameEvents.hit_confirmed.emit(false)
		bolt.queue_free())


func fire_torpedo() -> void:
	if is_destroyed or not pilot_active or controls_locked or remote_driven or _torp_cd > 0.0 or torpedoes <= 0:
		return
	torpedoes -= 1
	_torp_cd = 1.15
	_cam_shake = maxf(_cam_shake, 0.24)
	AudioDirector.play_sfx("torpedo_fire", -1.5, 0.04)
	var from: Vector3 = global_position - global_basis.z * 5.0 - global_basis.y * 1.2
	var dir: Vector3 = steering.gun_dir()
	var to: Vector3 = from + dir * ProtonTorpedo.RANGE
	var tgt: Node3D = _locked_target if is_instance_valid(_locked_target) else null
	if tgt != null:
		AudioDirector.play_sfx("torpedo_lock", -3.0, 0.02)
		to = tgt.global_position
	else:
		GameEvents.toast_message.emit("Torpedo fired (no target lock)")
	var speed: float = ProtonTorpedo.SPEED + maxf(0.0, velocity.dot(dir))
	FightSync.tell_shot("torpedo", from, to, speed)
	var torp := ProtonTorpedo.fire(get_tree().current_scene if get_tree().current_scene != null else get_tree().root, from, to, speed, tgt)
	for sb in _solid_hull_bodies:
		if is_instance_valid(sb):
			torp.ignore.append(sb.get_rid())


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
		"forward_speed": forward_speed,
		"throttle": throttle,
		"aim_reticle_offset": steering.gun_mark(),
		"boost": boost_fuel,
		"altitude": maxf(0.0, global_position.y - bottom_offset),
		"vsi": velocity.y,
		"aoa_deg": _aoa_deg,
		"air_density": _air_density,
		"coupled_mode": coupled_mode,
		"still": still and not is_landed,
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
		"fire_count": _active_fires.size(),
		"torpedoes": torpedoes,
		"power_mode": power_router.get_label(),
		"heading_deg": heading_deg,
		"pitch_deg": pitch_deg,
		"roll_rad": atan2(global_basis.x.y, global_basis.y.y),
		"has_sfoils": bool(ship_spec.get("has_sfoils", false)),
		"sfoils_open": sfoils_open,
		"sfoil_angle_deg": rad_to_deg(_sfoil_angle),
		"has_target": has_target,
		"target_node": _locked_target,
		"lead_world_pos": lead_pt,
	})
