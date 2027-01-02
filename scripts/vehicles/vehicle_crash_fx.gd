class_name VehicleCrashFX
extends RefCounted

# Shared explosive crash, fire plume, shockwave & pilot impact-damage helper
# for both SixDofShip starfighters/freighters and HoverVehicle repulsor speeders.

const MAX_ACTIVE_CHUNKS: int = 10
static var _puff_mat: StandardMaterial3D
static var _active_wreck_chunks: Array[RigidBody3D] = []
static var _cached_ember_mat: StandardMaterial3D
static var _cached_outer_mats: Dictionary = {}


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
	pm.color_ramp = _fade_ramp(Color(1.0, 0.62, 0.18), Color(1.0, 0.26, 0.04, 0.0))
	burst.draw_pass_1 = _puff_mesh(0.62 if is_cat else (0.4 if is_hard else 0.24))
	parent_node.add_child(burst)
	burst.global_position = hit_pos
	burst.emitting = true

	var tree: SceneTree = parent_node.get_tree()
	if tree != null:
		var burst_id: int = burst.get_instance_id()
		tree.create_timer(1.3 if is_cat else 0.85).timeout.connect(func() -> void:
			var b_obj: Object = instance_from_id(burst_id)
			if b_obj != null and is_instance_valid(b_obj):
				(b_obj as Node).queue_free())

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
			spm.scale_min = 0.7
			spm.scale_max = 1.3
			spm.color_ramp = _fade_ramp(Color(0.1, 0.09, 0.09, 0.75), Color(0.2, 0.18, 0.17, 0.0))
			smoke.draw_pass_1 = _puff_mesh(2.4)
			parent_node.add_child(smoke)
			smoke.global_position = hit_pos
			smoke.emitting = true
			if tree != null:
				var smoke_id: int = smoke.get_instance_id()
				tree.create_timer(2.1).timeout.connect(func() -> void:
					var s_obj: Object = instance_from_id(smoke_id)
					if s_obj != null and is_instance_valid(s_obj):
						(s_obj as Node).queue_free())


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
	fpm.color_ramp = _fade_ramp(Color(1.0, 0.58, 0.16, 0.8), Color(0.85, 0.18, 0.04, 0.0))
	flame.draw_pass_1 = _puff_mesh(0.8)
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
	spm.scale_min = 0.7
	spm.scale_max = 1.3
	spm.color_ramp = _fade_ramp(Color(0.1, 0.09, 0.09, 0.75), Color(0.2, 0.18, 0.17, 0.0))
	smoke.draw_pass_1 = _puff_mesh(1.3)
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
	fpm.color_ramp = _fade_ramp(Color(1.0, 0.58, 0.16, 0.8), Color(0.85, 0.18, 0.04, 0.0))
	flame.draw_pass_1 = _puff_mesh(0.95 * scale_mult)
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
	spm.scale_min = 0.7
	spm.scale_max = 1.3
	spm.color_ramp = _fade_ramp(Color(0.1, 0.09, 0.09, 0.75), Color(0.2, 0.18, 0.17, 0.0))
	smoke.draw_pass_1 = _puff_mesh(1.7 * scale_mult)
	root.add_child(smoke)

	var lgt := OmniLight3D.new()
	lgt.light_color = Color(1.0, 0.48, 0.12)
	lgt.light_energy = 2.6 * clampf(scale_mult, 0.8, 2.2)
	lgt.omni_range = 10.0 * clampf(scale_mult, 0.8, 2.4)
	lgt.shadow_enabled = false
	root.add_child(lgt)
	return root


