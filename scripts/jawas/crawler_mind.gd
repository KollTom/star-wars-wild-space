class_name CrawlerMind
extends CreatureGroup
# The sandcrawler and its crew. Where it is follows from a clock that is the same for everybody, so nothing has to be
# sent while nobody is near; "late" is what delays have added. The crew lives like a group of animals (see CreatureWorld):
# one player's game thinks for it, the others mirror it, and "state" tells them what the crawler does.
#
# Calm: they stop, rummage around, trade. A hero may walk in and even ride along; the guard keeps an eye on them.
# Whoever is seen stealing is shot at with ion blasters, and has no trade with them for GRUDGE seconds.

const SPEED := 3.5
const ACCEL := 0.5
const STOP_TIME := 170.0
const CALL_BACK := 42.0  # seconds before the end of a stop
const GRUDGE := 3.0 * 3600.0
const DISCOVERED := 45.0  # seconds until an unseen theft is found out

enum {CHIEF, GUARD, SCAV_A, SCAV_B, SCAV_C, TINKER, DRIVER}
const MODELS: Array[String] = ["jawa_chief.glb", "jawa_jawa.glb", "jawa_jawa.glb", "jawa_jawa.glb", "jawa_jawa.glb", "jawa_tinker.glb", "jawa_jawa.glb"]
# Where each one belongs aboard: way point, spot, yaw, clip
const BERTHS: Array = [
	[10, Vector3(-3.0, 8.6, -3.5), -PI * 0.5, &"idle"], [2, Vector3(1.6, 2.7, -6.2), 0.0, &"idle"], [2, Vector3(3.05, 2.7, -2.6), -PI * 0.5, &"graze"],
	[5, Vector3(-1.5, 2.7, 7.0), PI, &"rest"], [3, Vector3(-1.45, 2.7, -1.65), PI * 0.5, &"idle"], [4, Vector3(-2.85, 2.7, 4.5), PI * 0.5, &"work"], [11, Vector3(0.0, 8.96, -10.05), 0.0, &"work"]]

static var _legs: Array = []  # [from metre, length, seconds of driving, name of the stop at its end]
static var _round := 0.0

var crawler: Sandcrawler
var clock := 0.0
var halted := false       # somebody pulled the lever on the way
var angry := 0.0          # seconds left of being angry
var ramp_shut := false    # shut to keep a thief in

var _late := 0.0
var _flow := 1.0
var _metre := -1.0
var _y := INF
var _pitch := 0.0
var _roll := 0.0
var _speed := 0.0
var _stop := -1           # index of the leg that ended here, -1 while driving
var _stop_left := 0.0
var _stop_in := 0.0
var _halt_t := 0.0
var _wait_t := 0.0
var _blocked := false
var _check_t := 0.0
var _horn_cd := 0.0
var _ramp_wanted := false
var _called := false
var _found_out := -1.0    # countdown after a theft nobody saw
var _shut_t := -1.0
var _warn_cd := 0.0
var _warned := false      # told a thief to go; _warn_cd runs until they shoot
var _guard_t := 0.0
var _chat_t := 5.0
var _aboard_hero := false


var state: Array:  # shared with friends
	get:
		return [clock, _flow > 0.5, _ramp_wanted, halted, angry, ramp_shut]
	set(v):
		if v == null or v.size() < 6:
			return
		var off: float = float(v[0]) - clock
		var step: float = off if absf(off) > 3.0 else off * 0.08
		clock += step
		_late -= step
		_flow = move_toward(_flow, 1.0 if v[1] else 0.0, 0.1)
		if v[2] != _ramp_wanted:
			_want_ramp(v[2])
		halted = v[3]
		angry = v[4]
		ramp_shut = v[5]


func setup(a_world: CreatureWorld, a_habitat: Dictionary) -> void:
	world = a_world
	habitat = a_habitat
	kind = CreatureCatalog.SPECIES["jawa"]
	_plan()
	crawler = Sandcrawler.new()
	crawler.name = "Sandcrawler"
	crawler.mind = self
	world.add_child(crawler)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in MODELS.size():
		var k: Dictionary = kind.duplicate()
		k["model"] = MODELS[i]
		k["pitch"] = [0.82, 0.94, 1.0, 1.08, 1.14, 0.98, 1.04][i]
		var j := Jawa.new()
		j.crawler = crawler
		world.add_child(j)
		j.setup(world, self, k, false, 1.0 if i == CHIEF else rng.randf())
		members.append(j)
		j.appear(BERTHS[i][0], BERTHS[i][1], BERTHS[i][2])
		j.set_awake(false)
	clock = Time.get_unix_time_from_system()
	drive(0.0)
	home = crawler.global_position


