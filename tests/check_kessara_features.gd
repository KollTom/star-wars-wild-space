extends SceneTree

# Walks to every Kessara feature from the hero spawn (hero capsule, step height and slope limit)
# and stands there to see whether the game offers the right prompt next to the right model.
#   godot --headless -s tests/check_kessara_features.gd
# Exits 1 if anything is missing, unreachable or prompts in the wrong place.

const CELL := 0.5
const SHIFT := 0.13  # keeps grid lines off walls and deck edges, which sit on round numbers
const STEP_UP := 0.58
const MAX_DROP := 3.0
const MIN_FLOOR_Y := 0.616  # cos(52 deg), HeroController.floor_max_angle
const MAX_NODES := 60000
const NEIGHBOURS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

# prompt id -> key in KessaraPlaces.CITY
const STATIONS := {
	"sabacc": "sabacc", "bounties": "bounties", "vendor": "vendor", "munitions_stall": "munitions_stall",
	"food_stall": "food_stall", "black_market": "black_market", "curio_stall": "curio_stall",
	"shipyard_broker": "shipyard_broker", "slicing_terminal": "slicing_terminal", "mission_table": "mission_table",
	"terminal": "shipyard_terminal", "workbench": "workbench", "shrine": "shrine",
	"speeder_terminal": "speeder_terminal",
}
const CITY_CRATES := ["bazaar crate", "canyon supply", "imperial cache", "docking crate"]
const CITY_LOCKERS := ["Terrace Resident Locker", "West Quarter Supply Chest", "East Quarter Locker", "Customize Appearance (Exile Quarters Mirror)"]
const TALKERS := ["Moisture Trader", "Twi'lek Pathfinder", "Canyon Watcher", "Rim Outfitter", "Upper Terrace Trader", "Bazaar Grocer", "Bounty Scout", "Corellian Gambler"]
const HOOKS := {"Moisture Trader": "q_first_blaster", "Rim Outfitter": "q_first_blaster", "Twi'lek Pathfinder": "q_grapple_rig", "Bounty Scout": "q_canyon_speeder", "Corellian Gambler": "q_smuggler_freighter"}
# Everything that must exist in each outer region: lockers, crates, resources, people (name -> count)
const REGION_FEATURES := {
	"crimson_mesa": {"locker": "Homestead Supply Locker", "crate": "mesa cache", "npcs": {"Moisture Farmer": 1, "Mesa Mechanic": 1}},
	"dune_oasis": {"locker": "Oasis Waystation Chest", "npcs": {"Oasis Pathfinder": 1, "Water Trader": 1}},
	"shrine_north": {"locker": "Hermit's Kyber Reliquary", "shrine": true, "npcs": {"Sanctuary Hermit": 1}},
	"great_gorge": {"locker": "Scavenger Salvage Bench", "crate": "wreck cache", "npcs": {"Gorge Scavenger": 1, "Gorge Raider": 2, "Stranded Salvager": 1}},
	"imp_bunker": {"locker": "Imperial Relay Console (clear Heat)", "npcs": {"Stormtrooper": 2, "Ridge Commander": 1, "Bunker Turret": 1, "Imperial Deserter": 1}},
	"bone_dunes": {"locker": "Smuggler Stash Locker", "crate": "smuggler cache", "npcs": {"Dune Smuggler": 1, "Bone Collector": 1}},
	"watchtower": {"locker": "Ranger Lookout Crate", "npcs": {"Windsteppe Ranger": 1}},
}

var world: Node3D
var hero: CharacterBody3D
var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var body := PhysicsShapeQueryParameters3D.new()
var edges: Dictionary = {}  # node key -> Array of [key, pos]; shared by all searches
var places: GDScript
var terrain: GDScript
var passed := 0
var failed: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func ok(cond: bool, what: String) -> bool:
	if cond:
		passed += 1
	else:
		failed.append(what)
		print("FAIL ", what)
	return cond


