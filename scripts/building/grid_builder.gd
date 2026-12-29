class_name GridBuilder
extends Node3D

# Snapped 2.0m Fortnite-style structural grid builder for planetary outposts.
# Toggle with [N], rotate with [R], cycle [1..7] or mouse wheel, LMB place, RMB dismantle (50% refund).

const GRID_SIZE: float = 2.0
const PIECE_ORDER: PackedStringArray = ["foundation", "wall", "doorway", "ramp", "roof", "turret", "beacon"]
const PIECE_SPECS: Dictionary = {
	"foundation": {"label": "Foundation", "size": Vector3(2.0, 0.35, 2.0), "y_off": 0.175, "cost": {"durasteel": 2}},
	"wall":       {"label": "Wall",       "size": Vector3(2.0, 2.4, 0.26), "y_off": 1.20,  "cost": {"durasteel": 2}},
	"doorway":    {"label": "Doorway",    "size": Vector3(2.0, 2.4, 0.26), "y_off": 1.20,  "cost": {"durasteel": 2}},
	"ramp":       {"label": "Ramp",       "size": Vector3(2.0, 0.24, 2.8), "y_off": 1.00,  "cost": {"durasteel": 2}},
	"roof":       {"label": "Roof",       "size": Vector3(2.0, 0.24, 2.0), "y_off": 2.40,  "cost": {"durasteel": 2}},
	"turret":     {"label": "Auto-Turret","size": Vector3(1.1, 1.6, 1.1),  "y_off": 0.80,  "cost": {"durasteel": 3, "circuits": 2}},
	"beacon":     {"label": "Beacon",     "size": Vector3(0.7, 2.2, 0.7),  "y_off": 1.10,  "cost": {"durasteel": 1, "circuits": 1}},
}

var build_active: bool = false
var selected_idx: int = 0
var yaw_steps: int = 0
var current_planet: String = "kessara"
var _hero_ref: HeroController
var _ghost_mesh: MeshInstance3D
var _ghost_pos := Vector3.ZERO
var _placed_nodes: Dictionary = {}  # piece_id -> Node3D
var _turret_nodes: Array[Node3D] = []
var _turret_timer: float = 0.0
var _struct_root: Node3D


func _ready() -> void:
	_struct_root = Node3D.new()
	_struct_root.name = "PlayerStructures"
	add_child(_struct_root)

	_ghost_mesh = MeshInstance3D.new()
	_ghost_mesh.visible = false
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color = Color(0.28, 0.86, 1.0, 0.42)
	_ghost_mesh.material_override = gmat
	_ghost_mesh.extra_cull_margin = 150.0
	CurvedWorldHelper.apply_recursive(_ghost_mesh)
	add_child(_ghost_mesh)
	_update_ghost_shape()


func set_hero(hero: HeroController) -> void:
	_hero_ref = hero


func set_planet(planet_id: String, hero_stats: HeroStats = null) -> void:
	current_planet = planet_id
	for n in _struct_root.get_children():
		n.queue_free()
	_placed_nodes.clear()
	_turret_nodes.clear()
	if hero_stats != null:
		var list: Array = hero_stats.placed_structures.get(planet_id, [])
		load_planet_structures(planet_id, list)


func toggle_build_mode() -> bool:
	build_active = not build_active
	if _ghost_mesh != null:
		_ghost_mesh.visible = build_active
	_emit_ui()
	return build_active


func _emit_ui() -> void:
	var pid: String = PIECE_ORDER[selected_idx]
	var spec: Dictionary = PIECE_SPECS[pid]
	var cost: Dictionary = spec["cost"]
	var parts: PackedStringArray = []
	for k in cost.keys():
		parts.append("%d %s" % [int(cost[k]), str(k)])
	GameEvents.build_mode_changed.emit(build_active, str(spec["label"]), " · ".join(parts))


func _update_ghost_shape() -> void:
	if _ghost_mesh == null:
		return
	var spec: Dictionary = PIECE_SPECS[PIECE_ORDER[selected_idx]]
	var bm := BoxMesh.new()
	bm.size = spec["size"]
	_ghost_mesh.mesh = bm


static func snap_to_grid(world_pos: Vector3) -> Vector3i:
	return Vector3i(int(round(world_pos.x / GRID_SIZE)), int(round(world_pos.y / GRID_SIZE)), int(round(world_pos.z / GRID_SIZE)))


