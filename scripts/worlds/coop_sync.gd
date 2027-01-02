class_name CoopSync
extends Node3D

# Shows this player's ships, speeder and seat to the friends in the same co-op session, and theirs here.
# Every player owns their ships: the owner simulates them, everyone else sees a ghost that only follows.
#
# Position frames ("place"): a planet id, "space" (sector coordinates), "ship:<slot>" (relative to that ship of the same player)
# or "on:<peer id>:<slot>" (relative to another player's big ship: what flies in or out of it, stands in its hangar or walks in it).
#
# What is sent per ship:
#   &"fleet"  reliable, when it changes and to everyone who joins: {slot: {id, bp (own designs only), up (upgrades)}}
#   &"ships"  20x a second while it flies, once a second while it stands: [[slot, place, position, rotation, velocity,
#             throttle (speeder: bank angle), flags, damage (ShipDamage.look(), left out while nothing is broken)], ...]
#   &"cuts"   what a lightsaber did: [slot of the own ship or "", place and position of anything else, lines, how far each part is cut
#             (SaberCuts.apply()), true when the ship is new again, true when it happened earlier]
#   &"burn"   how many seconds this hero still burns (HeroFire), twice a second while they do and once when it is out
# Not sent: hull and shields. New things go to the end of the array, _on_world() ignores what it doesn't know. Ghosts take no damage here (six_dof_ship.gd: remote_driven), only the owner decides about it.

const SEND_EVERY := 0.05
const SFOILS := 1
const LANDED := 2
const LIGHTS := 4
const RAMP := 8
const SHOWN := 16
const DESTROYED := 32
const GONE_AFTER := 1000  # ms
const CHANGE_OVER := 200.0  # metres
const EYES := 1.62  # of a hero above the feet; sitting only bends arms and legs, see HeroAnimator

var world: Node3D  # mos_vespera.gd
var fleets: Dictionary = {}  # peer id -> {slot: record}, a record holds info, place, xf, vel, thr, flags, at (ms), ghost, covered

var _accum := 0.0
var _tick := 0
var _sent_fleet: Dictionary = {}
var _sent_flags: Dictionary = {}
var _sent_burning := false
var _parked_at: Dictionary = {}  # slot -> [position, planet]: a parked ship stays on its planet when the player leaves


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "CoopSync"


func _ready() -> void:
	HolonetNet.world_received.connect(_on_world)
	HolonetNet.send_world(&"hello", null, true)


func _physics_process(delta: float) -> void:
	if not HolonetNet.is_online_coop() and fleets.is_empty():
		return
	for pid: int in fleets.keys():
		if HolonetNet.current_room_peers.has(pid):
			continue
		for rec: Dictionary in fleets[pid].values():
			_free_ghost(rec)
		fleets.erase(pid)
	_move_ghosts(delta)
	_accum += delta
	if _accum < SEND_EVERY or not HolonetNet.is_online_coop():
		return
	_accum = 0.0
	_tick += 1
	_send_ships()
	_send_hero()


# ---------------------------------------------------------------- own ships
func own_ships() -> Dictionary:
	var out: Dictionary = {}
	for e: Array in [["pad", world._pad_ship], ["cap", world._capital_ship], ["speeder", world._left_speeder if world._left_speeder != null else world._active_speeder], ["mount", world._keeper.riding]]:
		if is_instance_valid(e[1]):
			out[e[0]] = e[1]
	for i: int in world._hangar_ships.size():
		if is_instance_valid(world._hangar_ships[i]):
			out["h%d" % i] = world._hangar_ships[i]
	out.merge(world._wrecks.coop_slots())
	var flown: SixDofShip = world._controlled_ship
	if is_instance_valid(flown) and not out.values().has(flown):
		out["prize"] = flown  # the hacked cruiser of a mission
	return out


func _slot_of(ship: Node3D) -> String:
	var slot: Variant = own_ships().find_key(ship)
	return str(slot) if slot != null else ""


func _info(ship: Node3D) -> Dictionary:
	if ship is HoverVehicle:
		return {"id": ship.vehicle_id, "up": ship._applied_upgrades}
	var spec: Dictionary = (ship as SixDofShip).ship_spec
	var out := {"id": str(spec.get("id", "")), "up": world._get_saved_ship_upgrades(str(spec.get("id", "")))}
	if spec.has("custom_bp_dict"):
		out["bp"] = spec["custom_bp_dict"]
	return out


