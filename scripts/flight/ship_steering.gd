class_name ShipSteering
extends RefCounted

# The whole steering of a SixDofShip. The mouse turns the view, the ship turns until its nose points where the pilot looks,
# leans into the turn by itself and flies straight on as soon as the mouse rests. To change how it feels, change the numbers here.

const MOUSE: float = 0.0034  # radians a pixel, times the sensitivity from the settings
const YAW_RATE: float = 0.8  # fastest turn sideways, times the ship's turn_rate
const PITCH_RATE: float = 0.7
const SNAP: float = 1.3  # how hard the nose goes for the view, times turn_rate
const PITCH_MAX: float = 1.48  # never quite straight up, so up stays up
const LEAD_COCKPIT: float = 1.3  # how far the view can run ahead of the nose, the pilot can't look through the back wall
const LEAD_CHASE: float = 2.6
const LEAN: float = 0.95  # radians in the sharpest turn of a fighter, heavy ships lean less
const LEAN_MAX_OFF: float = 0.35  # "lean into turns" switched off
const GUN_ARC: float = 0.26  # the guns reach this far from the nose to hit what the pilot looks at
const GUN_RANGE: float = 400.0
const HEAD_LEAN: float = 0.35  # how much the pilot's head leans with the cockpit
const BARREL_SEC: float = 0.75

var ship: SixDofShip
var yaw: float = 0.0  # where the pilot looks, world directions
var pitch: float = 0.0
var _left: Basis  # how the last step left the ship; if something else turned it, the view comes along


func _init(s: SixDofShip) -> void:
	ship = s


func view() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


# Look straight ahead again
func look_ahead() -> void:
	var f: Vector3 = -ship.global_basis.z
	yaw = ship.global_rotation.y if absf(f.y) > 0.99 else atan2(-f.x, -f.z)
	pitch = clampf(asin(clampf(f.y, -1.0, 1.0)), -PITCH_MAX, PITCH_MAX)
	ship._mouse_dx = 0.0
	ship._mouse_dy = 0.0
	_left = ship.global_basis


# While the ship stands or lands by itself
func follow(delta: float) -> void:
	var old := Vector2(pitch, yaw)
	look_ahead()
	var k: float = 1.0 - exp(-7.0 * delta)
	pitch = lerpf(old.x, pitch, k)
	yaw = lerp_angle(old.y, yaw, k)


func look(delta: float) -> void:
	if _left.get_rotation_quaternion().angle_to(ship.global_basis.get_rotation_quaternion()) > 0.3:
		look_ahead()
	var sens: float = MOUSE * (GameSettings.flight_sensitivity if GameSettings != null else 0.65)
	var inv_y: float = -1.0 if (GameSettings != null and GameSettings.flight_invert_y) else 1.0
	yaw -= ship._mouse_dx * sens
	pitch -= ship._mouse_dy * sens * inv_y
	ship._mouse_dx = 0.0
	ship._mouse_dy = 0.0
	pitch = clampf(pitch, -PITCH_MAX, PITCH_MAX)
	var f: Vector3 = -ship.global_basis.z
	var nose_yaw: float = atan2(-f.x, -f.z)
	if absf(f.y) < 0.9:
		var lead: float = LEAD_COCKPIT if ship.is_cockpit_cam else LEAD_CHASE
		yaw = nose_yaw + clampf(angle_difference(nose_yaw, yaw), -lead, lead)


func turn_rate() -> float:
	return float(ship.ship_spec.get("turn_rate", 2.1)) * ship.damage.steer()


