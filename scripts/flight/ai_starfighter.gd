class_name AIStarfighter
extends CharacterBody3D

# Orbiting Imperial TIE starfighter enemy with patrol/dogfight steering, green laser fire,
# physical collision, localized hull fire lifecycle, wreckage breakup, and +90 XP / +40 cr reward.

signal destroyed(ship_node: AIStarfighter)

@export var ship_label: String = "TIE"
@export var max_hull: float = 95.0
@export var cruise_speed: float = 28.0
@export var orbit_radius: float = 135.0
@export var orbit_height: float = 0.0
@export var patrol_center: Vector3 = Vector3.ZERO
@export var fire_interval: float = 2.4
@export var aggressive: bool = false  # mission fighters: chase the player and hit back, never respawn
@export var ace: bool = false  # faster, turns harder and breaks away when hit

const LOST := 6000.0  # a friend's jump through hyperspace can carry a patrol this far off: it goes on at its own place
const CHASE_RANGE: float = 1100.0
const CHASE_SPEED: float = 64.0
const CHASE_TURN: float = 1.5
const CHASE_BOLT_SPEED: float = 260.0

var model_path: String = "res://assets/models/ships/ship_tie_ln.glb"
var hull: float = 95.0
var shields: float = 35.0
var max_shields: float = 35.0
var hit_radius: float = 6.2
var mass_kg: float = 4200.0
var is_dead: bool = false
var _angle: float = 0.0
var _angular_speed: float = 0.24
var _fire_timer: float = 1.6
var _model: Node3D
var _target_ship: Node3D
var _own_target: Node3D  # the ship of this player; in co-op _target_ship can be a friend's
var _bolt_parent: Node
var net: Dictionary = {}  # co-op, see FightSync
var _active_fires: Array[Dictionary] = []
var _smoke: Node3D  # an engine is hit, the ship is slower
var _break_t: float = 0.0
var _break_dir: Vector3 = Vector3.UP


func _ready() -> void:
	add_to_group("enemy_starfighters")
	add_to_group("targetable_ships")
	collision_layer = (1 << 0) | (1 << 3)
	collision_mask = 0
	hull = max_hull
	shields = max_shields
	_angle = randf_range(0.0, TAU)
	_fire_timer = randf_range(1.2, fire_interval)

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 4.2
	col.shape = sp
	add_child(col)

	var ps := load(model_path) as PackedScene
	if ps != null:
		_model = ps.instantiate() as Node3D
		add_child(_model)
		SixDofShip.open_sfoils(_model)
		ShipSystems.shut_model(_model, model_path)


func set_target(target: Node3D, bolt_parent: Node) -> void:
	if target != _own_target:
		_own_target = target
		_target_ship = target
	_bolt_parent = bolt_parent


func set_orbit_active(active: bool) -> void:
	set_physics_process(active)
	set_process(active)
	visible = active and not is_dead


func get_tk_mass_kg() -> float:
	return mass_kg


func get_active_fire_count() -> int:
	return _active_fires.size()


