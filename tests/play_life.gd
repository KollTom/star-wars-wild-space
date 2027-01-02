extends SceneTree

# Lives through a whole day with the people of every place and checks that they get everywhere, touch the ground, stay out of
# walls and each other, and that heroes can stop, talk to and push them.
#   godot --headless --fixed-fps 60 --path . -s tests/play_life.gd                  (everything)
#   godot --headless --fixed-fps 60 --path . -s tests/play_life.gd -- plans day     (some)

const ALL := ["plans", "day", "walk", "talk", "push", "hunt", "far"]

var world: Node3D
var hero: CharacterBody3D
var failed := 0
var passed := 0


func _init() -> void:
	call_deferred("_run")


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
	print("  ok   " if cond else "  FAIL ", what)


func _run() -> void:
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world.get("_hero")
	hero.set_physics_process(false)
	await wait(1.5)  # until every solid thing is in its place
	var todo: Array = Array(OS.get_cmdline_user_args())
	if todo.is_empty():
		todo = ALL
	for t: String in todo:
		print(t)
		await call("play_" + t)
	print("Life: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func life(id: String) -> Node:
	for l: Node in get_nodes_in_group("daily_life"):
		if l.place == id:
			return l
	return null


func wait(sec: float, each: Callable = Callable()) -> void:
	var life: GDScript = load("res://scripts/npcs/daily_life.gd")
	var from: float = life.now()
	for i in int(sec * 60.0):
		await physics_frame
		life.clock_shift = from + (i + 1) / 60.0 - Time.get_unix_time_from_system()  # game time, not the time on the wall
		if each.is_valid():
			each.call()


# Sets the clock so that it is that second of that day
func set_time(day: int, sec: float) -> void:
	load("res://scripts/npcs/daily_life.gd").clock_shift = day * DayPlan.LENGTH + sec - Time.get_unix_time_from_system()


func play_plans() -> void:
	for id: String in LifePlaces.ids():
		var data: Dictionary = LifePlaces.get_place(id)
		ok(str(DayPlan.new(id, data, LifeWays.of(id), 7).days) == str(DayPlan.new(id, data, LifeWays.of(id), 7).days), "%s: the same day is the same for everybody" % id)
		var gaps := 0
		var clash := 0
		var dull: Array = []
		var alone := 0
		var load_lost := 0
		for day in 12:
			var plan := DayPlan.new(id, data, LifeWays.of(id), day)
			var used: Dictionary = {}
			for i in plan.days.size():
				var t := 0.0
				var acts: Dictionary = {}
				for p: Dictionary in plan.days[i]:
					gaps += int(absf(p["from"] - t) > 0.01 or p["to"] < p["from"])
					t = p["to"]
					if p["act"] == "walk":
						gaps += int(DayPlan.length_of(p["way"]) / p.get("pace", DayPlan.PACE) > p["to"] - p["from"] + 0.1)
						continue
					acts[str(p["step"])] = true
					var seat: String = str((p["at"] as Vector3).snapped(Vector3.ONE * 0.1))
					for b: Array in used.get(seat, []):
						clash += int(b[2] != i and p["from"] < b[1] and p["to"] > b[0])
					used.get_or_add(seat, []).append([p["from"], p["to"], i])
				gaps += int(absf(t - DayPlan.LENGTH) > 0.01)
				if acts.size() < 2:
					dull.append(data["people"][i][0])
		ok(gaps == 0, "%s: nobody has a gap in the day or too little time for a way (%d)" % [id, gaps])
		ok(clash == 0, "%s: nobody takes a place somebody else has (%d)" % [id, clash])
		ok(dull.is_empty(), "%s: everybody gets about %s" % [id, dull])


func play_day() -> void:
	var by_planet: Dictionary = {}
	for id: String in LifePlaces.ids():
		by_planet.get_or_add(LifePlaces.get_place(id)["planet"], []).append(id)
	for planet: String in by_planet:
		if planet != "kessara":
			world._switch_active_planet_surface(planet)
			await wait(0.5)
		for id: String in by_planet[planet]:
			await _day_of(life(id))
	world._switch_active_planet_surface("kessara")
	await wait(0.3)


func _day_of(l: Node) -> void:
	l.set_physics_process(false)
	var space := world.get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.2
	shape.shape.height = 1.2
	shape.collision_mask = 1
	var walls: Dictionary = {}
	var floats: Dictionary = {}
	var close: Dictionary = {}
	var jumps: Dictionary = {}
	var share: Dictionary = {}
	var last: Dictionary = {}
	var n := 0
	for sec in range(2, int(DayPlan.LENGTH), 3):
		set_time(20, sec)
		l._new_day()
		for i in l.people.size():
			var p: Dictionary = l.people[i]
			var npc: CharacterBody3D = p["npc"]
			l._live(i, 0.0, true)
			n += 1
			var act: String = p["act"]
			share[act] = share.get(act, 0) + 1
			var at: Vector3 = npc.global_position
			if last.has(i) and Vector2(at.x - last[i].x, at.z - last[i].z).length() > 3.0 * 1.3 + 1.0:
				jumps[npc.display_name] = npc.position
			last[i] = at
			if not act.begins_with("sit") and act != "sleep":
				shape.transform = Transform3D(Basis(), at + Vector3.UP * 1.05)
				if not space.intersect_shape(shape, 1).is_empty():
					walls["%s %s %s" % [npc.display_name, act, npc.position.snapped(Vector3.ONE * 0.5)]] = true
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 1.5, 1))
			if not act.begins_with("sit") and act != "sleep" and (hit.is_empty() or absf(hit["position"].y - at.y) > (0.36 if _on_stairs(space, at) else 0.16)):
				floats["%s %s %s off %.2f" % [npc.display_name, act, npc.position.snapped(Vector3.ONE * 0.5), at.y - hit.get("position", Vector3.ZERO).y]] = true
			for k in i:
				if at.distance_to((l.people[k]["npc"] as Node3D).global_position) < 0.4 and act != "walk" and l.people[k]["act"] != "walk":
					close["%s/%s" % [npc.display_name, l.people[k]["npc"].display_name]] = npc.position
	for what: Array in [[walls, "stays out of walls"], [floats, "has the ground under the feet"], [close, "keeps a distance"], [jumps, "walks, never jumps"]]:
		ok(what[0].size() <= (n / 400 if what[0] != jumps else 0), "%s: everybody %s (%d) %s" % [l.place, what[1], what[0].size(), str(what[0].keys().slice(0, 12)) if not what[0].is_empty() else ""])
	var text := ""
	for a: String in share:
		text += "%s %d%%, " % [a, roundi(100.0 * share[a] / n)]
	print("       ", text)
	l.set_physics_process(true)


