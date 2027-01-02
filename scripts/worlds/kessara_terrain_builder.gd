class_name KessaraTerrainBuilder
extends RefCounted

# Full Seamless Periodic Kessara Planet Terrain & Biome Builder (1440m × 1440m wrap-around!).
# Optimized via single-pass height/normal/color grid precomputation (~20-50x faster boot),
# per-chunk lightweight StaticBody3D colliders, and full toroidal visual+physics wrap-around
# across 64 terrain chunks + 7 outer region containers + 16 nature cells!

const WRAP_HALF: float = 720.0
const WORLD_SIZE: float = 1440.0
const CHUNKS_PER_AXIS: int = 4
const QUADS_PER_CHUNK: int = 20
const GRID_N: int = CHUNKS_PER_AXIS * QUADS_PER_CHUNK  # 80 (18.0m smooth quads, 4x fewer draw calls!)
const NATURE_CELLS_PER_AXIS: int = 4  # 16 cells of 360m × 360m
const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")

# Exact world coordinates aligned 1-to-1 with kessara_surface_map.png!
const REGIONS: Dictionary = {
	"mos_vespera": {"name": "Mos Vespera Spaceport", "pos": Vector2(0.0, 0.0),      "kind": "city",      "target_y": 0.0,   "flat_r": 46.0, "blend_r": 92.0,  "desc": "Terraced canyon hub with Cantina, Bazaar, Shipyard & Speeder Bay."},
	"crimson_mesa":{"name": "Crimson Mesa Homestead","pos": Vector2(-390.0, -410.0) if KessaraPlaces.USE_NEW else Vector2(-260.0, -280.0),"kind": "outpost",   "target_y": 11.0,  "flat_r": 30.0, "blend_r": 85.0,  "desc": "Red-rock plateau, landing pad, moisture farm & enterable dome house."},
	"dune_oasis":  {"name": "Twin-Spire Dune Oasis", "pos": Vector2(370.0, -330.0) if KessaraPlaces.USE_NEW else Vector2(260.0, -260.0), "kind": "oasis",     "target_y": 0.2,   "flat_r": 36.0, "blend_r": 88.0,  "desc": "Turquoise desert basin ringed by palms, landing pad & waystation."},
	"shrine_north":{"name": "Whispering Sanctuary",  "pos": Vector2(90.0, -530.0) if KessaraPlaces.USE_NEW else Vector2(-40.0, -480.0), "kind": "shrine",    "target_y": 3.5,   "flat_r": 28.0, "blend_r": 84.0,  "desc": "Ancient red-rock slot canyon housing the Kessara Force Shrine."},
	"great_gorge": {"name": "Great Sunken Gorge",    "pos": Vector2(550.0, 250.0) if KessaraPlaces.USE_NEW else Vector2(420.0, 40.0),   "kind": "wreckage",  "target_y": -11.5, "flat_r": 38.0, "blend_r": 95.0,  "desc": "Deep eastern canyon littered with crashed starship wrecks & salvage."},
	"imp_bunker":  {"name": "Imperial Ridge Outpost","pos": Vector2(310.0, 470.0) if KessaraPlaces.USE_NEW else Vector2(320.0, 380.0),  "kind": "imperial",  "target_y": 10.5,  "flat_r": 28.0, "blend_r": 82.0,  "desc": "Basalt ridge garrison with enterable relay bunker & heat scrubber."},
	"bone_dunes":  {"name": "Bone Dunes Hideout",    "pos": Vector2(-360.0, 340.0), "kind": "hideout",   "target_y": 2.4,   "flat_r": 30.0, "blend_r": 82.0,  "desc": "Rolling golden dunes framed by giant ribcage arches & safehouse."},
	"watchtower":  {"name": "Windsteppes Watchtower","pos": Vector2(-420.0, 75.0) if KessaraPlaces.USE_NEW else Vector2(-480.0, -40.0), "kind": "tower",     "target_y": 7.5,   "flat_r": 26.0, "blend_r": 80.0,  "desc": "Elevated stone arches & frontier ranger watchtower overlooking west."},
	"capital_drydock": {"name": "Capital Drydock",   "pos": Vector2(-190.0, 220.0), "kind": "drydock",   "target_y": 2.0,   "flat_r": 76.0, "blend_r": 135.0, "desc": "Open-desert capital fleet drydock apron for CR90, Arquitens & Venator hulls."},
}


static func _qstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


const HEIGHT_N := 480  # kessara_height.exr: 3 m per pixel, row 0 = north edge
static var _height := PackedFloat32Array()


static func sample_height(x: float, z: float) -> float:
	if KessaraPlaces.USE_NEW:
		return _sample_map(x, z)
	return _old_height(x, z)


static func _sample_map(x: float, z: float) -> float:
	if _height.is_empty():
		_height = read_height_map("res://assets/models/worlds/kessara/kessara_height.exr")
	return height_at(_height, x, z)


static func read_height_map(path: String) -> PackedFloat32Array:
	var img := load(path) as Image
	img.convert(Image.FORMAT_RF)
	return img.get_data().to_float32_array()


# Same bilinear read as sample() in tools/blender_scripts/kessara/land.py
static func height_at(map: PackedFloat32Array, x: float, z: float) -> float:
	var u: float = fposmod(x + WRAP_HALF, WORLD_SIZE) / 3.0
	var v: float = fposmod(z + WRAP_HALF, WORLD_SIZE) / 3.0
	var i: int = int(u) % HEIGHT_N
	var j: int = int(v) % HEIGHT_N
	var i1: int = (i + 1) % HEIGHT_N
	var j1: int = (j + 1) % HEIGHT_N
	var a: float = u - floorf(u)
	return lerpf(lerpf(map[j * HEIGHT_N + i], map[j * HEIGHT_N + i1], a), lerpf(map[j1 * HEIGHT_N + i], map[j1 * HEIGHT_N + i1], a), v - floorf(v))


