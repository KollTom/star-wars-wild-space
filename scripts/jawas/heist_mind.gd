class_name HeistMind
extends CreatureGroup
# A theft: three Jawas carry goods from somebody's store to their sled and make off with it. Whoever runs at them makes
# them drop what they have; whoever reaches the sled can take the goods back. Nobody has to. They only shoot when hurt.
# Lives in CreatureWorld like an animal group of a mission (key "heist"), so friends see it and can help.

enum {LOADING, FLEEING, OVER}
enum {AT_STORE, CARRIED, LOST, ON_SLED, WITH_HERO, BACK, GONE}  # where a piece of the goods is

const PIECES := 3
const SCARE := 9.0         # a hero this close makes them drop the goods
const SLED_SPEED := 6.2    # a hero sprints 9.2
const FLEE_TIME := 75.0
const LIES := 360.0        # seconds until somebody else has picked up what lies around
const PATIENCE := 1200.0   # and until nobody waits for the goods any more
const SHAPES: Array = [["CrateCommon", 0.62], ["CrateCommon", 0.5], ["CrateRare", 0.5]]

var phase := LOADING
var place := ""            # whose goods, e.g. "the Dune Oasis"
var store := Vector3.ZERO  # where they were taken from
var sled: Node3D
var piece: Array = [AT_STORE, AT_STORE, AT_STORE]
var spot: Array = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]  # of the ones that lie around
var holder: Array = [-1, -1, -1]  # the peer whose hero has it
var time := 0.0            # in this phase
var alarmed := false       # has seen a hero

var _crates: Array[Node3D] = []
var _boxes: Array[CollisionShape3D] = []
var _heading := Vector3.FORWARD
var _speed := 0.0
var _hum: AudioStreamPlayer3D
var _sled_to := Vector3.ZERO
var _sled_yaw := 0.0


var state: Array:  # shared with friends
	get:
		return [phase, place, store, sled.global_position, sled.rotation.y, piece, spot, holder, alarmed]
	set(v):
		if v == null or v.size() < 9:
			return
		var off: Vector3 = Vector3(roundf((home.x - v[2].x) / 1440.0), 0.0, roundf((home.z - v[2].z) / 1440.0)) * 1440.0
		phase = v[0]
		place = v[1]
		store = v[2] + off
		_sled_to = v[3] + off
		_sled_yaw = v[4]
		if sled.global_position.distance_to(_sled_to) > 12.0:
			sled.global_position = _sled_to
			sled.rotation.y = _sled_yaw
		piece = v[5].duplicate()
		spot = v[6].map(func(p: Vector3) -> Vector3: return p + off)
		holder = v[7].duplicate()
		alarmed = v[8]


