extends SceneTree

# Cuts the copilot's chair out of the YT-1300 model into a mesh of its own, for turrets and decks that have no chair (CrewSeats.chair()).
# Its origin is the middle of the cushion. godot --headless --path . -s tools/cut_crew_chair.gd

const MIDDLE := Vector3(0.92, 0.67, -3.92)


func _initialize() -> void:
	await process_frame
	var ship: Node3D = (load("res://assets/models/ships/ship_yt1300.glb") as PackedScene).instantiate()
	root.add_child(ship)
	var hull := ship.find_child("FrontierFreighterHull", true, false) as MeshInstance3D
	var to_ship: Transform3D = hull.global_transform
	var box := AABB(Vector3(-0.42, -0.44, -0.33), Vector3(0.84, 1.3, 0.78))
	var out := ArrayMesh.new()
	for i in hull.mesh.get_surface_count():
		var d := MeshDataTool.new()
		d.create_from_surface(hull.mesh, i)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for f in d.get_face_count():
			var v: Array = range(3).map(func(k: int) -> int: return d.get_face_vertex(f, k))
			if not v.all(func(n: int) -> bool: return box.has_point(to_ship * d.get_vertex(n) - MIDDLE)):
				continue
			any = true
			for n: int in v:
				st.set_normal(to_ship.basis * d.get_vertex_normal(n))
				st.set_tangent(d.get_vertex_tangent(n))
				st.set_uv(d.get_vertex_uv(n))
				st.set_color(d.get_vertex_color(n))
				st.add_vertex(to_ship * d.get_vertex(n) - MIDDLE)
		if any:
			st.index()
			st.set_material(hull.mesh.surface_get_material(i).duplicate())  # without it the whole ship would be loaded too
			st.commit(out)
	print(out.get_surface_count(), " surfaces ", out.get_aabb())
	ResourceSaver.save(out, "res://assets/models/ships/crew_chair.res", ResourceSaver.FLAG_COMPRESS)
	quit()
