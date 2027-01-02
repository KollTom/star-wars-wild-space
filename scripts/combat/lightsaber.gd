class_name Lightsaber
extends Node3D

# Stylized lightsaber assembly: Blender-exported hilt, core-white plasma blade shader,
# pulsing OmniLight3D, dynamic SaberTrail3D ribbon, swept blade hit detection, and hum/sparks.
# Local axis: +Y runs from pommel -> emitter (+0.16) -> blade tip (+1.18).

signal hit_target(target: Node, hit_pos: Vector3, is_crit: bool)

@export var blade_color: Color = Color(0.08, 0.58, 1.0):
	set(value):
		blade_color = value
		_tint_crystal()
@export var blade_length: float = 1.06
@export var is_first_person: bool = false

var ignited: bool = false
var _ignite_progress: float = 0.0
var _ignite_tween: Tween
var _swing_active: bool = false
var _swing_damage: float = 34.0
var _swing_is_heavy: bool = false
var _hit_ids: Dictionary[int, bool] = {}
var _prev_tip_pos: Vector3 = Vector3.ZERO
var _owner_body: Node3D
var _hulls: Array[Node3D] = []  # ships and speeders this swing can reach
var _last_blade: Array = []  # [emitter, tip, eye] a tick ago
var _burning: Array = []  # [SaberCuts, mesh, point] the blade is in
var _struck: bool = false  # this swing has already counted as a hit on a hull
var _spark_t: float = 0.0

var hilt_node: Node3D
var blade_mesh: MeshInstance3D
var blade_halo: MeshInstance3D
var blade_mat: ShaderMaterial
var glow_light: OmniLight3D
var trail: SaberTrail3D
var hum_player: AudioStreamPlayer3D
var sparks: GPUParticles3D
var emitter_marker: Marker3D
var tip_marker: Marker3D


func _ready() -> void:
	_build_components()
	set_ignited(false, true)


func set_owner_body(body: Node3D) -> void:
	_owner_body = body


func _build_components() -> void:
	var hilt_scene := load("res://assets/models/weapons/lightsaber_hilt.glb") as PackedScene
	if hilt_scene != null:
		hilt_node = hilt_scene.instantiate() as Node3D
		add_child(hilt_node)
		# Note: Blender hilt emitter points along +Y; glTF export_yup rotates Blender +Y -> Godot -Z!
		# Rotate +90° around X so Godot -Z aligns cleanly with local +Y (pointing up out of palm).
		hilt_node.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_tint_crystal()

	emitter_marker = Marker3D.new()
	emitter_marker.position = Vector3(0.0, 0.16, 0.0)
	add_child(emitter_marker)

	tip_marker = Marker3D.new()
	tip_marker.position = Vector3(0.0, 0.16 + blade_length, 0.0)
	add_child(tip_marker)

	# Tapered plasma blade mesh (UV.y = 0 at emitter -> 1 at tip)
	var cyl := CylinderMesh.new()
	cyl.bottom_radius = 0.025
	cyl.top_radius = 0.015
	cyl.height = blade_length
	cyl.radial_segments = 12
	cyl.rings = 4
	blade_mesh = MeshInstance3D.new()
	blade_mesh.mesh = cyl
	blade_mesh.position = Vector3(0.0, 0.16 + blade_length * 0.5, 0.0)
	blade_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := load("res://assets/shaders/lightsaber_blade.gdshader") as Shader
	blade_mat = ShaderMaterial.new()
	blade_mat.shader = shader
	blade_mat.set_shader_parameter("blade_color", Vector3(blade_color.r, blade_color.g, blade_color.b))
	blade_mat.set_shader_parameter("core_color", Vector3(1.0, 1.0, 1.0))
	blade_mat.set_shader_parameter("ignite_progress", 0.0)
	blade_mesh.material_override = blade_mat
	add_child(blade_mesh)

	# Outer soft plasma aura halo so the kyber blue glow pops on both Forward+ and Compatibility!
	var hcyl := CylinderMesh.new()
	hcyl.bottom_radius = 0.044 if is_first_person else 0.068
	hcyl.top_radius = 0.032 if is_first_person else 0.052
	hcyl.height = blade_length + 0.04
	hcyl.radial_segments = 12
	blade_halo = MeshInstance3D.new()
	blade_halo.mesh = hcyl
	blade_halo.position = Vector3(0.0, 0.16 + blade_length * 0.5, 0.0)
	blade_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hmat := StandardMaterial3D.new()
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hmat.albedo_color = Color(blade_color.r, blade_color.g, blade_color.b, 0.42)
	hmat.emission_enabled = true
	hmat.emission = blade_color
	hmat.emission_energy_multiplier = 2.6
	blade_halo.material_override = hmat
	add_child(blade_halo)

	glow_light = OmniLight3D.new()
	glow_light.position = Vector3(0.0, 0.16 + blade_length * 0.45, 0.0)
	glow_light.light_color = blade_color
	glow_light.light_energy = 0.0
	glow_light.omni_range = 4.6
	glow_light.omni_attenuation = 1.6
	glow_light.distance_fade_enabled = true
	glow_light.distance_fade_begin = 18.0
	glow_light.distance_fade_length = 8.0
	glow_light.shadow_enabled = false
	add_child(glow_light)

	trail = SaberTrail3D.new()
	trail.trail_color = blade_color
	add_child(trail)

	hum_player = AudioStreamPlayer3D.new()
	hum_player.bus = &"SFX"
	hum_player.volume_db = -10.0
	hum_player.max_distance = 18.0
	hum_player.unit_size = 3.0
	hum_player.stream = AudioDirector.get_stream("saber_hum_loop")
	add_child(hum_player)

	# Clash / Deflect spark burst particles
	sparks = GPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 0.96
	sparks.amount = 24
	sparks.lifetime = 0.34
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 11.0
	pm.gravity = Vector3(0, -14.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.color = Color(1.0, 0.85, 0.42)
	sparks.process_material = pm
	var spark_quad := BoxMesh.new()
	spark_quad.size = Vector3(0.025, 0.025, 0.09)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.90, 0.50)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.78, 0.32)
	sm.emission_energy_multiplier = 4.5
	spark_quad.material = sm
	sparks.draw_pass_1 = spark_quad
	add_child(sparks)


