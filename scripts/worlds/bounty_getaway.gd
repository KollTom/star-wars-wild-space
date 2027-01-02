class_name BountyGetaway
extends StaticBody3D

# The speeder or ship a wanted target escapes with. It is parked near them from the start, so it can be spotted and
# wrecked beforehand. A speeder carries them to a new hideout close by, a ship takes them to space.

signal arrived()  # the speeder has reached the new hideout, the rider is on foot again
signal took_off()  # the ship is gone, with the rider in it
signal wrecked()

enum State { PARKED, STARTING, MOVING, DONE, WRECKED }

const SPEEDER_HP: float = 260.0
const SHIP_HP: float = 1100.0
const SPEEDER_SPEED: float = 19.0
const SPEEDER_START_SEC: float = 1.6
const SHIP_START_SEC: float = 5.0
const HOP_MAX: float = 2.6  # a route may cross things this high
const CLIFF_MAX: float = 3.0  # and cliffs up to this high, which the speeder jumps

var state: State = State.PARKED
var is_ship: bool = false
var health: HealthComponent
var model_id: String = ""  # in the ShipCatalog or VehicleCatalog
var reach: float = 3.0  # how close the rider has to get

var _ground_height: Callable
var _goal: Vector3 = Vector3.ZERO  # in the parent region, which moves when the planet wraps around
var _speed: float = 0.0
var _t: float = 0.0
var _hover: float = 0.9
var _spec: Dictionary = {}
var _jumping: bool = false
var _jump_v: float = 0.0
var _jump_cd: float = 0.0
var _seat: Vector3 = Vector3.ZERO
var _rider: FrontierNPC
var net: Dictionary = {}  # co-op, see FightSync


# Call after adding to the tree. model is a VehicleCatalog id for speeders and a ship .glb path for ships.
func setup(model: String, ground_height: Callable) -> void:
	_ground_height = ground_height
	is_ship = model.begins_with("res://")
	model_id = ShipWrecks.ship_id(model) if is_ship else model
	var size: Vector3
	var path: String = model
	if not is_ship:
		_spec = VehicleCatalog.get_spec(model)
		path = str(_spec["model_path"])
		_seat = (_spec["rider_seat_offset"] as Vector3) + Vector3.DOWN * 0.15
		size = Vector3(float(_spec["half_w"]) * 2.0, 1.1, float(_spec["half_l"]) * 2.0)
	var body := (load(path) as PackedScene).instantiate() as Node3D
	add_child(body)
	if is_ship:
		var bounds := AABB()
		for mi: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			bounds = bounds.merge(global_transform.affine_inverse() * mi.global_transform * mi.get_aabb())
		size = Vector3(bounds.size.x, bounds.end.y, bounds.size.z) * 0.9
	reach = maxf(size.x, size.z) * 0.5 + 2.0
	collision_layer = 1 << 3  # what the hero's shots and swings look for
	collision_mask = 0
	add_child(_box(size))
	var solid := StaticBody3D.new()  # to walk into; also keeps guards' stray bolts off the hull
	solid.name = "Solid"
	solid.add_child(_box(size * 0.94))
	add_child(solid)
	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = SHIP_HP if is_ship else SPEEDER_HP
	add_child(health)
	health.died.connect(_on_wrecked)
	add_to_group("enemy_turrets")  # so grenades reach it
	add_to_group(SaberCuts.GROUP)
	_hover = 0.1 if is_ship else 0.9
	CurvedWorldHelper.apply_recursive(self)


func _box(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	return shape


func is_usable() -> bool:
	return state == State.PARKED


func is_leaving() -> bool:
	return state == State.STARTING or state == State.MOVING


# Seconds until it leaves
func start_left() -> float:
	return _t if state == State.STARTING else 0.0


func board(rider: FrontierNPC, away_from: Vector3) -> void:
	_rider = rider
	rider.set_physics_process(false)
	rider._stop_telegraph()
	rider.reparent(self)
	rider.health.died.connect(_drop_rider)
	(get_node("Solid") as StaticBody3D).collision_layer = 0
	if is_ship:
		rider.visible = false
		rider.collision_layer = 0
	else:
		rider.position = _seat
		rider.rotation = Vector3.ZERO
		_sit(rider)
		_goal = (get_parent() as Node3D).to_local(_pick_hideout(away_from))
	state = State.STARTING
	_t = SHIP_START_SEC if is_ship else SPEEDER_START_SEC
	AudioDirector.play_sfx_3d("sfoil_actuate", global_position, 2.0, 0.0, 90.0)


# Co-op: another game drives it
func follow(new_state: int, left: float) -> void:
	var before: State = state
	state = new_state as State
	_t = left
	(get_node("Solid") as StaticBody3D).collision_layer = 0 if is_leaving() else 1
	if state == State.DONE and before != State.DONE:
		(took_off if is_ship else arrived).emit()


func _physics_process(delta: float) -> void:
	if FightSync.is_mirror(self):
		return
	match state:
		State.STARTING:
			_t -= delta
			if is_ship:
				position.y += 0.35 * delta
			if _t <= 0.0:
				state = State.MOVING
				_t = 0.0
		State.MOVING:
			_t += delta
			if is_ship:
				_speed = minf(_speed + 14.0 * delta, 70.0)
				global_position += (Vector3.UP - global_basis.z * minf(_t * 0.5, 1.5)).normalized() * _speed * delta
				if _t > 3.5:
					state = State.DONE
					took_off.emit()
			else:
				_drive(delta)


func _drive(delta: float) -> void:
	var to: Vector3 = (get_parent() as Node3D).to_global(_goal) - global_position
	to.y = 0.0
	var dist: float = to.length()
	_speed = minf(minf(_speed + 9.0 * delta, SPEEDER_SPEED), maxf(3.0, dist * 0.9))
	if dist < 1.0 or _t > 25.0:
		state = State.DONE
		(get_node("Solid") as StaticBody3D).collision_layer = 1
		_drop_rider()
		arrived.emit()
		return
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-5.0 * delta))
	global_position += to / dist * _speed * delta
	var y: float = _surface(global_position).y + _hover
	_jump_cd -= delta
	if not _jumping and _jump_cd <= 0.0 and absf(_surface(global_position + to / dist * _speed * 0.35).y + _hover - y) > 1.2:
		_jumping = true
		_jump_cd = HoverVehicle.JUMP_COOLDOWN
		_jump_v = HoverVehicle.jump_speed(_spec)
	if _jumping:
		_jump_v -= HoverVehicle.JUMP_GRAVITY * delta
		global_position.y = maxf(global_position.y + _jump_v * delta, y - 0.5)
		_jumping = _jump_v > 0.0 or global_position.y > y
		return
	global_position.y = maxf(lerpf(global_position.y, y, 1.0 - exp(-7.0 * delta)), y - 0.5)


