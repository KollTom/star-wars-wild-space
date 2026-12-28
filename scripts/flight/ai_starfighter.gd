class_name AIStarfighter
extends CharacterBody3D

# Orbiting Imperial TIE starfighter enemy with patrol/dogfight steering, green laser fire,
# explosion feedback, respawn loop, and +90 XP / +40 cr reward callback.

signal destroyed(ship_node: AIStarfighter)

@export var ship_label: String = "TIE/ln"
@export var max_hull: float = 95.0
@export var cruise_speed: float = 28.0
@export var orbit_radius: float = 135.0
@export var orbit_height: float = 0.0
@export var fire_interval: float = 2.4

var hull: float = 95.0
var is_dead: bool = false
var _angle: float = 0.0
var _angular_speed: float = 0.24
var _fire_timer: float = 1.6
var _model: Node3D
var _target_ship: Node3D
var _bolt_parent: Node


func _ready() -> void:
	add_to_group("enemy_starfighters")
	collision_layer = 1 << 3
	collision_mask = 0
	hull = max_hull
	_angle = randf_range(0.0, TAU)
	_fire_timer = randf_range(1.2, fire_interval)

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 4.2
	col.shape = sp
	add_child(col)

	var ps := load("res://assets/models/ships/ship_tie_ln.glb") as PackedScene
	if ps != null:
		_model = ps.instantiate() as Node3D
		add_child(_model)


func set_target(target: Node3D, bolt_parent: Node) -> void:
	_target_ship = target
	_bolt_parent = bolt_parent


func apply_damage(amount: float) -> bool:
	if is_dead:
		return false
	hull = maxf(0.0, hull - amount)
	if hull <= 0.0:
		_explode()
		return true
	return false


func _explode() -> void:
	is_dead = true
	collision_layer = 0
	visible = false
	AudioDirector.play_sfx("ship_explosion", -3.0, 0.08)
	destroyed.emit(self)

	# Grant XP & credits to active hero save
	if HolonetNet != null and not HolonetNet.active_hero.is_empty():
		var st := HeroStats.new()
		st.load_from_hero_dict(HolonetNet.active_hero)
		var xr: Dictionary = st.grant_xp(90, "space_combat")
		st.credits += 40
		st.add_resources({"durasteel": 2, "circuits": 1})
		HolonetNet.save_hero_progress(st.to_progress_dict())
		if bool(xr["leveled_up"]):
			GameEvents.toast_message.emit("TIE destroyed · +90 XP · Level %d!" % int(xr["level"]))
		else:
			GameEvents.toast_message.emit("TIE destroyed · +90 XP · +40 cr")

	# Respawn after 14s so dogfight stays lively
	get_tree().create_timer(14.0).timeout.connect(func() -> void:
		if is_instance_valid(self):
			hull = max_hull
			is_dead = false
			visible = true
			collision_layer = 1 << 3
			_angle = randf_range(0.0, TAU))


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_angle += _angular_speed * delta
	var desired := Vector3(
		cos(_angle) * orbit_radius,
		orbit_height + sin(_angle * 2.0) * 18.0,
		sin(_angle) * orbit_radius - 120.0
	)
	var to_d: Vector3 = desired - global_position
	if to_d.length_squared() > 0.5:
		var dir: Vector3 = to_d.normalized()
		velocity = dir * cruise_speed
		global_position += velocity * delta
		look_at(global_position + dir, Vector3.UP)

	if _target_ship != null and is_instance_valid(_target_ship):
		var dist: float = global_position.distance_to(_target_ship.global_position)
		if dist < 240.0:
			_fire_timer -= delta
			if _fire_timer <= 0.0:
				_fire_timer = fire_interval + randf_range(-0.4, 0.5)
				_fire_enemy_bolt()


func _fire_enemy_bolt() -> void:
	if _bolt_parent == null or _target_ship == null:
		return
	var dir: Vector3 = (_target_ship.global_position - global_position).normalized()
	var bolt := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.22
	bm.bottom_radius = 0.22
	bm.height = 6.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.28, 1.0, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.28, 1.0, 0.36)
	mat.emission_energy_multiplier = 4.0
	bm.material = mat
	bolt.mesh = bm
	_bolt_parent.add_child(bolt)
	bolt.global_position = global_position + dir * 5.0
	bolt.look_at(bolt.global_position + dir, Vector3.UP)
	bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var end_pos: Vector3 = bolt.global_position + dir * 240.0
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", end_pos, 1.5)
	tw.tween_callback(bolt.queue_free)
