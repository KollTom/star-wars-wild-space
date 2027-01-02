class_name RepairDroid
extends Node3D

# The ship's droid at work outside: it comes out of the hull, rolls to the damage, repairs there with a tool arm and sparks,
# and goes back in. On fighters it stays in its socket and only puts the arm out. Child of the ship, ShipSystems moves it.

const SPEED: float = 1.9
const POP_SEC: float = 0.6

var working: bool = false
var _source: Node3D  # the droid inside, hidden while it is outside
var _model: Node3D
var _tris: Array[Array] = []  # [TriangleMesh, transform into the ship]
var _path := PackedVector3Array()
var _along: float = 0.0
var _length: float = 0.0
var _pop: float = 0.0
var _going_in: bool = false
var _clock: float = 0.0
var _arm: Node3D
var _fore: Node3D
var _sparks: CPUParticles3D
var _flash: OmniLight3D


# target is where the damage is, socket the place of a fighter's fixed droid (or INF)
func setup(ship: SixDofShip, source: Node3D, target: Vector3, socket: Vector3) -> void:
	ship.add_child(self)
	set_meta("no_curve", true)
	if socket != Vector3.INF:
		position = socket
		_build_arm(Vector3(0.0, 0.05, 0.3))
		working = true
		return
	_source = source
	_model = source.duplicate(DUPLICATE_GROUPS | DUPLICATE_SCRIPTS) as Node3D
	if _model.has_node("DroidBody"):
		_model.get_node("DroidBody").free()
	_model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(source.scale * 1.15), Vector3.ZERO)  # the droids look along -Z
	_model.visible = true
	add_child(_model)
	source.visible = false
	_build_arm(Vector3(0.0, 0.42, 0.36))
	for n in ship._model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or str(mi.name).begins_with("Detail") or str(mi.name).contains("Interior") or (ship._boarding_ramp != null and ship._boarding_ramp.is_ancestor_of(mi)):
			continue
		_tris.append([mi.mesh.generate_triangle_mesh(), ship.global_transform.affine_inverse() * mi.global_transform])
	_plan(target)
	_place()


# A straight way over the hull, from a few metres further in to the damage
func _plan(target: Vector3) -> void:
	var goal: Vector3 = target
	for i in 10:
		var hit: Dictionary = _surface(goal)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
			break
		goal = goal.lerp(Vector3.ZERO, 0.15)
	var flat := Vector3(goal.x, 0.0, goal.z)
	var inward: Vector3 = -flat.normalized() if flat.length() > 4.5 else Vector3.BACK
	for i in 13:
		var hit: Dictionary = _surface(flat + inward * 4.0 * (1.0 - i / 12.0))
		if not hit.is_empty():
			_path.append(hit["position"])
	if _path.is_empty():
		_path.append(Vector3(goal.x, 3.0, goal.z))
	for i in _path.size() - 1:
		_length += _path[i].distance_to(_path[i + 1])


func _surface(at: Vector3) -> Dictionary:
	var best: Dictionary = {}
	for t in _tris:
		var xf: Transform3D = t[1]
		var inv: Transform3D = xf.affine_inverse()
		var hit: Dictionary = (t[0] as TriangleMesh).intersect_ray(inv * Vector3(at.x, 60.0, at.z), (inv.basis * Vector3.DOWN).normalized())
		if hit.is_empty():
			continue
		var pos: Vector3 = xf * (hit["position"] as Vector3)
		if best.is_empty() or pos.y > (best["position"] as Vector3).y:
			var up: Vector3 = (xf.basis * (hit["normal"] as Vector3)).normalized()
			best = {"position": pos, "normal": up if up.y >= 0.0 else -up}
	return best


func go_in() -> void:
	working = false
	_going_in = true


func _exit_tree() -> void:
	if is_instance_valid(_source):
		_source.visible = true


func _process(delta: float) -> void:
	_clock += delta
	if _model == null:  # in its socket
		if _going_in:
			queue_free()
	elif _going_in:
		_along = maxf(0.0, _along - SPEED * delta)
		if _along <= 0.0:
			_pop -= delta / POP_SEC
			if _pop <= 0.0:
				queue_free()
	elif _pop < 1.0:
		_pop = minf(1.0, _pop + delta / POP_SEC)
	else:
		_along = minf(_length, _along + SPEED * delta)
		working = _along >= _length
	if _model != null:
		_place()
	_tick_arm(delta)


