extends SceneTree

# Plays through what the Jawas and their sandcrawler should do and checks the result.
#   godot --headless --fixed-fps 60 --path . -s tests/play_jawas.gd                  (everything)
#   godot --headless --fixed-fps 60 --path . -s tests/play_jawas.gd -- route ride    (some; can run side by side)

const ALL := ["route", "stop", "stops", "edge", "ride", "lever", "stairs", "blocked", "rob", "loot", "trade", "theft", "let_go", "offers"]

var world: Node3D
var hero: CharacterBody3D
var zoo: Node3D
var mind: RefCounted
var crawler: Node3D
var keeper: Node
var toasts: Array = []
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
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5)
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world.get("_hero")
	hero.set_physics_process(false)
	zoo = world.find_child("Creatures", true, false)
	mind = zoo.groups.filter(func(g: RefCounted) -> bool: return g.habitat["species"] == "jawa")[0]
	crawler = mind.crawler
	keeper = world._jawas
	root.get_node("GameEvents").toast_message.connect(func(t: String) -> void: toasts.append(t))
	var todo: Array = Array(OS.get_cmdline_user_args())
	if todo.is_empty():
		todo = ALL
	for t: String in todo:
		print(t)
		await calm()
		await call("play_" + t)
	print("Jawas: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func wait(sec: float, each: Callable = Callable()) -> void:
	for i in int(sec * 60.0):
		await physics_frame
		if each.is_valid():
			each.call()


func until(what: Callable, sec: float) -> bool:
	for i in int(sec * 60.0):
		if what.call():
			return true
		await physics_frame
	return what.call()


# In the coordinates of the crawler
func stand(at: Vector3, face: float = 0.0) -> void:
	hero.global_position = crawler.to_global(at)
	hero.rotation.y = crawler.global_rotation.y + face
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()


func ground(at: Vector3) -> void:
	var p: Vector3 = crawler.to_global(at)
	hero.global_position = Vector3(p.x, zoo.ground_y(p) + 0.05, p.z)
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()


# Turns the clock to so many seconds before (or after) the crawler arrives at stop i
func clock_to(i: int, sec: float) -> void:
	var t: float = -sec if sec < 0.0 else 0.0
	for k in i + 1:
		t += float(mind._legs[k][2]) + (STOP if k < i else 0.0)
	if sec > 0.0:
		t -= sec
	var to: float = floorf(mind.clock / mind._round) * mind._round + t
	mind._late = Time.get_unix_time_from_system() - to  # the test runs faster than real time
	mind.clock = to
	await wait(0.2)

const STOP := 170.0


func calm() -> void:
	mind.angry = 0.0
	mind.halted = false
	mind.ramp_shut = false
	mind._found_out = -1.0
	hero.stats.taken_loot.clear()
	hero.health.heal(1000.0)
	for j in mind.members:
		if j.is_dead:
			j.revive()
		j.arm(false)
	hero.global_position = Vector3(0, 60, 0)
	await wait(1.0)


# The whole round: nothing solid in the way, the ground never through the floor, room to walk at every stop
func play_route() -> void:
	hero.global_position = Vector3(0, 400, 0)
	var box := BoxShape3D.new()
	box.size = Vector3(9.6, 5.5, 23.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	q.exclude = crawler.find_children("*", "StaticBody3D", true, false).map(func(b: StaticBody3D) -> RID: return b.get_rid())
	var hits := {}
	var high := -INF
	var low := INF
	var bend := 0.0
	var last: float = INF
	var metres: float = CrawlerRouteLength()
	for i in int(metres / 2.0):
		var m: float = i * 2.0
		mind._metre = m
		mind._y = INF  # at once
		mind._put(0.1)
		if last != INF:
			bend = maxf(bend, absf(angle_difference(last, crawler.global_rotation.y)))
		last = crawler.global_rotation.y
		q.transform = crawler.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 6.2, 0))
		for h: Dictionary in world.get_world_3d().direct_space_state.intersect_shape(q, 4):
			var n: Node = h["collider"]
			if not hits.has(n) and not n is CharacterBody3D:
				hits[n] = true
				print("    hits %s at metre %.0f %s" % [world.get_path_to(n), m, crawler.global_position])
		for x: float in [-3.4, 0.0, 3.4]:
			for z: float in [-9.0, -4.0, 0.0, 4.0, 9.0]:
				var p: Vector3 = crawler.to_global(Vector3(x, 0, z))
				high = maxf(high, zoo.height(p.x, p.z) - p.y)
				low = minf(low, zoo.height(p.x, p.z) - p.y)
	ok(hits.is_empty(), "nothing stands in its way (%d things)" % hits.size())
	ok(high < 1.9 and low > -1.9, "the land stays under its belly (%.1f to %.1f m)" % [low, high])
	ok(bend < 0.2, "it turns gently (%.2f rad in 2 m)" % bend)
	mind._y = INF
	for i in mind._legs.size():
		await clock_to(i, -30.0)
		ok(mind._stop == i, "stops at %s" % mind.place_name())
		var foot: Vector3 = crawler.to_global(Vector3(0, 0, -13.4))
		ok(absf(zoo.height(foot.x, foot.z) - crawler.to_global(Vector3.ZERO).y) < 2.0, "the ramp reaches the ground (%.1f m)" % (zoo.height(foot.x, foot.z) - crawler.to_global(Vector3.ZERO).y))


