class_name TownStations
extends RefCounted

# Plaza mirror, mission table and booth highlights in the towns of Ignis Prime and Virelia.
# Everything a hero uses there is called "Station_<id>": mos_vespera.gd looks for that name to highlight it.

const TABLE := preload("res://assets/models/worlds/mos_vespera/mission_table.glb")


static func mirror(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var body := _body(parent, "Station_wardrobe_plaza", pos, yaw, Vector3(1.7, 2.45, 0.34))
	body.add_child(PropModels.make("StandingMirror"))


## The table of Mos Vespera with the map of this planet; wood tints its timber.
static func mission_table(parent: Node3D, planet: String, pos: Vector3, yaw: float, wood: Color) -> void:
	var body := _body(parent, "Station_mission_table", pos, yaw, Vector3(2.2, 0.96, 1.3))
	var model := TABLE.instantiate()
	body.add_child(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat.resource_name == "MissionMap":
				mat = mat.duplicate()
				mat.albedo_texture = load("res://assets/models/worlds/mos_vespera/mission_table_%s_map.webp" % planet)
			elif mat.resource_name.begins_with("TableWood"):
				mat = mat.duplicate()
				mat.albedo_color *= wood
			else:
				continue
			mi.set_surface_override_material(i, mat)


## The stands are one model with the whole town, so each gets a hidden copy of just its own faces that is shown as its highlight.
static func booths(hub: Node3D, spots: Dictionary) -> void:
	var boxes: Dictionary = {}
	var cut: Dictionary = {}
	for id: String in spots:
		var size: Vector3 = spots[id][2]
		boxes[id] = [Transform3D(Basis(Vector3.UP, deg_to_rad(spots[id][1])), spots[id][0] - hub.position).affine_inverse(), AABB(Vector3(-size.x * 0.5, -0.5, -size.z * 0.5), size + Vector3.UP * 0.5)]
		cut[id] = [PackedVector3Array(), PackedVector3Array()]
	for mi: MeshInstance3D in hub.find_children("mark_*", "MeshInstance3D", true, false):
		var sides := [-0.045, 0.045] if String(mi.name).contains("__cloth") else [0.006]  # how far outside the stand; cloth is one sheet that sways
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for id: String in boxes:
				var to_box: Transform3D = boxes[id][0]
				var box: AABB = boxes[id][1]
				if not (to_box * mi.get_aabb()).intersects(box):
					continue
				var local := to_box * v
				for k in range(0, idx.size(), 3):
					if not box.has_point(local[idx[k]]):
						continue
					var t := [idx[k], idx[k + 1], idx[k + 2]]
					if t.all(func(j: int) -> bool: return box.has_point(local[j])) and t.any(func(j: int) -> bool: return local[j].y > 0.04):  # not the floor
						for off: float in sides:
							for j: int in (t if off > 0.0 else [t[0], t[2], t[1]]):
								cut[id][0].append(v[j] + n[j] * off)
								cut[id][1].append(n[j] * signf(off))
	for id: String in cut:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cut[id][0]
		arrays[Mesh.ARRAY_NORMAL] = cut[id][1]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var shown := MeshInstance3D.new()
		shown.name = "Station_" + id
		shown.mesh = mesh
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.visible = false
		shown.set_meta("highlight_only", true)
		hub.add_child(shown)


static func _body(parent: Node3D, title: String, pos: Vector3, yaw: float, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = pos
	body.rotation_degrees.y = yaw
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	parent.add_child(body)
	return body
