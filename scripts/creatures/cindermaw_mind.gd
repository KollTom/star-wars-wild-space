class_name CindermawMind
extends CreatureGroup

# Cindermaws of Ignis Prime, alone or in pairs. They lie in the warmth beside the lava, crunch slag, and are not afraid
# of anybody: whoever comes too close is warned with a roar, then gets lava spat at them and is charged. They put up
# with a visitor who is quiet or crouches. Shot at, they fight; badly hurt, they limp off to the lava.

enum { BASK, FORAGE, TRAVEL, WARN, FIGHT }

const GIVE_UP := 45.0
const SPIT_FROM := 9.0
const SPIT_TO := 34.0

var state := FORAGE

var _t := 20.0
var _stop := 0
var _call_t := 8.0
var _spit_cd := 0.0
var _bite_cd := 0.0


func settle() -> void:
	state = [BASK, FORAGE].pick_random()
	_t = randf_range(25.0, 60.0)
	_stop = 0 if state == BASK else 1 + randi() % (_stops().size() - 1)
	for i in members.size():
		members[i].place(_place(i))
		members[i].pace = 0.0
		members[i].timer = randf_range(4.0, 12.0)


func is_upset() -> bool:
	return state in [WARN, FIGHT]


func think(dt: float) -> void:
	var all := living()
	if all.is_empty():
		return
	_t -= dt
	_spit_cd -= dt
	_bite_cd -= dt
	var player_d := INF
	if world.hero_pos != Vector3.INF:
		player_d = nearest(world.hero_pos, all).dist_to(world.hero_pos)
	var comfort: float = lerpf(7.5, 4.0, calm_player) * world.hero_loud * world.hero_loud * (0.3 if befriended() else 1.0)
	if player_d < 30.0 and world.hero_loud <= 1.0 and not is_upset():
		calm_player = minf(1.0, calm_player + dt * 0.02)
	# One that walks up to somebody who crouches and holds still has no reason to complain
	var harmless: bool = world.hero_loud < 0.5 and world.hero_still_for() > 0.5
	if not is_upset() and player_d < comfort and not harmless:
		_warn(all)

	match state:
		BASK, FORAGE:
			_live(all, player_d)
			if _t <= 0.0:
				state = TRAVEL
				_t = 90.0
				_stop = 0 if _stop > 0 and randf() < 0.6 else 1 + randi() % (_stops().size() - 1)
		TRAVEL:
			for i in all.size():
				all[i].goal = _place(i)
				all[i].pace = float(kind["walk"]) * (1.0 if i == 0 else 1.15)
				all[i].act = &"idle"
				all[i].gaze = Vector3.INF
			if _t <= 0.0 or not all.any(func(c: Creature) -> bool: return c.wants_to_go()):
				state = BASK if _stop == 0 else FORAGE
				_t = randf_range(35.0, 80.0)
		WARN:
			for c in all:
				c.pace = 0.0
				c.act = &"alert"
				c.gaze = world.hero_pos
			if _t <= 0.0:
				if player_d < maxf(comfort * 1.3, 6.0) and world.hero_reachable:
					state = FIGHT
					_t = 14.0
				else:
					state = FORAGE
					_t = 25.0
		FIGHT:
			_fight(all, player_d)
	_call_t -= dt
	if _call_t <= 0.0:
		_call_t = randf_range(14.0, 35.0)
		(all.pick_random() as Creature).say("call")


func _stops() -> Array:
	return habitat["stops"]


# The first stop lies beside the lava
func _place(i: int) -> Vector3:
	var o: Vector2 = _stops()[_stop]
	return home + Vector3(o.x, 0.0, o.y) + Vector3(5.5, 0.0, 2.0) * i


func _live(all: Array[Creature], player_d: float) -> void:
	var watched: bool = player_d < 22.0 * world.hero_loud * (1.0 - 0.4 * calm_player)
	for i in all.size():
		var c: Creature = all[i]
		c.timer -= CreatureWorld.THINK
		c.gaze = Vector3.INF
		if watched and i == 0 and not c.wants_to_go():
			c.act = &"alert"
			c.gaze = world.hero_pos
			continue
		if state == BASK:
			c.goal = _place(i)
			c.pace = float(kind["walk"])
			c.act = &"rest"
		elif c.timer <= 0.0:
			c.timer = randf_range(9.0, 20.0)
			c.goal = world.open_spot(_place(i), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(2.0, 9.0))
			c.pace = float(kind["walk"]) * randf_range(0.8, 1.0)
			c.act = [&"graze", &"graze", &"idle"].pick_random()
	spread(3.2)


func _warn(all: Array[Creature]) -> void:
	state = WARN
	_t = 3.4
	var c := nearest(world.hero_pos, all)
	c.gaze = world.hero_pos
	c.strike(null)  # rears its head and roars
	c.say("alarm")


func _fight(all: Array[Creature], player_d: float) -> void:
	if _t <= 0.0 or player_d > GIVE_UP or world.hero_pos == Vector3.INF:
		state = TRAVEL
		_t = 90.0
		return
	var first := nearest(world.hero_pos, all)
	for c in all:
		c.gaze = world.hero_pos
		c.act = &"alert"
		var d: float = c.dist_to(world.hero_pos)
		if c.health.hp < c.health.max_hp * 0.25:
			c.goal = c.global_position + Creature._flat(c.global_position - world.hero_pos).normalized() * 12.0
			c.pace = float(kind["run"]) * 0.6
		elif d < float(kind["reach"]) * c.size and world.hero_reachable:
			c.pace = 0.0
			if _bite_cd <= 0.0 and not c.is_busy():
				_bite_cd = 2.0
				c.strike(world.hero)
		elif _spit_cd <= 0.0 and d > SPIT_FROM and d < SPIT_TO and not c.is_busy():
			_spit_cd = randf_range(2.4, 3.6)
			c.spit(world.hero)
		elif c == first:
			c.goal = world.hero_pos + Creature._flat(c.global_position - world.hero_pos).normalized() * 1.6
			c.pace = kind["charge"] if d < 16.0 else float(kind["run"]) * 0.6
		else:
			c.pace = 0.0  # the second one stays back and spits


# Something is in the way: it looks for food here instead
func on_stuck(who: Creature) -> void:
	super(who)
	if state in [BASK, TRAVEL]:
		state = FORAGE
		_t = 20.0
	who.timer = 9.0


func hear(at: Vector3, _scary: bool) -> void:
	if not is_upset() and Creature._flat(centre() - at).length() < 30.0 and world.hero_pos != Vector3.INF:
		_warn(living())


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	state = FIGHT
	_t = 16.0


func on_death(_who: Creature) -> void:
	if not living().is_empty():
		state = FIGHT
		_t = 12.0
