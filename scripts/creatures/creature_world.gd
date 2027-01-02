class_name CreatureWorld
extends Node3D

# All animals of one planet: wakes groups near the camera, keeps them on the player's side of the wrapped world and
# tells them what they can see, hear and walk on. Add one per planet surface: parent.add_child(CreatureWorld.new("kessara"))
#
# Co-op: every group belongs to one player's game, which thinks for it and tells the others ten times a second; they only
# mirror it. It belongs to whoever came near first, moves on to a player who is clearly closer or who touches the animals
# (shot, push, grab), and to anyone near when its owner goes quiet. So animals always react to the player next to them.
# shortcut: two players who hurt the same group within one network delay may lose one hit, until damage goes through the owner

const THINK := 0.2
const NEAR := 60.0
const SHOT_HEARD := 65.0
const BLAST_HEARD := 110.0
const NO_GO_PAD := 16.0
const LAVA_DEEP := 0.5  # as far as they wade into it
const CITY_RADIUS := 130.0
const OWNER_QUIET := 1500  # msec without news until someone else takes over
const CLOSER := 12.0  # how much nearer than the owner a player must be to take a group over
const OWNED_FOR := 4000  # msec before that can happen, so the animals finish reacting to who touched them

static var of: Dictionary = {}  # planet -> its CreatureWorld

var groups: Array[CreatureGroup] = []
var eye := Vector3.ZERO
var hero: CharacterBody3D
var hero_pos := Vector3.INF
var hero_speed := 0.0
var hero_loud := 1.0  # how far away the player is noticed: 0.3 cloaked, 0.45 crouching, 1 walking, 1.7 sprinting, 2.6 speeder
var hero_reachable := false  # on foot and standing
var speeder: CharacterBody3D
var speeder_speed := 0.0
var held_by_force: Node3D
var last_normal := Vector3.UP

var _planet: String
var _terrain: Variant  # script of the planet's terrain builder: REGIONS and sample_height()
var _no_go: Array[Vector3] = []  # x, z, radius
var _lava_y := -INF
var _helped: Dictionary = {}  # species -> hour in which its wounded one was helped
var _tick := 0
var _think_i := 0
var _shot_cd := 0.0
var _still_t := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D


func _init(a_planet: String = "kessara") -> void:
	_planet = a_planet
	name = "Creatures"


func _ready() -> void:
	_ray.collision_mask = 1 << 0
	_terrain = {"kessara": KessaraTerrainBuilder, "ignis": IgnisTerrainBuilder, "virelia": VireliaTerrainBuilder}[_planet]
	of[_planet] = self
	for r: String in _terrain.REGIONS:
		var p: Vector2 = _terrain.REGIONS[r]["pos"]
		_no_go.append(Vector3(p.x, p.y, maxf(float(_terrain.REGIONS[r]["flat_r"]) + NO_GO_PAD, CITY_RADIUS if str(_terrain.REGIONS[r]["kind"]) == "city" else 0.0)))
	if _planet == "kessara":
		for spots: Dictionary in [KessaraPlaces.RESERVED_SPOTS, KessaraPlaces.MISSION_SPOTS, KessaraPlaces.HUNTER_CAMPS]:
			for s: Dictionary in spots.values():
				_no_go.append(Vector3(s["pos"].x, s["pos"].y, float(s.get("gentle_radius", float(s["radius"]) + NO_GO_PAD))))
	elif _planet == "ignis":
		_lava_y = IgnisTerrainBuilder.LAVA_LEVEL_Y
		for p: Vector2 in IgnisPlaces.MISSION_SITES.values():
			_no_go.append(Vector3(p.x, p.y, 14.0 + NO_GO_PAD))
		for id: String in IgnisPlaces.MISSION_SPOTS:
			if id.begins_with("flea_") or id == "grazing_ground":
				continue
			var s: Array = IgnisPlaces.MISSION_SPOTS[id]
			_no_go.append(Vector3(s[0].x, s[0].y, s[1]))
	elif _planet == "virelia":
		for p: Vector2 in VireliaPlaces.MISSION_SITES.values():
			_no_go.append(Vector3(p.x, p.y, 34.0 + NO_GO_PAD))
		for s: Array in VireliaPlaces.MISSION_SPOTS.values():
			_no_go.append(Vector3(s[0].x, s[0].y, float(s[1]) + 4.0))
		for s: Array in VireliaPlaces.SPEEDER_STOPS:
			_no_go.append(Vector3(s[1].x, s[1].y, 10.0))
	_space = get_world_3d().direct_space_state
	var minds := {"herd": HerdMind, "colony": ColonyMind, "pack": PackMind, "cindermaw": CindermawMind, "flock": FlockMind, "scavenger": ScavengerMind, "hart": LanternhartMind, "stalker": HushcatMind, "romp": BrooklingMind, "glider": MistwingMind, "crawler": CrawlerMind}
	for h: Dictionary in CreatureCatalog.HABITATS[_planet]:
		var g: CreatureGroup = minds[CreatureCatalog.SPECIES[h["species"]]["mind"]].new()
		g.setup(self, h)
		groups.append(g)
	get_tree().node_added.connect(_on_node_added)
	HolonetNet.world_received.connect(_on_news)
	HolonetNet.peer_left_room.connect(func(pid: int) -> void:
		for g in groups.duplicate():
			if g.guest_of == pid:
				_drop(g))
	add_to_group("creature_world")


