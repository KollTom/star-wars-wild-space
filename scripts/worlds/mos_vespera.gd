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

const PAD_TERMINAL_POS := Vector3(18.5, 0.9, 9.0)
const PAD_SHIP_POS := Vector3(26.0, 0.10, 10.5)
const ORBIT_ALT_START: float = 110.0
const ORBIT_ALT_FULL: float = 440.0
const ORBIT_CENTER_Y: float = 600.0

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
var _stylized_shader: Shader
var _holo_shader: Shader
var _remote_heroes: Dictionary[int, RemoteHero] = {}
var _comms_voice: CommsVoice
var _studio: BlueprintStudio
var _workbench: FabricationWorkbench
var _selected_ship_id: String = "yt1300"
var _ship_station_near: String = ""
var _near_pickup_node: WorldItemPickup
var _hero_aboard_ship: bool = false
var _player_mode: String = "foot"  # "foot" | "pilot" | "turret"
var _world_pickups: Dictionary[String, WorldItemPickup] = {}
var _active_turret_idx: int = -1
var _current_system_planet: String = "kessara"
var _jumping: bool = false

# Sky / Atmosphere / Orbit elements
var _sky_mat: ProceduralSkyMaterial
var _world_env: Environment
var _sun_light: DirectionalLight3D
var _surface_group: Node3D
var _orbit_group: Node3D
var _stars_mesh: MultiMeshInstance3D
var _distant_planet_mesh: MeshInstance3D
var _distant_planet_atmo: MeshInstance3D
var _sky_top_day := Color(0.24, 0.21, 0.42)
var _sky_hor_day := Color(0.92, 0.58, 0.36)
var _sky_gnd_day := Color(0.62, 0.34, 0.22)
var _sky_space := Color(0.012, 0.016, 0.030)


func _ready() -> void:
	_stylized_shader = load("res://assets/shaders/stylized_pbr.gdshader") as Shader
	_holo_shader = load("res://assets/shaders/hologram_crt.gdshader") as Shader

	_surface_group = Node3D.new()
	_surface_group.name = "KessaraSurface"
	add_child(_surface_group)

	_orbit_group = Node3D.new()
	_orbit_group.name = "OrbitalLayer"
	add_child(_orbit_group)

	_setup_lighting_and_sky()
	_build_ground_and_outposts()
	_place_architecture_and_props()
	_place_cantina_holos()
	_spawn_salvage_crates()
	_spawn_npcs_and_enemies()
	_build_orbital_layer()
	_spawn_player_and_hud()
	_place_workbench_and_studio()
	_setup_shipyard_pad()
	_wire_coop_networking()
	GameEvents.item_drop_requested.connect(_on_local_item_drop_requested)

	AudioDirector.play_ambience("mos_vespera_ambience", -9.0)


func _setup_lighting_and_sky() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "TwinSunKey"
	_sun_light.rotation_degrees = Vector3(-30.0, -40.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.78, 0.52)
	_sun_light.light_energy = 1.85
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun_light.directional_shadow_max_distance = 140.0
	_sun_light.shadow_bias = 0.04
	_sun_light.shadow_normal_bias = 1.4
	add_child(_sun_light)

	var fill := DirectionalLight3D.new()
	fill.name = "CanyonBounceFill"
	fill.rotation_degrees = Vector3(-18.0, 142.0, 0.0)
	fill.light_color = Color(0.56, 0.52, 0.82)
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	add_child(fill)

	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = _sky_top_day
	_sky_mat.sky_horizon_color = _sky_hor_day
	_sky_mat.ground_horizon_color = _sky_gnd_day
	_sky_mat.ground_bottom_color = Color(0.26, 0.16, 0.12)
	_sky_mat.sun_angle_max = 18.0
	_sky_mat.sun_curve = 0.14

	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_world_env = Environment.new()
	_world_env.background_mode = Environment.BG_SKY
	_world_env.sky = sky
	_world_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_world_env.ambient_light_energy = 0.52
	_world_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_world_env.tonemap_exposure = 0.84
	_world_env.fog_enabled = true
	_world_env.fog_light_color = Color(0.84, 0.52, 0.34)
	_world_env.fog_density = 0.0046
	_world_env.fog_sky_affect = 0.22
	_world_env.glow_enabled = true
	_world_env.glow_intensity = 0.48
	_world_env.glow_bloom = 0.06
	_world_env.glow_hdr_threshold = 1.38

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _world_env
	add_child(we)

	_make_moon(Vector3(-42.0, 44.0, -140.0), 14.5, Color(0.95, 0.90, 0.82))
	_make_moon(Vector3(-18.0, 56.0, -152.0), 7.2, Color(0.92, 0.80, 0.68))


func _make_moon(pos: Vector3, radius: float, col: Color) -> void:
	var m := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = radius
	sp.height = radius * 2.0
	sp.radial_segments = 20
	sp.rings = 10
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.95
	sp.material = mat
	m.mesh = sp
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface_group.add_child(m)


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
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	(parent if parent != null else _surface_group).add_child(sb)
	return sb


