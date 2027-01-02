class_name BedRest
extends CanvasLayer

# Five seconds in bed: the view lies down, two eyelids close and open again, and the hero wakes a little healthier.

const HEAL := 20.0
const LIE_DOWN := 1.0
const CLOSE := 1.0
const ASLEEP := 1.2
const OPEN := 1.0
const GET_UP := 0.8

var _hero: HeroController
var _cam: Camera3D
var _lids: Array[ColorRect] = []


static func start(hero: HeroController, bed: Node3D) -> BedRest:
	if hero.process_mode == Node.PROCESS_MODE_DISABLED or hero.health.is_dead:
		return null
	var rest := BedRest.new()
	rest._hero = hero
	hero.get_tree().root.add_child(rest)
	rest._lie_down(bed)
	return rest


func _lie_down(bed: Node3D) -> void:
	layer = 90
	for top in [true, false]:
		var lid := ColorRect.new()
		lid.color = Color(0.01, 0.005, 0.01)
		lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lid.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(lid)
		_lids.append(lid)
	_set_lids(0.0)
	var view: Camera3D = _hero.get_active_camera()
	_cam = Camera3D.new()
	_cam.fov = view.fov
	bed.add_child(_cam)
	_cam.global_transform = view.global_transform
	_cam.current = true
	_hero.visible = false
	_hero.velocity = Vector3.ZERO
	_hero.process_mode = Node.PROCESS_MODE_DISABLED
	_hero.health.damaged.connect(_on_hurt)
	var pillow := Transform3D(Basis.looking_at(Vector3(0.0, 0.55, 1.0)), Vector3(0.0, 0.72, -0.72))
	var from: Transform3D = _cam.transform
	var move := func(t: float) -> void: _cam.transform = from.interpolate_with(pillow, t)
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_method(move, 0.0, 1.0, LIE_DOWN)
	tw.tween_method(_set_lids, 0.0, 1.0, CLOSE)
	tw.tween_callback(_hero.health.heal.bind(HEAL))
	tw.tween_interval(ASLEEP)
	tw.tween_method(_set_lids, 1.0, 0.0, OPEN)
	tw.tween_method(move, 1.0, 0.0, GET_UP)
	tw.tween_callback(_finish)


func _set_lids(shut: float) -> void:
	_lids[0].anchor_bottom = shut * 0.5
	_lids[1].anchor_top = 1.0 - shut * 0.5


func _on_hurt(_amount: int, _crit: bool, _pos: Vector3, _source: String) -> void:
	_finish()


func _finish() -> void:
	if is_queued_for_deletion():
		return
	queue_free()


# Also runs when the scene goes away mid-rest, so the hero never stays frozen.
func _exit_tree() -> void:
	if is_instance_valid(_cam):
		_cam.queue_free()
	if is_instance_valid(_hero):
		_hero.health.damaged.disconnect(_on_hurt)
		_hero.process_mode = Node.PROCESS_MODE_INHERIT
		_hero.visible = true
		if _hero.is_inside_tree():
			_hero.sync_camera_preference()


func _input(event: InputEvent) -> void:
	if not event.is_action("pause_menu"):
		get_viewport().set_input_as_handled()
