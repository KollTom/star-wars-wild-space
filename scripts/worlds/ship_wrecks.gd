class_name ShipWrecks
extends Node3D

# Shot down ships that reach the ground in one piece. Each player has one: the ship they shot down last. It is marked, smokes, and
# its crew defends it (WreckCrew). Once they are beaten the hero can patch it up and fly it for a while. It never belongs to them:
# it is not saved, not in the shipyard, and gone in the end, but never while someone is close to it.
# Co-op: friends see the ship as one of this player's ships (CoopSync), the crew through FightSync. Marker and cargo crate come with
#   &"wreck"  once a second: [people of the crew left, seconds until they leave, place of the cargo crate or null], null = no marker

const SURVIVE_CHANCE: float = 0.55
const LIES_SEC: float = 600.0
const NEAR: float = 90.0
const FLY_AWAY: float = 900.0
const COL := Color(1.0, 0.55, 0.22)

class Wreck:
	var ship: SixDofShip
	var order: int = 0
	var planet: String = ""
	var left: float = LIES_SEC
	var column: Node3D
	var crew: WreckCrew
	var beaten: bool = false
	var crate: SalvageCrate
	var away: float = -1.0  # seconds since the crew took off with it

var world: Node3D
var current: Wreck
var old: Array[Wreck] = []  # replaced while someone was at them. No marker, gone as soon as nobody is there.
var ship: SixDofShip:
	get:
		return current.ship if current != null and is_instance_valid(current.ship) else null
var _orders: int = 0
var _friends: Dictionary = {}  # peer id -> what they sent last
var _friend_crates: Dictionary = {}  # peer id -> SalvageCrate
var _tell_t: float = 0.0


func setup(w: Node3D) -> void:
	world = w
	name = "ShipWrecks"
	add_to_group("ship_wrecks")
	HolonetNet.world_received.connect(_on_world)


func near_planet(pos: Vector3) -> bool:
	return pos.y < ShipDamage.ATMOSPHERE_Y or not world._in_deep_space(pos)


func ships() -> Array[SixDofShip]:
	var out: Array[SixDofShip] = []
	for w: Wreck in _all():
		if is_instance_valid(w.ship):
			out.append(w.ship)
	return out


# The slot of each wreck in CoopSync
func coop_slots() -> Dictionary:
	var out: Dictionary = {}
	for w: Wreck in _all():
		if is_instance_valid(w.ship):
			out["wreck" if w == current else "wreck%d" % w.order] = w.ship
	return out


func _all() -> Array:
	return ([current] if current != null else []) + old


func _in_use(w: Wreck) -> bool:
	return is_instance_valid(w.ship) and (world._player_mode != "foot" and world._controlled_ship == w.ship or world._hero_aboard_ship and world._boarded_ship == w.ship or w.ship.systems.repairing)


# How far the closest player is, friends included
func nearest_person(at: Vector3) -> float:
	var d: float = world._mission_dir._observer().distance_to(at)
	for f: Node3D in world._remote_heroes.values():
		if is_instance_valid(f) and f.visible:
			d = minf(d, f.global_position.distance_to(at))
	return d


func _wanted(w: Wreck) -> bool:
	return _in_use(w) or nearest_person(w.ship.global_position) < NEAR


# Ships are numbered as they are shot down. The one shot down last stays, even when an earlier one falls for longer.
func next_order() -> int:
	_orders += 1
	return _orders


# Where a ship hit at this place comes down in one piece, or INF when it blows up
func claim_spot(model_path: String, from: Vector3, course: Vector3) -> Vector3:
	if ship_id(model_path) == "" or not near_planet(from) or randf() > SURVIVE_CHANCE:
		return Vector3.INF
	return find_spot(from, course)


static func ship_id(model_path: String) -> String:
	for id in ShipCatalog.SHIPS:
		var spec: Dictionary = ShipCatalog.SHIPS[id]
		if str(spec.get("model_path", "")) == model_path and not bool(spec.get("capital_class", false)):
			return str(id)
	return ""


