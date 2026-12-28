extends SceneTree

# Silent off-screen visual verification captures for distant planets + M6.1.6 Character Customizer:
# Run with: --windowed --resolution 1280x720 --position -2400,-2400

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await process_frame
	await process_frame

	# 1. Main Menu Hero Creator showing live 3D drag-to-orbit turntable + Appearance customizer tab!
	var mm := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate() as Control
	root.add_child(mm)
	for i in 6:
		await process_frame
	mm.call("_open_create_hero")
	mm.call("_apply_preset", "nira_sol")
	mm.call("_set_create_tab", true)
	await _wait_and_save("m616_main_menu_customizer.png")
	mm.queue_free()
	await process_frame

	# 2. Load Mos Vespera for orbital distant-planet spacing, Wardrobe modal, and 1P glove tint!
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	for i in 6:
		await process_frame

	var hero := scene.get("_hero") as CharacterBody3D
	var hud := scene.get("_hud") as CanvasLayer
	var fhud := scene.get("_flight_hud") as CanvasLayer
	var ship := scene.get("_active_ship") as Node3D

	# 2a. Distant Planets in High Orbit (4.2km out, stars behind!)
	var cam := Camera3D.new()
	cam.fov = 72.0
	cam.far = 8500.0
	scene.add_child(cam)
	cam.current = true
	if hud != null:
		hud.visible = false
	if ship != null:
		ship.set("is_landed", false)
		ship.set("pilot_active", true)
		ship.global_position = Vector3(0.0, 600.0, 120.0)
		scene.set("_player_mode", "pilot")
	if fhud != null:
		fhud.visible = true
	cam.global_position = Vector3(-120.0, 645.0, 220.0)
	cam.look_at(Vector3(1600.0, 620.0, -400.0), Vector3.UP)
	await _wait_and_save("m616_orbit_distant_planets.png")

	# 2b. In-World Wardrobe Mirror UI showcasing Twi'lek customizer (cyan skin, lekku, poncho OFF, amethyst saber!)
	scene.set("_player_mode", "foot")
	if fhud != null:
		fhud.visible = false
	if hud != null:
		hud.visible = true
	var twilek_app := {
		"skin_id": "twilek_cyan", "hair_style": "lekku", "hair_color": "platinum",
		"outfit_primary": "ivory", "outfit_accent": "cobalt", "glove_color": "crimson_wrap",
		"eye_color": "violet", "show_poncho": false, "kyber_id": "amethyst",
	}
	if hero != null:
		hero.call("apply_appearance", twilek_app, false)
	var wardrobe := scene.get("_wardrobe_ui") as Control
	if wardrobe != null:
		wardrobe.call("set_appearance", twilek_app, false)
		scene.call("_open_m5_modal", wardrobe)
	await _wait_and_save("m616_wardrobe_twilek_preset.png")

	# 2c. First-Person view holding lightsaber verifying custom crimson_wrap gloves + ivory sleeve + amethyst blade!
	scene.call("_close_m5_modals")
	cam.current = false
	if hero != null:
		hero.set("is_first_person", true)
		hero.call("_apply_camera_mode")
		hero.global_position = Vector3(0.0, 0.15, 7.5)
	await _wait_and_save("m616_custom_1p_gloves.png")

	scene.queue_free()
	await process_frame
	print("M616_CAPTURES_DONE")
	quit(0)


func _wait_and_save(fname: String) -> void:
	for i in 12:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		var err: Error = img.save_png(OUT_DIR + fname)
		print("SAVED %s err=%d size=%dx%d" % [fname, err, img.get_width(), img.get_height()])
	else:
		push_error("NULL image for " + fname)
