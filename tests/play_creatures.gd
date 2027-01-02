extends SceneTree

# Plays through what the animals of Kessera, Ignis Prime and Virelia should do and checks the result.
#   godot --headless --fixed-fps 60 --path . -s tests/play_creatures.gd                 (everything)
#   godot --headless --fixed-fps 60 --path . -s tests/play_creatures.gd -- herd pack    (some; can run side by side)

const ALL := ["land", "herd", "stampede", "calf", "colony", "pack", "hunt", "defend", "no_reward", "speeder", "wrap", "tame", "help", "ride", "cindermaw", "lava_ride", "ashwing", "slagback", "ignis", "long", "cost", "lanternhart", "lantern_ride", "mistwing", "hushcat", "brookling", "roots", "virelia"]

var world: Node3D
var hero: CharacterBody3D
var zoo: Node3D
var keeper: Node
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
	keeper = world.get("_keeper")
	zoo = world.find_child("Creatures", true, false)
	var todo: Array = Array(OS.get_cmdline_user_args())
	if todo.is_empty():
		todo = ALL
	for t: String in todo:
		print(t)
		await call("play_" + t)
	print("Creatures: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func group(species: String, n: int = 0) -> RefCounted:
	var hits: Array = zoo.groups.filter(func(g: RefCounted) -> bool: return g.habitat["species"] == species)
	return hits[n]


func stand(at: Vector3, speed: Vector3 = Vector3.ZERO) -> void:
	hero.global_position = Vector3(at.x, zoo.ground_y(at) + 0.05, at.z)
	hero.velocity = speed
	hero.reset_physics_interpolation()


func wait(sec: float, each: Callable = Callable()) -> void:
	for i in int(sec * 60.0):
		await physics_frame
		if each.is_valid():
			each.call()


# Walks the hero in a straight line
func go(from: Vector3, to: Vector3, speed: float) -> void:
	var t := 0.0
	var dist: float = Vector2(to.x - from.x, to.z - from.z).length()
	while t * speed < dist:
		stand(from.lerp(to, t * speed / dist), (to - from).normalized() * speed)
		await physics_frame
		t += 1.0 / 60.0
	stand(to)


# Brings the hero to a group and waits until it lives
func visit(g: RefCounted, dist: float) -> void:
	for c in g.members:
		if c.is_dead:
			c.revive()
	stand(g.centre() + Vector3(dist, 0.0, 0.0))
	await wait(0.6)


func shoot(at: Vector3) -> void:
	var b: Node3D = load("res://scripts/combat/blaster_bolt.gd").new()
	world.add_child(b)
	b.setup(at + Vector3.UP * 1.5, Vector3.UP, false, 14.0, hero)


# Every home and stop lies in the open, outside city, regions and mission sites; land and ground agree
func play_land() -> void:
	var worst := 0.0
	for g in zoo.groups:
		if g.habitat["species"] == "jawa" or zoo.is_forbidden(g.habitat["home"].x, g.habitat["home"].y):
			continue  # Jawas live in their sandcrawler; the lava fleas at the quake gauge live in a mission site on purpose
		var spots: Array = [g.home]
		for s: Vector2 in g.habitat.get("stops", []):
			spots.append(g.home + Vector3(s.x, 0.0, s.y))
		for p: Vector3 in spots:
			ok(not zoo.is_forbidden(p.x, p.z), "%s %s is allowed" % [g.habitat["species"], p])
			stand(p)
			await wait(0.05)
			worst = maxf(worst, absf(zoo.ground_y(p) - zoo.height(p.x, p.z)))
		if g.habitat.has("territory"):
			var close: Array = zoo._no_go.filter(func(c: Vector3) -> bool: return Vector2(wrapf(c.x - g.home.x, -720.0, 720.0), wrapf(c.y - g.home.z, -720.0, 720.0)).length() < float(g.habitat["territory"]) + minf(c.z, 40.0))
			ok(close.is_empty(), "no mission site or region in the territory of the pack at %s %s" % [g.home, close])
	ok(worst < 1.2, "height map matches the ground (off by %.2f m)" % worst)


func play_herd() -> void:
	var g := group("bantha")
	await visit(g, 45.0)
	ok(g.awake, "herd wakes up when the player is near")
	var seen := {}
	var start := {}
	for c in g.members:
		start[c] = c.global_position
	var walked := {}
	await wait(150.0, func() -> void:
		seen[g.state] = true
		for c in g.members:
			seen[String(c._anim.current_animation)] = true
			walked[c] = maxf(walked.get(c, 0.0), c.dist_to(start[c])))
	for clip in ["graze", "walk", "idle"]:
		ok(seen.has(clip), "herd uses " + clip)
	ok(seen.has(1), "herd travels to another place")
	ok(walked.values().min() > 15.0, "all of them went along (least %.0f m)" % walked.values().min())
	var spread := 0.0
	for c in g.members:
		spread = maxf(spread, c.dist_to(g.centre()))
	ok(spread < 30.0, "herd stays together (%.0f m)" % spread)
	ok(not seen.has(5), "nobody panics without a reason")


func play_stampede() -> void:
	var g := group("bantha", 1)
	await visit(g, 20.0)
	stand(g.centre() + Vector3(20, 0, 0))
	await wait(3.0)
	var from: Vector3 = hero.global_position
	var before: float = Vector2(g.centre().x - from.x, g.centre().z - from.z).length()
	shoot(from)
	await wait(7.0)
	var after: float = Vector2(g.centre().x - from.x, g.centre().z - from.z).length()
	ok(after > before + 22.0, "herd runs from a shot (%.0f to %.0f m)" % [before, after])
	await wait(25.0)
	ok(g.state != 5, "herd calms down again")


func play_calf() -> void:
	var g := group("bantha", 2)
	await visit(g, 30.0)
	var calf: Node3D = g.members.filter(func(c) -> bool: return c.young)[0]
	hero.health.hp = 100.0
	var warned := [false]
	for i in 60 * 14:
		if hero.health.hp < 100.0:
			break
		stand(calf.global_position + Vector3(1.8, 0.0, 0.0), Vector3(1, 0, 0))
		await physics_frame
		for c in g.members:
			if not c.young and c._anim.current_animation == "attack" and hero.health.hp >= 100.0:
				warned[0] = true
	ok(warned[0], "an adult warns before it charges")
	ok(hero.health.hp < 100.0, "and charges whoever stays at the young one (hp %.0f)" % hero.health.hp)
	hero.health.reset()


func play_colony() -> void:
	var g := group("scurrier")
	await visit(g, 40.0)
	await wait(8.0)
	ok(g.members.any(func(c) -> bool: return c.moving > 0.1 or c._anim.current_animation == "graze"), "scurriers are busy")
	await go(g.home + Vector3(40, 0, 0), g.home + Vector3(6, 0, 0), 9.0)
	await wait(4.0)
	ok(g.members.all(func(c) -> bool: return c.hidden), "all dive into burrows when somebody runs at them")
	stand(g.home + Vector3(45, 0, 0))
	var out := [false]
	await wait(40.0, func() -> void: out[0] = out[0] or g.members.all(func(c) -> bool: return not c.hidden))
	ok(out[0], "and come out again later")
	stand(g.home + Vector3(12, 0, 0))
	var closest := [99.0]
	await wait(45.0, func() -> void:
		for c in g.members:
			if not c.hidden:
				closest[0] = minf(closest[0], c.dist_to(hero.global_position)))
	ok(closest[0] < 4.0, "one comes to look at a visitor who stands still (%.1f m)" % closest[0])


func play_pack() -> void:
	var g := group("massiff")
	await visit(g, 60.0)
	g.hunger = 999.0
	hero.health.reset()
	var seen := {}
	var log := func() -> void: seen[g.state] = true
	stand(g.nearest(g.centre() + Vector3(99, 0, 0), g.living()).global_position + Vector3(13, 0, 0))
	await wait(2.5, log)
	ok(seen.has(2) and hero.health.hp >= hero.health.max_hp, "pack warns first")
	await wait(20.0, log)
	ok(seen.has(3), "then attacks")
	ok(hero.health.hp < hero.health.max_hp, "and bites (hp %.0f of %.0f after 20 s of standing still)" % [hero.health.hp, hero.health.max_hp])
	ok(hero.health.hp > 0.0, "but a hero who does nothing for 20 s is still alive")
	hero.health.reset()
	var victim: Node3D = g.members[0]
	for i in 6:
		victim.health.take_damage(14.0, false, victim.global_position, "blaster")
		await wait(0.2, log)
	g.members[1].health.take_damage(50.0, false, victim.global_position, "blaster")
	await wait(3.0, log)
	ok(victim.is_dead, "a massiff dies from six blaster hits")
	ok(seen.has(6), "the others give up after a loss")
	await wait(6.0)
	var gap: float = g.nearest(hero.global_position, g.living()).dist_to(hero.global_position)
	ok(gap > 25.0, "and all run away (nearest %.0f m, state %d)" % [gap, g.state])
	hero.health.reset()


func play_hunt() -> void:
	# The pack in the north-west shares its land with a colony
	var g := group("massiff")
	stand(group("scurrier", 4).home + Vector3(40, 0, 40))
	hero.visible = false
	await wait(0.6)
	g.settle()
	g.state = 1
	g._t = 999.0
	g.hunger = 0.0
	var prey := group("scurrier", 4)
	prey.set_awake(true)
	g.members[0].goal = prey.home
	for c in g.members:
		c.place(prey.home + Vector3(38, 0, 4))
	var seen := {}
	var under := [0]
	await wait(30.0, func() -> void:
		seen[g.state] = true
		under[0] = maxi(under[0], prey.members.filter(func(c) -> bool: return c.hidden).size()))
	ok(seen.has(4), "a hungry pack hunts scurriers")
	ok(under[0] >= 2, "scurriers go to ground (%d)" % under[0])
	print("  note: %d caught, pack ends in state %d" % [prey.members.filter(func(c) -> bool: return c.is_dead).size(), g.state])
	# A carcass is eaten
	var dead: Node3D = prey.members[1]
	if dead.hidden:
		dead.dive(false)
	dead.health.take_damage(999.0, false, dead.global_position, "test")
	g.state = 1
	g.hunger = 0.0
	for c in g.members:
		c.place(dead.global_position + Vector3(18, 0, 3))
	var fed := [false]
	await wait(20.0, func() -> void: fed[0] = fed[0] or (g.state == 5 and g.members.any(func(c) -> bool: return c._anim.current_animation == "graze")))
	ok(fed[0], "and eats what lies dead (state %d, %.0f m away)" % [g.state, dead.dist_to(g.centre())])
	hero.visible = true


func play_defend() -> void:
	var herd := group("bantha", 1)
	await visit(herd, 60.0)
	hero.visible = false
	var pack := group("massiff", 1)
	pack.set_awake(true)
	pack.state = 1
	pack._t = 999.0
	pack.hunger = 0.0
	pack.fear = 0.0
	for c in herd.members + pack.members:
		c.revive()
	for c in pack.members:
		c.place(herd.centre() + Vector3(-34, 0, randf_range(-3, 3)))
	var seen := {}
	var seen_pack := {}
	await wait(25.0, func() -> void:
		seen[herd.state] = true
		seen_pack[pack.state] = true)
	ok(seen_pack.has(4), "pack goes for the young bantha")
	ok(seen.has(4), "adults stand in front of the young")
	ok(pack.members.any(func(c) -> bool: return c.health.hp < c.health.max_hp), "and charge the pack")
	print("  note: pack health %s, young alive %s" % [pack.members.map(func(c) -> int: return int(c.health.hp)), herd.members.filter(func(c) -> bool: return c.young).map(func(c) -> bool: return not c.is_dead)])
	hero.visible = true


func play_no_reward() -> void:
	var g := group("scurrier", 1)
	await visit(g, 30.0)
	var kills := [0]
	root.get_node("GameEvents").enemy_defeated.connect(func(_a: String, _b: String, _c: Vector3) -> void: kills[0] += 1)
	var st: Variant = hero.stats
	var before: Array = [st.credits, st.xp, st.level, str(st.resources)]
	var heat: Variant = world.get("_heat_sys")
	var heat_before: float = heat.heat if heat != null and heat.get("heat") != null else 0.0
	for c in g.members + group("bantha").members:
		c.health.take_damage(9999.0, false, c.global_position, "blaster")
	await wait(1.0)
	ok(g.living().is_empty(), "all dead")
	ok(kills[0] == 0, "dead animals do not count as defeated enemies")
	ok(before == [st.credits, st.xp, st.level, str(st.resources)], "and pay nothing")
	ok((heat.heat if heat != null and heat.get("heat") != null else 0.0) == heat_before, "no Imperial heat")
	ok(get_nodes_in_group("combat_enemies").all(func(n: Node) -> bool: return not n.is_in_group("creatures")), "not in the enemy group")
	g.asleep_for = 2000.0
	g.set_awake(true)
	ok(g.living().size() == g.members.size(), "new ones live there after a long time away")


func play_speeder() -> void:
	var g := group("bantha", 1)
	await visit(g, 60.0)
	var v: CharacterBody3D = world.get("_active_speeder")
	v.attach_rider(hero)
	v.pilot_active = true
	v.set_physics_process(false)
	var c: Node3D = g.members[0]
	var from: Vector3 = c.global_position + Vector3(55, 0, 0)
	var hull: float = v.hull
	for i in 60 * 5:
		var p: Vector3 = from + Vector3(-28.0 * i / 60.0, 0, 0)
		v.velocity = Vector3(-28, 0, 0)
		v.global_position = Vector3(p.x, zoo.height(p.x, p.z) + 1.0, p.z)
		await physics_frame
	ok(g.state == 5 or g._panic_from != Vector3.ZERO, "a speeder at full speed scatters the herd")
	c = g.members[1]
	v.global_position = c.global_position + Vector3(0.8, 1.0, 0)
	v.velocity = Vector3(-20, 0, 0)
	await wait(0.1)
	ok(v.hull < hull, "running into a bantha damages the speeder (%.0f of %.0f)" % [v.hull, hull])
	v.detach_rider(world)
	hero.set_physics_process(false)
	hero.visible = true


func play_wrap() -> void:
	var g := group("bantha")
	await visit(g, 30.0)
	var rel: Vector3 = g.centre() - hero.global_position
	hero.global_position.x += 1440.0
	world.call("_update_toroidal_world_wrap", hero.global_position)
	await wait(0.5)
	ok((g.centre() - hero.global_position).distance_to(rel) < 6.0, "the herd stays beside the player across the edge of the world")
	hero.global_position.x -= 1440.0
	world.call("_update_toroidal_world_wrap", hero.global_position)
	await wait(0.5)


# What the player would be offered with E right now
func offered() -> String:
	var hit := {"text": "", "d": 99.0}
	keeper.offer(func(_id: String, text: String, d: float, reach: float) -> bool:
		if d > reach or d > hit["d"]:
			return false
		hit["text"] = text
		hit["d"] = d
		return true, hero.global_position)
	return hit["text"]


func hold(keys: Array, sec: float, each: Callable = Callable()) -> void:
	for k: String in keys:
		Input.action_press(k)
	await wait(sec, each)
	for k: String in keys:
		Input.action_release(k)


func fodder(n: int) -> void:
	hero.stats.gear_inventory.clear()
	for i in n:
		hero.add_item_to_inventory({"name": "Beast Fodder", "category": "food", "food": "fodder"})


# Crouches up to a grown animal and stays with it
func creep(g: RefCounted, wounded: bool = false) -> Node3D:
	stand(g.centre() + Vector3(22, 0, 0))  # the first visit settles it somewhere else
	await wait(0.2)
	var c: Node3D = g.nearest(hero.global_position, g.living().filter(func(m) -> bool: return not m.young and (m.wounds > 0) == wounded))
	hero.is_crouching = true
	for i in 60 * 40:
		var to: Vector3 = c.global_position - hero.global_position
		to.y = 0.0
		if to.length() < 3.4:
			break
		stand(hero.global_position + to.normalized() * 2.0 / 60.0, to.normalized() * 2.0)
		await physics_frame
	for i in 40:  # a calf came too close, or massiffs did: that passes
		if not g.is_upset():
			break
		await wait(0.5, func() -> void: beside(c))
	return c


func beside(c: Node3D) -> void:
	stand(c.global_position + (hero.global_position - c.global_position).normalized() * 3.2)


func play_tame() -> void:
	hero.stats.tamed_animals.clear()
	var g := group("bantha", 1)
	for each in zoo.groups:
		zoo.helped(each)  # no wounded one here
	fodder(0)
	await visit(g, 22.0)
	var c: Node3D = await creep(g)
	ok(c.dist_to(hero.global_position) < 4.4 and not g.is_upset(), "a calm bantha lets somebody come close who crouches (%.1f m)" % c.dist_to(hero.global_position))
	ok(offered().contains("sniffs"), "without food it only sniffs: " + offered())
	fodder(5)
	for i in 3:
		beside(c)
		ok(offered().begins_with("Feed"), "meal %d: %s" % [i + 1, offered()])
		keeper.use()
		await wait(0.1)
		ok(offered() == "" or not offered().begins_with("Feed"), "nothing more while it eats")
		await wait(6.5 if i < 2 else 3.0, func() -> void: beside(c))
	ok(hero.stats.tamed_animals.has("bantha"), "after three meals it is tame")
	ok(hero.stats.gear_inventory.size() == 2, "and three of five meals are gone")
	ok(c.is_dead and not c.visible, "it left the herd")
	var pet: RefCounted = keeper._pets.get("bantha")
	ok(pet != null and pet.members[0].dist_to(c.global_position) < 1.0, "and stands there as the hero's own")
	ok(not pet.members[0]._model.find_children("*Saddle", "", true, false).is_empty() and g.members[0]._model.find_children("*Saddle", "", true, false).is_empty(), "with a saddle, which wild ones do not have")
	var again: Object = hero.stats.get_script().new()
	again.load_from_hero_dict(JSON.parse_string(JSON.stringify(hero.stats.to_progress_dict())))
	ok(again.tamed_animals.has("bantha"), "it is saved with the hero")
	# Follows
	hero.is_crouching = false
	await go(hero.global_position, hero.global_position + Vector3(0, 0, 45), 4.0)
	await wait(4.0)
	ok(pet.members[0].dist_to(hero.global_position) < 12.0, "it follows (%.0f m)" % pet.members[0].dist_to(hero.global_position))
	keeper.whistle()
	await go(hero.global_position, hero.global_position + Vector3(0, 0, -30), 5.0)
	ok(pet.members[0].dist_to(hero.global_position) > 20.0, "a whistle beside it: it waits")
	pet.members[0].health.take_damage(5000.0)
	ok(not pet.members[0].is_dead, "nothing kills it")
	stand(group("bantha", 2).home)
	await wait(1.0)
	keeper.whistle()
	await wait(16.0)
	ok(keeper._pets["bantha"].members[0].dist_to(hero.global_position) < 12.0, "a whistle far away brings it (%.0f m)" % keeper._pets["bantha"].members[0].dist_to(hero.global_position))


func play_help() -> void:
	hero.stats.tamed_animals.clear()
	fodder(0)
	var hurt: Array = []
	zoo._helped.clear()
	for g in zoo.groups:
		zoo.wound_one(g)
	for n in 3:
		await visit(group("bantha", n), 30.0)
		hurt += group("bantha", n).members.filter(func(m) -> bool: return m.wounds > 0)
	ok(hurt.size() == 1, "one bantha of the planet is wounded (%d)" % hurt.size())
	var g: RefCounted = hurt[0].group
	await visit(g, 25.0)
	var c: Node3D = await creep(g, true)
	for i in 3:
		beside(c)
		ok(offered().begins_with("Pull the spear"), "pull %d: %s" % [i + 1, offered()])
		keeper.use()
		await wait(3.0, func() -> void: beside(c))
	ok(hero.stats.tamed_animals.has("bantha") and keeper._pets.has("bantha"), "three pulls, no food: it is tame")
	await visit(g, 90.0)
	g.set_awake(false)
	g.set_awake(true)
	ok(g.members.all(func(m) -> bool: return m.wounds == 0), "no second one in the same hour")


func play_ride() -> void:
	hero.stats.tamed_animals = PackedStringArray(["bantha"])
	stand(group("bantha", 1).home + Vector3(12, 0, 0))
	await wait(0.6)
	await _ride_test("bantha", 22.0, 9.2, 0.9)


# Shared by all animals to ride. The rider is slower than any speeder and faster than on foot.
func _ride_test(species: String, slowest_speeder: float, sprint: float, least_jump: float) -> void:
	var speeder: Node3D = world._active_speeder
	keeper.whistle()
	await wait(8.0)
	beside(keeper._pets[species].members[0])
	ok(offered().begins_with("Ride"), offered())
	keeper.use()
	var r: CharacterBody3D = keeper.riding
	ok(r != null and hero.get_parent() == r and world._player_mode == "vehicle" and world._active_speeder == r, "the hero sits on it")
	await wait(0.5)
	var from: Vector3 = r.global_position
	var fast := [0.0]
	var off := [0.0]
	await hold(["move_forward"], 4.0, func() -> void: fast[0] = maxf(fast[0], r._speed))
	print("  note: trot %.1f m/s, %.0f m" % [fast[0], r.global_position.distance_to(from)])
	await hold(["move_forward", "sprint"], 5.0, func() -> void:
		fast[0] = maxf(fast[0], r._speed)
		off[0] = maxf(off[0], absf(r.global_position.y - zoo.ground_y(r.global_position, r.global_position.y))))
	ok(fast[0] > sprint and fast[0] < slowest_speeder, "gallops at %.1f m/s, between sprinting and the slowest speeder" % fast[0])
	ok(off[0] < 1.6, "stays on the ground (off by %.2f m at most)" % off[0])
	ok(r.boost_fuel < 60.0, "galloping costs stamina (%.0f left)" % r.boost_fuel)
	await wait(3.0)
	r.boost_fuel = 100.0
	var y: float = r.global_position.y
	var top := [0.0]
	await hold(["jump"], 0.1)
	await wait(2.0, func() -> void: top[0] = maxf(top[0], r.global_position.y - y))
	r.boost_fuel = 100.0
	r.jump()
	r.jump()
	ok(r.boost_fuel == 88.0, "one press is one jump")
	ok(top[0] > least_jump, "jumps %.1f m high" % top[0])
	ok(hero.global_position.y > r.global_position.y + 1.0, "the rider sits on its back")
	# Riding does not frighten other animals like a speeder does
	ok(zoo.speeder == null and zoo.hero_loud < 1.5, "other animals see an animal, not a speeder")
	# Too much damage throws the rider off
	r.receive_projectile_hit(100.0, r.global_position)
	ok(r.hull < r.max_hull and keeper.riding == r, "takes a hit")
	r.receive_projectile_hit(9999.0, r.global_position)
	await wait(0.3)
	ok(keeper.riding == null and world._player_mode == "foot" and world._active_speeder == speeder and world._left_speeder == null, "gives up at zero, hero on foot, speeder back in place")
	hero.set_physics_process(false)
	beside(keeper._pets[species].members[0])
	ok(offered().contains("rest"), offered())
	keeper._tired.clear()
	await wait(0.4)
	beside(keeper._pets[species].members[0])
	keeper.use() if offered().begins_with("Ride") else ok(false, "can be ridden again")
	await wait(0.2)
	world._exit_speeder_mode()
	hero.set_physics_process(false)
	await wait(0.2)
	ok(keeper._pets.has(species) and keeper._pets[species].members[0].dist_to(hero.global_position) < 6.0, "climbing off leaves it beside the hero")


func to_ignis() -> void:
	world._switch_active_planet_surface("ignis")
	zoo = load("res://scripts/creatures/creature_world.gd").of["ignis"]
	await wait(0.3)
	load("res://scripts/creatures/flock_mind.gd").calm_weather = true  # storms come by the clock


func play_cindermaw() -> void:
	await to_ignis()
	fodder(0)
	for each in zoo.groups:
		zoo.helped(each)
	var g := group("cindermaw")
	await visit(g, 60.0)
	g.state = 2  # on the way back to the warm place, then out again
	g._stop = 0
	g._t = 90.0
	var seen := {}
	await wait(170.0, func() -> void:
		seen[g.state] = true
		for c in g.members:
			seen[String(c._anim.current_animation)] = true)
	for clip in ["graze", "walk", "rest"]:
		ok(seen.has(clip), "cindermaws use " + clip)
	ok(seen.has(0) and seen.has(1) and not seen.has(4), "they bask and forage, and do not fight without a reason")
	# A quiet visitor is put up with, a walking one is warned, then fought
	hero.is_crouching = true
	stand(g.centre() + Vector3(20, 0, 0))
	await creep(g)
	hero.velocity = Vector3.ZERO
	await wait(1.0)
	stand(g.nearest(hero.global_position, g.living()).global_position + Vector3(1.2, 0, 0))  # as if it had walked up to him
	await wait(2.0)
	ok(not g.is_upset(), "somebody who crouches may come close (%.1f m, loud %.2f)" % [g.nearest(hero.global_position, g.living()).dist_to(hero.global_position), zoo.hero_loud])
	hero.is_crouching = false
	hero.health.reset()
	stand(g.nearest(g.centre(), g.living()).global_position + Vector3(6, 0, 0), Vector3(3, 0, 0))
	g.calm_player = 0.0
	seen.clear()
	await wait(3.0, func() -> void:
		seen[g.state] = true
		hero.velocity = Vector3(3, 0, 0))
	ok(seen.has(3) and hero.health.hp >= hero.health.max_hp, "somebody who walks up is warned first")
	await wait(6.0, func() -> void:
		seen[g.state] = true
		hero.velocity = Vector3(3, 0, 0))
	ok(seen.has(4) and hero.health.hp < hero.health.max_hp, "then attacked (hp %.0f)" % hero.health.hp)
	ok(hero.health.hp > 0.0, "but not killed within six seconds")
	hero.health.reset()
	var maw: Vector3 = g.nearest(g.centre(), g.living()).global_position
	for i in 16:  # a place it can see
		stand(maw + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * 17.0)
		if not zoo.blocked(maw + Vector3.UP * 1.8, hero.global_position + Vector3.DOWN - maw):
			break
	g.state = 4
	g._t = 14.0
	g._spit_cd = 0.0
	var spits := [0]
	var count := func(n: Node) -> void: spits[0] += int(n.has_method("detonate"))
	node_added.connect(count)
	await wait(7.0, func() -> void:
		for c in g.members:
			c.pace = 0.0)
	node_added.disconnect(count)
	ok(spits[0] > 0, "from further away it spits lava (%d)" % spits[0])
	ok(hero.health.hp < hero.health.max_hp and hero.health.hp > 0.0, "which hits somebody who stands still (hp %.0f)" % hero.health.hp)
	hero.health.reset()
	stand(g.centre() + Vector3(70, 0, 0))
	await wait(4.0)
	ok(g.state != 4, "and gives up when he runs away")


func play_lava_ride() -> void:
	await to_ignis()
	hero.stats.tamed_animals = PackedStringArray(["cindermaw", "bantha"])
	stand(Vector3(290, 0, 290))  # 170 m of even ground to the north
	await wait(0.6)
	await _ride_test("cindermaw", 22.0, 14.0, 3.5)
	ok(zoo.groups.all(func(g) -> bool: return g.habitat["species"] != "bantha"), "the bantha stays on its own planet")
	# Lava spit hurts an enemy where it lands
	beside(keeper._pets["cindermaw"].members[0])
	offered()
	keeper.use()
	var r: Node3D = keeper.riding
	await wait(0.4)
	var foe: Node3D = load("res://scenes/npcs/frontier_npc.tscn").instantiate()
	foe.role = 4
	world.add_child(foe)
	foe.global_position = r.global_position - r.global_basis.z * 18.0
	foe.global_position.y = zoo.ground_y(foe.global_position) + 0.1
	foe.set_physics_process(false)
	await wait(0.2)
	var hp: float = foe.health.hp
	load("res://scripts/creatures/creature_spit.gd").throw(r, r.mouth(), foe.global_position + Vector3.UP, r.vehicle_spec["spit_damage"], hero)
	await wait(1.6)
	ok(not is_instance_valid(foe) or foe.health.hp < hp, "spitting lava hurts an enemy 18 m away")
	var n := [0]
	var count := func(x: Node) -> void: n[0] += int(x.has_method("detonate"))
	node_added.connect(count)
	await hold(["slide"], 0.1)
	await wait(0.6)
	node_added.disconnect(count)
	ok(n[0] == 1, "the slide key spits once")
	world._exit_speeder_mode()
	hero.set_physics_process(false)


# The same rules for the animals of Ignis Prime
func play_ignis() -> void:
	await to_ignis()
	await play_land()
	await play_long()


# The nearest dry place to p with open sky
func ashore(p: Vector3) -> Vector3:
	for r in range(12, 90, 4):
		for i in 24:
			var q: Vector3 = p + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * r
			if not zoo.is_lava(q) and not zoo.is_forbidden(q.x, q.z) and not zoo.blocked(Vector3(q.x, zoo.height(q.x, q.z) + 1.0, q.z), Vector3.UP * 25.0):
				return q
	return p


func play_ashwing() -> void:
	await to_ignis()
	var g := group("ashwing")
	stand(g.home + Vector3(90, 0, 0))
	await wait(1.0)
	print("  note: %d updrafts, %d seats" % [g._drafts.size(), g._seats.size()])
	ok(g._drafts.all(func(p: Vector3) -> bool: return zoo.is_lava(p)), "they circle over lava")
	ok(g._seats.size() >= g.members.size(), "a seat for everybody")
	# In the air: up and down, never into the ground, wings beating and still
	g._soar_at(0)
	for c in g.members:
		c.launch()
	await wait(8.0)  # some may have sat on a rock
	g._skim_t = 1.0
	var seen := {}
	var low := [INF, 0.0]
	var jump := [0.0]
	var last := {}
	await wait(40.0, func() -> void:
		g._t = 50.0
		for c in g.members:
			seen[String(c._anim.current_animation)] = true
			var up: float = c.global_position.y - zoo.surface(c.global_position)
			low[0] = minf(low[0], up)
			low[1] = maxf(low[1], up)
			if last.has(c) and zoo.near(c):
				jump[0] = maxf(jump[0], c.global_position.distance_to(last[c]))
			last[c] = c.global_position)
	for clip in ["soar", "run", "dive"]:
		ok(seen.has(clip), "in the air they use " + clip)
	ok(low[0] > 0.5 and low[0] < 4.0 and low[1] < 60.0, "one skims the lava, nobody touches it (%.1f to %.1f m)" % low)
	ok(jump[0] < 0.5, "they fly without jumps (%.2f m in one tick at most)" % jump[0])
	# A friend's game only gets the state of each one, and can carry on from it
	var far: Node3D = g.members[1]
	var news := PackedFloat32Array()
	far.pack(news)
	news[0] += 5.0
	far.unpack(news, 0, Vector3.ZERO)
	far.aloft = false
	for i in 40:
		far.mirror(1.0 / 60.0)
	ok(absf(far.global_position.x - news[0]) < 0.1 and String(far._anim.current_animation) in ["soar", "run", "dive"], "a friend sees it fly")
	far.take_over()
	ok(far.aloft, "and it flies on when the friend takes over")
	# Down on the rocks
	g.state = 1
	g._t = 60.0
	for c in g.members:
		c.timer = randf() * 4.0
	await wait(45.0)
	var down: Array = g.members.filter(func(c) -> bool: return not c.aloft)
	ok(down.size() >= g.members.size() - 1, "they sit down on the rocks (%d of %d)" % [down.size(), g.members.size()])
	ok(down.all(func(c) -> bool: return absf(c.global_position.y - zoo.ground_y(c.global_position, c.global_position.y)) < 0.4), "and stand on them")
	stand(down[0].global_position + Vector3(5, 0, 0), Vector3(5, 0, 0))
	hero.global_position.y = down[0].global_position.y
	await wait(4.0)
	ok(g.members.all(func(c) -> bool: return c.aloft), "all take off when somebody comes close")
	# Shot at, they dive at the hero
	g._soar_at(0)
	stand(ashore(g._drafts[0]))
	for i in 40:
		if g.members[0].dist_to(hero.global_position) < 50.0:
			break
		g._t = 50.0
		await wait(1.0)
	var before: float = hero.health.hp
	g.members[0].health.take_damage(10.0, false, Vector3.ZERO, "blaster")
	ok(g.state == 3, "one is hit: the flock attacks")
	await wait(14.0)
	ok(hero.health.hp < before and hero.health.hp > 0.0, "and gets the hero with its claws (%d of %d left)" % [hero.health.hp, before])
	hero.health.reset()
	var first: Node3D = g.members[0]
	first.health.take_damage(500.0, false, Vector3.ZERO, "blaster")
	await wait(6.0)
	ok(first.is_dead and first.global_position.y - zoo.ground_y(first.global_position, first.global_position.y) < 1.0, "a dead one falls down")
	g.members[1].health.take_damage(40.0, false, Vector3.ZERO, "blaster")
	g.members[2].health.take_damage(40.0, false, Vector3.ZERO, "blaster")
	ok(g.state == 4, "after some losses they flee")
	await wait(12.0)
	ok(g.centre().distance_to(hero.global_position) > 60.0, "far away")


func play_slagback() -> void:
	await to_ignis()
	var g := group("slagback")
	var purse: int = hero.stats.credits
	hero.stats.credits = 120
	stand(g.home + Vector3(35, 0, 0))
	await wait(1.0)
	stand(g.home + Vector3(35, 0, 0))
	var seen := {}
	var brought := [false]
	await wait(100.0, func() -> void:
		g._steal_cd = 99.0
		for c in g.members:
			seen[String(c._anim.current_animation)] = true
			brought[0] = brought[0] or c.carrying)
	for clip in ["graze", "walk", "rest"]:
		ok(seen.has(clip), "slagbacks use " + clip)
	ok(brought[0], "one carries scrap home")
	# Somebody comes: a ball that hardly anything hurts, and that rolls away
	var c: Node3D = g.living()[0]
	for i in 60:
		stand(c.global_position + Vector3(4.5, 0, 0), Vector3(3, 0, 0))
		await physics_frame
	ok(g._job[c] == 3 and String(c._anim.current_animation) == "curl", "it rolls up when somebody comes near")
	var hp: float = c.health.hp
	c.health.take_damage(20.0, false, Vector3.ZERO, "blaster")
	ok(hp - c.health.hp < 6.0, "the ball takes little harm (%.0f of 20)" % (hp - c.health.hp))
	var at: Vector3 = c.global_position
	await wait(3.0)
	ok(c.dist_to(at) > 5.0, "and rolls away (%.0f m)" % c.dist_to(at))
	# The thief
	stand(g.home + Vector3(9, 0, 0))
	await wait(16.0)
	hero.set_physics_process(false)
	g._steal_cd = 0.0
	var t := [0.0]
	await wait(60.0, func() -> void:
		stand(hero.global_position)
		if g._loot == 0:
			t[0] += 1.0 / 60.0)
	ok(hero.stats.credits == 108 or t[0] < 59.0, "one steals from a hero who stands still (after %.0f s, %d credits left)" % [t[0], hero.stats.credits])
	if g._loot > 0:
		stand(g.home + Vector3(2, 0, 0), Vector3(1, 0, 0))
		await wait(0.6)
	ok(hero.stats.credits == 120, "the credits come back (%d)" % hero.stats.credits)
	g._steal(g.living()[1])
	ok(hero.stats.credits == 108, "stolen again")
	g.set_awake(false)
	ok(hero.stats.credits == 120, "nothing is lost when the hero leaves")
	hero.stats.credits = purse


# Everybody lives for five minutes. Nobody may leave the allowed land, sink, float or hang still while wanting to move.
func play_long() -> void:
	stand(Vector3(0, 0, 0))
	hero.visible = false
	for g in zoo.groups:
		g.kind = g.kind.duplicate()
		g.kind["wake"] = 5000.0
	await wait(1.0)
	var bad_place := {}
	var bad_y := {}
	var stuck := {}
	var last := {}
	var still := {}
	var tick := [0]
	await wait(300.0, func() -> void:
		tick[0] += 1
		if tick[0] % 60 != 0:
			return
		for g in zoo.groups:
			if g.habitat["species"] == "jawa":
				continue  # they ride in their sandcrawler, tests/play_jawas.gd watches them
			for c in g.members:
				if c.is_dead or c.hidden or c.get("aloft") == true:
					still[c] = 0
					continue
				var p: Vector3 = c.global_position
				if zoo.is_forbidden(p.x, p.z) and not zoo.is_forbidden(g.habitat["home"].x, g.habitat["home"].y):
					bad_place[c.name] = p
				var feet: float = c._footing(p, p.y)  # swimmers hang in the water
				if absf(p.y - feet) > 0.6 and not (c.get("aloft") == false and absf(p.y - zoo.surface(p)) < 0.2):  # Mistwings sleep on it
					bad_y[c.name] = p
				still[c] = still.get(c, 0) + 1 if c.wants_to_go() and not c.is_busy() and last.has(c) and c.dist_to(last[c]) < 0.05 else 0
				if still[c] > 8:
					stuck[c.name] = [p, g.get("state"), c.goal, c.moving]
				last[c] = p)
	ok(bad_place.is_empty(), "nobody strays into the city or mission sites %s" % str(bad_place))
	ok(bad_y.is_empty(), "everybody stands on the ground %s" % str(bad_y))
	ok(stuck.is_empty(), "nobody hangs for more than 8 s %s" % str(stuck))
	var dead := {}
	for g in zoo.groups:
		dead["%s %s" % [g.habitat["species"], g.habitat["home"]]] = "%d of %d" % [g.living().size(), g.members.size()]
	print("  alive after five minutes: ", dead)
	hero.visible = true


# Script time per physics tick on this machine; not a frame rate. Must run last: it sends every group to sleep
func play_cost() -> void:
	var g := group("bantha")
	await visit(g, 30.0)
	stand(g.centre() + Vector3(25, 0, 0))
	await wait(1.0)
	await _clock("one herd, 25 m away")
	for each in zoo.groups:
		each.kind = each.kind.duplicate()
		each.kind["wake"] = 5000.0
	await wait(1.0)
	await _clock("all animals of the planet awake")
	stand(Vector3.ZERO)
	for each in zoo.groups:
		each.kind["wake"] = 1.0
	await wait(1.0)
	await _clock("everybody asleep")
	ok(true, "measured")


func _clock(what: String) -> void:
	zoo.set_physics_process(false)
	var times: Array[int] = []
	for i in 600:
		await physics_frame
		var t0 := Time.get_ticks_usec()
		zoo._physics_process(1.0 / 60.0)
		times.append(Time.get_ticks_usec() - t0)
	zoo.set_physics_process(true)
	times.sort()
	var sum := 0
	for t in times:
		sum += t
	print("  %s: %.3f ms on average, %.3f ms in the slowest 1%%" % [what, sum / 600000.0, times[594] / 1000.0])


# ---------------------------------------------------------------- Virelia

func to_virelia() -> void:
	load("res://scripts/creatures/flock_mind.gd").calm_weather = true  # the Hush comes by the clock
	world._switch_active_planet_surface("virelia")
	zoo = load("res://scripts/creatures/creature_world.gd").of["virelia"]
	await wait(0.3)


# A hart that stands right at the edge of a root, turned every way, gets on
func play_roots() -> void:
	await to_virelia()
	hero.visible = false
	await wait(1.0)
	var c: Node3D = group("lanternhart").members[0]
	zoo.set_physics_process(false)
	await physics_frame
	var hung := 0
	for k in 24:
		c.take_over()
		c.global_position = Vector3(-75.5 + randf_range(-0.2, 0.2), 4.2, 344.4 + randf_range(-0.2, 0.2))
		c.global_position.y = zoo.ground_y(c.global_position, 4.2)
		c.rotation.y = TAU * k / 24.0
		var at: Vector3 = c.global_position
		var still := 0
		var most := 0
		for i in 60 * 12:
			c.goal = Vector3(-78.8, 4.1, 345.6)
			c.pace = 1.2
			c.tick(1.0 / 60.0)
			still = still + 1 if c.dist_to(at) < 0.05 and c.wants_to_go() else 0
			at = at if still > 0 else c.global_position
			most = maxi(most, still)
		hung += 1 if most > 60 * 8 else 0
	ok(hung == 0, "no hart hangs at a root (%d of 24)" % hung)
	zoo.set_physics_process(true)


func play_virelia() -> void:
	await to_virelia()
	await play_land()
	await play_long()


# What a group does in this time: states and clips
func watch(g: RefCounted, sec: float, each: Callable = Callable()) -> Dictionary:
	var seen := {}
	await wait(sec, func() -> void:
		seen[g.state] = true
		for c in g.members:
			if c.visible:
				seen[String(c._anim.current_animation)] = true
		if each.is_valid():
			each.call())
	return seen


func play_lanternhart() -> void:
	await to_virelia()
	hero.stats.tamed_animals.clear()
	for each in zoo.groups:
		zoo.helped(each)
		if each.habitat["species"] == "hushcat":
			each.hunger = 9999.0
	var g := group("lanternhart")
	await visit(g, 70.0)
	hero.visible = false  # nobody there
	await wait(0.2)
	ok(g._bank != Vector3.INF and not zoo.is_lava(g._bank), "the herd knows a place to drink, %.0f m from home" % (g._bank - g.home).length())
	g.state = 0
	g._t = 100.0
	g._drink_t = 90.0
	g._spar_t = 1.0
	var seen := await watch(g, 60.0)
	for clip in ["graze", "walk", "alert", "attack"]:
		ok(seen.has(clip), "lanternharts use " + clip)
	ok(g._round >= 4 or g._spar_t > 60.0, "two of them crossed antlers (%d rounds)" % g._round)
	g.state = 0
	g._t = 100.0
	g._drink_t = 0.0
	await wait(1.0)
	ok(g.state == 10, "then they go to drink")
	var wet := [0]
	await wait(g._t, func() -> void: wet[0] = maxi(wet[0], g.members.filter(func(c) -> bool: return c.dist_to(g._bank) < 9.0 and String(c._anim.current_animation) == "graze").size()))
	ok(wet[0] >= 2, "%d drink at the same time" % wet[0])
	# Lights
	g.state = 0
	g._t = 100.0
	var c: Node3D = g.members[0]
	stand(c.global_position + Vector3(25, 0, 0))
	await wait(3.0)
	c.act = &"graze"
	await wait(1.0)
	var lit: float = g.members.map(func(m) -> float: return m._lamp[0].emission_energy_multiplier).max()
	shoot(g.centre())
	var top := [0.0]
	seen = await watch(g, 7.0, func() -> void:
		for m in g.members:
			top[0] = maxf(top[0], m._model.position.y))
	ok(seen.has(5) and seen.has("run") and seen.has("jump"), "a shot makes them run and leap (%.1f m high)" % top[0])
	ok(top[0] > 1.2 and lit > 0.4 and g.members.any(func(m) -> bool: return m._lamp[0].emission_energy_multiplier < 0.2), "and their lanterns go out (%.2f before)" % lit)
	hero.visible = true
	# Taming, like every other animal that can be ridden
	g._t = 0.1
	await wait(14.0)
	g.state = 0
	g._t = 200.0
	g.calm_player = 1.0
	fodder(3)
	var t: Node3D = await creep(g)
	ok(t.dist_to(hero.global_position) < 4.4, "somebody who crouches gets close (%.1f m)" % t.dist_to(hero.global_position))
	for i in 3:
		beside(t)
		ok(offered().begins_with("Feed"), "meal %d: %s" % [i + 1, offered()])
		keeper.use()
		await wait(6.6 if i < 2 else 3.0, func() -> void: beside(t))
	ok(hero.stats.tamed_animals.has("lanternhart") and keeper._pets.has("lanternhart"), "and it is tame")


func play_lantern_ride() -> void:
	await to_virelia()
	hero.stats.tamed_animals = PackedStringArray(["lanternhart"])
	stand(Vector3(-60, 0, 400))
	await wait(0.6)
	await _ride_test("lanternhart", 22.0, 15.0, 6.0)


func play_mistwing() -> void:
	await to_virelia()
	for n in 5:
		var each := group("mistwing", n)
		stand(each.home + Vector3(60, 0, 0))
		await wait(0.5)
		print("  note: lake %d: %d rounds, %d places to sleep" % [n, each._drafts.size(), each._seats.size()])
		ok(each._drafts.all(func(p: Vector3) -> bool: return zoo.is_lava(p)) and each._seats.size() >= each.members.size(), "they have water to circle over and places to sleep")
	var g := group("mistwing")
	stand(g.home + Vector3(50, 0, 0))
	await wait(1.0)
	g._soar_at(0)
	g._skim_t = 2.0
	g._visit_cd = 99.0
	for c in g.members:
		c.launch()
	var low := [INF, 0.0]
	var jump := [0.0]
	var last := {}
	await wait(6.0)
	g._call_t = 0.0
	var sang := [0, 0.0]
	var seen := await watch(g, 30.0, func() -> void:
		g._t = 50.0
		var loud: int = g.members.filter(func(c) -> bool: return c._voice.playing).size()
		sang[0] = maxi(sang[0], loud)
		for c in g.members:
			sang[1] = maxf(sang[1], c._lamp[0].emission_energy_multiplier)
			var up: float = c.global_position.y - zoo.surface(c.global_position)
			low[0] = minf(low[0], up)
			low[1] = maxf(low[1], up)
			if last.has(c):
				jump[0] = maxf(jump[0], c.global_position.distance_to(last[c]))
			last[c] = c.global_position)
	ok(seen.has("soar") and seen.has("run") and low[0] > 0.5 and low[0] < 3.0 and low[1] < 40.0, "they glide and beat their wings, one skims the water (%.1f to %.1f m)" % low)
	ok(jump[0] < 0.5, "without jumps (%.2f m in one tick at most)" % jump[0])
	ok(sang[0] >= 2 and sang[1] > 2.0, "%d sing together, and their lights answer (%.1f)" % sang)
	# A visitor who keeps still
	var shore: Vector3 = ashore(g._drafts[0])
	stand(shore)
	g._visit_cd = 0.0
	g._fear = 0.0
	var close := [INF]
	await wait(28.0, func() -> void:
		g._t = 50.0
		for c in g.members:
			close[0] = minf(close[0], c.global_position.distance_to(hero.global_position)))
	ok(close[0] < 8.0 and close[0] > 1.5, "one comes to look at a hero who keeps still (%.1f m)" % close[0])
	# Asleep on the water
	stand(g.home + Vector3(90, 0, 0))
	g.state = 1
	g._t = 90.0
	for c in g.members:
		c.timer = randf() * 4.0
	await wait(50.0)
	var down: Array = g.members.filter(func(c) -> bool: return not c.aloft)
	ok(down.size() >= g.members.size() - 1, "they come down to sleep (%d of %d)" % [down.size(), g.members.size()])
	ok(down.all(func(c) -> bool: return c.global_position.y > zoo.surface(c.global_position) - 0.1), "on the water or on rocks, not below")
	# Shot at, they leave and hurt nobody
	stand(ashore(g._drafts[0]))
	var hp: float = hero.health.hp
	g.members[0].health.take_damage(10.0, false, Vector3.ZERO, "blaster")
	await wait(12.0)
	ok(g.centre().distance_to(hero.global_position) > 55.0 and hero.health.hp == hp, "one is hit: all of them leave (%.0f m), and hurt nobody" % g.centre().distance_to(hero.global_position))


# Turns the camera of the hero to this place, or away from it
func look(at: Vector3, away: bool = false) -> void:
	var to: Vector3 = at - hero.global_position
	to.y = 0.0
	hero.rotation.y = atan2(-to.x, -to.z) + (PI if away else 0.0)
	hero.set("_yaw", hero.rotation.y)
	var cam := root.get_camera_3d()
	cam.look_at(Vector3(at.x, cam.global_position.y - 0.4, at.z) if not away else cam.global_position - to)


func play_hushcat() -> void:
	await to_virelia()
	var g := group("hushcat")
	var cat: Node3D = g.members[0]
	stand(g.home + Vector3(60, 0, 0))
	await wait(1.0)
	# It follows somebody who does not turn round, and jumps
	var start := func(dist: float) -> void:
		hero.health.reset()
		cat.health.reset()
		g.fear = 0.0
		g._bored = 0.0
		g._tries = 0
		g._stare = 0.0
		g.hunger = 999.0
		cat.place(zoo.open_spot(hero.global_position, hero.global_basis.z, dist))
		g.state = 1
		g._t = 60.0
	var field: Vector3 = zoo.open_spot(g.home, Vector3.RIGHT, 20.0)
	stand(field)
	start.call(20.0)
	var hp: float = hero.health.hp
	var seen := await watch(g, 28.0, func() -> void: if g.state != 6: look(cat.global_position, true))
	ok(seen.has(3) and seen.has("dive"), "a hushcat creeps up behind somebody who does not look")
	ok(seen.has("jump") and hero.health.hp < hp and hero.health.hp > hp * 0.5, "jumps, and strikes once (%.0f of %.0f left)" % [hero.health.hp, hp])
	ok(seen.has(6), "then it is off")
	# It freezes while it is looked at, and gives up
	stand(field)
	start.call(18.0)
	g.state = 3
	look(cat.global_position, true)
	await wait(1.5)
	var was: Vector3 = cat.global_position
	hp = hero.health.hp
	look(cat.global_position)
	await wait(0.5)
	was = cat.global_position
	await wait(1.5, func() -> void: look(cat.global_position))
	ok(cat.dist_to(was) < 0.6 and g.state == 3 and g._stare > 0.5, "it does not move while somebody looks at it (%.1f m)" % cat.dist_to(was))
	seen = await watch(g, 5.0, func() -> void: look(cat.global_position))
	ok(seen.has(6) and hero.health.hp == hp, "and slips away from a long stare")
	# One hit is enough
	g.state = 3
	cat.health.take_damage(20.0, false, Vector3.ZERO, "blaster")
	ok(g.state == 6, "hurt, it leaves at once")
	# The hunt for Lanternharts
	hero.visible = false
	var herd := group("lanternhart")
	stand(herd.home + Vector3(40, 0, 0))
	await wait(1.0)
	herd.settle()
	herd.state = 0
	herd._t = 200.0
	await wait(1.0)
	g.fear = 0.0
	cat.place(zoo.open_spot(herd.centre(), Vector3.RIGHT, 32.0))
	g.hunger = 0.0
	g.state = 1
	g._bored = 99.0
	var low := [false]
	var both := [false, INF]
	await wait(45.0, func() -> void:
		g.awake = true
		low[0] = low[0] or (cat.low and g.state == 4)
		both[1] = minf(both[1], herd.nearest(cat.global_position, herd.members).dist_to(cat.global_position))
		both[0] = both[0] or herd.state == 5)
	ok(low[0], "it stalks a herd of lanternharts")
	ok(both[0], "which flees when it sees it (%.1f m)" % both[1])
	print("  note: lanternharts left: %d of %d" % [herd.living().size(), herd.members.size()])
	hero.visible = true


func play_brookling() -> void:
	await to_virelia()
	for n in 5:
		var each := group("brookling", n)
		stand(each.home + Vector3(40, 0, 0))
		await wait(0.3)
		print("  note: family %d: %d places in the water, %d on the bank" % [n, each._pools.size(), each._banks.size()])
		ok(each._pools.size() >= 8 and each._banks.size() >= 3, "a brookling family has water and a bank")
	var g := group("brookling", 2)
	stand(g.home + Vector3(-45, 0, 0))
	await wait(0.5)
	hero.visible = false
	g._chase_cd = 25.0
	var deep := [INF, 0]
	var seen := await watch(g, 150.0, func() -> void:
		for c in g.members:
			if c.hidden:
				deep[1] += 1
			elif c.afloat:
				deep[0] = minf(deep[0], c.global_position.y - zoo.liquid(c.global_position.x, c.global_position.z)))
	for clip in ["soar", "dive", "curl", "run", "walk"]:
		ok(seen.has(clip), "brooklings use " + clip)
	ok(deep[1] > 60 and deep[0] > -0.45, "they go under for a while, and float at the surface otherwise (%.2f)" % deep[0])
	# A quiet visitor gets a visit and a present
	hero.visible = true
	hero.stats.credits = 100
	g._scare = 0.0
	g._gift_hour = -1
	stand(g._banks[0])
	hero.is_crouching = true
	var near := [INF]
	await wait(50.0, func() -> void:
		for c in g.members:
			if not c.hidden:
				near[0] = minf(near[0], c.dist_to(hero.global_position)))
	ok(near[0] < 4.5, "one comes close to somebody who sits still (%.1f m)" % near[0])
	ok(hero.stats.credits == 115, "and brings a stone, once (%d credits)" % hero.stats.credits)
	# Noise
	hero.is_crouching = false
	shoot(g.centre())
	await wait(7.0)
	ok(g.members.filter(func(c) -> bool: return c.hidden).size() >= g.members.size() - 1, "a shot: all of them are under water")
	stand(g.home + Vector3(-60, 0, 0))
	await wait(18.0)
	ok(g.members.any(func(c) -> bool: return not c.hidden), "later they look out again")
