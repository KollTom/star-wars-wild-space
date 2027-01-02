class_name Jawa
extends Creature
# One of the crew. On the land it is a Creature like any other; aboard it moves from room to room in the crawler's own
# coordinates, along Sandcrawler.WAY. CrawlerMind tells it where to be: go_to() for a place aboard, go_out() for the land.

const ABOARD := 256  # bits of pack(), above those of Creature
const ARMED := 512

var crawler: Sandcrawler
var aboard := false
var inside_wanted := false
var armed := false
var at_way := 1          # the point of WAY it is at, or left last
var spot := Vector3.ZERO  # where it is aboard, in the crawler's coordinates
var berth_way := 1       # where it should be ...
var berth := Vector3.ZERO
var berth_yaw := 0.0
var berth_act: StringName = &"idle"
var on_way := false      # still walking to its berth
var shot_cd := 0.0

var _gun: MeshInstance3D
var _load: MeshInstance3D
var _lane := 0.0
var _net_spot := Vector3.ZERO


func setup(a_world: CreatureWorld, a_group: CreatureGroup, a_kind: Dictionary, a_young: bool, a_size: float = randf()) -> void:
	super(a_world, a_group, a_kind, a_young, a_size)
	size = lerpf(0.94, 1.08, a_size)
	_model.scale = Vector3.ONE * size
	var cap := _shape.shape as CapsuleShape3D  # upright, other than an animal
	cap.radius = float(kind["radius"]) * size
	cap.height = float(kind["height"]) * size
	_shape.rotation.x = 0.0
	_shape.position.y = cap.height * 0.5
	_gun = _model.find_child("Blaster", true, false)
	_gun.visible = false
	_load = _model.find_child("Load", true, false)
	if _load != null:
		_load.visible = false
	_dress()
	_lane = lerpf(-0.9, 0.9, a_size)
	for m in _skins:
		m.visibility_range_end = 130.0


func arm(on: bool) -> void:
	armed = on
	_gun.visible = on


const ROBES := {"JawaRobe": {"jawa": Color(0.35, 0.235, 0.15), "tinker": Color(0.41, 0.31, 0.21), "chief": Color(0.33, 0.185, 0.12)},
	"JawaHem": {"jawa": Color(0.27, 0.17, 0.10), "tinker": Color(0.33, 0.23, 0.15), "chief": Color(0.66, 0.44, 0.22)}}
static var _cloth: Dictionary = {}


func _dress() -> void:
	var who: String = str(kind["model"]).trim_prefix("jawa_").trim_suffix(".glb")
	for m in _skins:
		for i in m.mesh.get_surface_count():
			var was := m.mesh.surface_get_material(i) as StandardMaterial3D
			if was == null or not ROBES.has(was.resource_name):
				continue
			var id: String = who + was.resource_name
			if not _cloth.has(id):
				var cloth := ShaderMaterial.new()
				cloth.shader = load("res://assets/shaders/jawa_cloth.gdshader")
				cloth.set_shader_parameter("weave", was.albedo_texture)
				cloth.set_shader_parameter("tint", ROBES[was.resource_name][who])
				_cloth[id] = cloth
			m.set_surface_override_material(i, _cloth[id])


func carry(on: bool) -> void:
	carrying = on and _load != null
	if _load != null:
		_load.visible = carrying


## To a place aboard: way is the point of Sandcrawler.WAY it is next to
func go_to(way: int, at: Vector3, yaw: float, doing: StringName, speed: float) -> void:
	inside_wanted = true
	berth_way = way
	berth = at
	berth_yaw = yaw
	berth_act = doing
	pace = speed


func go_out(at: Vector3, speed: float) -> void:
	inside_wanted = false
	goal = at
	pace = speed


## Aboard: does this for a moment, whatever its berth says
func soothe_aboard(clip: StringName, seconds: float) -> void:
	_play(clip)
	_busy = seconds
	_strike_t = -1.0


