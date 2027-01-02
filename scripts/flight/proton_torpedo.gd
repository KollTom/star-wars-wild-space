class_name ProtonTorpedo
extends Node3D

# A glowing blue torpedo with a light trail. It follows its target, or flies straight on until it meets something.

const SPEED: float = 170.0  # faster than the ship that fires it
const RANGE: float = 900.0
const HIT_RADIUS: float = 9.0
const TRAIL: float = 48.0
const DAMAGE: float = 110.0
const CORE := Color(0.72, 0.92, 1.0)
const GLOW := Color(0.05, 0.36, 1.0)

var target: Node3D  # null: straight to the end
var end: Vector3
var speed: float
var hurts: bool = true  # false for the torpedo of a friend, which is only drawn
var ignore: Array[RID] = []
var _trail: MeshInstance3D
var _head: Node3D
var _flown: float = 0.0
var _done: bool = false


static func fire(parent: Node, from: Vector3, to: Vector3, fly_speed: float, at: Node3D = null) -> ProtonTorpedo:
	var t := ProtonTorpedo.new()
	t.target = at
	t.end = to
	t.speed = fly_speed
	t.position = from
	parent.add_child(t)
	return t


func _ready() -> void:
	_head = Node3D.new()
	_head.add_child(_ball(0.85, CORE, 1.0))
	_head.add_child(_ball(1.35, GLOW, 0.4))
	_head.add_child(_ball(2.1, GLOW, 0.25))
	add_child(_head)
	_trail = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.95
	cone.bottom_radius = 0.1
	cone.height = 1.0
	cone.cap_bottom = false
	cone.cap_top = false
	cone.material = _mat(GLOW, 0.9)
	# Solid right behind the torpedo, gone at the far end (the side of a cylinder is the upper half of the texture)
	var tex := GradientTexture2D.new()
	tex.gradient = Gradient.new()
	tex.gradient.set_color(0, Color(1, 1, 1, 0.95))
	tex.gradient.set_color(1, Color(1, 1, 1, 0))
	tex.fill_to = Vector2(0.0, 0.5)
	(cone.material as StandardMaterial3D).albedo_texture = tex
	_trail.mesh = cone
	_trail.rotation.x = -PI * 0.5
	add_child(_trail)
	_stretch_trail()
	var light := OmniLight3D.new()
	light.light_color = GLOW
	light.light_energy = 5.0
	light.omni_range = 26.0
	add_child(light)
	_aim()


func _stretch_trail() -> void:
	var l: float = clampf(_flown, 0.5, TRAIL)
	# Grows a little on the way, so the pilot can follow it into the distance
	var size: float = minf(1.0 + _flown / 160.0, 3.5)
	_head.scale = Vector3.ONE * size
	_trail.scale = Vector3(size, l, size)
	_trail.position.z = l * 0.5


func _mat(col: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, alpha)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.6
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _ball(radius: float, col: Color, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = radius
	sp.height = radius * 2.0
	sp.material = _mat(col, alpha)
	mi.mesh = sp
	return mi


func _aim() -> void:
	var dir: Vector3 = end - global_position
	if dir.length_squared() > 0.01:
		look_at(end, Vector3.RIGHT if absf(dir.normalized().y) > 0.99 else Vector3.UP)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if target != null:
		if is_instance_valid(target) and target.is_visible_in_tree() and target.get("is_dead") != true:
			end = target.global_position
			_aim()
		else:
			target = null
	var from: Vector3 = global_position
	global_position = from.move_toward(end, speed * delta)
	_flown += speed * delta
	_stretch_trail()
	if hurts and target == null:
		for n in get_tree().get_nodes_in_group("targetable_ships"):
			var e := n as Node3D
			if e == null or e is SixDofShip or not e.is_visible_in_tree() or e.get("is_dead") == true:
				continue
			if Geometry3D.get_closest_point_to_segment(e.global_position, from, global_position).distance_to(e.global_position) < HIT_RADIUS:
				target = e
				global_position = e.global_position
				_burst()
				return
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, global_position, 1 << 0, ignore))
	if not hit.is_empty() and target == null:
		global_position = hit["position"]
		_burst()
	elif global_position.is_equal_approx(end):
		_burst()


func _burst() -> void:
	if hurts and is_instance_valid(target):
		if target.has_method("receive_projectile_hit"):
			target.call("receive_projectile_hit", DAMAGE, global_position, "heavy_cannon")
			GameEvents.hit_confirmed.emit(true)
		elif target.has_method("apply_damage"):
			target.call("apply_damage", DAMAGE)
			GameEvents.hit_confirmed.emit(true)
	VehicleCrashFX.spawn_impact_vfx(get_parent(), global_position, "hard")
	AudioDirector.play_sfx_3d("ship_explosion", global_position, -4.0, 0.1, 400.0)
	_done = true
	for c in get_children():
		c.queue_free()
	var flash: MeshInstance3D = _ball(1.0, GLOW, 0.6)
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "scale", Vector3.ONE * 9.0, 0.3)
	tw.parallel().tween_property(flash.mesh.material, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(queue_free)
