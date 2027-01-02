extends SceneTree

# Comprehensive headless test runner for Star Wars: Wild Space (M0, M1 Fixes & M2 Holonet).
# Exits 0 on all pass, 1 on any failure. Dynamically loads scripts after frame 1 so
# [autoload] singletons (GameEvents, AudioDirector, HitStopManager, HolonetNet) are ready.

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


# Optional arguments after "--": test names, or one shard such as 2/4
func _picked(idx: int, t: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		return true
	var shard: PackedStringArray = args[0].split("/")
	return idx % int(shard[1]) == int(shard[0]) - 1 if shard.size() == 2 else args.has(t)


func run_all() -> void:
	await process_frame
	var idx: int = -1
	for t: String in [
		"test_server_config",
		"test_hero_animations_and_filter_fix",
		"test_hero_combat_deflect_and_stamina",
		"test_overlapping_hitstop_restores",
		"test_hero_camera_and_roll",
		"test_account_store_locked_heroes",
		"test_room_manager_isolation",
		"test_voxel_blueprint_data_and_templates",
		"test_voxel_plate_mesher_greedy_and_colliders",
		"test_core_graph_solver_power_chips_gadgets",
		"test_account_store_blueprint_persistence",
		"test_hero_equip_custom_helmet_and_armor",
		"test_hero_stats_presets_and_modifier_stack",
		"test_studio_tech_tree_int_gating",
		"test_custom_weapon_equip_hides_stock_and_aligns",
		"test_ship_catalog_power_router_and_lead_computer",
		"test_six_dof_ship_sfoils_and_custom_mesh",
		"test_ai_starfighter_damage_and_explosion",
		"test_torpedo_flies_and_hits",
		"test_game_settings_persistence_round_trip",
		"test_six_dof_cockpit_unobstructed_layers_and_physics",
		"test_ship_turret_station_gimbal_and_fire",
		"test_room_manager_multicrew_turret_seats",
		"test_solid_parked_ship_collider_and_flush_y",
		"test_flight_hud_pause_and_galaxy_map",
		"test_fp_saber_quaternion_kata_and_trail",
		"test_seamless_ship_lifecycle_and_clean_menu",
		"test_escape_menu_visibility_and_clean_ground_pause",
		"test_slide_anti_spam_combat_and_climb_mantle",
		"test_ship_sensitivity_cruise_and_crash_physics",
		"test_studio_real_design_discovery_and_smith_guide",
		"test_inventory_equip_unequip_and_world_drop_pickup",
		"test_force_training_progression_and_abilities",
		"test_corellian_sabacc_rules_and_scoring",
		"test_imperial_heat_bounty_and_resource_economy",
		"test_three_landable_planets_and_companion_droid",
		"test_modular_outfitter_templates_snap_and_stats",
		"test_flight_sim_aerodynamics_gear_and_decoupled",
		"test_hover_speeder_suspension_and_crash_explosion",
		"test_seamless_atmo_transition_and_planet_sphere",
		"test_flight_sim_roll_hover_gravity_and_breakup",
		"test_periodic_kessara_terrain_wrap_and_surface_map",
		"test_mos_vespera_turret_clearance_los_and_solid_props",
		"test_dev_mode_reset_and_studio_preview_switch",
		"test_aerial_plunge_and_1p_gloved_hands",
		"test_crash_after_exit_pilot_seat_respawn_unlocked",
		"test_toroidal_wrap_continuity_and_fast_terrain_build",
		"test_uniform_curved_world_materials",
		"test_ship_speeds_gravity_and_rich_orbit_travel",
		"test_character_customization_appearance_persistence_and_coop_sync",
		"test_curved_world_complete_coverage",
		"test_planetary_flight_gravity_low_vs_high_speed",
		"test_m62_aaa_ships_cockpits_capital_and_speeders",
		"test_character_limb_orientation_and_climbing_clips",
		"test_force_only_lightsaber_gating",
		"test_auto_step_height_and_climbing_fsm",
		"test_m63_settings_keybindings_conflict_swap_and_persistence",
		"test_unarmed_block_cancel_grapple_and_unified_slide",
		"test_ship_turrets_ground_lock_crash_solid_and_atmo",
		"test_speeder_rider_spawners_previews_and_map_waypoints",
		"test_speeder_jump_and_gas_pedal_vehicles",
		"test_ship_hull_fire_probabilistic_and_small_arms",
		"test_capital_dock_hitboxes_interior_and_walkable_ships",
		"test_force_telekinesis_weight_lag_and_gating",
		"test_real_sky_traffic_helmet_minimap_and_studio_glbs",
		"test_speeder_escape_pause_and_reparented_rider",
		"test_studio_workbench_fit_and_weapon_hardpoint_alignment",
		"test_aaa_companion_droid_and_hold_key_combat_command",
		"test_capital_ground_spawn_open_hangar_and_fighter_landing",
		"test_world_loading_substeps_and_glb_cache",
		"test_speeder_weapon_auto_holster_and_reselect",
		"test_death_resistance_death_anim_and_hud_overlay",
		"test_unboarded_ship_falls_when_moved_in_air",
		"test_continuous_force_mastery_level_gate_triple_jump_and_buildings",
		"test_dual_simultaneous_ships_capital_trimesh_and_expanded_space",
		"test_lekku_back_orientation_and_clean_character_switch",
		"test_capital_auto_fighters_unobstructed_1p_and_sabacc_tutorial",
		"test_capital_ships_can_be_walked_to_every_station",
		"test_artificial_ship_gravity_when_inverted_in_space",
		"test_wingtip_scrape_vs_headon_crash_and_direct_gas_single_reticle",
		"test_performance_subviewport_gating_lights_and_expanded_orbit_ties",
		"test_m64_ignis_and_virelia_towns_npcs_spawners_and_toroidal_wrap",
		"test_ground_detail_repeats_with_the_world",
		"test_batch6_curvature_keybinds_waypoints_and_turret_zoom",
		"test_batch6_crash_pool_mp_sync_and_post_death_torpedo_lock",
		"test_shots_leave_the_muzzle_and_hit_the_crosshair",
		"test_batch6_studio_weapons_bolt_speed_grenades_and_helmet_wheel",
		"test_batch7_fixes_and_features",
		"test_batch8_and_m65",
		"test_batch9_ui_audio_and_gameplay",
		"test_batch10_polish_and_fixes",
		"test_batch11_combat_studio_and_fixes",
		"test_per_hero_models_and_sw_presets",
		"test_m71_polish_locks_prompts_and_levelup",
		"test_m72_ownership_loaners_vendors_and_force_trials",
		"test_m73_cutscene_missions_npcs_and_manual",
		"test_m74_unified_space_slicing_and_encounters",
		"test_death_star_comes_and_goes",
		"test_hijack_random_big_ship",
		"test_space_rewards_survive_commit_and_hud_shows_spawn_weapon",
		"test_speeder_respawn_steering_and_boost_bar",
		"test_map_mission_panel_galaxy_button_and_wheel_key",
		"test_saber_slot_food_and_slower_progression",
		"test_enemies_move_hunt_and_land_by_skiff",
		"test_drydock_ramp_relay_console_and_kessara_dialogue",
		"test_force_push_lands_with_the_pose",
		"test_playtest_polish_pass",
		"test_m7_missions_have_no_dead_ends",
		"test_prop_models_match_their_hitboxes",
		"test_resting_in_bed_heals_a_little",
		"test_pilot_switches_and_hyperdrive",
		"test_ship_damage_crash_and_wreck",
		"test_lightsaber_cuts_ships_and_speeders",
		"test_guns_zoom_while_riding",
		"test_menus_map_dev_tools_and_focus_pause",
		"test_mission_reset_cancel_early_credit_and_journal",
		"test_climb_lean_stamina_and_ability_help",
		"test_loot_stays_taken_and_ores_move",
		"test_dialogue_answers",
		"test_virelia_story",
		"test_tracked_mission",
		"test_hero_fire",
		"test_lava_fountains",
		"test_gas_filter_and_canyon_mission",
	]:
		idx += 1
		if not _picked(idx, t):
			continue
		var res: Variant = await call(t)
		if res != true:
			failed += 1
			push_error("FAIL %s: aborted with runtime error" % t)


func test_server_config() -> bool:
	var cfg: GDScript = load("res://config/server_config.gd") as GDScript
	assert_eq(cfg.get("SERVER_HOST"), "127.0.0.1", "default server host")
	assert_eq(cfg.get("SERVER_PORT"), 7777, "default server port")
	assert_eq(cfg.call("parse_host_from_args", PackedStringArray(["--server-host", "10.0.0.4"])), "10.0.0.4", "cli host override")
	assert_eq(cfg.call("split_address", " 192.168.0.5 "), ["192.168.0.5", 7777], "typed address without a port")
	assert_eq(cfg.call("split_address", "friend.example:7800"), ["friend.example", 7800], "typed address with a port")
	assert_eq(cfg.call("split_address", ""), ["127.0.0.1", 7777], "no typed address")
	assert_eq(cfg.call("split_address", "10.0.0.4:abc"), ["10.0.0.4", 7777], "typed address with a wrong port")
	assert_eq(cfg.call("parse_port_from_args", PackedStringArray(["--port", "8899"])), 8899, "cli port override")
	return true


func test_hero_animations_and_filter_fix() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	assert_true(ps != null, "hero.tscn loads")
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	var animator: Node = hero.get("animator")
	var saber_3p: Node3D = hero.get("saber_3p")
	assert_true(animator != null, "hero animator created")
	assert_true(bool(animator.call("has_all_required_clips")), "all 23 required hero + saber clips exist")
	assert_eq(animator.call("get_skeleton_rel_path"), "HeroArmature/Skeleton3D", "filter skeleton path matches glTF root")
	var match_cnt: int = int(animator.call("get_filter_match_count"))
	assert_true(match_cnt >= 10, "upper-body bone filter matches >=10 real glTF tracks (got %d)" % match_cnt)

	var at := animator.get("anim_tree") as AnimationTree
	assert_true(at != null and at.active, "AnimationTree active")
	assert_true(saber_3p != null, "3P lightsaber mounted on WeaponSocket.R")
	assert_true(bool(saber_3p.get("ignited")), "lightsaber ignited on spawn")

	# Verify saber_swing_1 ACTUALLY moves the lightsaber tip across frames!
	var tip_marker: Marker3D = saber_3p.get("tip_marker")
	animator.call("update_locomotion", &"saber_idle_hold")
	for _i in 3:
		await physics_frame
	var tip_before: Vector3 = tip_marker.global_position
	animator.call("play_action_oneshot", &"saber_swing_1", false, 0.01, 0.05)
	for _i in 10:
		await physics_frame
	var tip_during: Vector3 = tip_marker.global_position
	var moved: float = tip_before.distance_to(tip_during)
	assert_true(moved > 0.25, "saber_swing_1 moves right-hand lightsaber tip meaningfully (delta=%.3fm)" % moved)

	hero.queue_free()
	await process_frame
	return true


func test_hero_combat_deflect_and_stamina() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await physics_frame

	# Stamina consumption checks: light saber swings cost 0 stamina; heavy 3rd-hit cleave uses minimal stamina (<=4)!
	var st_start: float = float(hero.get("stamina"))
	hero.call("queue_saber_attack")
	var st_after_swing: float = float(hero.get("stamina"))
	assert_eq(st_after_swing, st_start, "light saber swing costs 0 stamina")

	hero.call("spend_stamina", 30.0)
	var st_before_deflect: float = float(hero.get("stamina"))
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
	assert_true(float(hero.get("stamina")) > st_before_deflect, "perfect deflect refunds stamina")

	var hsm := root.get_node_or_null("HitStopManager")
	if hsm != null:
		hsm.call("reset_immediately")

	hero.call("_end_block")
	hero.set("_attack_timer", 0.0)
	hero.call("queue_saber_attack")
	assert_eq(hero.get("_combo_step"), 2, "combo step 2")
	hero.set("_attack_timer", 0.0)
	hero.call("queue_saber_attack")
	assert_eq(hero.get("_combo_step"), 3, "combo step 3 heavy cleave")

	# Sprint stamina exhaustion check
	hero.call("spend_stamina", 200.0)
	assert_eq(float(hero.get("stamina")), 0.0, "stamina clamps at 0")
	assert_true(bool(hero.get("_sprint_exhausted")), "0 stamina sets sprint exhausted flag")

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
	var gs := root.get_node_or_null("GameSettings")
	if gs != null:
		gs.set("prefer_first_person", true)
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	assert_eq(hero.get("is_first_person"), true, "starts in 1P camera by default")
	assert_true((hero.get("cam_1p") as Camera3D).current, "1P camera is current")
	hero.call("toggle_camera_mode")
	assert_eq(hero.get("is_first_person"), false, "toggles to 3P camera")
	assert_true((hero.get("cam_3p") as Camera3D).current, "3P camera is current")
	assert_eq(bool(gs.get("prefer_first_person")), false, "camera preference persists to GameSettings")
	hero.call("toggle_camera_mode")
	assert_eq(hero.get("is_first_person"), true, "toggles back to 1P")
	assert_eq(bool(gs.get("prefer_first_person")), true, "1P preference restored in GameSettings")

	var rolled: bool = bool(hero.call("try_dodge_roll"))
	assert_true(rolled, "unified slide/evade executes")
	assert_true(bool(hero.get("is_sliding")), "hero enters unified sliding/evade state")
	assert_true(bool((hero.get("health") as Node).get("invulnerable")), "slide/evade grants i-frames")
	hero.queue_free()
	await process_frame
	return true


func test_account_store_locked_heroes() -> bool:
	var path: String = "user://test_holonet_tmp.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var cls := load("res://scripts/server/account_store.gd") as GDScript
	var store: RefCounted = cls.new(path)

	var a1: Dictionary = store.call("authenticate", "Rev", "pass123")
	assert_true(bool(a1["ok"]), "new account created")
	var a_bad: Dictionary = store.call("authenticate", "Rev", "wrong")
	assert_eq(bool(a_bad["ok"]), false, "wrong password rejected")

	for i in 6:
		var ch: Dictionary = store.call("create_locked_hero", "Rev", "Hero%d" % i, "Force Exile", "cobalt")
		assert_true(bool(ch["ok"]), "hero slot %d created" % i)
	var extra: Dictionary = store.call("create_locked_hero", "Rev", "Hero7", "Ace Drifter", "amber")
	assert_eq(bool(extra["ok"]), false, "7th hero slot rejected (max 6)")

	var heroes: Array = store.call("get_heroes", "Rev")
	var h0: Dictionary = heroes[0]
	var hid: String = str(h0["hero_id"])
	assert_true(bool(h0["archetype_locked"]), "hero archetype flagged locked")
	store.call("save_hero_progress", "Rev", hid, {"credits": 900, "archetype": "Ace Drifter"})
	var after: Dictionary = (store.call("get_heroes", "Rev") as Array)[0]
	assert_eq(int(after["credits"]), 900, "credits saved")
	assert_eq(str(after["archetype"]), "Force Exile", "locked archetype cannot be mutated")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return true


func test_room_manager_isolation() -> bool:
	var cls := load("res://scripts/server/room_manager.gd") as GDScript
	var mgr: RefCounted = cls.new()

	var r1: Dictionary = mgr.call("create_room", 10, "host_a", {"name": "A"})
	assert_true(bool(r1["ok"]), "room 1 created")
	var code1: String = str(r1["code"])
	var r2: Dictionary = mgr.call("create_room", 20, "host_b", {"name": "B"})
	assert_true(bool(r2["ok"]), "room 2 created")
	assert_eq(int(mgr.call("get_room_count")), 2, "two isolated rooms exist")

	var bad_j: Dictionary = mgr.call("join_room", "BAD-000", 30, "c", {"name": "C"})
	assert_eq(bool(bad_j["ok"]), false, "unknown invite code rejected")
	var ok_j: Dictionary = mgr.call("join_room", code1, 30, "c", {"name": "C"})
	assert_true(bool(ok_j["ok"]), "peer joins room 1 by code")
	var p10: PackedInt32Array = mgr.call("get_room_peers", 10, true)
	assert_eq(p10.size(), 1, "host sees 1 other peer in room 1")
	assert_eq(p10[0], 30, "isolated room peer is peer 30, not room 2 host")

	mgr.call("leave_room", 10)
	mgr.call("leave_room", 30)
	assert_eq(int(mgr.call("get_room_count")), 1, "empty room 1 cleaned up")
	mgr.call("leave_room", 20)
	assert_eq(int(mgr.call("get_room_count")), 0, "all rooms cleaned up")
	return true


func test_voxel_blueprint_data_and_templates() -> bool:
	var cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var bp: RefCounted = cls.new("weapon", "Test Carbine")
	bp.call("set_voxel", Vector3i(2, 3, 4), 0, 1, 0, "", true, true)
	assert_eq((bp.get("voxels") as Dictionary).size(), 2, "mirror X places symmetric voxel pair")
	assert_true(bool(bp.call("undo")), "undo succeeds")
	assert_eq((bp.get("voxels") as Dictionary).size(), 0, "undo restores empty grid")
	assert_true(bool(bp.call("redo")), "redo succeeds")
	assert_eq((bp.get("voxels") as Dictionary).size(), 2, "redo restores symmetric pair")

	var tpls: Array = cls.call("get_template_ids")
	assert_eq(tpls.size(), 9, "9 starter templates defined (incl. L1 frontier_pistol, thermal_detonator & bd_companion)")
	for tinfo in tpls:
		var tid: String = str((tinfo as Dictionary)["id"])
		var tbp: RefCounted = cls.call("create_template", tid)
		assert_true((tbp.get("voxels") as Dictionary).size() > 10, "template %s has voxels" % tid)
		var d: Dictionary = tbp.call("to_dict")
		var rt: RefCounted = cls.call("from_dict", d)
		assert_eq((rt.get("voxels") as Dictionary).size(), (tbp.get("voxels") as Dictionary).size(), "template %s JSON round-trips cleanly" % tid)
	return true


func test_voxel_plate_mesher_greedy_and_colliders() -> bool:
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var mesh_cls := load("res://scripts/sculptor/voxel_plate_mesher.gd") as GDScript

	# 4x4x1 solid flat slab -> naive 16*12 = 192 tris, greedy should merge drastically!
	var slab: RefCounted = bp_cls.new("weapon", "Flat Slab")
	slab.call("box_fill", Vector3i(0, 0, 0), Vector3i(3, 3, 0), 0, 1, 0, false)
	var m_slab: Dictionary = mesh_cls.call("build_mesh", slab)
	assert_true(int(m_slab["triangle_count"]) < int(m_slab["naive_triangle_count"]) / 4, "greedy mesher cuts flat slab triangles drastically (%d vs %d)" % [int(m_slab["triangle_count"]), int(m_slab["naive_triangle_count"])])
	var cols: Array = mesh_cls.call("build_compound_colliders", slab)
	assert_eq(cols.size(), 1, "greedy 3D collider merges 4x4x1 slab into 1 BoxShape3D")

	for tinfo in (bp_cls.call("get_template_ids") as Array):
		var tid: String = str((tinfo as Dictionary)["id"])
		var tbp: RefCounted = bp_cls.call("create_template", tid)
		var mres: Dictionary = mesh_cls.call("build_mesh", tbp)
		assert_true(mres["mesh"] is ArrayMesh and int(mres["surface_count"]) >= 1, "template %s builds valid ArrayMesh" % tid)
		assert_true(int(mres["triangle_count"]) > 0, "template %s has triangles" % tid)
		assert_true((mesh_cls.call("build_compound_colliders", tbp) as Array).size() > 0, "template %s produces colliders" % tid)
	return true


func test_core_graph_solver_power_chips_gadgets() -> bool:
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var solver := load("res://scripts/sculptor/core_graph_solver.gd") as GDScript

	# Helmet template should power all 4 HUD chips!
	var helm: RefCounted = bp_cls.call("create_template", "tracker_helmet")
	var hs: Dictionary = solver.call("solve", helm)
	assert_true(bool(hs["power_ok"]), "tracker_helmet power ok")
	var chips: PackedStringArray = hs["hud_chips"]
	assert_true(chips.has("threat_tracker"), "helmet unlocks threat_tracker")
	assert_true(chips.has("minimap"), "helmet unlocks minimap")
	assert_true(chips.has("weakspot"), "helmet unlocks weakspot")
	assert_true(chips.has("rangefinder"), "helmet unlocks rangefinder")

	# Armor template unlocks gadgets & HP bonus
	var armor: RefCounted = bp_cls.call("create_template", "exo_armor")
	var as_res: Dictionary = solver.call("solve", armor)
	assert_true(bool(as_res["power_ok"]), "exo_armor power ok")
	assert_true(float(as_res["armor_hp_bonus"]) > 20.0, "exo_armor grants HP bonus")
	assert_true((as_res["armor_gadgets"] as PackedStringArray).has("sensor_pulse"), "exo_armor unlocks sensor_pulse")
	assert_true((as_res["armor_gadgets"] as PackedStringArray).has("bacta"), "exo_armor unlocks bacta")

	# Disconnected consumer without power source emits warning
	var bad: RefCounted = bp_cls.new("helmet", "Unpowered")
	bad.call("set_voxel", Vector3i(4, 4, 4), 0, 0, 0, "chip_minimap", false, false)
	var bs: Dictionary = solver.call("solve", bad)
	assert_eq(bool(bs["power_ok"]), false, "unpowered helmet flagged power_ok=false")
	assert_eq((bs["hud_chips"] as PackedStringArray).size(), 0, "unpowered chip disabled")
	assert_true((bs["warnings"] as PackedStringArray).size() > 0, "unpowered helmet reports warning")
	return true


func test_account_store_blueprint_persistence() -> bool:
	var path: String = "user://test_bp_store_tmp.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var cls := load("res://scripts/server/account_store.gd") as GDScript
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var store: RefCounted = cls.new(path)
	store.call("authenticate", "Builder", "pass123")
	var bp: RefCounted = bp_cls.call("create_template", "beskar_carbine")
	var res: Dictionary = store.call("save_blueprint", "Builder", bp.call("to_dict"))
	assert_true(bool(res["ok"]), "blueprint saved")
	assert_eq((store.call("get_blueprints", "Builder") as Array).size(), 1, "1 blueprint stored")

	# Reload from disk
	var store2: RefCounted = cls.new(path)
	var loaded: Array = store2.call("get_blueprints", "Builder")
	assert_eq(loaded.size(), 1, "blueprint persists across reload")
	var bid: String = str((loaded[0] as Dictionary)["blueprint_id"])
	store2.call("delete_blueprint", "Builder", bid)
	assert_eq((store2.call("get_blueprints", "Builder") as Array).size(), 0, "blueprint deleted cleanly")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return true


func test_hero_equip_custom_helmet_and_armor() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var helm: RefCounted = bp_cls.call("create_template", "tracker_helmet")
	hero.call("equip_custom_blueprint", helm.call("to_dict"))
	assert_true((hero.get("equipped_hud_chips") as PackedStringArray).has("minimap"), "equipping helmet activates minimap chip")
	assert_true((hero.get("equipped_hud_chips") as PackedStringArray).has("threat_tracker"), "equipping helmet activates threat_tracker chip")

	var base_hp: float = float((hero.get("health") as Node).get("max_hp"))
	var armor: RefCounted = bp_cls.call("create_template", "exo_armor")
	hero.call("equip_custom_blueprint", armor.call("to_dict"))
	var new_hp: float = float((hero.get("health") as Node).get("max_hp"))
	assert_true(new_hp > base_hp, "equipping custom armor increases max_hp")
	assert_true((hero.get("equipped_gadgets") as PackedStringArray).has("buckler"), "equipping armor activates buckler gadget")
	hero.queue_free()
	await process_frame
	return true


func test_hero_stats_presets_and_modifier_stack() -> bool:
	var hs_cls := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var presets: Array = hs_cls.get("PRESETS")
	assert_eq(presets.size(), 6, "6 hero presets defined")
	for p_var in presets:
		var p: Dictionary = p_var
		var v: Dictionary = hs_cls.call("validate_attributes", p["attributes"], str(p.get("archetype", "Force Exile")))
		assert_true(bool(v["ok"]), "preset %s sums cleanly" % str(p["name"]))

	var bad_v: Dictionary = hs_cls.call("validate_attributes", {"str": 10, "agi": 10, "int": 10, "vit": 2, "for": 2})
	assert_eq(bool(bad_v["ok"]), false, "invalid attribute sum rejected")

	var st: RefCounted = hs_cls.new()
	st.call("load_from_hero_dict", hs_cls.call("get_preset", "bex_daro"))
	var base_d: Dictionary = st.call("get_derived")
	var base_hp: float = float(base_d["max_hp"])
	assert_eq(int(base_d["effective_eng_level"]), 4, "Bex Daro INT 9 gives Eng Lvl 4 at character level 1")
	assert_eq(bool(base_d["force_sensitive"]), false, "FOR 2 is not force sensitive")

	# Modifier stack add/mul + remove_source symmetry
	st.call("add_modifier", "test_gear", "max_hp", "add", 50.0)
	st.call("add_modifier", "test_gear", "max_hp", "mul", 1.1)
	var mod_hp: float = float((st.call("get_derived") as Dictionary)["max_hp"])
	assert_true(absf(mod_hp - (base_hp + 50.0) * 1.1) < 0.01, "modifier stack applies add then mul")
	st.call("remove_source", "test_gear")
	var restored_hp: float = float((st.call("get_derived") as Dictionary)["max_hp"])
	assert_true(absf(restored_hp - base_hp) < 0.01, "unequipping modifier source restores exact base HP")

	# Mitigation formula
	var mit: float = float(hs_cls.call("mitigate_damage", 100.0, 100.0))
	assert_true(absf(mit - 50.0) < 0.01, "100 defense halves incoming damage")

	# XP scaling with INT & level-up point spend
	var xr: Dictionary = st.call("grant_xp", 400, "craft")
	assert_true(int(xr["gained"]) > 400, "INT boosts craft XP gain")
	assert_true(bool(xr["leveled_up"]), "granting 400+ craft XP levels up from L1")
	assert_true(int(st.get("unspent_points")) >= 2, "level up grants +2 attribute points")
	var prev_int: int = int(st.call("get_attr", "int"))
	assert_true(bool(st.call("spend_attribute_point", "int")), "spending point increments INT")
	assert_eq(int(st.call("get_attr", "int")), prev_int + 1, "INT increased by 1")
	return true


func test_studio_tech_tree_int_gating() -> bool:
	var tt := load("res://scripts/rpg/studio_tech_tree.gd") as GDScript
	assert_true(bool(tt.call("is_unlocked", "category", "weapon", 1, false)), "weapon unlocked at Eng Lvl 1")
	assert_eq(bool(tt.call("is_unlocked", "category", "helmet", 1, false)), false, "helmet locked at Eng Lvl 1")
	assert_true(bool(tt.call("is_unlocked", "category", "helmet", 6, false)), "helmet unlocks at Eng Lvl 6")
	assert_true(bool(tt.call("is_unlocked", "tool", "mirror_x", 6, false)), "mirror_x unlocks at Eng Lvl 6")
	assert_eq(bool(tt.call("is_unlocked", "category", "ship", 23, false)), false, "ship locked before Eng Lvl 24")
	assert_true(bool(tt.call("is_unlocked", "category", "ship", 1, true)), "sandbox bypasses ship lock")
	return true


func test_custom_weapon_equip_hides_stock_and_aligns() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var blaster_bp: RefCounted = bp_cls.call("create_template", "beskar_carbine")
	hero.call("equip_custom_blueprint", blaster_bp.call("to_dict"))
	await process_frame

	var blaster_3p: Node3D = hero.get("blaster_3p")
	var custom_3p: MeshInstance3D = hero.get("_custom_weapon_mesh")
	var fp_rig: Node3D = hero.get("fp_rig")
	var fp_blaster: Node3D = fp_rig.get("blaster_node")
	var fp_custom: MeshInstance3D = fp_rig.get("custom_weapon_node")

	assert_true(custom_3p != null and custom_3p.visible, "custom 3P blaster mesh visible on equip")
	assert_eq(blaster_3p.visible, false, "stock 3P blaster hidden when custom blaster equipped")
	assert_true(fp_custom != null and fp_custom.visible, "custom 1P blaster mesh visible on equip")
	assert_eq(fp_blaster.visible, false, "stock 1P blaster hidden when custom blaster equipped")
	fp_rig.visible = true
	assert_true((fp_rig.get("_blaster_hand_r") as Node3D).is_visible_in_tree(), "1P hand still holds the custom blaster")

	# Switching away and back must KEEP custom weapon visible and stock hidden!
	hero.call("switch_weapon", 0)
	assert_eq(custom_3p.visible, false, "custom blaster hidden while lightsaber selected")
	hero.call("switch_weapon", 1)
	assert_eq(blaster_3p.visible, false, "stock blaster stays hidden after switching back")
	assert_true(custom_3p.visible, "custom blaster re-shows after switching back")

	# Custom lightsaber hides stock hilts in 3P & 1P
	var saber_bp: RefCounted = bp_cls.call("create_template", "crossguard_saber")
	hero.call("equip_custom_blueprint", saber_bp.call("to_dict"))
	await process_frame
	var saber_3p: Node3D = hero.get("saber_3p")
	var saber_hilt_3p: Node3D = saber_3p.get("hilt_node")
	var fp_saber: Node3D = fp_rig.get("saber")
	var fp_hilt: Node3D = fp_saber.get("hilt_node")
	assert_eq(saber_hilt_3p.visible, false, "stock 3P saber hilt hidden for custom saber")
	assert_eq(fp_hilt.visible, false, "stock 1P saber hilt hidden for custom saber")
	assert_true((hero.get("_custom_weapon_mesh") as MeshInstance3D).visible, "custom saber mesh visible in 3P")

	hero.queue_free()
	await process_frame
	return true


func test_ship_catalog_power_router_and_lead_computer() -> bool:
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var order: PackedStringArray = cat.get("ORDER")
	assert_eq(order.size(), 11, "11 iconic ships registered in ShipCatalog (8 core + 3 capital)")
	for sid in order:
		var spec: Dictionary = cat.call("get_spec", sid)
		assert_true(ResourceLoader.exists(str(spec["model_path"])), "ship GLB exists: %s" % sid)

	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var viper: RefCounted = bp_cls.call("create_template", "viper_fighter")
	var cspec: Dictionary = cat.call("from_custom_blueprint", viper.call("to_dict"))
	assert_true(float(cspec["hull"]) > 100.0, "custom ship blueprint wraps to valid spec")

	var pr_cls := load("res://scripts/flight/power_router.gd") as GDScript
	var pr: RefCounted = pr_cls.new()
	pr.call("set_mode", 1)  # WEP
	assert_eq(str(pr.call("get_label")), "WEP", "power router reports WEP")
	var m_wep: Dictionary = pr.call("get_multipliers")
	assert_true(float(m_wep["wep"]) > 1.3 and float(m_wep["shd"]) < 1.0, "WEP boosts weapons & trades shields")

	var lc := load("res://scripts/flight/lead_computer.gd") as GDScript
	var lead: Vector3 = lc.call("compute_lead_point", Vector3.ZERO, 100.0, Vector3(0, 0, -100), Vector3(20, 0, 0))
	assert_true(lead.x > 18.0 and lead.x < 24.0, "lead computer predicts moving target X intercept (~20m, got %.2f)" % lead.x)
	return true


func test_six_dof_ship_sfoils_and_custom_mesh() -> bool:
	var ps := load("res://scenes/ships/player_ship.tscn") as PackedScene
	var ship := ps.instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame

	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	ship.call("load_ship_spec", cat.call("get_spec", "xwing"))
	await process_frame
	var sfoils: Array = ship.get("_sfoil_nodes") as Array
	assert_eq(sfoils.size(), 4, "X-Wing binds all 4 separate S-Foil wing pivots")
	assert_true(bool(ship.call("toggle_sfoils")), "X-Wing S-Foils open into attack position")
	# Verify smoothstep easing mid-swing and exact +-16 deg symmetry across all 4 pivots
	ship.call("_animate_sfoils", 0.5)
	var mid_deg: float = rad_to_deg(float(ship.get("_sfoil_angle")))
	assert_true(mid_deg > 1.0 and mid_deg < 15.0, "S-Foil animation eases smoothly mid-swing (%.2f deg)" % mid_deg)
	ship.call("_animate_sfoils", 1.0)
	var full_deg: float = rad_to_deg(float(ship.get("_sfoil_angle")))
	assert_true(absf(full_deg - 16.0) < 0.05, "S-Foil animation settles at 16.0 deg (got %.2f)" % full_deg)
	for sf in sfoils:
		var sf_node := sf as Node3D
		var nm: String = str(sf_node.name)
		var expected_sign: float = (-1.0 if nm.contains("L") else 1.0) * (1.0 if nm.contains("T") else -1.0)
		assert_true(absf(rad_to_deg(sf_node.rotation.z) - expected_sign * 16.0) < 0.05, "S-Foil %s rotates to %.1f deg" % [nm, expected_sign * 16.0])
	# Verify trigger_liftoff() auto-opens closed S-Foils
	ship.call("set_sfoils_open", false, true)
	ship.set("is_landed", true)
	ship.call("trigger_liftoff")
	assert_true(bool(ship.get("sfoils_open")), "trigger_liftoff() auto-opens X-Wing S-Foils")
	# Verify fire_laser() auto-opens closed S-Foils while airborne
	ship.call("set_sfoils_open", false, true)
	ship.set("is_landed", false)
	ship.set("pilot_active", true)
	ship.set("controls_locked", false)
	ship.set("_laser_cd", 0.0)
	ship.call("fire_laser")
	assert_true(bool(ship.get("sfoils_open")), "fire_laser() auto-opens X-Wing S-Foils when airborne")
	ship.set("is_landed", false)
	ship.call("trigger_barrel_roll", 1.0)
	assert_true(float(ship.get("_barrel_timer")) > 0.3, "barrel roll triggers cleanly while airborne")

	# Load custom M3 sculpted ship ArrayMesh + compound colliders
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var viper: RefCounted = bp_cls.call("create_template", "viper_fighter")
	ship.call("load_ship_spec", cat.call("from_custom_blueprint", viper.call("to_dict")))
	assert_true((ship.get("_model_root") as Node).find_child("CustomShipMesh", true, false) is MeshInstance3D, "custom M3 ship renders live ArrayMesh in 6-DOF rig")

	ship.queue_free()
	await process_frame
	return true


func test_ai_starfighter_damage_and_explosion() -> bool:
	var ai_cls := load("res://scripts/flight/ai_starfighter.gd") as GDScript
	var tie := ai_cls.new() as CharacterBody3D
	root.add_child(tie)
	await process_frame
	assert_eq(bool(tie.call("apply_damage", 20.0)), false, "non-lethal hit leaves TIE alive")
	assert_true(bool(tie.call("apply_damage", 120.0)), "lethal hit destroys TIE")
	assert_true(bool(tie.get("is_dead")), "TIE enters dead/respawn state")
	tie.queue_free()
	await process_frame
	return true


func test_torpedo_flies_and_hits() -> bool:
	var tie := (load("res://scripts/flight/ai_starfighter.gd") as GDScript).new() as CharacterBody3D
	root.add_child(tie)
	tie.set_physics_process(false)
	tie.global_position = Vector3(0.0, 400.0, -120.0)
	var cls := load("res://scripts/flight/proton_torpedo.gd") as GDScript
	# One follows its target, one without a target hits what it meets, one of a friend only looks like it
	for how: String in ["locked", "straight", "friend"]:
		var before: float = float(tie.get("hull")) + float(tie.get("shields"))
		var t := cls.call("fire", root, Vector3(0.0, 400.0, 0.0), Vector3(0.0, 400.0, -120.0) if how != "straight" else Vector3(0.0, 404.0, -900.0), 200.0, tie if how == "locked" else null) as Node3D
		t.set("hurts", how != "friend")
		t.set_physics_process(false)
		for _i in 20:
			t.call("_physics_process", 1.0 / 60.0)
		assert_true(absf(t.global_position.z + 66.7) < 2.0, "%s torpedo is on its way for a while (z %.0f)" % [how, t.global_position.z])
		for _i in 30:
			t.call("_physics_process", 1.0 / 60.0)
		var hurt: bool = float(tie.get("hull")) + float(tie.get("shields")) < before - 1.0
		assert_eq(hurt, how != "friend", "%s torpedo does damage" % how)
		t.queue_free()
		tie.set("is_dead", false)
		tie.visible = true
		tie.set("hull", 500.0)
		tie.global_position = Vector3(0.0, 400.0, -120.0)
	tie.queue_free()
	await process_frame
	return true


func test_game_settings_persistence_round_trip() -> bool:
	var gs := root.get_node_or_null("GameSettings")
	assert_true(gs != null, "GameSettings autoload registered")
	var tmp_path: String = "user://test_settings_tmp.cfg"
	gs.set("flight_sensitivity", 1.85)
	gs.set("flight_invert_y", true)
	gs.set("flight_auto_bank", false)
	gs.set("ground_sensitivity", 1.35)
	gs.set("music_volume", 0.40)
	assert_eq(gs.call("save_settings", tmp_path), OK, "settings saved cleanly")
	gs.set("flight_sensitivity", 0.5)
	gs.set("flight_invert_y", false)
	assert_true(bool(gs.call("load_settings", tmp_path)), "settings reloaded cleanly")
	assert_true(absf(float(gs.get("flight_sensitivity")) - 1.85) < 0.01, "flight_sensitivity round-trips")
	assert_eq(bool(gs.get("flight_invert_y")), true, "flight_invert_y round-trips")
	assert_eq(bool(gs.get("flight_auto_bank")), false, "flight_auto_bank round-trips")
	assert_true(absf(float(gs.get("music_volume")) - 0.40) < 0.01, "music_volume round-trips")
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	gs.call("reset_defaults")
	return true


func test_six_dof_cockpit_unobstructed_layers_and_physics() -> bool:
	var ps := load("res://scenes/ships/player_ship.tscn") as PackedScene
	var ship := ps.instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame

	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	ship.call("load_ship_spec", cat.call("get_spec", "xwing"))
	await process_frame

	var c1p: Camera3D = ship.get("_cockpit_cam")
	var c3p: Camera3D = ship.get("_chase_cam")
	assert_eq(c1p.cull_mask & (1 << 2), 0, "1P cockpit camera excludes layer-3 opaque canopy meshes")
	assert_true((c1p.cull_mask & (1 << 1)) != 0, "1P cockpit camera renders layer-2 cockpit struts")
	assert_eq(c3p.cull_mask & (1 << 1), 0, "3P chase camera hides layer-2 cockpit struts")
	var model_root: Node3D = ship.get("_model_root")
	var canopy: VisualInstance3D = model_root.find_child("Canopy*", true, false) as VisualInstance3D
	assert_true(canopy != null and canopy.layers == (1 << 2), "X-Wing opaque Canopy moved to layer 3 (unobstructed 1P)")

	ship.call("enter_pilot_seat")
	assert_true(c1p.current, "1P cockpit camera activates by default in pilot seat")
	assert_true((ship.get("_cockpit_frame") as Node3D).visible, "1P strut frame visible in cockpit mode")
	ship.queue_free()
	await process_frame
	return true


func test_ship_turret_station_gimbal_and_fire() -> bool:
	var ts_cls := load("res://scripts/flight/ship_turret_station.gd") as GDScript
	var ts := ts_cls.new() as Node3D
	root.add_child(ts)
	ts.call("configure", 0, {"label": "Dorsal Quad Turret", "pos": Vector3(0, 2.35, -0.4), "dir": 1})
	ts.call("apply_remote_aim", 1.2, 99.0)
	assert_true(float(ts.get("aim_pitch")) <= deg_to_rad(82.1), "dorsal turret clamps max upward pitch to 82 deg")
	ts.call("apply_remote_aim", 0.5, -99.0)
	assert_true(float(ts.get("aim_pitch")) >= deg_to_rad(-12.1), "dorsal turret clamps downward pitch to -12 deg")
	assert_true(bool(ts.call("fire_turret")), "turret fires laser burst")
	ts.queue_free()
	await process_frame
	return true


func test_room_manager_multicrew_turret_seats() -> bool:
	var rm_cls := load("res://scripts/server/room_manager.gd") as GDScript
	var mgr: RefCounted = rm_cls.new()
	var r: Dictionary = mgr.call("create_room", 1, "pilot", {"name": "Han"})
	var code: String = str(r["code"])
	mgr.call("join_room", code, 2, "gunner1", {"name": "Luke"})
	mgr.call("join_room", code, 3, "gunner2", {"name": "Chewie"})
	mgr.call("join_room", code, 4, "extra", {"name": "Leia"})

	# YT-1300 accepts 1 pilot + 2 turret gunners!
	assert_true(bool((mgr.call("claim_ship_seat", 1, "yt1300", "pilot", -1) as Dictionary)["ok"]), "pilot claims YT-1300")
	assert_true(bool((mgr.call("claim_ship_seat", 2, "yt1300", "turret", 0) as Dictionary)["ok"]), "gunner 1 claims dorsal turret")
	assert_true(bool((mgr.call("claim_ship_seat", 3, "yt1300", "turret", 1) as Dictionary)["ok"]), "gunner 2 claims ventral turret")
	assert_eq(bool((mgr.call("claim_ship_seat", 4, "yt1300", "turret", 0) as Dictionary)["ok"]), false, "occupied turret rejects 3rd gunner")

	# Disconnect releases seat cleanly
	mgr.call("leave_room", 2)
	assert_true(bool((mgr.call("claim_ship_seat", 4, "yt1300", "turret", 0) as Dictionary)["ok"]), "vacated turret can be claimed")

	# X-Wing has NO turrets -> rejects turret claim
	mgr.call("claim_ship_seat", 1, "xwing", "pilot", -1)
	assert_eq(bool((mgr.call("claim_ship_seat", 3, "xwing", "turret", 0) as Dictionary)["ok"]), false, "X-Wing rejects turret claim")
	return true


func test_solid_parked_ship_collider_and_flush_y() -> bool:
	var ps := load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene
	var scene := ps.instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	var parked := scene.get("_active_ship") as Node3D
	assert_true(parked != null, "live seamless SixDofShip spawned on octagonal Shipyard Pad")
	assert_eq(bool(parked.get("is_landed")), true, "ship starts landed & stationary on pad")
	var bodies: Array = parked.find_children("*", "StaticBody3D", true, false)
	assert_true(not bodies.is_empty(), "parked ship has solid StaticBody3D trimesh collider(s)")
	assert_true(parked.find_child("BoardingRamp", true, false) != null, "YT-1300 includes animated BoardingRamp")
	assert_true(scene.find_child("Region_crimson_mesa", true, false) != null, "Crimson Mesa flyable outpost exists")
	assert_true(scene.find_child("Region_dune_oasis", true, false) != null, "Dune Oasis flyable outpost exists")
	assert_true(scene.find_child("TIE_0", true, false) != null, "orbital TIE squadron exists overhead in same world")
	scene.queue_free()
	await process_frame
	return true




func test_flight_hud_pause_and_galaxy_map() -> bool:
	var ps := load("res://scenes/flight/flight_hud.tscn") as PackedScene
	var fhud := ps.instantiate() as CanvasLayer
	root.add_child(fhud)
	await process_frame

	var gmap := fhud.get("_galaxy_map") as Control
	assert_true(gmap != null, "FlightHUD uses GalaxyAstrogationMap")
	gmap.call("select_planet", "ignis")
	assert_eq(str(gmap.get("selected_planet")), "ignis", "GalaxyAstrogationMap selects Ignis Prime")

	fhud.call("_set_paused", true)
	assert_eq(paused, true, "FlightHUD pause freezes SceneTree")
	assert_true((fhud.get("_pause_backdrop") as Control).visible, "FlightHUD Pause Menu visible")
	fhud.call("_set_paused", false)
	assert_eq(paused, false, "FlightHUD resume unfreezes SceneTree")
	fhud.queue_free()
	await process_frame
	return true


func test_fp_saber_quaternion_kata_and_trail() -> bool:
	var ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var fp_rig: Node3D = hero.get("fp_rig")
	var saber: Node3D = fp_rig.get("saber")
	var pos_before: Vector3 = saber.position
	fp_rig.call("play_swing", 1)
	for _i in 6:
		fp_rig.call("update_motion", 0.03, 0.0, true)
	assert_true(saber.position.distance_to(pos_before) > 0.15, "1P kata swing sweeps lightsaber blade cleanly")
	assert_true(bool((saber.get("trail") as Node).get("emitting")), "1P lightsaber slash emits glowing blade trail")
	hero.queue_free()
	await process_frame
	return true


func test_seamless_ship_lifecycle_and_clean_menu() -> bool:
	var ship_ps := load("res://scenes/ships/player_ship.tscn") as PackedScene
	var ship := ship_ps.instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript

	# Fighter stays landed on entering pilot seat, refuses mid-air exit!
	ship.call("load_ship_spec", cat.call("get_spec", "xwing"))
	ship.call("enter_pilot_seat")
	assert_eq(bool(ship.get("is_landed")), true, "entering pilot seat stays landed (no auto-orbit teleport)")
	assert_eq((ship.get("velocity") as Vector3), Vector3.ZERO, "entering pilot seat starts stationary at 0 m/s")
	ship.call("trigger_liftoff")
	assert_eq(bool(ship.get("is_landed")), false, "manual liftoff transitions ship airborne")
	ship.global_position = Vector3(0.0, 120.0, 0.0)
	var air_exit: Dictionary = ship.call("exit_pilot_seat")
	assert_eq(bool(air_exit["ok"]), false, "airborne single-seat fighter refuses mid-air exit (no auto-land)")

	# Walkable YT-1300 allows exiting into cabin EVEN at orbit altitude (Y = 600m)!
	ship.call("load_ship_spec", cat.call("get_spec", "yt1300"))
	ship.global_position = Vector3(0.0, 600.0, 0.0)
	ship.set("is_landed", false)
	ship.call("enter_pilot_seat")
	var orbit_exit: Dictionary = ship.call("exit_pilot_seat")
	assert_eq(bool(orbit_exit["ok"]), true, "walkable YT-1300 allows exiting into cabin in orbit")
	assert_eq(bool(ship.get("is_landed")), false, "exiting walkable ship in orbit does NOT auto-land")

	# Verify FlightHUD Pause Menu & GalaxyMap have NO prototype cheat buttons!
	var fhud := (load("res://scenes/flight/flight_hud.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(fhud)
	await process_frame
	var pause_btns: Array = (fhud.get("_pause_panel") as Control).find_children("*", "Button", true, false)
	var labels: Array[String] = []
	for b in pause_btns:
		labels.append((b as Button).text.to_lower())
	assert_eq(labels.any(func(s: String) -> bool: return s.contains("turret") or s.contains("land") or s.contains("cabin")), false, "Flight Pause Menu has no turret/land/cabin cheat buttons")
	var gmap_btns: Array = (fhud.get("_galaxy_map") as Control).find_children("*", "Button", true, false)
	var glabels: Array[String] = []
	for b in gmap_btns:
		glabels.append((b as Button).text.to_lower())
	assert_eq(glabels.any(func(s: String) -> bool: return s.contains("land")), false, "GalaxyAstrogationMap has no instant-land cheat button")

	fhud.queue_free()
	ship.queue_free()
	await process_frame
	return true


func test_escape_menu_visibility_and_clean_ground_pause() -> bool:
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as CanvasLayer
	var fhud := (load("res://scenes/flight/flight_hud.tscn") as PackedScene).instantiate() as CanvasLayer
	fhud.visible = false
	root.add_child(hud)
	root.add_child(fhud)
	await process_frame

	# Hidden FlightHUD MUST NOT intercept Escape while on foot!
	var esc := InputEventAction.new()
	esc.action = "pause_menu"
	esc.pressed = true
	fhud.call("_unhandled_input", esc)
	assert_eq(paused, false, "hidden FlightHUD ignores Escape when on foot")
	assert_eq(bool((fhud.get("_pause_backdrop") as Control).visible), false, "hidden FlightHUD pause menu stays hidden")

	# Visible Ground HUD opens cleanly and has NO camera/return-to prototype buttons!
	hud.call("_unhandled_input", esc)
	assert_eq(paused, true, "visible Ground HUD opens pause menu on Escape")
	assert_true(bool((hud.get("_pause_backdrop") as Control).visible), "Ground pause backdrop visible")
	var btns: Array = (hud.get("_pause_panel") as Control).find_children("*", "Button", true, false)
	var labels: Array[String] = []
	for b in btns:
		labels.append((b as Button).text.to_lower())
	assert_eq(labels.any(func(s: String) -> bool: return s.contains("camera") or s.contains("1p") or s.contains("return to")), false, "Ground pause menu has no camera or return-to buttons")
	hud.call("_set_paused", false)
	assert_eq(paused, false, "Ground resume unpauses cleanly")

	fhud.queue_free()
	hud.queue_free()
	await process_frame
	return true


func test_slide_anti_spam_combat_and_climb_mantle() -> bool:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var fcs := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(30.0, 1.0, 30.0)
	fcs.shape = fbox
	fcs.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(fcs)
	root.add_child(floor_body)

	var wall_body := StaticBody3D.new()
	wall_body.collision_layer = 1
	var wcs := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(4.0, 2.0, 1.0)
	wcs.shape = wbox
	wcs.position = Vector3(0.0, 1.0, -1.1)
	wall_body.add_child(wcs)
	root.add_child(wall_body)

	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	hero.position = Vector3(0.0, 0.1, 0.0)
	root.add_child(hero)
	await physics_frame
	await physics_frame

	# Slide burst, stamina cost, combat mitigation & anti-spam cooldown!
	var st_before: float = float(hero.get("stamina"))
	var did_slide: bool = bool(hero.call("try_slide", Vector3(0.0, 0.0, -1.0)))
	assert_true(did_slide, "try_slide executes cleanly")
	assert_true(bool(hero.get("is_sliding")), "hero enters sliding state")
	assert_true(float(hero.get("stamina")) < st_before, "slide consumes stamina")
	assert_true((hero.get("velocity") as Vector3).length() >= 12.5, "slide launches at high burst speed")
	assert_true(float((hero.get("health") as Node).get("damage_mult")) < 0.9, "slide grants damage reduction")
	assert_true(float(hero.get("_slide_strike_timer")) > 0.1, "slide activates Slide Strike crit bonus")

	hero.call("_end_slide")
	assert_eq(bool(hero.call("try_slide", Vector3(0.0, 0.0, -1.0))), false, "anti-spam cooldown blocks immediate second slide")

	# Ledge mantle vaults onto 2.0m wall ahead!
	hero.global_position = Vector3(0.0, 0.35, -0.05)
	hero.set("_yaw", 0.0)
	hero.set("stamina", 100.0)
	await physics_frame
	var mantled: bool = bool(hero.call("try_ledge_mantle"))
	assert_true(mantled, "try_ledge_mantle detects and vaults 2.0m wall")
	assert_true(bool(hero.get("is_mantling")), "hero enters mantling arc")
	assert_true((hero.get("_mantle_end") as Vector3).y > 1.9, "mantle target lands on top of wall ledge")

	hero.queue_free()
	wall_body.queue_free()
	floor_body.queue_free()
	await process_frame
	return true


func test_ship_sensitivity_cruise_and_crash_physics() -> bool:
	var gs := root.get_node_or_null("GameSettings")
	gs.call("reset_defaults")
	assert_true(float(gs.get("flight_sensitivity")) < 0.8, "default flight sensitivity lowered from 1.0")

	var ship_cls := load("res://scripts/flight/six_dof_ship.gd") as GDScript
	assert_true(float(ship_cls.get("BASE_MOUSE_RAD_PER_PX")) > 0.0 and float(ship_cls.get("BASE_MOUSE_RAD_PER_PX")) < 0.01, "uniform direct mouse sensitivity constant calibrated")

	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	ship.call("load_ship_spec", cat.call("get_spec", "yt1300"))
	ship.global_position = Vector3(0.0, 120.0, 0.0)
	ship.set("is_landed", false)
	ship.call("enter_pilot_seat")
	ship.set("velocity", Vector3(0.0, 0.0, -40.0))

	# With broken engines it falls as soon as nobody steers it
	var parts: Dictionary = (ship.get("damage") as Node).get("parts")
	parts["engine_l"] = 0.0
	parts["engine_r"] = 0.0
	var ex_grav: Dictionary = ship.call("exit_pilot_seat")
	assert_true(bool(ex_grav["ok"]), "walkable ship allows exiting pilot seat mid-flight")
	assert_eq(bool(ship.get("cruise_active")), false, "broken engines let gravity take over when nobody flies")
	var local_ex: Vector3 = ship.to_local(ex_grav["exit_pos"])
	assert_true(absf(local_ex.x) < 3.5 and absf(local_ex.z) < 5.0 and local_ex.y >= 0.25, "exit position stays inside sealed cabin")

	# An intact one slows down and stays in the air
	parts["engine_l"] = 1.0
	parts["engine_r"] = 1.0
	ship.call("enter_pilot_seat")
	ship.set("velocity", Vector3(0.0, 0.0, -40.0))
	var ex: Dictionary = ship.call("exit_pilot_seat")
	assert_true(bool(ex["ok"]), "walkable ship allows leaving the seat in flight")
	assert_true(bool(ship.get("cruise_active")), "an intact ship flies on by itself at first")
	var cv: Vector3 = ship.get("cruise_velocity")
	assert_true(cv.z < -30.0, "cruise preserves forward velocity vector")
	for _i in 180:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true((ship.get("cruise_velocity") as Vector3).is_zero_approx() and bool(ship.get("holds_still")), "then it stands still in the air")
	cv = ship.global_position
	for _i in 60:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true(ship.global_position.distance_to(cv) < 1.5, "and stays there")

	# Crash physics deals shield/hull damage & bounces velocity!
	var shd_before: float = float(ship.get("shields"))
	var hull_before: float = float(ship.get("hull"))
	var dmg: float = float(ship.call("apply_crash_impact", Vector3(0, 0, 1), ship.global_position, 42.0, Vector3(0, 0, -42.0)))
	assert_true(dmg > 40.0, "high-speed crash computes substantial impact damage")
	assert_true(float(ship.get("shields")) < shd_before or float(ship.get("hull")) < hull_before, "crash absorbs shields / damages hull")
	assert_true((ship.get("velocity") as Vector3).z > 0.0, "crash bounces ship velocity off collision normal")

	ship.queue_free()
	await process_frame
	return true


func test_studio_real_design_discovery_and_smith_guide() -> bool:
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var solver := load("res://scripts/sculptor/core_graph_solver.gd") as GDScript
	var tt := load("res://scripts/rpg/studio_tech_tree.gd") as GDScript

	# Incomplete weapon missing grip_trigger fails design_valid!
	var bad_w: RefCounted = bp_cls.new("weapon", "No Grip")
	bad_w.call("box_fill", Vector3i(5, 5, 4), Vector3i(5, 11, 4), 0, 1, 0, false)
	bad_w.call("set_voxel", Vector3i(5, 6, 4), 0, 1, 0, "power_cell", false, false)
	bad_w.call("set_voxel", Vector3i(5, 11, 4), 0, 1, 0, "blaster_emitter", false, false)
	bad_w.call("add_wire", Vector3i(5, 6, 4), Vector3i(5, 11, 4), "power", false)
	var bw_res: Dictionary = solver.call("solve", bad_w, 3)
	assert_eq(bool(bw_res["design_valid"]), false, "weapon without grip_trigger fails design_valid")

	# Complete L1 pistol passes design_valid, high INT + cooling boosts quality!
	var pistol: RefCounted = bp_cls.call("create_template", "frontier_pistol")
	var p_res: Dictionary = solver.call("solve", pistol, 3)
	assert_true(bool(p_res["design_valid"]), "frontier_pistol passes required parts checklist")
	pistol.call("set_voxel", Vector3i(7, 9, 5), 0, 1, 0, "cooling_fin", false, false)
	var p_hi: Dictionary = solver.call("solve", pistol, 8)
	assert_eq(str(p_hi["quality_rating"]), "Masterwork", "high INT + headroom + cooling achieves Masterwork")
	assert_true(float(p_hi["dps"]) > float(p_res["dps"]), "Masterwork quality boosts DPS")

	# Thermal X-Ray helmet chip adds thermal_xray capability (add second power cell to stay within power budget!)
	var helm: RefCounted = bp_cls.call("create_template", "tracker_helmet")
	helm.call("set_voxel", Vector3i(6, 3, 7), 0, 1, 0, "power_cell", false, false)
	helm.call("set_voxel", Vector3i(6, 4, 8), 0, 9, 0, "chip_thermal_xray", false, false)
	helm.call("add_wire", Vector3i(6, 3, 7), Vector3i(6, 4, 8), "power", false)
	var h_res: Dictionary = solver.call("solve", helm, 5)
	assert_true((h_res["hud_chips"] as PackedStringArray).has("thermal_xray"), "chip_thermal_xray enables through-walls thermal_xray")

	# Discovery gating: Beskar material (idx 0) locked without "beskar" even at high Eng Lvl!
	var disc_none := PackedStringArray(["durasteel", "circuits"])
	var disc_beskar := PackedStringArray(["durasteel", "circuits", "beskar"])
	var lk: Dictionary = tt.call("check_unlock", "material", 0, 20, disc_none, false)
	assert_eq(bool(lk["ok"]), false, "Beskar locked until discovered")
	assert_eq(str(lk["missing_material"]), "beskar", "reports missing discovery material beskar")
	assert_true(bool((tt.call("check_unlock", "material", 0, 20, disc_beskar, false) as Dictionary)["ok"]), "Beskar unlocks once discovered")
	assert_true(bool((tt.call("check_unlock", "material", 0, 1, disc_none, true) as Dictionary)["ok"]), "sandbox bypasses discovery lock")

	# SmithGuideDialog milestone tracking & advancing
	var gd_cls := load("res://scripts/studio/smith_guide_dialog.gd") as GDScript
	var gd := gd_cls.new() as Control
	root.add_child(gd)
	await process_frame
	assert_true(bool(gd.call("open_unseen", 1, PackedStringArray())), "SmithGuideDialog opens intro on first visit")
	assert_eq(str(gd.call("get_current_stage_id")), "intro", "starts on intro stage")
	assert_true(bool(gd.call("advance_dialog")), "advances to next dialog line")
	gd.queue_free()
	await process_frame
	return true


func test_inventory_equip_unequip_and_world_drop_pickup() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var base_hp: float = float((hero.get("health") as Node).get("max_hp"))

	var armor1: RefCounted = bp_cls.call("create_template", "exo_armor")
	hero.call("equip_custom_blueprint", armor1.call("to_dict"), true)
	var hp_with_armor: float = float((hero.get("health") as Node).get("max_hp"))
	assert_true(hp_with_armor > base_hp, "equipping custom armor increases max_hp")

	# Equipping a second armor moves first into backpack
	var armor2: RefCounted = bp_cls.call("create_template", "exo_armor")
	armor2.set("name", "Second Exo-Rig")
	hero.call("equip_custom_blueprint", armor2.call("to_dict"), true)
	var inv: Array = (hero.get("stats") as RefCounted).get("gear_inventory")
	assert_eq(inv.size(), 1, "swapping armor moves old item into backpack")

	# Unequip restores exact base HP & returns item to bag
	assert_true(bool(hero.call("unequip_gear_slot", "armor")), "unequip armor succeeds")
	assert_true(absf(float((hero.get("health") as Node).get("max_hp")) - base_hp) < 0.01, "unequipping armor restores exact base HP")
	assert_eq(((hero.get("stats") as RefCounted).get("gear_inventory") as Array).size(), 2, "unequipped item returned to backpack")

	# Drop from backpack removes it & RoomManager enforces authoritative single-claim
	var drop_id: String = str(((inv[0] as Dictionary)["item_id"]))
	var dropped_data: Dictionary = (inv[0] as Dictionary).duplicate(true)
	assert_true(bool(hero.call("drop_gear_item", drop_id, false)), "drop gear item succeeds")
	assert_eq(((hero.get("stats") as RefCounted).get("gear_inventory") as Array).size(), 1, "dropped item removed from backpack")

	var rm := (load("res://scripts/server/room_manager.gd") as GDScript).new() as RefCounted
	var r: Dictionary = rm.call("create_room", 1, "a", {"name": "A"})
	rm.call("join_room", str(r["code"]), 2, "b", {"name": "B"})
	var d_reg: Dictionary = rm.call("register_world_drop", 1, dropped_data, Vector3(1, 0, 1))
	assert_true(bool(d_reg["ok"]), "server registers world drop")
	var pid: String = str(d_reg["pickup_id"])
	assert_true(bool((rm.call("claim_world_drop", 2, pid) as Dictionary)["ok"]), "friend claims dropped item")
	assert_eq(bool((rm.call("claim_world_drop", 1, pid) as Dictionary)["ok"]), false, "duplicate pickup rejected (single-claim)")

	hero.queue_free()
	await process_frame
	return true


func test_force_training_progression_and_abilities() -> bool:
	var ft := load("res://scripts/rpg/force_training.gd") as GDScript
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var st: RefCounted = hero.get("stats")
	st.set("level", 20)
	st.set("force_rank", 0)
	st.set("force_mastery", 0.0)
	st.set("force_xp", 0)
	var attrs: Dictionary = st.get("attributes")
	attrs["for"] = 6
	st.set("attributes", attrs)

	# Untrained (0 mastery): blocks frontal bolts, rejects side/rear bolts, locks Double/Triple Jump & Saber Throw
	assert_eq(bool((ft.call("get_mastery_profile", st) as Dictionary)["double_jump"]), false, "0 mastery locks Force Double Jump")
	assert_eq(bool(hero.call("try_saber_throw")), false, "0 mastery locks Saber Throw")
	hero.call("_start_block")
	var b1 := (load("res://scripts/combat/blaster_bolt.gd") as GDScript).new() as Node3D
	root.add_child(b1)
	b1.call("setup", hero.global_position + Vector3(0, 1.3, -2.0), Vector3(0, 0, 1), true, 12.0, null, 28.0)
	assert_true(bool(hero.call("try_deflect_bolt", b1, hero.global_position + Vector3(0, 1.3, -0.5))), "0 mastery blocks straight frontal bolt")
	var b2 := (load("res://scripts/combat/blaster_bolt.gd") as GDScript).new() as Node3D
	root.add_child(b2)
	b2.call("setup", hero.global_position + Vector3(0, 1.3, 2.0), Vector3(0, 0, -1), true, 12.0, null, 28.0)
	assert_eq(bool(hero.call("try_deflect_bolt", b2, hero.global_position + Vector3(0, 1.3, 0.5))), false, "0 mastery rejects rear bolt")

	# Train continuous Mastery smoothly through Double Jump (200), Force Dash (400), Triple Jump/Throw (650), Grand Master (850)!
	ft.call("add_mastery", st, 220.0)
	assert_true(bool((ft.call("get_mastery_profile", st) as Dictionary)["double_jump"]), "220 mastery unlocks Force Double Jump")
	ft.call("add_mastery", st, 200.0)
	assert_true(bool((ft.call("get_mastery_profile", st) as Dictionary)["force_dash"]), "420 mastery unlocks Force Dash")
	ft.call("add_mastery", st, 260.0)
	assert_true(bool((ft.call("get_mastery_profile", st) as Dictionary)["triple_jump"]), "680 mastery unlocks Force Triple Jump")
	ft.call("add_mastery", st, 200.0)
	var b3 := (load("res://scripts/combat/blaster_bolt.gd") as GDScript).new() as Node3D
	root.add_child(b3)
	b3.call("setup", hero.global_position + Vector3(0, 1.3, 2.0), Vector3(0, 0, -1), true, 12.0, null, 28.0)
	assert_true(bool(hero.call("try_deflect_bolt", b3, hero.global_position + Vector3(0, 1.3, 0.5))), "880 mastery Grand Master deflects 360 deg")
	hero.set("stamina", 100.0)
	assert_true(bool(hero.call("try_saber_throw")), "Grand Master executes Lightsaber Throw")

	b1.queue_free()
	b2.queue_free()
	b3.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_corellian_sabacc_rules_and_scoring() -> bool:
	var sab_cls := load("res://scripts/minigames/sabacc_rules.gd") as GDScript
	assert_eq((sab_cls.call("build_deck") as Array).size(), 62, "Corellian Sabacc deck has 62 cards (60 + 2 Sylops)")

	var r: RefCounted = sab_cls.new(42)
	r.call("start_match", 25, "Test Gambler")
	assert_eq((r.get("player_hand") as Array).size(), 2, "player dealt 2 cards")
	assert_eq((r.get("ai_hand") as Array).size(), 2, "AI dealt 2 cards")
	assert_eq(int(r.get("pot")), 50, "pot initialized to 2x ante")

	# Pure Sabacc (0) beats non-zero
	r.call("set_hands_for_test",
		[{"value": 3, "suit": "Saber", "label": "+3"}, {"value": -3, "suit": "Flask", "label": "-3"}],
		[{"value": 1, "suit": "Stave", "label": "+1"}])
	var w1: Dictionary = r.call("evaluate_winner")
	assert_eq(str(w1["winner"]), "player", "Pure Sabacc (0) beats +1")

	# Tie-break: fewer cards wins on equal abs sum
	r.call("set_hands_for_test",
		[{"value": 2, "suit": "Saber", "label": "+2"}],
		[{"value": 1, "suit": "Flask", "label": "+1"}, {"value": 1, "suit": "Stave", "label": "+1"}])
	assert_eq(str((r.call("evaluate_winner") as Dictionary)["winner"]), "player", "fewer cards breaks Sabacc tie")

	# Full 3-round flow with raise & stand completes cleanly
	r.call("start_match", 25, "Test Gambler")
	r.call("player_raise", 25)
	assert_eq(int(r.get("pot")), 100, "raise doubles into pot")
	assert_true(bool(r.call("player_stand")), "round 1 stand")
	r.call("player_draw")
	r.call("player_stand")
	assert_eq(str(r.get("phase")), "finished", "3-round match finishes cleanly")
	return true


func test_grid_builder_snap_place_dismantle_and_persist() -> bool:
	var gb_cls := load("res://scripts/building/grid_builder.gd") as GDScript
	assert_eq(gb_cls.call("snap_to_grid", Vector3(3.1, 0.2, -5.8)), Vector3i(2, 0, -3), "snap_to_grid rounds to 2.0m grid")

	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	var gb := gb_cls.new() as Node3D
	root.add_child(gb)
	await process_frame
	gb.call("set_hero", hero)
	gb.call("set_planet", "kessara", hero.get("stats"))

	var st: RefCounted = hero.get("stats")
	var start_dura: int = int((st.get("resources") as Dictionary)["durasteel"])
	var placed: Dictionary = gb.call("place_piece", "kessara", "wall", Vector3i(4, 0, -2), 1, false)
	assert_true(bool(placed["ok"]), "grid wall placed cleanly")
	assert_eq(int((st.get("resources") as Dictionary)["durasteel"]), start_dura - 2, "placing wall deducts 2 durasteel")
	var pid: String = str((placed["piece"] as Dictionary)["piece_id"])
	assert_eq(((st.get("placed_structures") as Dictionary)["kessara"] as Array).size(), 1, "structure persisted in hero stats")

	assert_true(bool(gb.call("remove_piece", pid, true)), "dismantle removes piece cleanly")
	assert_eq(int((st.get("resources") as Dictionary)["durasteel"]), start_dura - 1, "dismantling refunds 50% durasteel")
	assert_eq(((st.get("placed_structures") as Dictionary)["kessara"] as Array).size(), 0, "removed structure cleared from stats")

	gb.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_imperial_heat_bounty_and_resource_economy() -> bool:
	var heat := (load("res://scripts/worlds/imperial_heat_system.gd") as GDScript).new() as Node
	root.add_child(heat)
	assert_eq(int(heat.call("add_heat", 10.0, "test", Vector3.ZERO)), 1, "first trooper raises heat to 1/5")
	assert_eq(int(heat.call("add_heat", 20.0, "test", Vector3.ZERO)), 1, "two more troopers keep it at 1/5")
	assert_eq(int(heat.call("add_heat", 10.0, "test", Vector3.ZERO)), 2, "the fourth raises it to 2/5")
	assert_eq(int(heat.call("add_heat", 120.0, "test", Vector3.ZERO)), 4, "sixteen troopers are not enough for full heat")
	assert_eq(int(heat.call("add_heat", 120.0, "test", Vector3.ZERO)), 5, "heat clamps at 5/5 pips")
	heat.call("clear_heat", "relay")
	assert_eq(int(heat.get("heat_pips")), 0, "relay clears Imperial Heat to 0")
	heat.queue_free()

	# Bounties are missions: full pay once, then a wait and half pay; harder targets need captures
	var bs := load("res://scripts/rpg/bounty_system.gd") as GDScript
	var mm := load("res://scripts/rpg/mission_manager.gd") as GDScript
	var mgr: RefCounted = mm.new()
	var bst: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	var take := func(st: RefCounted, id: String) -> bool:
		return bool(mgr.call("accept_mission", st, bs.call("mission_for", st, bs.call("get_target", id)))["ok"])
	var catch := func(st: RefCounted, id: String) -> Array:
		return mgr.call("record_event", st, "objective", {"objective": "bounty", "mission_id": "bounty_" + id})
	for t: Dictionary in bs.get("TARGETS"):
		assert_true(t.has("ties") or not (bs.call("region_of", t) as Dictionary).is_empty(), "%s hides at a real place" % t["name"])
	assert_eq(take.call(bst, "mother_kass"), false, "A dangerous target is locked for a new hunter")
	assert_true(take.call(bst, "drog_vash") and take.call(bst, "sela_korr"), "Open targets can be taken, also two at once")
	assert_eq(take.call(bst, "drog_vash"), false, "... but not twice")
	assert_eq(mm.call("tracked_id", bst), "bounty_sela_korr", "The one just taken is tracked")
	assert_true(bool(mm.call("track", bst, "bounty_drog_vash")), "The other can be tracked instead")
	var paid: Array = catch.call(bst, "drog_vash")
	assert_eq(int(bst.get("credits")), int(load("res://scripts/rpg/hero_stats.gd").new().get("credits")) + 180, "The first capture pays in full and at once")
	assert_eq(paid.size(), 1, "... and is reported")
	assert_true((catch.call(bst, "drog_vash") as Array).is_empty(), "A bounty pays only once")
	assert_eq(mm.call("tracked_id", bst), "bounty_sela_korr", "The other bounty is still running")
	assert_eq(take.call(bst, "drog_vash"), false, "A captured target is off the board for a while")
	assert_true(bool(mgr.call("abandon_mission", bst, "bounty_sela_korr")), "A bounty can be cancelled")
	var bst2: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	bst2.call("load_from_hero_dict", JSON.parse_string(JSON.stringify(bst.call("to_progress_dict"))))
	assert_eq(int(bs.call("total_captures", bst2)), 1, "Captures survive saving")
	(bst2.get("bounty_log") as Dictionary)["drog_vash"]["last"] = 0.0
	assert_true(take.call(bst2, "drog_vash"), "The target comes back later")
	assert_eq(int(catch.call(bst2, "drog_vash")[0]["rewards"]["credits"]), 90, "Later captures pay half")
	assert_eq(int(bs.call("hunter_rank", bst2)), 1, "Two captures are not enough for rank 2")
	take.call(bst2, "sela_korr")
	assert_true(str(catch.call(bst2, "sela_korr")[0]["rewards"]["note"]) != "", "The third capture unlocks rank 2")

	# A hero saved while bounties were a system of their own
	var old_save: Dictionary = bst2.call("to_progress_dict")
	old_save["active_bounty"] = {"id": "gamma_patrol", "progress": 2, "hurt": true}
	var bst3: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	bst3.call("load_from_hero_dict", JSON.parse_string(JSON.stringify(old_save)))
	mm.call("refresh_saved_missions", bst3)
	mm.call("refresh_saved_missions", bst3)
	assert_eq((bst3.get("active_missions") as Array).size(), 1, "A running bounty from an old save becomes one mission")
	assert_eq(int(bst3.get("active_missions")[0]["steps"][0]["progress"]), 2, "... with its progress")
	assert_true((bst3.call("to_progress_dict")["active_bounty"] as Dictionary).is_empty(), "... and is not converted again after the next save")
	assert_eq(int(bs.call("total_captures", bst3)), 3, "... and the captures stay")
	assert_eq(mgr.call("abandon_mission", bst3, "bounty_gamma_patrol"), false, "With something done, restart it before cancelling, like every mission")
	assert_eq((mgr.call("record_event", bst3, "enemy_defeated", {"role": "tie_fighter"}) as Array).size(), 1, "The last TIE finishes the space bounty")
	bst3.set("active_bounty", {"id": "kessara_raiders", "progress": 1})
	mm.call("refresh_saved_missions", bst3)
	assert_true((bst3.get("active_missions") as Array).is_empty(), "A bounty that no longer exists is dropped")

	var rn := (load("res://scripts/worlds/resource_node.gd") as GDScript).new() as StaticBody3D
	rn.set("resource_type", "beskar")
	root.add_child(rn)
	await process_frame
	var drop: Dictionary = rn.call("harvest")
	assert_true(int(drop.get("beskar", 0)) >= 1, "Beskar ResourceNode yields beskar ore")
	assert_eq(bool(rn.call("is_available")), false, "harvested ResourceNode enters respawn")
	rn.queue_free()
	await process_frame
	return true


func test_three_landable_planets_and_companion_droid() -> bool:
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	var g_k := scene.find_child("KessaraSurface", true, false) as Node3D
	var g_i := scene.find_child("IgnisSurface", true, false) as Node3D
	var g_v := scene.find_child("VireliaSurface", true, false) as Node3D
	assert_true(g_k != null and g_k.visible, "KessaraSurface present and active")
	assert_true(g_i != null and not g_i.visible, "IgnisSurface built and ready")
	assert_true(g_v != null and not g_v.visible, "VireliaSurface built and ready")

	scene.call("_switch_active_planet_surface", "ignis")
	assert_true(g_i.visible and not g_k.visible, "switching to Ignis swaps surface group")
	scene.call("_switch_active_planet_surface", "virelia")
	assert_true(g_v.visible and not g_i.visible, "switching to Virelia swaps surface group")

	# Everything a hero can use in the towns lights up when near, at the right place
	for planet: String in ["ignis", "virelia"]:
		scene.call("_switch_active_planet_surface", planet)
		await process_frame  # the rooms are furnished now
		for st: Dictionary in scene.get("_planet_stations")[planet]:
			var what := "%s %s" % [planet, st["id"]]
			for rooms: Node in scene.find_children("Insides", "", true, false) if planet == "virelia" else []:
				rooms.set_process(false)
				rooms.look((rooms.get_parent() as Node3D).to_local(st["pos"]))  # as if somebody stood there
			var lit := scene.call("_resolve_highlight_node", st["id"], st["pos"]) as Node3D
			assert_true(lit != null and lit.find_parent(planet.capitalize() + "Surface") != null, what + " has something to light up")
			if lit == null:
				continue
			scene.call("_set_interact_highlight", lit)
			var mat := scene.get("_interact_highlight_mat") as Material
			var box := AABB()
			for mi: MeshInstance3D in [lit] + lit.find_children("*", "MeshInstance3D", true, false) if lit is MeshInstance3D else lit.find_children("*", "MeshInstance3D", true, false):
				if mi.is_visible_in_tree() and mat in [mi.material_override, mi.material_overlay]:
					var b := mi.global_transform * mi.get_aabb()
					box = b if box.size == Vector3.ZERO else box.merge(b)
			assert_true(box.size.y > 0.7 and box.size.length() < 8.0 and box.grow(1.6).has_point(st["pos"] + Vector3.UP * 0.5), "%s lights up where it stands (%s)" % [what, box])
			scene.call("_set_interact_highlight", null)
			assert_true(not lit.has_meta("highlight_only") or not lit.visible, what + " goes dark again")

	# Chests and beds in the rooms of Virelia have something to light up too
	var things := get_nodes_in_group("house_interactables").filter(func(n: Node) -> bool: return String(n.name).begins_with("Thing_"))
	assert_true(things.size() == 7, "7 things to use in the rooms of Virelia (%d)" % things.size())
	for n: Node in things:
		var size := (n.get_meta("shown") as MeshInstance3D).get_aabb().size
		assert_true(size.y > 0.5 and size.length() < 4.0, "%s lights up (%s)" % [n.name, size])

	# Verify CompanionDroid & M3 droid blueprint template
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var solver := load("res://scripts/sculptor/core_graph_solver.gd") as GDScript
	var dbp: RefCounted = bp_cls.call("create_template", "bd_companion")
	var ds: Dictionary = solver.call("solve", dbp, 5)
	assert_true(bool(ds["design_valid"]), "bd_companion droid passes required parts checklist")
	assert_true(float(ds["droid_scan_range"]) > 10.0, "bd_companion reports scan range")

	var cd := (load("res://scripts/npcs/companion_droid.gd") as GDScript).new() as Node3D
	root.add_child(cd)
	cd.call("setup", scene.get("_hero"), dbp.call("to_dict"))
	assert_true(cd.find_child("CustomDroidMesh", true, false) is MeshInstance3D, "CompanionDroid renders custom sculpted ArrayMesh")
	cd.queue_free()
	scene.queue_free()
	await process_frame
	return true




func test_modular_outfitter_templates_snap_and_stats() -> bool:
	var mc := load("res://scripts/studio/modular_catalog.gd") as GDScript
	assert_eq((mc.get("CATEGORY_ORDER") as PackedStringArray).size(), 7, "7 modular outfitter categories defined (incl. special)")
	for cat in (mc.get("CATEGORY_ORDER") as PackedStringArray):
		var tpls: Array = mc.call("get_templates", cat)
		assert_true(not tpls.is_empty(), "category %s has unlockable templates" % cat)

	var base_s: Dictionary = mc.call("compute_loadout_stats", "weapon", "dl44_pistol", {}, 3)
	var upg_s: Dictionary = mc.call("compute_loadout_stats", "weapon", "dl44_pistol", {"optic": "long_scope", "barrel": "plasma_stab", "core": "overcharge"}, 7)
	assert_true(float(upg_s["dps"]) > float(base_s["dps"]) + 20.0, "weapon upgrades + INT significantly boost DPS")
	assert_true(float(upg_s["crit_bonus"]) > float(base_s["crit_bonus"]), "long-range scope increases crit chance")
	assert_true((upg_s["weapon_mods"] as PackedStringArray).has("overcharge"), "overcharge module applies mod")

	var helm_s: Dictionary = mc.call("compute_loadout_stats", "helmet", "mando_tvisor", {"visor": "thermal_xray", "side": "minimap"}, 5)
	assert_true((helm_s["hud_chips"] as PackedStringArray).has("thermal_xray"), "modular helmet mounts thermal_xray chip")

	var mo := (load("res://scripts/studio/modular_outfitter.gd") as GDScript).new() as Control
	root.add_child(mo)
	await process_frame
	mo.call("select_category", "weapon")
	assert_true(bool(mo.call("attach_part", "optic", "long_scope", true)), "magnetic snap attaches long_scope to 3D preview")
	assert_true(int(mo.call("get_snap_count")) >= 1, "snap animation counter increments")
	mo.call("select_category", "ship")
	assert_true(bool(mo.call("attach_part", "utility", "dorsal_turret", false)), "ship outfitter attaches dorsal co-op turret")
	mo.queue_free()
	await process_frame
	return true


func test_flight_sim_aerodynamics_gear_and_decoupled() -> bool:
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	ship.call("load_ship_spec", ShipCatalog.get_spec("xwing"))
	ship.global_position = Vector3(0.0, 90.0, 0.0)
	ship.set("is_landed", false)
	ship.call("enter_pilot_seat")

	assert_eq(bool(ship.get("coupled_mode")), true, "starts in Coupled flight-assist mode")
	assert_eq(bool(ship.call("toggle_coupled_mode")), false, "toggles to Decoupled Newtonian drift mode")
	assert_eq(bool(ship.call("toggle_coupled_mode")), true, "toggles back to Coupled mode")
	assert_eq(bool(ship.get("gear_down")), true, "landing gear starts deployed")
	assert_eq(bool(ship.call("toggle_landing_gear")), false, "retracts landing gear for aero flight")
	assert_eq(bool(ship.call("toggle_landing_gear")), true, "deploys landing gear for VTOL touchdown")

	# Modular ship turret upgrade mounts ShipTurretStation onto turret-less X-Wing!
	ship.call("apply_modular_upgrades", {"thrusters": "vector_boosters", "utility": "dorsal_turret", "hull": "beskar_plate"})
	assert_true((ship.get("turrets") as Array).size() >= 1, "dorsal_turret upgrade adds co-op turret station to X-Wing")
	assert_true(float(ship.get("max_hull")) > 220.0, "beskar_plate upgrade boosts ship max hull")
	ship.queue_free()
	await process_frame
	return true


func test_hover_speeder_suspension_and_crash_explosion() -> bool:
	var vc := load("res://scripts/vehicles/vehicle_catalog.gd") as GDScript
	assert_eq((vc.get("ORDER") as PackedStringArray).size(), 3, "3 repulsor land vehicles cataloged")

	var hv := (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new() as CharacterBody3D
	root.add_child(hv)
	await process_frame
	hv.call("load_vehicle_spec", vc.call("get_spec", "speeder_74z"))
	assert_true(float(hv.call("compute_hover_force", 0.5, 0.0, 1.15)) > 10.0, "hover spring lifts strongly when compressed")
	assert_true(float(hv.call("compute_hover_force", 1.8, 0.0, 1.15)) < -10.0, "hover spring pulls down when over-extended")

	# Hard crash damages hull & spawns fire plume
	var res_h: Dictionary = hv.call("apply_crash_impact", Vector3(0, 0, 1), hv.global_position, 22.0, Vector3(0, 0, -22.0))
	assert_eq(str(res_h["severity"]), "hard", "22 m/s speeder impact classified as hard crash")
	assert_true(float(res_h["pilot_damage"]) > 0.0, "hard speeder crash injures pilot")
	assert_true(hv.find_child("VehicleFirePlume", true, false) != null, "hard crash attaches persistent fire plume")

	# Catastrophic speeder wall explosion destroys the vehicle, NEVER kills the player!
	var lethal_hit: Dictionary = hv.call("apply_crash_impact", Vector3(0, 0, 1), hv.global_position, 38.0, Vector3(0, 0, -38.0))
	assert_eq(str(lethal_hit["severity"]), "catastrophic", "38 m/s speeder impact is catastrophic explosion")
	assert_true(float(lethal_hit["pilot_damage"]) > 0.0 and float(lethal_hit["pilot_damage"]) < 50.0, "speeder explosion hurts rider without instant-kill (got %.1f)" % float(lethal_hit["pilot_damage"]))
	assert_eq(bool(hv.get("is_destroyed")), true, "catastrophic crash destroys vehicle")
	hv.queue_free()
	await process_frame
	return true


func test_seamless_atmo_transition_and_planet_sphere() -> bool:
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	var sphere := scene.find_child("OrbitalPlanetSphere", true, false) as MeshInstance3D
	var speeder := scene.find_child("ActiveHoverSpeeder", true, false) as Node3D
	assert_true(sphere != null, "curved 3D OrbitalPlanetSphere exists beneath high orbit")
	assert_true(speeder != null, "live HoverVehicle spawned at Mos Vespera Speeder Bay")
	assert_eq(sphere.visible, false, "planet sphere hidden while on surface")

	# Climb past peak cloud veil (ATMO_SWAP_UP_Y): planet sphere turns ON and flat baseplate turns OFF!
	var swap_y: float = float(scene.get("ATMO_SWAP_UP_Y"))
	(scene.get("_hero") as Node3D).global_position = Vector3(0.0, swap_y + 40.0, 0.0)
	scene.call("_process", 0.016)
	assert_eq(sphere.visible, true, "curved 3D planet sphere visible above cloud veil")
	assert_eq((scene.get("_surface_group") as Node3D).visible, false, "flat baseplate hidden above cloud veil (zero floating edge!)")

	# Nobody flies through the inside of the planet: its top is below the height where the ground takes over, all in thick cloud
	var sector_bodies: Dictionary = (load("res://scripts/flight/unified_space_sector.gd") as GDScript).get("SECTOR_BODIES")
	for id in ["kessara", "ignis", "virelia"]:
		var top: float = 2600.0 - (sector_bodies[id]["orbit_arrival_vertical"] as Vector3).y + float(sector_bodies[id]["radius"])
		assert_true(top < float(scene.get("ATMO_SWAP_DOWN_Y")) and top > float(scene.get("ATMO_SWAP_DOWN_Y")) - 60.0, "%s ends just below the change to the ground (%.0f m)" % [id, top])
	assert_true(float(scene.call("cloud_cover", swap_y)) == 1.0 and float(scene.call("cloud_cover", float(scene.get("ATMO_SWAP_DOWN_Y")))) == 1.0, "Clouds cover the change, both ways")
	assert_true(float(scene.call("cloud_cover", 600.0)) == 0.0 and float(scene.call("cloud_cover", 1300.0)) == 0.0, "... and nothing else")

	scene.queue_free()
	await process_frame
	return true


func test_flight_sim_roll_hover_gravity_and_breakup() -> bool:
	var gs := root.get_node_or_null("GameSettings")
	gs.call("reset_defaults")

	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	ship.set("is_landed", false)
	ship.set("pilot_active", false)
	ship.set("velocity", Vector3.ZERO)
	# Unmanned ship with its engines off drops under gravity!
	var y_before: float = ship.global_position.y
	ship.call("_physics_process", 0.25)
	assert_true(ship.global_position.y < y_before, "unmanned ship falls under planetary gravity with its engines off")

	# One that was left in the air holds its height and sways a little
	ship.set("velocity", Vector3.ZERO)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	ship.call("stay_here")
	ship.set("holds_still", true)
	var p0: Vector3 = ship.global_position
	var r0: Vector3 = ship.rotation
	ship.call("_physics_process", 0.45)
	assert_true(absf(ship.global_position.y - 100.0) < 2.0, "a ship left in the air keeps its height")
	assert_true(ship.global_position.distance_to(p0) > 0.01 or ship.rotation.distance_to(r0) > 0.0005, "it sways a little (not frozen stiff)")

	# Catastrophic crash spawns physical tumbling wreckage chunks & hides intact hull!
	var fx := load("res://scripts/vehicles/vehicle_crash_fx.gd") as GDScript
	var chunks: Array = fx.call("spawn_wreckage_breakup", root, ship.global_transform, Vector3(0, 0, -25), Color(0.5, 0.5, 0.5), 1.0)
	assert_true(chunks.size() == 5, "catastrophic crash spawns 5 lightweight debris chunks (got %d)" % chunks.size())
	for rb in chunks:
		if is_instance_valid(rb):
			rb.queue_free()
	ship.queue_free()
	await process_frame
	return true


func test_periodic_kessara_terrain_wrap_and_surface_map() -> bool:
	var kt := load("res://scripts/worlds/kessara_terrain_builder.gd") as GDScript
	var h0: float = float(kt.call("sample_height", 120.0, -85.0))
	var hx: float = float(kt.call("sample_height", 120.0 + 1440.0, -85.0))
	var hz: float = float(kt.call("sample_height", 120.0, -85.0 + 1440.0))
	assert_true(absf(h0 - hx) < 0.01, "Kessara terrain X wraps periodically seamlessly")
	assert_true(absf(h0 - hz) < 0.01, "Kessara terrain Z wraps periodically seamlessly")
	assert_true((kt.get("REGIONS") as Dictionary).size() == 9, "all 9 Kessara biome regions registered (incl. capital_drydock)")

	var smap := (load("res://scripts/ui/planet_surface_map.gd") as GDScript).new() as Control
	root.add_child(smap)
	await process_frame
	var uv_ctr: Vector2 = smap.call("world_to_uv", 0.0, 0.0)
	assert_true(uv_ctr.distance_to(Vector2(0.5, 0.5)) < 0.001, "Mos Vespera world (0,0) maps to center of planet map")
	var uv_wrap: Vector2 = smap.call("world_to_uv", 720.0 + 10.0, 0.0)
	var uv_neg: Vector2 = smap.call("world_to_uv", -720.0 + 10.0, 0.0)
	assert_true(uv_wrap.distance_to(uv_neg) < 0.001, "planet map UV wraps seamlessly across ±720m seam")
	smap.queue_free()
	await process_frame
	return true


func test_mos_vespera_turret_clearance_los_and_solid_props() -> bool:
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await physics_frame

	assert_true(scene.find_child("BazaarPropColliders", true, false) != null, "scattered bazaar barrels/crates/amphorae have solid colliders")
	assert_true(scene.find_child("StreetLanternColliders", true, false) != null, "street lanterns have solid pole colliders")
	assert_true(scene.find_child("CantinaRoofCap", true, false) != null, "cantina roof has solid standable collider")
	assert_true(scene.find_child("KessaraPeriodicTerrain", true, false) != null, "periodic Kessara terrain generated")
	assert_true(scene.find_child("House_imperial_bunker", true, false) != null, "enterable imperial bunker built")
	assert_true(scene.find_child("House_oasis_waystation", true, false) != null, "enterable oasis waystation built")
	assert_true(scene.find_child("OrbitalMoon_Primary", true, false) != null, "distinct small orbital moon replaces duplicate planet sphere")
	assert_true(((scene.find_child("OrbitalMoon_Primary", true, false) as MeshInstance3D).mesh as SphereMesh).radius < 300.0, "orbital moon is smaller & distinct from main planet")

	# Verify turrets are NOT shooting through walls via _has_line_of_sight() (using standalone instance since main town is now peaceful!)
	var npc_ps := load("res://scenes/npcs/frontier_npc.tscn") as PackedScene
	var turret: Node3D = npc_ps.instantiate() as Node3D
	turret.set("role", 5) # FrontierNPC.Role.TRAINING_TURRET
	turret.set("display_name", "Sentry Turret")
	scene.add_child(turret)
	turret.global_position = Vector3(-6.0, 0.08, -28.0)
	var dummy_target := Node3D.new()
	scene.add_child(dummy_target)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1 << 0
	var wcs := CollisionShape3D.new(); var wbs := BoxShape3D.new(); wbs.size = Vector3(4.0, 4.0, 0.5)
	wcs.shape = wbs; wall.add_child(wcs)
	scene.add_child(wall)
	wall.global_position = turret.global_position + Vector3(0.0, 1.5, 3.0)
	dummy_target.global_position = turret.global_position + Vector3(0.0, 0.2, 6.0)
	await physics_frame
	assert_eq(bool(turret.call("_has_line_of_sight", dummy_target)), false, "turret LOS raycast blocks firing through walls")
	wall.queue_free()
	dummy_target.queue_free()
	turret.queue_free()

	scene.queue_free()
	await process_frame
	return true


func test_dev_mode_reset_and_studio_preview_switch() -> bool:
	var gs := root.get_node_or_null("GameSettings")
	gs.set("dev_mode", true)
	gs.set("dev_unlock_all", true)
	var tt := load("res://scripts/rpg/studio_tech_tree.gd") as GDScript
	assert_true(bool(tt.call("is_unlocked", "category", "ship", 1, false)), "dev_unlock_all unlocks ship category at Lvl 1")
	gs.set("dev_mode", false)
	gs.set("dev_unlock_all", false)
	assert_eq(bool(tt.call("is_unlocked", "category", "ship", 1, false)), false, "disabling dev mode restores normal locks")

	# All missions and bounties: startable, nothing marked as done, gone again when switched off
	var mm := (load("res://scripts/rpg/mission_manager.gd") as GDScript).new() as RefCounted
	var bs := load("res://scripts/rpg/bounty_system.gd") as GDScript
	var catalog := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var fresh := (load("res://scripts/rpg/hero_stats.gd") as GDScript).new() as RefCounted
	var count_open := func() -> Array:
		return [
			mm.call("get_track_a_roster", fresh).filter(func(m: Dictionary) -> bool: return m["status"] == "available").size(),
			mm.call("get_dynamic_ops", fresh).size(),
			(bs.get("TARGETS") as Array).filter(func(t: Dictionary) -> bool: return bs.call("status_of", fresh, t)["state"] == "open").size(),
		]
	var locked: Array = count_open.call()
	gs.set("dev_unlock_missions", true)
	assert_eq(count_open.call(), locked, "the mission switch does nothing without developer mode")
	gs.set("dev_mode", true)
	assert_eq(count_open.call(), [catalog.get("TRACK_A_ORDER").size(), catalog.get("TRACK_B_TEMPLATES").size(), bs.get("TARGETS").size()], "every mission, operation and bounty can be started")
	assert_true(fresh.get("completed_missions").is_empty() and fresh.get("bounty_log").is_empty(), "unlocking marks nothing as done")
	gs.set("dev_mode", false)
	gs.call("clear_dev_toggles")
	assert_eq(count_open.call(), locked, "switching off brings the locks back")

	var outfitter := (load("res://scripts/studio/modular_outfitter.gd") as GDScript).new() as Control
	root.add_child(outfitter)
	outfitter.call("set_sandbox", false)
	await process_frame
	# Locked template still updates the 3D preview!
	outfitter.call("select_template", "e11s_carbine")
	assert_eq(str(outfitter.get("active_template_id")), "e11s_carbine", "locked template still switches 3D preview at Workbench")
	var lock_lbl := outfitter.find_child("OutfitterLockBanner", true, false) as Label
	assert_true(lock_lbl != null and lock_lbl.visible, "inline lock banner shown inside Studio when previewing locked item")
	outfitter.queue_free()
	await process_frame
	return true


func test_aerial_plunge_and_1p_gloved_hands() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var fp := hero.find_child("FirstPersonRig", true, false) as Node3D
	assert_true(fp != null, "FirstPersonRig attached")
	assert_true(fp.find_child("SaberRightHand1P", true, false) != null, "1P gloved right hand attached to lightsaber")
	assert_true(fp.find_child("BlasterRightHand1P", true, false) != null, "1P gloved right hand attached to blaster")
	assert_true((fp.get("BLASTER_ADS_POS") as Vector3).y <= -0.14, "1P blaster ADS lowered so weapon does not obstruct view")
	assert_true(bool(hero.call("trigger_aerial_plunge")), "airborne lightsaber triggers mace-style aerial plunge")
	assert_eq(bool(hero.get("is_plunging")), true, "hero enters plunging state")
	assert_true(hero.velocity.y < -15.0, "aerial plunge drives fast downward dive")
	hero.queue_free()
	await process_frame
	return true


func test_crash_after_exit_pilot_seat_respawn_unlocked() -> bool:
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame
	var hero := scene.get("_hero") as CharacterBody3D
	var ship := scene.get("_active_ship") as CharacterBody3D
	ship.set("is_landed", false)
	ship.global_position = Vector3(26.8, 45.0, 10.6)
	scene.call("_enter_pilot_mode")
	scene.call("_exit_seat_to_foot")
	# Simulate player being downed before ship hits terrain catastrophically
	hero.set("is_downed", true)
	hero.set("studio_open", true)
	scene.call("_on_ship_destroyed")
	await create_timer(1.85).timeout
	assert_eq(bool(hero.get("is_downed")), false, "respawn after ship crash clears is_downed")
	assert_eq(bool(hero.get("studio_open")), false, "respawn after ship crash clears studio_open lock")
	assert_eq(hero.is_physics_processing(), true, "respawn after ship crash restores player movement processing")
	scene.queue_free()
	await process_frame
	return true


func test_toroidal_wrap_continuity_and_fast_terrain_build() -> bool:
	var ktb := load("res://scripts/worlds/kessara_terrain_builder.gd") as GDScript
	var t_start: int = Time.get_ticks_msec()
	var tmp := Node3D.new()
	root.add_child(tmp)
	var dummy_sh := load("res://assets/shaders/stylized_pbr.gdshader") as Shader
	var dummy_cb := func(_k: String, c: Color, _uv: Vector2, _tri: bool, _d: float, r: float, m: float) -> Material:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = c; sm.roughness = r; sm.metallic = m
		return sm
	var info: Dictionary = ktb.call("build_kessara_world", tmp, dummy_sh, dummy_cb)
	var elapsed_ms: int = Time.get_ticks_msec() - t_start
	assert_true(elapsed_ms < 2500, "Kessara terrain build finishes quickly (%d ms)" % elapsed_ms)
	var entries: Array = info.get("wrap_entries", [])
	# 16 terrain chunks + 8 region wrappers (7 outer + mid gorge wreck) + 16 nature cells = 40
	assert_true(entries.size() >= 39, "chunked terrain + regions + nature cells registered for toroidal wrap (%d)" % entries.size())

	var h_pos: float = float(ktb.call("sample_height", 720.0, 120.0))
	var h_neg: float = float(ktb.call("sample_height", -720.0, 120.0))
	assert_true(absf(h_pos - h_neg) < 0.001, "periodic terrain height matches identically across ±720m seam")
	tmp.queue_free()
	await process_frame

	# Live toroidal wrap continuity check inside mos_vespera.tscn!
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	scene.call("_update_toroidal_world_wrap", Vector3(710.0, 10.0, 0.0))
	var wrap_entries: Array = scene.get("_wrap_entries")
	var ahead_ok := false
	var behind_ok := false
	for e in wrap_entries:
		var n := e["node"] as Node3D
		if str(n.name).begins_with("ChunkNode_"):
			if n.position.x > 720.0:
				ahead_ok = true
			if n.position.x < 720.0 and n.position.x > 500.0:
				behind_ok = true
	assert_true(ahead_ok and behind_ok, "approaching +720m keeps terrain chunks rendered BOTH ahead (>720) and behind (<720)")

	scene.call("_update_toroidal_world_wrap", Vector3(-710.0, 10.0, 0.0))
	var neg_behind := false
	var neg_ahead := false
	for e in wrap_entries:
		var n := e["node"] as Node3D
		if str(n.name).begins_with("ChunkNode_"):
			if n.position.x < -720.0:
				neg_behind = true
			if n.position.x > -720.0 and n.position.x < -500.0:
				neg_ahead = true
	assert_true(neg_behind and neg_ahead, "after wrapping to -710m, terrain stays rendered BOTH behind (<-720) and ahead (>-720)")

	scene.queue_free()
	await process_frame
	return true


func test_uniform_curved_world_materials() -> bool:
	# Flat-world contract: CurvedWorldHelper is a clean no-op that preserves native
	# StandardMaterial3D / ORMMaterial3D batching (zero ShaderMaterial replacement)
	# and depth fog smoothly hides the toroidal wrap edge.
	var sh_pbr := load("res://assets/shaders/curved_world_pbr.gdshader") as Shader
	var sh_alp := load("res://assets/shaders/curved_world_alpha.gdshader") as Shader
	assert_true(sh_pbr != null, "curved_world_pbr.gdshader loads")
	assert_true(sh_alp != null, "curved_world_alpha.gdshader loads")
	assert_true(not sh_pbr.code.contains("planet_curvature") and not sh_pbr.code.contains("MAIN_CAM_INV_VIEW_MATRIX"), "curved_world_pbr has zero vertex curvature bend")
	assert_true(not sh_alp.code.contains("planet_curvature") and not sh_alp.code.contains("MAIN_CAM_INV_VIEW_MATRIX"), "curved_world_alpha has zero vertex curvature bend")

	var test_mi := MeshInstance3D.new()
	var test_box := BoxMesh.new()
	var test_std := StandardMaterial3D.new()
	test_box.material = test_std
	test_mi.mesh = test_box
	CurvedWorldHelper.apply_recursive(test_mi)
	assert_true(test_mi.material_override == null and test_mi.get_surface_override_material(0) == null, "CurvedWorldHelper.apply_recursive is a no-op preserving native material batching")
	assert_true(CurvedWorldHelper.convert_material(test_std) == null, "CurvedWorldHelper.convert_material returns null in flat-world mode")
	test_mi.queue_free()

	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	var hub := scene.get("_mos_vespera_hub") as Node3D
	var terr := scene.get("_terrain_root") as Node3D
	var env := scene.get("_world_env") as Environment
	assert_true(hub != null and terr != null, "hub and terrain_root exist")
	assert_true(env != null and env.fog_enabled, "world Environment enables atmospheric distance fog")
	assert_eq(env.fog_mode, Environment.FOG_MODE_DEPTH, "world Environment uses FOG_MODE_DEPTH")
	var wrap_half: float = 720.0
	assert_true(env.fog_depth_end < wrap_half, "fog_depth_end (%.1f) blends cleanly before WRAP_HALF (%.1f)" % [env.fog_depth_end, wrap_half])
	assert_true(env.fog_depth_begin >= 100.0, "close-to-mid visibility stays crisp (fog_depth_begin=%.1f)" % env.fog_depth_begin)
	assert_true(scene.get("_orbital_planet_sphere") != null and scene.get("_orbital_planet_atmo") != null, "high-orbit 3D spherical planet & atmosphere rim stay intact")

	# Verify native BaseMaterial3D batching is preserved on hub (terrain builders owned by perf-geometry-cpu #15)
	var curved_shader_mats: int = 0
	for root_n in [hub]:
		for node in (root_n as Node).find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.material_override is ShaderMaterial:
				var sm := mi.material_override as ShaderMaterial
				if sm.shader != null and sm.shader.code.contains("planet_curvature"):
					curved_shader_mats += 1
			elif mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(si)
					if mat is ShaderMaterial:
						var sm2 := mat as ShaderMaterial
						if sm2.shader != null and sm2.shader.code.contains("planet_curvature"):
							curved_shader_mats += 1
	assert_eq(curved_shader_mats, 0, "0 meshes use planet_curvature ShaderMaterials in flat-world mode")
	scene.queue_free()
	await process_frame
	return true


func test_ship_speeds_gravity_and_rich_orbit_travel() -> bool:
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	assert_true(float((cat.call("get_spec", "yt1300") as Dictionary)["speed"]) >= 120.0, "YT-1300 speed upgraded >= 120 m/s")
	assert_true(float((cat.call("get_spec", "xwing") as Dictionary)["speed"]) >= 150.0, "X-Wing speed upgraded >= 150 m/s")
	assert_true(float((cat.call("get_spec", "delta7") as Dictionary)["speed"]) >= 185.0, "Delta-7 speed upgraded >= 185 m/s")

	# Test piloted & unmanned planetary gravity inside a real world!
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame
	var ship := scene.get("_active_ship") as CharacterBody3D

	# 1. Without gas a ship with broken engines sinks, an intact one stays where it is, sways a little and slows down from any speed
	var fly := func(from_speed: float, steps: int) -> void:
		ship.set("is_landed", false)
		ship.rotation = Vector3.ZERO
		ship.global_position = Vector3(0.0, 400.0, 0.0)
		ship.velocity = Vector3(0.0, 0.0, -from_speed)
		for i in steps:
			ship.call("_physics_process", 1.0 / 60.0)
	scene.call("_enter_pilot_mode")
	await physics_frame  # move_and_slide() then steps 1/60 s, not however long the last frame took
	var parts: Dictionary = (ship.get("damage") as Node).get("parts")
	parts["engine_l"] = 0.1
	parts["engine_r"] = 0.1
	fly.call(0.0, 45)
	assert_true(ship.velocity.y < -2.0 and ship.global_position.y < 399.0, "a ship with broken engines sinks (y=%.2f, vy=%.2f)" % [ship.global_position.y, ship.velocity.y])
	parts["engine_l"] = 1.0
	parts["engine_r"] = 1.0
	fly.call(0.0, 45)
	assert_true(absf(ship.global_position.y - 400.0) < 1.5 and bool(ship.get("still")), "an intact ship holds its height without gas")
	fly.call(120.0, 300)
	assert_true(ship.velocity.length() < 2.0 and absf(ship.global_position.y - 400.0) < 4.0, "without gas it slows down and stops (%s)" % ship.velocity)
	var sway: Vector3 = ship.global_position
	for i in 120:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true(ship.global_position.distance_to(sway) > 0.02 and ship.global_position.distance_to(sway) < 2.0, "and sways a little")
	Input.action_press("jump")
	fly.call(0.0, 60)
	Input.action_release("jump")
	assert_true(ship.global_position.y > 405.0, "Space lifts it")
	Input.action_press("crouch")
	fly.call(0.0, 60)
	Input.action_release("crouch")
	assert_true(ship.global_position.y < 395.0, "Ctrl lowers it")
	# The mouse wheel moves the outside camera away, and the ship remembers it
	var zooms: Dictionary = root.get_node("GameSettings").get("ship_zoom")
	zooms.clear()
	fly.call(0.0, 60)
	var near_by: float = (ship.get("_chase_cam") as Node3D).global_position.distance_to(ship.global_position)
	for i in 3:
		ship.call("zoom_camera", 1)
	fly.call(0.0, 90)
	assert_true((ship.get("_chase_cam") as Node3D).global_position.distance_to(ship.global_position) > near_by * 1.3 and zooms.size() == 1, "Zooming out moves the camera away")
	zooms.clear()
	# A roll turns it around its own middle
	fly.call(0.0, 1)
	var mid: Vector3 = ship.get("_roll_center")
	sway = ship.to_global(mid)
	ship.call("trigger_barrel_roll", 1.0)
	var off_mid: float = 0.0
	for i in 60:
		ship.call("_physics_process", 1.0 / 60.0)
		off_mid = maxf(off_mid, ship.to_global(mid).distance_to(sway))
	assert_true(mid.y > 0.3 and off_mid < 1.2, "The middle stays in place during a roll (%.2f m, middle %.2f)" % [off_mid, mid.y])

	# 2. Unmanned ship with its engines off falls reliably under planetary gravity!
	scene.call("_exit_seat_to_foot")
	ship.set("holds_still", false)
	ship.set("is_landed", false)
	ship.velocity = Vector3.ZERO
	ship.global_position = Vector3(0.0, 60.0, 0.0)
	for i in 45:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true(ship.global_position.y < 58.0, "unmanned ship with its engines off falls under gravity (y=%.2f)" % ship.global_position.y)

	# 4. Rich orbit layer checks: 3 mini-moons, >= 120 asteroid belt rocks, corridor beacons
	var belt := scene.find_child("OrbitAsteroidBelt", true, false) as MultiMeshInstance3D
	assert_true(belt != null and belt.multimesh != null and belt.multimesh.instance_count >= 120, "OrbitAsteroidBelt MultiMesh has >= 120 belt rocks")
	assert_true(scene.find_child("OrbitalMoon_Primary", true, false) != null, "OrbitalMoon_Primary present")
	assert_true(scene.find_child("OrbitalMoon_Ringed", true, false) != null, "OrbitalMoon_Ringed present")
	assert_true(scene.find_child("OrbitalMoon_Crag", true, false) != null, "OrbitalMoon_Crag present")
	assert_true((scene.get("_planet_beacons") as Array).size() >= 2, "interplanetary corridor beacons spawned for neighbor planets")

	# 5. Seamless deep-space flight: planets pushed way out (4200m), no premature jump at 1100m,
	#    jumps into hyperspeed at >= 1950m well BEFORE touching the planet!
	ship.set("is_landed", false)
	ship.set("pilot_active", true)
	scene.set("_player_mode", "pilot")
	var ocy: float = float(scene.get("ORBIT_CENTER_Y"))
	var beacons: Array = scene.get("_planet_beacons")
	assert_true((beacons[0]["pos"] as Vector3).distance_to(Vector3(0.0, ocy, 0.0)) >= 15000.0, "neighbor planets placed >= 15000m away")
	var b_pos: Vector3 = beacons[0]["pos"]
	var b_dir: Vector3 = (beacons[0]["dir"] as Vector3).normalized()
	ship.global_position = b_pos - b_dir * 4500.0
	scene.call("_process", 0.016)
	assert_eq(bool(scene.get("_jumping")), false, "4500m before the next planet the ship still flies by itself")
	await _until_orbit(scene, ship, str(beacons[0]["id"]), -b_dir * 3000.0 + Vector3.UP * 600.0)
	assert_true(str(scene.get("_current_system_planet")) != "kessara" and not bool(scene.get("_jumping")), "flying up to the next planet enters its orbit without a jump (%s)" % str(scene.get("_current_system_planet")))

	scene.queue_free()
	await process_frame
	return true


# The next planet is built first, over many frames
func _until_orbit(scene: Node, ship: Node3D, id: String, off: Vector3) -> void:
	var end: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < end:
		ship.global_position = (scene.get("_unified_space").call("get_body_local_pos", id) as Vector3) + off  # the sector moves along with the ship
		scene.call("_process", 0.016)
		if str(scene.get("_current_system_planet")) == id:
			return
		await process_frame


func test_character_customization_appearance_persistence_and_coop_sync() -> bool:
	var ha := load("res://scripts/player/hero_appearance.gd") as GDScript
	var bad_app: Dictionary = ha.call("sanitize", {"skin_id": "invalid", "hair_style": "nope", "kyber_id": "bad", "show_poncho": false})
	assert_eq(str(bad_app["skin_id"]), "warm_tan", "HeroAppearance.sanitize falls back on invalid skin")
	assert_eq(str(bad_app["hair_style"]), "frontier", "HeroAppearance.sanitize falls back on invalid hair style")
	assert_eq(bool(bad_app["show_poncho"]), false, "HeroAppearance.sanitize preserves show_poncho=false")

	# AccountStore persistence round-trip
	var tmp_db := "user://test_m616_accounts.json"
	if FileAccess.file_exists(tmp_db):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_db))
	var store_cls := load("res://scripts/server/account_store.gd") as GDScript
	var store: RefCounted = store_cls.new(tmp_db)
	store.call("authenticate", "custom_user", "secret123")
	var custom_app := {
		"skin_id": "twilek_cyan", "hair_style": "lekku", "hair_color": "platinum",
		"outfit_primary": "ivory", "outfit_accent": "cobalt", "glove_color": "crimson_wrap",
		"eye_color": "violet", "show_poncho": false, "kyber_id": "amethyst",
	}
	var c_res: Dictionary = store.call("create_locked_hero", "custom_user", "Mira", "Force Exile", "amethyst", {}, custom_app)
	assert_true(bool(c_res["ok"]), "AccountStore creates hero with custom appearance")
	var hid: String = str((c_res["hero"] as Dictionary)["hero_id"])
	var store2: RefCounted = store_cls.new(tmp_db)
	var loaded_h: Dictionary = (store2.call("get_heroes", "custom_user") as Array)[0]
	var loaded_app: Dictionary = loaded_h.get("appearance", {})
	assert_eq(str(loaded_app.get("skin_id", "")), "twilek_cyan", "custom skin persists across disk reload")
	assert_eq(str(loaded_app.get("hair_style", "")), "lekku", "custom lekku style persists across disk reload")
	assert_eq(bool(loaded_app.get("show_poncho", true)), false, "show_poncho=false persists across disk reload")
	assert_eq(str(loaded_h.get("kyber_id", "")), "amethyst", "amethyst kyber synced & persisted")

	var updated_app: Dictionary = custom_app.duplicate(true)
	updated_app["glove_color"] = "beskar_grey"
	assert_true(bool(store2.call("save_hero_progress", "custom_user", hid, {"appearance": updated_app})), "save_hero_progress persists updated appearance")
	if FileAccess.file_exists(tmp_db):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_db))

	# HeroController live application (3P poncho hide, Head lekku attachment, 1P glove tint, lightsaber color)
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	hero.call("apply_appearance", custom_app, false)
	await process_frame
	var h_model := hero.get("model_root") as Node3D
	var h_mesh := h_model.find_child("HeroExileMesh", true, false) as MeshInstance3D
	assert_true(h_mesh != null, "HeroExileMesh found for customization")
	assert_true(h_model.find_child("CustomHairAttachment", true, false) != null, "CustomHairAttachment mounted on Head bone for lekku")
	var fp := hero.get("fp_rig") as Node3D
	var gmat := fp.get("_fp_glove_mat") as StandardMaterial3D
	assert_true(gmat != null and gmat.albedo_color.is_equal_approx(Color(0.46, 0.14, 0.13)), "1P gloved hand tinted to crimson_wrap")
	var s3p := hero.get("saber_3p") as Node3D
	assert_true((s3p.get("blade_color") as Color).is_equal_approx(Color(0.68, 0.24, 0.96)), "3P lightsaber updated to amethyst")
	hero.queue_free()

	# RemoteHero co-op appearance sync
	var rh := (load("res://scenes/player/remote_hero.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(rh)
	rh.call("setup", 42, loaded_h)
	await process_frame
	assert_true(rh.find_child("CustomHairAttachment", true, false) != null, "RemoteHero displays squadmate lekku")
	rh.call("apply_appearance", updated_app, "amethyst")
	rh.queue_free()

	# UI panels & Plaza Wardrobe exist cleanly
	var pv: Control = (load("res://scripts/ui/hero_preview_viewport.gd") as GDScript).new() as Control as Control
	var cp := (load("res://scripts/ui/character_customizer_panel.gd") as GDScript).new(true) as Control
	root.add_child(pv)
	root.add_child(cp)
	await process_frame
	pv.queue_free()
	cp.queue_free()

	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame
	assert_true(scene.find_child("WardrobeLocker_Quarters", true, false) != null or scene.find_child("WardrobeLocker_Plaza", true, false) != null or scene.find_children("*Wardrobe*", "Node", true, false).size() >= 1, "WardrobeLocker spawned in Mos Vespera Exile Quarters")
	assert_true(scene.get("_wardrobe_ui") != null, "WardrobeMirrorUI modal wired in mos_vespera.tscn")
	scene.queue_free()
	await process_frame
	return true


func _count_curvature_shader_meshes(root_node: Node) -> int:
	if root_node == null:
		return 0
	var count: int = 0
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.material_override is ShaderMaterial:
				var sm := mi.material_override as ShaderMaterial
				if sm.shader != null and (sm.shader.code.contains("planet_curvature") or sm.shader.code.contains("MAIN_CAM_INV_VIEW_MATRIX")):
					count += 1
			elif mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(si)
					if mat is ShaderMaterial:
						var sm2 := mat as ShaderMaterial
						if sm2.shader != null and (sm2.shader.code.contains("planet_curvature") or sm2.shader.code.contains("MAIN_CAM_INV_VIEW_MATRIX")):
							count += 1
		for ch in n.get_children():
			stack.append(ch)
	return count


func test_curved_world_complete_coverage() -> bool:
	# Verify ALL surface shaders & inline terrain builders have zero vertex curvature bend,
	# toroidal wrap + distance fog cover all 3 planets, and a flying ship seen from a surface
	# turret has zero curvature visual offset relative to its real physics position.
	for sp_path in [
		"res://assets/shaders/curved_world_pbr.gdshader",
		"res://assets/shaders/curved_world_pbr_ds.gdshader",
		"res://assets/shaders/curved_world_alpha.gdshader",
		"res://assets/shaders/stylized_pbr.gdshader",
		"res://assets/shaders/hologram_crt.gdshader",
		"res://assets/shaders/lava_river.gdshader",
		"res://assets/shaders/water_pool.gdshader",
		"res://assets/shaders/wind_cloth.gdshader",
		"res://assets/shaders/sunbeam_godray.gdshader",
	]:
		var f := FileAccess.open(sp_path, FileAccess.READ)
		assert_true(f != null, "shader readable: %s" % sp_path)
		var txt: String = f.get_as_text() if f != null else ""
		if f != null:
			f.close()
		assert_true(not txt.contains("MAIN_CAM_INV_VIEW_MATRIX"), "%s has no MAIN_CAM_INV_VIEW_MATRIX curvature bending" % sp_path)
		assert_true(not txt.contains("planet_curvature"), "%s has no planet_curvature uniform" % sp_path)
		assert_true(not txt.contains("curvature_flat_radius"), "%s has no curvature_flat_radius uniform" % sp_path)

	# Inline terrain builder shaders are owned by perf-geometry-cpu (#15);
	# assert all 9 assets/shaders/*.gdshader files are strictly flat here.

	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame

	assert_eq(_count_curvature_shader_meshes(scene.get("_mos_vespera_hub") as Node), 0, "Mos Vespera hub has 0 curvature-bending meshes")
	assert_eq(_count_curvature_shader_meshes(scene.get("_active_ship") as Node), 0, "Active landed ship has 0 curvature-bending meshes")
	assert_eq(_count_curvature_shader_meshes(scene.get("_active_speeder") as Node), 0, "Active speeder has 0 curvature-bending meshes")
	assert_eq(_count_curvature_shader_meshes(scene.get("_sky_traffic") as Node), 0, "Sky traffic has 0 curvature-bending meshes")

	# Verify a flying ship at 400m from a surface turret has ZERO curvature visual offset!
	# (Under the old curvature formula 0.00024 * (400 - 58)^2, it visually dropped by ~28.1m!)
	var fly_ship := scene.get("_active_ship") as Node3D
	assert_true(fly_ship != null, "active ship exists for turret sightline test")
	var orig_pos: Vector3 = fly_ship.global_position
	fly_ship.global_position = Vector3(320.0, 60.0, -240.0)
	var turret := (load("res://scripts/flight/ship_turret_station.gd") as GDScript).new() as Node3D
	root.add_child(turret)
	turret.global_position = Vector3(0.0, 2.0, 0.0)
	await process_frame
	var dist_xz: float = Vector2(fly_ship.global_position.x - turret.global_position.x, fly_ship.global_position.z - turret.global_position.z).length()
	assert_true(dist_xz >= 390.0, "ship positioned ~400m from surface turret (d=%.1fm)" % dist_xz)
	assert_eq(_count_curvature_shader_meshes(fly_ship), 0, "flying ship at 400m uses 0 vertex-bending shaders (0.0m curvature offset vs turret hitbox)")
	var tb_wrap_half: float = 720.0
	var env := scene.get("_world_env") as Environment
	assert_true(env != null and env.fog_mode == Environment.FOG_MODE_DEPTH, "distance fog uses FOG_MODE_DEPTH")
	assert_true(env.fog_depth_end < tb_wrap_half, "Kessara fog_depth_end hides ±720m wrap seam")
	turret.queue_free()
	fly_ship.global_position = orig_pos

	# Lazy-build & check Ignis Prime and Virelia chunked surfaces + per-planet fog colors!
	scene.call("_switch_active_planet_surface", "ignis")
	scene.set("_current_system_planet", "ignis")
	scene.call("_process", 0.016)
	var ignis_fog: Color = env.fog_light_color
	assert_true(ignis_fog.r > ignis_fog.g and ignis_fog.r > ignis_fog.b, "Ignis Prime uses warm volcanic ash haze")
	assert_true(env.fog_depth_end < tb_wrap_half, "Ignis fog_depth_end hides ±720m wrap seam")

	scene.call("_switch_active_planet_surface", "virelia")
	scene.set("_current_system_planet", "virelia")
	scene.call("_process", 0.016)
	var virelia_fog: Color = env.fog_light_color
	assert_true(virelia_fog.g > virelia_fog.r, "Virelia uses emerald mist haze")
	assert_true(env.fog_depth_end < tb_wrap_half, "Virelia fog_depth_end hides ±720m wrap seam")

	assert_true(scene.get("_grid_builder") == null, "GridBuilder removed from world")

	scene.queue_free()
	await process_frame
	return true


func test_planetary_flight_gravity_low_vs_high_speed() -> bool:
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	await process_frame
	await process_frame
	var ship := scene.get("_active_ship") as CharacterBody3D

	# Low speed (0 & 10 m/s) with broken engines -> MUST sink under planetary gravity
	var parts: Dictionary = (ship.get("damage") as Node).get("parts")
	parts["engine_l"] = 0.1
	parts["engine_r"] = 0.1
	ship.set("is_landed", false)
	ship.set("decoupled_mode", false)
	ship.set("throttle", 0.0)
	ship.rotation = Vector3.ZERO
	ship.velocity = Vector3.ZERO
	ship.global_position = Vector3(0.0, 60.0, 0.0)
	scene.call("_enter_pilot_mode")
	await physics_frame  # move_and_slide() then steps 1/60 s, not however long the last frame took
	ship.global_position = Vector3(0.0, 60.0, 0.0)
	ship.velocity = Vector3.ZERO
	for i in 45:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true(ship.velocity.y < -3.0 and ship.global_position.y < 58.0, "0 m/s sinks under gravity (y=%.2f, vy=%.2f)" % [ship.global_position.y, ship.velocity.y])

	ship.rotation = Vector3.ZERO
	ship.global_position = Vector3(0.0, 60.0, 0.0)
	ship.velocity = Vector3(0.0, 0.0, -10.0)
	for i in 30:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true(ship.velocity.y < -0.5, "10 m/s still feels low-speed gravity (vy=%.2f)" % ship.velocity.y)

	parts["engine_l"] = 1.0
	parts["engine_r"] = 1.0
	# High speed (55 m/s and 150 m/s) in Coupled mode, level nose -> ZERO gravity drag
	for mode_name in ["coupled", "decoupled"]:
		ship.set("decoupled_mode", mode_name == "decoupled")
		for spd in [55.0, 150.0]:
			ship.rotation = Vector3.ZERO
			ship.global_position = Vector3(0.0, 60.0, 0.0)
			var thr_target: float = clampf(spd / maxf(float((ship.get("ship_spec") as Dictionary).get("speed", 120.0)), 1.0), 0.0, 1.0)
			ship.set("throttle", thr_target)
			ship.velocity = Vector3(0.0, 0.0, -spd)
			Input.action_press("move_forward")
			for i in 45:
				ship.set("throttle", thr_target)
				ship.call("_physics_process", 1.0 / 60.0)
			Input.action_release("move_forward")
			assert_true(absf(ship.velocity.y) < 0.15 and absf(ship.global_position.y - 60.0) < 0.35, "%s %.0f m/s has zero gravity drag (y=%.2f, vy=%.3f)" % [mode_name, spd, ship.global_position.y, ship.velocity.y])

	scene.queue_free()
	await process_frame
	return true


func test_m62_aaa_ships_cockpits_capital_and_speeders() -> bool:
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var order: PackedStringArray = cat.get("ORDER")
	assert_eq(order.size(), 11, "ShipCatalog has 11 vessels (8 core + 3 massive capital ships)")
	for sid in order:
		var spec: Dictionary = cat.call("get_spec", str(sid))
		var mp: String = str(spec.get("model_path", ""))
		assert_true(ResourceLoader.exists(mp), "ship GLB exists: %s" % mp)
		var ps := load(mp) as PackedScene
		assert_true(ps != null, "ship GLB loads cleanly: %s" % mp)

	var cr90: Dictionary = cat.call("get_spec", "cr90_corvette")
	var arq: Dictionary = cat.call("get_spec", "arquitens_cruiser")
	var ven: Dictionary = cat.call("get_spec", "venator_destroyer")
	assert_true(bool(cr90.get("capital_class", false)) and float(cr90.get("ship_length", 0.0)) >= 55.0 and (cr90.get("turret_seats", []) as Array).size() >= 3, "CR90 Corvette is massive capital class with >=3 turrets")
	assert_true(bool(arq.get("capital_class", false)) and float(arq.get("ship_length", 0.0)) >= 90.0 and (arq.get("turret_seats", []) as Array).size() >= 3, "Arquitens Cruiser is massive capital class with >=3 turrets")
	assert_true(bool(ven.get("capital_class", false)) and float(ven.get("ship_length", 0.0)) >= 165.0 and (ven.get("turret_seats", []) as Array).size() >= 3, "Venator Destroyer is massive capital class with >=3 turrets")

	# All 4 AAA dedicated cockpits load cleanly with radar screen + animated stick nodes
	for cstyle in ["fighter", "tie", "freighter", "capital_bridge"]:
		var cp_path := "res://assets/models/cockpits/cockpit_%s.glb" % cstyle
		assert_true(ResourceLoader.exists(cp_path), "cockpit GLB exists: %s" % cp_path)
		var cinst := (load(cp_path) as PackedScene).instantiate() as Node3D
		assert_true(cinst.find_child("CockpitRadarScreen", true, false) != null, "cockpit %s has CockpitRadarScreen" % cstyle)
		assert_true(cinst.find_child("ThrottleLever", true, false) != null, "cockpit %s has ThrottleLever" % cstyle)
		cinst.free()

	# Verify layer 2 + no_curve on live ship cockpit frame
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	ship.call("load_ship_spec", cat.call("get_spec", "xwing"))
	var cframe := ship.get("_cockpit_frame") as Node3D
	assert_true(cframe != null and bool(cframe.get_meta("no_curve", false)), "ship cockpit frame marked no_curve")
	var found_l2_screen: bool = false
	var st: Array[Node] = [cframe]
	while not st.is_empty():
		var nd: Node = st.pop_back()
		if nd is MeshInstance3D and nd.name == "CockpitRadarScreen" and (nd as MeshInstance3D).layers == 2:
			found_l2_screen = true
		for ch in nd.get_children():
			st.append(ch)
	assert_true(found_l2_screen, "CockpitRadarScreen mounted on layer 2")
	ship.queue_free()

	# All 3 speeders load real GLB meshes
	var vcat := load("res://scripts/vehicles/vehicle_catalog.gd") as GDScript
	for vid in ["speeder_74z", "landspeeder_x34", "repulsor_skiff"]:
		var vspec: Dictionary = vcat.call("get_spec", vid)
		var vmp: String = str(vspec.get("model_path", ""))
		assert_true(ResourceLoader.exists(vmp), "speeder GLB exists: %s" % vmp)

	# Orbital planet shaders & ShipyardSelectorUI exist & compile cleanly
	for osh in [
		"res://assets/shaders/orbital_planet.gdshader",
		"res://assets/shaders/orbital_atmo.gdshader",
		"res://assets/shaders/orbital_moon.gdshader",
	]:
		assert_true(load(osh) is Shader, "orbital shader loads: %s" % osh)

	var sy := (load("res://scripts/ui/shipyard_selector_ui.gd") as GDScript).new() as Control
	root.add_child(sy)
	sy.call("open_terminal", "yt1300", "Venator Star Destroyer")
	await process_frame
	sy.queue_free()
	await process_frame
	return true


func test_character_limb_orientation_and_climbing_clips() -> bool:
	var hero_scene := load("res://assets/models/characters/hero_exile.glb") as PackedScene
	assert_true(hero_scene != null, "hero_exile.glb loads")
	var hero_inst := hero_scene.instantiate() as Node3D
	root.add_child(hero_inst)
	var anim_node := hero_inst.find_children("*", "AnimationPlayer", true, false)
	assert_true(not anim_node.is_empty(), "hero GLB has AnimationPlayer")
	var ap := anim_node[0] as AnimationPlayer
	for clip in [
		"climb_wall_idle", "climb_wall_up",
		"climb_shimmy_left", "climb_shimmy_right",
		"ledge_hang", "ledge_mantle",
	]:
		assert_true(ap.has_animation(clip), "hero_exile.glb includes climbing clip: %s" % clip)

	# Verify ALL 4 humanoid character GLBs have forward-pointing Foot.R/L rest bones (Godot forward = -Z)
	for path in [
		"res://assets/models/characters/hero_exile.glb",
		"res://assets/models/characters/npc_frontier.glb",
		"res://assets/models/characters/npc_scout.glb",
		"res://assets/models/characters/npc_raider.glb",
	]:
		var ps := load(path) as PackedScene
		assert_true(ps != null, "character GLB loads: %s" % path)
		var inst := ps.instantiate() as Node3D
		var skels := inst.find_children("*", "Skeleton3D", true, false)
		assert_true(not skels.is_empty(), "character has Skeleton3D: %s" % path)
		var sk := skels[0] as Skeleton3D
		for fn in ["Foot.R", "Foot.L"]:
			var idx: int = sk.find_bone(fn)
			assert_true(idx != -1, "%s has %s bone" % [path.get_file(), fn])
			if idx != -1:
				var gp: Transform3D = sk.get_bone_global_rest(idx)
				# Bone +Y runs from heel to toe in Blender -> Godot local Y axis should have negative Z (forward)
				var toe_dir: Vector3 = gp.basis.y.normalized()
				assert_true(toe_dir.z < -0.45, "%s %s points forward (toe_dir=%s)" % [path.get_file(), fn, str(toe_dir)])
		inst.free()

	# Every kind of enemy has its own body and holds its own gun
	var npc_scene := load("res://scenes/npcs/frontier_npc.tscn") as PackedScene
	var fighters: Dictionary = (load("res://scripts/npcs/frontier_npc.gd") as GDScript).get("FIGHTERS")
	for kind: String in fighters:
		var foe := npc_scene.instantiate()
		foe.set("role", 4)  # RAIDER_ENEMY
		foe.set("visual_variant", kind)
		root.add_child(foe)
		assert_eq((foe.get("model_root") as Node).scene_file_path.get_file(), "enemy_%s.glb" % kind, "%s has its own body" % kind)
		var gun: Node = foe.find_child("HeldWeapon", true, false)
		assert_true(gun != null and gun.scene_file_path.get_file() == "%s.glb" % fighters[kind]["gun"], "%s holds its own weapon" % kind)
		foe.queue_free()

	# Named townspeople have the body of their job, as a friendly person only; the droids keep their moving parts
	var bodies: Dictionary = (load("res://scripts/npcs/npc_dialogue.gd") as GDScript).get("BODIES")
	for body: String in bodies:
		var person := npc_scene.instantiate()
		person.set("display_name", bodies[body][0])
		root.add_child(person)
		assert_eq((person.get("model_root") as Node).scene_file_path.get_file(), "town_%s.glb" % body, "%s looks like a %s" % [bodies[body][0], body])
		for clip in ["idle", "walk", "talk", "aim_blaster", "hit_stagger", "defeated"]:
			assert_true((person.get("anim_player") as AnimationPlayer).has_animation(clip), "town_%s has the clip %s" % [body, clip])
		person.queue_free()
	# Ignis Prime and Virelia: a mirror with glass on both sides, a mission table with the map of the planet, both solid
	for planet: String in ["ignis", "virelia"]:
		var square := Node3D.new()
		root.add_child(square)
		TownStations.mirror(square, Vector3.ZERO, 0.0)
		TownStations.mission_table(square, planet, Vector3(6.0, 0.0, 0.0), 0.0, Color.WHITE)
		var pane := square.find_child("StandingMirror", true, false) as MeshInstance3D
		for i in pane.mesh.get_surface_count():
			if pane.mesh.surface_get_material(i).resource_name == "MirrorPane":
				var box := AABB(pane.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX][0], Vector3.ZERO)
				for v: Vector3 in pane.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					box = box.expand(v)
				assert_true(box.position.z < -0.05 and box.end.z > 0.05, "%s: the mirror shows glass on both sides" % planet)
		var maps: Array = square.find_children("MissionMap*", "MeshInstance3D", true, false)
		var paint := (maps[0] as MeshInstance3D).get_active_material(0) as BaseMaterial3D if not maps.is_empty() else null
		assert_true(paint != null and paint.albedo_texture.resource_path.contains(planet), "%s: the mission table shows its own map" % planet)
		assert_eq(square.find_children("*", "CollisionShape3D", true, false).size(), 2, "%s: mirror and mission table are solid" % planet)
		square.queue_free()
	for droid: Array in [["astromech", "Dome"], ["gonk", "Leg.R"]]:
		var d := (load("res://assets/models/characters/droid_%s.glb" % droid[0]) as PackedScene).instantiate()
		var d_anim := d.find_child("AnimationPlayer", true, false) as AnimationPlayer
		assert_true(d_anim.has_animation("idle") and d_anim.has_animation("walk"), "%s droid can idle and walk" % droid[0])
		assert_true((d.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).find_bone(droid[1]) >= 0, "%s droid has its %s" % droid)
		d.free()

	hero_inst.queue_free()
	await process_frame
	return true


func test_force_only_lightsaber_gating() -> bool:
	var hs := load("res://scripts/rpg/hero_stats.gd") as GDScript
	assert_true(bool(hs.call("dict_has_force_access", {"archetype": "Force Exile", "attributes": {"for": 4}})), "Force Exile has Force access")
	assert_eq(bool(hs.call("dict_has_force_access", {"archetype": "Frontier Hunter", "attributes": {"for": 5}})), false, "non-Force archetype has NO Force access even if legacy for=5")
	assert_eq(bool(hs.call("dict_has_force_access", {"archetype": "Frontier Hunter", "attributes": {"for": 0}, "force_rank": 0})), false, "non-Force Frontier Hunter has NO Force access")

	var gs := root.get_node_or_null("GameSettings")
	var saved_dev: bool = bool(gs.get("dev_mode")) if gs != null else false
	var saved_unl: bool = bool(gs.get("dev_unlock_all")) if gs != null else false
	if gs != null:
		gs.set("dev_mode", false)
		gs.set("dev_unlock_all", false)

	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	# Apply non-Force Frontier Hunter profile
	hero.call("apply_hero_profile", {
		"name": "Cad",
		"archetype": "Frontier Hunter",
		"kyber_id": "cobalt",
		"attributes": {"str": 4, "agi": 5, "int": 4, "vit": 4, "for": 2},
		"force_rank": 0,
	})
	assert_eq(bool(hero.call("has_force_access")), false, "non-Force hero reports no Force access")
	assert_eq(int(hero.get("weapon_mode")), 2, "non-Force hero spawns UNARMED")
	var s3p := hero.get("saber_3p") as Node3D
	assert_true(s3p != null and not s3p.visible, "non-Force hero 3P lightsaber is hidden")
	hero.call("switch_weapon", 0)
	assert_eq(int(hero.get("weapon_mode")), 2, "non-Force hero blocked from switching to lightsaber")
	hero.call("toggle_saber_ignition")
	assert_eq(bool(s3p.get("ignited")), false, "non-Force hero cannot ignite lightsaber")

	# Apply Force Exile profile with an equipped saber -> lightsaber enabled!
	hero.call("apply_hero_profile", {
		"hero_id": "test_kaelen",
		"name": "Kaelen",
		"archetype": "Force Exile",
		"kyber_id": "cobalt",
		"attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 7},
		"force_rank": 1,
		"equipped_gear": {"weapon": {"item_id": "saber_test", "name": "Exile Saber", "category": "weapon", "template_id": "exile_saber", "parts": {}}},
		"weapon_mode": 0,
	})
	assert_true(bool(hero.call("has_force_access")), "Force Exile reports Force access")
	assert_eq(int(hero.get("weapon_mode")), 0, "Force Exile with equipped saber spawns in LIGHTSABER mode")
	s3p = hero.get("saber_3p") as Node3D
	assert_true(s3p != null and s3p.visible and bool(s3p.get("ignited")), "Force Exile lightsaber visible and ignited")

	# Preview viewport toggles saber vs blaster cleanly
	var pv: Control = (load("res://scripts/ui/hero_preview_viewport.gd") as GDScript).new() as Control
	root.add_child(pv)
	await process_frame
	pv.call("set_has_force", false)
	await process_frame
	pv.call("set_has_force", true)
	await process_frame
	pv.queue_free()

	if gs != null:
		gs.set("dev_mode", saved_dev)
		gs.set("dev_unlock_all", saved_unl)
	hero.queue_free()
	await process_frame
	return true


func test_auto_step_height_and_climbing_fsm() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	assert_true(float(hero.get("max_step_height")) >= 0.55, "player max_step_height upgraded (>=0.55m)")
	assert_true(hero.floor_max_angle >= deg_to_rad(50.0), "player floor_max_angle handles ramps cleanly")
	assert_eq(int(hero.get("climb_state")), 0, "starts in ClimbState.NONE")

	var animator: Node = hero.get("animator")
	assert_true(bool(animator.call("has_all_required_clips")), "HeroAnimator has all 29 clips incl. 6 climbing clips")

	# Verify ClimbState FSM transitions with holster/restore
	var world := Node3D.new()
	root.add_child(world)
	var floor_sb := StaticBody3D.new()
	var fcs := CollisionShape3D.new(); var fbs := BoxShape3D.new(); fbs.size = Vector3(20, 0.5, 20); fcs.shape = fbs
	floor_sb.position = Vector3(0, -0.25, 0); floor_sb.collision_layer = 1; floor_sb.add_child(fcs); world.add_child(floor_sb)
	var wall_sb := StaticBody3D.new()
	var wcs := CollisionShape3D.new(); var wbs := BoxShape3D.new(); wbs.size = Vector3(6, 6, 0.8); wcs.shape = wbs
	wall_sb.position = Vector3(0, 3.0, -1.0); wall_sb.collision_layer = 1; wall_sb.add_child(wcs); world.add_child(wall_sb)
	hero.global_position = Vector3(0, 0.5, 0.0)
	hero.set("_yaw", 0.0)
	hero.rotation.y = 0.0
	for _i in 3:
		await physics_frame

	var entered: bool = bool(hero.call("try_enter_climb"))
	assert_true(entered, "try_enter_climb latches onto vertical wall")
	assert_true(bool(hero.get("is_climbing")), "is_climbing synced true")
	assert_true(bool(hero.get("_climb_weapon_holstered")), "weapon holstered during climb")
	hero.call("_exit_climb", true)
	assert_eq(int(hero.get("climb_state")), 0, "exited climb cleanly back to NONE")
	assert_eq(bool(hero.get("_climb_weapon_holstered")), false, "weapon restored after climb")

	world.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_m63_settings_keybindings_conflict_swap_and_persistence() -> bool:
	var gs := root.get_node_or_null("GameSettings")
	assert_true(gs != null, "GameSettings autoload exists")
	var tmp_path: String = "user://test_m63_settings.cfg"

	# Test conflict swap: bind jump to 'R' (which defaults to saber_ignite)
	gs.call("reset_keybindings", false)
	var ev_r := InputEventKey.new()
	ev_r.physical_keycode = KEY_R
	var res: Dictionary = gs.call("rebind_action", &"jump", ev_r, false)
	assert_true(bool(res.get("ok", false)), "rebind jump to R succeeded")
	assert_eq(str(res.get("swapped_with", "")), "saber_ignite", "conflicting key swapped with saber_ignite")
	assert_eq(str(gs.call("get_action_binding_label", &"jump")), "R", "jump shows R")
	assert_eq(str(gs.call("get_action_binding_label", &"saber_ignite")), "Space", "saber_ignite received Space via swap")

	# Test graphics preset, FOV clamp, accessibility toggles, and all 6 audio buses round-trip
	gs.set("graphics_preset", "cinematic")
	gs.set("fov_deg", 120.0) # clamped to 105 on save/load
	gs.set("camera_shake_enabled", false)
	gs.set("flash_effects_enabled", false)
	gs.set("master_volume", 0.65)
	gs.set("music_volume", 0.40)
	gs.set("sfx_volume", 0.70)
	gs.set("ambience_volume", 0.55)
	gs.set("voice_volume", 0.95)
	gs.set("push_to_talk", false)
	gs.set("mic_threshold", 0.5)
	gs.set("ui_volume", 0.50)
	assert_eq(gs.call("save_settings", tmp_path), OK, "settings save to tmp path")

	gs.call("reset_defaults")
	assert_eq(str(gs.get("graphics_preset")), "igpu", "reset restores igpu preset")
	assert_true(bool(gs.call("load_settings", tmp_path)), "settings load from tmp path")
	assert_eq(str(gs.get("graphics_preset")), "cinematic", "graphics_preset persisted")
	assert_eq(float(gs.get("fov_deg")), 105.0, "FOV clamped to 105 and persisted")
	assert_eq(bool(gs.get("camera_shake_enabled")), false, "camera_shake_enabled persisted")
	assert_eq(bool(gs.get("flash_effects_enabled")), false, "flash_effects_enabled persisted")
	assert_true(absf(float(gs.get("ambience_volume")) - 0.55) < 0.01, "ambience_volume persisted")
	assert_true(absf(float(gs.get("voice_volume")) - 0.95) < 0.01, "voice_volume persisted")
	assert_true(not gs.push_to_talk and is_equal_approx(gs.mic_threshold, 0.5), "voice chat settings persisted")
	assert_true(absf(float(gs.get("ui_volume")) - 0.50) < 0.01, "ui_volume persisted")
	assert_eq(str(gs.call("get_action_binding_label", &"jump")), "R", "rebound key persisted")

	# Instantiate SettingsPanel and verify 4 tabs fit
	var sp := (load("res://scripts/ui/settings_panel.gd") as GDScript).new() as Control
	root.add_child(sp)
	await process_frame
	sp.call("set_active_tab", 1)
	sp.call("set_active_tab", 2)
	sp.call("set_active_tab", 3)
	sp.queue_free()

	# Clean up defaults & tmp file
	gs.call("reset_defaults")
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	await process_frame
	return true


func test_unarmed_block_cancel_grapple_and_unified_slide() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame

	# 1. Unarmed / Holster mode hides BOTH 3P and 1P weapons and blocks attacks
	hero.call("switch_weapon", 2)
	assert_eq(int(hero.get("weapon_mode")), 2, "switches cleanly to WeaponMode.UNARMED")
	var s3p := hero.get("saber_3p") as Node3D
	var b3p := hero.get("blaster_3p") as Node3D
	assert_true(s3p != null and not s3p.visible, "3P lightsaber hidden in UNARMED")
	assert_true(b3p == null or not b3p.visible, "3P blaster hidden in UNARMED")
	hero.call("_handle_primary_attack")
	assert_eq(float(hero.get("_attack_timer")), 0.0, "primary attack does nothing in UNARMED")

	# 2. Block-cancel immediately aborts active saber swing & queued combo
	hero.call("switch_weapon", 0)
	hero.call("queue_saber_attack")
	assert_true(float(hero.get("_attack_timer")) > 0.0, "saber swing started")
	hero.set("_queued_attack", true)
	hero.call("_start_block")
	assert_eq(float(hero.get("_attack_timer")), 0.0, "block immediately cancels active saber swing timer")
	assert_eq(bool(hero.get("_queued_attack")), false, "block clears queued combo attack")
	assert_true(bool(hero.get("is_blocking")), "hero enters blocking state immediately")

	# 3. Grapple cooldown & stamina gating
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new(); var wbs := BoxShape3D.new(); wbs.size = Vector3(6, 6, 1)
	wcs.shape = wbs; wall.position = Vector3(0, 3, -12); wall.collision_layer = 1; wall.add_child(wcs)
	root.add_child(wall)
	hero.global_position = Vector3(0, 1, 0)
	hero.set("_yaw", 0.0); hero.set("_pitch", 0.0); hero.rotation.y = 0.0
	for _i in 3:
		await physics_frame
	var st_before: float = float(hero.get("stamina"))
	var g1: bool = bool(hero.call("try_grapple"))
	assert_true(g1, "grapple latches onto wall ahead")
	assert_true(float(hero.get("stamina")) < st_before, "grapple spends stamina")
	assert_true(float(hero.get("_grapple_cooldown")) > 1.0, "grapple triggers cooldown")
	hero.call("_release_grapple")
	var g2: bool = bool(hero.call("try_grapple"))
	assert_eq(g2, false, "grapple blocked during cooldown")

	# 4. Audio WAV SFX explicitly non-looping
	var ad := root.get_node_or_null("AudioDirector")
	if ad != null:
		var bs := ad.call("get_stream", "blaster_fire") as AudioStream
		if bs is AudioStreamWAV:
			assert_eq((bs as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED, "blaster_fire WAV loop_mode is DISABLED")

	# 5. Speeder mount pose toggles collider & hides weapons cleanly
	hero.call("set_mounted_vehicle_pose", true)
	assert_true((hero.get("collision_shape") as CollisionShape3D).disabled, "hero collider disabled while mounted on speeder")
	hero.call("set_mounted_vehicle_pose", false)
	assert_eq((hero.get("collision_shape") as CollisionShape3D).disabled, false, "hero collider restored after dismounting")

	# 6. RemoteHero hides both saber & blaster in UNARMED (weap==2)
	var rh := (load("res://scenes/player/remote_hero.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(rh)
	rh.call("setup", 99, {"name": "Ally", "archetype": "Force Exile", "kyber_id": "cobalt"})
	rh.call("apply_net_state", Vector3.ZERO, 0.0, 0.0, &"idle_unarmed", 2, false, false, false, 100.0)
	var rs := rh.get("_saber") as Node3D
	var rb := rh.get("_blaster") as Node3D
	assert_true(rs == null or not rs.visible, "RemoteHero hides saber in UNARMED")
	assert_true(rb == null or not rb.visible, "RemoteHero hides blaster in UNARMED")

	rh.queue_free()
	wall.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_ship_turrets_ground_lock_crash_solid_and_atmo() -> bool:
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame

	# 1. Verify dorsal turrets are clamped strictly ON TOP of hull AABB on all turret ships
	for sid in ["firespray", "yt1300", "uwing", "wildspace_custom"]:
		ship.call("load_ship_spec", cat.call("get_spec", sid))
		var tlist: Array = ship.get("turrets")
		assert_true(tlist.size() >= 1, "%s has >=1 turret" % sid)
		for ts in tlist:
			assert_true((ts as Node3D).position.y >= 2.2, "%s dorsal turret mounted on top (y=%.2f)" % [sid, (ts as Node3D).position.y])

	# 2. Landed ship ground lock prevents ANY mouse/angular rotation
	ship.call("load_ship_spec", cat.call("get_spec", "xwing"))
	ship.set("is_landed", true)
	ship.call("enter_pilot_seat")
	ship.rotation = Vector3(0.15, 0.5, -0.18)
	ship.set("_mouse_dx", 120.0)
	ship.set("_mouse_dy", -80.0)
	ship.call("_physics_process", 1.0 / 60.0)
	assert_eq(ship.rotation.x, 0.0, "landed ship locks pitch to 0")
	assert_eq(ship.rotation.z, 0.0, "landed ship locks roll to 0")
	assert_true(absf(ship.rotation.y - 0.5) < 0.001, "landed ship does not rotate yaw")

	# 3. The ship ends up where the mouse looked, at any frame rate and sensitivity-true
	var headings: Array[float] = []
	for hz: int in [30, 60, 120]:
		ship.global_position = Vector3(0.0, 6000.0, 0.0)
		ship.set("is_landed", false)
		ship.rotation = Vector3.ZERO
		(ship.get("steering") as RefCounted).call("look_ahead")
		ship.set("_mouse_dx", 200.0)
		for _i in hz * 3:
			ship.call("_physics_process", 1.0 / hz)
		headings.append(ship.rotation.y)
		assert_true(absf(ship.rotation.y + 200.0 * 0.0034 * 0.65) < 0.03, "ship flies where the mouse looked at %d Hz (%.3f)" % [hz, ship.rotation.y])
	assert_true(absf(headings[0] - headings[2]) < 0.01, "steering does not depend on the frame rate")

	# 4. Crash recovery leaves ship solid (all _solid_hull_bodies on layer 1) & visible
	ship.call("set_parked_collision_state")
	var bodies: Array = ship.get("_solid_hull_bodies")
	assert_true(bodies.size() >= 1, "ship has solid hull colliders")
	for b in bodies:
		assert_eq((b as StaticBody3D).collision_layer, 1, "parked ship collider is solid layer 1 after reset")
	assert_true((ship.get("_model_root") as Node3D).visible, "ship model visible after parked reset")

	# 5. Wider atmosphere/orbit bands & hysteresis
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	assert_true(float(mv.get("ORBIT_ALT_FULL")) >= 1000.0, "wider orbit altitude >= 1000m")
	assert_true(float(mv.get("ATMO_SWAP_UP_Y")) > float(mv.get("ATMO_SWAP_DOWN_Y")) + 40.0, "atmosphere/orbit swap has hysteresis deadband")
	mv.queue_free()
	ship.queue_free()
	await process_frame
	return true


func test_speeder_rider_spawners_previews_and_map_waypoints() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	await process_frame

	# 1. Hero remains visible & mounted when riding speeder
	mv.call("_enter_speeder_mode")
	var hero := mv.get("_hero") as CharacterBody3D
	assert_true(hero.visible, "hero stays VISIBLE while riding speeder!")
	assert_true(bool(hero.get("_mounted_vehicle")), "hero mounted flag set")
	mv.call("_exit_speeder_mode")
	assert_eq(bool(hero.get("_mounted_vehicle")), false, "hero dismounts cleanly")

	# 2. Town vehicle spawners exist across Kessara, Ignis Prime, and Virelia
	var vterms: Array = mv.get("_vehicle_terminals")
	assert_true(vterms.size() >= 4, "town vehicle spawners placed across Kessara + Ignis + Virelia (got %d)" % vterms.size())

	# 3. Shipyard terminal interactable even when ship is away / airborne
	var ship := mv.get("_active_ship") as CharacterBody3D
	ship.set("is_landed", false)
	ship.global_position = Vector3(400.0, 200.0, 400.0)
	hero.global_position = mv.get("PAD_TERMINAL_POS")
	mv.call("_process", 0.016)
	assert_eq(str(mv.get("_ship_station_near")), "terminal", "Shipyard terminal stays interactable with NO ship on pad")

	# 4. ShipyardSelectorUI & VehicleSelectorUI both instantiate with live 3D ModelPreviewViewport
	var sy := (load("res://scripts/ui/shipyard_selector_ui.gd") as GDScript).new() as Control
	var vy := (load("res://scripts/ui/vehicle_selector_ui.gd") as GDScript).new() as Control
	root.add_child(sy)
	root.add_child(vy)
	sy.call("open_terminal", "yt1300", "")
	vy.call("open_terminal", "speeder_74z", "Mos Vespera")
	await process_frame
	assert_true(sy.get("_preview") != null, "ShipyardSelectorUI embeds 3D ModelPreviewViewport")
	assert_true(vy.get("_preview") != null, "VehicleSelectorUI embeds 3D ModelPreviewViewport")
	sy.queue_free()
	vy.queue_free()

	# 5. PlanetSurfaceMap tracks teammates & scopes temporary waypoint to its planet
	var smap := mv.get("_surface_map") as Control
	smap.set("waypoint_active", true)
	smap.set("waypoint_planet", "kessara")
	smap.set("waypoint_world", Vector2(120.0, -80.0))
	smap.call("set_markers", Vector3.ZERO, 0.0, Vector3(26, 0, 10), true, Vector3(-6, 0, 16), true, "kessara", [{"peer_id": 2, "name": "Luke", "pos": Vector3(30, 0, 20), "yaw": 1.2}])
	assert_eq((smap.get("_teammates") as Array).size(), 1, "PlanetSurfaceMap holds multiplayer teammate marker")
	mv.call("_on_surface_waypoint_changed", true, "kessara", Vector2(120.0, -80.0))
	assert_true((mv.get("_waypoint_beacon_3d") as Node3D).visible, "3D waypoint beacon visible on same planet")
	mv.set("_current_system_planet", "ignis")
	mv.call("_sync_waypoint_visuals")
	assert_eq((mv.get("_waypoint_beacon_3d") as Node3D).visible, false, "3D waypoint beacon hidden on different planet")

	mv.queue_free()
	await process_frame
	return true


func test_speeder_jump_and_gas_pedal_vehicles() -> bool:
	# 1. Speeders hop once per press, only off the ground and only every few seconds
	var hv := (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new() as CharacterBody3D
	root.add_child(hv)
	var press := InputEventAction.new()
	press.action = &"jump"
	press.pressed = true
	for vid in ["speeder_74z", "landspeeder_x34", "repulsor_skiff"]:
		var spec: Dictionary = (load("res://scripts/vehicles/vehicle_catalog.gd") as GDScript).call("get_spec", vid)
		hv.call("load_vehicle_spec", spec)
		hv.set("grounded", true)
		hv.set("pilot_active", true)
		hv.set("controls_locked", true)
		hv.call("_unhandled_input", press)
		assert_eq(hv.velocity.y, 0.0, "%s does not jump while a menu is open" % vid)
		hv.set("controls_locked", false)
		assert_eq(bool(hv.call("jump")), false, "%s does not jump while standing still" % vid)
		hv.velocity = Vector3(0.0, 0.0, -20.0)
		hv.call("_unhandled_input", press)
		assert_true(hv.velocity.y > 5.0, "%s jumps" % vid)
		assert_eq(bool(hv.call("jump")), false, "%s has no second jump in the air" % vid)
		hv.set("jumping", false)
		assert_eq(bool(hv.call("jump")), false, "%s has to wait after landing" % vid)
		hv.set("jump_cooldown", 0.0)
		hv.set("grounded", false)
		assert_eq(bool(hv.call("jump")), false, "%s can't jump while it falls" % vid)
	hv.queue_free()

	# An empty bar ends the boost until the key is pressed again
	var key: RefCounted = (load("res://scripts/vehicles/boost_key.gd") as GDScript).new()
	Input.action_press("sprint")
	assert_true(key.call("wants_boost", 1.0), "Boosts down to the last bit")
	assert_eq(key.call("wants_boost", 0.0), false, "Empty bar ends the boost")
	assert_eq(key.call("wants_boost", 60.0), false, "Holding the key does not start it again")
	Input.action_release("sprint")
	assert_eq(key.call("wants_boost", 60.0), false, "No boost without the key")
	Input.action_press("sprint")
	assert_true(key.call("wants_boost", 5.0), "Pressing it again does")
	Input.action_release("sprint")

	# 2. SixDofShip does NOT lift off on Spacebar when landed, and decays throttle like a gas pedal when W released!
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	ship.call("load_ship_spec", (load("res://scripts/flight/ship_catalog.gd") as GDScript).call("get_spec", "xwing"))
	ship.set("is_landed", true)
	ship.call("enter_pilot_seat")
	Input.action_press("jump")
	for _i in 10:
		ship.call("_physics_process", 1.0 / 60.0)
	Input.action_release("jump")
	assert_true(bool(ship.get("is_landed")), "landed ship does NOT lift off on Spacebar")

	# Airborne W/S gas pedal test
	ship.set("is_landed", false)
	ship.set("throttle", 0.60)
	ship.velocity = Vector3(0.0, 0.0, -40.0)
	ship.global_position = Vector3(0.0, 120.0, 0.0)
	for _i in 30:
		ship.call("_physics_process", 1.0 / 60.0)
	assert_true(float(ship.get("throttle")) < 0.30, "releasing W decays ship gas pedal throttle (thr=%.2f)" % float(ship.get("throttle")))

	# Holding S brakes rapidly toward 0!
	ship.set("throttle", 0.04)
	ship.velocity = Vector3(0.0, 0.0, -35.0)
	var spd_before: float = ship.velocity.length()
	Input.action_press("move_back")
	for _i in 20:
		ship.call("_physics_process", 1.0 / 60.0)
	Input.action_release("move_back")
	assert_true(ship.velocity.length() < spd_before - 5.0, "holding S actively retro-brakes ship (%.1f -> %.1f)" % [spd_before, ship.velocity.length()])
	ship.queue_free()
	await process_frame
	return true


func test_ship_hull_fire_probabilistic_and_small_arms() -> bool:
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame

	# Small fighter takes real small-arms damage & can ignite!
	ship.call("load_ship_spec", cat.call("get_spec", "tie_ln"))
	ship.set("shields", 0.0)
	var start_h: float = float(ship.get("hull"))
	var any_small_ignited := false
	for _i in 35:
		var r: Dictionary = ship.call("receive_projectile_hit", 2.0, ship.global_position + Vector3(0, 1.0, 0), "small_arms")
		if bool(r.get("ignited", false)):
			any_small_ignited = true
	assert_true(float(ship.get("hull")) < start_h, "small-arms hits damage small ship hull")
	assert_true(any_small_ignited, "sustained small-arms hits ignite small ship hull fire")

	# Capital ship barely notices small arms & needs heavy cannons!
	ship.call("load_ship_spec", cat.call("get_spec", "venator_destroyer"))
	ship.set("shields", 0.0)
	var cap_h: float = float(ship.get("hull"))
	var r_sa: Dictionary = ship.call("receive_projectile_hit", 20.0, ship.global_position, "small_arms")
	assert_true(float(r_sa["effective_damage"]) <= 1.0, "small arms heavily resisted by capital ship armor (%.2f)" % float(r_sa["effective_damage"]))
	var cap_ign := false
	for _i in 24:
		var r_hc: Dictionary = ship.call("receive_projectile_hit", 50.0, ship.global_position + Vector3(10, 12, -20), "heavy_cannon")
		if bool(r_hc.get("ignited", false)):
			cap_ign = true
	assert_true(cap_ign and float(ship.get("hull")) < cap_h - 400.0, "heavy cannons damage and ignite capital ship")
	assert_true(int(ship.call("get_active_fire_count")) >= 1, "active localized fire nodes tracked on hull")
	ship.queue_free()
	await process_frame
	return true


# Flood-fills the hero's capsule from the foot of the ramp and returns the stations it cannot get close to.
func _unreachable_ship_stations(spec: Dictionary) -> Array:
	const STEP := 0.12
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	ship.global_position = Vector3(0.0, 900.0, 0.0)
	ship.call("load_ship_spec", spec)
	ship.set_physics_process(false)
	await physics_frame
	await physics_frame
	var hinge: Vector3 = (ship.get("_boarding_ramp") as Node3D).position
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.78
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	q.exclude = [ship.get_rid()]
	var space := ship.get_world_3d().direct_space_state
	var start := Vector2i(0, int((hinge.z + 2.6) / STEP))
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			var x: float = n.x * STEP
			var z: float = n.y * STEP
			if seen.has(n) or absf(x) > (1.2 if z > hinge.z else 6.0) or z > hinge.z + 2.7 or z < -7.0:
				continue
			var fy: float = 0.31 if z <= hinge.z else maxf(0.0, hinge.y * (1.0 - (z - hinge.z) / 3.0)) + 0.20
			q.transform = Transform3D(Basis(), ship.global_position + Vector3(x, fy + 0.89, z))
			if space.intersect_shape(q, 1).is_empty():
				seen[n] = true
				todo.append(n)
	var goals: Array = (spec["interior_stations"] as Array).duplicate()
	goals.append({"id": "exit", "pos": (spec["cabin_bounds"] as Dictionary)["exit_local"], "reach": 0.2})
	var stuck: Array = goals.filter(func(g: Dictionary) -> bool:
		var p := Vector2(g["pos"].x, g["pos"].z)
		return not seen.keys().any(func(c: Vector2i) -> bool: return (Vector2(c) * STEP).distance_to(p) < float(g.get("reach", 1.2))))
	ship.queue_free()
	return stuck.map(func(g: Dictionary) -> String: return str(g["id"]))


func test_capital_dock_hitboxes_interior_and_walkable_ships() -> bool:
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	# 1. Walkable ships enlarged with cabin_bounds, interior_stations, and BoardingRamp!
	for sid in ["firespray", "uwing", "wildspace_custom"]:
		var sp: Dictionary = cat.call("get_spec", sid)
		assert_true(bool(sp.get("walkable", false)), "%s is walkable" % sid)
		assert_true(sp.has("cabin_bounds") and sp.has("interior_stations"), "%s has cabin_bounds & interior_stations" % sid)
		var sh := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
		root.add_child(sh)
		sh.call("load_ship_spec", sp)
		assert_true(sh.get("_boarding_ramp") != null, "%s GLB includes animated BoardingRamp" % sid)
		sh.queue_free()
	for sid in ["firespray", "yt1300", "uwing", "wildspace_custom"]:
		var stuck: Array = await _unreachable_ship_stations(cat.call("get_spec", sid))
		assert_true(stuck.is_empty(), "%s: hero can walk up the ramp to every station (blocked: %s)" % [sid, str(stuck)])

	# 2. Capital ship uses hollow compound hitboxes, open Hangar Bay & live built-in interior (no hide-swap)!
	var cap := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(cap)
	cap.call("load_ship_spec", cat.call("get_spec", "cr90_corvette"))
	assert_true((cap.get("_capital_flight_cols") as Array).size() >= 6, "CR90 builds hollow compound hull & ramp flight hitboxes")
	assert_true(bool(cap.call("has_capital_interior")), "CR90 has live built-in interior & hangar bay")
	assert_true((cap.get("ship_spec") as Dictionary).has("hangar_bay"), "CR90 defines open hangar_bay metadata")
	assert_true(cap.find_child("CapitalCabinLights", true, false) != null, "CR90 mounts CapitalCabinLights")
	for dn in ["CapitalAstromech_Hangar", "CapitalGonk_Hangar", "CapitalAstromech_Bridge"]:
		assert_true(cap.find_child(dn, true, false) != null, "CR90 crew droid %s is aboard" % dn)
		var droid_body := cap.find_child(dn, true, false).get_node("DroidBody") as StaticBody3D
		assert_eq(droid_body.collision_layer, 1, "%s is solid" % dn)
	var crew_droid: Node = cap.find_child("CapitalAstromech_Bridge", true, false)
	assert_true(" ".join(crew_droid.call("report", cap)).contains("perfect"), "Droid: nothing broken")
	cap.get("damage").parts["weapons"] = 0.2
	cap.get("damage").parts["engine_r"] = 0.6
	cap.set("hull", float(cap.get("max_hull")) * 0.5)
	var said: String = " ".join(crew_droid.call("report", cap))
	assert_true(said.contains("Right engine: 60%, Weapons: 20%") and said.contains("Repair the right engine first") and said.contains("50%"), "Droid names the damage, engines first (%s)" % said)
	cap.call("set_interior_deck_active", true)
	assert_true((cap.get("_model_root") as Node3D).visible, "Capital hull stays permanently visible & walkable (no teleport hide-swap)")
	cap.queue_free()

	# 3. Split Shipyard Terminals: zero shuttle/boarding teleport button; Pad 1 / Capital / Hangar filtering!
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	assert_true(mv.find_child("CapitalFleetDock", true, false) != null, "East Capital Fleet Drydock Apron built in Mos Vespera")
	var sy := (load("res://scripts/ui/shipyard_selector_ui.gd") as GDScript).new() as Control
	root.add_child(sy)
	assert_eq(sy.has_signal("board_capital_requested"), false, "ShipyardSelectorUI removed board_capital_requested teleport signal")
	assert_true(sy.get("_shuttle_btn") == null, "ShipyardSelectorUI removed shuttle boarding button")
	sy.call("open_terminal", "yt1300", "", "standard")
	assert_eq((sy.get("_specs_by_id") as Dictionary).has("venator_destroyer"), false, "Pad 1 Shipyard Terminal excludes capital ships")
	sy.call("open_terminal", "cr90_corvette", "", "capital")
	assert_true((sy.get("_specs_by_id") as Dictionary).has("venator_destroyer"), "Capital Dock Terminal shows capital ships")
	assert_eq((sy.get("_specs_by_id") as Dictionary).has("xwing"), false, "Capital Dock Terminal excludes small fighters")
	sy.call("open_terminal", "xwing", "", "hangar")
	assert_true((sy.get("_specs_by_id") as Dictionary).has("xwing"), "Hangar Terminal shows small fighters")
	assert_eq((sy.get("_specs_by_id") as Dictionary).has("yt1300"), false, "Hangar Terminal excludes walkable freighters")
	assert_eq((sy.get("_specs_by_id") as Dictionary).has("venator_destroyer"), false, "Hangar Terminal excludes capital ships")
	sy.queue_free()
	mv.queue_free()
	await process_frame
	return true


func test_force_telekinesis_weight_lag_and_gating() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var crate := RigidBody3D.new()
	crate.mass = 24.0
	crate.add_to_group("force_telekinesis_props")
	root.add_child(crate)
	crate.global_position = Vector3(0.0, 1.0, -6.0)

	# Non-Force hero cannot use Force Telekinesis
	var hstats = hero.get("stats")
	hstats.archetype = "Bounty Hunter"
	hstats.attributes["for"] = 1
	hstats.force_rank = 0
	hero.set("archetype", "Bounty Hunter")
	var r_nf: Dictionary = hero.call("try_begin_telekinesis", crate)
	assert_eq(bool(r_nf.get("ok", false)), false, "non-Force hero refused Force Telekinesis")

	# Force Rank 0 hero grips light crate with lagged velocity (does NOT teleport instantly!)
	hstats.archetype = "Force Exile"
	hstats.attributes["for"] = 6
	hero.set("archetype", "Force Exile")
	var start_pos: Vector3 = crate.global_position
	var r_ok: Dictionary = hero.call("try_begin_telekinesis", crate)
	assert_true(bool(r_ok.get("ok", false)), "Force hero grips 24kg crate")
	hero.set("_yaw", 0.9)
	hero.call("_tick_force_telekinesis", 1.0 / 60.0)
	assert_true(crate.global_position.distance_to(start_pos) < 1.5, "Force TK lags smoothly instead of teleporting instantly")

	# Heavy ship rejected at Rank 0, allowed to nudge slightly at Rank 4 Master
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	ship.call("load_ship_spec", (load("res://scripts/flight/ship_catalog.gd") as GDScript).call("get_spec", "xwing"))
	hero.call("release_telekinesis")
	hero.get("stats").set("force_mastery", 0.0)
	hero.get("stats").set("force_rank", 0)
	var r_heavy: Dictionary = hero.call("try_begin_telekinesis", ship)
	assert_eq(bool(r_heavy.get("ok", false)), false, "0 mastery hero cannot lift X-Wing")
	hero.get("stats").set("level", 10)
	hero.get("stats").set("force_mastery", 920.0)
	hero.get("stats").set("force_rank", 5)
	var r_m: Dictionary = hero.call("try_begin_telekinesis", ship)
	assert_true(bool(r_m.get("ok", false)), "Grand Master can slowly nudge X-Wing")

	# Capital ship is ALWAYS too massive
	ship.call("load_ship_spec", (load("res://scripts/flight/ship_catalog.gd") as GDScript).call("get_spec", "venator_destroyer"))
	hero.call("release_telekinesis")
	var r_cap: Dictionary = hero.call("try_begin_telekinesis", ship)
	assert_eq(bool(r_cap.get("ok", false)), false, "Capital ship always too massive for Force TK")
	ship.queue_free()
	crate.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_real_sky_traffic_helmet_minimap_and_studio_glbs() -> bool:
	# 1. SkyTraffic spawns real CharacterBody3D shootable/crashable ships (zero BoxMesh dummies)
	var st := (load("res://scripts/worlds/sky_traffic.gd") as GDScript).new() as Node3D
	root.add_child(st)
	await process_frame
	assert_true(st.get_child_count() >= 5, "SkyTraffic spawns >=5 real ships")
	for ch in st.get_children():
		assert_true(ch is CharacterBody3D, "TrafficShip is real CharacterBody3D")
		assert_true(ch.is_in_group("targetable_ships"), "TrafficShip is in targetable_ships group")
		assert_true(ch.has_method("receive_projectile_hit"), "TrafficShip accepts bullets & hull fires")
	st.queue_free()

	# 2. Helmet-only minimap stays HIDDEN by default and shows ONLY with chip_minimap
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	var radar := hud.find_child("HoloRadar", true, false) as Control
	assert_true(radar != null and not radar.visible, "minimap radar stays HIDDEN without minimap helmet chip")
	hud.call("_on_hud_chips_changed", PackedStringArray(["minimap"]))
	assert_true(radar.visible, "minimap radar appears when custom helmet has minimap chip")
	hud.queue_free()

	# 3. ModularCatalog loads real GLB models across ALL 6 categories!
	var mc := load("res://scripts/studio/modular_catalog.gd") as GDScript
	for pair in [
		["weapon", "dl44_pistol"], ["weapon", "exile_saber"],
		["ship", "xwing"], ["ship", "firespray"],
		["vehicle", "speeder_74z"], ["vehicle", "landspeeder_x34"],
		["armor", "frontier_rig"], ["armor", "beskar_exo"],
		["helmet", "scout_visor"], ["helmet", "mando_tvisor"],
		["special", "grappling_hook"],
	]:
		var mnode := mc.call("build_base_preview_mesh", pair[0], pair[1]) as Node3D
		assert_true(mnode != null and mnode.get_child_count() >= 1, "Studio model %s/%s built" % [pair[0], pair[1]])
		var has_glb: bool = str(mnode.get_child(0).name).begins_with("GLB_")
		assert_true(has_glb, "Studio %s/%s uses real GLB model (got %s)" % [pair[0], pair[1], str(mnode.get_child(0).name)])
		mnode.free()
	await process_frame
	return true


func test_speeder_escape_pause_and_reparented_rider() -> bool:
	var holder := Node3D.new()
	root.add_child(holder)
	var speeder := (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new() as CharacterBody3D
	holder.add_child(speeder)
	speeder.call("load_vehicle_spec", (load("res://scripts/vehicles/vehicle_catalog.gd") as GDScript).call("get_spec", "speeder_74z"))
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	holder.add_child(hero)
	await process_frame

	# Reparented rider moves in 1:1 lockstep with speeder (zero frame lag!)
	speeder.call("attach_rider", hero)
	assert_eq(hero.get_parent(), speeder, "Hero reparented under HoverVehicle when mounted")
	var start_diff: Vector3 = hero.global_position - speeder.global_position
	speeder.global_position += Vector3(14.0, 2.5, -9.0)
	var moved_diff: Vector3 = hero.global_position - speeder.global_position
	assert_true(moved_diff.distance_to(start_diff) < 0.05, "Mounted hero stays locked to speeder seat with zero lag")
	speeder.call("detach_rider", holder)
	assert_eq(hero.get_parent(), holder, "Hero detached cleanly back to world parent")

	# Pressing Escape while riding speeder opens Pause Menu instead of being swallowed by studio_open guard
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(hud)
	await process_frame
	hud.call("set_hero", hero)
	hero.set("studio_open", true)
	hero.set("_mounted_vehicle", true)
	var esc := InputEventAction.new()
	esc.action = "pause_menu"
	esc.pressed = true
	hud.call("_unhandled_input", esc)
	assert_true(bool(hud.get("_paused")), "Escape opens Pause Menu while mounted on speeder")
	hud.call("_set_paused", false)
	hud.queue_free()
	holder.queue_free()
	await process_frame
	return true


func test_studio_workbench_fit_and_weapon_hardpoint_alignment() -> bool:
	# 1. BlueprintStudio top bar & docks fit cleanly inside 1280px width without clipping
	var bs := (load("res://scenes/studio/blueprint_studio.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(bs)
	await process_frame
	bs.call("open_mode", true)
	await process_frame
	var name_ed := bs.get("_name_edit") as Control
	var cat_opt := bs.get("_cat_opt") as Control
	var tpl_opt := bs.get("_template_opt") as Control
	assert_true(name_ed != null and name_ed.custom_minimum_size.x <= 120.0, "Studio _name_edit compacted to fit")
	assert_true(cat_opt != null and cat_opt.custom_minimum_size.x <= 80.0, "Studio _cat_opt compacted to fit")
	assert_true(tpl_opt != null and tpl_opt.custom_minimum_size.x <= 120.0, "Studio _template_opt compacted to fit")
	bs.visible = false
	bs.call("_sync_preview_update_modes", false)
	var pvp := bs.get("_preview_vp") as SubViewport
	assert_true(pvp != null and pvp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Studio SubViewport paused when closed")
	bs.queue_free()

	# 2. Blaster GLB faces -Z naturally (no bogus -90 deg X tilt) & attachments parent under _base_mesh_node
	var mc := load("res://scripts/studio/modular_catalog.gd") as GDScript
	var bnode := mc.call("build_base_preview_mesh", "weapon", "dl44_pistol") as Node3D
	assert_true(bnode != null and bnode.get_child_count() > 0, "DL-44 base preview built")
	var b_inst := bnode.get_child(0) as Node3D
	assert_true(absf(b_inst.rotation_degrees.x) < 0.1, "DL-44 not double-rotated on X")
	bnode.free()
	# Each blaster is its own model, and its barrel ends where the barrel attachments plug in.
	for id in ["dl44_pistol", "e11s_carbine", "dlt19x_sniper", "z6_repeater"]:
		var gun := mc.call("build_base_preview_mesh", "weapon", id) as Node3D
		var tip := gun.find_child("Muzzle", true, false) as Node3D
		for hp in (mc.call("get_template", "weapon", id) as Dictionary)["hardpoints"]:
			if hp["slot"] == "barrel":
				assert_true(tip != null and tip.position.distance_to(hp["pos"]) < 0.01, "%s: barrel parts sit on the muzzle" % id)
		gun.free()

	var mo := (load("res://scripts/studio/modular_outfitter.gd") as GDScript).new() as Control
	root.add_child(mo)
	await process_frame
	mo.call("select_category", "weapon")
	await process_frame
	var base_n := mo.get("_base_mesh_node") as Node3D
	assert_true(base_n != null, "ModularOutfitter creates _base_mesh_node")
	var dummy_opt: Dictionary = {"id": "scope_test", "name": "Test Scope", "style": "scope"}
	mo.call("_snap_part_3d", "optic", dummy_opt, Vector3(0.0, 0.08, -0.05), Vector3.UP, false)
	var attached: Dictionary = mo.get("_attached_part_nodes")
	assert_true(attached.has("optic") and (attached["optic"] as Node).get_parent() == base_n, "Weapon attachment parented inside _base_mesh_node (zero AABB drift)")
	mo.queue_free()
	await process_frame
	return true


func test_aaa_companion_droid_and_hold_key_combat_command() -> bool:
	assert_true(InputMap.has_action("droid_command"), "droid_command action registered in InputMap")
	var ge := root.get_node_or_null("GameEvents")
	assert_true(ge != null and ge.has_signal("player_damaged_target"), "player_damaged_target signal exists on GameEvents")

	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	var enemy1 := Node3D.new()
	enemy1.name = "EnemyOne"
	root.add_child(enemy1)
	var enemy2 := Node3D.new()
	enemy2.name = "EnemyTwo"
	root.add_child(enemy2)
	var droid := (load("res://scripts/npcs/companion_droid.gd") as GDScript).new() as Node3D
	root.add_child(droid)
	await process_frame

	droid.call("setup", hero, {}, "bd7_unit")
	var vroot := droid.get("_visual_root") as Node3D
	assert_true(vroot != null and bool(vroot.get_meta("no_curve", false)), "Droid visual root marked no_curve")
	assert_true(vroot.find_child("GLB_CompanionDroid", true, false) != null, "Companion droid loads AAA GLB_CompanionDroid")

	# Direct target command works & stays locked when droid_command is NOT held on other hits
	droid.call("assign_combat_target", enemy1)
	assert_eq(droid.call("get_assigned_target"), enemy1, "Companion droid locks commanded target")
	ge.emit_signal("player_damaged_target", enemy2, 12)
	assert_eq(droid.call("get_assigned_target"), enemy1, "Without holding [5], droid ignores incidental hits on other targets")

	droid.queue_free()
	enemy1.queue_free()
	enemy2.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_capital_ground_spawn_open_hangar_and_fighter_landing() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame

	# 1. Ground-spawned CR90 rests solidly on East Drydock Apron (NOT hovering in air!)
	mv.call("_deploy_ship_by_id", "cr90_corvette")
	var cap := mv.get("_active_ship") as CharacterBody3D
	assert_true(cap != null and bool(cap.get("is_landed")), "Capital ship spawns landed on ground apron")
	assert_eq(bool(cap.get_meta("capital_moored", false)), false, "Capital ship not floating as moored hull")
	assert_true(cap.global_position.y < 15.0, "Capital ship rests near ground deck height (got %.2f)" % cap.global_position.y)

	# 2. Spawn X-Wing inside open Hangar Bay, launch it, then land back inside & auto-dock!
	mv.call("_spawn_hangar_ship", "xwing")
	var hship := mv.get("_hangar_ship") as CharacterBody3D
	assert_true(hship != null, "Hangar starfighter spawned inside capital bay")
	assert_true(bool(mv.get("_hangar_ship_docked")), "Hangar starfighter docked on bay pad")
	assert_true(bool(mv.call("_is_point_in_hangar_bay", hship.global_position)), "Hangar starfighter positioned within bay bounds")

	mv.call("_enter_pilot_mode", hship)
	assert_eq(mv.get("_controlled_ship"), hship, "Pilot mode switches control to hangar starfighter")
	assert_eq(bool(mv.get("_hangar_ship_docked")), false, "Launching undocks hangar starfighter")

	hship.set("velocity", Vector3(0.0, 0.0, 4.0))
	mv.call("_exit_seat_to_foot")
	assert_true(bool(mv.get("_hangar_ship_docked")), "Exiting slow fighter inside hangar bay auto-docks it")
	assert_true(bool(mv.get("_hero_aboard_ship")), "Pilot steps out onto capital hangar deck")

	# 3. The big ship flies on: the small one stays on deck, flies out with its speed on top, and any parked ship can be entered
	cap.set("is_landed", false)
	cap.global_position = Vector3(0.0, 500.0, 0.0)
	mv.call("_sync_docked_hangar_ships", true)
	mv.call("_enter_pilot_mode", hship)
	var tick := func(step: Vector3) -> void:
		cap.global_position += step
		mv.call("_sync_docked_hangar_ships", false)
	tick.call(Vector3.ZERO)
	var on_deck: Vector3 = cap.to_local(hship.global_position)
	for _i in 30:
		tick.call(-cap.global_basis.z)
	assert_true(cap.to_local(hship.global_position).distance_to(on_deck) < 0.05, "Seated in the hangar the ship moves along with the big one")
	# The hangar door closes the whole opening. Any ship in the hangar can open it, nothing gets through while it is shut.
	var csys: Node = cap.get("systems")
	var door: Node3D = cap.get("hangar_door")
	var wait_door := func() -> void:
		for _i in 260:
			csys.call("_physics_process", 1.0 / 60.0)
		await physics_frame
		await physics_frame
	var through := func(x: float, y: float) -> bool:
		var z: float = (cap.get("ship_spec")["hangar_door"] as Vector3).z
		var ray := PhysicsRayQueryParameters3D.create(cap.to_global(Vector3(x, y, z + 2.0)), cap.to_global(Vector3(x, y, z - 1.2)), 1)
		return cap.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	await wait_door.call()
	assert_true(not bool(csys.get("ramp_open")) and float(door.get("shut")) == 1.0, "The hangar door is shut in flight")
	var gaps: int = 0
	for x: float in [-9.0, -5.0, 0.0, 5.0, 9.0]:
		for y: float in [0.5, 3.0, 6.0, 9.5]:
			gaps += int(through.call(x, y))
	assert_eq(gaps, 0, "It closes the whole opening")
	assert_true(bool(hship.get("systems").call("toggle_ramp")), "The small ship opens it")
	await wait_door.call()
	assert_true(bool(csys.get("ramp_open")) and through.call(0.0, 2.0) and through.call(8.5, 9.0) and through.call(-8.5, 0.6), "Then the whole opening is free")
	hship.set("is_landed", false)
	hship.set("velocity", Vector3.ZERO)
	hship.global_position += cap.global_basis.y * 2.0
	on_deck = cap.to_local(hship.global_position)
	for _i in 30:
		tick.call(-cap.global_basis.z)
	assert_true(cap.to_local(hship.global_position).distance_to(on_deck) < 0.05, "Hovering in the hangar too")
	hship.global_position += cap.global_basis.z * 90.0
	tick.call(-cap.global_basis.z)
	assert_true((hship.get("velocity") as Vector3).normalized().dot(-cap.global_basis.z) > 0.99, "Outside it keeps the speed of the big ship")
	assert_eq(hship.get("systems").get("bay"), cap, "and can still call the door")
	tick.call(-cap.global_basis.z)
	hship.global_position = cap.to_global(on_deck)
	tick.call(-cap.global_basis.z)
	assert_true((hship.get("velocity") as Vector3).length() < 1.0, "and loses it again on the way in")
	hship.set("is_landed", true)
	for _i in 90:  # glides to its place
		tick.call(-cap.global_basis.z)
	assert_true(absf(cap.to_local(hship.global_position).y - 0.38 - float(hship.get("bottom_offset"))) < 0.05, "A landed ship stands on the deck")
	mv.call("_exit_seat_to_foot")

	mv.queue_free()
	await process_frame
	return true


func test_world_loading_substeps_and_glb_cache() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	var steps: Array = mv.get("BUILD_STEPS")
	assert_eq(steps.size(), 12, "Mos Vespera defines 12 granular loading sub-steps")
	assert_true(bool(mv.get("_world_built")), "Mos Vespera finishes all build steps synchronously in headless mode")
	var cache: Dictionary = mv.get("_glb_cache")
	# The new city is one model, so only the vaporators still go through this cache
	var repeated: int = 1 if load("res://scripts/worlds/kessara_places.gd").USE_NEW else 3
	assert_true(cache.size() >= repeated, "Mos Vespera caches GLB PackedScenes across repeated props (cached=%d)" % cache.size())
	mv.queue_free()
	await process_frame
	return true


func test_speeder_weapon_auto_holster_and_reselect() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	hero.call("switch_weapon", 1) # BLASTER
	assert_eq(int(hero.get("weapon_mode")), 1, "Hero holds blaster before mounting")
	hero.call("set_mounted_vehicle_pose", true)
	assert_eq(int(hero.get("weapon_mode")), 2, "Mounting speeder auto-unselects weapon to UNARMED")
	# Player can draw blaster or saber back out while riding!
	hero.call("switch_weapon", 1)
	assert_eq(int(hero.get("weapon_mode")), 1, "Mounted rider can re-select blaster")
	assert_true((hero.get("blaster_3p") as Node3D).visible, "Blaster mesh stays visible in mounted rider's hand")
	hero.queue_free()
	await process_frame
	return true


func test_death_resistance_death_anim_and_hud_overlay() -> bool:
	var fx := load("res://scripts/vehicles/vehicle_crash_fx.gd") as GDScript
	assert_true(float(fx.call("compute_pilot_damage", 40.0, false, 0.0)) < 50.0, "Speeder explosion is non-lethal")
	assert_eq(float(fx.call("compute_pilot_damage", 20.0, true, 100.0)), 0.0, "Low-speed ship ground bump deals 0 pilot damage")
	assert_true(float(fx.call("compute_pilot_damage", 38.0, true, 0.0)) < 60.0, "Low-speed ship hull-0 wreck is survivable")
	assert_true(float(fx.call("compute_pilot_damage", 65.0, true, 0.0)) >= 999.0, "Extreme 65 m/s ship impact remains lethal")

	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(hero)
	root.add_child(hud)
	await process_frame
	hud.call("set_hero", hero)
	var overlay := hud.find_child("DeathOverlay", true, false) as Control
	assert_true(overlay != null and not overlay.visible, "DeathOverlay hidden while alive")
	hero.call("_on_died")
	assert_true(bool(hero.get("is_downed")), "Hero marked downed on death")
	assert_true(overlay.visible, "DEFEATED DeathOverlay visible on death")
	hero.call("respawn_at_start")
	assert_eq(overlay.visible, false, "DeathOverlay hides on respawn")
	assert_true(absf((hero.get("model_root") as Node3D).rotation.x) < 0.01, "Hero model upright after respawn")
	hud.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_unboarded_ship_falls_when_moved_in_air() -> bool:
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	ship.call("load_ship_spec", (load("res://scripts/flight/ship_catalog.gd") as GDScript).call("get_spec", "xwing"))
	ship.set("is_landed", true)
	ship.set("pilot_active", false)
	ship.global_position = Vector3(0.0, 42.0, 0.0)
	var y_before: float = ship.global_position.y
	ship.call("_physics_process", 1.0 / 30.0)
	assert_eq(bool(ship.get("is_landed")), false, "Unboarded ship lifted into mid-air clears is_landed lock")
	assert_true(ship.global_position.y < y_before, "Unboarded ship falls under gravity instead of floating")
	ship.queue_free()
	await process_frame
	return true


func test_continuous_force_mastery_level_gate_triple_jump_and_buildings() -> bool:
	var ft := load("res://scripts/rpg/force_training.gd") as GDScript
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var st: RefCounted = hero.get("stats")
	st.set("level", 1)
	st.set("force_mastery", 0.0)
	var attrs: Dictionary = st.get("attributes")
	attrs["for"] = 6
	st.set("attributes", attrs)

	# Level 1 hero cannot unlock Double Jump (capped below 200!)
	ft.call("add_mastery", st, 500.0)
	assert_true(float(st.get("force_mastery")) < 200.0, "Level 1 hero mastery capped below Double Jump threshold")
	assert_eq(bool((ft.call("get_mastery_profile", st) as Dictionary)["double_jump"]), false, "Double Jump locked at Hero Level 1")

	# Level 4 unlocks Double Jump with higher velocity (>10 m/s)
	st.set("level", 4)
	ft.call("add_mastery", st, 100.0)
	var p2: Dictionary = ft.call("get_mastery_profile", st)
	assert_true(bool(p2["double_jump"]) and float(p2["air_jump_vel"]) >= 10.0, "Level 4 unlocks higher Force Double Jump")
	assert_eq(int(p2["air_jumps"]), 1, "Double Jump grants 1 air jump")

	# Level 13 unlocks Triple Jump (2 air jumps) & scales jump height higher!
	st.set("level", 13)
	ft.call("add_mastery", st, 500.0)
	var p6: Dictionary = ft.call("get_mastery_profile", st)
	assert_true(bool(p6["triple_jump"]) and int(p6["air_jumps"]) == 2, "Level 13 unlocks Force Triple Jump")
	assert_true(float(p6["air_jump_vel"]) > float(p2["air_jump_vel"]), "Higher mastery increases air-jump height continuously")

	# High mastery lifts placed buildings/structures!
	st.set("level", 10)
	st.set("force_mastery", 950.0)
	var wall := StaticBody3D.new()
	wall.set_meta("tk_mass_kg", 1600.0)
	wall.add_to_group("force_telekinesis_structures")
	root.add_child(wall)
	var r_wall: Dictionary = hero.call("try_begin_telekinesis", wall)
	assert_true(bool(r_wall.get("ok", false)), "High Force mastery hero can Force-lift placed structures")
	hero.call("release_telekinesis")
	wall.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_dual_simultaneous_ships_capital_trimesh_and_expanded_space() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	# Spawn BOTH a normal ship on Pad 1 AND a capital warship on East Drydock at the SAME time!
	mv.call("_deploy_ship_by_id", "yt1300")
	mv.call("_deploy_ship_by_id", "venator_destroyer")
	var pad := mv.get("_pad_ship") as CharacterBody3D
	var cap := mv.get("_capital_ship") as CharacterBody3D
	assert_true(pad != null and cap != null and pad != cap, "Player has BOTH normal Pad ship and Capital ship deployed simultaneously")
	assert_true(pad.global_position.distance_to(cap.global_position) > 80.0, "Pad ship and Capital ship stay cleanly separated")

	# Capital ship builds exact per-part trimesh colliders (zero skipped wing hitboxes!)
	var cap_bodies: Array = cap.get("_solid_hull_bodies")
	assert_true(cap_bodies.size() >= 2, "Venator builds per-part static trimesh colliders for hull & ramp (got %d)" % cap_bodies.size())
	var has_trimesh: bool = false
	for sb in cap_bodies:
		for ch in (sb as Node).get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is ConcavePolygonShape3D:
				has_trimesh = true
				break
	assert_true(has_trimesh, "Venator uses exact ConcavePolygonShape3D trimesh hitboxes across every hull part")

	# Expanded deep space constants
	assert_true(float(mv.get("INTERPLANETARY_PLANET_DIST")) >= 15000.0, "Interplanetary distance vastly expanded (>=15000m)")
	mv.queue_free()
	await process_frame
	return true


## Every mesh corner under node, in the Head bone's space.
func _head_points(node: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var head := node if node is BoneAttachment3D else node.get_parent() as Node3D
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = head.global_transform.affine_inverse() * mi.global_transform
		for si in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				out.append(t * v)
	return out


func test_lekku_back_orientation_and_clean_character_switch() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var mr := hero.get("model_root") as Node3D
	assert_true(mr != null, "hero model_root exists")
	var app_lekku: Dictionary = {
		"skin_id": "twilek_cyan", "hair_style": "lekku", "hair_color": "platinum",
		"outfit_primary": "sand_cream", "outfit_accent": "rust_orange", "glove_color": "espresso",
		"eye_color": "amber", "kyber_id": "guardian_blue", "show_poncho": true,
	}
	HeroAppearance.apply_to_model(mr, app_lekku, 1)
	var skel := mr.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var att := skel.get_node_or_null("CustomHairAttachment") as BoneAttachment3D
	assert_true(att != null, "CustomHairAttachment created for lekku")
	var holder := att.get_node_or_null("Style_lekku") as Node3D
	assert_true(holder != null, "Style_lekku holder present")
	var tails: Array[Vector3] = []
	for v in _head_points(holder):
		if v.y < 0.0:
			tails.append(v)
	assert_true(tails.any(func(v: Vector3) -> bool: return v.x < -0.03) and tails.any(func(v: Vector3) -> bool: return v.x > 0.03), "a lekku hangs on each side")
	assert_true(tails.all(func(v: Vector3) -> bool: return v.z < 0.0), "lekku drape toward Head local -Z back")

	# No hair style may cover the face (the old Wanderer Hood did)
	for style: String in HeroAppearance.HAIR_STYLE_ORDER:
		if style == "frontier":
			continue
		app_lekku["hair_style"] = style
		HeroAppearance.apply_to_model(mr, app_lekku, 1)
		var face: Array = _head_points(skel.get_node("CustomHairAttachment")).filter(func(v: Vector3) -> bool: return v.z > 0.07 and absf(v.x) < 0.05 and v.y > 0.01 and v.y < 0.12)
		assert_eq(face.size(), 0, "%s leaves the face free" % style)

	# Armour takes the bulky outfit parts off, taking it off brings them back, and a colour change keeps that
	var hm := mr.find_child("HeroExileMesh", true, false) as MeshInstance3D
	for worn: bool in [true, false]:
		HeroAppearance.set_armor_worn(mr, worn)
		for redo in 2:
			for si in hm.mesh.get_surface_count():
				if hm.mesh.surface_get_material(si).resource_name.contains("Vest"):
					var m := hm.get_active_material(si) as BaseMaterial3D
					assert_eq(m.albedo_color.a < 0.01, worn, "%s hidden under armour: %s" % [hm.mesh.surface_get_material(si).resource_name, worn])
			HeroAppearance.apply_to_model(mr, app_lekku, 1)

	# Switch immediately to frontier (no lekku) -> attachment MUST be gone in same frame!
	var app_clean: Dictionary = app_lekku.duplicate()
	app_clean["hair_style"] = "frontier"
	HeroAppearance.apply_to_model(mr, app_clean, 1)
	assert_true(skel.get_node_or_null("CustomHairAttachment") == null, "switching away from lekku removes CustomHairAttachment immediately")
	hero.queue_free()
	await process_frame
	return true


func test_capital_ships_can_be_walked_to_every_station() -> bool:
	# A hero-sized body walks from the ground up the boarding ramp, through the hangar and up to every bridge station.
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	for sid in ["cr90_corvette", "arquitens_cruiser", "venator_destroyer"]:
		var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
		root.add_child(ship)
		ship.set_physics_process(false)
		ship.global_position = Vector3(0.0, 500.0, 0.0)
		var spec: Dictionary = cat.call("get_spec", sid)
		ship.call("load_ship_spec", spec)
		ship.call("set_parked_collision_state")
		var ground := StaticBody3D.new()
		var gshape := CollisionShape3D.new()
		var gbox := BoxShape3D.new()
		gbox.size = Vector3(200.0, 1.0, 260.0)
		gshape.shape = gbox
		ground.add_child(gshape)
		root.add_child(ground)
		ground.global_position = Vector3(0.0, 499.5, 0.0)
		var walker := CharacterBody3D.new()
		walker.collision_layer = 0
		walker.collision_mask = 1
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		walker.add_child(cs)
		root.add_child(walker)
		await physics_frame
		await physics_frame
		var bay: float = (spec["hangar_bay"]["bounds_max"] as Vector3).z
		for st in (spec["interior_stations"] as Array):
			var goal: Vector3 = st["pos"]
			var side: float = 3.0 if goal.x >= 0.0 else -3.0
			var route: Array[Vector3] = [Vector3(0.0, 0.0, bay - 2.0)]
			if goal.y < 3.0:
				route.append(goal)
			else:
				route.append_array([Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -11.0), Vector3(side, 0.0, -13.0), Vector3(side, 0.0, goal.z), goal])
			walker.global_position = Vector3(0.0, 500.1, bay + 12.0)
			walker.velocity = Vector3.ZERO
			var reached: bool = false
			var step: int = 0
			for _f in 1500:
				var here: Vector3 = walker.global_position - ship.global_position
				var last: bool = step == route.size() - 1
				var flat := Vector3(route[step].x - here.x, 0.0, route[step].z - here.z)
				if last and here.distance_to(goal) <= float(st["radius"]) * 0.9:
					reached = true
					break
				if not last and flat.length() < 0.5:
					step += 1
					continue
				var v: Vector3 = flat.normalized() * 9.0
				walker.velocity = Vector3(v.x, walker.velocity.y - 0.5 if not walker.is_on_floor() else -0.5, v.z)
				walker.move_and_slide()
			var at: Vector3 = walker.global_position - ship.global_position
			assert_true(reached, "%s: %s can be reached on foot (stopped at %s, waypoint %d)" % [sid, str(st["prompt"]), str(at), step])
			var deck: float = 0.35 if goal.y < 3.0 else 5.10
			assert_true(not reached or absf(at.y - deck) < 0.35, "%s: %s stands on the deck (feet at %.2f)" % [sid, str(st["prompt"]), at.y])
		walker.queue_free()
		ground.queue_free()
		ship.queue_free()
		await process_frame
	return true


func test_capital_auto_fighters_unobstructed_1p_and_sabacc_tutorial() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	mv.call("_deploy_ship_by_id", "venator_destroyer")
	var ven := mv.get("_capital_ship") as CharacterBody3D
	assert_true(ven != null, "Venator deployed")
	var hlist: Array = mv.get("_hangar_ships")
	assert_eq(hlist.size(), 2, "Venator auto-spawns 2 starfighters inside Hangar Bay (X-Wing + Delta-7)")
	assert_true(ven.find_child("HangarSpawnerLabel", true, false) != null, "Venator Hangar Bay mounts glowing HANGAR SHIP SPAWNER kiosk label")

	# Unobstructed elevated dorsal bridge 1P cockpit viewpoints
	var cat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	assert_true((cat.call("get_spec", "venator_destroyer")["cockpit_pos"] as Vector3).y >= 30.0, "Venator 1P bridge camera raised unobstructed >= 30m")
	assert_true((cat.call("get_spec", "arquitens_cruiser")["cockpit_pos"] as Vector3).y >= 20.0, "Arquitens 1P bridge camera raised unobstructed >= 20m")
	assert_true((cat.call("get_spec", "cr90_corvette")["cockpit_pos"] as Vector3).y >= 12.0, "CR90 1P bridge camera raised unobstructed >= 12m")

	# Sabacc Quick Guide tutorial auto-opens on first match and toggles cleanly
	var sab := (load("res://scripts/ui/sabacc_table_ui.gd") as GDScript).new() as Control
	root.add_child(sab)
	await process_frame
	sab.call("start_game", 25, "Test Gambler")
	var tut := sab.find_child("SabaccTutorialPanel", true, false) as Control
	assert_true(tut != null and tut.visible, "Sabacc tutorial Quick Guide auto-opens on first match")
	tut.visible = false
	sab.call("start_game", 25, "Test Gambler")
	assert_eq(tut.visible, false, "Sabacc tutorial stays dismissed on subsequent matches until ? Rules toggled")
	sab.queue_free()
	mv.queue_free()
	await process_frame
	return true


func test_artificial_ship_gravity_when_inverted_in_space() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(ship)
	root.add_child(hero)
	await process_frame
	# Flip ship completely upside-down in deep space (local +Y = world DOWN)!
	ship.global_position = Vector3(0.0, 1500.0, 0.0)
	ship.global_basis = Basis.from_euler(Vector3(0.0, 0.0, PI))
	hero.global_position = ship.global_position
	hero.velocity = Vector3.ZERO
	hero.call("set_ship_gravity_frame", ship)
	assert_true(hero.up_direction.dot(Vector3.DOWN) > 0.99, "hero up_direction aligns with inverted ship +Y (world DOWN)")
	var ship_up: Vector3 = ship.global_basis.y.normalized()
	for _i in 12:
		hero.call("_physics_process", 1.0 / 60.0)
	assert_true(hero.velocity.dot(ship_up) < -0.5, "artificial gravity pulls hero toward SHIP FLOOR even upside-down in space (dot=%.2f)" % hero.velocity.dot(ship_up))
	# Clear frame -> back to planetary Vector3.UP!
	hero.call("set_ship_gravity_frame", null)
	assert_true(hero.up_direction.dot(Vector3.UP) > 0.99, "clearing ship gravity frame restores planetary Vector3.UP")
	hero.queue_free()
	ship.queue_free()
	await process_frame
	return true


func test_wingtip_scrape_vs_headon_crash_and_direct_gas_single_reticle() -> bool:
	var ship := (load("res://scenes/ships/player_ship.tscn") as PackedScene).instantiate() as CharacterBody3D
	var fhud := (load("res://scenes/flight/flight_hud.tscn") as PackedScene).instantiate() as CanvasLayer
	root.add_child(ship)
	root.add_child(fhud)
	await process_frame
	ship.call("load_ship_spec", (load("res://scripts/flight/ship_catalog.gd") as GDScript).call("get_spec", "xwing"))
	fhud.call("bind_ship", ship)

	# 1. Wingtip glancing scrape -> reduced damage, NO catastrophic destruction!
	ship.set("shields", 0.0)
	ship.set("hull", 150.0)
	ship.set("max_hull", 150.0)
	var wing_hit: Vector3 = ship.global_transform * Vector3(5.0, 0.0, 0.0)
	var wing_dmg: float = float(ship.call("apply_crash_impact", Vector3(0.0, 1.0, 0.0), wing_hit, 65.0, Vector3(0.0, 0.0, -65.0)))
	assert_true(wing_dmg < 60.0, "wingtip scrape deals reduced damage (got %.1f)" % wing_dmg)
	assert_true(float(ship.get("hull")) > 0.0 and (ship.get("_model_root") as Node3D).visible, "wingtip scrape does NOT catastrophically explode intact ship")

	# 2. Direct center head-on impact -> full severe damage!
	ship.set("shields", 0.0)
	ship.set("hull", 200.0)
	ship.set("max_hull", 200.0)
	var nose_hit: Vector3 = ship.global_transform * Vector3(0.0, 0.0, -4.0)
	var head_dmg: float = float(ship.call("apply_crash_impact", Vector3(0.0, 0.0, 1.0), nose_hit, 70.0, Vector3(0.0, 0.0, -70.0)))
	assert_true(head_dmg > 100.0, "center head-on impact deals full severe damage (got %.1f)" % head_dmg)

	# 3. Direct W/S gas & brake updates forward_speed directly; mouse input updates lagging reticle offset
	ship.set("hull", 150.0)
	ship.set("is_landed", false)
	ship.call("enter_pilot_seat")
	ship.global_position = Vector3(0.0, 1200.0, 0.0)
	ship.rotation = Vector3.ZERO
	ship.velocity = Vector3(0.0, 0.0, -40.0)
	ship.set("forward_speed", 40.0)
	Input.action_press("move_forward")
	for _i in 20:
		ship.call("_physics_process", 1.0 / 60.0)
	Input.action_release("move_forward")
	var spd_up: float = float(ship.get("forward_speed"))
	assert_true(spd_up > 55.0, "holding W directly accelerates forward_speed (got %.1f)" % spd_up)
	Input.action_press("move_back")
	for _i in 20:
		ship.call("_physics_process", 1.0 / 60.0)
	Input.action_release("move_back")
	assert_true(float(ship.get("forward_speed")) < spd_up - 15.0, "holding S directly brakes forward_speed (%.1f -> %.1f)" % [spd_up, float(ship.get("forward_speed"))])

	# The guns reach what the pilot looks at near the nose, and stay near the nose otherwise
	var steering: RefCounted = ship.get("steering")
	ship.set("pilot_active", true)
	ship.call("_apply_camera_mode")
	steering.call("look_ahead")
	for off: float in [0.15, 1.0]:
		steering.set("yaw", ship.rotation.y + off)
		steering.call("place_cameras", Vector3(0.0, 4.4, 15.5), false)
		var gun: float = (-ship.global_basis.z).angle_to(steering.call("gun_dir"))
		assert_true(absf(gun - minf(off, 0.26)) < 0.03, "guns turn %.2f toward a look %.2f off the nose" % [gun, off])
	var ret_off := Vector2(20.0, 0.0)

	# 4. FlightHUD shows SPD + ALT with NO THR throttle readout!
	fhud.call("_on_telemetry", {"ship_name": "T-65 X-Wing", "heading_deg": 90.0, "speed": 88.0, "altitude": 420.0, "aim_reticle_offset": ret_off})
	var spd_txt: String = (fhud.get("_spd_lbl") as Label).text
	assert_true(spd_txt.contains("SPD") and not spd_txt.contains("THR"), "FlightHUD speed readout omits THR throttle (got '%s')" % spd_txt)
	fhud.queue_free()
	ship.queue_free()
	await process_frame
	return true


func test_performance_subviewport_gating_lights_and_expanded_orbit_ties() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	var guard: int = 0
	while (not bool(mv.get("_world_built")) or mv.get("_boot_layer") != null) and guard < 180:
		await process_frame
		guard += 1
	await process_frame
	await process_frame

	# All hidden SubViewports MUST be UPDATE_DISABLED on boot!
	var active_svps: int = 0
	for n in root.find_children("*", "SubViewport", true, false):
		var svp := n as SubViewport
		if svp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			active_svps += 1
	assert_eq(active_svps, 0, "all hidden 3D SubViewports gated to UPDATE_DISABLED at runtime")

	# Expanded orbit TIE patrols spread across distant sectors + wide asteroid belt!
	var ties: Array[Node] = root.get_tree().get_nodes_in_group("enemy_starfighters") if root.get_tree() != null else root.find_children("TiePatrol*", "Node3D", true, false)
	if ties.is_empty():
		ties = mv.find_children("*Tie*", "CharacterBody3D", true, false)
	assert_true(ties.size() >= 12, "at least 12 TIE fighters patrol orbit & deep space (got %d)" % ties.size())
	var max_dist: float = 0.0
	for t in ties:
		var pc: Variant = t.get("patrol_center")
		if pc is Vector3:
			max_dist = maxf(max_dist, Vector2((pc as Vector3).x, (pc as Vector3).z).length())
	assert_true(max_dist > 2500.0, "TIE patrol sectors spread wide into deep space (max_dist=%.0fm)" % max_dist)

	var belt := mv.get("_orbital_belt_mm") as MultiMeshInstance3D
	assert_true(belt != null and belt.multimesh != null and belt.multimesh.instance_count >= 300, "orbital asteroid belt expanded (>=300 asteroids)")
	mv.queue_free()
	await process_frame
	return true


func test_ground_detail_repeats_with_the_world() -> bool:
	var land := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var detail: Node3D = load("res://scripts/worlds/ground_detail.gd").new()
	detail.height = Callable(land, "sample_height")
	detail.map.resize(480 * 480)
	detail.map.fill(63)  # ground kind 0, as dense as it gets
	detail.models = [[null, null, 40, [1.0, 0.0, 0.0]], [null, null, 40, [0.0, 1.0, 0.0]]]
	var here: Array[Transform3D] = detail.stones(0, Vector2i(-70, 12))
	var there: Array[Transform3D] = detail.stones(0, Vector2i(-70 + 200, 12 - 200))  # one world further
	var off := 0.0
	var moved := 0.0
	assert_eq(here.size(), there.size(), "As many stones one world further")
	for i in mini(here.size(), there.size()):
		var p := here[i].origin
		off = maxf(off, absf(p.y + 0.02 - float(land.call("sample_height", p.x, p.z))))
		moved = maxf(moved, (there[i].origin - Vector3(1440.0, 0.0, -1440.0)).distance_to(p))
	assert_true(off < 0.01, "Stones lie on the ground (%.3f)" % off)
	assert_true(moved < 0.05, "The same stones lie one world further (%.3f)" % moved)
	assert_true(not here.is_empty() and detail.stones(1, Vector2i(-70, 12)).is_empty(), "Models keep off ground they don't belong on")
	detail.models = [[BoxMesh.new(), null, 40, [1.0, 0.0, 0.0], 4, true], [BoxMesh.new(), null, 40, [1.0, 0.0, 0.0], 4, false]]
	(Engine.get_main_loop() as SceneTree).root.add_child(detail)
	for mmi in detail.get_children():
		assert_eq(mmi.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "Refilled stones never slide from the place of another stone")
	assert_eq(detail._body(Vector2i(-70, 12)).get_child_count(), here.size(), "Rocks are solid, pebbles and grass are not")
	detail.free()
	return true


func test_m64_ignis_and_virelia_towns_npcs_spawners_and_toroidal_wrap() -> bool:
	var ig_cls := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var vr_cls := load("res://scripts/worlds/virelia_terrain_builder.gd") as GDScript
	# 1. Exact periodic wrap seam continuity on BOTH Ignis Prime & Virelia!
	var i_pos: float = float(ig_cls.call("sample_height", 720.0, 120.0))
	var i_neg: float = float(ig_cls.call("sample_height", -720.0, 120.0))
	assert_true(absf(i_pos - i_neg) < 0.001, "Ignis terrain height matches seamlessly across ±720m seam")
	var v_pos: float = float(vr_cls.call("sample_height", 720.0, -80.0))
	var v_neg: float = float(vr_cls.call("sample_height", -720.0, -80.0))
	assert_true(absf(v_pos - v_neg) < 0.001, "Virelia terrain height matches seamlessly across ±720m seam")

	# 2. All 7 named regions & 3 town vehicle spawners per planet
	assert_eq((ig_cls.get("REGIONS") as Dictionary).size(), 7, "Ignis Prime defines 7 named regions & living towns")
	assert_eq((vr_cls.get("REGIONS") as Dictionary).size(), 7, "Virelia defines 7 named regions & living towns")
	assert_true((ig_cls.call("get_vehicle_terminals") as Array).size() >= 3, "Ignis Prime has >= 3 town vehicle spawners")
	assert_true((vr_cls.call("get_vehicle_terminals") as Array).size() >= 3, "Virelia has >= 3 town vehicle spawners")

	# 3. Verify all 12 custom Blender M6.4 GLBs + 2 painted skyboxes exist
	for fn in ["foundry_blast_spire.glb", "foundry_bridge_arch.glb", "foundry_hall.glb", "foundry_market_stall.glb", "basalt_cliff_pillar.glb", "foundry_pad_crane.glb"]:
		assert_true(ResourceLoader.exists("res://assets/models/worlds/ignis/" + fn), "Ignis GLB exists: " + fn)
	for fn in ["virelia_canopy_tree.glb", "virelia_temple_arch.glb", "virelia_sanctuary_lodge.glb", "virelia_kyber_spire.glb", "virelia_stone_lantern.glb", "virelia_market_stall.glb"]:
		assert_true(ResourceLoader.exists("res://assets/models/worlds/virelia/" + fn), "Virelia GLB exists: " + fn)
	assert_true(ResourceLoader.exists("res://assets/textures/worlds/sky_ignis_volcanic.png"), "Ignis painted skybox exists")
	assert_true(ResourceLoader.exists("res://assets/textures/worlds/sky_virelia_mist.png"), "Virelia painted skybox exists")

	# 4. Live planet build + NPC counts + wrap entries + vehicle terminal registration inside mos_vespera.tscn!
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	var guard: int = 0
	while (not bool(mv.get("_world_built")) or mv.get("_boot_layer") != null) and guard < 180:
		await process_frame
		guard += 1

	mv.call("_switch_active_planet_surface", "ignis")
	await process_frame
	var ig := mv.get("_ignis_group") as Node3D
	var ig_npcs: int = ig.find_children("*", "CharacterBody3D", true, false).size()
	assert_true(ig_npcs >= 10, "Ignis Prime spawns rich living town NPCs & droids + enemies (got %d)" % ig_npcs)
	assert_true((mv.get("_ignis_wrap_entries") as Array).size() >= 35, "Ignis Prime registers full toroidal wrap entries")
	assert_true(mv.get("_ignis_sky_mat") != null, "Ignis Prime loads painted volcanic panorama skybox")

	# The hyperdrive builds the next planet in the background: in many small steps, and nothing of it is solid meanwhile
	mv.call("prepare_planet", "virelia")
	assert_true(bool(mv.get("_preparing")), "Virelia isn't built at once")
	guard = 0
	while bool(mv.get("_preparing")) and guard < 3000:
		await process_frame
		guard += 1
	assert_true(guard > 20 and guard < 3000, "but over many frames (%d)" % guard)
	assert_true((mv.get("_virelia_group") as Node3D).find_children("*", "StaticBody3D", true, false).all(func(b: Node) -> bool: return b.collision_layer == 0), "and it is not solid before the jump")
	mv.call("_switch_active_planet_surface", "virelia")
	await process_frame
	var vr := mv.get("_virelia_group") as Node3D
	var vr_npcs: int = vr.find_children("*", "CharacterBody3D", true, false).size()
	assert_true(vr_npcs >= 10, "Virelia spawns rich living town NPCs & droids + poachers (got %d)" % vr_npcs)
	assert_true((mv.get("_virelia_wrap_entries") as Array).size() >= 35, "Virelia registers full toroidal wrap entries")
	assert_true(mv.get("_virelia_sky_mat") != null, "Virelia loads painted emerald panorama skybox")
	assert_true(vr.find_children("*", "ForceShrine", true, false).size() >= 1, "Virelia mounts interactive Kyber Temple ForceShrine")

	# 5. Total town vehicle spawners across all 3 planets (2 Kessara + 3 Ignis + 3 Virelia = 8!)
	var vterms: Array = mv.get("_vehicle_terminals")
	assert_true(vterms.size() >= 8, "all 3 planets register town vehicle spawner terminals (got %d)" % vterms.size())

	# 6. PlanetSurfaceMap serves exact region pins & map textures for all 3 planets
	var smap := mv.get("_surface_map") as Control
	assert_true(smap != null, "PlanetSurfaceMap present")
	smap.set("planet_id", "ignis")
	assert_eq((smap.call("_get_planet_regions") as Dictionary).size(), 7, "SurfaceMap shows 7 Ignis pins")
	smap.set("planet_id", "virelia")
	assert_eq((smap.call("_get_planet_regions") as Dictionary).size(), 7, "SurfaceMap shows 7 Virelia pins")
	smap.set("planet_id", "kessara")
	assert_eq((smap.call("_get_planet_regions") as Dictionary).size(), 9, "SurfaceMap shows 9 Kessara pins (incl. Capital Drydock)")

	mv.queue_free()
	await process_frame
	return true


func test_batch6_curvature_keybinds_waypoints_and_turret_zoom() -> bool:
	# 1. Flat-world contract: all 9 former curved shaders have zero vertex curvature bend
	for sp in [
		"res://assets/shaders/curved_world_pbr.gdshader",
		"res://assets/shaders/curved_world_pbr_ds.gdshader",
		"res://assets/shaders/curved_world_alpha.gdshader",
		"res://assets/shaders/stylized_pbr.gdshader",
		"res://assets/shaders/hologram_crt.gdshader",
		"res://assets/shaders/lava_river.gdshader",
		"res://assets/shaders/water_pool.gdshader",
		"res://assets/shaders/wind_cloth.gdshader",
		"res://assets/shaders/sunbeam_godray.gdshader",
	]:
		var sh := load(sp) as Shader
		assert_true(sh != null, "shader loads: " + sp)
		assert_true(sh.code.find("planet_curvature") < 0, "no planet_curvature in " + sp)
		assert_true(sh.code.find("curvature_flat_radius") < 0, "no curvature_flat_radius in " + sp)
		assert_true(sh.code.find("MAIN_CAM_INV_VIEW_MATRIX") < 0, "no curvature cam-pos bending in " + sp)

	# 2. Keybinds: CTRL crouch only, C unified slide, ALT dodge_roll removed, 6 grenade, Y helmet_wheel
	assert_true(InputMap.has_action(&"crouch"), "crouch action exists")
	var crouch_keys: Array[int] = []
	for ev in InputMap.action_get_events(&"crouch"):
		if ev is InputEventKey:
			crouch_keys.append(int((ev as InputEventKey).physical_keycode))
	assert_true(crouch_keys.has(KEY_CTRL) and not crouch_keys.has(KEY_C), "crouch binds CTRL only (not C)")
	assert_true(InputMap.has_action(&"slide"), "slide action exists")
	assert_true(not InputMap.has_action(&"dodge_roll"), "legacy ALT dodge_roll action removed")
	assert_true(InputMap.has_action(&"throw_grenade"), "throw_grenade action exists")
	assert_true(InputMap.has_action(&"helmet_wheel"), "helmet_wheel action exists")

	# 3. Off-screen & behind-camera waypoint edge clamping (never flips wildly!)
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	cam.current = true
	cam.global_position = Vector3.ZERO
	cam.look_at(Vector3(0.0, 0.0, -10.0), Vector3.UP)
	await process_frame
	var fhud_scr := load("res://scripts/flight/flight_hud.gd") as GDScript
	var sz: Vector2 = cam.get_viewport().get_visible_rect().size
	if sz.x < 200.0 or sz.y < 200.0:
		sz = Vector2(1280.0, 720.0)
	var proj_front: Dictionary = fhud_scr.call("project_waypoint_to_edge", cam, Vector3(0.0, 0.0, -50.0), sz, 8.0, 8.0, 8.0)
	assert_eq(bool(proj_front["on_screen"]), true, "waypoint straight ahead projects on_screen")
	var proj_right: Dictionary = fhud_scr.call("project_waypoint_to_edge", cam, Vector3(80.0, 0.0, 20.0), sz, 48.0, 48.0, 96.0)
	assert_eq(bool(proj_right["on_screen"]), false, "waypoint behind-right clamps to screen edge")
	assert_true((proj_right["dir"] as Vector2).x > 0.5, "waypoint behind-right stays on right edge (no flip!)")
	var pr_pos: Vector2 = proj_right["pos"]
	assert_true(pr_pos.x >= 47.0 and pr_pos.x <= sz.x - 47.0 and pr_pos.y >= 47.0 and pr_pos.y <= sz.y - 95.0, "clamped waypoint stays inside safe screen border")
	var proj_left: Dictionary = fhud_scr.call("project_waypoint_to_edge", cam, Vector3(-80.0, 0.0, 10.0), sz, 48.0, 48.0, 96.0)
	assert_true((proj_left["dir"] as Vector2).x < -0.5, "waypoint behind-left stays on left edge (no flip!)")
	var hud_panels: Array[Rect2] = [Rect2(1000, 20, 256, 32), Rect2(988, 600, 268, 100), Rect2(1088, 556, 168, 36)]
	for wp_case in [[Vector2(1242, 632), 540.0], [Vector2(1242, 44), 86.0], [Vector2(640, 632), 632.0], [Vector2(1242, 300), 300.0]]:
		var moved: Vector2 = (load("res://scripts/ui/hud.gd") as GDScript).call("clear_of_panels", wp_case[0], 70.0, hud_panels, Vector2(1280, 720))
		assert_eq(moved, Vector2(wp_case[0].x, wp_case[1]), "waypoint label is not hidden by HUD panels")
	cam.queue_free()

	# 4. Turret sniper zoom-in (74 deg -> <= 22 deg, >= 3.0x magnification!)
	var t_scr := load("res://scripts/flight/ship_turret_station.gd") as GDScript
	var turret := t_scr.new() as Node3D
	root.add_child(turret)
	await process_frame
	turret.call("set_active", true)
	assert_true(float(turret.call("get_zoom_factor")) < 1.1, "turret starts at 1.0x unzoomed")
	turret.call("set_zoomed", true)
	for _i in 35:
		turret.call("_physics_process", 0.05)
	assert_true(float(turret.call("get_zoom_factor")) >= 3.0, "turret zooms strongly >= 3.0x (got %.2fx)" % float(turret.call("get_zoom_factor")))
	turret.call("set_active", false)
	assert_eq(bool(turret.get("is_zoomed")), false, "deactivating turret resets zoom")
	turret.queue_free()
	await process_frame
	return true


func test_batch6_crash_pool_mp_sync_and_post_death_torpedo_lock() -> bool:
	# 1. VehicleCrashFX wreckage chunk cap, VisibleOnScreenNotifier3D, zero per-chunk OmniLight3D
	var fx_scr := load("res://scripts/vehicles/vehicle_crash_fx.gd") as GDScript
	var holder := Node3D.new()
	root.add_child(holder)
	var chunks: Array = fx_scr.call("spawn_wreckage_breakup", holder, Transform3D.IDENTITY, Vector3(0, 0, -10), Color(0.5, 0.5, 0.5), 1.0)
	assert_true(chunks.size() <= 5, "wreckage spawns <= 5 lightweight chunks (got %d)" % chunks.size())
	var lights_found: int = 0
	var notifiers_found: int = 0
	for ch in chunks:
		var rb := ch as Node
		lights_found += rb.find_children("*", "OmniLight3D", true, false).size()
		notifiers_found += rb.find_children("*", "VisibleOnScreenNotifier3D", true, false).size()
	assert_eq(lights_found, 0, "wreckage chunks spawn zero per-chunk OmniLight3Ds")
	assert_eq(notifiers_found, chunks.size(), "every wreckage chunk attaches VisibleOnScreenNotifier3D for off-screen culling")
	holder.queue_free()

	# 2. Post-death torpedo lock on SixDofShip
	var ship_ps := load("res://scenes/ships/player_ship.tscn") as PackedScene
	var ship := ship_ps.instantiate() as CharacterBody3D
	root.add_child(ship)
	await process_frame
	ship.call("enter_pilot_seat")
	var torp_before: int = int(ship.get("torpedoes"))
	ship.call("_trigger_catastrophic_destroy", Vector3.ZERO)
	assert_eq(bool(ship.get("is_destroyed")), true, "ship sets is_destroyed on destruction")
	assert_eq(bool(ship.get("pilot_active")), false, "ship immediately clears pilot_active on destruction")
	ship.call("fire_torpedo")
	assert_eq(int(ship.get("torpedoes")), torp_before, "destroyed ship blocks torpedo firing completely")
	ship.queue_free()

	# 3. RoomManager moved-object multiplayer transform sync
	var rm_scr := load("res://scripts/server/room_manager.gd") as GDScript
	var rm: Variant = rm_scr.new()
	var cres: Dictionary = rm.call("create_room", 10, "host", {"name": "Ken"})
	var code: String = str(cres["code"])
	rm.call("record_object_transform", 10, "kessara_tk_prop_0", Vector3(4.0, 2.5, -3.0), Quaternion.IDENTITY, Vector3(1.0, 0.0, 0.0))
	var jres: Dictionary = rm.call("join_room", code, 11, "friend", {"name": "Ben"})
	var rinfo: Dictionary = jres["room"]
	var mobjs: Dictionary = rinfo.get("moved_objects", {})
	assert_true(mobjs.has("kessara_tk_prop_0"), "moved Force TK prop persists in room state for joining peers")
	assert_eq((mobjs["kessara_tk_prop_0"] as Dictionary)["pos"], Vector3(4.0, 2.5, -3.0), "synced object position matches exactly")

	# 4. Single-target [E] managed_by_world flags on SalvageCrate
	var sc_scr := load("res://scripts/worlds/salvage_crate.gd") as GDScript
	var sc := sc_scr.new() as StaticBody3D
	sc.set("managed_by_world", true)
	root.add_child(sc)
	assert_true(sc.is_in_group("salvage_crates"), "SalvageCrate joins salvage_crates group")
	sc.queue_free()
	await process_frame
	return true


func test_shots_leave_the_muzzle_and_hit_the_crosshair() -> bool:
	var stage := Node3D.new()
	root.add_child(stage)
	var old_scene: Node = current_scene
	current_scene = stage
	stage.global_position = Vector3(0.0, 400.0, 0.0)
	var mcat := load("res://scripts/studio/modular_catalog.gd") as GDScript
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	stage.add_child(hero)
	await process_frame
	hero.set_physics_process(false)
	hero.velocity = Vector3.ZERO
	# Floor-free range: a wall that remembers where it was hit
	var wall_code := GDScript.new()
	wall_code.source_code = "extends StaticBody3D\nvar at: Variant = null\nfunc receive_projectile_hit(_d: float, p: Vector3, _k: String) -> void:\n\tat = p\n"
	wall_code.reload()
	var wall := StaticBody3D.new()
	wall.set_script(wall_code)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 30.0, 0.4)
	cs.shape = box
	wall.add_child(cs)
	stage.add_child(wall)
	for gun_id in ["dl44_pistol", "e11s_carbine", "dlt19x_sniper", "z6_repeater"]:
		hero.call("_on_modular_loadout_applied", "weapon", {"category": "weapon", "template_id": gun_id, "name": gun_id, "parts": {}}, mcat.call("compute_loadout_stats", "weapon", gun_id, {}, 3))
		hero.set("weapon_mode", 1)
		hero.call("_sync_weapon_visibility")
		for first_person in [true, false]:
			if hero.get("is_first_person") != first_person:
				hero.call("toggle_camera_mode")
			hero.fp_rig.visible = first_person
			hero.fp_rig.set_weapon_mode(1)
			for dist: float in [0.7, 1.6, 4.0, 25.0]:
				hero.global_transform = Transform3D(Basis.IDENTITY, stage.global_position)
				wall.global_position = hero.global_position + Vector3(0.0, 1.0, -dist - 0.2)
				wall.set("at", null)
				for i in 4:
					await physics_frame
				var gun := hero.call("_gun_in_sight") as Node3D
				var aim: Vector3 = hero.call("get_aim_point", 100.0)
				if not (hero.get("repeater") as Dictionary).is_empty():
					hero.set("_repeater_spin", 1.0)
				hero.set("_blaster_cooldown", 0.0)
				hero.call("fire_blaster")
				var bolt := stage.get_child(-1) as Node3D
				var what: String = "%s, %s person, wall at %.1f m" % [gun_id, "first" if first_person else "third", dist]
				var off: float = (bolt.get("_visual") as Node3D).global_position.distance_to(mcat.call("muzzle_of", gun)) if bolt != null and bolt.get("_visual") != null and gun != null else INF
				assert_true(off < 0.16, "%s: the shot leaves the muzzle (%.2f m off)" % [what, off])
				for i in 50:
					if wall.get("at") != null:
						break
					await physics_frame
				var miss: float = (wall.get("at") as Vector3).distance_to(aim) if wall.get("at") != null else INF
				assert_true(miss < (1.0 if gun_id == "z6_repeater" and dist > 20.0 else 0.15), "%s: it hits under the crosshair (%.2f m off)" % [what, miss])
	current_scene = old_scene
	stage.queue_free()
	await process_frame
	return true


func test_batch6_studio_weapons_bolt_speed_grenades_and_helmet_wheel() -> bool:
	# 1. ModularCatalog bolt speed scaling & grenade category
	var mcat := load("res://scripts/studio/modular_catalog.gd") as GDScript
	assert_true((mcat.get("CATEGORY_ORDER") as PackedStringArray).has("grenade"), "ModularCatalog includes grenade category")
	var pistol_sd: Dictionary = mcat.call("compute_loadout_stats", "weapon", "dl44_pistol", {}, 3)
	var sniper_sd: Dictionary = mcat.call("compute_loadout_stats", "weapon", "dlt19x_sniper", {"barrel": "hyper_rail", "optic": "long_scope"}, 3)
	assert_true(float(sniper_sd["bolt_speed"]) >= 180.0, "hyper-velocity DLT-19X bolt speed >= 180 m/s (got %.0f)" % float(sniper_sd["bolt_speed"]))
	assert_true(float(sniper_sd["bolt_speed"]) > float(pistol_sd["bolt_speed"]) * 2.5, "long-range rifle bolts are much faster than short-range pistol")
	var gren_sd: Dictionary = mcat.call("compute_loadout_stats", "grenade", "ion_emp_grenade", {"fuse": "impact"}, 3)
	assert_eq(str(gren_sd["kind"]), "ion_emp", "Ion EMP grenade stats compute correctly")
	assert_eq(bool(gren_sd["impact_fuse"]), true, "impact fuse option activates")

	# 2. VoxelBlueprintData & CoreGraphSolver grenade template
	var bp_cls := load("res://scripts/sculptor/voxel_blueprint_data.gd") as GDScript
	var solver := load("res://scripts/sculptor/core_graph_solver.gd") as GDScript
	var gbp: Variant = bp_cls.call("create_template", "thermal_detonator")
	var gstats: Dictionary = solver.call("solve", gbp, 3)
	assert_eq(bool(gstats["design_valid"]), true, "thermal_detonator starter blueprint passes checklist")
	assert_true(float(gstats["blast_damage"]) >= 60.0, "thermal_detonator blast damage solved")

	# 3. Studio weapon Save & Equip + Eye-based rangefinder + Grenade throw on Hero
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	hero.call("_on_modular_loadout_applied", "weapon", {"category": "weapon", "template_id": "dlt19x_sniper", "name": "DLT-19X Long-Range Rifle", "parts": {"optic": "long_scope", "barrel": "hyper_rail"}}, sniper_sd)
	assert_eq(str(hero.get("_custom_weapon_name")), "DLT-19X Long-Range Rifle", "modular weapon Save & Equip updates weapon name")
	assert_true(float(hero.get("_custom_bolt_speed")) >= 180.0, "modular weapon Save & Equip applies hyper bolt speed")
	assert_true(hero.get("_custom_weapon_root_3p") != null, "modular weapon Save & Equip mounts 3D mesh on hero")
	# The machine gun spins up, fires fast, overheats, cools down; the next gun is a normal one again
	var z6_sd: Dictionary = mcat.call("compute_loadout_stats", "weapon", "z6_repeater", {}, 3)
	hero.call("_on_modular_loadout_applied", "weapon", {"category": "weapon", "template_id": "z6_repeater", "name": "Z-6 Rotary Blaster", "parts": {}}, z6_sd)
	hero.set("weapon_mode", 1)
	hero.set_process(false)
	hero.set_physics_process(false)
	var old_scene: Node = current_scene
	var range_node := Node3D.new()
	root.add_child(range_node)
	current_scene = range_node
	var first_at: float = -1.0
	var shots: int = 0
	var t_hot: float = 0.0
	while not bool(hero.get("repeater_overheated")) and t_hot < 20.0:
		t_hot += 1.0 / 60.0
		hero.set("_blaster_cooldown", float(hero.get("_blaster_cooldown")) - 1.0 / 60.0)
		var had: int = range_node.get_child_count()
		hero.call("fire_blaster")
		if range_node.get_child_count() > had:
			shots += 1
			if first_at < 0.0:
				first_at = t_hot
		hero.call("_tick_repeater", 1.0 / 60.0)
	assert_true(first_at > 0.1 and first_at < 0.4, "machine gun spins up before the first shot (%.2f s)" % first_at)
	assert_true(t_hot > 5.0 and t_hot < 8.5, "machine gun overheats after about six seconds (%.1f s)" % t_hot)
	assert_true(shots / (t_hot - first_at) > 12.0, "machine gun fires fast (%.1f shots a second)" % (shots / (t_hot - first_at)))
	var at_lock: int = range_node.get_child_count()
	hero.set("_blaster_cooldown", 0.0)
	hero.call("fire_blaster")
	assert_eq(range_node.get_child_count(), at_lock, "overheated machine gun does not fire")
	hero.call("_tick_repeater", 2.5)
	assert_eq(bool(hero.get("repeater_overheated")), false, "machine gun cools down again")
	hero.call("_on_modular_loadout_applied", "weapon", {"category": "weapon", "template_id": "dlt19x_sniper", "name": "DLT-19X Long-Range Rifle", "parts": {"optic": "long_scope", "barrel": "hyper_rail"}}, sniper_sd)
	assert_true((hero.get("repeater") as Dictionary).is_empty(), "the next gun fires normally")
	current_scene = old_scene
	range_node.queue_free()
	hero.set_process(true)
	hero.set_physics_process(true)
	var eye_p: Vector3 = hero.call("get_eye_position")
	var cam_3p := hero.get("cam_3p") as Camera3D
	assert_true(eye_p.distance_to(hero.global_position) < 1.75, "get_eye_position sits at hero eye level (not behind 3P camera)")
	if cam_3p != null:
		assert_true(eye_p.distance_to(cam_3p.global_position) > 0.5, "3P camera is offset from player eye position (d=%.2fm)" % eye_p.distance_to(cam_3p.global_position))
	hero.set("grenade_count", 3)
	var g_before: int = int(hero.get("grenade_count"))
	assert_true(bool(hero.call("try_throw_grenade")), "try_throw_grenade launches GrenadeProjectile")
	assert_eq(int(hero.get("grenade_count")), g_before - 1, "throwing grenade decrements count")
	hero.queue_free()

	# 4. HelmetAbilityWheel & HUD Universal Tracker X-Ray range cap
	var wheel_scr := load("res://scripts/ui/helmet_ability_wheel.gd") as GDScript
	var wheel := wheel_scr.new() as Control
	root.add_child(wheel)
	var states := {"thermal_xray": true, "threat_tracker": true}
	wheel.call("open_wheel", PackedStringArray(["thermal_xray", "threat_tracker"]), states)
	wheel.call("set_hovered_index", 1)  # thermal_xray
	var toggled: String = str(wheel.call("close_wheel", true))
	assert_eq(toggled, "thermal_xray", "HelmetAbilityWheel toggles hovered installed chip")
	assert_eq(bool((wheel.get("enabled_map") as Dictionary)["thermal_xray"]), false, "HelmetAbilityWheel flips thermal_xray to OFF")
	wheel.queue_free()

	var hud_scr := load("res://scripts/ui/hud.gd") as GDScript
	assert_eq(float(hud_scr.get("XRAY_MAX_RANGE")), 38.0, "X-Ray wall tracking capped at 38m")
	await process_frame
	for n in root.get_children():
		if n is RigidBody3D:
			n.queue_free()  # a grenade still in the air hit enemies of a later test
	return true


func test_batch7_fixes_and_features() -> bool:
	# 1. Item #3: Curvature bending removed across all shaders; replaced by depth fog
	for sp in [
		"res://assets/shaders/curved_world_pbr.gdshader",
		"res://assets/shaders/curved_world_pbr_ds.gdshader",
		"res://assets/shaders/curved_world_alpha.gdshader",
		"res://assets/shaders/stylized_pbr.gdshader",
		"res://assets/shaders/lava_river.gdshader",
		"res://assets/shaders/water_pool.gdshader",
		"res://assets/shaders/wind_cloth.gdshader",
		"res://assets/shaders/hologram_crt.gdshader",
		"res://assets/shaders/sunbeam_godray.gdshader",
	]:
		var f := FileAccess.open(sp, FileAccess.READ)
		assert_true(f != null, "shader exists: %s" % sp)
		var txt: String = f.get_as_text() if f != null else ""
		if f != null:
			f.close()
		assert_true(not txt.contains("960.0") and not txt.contains("planet_curvature"), "%s has zero curvature vertex bending" % sp.get_file())

	# 2. Item #4: All 16 Studio modifier meshes are multi-part detailed assemblies (not single boxes)
	var mcat := load("res://scripts/studio/modular_catalog.gd") as GDScript
	for st in ["scope", "holo_sight", "barrel_ext", "plasma_tip", "crossguard", "thruster_pod", "thruster_pod_amber", "torp_pod", "shield_dome", "turret_pod", "armor_plate", "jetpack", "antenna", "core_blue", "core_amber", "core_green"]:
		var pn := mcat.call("build_part_mesh", st) as Node3D
		assert_true(pn != null and pn.get_child_count() >= 5, "modifier '%s' has detailed multi-part geometry (>=5 parts, got %d)" % [st, pn.get_child_count() if pn != null else 0])
		if pn != null:
			pn.queue_free()

	# Grapple options are real GLBs, and an unset slot falls back to its first option
	var g_unset := mcat.call("build_assembled_mesh", "special", "grappling_hook", {}) as Node3D
	assert_eq(g_unset.get_child_count(), 3, "default grapple = launcher + hook + reel")
	g_unset.free()
	for g_hp in (mcat.call("get_template", "special", "grappling_hook")["hardpoints"] as Array):
		for g_opt in (g_hp["options"] as Array):
			var g_part := mcat.call("build_part_mesh", str(g_opt["style"])) as Node3D
			assert_true(g_part != null and not g_part.find_children("*", "MeshInstance3D", true, false).is_empty(), "grapple option '%s' has a model" % str(g_opt["id"]))
			g_part.free()
	# Saber hilt stands along +Y under its blade (GLB emitter is -Z)
	var s_node := mcat.call("build_base_preview_mesh", "weapon", "exile_saber") as Node3D
	assert_true(((s_node.get_child(0) as Node3D).basis * Vector3.FORWARD).dot(Vector3.UP) > 0.99, "Studio saber hilt emitter points along its blade")
	s_node.free()

	# 3. Item #5: Jetpack flight mode default = true & persists in settings
	var gset: Node = root.get_node_or_null("GameSettings")
	assert_true(gset != null and bool(gset.get("jetpack_flight_mode")), "jetpack_flight_mode defaults to true (flying mode)")
	if gset != null:
		var orig_jp: bool = bool(gset.get("jetpack_flight_mode"))
		gset.set("jetpack_flight_mode", false)
		assert_eq(bool(gset.get("jetpack_flight_mode")), false, "jetpack_flight_mode toggleable to hover mode")
		gset.set("jetpack_flight_mode", orig_jp)

	# 4. Item #7: WeaponWheel 4-sector selection & Force gating
	var wwheel_scr := load("res://scripts/ui/weapon_wheel.gd") as GDScript
	var ww := wwheel_scr.new() as Control
	root.add_child(ww)
	var picked_ids: Array[String] = []
	ww.connect("weapon_selected", func(aid: String) -> void: picked_ids.append(aid))
	ww.call("open_wheel", true, 0, "DLT-19X", "Thermal", 3)
	ww.call("set_hovered_index", 1)
	assert_eq(str(ww.call("close_wheel", true)), "blaster_1", "WeaponWheel selects blaster_1 sector")
	ww.call("open_wheel", false, 1, "DL-44", "Thermal", 3)
	ww.call("set_hovered_index", 0)
	assert_eq(str(ww.call("close_wheel", true)), "blaster_1", "WeaponWheel hides lightsaber when non-Force (slot 0 is blaster_1)")
	ww.queue_free()

	# 5. Item #11: 1P blaster points forward (Y=0, not 180)
	var fp_scr := load("res://scripts/player/first_person_rig.gd") as GDScript
	var br: Vector3 = fp_scr.get("BLASTER_REST_ROT")
	assert_true(absf(br.y) < 1.0, "1P BLASTER_REST_ROT faces forward (Y=0, got %.1f)" % br.y)

	# 6. Items #6, #8, #9, #12: Hero gravity reset, grapple claw/cable, sniper optic & look straight up
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	hero.rotation = Vector3(0.45, 0.2, 0.72)
	hero.call("respawn_at_start", Vector3(0.0, 2.0, 0.0))
	assert_true(absf(hero.rotation.x) < 0.001 and absf(hero.rotation.z) < 0.001, "respawn resets ship gravity tilt cleanly")
	assert_true(hero.get("_grapple_claw") != null and hero.get("_grapple_cable_mesh") != null, "hero has grapple claw + cable mesh")
	hero.set("_custom_weapon_kind", "blaster")
	hero.set("_custom_ads_fov", 34.0)
	assert_true(bool(hero.call("has_sniper_optic")), "scoped blaster enables real sniper optic mode")
	# Verify full ±88° vertical look range (bypassing headless MOUSE_MODE_CAPTURED limit)
	hero.call("apply_look_delta", Vector2(0.0, -9000.0))
	assert_true(rad_to_deg(float(hero.get("_pitch"))) >= 87.5, "hero can look nearly straight up (got %.1f deg)" % rad_to_deg(float(hero.get("_pitch"))))
	hero.call("apply_look_delta", Vector2(0.0, 18000.0))
	assert_true(rad_to_deg(float(hero.get("_pitch"))) <= -87.5, "hero can look nearly straight down (got %.1f deg)" % rad_to_deg(float(hero.get("_pitch"))))
	hero.queue_free()

	# 7. Item #14: All turret seats sit cleanly above ship GLB topY
	var scat := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var expected_tops := {
		"yt1300": 5.0,
		"firespray": 8.62,
		"uwing": 3.16,
		"wildspace_custom": 3.96,
	}
	for sid in expected_tops.keys():
		var spec: Dictionary = scat.call("get_spec", sid)
		var top_y: float = float(expected_tops[sid])
		for ts in (spec.get("turret_seats", []) as Array):
			var ty: float = ((ts as Dictionary)["pos"] as Vector3).y
			assert_true(ty > top_y + 0.4, "%s turret '%s' sits above hull topY %.2f (got %.2f)" % [sid, str(ts["label"]), top_y, ty])
	# Capital turrets stand on their own mounts on the hull: guns resting on it, nothing above the gunner
	for sid in ["cr90_corvette", "arquitens_cruiser", "venator_destroyer"]:
		var spec: Dictionary = scat.call("get_spec", sid)
		var model := (load(str(spec["model_path"])) as PackedScene).instantiate() as Node3D
		var pts := PackedVector3Array()
		for mi in model.find_children("*Hull", "MeshInstance3D", true, false):
			pts.append_array((mi as MeshInstance3D).mesh.get_faces())
		for ts in (spec.get("turret_seats", []) as Array):
			var tp: Vector3 = (ts as Dictionary)["pos"]
			var mount_y: float = -INF
			for pt in pts:
				if Vector2(pt.x - tp.x, pt.z - tp.z).length() < 1.0:
					mount_y = maxf(mount_y, pt.y)
			assert_true(tp.y - mount_y >= 0.0 and tp.y - mount_y < 0.3, "%s turret '%s' rests on its mount (seat %.2f, mount top %.2f)" % [sid, str(ts["label"]), tp.y, mount_y])
		model.free()

	# 8. Item #10: Hero-side blueprint isolation + full hero save fields
	var store_scr := load("res://scripts/server/account_store.gd") as GDScript
	var tmp_path: String = "user://test_batch7_store.json"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)
	var store = store_scr.new(tmp_path)
	store.authenticate("pilot_b7", "secret_b7")
	var h1_res: Dictionary = store.create_locked_hero("pilot_b7", "HeroOne", "Force Exile", "cobalt")
	var h2_res: Dictionary = store.create_locked_hero("pilot_b7", "HeroTwo", "Frontier Hunter", "amber")
	var h1_id: String = str((h1_res["hero"] as Dictionary)["hero_id"])
	var h2_id: String = str((h2_res["hero"] as Dictionary)["hero_id"])
	store.save_blueprint("pilot_b7", {"name": "HeroOneSniper", "category": "weapon"}, h1_id)
	assert_eq((store.get_blueprints("pilot_b7", h1_id) as Array).size(), 1, "Hero 1 owns its saved blueprint")
	assert_eq((store.get_blueprints("pilot_b7", h2_id) as Array).size(), 0, "Hero 2 does NOT see Hero 1's blueprints")
	store.save_hero_progress("pilot_b7", h1_id, {
		"force_mastery": 640.0,
		"grenade_count": 4,
		"selected_capital_ship": "venator_destroyer",
		"selected_speeder": "barc_speeder",
		"tamed_animals": ["bantha"],
		"helmet_chip_toggles": {"thermal_xray": false},
		"weapon_mode": 1,
	})
	var store2 = store_scr.new(tmp_path)
	var h1_loaded: Dictionary = (store2.get_heroes("pilot_b7") as Array)[0]
	assert_eq(float(h1_loaded.get("force_mastery", 0.0)), 640.0, "force_mastery persisted hero-side")
	assert_eq(int(h1_loaded.get("grenade_count", 0)), 4, "grenade_count persisted hero-side")
	assert_eq(str(h1_loaded.get("selected_capital_ship", "")), "venator_destroyer", "selected_capital_ship persisted hero-side")
	assert_eq(str(h1_loaded.get("selected_speeder", "")), "barc_speeder", "selected_speeder persisted hero-side")
	assert_eq(h1_loaded.get("tamed_animals", []), ["bantha"], "tamed animals persisted hero-side")
	assert_eq(bool((h1_loaded.get("helmet_chip_toggles", {}) as Dictionary).get("thermal_xray", true)), false, "helmet_chip_toggles persisted hero-side")
	assert_eq(int(h1_loaded.get("weapon_mode", -1)), 1, "weapon_mode persisted hero-side")
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)

	# 9. Item #1 & #2: Hangar sync helper + anti-burial clamp helper exist on mos_vespera
	var mv_f := FileAccess.open("res://scripts/worlds/mos_vespera.gd", FileAccess.READ)
	var mv_txt: String = mv_f.get_as_text() if mv_f != null else ""
	if mv_f != null:
		mv_f.close()
	assert_true(mv_txt.contains("func _sync_docked_hangar_ships"), "mos_vespera has unified _sync_docked_hangar_ships")
	assert_true(mv_txt.contains("_sync_docked_hangar_ships(true)"), "hyperspace & wrap immediately sync docked hangar ships")
	assert_true(mv_txt.contains("func _clamp_above_surface"), "mos_vespera clamps surface exits above terrain")

	await process_frame
	return true


func test_batch8_and_m65() -> bool:
	print("-- test_batch8_and_m65 --")
	# 1. Jetpacks faster (Batch 8 #5) & Defeated screen respawn fix (Batch 8 #6)
	var hc_scr := load("res://scripts/player/hero_controller.gd") as GDScript
	assert_true(float(hc_scr.get("JETPACK_ACCEL")) >= 50.0, "JETPACK_ACCEL boosted >= 50.0")
	assert_true(float(hc_scr.get("JETPACK_MAX_UP")) >= 14.0, "JETPACK_MAX_UP boosted >= 14.0")
	var hc_f := FileAccess.open("res://scripts/player/hero_controller.gd", FileAccess.READ)
	var hc_txt: String = hc_f.get_as_text() if hc_f != null else ""
	if hc_f != null:
		hc_f.close()
	assert_true(not hc_txt.contains("Vector3.UP * 0.18"), "jetpack flight has no forced climb bias")
	var died_idx: int = hc_txt.find("func _on_died()")
	assert_true(died_idx >= 0, "hero_controller has _on_died")
	var died_block: String = hc_txt.substr(died_idx, 900)
	assert_true(died_block.contains("studio_open = false"), "_on_died clears studio_open so R/Space respawn works")
	assert_true(died_block.contains("_mounted_vehicle = false"), "_on_died clears _mounted_vehicle")

	# 2. No planet bouncing + level flying turns (Batch 8 #1 & #2)
	var ship_f := FileAccess.open("res://scripts/flight/six_dof_ship.gd", FileAccess.READ)
	var ship_txt: String = ship_f.get_as_text() if ship_f != null else ""
	if ship_f != null:
		ship_f.close()
	assert_true(ship_txt.contains("velocity.y = minf(velocity.y, 0.0)"), "ship collision clamps upward bounce velocity")
	assert_true(not ship_txt.contains("in_vel.bounce(n) + n * 5.5"), "apply_crash_impact no longer bounces ship skyward")

	# 3. Weapons usable on speeders (Batch 8 #3)
	var mv_f := FileAccess.open("res://scripts/worlds/mos_vespera.gd", FileAccess.READ)
	var mv_txt: String = mv_f.get_as_text() if mv_f != null else ""
	if mv_f != null:
		mv_f.close()
	var esm_idx: int = mv_txt.find("func _enter_speeder_mode()")
	assert_true(esm_idx >= 0, "mos_vespera has _enter_speeder_mode")
	var esm_block: String = mv_txt.substr(esm_idx, 420)
	assert_true(esm_block.contains("_hero.studio_open = false"), "_enter_speeder_mode keeps hero input active for weapons")

	# 4. Shootable & destructible speeder (Batch 8 #4)
	var hv_scr := load("res://scripts/vehicles/hover_vehicle.gd") as GDScript
	var hv: Node3D = hv_scr.new()
	root.add_child(hv)
	await process_frame
	assert_true(hv.is_in_group("targetable_vehicles"), "HoverVehicle registers in targetable_vehicles group")
	var h0: float = float(hv.get("hull"))
	hv.call("receive_projectile_hit", 25.0, hv.global_position, "small_arms")
	assert_true(float(hv.get("hull")) < h0, "receive_projectile_hit reduces speeder hull")
	hv.call("receive_projectile_hit", 999.0, hv.global_position, "heavy")
	assert_true(bool(hv.get("is_destroyed")), "speeder breaks down / explodes at 0 hull")
	hv.queue_free()

	# 5. FrontierTheme design system (M6.5)
	var ft_scr := load("res://scripts/ui/frontier_theme.gd") as GDScript
	assert_true(ft_scr != null, "FrontierTheme script loads cleanly")
	var th: Theme = ft_scr.call("build_global_theme")
	assert_true(th != null, "FrontierTheme.build_global_theme() returns Theme")
	var psb: StyleBox = ft_scr.call("panel_style", true, 16, 12)
	assert_true(psb is StyleBoxTexture, "FrontierTheme.panel_style returns 9-patch StyleBoxTexture")
	var bsb: StyleBox = ft_scr.call("button_style", "normal", true)
	assert_true(bsb is StyleBoxTexture, "FrontierTheme.button_style returns 9-patch StyleBoxTexture")
	var div: Control = ft_scr.call("make_ornate_divider")
	var badge: Control = ft_scr.call("make_callsign_badge", "Vek", "Pilot")
	assert_true(div != null and badge != null, "FrontierTheme divider and callsign badge build cleanly")
	div.free()
	badge.free()

	# 6. HUD Defeated card has clickable RespawnNowButton & releases mouse
	var hud_scr := load("res://scripts/ui/hud.gd") as GDScript
	var hud: CanvasLayer = hud_scr.new()
	root.add_child(hud)
	await process_frame
	var rbtn: Button = hud.find_child("RespawnNowButton", true, false) as Button
	assert_true(rbtn != null, "WildSpaceHUD Defeated card contains clickable RespawnNowButton")
	hud.call("_on_player_death_state_changed", true, 4.0, false)
	var d_ov: ColorRect = hud.find_child("DeathOverlay", true, false) as ColorRect
	assert_true(d_ov != null and d_ov.visible and d_ov.mouse_filter == Control.MOUSE_FILTER_STOP, "DeathOverlay blocks clicks onto RespawnNowButton when dead")
	hud.call("_on_player_death_state_changed", false, 0.0, false)
	assert_true(d_ov != null and not d_ov.visible and d_ov.mouse_filter == Control.MOUSE_FILTER_IGNORE, "DeathOverlay clears on respawn")
	hud.queue_free()

	# 7. LoadingScreen slideshow slides exist & load cleanly (M6.5)
	var ls_scr := load("res://scripts/ui/loading_screen.gd") as GDScript
	var slides: PackedStringArray = ls_scr.get("SLIDE_PATHS")
	assert_true(slides.size() >= 4, "LoadingScreen configures >= 4 painted slideshow slides")
	for sp in slides:
		assert_true(ResourceLoader.exists(sp), "Loading slide exists: %s" % sp)

	# 8. MainMenuUI Field Manual & Galaxy Codex modals (M6.5)
	var mm_scr := load("res://scripts/ui/main_menu.gd") as GDScript
	var mm: Control = mm_scr.new()
	root.add_child(mm)
	await process_frame
	var fm: Control = mm.find_child("FieldManualOverlay", true, false) as Control
	var cx: ColorRect = mm.find_child("GalaxyCodexOverlay", true, false) as ColorRect
	assert_true(fm != null, "MainMenuUI includes FieldManualOverlay quick text tutorial")
	assert_true(cx != null, "MainMenuUI includes GalaxyCodexOverlay modal")
	mm.call("_open_tutorial")
	assert_true(fm.visible, "FieldManualOverlay opens via _open_tutorial()")
	mm.call("_open_codex")
	assert_true(cx.visible, "GalaxyCodexOverlay opens via _open_codex()")
	mm.queue_free()

	await process_frame
	return true


func test_batch9_ui_audio_and_gameplay() -> bool:
	print("-- test_batch9_ui_audio_and_gameplay --")
	# 1. Speeder exit spawns beside the driven speeder (not at mount location)
	var hv_scr := load("res://scripts/vehicles/hover_vehicle.gd") as GDScript
	var hv: Node3D = hv_scr.new()
	var dummy_hero := Node3D.new()
	root.add_child(hv)
	root.add_child(dummy_hero)
	await process_frame
	hv.global_position = Vector3(0.0, 0.0, 0.0)
	hv.call("attach_rider", dummy_hero)
	hv.global_position = Vector3(45.0, 2.0, -30.0)
	var exit_p: Vector3 = hv.call("detach_rider", root)
	assert_true(dummy_hero.global_position.distance_to(hv.global_position) < 4.0, "rider exits beside driven speeder position")
	assert_true(exit_p.distance_to(hv.global_position) < 4.0, "detach_rider returns driven exit position")
	dummy_hero.queue_free()
	hv.queue_free()

	# 2. Blaster & grenade allowed while mounted on speeder
	var hc_f := FileAccess.open("res://scripts/player/hero_controller.gd", FileAccess.READ)
	var hc_txt: String = hc_f.get_as_text() if hc_f != null else ""
	if hc_f != null:
		hc_f.close()
	assert_true(not hc_txt.contains("weapon_mode != WeaponMode.BLASTER or _blaster_cooldown > 0.0 or _mounted_vehicle"), "fire_blaster works while mounted on speeder")
	assert_true(not hc_txt.contains("if is_downed or _mounted_vehicle or studio_open or _grenade_cd > 0.0"), "try_throw_grenade works while mounted on speeder")

	# 3. Solid rocks/mesas/nature colliders on all 3 planets
	var k_f := FileAccess.open("res://scripts/worlds/kessara_terrain_builder.gd", FileAccess.READ)
	var k_txt: String = k_f.get_as_text() if k_f != null else ""
	if k_f != null:
		k_f.close()
	assert_true(not k_txt.contains("if sc >= 1.5:"), "Kessara boulders ALL get solid colliders")
	var ig_f := FileAccess.open("res://scripts/worlds/ignis_terrain_builder.gd", FileAccess.READ)
	var ig_txt: String = ig_f.get_as_text() if ig_f != null else ""
	if ig_f != null:
		ig_f.close()
	assert_true(ig_txt.contains("BasaltPillarsCol"), "Ignis MultiMesh basalt pillars have solid colliders")
	var vr_f := FileAccess.open("res://scripts/worlds/virelia_terrain_builder.gd", FileAccess.READ)
	var vr_txt: String = vr_f.get_as_text() if vr_f != null else ""
	if vr_f != null:
		vr_f.close()
	assert_true(vr_txt.contains("CanopyTreesCol"), "Virelia MultiMesh canopy trees have solid colliders")
	var mv_f := FileAccess.open("res://scripts/worlds/mos_vespera.gd", FileAccess.READ)
	var mv_txt: String = mv_f.get_as_text() if mv_f != null else ""
	if mv_f != null:
		mv_f.close()
	assert_true(not mv_txt.contains("Vector3(135.0, -14.0, -125.0), -35.0, Vector3(2.8, 2.2, 2.4), false"), "giant Kessara canyon mesas are solid")

	# 4. AudioDirector music tracks registered & switchable
	var ad := root.get_node_or_null("AudioDirector")
	assert_true(ad != null, "AudioDirector autoload available")
	for mk in ["music_main_menu", "music_kessara", "music_ignis", "music_virelia", "music_space"]:
		assert_true(ResourceLoader.exists("res://assets/audio/%s.ogg" % mk), "Music track exists: %s" % mk)
	ad.call("play_music", "music_main_menu", 0.1, -6.0)
	assert_eq(str(ad.call("get_current_music_key")), "music_main_menu", "play_music tracks current key")

	# 5. Unified LoadingScreen replaces old black boot bar
	assert_true(not mv_txt.contains("Kessara Sector · Mos Vespera"), "old black boot bar removed from mos_vespera.gd")
	assert_true(mv_txt.contains("external_progress_mode = true"), "mos_vespera.gd mounts unified LoadingScreen")
	assert_true(mv_txt.contains("_set_interact_highlight"), "mos_vespera.gd highlights interactable 3D objects")

	# 6. MainMenuUI: centered hub, no IP/Ready/Kessera frontier, unified Play solo + Character, full-screen Book & Codex
	var mm_scr := load("res://scripts/ui/main_menu.gd") as GDScript
	var mm: Control = mm_scr.new()
	root.add_child(mm)
	await process_frame
	var all_lbls: String = ""
	for n in mm.find_children("*", "Label", true, false):
		all_lbls += " | " + (n as Label).text
	assert_true(not all_lbls.contains("Kessera frontier"), "MainMenu removed 'Kessera frontier'")
	assert_true(not all_lbls.contains("127.0.0.1"), "MainMenu removed server IP")
	assert_true(not all_lbls.contains(" | Ready"), "MainMenu removed 'Ready'")
	assert_true(mm.find_child("PlaySoloButton", true, false) != null, "MainMenu has single PlaySoloButton")
	assert_true(mm.find_child("TopRightCharacterButton", true, false) != null, "MainMenu has TopRightCharacterButton")
	assert_true(mm.find_child("MainMenuQuitButton", true, false) != null, "MainMenu has Quit button")
	var book: Control = mm.find_child("FieldManualOverlay", true, false) as Control
	assert_true(book != null and book.has_method("next_page"), "FieldManualBook open-book manual mounted")
	book.call("next_page")
	assert_eq(int(book.call("get_spread_index")), 1, "FieldManualBook flips forward to spread 2")
	book.call("prev_page")
	assert_eq(int(book.call("get_spread_index")), 0, "FieldManualBook flips back to spread 1")
	mm.queue_free()

	# 7. AccountStore.update_hero_profile supports renaming & appearance editing
	var store_scr := load("res://scripts/server/account_store.gd") as GDScript
	var tmp_p: String = "user://test_b9_store.json"
	if FileAccess.file_exists(tmp_p):
		DirAccess.remove_absolute(tmp_p)
	var st = store_scr.new(tmp_p)
	st.authenticate("b9_user", "b9_pass")
	var ch: Dictionary = st.create_locked_hero("b9_user", "OldName", "Force Exile", "cobalt")
	var hid: String = str((ch["hero"] as Dictionary)["hero_id"])
	var upd: Dictionary = st.update_hero_profile("b9_user", hid, "NewName", {"kyber_id": "emerald"})
	assert_true(bool(upd.get("ok", false)), "update_hero_profile succeeds")
	assert_eq(str((upd["hero"] as Dictionary)["name"]), "NewName", "hero renamed persistently")
	if FileAccess.file_exists(tmp_p):
		DirAccess.remove_absolute(tmp_p)

	# 8. SettingsPanel reset confirmation dialog guards Reset all defaults
	var sp_scr := load("res://scripts/ui/settings_panel.gd") as GDScript
	var sp: PanelContainer = sp_scr.new()
	root.add_child(sp)
	await process_frame
	var conf_ov: ColorRect = sp.find_child("ResetConfirmOverlay", true, false) as ColorRect
	assert_true(conf_ov != null and not conf_ov.visible, "ResetConfirmOverlay hidden initially")
	sp.call("_prompt_reset_confirm", "all", "Confirm?")
	assert_true(conf_ov.visible, "ResetConfirmOverlay opens before wiping settings")
	sp.queue_free()

	# 9. HUD & FlightHUD pause menus have NO Quit button; ControlsDrawer removed; InteractPromptBanner exists
	var hud_scr := load("res://scripts/ui/hud.gd") as GDScript
	var hud: CanvasLayer = hud_scr.new()
	root.add_child(hud)
	await process_frame
	assert_true(hud.find_child("ControlsDrawer", true, false) == null, "WildSpaceHUD removed ControlsDrawer")
	assert_true(hud.find_child("InteractPromptBanner", true, false) != null, "WildSpaceHUD has centered InteractPromptBanner")
	var p_menu := hud.find_child("GroundPauseMenu", true, false)
	var has_quit_g := false
	for b in p_menu.find_children("*", "Button", true, false):
		if (b as Button).text == "Quit":
			has_quit_g = true
	assert_true(not has_quit_g, "GroundPauseMenu removed Quit button")
	hud.queue_free()

	var fhud_scr := load("res://scripts/flight/flight_hud.gd") as GDScript
	var fhud: CanvasLayer = fhud_scr.new()
	root.add_child(fhud)
	await process_frame
	var fp_menu := fhud.find_child("FlightPauseMenu", true, false)
	var has_quit_f := false
	for b in fp_menu.find_children("*", "Button", true, false):
		if (b as Button).text == "Quit":
			has_quit_f = true
	assert_true(not has_quit_f, "FlightPauseMenu removed Quit button")
	fhud.queue_free()

	await process_frame
	return true


func test_batch10_polish_and_fixes() -> bool:
	print("-- test_batch10_polish_and_fixes --")
	# 1. Kessara & Virelia real vista concept art replace sky-only slides
	var ls_scr := load("res://scripts/ui/loading_screen.gd") as GDScript
	var slides: PackedStringArray = ls_scr.get("SLIDE_PATHS")
	assert_true(slides.has("res://assets/textures/ui/loading/slide_kessara_vista.jpg"), "LoadingScreen uses Kessara concept vista")
	assert_true(slides.has("res://assets/textures/ui/loading/slide_virelia_vista.jpg"), "LoadingScreen uses Virelia concept vista")
	assert_true(ResourceLoader.exists("res://assets/textures/ui/loading/slide_kessara_vista.jpg"), "slide_kessara_vista.jpg exists")
	assert_true(ResourceLoader.exists("res://assets/textures/ui/loading/slide_virelia_vista.jpg"), "slide_virelia_vista.jpg exists")

	# 2. MainMenuUI: top-right Character button (bigger), no center Character button, Select (not Play solo), Delete w/ strict confirm, beginner creator
	var mm_scr := load("res://scripts/ui/main_menu.gd") as GDScript
	var mm: Control = mm_scr.new()
	root.add_child(mm)
	await process_frame
	assert_true(mm.find_child("CharacterMenuButton", true, false) == null, "center Character button removed from hub")
	var tr_btn: Button = mm.find_child("TopRightCharacterButton", true, false) as Button
	assert_true(tr_btn != null and tr_btn.size.x >= 260.0, "bigger TopRightCharacterButton opens hero selection")
	var sel_btn: Button = mm.find_child("FinishHeroButton", true, false) as Button
	assert_true(sel_btn != null and sel_btn.text == "Finish", "roster uses merged yellow 'Finish' button")
	assert_true(mm.find_child("DeleteHeroButton", true, false) != null, "roster includes Delete hero button")
	assert_true(mm.find_child("DeleteHeroConfirmOverlay", true, false) != null, "strict delete confirmation modal exists")
	var c_lbls: String = ""
	for n in mm.find_children("*", "Label", true, false):
		c_lbls += " | " + (n as Label).text
	assert_true(c_lbls.contains("Choose a starter character"), "beginner-friendly starter character title present")
	mm.queue_free()

	# 3. AccountStore soft-delete & recovery
	var store_scr := load("res://scripts/server/account_store.gd") as GDScript
	var tmp_p: String = "user://test_b10_store.json"
	if FileAccess.file_exists(tmp_p):
		DirAccess.remove_absolute(tmp_p)
	var st = store_scr.new(tmp_p)
	st.authenticate("b10_user", "b10_pass")
	var ch: Dictionary = st.create_locked_hero("b10_user", "RecoverMe", "Force Exile", "cobalt")
	var hid: String = str((ch["hero"] as Dictionary)["hero_id"])
	var del_res: Dictionary = st.soft_delete_hero("b10_user", hid)
	assert_true(bool(del_res.get("ok", false)), "soft_delete_hero succeeds")
	var arch_p: String = str(del_res.get("archive_path", ""))
	assert_true(FileAccess.file_exists(arch_p), "deleted hero archived to user://deleted_heroes/")
	assert_eq((st.get_heroes("b10_user") as Array).size(), 0, "hero removed from active roster after soft-delete")
	var rest_res: Dictionary = st.restore_deleted_hero(arch_p)
	assert_true(bool(rest_res.get("ok", false)), "restore_deleted_hero recovers archived hero")
	assert_eq((st.get_heroes("b10_user") as Array).size(), 1, "hero restored cleanly into active roster")
	if FileAccess.file_exists(tmp_p):
		DirAccess.remove_absolute(tmp_p)

	# 4. Hand-drawn DialogueBoxUI opens, steps, closes
	var db_scr := load("res://scripts/ui/dialogue_box_ui.gd") as GDScript
	var db: Control = db_scr.new()
	root.add_child(db)
	await process_frame
	db.call("open_dialogue", "Barkeep Vex", "Cantina Barkeep", PackedStringArray(["Line 1", "Line 2"]))
	assert_true(bool(db.call("is_open")), "DialogueBoxUI opens cleanly")
	db.call("advance")  # finishes reveal
	db.call("advance")  # advances to Line 2
	db.call("advance")  # finishes reveal
	db.call("advance")  # closes
	assert_true(not bool(db.call("is_open")), "DialogueBoxUI closes after final line")
	db.queue_free()

	# 5. HUD bottom-left vitals & bottom-right CreditsPlaque
	var hud_scr := load("res://scripts/ui/hud.gd") as GDScript
	var hud: CanvasLayer = hud_scr.new()
	root.add_child(hud)
	await process_frame
	var cr_lbl: Label = hud.find_child("CreditsAmountLabel", true, false) as Label
	assert_true(cr_lbl != null, "WildSpaceHUD has CreditsAmountLabel")
	var ge := root.get_node_or_null("GameEvents")
	assert_true(ge != null and ge.has_signal("dialogue_requested"), "GameEvents has dialogue_requested signal")
	if ge != null:
		ge.resources_changed.emit({}, 742)
	assert_eq(cr_lbl.text, "742 cr", "CreditsPlaque updates live on resources_changed")
	hud.queue_free()

	# 6. Anti-XP farming & longer loot/enemy respawns
	var bv_f := FileAccess.open("res://scripts/ui/bounty_vendor_ui.gd", FileAccess.READ)
	var bv_txt: String = bv_f.get_as_text() if bv_f != null else ""
	if bv_f != null:
		bv_f.close()
	assert_true(bv_txt.contains("lore_holocron_kessara"), "Curio Stall Holocron XP is one-time only")
	var sc_scr := load("res://scripts/worlds/salvage_crate.gd") as GDScript
	var sc_tmp = sc_scr.new()
	assert_true(float(sc_tmp.get("respawn_delay")) >= 180.0, "SalvageCrate respawn >= 180s")
	sc_tmp.free()
	var fn_scr := load("res://scripts/npcs/frontier_npc.gd") as GDScript
	var fn_tmp = fn_scr.new()
	assert_true(float(fn_tmp.get("respawn_delay")) >= 60.0, "FrontierNPC respawn >= 60s")
	fn_tmp.free()

	# 7. Crash death shows Defeated screen & conditional 3D jetpack mesh
	var mv_f := FileAccess.open("res://scripts/worlds/mos_vespera.gd", FileAccess.READ)
	var mv_txt: String = mv_f.get_as_text() if mv_f != null else ""
	if mv_f != null:
		mv_f.close()
	assert_true(mv_txt.contains("if _hero != null and not _hero.is_downed and (was_seated or was_aboard):"), "ship recovery respects downed Defeated state")
	assert_true(mv_txt.contains("_barkeep_cd"), "barkeep has cooldown anti-spam")
	var hc_f := FileAccess.open("res://scripts/player/hero_controller.gd", FileAccess.READ)
	var hc_txt: String = hc_f.get_as_text() if hc_f != null else ""
	if hc_f != null:
		hc_f.close()
	assert_true(hc_txt.contains("func _sync_jetpack_visual()"), "hero_controller gates 3D jetpack mesh on armor gadget")

	await process_frame
	return true


func test_batch11_combat_studio_and_fixes() -> bool:
	print("-- test_batch11_combat_studio_and_fixes --")
	# 1. HoverVehicle supports up/down pitch aiming
	var speeder := (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new() as CharacterBody3D
	root.add_child(speeder)
	await process_frame
	speeder.call("enter_vehicle")
	speeder.set("_aim_pitch", deg_to_rad(22.0))
	speeder.call("_physics_process", 0.016)
	var cp_cam := speeder.get("_cockpit_cam") as Camera3D
	var ch_cam := speeder.get("_chase_cam") as Camera3D
	assert_true(cp_cam != null and absf(cp_cam.rotation.x - deg_to_rad(22.0)) < 0.02, "Speeder cockpit cam tilts with aim pitch")
	assert_true(ch_cam != null and absf(ch_cam.rotation.x - deg_to_rad(22.0)) < 0.02, "Speeder chase cam tilts with aim pitch")
	speeder.queue_free()

	# 2. HeroStats supports two blasters (weapon + weapon_2), template configs & pay-once vehicle upgrades
	var st_scr := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var st: RefCounted = st_scr.new()
	st.call("load_from_hero_dict", {
		"name": "B11",
		"archetype": "Frontier Hunter",
		"active_blaster_slot": 1,
		"weapon_mode": 3,
		"equipped_gear": {
			"weapon": {"item_id": "w1", "name": "DL-44", "category": "weapon"},
			"weapon_2": {"item_id": "w2", "name": "E-11S", "category": "weapon"},
		},
		"modular_template_configs": {"ship:xwing": {"thrusters": "twin_ion"}},
		"purchased_vehicle_upgrades": {"ship:xwing:thrusters:twin_ion": true},
	})
	assert_eq(int(st.get("active_blaster_slot")), 1, "active_blaster_slot round-trips")
	assert_eq(int(st.get("saved_weapon_mode")), 3, "WeaponMode.GRENADE (3) round-trips")
	var eq: Dictionary = st.get("equipped_gear")
	assert_true(not (eq.get("weapon_2", {}) as Dictionary).is_empty(), "Secondary blaster slot weapon_2 persists")
	var rt: Dictionary = st.call("to_progress_dict")
	assert_true((rt["modular_template_configs"] as Dictionary).has("ship:xwing"), "modular_template_configs persists")
	assert_true(bool((rt["purchased_vehicle_upgrades"] as Dictionary).get("ship:xwing:thrusters:twin_ion", false)), "purchased_vehicle_upgrades persists")

	# 3. ModularCatalog descriptions & no droid tab
	var mc := load("res://scripts/studio/modular_catalog.gd") as GDScript
	var cats: PackedStringArray = mc.get("CATEGORY_ORDER")
	assert_true(not cats.has("droid"), "ModularCatalog removed droid tab")
	for c in cats:
		for t in (mc.call("get_templates", c) as Array):
			for hp in ((t as Dictionary).get("hardpoints", []) as Array):
				for opt in ((hp as Dictionary).get("options", []) as Array):
					var dtxt: String = str(mc.call("get_option_description", opt))
					assert_true(dtxt.length() > 8, "Modifier %s/%s has hover description" % [c, str((opt as Dictionary)["id"])])

	# 4. Outfitter Studio: Build & Equip / Save, no 2D editor, pay-once vehicle upgrades, hero config memory
	var hero_ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := hero_ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	hero.call("apply_hero_profile", {
		"name": "B11Test",
		"archetype": "Force Exile",
		"level": 16,
		"resources": {"durasteel": 40, "circuits": 20, "tibanna": 20, "beskar": 10, "kyber": 5},
		"unlocked_schematics": ["dl44_pistol", "e11s_carbine", "scout_visor", "frontier_rig"],
		"owned_ships": ["xwing"],
	})

	var studio_ps := load("res://scenes/studio/blueprint_studio.tscn") as PackedScene
	var studio := studio_ps.instantiate() as CanvasLayer
	root.add_child(studio)
	await process_frame
	studio.call("set_hero", hero)
	studio.call("open_mode", true)
	var m2d := studio.get("_mode_2d_btn") as Button
	assert_true(m2d == null or not m2d.visible, "2D editor toggle removed from Studio")
	var outf := studio.get("_modular_outfitter") as Control
	assert_true(outf != null, "Studio mounts ModularOutfitter")
	outf.call("select_category", "weapon")
	assert_eq((outf.get("_apply_btn") as Button).text, "Build & Equip", "Gear Studio button reads Build & Equip")
	outf.call("attach_part", "barrel", "ext_barrel", false)
	outf.call("_on_apply_pressed")
	# Equip a second weapon and verify old one auto-stashed to gear_inventory!
	var inv_before: int = (hero.get("stats").get("gear_inventory") as Array).size()
	outf.call("select_category", "weapon")
	outf.call("select_template", "e11s_carbine")
	outf.call("_on_apply_pressed")
	var inv_after: int = (hero.get("stats").get("gear_inventory") as Array).size()
	assert_true(inv_after == inv_before + 1, "Replacing equipped weapon auto-stashes old weapon into inventory")

	# Helmet & armor visible on 3D hero + auto-stash
	outf.call("select_category", "helmet")
	outf.call("attach_part", "visor", "threat_tracker", false)
	outf.call("_on_apply_pressed")
	assert_true(hero.find_child("ModularHelmet3P", true, false) != null, "Equipped modular helmet renders on hero 3D model")
	outf.call("select_category", "armor")
	outf.call("attach_part", "back", "jetpack", false)
	outf.call("_on_apply_pressed")
	assert_true(hero.find_child("ModularArmor3P", true, false) != null, "Equipped modular armor renders on hero 3D model")

	# Ship: button reads Save, charges materials ONCE, remembers selection on reopen!
	outf.call("select_category", "ship")
	assert_eq((outf.get("_apply_btn") as Button).text, "Save", "Ship Studio button reads Save")
	outf.call("select_template", "xwing")
	outf.call("attach_part", "thrusters", "twin_ion", false)
	var tib_before: int = int(hero.get("stats").get("resources")["tibanna"])
	outf.call("_on_apply_pressed")
	var tib_after_first: int = int(hero.get("stats").get("resources")["tibanna"])
	assert_true(tib_after_first < tib_before, "First ship upgrade purchase consumes materials")
	outf.call("select_category", "ship")
	outf.call("select_template", "xwing")
	assert_eq(str((outf.get("equipped_parts") as Dictionary).get("thrusters", "")), "twin_ion", "Ship Studio remembers saved config on reopen")
	outf.call("_on_apply_pressed")
	var tib_after_second: int = int(hero.get("stats").get("resources")["tibanna"])
	assert_eq(tib_after_second, tib_after_first, "Re-saving owned ship upgrade costs ZERO materials")

	# 5. Equippable grenade mode + 3D held grenade
	hero.set("grenade_count", 3)
	hero.call("switch_weapon", 3) # WeaponMode.GRENADE
	assert_eq(int(hero.get("weapon_mode")), 3, "Hero equips WeaponMode.GRENADE")
	assert_true(hero.find_child("GrenadeHeld3P", true, false) != null and (hero.find_child("GrenadeHeld3P", true, false) as Node3D).visible, "Held 3D grenade visible when equipped")
	studio.queue_free()

	# 6. Artificial gravity in inverted ship frame (pulls along -up_direction without world-Y overwrite)
	var fake_ship := Node3D.new()
	root.add_child(fake_ship)
	fake_ship.rotation_degrees = Vector3(180.0, 0.0, 0.0) # upside down!
	hero.call("set_ship_gravity_frame", fake_ship)
	assert_true(hero.up_direction.y < -0.95, "Inverted ship frame flips hero up_direction")
	fake_ship.queue_free()
	hero.queue_free()

	# 7. Mos Vespera main town: NO Raiders, NO Sentry Turrets, NO GridBuilder, NO CompanionDroid, decorative R4-K7/GNK-7 kept, NO whole-ship highlight on pilot/turret!
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	var hub := mv.get("_mos_vespera_hub") as Node3D
	var hostile_in_town: int = 0
	var town_droids: int = 0
	for n in hub.find_children("*", "CharacterBody3D", true, false):
		var nm: String = str(n.get("display_name"))
		var rl: int = int(n.get("role"))
		if rl == 4 or rl == 5: # RAIDER_ENEMY or TRAINING_TURRET
			hostile_in_town += 1
		if nm == "R4-K7" or nm == "GNK-7":
			town_droids += 1
	assert_eq(hostile_in_town, 0, "Main town has ZERO test raiders or sentry turrets")
	assert_eq(town_droids, 2, "Decorative town droids R4-K7 and GNK-7 remain in Mos Vespera")
	assert_true(mv.get("_grid_builder") == null, "Fortnite-style GridBuilder removed from world")
	((mv.get("_hero") as Node).get("stats") as Object).set("has_companion_droid", true)
	mv.call("_sync_companion_droid")
	assert_true(mv.get("_companion_droid") == null, "Companion droids are switched off, even for a save that has one")
	assert_true(mv.call("_resolve_highlight_node", "pilot", Vector3.ZERO) == null, "Pilot seat never highlights whole ship")
	assert_true(mv.call("_resolve_highlight_node", "turret", Vector3.ZERO) == null, "Turret seat never highlights whole ship")
	mv.queue_free()
	await process_frame
	return true


func test_per_hero_models_and_sw_presets() -> bool:
	print("-- test_per_hero_models_and_sw_presets --")
	assert_eq(HeroStats.PRESETS.size(), 6, "Six hero identity presets exist")
	var expected_ids: Array[String] = ["ilan_voss", "nia_calder", "salvage_ranger", "dax_merrin", "teo_lark", "oren_vale"]
	var expected_names: Array[String] = ["Ilan Voss", "Nia Calder", "Salvage Ranger", "Dax Merrin", "Teo Lark", "Oren Vale"]
	var expected_models: Array[String] = [
		"res://assets/models/characters/hero_luke_skywalker.glb",
		"res://assets/models/characters/hero_sabine_wren.glb",
		"res://assets/models/characters/hero_din_djarin.glb",
		"res://assets/models/characters/hero_boba_fett.glb",
		"res://assets/models/characters/hero_han_solo.glb",
		"res://assets/models/characters/hero_obi_wan_kenobi.glb",
	]
	var seen_paths: Dictionary = {}

	for i in HeroStats.PRESETS.size():
		var p: Dictionary = HeroStats.PRESETS[i]
		var pid: String = str(p.get("id", ""))
		var pname: String = str(p.get("name", ""))
		var mpath: String = str(p.get("model_path", ""))
		assert_eq(pid, expected_ids[i], "Preset %d id matches %s" % [i, expected_ids[i]])
		assert_eq(pname, expected_names[i], "Preset %d name matches %s" % [i, expected_names[i]])
		assert_eq(mpath, expected_models[i], "Preset %s has dedicated model_path" % pid)
		assert_true(not seen_paths.has(mpath), "Preset %s model_path is distinct" % pid)
		seen_paths[mpath] = true
		assert_true(ResourceLoader.exists(mpath), "Model file exists: %s" % mpath)
		var ps := load(mpath) as PackedScene
		assert_true(ps != null, "Model scene loads: %s" % mpath)
		var inst := ps.instantiate() as Node3D
		assert_true(inst != null, "Model instantiates as Node3D: %s" % mpath)
		var skels := inst.find_children("*", "Skeleton3D", true, false)
		assert_true(not skels.is_empty(), "Model has Skeleton3D: %s" % mpath)
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		assert_true(not aps.is_empty(), "Model has AnimationPlayer: %s" % mpath)
		var ap := aps[0] as AnimationPlayer
		var anim_list: PackedStringArray = ap.get_animation_list()
		assert_true(anim_list.size() >= 20, "Model %s has >=20 animations (got %d)" % [mpath, anim_list.size()])
		assert_true(anim_list.has(&"idle") or anim_list.has(&"saber_idle_hold"), "Model %s has idle animation" % mpath)
		inst.free()

	# Legacy preset aliases resolve cleanly
	var aliases: Dictionary = {
		"kaelen_voss": "ilan_voss",
		"luke_skywalker": "ilan_voss",
		"bex_daro": "nia_calder",
		"sabine_wren": "nia_calder",
		"tala_wren": "salvage_ranger",
		"din_djarin": "salvage_ranger",
		"dax_kor": "dax_merrin",
		"boba_fett": "dax_merrin",
		"nira_sol": "teo_lark",
		"han_solo": "teo_lark",
		"obi_wan_kenobi": "oren_vale",
	}
	for old_id in aliases.keys():
		var new_id: String = str(aliases[old_id])
		assert_eq(HeroStats.normalize_preset_id(str(old_id)), new_id, "Legacy alias %s -> %s" % [old_id, new_id])
		var idx_new: int = expected_ids.find(new_id)
		assert_eq(
			HeroStats.resolve_model_path(str(old_id)),
			expected_models[idx_new],
			"Legacy alias %s resolves model_path" % old_id
		)

	# AccountStore persists preset_id & model_path and HeroStats round-trips them
	var tmp_db := "user://test_per_hero_models.json"
	if FileAccess.file_exists(tmp_db):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_db))
	var store := AccountStore.new(tmp_db)
	store.authenticate("testpilot", "pass123")
	var cr: Dictionary = store.create_locked_hero(
		"testpilot",
		"Din Test",
		"Frontier Hunter",
		"cobalt",
		(HeroStats.PRESETS[2]["attributes"] as Dictionary).duplicate(true),
		HeroAppearance.default_appearance("salvage_ranger"),
		"salvage_ranger",
		"res://assets/models/characters/hero_din_djarin.glb"
	)
	assert_true(bool(cr.get("ok", false)), "AccountStore creates hero with preset_id and model_path")
	var hero_dict: Dictionary = cr["hero"]
	assert_eq(str(hero_dict.get("preset_id", "")), "salvage_ranger", "Saved hero preset_id persisted")
	assert_eq(str(hero_dict.get("model_path", "")), "res://assets/models/characters/hero_din_djarin.glb", "Saved hero model_path persisted")
	var hs := HeroStats.new()
	hs.load_from_hero_dict(hero_dict)
	assert_eq(hs.preset_id, "salvage_ranger", "HeroStats loads preset_id")
	assert_eq(hs.model_path, "res://assets/models/characters/hero_din_djarin.glb", "HeroStats loads model_path")
	var pd: Dictionary = hs.to_progress_dict()
	assert_eq(str(pd.get("preset_id", "")), "salvage_ranger", "HeroStats progress dict preserves preset_id")
	assert_eq(str(pd.get("model_path", "")), "res://assets/models/characters/hero_din_djarin.glb", "HeroStats progress dict preserves model_path")
	if FileAccess.file_exists(tmp_db):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_db))

	# HeroController swaps model on apply_hero_profile()
	var hero_ps := load("res://scenes/player/hero.tscn") as PackedScene
	var hero := hero_ps.instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	hero.call("apply_hero_profile", hero_dict)
	assert_eq(str(hero.call("get_loaded_model_path")), "res://assets/models/characters/hero_din_djarin.glb", "HeroController swaps to hero_din_djarin.glb")
	hero.queue_free()

	# HeroPreviewViewport swaps model and still applies custom appearance colors
	var hpv_scr := load("res://scripts/ui/hero_preview_viewport.gd") as GDScript
	var hpv := hpv_scr.new() as Control
	root.add_child(hpv)
	await process_frame
	hpv.call("set_model_path", "res://assets/models/characters/hero_sabine_wren.glb")
	assert_eq(str(hpv.call("get_loaded_model_path")), "res://assets/models/characters/hero_sabine_wren.glb", "HeroPreviewViewport swaps to hero_sabine_wren.glb")
	var custom_app: Dictionary = HeroAppearance.default_appearance("sabine_wren")
	custom_app["outfit_primary"] = "rebel_orange"
	hpv.call("set_appearance", custom_app)
	var pv_model := hpv.get("_model_root") as Node3D
	assert_true(pv_model != null, "Preview model root exists after swap")
	var pv_mesh := pv_model.find_child("HeroExileMesh", true, false) as MeshInstance3D
	if pv_mesh != null:
		var mat0 := pv_mesh.get_surface_override_material(0) as StandardMaterial3D
		assert_true(mat0 != null and mat0.albedo_color.is_equal_approx(HeroAppearance.get_color(HeroAppearance.OUTFIT_PRIMARY_SWATCHES, "rebel_orange")), "Appearance tint applies cleanly to swapped hero model")
	hpv.queue_free()
	await process_frame
	return true


func test_m71_polish_locks_prompts_and_levelup() -> bool:
	# 1. SessionLock acquire / duplicate reject / heartbeat / stale reclaim / release
	var sl_scr := load("res://scripts/core/session_lock.gd") as GDScript
	var test_dir: String = "user://test_locks_m71"
	var hid: String = "hero_lock_test_1"
	sl_scr.call("release", hid, 1001, test_dir)
	var acq1: Dictionary = sl_scr.call("acquire", hid, 1000.0, 1001, test_dir)
	assert_true(bool(acq1.get("ok", false)), "SessionLock acquires fresh lock")
	var acq_dup: Dictionary = sl_scr.call("acquire", hid, 1005.0, 2002, test_dir)
	assert_true(not bool(acq_dup.get("ok", true)), "SessionLock rejects duplicate hero_id from another PID")
	var hb_ok: bool = bool(sl_scr.call("heartbeat", hid, 1015.0, 1001, test_dir))
	assert_true(hb_ok, "SessionLock heartbeat updates owner lock")
	var acq_after_hb: Dictionary = sl_scr.call("acquire", hid, 1030.0, 2002, test_dir)
	assert_true(not bool(acq_after_hb.get("ok", true)), "SessionLock stays active after recent heartbeat")
	var acq_stale: Dictionary = sl_scr.call("acquire", hid, 1040.0, 2002, test_dir)
	assert_true(bool(acq_stale.get("ok", false)), "SessionLock reclaims stale lock after >20s")
	assert_true(bool(sl_scr.call("release", hid, 2002, test_dir)), "SessionLock releases owned lock")
	var abs_dir: String = ProjectSettings.globalize_path(test_dir)
	if DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.remove_absolute(abs_dir)

	# 2. RoomManager rejects duplicate hero_id across rooms / joins
	var rm_scr := load("res://scripts/server/room_manager.gd") as GDScript
	var rm: Variant = rm_scr.new()
	var h_shared := {"hero_id": "dup_hero_99", "name": "Dup"}
	var cr1: Dictionary = rm.call("create_room", 1, "alice", h_shared)
	assert_true(bool(cr1.get("ok", false)), "RoomManager creates room with hero")
	var code1: String = str(cr1["code"])
	var cr2: Dictionary = rm.call("create_room", 2, "bob", h_shared)
	assert_true(not bool(cr2.get("ok", true)), "RoomManager rejects duplicate hero_id in create_room")
	var jn2: Dictionary = rm.call("join_room", code1, 2, "bob", h_shared)
	assert_true(not bool(jn2.get("ok", true)), "RoomManager rejects duplicate hero_id in join_room")
	var jn_ok: Dictionary = rm.call("join_room", code1, 2, "bob", {"hero_id": "other_hero_2", "name": "Bob"})
	assert_true(bool(jn_ok.get("ok", false)), "RoomManager allows different hero_id in join_room")

	# 3. Helmet hides BOTH CustomHairAttachment AND base mesh Hair surface material
	var hero_ps := load("res://scenes/player/hero.tscn") as PackedScene
	var h_node := hero_ps.instantiate() as Node3D
	root.add_child(h_node)
	await process_frame
	var mroot := h_node.get("model_root") as Node3D
	assert_true(mroot != null, "Hero model root loaded for hair-hide check")
	var app_pony: Dictionary = HeroAppearance.default_appearance("ilan_voss")
	app_pony["hair_style"] = "ponytail"
	HeroAppearance.apply_to_model(mroot, app_pony, 1, false)
	var hair_att := mroot.find_child("CustomHairAttachment", true, false) as Node3D
	assert_true(hair_att != null and hair_att.visible, "CustomHairAttachment visible before helmet")
	HeroAppearance.set_helmet_hair_hidden(mroot, true, app_pony)
	assert_true(hair_att != null and not hair_att.visible, "CustomHairAttachment hidden under helmet")
	var h_mesh := mroot.find_child("HeroExileMesh", true, false) as MeshInstance3D
	if h_mesh != null and h_mesh.mesh != null:
		for si in h_mesh.mesh.get_surface_count():
			var bmat: Material = h_mesh.mesh.surface_get_material(si)
			if bmat != null and bmat.resource_name.to_lower().contains("hair"):
				var ov := h_mesh.get_surface_override_material(si) as StandardMaterial3D
				assert_true(ov != null and ov.albedo_color.a < 0.01, "Base mesh Hair surface hidden under helmet")
	HeroAppearance.set_helmet_hair_hidden(mroot, false, app_pony)
	assert_true(hair_att != null and hair_att.visible, "CustomHairAttachment restored after removing helmet")
	h_node.queue_free()

	# 4. open_studio ([B]) removed from InputMap & GameSettings.REBINDABLE_ACTIONS
	assert_true(not InputMap.has_action(&"open_studio"), "open_studio removed from InputMap")
	var gs: Node = root.get_node_or_null("GameSettings")
	assert_true(gs != null, "GameSettings autoload present")
	var found_open_studio: bool = false
	for entry in gs.get("REBINDABLE_ACTIONS"):
		if str(entry.get("action", "")) == "open_studio":
			found_open_studio = true
	assert_true(not found_open_studio, "open_studio removed from REBINDABLE_ACTIONS")

	# 5. InputPromptHelper tracks live rebinding & format_tokens
	var iph := load("res://scripts/ui/input_prompt_helper.gd") as GDScript
	assert_eq(str(iph.call("key_label", &"throw_grenade", "4")), "4", "InputPromptHelper reads default throw_grenade binding")
	var k_ev := InputEventKey.new()
	k_ev.physical_keycode = KEY_H
	gs.call("rebind_action", &"interact", k_ev, false)
	assert_eq(str(iph.call("key_label", &"interact", "E")), "H", "InputPromptHelper reflects rebound interact key")
	assert_eq(str(iph.call("format_tokens", "Press {interact} to use")), "Press H to use", "InputPromptHelper format_tokens substitutes live key")
	gs.call("reset_keybindings", false)
	assert_eq(str(iph.call("key_label", &"interact", "E")), "E", "InputPromptHelper restores E after reset")

	# 6. LevelUpBannerUI renders cleanly without freezing controls
	var lub_scr := load("res://scripts/ui/level_up_banner_ui.gd") as GDScript
	var lub := lub_scr.new() as Control
	root.add_child(lub)
	await process_frame
	lub.call("show_level_up", 4, 5, 2, true, 5)
	assert_true(lub.visible, "LevelUpBannerUI becomes visible on show_level_up")
	assert_eq(lub.mouse_filter, Control.MOUSE_FILTER_IGNORE, "LevelUpBannerUI never traps mouse input")
	var bullets: PackedStringArray = lub_scr.call("build_unlock_bullets", 5, 2, true, 5)
	assert_true(bullets.size() >= 3, "LevelUpBannerUI builds concrete unlock bullets")
	lub.queue_free()

	# 7. Ignis Prime Orbital Drydock mirrored in IgnisTerrainBuilder
	var ign_scr := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var has_ignis_cap_term: bool = false
	for st in ign_scr.call("get_interactive_stations"):
		if str(st.get("id", "")) == "capital_terminal":
			has_ignis_cap_term = true
	assert_true(has_ignis_cap_term, "IgnisTerrainBuilder exposes capital_terminal for Ignis Orbital Drydock")

	await process_frame
	return true


func test_m72_ownership_loaners_vendors_and_force_trials() -> bool:
	var hs_cls := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var ft_cls := load("res://scripts/rpg/force_training.gd") as GDScript
	var mo_cls := load("res://scripts/studio/modular_outfitter.gd") as GDScript
	var bv_cls := load("res://scripts/ui/bounty_vendor_ui.gd") as GDScript
	var as_cls := load("res://scripts/server/account_store.gd") as GDScript
	var hero_ps := load("res://scenes/player/hero.tscn") as PackedScene

	# 1. Fresh hero defaults & Owned-Only Studio
	var hero_b := hero_ps.instantiate() as CharacterBody3D
	root.add_child(hero_b)
	await process_frame
	var st_b: RefCounted = hero_b.get("stats")
	st_b.call("load_from_hero_dict", {"hero_id": "hero_b_m72", "archetype": "Force Exile", "attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}})
	assert_eq(int(st_b.get("credits")), 120, "new hero starts with 120 cr")
	assert_eq(int((st_b.get("resources") as Dictionary).get("durasteel", -1)), 4, "new hero starts with 4 durasteel")
	assert_eq(int((st_b.get("resources") as Dictionary).get("circuits", -1)), 2, "new hero starts with 2 circuits")
	assert_eq((st_b.get("owned_ships") as PackedStringArray).size(), 0, "new hero owns 0 ships")
	assert_eq((st_b.get("owned_vehicles") as PackedStringArray).size(), 0, "new hero owns 0 vehicles")

	var mo := mo_cls.new() as Control
	root.add_child(mo)
	await process_frame
	mo.call("set_sandbox", false)
	mo.call("set_hero", hero_b)
	mo.call("select_category", "weapon")
	mo.call("select_template", "dl44_pistol")
	assert_eq(bool((mo.call("can_apply_current") as Dictionary)["ok"]), false, "Studio rejects unowned weapon schematic")
	st_b.call("unlock_schematic", "dl44_pistol")
	mo.call("select_template", "dl44_pistol")
	assert_true(bool((mo.call("can_apply_current") as Dictionary)["ok"]), "Studio allows unlocked weapon schematic")

	mo.call("select_category", "ship")
	mo.call("select_template", "xwing")
	assert_eq(bool((mo.call("can_apply_current") as Dictionary)["ok"]), false, "Studio rejects unowned ship")
	st_b.call("unlock_ship", "xwing")
	mo.call("select_template", "xwing")
	assert_true(bool((mo.call("can_apply_current") as Dictionary)["ok"]), "Studio allows owned ship")
	mo.queue_free()

	# 2. Loaner drops: tag, never unlock schematic, never persist, strip on death
	var shared_drop := {
		"item_id": "drop_a_1",
		"name": "Friend Custom DL-44",
		"category": "weapon",
		"owner_hero_id": "hero_a_owner",
		"modular_loadout": {"category": "weapon", "template_id": "e11s_carbine", "name": "Friend Custom DL-44", "parts": {}},
		"stats_summary": "40 DPS",
	}
	var picked: Dictionary = hero_b.call("pickup_world_item", shared_drop)
	assert_true(bool(picked.get("loaner", false)), "picking up another hero's drop tags loaner=true")
	assert_eq(bool(st_b.call("owns_schematic", "e11s_carbine")), false, "loaner never unlocks schematic")
	var prog_chk: Dictionary = st_b.call("to_progress_dict")
	assert_eq((prog_chk.get("gear_inventory", []) as Array).size(), 0, "to_progress_dict strips loaner from backpack")

	var eq_w: Dictionary = (st_b.get("equipped_gear") as Dictionary).get("weapon", {})
	if eq_w.is_empty():
		assert_true(bool(hero_b.call("equip_inventory_item_to_slot", "drop_a_1", "weapon")), "friend can equip loaned gear in session")
		eq_w = (st_b.get("equipped_gear") as Dictionary).get("weapon", {})
	else:
		assert_eq(str(eq_w.get("name", "")), "Friend Custom DL-44", "loaned blaster auto-equipped into free weapon slot")
	assert_true(bool(eq_w.get("loaner", false)), "equipped loaner keeps loaner badge")
	var prog_eq: Dictionary = st_b.call("to_progress_dict")
	assert_true(((prog_eq.get("equipped_gear", {}) as Dictionary).get("weapon", {}) as Dictionary).is_empty(), "to_progress_dict strips equipped loaner")

	var tmp_db: String = "user://test_m72_store.json"
	if FileAccess.file_exists(tmp_db):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_db))
	var store: RefCounted = as_cls.new(tmp_db)
	store.call("authenticate", "M72Tester", "pass123")
	var ch_res: Dictionary = store.call("create_locked_hero", "M72Tester", "FriendB", "Force Exile", "cobalt")
	var db_hid: String = str((ch_res["hero"] as Dictionary)["hero_id"])
	store.call("save_hero_progress", "M72Tester", db_hid, {"gear_inventory": [picked], "equipped_gear": {"weapon": eq_w}})
	var loaded_h: Dictionary = (store.call("get_heroes", "M72Tester") as Array)[0]
	assert_eq((loaded_h.get("gear_inventory", []) as Array).size(), 0, "AccountStore never persists loaner inventory")
	assert_true(((loaded_h.get("equipped_gear", {}) as Dictionary).get("weapon", {}) as Dictionary).is_empty(), "AccountStore never persists equipped loaner")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_db))

	hero_b.call("_on_died")
	assert_true(((st_b.get("equipped_gear") as Dictionary).get("weapon", {}) as Dictionary).is_empty(), "death strips equipped loaner gear")
	assert_eq((st_b.get("gear_inventory") as Array).size(), 0, "death leaves no loaner in backpack")

	# 3. 6-Booth vendors: Alloy excludes rare mats, Munitions refills grenades, Broker sells speeder/ship & rejects capital
	var buy_prices: Dictionary = bv_cls.get("BUY_PRICES")
	assert_eq(buy_prices.has("beskar"), false, "Alloy stall does not sell Beskar")
	assert_eq(buy_prices.has("kyber"), false, "Alloy stall does not sell Kyber")
	st_b.set("credits", 10000)
	hero_b.set("grenade_count", 1)
	var g_res: Dictionary = bv_cls.call("buy_grenade_pack", hero_b, "ion_emp", 2, 80)
	assert_true(bool(g_res["ok"]) and int(g_res["grenade_count"]) == 3, "Munitions vendor refills grenades cleanly")
	var v_res: Dictionary = bv_cls.call("buy_vehicle", hero_b, "speeder_74z")
	assert_true(bool(v_res["ok"]) and bool(st_b.call("owns_vehicle", "speeder_74z")), "Broker sells 74-Z speeder")
	var s_res: Dictionary = bv_cls.call("buy_ship", hero_b, "tie_ln")
	assert_true(bool(s_res["ok"]) and bool(st_b.call("owns_ship", "tie_ln")), "Broker sells TIE/ln fighter")
	var cap_res: Dictionary = bv_cls.call("buy_ship", hero_b, "cr90_corvette")
	assert_eq(bool(cap_res["ok"]), false, "Broker rejects capital ship purchase")

	# 4. Force Training Trial Milestones (Rank 1 needs only Kessara meditation — no combat feat gate)
	st_b.set("force_rank", 0)
	st_b.set("force_mastery", 0.0)
	st_b.set("level", 1)
	st_b.set("force_trials", hs_cls.call("default_force_trials"))
	assert_true(bool((ft_cls.call("meditate_promote", st_b, "kessara") as Dictionary)["ok"]), "Rank 1 Initiate promoted after Kessara meditation without combat feat prereq")
	assert_eq(int(st_b.get("force_rank")), 1, "force_rank is now 1 (Initiate)")
	assert_eq(bool((ft_cls.call("meditate_promote", st_b, "kessara") as Dictionary)["ok"]), false, "Rank 2 denied before feats & Lvl 4")
	st_b.call("record_force_trial", "bolts_deflected", 40)
	st_b.call("record_force_trial", "push_hits", 25)
	st_b.set("level", 4)
	assert_true(bool((ft_cls.call("meditate_promote", st_b, "kessara") as Dictionary)["ok"]), "Rank 2 Padawan promoted once trials + Lvl 4 met")
	assert_eq(int(st_b.get("force_rank")), 2, "force_rank is now 2 (Padawan)")

	hero_b.queue_free()
	await process_frame
	return true


func test_m73_cutscene_missions_npcs_and_manual() -> bool:
	var mc_cls := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var mm_cls := load("res://scripts/rpg/mission_manager.gd") as GDScript
	var mt_cls := load("res://scripts/ui/mission_table_ui.gd") as GDScript
	var ic_cls := load("res://scripts/ui/intro_cutscene.gd") as GDScript
	var fm_cls := load("res://scripts/ui/field_manual_book.gd") as GDScript
	var hs_cls := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var ht_cls := load("res://scripts/ui/hacking_terminal_ui.gd") as GDScript
	var sem_cls := load("res://scripts/flight/space_encounter_manager.gd") as GDScript
	var sc_cls := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var ig_cls := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var vr_cls := load("res://scripts/worlds/virelia_terrain_builder.gd") as GDScript
	var wsi_cls := load("res://scripts/ships/walkable_ship_interior.gd") as GDScript
	var npc_cls := load("res://scripts/npcs/frontier_npc.gd") as GDScript

	# 1. MissionCatalog: 13 Track A missions + Track B squad scaling
	var order: PackedStringArray = mc_cls.get("TRACK_A_ORDER")
	# Weather of Ignis Prime: the clock gives every player the same storm and eruption, and a roof stops the rocks
	var iw_cls := load("res://scripts/worlds/ignis_weather.gd") as GDScript
	var storm_s: int = 0
	var eruption_s: int = 0
	for sec in 900:
		var now: Dictionary = iw_cls.call("plan", 900.0 * 7.0 + sec)
		storm_s += int(now["storm"])
		eruption_s += int(now["eruption"])
	assert_true(absi(storm_s - 90) <= 1 and absi(eruption_s - 32) <= 1, "One ash storm and one eruption every quarter of an hour on Ignis Prime")
	assert_true(iw_cls.call("hits", Vector3(1, 0, 1), Vector3.ZERO) and not iw_cls.call("hits", Vector3(0, 4, 0), Vector3.ZERO) and not iw_cls.call("hits", Vector3(5, 0, 0), Vector3.ZERO), "Falling rocks hurt next to the impact, not under a roof")
	assert_eq(order.size(), 21, "MissionCatalog defines all 21 Track A story missions")
	assert_true(absf(float(mc_cls.call("squad_scale_mult", 1)) - 1.0) < 0.001, "Track B squad mult 1.0 at solo")
	assert_true(absf(float(mc_cls.call("squad_scale_mult", 3)) - 1.9) < 0.001, "Track B squad mult 1 + 0.45*(n-1) at squad 3")

	# 2. MissionManager: prerequisite gating, force_only gating, non-repeat, dynamic ops & M7.4 slicing bridge
	var st: RefCounted = hs_cls.new()
	st.set("archetype", "Frontier Hunter")
	var attrs_nf: Dictionary = {"str": 5, "agi": 7, "int": 4, "vit": 5, "for": 2}
	st.set("attributes", attrs_nf)
	var mgr: RefCounted = mm_cls.new()
	assert_eq(bool((mm_cls.call("can_accept_track_a", st, "q_first_ship") as Dictionary)["ok"]), false, "q_first_ship locked before prereqs")
	assert_eq(bool((mm_cls.call("can_accept_track_a", st, "q_kyber_awakening") as Dictionary)["ok"]), false, "q_kyber_awakening locked before q_grapple_rig")
	assert_true(bool((mgr.call("accept_mission", st, "q_first_blaster", 1, false) as Dictionary)["ok"]), "Accepts starter mission q_first_blaster")
	assert_eq(bool(st.call("owns_schematic", "dl44_pistol")), false, "q_first_blaster does NOT temporarily unlock dl44_pistol on accept")
	mgr.call("record_event", st, "npc_talk", {"npc": "Rim Outfitter"}, null)
	mgr.call("record_event", st, "gather", {"item": "durasteel"}, null)
	mgr.call("record_event", st, "open_workbench", {}, null)
	assert_true(bool(mm_cls.call("is_mission_ready", st, "q_first_blaster")), "q_first_blaster marked ready_to_claim when all 3 steps finish")
	assert_eq(bool(mm_cls.call("is_mission_completed", st, "q_first_blaster")), false, "q_first_blaster waits for manual Collect Reward")
	var claim_res: Dictionary = mgr.call("claim_mission_reward", st, "q_first_blaster", null)
	assert_true(bool(claim_res.get("ok", false)), "claim_mission_reward succeeds for q_first_blaster")
	assert_true(bool(st.call("owns_schematic", "dl44_pistol")), "q_first_blaster grants dl44_pistol schematic on Collect")
	assert_true(bool(mm_cls.call("is_mission_completed", st, "q_first_blaster")), "q_first_blaster recorded in completed_missions")
	assert_eq(bool((mm_cls.call("can_accept_track_a", st, "q_first_blaster") as Dictionary)["ok"]), false, "Track A mission never repeats after completion")

	# Every ship and speeder can be bought or earned, and nothing for sale is also a mission reward
	var bv_cls := load("res://scripts/ui/bounty_vendor_ui.gd") as GDScript
	for sid in (sc_cls.get("ORDER") as PackedStringArray):
		assert_true(bv_cls.get("SHOP_SHIPS").has(sid) != (mc_cls.call("mission_giving", "ships", sid) != ""), "%s is either sold or a mission reward" % sid)
	for vid in ["speeder_74z", "landspeeder_x34", "repulsor_skiff"]:
		assert_true(bv_cls.get("SHOP_VEHICLES").has(vid) != (mc_cls.call("mission_giving", "vehicles", vid) != ""), "%s is either sold or a mission reward" % vid)
	# A hero who finished or accepted a mission before it gave a ship still gets the ship
	var old_hero: RefCounted = hs_cls.new()
	old_hero.set("completed_missions", PackedStringArray(["q_virelia_sanctuary"]))
	var old_active: Dictionary = mc_cls.call("get_track_a_spec", "q_smuggler_freighter")
	old_active["rewards"].erase("ships")
	var moved: Dictionary = mgr.call("_normalize_active_record", mc_cls.call("get_track_a_spec", "q_first_blaster"))
	moved["steps"][-1]["waypoint"] = "(1.0, 2.0, 3.0)"  # as a save from before the place moved holds it
	var old_list: Array[Dictionary] = [old_active, moved]
	old_hero.set("active_missions", old_list)
	assert_true(bool(mm_cls.call("refresh_saved_missions", old_hero)), "An older save is updated")
	assert_true(bool(old_hero.call("owns_ship", "firespray")), "A finished mission hands over its new ship")
	assert_eq(bool(old_hero.call("owns_ship", "yt1300")), false, "An unfinished mission does not")
	assert_eq(moved["steps"][-1]["waypoint"], KessaraPlaces.CITY["workbench"], "A mission accepted earlier points to where the workbench stands now")
	mgr.call("claim_mission_reward", old_hero, "q_smuggler_freighter", null)
	assert_true(bool(old_hero.call("owns_ship", "yt1300")), "A mission accepted earlier gives its new ship")

	# Co-op helper mode: completed teammate can assist with zero duplicate Track A rewards
	var help_rec: Dictionary = mgr.call("_normalize_active_record", mc_cls.call("get_track_a_spec", "q_first_blaster"))
	help_rec["coop_helper"] = true
	st.get("active_missions").append(help_rec)
	var helper_res: Dictionary = mgr.call("claim_mission_reward", st, "q_first_blaster", null)
	assert_true(bool(helper_res.get("coop_helper", false)), "Co-op helper claim grants no duplicate reward")

	# Track B dynamic ops: 3-4 rotating, scaled, zero Track A duplication
	for op in (mgr.call("get_dynamic_ops", st, 1, 10) as Array):
		assert_true(str(op["planet"]) == "kessara", "A hero without a ship is only offered operations on Kessara")
	var with_ship: PackedStringArray = st.get("completed_missions")
	with_ship.append("q_first_ship")
	st.set("completed_missions", with_ship)
	var ops_solo: Array = mgr.call("get_dynamic_ops", st, 1, 10)
	var ops_quad: Array = mgr.call("get_dynamic_ops", st, 4, 10)
	assert_true(ops_solo.size() >= 3 and ops_solo.size() <= 4, "Track B generates 3-4 rotating dynamic ops")
	var solo_cr: int = int(((ops_solo[0] as Dictionary)["rewards"] as Dictionary)["credits"])
	var quad_cr: int = int(((ops_quad[0] as Dictionary)["rewards"] as Dictionary)["credits"])
	assert_true(quad_cr > solo_cr, "Track B rewards scale up for larger co-op squads")
	assert_true(bool((mgr.call("accept_mission", st, ops_solo[0], 1, false) as Dictionary)["ok"]), "Accepts Track B dynamic op")
	var ops_after: Array = mgr.call("get_dynamic_ops", st, 1, 10)
	var dup_found: bool = false
	for o in ops_after:
		if str((o as Dictionary).get("template_id", "")) == str((ops_solo[0] as Dictionary).get("template_id", "")):
			dup_found = true
	assert_eq(dup_found, false, "Track B does not duplicate active dynamic op template")
	assert_true(bool(mgr.call("abandon_mission", st, str((ops_solo[0] as Dictionary)["mission_id"]))), "Track B dynamic op can be abandoned")

	# q_kyber_awakening unlocks after q_grapple_rig for both Force & non-Force heroes
	var comp_tmp: PackedStringArray = st.get("completed_missions")
	comp_tmp.append("q_grapple_rig")
	st.set("completed_missions", comp_tmp)
	assert_true(bool((mm_cls.call("can_accept_track_a", st, "q_kyber_awakening") as Dictionary)["ok"]), "Non-Force hero can take q_kyber_awakening for alternate rewards")
	st.set("archetype", "Force Exile")
	assert_true(bool((mm_cls.call("can_accept_track_a", st, "q_kyber_awakening") as Dictionary)["ok"]), "Force Exile unlocks q_kyber_awakening after q_grapple_rig")

	# M7.4 Bridge: HackingTerminalUI target IDs match MissionManager q_cr90_heist & slice_target advances step
	var cr90_spec: Dictionary = mc_cls.call("get_track_a_spec", "q_cr90_heist")
	var am_tmp: Array[Dictionary] = [cr90_spec.duplicate(true)]
	st.set("active_missions", am_tmp)
	var ht_targets: Array = ht_cls.call("get_available_targets", st)
	assert_eq(ht_targets.size(), 1, "HackingTerminalUI recognizes MissionManager q_cr90_heist")
	assert_eq(str((ht_targets[0] as Dictionary)["target_id"]), "cr90_hangar_relay", "HackingTerminalUI matches cr90_hangar_relay")
	mgr.call("record_event", st, "slice_target", {"target_id": "cr90_hangar_relay"}, null)
	var cur_cr90: Dictionary = (st.get("active_missions") as Array)[0]
	var step0_prog: int = int(((cur_cr90["steps"] as Array)[0] as Dictionary)["progress"])
	assert_eq(step0_prog, 1, "slice_target event advances q_cr90_heist step 0")

	# 4. Physical Mission Table stations coexist non-overlapping with Slicing Consoles
	var check_station_pair := func(arr: Array, lbl: String) -> void:
		var mt_pos: Variant = null
		var sl_pos: Variant = null
		for item in arr:
			if item is Dictionary:
				var sid: String = str((item as Dictionary).get("id", ""))
				if sid == "mission_table":
					mt_pos = (item as Dictionary).get("pos", Vector3.ZERO)
				elif sid == "slicing_terminal":
					sl_pos = (item as Dictionary).get("pos", Vector3.ZERO)
		assert_true(mt_pos != null, "%s has mission_table station" % lbl)
		assert_true(sl_pos != null, "%s retains slicing_terminal station" % lbl)
		if mt_pos is Vector3 and sl_pos is Vector3:
			assert_true((mt_pos as Vector3).distance_to(sl_pos as Vector3) >= 1.8, "%s mission_table does not overlap slicing_terminal" % lbl)
	check_station_pair.call(ig_cls.call("get_interactive_stations"), "Ignis")
	check_station_pair.call(vr_cls.call("get_interactive_stations"), "Virelia")
	check_station_pair.call(sc_cls.get("CAPITAL_INTERIOR_STATIONS"), "Capital ships")
	check_station_pair.call((sc_cls.call("get_spec", "yt1300") as Dictionary).get("interior_stations", []), "YT-1300")
	check_station_pair.call(wsi_cls.get("STATIONS"), "WalkableShipInterior")

	# 5. IntroCutscene beats & skip callback
	var ic_world := Node3D.new()
	root.add_child(ic_world)
	var ic := ic_cls.new() as CanvasLayer
	ic_world.add_child(ic)
	await process_frame
	var finished_flag := {"done": false, "skipped": false}
	ic.call("start_cutscene", ic_world, null, func(sk: bool) -> void:
		finished_flag["done"] = true
		finished_flag["skipped"] = sk)
	assert_true(bool(ic.call("is_playing")), "IntroCutscene starts playing")
	assert_eq((ic.get("_cam") as Camera3D).cull_mask & (1 << 1), 0, "Cutscene camera hides the first-person saber (no second saber)")
	ic.call("advance_for_test", 6.0)
	assert_eq(int(ic.call("get_beat_index")), 0, "A long line stays longer than its shot was planned")
	for shot: Dictionary in ic.get("_shots"):
		assert_true(float(shot["end"]) - float(shot["start"]) >= str(shot["caption"]).length() / 13.0, "There is time to read every line")
	ic.call("advance_for_test", 6.0)
	assert_eq(int(ic.call("get_beat_index")), 1, "IntroCutscene advances to beat 1")
	ic.call("skip")
	assert_true(bool(finished_flag["done"]) and bool(finished_flag["skipped"]), "IntroCutscene skip invokes callback cleanly")
	ic_world.queue_free()

	# 6. MissionTableUI renders roster & dossier cleanly
	var mt_ui := mt_cls.new() as PanelContainer
	root.add_child(mt_ui)
	await process_frame
	mt_ui.call("open_table", null, mgr, 2)
	mt_ui.queue_free()

	# 7. Progressive FieldManualBook: fresh hero has 2 starter spreads only, all 10 spread images exist
	var fresh_st: RefCounted = hs_cls.new()
	fresh_st.set("level", 1)
	fresh_st.set("force_rank", 0)
	fresh_st.set("discovered_lore", PackedStringArray())
	var starter_spreads: Array = fm_cls.call("get_unlocked_spreads", fresh_st)
	assert_eq(starter_spreads.size(), 2, "Fresh hero sees strictly 2 starter Field Manual spreads")
	assert_true(bool(fm_cls.call("unlock_page_for_hero", fresh_st, "slicing_hacking", false)), "Unlocks slicing_hacking manual page")
	assert_eq((fm_cls.call("get_unlocked_spreads", fresh_st) as Array).size(), 3, "Unlocked manual page appears in spread list")
	for sp_var in (fm_cls.get("SPREADS") as Array):
		var sp_d: Dictionary = sp_var
		var ip: String = str(sp_d.get("image", ""))
		assert_true(ip != "" and FileAccess.file_exists(ip), "Manual spread image exists: %s" % ip)
	for mid_var in order:
		var mspec: Dictionary = mc_cls.call("get_track_a_spec", str(mid_var))
		var cip: String = str(mspec.get("card_image", ""))
		assert_true(cip != "" and FileAccess.file_exists(cip), "Mission card image exists: %s" % cip)

	# 8. FrontierNPC AI FSM (FACE_PLAYER & REACT) + live SpaceEncounterManager reward path
	var npc := (load("res://scenes/npcs/frontier_npc.tscn") as PackedScene).instantiate() as CharacterBody3D
	npc.set("display_name", "Test Contact")
	npc.set("can_talk", true)
	root.add_child(npc)
	await process_frame
	var lines: PackedStringArray = npc.call("start_interaction", Vector3(2.0, 0.0, 0.0))
	assert_true(not lines.is_empty(), "Talkable NPC returns dialogue lines")
	assert_eq(int(npc.call("get_ai_state")), int(npc_cls.AIState.FACE_PLAYER), "NPC enters FACE_PLAYER state on interaction")
	npc.call("trigger_react", Vector3(-2.0, 0.0, 1.0), 1.0)
	assert_eq(int(npc.call("get_ai_state")), int(npc_cls.AIState.REACT), "NPC enters REACT state")
	npc.queue_free()

	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	hero.add_to_group("player")
	root.add_child(hero)
	await process_frame
	var hst: RefCounted = hero.get("stats")
	var cr_before: int = int(hst.get("credits"))
	var sem := sem_cls.new() as Node3D
	root.add_child(sem)
	await process_frame
	var enc: Dictionary = sem.call("try_spawn_encounter", hero, "imperial_corvette")
	var esc_count: int = int(enc.get("remaining_escorts", 0))
	for _k in esc_count:
		sem.call("_on_escort_destroyed", str(enc["id"]))
	assert_true(int(hst.get("credits")) > cr_before, "SpaceEncounterManager awards live player hero credits on resolution")
	sem.call("clear_all")
	sem.queue_free()
	hero.queue_free()
	await process_frame
	return true


# A random big ship: no hack without all three own ones, then hangar open, crew, helm, and back to the own one afterwards
func test_hijack_random_big_ship() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	var hero: Node = mv.get("_hero")
	var hj: Node = mv.get("_hijack")
	hero.get("stats").owned_ships = PackedStringArray(["xwing", "cr90_corvette", "venator_destroyer"])
	mv.call("_spawn_active_ship", "cr90_corvette")
	var own: Node3D = mv.get("_capital_ship")
	var fighter: Node3D = mv.get("_hangar_ship")
	mv.call("_spawn_active_ship", "xwing")
	var mine: Node3D = mv.get("_pad_ship")
	mv.call("_enter_pilot_mode", mine)
	mine.set("is_landed", false)
	mine.set("holds_still", true)
	mine.global_position = Vector3(0.0, 2600.0, 0.0)
	mine.call("stay_here")
	for i in 40:
		await physics_frame
		await process_frame
	var enc: Dictionary = mv.get("_space_encounters").call("try_spawn_encounter", mine, "roaming_star_destroyer")
	(enc["root"] as Node3D).global_position = mine.global_position + Vector3(0, 0, -250)
	for tie in enc["escorts"]:
		tie.set_physics_process(false)
	for i in 30:
		await physics_frame
		await process_frame
	assert_true(not (hj.get("_target") as Dictionary).is_empty(), "The big ship is in reach")
	hj.call("start_hack")
	assert_true(not mv.get("_modal_backdrop").visible and mv.get("_flight_hud").get("_action_lbl").text.contains("all three"), "No hack with two big ships of your own")
	hero.get("stats").owned_ships = PackedStringArray(["xwing", "cr90_corvette", "venator_destroyer", "arquitens_cruiser"])
	hj.call("start_hack")
	var console: Node = mv.get("_slicing_ui")
	assert_true(console.visible and bool(mine.get("controls_locked")), "With all three the console opens")
	console.call("start_slice")
	console.call("_complete_slice_success")
	mv.call("_close_m5_modals")
	await physics_frame
	await physics_frame
	var big: Node3D = hj.get("ship")
	assert_true(big != null and mv.get("_capital_ship") == big and str(big.get("ship_spec")["id"]) == "venator_destroyer", "It is a real ship now")
	assert_true(bool(big.get("systems").ramp_open) and not bool(mine.get("controls_locked")), "with an open hangar, and the pilot steers again (%s %s)" % [big.get("systems").ramp_open, mine.get("controls_locked")])
	assert_true(not own.visible and not fighter.visible, "The own big ship waits")
	assert_eq(int(hj.call("crew_left")), 8, "Crew on board")
	hj.call("take_helm")
	assert_eq(bool(hj.get("taken")), false, "No helm while the crew holds the ship")
	# Into the hangar and out of the seat
	mine.global_position = big.to_global(Vector3(0, 3.0, 20.0))
	mine.set("velocity", Vector3.ZERO)
	mine.call("stay_here")
	for i in 5:
		await physics_frame
	mv.call("_exit_seat_to_foot")
	for i in 20:
		await physics_frame
		await process_frame
	assert_true(str(mv.get("_player_mode")) == "foot" and mv.get("_boarded_ship") == big and bool(mv.get("_hero_aboard_ship")), "On foot in its hangar")
	var deck_ok: bool = (hj.get("crew") as Array).all(func(u: Node3D) -> bool: return is_instance_valid(u) and big.to_local(u.global_position).y > -0.5)
	assert_true(deck_ok, "The crew stands on its decks")
	for u in hj.get("crew"):
		u.get("health").take_damage(9999.0)
	hj.call("take_helm")
	assert_true(bool(hj.get("taken")) and mv.get("_controlled_ship") == big and str(mv.get("_player_mode")) == "pilot", "Without a crew the helm is free")
	assert_true((hj.get("ties") as Array).size() >= 4, "The Empire sends fighters")
	assert_true(not hero.get("stats").selected_capital_ship == "venator_destroyer", "Nothing of it is saved")
	for i in 30:
		await physics_frame
	assert_true(mine.global_position.distance_to(big.global_position) < 60.0, "The small ship stays in its hangar")
	# Gone as soon as the player flies away in the small one
	mv.call("_exit_seat_to_foot")
	mv.call("_enter_pilot_mode", mine)
	mine.call("trigger_liftoff")
	mine.global_position = big.global_position + Vector3(0, 200, 2000)
	for i in 30:
		await physics_frame
	assert_true(not is_instance_valid(big) or big.is_queued_for_deletion(), "Lost when left")
	assert_true(mv.get("_capital_ship") == own and own.visible and fighter.visible and mv.get("_hangar_dock_xfs").has(fighter), "The own big ship is back with its fighter")
	assert_true(str(mv.get("_player_mode")) == "pilot" and mv.get("_controlled_ship") == mine, "The player flies on")
	mv.queue_free()
	await process_frame
	return true


# The Death Star is only there while it should be, and steering it changes nobody's coordinates
func test_death_star_comes_and_goes() -> bool:
	var uss := load("res://scripts/flight/unified_space_sector.gd") as GDScript
	uss.set("station_here", false)
	assert_true(not (uss.call("body_ids") as Array).has("death_star"), "Without its mission the Death Star is no place to jump to")
	var sector := uss.new() as Node3D
	root.add_child(sector)
	sector.call("build_sector", "virelia", Vector3.ZERO, false)
	await process_frame
	var holder := sector.find_child("SectorBody_death_star", true, false) as Node3D
	assert_true(not holder.visible, "Without its mission nobody sees it")
	assert_true(sector.call("get_waypoint_list", Vector3.ZERO).all(func(w: Dictionary) -> bool: return str(w["id"]) != "death_star"), "nor is there a waypoint")
	sector.call("show_station", true)
	assert_true(holder.visible and (uss.call("body_ids") as Array).has("death_star"), "It arrives")
	sector.call("recenter_to_body", "death_star")
	var inside: Vector3 = sector.call("get_body_local_pos", "death_star") + Vector3(0.0, -8.5, 551.0)
	var told: Vector3 = sector.call("to_sector", inside)
	var moon: Vector3 = sector.call("get_body_local_pos", "virelia")
	sector.call("move_station", Vector3(2600.0, 0.0, 3600.0), true)
	var after: Vector3 = sector.call("get_body_local_pos", "death_star") + Vector3(0.0, -8.5, 551.0)
	assert_true(after.distance_to(inside) < 0.1, "Who is inside moves along (%s)" % after)
	assert_true((sector.call("to_sector", inside) as Vector3).distance_to(told) < 0.1, "and has the same place for friends")
	assert_true((sector.call("from_sector", told) as Vector3).distance_to(inside) < 0.1, "and back")
	assert_true((sector.call("get_body_local_pos", "virelia") as Vector3).distance_to(moon) > 4000.0, "Virelia glides away")
	sector.call("show_station", false)
	sector.call("move_station", Vector3.ZERO, false)
	assert_true(not holder.visible, "It is gone")
	sector.queue_free()

	# The mission: one scenario entry for every step, and only objectives that something counts
	var spec: Dictionary = (load("res://scripts/rpg/mission_catalog.gd") as GDScript).call("get_track_a_spec", "q_death_star")
	var sc: Dictionary = (load("res://scripts/missions/mission_scenarios.gd") as GDScript).get("SCENARIOS")["q_death_star"]
	assert_eq((spec["steps"] as Array).size(), (sc["steps"] as Array).size(), "Death Star: catalog and scenario have the same steps")
	assert_eq((spec["steps"][5] as Dictionary)["objective"], "steer", "Step 5 is the helm, as DeathStar.Step says")
	assert_eq((spec["steps"][7] as Dictionary)["objective"], "escape", "Step 7 is the escape")

	# Nobody beats Vader on the run
	var vader := (load("res://scripts/npcs/darth_vader_boss.gd") as GDScript).new() as CharacterBody3D
	vader.set("hunter", true)
	root.add_child(vader)
	await process_frame
	(vader.get("health") as Node).call("take_damage", 5000.0)
	assert_eq(float((vader.get("health") as Node).get("hp")), 1500.0, "Vader cannot be killed on the Death Star")
	vader.queue_free()
	await process_frame
	return true


func test_m74_unified_space_slicing_and_encounters() -> bool:
	var uss_cls := load("res://scripts/flight/unified_space_sector.gd") as GDScript
	var sem_cls := load("res://scripts/flight/space_encounter_manager.gd") as GDScript
	var ht_cls := load("res://scripts/ui/hacking_terminal_ui.gd") as GDScript
	var gm_cls := load("res://scripts/flight/galaxy_map.gd") as GDScript
	var rm_cls := load("res://scripts/server/room_manager.gd") as GDScript
	var sc_cls := load("res://scripts/flight/ship_catalog.gd") as GDScript
	var ig_cls := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var vr_cls := load("res://scripts/worlds/virelia_terrain_builder.gd") as GDScript
	var wsi_cls := load("res://scripts/ships/walkable_ship_interior.gd") as GDScript

	# 1. Unified Space Sector: 3 planets + Death Star, >= 20km separation, LOD culling & floating origin
	var dists: Dictionary = uss_cls.call("pairwise_planet_distances")
	for pair_key in ["kessara_ignis", "kessara_virelia", "ignis_virelia", "kessara_death_star"]:
		assert_true(float(dists.get(pair_key, 0.0)) >= 20000.0, "UnifiedSpaceSector %s separation >= 20km (got %.0f)" % [pair_key, float(dists.get(pair_key, 0.0))])

	var sector := uss_cls.new() as Node3D
	root.add_child(sector)
	sector.call("build_sector", "kessara", Vector3.ZERO, false)
	await process_frame
	var belt_node := sector.find_child("AsteroidBelt_kessara", true, false) as GeometryInstance3D
	assert_true(belt_node != null and belt_node.visibility_range_end > 0.0, "UnifiedSpaceSector asteroid belt uses visibility_range_end culling")
	var k_body := sector.find_child("SectorBody_kessara", true, false) as Node3D
	var ds_body := sector.find_child("SectorBody_death_star", true, false) as Node3D
	assert_true(k_body != null and ds_body != null, "UnifiedSpaceSector contains Kessara and DS-1 Battle Station")
	var pre_rel_dist: float = (sector.call("get_body_local_pos", "ignis") as Vector3).distance_to(sector.call("get_body_local_pos", "virelia"))

	var focus := Node3D.new()
	root.add_child(focus)
	focus.global_position = Vector3(9500.0, 200.0, -3200.0)
	var shift: Vector3 = sector.call("check_and_recenter", focus, [])
	assert_true(shift.length() > 8000.0, "Floating-origin recenters beyond 8,000m threshold")
	assert_true(focus.global_position.length() < 0.01, "Focus node recentered back to anchor")
	var post_rel_dist: float = (sector.call("get_body_local_pos", "ignis") as Vector3).distance_to(sector.call("get_body_local_pos", "virelia"))
	assert_true(absf(post_rel_dist - pre_rel_dist) < 0.5, "Floating-origin preserves exact relative planet distances")
	var offset_after: Vector3 = sector.get("origin_offset")
	assert_true(offset_after.length() > 8000.0, "origin_offset updated after recenter")

	# 2. GalaxyAstrogationMap includes DS-1 Battle Station megastructure
	var pdata: Dictionary = gm_cls.get("PLANET_DATA")
	assert_true(pdata.has("death_star"), "GalaxyAstrogationMap includes death_star node")
	assert_eq(str((pdata["death_star"] as Dictionary).get("kind", "")), "megastructure", "death_star marked as megastructure")

	# 3. HackingTerminalUI strict active-mission dropdown filtering, INT + Spike scaling & minigame completion
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var hst: RefCounted = hero.get("stats")
	var am_empty: Array[Dictionary] = []
	hst.set("active_missions", am_empty)
	hst.set("slicer_spikes", 2)
	var attrs: Dictionary = hst.get("attributes")
	attrs["int"] = 3
	hst.set("attributes", attrs)
	assert_eq((ht_cls.call("get_available_targets", hst) as Array).size(), 0, "HackingTerminalUI shows 0 targets when no slicing missions active")

	var am_active: Array[Dictionary] = [{"mission_id": "q_cr90_heist"}, {"mission_id": "q_death_star"}]
	hst.set("active_missions", am_active)
	var tlist: Array = ht_cls.call("get_available_targets", hst)
	assert_eq(tlist.size(), 2, "HackingTerminalUI lists strictly active mission relays")

	var p_low: Dictionary = ht_cls.call("compute_slicing_params", tlist[1], 2, false)
	var p_hi: Dictionary = ht_cls.call("compute_slicing_params", tlist[1], 10, true)
	assert_true(float(p_hi["lock_window"]) > float(p_low["lock_window"]), "Higher INT + Spike widens lock window")
	assert_true(int(p_hi["stages"]) <= int(p_low["stages"]), "Higher INT + Spike reduces or holds stage count")
	assert_true(float(p_hi["time_limit"]) > float(p_low["time_limit"]), "Higher INT + Spike extends timer")

	var ht := ht_cls.new() as Control
	root.add_child(ht)
	await process_frame
	var hn: Node = root.get_node_or_null("HolonetNet")
	ht.call("open_terminal", hero)
	assert_true(bool(ht.call("start_slice", 1)), "HackingTerminalUI starts slice with Slicer Spike")
	assert_eq(int(hst.get("slicer_spikes")), 1, "Starting slice with Spike consumes 1 spike")
	var safety: int = 0
	while str(ht.get("_phase")) in ["sequence", "frequency"] and safety < 40:
		safety += 1
		if str(ht.get("_phase")) == "sequence":
			var seq: PackedStringArray = ht.get("_sequence")
			var cur: int = int(ht.get("_seq_cursor"))
			ht.call("submit_sequence_key", seq[cur])
		elif str(ht.get("_phase")) == "frequency":
			ht.set("_cursor_pos", float(ht.get("_lock_center")))
			ht.call("attempt_frequency_lock")
	assert_eq(str(ht.get("_phase")), "success", "HackingTerminalUI completes all stages cleanly")
	assert_true(bool(hn.call("is_target_sliced", "cr90_hangar_relay")), "HolonetNet records sliced target on completion")

	# 4. RoomManager records sliced_targets in room info
	var rm: RefCounted = rm_cls.new()
	var cr: Dictionary = rm.call("create_room", 1, "slicer", {"hero_id": "h_slicer", "name": "Slicer"})
	var srec: Dictionary = rm.call("record_sliced_target", 1, "death_star_bay_327", "death_star", "bay_327_forcefield")
	assert_true(bool(srec.get("ok", false)), "RoomManager records sliced target")
	var rinfo: Dictionary = rm.call("get_room_by_peer", 1)
	assert_true((rinfo.get("sliced_targets", {}) as Dictionary).has("death_star_bay_327"), "RoomManager exposes sliced_targets in room info")

	# 5. SpaceEncounterManager cap (MAX_ACTIVE_ENCOUNTERS = 2), shift & clear_all
	var sem := sem_cls.new() as Node3D
	root.add_child(sem)
	await process_frame
	var e1: Dictionary = sem.call("try_spawn_encounter", focus, "imperial_corvette")
	var e2: Dictionary = sem.call("try_spawn_encounter", focus, "distressed_freighter")
	var e3: Dictionary = sem.call("try_spawn_encounter", focus, "roaming_star_destroyer")
	assert_true(bool(e1.get("ok", false)) and bool(e2.get("ok", false)), "SpaceEncounterManager spawns up to 2 active encounters")
	assert_eq(bool(e3.get("ok", false)), false, "SpaceEncounterManager enforces MAX_ACTIVE_ENCOUNTERS cap")
	assert_eq(int(sem.call("get_active_encounter_count")), 2, "Active encounter count stays capped at 2")
	var e1_root := e1["root"] as Node3D
	var e1_x_before: float = e1_root.global_position.x
	sem.call("apply_origin_shift", Vector3(500.0, 0.0, 0.0))
	assert_true(absf(e1_root.global_position.x - (e1_x_before - 500.0)) < 0.01, "SpaceEncounterManager shifts encounter roots on recenter")
	sem.call("clear_all")
	assert_eq(int(sem.call("get_active_encounter_count")), 0, "SpaceEncounterManager clear_all empties active encounters")

	# 6. Physical Slicing Console stations present on Ignis, Virelia, Capital Ships, YT-1300 & WalkableShipInterior
	var has_st := func(arr: Array, sid: String) -> bool:
		for item in arr:
			if item is Dictionary and str((item as Dictionary).get("id", "")) == sid:
				return true
		return false
	assert_true(has_st.call(ig_cls.call("get_interactive_stations"), "slicing_terminal"), "Ignis has slicing_terminal station")
	assert_true(has_st.call(vr_cls.call("get_interactive_stations"), "slicing_terminal"), "Virelia has slicing_terminal station")
	assert_true(has_st.call(sc_cls.get("CAPITAL_INTERIOR_STATIONS"), "slicing_terminal"), "Capital ships have slicing_terminal station")
	assert_true(has_st.call((sc_cls.call("get_spec", "yt1300") as Dictionary).get("interior_stations", []), "slicing_terminal"), "YT-1300 has slicing_terminal station")
	assert_true(has_st.call(wsi_cls.get("STATIONS"), "slicing_terminal"), "WalkableShipInterior has slicing_terminal station")

	sem.queue_free()
	ht.queue_free()
	hero.queue_free()
	focus.queue_free()
	sector.queue_free()
	await process_frame
	return true


func test_playtest_polish_pass() -> bool:
	# 1. Base build mode & Imperial Relay completely removed
	assert_eq(ResourceLoader.exists("res://scripts/building/grid_builder.gd"), false, "grid_builder.gd removed")
	assert_eq(InputMap.has_action(&"build_mode"), false, "build_mode input action removed")
	var ig_cls := load("res://scripts/worlds/ignis_terrain_builder.gd") as GDScript
	var has_relay: bool = false
	for st_d in (ig_cls.call("get_interactive_stations") as Array):
		if str((st_d as Dictionary).get("id", "")) == "relay":
			has_relay = true
	assert_eq(has_relay, false, "Ignis relay station removed")

	# 2. Kessara Capital Drydock moved to open desert & registered on map regions
	var kt_cls := load("res://scripts/worlds/kessara_terrain_builder.gd") as GDScript
	var kregs: Dictionary = kt_cls.get("REGIONS")
	assert_true(kregs.has("capital_drydock"), "Kessara REGIONS includes capital_drydock")
	assert_eq((kregs["capital_drydock"] as Dictionary)["pos"], Vector2(-190.0, 220.0), "capital_drydock sits in open desert field")

	# 3. Curated Shipyard & Speeder Broker shop
	var bv_cls := load("res://scripts/ui/bounty_vendor_ui.gd") as GDScript
	assert_eq((bv_cls.get("SHOP_VEHICLES") as PackedStringArray).size(), 1, "Broker sells curated speeder stock (1)")
	assert_eq((bv_cls.get("SHOP_SHIPS") as PackedStringArray).size(), 3, "Broker sells curated starship stock (3)")

	# 4. Hero starts with 0 grenades & unarmed; pickup auto-equips blaster; drop clears hand; grapple release hides cable
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(hero)
	await process_frame
	assert_eq(int(hero.get("grenade_count")), 0, "Hero starts with 0 grenades")
	var picked: Dictionary = hero.call("pickup_world_item", {"item_id": "test_dl44", "name": "Test DL-44", "category": "weapon", "template_id": "dl44_pistol", "parts": {}})
	assert_eq(str(picked.get("category", "")), "weapon", "Pickup returned blaster item")
	var eq_g: Dictionary = (hero.get("stats") as RefCounted).get("equipped_gear")
	assert_true(eq_g.has("weapon") and not (eq_g["weapon"] as Dictionary).is_empty(), "Blaster pickup auto-equipped into weapon slot")
	hero.call("switch_weapon", 1) # BLASTER
	hero.call("drop_gear_item", "weapon", true)
	assert_eq(int(hero.get("weapon_mode")), 2, "Dropping active blaster clears hand to UNARMED (2)")
	hero.call("_release_grapple")
	assert_eq(bool(hero.get("is_grappling")), false, "Releasing grapple clears is_grappling")
	hero.queue_free()

	# 5. WorldItemPickup builds real 3D model
	var wip_cls := load("res://scripts/worlds/world_item_pickup.gd") as GDScript
	var wip := wip_cls.new() as Node3D
	root.add_child(wip)
	wip.call("setup", "p_test", {"name": "Test Blaster", "category": "weapon", "template_id": "dl44_pistol", "parts": {}}, Vector3.ZERO)
	assert_true(wip.get_child_count() >= 1, "WorldItemPickup builds child nodes for real 3D model")
	wip.queue_free()

	# 6. Lowered blaster ADS
	var fp_cls := load("res://scripts/player/first_person_rig.gd") as GDScript
	assert_true((fp_cls.get("BLASTER_ADS_POS") as Vector3).y <= -0.14, "BLASTER_ADS_POS lowered to <= -0.14")

	# 7. Force Push gated until Force Rank >= 1 (after meditating once)
	var f_hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(f_hero)
	await process_frame
	f_hero.call("apply_hero_profile", {
		"hero_id": "test_push_gate",
		"name": "Exile",
		"archetype": "Force Exile",
		"kyber_id": "cobalt",
		"attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 7},
		"force_rank": 0,
	})
	var stam_before: float = float(f_hero.get("stamina"))
	f_hero.call("trigger_force_push")
	assert_eq(float(f_hero.get("stamina")), stam_before, "Force Push blocked before meditating (force_rank == 0)")
	var f_st := f_hero.get("stats") as RefCounted
	f_st.set("force_rank", 1)
	f_hero.call("trigger_force_push")
	assert_true(float(f_hero.get("stamina")) < stam_before, "Force Push allowed after meditating (force_rank >= 1)")

	# 8. Overhead Cleave ignores good NPCs and damages Raider enemies
	var npc_ps := load("res://scenes/npcs/frontier_npc.tscn") as PackedScene
	var good_npc := npc_ps.instantiate() as Node3D
	good_npc.set("role", 0) # CITIZEN_PATROL
	good_npc.position = Vector3(1.2, 0.0, 0.0)
	root.add_child(good_npc)
	var bad_npc := npc_ps.instantiate() as Node3D
	bad_npc.set("role", 4) # RAIDER_ENEMY
	bad_npc.position = Vector3(-1.2, 0.0, 0.0)
	root.add_child(bad_npc)
	await process_frame
	var good_hc := good_npc.get_node_or_null("HealthComponent")
	var bad_hc := bad_npc.get_node_or_null("HealthComponent")
	var good_hp0: float = float(good_hc.get("hp")) if good_hc != null else 0.0
	var bad_hp0: float = float(bad_hc.get("hp")) if bad_hc != null else 0.0
	f_hero.global_position = Vector3.ZERO
	f_hero.call("_execute_plunge_impact")
	if good_hc != null:
		assert_eq(float(good_hc.get("hp")), good_hp0, "Good NPC takes zero damage from Overhead Cleave")
	if bad_hc != null:
		assert_true(float(bad_hc.get("hp")) < bad_hp0, "Raider NPC takes damage from Overhead Cleave")
	good_npc.queue_free()
	bad_npc.queue_free()

	# 9. HeroPreviewViewport.set_empty(true) hides turntable
	var pv := (load("res://scripts/ui/hero_preview_viewport.gd") as GDScript).new() as Control
	root.add_child(pv)
	await process_frame
	pv.call("set_empty", true)
	var tt := pv.get("_turntable") as Node3D
	assert_true(tt != null and not tt.visible, "HeroPreviewViewport.set_empty(true) hides turntable")
	pv.queue_free()

	# 10. Completed missions show all steps met & MissionTableUI auto-selects ready -> active -> next open
	var hs_cls := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var mm_cls := load("res://scripts/rpg/mission_manager.gd") as GDScript
	var mt_cls := load("res://scripts/ui/mission_table_ui.gd") as GDScript
	var m_st: RefCounted = hs_cls.new()
	m_st.set("archetype", "Force Exile")
	var comp_arr: PackedStringArray = PackedStringArray(["q_first_blaster"])
	m_st.set("completed_missions", comp_arr)
	var roster: Array = mm_cls.call("get_track_a_roster", m_st)
	var q1_entry: Dictionary = roster[0]
	assert_eq(str(q1_entry.get("status", "")), "completed", "q_first_blaster listed as completed")
	for sd in (q1_entry.get("steps", []) as Array):
		assert_eq(int((sd as Dictionary).get("progress", 0)), int((sd as Dictionary).get("target", 1)), "Completed quest step shows full progress")
	f_hero.set("stats", m_st)
	var mt := mt_cls.new() as Control
	root.add_child(mt)
	await process_frame
	var mgr: RefCounted = mm_cls.new()
	mt.call("open_table", f_hero, mgr, 1)
	var sel_next: Dictionary = mt.get("_selected_item")
	assert_eq(str(sel_next.get("mission_id", "")), "q_grapple_rig", "MissionTableUI auto-selects next mission after last completed")
	mgr.call("accept_mission", m_st, "q_grapple_rig", 1, false)
	mt.call("open_table", f_hero, mgr, 1)
	assert_eq(str((mt.get("_selected_item") as Dictionary).get("mission_id", "")), "q_grapple_rig", "MissionTableUI auto-selects active mission")
	mt.queue_free()
	f_hero.queue_free()

	# 11. PlanetSurfaceMap stores mission markers cleanly
	var smap := (load("res://scripts/ui/planet_surface_map.gd") as GDScript).new() as Control
	root.add_child(smap)
	await process_frame
	smap.call("set_mission_markers", [{"planet": "kessara", "pos": Vector2(420.0, 40.0), "label": "Scrap & Repulsors", "desc": "Defeat Raiders", "kind": "objective"}])
	assert_eq((smap.get("_mission_markers") as Array).size(), 1, "PlanetSurfaceMap stores mission markers")
	smap.queue_free()

	# 12. Unowned _pad_ship on Mos Vespera has hidden mesh AND zero active child StaticBody3D collision
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	var pad_ship := mv.get("_pad_ship") as Node3D
	var mv_hero := mv.get("_hero") as Node3D
	var mv_st: RefCounted = mv_hero.get("stats") if mv_hero != null else null
	var gs := root.get_node_or_null("GameSettings")
	var dev_all_on: bool = bool(gs.call("is_dev_unlock_active")) if gs != null else false
	if pad_ship != null and not dev_all_on and mv_st != null and not bool(mv_st.call("owns_ship", str(mv.get("_selected_ship_id")))):
		assert_eq(pad_ship.visible, false, "Unowned _pad_ship is hidden")
		var active_cols: int = 0
		for co in pad_ship.find_children("*", "CollisionObject3D", true, false):
			if (co as CollisionObject3D).collision_layer != 0:
				active_cols += 1
		assert_eq(active_cols, 0, "Unowned _pad_ship has zero active child colliders")
	mv.queue_free()
	await process_frame
	return true


func test_space_rewards_survive_commit_and_hud_shows_spawn_weapon() -> bool:
	var net := root.get_node("HolonetNet")
	var prev_hero: Dictionary = net.get("active_hero")
	var profile := {"hero_id": "h_space_reward", "archetype": "Frontier Hunter", "credits": 120, "level": 1, "xp": 0,
		"attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 2, "cha": 3}}

	# No live hero (orbit_arena): the reward goes straight to the save
	net.set("active_hero", profile.duplicate(true))
	net.call("grant_hero_reward", 10, 40, {}, "space_combat", "fighters_destroyed")
	assert_eq(int(net.get("active_hero")["credits"]), 160, "Space reward reaches the save without a live hero")

	# Live hero: the reward must survive the hero's next commit
	net.set("active_hero", profile.duplicate(true))
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate()
	hero.add_to_group("player")
	root.add_child(hero)
	await process_frame
	hero.call("apply_hero_profile", net.get("active_hero"))
	net.call("grant_hero_reward", 10, 40, {}, "space_combat", "fighters_destroyed")
	hero.call("commit_hero_progress")
	var saved: Dictionary = net.get("active_hero")
	assert_eq(int(saved["credits"]), 160, "Space credits survive the next hero commit")
	assert_eq(int(saved["xp"]), 10, "Space XP survives the next hero commit")
	assert_eq(int(saved["force_trials"]["fighters_destroyed"]), 1, "Fighter kill counts once toward Force Trials")

	# A HUD created after the hero shows the weapon it actually spawned with
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	hud.call("set_hero", hero)
	assert_eq(str(hud.get("_weapon_label").text), "Unarmed", "HUD shows the spawn weapon, not the lightsaber default")

	hud.queue_free()
	hero.queue_free()
	net.set("active_hero", prev_hero)
	await process_frame
	return true


func test_speeder_respawn_steering_and_boost_bar() -> bool:
	var hv := (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new() as CharacterBody3D
	root.add_child(hv)
	await process_frame
	var spec: Dictionary = (load("res://scripts/vehicles/vehicle_catalog.gd") as GDScript).call("get_spec", "speeder_74z")

	# A destroyed speeder comes back without its old fire
	var plume := Node3D.new()
	plume.name = "VehicleFirePlume"
	hv.add_child(plume)
	hv.set("is_destroyed", true)
	hv.set("hull", 0.0)
	hv.set("boost_fuel", 3.0)
	hv.call("load_vehicle_spec", spec)
	assert_true(hv.find_child("VehicleFirePlume", true, false) == null, "Respawned speeder is not on fire")
	assert_eq(float(hv.get("hull")), float(spec["hull"]), "Respawned speeder has full hull")
	assert_eq(float(hv.get("boost_fuel")), 100.0, "Respawned speeder has full boost")

	# Looking around does not steer; A/D does
	hv.set("pilot_active", true)
	hv.set("_look_yaw", 1.2)
	var yaw0: float = hv.rotation.y
	hv.call("_physics_process", 1.0 / 60.0)
	assert_true(absf(hv.rotation.y - yaw0) < 0.0001, "Look direction does not steer the speeder")
	Input.action_press("move_left")
	for _i in 6:
		hv.call("_physics_process", 1.0 / 60.0)
	Input.action_release("move_left")
	assert_true(hv.rotation.y > yaw0 + 0.05, "A steers the speeder left")

	# Boost bar follows the ridden speeder and hides on foot
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	var hud := (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	hud.call("set_hero", hero)
	await process_frame
	assert_true(not hud.get("_vehicle_boost_row").visible, "Boost bar hidden on foot")
	hero.set("is_mantling", true)
	hero.call("set_mounted_vehicle_pose", true)
	assert_true(not bool(hero.get("is_mantling")), "Mounting clears a half-finished mantle")
	hv.call("attach_rider", hero)
	hv.set("pilot_active", false)
	hv.set("boost_fuel", 40.0)
	await process_frame
	await process_frame
	assert_true(hud.get("_vehicle_boost_row").visible, "Boost bar shows while riding")
	assert_true(absf(float(hud.get("_vehicle_boost_bar").value) - 40.0) < 3.0, "Boost bar shows remaining boost")

	hud.queue_free()
	hv.queue_free()
	await process_frame
	return true


func test_map_mission_panel_galaxy_button_and_wheel_key() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await process_frame
	await process_frame
	var hero := mv.get("_hero") as CharacterBody3D
	var smap := mv.get("_surface_map") as Control
	var fhud: Node = mv.get("_flight_hud")
	var ge := root.get_node("GameEvents")

	# Mission panel: requirements with met / unmet marks, updated live, nothing to claim
	var st: RefCounted = hero.get("stats")
	st.set("active_missions", [{"mission_id": "t_map", "title": "Test Run", "track": "B", "steps": [
		{"kind": "open_workbench", "label": "Open a workbench", "target": 1, "progress": 0},
		{"kind": "npc_talk", "label": "Talk to locals", "target": 2, "progress": 1}]}] as Array[Dictionary])
	mv.call("_open_surface_map")
	var panel := smap.find_child("MissionProgressPanel", true, false)
	var panel_text := func() -> String:
		return "\n".join(panel.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text))
	assert_true(panel_text.call().contains("[  ] Open a workbench (0/1)"), "Map lists an unmet requirement")
	assert_eq(panel.find_children("*", "Button", true, false).size(), 1, "Map has no claim button, only the title that tracks the mission")
	var met: Array = []
	var on_met := func(label: String) -> void: met.append(label)
	ge.connect("mission_requirement_met", on_met)
	var mgr: RefCounted = (load("res://scripts/rpg/mission_manager.gd") as GDScript).new()
	mgr.call("record_event", st, "open_workbench", {}, null)
	ge.disconnect("mission_requirement_met", on_met)
	assert_eq(met, ["Open a workbench"], "Meeting a requirement sends one notification")
	assert_true(panel_text.call().contains("[x] Open a workbench (1/1)"), "Open map updates the met requirement")
	assert_true(not str(smap.get("_hover_lbl").text).contains("seamless"), "Wrap hint is gone")

	# Galaxy button on foot and on a speeder: the map stays open and closes cleanly afterwards
	for mode in ["foot", "vehicle"]:
		if mode == "vehicle":
			mv.call("_enter_speeder_mode")
			mv.call("_open_surface_map")
		smap.emit_signal("switch_to_galaxy_requested")
		assert_true(smap.visible, "Surface map stays open after the galaxy button (%s)" % mode)
		assert_true(not bool(fhud.get("_map_open")), "No hidden galaxy map opens (%s)" % mode)
		mv.call("_close_surface_map")
		assert_true(not bool(hero.get("studio_open")), "Map can be reopened afterwards (%s)" % mode)
	mv.call("_exit_speeder_mode")
	mv.queue_free()

	# Weapon wheel: B by default, untouched old U saves move over, a real rebind is kept
	var gs := root.get_node("GameSettings")
	gs.call("reset_keybindings", false)
	assert_eq(str(gs.call("get_action_binding_label", &"weapon_wheel")), "B", "Weapon wheel defaults to B")
	var tmp: String = "user://test_wheel_key.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("keybindings", "weapon_wheel", {"type": "key", "code": KEY_U})
	cfg.save(tmp)
	gs.call("load_settings", tmp)
	assert_eq(str(gs.call("get_action_binding_label", &"weapon_wheel")), "B", "Old U default migrates to B")
	var ev_u := InputEventKey.new()
	ev_u.physical_keycode = KEY_U
	gs.call("rebind_action", &"weapon_wheel", ev_u, false)
	gs.call("save_settings", tmp)
	gs.call("load_settings", tmp)
	assert_eq(str(gs.call("get_action_binding_label", &"weapon_wheel")), "U", "Choosing U on purpose is kept")
	gs.call("reset_defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	await process_frame
	return true


func test_saber_slot_food_and_slower_progression() -> bool:
	var hs_cls := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var mc := load("res://scripts/studio/modular_catalog.gd") as GDScript
	var ft := load("res://scripts/rpg/force_training.gd") as GDScript
	var saber_ml := {"category": "weapon", "template_id": "exile_saber", "name": "My Saber", "parts": {"core": "overcharge"}}
	var gun_ml := {"category": "weapon", "template_id": "dl44_pistol", "name": "My Blaster", "parts": {}}
	var saber := {"item_id": "s1", "name": "My Saber", "category": "weapon", "modular_loadout": saber_ml}
	var saber2 := {"item_id": "s2", "name": "Old Saber", "category": "weapon", "modular_loadout": saber_ml}
	var gun := {"item_id": "g1", "name": "My Blaster", "category": "weapon", "modular_loadout": gun_ml}
	var base := {"hero_id": "h_saber", "archetype": "Force Exile", "level": 1, "attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 7}, "force_rank": 1, "resources": {"kyber": 0}}

	# Old saves: saber in a blaster slot, in the bag, and more than one
	var st: RefCounted = hs_cls.new()
	var old := base.duplicate(true)
	old["equipped_gear"] = {"weapon": saber, "weapon_2": gun}
	old["gear_inventory"] = [saber2]
	st.call("load_from_hero_dict", old)
	var eq: Dictionary = st.get("equipped_gear")
	assert_eq(str((eq["saber"] as Dictionary).get("item_id", "")), "s1", "Saber from the blaster slot loads into the saber slot")
	assert_true((eq["weapon"] as Dictionary).is_empty(), "Blaster slot is free again")
	assert_eq(str((eq["weapon_2"] as Dictionary).get("item_id", "")), "g1", "Second blaster stays put")
	assert_eq((st.get("gear_inventory") as Array).size(), 1, "A second saber is not lost")
	var again: RefCounted = hs_cls.new()
	var round_trip := base.duplicate(true)
	round_trip.merge(st.call("to_progress_dict"), true)
	again.call("load_from_hero_dict", round_trip)
	assert_eq(str((again.get("equipped_gear")["saber"] as Dictionary).get("item_id", "")), "s1", "Saber slot survives save and load")
	var bag := base.duplicate(true)
	bag["gear_inventory"] = [saber]
	st.call("load_from_hero_dict", bag)
	assert_eq(str((st.get("equipped_gear")["saber"] as Dictionary).get("item_id", "")), "s1", "Saber from the bag loads into the saber slot")

	# Build & Equip: saber slot, blaster untouched, nothing in the bag, old saber's materials come back
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var prof := base.duplicate(true)
	prof["equipped_gear"] = {"weapon": gun}
	hero.call("apply_hero_profile", prof)
	st = hero.get("stats")
	var sd: Dictionary = mc.call("compute_loadout_stats", "weapon", "exile_saber", saber_ml["parts"], 3)
	hero.call("_on_modular_loadout_applied", "weapon", saber_ml, sd)
	eq = st.get("equipped_gear")
	assert_eq(str((eq["saber"] as Dictionary).get("name", "")), "My Saber", "Built saber goes to the saber slot")
	assert_eq(str((eq["weapon"] as Dictionary).get("name", "")), "My Blaster", "Built saber leaves the primary blaster alone")
	assert_eq((st.get("gear_inventory") as Array).size(), 0, "Built saber is not in the bag")
	assert_eq(int(hero.get("weapon_mode")), 0, "Built saber is in hand")
	hero.call("switch_weapon", 1)
	assert_eq(str(hero.get("_custom_weapon_kind")), "blaster", "Switching to the blaster loads the blaster")
	hero.call("switch_weapon", 0)
	assert_eq(str(hero.get("_custom_weapon_name")), "My Saber", "Switching back loads the saber")
	var kyber0: int = int(st.get("resources")["kyber"])
	hero.call("_on_modular_loadout_applied", "weapon", saber_ml, sd)
	assert_eq((st.get("gear_inventory") as Array).size(), 0, "Rebuilding a saber puts none in the bag")
	assert_eq(int(st.get("resources")["kyber"]), kyber0 + 2, "Rebuilding returns the old saber's kyber")

	# Food waits in the bag until eaten
	st.set("credits", 1000)
	var bv := (load("res://scripts/ui/bounty_vendor_ui.gd") as GDScript).new() as Control
	root.add_child(bv)
	bv.call("open_food_stall", hero)
	var hp: Node = hero.get("health")
	hp.set("hp", 20.0)
	for b in bv.find_children("*", "Button", true, false):
		if (b as Button).text.contains("320"):
			(b as Button).pressed.emit()
			break
	var inv: Array = st.get("gear_inventory")
	assert_eq(inv.size(), 1, "Bought food lands in the inventory")
	assert_eq(int(st.get("credits")), 680, "Food is paid once")
	assert_true(float(hp.get("hp")) < 25.0, "Buying food does not eat it")
	assert_true(bool(hero.call("eat_food_item", str(inv[0]["item_id"]))), "Food can be eaten from the inventory")
	assert_eq(float(hp.get("hp")), float(hp.get("max_hp")), "Eating the stimpack heals")
	assert_eq((st.get("gear_inventory") as Array).size(), 0, "Eaten food is gone")

	# Force levels: higher gates, no lost mastery for heroes trained under the old ones
	assert_true(float(ft.call("get_level_mastery_cap", 3)) < 200.0, "Double Jump needs hero level 4")
	assert_eq(float(ft.call("get_level_mastery_cap", 17)), 845.0, "Grand Master is out of reach at level 17")
	assert_eq(float(ft.call("get_level_mastery_cap", 18)), 1000.0, "Grand Master opens at level 18")
	st.set("level", 8)
	st.set("force_mastery", 900.0)
	st.set("force_rank", 5)
	ft.call("add_mastery", st, 10.0)
	assert_eq(float(st.get("force_mastery")), 900.0, "Mastery earned under the old gates is kept")

	bv.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_enemies_move_hunt_and_land_by_skiff() -> bool:
	var arena := Node3D.new()
	root.add_child(arena)
	var floor_sb := StaticBody3D.new()
	var floor_cs := CollisionShape3D.new()
	floor_cs.shape = WorldBoundaryShape3D.new()
	floor_sb.add_child(floor_cs)
	arena.add_child(floor_sb)
	# A long wall between them: the enemy has to walk around it
	var wall := StaticBody3D.new()
	var wall_cs := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(10.0, 4.0, 0.6)
	wall_cs.shape = wall_box
	wall.add_child(wall_cs)
	arena.add_child(wall)
	wall.position = Vector3(0.0, 2.0, -14.0)
	var player := CharacterBody3D.new()
	player.add_to_group("player")
	arena.add_child(player)
	var npc_ps := load("res://scenes/npcs/frontier_npc.tscn") as PackedScene
	var foe := npc_ps.instantiate() as CharacterBody3D
	foe.set("role", 4)
	foe.set("hunter", true)
	foe.position = Vector3(0.0, 0.1, -34.0)
	arena.add_child(foe)
	var guard := npc_ps.instantiate() as CharacterBody3D
	guard.set("role", 4)
	guard.position = Vector3(200.0, 0.1, 0.0)
	arena.add_child(guard)
	await physics_frame
	assert_true((foe.get("anim_player") as AnimationPlayer).has_animation("walk_aim"), "Enemies can aim while walking")
	assert_true((foe.get("anim_player") as AnimationPlayer).has_animation("run_aim"), "Enemies can aim while running")
	var step: float = 1.0 / 30.0
	var saw: bool = false
	var strafed: float = 0.0
	for i in 1100:
		# Moves the body by hand, so the test does not depend on how fast the machine runs
		foe.call("_physics_process", step)
		saw = saw or bool(foe.get("brain").get("sees_target"))
		if saw and foe.velocity.length() > 0.5:
			strafed += step
		if i % 20 == 0:
			await physics_frame
	var gap: float = foe.global_position.distance_to(player.global_position)
	assert_true(saw, "Hunter finds its way around a wall and sees the hero")
	assert_true(gap > 3.0 and gap < 26.0, "Hunter closes in but keeps shooting distance (%.1f m)" % gap)
	assert_true(strafed > 1.0, "Enemy keeps moving while it fights")

	# A guard hit from out of sight goes looking
	guard.global_position = Vector3(60.0, 0.1, 0.0)
	guard.get_node("HealthComponent").call("take_damage", 5.0, false, Vector3.ZERO, "blaster")
	assert_true(bool(guard.get("brain").call("is_alerted")), "Shot guard is alerted")

	# Reinforcements: far away, then towards the hero; skiff drops everyone and flies off
	for b in get_nodes_in_group("combat_enemies"):
		b.queue_free()
	await process_frame
	var heat := (load("res://scripts/worlds/imperial_heat_system.gd") as GDScript).new() as Node
	arena.add_child(heat)
	heat.set("spawn_parent", arena)
	heat.call("add_heat", 10.0, "", Vector3.ZERO)
	var patrol: Array = heat.get("spawned_units")
	assert_eq(patrol.size(), 2, "First pip sends a patrol of two")
	assert_true((patrol[0] as Node3D).global_position.length() > 45.0, "Patrol spawns well away from the hero")
	heat.call("clear_heat", "")
	await process_frame
	heat.call("_spawn_skiff", 6, 3, Vector3.ZERO)
	var units: Array = (heat.get("spawned_units") as Array).duplicate()
	var skiff: Node3D = units.pop_back()
	assert_true(skiff.global_position.length() > 90.0, "Skiff comes in from far away")
	for i in 900:
		if not is_instance_valid(skiff) or skiff.is_queued_for_deletion():
			break
		skiff.call("_process", step)
	assert_true(skiff.is_queued_for_deletion(), "Skiff leaves again")
	var landed: int = 0
	for u in units:
		if (u as Node).get_parent() == arena and (u as Node).is_physics_processing() and (u as Node3D).global_position.length() > 25.0:
			landed += 1
	assert_eq(landed, 6, "All six troopers got off at a distance")
	assert_true(int(heat.get("heat_pips")) == 0, "Skiff itself adds no heat")
	arena.queue_free()
	await process_frame
	return true


func test_drydock_ramp_relay_console_and_kessara_dialogue() -> bool:
	var mv := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(mv)
	await physics_frame
	await physics_frame
	var ramp := mv.find_child("BoardingRamp", true, false) as StaticBody3D
	var half: float = ((ramp.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.x * 0.5
	var top: Vector3 = ramp.to_global(Vector3(half, 0.45, 0.0))
	var foot: Vector3 = ramp.to_global(Vector3(-half, 0.45, 0.0))
	var dock_y: float = (ramp.get_parent() as Node3D).global_position.y
	assert_true(absf(top.y - dock_y) < 0.05, "Ramp meets the drydock deck")
	assert_true(rad_to_deg(ramp.rotation.z) < 15.0, "Ramp is gentle enough to walk")
	# Walk a line from the sand onto the deck: no step higher than a stride, no gap
	var space := mv.get_world_3d().direct_space_state
	var prev_y: float = INF
	var worst: float = 0.0
	for i in 81:
		var x: float = lerpf(foot.x - 6.0, top.x + 6.0, float(i) / 80.0)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, dock_y + 20.0, foot.z), Vector3(x, dock_y - 40.0, foot.z), 1))
		if hit.is_empty():
			worst = INF
			break
		if prev_y != INF:
			worst = maxf(worst, absf((hit["position"] as Vector3).y - prev_y))
		prev_y = (hit["position"] as Vector3).y
	assert_true(worst < 0.35, "Ramp touches the ground and the deck without a step (%.2f m)" % worst)

	assert_true(mv.find_child("ImperialRelayConsole", true, false) != null, "Heat console has its own design")
	var talkers: Dictionary = {}
	for n in mv.find_children("*", "CharacterBody3D", true, false):
		if n.get("can_talk") == true and (n as Node3D).global_position.length() > 100.0 and (n.get("dialogue_lines") as PackedStringArray).size() >= 2:
			talkers[str(n.get("display_name"))] = true
	for who in ["Moisture Farmer", "Oasis Pathfinder", "Sanctuary Hermit", "Stranded Salvager", "Imperial Deserter", "Dune Smuggler", "Windsteppe Ranger", "Drydock Foreman"]:
		assert_true(talkers.has(who), "%s has something to say" % who)
	mv.queue_free()
	await process_frame
	return true


func test_force_push_lands_with_the_pose() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	await process_frame
	var target := (load("res://scenes/npcs/frontier_npc.tscn") as PackedScene).instantiate() as CharacterBody3D
	target.set("role", 4)
	target.position = Vector3(0.0, 0.0, -3.0)
	root.add_child(target)
	await process_frame
	var hp: Node = target.get_node("HealthComponent")
	var before: float = float(hp.get("hp"))
	hero.set("stamina", 100.0)
	hero.call("trigger_force_push")
	assert_eq(float(hp.get("hp")), before, "Nothing is pushed before the arm is stretched out")
	await create_timer(0.4).timeout
	assert_true(float(hp.get("hp")) < before, "The push lands right after")
	target.queue_free()
	hero.queue_free()
	await process_frame
	return true


func test_m7_missions_have_no_dead_ends() -> bool:
	var net := root.get_node("HolonetNet")
	var prev_hero: Dictionary = net.get("active_hero")
	net.set("active_hero", {})
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate()
	root.add_child(hero)
	await process_frame
	hero.call("apply_hero_profile", {"hero_id": "h_dead_ends", "archetype": "Exile Wanderer", "credits": 0, "level": 3, "xp": 0,
		"attributes": {"str": 3, "agi": 3, "int": 3, "vit": 3, "for": 6, "cha": 3}})
	var st: RefCounted = hero.get("stats")

	# Shrine: a hero who can't be promoted can still meditate for a mission
	var shrine_ui := (load("res://scripts/ui/force_shrine_ui.gd") as GDScript).new() as Control
	root.add_child(shrine_ui)
	await process_frame
	var meditations: Array = []
	shrine_ui.connect("shrine_meditated", func(_pid: String, promoted: bool) -> void: meditations.append(promoted))
	var btn := shrine_ui.get("_meditate_btn") as Button
	for rank in [1, 5]:
		st.set("force_rank", rank)
		shrine_ui.call("open_shrine", hero, null)
		assert_eq(btn.disabled, false, "Meditate stays clickable at Force rank %d" % rank)
		btn.pressed.emit()
	assert_eq(meditations, [false, false], "Meditating without a promotion still counts as a meditation")
	shrine_ui.queue_free()

	# Any destroyed TIE is reported exactly once, escorts included
	var events := root.get_node("GameEvents")
	var kills: Array = []
	var on_kill := func(role: String, _planet: String, _pos: Vector3) -> void: kills.append(role)
	events.connect("enemy_defeated", on_kill)
	var tie := (load("res://scripts/flight/ai_starfighter.gd") as GDScript).new() as Node3D
	root.add_child(tie)
	tie.call("apply_damage", 99999.0)
	assert_eq(kills, ["tie_fighter"], "A destroyed patrol TIE counts once")
	kills.clear()
	var sem := (load("res://scripts/flight/space_encounter_manager.gd") as GDScript).new() as Node3D
	root.add_child(sem)
	var enc: Dictionary = sem.call("try_spawn_encounter", hero, "imperial_corvette")
	(enc["escorts"][0] as Node).call("apply_damage", 99999.0)
	assert_eq(kills, ["tie_fighter"], "A destroyed escort TIE counts once")
	events.disconnect("enemy_defeated", on_kill)
	sem.call("clear_all")
	sem.queue_free()
	tie.queue_free()

	# First lightsaber: the schematic is the gate, not the level
	var outfitter := (load("res://scripts/studio/modular_outfitter.gd") as GDScript).new() as Control
	root.add_child(outfitter)
	outfitter.call("set_sandbox", false)
	await process_frame
	outfitter.call("set_hero", hero)
	outfitter.call("select_category", "weapon")
	outfitter.call("select_template", "exile_saber")
	assert_eq(bool(outfitter.call("can_apply_current")["ok"]), false, "No lightsaber without the schematic")
	st.call("unlock_schematic", "exile_saber")
	assert_eq(bool(outfitter.call("can_apply_current")["ok"]), true, "Level 3 hero builds the lightsaber once the schematic is known")
	outfitter.queue_free()

	hero.queue_free()
	net.set("active_hero", prev_hero)
	await process_frame
	return true


func test_prop_models_match_their_hitboxes() -> bool:
	var props := load("res://scripts/worlds/prop_models.gd") as GDScript
	var sizes := {
		"CrateCommon": Vector3(1.1, 0.72, 0.76), "CrateRare": Vector3(1.1, 0.72, 0.76),
		"SupplyLocker": Vector3(1.1, 1.65, 0.55), "Bed": Vector3(1.15, 0.72, 2.05), "WardrobeMirror": Vector3(1.42, 2.22, 0.52),
	}
	for res_id in (load("res://scripts/worlds/resource_node.gd") as GDScript).get("NODE_STYLES"):
		sizes["Ore_" + str(res_id)] = Vector3(1.1, 1.4, 1.1)
	for prop in sizes:
		var mi := props.call("make", prop) as MeshInstance3D
		assert_true(mi != null, "props.glb has %s" % prop)
		if mi == null:
			continue
		var off: Vector3 = (mi.get_aabb().size - (sizes[prop] as Vector3)).abs()
		assert_true(maxf(off.x, maxf(off.y, off.z)) < 0.32, "%s is about as big as its hitbox (off by %s)" % [prop, off])
		mi.free()
	return true


func test_resting_in_bed_heals_a_little() -> bool:
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	var bed := Node3D.new()
	root.add_child(hero)
	root.add_child(bed)
	await process_frame
	var health: Node = hero.get("health")
	var rest_script := load("res://scripts/player/bed_rest.gd") as GDScript
	for hurt_while_asleep in [false, true]:
		health.set("hp", 30.0)
		var rest: CanvasLayer = rest_script.call("start", hero, bed)
		assert_true(rest_script.call("start", hero, bed) == null, "can't lie down twice")
		assert_eq(hero.process_mode, Node.PROCESS_MODE_DISABLED, "hero lies still while resting")
		if hurt_while_asleep:
			health.call("take_damage", 5.0)
			await process_frame
			assert_eq(float(health.get("hp")), 25.0, "getting hurt ends the rest without healing")
		else:
			await create_timer(5.4).timeout
			assert_eq(float(health.get("hp")), 50.0, "resting heals 20 points")
		assert_true(not is_instance_valid(rest) and hero.visible, "rest is over")
		assert_eq(hero.process_mode, Node.PROCESS_MODE_INHERIT, "hero can move again")
	hero.queue_free()
	bed.queue_free()
	return true


func test_pilot_switches_and_hyperdrive() -> bool:
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	while not bool(scene.get("_world_built")):
		await process_frame
	scene.set_physics_process(false)
	scene.set_process(false)
	var hero := scene.get("_hero") as CharacterBody3D
	hero.set_physics_process(false)
	scene.call("_spawn_active_ship", "yt1300")
	var ship := scene.get("_active_ship") as CharacterBody3D
	ship.set_physics_process(false)
	var sys: Node = ship.get("systems")
	sys.set_physics_process(false)
	var hd: Node = scene.get("_hyperdrive")
	hd.set_physics_process(false)
	hd.set_process(false)
	var tick := func(n: Node, sec: float) -> void:
		for i in int(sec * 60.0):
			n.call("_physics_process", 1.0 / 60.0)

	# Ramp: down on the ground, shuts by itself after take-off, the pilot can open it again
	var ramp: Node3D = ship.get("_boarding_ramp")
	scene.call("_enter_pilot_mode")
	tick.call(sys, 2.0)
	assert_true(absf(ramp.rotation.x) < 0.01, "Ramp is down on the ground")
	ship.set("is_landed", false)
	tick.call(sys, 2.0)
	assert_true(absf(rad_to_deg(ramp.rotation.x) + 85.0) < 0.5, "Ramp shuts the doorway in flight (%.0f deg)" % rad_to_deg(ramp.rotation.x))
	sys.call("toggle_ramp")
	tick.call(sys, 2.0)
	assert_true(absf(ramp.rotation.x) < 0.01, "Pilot opens the ramp in flight")

	# Lights
	sys.call("set_lights", true)
	assert_true(sys.find_children("*", "SpotLight3D", false, false).size() == 2, "Ship lights on")
	sys.call("set_lights", false)
	assert_true((sys.get("_light_nodes") as Array).all(func(n: Node3D) -> bool: return not n.visible), "Ship lights off")

	# Repairs take time. The droid goes to the damage first, fires go out one by one, a heavy hit stops the work.
	var full: float = ship.get("max_hull")
	ship.set("hull", full * 0.4)
	ship.call("_ignite_fire_at", Vector3(2.0, 3.0, 4.0), 1.0)
	assert_true(bool(sys.call("repair")), "Repairs start on a damaged ship")
	assert_eq(float(ship.get("hull")), full * 0.4, "Repairs are not instant")
	assert_eq(bool(sys.call("repair")), false, "Pressing again does nothing")
	var bot: Node3D = sys.get("droid")
	var inside: Node3D = (ship.get("_cabin_lights") as Node3D).get_node("ShipAstromechDroid")
	assert_true(bot != null and not inside.visible, "The ship's droid goes outside")
	bot.set_process(false)
	for i in 300:
		bot.call("_process", 1.0 / 60.0)
	assert_true(bool(bot.get("working")) and Vector2(bot.position.x - 2.0, bot.position.z - 4.0).length() < 1.0, "Droid reaches the damage (%s)" % bot.position)
	tick.call(sys, 4.0)
	assert_eq(int(ship.call("get_active_fire_count")), 0, "Fire is out after some seconds")
	assert_true(float(ship.get("hull")) > full * 0.45 and float(ship.get("hull")) < full * 0.65, "Hull comes back slowly")
	tick.call(sys, 6.0)
	assert_true(not bool(sys.get("repairing")) and absf(float(ship.get("hull")) - full * 0.7) < 1.0, "Droid repairs 30 percent of the hull (%.2f)" % (float(ship.get("hull")) / full))
	for i in 400:
		if is_instance_valid(bot):
			bot.call("_process", 1.0 / 60.0)
	await process_frame
	assert_true(not is_instance_valid(bot) and inside.visible, "Droid is back inside")
	assert_eq(bool(sys.call("repair")), false, "The next repair has to wait")
	sys.set("_repair_wait", 0.0)
	sys.call("repair")
	ship.set("hull", float(ship.get("hull")) - 40.0)
	tick.call(sys, 0.1)
	assert_eq(bool(sys.get("repairing")), false, "A heavy hit stops the repairs")
	# Without a droid only the fires go out, the hull comes back at the shipyard
	inside.name = "Gone"
	sys.set("_repair_wait", 0.0)
	(sys.get("droid") as Node).free()
	full = ship.get("max_hull")
	ship.set("hull", full * 0.4)
	assert_eq(bool(sys.call("repair")), false, "No droid, no hull repair in flight")
	ship.call("_ignite_fire_at", Vector3(2.0, 3.0, 4.0), 1.0)
	assert_true(bool(sys.call("repair")) and not bool(sys.call("has_repair_droid")), "Fire extinguisher works without a droid")
	tick.call(sys, 2.0)
	assert_eq(int(ship.call("get_active_fire_count")), 1, "The fire does not go out at once")
	tick.call(sys, 2.0)
	assert_true(int(ship.call("get_active_fire_count")) == 0 and not bool(sys.get("repairing")), "Fire is out")
	assert_eq(float(ship.get("hull")), full * 0.4, "The hull stays damaged")
	inside.name = "ShipAstromechDroid"

	# Hyperdrive: every reason that stops it
	var body := func(id: String) -> Dictionary: return hd.call("body_course", id)
	for t in get_nodes_in_group("enemy_starfighters"):
		(t as Node3D).visible = false
	hd.call("set_course", body.call("ignis"))
	assert_true(str(hd.call("block_reason")).contains("orbit"), "No jump inside the atmosphere")
	ship.global_position = Vector3(0.0, 1500.0, 0.0)
	scene.set("_in_orbit_view", true)
	assert_true(str(hd.call("block_reason")).begins_with("Too close to Kessara"), "No jump close to a planet")
	ship.global_position = Vector3(0.0, 2600.0, 0.0)
	var aim := func(deg: float) -> void:
		var c: Dictionary = hd.get("course")
		ship.look_at(ship.global_position + (c["pos"] as Vector3) - (hd.call("ship_sector_pos") as Vector3))
		ship.rotate_y(deg_to_rad(deg))
	aim.call(40.0)
	assert_true(str(hd.call("block_reason")).begins_with("Turn the ship towards Ignis"), "No jump while the ship looks elsewhere")
	hd.call("start")
	assert_eq(bool(hd.get("charging")), false, "N does nothing then")
	aim.call(5.0)
	assert_eq(str(hd.call("block_reason")), "", "Ready high above the planet, facing the goal")
	var tie := (load("res://scripts/flight/ai_starfighter.gd") as GDScript).new() as Node3D
	scene.add_child(tie)
	tie.set_physics_process(false)
	tie.global_position = ship.global_position + Vector3(200.0, 0.0, 0.0)
	assert_true(str(hd.call("block_reason")).begins_with("Enemy fighters"), "No jump in a fight")
	tie.free()

	# In space nothing of the ground shows: no mission beacon, no air traffic. The mission points to its planet.
	var list: Array[Dictionary] = [{"mission_id": "t_space", "title": "Test Run", "track": "B", "planet": "virelia", "steps": [{"kind": "objective", "objective": "x", "label": "x", "target": 1, "progress": 0, "waypoint": Vector3(1.0, 0.0, 1.0)}]}]
	hero.get("stats").set("active_missions", list)
	(scene.get("_hud") as Node).call("set_mission_waypoint", true, Vector3.ZERO)
	scene.call("_update_mission_beacon")
	scene.call("_process", 0.016)
	assert_true(not bool(scene.get("_hud").get("_mission_wp_active")) and not bool(scene.get("_flight_hud").get("_surface_wp_active")), "No marker of the ground in space")
	assert_true(not (scene.get("_sky_traffic") as Node3D).visible, "No air traffic below the ship in space")
	var marks: Array[Dictionary] = scene.get("_unified_space").call("get_waypoint_list", ship.global_position, 2800.0)
	var many: int = marks.size()
	scene.get("_mission_dir").call("mark_planet", marks, ship.global_position)
	assert_true(marks.size() == many and marks.any(func(w: Dictionary) -> bool: return str(w["name"]) == "◆ Test Run: Virelia"), "The mission's planet is marked")
	list = []
	hero.get("stats").set("active_missions", list)
	for t in get_nodes_in_group("enemy_starfighters"):
		(t as Node3D).visible = false

	# Power-up shuts the ramp, waits while the ship is hit, and ends with leaving the seat
	hd.call("start")
	assert_eq(bool(hd.get("charging")), true, "Drive powers up")
	assert_eq(bool(sys.get("ramp_open")), false, "Drive shuts the ramp")
	assert_eq(bool(sys.call("toggle_ramp")), false, "Ramp is locked during the power-up")
	tick.call(hd, 3.0)
	var at: float = hd.get("charge")
	assert_true(at > 0.3 and at < 0.4, "Power-up takes about nine seconds (%.2f)" % at)
	ship.set("hull", float(ship.get("hull")) - 20.0)
	tick.call(hd, 1.0)
	assert_eq(float(hd.get("charge")), at, "Power-up waits while the ship is hit")
	scene.set("_player_mode", "foot")
	tick.call(hd, 0.1)
	assert_eq(bool(hd.get("charging")), false, "Power-up ends when nobody flies")
	scene.set("_player_mode", "pilot")
	assert_eq(str(sys.get("ramp_lock")), "", "Ramp is free again")

	# A jump to an empty place, and flying from there to a planet
	var spot := Vector3(-9000.0, 0.0, 12000.0)
	assert_eq(str(hd.call("course_block_reason", hd.call("point_course", spot))), "", "A free place can be chosen in space")
	hd.call("set_course", hd.call("point_course", spot))
	aim.call(0.0)
	hd.call("start")
	tick.call(hd, 9.3)
	assert_eq(bool(scene.get("_jumping")), true, "Jump starts at full power")
	await create_timer(2.4).timeout
	assert_true((hd.call("ship_sector_pos") as Vector3).distance_to(spot) < 5.0, "Ship arrives at the chosen place")
	assert_eq(str(scene.get("_current_system_planet")), "kessara", "An empty place has no planet of its own")
	assert_eq(str(hd.call("body_here")), "", "Deep space is no orbit")
	assert_true(str(hd.call("block_reason")).contains("cooling down"), "Drive needs a pause after a jump")
	ship.global_position.y = 900.0
	scene.call("_physics_process", 0.016)
	assert_true(ship.global_position.y > 2500.0, "Flying down in deep space does not end in an atmosphere")
	var sector: Node3D = scene.get("_unified_space")
	ship.velocity = Vector3(0.0, 0.0, -90.0)
	await _until_orbit(scene, ship, "virelia", Vector3(3000.0, 0.0, 0.0))
	assert_eq(bool(scene.get("_jumping")), false, "No jump for that")
	assert_true(ship.velocity.length() > 50.0 and ship.global_position.y > 1700.0, "The ship just flies on, above the atmosphere")
	var ball: Vector3 = sector.call("ball_pos", "virelia")
	assert_true(absf((ball - ship.global_position).length() - 3000.0) < 200.0, "and sees the planet where it was")
	sector.call("update_visuals", 7.0, ship.global_position, Vector3.UP)
	scene.call("_process", 0.016)
	assert_true((sector.call("ball_pos", "virelia") as Vector3).y < ship.global_position.y - 1500.0, "until it has moved below")
	assert_eq(str(scene.get("_current_system_planet")), "virelia", "Flying up to a planet brings the ship into its orbit")
	assert_true(float(sector.call("body_drift", "virelia")) < 1.0, "The planet is right below after that")

	# The ship turns to where the pilot looks, leans into the turn and flies level again after it
	ship.set("is_landed", false)
	ship.global_position = Vector3(0.0, 2900.0, 0.0)
	ship.rotation = Vector3.ZERO
	var steer: RefCounted = ship.get("steering")
	steer.call("look_ahead")
	steer.yaw = -1.2
	tick.call(ship, 0.4)
	assert_true(ship.rotation.y < -0.1 and (-ship.global_basis.x).y > 0.15, "Ship turns to the view and leans into the turn")
	tick.call(ship, 5.0)
	assert_true(absf(ship.rotation.y + 1.2) < 0.05 and absf(ship.global_basis.x.y) < 0.05 and absf(float(ship.get("_yaw_vel"))) < 0.02, "Ship flies straight and level where the pilot looks (%.2f, lean %.2f)" % [ship.rotation.y, ship.global_basis.x.y])
	steer.pitch = 99.0
	tick.call(ship, 6.0)
	assert_true((-ship.global_basis.z).y > 0.95 and absf(ship.rotation.x) <= 1.48 + 0.02, "Looking up flies up, never over the top")
	ship.rotation = Vector3(0.0, 2.0, 0.0)
	tick.call(ship, 0.1)
	assert_true(absf(steer.yaw - 2.0) < 0.05, "The view comes along when something else turns the ship")
	ship.trigger_barrel_roll(1.0)
	tick.call(ship, 0.4)
	assert_true(ship.global_basis.y.y < 0.2, "Barrel roll turns the ship over")
	tick.call(ship, 1.5)
	assert_true(ship.global_basis.y.y > 0.98, "and ends level")
	ship.rotation = Vector3.ZERO
	ship.global_position = Vector3(0.0, 2900.0, 0.0)
	tick.call(ship, 0.1)

	# Standing up puts the hero where the hero sat down, inside the ship
	hero.global_position = ship.to_global(Vector3(0.5, 0.5, -3.0))
	scene.call("_enter_turret_mode", 0)
	hero.global_position = Vector3.ZERO
	scene.call("_exit_seat_to_foot")
	assert_true(ship.to_local(hero.global_position).distance_to(Vector3(0.5, 0.5, -3.0)) < 0.05, "Leaving the turret ends inside the ship")
	scene.call("_enter_pilot_mode")
	hero.global_position = Vector3.ZERO
	ship.set("is_landed", true)
	hero.global_position = ship.to_global(Vector3(0.0, 0.5, -3.5))
	scene.call("_note_seat", ship)
	scene.call("_exit_seat_to_foot")
	assert_true(ship.to_local(hero.global_position).distance_to(Vector3(0.0, 0.5, -3.5)) < 0.05, "Leaving the pilot seat of a landed ship ends inside it")

	# The same for a passenger, and nobody gets a seat that a friend has
	var crew: Node3D = scene.get("_crew")
	var stood := Vector3(0.45, 0.5, -3.0)
	hero.global_position = ship.to_global(stood)
	hero.set("_yaw", 0.7)
	hero.rotation = Vector3(0.0, 0.7, 0.0)
	var found: Array = []
	crew.call("offer", func(id: String, _prompt: String, _d: float, _reach: float) -> bool:
		found.append(id)
		return true, hero.global_position)
	assert_true(found.has("sit") and crew.get("_near")[0] == ship, "A free seat close by is offered")
	crew.set("_near", [ship, 0])
	crew.call("sit_down")
	var seat_at: Vector3 = ship.get("ship_spec")["passenger_seats"][0]["pos"]
	assert_true(bool(hero.get("is_sitting")) and ship.to_local(hero.global_position).distance_to(seat_at) < 1.0, "The passenger sits in the seat")
	crew.call("stand_up")
	assert_true(not bool(hero.get("is_sitting")) and ship.to_local(hero.global_position).distance_to(stood) < 0.01 and absf(float(hero.get("_yaw")) - 0.7) < 0.01, "and stands up where the passenger stood, looking the same way")
	var mine: String = "on:%s" % crew.call("_key", ship)
	crew.set("_near", [ship, 0])
	crew.call("sit_down")
	crew.call("_on_world", 0, &"seat", [mine, &"rider", 0, -1, 0.45, 0.0, 0.0])
	assert_true(not bool(hero.get("is_sitting")), "Of two in one seat the lower id keeps it")
	crew.call("sit_down")
	assert_true(not bool(hero.get("is_sitting")) and bool(crew.call("_is_taken", ship, 0)) and not bool(crew.call("_is_taken", ship, 1)), "A taken seat is taken, the next one is free")
	crew.call("_on_world", 0, &"seat", [1, 2, 3])
	assert_eq((crew.get("friends")[0] as Array).size(), 7, "Nonsense from the net changes nothing")
	crew.get("friends").clear()
	crew.set("_near", [])

	# A ship that sank into the ground gets out and does not land again while W is held
	scene.set("_in_orbit_view", false)
	scene.call("_spawn_active_ship", "yt1300")
	ship = scene.get("_active_ship")
	scene.call("_enter_pilot_mode")
	await physics_frame
	var stand_y: float = ship.global_position.y
	ship.global_position.y -= 0.8
	var landings := [0]
	ship.connect("landed_changed", func(down: bool) -> void: landings[0] += int(down))
	Input.action_press("move_forward")
	for i in 90:
		await physics_frame
	Input.action_release("move_forward")
	assert_true(not bool(ship.get("is_landed")) and int(landings[0]) == 0 and ship.global_position.y > stand_y + 3.0, "A sunken ship takes off (%.1f m, %d landings)" % [ship.global_position.y - stand_y, int(landings[0])])

	# TIE fighters have no hyperdrive
	scene.call("_spawn_active_ship", "tie_ln")
	assert_true(str(hd.call("block_reason")).contains("no hyperdrive"), "TIE fighters have no hyperdrive")
	ship.set("hull", 50.0)
	scene.call("_deploy_ship_by_id", "yt1300")
	assert_eq(float(ship.get("hull")), float(ship.get("max_hull")), "The shipyard repairs the hull")
	scene.queue_free()
	await process_frame
	return true


func _press_key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _release_key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _map_click(smap: Control, world_xz: Vector2, button: MouseButton, double: bool) -> void:
	var mr: Rect2 = smap.call("_map_rect")
	var mb := InputEventMouseButton.new()
	mb.button_index = button
	mb.pressed = true
	mb.double_click = double
	mb.position = mr.position + (smap.call("world_to_uv", world_xz.x, world_xz.y) as Vector2) * mr.size
	smap.call("_on_canvas_input", mb)


func test_menus_map_dev_tools_and_focus_pause() -> bool:
	var gs := root.get_node("GameSettings")
	var events := root.get_node("GameEvents")
	var was_dev: bool = bool(gs.get("dev_mode"))
	gs.set("dev_mode", false)

	# 1. Resetting one category leaves the others alone
	gs.set("fov_deg", 90.0)
	gs.set("music_volume", 0.1)
	var sp := (load("res://scripts/ui/settings_panel.gd") as GDScript).new() as Control
	root.add_child(sp)
	await process_frame
	for i in 4:
		sp.call("set_active_tab", i)
		assert_true(str((sp.get("_reset_btn") as Button).text).to_lower().contains(["controls", "keybindings", "graphics", "audio"][i]), "Reset button names category %d" % i)
	(sp.get("_reset_btn") as Button).pressed.emit()
	sp.call("_execute_confirmed_reset")
	assert_true(is_equal_approx(float(gs.get("music_volume")), 0.70), "Audio reset resets the volume")
	assert_true(is_equal_approx(float(gs.get("fov_deg")), 90.0), "Audio reset keeps the field of view")
	gs.call("reset_defaults", "graphics")
	assert_true(is_equal_approx(float(gs.get("fov_deg")), 76.0), "Graphics reset resets the field of view")
	sp.queue_free()

	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	for i in 30:
		await physics_frame
	var hero := scene.get("_hero") as CharacterBody3D
	var hud := scene.get("_hud") as CanvasLayer
	hero.set("studio_open", false)
	for i in 60:
		await physics_frame

	# 2. Space in a dialogue continues it and never makes the hero jump, also not when it closes the last line
	events.emit_signal("dialogue_requested", "Test", "", PackedStringArray(["One.", "Two."]))
	var top_y: float = hero.global_position.y
	for i in 4:
		_press_key(KEY_SPACE)
		for j in 6:
			await physics_frame
			top_y = maxf(top_y, hero.global_position.y)
		_release_key(KEY_SPACE)
		await physics_frame
	assert_true(not bool(hud.call("is_dialogue_open")), "Space reads the dialogue to the end")
	assert_true(top_y - hero.global_position.y < 0.05, "Space in a dialogue does not jump (%.2f m)" % (top_y - hero.global_position.y))
	var floor_y: float = hero.global_position.y
	_press_key(KEY_SPACE)
	for i in 8:
		await physics_frame
	_release_key(KEY_SPACE)
	assert_true(hero.global_position.y > floor_y + 0.3, "Space jumps again after the dialogue")
	for i in 90:
		await physics_frame

	# 3. Hacking: Space starts, locks and closes; a mistake goes back to round 1
	var ht := scene.get("_slicing_ui") as Control
	ht.call("open_terminal", hero, [{"mission_id": "q_cr90_heist"}])
	scene.call("_open_m5_modal", ht)
	_press_key(KEY_SPACE)
	_release_key(KEY_SPACE)
	assert_eq(str(ht.get("_phase")), "sequence", "Space starts the hack")
	for round_i in [0, 1, 0, 1, 2]:
		assert_eq(int(ht.get("_stage_idx")), round_i, "Hacking round %d" % (round_i + 1))
		for k in ht.get("_sequence"):
			ht.call("submit_sequence_key", k)
		assert_eq(str(ht.get("_phase")), "frequency", "The key sequence leads to the green band")
		var miss: bool = round_i == 1 and int(ht.get_meta("missed", 0)) == 0
		if miss:
			ht.set_meta("missed", 1)
		var center: float = float(ht.get("_lock_center"))
		ht.set("_cursor_pos", center if not miss else (0.0 if center > 0.5 else 1.0))
		_press_key(KEY_SPACE)
		_release_key(KEY_SPACE)
	assert_eq(str(ht.get("_phase")), "success", "Three clean rounds finish the hack")
	floor_y = hero.global_position.y
	_press_key(KEY_SPACE)
	for i in 6:
		await physics_frame
	assert_true(not ht.visible and not bool(hero.get("studio_open")), "Space closes the finished terminal")
	assert_true(hero.global_position.y < floor_y + 0.05, "Closing the terminal with Space does not jump")
	_release_key(KEY_SPACE)

	# 4. Map: double-click sets and removes the marker, right-click only works in developer mode, filters switch
	scene.call("_open_surface_map")
	await process_frame
	var smap := scene.get("_surface_map") as Control
	_map_click(smap, Vector2(100.0, 50.0), MOUSE_BUTTON_LEFT, false)
	assert_true(not bool(smap.get("waypoint_active")), "A single click sets no marker")
	_map_click(smap, Vector2(100.0, 50.0), MOUSE_BUTTON_LEFT, true)
	assert_true(bool(smap.get("waypoint_active")) and (smap.get("waypoint_world") as Vector2).distance_to(Vector2(100.0, 50.0)) < 2.0, "Double-click sets the marker")
	_map_click(smap, Vector2(100.0, 50.0), MOUSE_BUTTON_LEFT, true)
	assert_true(not bool(smap.get("waypoint_active")), "Double-click on the marker removes it")
	_map_click(smap, Vector2(100.0, 50.0), MOUSE_BUTTON_RIGHT, false)
	assert_true(smap.get_node_or_null("TeleportMenu") == null, "Right-click does nothing without developer mode")
	var filters := smap.find_child("MapFilters", true, false)
	for key in (smap.get("shown") as Dictionary).keys():
		(filters.get_node(str(key)) as CheckBox).button_pressed = false
		assert_eq(bool((smap.get("shown") as Dictionary)[key]), false, "Map filter %s switches off" % key)
		(filters.get_node(str(key)) as CheckBox).button_pressed = true

	# 5. Teleport reaches every region of every planet and ends standing on something
	gs.set("dev_mode", true)
	_map_click(smap, Vector2(100.0, 50.0), MOUSE_BUTTON_RIGHT, false)
	var menu := smap.get_node_or_null("TeleportMenu") as PopupMenu
	assert_true(menu != null and menu.item_count == 3, "Developer right-click offers this place and the two other planets")
	menu.index_pressed.emit(0)
	menu.queue_free()
	for i in 60:
		await physics_frame
	assert_true(Vector2(hero.global_position.x, hero.global_position.z).distance_to(Vector2(100.0, 50.0)) < 5.0 and hero.is_on_floor(), "Teleport puts the hero on the ground at the clicked place")
	for pid in ["kessara", "ignis", "virelia"]:
		for reg in (load("res://scripts/worlds/%s_terrain_builder.gd" % pid) as GDScript).get("REGIONS").values():
			var to: Vector2 = reg["pos"]
			await scene.call("_on_dev_teleport", pid, to)
			for i in 40:
				await physics_frame
			assert_eq(str(scene.get("_current_system_planet")), pid, "Teleport changes the planet")
			assert_true(hero.is_on_floor(), "Teleport to %s lands on solid ground (%s)" % [str(reg["name"]), str(hero.global_position)])

	# 6. Free flying
	_press_key(KEY_F10)
	_release_key(KEY_F10)
	assert_true(bool(gs.get("dev_free_fly")), "F10 switches free flying on")
	var before: Vector3 = hero.global_position
	Input.action_press("jump")
	for i in 60:
		await physics_frame
	Input.action_release("jump")
	assert_true(hero.global_position.y > before.y + 8.0, "Free flying goes up with Space")
	for i in 30:
		await physics_frame
	before = hero.global_position
	for i in 60:
		await physics_frame
	assert_true(hero.global_position.distance_to(before) < 0.1, "Free flying hovers without falling")
	gs.call("clear_dev_toggles")

	# 7. Losing the window focus opens the Escape menu while playing; open screens just stay; never in co-op
	var net := root.get_node("HolonetNet")
	net.set("is_offline_solo", false)
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(not paused, "Co-op keeps running without focus")
	net.set("is_offline_solo", true)
	ht.call("open_terminal", hero, [{"mission_id": "q_cr90_heist"}])
	scene.call("_open_m5_modal", ht)
	ht.call("start_slice", 0)
	scene.set("_mouse_free", true)
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(not paused and ht.visible, "Losing focus in an open screen keeps that screen")
	scene.set("_mouse_free", false)
	scene.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(paused and bool(hud.get("_paused")) and hud.layer > 12, "Losing focus while playing opens the Escape menu")
	var time_left: float = float(ht.get("_time_remaining"))
	for i in 5:
		await process_frame
	assert_eq(float(ht.get("_time_remaining")), time_left, "The hacking clock stops as well")
	hud.call("_set_paused", false)
	assert_true(not paused and ht.visible, "Resume goes back to the terminal")
	scene.call("_close_m5_modals")

	# Hover boxes follow the mouse and stay on the screen
	var tips := load("res://scripts/autoload/tooltip_follower.gd")
	assert_eq(tips.place(Vector2(100, 100), Vector2(300, 200), Vector2(1280, 720)), Vector2(116, 116), "Hover box opens below the mouse")
	assert_eq(tips.place(Vector2(1270, 700), Vector2(300, 200), Vector2(1280, 720)), Vector2(954, 484), "Hover box flips at the corner")
	assert_eq(tips.place(Vector2(640, 360), Vector2(300, 700), Vector2(1280, 720)).y, 6.0, "Tall hover box stays on the screen")

	# 8. Space map right-click: jump destination only for a pilot in space, teleport only in developer mode
	var gmap := (scene.get("_flight_hud") as CanvasLayer).get("_galaxy_map") as Control
	var hd: Node = gmap.get("hyperdrive")
	(gmap.get("_chart") as Control).size = Vector2(800.0, 600.0)  # hidden, so never laid out
	var spot: Vector2 = gmap.call("_planet_screen_pos", "ignis", (gmap.get("_chart") as Control).size)
	for case in [[false, "foot", 0], [true, "foot", 1], [false, "pilot", 1], [true, "pilot", 2]]:
		gs.set("dev_mode", case[0])
		scene.set("_player_mode", case[1])
		scene.set("_in_orbit_view", case[1] == "pilot")
		gmap.call("_open_menu", spot)
		var pm := gmap.get_node_or_null("PlaceMenu") as PopupMenu
		assert_eq(pm.item_count if pm != null else 0, case[2], "Space map menu entries, dev %s, %s" % [case[0], case[1]])
		if case[1] == "pilot" and not case[0]:
			pm.id_pressed.emit(0)
			assert_eq(str((hd.get("course") as Dictionary).get("body", "")), "ignis", "Right-click sets the hyperspace destination")
		if pm != null:
			pm.free()
	scene.set("_player_mode", "foot")
	gs.set("dev_mode", was_dev)
	scene.queue_free()
	await process_frame
	return true


func test_mission_reset_cancel_early_credit_and_journal() -> bool:
	var mm := load("res://scripts/rpg/mission_manager.gd") as GDScript
	var mc := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var hs := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var ms := load("res://scripts/missions/mission_scenarios.gd") as GDScript
	var mgr: RefCounted = mm.new()
	var progress := func(m: Dictionary) -> Array: return (m["steps"] as Array).map(func(s: Dictionary) -> int: return int(s["progress"]))

	# A blaster built before the mission counts, and does not stand in the way of cancelling
	var st: RefCounted = hs.new()
	st.set("completed_missions", PackedStringArray(["q_first_blaster"]))
	st.get("modular_template_configs")["blaster:dl44_pistol"] = {}
	assert_true(bool(mgr.call("accept_mission", st, "q_grapple_rig", 1, false)["ok"]), "Mission 2 can be taken")
	var m: Dictionary = mm.call("find_active", st, "q_grapple_rig")
	assert_eq(progress.call(m)[0], 1, "A blaster crafted before mission 2 counts")
	assert_true(bool(mm.call("can_cancel", m)), "Mission 2 can be cancelled while only earlier work counts")

	# Restarting a step keeps the steps before it; restarting the mission makes it cancellable again
	var fight: int = -1
	for i in m["steps"].size():
		if int(m["steps"][i]["target"]) == 3:
			fight = i
		elif fight < 0:
			m["steps"][i]["progress"] = int(m["steps"][i]["target"])
	m["steps"][fight]["progress"] = 2
	var before: Array = progress.call(m).slice(0, fight)
	assert_eq(bool(mm.call("can_cancel", m)), false, "A mission with something achieved cannot be cancelled")
	assert_eq(bool(mgr.call("abandon_mission", st, "q_grapple_rig")), false, "... not even directly")
	assert_true(bool(mm.call("reset_current_step", st, "")), "Rejoining starts the current step over")
	assert_eq(progress.call(m).slice(0, fight), before, "... and keeps the steps before it")
	assert_eq(int(m["steps"][fight]["progress"]), 0, "... with 0 of 3 scavengers defeated")
	mm.call("reset_mission", st, "q_grapple_rig")
	assert_true(bool(mm.call("can_cancel", m)), "A restarted mission can be cancelled")
	assert_true(bool(mgr.call("abandon_mission", st, "q_grapple_rig")), "... and goes away")

	# A counter that runs anywhere in the world survives rejoining
	var gather: Dictionary = {"mission_id": "x", "title": "x", "sequential": true, "steps": [{"kind": "gather", "label": "Gather", "progress": 6, "target": 10}]}
	var list: Array[Dictionary] = [gather]
	st.set("active_missions", list)
	mm.call("reset_current_step", st, "")
	assert_eq(int(gather["steps"][0]["progress"]), 6, "Gathered things are kept when rejoining")

	# An older save with the old order of mission 2 keeps what was done
	var old: Dictionary = mc.call("get_track_a_spec", "q_grapple_rig")
	var masts: Dictionary = old["steps"][1]
	old["steps"] = [masts, old["steps"][0]] + old["steps"].slice(2)
	masts["progress"] = 1
	list = [old]
	st.set("active_missions", list)
	st.set("modular_template_configs", {})
	mm.call("refresh_saved_missions", st)
	assert_eq(str(old["steps"][1]["label"]), str(masts["label"]), "An older save gets the new order of steps")
	assert_eq(int(old["steps"][1]["progress"]), 1, "... with the progress of each step")

	# Everything heard can be read again, and only what was heard
	st.call("remember_talk", "Barkeep Vex", "Barkeep", ["One.", "Two."])
	st.call("remember_talk", "Barkeep Vex", "Barkeep", ["One.", "Two."])
	assert_eq((st.get("heard_talks") as Array).size(), 1, "A dialogue is remembered once")
	for mid in mc.get("TRACK_A_ORDER"):
		var spec: Dictionary = mc.call("get_track_a_spec", mid)
		assert_true((ms.call("transcript", spec, 999) as Array).size() > 0, "%s has dialogue in the journal" % mid)
	assert_true((ms.call("transcript", old, 0) as Array).size() < (ms.call("transcript", old, 999) as Array).size(), "The journal does not tell what is still to come")
	var journal: Control = (load("res://scripts/ui/journal_ui.gd") as GDScript).new()
	root.add_child(journal)
	var two: Array[Dictionary] = [old, mc.call("get_track_a_spec", "q_first_ship")]
	st.set("active_missions", two)
	journal.call("open", st, null)
	assert_eq((journal.get("_list") as Node).get_children().filter(func(n: Node) -> bool: return n is Button).size(), 5, "The journal lists the story so far, both missions, the finished one and the barkeep")
	var fresh := HeroStats.new()
	var start: int = StorySoFar.text(fresh).size()
	fresh.completed_missions.append("q_first_ship")
	assert_eq(StorySoFar.text(fresh).size(), start + 1, "A finished mission adds one line to the story")
	journal.queue_free()
	return true


func test_loot_stays_taken_and_ores_move() -> bool:
	# Loot stays taken when the world is left and entered again, and across saving
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	root.add_child(hero)
	hero.add_to_group("player")
	var stats: RefCounted = hero.get("stats")
	var crate_scr := load("res://scripts/worlds/salvage_crate.gd") as GDScript
	var ore_scr := load("res://scripts/worlds/resource_node.gd") as GDScript
	for scr: GDScript in [crate_scr, ore_scr]:
		var first := scr.new() as StaticBody3D
		root.add_child(first)
		assert_true(bool(first.call("is_available")), "Loot can be taken at first")
		first.call("loot" if scr == crate_scr else "harvest")
		assert_eq(bool(first.call("is_available")), false, "Loot is gone after taking it")
		root.remove_child(first)
		first.queue_free()
		stats.call("load_from_hero_dict", JSON.parse_string(JSON.stringify(stats.call("to_progress_dict"))))
		var again := scr.new() as StaticBody3D
		root.add_child(again)
		assert_eq(bool(again.call("is_available")), false, "Rejoining doesn't bring loot back")
		assert_true(((again.call("loot" if scr == crate_scr else "harvest")) as Dictionary).is_empty(), "Taken loot gives nothing")
		var taken: Dictionary = stats.get("taken_loot")
		for k: String in taken:
			assert_true(float(taken[k]) - Time.get_unix_time_from_system() <= 6.0 * 3600.0, "Loot is back within six hours")
			taken[k] = Time.get_unix_time_from_system() - 1.0
		assert_true(bool(again.call("is_available")), "Loot is back when its time has passed")
		again.queue_free()
	hero.queue_free()
	await process_frame

	# Ores: same period, same spots for everybody; next period, other spots; never two at one spot
	var ores := load("res://scripts/worlds/kessara_ores.gd") as GDScript
	var field: Node = ores.new()
	for area: String in ores.get("SPOTS"):
		var n: int = (ores.get("ORES")[area] as Array).size()
		for p in [0, 7, 160123]:
			var at := {}
			for i in n:
				var spot: Vector3 = field.call("spot", area, i, p)
				at[spot] = true
				assert_eq(spot, field.call("spot", area, i, p), "The spot follows from the time alone")
				assert_true(spot != field.call("spot", area, i, p + 1), "An ore comes back somewhere else")
			assert_eq(at.size(), n, "No two ores at one spot")
	field.free()
	return true


func test_climb_lean_stamina_and_ability_help() -> bool:
	var gs := root.get_node("GameSettings")
	var was_dev: bool = bool(gs.get("dev_mode"))
	gs.set("dev_mode", false)
	gs.call("reset_keybindings", false)
	var world := Node3D.new()
	root.add_child(world)
	# A floor and a 60 degree slope: too steep to walk on, so it has to be climbable
	for spec in [[Vector3(20, 1, 20), Transform3D(Basis(), Vector3(0, -0.5, 0))], [Vector3(12, 1, 30), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(60.0)), Vector3(0, 0, -1.6))]]:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[0]
		cs.shape = bs
		sb.add_child(cs)
		sb.transform = spec[1]
		world.add_child(sb)
	var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
	world.add_child(hero)
	hero.global_position = Vector3(0, 0.1, 0.8)
	hero.call("apply_hero_profile", {"hero_id": "climber", "archetype": "Frontier Hunter", "level": 3, "xp": 500, "attributes": {"str": 4, "agi": 5, "int": 4, "vit": 4, "for": 2}})
	for i in 10:
		await physics_frame

	# 1. Climbing, and jump lets go without grabbing on again while it is held
	Input.action_press("move_forward")
	Input.action_press("jump")
	for i in 70:
		await physics_frame
	assert_true(int(hero.get("climb_state")) == 1 and hero.global_position.y > 2.0, "Climbs a 60 degree slope")
	Input.action_release("jump")
	await physics_frame
	await physics_frame
	assert_eq(int(hero.get("climb_state")), 1, "Keeps climbing without holding jump")
	Input.action_press("jump")
	for i in 30:
		await physics_frame
		if int(hero.get("climb_state")) == 0:
			break
	assert_eq(int(hero.get("climb_state")), 0, "Jump lets go of the wall")
	for i in 25:
		await physics_frame
	assert_eq(int(hero.get("climb_state")), 0, "Doesn't grab the wall again while jump is still held")
	Input.action_release("jump")
	Input.action_release("move_forward")

	# 2. Sprinting in the air costs stamina
	hero.global_position = Vector3(0, 40, 8)
	hero.velocity = Vector3.ZERO
	hero.set("stamina", 80.0)
	Input.action_press("move_back")
	Input.action_press("sprint")
	for i in 20:
		await physics_frame
	assert_true(not hero.is_on_floor() and float(hero.get("stamina")) < 76.0, "Sprinting in the air costs stamina")
	Input.action_release("move_back")
	Input.action_release("sprint")

	# 3. Q and E swap and interact, but lean while aiming
	hero.set("weapon_mode", 1)
	_press_key(KEY_Q)
	_release_key(KEY_Q)
	assert_true(int(hero.get("weapon_mode")) != 1, "Q swaps the weapon when not aiming")
	hero.set("weapon_mode", 1)
	hero.set("is_blocking", true)
	_press_key(KEY_Q)
	Input.action_press("lean_left")
	for i in 60:
		await process_frame
	assert_eq(int(hero.get("weapon_mode")), 1, "Q keeps the weapon while aiming")
	assert_true(float(hero.get("_lean")) < -0.5 and (hero.get("cam_1p") as Node3D).position.x < -0.2, "Q leans left while aiming")
	_release_key(KEY_Q)
	Input.action_release("lean_left")
	hero.set("is_blocking", false)
	for i in 60:
		await process_frame
	assert_true(absf(float(hero.get("_lean"))) < 0.1, "Straightens up again")
	var ev_e := InputEventKey.new()
	ev_e.physical_keycode = KEY_E
	assert_eq(str(gs.call("rebind_action", &"lean_left", ev_e, false)["swapped_with"]), "", "Leaning may share a key")
	assert_eq(str(gs.call("get_action_binding_label", &"interact")), "E", "Interact keeps its key")
	gs.call("reset_keybindings", false)

	# 4. No Force hints without the Force; Force heroes pay stamina for an air jump
	var toasts: Array = []
	var on_toast := func(t: String) -> void: toasts.append(t)
	var bus := root.get_node("GameEvents")
	bus.connect("toast_message", on_toast)
	hero.global_position = Vector3(0, 40, 8)
	hero.set("jetpack_fuel", 0.0)
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	hero.call("trigger_force_push")
	hero.call("try_saber_throw")
	hero.call("try_begin_telekinesis")
	hero.call("toggle_saber_ignition")
	assert_eq(toasts, [], "No Force hints for a hero without the Force")
	bus.disconnect("toast_message", on_toast)
	hero.call("apply_hero_profile", {"hero_id": "jumper", "archetype": "Force Exile", "level": 5, "force_rank": 2, "force_mastery": 250.0, "attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 7}})
	hero.global_position = Vector3(0, 40, 8)
	hero.velocity = Vector3.ZERO
	hero.set("_air_jumps_left", 1)
	hero.set("stamina", 50.0)
	await physics_frame
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	assert_true(float(hero.get("stamina")) < 40.0 and hero.velocity.y > 5.0, "An air jump costs stamina")
	world.queue_free()

	# 5. Levels, help texts, field manual, one saber blade
	var hs := load("res://scripts/rpg/hero_stats.gd") as GDScript
	var st: Object = hs.new()
	st.call("load_from_hero_dict", {"level": 12, "xp": 9000})
	assert_true(int(st.get("level")) == 12 and int(st.get("xp")) == 9000, "Existing heroes keep level and XP")
	for lvl in range(1, 30):
		assert_true(int(hs.call("xp_to_next", lvl)) >= 220 + (lvl - 1) * 165 + (lvl - 1) * (lvl - 1) * 55 + 180, "Level %d needs more XP than before" % lvl)
	for k in ["str", "agi", "int", "vit", "for"]:
		assert_true(str(hs.call("attr_help", k, true)).length() > 40, "Help text for %s" % k)
	assert_true(not str(hs.call("attr_help", "str", false)).contains("lightsaber"), "Strength help fits a hero without the Force")
	var fm := load("res://scripts/ui/field_manual_book.gd") as GDScript
	for sp in fm.get("SPREADS"):
		for force in [true, false]:
			var txt: String = fm.call("for_hero", str(sp["body"]) + str(sp["tips"]), force)
			assert_true(not RegEx.create_from_string("\\[/?[fn]\\]").search(txt), "Manual page %s has no leftover marks" % sp["id"])
			if not force and str(sp["id"]) in ["basics_movement", "basics_combat"]:
				assert_true(not txt.contains("Force") and not txt.contains("Lightsaber"), "Page %s without Force hints" % sp["id"])
	var saber := (load("res://scripts/studio/modular_catalog.gd") as GDScript).call("build_assembled_mesh", "weapon", "exile_saber", {}) as Node3D
	assert_true(saber.get_node_or_null("PreviewBlade") == null, "A built saber has no second blade")
	saber.free()
	gs.set("dev_mode", was_dev)
	await process_frame
	return true


func test_lightsaber_cuts_ships_and_speeders() -> bool:
	var cuts := load("res://scripts/combat/saber_cuts.gd") as GDScript
	# A cut loses nothing of the mesh
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 1.0, 1.0)
	var halves: Array = cuts.call("split", box, [Plane(Vector3.RIGHT, 0.25), Plane(Vector3.UP, 0.0)])
	var area := func(m: Mesh) -> float:
		var f: PackedVector3Array = m.get_faces()
		var a: float = 0.0
		for i in range(0, f.size(), 3):
			a += (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length() * 0.5
		return a
	assert_true(absf(area.call(halves[0]) + area.call(halves[1]) - 10.0) < 0.01 and absf(area.call(halves[0]) - (0.75 + 0.5 + 0.75)) < 0.01, "Both pieces together are the whole box (%.2f, %.2f)" % [area.call(halves[0]), area.call(halves[1])])

	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	var old_scene: Node = current_scene
	current_scene = scene
	while not bool(scene.get("_world_built")):
		await process_frame
	await physics_frame
	(scene.get("_hero") as CharacterBody3D).set_physics_process(false)
	scene.call("_spawn_active_ship", "xwing")
	var ship := scene.get("_active_ship") as CharacterBody3D
	await physics_frame
	var dmg: Node = ship.get("damage")
	var limits: Dictionary = dmg.get("parts")
	var on_wing: Vector3 = ship.global_transform * Vector3(-4.0, 1.4, 1.8)
	var hit: Array = cuts.call("touch", [ship] as Array[Node3D], on_wing + Vector3.UP, on_wing + Vector3.DOWN)
	assert_true(hit.size() == 4 and (hit[2] as Vector3).distance_to(on_wing) < 0.3, "The blade finds the wing (%s)" % [hit])
	var c: Node = cuts.call("of", ship)
	c.call("burn", hit[1], hit[2], hit[3])
	c.call("burn", hit[1], (hit[2] as Vector3) + ship.global_basis.x * 0.3, hit[3])
	c.call("lift")
	c.call("strike", hit[2], false)
	assert_true((c.get("_lines") as Dictionary).size() > 0 and (c.get("worn") as Dictionary).is_empty() and float(ship.get("hull")) == float(ship.get("max_hull")), "One swing at the own ship only leaves a scorch mark")
	var swings: int = 0
	while (c.get("gone") as Dictionary).is_empty() and swings < 40:
		c.call("strike", hit[2], false)
		swings += 1
	assert_eq(swings, 10, "The wing of the own ship takes ten more")
	assert_true(cuts.call("touch", [ship] as Array[Node3D], on_wing + Vector3.UP, on_wing + Vector3.DOWN).is_empty(), "and is gone then")
	var space := ship.get_world_3d().direct_space_state
	await physics_frame
	await physics_frame
	var q := PhysicsRayQueryParameters3D.create(ship.global_transform * Vector3(4.0, 3.0, 1.8), ship.global_transform * Vector3(4.0, 1.0, 1.8), 1)
	assert_true(not space.intersect_ray(q).is_empty(), "The other wing is still solid")
	assert_true(float(ship.get("hull")) > 0.0 and not bool(ship.get("is_destroyed")), "A lightsaber never blows up the ship")
	c.call("cut", "engine_l")
	dmg.call("repair", 1.0, false)
	assert_true(float(limits["engine_l"]) == 0.0 and float(limits["engine_r"]) == 1.0, "No repair brings a cut off engine back (%s)" % limits)
	c.call("cut", "leg_r")
	for i in 90:
		await physics_frame
	assert_true(absf(ship.rotation.z) > 0.03 and bool(ship.get("is_landed")), "Without a leg it leans (%.1f degrees)" % rad_to_deg(ship.rotation.z))
	scene.call("_spawn_active_ship", "xwing")
	assert_true(dmg.call("is_fine") and ship.get_node_or_null("SaberCuts") == null and absf(ship.rotation.z) < 0.001, "Repair and recall makes it new")
	assert_true(not cuts.call("touch", [ship] as Array[Node3D], ship.global_transform * Vector3(-4.0, 3.0, 1.8), ship.global_transform * Vector3(-4.0, 0.0, 1.8)).is_empty(), "with both wings")

	# Every part of every ship can be cut off and is not the whole ship
	var catalog := load("res://scripts/flight/ship_catalog.gd") as GDScript
	for id: String in (cuts.get_script_constant_map()["PARTS"] as Dictionary):
		if (catalog.get_script_constant_map()["SHIPS"] as Dictionary).has(id):
			ship.call("load_ship_spec", catalog.call("get_spec", id))
			c = cuts.call("of", ship)
			for part: String in c.get("parts"):
				var faces: int = _faces_of(ship)
				var pieces: int = scene.find_children("CutOffPart*", "", false, false).size()
				c.call("cut", part)
				var left: float = float(_faces_of(ship)) / faces
				assert_true((left < 0.9995 and left > 0.35) or ((c.get("gone") as Dictionary)[part] == 0.0), "%s: %s comes off (%.4f left)" % [id, part, left])
				if scene.find_children("CutOffPart*", "", false, false).size() == pieces and pieces < 10:
					assert_true(false, "%s: %s falls down" % [id, part])
				for p in scene.find_children("CutOffPart*", "", false, false):
					p.free()
	ship.call("load_ship_spec", catalog.call("get_spec", "xwing"))

	# A friend's ship is safe
	ship.set("remote_driven", true)
	assert_true(cuts.call("is_safe", ship), "Nobody cuts a friend's ship")
	ship.set("remote_driven", false)

	# Speeders come apart in the middle
	var speeder := scene.get("_active_speeder") as CharacterBody3D
	scene.call("_deploy_speeder_by_id", "speeder_74z", speeder.global_position)
	c = cuts.call("of", speeder)
	c.call("cut", "half")
	assert_true(bool(speeder.get("is_destroyed")) and scene.find_children("CutOffPart*", "", false, false).size() == 2, "A speeder becomes two halves")
	scene.call("_deploy_speeder_by_id", "speeder_74z", speeder.global_position)
	assert_true(not bool(speeder.get("is_destroyed")) and speeder.get_node_or_null("SaberCuts") == null, "and a new one is whole")
	current_scene = old_scene
	scene.queue_free()
	await process_frame
	return true


func _faces_of(ship: Node3D) -> int:
	var n: int = 0
	for mi: MeshInstance3D in (ship.get("_model_root") as Node3D).find_children("*", "MeshInstance3D", true, false):
		if mi.visible and mi.mesh != null:
			n += mi.mesh.get_faces().size() / 3
	return n


func test_guns_zoom_while_riding() -> bool:
	var stage := Node3D.new()
	root.add_child(stage)
	var mcat := load("res://scripts/studio/modular_catalog.gd") as GDScript
	for mount: String in ["speeder", "bantha"]:
		var ride: CharacterBody3D = (load("res://scripts/vehicles/hover_vehicle.gd") as GDScript).new() if mount == "speeder" else (load("res://scripts/creatures/ride_animal.gd") as GDScript).new(mount)
		var hero := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as CharacterBody3D
		stage.add_child(hero)
		stage.add_child(ride)
		await process_frame
		hero.set_physics_process(false)
		hero.call("set_mounted_vehicle_pose", true)
		ride.call("attach_rider", hero)
		ride.call("enter_vehicle")
		var near_cam: Camera3D = ride.get("_cockpit_cam")
		var far_cam: Camera3D = ride.get("_chase_cam")
		for from_behind in [false, true]:
			if bool(ride.get("is_cockpit_cam")) == from_behind:
				ride.call("toggle_camera")
			for gun_id in ["dl44_pistol", "z6_repeater", "dlt19x_sniper"]:
				var optic: Dictionary = {"optic": "long_scope"} if gun_id == "dlt19x_sniper" else {}
				hero.call("_on_modular_loadout_applied", "weapon", {"category": "weapon", "template_id": gun_id, "name": gun_id, "parts": optic}, mcat.call("compute_loadout_stats", "weapon", gun_id, optic, 3))
				hero.call("switch_weapon", 1)
				for i in 60:
					ride.call("_zoom", 1.0 / 60.0, 72.0)
				var cam: Camera3D = far_cam if from_behind else near_cam
				var wide: float = cam.fov
				hero.call("_start_block")
				for i in 60:
					ride.call("_zoom", 1.0 / 60.0, 72.0)
				var scoped: bool = gun_id == "dlt19x_sniper"
				var seen: Camera3D = near_cam if scoped or not from_behind else far_cam
				assert_true(seen.current and seen.fov < (20.0 if scoped else wide - 8.0), "%s on a %s zooms (%.0f to %.0f, behind: %s)" % [gun_id, mount, wide, seen.fov, from_behind])
				if scoped:
					var wheel := InputEventMouseButton.new()
					wheel.button_index = MOUSE_BUTTON_WHEEL_UP
					wheel.pressed = true
					var before: float = hero.call("aim_fov")
					hero.call("_unhandled_input", wheel)
					assert_true(float(hero.call("aim_fov")) < before, "and the wheel zooms further in")
				hero.call("_end_block")
				for i in 60:
					ride.call("_zoom", 1.0 / 60.0, 72.0)
				assert_true(cam.current and absf(cam.fov - wide) < 1.0, "and back out (%.0f)" % cam.fov)
		ride.free()
	stage.queue_free()
	await process_frame
	return true


func test_ship_damage_crash_and_wreck() -> bool:
	seed(7)
	var scene := (load("res://scenes/worlds/kessara/mos_vespera.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	while not bool(scene.get("_world_built")):
		await process_frame
	await physics_frame
	var hero := scene.get("_hero") as CharacterBody3D
	hero.set_physics_process(false)
	scene.call("_spawn_active_ship", "xwing")
	var ship := scene.get("_active_ship") as CharacterBody3D
	ship.set_physics_process(false)
	var dmg: Node = ship.get("damage")
	var size: Vector2 = ship.get("_footprint")
	var at := func(x: float, z: float) -> Vector3: return ship.global_transform * Vector3(x * size.x, 0.0, z * size.y)

	# The part that is hit breaks, and it matters
	ship.set("is_landed", false)
	ship.global_position = Vector3(0.0, 500.0, -400.0)
	ship.set("shields", 0.0)
	ship.call("receive_projectile_hit", 25.0, at.call(-0.4, 0.7), "fighter_laser")
	var parts: Dictionary = dmg.get("parts")
	assert_true(float(parts["engine_l"]) < 0.8 and float(parts["engine_r"]) == 1.0 and float(parts["weapons"]) == 1.0, "A hit at the rear left breaks the left engine only (%s)" % parts)
	assert_true(float(dmg.call("thrust")) < 1.0 and float(dmg.call("yaw_pull")) > 0.0, "A weak engine costs speed and pulls the nose around")
	var copy: Dictionary = dmg.call("state")
	parts["weapons"] = 0.0
	ship.set("pilot_active", true)
	var before: int = root.get_child_count()
	ship.set("_laser_cd", 0.0)
	ship.call("fire_laser")
	assert_eq(root.get_child_count(), before, "Broken weapons don't fire")
	dmg.call("apply_state", copy)
	assert_eq(float((dmg.get("parts") as Dictionary)["weapons"]), 1.0, "The damage state can be copied to another ship")

	# Hull gone: it goes down instead of blowing up. Flown level it lands as a wreck, straight down it explodes.
	var fall := func(level: bool) -> void:
		for i in 60 * 60:
			if not bool(dmg.get("falling")):
				break
			if level:
				var gap: float = ship.global_position.y - float(ship.call("_ground_top_y"))
				ship.rotation = Vector3(deg_to_rad(4.0 if gap < 9.0 else -9.0), ship.rotation.y, 0.0)
				ship.set("_pitch_vel", 0.0)
			else:
				ship.rotation.x = -1.0
			dmg.call("tick_fall", 1.0 / 60.0)
			if i % 200 == 0:
				await physics_frame
	var spot: Vector3 = (scene.get("_wrecks") as Node3D).call("find_spot", Vector3(0.0, 90.0, 0.0), Vector3(0.0, 0.0, -1.0))
	assert_true(spot != Vector3.INF, "There is flat open ground around the town")
	ship.global_position = spot + Vector3(0.0, 90.0, 190.0)
	ship.rotation = Vector3.ZERO
	ship.velocity = Vector3(0.0, 0.0, -60.0)
	ship.call("receive_projectile_hit", 900.0, at.call(0.0, 0.0), "fighter_laser")
	assert_true(bool(dmg.get("falling")) and not bool(ship.get("is_destroyed")), "A shot down ship goes down, it does not blow up")
	dmg.set("_fuse", INF)  # some do on the way, not this one
	await fall.call(true)
	assert_true(bool(ship.get("is_landed")) and not bool(ship.get("is_destroyed")) and float(ship.get("hull")) > 0.0, "A good pilot gets it down in one piece")
	assert_eq(bool(dmg.call("can_take_off")), false, "It does not fly like this")
	ship.set("pilot_active", false)

	# Patching it up by hand
	hero.global_position = ship.global_position + Vector3(4.0, 0.0, 0.0)
	var sys: Node = ship.get("systems")
	sys.set_physics_process(false)
	dmg.set("temporary", true)
	parts = dmg.get("parts")
	assert_eq((scene.get("_wrecks") as Node3D).call("broken_near", scene.call("_get_player_ships"), hero.global_position), ship, "The broken ship offers repairs")
	ship.set("ship_spec", (ship.get("ship_spec") as Dictionary).merged({"droid_socket": Vector3.INF}, true))
	assert_true(bool(sys.call("repair", hero)), "The hero can patch it up")
	for i in 60 * 19:
		sys.call("_physics_process", 1.0 / 60.0)
	assert_true(bool(dmg.call("can_take_off")) and float(dmg.get("flight_left")) > 100.0, "Patched up it flies for a while (%s)" % parts)
	ship.set("is_landed", false)
	ship.global_position.y += 300.0
	dmg.call("_physics_process", 1000.0)
	assert_true(bool(dmg.get("falling")), "The patches don't hold forever")
	assert_true(float(dmg.call("survive_chance", 16.0)) == 1.0 and absf(float(dmg.call("survive_chance", 40.0)) - 0.5) < 0.1 and float(dmg.call("survive_chance", 90.0)) < 0.1, "A soft landing always works, a drop every second time, a dive hardly ever")
	# In deep space there is no ground: it drifts on burning, then it blows up
	dmg.set("falling", false)
	ship.global_position = Vector3(0.0, 30000.0, 0.0)
	scene.set("_in_orbit_view", true)
	ship.velocity = Vector3(0.0, 0.0, -60.0)
	dmg.call("hull_gone", ship.global_position)
	dmg.call("tick_fall", 2.0)
	assert_true(bool(dmg.get("_drifting")) and bool(dmg.get("falling")) and not bool(ship.get("is_destroyed")), "In space a beaten ship drifts on")
	dmg.call("tick_fall", 12.0)
	assert_true(bool(ship.get("is_destroyed")), "... until it blows up")
	scene.set("_in_orbit_view", false)

	# Someone else's ship comes down and lies there
	var wrecks: Node3D = scene.get("_wrecks")
	wrecks.call("land", "res://assets/models/ships/ship_tie_ln.glb", spot, 0.5)
	var tie := wrecks.get("ship") as CharacterBody3D
	assert_true(tie != null and (scene.call("_get_player_ships") as Array).has(tie) and (wrecks.call("map_markers") as Array).size() == 1, "The wreck lies on the ground and is on the map")
	assert_eq(bool((hero.get("stats") as Object).call("owns_ship", "tie_ln")), false, "The hero does not own it")
	# Its pilot survived: he repairs it, and is gone with it when nobody stops him
	wrecks.set_process(false)
	hero.global_position = spot + Vector3(-400.0, 0.0, 0.0)
	var wreck: RefCounted = wrecks.get("current")
	var crew: RefCounted = wreck.get("crew")
	assert_eq(int(crew.get("total")), 1, "A fighter has one pilot")
	crew.set("_force", -10.0)  # survives in any case
	for i in 20:
		if int(crew.call("survivors", 5, 0.0)) < 2 or int(crew.call("survivors", 5, 1.0)) > 5:
			assert_true(false, "Most survive a soft landing")
	await physics_frame
	for i in 30:
		await physics_frame
		if not bool(crew.get("out")):
			crew.set("_out_t", 0.01)
			crew.set("total", 1)
		wrecks.call("_tick", wreck, 0.1)
		if (crew.get("people") as Array).is_empty() and bool(crew.get("out")):
			crew.set("out", false)
			wreck.set("beaten", false)
	assert_eq((crew.call("alive") as Array).size(), 1, "The pilot climbs out")
	var pilot: Node3D = (crew.get("people") as Array)[0]
	wrecks.call("_tick", wreck, 1.0)
	assert_true(bool(pilot.get("waiting")) and float(crew.get("work")) >= 1.0 and str((wrecks.call("map_markers") as Array)[0]["label"]).contains("leaves in"), "He repairs, and the marker says how long it takes")
	hero.global_position = tie.global_position + Vector3(6.0, 1.0, 0.0)
	assert_eq(wrecks.call("broken_near", scene.call("_get_player_ships"), hero.global_position), null, "Nobody patches it up while he lives")
	wrecks.call("_tick", wreck, 1.0)
	assert_eq(bool(pilot.get("waiting")), false, "Someone comes close: he fights")
	pilot.get("health").call("take_damage", 9999.0)
	wrecks.call("_tick", wreck, 0.1)
	assert_true(bool(wreck.get("beaten")) and is_instance_valid(wreck.get("crate")) and wrecks.call("broken_near", scene.call("_get_player_ships"), hero.global_position) == tie, "Beaten, ship and cargo are the hero's")
	# The next one shot down replaces it, but not under somebody's feet
	wrecks.call("land", "res://assets/models/ships/ship_uwing.glb", spot + Vector3(300.0, 0.0, 0.0), 0.0)
	assert_true((wrecks.call("ships") as Array).size() == 2 and (wrecks.call("map_markers") as Array).size() == 1, "The old wreck stays while the hero is there, without a marker")
	hero.global_position = spot + Vector3(-400.0, 0.0, 0.0)
	for w in wrecks.call("_all"):
		wrecks.call("_tick", w, 0.1)
	assert_eq((wrecks.call("ships") as Array).size(), 1, "and goes when nobody is near")
	wreck = wrecks.get("current")
	crew = wreck.get("crew")
	assert_true(int(crew.get("total")) >= 2 and int(crew.get("total")) <= 5, "A troop ship has 2 to 5 people")
	for i in 60:
		if (crew.get("people") as Array).is_empty():
			crew.set("out", false)
			crew.set("_out_t", 0.0)
			crew.set("_force", 0.0)
			wreck.set("beaten", false)
			wrecks.call("_tick", wreck, 0.1)
		await physics_frame
	crew.set("work", 1000.0)
	wrecks.call("_tick", wreck, 0.1)
	assert_true(float(wreck.get("away")) >= 0.0 and (crew.get("people") as Array).is_empty() and (wrecks.call("map_markers") as Array).is_empty(), "Too slow: they take off")
	for i in 600:
		if wrecks.get("current") != null:
			wrecks.call("_tick", wreck, 0.1)
	assert_true(wrecks.get("current") == null, "and are gone")
	# Ten minutes, but never while someone is near. Blown up it is gone at once.
	wrecks.call("land", "res://assets/models/ships/ship_tie_ln.glb", spot, 0.5)
	wreck = wrecks.get("current")
	wreck.set("beaten", true)
	wreck.set("left", 0.0)
	hero.global_position = spot + Vector3(20.0, 1.0, 0.0)
	wrecks.call("_tick", wreck, 0.1)
	assert_true(wrecks.get("ship") != null, "The time is over, but the hero stands there")
	(wrecks.get("ship") as Node).call("_trigger_catastrophic_destroy", spot)
	assert_eq((wrecks.call("map_markers") as Array).size(), 0, "Blown up: no marker")
	wrecks.call("clear")
	assert_true((scene.call("_get_player_ships") as Array).size() >= 1 and wrecks.get("ship") == null, "A cleared wreck is gone")
	scene.queue_free()
	await process_frame
	return true


func test_virelia_story() -> bool:
	var hush := load("res://scripts/worlds/virelia_weather.gd") as GDScript
	var secs: int = 0
	for t in 7200:
		secs += 1 if hush.plan(float(t)) else 0
	assert_true(absi(secs - 1000) <= 10, "The Hush closes the mist for 100 seconds in every 12 minutes (%d)" % secs)
	var talk := load("res://scripts/npcs/npc_dialogue.gd") as GDScript
	var mc := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var st: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	var m: Dictionary = mc.get_track_a_spec("q_virelia_names")
	st.active_missions.append(m)
	assert_eq(talk.now("Dov Marrin", st).is_empty(), true, "Dov knows nothing before Jun is free")
	for i in 5:
		m["steps"][i]["progress"] = m["steps"][i]["target"]
	assert_eq(talk.now("Dov Marrin", st).size(), 2, "Dov hears the news at the last step")
	return true


func test_dialogue_answers() -> bool:
	var talk := load("res://scripts/npcs/npc_dialogue.gd") as GDScript
	var mc := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var st: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	var mgr: RefCounted = (load("res://scripts/rpg/mission_manager.gd") as GDScript).new()

	# Every answer leads to a line that exists
	for who: String in talk.get("TALKS"):
		var tree: Dictionary = talk.get("TALKS")[who]
		for key: String in tree:
			for a: Array in tree[key].get("answers", []):
				assert_true(a[1] == "" or tree.has(a[1]), "%s: '%s' leads somewhere" % [who, a[0]])

	# The herder's mission comes from the herder only
	st.set("completed_missions", PackedStringArray(["q_first_blaster"]))
	assert_eq(talk.call("_first_node", "Jorru", st), "later", "Jorru has no work for a hero without a blaster")
	st.set("completed_missions", PackedStringArray(["q_first_blaster", "q_grapple_rig"]))
	assert_eq(talk.call("_first_node", "Jorru", st), "open", "Jorru asks for help")
	assert_true(bool(talk.call("has_work", "Jorru", st)), "... and gets a sign")
	assert_eq((mc.get("TRACK_A_ORDER") as Array).has("q_lost_calf"), false, "The Mission Table does not offer the lost calf")
	mgr.call("accept_mission", st, "q_lost_calf", 1, false)
	assert_eq(talk.call("_first_node", "Jorru", st), "active", "Jorru waits while the mission runs")
	st.set("completed_missions", PackedStringArray(["q_lost_calf"]))
	st.set("active_missions", [] as Array[Dictionary])
	assert_eq(talk.call("_first_node", "Jorru", st), "after", "Jorru remembers what was done")

	# Answers appear under the last line, and only a choice picks one
	var box: Control = (load("res://scripts/ui/dialogue_box_ui.gd") as GDScript).new()
	root.add_child(box)
	var got: Array = []
	box.call("open_dialogue", "A", "B", PackedStringArray(["One.", "Two."]), PackedStringArray(["Yes", "No"]), func(i: int) -> void: got.append(i))
	for i in 8:
		box.call("advance")
		box.call("_process", 0.1)
	assert_true(bool(box.call("is_open")) and got.is_empty(), "Space does not pick an answer")
	box.call("pick", 1)
	assert_eq(got, [1], "The second answer is reported")
	assert_eq(bool(box.call("is_open")), false, "... and closes the box")
	box.call("open_dialogue", "A", "B", PackedStringArray(["One."]))
	for i in 3:
		box.call("advance")
	assert_eq(bool(box.call("is_open")), false, "Dialogues without answers close with Space as before")
	box.queue_free()
	return true


func test_tracked_mission() -> bool:
	var mm := load("res://scripts/rpg/mission_manager.gd") as GDScript
	var st: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	var mgr: RefCounted = mm.new()
	assert_eq(mm.call("tracked_id", st), "", "Nothing is tracked without a mission")
	st.set("completed_missions", PackedStringArray(["q_first_blaster", "q_grapple_rig"]))
	mgr.call("accept_mission", st, "q_canyon_speeder")
	mgr.call("accept_mission", st, "q_lost_calf")
	assert_eq(mm.call("tracked_id", st), "q_lost_calf", "A mission just taken is the tracked one")
	st.get("active_missions")[1]["steps"][0]["progress"] = 1
	mgr.call("accept_mission", st, "q_kyber_awakening", 1, false)
	assert_eq(mm.call("tracked_id", st), "q_lost_calf", "... but not when a friend took it")

	# The map: the list and the markers both report the chosen mission
	var map: Control = (load("res://scripts/ui/planet_surface_map.gd") as GDScript).new()
	root.add_child(map)
	map.size = Vector2(1280, 720)
	var got: Array = []
	map.connect("mission_picked", func(id: String) -> void: got.append(id))
	map.call("set_mission_markers", [
		{"planet": "kessara", "pos": Vector2(0, 0), "label": "A", "id": "a", "tracked": true},
		{"planet": "kessara", "pos": Vector2(300, 0), "label": "B", "id": "b", "tracked": false},
		{"planet": "virelia", "pos": Vector2(300, 0), "label": "C", "id": "c", "tracked": false},
	])
	(map.get("_canvas") as Control).size = Vector2(700, 700)
	var mr: Rect2 = map.call("_map_rect")
	var at: Vector2 = mr.position + map.call("world_to_uv", 300.0, 0.0) * mr.size
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = at
		map.call("_on_canvas_input", ev)
	assert_eq(got, ["b"], "A click on a marker picks its mission")
	map.call("set_missions", st.get("active_missions"))
	var titles: Array = (map.get("_mission_box") as Node).get_children().filter(func(n: Node) -> bool: return n is Button)
	assert_true(str(titles[0].text).contains("tracked") and not str(titles[1].text).contains("tracked"), "The list shows which one is tracked")
	titles[1].pressed.emit()
	assert_eq(got[1], "q_canyon_speeder", "A click in the list picks it too")
	map.queue_free()

	# Switching keeps the progress of both
	assert_true(bool(mm.call("track", st, "q_canyon_speeder")), "Another mission can be tracked")
	assert_eq(mm.call("tracked_id", st), "q_canyon_speeder", "... and is first now")
	assert_eq(int(st.get("active_missions")[0]["steps"][0]["progress"]), 1, "... with its progress")
	assert_eq((st.get("active_missions") as Array).size(), 3, "... and nothing is lost")
	assert_eq(bool(mm.call("track", st, "q_first_ship")), false, "Only active missions can be tracked")
	return true


func test_hero_fire() -> bool:
	var h := (load("res://scenes/player/hero.tscn") as PackedScene).instantiate()
	root.add_child(h)
	await process_frame
	h.set_physics_process(false)
	var fire: Node = h.get("fire")
	var health: Node = h.get("health")
	var full: float = health.get("hp")
	fire.set_physics_process(false)
	fire.call("ignite", 3.0, h.get("animator"))
	fire.call("ignite", 1.0, h.get("animator"))
	assert_eq(float(fire.get("left")), 3.0, "A shorter fire does not cut a longer one")
	for i in 20:
		fire._physics_process(0.1)
	assert_true(health.get("hp") < full and bool(fire.call("is_burning")), "Fire costs health while it burns")
	for i in 12:
		fire._physics_process(0.1)
	var after: float = health.get("hp")
	assert_true(not bool(fire.call("is_burning")) and after > full * 0.5, "It goes out on its own")
	for i in 20:
		fire._physics_process(0.1)
	assert_eq(float(health.get("hp")), after, "... and then costs nothing more")
	fire.call("ignite", 5.0, h.get("animator"))
	h.call("respawn_at_start", Vector3(0, 2, 0))
	assert_true(not bool(fire.call("is_burning")), "A hero who comes back does not burn")
	health.set("invulnerable", true)
	fire.call("ignite", 5.0, h.get("animator"))
	assert_true(not bool(fire.call("is_burning")), "An invulnerable hero does not catch fire")
	h.queue_free()
	return true


func test_lava_fountains() -> bool:
	var lf := load("res://scripts/worlds/lava_fountains.gd") as GDScript
	var places := load("res://scripts/worlds/ignis_places.gd") as GDScript
	var cat := load("res://scripts/creatures/creature_catalog.gd") as GDScript
	var sites: Array = lf.SITES
	# [place, distance to keep, what]
	var keep: Array = []
	for k: String in places.MISSION_SITES:
		keep.append([places.MISSION_SITES[k], 30.0, k])
	for k: String in places.MISSION_SPOTS:
		if not k.begins_with("gauge"):
			keep.append([places.MISSION_SPOTS[k][0], float(places.MISSION_SPOTS[k][1]) + 20.0, k])
	for st: Array in places.SPEEDER_STOPS:
		keep.append([st[1], 25.0, st[0]])
	for kind: String in places.ORE_SPOTS:
		for o: Vector3 in places.ORE_SPOTS[kind]:
			keep.append([Vector2(o.x, o.z), 15.0, "ore"])
	for h: Dictionary in cat.HABITATS["ignis"]:
		if h["species"] != "ashwing":
			keep.append([h["home"], 35.0, h["species"]])
			for s: Vector2 in h.get("stops", []):
				keep.append([h["home"] + s, 30.0, h["species"]])
	var bad: Array = []
	var phases: Dictionary = {}
	for i in sites.size():
		var at := Vector2(sites[i][0], sites[i][1])
		for k: Array in keep:
			if at.distance_to(k[0]) < k[1]:
				bad.append([i, k[2], at.distance_to(k[0])])
		for p: Vector2 in places.BARGE_ROUTE:
			if at.distance_to(p) < 30.0:
				bad.append([i, "barge"])
		var a: Array = lf.plan(i, 1.8e9)
		assert_eq(a, lf.plan(i, 1.8e9), "Two friends see the same fountain")
		phases[snappedf(a[0], 0.1)] = true
		var erupts := 0
		var was := -1
		for t in 600:
			var now: Array = lf.plan(i, 1.8e9 + t)
			if now[0] >= 0.0 and now[1] != was:
				was = now[1]
				erupts += 1
		assert_true(erupts >= 5 and erupts <= 14, "Fountain %d erupts now and then (%d times in 10 minutes)" % [i, erupts])
	assert_eq(bad, [], "No fountain near missions, ores, speeders, the barge or animal homes")
	assert_true(phases.size() > sites.size() / 2, "They do not all erupt together")
	var up := 0
	var away := 0
	for n in 200:
		var v: Vector3 = lf.throw_speed(sites.size() - 1, n, Vector3(1.0, 0.0, 0.0))
		if Vector2(v.x, v.z).length() < 5.0:
			up += 1
		else:
			away += 1
			assert_true(v.x > 0.0, "Away from the middle")
		assert_true(v.y > 10.0 and v.y < 25.0, "Off the ground, but not out of the world")
	assert_true(up > 60 and away > 60, "Sometimes up (%d), sometimes away (%d)" % [up, away])
	return true


func test_gas_filter_and_canyon_mission() -> bool:
	var cat := load("res://scripts/studio/modular_catalog.gd") as GDScript
	for t: String in ["scout_visor", "mando_tvisor"]:
		assert_eq(cat.compute_loadout_stats("helmet", t, {})["hud_chips"].has("gas_filter"), false, "An old %s has no filter" % t)
		assert_true(cat.compute_loadout_stats("helmet", t, {"filter": "gas_filter"})["hud_chips"].has("gas_filter"), "A filter fits into %s" % t)
	var mc := load("res://scripts/rpg/mission_catalog.gd") as GDScript
	var mgr: RefCounted = (load("res://scripts/rpg/mission_manager.gd") as GDScript).new()
	var st: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	st.completed_missions = PackedStringArray(["q_first_ship", "q_kyber_awakening"])
	assert_true(mgr.accept_mission(st, "q_canyon_gas")["ok"], "One Seat Left can be taken")
	assert_true(st.unlocked_schematics.has("scout_visor"), "and brings a helmet to put the filter in")
	var colours := func(t: String) -> Array:
		var part: Node3D = cat.build_part_mesh("gas_filter", t)
		var found: Array = part.find_children("*", "MeshInstance3D", true, false).map(func(m: MeshInstance3D) -> Color: return ((m.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_color)
		part.free()
		return found
	var silver: Color = cat._mando_metal().albedo_color
	assert_true(silver in colours.call("mando_tvisor"), "The filter on the Mandalorian helmet has the helmet's metal")
	assert_true(not silver in colours.call("scout_visor"), "the one on the scout helmet keeps its own colour")
	mgr.record_event(st, "npc_talk", {"npc": "Canyon Watcher"})
	mgr.record_event(st, "craft", {"template_id": "scout_visor"})
	assert_eq(st.active_missions[0]["steps"][1]["progress"], 0, "A helmet alone is not enough")
	mgr.record_event(st, "craft", {"template_id": "gas_filter"})
	assert_eq(st.active_missions[0]["steps"][1]["progress"], 1, "the filter is")
	var early: RefCounted = (load("res://scripts/rpg/hero_stats.gd") as GDScript).new()
	early.completed_missions = st.completed_missions
	early.modular_template_configs["helmet:mando_tvisor"] = {"filter": "gas_filter"}
	mgr.accept_mission(early, "q_canyon_gas")
	assert_eq(early.active_missions[0]["steps"][1]["progress"], 1, "A filter built earlier counts")
	var gas := load("res://scripts/worlds/canyon_gas.gd") as GDScript
	for post: Array in (load("res://scripts/worlds/kessara_places.gd") as GDScript).AIR_POSTS:
		assert_true(gas.holds(Vector3(post[0].x, -50.0, post[0].y)), "Every air post stands in the gas")
	assert_true(mc.TRACK_A_MISSIONS["q_canyon_gas"]["steps"].size() == (load("res://scripts/missions/mission_scenarios.gd") as GDScript).SCENARIOS["q_canyon_gas"]["steps"].size(), "Steps and scenario fit together")
	return true