static func _old_height(x: float, z: float) -> float:
	# Pure periodic harmonics over WORLD_SIZE (1440m) -> seamless wrap-around at ±720m!
	var k: float = TAU / WORLD_SIZE
	var px: float = x * k
	var pz: float = z * k

	var h: float = 0.0
	h += sin(px * 1.0 + 0.4) * cos(pz * 1.0 - 0.3) * 6.2
	h += sin(px * 2.0 - pz * 1.0 + 1.1) * 4.4
	h += cos(px * 3.0 + pz * 2.0 - 0.6) * 2.8
	h += sin(px * 5.0 - pz * 4.0 + 2.2) * 1.35
	h += cos(px * 7.0 + pz * 6.0) * 0.55

	# Smooth sculpted eastern gorge trench running north-south near X = +90 .. +185
	var gorge_d: float = absf(wrapf(x - 135.0, -WRAP_HALF, WRAP_HALF))
	var gorge_mask: float = 1.0 - _qstep(22.0, 105.0, gorge_d)
	var south_fade: float = 1.0 - _qstep(180.0, 380.0, absf(wrapf(z - 15.0, -WRAP_HALF, WRAP_HALF)))
	h = lerpf(h, -15.5, gorge_mask * south_fade * 0.85)

	# Smooth quintic blend to every region's pad/plateau elevation (ZERO abrupt cliffs!)
	for rid in REGIONS.keys():
		var r: Dictionary = REGIONS[rid]
		var rpos: Vector2 = r["pos"]
		var dx: float = wrapf(x - rpos.x, -WRAP_HALF, WRAP_HALF)
		var dz: float = wrapf(z - rpos.y, -WRAP_HALF, WRAP_HALF)
		var dist: float = sqrt(dx * dx + dz * dz)
		var flat_r: float = float(r["flat_r"])
		var blend_r: float = float(r["blend_r"])
		if dist < blend_r:
			var w: float = 1.0 - _qstep(flat_r, blend_r, dist)
			h = lerpf(h, float(r["target_y"]), w)

	# Subtle oasis sunken water basin just north-east of the oasis pad
	var odx: float = wrapf(x - 282.0, -WRAP_HALF, WRAP_HALF)
	var odz: float = wrapf(z - (-278.0), -WRAP_HALF, WRAP_HALF)
	var odist: float = sqrt(odx * odx + odz * odz)
	if odist < 34.0:
		h = lerpf(h, -2.6, 1.0 - _qstep(10.0, 32.0, odist))

	# Keep Mos Vespera immediate cliff rim below plaza cleanly depressed (so plaza at Y=0 & lower balcony at -1.4 stay open!)
	var mdx: float = wrapf(x, -WRAP_HALF, WRAP_HALF)
	var mdz: float = wrapf(z - 2.0, -WRAP_HALF, WRAP_HALF)
	if absf(mdx) < 42.0 and absf(mdz) < 42.0:
		var m_mask: float = (1.0 - _qstep(22.0, 42.0, absf(mdx))) * (1.0 - _qstep(24.0, 42.0, absf(mdz)))
		h = lerpf(h, -1.65, m_mask)

	return h


static func _biome_color(x: float, z: float, y: float, n: Vector3) -> Color:
	var sand := Color(0.86, 0.65, 0.44)
	var ochre := Color(0.76, 0.46, 0.30)
	var crimson := Color(0.70, 0.34, 0.24)
	var oasis := Color(0.46, 0.56, 0.34)
	var basalt := Color(0.28, 0.27, 0.28)
	var gorge := Color(0.56, 0.36, 0.26)

	var col: Color = sand.lerp(ochre, clampf(smoothstep(0.0, 12.0, y), 0.0, 1.0))
	var slope: float = clampf(1.0 - n.y, 0.0, 1.0)
	col = col.lerp(crimson, clampf(slope * 3.2, 0.0, 0.85))

	# Periodic biome regional color tinting so colors match identically across ±720m seam!
	var odx: float = wrapf(x - 270.0, -WRAP_HALF, WRAP_HALF)
	var odz: float = wrapf(z + 270.0, -WRAP_HALF, WRAP_HALF)
	var d_oasis: float = sqrt(odx * odx + odz * odz)
	if d_oasis < 88.0:
		col = col.lerp(oasis, (1.0 - _qstep(24.0, 88.0, d_oasis)) * 0.72)

	var idx: float = wrapf(x - 320.0, -WRAP_HALF, WRAP_HALF)
	var idz: float = wrapf(z - 380.0, -WRAP_HALF, WRAP_HALF)
	var d_imp: float = sqrt(idx * idx + idz * idz)
	if d_imp < 96.0:
		col = col.lerp(basalt, (1.0 - _qstep(28.0, 96.0, d_imp)) * 0.85)

	var gdx: float = wrapf(x - 420.0, -WRAP_HALF, WRAP_HALF)
	var gdz: float = wrapf(z - 40.0, -WRAP_HALF, WRAP_HALF)
	var d_gorge: float = sqrt(gdx * gdx + gdz * gdz)
	if d_gorge < 95.0 or y < -7.5:
		col = col.lerp(gorge, clampf(smoothstep(-4.0, -13.0, y) * 0.75 + (1.0 - _qstep(32.0, 95.0, d_gorge)) * 0.45, 0.0, 0.85))
	return col


