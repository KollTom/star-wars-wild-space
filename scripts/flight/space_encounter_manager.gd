class_name SpaceEncounterManager
extends Node3D

# Low-frequency ambient encounters while cruising sublight space in the Unified Wild Space Sector.
# Spawns patrol corvettes, distressed freighters, or a rare roaming Star Destroyer with escort TIEs.

signal encounter_spawned(encounter: Dictionary)
signal encounter_resolved(encounter_id: String, reward: Dictionary)

const MAX_ACTIVE_ENCOUNTERS: int = 2
const MIN_COOLDOWN_SEC: float = 95.0
const MAX_COOLDOWN_SEC: float = 165.0
const MIN_CRUISE_SPEED: float = 18.0
const DESPAWN_DISTANCE: float = 6800.0
const STAY_MSEC: int = 240000  # a big ship stays this long after its escort is gone, so it can still be hacked

const ENCOUNTER_SPECS: Dictionary = {
	"imperial_corvette": {
		"label": "Imperial Patrol Corvette",
		"weight": 0.48,
		"flagship": "res://assets/models/ships/ship_cr90_corvette.glb",
		"ship_id": "cr90_corvette",
		"scale": 1.0,
		"escorts": 2,
		"color": Color(0.95, 0.48, 0.28),
		"alert": "HOLONET SCAN: Imperial Patrol Corvette intercepted on sublight vector.",
		"reward": {"xp": 160, "credits": 260, "resources": {"durasteel": 2, "circuits": 1}},
	},
	"imperial_cruiser": {
		"label": "Imperial Light Cruiser",
		"weight": 0.20,
		"flagship": "res://assets/models/ships/ship_arquitens_cruiser.glb",
		"ship_id": "arquitens_cruiser",
		"scale": 1.0,
		"escorts": 2,
		"color": Color(0.96, 0.40, 0.26),
		"alert": "HOLONET SCAN: Imperial Light Cruiser on patrol ahead.",
		"reward": {"xp": 220, "credits": 400, "resources": {"durasteel": 3, "circuits": 2}},
	},
	"distressed_freighter": {
		"label": "Distressed Frontier Freighter",
		"weight": 0.38,
		"flagship": "res://assets/models/ships/ship_yt1300.glb",
		"scale": 1.0,
		"escorts": 2,
		"color": Color(0.32, 0.86, 0.98),
		"alert": "HOLONET SOS: Frontier freighter under TIE attack — assist to claim salvage!",
		"reward": {"xp": 140, "credits": 240, "resources": {"durasteel": 2, "circuits": 2}},
	},
	"roaming_star_destroyer": {
		"label": "Roaming Imperial Destroyer",
		"weight": 0.14,
		"flagship": "res://assets/models/ships/ship_venator_destroyer.glb",
		"ship_id": "venator_destroyer",
		"scale": 1.0,
		"escorts": 3,
		"color": Color(0.98, 0.28, 0.24),
		"alert": "HOLONET ALERT: Roaming Imperial Destroyer sighted in deep sector! Evade or engage escorts.",
		"reward": {"xp": 320, "credits": 650, "resources": {"durasteel": 4, "circuits": 3, "beskar": 1}},
	},
}

var _active_encounters: Array[Dictionary] = []
var _cooldown: float = 110.0
var _counter: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_cooldown = _rng.randf_range(MIN_COOLDOWN_SEC, MAX_COOLDOWN_SEC)


func tick_sublight(delta: float, ship_node: Node3D, in_space: bool) -> void:
	# Clean up despawned / resolved encounters
	if ship_node != null and is_instance_valid(ship_node):
		var ship_pos: Vector3 = ship_node.global_position
		for i in range(_active_encounters.size() - 1, -1, -1):
			var enc: Dictionary = _active_encounters[i]
			var root_n := enc.get("root", null) as Node3D
			if root_n == null or not is_instance_valid(root_n) or _is_over(enc):
				_free_encounter(enc)
				_active_encounters.remove_at(i)
				continue
			if root_n.global_position.distance_to(ship_pos) > DESPAWN_DISTANCE:
				_free_encounter(enc)
				_active_encounters.remove_at(i)

	if not in_space or ship_node == null or not is_instance_valid(ship_node):
		return
	if _active_encounters.size() >= MAX_ACTIVE_ENCOUNTERS:
		return
	var speed: float = 0.0
	if ship_node is CharacterBody3D:
		speed = (ship_node as CharacterBody3D).velocity.length()
	elif ship_node.get("velocity") is Vector3:
		speed = (ship_node.get("velocity") as Vector3).length()
	if speed < MIN_CRUISE_SPEED:
		return
	_cooldown -= delta
	if _cooldown <= 0.0:
		_cooldown = _rng.randf_range(MIN_COOLDOWN_SEC, MAX_COOLDOWN_SEC)
		try_spawn_encounter(ship_node)


