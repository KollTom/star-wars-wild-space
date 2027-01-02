class_name CrewSeats
extends Node3D

# Who sits where. Shows this player's own body in the pilot's chair or behind the guns, and lets them sit down in a free seat of a ship or
# speeder (theirs or a friend's) to ride along. Where the seats are stands in the ShipCatalog and the VehicleCatalog:
#   "pilot_seat", "gunner_seats", "passenger_seats" of a ship, "seat" (the driver's) and "passenger_seats" of a speeder, each
#   {pos: middle of the cushion, yaw: degrees, drop: height of the cushion above the floor, sit: HeroAnimator.SITTING, chair: true when the
#   model has none there and gets one}
#
# Friends see a seated hero through CoopSync._send_hero(). What is sent besides:
#   &"seat"  reliable when it changes and to everyone who joins, 10x a second while the head or the guns turn:
#            [] or [place, how (HeroAnimator.SITTING), passenger seat or -1, turret or -1, drop, yaw, pitch (of the head, or of the guns)]
# New things go to the end. Each player decides about their own seat; when two take the same one, the lower peer id keeps it.

const GUNNER := {"pos": Vector3(0.0, 0.50, 0.46), "drop": 0.39}  # from the turret
const CHAIR := "res://assets/models/ships/crew_chair.res"  # tools/cut_crew_chair.gd
const CHAIR_BASE := 0.43  # cushion above its foot
const LOOK_MAX := 2.4
const REACH_SHIP := 1.9
const REACH_SPEEDER := 2.6
const REACH_OWN_SPEEDER := 1.25  # only right beside the seat, everywhere else the prompt is to drive
const AFTER_STATIONS := 0.35  # a station at the same distance goes first

var world: Node3D  # mos_vespera.gd
var host: Node3D  # the ship or speeder this player rides in as a passenger, or null
var friends: Dictionary = {}  # peer id -> the last &"seat" of a friend

var _index := -1
var _seat: Dictionary = {}
var _stood := Transform3D.IDENTITY  # relative to host
var _host_at := Vector3.ZERO
var _near: Array = []  # [host, index]
var _ship: SixDofShip  # the ship whose pilot's or gunner's seat holds the own body
var _turret := -1
var _body_out := false
var _sent: Array = []


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "CrewSeats"
	process_physics_priority = 9  # after the ships have moved, before RemoteHero


func _ready() -> void:
	HolonetNet.world_received.connect(_on_world)


func _physics_process(_delta: float) -> void:
	if _body_out:
		if world._player_mode in ["pilot", "turret"]:
			_place_body()
		else:
			leave()
	if world._player_mode == "vehicle" and is_instance_valid(world._active_speeder):
		world._hero.animator.set_look(world._active_speeder._look_yaw, world._active_speeder._aim_pitch)
	if host != null or _index >= 0:
		_ride()
	for pid: int in friends.keys():
		if not HolonetNet.current_room_peers.has(pid):
			friends.erase(pid)
		else:
			_turn_guns(pid)
	_send()


# ---------------------------------------------------------------- seats
# Where the origin of a hero in this seat is, relative to the ship or speeder
static func feet(seat: Dictionary) -> Transform3D:
	var down: float = 0.0 if seat.get("sit") == &"helm" else HeroAnimator.SIT_HEIGHT
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(seat.get("yaw", 0.0)))), seat["pos"] + Vector3.DOWN * down)


static func seats_of(a_host: Node3D) -> Array:
	return (a_host.vehicle_spec if a_host is HoverVehicle else a_host.ship_spec).get("passenger_seats", [])


# The guns turn with the gunner in a turret on the hull. Big ships have consoles on the bridge, the one that is nearer.
static func crew_seat(ship: SixDofShip, turret: int, stood_x: float) -> Dictionary:
	if turret < 0:
		var eyes: Vector3 = ship.ship_spec.get("cockpit_pos", Vector3(0.0, 1.55, 0.0))
		return ship.ship_spec.get("pilot_seat", {"pos": eyes + Vector3.DOWN * 0.77})
	var consoles: Array = ship.ship_spec.get("gunner_seats", [])
	return GUNNER if consoles.is_empty() else consoles[0 if stood_x < 0.0 else 1]


