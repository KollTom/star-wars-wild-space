extends SceneTree

# Captures 6 review PNGs for the AAA characters, limb orientation, Force-only sabers,
# Mos Vespera spawn stairs/booth fix, climbing animation, and M6.3 SettingsPanel.

const OUT_DIR := "C:/Users/Tom/.gemini/antigravity/brain/8ee55203-da51-4968-b965-55e71512d1a5/scratch/review/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _run()
	quit(0)


func _wait_frames(n: int = 8) -> void:
	for _i in n:
		await process_frame


func _save_shot(filename: String) -> void:
	await _wait_frames(10)
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + filename)
		print("SAVED_REVIEW: " + OUT_DIR + filename)
	else:
		push_warning("Could not capture " + filename)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _wait_frames(6)

	# 1. Main Menu — Force Exile hero + Mos Vespera twilight terrace alcove
	var mm := (load("res://scripts/ui/main_menu.gd") as GDScript).new() as Control
	root.add_child(mm)
	await _wait_frames(18)
	var pv: Variant = mm.get("_hero_preview")
	if pv != null:
		pv.call("set_appearance", HeroAppearance.default_appearance("kaelen_voss"))
		pv.call("set_has_force", true)
	await _save_shot("01_main_menu_force_hero.png")

	# 2. Main Menu — Non-Force Frontier Hunter (Blaster, NO lightsaber!)
	if pv != null:
		pv.call("set_appearance", HeroAppearance.default_appearance("mira_sable"))
		pv.call("set_has_force", false)
	await _save_shot("02_main_menu_blaster_hero.png")

	# 6. M6.3 SettingsPanel (Keybindings tab)
	var sp_overlay := ColorRect.new()
	sp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sp_overlay.color = Color(0.03, 0.03, 0.035, 0.72)
	root.add_child(sp_overlay)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sp_overlay.add_child(cc)
	var sp := (load("res://scripts/ui/settings_panel.gd") as GDScript).new() as Control
	cc.add_child(sp)
	await _wait_frames(6)
	sp.call("set_active_tab", 1)
	await _save_shot("06_m63_settings_keybindings.png")
	sp_overlay.queue_free()
	mm.queue_free()
	await _wait_frames(4)

	# Load Mos Vespera live world
	var world_ps := load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene
	var world := world_ps.instantiate()
	root.add_child(world)
	await _wait_frames(20)

	# 4. Mos Vespera spawn stairs + SW archway clear of booths
	var cam := Camera3D.new()
	cam.fov = 62.0
	world.add_child(cam)
	cam.current = true
	cam.global_position = Vector3(5.8, 4.2, -3.2)
	cam.look_at(Vector3(-4.5, 1.0, -8.5), Vector3.UP)
	await _save_shot("04_mos_vespera_spawn_stairs.png")

	# 3. Clean AAA NPC lineup (Merchant, Twi'lek Scout, Armored Raider) in bright daylight
	var stage := Node3D.new()
	stage.position = Vector3(0.0, 200.0, 0.0)
	world.add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, -35.0, 0.0)
	sun.light_energy = 1.65
	stage.add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.0, 2.5, 4.0)
	fill.light_energy = 1.4
	fill.omni_range = 16.0
	stage.add_child(fill)
	var floor_m := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(12.0, 0.2, 8.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.28, 0.24, 0.20)
	fbm.material = fmat
	floor_m.mesh = fbm
	floor_m.position = Vector3(0.0, -0.1, 0.0)
	stage.add_child(floor_m)

	var npcs := [
		["res://assets/models/characters/npc_frontier.glb", Vector3(-1.85, 0.0, 0.0)],
		["res://assets/models/characters/npc_scout.glb",    Vector3(0.0, 0.0, 0.0)],
		["res://assets/models/characters/npc_raider.glb",   Vector3(1.85, 0.0, 0.0)],
	]
	for spec in npcs:
		var ni := (load(spec[0]) as PackedScene).instantiate() as Node3D
		ni.position = spec[1]
		stage.add_child(ni)
		var aps := ni.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap := aps[0] as AnimationPlayer
			var list := ap.get_animation_list()
			if list.size() > 0:
				ap.play(list[0])
	cam.global_position = stage.position + Vector3(0.0, 1.42, -4.4)
	cam.look_at(stage.position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	await _save_shot("03_mos_vespera_npc_cast.png")

	# 5. Hero climbing wall animation closeup
	var cstage := Node3D.new()
	cstage.position = Vector3(40.0, 200.0, 0.0)
	world.add_child(cstage)
	var csun := DirectionalLight3D.new()
	csun.rotation_degrees = Vector3(-28.0, 140.0, 0.0)
	csun.light_energy = 1.6
	cstage.add_child(csun)
	var cwall := MeshInstance3D.new()
	var wbm := BoxMesh.new()
	wbm.size = Vector3(5.0, 5.0, 0.5)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.62, 0.48, 0.36)
	wbm.material = wmat
	cwall.mesh = wbm
	cwall.position = Vector3(0.0, 2.2, -0.68)
	cstage.add_child(cwall)
	var h_climb := (load("res://assets/models/characters/hero_exile.glb") as PackedScene).instantiate() as Node3D
	h_climb.position = Vector3(0.0, 0.6, 0.0)
	cstage.add_child(h_climb)
	var haps := h_climb.find_children("*", "AnimationPlayer", true, false)
	if not haps.is_empty():
		var hap := haps[0] as AnimationPlayer
		if hap.has_animation("climb_wall_up"):
			hap.play("climb_wall_up")
			hap.seek(0.22, true)
	cam.global_position = cstage.position + Vector3(2.8, 1.9, 2.8)
	cam.look_at(cstage.position + Vector3(0.0, 1.5, -0.2), Vector3.UP)
	await _save_shot("05_hero_climbing_wall.png")

	world.queue_free()
	await _wait_frames(4)
