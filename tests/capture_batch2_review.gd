extends SceneTree

# Vulkan GPU visual capture for the 2nd playtest batch:
#   b2_01_firespray_walkable.png   — Enlarged hollow Firespray Patrol Craft on Pad 1 w/ open ramp
#   b2_02_capital_fleet_dock.png   — Specialized East Capital Fleet Mooring Dock + moored CR90 Corvette
#   b2_03_capital_bridge_int.png   — Detailed Capital Ship Command Bridge & Tactical Ops Interior
#   b2_04_studio_new_models.png    — ModularOutfitter showing AAA Blaster / Speeder / Beskar GLBs
#   b2_05_force_tk_and_fire.png    — Force Telekinesis tether beam & live ship hull fire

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
	print("SAVED_B2: ", path)


func _run() -> void:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await _wait_frames(12)

	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 4000.0
	root.add_child(cam)
	var hero := mv.get("_hero") as CharacterBody3D

	# 1. Enlarged walkable Firespray Patrol Craft on Pad 1 with open boarding ramp!
	mv.call("_deploy_ship_by_id", "firespray")
	await _wait_frames(8)
	var ship := mv.get("_active_ship") as CharacterBody3D
	var rear_dir: Vector3 = ship.global_basis.z
	cam.global_position = ship.global_position + rear_dir * 13.5 + ship.global_basis.x * 5.0 + Vector3(0.0, 4.2, 0.0)
	cam.look_at(ship.global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP)
	cam.current = true
	await _wait_frames(6)
	await _save_shot("b2_01_firespray_walkable.png")

	# 2. Specialized East Capital Fleet Mooring Dock + moored CR90 Corvette!
	mv.call("_deploy_ship_by_id", "cr90_corvette")
	await _wait_frames(12)
	var dock := mv.find_child("CapitalFleetDock", true, false) as Node3D
	var dp: Vector3 = dock.global_position if dock != null else Vector3(118.0, 4.0, 38.0)
	cam.global_position = dp + Vector3(-28.0, 18.0, 38.0)
	cam.look_at(dp.lerp(ship.global_position, 0.55), Vector3.UP)
	cam.current = true
	await _wait_frames(8)
	await _save_shot("b2_02_capital_fleet_dock.png")

	# 3. Detailed Capital Ship Command Bridge Interior!
	mv.call("_enter_capital_interior")
	await _wait_frames(8)
	hero.global_position = ship.global_transform * Vector3(0.0, 0.45, 4.2)
	cam.global_position = ship.global_transform * Vector3(-2.6, 2.5, 4.2)
	cam.look_at(ship.global_transform * Vector3(0.0, 1.8, -10.0), Vector3.UP)
	cam.current = true
	await _wait_frames(6)
	await _save_shot("b2_03_capital_bridge_int.png")

	# 4. Studio ModularOutfitter showing AAA Beskar Armor GLB! (Dismiss first-visit guide dialog)
	ship.call("set_interior_deck_active", false)
	var studio := mv.get("_studio") as CanvasLayer
	studio.call("open_mode", false)
	var gb := studio.get("_guide_backdrop") as Control
	if gb != null:
		gb.visible = false
	var mo := studio.get("_modular_outfitter") as Control
	if mo != null:
		mo.call("select_category", "armor")
		mo.call("select_template", "beskar_exo")
	await _wait_frames(14)
	await _save_shot("b2_04_studio_new_models.png")
	studio.visible = false

	# 5. Live Ship Hull Fire burning clearly on top/side of Firespray!
	mv.call("_deploy_ship_by_id", "firespray")
	await _wait_frames(6)
	ship = mv.get("_active_ship") as CharacterBody3D
	ship.set("shields", 0.0)
	ship.call("_ignite_fire_at", Vector3(0.0, 3.6, 3.1), 1.9)
	ship.call("_ignite_fire_at", Vector3(-2.4, 3.2, 1.2), 1.6)
	var rear_f: Vector3 = ship.global_basis.z
	cam.global_position = ship.global_position + rear_f * 14.5 + ship.global_basis.x * 5.2 + Vector3(0.0, 5.2, 0.0)
	cam.look_at(ship.global_position + Vector3(0.0, 2.8, 0.0), Vector3.UP)
	cam.current = true
	await _wait_frames(22)
	await _save_shot("b2_05_ship_hull_fires.png")

	cam.queue_free()
	mv.queue_free()
	quit(0)