static func build_kessara_world(parent: Node3D, _stylized_shader: Shader, pbr_builder: Callable) -> Dictionary:
	var terrain_root := Node3D.new()
	terrain_root.name = "KessaraPeriodicTerrain"
	parent.add_child(terrain_root)

	var wrap_entries: Array[Dictionary] = []
	if KessaraPlaces.USE_NEW:
		_build_land(terrain_root, wrap_entries)
		_build_outer_regions(terrain_root, pbr_builder, wrap_entries)
		_build_plants(terrain_root, wrap_entries)
		var ores := KessaraOres.new()
		ores.name = "Ores"
		terrain_root.add_child(ores)
		ores.setup(wrap_entries)
		return {"regions": REGIONS, "wrap_entries": wrap_entries, "terrain_root": terrain_root}

	# Lightweight terrain spatial shader matching curved_world_pbr & stylized_pbr EXACTLY!
	var terrain_sh := Shader.new()
	terrain_sh.code = """
shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
varying vec3 v_wp;
varying vec3 v_wn;
float hash21(vec2 p){ p=fract(p*vec2(123.34,456.21)); p+=dot(p,p+45.32); return fract(p.x*p.y); }
float vnoise(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); vec2 u=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),u.x),mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),u.x),u.y); }
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wp = wp;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n1 = vnoise(v_wp.xz * 0.045);
	float strata = sin(v_wp.y * 0.85 + n1 * 2.4) * 0.5 + 0.5;
	vec3 col = COLOR.rgb;
	if (use_tex) {
		vec3 tex = texture(albedo_tex, v_wp.xz * 0.055).rgb;
		col *= mix(vec3(1.0), tex * 1.15, 0.52);
	}
	col *= 0.90 + 0.18 * n1;
	float steep = clamp(1.0 - v_wn.y, 0.0, 1.0);
	col = mix(col, col * vec3(0.76, 0.62, 0.56) * (0.85 + 0.25 * strata), smoothstep(0.18, 0.52, steep));
	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
"""
	var terr_mat := ShaderMaterial.new()
	terr_mat.shader = terrain_sh
	var sand_tex := load("res://assets/textures/kessara/canyon_strata_albedo.png") as Texture2D
	if sand_tex != null:
		terr_mat.set_shader_parameter("use_tex", true)
		terr_mat.set_shader_parameter("albedo_tex", sand_tex)

	# 1. Precompute periodic GRID_N × GRID_N height, normal, and biome-color arrays ONCE!
	# (Cuts ~625,000 GDScript calls down to ~9,216 — massive boot speedup!)
	var chunk_sz: float = WORLD_SIZE / float(CHUNKS_PER_AXIS)
	var step_sz: float = WORLD_SIZE / float(GRID_N)
	var stride: int = GRID_N + 1
	var heights := PackedFloat32Array()
	heights.resize(stride * stride)
	for iz in GRID_N:
		var pz: float = -WRAP_HALF + float(iz) * step_sz
		var row_off: int = iz * stride
		for ix in GRID_N:
			var px: float = -WRAP_HALF + float(ix) * step_sz
			heights[row_off + ix] = sample_height(px, pz)
		heights[row_off + GRID_N] = heights[row_off]  # exact periodic X seam
	var last_row: int = GRID_N * stride
	for ix in stride:
		heights[last_row + ix] = heights[ix]  # exact periodic Z seam

	var normals := PackedVector3Array()
	normals.resize(stride * stride)
	var colors := PackedColorArray()
	colors.resize(stride * stride)
	var two_step: float = step_sz * 2.0
	for iz in GRID_N:
		var pz: float = -WRAP_HALF + float(iz) * step_sz
		var zm: int = (iz - 1 + GRID_N) % GRID_N
		var zp: int = (iz + 1) % GRID_N
		var row_off: int = iz * stride
		for ix in GRID_N:
			var px: float = -WRAP_HALF + float(ix) * step_sz
			var xm: int = (ix - 1 + GRID_N) % GRID_N
			var xp: int = (ix + 1) % GRID_N
			var hl: float = heights[row_off + xm]
			var hr: float = heights[row_off + xp]
			var hd: float = heights[zm * stride + ix]
			var hu: float = heights[zp * stride + ix]
			var n := Vector3(hl - hr, two_step, hd - hu).normalized()
			normals[row_off + ix] = n
			colors[row_off + ix] = _biome_color(px, pz, heights[row_off + ix], n)
		normals[row_off + GRID_N] = normals[row_off]
		colors[row_off + GRID_N] = colors[row_off]
	for ix in stride:
		normals[last_row + ix] = normals[ix]
		colors[last_row + ix] = colors[ix]

	# 2. Build 64 self-contained wrappable terrain chunk nodes (mesh + lightweight 288-tri StaticBody3D)
	for cz in CHUNKS_PER_AXIS:
		for cx in CHUNKS_PER_AXIS:
			var x0: float = -WRAP_HALF + float(cx) * chunk_sz
			var z0: float = -WRAP_HALF + float(cz) * chunk_sz
			var cx_mid: float = x0 + chunk_sz * 0.5
			var cz_mid: float = z0 + chunk_sz * 0.5
			var gx0: int = cx * QUADS_PER_CHUNK
			var gz0: int = cz * QUADS_PER_CHUNK

			var chunk_node := Node3D.new()
			chunk_node.name = "ChunkNode_%d_%d" % [cx, cz]
			chunk_node.position = Vector3(cx_mid, 0.0, cz_mid)
			terrain_root.add_child(chunk_node)

			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var chunk_faces := PackedVector3Array()
			chunk_faces.resize(QUADS_PER_CHUNK * QUADS_PER_CHUNK * 6)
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

					chunk_faces[fi] = p00; chunk_faces[fi + 1] = p10; chunk_faces[fi + 2] = p01
					chunk_faces[fi + 3] = p10; chunk_faces[fi + 4] = p11; chunk_faces[fi + 5] = p01
					fi += 6

			var mi := MeshInstance3D.new()
			mi.name = "Chunk_%d_%d" % [cx, cz]
			mi.mesh = st.commit()
			mi.material_override = terr_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 0.0
			chunk_node.add_child(mi)

			var c_body := StaticBody3D.new()
			c_body.name = "ChunkBody_%d_%d" % [cx, cz]
			c_body.collision_layer = 1 << 0
			c_body.collision_mask = 0
			var c_shape := CollisionShape3D.new()
			var conc := ConcavePolygonShape3D.new()
			conc.backface_collision = true
			conc.set_faces(chunk_faces)
			c_shape.shape = conc
			c_body.add_child(c_shape)
			chunk_node.add_child(c_body)

			wrap_entries.append({"node": chunk_node, "base_xz": Vector2(cx_mid, cz_mid)})

	# 3. Build all 7 Outer Regions inside wrappable Region_<id> containers!
	_build_outer_regions(terrain_root, pbr_builder, wrap_entries)

	# 4. Build Stylized Nature, Bone Arches, Hoodoos & Trade Road Cairns inside 16 wrappable cells!
	_build_nature_and_biomes(terrain_root, pbr_builder, wrap_entries)

	return {"regions": REGIONS, "wrap_entries": wrap_entries, "terrain_root": terrain_root}


# Modelled land: 16 cells of ground and cliffs, each solid and wrapping on its own.
static func _build_land(parent: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var land := (load("res://assets/models/worlds/kessara/kessara_land.glb") as PackedScene).instantiate()
	var ground := KessaraLook.ground()
	var cell: float = WORLD_SIZE / float(CHUNKS_PER_AXIS)
	for cz in CHUNKS_PER_AXIS:
		for cx in CHUNKS_PER_AXIS:
			var mid := Vector2((cx + 0.5) * cell - WRAP_HALF, (cz + 0.5) * cell - WRAP_HALF)
			var chunk := _make_region_node(parent, "ChunkNode_%d_%d" % [cx, cz], mid, wrap_entries)
			var body := StaticBody3D.new()
			body.name = "ChunkBody_%d_%d" % [cx, cz]
			body.collision_mask = 0
			for kind in ["Ground", "Cliff"]:
				var mi := land.get_node_or_null("%s_%d_%d" % [kind, cx, cz]) as MeshInstance3D
				if mi == null:
					continue
				land.remove_child(mi)
				mi.owner = null
				mi.material_override = ground if kind == "Ground" else KessaraLook.material("rock")
				if kind == "Ground":
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunk.add_child(mi)
				var shape := mi.mesh.create_trimesh_shape()
				shape.backface_collision = true
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body.add_child(cs)
			chunk.add_child(body)
			CanyonGas.add_to(chunk, cell)
	land.free()


# Palms, scrub and road cairns at the spots chosen by tools/blender_scripts/kessara/build_scatter.py
static func _build_plants(parent: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var plants: Dictionary = (load("res://assets/models/worlds/kessara/kessara_plants.json") as JSON).data
	var cells: Dictionary = {}
	var cell_sz: float = WORLD_SIZE / float(NATURE_CELLS_PER_AXIS)
	for gz in NATURE_CELLS_PER_AXIS:
		for gx in NATURE_CELLS_PER_AXIS:
			var body := StaticBody3D.new()
			body.name = "NatureCell_%d_%d" % [gx, gz]
			body.collision_layer = 1 << 0
			body.collision_mask = 0
			body.position = Vector3((float(gx) + 0.5) * cell_sz - WRAP_HALF, 0.0, (float(gz) + 0.5) * cell_sz - WRAP_HALF)
			parent.add_child(body)
			wrap_entries.append({"node": body, "base_xz": Vector2(body.position.x, body.position.z)})
			cells[Vector2i(gx, gz)] = body
	for kind: String in plants:
		var spots: Array = plants[kind]
		var xforms: Dictionary = {}
		for i in range(0, spots.size(), 4):
			var x: float = spots[i]
			var z: float = spots[i + 1]
			var size: float = spots[i + 3]
			var cell: Vector2i = _nature_cell_index(x, z)
			var at := Vector3(x, sample_height(x, z) - 0.12, z) - (cells[cell] as Node3D).position
			if not xforms.has(cell):
				xforms[cell] = [] as Array[Transform3D]
			(xforms[cell] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, float(spots[i + 2])).scaled(Vector3.ONE * size), at))
			if kind.begins_with("palm") or kind == "cairn":
				var trunk := CylinderShape3D.new()
				trunk.radius = (0.6 if kind == "cairn" else 0.3) * size
				trunk.height = (1.6 if kind == "cairn" else 6.0) * size
				var cs := CollisionShape3D.new()
				cs.shape = trunk
				cs.position = at + Vector3.UP * trunk.height * 0.5
				(cells[cell] as Node3D).add_child(cs)
		for cell: Vector2i in xforms:
			for p: Array in KessaraScenery.parts(kind):
				_add_mm(cells[cell], "%s__%s" % [kind, p[1]], p[0], xforms[cell])
				var mm := (cells[cell] as Node3D).get_child(-1) as MultiMeshInstance3D
				mm.material_override = KessaraLook.material(p[1])
				if kind.begins_with("palm"):
					mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# Point in a region: offset from its centre, standing on the ground there. The old land is level around each centre.
