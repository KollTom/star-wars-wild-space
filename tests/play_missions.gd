extends SceneTree

# Plays missions from accept to "ready to collect" in the real world scene, step by step, and fails when one gets stuck
# or an enemy falls through the floor. Run headless with --fixed-fps 60, mission ids after "--" (default: all).
# Track B operations go by template id. "shots=DIR" (with a window) also saves a picture of every step,
# "scenes=DIR" plays the camera scenes in full and saves a picture of every shot; otherwise they are skipped after a second.

const STEP_LIMIT_SEC: float = 60.0

var world: Node
var hero: Node3D
var dir: Node
var shots: String = ""
var scenes: String = ""
var scene_t: float = 0.0
var scene_shot: int = -1
var scenes_seen: int = 0
var scene_drawn: int = 0
var talking: bool = false  # dialogues stay open, the test answers them
var lose_prize: bool = false  # argument "lose_prize": the hacked cruiser is destroyed under the hero
var failures: PackedStringArray = PackedStringArray()
var cam: Camera3D


func _initialize() -> void:
	var catalog := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var ids := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a == "lose_prize":
			lose_prize = true
		elif a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
		elif a.begins_with("scenes="):
			scenes = a.trim_prefix("scenes=")
		else:
			ids.append(a)
	if ids.is_empty():
		ids = PackedStringArray(catalog.TRACK_A_ORDER)
		ids.append("q_lost_calf")
		for t in catalog.TRACK_B_TEMPLATES:
			ids.append(str(t["template_id"]))
	await process_frame
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	dir = world._mission_dir
	hero.stats.seen_intro_cutscene = true
	await _wait(1.0)
	if scenes != "":
		RenderingServer.render_loop_enabled = false
	if shots != "":
		cam = Camera3D.new()
		cam.cull_mask = 0b101
		cam.fov = 62.0
		cam.far = 60000.0
		root.add_child(cam)
		RenderingServer.render_loop_enabled = false  # drawing only around a picture is much faster without a GPU; needs --fixed-fps
	for id in ids:
		await _play(id, catalog)
	print("missions played: %d, scenes: %d, problems: %d" % [ids.size(), scenes_seen, failures.size()])
	for f in failures:
		print("PROBLEM ", f)
	quit(0 if failures.is_empty() else 1)


# The game captures the mouse; a test window must leave it to whoever is using the computer
func _process(delta: float) -> bool:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if world != null and world.get("_intro_cutscene") != null and world._intro_cutscene.is_playing():
		_watch_scene(delta)
	elif not talking and world != null and world.get("_hud") != null and world._hud.is_dialogue_open():
		world._hud._dialogue_box.close_dialogue()
	else:
		scene_t = 0.0
		scene_shot = -1
	return false


func _watch_scene(delta: float) -> void:
	var cut: CanvasLayer = world._intro_cutscene
	if scene_t == 0.0:
		scenes_seen += 1
	scene_t += delta
	if scenes == "":
		if scene_t > 1.0:
			cut.skip()
		return
	var i: int = cut.get_beat_index()
	var b: Dictionary = cut._shots[i]
	var part: float = (cut.get_elapsed() - float(b["start"])) / (float(b["end"]) - float(b["start"]))
	if i == scene_shot or str(b.get("caption", "")) == "":
		return
	if part < 0.6:
		return
	RenderingServer.render_loop_enabled = true
	scene_drawn += 1
	if scene_drawn > 5:
		scene_drawn = 0
		scene_shot = i
		root.get_texture().get_image().save_png("%s/scene_%s_%d_%d.png" % [scenes, str(hero.stats.active_missions[0]["mission_id"]), scenes_seen, i])
		RenderingServer.render_loop_enabled = false


