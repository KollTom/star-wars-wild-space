class_name Superlaser
extends Node3D

# One shot of the Death Star: eight beams run together in front of the dish, then one leaves for where it aims.

const GATHER: float = 1.4

var _t: float = 0.0
var _secs: float = 5.0
var _small: Array[MeshInstance3D] = []
var _main: MeshInstance3D
var _glow: MeshInstance3D


## Goes in front of the dish. Returns the point where the beams meet, in the world.
func place(_hull: Node3D) -> Vector3:
	position = Vector3(0.0, 319.0, -734.0)
	return global_position


func fire(from: Vector3, to: Vector3, secs: float) -> void:
	_secs = secs
	look_at(to, Vector3.UP)
	for i in 8:
		var a: float = TAU * (i + 0.5) / 8.0  # the eight emitters on the rim of the model's dish
		var rim: Vector3 = to_local(get_parent().to_global(Vector3(182.0 * sin(a), 227.3 + 166.9 * cos(a), -522.9 + 72.6 * cos(a))))
		_small.append(_beam(rim, Vector3.ZERO, 3.5))
	_main = _beam(Vector3.ZERO, Vector3(0.0, 0.0, -from.distance_to(to) * 5.0), 17.0)
	_main.visible = false
	_glow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	_glow.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/blast_flash.gdshader")
	m.set_shader_parameter("tint", Color(0.35, 1.0, 0.3))
	_glow.material_override = m
	_glow.extra_cull_margin = 2000.0
	add_child(_glow)


func _beam(a: Vector3, b: Vector3, thick: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = thick
	c.bottom_radius = thick
	c.height = a.distance_to(b)
	c.radial_segments = 20
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	mi.mesh = c
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/superlaser.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var along: Vector3 = (b - a).normalized()
	var side: Vector3 = along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.UP).normalized()
	mi.transform = Transform3D(Basis(side, along, side.cross(along)), (a + b) * 0.5)
	return mi


func _process(delta: float) -> void:
	_t += delta
	if _t > _secs:
		queue_free()
		return
	var on: float = clampf(_t / GATHER, 0.0, 1.0) * clampf((_secs - _t) / 0.7, 0.0, 1.0)
	for b in _small:
		(b.material_override as ShaderMaterial).set_shader_parameter("power", on)
	_main.visible = _t > GATHER
	(_main.material_override as ShaderMaterial).set_shader_parameter("power", on)
	var pulse: float = 1.0 + 0.12 * sin(_t * 38.0)
	_glow.scale = Vector3.ONE * (70.0 + (150.0 if _main.visible else 90.0 * on)) * pulse
	(_glow.material_override as ShaderMaterial).set_shader_parameter("power", 1.4 * on)