func CrawlerRouteLength() -> float:
	return load("res://scripts/jawas/crawler_route.gd").length()


# Arrives, opens, they look for scrap and carry it in, come back in time and drive on
func play_stop() -> void:
	await clock_to(0, -5.0)
	ground(Vector3(24, 0, -6))
	await clock_to(0, 20.0)
	await until(func() -> bool: return crawler.ramp == 0.0, 5.0)
	await clock_to(0, 20.0)
	await wait(1.0)
	ok(mind.awake, "the crew wakes up near the player")
	var far := [0.0]
	var loads := {}
	var clips := {}
	var out := {}
	var see := func() -> void:
		for j in mind.members:
			clips[String(j._anim.current_animation)] = true
			if not j.aboard:
				far[0] = maxf(far[0], j.dist_to(crawler.to_global(Vector3(0, 0, -13))))
				out[j] = true
			if j.carrying:
				loads[j] = true
	ok(crawler.ramp == 0.0, "the ramp is shut while it drives")
	await wait(19.5, see)
	ok(mind._stop == 0, "it has stopped")
	await wait(5.0, see)
	ok(crawler.ramp >= 1.0, "the ramp is down")
	var foot: Vector3 = crawler.to_global(crawler.way(0))
	ok(absf(foot.y - zoo.height(foot.x, foot.z)) < 0.35, "the end of the ramp lies on the ground (%.2f m)" % (foot.y - zoo.height(foot.x, foot.z)))
	await wait(45.0, see)
	ok(out.size() >= 3, "some have gone out (%d)" % out.size())
	await wait(60.0, see)
	ok(far[0] > 6.0, "they look around (up to %.0f m away)" % far[0])
	ok(loads.size() >= 2, "they carry scrap in (%d of them)" % loads.size())
	for c: String in ["walk", "graze", "idle", "work"]:
		ok(clips.has(c), "they use " + c)
	var left: bool = await until(func() -> bool: return mind._stop < 0 and mind._speed > 1.0, 120.0)
	ok(left, "it drives on")
	ok(mind.members.all(func(j: Node) -> bool: return j.aboard), "with everybody aboard")
	ok(mind._wait_t < 20.0, "without waiting long (%.0f s)" % mind._wait_t)


# At the other stops the crew gets out and in again, too
func play_stops() -> void:
	for i in range(1, mind._legs.size()):
		await clock_to(i, -5.0)
		ground(Vector3(24, 0, -6))
		var out := {}
		var see := func() -> void:
			for j in mind.members:
				if not j.aboard:
					out[j] = true
		await wait(110.0, see)
		ok(out.size() >= 3, "%s: some go out (%d)" % [mind.place_name(), out.size()])
		ok(await until(func() -> bool: return mind._stop < 0 and mind._speed > 1.0, 120.0), "it drives on")
		ok(mind.members.all(func(j: Node) -> bool: return j.aboard) and mind._wait_t < 20.0, "with everybody, without waiting long (%.0f s)" % mind._wait_t)


