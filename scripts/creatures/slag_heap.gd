class_name SlagHeap
extends Node3D

# The home of the Slagbacks: a small vent that steams, with a heap of scrap around it.

static var _puff: ParticleProcessMaterial
static var _quad: QuadMesh


func _init() -> void:
	name = "SlagHeap"
	add_child((load(CreatureCatalog.MODELS + "slag_heap.glb") as PackedScene).instantiate())
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 160.0
	if _puff == null:
		_puff = ParticleProcessMaterial.new()
		_puff.direction = Vector3.UP
		_puff.spread = 9.0
		_puff.initial_velocity_min = 0.8
		_puff.initial_velocity_max = 1.5
		_puff.gravity = Vector3(0.25, 0.25, 0.0)
		_puff.scale_min = 0.9
		_puff.scale_max = 1.8
		var grow := CurveTexture.new()
		grow.curve = Curve.new()
		grow.curve.max_value = 3.0
		grow.curve.add_point(Vector2(0.0, 0.35))
		grow.curve.add_point(Vector2(1.0, 3.0))
		_puff.scale_curve = grow
		var fade := GradientTexture1D.new()
		fade.gradient = Gradient.new()
		fade.gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
		fade.gradient.colors = PackedColorArray([Color(1.0, 0.72, 0.5, 0.0), Color(0.92, 0.82, 0.76, 0.17), Color(0.75, 0.68, 0.66, 0.0)])
		_puff.color_ramp = fade
		var soft := GradientTexture2D.new()
		soft.width = 64
		soft.height = 64
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(0.5, 0.0)
		soft.gradient = Gradient.new()
		soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_texture = soft
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.7, 0.7)
		_quad.material = m
	var steam := GPUParticles3D.new()
	steam.amount = 34
	steam.lifetime = 3.6
	steam.preprocess = 3.0
	steam.process_material = _puff
	steam.draw_pass_1 = _quad
	steam.position.y = 0.72
	steam.visibility_aabb = AABB(Vector3(-2, 0, -2), Vector3(5, 7, 4))
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(steam)