static func _spot(centre: Vector2, dx: float, dy: float, dz: float) -> Vector3:
	var at := Vector2(dx, dz) if KessaraPlaces.USE_NEW else Vector2.ZERO
	return Vector3(dx, sample_height(centre.x + at.x, centre.y + at.y) + dy, dz)


static func _make_region_node(parent: Node3D, node_name: String, base_xz: Vector2, wrap_entries: Array[Dictionary]) -> Node3D:
	var reg := Node3D.new()
	reg.name = node_name
	reg.position = Vector3(base_xz.x, 0.0, base_xz.y)
	parent.add_child(reg)
	wrap_entries.append({"node": reg, "base_xz": base_xz})
	return reg


static func _build_outer_regions(parent: Node3D, pbr_builder: Callable, wrap_entries: Array[Dictionary]) -> void:
	var pad_mat: Material = pbr_builder.call("durasteel_panel", Color(0.86, 0.88, 0.92), Vector2(0.85, 0.85), true, 0.14, 0.56, 0.65)
	var rock_mat: Material = pbr_builder.call("canyon_strata", Color(0.92, 0.78, 0.66), Vector2(0.4, 0.4), true, 0.14, 0.92, 0.0)
	var region_nodes: Array[Node3D] = []

	# 1. NW — Crimson Mesa Homestead
	var nw_xz: Vector2 = REGIONS["crimson_mesa"]["pos"]
	var nw_reg := _make_region_node(parent, "Region_crimson_mesa", nw_xz, wrap_entries)
	region_nodes.append(nw_reg)
	_pad_with_beacon(nw_reg, _spot(nw_xz, 12.0, 0.15, 8.0), Color(0.95, 0.66, 0.24), pad_mat)
	KessaraScenery.house(nw_reg, "dome_homestead", _spot(nw_xz, -8.0, 0.0, -6.0), 32.0, "Homestead Supply Locker", "locker", pbr_builder)
	_spawn_crate(nw_reg, _spot(nw_xz, -2.0, 0.0, 4.0), "mesa cache", 1)
	_spawn_resource(nw_reg, _spot(nw_xz, -16.0, 0.0, 10.0), "durasteel")
	_spawn_npc(nw_reg, _spot(nw_xz, 4.0, 0.1, -8.0), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Moisture Farmer")
	_spawn_npc(nw_reg, _spot(nw_xz, -3.0, 0.1, 7.0), FrontierNPC.Role.CANTINA_PATRON, "scout", "Mesa Mechanic", false, 150.0)
	if KessaraPlaces.USE_NEW:
		DailyLife.start("crimson_mesa", nw_reg)

	# 2. NE — Twin-Spire Dune Oasis (turquoise water basin + palm grove + waystation!)
	var ne_xz: Vector2 = REGIONS["dune_oasis"]["pos"]
	var ne_reg := _make_region_node(parent, "Region_dune_oasis", ne_xz, wrap_entries)
	region_nodes.append(ne_reg)
	_pad_with_beacon(ne_reg, _spot(ne_xz, -10.0, 0.15, 12.0), Color(0.28, 0.88, 1.0), pad_mat)
	KessaraScenery.house(ne_reg, "oasis_waystation", _spot(ne_xz, -12.0, 0.0, -6.0), 145.0, "Oasis Waystation Chest", "locker", pbr_builder)
	# Turquoise oasis water surface
	var water := MeshInstance3D.new()
	water.name = "OasisWater"
	var w_cyl := CylinderMesh.new()
	w_cyl.top_radius = 27.0; w_cyl.bottom_radius = 27.0; w_cyl.height = 0.2; w_cyl.radial_segments = 32
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.14, 0.62, 0.66, 0.90)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.42
	wmat.metallic = 0.08
	w_cyl.material = wmat
	water.mesh = w_cyl
	water.position = Vector3(22.0, -0.75, -18.0)
	if KessaraPlaces.USE_NEW:
		water.position.y = -0.05  # the ground dips below this inside the pool
		w_cyl.material = KessaraLook.material("water")
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ne_reg.add_child(water)
	# Twin sandstone spires framing the oasis; the new ones are part of the landmark
	for sp_at: Vector3 in ([] as Array[Vector3]) if KessaraPlaces.USE_NEW else [Vector3(32.0, 4.0, -36.0), Vector3(41.0, 3.0, -30.0)]:
		var sp_sb := StaticBody3D.new()
		sp_sb.position = sp_at
		var sc := CollisionShape3D.new()
		var csh := CylinderShape3D.new()
		csh.radius = 3.2; csh.height = 18.0
		sc.shape = csh; sp_sb.add_child(sc)
		var smi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.6; cm.bottom_radius = 4.5; cm.height = 18.0; cm.radial_segments = 8
		smi.mesh = cm; smi.material_override = rock_mat; sp_sb.add_child(smi)
		ne_reg.add_child(sp_sb)
	_spawn_resource(ne_reg, _spot(ne_xz, 8.0, 0.0, 12.0), "tibanna")
	_spawn_npc(ne_reg, _spot(ne_xz, -4.0, 0.1, 4.0), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Oasis Pathfinder")
	_spawn_npc(ne_reg, _spot(ne_xz, -5.0, 0.1, 1.0), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Water Trader", false, -60.0)

	# 3. North — Whispering Slot Canyon & Force Sanctuary
	var n_xz: Vector2 = REGIONS["shrine_north"]["pos"]
	var n_reg := _make_region_node(parent, "Region_shrine_north", n_xz, wrap_entries)
	region_nodes.append(n_reg)
	var shrine := ForceShrine.new()
	shrine.shrine_name = "Kessara Canyon Shrine"
	shrine.position = _spot(n_xz, 0.0, 0.0, -10.0)
	n_reg.add_child(shrine)
	KessaraScenery.house(n_reg, "cliff_sanctuary", _spot(n_xz, -12.0, 0.0, 6.0), 48.0, "Hermit's Kyber Reliquary", "curio", pbr_builder)
	_spawn_npc(n_reg, _spot(n_xz, -4.0, 0.1, 4.0), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Sanctuary Hermit", false, -150.0)
	_spawn_resource(n_reg, _spot(n_xz, 11.0, 0.0, -4.0), "kyber")
	_spawn_resource(n_reg, _spot(n_xz, 14.0, 0.0, 6.0), "circuits")

	# 4. East — Great Sunken Gorge & Wreckage Graveyard
	var e_xz: Vector2 = REGIONS["great_gorge"]["pos"]
	var e_reg := _make_region_node(parent, "Region_great_gorge", e_xz, wrap_entries)
	region_nodes.append(e_reg)
	KessaraScenery.house(e_reg, "salvage_shack", _spot(e_xz, -10.0, 0.0, -8.0), -65.0, "Scavenger Salvage Bench", "locker", pbr_builder)
	_spawn_crate(e_reg, _spot(e_xz, 4.0, 0.0, 6.0), "wreck cache", 2)
	_spawn_resource(e_reg, _spot(e_xz, 10.0, 0.0, -8.0), "beskar")
	_spawn_npc(e_reg, _spot(e_xz, 8.0, 0.1, 2.0), FrontierNPC.Role.RAIDER_ENEMY, "scavenger", "Gorge Scavenger")
	_spawn_npc(e_reg, _spot(e_xz, -4.0, 0.1, 10.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Gorge Raider")
	_spawn_npc(e_reg, _spot(e_xz, 14.0, 0.1, -6.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Gorge Raider")
	_spawn_npc(e_reg, _spot(e_xz, -16.0, 0.1, 2.0), FrontierNPC.Role.CANTINA_PATRON, "scout", "Stranded Salvager", false, 90.0)
	# Giant weathered crashed freighter hulk props in the gorge!
	if not KessaraPlaces.USE_NEW:
		_spawn_wreck_hulk(e_reg, _spot(e_xz, 16.0, 1.2, 16.0), Vector3(12.0, 35.0, -18.0), pad_mat)
	var w2_xz := Vector2(584.0, 345.0) if KessaraPlaces.USE_NEW else Vector2(142.0, -35.0)
	var w2_reg := _make_region_node(parent, "Region_gorge_wreck_mid", w2_xz, wrap_entries)
	region_nodes.append(w2_reg)
	if not KessaraPlaces.USE_NEW:
		_spawn_wreck_hulk(w2_reg, Vector3(0.0, sample_height(w2_xz.x, w2_xz.y) + 1.0, 0.0), Vector3(-10.0, 118.0, 22.0), pad_mat)

	# 5. SE — Imperial Ridge Outpost
	var se_xz: Vector2 = REGIONS["imp_bunker"]["pos"]
	var se_reg := _make_region_node(parent, "Region_imp_bunker", se_xz, wrap_entries)
	region_nodes.append(se_reg)
	_pad_with_beacon(se_reg, _spot(se_xz, -12.0, 0.15, -8.0), Color(0.95, 0.28, 0.20), pad_mat)
	KessaraScenery.house(se_reg, "imperial_bunker", _spot(se_xz, 6.0, 0.0, -2.0), -135.0, "Imperial Relay Console (clear Heat)", "relay", pbr_builder)
	_spawn_npc(se_reg, _spot(se_xz, -2.0, 0.1, 10.0), FrontierNPC.Role.RAIDER_ENEMY, "officer", "Ridge Commander", true)
	_spawn_npc(se_reg, _spot(se_xz, 8.0, 0.1, 12.0), FrontierNPC.Role.RAIDER_ENEMY, "stormtrooper", "Stormtrooper", true)
	_spawn_npc(se_reg, _spot(se_xz, -10.0, 0.1, 6.0), FrontierNPC.Role.RAIDER_ENEMY, "stormtrooper", "Stormtrooper", true)
	_spawn_npc(se_reg, _spot(se_xz, 14.0, 0.1, 8.0), FrontierNPC.Role.TRAINING_TURRET, "", "Bunker Turret", true)
	_spawn_resource(se_reg, _spot(se_xz, -16.0, 0.0, 6.0), "circuits")

	_spawn_npc(se_reg, _spot(se_xz, -24.0, 0.1, -16.0), FrontierNPC.Role.CANTINA_PATRON, "raider", "Imperial Deserter", false, 60.0)

	# 6. SW — Bone Dunes & Smuggler Hideout
	var sw_xz: Vector2 = REGIONS["bone_dunes"]["pos"]
	var sw_reg := _make_region_node(parent, "Region_bone_dunes", sw_xz, wrap_entries)
	region_nodes.append(sw_reg)
	KessaraScenery.house(sw_reg, "smuggler_safehouse", _spot(sw_xz, -8.0, 0.0, 6.0), 125.0, "Smuggler Stash Locker", "locker", pbr_builder)
	_spawn_crate(sw_reg, _spot(sw_xz, 4.0, 0.0, 2.0), "smuggler cache", 1)
	_spawn_resource(sw_reg, _spot(sw_xz, 10.0, 0.0, -8.0), "tibanna")
	_spawn_npc(sw_reg, _spot(sw_xz, -1.0, 0.1, 8.0), FrontierNPC.Role.CANTINA_PATRON, "raider", "Dune Smuggler", false, -120.0)
	_spawn_npc(sw_reg, _spot(sw_xz, 17.0, 0.1, -8.0), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Bone Collector", false, 140.0)
	# Giant curved pale desert Leviathan ribcage bone arches!
	if not KessaraPlaces.USE_NEW:
		_build_bone_arch_set(sw_reg, _spot(sw_xz, 26.0, 0.0, -18.0), 22.0)

	# 7. West — Windsteppes Watchtower
	var w_xz: Vector2 = REGIONS["watchtower"]["pos"]
	var w_reg := _make_region_node(parent, "Region_watchtower", w_xz, wrap_entries)
	region_nodes.append(w_reg)
	KessaraScenery.house(w_reg, "ranger_watchtower", _spot(w_xz, 0.0, 0.0, 0.0), 90.0, "Ranger Lookout Crate", "locker", pbr_builder)
	_spawn_resource(w_reg, _spot(w_xz, 10.0, 0.0, -8.0), "durasteel")
	_spawn_npc(w_reg, _spot(w_xz, 8.0, 0.1, 6.0), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Windsteppe Ranger")
	if not KessaraPlaces.USE_NEW:
		_build_stone_arch(w_reg, _spot(w_xz, 28.0, 0.0, 24.0), 18.0, rock_mat)

	# Jorru's herder camp north-west of the walls; the herd "jorru" grazes around it
	var camp := _make_region_node(parent, "HerderCamp", KessaraPlaces.HERDER_CAMP, wrap_entries)
	region_nodes.append(camp)
	for p: Array in [["prop_crate", -1.7, -2.4, 20.0], ["prop_barrel", 1.8, -2.6, 0.0], ["prop_barrel", 2.5, -2.0, 70.0], ["prop_amphora", -2.4, -1.4, 0.0], ["street_lantern", 3.4, 0.4, 0.0]]:
		var prop := (load("res://assets/models/worlds/mos_vespera/%s.glb" % p[0]) as PackedScene).instantiate() as Node3D
		camp.add_child(prop)
		prop.position = _spot(KessaraPlaces.HERDER_CAMP, p[1], 0.0, p[2])
		prop.rotation_degrees.y = p[3]
		for mi in prop.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).create_trimesh_collision()
		KessaraScenery.solid(prop)
	KessaraScenery.part(camp, "tent_ochre", Transform3D(Basis(Vector3.UP, 0.25), _spot(KessaraPlaces.HERDER_CAMP, -0.6, 0.0, -5.4)))
	_spawn_npc(camp, _spot(KessaraPlaces.HERDER_CAMP, 0.0, 0.1, 0.6), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Jorru", false, 180.0)

	if KessaraPlaces.USE_NEW:
		region_nodes.append(_make_region_node(parent, "Region_ne_bridge", Vector2(79.0, -137.0), wrap_entries))
		for reg in region_nodes:
			KessaraScenery.mark(reg, String(reg.name).trim_prefix("Region_"))

	# Outer regions are 260–480m from Mos Vespera (outside shadow max distance); disable shadow casting on all of them.
	for reg in region_nodes:
		for gi in reg.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if KessaraPlaces.USE_NEW:
		KessaraCamps.build(parent, wrap_entries, region_nodes)  # after that loop: people stand close to these tents, they need their shadows


static func _nature_cell_index(wx: float, wz: float) -> Vector2i:
	var cell_sz: float = WORLD_SIZE / float(NATURE_CELLS_PER_AXIS)
	var gx: int = clampi(int(floor((wrapf(wx, -WRAP_HALF, WRAP_HALF) + WRAP_HALF) / cell_sz)), 0, NATURE_CELLS_PER_AXIS - 1)
	var gz: int = clampi(int(floor((wrapf(wz, -WRAP_HALF, WRAP_HALF) + WRAP_HALF) / cell_sz)), 0, NATURE_CELLS_PER_AXIS - 1)
	return Vector2i(gx, gz)


static func _build_nature_and_biomes(parent: Node3D, pbr_builder: Callable, wrap_entries: Array[Dictionary]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202661

	# Create 4×4 = 16 wrappable nature cells (each 360m × 360m) so palms/hoodoos/boulders/cairns wrap seamlessly!
	var cell_sz: float = WORLD_SIZE / float(NATURE_CELLS_PER_AXIS)
	var cells: Array[Dictionary] = []
	for gz in NATURE_CELLS_PER_AXIS:
		for gx in NATURE_CELLS_PER_AXIS:
			var cx: float = -WRAP_HALF + (float(gx) + 0.5) * cell_sz
			var cz: float = -WRAP_HALF + (float(gz) + 0.5) * cell_sz
			var node := Node3D.new()
			node.name = "NatureCell_%d_%d" % [gx, gz]
			node.position = Vector3(cx, 0.0, cz)
			parent.add_child(node)
			var col_body := StaticBody3D.new()
			col_body.name = "CellColliders_%d_%d" % [gx, gz]
			col_body.collision_layer = 1 << 0
			col_body.collision_mask = 0
			node.add_child(col_body)
			wrap_entries.append({"node": node, "base_xz": Vector2(cx, cz)})
			cells.append({
				"node": node,
				"col": col_body,
				"origin": Vector3(cx, 0.0, cz),
				"trunks": [] as Array[Transform3D],
				"fronds": [] as Array[Transform3D],
				"hoodoos": [] as Array[Transform3D],
				"boulders": [] as Array[Transform3D],
				"scrub": [] as Array[Transform3D],
				"agave": [] as Array[Transform3D],
				"cairns": [] as Array[Transform3D],
			})

	# 1. Stylized Clone Wars Desert Palm Trees (Oasis + sheltered valleys)
	var palm_spots: Array[Vector2] = []
	for i in 26:
		var ang: float = TAU * float(i) / 26.0 + rng.randf_range(-0.1, 0.1)
		var r: float = rng.randf_range(24.0, 44.0)
		palm_spots.append(Vector2(282.0 + cos(ang) * r, -278.0 + sin(ang) * r))
	for i in 12:
		palm_spots.append(Vector2(-40.0 + rng.randf_range(-40.0, 40.0), -470.0 + rng.randf_range(-30.0, 40.0)))

	for pt in palm_spots:
		var gy: float = sample_height(pt.x, pt.y)
		if gy < -1.1:
			continue
		var gi: Vector2i = _nature_cell_index(pt.x, pt.y)
		var cell: Dictionary = cells[gi.y * NATURE_CELLS_PER_AXIS + gi.x]
		var orig: Vector3 = cell["origin"]
		var h: float = rng.randf_range(6.4, 9.6)
		var tilt := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0, TAU), rng.randf_range(-0.08, 0.08))
		var bas := Basis.from_euler(tilt)
		var lp := Vector3(pt.x - orig.x, gy + h * 0.48, pt.y - orig.z)
		(cell["trunks"] as Array[Transform3D]).append(Transform3D(bas.scaled(Vector3(1.0, h, 1.0)), lp))
		var crown_p := Vector3(pt.x - orig.x, gy + h * 0.96, pt.y - orig.z)
		for f in 8:
			var fang: float = TAU * float(f) / 8.0 + tilt.y + rng.randf_range(-0.14, 0.14)
			var f_pitch: float = deg_to_rad(rng.randf_range(108.0, 128.0))
			var fbas := Basis(Vector3.UP, fang) * Basis(Vector3.RIGHT, f_pitch)
			var f_dir: Vector3 = fbas.y
			(cell["fronds"] as Array[Transform3D]).append(Transform3D(fbas.scaled(Vector3(1.0, rng.randf_range(0.95, 1.25), 1.0)), crown_p + f_dir * 1.95))
			var tbas := Basis(Vector3.UP, fang) * Basis(Vector3.RIGHT, f_pitch + deg_to_rad(28.0))
			(cell["fronds"] as Array[Transform3D]).append(Transform3D(tbas.scaled(Vector3(0.76, 0.72, 1.0)), crown_p + f_dir * 3.7 + Vector3(0.0, -0.58, 0.0)))
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.42; cy.height = h
		cs.shape = cy; cs.position = Vector3(pt.x - orig.x, gy + h * 0.5, pt.y - orig.z)
		(cell["col"] as StaticBody3D).add_child(cs)

	# 2. Sandstone Hoodoos / Rock Spires across every quadrant (solid!)
	for i in 95:
		var rx: float = rng.randf_range(-WRAP_HALF + 35.0, WRAP_HALF - 35.0)
		var rz: float = rng.randf_range(-WRAP_HALF + 35.0, WRAP_HALF - 35.0)
		if _near_any_region(rx, rz, 44.0):
			continue
		var gy: float = sample_height(rx, rz)
		var sc: float = rng.randf_range(0.85, 2.3)
		var yaw: float = rng.randf_range(0.0, TAU)
		var gi: Vector2i = _nature_cell_index(rx, rz)
		var cell: Dictionary = cells[gi.y * NATURE_CELLS_PER_AXIS + gi.x]
		var orig: Vector3 = cell["origin"]
		(cell["hoodoos"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(1.2, 2.6), sc)), Vector3(rx - orig.x, gy + sc * 2.2, rz - orig.z)))
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 1.65 * sc; cy.height = 5.2 * sc
		cs.shape = cy; cs.position = Vector3(rx - orig.x, gy + sc * 2.4, rz - orig.z)
		(cell["col"] as StaticBody3D).add_child(cs)

	for i in 220:
		var rx: float = rng.randf_range(-WRAP_HALF + 20.0, WRAP_HALF - 20.0)
		var rz: float = rng.randf_range(-WRAP_HALF + 20.0, WRAP_HALF - 20.0)
		if _near_any_region(rx, rz, 34.0):
			continue
		var gy: float = sample_height(rx, rz)
		var sc: float = rng.randf_range(0.8, 2.8)
		var gi: Vector2i = _nature_cell_index(rx, rz)
		var cell: Dictionary = cells[gi.y * NATURE_CELLS_PER_AXIS + gi.x]
		var orig: Vector3 = cell["origin"]
		(cell["boulders"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(sc, sc * 0.72, sc * 0.9)), Vector3(rx - orig.x, gy + sc * 0.25, rz - orig.z)))
		var cs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = 0.85 * sc
		cs.shape = sp; cs.position = Vector3(rx - orig.x, gy + sc * 0.25, rz - orig.z)
		(cell["col"] as StaticBody3D).add_child(cs)

	# Dense stylized desert scrub bushes & agave rosettes filling open terrain!
	for i in 320:
		var rx: float = rng.randf_range(-WRAP_HALF + 14.0, WRAP_HALF - 14.0)
		var rz: float = rng.randf_range(-WRAP_HALF + 14.0, WRAP_HALF - 14.0)
		if _near_any_region(rx, rz, 28.0):
			continue
		var gy: float = sample_height(rx, rz)
		if gy < -1.0:
			continue
		var sc: float = rng.randf_range(0.75, 1.85)
		var gi: Vector2i = _nature_cell_index(rx, rz)
		var cell: Dictionary = cells[gi.y * NATURE_CELLS_PER_AXIS + gi.x]
		var orig: Vector3 = cell["origin"]
		(cell["scrub"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(sc, sc * 0.65, sc)), Vector3(rx - orig.x, gy + 0.32 * sc, rz - orig.z)))
		if i % 2 == 0:
			var ax: float = rx + rng.randf_range(-4.0, 4.0)
			var az: float = rz + rng.randf_range(-4.0, 4.0)
			var agi: Vector2i = _nature_cell_index(ax, az)
			var acell: Dictionary = cells[agi.y * NATURE_CELLS_PER_AXIS + agi.x]
			var aorig: Vector3 = acell["origin"]
			(acell["agave"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6)), Vector3(ax - aorig.x, sample_height(ax, az) + 0.55, az - aorig.z)))

	# 3. Winding Cairn-Marked Trade Roads linking Mos Vespera to all 7 outer regions!
	for rid in REGIONS.keys():
		if rid == "mos_vespera":
			continue
		var tgt: Vector2 = REGIONS[rid]["pos"]
		var steps: int = 9
		for s in range(1, steps):
			var t: float = float(s) / float(steps)
			var rp: Vector2 = Vector2.ZERO.lerp(tgt, t)
			if rp.length() < 46.0:
				continue
			var gy: float = sample_height(rp.x, rp.y)
			for side in [Vector2(2.8, 0.65), Vector2(-2.8, 0.52)]:
				var cxp: float = rp.x + side.x
				var cgi: Vector2i = _nature_cell_index(cxp, rp.y)
				var ccell: Dictionary = cells[cgi.y * NATURE_CELLS_PER_AXIS + cgi.x]
				var corig: Vector3 = ccell["origin"]
				(ccell["cairns"] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)), Vector3(cxp - corig.x, gy + side.y, rp.y - corig.z)))
				var ccs := CollisionShape3D.new()
				var cbx := BoxShape3D.new()
				cbx.size = Vector3(0.75, 1.4, 0.75)
				ccs.shape = cbx; ccs.position = Vector3(cxp - corig.x, gy + side.y, rp.y - corig.z)
				(ccell["col"] as StaticBody3D).add_child(ccs)

	# Shared meshes across all 16 cells (minimum memory, fast MultiMesh batching!)
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.42, 0.30, 0.20); trunk_mat.roughness = 0.92
	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.24, 0.48, 0.22); frond_mat.roughness = 0.86
	var rock_mat: Material = pbr_builder.call("canyon_strata", Color(0.92, 0.78, 0.64), Vector2(0.5, 0.5), true, 0.14, 0.94, 0.0)
	var scrub_mat := StandardMaterial3D.new()
	scrub_mat.albedo_color = Color(0.46, 0.44, 0.26); scrub_mat.roughness = 0.96
	var agave_mat := StandardMaterial3D.new()
	agave_mat.albedo_color = Color(0.32, 0.50, 0.34); agave_mat.roughness = 0.88
	var cairn_mat := StandardMaterial3D.new()
	cairn_mat.albedo_color = Color(0.68, 0.52, 0.38); cairn_mat.roughness = 0.92

	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.17; t_mesh.bottom_radius = 0.36; t_mesh.height = 1.0; t_mesh.radial_segments = 7; t_mesh.material = trunk_mat
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(0.92, 3.4, 0.10); f_mesh.material = frond_mat
	var h_mesh := CylinderMesh.new()
	h_mesh.top_radius = 1.1; h_mesh.bottom_radius = 2.2; h_mesh.height = 5.0; h_mesh.radial_segments = 7; h_mesh.material = rock_mat
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 1.0; b_mesh.height = 1.6; b_mesh.radial_segments = 7; b_mesh.rings = 4; b_mesh.material = rock_mat
	var s_mesh := SphereMesh.new()
	s_mesh.radius = 0.72; s_mesh.height = 1.1; s_mesh.radial_segments = 6; s_mesh.rings = 3; s_mesh.material = scrub_mat
	var a_mesh := CylinderMesh.new()
	a_mesh.top_radius = 0.12; a_mesh.bottom_radius = 0.45; a_mesh.height = 1.4; a_mesh.radial_segments = 5; a_mesh.material = agave_mat
	var c_mesh := BoxMesh.new()
	c_mesh.size = Vector3(0.62, 1.35, 0.56); c_mesh.material = cairn_mat

	for cell in cells:
		var cnode: Node3D = cell["node"]
		_add_mm(cnode, "Nature_PalmTrunks", t_mesh, cell["trunks"])
		_add_mm(cnode, "Nature_PalmFronds", f_mesh, cell["fronds"])
		_add_mm(cnode, "Nature_Hoodoos", h_mesh, cell["hoodoos"])
		_add_mm(cnode, "Nature_Boulders", b_mesh, cell["boulders"])
		_add_mm(cnode, "Nature_DesertScrub", s_mesh, cell["scrub"])
		_add_mm(cnode, "Nature_AgaveCacti", a_mesh, cell["agave"])
		_add_mm(cnode, "TradeRoad_Cairns", c_mesh, cell["cairns"])


