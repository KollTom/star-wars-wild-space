extends SceneTree

# The camps on Kessara: room for a body at every spot, tents one can walk into, solid things, people on their feet,
# camps on the map only after they were seen, and a trader nobody can get rich with.
#   godot --headless --fixed-fps 60 --path . -s tests/check_kessara_camps.gd
# Exits 1 if something is wrong.

# Ways a hero must be able to walk: camp, from, to (x, z from the centre)
const WAYS: Array = [
	["ridgefire", Vector2(0.0, 17.0), Vector2(0.0, 9.0)], ["ridgefire", Vector2(0.0, -4.6), Vector2(0.0, -9.5)],
	["ridgefire", Vector2(-4.9, -2.7), Vector2(-9.3, -5.2)], ["ridgefire", Vector2(4.9, -2.7), Vector2(9.3, -5.2)],
	["longsled", Vector2(0.0, -4.4), Vector2(0.0, -7.4)], ["longsled", Vector2(-6.0, -1.0), Vector2(-9.6, -1.0)],
	["longsled", Vector2(6.0, -2.4), Vector2(9.6, -2.4)], ["herder", Vector2(6.2, -0.4), Vector2(8.1, -2.3)],
]
# Things that stop a hero: camp, from, to
const WALLS: Array = [
	["ridgefire", Vector2(0.0, -17.0), Vector2(0.0, -12.0), "lodge"], ["ridgefire", Vector2(-9.0, 1.5), Vector2(-10.3, 6.0), "drying rack"],
	["ridgefire", Vector2(3.0, -4.0), Vector2(6.0, -5.2), "barrels"], ["ridgefire", Vector2(4.4, 9.5), Vector2(4.4, 5.0), "bench"],
	["ridgefire", Vector2(-17.5, -3.0), Vector2(-12.5, -3.0), "windbreak"],
	["longsled", Vector2(0.0, -16.0), Vector2(0.0, -11.0), "hall"], ["longsled", Vector2(-13.5, 12.5), Vector2(-9.9, 6.0), "sled"],
	["longsled", Vector2(5.2, -7.5), Vector2(5.2, -3.0), "barrel"], ["herder", Vector2(-5.5, -24.0), Vector2(-5.5, -19.0), "pen"],
	["herder", Vector2(-4.0, 3.2), Vector2(-9.5, 4.4), "trough"],
]
const LYING: PackedStringArray = ["sleep", "sit", "sit_warm"]

var world: Node3D
var hero: CharacterBody3D
var camps: GDScript
var land: GDScript
var failed := 0
var passed := 0


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
	print("  ok   " if cond else "  FAIL ", what)


func place(id: String, x: float, z: float, y: float = 0.0) -> Vector3:
	return (world.find_child("Camp_" + id, true, false) as Node3D).global_position + camps.at(id, Vector3(x, y, z))


# What a hero's body touches there, above the height of a step
func touching(at: Vector3, radius: float) -> bool:
	var body := CylinderShape3D.new()
	body.radius = radius
	body.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	q.transform.origin = at + Vector3(0.0, 1.0, 0.0)
	return not world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# Pushes the hero's own capsule along; true when it arrives
func walk(id: String, from: Vector2, to: Vector2) -> bool:
	hero.global_position = place(id, from.x, from.y, 0.15)
	await physics_frame
	var goal: Vector3 = place(id, to.x, to.y)
	for i in 400:
		var d := Vector3(goal.x - hero.global_position.x, 0.0, goal.z - hero.global_position.z)
		if d.length() < 0.25:
			return true
		hero.velocity = d.normalized() * 3.0 + Vector3(0.0, -4.0, 0.0)
		hero.move_and_slide()
		await physics_frame
	return false


