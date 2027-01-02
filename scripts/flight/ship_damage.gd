class_name ShipDamage
extends Node

# What is broken on a SixDofShip, and how it goes down. Hits break the part they land on: rear = engine on that side,
# front = weapons, middle = steering. Without engines the ship glides down, and the crash decides whether anything is left.
# state() is the whole damage; look() is what a friend in co-op sees of it (coop_sync.gd), show_look() puts it on their copy of the ship.

const PARTS: PackedStringArray = ["engine_l", "engine_r", "weapons", "steering"]
const NAMES := {"engine_l": "Left engine", "engine_r": "Right engine", "weapons": "Weapons", "steering": "Steering"}
const PART_LOSS: float = 2.4  # a hit that costs 10% of the hull costs a part 24%
const LIFT_OFF_POWER: float = 0.3
const RESTART_POWER: float = 0.45  # droid repairs during the fall bring the engines back
const SURVIVE_IMPACT: float = 17.0  # m/s straight into the ground that every ship survives, a tilted one takes more
const DEADLY_IMPACT: float = 60.0  # and hardly any survives this; a ship that just drops hits with 40
const EXPLODE_CHANCE: float = 0.15  # blows up on the way down
const GLIDE_STEER: float = 0.6  # of the normal steering is left without engines
const HARD_IMPACT: float = 30.0
const FALL_SPACE: float = 140.0
const ATMOSPHERE_Y: float = 960.0

var ship: SixDofShip
var parts: Dictionary = {}  # 1 = fine, 0 = broken
var falling: bool = false
var temporary: bool = false  # a wreck of somebody else, only patched up for a while
var flight_left: float = 0.0  # seconds a patched wreck still holds
var lying: bool = false  # sunk down because a leg or wing was cut off, so it does not stand level
var _lost: Dictionary = {}  # part -> what is left of it at most, until the ship is new (SaberCuts)
var _glide: float = 0.0
var _fuse: float = INF  # seconds until it blows up in the air
var _drifting: bool = false  # nothing to fall onto, or too big to glide: out of control until the fuse is out
var _spin: Vector3
var _skidding: bool = false
var _dust_t: float = 0.0
var _smoke: Array[Node3D] = [null, null]
var _shown: Array = []
var _shown_fires: Array[Node3D] = []


func reset() -> void:
	for p in PARTS:
		parts[p] = 1.0
	falling = false
	temporary = false
	flight_left = 0.0
	lying = false
	_lost.clear()
	_skidding = false
	_sync_smoke()


func state() -> Dictionary:
	return {"parts": parts.duplicate(), "falling": falling, "temporary": temporary, "flight_left": flight_left}


func apply_state(s: Dictionary) -> void:
	parts = (s["parts"] as Dictionary).duplicate()
	falling = bool(s["falling"])
	temporary = bool(s["temporary"])
	flight_left = float(s["flight_left"])
	_sync_smoke()


# ---------------------------------------------------------------- co-op

# [the four parts, falling, burning after a crash, [[position, size] of each hull fire]], or [] for a ship without damage
func look() -> Array:
	var fires: Array = ship._active_fires.map(func(f: Dictionary) -> Array: return [f["local_pos"], f["scale"]])
	var plume: bool = ship.systems._crash_plume() != null
	if is_fine() and not plume and fires.is_empty():
		return []
	return [parts["engine_l"], parts["engine_r"], parts["weapons"], parts["steering"], falling, plume, fires]


# Only shows it: the copy of a friend's ship must not burn down or run out of patches on its own
func show_look(l: Array) -> void:
	if l == _shown or not (l.is_empty() or l.size() == 7):
		return
	var was_falling: bool = falling
	for i in PARTS.size():
		parts[PARTS[i]] = 1.0 if l.is_empty() else clampf(float(l[i]), 0.0, 1.0)
	falling = not l.is_empty() and bool(l[4])
	_sync_smoke()
	if was_falling and not falling and engine_power() <= 0.0:
		VehicleCrashFX.spawn_impact_vfx(_scene(), ship.global_position + Vector3.DOWN * ship.bottom_offset, "hard")
	var plume: Node = ship.systems._crash_plume()
	if l.is_empty() or not l[5]:
		if plume != null:
			plume.queue_free()
	else:
		VehicleCrashFX.attach_fire_plume(ship, Vector3(-ship._footprint.x * 0.3, 1.2, ship._footprint.y * 0.7))
	var fires: Array = [] if l.is_empty() else (l[6] as Array).slice(0, 6)
	if fires != ([] if _shown.is_empty() else _shown[6]):
		for f in _shown_fires:
			f.queue_free()
		_shown_fires.clear()
		for f: Array in fires:
			_shown_fires.append(VehicleCrashFX.spawn_local_fire_node(ship, f[0], minf(f[1], 3.0)))
	_shown = l