func receive_projectile_hit(raw_damage: float, world_hit_pos: Vector3, calibre: String = "small_arms") -> Dictionary:
	if is_dead:
		return {"effective_damage": 0.0, "hull_damage": 0.0, "ignited": false, "fire_count": 0, "destroyed": true}
	if FightSync.is_mirror(self):
		FightSync.now._hurt(raw_damage, false, world_hit_pos, calibre, net)
		return {"effective_damage": raw_damage, "hull_damage": 0.0, "ignited": false, "fire_count": 0, "destroyed": false}
	var dmg_mult: float = 0.35 if calibre == "small_arms" else (1.5 if calibre == "heavy_cannon" else 1.0)
	var ign_chance: float = 0.18 if calibre == "small_arms" else (0.40 if calibre == "heavy_cannon" else 0.30)
	var eff_dmg: float = maxf(0.5, raw_damage * dmg_mult)
	var shd_abs: float = minf(shields, eff_dmg)
	shields -= shd_abs
	if not net.is_empty():
		net["last_hit"] = net.get("hit_by", 0)
	var hull_dmg: float = eff_dmg - shd_abs
	hull = maxf(0.0, hull - hull_dmg)
	if ace and _break_t < -2.5:
		_break_t = randf_range(1.2, 2.0)
		_break_dir = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	var ignited: bool = false
	if _active_fires.size() < 2 and randf() < (ign_chance if shields <= 0.0 else ign_chance * 0.35):
		var fn: Node3D = VehicleCrashFX.spawn_local_fire_node(self, to_local(world_hit_pos), 0.9)
		_active_fires.append({"node": fn, "age": 0.0, "extinguish_time": randf_range(4.0, 8.0), "tick_timer": 1.4})
		ignited = true
	if hull <= 0.0:
		_explode()
	elif _smoke == null and hull < max_hull * 0.4:
		_smoke = VehicleCrashFX.attach_smoke(self, Vector3(0.0, 0.8, 1.6), 0.9)
	return {"effective_damage": eff_dmg, "hull_damage": hull_dmg, "ignited": ignited, "fire_count": _active_fires.size(), "destroyed": is_dead}


func apply_damage(amount: float) -> bool:
	var r: Dictionary = receive_projectile_hit(amount, global_position, "fighter_laser")
	return bool(r["destroyed"])


func apply_ship_collision(impact_speed: float, hit_pos: Vector3) -> void:
	if is_dead:
		return
	receive_projectile_hit(clampf(impact_speed * 5.0, 50.0, 280.0), hit_pos, "heavy_cannon")


func _clear_fires() -> void:
	for f in _active_fires:
		var fn: Node = f.get("node", null)
		if fn != null and is_instance_valid(fn):
			fn.queue_free()
	_active_fires.clear()


func _explode() -> void:
	if is_dead:
		return
	is_dead = true
	var ours: bool = FightSync.on_death(self)
	collision_layer = 0
	visible = false
	if _smoke != null:
		_smoke.queue_free()
		_smoke = null
	_clear_fires()
	if ours:
		AudioDirector.play_sfx("ship_explosion", -3.0, 0.08)
	if is_inside_tree():
		var p_n: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else get_tree().root
		if p_n != null and FightSync.died_here():
			FallingShip.spawn(p_n, model_path, global_transform, velocity, net.get("last_hit", 0))
	if ours:
		GameEvents.enemy_defeated.emit("tie_fighter", "space", global_position)
	destroyed.emit(self)

	# Track Force Trial fighters_destroyed + grant XP & credits to active hero save
	if ours and HolonetNet != null and not HolonetNet.active_hero.is_empty():
		var xr: Dictionary = HolonetNet.grant_hero_reward(90, 40, {"durasteel": 1, "circuits": 1}, "space_combat", "fighters_destroyed")
		if bool(xr["leveled_up"]):
			GameEvents.toast_message.emit("%s destroyed · +90 XP · Level %d!" % [ship_label, int(xr["level"])])
		else:
			GameEvents.toast_message.emit("%s destroyed · +90 XP · +40 cr" % ship_label)

	if aggressive:
		queue_free()
		return

	# Respawn after 75s so enemies don't immediately pop back into cleared zones
	get_tree().create_timer(75.0).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_dead:
			revive())


func revive() -> void:
	hull = max_hull
	shields = max_shields
	is_dead = false
	visible = true
	collision_layer = (1 << 0) | (1 << 3)
	_angle = randf_range(0.0, TAU)


