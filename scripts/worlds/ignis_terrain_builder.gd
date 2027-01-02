class_name IgnisTerrainBuilder
extends RefCounted

# Ignis Prime, a seamless 1440 m wrap-around world: land, places, people. The models come from
# tools/blender_scripts/ignis/, positions that others use are in ignis_places.gd.

const WRAP_HALF: float = 720.0
const WORLD_SIZE: float = 1440.0
const CELLS: int = 4  # per axis
const LAVA_LEVEL_Y: float = -6.0  # river and bays; the basin of Cinderforge lies deeper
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

# Modelled places of ignis_places.glb and where they stand
const PLACES: Dictionary = {
	"cinderforge": Vector2(0.0, 0.0), "slag_harbor": Vector2(-280.0, -260.0), "obsidian_citadel": Vector2(320.0, -280.0), "caldera_spire": Vector2(-40.0, -490.0),
	"ash_refinery": Vector2(400.0, 120.0), "cinder_canyon": Vector2(-340.0, 320.0), "sulfur_watch": Vector2(260.0, 360.0),
	"forge": Vector2(150.0, -390.0), "sanctum": Vector2(-150.0, -600.0), "drydock": Vector2(10.0, 292.0), "prison_pier": Vector2(-430.0, -42.0),
}

static var _height: PackedFloat32Array


static func sample_height(x: float, z: float) -> float:
	if _height.is_empty():
		_height = KessaraTerrainBuilder.read_height_map(KIT_BASE + "ignis_height.exr")
	return KessaraTerrainBuilder.height_at(_height, x, z)


static func get_vehicle_terminals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Array in IgnisPlaces.SPEEDER_STOPS:
		var t: Vector2 = s[1]
		var b: Vector2 = s[2]
		out.append({"planet": "ignis", "label": s[0], "term_pos": Vector3(t.x, sample_height(t.x, t.y), t.y), "bay_pos": Vector3(b.x, sample_height(b.x, b.y) + 0.85, b.y)})
	return out


static func get_interactive_stations() -> Array[Dictionary]:
	return [
		{"id": "sabacc",          "pos": IgnisPlaces.CITY["sabacc"],    "radius": 3.4, "prompt": "Play Corellian Sabacc (Foundry Hall)"},
		{"id": "vendor",          "pos": IgnisPlaces.CITY["vendor"],     "radius": 3.1, "prompt": "Foundry Alloy & Parts Stall"},
		{"id": "munitions_stall", "pos": IgnisPlaces.CITY["munitions_stall"],     "radius": 3.1, "prompt": "Munitions & Grenade Quartermaster"},
		{"id": "food_stall",      "pos": IgnisPlaces.CITY["food_stall"],    "radius": 3.1, "prompt": "Smoked Rations Stall"},
		{"id": "shipyard_broker", "pos": IgnisPlaces.CITY["shipyard_broker"],    "radius": 3.2, "prompt": "Shipyard & Speeder Broker"},
		{"id": "bounties",        "pos": IgnisPlaces.CITY["bounties"],    "radius": 3.0, "prompt": "Bounty Guild Board"},
		{"id": "wardrobe_plaza",  "pos": IgnisPlaces.CITY["wardrobe_plaza"],    "radius": 2.9, "prompt": "Customize Appearance (Wardrobe Mirror)"},
		{"id": "slicing_terminal","pos": IgnisPlaces.CITY["slicing_terminal"],    "radius": 3.0, "prompt": "Open Slicing Console"},
		{"id": "mission_table",   "pos": IgnisPlaces.CITY["mission_table"],     "radius": 3.0, "prompt": "Open Mission Table"},
		{"id": "terminal",        "pos": IgnisPlaces.CITY["terminal"],    "radius": 3.6, "prompt": "Open Shipyard Terminal"},
		{"id": "capital_terminal","pos": IgnisPlaces.CAPITAL_TERMINAL,      "radius": 4.2, "prompt": "Open Ignis Drydock Terminal (Capital Ships)"},
	]


