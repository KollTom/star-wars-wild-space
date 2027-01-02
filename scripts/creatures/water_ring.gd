class_name WaterRing
extends MeshInstance3D

# Rings on the water around a swimming animal; gone after a moment

static var _sheet: PlaneMesh

var _life := 1.5
var _age := 0.0


func _init(wide: float) -> void:
	if _sheet == null:
		_sheet = PlaneMesh.new()
		_sheet.size = Vector2(2.0, 2.0)
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/water_ring.gdshader")
		_sheet.material = m
	mesh = _sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scale = Vector3(wide, 1.0, wide) * 1.6
	_life = 1.1 + wide * 0.5


func _process(delta: float) -> void:
	_age += delta / _life
	if _age >= 1.0:
		queue_free()
	set_instance_shader_parameter("age", minf(_age, 1.0))
