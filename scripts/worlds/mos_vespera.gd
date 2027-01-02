extends Node3D

# UNIFIED SEAMLESS SINGLE-WORLD: Kessara (Mos Vespera + 2 Flyable Outposts) <-> Live Walkable Ship <-> Atmosphere <-> Orbit!
# ZERO scene reloads when boarding, walking inside your ship cabin (looking out the REAL panoramic window!),
# lifting off, flying to Crimson Mesa or Twin-Spire Dune Oasis, climbing seamlessly into starry orbit,
# fighting TIE fighters, or engaging hyperspace to Ignis Prime / Virelia!

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const HERO_SCENE := preload("res://scenes/player/hero.tscn")
const REMOTE_HERO_SCENE := preload("res://scenes/player/remote_hero.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const FLIGHT_HUD_SCENE := preload("res://scenes/flight/flight_hud.tscn")
const SHIP_SCENE := preload("res://scenes/ships/player_ship.tscn")
const STUDIO_SCENE := preload("res://scenes/studio/blueprint_studio.tscn")
const WORKBENCH_SCENE := preload("res://scenes/building/fabrication_workbench.tscn")

const CITY: Dictionary = KessaraPlaces.CITY
const PAD_TERMINAL_POS: Vector3 = CITY["shipyard_terminal"] + Vector3(0.0, 0.9, 0.0)
const PAD_SHIP_POS: Vector3 = CITY["pad_ship"]
const CAPITAL_DOCK_POS: Vector3 = CITY["capital_dock"]
const CAPITAL_TERM_POS: Vector3 = CITY["capital_terminal"]
const SPEEDER_TERM_POS: Vector3 = CITY["speeder_terminal"]
const SPEEDER_BAY_POS: Vector3 = CITY["speeder_bay"]
const EXILE_QUARTERS_SPAWN: Vector3 = CITY["exile_quarters_spawn"]
const ORBIT_ALT_START: float = 600.0
const ORBIT_ALT_FULL: float = 1150.0
const ORBIT_CENTER_Y: float = 2600.0
const ATMO_SWAP_UP_Y: float = 980.0
const ATMO_SWAP_DOWN_Y: float = 920.0  # the planet in space ends just below, see UnifiedSpaceSector
const INTERPLANETARY_PLANET_DIST: float = 18500.0
const PLANET_ARRIVAL_DIST: float = 3700.0  # flying this close to another planet brings you into its orbit
const DEEP_SPACE_FLOOR_Y: float = 1700.0

const ORBIT_CORRIDORS: Dictionary = {
	"kessara": {
		"ignis": Vector3(0.88, 0.04, -0.47),
		"virelia": Vector3(0.55, -0.03, 0.83),
	},
	"ignis": {
		"kessara": Vector3(-0.88, -0.04, 0.47),
		"virelia": Vector3(-0.32, -0.02, 0.94),
	},
	"virelia": {
		"kessara": Vector3(-0.55, 0.03, -0.83),
		"ignis": Vector3(0.32, 0.02, -0.94),
	},
}

const PLANET_THEMES: Dictionary = {
	"kessara": {"name": "Kessara",     "color": Color(0.76, 0.48, 0.28), "atmo": Color(0.95, 0.68, 0.42), "sun": Color(1.0, 0.78, 0.52)},
	"ignis":   {"name": "Ignis Prime", "color": Color(0.26, 0.16, 0.14), "atmo": Color(0.96, 0.36, 0.14), "sun": Color(1.0, 0.62, 0.36)},
	"virelia": {"name": "Virelia",     "color": Color(0.24, 0.42, 0.36), "atmo": Color(0.38, 0.84, 0.72), "sun": Color(0.78, 0.94, 0.98)},
}

var _cantina_music: AudioStreamPlayer3D
var _hero: HeroController
var _hud: WildSpaceHUD
var _flight_hud: FlightHUD
var _active_ship: SixDofShip
var _pad_ship: SixDofShip
var _capital_ship: SixDofShip
var _boarded_ship: SixDofShip
var _selected_pad_ship_id: String = "yt1300"
var _selected_capital_ship_id: String = "cr90_corvette"
var _hangar_ship: SixDofShip
var _hangar_ships: Array[SixDofShip] = []
var _hangar_dock_xfs: Dictionary = {}
var _hangar_ship_id: String = "xwing"
var _hangar_ship_docked: bool = false
var _near_hangar_ship: SixDofShip
const BAY_CALL: float = 400.0  # this close a small ship can open the hangar door by radio
const BAY_PULL: float = 30.0  # this far behind the open hangar a small ship already moves along with the big one
var _carried: SixDofShip  # the piloted small ship in or behind the hangar
var _carrier: SixDofShip  # the big ship it moves along with, the own one or a friend's (a ghost of CoopSync)
var _riding: bool = false  # on foot in a friend's flying ship
var _ride_xf: Transform3D  # where that was a tick ago
var _bays_before: Dictionary = {}  # big ship -> where it was a tick ago
var _guest_bays: Dictionary = {}  # own ship that stands in a friend's hangar -> that big ship
var _carry_vel: Vector3
var _hangar_dock_local_xf: Transform3D = Transform3D.IDENTITY
var _controlled_ship: SixDofShip
var _shipyard_mode: String = "standard"
var _glb_cache: Dictionary = {}
var _world_built: bool = false
var _boot_layer: CanvasLayer
var _boot_loading_ui: LoadingScreen
var _interact_highlight_mat: ShaderMaterial
var _highlighted_node: Node3D
var _last_music_key: String = ""
var _active_speeder: HoverVehicle
var _left_speeder: HoverVehicle  # while an animal is ridden, which then is the active one
var _keeper: AnimalKeeper
var _jawas: JawaKeeper
var _near_prompt := ""
var _orbital_planet_sphere: MeshInstance3D
var _orbital_planet_atmo: MeshInstance3D
var _orbital_planet_shader: Shader
var _orbital_atmo_shader: Shader
var _orbital_moon_shader: Shader
var _selected_speeder_id: String = "speeder_74z"
var _stylized_shader: Shader
var _curved_pbr_shader: Shader
var _curved_alpha_shader: Shader
var _curved_mat_cache: Dictionary = {}
var _curved_mesh_cache: Dictionary = {}
var _holo_shader: Shader
var _remote_heroes: Dictionary[int, RemoteHero] = {}
var fight: FightSync
var _coop: CoopSync
var _comms_voice: CommsVoice
var _studio: BlueprintStudio
var _workbench: FabricationWorkbench
var _selected_ship_id: String = "yt1300"
var _ship_station_near: String = ""
var _near_pickup_node: WorldItemPickup
var _hero_aboard_ship: bool = false
var _player_mode: String = "foot"  # "foot" (also as a passenger, see CrewSeats) | "pilot" | "turret" | "vehicle"
var _world_pickups: Dictionary[String, WorldItemPickup] = {}
var _active_turret_idx: int = -1
var _crew: CrewSeats
var _seat_local := Vector3.INF  # where the hero stood, relative to the ship
var _seat_beside := Vector3.INF  # the same outside of a ship that stood at _seat_ship_at
var _seat_ship_at := Vector3.ZERO
var _seat_yaw := 0.0
var _current_system_planet: String = "kessara"
var _jumping: bool = false
var _hyperdrive: Hyperdrive

# Sky / Atmosphere / Orbit elements
var _sky_mat: ProceduralSkyMaterial
var _pano_sky_mat: ShaderMaterial
var _ignis_sky_mat: ShaderMaterial
var _virelia_sky_mat: ShaderMaterial
var _world_env: Environment
var _sun_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _kessara_fill: DirectionalLight3D  # only with the new Kessara
var _light_planet: String = ""  # whose own light is on; empty: the old light of Virelia and space
var _canyon_gas: CanyonGas
var _lava_t: float = 0.0  # seconds the hero has stood in lava
var _lava_safe: Vector3 = Vector3.INF  # last firm ground
var _sky_res: Sky
var _pbr_mat_cache: Dictionary = {}
var _surface_group: Node3D
var _mos_vespera_hub: Node3D
var _terrain_root: Node3D
var _wrap_entries: Array[Dictionary] = []
var _ignis_wrap_entries: Array[Dictionary] = []
var _virelia_wrap_entries: Array[Dictionary] = []
var _planet_stations: Dictionary = {}
var _ignis_group: Node3D
var _virelia_group: Node3D
var _ignis_built: bool = false
var _preparing: bool = false
var _ignis_weather: IgnisWeather
var _virelia_weather: VireliaWeather
var _last_storm: float = 0.0
var _last_dive: float = 0.0
var _virelia_built: bool = false
var _orbit_group: Node3D
var _unified_space: UnifiedSpaceSector
var _space_encounters: SpaceEncounterManager
var _slicing_ui: HackingTerminalUI
var _hijack: BigShipHijack
var _mission_mgr: MissionManager
var _mission_dir: MissionDirector
var _mission_table_ui: MissionTableUI
var _intro_cutscene: IntroCutscene
var _orbital_moons: Array[Node3D] = []
var _orbital_belt_mm: MultiMeshInstance3D
var _orbital_nebula_nodes: Array[Node3D] = []
var _orbital_buoy_nodes: Array[Node3D] = []
var _planet_beacons: Array[Dictionary] = []
var _beacon_root: Node3D
var _moon_primary: MeshInstance3D
var _moon_primary_halo: MeshInstance3D
var _moon_ringed: Node3D
var _moon_crag: MeshInstance3D
var _heat_sys: ImperialHeatSystem
var _bounty_hunt: BountyHunt
var _sky_traffic: SkyTraffic
var _companion_droid: CompanionDroid
var _kessara_shrine: ForceShrine
var _modal_layer: CanvasLayer
var _modal_backdrop: ColorRect
var _sabacc_ui: SabaccTableUI
var _shrine_ui: ForceShrineUI
var _bv_ui: BountyVendorUI
var _bounty_ui: BountyBoardUI
var _wardrobe_ui: CharacterCustomizerPanel
var _shipyard_ui: ShipyardSelectorUI
var _vehicle_ui: VehicleSelectorUI
var _surface_map: PlanetSurfaceMap
var _surface_map_layer: CanvasLayer
var _in_orbit_view: bool = false
var _waypoint_beacon_3d: MeshInstance3D
var _wp_active: bool = false
var _wp_planet: String = ""
var _wp_world_pos := Vector3.ZERO
var _vehicle_terminals: Array[Dictionary] = []
var _active_vehicle_bay_pos := SPEEDER_BAY_POS
var _active_vehicle_bay_label: String = "Mos Vespera"
var _near_resource: ResourceNode
var _near_shrine: ForceShrine
var _near_house_node: Node3D
var _near_droid: ShipDroid
var _near_droid_ship: SixDofShip
var _near_ramp_ship: SixDofShip
var _near_broken_ship: SixDofShip
var _wrecks := ShipWrecks.new()
var _near_crate: SalvageCrate
var _near_workbench: FabricationWorkbench
var _interact_debounce_t: float = 0.0
var _sync_objects: Dictionary[String, Node3D] = {}
var _vaporator_positions: Array[Vector3] = []
var _near_vap_idx: int = -1
var _barkeep_cd: float = 0.0
var _near_npc_talk: FrontierNPC
var _near_vehicle_term_node: Node3D
var _vaporator_nodes: Array[Node3D] = []
var _booth_nodes: Dictionary = {}
var _mission_beacon_3d: MeshInstance3D
const MISSION_BEAM_HEIGHT: float = 420.0
var _stars_mesh: MultiMeshInstance3D
var _distant_planet_mesh: MeshInstance3D
var _distant_planet_atmo: MeshInstance3D
var _sky_top_day := Color(0.24, 0.21, 0.42)
var _sky_hor_day := Color(0.92, 0.58, 0.36)
var _sky_gnd_day := Color(0.62, 0.34, 0.22)
var _sky_space := Color(0.012, 0.016, 0.030)
var _last_wrap_obs_xz: Vector2 = Vector2(1e9, 1e9)
var _last_space_blend: float = -1.0
var _last_sky_alt: float = 0.0
var _last_sky_planet: String = ""
var _orbit_ties: Array[AIStarfighter] = []
var _last_ties_active: int = -1
var _last_orbit_view_applied: int = -1
var _railing_post_xforms: Array[Transform3D] = []
var _interact_scan_accum: float = 1.0
var _last_interact_pos: Vector3 = Vector3(1e9, 1e9, 1e9)
var _last_loc_label: String = ""
var _last_flight_phase: String = ""
var _last_flight_landed: bool = true
var _mouse_free: bool = false  # an open screen shows the mouse; losing focus frees it too, so noted before that


const BUILD_STEPS: Array[String] = [
	"Preparing light and colors...",
	"Lighting the twilight sky...",
	"Sculpting Kessara canyon terrain...",
	"Building Mos Vespera architecture...",
	"Hanging lanterns over the streets...",
	"Stocking the bazaar...",
	"Placing cantina holos & salvage...",
	"Waking up townspeople & patrols...",
	"Raising the moons...",
	"Getting your hero ready...",
	"Staging shipyard, drydock & speeders...",
	"Listening for desert winds...",
]


func _ready() -> void:
	if DisplayServer.get_name().begins_with("headless"):
		for i in BUILD_STEPS.size():
			_run_build_step(i)
		_world_built = true
	else:
		_mount_boot_overlay()
		call_deferred("_build_world_async")


func _mount_boot_overlay() -> void:
	_boot_layer = CanvasLayer.new()
	_boot_layer.name = "WorldBootOverlay"
	_boot_layer.layer = 100
	_boot_loading_ui = LoadingScreen.new()
	_boot_loading_ui.external_progress_mode = true
	_boot_layer.add_child(_boot_loading_ui)
	_boot_loading_ui.set_cancel_visible(false)
	_boot_loading_ui.set_external_progress(0.0, "%s (1/%d)" % [BUILD_STEPS[0], BUILD_STEPS.size()])
	add_child(_boot_layer)


func _build_world_async() -> void:
	for i in BUILD_STEPS.size():
		if _boot_loading_ui != null:
			_boot_loading_ui.set_external_progress(float(i) / float(BUILD_STEPS.size()), "%s (%d/%d)" % [BUILD_STEPS[i], i + 1, BUILD_STEPS.size()])
		await get_tree().process_frame
		_run_build_step(i)
		if _boot_loading_ui != null:
			_boot_loading_ui.set_external_progress(float(i + 1) / float(BUILD_STEPS.size()), "%s (%d/%d)" % [BUILD_STEPS[i], i + 1, BUILD_STEPS.size()])
	_world_built = true
	if _boot_layer != null:
		var tw := create_tween()
		for ch in _boot_layer.get_children():
			if ch is CanvasItem:
				tw.parallel().tween_property(ch, "modulate:a", 0.0, 0.25)
		await tw.finished
		if is_instance_valid(_boot_layer):
			_boot_layer.queue_free()
			_boot_layer = null
			_boot_loading_ui = null
	_sync_active_music()
	if _hero != null and _hero.stats != null and not _hero.stats.seen_intro_cutscene:
		trigger_intro_cutscene(false)


func _run_build_step(step_idx: int) -> void:
	match step_idx:
		0:
			_stylized_shader = load("res://assets/shaders/stylized_pbr.gdshader") as Shader
			_curved_pbr_shader = load("res://assets/shaders/curved_world_pbr.gdshader") as Shader
			_curved_alpha_shader = load("res://assets/shaders/curved_world_alpha.gdshader") as Shader
			_holo_shader = load("res://assets/shaders/hologram_crt.gdshader") as Shader
			_surface_group = Node3D.new()
			_surface_group.name = "KessaraSurface"
			add_child(_surface_group)
			_mos_vespera_hub = Node3D.new()
			_mos_vespera_hub.name = "MosVesperaHub"
			_surface_group.add_child(_mos_vespera_hub)
			_ignis_group = Node3D.new()
			_ignis_group.name = "IgnisSurface"
			_ignis_group.visible = false
			add_child(_ignis_group)
			_virelia_group = Node3D.new()
			_virelia_group.name = "VireliaSurface"
			_virelia_group.visible = false
			add_child(_virelia_group)
			_orbit_group = Node3D.new()
			_orbit_group.name = "OrbitalLayer"
			add_child(_orbit_group)
		1:
			_setup_lighting_and_sky()
		2:
			_build_ground_and_outposts()
		3:
			_place_architecture_and_props()
		4:
			_build_catenary_lanterns_and_godrays()
		5:
			_scatter_bazaar_multimesh_props()
		6:
			_place_cantina_holos()
			_spawn_salvage_crates()
		7:
			_spawn_kessara_m5_stations()
			_spawn_npcs_and_enemies()
			DailyLife.start("mos_vespera", _mos_vespera_hub)
			_surface_group.add_child(CreatureWorld.new("kessara"))
		8:
			_build_orbital_layer()
		9:
			_spawn_player_and_hud()
			_setup_m5_systems_and_modals()
			_place_workbench_and_studio()
		10:
			_setup_shipyard_pad()
			_setup_speeder_bay()
			_keeper = AnimalKeeper.new(self)
			add_child(_keeper)
			_jawas = JawaKeeper.new(self)
			add_child(_jawas)
			_crew = CrewSeats.new(self)
			add_child(_crew)
			var look := Timer.new()  # once a second: is there a camp the hero has not seen before?
			look.autostart = true
			look.timeout.connect(_look_for_camps)
			add_child(look)
			_wire_coop_networking()
			GameEvents.item_drop_requested.connect(_on_local_item_drop_requested)
			GameEvents.enemy_defeated.connect(_on_enemy_defeated)
			GameEvents.modular_loadout_applied.connect(_on_modular_loadout_applied)
			GameEvents.player_death_state_changed.connect(_on_hero_death_state_changed)
		11:
			_wrap_entries.append({"node": _mos_vespera_hub, "base_xz": Vector2.ZERO})
			CurvedWorldHelper.apply_recursive(_surface_group)
			if _terrain_root != null:
				CurvedWorldHelper.apply_recursive(_terrain_root)
			if _hero != null and _hero.get("model_root") != null:
				CurvedWorldHelper.apply_recursive(_hero.get("model_root") as Node)
			if _sky_traffic != null:
				CurvedWorldHelper.apply_recursive(_sky_traffic)
			if _companion_droid != null:
				CurvedWorldHelper.apply_recursive(_companion_droid)
			if _active_speeder != null:
				CurvedWorldHelper.apply_recursive(_active_speeder)
			for grp_c in ["salvage_crates", "force_telekinesis_props", "force_pushable", "world_pickups"]:
				for gn in get_tree().get_nodes_in_group(grp_c):
					CurvedWorldHelper.apply_recursive(gn)
			AudioDirector.play_ambience("mos_vespera_ambience", -9.0)


func _setup_lighting_and_sky() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "TwinSunKey"
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 52.0
	add_child(_sun_light)

	var fill := DirectionalLight3D.new()
	fill.name = "CanyonBounceFill"
	fill.rotation_degrees = Vector3(-16.0, 128.0, 0.0)
	fill.light_color = Color(0.44, 0.36, 0.84)
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	add_child(fill)
	_fill_light = fill
	if KessaraPlaces.USE_NEW:
		_kessara_fill = DirectionalLight3D.new()
		_kessara_fill.name = "KessaraFill"
		add_child(_kessara_fill)

	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = _sky_top_day
	_sky_mat.sky_horizon_color = _sky_hor_day
	_sky_mat.ground_horizon_color = _sky_gnd_day
	_sky_mat.ground_bottom_color = Color(0.26, 0.16, 0.12)
	_sky_mat.sun_angle_max = 18.0
	_sky_mat.sun_curve = 0.14

	# M6.1 / M6.4 Hand-painted Twilight Panorama Skyboxes for all 3 planets (smooth horizon fade!)
	var sky_sh := load("res://assets/shaders/kessara_sky.gdshader") as Shader
	var sky_tex := load("res://assets/textures/kessara/sky_kessara_twilight.png") as Texture2D
	if sky_tex != null and sky_sh != null:
		_pano_sky_mat = ShaderMaterial.new()
		_pano_sky_mat.shader = sky_sh
		_pano_sky_mat.set_shader_parameter("panorama_tex", sky_tex)
		_pano_sky_mat.set_shader_parameter("haze_color", Vector3(0.82, 0.52, 0.42))
		_pano_sky_mat.set_shader_parameter("deep_haze_color", Vector3(0.36, 0.21, 0.16))
		_pano_sky_mat.set_shader_parameter("energy_multiplier", 1.16)
		_pano_sky_mat.set_shader_parameter("space_fade", 0.0)
	if KessaraPlaces.USE_NEW:
		_pano_sky_mat = KessaraLook.sky()
	if sky_sh != null and ResourceLoader.exists("res://assets/textures/worlds/sky_ignis_volcanic.png"):
		var itex := load("res://assets/textures/worlds/sky_ignis_volcanic.png") as Texture2D
		if itex != null:
			_ignis_sky_mat = ShaderMaterial.new()
			_ignis_sky_mat.shader = sky_sh
			_ignis_sky_mat.set_shader_parameter("panorama_tex", itex)
			_ignis_sky_mat.set_shader_parameter("haze_color", Vector3(0.76, 0.26, 0.10))
			_ignis_sky_mat.set_shader_parameter("deep_haze_color", Vector3(0.24, 0.08, 0.06))
			_ignis_sky_mat.set_shader_parameter("energy_multiplier", 1.12)
			_ignis_sky_mat.set_shader_parameter("space_fade", 0.0)
	if sky_sh != null and ResourceLoader.exists("res://assets/textures/worlds/sky_virelia_mist.png"):
		var vtex := load("res://assets/textures/worlds/sky_virelia_mist.png") as Texture2D
		if vtex != null:
			_virelia_sky_mat = VireliaLook.sky()

	_sky_res = Sky.new()
	_sky_res.radiance_size = Sky.RADIANCE_SIZE_64
	_sky_res.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_sky_res.sky_material = _pano_sky_mat if _pano_sky_mat != null else _sky_mat

	_world_env = Environment.new()
	_world_env.background_mode = Environment.BG_SKY
	_world_env.sky = _sky_res
	_set_default_light()
	_world_env.ssao_enabled = false
	_world_env.fog_enabled = true
	_world_env.fog_mode = Environment.FOG_MODE_DEPTH
	_world_env.fog_light_color = Color(0.84, 0.54, 0.44)
	_world_env.fog_density = 1.0
	_world_env.fog_depth_begin = 140.0
	_world_env.fog_depth_end = 640.0
	_world_env.fog_depth_curve = 1.35
	_world_env.fog_aerial_perspective = 0.38
	_world_env.fog_sky_affect = 0.0
	_world_env.glow_enabled = true
	_world_env.glow_intensity = 0.48
	_world_env.glow_bloom = 0.09
	_world_env.glow_hdr_threshold = 1.24

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _world_env
	add_child(we)

	if KessaraPlaces.USE_NEW:
		_set_planet_light("kessara")
	else:
		_build_twilight_twin_moons()  # the new sky has its moons painted in
	_apply_graphics_preset_to_world()
	if GameSettings != null and not GameSettings.settings_changed.is_connected(_apply_graphics_preset_to_world):
		GameSettings.dense_forest = false
		GameSettings.settings_changed.connect(_apply_graphics_preset_to_world)


func _set_default_light() -> void:
	_sun_light.rotation_degrees = Vector3(-20.0, -54.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.75, 0.44)
	_sun_light.light_energy = 2.52
	_sun_light.shadow_bias = 0.035
	_sun_light.shadow_normal_bias = 1.25
	_world_env.sky_rotation = Vector3(0.0, deg_to_rad(-18.0), 0.0)
	_world_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_world_env.ambient_light_energy = 0.44
	_world_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_world_env.tonemap_exposure = 0.96
	_world_env.fog_height_density = 0.0


# The redesigned planets have their own sun, sky light and tones; space keeps the old ones.
func _set_planet_light(planet_id: String) -> void:
	_light_planet = planet_id
	_fill_light.visible = planet_id == ""
	_kessara_fill.visible = planet_id != ""
	_world_env.tonemap_exposure = 1.0
	if planet_id == "kessara":
		KessaraLook.light(_sun_light, _world_env, _kessara_fill)
	elif planet_id == "ignis":
		IgnisLook.light(_sun_light, _world_env, _kessara_fill)
	elif planet_id == "virelia":
		VireliaLook.light(_sun_light, _world_env, _kessara_fill)
	else:
		_set_default_light()


func _apply_graphics_preset_to_world() -> void:
	var is_igpu: bool = (GameSettings != null and GameSettings.graphics_preset == "igpu")
	if _world_env != null:
		_world_env.glow_enabled = not is_igpu
	if _sun_light != null:
		if is_igpu:
			_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_sun_light.directional_shadow_max_distance = 34.0 if GameSettings.touch else 62.0
		else:
			_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_sun_light.directional_shadow_max_distance = 110.0


# High up you look further, so the ground comes out of the clouds early and not only from 600 m down
func _view_gain() -> float:
	return clampf(_last_sky_alt - 340.0, 0.0, 600.0)


# 1 where space and the ground trade places: both are inside thick cloud there
static func cloud_cover(alt: float) -> float:
	return 1.0 - smoothstep(45.0, 180.0, absf(alt - (ATMO_SWAP_UP_Y + ATMO_SWAP_DOWN_Y) * 0.5))


func _apply_camera_far_clip(in_orbit: bool) -> void:
	var ground_far: float = 780.0 + _view_gain()
	var hero_far: float = 8000.0 if in_orbit else ground_far
	var ship_far: float = 60000.0 if in_orbit else ground_far
	if _hero != null:
		if _hero.cam_1p != null:
			_hero.cam_1p.far = hero_far
		if _hero.cam_3p != null:
			_hero.cam_3p.far = hero_far
	for sh in _get_player_ships():
		if sh._chase_cam != null:
			sh._chase_cam.far = ship_far
		if sh._cockpit_cam != null:
			sh._cockpit_cam.far = ship_far


func _apply_orbit_view_state(in_orbit: bool) -> void:
	for grp in ["force_pushable", "salvage_crates", "force_shrines", "workbenches"]:
		for n in get_tree().get_nodes_in_group(grp):
			if is_instance_valid(n):
				n.set_physics_process(not in_orbit)
				n.set_process(not in_orbit)
				if n is Node3D:
					(n as Node3D).visible = not in_orbit
	if _sky_traffic != null:
		_sky_traffic.visible = not in_orbit
	_apply_camera_far_clip(in_orbit)


func _build_twilight_twin_moons() -> void:
	# Iconic concept_05 Twin Cratered Crescent Moons hanging in the twilight eastern sky above the canyon gorge!
	# Uses a crisp stylized crescent + crater spatial shader so they stay luminous, fog-immune, and sharp.
	var moon_shader := Shader.new()
	moon_shader.code = """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;
uniform vec3 lit_color : source_color = vec3(1.48, 1.36, 1.18);
uniform vec3 shadow_color : source_color = vec3(0.36, 0.28, 0.48);
uniform vec3 sun_dir = vec3(0.42, 0.28, 0.86);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float ndl = dot(n, normalize(sun_dir));
	float lit = smoothstep(-0.08, 0.42, ndl);
	vec2 uv_s = vec2(atan(n.x, n.z) * 2.4, asin(clamp(n.y, -1.0, 1.0)) * 3.8);
	float craters = vnoise(uv_s * 3.2) * 0.55 + vnoise(uv_s * 7.5) * 0.30 + vnoise(uv_s * 15.0) * 0.15;
	float maria = smoothstep(0.35, 0.70, craters);
	vec3 surf = mix(lit_color * 0.72, lit_color, maria);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = mix(shadow_color, surf, lit) + vec3(1.0, 0.90, 0.72) * rim * lit * 0.38;
	ALPHA = clamp(lit * 0.94 + 0.14, 0.0, 1.0);
}
"""
	var mmat := ShaderMaterial.new()
	mmat.shader = moon_shader
	for spec in [
		["KessaraMoonPrimary",   Vector3(385.0, 148.0, -350.0), 42.0],
		["KessaraMoonSecondary", Vector3(465.0, 188.0, -295.0), 15.5],
	]:
		var mi := MeshInstance3D.new()
		mi.name = str(spec[0])
		var sp := SphereMesh.new()
		sp.radius = float(spec[2])
		sp.height = float(spec[2]) * 2.0
		sp.radial_segments = 24
		sp.rings = 14
		sp.material = mmat
		mi.mesh = sp
		mi.position = spec[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_surface_group.add_child(mi)


func _make_textured_pbr_mat(tex_key: String, tint: Color = Color.WHITE, uv_scale: Vector2 = Vector2(1.0, 1.0), triplanar: bool = true, dust_amt: float = 0.14, roughness: float = 0.86, metallic: float = 0.0) -> ShaderMaterial:
	var cache_id := "%s_%s_%s_%s" % [tex_key, tint.to_html(false), str(uv_scale), str(triplanar)]
	if _pbr_mat_cache.has(cache_id):
		return _pbr_mat_cache[cache_id]
	var mat := ShaderMaterial.new()
	mat.shader = _stylized_shader
	mat.set_shader_parameter("base_color", tint)
	mat.set_shader_parameter("base_roughness", roughness)
	mat.set_shader_parameter("base_metallic", metallic)
	mat.set_shader_parameter("brush_scale", 1.1)
	mat.set_shader_parameter("brush_strength", 0.10)
	mat.set_shader_parameter("dust_amount", dust_amt)
	mat.set_shader_parameter("dust_color", Vector3(0.84, 0.62, 0.42))
	var alb := load("res://assets/textures/kessara/%s_albedo.png" % tex_key) as Texture2D
	var nrm := load("res://assets/textures/kessara/%s_normal.png" % tex_key) as Texture2D
	var orm := load("res://assets/textures/kessara/%s_orm.png" % tex_key) as Texture2D
	if alb != null:
		mat.set_shader_parameter("use_textures", true)
		mat.set_shader_parameter("use_triplanar_tex", triplanar)
		mat.set_shader_parameter("albedo_tex", alb)
		if nrm != null:
			mat.set_shader_parameter("normal_tex", nrm)
		if orm != null:
			mat.set_shader_parameter("orm_tex", orm)
		mat.set_shader_parameter("uv_scale", uv_scale)
		mat.set_shader_parameter("normal_strength", 0.90)
	_pbr_mat_cache[cache_id] = mat
	return mat


func _add_staircase(start_pos: Vector3, dir_xz: Vector3, width: float, total_rise: float, total_run: float, steps: int, mat: Material, wood_mat: Material, side_mat: Material = null, parent: Node = null) -> void:
	var fwd := Vector3(dir_xz.x, 0.0, dir_xz.z).normalized()
	if total_rise < 0.0:
		start_pos = start_pos + fwd * total_run + Vector3(0.0, total_rise, 0.0)
		fwd = -fwd
		total_rise = -total_rise
	var wall_mat: Material = side_mat if side_mat != null else mat
	var yaw: float = rad_to_deg(atan2(-fwd.x, -fwd.z))
	var step_h: float = total_rise / float(steps)
	var step_d: float = total_run / float(steps)
	for i in steps:
		var frac: float = (float(i) + 0.5) / float(steps)
		var h: float = maxf(0.08, step_h * float(i + 1))
		var p: Vector3 = start_pos + fwd * (frac * total_run) + Vector3(0.0, h * 0.5, 0.0)
		_add_solid_box(Vector3(width, h, step_d * 1.08), p, mat, Vector3(0.0, yaw, 0.0), false, parent)
	# Flanking stepped sandstone stringers (adobe plaster, NEVER vertical cobble!) + rustic timber handrails
	var right := fwd.cross(Vector3.UP).normalized()
	var slope_deg: float = rad_to_deg(atan2(total_rise, total_run))
	var rail_len: float = sqrt(total_rise * total_rise + total_run * total_run)
	# Smooth invisible sloped collision ramp overlaid on the staircase so hero & NPCs glide up effortlessly!
	var ramp_sb := StaticBody3D.new()
	ramp_sb.position = start_pos + fwd * (total_run * 0.5) + Vector3(0.0, total_rise * 0.5 - 0.08, 0.0)
	ramp_sb.rotation_degrees = Vector3(slope_deg, yaw, 0.0)
	ramp_sb.collision_layer = 1 << 0
	ramp_sb.collision_mask = 0
	var ramp_cs := CollisionShape3D.new()
	var ramp_bs := BoxShape3D.new()
	ramp_bs.size = Vector3(width, 0.16, rail_len + 0.18)
	ramp_cs.shape = ramp_bs
	ramp_sb.add_child(ramp_cs)
	(parent if parent != null else _mos_vespera_hub).add_child(ramp_sb)
	for sgn in [-1.0, 1.0]:
		var side_mid: Vector3 = start_pos + fwd * (total_run * 0.5) + right * (sgn * (width * 0.5 + 0.16))
		_add_solid_box(Vector3(0.28, maxf(0.35, total_rise * 0.65 + 0.45), total_run + 0.3), side_mid + Vector3(0.0, total_rise * 0.38, 0.0), wall_mat, Vector3(0.0, yaw, 0.0), false, parent)
		# Wooden handrail bar + posts
		_add_solid_box(Vector3(0.11, 0.11, rail_len + 0.2), side_mid + Vector3(0.0, total_rise * 0.5 + 0.92, 0.0), wood_mat, Vector3(slope_deg, yaw, 0.0), false, parent)
		for pf in [0.08, 0.5, 0.92]:
			var post_p: Vector3 = start_pos + fwd * (pf * total_run) + right * (sgn * (width * 0.5 + 0.16))
			_add_solid_box(Vector3(0.13, 0.95, 0.13), post_p + Vector3(0.0, pf * total_rise + 0.48, 0.0), wood_mat, Vector3(0.0, yaw, 0.0), false, parent)


func _add_terrace_railing(p_a: Vector3, p_b: Vector3, stone_mat: Material, wood_mat: Material, parent: Node = null) -> void:
	var d: Vector3 = p_b - p_a
	var length: float = d.length()
	if length < 0.2:
		return
	var yaw: float = rad_to_deg(atan2(-d.x, -d.z))
	var mid: Vector3 = (p_a + p_b) * 0.5
	# Low carved sandstone curb + timber top rail & vertical stanchions (concept_05 foreground!)
	_add_solid_box(Vector3(0.36, 0.42, length), mid + Vector3(0.0, 0.21, 0.0), stone_mat, Vector3(0.0, yaw, 0.0), false, parent)
	_add_solid_box(Vector3(0.11, 0.11, length), mid + Vector3(0.0, 0.98, 0.0), wood_mat, Vector3(0.0, yaw, 0.0), false, parent)
	var posts: int = maxi(2, int(length / 1.8) + 1)
	var post_basis := Basis(Vector3.UP, deg_to_rad(yaw))
	for i in posts:
		var t: float = float(i) / float(posts - 1)
		var pp: Vector3 = p_a.lerp(p_b, t)
		_railing_post_xforms.append(Transform3D(post_basis, pp + Vector3(0.0, 0.68, 0.0)))


func _flush_terrace_railing_posts(wood_mat: Material) -> void:
	if _railing_post_xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.66, 0.14)
	mm.mesh = bm
	mm.instance_count = _railing_post_xforms.size()
	for i in _railing_post_xforms.size():
		mm.set_instance_transform(i, _railing_post_xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TerraceRailingPostsMM"
	mmi.multimesh = mm
	mmi.material_override = wood_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mos_vespera_hub.add_child(mmi)
	_railing_post_xforms.clear()


func _make_stylized_mat(base_col: Color, accent_col: Color, roughness: float = 0.86, metallic: float = 0.0, brush: float = 1.2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _stylized_shader
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("accent_color", accent_col)
	mat.set_shader_parameter("base_roughness", roughness)
	mat.set_shader_parameter("base_metallic", metallic)
	mat.set_shader_parameter("brush_scale", brush)
	return mat


func _add_solid_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, is_grapple: bool = false, parent: Node = null) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.collision_layer = (1 << 0) | ((1 << 6) if is_grapple else 0)
	sb.collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	if size.x > 8.0 or size.z > 8.0:
		bm.subdivide_width = clampi(int(size.x / 6.0), 1, 12)
		bm.subdivide_depth = clampi(int(size.z / 6.0), 1, 12)
	mi.mesh = bm
	mi.material_override = mat
	mi.extra_cull_margin = 0.0
	sb.add_child(mi)
	(parent if parent != null else _mos_vespera_hub).add_child(sb)
	return sb


func _build_ground_and_outposts() -> void:
	_railing_post_xforms.clear()
	var sand_mat   := _make_textured_pbr_mat("canyon_strata",    Color(1.0, 0.90, 0.78), Vector2(0.45, 0.45), true, 0.30, 0.94, 0.0)
	var paver_mat  := _make_textured_pbr_mat("cobble_flagstone", Color(1.0, 0.96, 0.90), Vector2(1.15, 1.15), true, 0.14, 0.86, 0.0)
	var adobe_mat  := _make_textured_pbr_mat("adobe_plaster",    Color(0.98, 0.92, 0.84), Vector2(0.85, 0.85), true, 0.12, 0.88, 0.0)
	var mesa_mat   := _make_textured_pbr_mat("canyon_strata",    Color(0.96, 0.86, 0.80), Vector2(0.28, 0.28), true, 0.10, 0.94, 0.0)
	var pad_mat    := _make_textured_pbr_mat("durasteel_panel",  Color(0.90, 0.92, 0.95), Vector2(0.85, 0.85), true, 0.12, 0.56, 0.68)
	var wood_mat   := _make_textured_pbr_mat("weathered_wood",   Color(0.98, 0.92, 0.84), Vector2(1.2, 1.2),   true, 0.06, 0.82, 0.0)

	# Full Seamless Periodic Kessara Planet Terrain (1440×1440m wrap-around, 7 outer biomes,
	# stylized palms/agave/hoodoos/bone arches/wrecks/trade roads, and 7 ENTERABLE houses!)
	var k_info: Dictionary = KessaraTerrainBuilder.build_kessara_world(_surface_group, _stylized_shader, Callable(self, "_make_textured_pbr_mat"))
	_terrain_root = k_info.get("terrain_root", null)
	_wrap_entries.clear()
	for entry in (k_info.get("wrap_entries", []) as Array):
		_wrap_entries.append(entry)
	if KessaraPlaces.USE_NEW:
		KessaraScenery.build_city(_mos_vespera_hub, _booth_nodes)
		_build_capital_fleet_dock(pad_mat)
		_spawn_force_tk_props()
		return

	# TIER 2 (Main Mos Vespera Cobblestone Bazaar Plaza perched on canyon cliff rim, Y = 0.0, Z = -14.0..+15.0!)
	_add_solid_box(Vector3(42.0, 28.0, 56.0), Vector3(-2.5, -14.0, -13.0), mesa_mat)
	_add_solid_box(Vector3(36.0, 0.24, 29.0), Vector3(-1.5, -0.06, 0.5), paver_mat)
	# Southwest speeder bay stone apron so speeder sits cleanly on flagstones beside the western archway
	_add_solid_box(Vector3(13.0, 28.0, 6.5), Vector3(-11.0, -14.0, 16.5), mesa_mat)
	_add_solid_box(Vector3(12.6, 0.24, 6.2), Vector3(-11.0, -0.06, 16.5), paver_mat)
	# Walkway bridge connecting plaza out to cantilevered cliffside Shipyard Pad
	_add_solid_box(Vector3(10.5, 0.45, 4.4), Vector3(16.5, -0.14, 9.6), pad_mat)
	_add_terrace_railing(Vector3(12.2, 0.0, 7.5), Vector3(17.2, 0.0, 7.5), adobe_mat, wood_mat)
	_add_terrace_railing(Vector3(12.2, 0.0, 11.7), Vector3(17.2, 0.0, 11.7), adobe_mat, wood_mat)

	# TIER 1 (Upper Northwest Overlook Terrace, Y = +2.4m, overlooking bazaar & landing pad — concept_05!)
	_add_solid_box(Vector3(16.0, 2.4, 14.0), Vector3(-13.0, 1.2, -13.5), adobe_mat)
	_add_solid_box(Vector3(16.4, 0.22, 14.4), Vector3(-13.0, 2.42, -13.5), paver_mat)
	# Start at X=-0.8 so the 4.2m run lands flush at the Tier 1 east lip (X=-5.0), ZERO clipping into Tier 1 block!
	_add_staircase(Vector3(-0.8, 0.0, -8.0), Vector3(-1.0, 0.0, 0.0), 3.4, 2.4, 4.2, 8, paver_mat, wood_mat, adobe_mat)
	_add_terrace_railing(Vector3(-5.1, 2.48, -19.8), Vector3(-5.1, 2.48, -10.2), adobe_mat, wood_mat)
	_add_terrace_railing(Vector3(-20.2, 2.48, -6.8), Vector3(-7.6, 2.48, -6.8), adobe_mat, wood_mat)

	# TIER 3 (Lower Canyon-Rim Overlook Balcony on South/Southeast Cliff Edge, Y = -1.4m — concept_05 foreground!)
	_add_solid_box(Vector3(16.0, 26.6, 8.2), Vector3(8.5, -14.7, 21.8), mesa_mat)
	_add_solid_box(Vector3(16.2, 0.24, 8.4), Vector3(8.5, -1.36, 21.8), paver_mat)
	_add_staircase(Vector3(6.2, 0.0, 15.0), Vector3(0.0, 0.0, 1.0), 3.6, -1.4, 2.8, 6, paver_mat, wood_mat, adobe_mat)
	_add_terrace_railing(Vector3(0.6, -1.28, 25.6), Vector3(16.4, -1.28, 25.6), adobe_mat, wood_mat)
	_add_terrace_railing(Vector3(16.4, -1.28, 17.8), Vector3(16.4, -1.28, 25.6), adobe_mat, wood_mat)
	# Flanking low stone parapet curbs along eastern canyon drop-off
	_add_terrace_railing(Vector3(15.2, 0.0, 12.2), Vector3(15.2, 0.0, 15.2), adobe_mat, wood_mat)
	_add_terrace_railing(Vector3(15.8, 0.0, -7.5), Vector3(15.8, 0.0, 6.2), adobe_mat, wood_mat)
	_flush_terrace_railing_posts(wood_mat)

	# Skirmish courtyard cover + grapple pillars (north canyon yard)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(-5.0, 0.675, -26.0), mesa_mat)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(5.0, 0.675, -28.0), mesa_mat)
	_add_solid_box(Vector3(3.4, 1.6, 1.4), Vector3(0.0, 0.8, -32.0), mesa_mat)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(-11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)

	# Sculpted organic Canyon Mesas framing WEST/NORTH & sweeping OPEN EASTERN GORGE (ALL solid!)
	var canyon_glb := "res://assets/models/worlds/mos_vespera/canyon_arch_and_mesas.glb"
	_place_glb(canyon_glb, Vector3(-52.0, -4.0, -24.0),  68.0, Vector3(1.55, 1.35, 1.55), true, false)
	_place_glb(canyon_glb, Vector3(-58.0, -6.0, 28.0),  118.0, Vector3(1.45, 1.15, 1.45), true, false)
	_place_glb(canyon_glb, Vector3(135.0, -14.0, -125.0), -35.0, Vector3(2.8, 2.2, 2.4), true, false)
	_place_glb(canyon_glb, Vector3(285.0, -18.0, -115.0), -72.0, Vector3(3.0, 2.9, 2.8), true, false)
	_place_glb(canyon_glb, Vector3(310.0, -24.0, 165.0),  -112.0, Vector3(2.6, 2.1, 2.4), true, false)

	# Dedicated Cantilevered Cliffside Octagonal Shipyard Pad + Lattice Gantry Crane (concept_05!)
	_place_glb("res://assets/models/worlds/mos_vespera/cantilever_pad.glb", CITY["pad_center"], CITY["pad_center_yaw"], Vector3.ONE, true, false)
	_build_capital_fleet_dock(pad_mat)
	_spawn_force_tk_props()


func _build_capital_fleet_dock(pad_mat: Material) -> void:
	# Wide flat East Capital Fleet Drydock Apron (220m x 140m) so CR90/Arquitens/Venator rest solidly on the ground
	# with their aft Boarding Ramp & open Hangar Bay facing directly west toward Mos Vespera!
	var dock := Node3D.new()
	dock.name = "CapitalFleetDock"
	dock.set_meta("no_curve", true)
	var base_y: float = KessaraTerrainBuilder.sample_height(CAPITAL_DOCK_POS.x, CAPITAL_DOCK_POS.z)
	var deck_y: float = maxf(base_y + 1.5, 4.0)
	dock.position = Vector3(CAPITAL_DOCK_POS.x, deck_y, CAPITAL_DOCK_POS.z)
	_mos_vespera_hub.add_child(dock)

	var dark_steel := StandardMaterial3D.new()
	dark_steel.albedo_color = Color(0.20, 0.22, 0.26)
	dark_steel.metallic = 0.72
	dark_steel.roughness = 0.42
	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_mat.albedo_color = Color(0.26, 0.86, 1.0)
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color(0.24, 0.84, 1.0)
	cyan_mat.emission_energy_multiplier = 3.6
	var amber_mat := StandardMaterial3D.new()
	amber_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_mat.albedo_color = Color(1.0, 0.68, 0.22)
	amber_mat.emission_enabled = true
	amber_mat.emission = Color(1.0, 0.68, 0.22)
	amber_mat.emission_energy_multiplier = 3.2

	# Main heavy concrete drydock apron & deep structural foundation pillars
	_add_solid_box(Vector3(220.0, 1.8, 140.0), Vector3(0.0, -0.9, 0.0), pad_mat, Vector3.ZERO, false, dock)
	for px in [-75.0, 0.0, 75.0]:
		for pz in [-48.0, 48.0]:
			_add_solid_box(Vector3(14.0, 26.0, 14.0), Vector3(px, -14.8, pz), dark_steel, Vector3.ZERO, false, dock)

	# Illuminated runway centerline strips pointing west toward Mos Vespera
	for sx in [-86.0, -56.0, -26.0, 4.0, 34.0, 64.0]:
		var strip := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(14.0, 0.06, 0.7)
		sbm.material = amber_mat if sx < -40.0 else cyan_mat
		strip.mesh = sbm
		strip.position = Vector3(sx, 0.04, 0.0)
		dock.add_child(strip)

	# Perimeter gantry pylons & beacons placed far outside even the 185m Venator wingspan
	for px in [-98.0, 98.0]:
		for pz in [-60.0, 60.0]:
			_add_solid_box(Vector3(3.4, 22.0, 3.4), Vector3(px, 11.0, pz), dark_steel, Vector3.ZERO, true, dock)
			_spawn_landing_beacon(dock, Vector3(px, 22.2, pz), Color(1.0, 0.68, 0.22) if px > 0.0 else Color(0.26, 0.86, 1.0))

	# Dedicated Capital Fleet Terminal kiosk at the western edge (clear of ship hulls & boarding ramp)
	var term_local := Vector3(-80.0, 0.0, -38.0)
	var term := StaticBody3D.new()
	term.name = "CapitalDockTerminal"
	term.position = term_local
	var tc := CollisionShape3D.new()
	var tbx := BoxShape3D.new()
	tbx.size = Vector3(1.2, 1.85, 0.75)
	tc.shape = tbx
	tc.position = Vector3(0.0, 0.92, 0.0)
	term.add_child(tc)
	var tm := MeshInstance3D.new()
	var tmesh := BoxMesh.new()
	tmesh.size = Vector3(1.05, 1.72, 0.62)
	tmesh.material = dark_steel
	tm.mesh = tmesh
	tm.position = Vector3(0.0, 0.86, 0.0)
	term.add_child(tm)
	var scr := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.78, 0.50, 0.06)
	sm.material = cyan_mat
	scr.mesh = sm
	scr.position = Vector3(0.0, 1.25, 0.33)
	term.add_child(scr)
	var t_lgt := OmniLight3D.new()
	t_lgt.position = Vector3(0.0, 1.6, 0.9)
	t_lgt.light_color = Color(0.32, 0.84, 1.0)
	t_lgt.light_energy = 2.0
	t_lgt.omni_range = 10.0
	t_lgt.distance_fade_enabled = true
	t_lgt.distance_fade_begin = 24.0
	t_lgt.distance_fade_length = 10.0
	t_lgt.shadow_enabled = false
	term.add_child(t_lgt)
	dock.add_child(term)
	dock.set_meta("terminal_world_pos", Vector3(CAPITAL_DOCK_POS.x + term_local.x, deck_y + 0.9, CAPITAL_DOCK_POS.z + term_local.z))
	_booth_nodes["capital_terminal"] = term

	if KessaraPlaces.USE_NEW:  # the boxes stay as walls, the models are what you see
		for body in dock.find_children("*", "StaticBody3D", true, false):
			for mi in body.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).visible = false
		KessaraScenery.mark(dock, "capital_drydock")
		KessaraScenery.console(term)
	# Wide gentle connecting ramp from Mos Vespera eastern dune trail onto the drydock apron
	# Runs from the apron's west edge down until it disappears in the sand, never steeper than 1:5
	const RAMP_Z: float = -14.0
	var run: float = 10.0
	var drop: float = 0.0
	while run < 90.0:
		var low: float = INF
		for side_z in [-6.0, 0.0, 6.0]:
			low = minf(low, KessaraTerrainBuilder.sample_height(CAPITAL_DOCK_POS.x - 110.0 - run, CAPITAL_DOCK_POS.z + RAMP_Z + side_z))
		drop = deck_y - low + 0.6
		if drop <= run * 0.2:
			break
		run += 2.0
	var slope: float = atan2(drop, run)
	var ramp_mid := Vector3(-110.0 - run * 0.5, -drop * 0.5, RAMP_Z) - Vector3(-sin(slope), cos(slope), 0.0) * 0.45
	var ramp: StaticBody3D = _add_solid_box(Vector3(Vector2(run, drop).length(), 0.9, 12.0), ramp_mid, pad_mat, Vector3(0.0, 0.0, rad_to_deg(slope)), false, dock)
	ramp.name = "BoardingRamp"
	var foreman := NPC_SCENE.instantiate() as FrontierNPC
	foreman.role = FrontierNPC.Role.CANTINA_PATRON
	foreman.visual_variant = "merchant"
	foreman.display_name = "Drydock Foreman"
	foreman.position = Vector3(-84.0, 0.1, -35.0)
	foreman.rotation_degrees.y = 60.0
	dock.add_child(foreman)
	for gi in dock.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spawn_force_tk_props() -> void:
	# Interactive Force-movable Star Wars crates, barrels & amphorae around Mos Vespera & Pad 1!
	var spots: Array[Dictionary] = [
		{"glb": "res://assets/models/worlds/mos_vespera/prop_crate.glb",   "mass": 24.0, "sz": Vector3(0.95, 0.72, 0.72)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_crate.glb",   "mass": 28.0, "sz": Vector3(0.95, 0.72, 0.72)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_barrel.glb",  "mass": 18.0, "sz": Vector3(0.62, 0.88, 0.62)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_barrel.glb",  "mass": 20.0, "sz": Vector3(0.62, 0.88, 0.62)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_amphora.glb", "mass": 12.0, "sz": Vector3(0.50, 0.76, 0.50)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_crate.glb",   "mass": 30.0, "sz": Vector3(0.95, 0.72, 0.72)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_barrel.glb",  "mass": 22.0, "sz": Vector3(0.62, 0.88, 0.62)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_crate.glb",   "mass": 36.0, "sz": Vector3(0.95, 0.72, 0.72)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_barrel.glb",  "mass": 19.0, "sz": Vector3(0.62, 0.88, 0.62)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_crate.glb",   "mass": 26.0, "sz": Vector3(0.95, 0.72, 0.72)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_amphora.glb", "mass": 14.0, "sz": Vector3(0.50, 0.76, 0.50)},
		{"glb": "res://assets/models/worlds/mos_vespera/prop_crate.glb",   "mass": 32.0, "sz": Vector3(0.95, 0.72, 0.72)},
	]
	for i in spots.size():
		var sd: Dictionary = spots[i]
		var rb := RigidBody3D.new()
		rb.name = "ForceProp_%d" % i
		rb.mass = float(sd["mass"])
		rb.collision_layer = (1 << 0) | (1 << 5)
		rb.collision_mask = 1 << 0
		rb.linear_damp = 0.35
		rb.angular_damp = 0.6
		rb.add_to_group("force_telekinesis_props")
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sd["sz"]
		cs.shape = bx
		cs.position = Vector3(0.0, (sd["sz"] as Vector3).y * 0.5, 0.0)
		rb.add_child(cs)
		var gpath: String = str(sd["glb"])
		if ResourceLoader.exists(gpath):
			var ps := load(gpath) as PackedScene
			if ps != null:
				rb.add_child(ps.instantiate())
		rb.position = CITY["force_props"][i]
		_mos_vespera_hub.add_child(rb)
		_register_sync_object("kessara_tk_prop_%d" % i, rb)


