extends SceneTree

# How hard is each bounty? A clumsy stand-in player with a gear level that fits the tier fights every ground target.
# "damage" is what they took compared to their full health: above 1.0 they would have needed healing or died.
# Headless with --fixed-fps 60; target ids, "saber" and "rounds=N" after "--". Prints numbers, only a stuck fight is a failure.

const HERO_HP: Array[float] = [182.0, 236.0, 308.0]  # by danger
const GEAR: Array[float] = [1.0, 1.35, 1.8]
const TIME_LIMIT: float = 150.0  # Ash Marrow and Nyx Orla may flee into the woods, where this player often loses them

var world: Node
var hero: Node3D
var hunt: Node
var shots: int = 0
var took: float = 0.0
var fired: int = 0
var landed: int = 0
var hits: Dictionary = {}


func _initialize() -> void:
	var ids := PackedStringArray()
	var saber: bool = false
	var rounds: int = 1
	for a in OS.get_cmdline_user_args():
		if a == "saber":
			saber = true
		elif a.begins_with("rounds="):
			rounds = int(a.trim_prefix("rounds="))
		else:
			ids.append(a)
	await process_frame
	RenderingServer.render_loop_enabled = false
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	hunt = world._bounty_hunt
	hero.stats.seen_intro_cutscene = true
	world.child_entered_tree.connect(func(n: Node) -> void:
		(func() -> void:
			shots += 1 if is_instance_valid(n) and n.get("shooter") != hero and n.get("is_enemy_bolt") == true else 0
			fired += 1 if is_instance_valid(n) and n.get("shooter") == hero else 0).call_deferred())
	root.get_node("GameEvents").hit_confirmed.connect(func(_crit: bool) -> void: landed += 1)
	hero.health.damaged.connect(func(amount: int, _c: bool, _p: Vector3, src: String) -> void:
		took += amount
		hits[src] = int(hits.get(src, 0)) + 1)
	await _frames(60)
	var stuck: int = 0
	for t: Dictionary in (load("res://scripts/rpg/bounty_system.gd") as GDScript).get("TARGETS"):
		if not t.has("ties") and (ids.is_empty() or ids.has(str(t["id"]))):
			for r in rounds:
				stuck += 0 if await _duel(t, saber) else 1
	print("duels done, stuck: %d" % stuck)
	quit(0 if stuck == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return false


func _duel(t: Dictionary, saber: bool) -> bool:
	var tier: int = int(t["danger"]) - 1
	if world._current_system_planet != str(t["planet"]):
		world._switch_active_planet_surface(str(t["planet"]))
		await _frames(30)
	hunt._clear_squad()
	hero.stats.bounty_log = {}
	_take(str(t["id"]))
	hero.global_position = hunt.place_position(t) + Vector3(0, 1, 0)
	await _frames(30)  # the land there gets solid
	hero.global_position = _start(hunt.place_position(t))
	hero.velocity = Vector3.ZERO
	hero._custom_dps_mult = GEAR[tier]
	hero.switch_weapon(hero.WeaponMode.LIGHTSABER if saber else hero.WeaponMode.BLASTER)
	await _frames(30)
	hero._custom_dps_mult = GEAR[tier]
	shots = 0
	fired = 0
	landed = 0
	took = 0.0
	hits = {}
	var secs: float = 0.0
	var clock: float = 0.0
	var aim_off := Vector2.ZERO
	var strafe: float = 1.0
	var hints: Dictionary = {}
	var was := Vector3.INF  # where the player stood a second ago
	var round_it: float = 0.0  # walks round what is in the way until then
	var around: float = 1.4
	while hunt._npc != null and secs < TIME_LIMIT:
		await physics_frame
		hero.health.reset()  # nobody dies here, the damage is only counted
		secs += 1.0 / 60.0
		clock -= 1.0 / 60.0
		if clock <= 0.0:
			clock = randf_range(0.5, 1.2)
			strafe = -strafe if randf() < 0.6 else strafe
			aim_off = Vector2(randfn(0.0, 0.035), randfn(0.0, 0.02))
		var foe: Node3D = _pick_foe()
		if foe == null:
			continue
		if hunt._npc != null and hunt._npc.brain.hint != "":
			hints[hunt._npc.brain.hint.left(24)] = true
		var to: Vector3 = foe.global_position - hero.global_position
		var dist: float = Vector2(to.x, to.z).length()
		# People turn quickly but not instantly, and never aim perfectly
		hero._yaw = lerp_angle(hero._yaw, atan2(-to.x, -to.z) + aim_off.x + (around if secs < round_it else 0.0), 0.13)
		hero._pitch = lerpf(hero._pitch, atan2(to.y - 0.3, dist) + aim_off.y, 0.13)
		var near: float = 2.4 if saber else 9.0
		if int(secs * 60.0) % 60 == 0:
			if was.distance_to(hero.global_position) < 1.0 and dist > near and not foe.brain.sees_target:
				round_it = secs + randf_range(1.5, 4.0)
				around = -signf(around) * randf_range(1.0, 1.8)
			was = hero.global_position
		_hold("move_forward", dist > near + (0.0 if saber else 6.0))
		_hold("move_back", not saber and dist < near)
		_hold("move_right", strafe > 0.0 and dist > near * 0.5)
		_hold("move_left", strafe < 0.0 and dist > near * 0.5)
		_hold("sprint", dist > near + (2.5 if saber else 9.0))
		if saber:
			if dist < 3.2:
				hero._end_block()
				hero.queue_saber_attack()
			elif hero.is_blocking != (dist < 12.0 and fmod(secs, 2.0) < 0.8):
				if hero.is_blocking:
					hero._end_block()
				else:
					hero._start_block()
		elif dist < 45.0 and foe.brain.sees_target and fmod(secs, 2.0) < 1.3:
			hero.fire_blaster()
	for a in ["move_forward", "move_back", "move_right", "move_left", "sprint"]:
		_hold(a, false)
	print("%-15s danger %d  %5.1f s  damage %.2f  shots at you %d, hits %s  %s%s" % [t["id"], tier + 1, secs, took / HERO_HP[tier], shots, hits, "" if saber else "your shots that hit: %d%%  " % (100 * landed / maxi(fired, 1)), hints.keys()])
	await _frames(60)
	return secs < TIME_LIMIT


# As far away as there is a place that sees the target: this player only walks straight on and finds no way round a wall
func _start(at: Vector3) -> Vector3:
	for far: float in [45.0, 35.0, 25.0, 15.0]:
		for i in 12:
			var p: Vector3 = at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * far
			p.y = world._heat_sys._ground_height(p.x, p.z) + 1.0
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP, at + Vector3.UP * 1.4, 1)
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(ray)
			if absf(p.y - at.y) < 8.0 and (hit.is_empty() or hit["position"].distance_to(ray.to) < 0.5):  # something thin may stand in the middle
				return p
	return at + Vector3(45, 1, 0)


# Guards first when they are the point, otherwise whoever is closest
func _pick_foe() -> Node3D:
	var all: Array = hunt._squad.filter(func(g: Variant) -> bool: return is_instance_valid(g) and not g.health_is_gone())
	if hunt._npc != null and not (hunt._npc.brain._trick == "shield" and not all.is_empty()):
		all.append(hunt._npc)
	all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(hero.global_position) < b.global_position.distance_to(hero.global_position))
	return all[0] if not all.is_empty() else null


func _hold(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


# The bounty as if just taken at the board, and nothing else
func _take(id: String, extra: Dictionary = {}) -> void:
	var bs := load("res://scripts/rpg/bounty_system.gd") as GDScript
	var m: Dictionary = bs.call("mission_for", hero.stats, bs.call("get_target", id))
	m.merge(extra)
	hero.stats.active_missions.assign([m])