func place_piece(planet_id: String, piece_type: String, grid_cell: Vector3i, rot_steps: int, bypass_cost: bool = false, existing_id: String = "") -> Dictionary:
	if not PIECE_SPECS.has(piece_type):
		return {"ok": false, "reason": "Unknown piece"}
	var spec: Dictionary = PIECE_SPECS[piece_type]
	if not bypass_cost and _hero_ref != null and _hero_ref.stats != null:
		if not _hero_ref.stats.consume_resources(spec["cost"]):
			return {"ok": false, "reason": "Not enough materials"}

	var piece_id: String = existing_id if existing_id != "" else "str_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 9999)]
	var dict := {
		"piece_id": piece_id,
		"planet_id": planet_id,
		"type": piece_type,
		"cell": [grid_cell.x, grid_cell.y, grid_cell.z],
		"yaw_steps": posmod(rot_steps, 4),
	}
	_spawn_piece_node(dict)
	if existing_id == "" and _hero_ref != null and _hero_ref.stats != null:
		var plist: Array = _hero_ref.stats.placed_structures.get(planet_id, [])
		plist.append(dict.duplicate(true))
		_hero_ref.stats.placed_structures[planet_id] = plist
		_hero_ref.commit_hero_progress()
		GameEvents.resources_changed.emit(_hero_ref.stats.resources.duplicate(true), _hero_ref.stats.credits)
		GameEvents.structure_placed_requested.emit(planet_id, dict)
	return {"ok": true, "piece": dict}


func remove_piece(piece_id: String, refund: bool = true) -> bool:
	if not _placed_nodes.has(piece_id):
		return false
	var node := _placed_nodes[piece_id] as Node3D
	var ptype: String = str(node.get_meta("piece_type", "foundation"))
	_placed_nodes.erase(piece_id)
	_turret_nodes.erase(node)
	if is_instance_valid(node):
		node.queue_free()
	if _hero_ref != null and _hero_ref.stats != null:
		var plist: Array = _hero_ref.stats.placed_structures.get(current_planet, [])
		for i in range(plist.size() - 1, -1, -1):
			if str((plist[i] as Dictionary).get("piece_id", "")) == piece_id:
				plist.remove_at(i)
		_hero_ref.stats.placed_structures[current_planet] = plist
		if refund and PIECE_SPECS.has(ptype):
			var cost: Dictionary = PIECE_SPECS[ptype]["cost"]
			var ref_d: Dictionary = {}
			for k in cost.keys():
				ref_d[k] = maxi(1, int(floor(float(cost[k]) * 0.5)))
			_hero_ref.stats.add_resources(ref_d)
			GameEvents.resources_changed.emit(_hero_ref.stats.resources.duplicate(true), _hero_ref.stats.credits)
		_hero_ref.commit_hero_progress()
		GameEvents.structure_removed_requested.emit(current_planet, piece_id)
	return true


func load_planet_structures(planet_id: String, list: Array) -> void:
	for item in list:
		if item is Dictionary:
			var d: Dictionary = item
			var c_arr: Array = d.get("cell", [0, 0, 0])
			if c_arr.size() == 3:
				place_piece(planet_id, str(d.get("type", "foundation")), Vector3i(int(c_arr[0]), int(c_arr[1]), int(c_arr[2])), int(d.get("yaw_steps", 0)), true, str(d.get("piece_id", "")))


func _spawn_piece_node(d: Dictionary) -> void:
	var pid: String = str(d["piece_id"])
	if _placed_nodes.has(pid):
		return
	var ptype: String = str(d["type"])
	var spec: Dictionary = PIECE_SPECS[ptype]
	var c_arr: Array = d["cell"]
	var cell := Vector3i(int(c_arr[0]), int(c_arr[1]), int(c_arr[2]))

	var sb := StaticBody3D.new()
	sb.name = pid
	sb.set_meta("piece_id", pid)
	sb.set_meta("piece_type", ptype)
	var tk_masses := {"wall": 1600.0, "floor": 1800.0, "foundation": 2200.0, "ramp": 2000.0, "turret": 2800.0, "bunker": 5500.0, "beacon": 900.0}
	sb.set_meta("tk_mass_kg", float(tk_masses.get(ptype, 1800.0)))
	sb.add_to_group("force_telekinesis_structures")
	sb.collision_layer = (1 << 0) | (1 << 5)
	sb.collision_mask = 0
	sb.position = Vector3(float(cell.x) * GRID_SIZE, float(cell.y) * GRID_SIZE, float(cell.z) * GRID_SIZE)
	sb.rotation_degrees = Vector3(0.0, float(d.get("yaw_steps", 0)) * 90.0, 0.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.40, 0.45) if ptype != "beacon" else Color(0.28, 0.84, 1.0)
	mat.metallic = 0.55
	mat.roughness = 0.48
	if ptype == "beacon":
		mat.emission_enabled = true
		mat.emission = Color(0.28, 0.84, 1.0)
		mat.emission_energy_multiplier = 2.6

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = spec["size"]
	bm.material = mat
	mi.mesh = bm
	mi.position = Vector3(0.0, float(spec["y_off"]), 0.0)
	if ptype == "ramp":
		mi.rotation_degrees = Vector3(40.0, 0.0, 0.0)
	sb.add_child(mi)

	var cs := CollisionShape3D.new()
	var bsh := BoxShape3D.new()
	bsh.size = spec["size"]
	cs.shape = bsh
	cs.position = mi.position
	cs.rotation_degrees = mi.rotation_degrees
	sb.add_child(cs)

	if ptype == "beacon":
		var ol := OmniLight3D.new()
		ol.position = Vector3(0.0, 2.2, 0.0)
		ol.light_color = Color(0.28, 0.84, 1.0)
		ol.light_energy = 2.2
		ol.omni_range = 14.0
		ol.shadow_enabled = false
		sb.add_child(ol)

	_struct_root.add_child(sb)
	CurvedWorldHelper.apply_recursive(sb)
	_placed_nodes[pid] = sb
	if ptype == "turret":
		_turret_nodes.append(sb)