func _spawn_landing_beacon(parent: Node, pos: Vector3, col: Color) -> void:
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.35
	cm.height = 9.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.28)
	cm.material = mat
	pole.mesh = cm
	pole.position = pos + Vector3(0, 4.5, 0)
	parent.add_child(pole)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.65
	sm.height = 1.3
	sm.radial_segments = 12
	sm.rings = 8
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = col
	sm.material = omat
	orb.mesh = sm
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.position = pos + Vector3(0, 9.4, 0)
	parent.add_child(orb)

	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 9.4, 0)
	l.light_color = col
	l.light_energy = 2.8
	l.omni_range = 32.0
	l.distance_fade_enabled = true
	l.distance_fade_begin = 24.0
	l.distance_fade_length = 10.0
	l.shadow_enabled = false
	parent.add_child(l)


func _place_glb(res_path: String, pos: Vector3, yaw_deg: float = 0.0, scale_v: Vector3 = Vector3.ONE, with_collision: bool = true, tint_meshes: bool = false, parent: Node = null) -> Node3D:
	var ps: PackedScene = _glb_cache.get(res_path, null) as PackedScene
	if ps == null:
		ps = load(res_path) as PackedScene
		if ps != null:
			_glb_cache[res_path] = ps
	if ps == null:
		push_warning("mos_vespera: missing asset " + res_path)
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = scale_v
	(parent if parent != null else _mos_vespera_hub).add_child(inst)
	if not with_collision:
		for node_nc in inst.find_children("*", "GeometryInstance3D", true, false):
			(node_nc as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_collision:
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				mi.create_trimesh_collision()
				for child in mi.get_children():
					if child is StaticBody3D:
						var sb_g := child as StaticBody3D
						sb_g.collision_layer = 1 << 0
						sb_g.collision_mask = 0
						for cs in sb_g.get_children():
							if cs is CollisionShape3D and (cs as CollisionShape3D).shape is ConcavePolygonShape3D:
								((cs as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
	if tint_meshes:
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			for s_idx in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s_idx)
				if mat is StandardMaterial3D:
					var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if sm.emission_enabled:
						sm.emission_energy_multiplier = minf(sm.emission_energy_multiplier, 2.2)
						mi.set_surface_override_material(s_idx, sm)
						continue
					sm.albedo_color = sm.albedo_color * Color(0.84, 0.78, 0.72)
					sm.roughness = clampf(sm.roughness, 0.42, 0.94)
					mi.set_surface_override_material(s_idx, sm)
	return inst


func _place_architecture_and_props() -> void:
	const BASE := "res://assets/models/worlds/mos_vespera/"
	var pbr_cb := Callable(self, "_make_textured_pbr_mat")
	# Hero Twin-Dome Cantina (+ explicit solid rooftop cap so players can stand on top!)
	var new_city: bool = KessaraPlaces.USE_NEW
	if not new_city:
		_place_glb(BASE + "mos_cantina.glb", CITY["cantina"], CITY["cantina_yaw"], Vector3.ONE, true, false)
	var roof_cap := StaticBody3D.new()
	roof_cap.name = "CantinaRoofCap"
	roof_cap.position = CITY["cantina"] + Vector3(0.0, 4.28 if new_city else 6.2, 0.0)
	roof_cap.collision_layer = 1 << 0
	var rcs := CollisionShape3D.new(); var rbs := BoxShape3D.new(); rbs.size = Vector3(11.6, 0.8, 12.2)
	rcs.shape = rbs; roof_cap.add_child(rcs)
	_mos_vespera_hub.add_child(roof_cap)

	# ALL standalone Mos Vespera houses are ENTERABLE with solid standable domes/roofs & cleared footprints!
	KessaraScenery.house(_mos_vespera_hub, "dome_homestead", CITY["house_terrace"], CITY["house_terrace_yaw"], "Terrace Resident Locker", "locker", pbr_cb)
	KessaraScenery.house(_mos_vespera_hub, "dome_homestead", CITY["house_west"], CITY["house_west_yaw"], "West Quarter Supply Chest", "locker", pbr_cb)
	KessaraScenery.house(_mos_vespera_hub, "dome_homestead", CITY["house_east"], CITY["house_east_yaw"], "East Quarter Locker", "locker", pbr_cb)
	KessaraScenery.house(_mos_vespera_hub, "dome_homestead", CITY["exile_quarters"], CITY["exile_quarters_yaw"], "Customize Appearance (Exile Quarters Mirror)", "wardrobe", pbr_cb)

	if not new_city:
		# Ornate Carved Masonry Archways framing the bazaar & upper stairs (moved north gate clear of Staircase 1!)
		_place_glb(BASE + "terrace_arch_gate.glb", Vector3(1.2, 0.0, -11.4), 0.0, Vector3.ONE, true, false)
		_place_glb(BASE + "terrace_arch_gate.glb", Vector3(-5.2, 0.0, 8.8), 52.0, Vector3(0.92, 0.92, 0.92), true, false)
		# Stratified Canyon Arch & Towering Monolithic Mesas pushed cleanly behind north skirmish courtyard
		_place_glb(BASE + "canyon_arch_and_mesas.glb", Vector3(0.0, 0.0, -23.5), 0.0, Vector3(1.12, 1.12, 1.12), true, false)
		# Richly Stocked Bazaar Market Stalls (Black-Market booth moved cleanly clear of SW archway & stairs!)
		_booth_nodes["vendor"] = _place_glb(BASE + "market_stall.glb", KessaraPlaces.OLD_CITY["vendor"], KessaraPlaces.OLD_CITY["vendor_yaw"], Vector3.ONE, true, false)
		_booth_nodes["munitions_stall"] = _place_glb(BASE + "market_stall.glb", KessaraPlaces.OLD_CITY["munitions_stall"], KessaraPlaces.OLD_CITY["munitions_stall_yaw"], Vector3.ONE, true, false)
		_booth_nodes["food_stall"] = _place_glb(BASE + "market_stall.glb", KessaraPlaces.OLD_CITY["food_stall"], KessaraPlaces.OLD_CITY["food_stall_yaw"], Vector3.ONE, true, false)
		_booth_nodes["black_market"] = _place_glb(BASE + "market_stall.glb", KessaraPlaces.OLD_CITY["black_market"], KessaraPlaces.OLD_CITY["black_market_yaw"], Vector3.ONE, true, false)
		_booth_nodes["curio_stall"] = _place_glb(BASE + "market_stall.glb", KessaraPlaces.OLD_CITY["curio_stall"], KessaraPlaces.OLD_CITY["curio_stall_yaw"], Vector3(0.95, 0.95, 0.95), true, false)
		_booth_nodes["shipyard_broker"] = _place_glb(BASE + "market_stall.glb", KessaraPlaces.OLD_CITY["shipyard_broker"], KessaraPlaces.OLD_CITY["shipyard_broker_yaw"], Vector3(0.95, 0.95, 0.95), true, false)
	# Interactive Moisture Vaporators
	_vaporator_positions.assign(CITY["vaporators"])
	var vap0: Node3D = _place_glb(BASE + "moisture_vaporator.glb", _vaporator_positions[0], CITY["vaporator_yaws"][0], Vector3.ONE, true, false)
	var vap1: Node3D = _place_glb(BASE + "moisture_vaporator.glb", _vaporator_positions[1], CITY["vaporator_yaws"][1], Vector3.ONE, true, false)
	_vaporator_nodes = [vap0, vap1]
	if new_city:
		_booth_nodes["terminal"] = _build_vehicle_terminal_prop(_mos_vespera_hub, CITY["shipyard_terminal"], "ShipyardTerminal")
		return

	# Wrought-Iron Street Lanterns (solid poles so players can't clip through them!)
	var lantern_pts := [
		[Vector3(-6.4, 0.0, -4.8), true],  [Vector3(-6.4, 0.0, 6.2), true],   [Vector3(4.2, 0.0, -3.8), true],
		[Vector3(14.5, 0.0, 6.8), true],   [Vector3(15.6, -1.32, 24.4), true], [Vector3(3.2, -1.32, 24.4), false],
		[Vector3(-5.6, 2.48, -11.4), true], [Vector3(-3.8, 0.0, -13.2), false], [Vector3(3.8, 0.0, -13.2), false],
	]
	var lantern_cols := StaticBody3D.new()
	lantern_cols.name = "StreetLanternColliders"
	lantern_cols.collision_layer = 1 << 0
	_mos_vespera_hub.add_child(lantern_cols)
	for entry in lantern_pts:
		var lpos: Vector3 = entry[0]
		_place_glb(BASE + "street_lantern.glb", lpos, 0.0, Vector3.ONE, false, false)
		var lcs := CollisionShape3D.new(); var lcy := CylinderShape3D.new()
		lcy.radius = 0.22; lcy.height = 3.5; lcs.shape = lcy; lcs.position = lpos + Vector3(0.0, 1.75, 0.0)
		lantern_cols.add_child(lcs)
		if bool(entry[1]):
			var l := OmniLight3D.new()
			l.position = lpos + Vector3(0.0, 3.15, -0.5)
			l.light_color = Color(1.0, 0.68, 0.28)
			l.light_energy = 2.4
			l.omni_range = 10.5
			l.omni_attenuation = 1.4
			l.distance_fade_enabled = true
			l.distance_fade_begin = 24.0
			l.distance_fade_length = 8.0
			l.shadow_enabled = false
			_mos_vespera_hub.add_child(l)


func _build_catenary_lanterns_and_godrays() -> void:
	if not KessaraPlaces.USE_NEW:
		_build_old_lanterns_and_godrays()
	_build_dust_motes()


func _build_old_lanterns_and_godrays() -> void:
	# 1. Draped overhead catenary lantern garlands batched into 2 MultiMeshInstance3Ds (cuts ~100 draw calls!)
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.16, 0.13, 0.11)
	rope_mat.roughness = 0.95
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color(1.0, 0.80, 0.36)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.72, 0.26)
	bulb_mat.emission_energy_multiplier = 3.6

	var spans := [
		[Vector3(-8.4, 5.8, -2.5), Vector3(1.2, 5.2, -11.4), 1.35, 7],
		[Vector3(-8.4, 5.8, 5.5), Vector3(-5.2, 4.9, 8.8), 0.95, 5],
		[Vector3(1.2, 5.2, -11.4), Vector3(7.6, 5.6, -9.8), 1.10, 6],
		[Vector3(7.6, 5.6, -2.0), Vector3(-8.4, 5.8, 1.5), 1.85, 8],
		[Vector3(-10.5, 7.6, -10.5), Vector3(-8.8, 6.2, -2.5), 1.20, 6],
	]
	var rope_xforms: Array[Transform3D] = []
	var bulb_xforms: Array[Transform3D] = []
	for sp in spans:
		var a: Vector3 = sp[0]
		var b: Vector3 = sp[1]
		var sag: float = float(sp[2])
		var bulbs: int = int(sp[3])
		var segs: int = bulbs * 2
		for i in segs:
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var p0: Vector3 = a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
			var p1: Vector3 = a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
			var seg_v: Vector3 = p1 - p0
			var up_v := seg_v.normalized()
			var ref := Vector3.RIGHT if absf(up_v.y) > 0.95 else Vector3.UP
			var right_v := up_v.cross(ref).normalized()
			var fwd_v := right_v.cross(up_v).normalized()
			var bas := Basis(right_v, up_v, fwd_v).scaled(Vector3(1.0, seg_v.length(), 1.0))
			rope_xforms.append(Transform3D(bas, (p0 + p1) * 0.5))
		for k in range(1, bulbs):
			var tb: float = float(k) / float(bulbs)
			var pb: Vector3 = a.lerp(b, tb) - Vector3(0.0, sin(tb * PI) * sag + 0.22, 0.0)
			bulb_xforms.append(Transform3D(Basis(), pb))

	var mm_rope := MultiMesh.new()
	mm_rope.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 1.0; cm.radial_segments = 5; cm.material = rope_mat
	mm_rope.mesh = cm
	mm_rope.instance_count = rope_xforms.size()
	for i in rope_xforms.size():
		mm_rope.set_instance_transform(i, rope_xforms[i])
	var r_mmi := MultiMeshInstance3D.new()
	r_mmi.name = "CatenaryRopesMM"
	r_mmi.multimesh = mm_rope
	r_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mos_vespera_hub.add_child(r_mmi)

	var mm_bulb := MultiMesh.new()
	mm_bulb.transform_format = MultiMesh.TRANSFORM_3D
	var sm := CylinderMesh.new()
	sm.top_radius = 0.10; sm.bottom_radius = 0.08; sm.height = 0.26; sm.radial_segments = 6; sm.material = bulb_mat
	mm_bulb.mesh = sm
	mm_bulb.instance_count = bulb_xforms.size()
	for i in bulb_xforms.size():
		mm_bulb.set_instance_transform(i, bulb_xforms[i])
	var b_mmi := MultiMeshInstance3D.new()
	b_mmi.name = "CatenaryBulbsMM"
	b_mmi.multimesh = mm_bulb
	b_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mos_vespera_hub.add_child(b_mmi)

	# 2. Painterly Crepuscular God-Ray Sunbeams slicing down over the canyon gorge (concept_05 right!)
	var godray_sh := load("res://assets/shaders/sunbeam_godray.gdshader") as Shader
	if godray_sh != null:
		var gmat := ShaderMaterial.new()
		gmat.shader = godray_sh
		gmat.set_shader_parameter("beam_color", Vector3(1.0, 0.84, 0.54))
		gmat.set_shader_parameter("intensity", 0.42)
		for ray in [
			[Vector3(64.0, 22.0, -34.0), Vector3(-18.0, -10.0, 36.0), 5.8, 16.5, 76.0],
			[Vector3(82.0, 24.0, -14.0), Vector3(-18.0, -10.0, 36.0), 6.8, 18.5, 82.0],
			[Vector3(98.0, 22.0, 8.0),   Vector3(-18.0, -10.0, 36.0), 6.2, 17.0, 76.0],
			[Vector3(48.0, 20.0, -48.0), Vector3(-18.0, -10.0, 36.0), 5.2, 14.5, 66.0],
		]:
			var gm := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = float(ray[2])
			cyl.bottom_radius = float(ray[3])
			cyl.height = float(ray[4])
			cyl.radial_segments = 14
			cyl.rings = 1
			cyl.cap_top = false
			cyl.cap_bottom = false
			cyl.material = gmat
			gm.mesh = cyl
			gm.position = ray[0]
			gm.rotation_degrees = ray[1]
			gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gm.set_meta("no_curve", true)
			_mos_vespera_hub.add_child(gm)


