class_name ImperialTroopSkiff
extends Node3D

# Flies a squad in from far away, lands short of the hero, lets the troopers jump off one by one, then leaves.

const MODEL := preload("res://assets/models/vehicles/repulsor_skiff.glb")
const APPROACH_DIST: float = 150.0
const CRUISE_ALT: float = 11.0
const DECK_Y: float = 0.93
const HOVER_ALT: float = 0.75
const SPEED: float = 26.0
const UNLOAD_INTERVAL: float = 0.45

enum Phase { APPROACH, UNLOAD, LEAVE }

var phase: Phase = Phase.APPROACH
var squad: Array[FrontierNPC] = []
var _landing: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.FORWARD
var _ground_height: Callable
var _timer: float = 0.0
var _speed: float = SPEED
var _hull_shape: CollisionShape3D
var net: Dictionary = {}  # co-op, see FightSync


# Call after adding to the tree. dir is the flight direction, ground_height(x, z) the terrain below.
func setup(troopers: Array[FrontierNPC], landing: Vector3, dir: Vector3, ground_height: Callable) -> void:
	squad = troopers
	_landing = landing
	_dir = dir
	_ground_height = ground_height
	add_child(MODEL.instantiate())
	add_to_group(SaberCuts.GROUP)
	var hull := StaticBody3D.new()
	_hull_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.7, 0.7, 5.0)
	_hull_shape.shape = box
	_hull_shape.disabled = true
	hull.add_child(_hull_shape)
	add_child(hull)
	for i in squad.size():
		var t: FrontierNPC = squad[i]
		t.position = Vector3(-0.7 if i % 2 == 0 else 0.7, DECK_Y, -1.2 + float(i / 2) * 1.1)
		add_child(t)
		# Only the animation runs while riding; bolts pass through
		t.set_physics_process(false)
		t.collision_layer = 0
	global_position = _landing - _dir * APPROACH_DIST
	rotation.y = atan2(-_dir.x, -_dir.z)
	_follow_ground(CRUISE_ALT, 1.0)
	CurvedWorldHelper.apply_recursive(self)


func _process(delta: float) -> void:
	if FightSync.is_mirror(self):
		return
	match phase:
		Phase.APPROACH:
			var left: float = Vector2(_landing.x - global_position.x, _landing.z - global_position.z).length()
			_speed = clampf(left * 0.9, 2.5, SPEED)
			global_position += _dir * minf(_speed * delta, left)
			_follow_ground(lerpf(HOVER_ALT, CRUISE_ALT, smoothstep(4.0, 50.0, left)), 1.0 - exp(-4.0 * delta))
			if left < 0.4:
				phase = Phase.UNLOAD
				_timer = 0.5
				_hull_shape.disabled = false
		Phase.UNLOAD:
			_follow_ground(HOVER_ALT, 1.0 - exp(-4.0 * delta))
			_timer -= delta
			if _timer <= 0.0:
				if squad.is_empty():
					phase = Phase.LEAVE
					_speed = 2.0
					_hull_shape.disabled = true
				else:
					_drop_one()
					_timer = UNLOAD_INTERVAL if not squad.is_empty() else 2.5
		Phase.LEAVE:
			_speed = minf(_speed + 9.0 * delta, SPEED * 1.4)
			global_position += _dir * _speed * delta
			_follow_ground(CRUISE_ALT * 1.6, 1.0 - exp(-0.8 * delta))
			if global_position.distance_to(_landing) > APPROACH_DIST:
				queue_free()


func _drop_one() -> void:
	var t: Variant = squad.pop_front()
	if is_instance_valid(t) and not (t as FrontierNPC).health_is_gone():
		_put_down(t as FrontierNPC)


func _put_down(t: FrontierNPC) -> void:
	var side: float = -1.0 if squad.size() % 2 == 0 else 1.0
	var spot: Vector3 = to_global(Vector3(side * 2.4, 0.0, t.position.z))
	spot.y = maxf(global_position.y, float(_ground_height.call(spot.x, spot.z)) + 0.3)
	t.reparent(get_parent())
	t.global_position = spot
	t.rotation = Vector3(0.0, rotation.y, 0.0)
	t.collision_layer = 1 << 3
	t.set_physics_process(true)
	t.anim_player.play(&"idle")
	t.velocity = global_basis.x * side * 2.0 + Vector3.UP * 2.5


func _follow_ground(alt: float, weight: float) -> void:
	var y: float = float(_ground_height.call(global_position.x, global_position.z)) + alt
	global_position.y = lerpf(global_position.y, maxf(y, _landing.y + alt), weight)
