extends SceneTree

# Lets every target that can flee do so, headless with --fixed-fps 60: the speeder must reach a hideout on solid ground
# where the fight goes on, a wrecked vehicle must end the escape, a ship must lead to a chase in space and back.
# Target ids after "--" (default: all).

var world: Node
var hero: Node3D
var hunt: Node
var failures := PackedStringArray()


func _initialize() -> void:
	var ids: PackedStringArray = OS.get_cmdline_user_args()
	await process_frame
	RenderingServer.render_loop_enabled = false
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	hunt = world._bounty_hunt
	hero.stats.seen_intro_cutscene = true
	hero.health.invulnerable = true
	await _wait(1.0)
	for t: Dictionary in (load("res://scripts/rpg/bounty_system.gd") as GDScript).get("TARGETS"):
		if t.has("escape") and (ids.is_empty() or ids.has(str(t["id"]))):
			if world._current_system_planet != str(t["planet"]):
				world._switch_active_planet_surface(str(t["planet"]))
				await _wait(0.5)
			await _wreck_it(t)
			await _let_go(t)
	if ids.is_empty() or ids.has("space"):
		await _space_fight("gamma_patrol")
		await _space_fight("black_talon")
	for f in failures:
		print("PROBLEM ", f)
	print("escapes done, problems: %d" % failures.size())
	quit(0 if failures.is_empty() else 1)


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return false


# The bounty as if just taken at the board, and nothing else
func _take(id: String, extra: Dictionary = {}) -> void:
	var bs := load("res://scripts/rpg/bounty_system.gd") as GDScript
	var m: Dictionary = bs.call("mission_for", hero.stats, bs.call("get_target", id))
	m.merge(extra)
	hero.stats.active_missions.assign([m])


func _bounty() -> Dictionary:
	var taken: Array = hero.stats.active_missions.filter(func(m: Dictionary) -> bool: return m.has("bounty"))
	return taken[0] if not taken.is_empty() else {}


func _panel() -> String:
	return "%s | %s" % [world._mission_dir._title.text, world._mission_dir._info.text]


func _start(t: Dictionary) -> void:
	hunt._clear_squad()
	_take(str(t["id"]))
	hero.global_position = hunt.place_position(t) + Vector3(20, 2.0, 0)
	hero.velocity = Vector3.ZERO
	await _wait(1.5)
	for g in hunt._squad:
		g.health.take_damage(99999.0)
	hunt._npc.brain.alert(hero.global_position)
	hunt._npc.health.damage_mult = 1.0
	hunt._npc.health.take_damage(hunt._npc.health.hp * 0.65)


func _until(done: Callable, sec: float) -> float:
	var waited: float = 0.0
	while not done.call() and waited < sec:
		await _wait(0.1)
		waited += 0.1
	return waited


func _wreck_it(t: Dictionary) -> void:
	await _start(t)
	var id: String = str(t["id"])
	var ride: Node3D = hunt._getaway
	var secs: float = await _until(func() -> bool: return ride.is_leaving(), 30.0)
	print("%s: reaches the %s after %.1f s" % [id, "ship" if ride.is_ship else "speeder", secs])
	if not ride.is_leaving():
		failures.append(id + ": never reached the getaway, %.0f m away" % hunt._npc.global_position.distance_to(ride.global_position))
		return
	await _wait(1.0)
	ride.health.take_damage(99999.0)
	await _wait(1.0)
	var npc: Node3D = hunt._npc
	if npc == null or not npc.visible or npc.brain._fleeing or npc.collision_layer == 0 or not npc.is_physics_processing():
		failures.append(id + ": does not fight on after the wreck")
		return
	npc.health.take_damage(99999.0)
	await _wait(0.3)
	if not _bounty().is_empty():
		failures.append(id + ": not paid after the wreck")


func _let_go(t: Dictionary) -> void:
	await _start(t)
	var id: String = str(t["id"])
	var ride: Node3D = hunt._getaway
	if not ride.is_ship:
		var from: Vector3 = ride.global_position
		await _until(func() -> bool: return ride.is_leaving(), 30.0)
		var secs: float = await _until(func() -> bool: return not ride.is_leaving(), 40.0)
		await _wait(1.0)
		var npc: Node3D = hunt._npc
		var over: float = npc.global_position.y - world._heat_sys._ground_height(npc.global_position.x, npc.global_position.z)
		print("  drove %.0f m in %.1f s, stands %.1f m over the ground, '%s'" % [from.distance_to(npc.global_position), secs, over, _panel()])
		if from.distance_to(npc.global_position) < 25.0 or over < -1.0 or over > 4.0:
			failures.append(id + ": bad hideout")
		hero.global_position = npc.global_position + Vector3(8, 1, 0)
		await _wait(2.0)
		if not npc.brain.is_alerted():
			failures.append(id + ": does not fight on at the hideout")
		npc.health.take_damage(99999.0)
		await _wait(0.3)
		if not _bounty().is_empty():
			failures.append(id + ": not paid at the hideout")
		return
	await _until(func() -> bool: return _bounty().has("fled_at"), 45.0)
	print("  fled: %s, '%s'" % [_bounty(), _panel()])
	if not _bounty().has("fled_at") or hunt._npc != null:
		failures.append(id + ": did not get away to space")
		return
	# It lands again
	_bounty()["fled_at"] -= 1000.0
	await _wait(1.0)
	if hunt._npc == null or hunt._npc.health.hp > hunt._npc.health.max_hp * 0.6 or hunt._getaway != null:
		failures.append(id + ": did not land again hurt and without a ship")
	# And the other way: shot down in space
	hunt._clear_squad()
	_take(id, {"fled_at": Time.get_unix_time_from_system()})
	world._player_mode = "pilot"
	world._controlled_ship = world._active_ship
	hunt._tick_space(hero.stats.active_missions, true)
	if hunt._chased == null or hunt._chased._model == null:
		failures.append(id + ": no ship to chase in space")
	else:
		hunt._chased.apply_damage(5000.0)
		if not _bounty().is_empty():
			failures.append(id + ": not paid for the space chase")
	world._player_mode = "foot"
	await _wait(0.5)


# The fighters of a space bounty must come to the ship, hurt it, and count when shot down
func _space_fight(id: String) -> void:
	hunt._clear_squad()
	_take(id)
	var ship: Node3D = world._active_ship
	world._controlled_ship = ship
	world._player_mode = "pilot"
	ship.global_position = Vector3(3000.0, 9000.0, 3000.0)
	ship.set_physics_process(false)
	await _wait(1.0)
	var came: int = hunt._ties.size()
	var before: float = ship.hull + ship.shields
	await _wait(25.0)
	var lost: float = before - ship.hull - ship.shields
	print("%s: %d fighters came, a ship that stands still loses %.0f of %.0f in 25 s" % [id, came, lost, before])
	if came == 0 or lost <= 0.0:
		failures.append(id + ": the fighters do not fight")
	for i in 40:
		if _bounty().is_empty():
			break
		for t in hunt._ties.duplicate():
			if is_instance_valid(t) and not t.is_dead:
				t.apply_damage(5000.0)
		await _wait(0.3)
	if not _bounty().is_empty():
		failures.append(id + ": not paid, %s" % _bounty())
	world._player_mode = "foot"
	await _wait(0.3)


func _wait(sec: float) -> void:
	for i in ceili(sec * 60.0):
		await physics_frame
