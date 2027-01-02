extends SceneTree

# Feels along everything solid in Mos Vespera at shin, hip and chest height and looks for a visible model at the spot.
# Whatever stops a hero without anything to see there is listed.
#   godot --headless -s tests/check_kessara_invisible.gd
# Exits 1 if it finds something.

const AREA := Rect2(-62, -48, 108, 104)  # x, z
const STEP := 0.4
const HEIGHTS := [0.35, 0.9, 1.4]
const LEVELS := [0.0, 5.0, -2.6]  # paving heights
const NEAR := 0.3  # metres a model may be away from what is solid
const SEEN := 1 << 30  # helper layer for the visible models


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var world := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	while not world.get("_world_built"):
		await process_frame
	for n in world.find_children("*", "CharacterBody3D", true, false):
		(n as CollisionObject3D).collision_layer = 0
	var shapes := {}
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = m.global_transform * m.get_aabb()
		if m.mesh == null or not m.is_visible_in_tree() or not AREA.grow(4.0).intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
			continue
		if not shapes.has(m.mesh):
			shapes[m.mesh] = m.mesh.create_trimesh_shape()
			if shapes[m.mesh] != null:
				(shapes[m.mesh] as ConcavePolygonShape3D).backface_collision = true
		if shapes[m.mesh] == null:
			continue
		var body := StaticBody3D.new()
		body.collision_layer = SEEN
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shapes[m.mesh]
		body.add_child(cs)
		root.add_child(body)
		body.global_transform = m.global_transform
	for i in 3:
		await physics_frame
	var space := root.world_3d.direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var ball := CapsuleShape3D.new()  # knee to chest: a fence or a table top above a solid panel is something to see
	ball.radius = NEAR
	ball.height = 1.5
	var look := PhysicsShapeQueryParameters3D.new()
	look.shape = ball
	look.collision_mask = SEEN
	var found := {}
	var felt := 0
	for lvl: float in LEVELS:
		for h: float in HEIGHTS:
			for along_x: bool in [true, false]:
				var width: float = AREA.size.y if along_x else AREA.size.x
				for k in int(width / STEP):
					var a := Vector3(AREA.position.x, lvl + h, AREA.position.y + k * STEP) if along_x else Vector3(AREA.position.x + k * STEP, lvl + h, AREA.position.y)
					var dir := Vector3.RIGHT if along_x else Vector3.BACK
					var end := a + dir * (AREA.size.x if along_x else AREA.size.y)
					while (end - a).dot(dir) > 0.1:
						ray.from = a
						ray.to = end
						var hit := space.intersect_ray(ray)
						if hit.is_empty():
							break
						felt += 1
						look.transform.origin = Vector3(hit.position.x, lvl + 0.8, hit.position.z)
						if space.intersect_shape(look, 1).is_empty() and _can_stand(space, hit.position - dir * 0.36, lvl):
							var c := hit.collider as CollisionObject3D
							var key := "%s / shape %d" % [world.get_path_to(c), hit.shape]
							if not found.has(key):
								found[key] = [hit.position, 0]
							found[key][1] += 1
							if OS.get_environment("ALL") != "":
								print("    ", key.get_file(), " ", (hit.position as Vector3).snapped(Vector3.ONE * 0.1))
						a = (hit.position as Vector3) + dir * 0.3
	for key: String in found:
		print("  %s  first at %s, %d times" % [key, (found[key][0] as Vector3).snapped(Vector3.ONE * 0.1), found[key][1]])
	print("Invisible obstacles: %d (touched %d spots)" % [found.size(), felt])
	quit(1 if found.size() > 0 else 0)


# Only what a hero can walk up to counts, not the inside of rocks and houses
func _can_stand(space: PhysicsDirectSpaceState3D, at: Vector3, lvl: float) -> bool:
	var down := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y, at.z), Vector3(at.x, lvl - 0.6, at.z), 1)
	var floor_hit := space.intersect_ray(down)
	if floor_hit.is_empty() or (floor_hit.normal as Vector3).y < 0.7:
		return false
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.transform.origin = floor_hit.position + Vector3.UP * 0.95
	return space.intersect_shape(q, 1).is_empty()