func _somebody_walking(l: Node) -> int:
	for sec in range(60, 1000, 5):
		set_time(3, sec)
		l._new_day()
		for i in l.people.size():
			l._live(i, 0.0, true)
		for i in l.people.size():
			var p: Dictionary = l.people[i]
			var piece: Dictionary = p["plan"][p["piece"]]
			if p["act"] == "walk" and piece["to"] - sec > 14.0 and sec - piece["from"] > 2.0 and p["npc"].can_talk:
				return i
	return -1


func play_walk() -> void:
	var l: Node = life("mos_vespera")
	var i: int = _somebody_walking(l)
	var npc: CharacterBody3D = l.people[i]["npc"]
	hero.global_position = npc.global_position + Vector3(6.0, 0.3, 6.0)
	hero.velocity = Vector3(3.0, 0.0, 0.0)
	var from: Vector3 = npc.global_position
	var slides := [0.0]
	var was := [from]
	await wait(5.0, func() -> void:
		slides[0] = maxf(slides[0], was[0].distance_to(npc.global_position))
		was[0] = npc.global_position)
	ok(from.distance_to(npc.global_position) > 3.0, "%s walked %.1f m in 5 s" % [npc.display_name, from.distance_to(npc.global_position)])
	ok(slides[0] < 0.06, "and never faster than people walk (%.3f m in a frame)" % slides[0])


func play_talk() -> void:
	var l: Node = life("mos_vespera")
	var i: int = _somebody_walking(l)
	var npc: CharacterBody3D = l.people[i]["npc"]
	hero.velocity = Vector3.ZERO
	hero.global_position = npc.global_position - npc.global_basis.z * 1.6
	var at: Vector3 = npc.global_position
	await wait(2.0)
	ok(at.distance_to(npc.global_position) < 0.5, "%s stops for a hero who stands in front (%.2f m)" % [npc.display_name, at.distance_to(npc.global_position)])
	npc.start_interaction(hero.global_position)
	await wait(2.0)
	ok(l.people[i]["act"] in ["talk", "sit_talk"], "and talks (%s)" % l.people[i]["act"])
	var to_hero: Vector3 = (hero.global_position - npc.global_position).normalized()
	ok((-npc.global_basis.z).dot(to_hero) > 0.9, "and looks at the hero")
	ok(l.people[i]["late"] > 3.0, "that made them %.1f s late" % l.people[i]["late"])
	hero.global_position += Vector3(30.0, 20.0, 30.0)
	await wait(20.0)
	ok(l.people[i]["late"] < 0.5, "20 s later they have caught up (%.1f s late)" % l.people[i]["late"])


func play_push() -> void:
	var l: Node = life("mos_vespera")
	var i: int = _somebody_walking(l)
	var npc: CharacterBody3D = l.people[i]["npc"]
	hero.global_position = npc.global_position + Vector3(8.0, 1.0, 8.0)
	await wait(0.2)
	var at: Vector3 = npc.global_position
	npc.apply_combat_knockback(Vector3(9.0, 2.0, 0.0))
	await wait(0.8)
	ok(at.distance_to(npc.global_position) > 0.8, "the Force pushes %s (%.1f m)" % [npc.display_name, at.distance_to(npc.global_position)])
	await wait(9.0)
	ok((l.people[i]["push"] as Vector3).length() < 0.05 and l.leads(npc), "then they go back to what they did")


