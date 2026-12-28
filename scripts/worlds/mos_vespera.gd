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
const PAD_SHIP_POS := Vector3(26.8, 0.12, 10.6)
const SPEEDER_TERM_POS := Vector3(-8.8, 0.0, 14.0)
const SPEEDER_BAY_POS := Vector3(-6.0, 0.85, 16.4)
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
var _active_speeder: HoverVehicle
var _orbital_planet_sphere: MeshInstance3D
var _orbital_planet_atmo: MeshInstance3D
var _selected_speeder_id: String = "speeder_74z"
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
var _pano_sky_mat: PanoramaSkyMaterial
var _world_env: Environment
var _sun_light: DirectionalLight3D
var _sky_res: Sky
var _pbr_mat_cache: Dictionary = {}
var _surface_group: Node3D
var _ignis_group: Node3D
var _virelia_group: Node3D
var _orbit_group: Node3D
var _heat_sys: ImperialHeatSystem
var _bounty_sys: BountySystem
var _grid_builder: GridBuilder
var _sky_traffic: SkyTraffic
var _companion_droid: CompanionDroid
var _kessara_shrine: ForceShrine
var _modal_layer: CanvasLayer
var _modal_backdrop: ColorRect
var _sabacc_ui: SabaccTableUI
var _shrine_ui: ForceShrineUI
var _bv_ui: BountyVendorUI
var _near_resource: ResourceNode
var _near_shrine: ForceShrine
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

	_ignis_group = Node3D.new()
	_ignis_group.name = "IgnisSurface"
	_ignis_group.visible = false
	add_child(_ignis_group)
	PlanetSurfaceBuilder.build_ignis_surface(_ignis_group)
	_set_subtree_collision(_ignis_group, false)

	_virelia_group = Node3D.new()
	_virelia_group.name = "VireliaSurface"
	_virelia_group.visible = false
	add_child(_virelia_group)
	PlanetSurfaceBuilder.build_virelia_surface(_virelia_group)
	_set_subtree_collision(_virelia_group, false)

	_orbit_group = Node3D.new()
	_orbit_group.name = "OrbitalLayer"
	add_child(_orbit_group)

	_setup_lighting_and_sky()
	_build_ground_and_outposts()
	_place_architecture_and_props()
	_build_catenary_lanterns_and_godrays()
	_scatter_bazaar_multimesh_props()
	_place_cantina_holos()
	_spawn_salvage_crates()
	_spawn_kessara_m5_stations()
	_spawn_npcs_and_enemies()
	_build_orbital_layer()
	_spawn_player_and_hud()
	_setup_m5_systems_and_modals()
	_place_workbench_and_studio()
	_setup_shipyard_pad()
	_setup_speeder_bay()
	_wire_coop_networking()
	GameEvents.item_drop_requested.connect(_on_local_item_drop_requested)
	GameEvents.enemy_defeated.connect(_on_enemy_defeated)
	GameEvents.modular_loadout_applied.connect(_on_modular_loadout_applied)

	AudioDirector.play_ambience("mos_vespera_ambience", -9.0)


