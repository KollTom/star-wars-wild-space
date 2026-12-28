extends Node3D

# Stylized Clone Wars / Used Future Mos Vespera Vertical Slice (Planet: Kessara).
# Composes all Blender-exported GLBs with auto trimesh collisions, warm twin-sun AgX lighting,
# stylized twin moons, enterable Cantina with holo-Sabacc & Bounty Board, cantilevered landing
# pad + parked freighter, living NPCs/Gonk droid, and canyon combat/deflect courtyard.

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const HERO_SCENE := preload("res://scenes/player/hero.tscn")
const REMOTE_HERO_SCENE := preload("res://scenes/player/remote_hero.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const STUDIO_SCENE := preload("res://scenes/studio/blueprint_studio.tscn")
const WORKBENCH_SCENE := preload("res://scenes/building/fabrication_workbench.tscn")

var _cantina_music: AudioStreamPlayer3D
var _hero: HeroController
var _stylized_shader: Shader
var _holo_shader: Shader
var _remote_heroes: Dictionary[int, RemoteHero] = {}
var _comms_voice: CommsVoice
var _studio: BlueprintStudio
var _workbench: FabricationWorkbench
var _pad_ship_node: Node3D
var _selected_ship_id: String = "yt1300"
var _ship_station_near: String = ""
const PAD_TERMINAL_POS := Vector3(18.5, 0.9, 9.0)
const PAD_BOARD_POS := Vector3(26.0, 1.4, 10.5)


func _ready() -> void:
	_stylized_shader = load("res://assets/shaders/stylized_pbr.gdshader") as Shader
	_holo_shader = load("res://assets/shaders/hologram_crt.gdshader") as Shader

	_setup_lighting_and_sky()
	_build_ground_and_courtyard()
	_place_architecture_and_props()
	_place_cantina_holos()
	_spawn_salvage_crates()
	_spawn_npcs_and_enemies()
	_spawn_player_and_hud()
	_place_workbench_and_studio()
	_setup_shipyard_pad()
	_wire_coop_networking()

	AudioDirector.play_ambience("mos_vespera_ambience", -9.0)


func _setup_lighting_and_sky() -> void:
	# Primary low warm twin-sun key light casting crisp 4-cascade shadows
	var sun := DirectionalLight3D.new()
	sun.name = "TwinSunKey"
	sun.rotation_degrees = Vector3(-30.0, -40.0, 0.0)
	sun.light_color = Color(1.0, 0.78, 0.52)
	sun.light_energy = 1.85
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	add_child(sun)

	# Cool-lavender canyon sky bounce fill (no shadows for iGPU speed)
	var fill := DirectionalLight3D.new()
	fill.name = "CanyonBounceFill"
	fill.rotation_degrees = Vector3(-18.0, 142.0, 0.0)
	fill.light_color = Color(0.56, 0.52, 0.82)
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	add_child(fill)

	# Procedural stylized amber-peach / dusty-violet twilight sky
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.21, 0.42)
	sky_mat.sky_horizon_color = Color(0.92, 0.58, 0.36)
	sky_mat.ground_horizon_color = Color(0.62, 0.34, 0.22)
	sky_mat.ground_bottom_color = Color(0.26, 0.16, 0.12)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.14

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.84
	env.fog_enabled = true
	env.fog_light_color = Color(0.84, 0.52, 0.34)
	env.fog_density = 0.0046
	env.fog_sky_affect = 0.22
	env.glow_enabled = true
	env.glow_intensity = 0.52
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.38

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	# Stylized Twin Moons hovering over the canyon horizon (concept_05 landmark!)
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
	add_child(m)


func _make_stylized_mat(base_col: Color, accent_col: Color, roughness: float = 0.86, metallic: float = 0.0, brush: float = 1.2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _stylized_shader
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("accent_color", accent_col)
	mat.set_shader_parameter("base_roughness", roughness)
	mat.set_shader_parameter("base_metallic", metallic)
	mat.set_shader_parameter("brush_scale", brush)
	return mat


func _add_solid_box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, is_grapple: bool = false) -> StaticBody3D:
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
	add_child(sb)
	return sb