# Open, flat ground ahead of the falling ship, away from the town
func find_spot(from: Vector3, course: Vector3) -> Vector3:
	var h: float = KessaraTerrainBuilder.WRAP_HALF - 60.0
	var ahead: float = atan2(course.z, course.x) if Vector2(course.x, course.z).length() > 1.0 else randf() * TAU
	for i in 60:
		var ang: float = ahead + randf_range(-0.4, 0.4) * (1.0 + i * 0.12)
		var dist: float = randf_range(180.0, 420.0)
		var p := Vector3(wrapf(from.x, -h, h) + cos(ang) * dist, 0.0, wrapf(from.z, -h, h) + sin(ang) * dist)
		if absf(p.x) > h or absf(p.z) > h or Vector2(p.x, p.z).length() < 190.0:
			continue
		p.y = _flat_height(p)
		if p.y != -INF:
			return p
	return Vector3.INF


# Height if a ship can lie here: level, dry and nothing built on it
func _flat_height(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var low: float = INF
	var high: float = -INF
	for off in [Vector3.ZERO, Vector3(8, 0, 8), Vector3(-8, 0, 8), Vector3(8, 0, -8), Vector3(-8, 0, -8)]:
		var at: Vector3 = p + off
		var y: float = world._mission_dir._ground(at.x, at.z)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 60.0, at.z), Vector3(at.x, y - 4.0, at.z), 1))
		if hit.is_empty() or absf((hit["position"] as Vector3).y - y) > 1.0:
			return -INF
		low = minf(low, y)
		high = maxf(high, y)
	return high if high - low < 2.0 and low > -3.0 else -INF


# force: how hard it hit the ground, 0 to 1
func land(model_path: String, spot: Vector3, yaw: float, order: int = 0, force: float = 0.3) -> bool:
	if order == 0:
		order = next_order()
	if current != null and order < current.order:
		return false
	if current != null and is_instance_valid(current.ship) and (current.away >= 0.0 or _wanted(current)):
		old.append(current)
	else:
		_remove(current)
	var w := Wreck.new()
	current = w
	w.order = order
	w.planet = world._current_system_planet
	w.ship = world.SHIP_SCENE.instantiate() as SixDofShip
	w.ship.name = "WreckedShip"
	world.add_child(w.ship)
	w.ship.load_ship_spec(ShipCatalog.get_spec(ship_id(model_path)))
	w.ship.damage.make_wreck()
	w.ship.ship_destroyed.connect(_on_destroyed.bind(w))
	w.ship.pilot_impact_damage.connect(world._on_vehicle_pilot_damage)
	w.ship.global_position = spot + Vector3.UP * (w.ship.bottom_offset - 0.25)
	w.ship.rotation = Vector3(-0.07, yaw, 0.12)
	world._set_ship_deployed(w.ship, true)
	w.ship.set_parked_collision_state()
	w.ship.set_radar_texture(world._flight_hud.get_radar_texture())
	world._apply_camera_far_clip(world._in_orbit_view)
	w.crew = WreckCrew.new(self, w.ship, order, force)
	w.column = VehicleCrashFX.attach_smoke(self, Vector3.ZERO, 5.0, 9.0)
	w.column.global_position = spot + Vector3.UP * 2.0
	VehicleCrashFX.spawn_impact_vfx(world, spot, "hard")
	GameEvents.toast_message.emit("A %s came down in one piece. The crash is on your map" % str(w.ship.ship_spec["name"]))
	return true


func clear() -> void:
	_remove(current)


func _remove(w: Wreck) -> void:
	if w == null:
		return
	if w == current:
		current = null
	old.erase(w)
	w.crew.remove()
	for n: Variant in [w.column, w.crate]:
		if is_instance_valid(n):
			n.queue_free()
	if is_instance_valid(w.ship):
		if world._active_ship == w.ship:
			world._active_ship = world._pad_ship
		if world._controlled_ship == w.ship:
			world._controlled_ship = world._active_ship
		w.ship.queue_free()


func _process(delta: float) -> void:
	for w: Wreck in _all():
		_tick(w, delta)
	var marks: Array = [] if world._in_orbit_view else markers().filter(func(m: Dictionary) -> bool: return m["planet"] == world._current_system_planet)
	world._hud.set_wrecks(marks)
	world._flight_hud.wrecks = marks
	_sync(delta)