static func _plan() -> void:
	if not _legs.is_empty():
		return
	var n: int = CrawlerRoute.STOPS.size()
	for i in n:
		var a: float = CrawlerRoute.STOPS[i][0]
		var b: float = CrawlerRoute.STOPS[(i + 1) % n][0]
		var l: float = b - a if b > a else b - a + CrawlerRoute.length()
		_legs.append([a, l, l / SPEED + SPEED / ACCEL, str(CrawlerRoute.STOPS[(i + 1) % n][1])])
		_round += _legs[-1][2] + STOP_TIME


# Sets _stop, _stop_left, _speed and returns the metre on the way
func _where() -> float:
	var t: float = fposmod(clock, _round)
	var i := 0
	while t >= float(_legs[i][2]) + STOP_TIME:
		t -= float(_legs[i][2]) + STOP_TIME
		i = (i + 1) % _legs.size()
	var l: float = _legs[i][1]
	var d: float = _legs[i][2]
	_leg = i
	if t >= d:
		_stop = i
		_stop_in = t - d
		_stop_left = STOP_TIME - _stop_in
		_speed = 0.0
		return float(_legs[i][0]) + l
	_stop = -1
	_stop_left = 0.0
	_stop_in = 0.0
	_speed = minf(SPEED, minf(t, d - t) * ACCEL)
	var ramp_up: float = SPEED / ACCEL
	var m: float = 0.5 * ACCEL * t * t if t < ramp_up else (l - 0.5 * ACCEL * (d - t) * (d - t) if t > d - ramp_up else SPEED * (t - ramp_up * 0.5))
	return float(_legs[i][0]) + m

var _leg := 0


func place_name() -> String:
	return _legs[_leg][3]


func seconds_to_stop() -> float:
	return 0.0 if _stop >= 0 else float(_legs[_leg][2]) - _time_in_leg()


func _time_in_leg() -> float:
	var t: float = fposmod(clock, _round)
	for i in _leg:
		t -= float(_legs[i][2]) + STOP_TIME
	return t


## Where it stops next, and how long until then
func next_place() -> String:
	return place_name() if _stop < 0 else str(_legs[(_leg + 1) % _legs.size()][3])


func seconds_to_next() -> float:
	return seconds_to_stop() if _stop < 0 else _stop_left + float(_legs[(_leg + 1) % _legs.size()][2])


func ramp_down() -> bool:
	return _ramp_wanted


func is_stopped() -> bool:
	return _stop >= 0 or (halted and _flow <= 0.0)


## Called by the crawler in every physics step, also while the crew sleeps
func drive(delta: float) -> void:
	var mine: bool = owner_id == 0
	var old: Transform3D = crawler.global_transform
	if mine:
		_decide(delta)
	clock += delta * _flow
	_late += delta * (1.0 - _flow)
	if mine and not awake and absf(Time.get_unix_time_from_system() - _late - clock) > 0.5 and Creature._flat(crawler.global_position - world.eye).length() > 250.0:
		clock = Time.get_unix_time_from_system() - _late  # the planet was not running for a while
	_metre = _where()
	var moved: bool = _put(delta)
	if not moved:
		_take_hero_along(old)
	# Ramp
	var to: float = 1.0 if _ramp_wanted else 0.0
	if crawler.ramp != to:
		if to > 0.0 or crawler.ramp >= 1.0:
			var foot: Vector3 = crawler.to_global(Vector3(0, 0, Sandcrawler.HINGE.z - 5.8))
			var drop: float = crawler.to_local(Vector3(foot.x, world.height(foot.x, foot.z), foot.z)).y - Sandcrawler.HINGE.y
			crawler.down = rad_to_deg(asin(clampf(drop / Sandcrawler.RAMP_LENGTH, -0.56, -0.12)))
		crawler.set_ramp(move_toward(crawler.ramp, to, delta / 2.4))
	crawler.sound(_speed * _flow, delta)