func _build_ground_and_outposts() -> void:
	var sand_mat := _make_stylized_mat(Color(0.76, 0.56, 0.39), Color(0.62, 0.42, 0.28), 0.92, 0.0, 0.85)
	var paver_mat := _make_stylized_mat(Color(0.68, 0.53, 0.38), Color(0.54, 0.38, 0.26), 0.88, 0.0, 2.2)
	var mesa_mat := _make_stylized_mat(Color(0.66, 0.35, 0.23), Color(0.78, 0.46, 0.29), 0.94, 0.0, 0.55)
	var pad_mat := _make_stylized_mat(Color(0.32, 0.34, 0.37), Color(0.46, 0.44, 0.40), 0.72, 0.35, 1.8)
	var trim_mat := _make_stylized_mat(Color(0.72, 0.50, 0.22), Color(0.48, 0.34, 0.16), 0.58, 0.45, 2.0)

	# Expansive 1600m x 1600m desert basin so you can fly to other destinations on Kessara!
	_add_solid_box(Vector3(1600.0, 2.0, 1600.0), Vector3(0.0, -1.0, -60.0), sand_mat)
	# Mos Vespera plaza paving
	_add_solid_box(Vector3(34.0, 0.16, 30.0), Vector3(0.0, -0.02, 2.0), paver_mat)
	_add_solid_box(Vector3(12.0, 0.35, 5.2), Vector3(17.5, -0.10, -3.5), paver_mat)
	# Skirmish courtyard cover + grapple pillars
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(-5.0, 0.675, -26.0), mesa_mat)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(5.0, 0.675, -28.0), mesa_mat)
	_add_solid_box(Vector3(3.4, 1.6, 1.4), Vector3(0.0, 0.8, -32.0), mesa_mat)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(-11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)
	# Encircling canyon mesas
	_add_solid_box(Vector3(44.0, 22.0, 16.0), Vector3(-34.0, 10.0, -64.0), mesa_mat, Vector3(0, 22, 0))
	_add_solid_box(Vector3(52.0, 26.0, 18.0), Vector3(24.0, 12.0, -72.0), mesa_mat, Vector3(0, -18, 0))
	_add_solid_box(Vector3(20.0, 18.0, 62.0), Vector3(-48.0, 8.0, -16.0), mesa_mat, Vector3(0, 6, 0))
	_add_solid_box(Vector3(20.0, 18.0, 62.0), Vector3(52.0, 8.0, -18.0), mesa_mat, Vector3(0, -6, 0))

	# Dedicated Octagonal Shipyard Pad at (26.0, 0.0, 10.5)
	_add_solid_box(Vector3(10.0, 0.24, 3.8), Vector3(17.5, -0.05, 9.6), pad_mat)
	var pad_body := StaticBody3D.new()
	pad_body.name = "ShipyardOctPad"
	pad_body.position = Vector3(26.0, -0.15, 10.5)
	pad_body.collision_layer = 1 << 0
	pad_body.collision_mask = 0
	var pad_cyl := CylinderMesh.new()
	pad_cyl.top_radius = 10.5
	pad_cyl.bottom_radius = 11.4
	pad_cyl.height = 0.5
	pad_cyl.radial_segments = 8
	var pad_mi := MeshInstance3D.new()
	pad_mi.mesh = pad_cyl
	pad_mi.material_override = pad_mat
	pad_body.add_child(pad_mi)
	var pad_col := CollisionShape3D.new()
	var pad_cs := CylinderShape3D.new()
	pad_cs.radius = 10.8
	pad_cs.height = 0.5
	pad_col.shape = pad_cs
	pad_body.add_child(pad_col)
	var ring_mi := MeshInstance3D.new()
	var ring_cyl := CylinderMesh.new()
	ring_cyl.top_radius = 9.4
	ring_cyl.bottom_radius = 9.4
	ring_cyl.height = 0.54
	ring_cyl.radial_segments = 8
	ring_mi.mesh = ring_cyl
	ring_mi.material_override = trim_mat
	ring_mi.scale = Vector3(0.96, 1.0, 0.96)
	pad_body.add_child(ring_mi)
	_surface_group.add_child(pad_body)

	# --- FLYABLE OUTPOST 1: Crimson Mesa Outpost (-220, 14, -260) ---
	var mesa_outpost := Node3D.new()
	mesa_outpost.name = "CrimsonMesaOutpost"
	mesa_outpost.position = Vector3(-220.0, 0.0, -260.0)
	_surface_group.add_child(mesa_outpost)
	_add_solid_box(Vector3(44.0, 14.0, 44.0), Vector3(0.0, 7.0, 0.0), mesa_mat, Vector3.ZERO, false, mesa_outpost)
	_add_solid_box(Vector3(24.0, 0.25, 24.0), Vector3(0.0, 14.12, 0.0), pad_mat, Vector3.ZERO, false, mesa_outpost)
	_spawn_landing_beacon(mesa_outpost, Vector3(11.0, 14.2, 11.0), Color(0.95, 0.66, 0.24))
	_place_glb("res://assets/models/worlds/mos_vespera/moisture_vaporator.glb", Vector3(-16.0, 14.0, -14.0), 30.0, Vector3.ONE, true, true, mesa_outpost)
	for c_off in [Vector3(-12.0, 14.0, 12.0), Vector3(-14.0, 14.0, 8.0)]:
		var sc := SalvageCrate.new()
		sc.position = c_off
		sc.crate_label = "mesa cache"
		sc.loot_tier = 1
		mesa_outpost.add_child(sc)
	for r_off in [Vector3(-15.0, 14.1, -6.0), Vector3(14.0, 14.1, -12.0)]:
		var r := NPC_SCENE.instantiate() as FrontierNPC
		r.role = FrontierNPC.Role.RAIDER_ENEMY
		r.display_name = "Mesa Raider"
		r.position = r_off
		mesa_outpost.add_child(r)

	# --- FLYABLE OUTPOST 2: Twin-Spire Dune Oasis (260, 6, -240) ---
	var oasis_outpost := Node3D.new()
	oasis_outpost.name = "DuneOasisOutpost"
	oasis_outpost.position = Vector3(260.0, 0.0, -240.0)
	_surface_group.add_child(oasis_outpost)
	_add_solid_box(Vector3(46.0, 6.0, 46.0), Vector3(0.0, 3.0, 0.0), sand_mat, Vector3.ZERO, false, oasis_outpost)
	_add_solid_box(Vector3(24.0, 0.25, 24.0), Vector3(0.0, 6.12, 0.0), pad_mat, Vector3.ZERO, false, oasis_outpost)
	_spawn_landing_beacon(oasis_outpost, Vector3(-11.0, 6.2, 11.0), Color(0.28, 0.86, 1.0))
	_place_glb("res://assets/models/worlds/mos_vespera/sandstone_dome_house.glb", Vector3(15.0, 6.0, -13.0), -110.0, Vector3.ONE, true, true, oasis_outpost)
	_place_glb("res://assets/models/worlds/mos_vespera/canyon_arch_and_mesas.glb", Vector3(-16.0, 6.0, -16.0), 40.0, Vector3(0.9, 0.9, 0.9), true, true, oasis_outpost)
	for c_off in [Vector3(12.0, 6.0, 12.0), Vector3(15.0, 6.0, 7.5)]:
		var sc2 := SalvageCrate.new()
		sc2.position = c_off
		sc2.crate_label = "oasis supply"
		sc2.loot_tier = 1
		oasis_outpost.add_child(sc2)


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
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = col
	sm.material = omat
	orb.mesh = sm
	orb.position = pos + Vector3(0, 9.4, 0)
	parent.add_child(orb)

	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 9.4, 0)
	l.light_color = col
	l.light_energy = 2.8
	l.omni_range = 32.0
	l.shadow_enabled = false
	parent.add_child(l)