func _is_over(enc: Dictionary) -> bool:
	return bool(enc.get("resolved", false)) and (str(enc["ship_id"]) == "" or Time.get_ticks_msec() > int(enc["until"]))


# The encounter with the nearest big ship in range, or {}
func big_ship_near(pos: Vector3, reach: float) -> Dictionary:
	var best: Dictionary = {}
	for enc in _active_encounters:
		if str(enc["ship_id"]) != "" and is_instance_valid(enc["root"]) and enc["root"].global_position.distance_to(pos) < reach:
			best = enc
			reach = enc["root"].global_position.distance_to(pos)
	return best


# The big ship becomes a real one (BigShipHijack): the model goes, its living escort is returned
func hand_over(enc: Dictionary) -> Array[AIStarfighter]:
	_active_encounters.erase(enc)
	enc["root"].queue_free()
	var out: Array[AIStarfighter] = []
	for tie in enc["escorts"]:
		if is_instance_valid(tie) and not tie.is_dead:
			out.append(tie)
	return out


func _pick_weighted_type() -> String:
	var total_w: float = 0.0
	for k in ENCOUNTER_SPECS.keys():
		total_w += float(ENCOUNTER_SPECS[k]["weight"])
	var roll: float = _rng.randf_range(0.0, total_w)
	var acc: float = 0.0
	for k in ENCOUNTER_SPECS.keys():
		acc += float(ENCOUNTER_SPECS[k]["weight"])
		if roll <= acc:
			return str(k)
	return "imperial_corvette"


func try_spawn_encounter(ship_node: Node3D, force_type: String = "") -> Dictionary:
	if _active_encounters.size() >= MAX_ACTIVE_ENCOUNTERS:
		return {"ok": false, "reason": "cap_reached"}
	var enc_type: String = force_type if (force_type != "" and ENCOUNTER_SPECS.has(force_type)) else _pick_weighted_type()
	var spec: Dictionary = ENCOUNTER_SPECS[enc_type]
	_counter += 1
	var enc_id: String = "enc_%s_%d" % [enc_type, _counter]

	var origin: Vector3 = ship_node.global_position if (ship_node != null and is_instance_valid(ship_node)) else Vector3.ZERO
	var fwd: Vector3 = -ship_node.global_basis.z.normalized() if (ship_node != null and is_instance_valid(ship_node)) else Vector3.FORWARD
	var right: Vector3 = ship_node.global_basis.x.normalized() if (ship_node != null and is_instance_valid(ship_node)) else Vector3.RIGHT
	var spawn_pos: Vector3 = origin + fwd * _rng.randf_range(760.0, 1250.0) + right * _rng.randf_range(-340.0, 340.0) + Vector3(0.0, _rng.randf_range(-110.0, 140.0), 0.0)

	var enc_root := Node3D.new()
	enc_root.name = "Encounter_%s" % enc_id
	add_child(enc_root)
	enc_root.global_position = spawn_pos

	# Flagship hull mesh (culled at 6,500m, zero shadow cost)
	var model_path: String = str(spec["flagship"])
	var sc: float = float(spec["scale"])
	var flagship_node: Node3D = null
	if ResourceLoader.exists(model_path):
		var ps := load(model_path) as PackedScene
		if ps != null:
			flagship_node = ps.instantiate() as Node3D
			flagship_node.scale = Vector3.ONE * sc
			enc_root.add_child(flagship_node)
			ShipSystems.shut_model(flagship_node, model_path)
			for gi in flagship_node.find_children("*", "GeometryInstance3D", true, false):
				var g := gi as GeometryInstance3D
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				g.visibility_range_end = 6500.0
	if flagship_node == null:
		var proxy := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(18.0, 8.0, 42.0)
		proxy.mesh = bm
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proxy.visibility_range_end = 6500.0
		enc_root.add_child(proxy)

	# Escort TIE wing
	var escort_count: int = int(spec["escorts"])
	var escorts: Array[AIStarfighter] = []
	for k in escort_count:
		var tie := AIStarfighter.new()
		tie.name = "EscortTIE_%s_%d" % [enc_id, k]
		tie.patrol_center = spawn_pos
		tie.orbit_radius = 120.0 + float(k) * 45.0
		tie.orbit_height = spawn_pos.y + float(k - 1) * 26.0
		add_child(tie)
		var ang: float = TAU * float(k) / float(maxi(1, escort_count))
		tie.global_position = spawn_pos + Vector3(cos(ang) * tie.orbit_radius, float(k - 1) * 24.0, sin(ang) * tie.orbit_radius)
		for t_gi in tie.find_children("*", "GeometryInstance3D", true, false):
			var tg := t_gi as GeometryInstance3D
			tg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tg.visibility_range_end = 6500.0
		tie.set_target(ship_node, self)
		tie.destroyed.connect(func(_s: AIStarfighter) -> void: _on_escort_destroyed(enc_id))
		escorts.append(tie)

	var enc_info := {
		"ok": true,
		"id": enc_id,
		"type": enc_type,
		"label": str(spec["label"]),
		"alert": str(spec["alert"]),
		"color": spec["color"],
		"reward": (spec["reward"] as Dictionary).duplicate(true),
		"ship_id": str(spec.get("ship_id", "")),
		"root": enc_root,
		"escorts": escorts,
		"remaining_escorts": escort_count,
		"resolved": false,
	}
	_active_encounters.append(enc_info)
	encounter_spawned.emit(enc_info)
	GameEvents.space_encounter_alert.emit(enc_info)
	GameEvents.toast_message.emit(str(spec["alert"]))
	return enc_info