## Put there at once, while nobody looks
func appear(way: int, at: Vector3, yaw: float) -> void:
	aboard = true
	inside_wanted = true
	at_way = way
	spot = at
	berth = at
	berth_way = way
	berth_yaw = yaw
	moving = 0.0
	_air = false
	_busy = 0.0
	rotation = Vector3.ZERO
	_model.quaternion = Quaternion.IDENTITY
	_ride(yaw)
	reset_physics_interpolation()


func shift(offset: Vector3) -> void:
	if aboard:
		return  # the crawler takes it along
	super(offset)


func _ride(yaw: float) -> void:
	global_transform = crawler.global_transform * Transform3D(Basis(Vector3.UP, yaw), spot)


func _local_yaw() -> float:
	return angle_difference(crawler.global_rotation.y, global_rotation.y)


func tick(delta: float) -> void:
	shot_cd -= delta
	if world.held_by_force == self or _air:
		if aboard and not is_dead:
			aboard = false
		super(delta)
		if not _air and not is_dead and crawler != null and crawler.holds(global_position):  # dropped on the deck
			spot = crawler.to_local(global_position)
			at_way = crawler.way_near(spot)
			spot.y = crawler.way(at_way).y
			aboard = true
		return
	if aboard:
		_tick_aboard(delta)
		return
	if inside_wanted and not is_dead:
		goal = crawler.to_global(crawler.way(0))
		gaze = goal
		if dist_to(goal) < 1.1 and crawler.ramp > 0.9:
			aboard = true
			at_way = 0
			spot = crawler.to_local(global_position)
			on_way = true
			_tick_aboard(delta)
			return
	super(delta)


func _tick_aboard(delta: float) -> void:
	_anim.advance(delta)
	var yaw: float = _local_yaw()
	if is_dead:
		dead_for += delta
		if dead_for > 25.0:
			visible = false
		_ride(yaw)
		return
	if _busy > 0.0:
		_busy -= delta
		if _strike_t > 0.0:
			_strike_t -= delta
			if is_instance_valid(_prey):
				yaw = _turned(yaw, crawler.to_local(_prey.global_position) - spot, delta)
			if _strike_t <= 0.0:
				_land_strike()
		_ride(yaw)
		return
	# Along the chain of points, then across the room to the berth
	var aim: Vector3 = berth
	var last: bool = at_way == berth_way and inside_wanted
	if not last:
		var next: int = at_way + signi((berth_way if inside_wanted else 0) - at_way)
		aim = crawler.way(next) + Vector3(_lane * (0.5 if next > 0 else 1.0), 0.0, 0.0)
		if not inside_wanted and at_way == 0:
			_step_off()
			return
		if next == 0 and crawler.ramp < 0.9:  # waits behind the shut ramp
			aim = spot
		elif spot.distance_to(aim) < 0.35:
			at_way = next
	var to: Vector3 = aim - spot
	var speed: float = pace if to.length() > 0.12 else 0.0
	on_way = not last or speed > 0.0
	if speed > 0.0:
		yaw = _turned(yaw, to, delta)
		moving = move_toward(moving, speed, float(kind["accel"]) * delta)
		spot = spot.move_toward(aim, moving * delta)
	else:
		moving = 0.0
		if last:
			var off: float = angle_difference(yaw, berth_yaw)
			yaw += clampf(off, -delta * 5.0, delta * 5.0)
	_ride(yaw)
	if moving < 0.12:
		_play(act if act != &"idle" else berth_act if last else &"idle")
	elif moving < float(kind["run_clip"]) * 0.62 * size:
		_play(&"walk", moving / (float(kind["walk_clip"]) * size))
	else:
		_play(&"run", clampf(moving / (float(kind["run_clip"]) * size), 0.55, 1.7))


func _turned(yaw: float, to: Vector3, delta: float) -> float:
	if _flat(to).length() < 0.05:
		return yaw
	return yaw + clampf(angle_difference(yaw, atan2(-to.x, -to.z)), -delta * 8.0, delta * 8.0)