func _send_ships() -> void:
	var ships: Dictionary = own_ships()
	if _tick % 10 == 0:
		var fleet: Dictionary = {}
		for slot: String in ships:
			fleet[slot] = _info(ships[slot])
		if fleet != _sent_fleet:
			_sent_fleet = fleet.duplicate(true)
			HolonetNet.send_world(&"fleet", fleet, true)
	var out: Array = []
	for slot: String in ships:
		var s: CharacterBody3D = ships[slot]
		var flags: int = _flags(s)
		if (_tick % 20 == 0) or flags != _sent_flags.get(slot, -1) or _is_moving(s, flags):
			_sent_flags[slot] = flags
			var f: Array = _frame_of(slot, s)
			out.append([slot, f[0], f[1], f[2], f[3], s.throttle if s is SixDofShip else s._bank_rad, flags])
			var broken: Array = s.damage.look() if s is SixDofShip else []
			if not broken.is_empty():
				out[-1].append(broken)
	if not out.is_empty():
		HolonetNet.send_world(&"ships", out)


func _is_moving(s: CharacterBody3D, flags: int) -> bool:
	return flags & SHOWN and (s.velocity.length() > 0.05 or not flags & LANDED or bool(s.get_meta("_tk_held", false)))


func _flags(s: CharacterBody3D) -> int:
	var f: int = (SHOWN if s.visible else 0) | (DESTROYED if s.is_destroyed else 0)
	if s is SixDofShip:
		f |= (SFOILS if s.sfoils_open else 0) | (LANDED if s.is_landed else 0) | (LIGHTS if s.systems.lights_on else 0) | (RAMP if s.systems.ramp_open else 0)
	elif not s.pilot_active:
		f |= LANDED
	return f


# [place, position, rotation, velocity] of one of the own ships
func _frame_of(slot: String, s: CharacterBody3D) -> Array:
	var rot: Quaternion = s.global_basis.get_rotation_quaternion()
	var big: SixDofShip = world._guest_bays.get(s, world._carrier if world._carried == s else null)
	if is_instance_valid(big) and _place_on(big) != "":
		var on: Transform3D = big.global_transform.affine_inverse() * s.global_transform
		return [_place_on(big), on.origin, on.basis.get_rotation_quaternion(), Vector3.ZERO if s.is_landed else big.global_basis.inverse() * s.velocity]
	if world._hangar_dock_xfs.has(s) and is_instance_valid(world._capital_ship) and not (world._controlled_ship == s and world._player_mode == "pilot"):
		var dock: Transform3D = world._hangar_dock_xfs[s]
		return ["ship:cap", dock.origin, dock.basis.get_rotation_quaternion(), Vector3.ZERO]
	if world._in_orbit_view and s.global_position.y > world.ATMO_SWAP_DOWN_Y:
		_parked_at.erase(slot)
		return ["space", world._unified_space.to_sector(s.global_position), rot, s.velocity]
	var here: Array = _parked_at.get(slot, [])
	if here.is_empty() or _wrapped(s.global_position - here[0]).length() > 1.0:
		here = [s.global_position, world._current_system_planet]
		_parked_at[slot] = here
	return [here[1], s.global_position, rot, s.velocity]


func tell_cuts(ship: Node3D, lines: Array, worn: Dictionary, fresh: bool, to_peer: int = 0) -> void:
	var fight: FightSync = world.fight
	HolonetNet.send_world(&"cuts", [_slot_of(ship), fight._here(), fight._out(ship.global_position), lines, worn, fresh, to_peer != 0], true, to_peer)


func _on_cuts(pid: int, d: Array) -> void:
	if d[0] == "":
		var at: Variant = world.fight._in(pid, d[1], d[2])
		for h: Node3D in SaberCuts.near(at, get_tree()) if at != null else []:
			if not SaberCuts.is_safe(h) and _slot_of(h) == "" and _wrapped(h.global_position - at).length() < 6.0:
				SaberCuts.of(h).apply(d[3], d[4], d[6])
				return
		return
	# Kept for when the ghost is made, or made again
	var rec: Dictionary = fleets.get_or_add(pid, {}).get_or_add(d[0], {})
	if d[5] or not rec.has("cuts"):
		rec["cuts"] = [[], {}]
	rec["cuts"][0] = (rec["cuts"][0] + d[3]).slice(-SaberCuts.MAX_LINES)
	rec["cuts"][1] = d[4]
	var ghost: Variant = rec.get("ghost")
	if not is_instance_valid(ghost):
		return
	if d[5]:
		SaberCuts.clear(ghost)
		_free_ghost(rec)
	else:
		SaberCuts.of(ghost).apply(d[3], d[4], d[6] or not ghost.visible)