# power 1 = all the ship can do, a falling one has less. pull and sway come from damage.
func turn(delta: float, power: float = 1.0, pull: float = 0.0, sway: float = 0.0) -> void:
	var rate: float = turn_rate() * power
	var nose: Vector3 = -ship.global_basis.z
	# The ship without its lean. Up comes from the view, which also works when the nose points straight up or down.
	var right: Vector3 = nose.cross(view().y)
	if right.length_squared() < 0.001:
		right = ship.global_basis.x
	right = right.normalized()
	var up: Vector3 = right.cross(nose)
	var aim: Vector3 = -view().z
	var ahead: float = aim.dot(nose)
	var off_yaw: float = atan2(-aim.dot(right), ahead)
	var off_pitch: float = atan2(aim.dot(up), Vector2(aim.dot(right), ahead).length())
	var k: float = clampf(SNAP * rate, 0.5, 3.0)
	# Four times as quick as the aim itself: no swinging past it
	var blend: float = 1.0 - exp(-4.0 * k * delta)
	ship._yaw_vel = lerpf(ship._yaw_vel, clampf(off_yaw * k, -YAW_RATE * rate, YAW_RATE * rate) + pull, blend)
	ship._pitch_vel = lerpf(ship._pitch_vel, clampf(off_pitch * k, -PITCH_RATE * rate, PITCH_RATE * rate), blend)

	var bank: float = atan2(-ship.global_basis.x.dot(up), ship.global_basis.y.dot(up))  # right wing down is positive
	if ship._barrel_timer > 0.0:
		ship._barrel_timer = maxf(0.0, ship._barrel_timer - delta)
		ship._roll_vel = ship._barrel_dir * TAU / BARREL_SEC if ship._barrel_timer > 0.0 else 0.0
	else:
		var lean: float = LEAN if GameSettings == null or GameSettings.flight_auto_bank else LEAN_MAX_OFF
		lean *= clampf(float(ship.ship_spec.get("turn_rate", 2.1)) / 2.3, 0.2, 1.0) * clampf(-ship._yaw_vel / maxf(0.01, YAW_RATE * turn_rate()), -1.0, 1.0)
		var roll_k: float = clampf(2.4 * rate, 1.2, 5.0)
		ship._roll_vel = lerpf(ship._roll_vel, clampf(wrapf(bank - lean - sway, -PI, PI) * roll_k, -1.6 * rate, 1.6 * rate), 1.0 - exp(-3.0 * roll_k * delta))

	var b: Basis = Basis(up, ship._yaw_vel * delta) * Basis(right, ship._pitch_vel * delta) * ship.global_basis
	var rolled: Basis = (b * Basis(Vector3.BACK, ship._roll_vel * delta)).orthonormalized()
	# Around the middle of the hull, not around the point between its feet
	ship.global_position += b * ship._roll_center - rolled * ship._roll_center
	ship.global_basis = rolled
	_left = ship.global_basis


func gun_dir() -> Vector3:
	var nose: Vector3 = -ship.global_basis.z
	var cam: Camera3D = ship.get_active_camera()
	if cam == null or not cam.is_inside_tree() or not cam.current:
		return nose
	var want: Vector3 = (cam.global_position - cam.global_basis.z * GUN_RANGE - ship.global_position).normalized()
	var off: float = nose.angle_to(want)
	return want if off <= GUN_ARC else nose.slerp(want, GUN_ARC / off).normalized()


# The blue crosshair on the screen, measured from its middle
func gun_mark() -> Vector2:
	var cam: Camera3D = ship.get_active_camera()
	if cam == null or not cam.is_inside_tree() or not cam.current:
		return Vector2.ZERO
	var at: Vector3 = ship.global_position + gun_dir() * GUN_RANGE
	var half: Vector2 = cam.get_viewport().get_visible_rect().size * 0.5
	var loc: Vector3 = cam.global_transform.affine_inverse() * at
	var mark: Vector2 = cam.unproject_position(at) - half if loc.z < -1.0 else Vector2(loc.x, -loc.y).normalized() * half.length()
	return mark.clamp(-half * 0.8, half * 0.8)


# stuck: the pilot hangs in a spinning cockpit and can't look around
func place_cameras(chase_offset: Vector3, stuck: bool) -> void:
	var v: Basis = view()
	ship._chase_cam.global_transform = Transform3D(v, ship.global_transform * ship._roll_center + v * (chase_offset - ship._roll_center))
	if stuck:
		ship._cockpit_cam.basis = Basis.IDENTITY
	else:
		ship._cockpit_cam.global_basis = v * Basis(Vector3.BACK, (v.inverse() * ship.global_basis.x).y * HEAD_LEAN)