func _step_off() -> void:
	aboard = false
	var at: Vector3 = global_position
	rotation = Vector3(0.0, global_rotation.y, 0.0)
	global_position = Vector3(at.x, world.ground_y(at, at.y), at.z)
	_heading = -global_basis.z
	_stuck_at = global_position


## The clip "attack" has come to the shot: an ion bolt instead of a bite
func _land_strike() -> void:
	_strike_t = -1.0
	if not is_instance_valid(_prey):
		return
	var from: Vector3 = global_transform * Vector3(0.08, 0.66, -0.62) * 1.0
	var to: Vector3 = _prey.global_position + Vector3.UP * 1.0 - from
	var miss: float = 0.055 if to.length() > 7.0 else 0.03
	var bolt := BlasterBolt.new()
	get_tree().current_scene.add_child(bolt)
	bolt.is_stun = true
	bolt.setup(from, to.normalized() + Vector3(randf_range(-miss, miss), randf_range(-miss, miss) * 0.6, randf_range(-miss, miss)), true, float(kind["damage"]), self, 30.0)
	CreatureCatalog.cry(self, "jawa_ion.wav")


## From here it can see and hit that point
func sees(p: Vector3) -> bool:
	var eye: Vector3 = global_position + Vector3.UP * 0.85
	return not world.blocked(eye, p - eye)


func facing(p: Vector3) -> float:
	return (-global_basis.z).dot(_flat(p - global_position).normalized())


func apply_combat_knockback(impulse: Vector3) -> void:
	if aboard:
		world.claim(group)  # walls everywhere: it only staggers
		return
	super(impulse)


func revive() -> void:
	super()
	arm(false)


# --- co-op ----------------------------------------------------------------------------------------------------
func pack(into: PackedFloat32Array) -> void:
	super(into)
	var n: int = into.size()
	var bits: int = int(into[n - 3]) | (ARMED if armed else 0)
	if aboard:
		bits |= ABOARD
		into[n - 7] = spot.x
		into[n - 6] = spot.y
		into[n - 5] = spot.z
		into[n - 4] = _local_yaw()
	into[n - 3] = float(bits)


func unpack(from: PackedFloat32Array, at: int, offset: Vector3) -> void:
	var bits := int(from[at + 4])
	if crawler != null:  # the first of the crew may be aboard, so nobody can go by its place
		offset = Vector3(roundf((crawler.global_position.x - from[at]) / 1440.0), 0.0, roundf((crawler.global_position.z - from[at + 2]) / 1440.0)) * 1440.0
	super(from, at, Vector3.ZERO if bits & ABOARD != 0 else offset)
	arm(bits & ARMED != 0)
	if bits & ABOARD != 0:
		_net_spot = Vector3(_net[0], _net[1], _net[2])
		if not aboard:
			spot = crawler.to_local(global_position)
			if spot.distance_to(_net_spot) > 4.0:
				spot = _net_spot
	elif aboard:
		rotation = Vector3(0.0, global_rotation.y, 0.0)
	aboard = bits & ABOARD != 0


func mirror(delta: float) -> void:
	if not aboard or _net.is_empty():
		super(delta)
		return
	_anim.advance(delta)
	var t: float = 1.0 - exp(-9.0 * delta)
	spot = _net_spot if spot.distance_to(_net_spot) > 6.0 else spot.lerp(_net_spot, t)
	_ride(lerp_angle(_local_yaw(), _net[3], t))
	var bits := int(_net[4])
	if bits & 32 == 0:
		var clip: int = bits & 15
		if clip != _net_clip or _anim.get_animation(CLIPS[clip]).loop_mode != Animation.LOOP_NONE:
			_play(CLIPS[clip], _net[5])
		_net_clip = clip


func take_over() -> void:
	var was: Vector3 = spot
	super()
	if aboard:
		spot = was
		at_way = crawler.way_near(spot)
		on_way = true
