extends SceneTree

# Vulkan GPU visual capture for Batch 4 (12 playtest features & fixes):
#   b4_01_venator_sealed_roof.png      — Top angle on Venator confirming ZERO gap/void between red wings & roof
#   b4_02_venator_sealed_hangar.png    — Inside Venator Hangar Bay confirming solid sealed side walls & grating floor
#   b4_03_dual_ships_capital_and_pad.png — Wide shot showing BOTH Capital Ship on Drydock AND YT-1300 on Pad 1
#   b4_04_death_overlay_and_collapse.png — Collapsed hero + crimson "DEFEATED" overlay
#   b4_05_force_shrine_mastery_bar.png — Force Shrine UI w/ continuous Mastery bar, Level cap, Double/Triple Jump & TK

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run")


func _wait_frames(n: int = 8) -> void:
	for _i in n:
		await process_frame


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = OUT_DIR + "/" + filename
	img.save_png(path)
	print("SAVED_B4: ", path)


func _run() -> void:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	var guard: int = 0
	while (not bool(mv.get("_world_built")) or mv.get("_boot_layer") != null) and guard < 260:
		await process_frame
		guard += 1
	await _wait_frames(16)

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 45000.0
	root.add_child(cam)
	var hero := mv.get("_hero") as CharacterBody3D

	# 1. Dual ships: YT-1300 on Pad 1 + Venator Star Destroyer on East Capital Drydock!
	mv.call("_deploy_ship_by_id", "yt1300")
	mv.call("_deploy_ship_by_id", "venator_destroyer")
	await _wait_frames(14)
	var ven := mv.get("_capital_ship") as CharacterBody3D
	var pad := mv.get("_pad_ship") as CharacterBody3D

	# b4_01: Top angle on Venator dorsal roof confirming ZERO gap/trench!
	cam.global_position = ven.global_transform * Vector3(52.0, 58.0, 58.0)
	cam.look_at(ven.global_transform * Vector3(0.0, 12.0, -8.0), Vector3.UP)
	cam.current = true
	await _wait_frames(10)
	await _save_shot("b4_01_venator_sealed_roof.png")

	# b4_02: Inside Venator sealed Hangar Bay showing solid armored side walls + grating floor + glowing pad lines!
	cam.global_position = ven.global_transform * Vector3(-11.0, 5.8, 34.0)
	cam.look_at(ven.global_transform * Vector3(1.0, 3.0, -4.0), Vector3.UP)
	cam.current = true
	await _wait_frames(10)
	await _save_shot("b4_02_venator_sealed_hangar.png")

	# b4_03: Wide elevated shot showing BOTH Pad 1 YT-1300 AND East Drydock Venator simultaneously!
	var mid_p: Vector3 = pad.global_position.lerp(ven.global_position, 0.48)
	cam.global_position = Vector3(10.0, 52.0, 122.0)
	cam.look_at(mid_p + Vector3(0.0, 8.0, -10.0), Vector3.UP)
	cam.current = true
	await _wait_frames(10)
	await _save_shot("b4_03_dual_ships_capital_and_pad.png")

	# b4_04: Death collapse pose + full-screen crimson "DEFEATED" overlay!
	hero.global_position = Vector3(0.0, 0.25, 7.5)
	hero.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	cam.global_position = hero.global_position + Vector3(2.8, 2.2, 3.8)
	cam.look_at(hero.global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP)
	cam.current = true
	hero.call("_on_died")
	await _wait_frames(38)
	await _save_shot("b4_04_death_overlay_and_collapse.png")
	hero.call("respawn_at_start", Vector3(0.0, 0.25, 7.5))

	# b4_05: Force Shrine UI showing continuous Force Mastery bar, Level cap, Double/Triple Jump & TK lift!
	var hstats = hero.get("stats")
	hstats.level = 5
	hstats.force_mastery = 480.0
	hstats.force_rank = 3
	hstats.force_xp = 240
	var shrine_ui := mv.get("_shrine_ui") as Control
	var shrine_n := mv.get("_kessara_shrine") as Node3D
	if shrine_ui != null:
		mv.call("_open_m5_modal", shrine_ui)
		shrine_ui.call("open_shrine", hero, shrine_n)
	await _wait_frames(10)
	await _save_shot("b4_05_force_shrine_mastery_bar.png")

	print("BATCH4_CAPTURE_DONE pad=", pad != null, " ven=", ven != null)
	cam.queue_free()
	mv.queue_free()
	quit(0)