func _place_glb(res_path: String, pos: Vector3, yaw_deg: float = 0.0, scale_v: Vector3 = Vector3.ONE, with_collision: bool = true, tint_meshes: bool = false, parent: Node = null) -> Node3D:
	var ps := load(res_path) as PackedScene
	if ps == null:
		push_warning("mos_vespera: missing asset " + res_path)
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = scale_v
	(parent if parent != null else _surface_group).add_child(inst)
	if with_collision:
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				mi.create_trimesh_collision()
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
	_place_glb(BASE + "mos_cantina.glb", Vector3(-13.5, 0.0, 1.5), -90.0, Vector3.ONE, true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(-11.5, 0.0, 14.0), -130.0, Vector3(1.1, 1.05, 1.1), true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(11.0, 0.0, 12.5), 145.0, Vector3(0.95, 0.95, 0.95), true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(12.5, 0.0, -10.5), 85.0, Vector3(1.0, 1.0, 1.0), true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(-13.0, 0.0, -10.0), -55.0, Vector3(0.92, 0.92, 0.92), true, true)
	_place_glb(BASE + "landing_pad_and_freighter.glb", Vector3(28.5, 0.0, -3.5), 115.0, Vector3.ONE, true, true)
	_place_glb(BASE + "canyon_arch_and_mesas.glb", Vector3(0.0, 0.0, -16.5), 0.0, Vector3.ONE, true, true)
	_place_glb(BASE + "market_stall.glb", Vector3(5.2, 0.0, 6.2), 140.0, Vector3.ONE, true, true)
	_place_glb(BASE + "market_stall.glb", Vector3(7.4, 0.0, 1.6), 96.0, Vector3.ONE, true, true)
	_place_glb(BASE + "market_stall.glb", Vector3(-5.8, 0.0, 9.8), -38.0, Vector3.ONE, true, true)
	_place_glb(BASE + "moisture_vaporator.glb", Vector3(8.5, 0.0, -12.0), 25.0, Vector3.ONE, true, true)
	_place_glb(BASE + "moisture_vaporator.glb", Vector3(-17.5, 0.0, -24.0), -40.0, Vector3.ONE, true, true)

	for lpos in [
		Vector3(-6.4, 0.0, -4.8), Vector3(-6.4, 0.0, 6.2), Vector3(4.2, 0.0, -3.8),
		Vector3(14.0, 0.0, -5.8), Vector3(-3.8, 0.0, -13.2), Vector3(3.8, 0.0, -13.2),
	]:
		_place_glb(BASE + "street_lantern.glb", lpos, 0.0, Vector3.ONE, false, true)
		var l := OmniLight3D.new()
		l.position = lpos + Vector3(0.0, 3.15, -0.5)
		l.light_color = Color(1.0, 0.68, 0.30)
		l.light_energy = 1.9
		l.omni_range = 10.5
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		_surface_group.add_child(l)


