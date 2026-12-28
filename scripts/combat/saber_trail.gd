class_name SaberTrail3D
extends MeshInstance3D

# Dynamic energy ribbon trail rendered in world space from lightsaber base -> tip samples.

@export var max_points: int = 16
@export var point_lifetime: float = 0.14
@export var trail_color: Color = Color(0.20, 0.72, 1.0)

var emitting: bool = false
var _samples: Array[Dictionary] = []
var _imm: ImmediateMesh
var _mat: ShaderMaterial


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_imm = ImmediateMesh.new()
	mesh = _imm
	var shader := load("res://assets/shaders/saber_trail.gdshader") as Shader
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_mat.set_shader_parameter("trail_color", Vector3(trail_color.r, trail_color.g, trail_color.b))
	material_override = _mat


func set_color(c: Color) -> void:
	trail_color = c
	if _mat != null:
		_mat.set_shader_parameter("trail_color", Vector3(c.r, c.g, c.b))


func sample_blade(base_world: Vector3, tip_world: Vector3) -> void:
	if not emitting:
		return
	if not _samples.is_empty():
		var last_tip: Vector3 = _samples[0]["tip"]
		if last_tip.distance_squared_to(tip_world) < 0.0004:
			return
	_samples.push_front({"base": base_world, "tip": tip_world, "age": 0.0})
	while _samples.size() > max_points:
		_samples.pop_back()


func clear_trail() -> void:
	_samples.clear()
	if _imm != null:
		_imm.clear_surfaces()


func _process(delta: float) -> void:
	if _imm == null:
		return
	for i in range(_samples.size() - 1, -1, -1):
		var s: Dictionary = _samples[i]
		s["age"] = float(s["age"]) + delta
		if float(s["age"]) >= point_lifetime:
			_samples.remove_at(i)
		else:
			_samples[i] = s

	_imm.clear_surfaces()
	if _samples.size() < 2:
		return

	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	var count: int = _samples.size()
	for i in count:
		var s: Dictionary = _samples[i]
		var u: float = 1.0 - (float(i) / float(count - 1))
		var age_u: float = 1.0 - clampf(float(s["age"]) / point_lifetime, 0.0, 1.0)
		var lead: float = u * age_u
		_imm.surface_set_uv(Vector2(lead, 0.0))
		_imm.surface_add_vertex(s["base"])
		_imm.surface_set_uv(Vector2(lead, 1.0))
		_imm.surface_add_vertex(s["tip"])
	_imm.surface_end()