func _play(id: String, catalog: GDScript) -> void:
	if id == "q_lost_calf":
		await _play_lost_calf()
		return
	hero.stats.active_missions.clear()
	hero.stats.completed_missions.clear()
	var spec: Dictionary = catalog.get_track_a_spec(id)
	if spec.is_empty():
		for t in catalog.TRACK_B_TEMPLATES:
			if str(t["template_id"]) == id:
				spec = catalog.build_dynamic_op(t, 3, 1, 0, 0)
	spec["prereqs"] = []
	hero.stats.active_missions.append(world._mission_mgr._normalize_active_record(spec))
	var m: Dictionary = hero.stats.active_missions[0]
	var sc: Dictionary = dir_scenarios().get_for(m)
	if sc.has("space"):
		await _go_to_space(str(sc["space"]))
	else:
		await _go_to_planet(str(sc["planet"]))
	if id == "q_death_star" and (load("res://scripts/flight/unified_space_sector.gd").station_here or dir._observer().distance_to(dir._space_pos(sc)) < 6000.0):
		failures.append("the Death Star can be reached before it has arrived")
	var steps: Array = m["steps"]
	var defeated: bool = false
	for i in steps.size():
		var t: float = 0.0
		var shot: bool = false
		while int(steps[i]["progress"]) < int(steps[i]["target"]) and t < STEP_LIMIT_SEC * float(steps[i]["target"]):
			var def: Dictionary = sc["steps"][i]
			while world._intro_cutscene.is_playing():
				await process_frame
			hero.health.invulnerable = true
			if bool(def.get("prize", false)) and dir.docked != null and not dir._flying_prize:
				await _take_prize(id, _run(m))
			if def.has("type"):
				if str(def["type"]) == "foes" and not defeated and _run(m) != null and _run(m).live and _run(m).step == i:
					defeated = true
					await _lose_once(id, _run(m), steps[i])
					await _restart_once(id, m, i)
				_approach(sc, m, i, def)
				await _wait(0.5)
				t += 0.5
				_check_foes(id, i)
				if shots != "" and not shot and _content_ready(m, def):
					await _wait(1.0)
					shot = true
					await _shoot(id, i, def)
				await _act(m, steps[i], def)
			else:
				await _do_plain_step(steps[i])
				if id == "q_death_star":  # only now it is there
					await _wait(1.0)
					await _go_to_space("death_star")
			await _wait(0.4)
			t += 0.4
		if int(steps[i]["progress"]) < int(steps[i]["target"]):
			failures.append("%s step %d stuck at %d/%d: %s (%s)" % [id, i, steps[i]["progress"], steps[i]["target"], steps[i]["label"], _where(m)])
			break
		await _wait(0.4)
	if not bool(m.get("ready_to_claim", false)) and not "\n".join(failures).contains(id + " step"):
		failures.append(id + " finished all steps but is not ready to collect")
	print("%s: %s" % [id, "ok" if bool(m.get("ready_to_claim", false)) else "FAILED"])
	if dir.docked != null:
		if dir._docked_ship.receive_projectile_hit(80.0, dir._docked_ship.global_position)["effective_damage"] > 0.0:
			failures.append(id + ": stray shots wreck the waiting ship")
		world._enter_pilot_mode(dir._docked_ship)
		if world._controlled_ship != dir._docked_ship or dir._flying_prize:
			failures.append(id + ": the hero did not get back into their own ship")
	world._mission_mgr.complete_mission(hero.stats, str(m["mission_id"]), hero)
	await _wait(0.6)
	if not dir.runs.is_empty():
		failures.append(id + " left its site behind")
	if id == "q_ignis_mine":
		await _wait(3.0)
	if id == "q_canyon_gas":
		var hollis: Variant = dir._returned.get("Hollis Dray")
		if not is_instance_valid(hollis) or absf(hollis.get_child(0).global_position.y + 2.6) > 0.3:
			failures.append("Hollis is not on the overlook")
	if id == "q_ignis_mine" and not is_instance_valid(dir._returned.get("Tavi Brek")):
		failures.append("Tavi Brek is not back in Slag Harbor")


# A defeated hero comes back near the fight, with the progress kept
func _lose_once(id: String, run: RefCounted, step: Dictionary) -> void:
	var before: int = int(step["progress"])
	_put_hero(run.foes[0]["npc"].global_position + Vector3(2, 0, 2), false)
	hero.health.invulnerable = false
	hero.health.take_damage(99999.0)
	await _wait(5.0)
	var far: float = hero.global_position.distance_to((run.host.to_global(dir._step_def(run.sc, run.step)["respawn"]) if dir._step_def(run.sc, run.step).has("respawn") else dir._entry_pos(run)) if run.host != null else run.foes[0]["npc"].global_position)
	print("  defeated once, back %d m from the fight" % far)
	if hero.is_downed or far > (12.0 if run.host != null else 130.0) or int(step["progress"]) < before:
		failures.append("%s: after a defeat the hero is %d m away, downed %s" % [id, far, hero.is_downed])


