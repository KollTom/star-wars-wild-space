class_name CompanionDroid
extends Node3D

# Hovering companion droid using AAA PBR GLB models (droid_astromech.glb / droid_gonk.glb)
# or custom sculpted M3 droid ArrayMesh, marked no_curve so Blender PBR textures stay identical to Studio!
# Hold [5] (droid_command) while damaging any target to order the droid to flank & fight it!

@export var scan_range: float = 16.0
@export var defense_range: float = 38.0
@export var fire_cooldown: float = 0.72

var _owner_hero: Node3D
var _visual_root: Node3D
var _assigned_target: Node3D = null
var _fire_timer: float = 0.6
var _scan_timer: float = 3.0
var _bob_clock: float = 0.0
var _scan_ring: MeshInstance3D


const ENABLED: bool = false  # switched off for now, true brings companion droids back


func _ready() -> void:
	if GameEvents != null and not GameEvents.player_damaged_target.is_connected(_on_player_damaged_target):
		GameEvents.player_damaged_target.connect(_on_player_damaged_target)


func setup(hero: Node3D, custom_bp_dict: Dictionary = {}, template_id: String = "bd7_unit") -> void:
	if not is_in_group("companion_droids"):
		add_to_group("companion_droids")
	_owner_hero = hero
	if _visual_root != null:
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	_visual_root.name = "DroidVisualRoot"
	_visual_root.set_meta("no_curve", true)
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
		mi.set_meta("no_curve", true)
		_visual_root.add_child(mi)
	else:
		_build_default_glb_droid(template_id)

	_scan_ring = MeshInstance3D.new()
	_scan_ring.set_meta("no_curve", true)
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
		global_position = hero.global_position + hero.global_basis * Vector3(1.15, 1.15, 0.85)


func _build_default_glb_droid(template_id: String) -> void:
	var mpath: String = "res://assets/models/characters/droid_gonk.glb" if template_id == "gonk_unit" else "res://assets/models/characters/droid_astromech.glb"
	if ResourceLoader.exists(mpath):
		var ps := load(mpath) as PackedScene
		if ps != null:
			var inst := ps.instantiate() as Node3D
			inst.name = "GLB_CompanionDroid"
			inst.scale = Vector3(0.68, 0.68, 0.68)
			inst.set_meta("no_curve", true)
			for child in inst.find_children("*", "GeometryInstance3D", true, false):
				child.set_meta("no_curve", true)
			_visual_root.add_child(inst)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 0.12, 0.0)
	glow.light_color = Color(0.28, 0.86, 1.0)
	glow.light_energy = 0.9
	glow.omni_range = 3.6
	glow.shadow_enabled = false
	_visual_root.add_child(glow)


func _on_player_damaged_target(target_node: Node3D, _amount: int) -> void:
	if target_node == null or not is_instance_valid(target_node) or target_node == _owner_hero:
		return
	if Input.is_action_pressed("droid_command"):
		assign_combat_target(target_node)


func assign_combat_target(target_node: Node3D) -> void:
	if target_node == null or not is_instance_valid(target_node) or target_node == _owner_hero:
		return
	_assigned_target = target_node
	_fire_timer = 0.18
	_ping_ring(Color(1.0, 0.68, 0.24, 0.85))
	AudioDirector.play_sfx_3d("torpedo_lock", global_position, -8.0, 0.08, 18.0)
	GameEvents.toast_message.emit("Droid engaging target!")


func get_assigned_target() -> Node3D:
	return _assigned_target


func _ping_ring(col: Color) -> void:
	if _scan_ring == null:
		return
	_scan_ring.visible = true
	_scan_ring.scale = Vector3.ONE
	var mat := (_scan_ring.mesh as TorusMesh).material as StandardMaterial3D
	mat.albedo_color = col
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_scan_ring, "scale", Vector3(5.5, 1.0, 5.5), 0.45)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(_scan_ring):
			_scan_ring.visible = false)


func _is_target_alive(t: Node3D) -> bool:
	if t == null or not is_instance_valid(t) or not t.visible:
		return false
	var hc := t.get_node_or_null("HealthComponent") as HealthComponent
	if hc != null and hc.is_dead:
		return false
	if t.get("is_dead") == true:
		return false
	return true


func _physics_process(delta: float) -> void:
	if _owner_hero == null or not is_instance_valid(_owner_hero):
		return
	visible = _owner_hero.visible
	if not visible:
		return

	_bob_clock += delta
	if _assigned_target != null:
		if not _is_target_alive(_assigned_target) or _owner_hero.global_position.distance_to(_assigned_target.global_position) > defense_range:
			_assigned_target = null

	var desired_pos: Vector3
	if _assigned_target != null:
		# Actively orbit & flank the designated target!
		var orbit_a: float = _bob_clock * 1.45
		desired_pos = _assigned_target.global_position + Vector3(cos(orbit_a) * 3.4, 1.35 + sin(_bob_clock * 3.2) * 0.16, sin(orbit_a) * 3.4)
		global_position = global_position.lerp(desired_pos, 1.0 - exp(-5.0 * delta))
		var look_dir: Vector3 = _assigned_target.global_position - global_position
		look_dir.y = 0.0
		if look_dir.length_squared() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(-look_dir.x, -look_dir.z), 1.0 - exp(-8.0 * delta))
	else:
		desired_pos = _owner_hero.global_position + _owner_hero.global_basis * Vector3(1.15, 0.92 + sin(_bob_clock * 3.0) * 0.10, 0.85)
		global_position = global_position.lerp(desired_pos, 1.0 - exp(-6.5 * delta))
		rotation.y = lerp_angle(rotation.y, _owner_hero.rotation.y, 1.0 - exp(-5.0 * delta))

	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 5.5
		_pulse_scan_nearby()

	_fire_timer -= delta
	if _fire_timer <= 0.0 and _assigned_target != null:
		_fire_timer = fire_cooldown
		_shoot_defense_bolt(_assigned_target)


func _pulse_scan_nearby() -> void:
	var found: int = 0
	for n in get_tree().get_nodes_in_group("resource_nodes"):
		var rn := n as Node3D
		if rn != null and rn.visible and rn.global_position.distance_to(global_position) <= scan_range:
			found += 1
	if found > 0:
		_ping_ring(Color(0.28, 0.86, 1.0, 0.65))


func _shoot_defense_bolt(enemy: Node3D) -> void:
	var origin: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
	var dir: Vector3 = ((enemy.global_position + Vector3(0.0, 1.15, 0.0)) - origin).normalized()
	var bolt := BlasterBolt.new()
	bolt.is_stun = true
	var parent_n: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	parent_n.add_child(bolt)
	bolt.setup(origin, dir, false, 16.0, self, 42.0)
	AudioDirector.play_sfx_3d("blaster_fire", origin, -9.0, 0.08, 22.0)
