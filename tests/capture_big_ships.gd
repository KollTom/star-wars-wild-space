extends SceneTree

# Review pictures of the three capital ships, outside and inside, in the real world scene.
# godot --path . --fixed-fps 30 --resolution 1280x720 -s tests/capture_big_ships.gd -- out=/tmp/shots [cr90_corvette ...] [only=hangar_fwd,bridge_fwd]

const L := {"cr90_corvette": 96.0, "arquitens_cruiser": 128.0, "venator_destroyer": 185.0}


func _initialize() -> void:
	await _run()
	quit(0)


func _run() -> void:
	var out := "user://"
	var ids: Array[String] = []
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=").trim_suffix("/") + "/"
		elif a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
		else:
			ids.append(a)
	if ids.is_empty():
		ids.assign(L.keys())
	DirAccess.make_dir_recursive_absolute(out)
	var world := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	for _i in 12:
		await process_frame
	var cam := Camera3D.new()
	cam.cull_mask = 0b101
	cam.far = 1500.0
	world.add_child(cam)
	for id in ids:
		world.call("_deploy_ship_by_id", id)
		var ship := world.get("_capital_ship") as Node3D
		var s: float = float(L[id])
		var bay: float = float(ship.get("ship_spec")["hangar_bay"]["bounds_max"].z)
		var hw: float = float(ship.get("ship_spec")["hangar_bay"]["bounds_max"].x)
		var views := {
			"front": [Vector3(s * 0.55, s * 0.26, -s * 0.85), Vector3(0, 6, -s * 0.05), 50.0],
			"rear": [Vector3(-s * 0.55, s * 0.24, s * 0.75), Vector3(0, 6, 0), 50.0],
			"side": [Vector3(s * 0.95, s * 0.10, -s * 0.05), Vector3(0, 9, -s * 0.05), 50.0],
			"top": [Vector3(s * 0.25, s * 0.85, s * 0.35), Vector3(0, 0, -s * 0.05), 55.0],
			"boarding": [Vector3(-6, 2.2, bay + 24), Vector3(1, 6, 0), 72.0],
			"hangar_fwd": [Vector3(-hw * 0.55, 2.2, bay - 2.0), Vector3(2, 4.6, -10), 78.0],
			"hangar_aft": [Vector3(4.0, 3.2, 1.6), Vector3(-2, 3.5, bay), 78.0],
			"ramp": [Vector3(0, 2.2, 7.0), Vector3(0, 6.4, -14), 74.0],
			"bridge_fwd": [Vector3(0.6, 7.2, -10.6), Vector3(0, 6.2, -38), 76.0],
			"bridge_aft": [Vector3(-1.0, 7.4, -35.0), Vector3(0, 5.8, -12), 78.0],
			"bridge_port": [Vector3(3.5, 7.0, -16.0), Vector3(-10, 6.0, -19), 78.0],
			"bridge_star": [Vector3(-3.5, 7.0, -17.0), Vector3(10, 6.2, -20), 78.0],
			"helm": [Vector3(0, 6.9, -33.4), Vector3(0, 6.6, -45), 74.0],
		}
		# What the pilot in first person and the three gunners see
		var eye: Vector3 = ship.get("ship_spec")["cockpit_pos"]
		views["pilot"] = [eye, eye + Vector3(0, -0.5, -10), 75.0]
		var seats: Array = ship.get("ship_spec")["turret_seats"]
		for i in seats.size():
			var at: Vector3 = seats[i]["pos"] + Vector3(0, 1.2, 0.42)
			views["gunner_%d" % i] = [at, at + Vector3(0, -0.5, -10), 74.0]
		for v in views:
			if not only.is_empty() and not only.has(v):
				continue
			var inside: bool = not v in ["front", "rear", "side", "top", "boarding"]
			world.set("_hero_aboard_ship", inside)
			CurvedWorldHelper.set_curvature_enabled(ship, not inside)
			cam.fov = views[v][2]
			cam.global_position = ship.to_global(views[v][0])
			cam.look_at(ship.to_global(views[v][1]), Vector3.UP)
			cam.current = true
			for _i in 5:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				cam.current = true
				for cl in root.find_children("*", "CanvasLayer", true, false):
					(cl as CanvasLayer).visible = false
				await process_frame
			root.get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [out, id, v])
			print("SHOT ", id, " ", v)
