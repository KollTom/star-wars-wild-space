class_name Creature
extends CharacterBody3D

# Body of one animal: walks on the terrain, turns, animates, gets hurt. Its CreatureGroup decides what it does by
# setting the orders below; CreatureWorld calls tick(). It has no _physics_process, so far animals can tick less often.

const GRAVITY := 20.0
const MAX_CLIMB := 0.55  # steepest ground it walks on, rise per metre
const FOOT := 0.12

# Orders
var goal := Vector3.ZERO
var pace := 0.0  # m/s; 0 = stay
var act: StringName = &"idle"  # clip while standing
var gaze := Vector3.INF  # point to turn to while standing
var low := false  # creeps close to the ground

# Notes the group keeps about this animal
var timer := 0.0
var burrow := -1
var trust := 0  # meals from the hero, or pulls at the spear
var wounds := 0  # a spear sticks in it: so many pulls until it is out

var kind: Dictionary
var group: CreatureGroup
var world: CreatureWorld
var health: HealthComponent
var size := 1.0  # young ones are smaller
var young := false
var is_dead := false
var dead_for := 0.0
var meat := 1.0  # what is left of the carcass
var hidden := false  # in its burrow
var carrying := false  # a piece of scrap between its teeth
var moving := 0.0  # current speed
var afloat := false

var _model: Node3D
var _skins: Array[MeshInstance3D] = []
var _anim: AnimationPlayer
var _shape: CollisionShape3D
var _voice: AudioStreamPlayer3D
var _heading := Vector3.FORWARD
var _side := 1.0  # way around obstacles, kept for a while so it does not dither
var _steer_t := 0.0
var _busy := 0.0  # a one-shot clip is playing
var _strike_t := -1.0
var _prey: Node3D
var _air := false
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO
var _detour := 0.0
var _shut_t := 0.0  # it just ran against something the look-ahead missed, and feels its way for a while
var _step_y := 0.0
var _footing_t := randf() * 3.0
var _dodge_t := 0.0
var _dodge := Vector3.ZERO
var _run_over_cd := 0.0
var _ground_normal := Vector3.UP
var _soothe_t := 0.0  # holds still for the hero and does this
var _soothe_act: StringName
var _spear: Node3D
var _scrap: MeshInstance3D
var _cry_t := 0.0
var _spit_t := -1.0
var _bound_t := 0.0
var _under_t := 0.0
var _wake_t := 0.0
var _splashed := false
var _lamp: Array[StandardMaterial3D] = []  # the parts of it that shine, each animal has its own
var _net: PackedFloat32Array  # last state from the co-op player who thinks for this group
var _net_clip := -1


