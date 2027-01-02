class_name HerdMind
extends CreatureGroup

# Big calm grazers. They graze, walk in file to the next place and lie down. They get used to a quiet visitor, walk
# off from a pushy one, stand between their young and a predator, charge when pressed and stampede from gunfire.

enum { GRAZE, TRAVEL, REST, MOVE_OFF, DEFEND, STAMPEDE }

var state := GRAZE
var trusts_player := false  # brought their calf back: nobody bothers about the hero any more

var _t := randf_range(25.0, 60.0)
var _anchor := Vector3.ZERO
var _stop := 0
var _file: Array[Creature] = []  # who walks behind whom
var _panic_from := Vector3.ZERO
var _charger: Creature
var _charge_t := 0.0
var _charge_at: Node3D
var _warn_t := 0.0
var _call_t := randf_range(4.0, 15.0)


func settle() -> void:
	state = GRAZE
	_t = randf_range(25.0, 60.0)
	_stop = randi() % (habitat["stops"] as Array).size()
	_anchor = world.beside_rocks(_stop_at(_stop))
	for c in members:
		c.place(world.open_spot(_anchor, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(4.0, 12.0)))
		c.pace = 0.0
		c.timer = randf_range(0.0, 8.0)


func shift(offset: Vector3) -> void:
	super(offset)
	_anchor += offset
	_panic_from += offset


func is_upset() -> bool:
	return state in [DEFEND, STAMPEDE] or _charger != null


func think(dt: float) -> void:
	var herd := living()
	if herd.is_empty():
		return
	_t -= dt
	_warn_t -= dt
	var mid: Vector3 = centre()
	var walk: float = kind["walk"]

	# --- what is going on around us ---
	var hunters := _hunters_near(mid, 30.0)
	var player_d := INF
	if world.hero_pos != Vector3.INF:
		player_d = nearest(world.hero_pos, herd).dist_to(world.hero_pos)
	var comfort: float = lerpf(_shyness().x, _shyness().y, calm_player) * world.hero_loud * (0.2 if trusts_player or befriended() else 1.0)
	if player_d < 30.0 and world.hero_loud <= 1.0 and state != STAMPEDE:
		calm_player = minf(1.0, calm_player + dt * 0.02)

	if _charger != null:
		_run_charge(dt)
	if state != STAMPEDE:
		if not hunters.is_empty():
			if state != DEFEND:
				state = DEFEND
				nearest(hunters[0].global_position, herd).say("alarm")
			_t = 6.0
		elif player_d < comfort * 0.6 and world.hero_loud > 2.0:
			_stampede(world.hero_pos, 6.0)
		elif player_d < comfort and state != MOVE_OFF:
			state = MOVE_OFF
			_t = 7.0
			_anchor = world.open_spot(mid, mid - world.hero_pos, 16.0)
	_guard_the_young(herd, dt)

	# --- carry on with the current state ---
	match state:
		GRAZE:
			_graze(herd)
			if _t <= 0.0:
				if randf() < 0.4:
					state = REST
					_t = randf_range(35.0, 80.0)
				else:
					_travel()
		REST:
			for i in herd.size():
				# One keeps watch
				herd[i].pace = 0.0
				herd[i].act = &"idle" if i == 0 and herd.size() > 1 else &"rest"
			if player_d < comfort * 1.6:
				state = GRAZE
				_t = 20.0
			elif _t <= 0.0:
				_travel()
		TRAVEL:
			if _file.size() == members.size():  # else a friend's game sent them off
				herd = _file.filter(func(c: Creature) -> bool: return not c.is_dead)
			herd[0].goal = _stop_at(_stop)
			herd[0].pace = walk * 1.15
			herd[0].act = &"idle"
			for i in range(1, herd.size()):
				var lead: Creature = herd[i - 1]
				var behind: Vector3 = lead.global_position + lead.global_basis.z * 3.6 * maxf(lead.size, 0.7) + lead.global_basis.x * (0.9 if i % 2 == 0 else -0.9)
				var late: float = herd[i].dist_to(behind)
				herd[i].goal = behind
				herd[i].pace = clampf(walk * (0.8 + late * 0.15), walk * 0.6, walk * 2.2)
				herd[i].act = &"idle"
			if herd[0].dist_to(_stop_at(_stop)) < 5.0 or _t <= 0.0:
				_anchor = mid
				state = GRAZE
				_t = randf_range(45.0, 100.0)
		MOVE_OFF:
			for i in herd.size():
				if not herd[i].wants_to_go() and herd[i].dist_to(_anchor) > 6.0:
					herd[i].goal = _near_anchor(6.0)
				herd[i].pace = walk * 1.7
				herd[i].act = &"alert"
				herd[i].gaze = world.hero_pos
			if _t <= 0.0:
				state = GRAZE
				_t = randf_range(30.0, 70.0)
		DEFEND:
			_defend(herd, hunters, mid)
			if _t <= 0.0:
				state = GRAZE
				_anchor = mid
				_t = randf_range(20.0, 40.0)
		STAMPEDE:
			var away: Vector3 = Creature._flat(mid - _panic_from).normalized()
			for c in herd:
				if c == _charger:
					continue
				if not c.wants_to_go() or c.dist_to(c.goal) < 8.0:
					c.goal = world.open_spot(c.global_position, away.rotated(Vector3.UP, randf_range(-0.25, 0.25)), 26.0)
				c.pace = float(kind["run"]) * (0.95 if c.young else 0.9 + 0.1 * c.size)
			if _t <= 0.0:
				_anchor = mid
				state = MOVE_OFF
				_t = 5.0
	if state == GRAZE or state == REST:
		spread(2.6)
		_watch_player(herd, player_d)
	_call_t -= dt
	if _call_t <= 0.0:
		_call_t = randf_range(12.0, 35.0)
		(herd.pick_random() as Creature).say("call")


