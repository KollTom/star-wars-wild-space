extends "res://tests/play_canyon.gd"

# The gas filter, the miners' air posts and the climbing gas of "One Seat Left".
#   godot --headless --fixed-fps 60 --path . -s tests/play_gas_filter.gd

var it: Node  # the world's CanyonGas


func wear(filter: bool) -> void:
	var catalog: GDScript = load("res://scripts/studio/modular_catalog.gd")
	var parts := {"filter": "gas_filter"} if filter else {}
	hero._on_modular_loadout_applied("helmet", {"category": "helmet", "template_id": "scout_visor", "name": "Scout", "parts": parts}, catalog.compute_loadout_stats("helmet", "scout_visor", parts, 3))


func _run() -> void:
	await load_world()
	it = world._canyon_gas
	for n in get_nodes_in_group("combat_enemies"):
		n.process_mode = Node.PROCESS_MODE_DISABLED

	print("filter")
	wear(false)
	await drop(FLOOR[0])
	await wait(3.0)
	ok(hero.health.hp < hero.health.max_hp * 0.95 and not world._hud._filter_row.visible, "without it the gas hurts, and there is no gauge")
	wear(true)
	await drop(FLOOR[0])
	await wait(30.0)
	ok(hero.health.hp == hero.health.max_hp, "with it no damage in 30 s")
	ok(absf(it.air * it.FILTER_SEC - 150.0) < 3.0, "%.0f s are left" % (it.air * it.FILTER_SEC))
	ok(world._hud._filter_row.visible and world._hud._filter_lbl.text.begins_with("2:"), "the gauge says " + world._hud._filter_lbl.text)
	it.air = 0.01
	await wait(3.0)
	ok(it.air == 0.0 and hero.health.hp < hero.health.max_hp, "a full filter lets the poison through")
	hero.stats.completed_missions.append("q_canyon_gas")
	ok(it.filter_seconds() == 300.0, "five minutes with Hollis's mesh")
	hero.stats.completed_missions.erase("q_canyon_gas")
	hero.health.reset()
	hero.global_position = Vector3(-6, 0.3, 19)
	await wait(50.0)
	ok(it.air == 1.0 and not world._hud._filter_row.visible, "clean again after a while in town, the gauge is gone")

	print("air posts")
	for i in it.posts.size():
		var post: Node3D = it.posts[i]
		await drop(Vector2(post.global_position.x, post.global_position.z) + Vector2(2.4, 0).rotated(-post.rotation.y + PI * 0.5))
		var foot: float = hero.global_position.y - post.global_position.y
		ok(absf(foot) < 1.2, "post %d stands on the ground (%.1f m)" % [i + 1, foot])
		var inside: Dictionary = ray(hero.global_position + Vector3.UP, post.global_position + Vector3.UP)
		ok(not inside.is_empty() and post.is_ancestor_of(inside["collider"]), "and is solid")
		it.air = 0.2
		await wait(0.3)
		ok(world._ship_station_near == "air_post", "E opens it")
		it.use()
		await wait(7.0)
		ok(it.is_open(i) and it.air == 1.0, "the air there cleans the filter")
	wear(false)
	hero.health.reset()
	await wait(3.0)
	ok(hero.health.hp == hero.health.max_hp, "whoever has no helmet can breathe beside it too")
	await wait(75.0)
	ok(not it.is_open(3), "it closes again")

	print("the gas climbs")
	wear(true)
	for way: String in ["climbing", "grapple", "jetpack"]:
		hero.equipped_gadgets = PackedStringArray(["jetpack"] if way == "jetpack" else [])
		it.air = 1.0
		await drop(Vector2(27, -207))
		it.surge()
		var start: int = Engine.get_physics_frames()
		var left: float = await escape(way, -9.0)
		print("       %s: %s after %.0f s, at %s, gas at %.0f, filter %.0f %%" % [way, "out with %.0f health" % left if left > 0.0 else "dead or stuck", (Engine.get_physics_frames() - start) / 60.0, hero.global_position.round(), gas.TOP + gas.rise, it.air * 100.0])
		ok(left > 0.0 or way == "climbing", way + " gets out")
		if way == "climbing":
			while it._surge_t < 40.0 and it.is_surging():
				await physics_frame
			ok(gas.holds(Vector3(40, -12, 20)) and not gas.holds(Vector3(40, -8, 20)), "it stands 24 m higher")
		while it.is_surging():
			await physics_frame
		ok(gas.rise == 0.0, "and sinks back")
		if hero.is_downed:
			await wait(4.5)
	print("FAILED %d" % failed if failed > 0 else "all passed")
	quit(int(failed > 0))