func _build_dust_motes() -> void:
	# Soft Circular Warm Canyon Dust Motes (Radial GradientTexture2D — ZERO square quads!)
	var dust := GPUParticles3D.new()
	dust.name = "CanyonDustMotes"
	dust.position = Vector3(4.0, 3.2, 2.0)
	dust.amount = 64
	dust.lifetime = 8.0
	dust.preprocess = 4.0
	dust.visibility_aabb = AABB(Vector3(-28, -6, -28), Vector3(56, 16, 56))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22.0, 4.5, 20.0)
	pm.gravity = Vector3(0.35, -0.06, 0.18)
	pm.initial_velocity_min = 0.12
	pm.initial_velocity_max = 0.45
	pm.scale_min = 0.03
	pm.scale_max = 0.08
	pm.color = Color(1.0, 0.84, 0.56, 0.55)
	dust.process_material = pm
	var gtex := GradientTexture2D.new()
	gtex.width = 32; gtex.height = 32
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.88, 0.62, 0.72), Color(1.0, 0.82, 0.52, 0.22), Color(1.0, 0.78, 0.45, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gtex.gradient = grad
	var dmesh := QuadMesh.new()
	dmesh.size = Vector2(0.11, 0.11)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.albedo_texture = gtex
	dmat.albedo_color = Color(1.0, 0.86, 0.58, 0.48)
	dmesh.material = dmat
	dust.draw_pass_1 = dmesh
	_mos_vespera_hub.add_child(dust)


func _scatter_bazaar_multimesh_props() -> void:
	if KessaraPlaces.USE_NEW:
		return  # the new town's props are part of its model
	# Dense hand-curated micro-prop scatter rendered in just 4 GPU MultiMesh draw calls!
	const BASE := "res://assets/models/worlds/mos_vespera/"
	var specs := [
		["prop_amphora.glb", [
			Vector3(-7.6, 0.0, 4.6), Vector3(-7.2, 0.0, 5.2), Vector3(-8.2, 0.0, 8.8),
			Vector3(3.4, 0.0, 7.6), Vector3(3.9, 0.0, 8.1), Vector3(6.2, 0.0, 3.8),
			Vector3(6.8, 0.0, -0.4), Vector3(-4.2, 0.0, 12.1), Vector3(-3.6, 0.0, 12.5),
			Vector3(-6.4, 2.48, -11.0), Vector3(-6.0, 2.48, -10.5), Vector3(2.8, 0.0, -8.4),
			Vector3(1.6, 0.0, -10.8), Vector3(4.2, -1.28, 22.8), Vector3(4.8, -1.28, 23.2),
			Vector3(14.2, -1.28, 23.6), Vector3(-9.5, 0.0, 11.4), Vector3(8.8, 0.0, 5.2),
		]],
		["prop_barrel.glb", [
			Vector3(-8.0, 0.0, -1.8), Vector3(-8.5, 0.0, -2.5), Vector3(8.5, 0.0, 3.2),
			Vector3(9.1, 0.0, 2.6), Vector3(-7.2, 0.0, 12.6), Vector3(-6.5, 0.0, 13.1),
			Vector3(14.0, 0.0, 6.2), Vector3(14.6, 0.0, 5.6), Vector3(-9.8, 2.48, -12.6),
			Vector3(3.6, -1.28, 19.6), Vector3(13.8, -1.28, 19.2), Vector3(7.2, 0.0, -7.8),
		]],
		["prop_crate.glb", [
			Vector3(12.6, 0.0, 7.0), Vector3(13.8, 0.0, 6.8), Vector3(13.2, 0.78, 6.9),
			Vector3(16.2, 0.0, 12.4), Vector3(17.3, 0.0, 12.1), Vector3(9.6, 0.0, 8.2),
			Vector3(10.6, 0.0, 7.6), Vector3(-9.2, 0.0, 6.5), Vector3(-6.2, 2.48, -14.8),
			Vector3(5.6, 0.0, -5.8), Vector3(6.6, 0.0, -6.2), Vector3(14.6, 0.0, -4.2),
		]],
		["prop_boulder.glb", [
			Vector3(15.5, -1.2, 16.5), Vector3(17.5, -2.4, 21.5), Vector3(1.8, -1.6, 25.8),
			Vector3(-14.5, 0.0, 20.5), Vector3(-19.5, 0.0, 12.0), Vector3(-21.0, 0.0, -4.5),
			Vector3(-17.5, 0.0, -22.0), Vector3(15.2, 0.0, -20.5), Vector3(18.5, -4.2, -6.0),
			Vector3(19.5, -3.5, 2.5), Vector3(22.0, -8.5, 19.5), Vector3(36.0, -10.5, 14.0),
			Vector3(11.5, -1.4, 26.2), Vector3(6.5, -1.8, 26.8), Vector3(-2.8, 0.0, 18.2),
		]],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 6105
	var prop_cols := StaticBody3D.new()
	prop_cols.name = "BazaarPropColliders"
	prop_cols.collision_layer = 1 << 0
	prop_cols.collision_mask = 0
	_mos_vespera_hub.add_child(prop_cols)
	for entry in specs:
		var base_nm: String = str(entry[0]).get_basename()
		var ps := load(BASE + str(entry[0])) as PackedScene
		if ps == null:
			continue
		var tmp := ps.instantiate() as Node3D
		var found := tmp.find_children("*", "MeshInstance3D", true, false)
		if found.is_empty():
			tmp.queue_free()
			continue
		var src_mesh: Mesh = (found[0] as MeshInstance3D).mesh
		tmp.queue_free()
		if src_mesh == null:
			continue
		var pts: Array = entry[1]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src_mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var p: Vector3 = pts[i]
			var yaw: float = rng.randf_range(0.0, TAU)
			var sc: float = rng.randf_range(0.86, 1.24)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), p))
			# Primitive solid physics collider for EVERY scattered barrel, crate, amphora & boulder!
			var cs := CollisionShape3D.new()
			if base_nm == "prop_barrel" or base_nm == "prop_amphora":
				var cy := CylinderShape3D.new()
				cy.radius = (0.36 if base_nm == "prop_barrel" else 0.28) * sc
				cy.height = (0.90 if base_nm == "prop_barrel" else 0.80) * sc
				cs.shape = cy
				cs.position = p + Vector3(0.0, cy.height * 0.5, 0.0)
			elif base_nm == "prop_crate":
				var bx := BoxShape3D.new()
				bx.size = Vector3(1.08, 0.78, 0.78) * sc
				cs.shape = bx
				cs.position = p + Vector3(0.0, bx.size.y * 0.5, 0.0)
				cs.rotation = Vector3(0.0, yaw, 0.0)
			else:
				var sp := SphereShape3D.new()
				sp.radius = 0.88 * sc
				cs.shape = sp
				cs.position = p + Vector3(0.0, sp.radius * 0.65, 0.0)
			prop_cols.add_child(cs)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Dress_" + base_nm
		mmi.multimesh = mm
		if base_nm == "prop_amphora" or base_nm == "prop_barrel":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mos_vespera_hub.add_child(mmi)


func _place_cantina_holos() -> void:
	for c_lgt in [
		[CITY["cantina"] + Vector3(0.0, 3.0, 0.0), Color(1.0, 0.74, 0.38), 2.6, 12.0],
		[CITY["bar"] + Vector3(-1.2, 2.4, 2.0), Color(1.0, 0.62, 0.24), 2.4, 9.0],
		[CITY["sabacc"] + Vector3(0.0, 2.2, 0.0), Color(0.28, 0.84, 1.0), 1.2, 6.0],
	] if KessaraPlaces.USE_NEW else [
		[Vector3(-13.5, 3.8, 1.5),  Color(1.0, 0.74, 0.38), 3.4, 15.0],
		[Vector3(-16.2, 2.8, 1.5),  Color(1.0, 0.62, 0.24), 2.4, 9.0],
		[Vector3(-12.2, 2.4, 4.8),  Color(0.28, 0.84, 1.0), 1.4, 7.5],
	]:
		var cl := OmniLight3D.new()
		cl.position = c_lgt[0]
		cl.light_color = c_lgt[1]
		cl.light_energy = float(c_lgt[2])
		cl.omni_range = float(c_lgt[3])
		cl.distance_fade_enabled = true
		cl.distance_fade_begin = 20.0
		cl.distance_fade_length = 6.0
		cl.shadow_enabled = false
		_mos_vespera_hub.add_child(cl)

	var holo_sabacc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.12
	cyl.height = 0.72
	var hm := ShaderMaterial.new()
	hm.shader = _holo_shader
	hm.set_shader_parameter("holo_color", Vector3(0.24, 0.85, 1.0))
	cyl.material = hm
	holo_sabacc.mesh = cyl
	holo_sabacc.position = CITY["sabacc"] + Vector3(0.0, 1.25, 0.0)
	holo_sabacc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mos_vespera_hub.add_child(holo_sabacc)
	_booth_nodes["sabacc"] = holo_sabacc

	var bounty_holo := MeshInstance3D.new()
	var pyr := PrismMesh.new()
	pyr.size = Vector3(0.55, 0.62, 0.55)
	var bm := ShaderMaterial.new()
	bm.shader = _holo_shader
	bm.set_shader_parameter("holo_color", Vector3(1.0, 0.70, 0.24))
	pyr.material = bm
	bounty_holo.mesh = pyr
	bounty_holo.position = CITY["bounties"] + Vector3(0.0, 1.48, 0.0)
	bounty_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mos_vespera_hub.add_child(bounty_holo)
	_booth_nodes["bounties"] = bounty_holo

	_cantina_music = AudioStreamPlayer3D.new()
	_cantina_music.bus = &"Music"
	_cantina_music.stream = AudioDirector.get_stream("cantina_groove")
	_cantina_music.position = CITY["cantina"] + Vector3(0.0, 2.0, 0.0)
	_cantina_music.unit_size = 5.5
	_cantina_music.max_distance = 24.0
	_cantina_music.volume_db = -4.0
	_mos_vespera_hub.add_child(_cantina_music)
	if _cantina_music.stream != null:
		_cantina_music.play()


func _spawn_salvage_crates() -> void:
	for info in [
		[CITY["crate_bazaar"], "bazaar crate", 0],
		[CITY["crate_canyon"], "canyon supply", 0],
		[CITY["crate_imperial"], "imperial cache", 1],
		[CITY["crate_docking"], "docking crate", 1],
	]:
		var sc := SalvageCrate.new()
		sc.position = info[0]
		sc.crate_label = info[1]
		sc.loot_tier = int(info[2])
		sc.managed_by_world = true
		_mos_vespera_hub.add_child(sc)


func _place_patrol(npc: FrontierNPC) -> void:
	var spot: Dictionary = CITY["npcs"][npc.display_name]
	npc.position = spot["pos"]
	npc.patrol_offsets.assign(spot["patrol"])


func _spawn_npcs_and_enemies() -> void:
	# Patrolling Frontier Merchant (named, talkable contact for q_first_blaster!)
	var c1 := NPC_SCENE.instantiate() as FrontierNPC
	c1.role = FrontierNPC.Role.CITIZEN_PATROL
	c1.visual_variant = "merchant"
	c1.display_name = "Moisture Trader"
	c1.can_talk = true
	c1.npc_role_title = "Bazaar Supply Trader"
	c1.mission_hook_id = "q_first_blaster"
	c1.dialogue_lines = PackedStringArray([
		"You are from the Meridian Star, aren't you? Grab scrap alloys outside the north gate and check the Fabrication Workbench.",
		"Craft yourself a proper DL-44 Heavy Blaster before heading out past the canyon rim.",
	])
	_place_patrol(c1)
	_mos_vespera_hub.add_child(c1)

	# Patrolling Twi'lek Frontier Scout across the bazaar & archway!
	var c2 := NPC_SCENE.instantiate() as FrontierNPC
	c2.role = FrontierNPC.Role.CITIZEN_PATROL
	c2.visual_variant = "scout"
	c2.display_name = "Twi'lek Pathfinder"
	c2.can_talk = true
	c2.npc_role_title = "Canyon Trail Scout"
	c2.mission_hook_id = "q_grapple_rig"
	c2.dialogue_lines = PackedStringArray([
		"The upper terraces give the cleanest sightlines out across the Badlands.",
		"Recover a couple relay circuits and build a Grappling Hook — you'll thank me on the canyon ledges.",
	])
	_place_patrol(c2)
	_mos_vespera_hub.add_child(c2)

	# Ambient strolling filler citizens (NO [E] Talk prompt!)
	for amb in [
		["merchant", "Desert Citizen"],
		["scout", "Starport Courier"],
	]:
		var ac := NPC_SCENE.instantiate() as FrontierNPC
		ac.role = FrontierNPC.Role.CITIZEN_PATROL
		ac.visual_variant = amb[0]
		ac.display_name = amb[1]
		ac.can_talk = false
		_place_patrol(ac)
		_mos_vespera_hub.add_child(ac)

	# Named Town & Cantina Contacts (unique lore dialogue + mission hooks!)
	for b_info in [
		["Canyon Watcher", "scout", "Rim Lookout", "", PackedStringArray([
			"Quiet dusk over the gorge so far — just freighter contrails high above the twin moons.",
			"Keep an eye on the drydock ridge if you ever seize a capital runner.",
		])],
		["Rim Outfitter", "merchant", "Exile Contact", "q_first_blaster", PackedStringArray([
			"I found you in an escape pod after the Empire shot down your ship. Your Exile Quarters sit just east of the plaza with a Wardrobe Mirror inside.",
			"Salvage a little Durasteel and visit the Fabrication Workbench — earn your blaster before chasing the canyons.",
		])],
		["Upper Terrace Trader", "merchant", "Terrace Peddler", "", PackedStringArray([
			"Higher up the sandstone catches the breeze better — less grit in the fuel injectors.",
			"If the Mission Table has contracts for Ignis Prime, pack Beskar patience.",
		])],
		["Bazaar Grocer", "merchant", "Market Vendor", "", PackedStringArray([
			"Spiced jerky and blue milk keep you moving when the canyon sun drains your stamina.",
		])],
		["Cantina Barkeep", "merchant", "Cantina Barkeep", "", PackedStringArray([
			"Pull up a stool, pilot. The Sabacc table's warm and the Imperials stay outside the walls.",
		])],
		["Bounty Scout", "scout", "Guild Informant", "q_canyon_speeder", PackedStringArray([
			"A raider crew holed up in the southern dunes stole a clean 74-Z repulsor coil.",
			"Check the Mission Table if you'd rather ride than walk across Kessara.",
		])],
		["Corellian Gambler", "raider", "Freighter Drifter", "q_smuggler_freighter", PackedStringArray([
			"My friend Dace flies a YT-1300. He picks up people the Empire is looking for, and he never talks about it.",
		])],
	]:
		var p := NPC_SCENE.instantiate() as FrontierNPC
		p.role = FrontierNPC.Role.CANTINA_PATRON
		p.display_name = b_info[0]
		p.visual_variant = b_info[1]
		p.can_talk = true
		p.npc_role_title = b_info[2]
		p.mission_hook_id = b_info[3]
		p.dialogue_lines = b_info[4]
		p.position = CITY["npcs"][p.display_name]["pos"]
		p.rotation_degrees = Vector3(0.0, CITY["npcs"][p.display_name]["yaw"], 0.0)
		_mos_vespera_hub.add_child(p)
		if p.display_name == "Cantina Barkeep":
			_booth_nodes["barkeep"] = p

	# Rolling R4-K7 Astromech Droid on the cobblestones (concept_05 foreground!)
	var astro := NPC_SCENE.instantiate() as FrontierNPC
	astro.role = FrontierNPC.Role.ASTROMECH_DROID
	astro.display_name = "R4-K7"
	_place_patrol(astro)
	_mos_vespera_hub.add_child(astro)

	# GNK-7 Gonk Utility Droid
	var gonk := NPC_SCENE.instantiate() as FrontierNPC
	gonk.role = FrontierNPC.Role.GONK_DROID
	gonk.display_name = "GNK-7"
	_place_patrol(gonk)
	_mos_vespera_hub.add_child(gonk)

	# Note: Test Canyon Raiders & Sentry Turrets removed from Mos Vespera main town so spawn stays peaceful.


func _build_orbital_layer() -> void:
	# Overhead real space layer seamlessly reachable by climbing above Kessara!
	# Rich Star Wars orbital field: 3 distinct mini-moons (one ringed!), 160-instance belt,
	# 32 solid collidable hero asteroids (10 with ore crystals), 3 rotating nav buoys,
	# 760 multi-tinted stars, 6 nebula wisps, and interplanetary corridor beacons!
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.36, 0.31, 0.28)
	rock_mat.roughness = 0.94
	var ice_rock_mat := StandardMaterial3D.new()
	ice_rock_mat.albedo_color = Color(0.46, 0.50, 0.56)
	ice_rock_mat.roughness = 0.88
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crystal_mat.albedo_color = Color(0.32, 0.88, 1.0)
	var amber_crystal_mat := StandardMaterial3D.new()
	amber_crystal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_crystal_mat.albedo_color = Color(1.0, 0.72, 0.28)

	# 1. 72 Solid collidable hero asteroids scattered across multiple orbital & deep-space rings (450m .. 6800m)!
	for i in 72:
		var s: float = rng.randf_range(6.0, 22.0)
		var body := StaticBody3D.new()
		body.name = "OrbitAsteroid_%d" % i
		body.collision_layer = 1 << 0
		body.collision_mask = 0
		var ang: float = TAU * float(i) / 72.0 + rng.randf_range(-0.22, 0.22)
		var ring_band: int = i % 3
		var dist: float = rng.randf_range(450.0, 1450.0) if ring_band == 0 else (rng.randf_range(1800.0, 3800.0) if ring_band == 1 else rng.randf_range(4200.0, 6800.0))
		body.position = Vector3(cos(ang) * dist, ORBIT_CENTER_Y + rng.randf_range(-750.0, 750.0), sin(ang) * dist)
		body.rotation = Vector3(rng.randf_range(0, PI), rng.randf_range(0, PI), rng.randf_range(0, PI))
		var col := CollisionShape3D.new()
		var sp_col := SphereShape3D.new()
		sp_col.radius = s * 0.95
		col.shape = sp_col
		body.add_child(col)
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = s
		sm.height = s * 1.8
		sm.radial_segments = 7
		sm.rings = 4
		sm.material = ice_rock_mat if (i % 3 == 0) else rock_mat
		rock.mesh = sm
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.scale = Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.15), rng.randf_range(0.7, 1.3))
		body.add_child(rock)
		if i < 10:
			for k in 3:
				var shard := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.05
				cm.bottom_radius = rng.randf_range(0.4, 0.9)
				cm.height = rng.randf_range(2.2, 5.2)
				cm.radial_segments = 5
				cm.material = crystal_mat if (i % 2 == 0) else amber_crystal_mat
				shard.mesh = cm
				var sdir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.0), rng.randf_range(-1, 1)).normalized()
				shard.position = sdir * (s * 0.85)
				shard.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6))
				shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				body.add_child(shard)
		body.visible = false
		_orbit_group.add_child(body)
		_orbital_moons.append(body)

	# 2. 360-instance decorative wide tilted Asteroid Belt spanning up to 7200m (1 MultiMesh draw call!)
	var belt_mm := MultiMesh.new()
	belt_mm.transform_format = MultiMesh.TRANSFORM_3D
	belt_mm.instance_count = 360
	var belt_rock := SphereMesh.new()
	belt_rock.radius = 1.0
	belt_rock.height = 1.75
	belt_rock.radial_segments = 6
	belt_rock.rings = 3
	belt_rock.material = rock_mat
	belt_mm.mesh = belt_rock
	for i in 360:
		var ba: float = rng.randf_range(0.0, TAU)
		var br: float = rng.randf_range(750.0, 7200.0)
		var by: float = sin(ba) * br * 0.09 + rng.randf_range(-420.0, 480.0)
		var bsc: float = rng.randf_range(5.0, 24.0)
		var bas := Basis.from_euler(Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU)))
		bas = bas.scaled(Vector3(bsc * rng.randf_range(0.7, 1.4), bsc * rng.randf_range(0.5, 1.1), bsc * rng.randf_range(0.7, 1.3)))
		belt_mm.set_instance_transform(i, Transform3D(bas, Vector3(cos(ba) * br, by, sin(ba) * br)))
	_orbital_belt_mm = MultiMeshInstance3D.new()
	_orbital_belt_mm.name = "OrbitAsteroidBelt"
	_orbital_belt_mm.multimesh = belt_mm
	_orbital_belt_mm.position = Vector3(0.0, ORBIT_CENTER_Y, 0.0)
	_orbital_belt_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orbital_belt_mm.visibility_range_end = UnifiedSpaceSector.ASTEROID_CULL_DISTANCE
	_orbital_belt_mm.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	_orbital_belt_mm.visible = false
	_orbit_group.add_child(_orbital_belt_mm)

	# 3. 3 Rotating Orbital Navigation Relay Buoys along the orbital lane
	var buoy_metal := StandardMaterial3D.new()
	buoy_metal.albedo_color = Color(0.52, 0.56, 0.62)
	buoy_metal.metallic = 0.78
	buoy_metal.roughness = 0.36
	var buoy_glow := StandardMaterial3D.new()
	buoy_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	buoy_glow.albedo_color = Color(0.28, 0.88, 1.0)
	var buoy_amber := StandardMaterial3D.new()
	buoy_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	buoy_amber.albedo_color = Color(1.0, 0.72, 0.24)
	_orbital_buoy_nodes.clear()
	for bi in 3:
		var bang: float = TAU * float(bi) / 3.0 + 0.45
		var bnode := Node3D.new()
		bnode.name = "OrbitalBuoy_%d" % bi
		bnode.position = Vector3(cos(bang) * 1450.0, ORBIT_CENTER_Y + float(bi - 1) * 95.0, sin(bang) * 1450.0)
		bnode.visible = false
		var ring_mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 5.4; tm.outer_radius = 6.2; tm.rings = 20; tm.ring_segments = 8
		tm.material = buoy_metal
		ring_mi.mesh = tm
		bnode.add_child(ring_mi)
		var core_mi := MeshInstance3D.new()
		var csm := SphereMesh.new()
		csm.radius = 2.0; csm.height = 4.0
		csm.radial_segments = 12; csm.rings = 8
		csm.material = buoy_glow if bi != 1 else buoy_amber
		core_mi.mesh = csm
		core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bnode.add_child(core_mi)
		var ant_mi := MeshInstance3D.new()
		var acm := CylinderMesh.new()
		acm.top_radius = 0.18; acm.bottom_radius = 0.38; acm.height = 16.0
		acm.material = buoy_metal
		ant_mi.mesh = acm
		bnode.add_child(ant_mi)
		_orbit_group.add_child(bnode)
		_orbital_buoy_nodes.append(bnode)

	# 4. Richer Multi-Tinted Starfield pushed far behind expanded deep space (24000..36000m!)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 1100
	var star_m := BoxMesh.new()
	star_m.size = Vector3(42.0, 42.0, 42.0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color.WHITE
	star_m.material = smat
	mm.mesh = star_m
	var star_palette := [
		Color(0.98, 0.97, 0.94),
		Color(0.76, 0.88, 1.0),
		Color(1.0, 0.86, 0.64),
		Color(0.88, 0.82, 1.0),
	]
	for i in 1100:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var st_sc: float = rng.randf_range(0.65, 1.95)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * st_sc), dir * rng.randf_range(24000.0, 36000.0)))
		mm.set_instance_color(i, star_palette[i % star_palette.size()])
	_stars_mesh = MultiMeshInstance3D.new()
	_stars_mesh.name = "OrbitalStarfield"
	_stars_mesh.multimesh = mm
	_stars_mesh.visible = false
	_orbit_group.add_child(_stars_mesh)

	# 5. Subtle Volumetric Additive Nebula Dust Wisps around far orbital horizon (wide, soft, layered!)
	var neb_grad_colors := [
		Color(0.95, 0.54, 0.24, 0.085),
		Color(0.42, 0.28, 0.78, 0.09),
		Color(0.22, 0.72, 0.76, 0.08),
	]
	_orbital_nebula_nodes.clear()
	for ni in 6:
		var n_ang: float = TAU * float(ni) / 6.0 + 0.22
		var n_col: Color = neb_grad_colors[ni % neb_grad_colors.size()]
		var gtex := GradientTexture2D.new()
		gtex.width = 64; gtex.height = 64
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(0.5, 0.0)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([n_col, Color(n_col.r, n_col.g, n_col.b, n_col.a * 0.36), Color(n_col.r, n_col.g, n_col.b, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
		gtex.gradient = grad
		var nmat := StandardMaterial3D.new()
		nmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		nmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		nmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		nmat.albedo_texture = gtex
		var qm := QuadMesh.new()
		qm.size = Vector2(22000.0, 9500.0)
		qm.material = nmat
		var nmi := MeshInstance3D.new()
		nmi.name = "NebulaWisp_%d" % ni
		nmi.mesh = qm
		nmi.position = Vector3(cos(n_ang) * 21000.0, ORBIT_CENTER_Y + rng.randf_range(-1200.0, 1800.0), sin(n_ang) * 21000.0)
		nmi.look_at_from_position(nmi.position, Vector3(0.0, ORBIT_CENTER_Y, 0.0), Vector3.UP)
		nmi.rotate_object_local(Vector3.BACK, rng.randf_range(-0.35, 0.35))
		nmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nmi.visible = false
		_orbit_group.add_child(nmi)
		_orbital_nebula_nodes.append(nmi)

	# 6. 3 Distinct Mini-Moons in Orbit (Primary cratered, Ringed ochre-ice, Close basalt Crag!)
	_orbital_moons.clear()
	_orbital_planet_shader = load("res://assets/shaders/orbital_planet.gdshader") as Shader
	_orbital_atmo_shader = load("res://assets/shaders/orbital_atmo.gdshader") as Shader
	_orbital_moon_shader = load("res://assets/shaders/orbital_moon.gdshader") as Shader

	_moon_primary = MeshInstance3D.new()
	_moon_primary.name = "OrbitalMoon_Primary"
	var psp := SphereMesh.new()
	psp.radius = 240.0; psp.height = 480.0; psp.radial_segments = 40; psp.rings = 24
	if _orbital_moon_shader != null:
		var moon_smat := ShaderMaterial.new()
		moon_smat.shader = _orbital_moon_shader
		moon_smat.set_shader_parameter("base_color", Color(0.70, 0.66, 0.61))
		moon_smat.set_shader_parameter("maria_color", Color(0.36, 0.34, 0.33))
		moon_smat.set_shader_parameter("rim_color", Color(0.95, 0.78, 0.56))
		psp.material = moon_smat
	else:
		var moon_mat := StandardMaterial3D.new()
		moon_mat.roughness = 0.94
		moon_mat.albedo_color = Color(0.68, 0.66, 0.62)
		psp.material = moon_mat
	_moon_primary.mesh = psp
	_moon_primary.position = Vector3(2100.0, ORBIT_CENTER_Y + 480.0, -3400.0)
	_moon_primary.visible = false
	_orbit_group.add_child(_moon_primary)
	_distant_planet_mesh = _moon_primary
	_orbital_moons.append(_moon_primary)

	_moon_primary_halo = MeshInstance3D.new()
	_moon_primary_halo.name = "OrbitalMoon_PrimaryHalo"
	var asp := SphereMesh.new()
	asp.radius = 258.0; asp.height = 516.0; asp.radial_segments = 32; asp.rings = 18
	if _orbital_atmo_shader != null:
		var asmat := ShaderMaterial.new()
		asmat.shader = _orbital_atmo_shader
		asmat.set_shader_parameter("atmo_color", Color(0.95, 0.72, 0.44))
		asmat.set_shader_parameter("intensity", 0.9)
		asmat.set_shader_parameter("rim_power", 3.6)
		asp.material = asmat
	else:
		var amat := StandardMaterial3D.new()
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		amat.cull_mode = BaseMaterial3D.CULL_FRONT
		amat.albedo_color = Color(0.95, 0.72, 0.44, 0.22)
		asp.material = amat
	_moon_primary_halo.mesh = asp
	_moon_primary_halo.position = _moon_primary.position
	_moon_primary_halo.visible = false
	_orbit_group.add_child(_moon_primary_halo)
	_distant_planet_atmo = _moon_primary_halo
	_orbital_moons.append(_moon_primary_halo)

	_moon_ringed = Node3D.new()
	_moon_ringed.name = "OrbitalMoon_Ringed"
	_moon_ringed.position = Vector3(-2400.0, ORBIT_CENTER_Y + 320.0, -2100.0)
	_moon_ringed.rotation_degrees = Vector3(16.0, 22.0, -24.0)
	_moon_ringed.visible = false
	var r_body := MeshInstance3D.new()
	var rsp := SphereMesh.new()
	rsp.radius = 150.0; rsp.height = 300.0; rsp.radial_segments = 32; rsp.rings = 18
	if _orbital_moon_shader != null:
		var r_smat := ShaderMaterial.new()
		r_smat.shader = _orbital_moon_shader
		r_smat.set_shader_parameter("base_color", Color(0.80, 0.72, 0.58))
		r_smat.set_shader_parameter("maria_color", Color(0.46, 0.39, 0.32))
		r_smat.set_shader_parameter("rim_color", Color(0.96, 0.86, 0.68))
		rsp.material = r_smat
	else:
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.76, 0.68, 0.56)
		rmat.roughness = 0.88
		rsp.material = rmat
	r_body.mesh = rsp
	_moon_ringed.add_child(r_body)
	var ring_disc := MeshInstance3D.new()
	var r_cyl := TorusMesh.new()
	r_cyl.inner_radius = 198.0; r_cyl.outer_radius = 320.0; r_cyl.rings = 48; r_cyl.ring_segments = 6
	var r_disc_mat := StandardMaterial3D.new()
	r_disc_mat.albedo_color = Color(0.84, 0.76, 0.62, 0.52)
	r_disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r_disc_mat.roughness = 0.82
	r_cyl.material = r_disc_mat
	ring_disc.mesh = r_cyl
	ring_disc.scale = Vector3(1.0, 0.06, 1.0)
	_moon_ringed.add_child(ring_disc)
	_orbit_group.add_child(_moon_ringed)
	_orbital_moons.append(_moon_ringed)

	_moon_crag = MeshInstance3D.new()
	_moon_crag.name = "OrbitalMoon_Crag"
	var csp := SphereMesh.new()
	csp.radius = 95.0; csp.height = 190.0; csp.radial_segments = 24; csp.rings = 14
	if _orbital_moon_shader != null:
		var c_smat := ShaderMaterial.new()
		c_smat.shader = _orbital_moon_shader
		c_smat.set_shader_parameter("base_color", Color(0.32, 0.31, 0.34))
		c_smat.set_shader_parameter("maria_color", Color(0.14, 0.14, 0.17))
		c_smat.set_shader_parameter("rim_color", Color(0.28, 0.78, 0.92))
		c_smat.set_shader_parameter("glow_amount", 0.55)
		csp.material = c_smat
	else:
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.28, 0.27, 0.30)
		cmat.roughness = 0.90
		cmat.emission_enabled = true
		cmat.emission = Color(0.26, 0.68, 0.86)
		cmat.emission_energy_multiplier = 0.45
		csp.material = cmat
	_moon_crag.mesh = csp
	_moon_crag.position = Vector3(1250.0, ORBIT_CENTER_Y - 120.0, 1650.0)
	_moon_crag.scale = Vector3(1.15, 0.88, 1.05)
	_moon_crag.visible = false
	_orbit_group.add_child(_moon_crag)
	_orbital_moons.append(_moon_crag)

	# 7. Unified Wild Space Sector (real continuous 22km+ sector with Kessara, Ignis, Virelia & DS-1 Battle Station!)
	_unified_space = UnifiedSpaceSector.new()
	_unified_space.name = "UnifiedSpaceSector"
	_unified_space.visible = false
	_orbit_group.add_child(_unified_space)
	_unified_space.build_sector(_current_system_planet, Vector3(0.0, ORBIT_CENTER_Y, 0.0), true)

	_space_encounters = SpaceEncounterManager.new()
	_space_encounters.name = "SpaceEncounterManager"
	_space_encounters.visible = false
	_space_encounters.encounter_resolved.connect(func(enc_id: String, _rew: Dictionary) -> void:
		if _mission_mgr != null and _hero != null and _hero.stats != null:
			_mission_mgr.record_event(_hero.stats, "space_encounter", {"encounter_id": enc_id}, _hero))
	_orbit_group.add_child(_space_encounters)

	# Compatibility references pointing straight to the real Kessara LOD planet & atmosphere inside UnifiedSpaceSector
	var kess_holder := _unified_space._body_nodes.get("kessara", null) as Node3D
	if kess_holder != null:
		_orbital_planet_sphere = kess_holder.get_node_or_null("OrbitalPlanetSphere") as MeshInstance3D
		_orbital_planet_atmo = kess_holder.get_node_or_null("OrbitalPlanetAtmoRim") as MeshInstance3D
		if _orbital_planet_sphere != null:
			_orbital_planet_sphere.visible = false
		if _orbital_planet_atmo != null:
			_orbital_planet_atmo.visible = false
	_beacon_root = Node3D.new()
	_beacon_root.name = "InterplanetaryBeacons"
	_beacon_root.visible = false
	_orbit_group.add_child(_beacon_root)
	_rebuild_planet_corridor_beacons()


func _planet_type_idx(pid: String) -> int:
	if pid == "ignis":
		return 1
	if pid == "virelia":
		return 2
	return 0


func _rebuild_planet_corridor_beacons() -> void:
	_planet_beacons.clear()
	if _unified_space == null:
		return
	var origin_local := Vector3(0.0, ORBIT_CENTER_Y, 0.0)
	for bid_var in UnifiedSpaceSector.body_ids():
		var bid: String = str(bid_var)
		if bid == _current_system_planet:
			continue
		var spec: Dictionary = UnifiedSpaceSector.SECTOR_BODIES[bid]
		var bpos: Vector3 = _unified_space.get_body_local_pos(bid)
		var dir: Vector3 = (bpos - origin_local).normalized()
		_planet_beacons.append({
			"id": bid,
			"name": str(spec["name"]),
			"dir": dir,
			"pos": bpos,
			"color": spec["atmo_color"],
		})


func _convert_to_curved_mat(src: BaseMaterial3D) -> ShaderMaterial:
	return CurvedWorldHelper.convert_material(src)


func _apply_curved_materials_recursive(root: Node) -> void:
	CurvedWorldHelper.apply_recursive(root)


func _spawn_player_and_hud() -> void:
	_hero = HERO_SCENE.instantiate() as HeroController
	_hero.name = "Hero"
	_hero.add_to_group("player")
	_hero.position = CITY["hero_spawn"]
	add_child(_hero)
	if KessaraPlaces.USE_NEW:
		_canyon_gas = CanyonGas.new()
		_canyon_gas.setup(self)
		add_child(_canyon_gas)
	if not HolonetNet.active_hero.is_empty():
		_hero.apply_hero_profile(HolonetNet.active_hero)

	_comms_voice = CommsVoice.new()
	_comms_voice.name = "CommsVoice"
	add_child(_comms_voice)

	_hud = HUD_SCENE.instantiate() as WildSpaceHUD
	_hud.name = "HUD"
	_hud.reset_character_requested.connect(_reset_character_full)
	_hud.dev_action_requested.connect(_on_dev_action)
	_hud.planet_map_requested.connect(_open_surface_map)
	add_child(_hud)
	_hud.set_hero(_hero)

	_flight_hud = FLIGHT_HUD_SCENE.instantiate() as FlightHUD
	_flight_hud.name = "FlightHUD"
	_flight_hud.visible = false
	_flight_hud.jump_planet_requested.connect(_on_hyperspace_jump)
	_flight_hud.reset_character_requested.connect(_reset_character_full)
	_flight_hud.dev_action_requested.connect(_on_dev_action)
	_flight_hud.surface_map_requested.connect(_open_surface_map)
	_flight_hud.main_menu_requested.connect(func() -> void:
		get_tree().paused = false
		if HolonetNet != null:
			HolonetNet.disconnect_session()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	add_child(_flight_hud)
	_wrecks.setup(self)
	add_child(_wrecks)
	_hyperdrive = Hyperdrive.new()
	_hyperdrive.name = "Hyperdrive"
	_hyperdrive.setup(self)
	add_child(_hyperdrive)

	# Unified zoomable hand-drawn Planet Surface Map overlay (layer 11)
	_surface_map_layer = CanvasLayer.new()
	_surface_map_layer.name = "PlanetSurfaceMapLayer"
	_surface_map_layer.layer = 11
	_surface_map_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_surface_map_layer)
	_surface_map = PlanetSurfaceMap.new()
	_surface_map.visible = false
	_surface_map.closed.connect(_close_surface_map)
	_surface_map.switch_to_galaxy_requested.connect(func() -> void:
		# The galaxy map lives on the flight HUD, which is hidden on foot and on a speeder
		if _player_mode in ["pilot", "turret"] and _flight_hud != null:
			_close_surface_map()
			_flight_hud._set_map_open(true)
		else:
			_surface_map.show_hint("Board your ship and take the pilot seat to plot hyperspace jumps"))
	_surface_map.mission_picked.connect(func(mid: String) -> void:
		if MissionManager.track(_hero.stats, mid):
			_hero.commit_hero_progress()
			_surface_map.set_mission_markers(_gather_mission_map_markers()))
	_surface_map.waypoint_changed.connect(_on_surface_waypoint_changed)
	_surface_map.teleport_requested.connect(_on_dev_teleport)
	_surface_map_layer.add_child(_surface_map)

	_waypoint_beacon_3d = MeshInstance3D.new()
	_waypoint_beacon_3d.name = "TemporaryWaypointBeacon"
	var wcm := CylinderMesh.new()
	wcm.top_radius = 0.42
	wcm.bottom_radius = 0.85
	wcm.height = 140.0
	wcm.radial_segments = 12
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wmat.albedo_color = Color(0.95, 0.66, 0.24, 0.28)
	wcm.material = wmat
	_waypoint_beacon_3d.mesh = wcm
	_waypoint_beacon_3d.visible = false
	_waypoint_beacon_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_waypoint_beacon_3d)

	_mission_beacon_3d = MeshInstance3D.new()
	_mission_beacon_3d.name = "MissionGuidanceBeacon"
	var mcm := CylinderMesh.new()
	mcm.top_radius = 1.0
	mcm.bottom_radius = 1.0
	mcm.height = MISSION_BEAM_HEIGHT
	mcm.radial_segments = 16
	mcm.cap_top = false
	mcm.cap_bottom = false
	var mmat := ShaderMaterial.new()
	mmat.shader = load("res://assets/shaders/mission_beam.gdshader")
	mcm.material = mmat
	_mission_beacon_3d.mesh = mcm
	_mission_beacon_3d.visible = false
	_mission_beacon_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mission_beacon_3d)

	if HolonetNet.is_online_coop():
		GameEvents.session_info_changed.emit("Co-op", HolonetNet.current_room_code, HolonetNet.current_room_peers.size() + 1)
	else:
		GameEvents.session_info_changed.emit("Offline", "", 1)


