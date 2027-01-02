class_name HushcatMind
extends PackMind

# Hushcats of Virelia's deep woods. They hunt alone and never come openly: one creeps up behind your back, and freezes the
# moment you look at it. Stare it down and it slips away between the trees, to try again from another side. Turn your back
# for too long and it jumps, strikes once and is gone. Most days it is after Lanternharts. In the Hush it is bolder.

const TRIES := 3
const LEAP := 7.0  # metres from which it jumps

var _stare := 0.0
var _tries := 0
var _bored := 0.0  # seconds until it is interested in the hero again
var _side := 1.0
var _told := false


func settle() -> void:
	super()
	_bored = 0.0
	_tries = 0
	_stare = 0.0
	hunger = randf_range(20.0, 90.0)
	for c in members:
		c.low = false


func think(dt: float) -> void:
	var all := living()
	if all.is_empty():
		return
	_t -= dt
	hunger -= dt
	_bored -= dt * (1.0 + 2.0 * world.hush())
	fear = maxf(0.0, fear - dt * 0.03)
	var c: Creature = all[0]
	for other in all.slice(1):
		_lie_about(other)
	match state:
		REST, ROAM, WARN:
			c.low = false
			if state == REST:
				c.act = &"rest"
				c.gaze = Vector3.INF
				if c.dist_to(home) > 4.0:
					c.goal = home
					c.pace = float(kind["walk"]) * 1.3
				elif not c.wants_to_go():
					c.pace = 0.0
			else:
				_roam([c] as Array[Creature])
			if _hero_is_worth_it(c):
				state = STALK
				_stare = 0.0
				_t = 60.0
				_side = [-1.0, 1.0].pick_random()
				if not _told:
					_told = true
					c.say("call", 1.0, -6.0)
					GameEvents.toast_message.emit("You have the feeling that something in the woods is watching you.")
			elif hunger <= 0.0 and _find_prey(c.global_position):
				state = HUNT
				_chase_t = 45.0
			elif _t <= 0.0 and state != FEED:
				state = ROAM if state == REST else REST
				_t = randf_range(40.0, 90.0)
		STALK:
			_creep_up(c, dt)
		HUNT:
			if _prey != null:
				_hunt_herd(c, dt)
			else:
				_leap_at_hero(c, dt)
		FEED:
			c.low = false
			_feed(all, dt, nearest(world.hero_pos, all).dist_to(world.hero_pos) if world.hero_reachable else INF)
		RETREAT:
			c.low = false
			c.pace = float(kind["run"]) if c.wants_to_go() else 0.0
			c.act = &"alert"
			c.gaze = world.hero_pos
			if _t <= 0.0:
				_drop_it(0.0)


# The others of the family stay at the den
func _lie_about(c: Creature) -> void:
	if c.timer > 0.0:
		c.timer -= CreatureWorld.THINK
		return
	c.timer = randf_range(8.0, 25.0)
	c.goal = world.open_spot(home, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(2.0, 9.0))
	c.pace = kind["walk"]
	c.act = [&"rest", &"rest", &"idle"].pick_random()


func _hero_is_worth_it(c: Creature) -> bool:
	if _bored > 0.0 or not world.hero_reachable or fear > 0.5:
		return false
	var far: float = Creature._flat(world.hero_pos - home).length()
	return far < float(habitat["territory"]) and c.dist_to(world.hero_pos) < 34.0 * maxf(0.6, world.hero_loud)


func _creep_up(c: Creature, dt: float) -> void:
	var hero: Vector3 = world.hero_pos
	if not world.hero_reachable or _t <= 0.0 or Creature._flat(hero - home).length() > float(habitat["territory"]) + 20.0:
		_drop_it(40.0)
		return
	var gap: float = c.dist_to(hero)
	var chest: Vector3 = c.global_position + Vector3.UP * 0.5
	if gap < 40.0 and world.hero_sees(chest):
		# Not a hair moves. Close up it shows its teeth before it gives in.
		_stare += dt * (1.6 if gap < 9.0 else 1.0)
		c.pace = 0.0
		c.gaze = hero
		c.act = &"alert" if gap < 11.0 and _stare > 1.6 else &"curl"
		if c.act == &"alert":
			c.say("call", 0.25)
		if _stare > 4.0:
			_tries += 1
			_slip_away(c)
		return
	_stare = maxf(0.0, _stare - dt * 0.5)
	if gap < LEAP and gap > 1.5:
		_prey = null
		state = HUNT
		_chase_t = 3.0
		c.low = false
		c.say("alarm")
		return
	# Round to the back of the hero, in a wide curve, then straight in
	var back: Vector3 = Creature._flat(world.hero.global_basis.z).normalized()
	var from: Vector3 = Creature._flat(c.global_position - hero).normalized()
	var off: float = from.signed_angle_to(back, Vector3.UP)
	if absf(off) > 2.4:
		off = absf(off) * _side
	c.goal = hero + (from.rotated(Vector3.UP, clampf(off, -0.7, 0.7)) * maxf(11.0, gap * 0.92) if absf(off) > 0.9 else from * (LEAP - 2.0))
	c.low = gap < 24.0
	c.pace = (2.2 if c.low else float(kind["run"]) * 0.45) * (1.0 + 0.3 * world.hush())
	c.act = &"curl"
	c.gaze = hero


