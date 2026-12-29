class_name PlanetSurfaceBuilder
extends RefCounted

# Modular facade delegating to the M6.4 Gold-Bar curved-world planet builders:
#   - IgnisTerrainBuilder (Cinderforge Citadel, Slag Harbor, Ashfall Refinery, lava rivers)
#   - VireliaTerrainBuilder (Sylvan Spire, Mistwood Village, Emerald Terraces, Kyber lagoon)

static func build_ignis_surface(root: Node3D) -> Dictionary:
	return IgnisTerrainBuilder.build_ignis_world(root)


static func build_virelia_surface(root: Node3D) -> Dictionary:
	return VireliaTerrainBuilder.build_virelia_world(root)