static func _wrapped(d: Vector3) -> Vector3:
	var half: float = KessaraTerrainBuilder.WORLD_SIZE * 0.5
	return Vector3(wrapf(d.x, -half, half), d.y, wrapf(d.z, -half, half))


# ---------------------------------------------------------------- own hero
func _send_hero() -> void:
	var h: HeroController = world._hero
	if h == null:
		return
	var place: String = "space" if world._in_orbit_view else world._current_system_planet
	var xf: Transform3D = h.global_transform
	var loco: StringName = h.animator.get_current_state() if h.animator != null else &"idle_unarmed"
	var weapon: int = int(h.weapon_mode)
	var aboard: Node3D = null
	if world._player_mode == "vehicle":
		aboard = world._active_speeder
		if aboard is RideAnimal:
			loco = &"astride"
	elif world._player_mode in ["pilot", "turret"]:
		aboard = world._controlled_ship if world._player_mode == "pilot" else world._active_ship
		if aboard != null:
			xf = aboard.global_transform * seat_of(aboard, world._active_turret_idx if world._player_mode == "turret" else -1)
			loco = &"idle_unarmed" if bool(aboard.ship_spec.get("capital_class", false)) else &"seated"
			weapon = HeroController.WeaponMode.UNARMED
	elif world._hero_aboard_ship and is_instance_valid(world._boarded_ship) and not world._boarded_ship.is_landed:
		aboard = world._boarded_ship
	if aboard != null and _slot_of(aboard) != "":
		place = "ship:" + _slot_of(aboard)
		xf = aboard.global_transform.affine_inverse() * xf
	elif aboard != null and _place_on(aboard) != "":
		place = _place_on(aboard)
		xf = aboard.global_transform.affine_inverse() * xf
	elif place == "space":
		xf.origin = world._unified_space.to_sector(xf.origin)
	var lit: bool = h.saber_3p != null and h.saber_3p.ignited
	HolonetNet.send_state_snapshot(xf.origin, xf.basis.get_euler().y, h._pitch, loco, weapon, lit, h.is_blocking, h.is_downed, h.health.hp, place, h._lean)
	if h.fire.is_burning() != _sent_burning or _sent_burning and _tick % 10 == 0:
		HolonetNet.send_world(&"burn", h.fire.left, h.fire.is_burning() != _sent_burning)
		_sent_burning = h.fire.is_burning()


# Where the feet of someone in the pilot seat (turret -1) or a turret are, relative to the ship
static func seat_of(ship: SixDofShip, turret: int) -> Transform3D:
	if turret >= 0 and turret < ship.turrets.size():
		return Transform3D(Basis.IDENTITY, ship.to_local(ship.turrets[turret].get_camera().global_position) + Vector3.DOWN * EYES)
	var eyes: Vector3 = ship.ship_spec.get("cockpit_pos", Vector3(0.0, 1.55, 0.0))
	# That is where the camera is. In some ships that is in front of the canopy, but the head belongs behind the glass.
	var camera: Vector3 = eyes
	var best := INF
	for g: Array in _glass_of(ship):
		var points: PackedVector3Array = g[0].mesh.surface_get_arrays(g[1])[Mesh.ARRAY_VERTEX]
		var box := AABB(points[0], Vector3.ZERO)
		for p in points:
			box = box.expand(p)
		if box.grow(0.2).has_point(g[0].to_local(ship.to_global(camera))):
			eyes = camera
			break
		var head: Vector3 = ship.to_local(g[0].to_global(box.get_center() + Vector3(0.0, 0.0, box.size.z * 0.2)))
		if head.distance_to(camera) < minf(best, 4.0):  # not the glass of a turret
			best = head.distance_to(camera)
			eyes = head
	return Transform3D(Basis.IDENTITY, eyes + Vector3.DOWN * EYES)


# [mesh, surface] of the canopy glass
static func _glass_of(ship: SixDofShip) -> Array:
	var out: Array = []
	for n in ship._model_root.find_children("*", "MeshInstance3D", true, false) if ship._model_root != null else []:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count() if mi.mesh != null else 0:
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name == "CanopyGlass":
				out.append([mi, i])
	return out