func _place_workbench_and_studio() -> void:
	_workbench = WORKBENCH_SCENE.instantiate() as FabricationWorkbench
	_workbench.name = "FabricationWorkbench"
	_workbench.managed_by_world = true
	_workbench.position = CITY["workbench"]
	_workbench.rotation_degrees = Vector3(0.0, CITY["workbench_yaw"], 0.0)
	_workbench.open_studio_requested.connect(func() -> void: _open_studio(true))
	_mos_vespera_hub.add_child(_workbench)

	_studio = STUDIO_SCENE.instantiate() as BlueprintStudio
	_studio.name = "BlueprintStudio"
	_studio.visible = false
	_studio.studio_closed.connect(_on_studio_closed)
	_studio.fabricate_requested.connect(_on_studio_fabricate)
	add_child(_studio)
	if _hero != null:
		_studio.set_hero(_hero)


func _setup_shipyard_pad() -> void:
	if _hero != null and _hero.equipped_ship_id != "":
		_selected_ship_id = _hero.equipped_ship_id
	if _hero != null and _hero.stats != null:
		if _hero.stats.selected_capital_ship != "":
			_selected_capital_ship_id = _hero.stats.selected_capital_ship
		if _hero.stats.selected_speeder != "":
			_selected_speeder_id = _hero.stats.selected_speeder

	if not KessaraPlaces.USE_NEW:  # the new city has it already
		_booth_nodes["terminal"] = _build_vehicle_terminal_prop(_mos_vespera_hub, CITY["shipyard_terminal"], "ShipyardTerminal")

	# Spawn LIVE seamless SixDofShip on Pad 1 (separate slot from _capital_ship so BOTH stay deployed!)
	_pad_ship = SHIP_SCENE.instantiate() as SixDofShip
	_pad_ship.name = "ActivePlayerShip"
	_pad_ship.ship_destroyed.connect(_on_ship_destroyed)
	_pad_ship.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
	add_child(_pad_ship)
	_active_ship = _pad_ship
	_flight_hud.bind_ship(_active_ship)
	_spawn_active_ship(_selected_ship_id)
	_active_ship.set_radar_texture(_flight_hud.get_radar_texture())
	var dev_all_init: bool = GameSettings != null and GameSettings.is_dev_unlock_active()
	if not dev_all_init and _hero != null and _hero.stats != null and not _hero.stats.owns_ship(_selected_ship_id):
		_set_ship_deployed(_pad_ship, false)

	# 14 Imperial TIE Fighters patrolling 5 distinct orbital & deep-space sectors around the planet!
	var tie_sectors := [
		[Vector3(0.0, ORBIT_CENTER_Y, 0.0),         320.0,  3],
		[Vector3(1450.0, ORBIT_CENTER_Y + 120.0, -900.0), 420.0, 3],
		[Vector3(-1850.0, ORBIT_CENTER_Y - 140.0, 1100.0), 460.0, 3],
		[Vector3(4400.0, ORBIT_CENTER_Y + 220.0, -2100.0), 560.0, 3],
		[Vector3(-4800.0, ORBIT_CENTER_Y - 180.0, -3400.0), 600.0, 2],
	]
	var tie_idx: int = 0
	for sec in tie_sectors:
		var scenter: Vector3 = sec[0]
		var srad: float = float(sec[1])
		var scount: int = int(sec[2])
		for k in scount:
			var tie := AIStarfighter.new()
			tie.name = "TIE_%d" % tie_idx
			tie.patrol_center = scenter
			tie.set_meta("patrols", scenter)
			tie.orbit_radius = srad + float(k) * 58.0
			tie.orbit_height = scenter.y + (-28.0 + float(k) * 28.0)
			var ang_t: float = TAU * float(k) / float(scount)
			tie.position = scenter + Vector3(cos(ang_t) * tie.orbit_radius, float(k - 1) * 22.0, sin(ang_t) * tie.orbit_radius)
			_orbit_group.add_child(tie)
			for t_gi in tie.find_children("*", "GeometryInstance3D", true, false):
				(t_gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tie.set_target(_active_ship, self)
			_orbit_ties.append(tie)
			if tie.has_method("set_orbit_active"):
				tie.call("set_orbit_active", false)
			else:
				tie.set_physics_process(false)
				tie.set_process(false)
				tie.visible = false
			tie_idx += 1


func _get_player_ships() -> Array[SixDofShip]:
	var out: Array[SixDofShip] = []
	for sh in [_pad_ship, _capital_ship, _hangar_ship] + _wrecks.ships():
		if is_instance_valid(sh) and not out.has(sh):
			out.append(sh)
	for hs in _hangar_ships:
		if hs != null and is_instance_valid(hs) and not out.has(hs):
			out.append(hs)
	return out


func _spawn_active_ship(ship_id: String) -> void:
	_selected_ship_id = ship_id
	var chosen_spec: Dictionary = ShipCatalog.get_spec(ship_id)
	if ship_id.begins_with("custom:") and HolonetNet != null:
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if "custom:" + str(d.get("blueprint_id", "")) == ship_id:
				chosen_spec = ShipCatalog.from_custom_blueprint(d)
				break
	var is_cap: bool = bool(chosen_spec.get("capital_class", false))
	var target_ship: SixDofShip = null
	if is_cap:
		if _hijack != null:
			_hijack.end("The Empire has the hacked ship back")
		_selected_capital_ship_id = ship_id
		if _capital_ship == null or not is_instance_valid(_capital_ship):
			_capital_ship = SHIP_SCENE.instantiate() as SixDofShip
			_capital_ship.name = "CapitalPlayerShip"
			_capital_ship.process_physics_priority = -1  # moves first, so whatever it carries is not a tick behind
			_capital_ship.ship_destroyed.connect(_on_ship_destroyed)
			_capital_ship.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
			add_child(_capital_ship)
		target_ship = _capital_ship
	else:
		_selected_pad_ship_id = ship_id
		if _pad_ship == null or not is_instance_valid(_pad_ship):
			_pad_ship = SHIP_SCENE.instantiate() as SixDofShip
			_pad_ship.name = "ActivePlayerShip"
			_pad_ship.ship_destroyed.connect(_on_ship_destroyed)
			_pad_ship.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
			add_child(_pad_ship)
		target_ship = _pad_ship
	_active_ship = target_ship
	_controlled_ship = target_ship
	target_ship.pilot_active = false
	target_ship.visible = true
	target_ship.set_physics_process(true)
	target_ship.collision_layer = (1 << 0) | (1 << 3)
	target_ship.load_ship_spec(chosen_spec)
	var saved_supg: Dictionary = _get_saved_ship_upgrades(ship_id)
	if not saved_supg.is_empty():
		target_ship.apply_modular_upgrades(saved_supg)
	target_ship.pilot_active = false
	target_ship.velocity = Vector3.ZERO
	target_ship.throttle = 0.0
	target_ship.is_landed = true
	target_ship.holds_still = false
	target_ship.set_meta("capital_moored", false)
	_hangar_dock_xfs.erase(target_ship)
	_guest_bays.erase(target_ship)
	target_ship.remove_meta("_docked_in_capital")
	if is_cap:
		if _current_system_planet == "ignis":
			target_ship.rotation_degrees = Vector3(0.0, -90.0, 0.0)
			target_ship.global_position = Vector3(IgnisPlaces.CAPITAL_DOCK.x, target_ship.bottom_offset + 0.02, IgnisPlaces.CAPITAL_DOCK.z)
		else:
			var dock_node := _mos_vespera_hub.get_node_or_null("CapitalFleetDock") as Node3D
			var deck_y: float = dock_node.position.y if dock_node != null else maxf(KessaraTerrainBuilder.sample_height(CAPITAL_DOCK_POS.x, CAPITAL_DOCK_POS.z) + 1.5, 4.0)
			target_ship.rotation_degrees = Vector3(0.0, -90.0, 0.0) # Bow East, BoardingRamp & open Hangar Bay West toward Mos Vespera
			target_ship.global_position = Vector3(CAPITAL_DOCK_POS.x, deck_y + target_ship.bottom_offset + 0.02, CAPITAL_DOCK_POS.z)
		target_ship.stay_here()
		CurvedWorldHelper.apply_recursive(target_ship)
		CurvedWorldHelper.set_curvature_enabled(target_ship, not _hero_aboard_ship)
	else:
		target_ship.rotation_degrees = Vector3(0.0, CITY["pad_ship_yaw"], 0.0)
		target_ship.global_position = _pad_ship_pos() + Vector3(0.0, target_ship.bottom_offset + 0.02, 0.0)
		CurvedWorldHelper.apply_recursive(target_ship)
		CurvedWorldHelper.set_curvature_enabled(target_ship, true)
	target_ship.set_parked_collision_state()
	_set_ship_deployed(target_ship, true)
	if is_cap:
		_populate_capital_default_fighters(target_ship)
	elif _hangar_ship != null and is_instance_valid(_hangar_ship) and is_cap and _hangar_ship_docked:
		_place_hangar_ship_on_pad()
	if _flight_hud != null:
		target_ship.set_radar_texture(_flight_hud.get_radar_texture())
	_apply_camera_far_clip(_in_orbit_view)


func _populate_capital_default_fighters(cap_ship: SixDofShip) -> void:
	if cap_ship == null or not cap_ship.ship_spec.has("hangar_bay"):
		return
	for old_hs in _hangar_ships:
		if is_instance_valid(old_hs):
			old_hs.queue_free()
	_hangar_ships.clear()
	for sh in _hangar_dock_xfs.keys():
		if not _guest_bays.has(sh):
			_hangar_dock_xfs.erase(sh)
	_hangar_ship = null
	var cap_id: String = str(cap_ship.ship_spec.get("id", ""))
	var default_list: Array = ["xwing", "delta7"] if cap_id == "venator_destroyer" else ["xwing"]
	var hb: Dictionary = cap_ship.ship_spec["hangar_bay"]
	var base_pad: Vector3 = hb.get("pad_local", Vector3(0.0, 0.38, 14.0))
	for i in default_list.size():
		var fid: String = str(default_list[i])
		var hs := SHIP_SCENE.instantiate() as SixDofShip
		hs.name = "HangarStarfighter_%d" % i
		hs.ship_destroyed.connect(_on_hangar_ship_destroyed)
		hs.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
		add_child(hs)
		hs.pilot_active = false
		hs.load_ship_spec(ShipCatalog.get_spec(fid))
		CurvedWorldHelper.apply_recursive(hs)
		CurvedWorldHelper.set_curvature_enabled(hs, not _hero_aboard_ship)
		var x_off: float = 0.0 if default_list.size() == 1 else (-5.5 if i == 0 else 5.5)
		var local_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), base_pad + Vector3(x_off, hs.bottom_offset + 0.02, 0.0))
		hs.global_transform = cap_ship.global_transform * local_xf
		hs.velocity = Vector3.ZERO
		hs.is_landed = true
		hs.set_parked_collision_state()
		_hangar_ships.append(hs)
		_hangar_dock_xfs[hs] = local_xf
	if not _hangar_ships.is_empty():
		_hangar_ship = _hangar_ships[0]
		_hangar_ship_id = str(default_list[0])
		_hangar_dock_local_xf = _hangar_dock_xfs[_hangar_ship]
		_hangar_ship_docked = true


func _place_hangar_ship_on_pad() -> void:
	var cap_ref: SixDofShip = _capital_ship if (_capital_ship != null and is_instance_valid(_capital_ship)) else _active_ship
	if _hangar_ship == null or not is_instance_valid(_hangar_ship) or cap_ref == null:
		return
	var hb: Dictionary = cap_ref.ship_spec.get("hangar_bay", {})
	if hb.is_empty():
		return
	var pad_local: Vector3 = hb.get("pad_local", Vector3(0.0, 0.38, 14.0))
	var x_off: float = -5.5 if (_hangar_ships.size() > 1 and _hangar_ship == _hangar_ships[0]) else 0.0
	var local_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), pad_local + Vector3(x_off, _hangar_ship.bottom_offset + 0.02, 0.0))
	_hangar_dock_local_xf = local_xf
	_hangar_dock_xfs[_hangar_ship] = local_xf
	_hangar_ship.global_transform = cap_ref.global_transform * local_xf
	_hangar_ship.velocity = Vector3.ZERO
	_hangar_ship.throttle = 0.0
	_hangar_ship.is_landed = true
	_hangar_ship.pilot_active = false
	_hangar_ship_docked = true
	CurvedWorldHelper.set_curvature_enabled(_hangar_ship, not _hero_aboard_ship)
	_hangar_ship.set_parked_collision_state()


func _spawn_hangar_ship(ship_id: String) -> void:
	var cap_ref: SixDofShip = _capital_ship if (_capital_ship != null and is_instance_valid(_capital_ship)) else _active_ship
	if cap_ref == null or not cap_ref.ship_spec.has("hangar_bay"):
		return
	_hangar_ship_id = ship_id
	var chosen_spec: Dictionary = ShipCatalog.get_spec(ship_id)
	if ship_id.begins_with("custom:") and HolonetNet != null:
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if "custom:" + str(d.get("blueprint_id", "")) == ship_id:
				chosen_spec = ShipCatalog.from_custom_blueprint(d)
				break
	if _hangar_ship == null or not is_instance_valid(_hangar_ship):
		_hangar_ship = SHIP_SCENE.instantiate() as SixDofShip
		_hangar_ship.name = "HangarStarfighter"
		_hangar_ship.ship_destroyed.connect(_on_hangar_ship_destroyed)
		_hangar_ship.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
		add_child(_hangar_ship)
	if not _hangar_ships.has(_hangar_ship):
		_hangar_ships.append(_hangar_ship)
	_hangar_ship.pilot_active = false
	_hangar_ship.load_ship_spec(chosen_spec)
	CurvedWorldHelper.apply_recursive(_hangar_ship)
	_place_hangar_ship_on_pad()
	if _flight_hud != null:
		_hangar_ship.set_radar_texture(_flight_hud.get_radar_texture())
	_apply_camera_far_clip(_in_orbit_view)
	GameEvents.toast_message.emit("Hangar bay ready: %s parked on deck" % str(chosen_spec.get("name", ship_id)))


func _on_hero_death_state_changed(is_dead: bool, _t: float, _c: bool) -> void:
	if is_dead:
		if _player_mode == "vehicle":
			_exit_speeder_mode()
		_force_release_all_ships()


func _force_release_all_ships() -> void:
	var ships: Array[SixDofShip] = []
	for cand in [_controlled_ship, _active_ship, _pad_ship, _capital_ship, _hangar_ship]:
		if cand != null and is_instance_valid(cand) and not ships.has(cand):
			ships.append(cand)
	for hs in _hangar_ships:
		if hs != null and is_instance_valid(hs) and not ships.has(hs):
			ships.append(hs)
	for sh in ships:
		sh.pilot_active = false
		sh.controls_locked = true
		for t in sh.turrets:
			if is_instance_valid(t):
				t.set_active(false)
	_active_turret_idx = -1
	if _flight_hud != null:
		_flight_hud.set_turret_ref(null)


func _on_hangar_ship_destroyed() -> void:
	_force_release_all_ships()
	GameEvents.toast_message.emit("Fighter lost. You return to your ship's hangar bay")
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		var was_flying_hangar: bool = (_player_mode == "pilot" and _controlled_ship == _hangar_ship)
		if was_flying_hangar:
			_player_mode = "foot"
			_controlled_ship = _active_ship
			if _flight_hud != null:
				_flight_hud.visible = false
				_flight_hud.set_camera_override(null)
				if _active_ship != null:
					_flight_hud.bind_ship(_active_ship)
			if _hud != null:
				_hud.visible = true
		if _active_ship != null and _active_ship.ship_spec.has("hangar_bay"):
			_spawn_hangar_ship(_hangar_ship_id)
			if was_flying_hangar and _hero != null:
				var cb: Dictionary = _active_ship.ship_spec.get("cabin_bounds", {})
				_hero.respawn_at_start(_active_ship.global_transform * (cb.get("exit_local", Vector3(0.0, 5.15, -33.2)) as Vector3))
				_hero_aboard_ship = true
				_hero.sync_camera_preference())


func _is_point_in_hangar_bay(world_pos: Vector3, margin: float = 2.5, big: SixDofShip = null) -> bool:
	var cap_ref: SixDofShip = big if big != null else (_capital_ship if is_instance_valid(_capital_ship) else _active_ship)
	if cap_ref == null or not cap_ref.ship_spec.has("hangar_bay"):
		return false
	var hb: Dictionary = cap_ref.ship_spec["hangar_bay"]
	var bmin: Vector3 = (hb.get("bounds_min", Vector3(-11.0, 0.35, 1.0)) as Vector3) - Vector3(margin, 1.5, margin)
	var bmax: Vector3 = (hb.get("bounds_max", Vector3(11.0, 10.6, 27.0)) as Vector3) + Vector3(margin, 1.5, margin)
	var lp: Vector3 = cap_ref.to_local(world_pos)
	return lp.x >= bmin.x and lp.x <= bmax.x and lp.y >= bmin.y and lp.y <= bmax.y and lp.z >= bmin.z and lp.z <= bmax.z


func _reset_character_full() -> void:
	if _player_mode == "vehicle" and _active_speeder != null:
		_active_speeder.detach_rider(self)
		_active_speeder.exit_vehicle()
		_climb_off_animal()
		if _hero != null:
			_hero.set_mounted_vehicle_pose(false)
			_hero.animator.set_sitting(&"")
	elif _player_mode == "turret" and _active_turret_idx >= 0 and _active_turret_idx < _active_ship.turrets.size():
		_active_ship.turrets[_active_turret_idx].set_active(false)
	elif _player_mode == "pilot":
		var ship_ref: SixDofShip = _controlled_ship if (_controlled_ship != null and is_instance_valid(_controlled_ship)) else _active_ship
		if ship_ref != null:
			ship_ref.exit_pilot_seat()
	_controlled_ship = _active_ship
	_player_mode = "foot"
	_active_turret_idx = -1
	_hero_aboard_ship = false
	if _flight_hud != null:
		_flight_hud.visible = false
		_flight_hud.set_camera_override(null)
		if _active_ship != null:
			_flight_hud.bind_ship(_active_ship)
	if _hud != null:
		_hud.visible = true
	if _hero != null:
		if not _mission_dir.respawn_aboard():
			_hero.respawn_at_start(_city_spot("hero_spawn") + Vector3(0.0, 0.1, 0.0))
		_hero.sync_camera_preference()


func _on_dev_action(action_id: String) -> void:
	if GameSettings == null or not GameSettings.dev_mode or _hero == null:
		return
	match action_id:
		"unlock_all":
			GameSettings.dev_unlock_all = not GameSettings.dev_unlock_all
			GameEvents.toast_message.emit("DEV: All schematics, vehicles and ships = %s" % ("ON" if GameSettings.dev_unlock_all else "OFF"))
		"unlock_missions":
			GameSettings.dev_unlock_missions = not GameSettings.dev_unlock_missions
			GameEvents.missions_updated.emit(_hero.stats.active_missions.duplicate(true), _hero.stats.completed_missions)
			GameEvents.toast_message.emit("DEV: All missions and bounties = %s" % ("ON" if GameSettings.dev_unlock_missions else "OFF"))
		"add_xp":
			_hero.grant_reward(1000, 0, {}, "dev")
			GameEvents.toast_message.emit("DEV: +1000 XP")
		"max_level":
			_hero.stats.level = HeroStats.MAX_LEVEL
			_hero.stats.unspent_points += 20
			_hero._refresh_derived_stats(true)
			_hero._emit_progression_state()
			_hero.commit_hero_progress()
			GameEvents.toast_message.emit("DEV: Level 30 + 20 Attribute Points")
		"max_force":
			_hero.stats.level = maxi(_hero.stats.level, 10)
			_hero.stats.force_mastery = ForceTraining.MAX_MASTERY
			_hero.stats.force_rank = ForceTraining.MAX_RANK
			_hero.stats.force_xp = 9999
			_hero._refresh_derived_stats(true)
			_hero._emit_progression_state()
			GameEvents.force_rank_changed.emit(_hero.stats.force_rank, ForceTraining.get_rank_title(_hero.stats.force_mastery))
			_hero.commit_hero_progress()
			GameEvents.toast_message.emit("DEV: Full Force Mastery unlocked (1000/1000, Triple Jump & Heavy TK)!")
		"grant_mats":
			_hero.grant_reward(0, 5000, {"durasteel": 50, "circuits": 50, "tibanna": 50, "beskar": 50, "kyber": 50}, "dev")
			GameEvents.toast_message.emit("DEV: +5000 cr & +50 all materials")
		"god_mode":
			GameSettings.dev_god_mode = not GameSettings.dev_god_mode
			if _hero.health != null:
				_hero.health.invulnerable = GameSettings.dev_god_mode
			GameEvents.toast_message.emit("DEV: God Mode = %s" % ("ON" if GameSettings.dev_god_mode else "OFF"))
		"free_fly":
			GameSettings.dev_free_fly = not GameSettings.dev_free_fly
			GameEvents.toast_message.emit("DEV: Free flying = %s" % ("ON (Space up, Ctrl down, Shift fast)" if GameSettings.dev_free_fly else "OFF"))
		"refill_vitals":
			if _hero.health != null:
				_hero.health.reset()
			_hero.stamina = _hero.max_stamina
			_hero.jetpack_fuel = _hero.max_jetpack_fuel
			GameEvents.toast_message.emit("DEV: Vitals & Jetpack refilled")
		"clear_heat":
			if _heat_sys != null:
				_heat_sys.clear_heat("dev override")
		"repair_ship":
			_spawn_active_ship(_selected_ship_id)
			GameEvents.toast_message.emit("DEV: Ship repaired & recalled to pad")


func _gather_teammate_map_markers() -> Array:
	var list: Array = []
	for pid in _remote_heroes.keys():
		var rh: RemoteHero = _remote_heroes[pid]
		if rh == null or not is_instance_valid(rh) or not rh.visible:
			continue
		list.append({
			"peer_id": int(pid),
			"name": rh.display_name,
			"pos": rh.global_position,
			"yaw": rh.rotation.y,
		})
	return list


func _on_surface_waypoint_changed(active: bool, planet_id: String, world_xz: Vector2) -> void:
	_wp_active = active
	_wp_planet = planet_id if active else ""
	var gy: float = 0.0
	if active and planet_id == "kessara":
		gy = KessaraTerrainBuilder.sample_height(world_xz.x, world_xz.y)
	_wp_world_pos = Vector3(world_xz.x, gy + 1.2, world_xz.y)
	_sync_waypoint_visuals()
	_update_mission_beacon()


func _sync_waypoint_visuals() -> void:
	var show_wp: bool = _wp_active and _wp_planet == _current_system_planet and not _in_orbit_view
	_wp_world_pos = _on_observer_side(_wp_world_pos)
	if _waypoint_beacon_3d != null:
		_waypoint_beacon_3d.visible = show_wp
		if show_wp:
			_waypoint_beacon_3d.global_position = Vector3(_wp_world_pos.x, _wp_world_pos.y + 68.0, _wp_world_pos.z)
	if _hud != null:
		_hud.set_surface_waypoint(show_wp, _wp_world_pos, "Pin")
	if _flight_hud != null:
		if not show_wp and _hud._mission_wp_active:
			_flight_hud.set_surface_waypoint(true, _hud._mission_wp_pos, "Mission")
		else:
			_flight_hud.set_surface_waypoint(show_wp, _wp_world_pos, "Pin")


func _open_surface_map() -> void:
	if _surface_map == null:
		return
	var ppos: Vector3 = _active_ship.global_position if _player_mode in ["pilot", "turret"] else (_active_speeder.global_position if _player_mode == "vehicle" and _active_speeder != null else _hero.global_position)
	var pyaw: float = _active_ship.rotation.y if _player_mode in ["pilot", "turret"] else (_active_speeder.rotation.y if _player_mode == "vehicle" and _active_speeder != null else _hero.rotation.y)
	_surface_map.set_markers(
		ppos, pyaw,
		_active_ship.global_position if _active_ship != null else Vector3.ZERO, _active_ship != null and _active_ship.visible,
		_active_speeder.global_position if _active_speeder != null else Vector3.ZERO, _active_speeder != null and _active_speeder.visible and not _active_speeder.is_destroyed,
		_current_system_planet,
		_gather_teammate_map_markers()
	)
	_surface_map.set_mission_markers(_gather_mission_map_markers())
	_surface_map.set_missions(_hero.stats.active_missions if _hero != null and _hero.stats != null else [])
	_surface_map.visible = true
	if _hero != null:
		_hero.studio_open = true
	if _active_ship != null:
		_active_ship.controls_locked = true
	if _active_speeder != null:
		_active_speeder.controls_locked = true
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.release_mouse()


func _close_surface_map() -> void:
	if _surface_map == null:
		return
	_surface_map.visible = false
	if _hero != null and _player_mode in ["foot", "vehicle"]:
		_hero.studio_open = false
	if _active_speeder != null:
		_active_speeder.controls_locked = false
	if _player_mode != "foot" and _active_ship != null:
		_active_ship.controls_locked = false
	GameSettings.capture_mouse_if_focused()


func _on_ship_destroyed() -> void:
	var was_seated: bool = (_player_mode in ["pilot", "turret"])
	var was_aboard: bool = _hero_aboard_ship
	_force_release_all_ships()
	if was_seated or was_aboard:
		if _player_mode == "turret" and _active_turret_idx >= 0 and _active_turret_idx < _active_ship.turrets.size():
			_active_ship.turrets[_active_turret_idx].set_active(false)
		_player_mode = "foot"
		_active_turret_idx = -1
		if _flight_hud != null:
			_flight_hud.visible = false
			_flight_hud.set_camera_override(null)
		if _hud != null:
			_hud.visible = true
		if _hero != null:
			_hero.visible = true
			_hero.set_physics_process(true)
			_hero.set_ship_gravity_frame(null)
			_hero.sync_camera_preference()
			if not _hero.is_downed and _hero.health != null:
				_hero.health.invulnerable = false
				_hero.health.take_damage(999.0, true, _hero.global_position, "crash")
	GameEvents.toast_message.emit("Ship destroyed — recovered at Mos Vespera Shipyard")
	get_tree().create_timer(1.8).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		_current_system_planet = "kessara"
		_switch_active_planet_surface("kessara")
		_distant_planet_mesh.visible = false
		_distant_planet_atmo.visible = false
		_hero_aboard_ship = false
		if _hero != null:
			_hero.set_ship_gravity_frame(null)
		_spawn_active_ship(_selected_ship_id)
		# Keep the Defeated screen & clickable Respawn button intact if the pilot died in the crash!
		if _hero != null and not _hero.is_downed and (was_seated or was_aboard):
			_hero.respawn_at_start(_city_spot("pad_respawn"))
			_hero.sync_camera_preference())


# Where a hero or a ship stands in the city of this planet
func _city_spot(key: String) -> Vector3:
	return (VireliaPlaces.CITY if _current_system_planet == "virelia" else CITY)[key]


func _pad_ship_pos() -> Vector3:
	return VireliaPlaces.CITY["pad"] + Vector3(0.0, 0.1, 0.0) if _current_system_planet == "virelia" else PAD_SHIP_POS


