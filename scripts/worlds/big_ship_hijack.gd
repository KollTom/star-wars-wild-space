class_name BigShipHijack
extends Node

# Random big ships in space can be hacked and taken over for a while, once the player owns all three kinds.
# Near one: interact opens the slicing console. Then the ship stops with an open hangar, the crew fights back, and without
# a crew the helm is free. From the hack on it is the world's _capital_ship, so docking, riding and co-op work like with the
# player's own one, which is put away until the hacked ship is lost. It is lost when the player leaves it, and never saved.

const BIG_SHIPS: PackedStringArray = ["cr90_corvette", "arquitens_cruiser", "venator_destroyer"]
const HACK_RANGE: float = 350.0
const LEAVE_SPACE: float = 1500.0  # further away than this it is lost
const LEAVE_GROUND: float = 500.0
const FIRST_WAVE: int = 4  # fighters, as soon as the helm is taken
const WAVE: int = 3
const WAVE_SEC: float = 120.0
const MAX_TIES: int = 6
const CREW: Array[Vector3] = [Vector3(-6, 0.5, 5), Vector3(6, 0.5, 5), Vector3(0, 0.5, 4), Vector3(-3, 5.3, -20), Vector3(3, 5.3, -20), Vector3(0, 5.3, -28)]
const CREW_VENATOR: Array[Vector3] = [Vector3(-12, 0.5, 9), Vector3(12, 0.5, 10)]  # more, on its bigger deck

var world: Node  # mos_vespera.gd
var ship: SixDofShip
var taken: bool = false
var crew: Array[FrontierNPC] = []
var ties: Array[AIStarfighter] = []
var _target: Dictionary = {}  # the encounter in reach
var _hacking: Dictionary = {}
var _console_open: bool = false
var _reward: Dictionary = {}
var _own: SixDofShip
var _own_sector := Vector3.INF  # where that waits in space
var _own_docked: Dictionary = {}  # fighter in its hangar -> transform
var _died_aboard: bool = false
var _wave_t: float = 0.0
var _look_t: float = 0.0


func _ready() -> void:
	world._slicing_ui.slice_succeeded.connect(_on_sliced)
	GameEvents.player_death_state_changed.connect(_on_hero_down)


static func allowed(stats: HeroStats) -> bool:
	return GameSettings.is_dev_unlock_active() or GameSettings.are_missions_unlocked() or Array(BIG_SHIPS).all(stats.owns_ship)


func active() -> bool:
	return is_instance_valid(ship)


func crew_left() -> int:
	return crew.filter(func(u: Variant) -> bool: return is_instance_valid(u) and not u.health.is_dead).size()


# ---------------------------------------------------------------- the hack, from the cockpit

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _target.is_empty() and not world._modal_backdrop.visible:
		get_viewport().set_input_as_handled()
		start_hack()


func start_hack() -> void:
	var why: String = _why_not()
	if why != "":
		GameEvents.toast_message.emit(why)
		return
	_hacking = _target
	_console_open = true
	world._controlled_ship.controls_locked = true  # the console uses the same keys
	world._slicing_ui.open_terminal(world._hero, [{"mission_id": "", "slicing_target": {
		"target_id": "hijack", "mission_id": "", "label": str(_hacking["label"]), "ship_id": str(_hacking["ship_id"]), "subsystem": "hangar_door",
		"difficulty": 3, "desc": "Stop her engines and open her hangar door. The crew will not like it."}}])
	world._open_m5_modal(world._slicing_ui)


func _why_not() -> String:
	if not allowed(world._hero.stats):
		return "Her codes are too good. You need all three big ships of your own first"
	if bool(world._controlled_ship.ship_spec.get("capital_class", false)):
		return "Come closer in a small ship that fits into her hangar"
	return ""


func _on_sliced(target_id: String, _ship_id: String, _info: Dictionary) -> void:
	if target_id == "hijack" and not _hacking.is_empty() and is_instance_valid(_hacking["root"]):
		_board_ready(_hacking)
	_hacking = {}


func _on_console_closed() -> void:
	_console_open = false
	_hacking = {}
	if world._player_mode == "pilot" and is_instance_valid(world._controlled_ship):
		world._controlled_ship.controls_locked = false
		world._hero.studio_open = true  # as in every pilot seat