# Goes along on hunts, one for each kind of animal, and watches what becomes of it
func play_hunt() -> void:
	for want: Array in [["longsled", "scurrier"], ["ridgefire", "massiff"]]:
		var l: Node = life(want[0])
		var day := 0
		while DayPlan.new(want[0], l._data, l._ways, day).hunt["kind"] != want[1]:
			day += 1
		var h: Dictionary = DayPlan.new(want[0], l._data, l._ways, day).hunt
		set_time(day, h["shot"] - 75.0)
		l._new_day()
		hero.visible = true
		hero.global_position = l._home.to_global(l._hunt._at) + Vector3(38.0, 12.0, 10.0)
		var g: RefCounted = null
		var alive := 0
		await wait(10.0)
		g = l._hunt._animals()
		ok(g != null and g.awake, "%s: the %ss are awake" % want)
		alive = g.living().size()
		var near := [INF]
		await wait(63.0)
		if g.quarry != null:
			near[0] = g.quarry.dist_to(l._hunt._global(g))
		ok(near[0] < l._hunt.REACH, "%s: one of them grazes where the hunters wait (%.1f m)" % [want[0], near[0]])
		var two: Array = h["two"]
		ok(l.people[two[0]]["act"] == "kneel_aim" and l.people[two[1]]["act"] == "kneel_aim", "%s: both hunters kneel and aim" % want[0])
		await wait(4.0)
		ok(l._hunt.caught and g.living().size() == alive - 1, "%s: it falls, the others live (%d of %d)" % [want[0], g.living().size(), alive])
		await wait(h["lifted"] - h["shot"] + 1.0)
		ok(l._hunt.caught and g.members.filter(func(c: Node) -> bool: return c.is_dead and c.visible).is_empty(), "%s: they pick it up" % want[0])
		ok(("carry_walk" in l.people[two[0]]["act"]) if want[1] == "scurrier" else (l.people[two[0]]["act"] == "pole_walk" and l._hunt._pole.visible), "%s: and carry it home (%s)" % [want[0], l.people[two[0]]["act"]])
		set_time(day, h["back"] + 8.0)
		hero.global_position = l._home.global_position + Vector3(8.0, 5.0, 8.0)
		await wait(1.0)
		ok(l._home.get_node("meat_spit").visible, "%s: then it hangs over the fire" % want[0])
		set_time(day, h["back"] + 75.0 + 75.0)
		await wait(0.5)
		var eaters: int = l.people.filter(func(p: Dictionary) -> bool: return p["act"] == "sit_eat").size()
		ok(eaters >= 2, "%s: and %d people eat together" % [want[0], eaters])
	# Nothing there: the heroes chased everything away
	var l: Node = life("longsled")
	l._hunt.caught = true
	var h: Dictionary = l._hunt._hunt
	set_time(l._day, h["shot"] - 3.0)
	hero.global_position = l._home.to_global(l._hunt._at) + Vector3(38.0, 12.0, 10.0)
	await wait(0.5)
	var g: RefCounted = l._hunt._animals()
	g.hear(g.home, true)
	for c: Node in g.members:
		c.hidden = true
	await wait(6.0)
	ok(not l._hunt.caught, "the animals hide: no shot")
	set_time(l._day, h["lifted"] + 20.0)
	await wait(0.5)
	ok(l.people[h["two"][0]]["act"] == "rifle_walk", "and they go home with nothing (%s)" % l.people[h["two"][0]]["act"])


func play_far() -> void:
	var l: Node = life("mos_vespera")
	hero.global_position = Vector3(400.0, 60.0, 400.0)
	var cam := root.get_camera_3d()
	await wait(2.0)
	if cam != null:
		cam.global_position = hero.global_position
	await wait(1.5)
	var t0 := Time.get_ticks_usec()
	for i in 100:
		l._physics_process(0.016)
	print("       100 frames far away: %.2f ms" % ((Time.get_ticks_usec() - t0) * 0.001))
	ok(l.people.all(func(p: Dictionary) -> bool: return not p["npc"].visible), "far away nobody is drawn")
	hero.global_position = Vector3(-6.0, 1.0, 19.0)
	if cam != null:
		cam.global_position = hero.global_position + Vector3(0.0, 2.0, 3.0)
	await wait(1.5)
	t0 = Time.get_ticks_usec()
	for i in 100:
		l._physics_process(0.016)
	var ms: float = (Time.get_ticks_usec() - t0) * 0.00001
	ok(ms < 1.0, "the whole town costs %.2f ms a frame" % ms)


# Between two steps the feet are a little off, that is how walking up looks
func _on_stairs(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var low := INF
	var high := -INF
	for d: Vector3 in [Vector3.ZERO, Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0, 0.45), Vector3(0, 0, -0.45)]:
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + d + Vector3.UP * 0.9, at + d + Vector3.DOWN * 0.9, 1))
		if not hit.is_empty():
			low = minf(low, hit["position"].y)
			high = maxf(high, hit["position"].y)
	return high - low > 0.16
