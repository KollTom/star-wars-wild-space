extends Node
# First half of planning the sandcrawler's way over Kessera: where there is room for it, and the best places to stop.
# Started by plan_route.gd; plan_route.py then finds the way itself.
# It loads the real world, so it sees rocks, houses and everything else with a collision.

const CELL := 4.0
const N := 360
const HALF := 720.0
const FOOT := Vector3(5.7, 2.1, 5.7)  # half size of the space it needs, from 1.2 m above the ground
const ROOM := 0.9                     # cells to the nearest bad one: every free cell will do, narrow ones just cost more
const STEEP := 2.6                    # metres of height within one footprint
# Region to stop near -> how the chief calls it
const PLACES: Array = [["mos_vespera", "the gates of Mos Vespera"], ["dune_oasis", "the Dune Oasis"], ["great_gorge", "the Great Gorge"], ["bone_dunes", "the Bone Dunes"],
	["capital_drydock", "the old drydock"], ["crimson_mesa", "Crimson Mesa"], ["watchtower", "the old watchtower"], ["shrine_north", "the northern shrine"]]

var h := PackedFloat32Array()
var bad := PackedByteArray()
var gap := PackedFloat32Array()  # cells to the nearest bad one
var zoo: CreatureWorld


class Web extends AStar2D:
	func _compute_cost(a: int, b: int) -> float:
		var d: Vector2 = get_point_position(a) - get_point_position(b)
		return Vector2(wrapf(d.x, -720.0, 720.0), wrapf(d.y, -720.0, 720.0)).length()
	func _estimate_cost(a: int, b: int) -> float:
		return _compute_cost(a, b)