## Animals that a mission brings: they live like the others until remove() takes them away.
## In co-op friends see them too, and a friend with the same mission has the same animals.
func add(g: CreatureGroup, habitat: Dictionary, key: String) -> void:
	var there: CreatureGroup = _group(key)
	g.key = key
	g.setup(self, habitat)
	groups.append(g)
	if there == null:
		return
	# A friend's game brought them here before: go on from there
	g.epoch = there.epoch
	g.owner_id = there.owner_id
	g.heard_at = there.heard_at
	g.set("state", there.get("state"))
	g.home = there.home
	g.asleep_for = 0.0
	g.set("_placed", true)
	var state: PackedFloat32Array = pack_group(there)
	g.heard_n = mini(g.members.size(), there.members.size())
	for i in g.heard_n:
		g.members[i].global_position = there.members[i].global_position
		g.members[i].unpack(state, i * Creature.NET_SIZE, Vector3.ZERO)
		if g.owner_id == 0:
			g.members[i].take_over()
	g.set_awake(there.awake)
	_drop(there)


func remove(g: CreatureGroup) -> void:
	_drop(g)
	HolonetNet.send_world(&"animals_gone", [_planet, g.key], true)


func _drop(g: CreatureGroup) -> void:
	groups.erase(g)
	if g is HeistMind:
		g.free_things()
	for c in g.members:
		c.queue_free()


func _group(key: Variant) -> CreatureGroup:
	if key is int:
		return groups[key]
	for g in groups:
		if g.key == key:
			return g
	return null


# A friend's mission animals, as they are in that game
func _add_guests(key: String, count: int, peer_id: int, at: Vector3) -> CreatureGroup:
	if key.begins_with("mount:"):
		var pet := PetMind.new()
		pet.guest_of = peer_id
		pet.key = key
		pet.setup(self, {"species": key.get_slice(":", 2), "count": 1, "size": 0.5, "home": Vector2(at.x, at.z)})
		groups.append(pet)
		return pet
	if key == "heist":
		var theft := HeistMind.new()
		theft.guest_of = peer_id
		theft.key = key
		theft.setup(self, {"species": "jawa", "count": count, "home": Vector2(at.x, at.z)})
		groups.append(theft)
		return theft
	var g: CreatureGroup = CalfMind.new() if key == "calf" else CalfPack.new()
	g.guest_of = peer_id
	g.key = key
	if g is CalfPack:
		if _group("calf") == null:
			return null
		g.calf = _group("calf").members[0]
	g.setup(self, {"species": "bantha" if key == "calf" else "massiff", "count": count, "young": int(key == "calf"), "home": KessaraPlaces.LOST_CALF, "territory": 45.0})
	g.asleep_for = 0.0
	if key == "calf":
		g._placed = true
		g.members[0].health.invulnerable = true
	groups.append(g)
	return g


func _id(g: CreatureGroup) -> Variant:
	return groups.find(g) if g.key == "" else g.key


## In every hour one group of each kind that can be ridden has a wounded animal, the same one in every player's game
func wound_one(g: CreatureGroup) -> void:
	var species: String = g.habitat["species"]
	if not CreatureCatalog.RIDES.has(species) or g.key != "" or g is PetMind:
		return
	var same: Array = groups.filter(func(o: CreatureGroup) -> bool: return o.key == "" and o.habitat["species"] == species)
	var grown: Array[Creature] = g.living().filter(func(c: Creature) -> bool: return not c.young)
	if same.is_empty() or grown.is_empty() or same[hash([species, _hour()]) % same.size()] != g or _helped.get(species, -1) == _hour() or g.members.any(func(c: Creature) -> bool: return c.wounds > 0):
		return
	grown[0].wound()


