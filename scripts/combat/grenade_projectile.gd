class_name GrenadeProjectile
extends RigidBody3D

# Throwable tactical grenade (Thermal Detonator, Ion EMP, Cryo Concussion).
# Supports timed & impact fuses, curved-world rendering, shockwave visuals,
# AoE enemy/turret/ship damage, and synced physics knockback for Force TK props!

var grenade_kind: String = "thermal"  # "thermal" | "ion_emp" | "cryo"
var blast_damage: float = 72.0
var blast_radius: float = 8.0
var fuse_time: float = 1.8
var impact_fuse: bool = false
var thrower: Node = null
var is_copy: bool = false  # co-op: thrown in another game, can only hurt this player

var _age: float = 0.0
var _detonated: bool = false
var _led_mat: StandardMaterial3D
var _led_phase: float = 0.0


func setup(origin: Vector3, launch_vel: Vector3, spec: Dictionary, owner_node: Node) -> void:
	grenade_kind = str(spec.get("kind", "thermal"))
	blast_damage = float(spec.get("damage", 72.0))
	blast_radius = float(spec.get("radius", 8.0))
	fuse_time = float(spec.get("fuse", 1.8))
	impact_fuse = bool(spec.get("impact_fuse", false))
	thrower = owner_node
	global_position = origin
	linear_velocity = launch_vel
	angular_velocity = Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	FightSync.tell_grenade(self)


func _ready() -> void:
	add_to_group("live_grenades")
	collision_layer = 1 << 4
	collision_mask = (1 << 0) | (1 << 3)
	mass = 0.9
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.14
	col.shape = sp
	add_child(col)

	_dress()
	CurvedWorldHelper.apply_recursive(self)


func _dress() -> void:
	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.135
	sm.height = 0.27
	sm.radial_segments = 14
	sm.rings = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.56, 0.58, 0.62) if grenade_kind != "ion_emp" else Color(0.28, 0.36, 0.44)
	mat.metallic = 0.85
	mat.roughness = 0.28
	sm.material = mat
	shell.mesh = sm
	add_child(shell)

	var band := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.11
	bm.outer_radius = 0.145
	bm.rings = 16
	bm.ring_segments = 6
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.18, 0.18, 0.20)
	bmat.metallic = 0.72
	bmat.roughness = 0.46
	bm.material = bmat
	band.mesh = bm
	add_child(band)

	var led_col: Color = _kind_color()
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = led_col
	_led_mat.emission_enabled = true
	_led_mat.emission = led_col
	_led_mat.emission_energy_multiplier = 4.5
	var led := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.042
	lm.height = 0.084
	lm.material = _led_mat
	led.mesh = lm
	led.position = Vector3(0.0, 0.135, 0.0)
	add_child(led)


func _kind_color() -> Color:
	match grenade_kind:
		"ion_emp":
			return Color(0.22, 0.86, 1.0)
		"cryo":
			return Color(0.60, 0.90, 1.0)
		"lava":
			return Color(1.0, 0.45, 0.10)
		_:
			return Color(1.0, 0.36, 0.14)


func _on_body_entered(body: Node) -> void:
	if _detonated or body == thrower:
		return
	if impact_fuse:
		detonate()


func _physics_process(delta: float) -> void:
	if _detonated:
		return
	_age += delta
	var urgency: float = clampf(_age / maxf(0.1, fuse_time), 0.0, 1.0)
	_led_phase += delta * lerpf(6.0, 26.0, urgency)
	if _led_mat != null:
		var pulse: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(_led_phase))
		_led_mat.emission_energy_multiplier = 2.5 + pulse * 5.0
	if _age >= fuse_time:
		detonate()


