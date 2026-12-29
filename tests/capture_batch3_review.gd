extends SceneTree

# Vulkan GPU visual capture for Batch 3 (10 fixes):
#   b3_01_capital_on_ground_entry.png   — CR90 resting flush on East Capital Fleet Drydock apron w/ Boarding Ramp & open Hangar
#   b3_02_capital_hangar_with_xwing.png — Inside CR90 open Hangar Bay w/ X-Wing parked on illuminated pad + Grand Ramp to Bridge
#   b3_03_workbench_studio_weapon.png   — Workbench 3D Outfitter w/ aligned optic/barrel/core on blaster_frontier.glb (zero clipping)
#   b3_04_workbench_2d_fit.png          — Workbench 2D Voxel Sculptor tab fitting cleanly inside 1280x720 (zero clipping)
#   b3_05_aaa_companion_droid.png       — Crisp AAA droid_astromech.glb hovering beside hero in Mos Vespera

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
	print("SAVED_B3: ", path)


func _run() -> void:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	var guard: int = 0
	while (not bool(mv.get("_world_built")) or mv.get("_boot_layer") != null) and guard < 240:
		await process_frame
		guard += 1
	await _wait_frames(18)

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 4000.0
	root.add_child(cam)
	var hero := mv.get("_hero") as CharacterBody3D

	# 1. Ground-spawned CR90 Corvette resting flush on East Capital Fleet Drydock Apron!
	mv.call("_deploy_ship_by_id", "cr90_corvette")
	await _wait_frames(12)
	var ship := mv.get("_active_ship") as CharacterBody3D
	var aft_world: Vector3 = ship.global_transform * Vector3(0.0, 0.0, 42.0)
	cam.global_position = ship.global_transform * Vector3(-22.0, 11.5, 58.0)
	cam.look_at(ship.global_transform * Vector3(0.0, 5.2, 10.0), Vector3.UP)
	cam.current = true
	await _wait_frames(10)
	await _save_shot("b3_01_capital_on_ground_entry.png")

	# 2. Inside CR90 open Hangar Bay with X-Wing parked & Grand Central Ramp leading up to Ops/Bridge!
	mv.call("_spawn_hangar_ship", "xwing")
	await _wait_frames(10)
	cam.global_position = ship.global_transform * Vector3(-8.5, 5.6, 26.5)
	cam.look_at(ship.global_transform * Vector3(0.5, 3.0, -2.0), Vector3.UP)
	cam.current = true
	await _wait_frames(10)
	await _save_shot("b3_02_capital_hangar_with_xwing.png")

	# 3. Workbench Studio 3D ModularOutfitter: DL-44 with optic + barrel + core (zero clipping!)
	var studio := mv.get("_studio") as CanvasLayer
	studio.call("open_mode", true)
	var gb := studio.get("_guide_backdrop") as Control
	if gb != null:
		gb.visible = false
	studio.call("_set_studio_tab", true)
	var mo := studio.get("_modular_outfitter") as Control
	if mo != null:
		mo.call("select_category", "weapon")
		mo.call("select_template", "dl44_pistol")
		mo.call("attach_part", "optic", "long_scope", false)
		mo.call("attach_part", "barrel", "ext_barrel", false)
		mo.call("attach_part", "core", "overcharge", false)
	await _wait_frames(16)
	await _save_shot("b3_03_workbench_studio_weapon.png")

	# 4. Workbench Studio 2D Voxel Sculptor tab: verify full top bar & right dock fit at 1280x720!
	studio.call("_set_studio_tab", false)
	await _wait_frames(12)
	await _save_shot("b3_04_workbench_2d_fit.png")
	studio.visible = false
	studio.call("_sync_preview_update_modes", false)

	# 5. Crisp AAA Companion Droid (droid_astromech.glb PBR textures intact!) hovering beside hero in Mos Vespera!
	var hstats = hero.get("stats")
	if hstats != null:
		hstats.has_companion_droid = true
		hstats.companion_droid_template = "bd7_unit"
	mv.call("_sync_companion_droid")
	await _wait_frames(8)
	var droid := mv.get("_companion_droid") as Node3D
	hero.global_position = Vector3(0.0, 0.25, 7.5)
	hero.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	if droid != null:
		droid.global_position = hero.global_position + Vector3(1.15, 1.05, 0.45)
	cam.global_position = hero.global_position + Vector3(1.9, 1.45, 2.75)
	cam.look_at(hero.global_position + Vector3(0.75, 1.05, 0.2), Vector3.UP)
	cam.current = true
	await _wait_frames(10)
	await _save_shot("b3_05_aaa_companion_droid.png")

	print("BATCH3_CAPTURE_DONE aft_check=", aft_world)
	cam.queue_free()
	mv.queue_free()
	quit(0)