func setup(a_world: CreatureWorld, a_group: CreatureGroup, a_kind: Dictionary, a_young: bool, a_size: float = randf()) -> void:
	world = a_world
	group = a_group
	kind = a_kind
	young = a_young
	size = lerpf(0.48, 0.56, a_size) if young else lerpf(0.92, 1.08, a_size)
	name = "%s_%d" % [kind["name"], world.get_child_count()]
	collision_layer = 1 << 3  # hit by blasters and sabers like an enemy, but in no enemy group
	collision_mask = 1 << 0
	# The Force: pushes, throws and grenades look for force_pushable; the other group makes it use the real weight
	add_to_group("creatures")
	add_to_group("force_telekinesis_structures")
	add_to_group("force_pushable")
	set_meta("tk_mass_kg", float(kind["mass_kg"]) * size * size * size)

	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = float(kind["hp"]) * (0.6 if young else 1.0)
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)

	var r: float = float(kind["radius"]) * size
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(float(kind["length"]) * size, r * 2.0)
	_shape = CollisionShape3D.new()
	_shape.shape = cap
	_shape.rotation.x = PI * 0.5
	_shape.position.y = float(kind["height"]) * size - r
	add_child(_shape)

	_model = (load(CreatureCatalog.MODELS + str(kind["model"])) as PackedScene).instantiate()
	_model.scale = Vector3.ONE * size
	add_child(_model)
	for n in _model.find_children("*", "MeshInstance3D", true, false):
		if String(n.name).ends_with("Saddle") and not group is PetMind:
			n.free()
			continue
		_skins.append(n)
		(n as MeshInstance3D).lod_bias = 0.4  # simpler shapes from about 40 m
		if kind.has("lights"):
			var m := ((n as MeshInstance3D).get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
			(n as MeshInstance3D).set_surface_override_material(0, m)
			_lamp.append(m)
	set_shadow(false)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip: String in ["idle", "walk", "run", "graze", "rest", "alert", "soar", "dive", "curl", "talk", "work"]:
		if _anim.has_animation(clip) and not (clip == "dive" and kind.has("draught")):  # goes under once
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_play(&"idle")
	_anim.advance(randf() * 3.0)

	_voice = AudioStreamPlayer3D.new()
	_voice.bus = &"SFX"
	_voice.unit_size = 5.0 + 6.0 * float(kind["radius"])
	_voice.max_distance = 45.0 + 60.0 * float(kind["radius"])
	add_child(_voice)


func place(at: Vector3) -> void:
	global_position = Vector3(at.x, _footing(at), at.z)
	rotation.y = randf() * TAU
	goal = global_position
	_heading = -global_basis.z
	moving = 0.0
	velocity = Vector3.ZERO
	_air = false
	_stuck_at = global_position
	reset_physics_interpolation()


func shift(offset: Vector3) -> void:
	global_position += offset
	goal += offset
	_dodge += offset
	_stuck_at += offset
	reset_physics_interpolation()


func set_awake(on: bool) -> void:
	visible = on and not hidden
	_shape.set_deferred("disabled", not on or hidden or is_dead)


func set_shadow(on: bool) -> void:
	for m in _skins:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func revive() -> void:
	is_dead = false
	dead_for = 0.0
	meat = 1.0
	hidden = false
	_model.position = Vector3.ZERO
	health.reset()
	_busy = 0.0
	_play(&"idle")


func dive(on: bool) -> void:
	hidden = on
	_shape.set_deferred("disabled", on)
	if not on:
		visible = true
	var tw := create_tween()
	tw.tween_property(_model, "position:y", -0.55 * size if on else 0.0, 0.22 if on else 0.4)
	if on:
		tw.tween_callback(func() -> void: visible = not hidden and not is_dead)
	moving = 0.0


## Leaps while it runs: a deer over the grass, a cat at its prey
func bound() -> void:
	if _bound_t > 0.0 or is_busy() or moving < float(kind["walk"]) * 1.5 or not _anim.has_animation("jump"):
		return
	_bound_t = _anim.get_animation("jump").length
	_play(&"jump")


## An animal of the water goes under, with its back first and the tail last. dive(false) lets it come up again.
func plunge() -> void:
	if _under_t > 0.0 or hidden or is_dead:
		return
	_play(&"dive")
	_busy = _anim.current_animation_length
	_under_t = _busy * 0.85


func say(which: String, chance: float = 1.0, db: float = 0.0, tone: float = 1.0) -> void:
	if not visible or _voice.playing or randf() > chance:
		return
	if tone == 1.0:
		tone = randf_range(0.92, 1.08) * (1.45 if young else 1.0) * float(kind.get("pitch", 1.0))
	give_voice(which, db, tone)
	if group.owner_id == 0 and HolonetNet.is_online_coop():
		world.tell_voice(self, which, db, tone)


## Also for what a friend's game says: the same call at the same pitch
func give_voice(which: String, db: float, tone: float) -> void:
	_voice.stream = load(CreatureCatalog.SOUNDS + str(kind[which]))
	_voice.pitch_scale = tone
	_voice.volume_db = db
	_voice.play()
	group.on_voice(which)


func carry(on: bool) -> void:
	if on == carrying:
		return
	carrying = on
	if _scrap == null:
		_scrap = MeshInstance3D.new()
		var piece := PrismMesh.new()
		piece.size = Vector3(0.20, 0.10, 0.035)
		var shine := StandardMaterial3D.new()
		shine.albedo_color = Color(0.86, 0.72, 0.42)
		shine.roughness = 0.35
		shine.emission_enabled = true
		shine.emission = Color(0.35, 0.22, 0.08)
		piece.material = shine
		_scrap.mesh = piece
		_scrap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var skel: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
		var jaw := BoneAttachment3D.new()
		jaw.bone_name = "head"
		skel.add_child(jaw)
		jaw.add_child(_scrap)
		# At the end of the snout of the resting skeleton, whatever pose it is in now
		var in_skel: Transform3D = skel.global_transform.affine_inverse() * _model.global_transform * Transform3D(Basis(), Vector3(0.0, 0.17, -0.60))
		_scrap.transform = skel.get_bone_global_rest(skel.find_bone("head")).affine_inverse() * in_skel
	_scrap.visible = on


## Holds still for a while and does this
func soothe(seconds: float, how: StringName) -> void:
	_soothe_t = seconds
	_soothe_act = how
	_dodge_t = 0.0


func soothed() -> bool:
	return _soothe_t > 0.0


const PULLS := 3

## A hunter's spear sticks in its side. It lies down and limps until somebody pulls it out.
func wound() -> void:
	wounds = PULLS
	if _spear != null:
		return
	_spear = CreatureSpear.new()
	var hip := BoneAttachment3D.new()
	hip.bone_name = "body"
	_model.find_children("*", "Skeleton3D", true, false)[0].add_child(hip)
	hip.add_child(_spear)
	_spear.global_transform = _model.global_transform * Transform3D(Basis(Vector3.BACK, -0.95) * Basis(Vector3.UP, 0.4), Vector3(float(kind["radius"]) * 0.75, float(kind["height"]) * 0.82, 0.55))


func pull_spear() -> void:
	wounds -= 1
	say("hurt")
	_play(&"hit")
	_busy = _anim.current_animation_length
	soothe(2.4, &"rest" if wounds > 0 else &"alert")
	_spear.translate_object_local(Vector3.UP * 0.22)
	if wounds <= 0:
		_lose_spear()


func _lose_spear() -> void:
	wounds = 0
	if _spear != null:
		_spear.get_parent().queue_free()
		_spear = null


## Goes away with the hero. Another one takes its place in the herd after a long time.
func leave() -> void:
	_lose_spear()
	trust = 0
	is_dead = true
	dead_for = 100.0
	hidden = true
	visible = false
	health.is_dead = true
	_shape.set_deferred("disabled", true)


## Spits lava at somebody
func spit(at: Node3D) -> void:
	if is_busy() or is_dead:
		return
	_prey = at
	_play(&"spit")
	_busy = _anim.current_animation_length
	_spit_t = 0.36


func is_busy() -> bool:
	return _busy > 0.0 or _air


func wants_to_go() -> bool:
	return pace > 0.0 and _flat(goal - global_position).length() > _arrive()


func strike(prey: Node3D) -> void:
	if is_busy() or is_dead:
		return
	_prey = prey
	_play(&"attack")
	_busy = _anim.current_animation_length
	_strike_t = _busy * 0.5
	if prey == null and kind.has("clash"):
		say("clash")
	else:
		say("alarm", 0.7)


func dist_to(p: Vector3) -> float:
	return _flat(p - global_position).length()


func tick(delta: float) -> void:
	_anim.advance(delta)
	_shine(delta)
	_arc()
	_ruffle(delta)
	_run_over_cd -= delta
	if is_dead:
		dead_for += delta
		if _air:
			_fly(delta)
		elif dead_for > 80.0 or meat <= 0.0:
			_sink(delta)
		return
	if hidden:
		return
	if world.held_by_force == self:
		_air = true
		_play(&"run", 1.4)
		return
	if _air:
		_fly(delta)
		return
	if _under_t > 0.0:
		_under_t -= delta
		if _under_t <= 0.0:
			_busy = 0.0
			hidden = true
			visible = false
			_shape.set_deferred("disabled", true)
			_model.position.y = -0.55 * size
			return
	_mind_the_speeder(delta)
	if _soothe_t > 0.0:
		_soothe_t -= delta
		pace = 0.0
		act = _soothe_act
		gaze = world.hero_pos
	elif wounds > 0:
		pace = minf(pace, float(kind["walk"]) * 0.7)
		act = &"rest"
		_cry_t -= delta
		if _cry_t <= 0.0:
			_cry_t = randf_range(9.0, 18.0)
			say("hurt", 1.0, -6.0)

	if _busy > 0.0:
		_busy -= delta
		if _strike_t > 0.0:
			_strike_t -= delta
			if is_instance_valid(_prey):
				_turn(_flat(_prey.global_position - global_position), delta, 1.0)
			if _strike_t <= 0.0:
				_land_strike()
		if _spit_t > 0.0 and is_instance_valid(_prey):
			_spit_t -= delta
			_turn(_flat(_prey.global_position - global_position), delta, 1.4)
			if _spit_t <= 0.0:
				CreatureSpit.throw(self, global_transform * Vector3(0.0, float(kind["height"]) * 0.85, -float(kind["length"]) * 0.5 - 1.2), _prey.global_position + Vector3.UP * 0.8, kind["spit"], self)
		moving = move_toward(moving, 0.0, float(kind["accel"]) * delta)
		_walk(delta)
		return

	var to: Vector3 = _flat((_dodge if _dodge_t > 0.0 else goal) - global_position)
	var speed: float = float(kind["run"]) if _dodge_t > 0.0 else pace
	var go: bool = speed > 0.0 and to.length() > _arrive()
	if go:
		_steer_t -= delta
		if _steer_t <= 0.0:
			_steer_t = 0.14 if world.near(self) else 0.35
			_steer(to)
		var off: float = _turn(_heading, delta, 1.0 + speed / float(kind["run"]))
		# Slow down for sharp turns and before the goal, like an animal with weight
		speed *= clampf(1.15 - off / 1.6, 0.12, 1.0)
		speed = minf(speed, 0.4 + to.length() * 2.2)
		_check_stuck(delta)
	else:
		speed = 0.0
		_stuck_t = 0.0
		_stuck_at = global_position
		if gaze != Vector3.INF:
			_turn(_flat(gaze - global_position), delta, 0.8)
	moving = move_toward(moving, speed, float(kind["accel"]) * delta * (1.0 if speed > moving else 1.6))
	_walk(delta)

	_bound_t -= delta
	if afloat:
		_swim()
	elif _bound_t > 0.0:
		pass  # in the middle of a leap
	elif moving < 0.12 * size:
		_play(act)
	elif low:
		_play(&"dive", moving / (float(kind["low_clip"]) * size))
	else:
		var trot: float = minf(float(kind["walk_clip"]) * 3.0, float(kind["run_clip"]) * 0.6) * size
		if moving < trot:
			_play(&"walk", moving / (float(kind["walk_clip"]) * size))
		else:
			_play(&"run", clampf(moving / (float(kind["run_clip"]) * size), 0.55, 1.7))


# On the water it paddles along, or lies on its back when it has nothing to do
func _swim() -> void:
	if moving < 0.15 and act == &"curl":
		_play(&"curl")
	else:
		_play(&"soar", clampf(moving / 1.3, 0.35, 2.2))


# Rings on the water around a swimmer, and a splash when it goes under. Friends' copies make their own, from the clip.
func _ruffle(delta: float) -> void:
	if not kind.has("draught") or hidden or is_dead or not world.near(self):
		return
	var clip: String = _anim.assigned_animation
	if clip == "dive" and not _splashed:
		world.splash(global_position + Vector3.UP * float(kind["draught"]), 0.8)
	_splashed = clip == "dive"
	if not clip in ["soar", "curl"]:
		return
	var speed: float = _anim.speed_scale * 1.3 if clip == "soar" else 0.0
	_wake_t -= delta * (0.4 + speed)
	if _wake_t <= 0.0:
		_wake_t = 1.6
		world.ripple(global_position + Vector3.UP * float(kind["draught"]), 0.5 + speed * 0.25)


# Height of its feet there: on the ground, or hanging in the water
func _footing(p: Vector3, from_y: float = INF) -> float:
	var y: float = world.ground_y(p, from_y)
	if kind.has("draught"):
		var top: float = world.liquid(p.x, p.z) - float(kind["draught"])
		afloat = top > y
		if afloat:
			world.last_normal = Vector3.UP
			return top
	return y


# The way through the air of a leap. Friends' copies take it from the clip as well.
func _arc() -> void:
	if not kind.has("bound") or is_dead or hidden:
		return
	var up := 0.0
	if _anim.assigned_animation == "jump":
		var t: float = _anim.current_animation_position / _anim.get_animation("jump").length if _anim.is_playing() else 1.0
		up = sin(PI * clampf((t - 0.14) / 0.72, 0.0, 1.0)) * float(kind["bound"])
	_model.position.y = up


# Lights on the animal. "calm": they go out when it is frightened. "song": they answer its voice. "eyes": they catch the light when
# it hunts. "wet": they glimmer in the water. In the Hush, when the mist closes, all of them stand out.
func _shine(delta: float) -> void:
	if _lamp.is_empty() or not world.near(self):
		return
	var clip: String = _anim.assigned_animation
	var hush: float = world.hush()
	var want := 1.0
	match str(kind["lights"]):
		"calm":
			want = 0.05 if clip in ["run", "jump", "alert", "hit"] else 0.5 + hush  # brighter by day they turn white
		"song":
			want = 2.6 if _voice.playing else 0.75 - 0.45 * hush
		"eyes":
			want = 1.5 if clip in ["dive", "curl", "jump", "alert", "attack"] else 0.35 + hush
		"wet":
			want = 1.4 + hush if clip in ["soar", "dive", "curl"] else 0.45
	if is_dead:
		want = 0.0
	for m in _lamp:
		m.emission_energy_multiplier = move_toward(m.emission_energy_multiplier, want, delta * 2.5)


func _sink(delta: float) -> void:
	_model.position.y -= delta * 0.25
	if _model.position.y < -float(kind["height"]):
		visible = false


# --- co-op ------------------------------------------------------------------------------------------------------
const CLIPS: Array[StringName] = [&"idle", &"walk", &"run", &"graze", &"rest", &"alert", &"attack", &"hit", &"die", &"spit", &"jump", &"soar", &"dive", &"curl", &"talk", &"work"]  # at most 16
const NET_SIZE := 7


## Position, heading, clip + 16 hidden + 32 dead + 64 sinking + 128 carrying, speed of the clip, health
func pack(into: PackedFloat32Array) -> void:
	var bits: int = CLIPS.find(StringName(_anim.assigned_animation)) | (16 if hidden else 0) | (128 if carrying else 0) | (32 if is_dead or health.hp <= 0.0 else 0) | (64 if is_dead and (dead_for > 80.0 or meat <= 0.0) else 0)
	into.append_array([global_position.x, global_position.y, global_position.z, rotation.y, float(bits), _anim.speed_scale, health.hp])


## offset: from the sender's copy of the wrapped world to ours
func unpack(from: PackedFloat32Array, at: int, offset: Vector3) -> void:
	_net = from.slice(at, at + NET_SIZE)
	_net[0] += offset.x
	_net[2] += offset.z
	var bits := int(_net[4])
	carry(bits & 128 != 0)
	if bits & 32 == 0 and is_dead:
		revive()
		visible = group.awake
	if bits & 48 == 48:
		if not is_dead or visible:  # also a dead one that was carried away
			leave()
		return
	if (bits & 16 != 0) != hidden and bits & 32 == 0:
		if hidden:  # comes out where it is now, not where it went in
			global_position = Vector3(_net[0], _net[1], _net[2])
			reset_physics_interpolation()
			if kind.has("draught"):
				world.splash(global_position, 0.6)
		dive(bits & 16 != 0)
	if bits & 32 != 0 and not is_dead:
		is_dead = true
		dead_for = 0.0
		health.is_dead = true
		_play(&"die")
		_shape.set_deferred("disabled", true)
	if _net[6] < health.hp - 0.5:
		say("hurt")
	health.hp = _net[6]


## Follows what the owner's game says
func mirror(delta: float) -> void:
	_anim.advance(delta)
	_shine(delta)
	_arc()
	_ruffle(delta)
	if _net.is_empty():
		return
	var to := Vector3(_net[0], _net[1], _net[2])
	var bits := int(_net[4])
	if bits & 16 != 0:
		return
	if to.distance_squared_to(global_position) > 225.0:
		global_position = to
		reset_physics_interpolation()
	var t: float = 1.0 - exp(-9.0 * delta)
	global_position = global_position.lerp(to, t)
	rotation.y = lerp_angle(rotation.y, _net[3], t)
	if world.near(self) and not is_dead:
		world.ground_y(global_position, global_position.y)
		_lean(world.last_normal, delta)
	var clip: int = bits & 15
	if clip != _net_clip or _anim.get_animation(CLIPS[clip]).loop_mode != Animation.LOOP_NONE:
		_play(CLIPS[clip], _net[5])
	_net_clip = clip
	if bits & 64 != 0:
		_sink(delta)


## This game thinks for it from now on: continue from where it is
func take_over() -> void:
	goal = global_position
	pace = 0.0
	timer = 0.0
	moving = 0.0
	velocity = Vector3.ZERO
	_heading = -global_basis.z
	_stuck_at = global_position
	_busy = 0.0
	_bound_t = 0.0
	_under_t = 0.0
	_air = false
	_net_clip = -1
	_net.clear()


func _arrive() -> float:
	return 0.25 + float(kind["radius"]) * size


func _turn(dir: Vector3, delta: float, quick: float) -> float:
	if dir.length_squared() < 0.0004:
		return 0.0
	var off: float = angle_difference(rotation.y, atan2(-dir.x, -dir.z))
	var step: float = float(kind["turn"]) * quick * delta
	rotation.y += clampf(off * minf(1.0, 6.0 * delta), -step, step) if absf(off) < 0.3 else clampf(off, -step, step)
	return absf(off)


# Picks the clear heading closest to the wanted one. Looks at the land first (cheap), then for things in the way.
func _steer(to: Vector3) -> void:
	var want: Vector3 = to.normalized()
	var look: float = minf(to.length(), 1.5 + float(kind["length"]) * size * 0.6 + moving * 0.8)
	for a: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 1.9, -1.9, 2.6]:
		var dir: Vector3 = want.rotated(Vector3.UP, a * _side)
		if _shut_t > 0.0 and not (_can_step(global_position + dir * FOOT, FOOT) and _can_step(global_position + dir * 0.5, 0.5)):
			continue
		if world.is_clear(self, dir, look):
			if absf(a) > 0.1 and _detour <= 0.0:
				_side *= signf(a)
				_detour = 2.5
			_heading = dir
			return
	_heading = -want


