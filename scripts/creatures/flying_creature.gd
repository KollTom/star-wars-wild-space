class_name FlyingCreature
extends Creature

# An animal with wings. On its feet it is like any other Creature; aloft it glides in curves, beats its wings to climb,
# folds them to dive and leans into every turn. Orders while aloft: fly_to, fly_pace, land_at, prey.

const WINGED: Array[StringName] = [&"soar", &"run", &"dive"]
const GLIDE := 0.45  # how steeply it comes in to land, metres down per metre forward
const FLOOR := 1.1  # never lower than this over land and lava

var aloft := false
var fly_to := Vector3.ZERO
var fly_pace := 9.0
var land_at := Vector3.INF
var prey: Node3D  # gets the claws when it comes within reach

var _climb := 0.0
var _look_t := 0.0
var _over_t := 0.0  # something in the way: up and around it
var _over_side := 1.0
var _beat_t := 0.0
var _last := Vector3.ZERO
var _last_yaw := 0.0


func launch(at: Vector3 = Vector3.INF) -> void:
	if at != Vector3.INF:
		global_position = at
		_last = at
		reset_physics_interpolation()
	if aloft or is_dead:
		return
	aloft = true
	land_at = Vector3.INF
	fly_to = global_position - global_basis.z * 10.0 + Vector3.UP * 8.0
	_climb = 4.0
	_beat_t = 2.0
	moving = maxf(moving, 3.0)
	_busy = 0.0
	_last = global_position
	_last_yaw = rotation.y


func place(at: Vector3) -> void:
	super(at)
	_settle_down()


func shift(offset: Vector3) -> void:
	super(offset)
	fly_to += offset
	_last += offset
	if land_at != Vector3.INF:
		land_at += offset


func take_over() -> void:
	super()
	if StringName(_anim.assigned_animation) in WINGED:
		launch()


func revive() -> void:
	super()
	_settle_down()


func tick(delta: float) -> void:
	if world.held_by_force == self:
		aloft = false
	if not aloft or is_dead or _air:
		super(delta)
		return
	_anim.advance(delta)
	_shine(delta)
	_ruffle(delta)
	_busy -= delta
	_over_t -= delta
	_beat_t -= delta
	var to: Vector3 = fly_to - global_position
	var speed: float = fly_pace
	var agile := 2.4 if prey != null else 1.0
	if land_at != Vector3.INF:
		var gap: float = _flat(land_at - global_position).length()
		if gap < 0.7 and global_position.y - land_at.y < 0.6:
			_settle_down()
			global_position.y = land_at.y
			goal = global_position
			pace = 0.0
			land_at = Vector3.INF
			return
		to = land_at + Vector3.UP * clampf((gap - 1.0) * GLIDE, 0.0, 14.0) - global_position
		speed = clampf(gap * 0.9, 1.2, fly_pace)
		agile = 1.0 + 4.0 * clampf(1.0 - gap / 12.0, 0.0, 1.0)

	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.2
		if world.blocked(global_position + Vector3.UP * 0.7, -global_basis.z * minf(2.5 + moving * 1.3, maxf(0.5, to.length() - 1.5))) and (land_at == Vector3.INF or _flat(to).length() > 5.0):
			if _over_t <= 0.0:
				_over_side = 1.0 if to.dot(global_basis.x) < 0.0 else -1.0
			_over_t = 0.9
	var way: Vector3 = _flat(to)
	var rise: float = clampf(to.y * 1.1, -10.0, 4.5)
	if prey != null:
		# Down in a straight line onto it, slower while it still has to turn
		rise = clampf(to.y * moving / maxf(2.0, way.length()), -14.0, 6.0)
		speed *= clampf(1.2 - absf(way.signed_angle_to(-global_basis.z, Vector3.UP)) * 0.55, 0.45, 1.0)
	if _over_t > 0.0:
		way = -global_basis.z.rotated(Vector3.UP, _over_side)
		rise = 6.0
	_turn(way, delta, agile)
	moving = move_toward(moving, speed, (6.0 if speed > moving else (12.0 if prey != null else 4.0)) * delta)
	_climb = move_toward(_climb, rise, (22.0 if prey != null else 9.0) * delta)
	var next: Vector3 = global_position + (-global_basis.z * moving + Vector3.UP * _climb) * delta
	if land_at == Vector3.INF:
		# A slope ahead counts as well, so that it is over the edge in time
		var ahead: Vector3 = -global_basis.z * minf(moving, INF if prey == null else way.length())
		var lowest: float = maxf(world.surface(next), maxf(world.surface(next + ahead * 0.4) - 2.0, world.surface(next + ahead * 0.9) - 5.0)) + FLOOR
		if next.y < lowest:
			next.y = move_toward(global_position.y, lowest, 13.0 * delta)
			_climb = maxf(_climb, 0.0)
	global_position = next

	if is_instance_valid(prey) and _busy <= 0.0 and global_position.distance_to(prey.global_position + Vector3.UP * 0.9) < 2.0 * size:
		_play(&"attack")
		_busy = _anim.current_animation_length
		_prey = prey
		prey = null
		say("alarm")
		_land_strike()
	if _busy <= 0.0:
		# A few beats now and then also on a level glide
		if _beat_t < -5.0 and randf() < delta * 0.5:
			_beat_t = randf_range(1.0, 2.4)
		if _climb > 1.0 or moving < speed * 0.75 or _beat_t > 0.0 or land_at != Vector3.INF and moving < 4.0:
			_play(&"run", 1.35 if _climb > 2.5 or moving < 4.0 else 1.0)
		elif _climb < -3.0:
			_play(&"dive")
		else:
			_play(&"soar")
	_lean(Vector3.UP, delta)


# Leans into the turn and points the nose where it goes; also for the copies in the games of friends
func _lean(n: Vector3, delta: float) -> void:
	var flying: bool = StringName(_anim.assigned_animation) in WINGED or aloft
	var went: Vector3 = (global_position - _last) / maxf(delta, 0.001)
	var turned: float = angle_difference(_last_yaw, rotation.y) / maxf(delta, 0.001)
	_last = global_position
	_last_yaw = rotation.y
	if not flying:
		super(n, delta)
		return
	var bank: float = clampf(turned * 0.75, -0.95, 0.95)
	var nose: float = clampf(atan2(went.y, maxf(_flat(went).length(), 2.0)) * 0.8, -1.0, 0.6)
	_model.quaternion = _model.quaternion.slerp(Quaternion(Vector3.BACK, bank) * Quaternion(Vector3.RIGHT, nose), 1.0 - exp(-4.0 * delta))


# A ring where the tips of its wings nearly touch the water
func _ruffle(delta: float) -> void:
	_wake_t -= delta
	if _wake_t > 0.0 or is_dead or not world.near(self) or not StringName(_anim.assigned_animation) in WINGED:
		return
	_wake_t = 0.35
	var p: Vector3 = global_position
	if world.has_water() and world.is_lava(p) and p.y < world.surface(p) + 1.9:
		world.ripple(Vector3(p.x, world.surface(p), p.z), 1.1)


func _settle_down() -> void:
	aloft = false
	prey = null
	moving = 0.0
	_climb = 0.0


func apply_combat_knockback(impulse: Vector3) -> void:
	if aloft and not is_dead:
		world.claim(group)
		_climb += impulse.y * 0.4
		_over_t = 0.0
		return
	super(impulse)


func _on_died() -> void:
	var fell: bool = aloft
	var v: Vector3 = -global_basis.z * moving + Vector3.UP * minf(_climb, 0.0)
	_settle_down()
	super()
	if fell:
		velocity = v
		_air = true