# Soft round billboard; the particle's own colour tints it
# A trail of dark smoke that stays behind in the air. secs is how long a puff hangs there.
static func attach_smoke(target: Node3D, local_offset: Vector3, scale_mult: float = 1.0, secs: float = 2.4) -> Node3D:
	var smoke := GPUParticles3D.new()
	smoke.name = "DamageSmoke"
	smoke.position = local_offset
	smoke.amount = 90
	smoke.fixed_fps = 60  # keeps the trail closed behind a fast ship
	smoke.lifetime = secs
	smoke.visibility_aabb = AABB(Vector3.ONE * -120.0, Vector3.ONE * 240.0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 16.0
	pm.initial_velocity_min = 1.2 * scale_mult
	pm.initial_velocity_max = 2.2 * scale_mult
	pm.gravity = Vector3(0.4, 0.5, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0.0, 0.6))
	grow.add_point(Vector2(1.0, 3.0))
	pm.scale_curve = CurveTexture.new()
	(pm.scale_curve as CurveTexture).curve = grow
	pm.color_ramp = _fade_ramp(Color(0.09, 0.08, 0.08, 0.8), Color(0.22, 0.2, 0.19, 0.0))
	smoke.process_material = pm
	smoke.draw_pass_1 = _puff_mesh(1.5 * scale_mult)
	target.add_child(smoke)
	return smoke


static func _puff_mesh(size: float) -> QuadMesh:
	if _puff_mat == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_puff_mat = StandardMaterial3D.new()
		_puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mat.vertex_color_use_as_albedo = true
		_puff_mat.albedo_texture = tex
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Never fill the screen when the camera stands in the smoke
		_puff_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		_puff_mat.distance_fade_min_distance = 2.0
		_puff_mat.distance_fade_max_distance = 9.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = _puff_mat
	return quad