func helped(g: CreatureGroup) -> void:
	_helped[g.habitat["species"]] = _hour()


func _hour() -> int:
	return int(Time.get_unix_time_from_system() / 3600.0)


func herd_of(tag: String) -> CreatureGroup:
	for g in groups:
		if str(g.habitat.get("tag", "")) == tag:
			return g
	return null


# Hears every blaster and grenade without the weapons having to know about animals
func _on_node_added(n: Node) -> void:
	if n is BlasterBolt:
		if _shot_cd <= 0.0:
			_shot_cd = 0.25
			_hear_from.call_deferred(n, SHOT_HEARD)
	elif n is GrenadeProjectile:
		n.tree_exiting.connect(func() -> void: _spread_noise((n as Node3D).global_position, BLAST_HEARD))


func _hear_from(n: Variant, reach: float) -> void:
	if is_instance_valid(n) and (n as Node3D).is_inside_tree():
		_spread_noise((n as Node3D).global_position, reach)


func _spread_noise(at: Vector3, reach: float) -> void:
	for g in groups:
		if g.awake and Creature._flat(g.centre() - at).length() < reach:
			if g.owner_id == 0:
				g.hear(at, true)
			else:
				HolonetNet.send_world(&"animal_noise", [_planet, _id(g), at], true, g.owner_id)


func _physics_process(delta: float) -> void:
	_tick += 1
	_shot_cd -= delta
	if not _look_around(delta):
		for g in groups:
			if g.awake:
				g.set_awake(false)
		return
	for i in groups.size():
		var g: CreatureGroup = groups[i]
		if (_tick + i) % 20 == 0:
			_update_presence(g, delta * 20.0)
		if not g.awake:
			continue
		var mirrored: bool = g.owner_id != 0
		if not mirrored and (_tick + i) % 6 == 0 and HolonetNet.is_online_coop():
			HolonetNet.send_world(&"animals", [_planet, _id(g), g.epoch, g.get("state"), pack_group(g)])
		if (_tick + i) % 12 == 0:
			if not mirrored:
				g.think(THINK)
				if g.quarry != null:
					g.graze_for_hunters()
			for c in g.members:
				c.set_shadow(c.dist_to(eye) < float(g.kind["shadow"]))
		for j in g.members.size():
			var c: Creature = g.members[j]
			var close: bool = near(c)
			if not close and (_tick + j) % 4 != 0:
				continue
			if mirrored and j < g.heard_n:
				c.mirror(delta if close else delta * 4.0)
			else:
				if mirrored:  # joined the herd in this game only: stays with it
					c.goal = g.members[0].global_position + Vector3(5.0, 0.0, 0.0)
					c.pace = float(g.kind["walk"]) if c.dist_to(c.goal) > 6.0 else 0.0
				c.tick(delta if close else delta * 4.0)


func pack_group(g: CreatureGroup) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for c in g.members:
		c.pack(out)
	return out


func _on_news(peer_id: int, kind: StringName, data: Variant) -> void:
	if not kind in [&"animals", &"animal_noise", &"animal_voice", &"animals_gone"] or data[0] != _planet:
		return
	var g: CreatureGroup = _group(data[1])
	if kind == &"animals_gone":
		if g != null and g.guest_of == peer_id:
			_drop(g)
		return
	if g == null and kind == &"animals":
		g = _add_guests(data[1], (data[4] as PackedFloat32Array).size() / Creature.NET_SIZE, peer_id, Vector3(data[4][0], 0.0, data[4][2]))
	if g == null:
		return
	if kind == &"animal_noise":
		if g.awake and g.owner_id == 0:
			g.hear(data[2] + _to_our_copy(g, data[2]), true)
		return
	if kind == &"animal_voice":
		if g.awake and g.owner_id == peer_id and int(data[2]) < g.members.size() and g.members[data[2]].visible:
			g.members[data[2]].give_voice(data[3], data[4], data[5])
		return
	var state: PackedFloat32Array = data[4]
	if int(data[2]) < g.epoch or state.size() < Creature.NET_SIZE:
		return
	if int(data[2]) == g.epoch and g.awake and g.owner_id == 0 and multiplayer.get_unique_id() < peer_id:
		return  # both woke it at the same time: the other one yields
	if g.owner_id != peer_id:
		g.owned_since = Time.get_ticks_msec()
	g.epoch = data[2]
	g.owner_id = peer_id
	g.heard_at = Time.get_ticks_msec()
	g.set("state", data[3])
	var offset: Vector3 = _to_our_copy(g, Vector3(state[0], 0.0, state[2]))
	g.heard_n = mini(g.members.size(), state.size() / Creature.NET_SIZE)  # a mission can add an animal for one player
	for i in g.heard_n:
		g.members[i].unpack(state, i * Creature.NET_SIZE, offset)