# ---------------------------------------------------------------- parts

func is_fine() -> bool:
	return parts.values().all(func(v: float) -> bool: return v >= 1.0)


func engine_power() -> float:
	return (float(parts["engine_l"]) + float(parts["engine_r"])) * 0.5


# Share of the normal speed. A big ship always keeps half, it can't glide.
func thrust() -> float:
	return lerpf(0.5 if _is_capital() else 0.25, 1.0, engine_power())


func steer() -> float:
	return lerpf(0.4, 1.0, float(parts["steering"]))


# With one weak engine the other one pushes the nose to that side
func yaw_pull() -> float:
	return (float(parts["engine_r"]) - float(parts["engine_l"])) * 0.12


func weapons_out() -> bool:
	return float(parts["weapons"]) <= 0.0


# How much of its weight the engines can't carry: 0 for a healthy ship. Big ships always stay up.
func sink() -> float:
	return 0.0 if _is_capital() else clampf((0.85 - engine_power()) / 0.5, 0.0, 1.0)


func can_take_off() -> bool:
	return _is_capital() or (engine_power() >= LIFT_OFF_POWER and not (temporary and flight_left <= 0.0))


func _is_capital() -> bool:
	return bool(ship.ship_spec.get("capital_class", false))


func hit(local_pos: Vector3, hull_damage: float) -> void:
	if hull_damage <= 0.0 or falling or ship.is_destroyed or ship.hull > ship.max_hull:
		return
	var along: float = local_pos.z / maxf(ship._footprint.y, 1.0)
	var part: String = "steering"
	if along > 0.2:
		part = "engine_l" if local_pos.x < 0.0 else "engine_r"
	elif along < -0.25:
		part = "weapons"
	var before: float = parts[part]
	parts[part] = maxf(0.0, before - hull_damage / ship.max_hull * PART_LOSS)
	if ship.pilot_active:
		if before > 0.0 and parts[part] <= 0.0:
			GameEvents.toast_message.emit("%s out!" % NAMES[part])
		elif before >= 0.5 and parts[part] < 0.5:
			GameEvents.toast_message.emit("%s damaged" % NAMES[part])
	_sync_smoke()
	if engine_power() <= 0.0 and can_fall():
		start_fall()


# Something it needs was cut off: no repair brings that part above this again
func lose(part: String, left: float) -> void:
	_lost[part] = minf(left, _lost.get(part, 1.0))
	parts[part] = minf(parts[part], _lost[part])
	_sync_smoke()


func repair(amount: float, by_hand: bool) -> void:
	for p in PARTS:
		parts[p] = maxf(parts[p], minf(minf(0.8 if temporary or by_hand else 1.0, _lost.get(p, 1.0)), parts[p] + amount))
	_sync_smoke()
	if falling and not _skidding and engine_power() >= RESTART_POWER:
		falling = false
		ship.forward_speed = _glide
		GameEvents.toast_message.emit("Engines are running again, pull up!")


func _sync_smoke() -> void:
	for i in 2:
		var bad: bool = parts["engine_l" if i == 0 else "engine_r"] < 0.4
		if bad == is_instance_valid(_smoke[i]):
			continue
		if bad:
			var at := Vector3(ship._footprint.x * (0.3 if i == 1 else -0.3), 1.2, ship._footprint.y * 0.7)
			_smoke[i] = VehicleCrashFX.attach_smoke(ship, at, clampf(ship._footprint.y / 6.0, 0.8, 4.0))
		else:
			_smoke[i].queue_free()
			_smoke[i] = null


# ---------------------------------------------------------------- going down

func can_go_down() -> bool:
	return not ship.is_landed and not ship.remote_driven and ship.is_inside_tree()


# Glides down to a planet; in deep space there is nothing to fall onto
func can_fall() -> bool:
	if _is_capital() or not can_go_down():
		return false
	var wrecks := get_tree().get_first_node_in_group("ship_wrecks") as ShipWrecks
	return wrecks.near_planet(ship.global_position) if wrecks != null else ship.global_position.y < ATMOSPHERE_Y


