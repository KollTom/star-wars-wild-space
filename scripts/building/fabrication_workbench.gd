class_name FabricationWorkbench
extends StaticBody3D

# Mos Vespera physical Fabrication Workbench.
# Walk within 3.2m -> shows quiet "[E] Fabrication workbench" prompt.
# Press E -> opens Blueprint Studio in Fabrication Mode; fabricating plays a holo-scan
# spark assembly burst on the glowing build pad!

signal open_studio_requested()

const INTERACT_RANGE: float = 3.6

@export var managed_by_world: bool = false

var _sparks: GPUParticles3D
var _holo_mesh: MeshInstance3D
var _build_preview: MeshInstance3D
var _player_near: bool = false
var _last_prompt_state: bool = false


func _ready() -> void:
	add_to_group("workbenches")
	collision_layer = (1 << 0) | (1 << 5)  # world + interactable
	collision_mask = 0
	_build_visual()


func _build_visual() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 1.0, 1.3)
	col.shape = bs
	col.position = Vector3(0.0, 0.5, 0.0)
	add_child(col)

	var metal_dark := StandardMaterial3D.new()
	metal_dark.albedo_color = Color(0.24, 0.23, 0.22)
	metal_dark.metallic = 0.72
	metal_dark.roughness = 0.48

	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.68, 0.48, 0.24)
	brass.metallic = 0.80
	brass.roughness = 0.36

	# Main heavy durasteel drafting bench
	_add_box(Vector3(2.3, 0.92, 1.2), Vector3(0.0, 0.46, 0.0), metal_dark)
	_add_box(Vector3(2.4, 0.10, 1.3), Vector3(0.0, 0.96, 0.0), brass)
	# Overhead gantry arch
	_add_box(Vector3(0.14, 1.25, 0.14), Vector3(-1.02, 1.56, -0.45), metal_dark)
	_add_box(Vector3(0.14, 1.25, 0.14), Vector3(1.02, 1.56, -0.45), metal_dark)
	_add_box(Vector3(2.18, 0.16, 0.22), Vector3(0.0, 2.18, -0.45), brass)

	# Glowing amber CRT / holo build emitter ring
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.46
	cyl.bottom_radius = 0.50
	cyl.height = 0.06
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.20, 0.78, 1.0)
	pm.emission_enabled = true
	pm.emission = Color(0.18, 0.76, 1.0)
	pm.emission_energy_multiplier = 2.4
	cyl.material = pm
	pad.mesh = cyl
	pad.position = Vector3(0.0, 1.03, 0.04)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pad)

	# Holographic scan cone above build pad
	var holo_shader := load("res://assets/shaders/hologram_crt.gdshader") as Shader
	_holo_mesh = MeshInstance3D.new()
	var hcyl := CylinderMesh.new()
	hcyl.top_radius = 0.44
	hcyl.bottom_radius = 0.14
	hcyl.height = 0.65
	var hm := ShaderMaterial.new()
	hm.shader = holo_shader
	hm.set_shader_parameter("holo_color", Vector3(0.95, 0.68, 0.24))
	hcyl.material = hm
	_holo_mesh.mesh = hcyl
	_holo_mesh.position = Vector3(0.0, 1.38, 0.04)
	_holo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_holo_mesh)

	_build_preview = MeshInstance3D.new()
	_build_preview.position = Vector3(0.0, 1.42, 0.04)
	_build_preview.visible = false
	_build_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_build_preview)

	# Subtle local tungsten worklight
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 1.85, 0.25)
	light.light_color = Color(1.0, 0.78, 0.42)
	light.light_energy = 1.6
	light.omni_range = 5.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.0
	light.distance_fade_length = 12.0
	light.shadow_enabled = false
	add_child(light)

	# Assembly spark burst GPUParticles3D
	_sparks = GPUParticles3D.new()
	_sparks.position = Vector3(0.0, 1.25, 0.04)
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 0.92
	_sparks.amount = 28
	_sparks.lifetime = 0.45
	var ppm := ParticleProcessMaterial.new()
	ppm.direction = Vector3(0, 1, 0)
	ppm.spread = 70.0
	ppm.initial_velocity_min = 2.5
	ppm.initial_velocity_max = 6.5
	ppm.gravity = Vector3(0, -10.0, 0)
	ppm.color = Color(1.0, 0.80, 0.34)
	_sparks.process_material = ppm
	var qm := BoxMesh.new()
	qm.size = Vector3(0.03, 0.03, 0.08)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.88, 0.44)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.74, 0.24)
	sm.emission_energy_multiplier = 3.5
	qm.material = sm
	_sparks.draw_pass_1 = qm
	add_child(_sparks)


func _add_box(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func play_fabricate_fx(bp_dict: Dictionary) -> void:
	if _sparks != null:
		_sparks.restart()
	var bp := VoxelBlueprintData.from_dict(bp_dict)
	var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
	if _build_preview != null:
		_build_preview.mesh = mres["mesh"]
		_build_preview.scale = Vector3(0.2, 0.2, 0.2)
		_build_preview.visible = true
		var tw := create_tween()
		tw.tween_property(_build_preview, "scale", Vector3.ONE * minf(1.0, 0.65 / maxf(0.15, (mres["bounds"] as AABB).size.length())), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.6)
		tw.tween_callback(func() -> void:
			if is_instance_valid(_build_preview):
				_build_preview.visible = false)
	AudioDirector.play_sfx_3d("saber_ignite", global_position + Vector3(0, 1.3, 0), -2.0, 0.08)


func _process(delta: float) -> void:
	if _holo_mesh != null:
		_holo_mesh.rotation.y += delta * 0.6
	if _build_preview != null and _build_preview.visible:
		_build_preview.rotation.y += delta * 1.4

	if managed_by_world:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_player_near = (player != null and player.global_position.distance_to(global_position) <= INTERACT_RANGE)
	if _player_near != _last_prompt_state:
		_last_prompt_state = _player_near
		GameEvents.interact_prompt_changed.emit(_player_near, "Fabrication workbench")


func _unhandled_input(event: InputEvent) -> void:
	if managed_by_world:
		return
	if _player_near and event.is_action_pressed("interact"):
		open_studio_requested.emit()
		get_viewport().set_input_as_handled()