# The hacked cruiser: take the helm, fly off, walk her deck somewhere else, take the helm again
func _take_prize(id: String, run: RefCounted) -> void:
	var host: Node3D = run.host
	for i in 2:
		_put_hero(dir._helm_pos(run) + host.global_basis.z * 1.2, false)
		await _wait(0.4)
		if not dir._near.has("helm"):
			failures.append("%s: no prompt at the helm, near is %s" % [id, dir._near])
			return
		dir.use_near()
		await _wait(0.4)
		if world._controlled_ship != host or world._player_mode != "pilot":
			failures.append(id + ": the helm does not steer the cruiser")
		if i == 1 and lose_prize:
			host.ship_destroyed.emit()
			await _wait(1.0)
			if dir._flying_prize or world._controlled_ship != dir._docked_ship and dir.docked != null:
				failures.append(id + ": losing the cruiser does not put the hero back in their own ship")
		if i == 1:
			return
		var before: Vector3 = host.global_position
		Input.action_press("move_forward")
		await _wait(5.0)
		Input.action_release("move_forward")
		print("  the cruiser flew %d m in 5 s, hull %d" % [before.distance_to(host.global_position), host.hull])
		if before.distance_to(host.global_position) < 150.0:
			failures.append(id + ": the cruiser hardly moves")
		if dir._docked_ship.global_position.distance_to(host.global_position) > 150.0:
			failures.append(id + ": the player's own ship was left behind")
		world._exit_seat_to_foot()
		await _wait(1.0)
		if world._player_mode != "foot" or host.to_local(hero.global_position).distance_to(Vector3(0, 5, -35)) > 4.0:
			failures.append("%s: the hero is not on the bridge but at %s" % [id, host.to_local(hero.global_position)])


# "Restart step" brings all enemies back, the old ones are gone and the steps before stay done
func _restart_once(id: String, m: Dictionary, i: int) -> void:
	var step: Dictionary = m["steps"][i]
	var before: Array = m["steps"].slice(0, i).map(func(s: Dictionary) -> int: return int(s["progress"]))
	while world._intro_cutscene.is_playing():
		await process_frame
	var old: Array = _run(m).foes.map(func(f: Dictionary) -> Node: return f["npc"])
	old[0].health.take_damage(9999.0)
	await _wait(0.5)
	if int(step["target"]) > 1 and int(step["progress"]) != 1:
		failures.append("%s: one enemy down but the step shows %d" % [id, step["progress"]])
	if _run(m).step != i:
		return
	dir.restart(str(m["mission_id"]), false)
	await _wait(1.5)
	_put_hero(dir.target_for(m)["pos"] + Vector3(3, 0, 3), _run(m).host == null)
	await _wait(1.0)
	var foes: Array = _run(m).foes
	if int(step["progress"]) != 0 or foes.size() < int(step["target"]) or old.any(func(n: Variant) -> bool: return is_instance_valid(n)):
		failures.append("%s: after a step restart there are %d enemies at %d/%d" % [id, foes.size(), step["progress"], step["target"]])
	if before != m["steps"].slice(0, i).map(func(s: Dictionary) -> int: return int(s["progress"])):
		failures.append(id + ": a step restart touched earlier steps")


