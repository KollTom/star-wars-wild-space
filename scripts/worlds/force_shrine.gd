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
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.42, 0.40, 0.36)
	stone_mat.roughness = 0.92
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(0.32, 0.84, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.28, 0.78, 1.0)
	glow_mat.emission_energy_multiplier = 3.2

	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 2.0
	pm.bottom_radius = 2.5
	pm.height = 0.42
	pm.radial_segments = 8
	pm.material = stone_mat
	plinth.mesh = pm
	plinth.position = Vector3(0.0, 0.21, 0.0)
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plinth)

	for i in 3:
		var ang: float = TAU * float(i) / 3.0
		var pillar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.65, 3.8, 0.42)
		bm.material = stone_mat
		pillar.mesh = bm
		pillar.position = Vector3(cos(ang) * 1.9, 1.9, sin(ang) * 1.9)
		pillar.rotation_degrees = Vector3(0.0, -rad_to_deg(ang), 6.0)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pillar)

	_holocron = MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.48, 0.48, 0.48)
	hm.material = glow_mat
	_holocron.mesh = hm
	_holocron.position = Vector3(0.0, 1.85, 0.0)
	_holocron.rotation_degrees = Vector3(35.0, 45.0, 0.0)
	_holocron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
