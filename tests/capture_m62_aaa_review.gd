extends SceneTree

# Captures 12 AAA visual verification PNGs for M6.2 + curved-planet fix + M6.1.6 front turntable re-check.
# Run with: godot --path . --windowed --resolution 1280x720 --position -2400,-2400 --script res://tests/capture_m62_aaa_review.gd

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review/"


func _initialize() -> void:
	await _run()
	quit(0)


func _wait_frames(n: int = 4) -> void:
	for i in n:
		await process_frame


func _save(fname: String) -> void:
	await _wait_frames(5)
	var img: Image = root.get_texture().get_image()
	if img != null:
		var p: String = OUT_DIR + fname
		img.save_png(p)
		print("SAVED: ", p)
	else:
		print("ERR null image: ", fname)


func _clear_current(scene: Node) -> void:
	var c := root.get_camera_3d()
	if c != null:
		c.current = false


func _make_cam(parent: Node, pos: Vector3, look_at_pos: Vector3, fov: float = 55.0) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.near = 0.08
	cam.far = 9000.0
	parent.add_child(cam)
	cam.global_position = pos
	cam.look_at(look_at_pos, Vector3.UP)
	cam.current = true
	return cam


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await _wait_frames(8)

	var ship := scene.get("_active_ship") as CharacterBody3D
	var hud := scene.get("_hud") as CanvasLayer
	var fhud := scene.get("_flight_hud") as CanvasLayer
	var hero := scene.get("_hero") as CharacterBody3D
	if hud != null:
		hud.visible = false
	if fhud != null:
		fhud.visible = false

	# 1. Curved Kessara desert horizon with landed YT-1300 (verify NO flat baseplate & ship curves properly!)
	scene.call("_spawn_active_ship", "yt1300")
	await _wait_frames(3)
	var cam := _make_cam(scene, Vector3(6.0, 9.5, 40.0), Vector3(26.8, 3.0, 10.6), 58.0)
	await _save("01_curved_kessara_with_ship.png")

	# 2. Curved Ignis Prime lava surface
	scene.set("_current_system_planet", "ignis")
	scene.call("_switch_active_planet_surface", "ignis")
	cam.global_position = Vector3(0.0, 18.0, 52.0)
	cam.look_at(Vector3(0.0, 2.0, -35.0), Vector3.UP)
	await _save("02_curved_ignis_surface.png")
	scene.set("_current_system_planet", "kessara")
	scene.call("_switch_active_planet_surface", "kessara")

	# 3. YT-1300 Walkable Cabin Interior (concept_02 check!)
	ship.global_position = Vector3(26.8, 0.12 + float(ship.get("bottom_offset")) + 0.02, 10.6)
	ship.rotation_degrees = Vector3(0.0, -64.0, 0.0)
	await _wait_frames(2)
	var cab_cam := _make_cam(ship, ship.to_global(Vector3(1.1, 1.55, 4.15)), ship.to_global(Vector3(-0.6, 1.05, -2.5)), 66.0)
	cab_cam.cull_mask = 1
	await _save("03_yt1300_cabin_concept02.png")
	cab_cam.queue_free()

	# 4. Fighter 1P Cockpit over Ignis Prime in high orbit (concept_04 check!)
	scene.call("_spawn_active_ship", "xwing")
	ship.set("is_landed", false)
	ship.set("autopilot_enabled", true)
	ship.global_position = Vector3(0.0, 620.0, 260.0)
	ship.rotation_degrees = Vector3(-18.0, 12.0, 0.0)
	scene.set("_current_system_planet", "ignis")
	scene.call("_switch_active_planet_surface", "ignis")
	scene.call("_rebuild_planet_corridor_beacons")
	scene.call("_enter_pilot_mode")
	ship.set("is_cockpit_cam", true)
	ship.call("_apply_camera_mode")
	if fhud != null:
		fhud.visible = true
	cam.current = false
	await _wait_frames(8)
	await _save("04_cockpit_fighter_ignis_concept04.png")

	# 5a. TIE/IN 1P Cockpit
	scene.call("_spawn_active_ship", "tie_in")
	ship.set("is_landed", false)
	ship.global_position = Vector3(0.0, 620.0, 260.0)
	ship.rotation_degrees = Vector3(-12.0, -14.0, 0.0)
	scene.call("_enter_pilot_mode")
	ship.set("is_cockpit_cam", true)
	ship.call("_apply_camera_mode")
	await _wait_frames(8)
	await _save("05a_cockpit_tie_in.png")

	# 5b. Venator Capital Bridge 1P Cockpit overlooking Kessara canyon!
	scene.set("_current_system_planet", "kessara")
	scene.call("_switch_active_planet_surface", "kessara")
	scene.call("_spawn_active_ship", "venator_destroyer")
	ship.rotation_degrees = Vector3(-8.0, 118.0, 0.0)
	scene.call("_enter_pilot_mode")
	ship.set("is_cockpit_cam", true)
	ship.call("_apply_camera_mode")
	await _wait_frames(8)
	await _save("05b_cockpit_venator_bridge.png")

	# Exit pilot mode cleanly & hide FlightHUD for exterior showcase shots
	ship.call("exit_pilot_seat")
	scene.set("_player_mode", "foot")
	if fhud != null:
		fhud.visible = false
	if hero != null:
		hero.visible = false

	# 6. Fleet Fighters Showcase — crisp high-orbit space, FRONT 3/4 angles!
	scene.set_process(false)
	var showcase := Node3D.new()
	showcase.name = "AAAShowcase"
	scene.add_child(showcase)
	showcase.global_position = Vector3(2400.0, 620.0, -2400.0)
	ship.global_position = Vector3(2400.0, 620.0, -2400.0)
	var wenv := scene.get("_world_env") as Environment
	if wenv != null:
		wenv.fog_enabled = false
		wenv.background_mode = Environment.BG_COLOR
		wenv.background_color = Color(0.012, 0.016, 0.030)
	var stars := scene.get("_stars_mesh") as Node3D
	if stars != null:
		stars.visible = true
		stars.global_position = showcase.global_position
	var fleet_list := [
		["res://assets/models/ships/ship_xwing.glb", Vector3(-18, 2, -2), 148.0],
		["res://assets/models/ships/ship_tie_in.glb", Vector3(-4, 3, -4), -152.0],
		["res://assets/models/ships/ship_delta7.glb", Vector3(10, 2, -2), 156.0],
		["res://assets/models/ships/ship_firespray.glb", Vector3(24, 2, -4), -146.0],
		["res://assets/models/ships/ship_uwing.glb", Vector3(-12, -5, 10), 154.0],
		["res://assets/models/ships/ship_wildspace_custom.glb", Vector3(12, -4, 10), -150.0],
	]
	for item in fleet_list:
		var inst := (load(str(item[0])) as PackedScene).instantiate() as Node3D
		inst.position = item[1]
		inst.rotation_degrees = Vector3(6.0, float(item[2]), 0.0)
		showcase.add_child(inst)
	var sc_sun := DirectionalLight3D.new()
	sc_sun.rotation_degrees = Vector3(-28, -32, 0)
	sc_sun.light_energy = 1.1
	showcase.add_child(sc_sun)
	var sc_fill := DirectionalLight3D.new()
	sc_fill.rotation_degrees = Vector3(-12, 145, 0)
	sc_fill.light_color = Color(0.55, 0.72, 0.96)
	sc_fill.light_energy = 0.55
	showcase.add_child(sc_fill)
	cam = _make_cam(showcase, showcase.global_position + Vector3(2, 12, 42), showcase.global_position + Vector3(2, 0, 1), 50.0)
	await _save("06_fleet_fighters_showcase.png")

	# 7. Massive Capital Ships Showcase (CR90 64m, Arquitens 105m, Venator 185m + 12m X-Wing in crisp space!)
	for ch in showcase.get_children():
		ch.queue_free()
	await _wait_frames(2)
	var cr90 := (load("res://assets/models/ships/ship_cr90_corvette.glb") as PackedScene).instantiate() as Node3D
	cr90.position = Vector3(-88, -16, 26)
	cr90.rotation_degrees = Vector3(0, -132, 0)
	showcase.add_child(cr90)
	var arq := (load("res://assets/models/ships/ship_arquitens_cruiser.glb") as PackedScene).instantiate() as Node3D
	arq.position = Vector3(6, 12, -16)
	arq.rotation_degrees = Vector3(0, -136, 0)
	showcase.add_child(arq)
	var ven := (load("res://assets/models/ships/ship_venator_destroyer.glb") as PackedScene).instantiate() as Node3D
	ven.position = Vector3(98, 44, -84)
	ven.rotation_degrees = Vector3(0, -132, 0)
	showcase.add_child(ven)
	var xw_scale_ref := (load("res://assets/models/ships/ship_xwing.glb") as PackedScene).instantiate() as Node3D
	xw_scale_ref.position = Vector3(-42, 34, 24)
	xw_scale_ref.rotation_degrees = Vector3(0, -132, 0)
	showcase.add_child(xw_scale_ref)
	var cs_sun := DirectionalLight3D.new()
	cs_sun.rotation_degrees = Vector3(-26, -42, 0)
	cs_sun.light_energy = 0.85
	showcase.add_child(cs_sun)
	var cs_fill := DirectionalLight3D.new()
	cs_fill.rotation_degrees = Vector3(-12, 140, 0)
	cs_fill.light_color = Color(0.48, 0.68, 0.96)
	cs_fill.light_energy = 0.45
	showcase.add_child(cs_fill)
	cam = _make_cam(showcase, showcase.global_position + Vector3(-155, 58, 160), showcase.global_position + Vector3(22, 14, -22), 52.0)
	await _save("07_capital_ships_massive.png")

	# 8. Speeders Closeup (74-Z connected steering stem, X-34 Landspeeder, Repulsor Skiff)
	for ch in showcase.get_children():
		ch.queue_free()
	await _wait_frames(2)
	showcase.global_position = Vector3(0.0, 160.0, -320.0)
	ship.global_position = Vector3(0.0, 160.0, -320.0)
	if wenv != null:
		wenv.fog_enabled = true
		wenv.background_mode = Environment.BG_SKY
	var sp_sun := DirectionalLight3D.new()
	sp_sun.rotation_degrees = Vector3(-30, -35, 0)
	sp_sun.light_energy = 2.6
	showcase.add_child(sp_sun)
	var floor_mi := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(28, 0.2, 18)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.58, 0.44, 0.32)
	fbm.material = fmat
	floor_mi.mesh = fbm
	floor_mi.position = Vector3(0, -0.5, 0)
	showcase.add_child(floor_mi)
	var s74 := (load("res://assets/models/vehicles/speeder_74z.glb") as PackedScene).instantiate() as Node3D
	s74.position = Vector3(-4.2, 0.5, 0.0)
	s74.rotation_degrees = Vector3(0, 58, 0)
	showcase.add_child(s74)
	var sx34 := (load("res://assets/models/vehicles/landspeeder_x34.glb") as PackedScene).instantiate() as Node3D
	sx34.position = Vector3(0.4, 0.4, -0.5)
	sx34.rotation_degrees = Vector3(0, 32, 0)
	showcase.add_child(sx34)
	var sskiff := (load("res://assets/models/vehicles/repulsor_skiff.glb") as PackedScene).instantiate() as Node3D
	sskiff.position = Vector3(5.2, 0.4, 0.4)
	sskiff.rotation_degrees = Vector3(0, -28, 0)
	showcase.add_child(sskiff)
	cam = _make_cam(showcase, showcase.global_position + Vector3(-2.6, 2.3, 7.6), showcase.global_position + Vector3(-0.2, 0.7, 0.0), 48.0)
	await _save("08_speeders_closeup.png")

	# 9. Orbital Planets All 3 (Kessara, Ignis Prime lava, Virelia emerald canopy in crisp deep space!)
	for ch in showcase.get_children():
		ch.queue_free()
	await _wait_frames(2)
	showcase.global_position = Vector3(2800.0, 900.0, -2800.0)
	ship.global_position = Vector3(2800.0, 900.0, -2800.0)
	if wenv != null:
		wenv.fog_enabled = false
		wenv.background_mode = Environment.BG_COLOR
		wenv.background_color = Color(0.010, 0.013, 0.025)
	var belt := scene.find_child("OrbitAsteroidBelt", true, false) as Node3D
	if belt != null:
		belt.visible = false
	if stars != null:
		stars.visible = true
		stars.global_position = showcase.global_position
	var psh := load("res://assets/shaders/orbital_planet.gdshader") as Shader
	var ash := load("res://assets/shaders/orbital_atmo.gdshader") as Shader
	var p_sun := DirectionalLight3D.new()
	p_sun.rotation_degrees = Vector3(-18, -50, 0)
	p_sun.light_energy = 0.45
	showcase.add_child(p_sun)
	var old_sun := scene.get("_sun_light") as DirectionalLight3D
	var saved_sun_e: float = old_sun.light_energy if old_sun != null else 2.52
	if old_sun != null:
		old_sun.light_energy = 1.35
	var p_configs := [
		[0, Vector3(-230, 0, 0), Color(0.95, 0.68, 0.42)],
		[1, Vector3(0, 0, 0), Color(0.96, 0.36, 0.14)],
		[2, Vector3(230, 0, 0), Color(0.38, 0.84, 0.72)],
	]
	for pc in p_configs:
		var orb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 90.0; sp.height = 180.0; sp.radial_segments = 48; sp.rings = 28
		var pm := ShaderMaterial.new()
		pm.shader = psh
		pm.set_shader_parameter("planet_type", int(pc[0]))
		pm.set_shader_parameter("sun_dir", Vector3(0.65, 0.3, 0.68))
		sp.material = pm
		orb.mesh = sp
		orb.position = pc[1]
		showcase.add_child(orb)
		var halo := MeshInstance3D.new()
		var hsp := SphereMesh.new()
		hsp.radius = 96.0; hsp.height = 192.0; hsp.radial_segments = 32; hsp.rings = 18
		var hm := ShaderMaterial.new()
		hm.shader = ash
		hm.set_shader_parameter("atmo_color", pc[2])
		hm.set_shader_parameter("intensity", 1.35)
		hm.set_shader_parameter("sun_dir", Vector3(0.65, 0.3, 0.68))
		hsp.material = hm
		halo.mesh = hsp
		halo.position = pc[1]
		showcase.add_child(halo)
	cam = _make_cam(showcase, showcase.global_position + Vector3(0, 10, 440), showcase.global_position, 54.0)
	await _save("09_orbital_planets_all3.png")
	if old_sun != null:
		old_sun.light_energy = saved_sun_e
	showcase.queue_free()
	scene.set_process(true)

	# 10. M6.1.6 Character Customizer front-facing turntable re-check
	var custom_layer := CanvasLayer.new()
	custom_layer.layer = 40
	root.add_child(custom_layer)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.055, 0.065, 1.0)
	custom_layer.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	custom_layer.add_child(cc)
	var panel := (load("res://scripts/ui/character_customizer_panel.gd") as GDScript).new(true) as Control
	panel.call("set_appearance", {
		"skin_id": "twilek_cyan", "hair_style": "lekku", "hair_color": "platinum",
		"outfit_primary": "ivory", "outfit_accent": "cobalt", "glove_color": "beskar_grey",
		"eye_color": "violet", "show_poncho": false, "kyber_id": "amethyst",
	}, false)
	cc.add_child(panel)
	await _wait_frames(12)
	await _save("10_m616_customizer_front.png")
	custom_layer.queue_free()

	# 11. ShipyardSelectorUI (/unslop) preview
	var sy_layer := CanvasLayer.new()
	sy_layer.layer = 41
	root.add_child(sy_layer)
	var sbg := ColorRect.new()
	sbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sbg.color = Color(0.03, 0.03, 0.035, 0.72)
	sy_layer.add_child(sbg)
	var scc := CenterContainer.new()
	scc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sy_layer.add_child(scc)
	var sy := (load("res://scripts/ui/shipyard_selector_ui.gd") as GDScript).new() as Control
	sy.call("open_terminal", "yt1300", "Venator Star Destroyer")
	scc.add_child(sy)
	await _wait_frames(6)
	await _save("11_shipyard_selector_ui.png")
	sy_layer.queue_free()

	scene.queue_free()
	await _wait_frames(2)
	print("DONE ALL M6.2 AAA REVIEW CAPTURES")
