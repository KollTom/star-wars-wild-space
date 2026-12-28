extends SceneTree

# Comprehensive headless test runner for Star Wars: Wild Space (Milestones 0 & 1).
# Exits 0 on all pass, 1 on any failure (always counts failures manually!).
# Note: loads gameplay scripts dynamically inside test methods so Godot's --script
# bootstrap order always has [autoload] singletons (GameEvents, AudioDirector, HitStopManager) ready.

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await run_all()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s: expected %s, got %s" % [label, str(expected), str(actual)])


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL %s" % label)


func run_all() -> void:
	await process_frame
	for t: String in [
		"test_server_config",
		"test_hero_animations_and_tree",
		"test_hero_combat_and_deflect",
		"test_overlapping_hitstop_restores",
		"test_hero_camera_and_roll",
	]:
		var res: Variant = await call(t)
		if res != true:
			failed += 1
			push_error("FAIL %s: aborted with runtime error" % t)


func test_server_config() -> bool:
	var cfg: GDScript = load("res://config/server_config.gd") as GDScript
	assert_eq(cfg.get("SERVER_HOST"), "127.0.0.1", "default server host")
	assert_eq(cfg.get("SERVER_PORT"), 7777, "default server port")
	assert_eq(cfg.call("parse_host_from_args", PackedStringArray(["--server-host", "10.0.0.4"])), "10.0.0.4", "cli host override")
	assert_eq(cfg.call("parse_port_from_args", PackedStringArray(["--port", "8899"])), 8899, "cli port override")
	return true


func test_hero_animations_and_tree() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	assert_true(ps != null, "hero.tscn loads")
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	var animator: Node = hero.get("animator")
	var saber_3p: Node = hero.get("saber_3p")
	assert_true(animator != null, "hero animator created")
	assert_true(bool(animator.call("has_all_required_clips")), "all 23 required hero + saber clips exist")
	var at := animator.get("anim_tree") as AnimationTree
	assert_true(at != null and at.active, "AnimationTree active")
	assert_true(saber_3p != null, "3P lightsaber mounted on WeaponSocket.R")
	assert_true(bool(saber_3p.get("ignited")), "lightsaber ignited on spawn")

	animator.call("update_locomotion", &"saber_idle_hold")
	assert_eq(animator.call("get_current_state"), &"saber_idle_hold", "saber_idle_hold reachable")
	animator.call("update_locomotion", &"saber_run_hold")
	assert_eq(animator.call("get_current_state"), &"saber_run_hold", "saber_run_hold reachable")
	animator.call("update_locomotion", &"saber_block_idle")
	assert_eq(animator.call("get_current_state"), &"saber_block_idle", "saber_block_idle reachable")
	animator.call("play_action_oneshot", &"saber_swing_1")
	animator.call("play_action_oneshot", &"saber_deflect_high_left")
	animator.call("play_action_oneshot", &"saber_deflect_high_right")
	animator.call("play_action_oneshot", &"saber_deflect_low")

	hero.queue_free()
	await process_frame
	return true


func test_hero_combat_and_deflect() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await physics_frame

	hero.call("_start_block")
	var bolt_script := load("res://scripts/combat/blaster_bolt.gd") as GDScript
	var bolt: Node3D = bolt_script.new()
	root.add_child(bolt)
	bolt.call("setup", hero.global_position + Vector3(0.0, 1.3, -2.0), Vector3(0.0, 0.0, 1.0), true, 12.0, null, 28.0)

	var deflected: bool = bool(hero.call("try_deflect_bolt", bolt, hero.global_position + Vector3(0.0, 1.3, -0.5)))
	assert_true(deflected, "lightsaber deflects incoming blaster bolt")
	assert_true(bool(bolt.get("is_deflected")), "bolt marked deflected")
	assert_true(bool(bolt.get("is_perfect_deflect")), "timed RMB deflect triggers perfect deflect")
	var vel: Vector3 = bolt.get("velocity")
	assert_true(vel.z < 0.0, "deflected bolt reverses toward aim forward (-Z)")
	assert_true(float(bolt.get("damage")) > 20.0, "perfect deflect boosts bolt damage")

	var hsm := root.get_node_or_null("HitStopManager")
	if hsm != null:
		hsm.call("reset_immediately")

	hero.call("_end_block")
	hero.call("queue_saber_attack")
	assert_eq(hero.get("_combo_step"), 1, "combo step 1")
	hero.set("_attack_timer", 0.0)
	hero.call("queue_saber_attack")
	assert_eq(hero.get("_combo_step"), 2, "combo step 2")
	hero.set("_attack_timer", 0.0)
	hero.call("queue_saber_attack")
	assert_eq(hero.get("_combo_step"), 3, "combo step 3 heavy cleave")

	bolt.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_overlapping_hitstop_restores() -> bool:
	var hsm := root.get_node_or_null("HitStopManager")
	assert_true(hsm != null, "HitStopManager autoload registered")
	hsm.call("hit_stop", 0.06, 0.1)
	await create_timer(0.02, true, false, true).timeout
	hsm.call("hit_stop", 0.06, 0.1)
	await create_timer(0.11, true, false, true).timeout
	assert_eq(Engine.time_scale, 1.0, "overlapping hit-stop restores time_scale to 1.0")
	return true


func test_hero_camera_and_roll() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	assert_eq(hero.get("is_first_person"), false, "starts in 3P camera")
	assert_true((hero.get("cam_3p") as Camera3D).current, "3P camera is current")
	hero.call("toggle_camera_mode")
	assert_eq(hero.get("is_first_person"), true, "toggles to 1P camera")
	assert_true((hero.get("cam_1p") as Camera3D).current, "1P camera is current")
	hero.call("toggle_camera_mode")
	assert_eq(hero.get("is_first_person"), false, "toggles back to 3P")

	var rolled: bool = bool(hero.call("try_dodge_roll"))
	assert_true(rolled, "dodge roll executes")
	assert_true(bool(hero.get("is_rolling")), "hero enters rolling state")
	assert_true(bool((hero.get("health") as Node).get("invulnerable")), "dodge roll grants i-frames")
	hero.queue_free()
	await process_frame
	return true
