class_name PackMind
extends CreatureGroup

# Hunters. They sleep at the den, roam their territory, hunt scurriers and young banthas when hungry, and eat what
# they kill. A stranger is warned first. If that fails they circle and take turns biting. Pain and losses scare them off.

enum { REST, ROAM, WARN, STALK, HUNT, FEED, RETREAT }

const SEE := 27.0
const GIVE_UP := 38.0

var state := REST
var hunger := randf_range(30.0, 120.0)  # seconds until they want to hunt
var fear := 0.0

var _t := randf_range(20.0, 50.0)
var _attacker: Creature
var _attack_cd := 0.0
var _attack_t := 0.0
var _spin := randf() * TAU
var _prey: Creature
var _food: Creature
var _chase_t := 0.0


func settle() -> void:
	super()
	state = REST
	fear = 0.0
	_t = randf_range(20.0, 50.0)


func think(dt: float) -> void:
	var pack := living()
	if pack.is_empty():
		return
	_t -= dt
	hunger -= dt
	fear = maxf(0.0, fear - dt * 0.03)
	var mid: Vector3 = centre()
	if fear > 0.75 and state != RETREAT:
		_retreat(pack)
	var stranger: float = _stranger_distance(pack)

	match state:
		REST:
			for i in pack.size():
				var c: Creature = pack[i]
				if c.dist_to(home) > 7.0:
					c.goal = home + Vector3(cos(i * 2.1), 0.0, sin(i * 2.1)) * 2.5
					c.pace = kind["walk"]
				c.act = &"idle" if i == 0 else &"rest"
				c.gaze = Vector3.INF
			if stranger < SEE * 0.7:
				_warn(pack)
			elif _t <= 0.0:
				state = ROAM
				_t = randf_range(50.0, 110.0)
		ROAM:
			_roam(pack)
			if stranger < SEE:
				_warn(pack)
			elif hunger <= 0.0 and _find_prey(mid):
				state = HUNT
				_chase_t = 11.0
				pack[0].say("alarm")
			elif _t <= 0.0:
				state = REST
				_t = randf_range(40.0, 90.0)
		WARN:
			for c in pack:
				c.pace = 0.0
				c.act = &"alert"
				c.gaze = world.hero_pos
			if randf() < dt * 0.8:
				(pack.pick_random() as Creature).say("call")
			if stranger > SEE * 1.15:
				_calm_down()
			elif stranger < 5.0 or (stranger < 11.0 and _t < 2.0) or (_t <= 0.0 and stranger < SEE * 0.8):
				state = STALK
				_attack_cd = 1.0
				(pack.pick_random() as Creature).say("alarm")
			elif _t <= -4.0:
				_calm_down()
		STALK:
			if stranger > GIVE_UP or not world.hero_reachable or Creature._flat(world.hero_pos - home).length() > float(habitat["territory"]) + 25.0:
				_calm_down()
			else:
				_circle(pack, dt)
		HUNT:
			_hunt(pack, dt)
		FEED:
			_feed(pack, dt, stranger)
		RETREAT:
			for c in pack:
				if not c.wants_to_go():
					c.pace = 0.0 if c.dist_to(home) < 9.0 else float(kind["run"])
				c.act = &"alert"
				c.gaze = world.hero_pos
			if _t <= 0.0:
				_calm_down()
	if state in [REST, ROAM, WARN]:
		spread(1.6)


# Distance to a player worth caring about: noticed, on foot and inside the territory
func _stranger_distance(pack: Array[Creature]) -> float:
	if not world.hero_reachable or Creature._flat(world.hero_pos - home).length() > float(habitat["territory"]):
		return INF if state != STALK else (Creature._flat(world.hero_pos - centre()).length() if world.hero_reachable else INF)
	var d: float = nearest(world.hero_pos, pack).dist_to(world.hero_pos)
	# Sneaking works until they are already watching
	return d if state in [WARN, STALK] or d < SEE * world.hero_loud else INF


func _warn(pack: Array[Creature]) -> void:
	state = WARN
	_t = 4.0
	pack[0].say("call")


func _calm_down() -> void:
	state = ROAM
	_t = randf_range(30.0, 60.0)
	_drop_attacker()
	for c in living():
		c.gaze = Vector3.INF


func _roam(pack: Array[Creature]) -> void:
	var lead: Creature = pack[0]
	if not lead.wants_to_go():
		lead.timer -= CreatureWorld.THINK
		lead.act = &"idle"
		if lead.timer <= 0.0:
			lead.timer = randf_range(2.0, 7.0)
			var a: float = randf() * TAU
			lead.goal = world.open_spot(home, Vector3(cos(a), 0.0, sin(a)), randf_range(15.0, float(habitat["territory"]) * 0.7))
			lead.pace = kind["walk"]
	for i in range(1, pack.size()):
		var slot: Vector3 = lead.global_position + lead.global_basis * Vector3(1.8 if i % 2 == 0 else -1.8, 0.0, 1.6 * i)
		pack[i].goal = slot
		pack[i].pace = clampf(float(kind["walk"]) * (0.7 + pack[i].dist_to(slot) * 0.2), 0.8, float(kind["run"]) * 0.7)
		pack[i].act = &"idle"