func tell_voice(c: Creature, which: String, db: float, tone: float) -> void:
	HolonetNet.send_world(&"animal_voice", [_planet, _id(c.group), c.group.members.find(c), which, db, tone])


# The world repeats, and each player may be on another copy of it
func _to_our_copy(g: CreatureGroup, p: Vector3) -> Vector3:
	var size: float = _terrain.WORLD_SIZE
	return Vector3(roundf((g.home.x - p.x) / size), 0.0, roundf((g.home.z - p.z) / size)) * size


## This game thinks for the group from now on
func claim(g: CreatureGroup) -> void:
	if g.owner_id == 0 or (g is PetMind and g.guest_of != 0):
		return
	g.owner_id = 0
	g.epoch += 1
	for c in g.members:
		c.take_over()
	HolonetNet.send_world(&"animals", [_planet, _id(g), g.epoch, g.get("state"), pack_group(g)])


func _friend_distance(peer_id: int, at: Vector3) -> float:
	for rh in get_tree().get_nodes_in_group("remote_heroes"):
		if rh.peer_id == peer_id and rh.visible:
			return Creature._flat(rh.global_position - at).length()
	return INF


func near(c: Creature) -> bool:
	var r: float = c.kind.get("near", NEAR)
	return c.global_position.distance_squared_to(eye) < r * r


# False when the player is somewhere else, such as another planet or orbit
func _look_around(delta: float) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return false
	var jumped: bool = eye.distance_squared_to(cam.global_position) > 250000.0  # crossed the edge of the wrapped world
	eye = cam.global_position
	if jumped:
		for g in groups:
			_update_presence(g, 0.0)
	if eye.y > 260.0:
		return false
	if not is_instance_valid(hero):
		hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if hero == null:
		return true
	held_by_force = hero.get("_tk_target")
	if held_by_force is Creature:
		claim(held_by_force.group)
	var riding := hero.get_parent() as HoverVehicle
	var saddled: bool = riding is RideAnimal
	speeder = null if saddled else riding
	var v: Vector3 = riding.velocity if riding != null else hero.velocity
	speeder_speed = v.length() if speeder != null else 0.0
	hero_speed = Creature._flat(v).length()
	_still_t = _still_t + delta if hero_speed < 0.4 else 0.0
	if not hero.visible or bool(hero.get("is_downed")):
		hero_pos = Vector3.INF  # flying a ship, or down: nothing to fear
		hero_reachable = false
		return true
	hero_pos = hero.global_position
	hero_reachable = riding == null and hero.is_inside_tree()
	if saddled:
		hero_loud = (1.4 if hero_speed > 8.0 else 0.9) * float((riding as RideAnimal).vehicle_spec.get("loud", 1.0))  # an animal among animals
	elif riding != null:
		hero_loud = 2.6 if speeder_speed > 4.0 else 1.0
	elif float(hero.get("_cloak_timer")) > 0.0:
		hero_loud = 0.3
	elif bool(hero.get("is_crouching")):
		hero_loud = 0.45
	else:
		hero_loud = 0.8 if hero_speed < 0.4 else (1.7 if hero_speed > 7.0 else 1.0)
	return true


func hero_still_for() -> float:
	return _still_t


