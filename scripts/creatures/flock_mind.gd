class_name FlockMind
extends CreatureGroup

# Ashwings of Ignis Prime. The flock circles in the hot air over the lava, and now and then one of them drops down to
# skim it. They glide from one updraft to the next, rest on high rocks, sit out ash storms there, and come down to dead
# animals. Whoever comes close makes them take off. Whoever shoots one has the flock diving at them, until it has had enough.

enum { SOAR, ROOST, FEED, MOB, FLEE }

const RANGE := 130.0
const MOB_REACH := 70.0

static var calm_weather := false  # for tests: storms come by the clock

var state := SOAR

var _drafts: Array[Vector3] = []  # places with hot air, on the surface of the lava
var _seats: Array[Vector3] = []
var _at := 0
var _t := 50.0
var _high := 0.0  # frightened: this much higher than usual
var _skimmer: FlyingCreature
var _skim := []  # points of its way down, along and up
var _skim_t := 10.0
var _food: Creature
var _fear := 0.0
var _diver := 0
var _dive_t := 0.0
var _call_t := 5.0
var _eats_dead := true


func prepare() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(habitat["home"])  # the same places in every player's game
	for i in 220:
		var p: Vector3 = home + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * (RANGE * sqrt(rng.randf()))
		if _drafts.size() < 3 and world.is_lava(p) and _drafts.all(func(q: Vector3) -> bool: return Creature._flat(q - p).length() > 45.0):
			_drafts.append(Vector3(p.x, world.surface(p), p.z))
	if _drafts.is_empty():
		_drafts.append(Vector3(home.x, world.surface(home), home.z))
	# The highest rocks around, with a little room on top
	var tops: Array[Vector3] = []
	for i in 90:
		var p: Vector3 = home + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * (RANGE * 0.8 * sqrt(rng.randf()))
		if world.is_lava(p) or world.is_forbidden(p.x, p.z):
			continue
		var top: Vector3 = world.top_of(p)
		if top != Vector3.INF:
			tops.append(top)
	tops.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y - world.height(a.x, a.z) * 0.6 > b.y - world.height(b.x, b.z) * 0.6)
	for top in tops:
		for off: Vector3 in [Vector3.ZERO, Vector3(2.4, 0, 0), Vector3(-1.4, 0, 2.1), Vector3(-1.2, 0, -2.2)]:
			var seat: Vector3 = world.top_of(top + off)
			if seat != Vector3.INF and absf(seat.y - top.y) < 1.4 and _seats.size() < members.size() * 2 and _seats.all(func(q: Vector3) -> bool: return Creature._flat(q - seat).length() > 1.9):
				_seats.append(seat)
	if _seats.is_empty():
		_seats.append(world.open_spot(home, Vector3.FORWARD, 10.0))
		_seats[0].y = world.ground_y(_seats[0])


func settle() -> void:
	_fear = 0.0
	_high = 0.0
	_skimmer = null
	_at = randi() % _drafts.size()
	state = ROOST if _bad_weather() or randf() < 0.3 else SOAR
	_t = randf_range(35.0, 80.0)
	for i in members.size():
		var c := members[i] as FlyingCreature
		if state == ROOST:
			c.place(_seat(i))
			c.global_position.y = _seat(i).y
			c.timer = randf_range(1.0, 6.0)
		else:
			c.place(_drafts[_at])
			c.launch(_circle(i, randf() * TAU))
			c.rotation.y = randf() * TAU


func shift(offset: Vector3) -> void:
	super(offset)
	for a: Array[Vector3] in [_drafts, _seats]:
		for i in a.size():
			a[i] += offset
	for i in _skim.size():
		_skim[i] += offset


func is_upset() -> bool:
	return state in [MOB, FLEE]


func think(dt: float) -> void:
	var all := living()
	if all.is_empty():
		return
	_t -= dt
	_call_t -= dt
	_fear = maxf(0.0, _fear - dt * 0.01)
	_high = maxf(0.0, _high - dt * 0.6)
	if _call_t <= 0.0:
		_call_t = randf_range(5.0, 15.0)
		_call(all)
	match state:
		SOAR:
			_soar(all, dt)
		ROOST:
			_roost(all, dt)
		FEED:
			_feed(all, dt)
		MOB:
			_mob(all, dt)
		FLEE:
			for c: FlyingCreature in all:
				c.launch()
				c.fly_pace = kind["charge"]
			if _t <= 0.0:
				_soar_at(randi() % _drafts.size())


