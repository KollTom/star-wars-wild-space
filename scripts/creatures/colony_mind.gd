class_name ColonyMind
extends CreatureGroup

# Small, quick and curious. They dash and nibble around their burrows while one stands guard; anything scary sends
# them underground. After a while one peeks out. A visitor who stands still may get one sniffing at their boots.

const BURROWS := 4

var _burrows: Array[Vector3] = []
var _under_t := 0.0  # stay below until this runs out
var _alarmed := false
var state: int:  # what a mirroring game needs to carry on, see CreatureWorld.pack_group()
	get:
		return int(_alarmed)
	set(v):
		_alarmed = v != 0
var _peeker: Creature
var _peek_t := 0.0
var _guest: Creature
var _guest_cd := 0.0
var _mounds: Array[Node3D] = []


func prepare() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(habitat["home"])  # the same burrows in every player's game
	for i in BURROWS:
		var at: Vector3 = world.open_spot(home, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / BURROWS + rng.randf_range(-0.4, 0.4)), rng.randf_range(3.5, 7.5))
		_burrows.append(Vector3(at.x, world.ground_y(at), at.z))
		var m := MeshInstance3D.new()
		m.mesh = CreatureBurrow.mesh()
		m.material_override = CreatureBurrow.material()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 120.0
		world.add_child(m)
		m.global_position = _burrows[i]
		m.global_basis = Basis(Quaternion(Vector3.UP, world.last_normal)) * Basis(Vector3.UP, rng.randf() * TAU)
		_mounds.append(m)


func settle() -> void:
	_alarmed = false
	for c in members:
		c.place(world.open_spot(_burrows.pick_random(), Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(0.0, 4.0)))
		if c.hidden:
			c.dive(false)


func shift(offset: Vector3) -> void:
	super(offset)
	for i in _burrows.size():
		_burrows[i] += offset
		_mounds[i].global_position += offset


func think(dt: float) -> void:
	var all := living()
	if all.is_empty():
		return
	_guest_cd -= dt
	var mid: Vector3 = home
	var still: bool = world.hero_still_for() > 2.5 and world.hero_reachable
	var player_d: float = Creature._flat(world.hero_pos - mid).length() if world.hero_pos != Vector3.INF else INF

	if not _alarmed:
		for c in all:
			if world.hero_pos != Vector3.INF and c.dist_to(world.hero_pos) < (2.2 if still else 10.0 * world.hero_loud):
				_alarm(world.hero_pos)
				break
		if not _alarmed:
			var foes := world.others(self, true, mid, 26.0)
			if not foes.is_empty():
				_alarm(foes[0].global_position)

	if _alarmed:
		_go_under(all, dt)
		return
	for i in all.size():
		var c: Creature = all[i]
		if c == _guest or c.is_busy():
			continue
		c.timer -= dt
		if i == 0:
			# The sentry stands on a mound and looks around
			c.goal = _burrows[0] + Vector3(0.9, 0.0, 0.0)
			c.pace = float(kind["walk"]) * 3.0
			c.act = &"alert"
			if c.timer <= 0.0:
				c.timer = randf_range(1.5, 4.0)
				c.gaze = c.global_position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 5.0 if player_d > 25.0 else world.hero_pos
		elif c.timer <= 0.0:
			var far: bool = randf() < 0.3
			c.goal = world.open_spot(_burrows.pick_random() if far else c.global_position, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(0.8, 5.0 if far else 2.0))
			c.pace = randf_range(3.0, 5.5) if far else float(kind["walk"]) * randf_range(0.8, 2.0)
			c.act = [&"graze", &"graze", &"idle", &"alert"].pick_random()
			c.gaze = Vector3.INF
			c.timer = randf_range(1.5, 6.0)
	if randf() < dt * 0.10:
		(all.pick_random() as Creature).say("call", 1.0, -6.0)
	_visit_player(all, still, player_d)