func _setup_lighting_and_sky() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "TwinSunKey"
	_sun_light.rotation_degrees = Vector3(-20.0, -54.0, 0.0)
	_sun_light.light_color = Color(1.0, 0.75, 0.44)
	_sun_light.light_energy = 2.52
	_sun_light.shadow_enabled = true
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun_light.directional_shadow_max_distance = 95.0
	_sun_light.shadow_bias = 0.035
	_sun_light.shadow_normal_bias = 1.25
	add_child(_sun_light)

	var fill := DirectionalLight3D.new()
	fill.name = "CanyonBounceFill"
	fill.rotation_degrees = Vector3(-16.0, 128.0, 0.0)
	fill.light_color = Color(0.44, 0.36, 0.84)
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

	# M6.1 Hand-painted Kessara Twin-Moon Twilight Panorama Skybox!
	var sky_tex := load("res://assets/textures/kessara/sky_kessara_twilight.png") as Texture2D
	if sky_tex != null:
		_pano_sky_mat = PanoramaSkyMaterial.new()
		_pano_sky_mat.panorama = sky_tex
		_pano_sky_mat.energy_multiplier = 1.18

	_sky_res = Sky.new()
	_sky_res.sky_material = _pano_sky_mat if _pano_sky_mat != null else _sky_mat

	_world_env = Environment.new()
	_world_env.background_mode = Environment.BG_SKY
	_world_env.sky = _sky_res
	_world_env.sky_rotation = Vector3(0.0, deg_to_rad(-18.0), 0.0)
	_world_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_world_env.ambient_light_energy = 0.44
	_world_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_world_env.tonemap_exposure = 0.96
	_world_env.ssao_enabled = false
	_world_env.fog_enabled = true
	_world_env.fog_light_color = Color(0.84, 0.54, 0.44)
	_world_env.fog_density = 0.0022
	_world_env.fog_aerial_perspective = 0.35
	_world_env.fog_sky_affect = 0.0
	_world_env.glow_enabled = true
	_world_env.glow_intensity = 0.48
	_world_env.glow_bloom = 0.09
	_world_env.glow_hdr_threshold = 1.24

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _world_env
	add_child(we)

	_build_twilight_twin_moons()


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
	for i in posts:
		var t: float = float(i) / float(posts - 1)
		var pp: Vector3 = p_a.lerp(p_b, t)
		_add_solid_box(Vector3(0.14, 0.66, 0.14), pp + Vector3(0.0, 0.68, 0.0), wood_mat, Vector3(0.0, yaw, 0.0), false, parent)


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
	var sand_mat   := _make_textured_pbr_mat("canyon_strata",    Color(1.0, 0.90, 0.78), Vector2(0.45, 0.45), true, 0.30, 0.94, 0.0)
	var paver_mat  := _make_textured_pbr_mat("cobble_flagstone", Color(1.0, 0.96, 0.90), Vector2(1.15, 1.15), true, 0.14, 0.86, 0.0)
	var adobe_mat  := _make_textured_pbr_mat("adobe_plaster",    Color(0.98, 0.92, 0.84), Vector2(0.85, 0.85), true, 0.12, 0.88, 0.0)
	var mesa_mat   := _make_textured_pbr_mat("canyon_strata",    Color(0.96, 0.86, 0.80), Vector2(0.28, 0.28), true, 0.10, 0.94, 0.0)
	var pad_mat    := _make_textured_pbr_mat("durasteel_panel",  Color(0.90, 0.92, 0.95), Vector2(0.85, 0.85), true, 0.12, 0.56, 0.68)
	var wood_mat   := _make_textured_pbr_mat("weathered_wood",   Color(0.98, 0.92, 0.84), Vector2(1.2, 1.2),   true, 0.06, 0.82, 0.0)

	# Expansive deep canyon abyss floor (Y = -28.0m) + wide desert shelf outside Mos Vespera
	_add_solid_box(Vector3(1600.0, 2.0, 1600.0), Vector3(0.0, -29.0, -60.0), sand_mat)
	# Outer flyable Kessara desert plains (west, north, far-east, far-south) with a DEEP wide canyon chasm east of the landing pad!
	_add_solid_box(Vector3(600.0, 28.0, 1200.0), Vector3(-318.0, -14.0, -60.0), mesa_mat)
	_add_solid_box(Vector3(1200.0, 28.0, 560.0), Vector3(80.0, -14.0, -340.0), mesa_mat)
	_add_solid_box(Vector3(540.0, 28.0, 900.0),  Vector3(410.0, -14.0, -40.0), mesa_mat)
	_add_solid_box(Vector3(640.0, 28.0, 540.0),  Vector3(-60.0, -14.0, 315.0), mesa_mat)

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
	_add_staircase(Vector3(-3.8, 0.0, -7.5), Vector3(-1.0, 0.0, 0.0), 3.4, 2.4, 4.2, 8, paver_mat, wood_mat, adobe_mat)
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

	# Skirmish courtyard cover + grapple pillars (north canyon yard)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(-5.0, 0.675, -26.0), mesa_mat)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(5.0, 0.675, -28.0), mesa_mat)
	_add_solid_box(Vector3(3.4, 1.6, 1.4), Vector3(0.0, 0.8, -32.0), mesa_mat)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(-11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)

	# Dramatic Stratified Red-Ochre Canyon Cliffs framing WEST/NORTH & sweeping OPEN EASTERN GORGE (concept_05!)
	_add_solid_box(Vector3(46.0, 26.0, 18.0), Vector3(-34.0, 11.0, -56.0), mesa_mat, Vector3(0, 24, 0))
	_add_solid_box(Vector3(32.0, 32.0, 18.0), Vector3(-44.0, 14.0, -14.0), mesa_mat, Vector3(0, 10, 0))
	_add_solid_box(Vector3(24.0, 20.0, 52.0), Vector3(-38.0, 9.0, 18.0), mesa_mat, Vector3(0, -8, 0))
	# Distant Monument-Valley sculpted canyon mesas & sweeping Cathedral Spire FAR across the eastern gorge (concept_05!)
	var canyon_glb := "res://assets/models/worlds/mos_vespera/canyon_arch_and_mesas.glb"
	# Sculpted distant mesas across the north-east and far-east canyon rim (organic faceted cliffs, ZERO blocky stacks!)
	_place_glb(canyon_glb, Vector3(135.0, -14.0, -125.0), -35.0, Vector3(2.8, 2.2, 2.4), false, false)
	_place_glb(canyon_glb, Vector3(185.0, -18.0, -36.0),  -72.0, Vector3(3.0, 2.9, 2.8), false, false)
	_place_glb(canyon_glb, Vector3(155.0, -24.0, 62.0),   -112.0, Vector3(2.6, 2.1, 2.4), false, false)
	# Sweeping foreground-right canyon ridge framing the deep gorge edge
	_add_solid_box(Vector3(38.0, 22.0, 54.0), Vector3(138.0, -16.0, 48.0), mesa_mat, Vector3(4, 18, -6))

	# Dedicated Cantilevered Cliffside Octagonal Shipyard Pad + Lattice Gantry Crane (concept_05!)
	_place_glb("res://assets/models/worlds/mos_vespera/cantilever_pad.glb", Vector3(26.0, 0.0, 10.5), -18.0, Vector3.ONE, true, false)

	# --- FLYABLE OUTPOST 1: Crimson Mesa Outpost (-220, 14, -260) ---
	var mesa_outpost := Node3D.new()
	mesa_outpost.name = "CrimsonMesaOutpost"
	mesa_outpost.position = Vector3(-220.0, 0.0, -260.0)
	_surface_group.add_child(mesa_outpost)
	_add_solid_box(Vector3(44.0, 14.0, 44.0), Vector3(0.0, 7.0, 0.0), mesa_mat, Vector3.ZERO, false, mesa_outpost)
	_add_solid_box(Vector3(24.0, 0.25, 24.0), Vector3(0.0, 14.12, 0.0), pad_mat, Vector3.ZERO, false, mesa_outpost)
	_spawn_landing_beacon(mesa_outpost, Vector3(11.0, 14.2, 11.0), Color(0.95, 0.66, 0.24))
	_place_glb("res://assets/models/worlds/mos_vespera/moisture_vaporator.glb", Vector3(-16.0, 14.0, -14.0), 30.0, Vector3.ONE, true, false, mesa_outpost)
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
	_place_glb("res://assets/models/worlds/mos_vespera/sandstone_dome_house.glb", Vector3(15.0, 6.0, -13.0), -110.0, Vector3.ONE, true, false, oasis_outpost)
	_place_glb("res://assets/models/worlds/mos_vespera/canyon_arch_and_mesas.glb", Vector3(-16.0, 6.0, -16.0), 40.0, Vector3(0.9, 0.9, 0.9), true, false, oasis_outpost)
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
	# Hero Twin-Dome Cantina & Overlooking Upper-Terrace Sandstone Domes (keeping native PBR maps!)
	_place_glb(BASE + "mos_cantina.glb", Vector3(-13.5, 0.0, 1.5), -90.0, Vector3.ONE, true, false)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(-14.5, 2.45, -13.8), -38.0, Vector3(1.06, 1.08, 1.06), true, false)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(-12.5, 0.0, 14.5), -135.0, Vector3(1.12, 1.06, 1.12), true, false)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(10.8, 0.0, -10.8), 75.0, Vector3(0.98, 1.02, 0.98), true, false)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(10.5, 0.0, -1.5), 96.0, Vector3(0.86, 0.88, 0.86), true, false)
	# Ornate Carved Masonry Archways framing the bazaar & upper stairs (concept_05!)
	_place_glb(BASE + "terrace_arch_gate.glb", Vector3(0.5, 0.0, -9.2), 0.0, Vector3.ONE, true, false)
	_place_glb(BASE + "terrace_arch_gate.glb", Vector3(-5.2, 0.0, 8.8), 52.0, Vector3(0.92, 0.92, 0.92), true, false)
	# Stratified Canyon Arch & Towering Monolithic Mesas behind north plaza
	_place_glb(BASE + "canyon_arch_and_mesas.glb", Vector3(0.0, 0.0, -17.5), 0.0, Vector3(1.12, 1.12, 1.12), true, false)
	# Richly Stocked Bazaar Market Stalls lining the cobblestone promenade
	_place_glb(BASE + "market_stall.glb", Vector3(5.2, 0.0, 6.2), 140.0, Vector3.ONE, true, false)
	_place_glb(BASE + "market_stall.glb", Vector3(7.4, 0.0, 1.4), 96.0, Vector3.ONE, true, false)
	_place_glb(BASE + "market_stall.glb", Vector3(-5.8, 0.0, 10.6), -38.0, Vector3.ONE, true, false)
	_place_glb(BASE + "market_stall.glb", Vector3(-8.2, 2.48, -9.2), 12.0, Vector3(0.95, 0.95, 0.95), true, false)
	# Moisture Vaporators
	_place_glb(BASE + "moisture_vaporator.glb", Vector3(11.5, 0.0, -14.8), 25.0, Vector3.ONE, true, false)
	_place_glb(BASE + "moisture_vaporator.glb", Vector3(-18.5, 0.0, -24.0), -40.0, Vector3.ONE, true, false)

	# Wrought-Iron Street Lanterns (6 key distance-culled warm pools keep GPU <= 16ms on iGPU!)
	var lantern_pts := [
		[Vector3(-6.4, 0.0, -4.8), true],  [Vector3(-6.4, 0.0, 6.2), true],   [Vector3(4.2, 0.0, -3.8), true],
		[Vector3(14.5, 0.0, 6.8), true],   [Vector3(15.6, -1.32, 24.4), true], [Vector3(3.2, -1.32, 24.4), false],
		[Vector3(-5.6, 2.48, -11.4), true], [Vector3(-3.8, 0.0, -13.2), false], [Vector3(3.8, 0.0, -13.2), false],
	]
	for entry in lantern_pts:
		var lpos: Vector3 = entry[0]
		_place_glb(BASE + "street_lantern.glb", lpos, 0.0, Vector3.ONE, false, false)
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
			_surface_group.add_child(l)


