extends SceneTree
# Pictures of people in their places at a second of the day:
#   xvfb-run -a godot --path . --resolution 1600x900 -s tools/npcs/life_shots.gd -- out_folder place:second:cam x,y,z:look x,y,z ...

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var world: Node3D = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	RenderingServer.render_loop_enabled = false
	while not world._world_built:
		await process_frame
	var hero: Node3D = world.get("_hero")
	hero.set_physics_process(false)
	hero.visible = false
	for f in 60:
		await process_frame
	for c: Node in root.find_children("*", "CanvasLayer", true, false):
		if c.has_method("skip"):
			c.call("skip")
		(c as CanvasLayer).visible = false
	var life: GDScript = load("res://scripts/npcs/daily_life.gd")
	var places: GDScript = load("res://scripts/npcs/life_places.gd")
	var cam := Camera3D.new()
	cam.fov = 55
	root.add_child(cam)
	var planet := "kessara"
	for i in range(1, args.size()):
		var a: PackedStringArray = args[i].split(":")
		var want: String = places.get_place(a[0])["planet"]
		if want != planet:
			planet = want
			world._switch_active_planet_surface(planet)
		var l: Node = get_nodes_in_group("daily_life").filter(func(n: Node) -> bool: return n.place == a[0])[0]
		cam.make_current()
		cam.global_position = l._home.to_global(_v(a[2]))
		cam.look_at(l._home.to_global(_v(a[3])))
		hero.global_position = cam.global_position + Vector3(0, 30, 0)
		for f in 150:  # the clock stands still that second, only the bodies move
			life.clock_shift = 20 * 1200.0 + float(a[1]) + f / 60.0 - Time.get_unix_time_from_system()
			if f == 0:
				l._new_day()
				for k in l.people.size():
					l._live(k, 0.0, true)
			cam.make_current()
			for c: Node in root.find_children("*", "CanvasLayer", true, false) if f > 144 else []:
				(c as CanvasLayer).visible = false
			RenderingServer.render_loop_enabled = f > 146  # needs --fixed-fps 60
			await physics_frame
			await process_frame
		await RenderingServer.frame_post_draw
		print("%s %s: %d draw calls, %d MB" % [a[0], a[1], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
		root.get_texture().get_image().save_png("%s/%02d_%s_%s.png" % [args[0], i, a[0], a[1]])
		RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true  # quit() hangs without it
	quit()


func _v(t: String) -> Vector3:
	var p := t.split_floats(",")
	return Vector3(p[0], p[1], p[2])