func _place_cantina_holos() -> void:
	var cl := OmniLight3D.new()
	cl.position = Vector3(-13.5, 4.2, 1.5)
	cl.light_color = Color(1.0, 0.72, 0.36)
	cl.light_energy = 3.2
	cl.omni_range = 16.0
	cl.shadow_enabled = false
	_surface_group.add_child(cl)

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
	holo_sabacc.position = Vector3(-12.3, 1.25, 5.1)
	holo_sabacc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface_group.add_child(holo_sabacc)

	var bounty_holo := MeshInstance3D.new()
	var pyr := PrismMesh.new()
	pyr.size = Vector3(0.55, 0.62, 0.55)
	var bm := ShaderMaterial.new()
	bm.shader = _holo_shader
	bm.set_shader_parameter("holo_color", Vector3(1.0, 0.70, 0.24))
	pyr.material = bm
	bounty_holo.mesh = pyr
	bounty_holo.position = Vector3(-10.7, 1.48, -2.7)
	bounty_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface_group.add_child(bounty_holo)

	_cantina_music = AudioStreamPlayer3D.new()
	_cantina_music.bus = &"Music"
	_cantina_music.stream = AudioDirector.get_stream("cantina_groove")
	_cantina_music.position = Vector3(-13.5, 2.0, 1.5)
	_cantina_music.unit_size = 5.5
	_cantina_music.max_distance = 24.0
	_cantina_music.volume_db = -4.0
	_surface_group.add_child(_cantina_music)
	if _cantina_music.stream != null:
		_cantina_music.play()


func _spawn_salvage_crates() -> void:
	for info in [
		[Vector3(6.8, 0.0, 8.6), "bazaar crate", 0],
		[Vector3(-7.6, 0.0, -21.0), "canyon supply", 0],
		[Vector3(9.4, 0.0, -24.5), "imperial cache", 1],
		[Vector3(16.8, 0.0, -1.2), "docking crate", 1],
	]:
		var sc := SalvageCrate.new()
		sc.position = info[0]
		sc.crate_label = info[1]
		sc.loot_tier = int(info[2])
		_surface_group.add_child(sc)


func _spawn_npcs_and_enemies() -> void:
	var c1 := NPC_SCENE.instantiate() as FrontierNPC
	c1.role = FrontierNPC.Role.CITIZEN_PATROL
	c1.display_name = "Moisture Trader"
	c1.position = Vector3(2.5, 0.05, 3.0)
	c1.patrol_offsets = [Vector3.ZERO, Vector3(-5.0, 0, -2.0), Vector3(-4.0, 0, 5.0), Vector3(1.5, 0, 6.0)]
	_surface_group.add_child(c1)

	for info in [
		[Vector3(-17.4, 0.05, 1.5), 90.0, "Cantina Barkeep"],
		[Vector3(-12.2, 0.05, -0.8), 180.0, "Bounty Scout"],
		[Vector3(-14.6, 0.05, 4.6), 45.0, "Corellian Gambler"],
	]:
		var p := NPC_SCENE.instantiate() as FrontierNPC
		p.role = FrontierNPC.Role.CANTINA_PATRON
		p.display_name = info[2]
		p.position = info[0]
		p.rotation_degrees = Vector3(0.0, info[1], 0.0)
		_surface_group.add_child(p)

	var gonk := NPC_SCENE.instantiate() as FrontierNPC
	gonk.role = FrontierNPC.Role.GONK_DROID
	gonk.display_name = "GNK-7"
	gonk.position = Vector3(1.2, 0.05, -2.4)
	gonk.patrol_offsets = [Vector3.ZERO, Vector3(6.5, 0, -1.0), Vector3(6.0, 0, -5.5), Vector3(-1.5, 0, -4.5)]
	_surface_group.add_child(gonk)

	for rpos in [Vector3(-4.8, 0.05, -24.5), Vector3(5.2, 0.05, -26.2)]:
		var r := NPC_SCENE.instantiate() as FrontierNPC
		r.role = FrontierNPC.Role.RAIDER_ENEMY
		r.display_name = "Canyon Raider"
		r.position = rpos
		r.fire_interval = 2.5
		_surface_group.add_child(r)

	for tpos in [Vector3(-8.5, 0.05, -28.0), Vector3(8.5, 0.05, -29.5)]:
		var t := NPC_SCENE.instantiate() as FrontierNPC
		t.role = FrontierNPC.Role.TRAINING_TURRET
		t.display_name = "Sentry Turret"
		t.position = tpos
		t.fire_interval = 2.2
		t.aggro_range = 28.0
		_surface_group.add_child(t)