func _build_ground_and_courtyard() -> void:
	var sand_mat := _make_stylized_mat(Color(0.76, 0.56, 0.39), Color(0.62, 0.42, 0.28), 0.92, 0.0, 0.85)
	var paver_mat := _make_stylized_mat(Color(0.68, 0.53, 0.38), Color(0.54, 0.38, 0.26), 0.88, 0.0, 2.2)
	var mesa_mat := _make_stylized_mat(Color(0.66, 0.35, 0.23), Color(0.78, 0.46, 0.29), 0.94, 0.0, 0.55)

	# Wide desert canyon floor beneath plaza
	_add_solid_box(Vector3(160.0, 2.0, 160.0), Vector3(0.0, -1.0, -10.0), sand_mat)
	# Elevated stone plaza paving strip
	_add_solid_box(Vector3(34.0, 0.16, 30.0), Vector3(0.0, -0.02, 2.0), paver_mat)
	# Walkway leading to cantilevered landing pad on the right (+X)
	_add_solid_box(Vector3(12.0, 0.35, 5.2), Vector3(17.5, -0.10, -3.5), paver_mat)
	# Low perimeter canyon walls / cover blocks in skirmish courtyard (north: -Z)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(-5.0, 0.675, -26.0), mesa_mat)
	_add_solid_box(Vector3(2.8, 1.35, 0.8), Vector3(5.0, 0.675, -28.0), mesa_mat)
	_add_solid_box(Vector3(3.4, 1.6, 1.4), Vector3(0.0, 0.8, -32.0), mesa_mat)
	# Elevated grapple-hook vantage pillars around courtyard
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(-11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)
	_add_solid_box(Vector3(2.4, 5.5, 2.4), Vector3(11.5, 2.75, -30.0), mesa_mat, Vector3.ZERO, true)
	# Distant encircling horizon mesas so the world feels huge & cinematic
	_add_solid_box(Vector3(44.0, 22.0, 16.0), Vector3(-34.0, 10.0, -64.0), mesa_mat, Vector3(0, 22, 0))
	_add_solid_box(Vector3(52.0, 26.0, 18.0), Vector3(24.0, 12.0, -72.0), mesa_mat, Vector3(0, -18, 0))
	_add_solid_box(Vector3(20.0, 18.0, 62.0), Vector3(-48.0, 8.0, -16.0), mesa_mat, Vector3(0, 6, 0))
	_add_solid_box(Vector3(20.0, 18.0, 62.0), Vector3(52.0, 8.0, -18.0), mesa_mat, Vector3(0, -6, 0))


func _place_glb(res_path: String, pos: Vector3, yaw_deg: float = 0.0, scale_v: Vector3 = Vector3.ONE, with_collision: bool = true, tint_meshes: bool = false) -> Node3D:
	var ps := load(res_path) as PackedScene
	if ps == null:
		push_warning("mos_vespera: missing asset " + res_path)
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = scale_v
	add_child(inst)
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

	# Enterable Mos Vespera Cantina on the WEST side of the plaza (-X, facing plaza center +X)
	_place_glb(BASE + "mos_cantina.glb", Vector3(-13.5, 0.0, 1.5), -90.0, Vector3.ONE, true, true)

	# Sandstone dome houses framing plaza & alleyways
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(-11.5, 0.0, 14.0), -130.0, Vector3(1.1, 1.05, 1.1), true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(11.0, 0.0, 12.5), 145.0, Vector3(0.95, 0.95, 0.95), true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(12.5, 0.0, -10.5), 85.0, Vector3(1.0, 1.0, 1.0), true, true)
	_place_glb(BASE + "sandstone_dome_house.glb", Vector3(-13.0, 0.0, -10.0), -55.0, Vector3(0.92, 0.92, 0.92), true, true)

	# Cantilevered octagonal landing pad + parked Clone Wars light freighter!
	_place_glb(BASE + "landing_pad_and_freighter.glb", Vector3(28.5, 0.0, -3.5), 115.0, Vector3.ONE, true, true)

	# Canyon archway framing entrance from Plaza -> Combat & Deflect Training Courtyard (-Z)
	_place_glb(BASE + "canyon_arch_and_mesas.glb", Vector3(0.0, 0.0, -16.5), 0.0, Vector3.ONE, true, true)

	# Bazaar market stalls with saffron/terracotta awnings
	_place_glb(BASE + "market_stall.glb", Vector3(5.2, 0.0, 6.2), 140.0, Vector3.ONE, true, true)
	_place_glb(BASE + "market_stall.glb", Vector3(7.4, 0.0, 1.6), 96.0, Vector3.ONE, true, true)
	_place_glb(BASE + "market_stall.glb", Vector3(-5.8, 0.0, 9.8), -38.0, Vector3.ONE, true, true)

	# Moisture vaporators
	_place_glb(BASE + "moisture_vaporator.glb", Vector3(8.5, 0.0, -12.0), 25.0, Vector3.ONE, true, true)
	_place_glb(BASE + "moisture_vaporator.glb", Vector3(-17.5, 0.0, -24.0), -40.0, Vector3.ONE, true, true)

	# Warm glowing hanging street lanterns around plaza & courtyard arch
	for lpos in [
		Vector3(-6.4, 0.0, -4.8),
		Vector3(-6.4, 0.0, 6.2),
		Vector3(4.2, 0.0, -3.8),
		Vector3(14.0, 0.0, -5.8),
		Vector3(-3.8, 0.0, -13.2),
		Vector3(3.8, 0.0, -13.2),
	]:
		_place_glb(BASE + "street_lantern.glb", lpos, 0.0, Vector3.ONE, false, true)
		var l := OmniLight3D.new()
		l.position = lpos + Vector3(0.0, 3.15, -0.5)
		l.light_color = Color(1.0, 0.68, 0.30)
		l.light_energy = 1.9
		l.omni_range = 10.5
		l.omni_attenuation = 1.4
		l.shadow_enabled = false
		add_child(l)