# The crystal in the hilt's window has the colour of the blade
func _tint_crystal() -> void:
	if hilt_node == null:
		return
	for mi: MeshInstance3D in hilt_node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var crystal := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if crystal != null and crystal.resource_name == "GunCyan":
				crystal = crystal.duplicate() as StandardMaterial3D
				crystal.albedo_color = blade_color.darkened(0.9)
				crystal.emission = blade_color
				mi.set_surface_override_material(i, crystal)


func set_visual_layer(mask: int) -> void:
	for node in find_children("*", "VisualInstance3D", true, false):
		var vi := node as VisualInstance3D
		if vi == trail:
			continue
		vi.layers = mask
	if trail != null:
		trail.layers = mask


func set_ignited(state: bool, instant: bool = false) -> void:
	if ignited == state and not instant:
		return
	ignited = state
	if _ignite_tween != null:
		_ignite_tween.kill()
	var target: float = 1.0 if state else 0.0
	if instant:
		_apply_ignite(target)
		if hum_player != null:
			if state and not hum_player.playing and hum_player.stream != null and not is_first_person:
				hum_player.play()
			elif not state:
				hum_player.stop()
		return

	if not is_first_person:
		AudioDirector.play_sfx("saber_ignite" if state else "saber_retract", -2.0, 0.03)
	if state and hum_player != null and hum_player.stream != null and not is_first_person:
		hum_player.play()
	_ignite_tween = create_tween()
	_ignite_tween.tween_method(_apply_ignite, _ignite_progress, target, 0.19 if state else 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if state else Tween.EASE_IN)
	if not state and hum_player != null:
		_ignite_tween.tween_callback(hum_player.stop)