static func _near_any_region(x: float, z: float, extra_pad: float) -> bool:
	for rid in REGIONS.keys():
		var rp: Vector2 = REGIONS[rid]["pos"]
		var dx: float = wrapf(x - rp.x, -WRAP_HALF, WRAP_HALF)
		var dz: float = wrapf(z - rp.y, -WRAP_HALF, WRAP_HALF)
		if sqrt(dx * dx + dz * dz) < float(REGIONS[rid]["flat_r"]) + extra_pad:
			return true
	return false


static func _add_mm(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.extra_cull_margin = 0.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


static func _build_bone_arch_set(parent: Node3D, center: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.position = center
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)
	var bone_mat := StandardMaterial3D.new()
	bone_mat.albedo_color = Color(0.88, 0.82, 0.70); bone_mat.roughness = 0.88
	for i in 5:
		var z_off: float = float(i - 2) * 5.4
		for side in [-1.0, 1.0]:
			var sb := StaticBody3D.new()
			sb.position = Vector3(side * 6.5, 4.2, z_off)
			sb.rotation_degrees = Vector3(0.0, 0.0, side * 32.0)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(1.1, 10.5, 1.2)
			cs.shape = bs; sb.add_child(cs)
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = bs.size; bm.material = bone_mat; mi.mesh = bm; sb.add_child(mi)
			root.add_child(sb)


static func _build_stone_arch(parent: Node3D, center: Vector3, yaw_deg: float, mat: Material) -> void:
	var root := Node3D.new()
	root.position = center
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)
	for side in [-1.0, 1.0]:
		var leg := StaticBody3D.new()
		leg.position = Vector3(side * 7.5, 5.5, 0.0)
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4.2, 12.0, 4.6)
		cs.shape = bs; leg.add_child(cs)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size; mi.mesh = bm; mi.material_override = mat; leg.add_child(mi)
		root.add_child(leg)
	var span := StaticBody3D.new()
	span.position = Vector3(0.0, 11.4, 0.0)
	var scs := CollisionShape3D.new(); var sbs := BoxShape3D.new(); sbs.size = Vector3(19.0, 3.0, 4.8)
	scs.shape = sbs; span.add_child(scs)
	var smi := MeshInstance3D.new(); var sbm := BoxMesh.new(); sbm.size = sbs.size; smi.mesh = sbm; smi.material_override = mat; span.add_child(smi)
	root.add_child(span)


