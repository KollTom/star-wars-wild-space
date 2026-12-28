class_name PlanetSurfaceBuilder
extends RefCounted

# Modular surface builders for Ignis Prime (Volcanic Foundry) & Virelia (Kyber Moon).

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")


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
	sb.add_child(mi)
	parent.add_child(sb)
	return sb


static func build_ignis_surface(root: Node3D) -> void:
	# Obsidian basalt volcanic basin with glowing magma rivers + Imperial Garrison
	_solid_box(root, Vector3(1600.0, 2.0, 1600.0), Vector3(0.0, -1.0, -60.0), Color(0.16, 0.14, 0.15), false, 0.1, 0.92)
	_solid_box(root, Vector3(160.0, 0.2, 22.0), Vector3(0.0, 0.05, -36.0), Color(0.98, 0.34, 0.08), true)
	_solid_box(root, Vector3(26.0, 0.2, 140.0), Vector3(-28.0, 0.05, -20.0), Color(0.98, 0.34, 0.08), true)
	# Foundry steel landing pad at (26, 0, 10.5)
	_solid_box(root, Vector3(24.0, 0.4, 24.0), Vector3(26.0, 0.1, 10.5), Color(0.28, 0.30, 0.34), false, 0.6, 0.55)
	_solid_box(root, Vector3(36.0, 0.4, 18.0), Vector3(0.0, 0.15, 2.0), Color(0.24, 0.25, 0.28), false, 0.55, 0.6)
	# Basalt foundry ridges
	_solid_box(root, Vector3(28.0, 18.0, 18.0), Vector3(-42.0, 8.0, -10.0), Color(0.20, 0.17, 0.18), false, 0.0, 0.95)
	_solid_box(root, Vector3(34.0, 22.0, 16.0), Vector3(32.0, 10.0, -48.0), Color(0.18, 0.15, 0.16), false, 0.0, 0.95)

	# 4 Beskar & Tibanna ore veins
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

	# Imperial Garrison Troopers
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
	# Mist-shrouded mossy plateau + ancient temple spires + Kyber grove
	_solid_box(root, Vector3(1600.0, 2.0, 1600.0), Vector3(0.0, -1.0, -60.0), Color(0.18, 0.28, 0.22), false, 0.0, 0.94)
	_solid_box(root, Vector3(24.0, 0.3, 24.0), Vector3(26.0, 0.05, 10.5), Color(0.30, 0.36, 0.34), false, 0.2, 0.85)
	_solid_box(root, Vector3(28.0, 0.25, 22.0), Vector3(0.0, 0.05, 2.0), Color(0.26, 0.34, 0.28), false, 0.0, 0.92)
	# Ancient towering temple monoliths
	for mpos in [Vector3(-24.0, 10.0, -28.0), Vector3(22.0, 12.0, -32.0), Vector3(0.0, 14.0, -52.0)]:
		_solid_box(root, Vector3(6.5, 22.0, 6.5), mpos, Color(0.28, 0.34, 0.32), false, 0.0, 0.90)

	# Ancient Kyber Force Shrine
	var shrine := ForceShrine.new()
	shrine.shrine_name = "Virelia Kyber Temple"
	shrine.position = Vector3(-12.0, 0.1, -12.0)
	root.add_child(shrine)

	# 4 Kyber & Circuit crystal veins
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

	# Kyber Poacher raiders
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