# The hull is used up. Above a planet fighters and freighters glide down, the rest burns and drifts until it blows up.
func hull_gone(at: Vector3) -> void:
	if falling:
		ship.hull = 1.0
	elif can_go_down():
		start_fall()
	else:
		ship._trigger_catastrophic_destroy(at)


func start_fall() -> void:
	if falling:
		return
	_drifting = not can_fall()
	falling = true
	_skidding = false
	_fuse = randf_range(7.0, 11.0) if _drifting else (randf_range(3.0, 7.0) if randf() < EXPLODE_CHANCE else INF)
	_spin = Vector3(randf_range(-0.5, 0.5), randf_range(-0.4, 0.4), 1.0 if randf() < 0.5 else -1.0) * (0.05 if _is_capital() else 0.8)
	parts["engine_l"] = 0.0
	parts["engine_r"] = 0.0
	ship.hull = maxf(ship.hull, 1.0)
	ship.gear_down = false
	ship.holds_still = false
	ship.cruise_active = false
	ship.systems.landing_assist = false
	ship.controls_locked = false
	_glide = clampf(ship.velocity.length(), 45.0, 80.0)
	_sync_smoke()
	VehicleCrashFX.attach_fire_plume(ship, Vector3(-ship._footprint.x * 0.3, 1.2, ship._footprint.y * 0.7))
	AudioDirector.play_sfx("ship_explosion", -8.0, 0.08, 1.3)
	if ship.pilot_active:
		GameEvents.toast_message.emit("The ship is out of control and the reactor is burning!" if _drifting else "Engines are dead, you're going down! Dive for speed, pull up just before the ground")


func _physics_process(delta: float) -> void:
	if not temporary or flight_left <= 0.0 or ship.is_landed or falling:
		return
	var before: float = flight_left
	flight_left -= delta
	for left in [60.0, 15.0]:
		if before > left and flight_left <= left:
			GameEvents.toast_message.emit("The patched engines won't hold much longer, land soon")
	if flight_left <= 0.0:
		parts["engine_l"] = 0.0
		parts["engine_r"] = 0.0
		_sync_smoke()
		if can_fall():
			start_fall()


# Called by the ship instead of its own flight code. A glider without an engine: diving wins speed, pulling up spends it,
# and a slow ship drops like a stone.
func tick_fall(delta: float) -> void:
	var before: Vector3 = ship.global_position
	_fuse -= delta
	if _skidding:
		_tick_skid(delta)
	elif _fuse <= 0.0:
		_blow_up(ship.global_position)
	elif _drifting:
		_tick_drift(delta)
	else:
		_tick_glide(delta)
	ship.last_frame_delta = ship.global_position - before


# The cockpit spins or slides, looking around doesn't steer anything
func out_of_control() -> bool:
	return falling and (_drifting or _skidding)


func _blow_up(at: Vector3) -> void:
	falling = false
	ship._trigger_catastrophic_destroy(at)


func _tick_drift(delta: float) -> void:
	ship.velocity = ship.velocity.move_toward(ship.velocity.limit_length(80.0), 60.0 * delta)
	if ship.global_position.y < ATMOSPHERE_Y:
		ship.velocity.y = move_toward(ship.velocity.y, -45.0, 10.0 * delta)
	ship.rotate_object_local(_spin.normalized(), _spin.length() * delta)
	ship.forward_speed = 0.0
	ship.throttle = 0.0
	ship._cam_shake = maxf(ship._cam_shake, 0.25)
	ship.move_and_slide()
	var ground: float = ship._ground_top_y()
	if ship.get_slide_collision_count() > 0 or ground != -INF and ship.global_position.y - ship._ground_pad() <= ground:
		_blow_up(ship.global_position)


