class_name ForceShrine
extends Node3D

# Ancient Force Meditation Shrine with carved monoliths & rotating kyber holocron.

@export var shrine_name: String = "Ancient Force Shrine"
@export var planet_id: String = "kessara"
@export var cooldown_sec: float = 30.0

var _holocron: MeshInstance3D
var _cooldown_left: float = 0.0


func _ready() -> void:
	add_to_group("force_shrines")
	_build_visual()


func _build_visual() -> void:
	var shrine := PropModels.make("ForceShrine")
	shrine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	shrine.visibility_range_end = 260.0
	add_child(shrine)
	shrine.create_trimesh_collision()
	KessaraScenery.solid(shrine)

	_holocron = PropModels.make("Holocron")
	_holocron.position = Vector3(0.0, 1.85, 0.0)
	_holocron.rotation_degrees = Vector3(35.0, 45.0, 0.0)
	add_child(_holocron)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.2, 0.0)
	light.light_color = Color(0.32, 0.84, 1.0)
	light.light_energy = 2.6
	light.omni_range = 12.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.0
	light.distance_fade_length = 12.0
	light.shadow_enabled = false
	add_child(light)


func can_meditate() -> bool:
	return _cooldown_left <= 0.0


func trigger_meditate() -> bool:
	if _cooldown_left > 0.0:
		return false
	_cooldown_left = cooldown_sec
	return true


func get_cooldown_left() -> float:
	return _cooldown_left


func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if _holocron != null:
		_holocron.rotation.y += delta * 1.2
		_holocron.position.y = 1.85 + sin(Time.get_ticks_msec() * 0.0025) * 0.14
