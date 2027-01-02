class_name CreatureGroup
extends RefCounted

# A herd, colony or pack. Subclasses decide in think(), about five times a second; the animals carry it out.

const RETURN_AFTER := 900.0  # seconds until dead animals are replaced, and only while nobody is near

var world: CreatureWorld
var habitat: Dictionary
var kind: Dictionary
var members: Array[Creature] = []
var home := Vector3.ZERO
var awake := false
var asleep_for := INF  # so the first time the player comes near, settle() runs
var last_attacker := Vector3.ZERO
var calm_player := 0.0  # 0 = wary, 1 = used to the player being around

# Co-op: one player's game thinks for the group, the others mirror it. See CreatureWorld.
var owner_id := 0  # peer whose game thinks for it; 0 = this one
var epoch := 0  # goes up with every change of owner, the highest one counts
var heard_at := 0  # msec of the last packet from the owner
var owned_since := 0  # msec
var heard_n := 0  # how many of the members the owner tells about
var key := ""  # animals a mission brings: "calf" or "pack", the same in every game
var quarry: Creature  # hunters are after this one: it grazes where they wait for it, see CampHunt
var quarry_at := Vector3.ZERO
var guest_of := 0  # they belong to the mission of this friend, not to one of ours


func setup(a_world: CreatureWorld, a_habitat: Dictionary) -> void:
	world = a_world
	habitat = a_habitat
	kind = CreatureCatalog.SPECIES[habitat["species"]]
	var h: Vector2 = habitat["home"]
	home = Vector3(h.x, 0.0, h.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(h)  # the same sizes in every player's game
	for i in int(habitat["count"]):
		var c: Creature = FlyingCreature.new() if kind.get("flies", false) else Creature.new()
		world.add_child(c)
		c.setup(world, self, kind, i >= int(habitat["count"]) - int(habitat.get("young", 0)), habitat.get("size", rng.randf()))
		c.global_position = home
		members.append(c)
		c.set_awake(false)


## Another animal moves in, or one from another group changes over.
func take_in(c: Creature) -> void:
	c.group = self
	members.append(c)


## Puts everyone in a natural place, out of sight of the player: the first time and after a long absence.
func settle() -> void:
	for c in members:
		c.place(world.open_spot(home, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(2.0, 9.0)))


## Builds what belongs to the place itself, before the animals come out
func prepare() -> void:
	pass


func think(_dt: float) -> void:
	pass


func graze_for_hunters() -> void:
	if is_instance_valid(quarry) and not quarry.is_dead and not quarry.hidden and not quarry.is_busy():
		quarry.goal = quarry_at
		quarry.pace = float(kind["walk"]) * (2.4 if quarry.dist_to(quarry_at) > 4.0 else 1.0)
		quarry.act = &"graze"
		quarry.gaze = Vector3.INF


func hear(_at: Vector3, _scary: bool) -> void:
	pass


func on_hurt(_who: Creature, by: Vector3) -> void:
	last_attacker = by
	for c in members:
		c.trust = 0


## Somebody is being fed or helped: they let the hero come close
func befriended() -> bool:
	return members.any(func(c: Creature) -> bool: return c.trust > 0)


## Not in the mood to be fed
func is_upset() -> bool:
	return false


func on_death(_who: Creature) -> void:
	pass


## One of them has called, here or in the game of a friend
func on_voice(_which: String) -> void:
	pass


func on_stuck(who: Creature) -> void:
	var out: Vector3 = world.beside_rocks(who.global_position)
	if Creature._flat(out - who.global_position).length() > 0.5:
		who.place(out)  # shortcut: wedged under a rock it cannot walk out, so it is put beside it; fine while this is rare
	who.goal = world.open_spot(who.global_position, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 6.0)


func shift(offset: Vector3) -> void:
	home += offset
	last_attacker += offset
	for c in members:
		c.shift(offset)


func set_awake(on: bool) -> void:
	if on and asleep_for == INF:
		home = world.beside_rocks(home)
		prepare()
	if on and asleep_for > 120.0 and owner_id == 0:
		var renew: bool = asleep_for > RETURN_AFTER
		for c in members:
			if c.is_dead and renew:
				c.revive()
		settle()
	if on:
		world.wound_one(self)
	awake = on
	asleep_for = 0.0
	for c in members:
		c.set_awake(on and not (c.is_dead and c.dead_for > 80.0))


func living() -> Array[Creature]:
	return members.filter(func(c: Creature) -> bool: return not c.is_dead)


func centre() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for c in members:
		if not c.is_dead:
			sum += c.global_position
			n += 1
	return sum / n if n > 0 else home


func nearest(at: Vector3, from: Array[Creature]) -> Creature:
	var best: Creature = null
	for c in from:
		if best == null or c.dist_to(at) < best.dist_to(at):
			best = c
	return best


## Keeps animals from standing inside each other.
func spread(gap: float) -> void:
	for a in members:
		if a.is_dead or a.hidden or a.moving > 0.3 or a.is_busy():
			continue
		for b in members:
			if b != a and not b.is_dead and not b.hidden and a.dist_to(b.global_position) < gap * 0.5 * (a.size + b.size):
				var out: Vector3 = Creature._flat(a.global_position - b.global_position)
				a.goal = a.global_position + (out.normalized() if out.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)) * gap
				a.pace = float(kind["walk"])
				break