func _unhandled_input(event: InputEvent) -> void:
	if _hero_ref == null or _hero_ref.studio_open:
		return
	if event.is_action_pressed("build_mode"):
		toggle_build_mode()
		return
	if not build_active:
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		var kc: Key = (event as InputEventKey).physical_keycode
		if kc == KEY_R:
			yaw_steps = (yaw_steps + 1) % 4
		elif kc >= KEY_1 and kc <= KEY_7:
			selected_idx = mini(PIECE_ORDER.size() - 1, kc - KEY_1)
			_update_ghost_shape()
			_emit_ui()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			selected_idx = (selected_idx + 1) % PIECE_ORDER.size()
			_update_ghost_shape()
			_emit_ui()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			selected_idx = (selected_idx - 1 + PIECE_ORDER.size()) % PIECE_ORDER.size()
			_update_ghost_shape()
			_emit_ui()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var cell: Vector3i = snap_to_grid(_ghost_pos)
			var res: Dictionary = place_piece(current_planet, PIECE_ORDER[selected_idx], cell, yaw_steps, false)
			if not bool(res["ok"]):
				GameEvents.toast_message.emit(str(res["reason"]))
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_try_dismantle_under_aim()
			get_viewport().set_input_as_handled()


func _try_dismantle_under_aim() -> void:
	var cam: Camera3D = _hero_ref.get_active_camera()
	if cam == null:
		return
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + (-cam.global_basis.z) * 14.0)
	q.collision_mask = 1 << 5
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var col := hit["collider"] as Node
		if col != null and col.has_meta("piece_id"):
			remove_piece(str(col.get_meta("piece_id")), true)
			GameEvents.toast_message.emit("Dismantled piece (50% refunded)")


func _process(delta: float) -> void:
	if build_active and _hero_ref != null and _ghost_mesh != null:
		var aim_p: Vector3 = _hero_ref.get_aim_point(10.0)
		var cell: Vector3i = snap_to_grid(aim_p)
		_ghost_pos = Vector3(float(cell.x) * GRID_SIZE, maxf(0.0, float(cell.y) * GRID_SIZE), float(cell.z) * GRID_SIZE)
		var spec: Dictionary = PIECE_SPECS[PIECE_ORDER[selected_idx]]
		_ghost_mesh.position = _ghost_pos + Vector3(0.0, float(spec["y_off"]), 0.0)
		_ghost_mesh.rotation_degrees = Vector3(40.0 if PIECE_ORDER[selected_idx] == "ramp" else 0.0, float(yaw_steps) * 90.0, 0.0)

	# Placed auto-turrets defend player outposts!
	if not _turret_nodes.is_empty():
		_turret_timer -= delta
		if _turret_timer <= 0.0:
			_turret_timer = 1.8
			for tn in _turret_nodes:
				if not is_instance_valid(tn):
					continue
				for en in get_tree().get_nodes_in_group("force_pushable"):
					var npc := en as Node3D
					if npc != null and npc is CollisionObject3D and ((npc as CollisionObject3D).collision_layer & (1 << 3)) != 0:
						if npc.global_position.distance_to(tn.global_position) <= 18.0:
							var orig: Vector3 = tn.global_position + Vector3(0.0, 1.5, 0.0)
							var dir: Vector3 = ((npc.global_position + Vector3(0, 1.2, 0)) - orig).normalized()
							var bolt := BlasterBolt.new()
							(get_tree().current_scene if get_tree().current_scene != null else get_tree().root).add_child(bolt)
							bolt.setup(orig, dir, false, 18.0, tn, 40.0)
							break
