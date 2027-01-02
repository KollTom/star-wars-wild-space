extends SceneTree
# Every ship must leave its Kessara pad straight ahead: hold W, never steer, touch nothing for 9 seconds.
const PAD_SHIPS := ["yt1300", "xwing", "uwing", "firespray", "tie_ln", "delta7"]
const DOCK_SHIPS := ["cr90_corvette", "arquitens_cruiser", "venator_destroyer"]
var _world: Node3D

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	_world = load("res://scenes/worlds/kessara/mos_vespera.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	for i in 10:
		await physics_frame
	var failed := 0
	for id: String in PAD_SHIPS + DOCK_SHIPS:
		var hit: String = await _fly(id, DOCK_SHIPS.has(id))
		print("[%s] straight take-off %s %s" % ["PASS" if hit.is_empty() else "FAIL", id, hit])
		failed += 0 if hit.is_empty() else 1
	print("[KessaraTakeoff] %d failed" % failed)
	quit(1 if failed > 0 else 0)

func _fly(id: String, dock: bool) -> String:
	paused = false
	_world.call("_spawn_active_ship", id)
	for i in 3:
		await physics_frame
	var ship: Node3D = _world.get("_active_ship")
	var start: Vector3 = ship.global_position
	_world.call("_enter_pilot_mode", ship)
	for i in 3:
		await physics_frame
	Input.action_press("move_forward")
	var hit := ""
	for i in 540:
		paused = false
		await physics_frame
		if ship.get("is_landed") or ship.global_position.distance_to(start) < 1.0:  # contacts of the last flight linger
			continue
		for k in ship.get_slide_collision_count():
			var c: KinematicCollision3D = ship.get_slide_collision(k)
			var other := c.get_collider() as Node
			# Its own stowed fighters and the deck it slides off do not count.
			if other == null or (c.get_normal().y > 0.9 and (dock or ship.global_position.distance_to(start) < 3.0)):
				continue
			if (_world.call("_get_player_ships") as Array).any(func(s: Node) -> bool: return s == other or s.is_ancestor_of(other)):
				continue
			hit = "touches %s at %s after %.1f s" % [other.name, c.get_position().snapped(Vector3.ONE * 0.1), i / 60.0]
		if hit != "":
			break
	Input.action_release("move_forward")
	if hit == "" and ship.global_position.distance_to(start) < 50.0:
		hit = "only moved %.0f m" % ship.global_position.distance_to(start)
	ship.set("is_landed", true)
	ship.set("velocity", Vector3.ZERO)
	ship.set("forward_speed", 0.0)
	return hit