func _apply_ignite(val: float) -> void:
	_ignite_progress = clampf(val, 0.0, 1.0)
	if blade_mat != null:
		blade_mat.set_shader_parameter("ignite_progress", _ignite_progress)
	if blade_mesh != null:
		blade_mesh.visible = _ignite_progress > 0.005
		# Keep UV.y mapping correct while scaling from emitter base
		blade_mesh.scale = Vector3(1.0, maxf(0.01, _ignite_progress), 1.0)
		blade_mesh.position = Vector3(0.0, 0.16 + blade_length * 0.5 * _ignite_progress, 0.0)
	if blade_halo != null:
		blade_halo.visible = _ignite_progress > 0.005
		blade_halo.scale = Vector3(1.0, maxf(0.01, _ignite_progress), 1.0)
		blade_halo.position = Vector3(0.0, 0.16 + blade_length * 0.5 * _ignite_progress, 0.0)
	if glow_light != null:
		glow_light.light_energy = 2.6 * _ignite_progress
	if trail != null and _ignite_progress < 0.1:
		trail.clear_trail()


func begin_swing(damage: float, is_heavy: bool = false) -> void:
	if not ignited:
		set_ignited(true)
	_swing_active = true
	_swing_damage = damage
	_swing_is_heavy = is_heavy
	_hit_ids.clear()
	_stop_burning()
	_last_blade = []
	_struck = false
	_hulls.clear()
	if _owner_body != null and _owner_body.is_in_group("player"):
		_hulls = SaberCuts.near(_owner_body.global_position, get_tree())
	if trail != null:
		trail.emitting = true


func end_swing() -> void:
	_swing_active = false
	_stop_burning()
	if trail != null:
		trail.emitting = false


func trigger_deflect_flash(world_pos: Vector3, is_perfect: bool) -> void:
	if sparks != null:
		sparks.global_position = world_pos
		sparks.amount = 34 if is_perfect else 18
		sparks.restart()
	if trail != null:
		trail.emitting = true
		trail.sample_blade(emitter_marker.global_position, tip_marker.global_position)
		get_tree().create_timer(0.14).timeout.connect(func() -> void:
			if is_instance_valid(self) and not _swing_active and trail != null:
				trail.emitting = false)


func _process(delta: float) -> void:
	if not ignited or emitter_marker == null or tip_marker == null:
		return
	var base_p: Vector3 = emitter_marker.global_position
	var tip_p: Vector3 = tip_marker.global_position
	var tip_speed: float = tip_p.distance_to(_prev_tip_pos) / maxf(delta, 0.001)
	_prev_tip_pos = tip_p

	if hum_player != null and hum_player.playing and not is_first_person:
		hum_player.pitch_scale = clampf(0.98 + tip_speed * 0.025, 0.94, 1.38)
	if glow_light != null:
		glow_light.light_energy = (1.75 + 0.22 * sin(Time.get_ticks_msec() * 0.022)) * _ignite_progress
	if trail != null and (_swing_active or tip_speed > 3.2):
		trail.emitting = true
		trail.sample_blade(base_p, tip_p)


const HULL_REACH: float = 2.6  # from the eyes
const BLADE_STEPS: int = 5  # a swing moves half a metre in a tick, the burnt line has to follow the hull in between


# Draws the burnt line on a hull where the blade that is seen touches it. Where it ends just before the hull, the line is
# right behind its tip, as seen by the player.
func _burn_hulls(delta: float) -> void:
	var rig: Node3D = _owner_body.get("fp_rig")
	var seen: Lightsaber = rig.saber if rig != null and _owner_body.get("is_first_person") else self
	var eye: Vector3 = _owner_body.call("get_eye_position")
	var blade: Array = [seen.emitter_marker.global_position, seen.tip_marker.global_position, eye]
	if _last_blade.is_empty():
		_last_blade = blade
	_spark_t -= delta
	for i in range(1, BLADE_STEPS + 1):
		var b: Array = range(3).map(func(k: int) -> Vector3: return (_last_blade[k] as Vector3).lerp(blade[k], float(i) / BLADE_STEPS))
		var hit: Array = SaberCuts.touch(_hulls, b[0], b[1])
		if hit.is_empty():
			hit = SaberCuts.touch(_hulls, b[2], b[2] + ((b[1] as Vector3) - b[2]).normalized() * HULL_REACH)
		if hit.is_empty():
			_stop_burning()
			continue
		if not _struck:
			_struck = true
			AudioDirector.play_sfx("saber_clash_hit", -3.0, 0.08, 0.8)
			GameEvents.request_shake.emit(0.3 if _swing_is_heavy else 0.16)
			if not SaberCuts.is_safe(hit[0]):
				SaberCuts.of(hit[0]).strike(hit[2], _swing_is_heavy, not _from_outside(hit[0]))
		if _spark_t <= 0.0:
			_spark_t = 0.07
			seen.sparks.global_position = hit[2]
			seen.sparks.restart()
		if SaberCuts.is_safe(hit[0]) or not is_instance_valid(hit[1]) or not (hit[1] as Node3D).is_visible_in_tree():
			_stop_burning()
			continue
		var cuts: SaberCuts = SaberCuts.of(hit[0])
		if not _burning.is_empty() and (_burning[0] != cuts or _burning[1] != hit[1] or (_burning[2] as Vector3).distance_to(hit[2]) > 0.8):
			_stop_burning()
		_burning = [cuts, hit[1], hit[2]]
		cuts.burn(hit[1], hit[2], hit[3])
	_last_blade = blade


