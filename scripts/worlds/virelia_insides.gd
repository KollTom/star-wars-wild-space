class_name VireliaInsides
extends Node
# The rooms behind the doors of one region. tools/blender_scripts/virelia/places_inside.py names every floor
# mark_<region>_in_<building><floor>__<material> and its lamps ...__lamp_<kind>_<i>. A floor is drawn, lit and peopled
# only while the camera is in its building or near its door (..._door_<floor>__veil); from further away the sheet in the
# door is opaque (virelia_veil.gdshader). Walls stay solid all the time.

const DOOR_REACH := 14.0   # the sheet is opaque from 13 m on
const ROOM_REACH := 11.0   # inside a building: floors this near are drawn
const CHECK_EVERY := 0.1

# colour, strength, reach
const LAMPS: Dictionary = {
	"warm": [Color(1.0, 0.70, 0.40), 2.4, 9.0],
	"fire": [Color(1.0, 0.56, 0.24), 3.0, 7.5],
	"teal": [Color(0.36, 1.0, 0.84), 3.2, 11.0],
	"soft": [Color(0.62, 0.95, 0.84), 1.9, 9.0],
	"day": [Color(0.84, 0.98, 0.86), 2.2, 9.0],
}

var _rooms: Dictionary = {}  # floor -> {"nodes": Array, "box": AABB, "door": Vector3 or null, "fires": Array, "shown": bool}
var _wait: float = 0.0


func _ready() -> void:
	name = "Insides"
	var region := get_parent() as Node3D
	for n in region.find_children("mark_*", "Node3D", true, false):
		var id := String(n.name).get_slice("__", 0)
		if id.contains("_shade_") and n is MeshInstance3D:
			_only_shadow(n as MeshInstance3D)
		if not id.contains("_in_") or n is CollisionObject3D:
			continue
		var room := _room(id.get_slice("_in_", 1))
		room["nodes"].append(n)
		if n is MeshInstance3D:
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var box: AABB = (n as MeshInstance3D).mesh.get_aabb()
			room["box"] = box if (room["box"] as AABB).size == Vector3.ZERO else (room["box"] as AABB).merge(box)
		elif String(n.name).contains("__lamp_"):
			var kind := String(n.name).get_slice("__lamp_", 1).get_slice("_", 0)
			var l := _lamp(LAMPS[kind])
			n.add_child(l)
			if kind == "fire":
				room["fires"].append(l)
	for n in region.find_children("mark_*_door_*", "MeshInstance3D", true, false):
		_room(String(n.name).get_slice("__", 0).get_slice("_door_", 1))["door"] = (n as MeshInstance3D).mesh.get_aabb().get_center()
	for n in region.find_children("*", "FabricationWorkbench", true, false):
		if n.has_meta("room"):
			_room(n.get_meta("room"))["nodes"].append(n)
	if _rooms.is_empty():
		set_process(false)
		return
	var peopled := VireliaPeople.INSIDE.keys().filter(func(id: String) -> bool: return _rooms.has(id))
	for id: String in peopled:
		var holder := Node3D.new()
		holder.name = "Inside_" + id
		region.add_child.call_deferred(holder)
		VireliaPeople.furnish(holder, id, region.position)
		_rooms[id]["nodes"].append(holder)
	VireliaPeople.light_up.call_deferred(region, peopled)
	for id: String in _rooms:
		_show(_rooms[id], false)


func _room(id: String) -> Dictionary:
	if not _rooms.has(id):
		_rooms[id] = {"nodes": [], "box": AABB(), "door": null, "fires": [], "shown": true}
	return _rooms[id]


static func _lamp(kind: Array) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = kind[0]
	l.light_energy = kind[1]
	l.omni_range = kind[2]
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	return l


# The boxes inside the walls keep the sun out of the rooms
static func _only_shadow(mi: MeshInstance3D) -> void:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var cam := get_viewport().get_camera_3d()
	if cam != null and (get_parent() as Node3D).is_visible_in_tree():
		look((get_parent() as Node3D).to_local(cam.global_position))


## Shows what can be seen from p (a place in the region) and hides the rest
func look(p: Vector3) -> void:
	var inside := ""  # building the camera is in, or whose door it stands at
	for id: String in _rooms:
		var r: Dictionary = _rooms[id]
		if (r["box"] as AABB).grow(0.6).has_point(p) or (r["door"] != null and p.distance_to(r["door"]) < 5.0):
			inside = id.rstrip("0123456789")
	for id: String in _rooms:
		var r: Dictionary = _rooms[id]
		var on: bool = r["door"] != null and p.distance_to(r["door"]) < DOOR_REACH
		if not on and id.rstrip("0123456789") == inside:
			var box: AABB = r["box"]
			on = p.distance_to(p.clamp(box.position, box.end)) < ROOM_REACH
		if on != r["shown"]:
			_show(r, on)
		if on:
			for l: OmniLight3D in r["fires"]:
				l.light_energy = LAMPS["fire"][1] * randf_range(0.86, 1.08)


func _show(r: Dictionary, on: bool) -> void:
	r["shown"] = on
	for n: Node3D in r["nodes"]:
		n.visible = on