func _build_orbital_layer() -> void:
	# Overhead real space layer seamlessly reachable by climbing above Kessara!
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.32, 0.28, 0.26)
	rock_mat.roughness = 0.94

	for i in 24:
		var s: float = rng.randf_range(4.0, 12.0)
		var body := StaticBody3D.new()
		body.name = "OrbitAsteroid_%d" % i
		body.collision_layer = 1 << 0
		body.collision_mask = 0
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(105.0, 340.0)
		body.position = Vector3(cos(ang) * dist, ORBIT_CENTER_Y + rng.randf_range(-55.0, 120.0), sin(ang) * dist - 140.0)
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
		sm.material = rock_mat
		rock.mesh = sm
		rock.scale = Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.15), rng.randf_range(0.7, 1.3))
		body.add_child(rock)
		_orbit_group.add_child(body)

	# Starfield dome centered overhead (follows observer cleanly in _process!)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 360
	var star_m := BoxMesh.new()
	star_m.size = Vector3(2.4, 2.4, 2.4)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.95, 0.96, 1.0)
	star_m.material = smat
	mm.mesh = star_m
	for i in 360:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(), dir * rng.randf_range(850.0, 1250.0)))
	_stars_mesh = MultiMeshInstance3D.new()
	_stars_mesh.multimesh = mm
	_stars_mesh.visible = false
	_orbit_group.add_child(_stars_mesh)

	# Distant planet backdrop (hidden on Kessara so you see the REAL terrain below; shown in Ignis/Virelia orbit!)
	_distant_planet_mesh = MeshInstance3D.new()
	var psp := SphereMesh.new()
	psp.radius = 280.0
	psp.height = 560.0
	psp.radial_segments = 32
	psp.rings = 16
	psp.material = StandardMaterial3D.new()
	_distant_planet_mesh.mesh = psp
	_distant_planet_mesh.position = Vector3(-160.0, ORBIT_CENTER_Y - 190.0, -680.0)
	_distant_planet_mesh.visible = false
	_orbit_group.add_child(_distant_planet_mesh)

	_distant_planet_atmo = MeshInstance3D.new()
	var asp := SphereMesh.new()
	asp.radius = 294.0
	asp.height = 588.0
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	amat.cull_mode = BaseMaterial3D.CULL_FRONT
	asp.material = amat
	_distant_planet_atmo.mesh = asp
	_distant_planet_atmo.position = _distant_planet_mesh.position
	_distant_planet_atmo.visible = false
	_orbit_group.add_child(_distant_planet_atmo)


func _spawn_player_and_hud() -> void:
	_hero = HERO_SCENE.instantiate() as HeroController
	_hero.name = "Hero"
	_hero.add_to_group("player")
	_hero.position = Vector3(0.0, 0.15, 7.5)
	add_child(_hero)
	if not HolonetNet.active_hero.is_empty():
		_hero.apply_hero_profile(HolonetNet.active_hero)

	_comms_voice = CommsVoice.new()
	_comms_voice.name = "CommsVoice"
	add_child(_comms_voice)

	_hud = HUD_SCENE.instantiate() as WildSpaceHUD
	_hud.name = "HUD"
	add_child(_hud)
	_hud.set_hero(_hero)

	_flight_hud = FLIGHT_HUD_SCENE.instantiate() as FlightHUD
	_flight_hud.name = "FlightHUD"
	_flight_hud.visible = false
	_flight_hud.jump_planet_requested.connect(_on_hyperspace_jump)
	_flight_hud.main_menu_requested.connect(func() -> void:
		get_tree().paused = false
		if HolonetNet != null:
			HolonetNet.disconnect_session()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
	add_child(_flight_hud)

	if HolonetNet.is_online_coop():
		GameEvents.session_info_changed.emit("Co-op", HolonetNet.current_room_code, HolonetNet.current_room_peers.size() + 1)
	else:
		GameEvents.session_info_changed.emit("Offline", "", 1)


func _place_workbench_and_studio() -> void:
	_workbench = WORKBENCH_SCENE.instantiate() as FabricationWorkbench
	_workbench.name = "FabricationWorkbench"
	_workbench.position = Vector3(3.6, 0.0, 2.2)
	_workbench.rotation_degrees = Vector3(0.0, -52.0, 0.0)
	_workbench.open_studio_requested.connect(func() -> void: _open_studio(true))
	_surface_group.add_child(_workbench)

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

	# Shipyard Terminal kiosk beside octagonal pad walkway
	var term := StaticBody3D.new()
	term.name = "ShipyardTerminal"
	term.position = Vector3(18.5, 0.0, 9.0)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 1.6, 0.6)
	col.shape = bs
	col.position = Vector3(0, 0.8, 0)
	term.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.85, 1.55, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.28)
	mat.metallic = 0.65
	bm.material = mat
	mi.mesh = bm
	mi.position = Vector3(0, 0.78, 0)
	term.add_child(mi)
	var scr := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.62, 0.42, 0.06)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.28, 0.84, 1.0)
	sm.material = smat
	scr.mesh = sm
	scr.position = Vector3(0, 1.15, 0.26)
	term.add_child(scr)
	_surface_group.add_child(term)

	# Spawn LIVE seamless SixDofShip on the pad!
	_active_ship = SHIP_SCENE.instantiate() as SixDofShip
	_active_ship.name = "ActivePlayerShip"
	_active_ship.ship_destroyed.connect(_on_ship_destroyed)
	add_child(_active_ship)
	_flight_hud.bind_ship(_active_ship)
	_spawn_active_ship(_selected_ship_id)

	# Orbital TIE Squadron patrolling overhead (reachable seamlessly!)
	for i in 4:
		var tie := AIStarfighter.new()
		tie.name = "TIE_%d" % i
		tie.orbit_radius = 110.0 + float(i) * 28.0
		tie.orbit_height = ORBIT_CENTER_Y + (-18.0 + float(i) * 14.0)
		tie.position = Vector3(cos(i * 1.5) * 120.0, tie.orbit_height, -120.0 + sin(i * 1.5) * 120.0)
		_orbit_group.add_child(tie)
		tie.set_target(_active_ship, self)


func _spawn_active_ship(ship_id: String) -> void:
	var chosen_spec: Dictionary = ShipCatalog.get_spec(ship_id)
	if ship_id.begins_with("custom:") and HolonetNet != null:
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if "custom:" + str(d.get("blueprint_id", "")) == ship_id:
				chosen_spec = ShipCatalog.from_custom_blueprint(d)
				break
	_active_ship.load_ship_spec(chosen_spec)
	_active_ship.is_landed = true
	_active_ship.pilot_active = false
	_active_ship.velocity = Vector3.ZERO
	_active_ship.throttle = 0.0
	_active_ship.rotation_degrees = Vector3(0.0, 125.0, 0.0)
	_active_ship.global_position = Vector3(PAD_SHIP_POS.x, PAD_SHIP_POS.y + _active_ship.bottom_offset + 0.02, PAD_SHIP_POS.z)


