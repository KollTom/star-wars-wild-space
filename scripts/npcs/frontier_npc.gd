class_name FrontierNPC
extends CharacterBody3D

# Living Mos Vespera NPCs & combat targets:
#   CITIZEN_PATROL, CANTINA_PATRON, GONK_DROID, RAIDER_ENEMY, TRAINING_TURRET

enum Role { CITIZEN_PATROL, CANTINA_PATRON, GONK_DROID, ASTROMECH_DROID, RAIDER_ENEMY, TRAINING_TURRET }
enum AIState { IDLE_WAIT, WALK_TO_WAYPOINT, FACE_PLAYER, REACT }

@export var role: Role = Role.CITIZEN_PATROL
@export var display_name: String = "Citizen"
@export var visual_variant: String = ""  # "", "merchant", "scout", "raider"
@export var patrol_offsets: Array[Vector3] = []
@export var fire_interval: float = 2.6
@export var aggro_range: float = 24.0
@export var respawn_delay: float = 180.0
@export var is_imperial: bool = false
@export var planet_id: String = "kessara"
@export var outfit_tint: Color = Color(1.0, 1.0, 1.0, 0.0)
@export var can_talk: bool = false
@export var npc_role_title: String = ""
@export var dialogue_lines: PackedStringArray = PackedStringArray()
@export var mission_hook_id: String = ""
@export var hunter: bool = false  # sent after the hero: always knows where they are, never respawns

const GRAVITY: float = 20.0

var health: HealthComponent
var anim_player: AnimationPlayer
var model_root: Node3D
var ai_state: AIState = AIState.IDLE_WAIT
var brain: EnemyBrain
var _home_local: Vector3 = Vector3.ZERO  # in the parent region, which moves when the planet wraps around
var _burst_left: int = 0
var _waypoints: Array[Vector3] = []
var _wp_idx: int = 0
var _knockback: Vector3 = Vector3.ZERO
var _fire_timer: float = 1.6
var _stagger_timer: float = 0.0
var _telegraph_light: OmniLight3D
var _telegraphing: bool = false
var _dead: bool = false
var _wait_timer: float = 0.0
var _face_target_pos: Vector3 = Vector3.ZERO
var _face_timer: float = 0.0
var _react_timer: float = 0.0
var _last_damage_source: String = ""
var _split_active: bool = false
var _far_tick_accum: float = 0.0
var _anim_paused_far: bool = false


func _ready() -> void:
	_home_local = position
	NpcDialogue.apply_to(self)
	floor_snap_length = 0.25
	add_to_group("force_pushable")

	if role == Role.RAIDER_ENEMY or role == Role.TRAINING_TURRET:
		collision_layer = 1 << 3  # layer 4: enemy
		collision_mask = (1 << 0) | (1 << 1)
	else:
		collision_layer = 1 << 2  # layer 3: npc_friendly
		collision_mask = 1 << 0

	health = get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		health = HealthComponent.new()
		health.name = "HealthComponent"
		health.max_hp = 90.0 if role == Role.RAIDER_ENEMY else (75.0 if role == Role.TRAINING_TURRET else 999.0)
		add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	_build_visual()
	if role == Role.RAIDER_ENEMY:
		brain = EnemyBrain.new(self)
		add_to_group("combat_enemies")
	_waypoints = patrol_offsets.duplicate()
	ai_state = AIState.WALK_TO_WAYPOINT if (not _waypoints.is_empty() and (role == Role.CITIZEN_PATROL or role == Role.GONK_DROID or role == Role.ASTROMECH_DROID)) else AIState.IDLE_WAIT
	_fire_timer = randf_range(1.1, fire_interval)


func home_position() -> Vector3:
	var region := get_parent() as Node3D
	return region.to_global(_home_local) if region != null else _home_local


func health_is_gone() -> bool:
	return _dead


func get_ai_state() -> AIState:
	return ai_state


