class_name ShipTurretStation
extends Node3D

# Multi-crew starship turret station mounted on supported ships (YT-1300, Firespray, U-Wing, Outrigger).
# Supports 360° yaw + hemisphere-clamped pitch, unobstructed gunner Camera3D, rapid alternating lasers,
# and remote co-op sync (apply_remote_aim / spawn_visual_bolt).

signal turret_fired(seat_idx: int, origin: Vector3, dir: Vector3)

const FOV_DEFAULT: float = 74.0
const FOV_ZOOM_MIN: float = 14.0
const FOV_ZOOM_MAX: float = 38.0
const FOV_ZOOM_DEFAULT: float = 19.0

var seat_idx: int = 0
var seat_label: String = "Turret"
var hemisphere_dir: int = 1  # +1 dorsal (upward), -1 ventral (downward)
var is_active: bool = false
var is_zoomed: bool = false
var aim_yaw: float = 0.0
var aim_pitch: float = 0.18

var _zoom_fov: float = FOV_ZOOM_DEFAULT
var _yaw_pivot: Node3D
var _pitch_pivot: Node3D
var _gun_cam: Camera3D
var _chair: MeshInstance3D  # not where the gunners sit inside the ship
var _fire_cd: float = 0.0
var _barrel_side: int = 1


func _ready() -> void:
	_yaw_pivot = Node3D.new()
	_yaw_pivot.name = "TurretYawPivot"
	add_child(_yaw_pivot)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.28, 0.30, 0.34)
	ring_mat.metallic = 0.72
	ring_mat.roughness = 0.42

	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.65
	rm.bottom_radius = 0.72
	rm.height = 0.22
	rm.radial_segments = 12
	rm.material = ring_mat
	ring.mesh = rm
	_yaw_pivot.add_child(ring)

	_pitch_pivot = Node3D.new()
	_pitch_pivot.name = "TurretPitchPivot"
	_pitch_pivot.position = Vector3(0.0, 0.28 * float(hemisphere_dir), 0.0)
	_yaw_pivot.add_child(_pitch_pivot)

	for sx in [-0.36, 0.36]:
		var barrel := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.055
		bm.bottom_radius = 0.075
		bm.height = 1.95
		bm.radial_segments = 8
		bm.material = ring_mat
		barrel.mesh = bm
		barrel.position = Vector3(sx, 0.0, -0.95)
		barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_pitch_pivot.add_child(barrel)

	_gun_cam = Camera3D.new()
	_gun_cam.name = "TurretCamera"
	_gun_cam.fov = 74.0
	_gun_cam.near = 0.1
	_gun_cam.far = 2200.0
	_gun_cam.cull_mask &= ~(1 << 2)  # not the gunner's own body and chair
	_gun_cam.position = Vector3(0.0, 0.92 * float(hemisphere_dir), 0.42)
	_pitch_pivot.add_child(_gun_cam)
	_apply_aim_angles()


func configure(idx: int, spec: Dictionary) -> void:
	seat_idx = idx
	seat_label = str(spec.get("label", "Turret %d" % (idx + 1)))
	hemisphere_dir = int(spec.get("dir", 1))
	position = spec.get("pos", Vector3(0.0, 2.2, 0.0))
	aim_pitch = deg_to_rad(12.0 if hemisphere_dir >= 0 else -12.0)
	if _pitch_pivot != null:
		_pitch_pivot.position = Vector3(0.0, 0.28 * float(hemisphere_dir), 0.0)
	if _gun_cam != null:
		_gun_cam.position = Vector3(0.0, 0.92 * float(hemisphere_dir), 0.42)
	if bool(spec.get("chair", false)):
		_chair = CrewSeats.chair(CrewSeats.GUNNER)
		_yaw_pivot.add_child(_chair)
		# The yoke the gunner holds, between the knees
		for bar: Array in [[0.40, Vector3(0.0, 0.34, -0.44), 90.0], [0.80, Vector3(0.0, -0.05, -0.46), 0.0]]:
			var rod := MeshInstance3D.new()
			var tube := CylinderMesh.new()
			tube.top_radius = 0.022
			tube.bottom_radius = 0.022
			tube.height = bar[0]
			tube.radial_segments = 10
			tube.material = _chair.mesh.surface_get_material(0)
			rod.mesh = tube
			rod.position = bar[1]
			rod.rotation_degrees.z = bar[2]
			_chair.add_child(rod)
	_apply_aim_angles()


func get_camera() -> Camera3D:
	return _gun_cam


func set_active(active: bool) -> void:
	is_active = active
	if _chair != null:
		for part: VisualInstance3D in [_chair] + _chair.get_children():
			part.layers = 1 << 2 if active else 1
	if not active:
		is_zoomed = false
		_zoom_fov = FOV_ZOOM_DEFAULT
		if _gun_cam != null:
			_gun_cam.fov = FOV_DEFAULT
	if _gun_cam != null:
		_gun_cam.current = active


func get_zoom_factor() -> float:
	var fov_now: float = _gun_cam.fov if _gun_cam != null else FOV_DEFAULT
	return FOV_DEFAULT / maxf(10.0, fov_now)


func set_zoomed(zoomed: bool) -> void:
	is_zoomed = zoomed
	if _gun_cam != null and not is_inside_tree():
		_gun_cam.fov = _zoom_fov if is_zoomed else FOV_DEFAULT


func clamp_pitch(p_rad: float) -> float:
	if hemisphere_dir >= 0:
		return clampf(p_rad, deg_to_rad(-12.0), deg_to_rad(82.0))
	return clampf(p_rad, deg_to_rad(-82.0), deg_to_rad(12.0))


