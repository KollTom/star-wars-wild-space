class_name VireliaTerrainBuilder
extends RefCounted

# Virelia, a seamless 1440 m wrap-around world: land, woods, places, people. The models come from
# tools/blender_scripts/virelia/, positions that others use are in virelia_places.gd.

const WRAP_HALF: float = 720.0
const WORLD_SIZE: float = 1440.0
const CELLS: int = 4       # pieces per axis that hop over the seam of the world
const PATCHES: int = 5     # tree patches per axis within each piece
const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const KIT_BASE := "res://assets/models/worlds/virelia/"

const REGIONS: Dictionary = {
	"sylvan_spire":     {"name": "Sylvan Spire Sanctuary", "pos": Vector2(0.0, 0.0),      "kind": "city",     "target_y": 0.0,  "flat_r": 44.0, "blend_r": 88.0, "desc": "Ancient mossy stone sanctuary with Kyber Temple, ritual pool, lodge & landing pad."},
	"mistwood_village": {"name": "Mistwood Canopy Village","pos": Vector2(-290.0, -250.0),"kind": "town",     "target_y": 7.6,  "flat_r": 34.0, "blend_r": 82.0, "desc": "Timber canopy village beneath giant elder trees with friendly villagers & Vehicle Spawner."},
	"crystal_lagoon":   {"name": "Kyber Mirror Lagoon",    "pos": Vector2(280.0, -260.0), "kind": "lagoon",   "target_y": 0.6, "flat_r": 38.0, "blend_r": 88.0, "desc": "Luminous turquoise crater lake ringed by giant Kyber spires & sanctuary pier."},
	"elder_ruins":      {"name": "High Elder Monoliths",   "pos": Vector2(-30.0, -480.0), "kind": "ruins",    "target_y": 24.0, "flat_r": 30.0, "blend_r": 84.0, "desc": "Ancient mossy stone colonnade and towering carved Jedi-era archways."},
	"emerald_outpost":  {"name": "Emerald Terraces",       "pos": Vector2(390.0, 90.0),   "kind": "town",     "target_y": 13.0,  "flat_r": 34.0, "blend_r": 82.0, "desc": "Stepped trading town with landing pad, Ranger Lodge, traders & Vehicle Spawner."},
	"sunken_vault":     {"name": "Sunken Temple Vault",    "pos": Vector2(-350.0, 330.0), "kind": "vault",    "target_y": -6.5, "flat_r": 34.0, "blend_r": 86.0, "desc": "Misty hollow ruins patrolled by Kyber poachers guarding high-tier relics."},
	"starlight_ridge":  {"name": "Starlight Observatory",  "pos": Vector2(270.0, 370.0),  "kind": "tower",    "target_y": 34.0, "flat_r": 26.0, "blend_r": 82.0, "desc": "High emerald ridge crowned by an ancient stone star-ring & crystal beacon."},
}

# Modelled places of virelia_places.glb and where they stand
const PLACES: Dictionary = {
	"sylvan_spire": Vector2(0.0, 0.0), "mistwood_village": Vector2(-290.0, -250.0), "crystal_lagoon": Vector2(280.0, -260.0), "elder_ruins": Vector2(-30.0, -480.0),
	"emerald_outpost": Vector2(372.0, 62.0), "sunken_vault": Vector2(-350.0, 330.0), "starlight_ridge": Vector2(270.0, 370.0), "vista": Vector2(-366.0, 548.0),
}

static var _height: PackedFloat32Array
static var _water: PackedFloat32Array


static func heights() -> PackedFloat32Array:
	if _height.is_empty():
		_height = KessaraTerrainBuilder.read_height_map(KIT_BASE + "virelia_height.exr")
	return _height


static func sample_height(x: float, z: float) -> float:
	return KessaraTerrainBuilder.height_at(heights(), x, z)


## How high the water of the river or a lake stands there, -1000 where there is none. It is water where that is above the land.
## The map is made by tools/blender_scripts/virelia/build_water_map.py; the pool of the sunken vault is not on it.
static func water_level(x: float, z: float) -> float:
	if _water.is_empty():
		_water = KessaraTerrainBuilder.read_height_map(KIT_BASE + "virelia_water.exr")
	var n: int = KessaraTerrainBuilder.HEIGHT_N
	return _water[(roundi(fposmod(z + WRAP_HALF, WORLD_SIZE) / 3.0) % n) * n + roundi(fposmod(x + WRAP_HALF, WORLD_SIZE) / 3.0) % n]


static func get_vehicle_terminals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Array in VireliaPlaces.SPEEDER_STOPS:
		var t: Vector2 = s[1]
		var b: Vector2 = s[2]
		out.append({"planet": "virelia", "label": s[0], "term_pos": Vector3(t.x, sample_height(t.x, t.y), t.y), "bay_pos": Vector3(b.x, sample_height(b.x, b.y) + 0.85, b.y)})
	return out


