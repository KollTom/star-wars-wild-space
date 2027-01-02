extends SceneTree

const DEFAULT_ENV_SETTING := "rendering/environment/defaults/default_environment"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else ProjectSettings.get_setting("application/run/main_scene", "")
	var packed := load(path) as PackedScene if path != "" else null
	if packed == null:
		push_error("cannot load scene '%s'; pass one after --" % path)
		quit(1)
		return
	await process_frame
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame

	var problems := PackedStringArray()
	var cam: Camera3D = root.get_camera_3d()
	if cam == null:
		problems.append("no current Camera3D: add one, or set current = true on the one you want")

	var lights: Array = scene.find_children("*", "Light3D", true, false).filter(
			func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 0.0)
	var env: Environment = null
	var envs: Array = scene.find_children("*", "WorldEnvironment", true, false)
	if not envs.is_empty():
		env = (envs[0] as WorldEnvironment).environment
	if env == null and cam != null:
		env = cam.environment
	var default_env: String = ProjectSettings.get_setting(DEFAULT_ENV_SETTING, "")
	if env == null and default_env != "":
		env = load(default_env) as Environment
	var has_ambient: bool = ambient_present(env)
	if lights.is_empty() and not has_ambient:
		problems.append("nothing lights the meshes (no visible light, no ambient)")
	elif lights.is_empty():
		print("note: no visible light; meshes get only flat ambient light")
	if env != null and env.background_mode == Environment.BG_SKY and env.sky == null:
		problems.append("Environment background is Sky but no Sky resource is set")

	var hidden_meshes: int = 0
	var empty_meshes: int = 0
	var visible_meshes: int = 0
	if cam != null:
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if not mesh.is_visible_in_tree():
				continue
			if mesh.mesh == null:
				empty_meshes += 1
				problems.append("%s has no mesh" % scene.get_path_to(mesh))
				continue
			if mesh.layers & cam.cull_mask == 0:
				hidden_meshes += 1
				continue
			visible_meshes += 1
			# Its nearest point: a cliff is hundreds of metres wide
			var box: AABB = mesh.get_aabb()
			var nearest: Vector3 = mesh.global_transform * (mesh.global_transform.affine_inverse() * cam.global_position).clamp(box.position, box.end)
			# Small things far off in the round world fade out long before the far plane, ores even move there
			var fades: bool = mesh.visibility_range_end > 0.0 and mesh.visibility_range_end < cam.far
			# The sandcrawler drives round the whole map by the real clock, so at some times of day it is that far away
			fades = fades or str(scene.get_path_to(mesh)).contains("/Sandcrawler/")
			if not fades and cam.global_position.distance_to(nearest) > cam.far:
				problems.append("%s is beyond the camera's far plane" % scene.get_path_to(mesh))

	for problem in problems:
		push_error(problem)
	print("3D scene problems: %d (camera: %s, lights: %d, ambient: %s, visible_meshes: %d, layer_hidden: %d, empty: %d)" % [
			problems.size(), scene.get_path_to(cam) if cam else "none", lights.size(), has_ambient, visible_meshes, hidden_meshes, empty_meshes])
	scene.queue_free()
	await process_frame
	quit(1 if problems.size() > 0 else 0)


func ambient_present(env: Environment) -> bool:
	var clear: Color = ProjectSettings.get_setting(
			"rendering/environment/defaults/default_clear_color", Color(0.3, 0.3, 0.3))
	if env == null:
		var method: String = ProjectSettings.get_setting("rendering/renderer/rendering_method", "")
		return method != "gl_compatibility" and clear.get_luminance() > 0.0
	if env.ambient_light_source == Environment.AMBIENT_SOURCE_DISABLED:
		return false
	if env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
		return env.ambient_light_color.get_luminance() * env.ambient_light_energy > 0.0
	if env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY:
		return env.sky != null
	match env.background_mode:
		Environment.BG_CLEAR_COLOR:
			return clear.get_luminance() > 0.0
		Environment.BG_COLOR:
			return env.background_color.get_luminance() > 0.0
		Environment.BG_SKY:
			return env.sky != null
	return true