# ---------------------------------------------------------------- friends
func _on_world(pid: int, kind: StringName, data: Variant) -> void:
	match kind:
		&"hello":
			HolonetNet.send_world(&"fleet", _sent_fleet, true, pid)
			for s: Node3D in own_ships().values():
				var cuts: SaberCuts = SaberCuts.of(s, false)
				if cuts != null:
					tell_cuts(s, cuts.state()[0], cuts.worn, true, pid)
			_sent_flags.clear()
		&"fleet" when data is Dictionary:
			var recs: Dictionary = fleets.get_or_add(pid, {})
			for slot: String in recs.keys():
				if not data.has(slot):
					_free_ghost(recs[slot])
					recs.erase(slot)
			for slot: String in data:
				var rec: Dictionary = recs.get_or_add(slot, {"place": ""})
				if rec.get("info", {}) != data[slot]:
					_free_ghost(rec)
					rec["info"] = data[slot]
		&"door" when is_instance_valid(world._capital_ship):
			world._capital_ship.systems.toggle_ramp()
		&"cuts" when data is Array:
			_on_cuts(pid, data)
		&"burn" when data is float and world._remote_heroes.has(pid):
			world._remote_heroes[pid].show_fire(data)
		&"ships" when data is Array:
			var recs: Dictionary = fleets.get_or_add(pid, {})
			for s: Array in data:
				var rec: Dictionary = recs.get_or_add(s[0], {})
				rec["place"] = s[1]
				rec["xf"] = Transform3D(Basis(s[3] as Quaternion), s[2])
				rec["vel"] = s[4]
				rec["thr"] = s[5]
				rec["flags"] = s[6]
				rec["broken"] = s[7] if s.size() > 7 and s[7] is Array else []
				rec["pid"] = pid
				rec["at"] = Time.get_ticks_msec()


# A transform a friend sent, in this player's world. null when it is somewhere this player can't see.
func to_world(pid: int, place: String, xf: Transform3D) -> Variant:
	if place.begins_with("ship:"):
		var rec: Dictionary = fleets.get(pid, {}).get(place.substr(5), {})
		if not rec.has("xf") or str(rec["place"]) == place:
			return null
		var ghost: Node3D = rec.get("ghost")
		if ghost != null and ghost.visible:
			return ghost.global_transform.orthonormalized() * xf
		var ship: Variant = to_world(pid, str(rec["place"]), rec["xf"])
		return ship * xf if ship != null else null
	if place.begins_with("on:"):
		var on: PackedStringArray = place.split(":")
		if on.size() != 3:
			return null
		if on[1].to_int() == multiplayer.get_unique_id():
			var mine: Node3D = own_ships().get(on[2])
			return mine.global_transform.orthonormalized() * xf if mine != null and mine.visible else null
		var at: String = str(fleets.get(on[1].to_int(), {}).get(on[2], {}).get("place", "on:"))
		return to_world(on[1].to_int(), "ship:" + on[2], xf) if not at.begins_with("on:") else null  # a big ship never stands in another
	# Where the air ends the two games change over at slightly different moments
	var near: float = CHANGE_OVER if world._friends_ship() != null else 0.0
	if place == "space":
		xf.origin = world._unified_space.from_sector(xf.origin)
		# From the ground, a ship that just left the atmosphere is still right above
		if world._in_orbit_view or (xf.origin.y > world.ATMO_SWAP_DOWN_Y - near and world._unified_space.body_drift(world._current_system_planet) < 50.0):
			return xf
		return null
	if place != world._current_system_planet or world._in_orbit_view and (near == 0.0 or xf.origin.y < world.ATMO_SWAP_DOWN_Y - near):
		return null
	xf.origin = world._on_observer_side(xf.origin)
	return xf