# The boldest one creeps up to a visitor who does not move
func _visit_player(all: Array[Creature], still: bool, player_d: float) -> void:
	if _guest != null:
		if not still or _guest.is_dead:
			if not _guest.is_dead:
				_guest.goal = _burrows[_nearest_burrow(_guest, world.hero_pos)]
				_guest.pace = kind["run"]
				_guest.timer = 2.0
				_guest.gaze = Vector3.INF
			_guest = null
			_guest_cd = 12.0
			return
		_guest.timer -= CreatureWorld.THINK
		_guest.gaze = world.hero_pos
		if _guest.timer <= 0.0:
			# Hop, stop, look, hop
			var to: Vector3 = Creature._flat(world.hero_pos - _guest.global_position)
			_guest.goal = _guest.global_position + to.normalized() * minf(1.6, maxf(0.0, to.length() - 2.6))
			_guest.pace = 2.2
			_guest.act = [&"alert", &"alert", &"idle", &"graze"].pick_random()
			_guest.timer = randf_range(0.9, 2.2)
		return
	if still and _guest_cd <= 0.0 and player_d < 20.0 and all.size() > 1:
		_guest = nearest(world.hero_pos, all.slice(1))
		_guest.timer = 0.0


func _alarm(from: Vector3) -> void:
	if not _alarmed:
		var sentry: Creature = living()[0]
		sentry.say("alarm")
	_alarmed = true
	_guest = null
	_peeker = null
	_under_t = randf_range(9.0, 18.0)
	for c in living():
		if not c.hidden:
			c.burrow = _nearest_burrow(c, from)
			c.pace = float(kind["run"]) * randf_range(0.9, 1.1)


func _nearest_burrow(c: Creature, danger: Vector3) -> int:
	var best := 0
	var best_cost := INF
	for i in _burrows.size():
		var d: float = c.dist_to(_burrows[i])
		var cost: float = d
		# Not past the danger
		if danger != Vector3.INF and Creature._flat(danger - _burrows[i]).length() < d + 2.0:
			cost += 15.0
		if cost < best_cost:
			best_cost = cost
			best = i
	return best


func _go_under(all: Array[Creature], dt: float) -> void:
	_under_t -= dt
	var threat: Vector3 = _threat_near(14.0)
	for c in all:
		if c.hidden or c == _peeker or c == quarry or c.is_busy():
			continue
		var hole: Vector3 = _burrows[c.burrow] if c.burrow >= 0 else _burrows[0]
		c.goal = hole
		c.act = &"idle"
		if c.dist_to(hole) < 0.75:
			c.dive(true)
	if _peeker != null:
		_peek_t -= dt
		_peeker.act = &"alert"
		_peeker.gaze = threat if threat != Vector3.INF else world.hero_pos
		if threat != Vector3.INF or _peeker.is_dead:
			if not _peeker.is_dead:
				_peeker.say("alarm")
			_peeker = null
			_under_t = randf_range(8.0, 15.0)
		elif _peek_t <= 0.0:
			_peeker = null
			_alarmed = false
			for c in all:
				if c.hidden:
					c.dive(false)
				c.timer = randf_range(0.5, 4.0)
				c.pace = 0.0
	elif _under_t <= 0.0 and all.all(func(c: Creature) -> bool: return c.hidden):
		_peeker = all.pick_random()
		_peeker.dive(false)
		_peeker.pace = 0.0
		_peek_t = 3.0


func _threat_near(reach: float) -> Vector3:
	var p: Vector3 = world.hero_pos
	if p != Vector3.INF and Creature._flat(p - home).length() < reach * maxf(0.7, world.hero_loud) and world.hero_still_for() < 2.5:
		return p
	var foes := world.others(self, true, home, reach + 8.0)
	return foes[0].global_position if not foes.is_empty() else Vector3.INF


func hear(at: Vector3, _scary: bool) -> void:
	_alarm(at)


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	_alarm(by)


func on_death(who: Creature) -> void:
	if who == _peeker:
		_peeker = null
	if who == _guest:
		_guest = null
	if not living().is_empty():
		_alarm(who.global_position)


func set_awake(on: bool) -> void:
	super(on)
	for m in _mounds:
		m.visible = on