func _on_escort_destroyed(enc_id: String) -> void:
	for enc in _active_encounters:
		if str(enc.get("id", "")) != enc_id or bool(enc.get("resolved", false)):
			continue
		enc["remaining_escorts"] = maxi(0, int(enc.get("remaining_escorts", 1)) - 1)
		if int(enc["remaining_escorts"]) <= 0:
			enc["resolved"] = true
			enc["until"] = Time.get_ticks_msec() + STAY_MSEC
			var rew: Dictionary = enc.get("reward", {})
			var xp_amt: int = int(rew.get("xp", 120))
			var cr_amt: int = int(rew.get("credits", 200))
			var res_d: Dictionary = rew.get("resources", {}) if rew.get("resources", {}) is Dictionary else {}
			var player: Node = get_tree().get_first_node_in_group("player") if get_tree() != null else null
			if player != null and player.has_method("grant_reward"):
				player.call("grant_reward", xp_amt, cr_amt, res_d, "space_encounter")
			elif HolonetNet != null and not HolonetNet.active_hero.is_empty():
				var st := HeroStats.new()
				st.load_from_hero_dict(HolonetNet.active_hero)
				st.grant_xp(xp_amt, "space_encounter")
				st.credits += cr_amt
				st.add_resources(res_d)
				HolonetNet.save_hero_progress(st.to_progress_dict())
			GameEvents.toast_message.emit("Encounter cleared: %s · +%d cr · +%d XP" % [str(enc["label"]), cr_amt, xp_amt])
			encounter_resolved.emit(enc_id, rew)
		return


func apply_origin_shift(shift: Vector3) -> void:
	if shift == Vector3.ZERO:
		return
	for enc in _active_encounters:
		var root_n := enc.get("root", null) as Node3D
		if root_n != null and is_instance_valid(root_n):
			root_n.global_position -= shift
			root_n.reset_physics_interpolation()
		for tie in enc.get("escorts", []):
			if tie != null and is_instance_valid(tie):
				tie.global_position -= shift
				tie.patrol_center -= shift
				tie.reset_physics_interpolation()


func _free_encounter(enc: Dictionary) -> void:
	var root_n := enc.get("root", null) as Node3D
	if root_n != null and is_instance_valid(root_n):
		root_n.queue_free()
	for tie in enc.get("escorts", []):
		if tie != null and is_instance_valid(tie):
			tie.queue_free()


func clear_all() -> void:
	for enc in _active_encounters:
		_free_encounter(enc)
	_active_encounters.clear()


func get_active_encounter_count() -> int:
	return _active_encounters.size()


func get_active_waypoints(observer_pos: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for enc in _active_encounters:
		var root_n := enc.get("root", null) as Node3D
		if root_n == null or not is_instance_valid(root_n) or _is_over(enc):
			continue
		out.append({
			"id": str(enc["id"]),
			"name": str(enc["label"]),
			"pos": root_n.global_position,
			"dist": observer_pos.distance_to(root_n.global_position),
			"color": enc["color"],
		})
	return out
