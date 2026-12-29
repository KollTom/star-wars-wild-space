extends SceneTree

# Vulkan GPU visual capture for Batch 5 (10 playtest features, fixes & performance pass):
#   b5_01_twilek_lekku_back_preview.png         — HeroPreviewViewport showing Twi'lek lekku draping cleanly behind shoulders
#   b5_02_venator_1p_bridge_clear.png           — Venator 1P cockpit bridge view unobstructed over red-striped bow
#   b5_03_venator_hangar_autofighters_and_kiosk.png — Venator Hangar Bay w/ auto-parked X-Wing + Delta-7 & Ship Spawner kiosk
#   b5_04_sabacc_tutorial_modal.png             — SabaccTableUI w/ Quick Guide tutorial panel open
#   b5_05_flight_single_reticle_no_throttle.png — FlightHUD in orbit w/ single unified lagging reticle & SPD/ALT (no THR)

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run")


func _wait_frames(n: int = 10) -> void:
	for _i in n:
		await process_frame


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	var path: String = OUT_DIR + "/" + filename
	img.save_png(path)
	print("SAVED_B5: ", path)


func _run() -> void:
	# 1. b5_01: Twi'lek lekku back-draped preview (3/4 rear/side angle on HeroPreviewViewport)
	var hp := (load("res://scripts/ui/hero_preview_viewport.gd") as GDScript).new() as Control
	hp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(hp)
	hp.call("set_appearance", {
		"skin_id": "twilek_cyan", "hair_style": "lekku", "hair_color": "platinum",
		"outfit_primary": "sand_cream", "outfit_accent": "rust_orange", "glove_color": "espresso",
		"eye_color": "amber", "kyber_id": "guardian_blue", "show_poncho": true,
	})
	hp.set("_yaw_deg", 38.0)  # 3/4 rear-side angle so lekku draping cleanly behind shoulders is crystal clear
	hp.call("_sync_vp_active")
	await _wait_frames(18)
	await _save_shot("b5_01_twilek_lekku_back_preview.png")
	hp.queue_free()
	await _wait_frames(4)

	# Load Mos Vespera world & wait until completely built and boot splash dismissed
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	var guard: int = 0
	while (not bool(mv.get("_world_built")) or mv.get("_boot_layer") != null) and guard < 280:
		await process_frame
		guard += 1
	await _wait_frames(14)

	# Deploy Venator Star Destroyer on East Capital Drydock (auto-spawns X-Wing + Delta-7!)
	mv.call("_deploy_ship_by_id", "venator_destroyer")
	await _wait_frames(14)
	var ven := mv.get("_capital_ship") as CharacterBody3D

	# 2. b5_02: Venator 1P Bridge Cockpit view (confirm ZERO obstructing hull parts!)
	ven.call("enter_pilot_seat")
	ven.set("is_cockpit_cam", true)
	ven.call("_apply_camera_mode")
	var fhud := mv.get("_flight_hud") as CanvasLayer
	var hud := mv.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	if fhud != null:
		fhud.call("bind_ship", ven)
		fhud.visible = true
	await _wait_frames(12)
	await _save_shot("b5_02_venator_1p_bridge_clear.png")
	ven.call("exit_pilot_seat")
	if fhud != null:
		fhud.visible = false
	if hud != null:
		hud.visible = true

	# 3. b5_03: Inside Venator Hangar Bay showing 2 auto-parked starfighters + glowing Spawner Kiosk!
	var cam := Camera3D.new()
	cam.fov = 64.0
	cam.far = 45000.0
	root.add_child(cam)
	cam.global_position = ven.global_transform * Vector3(-11.5, 6.2, 33.5)
	cam.look_at(ven.global_transform * Vector3(0.5, 2.2, 10.0), Vector3.UP)
	cam.current = true
	await _wait_frames(12)
	await _save_shot("b5_03_venator_hangar_autofighters_and_kiosk.png")

	# 4. b5_04: SabaccTableUI modal open with Quick Guide tutorial panel visible!
	var sab := (load("res://scripts/ui/sabacc_table_ui.gd") as GDScript).new() as Control
	var ml := CanvasLayer.new()
	ml.layer = 12
	root.add_child(ml)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ml.add_child(cc)
	cc.add_child(sab)
	sab.call("start_game", 25, "Corellian Smuggler")
	await _wait_frames(10)
	await _save_shot("b5_04_sabacc_tutorial_modal.png")
	ml.queue_free()
	await _wait_frames(4)

	# 5. b5_05: FlightHUD in orbit with X-Wing showing single unified reticle, SPD/ALT (no THR), TIEs & asteroids!
	var pad := mv.get("_pad_ship") as CharacterBody3D
	var xw: CharacterBody3D = pad if pad != null else ven
	xw.call("load_ship_spec", (load("res://scripts/flight/ship_catalog.gd") as GDScript).call("get_spec", "xwing"))
	xw.global_position = Vector3(0.0, 1450.0, 0.0)
	xw.rotation = Vector3(0.0, 0.0, 0.0)
	xw.set("is_landed", false)
	xw.velocity = Vector3(0.0, 0.0, -92.0)
	xw.set("forward_speed", 92.0)
	xw.set("_aim_reticle_px", Vector2(46.0, -18.0))
	xw.call("enter_pilot_seat")
	xw.set("is_cockpit_cam", false)
	xw.call("_apply_camera_mode")
	mv.set("_player_mode", "pilot")
	mv.set("_controlled_ship", xw)
	mv.set("_in_orbit_view", true)
	cam.current = false
	if hud != null:
		hud.visible = false
	if fhud != null:
		fhud.call("bind_ship", xw)
		fhud.visible = true
		fhud.call("set_flight_phase", "Kessara · Orbit", false)
		fhud.call("_on_telemetry", {
			"ship_name": "T-65 X-Wing",
			"heading_deg": 0.0,
			"speed": 92.0,
			"altitude": 1450.0,
			"hull": 150.0,
			"max_hull": 150.0,
			"shields": 100.0,
			"max_shields": 100.0,
			"boost": 100.0,
			"gear_down": false,
			"autopilot_enabled": false,
			"vsi": 0.0,
			"aoa_deg": 0.0,
			"aim_reticle_offset": Vector2(46.0, -18.0),
		})
	await _wait_frames(20)
	await _save_shot("b5_05_flight_single_reticle_no_throttle.png")

	print("BATCH5_CAPTURE_DONE")
	cam.queue_free()
	mv.queue_free()
	quit(0)
