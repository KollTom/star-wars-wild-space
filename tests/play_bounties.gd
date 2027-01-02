extends SceneTree

# Hunts every bounty in the real world scene: takes it at the board, goes there, defeats the target, checks the pay.
# Run headless with --fixed-fps 60, target ids after "--" (default: all). "shots=DIR" (with a window) saves pictures.

var world: Node
var hero: Node3D
var hunt: Node
var shots: String = ""
var failures := PackedStringArray()


func _initialize() -> void:
	var ids := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
		else:
			ids.append(a)
	await process_frame
	# Drawing only around a picture is much faster without a GPU; needs --fixed-fps
	RenderingServer.render_loop_enabled = false
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	hunt = world._bounty_hunt
	hero.stats.seen_intro_cutscene = true
	await _wait(1.0)
	var targets: Array = (load("res://scripts/rpg/bounty_system.gd") as GDScript).get("TARGETS")
	for t: Dictionary in targets:
		if ids.is_empty() or ids.has(str(t["id"])):
			await _play(t)
	if ids.is_empty() or ids.has("list"):
		await _like_missions()
	for f in failures:
		print("PROBLEM ", f)
	print("bounties done, problems: %d" % failures.size())
	quit(0 if failures.is_empty() else 1)


# The game captures the mouse; a test window must leave it to whoever is using the computer
func _process(_delta: float) -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return false


func _bounty() -> Dictionary:
	var taken: Array = hero.stats.active_missions.filter(func(m: Dictionary) -> bool: return m.has("bounty"))
	return taken[0] if not taken.is_empty() else {}


func _panel() -> String:
	return "%s | %s" % [world._mission_dir._title.text, world._mission_dir._info.text]


func _play(t: Dictionary) -> void:
	var id: String = str(t["id"])
	var ground: bool = not t.has("ties")
	hero.stats.bounty_log = {"earlier": {"count": 10, "last": 0.0}}  # all ranks open
	hero.stats.active_missions.clear()
	hero.health.invulnerable = true
	if ground and world._current_system_planet != str(t["planet"]):
		world._switch_active_planet_surface(str(t["planet"]))
		await _wait(0.5)

	world._open_m5_modal(world._bounty_ui)
	world._bounty_ui.open_board(hero, world._current_system_planet)
	(world._bounty_ui.find_child("Target_" + id, true, false) as Button).pressed.emit()
	await _wait(0.2)
	await _shoot(id + "_board")
	(world._bounty_ui.find_child("TakeBountyButton", true, false) as Button).pressed.emit()
	await _wait(0.4)
	if world._modal_backdrop.visible or str(_bounty().get("bounty", "")) != id:
		failures.append(id + ": taking it at the board did not work")
		return
	print("%s: HUD says '%s'" % [id, world._hud._mission_lbl.text])
	if not world._hud._mission_lbl.text.contains(str(t["name"])):
		failures.append(id + ": the HUD does not show it as the tracked mission")
	var credits: int = hero.stats.credits
	if ground:
		if not await _hunt_down(t):
			return
	else:
		for i in int(t["ties"]):
			root.get_node("GameEvents").enemy_defeated.emit("tie_fighter", "space", Vector3.ZERO)
	await _wait(0.3)
	if world._mission_dir._reward_layer.get_child_count() == 0 or not _bounty().is_empty():
		failures.append(id + ": not paid out")
	if hero.stats.credits < credits + int(t["credits"]):
		failures.append("%s: paid %d, promised %d" % [id, hero.stats.credits - credits, t["credits"]])
	await _shoot(id + "_paid")
	await _wait(0.3)
	if world._mission_dir._panel.visible:
		failures.append(id + ": the objective panel is still there afterwards")