# The mission a person gives in a conversation: asked, taken, given back, taken again, played and rewarded by answers only
func _play_lost_calf() -> void:
	var id := "q_lost_calf"
	var bad: int = failures.size()
	var st: RefCounted = hero.stats
	st.active_missions.clear()
	st.completed_missions = PackedStringArray(["q_first_blaster"])
	await _go_to_planet("kessara")
	var jorru: Node3D = null
	for n in get_nodes_in_group("force_pushable"):
		if n.get("display_name") == "Jorru":
			jorru = n
	talking = true
	await _talk_to(jorru)
	_answer("Goodbye.")  # no blaster yet, so no work
	if not st.active_missions.is_empty():
		failures.append(id + " is given to a hero without a blaster")
	st.completed_missions.append("q_grapple_rig")
	await _wait(2.5)
	if not jorru.has_node("WorkSign") or not jorru.get_node("WorkSign").visible:
		failures.append(id + ": no sign above Jorru")
	await _talk_to(jorru)
	await _shoot_hero("answers", Vector3(4, 2.2, 5))
	await _shoot_hero("camp", Vector3(-11, 5, -12))
	_answer("I don't have time for that.")
	await _wait(0.2)
	world._hud._dialogue_box.close_dialogue()
	await _talk_to(jorru)
	_answer("I will help.")
	await _wait(0.6)
	world._hud._dialogue_box.close_dialogue()
	await _talk_to(jorru)
	_answer("Find somebody else.")
	await _wait(0.6)
	world._hud._dialogue_box.close_dialogue()
	if not st.active_missions.is_empty() or dir._nila != null:
		failures.append(id + " cannot be given back")
	await _talk_to(jorru)
	_answer("I will help.")
	await _wait(0.6)
	world._hud._dialogue_box.close_dialogue()
	talking = false
	if st.active_missions.is_empty():
		failures.append(id + " was not taken")
		return
	var m: Dictionary = st.active_missions[0]
	_put_hero(dir.target_for(m)["pos"] + Vector3(0, 0, 40))
	await _wait(2.0)
	while world._intro_cutscene.is_playing():
		await process_frame
	var run: RefCounted = _run(m)
	hero.health.invulnerable = true
	_put_hero(dir._nila.calf().global_position + Vector3(0, 0, 16))
	await _wait(3.0)
	await _shoot_hero("pack", Vector3(6, 4, 9))
	if m["steps"][0]["progress"] != 0 or run.pack.living().size() != 3:
		failures.append(id + ": the pack gives up by itself")
	var bitten: Node = run.pack.members[0]
	bitten.health.take_damage(bitten.health.max_hp * 0.7)
	await _until(func() -> bool: return m["steps"][0]["progress"] == 1, 20.0)
	if run.pack != null and m["steps"][0]["progress"] == 0:
		failures.append(id + ": a badly hurt massiff does not end the fight")
	print("  pack fled: %s, state %d, fear %.2f" % [m["steps"][0]["progress"] == 1, run.pack.state if run.pack != null else -1, run.pack.fear if run.pack != null else -1.0])
	while m["steps"][0]["progress"] == 0 and not run.pack.living().is_empty():
		run.pack.living()[0].health.take_damage(9999.0)
		await _wait(0.5)
	await _wait(0.5)
	_put_hero(dir._nila.calf().global_position + Vector3(0, 0, 1.6))
	await _wait(0.6)
	await _shoot_hero("calm", Vector3(5, 2.5, 5))
	dir.use_near()
	await _wait(0.6)
	var camp: Vector3 = jorru.global_position
	var t: float = 0.0
	var gap: float = 0.0
	while m["steps"][2]["progress"] == 0 and t < 120.0:
		var to: Vector3 = camp - hero.global_position
		to.y = 0.0
		if to.length() > 6.0:
			hero.global_position += to.normalized() * 1.0  # five metres a second, the pace of a walking hero
			hero.global_position.y = dir._ground(hero.global_position.x, hero.global_position.z) + 0.3
		await _wait(0.2)
		t += 0.2
		gap = maxf(gap, dir._nila.calf().dist_to(hero.global_position))
		if int(t * 5.0) == 100:
			await _shoot_hero("lead", Vector3(6, 4, -9))
	print("  led home in %d s, she was at most %d m behind" % [t, gap])
	await _until(func() -> bool: return world._intro_cutscene.is_playing(), 15.0)  # the reunion, after Jorru's radio call
	while world._intro_cutscene.is_playing():
		await process_frame
	talking = true
	await _wait(1.0)
	await _talk_to(jorru)
	await _shoot_hero("home", Vector3(4, 2.2, 5))
	_answer("Take care of her.")
	await _wait(1.0)
	if not st.completed_missions.has(id) or not st.active_missions.is_empty():
		failures.append("%s is not finished: %s" % [id, m["steps"]])
	var herd: RefCounted = dir._animals().herd_of("jorru")
	if dir._nila != null or not herd.trusts_player or herd.members.size() != 5:
		failures.append("%s: Nila is not part of the herd, %d animals" % [id, herd.members.size()])
	await _talk_to(jorru)
	_answer("How is she?")
	await _wait(0.2)
	world._hud._dialogue_box.close_dialogue()
	talking = false
	print("%s: %s" % [id, "ok" if failures.size() == bad else "FAILED"])


func _until(done: Callable, limit: float) -> void:
	while limit > 0.0 and not done.call():
		await _wait(0.2)
		limit -= 0.2


