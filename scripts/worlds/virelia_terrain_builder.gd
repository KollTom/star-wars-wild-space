class_name VireliaTerrainBuilder
extends RefCounted

# Gold-Bar Lush Kyber Sanctuary Moon Builder — VIRELIA (1440m × 1440m seamless wrap-around!).
# Hub "Sylvan Spire Sanctuary" (0,0) features:
#   - Mossy carved-stone sanctuary plaza + shimmering turquoise ritual pool + stone lanterns
#   - Towering ancient gnarled canopy trees w/ hanging bioluminescent cyan vines
#   - Elevated North Kyber Temple terrace w/ carved archway, twin Kyber spires & Force Shrine
#   - Enterable curved timber-and-stone Sanctuary Lodge (Sabacc table + herbalist counter)
#   - Moss-carved stone landing pad on East promontory + woven-leaf artisan market stalls
# Plus 2 living secondary towns (Mistwood Canopy Village & Emerald Terraces Outpost) w/ NPCs & Vehicle Spawners!

const WRAP_HALF: float = 720.0
const WORLD_SIZE: float = 1440.0
const CHUNKS_PER_AXIS: int = 4
const QUADS_PER_CHUNK: int = 20
const GRID_N: int = CHUNKS_PER_AXIS * QUADS_PER_CHUNK
const NATURE_CELLS_PER_AXIS: int = 4
const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const KIT_BASE := "res://assets/models/worlds/virelia/"

const REGIONS: Dictionary = {
	"sylvan_spire":     {"name": "Sylvan Spire Sanctuary", "pos": Vector2(0.0, 0.0),      "kind": "city",     "target_y": 0.0,  "flat_r": 44.0, "blend_r": 88.0, "desc": "Ancient mossy stone sanctuary with Kyber Temple, ritual pool, lodge & landing pad."},
	"mistwood_village": {"name": "Mistwood Canopy Village","pos": Vector2(-290.0, -250.0),"kind": "town",     "target_y": 5.0,  "flat_r": 34.0, "blend_r": 82.0, "desc": "Timber canopy village beneath giant elder trees with friendly villagers & Vehicle Spawner."},
	"crystal_lagoon":   {"name": "Kyber Mirror Lagoon",    "pos": Vector2(280.0, -260.0), "kind": "lagoon",   "target_y": -0.8, "flat_r": 38.0, "blend_r": 88.0, "desc": "Luminous turquoise crater lake ringed by giant Kyber spires & sanctuary pier."},
	"elder_ruins":      {"name": "High Elder Monoliths",   "pos": Vector2(-30.0, -480.0), "kind": "ruins",    "target_y": 12.0, "flat_r": 30.0, "blend_r": 84.0, "desc": "Ancient mossy stone colonnade and towering carved Jedi-era archways."},
	"emerald_outpost":  {"name": "Emerald Terraces",       "pos": Vector2(390.0, 90.0),   "kind": "town",     "target_y": 6.5,  "flat_r": 34.0, "blend_r": 82.0, "desc": "Stepped trading town with landing pad, Ranger Lodge, traders & Vehicle Spawner."},
	"sunken_vault":     {"name": "Sunken Temple Vault",    "pos": Vector2(-350.0, 330.0), "kind": "vault",    "target_y": -4.5, "flat_r": 34.0, "blend_r": 86.0, "desc": "Misty hollow ruins patrolled by Kyber poachers guarding high-tier relics."},
	"starlight_ridge":  {"name": "Starlight Observatory",  "pos": Vector2(270.0, 370.0),  "kind": "tower",    "target_y": 13.5, "flat_r": 26.0, "blend_r": 82.0, "desc": "High emerald ridge crowned by an ancient stone star-ring & crystal beacon."},
}

const WATER_LEVEL_Y: float = -1.2