func _run() -> void:
	await process_frame
	places = load("res://scripts/worlds/kessara_places.gd")
	terrain = load("res://scripts/worlds/kessara_terrain_builder.gd")
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for i in 4:
		await physics_frame
	hero = world.get("_hero")
	var city: Dictionary = places.CITY
	var spawn: Vector3 = hero.global_position
	ok(spawn.distance_to(city["hero_spawn"]) < 1.5, "hero starts at hero_spawn (is at %s)" % spawn)
	# Freeze the world: people stand at their posts, only the prompt code is driven by hand
	for n in world.find_children("*", "", true, false) + [world]:
		n.set_process(false)
		n.set_physics_process(false)
	hero.collision_layer = 0
	var speeder: CollisionObject3D = world.get("_active_speeder")
	speeder.visible = false
	speeder.collision_layer = 0
	world.get("_active_ship").visible = false
	await physics_frame
	space = root.world_3d.direct_space_state
	ray.collision_mask = 1
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.3
	body.shape = cap
	body.collision_mask = 1

	var start: Variant = _floor_at(spawn.x, spawn.z, spawn.y)
	if not ok(start != null, "hero spawn stands on solid ground"):
		_finish()
		return
	var booths: Dictionary = world.get("_booth_nodes")

	for id: String in STATIONS:
		var pos: Vector3 = city[STATIONS[id]]
		if booths.has(id):
			var m := booths[id] as Node3D
			ok(m != null and Vector2(m.global_position.x - pos.x, m.global_position.z - pos.z).length() < 0.8, "%s model stands at its place" % id)
		_visit(id, start, pos, id)
	_visit("speeder_terminal north", start, city["speeder_terminal_north"], "speeder_terminal")
	_visit("barkeep", start, city["npcs"]["Cantina Barkeep"]["pos"], "barkeep")
	for v: Vector3 in city["vaporators"]:
		_visit("vaporator %s" % v, start, v, "vaporator")
	for n in ["pad_ship", "speeder_bay", "speeder_bay_north", "exile_quarters_spawn", "coop_spawn", "pad_respawn"]:
		_visit(n, start, city[n], "", 3.0)

	var hub: Node3D = world.get("_mos_vespera_hub")
	for label: String in CITY_CRATES:
		_visit_node("crate " + label, start, _find("salvage_crates", "crate_label", label, hub), "salvage_crate")
	for label: String in CITY_LOCKERS:
		_visit_node("locker " + label, start, _find_locker(label), "house_locker")
	for who: String in city["npcs"]:
		var npc := _find("force_pushable", "display_name", who, hub)
		var want := "npc_talk" if who in TALKERS else ("r4_ping" if who == "R4-K7" else ("gonk_charge" if who == "GNK-7" else ""))
		_visit_node("person " + who, start, npc, want)
		if npc != null and HOOKS.has(who):
			ok(npc.get("mission_hook_id") == HOOKS[who], "%s keeps mission hook %s" % [who, HOOKS[who]])
		if npc != null and city["npcs"][who].has("patrol"):
			for off: Vector3 in city["npcs"][who]["patrol"]:
				_visit("%s patrol %s" % [who, off], start, hub.to_global(city["npcs"][who]["pos"]) + off, "", 1.5)

	ok(world.has_method("_clamp_above_surface") and get_nodes_in_group("force_telekinesis_props").size() >= 12, "12 Force-movable props")

	# Missions done on foot: there and back again
	for spot: String in places.MISSION_SPOTS:
		var p: Vector2 = places.MISSION_SPOTS[spot]["pos"]
		var at := Vector3(p.x, terrain.sample_height(p.x, p.y), p.y)
		var there: Variant = _visit(spot, start, at, "", 1.0)
		if there != null:
			ok(not _path(there, start, 1.0).is_empty(), "%s: can walk back to spawn" % spot)

	# Capital drydock, then the outer regions: walk there once, look around from the arrival point
	var dock_term: Vector3 = (hub.get_node("CapitalFleetDock") as Node3D).get_meta("terminal_world_pos")
	# The way up is the ramp on the far side, so go there first instead of searching along the deck wall
	var ramp := hub.get_node("CapitalFleetDock/BoardingRamp") as Node3D
	var foot: Vector3 = ramp.global_position
	var on_ramp: Variant = _visit("drydock ramp", start, Vector3(foot.x - 34.0, terrain.sample_height(foot.x - 34.0, foot.z), foot.z), "", 6.0)
	if on_ramp != null:
		_visit("capital_terminal", on_ramp, dock_term, "capital_terminal", 3.5)
		_visit_stop("capital_drydock", on_ramp)
	var foreman := _find("force_pushable", "display_name", "Drydock Foreman", hub)
	ok(foreman != null, "Drydock Foreman exists")
	# The canyon splits the land: the search would comb the whole west side before finding the bridge by itself
	_prompt_at(start)
	var over_bridge: Variant = start
	if places.USE_NEW:
		over_bridge = _visit("far side of the north-east bridge", start, Vector3(110.0, terrain.sample_height(110.0, -138.0), -138.0), "", 3.0)
	if over_bridge == null:
		over_bridge = start
	for rid: String in REGION_FEATURES:
		var f: Dictionary = REGION_FEATURES[rid]
		var c: Vector2 = terrain.REGIONS[rid]["pos"]
		var reg := world.find_child("Region_" + rid, true, false) as Node3D
		if not ok(reg != null, "region %s exists" % rid):
			continue
		_prompt_at(start)  # the world wraps around the hero, so bring every land piece back first
		var from: Vector3 = over_bridge if c.x > 200.0 else start
		if places.USE_NEW and rid == "great_gorge":  # walled in, the road comes down at the north end
			var mouth: Variant = _visit("road into the gorge", from, Vector3(503.0, terrain.sample_height(503.0, 36.0), 36.0), "", 3.0)
			from = mouth if mouth != null else from
		var arrive: Variant = _visit("region " + rid, from, Vector3(c.x, terrain.sample_height(c.x, c.y), c.y), "", 12.0)
		if arrive == null:
			continue
		_visit_stop(rid, arrive)
		_visit_node("%s locker" % rid, arrive, _find_locker(f["locker"]), "house_locker")
		if f.has("crate"):
			_visit_node("%s crate" % rid, arrive, _find("salvage_crates", "crate_label", f["crate"], reg), "salvage_crate")
		if f.has("shrine"):
			_visit_node("%s shrine" % rid, arrive, _find("force_shrines", "shrine_name", "Kessara Canyon Shrine", reg), "shrine")
		for who: String in f["npcs"]:
			var found := _all("force_pushable", "display_name", who, reg)
			ok(found.size() >= f["npcs"][who], "%s has %d %s" % [rid, f["npcs"][who], who])
			for n in found:
				_visit_node("%s %s" % [rid, who], arrive, n, "npc_talk" if n.get("can_talk") and not n.is_in_group("combat_enemies") else "")
	await _check_ores()
	_check_markers()
	_finish()