func _talk_to(npc: Node3D) -> void:
	_put_hero(npc.to_global(Vector3(0, 0, -1.7)), false)
	hero.look_at(Vector3(npc.global_position.x, hero.global_position.y, npc.global_position.z))
	await _wait(0.5)
	if world._ship_station_near != "npc_talk" and world._near_npc_talk != npc:
		failures.append("no prompt to talk to %s" % npc.display_name)
		return
	_start_talk(npc)
	var box: Control = world._hud._dialogue_box
	for i in 12:  # Space again and again must not pick an answer
		box.advance()
		await _wait(0.1)


func _start_talk(npc: Node3D) -> void:
	load("res://scripts/npcs/npc_dialogue.gd").converse(npc.display_name, npc.npc_role_title, npc.dialogue_lines, world)


func _answer(text: String) -> void:
	var box: Control = world._hud._dialogue_box
	var i: int = box._answers.find(text)
	if i < 0 or box._answer_box.get_child_count() != box._answers.size():
		failures.append("no answer '%s' in %s" % [text, box._answers])
		return
	box.pick(i)


func _shoot_hero(tag: String, back: Vector3) -> void:
	if shots == "":
		return
	cam.global_position = hero.global_position + back
	cam.look_at(hero.global_position + Vector3.UP * 1.2)
	cam.current = true
	RenderingServer.render_loop_enabled = true
	for k in 8:
		await process_frame
	root.get_texture().get_image().save_png("%s/calf_%s.png" % [shots, tag])
	RenderingServer.render_loop_enabled = false


func _run(m: Dictionary) -> RefCounted:
	return dir.runs.get(str(m["mission_id"]))


func _content_ready(m: Dictionary, def: Dictionary) -> bool:
	var run: RefCounted = _run(m)
	return run != null and run.live and (str(def["type"]) != "defend" or run.wave_on)


func _do_plain_step(s: Dictionary) -> void:
	var p := {}
	match str(s["kind"]):
		"npc_talk":
			p = {"npc": s["match_npc"][0]}
		"gather":
			p = {"item": s["match_item"][0]}
		"craft":
			p = {"template_id": s["match_template"]}
		"planet_visit":
			p = {"planet": s["match_planet"]}
		"meditate":
			p = {"planet": s["match_planet"]}
			_put_hero(_shrine() + Vector3(0, 0, 3.0))
			await _wait(0.5)
			var at: Vector3 = hero.global_position
			var seen: Array = [false]
			if not dir.meditate(str(s["match_planet"]), func() -> void: seen[0] = true):
				failures.append("the meditation shows no vision")
			while world._intro_cutscene.is_playing():
				await process_frame
			await _wait(0.5)
			if not seen[0] or hero.studio_open or hero.global_position.distance_to(at) > 0.5 or not hero.is_physics_processing():
				failures.append("the hero does not get back to normal after the vision")
		"slice_target":
			p = {"target_id": s["match_target"]}
	world._mission_mgr.record_event(hero.stats, str(s["kind"]), p, hero)


func _shrine() -> Vector3:
	for s in get_nodes_in_group("force_shrines"):
		if s.is_visible_in_tree():
			return s.global_position
	failures.append("no shrine found")
	return Vector3.ZERO