# True when it jumped: to the other side of the wrapped world, or after a correction
func _put(delta: float) -> bool:
	var half: float = Sandcrawler.TRACKS[2].z
	var a: Vector2 = CrawlerRoute.at(_metre + half)
	var b: Vector2 = CrawlerRoute.at(_metre - half)
	if a.distance_to(b) > 100.0:  # one of them is across the edge of the world
		b = a + Vector2(wrapf(b.x - a.x, -720.0, 720.0), wrapf(b.y - a.y, -720.0, 720.0))
	var mid: Vector2 = (a + b) * 0.5
	var size := 1440.0
	mid += Vector2(roundf((world.eye.x - mid.x) / size), roundf((world.eye.z - mid.y) / size)) * size
	var yaw: float = atan2(b.x - a.x, b.y - a.y)
	var turned := Basis(Vector3.UP, yaw)
	var h: Array[float] = []
	for t: Vector3 in Sandcrawler.TRACKS:
		var p: Vector3 = turned * t
		h.append(world.height(mid.x + p.x, mid.y + p.z))
	var y: float = (h[0] + h[1] + h[2] + h[3]) * 0.25
	var pitch: float = clampf(atan2((h[0] + h[1] - h[2] - h[3]) * 0.5, 11.0), -0.2, 0.2)
	var roll: float = clampf(atan2((h[1] + h[3] - h[0] - h[2]) * 0.5, 7.1), -0.14, 0.14)
	var jumped: bool = _y == INF or Vector2(crawler.global_position.x, crawler.global_position.z).distance_to(mid) > 5.0
	var k: float = 1.0 if jumped else 1.0 - exp(-2.5 * delta)
	_y = y if jumped else lerpf(_y, y, k)
	_pitch = lerpf(_pitch, pitch, k)
	_roll = lerpf(_roll, roll, k)
	crawler.global_transform = Transform3D(turned * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll), Vector3(mid.x, _y, mid.y))
	if jumped:
		crawler.reset_physics_interpolation()
	var ground: Array = []
	for i in 4:
		ground.append(h[i] - crawler.to_global(Sandcrawler.TRACKS[i]).y)
	crawler.roll(_metre, ground)
	return jumped


func _take_hero_along(old: Transform3D) -> void:
	_aboard_hero = false
	var hero: CharacterBody3D = world.hero
	if not is_instance_valid(hero) or not world.hero_reachable:
		return
	var new: Transform3D = crawler.global_transform
	crawler.global_transform = old
	_aboard_hero = crawler.holds(hero.global_position)
	crawler.global_transform = new
	if not _aboard_hero or old.is_equal_approx(new):
		return
	hero.global_position = new * (old.affine_inverse() * hero.global_position)
	var turn: float = angle_difference(old.basis.get_euler().y, new.basis.get_euler().y)
	hero.set("_yaw", float(hero.get("_yaw")) + turn)
	hero.rotation.y += turn


func _decide(delta: float) -> void:
	_horn_cd -= delta
	_check_t -= delta
	var stopped: bool = _stop >= 0
	var all_in: bool = not awake or living().all(func(j: Jawa) -> bool: return j.aboard and (j.at_way > 1 or j.spot.z > Sandcrawler.HINGE.z))
	# Time stands still: for the lever, for somebody in front, for those who are not back yet
	var hold: bool = halted
	if stopped:
		if halted:
			halted = false
			hold = false
		if _stop_left < 5.0 and (not all_in or crawler.ramp > 0.0 or angry > 0.0) and _wait_t < 40.0:
			_wait_t += delta
			hold = true
			if _wait_t > 25.0 and awake:
				_bring_in()
		if not hold and _stop_left > 20.0:
			_wait_t = 0.0
	else:
		if _check_t <= 0.0:
			_check_t = 0.25
			_blocked = _speed > 0.0 and _somebody_in_front()
		if _blocked:
			hold = true
			if _horn_cd <= 0.0:
				_horn_cd = 7.0
				crawler.honk()
	if halted:
		_halt_t += delta
		if (_halt_t > 12.0 and not _aboard_hero and all_in) or _halt_t > 60.0:
			halted = false
			_want_ramp(false)
	if not halted and not stopped and crawler.ramp > 0.0:
		hold = true  # never drives with the ramp down
	_flow = 0.0 if hold and stopped else (1.0 if stopped else move_toward(_flow, 0.0 if hold else 1.0, delta * (1.6 if _blocked else 0.5)))
	# Ramp
	if _shut_t > 0.0:
		_shut_t -= delta
		if _shut_t <= 0.0 and angry > 0.0 and crawler.is_inside(world.hero_pos if world.hero_pos != Vector3.INF else Vector3.ZERO):
			ramp_shut = true
			GameEvents.toast_message.emit("They shut the ramp! The lever beside it opens it again.")
	var open: bool = (stopped and _stop_in > 1.0 and (_stop_left > 5.0 or not all_in) or halted and _flow <= 0.0) and not ramp_shut
	if open != _ramp_wanted:
		_want_ramp(open)
	if stopped and _stop_left < CALL_BACK and not _called:
		_called = true
		if awake:
			crawler.honk()
	elif not stopped:
		_called = false
		ramp_shut = ramp_shut and angry > 0.0