func _leap_at_hero(c: Creature, dt: float) -> void:
	_chase_t -= dt
	if _chase_t <= 0.0 or not world.hero_reachable:
		_slip_away(c)
		return
	if c.is_busy():
		return
	c.goal = world.hero_pos + (world.hero.velocity as Vector3) * 0.2
	c.pace = kind["charge"]
	var gap: float = c.dist_to(world.hero_pos)
	if gap > 3.0:
		c.bound()
	if gap < float(kind["reach"]) * c.size:
		c.strike(world.hero)
		_tries += 2
		_chase_t = 0.5  # one blow, then off


func _slip_away(c: Creature) -> void:
	state = RETREAT
	_t = randf_range(5.0, 9.0)
	c.low = false
	_side = -_side
	var from: Vector3 = world.hero_pos if world.hero_pos != Vector3.INF else last_attacker
	var away: Vector3 = Creature._flat(c.global_position - from)
	c.goal = world.open_spot(c.global_position, away.rotated(Vector3.UP, 0.5 * _side), 26.0)
	c.pace = kind["run"]


func _drop_it(pause: float) -> void:
	_bored = pause if _tries < TRIES else randf_range(120.0, 200.0)
	if _tries >= TRIES:
		_tries = 0
	state = ROAM
	_prey = null
	_t = randf_range(30.0, 60.0)
	for c in living():
		c.low = false
		c.gaze = Vector3.INF


# ---------------------------------------------------------------- the other hunt

func _find_prey(mid: Vector3) -> bool:
	_food = world.carcass_near(mid, 45.0)
	if _food != null:
		state = FEED
		return false
	_prey = null
	var best := INF
	for c in world.others(self, false, mid, 75.0):
		if c.kind["mind"] != "hart" or world.is_forbidden(c.global_position.x, c.global_position.z):
			continue
		var d: float = c.dist_to(mid) - (20.0 if c.young or c.wounds > 0 else 0.0)
		if d < best:
			best = d
			_prey = c
	if _prey == null:
		hunger = 30.0
	return _prey != null


func _hunt_herd(c: Creature, dt: float) -> void:
	_chase_t -= dt
	if not is_instance_valid(_prey) or _prey.is_dead:
		_food = _prey if is_instance_valid(_prey) else null
		_prey = null
		c.low = false
		state = FEED if _food != null else ROAM
		return
	if _chase_t <= 0.0 or _prey.hidden:
		hunger = randf_range(60.0, 120.0)
		_drop_it(0.0)
		return
	var gap: float = c.dist_to(_prey.global_position)
	var fled: bool = _prey.moving > 4.0
	c.goal = _prey.global_position - _prey.global_basis.z * _prey.moving * 0.5
	c.low = gap < 26.0 and not fled and gap > LEAP
	if c.low:
		c.pace = 1.9
	elif gap < LEAP + 2.0 or fled:
		c.pace = kind["charge"]
		_chase_t = minf(_chase_t, 7.0)  # it is no runner: a few seconds, then it gives up
		if gap > 3.0 and gap < 9.0:
			c.bound()
	else:
		c.pace = float(kind["run"]) * 0.45
	if gap < 1.9 * c.size + float(_prey.kind["radius"]) and not c.is_busy():
		_prey.group.last_attacker = c.global_position
		c.strike(_prey)


func hear(at: Vector3, _scary: bool) -> void:
	fear += 0.25
	if state in [STALK, HUNT]:
		last_attacker = at
		_slip_away(living()[0])


func on_hurt(who: Creature, by: Vector3) -> void:
	last_attacker = by
	fear += 0.5
	_tries = TRIES if who.health.hp < who.health.max_hp * 0.5 else _tries + 1
	if not living().is_empty():
		_slip_away(who if not who.is_dead else living()[0])
		_t = 14.0


func on_death(_who: Creature) -> void:
	fear += 1.0
	_prey = null
	if not living().is_empty():
		_slip_away(living()[0])


func on_stuck(who: Creature) -> void:
	_side = -_side
	super(who)
