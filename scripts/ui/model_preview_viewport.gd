class_name ModelPreviewViewport
extends SubViewportContainer

# Reusable /unslop 3D drag-to-orbit model preview widget for Shipyard & Vehicle Spawner terminals.
# Automatically computes combined AABB bounds so both a 3m speeder and a 185m Venator fill the frame cleanly.

var _vp: SubViewport
var _world_root: Node3D
var _pivot: Node3D
var _cam: Camera3D
var _model_inst: Node3D
var _hint_lbl: Label

var _yaw_deg: float = 34.0
var _pitch_deg: float = 14.0
var _dist: float = 12.0
var _dragging: bool = false
var _auto_spin: bool = true


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(220, 156)

	_vp = SubViewport.new()
	_vp.size = Vector2i(480, 260)
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	visibility_changed.connect(_sync_vp_active)
	call_deferred("_sync_vp_active")

	_world_root = Node3D.new()
	_vp.add_child(_world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.068, 0.072, 0.082)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.48)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32.0, -38.0, 0.0)
	key.light_color = Color(1.0, 0.88, 0.72)
	key.light_energy = 1.9
	_world_root.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-16.0, 145.0, 0.0)
	rim.light_color = Color(0.46, 0.68, 1.0)
	rim.light_energy = 1.15
	_world_root.add_child(rim)

	_pivot = Node3D.new()
	_world_root.add_child(_pivot)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.near = 0.08
	_cam.far = 1600.0
	_cam.current = true
	_world_root.add_child(_cam)

	_hint_lbl = Label.new()
	_hint_lbl.text = "Drag to orbit"
	_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint_lbl.offset_left = -88.0
	_hint_lbl.offset_top = -22.0
	_hint_lbl.offset_right = -8.0
	_hint_lbl.offset_bottom = -4.0
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.add_theme_font_size_override("font_size", 10)
	_hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.70, 0.74, 0.75))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_lbl)
	_apply_cam()


func show_glb(model_path: String) -> void:
	_clear_model()
	if model_path == "" or not ResourceLoader.exists(model_path):
		return
	var ps := load(model_path) as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return
	_mount_and_frame(inst)


func show_mesh(mesh: Mesh) -> void:
	_clear_model()
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_mount_and_frame(mi)


func _clear_model() -> void:
	if _model_inst != null:
		_model_inst.queue_free()
		_model_inst = null


func _mount_and_frame(node: Node3D) -> void:
	_model_inst = node
	if _pivot == null:
		return
	_pivot.add_child(_model_inst)
	var b := _compute_bounds(_model_inst)
	var center: Vector3 = b.get_center()
	_model_inst.position -= center
	var radius: float = maxf(0.6, b.size.length() * 0.5)
	_dist = radius * 2.55
	_cam.far = maxf(1600.0, _dist * 6.0)
	_yaw_deg = 34.0
	_pitch_deg = 16.0
	_auto_spin = true
	_apply_cam()


func _compute_bounds(root_n: Node3D) -> AABB:
	var has_b: bool = false
	var acc := AABB()
	var stack: Array[Node] = [root_n]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if mi.mesh != null:
				var ab: AABB = mi.get_aabb()
				var xf: Transform3D = _relative_xf(root_n, mi)
				for cx in 2:
					for cy in 2:
						for cz in 2:
							var p: Vector3 = xf * Vector3(
								ab.position.x + ab.size.x * float(cx),
								ab.position.y + ab.size.y * float(cy),
								ab.position.z + ab.size.z * float(cz)
							)
							if not has_b:
								acc = AABB(p, Vector3.ZERO)
								has_b = true
							else:
								acc = acc.expand(p)
		for ch in nd.get_children():
			stack.append(ch)
	return acc if has_b else AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))


func _relative_xf(ancestor: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _apply_cam() -> void:
	if _cam == null:
		return
	var yr: float = deg_to_rad(_yaw_deg)
	var pr: float = deg_to_rad(_pitch_deg)
	var pos := Vector3(
		sin(yr) * cos(pr) * _dist,
		sin(pr) * _dist,
		cos(yr) * cos(pr) * _dist
	)
	_cam.look_at_from_position(pos, Vector3.ZERO, Vector3.UP)


func _sync_vp_active() -> void:
	if _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if _auto_spin and not _dragging and is_visible_in_tree():
		_yaw_deg = fmod(_yaw_deg + delta * 18.0, 360.0)
		_apply_cam()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if _dragging:
				_auto_spin = false
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_yaw_deg -= mm.relative.x * 0.65
		_pitch_deg = clampf(_pitch_deg + mm.relative.y * 0.45, -45.0, 68.0)
		_apply_cam()
