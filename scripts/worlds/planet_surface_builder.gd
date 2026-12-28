class_name PlanetSurfaceBuilder
extends RefCounted

# Modular subdivided curved-world surface builders for Ignis Prime (Volcanic Foundry)
# & Virelia (Kyber Moon). Replaces legacy single 1600m flat BoxMesh baseplates with
# chunked 8×8 curved terrain meshes (10×10 quads each) so ZERO flat baseplate ever shows
# beneath the spherical horizon!

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const WORLD_SIZE: float = 1600.0
const HALF_SIZE: float = 800.0
const CHUNKS_PER_AXIS: int = 8
const QUADS_PER_CHUNK: int = 10


static func _make_terrain_material(base_col: Color, rough: float, noise_amp: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec3 base_col : source_color = vec3(0.2, 0.2, 0.2);
uniform float rough_val = 0.92;
uniform float noise_amp = 0.16;
uniform float planet_curvature : hint_range(0.0, 0.003) = 0.00072;
uniform float curvature_flat_radius : hint_range(10.0, 200.0) = 34.0;
varying vec3 v_wp;
varying vec3 v_wn;
float hash21(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),u.x),mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),u.x),u.y); }
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (planet_curvature > 0.0) {
		vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
		if (cam_pos.y < 275.0) {
			float d = length(wp.xz - cam_pos.xz);
			float ex = max(0.0, d - curvature_flat_radius);
			float fade = 1.0 - smoothstep(245.0, 275.0, cam_pos.y);
			float drop = min(ex * ex * planet_curvature * fade, 1400.0);
			if (drop > 0.001) {
				VERTEX += (inverse(MODEL_MATRIX) * vec4(0.0, -drop, 0.0, 0.0)).xyz;
				wp.y -= drop;
			}
		}
	}
	v_wp = wp;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n = vnoise(v_wp.xz * 0.055) * 0.6 + vnoise(v_wp.xz * 0.14) * 0.4;
	vec3 col = COLOR.rgb * (1.0 - noise_amp * 0.5 + noise_amp * n);
	ALBEDO = col;
	ROUGHNESS = rough_val;
	METALLIC = 0.06;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("base_col", base_col)
	sm.set_shader_parameter("rough_val", rough)
	sm.set_shader_parameter("noise_amp", noise_amp)
	return sm


static func _build_chunked_ground(root: Node3D, prefix: String, height_fn: Callable, color_fn: Callable, mat: ShaderMaterial) -> void:
	var grid_n: int = CHUNKS_PER_AXIS * QUADS_PER_CHUNK
	var step_sz: float = WORLD_SIZE / float(grid_n)
	var chunk_sz: float = WORLD_SIZE / float(CHUNKS_PER_AXIS)
	var stride: int = grid_n + 1

	var heights := PackedFloat32Array()
	heights.resize(stride * stride)
	for iz in stride:
		var pz: float = -HALF_SIZE + float(iz) * step_sz
		var roff: int = iz * stride
		for ix in stride:
			var px: float = -HALF_SIZE + float(ix) * step_sz
			heights[roff + ix] = float(height_fn.call(px, pz))

	var normals := PackedVector3Array()
	normals.resize(stride * stride)
	var colors := PackedColorArray()
	colors.resize(stride * stride)
	for iz in stride:
		var pz: float = -HALF_SIZE + float(iz) * step_sz
		var zm: int = maxi(0, iz - 1)
		var zp: int = mini(grid_n, iz + 1)
		var roff: int = iz * stride
		for ix in stride:
			var px: float = -HALF_SIZE + float(ix) * step_sz
			var xm: int = maxi(0, ix - 1)
			var xp: int = mini(grid_n, ix + 1)
			var n := Vector3(heights[roff + xm] - heights[roff + xp], step_sz * 2.0, heights[zm * stride + ix] - heights[zp * stride + ix]).normalized()
			normals[roff + ix] = n
			colors[roff + ix] = color_fn.call(px, pz, heights[roff + ix], n)

	for cz in CHUNKS_PER_AXIS:
		for cx in CHUNKS_PER_AXIS:
			var gx0: int = cx * QUADS_PER_CHUNK
			var gz0: int = cz * QUADS_PER_CHUNK
			var c_mid_x: float = -HALF_SIZE + (float(cx) + 0.5) * chunk_sz
			var c_mid_z: float = -HALF_SIZE + (float(cz) + 0.5) * chunk_sz

			var holder := Node3D.new()
			holder.name = "%sChunk_%d_%d" % [prefix, cx, cz]
			holder.position = Vector3(c_mid_x, 0.0, c_mid_z)
			root.add_child(holder)

			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var faces := PackedVector3Array()
			faces.resize(QUADS_PER_CHUNK * QUADS_PER_CHUNK * 6)
			var fi: int = 0
			for iz in QUADS_PER_CHUNK:
				var giz: int = gz0 + iz
				var lz0: float = -chunk_sz * 0.5 + float(iz) * step_sz
				var lz1: float = lz0 + step_sz
				var r0: int = giz * stride
				var r1: int = (giz + 1) * stride
				for ix in QUADS_PER_CHUNK:
					var gix: int = gx0 + ix
					var lx0: float = -chunk_sz * 0.5 + float(ix) * step_sz
					var lx1: float = lx0 + step_sz
					var i00: int = r0 + gix
					var i10: int = r0 + gix + 1
					var i01: int = r1 + gix
					var i11: int = r1 + gix + 1
					var p00 := Vector3(lx0, heights[i00], lz0)
					var p10 := Vector3(lx1, heights[i10], lz0)
					var p01 := Vector3(lx0, heights[i01], lz1)
					var p11 := Vector3(lx1, heights[i11], lz1)
					st.set_normal(normals[i00]); st.set_color(colors[i00]); st.add_vertex(p00)
					st.set_normal(normals[i10]); st.set_color(colors[i10]); st.add_vertex(p10)
					st.set_normal(normals[i01]); st.set_color(colors[i01]); st.add_vertex(p01)
					st.set_normal(normals[i10]); st.set_color(colors[i10]); st.add_vertex(p10)
					st.set_normal(normals[i11]); st.set_color(colors[i11]); st.add_vertex(p11)
					st.set_normal(normals[i01]); st.set_color(colors[i01]); st.add_vertex(p01)
					faces[fi] = p00; faces[fi + 1] = p10; faces[fi + 2] = p01
					faces[fi + 3] = p10; faces[fi + 4] = p11; faces[fi + 5] = p01
					fi += 6

			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = mat
			mi.extra_cull_margin = 160.0
			holder.add_child(mi)

			var sb := StaticBody3D.new()
			sb.collision_layer = 1 << 0
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			var conc := ConcavePolygonShape3D.new()
			conc.backface_collision = true
			conc.set_faces(faces)
			cs.shape = conc
			sb.add_child(cs)
			holder.add_child(sb)


