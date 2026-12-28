class_name HeroPreviewViewport
extends SubViewportContainer

# Live 3D drag-to-orbit hero turntable preview (used in Main Menu Hero Creator
# and the In-World Wardrobe Mirror Locker). Renders hero_exile.glb with real-time
# HeroAppearance swaps, breathing idle animation, and ignited Lightsaber.

var _vp: SubViewport
var _world_root: Node3D
var _turntable: Node3D
var _model_root: Node3D
var _animator: HeroAnimator
var _saber: Lightsaber
var _cam: Camera3D
var _zoom_btn: Button
var _hint_lbl: Label

var _yaw_deg: float = 164.0
var _dragging: bool = false
var _closeup: bool = false
var _current_app: Dictionary = HeroAppearance.default_appearance()


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(260, 320)

	_vp = SubViewport.new()
	_vp.size = Vector2i(420, 520)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	_build_studio_stage()

	# Subtle zoom toggle pill in bottom-right corner
	_zoom_btn = Button.new()
	_zoom_btn.text = "Close-up"
	_zoom_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_zoom_btn.offset_left = -92.0
	_zoom_btn.offset_top = -34.0
	_zoom_btn.offset_right = -10.0
	_zoom_btn.offset_bottom = -8.0
	_zoom_btn.add_theme_font_size_override("font_size", 11)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.08, 0.075, 0.07, 0.86)
	bs.border_color = Color(0.92, 0.87, 0.79, 0.22)
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(5)
	_zoom_btn.add_theme_stylebox_override("normal", bs)
	_zoom_btn.add_theme_stylebox_override("hover", bs)
	_zoom_btn.add_theme_color_override("font_color", Color(0.93, 0.90, 0.85))
	_zoom_btn.pressed.connect(toggle_closeup)
	add_child(_zoom_btn)

	_hint_lbl = Label.new()
	_hint_lbl.text = "Drag to rotate"
	_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint_lbl.offset_left = 10.0
	_hint_lbl.offset_top = -28.0
	_hint_lbl.offset_right = 140.0
	_hint_lbl.offset_bottom = -8.0
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	_hint_lbl.add_theme_color_override("font_color", Color(0.76, 0.70, 0.62, 0.85))
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_lbl)

	set_appearance(_current_app)


func _build_studio_stage() -> void:
	_world_root = Node3D.new()
	_vp.add_child(_world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.38, 0.34)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.42
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-24.0, -32.0, 0.0)
	key.light_color = Color(1.0, 0.82, 0.60)
	key.light_energy = 2.1
	_world_root.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-16.0, 148.0, 0.0)
	rim.light_color = Color(0.48, 0.52, 0.96)
	rim.light_energy = 0.85
	_world_root.add_child(rim)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.position = Vector3(0.0, 1.08, 3.05)
	_cam.look_at_from_position(_cam.position, Vector3(0.0, 0.92, 0.0), Vector3.UP)
	_cam.current = true
	_world_root.add_child(_cam)

	_turntable = Node3D.new()
	_turntable.rotation_degrees = Vector3(0.0, _yaw_deg, 0.0)
	_world_root.add_child(_turntable)

	# Sculpted sandstone & brass studio pedestal plinth
	var plinth := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.64; pcyl.bottom_radius = 0.74; pcyl.height = 0.12; pcyl.radial_segments = 28
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.26, 0.22, 0.18)
	pmat.roughness = 0.82
	pcyl.material = pmat
	plinth.mesh = pcyl
	plinth.position = Vector3(0.0, -0.06, 0.0)
	_turntable.add_child(plinth)

	var brass_ring := MeshInstance3D.new()
	var tring := TorusMesh.new()
	tring.inner_radius = 0.63; tring.outer_radius = 0.66; tring.rings = 32; tring.ring_segments = 6
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.76, 0.58, 0.28); bmat.metallic = 0.72; bmat.roughness = 0.36
	tring.material = bmat
	brass_ring.mesh = tring
	brass_ring.position = Vector3(0.0, 0.0, 0.0)
	_turntable.add_child(brass_ring)

	var hero_scene := load("res://assets/models/characters/hero_exile.glb") as PackedScene
	if hero_scene != null:
		_model_root = hero_scene.instantiate() as Node3D
		_turntable.add_child(_model_root)
		_animator = HeroAnimator.new()
		_turntable.add_child(_animator)
		_animator.setup(_model_root)
		_animator.update_locomotion(&"idle")

		var skels := _model_root.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			var att := BoneAttachment3D.new()
			att.bone_name = "WeaponSocket.R"
			(skels[0] as Skeleton3D).add_child(att)
			_saber = Lightsaber.new()
			att.add_child(_saber)
			_saber.set_ignited(true, true)


func set_appearance(appearance_raw: Variant) -> void:
	_current_app = HeroAppearance.sanitize(appearance_raw)
	if _model_root != null:
		HeroAppearance.apply_to_model(_model_root, _current_app, 1)
	if _saber != null:
		var kcol: Color = AccountStore.get_kyber_color(str(_current_app["kyber_id"]))
		_saber.blade_color = kcol
		if _saber.blade_mat != null:
			_saber.blade_mat.set_shader_parameter("blade_color", Vector3(kcol.r, kcol.g, kcol.b))
		if _saber.glow_light != null:
			_saber.glow_light.light_color = kcol
		if _saber.trail != null:
			_saber.trail.set_color(kcol)


func set_closeup(on: bool) -> void:
	_closeup = on
	if _zoom_btn != null:
		_zoom_btn.text = "Full body" if _closeup else "Close-up"


func toggle_closeup() -> void:
	set_closeup(not _closeup)


func set_yaw_deg(deg: float) -> void:
	_yaw_deg = deg
	if _turntable != null:
		_turntable.rotation_degrees.y = _yaw_deg


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_closeup(true)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_closeup(false)
	elif event is InputEventMouseMotion and _dragging:
		_yaw_deg += (event as InputEventMouseMotion).relative.x * 0.72
		if _turntable != null:
			_turntable.rotation_degrees.y = _yaw_deg


func _process(delta: float) -> void:
	if _cam == null:
		return
	var target_pos: Vector3 = Vector3(0.0, 1.54, 1.32) if _closeup else Vector3(0.0, 1.08, 3.05)
	var target_look: Vector3 = Vector3(0.0, 1.48, 0.0) if _closeup else Vector3(0.0, 0.92, 0.0)
	_cam.position = _cam.position.lerp(target_pos, 1.0 - exp(-9.0 * delta))
	_cam.look_at(target_look, Vector3.UP)
	if not _dragging and _turntable != null:
		_turntable.rotation_degrees.y = lerp(_turntable.rotation_degrees.y, _yaw_deg, 1.0 - exp(-10.0 * delta))
