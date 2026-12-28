class_name VoxelPlateMesher
extends RefCounted

# Compiles a VoxelBlueprintData into an iGPU-friendly ArrayMesh with:
#   - Hidden-face culling between adjacent solid cells
#   - 2D coplanar greedy face merging for flat opaque surfaces (1-3 draw calls!)
#   - Distinct crisp faceted geometry for Wedge, Bevel, Corner-Slope & Cylinder stamps
#   - Clean 3-surface split: Opaque PBR, Emissive Plasma/Cores, Translucent Glasteel
#   - Greedy 3D compound BoxShape3D colliders for fast Jolt Physics

const EPS := 0.0001


static func build_mesh(bp: VoxelBlueprintData) -> Dictionary:
	var vs: float = bp.voxel_size
	var half_ext := Vector3(bp.grid_size.x, bp.grid_size.y, bp.grid_size.z) * (vs * 0.5)

	# Compute centroid offset so objects sit nicely centered around origin
	var center_offset: Vector3 = half_ext
	var opaque_st := SurfaceTool.new()
	var emissive_st := SurfaceTool.new()
	var glass_st := SurfaceTool.new()
	opaque_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	emissive_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var opaque_tris: int = 0
	var emissive_tris: int = 0
	var glass_tris: int = 0
	var naive_tris: int = bp.voxels.size() * 12

	# Map of solid opaque cube-like cells eligible for hidden-face culling & greedy merging
	var opaque_cubes: Dictionary = {}
	for key in bp.voxels.keys():
		var p: Vector3i = key
		var cell: Dictionary = bp.voxels[p]
		var shape: int = int(cell["shape"])
		var mat_info: Dictionary = VoxelBlueprintData.MATERIALS[int(cell["mat"])]
		var is_core: bool = str(cell["core"]) != ""
		var is_glass: bool = shape == VoxelBlueprintData.Shape.GLASTEEL or bool(mat_info["transparent"])
		var is_emissive: bool = bool(mat_info["emissive"]) or is_core
		if not is_glass and not is_emissive and shape == VoxelBlueprintData.Shape.CUBE:
			opaque_cubes[p] = mat_info["color"]

	# 1. Greedy coplanar meshing for opaque cubes across all 6 face normals
	opaque_tris += _greedy_mesh_cubes(opaque_cubes, bp.grid_size, vs, center_offset, opaque_st)

	# 2. Individual faceted geometry for non-cube stamps, emissive cores & glasteel viewports
	for key in bp.voxels.keys():
		var p: Vector3i = key
		if opaque_cubes.has(p):
			continue
		var cell: Dictionary = bp.voxels[p]
		var shape: int = int(cell["shape"])
		var rot: int = int(cell["rot"])
		var mat_info: Dictionary = VoxelBlueprintData.MATERIALS[int(cell["mat"])]
		var core_id: String = str(cell["core"])
		var is_glass: bool = shape == VoxelBlueprintData.Shape.GLASTEEL or bool(mat_info["transparent"])
		var col: Color = mat_info["color"]
		if core_id != "" and VoxelBlueprintData.CORE_CATALOG.has(core_id):
			var cinfo: Dictionary = VoxelBlueprintData.CORE_CATALOG[core_id]
			col = (cinfo["color"] as Color).lerp(col, 0.25)

		var target_st: SurfaceTool = glass_st if is_glass else (emissive_st if (bool(mat_info["emissive"]) or core_id != "") else opaque_st)
		var cell_center: Vector3 = (Vector3(p) + Vector3(0.5, 0.5, 0.5)) * vs - center_offset
		var added: int = _emit_stamp(target_st, shape, rot, cell_center, vs, col)
		if is_glass:
			glass_tris += added
		elif bool(mat_info["emissive"]) or core_id != "":
			emissive_tris += added
		else:
			opaque_tris += added

	var mesh := ArrayMesh.new()
	var surface_count: int = 0
	if opaque_tris > 0:
		var mat_o := StandardMaterial3D.new()
		mat_o.vertex_color_use_as_albedo = true
		mat_o.roughness = 0.56
		mat_o.metallic = 0.35
		opaque_st.set_material(mat_o)
		opaque_st.commit(mesh)
		surface_count += 1
	if emissive_tris > 0:
		var mat_e := StandardMaterial3D.new()
		mat_e.vertex_color_use_as_albedo = true
		mat_e.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_e.emission_enabled = true
		mat_e.emission = Color(0.55, 0.85, 1.0)
		mat_e.emission_energy_multiplier = 2.0
		emissive_st.set_material(mat_e)
		emissive_st.commit(mesh)
		surface_count += 1
	if glass_tris > 0:
		var mat_g := StandardMaterial3D.new()
		mat_g.vertex_color_use_as_albedo = true
		mat_g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_g.albedo_color = Color(0.45, 0.85, 1.0, 0.52)
		mat_g.roughness = 0.14
		mat_g.metallic = 0.25
		glass_st.set_material(mat_g)
		glass_st.commit(mesh)
		surface_count += 1

	return {
		"mesh": mesh,
		"triangle_count": opaque_tris + emissive_tris + glass_tris,
		"naive_triangle_count": naive_tris,
		"surface_count": surface_count,
		"bounds": mesh.get_aabb() if surface_count > 0 else AABB(),
	}