func _build_catenary_lanterns_and_godrays() -> void:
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
		[Vector3(-8.4, 5.8, -2.5), Vector3(0.5, 5.2, -9.2), 1.35, 7],
		[Vector3(-8.4, 5.8, 5.5), Vector3(-5.2, 4.9, 8.8), 0.95, 5],
		[Vector3(0.5, 5.2, -9.2), Vector3(7.6, 5.6, -9.8), 1.10, 6],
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
	_surface_group.add_child(r_mmi)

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
	_surface_group.add_child(b_mmi)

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
			_surface_group.add_child(gm)

	# 3. Soft Circular Warm Canyon Dust Motes (Radial GradientTexture2D — ZERO square quads!)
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
	_surface_group.add_child(dust)


func _scatter_bazaar_multimesh_props() -> void:
	# Dense hand-curated micro-prop scatter rendered in just 4 GPU MultiMesh draw calls!
	const BASE := "res://assets/models/worlds/mos_vespera/"
	var specs := [
		["prop_amphora.glb", [
			Vector3(-7.6, 0.0, 4.6), Vector3(-7.2, 0.0, 5.2), Vector3(-8.2, 0.0, 8.8),
			Vector3(3.4, 0.0, 7.6), Vector3(3.9, 0.0, 8.1), Vector3(6.2, 0.0, 3.8),
			Vector3(6.8, 0.0, -0.4), Vector3(-4.2, 0.0, 12.1), Vector3(-3.6, 0.0, 12.5),
			Vector3(-6.4, 2.48, -11.0), Vector3(-6.0, 2.48, -10.5), Vector3(2.8, 0.0, -8.4),
			Vector3(-1.8, 0.0, -8.5), Vector3(4.2, -1.28, 22.8), Vector3(4.8, -1.28, 23.2),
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
	for entry in specs:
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
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Dress_" + str(entry[0]).get_basename()
		mmi.multimesh = mm
		_surface_group.add_child(mmi)


func _place_cantina_holos() -> void:
	for c_lgt in [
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
	# Patrolling Frontier Merchant
	var c1 := NPC_SCENE.instantiate() as FrontierNPC
	c1.role = FrontierNPC.Role.CITIZEN_PATROL
	c1.visual_variant = "merchant"
	c1.display_name = "Moisture Trader"
	c1.position = Vector3(2.5, 0.08, 3.0)
	c1.patrol_offsets = [Vector3.ZERO, Vector3(-5.0, 0, -2.0), Vector3(-4.0, 0, 5.0), Vector3(1.5, 0, 6.0)]
	_surface_group.add_child(c1)

	# Patrolling Twi'lek Frontier Scout across the bazaar & archway!
	var c2 := NPC_SCENE.instantiate() as FrontierNPC
	c2.role = FrontierNPC.Role.CITIZEN_PATROL
	c2.visual_variant = "scout"
	c2.display_name = "Twi'lek Pathfinder"
	c2.position = Vector3(-1.8, 0.08, -2.5)
	c2.patrol_offsets = [Vector3.ZERO, Vector3(4.2, 0, -3.8), Vector3(6.8, 0, 1.4), Vector3(-0.5, 0, 4.2)]
	_surface_group.add_child(c2)

	# Overlook Balcony Twi'lek Scout & Merchant watching the cantilevered landing pad (concept_05!)
	for b_info in [
		[Vector3(12.2, -1.24, 23.6), -130.0, "Canyon Watcher", "scout"],
		[Vector3(8.5, -1.24, 24.0), -155.0, "Rim Outfitter", "merchant"],
		[Vector3(-7.6, 2.55, -8.5), -35.0, "Upper Terrace Trader", "merchant"],
		[Vector3(4.6, 0.08, 5.2), 140.0, "Bazaar Grocer", "merchant"],
		[Vector3(-17.4, 0.08, 1.5), 90.0, "Cantina Barkeep", "merchant"],
		[Vector3(-12.2, 0.08, -0.8), 180.0, "Bounty Scout", "scout"],
		[Vector3(-14.6, 0.08, 4.6), 45.0, "Corellian Gambler", "raider"],
	]:
		var p := NPC_SCENE.instantiate() as FrontierNPC
		p.role = FrontierNPC.Role.CANTINA_PATRON
		p.display_name = b_info[2]
		p.visual_variant = b_info[3]
		p.position = b_info[0]
		p.rotation_degrees = Vector3(0.0, b_info[1], 0.0)
		_surface_group.add_child(p)

	# Rolling R4-K7 Astromech Droid on the cobblestones (concept_05 foreground!)
	var astro := NPC_SCENE.instantiate() as FrontierNPC
	astro.role = FrontierNPC.Role.ASTROMECH_DROID
	astro.display_name = "R4-K7"
	astro.position = Vector3(2.8, 0.08, 10.2)
	astro.patrol_offsets = [Vector3.ZERO, Vector3(-4.2, 0, -2.5), Vector3(1.8, 0, -6.5), Vector3(5.2, 0, -2.0)]
	_surface_group.add_child(astro)

	# GNK-7 Gonk Utility Droid
	var gonk := NPC_SCENE.instantiate() as FrontierNPC
	gonk.role = FrontierNPC.Role.GONK_DROID
	gonk.display_name = "GNK-7"
	gonk.position = Vector3(1.2, 0.08, -2.4)
	gonk.patrol_offsets = [Vector3.ZERO, Vector3(6.5, 0, -1.0), Vector3(6.0, 0, -5.5), Vector3(-1.5, 0, -4.5)]
	_surface_group.add_child(gonk)

	# Armored Canyon Raiders in north skirmish canyon
	for rpos in [Vector3(-4.8, 0.08, -24.5), Vector3(5.2, 0.08, -26.2)]:
		var r := NPC_SCENE.instantiate() as FrontierNPC
		r.role = FrontierNPC.Role.RAIDER_ENEMY
		r.visual_variant = "raider"
		r.display_name = "Canyon Raider"
		r.position = rpos
		r.fire_interval = 2.5
		_surface_group.add_child(r)

	for tpos in [Vector3(-8.5, 0.08, -28.0), Vector3(8.5, 0.08, -29.5)]:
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

	# Massive curved 3D Orbital Planet Sphere sitting beneath high orbit (replaces flat baseplate behind cloud veil!)
	_orbital_planet_sphere = MeshInstance3D.new()
	_orbital_planet_sphere.name = "OrbitalPlanetSphere"
	var osp := SphereMesh.new()
	osp.radius = 900.0
	osp.height = 1800.0
	osp.radial_segments = 48
	osp.rings = 24
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.76, 0.48, 0.28)
	omat.roughness = 0.92
	osp.material = omat
	_orbital_planet_sphere.mesh = osp
	_orbital_planet_sphere.position = Vector3(0.0, -540.0, -80.0)
	_orbital_planet_sphere.visible = false
	_orbit_group.add_child(_orbital_planet_sphere)

	_orbital_planet_atmo = MeshInstance3D.new()
	_orbital_planet_atmo.name = "OrbitalPlanetAtmoRim"
	var oasp := SphereMesh.new()
	oasp.radius = 928.0
	oasp.height = 1856.0
	oasp.radial_segments = 48
	oasp.rings = 24
	var oamat := StandardMaterial3D.new()
	oamat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	oamat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	oamat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	oamat.cull_mode = BaseMaterial3D.CULL_FRONT
	oamat.albedo_color = Color(0.95, 0.68, 0.42, 0.34)
	oasp.material = oamat
	_orbital_planet_atmo.mesh = oasp
	_orbital_planet_atmo.position = _orbital_planet_sphere.position
	_orbital_planet_atmo.visible = false
	_orbit_group.add_child(_orbital_planet_atmo)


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
	_active_ship.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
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
	_active_ship.rotation_degrees = Vector3(0.0, -64.0, 0.0)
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
		_switch_active_planet_surface(_current_system_planet)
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
		if _heat_sys != null:
			_heat_sys.clear_heat("hyperspace jump")
		GameEvents.toast_message.emit("Arrived in %s — descend to land or fight in orbit" % str(PLANET_THEMES[_current_system_planet]["name"])))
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


func _process(delta: float) -> void:
	if _hero == null or _active_ship == null:
		return
	if _heat_sys != null and _heat_sys.heat_pips > 0:
		_heat_sys.tick(delta, false)

	# Seamless atmosphere <-> space sky & fog blending based on real observer altitude!
	var obs_pos: Vector3 = _active_ship.global_position if _player_mode != "foot" else _hero.global_position
	var alt: float = maxf(0.0, obs_pos.y)
	var space_blend: float = smoothstep(ORBIT_ALT_START, ORBIT_ALT_FULL, alt)
	var use_kessara_pano: bool = (_current_system_planet == "kessara" and _pano_sky_mat != null and space_blend < 0.75)
	if _sky_res != null:
		if use_kessara_pano:
			if _sky_res.sky_material != _pano_sky_mat:
				_sky_res.sky_material = _pano_sky_mat
			_pano_sky_mat.energy_multiplier = lerpf(1.05, 0.08, smoothstep(0.0, 0.75, space_blend))
		else:
			if _sky_res.sky_material != _sky_mat:
				_sky_res.sky_material = _sky_mat
	var p_top: Color = _sky_top_day
	var p_hor: Color = _sky_hor_day
	var p_gnd: Color = _sky_gnd_day
	if _current_system_planet == "ignis":
		p_top = Color(0.18, 0.07, 0.06)
		p_hor = Color(0.86, 0.26, 0.08)
		p_gnd = Color(0.32, 0.10, 0.06)
	elif _current_system_planet == "virelia":
		p_top = Color(0.10, 0.22, 0.26)
		p_hor = Color(0.28, 0.56, 0.50)
		p_gnd = Color(0.14, 0.24, 0.20)
	_sky_mat.sky_top_color = p_top.lerp(_sky_space, space_blend)
	_sky_mat.sky_horizon_color = p_hor.lerp(_sky_space, space_blend)
	_sky_mat.ground_horizon_color = p_gnd.lerp(_sky_space, space_blend)
	_sky_mat.ground_bottom_color = p_gnd.darkened(0.55).lerp(_sky_space, space_blend)
	_world_env.background_mode = Environment.BG_COLOR if space_blend >= 0.98 else Environment.BG_SKY
	_world_env.background_color = _sky_space
	_world_env.fog_enabled = space_blend < 0.98
	_world_env.fog_density = 0.0024 * (1.0 - space_blend)
	_world_env.fog_light_color = p_hor.lerp(_sky_space, space_blend)
	_stars_mesh.visible = space_blend > 0.12
	_stars_mesh.global_position = obs_pos

	# Seamless surface <-> 3D curved Orbital Planet Sphere swap at peak atmospheric cloud veil (Y = 260m)!
	var show_orbit_sphere: bool = (alt >= 260.0)
	if _orbital_planet_sphere != null:
		_orbital_planet_sphere.visible = show_orbit_sphere
		_orbital_planet_atmo.visible = show_orbit_sphere
		var pt: Dictionary = PLANET_THEMES[_current_system_planet]
		(_orbital_planet_sphere.mesh.material as StandardMaterial3D).albedo_color = pt["color"]
		var p_acol: Color = pt["atmo"]
		(_orbital_planet_atmo.mesh.material as StandardMaterial3D).albedo_color = Color(p_acol.r, p_acol.g, p_acol.b, 0.34)
	if _flight_hud != null:
		_flight_hud.set_atmo_veil_color((PLANET_THEMES[_current_system_planet] as Dictionary)["atmo"])
	var active_surf: Node3D = _ignis_group if _current_system_planet == "ignis" else (_virelia_group if _current_system_planet == "virelia" else _surface_group)
	if active_surf != null:
		active_surf.visible = not show_orbit_sphere

	var pname: String = str(PLANET_THEMES[_current_system_planet]["name"])
	var phase_lbl: String = "%s · Orbit" % pname
	if space_blend < 0.25:
		phase_lbl = ("%s · Landed" if _active_ship.is_landed else "%s · Low Flight") % pname
	elif space_blend < 0.85:
		phase_lbl = "%s · Upper Atmosphere" % pname
	if _flight_hud != null:
		_flight_hud.set_flight_phase(phase_lbl, _active_ship.is_landed)
	if _hud != null and _player_mode == "foot":
		_hud.set_location_label(phase_lbl if space_blend > 0.35 else ("Mos Vespera · Kessara" if _current_system_planet == "kessara" else pname))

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
	_near_resource = null
	_near_shrine = null
	for pnode in get_tree().get_nodes_in_group("world_pickups"):
		var wp := pnode as WorldItemPickup
		if wp != null and _hero.global_position.distance_to(wp.global_position) <= 2.6:
			_near_pickup_node = wp
			next_near = "pickup"
			prompt = "Pick up %s" % str(wp.item_data.get("name", "Gear"))
			break

	if next_near == "":
		for rn_node in get_tree().get_nodes_in_group("resource_nodes"):
			var rn := rn_node as ResourceNode
			if rn != null and rn.is_visible_in_tree() and rn.is_available() and _hero.global_position.distance_to(rn.global_position) <= 3.0:
				_near_resource = rn
				next_near = "resource"
				prompt = rn.get_prompt_label()
				break

	if next_near == "":
		for sn_node in get_tree().get_nodes_in_group("force_shrines"):
			var sn := sn_node as ForceShrine
			if sn != null and sn.is_visible_in_tree() and _hero.global_position.distance_to(sn.global_position) <= 4.2:
				_near_shrine = sn
				next_near = "shrine"
				prompt = "Meditate at %s" % sn.shrine_name
				break

	if next_near != "":
		pass
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(Vector3(-12.3, 0.0, 5.1)) <= 2.8:
		next_near = "sabacc"
		prompt = "Play Corellian Sabacc"
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(Vector3(-10.7, 0.0, -2.7)) <= 2.8:
		next_near = "bounties"
		prompt = "Bounty Guild Board"
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(Vector3(5.2, 0.0, 6.2)) <= 3.1:
		next_near = "vendor"
		prompt = "Frontier Supply Vendor"
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(Vector3(11.5, 0.0, -18.5)) <= 3.0:
		next_near = "relay"
		prompt = "Slice Imperial Relay (clear Heat)"
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(PAD_TERMINAL_POS) <= 3.0 and _active_ship.is_landed:
		next_near = "terminal"
		prompt = "Cycle ship (%s)" % str(_active_ship.ship_spec.get("name", "Ship"))
	elif _active_speeder != null and not _active_speeder.is_destroyed and _hero.global_position.distance_to(_active_speeder.global_position) <= 3.2:
		next_near = "speeder"
		prompt = "Mount %s" % str(_active_speeder.vehicle_spec.get("name", "Speeder"))
	elif _current_system_planet == "kessara" and _hero.global_position.distance_to(SPEEDER_TERM_POS) <= 2.6:
		next_near = "speeder_terminal"
		prompt = "Cycle speeder (%s)" % str(_active_speeder.vehicle_spec.get("name", "Speeder"))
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
		elif loc_h.distance_to(Vector3(-2.1, 0.8, -1.0)) <= 2.2:
			next_near = "sabacc"
			prompt = "Play Holo-Sabacc"
	elif _active_ship.is_landed and _hero.global_position.distance_to(_active_ship.global_position) <= 5.8:
		next_near = "pilot"
		prompt = "Enter %s cockpit" % str(_active_ship.ship_spec.get("name", "Fighter"))

	if next_near != _ship_station_near:
		_ship_station_near = next_near
		GameEvents.interact_prompt_changed.emit(next_near != "", prompt)


func _unhandled_input(event: InputEvent) -> void:
	if _modal_backdrop != null and _modal_backdrop.visible:
		if event.is_action_pressed("pause_menu"):
			_close_m5_modals()
			get_viewport().set_input_as_handled()
		return
	if _player_mode != "foot":
		if event.is_action_pressed("force_push") and not get_tree().paused:
			if _player_mode == "vehicle":
				_exit_speeder_mode()
			else:
				_exit_seat_to_foot()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("open_studio"):
		if _studio != null and not _studio.visible:
			_open_studio(false)
	elif event.is_action_pressed("interact") and _ship_station_near != "":
		match _ship_station_near:
			"resource":
				if _near_resource != null and is_instance_valid(_near_resource):
					_near_resource.harvest()
			"shrine":
				if _near_shrine != null and _shrine_ui != null:
					_open_m5_modal(_shrine_ui)
					_shrine_ui.open_shrine(_hero, _near_shrine)
			"sabacc":
				if _sabacc_ui != null:
					_open_m5_modal(_sabacc_ui)
					_sabacc_ui.start_game(25)
			"bounties":
				if _bv_ui != null and _bounty_sys != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_bounties(_hero, _bounty_sys)
			"vendor":
				if _bv_ui != null:
					_open_m5_modal(_bv_ui)
					_bv_ui.open_vendor(_hero)
			"relay":
				if _heat_sys != null:
					_heat_sys.clear_heat("relay sliced")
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
			"speeder":
				GameEvents.interact_prompt_changed.emit(false, "")
				_enter_speeder_mode()
			"speeder_terminal":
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


func _on_studio_closed() -> void:
	if _hero != null:
		_hero.studio_open = false
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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


func _switch_active_planet_surface(planet_id: String) -> void:
	var groups: Dictionary = {"kessara": _surface_group, "ignis": _ignis_group, "virelia": _virelia_group}
	for pid in groups.keys():
		var g := groups[pid] as Node3D
		if g == null:
			continue
		var active: bool = (pid == planet_id)
		g.visible = active
		_set_subtree_collision(g, active)
	if _heat_sys != null:
		_heat_sys.current_planet = planet_id
		_heat_sys.spawn_parent = groups.get(planet_id, _surface_group)
	if _grid_builder != null and _hero != null:
		_grid_builder.set_planet(planet_id, _hero.stats)


func _spawn_kessara_m5_stations() -> void:
	_kessara_shrine = ForceShrine.new()
	_kessara_shrine.shrine_name = "Kessara Canyon Shrine"
	_kessara_shrine.position = Vector3(-32.0, 0.0, -34.0)
	_surface_group.add_child(_kessara_shrine)

	for info in [
		[Vector3(-9.5, 0.0, -14.0), "durasteel"],
		[Vector3(14.5, 0.0, -16.0), "circuits"],
		[Vector3(-22.0, 0.0, -18.0), "tibanna"],
		[Vector3(-18.0, 0.0, 14.0), "durasteel"],
	]:
		var rn := ResourceNode.new()
		rn.resource_type = info[1]
		rn.position = info[0]
		_surface_group.add_child(rn)

	# Imperial Security Relay Terminal (slice to scrub Heat!)
	var relay := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.85, 1.85, 0.65)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.18, 0.22, 0.28)
	rmat.metallic = 0.6
	rmat.emission_enabled = true
	rmat.emission = Color(0.28, 0.84, 1.0)
	rmat.emission_energy_multiplier = 0.6
	rm.material = rmat
	relay.mesh = rm
	relay.position = Vector3(11.5, 0.92, -18.5)
	_surface_group.add_child(relay)


