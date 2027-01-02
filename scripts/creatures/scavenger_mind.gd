class_name ScavengerMind
extends CreatureGroup

# Slagbacks of Ignis Prime. They live around a steaming vent and pile up everything that shines. Each one looks after
# itself: it warms up, sniffs and digs around, and trots home with what it found. Somebody close by makes it roll up
# into a ball that hardly anything hurts; poked, the ball rolls away. A hero who stands still for long may lose a few
# credits to one that sneaks up from behind. They are back as soon as the hero catches it, or looks through the heap.

enum { WARM, SEEK, CARRY, CURL, ROLL, SNEAK, ESCAPE }

const LOOT := 12
const ARMOUR := 0.2  # what is left of a hit on the ball
const HEAP_R := 1.5

var state := 0

var _job: Dictionary = {}  # Creature -> what it is doing
var _tries: Dictionary = {}
var _vent: Node3D
var _thief: Creature
var _loot := 0  # credits of the hero that are away
var _steal_cd := 40.0
var _watched := 0.0


func prepare() -> void:
	_vent = SlagHeap.new()
	world.add_child(_vent)
	_vent.global_position = Vector3(home.x, world.ground_y(home), home.z)
	_vent.global_basis = Basis(Quaternion(Vector3.UP, world.last_normal))


func settle() -> void:
	for i in members.size():
		var c := members[i]
		c.place(world.open_spot(home, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / members.size() + randf()), randf_range(2.2, 12.0)))
		_start(c, SEEK if i % 2 == 0 else WARM)


func shift(offset: Vector3) -> void:
	super(offset)
	if _vent != null:
		_vent.global_position += offset


func set_awake(on: bool) -> void:
	super(on)
	if _vent != null:
		_vent.visible = on
	if not on:
		_give_back("")


func _start(c: Creature, job: int) -> void:
	_job[c] = job
	c.health.damage_mult = ARMOUR if job in [CURL, ROLL] else 1.0
	c.gaze = Vector3.INF
	match job:
		WARM:
			var a: float = TAU * members.find(c) / members.size() + randf_range(-0.3, 0.3)
			c.goal = world.open_spot(home, Vector3.FORWARD.rotated(Vector3.UP, a), HEAP_R + 0.8)
			c.pace = float(kind["walk"]) * 1.6
			c.act = &"rest"
			c.timer = randf_range(12.0, 30.0)
			_tries[c] = randi_range(2, 5)
		SEEK:
			c.goal = world.open_spot(home, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(6.0, 24.0))
			c.pace = float(kind["walk"]) * randf_range(1.4, 2.4)
			c.act = &"graze"
			c.timer = randf_range(2.5, 6.0)
		CARRY:
			c.goal = home
			c.pace = float(kind["walk"]) * 2.8
			c.act = &"idle"
		CURL:
			c.pace = 0.0
			c.act = &"curl"
			c.timer = randf_range(5.0, 9.0)
		ROLL:
			c.carry(false)
			c.act = &"curl"
			c.pace = kind["run"]
			c.timer = 7.0
			var from: Vector3 = world.hero_pos if world.hero_pos != Vector3.INF else last_attacker
			c.goal = world.open_spot(c.global_position, Creature._flat(c.global_position - from).rotated(Vector3.UP, randf_range(-0.5, 0.5)), 20.0)
		SNEAK:
			c.act = &"alert"
			c.timer = 40.0
			_watched = 0.0
		ESCAPE:
			c.goal = home
			c.pace = float(kind["run"]) * 0.85
			c.act = &"curl"
			c.timer = 25.0


