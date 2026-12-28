class_name CurvedWorldHelper
extends RefCounted

# Shared converter that turns StandardMaterial3D / ORMMaterial3D surfaces on static world
# props, terrain, ships, speeders, droids, pickups, remote heroes, and grid pieces into
# curved-world PBR shaders that preserve FULL Blender PBR maps (albedo, normal, ORM,
# metallic, roughness, AO, emission, vertex color, cull_mode) while curving uniformly over
# the planet's spherical horizon without detached shadows or early frustum culling.

static var _pbr_shader: Shader
static var _pbr_ds_shader: Shader
static var _alpha_shader: Shader
static var _mat_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}


static func _ensure_shaders() -> void:
	if _pbr_shader == null:
		_pbr_shader = load("res://assets/shaders/curved_world_pbr.gdshader") as Shader
	if _pbr_ds_shader == null:
		_pbr_ds_shader = load("res://assets/shaders/curved_world_pbr_ds.gdshader") as Shader
	if _alpha_shader == null:
		_alpha_shader = load("res://assets/shaders/curved_world_alpha.gdshader") as Shader


static func clear_cache() -> void:
	_mat_cache.clear()
	_mesh_cache.clear()


static func convert_material(src: BaseMaterial3D) -> ShaderMaterial:
	if src == null:
		return null
	_ensure_shaders()
	var cid: int = src.get_instance_id()
	if _mat_cache.has(cid):
		var cached: ShaderMaterial = _mat_cache[cid]
		if is_instance_valid(cached):
			return cached

	var is_alpha: bool = (src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED) or (src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
	var sh: Shader = _alpha_shader if is_alpha else (_pbr_ds_shader if src.cull_mode == BaseMaterial3D.CULL_DISABLED else _pbr_shader)
	if sh == null:
		return null

	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("albedo_color", src.albedo_color)
	if src.albedo_texture != null:
		sm.set_shader_parameter("use_albedo_tex", true)
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	sm.set_shader_parameter("uv_scale", Vector2(src.uv1_scale.x, src.uv1_scale.y))
	sm.set_shader_parameter("roughness_val", src.roughness)
	sm.set_shader_parameter("metallic_val", src.metallic)

	if src.emission_enabled:
		sm.set_shader_parameter("emission_col", src.emission)
		sm.set_shader_parameter("emission_energy", src.emission_energy_multiplier)
		if src.emission_texture != null:
			sm.set_shader_parameter("use_emission_tex", true)
			sm.set_shader_parameter("emission_tex", src.emission_texture)

	if is_alpha:
		sm.set_shader_parameter("unshaded_mode", src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
	else:
		sm.set_shader_parameter("use_vertex_color", src.vertex_color_use_as_albedo)
		if src.normal_enabled and src.normal_texture != null:
			sm.set_shader_parameter("use_normal_tex", true)
			sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("normal_scale", src.normal_scale)
		if src is StandardMaterial3D:
			var std := src as StandardMaterial3D
			if std.roughness_texture != null:
				sm.set_shader_parameter("use_roughness_tex", true)
				sm.set_shader_parameter("roughness_tex", std.roughness_texture)
				sm.set_shader_parameter("roughness_channel", int(std.roughness_texture_channel))
			if std.metallic_texture != null:
				sm.set_shader_parameter("use_metallic_tex", true)
				sm.set_shader_parameter("metallic_tex", std.metallic_texture)
				sm.set_shader_parameter("metallic_channel", int(std.metallic_texture_channel))
			if std.ao_enabled and std.ao_texture != null:
				sm.set_shader_parameter("use_ao_tex", true)
				sm.set_shader_parameter("ao_tex", std.ao_texture)
				sm.set_shader_parameter("ao_channel", int(std.ao_texture_channel))
				sm.set_shader_parameter("ao_strength", std.ao_light_affect if std.ao_light_affect > 0.0 else 1.0)
		elif src is ORMMaterial3D:
			var orm := src as ORMMaterial3D
			if orm.orm_texture != null:
				sm.set_shader_parameter("use_ao_tex", true)
				sm.set_shader_parameter("ao_tex", orm.orm_texture)
				sm.set_shader_parameter("ao_channel", 0)
				sm.set_shader_parameter("ao_strength", 1.0)
				sm.set_shader_parameter("use_roughness_tex", true)
				sm.set_shader_parameter("roughness_tex", orm.orm_texture)
				sm.set_shader_parameter("roughness_channel", 1)
				sm.set_shader_parameter("use_metallic_tex", true)
				sm.set_shader_parameter("metallic_tex", orm.orm_texture)
				sm.set_shader_parameter("metallic_channel", 2)

	_mat_cache[cid] = sm
	return sm


static func _should_skip(node: Node) -> bool:
	if node == null or node is GPUParticles3D:
		return true
	if node.has_meta("no_curve"):
		return true
	var nm: String = str(node.name)
	if nm == "KessaraMoonPrimary" or nm == "KessaraMoonSecondary" or nm == "CockpitRadarScreen":
		return true
	return false


static func _ancestor_skips(node: Node, root: Node) -> bool:
	var cur: Node = node.get_parent()
	while cur != null and cur != root:
		if cur.has_meta("no_curve"):
			return true
		cur = cur.get_parent()
	return false


static func apply_recursive(root: Node, force_cull_margin: float = 150.0) -> void:
	if root == null:
		return
	_ensure_shaders()
	if _pbr_shader == null and _alpha_shader == null:
		return
	var list: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	if root is GeometryInstance3D:
		list.push_front(root)
	for node in list:
		var gi := node as GeometryInstance3D
		if _should_skip(gi) or _ancestor_skips(gi, root):
			continue
		# Skip pure layer-2 1P cockpit/hand rigs
		if (gi.layers & (1 << 1)) != 0 and (gi.layers & ((1 << 0) | (1 << 2))) == 0:
			continue
		gi.extra_cull_margin = maxf(gi.extra_cull_margin, force_cull_margin)
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			if mi.material_override is BaseMaterial3D:
				var conv := convert_material(mi.material_override as BaseMaterial3D)
				if conv != null:
					mi.material_override = conv
				continue
			if mi.mesh != null and mi.material_override == null:
				for s_idx in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(s_idx)
					if mat is BaseMaterial3D:
						var conv := convert_material(mat as BaseMaterial3D)
						if conv != null:
							mi.set_surface_override_material(s_idx, conv)
		elif gi is MultiMeshInstance3D:
			var mmi := gi as MultiMeshInstance3D
			if mmi.material_override is BaseMaterial3D:
				var conv := convert_material(mmi.material_override as BaseMaterial3D)
				if conv != null:
					mmi.material_override = conv
				continue
			if mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.material_override == null:
				var mm_mesh: Mesh = mmi.multimesh.mesh
				if mm_mesh.get_surface_count() == 1:
					var sm0 := mm_mesh.surface_get_material(0)
					if sm0 is BaseMaterial3D:
						var conv0 := convert_material(sm0 as BaseMaterial3D)
						if conv0 != null:
							mmi.material_override = conv0
				else:
					var mid: int = mm_mesh.get_instance_id()
					if not _mesh_cache.has(mid):
						var dup_m := mm_mesh.duplicate() as Mesh
						for si in dup_m.get_surface_count():
							var m_s := dup_m.surface_get_material(si)
							if m_s is BaseMaterial3D:
								var conv_s := convert_material(m_s as BaseMaterial3D)
								if conv_s != null:
									dup_m.surface_set_material(si, conv_s)
						_mesh_cache[mid] = dup_m
					mmi.multimesh.mesh = _mesh_cache[mid]


static func set_curvature_enabled(root: Node, enabled: bool) -> void:
	if root == null:
		return
	var val: float = 1.0 if enabled else 0.0
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		if gi is MeshInstance3D:
			var mi := gi as MeshInstance3D
			if mi.material_override is ShaderMaterial:
				(mi.material_override as ShaderMaterial).set_shader_parameter("curvature_enabled", val)
			elif mi.mesh != null:
				for si in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(si)
					if mat is ShaderMaterial:
						(mat as ShaderMaterial).set_shader_parameter("curvature_enabled", val)