func _setup_m5_systems_and_modals() -> void:
	_bounty_sys = BountySystem.new()
	if _hero != null and _hero.stats != null and not _hero.stats.active_bounty.is_empty():
		_bounty_sys.load_active_bounty(_hero.stats.active_bounty)

	_heat_sys = ImperialHeatSystem.new()
	_heat_sys.name = "ImperialHeatSystem"
	_heat_sys.spawn_parent = _surface_group
	add_child(_heat_sys)

	_grid_builder = GridBuilder.new()
	_grid_builder.name = "GridBuilder"
	add_child(_grid_builder)
	_grid_builder.set_hero(_hero)
	_grid_builder.set_planet(_current_system_planet, _hero.stats if _hero != null else null)

	_sky_traffic = SkyTraffic.new()
	_sky_traffic.name = "SkyTraffic"
	add_child(_sky_traffic)

	_modal_layer = CanvasLayer.new()
	_modal_layer.name = "M5ModalLayer"
	_modal_layer.layer = 11
	_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal_layer)

	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.03, 0.03, 0.035, 0.64)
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
	mc.add_child(_shrine_ui)

	_bv_ui = BountyVendorUI.new()
	_bv_ui.name = "BountyVendorUI"
	_bv_ui.visible = false
	_bv_ui.closed.connect(_close_m5_modals)
	_bv_ui.droid_purchased.connect(_sync_companion_droid)
	mc.add_child(_bv_ui)

	_sync_companion_droid()