# Two bounties at once: the Mission Table lists, tracks, restarts and cancels them like every mission
func _like_missions() -> void:
	world._switch_active_planet_surface("kessara")
	hero.stats.bounty_log = {}
	hero.stats.active_missions.clear()
	for id in ["drog_vash", "sela_korr"]:
		world._bounty_ui.open_board(hero, "kessara", world._mission_mgr)
		(world._bounty_ui.find_child("Target_" + id, true, false) as Button).pressed.emit()
		world._bounty_ui._on_take()
	world._open_m5_modal(world._mission_table_ui)
	world._mission_table_ui.open_table(hero, world._mission_mgr)
	var table: Node = world._mission_table_ui
	if table._displayed_items.size() != 2 or not table._abandon_btn.visible:
		failures.append("list: the Mission Table does not show both bounties")
	await _shoot("mission_table")
	table._on_row_pressed(1)
	if hero.stats.active_missions[0]["bounty"] != "drog_vash":
		failures.append("list: a click at the table does not track the bounty")
	world._close_m5_modals()
	_put_hero(hunt.place_position({"planet": "kessara", "region": "bone_dunes"}) + Vector3(25, 0, 0))
	await _wait(1.0)
	var npc: Node3D = hunt._npc
	hero.stats.active_missions[0]["hurt"] = true
	world._mission_dir.restart("bounty_drog_vash", false)
	await _wait(1.0)
	if hunt._npc == null or hunt._npc == npc or hero.stats.active_missions[0].has("hurt"):
		failures.append("list: restarting does not bring a fresh target")
	if not world._mission_dir.cancel("bounty_drog_vash"):
		failures.append("list: cannot be cancelled")
	await _wait(0.5)
	if hunt._npc != null or hero.stats.active_missions.size() != 1:
		failures.append("list: the cancelled target is still there")


func _hunt_down(t: Dictionary) -> bool:
	var id: String = str(t["id"])
	if world._gather_mission_map_markers().filter(func(m: Dictionary) -> bool: return m.get("id") == "bounty_" + id and m["tracked"]).size() != 1:
		failures.append(id + ": no marker on the map")
	var spot: Vector3 = hunt.place_position(t)
	_put_hero(spot + Vector3(90, 0, 0))
	await _wait(1.0)
	if not world._mission_beacon_3d.visible or world._mission_beacon_3d.global_position.distance_to(hunt._npc.global_position if hunt._npc != null else spot) > 60.0 + world.MISSION_BEAM_HEIGHT:
		failures.append(id + ": the beam does not show the way")
	await _shoot(id + "_approach")
	world._open_surface_map()
	await _wait(0.1)
	await _shoot(id + "_map")
	world._close_surface_map()
	if hunt._npc == null:
		failures.append(id + ": the target did not appear")
		return false
	var npc: Node3D = hunt._npc
	_put_hero(npc.global_position + npc.global_basis * Vector3(1.0, 0, -7))
	hero._yaw = atan2(hero.global_position.x - npc.global_position.x, hero.global_position.z - npc.global_position.z)
	await _wait(1.6)
	for n: Node3D in [npc] + hunt._squad:
		if n.global_position.y < world._heat_sys._ground_height(n.global_position.x, n.global_position.z) - 1.5:
			failures.append("%s: %s fell through the ground" % [id, n.display_name])
	if hunt._squad.size() != int(t["guards"]):
		failures.append(id + ": wrong number of guards")
	print("  hp %d, %.1f m away, sees the hero: %s, '%s'" % [npc.health.hp, npc.global_position.distance_to(hero.global_position), npc.brain.sees_target, _panel()])
	await _shoot(id + "_target")
	# Running away starts the fight over, with a fresh target
	npc.health.take_damage(50.0)
	_put_hero(spot + Vector3(300, 0, 0))
	await _wait(0.6)
	if hunt._npc != null:
		failures.append(id + ": the target did not leave when the hero did")
	_put_hero(spot + Vector3(20, 0, 0))
	await _wait(0.6)
	# Their guards' stray bolts can already have grazed them, so only the 50 from before must be gone
	if hunt._npc == null or hunt._npc.health.hp <= float(t["hp"]) - 50.0:
		failures.append(id + ": the target did not come back fresh")
		return false
	hunt._npc.health.take_damage(99999.0)
	return true


func _put_hero(pos: Vector3) -> void:
	pos.y = maxf(pos.y, world._heat_sys._ground_height(pos.x, pos.z)) + 0.4
	hero.global_position = pos
	hero.velocity = Vector3.ZERO


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shoot(shot_name: String) -> void:
	if shots == "":
		return
	RenderingServer.render_loop_enabled = true
	for k in 4:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, shot_name])
	RenderingServer.render_loop_enabled = false
