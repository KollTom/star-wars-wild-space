extends SceneTree

# Checks the touch buttons with simulated fingers. Needs a window:
# godot --path . --fixed-fps 60 --script res://tests/play_touch.gd -- --touch

const MAX_RIGHT_SIDE := 7  # more than this and the right side is crowded again
var failed: int = 0
var tc: Node


func _initialize() -> void:
	_go()


func _check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("%s %s" % ["PASS" if ok else "FAIL", what])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _finger(action: StringName, pressed: bool) -> void:
	for b: Dictionary in tc._buttons:
		if b["action"] == action:
			var ev := InputEventScreenTouch.new()
			ev.position = root.get_final_transform() * (b["at"] as Vector2)
			ev.pressed = pressed
			Input.parse_input_event(ev)
			await _frames(2)
			return
	_check(false, "button %s is there" % action)


func _shown(action: StringName) -> bool:
	return tc._buttons.any(func(b: Dictionary) -> bool: return b["action"] == action)


func _check_layout(where: String) -> void:
	await _frames(3)
	var right: Array = tc._buttons.filter(func(b: Dictionary) -> bool: return b["at"].x > tc._ui.size.x * 0.6 and b["at"].y > 100.0)
	_check(right.size() <= MAX_RIGHT_SIDE, "%s: %d buttons on the right" % [where, right.size()])
	var apart: bool = true
	for i in tc._buttons.size():
		for j in i:
			var a: Dictionary = tc._buttons[i]
			var b: Dictionary = tc._buttons[j]
			apart = apart and a["at"].distance_to(b["at"]) >= a["r"] + b["r"]
	_check(apart, "%s: no buttons overlap" % where)


func _go() -> void:
	await _frames(3)
	RenderingServer.render_loop_enabled = false  # nothing is looked at; needs --fixed-fps
	tc = root.get_node_or_null("TouchControls")
	if tc == null:
		print("FAIL start it with -- --touch and a window")
		quit(1)
		return
	root.get_node("GameSettings").dev_mode = true
	var net: Node = root.get_node("HolonetNet")
	var store = net.get_offline_store()
	var heroes: Array = store.authenticate("offline_local", "local_solo_key").get("heroes", [])
	if heroes.is_empty():
		heroes = store.create_locked_hero("offline_local", "Exile", "Force Exile", "cobalt")["heroes"]
	net.start_offline_solo(heroes[0])
	change_scene_to_file("res://scenes/worlds/kessara/mos_vespera.tscn")
	await scene_changed
	var w: Node = current_scene
	while not w._world_built:
		await process_frame
	for i in 300:
		if is_instance_valid(w._intro_cutscene) and w._intro_cutscene.is_playing():
			w._intro_cutscene.skip()
		await process_frame
		if tc._was_playing and i > 20:
			break
	var hero: Node = w._hero
	hero.stats.force_rank = 3
	for m in 3:
		hero.switch_weapon(m)
		w._hud._interact_banner.visible = true
		await _check_layout("on foot, weapon %d" % m)
		_check(_shown(&"block_deflect") == (m < 2), "Aim only with a weapon that can aim")
	_check(_shown(&"interact"), "Use shows with a prompt")
	w._hud._interact_banner.visible = false
	await _frames(2)
	_check(not _shown(&"interact"), "Use is gone without a prompt")

	# Everything that lost its own button has to be under More
	tc._tray_open = true
	await _check_layout("More is open")
	for a: StringName in [&"throw_grenade", &"interact", &"grapple", &"helmet_wheel", &"animal_whistle", &"character_sheet", &"camera_toggle"]:
		_check(_shown(a), "%s can be reached" % a)
	tc._tray_open = false
	await _frames(2)

	# A short tap pushes, holding lifts
	hero.switch_weapon(1)
	await _frames(3)
	await _finger(&"force_push", true)
	_check(not Input.is_action_pressed("force_telekinesis"), "a tap does not lift")
	OS.delay_msec(300)
	await _frames(2)
	_check(Input.is_action_pressed("force_telekinesis"), "holding Force lifts")
	await _finger(&"force_push", false)
	_check(not Input.is_action_pressed("force_telekinesis"), "letting go stops it")

	# Aim stays on after a tap and ends when its button disappears
	await _finger(&"block_deflect", true)
	await _finger(&"block_deflect", false)
	_check(hero.is_blocking, "a tap keeps Aim on")
	hero.switch_weapon(2)
	await _frames(4)
	_check(not hero.is_blocking and not Input.is_action_pressed("block_deflect"), "Aim ends when the weapon is put away")

	# At the helm of the Death Star the stick steers, so only getting up needs a button
	var station: Node = w._mission_dir.station
	station.at_helm = true
	tc._process(0.0)
	_check(_shown(&"interact") and not _shown(&"attack_primary"), "at the helm of the Death Star: only Get up")
	station.at_helm = false
	await _frames(2)

	w._deploy_ship_by_id("xwing")
	await _frames(10)
	w._enter_pilot_mode()
	await _frames(20)
	await _check_layout("ship on the ground")
	_check(_shown(&"force_push") and not _shown(&"attack_primary"), "on the ground: only Up and Exit")
	await _finger(&"jump", true)
	await _frames(60)
	await _finger(&"jump", false)
	await _check_layout("ship in the air")
	_check(_shown(&"attack_primary") and _shown(&"ship_land"), "in the air: Fire and Land")
	print("%d failed" % failed)
	quit(mini(failed, 1))