func _tick(w: Wreck, delta: float) -> void:
	if not is_instance_valid(w.ship):
		_remove(w)
		return
	if w.ship.is_destroyed:
		return
	if w.away >= 0.0:
		_fly_away(w, delta)
		return
	if is_instance_valid(w.column) and w.ship.damage.can_take_off():
		w.column.queue_free()
	w.left -= delta
	if _in_use(w):
		return
	if w.ship.is_landed and w.planet != world._current_system_planet and world._hero.global_position.distance_to(w.ship.global_position) > 60.0:
		_remove(w)
		return
	if (w.left <= 0.0 or w != current) and not _wanted(w):
		_remove(w)
		return
	if w.beaten:
		return
	w.crew.tick(delta)
	if not w.crew.out:
		return
	if w.crew.alive().is_empty():
		_beat(w)
	elif w.crew.left() <= 0.0 and not _someone_aboard(w):
		_take_off(w)


func _someone_aboard(w: Wreck) -> bool:
	var at: Array = [world._hero.global_position]
	for f: Node3D in world._remote_heroes.values():
		if is_instance_valid(f) and f.visible:
			at.append(f.global_position)
	return at.any(func(p: Vector3) -> bool:
		var l: Vector3 = w.ship.to_local(p)
		return absf(l.x) < w.ship._footprint.x and absf(l.z) < w.ship._footprint.y and absf(l.y) < 7.0)


# Nobody of the crew is left: ship and cargo belong to whoever shot it down
func _beat(w: Wreck) -> void:
	w.beaten = true
	w.crate = _make_crate(w.crew._place(w.ship.rotation.y + PI * 0.25, 2.2), w.ship.rotation.y)
	GameEvents.toast_message.emit("%s The %s and its cargo are yours" % ["Nobody survived the crash." if w.crew.people.is_empty() else "The crew is beaten.", str(w.ship.ship_spec["name"])])


func _make_crate(at: Vector3, yaw: float) -> SalvageCrate:
	var c := SalvageCrate.new()
	c.crate_label = "Ship cargo"
	c.loot_tier = 1
	c.loot_credits = 60
	c.loot_xp = 40
	c.managed_by_world = true
	c.position = at
	c.rotation.y = yaw
	add_child(c)
	return c


func _take_off(w: Wreck) -> void:
	w.crew.remove()
	w.away = 0.0
	if is_instance_valid(w.column):
		w.column.queue_free()
	if w.ship.systems._crash_plume() != null:
		w.ship.systems._crash_plume().queue_free()
	w.ship.damage.reset()
	w.ship.hull = w.ship.max_hull * 0.35
	w.ship.set_physics_process(false)
	w.ship.is_landed = false
	w.ship.velocity = Vector3.ZERO
	AudioDirector.play_sfx_3d("sfoil_actuate", w.ship.global_position, 2.0, 0.0, 120.0)
	GameEvents.toast_message.emit("The crew repaired the %s and is getting away!" % str(w.ship.ship_spec["name"]))


# Straight up, then off along the nose and into the sky. It can still be shot down, but then nothing is left of it.
func _fly_away(w: Wreck, delta: float) -> void:
	var s: SixDofShip = w.ship
	if s.damage.falling:
		s._trigger_catastrophic_destroy(s.global_position)
		HolonetNet.grant_hero_reward(65, 30, {}, "space_combat")
		return
	w.away += delta
	var speed: float = maxf(0.0, w.away - 2.5) * 16.0
	var nose: Vector3 = (-s.global_basis.z).slide(Vector3.UP).normalized()
	s.velocity = Vector3.UP * (minf(w.away * 3.0, 7.0) + speed * 0.4) + nose * minf(speed, 130.0)
	s.global_position += s.velocity * delta
	s.rotation.x = lerp_angle(s.rotation.x, 0.3 if speed > 5.0 else 0.0, delta)
	s.rotation.z = lerp_angle(s.rotation.z, 0.0, delta)
	if w.away > 6.0 and nearest_person(s.global_position) > FLY_AWAY or w.away > 40.0:
		_remove(w)


func _on_destroyed(w: Wreck) -> void:
	w.crew.kill_all()
	if _in_use(w) or world._active_ship == w.ship and world._hero_aboard_ship:
		world._on_ship_destroyed()  # the hero goes down with it and wakes up at home
	get_tree().create_timer(2.2).timeout.connect(_remove.bind(w))