func _place_cantina_holos() -> void:
	# Warm interior Cantina tungsten light
	var cl := OmniLight3D.new()
	cl.position = Vector3(-13.5, 4.2, 1.5)
	cl.light_color = Color(1.0, 0.72, 0.36)
	cl.light_energy = 3.2
	cl.omni_range = 16.0
	cl.shadow_enabled = false
	add_child(cl)

	# Glowing Holo-Sabacc projection cone inside Cantina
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
	add_child(holo_sabacc)

	# Glowing amber Bounty Guild holo-pyramid inside Cantina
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
	add_child(bounty_holo)

	# Spatial Cantina groove loop playing inside & fading out in the plaza
	_cantina_music = AudioStreamPlayer3D.new()
	_cantina_music.bus = &"Music"
	_cantina_music.stream = AudioDirector.get_stream("cantina_groove")
	_cantina_music.position = Vector3(-13.5, 2.0, 1.5)
	_cantina_music.unit_size = 5.5
	_cantina_music.max_distance = 24.0
	_cantina_music.volume_db = -4.0
	add_child(_cantina_music)
	if _cantina_music.stream != null:
		_cantina_music.play()


func _spawn_npcs_and_enemies() -> void:
	# Plaza patrolling citizens
	var c1 := NPC_SCENE.instantiate() as FrontierNPC
	c1.role = FrontierNPC.Role.CITIZEN_PATROL
	c1.display_name = "Moisture Trader"
	c1.position = Vector3(2.5, 0.05, 3.0)
	c1.patrol_offsets = [Vector3.ZERO, Vector3(-5.0, 0, -2.0), Vector3(-4.0, 0, 5.0), Vector3(1.5, 0, 6.0)]
	add_child(c1)

	# Cantina bartender & patrons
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
		add_child(p)

	# Waddling Gonk utility droid
	var gonk := NPC_SCENE.instantiate() as FrontierNPC
	gonk.role = FrontierNPC.Role.GONK_DROID
	gonk.display_name = "GNK-7"
	gonk.position = Vector3(1.2, 0.05, -2.4)
	gonk.patrol_offsets = [Vector3.ZERO, Vector3(6.5, 0, -1.0), Vector3(6.0, 0, -5.5), Vector3(-1.5, 0, -4.5)]
	add_child(gonk)

	# Courtyard combat Raiders & rhythmic Training Turrets (beyond canyon archway!)
	for rpos in [Vector3(-4.8, 0.05, -24.5), Vector3(5.2, 0.05, -26.2)]:
		var r := NPC_SCENE.instantiate() as FrontierNPC
		r.role = FrontierNPC.Role.RAIDER_ENEMY
		r.display_name = "Canyon Raider"
		r.position = rpos
		r.fire_interval = 2.5
		add_child(r)

	for tpos in [Vector3(-8.5, 0.05, -28.0), Vector3(8.5, 0.05, -29.5)]:
		var t := NPC_SCENE.instantiate() as FrontierNPC
		t.role = FrontierNPC.Role.TRAINING_TURRET
		t.display_name = "Sentry Turret"
		t.position = tpos
		t.fire_interval = 2.2
		t.aggro_range = 28.0
		add_child(t)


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

	var hud := HUD_SCENE.instantiate() as WildSpaceHUD
	hud.name = "HUD"
	add_child(hud)
	hud.set_hero(_hero)
	if HolonetNet.is_online_coop():
		GameEvents.session_info_changed.emit("Co-op", HolonetNet.current_room_code, HolonetNet.current_room_peers.size() + 1)
	else:
		GameEvents.session_info_changed.emit("Offline", "", 1)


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
		add_child(sc)


