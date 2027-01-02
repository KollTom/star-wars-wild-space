class_name EnemyBrain
extends RefCounted

# Senses, tactics and steering for a RAIDER_ENEMY. FrontierNPC owns the body, animation and gun; every physics
# tick it calls update() and gets back the velocity to walk with.
# There is no navmesh (the terrain wraps around), so steering feels ahead with short rays and picks a clear heading.

enum Mode { PATROL, ENGAGE, SEARCH, TAKE_COVER, RETURN_HOME }

const WALK_SPEED: float = 1.1
const RUN_SPEED: float = 2.4
const STRAFE_SPEED: float = 1.0
const ACCEL: float = 8.0  # nobody starts, stops or turns around on the spot
const THINK_INTERVAL: float = 0.15
const ALERT_RADIUS: float = 28.0
const MEMORY_SEC: float = 12.0
const LEASH: float = 75.0
const HUNTER_GIVE_UP_DIST: float = 130.0
const HEADINGS: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]

var mode: Mode = Mode.PATROL
var sees_target: bool = false
var lost_for: float = 0.0  # hunters: seconds the hero has been out of reach

var _npc: FrontierNPC
var _last_seen: Vector3 = Vector3.ZERO
var _memory: float = 0.0
var _think_t: float = randf_range(0.0, THINK_INTERVAL)
var _velocity: Vector3 = Vector3.ZERO
var _wanted: Vector3 = Vector3.ZERO
var _haste: float = 1.0
var _range: float = randf_range(9.0, 15.0)
var _flank: float = randf_range(-1.1, 1.1)
var _strafe_dir: float = 1.0 if randf() < 0.5 else -1.0
var _strafe_t: float = 0.0
var _detour_side: float = 1.0 if randf() < 0.5 else -1.0
var _detour_t: float = 0.0
var _wander: Vector3 = Vector3.ZERO  # offset from home
var _wander_wait: float = randf_range(1.0, 5.0)
var _cover_pos: Vector3 = Vector3.ZERO
var _cover_t: float = 0.0
var _cover_cd: float = randf_range(4.0, 8.0)
var _fled: bool = false
var _stuck_t: float = 0.0
var _stuck_pos: Vector3 = Vector3.ZERO


func _init(npc: FrontierNPC) -> void:
	_npc = npc


func keep_range(meters: float) -> void:
	_range = meters * randf_range(0.85, 1.15)


# Saber fighters run right up to the hero and never hide
func go_for_melee() -> void:
	_haste = 1.4
	_range = -1.8
	_flank = 0.0
	_cover_cd = INF


func is_alerted() -> bool:
	return mode in [Mode.ENGAGE, Mode.SEARCH, Mode.TAKE_COVER]


# Too busy to shoot right now (BountyBrain)
func holds_fire() -> bool:
	return false


# Someone shot at us or an ally shouted: go and look
func alert(target_pos: Vector3) -> void:
	_last_seen = target_pos
	_memory = MEMORY_SEC
	if not is_alerted():
		mode = Mode.SEARCH


func on_hit(target_pos: Vector3) -> void:
	var was_calm: bool = not is_alerted()
	alert(target_pos)
	if was_calm:
		_call_allies()
	if not _fled and _npc.health.hp < _npc.health.max_hp * 0.35:
		_fled = true
		_cover_cd = 0.0


func update(delta: float, target: Node3D) -> Vector3:
	_think_t -= delta
	_strafe_t -= delta
	_detour_t -= delta
	_cover_t -= delta
	_cover_cd -= delta
	_wander_wait -= delta
	if _think_t <= 0.0:
		var elapsed: float = THINK_INTERVAL - _think_t
		_think_t = THINK_INTERVAL
		_sense(elapsed, target)
		_wanted = _steer(_choose_velocity(target), elapsed)
	_velocity = _velocity.move_toward(_wanted, ACCEL * delta)
	return _velocity