func start_interaction(player_pos: Vector3, hold_sec: float = 4.5) -> PackedStringArray:
	_face_target_pos = player_pos
	_face_timer = maxf(0.5, hold_sec)
	ai_state = AIState.FACE_PLAYER
	_far_tick_accum = 0.0
	if _anim_paused_far and anim_player != null:
		anim_player.active = true
		_anim_paused_far = false
	_play_anim(&"talk")
	if not dialogue_lines.is_empty():
		return dialogue_lines
	return PackedStringArray([
		"Safe travels in %s, friend." % planet_id.capitalize(),
		"Check the Mission Table if you're looking for work.",
	])


func trigger_react(source_pos: Vector3, duration: float = 1.6) -> void:
	_face_target_pos = source_pos
	_react_timer = maxf(0.3, duration)
	ai_state = AIState.REACT
	_far_tick_accum = 0.0
	if _anim_paused_far and anim_player != null:
		anim_player.active = true
		_anim_paused_far = false
	_play_anim(&"talk" if role != Role.RAIDER_ENEMY else &"aim_blaster")


func _build_visual() -> void:
	var model_path: String = "res://assets/models/characters/npc_frontier.glb"
	if role == Role.GONK_DROID:
		model_path = "res://assets/models/characters/droid_gonk.glb"
	elif role == Role.ASTROMECH_DROID:
		model_path = "res://assets/models/characters/droid_astromech.glb"
	elif role == Role.TRAINING_TURRET:
		model_path = "res://assets/models/worlds/mos_vespera/training_turret.glb"
	elif visual_variant == "scout":
		model_path = "res://assets/models/characters/npc_scout.glb"
	elif visual_variant == "raider" or role == Role.RAIDER_ENEMY:
		model_path = "res://assets/models/characters/npc_raider.glb"

	var ps := load(model_path) as PackedScene
	if ps != null:
		model_root = ps.instantiate() as Node3D
		add_child(model_root)
		var aps: Array = model_root.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			anim_player = aps[0] as AnimationPlayer
			_set_loop("idle")
			_set_loop("walk")
			_set_loop("talk")
			_set_loop("aim_blaster")
			if role == Role.RAIDER_ENEMY:
				_add_walk_aim_clip()
		if outfit_tint.a > 0.01 and role != Role.GONK_DROID and role != Role.ASTROMECH_DROID and role != Role.TRAINING_TURRET:
			_apply_safe_outfit_tint()

	# Muzzle charge telegraph light so player can read & time Perfect Deflects!
	if role == Role.RAIDER_ENEMY or role == Role.TRAINING_TURRET:
		_telegraph_light = OmniLight3D.new()
		_telegraph_light.position = Vector3(0.0, 1.55, -0.55)
		_telegraph_light.light_color = Color(1.0, 0.24, 0.14)
		_telegraph_light.light_energy = 0.0
		_telegraph_light.visible = false
		_telegraph_light.omni_range = 3.2
		_telegraph_light.distance_fade_enabled = true
		_telegraph_light.distance_fade_begin = 26.0
		_telegraph_light.distance_fade_length = 12.0
		_telegraph_light.shadow_enabled = false
		add_child(_telegraph_light)

	_play_anim(&"talk" if role == Role.CANTINA_PATRON else &"idle")


func _apply_safe_outfit_tint() -> void:
	if model_root == null:
		return
	for node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var base_mat: Material = mi.get_active_material(si)
			if base_mat == null:
				continue
			var mname: String = base_mat.resource_name.to_lower()
			if mname.contains("tunic") or mname.contains("poncho") or mname.contains("cloth") or mname.contains("coat") or mname.contains("armor") or mname.contains("robe") or mname.contains("fabric"):
				var dup := base_mat.duplicate() as BaseMaterial3D
				if dup != null:
					dup.albedo_color = dup.albedo_color.lerp(Color(outfit_tint.r, outfit_tint.g, outfit_tint.b, 1.0), clampf(outfit_tint.a, 0.0, 0.85))
					mi.set_surface_override_material(si, dup)


func _set_loop(clip_name: String) -> void:
	if anim_player == null:
		return
	for lib_name in anim_player.get_animation_library_list():
		var lib: AnimationLibrary = anim_player.get_animation_library(lib_name)
		if lib.has_animation(clip_name):
			lib.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR


