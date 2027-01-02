extends SceneTree

# How each kind of enemy fights: how many plain blaster shots hit it when the player aims straight at it from 20 m
# without leading, and how hard it hits back at a player who just walks sideways.
# Headless with --fixed-fps 60. Fails when a kind never hurts the player, cannot be hit or runs too fast.

const SECONDS: float = 30.0

var world: Node
var hero: Node3D
var took: float = 0.0
var landed: int = 0


func _initialize() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false
	world = (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	while not world._world_built:
		await process_frame
	hero = world._hero
	hero.stats.seen_intro_cutscene = true
	hero.health.damaged.connect(func(amount: int, _c: bool, _p: Vector3, _s: String) -> void: took += amount)
	await _frames(60)
	var bad: int = 0
	for kind: String in (load("res://scripts/npcs/frontier_npc.gd") as GDScript).get("FIGHTERS"):
		bad += 0 if await _fight(kind) else 1
	print("enemy duels done, problems: %d" % bad)
	quit(0 if bad == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _process(_delta: float) -> bool:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return false


func _fight(kind: String) -> bool:
	for e in get_nodes_in_group("combat_enemies"):
		e.queue_free()
	var spot: Vector3 = world._bounty_hunt.place_position({"planet": "kessara", "region": "bone_dunes"})
	var npc: Node3D = (load("res://scenes/npcs/frontier_npc.tscn") as PackedScene).instantiate()
	npc.role = 4  # RAIDER_ENEMY
	npc.visual_variant = kind
	npc.hunter = true
	world.add_child(npc)
	npc.global_position = spot + Vector3(0, 1, 0)
	npc._home_local = npc.position
	npc._poise_t = INF  # staggering would make it an easy target
	npc.health.damaged.connect(func(_a: int, _c: bool, _p: Vector3, _s: String) -> void: landed += 1)
	hero.global_position = spot + Vector3(18, 1.5, 0)
	hero.velocity = Vector3.ZERO
	await _frames(60)
	took = 0.0
	landed = 0
	var fired: int = 0
	var dist_sum: float = 0.0
	var top: float = 0.0
	for i in int(SECONDS * 60.0):
		await physics_frame
		hero.health.reset()
		npc.health.reset()
		var to: Vector3 = npc.global_position - hero.global_position
		hero._yaw = atan2(-to.x, -to.z)
		dist_sum += to.length()
		top = maxf(top, Vector2(npc.velocity.x, npc.velocity.z).length())
		var side: String = "move_right" if i % 240 < 120 else "move_left"
		Input.action_release("move_left" if side == "move_right" else "move_right")
		Input.action_press(side)
		if i % 24 == 0:
			var aim: Vector3 = npc.global_position + Vector3.UP * 1.1
			var from: Vector3 = aim - (aim - hero.global_position - Vector3.UP * 1.4).normalized() * 20.0
			var bolt: Node3D = (load("res://scripts/combat/blaster_bolt.gd") as GDScript).new()
			world.add_child(bolt)
			bolt.setup(from, aim - from, false, 1.0, hero, 46.0)
			fired += 1
	Input.action_release("move_left")
	Input.action_release("move_right")
	print("%-14s your shots hit %3d%%   damage to you per second %5.1f   average distance %4.1f m   top speed %.1f m/s" % [kind, 100 * landed / fired, took / SECONDS, dist_sum / SECONDS / 60.0, top])
	npc.queue_free()
	return landed * 4 > fired and took > 0.0 and top < 3.6