func _open_m5_modal(target: Control) -> void:
	_sabacc_ui.visible = false
	_shrine_ui.visible = false
	_bv_ui.visible = false
	target.visible = true
	_modal_backdrop.visible = true
	if _hero != null:
		_hero.studio_open = true
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_m5_modals() -> void:
	_sabacc_ui.visible = false
	_shrine_ui.visible = false
	_bv_ui.visible = false
	_modal_backdrop.visible = false
	if _hero != null:
		_hero.studio_open = false
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sync_companion_droid() -> void:
	if _hero == null or _hero.stats == null or not _hero.stats.has_companion_droid:
		return
	if _companion_droid == null:
		_companion_droid = CompanionDroid.new()
		_companion_droid.name = "CompanionDroid"
		add_child(_companion_droid)
	_companion_droid.setup(_hero, _hero.stats.companion_droid_bp)


func _setup_speeder_bay() -> void:
	var term := StaticBody3D.new()
	term.name = "SpeederTerminal"
	term.position = SPEEDER_TERM_POS
	var tcol := CollisionShape3D.new()
	var tbs := BoxShape3D.new()
	tbs.size = Vector3(0.85, 1.55, 0.55)
	tcol.shape = tbs
	tcol.position = Vector3(0.0, 0.78, 0.0)
	term.add_child(tcol)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.80, 1.48, 0.48)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.22, 0.26)
	mat.metallic = 0.65
	mat.roughness = 0.42
	bm.material = mat
	mi.mesh = bm
	mi.position = Vector3(0.0, 0.74, 0.0)
	term.add_child(mi)
	var scr := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.58, 0.38, 0.05)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.95, 0.66, 0.24)
	sm.material = smat
	scr.mesh = sm
	scr.position = Vector3(0.0, 1.10, -0.25)
	term.add_child(scr)
	_surface_group.add_child(term)

	_active_speeder = HoverVehicle.new()
	_active_speeder.name = "ActiveHoverSpeeder"
	_active_speeder.position = SPEEDER_BAY_POS
	_active_speeder.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	_active_speeder.pilot_impact_damage.connect(_on_vehicle_pilot_damage)
	_active_speeder.vehicle_destroyed.connect(_on_speeder_destroyed)
	add_child(_active_speeder)
	_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(_selected_speeder_id))


