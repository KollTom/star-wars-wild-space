class_name DarthVaderBoss
extends CharacterBody3D

# Darth Vader in the Obsidian Sanctum. A readable melee duel:
#   - his guard takes most of the damage until he finishes a combo or gets parried, then he is open
#   - normal swings can be blocked or parried with a lightsaber, red-glowing ones must be dodged
#   - from half health on he throws his saber and drags the hero in, in the last third he fights faster

signal said(line: String)

var waiting: bool = false  # lets the scene before the duel finish
var hunter: bool = false  # on the Death Star: comes after the hero and can only be held up, not beaten

enum State { WAIT, STALK, WINDUP, RECOVER, THROW, PULL, DEAD }

const MODEL := preload("res://assets/models/characters/darth_vader.glb")
const REACH: float = 3.1
const WAKE_DIST: float = 19.0
const GIVE_UP_DIST: float = 48.0
const WALK: float = 3.1
const HUNT: float = 5.2  # a hero who sprints gets away
const GUARD_MULT: float = 0.3
# clip, windup seconds, damage, red (cannot be blocked)
const LIGHT_1 := [&"saber_swing_1", 0.48, 13.0, false]
const LIGHT_2 := [&"saber_swing_2", 0.36, 13.0, false]
const HEAVY := [&"saber_swing_3", 0.85, 27.0, true]

var health: HealthComponent
var net: Dictionary = {}  # co-op, see FightSync
var state: State = State.WAIT
var _hero: Node3D
var _home: Vector3
var _anim: HeroAnimator
var _saber: Lightsaber
var _warn: OmniLight3D
var _t: float = 0.0
var _combo: Array = []
var _special_cd: float = 9.0
var _phase: int = 1
var _thrown: Lightsaber
var _throw_t: float = 0.0
var _throw_from: Vector3
var _throw_to: Vector3
var _throw_hits: int = 0


func _ready() -> void:
	name = "DarthVader"
	collision_layer = 1 << 3
	collision_mask = (1 << 0) | (1 << 1)
	add_to_group("combat_enemies")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 2.05
	col.shape = cap
	col.position.y = 1.03
	add_child(col)
	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = 1500.0
	health.damage_mult = _guard()
	add_child(health)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	var body := MODEL.instantiate() as Node3D
	body.scale = Vector3.ONE * 1.08
	add_child(body)
	_anim = HeroAnimator.new()
	add_child(_anim)
	_anim.setup(body)
	var skel: Array = body.find_children("*", "Skeleton3D", true, false)
	var hand := BoneAttachment3D.new()
	hand.bone_name = "WeaponSocket.R"
	(skel[0] as Skeleton3D).add_child(hand)
	_saber = _make_saber()
	hand.add_child(_saber)
	_warn = OmniLight3D.new()
	_warn.light_color = Color(1.0, 0.08, 0.05)
	_warn.light_energy = 0.0
	_warn.omni_range = 7.0
	_warn.position = Vector3(0.0, 1.6, -0.7)
	add_child(_warn)


func _make_saber() -> Lightsaber:
	var s := Lightsaber.new()
	s.blade_color = Color(1.0, 0.07, 0.05)
	s.set_owner_body(self)
	return s


func _guard() -> float:
	return 0.0 if hunter else GUARD_MULT


func is_fighting() -> bool:
	return state != State.WAIT and state != State.DEAD


func _physics_process(delta: float) -> void:
	if _home == Vector3.ZERO:
		_home = position
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	velocity.x = 0.0
	velocity.z = 0.0
	_tick_thrown(delta)
	if FightSync.is_mirror(self):
		return
	_hero = FightSync.hero_for(self)
	if state != State.DEAD and _hero != null:
		_think(delta)
	move_and_slide()


