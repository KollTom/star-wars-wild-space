class_name VehicleCrashFX
extends RefCounted

# Shared explosive crash, fire plume, shockwave & pilot impact-damage helper
# for both SixDofShip starfighters/freighters and HoverVehicle repulsor speeders.


static func compute_severity(impact_speed: float, is_ship: bool, hull_after: float) -> String:
	var cat_spd: float = 58.0 if is_ship else 30.0
	var hard_spd: float = 30.0 if is_ship else 18.0
	if hull_after <= 0.0 or impact_speed >= cat_spd:
		return "catastrophic"
	if impact_speed >= hard_spd:
		return "hard"
	return "scrape"


static func compute_pilot_damage(impact_speed: float, is_ship: bool, hull_after: float) -> float:
	if not is_ship:
		# Speeder crashes & wall explosions throw the rider clear — NEVER instant-kill!
		if impact_speed < 18.0 and hull_after > 0.0:
			return 0.0
		return clampf(18.0 + maxf(0.0, impact_speed - 18.0) * 1.1, 18.0, 42.0)
	var sev: String = compute_severity(impact_speed, true, hull_after)
	if sev == "catastrophic" and impact_speed >= 58.0:
		return 999.0
	if hull_after <= 0.0:
		return 40.0
	if sev == "hard" or impact_speed >= 30.0:
		return clampf(15.0 + (impact_speed - 30.0) * 1.0, 15.0, 42.0)
	return 0.0


static func spawn_impact_vfx(parent_node: Node, hit_pos: Vector3, severity: String) -> void:
	if parent_node == null:
		return
	var is_cat: bool = (severity == "catastrophic")
	var is_hard: bool = (severity == "hard")

	# Primary sparks / fiery debris burst
	var burst := GPUParticles3D.new()
	burst.top_level = true
	burst.one_shot = true
	burst.explosiveness = 0.94
	burst.amount = 64 if is_cat else (32 if is_hard else 16)
	burst.lifetime = 0.95 if is_cat else (0.60 if is_hard else 0.35)
	var pm := ParticleProcessMaterial.new()
	pm.spread = 180.0
	pm.initial_velocity_min = 6.0 if is_cat else 4.0
	pm.initial_velocity_max = 24.0 if is_cat else (15.0 if is_hard else 10.0)
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	burst.process_material = pm
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.42, 0.42) if is_cat else (Vector3(0.24, 0.24, 0.24) if is_hard else Vector3(0.14, 0.14, 0.14))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.56, 0.16) if is_cat else Color(1.0, 0.72, 0.28)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.38, 0.08) if is_cat else Color(1.0, 0.58, 0.18)
	mat.emission_energy_multiplier = 5.0 if is_cat else 3.6
	bm.material = mat
	burst.draw_pass_1 = bm
	parent_node.add_child(burst)
	burst.global_position = hit_pos
	burst.emitting = true

	var tree: SceneTree = parent_node.get_tree()
	if tree != null:
		tree.create_timer(1.3 if is_cat else 0.85).timeout.connect(func() -> void:
			if is_instance_valid(burst):
				burst.queue_free())

	# Multi-stage fireball shockwave sphere for hard & catastrophic crashes
	if is_hard or is_cat:
		var flash := MeshInstance3D.new()
		flash.top_level = true
		var sm := SphereMesh.new()
		sm.radius = 0.85 if is_cat else 0.45
		sm.height = sm.radius * 2.0
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(1.0, 0.52, 0.12, 0.92)
		smat.emission_enabled = true
		smat.emission = Color(1.0, 0.42, 0.08)
		smat.emission_energy_multiplier = 5.5
		sm.material = smat
		flash.mesh = sm
		parent_node.add_child(flash)
		flash.global_position = hit_pos

		var target_scale: float = 9.5 if is_cat else 4.2
		var dur: float = 0.55 if is_cat else 0.30
		var tw := flash.create_tween().set_parallel(true)
		tw.tween_property(flash, "scale", Vector3(target_scale, target_scale, target_scale), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(smat, "albedo_color:a", 0.0, dur)
		tw.chain().tween_callback(flash.queue_free)

		var lgt := OmniLight3D.new()
		lgt.top_level = true
		lgt.light_color = Color(1.0, 0.52, 0.16)
		lgt.light_energy = 8.0 if is_cat else 4.2
		lgt.omni_range = 34.0 if is_cat else 18.0
		parent_node.add_child(lgt)
		lgt.global_position = hit_pos + Vector3(0.0, 0.8, 0.0)
		var ltw := lgt.create_tween()
		ltw.tween_property(lgt, "light_energy", 0.0, dur * 1.15)
		ltw.tween_callback(lgt.queue_free)

		# Rising dark smoke plume on catastrophic explosion
		if is_cat:
			var smoke := GPUParticles3D.new()
			smoke.top_level = true
			smoke.one_shot = true
			smoke.amount = 28
			smoke.lifetime = 1.6
			var spm := ParticleProcessMaterial.new()
			spm.direction = Vector3(0.0, 1.0, 0.0)
			spm.spread = 38.0
			spm.initial_velocity_min = 2.0
			spm.initial_velocity_max = 6.5
			spm.gravity = Vector3(0.0, 1.5, 0.0)
			smoke.process_material = spm
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.85, 0.85, 0.85)
			var skmat := StandardMaterial3D.new()
			skmat.albedo_color = Color(0.14, 0.13, 0.12, 0.72)
			skmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			skmat.roughness = 0.98
			sbm.material = skmat
			smoke.draw_pass_1 = sbm
			parent_node.add_child(smoke)
			smoke.global_position = hit_pos
			smoke.emitting = true
			if tree != null:
				tree.create_timer(2.1).timeout.connect(func() -> void:
					if is_instance_valid(smoke):
						smoke.queue_free())