func _cycle_speeder() -> void:
	if _active_speeder == null:
		return
	_selected_speeder_id = VehicleCatalog.get_next_vehicle_id(_selected_speeder_id)
	_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(_selected_speeder_id))
	_active_speeder.global_position = SPEEDER_BAY_POS
	_active_speeder.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	GameEvents.toast_message.emit("Speeder ready: %s" % str(_active_speeder.vehicle_spec.get("name", "Speeder")))


func _enter_speeder_mode() -> void:
	if _active_speeder == null or _active_speeder.is_destroyed:
		return
	_player_mode = "vehicle"
	_hero.visible = false
	_hero.set_physics_process(false)
	_hero.studio_open = true
	_active_speeder.enter_vehicle()


func _exit_speeder_mode() -> void:
	if _active_speeder != null:
		_hero.global_position = _active_speeder.exit_vehicle()
	_player_mode = "foot"
	_hero.visible = true
	_hero.set_physics_process(true)
	_hero.studio_open = false
	_hero.sync_camera_preference()
	_hud.visible = true
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_vehicle_pilot_damage(amount: float, lethal: bool) -> void:
	if _hero == null or _hero.health == null:
		return
	if lethal:
		if _player_mode == "vehicle":
			_exit_speeder_mode()
		_hero.health.invulnerable = false
		_hero.health.take_damage(999.0, true, _hero.global_position, "crash")
		GameEvents.toast_message.emit("Fatal crash impact!")
	else:
		_hero.health.take_damage(amount, false, _hero.global_position, "crash")
		_hero.add_trauma(0.55)