# Every smaller place has a speeder spawner, and the speeder it calls has room.
func _visit_stop(rid: String, from: Vector3) -> void:
	if not places.USE_NEW:
		return
	for vt: Dictionary in world.get("_vehicle_terminals"):
		if vt["label"] == places.SPEEDER_STOPS[rid][0]:
			_visit("%s speeder spawner" % rid, from, vt["term_pos"], "speeder_terminal")
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = BoxShape3D.new()
			room.shape.size = Vector3(4.0, 1.2, 2.0)
			room.collision_mask = 1
			room.transform.origin = vt["bay_pos"] + Vector3(0.0, 0.1, 0.0)
			ok(space.intersect_shape(room, 1).is_empty(), "%s speeder has room" % rid)
			return
	ok(false, "%s has a speeder spawner" % rid)


# Ores move about: every spot must lie free on the ground, and the prompt must follow the ore.
func _check_ores() -> void:
	var ores: Node3D = world.find_child("Ores", true, false)
	var kinds: Array = get_nodes_in_group("resource_nodes").filter(func(n: Node) -> bool: return ores.is_ancestor_of(n)).map(func(n: Node) -> String: return n.get("resource_type"))
	for kind: String in ["durasteel", "circuits", "tibanna", "beskar", "kyber"]:
		ok(kinds.has(kind), "Kessara has %s" % kind)
	var seen := {}
	for p in 31:
		hero.global_position = Vector3(0.0, 400.0, 0.0)  # far away, so that every ore moves
		ores.call("move_ores", p)
		for i in 3:
			await physics_frame
		for ore: StaticBody3D in get_nodes_in_group("resource_nodes").filter(func(n: Node) -> bool: return ores.is_ancestor_of(n)):
			var at: Vector3 = ore.global_position
			if seen.has(at.snapped(Vector3.ONE)):
				continue
			seen[at.snapped(Vector3.ONE)] = true
			var down := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 60.0, at + Vector3.DOWN * 2.0, 1, [ore.get_rid()])
			var hit := space.intersect_ray(down)
			ok(not hit.is_empty() and absf(hit.position.y - at.y) < 0.3, "%s at %s stands on open ground (%s)" % [ore.get("resource_type"), at.round(), hit.get("position", "nothing")])
			var room := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = 0.6
			room.shape = ball
			room.exclude = [ore.get_rid()]
			room.transform.origin = at + Vector3.UP * 1.3
			ok(space.intersect_shape(room, 1).is_empty(), "%s at %s has room" % [ore.get("resource_type"), at.round()])
			ok(_prompt_at(at + Vector3(1.2, 0.2, 0.0)) == "resource", "%s at %s can be harvested" % [ore.get("resource_type"), at.round()])
	ok(seen.size() == 57, "all 57 ore spots get used (%d)" % seen.size())