static func attach_fire_plume(target: Node3D, local_offset: Vector3 = Vector3(0.0, 0.65, 0.0)) -> Node3D:
	var existing := target.find_child("VehicleFirePlume", true, false) as Node3D
	if existing != null:
		return existing
	var root := Node3D.new()
	root.name = "VehicleFirePlume"
	root.position = local_offset
	target.add_child(root)

	var flame := GPUParticles3D.new()
	flame.amount = 22
	flame.lifetime = 0.45
	var fpm := ParticleProcessMaterial.new()
	fpm.direction = Vector3(0.0, 1.0, 0.0)
	fpm.spread = 22.0
	fpm.initial_velocity_min = 1.6
	fpm.initial_velocity_max = 3.8
	fpm.gravity = Vector3(0.0, 2.2, 0.0)
	flame.process_material = fpm
	var fbm := BoxMesh.new()
	fbm.size = Vector3(0.28, 0.34, 0.28)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.48, 0.10)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.38, 0.06)
	fmat.emission_energy_multiplier = 4.0
	fbm.material = fmat
	flame.draw_pass_1 = fbm
	root.add_child(flame)

	var smoke := GPUParticles3D.new()
	smoke.amount = 18
	smoke.lifetime = 1.25
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 28.0
	spm.initial_velocity_min = 1.8
	spm.initial_velocity_max = 3.5
	spm.gravity = Vector3(0.0, 1.8, 0.0)
	smoke.process_material = spm
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.42, 0.42, 0.42)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.12, 0.12, 0.12, 0.65)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.roughness = 0.96
	sbm.material = smat
	smoke.draw_pass_1 = sbm
	root.add_child(smoke)

	var fire_lgt := OmniLight3D.new()
	fire_lgt.light_color = Color(1.0, 0.48, 0.12)
	fire_lgt.light_energy = 2.8
	fire_lgt.omni_range = 10.5
	fire_lgt.shadow_enabled = false
	root.add_child(fire_lgt)
	return root


static func spawn_local_fire_node(target: Node3D, local_offset: Vector3, scale_mult: float = 1.0) -> Node3D:
	# Spawns an independent localized fire node (allows multiple fires at real hit positions!).
	var root := Node3D.new()
	root.name = "LocalHullFire_%d" % (Time.get_ticks_usec() & 0xFFFF)
	root.position = local_offset
	target.add_child(root)

	var flame := GPUParticles3D.new()
	flame.amount = clampi(int(round(18.0 * scale_mult)), 12, 42)
	flame.lifetime = 0.52
	var fpm := ParticleProcessMaterial.new()
	fpm.direction = Vector3(0.0, 1.0, 0.0)
	fpm.spread = 24.0
	fpm.initial_velocity_min = 1.8 * scale_mult
	fpm.initial_velocity_max = 4.2 * scale_mult
	fpm.gravity = Vector3(0.0, 2.4, 0.0)
	flame.process_material = fpm
	var fbm := BoxMesh.new()
	fbm.size = Vector3(0.32, 0.40, 0.32) * scale_mult
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.50, 0.12)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.36, 0.06)
	fmat.emission_energy_multiplier = 4.4
	fbm.material = fmat
	flame.draw_pass_1 = fbm
	root.add_child(flame)

	var smoke := GPUParticles3D.new()
	smoke.amount = clampi(int(round(14.0 * scale_mult)), 8, 30)
	smoke.lifetime = 1.35
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 30.0
	spm.initial_velocity_min = 1.6 * scale_mult
	spm.initial_velocity_max = 3.4 * scale_mult
	spm.gravity = Vector3(0.0, 1.9, 0.0)
	smoke.process_material = spm
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.46, 0.46, 0.46) * scale_mult
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.11, 0.11, 0.12, 0.62)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.roughness = 0.96
	sbm.material = smat
	smoke.draw_pass_1 = sbm
	root.add_child(smoke)

	var lgt := OmniLight3D.new()
	lgt.light_color = Color(1.0, 0.48, 0.12)
	lgt.light_energy = 2.6 * clampf(scale_mult, 0.8, 2.2)
	lgt.omni_range = 10.0 * clampf(scale_mult, 0.8, 2.4)
	lgt.shadow_enabled = false
	root.add_child(lgt)
	return root