func _on_ship_destroyed() -> void:
	GameEvents.toast_message.emit("Ship destroyed — recovered at Mos Vespera Shipyard")
	get_tree().create_timer(1.6).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		if _player_mode != "foot":
			if _player_mode == "turret" and _active_turret_idx >= 0 and _active_turret_idx < _active_ship.turrets.size():
				_active_ship.turrets[_active_turret_idx].set_active(false)
			_player_mode = "foot"
			_active_turret_idx = -1
			_hero.visible = true
			_hero.set_physics_process(true)
			_hero.studio_open = false
			_hero.sync_camera_preference()
			_flight_hud.visible = false
			_flight_hud.set_camera_override(null)
			_hud.visible = true
		_current_system_planet = "kessara"
		_surface_group.visible = true
		_distant_planet_mesh.visible = false
		_distant_planet_atmo.visible = false
		_hero_aboard_ship = false
		_spawn_active_ship(_selected_ship_id)
		_hero.global_position = Vector3(17.5, 0.25, 10.5)
		_hero.velocity = Vector3.ZERO
		if not DisplayServer.get_name().begins_with("headless"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)


func _cycle_pad_ship() -> void:
	if _active_ship == null or not _active_ship.is_landed or _active_ship.global_position.distance_to(PAD_SHIP_POS) > 20.0:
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
	_selected_ship_id = cycle_ids[(cur_idx + 1) % cycle_ids.size()] if not cycle_ids.is_empty() else "yt1300"
	if _hero != null:
		_hero.equipped_ship_id = _selected_ship_id
		_hero.commit_hero_progress()
	if HolonetNet != null:
		HolonetNet.active_hero["equipped_ship"] = _selected_ship_id
	_spawn_active_ship(_selected_ship_id)
	var spec: Dictionary = _active_ship.ship_spec
	GameEvents.toast_message.emit("Docked ship: %s (%s)" % [str(spec.get("name", "Ship")), str(spec.get("class_label", "Vessel"))])


func _enter_pilot_mode() -> void:
	_player_mode = "pilot"
	_active_turret_idx = -1
	_hero.visible = false
	_hero.set_physics_process(false)
	_hero.studio_open = true
	_hud.visible = false
	_flight_hud.visible = true
	_flight_hud.set_camera_override(null)
	_flight_hud.set_seat_mode(false)
	_active_ship.enter_pilot_seat()


func _enter_turret_mode(idx: int) -> void:
	if idx < 0 or idx >= _active_ship.turrets.size():
		return
	_player_mode = "turret"
	_active_turret_idx = idx
	_hero.visible = false
	_hero.set_physics_process(false)
	_hero.studio_open = true
	_hud.visible = false
	_flight_hud.visible = true
	var ts: ShipTurretStation = _active_ship.turrets[idx]
	ts.set_active(true)
	_flight_hud.set_camera_override(ts.get_camera())
	_flight_hud.set_seat_mode(true, ts.seat_label)
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_seat_to_foot() -> void:
	if _player_mode == "turret":
		if _active_turret_idx >= 0 and _active_turret_idx < _active_ship.turrets.size():
			_active_ship.turrets[_active_turret_idx].set_active(false)
		_active_turret_idx = -1
		_hero.global_position = _active_ship.global_transform * Vector3(0.0, 0.48, -1.2)
		_hero_aboard_ship = bool(_active_ship.ship_spec.get("walkable", false))
	elif _player_mode == "pilot":
		var res: Dictionary = _active_ship.exit_pilot_seat()
		if not bool(res["ok"]):
			GameEvents.toast_message.emit(str(res["reason"]))
			return
		_hero.global_position = res["exit_pos"]
		_hero.velocity = Vector3.ZERO
		_hero_aboard_ship = bool(_active_ship.ship_spec.get("walkable", false))
	_player_mode = "foot"
	_hero.visible = true
	_hero.set_physics_process(true)
	_hero.studio_open = false
	_hero.sync_camera_preference()
	_flight_hud.visible = false
	_flight_hud.set_camera_override(null)
	_hud.visible = true
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_hyperspace_jump(planet_id: String) -> void:
	if _jumping:
		return
	_jumping = true
	if _flight_hud != null:
		_flight_hud.play_hyperspace_effect(2.2)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		_current_system_planet = planet_id if PLANET_THEMES.has(planet_id) else "kessara"
		var is_kessara: bool = (_current_system_planet == "kessara")
		_surface_group.visible = is_kessara
		_distant_planet_mesh.visible = not is_kessara
		_distant_planet_atmo.visible = not is_kessara
		if not is_kessara:
			var t: Dictionary = PLANET_THEMES[_current_system_planet]
			(_distant_planet_mesh.mesh.material as StandardMaterial3D).albedo_color = t["color"]
			var acol: Color = t["atmo"]
			(_distant_planet_atmo.mesh.material as StandardMaterial3D).albedo_color = Color(acol.r, acol.g, acol.b, 0.28)
			_active_ship.is_landed = false
			_active_ship.global_position = Vector3(0.0, ORBIT_CENTER_Y, 0.0)
			_active_ship.velocity = Vector3.ZERO
		GameEvents.toast_message.emit("Arrived in %s orbit" % str(PLANET_THEMES[_current_system_planet]["name"])))
	get_tree().create_timer(2.25).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_jumping = false)