static func _greedy_mesh_cubes(cubes: Dictionary, gsize: Vector3i, vs: float, offset: Vector3, st: SurfaceTool) -> int:
	if cubes.is_empty():
		return 0
	var tris: int = 0
	var dims: Array[int] = [gsize.x, gsize.y, gsize.z]

	# Sweep along each axis d in {0:X, 1:Y, 2:Z} and both signs (+1, -1)
	for d in 3:
		var u: int = (d + 1) % 3
		var v: int = (d + 2) % 3
		var n_vec := Vector3i.ZERO
		for sgn in [1, -1]:
			n_vec[d] = sgn
			for slice in dims[d]:
				# Build 2D mask of exposed faces on this slice
				var mask: Dictionary = {}
				for iu in dims[u]:
					for iv in dims[v]:
						var pos := Vector3i.ZERO
						pos[d] = slice
						pos[u] = iu
						pos[v] = iv
						if not cubes.has(pos):
							continue
						var nb: Vector3i = pos + n_vec
						if cubes.has(nb):
							continue
						mask[Vector2i(iu, iv)] = cubes[pos]

				# Greedy merge rectangles with identical color
				var visited: Dictionary = {}
				for iv in dims[v]:
					for iu in dims[u]:
						var k := Vector2i(iu, iv)
						if not mask.has(k) or visited.has(k):
							continue
						var col: Color = mask[k]
						var w: int = 1
						while iu + w < dims[u]:
							var kn := Vector2i(iu + w, iv)
							if mask.has(kn) and not visited.has(kn) and mask[kn] == col:
								w += 1
							else:
								break
						var h: int = 1
						var can_grow: bool = true
						while iv + h < dims[v] and can_grow:
							for dx in w:
								var kr := Vector2i(iu + dx, iv + h)
								if not mask.has(kr) or visited.has(kr) or mask[kr] != col:
									can_grow = false
									break
							if can_grow:
								h += 1
						for dy in h:
							for dx in w:
								visited[Vector2i(iu + dx, iv + dy)] = true

						# Emit merged quad in Godot world space (+Y up)
						var base := Vector3.ZERO
						base[d] = float(slice + (1 if sgn > 0 else 0)) * vs - offset[d]
						base[u] = float(iu) * vs - offset[u]
						base[v] = float(iv) * vs - offset[v]
						var du := Vector3.ZERO
						du[u] = float(w) * vs
						var dv := Vector3.ZERO
						dv[v] = float(h) * vs
						var normal := Vector3(float(n_vec.x), float(n_vec.y), float(n_vec.z))
						var p0: Vector3 = base
						var p1: Vector3 = base + du
						var p2: Vector3 = base + du + dv
						var p3: Vector3 = base + dv
						# Godot front faces use CLOCKWISE winding when viewed from outside:
						# (p2 - p0).cross(p1 - p0) points along the outward face normal.
						if sgn > 0:
							_add_quad(st, p0, p3, p2, p1, normal, col)
						else:
							_add_quad(st, p0, p1, p2, p3, normal, col)
						tris += 2
	return tris


static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(d)


static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a).normalized()
	if n.length_squared() < EPS:
		n = Vector3.UP
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)