# Mission beacons and map pins must point at the thing they name, on the side of the wrapped world the hero is on.
func _check_markers() -> void:
	var catalog: GDScript = load("res://scripts/rpg/mission_catalog.gd")
	var beacon: Node3D = world.get("_mission_beacon_3d")
	var things: Array[Vector3] = []
	_prompt_at(hero.global_position)
	for g: String in ["force_pushable", "salvage_crates", "resource_nodes", "force_shrines"]:
		for n in get_nodes_in_group(g):
			things.append((n as Node3D).global_position)
	for id: String in STATIONS:
		things.append(places.CITY[STATIONS[id]])
	for mid: String in catalog.TRACK_A_MISSIONS:
		var m: Dictionary = catalog.TRACK_A_MISSIONS[mid]
		if str(m.get("planet", "kessara")) != "kessara":
			continue
		for s: Dictionary in m["steps"]:
			if not s.has("waypoint") or str(s.get("match_planet", "kessara")) != "kessara":
				continue
			var at: Vector3 = s["waypoint"]
			if at == Vector3.ZERO:
				continue
			var steps: Array = m["steps"].duplicate(true)
			for i in m["steps"].find(s):
				steps[i]["progress"] = int(steps[i].get("target", 1))
			hero.stats.active_missions = [{"mission_id": mid, "planet": "kessara", "title": m["title"], "steps": steps}] as Array[Dictionary]
			for hx: float in [0.0, -600.0]:  # from the west edge the gorge is nearer across the seam
				hero.global_position = Vector3(hx, 60.0, 0.0)
				world.call("_update_toroidal_world_wrap", hero.global_position)
				world.call("_update_mission_beacon")
				var d := Vector2(beacon.global_position.x - hx, beacon.global_position.z)
				ok(beacon.visible and absf(d.x) <= 721.0 and absf(d.y) <= 721.0, "beacon of '%s' stands on the hero's side (%s)" % [s["label"], d])
			var near := things.any(func(t: Vector3) -> bool: return Vector2(wrapf(t.x - at.x, -720.0, 720.0), wrapf(t.z - at.z, -720.0, 720.0)).length() < 16.0)
			ok(near and absf(at.y - terrain.sample_height(at.x, at.z)) < 9.0, "'%s' points at something real" % s["label"])
			var pins: Array = world.call("_gather_mission_map_markers")
			ok(pins.size() == 1 and pins[0]["pos"] == Vector2(at.x, at.z), "map pin of '%s'" % s["label"])
	for rid: String in terrain.REGIONS:
		var reg := world.find_child("Region_" + rid, true, false) as Node3D
		if reg != null:
			var off: Vector2 = terrain.REGIONS[rid]["pos"] - Vector2(reg.global_position.x, reg.global_position.z)
			ok(Vector2(wrapf(off.x, -720.0, 720.0), wrapf(off.y, -720.0, 720.0)).length() < 1.0, "map pin of region %s" % rid)


func _finish() -> void:
	print("Kessara features: %d passed, %d failed" % [passed, failed.size()])
	quit(1 if not failed.is_empty() else 0)