func _place_workbench_and_studio() -> void:
	_workbench = WORKBENCH_SCENE.instantiate() as FabricationWorkbench
	_workbench.name = "FabricationWorkbench"
	_workbench.position = Vector3(3.6, 0.0, 2.2)
	_workbench.rotation_degrees = Vector3(0.0, -52.0, 0.0)
	_workbench.open_studio_requested.connect(func() -> void: _open_studio(true))
	add_child(_workbench)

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
	# Subtle octagonal Shipyard Pad platform & walkway (separate from static freighter!)
	var pad_mat := _make_stylized_mat(Color(0.32, 0.34, 0.37), Color(0.46, 0.44, 0.40), 0.72, 0.35, 1.8)
	var trim_mat := _make_stylized_mat(Color(0.72, 0.50, 0.22), Color(0.48, 0.34, 0.16), 0.58, 0.45, 2.0)
	_add_solid_box(Vector3(10.0, 0.24, 3.8), Vector3(17.5, -0.05, 9.6), pad_mat)
	var pad_body := StaticBody3D.new()
	pad_body.name = "ShipyardOctPad"
	pad_body.position = Vector3(26.0, -0.15, 10.5)
	pad_body.collision_layer = 1 << 0
	pad_body.collision_mask = 0
	var pad_cyl := CylinderMesh.new()
	pad_cyl.top_radius = 9.5
	pad_cyl.bottom_radius = 10.2
	pad_cyl.height = 0.5
	pad_cyl.radial_segments = 8
	var pad_mi := MeshInstance3D.new()
	pad_mi.mesh = pad_cyl
	pad_mi.material_override = pad_mat
	pad_body.add_child(pad_mi)
	var pad_col := CollisionShape3D.new()
	var pad_cs := CylinderShape3D.new()
	pad_cs.radius = 9.8
	pad_cs.height = 0.5
	pad_col.shape = pad_cs
	pad_body.add_child(pad_col)
	var ring_mi := MeshInstance3D.new()
	var ring_cyl := CylinderMesh.new()
	ring_cyl.top_radius = 8.4
	ring_cyl.bottom_radius = 8.4
	ring_cyl.height = 0.54
	ring_cyl.radial_segments = 8
	ring_mi.mesh = ring_cyl
	ring_mi.material_override = trim_mat
	ring_mi.scale = Vector3(0.96, 1.0, 0.96)
	pad_body.add_child(ring_mi)
	add_child(pad_body)

	# Subtle amber Shipyard Terminal kiosk beside octagonal pad walkway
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
	add_child(term)
	_spawn_pad_ship_preview(_selected_ship_id)


func _spawn_pad_ship_preview(ship_id: String) -> void:
	if _pad_ship_node != null:
		_pad_ship_node.queue_free()
		_pad_ship_node = null
	var spec: Dictionary = ShipCatalog.get_spec(ship_id)
	var mpath: String = str(spec.get("model_path", ""))
	var min_y: float = 0.0
	var has_bounds: bool = false
	var custom_bp_obj: VoxelBlueprintData = null

	if ship_id.begins_with("custom:") and HolonetNet != null:
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if "custom:" + str(d.get("blueprint_id", "")) == ship_id:
				custom_bp_obj = VoxelBlueprintData.from_dict(d)
				var mres: Dictionary = VoxelPlateMesher.build_mesh(custom_bp_obj)
				var root_custom := Node3D.new()
				var mi := MeshInstance3D.new()
				mi.mesh = mres["mesh"]
				root_custom.add_child(mi)
				var sb := StaticBody3D.new()
				sb.name = "CustomShipSolidCollider"
				sb.collision_layer = 1 << 0
				sb.collision_mask = 0
				for cinfo in (VoxelPlateMesher.build_compound_colliders(custom_bp_obj) as Array):
					var cs := CollisionShape3D.new()
					cs.shape = cinfo["shape"]
					cs.position = cinfo["position"]
					sb.add_child(cs)
				root_custom.add_child(sb)
				var b: AABB = mres["bounds"]
				min_y = b.position.y
				has_bounds = true
				_pad_ship_node = root_custom
				break
	elif mpath != "" and ResourceLoader.exists(mpath):
		var ps := load(mpath) as PackedScene
		if ps != null:
			_pad_ship_node = ps.instantiate() as Node3D

	if _pad_ship_node != null:
		_pad_ship_node.name = "ParkedShipPreview"
		_pad_ship_node.position = Vector3(26.0, 0.10, 10.5)
		_pad_ship_node.rotation_degrees = Vector3(0.0, 125.0, 0.0)
		add_child(_pad_ship_node)

		if custom_bp_obj == null:
			# Make every GLB ship mesh physically solid (walkable wings & hulls!) + compute exact flush bottom Y
			var inv_root: Transform3D = _pad_ship_node.global_transform.affine_inverse()
			for node in _pad_ship_node.find_children("*", "MeshInstance3D", true, false):
				var mi := node as MeshInstance3D
				if mi.mesh == null:
					continue
				var aabb: AABB = mi.get_aabb()
				var to_local: Transform3D = inv_root * mi.global_transform
				for cx in 2:
					for cy in 2:
						for cz in 2:
							var corner := to_local * Vector3(
								aabb.position.x + aabb.size.x * float(cx),
								aabb.position.y + aabb.size.y * float(cy),
								aabb.position.z + aabb.size.z * float(cz)
							)
							if not has_bounds or corner.y < min_y:
								min_y = corner.y
								has_bounds = true
				mi.create_trimesh_collision()
				for child in mi.get_children():
					if child is StaticBody3D:
						var sb_g := child as StaticBody3D
						sb_g.collision_layer = 1 << 0
						sb_g.collision_mask = 0

		# Sit ship flush onto octagonal pad top surface (PAD_TOP_Y = 0.10)
		var pad_top_y: float = 0.10
		_pad_ship_node.position.y = pad_top_y - (min_y if has_bounds else 0.0) + 0.02