func _place() -> void:
	var left: float = _along
	var i: int = 0
	while i < _path.size() - 2 and left > _path[i].distance_to(_path[i + 1]):
		left -= _path[i].distance_to(_path[i + 1])
		i += 1
	var a: Vector3 = _path[i]
	var b: Vector3 = _path[mini(i + 1, _path.size() - 1)]
	var dir: Vector3 = (b - a).normalized() if a.distance_to(b) > 0.01 else Vector3.FORWARD
	position = a.move_toward(b, left) + Vector3.UP * (minf(_pop, 1.0) - 1.0) * 1.3
	var side: Vector3 = Vector3.UP.cross(dir).normalized()
	var up: Vector3 = dir.cross(side).normalized()
	var want := Basis(side, up, dir)
	basis = want if _along <= 0.0 else basis.orthonormalized().slerp(want, 0.15)
	var anim := _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null:
		var clip: String = "idle" if working or _along <= 0.0 else "walk"
		if anim.has_animation(clip) and anim.current_animation != clip:
			anim.play(clip, 0.2)


# ---------------------------------------------------------------- tool arm

func _build_arm(shoulder: Vector3) -> void:
	_arm = Node3D.new()
	_arm.position = shoulder
	add_child(_arm)
	_arm.add_child(_rod(0.55, 0.035))
	_fore = Node3D.new()
	_fore.position = Vector3(0.0, 0.0, 0.55)
	_arm.add_child(_fore)
	_fore.add_child(_rod(0.45, 0.026))
	var tip := Vector3(0.0, 0.0, 0.47)
	_sparks = CPUParticles3D.new()
	_sparks.position = tip
	_sparks.emitting = false
	_sparks.amount = 40
	_sparks.lifetime = 0.45
	_sparks.local_coords = true
	_sparks.direction = Vector3(0.0, 0.8, -0.6)
	_sparks.spread = 50.0
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 5.5
	_sparks.gravity = Vector3(0.0, -7.0, 0.0)
	_sparks.scale_amount_min = 0.5
	var spark := SphereMesh.new()
	spark.radius = 0.022
	spark.height = 0.044
	spark.radial_segments = 6
	spark.rings = 3
	spark.material = _glow(Color(1.0, 0.78, 0.35))
	_sparks.mesh = spark
	_fore.add_child(_sparks)
	_flash = OmniLight3D.new()
	_flash.position = tip + Vector3(0.0, 0.15, 0.0)
	_flash.light_color = Color(0.65, 0.85, 1.0)
	_flash.omni_range = 5.0
	_flash.shadow_enabled = false
	_flash.visible = false
	_fore.add_child(_flash)
	var point := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.05
	pm.height = 0.1
	pm.material = _glow(Color(0.8, 0.95, 1.0))
	point.mesh = pm
	_flash.add_child(point)
	point.position = Vector3(0.0, -0.15, 0.0)
	_arm.scale = Vector3.ONE * 0.01


func _rod(length: float, r: float) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r * 1.3
	cm.height = length
	cm.radial_segments = 8
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.64, 0.68)
	m.metallic = 0.8
	m.roughness = 0.4
	cm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.rotation.x = PI * 0.5
	mi.position.z = length * 0.5
	return mi


func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m


func _tick_arm(delta: float) -> void:
	_arm.scale = _arm.scale.move_toward(Vector3.ONE * (1.0 if working else 0.01), delta * 3.0)
	# Reaches down to the hull, moves from side to side and stops for each weld
	_arm.rotation = Vector3(0.15 + sin(_clock * 1.7) * 0.08, sin(_clock * 0.9) * 0.45, 0.0)
	_fore.rotation.x = 0.65 + sin(_clock * 2.3) * 0.12
	var weld: bool = working and fmod(_clock, 1.6) < 1.1
	_sparks.emitting = weld
	_flash.visible = weld and randf() > 0.25
	_flash.light_energy = randf_range(1.5, 4.0)