# Around the player, evenly spread, one attack at a time
func _circle(pack: Array[Creature], dt: float) -> void:
	_spin += dt * 0.35
	_attack_cd -= dt
	var p: Vector3 = world.hero_pos
	# A lit lightsaber keeps them further away
	var ring: float = 8.5 if world.hero.get("saber_3p") != null and bool(world.hero.get("saber_3p").get("ignited")) else 6.5
	for i in pack.size():
		var c: Creature = pack[i]
		if c == _attacker:
			continue
		var a: float = _spin + TAU * i / pack.size()
		c.goal = p + Vector3(cos(a), 0.0, sin(a)) * ring
		var d: float = c.dist_to(c.goal)
		c.pace = float(kind["run"]) if d > 6.0 else (3.2 if d > 0.8 else 0.0)
		c.act = &"alert"
		c.gaze = p
	if _attacker == null:
		if _attack_cd <= 0.0:
			_attacker = _best_attacker(pack, p)
			_attack_t = 3.0
			if _attacker != null:
				_attacker.say("alarm", 0.6)
		return
	_attack_t -= dt
	if _attacker.is_dead or _attack_t <= 0.0:
		_drop_attacker()
		return
	if _attacker.is_busy():
		return
	_attacker.goal = p
	_attacker.pace = kind["charge"]
	if _attacker.dist_to(p) < float(kind["reach"]) * _attacker.size:
		_attacker.strike(world.hero)
		# Bite, then back to the circle
		_drop_attacker()


# From behind if possible
func _best_attacker(pack: Array[Creature], p: Vector3) -> Creature:
	var best: Creature = null
	var best_cost := INF
	for c in pack:
		if c.is_busy() or c.health.hp < c.health.max_hp * 0.35:
			continue
		var from: Vector3 = Creature._flat(c.global_position - p).normalized()
		var cost: float = c.dist_to(p) + 4.0 * (-world.hero.global_basis.z).dot(from)
		if cost < best_cost:
			best_cost = cost
			best = c
	return best


func _drop_attacker() -> void:
	_attacker = null
	_attack_cd = randf_range(1.3, 2.4)


func _find_prey(mid: Vector3) -> bool:
	_food = world.carcass_near(mid, 45.0)
	if _food != null:
		state = FEED
		return false
	var best := INF
	_prey = null
	for c in world.others(self, false, mid, 48.0):
		# Grown banthas are too strong for them
		if float(c.kind["mass_kg"]) > 500.0 and not c.young:
			continue
		var d: float = c.dist_to(mid) + (15.0 if c.young else 0.0)
		if d < best and not world.is_forbidden(c.global_position.x, c.global_position.z):
			best = d
			_prey = c
	return _prey != null


func _hunt(pack: Array[Creature], dt: float) -> void:
	_chase_t -= dt
	if not is_instance_valid(_prey) or _prey.is_dead:
		_food = _prey if is_instance_valid(_prey) else null
		state = FEED if _food != null else ROAM
		return
	if _chase_t <= 0.0 or _prey.hidden:
		# Lost it: out of breath, try again later
		hunger = randf_range(35.0, 80.0)
		state = ROAM
		_t = 60.0
		pack[0].timer = 5.0
		for c in pack:
			c.goal = c.global_position
		return
	var ahead: Vector3 = _prey.global_position - _prey.global_basis.z * _prey.moving * 0.5
	for i in pack.size():
		var c: Creature = pack[i]
		var flank: Vector3 = _prey.global_basis.x * (0.0 if i == 0 else (3.0 if i % 2 == 0 else -3.0))
		c.goal = ahead + (flank if c.dist_to(ahead) > 5.0 else Vector3.ZERO)
		c.pace = kind["charge"]
		if c.dist_to(_prey.global_position) < 1.5 * c.size and not c.is_busy():
			_prey.group.last_attacker = c.global_position
			c.strike(_prey)


func _feed(pack: Array[Creature], dt: float, stranger: float) -> void:
	if not is_instance_valid(_food) or _food.meat <= 0.0 or not _food.visible:
		hunger = randf_range(240.0, 420.0)
		state = REST
		_t = randf_range(60.0, 120.0)
		return
	if stranger < 14.0:
		_warn(pack)
		return
	for i in pack.size():
		var c: Creature = pack[i]
		var a: float = TAU * i / pack.size()
		c.goal = _food.global_position + Vector3(cos(a), 0.0, sin(a)) * (0.8 + float(_food.kind["radius"]) * _food.size)
		c.pace = float(kind["walk"]) * (1.6 if c.dist_to(_food.global_position) < 8.0 else 2.8)
		c.act = &"graze"
		c.gaze = _food.global_position
		if c.dist_to(_food.global_position) < 2.2:
			_food.meat -= dt * 0.013


func _retreat(pack: Array[Creature]) -> void:
	state = RETREAT
	_t = 22.0
	_drop_attacker()
	var from: Vector3 = last_attacker if last_attacker != Vector3.INF else centre()
	for c in pack:
		c.say("hurt", 0.4)
		c.goal = world.open_spot(c.global_position, Creature._flat(c.global_position - from), 34.0)
		c.pace = kind["run"]


func hear(at: Vector3, _scary: bool) -> void:
	if state in [REST, ROAM, FEED]:
		fear += 0.12
		for c in living():
			c.gaze = at
	elif state != RETREAT:
		fear += 0.03


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	# One hit from a bantha is enough to call off a hunt
	fear += (0.10 if by == world.hero_pos else 0.7) + 0.25 * who.group.members.size() / 4.0 * (1.0 - who.health.hp / who.health.max_hp)
	if who == _attacker:
		_drop_attacker()
	if state in [REST, ROAM, WARN, FEED, HUNT] and world.hero_reachable and Creature._flat(world.hero_pos - centre()).length() < GIVE_UP:
		state = STALK
		_attack_cd = 0.6


func on_death(who: Creature) -> void:
	if who == _attacker:
		_drop_attacker()
	# The last ones lose heart
	fear += 1.2 / maxf(1.0, living().size())
