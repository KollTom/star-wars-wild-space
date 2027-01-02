class_name BrooklingMind
extends CreatureGroup

# Brooklings of Virelia's river and lakes. A family that is never quite still: they swim, go under for food and eat it
# floating on their backs, chase each other up the bank and into the water again, and dry their fur in the grass. A noisy
# visitor makes them vanish under water, and a while later heads look out farther off. To somebody quiet they come close,
# stand up to have a better look, and once an hour one of them brings a pretty stone from the bottom.

enum { SWIM, UNDER, FLOAT, BASK, EAT, CHASE, PEEK, HIDE, GIFT }

const ROAM := 42.0
const GIFT_CREDITS := 15

var state := 0  # nothing the friends need to know, but every group has one

var _job: Dictionary = {}  # Creature -> what it is doing
var _pools: Array[Vector3] = []  # in the water, at its surface
var _banks: Array[Vector3] = []  # dry, with a way down to the water
var _runner: Creature  # the others chase this one
var _chase_cd := randf_range(10.0, 30.0)
var _scare := 0.0
var _gift_hour := -1
var _told := false


func prepare() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(habitat["home"])
	var level: float = world.liquid(home.x, home.z)
	for i in 500:
		var p: Vector3 = home + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * (ROAM * sqrt(rng.randf()))
		if _pools.size() < 24 and world.height(p.x, p.z) < world.liquid(p.x, p.z) - 0.6 and absf(world.liquid(p.x, p.z) - level) < 0.5:
			_pools.append(Vector3(p.x, world.liquid(p.x, p.z), p.z))
	if _pools.is_empty():
		_pools.append(Vector3(home.x, level, home.z))
	for pool in _pools:
		for k in 16:
			if _banks.size() >= 14:
				break
			var bank: Vector3 = _up_the_bank(pool, Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0 + rng.randf() * 0.3))
			if bank != Vector3.INF and _banks.all(func(q: Vector3) -> bool: return Creature._flat(q - bank).length() > 5.0):
				_banks.append(bank)


# A dry place that an animal can walk to from the water in this direction
func _up_the_bank(pool: Vector3, way: Vector3) -> Vector3:
	var y: float = pool.y - float(kind["draught"])
	var dry := 0.0
	for d in range(1, 20):
		var p: Vector3 = pool + way * d
		var h: float = maxf(world.height(p.x, p.z), world.liquid(p.x, p.z) - float(kind["draught"]))
		if absf(h - y) > float(kind["climb"]) * 0.85 or world.is_forbidden(p.x, p.z) or world.blocked(Vector3(p.x, h + 0.4, p.z), way):
			return Vector3.INF
		y = h
		dry = dry + 1.0 if h > world.liquid(p.x, p.z) + 0.1 else 0.0
		if dry >= 2.0:
			return Vector3(p.x, h, p.z)
	return Vector3.INF


func settle() -> void:
	_runner = null
	_scare = 0.0
	for c in members:
		var wet: bool = _banks.is_empty() or randf() < 0.6
		c.place(_pools.pick_random() if wet else _banks.pick_random())
		if c.hidden:
			c.dive(false)
		_start(c, SWIM if wet else BASK)


func shift(offset: Vector3) -> void:
	super(offset)
	for a: Array[Vector3] in [_pools, _banks]:
		for i in a.size():
			a[i] += offset


func _start(c: Creature, job: int) -> void:
	_job[c] = job
	c.gaze = Vector3.INF
	match job:
		SWIM:
			c.goal = _pool_near(c.global_position, 24.0)
			c.pace = float(kind["walk"]) * randf_range(1.2, 2.2)
			c.act = &"soar"
			c.timer = randf_range(1.0, 4.0)
		UNDER, HIDE:
			c.pace = 0.0
			c.plunge()
			c.timer = randf_range(3.0, 7.0) if job == UNDER else randf_range(7.0, 14.0)
		FLOAT:
			c.pace = 0.0
			c.act = &"curl"
			c.timer = randf_range(9.0, 18.0)
		BASK:
			if _banks.is_empty():
				_start(c, FLOAT)
				return
			c.goal = _bank_near(c.global_position) + Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8))
			c.pace = float(kind["walk"]) * 1.8
			c.act = [&"rest", &"rest", &"graze", &"idle"].pick_random()
			c.timer = randf_range(12.0, 30.0)
		CHASE:
			c.timer = randf_range(9.0, 15.0)
			c.act = &"idle"
		PEEK:
			c.timer = 25.0
			c.act = &"alert"


