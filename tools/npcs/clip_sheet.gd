extends SceneTree
# Pictures of the clips of people_clips.glb on some of the townspeople, three moments each:
#   xvfb-run -a godot --path . --resolution 1500x1000 -s tools/npcs/clip_sheet.gd -- out_folder clip[:body] ...

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.55, 0.5, 0.45)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.7, 0.7, 0.8)
	we.environment.ambient_light_energy = 0.6
	root.add_child(we)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(60, 60)
	root.add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 38
	root.add_child(cam)
	cam.current = true
	var todo: Array = args.slice(1)
	for page in ceili(todo.size() / 6.0):
		var made: Array[Node] = []
		for i in mini(6, todo.size() - page * 6):
			var want: PackedStringArray = str(todo[page * 6 + i]).split(":")
			var body: String = want[1] if want.size() > 1 else ["town_farmer", "town_citizen", "town_mechanic", "npc_frontier", "town_ranger", "town_grocer"][i]
			for k in 3:
				var m := (load("res://assets/models/characters/%s.glb" % body) as PackedScene).instantiate() as Node3D
				root.add_child(m)
				made.append(m)
				m.position = Vector3((i % 2) * 5.0 + k * 1.5 - 4.2, 0.0, (i / 2) * 2.6)
				m.rotation_degrees.y = 180.0 - 50.0
				var ap := m.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
				PeopleClips.add_to(ap)
				PeopleClips.hold(m, want[0])
				var clip := "life/" + want[0]
				ap.play(clip)
				ap.seek(ap.get_animation(clip).length * [0.05, 0.35, 0.68][k], true)
				ap.pause()
		cam.position = Vector3(-0.1, 4.6, 12.0)
		cam.look_at(Vector3(-0.1, 0.55, 2.4))
		for f in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/clips_%d.png" % [args[0], page])
		for m in made:
			m.free()
	quit()