func think(dt: float) -> void:
	var all := living()
	_steal_cd -= dt
	var hero: Vector3 = world.hero_pos
	var still: bool = world.hero_still_for() > 2.5
	if _loot > 0 and hero != Vector3.INF:
		if _thief != null and _job.get(_thief) == ESCAPE:
			if _thief.dist_to(hero) < 2.2 and world.hero_speed > 0.5:
				_caught()
		elif Creature._flat(hero - home).length() < HEAP_R + 1.2:
			_give_back("Your %d credits lie on top of the Slagbacks' heap." % LOOT)
	for c in all:
		if c.is_busy():
			continue
		var job: int = _job.get(c, WARM)
		var near: float = c.dist_to(hero) if hero != Vector3.INF else INF
		if job in [WARM, SEEK, CARRY] and near < (2.0 if still else 7.0 * world.hero_loud):
			c.say("alarm", 0.5)
			_start(c, CURL)
			continue
		var there: bool = not c.wants_to_go()
		if there or job == SNEAK:
			c.timer -= dt
		match job:
			WARM:
				if _stormy():
					c.act = &"curl"
				elif c.timer <= 0.0:
					_start(c, SEEK)
			SEEK:
				if there and c.timer <= 0.0:
					_tries[c] = int(_tries.get(c, 3)) - 1
					if randf() < 0.45:
						c.carry(true)
						c.say("call")
						_start(c, CARRY)
					elif int(_tries[c]) <= 0 or _stormy():
						_start(c, WARM)
					else:
						_start(c, SEEK)
			CARRY:
				if c.dist_to(home) < HEAP_R + 0.6:
					c.carry(false)
					_start(c, WARM)
			CURL:
				if near < 2.4 and world.hero_speed > 0.5:
					_start(c, ROLL)
				elif c.timer <= 0.0:
					if near < 5.0 * world.hero_loud and not still:
						c.timer = 2.0
					else:
						_start(c, CARRY if c.carrying else SEEK)
			ROLL:
				c.timer -= dt
				if there or c.timer <= 0.0:
					_start(c, CURL)
			SNEAK:
				_sneak(c, hero, near, dt)
			ESCAPE:
				if c.dist_to(home) < HEAP_R + 0.8 or c.timer <= -20.0:
					c.carry(false)
					_thief = null
					_start(c, WARM)
	spread(0.8)
	if randf() < dt * 0.12 and not all.is_empty():
		(all.pick_random() as Creature).say("call", 1.0, -5.0)
	if _thief == null and _loot == 0 and _steal_cd <= 0.0 and world.hero_still_for() > 3.0 and world.hero_reachable and _purse() >= LOOT:
		var free: Array[Creature] = all.filter(func(c: Creature) -> bool: return _job.get(c) in [WARM, SEEK] and c.dist_to(hero) < 18.0)
		_thief = nearest(hero, free)
		if _thief != null:
			_start(_thief, SNEAK)


# Comes from behind, and plays innocent for as long as the hero looks at it
func _sneak(c: Creature, hero: Vector3, near: float, dt: float) -> void:
	if hero == Vector3.INF or not world.hero_reachable or (world.hero_speed > 1.0 and near < 5.0) or c.timer <= 0.0:
		_thief = null
		_steal_cd = 30.0
		_start(c, ROLL if near < 5.0 else SEEK)
		return
	var behind: Vector3 = Creature._flat(world.hero.global_basis.z).normalized()
	var seen: bool = Creature._flat(c.global_position - hero).normalized().dot(behind) < -0.45
	_watched = _watched + dt if seen else 0.0
	if seen and _watched < 4.0:
		c.pace = 0.0
		c.act = &"alert"
		c.gaze = hero
		return
	# Around the hero to the back, then straight on
	var side: Vector3 = Creature._flat(c.global_position - hero)
	c.goal = hero + (behind * 0.9 if side.normalized().dot(behind) > 0.5 or _watched >= 4.0 else side.normalized().slerp(behind, 0.35) * maxf(5.0, side.length() * 0.9))
	c.pace = float(kind["walk"]) * (2.6 if near > 5.0 else 1.5)
	c.act = &"alert"
	if near < 1.6:
		_steal(c)


func _purse() -> int:
	return world.hero.stats.credits if world.hero != null and world.hero.get("stats") != null else 0


func _pay(amount: int) -> void:
	world.hero.stats.credits += amount
	GameEvents.resources_changed.emit(world.hero.stats.resources.duplicate(true), world.hero.stats.credits)


func _steal(c: Creature) -> void:
	_loot = LOOT
	_steal_cd = 420.0
	_pay(-LOOT)
	c.strike(world.hero)  # reaches for the pocket; hurts nobody, see "damage"
	c.carry(true)
	_start(c, ESCAPE)
	GameEvents.toast_message.emit("A Slagback took %d credits out of your pocket. Catch it!" % LOOT)


func _give_back(words: String) -> void:
	if _loot > 0 and is_instance_valid(world.hero):
		_pay(_loot)
		if words != "":
			GameEvents.toast_message.emit(words)
	_loot = 0


func _caught() -> void:
	_give_back("The Slagback drops your %d credits." % LOOT)
	_thief.say("alarm")
	_start(_thief, ROLL)
	_thief = null


func hear(_at: Vector3, _scary: bool) -> void:
	for c in living():
		if _job.get(c) in [WARM, SEEK, CARRY]:
			_start(c, CURL)


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	for c in living():
		if c == _thief:
			if _loot > 0:
				_give_back("The Slagback drops your %d credits." % LOOT)
			_thief = null
		if c == who:
			_start(c, ROLL)
		elif not _job.get(c) in [ROLL, CURL]:
			_start(c, CURL)


func on_death(who: Creature) -> void:
	who.carry(false)
	who.health.damage_mult = 1.0
	if who == _thief:
		_give_back("The Slagback drops your %d credits." % LOOT)
		_thief = null
	hear(who.global_position, true)


func on_stuck(who: Creature) -> void:
	if _job.get(who) == SEEK:
		_start(who, SEEK)
	else:
		super(who)


static func _stormy() -> bool:
	return FlockMind._stormy()