static func _emit_stamp(st: SurfaceTool, shape: int, rot: int, center: Vector3, vs: float, col: Color) -> int:
	var h: float = vs * 0.5
	var b := Basis(Vector3.UP, float(rot) * PI * 0.5)
	if shape == VoxelBlueprintData.Shape.CYLINDER:
		var segs: int = 8
		var r: float = h * 0.92
		var tris: int = 0
		for i in segs:
			var a0: float = (float(i) / float(segs)) * TAU
			var a1: float = (float(i + 1) / float(segs)) * TAU
			var b0: Vector3 = center + Vector3(cos(a0) * r, -h, sin(a0) * r)
			var b1: Vector3 = center + Vector3(cos(a1) * r, -h, sin(a1) * r)
			var t0: Vector3 = center + Vector3(cos(a0) * r, h, sin(a0) * r)
			var t1: Vector3 = center + Vector3(cos(a1) * r, h, sin(a1) * r)
			var n: Vector3 = Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5)).normalized()
			_add_quad(st, b0, b1, t1, t0, n, col)
			_add_tri(st, center + Vector3(0, h, 0), t1, t0, col)
			_add_tri(st, center + Vector3(0, -h, 0), b0, b1, col)
			tris += 4
		return tris

	if shape == VoxelBlueprintData.Shape.WEDGE:
		var v000: Vector3 = center + b * Vector3(-h, -h, -h)
		var v100: Vector3 = center + b * Vector3(h, -h, -h)
		var v001: Vector3 = center + b * Vector3(-h, -h, h)
		var v101: Vector3 = center + b * Vector3(h, -h, h)
		var v010: Vector3 = center + b * Vector3(-h, h, -h)
		var v110: Vector3 = center + b * Vector3(h, h, -h)
		# Bottom, back, sloped front, left & right tris
		_add_quad(st, v000, v001, v101, v100, (b * Vector3.DOWN).normalized(), col)
		_add_quad(st, v000, v100, v110, v010, (b * Vector3.FORWARD).normalized(), col)
		_add_quad(st, v010, v110, v101, v001, (b * Vector3(0, 1, 1)).normalized(), col)
		_add_tri(st, v000, v010, v001, col)
		_add_tri(st, v100, v101, v110, col)
		return 8

	# Slightly inset beveled/corner box silhouette for Bevel, Corner-Slope, or Emissive/Glass blocks
	var s: float = h * (0.94 if shape == VoxelBlueprintData.Shape.BEVEL else (0.88 if shape == VoxelBlueprintData.Shape.CORNER_SLOPE else 1.0))
	var p := [
		center + Vector3(-s, -s, -s), center + Vector3(s, -s, -s),
		center + Vector3(s, s, -s),   center + Vector3(-s, s, -s),
		center + Vector3(-s, -s, s),  center + Vector3(s, -s, s),
		center + Vector3(s, s, s),    center + Vector3(-s, s, s),
	]
	_add_quad(st, p[4], p[7], p[6], p[5], Vector3.BACK, col)
	_add_quad(st, p[1], p[2], p[3], p[0], Vector3.FORWARD, col)
	_add_quad(st, p[5], p[6], p[2], p[1], Vector3.RIGHT, col)
	_add_quad(st, p[0], p[3], p[7], p[4], Vector3.LEFT, col)
	_add_quad(st, p[3], p[2], p[6], p[7], Vector3.UP, col)
	_add_quad(st, p[0], p[4], p[5], p[1], Vector3.DOWN, col)
	return 12


static func build_compound_colliders(bp: VoxelBlueprintData) -> Array[Dictionary]:
	# Greedy 3D box merger for compact Jolt compound BoxShape3D colliders
	var out: Array[Dictionary] = []
	var vs: float = bp.voxel_size
	var offset := Vector3(bp.grid_size.x, bp.grid_size.y, bp.grid_size.z) * (vs * 0.5)
	var remaining: Dictionary = {}
	for k in bp.voxels.keys():
		remaining[k] = true

	var keys: Array = remaining.keys()
	keys.sort()
	for k in keys:
		if not remaining.has(k):
			continue
		var start: Vector3i = k
		var sx: int = 1
		while remaining.has(start + Vector3i(sx, 0, 0)):
			sx += 1
		var sy: int = 1
		var grow_y: bool = true
		while grow_y:
			for dx in sx:
				if not remaining.has(start + Vector3i(dx, sy, 0)):
					grow_y = false
					break
			if grow_y:
				sy += 1
		var sz: int = 1
		var grow_z: bool = true
		while grow_z:
			for dx in sx:
				for dy in sy:
					if not remaining.has(start + Vector3i(dx, dy, sz)):
						grow_z = false
						break
				if not grow_z:
					break
			if grow_z:
				sz += 1
		for dx in sx:
			for dy in sy:
				for dz in sz:
					remaining.erase(start + Vector3i(dx, dy, dz))
		var bsize := Vector3(float(sx), float(sy), float(sz)) * vs
		var bcenter: Vector3 = Vector3(start) * vs + bsize * 0.5 - offset
		out.append({"center": bcenter, "size": bsize})
	return out
