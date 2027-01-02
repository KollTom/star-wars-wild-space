class_name DeathStarBlast
extends Node3D

# The end of the Death Star: fires break out of the hull, then a flash swallows it and leaves a ring, a fireball and wreckage.

const BREAKS: float = 1.7  # seconds until the flash
const CHUNKS: int = 130

var _r: float = 600.0
var _t: float = 0.0
var _gone: Callable
var _fires: Array[MeshInstance3D] = []
var _flash: MeshInstance3D
var _ring: MeshInstance3D
var _balls: Array[MeshInstance3D] = []
var _bits: MultiMeshInstance3D
var _ways: Array[Vector3] = []
var _spins: Array[Vector3] = []
var _sizes: PackedFloat32Array = []
var _sparks: GPUParticles3D


# hull_gone: called when the flash hides the hull
func start(radius: float, hull_gone: Callable) -> void:
	_r = radius
	_gone = hull_gone
	var rng := RandomNumberGenerator.new()
	rng.seed = 327
	for i in 16:
		var at := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.8), rng.randf_range(-1, 1)).normalized()
		var f := _ball(_r * rng.randf_range(0.10, 0.2), 14)
		f.position = at * _r * 0.97
		f.set_meta("at", BREAKS * sqrt(rng.randf()) * 0.85)
		_fires.append(f)
	AudioDirector.play_sfx("ship_explosion", -4.0, 0.1, 0.8)
	GameEvents.request_shake.emit(0.5)


func _ball(radius: float, rings: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = rings * 2
	s.rings = rings
	mi.mesh = s
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/fireball.gdshader")
	m.set_shader_parameter("seed", randf() * 30.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = radius
	mi.scale = Vector3.ONE * radius
	mi.visible = false
	add_child(mi)
	return mi


func _sheet(shader: Shader) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = shader
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _burst() -> void:
	_gone.call()
	_gone = Callable()
	for f in _fires:
		f.queue_free()
	_fires.clear()
	_flash = _sheet(preload("res://assets/shaders/blast_flash.gdshader"))
	_flash.extra_cull_margin = _r * 20.0
	_ring = _sheet(preload("res://assets/shaders/blast_ring.gdshader"))
	_ring.rotation = Vector3(-PI * 0.5 + 0.26, 0.0, 0.16)
	for i in 3:
		_balls.append(_ball(_r, 40))
		_balls[i].visible = true
	_make_bits()
	_make_sparks()
	AudioDirector.play_sfx("ship_explosion", 5.0, 0.0, 0.4)
	AudioDirector.play_sfx("lava_rumble", 2.0, 0.0, 0.5)
	GameEvents.request_shake.emit(1.0)


func _make_bits() -> void:
	# A torn plate: a box whose corners are pulled out of shape
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Array[Vector3] = []
	for i in 8:
		c.append(Vector3(1.0 if i & 1 else -1.0, 0.28 if i & 2 else -0.28, 0.7 if i & 4 else -0.7) * rng.randf_range(0.55, 1.35))
	for f: Array in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(c[f[k]])
	st.generate_normals()
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://assets/shaders/hot_wreckage.gdshader")
	st.set_material(steel)
	_bits = MultiMeshInstance3D.new()
	_bits.multimesh = MultiMesh.new()
	_bits.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_bits.multimesh.mesh = st.commit()
	_bits.multimesh.instance_count = CHUNKS
	_bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bits.extra_cull_margin = _r * 12.0
	add_child(_bits)
	for i in CHUNKS:
		_ways.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.75, 0.75), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.45, 1.5))
		_spins.append(Vector3(rng.randf(), rng.randf(), rng.randf()) * rng.randf_range(0.3, 1.8))
		_sizes.append(_r * (0.018 + 0.1 * pow(rng.randf(), 4.0)))


func _make_sparks() -> void:
	_sparks = GPUParticles3D.new()
	_sparks.one_shot = true
	_sparks.explosiveness = 0.96
	_sparks.amount = 420
	_sparks.lifetime = 7.0
	_sparks.visibility_aabb = AABB(Vector3.ONE * -_r * 14.0, Vector3.ONE * _r * 28.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = _r * 0.7
	pm.spread = 180.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = _r * 0.25
	pm.initial_velocity_max = _r * 1.5
	pm.damping_min = _r * 0.04
	pm.damping_max = _r * 0.1
	pm.scale_min = 0.35
	pm.scale_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.75))
	fade.set_color(1, Color(0.9, 0.2, 0.02, 0.0))
	fade.add_point(0.4, Color(1.0, 0.55, 0.16))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	_sparks.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * _r * 0.035
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/blast_spark.gdshader")
	q.material = m
	_sparks.draw_pass_1 = q
	add_child(_sparks)
	_sparks.emitting = true


func _process(delta: float) -> void:
	var before: float = _t
	_t += delta
	if _t < BREAKS:
		for f in _fires:
			var age: float = _t - float(f.get_meta("at"))
			f.visible = age > 0.0
			_tune(f, "age", clampf(age * 0.55, 0.0, 0.6))
			if age > 0.0 and age <= _t - before:
				AudioDirector.play_sfx("ship_explosion", -10.0, 0.25, 0.9)
		return
	if before < BREAKS:
		_burst()
	var s: float = _t - BREAKS
	var out: float = 1.0 - exp(-s * 1.1)  # fast at first, then slower and slower
	_flash.scale = Vector3.ONE * _r * (2.5 + 9.0 * out)
	_tune(_flash, "power", maxf(0.0, 2.6 * exp(-s * 1.5)))
	_flash.visible = s < 5.0
	_ring.scale = Vector3.ONE * _r * (1.0 + 8.5 * (1.0 - exp(-s * 0.55)))
	_tune(_ring, "fade", clampf(1.0 - s / 7.0, 0.0, 1.0))
	for i in _balls.size():
		_balls[i].scale = Vector3.ONE * _r * (0.9 + (1.5 - 0.35 * i) * out)
		_balls[i].rotation = Vector3(0.1, 0.25, 0.05) * s * (1.0 - 0.5 * i)
		_tune(_balls[i], "age", clampf(0.06 + 0.94 * (1.0 - exp(-s * (0.24 + 0.06 * i))), 0.0, 1.0))
	for i in CHUNKS:
		var b := Basis.from_euler(_spins[i] * (s + 2.0)).scaled(Vector3.ONE * _sizes[i])
		_bits.multimesh.set_instance_transform(i, Transform3D(b, _ways[i] * _r * (0.55 + 0.5 * s + 0.9 * out)))
	(_bits.multimesh.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("heat", exp(-s * 0.4))
	_bits.multimesh.visible_instance_count = int(CHUNKS * clampf((13.0 - _t) / 3.0, 0.0, 1.0))
	if _t > 13.0:
		queue_free()


func _tune(mi: MeshInstance3D, key: String, value: float) -> void:
	(mi.material_override as ShaderMaterial).set_shader_parameter(key, value)