func _sense(elapsed: float, target: Node3D) -> void:
	sees_target = false
	var present: bool = target != null and target.visible and target.get("is_downed") != true
	if present:
		var diff: Vector3 = target.global_position - _npc.global_position
		var flat: float = Vector2(diff.x, diff.z).length()
		if _npc.hunter:
			lost_for = lost_for + elapsed if flat > HUNTER_GIVE_UP_DIST or absf(diff.y) > 60.0 else 0.0
			alert(target.global_position)
		var sight: float = _npc.aggro_range * (1.6 if is_alerted() or _npc.hunter else 1.0) * (IgnisWeather.sight if _npc.planet_id == "ignis" else VireliaWeather.sight if _npc.planet_id == "virelia" else 1.0)
		# A calm guard does not notice someone sneaking up from behind
		var facing: bool = is_alerted() or flat < 7.0 or (-_npc.global_basis.z).dot(diff.normalized()) > -0.25
		sees_target = flat <= sight and facing and _npc._has_line_of_sight(target)
	elif _npc.hunter:
		lost_for += elapsed
	if sees_target:
		_last_seen = target.global_position
		_memory = MEMORY_SEC
		if not is_alerted():
			_call_allies()
			mode = Mode.ENGAGE
		elif mode == Mode.SEARCH:
			mode = Mode.ENGAGE
	else:
		_memory -= elapsed

	var from_home: float = _flat(_npc.home_position() - _npc.global_position).length()
	match mode:
		Mode.ENGAGE:
			if not sees_target:
				mode = Mode.SEARCH
		Mode.TAKE_COVER:
			if _cover_t <= 0.0:
				mode = Mode.ENGAGE if sees_target else Mode.SEARCH
		Mode.SEARCH:
			if _memory <= 0.0 or not present:
				mode = Mode.RETURN_HOME
		Mode.RETURN_HOME:
			if from_home < 3.0:
				mode = Mode.PATROL
				_fled = false
	if not _npc.hunter and is_alerted() and from_home > LEASH:
		mode = Mode.RETURN_HOME
		_memory = 0.0


func _choose_velocity(target: Node3D) -> Vector3:
	var pos: Vector3 = _npc.global_position
	match mode:
		Mode.PATROL:
			var to_w: Vector3 = _flat(_npc.home_position() + _wander - pos)
			if to_w.length() < 0.8 or _wander_wait < -10.0:
				_wander_wait = randf_range(2.5, 7.0)
				_wander = Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(-7.0, 7.0))
				return Vector3.ZERO
			return to_w.normalized() * WALK_SPEED if _wander_wait <= 0.0 else Vector3.ZERO
		Mode.RETURN_HOME:
			return _flat(_npc.home_position() - pos).normalized() * RUN_SPEED * 0.75
		Mode.SEARCH:
			var to_l: Vector3 = _flat(_last_seen - pos)
			return to_l.normalized() * RUN_SPEED if to_l.length() > 2.5 else Vector3.ZERO
		Mode.TAKE_COVER:
			var to_c: Vector3 = _flat(_cover_pos - pos)
			return to_c.normalized() * RUN_SPEED if to_c.length() > 0.6 else Vector3.ZERO

	if _cover_cd <= 0.0:
		_cover_cd = randf_range(7.0, 12.0)
		if _find_cover(target):
			mode = Mode.TAKE_COVER
			_cover_t = randf_range(2.5, 4.0)
			return _flat(_cover_pos - pos).normalized() * RUN_SPEED
	var from_target: Vector3 = _flat(pos - target.global_position)
	var dist: float = from_target.length()
	var out: Vector3 = from_target.normalized() if dist > 0.1 else Vector3.RIGHT
	if dist > _range + 4.0:
		# Close in on a personal slot around the hero, so a squad spreads out and flanks
		var slot: Vector3 = target.global_position + out.rotated(Vector3.UP, _flank) * _range
		return _flat(slot - pos).normalized() * RUN_SPEED * _haste
	if dist < _range - 4.0:
		return (out + out.rotated(Vector3.UP, PI * 0.5) * _strafe_dir * 0.5).normalized() * RUN_SPEED * 0.8
	if _strafe_t <= -1.6:
		_strafe_t = randf_range(0.8, 1.8)
		_strafe_dir = -_strafe_dir if randf() < 0.65 else _strafe_dir
	# Short stops between strafes to aim
	return out.rotated(Vector3.UP, PI * 0.5) * _strafe_dir * STRAFE_SPEED if _strafe_t > 0.0 else Vector3.ZERO


