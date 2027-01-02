extends SceneTree
# Pictures of a hunt from start to end: xvfb-run -a godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/npcs/hunt_shots.gd -- out_folder camp kind

var life: GDScript


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var world: Node3D = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps 60
	while not world._world_built:
		await process_frame
	var hero: Node3D = world.get("_hero")
	hero.set_physics_process(false)
	for f in 60:
		await process_frame
	for c: Node in root.find_children("*", "CanvasLayer", true, false):
		if c.has_method("skip"):
			c.call("skip")
	life = load("res://scripts/npcs/daily_life.gd")
	var l: Node = get_nodes_in_group("daily_life").filter(func(n: Node) -> bool: return n.place == args[1])[0]
	var day := 0
	while DayPlan.new(args[1], l._data, l._ways, day).hunt["kind"] != args[2]:
		day += 1
	var h: Dictionary = DayPlan.new(args[1], l._data, l._ways, day).hunt
	var cam := Camera3D.new()
	cam.fov = 50
	root.add_child(cam)
	var a: Node3D = l.people[h["two"][0]]["npc"]
	# [second, whom it looks at, from where (right, up, ahead of that one), seconds it runs before]
	for shot: Array in [[h["shot"] - 40.0, a, Vector3(2.5, 1.5, -3.5), 2.0], [h["shot"] - 2.0, a, Vector3(-2.2, 1.7, 2.8), 30.0], [h["shot"] - 1.0, a, Vector3(2.0, 1.2, -2.2), 1.0], [h["lift"] + 2.0, a, Vector3(2.6, 1.3, -2.2), 2.0], [h["lifted"] + 30.0, a, Vector3(3.4, 1.4, -2.6), 2.0], [h["lifted"] + 32.0, a, Vector3(4.6, 1.5, 1.6), 2.0], [h["back"] + 60.0, null, Vector3(6.5, 2.4, 5.5), 2.0], [h["back"] + 150.0, null, Vector3(-4.5, 2.2, 5.0), 2.0]]:
		var n: int = int(shot[3] * 60.0)
		for f in n:
			life.clock_shift = day * 1200.0 + shot[0] + (f - n) / 60.0 - Time.get_unix_time_from_system()
			if f == 0:
				l._new_day()
				for i in l.people.size():
					l._live(i, 0.0, true)
			var who: Node3D = shot[1]
			var at: Vector3 = who.global_position if who != null else l._home.global_position + Vector3.UP * l.people[0]["plan"][0]["step"].y
			cam.global_position = (who.global_transform if who != null else Transform3D(Basis(), at)) * shot[2]
			cam.look_at(at + Vector3.UP * 0.8)
			cam.make_current()
			hero.global_position = at + Vector3(30.0, 30.0, 0.0)
			for c: Node in root.find_children("*", "CanvasLayer", true, false) if f > n - 4 else []:
				(c as CanvasLayer).visible = false
			RenderingServer.render_loop_enabled = f > n - 3
			await physics_frame
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%03d.png" % [args[0], args[1], int(shot[0])])
		RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true  # quit() hangs without it
	quit()