func _cycle_pad_ship() -> void:
	var is_moored_cap: bool = (_active_ship != null and bool(_active_ship.get_meta("capital_moored", false)))
	if _active_ship == null or (not is_moored_cap and (not _active_ship.is_landed or _active_ship.global_position.distance_to(_pad_ship_pos()) > 20.0)):
		GameEvents.toast_message.emit("Dock ship at Mos Vespera pad to swap vessels")
		return
	var cycle_ids: Array[String] = []
	for sid in ShipCatalog.ORDER:
		cycle_ids.append(str(sid))
	if HolonetNet != null:
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if str(d.get("category", "")) == "ship":
				cycle_ids.append("custom:" + str(d.get("blueprint_id", "")))
	var cur_idx: int = cycle_ids.find(_selected_ship_id)
	var next_id: String = cycle_ids[(cur_idx + 1) % cycle_ids.size()] if not cycle_ids.is_empty() else "yt1300"
	_deploy_ship_by_id(next_id)


func _deploy_ship_by_id(ship_id: String) -> void:
	_selected_ship_id = ship_id
	if _hero != null:
		_hero.equipped_ship_id = _selected_ship_id
		_hero.commit_hero_progress()
	if HolonetNet != null:
		HolonetNet.active_hero["equipped_ship"] = _selected_ship_id
	_spawn_active_ship(_selected_ship_id)
	var spec: Dictionary = _active_ship.ship_spec
	if bool(spec.get("capital_class", false)):
		_selected_capital_ship_id = ship_id
		if _hero != null and _hero.stats != null:
			_hero.stats.selected_capital_ship = ship_id
			_hero.commit_hero_progress()
		GameEvents.toast_message.emit("Deployed %s (%dm) on East Capital Drydock — walk aboard up the rear Boarding Ramp" % [str(spec.get("name", "Capital Ship")), int(round(float(spec.get("ship_length", 0.0))))])
	else:
		GameEvents.toast_message.emit("Docked ship: %s (%s)" % [str(spec.get("name", "Ship")), str(spec.get("class_label", "Vessel"))])


func _enter_pilot_mode(target_ship: SixDofShip = null) -> void:
	var ship_ref: SixDofShip = target_ship if (target_ship != null and is_instance_valid(target_ship)) else _active_ship
	if ship_ref == null:
		return
	_mission_dir.before_pilot(ship_ref)
	_note_seat(ship_ref)
	_controlled_ship = ship_ref
	_player_mode = "pilot"
	_active_turret_idx = -1
	_set_interact_highlight(null)
	if ship_ref == _hangar_ship:
		_hangar_ship_docked = false
	else:
		ship_ref.set_interior_deck_active(false)
	_hero.visible = false
	_hero.set_physics_process(false)
	_hero.studio_open = true
	_hud.visible = false
	_flight_hud.visible = true
	_flight_hud.bind_ship(ship_ref)
	_flight_hud.set_camera_override(null)
	_flight_hud.set_seat_mode(false)
	_crew.take(ship_ref, -1)
	ship_ref.enter_pilot_seat()


# Remembers where the hero stood when sitting down, to stand up at the same place: inside the ship, or beside one that still stands there
func _note_seat(ship_ref: SixDofShip) -> void:
	_seat_local = Vector3.INF
	_seat_beside = Vector3.INF
	_seat_yaw = _hero._yaw - (0.0 if is_instance_valid(_hero._gravity_ship) else ship_ref.rotation.y)
	var cb: Dictionary = ship_ref.ship_spec.get("cabin_bounds", {})
	var at: Vector3 = ship_ref.to_local(_hero.global_position)
	if not bool(ship_ref.ship_spec.get("walkable", false)) or cb.is_empty():
		if at.length() < 8.0:
			_seat_beside = at
			_seat_ship_at = ship_ref.global_position
	elif AABB(cb["min"], cb["max"] - cb["min"]).grow(0.5).has_point(at):
		_seat_local = at


func _seat_exit_pos(ship_ref: SixDofShip, fallback: Vector3) -> Vector3:
	var at: Vector3 = _seat_local
	if at == Vector3.INF and ship_ref.is_landed and ship_ref.global_position.distance_to(_seat_ship_at) < 0.5:
		at = _seat_beside
	if at == Vector3.INF:
		return fallback
	_hero._yaw = _seat_yaw + (ship_ref.rotation.y if ship_ref.is_landed else 0.0)
	return ship_ref.to_global(at)


func _enter_turret_mode(idx: int) -> void:
	if idx < 0 or idx >= _active_ship.turrets.size():
		return
	_note_seat(_active_ship)
	_player_mode = "turret"
	_active_turret_idx = idx
	_set_interact_highlight(null)
	if _active_ship != null:
		_active_ship.set_interior_deck_active(false)
	_hero.visible = false
	_hero.set_physics_process(false)
	_hero.studio_open = true
	_hud.visible = false
	_flight_hud.visible = true
	_crew.take(_active_ship, idx)
	var ts: ShipTurretStation = _active_ship.turrets[idx]
	ts.set_active(true)
	_flight_hud.set_turret_ref(ts)
	_flight_hud.set_camera_override(ts.get_camera())
	_flight_hud.set_seat_mode(true, ts.seat_label)
	GameSettings.capture_mouse_if_focused()


func _sync_docked_hangar_ships(snap_physics: bool = false) -> void:
	for key in _hangar_dock_xfs.keys():
		var sh := key as SixDofShip
		if sh == null or not is_instance_valid(sh) or sh == _capital_ship:
			_undock(key)
			continue
		var big: SixDofShip = _bay_of(sh)
		if big == null:
			if _guest_bays.has(sh):  # the friend left the game or the ship is lost
				_undock(sh)
				_let_go(sh)
			continue
		if _controlled_ship == sh and _player_mode == "pilot" and not sh.is_landed:
			if not _is_point_in_hangar_bay(sh.global_position, 2.5, big):
				_undock(sh)
			continue
		sh.set_meta("_docked_in_capital", true)
		var rel_xf: Transform3D = _hangar_dock_xfs[sh]
		if not snap_physics and _bays_before.has(big) and sh.visible:  # set down on the ramp: it glides to its place on the deck
			var at: Transform3D = (_bays_before[big] as Transform3D).affine_inverse() * sh.global_transform
			if at.origin.distance_to(rel_xf.origin) < 40.0:
				rel_xf = at.orthonormalized().interpolate_with(rel_xf, 1.0 - exp(-5.0 * get_physics_process_delta_time()))
		sh.global_transform = big.global_transform * rel_xf
		sh.velocity = big.velocity
		sh.is_landed = true
		if snap_physics:
			sh.reset_physics_interpolation()
	_carry_piloted_ship(snap_physics)


# The big ship in whose hangar a small one stands: the own one or a friend's. null when that is gone.
func _bay_of(sh: SixDofShip) -> SixDofShip:
	var big: Variant = _guest_bays.get(sh, _capital_ship)
	if not is_instance_valid(big) or _guest_bays.has(sh) and not _coop.is_here(big):
		return null
	return big


func _undock(sh: Variant) -> void:
	_hangar_dock_xfs.erase(sh)
	_guest_bays.erase(sh)
	if is_instance_valid(sh):
		sh.remove_meta("_docked_in_capital")


# Its big ship is gone: it stays in the air where it is
func _let_go(sh: SixDofShip) -> void:
	sh.trigger_liftoff()
	sh.velocity = Vector3.ZERO
	sh.holds_still = true
	sh.stay_here()


# In the hangar and right behind it the small ship moves along with the big one, so flying in and out feels like standing still
func _carry_piloted_ship(snap: bool) -> void:
	var bays: Array[SixDofShip] = _big_ships()
	if not snap:
		if bays.has(_carrier):
			_carry_vel = _bay_speed(_carrier)
		var sh: SixDofShip = _controlled_ship if _player_mode == "pilot" and is_instance_valid(_controlled_ship) else null
		var big: SixDofShip = null
		if sh != null and not sh.is_destroyed and not sh.damage.falling and not bool(sh.ship_spec.get("capital_class", false)):
			for b in bays:
				if _in_bay_pull(sh, b) and (big == null or b == _carrier):
					big = b
		if sh != null:
			_bay_near(sh, big, bays)
		if big == null:
			sh = null
		if sh != _carried or big != _carrier:
			_change_carrier(sh, big)
		elif sh != null:
			if not sh.is_landed:
				var moved: Transform3D = big.global_transform * _bays_before[big].affine_inverse()
				sh.global_transform = (moved * sh.global_transform).orthonormalized()
				sh.velocity = moved.basis.orthonormalized() * sh.velocity
			elif not _hangar_dock_xfs.has(sh) and (not big.is_landed and big.systems.ramp_open or _is_point_in_hangar_bay(sh.global_position, 0.0, big)):  # in flight also from the ramp
				_dock(sh, big)
		if sh != null:
			CurvedWorldHelper.set_curvature_enabled(sh, not _is_point_in_hangar_bay(sh.global_position, 2.5, big))
	_bays_before.clear()
	for b in bays:
		_bays_before[b] = b.global_transform


# From a small ship in or near the hangar the ramp key opens the door of the big one
func _bay_near(sh: SixDofShip, big: SixDofShip, bays: Array[SixDofShip]) -> void:
	for b in bays if big == null and not sh.ship_spec.has("hangar_bay") else []:
		if b.global_position.distance_to(sh.global_position) < BAY_CALL and (big == null or b.global_position.distance_to(sh.global_position) < big.global_position.distance_to(sh.global_position)):
			big = b
	if sh.systems.bay != big:
		sh.systems.bay = big
		sh.systems.ask_door = _coop.ask_door
		_flight_hud._refresh_hint_label()


func _change_carrier(sh: SixDofShip, big: SixDofShip) -> void:
	if is_instance_valid(_carried):
		if not _carried.is_landed:
			_carried.velocity += _carry_vel
		_carried.ground_look_up = 6.0
	if is_instance_valid(_carrier):
		_ramp_exceptions(_carrier, null)
	_carried = sh
	_carrier = big
	if sh == null:
		return
	_carry_vel = _bay_speed(big)
	if not sh.is_landed:
		sh.velocity -= _carry_vel
	sh.ground_look_up = 1.0
	_ramp_exceptions(big, sh)
	if big.remote_driven:
		_coop.set_solid(big)
	if not big.systems.ramp_open:
		GameEvents.toast_message.emit("The hangar door is shut. Press %s to open it" % InputPromptHelper.key_label(&"ship_ramp", "O"))


# The ramp may still be on its way down
func _ramp_exceptions(big: SixDofShip, but: SixDofShip) -> void:
	for body in big.get_ramp_bodies():
		for s in _get_player_ships():
			if s == but:
				s.add_collision_exception_with(body)
			else:
				s.remove_collision_exception_with(body)


# Every big ship with a hangar that is here, friends' ones too
func _big_ships() -> Array[SixDofShip]:
	var out: Array[SixDofShip] = []
	if is_instance_valid(_capital_ship):
		out.append(_capital_ship)
	if _coop != null:
		out.append_array(_coop.big_ships())
	return out


func _bay_speed(big: SixDofShip) -> Vector3:
	if not _bays_before.has(big):
		return Vector3.ZERO
	var v: Vector3 = (big.global_position - _bays_before[big].origin) / get_physics_process_delta_time()
	return v if v.length() < 800.0 else Vector3.ZERO  # put somewhere else


func _in_bay_pull(sh: SixDofShip, big: SixDofShip) -> bool:
	var hb: Dictionary = big.ship_spec.get("hangar_bay", {})
	if hb.is_empty() or sh == big:
		return false
	var behind: float = big.to_local(sh.global_position).z - (hb["bounds_max"] as Vector3).z
	var reach: float = BAY_PULL + (8.0 if sh == _carried else 0.0)
	return behind < reach and _is_point_in_hangar_bay(sh.global_position - big.global_basis.z * clampf(behind, 0.0, reach), 2.5, big)


# Puts the ship on the hangar deck at the place where it is now
func _dock(sh: SixDofShip, big: SixDofShip) -> void:
	var hb: Dictionary = big.ship_spec["hangar_bay"]
	var at: Vector3 = big.to_local(sh.global_position).clamp(hb["bounds_min"], hb["bounds_max"])
	at.y = (hb["pad_local"] as Vector3).y + sh.bottom_offset + 0.02
	_hangar_dock_xfs[sh] = Transform3D(Basis(Vector3.UP, angle_difference(big.global_rotation.y, sh.global_rotation.y)), at)
	if big.remote_driven:
		_guest_bays[sh] = big
	else:
		_guest_bays.erase(sh)


# The friend's ship this player is in or flies along with right now
func _friends_ship() -> SixDofShip:
	var big: SixDofShip = _carrier
	if _player_mode == "foot":
		big = _crew.host as SixDofShip if _hero.is_sitting else _boarded_ship
	return big if is_instance_valid(big) and big.remote_driven else null


func _exit_seat_to_foot() -> void:
	if _jumping:
		GameEvents.toast_message.emit("Stay in your seat during the jump")
		return
	var ship_ref: SixDofShip = _controlled_ship if (_controlled_ship != null and is_instance_valid(_controlled_ship)) else _active_ship
	var is_cap_exit: bool = (ship_ref != null and bool(ship_ref.ship_spec.get("capital_class", false)))
	var is_non_cap_ship: bool = (ship_ref != null and not is_cap_exit)
	var bay: SixDofShip = null
	for b: SixDofShip in [_capital_ship, _carrier]:
		if is_non_cap_ship and is_instance_valid(b) and _is_point_in_hangar_bay(ship_ref.global_position, 3.2, b):
			bay = b
	var is_hangar_exit: bool = bay != null
	var boarding: bool = _player_mode == "pilot" and _mission_dir.dockable(ship_ref) != null
	if boarding and not _mission_dir.try_dock(ship_ref):
		return
	if _player_mode == "turret":
		if _active_turret_idx >= 0 and _active_turret_idx < _active_ship.turrets.size():
			_active_ship.turrets[_active_turret_idx].set_active(false)
		_active_turret_idx = -1
		var cb_t: Dictionary = _active_ship.ship_spec.get("cabin_bounds", {})
		var tx: Vector3 = _active_ship.global_transform * (cb_t.get("exit_local", Vector3(0.0, 5.15, -33.2)) if is_cap_exit else Vector3(0.0, 0.48, -1.2))
		_hero.global_position = _seat_exit_pos(_active_ship, tx)
		_hero.velocity = Vector3.ZERO
		_hero_aboard_ship = bool(_active_ship.ship_spec.get("walkable", false))
	elif _player_mode == "pilot" and ship_ref != null and not boarding:
		if is_hangar_exit and not ship_ref.is_landed and ship_ref.velocity.length() <= 18.0:
			ship_ref.is_landed = true
			ship_ref.velocity = Vector3.ZERO
			ship_ref.throttle = 0.0
		var res: Dictionary = ship_ref.exit_pilot_seat()
		if not bool(res["ok"]):
			GameEvents.toast_message.emit(str(res["reason"]))
			return
		var exit_p: Vector3 = _seat_exit_pos(ship_ref, res["exit_pos"])
		if is_hangar_exit:
			_dock(ship_ref, bay)
			ship_ref.set_meta("_docked_in_capital", true)
			if ship_ref == _hangar_ship and bay == _capital_ship:
				_hangar_dock_local_xf = _hangar_dock_xfs[ship_ref]
				_hangar_ship_docked = true
			CurvedWorldHelper.set_curvature_enabled(ship_ref, false)
			_hero.set_ship_gravity_frame(bay if not bay.is_landed else null)
			_boarded_ship = bay
			_riding = bay.remote_driven
			_ride_xf = bay.global_transform
			_hero.global_position = exit_p
			_hero.velocity = Vector3.ZERO
			_hero_aboard_ship = true
			GameEvents.toast_message.emit("Docked inside %s Hangar Bay" % str(bay.ship_spec.get("name", "Capital Ship")))
		elif is_cap_exit:
			_hero.set_ship_gravity_frame(ship_ref if not ship_ref.is_landed else null)
			_hero.global_position = exit_p
			_hero.velocity = Vector3.ZERO
			_hero_aboard_ship = true
			GameEvents.toast_message.emit("Command Bridge deck — descend Grand Ramp to Hangar Bay")
		else:
			_undock(ship_ref)
			_hero.set_ship_gravity_frame(null)
			_hero.global_position = _clamp_above_surface(exit_p) if ship_ref.is_landed and not bool(ship_ref.ship_spec.get("walkable", false)) else exit_p
			_hero.velocity = Vector3.ZERO
			_hero_aboard_ship = bool(ship_ref.ship_spec.get("walkable", false))
	_controlled_ship = _active_ship
	if _flight_hud != null and _active_ship != null:
		_flight_hud.bind_ship(_active_ship)
	_player_mode = "foot"
	_crew.leave()
	_hero.visible = true
	_hero.set_physics_process(true)
	_hero.studio_open = false
	_hero.sync_camera_preference()
	_flight_hud.visible = false
	_flight_hud.set_turret_ref(null)
	_flight_hud.set_camera_override(null)
	_hud.visible = true
	if boarding:
		_mission_dir.board_hero()
	GameSettings.capture_mouse_if_focused()


func _clamp_above_surface(pos: Vector3) -> Vector3:
	if not is_inside_tree() or get_world_3d() == null or pos.y > 260.0:
		return pos
	var excl: Array[RID] = []
	if _hero != null and is_instance_valid(_hero):
		excl.append(_hero.get_rid())
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 18.0, 0.0), pos + Vector3(0.0, -14.0, 0.0), 1 << 0, excl)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var hy: float = (hit["position"] as Vector3).y
		if pos.y < hy + 0.25:
			pos.y = hy + 0.25
	return pos


# The player's ships that are flying in space right now
func _ships_in_space() -> Array[SixDofShip]:
	return _get_player_ships().filter(func(s: SixDofShip) -> bool: return s.visible and not s.is_landed and s.global_position.y > ATMO_SWAP_DOWN_Y)


# Everything that flies around in space
func _space_things() -> Array:
	var out: Array = Array(_ships_in_space(), TYPE_NIL, "", null)  # untyped, fighters go in too
	out.append_array(_orbit_ties.filter(is_instance_valid))
	out.append_array(_hijack.ties)
	out.append_array(_coop.big_ships())
	return out


func _space_shifted(shift: Vector3) -> void:
	for s in _ships_in_space():
		s._ap_hold_pos -= shift
	_sync_docked_hangar_ships(true)
	if _space_encounters != null:
		_space_encounters.apply_origin_shift(shift)


# Far from the current planet. Flying down leads nowhere here, so the floor below keeps the ship out of the atmosphere heights.
func _in_deep_space(pos: Vector3) -> bool:
	return _in_orbit_view and _unified_space != null and _unified_space.get_body_distance(_current_system_planet, pos) > PLANET_ARRIVAL_DIST


# To a planet or station by id, or to a free point {name, pos in the sector}
func _on_hyperspace_jump(planet_id: String, point: Dictionary = {}) -> void:
	if _jumping:
		return
	if _mission_dir != null and _mission_dir._flying_prize:
		GameEvents.toast_message.emit("The hacked cruiser's hyperdrive is locked")
		return
	if planet_id == "death_star" and not UnifiedSpaceSector.station_here:
		return
	_jumping = true
	if _flight_hud != null:
		_flight_hud.play_hyperspace_effect(2.2)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		var target_id: String = planet_id if UnifiedSpaceSector.SECTOR_BODIES.has(planet_id) else "kessara"
		var is_landable: bool = point.is_empty() and UnifiedSpaceSector.LANDABLE_PLANETS.has(target_id)
		var spec: Dictionary = UnifiedSpaceSector.SECTOR_BODIES[target_id]
		_move_sector_to(target_id, point)
		var jumper: SixDofShip = _controlled_ship if _player_mode == "pilot" and is_instance_valid(_controlled_ship) else _active_ship
		if jumper != null:
			var move: Vector3 = Vector3(0.0, ORBIT_CENTER_Y, 0.0) - jumper.global_position
			for s in _ships_in_space():  # a big ship waiting nearby comes along
				if s != jumper:
					s.global_position += move
					s._ap_hold_pos += move
					s.reset_physics_interpolation()
			jumper.is_landed = false
			jumper.global_position = Vector3(0.0, ORBIT_CENTER_Y, 0.0)
			jumper.velocity = -jumper.global_basis.z * 48.0
			jumper.reset_physics_interpolation()
		_sync_docked_hangar_ships(true)
		if _flight_hud != null:
			_flight_hud.set_planet_label(str(point.get("name", spec["name"])), target_id)
		if _heat_sys != null:
			_heat_sys.clear_heat("hyperspace jump")
		if not point.is_empty():
			GameEvents.toast_message.emit("Out of hyperspace: %s" % str(point["name"]))
		elif is_landable:
			GameEvents.toast_message.emit("Arrived in %s — descend to land or fight in orbit" % str(spec["name"]))
		else:
			GameEvents.toast_message.emit("Arrived at %s" % str(spec["name"])))
	get_tree().create_timer(2.25).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_jumping = false)


# Makes a planet, station or free point the middle of the sector and shows the matching planet surface
func _move_sector_to(target_id: String, point: Dictionary = {}, keep_encounters: bool = false) -> void:
	var is_landable: bool = point.is_empty() and UnifiedSpaceSector.LANDABLE_PLANETS.has(target_id)
	if is_landable:
		_current_system_planet = target_id
		_switch_active_planet_surface(_current_system_planet)
	if _unified_space != null:
		if point.is_empty():
			_unified_space.recenter_to_body(target_id)
		else:
			_unified_space.recenter_to_point(point["pos"])
		# The patrols belong to wherever one arrives: a long flight before has moved them along
		for tie in _orbit_ties:
			if is_instance_valid(tie) and tie.has_meta("patrols"):
				tie.global_position += tie.get_meta("patrols") - tie.patrol_center
				tie.patrol_center = tie.get_meta("patrols")
				tie.reset_physics_interpolation()
		var bholder := _unified_space._body_nodes.get(target_id if is_landable else "kessara", null) as Node3D
		if bholder != null:
			_orbital_planet_sphere = bholder.get_node_or_null("OrbitalPlanetSphere") as MeshInstance3D
			if _orbital_planet_sphere == null:
				_orbital_planet_sphere = bholder.get_node_or_null("PlanetSphere") as MeshInstance3D
			_orbital_planet_atmo = bholder.get_node_or_null("OrbitalPlanetAtmoRim") as MeshInstance3D
			if _orbital_planet_atmo == null:
				_orbital_planet_atmo = bholder.get_node_or_null("PlanetAtmo") as MeshInstance3D
	if _space_encounters != null and not keep_encounters:
		_space_encounters.clear_all()
	var t: Dictionary = PLANET_THEMES[_current_system_planet]
	if _moon_primary != null:
		var moon_col: Color = Color(0.70, 0.66, 0.61)
		var maria_col: Color = Color(0.36, 0.34, 0.33)
		if _current_system_planet == "ignis":
			moon_col = Color(0.54, 0.56, 0.62)
			maria_col = Color(0.24, 0.24, 0.29)
		elif _current_system_planet == "virelia":
			moon_col = Color(0.74, 0.72, 0.66)
			maria_col = Color(0.34, 0.40, 0.38)
		if _moon_primary.mesh.material is ShaderMaterial:
			var msm := _moon_primary.mesh.material as ShaderMaterial
			msm.set_shader_parameter("base_color", moon_col)
			msm.set_shader_parameter("maria_color", maria_col)
		elif _moon_primary.mesh.material is StandardMaterial3D:
			(_moon_primary.mesh.material as StandardMaterial3D).albedo_color = moon_col
	if _moon_primary_halo != null:
		var acol: Color = t["atmo"]
		if _moon_primary_halo.mesh.material is ShaderMaterial:
			(_moon_primary_halo.mesh.material as ShaderMaterial).set_shader_parameter("atmo_color", acol)
		elif _moon_primary_halo.mesh.material is StandardMaterial3D:
			(_moon_primary_halo.mesh.material as StandardMaterial3D).albedo_color = Color(acol.r, acol.g, acol.b, 0.22)
	_rebuild_planet_corridor_beacons()


