extends SceneTree

# Silent off-screen visual verification captures for M6.1.5b:
# Run with: --windowed --resolution 1280x720 --position -2400,-2400

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/6d4638be-82e4-4beb-acfb-835c01f63dfd/"

func _initialize() -> void:
	await process_frame
	await process_frame
	var ps := load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene
	var scene := ps.instantiate() as Node3D
	root.add_child(scene)
	for i in 6:
		await process_frame

	var hero := scene.get("_hero") as Node3D
	if hero != null:
		hero.visible = false
		hero.set_physics_process(false)
	var hud := scene.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	var fhud := scene.get("_flight_hud") as CanvasLayer
	if fhud != null:
		fhud.visible = false

	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.far = 4000.0
	scene.add_child(cam)
	cam.current = true

	# 1. Wrap Edge BEFORE crossing (Hero & Camera at +680 looking East across +720m seam toward wrapped Watchtower!)
	if hero != null:
		hero.global_position = Vector3(680.0, 26.0, -40.0)
	scene.call("_update_toroidal_world_wrap", Vector3(680.0, 26.0, -40.0))
	cam.global_position = Vector3(645.0, 34.0, -40.0)
	cam.look_at(Vector3(960.0, 4.0, -40.0), Vector3.UP)
	await _wait_and_save("m615b_wrap_edge_before.png")

	# 2. Wrap Edge AFTER crossing (Hero & Camera at -680 looking East across -720m seam across Watchtower!)
	if hero != null:
		hero.global_position = Vector3(-680.0, 26.0, -40.0)
	scene.call("_update_toroidal_world_wrap", Vector3(-680.0, 26.0, -40.0))
	cam.global_position = Vector3(-705.0, 34.0, -40.0)
	cam.look_at(Vector3(-460.0, 4.0, -40.0), Vector3.UP)
	await _wait_and_save("m615b_wrap_edge_after.png")

	# 3. Uniform Curved Horizon (Mos Vespera + Mesas + Outer Dune Oasis bending together!)
	if hero != null:
		hero.global_position = Vector3(0.0, 12.0, 0.0)
	scene.call("_update_toroidal_world_wrap", Vector3(0.0, 38.0, 65.0))
	cam.global_position = Vector3(-28.0, 38.0, 74.0)
	cam.look_at(Vector3(85.0, 2.0, -145.0), Vector3.UP)
	await _wait_and_save("m615b_curved_horizon.png")

	# 4. Rich Detailed Orbit (3 mini-moons incl. ringed, asteroid belt, nebula wisps, beacons!)
	var ship := scene.get("_active_ship") as Node3D
	if ship != null:
		ship.set("is_landed", false)
		ship.set("pilot_active", true)
		ship.global_position = Vector3(0.0, 600.0, 120.0)
		scene.set("_player_mode", "pilot")
	cam.fov = 72.0
	cam.global_position = Vector3(-110.0, 638.0, 190.0)
	cam.look_at(Vector3(40.0, 635.0, -680.0), Vector3.UP)
	if fhud != null:
		fhud.visible = true
	await _wait_and_save("m615b_rich_orbit.png")

	scene.queue_free()
	await process_frame
	print("M615B_CAPTURES_DONE")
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