static func _solid_box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, emissive: bool = false, metal: float = 0.0, rough: float = 0.9) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 1 << 0
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	if size.x > 10.0 or size.z > 10.0:
		bm.subdivide_width = clampi(int(size.x / 6.0), 1, 16)
		bm.subdivide_depth = clampi(int(size.z / 6.0), 1, 16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metal
	mat.roughness = rough
	if emissive:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.8
	bm.material = mat
	mi.mesh = bm
	mi.extra_cull_margin = 150.0
	sb.add_child(mi)
	parent.add_child(sb)
	return sb


static func build_ignis_surface(root: Node3D) -> void:
	# Subdivided curved obsidian basalt volcanic basin + glowing magma rivers + Imperial Garrison
	var mat := _make_terrain_material(Color(0.16, 0.14, 0.15), 0.92, 0.28)
	var h_fn := func(x: float, z: float) -> float:
		var flat: float = clampf((Vector2(x - 10.0, z - 4.0).length() - 48.0) / 45.0, 0.0, 1.0)
		var ridge: float = sin(x * 0.018) * cos(z * 0.022) * 8.5 + sin(x * 0.045 - z * 0.03) * 3.8
		return ridge * flat
	var c_fn := func(x: float, z: float, y: float, n: Vector3) -> Color:
		var base := Color(0.17, 0.14, 0.15)
		var ash := Color(0.28, 0.21, 0.19)
		var magma_edge := Color(0.62, 0.20, 0.07)
		var c: Color = base.lerp(ash, clampf(smoothstep(1.0, 9.0, y) + (1.0 - n.y) * 0.5, 0.0, 1.0))
		if absf(z + 36.0) < 16.0 or absf(x + 28.0) < 18.0:
			c = c.lerp(magma_edge, 0.35)
		return c
	_build_chunked_ground(root, "IgnisTerrain", h_fn, c_fn, mat)

	_solid_box(root, Vector3(160.0, 0.2, 22.0), Vector3(0.0, 0.08, -36.0), Color(0.98, 0.34, 0.08), true)
	_solid_box(root, Vector3(26.0, 0.2, 140.0), Vector3(-28.0, 0.08, -20.0), Color(0.98, 0.34, 0.08), true)
	# Foundry steel landing pad at (26, 0, 10.5)
	_solid_box(root, Vector3(24.0, 0.4, 24.0), Vector3(26.0, 0.1, 10.5), Color(0.28, 0.30, 0.34), false, 0.6, 0.55)
	_solid_box(root, Vector3(36.0, 0.4, 18.0), Vector3(0.0, 0.15, 2.0), Color(0.24, 0.25, 0.28), false, 0.55, 0.6)
	# Basalt foundry ridges
	_solid_box(root, Vector3(28.0, 18.0, 18.0), Vector3(-42.0, 8.0, -10.0), Color(0.20, 0.17, 0.18), false, 0.0, 0.95)
	_solid_box(root, Vector3(34.0, 22.0, 16.0), Vector3(32.0, 10.0, -48.0), Color(0.18, 0.15, 0.16), false, 0.0, 0.95)

	for info in [
		[Vector3(-8.0, 0.1, 4.0), "beskar"],
		[Vector3(-14.0, 0.1, -8.0), "beskar"],
		[Vector3(8.0, 0.1, -6.0), "tibanna"],
		[Vector3(12.0, 0.1, 18.0), "tibanna"],
	]:
		var rn := ResourceNode.new()
		rn.resource_type = info[1]
		rn.position = info[0]
		root.add_child(rn)

	for ipos in [Vector3(-6.0, 0.3, -14.0), Vector3(6.0, 0.3, -16.0)]:
		var tr := NPC_SCENE.instantiate() as FrontierNPC
		tr.role = FrontierNPC.Role.RAIDER_ENEMY
		tr.display_name = "Imperial Trooper"
		tr.is_imperial = true
		tr.planet_id = "ignis"
		tr.position = ipos
		root.add_child(tr)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 4.5, -24.0)
	glow.light_color = Color(1.0, 0.38, 0.12)
	glow.light_energy = 3.5
	glow.omni_range = 48.0
	glow.shadow_enabled = false
	root.add_child(glow)