# From inside a ship, or while it flies, the blade only leaves marks
func _from_outside(hull: Node3D) -> bool:
	var w: Node = FightSync.now.world if FightSync.now != null else null
	return not hull is SixDofShip or (hull.is_landed and not (w != null and w._hero_aboard_ship and w._boarded_ship == hull))


func _stop_burning() -> void:
	if not _burning.is_empty() and is_instance_valid(_burning[0]):
		_burning[0].lift()
	_burning = []


func _physics_process(delta: float) -> void:
	if not _swing_active or not ignited or _owner_body == null:
		return
	if not _hulls.is_empty():
		_burn_hulls(delta)
	# Swept segment check along blade base -> tip (plus generous melee arc ray ahead)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(emitter_marker.global_position, tip_marker.global_position)
	q.collision_mask = 1 << 3  # layer 4: enemy
	q.exclude = [_owner_body.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		# Backup swept chest-height reach check so fast animations never whiff in close quarters
		var forward: Vector3 = -_owner_body.global_basis.z
		var origin: Vector3 = _owner_body.global_position + Vector3(0, 1.25, 0)
		var q2 := PhysicsRayQueryParameters3D.create(origin, origin + forward * 2.35)
		q2.collision_mask = 1 << 3
		q2.exclude = [_owner_body.get_rid()]
		hit = space.intersect_ray(q2)
	if not hit.is_empty():
		var col := hit["collider"] as Node
		if col == null:
			return
		var id: int = col.get_instance_id()
		if _hit_ids.has(id):
			return
		_hit_ids[id] = true
		if col is HoverVehicle or col is SixDofShip:
			return  # see _burn_hulls
		var hpos: Vector3 = hit["position"]
		trigger_deflect_flash(hpos, _swing_is_heavy)
		hit_target.emit(col, hpos, _swing_is_heavy)
		var hc := col.get_node_or_null("HealthComponent") as HealthComponent
		if hc != null:
			hc.take_damage(_swing_damage, _swing_is_heavy, hpos, "lightsaber")
			if col is Node3D and _owner_body != null and _owner_body.is_in_group("player"):
				GameEvents.player_damaged_target.emit(col as Node3D, int(round(_swing_damage)))
		elif col.has_method("apply_damage"):
			col.call("apply_damage", _swing_damage, hpos)
			if col is Node3D and _owner_body != null and _owner_body.is_in_group("player"):
				GameEvents.player_damaged_target.emit(col as Node3D, int(round(_swing_damage)))
		if col.has_method("apply_combat_knockback"):
			var kb_dir: Vector3 = (col.global_position - _owner_body.global_position).normalized()
			kb_dir.y = 0.18
			col.call("apply_combat_knockback", kb_dir * (9.5 if _swing_is_heavy else 5.2))
		AudioDirector.play_sfx("saber_clash_hit", -1.0, 0.08)
		HitStopManager.hit_stop(0.055 if _swing_is_heavy else 0.038)
		GameEvents.request_shake.emit(0.42 if _swing_is_heavy else 0.24)
		GameEvents.hit_confirmed.emit(_swing_is_heavy)