func _check_stuck(delta: float) -> void:
	_detour -= delta
	_shut_t -= delta
	_stuck_t += delta
	if _stuck_t > 1.6:
		if _flat(global_position - _stuck_at).length() < 0.3 * size:
			_side = -_side
			_detour = 2.5
			group.on_stuck(self)
		_stuck_t = 0.0
		_stuck_at = global_position


func _walk(delta: float) -> void:
	if moving < 0.01:
		_lean(_ground_normal, delta)
		_footing_t -= delta
		if _footing_t <= 0.0 and not kind.get("flies", false):  # those may sleep on the water
			_footing_t = 3.0
			if absf(_footing(global_position, global_position.y) - global_position.y) > 0.6:
				place(world.beside_rocks(global_position))  # the land loads in pieces: a rock has appeared where it stands
		return
	var next: Vector3 = global_position - global_basis.z * moving * delta
	if not _can_step(next, _flat(next - global_position).length()):
		# _steer() looks at the ground FOOT ahead, so what is thinner, like the edge of a root, is stepped over
		next = global_position - global_basis.z * FOOT
		var chosen: bool = _shut_t > 0.0 and absf(angle_difference(rotation.y, atan2(-_heading.x, -_heading.z))) < 0.3
		if chosen and _can_step(next, FOOT):
			_ground_normal = world.last_normal
			global_position = Vector3(next.x, lerpf(global_position.y, _step_y, 1.0 - exp(-18.0 * delta)), next.z)
			return
		# A ledge or cliff the look-ahead missed
		moving = 0.0
		_shut_t = 2.5
		_steer_t = 0.0
		return
	_ground_normal = world.last_normal
	global_position = Vector3(next.x, lerpf(global_position.y, _step_y, 1.0 - exp(-18.0 * delta)), next.z)
	_lean(_ground_normal, delta)


