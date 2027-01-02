class_name PetMind
extends CreatureGroup

# A tamed animal without its rider: follows the hero, or waits where it was told to. Nothing can hurt it.
# In co-op friends see it as a guest that only its owner's game moves.

enum { FOLLOW, STAY }

const HEEL := 6.0

var state := FOLLOW
var tired := false  # lies down until it can be ridden again

var _idle_t := 0.0
var _stuck_t := 0.0
var _stuck_at := Vector3.ZERO


func setup(a_world: CreatureWorld, a_habitat: Dictionary) -> void:
	super(a_world, a_habitat)
	members[0].health.invulnerable = true
	asleep_for = 0.0  # it has its place already


func settle() -> void:
	pass


func shift(offset: Vector3) -> void:
	super(offset)
	_stuck_at += offset


func think(dt: float) -> void:
	var c: Creature = members[0]
	c.pace = 0.0
	c.gaze = Vector3.INF
	_idle_t += dt
	var gap: float = c.dist_to(world.hero_pos) if world.hero_pos != Vector3.INF else INF
	if tired:
		c.act = &"rest"
	elif state == FOLLOW and world.hero_reachable and gap > HEEL and gap < 90.0:
		_idle_t = 0.0
		_follow(c, gap, dt)
	else:
		# Looks up, then eats, then lies down
		c.act = &"idle" if _idle_t < 6.0 else (&"graze" if _idle_t < 45.0 else &"rest")
		if gap < 12.0 and _idle_t < 6.0:
			c.gaze = world.hero_pos


func _follow(c: Creature, gap: float, dt: float) -> void:
	c.goal = world.hero_pos + Creature._flat(c.global_position - world.hero_pos).normalized() * (HEEL - 2.0)
	c.pace = clampf(float(kind["walk"]) * 1.4 + (gap - HEEL) * 0.8, 0.0, float(kind["charge"]))
	# Behind something it cannot climb: finds its way while nobody is looking
	if c.dist_to(_stuck_at) > 1.5:
		_stuck_at = c.global_position
		_stuck_t = 0.0
	_stuck_t += dt
	if _stuck_t > 5.0 and gap > 14.0 and not in_view(c.global_position):
		come(12.0)


## Appears this far behind the hero, wherever it was
func come(dist: float) -> void:
	members[0].place(spot_behind(world, dist))
	_stuck_t = 0.0
	_idle_t = 0.0


func in_view(at: Vector3) -> bool:
	var cam := world.get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(at + Vector3.UP)


static func spot_behind(zoo: CreatureWorld, dist: float) -> Vector3:
	var back: Vector3 = Creature._flat(zoo.get_viewport().get_camera_3d().global_basis.z)
	return zoo.open_spot(zoo.hero.global_position, back if back.length() > 0.1 else Vector3.BACK, dist, true)