static func _qstep(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func stream_z(x: float) -> float:
	var k: float = TAU / WORLD_SIZE
	return -18.0 + cos(x * k * 1.0 - 0.5) * 85.0 * 0.45 + sin(x * k * 2.0) * 32.0


static func sample_height(x: float, z: float) -> float:
	var k: float = TAU / WORLD_SIZE
	var px: float = x * k
	var pz: float = z * k
	var h: float = 4.6
	h += cos(px * 1.0 + 0.5) * sin(pz * 1.0 + 0.2) * 5.2
	h += sin(px * 2.0 - pz * 1.0 + 0.6) * 3.2
	h += cos(px * 3.0 + pz * 2.0 - 0.3) * 1.9
	h += sin(px * 5.0 - pz * 3.0) * 0.95

	# Soft sculpted emerald stream meandering across valley
	var dz_s: float = absf(wrapf(z - stream_z(x), -WRAP_HALF, WRAP_HALF))
	var s_mask: float = 1.0 - _qstep(8.0, 26.0, dz_s)
	h = lerpf(h, -3.2, s_mask * 0.72)

	# Blend smoothly to all 7 named towns/landmarks
	for rid in REGIONS.keys():
		var r: Dictionary = REGIONS[rid]
		var rp: Vector2 = r["pos"]
		var dx: float = wrapf(x - rp.x, -WRAP_HALF, WRAP_HALF)
		var dz: float = wrapf(z - rp.y, -WRAP_HALF, WRAP_HALF)
		var d: float = sqrt(dx * dx + dz * dz)
		var fr: float = float(r["flat_r"])
		var br: float = float(r["blend_r"])
		if d < br:
			var w: float = 1.0 - _qstep(fr, br, d)
			h = lerpf(h, float(r["target_y"]), w)

	# Carve Crystal Mirror Lagoon water basin at (280, -260)
	var ldx: float = wrapf(x - 280.0, -WRAP_HALF, WRAP_HALF)
	var ldz: float = wrapf(z - (-260.0), -WRAP_HALF, WRAP_HALF)
	var ld: float = sqrt(ldx * ldx + ldz * ldz)
	if ld < 38.0:
		h = lerpf(h, -3.6, 1.0 - _qstep(12.0, 36.0, ld))

	# Shallow sanctuary ritual pool depression right in front of Sylvan Temple at (0, -10)
	var pdx: float = wrapf(x, -WRAP_HALF, WRAP_HALF)
	var pdz: float = wrapf(z - (-10.0), -WRAP_HALF, WRAP_HALF)
	var pd: float = sqrt(pdx * pdx + pdz * pdz)
	if pd < 9.5:
		h = lerpf(h, -1.5, 1.0 - _qstep(4.0, 9.0, pd))

	return h


static func _biome_color(_x: float, _z: float, y: float, n: Vector3) -> Color:
	var deep_moss := Color(0.11, 0.28, 0.20)
	var lush_teal := Color(0.16, 0.40, 0.30)
	var slate := Color(0.24, 0.33, 0.34)
	var sand_bank := Color(0.30, 0.48, 0.44)
	var c: Color = deep_moss.lerp(lush_teal, clampf(smoothstep(0.0, 9.0, y), 0.0, 1.0))
	c = c.lerp(slate, clampf((1.0 - n.y) * 2.2, 0.0, 0.72))
	if y < -0.5:
		c = c.lerp(sand_bank, clampf(smoothstep(-0.5, -2.5, y) * 0.75, 0.0, 0.75))
	return c


static func get_vehicle_terminals() -> Array[Dictionary]:
	return [
		{"planet": "virelia", "label": "Sylvan Spire Sanctuary",  "term_pos": Vector3(-10.0, 0.0, 8.0),      "bay_pos": Vector3(-6.2, 0.85, 8.0)},
		{"planet": "virelia", "label": "Mistwood Canopy Village", "term_pos": Vector3(-282.0, 5.0, -242.0),  "bay_pos": Vector3(-277.5, 5.85, -242.0)},
		{"planet": "virelia", "label": "Emerald Terraces",        "term_pos": Vector3(382.0, 6.5, 98.0),     "bay_pos": Vector3(386.5, 7.35, 98.0)},
	]


static func get_interactive_stations() -> Array[Dictionary]:
	return [
		{"id": "sabacc",          "pos": Vector3(-14.0, 0.0, 2.0),    "radius": 3.4, "prompt": "Play Corellian Sabacc (Sanctuary Lodge)"},
		{"id": "vendor",          "pos": Vector3(-8.8, 0.0, 1.5),     "radius": 3.1, "prompt": "Sanctuary Alloy & Parts Stall"},
		{"id": "munitions_stall", "pos": Vector3(-4.2, 0.0, 5.2),     "radius": 3.1, "prompt": "Munitions & Grenade Quartermaster"},
		{"id": "food_stall",      "pos": Vector3(-8.8, 0.0, -4.5),    "radius": 3.1, "prompt": "Sanctuary Tea & Rations Stall"},
		{"id": "shipyard_broker", "pos": Vector3(13.2, 0.0, 10.5),    "radius": 3.2, "prompt": "Shipyard & Speeder Broker"},
		{"id": "bounties",        "pos": Vector3(-9.5, 0.0, -9.2),    "radius": 3.0, "prompt": "Bounty Guild Board"},
		{"id": "wardrobe_plaza",  "pos": Vector3(-7.2, 0.0, 12.2),    "radius": 2.9, "prompt": "Customize Appearance (Wardrobe Mirror)"},
		{"id": "slicing_terminal","pos": Vector3(7.4, 0.0, 3.6),      "radius": 3.0, "prompt": "Open Slicing Console"},
		{"id": "mission_table",   "pos": Vector3(4.5, 0.0, -4.5),     "radius": 3.0, "prompt": "Open Mission Table"},
		{"id": "terminal",        "pos": Vector3(16.5, 0.0, 10.5),    "radius": 3.6, "prompt": "Open Shipyard Terminal"},
	]


static func build_virelia_world(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "VireliaPeriodicTerrain"
	parent.add_child(root)
	var wrap_entries: Array[Dictionary] = []

	# 1. Fast curved-world emerald sanctuary terrain shader (NO inverse(MODEL_MATRIX)!)
	var t_sh := Shader.new()
	t_sh.code = """
shader_type spatial;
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
	float n = vnoise(v_wp.xz * 0.05) * 0.6 + vnoise(v_wp.xz * 0.16) * 0.4;
	vec3 col = COLOR.rgb * (0.86 + 0.24 * n);
	ALBEDO = col;
	ROUGHNESS = 0.90;
	METALLIC = 0.02;
}
"""
	var terr_mat := ShaderMaterial.new()
	terr_mat.shader = t_sh

	# 2. Precompute periodic terrain mesh chunks (16 chunks, shadow off)
	var stride: int = GRID_N + 1
	var step_sz: float = WORLD_SIZE / float(GRID_N)
	var chunk_sz: float = WORLD_SIZE / float(CHUNKS_PER_AXIS)
	var heights := PackedFloat32Array(); heights.resize(stride * stride)
	for iz in stride:
		var pz: float = -WRAP_HALF + float(iz) * step_sz
		var roff: int = iz * stride
		for ix in stride:
			heights[roff + ix] = sample_height(-WRAP_HALF + float(ix) * step_sz, pz)

	var normals := PackedVector3Array(); normals.resize(stride * stride)
	var colors := PackedColorArray(); colors.resize(stride * stride)
	for iz in stride:
		var pz: float = -WRAP_HALF + float(iz) * step_sz
		var zm: int = (iz - 1 + GRID_N) % GRID_N
		var zp: int = (iz + 1) % GRID_N
		var roff: int = iz * stride
		for ix in stride:
			var px: float = -WRAP_HALF + float(ix) * step_sz
			var xm: int = (ix - 1 + GRID_N) % GRID_N
			var xp: int = (ix + 1) % GRID_N
			var n := Vector3(heights[roff + xm] - heights[roff + xp], step_sz * 2.0, heights[zm * stride + ix] - heights[zp * stride + ix]).normalized()
			normals[roff + ix] = n
			colors[roff + ix] = _biome_color(px, pz, heights[roff + ix], n)

	for cz in CHUNKS_PER_AXIS:
		for cx in CHUNKS_PER_AXIS:
			var gx0: int = cx * QUADS_PER_CHUNK; var gz0: int = cz * QUADS_PER_CHUNK
			var cx_mid: float = -WRAP_HALF + (float(cx) + 0.5) * chunk_sz
			var cz_mid: float = -WRAP_HALF + (float(cz) + 0.5) * chunk_sz
			var cn := Node3D.new()
			cn.name = "VireliaChunk_%d_%d" % [cx, cz]
			cn.position = Vector3(cx_mid, 0.0, cz_mid)
			root.add_child(cn)

			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var faces := PackedVector3Array(); faces.resize(QUADS_PER_CHUNK * QUADS_PER_CHUNK * 6)
			var fi: int = 0
			for iz in QUADS_PER_CHUNK:
				var giz: int = gz0 + iz
				var lz0: float = -chunk_sz * 0.5 + float(iz) * step_sz; var lz1: float = lz0 + step_sz
				var r0: int = giz * stride; var r1: int = (giz + 1) * stride
				for ix in QUADS_PER_CHUNK:
					var gix: int = gx0 + ix
					var lx0: float = -chunk_sz * 0.5 + float(ix) * step_sz; var lx1: float = lx0 + step_sz
					var i00: int = r0 + gix; var i10: int = r0 + gix + 1
					var i01: int = r1 + gix; var i11: int = r1 + gix + 1
					var p00 := Vector3(lx0, heights[i00], lz0); var p10 := Vector3(lx1, heights[i10], lz0)
					var p01 := Vector3(lx0, heights[i01], lz1); var p11 := Vector3(lx1, heights[i11], lz1)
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
			mi.mesh = st.commit(); mi.material_override = terr_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 0.0
			cn.add_child(mi)

			var sb := StaticBody3D.new(); sb.collision_layer = 1 << 0
			var cs := CollisionShape3D.new()
			var conc := ConcavePolygonShape3D.new(); conc.backface_collision = true; conc.set_faces(faces)
			cs.shape = conc; sb.add_child(cs); cn.add_child(sb)
			wrap_entries.append({"node": cn, "base_xz": Vector2(cx_mid, cz_mid)})

	# 3. Animated turquoise sanctuary water shader material
	var w_sh := load("res://assets/shaders/water_pool.gdshader") as Shader
	var wmat: ShaderMaterial = null
	if w_sh != null:
		wmat = ShaderMaterial.new()
		wmat.shader = w_sh

	# 4. Sylvan Spire Sanctuary Hub (0,0)
	var hub := _make_region(root, "Region_sylvan_spire", Vector2.ZERO, wrap_entries)
	_build_sylvan_hub(hub, wmat)

	# 5. Outer Living Towns & Landmarks (6 rich regions!)
	_build_outer_regions(root, wrap_entries, wmat)

	# 6. Wrappable Canopy Forest & Kyber Grove Cells (16 cells)
	_build_nature_cells(root, wrap_entries)

	return {
		"regions": REGIONS,
		"wrap_entries": wrap_entries,
		"terrain_root": root,
		"vehicle_terminals": get_vehicle_terminals(),
		"stations": get_interactive_stations(),
	}


static func _make_region(parent: Node3D, nm: String, base_xz: Vector2, wrap_entries: Array[Dictionary]) -> Node3D:
	var r := Node3D.new(); r.name = nm; r.position = Vector3(base_xz.x, 0.0, base_xz.y)
	parent.add_child(r)
	wrap_entries.append({"node": r, "base_xz": base_xz})
	return r


static func _place_glb(parent: Node3D, fn: String, pos: Vector3, yaw_deg: float = 0.0, scale_v: Vector3 = Vector3.ONE, collide: bool = true, cast_sh: bool = true) -> Node3D:
	var path: String = KIT_BASE + fn
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos; inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0); inst.scale = scale_v
	parent.add_child(inst)
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if collide and mi.mesh != null:
			mi.create_trimesh_collision()
			for ch in mi.get_children():
				if ch is StaticBody3D:
					(ch as StaticBody3D).collision_layer = 1 << 0
					(ch as StaticBody3D).collision_mask = 0
					for cs in ch.get_children():
						if cs is CollisionShape3D and (cs as CollisionShape3D).shape is ConcavePolygonShape3D:
							((cs as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
	return inst


static func _solid_box(parent: Node3D, sz: Vector3, pos: Vector3, col: Color, metal: float = 0.08, rough: float = 0.86, emit: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new(); sb.position = pos; sb.collision_layer = 1 << 0
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = sz
	cs.shape = bx; sb.add_child(cs)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz
	var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.metallic = metal; mat.roughness = rough
	if emit > 0.0:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true; mat.emission = col; mat.emission_energy_multiplier = emit
	bm.material = mat; mi.mesh = bm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(mi); parent.add_child(sb)
	return sb


static func _add_light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos; l.light_color = col; l.light_energy = energy; l.omni_range = rng
	l.distance_fade_enabled = true; l.distance_fade_begin = 26.0; l.distance_fade_length = 10.0
	l.shadow_enabled = false
	parent.add_child(l)


static func _spawn_npc(parent: Node3D, pos: Vector3, role: FrontierNPC.Role, variant: String, nm: String, tint: Color, planet: String = "virelia", waypoints: Array[Vector3] = [], yaw_deg: float = 0.0) -> FrontierNPC:
	var npc := NPC_SCENE.instantiate() as FrontierNPC
	npc.role = role; npc.visual_variant = variant; npc.display_name = nm
	npc.planet_id = planet; npc.outfit_tint = tint
	npc.position = pos; npc.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	npc.patrol_offsets = waypoints
	parent.add_child(npc)
	return npc


static func _build_sylvan_hub(hub: Node3D, wmat: ShaderMaterial) -> void:
	# Carved mossy stone plaza walkway (framing central glowing turquoise ritual pool!)
	_solid_box(hub, Vector3(36.0, 0.45, 22.0), Vector3(-2.0, -0.22, 9.0), Color(0.28, 0.36, 0.32), 0.05, 0.88)
	_solid_box(hub, Vector3(14.0, 0.45, 18.0), Vector3(-13.0, -0.22, -6.0), Color(0.28, 0.36, 0.32), 0.05, 0.88)
	_solid_box(hub, Vector3(14.0, 0.45, 18.0), Vector3(12.0, -0.22, -6.0), Color(0.28, 0.36, 0.32), 0.05, 0.88)
	# Stepping stone causeway across the glowing sanctuary pool straight toward the Kyber Temple!
	for sz in [-14.0, -10.5, -7.0, -3.5]:
		_solid_box(hub, Vector3(4.2, 0.32, 2.2), Vector3(0.0, 0.0, sz), Color(0.36, 0.42, 0.38), 0.05, 0.85)
	if wmat != null:
		var pool := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = Vector2(20.0, 18.0); pm.subdivide_width = 12; pm.subdivide_depth = 12
		pool.mesh = pm; pool.material_override = wmat; pool.position = Vector3(0.0, -0.18, -9.5)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hub.add_child(pool)

	# Elevated stepped mossy stone Kyber Temple Terrace (North center!)
	_solid_box(hub, Vector3(26.0, 1.2, 16.0), Vector3(0.0, 0.6, -26.5), Color(0.26, 0.34, 0.30), 0.04, 0.88)
	_solid_box(hub, Vector3(18.0, 1.0, 11.0), Vector3(0.0, 1.7, -28.0), Color(0.30, 0.38, 0.34), 0.04, 0.86)
	# Broad welcoming stone steps up to terrace
	_solid_box(hub, Vector3(6.8, 0.4, 2.4), Vector3(0.0, 0.2, -17.6), Color(0.32, 0.39, 0.35), 0.04, 0.86)
	_solid_box(hub, Vector3(6.8, 0.4, 2.4), Vector3(0.0, 0.6, -19.2), Color(0.32, 0.39, 0.35), 0.04, 0.86)
	_solid_box(hub, Vector3(6.8, 0.4, 2.4), Vector3(0.0, 1.0, -20.8), Color(0.32, 0.39, 0.35), 0.04, 0.86)
	_solid_box(hub, Vector3(6.8, 0.4, 2.2), Vector3(0.0, 1.6, -22.8), Color(0.34, 0.42, 0.36), 0.04, 0.86)

	# 1. Monolithic Carved Stone Kyber Temple Archway + Twin Glowing Kyber Spires + Force Shrine!
	_place_glb(hub, "virelia_temple_arch.glb", Vector3(0.0, 1.2, -21.5), 0.0, Vector3.ONE, true, true)
	_place_glb(hub, "virelia_kyber_spire.glb", Vector3(-9.5, 1.2, -26.5), 24.0, Vector3.ONE, true, false)
	_place_glb(hub, "virelia_kyber_spire.glb", Vector3(9.5, 1.2, -26.5), -32.0, Vector3.ONE, true, false)
	var shrine := ForceShrine.new()
	shrine.shrine_name = "Virelia Kyber Temple"
	shrine.planet_id = "virelia"
	shrine.position = Vector3(0.0, 2.22, -28.0)
	hub.add_child(shrine)

	# 2. Towering Ancient Gnarled Canopy Trees framing the sanctuary silhouette!
	for tr in [
		[Vector3(-22.0, -0.4, -22.0), 18.0, Vector3(1.15, 1.15, 1.15)],
		[Vector3(22.0, -0.4, -20.0), -42.0, Vector3(1.22, 1.20, 1.22)],
		[Vector3(-14.0, -0.4, -36.0), 75.0, Vector3(1.30, 1.35, 1.30)],
		[Vector3(16.0, -0.4, -36.0), -110.0, Vector3(1.25, 1.28, 1.25)],
		[Vector3(-26.0, -0.4, 14.0), 140.0, Vector3(1.05, 1.05, 1.05)],
	]:
		_place_glb(hub, "virelia_canopy_tree.glb", tr[0], tr[1], tr[2], true, true)

	# 3. Enterable Curved Timber Sanctuary Lodge (West plaza, facing East!)
	_place_glb(hub, "virelia_sanctuary_lodge.glb", Vector3(-16.5, 0.0, 2.0), 90.0, Vector3.ONE, true, true)
	# 4. Artisan Market Stalls + Carved Stone Pagoda Lanterns
	_place_glb(hub, "virelia_market_stall.glb", Vector3(-9.2, 0.0, 1.5), 90.0, Vector3.ONE, true, false)
	_place_glb(hub, "virelia_market_stall.glb", Vector3(-9.2, 0.0, -4.5), 90.0, Vector3.ONE, true, false)
	for lp in [Vector3(-5.2, 0.0, -1.8), Vector3(5.2, 0.0, -1.8), Vector3(-5.2, 0.0, -16.8), Vector3(5.2, 0.0, -16.8), Vector3(15.5, 0.0, 3.0), Vector3(-11.5, 0.0, 11.5)]:
		_place_glb(hub, "virelia_stone_lantern.glb", lp, 0.0, Vector3.ONE, true, false)

	# 5. Ancient Moss-Carved Stone Landing Pad (East promontory, 26, 0, 10.5)
	_solid_box(hub, Vector3(24.0, 0.55, 24.0), Vector3(26.0, -0.22, 10.5), Color(0.28, 0.36, 0.34), 0.16, 0.80)
	_solid_box(hub, Vector3(14.0, 0.5, 10.0), Vector3(12.0, -0.22, 10.5), Color(0.26, 0.34, 0.31), 0.12, 0.84)
	_solid_box(hub, Vector3(0.45, 0.25, 22.0), Vector3(37.4, 0.12, 10.5), Color(0.28, 0.92, 1.0), 0.0, 0.3, 2.2)
	_solid_box(hub, Vector3(22.0, 0.25, 0.45), Vector3(26.0, 0.12, -1.0), Color(0.28, 0.92, 1.0), 0.0, 0.3, 2.2)
	# Shipyard Terminal, Wardrobe Mirror & Bounty Board
	_solid_box(hub, Vector3(1.1, 1.75, 0.7), Vector3(16.5, 0.88, 10.5), Color(0.26, 0.34, 0.32), 0.2, 0.75)
	_solid_box(hub, Vector3(0.76, 0.46, 0.08), Vector3(16.0, 1.28, 10.5), Color(0.32, 0.92, 1.0), 0.0, 0.2, 2.8)
	_solid_box(hub, Vector3(1.4, 2.2, 0.65), Vector3(-7.2, 1.1, 12.2), Color(0.26, 0.28, 0.24), 0.2, 0.7)
	_solid_box(hub, Vector3(1.0, 1.4, 0.08), Vector3(-7.2, 1.2, 11.84), Color(0.36, 0.90, 0.92), 0.0, 0.2, 1.6)
	_solid_box(hub, Vector3(1.8, 2.1, 0.35), Vector3(-9.5, 1.05, -9.2), Color(0.24, 0.26, 0.22), 0.2, 0.8)
	_solid_box(hub, Vector3(1.4, 1.0, 0.08), Vector3(-9.5, 1.25, -9.0), Color(0.38, 0.92, 0.84), 0.0, 0.2, 2.0)
	# Holonet Slicing Console
	_solid_box(hub, Vector3(0.95, 1.55, 0.62), Vector3(7.4, 0.78, 3.6), Color(0.14, 0.20, 0.19), 0.62, 0.46)
	_solid_box(hub, Vector3(0.72, 0.42, 0.08), Vector3(7.4, 1.18, 3.94), Color(0.32, 0.94, 0.62), 0.0, 0.2, 2.6)
	# Mission Table (clear of Slicing Console)
	_solid_box(hub, Vector3(2.2, 0.88, 1.3), Vector3(4.5, 0.44, -4.5), Color(0.24, 0.28, 0.24), 0.22, 0.78)
	_solid_box(hub, Vector3(1.85, 0.06, 0.98), Vector3(4.5, 0.91, -4.5), Color(0.88, 0.84, 0.64), 0.05, 0.60, 0.35)

	# 6. Resources & Luminous Sanctuary Spores
	for info in [
		[Vector3(-18.5, 0.0, -8.5), "kyber"],
		[Vector3(11.5, 0.0, -8.5), "circuits"],
		[Vector3(14.5, 0.0, 18.5), "kyber"],
	]:
		var rn := ResourceNode.new(); rn.resource_type = info[1]; rn.position = info[0]; hub.add_child(rn)

	_add_light(hub, Vector3(0.0, 5.2, -26.0), Color(0.32, 0.92, 1.0), 3.4, 38.0)
	_add_light(hub, Vector3(-13.5, 3.2, 2.0), Color(0.88, 0.92, 0.68), 2.4, 18.0)

	var spores := GPUParticles3D.new()
	spores.name = "VireliaSpores"
	spores.position = Vector3(0.0, 3.0, -10.0)
	spores.amount = 64
	spores.lifetime = 6.5
	spores.visibility_aabb = AABB(Vector3(-34, -4, -34), Vector3(68, 20, 68))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(28.0, 6.0, 26.0)
	pm.gravity = Vector3(0.15, 0.35, 0.12)
	pm.initial_velocity_min = 0.2; pm.initial_velocity_max = 0.65
	pm.color = Color(0.36, 0.96, 1.0, 0.85)
	spores.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(0.14, 0.14)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_color = Color(0.38, 0.96, 1.0)
	qm.material = smat; spores.draw_pass_1 = qm
	hub.add_child(spores)

	# 7. Living Sylvan Spire Pilgrims, Artisans, Scouts & Droids! (Safe outfit tints, zero rig edits!)
	var v_art := _spawn_npc(hub, Vector3(-7.6, 0.1, 1.5), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Kyber Artisan", Color(0.16, 0.56, 0.48, 0.68), "virelia", [], 90.0)
	v_art.can_talk = true
	v_art.npc_role_title = "Sanctuary Crystalwright"
	v_art.dialogue_lines = PackedStringArray([
		"Listen closely near the ritual pool — Kyber resonates strongest in quiet mist.",
		"Bring shards back to a Fabrication Workbench if you seek a truer emitter focus.",
	])
	var v_hrb := _spawn_npc(hub, Vector3(-7.6, 0.1, -4.5), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Herbalist", Color(0.24, 0.62, 0.38, 0.64), "virelia", [], 90.0)
	v_hrb.can_talk = true
	v_hrb.npc_role_title = "Grove Herbalist"
	v_hrb.dialogue_lines = PackedStringArray([
		"Warm emerald tea keeps the mist from your joints during long shrine vigils.",
		"Stop by the rations counter whenever your pack runs dry.",
	])
	var v_keep := _spawn_npc(hub, Vector3(-16.0, 0.45, 2.0), FrontierNPC.Role.CANTINA_PATRON, "scout", "Sanctuary Keeper", Color(0.18, 0.48, 0.52, 0.66), "virelia", [], 90.0)
	v_keep.can_talk = true
	v_keep.npc_role_title = "Keeper of Sylvan Spire"
	v_keep.mission_hook_id = "q_virelia_sanctuary"
	v_keep.dialogue_lines = PackedStringArray([
		"Poachers cut into the outer groves chasing raw Kyber veins.",
		"Drive them away from the shrine and meditate beneath the twin spires to steady the Force.",
	])
	_spawn_npc(hub, Vector3(0.5, 0.1, 4.5), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Temple Pilgrim", Color(0.72, 0.86, 0.78, 0.65), "virelia", [Vector3(-4.0, 0.0, 0.0), Vector3(4.5, 0.0, 2.0), Vector3(0.0, 0.0, -3.5)])
	_spawn_npc(hub, Vector3(-2.4, 0.1, -2.0), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Lantern Attendant", Color(0.24, 0.50, 0.44, 0.62), "virelia", [Vector3(0.0, 0.0, 0.0), Vector3(3.8, 0.0, 3.2), Vector3(-2.0, 0.0, 5.5)])
	_spawn_npc(hub, Vector3(3.4, 0.1, 5.2), FrontierNPC.Role.ASTROMECH_DROID, "", "R4-V3 Grove Droid", Color(0, 0, 0, 0), "virelia", [Vector3(4.0, 0.0, 0.0), Vector3(-2.5, 0.0, 3.0)])
	_spawn_npc(hub, Vector3(-2.8, 0.1, 5.0), FrontierNPC.Role.GONK_DROID, "", "GNK-9 Sanctuary Unit", Color(0, 0, 0, 0), "virelia", [Vector3(-2.5, 0.0, -2.0), Vector3(2.0, 0.0, 2.0)])
	_spawn_npc(hub, Vector3(-4.5, 0.1, -34.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Kyber Poacher", Color(0.32, 0.38, 0.28, 0.65), "virelia")


static func _build_outer_regions(root: Node3D, wrap_entries: Array[Dictionary], wmat: ShaderMaterial) -> void:
	# 1. Mistwood Canopy Village (-290, -250) — lush secondary canopy town w/ Vehicle Spawner!
	var mv_xz: Vector2 = REGIONS["mistwood_village"]["pos"]
	var mv_y: float = sample_height(mv_xz.x, mv_xz.y)
	var mv := _make_region(root, "Region_mistwood_village", mv_xz, wrap_entries)
	_solid_box(mv, Vector3(34.0, 0.6, 30.0), Vector3(0.0, mv_y - 0.25, 0.0), Color(0.24, 0.34, 0.28), 0.05, 0.88)
	_place_glb(mv, "virelia_temple_arch.glb", Vector3(0.0, mv_y, 12.5), 0.0, Vector3(0.75, 0.72, 0.75), true, false)
	_place_glb(mv, "virelia_sanctuary_lodge.glb", Vector3(-7.5, mv_y, -6.5), 25.0, Vector3(0.95, 0.95, 0.95), true, false)
	_place_glb(mv, "virelia_sanctuary_lodge.glb", Vector3(9.5, mv_y, -6.5), -110.0, Vector3(0.76, 0.74, 0.76), true, false)
	_place_glb(mv, "virelia_market_stall.glb", Vector3(5.5, mv_y, 2.0), -150.0, Vector3.ONE, true, false)
	_place_glb(mv, "virelia_market_stall.glb", Vector3(-4.0, mv_y, 6.2), 20.0, Vector3.ONE, true, false)
	for tr in [[Vector3(-15.5, mv_y - 0.5, -12.0), 25.0, 1.15], [Vector3(15.0, mv_y - 0.5, -11.0), -65.0, 1.10], [Vector3(-17.0, mv_y - 0.5, 4.0), 90.0, 1.0], [Vector3(17.5, mv_y - 0.5, 6.0), -140.0, 1.05], [Vector3(0.0, mv_y - 0.5, -18.5), 40.0, 1.25]]:
		_place_glb(mv, "virelia_canopy_tree.glb", tr[0], tr[1], Vector3.ONE * float(tr[2]), true, false)
	for ky in [Vector3(-13.0, mv_y, -2.5), Vector3(13.5, mv_y, -2.0), Vector3(-11.0, mv_y, 11.0), Vector3(11.0, mv_y, 11.0)]:
		_place_glb(mv, "virelia_kyber_spire.glb", ky, 15.0, Vector3(0.45, 0.45, 0.45), true, false)
	for lp in [Vector3(-6.0, mv_y, 11.5), Vector3(6.0, mv_y, 11.5), Vector3(-5.0, mv_y, -2.0), Vector3(5.0, mv_y, -2.0)]:
		_place_glb(mv, "virelia_stone_lantern.glb", lp, 0.0, Vector3.ONE, true, false)
	_spawn_npc(mv, Vector3(1.5, mv_y + 0.1, 1.0), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Mistwood Ranger", Color(0.20, 0.58, 0.42, 0.65), "virelia", [Vector3(-3.0, 0.0, 2.0), Vector3(4.0, 0.0, -2.0)])
	_spawn_npc(mv, Vector3(4.2, mv_y + 0.1, 2.2), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Woodwright", Color(0.32, 0.52, 0.36, 0.65), "virelia", [], -150.0)
	_spawn_npc(mv, Vector3(-3.0, mv_y + 0.1, 5.0), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Herbalist", Color(0.26, 0.62, 0.48, 0.64), "virelia", [], 20.0)
	_spawn_npc(mv, Vector3(-3.8, mv_y + 0.1, -1.8), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Canopy Pilgrim", Color(0.68, 0.84, 0.72, 0.65), "virelia", [Vector3(2.8, 0.0, 1.0), Vector3(-2.0, 0.0, 3.0)])
	_spawn_npc(mv, Vector3(-1.0, mv_y + 0.1, 8.5), FrontierNPC.Role.ASTROMECH_DROID, "", "R4-M2 Canopy Droid", Color(0, 0, 0, 0), "virelia", [Vector3(3.0, 0.0, 0.0)])
	var mv_rn := ResourceNode.new(); mv_rn.resource_type = "kyber"; mv_rn.position = Vector3(12.5, mv_y, 7.5); mv.add_child(mv_rn)
	_add_light(mv, Vector3(0.0, mv_y + 5.0, -2.0), Color(0.34, 0.90, 0.94), 3.0, 26.0)

	# 2. Emerald Terraces Outpost (390, 90) — stepped trading town w/ Vehicle Spawner!
	var et_xz: Vector2 = REGIONS["emerald_outpost"]["pos"]
	var et_y: float = sample_height(et_xz.x, et_xz.y)
	var et := _make_region(root, "Region_emerald_outpost", et_xz, wrap_entries)
	_solid_box(et, Vector3(34.0, 0.6, 30.0), Vector3(0.0, et_y - 0.25, 0.0), Color(0.26, 0.36, 0.30), 0.08, 0.88)
	_place_glb(et, "virelia_temple_arch.glb", Vector3(0.0, et_y, 12.5), 0.0, Vector3(0.72, 0.70, 0.72), true, false)
	_place_glb(et, "virelia_sanctuary_lodge.glb", Vector3(7.5, et_y, -6.5), -25.0, Vector3(0.92, 0.92, 0.92), true, false)
	_place_glb(et, "virelia_sanctuary_lodge.glb", Vector3(-9.5, et_y, -6.5), 110.0, Vector3(0.74, 0.72, 0.74), true, false)
	_place_glb(et, "virelia_market_stall.glb", Vector3(-5.5, et_y, 2.5), 90.0, Vector3.ONE, true, false)
	_place_glb(et, "virelia_market_stall.glb", Vector3(4.5, et_y, 6.2), -25.0, Vector3.ONE, true, false)
	for tr in [[Vector3(-15.5, et_y - 0.5, -12.0), 40.0, 1.1], [Vector3(15.5, et_y - 0.5, -11.0), -50.0, 1.15], [Vector3(0.0, et_y - 0.5, -18.5), 15.0, 1.2]]:
		_place_glb(et, "virelia_canopy_tree.glb", tr[0], tr[1], Vector3.ONE * float(tr[2]), true, false)
	for ky in [Vector3(12.5, et_y, 5.5), Vector3(-12.5, et_y, 5.5), Vector3(-12.0, et_y, -2.5)]:
		_place_glb(et, "virelia_kyber_spire.glb", ky, 18.0, Vector3(0.5, 0.5, 0.5), true, false)
	for lp in [Vector3(-6.0, et_y, 11.5), Vector3(6.0, et_y, 11.5), Vector3(-5.0, et_y, -2.0), Vector3(5.0, et_y, -2.0)]:
		_place_glb(et, "virelia_stone_lantern.glb", lp, 0.0, Vector3.ONE, true, false)
	_spawn_npc(et, Vector3(0.0, et_y + 0.1, 2.0), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Terrace Trader", Color(0.22, 0.62, 0.52, 0.66), "virelia", [Vector3(-4.0, 0.0, 0.0), Vector3(4.0, 0.0, 3.0)])
	_spawn_npc(et, Vector3(-4.2, et_y + 0.1, 2.5), FrontierNPC.Role.CANTINA_PATRON, "scout", "Outpost Guide", Color(0.54, 0.72, 0.60, 0.64), "virelia", [], 90.0)
	_spawn_npc(et, Vector3(3.5, et_y + 0.1, 5.0), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Relic Broker", Color(0.20, 0.54, 0.44, 0.66), "virelia", [], -25.0)
	_spawn_npc(et, Vector3(1.5, et_y + 0.1, -2.0), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Sanctuary Scout", Color(0.62, 0.80, 0.70, 0.65), "virelia", [Vector3(-2.5, 0.0, 2.0), Vector3(2.5, 0.0, -1.5)])
	_spawn_npc(et, Vector3(-2.0, et_y + 0.1, 8.0), FrontierNPC.Role.GONK_DROID, "", "GNK-8 Terrace Core", Color(0, 0, 0, 0), "virelia", [Vector3(2.5, 0.0, 0.0)])
	_add_light(et, Vector3(0.0, et_y + 5.0, -1.0), Color(0.32, 0.88, 0.96), 2.8, 26.0)

	# 3. Kyber Mirror Lagoon (280, -260)
	var lg_xz: Vector2 = REGIONS["crystal_lagoon"]["pos"]
	var lg := _make_region(root, "Region_crystal_lagoon", lg_xz, wrap_entries)
	if wmat != null:
		var lake := MeshInstance3D.new()
		var pm := PlaneMesh.new(); pm.size = Vector2(62.0, 62.0); pm.subdivide_width = 16; pm.subdivide_depth = 16
		lake.mesh = pm; lake.material_override = wmat; lake.position = Vector3(0.0, WATER_LEVEL_Y, 0.0)
		lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lg.add_child(lake)
	for a in 5:
		var ang: float = a * TAU / 5.0
		_place_glb(lg, "virelia_kyber_spire.glb", Vector3(cos(ang)*24.0, -0.8, sin(ang)*24.0), rad_to_deg(ang), Vector3(1.15, 1.35, 1.15), true, false)

	# 4. High Elder Monoliths (-30, -480)
	var er_xz: Vector2 = REGIONS["elder_ruins"]["pos"]
	var er_y: float = sample_height(er_xz.x, er_xz.y)
	var er := _make_region(root, "Region_elder_ruins", er_xz, wrap_entries)
	for az in [-8.0, 6.0]:
		_place_glb(er, "virelia_temple_arch.glb", Vector3(0.0, er_y, az), 0.0, Vector3(1.1, 1.1, 1.1), true, false)

	# 5. Sunken Temple Vault (-350, 330) & Starlight Observatory (270, 370)
	var sv_xz: Vector2 = REGIONS["sunken_vault"]["pos"]
	var sv_y: float = sample_height(sv_xz.x, sv_xz.y)
	var sv := _make_region(root, "Region_sunken_vault", sv_xz, wrap_entries)
	_place_glb(sv, "virelia_temple_arch.glb", Vector3(0.0, sv_y, -4.0), 45.0, Vector3.ONE, true, false)
	_spawn_npc(sv, Vector3(2.0, sv_y + 0.2, 2.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Kyber Poacher", Color(0.32, 0.36, 0.28, 0.65), "virelia")
	var sv_rn := ResourceNode.new(); sv_rn.resource_type = "circuits"; sv_rn.position = Vector3(-5.0, sv_y, 4.0); sv.add_child(sv_rn)

	var sr_xz: Vector2 = REGIONS["starlight_ridge"]["pos"]
	var sr_y: float = sample_height(sr_xz.x, sr_xz.y)
	var sr := _make_region(root, "Region_starlight_ridge", sr_xz, wrap_entries)
	_place_glb(sr, "virelia_kyber_spire.glb", Vector3(0.0, sr_y, 0.0), 0.0, Vector3(1.3, 1.5, 1.3), true, false)
	for lx in [-6.0, 6.0]:
		_place_glb(sr, "virelia_stone_lantern.glb", Vector3(lx, sr_y, 6.0), 0.0, Vector3.ONE, true, false)


static func _build_nature_cells(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var ps := load(KIT_BASE + "virelia_canopy_tree.glb") as PackedScene
	if ps == null:
		return
	var tmp := ps.instantiate() as Node3D
	var found := tmp.find_children("*", "MeshInstance3D", true, false)
	var src_mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	tmp.queue_free()
	if src_mesh == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 6402
	var cell_sz: float = WORLD_SIZE / float(NATURE_CELLS_PER_AXIS)
	for cz in NATURE_CELLS_PER_AXIS:
		for cx in NATURE_CELLS_PER_AXIS:
			var mid_x: float = -WRAP_HALF + (float(cx) + 0.5) * cell_sz
			var mid_z: float = -WRAP_HALF + (float(cz) + 0.5) * cell_sz
			var cell := _make_region(root, "VireliaNature_%d_%d" % [cx, cz], Vector2(mid_x, mid_z), wrap_entries)
			var xfs: Array[Transform3D] = []
			for _k in 9:
				var lx: float = rng.randf_range(-cell_sz * 0.45, cell_sz * 0.45)
				var lz: float = rng.randf_range(-cell_sz * 0.45, cell_sz * 0.45)
				var wx: float = mid_x + lx; var wz: float = mid_z + lz
				var skip := false
				for rid in REGIONS.keys():
					var rp: Vector2 = REGIONS[rid]["pos"]
					if Vector2(wx, wz).distance_to(rp) < float(REGIONS[rid]["flat_r"]) + 24.0:
						skip = true; break
				if skip or sample_height(wx, wz) < -1.0:
					continue
				var sc: float = rng.randf_range(0.82, 1.45)
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.92, 1.35), sc)), Vector3(lx, sample_height(wx, wz) - 0.6, lz)))
			if not xfs.is_empty():
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = src_mesh; mm.instance_count = xfs.size()
				for i in xfs.size():
					mm.set_instance_transform(i, xfs[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.extra_cull_margin = 0.0
				cell.add_child(mmi)
				var col_body := StaticBody3D.new()
				col_body.name = "CanopyTreesCol"
				col_body.collision_layer = 1 << 0
				col_body.collision_mask = 0
				cell.add_child(col_body)
				for i in xfs.size():
					var xf: Transform3D = xfs[i]
					var sx: float = xf.basis.x.length()
					var sy: float = xf.basis.y.length()
					var cs := CollisionShape3D.new()
					var cy := CylinderShape3D.new()
					cy.radius = 0.95 * sx
					cy.height = 10.0 * sy
					cs.shape = cy
					cs.position = xf.origin + Vector3(0.0, 5.0 * sy, 0.0)
					col_body.add_child(cs)