# No ledge, and not under a low branch either
func _can_step(next: Vector3, step: float) -> bool:
	_step_y = _footing(next, global_position.y)
	return absf(_step_y - global_position.y) <= 0.45 + step * 1.2 + float(kind.get("climb", 0.0)) * 0.4 and (_step_y <= global_position.y + 0.1 or world.last_normal.y >= 0.35)


func _lean(n: Vector3, delta: float) -> void:
	if not world.near(self):
		return
	var local: Vector3 = (global_basis.inverse() * n).normalized()
	var tilt := Quaternion(Vector3.UP, Vector3(local.x * 0.5, maxf(local.y, 0.75), local.z).normalized())
	_model.quaternion = _model.quaternion.slerp(tilt, 1.0 - exp(-6.0 * delta))


func apply_combat_knockback(impulse: Vector3) -> void:
	# Heavy animals barely notice
	world.claim(group)
	var v: Vector3 = impulse * clampf(130.0 / (float(kind["mass_kg"]) * size), 0.0, 1.3)
	if v.length() < 1.5 or hidden:
		return
	velocity = v
	_air = true


func _fly(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	move_and_slide()
	var y: float = _footing(global_position, global_position.y)
	if velocity.y <= 0.0 and global_position.y <= y + 0.08:
		global_position.y = y
		_air = false
		moving = 0.0
		if not is_dead:
			if velocity.y < -11.0:
				health.take_damage((-velocity.y - 11.0) * 12.0, false, global_position, "fall")
			if not is_dead:
				group.on_hurt(self, world.hero_pos)
		velocity = Vector3.ZERO


func _land_strike() -> void:
	_strike_t = -1.0
	if not is_instance_valid(_prey) or absf(_prey.global_position.y - global_position.y) > 2.2:
		return
	var to: Vector3 = _flat(_prey.global_position - global_position)
	if to.length() > float(kind["reach"]) * size + 0.5 or (-global_basis.z).dot(to.normalized()) < 0.35:
		return  # dodged
	var hc := _prey.get_node_or_null("HealthComponent") as HealthComponent
	if hc == null:
		return
	hc.take_damage(float(kind["damage"]) * (2.0 if _prey is Creature else 1.0), false, _prey.global_position + Vector3.UP, "creature")
	var shove: Vector3 = to.normalized() * (9.0 if float(kind["mass_kg"]) > 1000.0 else 2.5) + Vector3.UP * 2.0
	if _prey is Creature:
		(_prey as Creature).apply_combat_knockback(shove)
	elif _prey is CharacterBody3D:
		(_prey as CharacterBody3D).velocity += shove
		GameEvents.request_shake.emit(0.35)


# Jumps aside when a speeder comes at it, and gets hit when that fails
func _mind_the_speeder(delta: float) -> void:
	_dodge_t -= delta
	var v: CharacterBody3D = world.speeder
	if v == null or world.speeder_speed < 7.0:
		return
	var rel: Vector3 = _flat(global_position - v.global_position)
	var gap: float = rel.length()
	if gap > 30.0:
		return
	var flying: Vector3 = _flat(v.velocity).normalized()
	var ahead: float = rel.dot(flying)
	var across: Vector3 = rel - flying * ahead
	var r: float = float(kind["radius"]) * size
	if gap < 1.3 + maxf(r, float(kind["length"]) * size * 0.35) and absf(v.global_position.y - global_position.y) < 2.4 and _run_over_cd <= 0.0:
		_run_over_cd = 1.5
		var at: Vector3 = global_position + Vector3.UP * 0.6
		if float(kind["mass_kg"]) * size > 1000.0:
			v.call("apply_crash_impact", -rel.normalized(), at, world.speeder_speed, v.velocity)
		health.take_damage(world.speeder_speed * 5.0, false, at, "speeder")
		apply_combat_knockback(flying * world.speeder_speed * 0.7 + Vector3.UP * 4.0)
	elif _dodge_t <= 0.0 and ahead > 0.0 and ahead < world.speeder_speed * 1.1 and across.length() < 2.2 + r:
		var out: Vector3 = across.normalized() if across.length() > 0.2 else flying.rotated(Vector3.UP, PI * 0.5)
		_dodge = global_position + out * 7.0
		_dodge_t = 0.9
		_steer_t = 0.0
		_busy = 0.0


func _on_damaged(_amount: int, _crit: bool, _pos: Vector3, tag: String) -> void:
	world.claim(group)
	if health.hp <= 0.0:
		return
	say("hurt")
	if _strike_t <= 0.0 and _busy <= 0.0:
		_play(&"hit")
		_busy = _anim.current_animation_length
	group.on_hurt(self, group.last_attacker if tag == "creature" else world.hero_pos)


func _on_died() -> void:
	# No enemy_defeated, money, XP or loot: hunting animals must not pay or count for anything
	is_dead = true
	dead_for = 0.0
	_busy = 0.0
	_under_t = 0.0
	_bound_t = 0.0
	if kind.has("bound"):
		_model.position.y = 0.0
	moving = 0.0
	say("hurt")
	_play(&"die")
	_shape.set_deferred("disabled", true)
	group.on_death(self)


func _play(clip: StringName, speed: float = 1.0) -> void:
	_anim.speed_scale = speed
	if _scrap != null:
		_scrap.visible = carrying and not clip in [&"curl", &"run"]  # held inside the ball
	if _anim.current_animation != String(clip) and not (_anim.assigned_animation == String(clip) and _anim.get_animation(clip).loop_mode == Animation.LOOP_NONE and is_dead):
		_anim.play(clip, 0.25)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