func _all(group: String, prop: String, value: String, under: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in get_nodes_in_group(group):
		if str(n.get(prop)) == value and under.is_ancestor_of(n):
			out.append(n)
	return out


func _find(group: String, prop: String, value: String, under: Node) -> Node3D:
	var found := _all(group, prop, value, under)
	return null if found.is_empty() else found[0]


func _find_locker(label: String) -> Node3D:
	for n in get_nodes_in_group("house_interactables"):
		if str(n.get_meta("house_label")) == label:
			return n
	return null


func _visit_node(what: String, from: Vector3, node: Node3D, prompt: String) -> void:
	if ok(node != null, what + " exists"):
		_visit(what, from, node.global_position, prompt)


# Walks to pos and, if prompt is set, checks the game offers that prompt from a spot reached on foot.
func _visit(what: String, from: Vector3, pos: Vector3, prompt: String, near: float = 2.4) -> Variant:
	var last := ""
	var reached: Variant = null
	for r: float in ([near, 1.9, 1.5, 1.1] if prompt != "" else [near]):
		var path := _path(from, pos, r)
		if path.is_empty():
			break
		reached = path[-1]
		if prompt == "":
			break
		last = _prompt_at(reached)
		if last == prompt:
			break
	if not ok(reached != null, what + " is reachable on foot"):
		return null
	if prompt != "":
		ok(last == prompt, "%s offers its prompt where it stands (got '%s')" % [what, last])
	return reached


func _prompt_at(pos: Vector3) -> String:
	hero.global_position = pos + Vector3(0.0, 0.05, 0.0)
	world.set("_last_interact_pos", Vector3(1e9, 1e9, 1e9))
	world.set("_ship_station_near", "")
	world.call("_process", 0.0)
	return str(world.get("_ship_station_near"))


func _floor_at(x: float, z: float, y: float) -> Variant:
	ray.from = Vector3(x, y + STEP_UP, z)
	ray.to = Vector3(x, y - MAX_DROP, z)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or (hit["normal"] as Vector3).y < MIN_FLOOR_Y:
		return null
	var p: Vector3 = hit["position"]
	body.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, STEP_UP + 0.65, 0.0))
	return p if space.intersect_shape(body, 1).is_empty() else null


func _key(x: int, z: int, y: float) -> Vector3i:
	return Vector3i(x, roundi(y), z)


# A* over 0.5 m cells; returns the points walked, empty if there is no way.
func _path(from: Vector3, to: Vector3, near: float) -> PackedVector3Array:
	var s := Vector2i(roundi((from.x - SHIFT) / CELL), roundi((from.z - SHIFT) / CELL))
	var k0 := _key(s.x, s.y, from.y)
	var pos := {k0: from}
	var cost := {k0: 0.0}
	var prev := {}
	var done := {}
	var heap: Array = [[0.0, k0]]
	while not heap.is_empty() and done.size() < MAX_NODES:
		var k: Vector3i = _pop(heap)
		if done.has(k):
			continue
		done[k] = true
		var p: Vector3 = pos[k]
		if Vector2(p.x - to.x, p.z - to.z).length() <= near and absf(p.y - to.y) < 1.6:
			var out: PackedVector3Array = [p]
			while prev.has(k):
				k = prev[k]
				out.insert(0, pos[k])
			return out
		if not edges.has(k):
			var list := []
			for n: Vector2i in NEIGHBOURS:
				var f: Variant = _floor_at((k.x + n.x) * CELL + SHIFT, (k.z + n.y) * CELL + SHIFT, p.y)
				if f != null:
					list.append([_key(k.x + n.x, k.z + n.y, f.y), f, CELL * (1.0 if n.x == 0 or n.y == 0 else 1.414)])
			edges[k] = list
		for e: Array in edges[k]:
			var c: float = cost[k] + e[2]
			if not cost.has(e[0]) or c < cost[e[0]]:
				cost[e[0]] = c
				pos[e[0]] = e[1]
				prev[e[0]] = k
				_push(heap, [c + 1.6 * Vector2(e[1].x - to.x, e[1].z - to.z).length(), e[0]])
	return PackedVector3Array()


func _push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0 and h[(i - 1) >> 1][0] > h[i][0]:
		var up := (i - 1) >> 1
		var t: Array = h[up]
		h[up] = h[i]
		h[i] = t
		i = up


func _pop(h: Array) -> Vector3i:
	var top: Vector3i = h[0][1]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	while true:
		var c := i * 2 + 1
		if c >= h.size():
			break
		if c + 1 < h.size() and h[c + 1][0] < h[c][0]:
			c += 1
		if h[c][0] >= h[i][0]:
			break
		var t: Array = h[c]
		h[c] = h[i]
		h[i] = t
		i = c
	return top