func _find_target() -> void:
	_target = {}
	var flown: SixDofShip = world._controlled_ship
	if world._player_mode == "pilot" and is_instance_valid(flown) and not active() and world._in_orbit_view and not world._jumping \
			and not is_instance_valid(world._carrier) and world._mission_dir.docked == null:
		_target = world._space_encounters.big_ship_near(flown.global_position, HACK_RANGE)
	var hint: String = ""
	if not _target.is_empty():
		hint = "[%s] Hack the %s" % [InputPromptHelper.key_label(&"interact", "E"), str(_target["label"])] if allowed(world._hero.stats) else "%s: own all three big ships to hack her" % str(_target["label"])
	elif active() and not taken and world._player_mode == "pilot":
		hint = "Her hangar is open. Fly in from behind and get out"
	world._flight_hud.set_action_hint(hint)


# ---------------------------------------------------------------- the hacked ship

# The model that drifted there becomes a real ship
func _board_ready(enc: Dictionary) -> void:
	var at: Transform3D = (enc["root"] as Node3D).global_transform
	_reward = {} if bool(enc["resolved"]) else enc["reward"]  # only once
	_put_own_away()
	ship = (world.SHIP_SCENE as PackedScene).instantiate() as SixDofShip
	ship.name = "HijackedShip"
	ship.process_physics_priority = -1  # moves first, like the own big ship
	ship.ship_destroyed.connect(_on_destroyed)
	ship.pilot_impact_damage.connect(world._on_vehicle_pilot_damage)
	world.add_child(ship)
	ship.load_ship_spec(ShipCatalog.get_spec(str(enc["ship_id"])))
	ship.global_transform = at
	ship.reset_physics_interpolation()
	ship.is_landed = false
	ship.holds_still = true
	ship.stay_here()
	ship.set_parked_collision_state()
	ship.set_physics_process(false)  # stands still while there is a fight on board
	CurvedWorldHelper.apply_recursive(ship)
	CurvedWorldHelper.set_curvature_enabled(ship, false)
	ship.find_child("HangarSpawnerLabel", true, false).visible = false
	ship.systems._was_landed = false  # or it shuts the door at the "take-off"
	ship.systems.set_ramp(true)
	world._capital_ship = ship
	taken = false
	_wave_t = 0.0
	ties = world._space_encounters.hand_over(enc)
	for t in ties:
		FightSync.share(t, "hijack:tie")
	_spawn_crew()
	GameEvents.toast_message.emit("Her engines are off and the hangar is open. Fly in, the crew is waiting for you")


func _spawn_crew() -> void:
	var run := MissionDirector.Run.new()  # only so the crew is made like in the missions
	run.sc = {"space": world._current_system_planet}
	crew.clear()
	for spot in CREW + (CREW_VENATOR if str(ship.ship_spec["id"]) == "venator_destroyer" else []):
		var u: FrontierNPC = world._mission_dir._make_foe(run, {"kind": "trooper"}, false)
		run.foes.append({})
		u.position = spot + Vector3.UP * 0.3
		u.rotation.y = randf() * TAU
		ship.add_child(u)
		crew.append(u)
		FightSync.share(u, "hijack:crew")


# A prompt at the helm, asked by the world's interact scan
func offer(try_cand: Callable, hpos: Vector3) -> void:
	if active() and not taken:
		var left: int = crew_left()
		try_cand.call("hijack_helm", "Take the captain's helm" if left == 0 else "The crew still holds the ship (%d left)" % left, hpos.distance_to(_helm()), 3.0)


func _helm() -> Vector3:
	return ship.to_global(ship.ship_spec["interior_stations"][0]["pos"])


func take_helm() -> void:
	if not active() or taken:
		return
	if crew_left() > 0:
		GameEvents.toast_message.emit("Defeat the crew first")
		return
	taken = true
	for u in crew:
		if is_instance_valid(u):
			u.queue_free()
	crew.clear()
	ship.stay_here()
	ship.set_physics_process(true)
	if not _reward.is_empty():
		world._hero.grant_reward(int(_reward["xp"]), int(_reward["credits"]), _reward["resources"], "space_encounter")
	world._enter_pilot_mode(ship)
	_send_fighters(FIRST_WAVE)
	GameEvents.toast_message.emit("She is yours until you leave her. The Empire is sending fighters!")


func _send_fighters(n: int) -> void:
	for i in mini(n, MAX_TIES - ties.size()):
		var t := AIStarfighter.new()
		t.name = "HijackTIE"
		t.aggressive = true
		t.patrol_center = ship.global_position
		t.orbit_radius = 220.0 + i * 40.0
		t.orbit_height = ship.global_position.y + i * 20.0
		world.add_child(t)
		t.global_position = ship.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / n) * 900.0 + Vector3.UP * (i * 30.0)
		ties.append(t)
		FightSync.share(t, "hijack:tie")