func _ready() -> void:
	seed(5)
	var world: Node = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(world)
	await get_tree().process_frame
	get_tree().current_scene = world
	while not world._world_built:
		await get_tree().process_frame
	for i in 8:
		await get_tree().physics_frame
	zoo = world.find_child("Creatures", true, false)
	var mine: Node = zoo.find_child("Sandcrawler", true, false)
	if mine != null:
		mine.free()
	_survey()
	await get_tree().physics_frame
	var stops: Array = _stops()
	print("STOPS ", stops)
	var web := Web.new()
	_weave(web)
	stops = _round_trip(web, stops)
	var slope := PackedFloat32Array()
	for i in gap.size():
		var p := _pos(i % N, i / N)
		slope.append(maxf(absf(zoo.height(p.x + 6, p.y) - zoo.height(p.x - 6, p.y)), absf(zoo.height(p.x, p.y + 6) - zoo.height(p.x, p.y - 6))))
	var f := FileAccess.open("user://crawler_survey.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"n": N, "cell": CELL, "gap": gap, "slope": slope, "stops": stops.map(func(o: Array) -> Array: return [o[0].x, o[0].y, o[1]])}))
	f.close()
	print("SURVEY_OK ", ProjectSettings.globalize_path("user://crawler_survey.json"))
	OS.kill(OS.get_process_id())


func _pos(x: int, z: int) -> Vector2:
	return Vector2((x + 0.5) * CELL - HALF, (z + 0.5) * CELL - HALF)


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(posmod(floori((p.x + HALF) / CELL), N), posmod(floori((p.y + HALF) / CELL), N))


func _id(p: Vector2) -> int:
	return _cell(p).y * N + _cell(p).x


func _wrap(v: Vector2) -> Vector2:
	return Vector2(wrapf(v.x, -HALF, HALF), wrapf(v.y, -HALF, HALF))


func _blocked(p: Vector2) -> bool:
	var ys: Array = []
	for o: Vector2 in [Vector2.ZERO, Vector2(6, 6), Vector2(-6, 6), Vector2(6, -6), Vector2(-6, -6)]:
		ys.append(zoo.height(p.x + o.x, p.y + o.y))
	if ys.max() - ys.min() > STEEP:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = FOOT * 2.0
	q.shape = box
	q.collision_mask = 1
	q.transform = Transform3D(Basis(), Vector3(p.x, ys.max() + 1.2 + FOOT.y, p.y))
	return not zoo.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _survey() -> void:
	bad.resize(N * N)
	gap.resize(N * N)
	var keep: Array = zoo._no_go.duplicate()  # towns, pads, mission places
	for hab: Dictionary in CreatureCatalog.HABITATS["kessara"]:
		if hab["species"] != "jawa":
			keep.append(Vector3(hab["home"].x, hab["home"].y, 26.0))
	for z in N:
		for x in N:
			var p := _pos(x, z)
			var no := false
			for k: Vector3 in keep:
				if not no and Vector2(wrapf(p.x - k.x, -HALF, HALF), wrapf(p.y - k.y, -HALF, HALF)).length() < k.z + 4.0:
					no = true
			bad[z * N + x] = 1 if no or _blocked(p) else 0
	for i in gap.size():
		gap[i] = 0.0 if bad[i] else 99.0
	for turn in 4:  # twice, because distances go on over the edges
		for i in range(gap.size()) if turn % 2 == 0 else range(gap.size() - 1, -1, -1):
			var s: int = -1 if turn % 2 == 0 else 1
			for o: Vector2i in [Vector2i(s, 0), Vector2i(0, s), Vector2i(s, s), Vector2i(-s, s)]:
				var k: int = posmod(i / N + o.y, N) * N + posmod(i % N + o.x, N)
				gap[i] = minf(gap[i], gap[k] + (1.0 if o.x == 0 or o.y == 0 else 1.41))
	print("SURVEY free %d of %d" % [bad.count(0), bad.size()])


func _weave(web: Web) -> void:
	web.reserve_space(N * N)
	for i in gap.size():
		if gap[i] < ROOM:
			continue
		var p := _pos(i % N, i / N)
		var slope: float = maxf(absf(zoo.height(p.x + 6, p.y) - zoo.height(p.x - 6, p.y)), absf(zoo.height(p.x, p.y + 6) - zoo.height(p.x, p.y - 6)))
		web.add_point(i, p, 1.0 + slope * 2.2 + maxf(0.0, 7.0 - gap[i]) * 0.8)
	for i in web.get_point_ids():
		for o: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var k: int = posmod(i / N + o.y, N) * N + posmod(i % N + o.x, N)
			if web.has_point(k):
				web.connect_points(i, k)


# The shortest way through all stops and back
func _round_trip(web: Web, stops: Array) -> Array:
	var n: int = stops.size()
	var d: Array = []
	for a in n:
		d.append([])
		for b in n:
			var l := 0.0
			var ids: PackedInt64Array = web.get_id_path(_id(stops[a][0]), _id(stops[b][0]))
			for i in ids.size() - 1:
				l += web._compute_cost(ids[i], ids[i + 1]) * web.get_point_weight_scale(ids[i + 1])
			d[a].append(l)
	var best := [INF, []]
	var todo: Array = [[0]]
	while not todo.is_empty():
		var t: Array = todo.pop_back()
		if t.size() == n:
			var l := 0.0
			for i in n:
				l += float(d[t[i]][t[(i + 1) % n]])
			if l < float(best[0]):
				best = [l, t]
			continue
		for k in n:
			if not k in t:
				todo.append(t + [k])
	return best[1].map(func(k: int) -> Array: return stops[k])


# For every place the most level, most open spot in its neighbourhood, all of them connected with each other
func _stops() -> Array:
	var group := PackedInt32Array()
	group.resize(N * N)
	var count := 0
	var sizes: Array = [0]
	for start in group.size():
		if group[start] != 0 or gap[start] < ROOM:
			continue
		count += 1
		var todo: Array = [start]
		group[start] = count
		var n := 0
		while not todo.is_empty():
			var i: int = todo.pop_back()
			n += 1
			for o: int in [1, -1, N, -N]:
				var k: int = posmod(i + o, N * N)
				if group[k] == 0 and gap[k] >= ROOM:
					group[k] = count
					todo.append(k)
		sizes.append(n)
	var main: int = sizes.find(sizes.max())
	print("CONNECTED ", sizes.max())
	var out: Array = []
	for place: Array in PLACES:
		var c: Vector2 = KessaraTerrainBuilder.REGIONS[place[0]]["pos"]
		var best := INF
		var spot := Vector2.INF
		for z in N:
			for x in N:
				var i: int = z * N + x
				var p := _pos(x, z)
				var d: float = _wrap(p - c).length()
				if group[i] != main or gap[i] < 4.5 or d > 260.0:
					continue
				var rough := 0.0
				var y: float = zoo.height(p.x, p.y)
				for k in 8:
					var o: Vector2 = Vector2.from_angle(TAU * k / 8.0) * 15.0
					rough = maxf(rough, absf(zoo.height(p.x + o.x, p.y + o.y) - y))
				var cost: float = d * 0.02 + rough * 1.6 + maxf(0.0, 9.0 - gap[i]) * 0.33
				if cost < best:
					best = cost
					spot = p
		if spot == Vector2.INF:
			print("NOWHERE near ", place[0])
		elif out.all(func(o: Array) -> bool: return _wrap(o[0] - spot).length() > 170.0):
			var near: Array = place  # it is called after what it really lies next to
			for other: Array in PLACES:
				if _wrap(KessaraTerrainBuilder.REGIONS[other[0]]["pos"] - spot).length() < _wrap(KessaraTerrainBuilder.REGIONS[near[0]]["pos"] - spot).length():
					near = other
			if out.all(func(o: Array) -> bool: return o[1] != near[1]):
				out.append([spot, near[1]])
	return out