func _on_speeder_destroyed(_pilot_killed: bool) -> void:
	GameEvents.toast_message.emit("Speeder exploded! Replacing at Mos Vespera bay...")
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if is_instance_valid(self) and _active_speeder != null:
			_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(_selected_speeder_id))
			_active_speeder.global_position = SPEEDER_BAY_POS
			_active_speeder.rotation_degrees = Vector3(0.0, -90.0, 0.0))


func _on_modular_loadout_applied(category: String, loadout: Dictionary, _stats: Dictionary) -> void:
	var tid: String = str(loadout.get("template_id", ""))
	var parts: Dictionary = loadout.get("parts", {})
	if category == "ship" and _active_ship != null:
		_selected_ship_id = tid
		_spawn_active_ship(tid)
		_active_ship.apply_modular_upgrades(parts)
		GameEvents.toast_message.emit("Upgraded %s deployed to Shipyard Pad!" % str(loadout.get("name", "Ship")))
	elif category == "vehicle" and _active_speeder != null:
		_selected_speeder_id = tid
		_active_speeder.load_vehicle_spec(VehicleCatalog.get_spec(tid))
		_active_speeder.apply_modular_upgrades(parts)
		_active_speeder.global_position = SPEEDER_BAY_POS
		_active_speeder.rotation_degrees = Vector3(0.0, -90.0, 0.0)
		GameEvents.toast_message.emit("Upgraded %s deployed to Speeder Bay!" % str(loadout.get("name", "Speeder")))
	elif category == "droid" and _hero != null and _hero.stats != null:
		_hero.stats.has_companion_droid = true
		_sync_companion_droid()