func setup(a_world: CreatureWorld, a_habitat: Dictionary) -> void:
	world = a_world
	habitat = a_habitat
	kind = CreatureCatalog.SPECIES["jawa"]
	home = Vector3(habitat["home"].x, 0.0, habitat["home"].y)
	store = home
	sled = Node3D.new()
	sled.name = "JawaSled"
	world.add_child(sled)
	var model: Node = (load(Sandcrawler.MODEL) as PackedScene).instantiate()
	for n: Node in model.get_children():
		if String(n.name).begins_with("sled__"):
			model.remove_child(n)
			n.owner = null
			sled.add_child(n)
			Sandcrawler.dress(n as MeshInstance3D)
			_solid(sled, (n as MeshInstance3D).mesh.create_trimesh_shape(), (n as Node3D).transform)
	model.free()
	_hum = AudioStreamPlayer3D.new()
	var loop := (load(CreatureCatalog.SOUNDS + "sandcrawler_engine.wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_hum.stream = loop
	_hum.bus = &"SFX"
	_hum.unit_size = 4.0
	_hum.max_distance = 70.0
	_hum.pitch_scale = 2.4
	sled.add_child(_hum)
	for i in PIECES:
		var c: Node3D = PropModels.make(SHAPES[i][0])
		c.scale = Vector3.ONE * float(SHAPES[i][1])
		world.add_child(c)
		var around := AABB()
		for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false) + ([c] if c is MeshInstance3D else []):
			var b: AABB = (c.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			around = b if around.size == Vector3.ZERO else around.merge(b)
		var box := BoxShape3D.new()
		box.size = around.size
		_boxes.append(_solid(c, box, Transform3D(Basis(), around.get_center())))
		_crates.append(c)
	for i in PIECES:
		var k: Dictionary = kind.duplicate()
		k["pitch"] = [0.95, 1.06, 1.14][i]
		k["run"] = 6.4
		k["charge"] = 6.4
		k["wake"] = 260.0
		var j := Jawa.new()
		world.add_child(j)
		j.setup(world, self, k, false, [0.2, 0.9, 0.5][i])
		members.append(j)
		j.set_awake(false)
	kind = members[0].kind


# Layer 4 stops heroes and bolts; on layer 1 the sled would take itself for the ground
func _solid(on: Node3D, shape: Shape3D, at: Transform3D) -> CollisionShape3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 1 << 3
	body.collision_mask = 0
	var s := CollisionShape3D.new()
	s.shape = shape
	s.transform = at
	body.add_child(s)
	on.add_child(body)
	return s


## Called by our own game: lays the goods out. The sled stands on the side that leads away.
func begin(a_place: String, at: Vector3, sled_at: Vector3) -> void:
	place = a_place
	store = at
	home = at
	for i in PIECES:
		spot[i] = _ground(at + Vector3.FORWARD.rotated(Vector3.UP, i * 2.1) * 0.95)
		members[i].place(_ground(at + Vector3.FORWARD.rotated(Vector3.UP, i * 2.1 + 1.0) * 1.9))
		members[i].timer = 7.0 + i * 5.0
	sled.global_position = _ground(sled_at)
	_heading = Creature._flat(sled_at - at).normalized()
	sled.rotation.y = atan2(-_heading.x, -_heading.z)
	_sled_to = sled.global_position
	_sled_yaw = sled.rotation.y
	set_awake(true)


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, world.ground_y(p), p.z)


func free_things() -> void:
	sled.queue_free()
	for c in _crates:
		c.queue_free()


func settle() -> void:
	pass


func set_awake(on: bool) -> void:
	awake = on
	asleep_for = 0.0
	for c in members:
		c.set_awake(on and not (c.is_dead and c.dead_for > 25.0))


func shift(offset: Vector3) -> void:
	super(offset)
	store += offset
	sled.global_position += offset
	_sled_to += offset
	for i in PIECES:
		spot[i] += offset


## Where the thieves are now, for waking and the map
func centre() -> Vector3:
	return sled.global_position


func _stow(i: int) -> Vector3:
	return sled.global_transform * Vector3([-0.38, 0.38, 0.0][i], 0.30 if i < 2 else 0.68, [0.1, 0.25, 0.2][i])


func think(dt: float) -> void:
	time += dt
	if phase == OVER:
		return
	var hero: Vector3 = world.hero_pos
	var near: bool = hero != Vector3.INF and world.hero_loud > 0.4
	# A hero close by: they see it, and those next to it let go of everything
	for i in members.size():
		var j := members[i] as Jawa
		if j.is_dead:
			_drop(i, j.global_position)
			continue
		if near and j.dist_to(hero) < (SCARE if not alarmed else 5.0) and world.hero_speed + world.speeder_speed > 2.0:
			if _drop(i, j.global_position):
				j.say("hurt")
			if not alarmed:
				_alarm()
	if near and not alarmed and world.hero_loud >= 1.0 and Creature._flat(hero - store).length() < 16.0:
		_alarm()
	match phase:
		LOADING:
			_think_loading()
		FLEEING:
			_think_fleeing(dt)
	var open: bool = false
	for i in PIECES:
		open = open or not piece[i] in [BACK, GONE] and not (phase == FLEEING and piece[i] == AT_STORE)  # never stolen
	if not open:
		_set_phase(OVER)


func _alarm() -> void:
	alarmed = true
	var j := nearest(world.hero_pos, living())
	if j != null:
		j.say("alarm")
	_set_phase(FLEEING)


func _set_phase(p: int) -> void:
	if phase != p:
		phase = p
		time = 0.0


func _drop(who: int, at: Vector3) -> bool:
	if piece[who] != CARRIED:
		return false
	piece[who] = LOST
	spot[who] = _ground(at)
	(members[who] as Jawa).carry(false)
	return true


func _think_loading() -> void:
	var left := 0
	for i in members.size():
		var j := members[i] as Jawa
		if j.is_dead:
			continue
		if piece[i] == AT_STORE:
			left += 1
			j.timer -= CreatureWorld.THINK
			j.gaze = spot[i]
			j.act = &"graze"
			j.pace = 0.0
			if j.timer <= 0.0:
				piece[i] = CARRIED
				j.carry(true)
				j.say("ya", 0.8)
		elif piece[i] == CARRIED:
			left += 1
			j.act = &"idle"
			j.go_out(sled.global_position - sled.global_basis.z * -2.3, 3.2)
			if j.dist_to(sled.global_position) < 2.9:
				_load(i, j)
		else:
			j.act = &"alert"
			j.gaze = store
			j.pace = 0.0
	if left == 0 or time > 60.0:
		_set_phase(FLEEING)


func _load(i: int, j: Jawa) -> void:
	piece[i] = ON_SLED
	j.carry(false)


func _think_fleeing(_dt: float) -> void:
	var hero: Vector3 = world.hero_pos
	var loaded: bool = piece.has(ON_SLED) or piece.has(CARRIED)
	var far: bool = hero == Vector3.INF or Creature._flat(hero - sled.global_position).length() > 130.0
	if (far and time > 20.0) or time > FLEE_TIME:  # got away with what they still have
		for i in PIECES:
			if piece[i] in [ON_SLED, CARRIED, AT_STORE]:
				piece[i] = GONE if piece[i] != AT_STORE else BACK
		for j: Jawa in living():
			if j.dist_to(world.eye) > 60.0:
				j.visible = false
	for i in PIECES:
		if piece[i] == LOST and time > LIES or piece[i] == WITH_HERO and time > PATIENCE:
			piece[i] = GONE
	for i in members.size():
		var j := members[i] as Jawa
		if j.is_dead:
			continue
		j.act = &"idle"
		if j.armed and j.shot_cd <= 0.0 and hero != Vector3.INF and j.dist_to(hero) < 16.0 and j.sees(hero + Vector3.UP):
			j.shot_cd = randf_range(2.6, 4.4)
			j.strike(world.hero)
			continue
		var away: Vector3 = _heading
		if loaded:
			var beside: Vector3 = sled.global_transform * Vector3([-1.7, 1.7, 0.0][i], 0.0, [0.4, 0.2, 3.0][i])
			j.go_out(beside + _heading * 2.0, 6.4)
			if piece[i] == CARRIED and j.dist_to(sled.global_position) < 2.9:
				_load(i, j)
		else:
			if hero != Vector3.INF:
				away = Creature._flat(j.global_position - hero).normalized()
			j.go_out(world.open_spot(j.global_position, away.rotated(Vector3.UP, (i - 1) * 0.5), 22.0), 6.4)


## Every frame, for the sled and the goods. Called by JawaKeeper
func update(delta: float) -> void:
	_hum.playing = phase == FLEEING and _speed > 0.3 or phase == LOADING and sled.global_position.distance_to(world.eye) < 70.0
	if owner_id == 0:
		_steer_sled(delta)
	else:
		_sled_to.y = world.height(_sled_to.x, _sled_to.z) if _sled_to == Vector3.ZERO else _sled_to.y
		var t: float = 1.0 - exp(-8.0 * delta)
		_speed = sled.global_position.distance_to(_sled_to) * 8.0
		sled.global_position = sled.global_position.lerp(_sled_to, t)
		sled.rotation.y = lerp_angle(sled.rotation.y, _sled_yaw, t)
	for i in PIECES:
		var c: Node3D = _crates[i]
		c.visible = piece[i] in [AT_STORE, LOST, ON_SLED] and sled.visible
		_boxes[i].disabled = not c.visible
		match int(piece[i]):
			ON_SLED:
				c.global_transform = Transform3D(sled.global_basis.scaled(Vector3.ONE * float(SHAPES[i][1])), _stow(i))
			AT_STORE, LOST:
				c.global_position = spot[i]


func _steer_sled(delta: float) -> void:
	var drives: bool = phase == FLEEING and piece.has(ON_SLED)
	var hero: Vector3 = world.hero_pos
	if drives and alarmed and hero != Vector3.INF and world.hero_reachable and Creature._flat(hero - sled.global_position).length() < 3.6:
		drives = false  # caught: they let go of it
	_speed = move_toward(_speed, SLED_SPEED if drives else 0.0, delta * (3.0 if drives else 7.0))
	var p: Vector3 = sled.global_position
	if _speed > 0.05:
		if Engine.get_physics_frames() % 12 == 0:
			var away: Vector3 = _heading
			if hero != Vector3.INF and Creature._flat(hero - p).length() < 60.0:
				away = (_heading + Creature._flat(p - hero).normalized() * 0.5).normalized()
			var to: Vector3 = world.open_spot(p, away, 11.0) - p
			if Creature._flat(to).length() > 1.0:
				_heading = _heading.slerp(Creature._flat(to).normalized(), 0.35).normalized() if _heading.dot(Creature._flat(to).normalized()) > -0.95 else Creature._flat(to).normalized()
		var q: Vector3 = p + _heading * _speed * delta
		if absf(world.height(q.x, q.z) - world.height(p.x, p.z)) < _speed * delta * 1.1 + 0.02:
			p = q
		sled.rotation.y = lerp_angle(sled.rotation.y, atan2(-_heading.x, -_heading.z), 1.0 - exp(-4.0 * delta))
	p.y = lerpf(p.y, world.ground_y(p, p.y) + 0.22 + sin(Time.get_ticks_msec() * 0.003) * 0.04, 1.0 - exp(-10.0 * delta))
	sled.global_position = p


## The piece the hero can take now: [index, distance, text] or nothing
func to_take(at: Vector3) -> Array:
	var best: Array = []
	for i in PIECES:
		var from: Vector3 = spot[i] if piece[i] == LOST else sled.global_position
		if piece[i] == LOST or piece[i] == ON_SLED and _speed < 7.0:
			var d: float = from.distance_to(at)
			if d < (2.4 if piece[i] == LOST else 3.8) and (best.is_empty() or d < float(best[1])):
				best = [i, d, "Pick up the stolen goods" if piece[i] == LOST else "Take the goods from the sled"]
	return best


func take(i: int, peer: int) -> void:
	world.claim(self)
	if not alarmed:
		_alarm()
	piece[i] = WITH_HERO
	holder[i] = peer


## All that this hero carries goes back to the owner. Returns how many
func give_back(peer: int) -> int:
	world.claim(self)
	var n := 0
	for i in PIECES:
		if piece[i] == WITH_HERO and holder[i] == peer:
			piece[i] = BACK
			n += 1
	return n


func carried_by(peer: int) -> int:
	var n := 0
	for i in PIECES:
		n += int(piece[i] == WITH_HERO and holder[i] == peer)
	return n


func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	if Creature._flat(by - world.hero_pos).length() > 3.0:
		return
	CrawlerMind.hold_grudge()
	if not alarmed:
		_alarm()
	for j: Jawa in living():
		if not j.armed:
			j.arm(true)
			j.shot_cd = randf_range(1.0, 2.5)


func hear(at: Vector3, scary: bool) -> void:
	if scary and not alarmed and phase == LOADING and Creature._flat(at - store).length() < 45.0:
		_alarm()