# Developer mode: right-click on the surface map. Moves the hero, speeder or ship the player is in.
func _on_dev_teleport(planet_id: String, xz: Vector2) -> void:
	if GameSettings == null or not GameSettings.dev_mode or _hero == null or _hero.is_downed or _jumping:
		return
	_close_surface_map()
	if planet_id != _current_system_planet:
		_move_sector_to(planet_id)
	var body: Node3D = _hero
	if _player_mode in ["pilot", "turret"]:
		body = _controlled_ship if is_instance_valid(_controlled_ship) else _active_ship
	elif _player_mode == "vehicle":
		body = _active_speeder
	else:
		_hero.set_ship_gravity_frame(null)
		_hero_aboard_ship = false
		_boarded_ship = null
	body.global_position = Vector3(xz.x, 200.0, xz.y)
	body.set("velocity", Vector3.ZERO)
	_update_toroidal_world_wrap(body.global_position)
	# The ground around the new place only exists for physics after the next steps
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(body):
		return
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 250.0, xz.y), Vector3(xz.x, -80.0, xz.y), 1 << 0, [body.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var ground: float = (hit["position"] as Vector3).y if not hit.is_empty() else 0.0
	if body is SixDofShip:
		(body as SixDofShip).trigger_liftoff()
		ground += 60.0
	body.global_position = Vector3(xz.x, ground + 0.6, xz.y)
	body.set("velocity", Vector3.ZERO)
	body.reset_physics_interpolation()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause_for_focus_loss()


# Switching to another window opens the Escape menu, but not above a screen that is already open,
# and never in co-op, where the others play on.
func _pause_for_focus_loss() -> void:
	if not _world_built or _boot_layer != null or not HolonetNet.is_offline_solo or get_tree().paused:
		return
	if _intro_cutscene != null and _intro_cutscene.is_playing():  # there is no menu above a scene, so pause right after it
		var after := func(_skipped: bool) -> void:
			if not get_window().has_focus():
				_pause_for_focus_loss()
		_intro_cutscene.cutscene_finished.connect(after, CONNECT_ONE_SHOT)
		return
	if _mouse_free and not _hud.is_wheel_open():
		return
	if _flight_hud != null and _flight_hud.visible:
		_flight_hud._set_paused(true)
	elif _hud != null and _hud.visible:
		_hud.pause_for_focus_loss()


func _wrap_entity_if_needed(node: Node3D) -> bool:
	if node == null or node.global_position.y >= 260.0:
		return false
	var h: float = KessaraTerrainBuilder.WRAP_HALF
	var pos: Vector3 = node.global_position
	var wrapped: bool = false
	if pos.x > h:
		pos.x -= KessaraTerrainBuilder.WORLD_SIZE
		wrapped = true
	elif pos.x < -h:
		pos.x += KessaraTerrainBuilder.WORLD_SIZE
		wrapped = true
	if pos.z > h:
		pos.z -= KessaraTerrainBuilder.WORLD_SIZE
		wrapped = true
	elif pos.z < -h:
		pos.z += KessaraTerrainBuilder.WORLD_SIZE
		wrapped = true
	if wrapped:
		node.global_position = pos
		node.reset_physics_interpolation()
	return wrapped


# The copy of a surface point that lies nearest the player, where the wrapped land really is.
func _on_observer_side(p: Vector3) -> Vector3:
	if absf(_last_wrap_obs_xz.x) > 1e6:
		return p
	var ws: float = KessaraTerrainBuilder.WORLD_SIZE
	return Vector3(p.x + roundf((_last_wrap_obs_xz.x - p.x) / ws) * ws, p.y, p.z + roundf((_last_wrap_obs_xz.y - p.z) / ws) * ws)


func _update_toroidal_world_wrap(obs_pos: Vector3) -> void:
	_last_wrap_obs_xz = Vector2(obs_pos.x, obs_pos.z)
	if obs_pos.y >= 260.0:
		return
	var active_entries: Array[Dictionary] = _wrap_entries
	if _current_system_planet == "ignis":
		active_entries = _ignis_wrap_entries
	elif _current_system_planet == "virelia":
		active_entries = _virelia_wrap_entries
	var ws: float = KessaraTerrainBuilder.WORLD_SIZE
	for entry in active_entries:
		if not is_instance_valid(entry["node"]):
			continue
		var n: Node3D = entry["node"]
		var base_xz: Vector2 = entry["base_xz"]
		var ox: float = round((obs_pos.x - base_xz.x) / ws) * ws
		var oz: float = round((obs_pos.z - base_xz.y) / ws) * ws
		var target_pos := Vector3(base_xz.x + ox, 0.0, base_xz.y + oz)
		if n.position.distance_squared_to(target_pos) > 0.01:
			n.position = target_pos
			n.reset_physics_interpolation()
	# Keep unmanned landed ship, moored capital ship & speeder glued to Mos Vespera pad across toroidal wraps!
	if _active_ship != null and not _active_ship.pilot_active and (_active_ship.is_landed or bool(_active_ship.get_meta("capital_moored", false))):
		var sp_x: float = _active_ship.global_position.x + round((obs_pos.x - _active_ship.global_position.x) / ws) * ws
		var sp_z: float = _active_ship.global_position.z + round((obs_pos.z - _active_ship.global_position.z) / ws) * ws
		if absf(sp_x - _active_ship.global_position.x) > 1.0 or absf(sp_z - _active_ship.global_position.z) > 1.0:
			_active_ship.global_position = Vector3(sp_x, _active_ship.global_position.y, sp_z)
			_active_ship.stay_here()
			_active_ship.reset_physics_interpolation()
			_sync_docked_hangar_ships(true)
	if _active_speeder != null and not _active_speeder.pilot_active:
		var vx: float = _active_speeder.global_position.x + round((obs_pos.x - _active_speeder.global_position.x) / ws) * ws
		var vz: float = _active_speeder.global_position.z + round((obs_pos.z - _active_speeder.global_position.z) / ws) * ws
		if absf(vx - _active_speeder.global_position.x) > 1.0 or absf(vz - _active_speeder.global_position.z) > 1.0:
			_active_speeder.global_position = Vector3(vx, _active_speeder.global_position.y, vz)
			_active_speeder.reset_physics_interpolation()


func _physics_process(_delta: float) -> void:
	if _hero == null or _active_ship == null:
		return
	# Seamless round-planet wrap-around at ±720m (disabled in high orbit so you can fly to other planets!)
	var fly_ship_p: SixDofShip = _controlled_ship if (_controlled_ship != null and is_instance_valid(_controlled_ship)) else _active_ship
	if _player_mode == "foot":
		_wrap_entity_if_needed(_hero)
	elif _player_mode == "vehicle" and _active_speeder != null:
		_wrap_entity_if_needed(_active_speeder)
	# A ship that is carried stays beside the one that carries it
	if fly_ship_p != _carried and _wrap_entity_if_needed(fly_ship_p) and _hero_aboard_ship and fly_ship_p == _active_ship:
		_wrap_entity_if_needed(_hero)
	_sync_docked_hangar_ships(false)
	var walking_aboard: bool = _player_mode == "foot" and _hero_aboard_ship and _boarded_ship == fly_ship_p and not fly_ship_p.is_landed
	var friend: SixDofShip = _ride_along() if _player_mode == "foot" else null
	if friend != null:
		walking_aboard = true
	if _in_orbit_view and (_player_mode in ["pilot", "turret"] or walking_aboard) and _unified_space != null and not _jumping:
		var dyn_space: Array = _space_things()
		if walking_aboard:
			dyn_space.append(_hero)
		var too_low: bool = friend == null and fly_ship_p.global_position.y < DEEP_SPACE_FLOOR_Y and _in_deep_space(fly_ship_p.global_position)
		var shift_s: Vector3 = _unified_space.check_and_recenter(friend if friend != null else fly_ship_p, dyn_space, too_low)
		if shift_s != Vector3.ZERO:
			_space_shifted(shift_s)
			if friend != null:
				_ride_xf = friend.global_transform
	var obs_phys: Vector3 = fly_ship_p.global_position if _player_mode == "pilot" or _player_mode == "turret" else (_active_speeder.global_position if _player_mode == "vehicle" and _active_speeder != null else _hero.global_position)
	if Vector2(obs_phys.x, obs_phys.z).distance_squared_to(_last_wrap_obs_xz) >= 64.0:
		_update_toroidal_world_wrap(obs_phys)
	if _player_mode != "foot":
		return
	if friend != null:
		_walls_keep_up(friend)
		return
	var aboard_any: SixDofShip = null
	for psh in _get_player_ships():
		if not bool(psh.ship_spec.get("walkable", false)):
			continue
		var cb_s: Dictionary = psh.ship_spec.get("cabin_bounds", {})
		var bmin_s: Vector3 = cb_s.get("min", Vector3(-3.45, 0.24, -5.1))
		var bmax_s: Vector3 = cb_s.get("max", Vector3(3.45, 2.2, 5.1))
		var loc_s: Vector3 = psh.to_local(_hero.global_position)
		if loc_s.x > bmin_s.x - 0.65 and loc_s.x < bmax_s.x + 0.65 and loc_s.y > bmin_s.y - 0.6 and loc_s.y < bmax_s.y + 1.2 and loc_s.z > bmin_s.z - 0.8 and loc_s.z < bmax_s.z + 0.7:
			aboard_any = psh
			break
	if aboard_any != null:
		_boarded_ship = aboard_any
		_active_ship = aboard_any
		_hero_aboard_ship = true
		if not aboard_any.is_landed:
			_hero.set_ship_gravity_frame(aboard_any)
			if aboard_any.last_frame_delta.length_squared() > 0.000001:
				_hero.global_position += aboard_any.last_frame_delta
			_walls_keep_up(aboard_any)
		else:
			_hero.set_ship_gravity_frame(null)
	elif _hero_aboard_ship and _boarded_ship != null and is_instance_valid(_boarded_ship) and not _boarded_ship.is_landed:
		_hero.set_ship_gravity_frame(_boarded_ship)
		if _boarded_ship.last_frame_delta.length_squared() > 0.000001:
			_hero.global_position += _boarded_ship.last_frame_delta
		_keep_on_board()
		if _boarded_ship != null:
			_walls_keep_up(_boarded_ship)
	else:
		_hero.set_ship_gravity_frame(null)
		_hero_aboard_ship = false
		_boarded_ship = null


# Whoever walks in a flying ship meets its walls, and the ships in its hangar, where they are now. Otherwise they are one tick
# behind, and push whoever stands beside them when the ship turns.
func _walls_keep_up(ship: SixDofShip) -> void:
	for sh: Variant in [ship] + _hangar_dock_xfs.keys():
		if is_instance_valid(sh) and (sh == ship or _bay_of(sh) == ship):
			for b in (sh as SixDofShip)._solid_hull_bodies:
				if is_instance_valid(b):
					b.force_update_transform()


# Walks in the hull of the ship that flies, or out of its ramp
func _keep_on_board() -> void:
	var cb_k: Dictionary = _boarded_ship.ship_spec.get("cabin_bounds", {})
	var bmin_k: Vector3 = cb_k.get("min", Vector3(-3.45, 0.24, -5.1))
	var bmax_k: Vector3 = cb_k.get("max", Vector3(3.45, 2.2, 5.1))
	var loc_k: Vector3 = _boarded_ship.to_local(_hero.global_position)
	var clamped := Vector3(clampf(loc_k.x, bmin_k.x, bmax_k.x), clampf(loc_k.y, bmin_k.y, bmax_k.y), clampf(loc_k.z, bmin_k.z, bmax_k.z))
	if loc_k.z > bmax_k.z + 0.6 and _boarded_ship.systems.has_ramp() and _boarded_ship.systems.ramp_open and _hero.global_position.y < ORBIT_ALT_START:
		_step_off_ramp()
	elif clamped != loc_k:
		_hero.global_position = _boarded_ship.global_transform * clamped
		var ship_up: Vector3 = _boarded_ship.global_basis.y.normalized()
		var rel_v: float = _hero.velocity.dot(ship_up)
		if rel_v < 0.0 and loc_k.y <= bmin_k.y + 0.05:
			_hero.velocity -= ship_up * rel_v


# On foot in a friend's flying ship: goes along with it. Returns that ship, or null. On the ground it is a building like any other.
func _ride_along() -> SixDofShip:
	if _coop == null:
		return null
	if _riding and not _coop.is_here(_boarded_ship):
		_riding = false
		_boarded_ship = null
		_lost_ride()
		return null
	var ship: SixDofShip = _friends_ship()
	if ship == null and (not is_instance_valid(_boarded_ship) or _boarded_ship.is_landed):
		for big: SixDofShip in _coop.walkable_ships():
			var cb: Dictionary = big.ship_spec["cabin_bounds"]
			if AABB(cb["min"], cb["max"] - cb["min"]).grow(0.7).has_point(big.to_local(_hero.global_position)):
				ship = big
	if ship == null or ship.is_landed:
		_riding = false
		return null
	if _riding and _boarded_ship == ship:
		_hero.global_position = ship.global_transform * (_ride_xf.affine_inverse() * _hero.global_position)
	_ride_xf = ship.global_transform
	_riding = true
	_boarded_ship = ship
	_hero_aboard_ship = true
	_coop.set_solid(ship)
	_hero.set_ship_gravity_frame(ship)
	_keep_on_board()
	_riding = _boarded_ship == ship
	return ship if _riding else null


# The friend left with their ship: back into the own one that stood in its hangar, or home
func _lost_ride() -> void:
	GameEvents.toast_message.emit("Your friend's ship is gone")
	for sh in _get_player_ships():
		if sh.visible and not sh.is_landed and sh.global_position.distance_to(_hero.global_position) < 80.0:
			_enter_pilot_mode(sh)
			return
	_hero.respawn_at_start(_city_spot("hero_spawn") + Vector3(0.0, 0.1, 0.0))
	_hero_aboard_ship = false
	_hero.sync_camera_preference()


# Out of the open ramp in flight, not in space where a field holds the air in. The ship waits where it is.
func _step_off_ramp() -> void:
	var left: SixDofShip = _boarded_ship
	if not left.remote_driven:
		left.velocity = Vector3.ZERO
		left.cruise_active = false
		left.cruise_velocity = Vector3.ZERO
		left.holds_still = true
		left.stay_here()
	_hero.set_ship_gravity_frame(null)
	_hero_aboard_ship = false
	_boarded_ship = null
	GameEvents.toast_message.emit("You left the ship" + ("" if left.remote_driven else ", it waits here"))


# Flying from planet to planet: near the next one (or back at the old one) you slip into its orbit
func _slip_into_orbit(pos: Vector3) -> void:
	var near_id: String = _unified_space.get_nearest_body_id(pos)
	if not UnifiedSpaceSector.LANDABLE_PLANETS.has(near_id) or near_id == _current_system_planet and _unified_space.body_drift(near_id) <= 50.0 \
			or _unified_space.get_body_distance(near_id, pos) >= PLANET_ARRIVAL_DIST or _mission_dir._flying_prize:
		return
	prepare_planet(near_id)
	if _preparing:
		return
	var planet: String = str(UnifiedSpaceSector.SECTOR_BODIES[near_id]["name"])
	GameEvents.toast_message.emit("Entering %s orbit..." % planet)
	_flight_hud.set_planet_label(planet, near_id)
	if _friends_ship() != null:
		_move_sector_to(near_id)  # the friend's ship is put where it belongs in the next tick, with this player
		return
	# No jump: everything around moves along, only the planet has to come below the ship
	var fly_ship: SixDofShip = _controlled_ship if is_instance_valid(_controlled_ship) else _active_ship
	var from: Vector3 = fly_ship.global_position
	var seen: Vector3 = _unified_space.ball_pos(near_id) - from
	var to: Vector3 = from - _unified_space.get_body_local_pos(near_id)
	var things: Array = _space_things()
	_move_sector_to(near_id, {}, true)
	to = Vector3(to.x, 0.0, to.z).limit_length(2500.0) + Vector3.UP * to.y + _unified_space.get_body_local_pos(near_id)
	to.y = maxf(to.y, DEEP_SPACE_FLOOR_Y + 50.0)
	_unified_space.shift_nodes(things, from - to)
	_space_shifted(from - to)
	_unified_space.glide_from(near_id, to + seen, to)


func _process(delta: float) -> void:
	if get_window().has_focus():
		_mouse_free = not GameSettings.mouse_captured()
	if _hero == null or _active_ship == null:
		return
	if _heat_sys != null and _heat_sys.heat_pips > 0:
		_heat_sys.tick(delta)

	# Seamless atmosphere <-> space sky & fog blending with hysteresis so players never flicker between orbit & surface!
	var fly_ship: SixDofShip = _controlled_ship if (_controlled_ship != null and is_instance_valid(_controlled_ship)) else _active_ship
	var obs_pos: Vector3 = _active_speeder.global_position if (_player_mode == "vehicle" and _active_speeder != null and is_instance_valid(_active_speeder)) else (fly_ship.global_position if _player_mode != "foot" else _hero.global_position)
	var alt: float = maxf(0.0, obs_pos.y)
	if not _in_orbit_view and alt >= ATMO_SWAP_UP_Y:
		_in_orbit_view = true
		if _player_mode in ["pilot", "turret"] and _friends_ship() == null:
			# The ground repeats, the planet in space does not: come out above it, however far you flew at height
			var h: float = KessaraTerrainBuilder.WRAP_HALF
			fly_ship.global_position.x = wrapf(fly_ship.global_position.x, -h, h)
			fly_ship.global_position.z = wrapf(fly_ship.global_position.z, -h, h)
			fly_ship.reset_physics_interpolation()
			obs_pos = fly_ship.global_position
	elif _in_orbit_view and alt <= ATMO_SWAP_DOWN_Y:
		_in_orbit_view = false
		if _unified_space != null and _unified_space.body_drift(_current_system_planet) > 50.0:
			_unified_space.recenter_to_body(_current_system_planet)  # or friends would see this player somewhere else on the next flight
	var space_blend: float = smoothstep(ORBIT_ALT_START, ORBIT_ALT_FULL, alt)
	var cloud: float = cloud_cover(alt)
	var show_orbit_sphere: bool = _in_orbit_view
	PlanetSurfaceBuilder.step()
	_sync_active_music()
	_sync_waypoint_visuals()
	_update_mission_beacon()
	if _bounty_hunt != null:
		_bounty_hunt.tick(delta, obs_pos, _in_orbit_view)
	if _wp_active and _wp_planet == _current_system_planet and not _in_orbit_view:
		if Vector2(obs_pos.x, obs_pos.z).distance_to(Vector2(_wp_world_pos.x, _wp_world_pos.z)) <= 14.0:
			if _surface_map != null:
				_surface_map.clear_waypoint()
			else:
				_on_surface_waypoint_changed(false, "", Vector2.ZERO)
	if _surface_map != null and _surface_map.visible:
		var m_yaw: float = _active_ship.rotation.y if _player_mode in ["pilot", "turret"] else (_active_speeder.rotation.y if _player_mode == "vehicle" and _active_speeder != null else _hero.rotation.y)
		_surface_map.set_markers(
			obs_pos, m_yaw,
			_active_ship.global_position if _active_ship != null else Vector3.ZERO, _active_ship != null and _active_ship.visible,
			_active_speeder.global_position if _active_speeder != null else Vector3.ZERO, _active_speeder != null and _active_speeder.visible and not _active_speeder.is_destroyed,
			_current_system_planet,
			_gather_teammate_map_markers()
		)
		_surface_map.set_mission_markers(_gather_mission_map_markers())
	var active_pano: ShaderMaterial = _pano_sky_mat if _current_system_planet == "kessara" else (_ignis_sky_mat if _current_system_planet == "ignis" else _virelia_sky_mat)
	var use_pano: bool = (active_pano != null and space_blend < 0.75)
	if KessaraPlaces.USE_NEW:
		var want_light: String = _current_system_planet if not _in_orbit_view else ""
		if want_light != _light_planet:
			_set_planet_light(want_light)
			_last_space_blend = -1.0
	var storm: float = 0.0
	var storm_col := Color(0.34, 0.27, 0.24)
	if _current_system_planet == "ignis" and _ignis_weather != null:
		storm = _ignis_weather.storm
	elif _current_system_planet == "virelia" and _virelia_weather != null:
		storm = _virelia_weather.hush
		storm_col = Color(0.36, 0.60, 0.56)
	elif _canyon_gas != null:
		storm = _canyon_gas.thick
		storm_col = CanyonGas.FOG
	var dive: float = VireliaLook.under_water(get_viewport().get_camera_3d()) if _current_system_planet == "virelia" else 0.0
	var sky_alt: float = clampf(alt, 340.0, ORBIT_ALT_FULL)
	if absf(sky_alt - _last_sky_alt) > 2.0 or dive != _last_dive or absf(space_blend - _last_space_blend) > 0.005 or absf(storm - _last_storm) > 0.01 or _last_sky_planet != _current_system_planet:
		_last_space_blend = space_blend
		_last_storm = storm
		_last_dive = dive
		_last_sky_alt = sky_alt
		if not _in_orbit_view:
			_apply_camera_far_clip(false)
		_last_sky_planet = _current_system_planet
		if _sky_res != null:
			if use_pano:
				if _sky_res.sky_material != active_pano:
					_sky_res.sky_material = active_pano
				active_pano.set_shader_parameter("energy_multiplier", lerpf(KessaraLook.SKY_ENERGY if KessaraPlaces.USE_NEW and _current_system_planet == "kessara" else (VireliaLook.SKY_ENERGY if _current_system_planet == "virelia" else 1.12), 0.14, smoothstep(0.0, 0.75, space_blend)))
				active_pano.set_shader_parameter("space_fade", smoothstep(0.15, 0.78, space_blend))
			else:
				if _sky_res.sky_material != _sky_mat:
					_sky_res.sky_material = _sky_mat
		var kessara_new: bool = KessaraPlaces.USE_NEW and _current_system_planet == "kessara"
		var p_top: Color = _sky_top_day
		var p_hor: Color = _sky_hor_day
		var p_gnd: Color = _sky_gnd_day
		var p_fog_col: Color = Color(0.84, 0.54, 0.44)  # Kessara warm desert haze
		var p_fog_begin: float = 140.0
		var p_fog_end: float = 640.0
		var p_fog_curve: float = 1.35
		var p_fog_aerial: float = 0.38
		if kessara_new:
			p_fog_col = KessaraLook.FOG_COLOR
			p_fog_begin = KessaraLook.FOG_BEGIN
			p_fog_end = KessaraLook.FOG_END
			p_fog_curve = KessaraLook.FOG_CURVE
			p_fog_aerial = 0.0
		if _current_system_planet == "ignis":
			p_top = Color(0.18, 0.07, 0.06)
			p_hor = Color(0.86, 0.26, 0.08)
			p_gnd = Color(0.32, 0.10, 0.06)
			p_fog_col = IgnisLook.FOG_COLOR
			p_fog_begin = IgnisLook.FOG_BEGIN
			p_fog_end = IgnisLook.FOG_END
			p_fog_curve = IgnisLook.FOG_CURVE
			p_fog_aerial = 0.0
		elif _current_system_planet == "virelia":
			p_top = Color(0.10, 0.22, 0.26)
			p_hor = Color(0.28, 0.56, 0.50)
			p_gnd = Color(0.14, 0.24, 0.20)
			p_fog_col = VireliaLook.FOG_COLOR
			p_fog_begin = VireliaLook.FOG_BEGIN
			p_fog_end = VireliaLook.FOG_END
			p_fog_curve = VireliaLook.FOG_CURVE
			p_fog_aerial = 0.0
		if storm > 0.0:
			p_fog_col = p_fog_col.lerp(storm_col, storm)
			p_fog_begin = lerpf(p_fog_begin, 2.0, storm)
			p_fog_end = lerpf(p_fog_end, 58.0, storm)
			p_fog_curve = lerpf(p_fog_curve, 0.7, storm)
		if dive > 0.0:
			p_fog_col = Color(0.05, 0.33, 0.35)
			p_fog_begin = 0.0
			p_fog_end = 46.0
			p_fog_curve = 0.8
		_sky_mat.sky_top_color = p_top.lerp(_sky_space, space_blend)
		_sky_mat.sky_horizon_color = p_hor.lerp(_sky_space, space_blend)
		_sky_mat.ground_horizon_color = p_gnd.lerp(_sky_space, space_blend)
		_sky_mat.ground_bottom_color = p_gnd.darkened(0.55).lerp(_sky_space, space_blend)
		_world_env.background_mode = Environment.BG_COLOR if space_blend >= 0.98 and cloud <= 0.0 else Environment.BG_SKY
		_world_env.background_color = _sky_space
		_world_env.fog_enabled = space_blend < 0.98 or cloud > 0.0
		_world_env.fog_mode = Environment.FOG_MODE_DEPTH
		_world_env.fog_sky_affect = maxf(maxf(storm, dive), cloud)
		_world_env.fog_depth_begin = lerpf(p_fog_begin + _view_gain(), 14.0, cloud)
		_world_env.fog_depth_end = lerpf(p_fog_end + _view_gain(), 110.0, cloud)
		_world_env.fog_depth_curve = lerpf(p_fog_curve, 0.6, cloud)
		_world_env.fog_aerial_perspective = p_fog_aerial * (1.0 - space_blend)
		_world_env.fog_density = lerpf(1.0 - space_blend, 1.0, cloud)
		_world_env.fog_light_color = p_fog_col.lerp(_sky_space, space_blend * (1.0 - cloud))
	var tie_active_int: int = 1 if _in_orbit_view else 0
	if tie_active_int != _last_ties_active:
		_last_ties_active = tie_active_int
		for tie in _orbit_ties:
			if is_instance_valid(tie):
				if tie.has_method("set_orbit_active"):
					tie.call("set_orbit_active", _in_orbit_view)
				else:
					tie.set_physics_process(_in_orbit_view)
					tie.set_process(_in_orbit_view)
					tie.visible = _in_orbit_view
	if tie_active_int != _last_orbit_view_applied:
		_last_orbit_view_applied = tie_active_int
		_apply_orbit_view_state(_in_orbit_view)
	_stars_mesh.visible = space_blend > 0.5 and cloud < 0.5
	_stars_mesh.global_position = obs_pos

	# Unified persistent Wild Space Sector (all 3 planets + Death Star + Rare Space Encounters)
	if _unified_space != null:
		_unified_space.visible = show_orbit_sphere
		if show_orbit_sphere:
			var sun_dir: Vector3 = _sun_light.global_basis.z if _sun_light != null else Vector3(0.55, 0.36, 0.75)
			_unified_space.update_visuals(delta, obs_pos, sun_dir)
			_unified_space._stars_mesh.visible = cloud < 0.5
			if not _in_deep_space(obs_pos):
				_unified_space.slide_under(_current_system_planet, obs_pos)
	if _orbital_planet_sphere != null:
		_orbital_planet_sphere.visible = show_orbit_sphere
	if _orbital_planet_atmo != null:
		_orbital_planet_atmo.visible = show_orbit_sphere
	if _space_encounters != null:
		_space_encounters.visible = show_orbit_sphere
		if show_orbit_sphere and _player_mode != "foot" and alt >= 1040.0 and not _jumping:
			_space_encounters.tick_sublight(delta, fly_ship, true)
	if _flight_hud != null and _flight_hud.visible:
		_flight_hud.set_atmo_veil_color((PLANET_THEMES[_current_system_planet] as Dictionary)["atmo"])
	# Keep rich orbital props (3 mini-moons, asteroid belt, nebula wisps, buoys, beacons) visible only in high orbit!
	var deep_space: bool = _in_deep_space(obs_pos)
	for mn in _orbital_moons:
		if is_instance_valid(mn):
			mn.visible = show_orbit_sphere and not deep_space
	if _orbital_belt_mm != null:
		_orbital_belt_mm.visible = show_orbit_sphere and not deep_space
		if show_orbit_sphere:
			_orbital_belt_mm.rotate_y(delta * 0.012)
	for neb in _orbital_nebula_nodes:
		if is_instance_valid(neb):
			neb.visible = show_orbit_sphere
	for buoy in _orbital_buoy_nodes:
		if is_instance_valid(buoy):
			buoy.visible = show_orbit_sphere
			if show_orbit_sphere:
				buoy.rotate_y(delta * 0.35)
	if _beacon_root != null:
		_beacon_root.visible = show_orbit_sphere

	# Seamless Interplanetary Deep-Space Flight Corridor & Unified Space Waypoints
	if _flight_hud != null:
		if _player_mode != "foot" and alt >= 1040.0 and not _jumping and _unified_space != null:
			var ship_pos: Vector3 = fly_ship.global_position
			var wps: Array[Dictionary] = _unified_space.get_waypoint_list(ship_pos, 2800.0)
			if _space_encounters != null:
				for ewp in _space_encounters.get_active_waypoints(ship_pos):
					wps.append(ewp)
			wps.append_array(_mission_dir.space_waypoints(ship_pos))
			_mission_dir.mark_planet(wps, ship_pos)
			wps.append_array(_hyperdrive.waypoints(ship_pos))
			_flight_hud.set_orbital_waypoints(wps)
			_slip_into_orbit(ship_pos)
		else:
			_flight_hud.set_orbital_waypoints([])
	if _player_mode == "foot" and _in_orbit_view and _friends_ship() != null:
		_slip_into_orbit(_hero.global_position)
	var active_surf: Node3D = _ignis_group if _current_system_planet == "ignis" else (_virelia_group if _current_system_planet == "virelia" else _surface_group)
	if active_surf != null:
		active_surf.visible = not show_orbit_sphere

	var pname: String = str(PLANET_THEMES[_current_system_planet]["name"])
	var phase_lbl: String = "%s · Orbit" % pname
	if space_blend < 0.25:
		phase_lbl = ("%s · Landed" if fly_ship.is_landed else "%s · Low Flight") % pname
	elif space_blend < 0.85:
		phase_lbl = "%s · Upper Atmosphere" % pname
	elif deep_space:
		var near_station: bool = UnifiedSpaceSector.station_here and _unified_space.get_body_distance("death_star", obs_pos) < PLANET_ARRIVAL_DIST
		phase_lbl = "DS-1 Battle Station" if near_station else "Deep Space"
	if _flight_hud != null and (phase_lbl != _last_flight_phase or fly_ship.is_landed != _last_flight_landed):
		_last_flight_phase = phase_lbl
		_last_flight_landed = fly_ship.is_landed
		_flight_hud.set_flight_phase(phase_lbl, fly_ship.is_landed)
	if _hud != null and _player_mode == "foot":
		var loc_txt: String = phase_lbl if space_blend > 0.35 else ("Mos Vespera · Kessara" if _current_system_planet == "kessara" else pname)
		if loc_txt != _last_loc_label:
			_last_loc_label = loc_txt
			_hud.set_location_label(loc_txt)

	_burn_in_lava(delta)

	# On-foot diegetic interaction prompts (strictly single-target closest arbitration!)
	if _interact_debounce_t > 0.0:
		_interact_debounce_t = maxf(0.0, _interact_debounce_t - delta)
	if _player_mode != "foot" or _hero.studio_open:
		if _ship_station_near != "":
			_ship_station_near = ""
			GameEvents.interact_prompt_changed.emit(false, "")
		_set_interact_highlight(null)
		return
	if _hero.is_sitting:
		if _ship_station_near != "stand_up":
			_ship_station_near = "stand_up"
			GameEvents.interact_prompt_changed.emit(true, "Stand up" if _crew.host is SixDofShip else "Get off")
		_set_interact_highlight(null)
		return
	_interact_scan_accum += delta
	if _hero.global_position.distance_squared_to(_last_interact_pos) < 0.01 and _interact_scan_accum < 0.12:
		return
	_interact_scan_accum = 0.0
	_last_interact_pos = _hero.global_position

	var hpos: Vector3 = _hero.global_position
	var best := {"id": "", "prompt": "", "dist": 1e9}
	_near_pickup_node = null
	_near_resource = null
	_near_shrine = null
	_near_crate = null
	_near_workbench = null
	_near_house_node = null
	_near_vap_idx = -1
	_near_npc_talk = null
	_near_vehicle_term_node = null

	var try_cand := func(cid: String, cprompt: String, d: float, max_r: float) -> bool:
		if d <= max_r and d < float(best["dist"]):
			best["dist"] = d
			best["id"] = cid
			best["prompt"] = cprompt
			return true
		return false

	for pnode in get_tree().get_nodes_in_group("world_pickups"):
		var wp := pnode as WorldItemPickup
		if wp != null and try_cand.call("pickup", "Pick up %s" % str(wp.item_data.get("name", "Gear")), hpos.distance_to(wp.global_position), 2.6):
			_near_pickup_node = wp

	for cnode in get_tree().get_nodes_in_group("salvage_crates"):
		var sc := cnode as SalvageCrate
		if sc != null and sc.is_visible_in_tree() and sc.is_available() and try_cand.call("salvage_crate", "Loot %s" % sc.crate_label, hpos.distance_to(sc.global_position), sc.interact_radius):
			_near_crate = sc

	for wb_node in get_tree().get_nodes_in_group("workbenches"):
		var wb := wb_node as FabricationWorkbench
		if wb != null and wb.is_visible_in_tree() and try_cand.call("workbench", "Fabrication workbench", hpos.distance_to(wb.global_position), FabricationWorkbench.INTERACT_RANGE):
			_near_workbench = wb

	for rn_node in get_tree().get_nodes_in_group("resource_nodes"):
		var rn := rn_node as ResourceNode
		if rn != null and rn.is_visible_in_tree() and rn.is_available() and try_cand.call("resource", rn.get_prompt_label(), hpos.distance_to(rn.global_position), 3.0):
			_near_resource = rn

	for sn_node in get_tree().get_nodes_in_group("force_shrines"):
		var sn := sn_node as ForceShrine
		if sn != null and sn.is_visible_in_tree() and try_cand.call("shrine", "Meditate at %s" % sn.shrine_name, hpos.distance_to(sn.global_position), 4.2):
			_near_shrine = sn

	if _current_system_planet == "kessara":
		try_cand.call("sabacc", "Play Corellian Sabacc", hpos.distance_to(CITY["sabacc"]), 2.8)
		try_cand.call("bounties", "Bounty Guild Board", hpos.distance_to(CITY["bounties"]), 2.8)
		try_cand.call("vendor", "Alloy & Parts Stall", hpos.distance_to(CITY["vendor"]), 3.1)
		try_cand.call("munitions_stall", "Munitions & Grenade Quartermaster", hpos.distance_to(CITY["munitions_stall"]), 3.1)
		try_cand.call("food_stall", "Cantina & Food Stall", hpos.distance_to(CITY["food_stall"]), 3.1)
		try_cand.call("black_market", "Black-Market Slicer Booth", hpos.distance_to(CITY["black_market"]), 3.1)
		try_cand.call("curio_stall", "Relic & Curio Trader", hpos.distance_to(CITY["curio_stall"]), 3.2)
		try_cand.call("shipyard_broker", "Shipyard & Speeder Broker", hpos.distance_to(CITY["shipyard_broker"]), 3.2)
		try_cand.call("barkeep", "Order Frontier Drink (Cantina Barkeep)", hpos.distance_to(CITY["bar"]), 2.4 if KessaraPlaces.USE_NEW else 3.1)
		try_cand.call("slicing_terminal", "Open Slicing Console", hpos.distance_to(CITY["slicing_terminal"]), 3.0)
		try_cand.call("mission_table", "Open Mission Table", hpos.distance_to(CITY["mission_table"]), 3.1)
		var cur_sname: String = str(_active_ship.ship_spec.get("name", "Ship")) if _active_ship != null else "None"
		try_cand.call("terminal", "Open Shipyard Terminal (%s)" % cur_sname, hpos.distance_to(PAD_TERMINAL_POS), 3.4)
		if _is_near_capital_dock_terminal(hpos):
			try_cand.call("capital_terminal", "Open Badlands Drydock Terminal (Capital Ships)", 1.0, 4.0)
	elif _planet_stations.has(_current_system_planet):
		for st_d in (_planet_stations[_current_system_planet] as Array):
			try_cand.call(str(st_d["id"]), str(st_d.get("prompt", "Interact")), hpos.distance_to(st_d["pos"]), float(st_d.get("radius", 3.1)))

	_near_hangar_ship = null
	for hs: SixDofShip in _hangar_dock_xfs:
		if is_instance_valid(hs) and hs.visible and hs.is_landed and hs != _active_ship and (_near_hangar_ship == null or hpos.distance_squared_to(hs.global_position) < hpos.distance_squared_to(_near_hangar_ship.global_position)):
			_near_hangar_ship = hs
	if _near_hangar_ship != null:
		try_cand.call("hangar_pilot", "Enter %s cockpit" % str(_near_hangar_ship.ship_spec.get("name", "Fighter")), hpos.distance_to(_near_hangar_ship.global_position), 5.2)
	if _active_speeder != null and _active_speeder.visible and not _active_speeder.is_destroyed:
		try_cand.call("speeder", "Mount %s" % str(_active_speeder.vehicle_spec.get("name", "Speeder")), hpos.distance_to(_active_speeder.global_position), 3.2)
	var vt_near: Variant = _find_near_vehicle_terminal(hpos)
	if vt_near != null:
		var vt: Dictionary = vt_near
		if try_cand.call("speeder_terminal", "Open Vehicle Spawner (%s)" % str(vt["label"]), hpos.distance_to(vt["term_pos"]), 3.5):
			_active_vehicle_bay_pos = vt["bay_pos"]
			_active_vehicle_bay_label = str(vt["label"])
			_near_vehicle_term_node = vt.get("node", null) as Node3D

	for vi in _vaporator_positions.size():
		if WorldLoot.is_ready(_vaporator_nodes[vi], "vaporator%d" % vi) and try_cand.call("vaporator", "Harvest Moisture Vaporator", hpos.distance_to(_vaporator_positions[vi]), 2.8):
			_near_vap_idx = vi

	for hnode in get_tree().get_nodes_in_group("house_interactables"):
		var hn := hnode as Node3D
		if hn != null and hn.is_visible_in_tree() and try_cand.call("house_locker", str(hn.get_meta("house_label", "Interior Supply Locker")), hpos.distance_to(hn.global_position), 2.5):
			_near_house_node = hn

	for dnode in get_tree().get_nodes_in_group("force_pushable"):
		var fn := dnode as FrontierNPC
		if fn == null or not fn.is_visible_in_tree():
			continue
		if fn.role == FrontierNPC.Role.ASTROMECH_DROID:
			if try_cand.call("r4_ping", "Talk to R4-K7 (Ore & Enemy Ping)", hpos.distance_to(fn.global_position), 2.6):
				_near_npc_talk = fn
		elif fn.role == FrontierNPC.Role.GONK_DROID:
			if try_cand.call("gonk_charge", "Recharge at GNK-7 (Full Fuel & Stamina)", hpos.distance_to(fn.global_position), 2.6):
				_near_npc_talk = fn
		elif fn.role == FrontierNPC.Role.CITIZEN_PATROL or fn.role == FrontierNPC.Role.CANTINA_PATRON:
			if fn.can_talk:
				var later: float = 1.8 if fn.life != null and fn.mission_hook_id == "" else 0.0  # whoever just walks by does not take the place of a stall or table
				if try_cand.call("npc_talk", "Talk to %s" % fn.display_name, hpos.distance_to(fn.global_position) + later, 2.6 + later):
					_near_npc_talk = fn

	var crewed: Array[SixDofShip] = _get_player_ships()
	if _coop != null:
		crewed.append_array(_coop.big_ships())
	for cs in crewed:
		if not cs.visible or cs._cabin_lights == null or cs.global_position.distance_to(hpos) > 150.0:
			continue
		for dr in cs._cabin_lights.get_children():
			if dr is ShipDroid and dr.visible and try_cand.call("ship_droid", "Talk to the %s" % dr.title.to_lower(), hpos.distance_to(dr.global_position), ShipDroid.TALK_DIST):
				_near_droid = dr
				_near_droid_ship = cs

	for psh_c in _get_player_ships():
		if not psh_c.visible:
			continue
		var p_walk: bool = bool(psh_c.ship_spec.get("walkable", false))
		var p_loc: Vector3 = psh_c.to_local(hpos)
		if p_walk and (_hero_aboard_ship or not bool(psh_c.ship_spec.get("capital_class", false))):
			var st_list: Array = psh_c.ship_spec.get("interior_stations", [])
			for st_d in st_list:
				var st_id: String = str(st_d["id"])
				if st_id == "turret" and psh_c.turrets.is_empty():
					continue
				if psh_c == _hijack.ship and (not _hijack.taken or st_id == "hangar_terminal"):
					continue
				if try_cand.call(st_id, str(st_d.get("prompt", "Interact")), p_loc.distance_to(st_d["pos"]), float(st_d.get("radius", 2.2))):
					_active_ship = psh_c
		if p_walk and psh_c.systems.has_ramp() and psh_c.systems.ramp_lock == "":
			var ramp_id: String = "ramp_shut" if psh_c.systems.ramp_open else "ramp_open"
			if try_cand.call(ramp_id, ("Close " if psh_c.systems.ramp_open else "Open ") + ("ramp" if psh_c.hangar_door == null else "hangar door"), psh_c.systems.ramp_switch_dist(hpos), 5.0 if bool(psh_c.ship_spec.get("capital_class", false)) else 2.4):
				_near_ramp_ship = psh_c
		if not p_walk and psh_c.is_landed and psh_c.damage.can_take_off() and not psh_c.systems.repairing and try_cand.call("pilot", "Enter %s cockpit" % str(psh_c.ship_spec.get("name", "Fighter")), hpos.distance_to(psh_c.global_position), 5.8):
			_active_ship = psh_c

	for big in _coop.big_ships() if _coop != null else []:
		if big.systems.ramp_lock == "" and try_cand.call("ramp_shut" if big.systems.ramp_open else "ramp_open", "%s hangar door" % ("Close" if big.systems.ramp_open else "Open"), big.systems.ramp_switch_dist(hpos), 5.0):
			_near_ramp_ship = big
	_near_broken_ship = _wrecks.broken_near(_get_player_ships(), hpos)
	if _near_broken_ship != null:
		try_cand.call("patch_ship", "Patch up %s" % str(_near_broken_ship.ship_spec.get("name", "Ship")), 2.0, 3.0)

	_crew.offer(try_cand, hpos)
	_mission_dir.offer_interactions(try_cand, hpos)
	_hijack.offer(try_cand, hpos)
	_keeper.offer(try_cand, hpos)
	_jawas.offer(try_cand, hpos)
	if _canyon_gas != null and _current_system_planet == "kessara":
		_canyon_gas.offer(try_cand, hpos)

	var next_near: String = str(best["id"])
	var prompt: String = str(best["prompt"])
	if next_near != _ship_station_near or (next_near == "mission_use" and _mission_dir.near_node() != _highlighted_node) or (next_near == "animal" and _keeper.near_node() != _highlighted_node) or (next_near in ["jawa", "hijack_helm", "sit"] and prompt != _near_prompt):
		_ship_station_near = next_near
		_near_prompt = prompt
		GameEvents.interact_prompt_changed.emit(next_near != "", prompt)
	var shine: Node3D = _resolve_highlight_node(next_near, hpos)
	if (shine is SixDofShip or shine is HoverVehicle) and _hero.weapon_mode == HeroController.WeaponMode.LIGHTSABER and _hero.saber_3p.ignited:
		shine = null  # its stripes would hide what the blade does to the hull
	_set_interact_highlight(shine)


# Lava burns hard for as long as a hero stands in it, then puts them back where they last had firm ground. They catch
# fire from it, and that goes on burning for a while (HeroFire).
func _burn_in_lava(delta: float) -> void:
	if _player_mode != "foot" or _in_orbit_view:
		_hero.fire.put_out()
	if _player_mode != "foot" or _current_system_planet != "ignis" or not _hero.is_on_floor() or _hero.health.is_dead:
		_lava_t = 0.0 if _player_mode != "foot" or _hero.health.is_dead else _lava_t
		return
	var p: Vector3 = _hero.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.7, 1 << 0, [_hero.get_rid()])
	var hit: Dictionary = _hero.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	if not (hit["collider"] as Node).has_meta("lava"):
		_lava_t = 0.0
		if _ignis_group.get_node("IgnisPeriodicTerrain").is_ancestor_of(hit["collider"]):  # not the deck of a barge under way
			_lava_safe = p
		return
	if _lava_t == 0.0:
		GameEvents.toast_message.emit("The lava burns! Get out!")
	if int(_lava_t * 2.0) != int((_lava_t + delta) * 2.0) or _lava_t == 0.0:
		_hero.health.take_damage(8.0, false, p, "lava")
	_hero.fire.ignite(5.0, _hero.animator)
	_lava_t += delta
	if _lava_t > 2.4 and _lava_safe.is_finite() and not _hero.health.is_dead:
		_lava_t = 0.0
		var hp: float = _hero.health.hp
		_hero.respawn_at_start(_on_observer_side(_lava_safe))
		_hero.health.hp = hp  # coming out of it heals nothing, and they still burn
		_hero.health.health_changed.emit(hp, _hero.health.max_hp)
		_hero.fire.ignite(5.0, _hero.animator)
		GameEvents.toast_message.emit("You drag yourself back onto solid rock.")