# Legs of "walk" with the arms and head of "aim_blaster", so enemies can move and shoot at once
func _add_walk_aim_clip() -> void:
	var lib: AnimationLibrary = anim_player.get_animation_library(&"")
	if lib == null or lib.has_animation(&"walk_aim") or not lib.has_animation(&"walk") or not lib.has_animation(&"aim_blaster"):
		return
	var mix := lib.get_animation(&"walk").duplicate(true) as Animation
	var aim: Animation = lib.get_animation(&"aim_blaster")
	for t in aim.get_track_count():
		var bone: String = aim.track_get_path(t).get_concatenated_subnames()
		var mt: int = mix.find_track(aim.track_get_path(t), aim.track_get_type(t))
		if mt < 0 or not (bone in ["Chest", "Head", "UpperArm.L", "Forearm.L", "UpperArm.R", "Forearm.R"]):
			continue
		for k in range(mix.track_get_key_count(mt) - 1, -1, -1):
			mix.track_remove_key(mt, k)
		mix.track_insert_key(mt, 0.0, aim.track_get_key_value(t, 0))
	lib.add_animation(&"walk_aim", mix)


func _play_anim(clip_name: StringName, speed: float = 1.0) -> void:
	if anim_player == null or not anim_player.has_animation(clip_name):
		return
	anim_player.speed_scale = speed
	if anim_player.current_animation != String(clip_name):
		anim_player.play(clip_name, 0.15)


func apply_combat_knockback(impulse: Vector3) -> void:
	if role == Role.TRAINING_TURRET:
		return
	_knockback += impulse
	if _knockback.length() > 16.0:
		_knockback = _knockback.normalized() * 16.0


func _on_damaged(_amount: int, _is_crit: bool, _pos: Vector3, src: String) -> void:
	if _dead:
		return
	_last_damage_source = src
	_stagger_timer = 0.36
	_far_tick_accum = 0.0
	if _anim_paused_far and anim_player != null:
		anim_player.active = true
		_anim_paused_far = false
	_telegraphing = false
	if _telegraph_light != null:
		_telegraph_light.light_energy = 0.0
	if brain != null:
		_burst_left = 0
		var hero := get_tree().get_first_node_in_group("player") as Node3D
		if hero != null:
			brain.on_hit(hero.global_position)
	if role == Role.RAIDER_ENEMY or role == Role.CITIZEN_PATROL:
		_play_anim(&"hit_stagger")


func _on_died() -> void:
	_dead = true
	_telegraphing = false
	if _telegraph_light != null:
		_telegraph_light.light_energy = 0.0
	collision_layer = 0
	if _last_damage_source == "saber_plunge" and (role == Role.RAIDER_ENEMY or role == Role.TRAINING_TURRET):
		_split_active = true
		if model_root != null:
			model_root.visible = false
		_spawn_split_halves()
	elif role == Role.RAIDER_ENEMY:
		_play_anim(&"defeated")
	elif role == Role.TRAINING_TURRET and model_root != null:
		var tw := create_tween()
		tw.tween_property(model_root, "scale", Vector3(0.15, 0.15, 0.15), 0.25)

	if role == Role.RAIDER_ENEMY or role == Role.TRAINING_TURRET:
		var role_tag: String = "imperial" if is_imperial else ("raider" if role == Role.RAIDER_ENEMY else "turret")
		GameEvents.enemy_defeated.emit(role_tag, planet_id, global_position)
		var player := get_tree().get_first_node_in_group("player")
		if _last_damage_source == "force_push" and player != null and player.get("stats") != null:
			(player.get("stats") as HeroStats).record_force_trial("push_eliminations", 1)
		if player != null and player.has_method("grant_reward"):
			if role == Role.RAIDER_ENEMY:
				var drop := {"durasteel": 1}
				if is_imperial:
					drop["circuits"] = 1
				elif randf() < 0.30:
					drop["tibanna"] = 1
				if randf() < (0.25 if is_imperial else 0.15):
					drop["beskar"] = 1
				player.call("grant_reward", 70 if is_imperial else 50, 35 if is_imperial else 22, drop, "combat")
				GameEvents.toast_message.emit(("%s defeated · +70 XP · +35 cr" % display_name) if is_imperial else "Raider defeated · +50 XP · +22 cr")
			else:
				player.call("grant_reward", 35, 12, {"durasteel": 1}, "combat")
				GameEvents.toast_message.emit("Turret neutralized · +35 XP · +12 cr")

	get_tree().create_timer(6.0 if hunter else respawn_delay).timeout.connect(func() -> void:
		if not is_instance_valid(self):
			return
		if hunter:
			queue_free()
		else:
			_respawn())


