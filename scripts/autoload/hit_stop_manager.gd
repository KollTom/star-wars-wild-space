extends Node

# Overlapping-safe hit-stop manager using real-time timers so Engine.time_scale
# always restores cleanly back to 1.0 even when multiple impacts fire back-to-back.

var _hit_stop_id: int = 0
var _active: bool = false


func is_active() -> bool:
	return _active


func hit_stop(duration: float = 0.045, slow_scale: float = 0.06) -> void:
	_hit_stop_id += 1
	var my_id: int = _hit_stop_id
	_active = true
	Engine.time_scale = clampf(slow_scale, 0.02, 1.0)
	var tree: SceneTree = get_tree()
	if tree == null:
		Engine.time_scale = 1.0
		_active = false
		return
	await tree.create_timer(duration, true, false, true).timeout
	if my_id == _hit_stop_id:
		Engine.time_scale = 1.0
		_active = false


func reset_immediately() -> void:
	_hit_stop_id += 1
	Engine.time_scale = 1.0
	_active = false