func _want_ramp(open: bool) -> void:
	_ramp_wanted = open
	crawler.ramp_sound()


func _somebody_in_front() -> bool:
	var who: Array = world.get_tree().get_nodes_in_group("remote_heroes").filter(func(n: Node3D) -> bool: return n.visible)
	if world.hero_pos != Vector3.INF:
		who.append(world.hero)
	for n: Node3D in who:
		var l: Vector3 = crawler.to_local(n.global_position)
		if absf(l.x) < 5.6 and l.z < -7.0 and l.z > -21.0 and l.y < 7.0 and l.y > -4.0 and not crawler.holds(n.global_position):
			return true
	return false


# Whoever could not find the way back
func _bring_in() -> void:
	for i in members.size():
		var j: Jawa = members[i]
		if not j.is_dead and not j.aboard:
			j.appear(1, Vector3(0.0, 2.7, -6.0), PI)


## The lever at the ramp
func pull_lever() -> void:
	world.claim(self)
	if _ramp_wanted:
		if _stop >= 0:
			ramp_shut = true
		halted = false
	else:
		ramp_shut = false
		if _stop < 0:
			halted = true
			_halt_t = 0.0


# --- the crew ---------------------------------------------------------------------------------------------------
func centre() -> Vector3:
	return crawler.global_position


func shift(offset: Vector3) -> void:
	home += offset
	last_attacker += offset
	for c in members:
		c.shift(offset)


func settle() -> void:
	for i in members.size():
		if not members[i].is_dead:
			(members[i] as Jawa).appear(BERTHS[i][0], BERTHS[i][1], BERTHS[i][2])


func set_awake(on: bool) -> void:
	home = crawler.global_position
	if on and owner_id == 0:
		if asleep_for > RETURN_AFTER:
			for c in members:
				if c.is_dead:
					c.revive()
		settle()
	awake = on
	asleep_for = 0.0
	for c in members:
		c.set_awake(on and not (c.is_dead and c.dead_for > 25.0))


func _out_now() -> bool:
	return _stop >= 0 and crawler.ramp >= 1.0 and _stop_left > CALL_BACK and angry <= 0.0 and not ramp_shut


func think(dt: float) -> void:
	_warn_cd -= dt
	_chat_t -= dt
	if _found_out > 0.0:
		_found_out -= dt
		if _found_out <= 0.0:
			_found_out = -1.0
			hold_grudge()
			_warned = true
			_warn_cd = 14.0
			if Creature._flat(world.hero_pos - crawler.global_position).length() < 120.0:
				(members[CHIEF] as Jawa).say("alarm")
				GameEvents.toast_message.emit("The Jawas counted their parts. They know it was you, and will not trade with you for a while.")
	if angry > 0.0:
		_think_angry(dt)
		return
	var out: bool = _out_now()
	for i in members.size():
		var j: Jawa = members[i]
		if j.is_dead:
			continue
		if j.armed:
			j.arm(false)
		if i == GUARD:
			_guard(j, dt)
		elif out and i in [CHIEF, SCAV_A, SCAV_B, SCAV_C]:
			_outside(i, j, dt)
		else:
			if j.carrying and j.aboard and not j.on_way:
				j.carry(false)
			j.act = &"idle"
			j.timer = minf(j.timer, 2.0 + i)
			var hurry: bool = not j.aboard or _stop_left < 20.0 and j.at_way < 2
			j.go_to(BERTHS[i][0], BERTHS[i][1], BERTHS[i][2], BERTHS[i][3], float(kind["run"]) if hurry and not out else float(kind["walk"]))
	if _chat_t <= 0.0:
		_chat_t = randf_range(4.0, 10.0)
		var who: Creature = living().pick_random() if not living().is_empty() else null
		if who != null and who.dist_to(world.eye) < 30.0:
			who.say(["call", "chat2", "talk"].pick_random(), 1.0, -5.0)


