class_name RideAnimal
extends HoverVehicle

# A tamed animal with a rider. It sits in the speeder's place (camera, HUD bar, map, world edge and co-op treat it like one),
# but walks: slower than a speeder, climbs steep ground, jumps, and shrugs off what breaks a speeder.
# Its numbers are in CreatureCatalog.RIDES. AnimalKeeper makes it when the player mounts and takes it away afterwards.

signal exhausted  # hurt too much: throws the rider off, but never dies

const GRAVITY := 20.0
const STEEP := 0.55  # ground whose normal.y is lower than this is a wall
const RAM_SPEED := 7.0

enum { ON_GROUND, IN_AIR, SPITTING }

var kind: Dictionary
var doing: int = ON_GROUND

var _anim: AnimationPlayer
var _bones: Skeleton3D
var _body: int
var _speed := 0.0
var _pitch := 0.0
var _spit_t := 0.0  # until the lava leaves the mouth
var _spit_cd := 0.0
var _air_t := 0.0
var _quiet_t := 0.0  # since the last hit
var _rammed: Dictionary = {}  # instance id -> msec


func _init(species: String) -> void:
	kind = CreatureCatalog.SPECIES[species]
	vehicle_spec = CreatureCatalog.RIDES[species].duplicate()
	vehicle_spec["id"] = species
	vehicle_spec["name"] = kind["name"]
	vehicle_spec["model_path"] = CreatureCatalog.MODELS + str(kind["model"])


func _ready() -> void:
	super()
	load_vehicle_spec(vehicle_spec)
	remove_from_group("force_telekinesis_vehicles")
	_thruster_fx.visible = false
	_col_shape.disabled = true  # the speeder's box would catch on every slope
	var cap := CapsuleShape3D.new()
	cap.radius = float(kind["radius"])
	cap.height = float(kind["height"])
	var shape := CollisionShape3D.new()
	shape.shape = cap
	shape.position.y = cap.height * 0.5
	add_child(shape)
	floor_max_angle = acos(STEEP)
	floor_snap_length = 0.9


