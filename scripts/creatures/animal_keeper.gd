class_name AnimalKeeper
extends Node

# Taming and riding, the same for every animal in CreatureCatalog.RIDES.
#   Tame:  come close calmly, then feed it MEALS times, or find a wounded one and pull the spear out in PULLS steps.
#   Ride:  a tamed one follows the hero and comes when whistled for; while ridden it is a RideAnimal in the speeder's place.
# One of each kind belongs to the hero for good (HeroStats.tamed_animals) and lives on its own planet.

const MEALS := 3
const REACH := 4.4  # from the middle of the animal
const REST := 120.0  # seconds after it was hurt too much

var riding: RideAnimal

var _world: Node3D  # MosVespera
var _near: Creature
var _what := ""
var _pets: Dictionary = {}  # species -> PetMind
var _tired: Dictionary = {}  # species -> msec when it can be ridden again
var _tag := "%x" % randi()  # tells our animals from those of friends
var _heard: Dictionary = {}  # wounded animals the player was told about


func _init(world: Node3D) -> void:
	_world = world
	name = "AnimalKeeper"


func _stats() -> HeroStats:
	return _world._hero.stats


func _zoo() -> CreatureWorld:
	var zoo: Variant = CreatureWorld.of.get(_world._current_system_planet)
	return zoo if is_instance_valid(zoo) and not _world._in_orbit_view else null


## Called while the hero looks for things to use, like MissionDirector.offer_interactions()
func offer(try_cand: Callable, at: Vector3) -> void:
	var zoo := _zoo()
	if zoo == null:
		return
	for g in zoo.groups:
		if not g.awake or g.guest_of != 0 or not CreatureCatalog.RIDES.has(g.habitat["species"]):
			continue
		for c in g.members:
			if c.is_dead or c.young:
				continue
			var d: float = c.global_position.distance_to(at)
			if c.wounds > 0 and d < 50.0 and not _heard.has(c):
				_heard[c] = true
				c.say("hurt")
				GameEvents.toast_message.emit("A %s is in pain close by. Maybe you can help it." % g.kind["name"])
			if d > REACH or c.soothed():
				continue
			var offer_: Array = _offer_for(g, c)
			if not offer_.is_empty() and try_cand.call("animal", offer_[1], d - (3.0 if c.wounds + c.trust > 0 else 0.0), REACH):  # rather go on with the one already begun
				_near = c
				_what = offer_[0]


# [what to do, prompt] or nothing
func _offer_for(g: CreatureGroup, c: Creature) -> Array:
	var called: String = g.kind["name"]
	if g is PetMind:
		return ["tired", "The %s needs to rest" % called] if g.tired else ["ride", "Ride the %s" % called]
	if g.is_upset():
		return []
	if c.wounds > 0:
		return ["help", "Pull the spear out of the %s" % called]
	if _stats().tamed_animals.has(g.habitat["species"]):
		return []
	if not _food_for(g.kind).is_empty():
		return ["feed", "Feed the %s (%s)" % [called, _food_for(g.kind)["name"]]]
	return ["hungry", "The %s sniffs at your bag" % called]


func near_node() -> Node3D:
	return _near if is_instance_valid(_near) else null


func use() -> void:
	if near_node() == null:
		return
	var c: Creature = _near
	match _what:
		"ride":
			mount(c.group.habitat["species"])
		"tired":
			GameEvents.toast_message.emit("Give it %d more seconds." % ceili((int(_tired[c.group.habitat["species"]]) - Time.get_ticks_msec()) * 0.001))
		"hungry":
			GameEvents.toast_message.emit("It is hungry, but you have nothing it eats. Food stalls sell Beast Fodder.")
		"feed":
			_feed(c)
		"help":
			_help(c)


# ---------------------------------------------------------------- taming

func _food_for(kind: Dictionary) -> Dictionary:
	for item: Dictionary in _stats().gear_inventory:
		if str(item.get("food", "")) in kind["eats"]:
			return item
	return {}


func _feed(c: Creature) -> void:
	_stats().gear_inventory.erase(_food_for(c.kind))
	GameEvents.inventory_changed.emit()
	c.world.claim(c.group)
	c.trust += 1
	c.soothe(6.0, &"graze")
	c.say("call")
	# A herd that already trusts the hero (Jorru's, after the lost calf) needs no more than one
	if c.trust >= MEALS or c.group.get("trusts_player"):
		_win(c)
		return
	_world._hero.commit_hero_progress()
	GameEvents.toast_message.emit("The %s eats out of your hand. It wants more (%d of %d)." % [c.kind["name"], c.trust, MEALS])


func _help(c: Creature) -> void:
	c.world.claim(c.group)
	c.trust += 1
	c.pull_spear()
	if c.wounds > 0:
		GameEvents.toast_message.emit("The spear moves. The %s holds still for you." % c.kind["name"])
		return
	c.world.helped(c.group)
	if _stats().tamed_animals.has(c.group.habitat["species"]):
		GameEvents.toast_message.emit("The spear is out. The %s will be fine." % c.kind["name"])
	else:
		_win(c)