func _update_presence(g: CreatureGroup, dt: float) -> void:
	# The nearest copy of the group's home, because the world repeats every 1440 m
	var size: float = _terrain.WORLD_SIZE
	var at: Vector3 = g.centre()
	var hop := Vector3(roundf((eye.x - at.x) / size), 0.0, roundf((eye.z - at.z) / size)) * size
	if hop != Vector3.ZERO:
		g.shift(hop)
		at += hop
	var d: float = Creature._flat(at - eye).length()
	var wake: float = float(g.kind["wake"])
	if g.owner_id != 0:
		if g.asleep_for != INF:
			g.asleep_for = 0.0
		if g is PetMind:
			pass  # only its owner moves it
		elif d < wake and (Time.get_ticks_msec() - g.heard_at > OWNER_QUIET or (g.key != "calf" and Time.get_ticks_msec() - g.owned_since > OWNED_FOR and d + CLOSER < _friend_distance(g.owner_id, at))):
			claim(g)
		elif Time.get_ticks_msec() - g.heard_at > OWNER_QUIET:
			g.owner_id = 0
	if g.awake and d > wake * 1.2:
		g.set_awake(false)
	elif not g.awake:
		g.asleep_for += dt
		if d < wake:
			g.set_awake(true)


# --- land -----------------------------------------------------------------------------------------------------
func height(x: float, z: float) -> float:
	return _terrain.sample_height(x, z)


## Height of what an animal stands on at p. from_y: where it stands now; without it, only the bare land counts.
func ground_y(p: Vector3, from_y: float = INF) -> float:
	var land: float = height(p.x, p.z)
	last_normal = Vector3.UP
	_ray.from = Vector3(p.x, (land if from_y == INF else from_y) + 3.0, p.z)  # above the steep foot of a rock
	_ray.to = _ray.from - Vector3(0.0, 6.2, 0.0)
	var hit: Dictionary = _space.intersect_ray(_ray)
	if hit.is_empty():
		return land
	last_normal = hit["normal"]
	return hit["position"].y


## Height of the land there, or of the lava that covers it
func surface(p: Vector3) -> float:
	return maxf(height(p.x, p.z), liquid(p.x, p.z))


## Where the lava or the water stands there, far below everything when there is none
func liquid(x: float, z: float) -> float:
	return VireliaTerrainBuilder.water_level(x, z) if _planet == "virelia" else _lava_y


func has_water() -> bool:
	return _planet == "virelia"


func is_lava(p: Vector3) -> bool:
	return height(p.x, p.z) < liquid(p.x, p.z) - 0.3


## 0..1: how far the mist of Virelia has closed
func hush() -> float:
	return (1.0 - VireliaWeather.sight) / 0.55 if _planet == "virelia" and not FlockMind.calm_weather else 0.0