# How close the hero may come: at first, and once they are used to somebody quiet
func _shyness() -> Vector2:
	return Vector2(11.0, 5.0)


func _travel() -> void:
	state = TRAVEL
	_t = 120.0
	_stop = (_stop + 1 + randi() % maxi(1, (habitat["stops"] as Array).size() - 1)) % (habitat["stops"] as Array).size()
	# Whoever is closest to the way leads, an adult
	_file = members.duplicate()  # members itself keeps its order: friends know each animal by its number
	_file.sort_custom(func(a: Creature, b: Creature) -> bool:
		if a.young != b.young:
			return b.young
		return a.dist_to(_stop_at(_stop)) < b.dist_to(_stop_at(_stop)))


func _stop_at(i: int) -> Vector3:
	var o: Vector2 = habitat["stops"][i]
	return home + Vector3(o.x, 0.0, o.y)


func _near_anchor(reach: float) -> Vector3:
	return world.open_spot(_anchor, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(1.0, reach))


func _graze(herd: Array[Creature]) -> void:
	var mother: Creature = herd[0]
	for c in herd:
		c.gaze = Vector3.INF
		c.timer -= CreatureWorld.THINK
		if c.timer > 0.0:
			continue
		if c.young and randf() < 0.7:
			# Young ones trot around their mother
			c.goal = mother.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 3.4
			c.pace = float(kind["walk"]) * randf_range(1.2, 3.0)
			c.timer = randf_range(3.0, 8.0)
			c.act = [&"graze", &"idle", &"idle"].pick_random()
		elif c.act == &"graze" and randf() < 0.45:
			c.act = &"idle"
			c.timer = randf_range(2.0, 6.0)
		else:
			c.goal = _near_anchor(11.0)
			c.pace = float(kind["walk"]) * randf_range(0.7, 1.0)
			c.act = &"graze"
			c.timer = randf_range(12.0, 24.0)


# Two of them keep an eye on a visitor while the rest goes on eating
func _watch_player(herd: Array[Creature], player_d: float) -> void:
	if player_d > 24.0 * world.hero_loud * (1.0 - 0.4 * calm_player):
		return
	var watching := 0
	for c in herd:
		if watching < 2 and not c.young and not c.wants_to_go():
			c.act = &"alert"
			c.gaze = world.hero_pos
			c.timer = maxf(c.timer, 1.0)
			watching += 1


func _guard_the_young(herd: Array[Creature], _dt: float) -> void:
	if state == STAMPEDE or not world.hero_reachable or _charger != null or trusts_player or befriended():
		return
	for calf in herd:
		if not calf.young or calf.dist_to(world.hero_pos) > 4.5:
			continue
		var adults := herd.filter(func(c: Creature) -> bool: return not c.young)
		if adults.is_empty():
			return
		var guard := nearest(world.hero_pos, Array(adults, TYPE_OBJECT, &"CharacterBody3D", Creature))
		guard.gaze = world.hero_pos
		guard.goal = guard.global_position
		if _warn_t < -8.0:
			# First a warning: head toss and bellow
			_warn_t = 3.0
			guard.strike(null)
			guard.say("alarm")
		elif _warn_t <= 0.0:
			_charge(guard, world.hero)
		return