func _move_ghosts(delta: float) -> void:
	var standing: Array = []  # [position, radius] of landed ships that hide others at the same place
	var mine: Array = [[world._hero.global_position, 1.0]]  # a ship must not appear around what is there already
	for s: Node3D in own_ships().values():
		if s.visible:
			var o: Array = [s.global_position, _radius(_info(s)["id"])]
			mine.append(o)
			if _flags(s) & LANDED:
				standing.append(o)
	for pid: int in fleets:
		for slot: String in fleets[pid]:
			var rec: Dictionary = fleets[pid][slot]
			if not rec.has("xf") or not rec.has("info"):
				continue
			var flags: int = rec["flags"]
			var xf: Transform3D = rec["xf"]
			# Ahead by the time since the packet, and by what the ghost lags behind while it follows smoothly
			xf.origin += (rec["vel"] as Vector3) * (minf((Time.get_ticks_msec() - int(rec["at"])) * 0.001, 0.4) + 0.1)
			var at: Variant = to_world(pid, rec["place"], xf)
			var show: bool = at != null and flags & SHOWN != 0 and not flags & DESTROYED
			rec["covered"] = false
			if show and str(rec["place"]).begins_with("ship:"):
				rec["covered"] = bool(fleets[pid].get("cap", {}).get("covered", false))
			elif show and flags & LANDED and not str(rec["place"]).begins_with("on:"):
				# Everyone's ships start on the same pad. shortcut: only the own ship shows there, until there is a pad per player
				var r: float = _radius(rec["info"]["id"])
				for o: Array in standing:
					if o[1] == r and _wrapped(at.origin - o[0]).length() < r * 2.0:
						rec["covered"] = true
				if not is_instance_valid(rec.get("ghost")) or not rec["ghost"].visible:
					for o: Array in mine:
						if _wrapped(at.origin - o[0]).length() < r + o[1]:
							rec["covered"] = true
				if not rec["covered"]:
					standing.append([at.origin, r])
			show = show and not rec["covered"]
			var ghost: Node3D = rec.get("ghost")
			if ghost == null:
				if not show:
					continue
				ghost = _make_ghost(rec["info"])
				rec["ghost"] = ghost
				if rec.has("cuts"):
					SaberCuts.of(ghost).apply(rec["cuts"][0], rec["cuts"][1], true)
			if flags & DESTROYED and ghost.visible and ghost._model_root.visible:  # not when it is cut in two
				VehicleCrashFX.spawn_impact_vfx(world, ghost.global_position, "catastrophic")
				VehicleCrashFX.spawn_wreckage_breakup(world, ghost.global_transform, rec["vel"], Color(0.56, 0.54, 0.50), 1.0)
			if show:
				ghost.set_meta("seen", Time.get_ticks_msec())
			_set_solid(ghost, show and (flags & LANDED != 0 or ghost == world._friends_ship() or world._guest_bays.values().has(ghost)))
			if not show:
				ghost.visible = false
				ghost.set_physics_process(false)
				continue
			_follow(ghost, slot, rec, at, delta)


func _follow(ghost: Node3D, slot: String, rec: Dictionary, at: Transform3D, delta: float) -> void:
	var flags: int = rec["flags"]
	var docked: bool = str(rec["place"]).begins_with("ship:")
	if str(rec["place"]).begins_with("on:"):
		# Glides beside the big ship, which itself may be fast: only what it moves relative to that is smoothed
		var big: Transform3D = to_world(rec["pid"], rec["place"], Transform3D.IDENTITY)
		var to: Transform3D = big.affine_inverse() * at
		var from: Transform3D = rec["on"] if rec.get("on_place") == rec["place"] else big.affine_inverse() * ghost.global_transform.orthonormalized()
		if not ghost.visible or from.origin.distance_to(to.origin) > 120.0:
			from = to
		rec["on"] = from.interpolate_with(to, 1.0 - exp(-10.0 * delta))
		at = big * (rec["on"] as Transform3D)
		ghost.global_transform = at
	rec["on_place"] = rec["place"]
	if not ghost.visible or docked or ghost.global_position.distance_to(at.origin) > maxf(40.0, (rec["vel"] as Vector3).length()):
		ghost.global_transform = at
		if not ghost.visible or not docked:
			ghost.reset_physics_interpolation()
	ghost.visible = true
	if ghost is HoverVehicle:
		ghost.global_transform = ghost.global_transform.orthonormalized().interpolate_with(at, 1.0 - exp(-10.0 * delta))
		if ghost is RideAnimal:
			ghost.mirror(rec["vel"], rec["thr"], delta)
			return
		ghost._model_root.rotation.z = lerpf(ghost._model_root.rotation.z, rec["thr"], 1.0 - exp(-10.0 * delta))
		ghost._thruster_fx.emitting = (rec["vel"] as Vector3).length() > 2.0
		return
	ghost.set_physics_process(not docked)
	ghost.apply_remote_state(at.origin, at.basis.get_rotation_quaternion(), rec["vel"], rec["thr"], flags & SFOILS != 0)
	ghost.is_landed = flags & LANDED != 0
	ghost.systems.ramp_open = flags & RAMP != 0
	if ghost.systems.lights_on != (flags & LIGHTS != 0):
		ghost.systems.set_lights(flags & LIGHTS != 0, true)
	ghost.damage.show_look(rec["broken"])
	var column: bool = slot.begins_with("wreck") and ghost.is_landed and not ghost.damage.can_take_off()
	if column != is_instance_valid(rec.get("column")):
		if column:
			rec["column"] = VehicleCrashFX.attach_smoke(ghost, Vector3.UP * 2.0, 5.0, 9.0)
		else:
			rec["column"].free()
	ghost._trail_fx.emitting = not ghost.is_landed and ghost.damage.engine_power() > 0.0 and (rec["vel"] as Vector3).length() > 2.0