func _win(c: Creature) -> void:
	var species: String = c.group.habitat["species"]
	c.soothe(4.0, &"alert")
	_stats().tamed_animals.append(species)
	_world._hero.commit_hero_progress()
	GameEvents.toast_message.emit("The %s trusts you! It carries you now. %s whistles for it." % [c.kind["name"], InputPromptHelper.key_label(&"animal_whistle", "P")])
	await get_tree().create_timer(2.5, false).timeout
	if not is_instance_valid(c) or c.is_dead or _pets.has(species):
		return  # it comes when whistled for
	var at: Transform3D = c.global_transform
	c.leave()
	_make_pet(c.world, species, at)


# ---------------------------------------------------------------- the tamed ones

func _make_pet(zoo: CreatureWorld, species: String, at: Transform3D) -> PetMind:
	var g := PetMind.new()
	zoo.add(g, {"species": species, "count": 1, "size": 0.5, "home": Vector2(at.origin.x, at.origin.z)}, "mount:%s:%s" % [_tag, species])
	g.members[0].place(at.origin)
	g.members[0].rotation.y = at.basis.get_euler().y
	g.tired = _is_tired(species)
	g.set_awake(true)
	_pets[species] = g
	return g


func _is_tired(species: String) -> bool:
	return Time.get_ticks_msec() < int(_tired.get(species, 0))


func _physics_process(_delta: float) -> void:
	for species: String in _pets:
		if _pets[species].tired:
			_pets[species].tired = _is_tired(species)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("animal_whistle") and not event.is_echo() and _world._player_mode == "foot" and not _world._hero.studio_open:
		whistle()


## Calls all tamed animals of this planet; those already here are told to wait, or to come along again
func whistle() -> void:
	var zoo := _zoo()
	var mine: Array = Array(_stats().tamed_animals)
	var here: Array = mine.filter(func(s: String) -> bool: return zoo != null and CreatureCatalog.home_of(s) == zoo._planet)
	if here.is_empty():
		GameEvents.toast_message.emit("You have no tamed animal yet. Feed one, or help a wounded one." if mine.is_empty()
			else "Nobody hears you. Your %s lives on another planet." % CreatureCatalog.SPECIES[mine[0]]["name"])
		return
	AudioDirector.play_sfx("animal_whistle", -4.0, 0.04)
	for species: String in here:
		var called: String = CreatureCatalog.SPECIES[species]["name"]
		var g: PetMind = _pets.get(species)
		if g == null:
			g = _make_pet(zoo, species, Transform3D(Basis(), PetMind.spot_behind(zoo, 26.0)))
			GameEvents.toast_message.emit("Your %s comes to you." % called)
		elif g.members[0].dist_to(_world._hero.global_position) < 16.0:
			g.state = PetMind.STAY if g.state == PetMind.FOLLOW else PetMind.FOLLOW
			GameEvents.toast_message.emit("Your %s %s." % [called, "waits here" if g.state == PetMind.STAY else "follows you"])
		else:
			g.state = PetMind.FOLLOW
			if g.members[0].dist_to(_world._hero.global_position) > 45.0 or not g.awake:
				g.come(26.0)
				g.set_awake(true)
			GameEvents.toast_message.emit("Your %s comes to you." % called)
		g.members[0].say("call")


# ---------------------------------------------------------------- riding

func mount(species: String) -> void:
	var g: PetMind = _pets[species]
	var at: Transform3D = g.members[0].global_transform
	_pets.erase(species)
	g.world.remove(g)
	riding = RideAnimal.new(species)
	riding.name = "RiddenAnimal"
	riding.exhausted.connect(_on_exhausted)
	_world.add_child(riding)
	riding.global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y), at.origin + Vector3.UP * 0.15)
	CreatureCatalog.cry(riding, riding.kind["call"])
	_world.ride(riding)


## The hero has climbed off: it walks by itself again
func dismounted() -> void:
	var was: RideAnimal = riding
	riding = null
	was.visible = false
	was.collision_layer = 0  # or the animal would be put on top of it
	was.queue_free()
	var zoo: CreatureWorld = CreatureWorld.of[CreatureCatalog.home_of(was.vehicle_id)]
	_make_pet(zoo, was.vehicle_id, was.global_transform)


func _on_exhausted() -> void:
	_tired[riding.vehicle_id] = Time.get_ticks_msec() + int(REST * 1000.0)
	GameEvents.toast_message.emit("Your %s can't go on and throws you off. It needs %d minutes of rest." % [riding.kind["name"], int(REST / 60.0)])
	_world._exit_speeder_mode()
	_world._hero.velocity = Vector3.UP * 5.0