# Walks over the edge of the repeating world beside the stopped crawler
func play_edge() -> void:
	for i in mind._legs.size():
		await clock_to(i, -5.0)
		var p: Vector3 = crawler.global_position
		if minf(720.0 - absf(wrapf(p.x, -720.0, 720.0)), 720.0 - absf(wrapf(p.z, -720.0, 720.0))) > 90.0:
			continue
		ground(Vector3(24, 0, -6))
		await wait(50.0)
		var at: Vector3 = hero.global_position
		for over: float in [1.0, 0.0]:
			var q := Vector3(signf(p.x) * 735.0, 0, p.z) if absf(p.x) > absf(p.z) else Vector3(p.x, 0, signf(p.z) * 735.0)
			q = q if over > 0.0 else at
			hero.global_position = Vector3(q.x, zoo.height(q.x, q.z) + 0.1, q.z)
			await wait(1.0)
			var far: float = mind.members.map(func(j: Node3D) -> float: return j.dist_to(crawler.global_position)).max()
			ok(far < 60.0 and crawler.global_position.distance_to(hero.global_position) < 200.0, "%s: the crew stays with the crawler (%.0f m), which stands at %s, the hero at %s" % [mind.place_name(), far, crawler.global_position.round(), hero.global_position.round()])


# Stands on the deck for a minute of driving with curves
func play_ride() -> void:
	await clock_to(0, -165.0)
	stand(Vector3(0.3, 2.75, 1.5))
	await until(func() -> bool: return mind._stop < 0 and crawler.ramp == 0.0, 60.0)
	hero.set_physics_process(true)
	await wait(1.0)
	var spot: Vector3 = crawler.to_local(hero.global_position)
	var from: Vector3 = crawler.global_position
	var off := [0.0]
	await wait(60.0, func() -> void: off[0] = maxf(off[0], crawler.to_local(hero.global_position).distance_to(spot)))
	ok(crawler.global_position.distance_to(from) > 50.0, "it drove %.0f m" % crawler.global_position.distance_to(from))
	ok(off[0] < 0.6, "the hero stays where they stand (moved %.2f m)" % off[0])
	ok(hero.is_on_floor(), "on the floor")
	hero.set_physics_process(false)


func play_lever() -> void:
	await clock_to(1, 100.0)
	stand(Vector3(1.5, 2.75, -6.5))
	await wait(1.0)
	mind.pull_lever()
	ok(await until(func() -> bool: return mind.is_stopped() and crawler.ramp >= 1.0, 15.0), "the lever stops it and lowers the ramp")
	await wait(2.0)
	mind.pull_lever()
	ok(await until(func() -> bool: return mind._speed * mind._flow > 2.0, 20.0), "the lever again: the ramp goes up and it drives on")
	mind.pull_lever()
	await wait(8.0)
	ground(Vector3(0, 0, -45))
	ok(await until(func() -> bool: return mind._flow > 0.5, 60.0), "when nobody is there any more it drives on by itself")


# Every way a player walks: up the ramp, through the hold and the workshop, up the stairs, to the bridge. And jumping out.
func play_stairs() -> void:
	await clock_to(0, -20.0)
	ground(Vector3(0, 0, -18))
	await wait(4.0)
	for j in mind.members:  # nobody in the way
		j.process_mode = Node.PROCESS_MODE_DISABLED
		j._shape.disabled = true
	hero.set_physics_process(true)
	for i in range(1, crawler.WAY.size()):
		var there: bool = await walk_to(crawler.WAY[i])
		ok(there, "a hero can walk to point %d %s, is at %s" % [i, crawler.WAY[i], crawler.to_local(hero.global_position)])
		if not there:
			break
	hero.set_physics_process(false)
	for j in mind.members:
		j.process_mode = Node.PROCESS_MODE_INHERIT
		j._shape.disabled = false