func _call(all: Array[Creature]) -> void:
	(all.pick_random() as Creature).say("call", 1.0, 2.0)


func _soar_at(which: int) -> void:
	state = SOAR
	_at = which
	_t = randf_range(45.0, 100.0)
	_skimmer = null
	_skim_t = randf_range(5.0, 14.0)
	_food = null


# Where number i of the flock is on its round, a: angle
func _circle(i: int, a: float) -> Vector3:
	return _drafts[_at] + Vector3(cos(a), 0.0, sin(a)) * (9.0 + 2.7 * i) + Vector3.UP * (13.0 + 3.4 * i + 2.5 * sin(a * 0.5 + i) + _high)


func _soar(all: Array[Creature], dt: float) -> void:
	for c: FlyingCreature in all:
		var i: int = members.find(c)
		c.prey = null
		if not c.aloft:
			c.timer -= dt
			if c.timer <= 0.0:
				c.launch()
			continue
		c.land_at = Vector3.INF
		if c == _skimmer:
			_go_skimming(c)
			continue
		var from: Vector3 = Creature._flat(c.global_position - _drafts[_at])
		c.fly_to = _circle(i, atan2(from.z, from.x) + 0.75)
		c.fly_pace = float(kind["run"]) * (0.92 + 0.05 * i)
	_skim_t -= dt
	if _skim_t <= 0.0 and _skimmer == null and _high <= 0.0:
		_skim_t = randf_range(9.0, 24.0)
		var up: Array = all.filter(func(c: FlyingCreature) -> bool: return c.aloft and Creature._flat(c.global_position - _drafts[_at]).length() < 30.0)
		if not up.is_empty():
			_skimmer = up.pick_random()
			var along: Vector3 = Creature._flat(_drafts[_at] - _skimmer.global_position).normalized()
			_skim = [_drafts[_at] - along * 9.0 + Vector3.UP * 1.5, _drafts[_at] + along * 9.0 + Vector3.UP * 1.3, _drafts[_at] + along * 24.0 + Vector3.UP * 12.0]
	if _t > 0.0 and not _bad_weather():
		return
	_food = null if _bad_weather() or not _eats_dead else world.carcass_near(home, RANGE)
	if _food != null and not world.is_lava(_food.global_position):
		state = FEED
		_t = 90.0
	elif _bad_weather() or randf() < 0.45:
		state = ROOST
		_t = randf_range(40.0, 90.0)
		for c in all:
			c.timer = randf_range(0.0, 7.0)
	else:
		_soar_at((_at + 1) % _drafts.size())


func _go_skimming(c: FlyingCreature) -> void:
	if _skim.is_empty():
		_skimmer = null
		return
	c.fly_to = _skim[0]
	c.fly_pace = kind["charge"]
	if Creature._flat(c.fly_to - c.global_position).length() < 4.0:
		if _skim.size() == 2:
			c.say("call", 0.6)
		_skim.pop_front()


func _seat(i: int) -> Vector3:
	return _seats[i % _seats.size()]


func _roost(all: Array[Creature], dt: float) -> void:
	for c: FlyingCreature in all:
		c.timer -= dt
		if c.aloft:
			if c.timer <= 0.0:  # they come in one after the other
				c.land_at = _seat(members.find(c))
				c.fly_pace = kind["run"]
			continue
		if _too_close(c):
			_take_off(all)
			return
		if c.timer <= 0.0 and not c.is_busy():
			c.timer = randf_range(4.0, 14.0)
			c.pace = 0.0
			c.act = &"rest" if _bad_weather() else [&"idle", &"idle", &"rest", &"alert"].pick_random()
			c.gaze = c.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 6.0
			if c.act == &"alert":
				c.timer = 2.8
				c.say("call")
	if _t <= 0.0 and not _bad_weather():
		for c in all:
			c.timer = randf_range(0.0, 5.0)
		_soar_at(randi() % _drafts.size())