func _tick_glide(delta: float) -> void:
	ship.steering.look(delta)
	if not ship.pilot_active:
		ship.steering.pitch = lerpf(ship.steering.pitch, -0.35, delta)
	ship.steering.pitch = clampf(ship.steering.pitch, -1.0, 0.7)
	ship.steering.turn(delta, GLIDE_STEER, 0.0, sin(ship._clock * 1.7) * 0.12)
	ship._cam_shake = maxf(ship._cam_shake, 0.16)

	var fwd: Vector3 = -ship.global_basis.z
	_glide = clampf(_glide + (-fwd.y * 26.0 - 2.5) * delta, 0.0, 95.0)
	var lift: float = clampf((_glide - 15.0) / 35.0, 0.0, 1.0)
	var want: Vector3 = fwd * _glide + Vector3.DOWN * lerpf(34.0, 9.0, lift)
	# Nearly free fall high up, the wings only carry in the thick air near the ground
	want.y = lerpf(want.y, -FALL_SPACE, smoothstep(300.0, ATMOSPHERE_Y, ship.global_position.y))
	ship.velocity = ship.velocity.lerp(want, 1.0 - exp(-2.5 * delta))
	ship.forward_speed = _glide
	ship.throttle = 0.0
	var speed: Vector3 = ship.velocity
	ship.move_and_slide()
	for i in ship.get_slide_collision_count():
		var col: KinematicCollision3D = ship.get_slide_collision(i)
		_crash(col.get_position(), maxf(0.0, -speed.dot(col.get_normal())), col.get_normal().y > 0.55)
		return
	var ground: float = ship._ground_top_y()
	if ground != -INF and ship.global_position.y - ship._ground_pad() <= ground:
		_crash(Vector3(ship.global_position.x, ground, ship.global_position.z), maxf(0.0, -speed.y), true)


func _crash(at: Vector3, impact: float, on_ground: bool) -> void:
	if not on_ground and impact < SURVIVE_IMPACT:
		return  # scrapes along a wall and falls on
	var tilt: float = rad_to_deg(ship.global_basis.y.angle_to(Vector3.UP))
	var force: float = impact * (1.0 + clampf((tilt - 45.0) / 40.0, 0.0, 1.0))
	if randf() > survive_chance(force):
		_blow_up(at)
		return
	if not on_ground:
		ship.velocity = (ship.global_position - at).normalized() * 12.0  # off the rock and further down
		_glide *= 0.5
		return
	ship.velocity.y = 0.0
	ship._cam_shake = 1.0
	_skidding = true
	VehicleCrashFX.spawn_impact_vfx(_scene(), at, "hard")
	AudioDirector.play_sfx("ship_explosion", -5.0, 0.08)
	ship.pilot_impact_damage.emit(clampf(force * 1.6, 6.0, 30.0), false)


# A steered landing always works, a ship that only drops makes it every second time, a dive hardly ever
static func survive_chance(force: float) -> float:
	return clampf(remap(force, SURVIVE_IMPACT, DEADLY_IMPACT, 1.0, 0.05), 0.05, 1.0)


func _tick_skid(delta: float) -> void:
	ship.velocity = ship.velocity.move_toward(Vector3.ZERO, 26.0 * delta)
	ship.velocity.y = 0.0
	var ground: float = ship._ground_top_y()
	var step: float = ground + ship._ground_pad() - ship.global_position.y
	if ground == -INF or absf(step) < 2.5:
		ship.global_position += ship.velocity * delta
		if ground != -INF:
			ship.global_position.y = move_toward(ship.global_position.y, ground + ship._ground_pad(), 12.0 * delta)
	else:
		ship.velocity = Vector3.ZERO  # an edge or a wall ends the slide
	ship.rotation.x = lerp_angle(ship.rotation.x, 0.0, 5.0 * delta)
	ship.rotation.z = lerp_angle(ship.rotation.z, 0.0, 5.0 * delta)
	ship.steering.follow(delta)
	ship._cam_shake = maxf(ship._cam_shake, clampf(ship.velocity.length() / 50.0, 0.0, 0.8))
	_dust_t -= delta
	if _dust_t <= 0.0:
		_dust_t = 0.16
		VehicleCrashFX.spawn_impact_vfx(_scene(), ship.global_position + Vector3.DOWN * ship.bottom_offset + ship.global_basis.z * ship._footprint.y * 0.5, "scrape")
	if ship.velocity.length() < 2.0:
		crash_land()


# Down in one piece, but not going anywhere like this
func crash_land() -> void:
	falling = false
	_skidding = false
	parts["engine_l"] = 0.0
	parts["engine_r"] = 0.0
	parts["weapons"] = minf(parts["weapons"], 0.5)
	parts["steering"] = minf(parts["steering"], 0.5)
	ship.hull = maxf(ship.hull, ship.max_hull * 0.12)
	_sync_smoke()
	ship._touch_down("You made it down! Get out and patch the ship up, or recall it at a shipyard")


# Somebody else's ship that came down here
func make_wreck() -> void:
	reset()
	temporary = true
	for p in PARTS:
		parts[p] = 0.0 if p.begins_with("engine") else randf_range(0.1, 0.4)
	ship.hull = ship.max_hull * 0.1
	ship.shields = 0.0
	_sync_smoke()


func _scene() -> Node:
	return get_tree().current_scene if get_tree().current_scene != null else get_tree().root
