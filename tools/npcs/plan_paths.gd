extends SceneTree
# Works out how people get from spot to spot (LifePlaces) through the finished world and writes scripts/npcs/life_ways.res.
#   godot --headless --path . -s tools/npcs/plan_paths.gd              (all places)
#   godot --headless --path . -s tools/npcs/plan_paths.gd -- mos_vespera cinderforge     (some; the others stay as they are)
# Run it again after a change of spots, land, buildings or solid things near them. Spots nobody can reach are listed.

const CELL := 0.4
const STEP := 0.33   # the highest step a person takes in one cell
const WIDE := 0.72   # comes this close to walls only where there is no other way
const MARGIN := 14.0

var world: Node3D
var space: PhysicsDirectSpaceState3D
var _body := PhysicsShapeQueryParameters3D.new()
var _wide := PhysicsShapeQueryParameters3D.new()
var _knees := PhysicsShapeQueryParameters3D.new()  # so that nobody walks over benches out in the camps
var _low := false
var _bad := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	world.get("_hero").set_physics_process(false)
	_body.shape = CapsuleShape3D.new()
	_body.shape.radius = 0.30
	_body.shape.height = 1.35
	_wide.shape = CapsuleShape3D.new()
	_wide.shape.radius = WIDE
	_wide.shape.height = 1.5
	_knees.shape = SphereShape3D.new()
	_knees.shape.radius = 0.18
	for q: PhysicsShapeQueryParameters3D in [_body, _wide, _knees]:
		q.collision_mask = 1
	var out: LifeWays = load(LifeWays.FILE) if ResourceLoader.exists(LifeWays.FILE) else LifeWays.new()
	var todo: Array = Array(OS.get_cmdline_user_args())
	if todo.is_empty():
		todo = LifePlaces.ids()
		out.ways = {}
	var planet := "kessara"
	for i in 90:  # until every solid thing is there and loose crates lie still
		await physics_frame
	todo.sort_custom(func(a: String, b: String) -> bool: return _planet(a) < _planet(b))
	for id: String in todo:
		if _planet(id) != planet:
			planet = _planet(id)
			world.call("_switch_active_planet_surface", planet)
			for i in 90:
				await physics_frame
		space = world.get_world_3d().direct_space_state
		out.ways[id] = _plan(id)
	ResourceSaver.save(out, LifeWays.FILE, ResourceSaver.FLAG_COMPRESS)
	print("saved, %d spots without a way" % _bad)
	quit(1 if _bad > 0 else 0)


func _planet(id: String) -> String:
	return LifePlaces.get_place(id).get("planet", "kessara")