func _spawn_split_halves() -> void:
	var host: Node = get_tree().current_scene if (get_tree() != null and get_tree().current_scene != null) else get_parent()
	if host == null:
		return
	var outer_col := Color(0.28, 0.30, 0.34) if role == Role.TRAINING_TURRET else Color(0.38, 0.28, 0.24)
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = outer_col
	outer_mat.roughness = 0.62
	outer_mat.metallic = 0.45 if role == Role.TRAINING_TURRET else 0.15
	var sear_mat := StandardMaterial3D.new()
	sear_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sear_mat.albedo_color = Color(1.0, 0.56, 0.16)
	sear_mat.emission_enabled = true
	sear_mat.emission = Color(1.0, 0.42, 0.08)
	sear_mat.emission_energy_multiplier = 4.2

	for side in [-1.0, 1.0]:
		var half := Node3D.new()
		half.top_level = true
		host.add_child(half)
		half.global_transform = global_transform
		half.translate_object_local(Vector3(side * 0.18, 0.90, 0.0))

		var body_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.34, 1.45 if role == Role.RAIDER_ENEMY else 1.2, 0.38)
		bm.material = outer_mat
		body_mi.mesh = bm
		half.add_child(body_mi)

		# Glowing orange cauterized lightsaber cleave seam!
		var seam_mi := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.04, 1.40 if role == Role.RAIDER_ENEMY else 1.15, 0.40)
		sm.material = sear_mat
		seam_mi.mesh = sm
		seam_mi.position = Vector3(-side * 0.17, 0.0, 0.0)
		half.add_child(seam_mi)

		var target_pos: Vector3 = half.global_position + global_basis.x * (side * 1.15) + Vector3(0.0, -0.58, 0.0)
		var tw := half.create_tween().set_parallel(true)
		tw.tween_property(half, "global_position", target_pos, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "rotation:z", half.rotation.z - side * 1.42, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "scale", Vector3(0.05, 0.05, 0.05), 0.38).set_delay(1.1)
		tw.chain().tween_callback(half.queue_free)

	VehicleCrashFX.spawn_impact_vfx(host, global_position + Vector3(0.0, 1.1, 0.0), "hard")


func _respawn() -> void:
	_dead = false
	_split_active = false
	_last_damage_source = ""
	global_position = home_position()
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	collision_layer = (1 << 3) if (role == Role.RAIDER_ENEMY or role == Role.TRAINING_TURRET) else (1 << 2)
	health.reset()
	if brain != null:
		brain = EnemyBrain.new(self)
	if model_root != null:
		model_root.visible = true
		model_root.scale = Vector3.ONE
	_play_anim(&"idle")
	_fire_timer = randf_range(1.2, fire_interval)


func _get_dist_to_player_or_camera() -> float:
	if not is_inside_tree():
		return 0.0
	var target := get_tree().get_first_node_in_group("player") as Node3D
	if target == null:
		var vp := get_viewport()
		if vp != null:
			target = vp.get_camera_3d()
	if target == null:
		return 0.0
	return global_position.distance_to(target.global_position)


