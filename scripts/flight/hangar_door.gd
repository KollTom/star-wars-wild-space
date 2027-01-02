class_name HangarDoor
extends Node3D

# The door of a big ship's hangar. It closes the whole opening: a row of plates that runs up and then back under the hangar ceiling.
# ShipSystems moves it together with the ramp, which lies flat against it from outside when both are shut.

const PLATE := 1.15  # height of one plate, about
const TURN := 0.55  # radius of the bend at the top
const GUIDE := 0.45  # the plates are wider than the opening and run behind its frame
const MOVE_SEC := 3.4
const TILE := 0.28  # texture repeats per metre, as on the hulls (tools/blender_scripts/aaa_ship_lib.py)

var shut: float = 0.0  # 0 open, 1 shut
var body: StaticBody3D  # solid as far down as the door reaches
var _plates: Array[MeshInstance3D] = []
var _lamps: Array[MeshInstance3D] = []
var _half: float
var _top: float
var floor_y: float
var _step: float
var _shown: float = -1.0


# size: half width and height of the opening, z where its frame begins (ShipCatalog "hangar_door")
static func build(model: Node3D, size: Vector3, on_floor: float) -> HangarDoor:
	var d := HangarDoor.new()
	d.name = "HangarDoor"
	d._half = size.x
	d._top = size.y
	d.floor_y = on_floor
	d.position.z = size.z
	model.add_child(d)
	var count: int = roundi((d._top - on_floor) / PLATE)
	d._step = (d._top - on_floor) / count
	var mats: Dictionary = materials_of(model)
	var plate: ArrayMesh = d._plate_mesh(mats, false)
	for i in count:
		var mi := MeshInstance3D.new()
		mi.name = "HangarDoorPlate%d" % i
		mi.mesh = plate if i > 0 else d._plate_mesh(mats, true)
		d.add_child(mi)
		d._plates.append(mi)
	d.body = StaticBody3D.new()
	d.body.collision_layer = 1 << 0
	d.body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	d.body.add_child(cs)
	d.add_child(d.body)
	d.show_at(0.0)
	return d


# 0 open, 1 shut
func show_at(k: float) -> void:
	shut = clampf(k, 0.0, 1.0)
	if is_equal_approx(shut, _shown):
		return
	_shown = shut
	var way: float = (_top - floor_y + 1.2) * (1.0 - smoothstep(0.0, 1.0, shut))
	for i in _plates.size():
		_plates[i].transform = _on_rail(floor_y + (i + 0.5) * _step + way)
	var cs := body.get_child(0) as CollisionShape3D
	var low: float = minf(floor_y + way, _top)
	cs.disabled = _top - low < 0.3
	(cs.shape as BoxShape3D).size = Vector3(_half * 2.0, maxf(_top - low, 0.1), 0.4)
	cs.position = Vector3(0.0, (_top + low) * 0.5, 0.0)


# The place of a plate whose middle has run s metres up the rail
func _on_rail(s: float) -> Transform3D:
	var bend: float = TURN * PI * 0.5
	var start: float = _top + 0.2
	if s <= start:
		return Transform3D(Basis.IDENTITY, Vector3(0.0, s, 0.0))
	var a: float = minf((s - start) / TURN, PI * 0.5)
	var at := Vector3(0.0, start + sin(a) * TURN, -TURN + cos(a) * TURN)
	at.z -= maxf(0.0, s - start - bend)
	return Transform3D(Basis(Vector3.RIGHT, -a), at)


static func materials_of(model: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count() if mi.mesh != null else 0:
			var m: Material = mi.mesh.surface_get_material(i)
			if m != null and not out.has(m.resource_name):
				out[m.resource_name] = m
	return out


func _plate_mesh(mats: Dictionary, lowest: bool) -> ArrayMesh:
	var w: float = _half + GUIDE
	var h: float = _step * 0.5
	var parts: Dictionary = {"HullSlate": [], "HullGunmetal": [], "GlowAmber": []}
	parts["HullSlate"].append(AABB(Vector3(-w, -h + 0.015, -0.1), Vector3(w * 2.0, _step - 0.03, 0.2)))
	for side: float in [-1.0, 1.0]:  # ribs on both faces
		parts["HullGunmetal"].append(AABB(Vector3(-w, side * (h - 0.13) - 0.07, -0.16), Vector3(w * 2.0, 0.14, 0.32)))
	var ribs: int = roundi(w * 2.0 / 2.6)
	for i in ribs + 1:
		parts["HullGunmetal"].append(AABB(Vector3(-w + (w * 2.0 - 0.24) * i / ribs, -h + 0.03, -0.14), Vector3(0.24, _step - 0.06, 0.28)))
	if lowest:
		for i in roundi(w * 1.1):
			parts["GlowAmber"].append(AABB(Vector3(-w + 0.45 + i * w * 2.0 / roundi(w * 1.1), -h + 0.24, -0.13), Vector3(0.7, 0.07, 0.26)))
	var mesh := ArrayMesh.new()
	for key: String in parts:
		if parts[key].is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for box: AABB in parts[key]:
			_box(st, box)
		st.generate_tangents()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats.get(key))
	return mesh


static func _box(st: SurfaceTool, b: AABB) -> void:
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = side
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			var corners: Array[Vector3] = []
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p: Vector3 = b.position
				p[axis] += b.size[axis] * (side * 0.5 + 0.5)
				p[u] += b.size[u] * c.x
				p[v] += b.size[v] * c.y
				corners.append(p)
			for i: int in [0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = corners[i]
				st.set_normal(n)
				st.set_uv((Vector2(p.z, p.y) if axis == 0 else Vector2(p.x, p.z if axis == 1 else p.y)) * TILE)
				st.add_vertex(p)
