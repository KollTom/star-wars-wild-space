extends SceneTree

# Plays co-op with a real server and three real clients on this computer and checks what the first player sees of the others.
#   godot --headless --path . -s tests/play_coop.gd                      (everything)
#   godot --headless --path . -s tests/play_coop.gd -- ships animals     (some)
# The first player starts the others and tells them what to do through ask(), they answer over the game's own connection.
# With a window (not headless) every picture() is saved to user://coop/.

const ALL := ["ships", "damage", "cuts", "lean", "seats", "voice", "animals", "mount", "life", "missions", "camp", "foes", "barge", "canyon", "team", "bounty", "calf", "jawas", "boss", "hangar", "space", "ties", "hijack", "fire", "virelia", "station"]  # the station last, it leaves everybody in space

var net: Node
var world: Node3D
var hero: CharacterBody3D
var coop: Node3D
var me := "anna"
var planet := "kessara"  # whose animals zoo() gives
var port := 7790
var others := {}  # name -> peer id
var passed := 0
var failed := 0
var _answers := {}
var _asked := 0
var _children: Array[int] = []
var shots := {}  # kind of shot drawn here for someone else -> how many


func _init() -> void:
	call_deferred("_run")


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
	print("  ok   " if cond else "  FAIL ", what)


func _run() -> void:
	Engine.max_fps = 60
	RenderingServer.render_loop_enabled = false  # only for pictures, drawing without a graphics card is slow
	net = root.get_node("HolonetNet")
	net.world_received.connect(_on_message)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var todo: Array = Array(args)
	create_timer(700.0).timeout.connect(_finish)  # never hangs
	var run: String = str(int(Time.get_unix_time_from_system()))
	var code := ""
	if args.has("--guest"):
		me = args[1]
		port = int(args[2])
		code = args[3]
		run = args[4]
	else:
		port = 7800 + randi() % 1000
		_children.append(OS.create_instance(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--", "--server", "--port", str(port)]))
		await create_timer(4.0).timeout
	net.connect_to_server("127.0.0.1", port)
	await net.multiplayer.connected_to_server
	net.request_login(me + run, "coop_pass_1")
	await net.login_completed
	net.request_create_hero(me.capitalize(), "Force Exile", "viridian")
	var heroes: Array = (await net.heroes_updated)[0]
	if code == "":
		net.request_create_room(heroes[0]["hero_id"])
	else:
		net.request_join_room(code, heroes[0]["hero_id"])
	net.room_error.connect(func(m: String) -> void: printerr(me, ": ", m))
	await net.room_entered
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	coop = world._coop
	above_home = world._unified_space.to_sector(Vector3(0, 2600, 0))  # now, because flights move the middle of space
	node_added.connect(func(n: Node) -> void:
		if n.get("is_copy") == true:
			var what: String = "grenade" if n is RigidBody3D else "bolt"
			shots[what] = int(shots.get(what, 0)) + 1)
	hero.stats.seen_intro_cutscene = true
	if world._intro_cutscene != null:
		world._intro_cutscene.skip()
	# A new hero has no ship yet
	world._spawn_active_ship("cr90_corvette")
	world._spawn_active_ship({"anna": "yt1300", "bert": OS.get_environment("SHIP") if OS.has_environment("SHIP") else "xwing", "cleo": "yt1300"}[me])
	world._deploy_speeder_by_id("speeder_74z", world.SPEEDER_BAY_POS)
	if code != "":
		net.send_world(&"test_ready", me, true)
		net.multiplayer.server_disconnected.connect(quit)
		return
	for who: String in ["bert", "cleo"]:
		_children.append(OS.create_instance(["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "tests/play_coop.gd", "--", "--guest", who, str(port), net.current_room_code, run]))
	if not await until(func() -> bool: return others.size() == 2, 120.0):
		ok(false, "Both friends joined")
		return _finish()
	if todo.is_empty():
		todo = ALL
	for t: String in todo:
		print(t)
		await call("play_" + t)
	_finish()


func _finish() -> void:
	print("Co-op after %d s: %d passed, %d failed" % [Time.get_ticks_msec() / 1000, passed, failed])
	for pid in _children:
		OS.kill(pid)
	quit(1 if failed > 0 else 0)


func _on_message(pid: int, kind: StringName, data: Variant) -> void:
	match kind:
		&"test_ready":
			others[data] = pid
		&"test_ask":
			others["anna"] = pid
			var e := Expression.new()
			e.parse(data[1], ["w", "h"])
			var res: Variant = e.execute([world, hero], self)
			if e.has_execute_failed():
				printerr(me, ": ", data[1], ": ", e.get_error_text())
			net.send_world(&"test_answer", [data[0], null if res is Object else res], true, pid)
		&"test_answer":
			_answers[data[0]] = data[1]


# Runs an expression in a friend's game (w = world, h = hero, functions of this script) and returns what it gives
func ask(who: String, expression: String) -> Variant:
	_asked += 1
	var id: int = _asked
	net.send_world(&"test_ask", [id, expression], true, others[who])
	await until(func() -> bool: return _answers.has(id), 10.0)
	return _answers.get(id)


func until(cond: Callable, sec: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(sec * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await physics_frame
	return true


func wait(sec: float) -> void:
	await create_timer(sec).timeout


func press(action: String, on: bool = true) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func put(node: Object, prop: String, value: Variant) -> void:
	node.set(prop, value)


func rec(who: String, slot: String) -> Dictionary:
	return coop.fleets.get(others[who], {}).get(slot, {})


func ghost(who: String, slot: String) -> Node3D:
	var g: Variant = rec(who, slot).get("ghost")
	return g if is_instance_valid(g) and g.visible else null


func friend(who: String) -> Node3D:
	return world._remote_heroes[others[who]]


# from and at are relative to what the camera follows
func picture(file: String, of: Node3D, from: Vector3, at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	of.add_child(cam)
	RenderingServer.render_loop_enabled = true
	cam.look_at_from_position(of.to_global(from), of.to_global(at))
	var before: Camera3D = root.get_camera_3d()
	cam.make_current()
	for i in 6:
		await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://coop")
	root.get_texture().get_image().save_png("user://coop/%s.png" % file)
	if before != null:
		before.make_current()
	cam.queue_free()
	RenderingServer.render_loop_enabled = false


# ---------------------------------------------------------------- the scenes
func play_ships() -> void:
	ok(await until(func() -> bool: return ["pad", "cap", "speeder"].all(func(s: String) -> bool: return rec("bert", s).has("info") and rec("bert", s).has("xf")), 5.0), "Bert's ships and speeder are known")
	ok(ghost("bert", "pad") == null, "Bert's ship on the same pad is not drawn into mine")
	await ask("bert", "w._enter_pilot_mode(w._pad_ship)")
	await ask("bert", "w._pad_ship.trigger_liftoff()")
	await ask("bert", "press('move_forward')")
	ok(await until(func() -> bool: return ghost("bert", "pad") != null and not ghost("bert", "pad").is_landed, 8.0), "I see Bert take off")
	await wait(1.5)
	var g: Node3D = ghost("bert", "pad")
	if g == null:
		return
	var a: Vector3 = g.global_position
	await wait(0.5)
	ok(a.distance_to(g.global_position) > 2.0, "Bert's ship moves (%.1f m in half a second)" % a.distance_to(g.global_position))
	ok(g.collision_layer == 0, "It pushes nobody around while it flies")
	var b: Node3D = friend("bert")
	ok(b.visible and b.global_position.distance_to(g.to_global(g.ship_spec["cockpit_pos"])) < 3.0, "Bert sits in the cockpit")
	await ask("bert", "press('move_forward', false)")
	await ask("bert", "put(w._pad_ship, 'velocity', Vector3(0, 0, 0))")
	var off: float = 999.0
	for i in 10:
		await wait(0.3)
		off = _apart(await ask("bert", "w._pad_ship.global_position"), g.global_position)
		if off < 3.0:
			break
	ok(off < 3.0, "It is where Bert's ship really is (%.2f m apart)" % off)
	var eyes: Vector3 = g.ship_spec["cockpit_pos"]
	await picture("flying", g, Vector3(9, 4, -13), Vector3.ZERO)
	await picture("cockpit", g, eyes + Vector3(2.4, 1.0, -2.6), eyes)
	await ask("bert", "w._pad_ship.systems.set_lights(true)")
	await ask("bert", "w._pad_ship.systems.start_landing_assist()")
	ok(await until(func() -> bool: return g.is_landed, 40.0), "I see Bert land")
	ok(g.systems.lights_on, "with the lights on")
	await ask("bert", "w._exit_seat_to_foot()")
	await wait(1.0)
	ok(b.visible and _apart(await ask("bert", "h.global_position"), b.global_position) < 1.0, "Bert gets out and stands where Bert really is")
	ok(ghost("cleo", "pad") == null, "Cleo's ship is still hidden on the pad")
	# The speeder
	await ask("cleo", "w._enter_speeder_mode()")
	await ask("cleo", "press('move_forward')")
	ok(await until(func() -> bool: return ghost("cleo", "speeder") != null, 5.0), "I see Cleo's speeder")
	await wait(1.0)
	var v: Node3D = ghost("cleo", "speeder")
	var c: Node3D = friend("cleo")
	ok(v != null and c.global_position.distance_to(v.global_position) < 1.5, "Cleo rides on it")
	await ask("cleo", "press('move_forward', false)")
	await wait(2.0)
	var low: float = v.global_position.y
	# It needs speed to jump, but stands at a wall here
	ok(await ask("cleo", "[put(w._active_speeder, 'velocity', Vector3(5, 0, 0)), w._active_speeder.jump()][1]") == true, "Cleo jumps with it")
	ok(await until(func() -> bool: return v.global_position.y > low + 1.2 and c.global_position.distance_to(v.global_position) < 1.5, 2.0), "and I see both in the air")
	await wait(2.0)
	ok(absf(v.global_position.y - low) < 0.6, "and back on the ground")
	await picture("speeder", v, Vector3(-2.2, 1.6, -2.6), Vector3.UP * 0.8)
	await ask("cleo", "w._exit_speeder_mode()")


func _apart(real: Variant, seen: Vector3) -> float:
	return coop._wrapped((real as Vector3) - seen).length() if real is Vector3 else INF


func play_damage() -> void:
	await ask("bert", "w._enter_pilot_mode(w._pad_ship)")
	await ask("bert", "put(w._pad_ship, 'is_landed', false)")
	await ask("bert", "put(w._pad_ship, 'global_position', Vector3(0, 400, -300))")
	ok(await until(func() -> bool: return ghost("bert", "pad") != null and ghost("bert", "pad").global_position.y > 200.0, 12.0), "I see Bert high up")
	var g: Node3D = ghost("bert", "pad")
	var d: Node = g.damage
	ok(d.is_fine() and d._smoke[0] == null, "nothing is broken")
	await ask("bert", "w._pad_ship._ignite_fire_at(Vector3(0, 1, 0), 0.9)")
	await ask("bert", "w._pad_ship.damage.hit(Vector3(-2, 0, 5), w._pad_ship.max_hull * 0.3)")
	ok(await until(func() -> bool: return d._smoke[0] != null, 3.0), "I see the left engine smoke")
	ok(d.parts["engine_r"] == 1.0 and d._shown_fires.size() == 1, "and the hull burn (%s)" % d.parts)
	await ask("bert", "w._pad_ship._clear_hull_fires()")
	await ask("bert", "w._pad_ship.damage.start_fall()")
	ok(await until(func() -> bool: return d.falling and d._smoke[1] != null and d._shown_fires.is_empty(), 3.0), "I see Bert go down, the fire is out")
	await wait(1.0)
	await picture("falling", g, Vector3(12, 4, -14), Vector3.ZERO)
	await ask("bert", "w._pad_ship.damage.crash_land()")
	ok(await until(func() -> bool: return not d.falling and g.is_landed, 3.0), "and the crash landing")
	await ask("bert", "w._pad_ship.damage.reset()")
	await ask("bert", "w._exit_seat_to_foot()")
	# A passing ship that Cleo shoots down falls the same way in every game
	await ask("cleo", "w.find_child('TrafficShip_0', true, false).apply_damage(9999.0)")
	ok(await until(func() -> bool: return get_node_count_in_group("falling_ships") == 1, 3.0), "I see the ship fall that Cleo hit")
	var f: Node3D = get_first_node_in_group("falling_ships")
	var real: Variant = await ask("cleo", "falling_at()")
	ok(f != null and _apart(real, f.global_position) < 25.0, "on the same way (%.0f m apart)" % (_apart(real, f.global_position) if f != null else -1.0))
	var lands: bool = f != null and f._spot != Vector3.INF
	await until(func() -> bool: return get_node_count_in_group("falling_ships") == 0, 16.0)
	await wait(1.0)
	ok(await ask("cleo", "is_instance_valid(w._wrecks.ship)") == lands and (ghost("cleo", "wreck") != null) == lands, "with the same end (%s)" % ("a wreck" if lands else "nothing left"))
	await ask("cleo", "w._wrecks.clear()")
	await until(func() -> bool: return rec("cleo", "wreck").is_empty(), 3.0)
	# Somebody else's ship that Cleo shot down
	await ask("cleo", "w._wrecks.land('res://assets/models/ships/ship_tie_ln.glb', w._wrecks.find_spot(Vector3(0, 60, 0), Vector3(0, 0, -1)), 0.5)")
	ok(await until(func() -> bool: return ghost("cleo", "wreck") != null, 5.0), "I see Cleo's wreck")
	var t: Node3D = ghost("cleo", "wreck")
	ok(t != null and _apart(await ask("cleo", "w._wrecks.ship.global_position"), t.global_position) < 1.0 and is_instance_valid(rec("cleo", "wreck").get("column")), "where it lies, under its smoke")
	await picture("wreck", t, Vector3(10, 4, -14), Vector3.UP)
	# Its pilot climbs out and repairs. I see the marker, him and his torch, and can beat him for Cleo.
	await ask("cleo", "put(w._wrecks.current.crew, '_force', -10.0)")
	ok(await until(func() -> bool: return world._wrecks.markers().any(func(m: Dictionary) -> bool: return str(m["label"]).contains("leaves in")), 4.0), "Cleo's wreck is marked for me (%s)" % str(world._wrecks.markers()))
	await ask("cleo", "w._hero.respawn_at_start(w._wrecks.ship.global_position + Vector3(45, 1, 0))")
	world._hero.respawn_at_start(t.global_position + Vector3(0, 1, 50))
	var crew := func() -> Array: return world.fight.recs.values().filter(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("w:") and is_instance_valid(r["node"]))
	ok(await until(func() -> bool: return crew.call().size() == 1, 15.0), "I see its pilot")
	if crew.call().size() == 1:
		var pilot: Node3D = crew.call()[0]["node"]
		ok(await until(func() -> bool: return pilot.waiting, 8.0), "at work on the ship")
		await picture("wreck_crew", pilot, Vector3(4, 2, -5), Vector3.UP)
		for i in 8:
			if is_instance_valid(pilot) and not pilot.health_is_gone():
				pilot.health.take_damage(60.0, false, pilot.global_position, "blaster")
			await wait(0.4)
		ok(await until(func() -> bool: return world._wrecks._friend_crates.size() == 1, 6.0), "I beat him, and the cargo is there for me too")
		ok(await ask("cleo", "w._wrecks.current.beaten") == true, "the ship is Cleo's")
	await ask("cleo", "w._wrecks.ship.damage.repair(1.0, true)")
	ok(await until(func() -> bool: return rec("cleo", "wreck").get("column") == null or not is_instance_valid(rec("cleo", "wreck")["column"]), 3.0), "Patched up, the smoke ends")
	await ask("cleo", "w._wrecks.clear()")
	ok(await until(func() -> bool: return rec("cleo", "wreck").is_empty(), 3.0), "A cleared wreck is gone for me too")
	# Cleo's game moves the ship that I shoot down: the wreck is mine
	for i in 10:
		await ask("cleo", "shoot_down(%d, %d)" % [i * 20, root.multiplayer.get_unique_id()])
	ok(await until(func() -> bool: return world._wrecks.ship != null, 15.0) and await ask("cleo", "w._wrecks.ship == null"), "What I shoot down in Cleo's game becomes my wreck")
	world._wrecks.clear()


var above_home: Vector3


func shoot_down(x: float, by: int) -> void:
	load("res://scripts/flight/falling_ship.gd").spawn(world, "res://assets/models/ships/ship_tie_ln.glb", Transform3D(Basis(), Vector3(x, 70, 200)), Vector3(0, 0, -30), by)


func cuts() -> GDScript:
	return load("res://scripts/combat/saber_cuts.gd")


# Swings a lightsaber n times at one of my own things, from above onto a place on it
func slash(what: Node3D, x: float, z: float, n: int) -> void:
	for i in n:
		for k in 6:
			var at: Vector3 = what.global_transform * Vector3(x + k * 0.1, 0.0, z)
			var found: Array = cuts().touch([what] as Array[Node3D], at + Vector3.UP * 6.0, at)
			if not found.is_empty():
				cuts().of(what).burn(found[1], found[2], found[3])
				if k == 5:
					cuts().of(what).lift()
					cuts().of(what).strike(found[2], false)


func lines_on(what: Node3D) -> int:
	var c: Node = cuts().of(what, false) if what != null else null
	return c.state()[0].size() if c != null else 0


func cut_off(what: Node3D) -> Array:
	var c: Node = cuts().of(what, false) if what != null else null
	return c.gone.keys() if c != null else []


func getaway() -> Node3D:
	for r: Dictionary in world.fight.recs.values():
		if r["kind"] == "getaway" and is_instance_valid(r["node"]):
			return r["node"]
	return null


# What lightsabers do to ships
func play_cuts() -> void:
	await ask("bert", "put(w._pad_ship, 'global_position', Vector3(-300, w._heat_sys._ground_height(-300, 300) + 0.1, 300))")
	safe(Vector3(-290, 0, 312))
	ok(await until(func() -> bool: return ghost("bert", "pad") != null and ghost("bert", "pad").visible, 12.0), "I see Bert's ship")
	await ask("bert", "slash(w._pad_ship, -4.0, 1.8, 1)")
	ok(await until(func() -> bool: return lines_on(ghost("bert", "pad")) > 0, 3.0), "and the scorch mark on it (%d lines)" % lines_on(ghost("bert", "pad")))
	ok(cuts().is_safe(ghost("bert", "pad")), "I can't cut it")
	var before: int = lines_on(ghost("bert", "pad"))
	cuts().throw_at(ghost("bert", "pad").global_transform * Vector3(-4.0, 4.0, 1.8), Vector3.DOWN, 5.0, self)
	ok(lines_on(ghost("bert", "pad")) == before, "nor burn it")
	await ask("bert", "slash(w._pad_ship, -4.0, 1.8, 11)")
	ok(await until(func() -> bool: return cut_off(ghost("bert", "pad")) == ["wing_l"], 3.0), "Bert cuts his own wing off, I see it gone")
	ok(not world.find_children("CutOffPart*", "", false, false).is_empty(), "and lying there")
	await picture("cuts", ghost("bert", "pad"), Vector3(-7, 4, 9), Vector3.UP)
	var r: Dictionary = rec("bert", "pad")
	coop._free_ghost(r)
	await wait(0.5)
	ok(cut_off(ghost("bert", "pad")) == ["wing_l"], "It stays gone when I see the ship later again")
	await ask("bert", "w._spawn_active_ship('xwing')")
	await ask("bert", "put(w._pad_ship, 'global_position', Vector3(-300, w._heat_sys._ground_height(-300, 300) + 0.1, 300))")
	ok(await until(func() -> bool: return ghost("bert", "pad") != null and lines_on(ghost("bert", "pad")) == 0 and cut_off(ghost("bert", "pad")).is_empty(), 5.0), "Repair and recall: new for me too")

	# The speeder in two
	await ask("bert", "w._deploy_speeder_by_id('speeder_74z', Vector3(-310, w._heat_sys._ground_height(-310, 300) + 1.2, 300))")
	ok(await until(func() -> bool: return ghost("bert", "speeder") != null and ghost("bert", "speeder").visible, 5.0), "I see Bert's speeder")
	await ask("bert", "slash(w._active_speeder, -0.3, 0.5, 9)")
	ok(await until(func() -> bool: return cut_off(ghost("bert", "speeder")) == ["half"] or not ghost("bert", "speeder").visible, 2.0), "and how he cuts it in two")
	ok(world.find_children("CutOffPart*", "", false, false).size() >= 2, "Both halves lie here")

	# The speeder a wanted man would flee with belongs to nobody: both of us can cut it
	root.get_node("GameSettings").dev_mode = true
	root.get_node("GameSettings").set("dev_unlock_missions", true)
	hunt("renn_tolvar")
	await wait(0.5)
	var at: Vector3 = world._bounty_hunt.place_position({"region": "crimson_mesa", "planet": "kessara"})
	safe(at + Vector3(20, 0, 0))
	await ask("bert", "safe(Vector3(%f, 0, %f))" % [at.x + 20.0, at.z + 6.0])
	ok(await until(func() -> bool: return getaway() != null, 8.0), "The getaway speeder stands here")
	if getaway() == null:
		return
	await wait(2.0)
	slash(getaway(), -0.3, 0.3, 2)
	await wait(0.6)
	ok(int(await ask("bert", "lines_on(getaway())")) == lines_on(getaway()) and lines_on(getaway()) > 0, "Bert sees what I burnt into it")
	await ask("bert", "slash(getaway(), -0.3, 0.3, 2)")
	ok(await until(func() -> bool: return getaway() == null or getaway().state == 4, 3.0), "My two hits and his two cut it in half, so nobody flees with it")


func falling_at() -> Variant:
	var f: Node3D = get_first_node_in_group("falling_ships")
	return f.global_position if f != null else null


func play_space() -> void:
	await ask("bert", "w._enter_pilot_mode(w._pad_ship)")
	await ask("bert", "put(w._pad_ship, 'is_landed', false)")
	await ask("bert", "put(w._pad_ship, 'global_position', Vector3(0, 2600, 0))")
	ok(await until(func() -> bool: return rec("bert", "pad").get("place", "") == "space", 5.0), "Bert is in space")
	world._enter_pilot_mode(world._pad_ship)
	world._pad_ship.is_landed = false
	world._pad_ship.global_position = Vector3(60, 2600, 80)
	ok(await until(func() -> bool: return world._in_orbit_view and ghost("bert", "pad") != null, 4.0), "In space I see Bert's ship")
	var real: Vector3 = await ask("bert", "w._unified_space.to_sector(w._pad_ship.global_position)")
	var g: Node3D = ghost("bert", "pad")
	if g != null:
		ok(world._unified_space.to_sector(g.global_position).distance_to(real) < 25.0, "at the same place of the sector")
	ok(not friend("cleo").visible, "Cleo on the ground is out of sight")
	# Far away, both sides have moved their origin
	await ask("bert", "put(w._pad_ship, 'global_position', w._pad_ship.global_position + Vector3(0, 0, 20000))")
	world._pad_ship.global_position += Vector3(0, 0, 19900)
	await wait(1.5)
	real = await ask("bert", "w._unified_space.to_sector(w._pad_ship.global_position)")
	g = ghost("bert", "pad")
	ok(g != null and world._unified_space.to_sector(g.global_position).distance_to(real) < 25.0, "also 20 km further")
	# Down again, for what is tested next
	come_down()
	await ask("bert", "come_down()")
	await wait(2.5)
	await wait(1.0)
	ok(not world._in_orbit_view and world._player_mode == "foot" and hero.global_position.y < 100.0 and friend("bert").visible and friend("cleo").visible, "Back on the ground we all see each other")


# In and out of Bert's big ship while it flies, on foot in there, up into space and to another planet
func play_hangar() -> void:
	await ask("bert", "w._enter_pilot_mode(w._capital_ship)")
	await ask("bert", "put(w._capital_ship, 'is_landed', false)")
	await ask("bert", "put(w._capital_ship, 'global_position', Vector3(0, 500, 300))")
	await ask("bert", "press('move_forward')")
	world._spawn_active_ship("xwing")
	var ship: Node3D = world._pad_ship
	world._enter_pilot_mode(ship)
	ship.is_landed = false
	ship.global_position = Vector3(0, 480, 300)
	ok(await until(func() -> bool: return ghost("bert", "cap") != null and ghost("bert", "cap").velocity.length() > 110.0, 15.0), "I see Bert's big ship fly")
	var big: Node3D = ghost("bert", "cap")
	if big == null:
		return
	var bay: Dictionary = big.ship_spec["hangar_bay"]
	await wait(1.0)
	ship.global_basis = big.global_basis.orthonormalized()
	ship.global_position = big.to_global(Vector3(0, 5, bay["bounds_max"].z + 15.0))
	ship.velocity = big.velocity
	await wait(0.5)
	ok(world._carrier == big and big.get_meta("solid"), "Right behind it my ship goes along with it")
	var a: Vector3 = big.to_local(ship.global_position)
	var b: Vector3 = big.global_position
	await wait(1.5)
	ok(big.global_position.distance_to(b) > 30.0 and big.to_local(ship.global_position).distance_to(a) < 25.0, "It flew %.0f m, I drifted %.1f m" % [big.global_position.distance_to(b), big.to_local(ship.global_position).distance_to(a)])
	ok(await ask("bert", "w._capital_ship.systems.ramp_open") == false and big.hangar_door.shut == 1.0, "The hangar door is shut")
	ship.systems.toggle_ramp()
	ok(await until(func() -> bool: return big.hangar_door.shut == 0.0, 12.0) and await ask("bert", "w._capital_ship.systems.ramp_open") == true, "I open it from my ship, for both of us")
	# In
	ship.velocity = Vector3.ZERO
	ship.throttle = 0.0
	ship.global_position = big.to_global(bay["pad_local"] + Vector3(2, 2.5, 4))
	await wait(0.3)
	ship.is_landed = true
	await wait(1.0)
	ok(world._guest_bays.get(ship) == big, "I land in the hangar")
	var up: Variant = await ask("bert", "w._capital_ship.global_position.y")
	await wait(1.0)
	ok(absf(await ask("bert", "w._capital_ship.global_position.y") - up) < 2.0, "and don't push Bert's ship upwards")
	await ask("bert", "put(w._capital_ship, 'rotation', Vector3(0.1, 0.9, 0))")
	await wait(1.5)
	a = big.to_local(ship.global_position)
	var seen: Variant = await ask("bert", "on_my_ship('anna')")
	ok(seen is Vector3 and seen.distance_to(a) < 0.3, "Bert sees my ship at the same place on the deck (%s, %s)" % [a, seen])
	# On foot
	world._exit_seat_to_foot()
	await wait(0.5)
	a = big.to_local(hero.global_position)
	b = big.global_position
	for i in range(1, 15):  # it turns in a second and a half, as tight as a ship can
		await ask("bert", "put(w._capital_ship, 'rotation', Vector3(%f, %f, 0))" % [lerpf(0.1, -0.1, i / 14.0), 0.9 + i * 0.05])
		await wait(0.1)
	await wait(0.5)
	ok(world._player_mode == "foot" and world._riding and big.global_position.distance_to(b) > 20.0 and big.to_local(hero.global_position).distance_to(a) < 0.5, "I stand in the hangar while it flies and turns (%.2f m off)" % big.to_local(hero.global_position).distance_to(a))
	press("move_forward")
	await wait(0.6)
	press("move_forward", false)
	await wait(1.0)
	var walked: float = big.to_local(hero.global_position).distance_to(a)
	ok(walked > 0.8 and walked < 12.0, "and can walk there (%.1f m)" % walked)
	for i in 10:
		seen = await ask("bert", "friend_on_my_ship('anna')")
		if seen is Vector3 and seen.distance_to(big.to_local(hero.global_position)) < 0.5:
			break
		await wait(0.2)
	ok(seen is Vector3 and seen.distance_to(big.to_local(hero.global_position)) < 0.5, "Bert sees me there (%s, %s)" % [big.to_local(hero.global_position), seen])
	# Up into space and to the next planet, with me on board
	await ask("bert", "put(w._capital_ship, 'rotation', Vector3(0.9, 0, 0))")
	await ask("bert", "put(w._capital_ship, 'global_position', Vector3(600, 850, 0))")
	ok(await until(func() -> bool: return world._in_orbit_view, 20.0), "We fly up into space")
	await wait(1.5)
	ok(world._riding and big.visible and world._boarded_ship == big, "and I am still on board")
	await ask("bert", "put(w._capital_ship, 'global_position', Vector3(0, 2600, 0))")
	await ask("bert", "w._on_hyperspace_jump('ignis')")
	ok(await until(func() -> bool: return world._current_system_planet == "ignis", 15.0), "Bert's jump takes me along to Ignis")
	await wait(1.0)
	ok(world._riding and big.to_local(hero.global_position).length() < 60.0 and ship.global_position.distance_to(big.global_position) < 60.0, "still in the hangar, with my ship")
	# Out, while it climbs
	await ask("bert", "put(w._capital_ship, 'rotation', Vector3(0.3, 0.5, 0))")
	await wait(1.0)
	world._enter_pilot_mode(ship)
	await wait(0.5)
	ship.trigger_liftoff()
	ship.global_basis = (big.global_basis * Basis(Vector3.UP, PI)).orthonormalized()
	ship.steering.look_ahead()
	press("move_forward")
	ok(await until(func() -> bool: return world._carrier == null, 15.0), "I fly out behind it")
	press("move_forward", false)
	ok(not world._guest_bays.has(ship) and not big.get_meta("solid"), "and am on my own again")
	# Bert's ship disappears while I walk in it
	ship.global_position = big.to_global(bay["pad_local"] + Vector3(2, 2.5, 4))
	await wait(0.3)
	world._exit_seat_to_foot()
	ok(await until(func() -> bool: return world._riding, 2.0), "Back in, on foot")
	await ask("bert", "put(w._capital_ship, 'visible', false)")
	ok(await until(func() -> bool: return world._player_mode == "pilot" and world._controlled_ship == ship, 4.0) and not ship.is_landed, "When it is gone I sit in my own ship")
	await ask("bert", "press('move_forward', false)")
	await ask("bert", "put(w._capital_ship, 'visible', true)")
	await ask("bert", "come_home()")
	await come_home()
	ok(world._current_system_planet == "kessara" and not world._in_orbit_view, "Home again")


func come_home() -> void:
	world._controlled_ship.velocity = Vector3.ZERO
	world._exit_seat_to_foot()
	world._spawn_active_ship("cr90_corvette")
	world._spawn_active_ship("xwing")
	world._move_sector_to("kessara")
	hero.respawn_at_start(world._city_spot("hero_spawn"))
	await wait(1.0)


func on_my_ship(who: String) -> Variant:
	var g: Node3D = ghost(who, "pad")
	return world._capital_ship.to_local(g.global_position) if g != null else null


func friend_on_my_ship(who: String) -> Vector3:
	return world._capital_ship.to_local(friend(who).global_position)


# Back over the planet, down through the air, onto the ground and out of the ship
func come_down() -> void:
	var ship: Node3D = world._pad_ship
	ship.velocity = Vector3.ZERO
	ship.global_position = world._unified_space.from_sector(above_home)
	await wait(1.0)
	ship.global_position = Vector3(30, 60, 40)
	await wait(1.0)
	ship.velocity = Vector3.ZERO
	ship.is_landed = true
	world._exit_seat_to_foot()
	safe(Vector3(0, 0, 8))


func play_lean() -> void:
	await ask("cleo", "put(h, 'weapon_mode', 1)")
	await ask("cleo", "put(h, 'is_blocking', true)")
	await ask("cleo", "press('lean_right')")
	await wait(1.5)
	var c: Node3D = friend("cleo")
	ok(c._animator._lean_mod.amount > 0.8, "I see Cleo lean to the right (%.2f)" % c._animator._lean_mod.amount)
	await picture("lean", c, Vector3(0, 1.5, -3), Vector3.UP)
	await ask("cleo", "press('lean_right', false)")
	await ask("cleo", "press('lean_left')")
	await wait(1.5)
	ok(c._animator._lean_mod.amount < -0.8, "and to the left (%.2f)" % c._animator._lean_mod.amount)
	await ask("cleo", "press('lean_left', false)")
	await ask("cleo", "put(h, 'is_blocking', false)")


# Riding along in a friend's speeder and ship, and the gunner on the hull
func play_seats() -> void:
	await ask("bert", "w._deploy_speeder_by_id('landspeeder_x34', w.SPEEDER_BAY_POS)")
	await ask("bert", "w._enter_speeder_mode()")
	ok(await until(func() -> bool: return ghost("bert", "speeder") != null and ghost("bert", "speeder").vehicle_spec.has("passenger_seats"), 5.0), "I see Bert in a speeder with a second seat")
	var car: Node3D = ghost("bert", "speeder")
	if car == null:
		return
	await wait(1.0)
	var beside: Vector3 = car.to_global(Vector3(2.0, 0.3, 0.5))
	hero.global_position = beside
	ok(await until(func() -> bool: return world._ship_station_near == "sit", 2.0), "Beside it I may ride along (%s)" % world._ship_station_near)
	use()
	ok(await until(func() -> bool: return hero.is_sitting, 1.0), "I sit down")
	await wait(0.5)
	ok(car.to_local(hero.global_position).distance_to(Vector3(0.42, -0.1, 0.48)) < 0.3, "in the right seat %s" % car.to_local(hero.global_position))
	ok(await ask("cleo", "w._crew._is_taken(w._coop.fleets[%d]['speeder']['ghost'], 0)" % others["bert"]) == true, "Cleo knows that it is taken")
	ok(await ask("bert", "w._remote_heroes[%d]._animator.get_sitting()" % root.multiplayer.get_unique_id()) == &"rider", "Bert sees me sit")
	use()
	ok(await until(func() -> bool: return not hero.is_sitting, 1.0) and hero.global_position.distance_to(beside) < 0.6, "I get off where I stood (%.2f m)" % hero.global_position.distance_to(beside))
	await wait(0.8)  # the key rests a moment after each use
	await until(func() -> bool: return world._ship_station_near == "sit", 2.0)
	use()
	await wait(0.5)
	var from: Vector3 = car.global_position
	await ask("bert", "press('move_forward')")
	await until(func() -> bool: return car.global_position.distance_to(from) > 6.0, 4.0)
	ok(car.global_position.distance_to(from) > 3.0 and car.to_local(hero.global_position).distance_to(Vector3(0.42, -0.1, 0.48)) < 0.3, "He drives %.0f m and I ride along" % car.global_position.distance_to(from))
	await picture("ride_along", car, Vector3(2.6, 2.4, -2.8), Vector3(0, 0.9, 0.3))
	await ask("bert", "press('move_forward', false)")
	await wait(1.5)
	use()
	await wait(0.3)
	var off: Vector3 = car.to_local(hero.global_position)
	ok(not hero.is_sitting and absf(off.x) > 1.0 and absf(off.x) < 4.0 and absf(off.z) < 2.0, "and get off beside it %s" % off)
	await ask("bert", "w._exit_speeder_mode()")
	# In Bert's ship while it flies
	await ask("bert", "w._spawn_active_ship('yt1300')")
	await ask("bert", "w._enter_pilot_mode(w._pad_ship)")
	await ask("bert", "put(w._pad_ship, 'global_position', Vector3(0, 300, 200))")
	await ask("bert", "put(w._pad_ship, 'is_landed', false)")
	ok(await until(func() -> bool: return ghost("bert", "pad") != null and not ghost("bert", "pad").is_landed, 8.0), "Bert flies a ship with seats")
	var ship: Node3D = ghost("bert", "pad")
	if ship == null:
		return
	await wait(1.0)
	var seat: Vector3 = ship.ship_spec["passenger_seats"][0]["pos"]
	var stood := Vector3(0.5, 0.5, -3.0)
	hero.global_position = ship.to_global(stood)
	ok(await until(func() -> bool: return world._ship_station_near == "sit" and world._crew._near[0] == ship, 2.0), "On board a free seat is offered (%s)" % world._ship_station_near)
	stood = ship.to_local(hero.global_position)
	use()
	await until(func() -> bool: return hero.is_sitting, 1.0)
	from = ship.global_position
	await ask("bert", "press('move_forward')")
	await wait(2.0)
	ok(ship.global_position.distance_to(from) > 10.0 and ship.to_local(hero.global_position).distance_to(seat) < 1.0, "I sit next to Bert for %.0f m" % ship.global_position.distance_to(from))
	await picture("copilot", ship, Vector3(-0.3, 1.9, -5.2), Vector3(-0.3, 0.9, -3.6))
	use()
	await wait(0.4)
	ok(not hero.is_sitting and world._riding and ship.to_local(hero.global_position).distance_to(stood) < 0.6, "and stand up where I stood (%.2f m), still on board" % ship.to_local(hero.global_position).distance_to(stood))
	await ask("bert", "press('move_forward', false)")
	# At the guns
	await ask("bert", "w._enter_turret_mode(0)")
	await ask("bert", "put(w._pad_ship.turrets[0], 'aim_yaw', 1.2)")
	await wait(1.5)
	var gun: Node3D = ship.turrets[0]
	ok(absf(gun.aim_yaw - 1.2) < 0.15 and friend("bert").visible and friend("bert").global_position.distance_to(gun.global_position) < 1.2, "Bert sits at the guns and turns with them (%.2f, %.1f m)" % [gun.aim_yaw, friend("bert").global_position.distance_to(gun.global_position)])
	await picture("gunner", gun, Vector3(2.6, 2.2, -2.6), Vector3(0, 0.6, 0))
	safe(Vector3(0, 0, 8))
	await ask("bert", "w._exit_seat_to_foot()")
	await ask("bert", "w._spawn_active_ship('xwing')")
	await ask("bert", "h.respawn_at_start(w._city_spot('hero_spawn'))")
	await ask("bert", "w._deploy_speeder_by_id('speeder_74z', w.SPEEDER_BAY_POS)")


# The interact key
func use() -> void:
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	world._unhandled_input(e)


func play_fire() -> void:
	await ask("cleo", "put(h.health, 'invulnerable', false)")
	await ask("cleo", "h.fire.ignite(4.0, h.animator)")
	var c: Node3D = friend("cleo")
	ok(await until(func() -> bool: return c.fire.is_burning(), 3.0), "I see Cleo burn")
	await wait(1.5)
	ok(c.fire.is_burning(), "and still a while later")
	ok(not hero.fire.is_burning(), "without burning myself")
	await picture("fire", c, Vector3(0.5, 1.5, -3), Vector3.UP)
	ok(await until(func() -> bool: return not c.fire.is_burning(), 8.0), "until the fire goes out")


func voice() -> Node:
	return world._comms_voice


# A second of microphone: a tone this loud
func speak(loud: float) -> void:
	for c in 20:
		var frames := PackedVector2Array()
		for i in 2400:
			frames.append(Vector2.ONE * loud * sin(TAU * 440.0 * (c * 2400 + i) / 48000.0))
		voice().hear(frames, 48000)
		await create_timer(0.05).timeout


func heard(who: String) -> bool:
	return Time.get_ticks_msec() - voice()._heard_at.get(others[who], -1000) < 250


func setting(what: String, value: Variant) -> void:
	root.get_node("GameSettings").set(what, value)


func play_voice() -> void:
	var bert: Node3D = friend("bert")
	await ask("bert", "setting('push_to_talk', true)")
	ask("bert", "speak(0.5)")
	await wait(0.7)
	ok(not heard("bert") and not await ask("bert", "voice()._symbol.visible"), "Without the key nothing is sent")
	await wait(1.0)
	await ask("bert", "press('voice_ptt')")
	await ask("bert", "put(voice(), '_ptt_active', true)")
	ask("bert", "speak(0.5)")
	await wait(0.7)
	ok(heard("bert") and bert._talk_symbol.visible, "With the key I hear Bert, the microphone is over Bert's head")
	ok(await ask("bert", "voice()._symbol.visible"), "and Bert sees the own microphone symbol")
	ok(not friend("cleo")._talk_symbol.visible, "but none over Cleo")
	await picture("voice", bert, Vector3(1.5, 1.7, -3.5), Vector3(0, 1.5, 0))
	await wait(1.0)
	await ask("bert", "press('voice_ptt', false)")
	ok(not bert._talk_symbol.visible, "Gone when Bert stops")
	await ask("bert", "setting('push_to_talk', false)")
	ask("bert", "speak(0.002)")
	await wait(0.7)
	ok(not heard("bert"), "Speak activation: a quiet room is not sent")
	await wait(0.7)
	ask("bert", "speak(0.2)")
	await wait(0.7)
	ok(heard("bert"), "a voice is")
	await wait(1.5)
	ok(not heard("bert"), "and it stops after the last word")
	await ask("bert", "setting('mic_threshold', 0.0)")
	ask("bert", "speak(0.0)")
	await wait(0.7)
	ok(heard("bert"), "At 0 it is always sent")
	await wait(0.7)
	await ask("bert", "setting('push_to_talk', true)")
	# The sound itself survives the packing
	var frames := PackedVector2Array()
	for i in 2205:
		frames.append(Vector2.ONE * 0.5 * sin(TAU * 440.0 * i / 44100.0))
	var out: PackedVector2Array = voice().unpack(voice().pack(frames, 44100))
	var worst := 0.0
	for i in range(4, out.size() - 4):
		worst = maxf(worst, absf(out[i].x - 0.5 * sin(TAU * 440.0 * i / 16000.0)))
	ok(out.size() == 800 and worst < 0.02, "50 ms stay 50 ms and sound the same (%d, off by %.3f)" % [out.size(), worst])


func play_animals() -> void:
	var zoo: Node3D = world.find_child("Creatures", true, false)
	await ask("cleo", "stand(Vector3(700, 0, -600))")
	stand(Vector3(-190, 0, -112))
	await until(func() -> bool: return zoo.groups[0].awake, 5.0)
	stand(zoo.groups[0].centre() + Vector3(0, 0, 40))  # the herd wanders
	await ask("bert", "stand(zoo().groups[0].centre() + Vector3(0, 0, 60))")
	await wait(4.0)
	var theirs: int = await ask("bert", "zoo().groups[0].owner_id")
	ok((zoo.groups[0].owner_id == 0) != (theirs == 0), "The banthas live in one of our games, the other one follows")
	var apart: float = await _same_animals(zoo, 0)
	ok(apart < 1.5, "Bert sees them where I see them (%.2f m apart)" % apart)
	ok(is_equal_approx(zoo.groups[0].members[1].size, await ask("bert", "zoo().groups[0].members[1].size")), "and equally big")
	await ask("bert", "zoo().groups[0].members[0].health.take_damage(100.0)")
	await wait(0.6)
	var beast: Node3D = zoo.groups[0].members[0]
	ok(absf(beast.health.hp - await ask("bert", "zoo().groups[0].members[0].health.hp")) < 1.0 and beast.health.hp < beast.health.max_hp - 90.0, "A hit by Bert counts for me too")
	ok(await ask("bert", "zoo().groups[0].owner_id") == 0 and zoo.groups[0].owner_id == others["bert"], "They react in Bert's game now")
	var before: Vector3 = zoo.groups[0].centre()
	await wait(3.0)
	ok(before.distance_to(zoo.groups[0].centre()) > 4.0, "I see the herd run away from Bert (%.0f m)" % before.distance_to(zoo.groups[0].centre()))
	apart = await _same_animals(zoo, 0)
	ok(apart < 3.0, "together with Bert (%.2f m apart)" % apart)
	await ask("bert", "zoo().groups[0].members[1].health.take_damage(9999.0)")
	await wait(0.6)
	ok(zoo.groups[0].members[1].is_dead, "A dead one is dead for everyone")
	await ask("bert", "stand(Vector3(600, 0, 500))")
	await wait(2.5)
	stand(zoo.groups[0].centre() + Vector3(20, 0, 0))
	ok(await until(func() -> bool: return zoo.groups[0].owner_id == 0, 4.0), "When Bert leaves, they go on in my game")
	# Burrows and a second colony
	stand(Vector3(-125, 0, 125))
	await ask("bert", "stand(Vector3(-150, 0, 95))")
	await wait(4.0)
	var holes: Variant = await ask("bert", "zoo().groups[3]._burrows")
	ok(holes is Array and holes.size() == 4 and _apart(holes[2], zoo.groups[3]._burrows[2]) < 0.1, "The scurriers have the same burrows")
	apart = await _same_animals(zoo, 3)
	ok(apart < 2.0, "and are at the same places (%.2f m apart)" % apart)


# Bert's own bantha, beside him and with him on it
func play_mount() -> void:
	stand(Vector3(235, 0, -120))
	await ask("bert", "stand(Vector3(235, 0, -135))")
	await ask("bert", "h.stats.tamed_animals.append('bantha')")
	await wait(1.0)
	await ask("bert", "w._keeper.whistle()")
	ok(await until(func() -> bool: return _pet_of("bert") != null, 5.0), "I see Bert's tamed bantha")
	await wait(5.0)
	var pet: RefCounted = _pet_of("bert")
	var theirs: Vector3 = await ask("bert", "w._keeper._pets['bantha'].members[0].global_position")
	ok(_apart(theirs, pet.members[0].global_position) < 1.5, "where it stands for Bert (%.1f m apart)" % _apart(theirs, pet.members[0].global_position))
	pet.members[0].health.take_damage(9999.0)
	ok(not pet.members[0].is_dead and pet.owner_id == others["bert"], "I can neither hurt it nor take it over")
	ok(world._keeper._offer_for(pet, pet.members[0]) == [] or pet.guest_of != 0, "nor ride it")
	await ask("bert", "w._keeper.mount('bantha')")
	ok(await until(func() -> bool: return rec("bert", "mount").get("ghost") != null, 4.0), "Bert mounts: I see him on it")
	ok(_pet_of("bert") == null, "and no second one without a rider")
	await ask("bert", "press('move_forward')")
	await ask("bert", "press('sprint')")
	await wait(2.5)
	var ghost: Node3D = rec("bert", "mount")["ghost"]
	ok(ghost.visible and String(ghost._anim.assigned_animation) == "run", "it gallops (%s)" % ghost._anim.assigned_animation)
	theirs = await ask("bert", "w._active_speeder.global_position")
	ok(_apart(theirs, ghost.global_position) < 4.0, "at the same place (%.1f m apart)" % _apart(theirs, ghost.global_position))
	var rider: Node3D = world._remote_heroes[others["bert"]]
	ok(rider.global_position.distance_to(ghost.global_position + Vector3.UP * 1.9) < 1.6, "with Bert on its back (%.1f m)" % rider.global_position.distance_to(ghost.global_position + Vector3.UP * 1.9))
	await ask("bert", "press('jump')")
	ok(await until(func() -> bool: return String(ghost._anim.assigned_animation) == "jump", 1.5), "I see it jump")
	for key: String in ["move_forward", "sprint", "jump"]:
		await ask("bert", "press('%s', false)" % key)
	await wait(1.5)
	await picture("mount", ghost, Vector3(4.5, 2.2, -5.0), Vector3(0, 1.4, 0))
	ok(rec("bert", "speeder").has("info"), "Bert's speeder is still known")
	await ask("bert", "w._exit_speeder_mode()")
	ok(await until(func() -> bool: return _pet_of("bert") != null and not rec("bert", "mount").has("info"), 4.0), "Bert climbs off: it stands beside him again")


func _pet_of(who: String) -> RefCounted:
	for g in zoo().groups:
		if g.key.begins_with("mount:") and g.guest_of == others[who]:
			return g
	return null


# The animals of Virelia, and what only they do: calls, diving, riding a Lanternhart
func play_virelia() -> void:
	for who: String in ["bert", "cleo"]:
		await ask(who, "to_virelia()")
	to_virelia()
	await wait(1.0)
	await ask("cleo", "stand(Vector3(-600, 0, -600))")
	for species: String in ["lanternhart", "mistwing", "hushcat", "brookling"]:
		var i: int = zoo().groups.find(zoo().groups.filter(func(x: RefCounted) -> bool: return x.habitat["species"] == species)[0])
		var g: RefCounted = zoo().groups[i]
		stand(g.home + Vector3(45, 0, 0))
		await ask("bert", "stand(zoo().groups[%d].home + Vector3(48, 0, 4))" % i)
		await wait(4.0)
		var theirs: bool = await ask("bert", "zoo().groups[%d].owner_id" % i) == 0
		ok(g.awake and (g.owner_id == 0) != theirs, "The %ss live in one of our games" % species)
		var apart: float = await _same_animals(zoo(), i)
		ok(apart < 2.5, "and are where Bert sees them (%.2f m apart)" % apart)
		# Whoever follows hears what the owner's animal says, at the same pitch
		var say := "zoo().groups[%d].members[0].say('call', 1.0, 0.0, 1.31)" % i
		var heard := "zoo().groups[%d].members[0]._voice.pitch_scale" % i
		if theirs:
			g.members[0]._voice.stop()
			await ask("bert", "zoo().groups[%d].members[0]._voice.stop()" % i)
			await ask("bert", say)
			await wait(0.3)
			ok(is_equal_approx(g.members[0]._voice.pitch_scale, 1.31), "I hear the call that Bert hears")
		else:
			await ask("bert", "zoo().groups[%d].members[0]._voice.stop()" % i)
			g.members[0]._voice.stop()
			g.members[0].say("call", 1.0, 0.0, 1.31)
			await wait(0.3)
			ok(is_equal_approx(await ask("bert", heard), 1.31), "Bert hears the call that I hear")
		if species == "brookling":
			var under := [0, 0]
			await until(func() -> bool:
				for c: Node3D in g.members:
					under[0] += int(c.hidden)
				return under[0] > 0, 60.0)
			ok(under[0] > 0, "They go under water for me as well")
			apart = await _same_animals(zoo(), i)
			ok(apart < 2.5, "and come up at the same place (%.2f m apart)" % apart)
	# Bert's Lanternhart
	stand(Vector3(-60, 0, 400))
	await ask("bert", "stand(Vector3(-60, 0, 410))")
	await ask("bert", "h.stats.tamed_animals.append('lanternhart')")
	await wait(1.0)
	await ask("bert", "w._keeper.whistle()")
	ok(await until(func() -> bool: return _pet_of("bert") != null, 6.0), "I see Bert's tamed Lanternhart")
	await wait(4.0)
	await ask("bert", "w._keeper.mount('lanternhart')")
	ok(await until(func() -> bool: return rec("bert", "mount").get("ghost") != null, 4.0), "and Bert on it")
	await ask("bert", "press('move_forward')")
	await wait(1.5)
	await ask("bert", "press('jump')")
	var top := [-INF]
	await until(func() -> bool:
		top[0] = maxf(top[0], rec("bert", "mount")["ghost"].global_position.y - zoo().ground_y(rec("bert", "mount")["ghost"].global_position))
		return false, 1.6)
	ok(top[0] > 1.5, "I see it jump (%.1f m)" % top[0])
	for key: String in ["move_forward", "jump"]:
		await ask("bert", "press('%s', false)" % key)


func to_virelia() -> void:
	hero.health.invulnerable = true
	world._current_system_planet = "virelia"
	world._switch_active_planet_surface("virelia")
	load("res://scripts/creatures/flock_mind.gd").calm_weather = true  # the Hush comes by the clock
	planet = "virelia"


# The people of the towns and camps go about the same day in every game
func life(id: String) -> Node:
	return get_nodes_in_group("daily_life").filter(func(l: Node) -> bool: return l.place == id)[0]


# The same second of the same day everywhere, without the players teaching each other the time
func life_time(now: float) -> void:
	var clock: GDScript = load("res://scripts/npcs/daily_life.gd")
	clock._taught_at = 1e9
	clock.clock_shift = now - Time.get_unix_time_from_system()


func clock_now() -> float:
	return load("res://scripts/npcs/daily_life.gd").now()


# The clock goes wrong here and waits for the one who teaches it
func clock_wrong(by: float) -> void:
	var clock: GDScript = load("res://scripts/npcs/daily_life.gd")
	clock.clock_shift += by
	clock._taught_at = -100.0


func people_at(id: String) -> Array:
	return life(id).people.map(func(p: Dictionary) -> Vector3: return p["npc"].position)


func left_lying() -> int:
	return life("longsled")._hunt._animals().members.filter(func(c: Node) -> bool: return c.is_dead and c.visible).size()


func acts_at(id: String) -> Array:
	return life(id).people.map(func(p: Dictionary) -> String: return p["act"])


func _everyone_lives(now: float) -> void:
	for who: String in others:
		await ask(who, "life_time(%f + %f)" % [now, 0.05])
	life_time(now)


func play_life() -> void:
	await everyone_away()
	var clock: GDScript = load("res://scripts/npcs/daily_life.gd")
	await ask("bert", "clock_wrong(300.0)")
	clock._taught_at = -100.0
	await wait(12.0)
	var theirs: Variant = await ask("bert", "clock_now()")
	ok(absf(theirs - clock.now()) < 1.0, "Bert's people go by the same clock as mine (%.2f s apart)" % absf(theirs - clock.now()))
	stand(Vector3(-6, 0, 12))
	await ask("bert", "stand(Vector3(-12, 0, 16))")
	await ask("cleo", "stand(Vector3(-16, 0, 10))")
	await _everyone_lives(5 * 1200.0 + 300.0)
	await wait(3.0)
	var at: Array = await ask("bert", "people_at('mos_vespera')")
	var mine: Array = people_at("mos_vespera")
	var worst := 0.0
	for i in mine.size():
		worst = maxf(worst, mine[i].distance_to(at[i]))
	ok(worst < 1.6, "Everybody in town is where Bert sees them (%.2f m apart)" % worst)
	var same: int = range(mine.size()).filter(func(i: int) -> bool: return at[i].distance_to(mine[i]) < 1.0).size()
	ok(same >= mine.size() - 2 and str(await ask("bert", "acts_at('mos_vespera')")) == str(acts_at("mos_vespera")), "and does the same")
	# Bert talks to somebody who stands or walks
	var who := 0
	for i in mine.size():
		if acts_at("mos_vespera")[i] in ["walk", "carry_walkbox", "idle", "work", "sweep"] and life("mos_vespera").people[i]["npc"].can_talk:
			who = i
	var npc: Node3D = life("mos_vespera").people[who]["npc"]
	await ask("bert", "life('mos_vespera').people[%d]['npc'].start_interaction(h.global_position)" % who)
	ok(await until(func() -> bool: return life("mos_vespera").people[who]["act"] in ["talk", "sit_talk"], 2.0), "Bert talks to %s: I see it" % npc.display_name)
	ok(await until(func() -> bool: return life("mos_vespera").people[who]["act"] != "talk", 20.0), "and that they go on afterwards")
	var before: Vector3 = npc.position
	await ask("bert", "life('mos_vespera').people[%d]['npc'].apply_combat_knockback(Vector3(9, 3, 0))" % who)
	ok(await until(func() -> bool: return npc.position.distance_to(before) > 1.0, 1.5), "Bert pushes %s: they fly in my game too (%.1f m)" % [npc.display_name, npc.position.distance_to(before)])
	# A hunt that Bert and I watch
	var camp: Node = life("longsled")
	await _everyone_lives(5 * 1200.0)
	camp._new_day()  # until now it may hold the hunt of the real day
	var h: Dictionary = camp._hunt._hunt
	await _everyone_lives(5 * 1200.0 + h["shot"] - 45.0)
	var home: Vector3 = camp._home.to_global(camp._hunt._at)
	stand(home + Vector3(30, 0, 20))
	await ask("bert", "stand(Vector3(%f, 0, %f))" % [home.x + 24, home.z + 34])
	await wait(2.0)
	var herd: RefCounted = camp._hunt._animals()
	var alive: int = herd.living().size()
	await wait(47.0)
	ok(herd.living().size() == alive - 1 and await ask("bert", "life('longsled')._hunt._animals().living().size()") == alive - 1, "The hunters shoot one scurrier in both games")
	await wait(h["lifted"] - h["shot"] + 2.0)
	ok(camp._hunt.caught and await ask("bert", "life('longsled')._hunt.caught"), "both see that they got it")
	ok(str(await ask("bert", "acts_at('longsled')")) == str(acts_at("longsled")) and "carry_walkscurrier" in acts_at("longsled"), "and carry it home")
	ok(await ask("bert", "left_lying()") == 0 and left_lying() == 0, "nothing stays on the ground")
	for w: String in others:
		await ask(w, "clock_wrong(0.0)")
	clock._taught_at = -100.0


func zoo() -> Node3D:
	if planet != "kessara":
		return load("res://scripts/creatures/creature_world.gd").of[planet]
	return world.find_child("Creatures", true, false)


func stand(at: Vector3) -> void:
	hero.global_position = Vector3(at.x, zoo().ground_y(at) + 0.1, at.z)
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()


# How far the worst animal of a group is from where Bert sees it
func _same_animals(zoo: Node3D, group: int) -> float:
	var theirs: Variant = await ask("bert", "zoo().pack_group(zoo().groups[%d])" % group)
	var worst := 0.0
	for i in zoo.groups[group].members.size():
		worst = maxf(worst, _apart(Vector3(theirs[i * 7], theirs[i * 7 + 1], theirs[i * 7 + 2]), zoo.groups[group].members[i].global_position))
	return worst


func play_missions() -> void:
	var mgr: RefCounted = world._mission_mgr
	var rig := "q_grapple_rig"
	set_missions(["q_first_blaster"])
	await ask("bert", "set_missions([])")
	await ask("cleo", "set_missions(['q_first_blaster', 'q_grapple_rig'])")  # has done it before
	mgr.accept_mission(hero.stats, rig)
	await wait(0.5)
	ok(await ask("bert", "h.stats.active_missions.size()") == 0, "My mission stays my own")
	ok(mgr.team.why_not({"mission_id": rig, "track": "A"}).begins_with("Bert has not") and not mgr.team.choose({"mission_id": rig, "track": "A"}), "It cannot be the team mission before Bert has unlocked it")

	await ask("bert", "set_missions(['q_first_blaster'])")
	await wait(0.5)
	ok(mgr.team.choose({"mission_id": rig, "track": "A"}), "Afterwards it can")
	await wait(0.5)
	ok((await ask("bert", "steps_of('%s')" % rig)).size() == steps_of(rig).size(), "Bert has it now")
	ok(await ask("cleo", "h.stats.active_missions[0].get('coop_helper')") == true, "Cleo has done it before and helps")
	ok(mgr.team.waiting_for() == PackedStringArray(["you", "Bert"]), "Bert and I have to do it, Cleo does not %s" % str(mgr.team.waiting_for()))

	# Steps: craft a blaster, 2 masts, 3 scavengers, ...
	mgr.record_event(hero.stats, "craft", {"template_id": "dl44_pistol"})
	await wait(0.5)
	ok(steps_of(rig)[0] == 1 and (await ask("bert", "steps_of('%s')" % rig))[0] == 0, "My blaster does not count for Bert")
	at_site("masts")
	at_site("masts")
	await ask("cleo", "at_site('scavengers')")
	await wait(0.5)
	ok((await ask("bert", "steps_of('%s')" % rig)).slice(0, 3) == [0, 2, 1], "What others do at the site does, also Cleo's part %s" % str(await ask("bert", "steps_of('%s')" % rig)))
	await ask("bert", "w._mission_mgr.record_event(h.stats, 'craft', {'template_id': 'dl44_pistol'})")
	await ask("bert", "at_site('scavengers')")
	await wait(0.5)
	ok(steps_of(rig) == [1, 2, 2], "Two players take out one scavenger each: that makes two %s" % str(steps_of(rig)))
	ok((await ask("cleo", "steps_of('%s')" % rig)) == [1, 2, 2], "Cleo's mission follows")
	await picture_of_table("table_team", rig)

	# Another team mission, a repeatable one: the old one goes on alone
	ok(await ask("bert", "w._mission_mgr.team.choose(w._mission_mgr.get_dynamic_ops(h.stats, 3)[0])"), "Bert sets a new team mission")
	await wait(0.5)
	var job: String = mgr.team.id()
	ok(job.begins_with("dyn_") and steps_of(rig) == [1, 2, 2] and not steps_of(job).is_empty(), "I have it, and keep the old one with all progress")
	ok(await ask("cleo", "steps_of('%s').is_empty() and not steps_of('%s').is_empty()" % [rig, job]), "Cleo has it, and does not help in the old one any more")
	at_site("scavengers")
	await wait(0.5)
	ok(steps_of(rig)[2] == 3 and (await ask("bert", "steps_of('%s')" % rig))[2] == 2, "The old one now counts for each alone")

	# Finished when all have done it, everyone collects their own reward
	var credits: int = hero.stats.credits
	for who: String in ["bert", "cleo"]:
		await ask(who, "finish('%s')" % job)
		await wait(0.5)
		ok(mgr.team.id() == job, "Not finished yet, %s has to do it" % str(mgr.team.waiting_for()))
	finish(job)
	await wait(0.5)
	ok(mgr.team.id() == "" and await ask("bert", "w._mission_mgr.team.id()") == "", "Finished when all three have done it")
	ok(mgr.claim_mission_reward(hero.stats, job, hero).get("ok", false) and hero.stats.credits > credits, "I collect my reward")
	await wait(0.5)
	ok(await ask("bert", "steps_of('%s').size()" % job) > 0, "Bert's is still waiting for them")


func picture_of_table(file: String, mid: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if world._intro_cutscene.is_playing():
		world._intro_cutscene.skip()
	var t: Control = world._mission_table_ui
	t.open_table(hero, world._mission_mgr, 3)
	world._open_m5_modal(t)
	for i in t._displayed_items.size():
		if t._displayed_items[i]["mission_id"] == mid:
			t.select_index(i)
	await wait(0.3)
	await picture(file, hero, Vector3(0, 2, 4), Vector3(0, 1, 0))
	world._close_m5_modals()


func set_missions(done: Array, keep_active: bool = false) -> void:
	if not keep_active:
		hero.stats.active_missions.clear()
	hero.stats.completed_missions = PackedStringArray(done)
	_missions_changed()


func _missions_changed() -> void:
	root.get_node("GameEvents").missions_updated.emit(hero.stats.active_missions, hero.stats.completed_missions)


func steps_of(mid: String) -> Array:
	for m: Dictionary in hero.stats.active_missions:
		if m["mission_id"] == mid:
			return m["steps"].map(func(s: Dictionary) -> int: return s["progress"])
	return []


# One thing done at the site of the first mission
func at_site(objective: String) -> void:
	world._mission_mgr.record_event(hero.stats, "objective", {"objective": objective, "mission_id": "q_grapple_rig"})


# Everything a player has to do themselves in it, as if they had
func finish(mid: String) -> void:
	for m: Dictionary in hero.stats.active_missions:
		if m["mission_id"] == mid:
			for s: Dictionary in m["steps"]:
				s["progress"] = s["target"]
			m["ready_to_claim"] = true
	_missions_changed()


# ---------------------------------------------------------------- fighting side by side

func foes(prefix: String) -> Array:
	return world.fight.recs.values().filter(func(r: Dictionary) -> bool: return r["id"].begins_with(prefix) and not r["dead"] and is_instance_valid(r["node"]))


func foe(id: String) -> Node3D:
	var n: Variant = world.fight.recs.get(id, {}).get("node")
	return n if is_instance_valid(n) else null


# {id: [position, health]} of everything that stands here
func foe_list(prefix: String) -> Dictionary:
	var out := {}
	for r: Dictionary in foes(prefix):
		out[r["id"]] = [r["node"].global_position, r["node"].health.hp]
	return out


func mirrors(prefix: String) -> int:
	return foes(prefix).filter(func(r: Dictionary) -> bool: return r["mirror"]).size()


func hit(id: String, amount: float) -> void:
	foe(id).health.take_damage(amount, false, foe(id).global_position + Vector3.UP, "blaster")


func hit_all(prefix: String, amount: float) -> void:
	for r: Dictionary in foes(prefix):
		hit(r["id"], amount)


# Hold still and don't die while others are tested
func safe(at: Vector3) -> void:
	hero.health.invulnerable = true
	hero.is_downed = false
	at.y = maxf(at.y, zoo().height(at.x, at.z))
	stand(at)


func shoot_at(at: Vector3) -> void:
	hero.look_at(Vector3(at.x, hero.global_position.y, at.z))
	hero.weapon_mode = 1
	hero._blaster_cooldown = 0.0
	hero.fire_blaster()


func sees_machine_gun() -> bool:
	return world._remote_heroes.values().any(func(h: Node) -> bool: return h._machine_gun != null)


# The worst distance between where I and a friend see the same enemies, INF when we don't see the same ones
func _same_foes(who: String, prefix: String) -> float:
	var theirs: Dictionary = await ask(who, "foe_list('%s')" % prefix)
	var mine: Dictionary = foe_list(prefix)
	var a: Array = theirs.keys()
	var b: Array = mine.keys()
	a.sort()
	b.sort()
	if a != b or a.is_empty():
		print("       ", who, " ", a, " me ", b)
		return INF
	var worst := 0.0
	for id: String in mine:
		worst = maxf(worst, _apart(theirs[id][0], mine[id][0]))
	return worst


func away() -> void:
	set_missions([])
	safe(Vector3(0, 0, 8))


func everyone_away() -> void:
	away()
	for who: String in others:
		await ask(who, "away()")
	await wait(1.0)


# I have the barge mission and Bert too, Cleo has not: all three ride side by side
func play_barge() -> void:
	await everyone_away()
	var ids := ["bert", "cleo"]
	for who: String in ["anna"] + ids:
		var go := "to_ignis(%s)" % ("false" if who == "cleo" else "true")
		if who == "anna":
			to_ignis(true)
		else:
			await ask(who, go)
	ok(await until(func() -> bool: return barge_run() != null, 20.0), "The barge waits at the pier")
	await wait(3.0)
	var dir: Node = world._mission_dir
	dir._board_barge(barge_run())
	await wait(6.0)
	ok(barge_run().sailed > 15.0, "It sails with me (%.1f m)" % barge_run().sailed)
	var b: float = await ask("bert", "barge_at()")
	ok(absf(b - barge_run().sailed) < 4.0, "Bert, who has the mission too, came along (%.1f m)" % b)
	ok(await ask("bert", "w._mission_dir._friend_barges.size()") == 0, "and sees one barge, not two")
	var c: float = await ask("cleo", "barge_at()")
	ok(absf(c - barge_run().sailed) < 4.0, "Cleo rides on it without the mission (%.1f m)" % c)
	for who: String in ids:
		var d: Vector3 = barge_run().barge.to_local(friend(who).global_position)
		ok(absf(d.x) < 4.5 and absf(d.z) < 9.0 and d.y > -0.6 and d.y < 5.0, "I see %s on deck %s" % [who.capitalize(), d])
	await picture("barge", barge_run().barge, Vector3(9, 6, 12), Vector3(0, 1, 0))
	var m: Dictionary = hero.stats.active_missions[0]
	ok(await until(func() -> bool: return int(m["steps"][2]["progress"]) == 1, 60.0), "We arrive")
	await wait(1.5)
	ok(int((await ask("bert", "steps_of('q_ignis_barge')"))[2]) == 1, "Bert's ride counts too")
	for who: String in ids:
		ok(friend(who).global_position.distance_to(hero.global_position) < 6.0, "%s stands on the Imperial pier with me (%.1f m)" % [who.capitalize(), friend(who).global_position.distance_to(hero.global_position)])
		await ask(who, "back_to_kessara()")
	back_to_kessara()
	await wait(1.0)


func back_to_kessara() -> void:
	hero.stats.active_missions.clear()
	world._current_system_planet = "kessara"
	world._switch_active_planet_surface("kessara")
	safe(Vector3(0, 0, 7.5))


func to_ignis(with_mission: bool) -> void:
	hero.health.invulnerable = true
	set_missions(["q_first_ship"])
	world._current_system_planet = "ignis"
	world._switch_active_planet_surface("ignis")
	var at: Vector2 = load("res://scripts/worlds/ignis_places.gd").MISSION_SPOTS["harbor_pier"][0]
	hero.global_position = Vector3(at.x + randf_range(-2, 2), world._mission_dir._ground(at.x, at.y) + 0.5, at.y + 2.0)
	hero.velocity = Vector3.ZERO
	if with_mission:
		world._mission_mgr.accept_mission(hero.stats, "q_ignis_barge")
		world._mission_mgr.record_event(hero.stats, "planet_visit", {"planet": "ignis"}, hero)
		world._mission_mgr.record_event(hero.stats, "npc_talk", {"npc": "Harbor Factor"}, hero)


func barge_run() -> RefCounted:
	return world._mission_dir._ride_run()


func barge_at() -> float:
	if barge_run() != null:
		return barge_run().sailed
	for f: Dictionary in world._mission_dir._friend_barges.values():
		return f["at"] if f["ride"] else -2.0
	return -1.0


func play_camp() -> void:
	await everyone_away()
	var camp := "c:kessara:Region_great_gorge"
	safe(Vector3(585, 0, 250))
	await ask("bert", "safe(Vector3(585, 0, 262))")
	ok(await until(func() -> bool: return foes(camp).size() == 3, 5.0), "Three raiders in the gorge")
	await wait(3.0)
	var theirs: int = await ask("bert", "mirrors('%s')" % camp)
	ok(mirrors(camp) + theirs == 3 and mirrors(camp) in [0, 3], "One game thinks for them, the other follows (%d mirrored here, %d at Bert's)" % [mirrors(camp), theirs])
	var apart: float = await _same_foes("bert", camp)
	ok(apart < 1.5, "Bert sees them where I see them (%.2f m apart)" % apart)
	var id: String = foes(camp)[0]["id"]
	for who: String in ["anna", "bert"]:
		var before: float = foe(id).health.hp
		if who == "anna":
			hit(id, 20.0)
		else:
			await ask(who, "hit('%s', 20.0)" % id)
		await wait(0.5)
		ok(absf(before - 20.0 - foe(id).health.hp) < 0.5 and absf(float((await ask("bert", "foe_list('%s')" % id))[id][1]) - foe(id).health.hp) < 0.5, "%s hits one, the wound is there for both (%.0f left)" % [who.capitalize(), foe(id).health.hp])
	ok(await until(func() -> bool: return shots.get("bolt", 0) > 0, 15.0) or int((await ask("bert", "shots")).get("bolt", 0)) > 0, "They shoot, and the other game draws the shots")
	var drawn: int = (await ask("bert", "shots")).get("bolt", 0)
	for i in 4:
		shoot_at(hero.global_position + Vector3(0, 0, -30))
		await wait(0.1)
	await wait(0.4)
	ok(int((await ask("bert", "shots")).get("bolt", 0)) >= drawn + 4, "Bert sees my shots")
	drawn = (await ask("bert", "shots")).get("bolt", 0)
	var catalog := load("res://scripts/studio/modular_catalog.gd") as GDScript
	hero._on_modular_loadout_applied("weapon", {"category": "weapon", "template_id": "z6_repeater", "name": "Z-6 Rotary Blaster", "parts": {}}, catalog.compute_loadout_stats("weapon", "z6_repeater", {}, 3))
	hero.weapon_mode = 1
	for i in 60:
		hero.fire_blaster()
		await physics_frame
	ok(bool(await ask("bert", "sees_machine_gun()")), "Bert sees the machine gun in my hands")
	await wait(0.4)
	var burst: int = int((await ask("bert", "shots")).get("bolt", 0)) - drawn
	ok(burst >= 7, "and its stream of bolts (%d in a second)" % burst)
	hero.grenade_count = 2
	hero.weapon_mode = 0
	hero._grenade_cd = 0.0
	hero.try_throw_grenade()
	await wait(0.5)
	ok((await ask("bert", "shots")).get("grenade", 0) >= 1, "and my grenade")
	await wait(2.0)
	# Death and rewards
	var xp: int = hero.stats.credits
	var bert_xp: int = await ask("bert", "h.stats.credits")
	var cleo_xp: int = await ask("cleo", "h.stats.credits")
	id = foes(camp)[0]["id"]
	await ask("bert", "hit('%s', 9999.0)" % id)
	await wait(0.7)
	ok(foe(id)._dead and await ask("bert", "foe('%s')._dead" % id) and await ask("cleo", "foe('%s')._dead" % id), "Bert takes one out: it is down for everybody")
	ok(hero.stats.credits - xp == 22 and int(await ask("bert", "h.stats.credits")) - bert_xp == 22, "Bert and I get the reward once (%d and %d credits)" % [hero.stats.credits - xp, int(await ask("bert", "h.stats.credits")) - bert_xp])
	ok(int(await ask("cleo", "h.stats.credits")) == cleo_xp, "Cleo in the town gets nothing")
	# The one who thinks for them leaves
	var boss_is_me: bool = mirrors(camp) == 0
	if boss_is_me:
		safe(Vector3(0, 0, 8))
	else:
		await ask("bert", "safe(Vector3(0, 0, 8))")
	await wait(3.5)
	ok((await ask("bert", "mirrors('%s')" % camp) if boss_is_me else mirrors(camp)) == 0, "Whoever stays goes on fighting them")


func _fight_mission(mid: String) -> void:
	world._mission_mgr.accept_mission(hero.stats, mid, 1, true)
	for m: Dictionary in hero.stats.active_missions:
		m["scenes"] = ["0", "1", "2"]
	world._mission_dir._sync_t = 0.0


func start_camp_mission() -> void:
	set_missions(["q_first_blaster", "q_grapple_rig", "q_kyber_awakening"])
	_fight_mission("q_canyon_speeder")


func camp_site() -> Vector3:
	var run: RefCounted = world._mission_dir.runs.get("q_canyon_speeder")
	return run.root.global_position if run != null else Vector3.INF


# Enemies of the camp that stand in this game, however they got here
func standing() -> int:
	return get_nodes_in_group("combat_enemies").filter(func(n: Node3D) -> bool: return not n.health_is_gone() and not n.is_queued_for_deletion() and n.is_visible_in_tree() and n.global_position.distance_to(hero.global_position) < 70.0).size()


func play_foes() -> void:
	await everyone_away()
	start_camp_mission()
	ok(await until(func() -> bool: return camp_site() != Vector3.INF, 5.0), "I have the mission with the camp")
	var at: Vector3 = camp_site()
	safe(at + Vector3(0, 0, 22))
	await ask("bert", "safe(Vector3(%f, 0, %f))" % [at.x + 6.0, at.z + 22.0])
	var camp := "m:q_canyon_speeder:0:"
	await until(func() -> bool: return foes(camp).size() >= 4, 8.0)
	await wait(2.0)
	var n: int = foes(camp).size()
	ok(n >= 4 and await ask("bert", "standing()") == standing(), "Bert, who does not have the mission, sees the same %d enemies" % n)
	var apart: float = await _same_foes("bert", camp)
	ok(apart < 1.5, "at the same places (%.2f m apart)" % apart)
	await picture("fight", friend("bert"), Vector3(3, 3, 6), Vector3(-2, 1, -10))
	await ask("bert", "hit('%s', 9999.0)" % foes(camp)[0]["id"])
	await wait(0.7)
	ok(steps_of("q_canyon_speeder")[0] == 1, "Bert takes one out, my mission counts one %s" % str(steps_of("q_canyon_speeder")))
	# Cleo comes later, with the same mission of her own
	await ask("cleo", "start_camp_mission()")
	await wait(1.0)
	await ask("cleo", "safe(Vector3(%f, 0, %f))" % [at.x - 6.0, at.z + 22.0])
	await wait(3.0)
	print("       standing: me %d, bert %s, cleo %s" % [standing(), str(await ask("bert", "standing()")), str(await ask("cleo", "standing()"))])
	apart = await _same_foes("cleo", camp)
	ok(apart < 1.5, "Cleo joins the same fight (%.2f m apart)" % apart)
	ok(await ask("cleo", "standing()") == standing() and await ask("bert", "standing()") == standing(), "and nobody sees doubles")
	await ask("bert", "hit('%s', 9999.0)" % foes(camp)[0]["id"])
	await wait(0.7)
	ok(steps_of("q_canyon_speeder")[0] == 2 and (await ask("cleo", "steps_of('q_canyon_speeder')"))[0] == 1, "One more: it counts for both of us %s %s" % [str(steps_of("q_canyon_speeder")), str(await ask("cleo", "steps_of('q_canyon_speeder')"))])
	# I leave, Cleo's part goes on
	set_missions([])
	safe(Vector3(0, 0, 8))
	await wait(3.0)
	ok(await ask("cleo", "standing()") == await ask("bert", "standing()") and await ask("cleo", "standing()") > 0, "I give up, for Cleo and Bert the fight goes on")
	await ask("cleo", "hit_all('%s', 9999.0)" % camp)
	await wait(1.5)
	ok((await ask("cleo", "steps_of('q_canyon_speeder')"))[0] == 4, "and Cleo finishes it %s" % str(await ask("cleo", "steps_of('q_canyon_speeder')")))


func play_team() -> void:
	await everyone_away()
	var mid := "q_canyon_speeder"
	var before: Array = ["q_first_blaster", "q_grapple_rig", "q_kyber_awakening"]
	set_missions(before)
	for who: String in others:
		await ask(who, "set_missions(%s)" % str(before))
	await wait(0.5)
	ok(world._mission_mgr.team.choose({"mission_id": mid, "track": "A"}), "The camp is our team mission")
	await until(func() -> bool: return camp_site() != Vector3.INF, 5.0)
	var at: Vector3 = camp_site()
	safe(at + Vector3(0, 0, 22))
	await ask("bert", "safe(Vector3(%f, 0, %f))" % [at.x + 6.0, at.z + 22.0])  # all at the same moment; Cleo stays in the town
	await wait(5.0)
	var camp := "m:%s:0:" % mid
	ok(standing() == 8 and await ask("bert", "standing()") == 8, "Eight enemies for two players, not sixteen (%d and %s)" % [standing(), str(await ask("bert", "standing()"))])
	for i in 4:
		if foes(camp).is_empty():
			break
		if i % 2 == 0:
			hit(foes(camp)[0]["id"], 9999.0)
		else:
			await ask("bert", "hit('%s', 9999.0)" % foes(camp)[0]["id"])
		await wait(0.8)
		var all: Array = [steps_of(mid)[0], (await ask("bert", "steps_of('%s')" % mid))[0], (await ask("cleo", "steps_of('%s')" % mid))[0]]
		ok(all == [i + 1, i + 1, i + 1], "Enemy %d counts once for all three %s" % [i + 1, str(all)])


# One Seat Left as a team mission: air posts, masked raiders, Hollis and the climbing gas
const CANYON := "q_canyon_gas"


func canyon_to(step: int, done: int) -> void:
	var m: Dictionary = hero.stats.active_missions.filter(func(a: Dictionary) -> bool: return a["mission_id"] == CANYON)[0]
	m["scenes"] = ["4", "6"]
	for i in m["steps"].size():
		m["steps"][i]["progress"] = m["steps"][i]["target"] if i < step else (done if i == step else 0)
	_missions_changed()


func at_post(i: int) -> void:
	var p: Vector3 = world._canyon_gas.posts[i].global_position
	safe(p + Vector3(randf_range(1.6, 2.2), 0.6, randf_range(-0.6, 0.6)))


func canyon_run() -> RefCounted:
	return world._mission_dir.runs.get(CANYON)


func hollis_outside() -> bool:
	return canyon_run() != null and is_instance_valid(canyon_run().guest)


func masks() -> int:
	return foes("m:%s:4:" % CANYON).filter(func(r: Dictionary) -> bool: return r["node"].gas_mask and not r["node"].model_root.find_children("GasMask", "", true, false).is_empty()).size()


func play_canyon() -> void:
	await everyone_away()
	var before: Array = ["q_first_blaster", "q_grapple_rig", "q_kyber_awakening", "q_first_ship"]
	set_missions(before)
	for who: String in others:
		await ask(who, "set_missions(%s)" % str(before))
	await wait(0.5)
	ok(world._mission_mgr.team.choose({"mission_id": CANYON, "track": "A"}), "One Seat Left is our team mission")
	await wait(0.5)
	canyon_to(2, 0)
	at_post(0)
	for who: String in others:
		await ask(who, "canyon_to(2, 0)")
		await ask(who, "at_post(0)")
	ok(await until(func() -> bool: return canyon_run() != null and canyon_run().live, 6.0), "The posts are to be opened")
	await wait(1.5)
	ok(world._ship_station_near == "air_post", "I stand beside the first one")
	world._canyon_gas.use()
	await wait(0.8)
	var counted: Array = [steps_of(CANYON)[2], (await ask("bert", "steps_of('%s')" % CANYON))[2], (await ask("cleo", "steps_of('%s')" % CANYON))[2]]
	ok(counted == [1, 1, 1], "It counts once for everybody %s" % str(counted))
	ok(await ask("bert", "w._canyon_gas.is_open(0) and w._canyon_gas.is_clean(h.global_position)"), "Bert breathes the clean air too")
	await ask("bert", "at_post(1)")
	await wait(1.5)
	await ask("bert", "w._canyon_gas.use()")
	await wait(0.8)
	ok(steps_of(CANYON)[2] == 2 and world._canyon_gas.is_open(1), "Bert opens the second, I see it open and it counts")

	# The raiders
	canyon_to(4, 0)
	at_post(3)
	for who: String in others:
		await ask(who, "canyon_to(4, 0)")
		await ask(who, "at_post(3)")
	await until(func() -> bool: return masks() == 4, 8.0)
	await wait(2.0)
	ok(masks() == 4 and await ask("bert", "masks()") == 4, "Four raiders with masks, also for Bert (%d, %s)" % [masks(), str(await ask("bert", "masks()"))])
	await wait(4.0)
	ok(foes("m:%s:4:" % CANYON).all(func(r: Dictionary) -> bool: return r["node"].health.hp == r["node"].health.max_hp), "and the gas does not hurt them")
	await ask("bert", "hit_all('m:%s:4:', 9999.0)" % CANYON)
	await wait(1.5)
	ok(steps_of(CANYON)[4] == 4 and (await ask("cleo", "steps_of('%s')" % CANYON))[4] == 4, "Bert clears them out for all of us %s" % str(steps_of(CANYON)))

	# Hollis and the Cork
	await until(func() -> bool: return canyon_run().live and canyon_run().step == 5, 4.0)
	world._mission_dir._progress(canyon_run())
	await wait(1.0)
	ok(hollis_outside() and await ask("bert", "hollis_outside()") and await ask("cleo", "hollis_outside()"), "I knock, and everybody sees Hollis come out")
	await ask("cleo", "w._mission_dir._progress(canyon_run())")
	await wait(1.0)
	ok(not hollis_outside() and canyon_run().cork == null and await ask("bert", "canyon_run().cork == null"), "Cleo helps Hollis into the Cork, it floats up for all")

	# The gas climbs
	ok(await until(func() -> bool: return world._canyon_gas.is_surging(), 40.0), "The gas starts to climb")
	await wait(12.0)
	var mine: float = world._canyon_gas.rise
	var bert: float = await ask("bert", "w._canyon_gas.rise")
	ok(mine > 1.0 and absf(mine - bert) < 1.5, "equally high for Bert (%.1f and %.1f m)" % [mine, bert])
	ok(is_instance_valid(canyon_run().marker) and await ask("bert", "is_instance_valid(canyon_run().marker)"), "We are both shown the way out")
	safe(canyon_run().marker.global_position)
	await wait(2.5)
	ok(steps_of(CANYON)[6] == 1 and (await ask("bert", "steps_of('%s')" % CANYON))[6] == 1, "I am out")
	safe(Vector3(16, 0, 27))
	ok(await until(func() -> bool: return is_instance_valid(world._mission_dir._returned.get("Hollis Dray")), 4.0), "Hollis stands beside the Canyon Watcher")
	await everyone_away()


func hunt(id: String) -> void:
	world._mission_mgr.accept_mission(hero.stats, {"mission_id": "bounty_" + id, "track": "bounty", "bounty": id})


func bounty_npc() -> Node3D:
	return world._bounty_hunt._npc


func play_bounty() -> void:
	await everyone_away()
	hunt("drog_vash")
	await wait(0.5)
	var at: Vector3 = world._bounty_hunt.place_position({"region": "bone_dunes", "planet": "kessara"})
	safe(at + Vector3(20, 0, 0))
	await ask("bert", "safe(Vector3(%f, 0, %f))" % [at.x + 20.0, at.z + 6.0])
	ok(await until(func() -> bool: return bounty_npc() != null, 5.0), "Drog Vash is here")
	await wait(2.0)
	var apart: float = await _same_foes("bert", "b:drog_vash:")
	ok(apart < 1.5, "Bert sees him and his guard too (%.2f m apart)" % apart)
	await picture("bounty", bounty_npc(), Vector3(3, 2, -5), Vector3.UP)
	var credits: int = hero.stats.credits
	var theirs: int = await ask("bert", "h.stats.credits")
	var id: String = foes("b:drog_vash:target")[0]["id"]
	await ask("bert", "hit('%s', 100.0)" % id)
	await wait(0.5)
	ok(foe(id).health.hp < foe(id).health.max_hp - 60.0, "Bert's hits count (%.0f of %.0f left)" % [foe(id).health.hp, foe(id).health.max_hp])
	await ask("bert", "hit('%s', 9999.0)" % id)
	await wait(1.0)
	ok(hero.stats.credits - credits >= 180 + 22 and hero.stats.active_missions.is_empty(), "Bert takes him out: I get the bounty (%d credits)" % (hero.stats.credits - credits))
	ok(int(await ask("bert", "h.stats.credits")) - theirs == 22, "Bert gets the reward for one enemy (%d)" % (int(await ask("bert", "h.stats.credits")) - theirs))
	await wait(10.0)
	ok((await ask("bert", "foe_list('b:')")).is_empty(), "Afterwards the guard is gone for Bert as well")

	# As the team mission it counts for everyone, also for Cleo far away
	ok(world._mission_mgr.accept_mission(hero.stats, {"mission_id": "bounty_sela_korr", "track": "bounty", "bounty": "sela_korr"})["ok"], "I take a second bounty")
	ok(world._mission_mgr.team.choose(hero.stats.active_missions[0].duplicate(true)), "It can be the team mission")
	await wait(1.0)
	ok(await ask("cleo", "h.stats.active_missions.size()") == 1, "Cleo has it too")
	at = world._bounty_hunt.place_position({"region": "watchtower", "planet": "kessara"})
	safe(at + Vector3(20, 0, 0))
	await ask("bert", "safe(Vector3(%f, 0, %f))" % [at.x + 20.0, at.z + 6.0])
	ok(await until(func() -> bool: return bounty_npc() != null, 5.0), "Sela Korr is here")
	await wait(3.0)
	ok(foes("b:sela_korr:target").size() == 1, "once, not twice")
	await ask("bert", "hit('%s', 9999.0)" % foes("b:sela_korr:target")[0]["id"])
	await wait(1.5)
	ok(hero.stats.active_missions.is_empty() and hero.stats.bounty_log.has("sela_korr"), "I am paid")
	for who: String in others:
		ok(await ask(who, "h.stats.active_missions.is_empty() and h.stats.bounty_log.has('sela_korr')"), "%s is paid" % who)


func calf() -> Object:
	return zoo()._group("calf")


func pack() -> Object:
	return zoo()._group("pack")


func herd_state(key: String) -> Array:
	var g: Object = zoo()._group(key)
	return [g.owner_id, g.members[0].global_position, g.state, g.members.size()] if g != null else []


func play_calf() -> void:
	await everyone_away()
	set_missions(["q_grapple_rig"])
	_fight_mission("q_lost_calf")
	await until(func() -> bool: return calf() != null, 5.0)
	var at: Vector3 = calf().home
	safe(at + Vector3(0, 0, 40))
	await ask("bert", "safe(Vector3(%f, 0, %f))" % [at.x + 4.0, at.z + 40.0])
	ok(await until(func() -> bool: return pack() != null, 8.0), "I found Nila and her massiffs")
	await wait(2.0)
	for key: String in ["calf", "pack"]:
		var t: Array = await ask("bert", "herd_state('%s')" % key)
		ok(t.size() == 4 and t[3] == zoo()._group(key).members.size() and _apart(t[1], zoo()._group(key).members[0].global_position) < 2.0, "Bert sees the %s as I do %s" % [key, str(t)])
	await picture("calf", calf().members[0], Vector3(4, 3, 7), Vector3.UP)
	await ask("bert", "pack().members[0].health.take_damage(9999.0)")
	await ask("bert", "pack().members[1].health.take_damage(60.0)")
	ok(await until(func() -> bool: return steps_of("q_lost_calf")[0] == 1, 6.0), "Bert drives them off, my mission goes on %s" % str(steps_of("q_lost_calf")))
	# Nila follows me, also when Bert is closer
	hero.health.invulnerable = true
	world._mission_mgr.record_event(hero.stats, "objective", {"objective": str(hero.stats.active_missions[0]["steps"][1]["objective"]), "mission_id": "q_lost_calf"})
	await wait(1.0)
	safe(calf().members[0].global_position + Vector3(12, 0, 0))
	await wait(5.0)
	var t2: Array = await ask("bert", "herd_state('calf')")
	ok(calf().owner_id == 0 and calf().members[0].dist_to(hero.global_position) < 9.0, "Nila comes along with me (%.1f m behind)" % calf().members[0].dist_to(hero.global_position))
	ok(_apart(t2[1], calf().members[0].global_position) < 2.0, "and Bert sees it")
	set_missions([])
	await wait(1.5)
	ok((await ask("bert", "herd_state('calf')")).is_empty() and (await ask("bert", "herd_state('pack')")).is_empty(), "Without the mission both are gone for everyone")


func play_boss() -> void:
	await everyone_away()
	safe(Vector3(585, 0, 330))
	await ask("bert", "safe(Vector3(588, 0, 330))")
	await wait(1.0)
	var v: Node3D = load("res://scripts/npcs/darth_vader_boss.gd").new()
	world._mos_vespera_hub.add_child(v)
	v.global_position = hero.global_position + Vector3(0, 0.3, -12)
	world.fight.share(v, "m:test:boss")
	var id := "m:test:boss:0"
	await wait(2.5)
	ok(await ask("bert", "foe('%s') != null" % id), "Vader stands in Bert's game too")
	ok(await ask("bert", "foe('%s').is_fighting()" % id) and v.is_fighting(), "and the duel starts for both")
	await ask("bert", "put(h.health, 'invulnerable', false)")
	safe(Vector3(585, 0, 370))
	ok(await until(func() -> bool: return v._hero == friend("bert"), 3.0), "He turns to Bert, who is closer")
	var hp: float = await ask("bert", "h.health.hp")
	var hurt := false
	for i in 40:
		await ask("bert", "put(h.health, 'invulnerable', false)")  # a scene of the mission before may just have ended and put it back
		await wait(0.25)
		if float(await ask("bert", "h.health.hp")) < hp:
			hurt = true
			break
	ok(hurt, "His blows hurt Bert in Bert's game")
	await ask("bert", "put(h.health, 'invulnerable', true)")
	hp = v.health.hp
	await ask("bert", "hit('%s', 100.0)" % id)
	await wait(0.5)
	ok(v.health.hp < hp, "Bert hits back (%.0f left)" % v.health.hp)
	safe(Vector3(585, 0, 340))
	await picture("vader", v, Vector3(4, 2.5, -5), Vector3.UP)
	await ask("bert", "hit('%s', 99999.0)" % id)
	await wait(0.7)
	ok(v.health.is_dead and await ask("bert", "foe('%s').health.is_dead" % id), "Beaten for both")


func hit_tie(n: int, amount: float) -> void:
	foe("c:space:TIE_%d" % n).receive_projectile_hit(amount, Vector3.ZERO, "heavy_cannon")


# I take over a random big ship: Bert sees it as my big ship, and the crew on board
func play_hijack() -> void:
	for what: String in ["w._enter_pilot_mode(w._pad_ship)", "put(w._pad_ship, 'is_landed', false)", "put(w._pad_ship, 'holds_still', true)",
			"put(w._pad_ship, 'global_position', Vector3(0, 2600, 80))", "w._pad_ship.stay_here()", "put(w._pad_ship, 'hull', 1e9)"]:
		await ask("bert", what)
	world._enter_pilot_mode(world._pad_ship)
	world._pad_ship.is_landed = false
	world._pad_ship.holds_still = true
	world._pad_ship.global_position = Vector3(60, 2600, 80)
	world._pad_ship.stay_here()
	world._pad_ship.hull = 1e9
	await wait(2.0)
	hero.stats.owned_ships = PackedStringArray(["cr90_corvette", "arquitens_cruiser", "venator_destroyer"])
	var hj: Node = world._hijack
	var enc: Dictionary = world._space_encounters.try_spawn_encounter(world._pad_ship, "roaming_star_destroyer")
	enc["root"].global_position = world._pad_ship.global_position + Vector3(0, 0, -260)
	await wait(0.6)
	hj.start_hack()
	world._slicing_ui._complete_slice_success()
	world._close_m5_modals()
	await wait(2.0)
	var big: Node3D = hj.ship
	ok(big != null and hj.crew_left() == 8, "The hacked ship has a crew")
	var seen: Variant = await ask("bert", "[ghost('anna', 'cap').ship_spec['id'], ghost('anna', 'cap').systems.ramp_open, w._unified_space.to_sector(ghost('anna', 'cap').global_position)]")
	ok(seen is Array and seen[0] == "venator_destroyer" and seen[1] == true, "Bert sees it with its door open (%s)" % str(seen))
	ok(seen is Array and world._unified_space.to_sector(big.global_position).distance_to(seen[2]) < 3.0, "at the same place")
	var there: int = await ask("bert", "foes('hijack:crew').size()")
	ok(there == 8, "and its crew (%d)" % there)
	await ask("bert", "hit_all('hijack:crew', 9999.0)")
	ok(await until(func() -> bool: return hj.crew_left() == 0, 4.0), "Bert can fight the crew too")
	hj.take_helm()
	ok(hj.taken and world._controlled_ship == big, "I fly it")
	big.hull = 1e9
	await wait(1.5)
	ok(int(await ask("bert", "foes('hijack:tie').size()")) >= 4, "Bert sees the Empire's fighters")
	hj.end("over")
	await wait(1.5)
	ok(await ask("bert", "[rec('anna', 'cap')['info']['id'], foes('hijack').size()]") == ["cr90_corvette", 0], "Afterwards my own big ship is back for Bert too")
	world._enter_pilot_mode(world._pad_ship)
	come_down()
	await ask("bert", "come_down()")
	await wait(3.5)


func play_ties() -> void:
	await everyone_away()
	await ask("bert", "w._enter_pilot_mode(w._pad_ship)")
	await ask("bert", "put(w._pad_ship, 'is_landed', false)")
	await ask("bert", "put(w._pad_ship, 'global_position', w._unified_space.from_sector(above_home))")
	world._enter_pilot_mode(world._pad_ship)
	world._pad_ship.is_landed = false
	world._pad_ship.global_position = world._unified_space.from_sector(above_home) + Vector3(60, 0, 80)
	await wait(3.0)
	var t: Node3D = foe("c:space:TIE_0")
	var one := false
	for i in 14:  # until both have met up there and agreed
		one = t != null and t.net["mirror"] != await ask("bert", "foe('c:space:TIE_0').net['mirror']")
		if one and world._unified_space.to_sector(t.global_position).distance_to(await ask("bert", "w._unified_space.to_sector(foe('c:space:TIE_0').global_position)")) < 15.0:
			break
		await wait(0.5)
	ok(one, "The TIE fighters belong to one game")
	var sector: Vector3 = world._unified_space.to_sector(t.global_position)
	var theirs: Vector3 = await ask("bert", "w._unified_space.to_sector(foe('c:space:TIE_0').global_position)")
	ok(sector.distance_to(theirs) < 15.0, "Bert sees the same one at the same place (%.1f m apart)" % sector.distance_to(theirs))
	var xp: int = hero.stats.credits
	var bert_xp: int = await ask("bert", "h.stats.credits")
	await ask("bert", "hit_tie(0, 60.0)")
	hit_tie(0, 60.0)
	await wait(0.7)
	ok(t.is_dead and await ask("bert", "foe('c:space:TIE_0').is_dead"), "Together we shoot it down")
	await until(func() -> bool: return hero.stats.credits > xp, 3.0)  # the server counts it
	ok(hero.stats.credits - xp == 40 and int(await ask("bert", "h.stats.credits")) - bert_xp == 40, "Both get the reward once (%d and %d)" % [hero.stats.credits - xp, int(await ask("bert", "h.stats.credits")) - bert_xp])
	var before: int = int(shots.get("laser", 0))
	await ask("bert", "count_lasers()")
	count_lasers()
	await ask("bert", "w._pad_ship.fire_laser()")
	await wait(0.4)
	ok(int(shots.get("laser", 0)) > before, "I see Bert's lasers")
	await ask("bert", "w._pad_ship.fire_torpedo()")
	await wait(0.4)
	var seen: Array = world.get_children().filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/flight/proton_torpedo.gd"))
	ok(seen.size() == 1 and not seen[0].hurts, "and his torpedo, which does its damage in his game")


func count_lasers() -> void:
	node_added.connect(func(n: Node) -> void:
		if n is MeshInstance3D and n.mesh is CylinderMesh and n.get_parent() == current_scene:
			shots["laser"] = int(shots.get("laser", 0)) + 1)


func jawas() -> Object:
	return world._jawas.mind()


# Turns the crawler's clock to so many seconds into its first stop
func jawa_stop(sec: float) -> void:
	var m: Object = jawas()
	m.world.claim(m)
	var to: float = floorf(m.clock / m._round) * m._round + float(m._legs[0][2]) + sec
	m._late = Time.get_unix_time_from_system() - to  # the test runs faster than real time
	m.clock = to


func at_crawler(x: float, y: float, z: float) -> void:
	hero.set_physics_process(false)
	hero.global_position = jawas().crawler.to_global(Vector3(x, y, z))
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()


func crawler_news() -> Array:
	var m: Object = jawas()
	var c: Node3D = m.crawler
	return [c.global_position, c.rotation.y, c.ramp, m.angry > 0.0, m.members.map(func(j: Node) -> Vector3: return c.to_local(j.global_position)), m.owner_id, m.awake]


func theft_news() -> Array:
	var h: Object = world._jawas.theft()
	return [h.piece, h.sled.global_position, h.phase, h.carried_by(net.multiplayer.get_unique_id())] if h != null else []


func at_theft(what: String) -> void:
	var h: Object = world._jawas.theft()
	hero.set_physics_process(false)
	hero.global_position = (h.store if what == "store" else h.sled.global_position) + Vector3(0.0, 0.3, 1.2)
	hero.velocity = Vector3.ZERO


func play_jawas() -> void:
	var m: Object = jawas()
	jawa_stop(30.0)
	await wait(0.3)
	at_crawler(3.0, 0.5, -19.0)
	var at: Vector3 = m.crawler.global_position
	await ask("bert", "stand(Vector3(%f, 0, %f))" % [at.x + 20.0, at.z + 20.0])
	await wait(6.0)
	var b: Array = await ask("bert", "crawler_news()")
	ok(b[6] and m.awake, "Both are near the crawler")
	ok(b[0].distance_to(m.crawler.global_position) < 0.6, "It stands in the same place for both (%.2f m apart)" % b[0].distance_to(m.crawler.global_position))
	ok(absf(b[2] - m.crawler.ramp) < 0.3 and b[2] > 0.5, "The ramp is down for both (%.1f, %.1f)" % [m.crawler.ramp, b[2]])
	await wait(25.0)
	b = await ask("bert", "crawler_news()")
	var mine: Array = crawler_news()
	var off := 0.0
	for i in 7:
		off = maxf(off, b[4][i].distance_to(mine[4][i]))
	ok(off < 1.6, "The Jawas are in the same places (%.2f m)" % off)
	ok((b[5] == 0) != (m.owner_id == 0), "One game thinks for them")
	# Bert steals, Anna sees them get angry
	await ask("bert", "at_crawler(0.0, 2.75, -1.0)")
	await wait(1.0)
	await ask("bert", "jawas().robbed(true)")
	await wait(3.0)
	ok(m.angry > 0.0, "Bert steals, and Anna sees that they are angry")
	ok(m.members.filter(func(j: Node) -> bool: return j.armed).size() >= 3, "with their ion blasters")
	ok(not m.grudge() and await ask("bert", "jawas().grudge()"), "They only bear Bert a grudge")
	await wait(3.0)
	ok(int(shots.get("bolt", 0)) > 0, "Anna sees their shots (%d)" % int(shots.get("bolt", 0)))
	await ask("bert", "at_crawler(0.0, 2.75, -80.0)")
	# A theft that Anna comes across and Bert stops
	var started := false
	for i in 12:
		stand(Vector3(-390.0, 0.0, -410.0) + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * 95.0)
		await wait(0.4)
		if world._jawas.start_theft(zoo(), world._jawas.VICTIMS[0]):
			started = true
			break
	ok(started, "A theft begins")
	await ask("bert", "stand(Vector3(%f, 0, %f))" % [hero.global_position.x, hero.global_position.z])
	await wait(26.0)
	b = await ask("bert", "theft_news()")
	mine = theft_news()
	ok(b.size() == 4 and b[1].distance_to(mine[1]) < 2.5, "Bert sees the same sled (%s)" % [b])
	await ask("bert", "at_theft('sled')")
	await wait(1.0)
	await ask("bert", "at_theft('sled')")
	await ask("bert", "w._jawas._take_goods()")
	await wait(1.0)
	b = await ask("bert", "theft_news()")
	mine = theft_news()
	ok(b[3] == 1 and mine[0].has(4), "Bert takes a piece back, Anna sees it gone %s %s" % [b[0], mine[0]])
	await ask("bert", "put(h.stats, 'credits', 0)")
	await ask("bert", "at_theft('store')")
	await ask("bert", "w._jawas._give_goods()")
	ok(await ask("bert", "h.stats.credits") == 45, "and gets the reward")
	await wait(1.0)
	ok(theft_news().is_empty() or theft_news()[0].has(5), "Anna sees that it is back")


# ---------------------------------------------------------------- the Death Star: I steer, Bert defends, Cleo stays in the town

const DS1 := "q_death_star"


func station() -> Node3D:
	return world._mission_dir.station


func ds_run() -> RefCounted:
	return world._mission_dir.runs.get(DS1)


func ds_to(step: int) -> void:
	for m: Dictionary in hero.stats.active_missions:
		if m["mission_id"] == DS1:
			for i in m["steps"].size():
				m["steps"][i]["progress"] = m["steps"][i]["target"] if i < step else 0
	_missions_changed()


func ds_jump() -> void:
	safe(Vector3(0, 0, 8))
	world._enter_pilot_mode(world._pad_ship)
	world._pad_ship.is_landed = false
	world._pad_ship.global_position = world._unified_space.from_sector(above_home)
	world._pad_ship.hull = 1e9


func ds_dock() -> void:
	world._controlled_ship.velocity = Vector3.ZERO
	world._controlled_ship.global_position = ds_run().host.to_global(Vector3(0, 12, 100))
	world._exit_seat_to_foot()


func ds_stand(x: float, y: float, z: float) -> void:
	hero.health.invulnerable = true
	hero.velocity = Vector3.ZERO
	hero.global_position = ds_run().host.to_global(Vector3(x, y, z))


func ds_way_open(part: String) -> bool:
	return ds_run().host.find_child(part, true, false).has_meta("open")


func play_station() -> void:
	await everyone_away()
	var before: Array = ["q_first_blaster", "q_grapple_rig", "q_kyber_awakening", "q_cr90_heist", "q_arquitens_board", "q_venator_coup", "q_darth_vader"]
	set_missions(before)
	for who: String in others:
		await ask(who, "set_missions(%s)" % str(before))
	await wait(0.5)
	ok(world._mission_mgr.team.choose({"mission_id": DS1, "track": "A"}), "The Death Star is our team mission")
	await wait(1.0)
	ok(not load("res://scripts/flight/unified_space_sector.gd").station_here, "It is not there yet")
	net.broadcast_slice_success("death_star_bay_327", "", "")
	await wait(2.5)
	ok(steps_of(DS1)[0] == 1 and (await ask("cleo", "steps_of('%s')" % DS1))[0] == 1, "My slicing counts for all")
	for who: String in others:
		ok(await ask(who, "w._unified_space._body_nodes['death_star'].visible"), "It arrives for %s" % who)
	for what: String in ["ds_jump()", "w._on_hyperspace_jump('death_star')"]:
		await ask("bert", what)
	ds_jump()
	world._on_hyperspace_jump("death_star")
	await wait(5.0)
	for who: String in others:
		await ask(who, "ds_to(2)")
	ds_to(2)
	await wait(1.5)
	ds_dock()
	await ask("bert", "ds_dock()")
	await wait(2.0)
	ok(steps_of(DS1)[2] == 1 and world._mission_dir.docked != null and await ask("bert", "w._mission_dir.docked != null"), "Both are inside")
	await wait(1.5)
	station()._open("door")
	ok(await until(func() -> bool: return ds_way_open("DoorA"), 2.0), "I blow the door open")
	await wait(1.5)
	ok(await ask("bert", "ds_way_open('DoorA')"), "It is open for Bert too")
	ds_stand(0, 0.5, -84.5)
	await ask("bert", "ds_stand(4, 0.5, -82)")
	await wait(3.0)
	var bridge := "m:%s:4:foe" % DS1
	ok(steps_of(DS1)[3] == 1 and foes(bridge).size() == 6 and await ask("bert", "foes('%s').size()" % bridge) == 6, "Six enemies on the overbridge, not twelve (%d and %s)" % [foes(bridge).size(), str(await ask("bert", "foes('%s').size()" % bridge))])
	hit_all(bridge, 9999.0)
	await wait(2.5)
	ok(steps_of(DS1)[4] == 6 and (await ask("cleo", "steps_of('%s')" % DS1))[4] == 6, "The bridge is ours")
	ds_stand(1.6, 5.8, -114.4)
	await ask("bert", "ds_stand(-6, 5.6, -106)")
	await wait(1.0)
	while world._intro_cutscene.is_playing():
		world._intro_cutscene.skip()
		await wait(0.3)
	await ask("bert", "w._intro_cutscene.skip()")
	station().take_helm()
	await wait(1.5)
	ok(await ask("bert", "friend('anna')._animator.get_sitting() == 'seated'") == true, "Bert sees me sit at the helm")
	var off: float = (await ask("bert", "ds_run().host.to_local(friend('anna').global_position)") as Vector3).distance_to(ds_run().host.to_local(hero.global_position))
	ok(off < 0.4, "in the same chair (%.2f m off)" % off)
	await ask("bert", "station().take_helm()")
	ok(not await ask("bert", "station().at_helm"), "There is only one helm")
	station()._part = 0.97
	for i in 60:
		station().needle = Vector2.ZERO
		await physics_frame
	await wait(5.0)
	ok(steps_of(DS1)[5] >= 1 and (await ask("bert", "steps_of('%s')" % DS1))[5] == steps_of(DS1)[5], "My steering counts for both (%s)" % str(steps_of(DS1)))
	ok(world._unified_space.station_shift.length() > 100.0 and float(await ask("bert", "w._unified_space.station_shift.length()")) > 100.0, "and the station moves for both (%.0f and %.0f m)" % [world._unified_space.station_shift.length(), float(await ask("bert", "w._unified_space.station_shift.length()"))])
	off = (await ask("bert", "ds_run().host.to_local(friend('anna').global_position)") as Vector3).distance_to(ds_run().host.to_local(hero.global_position))
	ok(off < 0.4, "I still sit in the chair for Bert (%.2f m off)" % off)
	var storm := "m:%s:5:w0" % DS1
	ok(foes(storm).size() == 3 and await ask("bert", "foes('%s').size()" % storm) == 3, "Three troopers storm the bridge, the same for both (%d and %s)" % [foes(storm).size(), str(await ask("bert", "foes('%s').size()" % storm))])
	station().laser_t = 0.05
	await wait(1.0)
	ok(is_instance_valid(station()._beam) and await ask("bert", "is_instance_valid(station()._beam)"), "Both see the superlaser")
	hit_all("m:%s:5" % DS1, 9999.0)
	for who: String in others:
		await ask(who, "ds_to(7)")
	ds_to(7)
	ok(await until(func() -> bool: return not station().at_helm, 3.0), "The helm lets go of me when the steering is done")
	ds_stand(10, 0.5, -76)
	await ask("bert", "ds_stand(8, 0.5, -74)")
	await wait(1.5)
	world._intro_cutscene.skip()
	await ask("bert", "w._intro_cutscene.skip()")
	await wait(3.0)
	var v := "m:%s:7:vader" % DS1
	ok(foes(v).size() == 1 and await ask("bert", "foes('%s').size()" % v) == 1, "One Vader for both")
	world._enter_pilot_mode(world._mission_dir._docked_ship)
	world._controlled_ship.velocity = Vector3.ZERO
	world._controlled_ship.global_position = ds_run().host.to_global(Vector3(0, 200, 1800))
	await wait(3.0)
	ok(steps_of(DS1)[7] == 0, "It does not blow up while Bert is inside")
	await ask("bert", "w._enter_pilot_mode(w._mission_dir._docked_ship)")
	await ask("bert", "put(w._controlled_ship, 'global_position', ds_run().host.to_global(Vector3(60, 200, 1800)))")
	ok(await until(func() -> bool: return steps_of(DS1)[7] == 1, 5.0), "but when both are out")
	await wait(4.0)
	ok(station()._blast != null and await ask("bert", "station()._blast != null"), "Both see the explosion")
	await wait(12.0)
	for who: String in others:
		ok(not await ask(who, "w._unified_space._body_nodes['death_star'].visible"), "It is gone for %s" % who)
	ok(not world._unified_space._body_nodes["death_star"].visible and not world._intro_cutscene.is_playing() and world._player_mode == "pilot", "and for me, and I fly on")