func _think(delta: float) -> void:
	var to: Vector3 = _hero.global_position - global_position
	to.y = 0.0
	var dist: float = to.length()
	if state == State.WAIT:
		_anim.update_locomotion(&"idle_unarmed")
		if (dist < WAKE_DIST or hunter) and not waiting and _hero.get("is_downed") != true:
			state = State.RECOVER
			_t = 1.6
			_saber.set_ignited(true)
			AudioDirector.play_sfx_3d("saber_ignite", global_position, 2.0, 0.0, 60.0)
			said.emit("You have cost the Empire enough. You will not leave this station." if hunter else "You should not have come here.")
		return
	if hunter and _hero.get("is_downed") == true:
		_open_up(2.0)
		_anim.update_locomotion(&"saber_idle_hold")
		return
	if not hunter and dist > GIVE_UP_DIST or _hero.get("is_downed") == true:
		_reset()
		return
	_t -= delta
	_special_cd -= delta
	var turn: float = 9.0 if state == State.STALK else 3.5
	var next: Vector3 = to
	if hunter and DeathStar.now != null and dist > 6.0:
		next = DeathStar.now.next_point(global_position, _hero.global_position) - global_position
		next.y = 0.0
	if dist > 0.1 and state != State.RECOVER:
		rotation.y = lerp_angle(rotation.y, atan2(-next.x, -next.z), 1.0 - exp(-turn * delta))
	match state:
		State.STALK:
			if _special_cd <= 0.0 and (_phase >= 2 or hunter and _sees_hero()) and dist > 4.0:
				_start_special(dist)
			elif dist > REACH * 0.8:
				var v: Vector3 = next.normalized() * (HUNT if hunter else WALK * (1.35 if _phase == 3 else 1.0))
				velocity.x = v.x
				velocity.z = v.z
				_anim.update_locomotion(&"saber_run_hold")
			else:
				_combo = _pick_combo()
				_next_swing()
		State.WINDUP:
			_warn.light_energy = 6.0 if bool(_combo[0][3]) else 0.0
			if _t <= 0.0:
				_strike(dist, to)
		State.PULL:
			var pull: Vector3 = (global_position - _hero.global_position)
			pull.y = 0.0
			if dist > 2.4 and not _hero is RemoteHero:
				_hero.velocity = pull.normalized() * 13.0 + Vector3.UP * 1.5
			if _t <= 0.0 or dist <= 2.4:
				_combo = [HEAVY]
				_next_swing()
		State.THROW:
			if _t <= 0.0:
				_open_up(1.1)
		State.RECOVER:
			_anim.update_locomotion(&"saber_idle_hold")
			if _t <= 0.0:
				health.damage_mult = _guard()
				state = State.STALK


func _sees_hero() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, _hero.global_position + Vector3.UP * 1.3, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _pick_combo() -> Array:
	match randi() % (3 if _phase == 1 else 4):
		0:
			return [LIGHT_1, LIGHT_2]
		1:
			return [LIGHT_1, HEAVY]
		2:
			return [LIGHT_1, LIGHT_2, LIGHT_1]
	return [LIGHT_2, LIGHT_1, HEAVY]


func _next_swing() -> void:
	state = State.WINDUP
	var speed: float = 1.25 if _phase == 3 else 1.0
	_t = float(_combo[0][1]) / speed
	_anim.update_locomotion(&"saber_idle_hold")
	# The clip's hit comes about a third in, so start it a little before the strike
	_anim.play_action_oneshot(_combo[0][0], false, 0.08, 0.16, 0.75 * speed)
	FightSync.act(self, "clip", _combo[0][0], 0.75 * speed)


func _strike(dist: float, to: Vector3) -> void:
	var swing: Array = _combo.pop_front()
	_warn.light_energy = 0.0
	AudioDirector.play_sfx_3d("saber_swing_heavy", global_position, 1.0, 0.08, 50.0)
	var in_front: bool = dist < 0.6 or (-global_basis.z).dot(to / dist) > 0.35
	if dist <= REACH and in_front and absf(_hero.global_position.y - global_position.y) < 2.2:
		if hit_hero(self, _hero, float(swing[2]), bool(swing[3])):
			on_parried()
			return
	if _combo.is_empty():
		_open_up(1.7 if _phase < 3 else 1.3)
	else:
		_next_swing()


func on_parried() -> void:
	_open_up(2.2)
	said.emit(["Impressive.", "You have been trained well.", "Most impressive."][randi() % 3])


# A saber blow on the hero, who can roll, block or parry it (not when red). True when it was parried.
static func hit_hero(attacker: Node3D, _hero: Node3D, damage: float, red: bool) -> bool:
	if _hero is RemoteHero:
		FightSync.strike(attacker, _hero, "saber", damage, red)
		return false  # FightSync calls on_parried() if they do
	var global_position: Vector3 = attacker.global_position
	if _hero.get("is_rolling") == true or _hero.health.invulnerable:
		return false
	var saber_up: bool = _hero.weapon_mode == HeroController.WeaponMode.LIGHTSABER and _hero.has_force_access()
	var facing: bool = (-_hero.global_basis.z).dot((global_position - _hero.global_position).normalized()) > 0.2
	if not red and saber_up and facing:
		if _hero._deflect_window_timer > 0.0:
			AudioDirector.play_sfx("saber_deflect_perfect", 0.0, 0.04)
			HitStopManager.hit_stop(0.07)
			return true
		if _hero.is_blocking:
			_hero.spend_stamina(17.0)
			AudioDirector.play_sfx("saber_deflect_block", 0.0, 0.06)
			_hero.add_trauma(0.3)
			_hero.velocity += (_hero.global_position - global_position).normalized() * 5.0
			return false
	_hero.health.take_damage(damage, red, _hero.global_position + Vector3.UP * 1.2, "lightsaber")
	_hero.add_trauma(0.7 if red else 0.4)
	_hero.velocity += ((_hero.global_position - global_position).normalized() + Vector3.UP * 0.4) * (11.0 if red else 5.0)
	return false


func _open_up(sec: float) -> void:
	state = State.RECOVER
	_t = sec
	_combo = []
	_warn.light_energy = 0.0
	health.damage_mult = 0.0 if hunter else 1.0