## Whether the hero looks at this place and nothing stands in between
func hero_sees(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	var to: Vector3 = p - cam.global_position
	var d: float = to.length()
	return d < 45.0 * (1.0 - 0.6 * hush()) and (-cam.global_basis.z).dot(to / maxf(d, 0.01)) > 0.78 and not blocked(cam.global_position, to * 0.96)


## A ring that runs out over the water
func ripple(at: Vector3, wide: float) -> void:
	var ring := WaterRing.new(wide)
	add_child(ring)
	ring.global_position = at + Vector3.UP * 0.03


## Something goes into the water, or comes out of it
func splash(at: Vector3, wide: float) -> void:
	ripple(at, wide * 1.6)
	if at.distance_squared_to(eye) < 3600.0:
		var p := AudioStreamPlayer3D.new()
		p.stream = load(CreatureCatalog.SOUNDS + "splash.wav")
		p.bus = &"SFX"
		p.unit_size = 4.0
		p.max_distance = 60.0
		p.volume_db = -8.0
		p.pitch_scale = randf_range(0.9, 1.25)
		p.finished.connect(p.queue_free)
		add_child(p)
		p.global_position = at
		p.play()


func blocked(from: Vector3, way: Vector3) -> bool:
	_ray.from = from
	_ray.to = from + way
	return not _space.intersect_ray(_ray).is_empty()


## The highest level place there, on top of whatever stands on the land; INF if it is too steep to sit on
func top_of(p: Vector3) -> Vector3:
	var land: float = height(p.x, p.z)
	_ray.from = Vector3(p.x, land + 40.0, p.z)
	_ray.to = Vector3(p.x, land - 4.0, p.z)
	var hit: Dictionary = _space.intersect_ray(_ray)
	if hit.is_empty() or hit["normal"].y < 0.82:
		return Vector3.INF
	return hit["position"]


func is_forbidden(x: float, z: float) -> bool:
	for c in _no_go:
		var dx: float = wrapf(x - c.x, -720.0, 720.0)
		var dz: float = wrapf(z - c.y, -720.0, 720.0)
		if dx * dx + dz * dz < c.z * c.z:
			return true
	return false


## Can this animal go this way for this many metres: gentle ground, no place it must stay out of, nothing in the way
func is_clear(c: Creature, dir: Vector3, dist: float) -> bool:
	var p: Vector3 = c.global_position
	var inside: bool = is_forbidden(p.x, p.z)  # chased in: let it out
	var wade: float = c.kind.get("wade", LAVA_DEEP)
	var swims: float = c.kind.get("draught", INF)
	var climb: float = c.kind.get("climb", Creature.MAX_CLIMB)
	var y: float = maxf(height(p.x, p.z), liquid(p.x, p.z) - swims)
	var last := 0.0
	for k: float in [0.35, 0.7, 1.0]:
		var d: float = dist * k
		var h: float = height(p.x + dir.x * d, p.z + dir.z * d)
		var deep: float = liquid(p.x + dir.x * d, p.z + dir.z * d)
		h = maxf(h, deep - swims)
		if absf(h - y) > climb * (d - last) + 0.1:
			return false
		if swims == INF and h < deep - wade:
			return false
		y = h
		last = d
	if not inside and is_forbidden(p.x + dir.x * dist, p.z + dir.z * dist):
		return false
	var chest: float = float(c.kind["height"]) * c.size * 0.55
	_ray.from = p + Vector3.UP * chest
	_ray.to = Vector3(p.x + dir.x * dist, maxf(y, p.y - dist) + chest, p.z + dir.z * dist)
	var hit: Dictionary = _space.intersect_ray(_ray)
	if not hit.is_empty() and hit["normal"].y <= 0.7:
		return false
	# Not in under an overhanging cliff either, there it would get wedged
	var q := Vector3(p.x + dir.x * dist, y, p.z + dir.z * dist)
	return not _under_rock(q.x, q.y, q.z) or _under_rock(p.x, height(p.x, p.z), p.z)


func _under_rock(x: float, land: float, z: float) -> bool:
	_ray.from = Vector3(x, land + 9.0, z)
	_ray.to = Vector3(x, land + 0.4, z)
	return not _space.intersect_ray(_ray).is_empty()


## p itself, or the nearest place around it that is not covered by a rock. The map around a habitat may change.
func beside_rocks(p: Vector3) -> Vector3:
	for r in range(0, 24, 2):
		for i in (8 if r > 0 else 1):
			var q: Vector3 = p + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * r
			if not _under_rock(q.x, height(q.x, q.z), q.z) and not is_forbidden(q.x, q.z):
				return q
	return p


## A point about dist metres away in the direction dir, or the nearest direction with open ground.
func open_spot(from: Vector3, dir: Vector3, dist: float, anywhere: bool = false) -> Vector3:
	var best: Vector3 = from
	var best_d := 0.0
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]:
		var way: Vector3 = Creature._flat(dir).normalized().rotated(Vector3.UP, a)
		var y: float = height(from.x, from.z)
		var d := 0.0
		while d < dist:
			var next: float = minf(dist, d + 2.5)
			var q: Vector3 = from + way * next
			var h: float = height(q.x, q.z)
			if absf(h - y) > Creature.MAX_CLIMB * 0.8 * (next - d) + 0.1 or (not anywhere and is_forbidden(q.x, q.z)) or h < liquid(q.x, q.z) - LAVA_DEEP or _under_rock(q.x, h, q.z):
				break
			y = h
			d = next
		if d >= dist * 0.95:
			return from + way * d
		if d > best_d:
			best_d = d
			best = from + way * d
	return best


## Living animals of other groups that hunt (or are hunted), within reach of a point
func others(me: CreatureGroup, hunters: bool, at: Vector3, reach: float) -> Array[Creature]:
	var out: Array[Creature] = []
	for g in groups:
		if g == me or not g.awake or (g is PackMind) != hunters or g is PetMind or g is CrawlerMind:
			continue
		for c in g.members:
			if not c.is_dead and not c.hidden and c.dist_to(at) < reach:
				out.append(c)
	return out


func carcass_near(at: Vector3, reach: float) -> Creature:
	for g in groups:
		if not g.awake:
			continue
		for c in g.members:
			if c.is_dead and c.meat > 0.0 and c.dead_for < 70.0 and not g is PackMind and c.dist_to(at) < reach:
				return c
	return null