static func _fade_ramp(from: Color, to: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var ramp := GradientTexture1D.new()
	ramp.gradient = g
	return ramp


static func _prune_wreck_pool() -> void:
	for i in range(_active_wreck_chunks.size() - 1, -1, -1):
		if not is_instance_valid(_active_wreck_chunks[i]):
			_active_wreck_chunks.remove_at(i)
	while _active_wreck_chunks.size() >= MAX_ACTIVE_CHUNKS:
		var old_rb: RigidBody3D = _active_wreck_chunks.pop_front()
		if is_instance_valid(old_rb):
			old_rb.queue_free()


static func spawn_wreckage_breakup(parent_node: Node, origin_xform: Transform3D, lin_vel: Vector3, hull_col: Color = Color(0.36, 0.34, 0.32), scale_mult: float = 1.0) -> Array[RigidBody3D]:
	# Spawns 5 lightweight physical tumbling wreckage chunks with cached materials,
	# zero per-chunk OmniLight3Ds, and VisibleOnScreenNotifier3D auto-cleanup once off-screen!
	var spawned: Array[RigidBody3D] = []
	if parent_node == null:
		return spawned

	_prune_wreck_pool()
	var ckey: String = hull_col.to_html(false)
	var outer_mat: StandardMaterial3D = _cached_outer_mats.get(ckey, null)
	if outer_mat == null:
		outer_mat = StandardMaterial3D.new()
		outer_mat.albedo_color = hull_col.darkened(0.45)
		outer_mat.metallic = 0.62
		outer_mat.roughness = 0.68
		_cached_outer_mats[ckey] = outer_mat

	if _cached_ember_mat == null:
		_cached_ember_mat = StandardMaterial3D.new()
		_cached_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_cached_ember_mat.albedo_color = Color(1.0, 0.48, 0.10)
		_cached_ember_mat.emission_enabled = true
		_cached_ember_mat.emission = Color(1.0, 0.36, 0.06)
		_cached_ember_mat.emission_energy_multiplier = 3.8

	var chunk_specs: Array[Dictionary] = [
		{"sz": Vector3(1.8, 0.32, 2.4), "off": Vector3(-1.4, 0.4, 0.0), "kind": "box"},
		{"sz": Vector3(1.8, 0.32, 2.4), "off": Vector3(1.4, 0.4, 0.0),  "kind": "box"},
		{"sz": Vector3(1.2, 0.55, 2.2), "off": Vector3(0.0, 0.5, -1.6), "kind": "box"},
		{"sz": Vector3(0.65, 0.65, 1.8),"off": Vector3(-0.9, 0.2, 1.8), "kind": "cyl"},
		{"sz": Vector3(0.95, 0.36, 1.1),"off": Vector3(0.7, 0.6, 0.9),  "kind": "box"},
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_ticks_usec()) & 0x7fffffff
	var tree: SceneTree = parent_node.get_tree()

	for i in chunk_specs.size():
		if _active_wreck_chunks.size() >= MAX_ACTIVE_CHUNKS:
			var oldest: RigidBody3D = _active_wreck_chunks.pop_front()
			if is_instance_valid(oldest):
				oldest.queue_free()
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
			cm.radial_segments = 8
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
		sbm.material = _cached_ember_mat
		seam.mesh = sbm
		seam.position = Vector3(0.0, -sz.y * 0.42, 0.0)
		rb.add_child(seam)

		var notifier := VisibleOnScreenNotifier3D.new()
		notifier.name = "WreckScreenNotifier"
		notifier.aabb = AABB(-sz, sz * 2.0)
		rb.add_child(notifier)

		parent_node.add_child(rb)
		var local_off: Vector3 = (spec["off"] as Vector3) * scale_mult
		rb.global_position = origin_xform * local_off
		rb.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, TAU), rng.randf_range(-0.4, 0.4))

		var burst_dir: Vector3 = (local_off.normalized() + Vector3(0.0, rng.randf_range(0.55, 1.25), 0.0)).normalized()
		rb.linear_velocity = lin_vel * 0.35 + burst_dir * rng.randf_range(7.0, 15.5) * maxf(0.65, scale_mult * 0.85)
		rb.angular_velocity = Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5))

		# Only attach a single lightweight ember/flame emitter (NO OmniLight3D!) on chunk 0
		if i == 0:
			var flame := GPUParticles3D.new()
			flame.amount = 10
			flame.lifetime = 0.48
			var fpm := ParticleProcessMaterial.new()
			fpm.direction = Vector3(0.0, 1.0, 0.0)
			fpm.spread = 28.0
			fpm.initial_velocity_min = 1.6
			fpm.initial_velocity_max = 3.2
			fpm.gravity = Vector3(0.0, 1.4, 0.0)
			flame.process_material = fpm
			fpm.color_ramp = _fade_ramp(Color(1.0, 0.58, 0.16, 0.8), Color(0.85, 0.18, 0.04, 0.0))
			flame.draw_pass_1 = _puff_mesh(0.5 * clampf(scale_mult, 0.7, 1.5))
			flame.position = Vector3(0.0, sz.y * 0.45, 0.0)
			rb.add_child(flame)

		CurvedWorldHelper.apply_recursive(rb)
		_active_wreck_chunks.append(rb)
		spawned.append(rb)
		if tree != null:
			var rb_id: int = rb.get_instance_id()
			var n_id: int = notifier.get_instance_id()
			# After short initial blast grace, immediately cull chunks that leave the camera frustum!
			tree.create_timer(0.75).timeout.connect(func() -> void:
				var rb_obj: Object = instance_from_id(rb_id)
				if rb_obj == null or not is_instance_valid(rb_obj):
					return
				var n_obj: Object = instance_from_id(n_id)
				if n_obj != null and is_instance_valid(n_obj):
					var vn := n_obj as VisibleOnScreenNotifier3D
					if not vn.is_on_screen():
						(rb_obj as Node).queue_free()
					else:
						vn.screen_exited.connect(func() -> void:
							var rb_exit: Object = instance_from_id(rb_id)
							if rb_exit != null and is_instance_valid(rb_exit):
								(rb_exit as Node).queue_free()))
			# Hard cap lifetime even if staring straight at debris
			tree.create_timer(3.2).timeout.connect(func() -> void:
				var rb_cap: Object = instance_from_id(rb_id)
				if rb_cap != null and is_instance_valid(rb_cap):
					(rb_cap as Node).queue_free())
	return spawned

