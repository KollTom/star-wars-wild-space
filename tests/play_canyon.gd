extends SceneTree

# Plays what the gas in Kessera's canyon should do: it drains, nobody is moved by magic, and there is time to get out.
#   godot --headless --fixed-fps 60 --path . -s tests/play_canyon.gd
# Where the hero starts to escape, on the floor along the whole canyon
const FLOOR: Array[Vector2] = [Vector2(40, 20), Vector2(60, -110), Vector2(30, -230), Vector2(-20, -390), Vector2(110, 160), Vector2(210, 228)]

var world: Node3D
var hero: CharacterBody3D
var gas: GDScript  # by path: the class names are not there yet when this script loads
var failed := 0


func _init() -> void:
	call_deferred("_run")


func ok(cond: bool, what: String) -> void:
	failed += int(not cond)
	print("  ok   " if cond else "  FAIL ", what)


func wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await physics_frame


func ray(from: Vector3, to: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


# Puts the hero on the floor of the canyon, fresh
func drop(at: Vector2) -> void:
	for a: String in ["jump", "move_forward"]:
		Input.action_release(a)
	hero.global_position = Vector3(at.x, 0.0, at.y)
	world._update_toroidal_world_wrap(hero.global_position)
	await physics_frame
	var hit: Dictionary = ray(Vector3(at.x, gas.TOP, at.y), Vector3(at.x, -90.0, at.y))
	hero.global_position = (hit["position"] as Vector3) + Vector3.UP * 0.2
	hero.velocity = Vector3.ZERO
	hero.health.reset()
	hero.stamina = hero.max_stamina
	hero.jetpack_fuel = hero.max_jetpack_fuel
	hero._grapple_cooldown = 0.0
	await wait(0.3)


func load_world() -> void:
	gas = load("res://scripts/worlds/canyon_gas.gd")
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	if world.get("_intro_cutscene") != null and is_instance_valid(world._intro_cutscene):
		world._intro_cutscene.skip()
	hero = world._hero
	await wait(1.0)


func _run() -> void:
	await load_world()
	var land: GDScript = load("res://scripts/worlds/kessara_terrain_builder.gd")

	print("land")
	var outside := 0
	var shallow := 0
	for x in range(-720, 720, 4):
		for z in range(-720, 720, 4):
			var low: bool = land.sample_height(x, z) < gas.TOP
			outside += int(low and not gas.holds(Vector3(x, gas.TOP - 1.0, z)))
			shallow += int(low)
	ok(shallow > 500 and outside == 0, "all deep land lies in the gas (%d spots, %d outside)" % [shallow, outside])
	ok(not gas.holds(Vector3(40, -30, 20)) and gas.holds(Vector3(40 + 1440, -50, 20)), "ledges are free, the gas goes around the world")

	print("hero")
	await drop(FLOOR[0])
	var at: Vector3 = hero.global_position
	var t := 0.0
	while not hero.health.is_dead and t < 40.0:
		await physics_frame
		t += 1.0 / 60.0
		if absf(t - 5.0) < 0.01:
			ok(hero.global_position.distance_to(at) < 3.0 and hero.health.hp > hero.health.max_hp * 0.5, "after 5 s still down there, %.0f of %.0f health" % [hero.health.hp, hero.health.max_hp])
	ok(t > 14.0 and t < 22.0, "the gas kills after %.0f s" % t)
	ok(hero.is_downed, "a normal death")
	await wait(4.5)
	ok(not hero.is_downed and hero.global_position.y > -5.0 and hero.health.hp > 0.0, "a normal respawn at %s" % hero.global_position.round())

	print("speeder")
	var v: CharacterBody3D = world._active_speeder
	await drop(FLOOR[0])
	v.global_position = hero.global_position + Vector3.UP
	world._enter_speeder_mode()
	await wait(3.0)
	ok(world._player_mode == "vehicle" and v.global_position.y < gas.TOP and hero.health.hp < hero.health.max_hp * 0.95, "the rider chokes too (%.0f health, height %.0f)" % [hero.health.hp, v.global_position.y])
	hero.health.hp = 3.0
	await wait(1.0)
	ok(hero.is_downed and world._player_mode == "foot", "dies beside the speeder")
	await wait(4.5)
	ok(not hero.is_downed and hero.global_position.y > -5.0 and hero.is_physics_processing(), "and wakes up in town")

	print("others")
	var foe: Node3D = get_nodes_in_group("combat_enemies").filter(func(n: Node) -> bool: return "respawn_delay" in n and n.is_visible_in_tree() and not n.health.is_dead)[0]
	await drop(FLOOR[0])
	foe.global_position = hero.global_position + Vector3(3, 0, 0)
	hero.health.invulnerable = true
	await wait(20.0)
	ok(foe.health.is_dead, "a foe in the gas dies")
	hero.health.invulnerable = false

	for n in get_nodes_in_group("combat_enemies"):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	for way: String in ["climbing", "grapple", "jetpack"]:
		print(way)
		hero.equipped_gadgets = PackedStringArray(["jetpack"] if way == "jetpack" else [])
		var out := 0
		for spot in FLOOR:
			await drop(spot)
			var start: float = hero.global_position.y
			var left: float = await escape(way)
			out += int(left > 0.0)
			print("       from %s at %.0f: %s, at %s" % [spot, start, "out with %.0f health" % left if left > 0.0 else "dead", hero.global_position.round()])
			if hero.is_downed:
				await wait(4.5)
		ok(out > 0 if way == "climbing" else out == FLOOR.size(), "%d of %d got out of the gas" % [out, FLOOR.size()])
	print("FAILED %d" % failed if failed > 0 else "all passed")
	quit(int(failed > 0))


# What a player would do; returns the health left above the gas, 0 when it was too late
func escape(way: String, up: float = gas.TOP) -> float:
	var wall := 0.0  # the nearest wall
	var near := INF
	for i in 24:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		var hit: Dictionary = ray(hero.global_position + Vector3.UP * 4.0, hero.global_position + Vector3.UP * 4.0 + d * 60.0)
		if not hit.is_empty() and hero.global_position.distance_to(hit["position"]) < near:
			near = hero.global_position.distance_to(hit["position"])
			wall = TAU * i / 24.0
	hero._yaw = wall
	var n := 0
	while not hero.health.is_dead and n < 60 * 40:
		n += 1
		if hero.global_position.y > up and (hero.is_on_floor() or hero.is_climbing or hero.global_position.y > up + 5.0):
			break
		if way == "jetpack":
			hero._pitch = deg_to_rad(80.0)
			if n % 30 == 1 and hero.is_on_floor():
				Input.action_press("jump")
			elif n % 30 == 8 and not hero.is_jetpacking:
				Input.action_release("jump")
			elif n % 30 == 10:
				Input.action_press("jump")
		else:
			Input.action_press("move_forward")
			if way == "grapple" and not hero.is_grappling and hero._grapple_cooldown <= 0.0 and hero.stamina > 20.0:
				aim_high()
				await physics_frame
				hero.try_grapple()
			elif hero.is_on_floor() and n % 20 == 1:
				Input.action_press("jump")
			elif n % 20 == 10:
				Input.action_release("jump")
		await physics_frame
	for a: String in ["jump", "move_forward"]:
		Input.action_release(a)
	return 0.0 if hero.health.is_dead or n >= 60 * 40 else hero.health.hp


# Looks at the highest rock the hook can reach
func aim_high() -> void:
	var eye: Vector3 = hero.global_position + Vector3.UP * 1.6
	var best := -INF
	var yaw: float = hero._yaw
	for i in 24:
		for p in [30, 40, 50, 60, 70]:
			var d := Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(p)).rotated(Vector3.UP, TAU * i / 24.0)
			var hit: Dictionary = ray(eye, eye + d * 29.0)
			if not hit.is_empty() and (hit["position"] as Vector3).y > best:
				best = (hit["position"] as Vector3).y
				yaw = TAU * i / 24.0
				hero._pitch = deg_to_rad(p)
	hero._yaw = yaw