func _pool_near(at: Vector3, reach: float) -> Vector3:
	var near: Array = _pools.filter(func(p: Vector3) -> bool: return Creature._flat(p - at).length() < reach)
	return (near if not near.is_empty() else _pools).pick_random()


func _bank_near(at: Vector3) -> Vector3:
	var by_way: Array = _banks.duplicate()
	by_way.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Creature._flat(a - at).length() < Creature._flat(b - at).length())
	return by_way[randi() % mini(3, by_way.size())]


func think(dt: float) -> void:
	var all := living()
	if all.is_empty():
		return
	_chase_cd -= dt
	_scare = maxf(0.0, _scare - dt)
	var hero: Vector3 = world.hero_pos
	var quiet: bool = world.hero_still_for() > 3.0 or (world.hero_loud < 0.5 and world.hero_speed < 2.5)
	for c in all:
		var job: int = _job.get(c, SWIM)
		var near: float = c.dist_to(hero) if hero != Vector3.INF else INF
		if job != HIDE and not c.hidden and near < (2.2 if quiet else 11.0 * world.hero_loud):
			_take_fright(c, job)
			continue
		if c.is_busy():
			continue
		var there: bool = not c.wants_to_go()
		if there or c.hidden:
			c.timer -= dt
		match job:
			SWIM:
				if there and c.timer <= 0.0:
					_start(c, [SWIM, UNDER, UNDER, FLOAT, BASK].pick_random() if c.afloat else SWIM)
			UNDER:
				if c.timer <= 0.0:
					_come_up(c, _pool_near(c.global_position, 16.0))
					_start(c, FLOAT if randf() < 0.6 else SWIM)
			FLOAT:
				if c.timer <= 0.0:
					_start(c, [SWIM, UNDER].pick_random())
			BASK:
				if c.timer <= 0.0:
					_start(c, SWIM if randf() < 0.7 else BASK)
			CHASE:
				_run_about(c, dt)
			PEEK:
				_look_at_hero(c, hero, near, quiet, dt)
			HIDE:
				if c.hidden and c.timer <= 0.0:
					_come_up(c, _far_pool(hero))
					_start(c, SWIM)
				elif not c.hidden:  # still on its way to the water
					c.timer -= dt
					if c.afloat:
						_start(c, HIDE)
					elif there or c.timer < -10.0:
						c.goal = _pool_near(c.global_position, 20.0)
	_maybe_play(all)
	_maybe_visit(all, hero, quiet)
	spread(0.9)
	if randf() < dt * 0.15:
		(all.pick_random() as Creature).say("call", 1.0, -4.0)


func _come_up(c: Creature, at: Vector3) -> void:
	c.place(at)
	c.dive(false)
	world.splash(at, 0.6)


func _far_pool(from: Vector3) -> Vector3:
	var best: Vector3 = _pools[0]
	for i in 6:
		var p: Vector3 = _pools.pick_random()
		if from != Vector3.INF and Creature._flat(p - from).length() > Creature._flat(best - from).length():
			best = p
	return best


func _take_fright(c: Creature, job: int) -> void:
	if job != PEEK or _scare <= 0.0:
		c.say("alarm", 0.6)
	_scare = 12.0
	if c.afloat:
		_start(c, HIDE)
	else:
		_job[c] = HIDE
		c.timer = 8.0
		c.goal = _pool_near(c.global_position, 20.0)
		c.pace = kind["run"]
		c.gaze = Vector3.INF