func walk_to(at: Vector3) -> bool:
	for i in 60 * 12:
		var to: Vector3 = crawler.to_global(at) - hero.global_position
		if Vector2(to.x, to.z).length() < 0.5 and absf(to.y) < 1.2:
			Input.action_release("move_forward")
			return true
		hero.set("_yaw", atan2(-to.x, -to.z))
		Input.action_press("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	return false


func play_blocked() -> void:
	await clock_to(1, 120.0)
	await wait(0.3)
	ground(Vector3(0, 0, -19))
	ok(await until(func() -> bool: return mind._flow <= 0.0, 6.0), "it stops for somebody in front")
	ok(crawler.global_position.distance_to(hero.global_position) > 11.9, "before it touches them (%.1f m)" % crawler.global_position.distance_to(hero.global_position))
	ground(Vector3(14, 0, -19))
	ok(await until(func() -> bool: return mind._flow >= 1.0, 6.0), "and goes on")


func play_rob() -> void:
	await clock_to(0, -20.0)
	stand(Vector3(0.0, 2.75, 0.5))
	await wait(8.0)
	var guard: Node = mind.members[1]
	ok(guard.dist_to(hero.global_position) < 6.0, "the guard comes along (%.1f m)" % guard.dist_to(hero.global_position))
	var seen := [0, 0]
	await wait(30.0, func() -> void: seen[0 if mind.spot_hero() != null else 1] += 1)
	ok(seen[0] > 300 and seen[1] > 300, "sometimes somebody sees the hero, sometimes nobody (%.0f s, %.0f s)" % [seen[0] / 60.0, seen[1] / 60.0])
	mind.robbed(false)
	ok(mind.angry <= 0.0, "a theft nobody saw: calm for now")
	await wait(46.0)
	ok(mind.grudge() and mind.angry <= 0.0, "later they know, and do not trade for a while")
	ok(not toasts.is_empty(), "and say so: %s" % [toasts.slice(-1)])
	hero.stats.taken_loot.clear()
	hero.health.reset()
	var life: float = hero.health.hp
	mind.robbed(true)
	ok(mind.angry > 0.0, "seen: they get angry")
	await wait(14.0)
	ok(mind.members.filter(func(j: Node) -> bool: return j.armed).size() >= 4, "they take their ion blasters")
	ok(hero.health.hp < life, "and hit (%.0f of %.0f left)" % [hero.health.hp, life])
	ok(crawler.ramp < 0.1 and mind.ramp_shut, "the ramp is shut")
	mind.pull_lever()
	await wait(4.0)
	ok(crawler.ramp >= 1.0, "the lever opens it")
	ground(Vector3(0, 0, -70))
	ok(await until(func() -> bool: return mind.angry <= 0.0, 20.0), "they calm down when the thief is gone")
	await wait(1.0)
	ok(mind.members.all(func(j: Node) -> bool: return not j.armed), "and put the blasters away")
	ok(await until(func() -> bool: return mind._stop < 0, 100.0), "they leave this place early")


# Searches all containers the way a player does it
func play_loot() -> void:
	await clock_to(0, -20.0)
	hero.stats.credits = 0
	hero.stats.resources.clear()
	for j in mind.members:
		j.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 5:
		var box: Node3D = crawler.loot_spot(i)
		ok(keeper.is_full(mind, i), "container %d is full" % i)
		var at: Vector3 = box.position + box.basis.z * 1.0
		at.y = (8.6 if box.position.y > 8.0 else 2.7) + 0.05
		stand(at)
		await wait(0.5)
		ok(world._ship_station_near == "jawa" and world._near_prompt.begins_with("Search"), "prompt: %s" % world._near_prompt)
		keeper.use()
		await wait(1.5)
		ok(world._near_prompt.begins_with("Searching"), "it takes a while: %s" % world._near_prompt)
		await wait(1.6)
		ok(not keeper.is_full(mind, i), "now it is empty. %s" % [toasts.slice(-1)])
		ok(crawler._full[i].all(func(m: Node3D) -> bool: return not m.visible), "and looks empty")
		mind.angry = 0.0
	await wait(0.5)
	ok(world._ship_station_near != "jawa" or not world._near_prompt.begins_with("Search"), "nothing left to search")
	print("    all of it: %d cr, %s" % [hero.stats.credits, hero.stats.resources])
	ok(hero.stats.credits == 140, "140 credits in all")
	var back: float = hero.stats.taken_loot["crawler0"] - Time.get_unix_time_from_system()
	ok(back > 23.5 * 3600.0 and back <= 24.0 * 3600.0, "full again after a day")
	for i in 5:
		crawler.loot_spot(i).remove_meta("back_at")
	for j in mind.members:
		j.process_mode = Node.PROCESS_MODE_INHERIT


func play_trade() -> void:
	var said: Array = []
	root.get_node("GameEvents").dialogue_choice_requested.connect(func(_w: String, _r: String, lines: PackedStringArray, answers: PackedStringArray, picked: Callable) -> void: said.append([lines, answers, picked]))
	await clock_to(0, -60.0)
	ground(Vector3(5.5, 0, -17))
	await wait(40.0)
	var chief: Node = mind.members[0]
	ok(not chief.aboard, "the chief waits beside the ramp")
	ground(crawler.to_local(chief.global_position) + Vector3(0, 0, -1.6))
	await wait(0.5)
	ok(world._ship_station_near == "jawa" and "Tikkit" in world._near_prompt, "prompt: %s" % world._near_prompt)
	keeper.use()
	ok(said.size() == 1 and said[0][1].size() == 4, "the chief speaks: %s" % [said[0][0]])
	ok(chief.act == &"talk", "and moves the hands")
	said[0][2].call(2)
	ok(said.size() == 2, "where to: %s" % [said[1][0]])
	said[1][2].call(0)
	var ui: Control = world._bv_ui
	ok(ui.visible and ui._mode == "jawa_trade" and ui._list_box.get_child_count() >= 9, "the trade opens (%d rows)" % ui._list_box.get_child_count())
	hero.stats.credits = 1000
	ui._refresh()
	await process_frame
	var rows: Array = ui._list_box.get_children()
	for i in 3:
		rows = ui._list_box.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
		(rows[0].get_child(1) as Button).pressed.emit()
	rows = ui._list_box.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	ok(hero.stats.credits == 790 and (rows[0].get_child(1) as Button).disabled, "three bags of scrap, then no more (%d cr left)" % hero.stats.credits)
	hero.stats.resources["durasteel"] = 2
	var before: int = hero.stats.credits
	ui._refresh()
	rows = ui._list_box.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	(rows[-5].get_child(1) as Button).pressed.emit()
	ok(hero.stats.resources["durasteel"] == 1 and hero.stats.credits > before, "buys Durasteel for %d cr" % (hero.stats.credits - before))
	world._close_m5_modals()
	mind.hold_grudge()
	keeper.talk()
	ok("No trade" in said[-1][0][0], "no trade with thieves")
	said[-1][2].call(0)
	ok(not mind.grudge() and "friend" in said[-1][0][0], "but 150 credits help")
	ok(keeper.map_markers().size() == 1, "on the map: %s" % [keeper.map_markers()])


# The price never lets a player earn credits by buying and selling
func play_offers() -> void:
	var sell: Dictionary = world._bv_ui.SELL_PRICES
	for g: Array in keeper.GOODS:
		if sell.has(g[0]):
			ok(g[3] > 2 * sell[g[0]], "%s costs more than it brings" % g[1])
	var seen := {}
	for t in 60:
		var now: Array = keeper.offers(t)
		ok(now.size() == 4, "") if now.size() != 4 else null
		for g: Array in now:
			seen[g[0]] = int(seen.get(g[0], 0)) + 1
	ok(seen.size() == keeper.GOODS.size() and seen["droid"] < 20, "everything turns up at some time %s" % seen)


func begin_theft(victim: int) -> RefCounted:
	var v: Array = keeper.VICTIMS[victim]
	var r: Vector2 = load("res://scripts/worlds/kessara_terrain_builder.gd").REGIONS[v[0]]["pos"]
	for i in 12:
		var p: Vector3 = Vector3(r.x, 0, r.y) + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * (v[2] + 40.0)
		hero.global_position = Vector3(p.x, zoo.ground_y(p) + 0.1, p.z)
		hero.reset_physics_interpolation()
		await wait(0.3)
		if keeper.start_theft(zoo, v):
			return keeper.theft()
	return null


# Runs at them, takes everything back and returns it
func play_theft() -> void:
	for victim in keeper.VICTIMS.size():
		var h: RefCounted = await begin_theft(victim)
		ok(h != null, "a theft at %s" % keeper.VICTIMS[victim][1])
		if h != null and victim > 0:
			zoo.remove(h)
	var h: RefCounted = await begin_theft(0)
	await wait(1.5)
	ok(toasts.any(func(t: String) -> bool: return "stealing" in t), "the player hears of it")
	ok(keeper.map_markers().any(func(m: Dictionary) -> bool: return m["label"] == "Jawa thieves"), "and sees it on the map")
	await wait(13.0)
	ok(h.piece.has(h.CARRIED) or h.piece.has(h.ON_SLED), "they carry things to the sled %s" % [h.piece])
	hero.stats.credits = 0
	var q := PhysicsRayQueryParameters3D.create(h.sled.global_position + Vector3.UP * 4.0, h.sled.global_position - Vector3.UP, hero.collision_mask)
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	ok(not hit.is_empty() and h.sled.is_ancestor_of(hit["collider"]), "the sled is solid")
	q.from = h.spot[2] + Vector3.UP * 2.0
	q.to = h.spot[2] - Vector3.UP
	hit = world.get_world_3d().direct_space_state.intersect_ray(q)
	ok(h.piece[2] != h.AT_STORE or not hit.is_empty() and h._crates[2].is_ancestor_of(hit["collider"]), "and so are the crates")
	var took := 0
	for i in 60 * 60:  # a hero who runs after them
		var goal: Vector3 = h.sled.global_position
		for k in 3:
			if h.piece[k] == h.LOST:
				goal = h.spot[k]
		var d: Vector3 = goal - hero.global_position
		d.y = 0.0
		if d.length() > 1.5:
			var p: Vector3 = hero.global_position + d.normalized() * 9.0 / 60.0
			hero.global_position = Vector3(p.x, zoo.ground_y(p, p.y) + 0.05, p.z)
			hero.velocity = d.normalized() * 9.0
		if i % 20 == 0 and world._ship_station_near == "jawa" and not "Give the goods" in world._near_prompt:  # first all of them
			keeper.use()
		await physics_frame
		took = h.carried_by(1)
		if h.alarmed and took == h.piece.size() - h.piece.count(h.AT_STORE):
			break
	# One of them may have been scared off before it took anything
	ok(took >= 2 and took == h.piece.size() - h.piece.count(h.AT_STORE), "all stolen pieces taken back %s, sled went %.0f m" % [h.piece, h.sled.global_position.distance_to(h.store)])
	ok(hero.health.hp >= hero.health.max_hp - 0.1, "nobody shot, because nobody hurt them")
	hero.global_position = h.store + Vector3.UP * 0.1
	hero.velocity = Vector3.ZERO
	await wait(0.5)
	ok("Give the goods" in world._near_prompt, "prompt: %s" % world._near_prompt)
	keeper.use()
	ok(hero.stats.credits == 45 * took, "thanks: %s" % [toasts.slice(-1)])
	await wait(16.0)
	ok(keeper.theft() == null, "and it is over")


# Nobody stops them
func play_let_go() -> void:
	var h: RefCounted = await begin_theft(1)
	hero.global_position += (hero.global_position - h.store).normalized() * 25.0
	var moved := [0.0]
	await wait(125.0, func() -> void:
		if keeper.theft() != null:
			moved[0] = maxf(moved[0], h.sled.global_position.distance_to(h.store)))
	ok(moved[0] > 60.0, "the sled got %.0f m away" % moved[0])
	ok(keeper.theft() == null, "they got away and it is over (%s)" % [h.piece])
	ok(hero.stats.taken_loot["jawa_theft"] - Time.get_unix_time_from_system() > 3000.0, "the next one is a long way off")