static func chair(seat: Dictionary) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = "CrewChair"
	out.mesh = load(CHAIR)
	out.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(seat.get("yaw", 0.0)))), seat["pos"])
	var foot: float = float(seat["drop"]) - CHAIR_BASE
	if foot > 0.01:
		var post := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.10
		tube.bottom_radius = 0.16
		tube.height = foot
		tube.radial_segments = 16
		tube.material = out.mesh.surface_get_material(0)
		post.mesh = tube
		post.position.y = -CHAIR_BASE - foot * 0.5
		out.add_child(post)
	return out


# What a chair added to a deck is for the physics
static func chair_shape(seat: Dictionary) -> CollisionShape3D:
	var out := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.66, 1.15, 0.70)
	out.shape = box
	out.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(seat.get("yaw", 0.0)))), seat["pos"]) * Transform3D(Basis(), Vector3(0.0, 0.575 - float(seat["drop"]), 0.06))
	return out


# ---------------------------------------------------------------- the own body at the helm and the guns
func take(ship: SixDofShip, turret: int) -> void:
	_forget()
	leave()
	var hero: HeroController = world._hero
	_ship = ship
	_turret = turret
	_seat = crew_seat(ship, turret, ship.to_local(hero.global_position).x)
	_body_out = true
	hero._climb_weapon_holstered = true
	hero._sync_weapon_visibility()
	_pose(&"seated")
	hero.model_root.reparent(self, false)
	hero.model_root.visible = true
	_place_body()
	hero.model_root.reset_physics_interpolation()


func leave() -> void:
	if not _body_out:
		return
	_body_out = false
	_ship = null
	var hero: HeroController = world._hero
	hero.animator.set_sitting(&"")
	hero.model_root.reparent(hero, false)
	hero.model_root.transform = Transform3D.IDENTITY
	hero.model_root.visible = true  # a hidden ship hides its pilot
	hero.model_root.reset_physics_interpolation()
	hero._climb_weapon_holstered = false
	hero._sync_weapon_visibility()
	hero.fp_rig.visible = hero.is_first_person


# Where the own body is at the helm or behind the guns, relative to the ship
func body_at() -> Transform3D:
	if _turret >= 0 and _seat == GUNNER and _turret < _ship.turrets.size():
		var gun: ShipTurretStation = _ship.turrets[_turret]
		return Transform3D(Basis(Vector3.UP, gun.aim_yaw), gun.position) * feet(_seat)
	return feet(_seat)


func _place_body() -> void:
	var body: Node3D = world._hero.model_root
	body.visible = is_instance_valid(_ship) and _ship.visible
	if body.visible:
		body.global_transform = _ship.global_transform.orthonormalized() * body_at()


# In the driver's seat of a speeder, or on an animal
func mount(speeder: HoverVehicle) -> void:
	_seat = speeder.vehicle_spec.get("seat", {})
	_pose(_seat.get("sit", &"astride"))


func _pose(how: StringName) -> void:
	var body: HeroAnimator = world._hero.animator
	body.cancel_action_and_override()
	body.update_locomotion(&"idle_unarmed")
	body.set_sitting(how, float(_seat.get("drop", 0.45)))
	body.set_look(0.0, 0.0)


# ---------------------------------------------------------------- riding along
func offer(try_cand: Callable, hpos: Vector3) -> void:
	_near = []
	for h: Node3D in _hosts():
		var at: Vector3 = h.global_transform.orthonormalized().affine_inverse() * hpos
		var reach: float = REACH_SHIP + AFTER_STATIONS
		if h is HoverVehicle:
			reach = REACH_SPEEDER if _is_friends(h) else REACH_OWN_SPEEDER
			if absf(at.y) > 2.5:
				continue
		else:
			var cabin: Dictionary = h.ship_spec["cabin_bounds"]
			if not AABB(cabin["min"], cabin["max"] - cabin["min"]).grow(0.3).has_point(at):
				continue
		var list: Array = seats_of(h)
		for i in list.size():
			var to: Vector3 = list[i]["pos"] - at
			var d: float = Vector2(to.x, to.z).length() + (0.0 if h is HoverVehicle else AFTER_STATIONS)
			if d < reach and not _is_taken(h, i) and try_cand.call("sit", "Ride along in the %s" % h.vehicle_spec["name"] if h is HoverVehicle else "Sit down", d, reach):
				_near = [h, i]