# Moves the hero or the ship to where the step happens
func _approach(sc: Dictionary, m: Dictionary, i: int, def: Dictionary) -> void:
	var run: RefCounted = _run(m)
	if run == null or run.step != i or (not run.live and not sc.has("space")):
		if not sc.has("space"):
			_put_hero(dir.target_for(m)["pos"] + Vector3(6, 0, 6))
		return
	var ship: Node3D = world._controlled_ship
	match str(def["type"]):
		"ties", "collect", "uplink":
			if world._controlled_ship == run.host:
				return
			ship.global_position = run.root.global_position + (def["pos"] if def.has("pos") else def["spots"][1]) + Vector3(0, 0, 160 if str(def["type"]) == "ties" else 60)
			ship.velocity = Vector3.ZERO
			if str(def["type"]) == "collect":
				for p in run.points:
					if not p["done"]:
						ship.global_position = p["node"].global_position + Vector3(0, 0, 20)
		"dock":
			ship.global_position = dir._entry_pos(run) + run.host.global_basis * Vector3(0, 12, 110)
			ship.velocity = Vector3.ZERO
		"race":
			if world._player_mode != "vehicle":
				world._enter_speeder_mode()
			else:
				world._active_speeder.global_position = run.marker.global_position
		"escape":
			pass
		"infiltrate":
			if not dir.station.open_ways.is_empty():
				return
			_put_hero(run.host.to_global(Vector3(-20.0, 0.3, -15.0)), false)
		"steer":
			if not dir.station.at_helm:
				_put_hero(run.host.to_global(Vector3(1.6, 5.8, -114.4)), false)
		"defend":
			_put_hero(dir._frame(run).to_global(dir._local(run, def["pos"])), dir._frame(run) == run.root)
		"flee":
			_put_hero(run.root.to_global(dir._local(run, def["pos"] + Vector3(0, 0, float(def["dist"]) + 4.0), str(def.get("at", "")))))
		"surge":
			if is_instance_valid(run.marker) and world._canyon_gas.rise > 3.0:
				_put_hero(run.marker.global_position)
			elif not is_instance_valid(run.marker):
				_put_hero(run.root.to_global(dir._local(run, Vector3(8, 0, 6))))
		"use", "slice", "ride", "song", "valves":
			if run.sailed >= 0.0:
				return
			var p: Dictionary = dir._first_open(run)
			if str(def["type"]) == "song" and run.sing < 0 and not run.song.is_empty():
				p = run.points[run.song[run.heard]]
			if not p.is_empty():
				var n: Node3D = p["node"]
				_put_hero(n.to_global(Vector3(0, 0, 1.6 / n.scale.x)), run.host == null and not sc.has("floor"))
		"foes", "boss", "reach":
			var at: Vector3 = dir._frame(run).to_global(dir._local(run, def["pos"] if def.has("pos") else def["spots"][0], str(def.get("at", ""))))
			_put_hero(at + Vector3(0, 0.3, 3.0 if str(def["type"]) == "foes" else minf(14.0, float(def.get("radius", 14.0)) - 2.0)), run.host == null and not sc.has("floor"))


func _act(m: Dictionary, step: Dictionary, def: Dictionary) -> void:
	var run: RefCounted = _run(m)
	if run == null or not run.live:
		return
	match str(def["type"]):
		"ties":
			for t in run.ties:
				if is_instance_valid(t) and not t.is_dead:
					t.apply_damage(9999.0)
					break
		"dock":
			world._exit_seat_to_foot()
		"use", "ride":
			if world._ship_station_near == "mission_use" and run.sailed < 0.0:
				dir.use_near()
				if str(def["type"]) == "ride":
					await _ride(m, step, run)
		"valves":
			if world._ship_station_near == "air_post":
				world._canyon_gas.use()
		"song":
			if world._ship_station_near == "mission_use" and dir._near["point"] == run.points[run.song[run.heard]]:
				if not run.points[0].has("missed"):  # one wrong touch: the song starts over
					run.points[0]["missed"] = true
					dir._touch_crystal(run, run.points[(run.song[0] + 1) % run.points.size()])
					if run.sing != 0:
						failures.append("a wrong crystal does not start the song again")
					return
				dir.use_near()
		"slice":
			if world._ship_station_near != "mission_use":
				return
			dir.use_near()
			if not world._slicing_ui.visible or str(world._slicing_ui._selected_target.get("target_id", "")) != str(step["match_target"]):
				failures.append("%s: the slicing console offers the wrong target" % step["label"])
			world._close_m5_modals()
			root.get_node("HolonetNet").broadcast_slice_success(str(step["match_target"]), "", "")
		"foes", "defend":
			for n in run.spawned:
				if is_instance_valid(n) and "_landing" in n and absf(n._landing.y - hero.global_position.y) > 4.0:
					failures.append("%s: the skiff lands %.0f m below the place to defend" % [step["label"], hero.global_position.y - n._landing.y])
			# The blue beam stays off while a whole group is close, and marks the last ones
			var left: int = dir._alive_foes(run).size()
			var foe: Node3D = dir._nearest_foe(run)
			if foe != null and not run.sc.has("space") and bool(dir.target_for(m)["group"]) != (left > 2 and foe.global_position.distance_to(dir._observer()) < 80.0):
				failures.append("%s: the beam is wrong with %d enemies left" % [step["label"], left])
			for f in run.foes:
				if is_instance_valid(f["npc"]) and not f["dead"] and f["npc"].is_physics_processing():
					f["npc"].health.take_damage(9999.0)
		"boss":
			if run.boss.is_fighting():
				run.boss.health.take_damage(700.0)
		"escape":
			if run.mid == "q_death_star" and dir.docked == run and not _vader_seen:
				await _meet_vader(run)
			if run.timer > 0.0 and dir.docked == run:
				world._enter_pilot_mode(dir._docked_ship)
			elif dir.docked == null:
				if is_instance_valid(run.host) and not _vader_seen and str(run.mid) == "q_death_star":
					failures.append("Vader did not come after the hero")
				world._controlled_ship.global_position = run.host.global_position + Vector3(0, 300, float(def["dist"]))
		"infiltrate":
			if dir.station.open_ways.is_empty():
				if world._ship_station_near != "mission_use":
					failures.append("no prompt at the air pipe")
				dir.use_near()
			else:
				await _crawl(run, step)
		"steer":
			if not dir.station.at_helm:
				if world._ship_station_near == "mission_use":
					dir.use_near()
				return
			await _steer(run, step)