static func spawn_wreckage_breakup(parent_node: Node, origin_xform: Transform3D, lin_vel: Vector3, hull_col: Color = Color(0.36, 0.34, 0.32), scale_mult: float = 1.0) -> Array[RigidBody3D]:
	# Spawns 8 physical tumbling wreckage chunks (hull plates, wings, engine nacelles)
	# with charred metallic outer faces + glowing ember undersides & attached fire/smoke plumes!
	var spawned: Array[RigidBody3D] = []
	if parent_node == null:
		return spawned

	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = hull_col.darkened(0.45)
	outer_mat.metallic = 0.62
	outer_mat.roughness = 0.68

	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.48, 0.10)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.36, 0.06)
	ember_mat.emission_energy_multiplier = 4.2

	var chunk_specs: Array[Dictionary] = [
		{"sz": Vector3(1.8, 0.32, 2.4), "off": Vector3(-1.4, 0.4, 0.0), "kind": "box"},
		{"sz": Vector3(1.8, 0.32, 2.4), "off": Vector3(1.4, 0.4, 0.0),  "kind": "box"},
		{"sz": Vector3(1.2, 0.55, 2.2), "off": Vector3(0.0, 0.5, -1.6), "kind": "box"},
		{"sz": Vector3(0.65, 0.65, 1.8),"off": Vector3(-0.9, 0.2, 1.8), "kind": "cyl"},
		{"sz": Vector3(0.65, 0.65, 1.8),"off": Vector3(0.9, 0.2, 1.8),  "kind": "cyl"},
		{"sz": Vector3(1.1, 0.26, 1.3), "off": Vector3(0.2, 0.9, 0.4),  "kind": "box"},
		{"sz": Vector3(0.85, 0.22, 1.1),"off": Vector3(-0.8, 0.7, -0.8),"kind": "box"},
		{"sz": Vector3(0.9, 0.40, 0.9), "off": Vector3(0.7, 0.6, 0.9),  "kind": "box"},
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_ticks_usec()) & 0x7fffffff

	for i in chunk_specs.size():
		var spec: Dictionary = chunk_specs[i]
		var sz: Vector3 = (spec["sz"] as Vector3) * scale_mult
		var rb := RigidBody3D.new()
		rb.name = "WreckChunk_%d" % i
		rb.top_level = true
		rb.collision_layer = 0
		rb.collision_mask = 1 << 0
		rb.mass = maxf(2.0, sz.x * sz.y * sz.z * 8.0)

		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		rb.add_child(cs)

		var mi := MeshInstance3D.new()
		if str(spec["kind"]) == "cyl":
			var cm := CylinderMesh.new()
			cm.top_radius = sz.x * 0.45
			cm.bottom_radius = sz.x * 0.50
			cm.height = sz.z
			cm.material = outer_mat
			mi.mesh = cm
			mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		else:
			var bm := BoxMesh.new()
			bm.size = sz
			bm.material = outer_mat
			mi.mesh = bm
		rb.add_child(mi)

		# Glowing molten inner fracture seam
		var seam := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(sz.x * 0.72, maxf(0.06, sz.y * 0.25), sz.z * 0.72)
		sbm.material = ember_mat
		seam.mesh = sbm
		seam.position = Vector3(0.0, -sz.y * 0.42, 0.0)
		rb.add_child(seam)

		parent_node.add_child(rb)
		var local_off: Vector3 = (spec["off"] as Vector3) * scale_mult
		rb.global_position = origin_xform * local_off
		rb.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4))

		var burst_dir: Vector3 = (local_off.normalized() + Vector3(0.0, rng.randf_range(0.55, 1.25), 0.0)).normalized()
		rb.linear_velocity = lin_vel * 0.35 + burst_dir * rng.randf_range(7.0, 15.5) * maxf(0.65, scale_mult * 0.85)
		rb.angular_velocity = Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5))

		if i < 3:
			attach_fire_plume(rb, Vector3(0.0, sz.y * 0.45, 0.0))

		spawned.append(rb)
		var tree: SceneTree = parent_node.get_tree()
		if tree != null:
			tree.create_timer(5.5).timeout.connect(func() -> void:
				if is_instance_valid(rb):
					rb.queue_free())
	return spawned

