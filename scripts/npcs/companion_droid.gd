class_name CompanionDroid
extends Node3D

# Hovering companion droid (custom sculpted M3 droid ArrayMesh OR sleek procedural BD-7).
# Scans nearby ResourceNodes / SalvageCrates and fires light defense stun bolts at enemies!

@export var scan_range: float = 16.0
@export var defense_range: float = 15.0
@export var fire_cooldown: float = 2.4

var _owner_hero: Node3D
var _visual_root: Node3D
var _fire_timer: float = 1.2
var _scan_timer: float = 3.0
var _bob_clock: float = 0.0
var _scan_ring: MeshInstance3D


func setup(hero: Node3D, custom_bp_dict: Dictionary = {}) -> void:
	_owner_hero = hero
	if _visual_root != null:
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	add_child(_visual_root)

	if not custom_bp_dict.is_empty():
		var bp := VoxelBlueprintData.from_dict(custom_bp_dict)
		var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
		var solved: Dictionary = CoreGraphSolver.solve(bp)
		scan_range = maxf(14.0, float(solved.get("droid_scan_range", 18.0)))
		var mi := MeshInstance3D.new()
		mi.name = "CustomDroidMesh"
		mi.mesh = mres["mesh"]
		mi.scale = Vector3(1.15, 1.15, 1.15)
		_visual_root.add_child(mi)
	else:
		_build_default_bd_unit()

	_scan_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.35
	tm.outer_radius = 0.42
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.28, 0.86, 1.0, 0.0)
	tm.material = rmat
	_scan_ring.mesh = tm
	_scan_ring.visible = false
	add_child(_scan_ring)

	if hero != null:
		global_position = hero.global_position + hero.global_basis * Vector3(1.15, 1.35, 0.85)


func _build_default_bd_unit() -> void:
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.84, 0.81, 0.75)
	white_mat.metallic = 0.25
	white_mat.roughness = 0.42
	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.86, 0.46, 0.18)
	accent_mat.roughness = 0.48
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.28, 0.88, 1.0)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.20, 0.26)
	bm.material = white_mat
	body.mesh = bm
	_visual_root.add_child(body)

	var head := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.38, 0.16, 0.22)
	hm.material = accent_mat
	head.mesh = hm
	head.position = Vector3(0.0, 0.18, -0.02)
	_visual_root.add_child(head)

	var eye := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.048
	em.height = 0.096
	em.material = eye_mat
	eye.mesh = em
	eye.position = Vector3(0.10, 0.18, -0.13)
	_visual_root.add_child(eye)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, -0.15, 0.0)
	glow.light_color = Color(0.28, 0.86, 1.0)
	glow.light_energy = 0.8
	glow.omni_range = 3.2
	glow.shadow_enabled = false
	_visual_root.add_child(glow)


func _physics_process(delta: float) -> void:
	if _owner_hero == null or not is_instance_valid(_owner_hero):
		return
	visible = _owner_hero.visible
	if not visible:
		return

	_bob_clock += delta
	var target_pos: Vector3 = _owner_hero.global_position + _owner_hero.global_basis * Vector3(1.15, 1.42 + sin(_bob_clock * 3.0) * 0.10, 0.85)
	global_position = global_position.lerp(target_pos, 1.0 - exp(-6.5 * delta))
	rotation.y = lerp_angle(rotation.y, _owner_hero.rotation.y, 1.0 - exp(-5.0 * delta))

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 5.5
		_pulse_scan_nearby()

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		var enemy := _find_nearest_enemy()
		if enemy != null:
			_fire_timer = fire_cooldown
			_shoot_defense_bolt(enemy)


func _pulse_scan_nearby() -> void:
	var found: int = 0
	for n in get_tree().get_nodes_in_group("resource_nodes"):
		var rn := n as Node3D
		if rn != null and rn.visible and rn.global_position.distance_to(global_position) <= scan_range:
			found += 1
	if found > 0 and _scan_ring != null:
		_scan_ring.visible = true
		_scan_ring.scale = Vector3.ONE
		var mat := (_scan_ring.mesh as TorusMesh).material as StandardMaterial3D
		mat.albedo_color.a = 0.65
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_scan_ring, "scale", Vector3(6.0, 1.0, 6.0), 0.55)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.55)
		tw.chain().tween_callback(func() -> void:
			if is_instance_valid(_scan_ring):
				_scan_ring.visible = false)


func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d: float = defense_range
	for n in get_tree().get_nodes_in_group("force_pushable"):
		var npc := n as Node3D
		if npc == null or not (npc is CollisionObject3D):
			continue
		if ((npc as CollisionObject3D).collision_layer & (1 << 3)) == 0:
			continue
		var d: float = npc.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = npc
	return best


func _shoot_defense_bolt(enemy: Node3D) -> void:
	var origin: Vector3 = global_position + Vector3(0.0, 0.14, 0.0)
	var dir: Vector3 = ((enemy.global_position + Vector3(0.0, 1.25, 0.0)) - origin).normalized()
	var bolt := BlasterBolt.new()
	bolt.is_stun = true
	var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent_n.add_child(bolt)
	bolt.setup(origin, dir, false, 12.0, _owner_hero, 38.0)
	AudioDirector.play_sfx_3d("blaster_fire", origin, -10.0, 0.08, 22.0)