static func build_virelia_surface(root: Node3D) -> void:
	# Subdivided curved mist-shrouded mossy plateau + ancient temple spires + Kyber grove
	var mat := _make_terrain_material(Color(0.18, 0.28, 0.22), 0.94, 0.22)
	var h_fn := func(x: float, z: float) -> float:
		var flat: float = clampf((Vector2(x - 6.0, z - 2.0).length() - 44.0) / 42.0, 0.0, 1.0)
		var hill: float = cos(x * 0.015 + 0.5) * sin(z * 0.019) * 7.2 + cos(x * 0.04 + z * 0.03) * 2.8
		return hill * flat
	var c_fn := func(_x: float, _z: float, y: float, n: Vector3) -> Color:
		var moss := Color(0.18, 0.30, 0.22)
		var slate := Color(0.24, 0.31, 0.32)
		var glow_m := Color(0.20, 0.42, 0.34)
		return moss.lerp(slate, clampf((1.0 - n.y) * 2.0, 0.0, 1.0)).lerp(glow_m, clampf(smoothstep(2.0, 8.0, y) * 0.45, 0.0, 0.45))
	_build_chunked_ground(root, "VireliaTerrain", h_fn, c_fn, mat)

	_solid_box(root, Vector3(24.0, 0.3, 24.0), Vector3(26.0, 0.05, 10.5), Color(0.30, 0.36, 0.34), false, 0.2, 0.85)
	_solid_box(root, Vector3(28.0, 0.25, 22.0), Vector3(0.0, 0.05, 2.0), Color(0.26, 0.34, 0.28), false, 0.0, 0.92)
	for mpos in [Vector3(-24.0, 10.0, -28.0), Vector3(22.0, 12.0, -32.0), Vector3(0.0, 14.0, -52.0)]:
		_solid_box(root, Vector3(6.5, 22.0, 6.5), mpos, Color(0.28, 0.34, 0.32), false, 0.0, 0.90)

	var shrine := ForceShrine.new()
	shrine.shrine_name = "Virelia Kyber Temple"
	shrine.position = Vector3(-12.0, 0.1, -12.0)
	root.add_child(shrine)

	for info in [
		[Vector3(-8.0, 0.1, 6.0), "kyber"],
		[Vector3(-18.0, 0.1, -2.0), "kyber"],
		[Vector3(10.0, 0.1, -8.0), "circuits"],
		[Vector3(14.0, 0.1, 18.0), "kyber"],
	]:
		var rn := ResourceNode.new()
		rn.resource_type = info[1]
		rn.position = info[0]
		root.add_child(rn)

	for rpos in [Vector3(-6.0, 0.3, -20.0), Vector3(8.0, 0.3, -18.0)]:
		var r := NPC_SCENE.instantiate() as FrontierNPC
		r.role = FrontierNPC.Role.RAIDER_ENEMY
		r.display_name = "Kyber Poacher"
		r.planet_id = "virelia"
		r.position = rpos
		root.add_child(r)

	var amb := OmniLight3D.new()
	amb.position = Vector3(-12.0, 4.0, -12.0)
	amb.light_color = Color(0.32, 0.88, 0.92)
	amb.light_energy = 3.0
	amb.omni_range = 38.0
	amb.shadow_enabled = false
	root.add_child(amb)