static func _spawn_wreck_hulk(parent: Node3D, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.collision_layer = 1 << 0
	for p in [
		[Vector3(4.8, 2.8, 12.0), Vector3.ZERO],
		[Vector3(11.0, 0.8, 3.8), Vector3(0.0, 0.3, 1.4)],
	]:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = p[0]
		cs.shape = bs; cs.position = p[1]; sb.add_child(cs)
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = p[0]
		mi.mesh = bm; mi.position = p[1]; mi.material_override = mat; sb.add_child(mi)
	parent.add_child(sb)


static func _pad_with_beacon(parent: Node3D, pos: Vector3, col: Color, pad_mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 1 << 0
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(22.0, 0.5, 22.0)
	cs.shape = bs; sb.add_child(cs)
	parent.add_child(sb)
	if KessaraPlaces.USE_NEW:
		KessaraScenery.mark(sb, "pad")
	else:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size; mi.mesh = bm; mi.material_override = pad_mat; sb.add_child(mi)

	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.20; cm.bottom_radius = 0.32; cm.height = 8.5; cm.radial_segments = 8
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.24, 0.25, 0.28); cm.material = pm
	pole.mesh = cm; pole.position = pos + Vector3(10.0, 4.25, 10.0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pole.visible = not KessaraPlaces.USE_NEW
	parent.add_child(pole)

	var orb := MeshInstance3D.new()
	var sp := SphereMesh.new(); sp.radius = 0.62; sp.height = 1.24; sp.radial_segments = 12; sp.rings = 8
	var omat := StandardMaterial3D.new(); omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; omat.albedo_color = col; sp.material = omat
	orb.mesh = sp; orb.position = pos + Vector3(10.0, 8.8, 10.0)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(orb)


static func _spawn_crate(parent: Node3D, pos: Vector3, label: String, tier: int) -> void:
	var sc := SalvageCrate.new()
	sc.position = pos
	sc.crate_label = label
	sc.loot_tier = tier
	parent.add_child(sc)


static func _spawn_resource(parent: Node3D, pos: Vector3, rtype: String) -> void:
	if KessaraPlaces.USE_NEW:
		return  # KessaraOres places them
	var rn := ResourceNode.new()
	rn.resource_type = rtype
	rn.position = pos
	parent.add_child(rn)


static func _spawn_npc(parent: Node3D, pos: Vector3, role: FrontierNPC.Role, variant: String, dname: String, is_imp: bool = false, yaw_deg: float = 0.0) -> void:
	var npc := NPC_SCENE.instantiate() as FrontierNPC
	npc.role = role
	npc.visual_variant = variant
	npc.display_name = dname
	npc.is_imperial = is_imp
	npc.position = pos
	npc.rotation_degrees.y = yaw_deg
	parent.add_child(npc)