var _vader_seen: bool = false


# On hands and knees through the air pipe with the real controls
func _crawl(run: RefCounted, step: Dictionary) -> void:
	var way: Array = [Vector3(-27, 0, -15), Vector3(-27, 0, -66), Vector3(-27, 5, -99), Vector3(-27, 5, -105), Vector3(-17, 5, -105)]
	Input.action_press("crouch")
	Input.action_press("move_forward")
	var t: float = 0.0
	for i in way.size():
		while t < 90.0:
			var to: Vector3 = way[i] - run.host.to_local(hero.global_position)
			to.y = 0.0
			if to.length() < 0.5 or (i < way.size() - 1 and to.length() < 0.7):
				break
			hero._yaw = atan2(-to.x, -to.z)
			await physics_frame
			t += 1.0 / 60.0
	Input.action_release("move_forward")
	Input.action_release("crouch")
	await _wait(0.5)
	print("  crawled through the pipe in %d s, now at %s" % [t, run.host.to_local(hero.global_position)])
	if int(step["progress"]) == 0:
		failures.append("the air pipe does not lead to the overbridge, the hero is at %s" % run.host.to_local(hero.global_position))
		hero.global_position = run.host.to_global(Vector3(0, 5.5, -104))


# Keeps the needle in the green ring as a player would
func _steer(run: RefCounted, step: Dictionary) -> void:
	var t: float = 0.0
	var before: int = int(step["progress"])
	var green: float = 0.0
	while int(step["progress"]) == before and t < 40.0 and dir.station.at_helm:
		var want: Vector2 = -dir.station.needle * 3.0 - dir.station._needle_v * 1.5
		for a: Array in [["move_right", want.x], ["move_left", -want.x], ["move_back", want.y], ["move_forward", -want.y]]:
			if a[1] > 0.05:
				Input.action_press(a[0], minf(a[1], 1.0))
			else:
				Input.action_release(a[0])
		for f in run.foes:
			if is_instance_valid(f["npc"]) and not f["dead"] and t > 4.0:
				f["npc"].health.take_damage(9999.0)
		await physics_frame
		t += 1.0 / 60.0
		green += 1.0 / 60.0 if dir.station.pace() == 1.0 else 0.0
	for a in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(a)
	print("  steered a tenth in %.0f s, %.0f%% of it green, station moved %d m, laser in %d s" % [t, 100.0 * green / t, world._unified_space.station_shift.length(), dir.station.laser_t])
	if dir.station.at_helm and (not hero.visible or hero.is_physics_processing()):
		failures.append("the hero does not sit at the helm")


# Stands in the hall until he comes, then runs for the ship with him behind
func _meet_vader(run: RefCounted) -> void:
	while world._intro_cutscene.is_playing():
		await process_frame
	_put_hero(run.host.to_global(Vector3(14, 0.3, -75)), false)
	await _wait(3.0)
	var vader: Node3D = dir.station._vader
	if not is_instance_valid(vader):
		return
	_vader_seen = true
	var from: float = vader.global_position.distance_to(hero.global_position)
	for p: Vector3 in [Vector3(-13, 0.3, -60), Vector3(-13, 0.3, -30), Vector3(-6, 0.3, 14)]:
		_put_hero(run.host.to_global(p), false)
		await _wait(9.0)
	print("  Vader was %d m away, followed to %s" % [from, run.host.to_local(vader.global_position)])
	if run.host.to_local(vader.global_position).z < -30.0:
		failures.append("Vader does not find the way, he is at %s" % run.host.to_local(vader.global_position))