static func build_ignis_world(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "IgnisPeriodicTerrain"
	parent.add_child(root)
	var wrap_entries: Array[Dictionary] = []

	await _build_land(root, wrap_entries)

	await _build_places(root, wrap_entries)
	_build_cinderforge_hub(root.get_node("Region_cinderforge"))
	DailyLife.start("cinderforge", root.get_node("Region_cinderforge"))
	await PlanetSurfaceBuilder.breathe()
	await _build_scatter(root, wrap_entries)
	var ores := KessaraOres.new()
	ores.name = "Ores"
	ores.spots = IgnisPlaces.ORE_SPOTS
	ores.kinds = IgnisPlaces.ORES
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
	# Consoles a hero uses; the city itself is part of ignis_places.glb
	for spec: Array in [["terminal", -90.0], ["relay", 0.0], ["slicing_terminal", 0.0]]:
		var body := _solid_box(hub, Vector3(1.1, 1.85, 0.75), IgnisPlaces.CITY[spec[0]] + Vector3(0.0, 0.92, -0.45 if spec[1] == 0.0 else 0.0), Color.WHITE)
		body.name = "Station_" + String(spec[0])
		body.rotation_degrees.y = spec[1]
		KessaraScenery.console(body)
		(body.get_node("Landmark_console") as Node3D).position.y = -0.92
	TownStations.booths(hub, IgnisPlaces.BOOTHS)
	TownStations.mirror(hub, Vector3(-3.0, 0.0, 19.8), 0.0)
	TownStations.mission_table(hub, "ignis", IgnisPlaces.CITY["mission_table"], 0.0, Color(0.62, 0.52, 0.50))
	for at: Vector3 in [Vector3(-20.0, -6.0, -32.0), Vector3(34.0, -6.0, -36.0), Vector3(2.0, -6.0, -88.0), Vector3(36.0, -6.5, -4.0), Vector3(4.0, -6.0, -27.0)]:
		_add_light(hub, at, Color(1.0, 0.40, 0.12), 5.0, 44.0)  # the lava lights the rock from below
	_add_light(hub, Vector3(1.0, 26.0, -43.0), Color(0.45, 0.80, 1.0), 2.8, 24.0)

	# 8. Rising Volcanic Ember Particles (lightweight GPU pass)
	var embers := GPUParticles3D.new()
	embers.name = "IgnisEmbers"
	embers.position = Vector3(6.0, -7.0, -52.0)
	embers.amount = 160
	embers.lifetime = 9.0
	embers.visibility_aabb = AABB(Vector3(-60, -8, -60), Vector3(120, 60, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(48.0, 3.0, 46.0)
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

	# People of the city
	var n_arm := _spawn_npc(hub, Vector3(-16.9, 0.1, 11.5), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Foundry Armorer", Color(0.55, 0.24, 0.14, 0.68), "ignis", [], 90.0)
	n_arm.can_talk = true
	n_arm.npc_role_title = "Cinderforge Master Smith"
	n_arm.mission_hook_id = "q_ignis_forge"
	n_arm.dialogue_lines = PackedStringArray([
		"The lava canals run hot tonight, off-worlder. If you want true Beskar, earn it past the Ashfall ridges.",
		"Check the Mission Table when you're ready to push the raiders back from the refinery.",
	])
	var n_rat := _spawn_npc(hub, Vector3(-16.9, 0.1, 17.0), FrontierNPC.Role.CANTINA_PATRON, "merchant", "Rations Quartermaster", Color(0.36, 0.28, 0.20, 0.62), "ignis", [], 90.0)
	n_rat.can_talk = true
	n_rat.npc_role_title = "Citadel Quartermaster"
	n_rat.dialogue_lines = PackedStringArray([
		"Smoked rations keep the heat off your lungs down on the smelter decks.",
		"Step up to the booth if you need stims or travel packs.",
	])
	var n_smelt := _spawn_npc(hub, Vector3(-52.4, 6.15, -22.3), FrontierNPC.Role.CANTINA_PATRON, "scout", "Smelter Boss", Color(0.68, 0.34, 0.16, 0.65), "ignis", [], 55.0)
	n_smelt.can_talk = true
	n_smelt.npc_role_title = "Refinery Foreman"
	n_smelt.dialogue_lines = PackedStringArray([
		"Imperial armor patrols swept past the Obsidian Sanctum an hour ago.",
		"Don't go looking for trouble up north unless you're ready for a legend.",
	])
	# Sellers and guests of the market: place, yaw, look, name, colour, what they say
	for p: Array in [
		[Vector3(-13.0, -3.4, -9.4), 180.0, "merchant", "Lamp Seller", Color(0.62, 0.40, 0.16, 0.62), "Every lamp here was blown over the basin. The glass never quite forgets the heat."],
		[Vector3(4.6, -3.4, -9.4), 180.0, "scout", "Coolant Trader", Color(0.22, 0.38, 0.40, 0.62), "Coolant, fresh coolant! Down here it is worth more than spice."],
		[Vector3(10.4, -3.4, -9.4), 180.0, "merchant", "Scrap Dealer", Color(0.46, 0.30, 0.20, 0.66), "Half of this came off a cruiser that never flew again. Don't ask which half."],
		[Vector3(-17.5, 0.1, 5.2), 90.0, "scout", "Filter Seller", Color(0.30, 0.36, 0.34, 0.64), "Change your mask filter before an ash storm, not after. People keep learning that the hard way."],
		[Vector3(-1.8, 0.1, 9.6), 0.0, "merchant", "Spice Cook", Color(0.66, 0.44, 0.18, 0.62), "I roast everything over a lava vent. Two breaths and it's done, three and it's coal."],
		[Vector3(3.6, 0.1, 9.6), 0.0, "merchant", "Rope Maker", Color(0.58, 0.24, 0.18, 0.64), "Iron rope, cinder-proof. The crane crews hang their lives on it."],
		[Vector3(-1.8, 0.1, 14.6), 180.0, "scout", "Cloth Trader", Color(0.40, 0.20, 0.34, 0.62), "This weave sheds sparks. Ordinary cloth lasts about an hour in Cinderforge."],
		[Vector3(3.6, 0.1, 14.6), 180.0, "merchant", "Tool Grinder", Color(0.26, 0.36, 0.38, 0.62), "Bring me a dull blade and I bring you back a sharp one. Slow days, I sharpen spoons."],
		[Vector3(-15.8, -3.4, -15.6), 180.0, "scout", "Off-shift Smelter", Color(0.62, 0.32, 0.18, 0.66), "Look at it long enough and the lava starts to breathe."],
		[Vector3(-14.8, -3.4, -15.5), 205.0, "merchant", "Old Caster", Color(0.34, 0.30, 0.30, 0.64), "My grandmother poured the first ring of that tower. It still stands straight."],
		[Vector3(16.6, -3.4, -14.9), 215.0, "scout", "Crane Hand", Color(0.52, 0.36, 0.20, 0.66), "See that platform? Nothing under it but iron, air and lava."],
		[Vector3(-7.4, 0.1, -2.2), -60.0, "merchant", "Hungry Hauler", Color(0.44, 0.30, 0.22, 0.64), "Sit down, the coals are free. The food isn't."],
		[Vector3(-1.2, 0.1, 11.7), 170.0, "scout", "Market Guest", Color(0.36, 0.34, 0.42, 0.62), "I came for one bolt. That was three stalls ago."],
		[Vector3(4.6, 0.1, 12.6), -10.0, "merchant", "Haggling Smith", Color(0.56, 0.26, 0.16, 0.66), "Forty credits for that? The handle alone is older than you!"],
	]:
		var guest := _spawn_npc(hub, p[0], FrontierNPC.Role.CANTINA_PATRON, p[2], p[3], p[4], "ignis", [], p[1])
		guest.can_talk = true
		guest.npc_role_title = "Cinderforge"
		guest.dialogue_lines = PackedStringArray([p[5]])
	_spawn_npc(hub, Vector3(-4.0, -3.4, -13.4), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Water Carrier", Color(0.24, 0.32, 0.36, 0.66), "ignis", [Vector3(-13.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.5), Vector3(16.0, 0.0, 0.8)])
	_spawn_npc(hub, Vector3(0.5, 0.1, -3.5), FrontierNPC.Role.CITIZEN_PATROL, "merchant", "Forge Worker", Color(0.28, 0.24, 0.24, 0.72), "ignis", [Vector3(-4.0, 0.0, 1.0), Vector3(5.0, 0.0, 2.0), Vector3(0.0, 0.0, 9.0)])
	_spawn_npc(hub, Vector3(-2.5, 0.1, 1.5), FrontierNPC.Role.CITIZEN_PATROL, "scout", "Foundry Courier", Color(0.42, 0.26, 0.20, 0.64), "ignis", [Vector3(0.0, 0.0, 0.0), Vector3(6.0, 0.0, -3.0), Vector3(2.0, 0.0, 5.0)])
	_spawn_npc(hub, Vector3(3.2, 0.1, 4.5), FrontierNPC.Role.ASTROMECH_DROID, "", "R5-C9 Foundry Unit", Color(0, 0, 0, 0), "ignis", [Vector3(4.5, 0.0, 0.0), Vector3(-2.5, 0.0, 3.5)])
	_spawn_npc(hub, Vector3(-2.6, 0.1, 5.2), FrontierNPC.Role.GONK_DROID, "", "GNK-4 Power Core", Color(0, 0, 0, 0), "ignis", [Vector3(-2.5, 0.0, -2.5), Vector3(2.0, 0.0, 1.5)])
	_spawn_npc(hub, Vector3(34.0, sample_height(34.0, -132.0) + 0.2, -132.0), FrontierNPC.Role.RAIDER_ENEMY, "magma_trooper", "Imperial Magma Trooper", Color(0, 0, 0, 0), "ignis", [], 0.0, true)


# All modelled places, the people outside the city, and the two mission buildings that always stand.
static func _build_places(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var models := (load(KIT_BASE + "ignis_places.glb") as PackedScene).instantiate()
	var at: Dictionary = {}  # place -> its node, moved up to the ground
	for id: String in PLACES:
		var xz: Vector2 = PLACES[id]
		var reg := _make_region(root, "Region_" + id, xz, wrap_entries)
		KessaraScenery.mark(reg, id, models)
		at[id] = reg
		await PlanetSurfaceBuilder.breathe()
	_dock_terminal(at["drydock"])
	for s: Array in IgnisPlaces.SPEEDER_STOPS:
		var reg := _make_region(root, "SpeederStop_" + String(s[0]).to_snake_case(), s[2], wrap_entries)
		var plate := Node3D.new()
		plate.position.y = sample_height(s[2].x, s[2].y) + 0.12
		reg.add_child(plate)
		_copy_mark(plate, "speeder_stop", models)
		await PlanetSurfaceBuilder.breathe()
	models.free()

	var people := func(place: String, x: float, z: float, role: FrontierNPC.Role, look: String, title: String, tint: Color, yaw: float = 0.0, way: Array[Vector3] = [], imperial: bool = false) -> void:
		var xz: Vector2 = PLACES[place]
		await PlanetSurfaceBuilder.breathe()
		_spawn_npc(at[place], Vector3(x, sample_height(xz.x + x, xz.y + z) + 0.2, z), role, look, title, tint, "ignis", way, yaw, imperial)
	const WALK := FrontierNPC.Role.CITIZEN_PATROL
	const STAND := FrontierNPC.Role.CANTINA_PATRON
	const FOE := FrontierNPC.Role.RAIDER_ENEMY
	const NONE := Color(0, 0, 0, 0)

	await people.call("slag_harbor", 1.5, -4.0, WALK, "merchant", "Slag Miner", Color(0.62, 0.28, 0.14, 0.65), 0.0, [Vector3(-3.0, 0.0, 2.0), Vector3(4.0, 0.0, -2.0)] as Array[Vector3])
	await people.call("slag_harbor", 5.6, 2.3, STAND, "scout", "Harbor Factor", Color(0.32, 0.28, 0.26, 0.65), -155.0)
	await people.call("slag_harbor", -3.6, 6.2, STAND, "merchant", "Ingot Trader", Color(0.56, 0.36, 0.18, 0.62), 20.0)
	await people.call("slag_harbor", -8.0, -3.5, WALK, "scout", "Smelter Guard", Color(0.38, 0.22, 0.18, 0.68), 0.0, [Vector3(3.0, 0.0, 1.0), Vector3(-2.0, 0.0, 3.5)] as Array[Vector3])
	await people.call("slag_harbor", -1.5, 12.5, FrontierNPC.Role.ASTROMECH_DROID, "", "R2-S7 Ore Scanner", NONE, 0.0, [Vector3(3.0, 0.0, 0.0)] as Array[Vector3])

	for p: Array in [[-13.5, 23.0, 80.0, "merchant", "Bolt Seller"], [13.5, 24.0, -80.0, "scout", "Net Mender"], [-9.0, 38.0, 60.0, "scout", "Ember Cook"], [8.6, 38.0, -60.0, "merchant", "Ingot Buyer"], [-3.0, 30.0, 40.0, "merchant", "Dock Hand"], [-1.8, 30.6, -140.0, "scout", "Barge Pilot"]]:
		await people.call("slag_harbor", p[0], p[1], STAND, p[3], p[4], Color(0.50, 0.32, 0.20, 0.64), p[2])

	await people.call("ash_refinery", 0.0, 2.0, WALK, "merchant", "Refinery Tech", Color(0.42, 0.26, 0.18, 0.65), 0.0, [Vector3(-4.0, 0.0, 0.0), Vector3(4.0, 0.0, 3.0)] as Array[Vector3])
	await people.call("ash_refinery", -6.9, 2.5, STAND, "merchant", "Ore Clerk", Color(0.55, 0.34, 0.20, 0.62), 90.0)
	await people.call("ash_refinery", 5.6, 8.3, STAND, "scout", "Foreman", Color(0.64, 0.32, 0.16, 0.66), -155.0)
	await people.call("ash_refinery", 1.5, -6.5, WALK, "merchant", "Hauler Pilot", Color(0.32, 0.28, 0.24, 0.65), 0.0, [Vector3(-2.5, 0.0, 2.0), Vector3(2.5, 0.0, -1.5)] as Array[Vector3])
	await people.call("ash_refinery", -2.0, 13.0, FrontierNPC.Role.GONK_DROID, "", "GNK-6 Refinery Core", NONE, 0.0, [Vector3(2.5, 0.0, 0.0)] as Array[Vector3])

	await people.call("obsidian_citadel", -13.0, 6.0, FOE, "magma_trooper", "Imperial Magma Trooper", NONE, 0.0, [] as Array[Vector3], true)
	await people.call("obsidian_citadel", -4.0, 2.0, FOE, "officer", "Bastion Commander", NONE, 0.0, [] as Array[Vector3], true)

	var shrine := ForceShrine.new()
	shrine.shrine_name = "Caldera Crucible Shrine"
	shrine.planet_id = "ignis"
	shrine.position.y = -0.55
	(at["caldera_spire"] as Node3D).add_child(shrine)

	await people.call("cinder_canyon", 26.0, -14.0, FOE, "scavenger", "Ash Scavenger", Color(0.45, 0.20, 0.14, 0.45))
	await people.call("sulfur_watch", 2.0, 2.0, WALK, "scout", "Ridge Scout", Color(0.58, 0.30, 0.14, 0.66), 0.0, [Vector3(-3.0, 0.0, 2.0), Vector3(3.0, 0.0, -2.0)] as Array[Vector3])

	# The missions play around these two; they stand here for everybody
	for spec: Array in [["forge", "beskar_forge"], ["sanctum", "obsidian_sanctum"]]:
		var xz: Vector2 = PLACES[spec[0]]
		_place_glb(at[spec[0]], "res://assets/models/missions/%s.glb" % spec[1], Vector3(0.0, sample_height(xz.x, xz.y), 0.0), 0.0, Vector3.ONE, true, true)


static func _copy_mark(parent: Node3D, key: String, models: Node) -> void:
	var set_ := Node3D.new()
	for n in models.get_children():
		if String(n.name).begins_with("mark_%s_" % key):
			set_.add_child(n.duplicate())
	KessaraScenery.mark(parent, key, set_)
	set_.free()


static func _dock_terminal(dock: Node3D) -> void:
	dock.set_meta("no_curve", true)
	dock.set_meta("terminal_world_pos", IgnisPlaces.CAPITAL_TERMINAL)
	var xz := IgnisPlaces.CAPITAL_TERMINAL - IgnisPlaces.CAPITAL_DOCK
	var term := _solid_box(dock, Vector3(1.2, 1.85, 0.75), Vector3(xz.x, 0.92, xz.z), Color.WHITE)
	term.name = "Station_capital_terminal"
	term.rotation_degrees.y = -90.0
	KessaraScenery.console(term)
	(term.get_node("Landmark_console") as Node3D).position.y = -0.92


# Modelled land: 16 cells of ground, cliffs and lava, each solid and wrapping on its own.
static func _build_land(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var land := (load(KIT_BASE + "ignis_land.glb") as PackedScene).instantiate()
	var cell: float = WORLD_SIZE / float(CELLS)
	for cz in CELLS:
		for cx in CELLS:
			var chunk := _make_region(root, "IgnisChunk_%d_%d" % [cx, cz], Vector2((cx + 0.5) * cell - WRAP_HALF, (cz + 0.5) * cell - WRAP_HALF), wrap_entries)
			for kind: String in {"Ground": "ground", "Cliff": "rock", "Lava": "lava"}:
				var mi := land.get_node_or_null("%s_%d_%d" % [kind, cx, cz]) as MeshInstance3D
				if mi == null:
					continue
				land.remove_child(mi)
				mi.owner = null
				mi.material_override = IgnisLook.material({"Ground": "ground", "Cliff": "rock", "Lava": "lava"}[kind])
				if kind != "Cliff":
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunk.add_child(mi)
				var body := StaticBody3D.new()
				body.name = kind + "Body"
				body.collision_mask = 0
				if kind == "Lava":
					body.set_meta("lava", true)  # burns a hero, see mos_vespera.gd
				var shape := mi.mesh.create_trimesh_shape()
				shape.backface_collision = true
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body.add_child(cs)
				chunk.add_child(body)
				await PlanetSurfaceBuilder.breathe()
	land.free()


# Basalt columns, blades, vents, dead trees and road marks at the spots chosen by tools/blender_scripts/ignis/build_scatter.py
static func _build_scatter(root: Node3D, wrap_entries: Array[Dictionary]) -> void:
	var data: Dictionary = (load(KIT_BASE + "ignis_bits.json") as JSON).data
	var models := (load(KIT_BASE + "ignis_bits.glb") as PackedScene).instantiate()
	var cells: Array[Node3D] = []
	var cell_sz: float = WORLD_SIZE / float(CELLS)
	for i in CELLS * CELLS:
		cells.append(_make_region(root, "NatureCell_%d_%d" % [i % CELLS, i / CELLS], Vector2((i % CELLS + 0.5) * cell_sz - WRAP_HALF, (i / CELLS + 0.5) * cell_sz - WRAP_HALF), wrap_entries))
	for kind: String in data["spots"]:
		await PlanetSurfaceBuilder.breathe()
		var spots: Array = data["spots"][kind]
		var xforms: Dictionary = {}
		var box: AABB = (models.get_node(kind + ("__metal" if kind == "wreck" else "__stone")) as MeshInstance3D).mesh.get_aabb()
		var shape: ConcavePolygonShape3D = null
		if kind != "snag":  # nobody should hang in the thin branches of a dead tree
			shape = (models.get_node(kind + ("__metal" if kind == "wreck" else "__stone")) as MeshInstance3D).mesh.create_trimesh_shape()
			shape.backface_collision = true
		for i in range(0, spots.size(), 4):
			var x: float = spots[i]
			var z: float = spots[i + 1]
			var size: float = spots[i + 3]
			var c: Vector2i = KessaraTerrainBuilder._nature_cell_index(x, z)
			var k: int = c.y * CELLS + c.x
			var at := Vector3(x, sample_height(x, z) - 0.15 * size, z) - cells[k].position
			if not xforms.has(k):
				xforms[k] = [] as Array[Transform3D]
			(xforms[k] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, float(spots[i + 2])).scaled(Vector3.ONE * size), at))
			var body := cells[k].get_node_or_null("BasaltPillarsCol") as StaticBody3D
			if body == null:
				body = StaticBody3D.new()
				body.name = "BasaltPillarsCol"
				body.collision_mask = 0
				cells[k].add_child(body)
			var cs := CollisionShape3D.new()
			if shape != null:
				cs.shape = shape
				cs.transform = (xforms[k] as Array[Transform3D])[-1]
			else:
				var trunk := CylinderShape3D.new()
				trunk.radius = 0.25 * size
				trunk.height = box.end.y * size * 0.9
				cs.shape = trunk
				cs.position = at + Vector3.UP * trunk.height * 0.5
			body.add_child(cs)
		for k: int in xforms:
			for mat: String in ["stone", "glow", "metal"]:
				var model := models.get_node_or_null("%s__%s" % [kind, mat]) as MeshInstance3D
				if model == null:
					continue
				KessaraTerrainBuilder._add_mm(cells[k], "%s__%s" % [kind, mat], model.mesh, xforms[k])
				var mm := cells[k].get_child(-1) as MultiMeshInstance3D
				mm.material_override = IgnisLook.material(mat)
				if mat != "glow":
					mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var near := GroundDetail.new()
	near.name = "GroundDetail"
	var slopes := KessaraTerrainBuilder.read_height_map(KIT_BASE + "ignis_slopes.exr")
	near.height = func(px: float, pz: float) -> float: return KessaraTerrainBuilder.height_at(slopes, px, pz)
	near.map = Marshalls.base64_to_raw(data["detail"])
	for m: Array in [["pebbles_a", "stone", 8, [1.0, 0.1, 0.0], 4], ["pebbles_b", "stone", 8, [0.1, 1.0, 0.0], 4], ["pebbles_c", "stone", 5, [0.0, 0.0, 1.0], 4],
			["plates", "stone", 3, [0.8, 0.25, 0.3], 9], ["rock_a", "stone", 3, [0.9, 0.2, 0.5], 9], ["rock_b", "stone", 3, [0.0, 0.8, 0.0], 9],
			["brush_a", "leaf", 4, [0.6, 0.2, 0.1], 6], ["brush_b", "leaf", 5, [0.1, 0.9, 0.4], 6]]:
		var model := models.get_node("near_%s__%s" % [m[0], m[1]]) as MeshInstance3D
		near.models.append([model.mesh, IgnisLook.material(m[1]), m[2], m[3], m[4], m[1] == "stone" and not String(m[0]).begins_with("pebbles")])
	root.add_child(near)
	models.free()
	await PlanetSurfaceBuilder.breathe()
	_build_smoke(cells, data["smoke"])


# Smoke over vents, pools and the volcano: one quad per puff, all of a cell in one draw.
static func _build_smoke(cells: Array[Node3D], spots: Array) -> void:
	const PUFFS := 7
	var per_cell: Dictionary = {}
	for s: Array in spots:
		var c: Vector2i = KessaraTerrainBuilder._nature_cell_index(s[0], s[1])
		per_cell.get_or_add(c.y * CELLS + c.x, []).append(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6401
	for k: int in per_cell:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = QuadMesh.new()
		mm.instance_count = per_cell[k].size() * PUFFS
		var box := AABB()
		for i in mm.instance_count:
			var s: Array = per_cell[k][i / PUFFS]
			var size: float = s[2]
			var at := Vector3(s[0], float(s[3]) if s.size() > 3 else maxf(sample_height(s[0], s[1]), 62.0 if size > 8.0 else -99.0), s[1]) - cells[k].position
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
			mm.set_instance_custom_data(i, Color(float(i % PUFFS) / PUFFS + rng.randf() * 0.08, size * rng.randf_range(0.8, 1.2), 1.0 if size < 1.5 else 0.0, rng.randf_range(-0.6, 0.6)))
			var room := AABB(at, Vector3.ZERO).grow(size * 9.0)
			box = room if i == 0 else box.merge(room)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Smoke"
		mmi.multimesh = mm
		mmi.custom_aabb = box
		mmi.material_override = IgnisLook.material("smoke")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cells[k].add_child(mmi)
