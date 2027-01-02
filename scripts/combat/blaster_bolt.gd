class_name BlasterBolt
extends Node3D

# Swept raycast-per-step Star Wars plasma bolt (zero tunnelling) with clean deflection support.

const SPEED_DEFAULT: float = 34.0
const LIFETIME: float = 2.6

var velocity: Vector3 = Vector3.ZERO
var damage: float = 14.0
var is_enemy_bolt: bool = true
var is_deflected: bool = false
var is_perfect_deflect: bool = false
var is_stun: bool = false
var is_crit_bolt: bool = false
var is_repeater: bool = false  # from the machine gun
var shooter: Node = null
var is_copy: bool = false  # co-op: the shot of a friend, or of an enemy another game thinks for. Only hurts this player.
static var _capsule: CapsuleMesh  # one for all bolts, graphics chips only allow so many
var _age: float = 0.0
var _mesh: MeshInstance3D
var _light: OmniLight3D
var _visual: Node3D  # what is seen of the bolt. It can start beside the real path, at the gun's muzzle, and closes in on it.
var _full_length: float = 1.0
var _full_width: float = 1.0
var _aside: Vector3 = Vector3.ZERO
var _reach: float = 1.0


func setup(origin: Vector3, dir: Vector3, from_enemy: bool, bolt_damage: float, owner_node: Node, speed: float = SPEED_DEFAULT) -> void:
	global_position = origin
	velocity = dir.normalized() * speed
	is_enemy_bolt = from_enemy
	damage = bolt_damage
	shooter = owner_node
	var bolt_col := Color(1.0, 0.16, 0.12) if from_enemy and not is_stun else (Color(0.28, 0.90, 1.0) if is_stun else (Color(1.0, 0.72, 0.22) if is_crit_bolt else Color(0.22, 0.78, 1.0)))
	_build_visual(bolt_col)
	if _mesh != null and speed > SPEED_DEFAULT * 1.2:
		var stretch: float = clampf(speed / 46.0, 1.0, 2.2)
		_mesh.scale = Vector3(1.0, stretch, 1.0)
	if _mesh != null and is_repeater:
		_mesh.scale = Vector3(0.62, 0.95, 0.62)  # many small ones
	look_at(origin + velocity.normalized(), Vector3.UP)
	_full_length = _mesh.scale.y
	_full_width = _mesh.scale.x
	_place_visual()
	reset_physics_interpolation()
	FightSync.tell_bolt(self)


## The shot goes straight where the crosshair points, but is drawn on the line from the muzzle to the place it will hit
func leave_from(muzzle: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + velocity.normalized() * 60.0, (1 << 0) | (1 << 3))
	if is_instance_valid(shooter) and shooter is CollisionObject3D:
		q.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	_reach = maxf(0.5, global_position.distance_to(hit["position"]) if not hit.is_empty() else 60.0)
	_aside = muzzle - global_position
	_place_visual()
	reset_physics_interpolation()


func _place_visual() -> void:
	var flown: float = _age * velocity.length()
	# It grows out of the barrel, otherwise its back half would stick out behind the gun
	_mesh.scale.y = minf(_full_length, (flown * 2.0 + 0.3) / _capsule.height)
	var width: float = _full_width * clampf(0.35 + flown * 0.3, 0.35, 1.0)  # and as thin as the barrel, close to the eye it would hide the gun
	_mesh.scale.x = width
	_mesh.scale.z = width
	if _aside == Vector3.ZERO:
		return
	var left: float = maxf(0.0, 1.0 - flown / _reach)
	_visual.global_position = global_position + _aside * left
	var way: Vector3 = (velocity.normalized() * _reach - _aside).normalized() if left > 0.0 else velocity.normalized()
	_visual.global_position += way * maxf(0.0, _mesh.scale.y * _capsule.height * 0.5 - flown) * signf(left)
	_visual.look_at(_visual.global_position + way, Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT)


