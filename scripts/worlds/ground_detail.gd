class_name GroundDetail
extends Node3D
# Stones, broken crust and scorched grass on the ground round the camera. One MultiMesh per model: the
# ground is cut into cells, and a cell that falls behind is filled again in front. Same place, same stones.
# Stones too high to step over without noticing are solid in the cells close by.

const CELL := 7.2  # 200 cells are one 1440 m world, so the stones repeat with it
var ring := 19  # cells per side, so about 66 m to each side; read when the ground is built
const PER_FRAME := 24  # cells filled per frame

const SOLID_REACH := 4  # cells to each side whose stones are solid, about 30 m
const SOLID_FROM := 0.20  # metres above the ground

var models: Array = []  # [mesh, material, instances per cell, share on each ground kind [0..2], cells to each side, solid or not]
var height: Callable  # (x, z) -> height
var map: PackedByteArray  # one byte per 3 m: ground kind * 64 + density 0..63
var _mm: Array[MultiMesh] = []
var _cells: Array = []  # per model and slot: the instances of that cell, 12 floats each
var _at: Array[Vector2i] = []  # which cell each slot holds
var _rng := RandomNumberGenerator.new()
var _shapes: Array[ConcavePolygonShape3D] = []  # per model, null where one walks through
var _bodies: Dictionary = {}  # cell -> StaticBody3D or null
var _solid_mid := Vector2i(1 << 20, 0)


func _ready() -> void:
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and settings.graphics_preset == "igpu":
		ring = 13
	_at.resize(ring * ring)
	_at.fill(Vector2i(1 << 20, 0))
	for m: Array in models:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m[0]
		var empty: Array[PackedFloat32Array] = []
		empty.resize(ring * ring)
		_cells.append(empty)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # or stones flicker at wrong places whenever a cell is refilled
		mmi.material_override = m[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 400.0, 2e5))
		add_child(mmi)
		_mm.append(mm)
		var shape: ConcavePolygonShape3D = m[0].create_trimesh_shape() if m[5] else null
		if shape != null:
			shape.backface_collision = true
		_shapes.append(shape)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree() or cam.global_position.y > 160.0:
		return
	var mid := Vector2i(floori(cam.global_position.x / CELL), floori(cam.global_position.z / CELL))
	if _fill_nearest(mid):
		_upload(mid)


func _physics_process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree() or cam.global_position.y > 160.0:
		if not _bodies.is_empty():
			_drop_bodies(Vector2i(1 << 20, 0))
		return
	var mid := Vector2i(floori(cam.global_position.x / CELL), floori(cam.global_position.z / CELL))
	if mid == _solid_mid:
		return
	_solid_mid = mid
	_drop_bodies(mid)
	for z in range(mid.y - SOLID_REACH, mid.y + SOLID_REACH + 1):
		for x in range(mid.x - SOLID_REACH, mid.x + SOLID_REACH + 1):
			var c := Vector2i(x, z)
			if not _bodies.has(c):
				_bodies[c] = _body(c)


func _drop_bodies(mid: Vector2i) -> void:
	_solid_mid = mid
	for c: Vector2i in _bodies.keys():
		if maxi(absi(c.x - mid.x), absi(c.y - mid.y)) > SOLID_REACH:
			if _bodies[c] != null:
				_bodies[c].queue_free()
			_bodies.erase(c)


func _body(c: Vector2i) -> StaticBody3D:
	var body: StaticBody3D = null
	for k in models.size():
		if _shapes[k] == null:
			continue
		for t: Transform3D in stones(k, c):
			if models[k][0].get_aabb().end.y * t.basis.y.length() < SOLID_FROM:
				continue
			if body == null:
				body = StaticBody3D.new()
				body.name = "Stones"
				body.collision_mask = 0
				body.position = Vector3(c.x + 0.5, 0.0, c.y + 0.5) * CELL
			var cs := CollisionShape3D.new()
			cs.shape = _shapes[k]
			cs.transform = t.translated(-body.position)
			body.add_child(cs)
	if body != null:
		add_child(body)
	return body


func _fill_nearest(mid: Vector2i) -> bool:
	var left := PER_FRAME
	for r in range(ring / 2 + 1):  # nearest cells first
		for z in range(-r, r + 1):
			for x: int in (range(-r, r + 1) if absi(z) == r else [-r, r]):
				var c := mid + Vector2i(x, z)
				var slot := posmod(c.y, ring) * ring + posmod(c.x, ring)
				if _at[slot] == c:
					continue
				_at[slot] = c
				_fill(slot, c)
				left -= 1
				if left == 0:
					return true
	return left < PER_FRAME


func _fill(slot: int, c: Vector2i) -> void:
	for k in models.size():
		var out := PackedFloat32Array()
		for t: Transform3D in stones(k, c):
			var b := t.basis
			out.append_array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z])
		_cells[k][slot] = out


# Only stones that exist go to the graphics chip, and small models only from the cells close by
func _upload(mid: Vector2i) -> void:
	for k in models.size():
		var reach: int = mini(models[k][4], ring / 2)
		var all := PackedFloat32Array()
		for z in range(mid.y - reach, mid.y + reach + 1):
			for x in range(mid.x - reach, mid.x + reach + 1):
				all.append_array(_cells[k][posmod(z, ring) * ring + posmod(x, ring)])
		_mm[k].instance_count = all.size() / 12
		if not all.is_empty():
			_mm[k].buffer = all


func stones(k: int, c: Vector2i) -> Array[Transform3D]:
	_rng.seed = hash(Vector3i(posmod(c.x, 200), posmod(c.y, 200), k))
	var out: Array[Transform3D] = []
	for i in int(models[k][2]):
		var p := Vector2(c.x + _rng.randf(), c.y + _rng.randf()) * CELL
		var b: int = map[(int(fposmod(p.y + 720.0, 1440.0) / 3.0) % 480) * 480 + int(fposmod(p.x + 720.0, 1440.0) / 3.0) % 480]
		var s := 0.55 + 1.15 * pow(_rng.randf(), 1.8)
		var yaw := _rng.randf() * TAU
		if _rng.randf() * 63.0 >= float(b & 63) * float(models[k][3][b >> 6]):
			continue
		var y: float = height.call(p.x, p.y)
		var up := Vector3(y - float(height.call(p.x + 1.0, p.y)), 1.0, y - float(height.call(p.x, p.y + 1.0))).normalized()
		if up.y < 0.74:  # too steep for loose stones
			continue
		var right := up.cross(Vector3(sin(yaw), 0.0, cos(yaw))).normalized()
		out.append(Transform3D(Basis(right, up, right.cross(up)).scaled(Vector3.ONE * s), Vector3(p.x, y - 0.02, p.y)))
	return out