# Landed ships that can't take off: broken engines, or a wreck whose patches are used up
func broken_near(ships: Array[SixDofShip], hpos: Vector3) -> SixDofShip:
	for s in ships:
		if s.visible and s.is_landed and not s.is_destroyed and not s.damage.can_take_off() and not s.systems.repairing and not _has_crew(s) and Vector2(hpos.x - s.global_position.x, hpos.z - s.global_position.z).length() < s._footprint.length() * 0.8 + 4.0 and absf(hpos.y - s.global_position.y) < 8.0:
			return s
	return null


func _has_crew(s: SixDofShip) -> bool:
	return _all().any(func(w: Wreck) -> bool: return w.ship == s and not w.beaten)


# [{planet, pos, label}] of the marked wrecks, the own and the friends'
func markers() -> Array:
	var out: Array = []
	if current != null and is_instance_valid(current.ship) and not current.ship.is_destroyed and current.away < 0.0 and not _in_use(current):
		out.append({"planet": current.planet, "pos": current.ship.global_position, "label": _label(str(current.ship.ship_spec["name"]), _crew_left(current), current.crew.left()), "own": true})
	for pid: int in _friends:
		var d: Variant = _friends[pid]
		var rec: Dictionary = world._coop.fleets.get(pid, {}).get("wreck", {})
		if d == null or not rec.has("xf") or not rec.has("info"):
			continue
		var at: Variant = world._coop.to_world(pid, str(rec["place"]), rec["xf"])
		if at != null:
			var who: String = world._remote_heroes[pid].display_name if world._remote_heroes.has(pid) else "Friend"
			out.append({"planet": world._current_system_planet, "pos": at.origin, "label": "%s: %s" % [who, _label(str(ShipCatalog.get_spec(str(rec["info"]["id"]))["name"]), int(d[0]), float(d[1]))], "own": false})
	return out


func _crew_left(w: Wreck) -> int:
	return w.crew.alive().size() if w.crew.out else w.crew.total


func _label(ship_name: String, crew: int, secs: float) -> String:
	return "Crashed %s" % ship_name + ("" if crew == 0 else " · crew of %d, leaves in %d:%02d" % [crew, int(secs) / 60, int(secs) % 60])


func map_markers() -> Array:
	return markers().map(func(m: Dictionary) -> Dictionary:
		return {
			"planet": m["planet"],
			"pos": Vector2(m["pos"].x, m["pos"].z),
			"label": m["label"],
			"desc": "Beat the crew before they repair it, then patch it up and you can fly it for a while." if m["own"] else "A friend shot this ship down.",
			"kind": "wreck",
		})


# ---------------------------------------------------------------- co-op

func _sync(delta: float) -> void:
	for pid: int in _friends.keys():
		if not world._coop.fleets.get(pid, {}).has("wreck"):
			_friends.erase(pid)
	for pid: int in _friend_crates.keys():
		if not _friends.has(pid) or _friends[pid] == null or _friends[pid][2] == null:
			if is_instance_valid(_friend_crates[pid]):
				_friend_crates[pid].queue_free()
			_friend_crates.erase(pid)
	_tell_t -= delta
	if _tell_t > 0.0 or current == null or not HolonetNet.is_online_coop():
		return
	_tell_t = 1.0
	var d: Variant = null
	if current.away < 0.0 and is_instance_valid(current.ship) and not current.ship.is_destroyed and not _in_use(current):
		d = [_crew_left(current), current.crew.left(), current.crate.global_position if is_instance_valid(current.crate) else null]
	HolonetNet.send_world(&"wreck", d)


func _on_world(pid: int, kind: StringName, d: Variant) -> void:
	if kind != &"wreck" or not (d == null or d is Array and d.size() == 3 and d[0] is int and d[1] is float):
		return
	_friends[pid] = d
	var rec: Dictionary = world._coop.fleets.get(pid, {}).get("wreck", {})
	if d != null and d[2] is Vector3 and not _friend_crates.has(pid) and rec.has("place"):
		var at: Variant = world._coop.to_world(pid, str(rec["place"]), Transform3D(Basis.IDENTITY, d[2]))
		if at != null:
			_friend_crates[pid] = _make_crate(at.origin, 0.0)  # everyone takes their own share, as from every crate