func _physics_process(delta: float) -> void:
	if _dead:
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
			move_and_slide()
		return

	var dist: float = _get_dist_to_player_or_camera()
	var is_perturbed: bool = _stagger_timer > 0.0 or _knockback.length_squared() >= 0.0001 or _telegraphing
	var far_away: bool = dist > 75.0 and not is_perturbed
	var very_far: bool = dist > 95.0 and not is_perturbed

	if anim_player != null:
		if very_far and not _anim_paused_far:
			anim_player.active = false
			_anim_paused_far = true
		elif not very_far and _anim_paused_far:
			anim_player.active = true
			_anim_paused_far = false

	# Distance-throttle outer-region NPCs (>75m) down to ~5 Hz instead of 60 Hz!
	if far_away:
		_far_tick_accum += delta
		if _far_tick_accum < 0.2:
			return
		delta = _far_tick_accum
		_far_tick_accum = 0.0
	else:
		_far_tick_accum = 0.0

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)

	if role == Role.TRAINING_TURRET:
		if not very_far:
			_tick_combat(delta)
		return

	# Stationary CANTINA_PATRON idle & grounded fast path: skip move_and_slide()!
	if role == Role.CANTINA_PATRON and is_on_floor() and not is_perturbed and velocity.length_squared() < 0.0001 and ai_state == AIState.IDLE_WAIT:
		if not very_far:
			_play_anim(&"talk")
		return

	# Gravity + Knockback decay
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	_knockback = _knockback.move_toward(Vector3.ZERO, 22.0 * delta)

	var move_v := Vector3.ZERO
	if _stagger_timer <= 0.0:
		if ai_state == AIState.FACE_PLAYER:
			var to_p: Vector3 = _face_target_pos - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.001:
				_face_dir(to_p.normalized(), delta)
			_face_timer -= delta
			if not very_far:
				_play_anim(&"talk")
			if _face_timer <= 0.0:
				ai_state = AIState.IDLE_WAIT
				_wait_timer = 0.8
		elif ai_state == AIState.REACT:
			var to_r: Vector3 = _face_target_pos - global_position
			to_r.y = 0.0
			if to_r.length_squared() > 0.001:
				_face_dir(to_r.normalized(), delta)
			_react_timer -= delta
			if _react_timer <= 0.0:
				ai_state = AIState.WALK_TO_WAYPOINT if not _waypoints.is_empty() else AIState.IDLE_WAIT
		elif (role == Role.CITIZEN_PATROL or role == Role.GONK_DROID or role == Role.ASTROMECH_DROID) and not _waypoints.is_empty():
			if _wait_timer > 0.0:
				ai_state = AIState.IDLE_WAIT
				_wait_timer -= delta
				if not very_far:
					_play_anim(&"idle")
			else:
				ai_state = AIState.WALK_TO_WAYPOINT
				var tgt: Vector3 = home_position() + _waypoints[_wp_idx]
				var to_wp: Vector3 = tgt - global_position
				to_wp.y = 0.0
				if to_wp.length() < 0.7:
					_wp_idx = (_wp_idx + 1) % _waypoints.size()
					_wait_timer = randf_range(1.4, 3.0)
					ai_state = AIState.IDLE_WAIT
				else:
					var spd: float = 1.45 if (role == Role.GONK_DROID or role == Role.ASTROMECH_DROID) else 2.2
					var dir: Vector3 = to_wp.normalized()
					move_v = dir * spd
					_face_dir(dir, delta)
					if not very_far:
						_play_anim(&"walk")
		elif role == Role.RAIDER_ENEMY:
			if hunter or not very_far:
				move_v = _tick_enemy(delta)
		else:
			ai_state = AIState.IDLE_WAIT
			if not very_far:
				_play_anim(&"talk" if role == Role.CANTINA_PATRON else &"idle")

	velocity.x = move_v.x + _knockback.x
	velocity.z = move_v.z + _knockback.z
	if _knockback.y > 0.2:
		velocity.y = maxf(velocity.y, _knockback.y)
		_knockback.y = 0.0
	if far_away and is_on_floor() and velocity.length_squared() < 0.0001:
		return
	move_and_slide()


func _has_line_of_sight(player: Node3D) -> bool:
	if player == null or not is_inside_tree():
		return false
	var muzzle_y: float = 1.62 if role == Role.TRAINING_TURRET else 1.40
	var origin: Vector3 = global_position + Vector3(0.0, muzzle_y, 0.0)
	var target: Vector3 = player.global_position + Vector3(0.0, 1.25, 0.0)
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(origin, target)
	q.collision_mask = 1 << 0
	q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty()