func _physics_process(_delta: float) -> void:
	if _hero == null or _active_ship == null or _player_mode != "foot":
		return
	var is_walkable: bool = bool(_active_ship.ship_spec.get("walkable", false))
	if not is_walkable:
		_hero_aboard_ship = false
		return
	if _hero_aboard_ship and _active_ship.last_frame_delta.length_squared() > 0.000001:
		_hero.global_position += _active_ship.last_frame_delta
	var loc: Vector3 = _active_ship.to_local(_hero.global_position)
	var inside_box: bool = absf(loc.x) < 4.1 and loc.y > -0.35 and loc.y < 3.4 and loc.z > -5.9 and loc.z < 5.8
	if _active_ship.is_landed:
		_hero_aboard_ship = inside_box
	elif _hero_aboard_ship:
		# Keep hero safely inside sealed cruising ship cabin so they can walk around mid-flight!
		var clamped := Vector3(clampf(loc.x, -3.45, 3.45), clampf(loc.y, 0.24, 2.2), clampf(loc.z, -5.1, 5.1))
		if clamped != loc:
			_hero.global_position = _active_ship.global_transform * clamped
			if _hero.velocity.y < 0.0 and loc.y <= 0.28:
				_hero.velocity.y = 0.0


func _process(_delta: float) -> void:
	if _hero == null or _active_ship == null:
		return

	# Seamless atmosphere <-> space sky & fog blending based on real observer altitude!
	var obs_pos: Vector3 = _active_ship.global_position if _player_mode != "foot" else _hero.global_position
	var alt: float = maxf(0.0, obs_pos.y)
	var space_blend: float = 1.0 if _current_system_planet != "kessara" else smoothstep(ORBIT_ALT_START, ORBIT_ALT_FULL, alt)
	_sky_mat.sky_top_color = _sky_top_day.lerp(_sky_space, space_blend)
	_sky_mat.sky_horizon_color = _sky_hor_day.lerp(_sky_space, space_blend)
	_sky_mat.ground_horizon_color = _sky_gnd_day.lerp(_sky_space, space_blend)
	_sky_mat.ground_bottom_color = Color(0.26, 0.16, 0.12).lerp(_sky_space, space_blend)
	_world_env.background_mode = Environment.BG_COLOR if space_blend >= 0.98 else Environment.BG_SKY
	_world_env.background_color = _sky_space
	_world_env.fog_enabled = space_blend < 0.98
	_world_env.fog_density = 0.0046 * (1.0 - space_blend)
	_world_env.fog_light_color = Color(0.84, 0.52, 0.34).lerp(_sky_space, space_blend)
	_stars_mesh.visible = space_blend > 0.12
	_stars_mesh.global_position = obs_pos

	var phase_lbl: String = "%s · Orbit" % str(PLANET_THEMES[_current_system_planet]["name"])
	if _current_system_planet == "kessara":
		if space_blend < 0.25:
			phase_lbl = "Kessara · Landed" if _active_ship.is_landed else "Kessara · Low Flight"
		elif space_blend < 0.85:
			phase_lbl = "Kessara · Upper Atmosphere"
		else:
			phase_lbl = "Kessara · Orbit"
	if _flight_hud != null:
		_flight_hud.set_flight_phase(phase_lbl, _active_ship.is_landed)
	if _hud != null and _player_mode == "foot":
		_hud.set_location_label(phase_lbl if space_blend > 0.35 else "Mos Vespera · Kessara")

	# On-foot diegetic interaction prompts (shipyard terminal & inside-cabin stations!)
	if _player_mode != "foot" or _hero.studio_open:
		if _ship_station_near != "":
			_ship_station_near = ""
			GameEvents.interact_prompt_changed.emit(false, "")
		return

	var next_near: String = ""
	var prompt: String = ""
	var is_walkable: bool = bool(_active_ship.ship_spec.get("walkable", false))
	var loc_h: Vector3 = _active_ship.to_local(_hero.global_position)
	_near_pickup_node = null
	for pnode in get_tree().get_nodes_in_group("world_pickups"):
		var wp := pnode as WorldItemPickup
		if wp != null and _hero.global_position.distance_to(wp.global_position) <= 2.6:
			_near_pickup_node = wp
			next_near = "pickup"
			prompt = "Pick up %s" % str(wp.item_data.get("name", "Gear"))
			break

	if next_near != "":
		pass
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(PAD_TERMINAL_POS) <= 3.0 and _active_ship.is_landed:
		next_near = "terminal"
		prompt = "Cycle ship (%s)" % str(_active_ship.ship_spec.get("name", "Ship"))
	elif is_walkable:
		if loc_h.distance_to(Vector3(0.0, 0.8, -4.3)) <= 2.3:
			next_near = "pilot"
			prompt = "Take pilot seat"
		elif not _active_ship.turrets.is_empty() and loc_h.distance_to(Vector3(0.0, 0.8, 0.0)) <= 2.0:
			next_near = "turret"
			prompt = "Enter %s" % _active_ship.turrets[0].seat_label
		elif loc_h.distance_to(Vector3(2.6, 1.0, -1.6)) <= 2.0:
			next_near = "bacta"
			prompt = "Use bacta healing pod"
		elif loc_h.distance_to(Vector3(2.8, 0.8, 1.8)) <= 2.1:
			next_near = "bench"
			prompt = "Onboard fabrication workbench"
	elif _active_ship.is_landed and _hero.global_position.distance_to(_active_ship.global_position) <= 5.8:
		next_near = "pilot"
		prompt = "Enter %s cockpit" % str(_active_ship.ship_spec.get("name", "Fighter"))

	if next_near != _ship_station_near:
		_ship_station_near = next_near
		GameEvents.interact_prompt_changed.emit(next_near != "", prompt)