func _make_ghost(info: Dictionary) -> Node3D:
	var id: String = str(info["id"])
	if VehicleCatalog.VEHICLES.has(id) or CreatureCatalog.RIDES.has(id):
		var v: HoverVehicle = RideAnimal.new(id) if CreatureCatalog.RIDES.has(id) else HoverVehicle.new()
		if not v is RideAnimal:
			v.vehicle_spec = VehicleCatalog.get_spec(id)
		add_child(v)
		v.load_vehicle_spec(v.vehicle_spec)
		v.apply_modular_upgrades(info["up"])
		v.remove_from_group("force_telekinesis_vehicles")
		v.remove_from_group("targetable_vehicles")
		v.set_physics_process(false)
		v.set_process_unhandled_input(false)
		v.visible = false
		return v
	var s := world.SHIP_SCENE.instantiate() as SixDofShip
	s.ship_spec = ShipCatalog.from_custom_blueprint(info["bp"]) if info.has("bp") else ShipCatalog.get_spec(id)
	s.remote_driven = true
	add_child(s)
	s.load_ship_spec(s.ship_spec)
	if not (info["up"] as Dictionary).is_empty():
		s.apply_modular_upgrades(info["up"])
	s.remove_from_group("targetable_ships")
	# The canopy glass of the models is solid because the pilot's own camera never shows it; here the friend must be visible inside
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.35, 0.48, 0.55, 0.28)
	glass.roughness = 0.08
	for g: Array in _glass_of(s):
		(g[0] as MeshInstance3D).set_surface_override_material(g[1], glass)
	s.set_process_unhandled_input(false)
	s.systems.set_process_unhandled_input(false)
	s.process_physics_priority = -1  # first, so whatever flies along with it is not a tick behind
	s.visible = false
	return s


# Only a landed ghost can be bumped into and walked on; a flying one would push people around
func _set_solid(ghost: Node3D, on: bool) -> void:
	if ghost.has_meta("solid") and bool(ghost.get_meta("solid")) == on:
		return
	ghost.set_meta("solid", on)
	(ghost as CharacterBody3D).collision_layer = 1 if on and ghost is HoverVehicle else 0
	world._set_subtree_collision(ghost, on)


func set_solid(ghost: Node3D) -> void:
	_set_solid(ghost, true)


# Friends' ships with a hangar that are in sight
func big_ships() -> Array[SixDofShip]:
	var out: Array[SixDofShip] = []
	for pid: int in fleets:
		var ghost: Variant = fleets[pid].get("cap", {}).get("ghost")
		if is_instance_valid(ghost) and ghost is SixDofShip and ghost.ship_spec.has("hangar_bay") and is_here(ghost):
			out.append(ghost)
	return out


# A moment without news, or at the change from air to space, doesn't count as gone
func is_here(ghost: Variant) -> bool:
	return is_instance_valid(ghost) and Time.get_ticks_msec() - int(ghost.get_meta("seen", -GONE_AFTER)) < GONE_AFTER


func _place_on(ghost: Node3D) -> String:
	for pid: int in fleets:
		for slot: String in fleets[pid]:
			if is_same(fleets[pid][slot].get("ghost"), ghost):
				return "on:%d:%s" % [pid, slot]
	return ""


# Opens or shuts the hangar door of a friend's big ship. Its own player does it, so everyone sees the same.
func ask_door(big: SixDofShip) -> void:
	for pid: int in fleets:
		if fleets[pid].get("cap", {}).get("ghost") == big:
			HolonetNet.send_world(&"door", true, true, pid)


func _free_ghost(rec: Dictionary) -> void:
	if is_instance_valid(rec.get("ghost")):
		rec["ghost"].queue_free()
	rec.erase("ghost")


func _radius(id: String) -> float:
	if VehicleCatalog.VEHICLES.has(id) or CreatureCatalog.RIDES.has(id):
		return 1.0
	return float(ShipCatalog.get_spec(id).get("outer_col_radius", 4.0))