func _plan(id: String) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var data: Dictionary = LifePlaces.get_place(id)
	var home: Node3D = world.find_child(data["node"], true, false)
	var spots: Dictionary = {}
	for s: String in data["spots"]:  # of a ring of seats every seat has its own ways
		var spot: Array = data["spots"][s]
		for name: String in DayPlan.names(data["spots"], s):
			spots[name] = [LifePlaces.seat(spot, int(name.get_slice("#", 1)), 1)[0], spot[3][int(name.get_slice("#", 1))][1], spot[2]] if "#" in name else spot
	_low = data.has("hunters")
	var starts: Dictionary = {}
	var box := Rect2()
	for s: String in spots:
		var at: Vector3 = spots[s][0]
		if data.get("ground", false):
			at.y += _ground(home, at)
		starts[s] = at
		box = Rect2(at.x, at.z, 0, 0) if box == Rect2() else box.expand(Vector2(at.x, at.z))
	box = box.grow(MARGIN)
	var net := AStar3D.new()
	var cells: Dictionary = {}  # Vector3i -> id
	# The world is flooded from the spots: what can be walked to gets a point
	var open: Array[Vector3i] = []
	for s: String in spots:
		var c := Vector2i(roundi(starts[s].x / CELL), roundi(starts[s].z / CELL))
		for dx in range(-4, 5):
			for dz in range(-4, 5):
				_point(home, net, cells, c + Vector2i(dx, dz), starts[s].y, 1.3, open)
	while not open.is_empty():
		var c: Vector3i = open.pop_back()
		var from: int = cells[c]
		var y: float = net.get_point_position(from).y
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n := Vector2i(c.x, c.y) + d
			if not box.has_point(Vector2(n) * CELL):
				continue
			var to: int = _point(home, net, cells, n, y, STEP, open)
			if to >= 0 and not net.are_points_connected(from, to):
				net.connect_points(from, to)
	var main: Dictionary = _biggest(net)
	# Every spot's own point: the nearest one, best on the side it looks to (in front of a seat)
	var ends: Dictionary = {}
	for s: String in spots:
		var yaw: float = deg_to_rad(spots[s][1])
		var sits: bool = DayPlan._is_seat(spots[s][2])
		var want: Vector3 = starts[s] + (Vector3(-sin(yaw), 0.0, -cos(yaw)) * (1.1 if spots[s][2] == "sleep" else 0.55) if sits else Vector3.ZERO)
		var best := -1
		var far: int = 7 if spots[s][2] == "sleep" else 4  # beds may stand in a corner
		var best_d: float = 2.4 if far > 4 else 1.4
		var c := Vector2i(roundi(want.x / CELL), roundi(want.z / CELL))
		for dx in range(-far, far + 1):
			for dz in range(-far, far + 1):
				for h in range(-2, 3):
					var key := Vector3i(c.x + dx, c.y + dz, roundi(want.y / 0.5) + h)
					if cells.get(key, -1) >= 0:
						var d: float = net.get_point_position(cells[key]).distance_to(Vector3(want.x, net.get_point_position(cells[key]).y, want.z)) + absf(net.get_point_position(cells[key]).y - want.y) * 2.0
						if d < best_d and main.has(cells[key]):
							best_d = d
							best = cells[key]
		ends[s] = best
		if best < 0:
			print("  %s: nobody can stand at %s" % [id, s])
			_bad += 1
	var pairs: Dictionary = {}
	var join := func(all: Array, others: Array) -> void:
		for a: String in all:
			for b: String in others:
				if a != b:
					for x: String in DayPlan.names(data["spots"], a):
						for y: String in DayPlan.names(data["spots"], b):
							if not pairs.has(y + ">" + x):
								pairs[x + ">" + y] = [ends[x], ends[y]]
	for p: Array in data["people"]:
		join.call([p[3]] + p[4], [p[3]] + p[4])
	for ground: String in data.get("hunt", {}):  # where the hunters of a camp go, and the way home with what they got
		join.call([ground], ["spit"])
	for i: int in data.get("hunters", []) if data.has("hunt") else []:
		var p: Array = data["people"][i]
		join.call([p[3]], data["hunt"].keys())
		join.call(["spit"], [p[3], "fire"] + p[4])
	for key: String in pairs.keys():
		if pairs[key][0] < 0 or pairs[key][1] < 0:
			pairs.erase(key)
	var ways: Dictionary = {}
	var lost: Dictionary = {}
	for key: String in pairs:
		var way: PackedVector3Array = net.get_point_path(pairs[key][0], pairs[key][1])
		if way.is_empty():
			lost[key] = true
			continue
		ways[key] = _straight(home, net, cells, way)
	for key: String in lost:
		print("  %s: no way %s" % [id, key])
		_bad += 1
	var longest := 0.0
	for key: String in ways:
		longest = maxf(longest, DayPlan.length_of(ways[key]))
	print("%s: %d points, %d ways, longest %.0f m, %.1f s" % [id, net.get_point_count(), ways.size(), longest, (Time.get_ticks_msec() - t0) * 0.001])
	return ways


# The biggest parts that hang together; a place behind a counter or between table and wall is not worth anything
func _biggest(net: AStar3D) -> Dictionary:
	var out: Dictionary = {}
	var best: Dictionary = {}
	var seen: Dictionary = {}
	for start in net.get_point_ids():
		if seen.has(start):
			continue
		var part: Dictionary = {start: true}
		var open: Array = [start]
		while not open.is_empty():
			for n in net.get_point_connections(open.pop_back()):
				if not part.has(n):
					part[n] = true
					open.append(n)
		seen.merge(part)
		if part.size() > 1500:
			out.merge(part)
		if part.size() > best.size():
			best = part
	out.merge(best)
	return out


func _ground(home: Node3D, at: Vector3) -> float:
	var g: Vector3 = home.to_global(at)
	var script: Script = load("res://scripts/worlds/%s_terrain_builder.gd" % ("kessara" if world._current_system_planet == "kessara" else world._current_system_planet))
	return script.call("sample_height", g.x, g.z) - home.global_position.y


