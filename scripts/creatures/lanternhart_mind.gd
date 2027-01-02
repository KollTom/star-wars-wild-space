class_name LanternhartMind
extends HerdMind

# Lanternharts of Virelia. Shy herds of the meadows: one always keeps watch while the others graze, they go down to the
# water to drink, and now and then two of them cross antlers. They see danger early and flee in great leaps; the lights in
# their antlers go out then. Whoever is slow and quiet is allowed near in the end. When the Hush closes the herd stands
# together, with all its lanterns lit.

const DRINK := 10  # one more state, beside those of HerdMind
const GATHER := 11
const ROUNDS := 4

var _watch := 0
var _watch_t := 0.0
var _drink_t := randf_range(60.0, 140.0)
var _spar_t := randf_range(30.0, 90.0)
var _sparring: Array[Creature] = []
var _round := 0
var _round_t := 0.0
var _backing := false
var _bank := Vector3.ZERO


func prepare() -> void:
	_bank = _at_the_water()


func settle() -> void:
	super()
	_sparring.clear()
	_drink_t = randf_range(60.0, 140.0)


func shift(offset: Vector3) -> void:
	super(offset)
	_bank += offset


func _shyness() -> Vector2:
	return Vector2(17.0, 6.0)


# The dry place beside water that is nearest to the herd's first meadow
func _at_the_water() -> Vector3:
	var best := Vector3.INF
	for r in range(4, 90, 4):
		for i in 24:
			var p: Vector3 = home + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0) * r
			if world.is_lava(p):
				return best  # the last dry one on the way here
			if i % 2 == 0 and not world.is_forbidden(p.x, p.z):
				for k in 6:
					var wet: Vector3 = p + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 6.0) * 5.0
					if world.is_lava(wet) and not world.is_lava(p):
						return p
	return best


func think(dt: float) -> void:
	super(dt)
	var herd := living()
	if herd.is_empty():
		return
	var hush: float = world.hush()
	if state == STAMPEDE:
		_sparring.clear()
		for c in herd:
			if randf() < dt * 1.1 and c.pace > 6.0:
				c.bound()
		return
	if state != GRAZE:
		_sparring.clear()
	if hush > 0.6 and state in [GRAZE, REST, TRAVEL, DRINK]:
		state = GATHER
		_anchor = world.beside_rocks(centre())
		(herd[0] as Creature).say("call", 1.0, -4.0)
	match state:
		GATHER:
			_gather(herd, hush)
		DRINK:
			_drink(herd)
		GRAZE:
			_drink_t -= dt
			_spar_t -= dt
			if _drink_t <= 0.0 and _bank != Vector3.INF:
				state = DRINK
				_t = 45.0 + Creature._flat(_bank - centre()).length() / float(kind["walk"])
				_drink_t = randf_range(150.0, 260.0)
				return
			_keep_watch(herd, dt)
			_spar(herd, dt)


# Heads up in turns, looking away from the herd
func _keep_watch(herd: Array[Creature], dt: float) -> void:
	_watch_t -= dt
	if _watch_t <= 0.0:
		_watch_t = randf_range(14.0, 26.0)
		_watch += 1
	var c: Creature = herd[_watch % herd.size()]
	if c.young or c in _sparring:
		_watch_t = 0.0
		return
	c.goal = c.global_position
	c.pace = 0.0
	c.act = &"alert" if fmod(_watch_t, 9.0) < 5.0 else &"idle"
	c.timer = maxf(c.timer, 1.0)
	if c.gaze == Vector3.INF:
		c.gaze = c.global_position + Creature._flat(c.global_position - centre()).normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)) * 20.0