# The chief waits for customers beside the ramp; the others look for things and carry them in
func _outside(i: int, j: Jawa, dt: float) -> void:
	var foot: Vector3 = crawler.to_global(crawler.way(0))
	if i == CHIEF:
		var stand: Vector3 = crawler.to_global(Vector3(4.6, 0.0, crawler.way(0).z - 1.4))
		j.go_out(stand, float(kind["walk"]) * 1.2)
		if not j.aboard and j.dist_to(stand) < 1.0:
			var near: bool = j.dist_to(world.hero_pos) < 7.0
			j.gaze = world.hero_pos if near else foot - crawler.global_basis.z * 9.0
			if j.act != &"talk" or not near:
				j.act = &"idle"
		return
	j.timer -= dt
	if j.carrying:
		j.act = &"idle"
		j.go_to(2, Vector3(2.6, 2.7, -2.4 - float(i) * 0.5), -PI * 0.5, &"graze", float(kind["walk"]) * 1.3)
		if j.aboard and not j.on_way:
			j.carry(false)
			j.timer = randf_range(3.0, 6.0)
		return
	if j.inside_wanted:
		if j.timer > 0.0:
			return
		var way: Vector3 = (-crawler.global_basis.z).rotated(Vector3.UP, [0.0, 0.0, 0.9, -0.9, 0.15][i] + randf_range(-0.4, 0.4))
		j.go_out(world.open_spot(foot, way, randf_range(7.0, 17.0)), float(kind["walk"]) * 1.2)
		j.timer = 40.0
		j.trust = 0
		return
	if j.aboard:
		return
	if j.dist_to(j.goal) < 1.0 and j.timer > 15.0:  # there
		j.act = &"graze"
		j.timer = randf_range(9.0, 14.0)
		j.pace = 0.0
	elif j.timer <= 0.0:
		j.act = &"idle"
		if j.trust >= 1:  # here only a count of the places it has dug at
			j.carry(true)
			j.say("ya", 0.7)
		else:
			j.trust += 1
			j.timer = 30.0
			j.go_out(world.open_spot(j.global_position, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(3.0, 7.0)), float(kind["walk"]))


# Stands at the top of the ramp. Follows a hero inside, and looks away again and again.
func _guard(j: Jawa, dt: float) -> void:
	j.act = &"idle"
	var hero: Vector3 = world.hero_pos
	var inside: bool = hero != Vector3.INF and world.hero_reachable and crawler.is_inside(hero)
	var spot: Vector3 = BERTHS[GUARD][1]
	var foe: bool = grudge()
	if foe and hero != Vector3.INF and world.hero_reachable and world.hero_loud > 0.5:
		var far: float = j.dist_to(hero)
		if far > 30.0:
			_warned = false
		if inside and _warned and _warn_cd <= 0.0 and spot_hero() != null:
			offend("You did not leave, so now they shoot!")
			return
		if not _warned and far < 15.0 and absf(hero.y - j.global_position.y) < 6.0:
			_warned = true
			_warn_cd = 12.0
			j.say("alarm")
			j.soothe_aboard(&"alert", 2.5)
			GameEvents.toast_message.emit("The Jawas remember what you took. They want you to stay away.")
	if not inside:
		j.go_to(1 if _ramp_wanted else 2, Vector3(1.75, 2.7, -6.6) if _ramp_wanted else spot, 0.0, &"idle", float(kind["walk"]))
		return
	_guard_t += dt
	var at: Vector3 = crawler.to_local(hero)
	var i: int = crawler.way_near(at)
	if crawler.WAY[i].distance_to(at) < 2.4:
		i = maxi(1, i - 1) if i != 8 else 9
	var look: Vector3 = at - crawler.WAY[i]
	var yaw: float = atan2(-look.x, -look.z)
	if fposmod(_guard_t, 13.0) > 6.5:
		yaw += PI
	j.go_to(i, crawler.WAY[i], yaw, &"idle", float(kind["walk"]) * 1.6)


## One of the crew who can see the hero right now, or nobody
func spot_hero() -> Jawa:
	var at: Vector3 = world.hero_pos
	if at == Vector3.INF:
		return null
	var far: float = 11.0 * world.hero_loud
	for j: Jawa in living():
		var d: float = j.global_position.distance_to(at)
		if d > far or absf(j.global_position.y - at.y) > 2.2 or j.hidden:
			continue
		if (d < 1.5 * world.hero_loud or j.facing(at) > 0.3) and j.sees(at + Vector3.UP * 0.9):
			return j
	return null


static func _noted() -> Dictionary:
	var hero := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as HeroController
	return hero.stats.taken_loot if hero != null and hero.stats != null else {}