func _start_special(dist: float) -> void:
	_special_cd = 11.0 if _phase == 2 else 7.5
	_anim.play_action_oneshot(&"force_push", false, 0.06, 0.2, 0.8)
	FightSync.act(self, "clip", &"force_push", 0.8)
	if randf() < 0.5 and dist < 16.0 and not hunter:
		state = State.PULL
		_t = 1.3
		AudioDirector.play_sfx_3d("force_push", global_position, 3.0, 0.0, 60.0)
		_warn.light_energy = 6.0
		said.emit("There is no escape.")
	else:
		state = State.THROW
		_t = 1.7
		var from: Vector3 = global_position + Vector3.UP * 1.3
		throw_saber(from, from + (_hero.global_position + Vector3.UP * 1.0 - from).limit_length(17.0) * 1.15)


func throw_saber(from: Vector3, to: Vector3) -> void:
	_throw_t = 0.0
	_throw_hits = 0
	_throw_from = from
	_throw_to = to
	_saber.set_ignited(false, true)
	_saber.visible = false
	if is_instance_valid(_thrown):
		_thrown.queue_free()
	_thrown = _make_saber()
	get_parent().add_child(_thrown)
	_thrown.set_ignited(true, true)
	AudioDirector.play_sfx_3d("saber_swing_heavy", global_position, 3.0, 0.0, 60.0)
	FightSync.act(self, "throw", from, to)


# Co-op: another game thinks for him. pulls: he drags this player in.
func follow(new_state: int, loco: StringName, warn: float, lit: bool, pulls: bool) -> void:
	state = new_state as State
	_anim.update_locomotion(loco)
	_warn.light_energy = warn
	if _saber.ignited != lit and not is_instance_valid(_thrown):
		_saber.set_ignited(lit)
	var hero := get_tree().get_first_node_in_group("player") as HeroController
	if state == State.PULL and pulls and hero.global_position.distance_to(global_position) > 2.4:
		hero.velocity = EnemyBrain._flat(global_position - hero.global_position).normalized() * 13.0 + Vector3.UP * 1.5


# This game thinks for him from now on
func take_over() -> void:
	var part: float = health.hp / health.max_hp
	_phase = 1 if part >= 0.62 else (2 if part >= 0.3 else 3)
	if is_fighting():
		_open_up(1.0)


func _tick_thrown(delta: float) -> void:
	if not is_instance_valid(_thrown):
		return
	_throw_t += delta / 1.5
	var out: float = sin(minf(_throw_t, 1.0) * PI)
	_thrown.global_position = _throw_from.lerp(_throw_to, out)
	_thrown.rotation = Vector3(PI * 0.5, _throw_t * 34.0, 0.0)
	# One chance to hit on the way out and one on the way back
	var leg: int = 0 if _throw_t < 0.5 else 1
	var hero := get_tree().get_first_node_in_group("player") as Node3D  # in co-op every game looks after its own hero
	if _throw_hits <= leg and hero != null and _thrown.global_position.distance_to(hero.global_position + Vector3.UP * 1.0) < 1.4:
		_throw_hits = leg + 1
		hit_hero(self, hero, 17.0, false)
	if _throw_t >= 1.0:
		_thrown.queue_free()
		_thrown = null
		if state != State.DEAD:
			_saber.visible = true
			_saber.set_ignited(true, true)


func _on_damaged(_amount: int, _crit: bool, pos: Vector3, _src: String) -> void:
	if health.damage_mult < 1.0 and _saber.visible:
		_saber.trigger_deflect_flash(pos, false)
	var part: float = health.hp / health.max_hp
	if _phase == 1 and part < 0.62:
		_phase = 2
		_special_cd = 1.0
		said.emit("The Force is with you. But you are not a Jedi yet.")
	elif _phase == 2 and part < 0.3:
		_phase = 3
		_special_cd = 0.5
		said.emit("I will end this now.")


func _on_died() -> void:
	state = State.DEAD
	var ours: bool = FightSync.on_death(self)
	collision_layer = 0
	_warn.light_energy = 0.0
	if is_instance_valid(_thrown):
		_thrown.queue_free()
	_saber.visible = true
	_saber.set_ignited(false)
	_anim.update_locomotion(&"crouch_idle")
	if ours:
		said.emit("This is not over. The dark side has only just learned your name.")
		GameEvents.enemy_defeated.emit("boss", "ignis", global_position)
	HitStopManager.hit_stop(0.2)
	# He does not die here: his shuttle pulls him out in the smoke
	get_tree().create_timer(7.0).timeout.connect(func() -> void:
		VehicleCrashFX.spawn_impact_vfx(get_parent(), global_position + Vector3.UP, "hard")
		queue_free())


func _reset() -> void:
	state = State.WAIT
	_phase = 1
	_combo = []
	_warn.light_energy = 0.0
	position = _home
	_saber.visible = true
	_saber.set_ignited(false)
	health.damage_mult = _guard()
	health.reset()
