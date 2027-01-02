extends SceneTree

# Plays fire and lava fountains in the real world: godot --headless --fixed-fps 60 --path . -s tests/play_lava.gd

var passed := 0
var failed := 0
var world: Node
var hero: CharacterBody3D
var lf: GDScript
var fountains: Node3D


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
	print("  ok   " if cond else "  FAIL ", what)


func _run() -> void:
	lf = load("res://scripts/worlds/lava_fountains.gd")
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	hero.stats.seen_intro_cutscene = true
	world._ensure_planet_surface_built("ignis")
	world._switch_active_planet_surface("ignis")
	fountains = world._ignis_group.get_node("LavaFountains")
	await frames(20)
	await places()
	await wade()
	await thrown()
	await driven_over()
	print("Lava: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func ray(a: Vector3, b: Vector3) -> Dictionary:
	return hero.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [hero.get_rid()]))


func put(at: Vector3) -> void:
	hero.global_position = at
	hero.velocity = Vector3.ZERO
	world._update_toroidal_world_wrap(at)


# Moves the clock so that this fountain is at this second of its eruption. --fixed-fps runs faster than the real clock
func clock(site: int, age: float) -> void:
	lf.skip = 0.0
	lf.skip = age - lf.plan(site, Time.get_unix_time_from_system())[0]


func places() -> void:
	print("places")
	for i in lf.SITES.size():
		var s: Array = lf.SITES[i]
		put(Vector3(s[0] + 25.0, 90.0, s[1]))
		await frames(3)
		var at := Vector3(s[0], 0.0, s[1])
		if s[2] != lf.VENT:
			ok(is_finite(fountains._surface(i, at)), "fountain %d at (%.0f, %.0f) comes out of lava" % [i, s[0], s[1]])
			continue
		var y: float = fountains._vents[i].position.y
		var worst := 0.0
		for a in 8:
			var p := at + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 8.0) * 6.5
			var hit: Dictionary = ray(Vector3(p.x, y + 40.0, p.z), Vector3(p.x, y - 20.0, p.z))
			worst = maxf(worst, absf(hit["position"].y - y) if not hit.is_empty() else 99.0)
		ok(worst < 1.9, "vent %d at (%.0f, %.0f) lies in open, level ground (%.1f m)" % [i, s[0], s[1], worst])


func wade() -> void:
	print("wade")
	var s: Array = lf.SITES[7]
	lf.skip = 0.0
	# The bank first, the game remembers it as firm ground
	put(Vector3(s[0] + 19.0, 30.0, s[1]))
	hero.global_position.y = ray(hero.global_position, hero.global_position + Vector3.DOWN * 60.0)["position"].y + 0.1
	await frames(30)
	hero.health.reset()
	clock(7, 15.0)
	var y: float = fountains._surface(7, Vector3(s[0], 0.0, s[1]))
	put(Vector3(s[0] + 3.0, y + 0.2, s[1]))
	await frames(40)
	ok(hero.fire.is_burning() and hero.health.hp < hero.health.max_hp, "a hero in lava catches fire (%d of %d health)" % [hero.health.hp, hero.health.max_hp])
	await frames(130)
	var out: float = hero.health.hp
	ok(Vector2(hero.global_position.x - s[0], hero.global_position.z - s[1]).length() > 14.0, "the hero is back on firm ground")
	ok(out < hero.health.max_hp * 0.8 and hero.fire.is_burning(), "... still burning, and nothing was healed (%d)" % out)
	await frames(360)
	ok(not hero.fire.is_burning() and hero.health.hp < out and hero.health.hp > 0.0, "the fire went out (%d health left)" % hero.health.hp)
	var later: float = hero.health.hp
	await frames(90)
	ok(hero.health.hp == later, "... and costs nothing more")


func thrown() -> void:
	print("thrown")
	var up := 0
	var away := 0
	for i in lf.SITES.size():
		var s: Array = lf.SITES[i]
		if s[2] != lf.VENT:
			continue
		hero.health.reset()
		hero.fire.put_out()
		var y: float = fountains._vents[i].position.y
		put(Vector3(s[0] + 0.8, y + 0.8, s[1]))
		clock(i, 12.0)
		await frames(40)
		var from: Vector3 = hero.global_position
		ok(from.y < y + 1.2, "vent %d carries a hero who walks over it" % i)
		var top := from.y
		var left := false
		var air := 0
		for n in 260:
			if n < 30:
				clock(i, 1.0)
			else:
				clock(i, 12.0)
			await physics_frame
			top = maxf(top, hero.global_position.y)
			left = left or not hero.is_on_floor()
			if left and n > 30 and hero.is_on_floor():
				air = n
				break
		var far: float = Vector2(hero.global_position.x - from.x, hero.global_position.z - from.z).length()
		ok(top - from.y > 3.0 and top - from.y < 16.0 and air > 0, "vent %d throws the hero %.1f m high and %.1f m far" % [i, top - from.y, far])
		ok(hero.fire.is_burning(), "... and sets them on fire")
		if far > 7.0:
			away += 1
		else:
			up += 1
	print("  up %d, away %d" % [up, away])
	hero.health.reset()
	hero.fire.put_out()


func driven_over() -> void:
	print("driven over")
	var s: Array = lf.SITES[21]
	var v: Node3D = (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new()
	world.add_child(v)
	v.load_vehicle_spec((load("res://scripts/vehicles/vehicle_catalog.gd") as GDScript).get_spec("speeder_74z"))
	var y: float = fountains._vents[21].position.y
	put(Vector3(s[0] + 20.0, y + 3.0, s[1]))
	v.global_position = Vector3(s[0] + 1.0, y + 1.5, s[1])
	await frames(60)
	var from: float = v.global_position.y
	world._player_mode = "vehicle"
	world._active_speeder = v
	var at := Vector2(v.global_position.x, v.global_position.z)
	var top := from
	for n in 120:
		clock(21, 1.0 if n < 30 else 12.0)
		await physics_frame
		top = maxf(top, v.global_position.y)
	var far: float = at.distance_to(Vector2(v.global_position.x, v.global_position.z))  # the fountain throws up or away
	ok(top - from > 2.0 or (top - from > 0.8 and far > 3.0), "a speeder on a vent is thrown up or away (%.1f m, %.1f m)" % [top - from, far])
	ok(not hero.fire.is_burning(), "... its driver does not burn")
	world._active_speeder = null
	world._player_mode = "foot"
	v.queue_free()
