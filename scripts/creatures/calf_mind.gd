class_name CalfMind
extends CreatureGroup

# Nila, the lost bantha calf of "The Smallest of the Herd". She cowers where the massiffs have cornered her, follows
# the hero home and then grazes there until MissionDirector lets her join her herd.

enum { LOST, FOLLOW, SAFE }

const HEEL := 4.5  # metres she keeps to the hero

var state := LOST

var _placed := false
var _scared_t := 0.0
var _call_t := 3.0
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO


func settle() -> void:
	if not _placed:
		_placed = true
		calf().place(home)
		calf().health.invulnerable = true  # the story needs her


func calf() -> Creature:
	return members[0]


func shift(offset: Vector3) -> void:
	super(offset)
	_stuck_at += offset


func back_to_start() -> void:
	state = LOST
	_placed = false
	if awake:
		settle()


func think(dt: float) -> void:
	var c: Creature = calf()
	_scared_t -= dt
	_call_t -= dt
	if _call_t <= 0.0:
		_call_t = randf_range(4.0, 7.0) if state == LOST else randf_range(9.0, 18.0)
		c.say("call")
	c.pace = 0.0
	match state:
		LOST:
			var wolves := world.others(self, true, c.global_position, 20.0)
			c.act = &"alert"
			c.gaze = nearest(c.global_position, wolves).global_position if not wolves.is_empty() else world.hero_pos
		FOLLOW:
			_follow(c, dt)
		SAFE:
			c.act = &"graze"
			c.gaze = Vector3.INF


func _follow(c: Creature, dt: float) -> void:
	c.gaze = world.hero_pos
	c.act = &"alert" if _scared_t > 0.0 else &"idle"
	if world.hero_pos == Vector3.INF or _scared_t > 0.0:
		return
	var gap: float = c.dist_to(world.hero_pos)
	if gap < HEEL:
		return
	c.goal = world.hero_pos + Creature._flat(c.global_position - world.hero_pos).normalized() * (HEEL - 1.5)
	c.pace = clampf(float(kind["walk"]) * 1.4 + (gap - HEEL) * 0.8, 0.0, float(kind["run"]))
	# Behind a rock or a ledge she cannot climb: she finds her way while nobody is looking
	if c.dist_to(_stuck_at) > 1.5:
		_stuck_at = c.global_position
		_stuck_t = 0.0
	_stuck_t += dt
	var cam := world.get_viewport().get_camera_3d()
	if _stuck_t > 5.0 and gap > 12.0 and world.hero_reachable and cam != null and not cam.is_position_in_frustum(c.global_position + Vector3.UP):
		c.place(world.open_spot(world.hero_pos, Creature._flat(cam.global_basis.z), 9.0))
		_stuck_t = 0.0


func hear(_at: Vector3, _scary: bool) -> void:
	_scared_t = 2.0


func on_hurt(_who: Creature, _by: Vector3) -> void:
	_scared_t = 2.0