# Falls off once, boards again and stays on deck until the other pier
func _ride(m: Dictionary, step: Dictionary, run: RefCounted) -> void:
	await _wait(2.0)
	if run.sailed < 5.0:
		failures.append("the barge does not leave: %s" % run.sailed)
	if run.barge.has_meta("fell"):
		await _wait(3.0)
		await _shoot_hero("barge", Vector3(9, 6, 14))
		return
	run.barge.set_meta("fell", true)
	hero.global_position += Vector3(0, 0, 30)
	await _wait(0.4)
	if run.sailed >= 0.0 or int(step["progress"]) > 0:
		failures.append("the barge sails on without the hero")


func _check_foes(id: String, i: int) -> void:
	for run in dir.runs.values():
		for f in run.foes:
			var n: Variant = f["npc"]
			if not is_instance_valid(n) or n.health_is_gone() or not n.is_physics_processing():
				continue
			var p: Vector3 = dir._frame(run).to_local(n.global_position)
			var low: float = -3.0 if run.host != null else minf(dir._ground(n.global_position.x, n.global_position.z), dir._local(run, Vector3.ZERO).y) - 1.5
			if p.y < low:
				failures.append("%s step %d: an enemy fell through the floor at %s" % [id, i, p])
				n.health.take_damage(9999.0)


func _put_hero(pos: Vector3, on_ground: bool = true) -> void:
	if world._player_mode == "vehicle":
		world._exit_speeder_mode()
	if on_ground:
		pos.y = maxf(pos.y, dir._ground(pos.x, pos.z)) + 0.4
	if hero.global_position.distance_to(pos) > 2.0:
		hero.global_position = pos
		hero.velocity = Vector3.ZERO


func _go_to_planet(planet: String) -> void:
	if world._player_mode == "pilot":
		world._controlled_ship.is_landed = true
		world._exit_seat_to_foot()
	hero.set_ship_gravity_frame(null)
	world._hero_aboard_ship = false
	world._boarded_ship = null
	hero.global_position = Vector3(0, 1.0, 7.5)
	await _wait(0.3)
	if world._current_system_planet != planet:
		world._current_system_planet = planet
		world._switch_active_planet_surface(planet)
	await _wait(0.3)


func _go_to_space(body: String) -> void:
	if world._player_mode != "pilot":
		world._enter_pilot_mode(world._pad_ship if world._pad_ship != null else world._active_ship)
	var ship: Node3D = world._controlled_ship
	ship.is_landed = false
	ship.global_position = Vector3(0, 2600, 0)
	await _wait(0.3)
	world._on_hyperspace_jump(body)
	await _wait(3.0)


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _shoot(id: String, i: int, def: Dictionary) -> void:
	var run: RefCounted = dir.runs.values()[0]
	var c: Vector3 = world._controlled_ship.global_position if world._player_mode == "pilot" else hero.global_position
	var back := Vector3(5.0, 3.4, 9.0)
	if world._player_mode == "pilot":
		c = run.root.global_position
		back = Vector3(90, 40, 190)
	elif run.host != null:
		back = run.host.global_basis * Vector3(-3.0, 2.0, 5.0)
	cam.global_position = c + back
	cam.look_at(c + Vector3.UP * 1.2)
	cam.current = true
	RenderingServer.render_loop_enabled = true
	for k in 8:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [shots, id, i, str(def["type"])])
	RenderingServer.render_loop_enabled = false


func dir_scenarios() -> GDScript:
	return load("res://scripts/missions/mission_scenarios.gd") as GDScript


# Where the hero is compared with the thing they should use, for the failure message
func _where(m: Dictionary) -> String:
	var run: RefCounted = _run(m)
	if run == null:
		return "site not built; %s, in space %s, planet %s, %.0f m from the place" % [world._player_mode, world._in_orbit_view, world._current_system_planet, dir._observer().distance_to(dir._space_pos(dir_scenarios().get_for(m))) if dir_scenarios().get_for(m).has("space") else -1.0]
	var p: Dictionary = dir._first_open(run)
	var frame: Node3D = dir._frame(run)
	return "studio_open %s, mode %s, modal %s, prompt '%s', hero at %s, target at %s, live %s" % [hero.studio_open, world._player_mode, world._modal_backdrop.visible, world._ship_station_near, frame.to_local(hero.global_position), frame.to_local(p["node"].global_position) if not p.is_empty() else Vector3.ZERO, run.live]