static func get_interactive_stations() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Array in [
		["sabacc", 3.4, "Play Corellian Sabacc (Sanctuary Lodge)"],
		["vendor", 3.1, "Sanctuary Alloy & Parts Stall"],
		["munitions_stall", 3.1, "Munitions & Grenade Quartermaster"],
		["food_stall", 3.1, "Sanctuary Tea & Rations Stall"],
		["shipyard_broker", 3.2, "Shipyard & Speeder Broker"],
		["bounties", 3.0, "Bounty Guild Board"],
		["wardrobe_plaza", 2.9, "Customize Appearance (Wardrobe Mirror)"],
		["slicing_terminal", 3.0, "Open Slicing Console"],
		["mission_table", 3.0, "Open Mission Table"],
		["terminal", 3.6, "Open Shipyard Terminal"],
	]:
		out.append({"id": s[0], "pos": VireliaPlaces.CITY[s[0]], "radius": s[1], "prompt": s[2]})
	for s: Array in VireliaPeople.STATIONS:
		out.append({"id": s[0], "pos": s[1], "radius": s[2], "prompt": s[3], "model": s[4]})
	return out


static func build_virelia_world(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "VireliaPeriodicTerrain"
	parent.add_child(root)
	var wrap_entries: Array[Dictionary] = []
	await _build_land(root, wrap_entries)
	var flora := (load(KIT_BASE + "virelia_flora.glb") as PackedScene).instantiate()
	await _build_places(root, wrap_entries)
	await _build_scatter(root, wrap_entries, flora)
	await PlanetSurfaceBuilder.breathe()
	root.add_child(VireliaField.new(flora, heights()))
	flora.free()
	var ores := KessaraOres.new()
	ores.name = "Ores"
	ores.spots = VireliaPlaces.ORE_SPOTS
	ores.kinds = VireliaPlaces.ORES
	root.add_child(ores)
	ores.setup(wrap_entries)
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
	var path: String = fn if fn.begins_with("res://") else KIT_BASE + fn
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


static func _spawn_npc(parent: Node3D, pos: Vector3, role: FrontierNPC.Role, variant: String, nm: String, tint: Color, planet: String = "virelia", waypoints: Array[Vector3] = [], yaw_deg: float = 0.0, is_imp: bool = false) -> FrontierNPC:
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


# Modelled land: 16 cells of ground, cliffs and water. The bed of the water is ground, a hero wades through.
static func _build_land(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var land := (load(KIT_BASE + "virelia_land.glb") as PackedScene).instantiate()
	var water := (load(KIT_BASE + "virelia_water.glb") as PackedScene).instantiate()
	var falls := (load(KIT_BASE + "virelia_falls.glb") as PackedScene).instantiate()
	var landings: Array = (load(KIT_BASE + "virelia_falls.json") as JSON).data
	var plugs: Array = (load(KIT_BASE + "virelia_plugs.json") as JSON).data
	var plug := CylinderShape3D.new()
	plug.radius = 0.55
	plug.height = 2.2
	var cell: float = WORLD_SIZE / float(CELLS)
	for cz in CELLS:
		for cx in CELLS:
			var chunk := _make_region(root, "VireliaChunk_%d_%d" % [cx, cz], Vector2((cx + 0.5) * cell - WRAP_HALF, (cz + 0.5) * cell - WRAP_HALF), wrap_entries)
			for kind: String in {"Ground": "ground", "Cliff": "rock", "Water": "water", "Fall": "fall"}:
				var mi := ({"Fall": falls, "Water": water}.get(kind, land) as Node).get_node_or_null("%s_%d_%d" % [kind, cx, cz]) as MeshInstance3D
				if mi == null:
					continue
				mi.get_parent().remove_child(mi)
				mi.owner = null
				mi.material_override = VireliaLook.material({"Ground": "ground", "Cliff": "rock", "Water": "water", "Fall": "fall"}[kind])
				if kind != "Cliff":
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunk.add_child(mi)
				if kind in ["Water", "Fall"]:
					continue
				var body := StaticBody3D.new()
				body.name = kind + "Body"
				body.collision_mask = 0
				var shape := mi.mesh.create_trimesh_shape()
				shape.backface_collision = true
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body.add_child(cs)
				chunk.add_child(body)
				await PlanetSurfaceBuilder.breathe()
			for l: Array in landings:
				if int((l[0] + WRAP_HALF) / cell) == cx and int((l[2] + WRAP_HALF) / cell) == cz:
					_spray(chunk, Vector3(l[0], l[1], l[2]) - chunk.position, Vector3(l[3], 0.0, l[4]), l[5], l[6])
			var body := StaticBody3D.new()  # invisible plugs in gaps between stones that a hero could drop into but not leave
			body.name = "GapPlugs"
			body.collision_mask = 0
			for g: Array in plugs:
				if int((g[0] + WRAP_HALF) / cell) == cx and int((g[2] + WRAP_HALF) / cell) == cz:
					var cs := CollisionShape3D.new()
					cs.shape = plug
					cs.position = Vector3(g[0], g[1] + plug.height * 0.5, g[2]) - chunk.position
					body.add_child(cs)
			chunk.add_child(body)
	land.free()
	water.free()
	falls.free()


# Where a fall lands: drops that jump, white puffs, and mist that drifts away. half: half its width, drop: its height.
static func _spray(parent: Node3D, pos: Vector3, away: Vector3, half: float, drop: float) -> void:
	var force := clampf(sqrt(drop) / 2.0, 0.55, 1.6)
	# amount per metre of width, life, size, colour, speed, gravity, spread, growth
	for k: Array in [
		["Drops", 16.0, 0.9, 0.11, Color(0.90, 1.0, 0.98, 0.95), 3.4, -9.0, 42.0, 1.0],
		["Puffs", 9.0, 0.9, 1.15, Color(0.80, 0.97, 0.91, 0.62), 2.4, -2.2, 60.0, 1.7],
		["Mist", 3.5, 3.6, 3.4, Color(0.66, 0.90, 0.83, 0.24), 0.9, 0.10, 75.0, 2.4],
	]:
		if k[0] == "Mist" and drop < 2.0:
			continue
		var p := GPUParticles3D.new()
		p.name = "Fall" + k[0]
		p.position = pos + away * (0.25 + drop * 0.11) + Vector3.UP * (0.15 if k[0] != "Mist" else 0.7)
		p.rotation.y = atan2(-away.z, away.x)
		p.amount = maxi(6, int(k[1] * half * 2.0 * force))
		p.lifetime = k[2]
		p.preprocess = k[2]
		p.visibility_range_end = 130.0
		p.visibility_aabb = AABB(Vector3(-5.0, -2.0, -half - 5.0), Vector3(14.0, 10.0, half * 2.0 + 10.0))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.35, 0.05, half)
		pm.direction = Vector3(0.45, 1.0, 0.0)
		pm.spread = k[6 + 1]
		pm.initial_velocity_min = k[5] * 0.45 * force
		pm.initial_velocity_max = k[5] * force
		pm.gravity = Vector3(0.0, k[6], 0.0)
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.scale_min = 0.6
		pm.scale_max = 1.25
		var grow := CurveTexture.new()
		grow.curve = Curve.new()
		grow.curve.max_value = k[8]
		grow.curve.add_point(Vector2(0.0, 0.5))
		grow.curve.add_point(Vector2(1.0, k[8]))
		pm.scale_curve = grow
		var fade := GradientTexture1D.new()
		fade.gradient = Gradient.new()
		fade.gradient.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
		fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
		pm.color_ramp = fade
		p.process_material = pm
		var m := _dot_material(k[4])
		m.vertex_color_use_as_albedo = true
		m.proximity_fade_enabled = k[0] != "Drops"
		m.proximity_fade_distance = 0.9
		m.render_priority = 2
		var qm := QuadMesh.new()
		qm.size = Vector2.ONE * k[3] * (force if k[0] == "Mist" else 1.0)
		qm.material = m
		p.draw_pass_1 = qm
		parent.add_child(p)


# Trees and the bigger things of the open land, at the spots chosen by tools/blender_scripts/virelia/build_scatter.py.
# Every patch of 90 m draws each model once; trees change one by one between near and far (virelia_leaf.gdshader).
static func _build_scatter(root: Node3D, wrap_entries: Array[Dictionary], flora: Node) -> void:
	var data: Dictionary = (load(KIT_BASE + "virelia_bits.json") as JSON).data
	var bits: Node = (load(KIT_BASE + "virelia_bits.glb") as PackedScene).instantiate() if ResourceLoader.exists(KIT_BASE + "virelia_bits.glb") else Node.new()
	var side: int = CELLS * PATCHES
	var patch: float = WORLD_SIZE / float(side)
	var pieces: Array[Node3D] = []
	for i in CELLS * CELLS:
		var c := Vector2(i % CELLS + 0.5, i / CELLS + 0.5) * (WORLD_SIZE / float(CELLS)) - Vector2(WRAP_HALF, WRAP_HALF)
		pieces.append(_make_region(root, "NatureCell_%d_%d" % [i % CELLS, i / CELLS], c, wrap_entries))
	var patches: Dictionary = {}  # index -> node
	var all: Dictionary = data["spots"]  # kind -> x, z, yaw, scale, ...
	var own: Dictionary = {}  # height of the plants that belong to a place, where it is not the ground
	for p: Array in (load(KIT_BASE + "virelia_plants.json") as JSON).data:
		if not all.has(p[0]):
			all[p[0]] = []
		if p[5] > -900.0:
			own[p[0] + str(all[p[0]].size())] = p[5]
		(all[p[0]] as Array).append_array(p.slice(1, 5))
	var casters: Dictionary = {}  # kind -> thinner crown for the shadow map
	for kind: String in all:
		await PlanetSurfaceBuilder.breathe()
		var spots: Array = all[kind]
		var models: Array[MeshInstance3D] = []
		for from: Node in [flora, bits]:
			for n in from.get_children():
				if String(n.name).get_slice("__", 0) in [kind, kind + "_near", kind + "_far"] and n is MeshInstance3D:
					models.append(n as MeshInstance3D)
		if models.is_empty():
			continue
		var shapes: Dictionary = {}  # scale -> collision shape
		var xforms: Dictionary = {}
		for i in range(0, spots.size(), 4):
			var x: float = spots[i]
			var z: float = spots[i + 1]
			var size: float = spots[i + 3]
			var px: int = clampi(int((x + WRAP_HALF) / patch), 0, side - 1)
			var pz: int = clampi(int((z + WRAP_HALF) / patch), 0, side - 1)
			var k: int = pz * side + px
			if not patches.has(k):
				var holder := Node3D.new()
				holder.name = "Patch_%d" % k
				var piece := pieces[(pz / PATCHES) * CELLS + px / PATCHES]
				holder.position = Vector3((px + 0.5) * patch - WRAP_HALF, 0.0, (pz + 0.5) * patch - WRAP_HALF) - piece.position
				piece.add_child(holder)
				patches[k] = holder
			var turn := Basis(Vector3.UP, float(spots[i + 2]))
			var at := Vector3(x, own.get(kind + str(i), sample_height(x, z)), z) - (patches[k] as Node3D).position - ((patches[k] as Node3D).get_parent() as Node3D).position
			if not xforms.has(k):
				xforms[k] = [] as Array[Transform3D]
			(xforms[k] as Array[Transform3D]).append(Transform3D(turn.scaled(Vector3.ONE * size), at))
			if not shapes.has(size):
				shapes[size] = _solid_shape(kind, models, size)
			if shapes[size] == null:
				continue
			var body := (patches[k] as Node3D).get_node_or_null("CanopyTreesCol") as StaticBody3D
			if body == null:
				body = StaticBody3D.new()
				body.name = "CanopyTreesCol"
				body.collision_mask = 0
				(patches[k] as Node3D).add_child(body)
			var cs := CollisionShape3D.new()
			cs.shape = shapes[size]
			cs.transform = Transform3D(turn, at + (Vector3.UP * (shapes[size] as CylinderShape3D).height * 0.5 if shapes[size] is CylinderShape3D else Vector3.ZERO))
			body.add_child(cs)
		for k: int in xforms:
			for model in models:
				var part := String(model.name).get_slice("__", 0)
				var mat := String(model.name).get_slice("__", 1)
				KessaraTerrainBuilder._add_mm(patches[k], String(model.name), model.mesh, xforms[k])
				var mm := (patches[k] as Node3D).get_child(-1) as MultiMeshInstance3D
				if part.ends_with("_near"):
					mm.material_override = VireliaLook.material(mat + "_near")
					mm.visibility_range_end = VireliaLook.NEAR_TREES + patch * 0.75
				elif part.ends_with("_far"):
					mm.material_override = VireliaLook.material("leaf_far")
					mm.visibility_range_begin = maxf(0.0, VireliaLook.NEAR_TREES - patch * 0.75)
					mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if not casters.has(kind):
						casters[kind] = _crown_shadow(model.mesh)
					KessaraTerrainBuilder._add_mm(patches[k], kind + "_shadow", casters[kind], xforms[k])
					mm = (patches[k] as Node3D).get_child(-1) as MultiMeshInstance3D
					mm.material_override = VireliaLook.material("crown_shadow")
					mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					mm.visibility_range_end = 170.0
				else:
					mm.material_override = VireliaLook.material(mat)
					mm.visibility_range_end = 260.0
					if mat in ["bark", "stone", "rock"]:
						mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	bits.free()


## Solid ragged pieces in place of every second leaf card of a far crown: the shadow map needs no texture for them
static func _crown_shadow(mesh: Mesh) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var out := PackedVector3Array()
	for q in range(0, ix.size() - 5, 12):  # two triangles are one card
		var own: Dictionary = {}
		for i in ix.slice(q, q + 6):
			own[v[i]] = true
		var c: Array = own.keys()
		if c.size() != 4:
			continue
		var mid: Vector3 = (c[0] + c[1] + c[2] + c[3]) / 4.0
		var x: Vector3 = c[1] - c[0]
		var y: Vector3 = c[2] - c[0]
		if absf(x.dot(y)) > 0.3 * x.length() * y.length():  # c[2] was the far corner
			y = c[3] - c[0]
		var rim := PackedVector3Array()
		for k in 9:
			var w := TAU * k / 9.0 + q
			rim.append(mid + (x * cos(w) + y * sin(w)) * (0.54 if (k + q / 12) % 2 == 0 else 0.33))
		for k in 9:
			out.append_array([mid, rim[k], rim[(k + 1) % 9]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


# All modelled places with their walls and lamps, the speeder stops and the people
static func _build_places(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var models := (load(KIT_BASE + "virelia_places.glb") as PackedScene).instantiate()
	var at: Dictionary = {}
	for id: String in PLACES:
		at[id] = _make_region(root, "Region_" + id, PLACES[id], wrap_entries)
		KessaraScenery.mark(at[id], id, models)
		VireliaLook.paint(at[id])
		at[id].add_child(VireliaInsides.new())
		await PlanetSurfaceBuilder.breathe()
	models.free()
	for s: Array in VireliaPlaces.SPEEDER_STOPS:
		var reg := _make_region(root, "SpeederStop_" + String(s[0]).to_snake_case(), s[2], wrap_entries)
		var plate := Node3D.new()
		plate.position.y = sample_height(s[2].x, s[2].y) + 0.12
		reg.add_child(plate)
		KessaraScenery.mark(plate, "speeder_stop")
		VireliaLook.paint(plate)
		await PlanetSurfaceBuilder.breathe()
	_build_sylvan_hub(at["sylvan_spire"])
	await _build_people(at)
	for id: String in ["sylvan_spire", "mistwood_village", "emerald_outpost"]:
		DailyLife.start(id, at[id])


# People, consoles, the workbench, shrine and light of Sylvan Spire; the city itself is part of virelia_places.glb
static func _build_sylvan_hub(hub: Node3D) -> void:
	for spec: Array in [["terminal", -90.0], ["slicing_terminal", 180.0]]:
		var body := _solid_box(hub, Vector3(1.1, 1.85, 0.75), VireliaPlaces.CITY[spec[0]] + Vector3(0.0, 0.92, 0.0), Color.WHITE)
		body.name = "Station_" + String(spec[0])
		body.rotation_degrees.y = spec[1]
		KessaraScenery.console(body)
		(body.get_node("Landmark_console") as Node3D).position.y = -0.92
	TownStations.booths(hub, VireliaPlaces.BOOTHS)
	TownStations.mirror(hub, Vector3(-24.5, 0.0, 6.0), 80.0)
	TownStations.mission_table(hub, "virelia", VireliaPlaces.CITY["mission_table"], 0.0, Color(0.92, 1.0, 0.86))
	for b: Array in [[VireliaPlaces.CITY["workbench"], 60.0, ""], [VireliaPeople.WORKBENCH, 16.0, "lantern_workshop"]]:
		var bench := (load("res://scenes/building/fabrication_workbench.tscn") as PackedScene).instantiate() as Node3D
		bench.name = "FabricationWorkbench"
		bench.set("managed_by_world", true)  # mos_vespera.gd opens the studio for it
		bench.position = b[0]
		bench.rotation_degrees.y = b[1]
		if b[2] != "":
			bench.set_meta("room", b[2])  # VireliaInsides shows it with its room
		hub.add_child(bench)
	var shrine := ForceShrine.new()
	shrine.shrine_name = "Virelia Kyber Temple"
	shrine.planet_id = "virelia"
	shrine.position = VireliaPlaces.CITY["shrine"] + Vector3(0.0, 0.02, 0.0)
	hub.add_child(shrine)
	_add_light(hub, Vector3(0.0, 2.2, 2.0), Color(0.36, 1.0, 0.86), 2.6, 22.0)  # the pool shines
	_add_light(hub, Vector3(0.0, 9.0, -21.0), Color(0.40, 0.96, 0.86), 2.4, 24.0)
	_spores(hub, Vector3(0.0, 5.0, -4.0), Vector3(34.0, 5.0, 30.0), 70)

	_talker(hub, Vector3(-9.6, 5.1, -17.6), 30.0, "scout", "Sanctuary Keeper", "Keeper of Sylvan Spire", Color(0.18, 0.48, 0.52, 0.66), [
		"Poachers cut into the outer groves chasing raw Kyber veins.",
		"Drive them away from the groves, then meditate before the temple to steady the Force. Your people are safe with us as long as nobody finds the way.",
	]).mission_hook_id = "q_virelia_sanctuary"
	# Sellers stand behind their own stalls: stall, its yaw, look, name, title, colour, words
	for p: Array in [
		[Vector2(-15.0, 19.5), -155.0, "merchant", "Kyber Artisan", "Sanctuary Crystalwright", Color(0.16, 0.56, 0.48, 0.68), ["Listen closely near the ritual pool. Kyber resonates strongest in quiet mist.", "Bring shards back to a Fabrication Workbench if you seek a truer emitter focus."]],
		[Vector2(-8.0, 23.5), -165.0, "merchant", "Herbalist", "Grove Herbalist", Color(0.24, 0.62, 0.38, 0.64), ["Warm emerald tea keeps the mist from your joints during long shrine vigils.", "Stop by the rations counter whenever your pack runs dry."]],
		[Vector2(0.5, 26.0), 180.0, "scout", "Quartermaster Bren", "Ranger Quartermaster", Color(0.34, 0.40, 0.26, 0.66), ["The rangers buy their charges here. I ask one thing: nothing explosive inside the wall."]],
		[Vector2(-19.5, 25.5), -150.0, "merchant", "Basket Weaver", "Sylvan Spire", Color(0.52, 0.44, 0.26, 0.62), ["Reed from the river, roots from the grove. This one carried a sleeping child through half the forest."]],
		[Vector2(-12.0, 30.0), -165.0, "scout", "Mushroom Seller", "Sylvan Spire", Color(0.30, 0.44, 0.50, 0.62), ["The blue ones glow, the brown ones taste. Mix them up and you glow for a week."]],
		[Vector2(-3.5, 32.5), 180.0, "merchant", "Lantern Maker", "Sylvan Spire", Color(0.62, 0.52, 0.22, 0.62), ["One lantern on the wall burns for every traveller who came home. I hang a new one tonight."]],
		[Vector2(7.0, 31.0), 170.0, "merchant", "River Fisher", "Sylvan Spire", Color(0.26, 0.46, 0.56, 0.62), ["Sweet water, slow fish, and nobody shooting. I could get used to being old here."]],
		[Vector2(-26.0, 21.0), -140.0, "scout", "Seed Trader", "Sylvan Spire", Color(0.40, 0.54, 0.24, 0.64), ["The terraces in the east take half of my seed. The birds take the other half."]],
	]:
		var seller: Vector2 = p[0] + Vector2(0.0, -0.75).rotated(-deg_to_rad(p[1]))
		_talker(hub, Vector3(seller.x, 0.1, seller.y), p[1], p[2], p[3], p[4], p[5], p[6])
	# Survivors of the Meridian Star, hidden here since the crash
	for p: Array in [
		[Vector3(-22.0, 0.1, 2.2), 60.0, "merchant", "Mira Tan", Color(0.56, 0.40, 0.42, 0.64), ["You were in the last pod! We saw it go, and then we saw nothing for days.", "Dace Ro brought us here in the belly of his freighter. Forty of us, and he complained the whole way."]],
		[Vector3(22.6, 0.1, 7.0), -120.0, "scout", "Old Joss", Color(0.42, 0.42, 0.50, 0.64), ["I was a cook on the Meridian Star. Now I cook for a temple. The kitchen shakes less."]],
		[Vector3(9.6, 0.1, 19.2), 200.0, "merchant", "Lio Farren", Color(0.60, 0.50, 0.30, 0.62), ["Every evening I count us, as I did aboard. Some names still don't answer.", "If you ever hear of Pell, the engineer, come and tell me first."]],
		[Vector3(-33.0, 0.1, 9.4), 140.0, "scout", "Tessa Quill", Color(0.34, 0.52, 0.54, 0.62), ["The children have stopped waking up at night. The forest does that. It hums."]],
	]:
		_talker(hub, p[0], p[1], p[2], p[3], "Survivor of the Meridian Star", p[4], p[5])
	const WALK := FrontierNPC.Role.CITIZEN_PATROL
	const NONE := Color(0, 0, 0, 0)
	_spawn_npc(hub, Vector3(2.0, 0.1, 17.0), WALK, "scout", "Temple Pilgrim", Color(0.72, 0.86, 0.78, 0.65), "virelia", [Vector3(-8.0, 0.0, -2.0), Vector3(12.0, 0.0, -1.0), Vector3(14.0, 0.0, 2.0)])
	_spawn_npc(hub, Vector3(-18.6, 0.1, 10.0), WALK, "merchant", "Lantern Attendant", Color(0.24, 0.50, 0.44, 0.62), "virelia", [Vector3(0.0, 0.0, 0.0), Vector3(-1.0, 0.0, -9.0), Vector3(-6.0, 0.0, -12.0)])
	_spawn_npc(hub, Vector3(19.0, 0.1, 13.0), WALK, "scout", "Spire Ranger", Color(0.30, 0.44, 0.26, 0.66), "virelia", [Vector3(0.0, 0.0, 0.0), Vector3(12.0, 0.0, -3.0), Vector3(16.0, 0.0, 3.0)])
	_spawn_npc(hub, Vector3(18.4, 0.1, 5.2), FrontierNPC.Role.ASTROMECH_DROID, "", "R4-V3 Grove Droid", NONE, "virelia", [Vector3(3.0, 0.0, 0.0), Vector3(1.0, 0.0, 6.0)])
	_spawn_npc(hub, Vector3(-19.6, 0.1, 15.0), FrontierNPC.Role.GONK_DROID, "", "GNK-9 Sanctuary Unit", NONE, "virelia", [Vector3(-2.5, 0.0, -2.0), Vector3(1.0, 0.0, 1.0)])


## The people outside the city. x and z from the centre of the place; a height is given where they stand on something built.
static func _build_people(at: Dictionary) -> void:
	const WALK := FrontierNPC.Role.CITIZEN_PATROL
	const FOE := FrontierNPC.Role.RAIDER_ENEMY
	const NONE := Color(0, 0, 0, 0)
	const GROUND := -999.0
	var spot := func(place: String, x: float, z: float, y: float) -> Vector3:
		return Vector3(x, (sample_height(PLACES[place].x + x, PLACES[place].y + z) if y == GROUND else y) + 0.12, z)
	# place, x, z, height, yaw, look, name, title, colour, words
	for p: Array in [
		["mistwood_village", 24.6, -10.4, 16.2, 0.0, "merchant", "Woodwright", "Mistwood", Color(0.32, 0.52, 0.36, 0.65), ["We never cut a living tree. The old ones drop what they can spare, and it is always enough."]],
		["mistwood_village", 11.4, -13.0, 16.2, 200.0, "merchant", "Herbalist", "Mistwood", Color(0.26, 0.62, 0.48, 0.64), ["Moss for burns, bark for fever, and tea for people who fell off a bridge."]],
		["mistwood_village", 9.5, 1.5, 16.2, 30.0, "scout", "Rope Walker", "Mistwood", Color(0.52, 0.42, 0.28, 0.64), ["Don't look down, look at the next tree. That is the whole secret."]],
		["mistwood_village", 13.5, 37.0, GROUND, -110.0, "scout", "Garden Elder", "Mistwood", Color(0.46, 0.50, 0.30, 0.64), ["The roots of these trees meet under your feet. When one is hurt, all of them know by nightfall."]],
		["mistwood_village", -34.0, 36.5, 12.6, 40.0, "merchant", "Dov Marrin", "Survivor of the Meridian Star", Color(0.50, 0.38, 0.40, 0.64), ["I asked for a room without a view of the sky. They gave me one inside a tree.", "Not everyone from the Star made it here. Keep looking, will you?"]],
		["emerald_outpost", 21.6, 22.0, 7.5, 40.0, "merchant", "Terrace Trader", "Emerald Terraces", Color(0.22, 0.62, 0.52, 0.66), ["Everything grows here, even the prices."]],
		["emerald_outpost", 10.9, 28.6, 7.5, 18.0, "merchant", "Relic Broker", "Emerald Terraces", Color(0.20, 0.54, 0.44, 0.66), ["Whatever comes out of the Sunken Vault comes over this table first. Usually wet."]],
		["emerald_outpost", 2.5, 9.0, 13.0, 30.0, "scout", "Outpost Guide", "Ranger Lodge", Color(0.54, 0.72, 0.60, 0.64), ["From the tower you see the observatory in the south and the great fall in the west. On a clear day. We had one, once."]],
		["emerald_outpost", 73.0, 66.0, GROUND, -60.0, "merchant", "Ferry Hand", "Emerald Quay", Color(0.30, 0.44, 0.54, 0.64), ["Boats don't break down, boats don't need fuel cells, boats don't get shot down. Think about it."]],
		["crystal_lagoon", 4.5, 40.0, GROUND, 180.0, "scout", "Crystal Listener", "Mirror Lagoon", Color(0.62, 0.80, 0.76, 0.64), ["Put your hand on the big one and be quiet. If it warms up, somebody is thinking of you."]],
		["starlight_ridge", 13.0, 18.5, 35.0, 200.0, "scout", "Star Reader", "Starlight Observatory", Color(0.44, 0.46, 0.62, 0.66), ["The ring in the floor shows the sky of four thousand years ago. Two of those stars are gone now.", "The old ones meant the light as a signpost. Nobody remembers for whom."]],
		["elder_ruins", -5.0, 6.5, 24.0, 150.0, "scout", "Stone Reader", "Elder Monoliths", Color(0.56, 0.54, 0.42, 0.64), ["Nine stones, nine teachers. The tenth place is empty on purpose."]],
	]:
		_talker(at[p[0]], spot.call(p[0], p[1], p[2], p[3]), p[4], p[5], p[6], p[7], p[8], p[9])
	# place, x, z, height, role, look, name, colour, way
	for p: Array in [
		["mistwood_village", 6.0, 16.0, GROUND, WALK, "scout", "Mistwood Ranger", Color(0.20, 0.58, 0.42, 0.65), [Vector3(-3.0, 0.0, 2.0), Vector3(4.0, 0.0, -2.0)]],
		["mistwood_village", 8.0, 28.0, GROUND, WALK, "scout", "Canopy Pilgrim", Color(0.68, 0.84, 0.72, 0.65), [Vector3(-3.0, 0.0, -5.0), Vector3(2.0, 0.0, 3.0)]],
		["mistwood_village", -3.0, 27.0, GROUND, FrontierNPC.Role.ASTROMECH_DROID, "", "R4-M2 Canopy Droid", NONE, [Vector3(4.0, 0.0, 1.0)]],
		["emerald_outpost", 17.0, 31.0, 7.5, WALK, "scout", "Sanctuary Scout", Color(0.62, 0.80, 0.70, 0.65), [Vector3(-4.0, 0.0, 2.0), Vector3(3.0, 0.0, -3.0)]],
		["emerald_outpost", 6.0, 32.0, 7.5, WALK, "merchant", "Harvester", Color(0.50, 0.48, 0.28, 0.65), [Vector3(-4.0, 0.0, 0.5), Vector3(8.0, 0.0, 1.0)]],
		["emerald_outpost", 24.0, 28.0, 7.5, FrontierNPC.Role.GONK_DROID, "", "GNK-8 Terrace Core", NONE, [Vector3(-2.5, 0.0, 1.0)]],
		["sunken_vault", 1.0, 57.5, GROUND, FOE, "poacher", "Kyber Poacher", NONE, []],
		["sunken_vault", 13.0, 57.0, GROUND, FOE, "poacher", "Kyber Poacher", NONE, []],
		["sunken_vault", -22.0, 57.0, GROUND, FOE, "poacher", "Relic Poacher", NONE, []],
		["sunken_vault", 14.2, -37.0, -6.3, FOE, "poacher", "Vault Breaker", NONE, []],
	]:
		var way: Array[Vector3] = []
		way.assign(p[8])
		_spawn_npc(at[p[0]], spot.call(p[0], p[1], p[2], p[3]), p[4], p[5], p[6], p[7], "virelia", way)
	_add_light(at["crystal_lagoon"], Vector3(0.0, 4.0, 0.0), Color(0.36, 1.0, 0.88), 2.6, 44.0)
	_add_light(at["sunken_vault"], Vector3(0.0, -12.0, 4.0), Color(0.30, 0.95, 0.80), 3.0, 40.0)
	_add_light(at["vista"], Vector3(8.0, 9.0, -2.0), Color(0.40, 1.0, 0.84), 2.6, 28.0)
	_spores(at["crystal_lagoon"], Vector3(0.0, 4.0, 0.0), Vector3(34.0, 4.0, 34.0), 60)
	_spores(at["mistwood_village"], Vector3(0.0, 15.0, 0.0), Vector3(40.0, 8.0, 40.0), 60)
	_spores(at["vista"], Vector3(0.0, 8.0, 0.0), Vector3(26.0, 6.0, 26.0), 60)
	# Mist in the depths: place, position, size, strength
	for m: Array in [
		["vista", Vector3(0.0, -4.0, 26.0), Vector2(64.0, 20.0), 0.45], ["vista", Vector3(0.0, -4.0, -26.0), Vector2(64.0, 20.0), 0.45],
		["vista", Vector3(27.0, -4.0, 0.0), Vector2(20.0, 20.0), 0.45],
		["sunken_vault", Vector3(0.0, -9.5, 24.0), Vector2(54.0, 9.0), 0.20], ["sunken_vault", Vector3(0.0, -8.5, -26.0), Vector2(50.0, 9.0), 0.16],
		["crystal_lagoon", Vector3(0.0, 2.6, -18.0), Vector2(56.0, 6.0), 0.30], ["crystal_lagoon", Vector3(0.0, 2.6, 4.0), Vector2(60.0, 5.0), 0.20],
		["elder_ruins", Vector3(4.0, 17.0, 52.0), Vector2(110.0, 12.0), 0.35], ["starlight_ridge", Vector3(-46.0, 20.0, -34.0), Vector2(90.0, 18.0), 0.35],
	]:
		var sheet := KessaraLook.mist(m[2], m[3])
		(sheet.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("color", VireliaLook.FOG_COLOR)
		sheet.position = m[1]
		if m[1].x > 20.0:
			sheet.rotation_degrees.y = 90.0
		(at[m[0]] as Node3D).add_child(sheet)


static func _talker(parent: Node3D, pos: Vector3, yaw: float, look: String, nm: String, title: String, tint: Color, words: Array) -> FrontierNPC:
	var npc := _spawn_npc(parent, pos, FrontierNPC.Role.CANTINA_PATRON, look, nm, tint, "virelia", [], yaw)
	npc.can_talk = true
	npc.npc_role_title = title
	npc.dialogue_lines = PackedStringArray(words)
	return npc


# Soft round spot that faces the camera
static func _dot_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = color
	var spot := GradientTexture2D.new()
	spot.gradient = Gradient.new()
	spot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	spot.width = 32
	spot.height = 32
	m.albedo_texture = spot
	return m


# Glowing seeds that drift between the trees
static func _spores(parent: Node3D, pos: Vector3, reach: Vector3, amount: int) -> void:
	var p := GPUParticles3D.new()
	p.name = "VireliaSpores"
	p.position = pos
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(-reach * 1.2, reach * 2.4)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = reach
	pm.gravity = Vector3(0.03, 0.05, 0.02)
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.10, 0.10)
	var m := _dot_material(Color(0.45, 1.0, 0.80, 0.9))
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.material = m
	p.draw_pass_1 = qm
	parent.add_child(p)


## What a hero bumps into: trunk and roots of the giants and big things as modelled, a cylinder for groups of mushrooms.
static func _solid_shape(kind: String, models: Array[MeshInstance3D], size: float) -> Shape3D:
	if kind in ["shrub", "crop", "reeds", "potfern", "potbells"]:
		return null
	if kind == "shrooms":
		var c := CylinderShape3D.new()
		c.radius = 0.35 * size
		c.height = 2.4 * size
		return c
	var tris := PackedVector3Array()
	for m in models:
		if String(m.name).get_slice("__", 1) in ["bark", "stone", "rock", "crystal", "wood"]:
			var f := m.mesh.get_faces()
			for i in range(0, f.size(), 3):
				if minf(f[i].y, minf(f[i + 1].y, f[i + 2].y)) < 7.0:
					for q in 3:
						tris.append(f[i + q] * size)
	if tris.is_empty():
		return null
	var s := ConcavePolygonShape3D.new()
	s.set_faces(tris)
	s.backface_collision = true
	return s
