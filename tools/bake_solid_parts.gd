extends SceneTree
# Finds every wall, railing, pot, post, roof, pipe and crane arm of the three planets that a hero could walk, jump or
# fly through, and writes their triangles as extra collision to assets/models/worlds/kessara/solid_parts.scn (used by KessaraScenery.fill_gaps).
# Run it after the models or their simple collision changed:
# godot --headless --path . -s tools/bake_solid_parts.gd

const OUT := "res://assets/models/worlds/kessara/solid_parts.scn"
const SOLID := ["stone", "metal", "wood", "clay", "copper", "crystal", "plaster", "bone", "bark", "rock"]  # materials; light, cloth, leaves and water stay open
const NEAR := 0.25  # what lies closer to something solid needs no collision of its own
const REACH := 200.0  # how far down to look for the floor

var _space: PhysicsDirectSpaceState3D
var _ball := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	call_deferred("_bake")


func _bake() -> void:
	if FileAccess.file_exists(OUT):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT))  # or the old result would hide the gaps
	var w: Node = load("res://scenes/worlds/kessara/mos_vespera.tscn").instantiate()
	root.add_child(w)
	current_scene = w
	while not w.get("_world_built"):
		await process_frame
	var sphere := SphereShape3D.new()
	sphere.radius = NEAR
	_ball.shape = sphere
	_ball.collision_mask = 1
	_ray.collision_mask = 1
	_ray.hit_back_faces = true
	var faces: Dictionary = {}
	for planet: String in ["kessara", "ignis", "virelia"]:
		if planet != "kessara":
			w.call("_switch_active_planet_surface", planet)
		for i in 20:
			await physics_frame
		_space = root.world_3d.direct_space_state
		for n in w.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var key := String(mi.name)
			if w._ignis_group.is_ancestor_of(mi) != (planet == "ignis") or w._virelia_group.is_ancestor_of(mi) != (planet == "virelia") \
					or faces.has(key) or not key.contains("__") or not key.get_slice("__", 1) in SOLID:
				continue
			var open := _open_faces(mi)
			if not open.is_empty():
				faces[key] = open
	var out := Node3D.new()
	out.name = "SolidParts"
	for key: String in faces:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces[key])
		var cs := CollisionShape3D.new()
		cs.name = key
		cs.shape = shape
		out.add_child(cs)
		cs.owner = out
		print("SOLID %s triangles %d" % [key, faces[key].size() / 3])
	var scene := PackedScene.new()
	scene.pack(out)
	print("saved ", error_string(ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


func _open_faces(mi: MeshInstance3D) -> PackedVector3Array:
	var f: PackedVector3Array = mi.mesh.get_faces()
	var xf := mi.global_transform
	# Loose parts of the model, so that bolts and other bits smaller than 40 cm can be left out
	var id: Dictionary = {}
	var up: PackedInt32Array = []
	for v in f:
		var k := Vector3i((v * 500.0).round())
		if not id.has(k):
			id[k] = up.size()
			up.append(up.size())
	var root_of := func(a: int) -> int:
		while up[a] != a:
			up[a] = up[up[a]]
			a = up[a]
		return a
	var at: PackedInt32Array = []
	for v in f:
		at.append(id[Vector3i((v * 500.0).round())])
	for i in range(0, f.size(), 3):
		up[root_of.call(at[i])] = root_of.call(at[i + 1])
		up[root_of.call(at[i + 1])] = root_of.call(at[i + 2])
	var box: Dictionary = {}
	var skin: Dictionary = {}
	for i in f.size():
		var r: int = root_of.call(at[i])
		box[r] = (box[r] as AABB).expand(f[i]) if box.has(r) else AABB(f[i], Vector3.ZERO)
	for i in range(0, f.size(), 3):
		var r: int = root_of.call(at[i])
		skin[r] = skin.get(r, 0.0) + (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length() * 0.5
	var vines := String(mi.name).ends_with("__bark")
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		var r: int = root_of.call(at[i])
		var long := (box[r] as AABB).get_longest_axis_size()
		if long < 0.4 or (vines and skin[r] < long * 0.9):  # vines thinner than an arm give way, roots do not
			continue
		var mid: Vector3 = (f[i] + f[i + 1] + f[i + 2]) / 3.0
		for p: Vector3 in [mid, f[i].lerp(mid, 0.2), f[i + 1].lerp(mid, 0.2), f[i + 2].lerp(mid, 0.2)]:
			if _is_open(xf * p):
				out.append_array([f[i], f[i + 1], f[i + 2]])
				break
	return out


func _is_open(p: Vector3) -> bool:
	_ball.transform.origin = p
	if not _space.intersect_shape(_ball, 1).is_empty():
		return false
	_ray.from = p
	_ray.to = p + Vector3.DOWN * REACH
	var floor_hit := _space.intersect_ray(_ray)
	if floor_hit.is_empty():
		return true
	# Steps stand a little above the smooth ramp that carries everyone, and low edges are stepped over
	return p.y - (floor_hit["position"] as Vector3).y > (0.3 if (floor_hit["normal"] as Vector3).y > 0.98 else 0.65)