func _too_close(c: Creature) -> bool:
	if world.hero_pos == Vector3.INF:
		return false
	return c.global_position.distance_to(world.hero_pos) < (6.0 if world.hero_still_for() > 2.5 else 13.0 * world.hero_loud)


func _take_off(all: Array[Creature]) -> void:
	(all[0] as Creature).say("alarm")
	for c in all:
		c.timer = randf_range(0.0, 0.7)
	_soar_at(randi() % _drafts.size())


func _feed(all: Array[Creature], dt: float) -> void:
	if not is_instance_valid(_food) or _food.meat <= 0.0 or not _food.visible or not _food.is_dead or _t <= 0.0:
		_take_off(all)
		return
	var r: float = 1.1 + float(_food.kind["radius"]) * _food.size
	for c: FlyingCreature in all:
		if not c.aloft and _too_close(c):
			_take_off(all)
			return
		var a: float = TAU * members.find(c) / members.size()
		var place: Vector3 = _food.global_position + Vector3(cos(a), 0.0, sin(a)) * r
		if c.aloft:
			place.y = world.ground_y(place, _food.global_position.y)
			c.land_at = place
			c.fly_pace = kind["run"]
		else:
			c.goal = place
			c.pace = float(kind["walk"]) * 1.6
			c.act = &"graze"
			c.gaze = _food.global_position
			if c.dist_to(_food.global_position) < r + 1.2:
				_food.meat -= dt * 0.012


func _mob(all: Array[Creature], dt: float) -> void:
	var hero: Vector3 = world.hero_pos
	if hero == Vector3.INF or _t <= 0.0 or Creature._flat(hero - centre()).length() > MOB_REACH * 1.6:
		_soar_at(randi() % _drafts.size())
		return
	_dive_t -= dt
	if _dive_t <= 0.0:
		_dive_t = randf_range(1.6, 2.6)
		_diver = (_diver + 1) % all.size()
		var d := all[_diver] as FlyingCreature
		if d.aloft and not d.is_busy():
			d.prey = world.hero
			d.timer = 4.0
			d.say("alarm")
	for c: FlyingCreature in all:
		c.launch()
		c.timer -= dt
		c.land_at = Vector3.INF
		if c.timer <= 0.0:
			c.prey = null
		if c.prey != null:
			c.fly_to = hero + Vector3.UP * 0.8 + (world.hero.get("velocity") as Vector3) * 0.25
			c.fly_pace = kind["charge"]
		else:
			var i: int = members.find(c)
			var from: Vector3 = Creature._flat(c.global_position - hero)
			var a: float = atan2(from.z, from.x) + 0.8
			c.fly_to = hero + Vector3(cos(a), 0.0, sin(a)) * (12.0 + 1.5 * i) + Vector3.UP * (8.0 + 1.4 * i)
			c.fly_pace = float(kind["run"]) * 1.15


func _flee(from: Vector3) -> void:
	state = FLEE
	_t = 30.0
	_skimmer = null
	for c: FlyingCreature in living():
		c.launch()
		c.prey = null
		c.land_at = Vector3.INF
		c.fly_to = c.global_position + Creature._flat(c.global_position - from).normalized() * 220.0 + Vector3.UP * 45.0


func hear(_from: Vector3, scary: bool) -> void:
	if state in [ROOST, FEED]:
		_take_off(living())
	if scary:
		_high = 14.0
		_skimmer = null


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	_fear += 0.16 + 0.3 * (1.0 - who.health.hp / who.health.max_hp)
	if _fear > 1.0 or not world.hero_reachable or Creature._flat(world.hero_pos - who.global_position).length() > MOB_REACH:
		_flee(by if by != Vector3.INF else who.global_position + Vector3.RIGHT)
	elif state != MOB:
		state = MOB
		_t = 16.0
		_dive_t = 1.0
		who.say("alarm")


func on_death(who: Creature) -> void:
	_fear += 0.45
	if who == _skimmer:
		_skimmer = null
	if _fear > 1.0 and not living().is_empty():
		_flee(who.global_position)


func _bad_weather() -> bool:
	return _stormy()


static func _stormy() -> bool:
	return not calm_weather and IgnisWeather.plan(Time.get_unix_time_from_system())["storm"]