func _unhandled_input(event: InputEvent) -> void:
	if _player_mode != "foot":
		if event.is_action_pressed("force_push") and not get_tree().paused:
			_exit_seat_to_foot()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("open_studio"):
		if _studio != null and not _studio.visible:
			_open_studio(false)
	elif event.is_action_pressed("interact") and _ship_station_near != "":
		match _ship_station_near:
			"pickup":
				if _near_pickup_node != null and is_instance_valid(_near_pickup_node):
					if HolonetNet != null and HolonetNet.is_online_coop():
						HolonetNet.claim_world_item(_near_pickup_node.pickup_id)
					else:
						var it: Dictionary = _near_pickup_node.item_data.duplicate(true)
						var pid_rm: String = _near_pickup_node.pickup_id
						_hero.add_item_to_inventory(it)
						GameEvents.toast_message.emit("Picked up '%s'" % str(it.get("name", "Gear")))
						_remove_world_pickup(pid_rm)
						_near_pickup_node = null
			"terminal":
				_cycle_pad_ship()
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


func _on_studio_closed() -> void:
	if _hero != null:
		_hero.studio_open = false
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_studio_fabricate(bp_dict: Dictionary, _stats: Dictionary) -> void:
	if _workbench != null:
		_workbench.play_fabricate_fx(bp_dict)
	if str(bp_dict.get("category", "")) == "ship" and _active_ship != null:
		var custom_id: String = "custom:" + str(bp_dict.get("blueprint_id", ""))
		_selected_ship_id = custom_id
		if _hero != null:
			_hero.equipped_ship_id = custom_id
			_hero.commit_hero_progress()
		if HolonetNet != null:
			HolonetNet.active_hero["equipped_ship"] = custom_id
		_spawn_active_ship(custom_id)
		GameEvents.toast_message.emit("Ship '%s' deployed to Shipyard Pad (east plaza)!" % str(bp_dict.get("name", "Custom Ship")))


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
	_world_pickups[pickup_id] = wp


func _remove_world_pickup(pickup_id: String) -> void:
	if _world_pickups.has(pickup_id):
		var wp: WorldItemPickup = _world_pickups[pickup_id]
		_world_pickups.erase(pickup_id)
		if is_instance_valid(wp):
			wp.queue_free()


func _wire_coop_networking() -> void:
	HolonetNet.peer_joined_room.connect(_on_peer_joined_room)
	HolonetNet.peer_left_room.connect(_on_peer_left_room)
	HolonetNet.peer_state_received.connect(_on_peer_state_received)
	HolonetNet.peer_combat_received.connect(_on_peer_combat_received)
	HolonetNet.local_revived.connect(_on_local_revived)
	HolonetNet.world_item_spawned.connect(_spawn_world_pickup)
	HolonetNet.world_item_claimed.connect(func(pickup_id: String, claimer_peer_id: int, item_data: Dictionary) -> void:
		_remove_world_pickup(pickup_id)
		if multiplayer.has_multiplayer_peer() and claimer_peer_id == multiplayer.get_unique_id() and _hero != null:
			_hero.add_item_to_inventory(item_data)
			GameEvents.toast_message.emit("Picked up '%s'" % str(item_data.get("name", "Gear"))))
	for pid in HolonetNet.current_room_peers.keys():
		_on_peer_joined_room(int(pid), HolonetNet.current_room_peers[pid])


func _on_peer_joined_room(peer_id: int, hero_data: Dictionary) -> void:
	if _remote_heroes.has(peer_id):
		return
	var rh := REMOTE_HERO_SCENE.instantiate() as RemoteHero
	rh.name = "RemoteHero_%d" % peer_id
	rh.position = Vector3(1.8, 0.15, 7.5)
	add_child(rh)
	rh.setup(peer_id, hero_data)
	_remote_heroes[peer_id] = rh


func _on_peer_left_room(peer_id: int) -> void:
	if _remote_heroes.has(peer_id):
		var rh: RemoteHero = _remote_heroes[peer_id]
		_remote_heroes.erase(peer_id)
		rh.queue_free()


func _on_peer_state_received(peer_id: int, pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, blocking: bool, downed: bool, hp: float) -> void:
	if _remote_heroes.has(peer_id):
		_remote_heroes[peer_id].apply_net_state(pos, yaw, pitch, loco, weap, ignited, blocking, downed, hp)


func _on_peer_combat_received(peer_id: int, action_name: StringName, _origin: Vector3, _dir: Vector3) -> void:
	if _remote_heroes.has(peer_id):
		_remote_heroes[peer_id].play_remote_combat(action_name)


func _on_local_revived() -> void:
	if _hero != null:
		_hero.revive_from_downed()
