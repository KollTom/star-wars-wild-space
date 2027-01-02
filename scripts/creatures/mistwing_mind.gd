class_name MistwingMind
extends FlockMind

# Mistwings of Virelia: wide, slow gliders over the lakes. They sing to each other in the notes of the crystals, and the
# lights on their wings answer every voice. They sleep floating on the water or on a warm rock at its edge. If you stand
# still by the water for a while, one comes to circle you. They hurt nobody: whoever is shot at leaves, and the whole flock
# with it. In the Hush they are silent and wait on the water, like the forest.

const SHORE := 60.0
const VISIT := 26.0  # seconds

var _visitor: FlyingCreature
var _visit_t := 0.0
var _visit_cd := 4.0
var _chime_at := 0  # msec before which they have answered enough
var _song: Array[Array] = []  # seconds until then, who, note


func prepare() -> void:
	_eats_dead = false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(habitat["home"])
	var wet: Array[Vector3] = []
	for i in 400:
		var p: Vector3 = home + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * (float(habitat.get("range", 70.0)) * sqrt(rng.randf()))
		if world.is_lava(p):
			wet.append(Vector3(p.x, world.surface(p), p.z))
	for p in wet:
		if _drafts.size() < 3 and _open_water(p, 9.0) and _drafts.all(func(q: Vector3) -> bool: return Creature._flat(q - p).length() > 40.0):
			_drafts.append(p)
	if _drafts.is_empty():
		_drafts.append(Vector3(home.x, world.surface(home), home.z))
	# Half of them find a flat rock that stands at the water, the others float close to the shore
	for p in wet:
		if _seats.size() * 2 >= members.size():
			break
		var out: Vector3 = Creature._flat(p - home).normalized()
		for d: float in [4.0, 8.0, 12.0]:
			var top: Vector3 = world.top_of(p + out * d)
			if top != Vector3.INF and not world.is_lava(top) and top.y > world.height(top.x, top.z) + 0.5 and top.y < p.y + 7.0 and _far_from_seats(top, 5.0) and _level(top):
				_seats.append(top)
				break
	for p in wet:
		if _seats.size() < members.size() and _open_water(p, 3.0) and not _open_water(p, 12.0) and _far_from_seats(p, 6.0):
			_seats.append(p + Vector3.UP * 0.02)
	if _seats.is_empty():
		_seats.append(_drafts[0])


func _far_from_seats(p: Vector3, gap: float) -> bool:
	return _seats.all(func(q: Vector3) -> bool: return Creature._flat(q - p).length() > gap)


# Room for a whole animal on top of the rock, not just a tip
func _level(top: Vector3) -> bool:
	for k in 4:
		var q: Vector3 = world.top_of(top + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 4.0) * 0.8)
		if q == Vector3.INF or absf(q.y - top.y) > 0.5:
			return false
	return true


func _open_water(p: Vector3, r: float) -> bool:
	for k in 8:
		if not world.is_lava(p + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0) * r):
			return false
	return true


func settle() -> void:
	super()
	_visitor = null
	_visit_cd = 4.0
	_song.clear()


func think(dt: float) -> void:
	super(dt)
	_visit_cd -= dt
	for note: Array in _song.duplicate():
		note[0] -= dt
		if note[0] <= 0.0:
			_song.erase(note)
			if is_instance_valid(note[1]) and not note[1].is_dead and not _bad_weather():
				(note[1] as Creature).say("call", 1.0, 0.0, note[2])


# One begins, the others answer one after the other, each on its own note
func _call(all: Array[Creature]) -> void:
	_call_t = randf_range(9.0, 22.0)
	if _bad_weather() or state == FLEE:
		return
	var singers: Array = all.duplicate()
	singers.shuffle()
	var first: int = randi() % VireliaWeather.NOTES.size()
	for i in mini(singers.size(), randi_range(2, 4)):
		_song.append([0.1 + i * randf_range(0.9, 1.4), singers[i], VireliaWeather.NOTES[(first + i * 2) % VireliaWeather.NOTES.size()] * 0.9])


# The crystals at the lagoon answer a song, for every player
func on_voice(which: String) -> void:
	if which == "call" and habitat.get("crystals", false) and Time.get_ticks_msec() > _chime_at and world.eye.distance_to(home) < 90.0:
		_chime_at = Time.get_ticks_msec() + 9000
		world.get_tree().create_timer(3.4, false).timeout.connect(func() -> void: AudioDirector.play_sfx_3d("crystal_chime", home, -8.0, 0.0))


# Lower and wider than the Ashwings over their lava
func _circle(i: int, a: float) -> Vector3:
	return _drafts[_at] + Vector3(cos(a), 0.0, sin(a)) * (8.0 + 3.0 * i) + Vector3.UP * (4.5 + 2.3 * i + 1.6 * sin(a * 0.5 + i) + _high)


func _soar(all: Array[Creature], dt: float) -> void:
	super(all, dt)
	if state != SOAR:
		_visitor = null
		return
	var hero: Vector3 = world.hero_pos
	if _visitor == null:
		if _visit_cd <= 0.0 and _fear < 0.1 and world.hero_reachable and world.hero_still_for() > 5.0 and Creature._flat(hero - _drafts[_at]).length() < SHORE:
			var up: Array[Creature] = all.filter(func(c: FlyingCreature) -> bool: return c.aloft and c != _skimmer)
			_visitor = nearest(hero, up) as FlyingCreature
			_visit_t = VISIT
			if _visitor != null:
				_visitor.say("call", 1.0, 0.0, 1.1)
				GameEvents.toast_message.emit("A Mistwing comes to have a look at you. Stay as you are.")
		return
	_visit_t -= dt
	if _visitor.is_dead or hero == Vector3.INF or _visit_t <= 0.0 or world.hero_speed > 5.0:
		_visitor = null
		_visit_cd = 45.0
		return
	_t = maxf(_t, 5.0)  # the flock waits for it
	var from: Vector3 = Creature._flat(_visitor.global_position - hero)
	var a: float = atan2(from.z, from.x) + 0.9
	_visitor.fly_to = hero + Vector3(cos(a), 0.0, sin(a)) * 5.5 + Vector3.UP * (3.0 + sin(_visit_t * 0.6))
	_visitor.fly_pace = float(kind["run"]) * (0.62 if from.length() < 12.0 else 0.95)
	if randf() < dt * 0.14:
		_visitor.say("call", 1.0, -3.0, VireliaWeather.NOTES.pick_random())


func on_hurt(who: Creature, by: Vector3) -> void:
	last_attacker = by
	_song.clear()
	_visitor = null
	_fear = 1.0
	_visit_cd = 240.0
	_flee(by if by != Vector3.INF else who.global_position + Vector3.RIGHT)


func on_death(who: Creature) -> void:
	on_hurt(who, last_attacker)


func hear(from: Vector3, scary: bool) -> void:
	_song.clear()
	_visitor = null
	_visit_cd = maxf(_visit_cd, 30.0)
	super(from, scary)


func _bad_weather() -> bool:
	return world.hush() > 0.5
