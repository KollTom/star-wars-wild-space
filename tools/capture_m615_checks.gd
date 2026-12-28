extends SceneTree

# Background visual verification capture script for M6.1.5.
# Dynamically loads scenes after frame 1 so [autoload] singletons are initialized.
# Run silently off-screen with:
#   Godot_v4.7.2-stable_win64_console.exe --path . --windowed --resolution 1280x720 --position -2400,-2400 --script res://tools/capture_m615_checks.gd

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/6d4638be-82e4-4beb-acfb-835c01f63dfd"


func _initialize() -> void:
	await _run()
	quit(0)


func _save(fname: String) -> void:
	for _i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		var path: String = OUT_DIR + "/" + fname
		img.save_png(path)
		print("SAVED: %s (%dx%d)" % [fname, img.get_width(), img.get_height()])
	else:
		printerr("FAILED_IMAGE: " + fname)


func _run() -> void:
	await process_frame
	var kt := load("res://scripts/worlds/kessara_terrain_builder.gd") as GDScript
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	for _i in 12:
		await process_frame

	var hero := scene.get("_hero") as CharacterBody3D
	var hud := scene.get("_hud") as CanvasLayer

	# 1. 1P Lightsaber + Gloved Hand
	hero.set("is_first_person", true)
	hero.call("_apply_camera_mode")
	hero.call("switch_weapon", 0)
	var s3p: Node = hero.get("saber_3p")
	if s3p != null:
		s3p.call("set_ignited", true, true)
	var fp: Node = hero.get("fp_rig")
	if fp != null:
		fp.call("set_saber_ignited", true)
	hero.global_position = Vector3(0.0, 0.15, 7.5)
	hero.set("_yaw", 0.0)
	hero.set("_pitch", -0.05)
	await _save("m615_1p_saber_hand.png")

	# 2. 1P Blaster ADS (eye-level sight alignment + both hands)
	hero.call("switch_weapon", 1)
	if fp != null:
		fp.call("set_blocking", true)
	hero.set("is_blocking", true)
	for _k in 24:
		if fp != null:
			fp.call("update_motion", 0.016, 0.0, true)
	await _save("m615_1p_blaster_ads.png")
	if fp != null:
		fp.call("set_blocking", false)
	hero.set("is_blocking", false)

	# 3. Hand-drawn Nano Banana Planet Surface Map (zoomed 1.25x with markers)
	scene.call("_open_surface_map")
	var smap := scene.get("_surface_map") as Control
	if smap != null:
		smap.call("_set_zoom", 1.25)
	await _save("m615_planet_map.png")
	scene.call("_close_surface_map")

	# Hide HUD for clean world camera shots
	if hud != null:
		hud.visible = false
	var cam := Camera3D.new()
	cam.fov = 58.0
	cam.far = 2400.0
	scene.add_child(cam)
	cam.current = true

	# 4. Wide elevated aerial shot of Kessara periodic terrain + Mos Vespera + gorge + nature
	cam.global_position = Vector3(-92.0, 82.0, 128.0)
	cam.look_at(Vector3(18.0, -2.0, -24.0), Vector3.UP)
	await _save("m615_kessara_aerial.png")

	# 5. Twin-Spire Dune Oasis + turquoise water + palms + enterable waystation house
	var oy: float = float(kt.call("sample_height", 260.0, -260.0))
	cam.global_position = Vector3(222.0, oy + 16.0, -222.0)
	cam.look_at(Vector3(276.0, oy + 1.0, -276.0), Vector3.UP)
	await _save("m615_oasis_house.png")

	# 6. Cleared Mos Vespera stairs, open north turret courtyard & enterable dome house
	cam.global_position = Vector3(8.5, 4.2, 6.5)
	cam.look_at(Vector3(-6.0, 1.8, -11.5), Vector3.UP)
	await _save("m615_mos_vespera_stairs.png")

	# 7. Interior of Enterable Dome House (walkable doorway & furnished room)
	cam.global_position = Vector3(11.0, 1.75, -1.5)
	cam.look_at(Vector3(11.0, 1.2, 4.0), Vector3.UP)
	await _save("m615_house_interior.png")

	scene.queue_free()
	await process_frame