## They do not trade with this hero at the moment. Saved with the hero, next to the loot.
static func grudge() -> bool:
	var left: float = float(_noted().get("jawa_grudge", 0.0)) - Time.get_unix_time_from_system()
	return left > 0.0 and left <= GRUDGE


static func hold_grudge() -> void:
	_noted()["jawa_grudge"] = Time.get_unix_time_from_system() + GRUDGE


static func forgive() -> void:
	_noted().erase("jawa_grudge")


## Somebody took something. Nobody saw it: they find out later.
func robbed(seen: bool) -> void:
	world.claim(self)
	if seen:
		offend("The Jawas saw that! Get out of here.")
	elif _found_out < 0.0 and angry <= 0.0:
		_found_out = DISCOVERED


func offend(what: String) -> void:
	world.claim(self)
	hold_grudge()
	_found_out = -1.0
	if angry <= 0.0:
		GameEvents.toast_message.emit(what)
		_shut_t = 11.0
		crawler.honk()
		for j: Jawa in living():
			j.say("alarm", 0.6)
			j.carry(false)
			j.shot_cd = randf_range(1.6, 3.4)
	angry = 22.0


func _think_angry(dt: float) -> void:
	var hero: Vector3 = world.hero_pos
	var gone: bool = hero == Vector3.INF or not world.hero_reachable or Creature._flat(hero - crawler.global_position).length() > 45.0
	angry -= dt * (4.0 if gone else 1.0)
	if angry <= 0.0:
		angry = 0.0
		ramp_shut = false
		if _stop >= 0 and _stop_left > CALL_BACK:  # enough of this place
			clock += _stop_left - CALL_BACK
			_late -= _stop_left - CALL_BACK
		return
	var inside: bool = not gone and crawler.is_inside(hero)
	for i in members.size():
		var j: Jawa = members[i]
		if j.is_dead:
			continue
		j.act = &"idle"
		if gone or i == CHIEF or i == DRIVER:
			j.go_to(BERTHS[i][0], BERTHS[i][1], BERTHS[i][2], BERTHS[i][3], float(kind["run"]))
			continue
		j.arm(true)
		var d: float = j.global_position.distance_to(hero)
		var clear: bool = d < float(kind["reach"]) and (j.aboard == inside or d < 14.0) and j.sees(hero + Vector3.UP)
		if clear:
			angry = maxf(angry, 9.0)
			if j.shot_cd <= 0.0 and not j.is_busy():
				j.shot_cd = randf_range(2.4, 4.2)
				j.strike(world.hero)
				continue
		if inside:
			var l: Vector3 = crawler.to_local(hero)
			var near: int = crawler.way_near(l)
			var stand: int = clampi(j.at_way if clear and d > 3.0 else near + signi(j.at_way - near) * 1, 1, 11)
			var off: Vector3 = l - crawler.WAY[stand]
			j.go_to(stand, crawler.WAY[stand] + Vector3((i - 3) * 0.35, 0.0, 0.0), atan2(-off.x, -off.z), &"alert" if not clear else &"idle", float(kind["run"]))
		elif j.aboard:
			var off: Vector3 = crawler.to_local(hero) - Vector3(0, 2.7, -6.6)
			j.go_to(1, Vector3((i - 3) * 0.55, 2.7, -6.7), atan2(-off.x, -off.z), &"idle", float(kind["run"]))
		else:
			j.gaze = hero
			if clear and d < 15.0:
				j.pace = 0.0
			else:
				j.go_out(hero + Creature._flat(j.global_position - hero).normalized() * 10.0, float(kind["run"]))


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	if Creature._flat(by - world.hero_pos).length() < 3.0:  # not when a massiff did it
		offend("You hurt one of the Jawas. Now they shoot back!")


func on_death(_who: Creature) -> void:
	if angry > 0.0:
		angry = 22.0


func hear(at: Vector3, scary: bool) -> void:
	if scary and angry <= 0.0 and Creature._flat(at - crawler.global_position).length() < 40.0:
		for j: Jawa in living():
			if j.carrying or j.aboard:
				continue
			j.go_to(1, Vector3(0, 2.7, -6.5), 0.0, &"alert", float(kind["run"]))
			j.timer = randf_range(6.0, 12.0)


func on_stuck(who: Creature) -> void:
	var j := who as Jawa
	if j.inside_wanted and j.dist_to(crawler.to_global(crawler.way(0))) < 6.0 and crawler.ramp >= 1.0:
		j.appear(0, crawler.way(0), 0.0)
		return
	super(who)