func _drink(herd: Array[Creature]) -> void:
	var to_water: Vector3 = Vector3.ZERO
	for k in 12:
		var way: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0)
		if world.is_lava(_bank + way * 6.0):
			to_water += way
	to_water = to_water.normalized() if to_water.length() > 0.1 else Vector3.FORWARD
	var arrived := 0
	for i in herd.size():
		var c: Creature = herd[i]
		c.goal = _bank + to_water.cross(Vector3.UP) * (i - (herd.size() - 1) * 0.5) * 2.6 - to_water * (3.0 if i == 0 else 0.0)
		c.pace = float(kind["walk"]) * (1.2 + 0.1 * i)
		if c.dist_to(c.goal) < 2.5 or not c.wants_to_go():
			arrived += 1
			c.gaze = c.global_position + (-to_water if i == 0 else to_water) * 8.0  # the first one watches their backs
			c.act = &"alert" if i == 0 else &"graze"
	if arrived < herd.size() and _t < 40.0 and arrived * 2 < herd.size():
		_t = 0.0  # no way through
	if arrived * 2 >= herd.size() and _t > 24.0:
		_t = randf_range(14.0, 24.0)
	if _t <= 0.0:
		_travel()


func _gather(herd: Array[Creature], hush: float) -> void:
	for i in herd.size():
		var c: Creature = herd[i]
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * i / herd.size())
		c.goal = _anchor + out * (0.6 if c.young else 2.3)
		c.pace = float(kind["walk"]) * 1.5
		c.act = &"idle"
		c.gaze = _anchor + out * 20.0
	if hush < 0.3:
		state = GRAZE
		_t = randf_range(30.0, 70.0)


# Two grown ones measure their strength: they stand face to face, lock antlers a few times, and the weaker one walks off
func _spar(herd: Array[Creature], dt: float) -> void:
	if _sparring.is_empty():
		if _spar_t > 0.0:
			return
		_spar_t = randf_range(70.0, 160.0)
		var grown: Array[Creature] = herd.filter(func(c: Creature) -> bool: return not c.young and c.wounds == 0 and c != herd[_watch % herd.size()])
		if grown.size() < 2:
			return
		grown.shuffle()
		_sparring = [grown[0], nearest(grown[0].global_position, Array(grown.slice(1), TYPE_OBJECT, &"CharacterBody3D", Creature))]
		_round = 0
		_round_t = 12.0
	var a: Creature = _sparring[0]
	var b: Creature = _sparring[1]
	_round_t -= dt
	if a.is_dead or b.is_dead or a.soothed() or b.soothed() or (_round == 0 and _round_t <= 0.0):
		_sparring.clear()
		return
	var between: Vector3 = (a.global_position + b.global_position) * 0.5
	var gap: float = a.dist_to(b.global_position)
	# Room for the antlers: too close together they walk apart first
	_backing = gap < (4.9 if _backing else 4.3)
	for c: Creature in _sparring:
		c.timer = 2.0
		c.goal = between + (Creature._flat(c.global_position - between).normalized() * 4.0 if _backing else Vector3.ZERO)
		c.pace = float(kind["walk"]) * 1.6 if _backing or gap > 5.0 else 0.0
		c.act = &"alert"
		c.gaze = between
	if gap > 5.4 or _backing or a.is_busy() or b.is_busy() or _round_t > 11.0:
		return
	if _round >= ROUNDS:
		var loser: Creature = a if a.size < b.size else b
		loser.goal = world.open_spot(loser.global_position, Creature._flat(loser.global_position - between), 9.0)
		loser.pace = float(kind["walk"]) * 1.8
		loser.timer = 8.0
		(b if loser == a else a).say("call")
		_sparring.clear()
		return
	_round += 1
	_round_t = 10.0
	a.strike(null)
	b.strike(null)


# They flee from hunters instead of fighting; what creeps they only notice when it is close
func _hunters_near(at: Vector3, reach: float) -> Array[Creature]:
	return super(at, reach).filter(func(h: Creature) -> bool:
		return living().any(func(c: Creature) -> bool:
			var far: float = 24.0 if not h.low and h.pace > 2.0 else (13.0 if c.act == &"alert" and not c.wants_to_go() else 5.0)
			return c.dist_to(h.global_position) < far))


func _defend(herd: Array[Creature], hunters: Array[Creature], _mid: Vector3) -> void:
	nearest(hunters[0].global_position, herd).say("alarm")
	_stampede(hunters[0].global_position, 8.0)


func _guard_the_young(_herd: Array[Creature], _dt: float) -> void:
	pass
