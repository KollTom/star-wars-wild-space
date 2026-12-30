class_name IgnisTerrainBuilder
extends RefCounted

# Gold-Bar Volcanic Foundry Planet Builder — IGNIS PRIME (1440m × 1440m seamless wrap-around!).
# Hub "Cinderforge Citadel" (0,0) is built 1:1 from concept_ignis_cinderforge:
#   - Foreground paved basalt plaza w/ parapet lanterns & 2 dark-iron market stalls on West
#   - Industrial sloped-roof Foundry Hall (enterable, Sabacc table + bar + glowing hearth)
#   - Arched riveted durasteel bridge spanning the animated molten lava canal
#   - Towering central Cinderforge Blast-Furnace Spire w/ vertical blue plasma vents & catwalk
#   - Cantilevered durasteel landing pad + gantry crane on East cliff + volcanic magma waterfalls
# Plus 2 living secondary towns (Slag Harbor & Ashfall Refinery) with NPCs & Vehicle Spawners!

const WRAP_HALF: float = 720.0
const WORLD_SIZE: float = 1440.0
const CHUNKS_PER_AXIS: int = 4
const QUADS_PER_CHUNK: int = 20
const GRID_N: int = CHUNKS_PER_AXIS * QUADS_PER_CHUNK
const NATURE_CELLS_PER_AXIS: int = 4
const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const KIT_BASE := "res://assets/models/worlds/ignis/"

const REGIONS: Dictionary = {
	"cinderforge":      {"name": "Cinderforge Citadel",   "pos": Vector2(0.0, 0.0),      "kind": "city",     "target_y": 0.0,  "flat_r": 44.0, "blend_r": 88.0, "desc": "Volcanic foundry capital with Blast Spire, Foundry Hall, lava bridge & landing pad."},
	"slag_harbor":      {"name": "Slag Harbor Town",      "pos": Vector2(-280.0, -260.0),"kind": "town",     "target_y": 4.0,  "flat_r": 34.0, "blend_r": 82.0, "desc": "Mining settlement with Refiner's Hall, bunkhouses, friendly miners & Vehicle Spawner."},
	"obsidian_citadel": {"name": "Imperial Magma Bastion","pos": Vector2(320.0, -280.0), "kind": "imperial", "target_y": 14.0, "flat_r": 30.0, "blend_r": 84.0, "desc": "Fortified basalt ridge garrison with relay tower, landing pad & troopers."},
	"caldera_spire":    {"name": "Caldera Crucible",      "pos": Vector2(-40.0, -490.0), "kind": "shrine",   "target_y": 8.0,  "flat_r": 28.0, "blend_r": 84.0, "desc": "Obsidian amphitheater surrounding the volcanic Ignis Force Shrine."},
	"ash_refinery":     {"name": "Ashfall Ore Refinery",  "pos": Vector2(400.0, 120.0),  "kind": "town",     "target_y": 2.0,  "flat_r": 34.0, "blend_r": 82.0, "desc": "Industrial outpost town with Foreman's Lodge, ore silos & Vehicle Spawner."},
	"cinder_canyon":    {"name": "Cinder Rift Wreckage",  "pos": Vector2(-340.0, 320.0), "kind": "wreckage", "target_y": -6.0, "flat_r": 36.0, "blend_r": 90.0, "desc": "Magma-lit rift littered with scavenged hulls, raiders & salvage crates."},
	"sulfur_watch":     {"name": "Sulfur Ridge Lookout",  "pos": Vector2(260.0, 360.0),  "kind": "tower",    "target_y": 11.0, "flat_r": 26.0, "blend_r": 80.0, "desc": "High volcanic overlook with iron beacon & frontier scout outpost."},
}

const LAVA_LEVEL_Y: float = -4.2