# The point of a cell at that height, made when somebody can stand there; -1 when not
func _point(home: Node3D, net: AStar3D, cells: Dictionary, c: Vector2i, y: float, reach: float, open: Array[Vector3i]) -> int:
	for h in 3:
		var known := Vector3i(c.x, c.y, roundi(y / 0.5) + [0, 1, -1][h])
		if cells.has(known) and cells[known] >= 0 and absf(net.get_point_position(cells[known]).y - y) <= reach:
			return cells[known]
	var at := Vector3(c.x * CELL, y, c.y * CELL)
	var from: Vector3 = home.to_global(at + Vector3.UP * (reach + 0.1))
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (reach * 2.0 + 0.2), 1))
	if hit.is_empty() or hit["normal"].y < 0.72:
		return -1
	at.y = home.to_local(hit["position"]).y
	var key := Vector3i(c.x, c.y, roundi(at.y / 0.5))
	if cells.has(key):
		return cells[key]
	cells[key] = -1
	if _low and at.y > _ground(home, at) + 0.28:  # not up on benches and crates
		return -1
	_body.transform = Transform3D(Basis(), home.to_global(at + Vector3.UP * (0.42 + 0.675)))
	_knees.transform = Transform3D(Basis(), home.to_global(at + Vector3.UP * 0.47))
	if not space.intersect_shape(_body, 1).is_empty() or (_low and not space.intersect_shape(_knees, 1).is_empty()):
		return -1
	_wide.transform = Transform3D(Basis(), home.to_global(at + Vector3.UP * (0.5 + 0.75)))
	var point: int = net.get_available_point_id()
	net.add_point(point, at, 1.0 if space.intersect_shape(_wide, 1).is_empty() else 2.6)
	cells[key] = point
	open.append(key)
	return point


# Cuts corners where the straight line is as free as the way, then keeps only the points that are needed
func _straight(home: Node3D, net: AStar3D, cells: Dictionary, way: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([way[0]])
	var i := 0
	while i < way.size() - 1:
		var k: int = mini(way.size() - 1, i + 40)
		while k > i + 1 and not _clear(home, net, cells, way[i], way[k], way.slice(i, k + 1)):
			k -= 1
		var n: int = maxi(1, ceili(way[i].distance_to(way[k]) / CELL))
		for j in range(1, n + 1):  # the floor is not flat
			var p: Vector3 = way[i].lerp(way[k], float(j) / n)
			if j < n:
				p.y = out[-1].y
				var id: int = _near(net, cells, p)
				if id >= 0:
					p.y = net.get_point_position(id).y
			out.append(p)
		i = k
	var thin := PackedVector3Array([out[0]])
	var left: Array[Vector3] = []
	for j in range(1, out.size() - 1):
		left.append(out[j])
		var a: Vector3 = thin[-1]
		var b: Vector3 = out[j + 1]
		if left.any(func(p: Vector3) -> bool: return Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) > 0.05):
			thin.append(out[j])
			left.clear()
	thin.append(out[-1])
	return thin


func _near(net: AStar3D, cells: Dictionary, p: Vector3) -> int:
	for h: int in [0, 1, -1]:
		var key := Vector3i(roundi(p.x / CELL), roundi(p.z / CELL), roundi(p.y / 0.5) + h)
		if cells.get(key, -1) >= 0 and absf(net.get_point_position(cells[key]).y - p.y) < 0.5:
			return cells[key]
	return -1


func _clear(home: Node3D, net: AStar3D, cells: Dictionary, a: Vector3, b: Vector3, along: PackedVector3Array) -> bool:
	var worst := 1.0
	for p in along:
		worst = maxf(worst, net.get_point_weight_scale(_near(net, cells, p)) if _near(net, cells, p) >= 0 else 1.0)
	var n: int = ceili(a.distance_to(b) / 0.2)
	var y: float = a.y
	for j in range(1, n + 1):
		var p: Vector3 = a.lerp(b, float(j) / n)
		p.y = y
		var id: int = _near(net, cells, p)
		if id < 0 or net.get_point_weight_scale(id) > worst or absf(net.get_point_position(id).y - y) > STEP:
			return false
		y = net.get_point_position(id).y
		var from: Vector3 = home.to_global(p + Vector3.UP)  # a gap narrower than a cell, like the rim of a pool
		var floor_y: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (1.0 + STEP + 0.05), 1))
		if floor_y.is_empty():
			return false
	return absf(y - b.y) < 0.3