func _build_visual(col: Color) -> void:
	if _mesh != null:
		(_mesh.material_override as StandardMaterial3D).albedo_color = col.lerp(Color.WHITE, 0.45)
		(_mesh.material_override as StandardMaterial3D).emission = col
		if _light != null:
			_light.light_color = col
		return
	if _capsule == null:
		_capsule = CapsuleMesh.new()
		_capsule.radius = 0.048
		_capsule.height = 1.15
	_visual = Node3D.new()
	add_child(_visual)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _capsule
	_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col.lerp(Color.WHITE, 0.50)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 5.0
	_mesh.material_override = mat
	_visual.add_child(_mesh)

	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = 1.8
	_light.omni_range = 3.5
	_light.shadow_enabled = false
	_visual.add_child(_light)


func deflect(new_dir: Vector3, new_owner: Node, perfect: bool) -> void:
	var spd: float = velocity.length() * (1.42 if perfect else 1.15)
	velocity = new_dir.normalized() * spd
	is_enemy_bolt = false
	is_deflected = true
	is_perfect_deflect = perfect
	damage = damage * (2.6 if perfect else 1.35)
	shooter = new_owner
	_age = 0.0
	_aside = Vector3.ZERO
	_visual.transform = Transform3D.IDENTITY
	var glow_col := Color(1.0, 0.86, 0.30) if perfect else Color(0.28, 0.82, 1.0)
	_build_visual(glow_col)
	look_at(global_position + velocity.normalized(), Vector3.UP)
	is_copy = false  # it is this player's shot now
	FightSync.tell_bolt(self)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var from: Vector3 = global_position
	var to: Vector3 = from + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	# Layer 1 world, Layer 2 player, Layer 4 enemy
	q.collision_mask = (1 << 0) | (1 << 1) | (1 << 3)
	if is_enemy_bolt:
		q.collision_mask &= ~(1 << 3)  # enemies do not shoot each other
	if is_instance_valid(shooter) and shooter is CollisionObject3D:
		q.exclude = [(shooter as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var col := hit["collider"] as Node
		var hpos: Vector3 = hit["position"]
		# Check if player lightsabers intercept / deflect!
		if is_enemy_bolt and col != null and col.has_method("try_deflect_bolt"):
			var deflected: bool = bool(col.call("try_deflect_bolt", self, hpos))
			if deflected:
				global_position = hpos + velocity.normalized() * 0.35
				return
		if col != null and (is_enemy_bolt or not is_copy):
			# Route small-arms hits to ships (direct body or StaticBody3D hull child!)
			var ship_hit: Node = null
			var walk: Node = col
			for _depth in 5:
				if walk == null:
					break
				if walk.has_method("receive_projectile_hit"):
					ship_hit = walk
					break
				walk = walk.get_parent()
			if ship_hit != null and ship_hit != shooter:
				ship_hit.call("receive_projectile_hit", damage, hpos, "small_arms")
				if not is_enemy_bolt:
					GameEvents.hit_confirmed.emit(false)
				AudioDirector.play_sfx_3d("blaster_impact", hpos, -4.0, 0.1)
				queue_free()
				return
			var hc := col.get_node_or_null("HealthComponent") as HealthComponent
			var mark_crit: bool = is_perfect_deflect or is_crit_bolt
			if hc != null:
				var src: String = "deflect" if is_deflected else ("stun_blaster" if is_stun else "blaster")
				hc.take_damage(damage, mark_crit, hpos, src)
				if not is_enemy_bolt:
					GameEvents.hit_confirmed.emit(mark_crit)
					if col is Node3D and shooter != null and shooter.is_in_group("player"):
						GameEvents.player_damaged_target.emit(col as Node3D, int(round(damage)))
			if is_stun and is_enemy_bolt and col.has_method("spend_stamina"):
				col.call("spend_stamina", 12.0)  # the ion blasters of the Jawas make tired
			if is_stun and col.has_method("apply_combat_knockback"):
				col.call("apply_combat_knockback", velocity.normalized() * 4.5 + Vector3(0.0, 1.2, 0.0))
		AudioDirector.play_sfx_3d("blaster_impact", hpos, -4.0, 0.1)
		queue_free()
		return
	global_position = to
	_place_visual()