func _sync_active_music() -> void:
	if AudioDirector == null:
		return
	var desired: String = "music_space" if _in_orbit_view else ("music_ignis" if _current_system_planet == "ignis" else ("music_virelia" if _current_system_planet == "virelia" else "music_kessara"))
	if desired != _last_music_key:
		_last_music_key = desired
		AudioDirector.play_music(desired, 1.5, -8.5)


func _ensure_highlight_mat() -> ShaderMaterial:
	if _interact_highlight_mat != null:
		return _interact_highlight_mat
	var sh := load("res://assets/shaders/interact_highlight.gdshader") as Shader
	if sh == null:
		return null
	_interact_highlight_mat = ShaderMaterial.new()
	_interact_highlight_mat.shader = sh
	return _interact_highlight_mat


func _set_interact_highlight(target: Node3D) -> void:
	if target == _highlighted_node:
		return
	if _highlighted_node != null and is_instance_valid(_highlighted_node):
		if _highlighted_node.has_meta("highlight_only"):
			_highlighted_node.visible = false
		if _highlighted_node is MeshInstance3D:
			SaberCuts.overlay(_highlighted_node, null)
		for ch in _highlighted_node.find_children("*", "MeshInstance3D", true, false):
			var mi := ch as MeshInstance3D
			if mi != null and mi.material_overlay != null:
				SaberCuts.overlay(mi, null)
	_highlighted_node = target
	if target == null or not is_instance_valid(target):
		return
	var hmat: ShaderMaterial = _ensure_highlight_mat()
	if hmat == null:
		return
	if target.has_meta("highlight_only"):
		(target as MeshInstance3D).material_override = hmat
		target.visible = true
		return
	if target is MeshInstance3D:
		SaberCuts.overlay(target, hmat)
	var applied: int = 0
	for ch in target.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		if mi != null and mi.visible and applied < 24:
			SaberCuts.overlay(mi, hmat)
			applied += 1


# The thing is used up: take its prompt away now, the next scan offers whatever else is in reach
func _forget_near() -> void:
	_ship_station_near = ""
	GameEvents.interact_prompt_changed.emit(false, "")


func _resolve_highlight_node(near_id: String, hpos: Vector3) -> Node3D:
	match near_id:
		"":
			return null
		"pickup":
			return _near_pickup_node
		"salvage_crate":
			return _near_crate
		"workbench":
			return _near_workbench
		"resource":
			return _near_resource
		"shrine":
			return _near_shrine
		"mission_use":
			return _mission_dir.near_node()
		"animal":
			return _keeper.near_node()
		"jawa":
			return _jawas.near_node()
		"air_post":
			return _canyon_gas.near_node()
		"house_locker":
			return _near_house_node.get_meta("shown", _near_house_node) if is_instance_valid(_near_house_node) else null
		"ship_droid":
			return _near_droid
		"speeder":
			return _active_speeder
		"sit":
			return _crew.near_node()
		"hangar_pilot":
			if is_instance_valid(_near_hangar_ship):
				var hs_spec: Dictionary = _near_hangar_ship.ship_spec
				if not bool(hs_spec.get("capital_class", false)) and not bool(hs_spec.get("walkable", false)):
					return _near_hangar_ship
			return null
		"pilot":
			if _active_ship != null and is_instance_valid(_active_ship):
				var as_spec: Dictionary = _active_ship.ship_spec
				if not bool(as_spec.get("capital_class", false)) and not bool(as_spec.get("walkable", false)):
					return _active_ship
			return null
		"speeder_terminal":
			return _near_vehicle_term_node if (_near_vehicle_term_node != null and is_instance_valid(_near_vehicle_term_node)) else null
		"vaporator":
			if _near_vap_idx >= 0 and _near_vap_idx < _vaporator_nodes.size():
				var vn: Node3D = _vaporator_nodes[_near_vap_idx]
				return vn if (vn != null and is_instance_valid(vn)) else null
			return null
		"barkeep":
			var bk: Variant = _booth_nodes.get("barkeep", null)
			return bk as Node3D if (bk is Node3D and is_instance_valid(bk)) else null
		"npc_talk", "r4_ping", "gonk_charge":
			return _near_npc_talk if (_near_npc_talk != null and is_instance_valid(_near_npc_talk)) else null
		"turret", "bacta", "bench", "ramp_open", "ramp_shut", "patch_ship":
			return null
	if _current_system_planet != "kessara":
		var used: Dictionary = {}  # the nearest of this kind; the inn has a card table of its own
		for st: Dictionary in _planet_stations.get(_current_system_planet, []):
			if st["id"] == near_id and (used.is_empty() or hpos.distance_to(st["pos"]) < hpos.distance_to(used["pos"])):
				used = st
		if not used.is_empty():
			if used["node"] == null and used.has("model"):  # the rooms are furnished a moment after the planet is built
				used["node"] = _virelia_group.find_child("Station_" + str(used["model"]), true, false)
			return used["node"]
	elif _booth_nodes.has(near_id):
		var bn: Variant = _booth_nodes[near_id]
		if bn is Node3D and is_instance_valid(bn):
			return bn as Node3D
	var search_pos: Vector3 = hpos
	match near_id:
		"wardrobe_plaza":
			search_pos = Vector3(-7.2, 0.0, 12.2)
		"terminal":
			search_pos = PAD_TERMINAL_POS
		"vaporator":
			if _near_vap_idx >= 0 and _near_vap_idx < _vaporator_positions.size():
				search_pos = _vaporator_positions[_near_vap_idx]
	return _find_nearest_prop_node(search_pos, 3.8)


func _find_nearest_prop_node(pos: Vector3, max_r: float) -> Node3D:
	var best_n: Node3D = null
	var best_d: float = max_r
	var active_hub: Node3D = _mos_vespera_hub if _current_system_planet == "kessara" else (_ignis_group if _current_system_planet == "ignis" else _virelia_group)
	if active_hub != null:
		for ch in active_hub.get_children():
			var n3 := ch as Node3D
			if n3 == null or not n3.visible:
				continue
			if n3 is MeshInstance3D or n3 is StaticBody3D or n3 is CharacterBody3D or n3.get_child_count() <= 12:
				var d: float = n3.global_position.distance_to(pos)
				if d < best_d:
					var nm: String = n3.name
					if (nm.begins_with("@")
						or nm.contains("Floor") or nm.contains("Ground") or nm.contains("Slab")
						or nm.contains("Cantina") or nm.contains("House_") or nm.contains("Terrace")
						or nm.contains("Arch") or nm.contains("Wall") or nm.contains("Stair")
						or nm.contains("Mesa") or nm.contains("Cliff") or nm.contains("Terrain")
						or nm.contains("Pad") or nm.contains("Dock") or nm.contains("Roof")):
						continue
					best_d = d
					best_n = n3
	for dnode in get_tree().get_nodes_in_group("force_pushable"):
		var fn := dnode as Node3D
		if fn != null and fn.is_visible_in_tree():
			var df: float = fn.global_position.distance_to(pos)
			if df < best_d:
				best_d = df
				best_n = fn
	return best_n


func _input(event: InputEvent) -> void:
	# Intercept Escape & M at _input priority so custom modals/maps ALWAYS close cleanly
	# BEFORE WildSpaceHUD (layer 5) can open the Pause Menu underneath!
	if _surface_map != null and _surface_map.visible:
		if event.is_action_pressed("pause_menu") or event.is_action_pressed("galaxy_map"):
			_close_surface_map()
			get_viewport().set_input_as_handled()
		return
	if _modal_backdrop != null and _modal_backdrop.visible:
		if event.is_action_pressed("pause_menu"):
			_close_m5_modals()
			get_viewport().set_input_as_handled()
		return


func _unhandled_input(event: InputEvent) -> void:
	if _modal_backdrop != null and _modal_backdrop.visible:
		return
	if _surface_map != null and _surface_map.visible:
		return
	if _player_mode != "foot":
		if event.is_action_pressed("force_push") and not get_tree().paused:
			if _player_mode == "vehicle":
				_exit_speeder_mode()
			else:
				_exit_seat_to_foot()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact") and _ship_station_near != "" and _interact_debounce_t <= 0.0:
		_interact_debounce_t = 0.16
		get_viewport().set_input_as_handled()
		match _ship_station_near:
			"mission_use":
				_mission_dir.use_near()
				_forget_near()
			"hijack_helm":
				_hijack.take_helm()
				_forget_near()
			"sit":
				_crew.sit_down()
				_forget_near()
			"stand_up":
				_crew.stand_up()
				_forget_near()
			"animal":
				_forget_near()
				_keeper.use()
			"jawa":
				_forget_near()
				_jawas.use()
			"air_post":
				_forget_near()
				_canyon_gas.use()
			"salvage_crate":
				if _near_crate != null and is_instance_valid(_near_crate):
					_near_crate.loot()
					_forget_near()
					if _mission_mgr != null and _hero != null and _hero.stats != null:
						_mission_mgr.record_event(_hero.stats, "gather", {"item": "salvage"}, _hero)
						FieldManualBook.sync_progression_unlocks(_hero.stats, true)
			"workbench":
				_open_studio(true)
			"resource":
				if _near_resource != null and is_instance_valid(_near_resource):
					var rtype: String = _near_resource.resource_type
					var drop_res: Dictionary = _near_resource.harvest()
					if _mission_mgr != null and _hero != null and _hero.stats != null:
						_mission_mgr.record_event(_hero.stats, "gather", {"item": rtype, "amount": maxi(1, int(drop_res.get(rtype, 1)))}, _hero)
						FieldManualBook.unlock_page_for_hero(_hero.stats, "materials_loot", true)
			"shrine":
				if _near_shrine != null and _shrine_ui != null:
					_open_m5_modal(_shrine_ui)
					_shrine_ui.open_shrine(_hero, _near_shrine)
			"sabacc":
				if _sabacc_ui != null:
					_open_m5_modal(_sabacc_ui)
					_sabacc_ui.start_game(25)
			"wardrobe_plaza", "wardrobe_cabin":
				if _wardrobe_ui != null and _hero != null and _hero.stats != null:
					_wardrobe_ui.set_model_path(_hero.get_loaded_model_path())
					_wardrobe_ui.set_has_force(_hero.has_force_access())
					_wardrobe_ui.set_appearance(_hero.stats.appearance, false)
					_wardrobe_ui.set_equipped_gear(_hero.stats.equipped_gear)
					_open_m5_modal(_wardrobe_ui)
			"bounties":
				if _bounty_ui != null:
					_open_m5_modal(_bounty_ui)
					_bounty_ui.open_board(_hero, _current_system_planet, _mission_mgr)
			"vendor":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_vendor(_hero)
			"munitions_stall":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_munitions_stall(_hero)
			"food_stall":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_food_stall(_hero)
			"black_market":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_black_market(_hero)
			"curio_stall":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_curio_stall(_hero)
			"shipyard_broker":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_shipyard_broker(_hero)
			"barkeep":
				var now_bk: float = Time.get_unix_time_from_system()
				if now_bk >= _barkeep_cd:
					_barkeep_cd = now_bk + 30.0
					if _hero != null and _hero.health != null:
						_hero.health.heal(35.0)
					NpcDialogue.converse("Barkeep Vex", "Cantina Barkeep", PackedStringArray([
						"On the house, friend — spiced blue milk to patch you up (+35 HP).",
						"Stay sharp out past the gorge. Raiders have been hitting the vaporators at dusk.",
					]), self)
				else:
					NpcDialogue.converse("Barkeep Vex", "Cantina Barkeep", PackedStringArray([
						"Easy there, pilot — the next fresh pour won't be ready for another moment.",
						"Try the Sabacc table if you're looking to pass the time.",
					]), self)
			"vaporator":
				if _near_vap_idx >= 0 and _near_vap_idx < _vaporator_nodes.size():
					WorldLoot.take(_vaporator_nodes[_near_vap_idx], "vaporator%d" % _near_vap_idx, Time.get_unix_time_from_system() + WorldLoot.LOOT_SECONDS)
					_hero.grant_reward(0, 22, {"durasteel": 1}, "vaporator")
					GameEvents.toast_message.emit("Condensed coolant harvested (+22 cr, +1 Durasteel)")
			"r4_ping":
				GameEvents.sensor_pulse_triggered.emit(_hero.global_position, 45.0)
				GameEvents.dialogue_requested.emit("R4-K7", "Astromech Scout", PackedStringArray([
					"*Bleep-bloop-whir!* Short-range scanner sweep complete.",
					"All nearby ore outcrops, salvage crates, and hostile signals are marked on your HUD.",
				]))
			"ship_droid":
				if is_instance_valid(_near_droid) and is_instance_valid(_near_droid_ship):
					GameEvents.dialogue_requested.emit(_near_droid.title, "Crew of the %s" % str(_near_droid_ship.ship_spec.get("name", "ship")), _near_droid.report(_near_droid_ship))
			"gonk_charge":
				_hero.stamina = _hero.max_stamina
				_hero.jetpack_fuel = _hero.max_jetpack_fuel
				GameEvents.dialogue_requested.emit("GNK-7", "Power Droid", PackedStringArray([
					"*Gonk. Gonk.* Auxiliary cells topped off.",
					"Stamina and jetpack fuel reserves restored to full.",
				]))
			"npc_talk":
				if _near_npc_talk != null and is_instance_valid(_near_npc_talk) and _near_npc_talk.can_talk:
					var nm: String = _near_npc_talk.display_name
					var role_t: String = _near_npc_talk.npc_role_title if _near_npc_talk.npc_role_title != "" else (_current_system_planet.capitalize() + " Local")
					var lines: PackedStringArray = _near_npc_talk.start_interaction(_hero.global_position)
					NpcDialogue.converse(nm, role_t, lines, self)
					if _mission_mgr != null and _hero != null and _hero.stats != null:
						_mission_mgr.record_event(_hero.stats, "npc_talk", {"npc": nm, "mission_hook": _near_npc_talk.mission_hook_id}, _hero)
			"house_locker":
				if _near_house_node != null and is_instance_valid(_near_house_node):
					var kind: String = str(_near_house_node.get_meta("house_kind", "locker"))
					if kind == "wardrobe":
						if _wardrobe_ui != null and _hero != null and _hero.stats != null:
							_wardrobe_ui.set_model_path(_hero.get_loaded_model_path())
							_wardrobe_ui.set_has_force(_hero.has_force_access())
							_wardrobe_ui.set_appearance(_hero.stats.appearance, false)
							_wardrobe_ui.set_equipped_gear(_hero.stats.equipped_gear)
							_open_m5_modal(_wardrobe_ui)
					elif kind == "bed":
						BedRest.start(_hero, _near_house_node)
					elif kind == "relay":
						if _heat_sys != null:
							_heat_sys.clear_heat("bunker console sliced")
					elif not WorldLoot.is_ready(_near_house_node, str(_near_house_node.get_meta("house_label"))):
						GameEvents.toast_message.emit("Already searched recently — come back later")
					else:
						var loot_key: String = str(_near_house_node.get_meta("house_label"))
						var xp_claimed: bool = WorldLoot.was_ever_taken(_near_house_node, loot_key)
						WorldLoot.take(_near_house_node, loot_key, Time.get_unix_time_from_system() + WorldLoot.LOOT_SECONDS)
						if kind == "curio":
							var curio_xp: int = 0 if xp_claimed else 120
							_hero.grant_reward(curio_xp, 45, {"kyber": 1}, "sanctuary")
							GameEvents.toast_message.emit("Sanctuary reliquary: +45 cr · +1 Kyber" + (" · +120 XP" if curio_xp > 0 else ""))
						else:
							var lock_xp: int = 0 if xp_claimed else 35
							_hero.grant_reward(lock_xp, 35, {"durasteel": 2, "circuits": 1}, "locker")
							GameEvents.toast_message.emit("Locker opened: +35 cr · +2 Durasteel · +1 Circuits" + (" · +35 XP" if lock_xp > 0 else ""))
			"slicing_terminal":
				if _slicing_ui != null:
					_slicing_ui.open_terminal(_hero)
					_open_m5_modal(_slicing_ui)
			"mission_table":
				if _mission_table_ui != null:
					var sq_sz: int = (HolonetNet.current_room_peers.size() + 1) if (HolonetNet != null and HolonetNet.is_online_coop()) else 1
					_mission_table_ui.open_table(_hero, _mission_mgr, sq_sz)
					_open_m5_modal(_mission_table_ui)
			"pickup":
				if _near_pickup_node != null and is_instance_valid(_near_pickup_node):
					if HolonetNet != null and HolonetNet.is_online_coop():
						HolonetNet.claim_world_item(_near_pickup_node.pickup_id)
					else:
						var it: Dictionary = _near_pickup_node.item_data.duplicate(true)
						var pid_rm: String = _near_pickup_node.pickup_id
						var picked: Dictionary = _hero.pickup_world_item(it)
						var lp: String = "[Loaned] " if bool(picked.get("loaner", false)) else ""
						GameEvents.toast_message.emit("Picked up %s'%s'" % [lp, str(picked.get("name", "Gear"))])
						_remove_world_pickup(pid_rm)
						_near_pickup_node = null
			"patch_ship":
				if is_instance_valid(_near_broken_ship):
					_near_broken_ship.systems.repair(_hero)
			"ramp_open", "ramp_shut":
				if is_instance_valid(_near_ramp_ship):
					if _near_ramp_ship.remote_driven:
						_coop.ask_door(_near_ramp_ship)
					else:
						_near_ramp_ship.systems.toggle_ramp()
			"terminal":
				if _shipyard_ui != null:
					_shipyard_mode = "standard"
					var os_std: PackedStringArray = _hero.stats.owned_ships if (_hero != null and _hero.stats != null) else PackedStringArray()
					_shipyard_ui.open_terminal(_selected_ship_id, "", "standard", os_std, true)
					_open_m5_modal(_shipyard_ui)
				else:
					_cycle_pad_ship()
			"capital_terminal":
				if _shipyard_ui != null:
					_shipyard_mode = "capital"
					var os_cap: PackedStringArray = _hero.stats.owned_ships if (_hero != null and _hero.stats != null) else PackedStringArray()
					_shipyard_ui.open_terminal(_selected_ship_id, "", "capital", os_cap, true)
					_open_m5_modal(_shipyard_ui)
				else:
					_cycle_pad_ship()
			"hangar_terminal":
				if _shipyard_ui != null:
					_shipyard_mode = "hangar"
					var os_hg: PackedStringArray = _hero.stats.owned_ships if (_hero != null and _hero.stats != null) else PackedStringArray()
					_shipyard_ui.open_terminal(_hangar_ship_id, "", "hangar", os_hg, true)
					_open_m5_modal(_shipyard_ui)
			"hangar_pilot":
				GameEvents.interact_prompt_changed.emit(false, "")
				if is_instance_valid(_near_hangar_ship):
					if _hangar_ships.has(_near_hangar_ship):
						_hangar_ship = _near_hangar_ship
						_hangar_ship_id = str(_hangar_ship.ship_spec.get("id", _hangar_ship_id))
					_enter_pilot_mode(_near_hangar_ship)
			"speeder":
				GameEvents.interact_prompt_changed.emit(false, "")
				_enter_speeder_mode()
			"speeder_terminal":
				if _vehicle_ui != null:
					var ov: PackedStringArray = _hero.stats.owned_vehicles if (_hero != null and _hero.stats != null) else PackedStringArray()
					_vehicle_ui.open_terminal(_selected_speeder_id, _active_vehicle_bay_label, ov, true)
					_open_m5_modal(_vehicle_ui)
				else:
					_cycle_speeder()
			"pilot":
				GameEvents.interact_prompt_changed.emit(false, "")
				_enter_pilot_mode()
			"turret":
				GameEvents.interact_prompt_changed.emit(false, "")
				_enter_turret_mode(0)
			"bacta":
				if _hero != null and _hero.health != null:
					_hero.health.reset()
					GameEvents.toast_message.emit("Bacta pod restored full vitality")
			"bench":
				_open_studio(true)


func _open_studio(workbench_mode: bool) -> void:
	if _studio == null:
		return
	if _hero != null:
		_hero.studio_open = true
	_studio.open_mode(workbench_mode)
	if workbench_mode and _mission_mgr != null and _hero != null and _hero.stats != null:
		_mission_mgr.record_event(_hero.stats, "open_workbench", {}, _hero)


func _on_studio_closed() -> void:
	if _hero != null:
		_hero.studio_open = false
	GameSettings.capture_mouse_if_focused()


func _on_studio_fabricate(bp_dict: Dictionary, _stats: Dictionary) -> void:
	if _workbench != null:
		_workbench.play_fabricate_fx(bp_dict)
	var fcat: String = str(bp_dict.get("category", ""))
	if fcat == "droid":
		_sync_companion_droid()
	elif fcat == "ship" and _active_ship != null:
		var custom_id: String = "custom:" + str(bp_dict.get("blueprint_id", ""))
		_selected_ship_id = custom_id
		if _hero != null:
			_hero.equipped_ship_id = custom_id
			_hero.commit_hero_progress()
		if HolonetNet != null:
			HolonetNet.active_hero["equipped_ship"] = custom_id
		_spawn_active_ship(custom_id)
		GameEvents.toast_message.emit("Ship '%s' deployed to Shipyard Pad (east plaza)!" % str(bp_dict.get("name", "Custom Ship")))


func _set_ship_deployed(ship: SixDofShip, deployed: bool) -> void:
	if ship == null or not is_instance_valid(ship):
		return
	ship.visible = deployed
	ship.set_physics_process(deployed)
	ship.collision_layer = ((1 << 0) | (1 << 3)) if deployed else 0
	_set_subtree_collision(ship, deployed)


func _set_subtree_collision(root_n: Node, enabled: bool) -> void:
	for n in root_n.find_children("*", "CollisionObject3D", true, false):
		var co := n as CollisionObject3D
		if enabled:
			if co.has_meta("_saved_layer"):
				co.collision_layer = int(co.get_meta("_saved_layer"))
		else:
			if not co.has_meta("_saved_layer"):
				co.set_meta("_saved_layer", co.collision_layer)
			co.collision_layer = 0


# Builds a planet in the background, so that the first jump there doesn't stop the picture
func prepare_planet(planet_id: String) -> void:
	if _preparing or not (planet_id == "ignis" and not _ignis_built or planet_id == "virelia" and not _virelia_built):
		return
	_preparing = true
	var group: Node3D = _ignis_group if planet_id == "ignis" else _virelia_group
	group.process_mode = Node.PROCESS_MODE_DISABLED  # takes its half-built walls out of the physics
	PlanetSurfaceBuilder.start()
	var _files: Array = await PlanetSurfaceBuilder.load_files(planet_id)
	await _build_planet(planet_id)
	# Its walls enter the physics piece by piece, that is the slowest part of all
	var pieces: Array[Node] = group.get_child(0).get_children()
	for n in pieces:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	group.process_mode = Node.PROCESS_MODE_INHERIT
	for n in pieces:
		await PlanetSurfaceBuilder.breathe()
		n.process_mode = Node.PROCESS_MODE_INHERIT
	PlanetSurfaceBuilder.finish()
	_preparing = false


func _ensure_planet_surface_built(planet_id: String) -> void:
	PlanetSurfaceBuilder.finish()
	_build_planet(planet_id)


func _build_planet(planet_id: String) -> void:
	if planet_id == "ignis" and not _ignis_built:
		_ignis_built = true
		var i_info: Dictionary = await PlanetSurfaceBuilder.build_ignis_surface(_ignis_group)
		_ignis_wrap_entries = i_info.get("wrap_entries", [])
		_planet_stations["ignis"] = i_info.get("stations", [])
		for st: Dictionary in _planet_stations["ignis"]:
			st["node"] = _ignis_group.find_child("Station_" + str(st["id"]), true, false)
		for vt in (i_info.get("vehicle_terminals", []) as Array):
			var already := false
			for existing in _vehicle_terminals:
				if str(existing.get("label", "")) == str(vt.get("label", "")):
					already = true; break
			if not already:
				vt["node"] = _build_vehicle_terminal_prop(_ignis_group, vt["term_pos"], "SpeederTerminal_" + str(vt["label"]).replace(" ", "_"))
				_vehicle_terminals.append(vt)
		_apply_curved_materials_recursive(_ignis_group)
		_set_subtree_collision(_ignis_group, false)
		await PlanetSurfaceBuilder.breathe()
		_ignis_group.add_child(CreatureWorld.new("ignis"))
		_ignis_weather = IgnisWeather.new(self)
		_ignis_group.add_child(_ignis_weather)
		_ignis_group.add_child(LavaFountains.new(self))
	elif planet_id == "virelia" and not _virelia_built:
		_virelia_built = true
		var v_info: Dictionary = await PlanetSurfaceBuilder.build_virelia_surface(_virelia_group)
		_virelia_wrap_entries = v_info.get("wrap_entries", [])
		_planet_stations["virelia"] = v_info.get("stations", [])
		for st: Dictionary in _planet_stations["virelia"]:
			st["node"] = null if st.has("model") else _virelia_group.find_child("Station_" + str(st["id"]), true, false)
		for vt in (v_info.get("vehicle_terminals", []) as Array):
			var already := false
			for existing in _vehicle_terminals:
				if str(existing.get("label", "")) == str(vt.get("label", "")):
					already = true; break
			if not already:
				vt["node"] = _build_vehicle_terminal_prop(_virelia_group, vt["term_pos"], "SpeederTerminal_" + str(vt["label"]).replace(" ", "_"))
				_vehicle_terminals.append(vt)
		for wb in _virelia_group.find_children("*", "FabricationWorkbench", true, false):
			(wb as FabricationWorkbench).open_studio_requested.connect(func() -> void: _open_studio(true))
		_apply_curved_materials_recursive(_virelia_group)
		_set_subtree_collision(_virelia_group, false)
		_virelia_weather = VireliaWeather.new(self)
		_virelia_group.add_child(_virelia_weather)
		_virelia_group.add_child(CreatureWorld.new("virelia"))


func _switch_active_planet_surface(planet_id: String) -> void:
	_current_system_planet = planet_id
	_last_wrap_obs_xz = Vector2(1e9, 1e9)
	_ensure_planet_surface_built(planet_id)
	_light_planet = "?"  # the next frame sets this planet's light
	GameSettings.dense_forest = planet_id == "virelia"
	var groups: Dictionary = {"kessara": _surface_group, "ignis": _ignis_group, "virelia": _virelia_group}
	for pid in groups.keys():
		var g := groups[pid] as Node3D
		if g == null:
			continue
		var active: bool = (pid == planet_id)
		g.visible = active and not _in_orbit_view  # seen from space it would flash up for a frame
		_set_subtree_collision(g, active)
	if _heat_sys != null:
		_heat_sys.current_planet = planet_id
		_heat_sys.spawn_parent = groups.get(planet_id, _surface_group)
	if _mission_mgr != null and _hero != null and _hero.stats != null:
		var pl_key: String = "planet:" + planet_id
		if not _hero.stats.discovered_lore.has(pl_key):
			_hero.stats.discovered_lore.append(pl_key)
		if planet_id in ["ignis", "virelia"]:
			FieldManualBook.unlock_page_for_hero(_hero.stats, "worlds_atlas", true)
		_mission_mgr.record_event(_hero.stats, "planet_visit", {"planet": planet_id}, _hero)


func _spawn_kessara_m5_stations() -> void:
	_kessara_shrine = ForceShrine.new()
	_kessara_shrine.shrine_name = "Kessara Canyon Shrine"
	_kessara_shrine.planet_id = "kessara"
	_kessara_shrine.position = CITY["shrine"]
	_mos_vespera_hub.add_child(_kessara_shrine)

	for info in [] if KessaraPlaces.USE_NEW else [  # the new map has KessaraOres
		[CITY["resource_durasteel"], "durasteel"],
		[CITY["resource_circuits"], "circuits"],
		[CITY["resource_tibanna"], "tibanna"],
		[CITY["resource_durasteel_west"], "durasteel"],
	]:
		var rn := ResourceNode.new()
		rn.resource_type = info[1]
		rn.position = info[0]
		_mos_vespera_hub.add_child(rn)

	# Holonet Slicing Console (active mission relays: CR90 / Arquitens / Venator / Death Star!)
	var sc_body := StaticBody3D.new()
	sc_body.name = "SlicingConsole"
	sc_body.position = CITY["slicing_terminal"]
	sc_body.rotation_degrees.y = CITY["slicing_terminal_yaw"]
	sc_body.collision_layer = 1 << 0
	var sc_col := CollisionShape3D.new()
	var sc_bs := BoxShape3D.new()
	sc_bs.size = Vector3(0.95, 1.55, 0.62)
	sc_col.shape = sc_bs
	sc_col.position = Vector3(0.0, 0.78, 0.0)
	sc_body.add_child(sc_col)
	var sc_mi := MeshInstance3D.new()
	var sc_bm := BoxMesh.new()
	sc_bm.size = Vector3(0.95, 1.55, 0.62)
	var sc_mat := StandardMaterial3D.new()
	sc_mat.albedo_color = Color(0.14, 0.20, 0.19)
	sc_mat.metallic = 0.62
	sc_mat.roughness = 0.46
	sc_bm.material = sc_mat
	sc_mi.mesh = sc_bm
	sc_mi.position = Vector3(0.0, 0.78, 0.0)
	sc_body.add_child(sc_mi)
	var sc_scr := MeshInstance3D.new()
	var sc_sm := BoxMesh.new()
	sc_sm.size = Vector3(0.72, 0.42, 0.06)
	var sc_smat := StandardMaterial3D.new()
	sc_smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sc_smat.albedo_color = Color(0.32, 0.94, 0.62)
	sc_sm.material = sc_smat
	sc_scr.mesh = sc_sm
	sc_scr.position = Vector3(0.0, 1.18, -0.32)
	sc_body.add_child(sc_scr)
	if KessaraPlaces.USE_NEW:
		KessaraScenery.console(sc_body, true)
	_mos_vespera_hub.add_child(sc_body)
	_booth_nodes["slicing_terminal"] = sc_body

	# Physical Hand-Drawn Parchment Mission Table (clear of plaza Slicing Console!)
	var mt_body := StaticBody3D.new()
	mt_body.name = "MissionTable"
	mt_body.position = CITY["mission_table"]
	mt_body.rotation_degrees.y = CITY["mission_table_yaw"]
	mt_body.collision_layer = 1 << 0
	var mt_col := CollisionShape3D.new()
	var mt_bs := BoxShape3D.new()
	mt_bs.size = Vector3(2.2, 0.96, 1.3)
	mt_col.shape = mt_bs
	mt_col.position = Vector3(0.0, 0.48, 0.0)
	mt_body.add_child(mt_col)
	mt_body.add_child((load("res://assets/models/worlds/mos_vespera/mission_table.glb") as PackedScene).instantiate())
	_mos_vespera_hub.add_child(mt_body)
	_booth_nodes["mission_table"] = mt_body
	# Plaza Wardrobe Mirror relocated inside Mos Vespera Exile Quarters (11.0, 0.0, -1.5)!