func has_way_out() -> bool:
	return _pick_hideout(global_position + Vector3.BACK).distance_to(global_position) > 35.0


# The longest clear drive away from the hero that ends on open ground
func _pick_hideout(away_from: Vector3) -> Vector3:
	var away: Vector3 = global_position - away_from
	away.y = 0.0
	var best: Vector3 = global_position
	var best_score: float = 0.0
	for i in 24:
		var dir: Vector3 = away.normalized().rotated(Vector3.UP, TAU * float(i) / 24.0)
		var last: Vector3 = _surface(global_position)
		var reach: float = 0.0
		while reach < 125.0:
			var next: Vector3 = _surface(last + dir * 4.0)
			if absf(next.y - last.y) > CLIFF_MAX or next.y - float(_ground_height.call(next.x, next.z)) > HOP_MAX:
				break
			last = next
			reach += 4.0
		var score: float = reach * (1.5 + dir.dot(away.normalized()))
		if reach > 20.0 and score > best_score:
			best_score = score
			best = last - dir * 6.0
	return best


# What you would stand on there: terrain, or the top of anything solid
func _surface(at: Vector3) -> Vector3:
	var ground: float = float(_ground_height.call(at.x, at.z))
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, ground + 40.0, at.z), Vector3(at.x, ground - 2.0, at.z), 1)
	q.exclude = [get_rid(), (get_node("Solid") as StaticBody3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(at.x, maxf(ground, (hit["position"] as Vector3).y) if not hit.is_empty() else ground, at.z)


func _on_wrecked() -> void:
	if state == State.DONE and is_ship:
		return
	FightSync.on_death(self)
	state = State.WRECKED
	collision_layer = 0
	remove_from_group("enemy_turrets")
	remove_from_group(SaberCuts.GROUP)
	(get_node("Solid") as StaticBody3D).collision_layer = 0
	var host: Node = get_tree().current_scene
	VehicleCrashFX.spawn_impact_vfx(host, global_position + Vector3.UP, "catastrophic" if is_ship else "hard")
	VehicleCrashFX.spawn_wreckage_breakup(host, global_transform, -global_basis.z * _speed)
	AudioDirector.play_sfx_3d("ship_explosion", global_position, 2.0, 0.05, 120.0)
	_drop_rider()
	visible = false
	wrecked.emit()


func _drop_rider() -> void:
	if _rider == null or not is_instance_valid(_rider):
		return
	var rider: FrontierNPC = _rider
	_rider = null
	rider.health.died.disconnect(_drop_rider)
	rider.reparent(get_parent())
	var spot: Vector3 = _surface(to_global(Vector3(reach if is_ship else 2.8, 0.0, 0.0)))
	rider.global_position = spot + Vector3.UP * 0.4
	rider.rotation = Vector3(0.0, rotation.y, 0.0)
	rider._home_local = rider.position
	rider.visible = true
	rider.anim_player.active = true
	rider.set_physics_process(true)
	if not rider.health_is_gone():
		rider.collision_layer = 1 << 3


# There is no riding clip, so bend the legs by hand
static func _sit(rider: FrontierNPC) -> void:
	rider._play_anim(&"idle")
	rider.anim_player.advance(0.3)
	rider.anim_player.active = false
	var skel := rider.model_root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for side in ["L", "R"]:
		for bend: Array in [["Thigh." + side, 1.35], ["Shin." + side, -1.35]]:
			var bone: int = skel.find_bone(bend[0])
			skel.set_bone_pose_rotation(bone, skel.get_bone_pose_rotation(bone) * Quaternion(Vector3.RIGHT, bend[1]))