func detonate() -> void:
	if _detonated:
		return
	_detonated = true
	var blast_pos: Vector3 = global_position
	var parent_n: Node = get_tree().current_scene if (is_inside_tree() and get_tree() != null and get_tree().current_scene != null) else get_parent()
	if parent_n != null:
		VehicleCrashFX.spawn_impact_vfx(parent_n, blast_pos, "hard" if blast_damage < 90.0 else "catastrophic")
		var ring := MeshInstance3D.new()
		ring.top_level = true
		var tm := TorusMesh.new()
		tm.inner_radius = 0.72
		tm.outer_radius = 0.98
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var kc: Color = _kind_color()
		rmat.albedo_color = Color(kc.r, kc.g, kc.b, 0.85)
		tm.material = rmat
		ring.mesh = tm
		parent_n.add_child(ring)
		ring.global_position = blast_pos + Vector3(0.0, 0.15, 0.0)
		var tw := ring.create_tween().set_parallel(true)
		tw.tween_property(ring, "scale", Vector3(blast_radius, 0.6, blast_radius), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(rmat, "albedo_color:a", 0.0, 0.36)
		tw.chain().tween_callback(ring.queue_free)

	AudioDirector.play_sfx_3d("ship_explosion", blast_pos, -1.5, 0.08)

	if is_inside_tree() and get_tree() != null:
		var hero := get_tree().get_first_node_in_group("player") as HeroController
		if is_instance_valid(thrower) and (thrower is FrontierNPC or thrower is Creature) and hero != null and hero.health != null:
			var away: Vector3 = hero.global_position + Vector3.UP - blast_pos
			if away.length() < blast_radius:
				var near: float = 1.0 - away.length() / blast_radius * 0.65
				hero.health.take_damage(blast_damage * near, false, hero.global_position + Vector3.UP, "grenade")
				hero.velocity += (away.normalized() + Vector3.UP * 0.5) * 9.0 * near
				hero.add_trauma(0.7)
		if is_copy:
			queue_free()
			return
		var seen: Dictionary = {}
		for grp in ["force_pushable", "enemy_turrets", "targetable_ships", "force_telekinesis_props"]:
			for node in get_tree().get_nodes_in_group(grp):
				var nd := node as Node3D
				if nd == null or nd == thrower or seen.has(nd.get_instance_id()):
					continue
				seen[nd.get_instance_id()] = true
				var d: float = nd.global_position.distance_to(blast_pos)
				if d > blast_radius:
					continue
				var falloff: float = clampf(1.0 - (d / maxf(0.1, blast_radius)) * 0.65, 0.25, 1.0)
				var dmg_here: float = blast_damage * falloff
				var push_dir: Vector3 = (nd.global_position - blast_pos + Vector3(0.0, 0.45, 0.0)).normalized()
				var push_spd: float = (18.0 if grenade_kind == "cryo" else 13.0) * falloff
				var is_mech: bool = (grp == "enemy_turrets" or grp == "targetable_ships" or str(nd.name).to_lower().find("droid") >= 0 or str(nd.name).to_lower().find("turret") >= 0)
				if grenade_kind == "ion_emp" and is_mech:
					dmg_here *= 2.0
				if nd.has_method("receive_projectile_hit"):
					nd.call("receive_projectile_hit", dmg_here, blast_pos, "heavy_cannon")
				else:
					var hc := nd.get_node_or_null("HealthComponent") as HealthComponent
					if hc != null:
						hc.take_damage(dmg_here, grenade_kind == "ion_emp" and is_mech, nd.global_position + Vector3(0.0, 1.0, 0.0), "grenade_" + grenade_kind)
						if thrower != null and thrower.is_in_group("player"):
							GameEvents.player_damaged_target.emit(nd, int(round(dmg_here)))
				if nd.has_method("apply_combat_knockback"):
					nd.call("apply_combat_knockback", push_dir * push_spd)
				elif nd is RigidBody3D:
					var rb := nd as RigidBody3D
					rb.sleeping = false
					rb.linear_velocity += push_dir * push_spd
					if HolonetNet != null and HolonetNet.is_online_coop() and rb.has_meta("net_sync_id"):
						HolonetNet.send_object_transform(str(rb.get_meta("net_sync_id")), rb.global_position, rb.global_basis.get_rotation_quaternion(), rb.linear_velocity, true)
	queue_free()