func _physics_process(delta: float) -> void:
	if _console_open and not world._modal_backdrop.visible:
		_on_console_closed()
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = 0.25
	_find_target()
	ties = ties.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.is_dead)
	if not active():
		return
	var flown: SixDofShip = world._controlled_ship if world._player_mode in ["pilot", "turret"] else null
	var eye: Vector3 = world._mission_dir._observer()
	for t in ties:
		t.patrol_center = ship.global_position
		t.set_target(ship if taken or flown == null else flown, world)
	if world._jumping or world._hero.is_downed:
		return
	if eye.distance_to(ship.global_position) > (LEAVE_SPACE if world._in_orbit_view else LEAVE_GROUND):
		end("You left the hacked ship. The Empire has her back")
		return
	if not taken or not world._in_orbit_view:
		_wave_t = 0.0
		for t in ties if not world._in_orbit_view else []:
			t.queue_free()
		return
	for t in ties:
		if t.global_position.distance_to(ship.global_position) > 6000.0:  # left behind by a jump
			t.queue_free()
	_wave_t += 0.25
	if _wave_t >= WAVE_SEC:
		_wave_t = 0.0
		if ties.size() < 2:
			_send_fighters(WAVE)
			GameEvents.toast_message.emit("More Imperial fighters are coming for the stolen ship")


# ---------------------------------------------------------------- losing it

func _is_aboard() -> bool:
	return world._controlled_ship == ship and world._player_mode in ["pilot", "turret"] or world._player_mode != "pilot" and world._boarded_ship == ship


func _on_destroyed() -> void:
	if _is_aboard():
		world._on_ship_destroyed()
		end()
	else:
		end("The hacked ship is destroyed")


func _on_hero_down(is_down: bool, _t: float, _coop: bool) -> void:
	if is_down:
		_died_aboard = active() and not ship.is_destroyed and _is_aboard()
	elif _died_aboard:
		_died_aboard = false
		_back_aboard.call_deferred()


func _back_aboard() -> void:
	if active():
		world._hero.respawn_at_start(ship.to_global((ship.ship_spec["hangar_bay"]["pad_local"] as Vector3) + Vector3(-6.0, 0.3, 4.0)))
		world._hero.sync_camera_preference()


func end(why: String = "") -> void:
	if not active():
		return
	var old: SixDofShip = ship
	ship = null
	taken = false
	for t in ties:
		if is_instance_valid(t):
			t.queue_free()
	ties.clear()
	crew.clear()
	for sh: SixDofShip in world._hangar_dock_xfs.keys():
		if is_instance_valid(sh) and not world._guest_bays.has(sh):  # stood in its hangar
			world._undock(sh)
			world._let_go(sh)
	if world._carrier == old:
		world._change_carrier(null, null)
	world._bays_before.erase(old)
	if world._boarded_ship == old:
		world._boarded_ship = null
		world._hero_aboard_ship = false
		world._hero.set_ship_gravity_frame(null)
	if world._controlled_ship == old:
		world._controlled_ship = world._pad_ship
		world._flight_hud.bind_ship(world._pad_ship)
	if world._active_ship == old:
		world._active_ship = world._pad_ship
	world._capital_ship = null
	_bring_own_back()
	old.queue_free()
	if why != "":
		GameEvents.toast_message.emit(why)


# ---------------------------------------------------------------- the player's own big ship meanwhile

func _put_own_away() -> void:
	_own = world._capital_ship if is_instance_valid(world._capital_ship) else null
	_own_docked.clear()
	if _own == null:
		return
	_own_sector = world._unified_space.to_sector(_own.global_position) if not _own.is_landed and _own.global_position.y > world.ATMO_SWAP_DOWN_Y else Vector3.INF
	for sh: SixDofShip in world._hangar_dock_xfs.keys():
		if is_instance_valid(sh) and not world._guest_bays.has(sh):
			_own_docked[sh] = world._hangar_dock_xfs[sh]
			world._undock(sh)
			world._set_ship_deployed(sh, false)
	_own.set_meta("_was_shown", _own.visible)
	world._set_ship_deployed(_own, false)
	world._bays_before.erase(_own)
	if world._active_ship == _own:
		world._active_ship = world._pad_ship


func _bring_own_back() -> void:
	if not is_instance_valid(_own):
		return
	world._capital_ship = _own
	world._set_ship_deployed(_own, bool(_own.get_meta("_was_shown")))
	if _own_sector.is_finite() and world._in_orbit_view:
		_own.global_position = world._unified_space.from_sector(_own_sector)
		_own.stay_here()
		_own.reset_physics_interpolation()
	for sh: Variant in _own_docked:
		if is_instance_valid(sh) and not world._hangar_dock_xfs.has(sh):
			world._set_ship_deployed(sh, _own.visible)
			world._hangar_dock_xfs[sh] = _own_docked[sh]
	_own_docked.clear()
	_own = null