func _on_enemy_defeated(role_tag: String, planet_id: String, _wpos: Vector3) -> void:
	if _bounty_sys != null and _hero != null:
		var res: Dictionary = _bounty_sys.record_kill(role_tag, planet_id)
		if bool(res["completed"]):
			var rew: Dictionary = res["reward"]
			_hero.grant_reward(int(rew["xp"]), int(rew["credits"]), rew["resources"], "bounty")
			GameEvents.toast_message.emit("Bounty complete! %s · +%d cr" % [str(rew["title"]), int(rew["credits"])])
			_hero.stats.active_bounty = {}
			_hero.commit_hero_progress()
		elif bool(res["progressed"]):
			_hero.stats.active_bounty = res["bounty"]
			_hero.commit_hero_progress()
	if _heat_sys != null and role_tag == "imperial" and _hero != null:
		_heat_sys.add_heat(25.0, "Imperial trooper eliminated", _hero.global_position)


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
	HolonetNet.remote_structure_placed.connect(func(pid: String, pdict: Dictionary) -> void:
		if _grid_builder != null and pid == _current_system_planet:
			_grid_builder.load_planet_structures(pid, [pdict]))
	HolonetNet.remote_structure_removed.connect(func(pid: String, piece_id: String) -> void:
		if _grid_builder != null and pid == _current_system_planet:
			_grid_builder.remove_piece(piece_id, false))
	GameEvents.structure_placed_requested.connect(func(pid: String, pdict: Dictionary) -> void:
		if HolonetNet != null and HolonetNet.is_online_coop():
			HolonetNet.sync_place_structure(pid, pdict))
	GameEvents.structure_removed_requested.connect(func(pid: String, piece_id: String) -> void:
		if HolonetNet != null and HolonetNet.is_online_coop():
			HolonetNet.sync_remove_structure(pid, piece_id))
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