func _cycle_pad_ship() -> void:
	_selected_ship_id = ShipCatalog.get_next_ship_id(_selected_ship_id)
	if _hero != null:
		_hero.equipped_ship_id = _selected_ship_id
		_hero.commit_hero_progress()
	if HolonetNet != null:
		HolonetNet.active_hero["equipped_ship"] = _selected_ship_id
	_spawn_pad_ship_preview(_selected_ship_id)
	var spec: Dictionary = ShipCatalog.get_spec(_selected_ship_id)
	GameEvents.toast_message.emit("Docked ship: %s (%s)" % [str(spec["name"]), str(spec["class_label"])])


func _process(_delta: float) -> void:
	if _hero == null:
		return
	var next_near: String = ""
	var prompt: String = ""
	if _hero.global_position.distance_to(PAD_TERMINAL_POS) <= 3.2:
		next_near = "terminal"
		var cur_spec: Dictionary = ShipCatalog.get_spec(_selected_ship_id)
		prompt = "Cycle ship (%s)" % str(cur_spec["name"])
	elif _hero.global_position.distance_to(PAD_BOARD_POS) <= 6.2:
		next_near = "board"
		var b_spec: Dictionary = ShipCatalog.get_spec(_selected_ship_id)
		prompt = "Board %s" % str(b_spec["name"]) if bool(b_spec.get("walkable", false)) else "Launch %s to orbit" % str(b_spec["name"])
	if next_near != _ship_station_near:
		_ship_station_near = next_near
		if next_near != "":
			GameEvents.interact_prompt_changed.emit(true, prompt)
		else:
			GameEvents.interact_prompt_changed.emit(false, "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_studio"):
		if _studio != null and not _studio.visible:
			_open_studio(false)
	elif event.is_action_pressed("interact") and _ship_station_near != "":
		if _ship_station_near == "terminal":
			_cycle_pad_ship()
			var cur_spec: Dictionary = ShipCatalog.get_spec(_selected_ship_id)
			GameEvents.interact_prompt_changed.emit(true, "Cycle ship (%s)" % str(cur_spec["name"]))
		elif _ship_station_near == "board":
			var b_spec: Dictionary = ShipCatalog.get_spec(_selected_ship_id)
			if HolonetNet != null:
				HolonetNet.active_hero["equipped_ship"] = _selected_ship_id
			GameEvents.interact_prompt_changed.emit(false, "")
			if bool(b_spec.get("walkable", false)):
				get_tree().change_scene_to_file("res://scenes/ships/walkable_ship_interior.tscn")
			else:
				get_tree().change_scene_to_file("res://scenes/worlds/space/orbit_arena.tscn")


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


func _wire_coop_networking() -> void:
	HolonetNet.peer_joined_room.connect(_on_peer_joined_room)
	HolonetNet.peer_left_room.connect(_on_peer_left_room)
	HolonetNet.peer_state_received.connect(_on_peer_state_received)
	HolonetNet.peer_combat_received.connect(_on_peer_combat_received)
	HolonetNet.local_revived.connect(_on_local_revived)
	# Spawn any squadmates already inside the room when we entered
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
