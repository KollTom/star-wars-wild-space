extends SceneTree

# Vulkan GPU visual capture for M6.4 — Ignis Prime & Virelia Gold-Bar Overhaul (8 shots!)

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run")


func _wait_frames(n: int = 12) -> void:
	for _i in n:
		await process_frame


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = OUT_DIR + "/" + filename
	img.save_png(path)
	print("SAVED_M64: ", path)


func _run() -> void:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	var guard: int = 0
	while (not bool(mv.get("_world_built")) or mv.get("_boot_layer") != null) and guard < 280:
		await process_frame
		guard += 1
	await _wait_frames(12)

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 45000.0
	root.add_child(cam)
	cam.current = true
	var hud := mv.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	# Move ship out of frame for pure town/concept views
	var ship := mv.get("_active_ship") as Node3D
	if ship != null:
		ship.global_position = Vector3(26.0, 0.4, 10.5)

	# --- IGNIS PRIME ---
	mv.call("_switch_active_planet_surface", "ignis")
	await _wait_frames(14)

	# m64_01: 1:1 Hero angle matching concept_ignis_cinderforge!
	cam.global_position = Vector3(-16.0, 14.5, 22.0)
	cam.look_at(Vector3(3.0, 4.5, -24.0), Vector3.UP)
	await _wait_frames(12)
	await _save_shot("m64_01_ignis_cinderforge_hero_angle.png")

	# m64_02: Close-up of Cinderforge plaza, market stalls, NPCs (verify limbs/orientation!), bridge & lava river!
	cam.global_position = Vector3(6.5, 3.6, 12.0)
	cam.look_at(Vector3(-6.0, 1.8, -5.0), Vector3.UP)
	await _wait_frames(10)
	await _save_shot("m64_02_ignis_town_npcs_and_bridge.png")

	# m64_03: Secondary town Slag Harbor (-280, -260) w/ Foundry Hall, NPCs & Vehicle Spawner!
	var ig_cls := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var sh_y: float = float(ig_cls.call("sample_height", -280.0, -260.0))
	cam.global_position = Vector3(-262.0, sh_y + 8.5, -236.0)
	cam.look_at(Vector3(-280.0, sh_y + 1.8, -260.0), Vector3.UP)
	await _wait_frames(10)
	await _save_shot("m64_03_ignis_slag_harbor_town.png")

	# m64_04: Live Ignis Surface Map with 1:1 aligned pins!
	var smap := mv.get("_surface_map") as Control
	if smap != null:
		smap.call("reload_map_textures")
		smap.call("set_markers", Vector3.ZERO, 0.0, Vector3(26.0, 0.0, 10.5), true, Vector3(-6.2, 0.0, 8.0), true, "ignis")
		mv.call("_open_surface_map")
		smap.set("zoom", 1.0)
		smap.set("pan_offset", Vector2.ZERO)
		smap.call("_set_zoom", 1.0)
		await _wait_frames(10)
		await _save_shot("m64_04_ignis_surface_map_pins.png")
		mv.call("_close_surface_map")
		await _wait_frames(4)

	# --- VIRELIA ---
	mv.call("_switch_active_planet_surface", "virelia")
	await _wait_frames(14)

	# m64_05: Sylvan Spire Sanctuary hero view!
	cam.global_position = Vector3(-16.0, 13.5, 22.0)
	cam.look_at(Vector3(2.0, 4.5, -22.0), Vector3.UP)
	await _wait_frames(12)
	await _save_shot("m64_05_virelia_sylvan_hero_angle.png")

	# m64_06: Close-up of Sylvan Spire plaza, NPCs, canopy trees, ritual pool & Kyber temple!
	cam.global_position = Vector3(8.0, 3.8, 13.0)
	cam.look_at(Vector3(-5.0, 2.2, -10.0), Vector3.UP)
	await _wait_frames(10)
	await _save_shot("m64_06_virelia_town_npcs_and_temple.png")

	# m64_07: Secondary town Mistwood Canopy Village (-290, -250) w/ Sanctuary Lodge, NPCs & Vehicle Spawner!
	var vr_cls := load("res://scripts/worlds/virelia_terrain_builder.gd") as GDScript
	var mv_y: float = float(vr_cls.call("sample_height", -290.0, -250.0))
	cam.global_position = Vector3(-270.0, mv_y + 9.0, -224.0)
	cam.look_at(Vector3(-290.0, mv_y + 2.0, -250.0), Vector3.UP)
	await _wait_frames(10)
	await _save_shot("m64_07_virelia_mistwood_village.png")

	# m64_08: Live Virelia Surface Map with 1:1 aligned pins!
	if smap != null:
		smap.call("reload_map_textures")
		smap.call("set_markers", Vector3.ZERO, 0.0, Vector3(26.0, 0.0, 10.5), true, Vector3(-6.2, 0.0, 8.0), true, "virelia")
		mv.call("_open_surface_map")
		smap.set("zoom", 1.0)
		smap.set("pan_offset", Vector2.ZERO)
		smap.call("_set_zoom", 1.0)
		await _wait_frames(10)
		await _save_shot("m64_08_virelia_surface_map_pins.png")
		mv.call("_close_surface_map")

	print("M64_CAPTURE_DONE")
	cam.queue_free()
	mv.queue_free()
	quit(0)
