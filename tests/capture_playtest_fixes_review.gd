extends SceneTree

# GPU visual review capture for playtest fixes:
#  1. ShipyardSelectorUI with live 3D ship preview
#  2. VehicleSelectorUI with live 3D speeder preview
#  3. PlanetSurfaceMap with big player + teammate markers + temporary waypoint pin
#  4. Hero visibly riding the 74-Z Speeder in 3P
#  5. YT-1300 with dorsal turret cleanly on top of hull

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _run()
	quit(0)


func _wait(n: int = 10) -> void:
	for _i in n:
		await process_frame


func _shot(fname: String) -> void:
	await _wait(12)
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + fname)
		print("SAVED_REVIEW: " + OUT_DIR + fname)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _wait(6)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.042, 0.048, 1.0)
	root.add_child(bg)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)

	# 1. ShipyardSelectorUI with live 3D Venator / X-Wing preview
	var sy := (load("res://scripts/ui/shipyard_selector_ui.gd") as GDScript).new() as Control
	cc.add_child(sy)
	sy.call("open_terminal", "yt1300", "")
	await _shot("fix_01_shipyard_3d_preview.png")
	sy.queue_free()

	# 2. VehicleSelectorUI with live 3D speeder preview
	var vy := (load("res://scripts/ui/vehicle_selector_ui.gd") as GDScript).new() as Control
	cc.add_child(vy)
	vy.call("open_terminal", "speeder_74z", "Mos Vespera Plaza")
	await _shot("fix_02_vehicle_spawner_3d.png")
	vy.queue_free()
	cc.queue_free()
	bg.queue_free()

	# 3. PlanetSurfaceMap with BIG player + teammate markers + temporary waypoint
	var smap := (load("res://scripts/ui/planet_surface_map.gd") as GDScript).new() as Control
	root.add_child(smap)
	smap.set("waypoint_active", true)
	smap.set("waypoint_planet", "kessara")
	smap.set("waypoint_world", Vector2(210.0, -140.0))
	smap.call("set_markers",
		Vector3(0.0, 0.0, 0.0), 0.35,
		Vector3(26.8, 0.0, 10.6), true,
		Vector3(-6.0, 0.0, 16.4), true,
		"kessara",
		[{"peer_id": 2, "name": "Ahsoka", "pos": Vector3(-160.0, 0.0, 95.0), "yaw": -1.2}]
	)
	await _shot("fix_03_surface_map_markers.png")
	smap.queue_free()

	# 4. Hero visibly riding the 74-Z Speeder in 3P
	var world := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await _wait(16)
	var sp := world.get("_active_speeder") as Node3D
	world.call("_enter_speeder_mode")
	var cam := Camera3D.new()
	cam.fov = 58.0
	world.add_child(cam)
	cam.current = true
	if sp != null:
		cam.global_position = sp.global_position + Vector3(-2.6, 1.85, 3.8)
		cam.look_at(sp.global_position + Vector3(0.0, 0.72, 0.0), Vector3.UP)
	await _shot("fix_04_speeder_rider_visible.png")
	world.call("_exit_speeder_mode")

	# 5. YT-1300 with dorsal turrets cleanly ON TOP of hull
	cam.current = true
	var ship := world.get("_active_ship") as Node3D
	if ship != null:
		cam.global_position = ship.global_position + Vector3(-12.5, 6.4, 10.5)
		cam.look_at(ship.global_position + Vector3(0.0, 2.8, 0.0), Vector3.UP)
	await _shot("fix_05_ship_dorsal_turret.png")

	world.queue_free()
	await _wait(4)