func _run() -> void:
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	camps = load("res://scripts/worlds/kessara_camps.gd")
	land = load("res://scripts/worlds/kessara_terrain_builder.gd")
	hero = world._hero
	hero.set_physics_process(false)
	for n in get_nodes_in_group("enemies"):
		n.process_mode = Node.PROCESS_MODE_DISABLED

	# Found only when one comes near
	var st: RefCounted = hero.stats
	for k: String in st.taken_loot.keys():
		if k.begins_with("camp_met_"):
			st.taken_loot.erase(k)
	ok(camps.map_markers(st).is_empty(), "no camp on the map at first")
	for id: String in ["ridgefire", "longsled"]:
		var c: Vector2 = camps.centre(id)
		hero.global_position = Vector3(c.x + 110.0, land.sample_height(c.x + 110.0, c.y) + 1.0, c.y)
		for i in 90:
			await physics_frame
		var before: int = camps.map_markers(st).size()
		hero.global_position = place(id, 50.0, 0.0, 1.0)
		for i in 90:
			await physics_frame
		ok(camps.map_markers(st).size() == before + 1 and world._gather_mission_map_markers().any(func(m: Dictionary) -> bool: return m["pos"] == c), id + " comes on the map when the hero is near")

	for id: String in camps.CAMPS:
		hero.global_position = place(id, 0.0, 25.0, 20.0)
		for i in 5:
			await physics_frame
		for s: String in camps.CAMPS[id]["spots"]:
			var spot: Array = camps.CAMPS[id]["spots"][s]
			if spot[2] in LYING:
				continue
			var p: Vector3 = place(id, spot[0].x, spot[0].z)
			ok(not touching(p, 1.1 if spot[2] == "talk" else 0.35), "%s: room at %s" % [id, s])
		for p: Array in camps.CAMPS[id]["people"] + camps.CAMPS[id]["hunters"]:
			ok([p[3]].all(func(s: String) -> bool: return camps.CAMPS[id]["spots"].has(s)) and p[4].all(func(s: String) -> bool: return camps.CAMPS[id]["spots"].has(s)), "%s knows where to go" % p[0])
			ok(ResourceLoader.exists("res://assets/models/characters/town_%s.glb" % p[1]), "%s has a body" % p[0])
		for p: Array in camps.CAMPS[id]["people"]:
			var npc: Node3D = null
			for n in world.find_child("Camp_" + id, true, false).get_children():
				if "display_name" in n and n.display_name == p[0]:
					npc = n
			ok(npc != null and absf(npc.global_position.y - place(id, npc.position.x, npc.position.z).y) < 0.3, "%s stands on the ground" % p[0])
	for w: Array in WAYS:
		ok(await walk(w[0], w[1], w[2]), "%s: walks from %s to %s" % w)
	for w: Array in WALLS:
		ok(not await walk(w[0], w[1], w[2]), "%s: %s is solid" % [w[0], w[3]])

	_trade(st)
	print("Camps: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _trade(st: RefCounted) -> void:
	var ui: GDScript = load("res://scripts/ui/bounty_vendor_ui.gd")
	var town: Dictionary = {"jerky": 90, "milk": 110, "fodder": 60}
	town.merge(ui.BUY_PRICES)
	for g: Array in ui.CAMP_GOODS:
		ok(g[3] > town[g[0]], "%s costs more than in town" % g[1])
		ok(g[3] > ui.SELL_PRICES.get(g[0], 0), "nobody pays more for %s than the camp takes" % g[1])
	for m: String in ui.SELL_PRICES:
		ok(roundi(ui.SELL_PRICES[m] * ui.CAMP_PAYS) < mini(ui.BUY_PRICES.get(m, 9999), roundi(ui.SELL_PRICES[m] * 0.6)), "the camp pays less for %s than the town" % m)
	world.open_camp_trade()
	st.credits = 1000
	st.resources["durasteel"] = 0
	var bag: int = st.gear_inventory.size()
	for title: String in ["Beast Fodder", "Durasteel —", "Your Durasteel"]:
		world._bv_ui._refresh()
		for row in world._bv_ui._list_box.get_children():
			if not row.is_queued_for_deletion() and (row.get_child(0) as Label).text.begins_with(title):
				(row.get_child(1) as Button).pressed.emit()
				break
	ok(st.credits == 1000 - 70 - 70 + 8 and st.resources["durasteel"] == 0 and st.gear_inventory.size() == bag + 1, "buys fodder and a plate, sells the plate at a loss (%d credits left)" % st.credits)