func _tick_enemy(delta: float) -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if hunter and player != null:
		# The hero jumps to the other side when crossing the planet's seam; hunters follow
		var seam: Vector3 = player.global_position - global_position
		var world: float = KessaraTerrainBuilder.WORLD_SIZE
		global_position += Vector3(roundf(seam.x / world), 0.0, roundf(seam.z / world)) * world
	var move_v: Vector3 = brain.update(delta, player)
	if hunter and brain.lost_for > 8.0:
		queue_free()
		return Vector3.ZERO

	var moving: bool = move_v.length_squared() > 0.04
	if brain.sees_target:
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0.0
		_face_dir(to_p.normalized(), delta)
		if moving:
			var backwards: bool = move_v.dot(to_p) < -0.5 * move_v.length() * to_p.length()
			_play_anim(&"walk_aim", move_v.length() / 2.2 * (-1.0 if backwards else 1.0))
		elif anim_player == null or anim_player.current_animation != "shoot_recoil":
			_play_anim(&"aim_blaster")
		_tick_gun(delta, player, moving)
	else:
		_stop_telegraph()
		if moving:
			_face_dir(move_v.normalized(), delta)
			_play_anim(&"walk", move_v.length() / 2.2)
		else:
			_play_anim(&"aim_blaster" if brain.is_alerted() else &"idle")
	return move_v


func _stop_telegraph() -> void:
	_telegraphing = false
	if _telegraph_light != null:
		_telegraph_light.light_energy = 0.0


func _tick_gun(delta: float, player: Node3D, moving: bool) -> void:
	_fire_timer -= delta
	if _fire_timer <= 0.45 and _fire_timer > 0.0 and not _telegraphing and _burst_left == 0:
		_telegraphing = true
		if _telegraph_light != null:
			_telegraph_light.light_energy = 3.2
	elif _fire_timer <= 0.0:
		_stop_telegraph()
		if _burst_left == 0:
			_burst_left = 3 if is_imperial else 2
		_burst_left -= 1
		_fire_timer = 0.2 if _burst_left > 0 else fire_interval + randf_range(-0.35, 0.45)
		_shoot_at(player, 7.0, 0.045 if moving else 0.022)


func _tick_combat(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not player.visible:
		return
	var diff: Vector3 = player.global_position - global_position
	var flat_dist: float = Vector2(diff.x, diff.z).length()
	if flat_dist > aggro_range or not _has_line_of_sight(player):
		_telegraphing = false
		if _telegraph_light != null:
			_telegraph_light.light_energy = 0.0
		return

	var face_d := Vector3(diff.x, 0.0, diff.z).normalized()
	_face_dir(face_d, delta)

	_fire_timer -= delta
	if _fire_timer <= 0.45 and _fire_timer > 0.0 and not _telegraphing:
		_telegraphing = true
		if _telegraph_light != null:
			_telegraph_light.light_energy = 3.2
	elif _fire_timer <= 0.0:
		_telegraphing = false
		if _telegraph_light != null:
			_telegraph_light.light_energy = 0.0
		_fire_timer = fire_interval + randf_range(-0.35, 0.45)
		_shoot_at(player)


func _shoot_at(player: Node3D, damage: float = 12.0, spread: float = 0.0) -> void:
	var muzzle_y: float = 1.68 if role == Role.TRAINING_TURRET else 1.38
	var origin: Vector3 = global_position + Vector3(0.0, muzzle_y, 0.0) + (-global_basis.z * 0.65)
	var target: Vector3 = player.global_position + Vector3(0.0, 1.28, 0.0)
	if spread > 0.0 and player is CharacterBody3D:
		# Aim ahead of a running hero, never perfectly
		target += (player as CharacterBody3D).velocity * origin.distance_to(target) / 26.0 * randf_range(0.2, 0.9)
	var dir: Vector3 = (target - origin).normalized()
	dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
	var bolt := BlasterBolt.new()
	var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	host.add_child(bolt)
	bolt.setup(origin, dir, true, damage, self, 26.0)
	AudioDirector.play_sfx_3d("blaster_enemy_fire", origin, -4.5, 0.08, 42.0)
	if role == Role.RAIDER_ENEMY and velocity.length_squared() < 0.1:
		_play_anim(&"shoot_recoil")


func _face_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-7.0 * delta))