# ---------------------------------------------------------------- games

func _maybe_play(all: Array[Creature]) -> void:
	if _chase_cd > 0.0 or _scare > 0.0 or _banks.is_empty():
		return
	_chase_cd = 4.0
	var free: Array = all.filter(func(c: Creature) -> bool: return _job.get(c) in [SWIM, BASK] and not c.hidden)
	if free.size() < 2:
		return
	_chase_cd = randf_range(40.0, 90.0)
	_runner = free.pick_random()
	for c: Creature in free:
		if c == _runner or c.dist_to(_runner.global_position) < 22.0:
			_start(c, CHASE)
	_runner.goal = _bank_near(_runner.global_position)
	_runner.say("call")


# Up the bank, over the grass and into the water again; whoever is caught becomes the hunter
func _run_about(c: Creature, dt: float) -> void:
	c.timer -= dt
	if c.timer <= 0.0 or _runner == null or _runner.is_dead or _job.get(_runner) != CHASE:
		_start(c, [BASK, SWIM].pick_random())
		if c == _runner:
			_runner = null
		return
	c.pace = float(kind["run"]) * (0.8 if c == _runner else 0.88)
	if c == _runner:
		if not c.wants_to_go() or c.dist_to(c.goal) < 1.2:
			c.goal = (_banks if c.afloat else _pools).pick_random()
			if c.afloat and Creature._flat(c.goal - c.global_position).length() > 25.0:
				c.goal = _bank_near(c.global_position)
		return
	c.goal = _runner.global_position
	if c.dist_to(_runner.global_position) < 0.8:
		c.say("call")
		_runner = c
		c.goal = _pool_near(c.global_position, 20.0) if not c.afloat else _bank_near(c.global_position)


# ---------------------------------------------------------------- the quiet visitor

func _maybe_visit(all: Array[Creature], hero: Vector3, quiet: bool) -> void:
	if not quiet or _scare > 0.0 or not world.hero_reachable or world.hero_still_for() < 4.0:
		return
	if _job.values().count(PEEK) >= 2:
		return
	var free: Array[Creature] = all.filter(func(c: Creature) -> bool: return _job.get(c) in [SWIM, BASK, FLOAT] and not c.hidden and c.dist_to(hero) < 30.0)
	var c: Creature = nearest(hero, free)
	if c != null:
		_start(c, PEEK)


func _look_at_hero(c: Creature, hero: Vector3, near: float, quiet: bool, dt: float) -> void:
	c.timer -= dt
	if not quiet or hero == Vector3.INF or c.timer <= 0.0:
		_start(c, SWIM)
		return
	# A few steps, up on the hind legs, a few steps
	var wait: bool = fmod(c.timer, 5.0) < 2.4 and not c.afloat
	c.gaze = hero
	c.goal = hero + Creature._flat(c.global_position - hero).normalized() * 3.0
	c.pace = 0.0 if wait or near < 3.3 else float(kind["walk"]) * 1.3
	if near < 4.5:
		if randf() < dt * 0.5:
			c.say("call", 1.0, -3.0)
		_give(c)


func _give(c: Creature) -> void:
	var hour: int = world._hour()
	if _gift_hour == hour or c.timer > 20.0 or world.hero.get("stats") == null:
		return
	_gift_hour = hour
	c.timer = 5.0
	c.say("call")
	world.hero.stats.credits += GIFT_CREDITS
	GameEvents.resources_changed.emit(world.hero.stats.resources.duplicate(true), world.hero.stats.credits)
	GameEvents.toast_message.emit("A Brookling puts a polished river stone at your feet. Somebody will give you %d credits for it." % GIFT_CREDITS)


func hear(_at: Vector3, _scary: bool) -> void:
	for c in living():
		if not c.hidden and _job.get(c) != HIDE:
			_take_fright(c, PEEK)


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	hear(by, true)


func on_death(who: Creature) -> void:
	if who == _runner:
		_runner = null
	hear(who.global_position, true)