static func _qstep(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / maxf(0.0001, e1 - e0), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func lava_channel_z(x: float) -> float:
	# Periodic lava river curving from NW (-280, -210) through Cinderforge canal (0, -28) to SE (+400, +65)
	var k: float = TAU / WORLD_SIZE
	return -28.0 + sin(x * k * 1.0) * 145.0 * 0.45 + sin(x * k * 2.0 + 0.5) * 42.0


static func sample_height(x: float, z: float) -> float:
	var k: float = TAU / WORLD_SIZE
	var px: float = x * k
	var pz: float = z * k
	var h: float = 5.8
	h += sin(px * 1.0 + 0.7) * cos(pz * 1.0 - 0.5) * 6.2
	h += sin(px * 2.0 + pz * 1.0 - 0.9) * 3.8
	h += cos(px * 3.0 - pz * 2.0 + 0.4) * 2.4
	h += sin(px * 5.0 + pz * 4.0) * 1.2

	# Sculpted continuous glowing lava river canyon!
	var river_z: float = lava_channel_z(x)
	var dz_r: float = absf(wrapf(z - river_z, -WRAP_HALF, WRAP_HALF))
	var r_mask: float = 1.0 - _qstep(11.0, 32.0, dz_r)
	h = lerpf(h, -7.2, r_mask)

	# Blend smoothly to all 7 named towns/regions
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

	# Carve Cinderforge central molten canal cleanly RIGHT UNDER the arched bridge at Z = -28!
	var cdx: float = wrapf(x, -WRAP_HALF, WRAP_HALF)
	var cdz: float = wrapf(z - (-28.0), -WRAP_HALF, WRAP_HALF)
	if absf(cdx) < 42.0 and absf(cdz) < 16.0:
		var cmask: float = (1.0 - _qstep(28.0, 42.0, absf(cdx))) * (1.0 - _qstep(8.5, 16.0, absf(cdz)))
		h = lerpf(h, -6.8, cmask)

	return h


static func _biome_color(x: float, z: float, y: float, n: Vector3) -> Color:
	var obsidian := Color(0.14, 0.11, 0.12)
	var volcanic_ash := Color(0.26, 0.19, 0.17)
	var rust_ridge := Color(0.38, 0.18, 0.12)
	var scorch_glow := Color(0.66, 0.24, 0.08)
	var c: Color = obsidian.lerp(volcanic_ash, clampf(smoothstep(0.5, 10.0, y), 0.0, 1.0))
	c = c.lerp(rust_ridge, clampf((1.0 - n.y) * 2.4, 0.0, 0.72))
	if y < -4.0:
		c = c.lerp(scorch_glow, clampf(smoothstep(-4.0, -6.8, y) * 0.78, 0.0, 0.78))
	return c


static func get_vehicle_terminals() -> Array[Dictionary]:
	return [
		{"planet": "ignis", "label": "Cinderforge Citadel",   "term_pos": Vector3(-10.0, 0.0, 8.0),      "bay_pos": Vector3(-6.2, 0.85, 8.0)},
		{"planet": "ignis", "label": "Slag Harbor Town",      "term_pos": Vector3(-272.0, 4.0, -252.0),  "bay_pos": Vector3(-267.5, 4.85, -252.0)},
		{"planet": "ignis", "label": "Ashfall Ore Refinery",  "term_pos": Vector3(392.0, 2.0, 128.0),    "bay_pos": Vector3(396.5, 2.85, 128.0)},
	]


const IGNIS_CAPITAL_DOCK_POS := Vector3(165.0, 0.0, -52.0)
const IGNIS_CAPITAL_TERM_POS := Vector3(96.0, 0.0, -52.0)


static func get_interactive_stations() -> Array[Dictionary]:
	return [
		{"id": "sabacc",          "pos": Vector3(-14.0, 0.0, 2.0),    "radius": 3.4, "prompt": "Play Corellian Sabacc (Foundry Hall)"},
		{"id": "vendor",          "pos": Vector3(-8.8, 0.0, 1.5),     "radius": 3.1, "prompt": "Foundry Alloy & Parts Stall"},
		{"id": "munitions_stall", "pos": Vector3(-4.2, 0.0, 5.2),     "radius": 3.1, "prompt": "Munitions & Grenade Quartermaster"},
		{"id": "food_stall",      "pos": Vector3(-8.8, 0.0, -4.5),    "radius": 3.1, "prompt": "Smoked Rations Stall"},
		{"id": "shipyard_broker", "pos": Vector3(13.2, 0.0, 10.5),    "radius": 3.2, "prompt": "Shipyard & Speeder Broker"},
		{"id": "bounties",        "pos": Vector3(-9.5, 0.0, -9.2),    "radius": 3.0, "prompt": "Bounty Guild Board"},
		{"id": "wardrobe_plaza",  "pos": Vector3(-7.2, 0.0, 12.2),    "radius": 2.9, "prompt": "Customize Appearance (Wardrobe Mirror)"},
		{"id": "slicing_terminal","pos": Vector3(6.8, 0.0, -11.5),    "radius": 3.0, "prompt": "Open Slicing Console"},
		{"id": "mission_table",   "pos": Vector3(4.5, 0.0, -5.5),     "radius": 3.0, "prompt": "Open Mission Table"},
		{"id": "terminal",        "pos": Vector3(16.5, 0.0, 10.5),    "radius": 3.6, "prompt": "Open Shipyard Terminal"},
		{"id": "capital_terminal","pos": IGNIS_CAPITAL_TERM_POS,      "radius": 4.2, "prompt": "Open Ignis Drydock Terminal (Capital Ships)"},
	]


static func build_ignis_world(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "IgnisPeriodicTerrain"
	parent.add_child(root)
	var wrap_entries: Array[Dictionary] = []

	# 1. Fast curved-world volcanic terrain shader (NO inverse(MODEL_MATRIX)!)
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
	float n = vnoise(v_wp.xz * 0.05) * 0.65 + vnoise(v_wp.xz * 0.14) * 0.35;
	float strata = sin(v_wp.y * 0.9 + n * 2.5) * 0.5 + 0.5;
	vec3 col = COLOR.rgb * (0.86 + 0.24 * n);
	col = mix(col, col * vec3(1.18, 0.85, 0.72) * (0.8 + 0.3 * strata), clamp((1.0 - v_wn.y) * 2.0, 0.0, 0.65));
	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.06;
}
"""
	var terr_mat := ShaderMaterial.new()
	terr_mat.shader = t_sh

	# 2. Precompute periodic heights, normals & colors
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
			var gx0: int = cx * QUADS_PER_CHUNK
			var gz0: int = cz * QUADS_PER_CHUNK
			var cx_mid: float = -WRAP_HALF + (float(cx) + 0.5) * chunk_sz
			var cz_mid: float = -WRAP_HALF + (float(cz) + 0.5) * chunk_sz
			var cn := Node3D.new()
			cn.name = "IgnisChunk_%d_%d" % [cx, cz]
			cn.position = Vector3(cx_mid, 0.0, cz_mid)
			root.add_child(cn)

			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var faces := PackedVector3Array(); faces.resize(QUADS_PER_CHUNK * QUADS_PER_CHUNK * 6)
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
			mi.mesh = st.commit()
			mi.material_override = terr_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.extra_cull_margin = 0.0
			cn.add_child(mi)

			var sb := StaticBody3D.new()
			sb.collision_layer = 1 << 0
			var cs := CollisionShape3D.new()
			var conc := ConcavePolygonShape3D.new()
			conc.backface_collision = true
			conc.set_faces(faces)
			cs.shape = conc
			sb.add_child(cs)
			cn.add_child(sb)
			wrap_entries.append({"node": cn, "base_xz": Vector2(cx_mid, cz_mid)})

	# 3. Animated molten lava river plane spanning the planet's carved lava trench!
	var lava_sh := load("res://assets/shaders/lava_river.gdshader") as Shader
	if lava_sh != null:
		var lmat := ShaderMaterial.new()
		lmat.shader = lava_sh
		for seg_i in range(4):
			var lx: float = -WRAP_HALF + (float(seg_i) + 0.5) * (WORLD_SIZE / 4.0)
			var lnode := Node3D.new()
			lnode.name = "IgnisLavaSeg_%d" % seg_i
			lnode.position = Vector3(lx, 0.0, 0.0)
			root.add_child(lnode)
			var lmi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(WORLD_SIZE / 4.0 + 4.0, 340.0)
			pm.subdivide_width = 16
			pm.subdivide_depth = 16
			lmi.mesh = pm
			lmi.material_override = lmat
			lmi.position = Vector3(0.0, LAVA_LEVEL_Y, lava_channel_z(lx) * 0.55 - 12.0)
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lmi.extra_cull_margin = 0.0
			lnode.add_child(lmi)
			wrap_entries.append({"node": lnode, "base_xz": Vector2(lx, 0.0)})

	# 4. Cinderforge Citadel Hub (1:1 match to concept_ignis_cinderforge!)
	var hub := _make_region(root, "Region_cinderforge", Vector2.ZERO, wrap_entries)
	_build_cinderforge_hub(hub)

	# 5. Outer Living Towns & Landmarks (6 rich regions — zero empty wasteland!)
	_build_outer_regions(root, wrap_entries)

	# 6. Wrappable Volcanic Nature Cells (16 cells of basalt spires & glowing magma fissures)
	_build_nature_cells(root, wrap_entries)

	return {
		"regions": REGIONS,
		"wrap_entries": wrap_entries,
		"terrain_root": root,
		"vehicle_terminals": get_vehicle_terminals(),
		"stations": get_interactive_stations(),
	}


static func _make_region(parent: Node3D, nm: String, base_xz: Vector2, wrap_entries: Array[Dictionary]) -> Node3D:
	var r := Node3D.new()
	r.name = nm
	r.position = Vector3(base_xz.x, 0.0, base_xz.y)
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
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	inst.scale = scale_v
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


static func _solid_box(parent: Node3D, sz: Vector3, pos: Vector3, col: Color, metal: float = 0.35, rough: float = 0.72, emit: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 1 << 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = sz
	cs.shape = bx; sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col; mat.metallic = metal; mat.roughness = rough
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


static func _spawn_npc(parent: Node3D, pos: Vector3, role: FrontierNPC.Role, variant: String, nm: String, tint: Color, planet: String = "ignis", waypoints: Array[Vector3] = [], yaw_deg: float = 0.0, is_imp: bool = false) -> FrontierNPC:
	var npc := NPC_SCENE.instantiate() as FrontierNPC
	npc.role = role
	npc.visual_variant = variant
	npc.display_name = nm
	npc.planet_id = planet
	npc.is_imperial = is_imp
	npc.outfit_tint = tint
	npc.position = pos
	npc.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	npc.patrol_offsets = waypoints
	parent.add_child(npc)
	return npc


static func _build_cinderforge_hub(hub: Node3D) -> void:
	# Paved basalt main plaza & low canyon parapet overlooking the glowing lava canal!
	_solid_box(hub, Vector3(36.0, 0.6, 36.0), Vector3(-2.0, -0.3, 2.0), Color(0.20, 0.17, 0.18), 0.12, 0.88)
	# Parapet wall along the lava river north edge (leaving wide bridge entrance at X in [-3.5..+3.5]!)
	_solid_box(hub, Vector3(16.0, 1.15, 0.9), Vector3(-11.8, 0.55, -16.0), Color(0.25, 0.21, 0.22), 0.25, 0.82)
	_solid_box(hub, Vector3(12.0, 1.15, 0.9), Vector3(10.0, 0.55, -16.0), Color(0.25, 0.21, 0.22), 0.25, 0.82)
	# Glowing parapet forge-lantern beacons
	for lx in [-6.0, 6.0, -14.0]:
		_solid_box(hub, Vector3(0.28, 2.6, 0.28), Vector3(lx, 1.3, -15.9), Color(0.16, 0.15, 0.16), 0.6, 0.6)
		_solid_box(hub, Vector3(0.42, 0.52, 0.42), Vector3(lx, 2.7, -15.9), Color(1.0, 0.66, 0.22), 0.0, 0.3, 3.2)

	# 1. Signature Arched Riveted Bridge spanning the lava canal (0, -28)
	_place_glb(hub, "foundry_bridge_arch.glb", Vector3(0.0, -0.15, -25.0), 0.0, Vector3.ONE, true, true)
	# 2. Towering Central Blast-Furnace Spire with vertical blue plasma vents (0, -44) — Concept Art #1 Hero!
	_place_glb(hub, "foundry_blast_spire.glb", Vector3(0.0, -3.2, -42.5), 0.0, Vector3(1.18, 1.18, 1.18), true, true)
	# 3. Enterable Sloped-Roof Industrial Foundry Hall on West Plaza (facing East toward plaza!)
	_place_glb(hub, "foundry_hall.glb", Vector3(-16.5, 0.0, 2.0), 90.0, Vector3.ONE, true, true)
	# 4. Dark-Iron Covered Market Stalls framing the West promenade
	_place_glb(hub, "foundry_market_stall.glb", Vector3(-9.2, 0.0, 1.5), 90.0, Vector3.ONE, true, false)
	_place_glb(hub, "foundry_market_stall.glb", Vector3(-9.2, 0.0, -4.5), 90.0, Vector3.ONE, true, false)
	# 5. Cantilevered Durasteel Starport Landing Pad + Gantry Crane on East Cliff (26, 0, 10.5)
	_solid_box(hub, Vector3(24.0, 0.65, 24.0), Vector3(26.0, -0.25, 10.5), Color(0.28, 0.27, 0.29), 0.65, 0.56)
	_solid_box(hub, Vector3(14.0, 0.55, 10.0), Vector3(12.0, -0.25, 10.5), Color(0.24, 0.22, 0.24), 0.60, 0.62)
	_solid_box(hub, Vector3(1.0, 1.0, 22.0), Vector3(37.6, 0.05, 10.5), Color(1.0, 0.48, 0.14), 0.0, 0.4, 2.4)
	_solid_box(hub, Vector3(22.0, 1.0, 0.35), Vector3(26.0, 0.05, -1.2), Color(1.0, 0.48, 0.14), 0.0, 0.4, 2.4)
	_place_glb(hub, "foundry_pad_crane.glb", Vector3(33.5, 0.0, 1.2), -145.0, Vector3.ONE, true, true)
	# Glowing Shipyard Terminal & Wardrobe Mirror & Bounty Board
	_solid_box(hub, Vector3(1.1, 1.75, 0.7), Vector3(16.5, 0.88, 10.5), Color(0.20, 0.24, 0.28), 0.6, 0.5)
	_solid_box(hub, Vector3(0.76, 0.46, 0.08), Vector3(16.0, 1.28, 10.5), Color(0.28, 0.88, 1.0), 0.0, 0.2, 2.8)
	_solid_box(hub, Vector3(1.4, 2.2, 0.65), Vector3(-7.2, 1.1, 12.2), Color(0.24, 0.20, 0.18), 0.5, 0.5)
	_solid_box(hub, Vector3(1.0, 1.4, 0.08), Vector3(-7.2, 1.2, 11.84), Color(0.88, 0.62, 0.26), 0.0, 0.2, 1.6)
	_solid_box(hub, Vector3(1.8, 2.1, 0.35), Vector3(-9.5, 1.05, -9.2), Color(0.22, 0.18, 0.16), 0.5, 0.6)
	_solid_box(hub, Vector3(1.4, 1.0, 0.08), Vector3(-9.5, 1.25, -9.0), Color(0.95, 0.36, 0.18), 0.0, 0.2, 2.2)
	# Imperial Relay
	_solid_box(hub, Vector3(0.85, 1.85, 0.65), Vector3(11.5, 0.92, -14.5), Color(0.18, 0.22, 0.28), 0.6, 0.5)
	_solid_box(hub, Vector3(0.65, 0.42, 0.08), Vector3(11.5, 1.25, -14.12), Color(0.28, 0.84, 1.0), 0.0, 0.2, 2.4)
	# Holonet Slicing Console
	_solid_box(hub, Vector3(0.95, 1.55, 0.62), Vector3(6.8, 0.78, -11.5), Color(0.14, 0.20, 0.19), 0.62, 0.46)
	_solid_box(hub, Vector3(0.72, 0.42, 0.08), Vector3(6.8, 1.18, -11.16), Color(0.32, 0.94, 0.62), 0.0, 0.2, 2.6)

	# Ignis Prime Orbital Drydock plateau outside Cinderforge Citadel (mirrors Mos Vespera Badlands Drydock!)
	var idock := Node3D.new()
	idock.name = "IgnisCapitalFleetDock"
	idock.set_meta("no_curve", true)
	idock.position = IGNIS_CAPITAL_DOCK_POS
	hub.add_child(idock)
	_solid_box(idock, Vector3(180.0, 1.8, 120.0), Vector3(0.0, -0.9, 0.0), Color(0.22, 0.21, 0.23), 0.62, 0.58)
	_solid_box(idock, Vector3(1.2, 1.85, 0.75), Vector3(-69.0, 0.92, 0.0), Color(0.18, 0.20, 0.24), 0.65, 0.48)
	_solid_box(idock, Vector3(0.12, 0.50, 0.78), Vector3(-69.62, 1.28, 0.0), Color(0.28, 0.88, 1.0), 0.0, 0.2, 3.0)
	idock.set_meta("terminal_world_pos", IGNIS_CAPITAL_TERM_POS)
	for gx in [-76.0, 76.0]:
		for gz in [-50.0, 50.0]:
			_solid_box(idock, Vector3(3.0, 18.0, 3.0), Vector3(gx, 9.0, gz), Color(0.18, 0.17, 0.20), 0.68, 0.52)
			_solid_box(idock, Vector3(2.0, 0.6, 2.0), Vector3(gx, 18.2, gz), Color(1.0, 0.48, 0.14), 0.0, 0.3, 2.6)

	# 6. Dramatic Flanking Basalt Cliff Ring + Dedicated Molten Lava Canal under Bridge + Recessed Lava Waterfalls!
	var lava_sh_hub := load("res://assets/shaders/lava_river.gdshader") as Shader
	var lmat_hub: ShaderMaterial = null
	if lava_sh_hub != null:
		lmat_hub = ShaderMaterial.new()
		lmat_hub.shader = lava_sh_hub
		# Fiery molten lava canal shining directly underneath foundry_bridge_arch.glb!
		var canal_mi := MeshInstance3D.new()
		var cpm := PlaneMesh.new()
		cpm.size = Vector2(96.0, 28.0)
		cpm.subdivide_width = 18
		cpm.subdivide_depth = 8
		canal_mi.mesh = cpm
		canal_mi.material_override = lmat_hub
		canal_mi.position = Vector3(0.0, -3.6, -26.5)
		canal_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		canal_mi.extra_cull_margin = 0.0
		hub.add_child(canal_mi)

	for bp in [
		[Vector3(-34.0, -5.0, -52.0), 25.0, Vector3(2.4, 2.8, 2.4)],
		[Vector3(-22.0, -5.0, -60.0), -12.0, Vector3(2.2, 2.6, 2.2)],
		[Vector3(0.0, -6.0, -64.0), 8.0, Vector3(2.6, 3.0, 2.4)],
		[Vector3(24.0, -5.0, -58.0), 42.0, Vector3(2.4, 2.8, 2.2)],
		[Vector3(38.0, -5.0, -48.0), -35.0, Vector3(2.4, 2.9, 2.4)],
		[Vector3(54.0, -4.0, -24.0), 12.0, Vector3(2.2, 2.5, 2.2)],
		[Vector3(-48.0, -4.0, -24.0), -20.0, Vector3(2.0, 2.4, 2.0)],
		[Vector3(48.0, -5.0, -38.0), 65.0, Vector3(2.0, 2.6, 2.0)],
	]:
		_place_glb(hub, "basalt_cliff_pillar.glb", bp[0], bp[1], bp[2], true, false)

	# 3 Animated molten magma waterfalls poured snugly out of backing basalt cliff pillars (never floating above horizon!)
	for back_wf in [
		[Vector3(-28.0, -5.0, -54.0), 18.0, Vector3(2.2, 2.5, 2.0), Vector3(-28.0, 5.2, -50.2), Vector2(3.2, 18.5), Vector3(82.0, 18.0, 0.0)],
		[Vector3(30.0, -5.0, -52.0),  -26.0, Vector3(2.2, 2.6, 2.0), Vector3(29.0, 5.5, -48.2), Vector2(3.6, 19.5), Vector3(82.0, -24.0, 0.0)],
		[Vector3(48.0, -4.0, -26.0),  -55.0, Vector3(2.0, 2.2, 1.9), Vector3(44.8, 4.6, -24.2), Vector2(2.8, 16.5), Vector3(80.0, -56.0, 0.0)],
	]:
		_place_glb(hub, "basalt_cliff_pillar.glb", back_wf[0], back_wf[1], back_wf[2], true, false)
		if lmat_hub != null:
			var wf_mi := MeshInstance3D.new()
			var wpm := PlaneMesh.new()
			wpm.size = back_wf[4]
			wpm.subdivide_width = 4
			wpm.subdivide_depth = 10
			wf_mi.mesh = wpm
			wf_mi.material_override = lmat_hub
			wf_mi.position = back_wf[3]
			wf_mi.rotation_degrees = back_wf[5]
			wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hub.add_child(wf_mi)

	# 7. Resources & Interactive Forge Lighting
	# Mission Table (weathered brass holo-parchment table, clear of Slicing Console)
	_solid_box(hub, Vector3(2.2, 0.88, 1.3), Vector3(4.5, 0.44, -5.5), Color(0.26, 0.19, 0.14), 0.35, 0.72)
	_solid_box(hub, Vector3(1.85, 0.06, 0.98), Vector3(4.5, 0.91, -5.5), Color(0.90, 0.78, 0.52), 0.05, 0.60, 0.35)
	for info in [
		[Vector3(-3.0, 0.0, 14.0), "beskar"],
		[Vector3(8.5, 0.0, -8.5), "tibanna"],
		[Vector3(4.5, 0.0, -48.5), "beskar"],
	]:
		var rn := ResourceNode.new(); rn.resource_type = info[1]; rn.position = info[0]; hub.add_child(rn)

	_add_light(hub, Vector3(0.0, 8.5, -24.0), Color(1.0, 0.40, 0.12), 3.6, 46.0)
	_add_light(hub, Vector3(-13.5, 3.2, 2.0), Color(1.0, 0.72, 0.28), 2.8, 18.0)
	_add_light(hub, Vector3(0.0, 12.0, -39.0), Color(0.45, 0.80, 1.0), 2.8, 24.0)

	# 8. Rising Volcanic Ember Particles (lightweight GPU pass)
	var embers := GPUParticles3D.new()
	embers.name = "IgnisEmbers"
	embers.position = Vector3(0.0, 2.0, -26.0)
	embers.amount = 64
	embers.lifetime = 5.0
	embers.visibility_aabb = AABB(Vector3(-42, -8, -32), Vector3(84, 34, 64))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(36.0, 3.0, 20.0)
	pm.gravity = Vector3(0.8, 2.2, -0.3)
	pm.initial_velocity_min = 0.6; pm.initial_velocity_max = 1.8
	pm.color = Color(1.0, 0.56, 0.14, 0.9)
	embers.process_material = pm
	var qm := QuadMesh.new(); qm.size = Vector2(0.16, 0.16)
	var emat := StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.albedo_color = Color(1.0, 0.62, 0.18)
	qm.material = emat; embers.draw_pass_1 = qm
	hub.add_child(embers)

	# 9. Living Cinderforge Citizens, Merchants, Droids & Garrison! (Safe outfit tints, zero rig edits!)
	var n_arm := _spawn_npc(hub, Vector3(-7.6, 0.1, 1.5), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Foundry Armorer", Color(0.55, 0.24, 0.14, 0.68), "ignis", [], 90.0)
	n_arm.can_talk = true
	n_arm.npc_role_title = "Cinderforge Master Smith"
	n_arm.mission_hook_id = "q_ignis_forge"
	n_arm.dialogue_lines = PackedStringArray([
		"The lava canals run hot tonight, off-worlder. If you want true Beskar, earn it past the Ashfall ridges.",
		"Check the Mission Table when you're ready to push the raiders back from the refinery.",
	])
	var n_rat := _spawn_npc(hub, Vector3(-7.6, 0.1, -4.5), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Rations Quartermaster", Color(0.36, 0.28, 0.20, 0.62), "ignis", [], 90.0)
	n_rat.can_talk = true
	n_rat.npc_role_title = "Citadel Quartermaster"
	n_rat.dialogue_lines = PackedStringArray([
		"Smoked rations keep the heat off your lungs down on the smelter decks.",
		"Step up to the booth if you need stims or travel packs.",
	])
	var n_smelt := _spawn_npc(hub, Vector3(-16.0, 0.45, 2.0), FrontierNPC.Role.CANTINA_PATRON, "scout", "Smelter Boss", Color(0.68, 0.34, 0.16, 0.65), "ignis", [], 90.0)
	n_smelt.can_talk = true
	n_smelt.npc_role_title = "Refinery Foreman"
	n_smelt.dialogue_lines = PackedStringArray([
		"Imperial armor patrols swept past the Obsidian Sanctum an hour ago.",
		"Don't go looking for trouble up north unless you're ready for a legend.",
	])
	_spawn_npc(hub, Vector3(0.5, 0.1, -6.5), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Forge Worker", Color(0.28, 0.24, 0.24, 0.72), "ignis", [Vector3(-4.0, 0.0, 2.0), Vector3(5.0, 0.0, 3.0), Vector3(0.0, 0.0, -7.0)])
	_spawn_npc(hub, Vector3(-2.5, 0.1, 1.5), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Foundry Courier", Color(0.42, 0.26, 0.20, 0.64), "ignis", [Vector3(0.0, 0.0, 0.0), Vector3(6.0, 0.0, -3.0), Vector3(2.0, 0.0, 5.0)])
	_spawn_npc(hub, Vector3(3.2, 0.1, 4.5), FrontierNPC.Role.ASTROMECH_DROID, "", "R5-C9 Foundry Unit", Color(0, 0, 0, 0), "ignis", [Vector3(4.5, 0.0, 0.0), Vector3(-2.5, 0.0, 3.5)])
	_spawn_npc(hub, Vector3(-2.6, 0.1, 5.2), FrontierNPC.Role.GONK_DROID, "", "GNK-4 Power Core", Color(0, 0, 0, 0), "ignis", [Vector3(-2.5, 0.0, -2.5), Vector3(2.0, 0.0, 1.5)])
	_spawn_npc(hub, Vector3(0.0, 0.1, -54.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Imperial Magma Trooper", Color(0.24, 0.22, 0.22, 0.70), "ignis", [], 0.0, true)


static func _build_outer_regions(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	# 1. Slag Harbor Mining Town (-280, -260) — full secondary living town w/ Vehicle Spawner!
	var sh_xz: Vector2 = REGIONS["slag_harbor"]["pos"]
	var sh_y: float = sample_height(sh_xz.x, sh_xz.y)
	var sh := _make_region(root, "Region_slag_harbor", sh_xz, wrap_entries)
	_solid_box(sh, Vector3(34.0, 0.6, 30.0), Vector3(0.0, sh_y - 0.25, 0.0), Color(0.22, 0.19, 0.19), 0.2, 0.88)
	# Low iron perimeter retaining walls & 4 warm forge lanterns
	for wx in [Vector3(-16.5, sh_y + 0.55, 0.0), Vector3(16.5, sh_y + 0.55, 0.0)]:
		_solid_box(sh, Vector3(0.8, 1.2, 28.0), wx, Color(0.26, 0.22, 0.22), 0.4, 0.80)
	_solid_box(sh, Vector3(34.0, 1.2, 0.8), Vector3(0.0, sh_y + 0.55, -14.5), Color(0.26, 0.22, 0.22), 0.4, 0.80)
	for lp in [Vector3(-12.0, sh_y, 11.0), Vector3(12.0, sh_y, 11.0), Vector3(-12.0, sh_y, -11.0), Vector3(12.0, sh_y, -11.0)]:
		_solid_box(sh, Vector3(0.26, 2.8, 0.26), lp + Vector3(0, 1.4, 0), Color(0.16, 0.15, 0.16), 0.6, 0.6)
		_solid_box(sh, Vector3(0.40, 0.50, 0.40), lp + Vector3(0, 2.9, 0), Color(1.0, 0.66, 0.22), 0.0, 0.3, 3.0)
	_place_glb(sh, "foundry_hall.glb", Vector3(-7.5, sh_y, -6.5), 25.0, Vector3(0.95, 0.95, 0.95), true, false)
	_place_glb(sh, "foundry_hall.glb", Vector3(9.5, sh_y, -7.0), -110.0, Vector3(0.75, 0.72, 0.75), true, false)
	_place_glb(sh, "foundry_market_stall.glb", Vector3(5.5, sh_y, 2.0), -155.0, Vector3.ONE, true, false)
	_place_glb(sh, "foundry_market_stall.glb", Vector3(-3.5, sh_y, 6.5), 20.0, Vector3.ONE, true, false)
	_place_glb(sh, "foundry_pad_crane.glb", Vector3(-12.5, sh_y, 7.5), 40.0, Vector3(0.9, 0.9, 0.9), true, false)
	for cp in [[Vector3(-22.0, sh_y - 1.5, -16.0), 15.0, Vector3(1.2, 1.4, 1.2)], [Vector3(22.0, sh_y - 1.5, -14.0), -40.0, Vector3(1.3, 1.5, 1.3)]]:
		_place_glb(sh, "basalt_cliff_pillar.glb", cp[0], cp[1], cp[2], true, false)
	# Cargo crate clusters
	for cr in [Vector3(1.5, sh_y + 0.45, -10.5), Vector3(2.8, sh_y + 0.45, -10.0), Vector3(-10.5, sh_y + 0.45, 3.5)]:
		_solid_box(sh, Vector3(1.2, 0.9, 1.0), cr, Color(0.36, 0.24, 0.16), 0.25, 0.78)
	_spawn_npc(sh, Vector3(1.5, sh_y + 0.1, 1.0), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Slag Miner", Color(0.62, 0.28, 0.14, 0.65), "ignis", [Vector3(-3.0, 0.0, 2.0), Vector3(4.0, 0.0, -2.0)])
	_spawn_npc(sh, Vector3(4.2, sh_y + 0.1, 2.2), FrontierNPC.Role.CANTINA_PATRON, "scout", "Harbor Factor", Color(0.32, 0.28, 0.26, 0.65), "ignis", [], -155.0)
	_spawn_npc(sh, Vector3(-2.5, sh_y + 0.1, 5.2), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Ingot Trader", Color(0.56, 0.36, 0.18, 0.62), "ignis", [], 20.0)
	_spawn_npc(sh, Vector3(-4.0, sh_y + 0.1, -1.5), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Smelter Guard", Color(0.38, 0.22, 0.18, 0.68), "ignis", [Vector3(3.0, 0.0, 1.0), Vector3(-2.0, 0.0, 3.5)])
	_spawn_npc(sh, Vector3(-1.5, sh_y + 0.1, 8.5), FrontierNPC.Role.ASTROMECH_DROID, "", "R2-S7 Ore Scanner", Color(0, 0, 0, 0), "ignis", [Vector3(3.0, 0.0, 0.0)])
	var sh_rn := ResourceNode.new(); sh_rn.resource_type = "beskar"; sh_rn.position = Vector3(12.5, sh_y, 7.5); sh.add_child(sh_rn)
	_add_light(sh, Vector3(0.0, sh_y + 5.0, -2.0), Color(1.0, 0.56, 0.18), 3.0, 26.0)

	# 2. Ashfall Ore Refinery Town (400, 120) — full industrial outpost town w/ Vehicle Spawner!
	var ar_xz: Vector2 = REGIONS["ash_refinery"]["pos"]
	var ar_y: float = sample_height(ar_xz.x, ar_xz.y)
	var ar := _make_region(root, "Region_ash_refinery", ar_xz, wrap_entries)
	_solid_box(ar, Vector3(34.0, 0.6, 30.0), Vector3(0.0, ar_y - 0.25, 0.0), Color(0.22, 0.20, 0.20), 0.2, 0.88)
	for wx in [Vector3(-16.5, ar_y + 0.55, 0.0), Vector3(16.5, ar_y + 0.55, 0.0)]:
		_solid_box(ar, Vector3(0.8, 1.2, 28.0), wx, Color(0.26, 0.22, 0.22), 0.4, 0.80)
	for lp in [Vector3(-12.0, ar_y, 11.0), Vector3(12.0, ar_y, 11.0), Vector3(-12.0, ar_y, -11.0), Vector3(12.0, ar_y, -11.0)]:
		_solid_box(ar, Vector3(0.26, 2.8, 0.26), lp + Vector3(0, 1.4, 0), Color(0.16, 0.15, 0.16), 0.6, 0.6)
		_solid_box(ar, Vector3(0.40, 0.50, 0.40), lp + Vector3(0, 2.9, 0), Color(1.0, 0.66, 0.22), 0.0, 0.3, 3.0)
	_place_glb(ar, "foundry_hall.glb", Vector3(7.5, ar_y, -6.5), -25.0, Vector3(0.92, 0.92, 0.92), true, false)
	_place_glb(ar, "foundry_hall.glb", Vector3(-9.5, ar_y, -6.5), 110.0, Vector3(0.75, 0.72, 0.75), true, false)
	_place_glb(ar, "foundry_market_stall.glb", Vector3(-5.5, ar_y, 2.5), 90.0, Vector3.ONE, true, false)
	_place_glb(ar, "foundry_market_stall.glb", Vector3(4.5, ar_y, 6.5), -25.0, Vector3.ONE, true, false)
	_place_glb(ar, "foundry_pad_crane.glb", Vector3(12.5, ar_y, 6.5), -110.0, Vector3(0.9, 0.9, 0.9), true, false)
	for cp in [[Vector3(-21.0, ar_y - 1.5, -16.0), 30.0, Vector3(1.2, 1.4, 1.2)], [Vector3(21.0, ar_y - 1.5, -14.0), -25.0, Vector3(1.2, 1.5, 1.2)]]:
		_place_glb(ar, "basalt_cliff_pillar.glb", cp[0], cp[1], cp[2], true, false)
	_spawn_npc(ar, Vector3(0.0, ar_y + 0.1, 2.0), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Refinery Tech", Color(0.42, 0.26, 0.18, 0.65), "ignis", [Vector3(-4.0, 0.0, 0.0), Vector3(4.0, 0.0, 3.0)])
	_spawn_npc(ar, Vector3(-4.2, ar_y + 0.1, 2.5), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Ore Clerk", Color(0.55, 0.34, 0.20, 0.62), "ignis", [], 90.0)
	_spawn_npc(ar, Vector3(3.5, ar_y + 0.1, 5.2), FrontierNPC.Role.CANTINA_PATRON, "scout", "Foreman", Color(0.64, 0.32, 0.16, 0.66), "ignis", [], -25.0)
	_spawn_npc(ar, Vector3(1.5, ar_y + 0.1, -2.5), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Hauler Pilot", Color(0.32, 0.28, 0.24, 0.65), "ignis", [Vector3(-2.5, 0.0, 2.0), Vector3(2.5, 0.0, -1.5)])
	_spawn_npc(ar, Vector3(-2.0, ar_y + 0.1, 8.0), FrontierNPC.Role.GONK_DROID, "", "GNK-6 Refinery Core", Color(0, 0, 0, 0), "ignis", [Vector3(2.5, 0.0, 0.0)])
	var ar_rn := ResourceNode.new(); ar_rn.resource_type = "tibanna"; ar_rn.position = Vector3(-12.5, ar_y, 7.5); ar.add_child(ar_rn)
	_add_light(ar, Vector3(0.0, ar_y + 5.0, -1.0), Color(1.0, 0.52, 0.16), 2.8, 26.0)

	# 3. Imperial Magma Bastion (320, -280)
	var ob_xz: Vector2 = REGIONS["obsidian_citadel"]["pos"]
	var ob_y: float = sample_height(ob_xz.x, ob_xz.y)
	var ob := _make_region(root, "Region_obsidian_citadel", ob_xz, wrap_entries)
	_solid_box(ob, Vector3(24.0, 0.5, 24.0), Vector3(0.0, ob_y - 0.1, 0.0), Color(0.18, 0.18, 0.20), 0.5, 0.65)
	_place_glb(ob, "foundry_blast_spire.glb", Vector3(0.0, ob_y - 2.2, -10.0), 180.0, Vector3(0.65, 0.65, 0.65), true, false)
	for ix in [-5.0, 5.0]:
		_spawn_npc(ob, Vector3(ix, ob_y + 0.2, 4.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Imperial Trooper", Color(0.24, 0.24, 0.26, 0.7), "ignis", [], 0.0, true)

	# 4. Caldera Crucible Force Shrine (-40, -490)
	var cs_xz: Vector2 = REGIONS["caldera_spire"]["pos"]
	var cs_y: float = sample_height(cs_xz.x, cs_xz.y)
	var cs_reg := _make_region(root, "Region_caldera_spire", cs_xz, wrap_entries)
	var shrine := ForceShrine.new()
	shrine.shrine_name = "Caldera Crucible Shrine"
	shrine.planet_id = "ignis"
	shrine.position = Vector3(0.0, cs_y + 0.1, 0.0)
	cs_reg.add_child(shrine)
	for a in 4:
		var ang: float = a * TAU * 0.25 + 0.4
		_place_glb(cs_reg, "basalt_cliff_pillar.glb", Vector3(cos(ang)*14.0, cs_y - 1.5, sin(ang)*14.0), rad_to_deg(ang), Vector3(0.7, 0.9, 0.7), true, false)

	# 5. Cinder Rift Wreckage (-340, 320) & Sulfur Watch (260, 360)
	var cc_xz: Vector2 = REGIONS["cinder_canyon"]["pos"]
	var cc_y: float = sample_height(cc_xz.x, cc_xz.y)
	var cc := _make_region(root, "Region_cinder_canyon", cc_xz, wrap_entries)
	_place_glb(cc, "basalt_cliff_pillar.glb", Vector3(-12.0, cc_y - 1.0, -8.0), 40.0, Vector3(1.1, 1.3, 1.1), true, false)
	_spawn_npc(cc, Vector3(2.0, cc_y + 0.2, 2.0), FrontierNPC.Role.RAIDER_ENEMY, "raider", "Ash Scavenger", Color(0.45, 0.20, 0.14, 0.68), "ignis")
	var cc_rn := ResourceNode.new(); cc_rn.resource_type = "beskar"; cc_rn.position = Vector3(-4.0, cc_y, 5.0); cc.add_child(cc_rn)

	var sw_xz: Vector2 = REGIONS["sulfur_watch"]["pos"]
	var sw_y: float = sample_height(sw_xz.x, sw_xz.y)
	var sw := _make_region(root, "Region_sulfur_watch", sw_xz, wrap_entries)
	_place_glb(sw, "foundry_pad_crane.glb", Vector3(0.0, sw_y, -4.0), 25.0, Vector3(0.95, 1.15, 0.95), true, false)
	_spawn_npc(sw, Vector3(4.0, sw_y + 0.2, 4.0), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Ridge Scout", Color(0.58, 0.30, 0.14, 0.66), "ignis", [Vector3(-3.0, 0.0, 2.0), Vector3(3.0, 0.0, -2.0)])


static func _build_nature_cells(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var ps := load(KIT_BASE + "basalt_cliff_pillar.glb") as PackedScene
	if ps == null:
		return
	var tmp := ps.instantiate() as Node3D
	var found := tmp.find_children("*", "MeshInstance3D", true, false)
	var src_mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	tmp.queue_free()
	if src_mesh == null:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 6401
	var cell_sz: float = WORLD_SIZE / float(NATURE_CELLS_PER_AXIS)
	for cz in NATURE_CELLS_PER_AXIS:
		for cx in NATURE_CELLS_PER_AXIS:
			var mid_x: float = -WRAP_HALF + (float(cx) + 0.5) * cell_sz
			var mid_z: float = -WRAP_HALF + (float(cz) + 0.5) * cell_sz
			var cell := _make_region(root, "IgnisNature_%d_%d" % [cx, cz], Vector2(mid_x, mid_z), wrap_entries)
			var xfs: Array[Transform3D] = []
			for _k in 8:
				var lx: float = rng.randf_range(-cell_sz * 0.45, cell_sz * 0.45)
				var lz: float = rng.randf_range(-cell_sz * 0.45, cell_sz * 0.45)
				var wx: float = mid_x + lx; var wz: float = mid_z + lz
				# Keep clear of all town/hub centers and lava river!
				var skip := false
				for rid in REGIONS.keys():
					var rp: Vector2 = REGIONS[rid]["pos"]
					if Vector2(wx, wz).distance_to(rp) < float(REGIONS[rid]["flat_r"]) + 24.0:
						skip = true; break
				if skip or sample_height(wx, wz) < -4.0:
					continue
				var sc: float = rng.randf_range(0.8, 1.85)
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.5), sc)), Vector3(lx, sample_height(wx, wz) - 1.5, lz)))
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
				col_body.name = "BasaltPillarsCol"
				col_body.collision_layer = 1 << 0
				col_body.collision_mask = 0
				cell.add_child(col_body)
				for i in xfs.size():
					var xf: Transform3D = xfs[i]
					var sx: float = xf.basis.x.length()
					var sy: float = xf.basis.y.length()
					var cs := CollisionShape3D.new()
					var cy := CylinderShape3D.new()
					cy.radius = 2.6 * sx
					cy.height = 14.0 * sy
					cs.shape = cy
					cs.position = xf.origin + Vector3(0.0, 6.5 * sy, 0.0)
					col_body.add_child(cs)
