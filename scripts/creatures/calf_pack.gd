class_name CalfPack
extends PackMind

# The massiffs around the lost calf. They circle her until somebody comes, and once driven off they never return.

var calf: Creature
var beaten := false


## Also when another game thinks for them
func is_beaten() -> bool:
	return beaten or state == RETREAT or living().is_empty()


func think(dt: float) -> void:
	var pack := living()
	if pack.is_empty():
		beaten = true
		return
	var prey: Vector3 = calf.global_position if is_instance_valid(calf) and calf.dist_to(home) < 40.0 else home  # in co-op a friend may have led her away
	if not beaten and fear <= 0.75 and state in [REST, ROAM]:  # also flee from shots that come from far away
		_spin += dt * 0.25
		for i in pack.size():
			var a: float = _spin + TAU * i / pack.size()
			pack[i].goal = prey + Vector3(cos(a), 0.0, sin(a)) * 5.0
			pack[i].pace = float(kind["walk"]) if pack[i].dist_to(pack[i].goal) > 0.8 else 0.0
			pack[i].act = &"alert"
			pack[i].gaze = prey
		if randf() < dt * 0.3:
			(pack.pick_random() as Creature).say("call")
		if _stranger_distance(pack) < SEE:
			_warn(pack)
		return
	super(dt)
	if state == RETREAT and not beaten:
		beaten = true
		habitat["territory"] = 0.0  # nobody is a stranger to them any more
		home = world.open_spot(home, Creature._flat(home - world.hero_pos), 90.0)


func _find_prey(_mid: Vector3) -> bool:
	return false


# As Jorru says: hurt one badly and all of them lose their courage
func on_hurt(who: Creature, by: Vector3) -> void:
	super(who, by)
	if who.health.hp < who.health.max_hp * 0.4:
		fear = 1.0