# Nearest spot around us that a wall or rock hides from the hero
func _find_cover(target: Node3D) -> bool:
	var eye: Vector3 = target.global_position + Vector3(0.0, 1.5, 0.0)
	for radius in [5.0, 9.0]:
		var start: float = randf() * TAU
		for i in 8:
			var p: Vector3 = _npc.global_position + Vector3.FORWARD.rotated(Vector3.UP, start + TAU * float(i) / 8.0) * float(radius)
			if _flat(p - target.global_position).length() < 6.0:
				continue
			if not _ray(eye, p + Vector3(0.0, 0.9, 0.0)).is_empty() and _heading_clear(_flat(p - _npc.global_position).normalized()):
				_cover_pos = p
				return true
	return false


func _call_allies() -> void:
	for n in _npc.get_tree().get_nodes_in_group("combat_enemies"):
		var ally := n as FrontierNPC
		if ally != null and ally != _npc and ally.brain != null and ally.is_imperial == _npc.is_imperial \
				and ally.global_position.distance_to(_npc.global_position) < ALERT_RADIUS and not ally.brain.is_alerted():
			ally.brain.alert(_last_seen)


# Turns the wanted velocity into one that avoids live grenades, comrades, walls and cliffs
func _steer(wanted: Vector3, elapsed: float) -> Vector3:
	var pos: Vector3 = _npc.global_position
	for g in _npc.get_tree().get_nodes_in_group("live_grenades"):
		var away: Vector3 = _flat(pos - (g as Node3D).global_position)
		# They need a moment to notice it, so a well-placed throw still hits
		if away.length() < 7.0 and float(g.get("_age")) > 0.8:
			wanted = away.normalized() * RUN_SPEED
	if wanted.length_squared() < 0.01:
		_stuck_t = 0.0
		return Vector3.ZERO
	var speed: float = wanted.length()
	for n in _npc.get_tree().get_nodes_in_group("combat_enemies"):
		var apart: Vector3 = _flat(pos - (n as Node3D).global_position)
		if n != _npc and apart.length() < 2.2 and apart.length() > 0.01:
			wanted += apart.normalized() * (2.2 - apart.length()) * 1.5
	var dir: Vector3 = _flat(wanted).normalized()

	# Wanted to move but did not: hop over low ledges, then try the other way around
	_stuck_t += elapsed
	if _stuck_t > 0.9:
		if _flat(pos - _stuck_pos).length() < 0.7:
			_detour_side = -_detour_side
			_detour_t = 1.6
			_strafe_dir = -_strafe_dir
			if _npc.is_on_floor():
				_npc.velocity.y = 6.5
		_stuck_t = 0.0
		_stuck_pos = pos

	for h in HEADINGS:
		var heading: Vector3 = dir.rotated(Vector3.UP, h * _detour_side)
		if _heading_clear(heading):
			# Keep going around the same side of an obstacle instead of dithering in front of it
			if absf(h) > 0.1 and _detour_t <= 0.0:
				_detour_side = _detour_side * signf(h)
				_detour_t = 1.6
			return heading * speed
	return Vector3.ZERO


func _heading_clear(dir: Vector3) -> bool:
	var pos: Vector3 = _npc.global_position
	var hit: Dictionary = _ray(pos + Vector3(0.0, 0.7, 0.0), pos + Vector3(0.0, 0.7, 0.0) + dir * 2.4)
	if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.65:
		return false
	if not _npc.is_on_floor():
		return true
	var ahead: Vector3 = pos + dir * 1.6
	return not _ray(ahead + Vector3(0.0, 1.8, 0.0), ahead - Vector3(0.0, 3.2, 0.0)).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _npc.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