func apply_remote_aim(yaw_rad: float, pitch_rad: float) -> void:
	aim_yaw = yaw_rad
	aim_pitch = clamp_pitch(pitch_rad)
	_apply_aim_angles()


func _apply_aim_angles() -> void:
	if _yaw_pivot != null:
		_yaw_pivot.rotation.y = aim_yaw
	if _pitch_pivot != null:
		_pitch_pivot.rotation.x = aim_pitch


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not get_tree().paused and not DisplayServer.get_name().begins_with("headless") and not GameSettings.mouse_captured():
				GameSettings.capture_mouse_if_focused()
		elif is_zoomed and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_fov = clampf(_zoom_fov - 3.5, FOV_ZOOM_MIN, FOV_ZOOM_MAX)
			return
		elif is_zoomed and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_fov = clampf(_zoom_fov + 3.5, FOV_ZOOM_MIN, FOV_ZOOM_MAX)
			return
	if event.is_action_pressed("block_deflect"):
		is_zoomed = true
		AudioDirector.play_sfx("ui_click", -8.0, 0.04, 1.35)
		return
	elif event.is_action_released("block_deflect"):
		is_zoomed = false
		return
	if event is InputEventMouseMotion and GameSettings.mouse_captured():
		var mm := event as InputEventMouseMotion
		var fov_scale: float = (_gun_cam.fov / FOV_DEFAULT) if _gun_cam != null else 1.0
		var sens: float = 0.0042 * (GameSettings.flight_sensitivity if GameSettings != null else 1.0) * maxf(0.16, fov_scale)
		var inv_y: float = -1.0 if (GameSettings != null and GameSettings.flight_invert_y) else 1.0
		aim_yaw = fmod(aim_yaw - mm.screen_relative.x * sens + PI, TAU) - PI
		aim_pitch = clamp_pitch(aim_pitch - mm.screen_relative.y * sens * inv_y)
		_apply_aim_angles()
	elif event.is_action_pressed("attack_primary") and not event.is_echo() and GameSettings.mouse_captured():
		fire_turret()


func _physics_process(delta: float) -> void:
	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)
	if _gun_cam != null:
		var target_fov: float = _zoom_fov if (is_active and is_zoomed) else FOV_DEFAULT
		_gun_cam.fov = lerpf(_gun_cam.fov, target_fov, 1.0 - exp(-12.0 * delta))
	if is_active and Input.is_action_pressed("attack_primary") and GameSettings.mouse_captured():
		fire_turret()


func fire_turret() -> bool:
	if _fire_cd > 0.0:
		return false
	_fire_cd = 0.14
	_barrel_side = -_barrel_side
	var dir: Vector3 = -_pitch_pivot.global_basis.z if _pitch_pivot != null else -global_basis.z
	var side_vec: Vector3 = _pitch_pivot.global_basis.x if _pitch_pivot != null else global_basis.x
	var origin: Vector3 = (_pitch_pivot.global_position if _pitch_pivot != null else global_position) + side_vec * (0.36 * float(_barrel_side)) + dir * 2.1
	spawn_visual_bolt(origin, dir, true)
	AudioDirector.play_sfx("ship_laser", -3.0, 0.08, 1.15)
	turret_fired.emit(seat_idx, origin, dir)
	FightSync.tell_shot("turret", origin, dir, seat_idx)
	return true


func spawn_visual_bolt(origin: Vector3, dir: Vector3, deal_damage: bool = false) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	var bolt := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.16
	bm.bottom_radius = 0.16
	bm.height = 6.2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.62, 0.20)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.56, 0.16)
	mat.emission_energy_multiplier = 4.5
	bm.material = mat
	bolt.mesh = bm
	get_tree().current_scene.add_child(bolt)
	bolt.global_position = origin
	bolt.look_at(origin + dir, Vector3.UP)
	bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var best_hit: Node3D = null
	var best_dist: float = 340.0
	var owner_ship := get_parent() as Node3D
	var is_heavy: bool = (owner_ship is SixDofShip and bool((owner_ship as SixDofShip).ship_spec.get("capital_class", false)))
	if deal_damage:
		var targets: Array = get_tree().get_nodes_in_group("targetable_ships")
		if targets.is_empty():
			targets = get_tree().get_nodes_in_group("enemy_starfighters")
		for node in targets:
			var e := node as Node3D
			if e == null or e == owner_ship or not e.visible:
				continue
			if e.get("is_dead") == true:
				continue
			var rel: Vector3 = e.global_position - origin
			var proj: float = rel.dot(dir)
			if proj < 0.0 or proj > best_dist:
				continue
			var hit_r: float = float(e.get("hit_radius")) if e.get("hit_radius") != null else 8.5
			if (rel - dir * proj).length() <= hit_r:
				best_dist = proj
				best_hit = e
	var end_p: Vector3 = origin + dir * (best_dist if best_hit != null else 260.0)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", end_p, maxf(0.06, best_dist / 330.0))
	tw.tween_callback(func() -> void:
		if best_hit != null and is_instance_valid(best_hit):
			var dmg_v: float = 54.0 if is_heavy else 26.0
			if best_hit.has_method("receive_projectile_hit"):
				best_hit.call("receive_projectile_hit", dmg_v, end_p, "heavy_cannon" if is_heavy else "fighter_laser")
			elif best_hit.has_method("apply_damage"):
				best_hit.call("apply_damage", dmg_v)
			GameEvents.hit_confirmed.emit(false)
		bolt.queue_free())