func _charge(who: Creature, at: Node3D) -> void:
	_charger = who
	_charge_at = at
	_charge_t = 5.0
	who.say("alarm")


func _run_charge(dt: float) -> void:
	_charge_t -= dt
	var gone: bool = not is_instance_valid(_charge_at) or _charger.is_dead or _charge_t <= 0.0 or (_charge_at is Creature and not _is_hunting(_charge_at)) \
			or (_charge_at == world.hero and not world.hero_reachable and world.speeder == null)
	if gone:
		_charger.pace = 0.0
		_charger = null
		_warn_t = -4.0
		return
	var p: Vector3 = _charge_at.global_position
	_charger.goal = p
	_charger.pace = kind["charge"]
	if _charger.dist_to(p) < float(kind["reach"]) * _charger.size:
		_charger.strike(_charge_at)
		_charge_t = minf(_charge_t, 0.6)


func _hunters_near(at: Vector3, reach: float) -> Array[Creature]:
	return world.others(self, true, at, reach).filter(_is_hunting)


# Not worth fighting: dead, or already running away
func _is_hunting(c: Creature) -> bool:
	return not c.is_dead and (c.group as PackMind).state != PackMind.RETREAT


# Adults form a line in front of the young ones; whoever is pressed charges
func _defend(herd: Array[Creature], hunters: Array[Creature], mid: Vector3) -> void:
	if hunters.is_empty():
		return
	# The one that is closest to a young animal
	var calves: Array[Creature] = herd.filter(func(c: Creature) -> bool: return c.young)
	var foe := nearest(calves[0].global_position if not calves.is_empty() else mid, hunters)
	var toward: Vector3 = Creature._flat(foe.global_position - mid).normalized()
	var side: Vector3 = toward.cross(Vector3.UP)
	var adults: Array[Creature] = herd.filter(func(c: Creature) -> bool: return not c.young)
	if adults.is_empty():
		_stampede(foe.global_position, 8.0)
		return
	for i in adults.size():
		if adults[i] == _charger:
			continue
		# Whoever gets close to one of them gets the horns
		var close := nearest(adults[i].global_position, hunters)
		if close.dist_to(adults[i].global_position) < float(kind["reach"]) * adults[i].size:
			adults[i].strike(close)
		adults[i].goal = mid + toward * 3.0 + side * (float(i) - (adults.size() - 1) * 0.5) * 3.2
		adults[i].pace = float(kind["walk"]) * 2.6
		adults[i].act = &"alert"
		adults[i].gaze = foe.global_position
	for c in herd:
		if c.young:
			c.goal = mid - toward * 3.5
			c.pace = float(kind["run"]) * 0.6
			c.act = &"alert"
			c.gaze = foe.global_position
	if _charger == null:
		var guard := nearest(foe.global_position, adults)
		if guard.dist_to(foe.global_position) < 14.0:
			_charge(guard, foe)


func _stampede(from: Vector3, seconds: float) -> void:
	if state != STAMPEDE:
		for c in living():
			c.timer = randf_range(0.0, 3.0)
			c.goal = c.global_position
			c.gaze = Vector3.INF
			c.act = &"alert"
	state = STAMPEDE
	_t = seconds
	_panic_from = from
	calm_player = 0.0


func hear(at: Vector3, _scary: bool) -> void:
	_stampede(at, randf_range(7.0, 11.0))


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	if _turn_on_hunters(by):
		return
	if by == Vector3.INF:
		by = who.global_position
	# A strong adult may turn on the attacker while the others run
	if _charger == null and not who.is_dead and not who.young and world.hero_reachable and by == world.hero_pos and who.dist_to(by) < 28.0 \
			and who.health.hp > who.health.max_hp * 0.35 and randf() < 0.5:
		_charge(who, world.hero)
	_stampede(by, randf_range(8.0, 12.0))


func on_death(who: Creature) -> void:
	if who == _charger:
		_charger = null
	if not _turn_on_hunters(last_attacker):
		_stampede(last_attacker if last_attacker != Vector3.INF else who.global_position, 12.0)


# Bitten by a massiff, they fight instead of running, as long as there is a grown one
func _turn_on_hunters(by: Vector3) -> bool:
	if state != DEFEND or by == world.hero_pos:
		return false
	var adults: Array[Creature] = living().filter(func(c: Creature) -> bool: return not c.young)
	var hunters := _hunters_near(by, 8.0)
	if adults.is_empty() or hunters.is_empty():
		return false
	if _charger == null:
		_charge(nearest(by, adults), nearest(by, hunters))
	return true