func _setup_m5_systems_and_modals() -> void:
	_heat_sys = ImperialHeatSystem.new()
	_heat_sys.name = "ImperialHeatSystem"
	_heat_sys.spawn_parent = _surface_group
	add_child(_heat_sys)

	_bounty_hunt = BountyHunt.new()
	_bounty_hunt.name = "BountyHunt"
	_bounty_hunt.world = self
	add_child(_bounty_hunt)

	_sky_traffic = SkyTraffic.new()
	_sky_traffic.name = "SkyTraffic"
	add_child(_sky_traffic)

	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "M5ModalLayer"
	_modal_layer.layer = 11
	_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal_layer)

	_modal_backdrop = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.80), 3.2)
	_modal_backdrop.visible = false
	_modal_layer.add_child(_modal_backdrop)

	var mc := CenterContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(mc)

	_sabacc_ui = SabaccTableUI.new()
	_sabacc_ui.name = "SabaccTableUI"
	_sabacc_ui.visible = false
	_sabacc_ui.closed.connect(_close_m5_modals)
	_sabacc_ui.match_finished.connect(func(net_cr: int, won: bool) -> void:
		if _hero != null and _hero.stats != null:
			_hero.stats.credits = maxi(0, _hero.stats.credits + net_cr)
			if won:
				_hero.grant_reward(60, 0, {}, "sabacc")
			else:
				_hero.commit_hero_progress()
			GameEvents.resources_changed.emit(_hero.stats.resources.duplicate(true), _hero.stats.credits))
	mc.add_child(_sabacc_ui)

	_shrine_ui = ForceShrineUI.new()
	_shrine_ui.name = "ForceShrineUI"
	_shrine_ui.visible = false
	_shrine_ui.closed.connect(_close_m5_modals)
	_shrine_ui.shrine_meditated.connect(func(pid: String, _promoted: bool) -> void:
		if _mission_mgr != null and _hero != null and _hero.stats != null:
			FieldManualBook.unlock_page_for_hero(_hero.stats, "force_training", true)
			var done := func() -> void: _mission_mgr.record_event(_hero.stats, "meditate", {"planet": pid}, _hero)
			if not _mission_dir.meditate(pid, done):
				done.call())
	mc.add_child(_shrine_ui)

	_bv_ui = BountyVendorUI.new()
	_bv_ui.name = "BountyVendorUI"
	_bv_ui.visible = false
	_bv_ui.closed.connect(_close_m5_modals)
	_bv_ui.droid_purchased.connect(_sync_companion_droid)
	_bv_ui.heat_bribe_requested.connect(func() -> void:
		if _heat_sys != null:
			_heat_sys.clear_heat("black-market bribe"))
	_bv_ui.ship_purchased.connect(func(ship_id: String) -> void:
		_deploy_ship_by_id(ship_id))
	_bv_ui.vehicle_purchased.connect(func(vid: String) -> void:
		_deploy_speeder_by_id(vid, _active_vehicle_bay_pos))
	mc.add_child(_bv_ui)

	_bounty_ui = BountyBoardUI.new()
	_bounty_ui.name = "BountyBoardUI"
	_bounty_ui.visible = false
	_bounty_ui.closed.connect(_close_m5_modals)
	mc.add_child(_bounty_ui)

	_wardrobe_ui = CharacterCustomizerPanel.new(true)
	_wardrobe_ui.name = "WardrobeMirrorUI"
	_wardrobe_ui.visible = false
	_wardrobe_ui.cancelled.connect(_close_m5_modals)
	_wardrobe_ui.confirmed.connect(func(new_app: Dictionary) -> void:
		if _hero != null:
			_hero.apply_appearance(new_app, true)
		_close_m5_modals()
		GameEvents.toast_message.emit("Appearance updated!"))
	mc.add_child(_wardrobe_ui)

	_shipyard_ui = ShipyardSelectorUI.new()
	_shipyard_ui.name = "ShipyardSelectorUI"
	_shipyard_ui.visible = false
	_shipyard_ui.closed.connect(_close_m5_modals)
	_shipyard_ui.deploy_requested.connect(func(ship_id: String) -> void:
		_close_m5_modals()
		if _shipyard_mode == "hangar":
			_spawn_hangar_ship(ship_id)
		else:
			_deploy_ship_by_id(ship_id))
	mc.add_child(_shipyard_ui)

	_vehicle_ui = VehicleSelectorUI.new()
	_vehicle_ui.name = "VehicleSelectorUI"
	_vehicle_ui.visible = false
	_vehicle_ui.closed.connect(_close_m5_modals)
	_vehicle_ui.deploy_vehicle_requested.connect(func(vid: String) -> void:
		_close_m5_modals()
		_deploy_speeder_by_id(vid, _active_vehicle_bay_pos))
	mc.add_child(_vehicle_ui)

	_mission_mgr = MissionManager.new()
	if _hero != null and _hero.stats != null:
		var updated: bool = MissionManager.refresh_saved_missions(_hero.stats)
		if MissionManager.reset_current_step(_hero.stats) or updated:  # its enemies are new, so the count is too
			_hero.commit_hero_progress()
	_mission_dir = MissionDirector.new()
	_mission_dir.name = "MissionDirector"
	_mission_dir.world = self
	add_child(_mission_dir)

	_slicing_ui = HackingTerminalUI.new()
	_slicing_ui.name = "HackingTerminalUI"
	_slicing_ui.visible = false
	_slicing_ui.closed.connect(_close_m5_modals)
	mc.add_child(_slicing_ui)

	_hijack = BigShipHijack.new()
	_hijack.name = "BigShipHijack"
	_hijack.world = self
	add_child(_hijack)

	_mission_table_ui = MissionTableUI.new()
	_mission_table_ui.name = "MissionTableUI"
	_mission_table_ui.visible = false
	_mission_table_ui.closed.connect(_close_m5_modals)
	mc.add_child(_mission_table_ui)

	_intro_cutscene = IntroCutscene.new()
	_intro_cutscene.name = "IntroCutscene"
	add_child(_intro_cutscene)

	GameEvents.slicing_target_disabled.connect(func(target_id: String, ship_id: String, subsystem: String) -> void:
		if _mission_mgr != null and _hero != null and _hero.stats != null:
			_mission_mgr.record_event(_hero.stats, "slice_target", {"target_id": target_id, "ship_id": ship_id, "subsystem": subsystem}, _hero)
			FieldManualBook.unlock_page_for_hero(_hero.stats, "slicing_hacking", true))

	if _hero != null and _hero.stats != null:
		GameEvents.missions_updated.emit(_hero.stats.active_missions.duplicate(true), _hero.stats.completed_missions)

	_sync_companion_droid()


func trigger_intro_cutscene(force: bool = false) -> bool:
	if _intro_cutscene == null or _hero == null or _hero.stats == null:
		return false
	if not force and _hero.stats.seen_intro_cutscene:
		return false
	if _hud != null:
		_hud.visible = false
	_hero.studio_open = true
	_intro_cutscene.start_cutscene(self, _hero, func(was_skipped: bool) -> void: _finish_intro_cutscene(was_skipped))
	return true


func _finish_intro_cutscene(_was_skipped: bool) -> void:
	if _hero != null and _hero.stats != null:
		_hero.stats.seen_intro_cutscene = true
		_hero.global_position = EXILE_QUARTERS_SPAWN
		_hero.rotation.y = deg_to_rad(96.0)
		_hero.studio_open = false
		if _mission_mgr != null and not MissionManager.is_mission_active(_hero.stats, "q_first_blaster") and not MissionManager.is_mission_completed(_hero.stats, "q_first_blaster"):
			_mission_mgr.accept_mission(_hero.stats, "q_first_blaster", 1, true)
		_hero.commit_hero_progress()
	if _hud != null:
		_hud.visible = true
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.capture_mouse_if_focused()


## The chief of the Jawas opens his boxes
func open_jawa_trade() -> void:
	_open_m5_modal(_bv_ui)
	_bv_ui.open_jawa_trade(_hero)


func _look_for_camps() -> void:
	if _world_built and _hero != null and _current_system_planet == "kessara" and not _in_orbit_view and _player_mode in ["foot", "vehicle"]:
		KessaraCamps.notice(_hero)


## The trader of a camp on Kessara
func open_camp_trade() -> void:
	_open_m5_modal(_bv_ui)
	_bv_ui.open_camp_trade(_hero)


func _open_m5_modal(target: Control) -> void:
	_sabacc_ui.visible = false
	_shrine_ui.visible = false
	_bv_ui.visible = false
	if _bounty_ui != null:
		_bounty_ui.visible = false
	if _wardrobe_ui != null:
		_wardrobe_ui.visible = false
	if _shipyard_ui != null:
		_shipyard_ui.visible = false
	if _vehicle_ui != null:
		_vehicle_ui.visible = false
	if _slicing_ui != null:
		_slicing_ui.visible = false
	if _mission_table_ui != null:
		_mission_table_ui.visible = false
	target.visible = true
	_modal_backdrop.visible = true
	if _hero != null:
		_hero.studio_open = true
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.release_mouse()


func _close_m5_modals() -> void:
	_sabacc_ui.visible = false
	_shrine_ui.visible = false
	_bv_ui.visible = false
	if _wardrobe_ui != null:
		_wardrobe_ui.visible = false
	if _shipyard_ui != null:
		_shipyard_ui.visible = false
	if _vehicle_ui != null:
		_vehicle_ui.visible = false
	if _slicing_ui != null:
		_slicing_ui.visible = false
	if _mission_table_ui != null:
		_mission_table_ui.visible = false
	if _bounty_ui != null:
		_bounty_ui.visible = false
	_modal_backdrop.visible = false
	if _hero != null:
		_hero.studio_open = false
	GameSettings.capture_mouse_if_focused()


func _sync_companion_droid() -> void:
	if CompanionDroid.ENABLED and _hero != null and _hero.stats != null and _hero.stats.has_companion_droid:
		if _companion_droid == null:
			_companion_droid = CompanionDroid.new()
			_companion_droid.name = "CompanionDroid"
			add_child(_companion_droid)
		_companion_droid.setup(_hero, _hero.stats.companion_droid_bp, _hero.stats.companion_droid_template)
		CurvedWorldHelper.apply_recursive(_companion_droid)
		return
	if _companion_droid != null and is_instance_valid(_companion_droid):
		_companion_droid.queue_free()
	_companion_droid = null


func _get_saved_ship_upgrades(ship_id: String) -> Dictionary:
	if _hero == null or _hero.stats == null:
		return {}
	var cfg: Variant = _hero.stats.modular_template_configs.get("ship:" + ship_id, {})
	if cfg is Dictionary and not (cfg as Dictionary).is_empty():
		return (cfg as Dictionary).duplicate(true)
	var ml: Variant = _hero.stats.modular_loadouts.get("ship", {})
	if ml is Dictionary and str((ml as Dictionary).get("template_id", "")) == ship_id:
		var mp: Variant = (ml as Dictionary).get("parts", {})
		if mp is Dictionary:
			return (mp as Dictionary).duplicate(true)
	return {}


func _get_saved_vehicle_upgrades(vid: String) -> Dictionary:
	if _hero == null or _hero.stats == null:
		return {}
	var cfg: Variant = _hero.stats.modular_template_configs.get("vehicle:" + vid, {})
	if cfg is Dictionary and not (cfg as Dictionary).is_empty():
		return (cfg as Dictionary).duplicate(true)
	var ml: Variant = _hero.stats.modular_loadouts.get("vehicle", {})
	if ml is Dictionary and str((ml as Dictionary).get("template_id", "")) == vid:
		var mp: Variant = (ml as Dictionary).get("parts", {})
		if mp is Dictionary:
			return (mp as Dictionary).duplicate(true)
	return {}


func _build_vehicle_terminal_prop(parent: Node, pos: Vector3, node_name: String) -> StaticBody3D:
	if parent == null:
		return null
	var term := StaticBody3D.new()
	term.name = node_name
	term.position = pos
	term.collision_layer = 1 << 0
	var tcol := CollisionShape3D.new()
	var tbs := BoxShape3D.new()
	tbs.size = Vector3(0.85, 1.55, 0.55)
	tcol.shape = tbs
	tcol.position = Vector3(0.0, 0.78, 0.0)
	term.add_child(tcol)
	parent.add_child(term)
	KessaraScenery.console(term, true)
	CurvedWorldHelper.apply_recursive(term)
	return term


func _is_near_capital_dock_terminal(pos: Vector3) -> bool:
	var dock := _mos_vespera_hub.get_node_or_null("CapitalFleetDock")
	if dock != null and dock.has_meta("terminal_world_pos"):
		return pos.distance_to(dock.get_meta("terminal_world_pos")) <= 4.0
	return Vector2(pos.x, pos.z).distance_to(Vector2(CAPITAL_TERM_POS.x, CAPITAL_TERM_POS.z)) <= 4.0


func _find_near_vehicle_terminal(pos: Vector3) -> Variant:
	for vt in _vehicle_terminals:
		if str(vt["planet"]) == _current_system_planet and pos.distance_to(vt["term_pos"]) <= 3.0:
			return vt
	return null


func _setup_speeder_bay() -> void:
	var vt_k1 := _build_vehicle_terminal_prop(_mos_vespera_hub, SPEEDER_TERM_POS, "SpeederTerminal")
	var vt_k2 := _build_vehicle_terminal_prop(_mos_vespera_hub, CITY["speeder_terminal_north"], "SpeederTerminal_NorthGate")
	# Hidden with their planets, so they must not stand in the way in the plaza of Mos Vespera
	_set_subtree_collision(_ignis_group, false)
	_set_subtree_collision(_virelia_group, false)
	_vehicle_terminals = [
		{"planet": "kessara", "label": "Mos Vespera Plaza",     "term_pos": SPEEDER_TERM_POS,            "bay_pos": SPEEDER_BAY_POS, "node": vt_k1},
		{"planet": "kessara", "label": "Mos Vespera North Gate", "term_pos": CITY["speeder_terminal_north"], "bay_pos": CITY["speeder_bay_north"], "node": vt_k2},
	]
	if KessaraPlaces.USE_NEW:
		for rid: String in KessaraPlaces.SPEEDER_STOPS:
			var stop: Array = KessaraPlaces.SPEEDER_STOPS[rid]
			var mid := Vector3(stop[1].x, KessaraTerrainBuilder.sample_height(stop[1].x, stop[1].y) + 0.1, stop[1].y)
			var plate := Node3D.new()
			plate.name = "SpeederStop_" + rid
			plate.position = mid
			_mos_vespera_hub.add_child(plate)
			KessaraScenery.mark(plate, "speeder_stop")
			var term: Vector3 = mid + KessaraPlaces.SPEEDER_STOP_TERMINAL
			term.y = KessaraTerrainBuilder.sample_height(term.x, term.z)
			_vehicle_terminals.append({"planet": "kessara", "label": stop[0], "term_pos": term, "bay_pos": mid + Vector3(0.0, 0.85, 0.0),
				"node": _build_vehicle_terminal_prop(_mos_vespera_hub, term, "SpeederTerminal_" + rid)})

	_active_speeder = HoverVehicle.new()
	_active_speeder.name = "ActiveHoverSpeeder"
	_active_speeder.position = SPEEDER_BAY_POS
	_active_speeder.rotation_degrees = Vector3(0.0, CITY["speeder_bay_yaw"], 0.0)
	_active_speeder.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
	_active_speeder.vehicle_destroyed.connect(_on_speeder_destroyed)
	add_child(_active_speeder)
	_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(_selected_speeder_id))
	var saved_vupg_init: Dictionary = _get_saved_vehicle_upgrades(_selected_speeder_id)
	if not saved_vupg_init.is_empty():
		_active_speeder.apply_modular_upgrades(saved_vupg_init)
	CurvedWorldHelper.apply_recursive(_active_speeder)
	var dev_all_v: bool = GameSettings != null and GameSettings.is_dev_unlock_active()
	if not dev_all_v and _hero != null and _hero.stats != null and not _hero.stats.owns_vehicle(_selected_speeder_id):
		_active_speeder.visible = false
		_active_speeder.set_physics_process(false)
		_active_speeder.collision_layer = 0
		_set_subtree_collision(_active_speeder, false)


func _deploy_speeder_by_id(vid: String, bay_pos: Vector3, loaner: bool = false) -> void:
	if _active_speeder == null:
		return
	_selected_speeder_id = vid
	if not loaner and _hero != null and _hero.stats != null:
		_hero.stats.selected_speeder = vid
		_hero.commit_hero_progress()
	_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(_selected_speeder_id))
	var saved_vupg: Dictionary = _get_saved_vehicle_upgrades(_selected_speeder_id)
	if not saved_vupg.is_empty():
		_active_speeder.apply_modular_upgrades(saved_vupg)
	_active_speeder.global_position = bay_pos
	_active_speeder.rotation_degrees = Vector3(0.0, CITY["speeder_bay_yaw"], 0.0)
	_active_speeder.visible = true
	_active_speeder.set_physics_process(true)
	_active_speeder.collision_layer = (1 << 0) | (1 << 3)
	_set_subtree_collision(_active_speeder, true)
	CurvedWorldHelper.apply_recursive(_active_speeder)
	GameEvents.toast_message.emit("Speeder deployed: %s" % str(_active_speeder.vehicle_spec.get("name", "Speeder")))


func _cycle_speeder() -> void:
	_deploy_speeder_by_id(VehicleCatalog.get_next_vehicle_id(_selected_speeder_id), SPEEDER_BAY_POS)


func ride(animal: RideAnimal) -> void:
	_left_speeder = _active_speeder
	_active_speeder = animal
	_enter_speeder_mode()


func _climb_off_animal() -> void:
	if _keeper != null and _keeper.riding != null:
		_active_speeder = _left_speeder
		_left_speeder = null
		_keeper.dismounted()


func _enter_speeder_mode() -> void:
	if _active_speeder == null or _active_speeder.is_destroyed:
		return
	_player_mode = "vehicle"
	# Leftover aboard-ship state would clamp the hero back into that ship's cabin on exit.
	_hero_aboard_ship = false
	_boarded_ship = null
	_hero.visible = true
	_hero.set_physics_process(false)
	_hero.studio_open = false
	_hero.set_mounted_vehicle_pose(true)
	_crew.mount(_active_speeder)
	_active_speeder.attach_rider(_hero)
	_active_speeder.enter_vehicle()


func _exit_speeder_mode() -> void:
	var speeder_exit: Vector3 = _hero.global_position
	var speeder_yaw: float = _hero.rotation.y
	if _active_speeder != null and is_instance_valid(_active_speeder):
		speeder_exit = _active_speeder.get_exit_world_position()
		speeder_yaw = _active_speeder.rotation.y
		speeder_exit = _ground_under(speeder_exit, _active_speeder)
		_active_speeder.detach_rider(self, speeder_exit)
		_climb_off_animal()
	_player_mode = "foot"
	_hero.set_mounted_vehicle_pose(false)
	_hero.animator.set_sitting(&"")
	_hero.visible = true
	_hero.set_physics_process(true)
	_hero.studio_open = false
	_hero._yaw = speeder_yaw
	_hero.global_transform = Transform3D(Basis(Vector3.UP, speeder_yaw), speeder_exit)
	_hero.velocity = Vector3.ZERO
	if _hero.is_inside_tree():
		PhysicsServer3D.body_set_state(_hero.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, _hero.global_transform)
	_hero.reset_physics_interpolation()
	_hero.sync_camera_preference()
	_hud.visible = true
	GameSettings.capture_mouse_if_focused()


# Where to stand beside a speeder
func _ground_under(pos: Vector3, speeder: HoverVehicle) -> Vector3:
	if get_world_3d() != null and get_world_3d().direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 4.0, 0.0), pos + Vector3(0.0, -10.0, 0.0))
		q.collision_mask = 1 << 0
		q.exclude = [speeder.get_rid(), _hero.get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			return (hit["position"] as Vector3) + Vector3(0.0, 0.12, 0.0)
	return _clamp_above_surface(pos)


func _on_vehicle_pilot_damage(amount: float, lethal: bool) -> void:
	if _hero == null or _hero.health == null:
		return
	# Never hurt or down a player who already exited the ship onto the ground!
	if _player_mode == "foot" and not _hero_aboard_ship:
		return
	if lethal:
		if _player_mode == "vehicle":
			_exit_speeder_mode()
		elif _player_mode in ["pilot", "turret"] or _hero_aboard_ship:
			_force_release_all_ships()
			if _player_mode == "turret" and _active_turret_idx >= 0 and _active_turret_idx < _active_ship.turrets.size():
				_active_ship.turrets[_active_turret_idx].set_active(false)
			_player_mode = "foot"
			_active_turret_idx = -1
			_hero_aboard_ship = false
			if _flight_hud != null:
				_flight_hud.visible = false
				_flight_hud.set_camera_override(null)
			if _hud != null:
				_hud.visible = true
			_hero.visible = true
			_hero.set_physics_process(true)
			_hero.set_ship_gravity_frame(null)
			_hero.sync_camera_preference()
		_hero.health.invulnerable = false
		_hero.health.take_damage(999.0, true, _hero.global_position, "crash")
		GameEvents.toast_message.emit("Fatal crash impact!")
	else:
		_hero.health.take_damage(amount, false, _hero.global_position, "crash")
		_hero.add_trauma(0.55)


func _on_speeder_destroyed(_pilot_killed: bool) -> void:
	if _player_mode == "vehicle":
		_exit_speeder_mode()
		if _hero != null:
			_hero.velocity = Vector3(0.0, 5.5, 0.0) + (-_hero.global_basis.z * 3.0)
	var halves: SaberCuts = SaberCuts.of(_active_speeder, false)
	GameEvents.toast_message.emit("The speeder is cut in two. A new one comes to the bay" if halves != null and not halves.gone.is_empty() else "Speeder exploded! You were thrown clear — replacing at bay...")
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		# Skip when the player already deployed a new speeder during the delay.
		if is_instance_valid(self) and _active_speeder != null and _active_speeder.is_destroyed:
			_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(_selected_speeder_id))
			var saved_vr: Dictionary = _get_saved_vehicle_upgrades(_selected_speeder_id)
			if not saved_vr.is_empty():
				_active_speeder.apply_modular_upgrades(saved_vr)
			CurvedWorldHelper.apply_recursive(_active_speeder)
			_active_speeder.collision_layer = (1 << 0) | (1 << 3)
			_active_speeder.global_position = SPEEDER_BAY_POS
			_active_speeder.rotation_degrees = Vector3(0.0, CITY["speeder_bay_yaw"], 0.0))


func _on_modular_loadout_applied(category: String, loadout: Dictionary, _stats: Dictionary) -> void:
	var tid: String = str(loadout.get("template_id", ""))
	var parts: Dictionary = loadout.get("parts", {})
	if _hero != null and _hero.stats != null and tid != "":
		_hero.stats.modular_template_configs["%s:%s" % [category, tid]] = parts.duplicate(true)
	if category == "ship":
		var applied_live: bool = false
		for sh_ref in [_active_ship, _pad_ship, _capital_ship]:
			if sh_ref != null and is_instance_valid(sh_ref) and str(sh_ref.ship_spec.get("id", "")) == tid:
				sh_ref.apply_modular_upgrades(parts)
				applied_live = true
		if _hero != null:
			_hero.commit_hero_progress()
		GameEvents.toast_message.emit(("Saved & applied upgrades to %s!" if applied_live else "Saved upgrades for %s — it keeps them from now on!") % str(loadout.get("name", "Ship")))
	elif category == "vehicle":
		var applied_v: bool = false
		if _active_speeder != null and is_instance_valid(_active_speeder) and _active_speeder.vehicle_id == tid:
			_active_speeder.apply_modular_upgrades(parts)
			applied_v = true
		if _hero != null:
			_hero.commit_hero_progress()
		GameEvents.toast_message.emit(("Saved & applied upgrades to %s!" if applied_v else "Saved upgrades for %s — it keeps them from now on!") % str(loadout.get("name", "Speeder")))
	if _mission_mgr != null and _hero != null and _hero.stats != null:
		_mission_mgr.record_event(_hero.stats, "craft", {"template_id": tid, "category": category}, _hero)
		if "gas_filter" in parts.values():
			_mission_mgr.record_event(_hero.stats, "craft", {"template_id": "gas_filter", "category": category}, _hero)
		_mission_dir.hint_keys_for("gas_filter" if "gas_filter" in parts.values() else tid)
		FieldManualBook.unlock_page_for_hero(_hero.stats, "outfitter_studio", true)


func _on_enemy_defeated(role_tag: String, planet_id: String, wpos: Vector3) -> void:
	if _mission_mgr != null and _hero != null and _hero.stats != null:
		_mission_mgr.record_event(_hero.stats, "enemy_defeated", {"role": role_tag, "planet": planet_id, "death": fight.death + "!" if fight.death != "" else ""}, _hero)  # "!": apart from the same enemy as an objective
	if _heat_sys != null and role_tag == "imperial" and _hero != null and not _mission_dir.owns_fight(wpos) and not _bounty_hunt.owns_fight(wpos) and not fight.dying.left(2) in ["m:", "b:"]:
		_heat_sys.add_heat(10.0, "Imperial trooper eliminated", _hero.global_position)
	if role_tag == "boss" and _hero != null and _hero.stats != null:
		_hero.stats.record_force_trial("bosses_defeated", 1)
		_hero.commit_hero_progress()


func _on_local_item_drop_requested(item_data: Dictionary, world_pos: Vector3) -> void:
	if HolonetNet != null and HolonetNet.is_online_coop():
		HolonetNet.drop_world_item(item_data, world_pos)
	else:
		var local_pid: String = "local_drop_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)]
		_spawn_world_pickup(local_pid, item_data, world_pos)


func _spawn_world_pickup(pickup_id: String, item_data: Dictionary, world_pos: Vector3) -> void:
	if _world_pickups.has(pickup_id):
		return
	var wp := WorldItemPickup.new()
	add_child(wp)
	wp.setup(pickup_id, item_data, world_pos)
	CurvedWorldHelper.apply_recursive(wp)
	_world_pickups[pickup_id] = wp


func _remove_world_pickup(pickup_id: String) -> void:
	if _world_pickups.has(pickup_id):
		var wp: WorldItemPickup = _world_pickups[pickup_id]
		_world_pickups.erase(pickup_id)
		if is_instance_valid(wp):
			wp.queue_free()


func _register_sync_object(sync_id: String, node: Node3D) -> void:
	if node == null or sync_id == "":
		return
	node.set_meta("net_sync_id", sync_id)
	_sync_objects[sync_id] = node


func _on_remote_object_transform(_peer_id: int, object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3) -> void:
	if not _sync_objects.has(object_id):
		return
	var nd: Node3D = _sync_objects[object_id]
	if nd == null or not is_instance_valid(nd):
		_sync_objects.erase(object_id)
		return
	nd.global_position = pos
	nd.global_basis = Basis(rot)
	if nd is RigidBody3D:
		var rb := nd as RigidBody3D
		rb.sleeping = false
		rb.linear_velocity = lin_vel


func _wire_coop_networking() -> void:
	_mission_mgr.team = TeamMission.new(self)
	add_child(_mission_mgr.team)
	fight = FightSync.new(self)
	add_child(fight)  # before CoopSync, which tells the others that we are here
	_coop = CoopSync.new(self)
	add_child(_coop)
	HolonetNet.object_transform_received.connect(_on_remote_object_transform)
	HolonetNet.peer_joined_room.connect(_on_peer_joined_room)
	HolonetNet.peer_left_room.connect(_on_peer_left_room)
	HolonetNet.peer_state_received.connect(_on_peer_state_received)
	HolonetNet.peer_combat_received.connect(_on_peer_combat_received)
	HolonetNet.peer_appearance_received.connect(func(pid: int, app: Dictionary, kid: String) -> void:
		if _remote_heroes.has(pid):
			_remote_heroes[pid].apply_appearance(app, kid)
			CurvedWorldHelper.apply_recursive(_remote_heroes[pid]))
	HolonetNet.local_revived.connect(_on_local_revived)
	HolonetNet.world_item_spawned.connect(_spawn_world_pickup)
	HolonetNet.world_item_claimed.connect(func(pickup_id: String, claimer_peer_id: int, item_data: Dictionary) -> void:
		_remove_world_pickup(pickup_id)
		if multiplayer.has_multiplayer_peer() and claimer_peer_id == multiplayer.get_unique_id() and _hero != null:
			var picked_net: Dictionary = _hero.pickup_world_item(item_data)
			var lp_net: String = "[Loaned] " if bool(picked_net.get("loaner", false)) else ""
			GameEvents.toast_message.emit("Picked up %s'%s'" % [lp_net, str(picked_net.get("name", "Gear"))]))
	for pid in HolonetNet.current_room_peers.keys():
		_on_peer_joined_room(int(pid), HolonetNet.current_room_peers[pid])
	for oid in HolonetNet.current_moved_objects.keys():
		var mo: Dictionary = HolonetNet.current_moved_objects[oid]
		_on_remote_object_transform(int(mo.get("peer_id", 0)), str(oid), mo.get("pos", Vector3.ZERO), mo.get("rot", Quaternion.IDENTITY), mo.get("vel", Vector3.ZERO))


func _on_peer_joined_room(peer_id: int, hero_data: Dictionary) -> void:
	if _remote_heroes.has(peer_id):
		return
	var rh := REMOTE_HERO_SCENE.instantiate() as RemoteHero
	rh.name = "RemoteHero_%d" % peer_id
	rh.position = CITY["coop_spawn"]
	add_child(rh)
	rh.setup(peer_id, hero_data)
	rh.coop = _coop
	CurvedWorldHelper.apply_recursive(rh)
	_remote_heroes[peer_id] = rh


func _on_peer_left_room(peer_id: int) -> void:
	if _remote_heroes.has(peer_id):
		var rh: RemoteHero = _remote_heroes[peer_id]
		_remote_heroes.erase(peer_id)
		rh.queue_free()


func _on_peer_state_received(peer_id: int, pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, blocking: bool, downed: bool, hp: float, place: String, lean: float) -> void:
	if _remote_heroes.has(peer_id):
		_remote_heroes[peer_id].apply_net_state(pos, yaw, pitch, loco, weap, ignited, blocking, downed, hp, place, lean)


func _on_peer_combat_received(peer_id: int, action_name: StringName, _origin: Vector3, _dir: Vector3) -> void:
	if _remote_heroes.has(peer_id):
		_remote_heroes[peer_id].play_remote_combat(action_name)


func _on_local_revived() -> void:
	if _hero != null:
		_hero.revive_from_downed()


func _update_mission_beacon() -> void:
	if _mission_beacon_3d == null or _hero == null or _hero.stats == null:
		return
	if _in_orbit_view:
		_mission_beacon_3d.visible = false
		if _hud != null:
			_hud.set_mission_waypoint(false)
		return
	var target_pos := Vector3.ZERO
	var show_b: bool = false
	var st: HeroStats = _hero.stats
	var mission_table_pos: Vector3 = CITY["mission_table"]
	# Only the tracked mission; without one, or with its reward waiting, the Mission Table
	if st.active_missions.is_empty() or bool(st.active_missions[0].get("ready_to_claim", false)):
		target_pos = mission_table_pos
		show_b = _current_system_planet == "kessara"
	else:
		var t: Dictionary = _mission_dir.target_for(st.active_missions[0])
		if str(t.get("planet", "")) == _current_system_planet:
			target_pos = t["pos"]
			show_b = not bool(t.get("group", false))
	_mission_beacon_3d.visible = show_b and not _intro_cutscene.is_playing()  # not in the middle of a scene
	if _hud != null:
		_hud.set_mission_waypoint(show_b and Vector2(_hero.global_position.x - _on_observer_side(target_pos).x, _hero.global_position.z - _on_observer_side(target_pos).z).length() > 12.0, _on_observer_side(target_pos) + Vector3.UP * 2.0)
	if show_b:
		target_pos = _on_observer_side(target_pos)
		_mission_beacon_3d.global_position = Vector3(target_pos.x, target_pos.y + MISSION_BEAM_HEIGHT * 0.5 - 4.0, target_pos.z)
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			# Grows with the distance, so it stays a clear line on the horizon, and gets out of the way close by
			var dist: float = Vector2(cam.global_position.x - target_pos.x, cam.global_position.z - target_pos.z).length()
			var width: float = clampf(dist * 0.017, 0.5, 14.0)
			_mission_beacon_3d.scale = Vector3(width, 1.0, width)
			((_mission_beacon_3d.mesh as CylinderMesh).material as ShaderMaterial).set_shader_parameter("strength", smoothstep(6.0, 40.0, dist) * 0.7 + 0.15)


func _gather_mission_map_markers() -> Array:
	var out: Array = []
	if _hero == null or _hero.stats == null:
		return out
	var st: HeroStats = _hero.stats
	var ready_id: String = ""
	var tracked: String = MissionManager.tracked_id(st)
	for am_var in st.active_missions:
		var am: Dictionary = am_var
		if bool(am.get("ready_to_claim", false)):
			ready_id = ready_id if ready_id != "" else str(am["mission_id"])
			continue
		var t: Dictionary = _mission_dir.target_for(am)
		if t.has("planet"):
			var wp: Vector3 = t["pos"]
			var half: float = KessaraTerrainBuilder.WRAP_HALF
			out.append({
				"planet": str(t["planet"]),
				"pos": Vector2(wrapf(wp.x, -half, half), wrapf(wp.z, -half, half)),
				"label": str(am.get("title", "Mission")),
				"desc": str(am["steps"][MissionManager.current_step(am)].get("label", "Objective")),
				"kind": "objective",
				"id": str(am["mission_id"]),
				"tracked": str(am["mission_id"]) == tracked,
			})
	if ready_id != "" and _current_system_planet == "kessara":
		out.append({
			"planet": "kessara",
			"pos": Vector2(CITY["mission_table"].x, CITY["mission_table"].z),
			"label": "Collect Reward",
			"desc": "Return to the Mission Table to collect your reward.",
			"kind": "ready",
			"id": ready_id,
			"tracked": ready_id == tracked,
		})
	out.append_array(_wrecks.map_markers())
	out.append_array(_jawas.map_markers())
	out.append_array(KessaraCamps.map_markers(st))
	return out