func near_node() -> Node3D:
	return _near[0] if not _near.is_empty() and is_instance_valid(_near[0]) and _near[0] is HoverVehicle else null


func sit_down() -> void:
	if _near.is_empty() or not is_instance_valid(_near[0]) or _is_taken(_near[0], _near[1]):
		return
	var hero: HeroController = world._hero
	host = _near[0]
	_index = _near[1]
	_seat = seats_of(host)[_index]
	_host_at = host.global_position
	_stood = host.global_transform.orthonormalized().affine_inverse() * hero.global_transform
	hero.set_sitting(true)
	hero._yaw = 0.0  # from now on relative to the seat
	hero._pitch = 0.0
	_pose(&"rider")
	_ride()
	hero.reset_physics_interpolation()


# Back to where they stood before; beside a speeder that drove on
func stand_up() -> void:
	var hero: HeroController = world._hero
	var from: Node3D = host
	var seat: Dictionary = _seat
	_forget()
	hero.set_sitting(false)
	var frame: Transform3D = from.global_transform.orthonormalized()
	var at: Vector3 = frame * _stood.origin
	var yaw: float = _stood.basis.get_euler().y
	if from is HoverVehicle:
		yaw += from.rotation.y
		if from.global_position.distance_to(_host_at) > 0.5:
			at = _beside(from, seat)
	else:
		var flying: bool = not from.is_landed
		yaw += 0.0 if flying else from.rotation.y
		world._boarded_ship = from
		world._hero_aboard_ship = true
		world._riding = flying and _is_friends(from)
		world._ride_xf = from.global_transform
	hero._yaw = yaw
	hero.set_ship_gravity_frame(from if from is SixDofShip and not from.is_landed else null)
	hero.global_position = at
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()


func _ride() -> void:
	var hero: HeroController = world._hero
	if not hero.is_sitting or world._player_mode != "foot":  # dead, or put somewhere else
		_forget()
		return
	if not is_instance_valid(host) or not host.visible and not (_is_friends(host) and world._coop.is_here(host)):
		_forget()
		hero.set_sitting(false)
		if world._in_orbit_view:
			world._lost_ride()
		else:
			hero.set_ship_gravity_frame(null)
			hero.global_position = world._clamp_above_surface(hero.global_position)
		return
	var frame: Transform3D = host.global_transform.orthonormalized()
	if host is HoverVehicle:
		frame.origin = world._on_observer_side(frame.origin)
	hero._yaw = clampf(hero._yaw, -LOOK_MAX, LOOK_MAX)
	hero.global_transform = frame * feet(_seat) * Transform3D(Basis(Vector3.UP, hero._yaw), Vector3.ZERO)
	hero.model_root.rotation.y = -hero._yaw
	hero.animator.set_look(hero._yaw, hero._pitch)


func _forget() -> void:
	if _index < 0:
		return
	host = null
	_index = -1
	var hero: HeroController = world._hero
	hero.is_sitting = false
	hero.collision_shape.disabled = false
	hero.model_root.rotation.y = 0.0
	hero.animator.set_sitting(&"")


func _beside(speeder: HoverVehicle, seat: Dictionary) -> Vector3:
	var near_side: float = signf(seat["pos"].x)
	var out: Vector3
	for side: float in [-near_side, near_side]:
		var to: Vector3 = speeder.global_transform * Vector3(side * (float(speeder.vehicle_spec["half_w"]) + 1.35), 0.6, seat["pos"].z)
		var q := PhysicsRayQueryParameters3D.create(speeder.global_transform * Vector3(0.0, 1.6, seat["pos"].z), to, 1 << 0, [speeder.get_rid()])
		if side == near_side and out != Vector3.ZERO and not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			break  # a wall on that side
		out = to
	return world._ground_under(out, speeder)


