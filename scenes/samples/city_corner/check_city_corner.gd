extends SceneTree
# Walks the real hero through the sample with simulated input and checks the fall respawn.
# Run: godot --headless --fixed-fps 60 --path <project> -s res://scenes/samples/city_corner/check_city_corner.gd

const ROUTES := {
	"wide stairs, arch, terrace": [Vector3(-4, 0, 0), Vector3(-4, 5, -14.5), Vector3(-4.4, 5, -21), Vector3(-3, 5, -14.2), Vector3(1, 5, -13), Vector3(3, 5, -8.5)],
	"bridge and pad": [Vector3(-6, 0, 1), Vector3(6.5, 0, 1.2), Vector3(11, 0, 1.5), Vector3(18.8, 0, 1.5), Vector3(20.5, 0, -1.5)],
	"lower stairs, overlook": [Vector3(-3, 0, 20.1), Vector3(5, -2.6, 20.1), Vector3(12, -2.6, 25), Vector3(5, -2.6, 20.1), Vector3(-3, 0, 20.1)],
}
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var s := (load("res://scenes/samples/city_corner/city_corner.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(s)
	current_scene = s
	var hero: CharacterBody3D = s.hero  # untyped on purpose: autoloads load after this script
	for name: String in ROUTES:
		hero.respawn_at_start()
		await _frames(30)
		var ok := true
		for target: Vector3 in ROUTES[name]:
			ok = ok and await _walk_to(hero, target)
		_report(ok, name)
	hero.global_position = Vector3(14.5, 1.0, 13.0)
	var lowest := 0.0
	for i in 900:
		await physics_frame
		lowest = minf(lowest, hero.global_position.y)
		if lowest < -15.0 and hero.global_position.y > -1.0:
			break
	await _frames(30)
	_report(lowest < -15.0 and hero.global_position.distance_to(s.SPAWN) < 1.5, "fall into the canyon (to %.0f m) and respawn" % lowest)
	quit(_failed)


func _walk_to(hero: CharacterBody3D, target: Vector3) -> bool:
	Input.action_press("move_forward")
	var done := false
	for i in 900:
		var to := target - hero.global_position
		if Vector2(to.x, to.z).length() < 0.5:
			done = absf(to.y) < 0.6
			break
		hero._yaw = atan2(-to.x, -to.z)
		await physics_frame
	Input.action_release("move_forward")
	if not done:
		print("  stopped at ", hero.global_position, " on the way to ", target)
	return done


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _report(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed += 0 if ok else 1