func load_vehicle_spec(spec: Dictionary) -> void:
	super(spec)
	has_weapon = spec.get("spits", false)
	_anim = _model_root.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip: String in ["idle", "walk", "run"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.play(&"idle")
	_bones = _model_root.find_children("*", "Skeleton3D", true, false)[0]
	_body = _bones.find_bone("body")


func enter_vehicle() -> void:
	pilot_active = true
	controls_locked = false
	collision_layer = 1 << 1
	sync_camera_preference()
	GameSettings.capture_mouse_if_focused()
	var tip := "Riding the %s — %s gallops · %s jumps · %s climbs off" % [vehicle_spec["name"], InputPromptHelper.key_label(&"sprint", "Shift"), InputPromptHelper.key_label(&"jump", "Space"), InputPromptHelper.key_label(&"force_push", "F")]
	GameEvents.toast_message.emit(tip + (" · %s spits lava" % InputPromptHelper.key_label(&"slide", "C") if has_weapon else ""))


func get_tk_mass_kg() -> float:
	return kind["mass_kg"]


## Where the rider sits, moving with the animal's back
func get_rider_seat_local_transform() -> Transform3D:
	var back := Transform3D.IDENTITY
	if _bones != null:
		var rig: Transform3D = _model_root.global_transform.affine_inverse() * _bones.global_transform
		back = rig * _bones.get_bone_global_pose(_body) * _bones.get_bone_global_rest(_body).affine_inverse() * rig.affine_inverse()
	var seat: Transform3D = (_model_root.transform * back) * Transform3D(Basis(), vehicle_spec["rider_seat_offset"])
	return seat.orthonormalized()


func _physics_process(delta: float) -> void:
	_spit_cd -= delta
	_quiet_t += delta
	if _quiet_t > 8.0:
		hull = minf(max_hull, hull + max_hull * 0.03 * delta)
	var drive := 0.0
	var gallop := false
	if pilot_active and not controls_locked:
		drive = Input.get_axis("move_back", "move_forward")
		rotation.y += Input.get_axis("move_right", "move_left") * float(vehicle_spec["turn_rate"]) * delta
		gallop = boost_key.wants_boost(boost_fuel) and drive > 0.0
		if Input.is_action_just_pressed("jump"):
			jump()
		if Input.is_action_just_pressed("slide"):
			fire_cannon()
	boost_fuel = clampf(boost_fuel + (-14.0 if gallop else 12.0) * delta, 0.0, 100.0)
	_move(drive, gallop, delta)
	_ram()
	_speed = Vector2(velocity.x, velocity.z).length()
	if _spit_t > 0.0:
		_spit_t -= delta
		if _spit_t <= 0.0:
			CreatureSpit.throw(self, mouth(), _aim(), vehicle_spec["spit_damage"], _rider)
	doing = SPITTING if _spit_cd > float(vehicle_spec.get("spit_pause", 0.0)) - 0.7 and has_weapon else (IN_AIR if _air_t > 0.12 else ON_GROUND)
	_bank_rad = float(doing)  # co-op sends this for speeders
	_show(_speed, velocity.y, delta)
	if _rider != null and is_instance_valid(_rider) and _rider.get_parent() == self:
		_rider.transform = get_rider_seat_local_transform()
	if pilot_active:
		_look(delta)


func _move(drive: float, gallop: bool, delta: float) -> void:
	var want: float = drive * float(vehicle_spec["boost_speed"] if gallop else (vehicle_spec["max_speed"] if drive > 0.0 else 3.0))
	var fwd: Vector3 = -global_basis.z
	if want > 0.0 and _wall_ahead(fwd):
		want = 0.0
	var now: float = velocity.dot(fwd)
	var grip: float = 0.35 if not is_on_floor() else 1.0
	now = move_toward(now, want, (9.0 if absf(want) > absf(now) else 14.0) * grip * delta)
	velocity = Vector3(fwd.x * now, velocity.y, fwd.z * now)
	if is_on_floor():
		_air_t = 0.0
	else:
		_air_t += delta
		velocity.y -= GRAVITY * delta
	move_and_slide()


# The body is a capsule in the middle; this keeps the head out of walls
func _wall_ahead(fwd: Vector3) -> bool:
	var from: Vector3 = global_position + Vector3.UP * float(kind["height"]) * 0.6
	var hit: Dictionary = _ray(from, from + fwd * (float(kind["length"]) * 0.5 + 0.7))
	return not hit.is_empty() and hit["normal"].y < STEEP


func can_jump() -> bool:
	return is_on_floor() and _air_t <= 0.12 and boost_fuel >= 12.0  # the key arrives twice, as an event too


func jump() -> bool:
	if not can_jump():
		return false
	boost_fuel -= 12.0
	velocity.y = sqrt(2.0 * GRAVITY * float(vehicle_spec["jump"]))
	_air_t = 0.13
	AudioDirector.play_sfx_3d("jump_whoosh", global_position, -4.0, 0.1)
	return true


func toss(speed: Vector3) -> void:
	velocity.y = speed.y
	_air_t = 0.13


## Left mouse button with empty hands, like the cannon of a speeder, or the slide key with a weapon in hand
func fire_cannon() -> void:
	if not has_weapon or _spit_cd > 0.0:
		return
	_spit_cd = vehicle_spec["spit_pause"]
	_spit_t = 0.36


func mouth() -> Vector3:
	return global_transform * Vector3(0.0, float(kind["height"]) * 0.85, -float(kind["length"]) * 0.5 - 1.3)


func _aim() -> Vector3:
	if _rider != null and _rider.has_method("get_aim_point"):
		return _rider.get_aim_point(70.0)
	return global_position - global_basis.z * 25.0


# Whoever stands in the way of a galloping animal gets knocked aside
func _ram() -> void:
	if _speed < RAM_SPEED:
		return
	var nose: Vector3 = global_position - global_basis.z * float(kind["length"]) * 0.6
	for n in get_tree().get_nodes_in_group("combat_enemies"):
		var foe := n as Node3D
		if foe == null or foe.global_position.distance_squared_to(nose) > 5.0 or Time.get_ticks_msec() - int(_rammed.get(foe.get_instance_id(), -2000)) < 1200:
			continue
		var hc := foe.get_node_or_null("HealthComponent") as HealthComponent
		if hc == null or hc.is_dead:
			continue
		_rammed[foe.get_instance_id()] = Time.get_ticks_msec()
		var dmg: float = float(vehicle_spec["ram"]) * _speed / float(vehicle_spec["boost_speed"])
		hc.take_damage(dmg, false, foe.global_position + Vector3.UP, "ram")
		GameEvents.player_damaged_target.emit(foe, int(round(dmg)))
		if foe.has_method("apply_combat_knockback"):
			foe.call("apply_combat_knockback", -global_basis.z * _speed + Vector3.UP * 4.0)
		_cam_shake = 0.6


func apply_crash_impact(_normal: Vector3, _at: Vector3, _impact: float, _before: Vector3 = Vector3.ZERO) -> Dictionary:
	return {"severity": "light", "hull_damage": 0.0, "pilot_damage": 0.0}  # it looks where it steps


func receive_projectile_hit(dmg: float, hit_pos: Vector3, source_kind: String = "small_arms") -> void:
	if hull <= 0.0 or dmg <= 0.0:
		return
	hull = maxf(0.0, hull - dmg)
	_quiet_t = 0.0
	GameEvents.damage_dealt.emit(hit_pos, int(round(dmg)), false, source_kind)
	if randf() < 0.35 or hull <= 0.0:
		CreatureCatalog.cry(self, kind["hurt"])
	if hull <= 0.0:
		exhausted.emit()


# ---------------------------------------------------------------- looks, also for the copy friends see in co-op

## Co-op: this one follows a friend's animal
func mirror(vel: Vector3, state: float, delta: float) -> void:
	doing = int(state)
	_show(Vector2(vel.x, vel.z).length(), vel.y, delta)


func _show(speed: float, rise: float, delta: float) -> void:
	var trot: float = minf(float(kind["walk_clip"]) * 3.0, float(kind["run_clip"]) * 0.6)
	if doing == IN_AIR:
		_play(&"jump", 0.75)
	elif doing == SPITTING and speed < 1.0:
		_play(&"spit")
	elif speed < 0.15:
		_play(&"idle")
	elif speed < trot:
		_play(&"walk", speed / float(kind["walk_clip"]))
	else:
		_play(&"run", clampf(speed / float(kind["run_clip"]), 0.55, 2.1))
	_anim.advance(delta)
	# Lie on the slope: ground under chest and hips
	var half: float = float(kind["length"]) * 0.38
	var lean: float = clampf(rise * 0.05, -0.35, 0.4)
	var sink := 0.0
	if doing != IN_AIR:
		var a: float = _ground_at(-half)
		var b: float = _ground_at(half)
		lean = clampf(atan2(a - b, half * 2.0), -0.75, 0.75)
		sink = clampf((a + b) * 0.5, -0.5, 0.1)
	var t: float = 1.0 - exp(-9.0 * delta)
	_pitch = lerpf(_pitch, lean, t)
	_model_root.rotation = Vector3(_pitch, 0.0, 0.0)
	_model_root.position.y = lerpf(_model_root.position.y, sink, t)


# Height of the ground at this distance along the body, above the feet
func _ground_at(z: float) -> float:
	var p: Vector3 = global_transform * Vector3(0.0, 0.0, z)
	var hit: Dictionary = _ray(p + Vector3.UP * 1.7, p + Vector3.DOWN * 1.7)
	return hit["position"].y - global_position.y if not hit.is_empty() else 0.0


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 << 0, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func _play(clip: StringName, speed: float = 1.0) -> void:
	_anim.speed_scale = speed
	if _anim.assigned_animation != String(clip):
		_anim.play(clip, 0.2)


func _look(delta: float) -> void:
	_look_idle_t += delta
	if _look_idle_t > LOOK_RECENTER_DELAY and _speed > 2.0:
		_look_yaw = lerpf(_look_yaw, 0.0, 1.0 - exp(-3.0 * delta))
	_cam_shake = maxf(0.0, _cam_shake - delta * 4.0)
	var seat: Vector3 = get_rider_seat_local_transform().origin
	_cockpit_cam.position = _cockpit_cam.position.lerp(seat + Vector3(0.0, vehicle_spec["eyes"], -0.12), 1.0 - exp(-14.0 * delta))
	_cockpit_cam.rotation = Vector3(_aim_pitch, _look_yaw, 0.0)
	var d: float = vehicle_spec["chase_dist"]
	_chase_cam.position = Vector3(0.0, maxf(0.6, float(vehicle_spec["chase_height"]) - sin(_aim_pitch) * d * 0.48), cos(_aim_pitch) * d).rotated(Vector3.UP, _look_yaw)
	_chase_cam.rotation = Vector3(_aim_pitch, _look_yaw, 0.0)
	_zoom(delta, 80.0 if _speed > float(vehicle_spec["max_speed"]) + 1.0 else 72.0)
	_chase_cam.h_offset = randf_range(-1.0, 1.0) * _cam_shake * 0.16