# ---------------------------------------------------------------- co-op
# Every ship and speeder near by that could have a free seat
func _hosts() -> Array:
	var out: Array = Array(world._get_player_ships(), TYPE_NIL, &"", null)  # untyped, speeders go in too
	out.append(world._left_speeder if world._left_speeder != null else world._active_speeder)
	if world._coop != null:
		for recs: Dictionary in world._coop.fleets.values():
			for rec: Dictionary in recs.values():
				out.append(rec.get("ghost"))
	return out.filter(func(h: Variant) -> bool: return is_instance_valid(h) and h.visible and not h.is_destroyed and not seats_of(h).is_empty())


func _is_friends(h: Node3D) -> bool:
	return world._coop != null and world._coop._place_on(h) != ""


# "<peer id of the owner>:<slot>", the same in every game
func _key(h: Node3D) -> String:
	var on: String = world._coop._place_on(h)
	return on.trim_prefix("on:") if on != "" else "%d:%s" % [multiplayer.get_unique_id(), world._coop._slot_of(h)]


static func _key_of(pid: int, place: String) -> String:
	return place.trim_prefix("on:") if place.begins_with("on:") else "%d:%s" % [pid, place.trim_prefix("ship:")]


func _is_taken(h: Node3D, index: int) -> bool:
	return friends.keys().any(func(pid: int) -> bool: return _holds(pid, h, index))


func _holds(pid: int, h: Node3D, index: int) -> bool:
	var s: Array = friends[pid]
	return not s.is_empty() and s[2] == index and _key_of(pid, s[0]) == _key(h)


func _state() -> Array:
	var on: Node3D = host
	var look := Vector2(world._hero._yaw, world._hero._pitch)
	var gun := -1
	match world._player_mode:
		"vehicle":
			on = world._active_speeder
			look = Vector2(on._look_yaw, on._aim_pitch)
		"pilot", "turret":
			on = _ship
			look = Vector2.ZERO
			gun = _turret
			if gun >= 0 and is_instance_valid(_ship) and gun < _ship.turrets.size():
				look = Vector2(_ship.turrets[gun].aim_yaw, _ship.turrets[gun].aim_pitch)
	if not is_instance_valid(on):
		return []
	var place: String = world._coop._place_on(on)
	if place == "":
		place = "ship:" + world._coop._slot_of(on)
	return [place, world._hero.animator.get_sitting(), _index, gun, float(_seat.get("drop", 0.45)), look.x, look.y]


func _send() -> void:
	if not HolonetNet.is_online_coop() or Engine.get_physics_frames() % 6 != 0:
		return
	var now: Array = _state()
	if now == _sent:
		return
	var other_seat: bool = now.slice(0, 5) != _sent.slice(0, 5)
	_sent = now
	HolonetNet.send_world(&"seat", now, other_seat)


func _on_world(pid: int, kind: StringName, data: Variant) -> void:
	if kind == &"hello":
		HolonetNet.send_world(&"seat", _sent, true, pid)
	elif kind == &"seat" and _is_seat(data):
		friends[pid] = data
		if world._remote_heroes.has(pid):
			world._remote_heroes[pid].seat = data
		if _index >= 0 and is_instance_valid(host) and pid < multiplayer.get_unique_id() and _holds(pid, host, _index):
			stand_up()
			GameEvents.toast_message.emit("Somebody else was faster, the seat is taken")


static func _is_seat(data: Variant) -> bool:
	return data is Array and (data.is_empty() or data.size() >= 7 and data[0] is String and data[1] is StringName and data[2] is int and data[3] is int
		and data.slice(4, 7).all(func(v: Variant) -> bool: return v is float and is_finite(v)))


# The guns of a friend's ship point where the friend at them looks
func _turn_guns(pid: int) -> void:
	var s: Array = friends[pid]
	if s.is_empty() or s[3] < 0 or not s[0].begins_with("ship:"):
		return
	var ghost: Variant = world._coop.fleets.get(pid, {}).get(s[0].trim_prefix("ship:"), {}).get("ghost")
	if is_instance_valid(ghost) and ghost is SixDofShip and s[3] < ghost.turrets.size():
		var gun: ShipTurretStation = ghost.turrets[s[3]]
		gun.apply_remote_aim(lerp_angle(gun.aim_yaw, s[5], 0.2), lerpf(gun.aim_pitch, s[6], 0.2))
