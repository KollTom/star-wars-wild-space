extends SceneTree

# Looks at all of Mos Vespera on a half-metre grid for places where the ground breaks through the paving,
# where one can walk under a floor, and where one can leave the town without using a gate.
#   godot --headless -s tests/check_kessara_gaps.gd
# Exits 1 if it finds one.

const CELL := 0.5
const AREA := Rect2(-70, -56, 116, 122)  # x, z
const GATES := [Vector2(-57.5, 30), Vector2(-34, 52.4), Vector2(1, -45)]
const CITY_FLOORS := ["terrace", "lower", "overlook", "yard"]
const LEVELS := [0.0, 5.0, -2.6]  # paving heights

var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var body := PhysicsShapeQueryParameters3D.new()
var columns: Dictionary = {}  # Vector2i -> Array of [y, normal.y, is land, body name], top first
var bad := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var world := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	for i in 4:
		await physics_frame
	for n in world.find_children("*", "CharacterBody3D", true, false):
		(n as CollisionObject3D).collision_layer = 0
	await physics_frame
	space = root.world_3d.direct_space_state
	ray.collision_mask = 1
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.3
	body.shape = cap
	body.collision_mask = 1
	for i in int(AREA.size.x / CELL):
		for j in int(AREA.size.y / CELL):
			columns[Vector2i(i, j)] = _column(_xz(Vector2i(i, j)))
	_report("ground comes through the paving", _poking())
	_walk()
	print("Town gaps: %d kinds of problem" % bad)
	quit(1 if bad else 0)


func _xz(c: Vector2i) -> Vector2:
	return AREA.position + (Vector2(c) + Vector2(0.27, 0.27)) * CELL


func _column(p: Vector2) -> Array:
	var hits := []
	var y := 40.0
	while hits.size() < 14:
		ray.from = Vector3(p.x, y, p.y)
		ray.to = Vector3(p.x, -12, p.y)
		var h := space.intersect_ray(ray)
		if h.is_empty():
			break
		var n := h.collider as Node
		var land := String(n.name).begins_with("ChunkBody")
		hits.append([h.position.y, h.normal.y, land, String(n.name)])
		y = h.position.y - 0.03
	return hits


func _is_floor(h: Array) -> bool:
	return not h[2] and h[1] > 0.99 and String(h[3]).trim_suffix("_col") in CITY_FLOORS and LEVELS.any(func(y: float) -> bool: return absf(y - h[0]) < 0.02)


func _poking() -> Array:
	var out := []
	for c: Vector2i in columns:
		var hits: Array = columns[c]
		for i in range(1, hits.size()):
			if _is_floor(hits[i]) and hits[i - 1][2] and hits[i - 1][0] - hits[i][0] < 0.7 and not _rock_foot(c, hits[i][0]):
				out.append([c, hits[i][0]])
	return out


## The foot of a rock that stands on the paving is meant to be there.
func _rock_foot(c: Vector2i, y: float) -> bool:
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			for h: Array in columns.get(c + Vector2i(dx, dz), []):
				if h[2] and h[0] - y > 0.7 and h[0] - y < 40.0:
					return true
	return false


func _stands(c: Vector2i) -> Array:
	var out := []
	var hits: Array = columns.get(c, [])
	var p := _xz(c)
	for i in hits.size():
		if hits[i][1] < 0.62 or (i > 0 and hits[i - 1][0] - hits[i][0] < 1.3):
			continue
		body.transform.origin = Vector3(p.x, hits[i][0] + 1.12, p.y)
		if space.intersect_shape(body, 1).is_empty():
			out.append(i)
	return out


func _walk() -> void:
	var start := Vector2i(((Vector2(-6, 19) - AREA.position) / CELL).floor())
	var from := {}
	var queue := []
	var stands := {}
	for i: int in _stands(start):
		queue.append([start, i])
		from[[start, i]] = null
	var left := []
	var under := []  # where the way in is
	var hollow := {}
	while not queue.is_empty():
		var at: Array = queue.pop_back()
		var hit: Array = columns[at[0]][at[1]]
		var p := _xz(at[0])
		var over: Array = columns[at[0]].slice(0, at[1]).filter(_is_floor)
		if hit[2] and not over.is_empty() and over[-1][0] - hit[0] < 6.0:
			hollow[at] = true
			if from[at] != null and not hollow.has(from[at]):
				under.append([at[0], hit[0]])
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var c: Vector2i = at[0] + d
			if not columns.has(c):
				if hit[0] > -8:
					left.append(at)
				continue
			if GATES.any(func(g: Vector2) -> bool: return g.distance_to(_xz(c)) < 4.2):
				continue
			if not stands.has(c):
				stands[c] = _stands(c)
			for i: int in stands[c]:
				var dy: float = columns[c][i][0] - hit[0]
				if i > 0 and columns[c][i - 1][0] < hit[0] + 1.0:
					continue  # a floor lies between
				if dy < 0.6 and dy > -6.0 and not from.has([c, i]):
					from[[c, i]] = at
					queue.append([c, i])
	_report("one can walk under a floor", under)
	var doors := []
	for at: Array in left:  # back to where the path last stood on the town's own floor
		var q: Variant = at
		while q != null and columns[q[0]][q[1]][2]:
			q = from[q]
		if q != null:
			doors.append([q[0], columns[q[0]][q[1]][0]])
	_report("one can leave the town without a gate", doors)


func _report(what: String, cells: Array) -> void:
	var groups := []  # [centre sum, count, y]
	for c: Array in cells:
		var p := _xz(c[0])
		var found := false
		for g: Array in groups:
			if (g[0] / g[1]).distance_to(p) < 5.0:
				g[0] += p
				g[1] += 1
				found = true
				break
		if not found:
			groups.append([p, 1, c[1]])
	groups.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("%s: %d spots" % [what, groups.size()])
	for g: Array in groups.slice(0, 25):
		print("   x %.1f z %.1f  y %.1f  (%d cells)" % [(g[0] / g[1]).x, (g[0] / g[1]).y, g[2], g[1]])
	bad += int(not groups.is_empty())