func _physics_process(delta: float) -> void:
	if is_dead or FightSync.is_mirror(self):
		return
	if not _active_fires.is_empty():
		var rm: Array[int] = []
		for i in _active_fires.size():
			var f: Dictionary = _active_fires[i]
			f["age"] = float(f["age"]) + delta
			f["tick_timer"] = float(f["tick_timer"]) - delta
			if float(f["tick_timer"]) <= 0.0:
				f["tick_timer"] = 1.4
				hull = maxf(0.0, hull - 4.0)
				if hull <= 0.0:
					_explode()
					return
			if float(f["age"]) >= float(f["extinguish_time"]):
				if randf() < 0.72:
					rm.append(i)
				else:
					f["extinguish_time"] = float(f["age"]) + randf_range(3.0, 5.5)
		for ri in range(rm.size() - 1, -1, -1):
			var idx: int = rm[ri]
			var fn: Node = _active_fires[idx].get("node", null)
			if fn != null and is_instance_valid(fn):
				fn.queue_free()
			_active_fires.remove_at(idx)

	if aggressive and _target_ship != null and is_instance_valid(_target_ship) and _target_ship.global_position.distance_to(patrol_center) < CHASE_RANGE:
		_chase(delta)
		return

	_angle += _angular_speed * delta
	var desired := Vector3(
		patrol_center.x + cos(_angle) * orbit_radius,
		(patrol_center.y if patrol_center != Vector3.ZERO else orbit_height) + sin(_angle * 2.0) * 32.0,
		patrol_center.z + sin(_angle) * orbit_radius
	)
	var to_d: Vector3 = desired - global_position
	if to_d.length() > LOST:
		global_position = desired
		reset_physics_interpolation()
		return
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


# Attack run: dive at the player with limited turning, shoot when lined up, break off before ramming
func _chase(delta: float) -> void:
	var to_t: Vector3 = _target_ship.global_position - global_position
	var dist: float = maxf(to_t.length(), 0.1)
	_break_t -= delta
	if dist < 70.0 and _break_t <= 0.0:
		_break_t = randf_range(2.0, 3.2)
		_break_dir = (Vector3(randf_range(-1.0, 1.0), randf_range(-0.6, 0.8), randf_range(-1.0, 1.0)) - to_t / dist).normalized()
	var fwd: Vector3 = -global_basis.z
	var want: Vector3 = _break_dir if _break_t > 0.0 else to_t / dist
	fwd = (fwd + want * CHASE_TURN * (1.5 if ace else 1.0) * delta).normalized()
	velocity = fwd * CHASE_SPEED * (1.25 if ace else 1.0) * (0.75 if _smoke != null else 1.0)
	global_position += velocity * delta
	look_at(global_position + fwd, Vector3.UP if absf(fwd.y) < 0.98 else Vector3.RIGHT)
	_fire_timer -= delta
	if _fire_timer <= 0.0 and dist < 420.0 and fwd.dot(to_t / dist) > 0.9:
		_fire_timer = fire_interval * randf_range(0.5, 0.8)
		_fire_enemy_bolt()


func _fire_enemy_bolt() -> void:
	if _bolt_parent == null or _target_ship == null:
		return
	var aim: Vector3 = _target_ship.global_position
	var fly_time: float = global_position.distance_to(aim) / CHASE_BOLT_SPEED
	if aggressive:
		# Aims where a ship flying straight will be, so turning dodges the shot
		aim += _ship_velocity() * fly_time + Vector3(randf_range(-7.0, 7.0), randf_range(-7.0, 7.0), randf_range(-7.0, 7.0))
	draw_shot(global_position, aim)
	FightSync.act(self, "laser", global_position, aim)


# Hits the ship of this player if that is where it ends
func draw_shot(from: Vector3, aim: Vector3) -> void:
	var fly_time: float = from.distance_to(aim) / CHASE_BOLT_SPEED
	var dir: Vector3 = (aim - from).normalized()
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
	bolt.global_position = from + dir * 5.0
	bolt.look_at(bolt.global_position + dir, Vector3.UP)
	bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var end_pos: Vector3 = aim if aggressive else bolt.global_position + dir * 240.0
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", end_pos, fly_time if aggressive else 1.5)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_own_target) and _own_target.has_method("receive_projectile_hit"):
			if _own_target.global_position.distance_to(end_pos) <= 18.0:
				_own_target.call("receive_projectile_hit", (12.0 if ace else 9.0) if aggressive else 14.0, end_pos, "fighter_laser")
		bolt.queue_free())


func _ship_velocity() -> Vector3:
	var v: Variant = _target_ship.get("velocity")
	return v if v is Vector3 else Vector3.ZERO
