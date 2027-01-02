class_name CampHunt
extends RefCounted
# What the hunters of a camp do to the animals. When and where they hunt comes from DayPlan, so friends see the same hunt;
# here the real animals of CreatureWorld come into it. One of them grazes where the hunters wait, falls when they shoot and
# is carried home, where it hangs over the fire. Its death travels to friends like that of every animal. When heroes have
# chased the animals away, the hunters come home with nothing. When nobody is near enough for the animals to be awake, it
# always works.

const LURE := 60.0  # seconds before the shot one of the animals comes there
const REACH := 4.0  # an animal this close to the place is hit
const BOLT := 46.0
const NO_PEEK := 30.0  # the meat is not cleared away while a hero looks on

var caught := true
var _life: DailyLife
var _hunt: Dictionary = {}
var _at := Vector3.ZERO  # where the animal falls, in the metres of the camp
var _pole: Node3D


func _init(life: DailyLife) -> void:
	_life = life


func new_day(hunt: Dictionary) -> void:
	_hunt = hunt
	caught = true
	if not hunt.is_empty():
		var way: PackedVector3Array = DayPlan.any_way(_life._ways, hunt["spot"], "spit")
		_at = way[0]


func tick(time: float, heroes: Array[Vector3], slow: bool) -> void:
	if _hunt.is_empty():
		return
	time -= _life.people[_hunt["two"][0]]["late"]
	_show_pole(time > _hunt["lifted"] and time < _hunt["back"] and caught and _hunt["kind"] == "massiff")
	if not slow:
		return
	var g: CreatureGroup = _animals()
	if g != null:
		g.quarry = null
		if g.owner_id == 0 and g.awake and time > _hunt["shot"] - LURE and time < _hunt["shot"] + 0.5:
			g.quarry_at = _global(g)
			g.quarry = _nearest(g, 60.0, false)
	var quiet: bool = heroes.all(func(h: Vector3) -> bool: return h.length() > NO_PEEK)
	_meat("meat_spit", caught and time > _hunt["back"] + 5.0 and time < _hunt["over"], quiet)
	_meat("meat_rack", time < _hunt["shot"] or (caught and time > _hunt["back"] + 20.0), quiet)


func _meat(part: String, on: bool, quiet: bool) -> void:
	if on or quiet:
		KessaraCamps.show_meat(_life._home, part, on)


func happens(what: String, npc: FrontierNPC) -> void:
	var g: CreatureGroup = _animals()
	var awake: bool = g != null and g.awake
	match what:
		"shot":
			var prey: Creature = _nearest(g, REACH, false) if awake else null
			if awake and prey == null:
				caught = false
				return
			if npc.visible:
				_fire(npc, prey.global_position if prey != null else _life._home.to_global(_life._here(_at, _life._eye)))
			if prey != null and g.owner_id == 0:
				prey.soothe(1.0, &"graze")
				npc.get_tree().create_timer(npc.global_position.distance_to(prey.global_position) / BOLT).timeout.connect(_falls.bind(prey, npc))
		"lift":
			if awake:
				var body: Creature = _nearest(g, REACH + 1.5, true)
				caught = body != null
				if body != null and g.owner_id == 0:
					npc.get_tree().create_timer(_hunt["lifted"] - _hunt["lift"]).timeout.connect(_taken.bind(body))


func _falls(prey: Variant, npc: FrontierNPC) -> void:
	if is_instance_valid(prey) and not prey.is_dead:
		prey.group.last_attacker = npc.global_position
		prey.health.take_damage(9999, false, prey.global_position, "creature")


func _taken(body: Variant) -> void:
	if is_instance_valid(body) and body.is_dead and body.group.owner_id == 0:
		body.leave()


func _fire(npc: FrontierNPC, at: Vector3) -> void:
	var from: Vector3 = npc.global_transform * Vector3(0.13, 1.0, -1.1)
	var bolt := BlasterBolt.new()
	bolt.is_copy = true  # every game shows its own; it hurts nobody
	npc.get_tree().current_scene.add_child(bolt)
	bolt.setup(from, at + Vector3.UP * 0.3 - from, true, 0.0, npc, BOLT)
	AudioDirector.play_sfx_3d("blaster_enemy_fire", from, 0.0, 0.05, 70.0)


# The herd that lives where they hunt
func _animals() -> CreatureGroup:
	var animals: Variant = CreatureWorld.of.get("kessara")  # may be gone together with its world
	if not is_instance_valid(animals) or _hunt.is_empty():
		return null
	for g: CreatureGroup in animals.groups:
		if g.key == "" and g.habitat["species"] == _hunt["kind"] and Creature._flat(g.home - _global(g)).length() < 45.0:
			return g
	return null


# That place on the copy of the world where the herd is
func _global(g: CreatureGroup) -> Vector3:
	var at: Vector3 = _life._home.to_global(_at)
	var size: float = KessaraTerrainBuilder.WORLD_SIZE
	return at + Vector3(roundf((g.home.x - at.x) / size), 0.0, roundf((g.home.z - at.z) / size)) * size


func _nearest(g: CreatureGroup, reach: float, dead: bool) -> Creature:
	var at: Vector3 = _global(g)
	var best: Creature = null
	for c in g.members:
		if c.is_dead == dead and not c.hidden and c.visible and (dead or not c.young) and c.dist_to(at) < reach:
			best = c
			reach = c.dist_to(at)
	return best


# A massiff is too heavy for one: it hangs from a pole between the two
func _show_pole(on: bool) -> void:
	if not on:
		if _pole != null:
			_pole.visible = false
		return
	var a: FrontierNPC = _life.people[_hunt["two"][0]]["npc"]
	var b: FrontierNPC = _life.people[_hunt["two"][1]]["npc"]
	if _pole == null:
		_pole = _make_pole()
		_life._home.add_child(_pole)
	var front: Vector3 = a.transform * Vector3(0.20, 1.50, -0.1)
	var rear: Vector3 = b.transform * Vector3(0.20, 1.50, -0.1)
	_pole.visible = a.visible and front.distance_to(rear) > 1.0
	if _pole.visible:
		_pole.position = (front + rear) * 0.5
		_pole.basis = Basis.looking_at(front - rear)


func _make_pole() -> Node3D:
	var pole := Node3D.new()
	pole.name = "HuntPole"
	var wood := MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.028
	shaft.bottom_radius = 0.034
	shaft.height = DayPlan.AHEAD + 0.9
	shaft.radial_segments = 8
	wood.mesh = shaft
	wood.material_override = KessaraLook.material("wood")
	wood.rotation.x = PI * 0.5
	pole.add_child(wood)
	var animal: Node3D = PeopleClips.dead_animal("massiff", &"idle")
	animal.rotation.z = PI
	animal.position = Vector3(0.0, 0.03, 0.1)
	pole.add_child(animal)
	return pole
