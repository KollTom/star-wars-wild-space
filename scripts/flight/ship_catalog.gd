class_name ShipCatalog
extends RefCounted

# Catalog of 8 iconic Stylized Clone Wars / Original Trilogy starships
# plus dynamic wrapper for custom M3 2D-sculpted "ship" blueprints.

const ORDER: PackedStringArray = [
	"tie_ln", "tie_in", "xwing", "delta7", "firespray", "yt1300", "uwing", "wildspace_custom"
]

const SHIPS: Dictionary = {
	"tie_ln": {
		"id": "tie_ln",
		"name": "TIE/ln Fighter",
		"class_label": "Interceptor",
		"model_path": "res://assets/models/ships/ship_tie_ln.glb",
		"walkable": false,
		"has_sfoils": false,
		"hull": 120.0,
		"shields": 40.0,
		"speed": 64.0,
		"boost_speed": 102.0,
		"turn_rate": 2.2,
		"laser_damage": 18.0,
		"torpedoes": 2,
		"price": 1200,
		"chase_dist": 12.0,
		"chase_height": 3.4,
		"cockpit_pos": Vector3(0.0, 0.25, -0.55),
	},
	"tie_in": {
		"id": "tie_in",
		"name": "TIE/IN Interceptor",
		"class_label": "Interceptor",
		"model_path": "res://assets/models/ships/ship_tie_in.glb",
		"walkable": false,
		"has_sfoils": false,
		"hull": 135.0,
		"shields": 55.0,
		"speed": 74.0,
		"boost_speed": 116.0,
		"turn_rate": 2.5,
		"laser_damage": 24.0,
		"torpedoes": 4,
		"price": 2400,
		"chase_dist": 13.0,
		"chase_height": 3.4,
		"cockpit_pos": Vector3(0.0, 0.25, -0.55),
	},
	"xwing": {
		"id": "xwing",
		"name": "T-65 X-Wing",
		"class_label": "Starfighter",
		"model_path": "res://assets/models/ships/ship_xwing.glb",
		"walkable": false,
		"has_sfoils": true,
		"hull": 190.0,
		"shields": 140.0,
		"speed": 62.0,
		"boost_speed": 100.0,
		"turn_rate": 2.0,
		"laser_damage": 26.0,
		"torpedoes": 6,
		"price": 3800,
		"chase_dist": 15.5,
		"chase_height": 4.2,
		"cockpit_pos": Vector3(0.0, 0.85, 0.15),
	},
	"delta7": {
		"id": "delta7",
		"name": "Delta-7 Aethersprite",
		"class_label": "Jedi Starfighter",
		"model_path": "res://assets/models/ships/ship_delta7.glb",
		"walkable": false,
		"has_sfoils": false,
		"hull": 140.0,
		"shields": 110.0,
		"speed": 76.0,
		"boost_speed": 122.0,
		"turn_rate": 2.75,
		"laser_damage": 22.0,
		"torpedoes": 4,
		"price": 4200,
		"chase_dist": 13.0,
		"chase_height": 3.2,
		"cockpit_pos": Vector3(0.0, 0.65, 1.1),
	},
	"firespray": {
		"id": "firespray",
		"name": "Firespray Patrol Craft",
		"class_label": "Walkable Gunship",
		"model_path": "res://assets/models/ships/ship_firespray.glb",
		"walkable": true,
		"has_sfoils": false,
		"hull": 290.0,
		"shields": 210.0,
		"speed": 52.0,
		"boost_speed": 88.0,
		"turn_rate": 1.65,
		"laser_damage": 30.0,
		"torpedoes": 8,
		"price": 6500,
		"chase_dist": 16.5,
		"chase_height": 5.0,
		"cockpit_pos": Vector3(0.0, 1.75, -0.7),
	},
	"yt1300": {
		"id": "yt1300",
		"name": "YT-1300 Light Freighter",
		"class_label": "Walkable Freighter",
		"model_path": "res://assets/models/ships/ship_yt1300.glb",
		"walkable": true,
		"has_sfoils": false,
		"hull": 360.0,
		"shields": 260.0,
		"speed": 50.0,
		"boost_speed": 86.0,
		"turn_rate": 1.45,
		"laser_damage": 28.0,
		"torpedoes": 8,
		"price": 7800,
		"chase_dist": 21.0,
		"chase_height": 6.4,
		"cockpit_pos": Vector3(5.4, 0.9, -2.5),
	},
	"uwing": {
		"id": "uwing",
		"name": "UT-60D U-Wing",
		"class_label": "Walkable Dropship",
		"model_path": "res://assets/models/ships/ship_uwing.glb",
		"walkable": true,
		"has_sfoils": false,
		"hull": 280.0,
		"shields": 190.0,
		"speed": 56.0,
		"boost_speed": 92.0,
		"turn_rate": 1.60,
		"laser_damage": 24.0,
		"torpedoes": 6,
		"price": 5900,
		"chase_dist": 18.0,
		"chase_height": 4.8,
		"cockpit_pos": Vector3(0.0, 0.65, -3.5),
	},
	"wildspace_custom": {
		"id": "wildspace_custom",
		"name": "Wild Space Outrigger",
		"class_label": "Walkable Corvette",
		"model_path": "res://assets/models/ships/ship_wildspace_custom.glb",
		"walkable": true,
		"has_sfoils": false,
		"hull": 260.0,
		"shields": 180.0,
		"speed": 58.0,
		"boost_speed": 96.0,
		"turn_rate": 1.85,
		"laser_damage": 26.0,
		"torpedoes": 6,
		"price": 5200,
		"chase_dist": 17.0,
		"chase_height": 4.6,
		"cockpit_pos": Vector3(0.0, 1.15, -1.8),
	},
}


static func get_spec(ship_id: String) -> Dictionary:
	if SHIPS.has(ship_id):
		return (SHIPS[ship_id] as Dictionary).duplicate(true)
	return (SHIPS["yt1300"] as Dictionary).duplicate(true)


static func get_next_ship_id(current_id: String) -> String:
	var idx: int = ORDER.find(current_id)
	if idx == -1:
		return ORDER[0]
	return ORDER[(idx + 1) % ORDER.size()]


static func from_custom_blueprint(bp_dict: Dictionary) -> Dictionary:
	var bp := VoxelBlueprintData.from_dict(bp_dict)
	var solved: Dictionary = CoreGraphSolver.solve(bp)
	var thrust: float = float(solved.get("ship_thrust", 100))
	var firepower: float = float(solved.get("ship_firepower", 45))
	return {
		"id": "custom:" + bp.blueprint_id,
		"name": bp.name,
		"class_label": "Custom Sculpted",
		"model_path": "",
		"custom_bp_dict": bp_dict.duplicate(true),
		"walkable": false,
		"has_sfoils": false,
		"hull": clampf(160.0 + float(solved.get("voxel_count", 20)) * 0.8, 140.0, 420.0),
		"shields": clampf(80.0 + float(solved.get("power_gen", 0)) * 0.8, 60.0, 320.0),
		"speed": clampf(48.0 + thrust * 0.08, 45.0, 90.0),
		"boost_speed": clampf(82.0 + thrust * 0.12, 75.0, 138.0),
		"turn_rate": clampf(2.4 - float(solved.get("mass_kg", 40.0)) * 0.004, 1.3, 2.7),
		"laser_damage": clampf(16.0 + firepower * 0.25, 16.0, 52.0),
		"torpedoes": 4,
		"price": 0,
		"chase_dist": 16.0,
		"chase_height": 4.4,
		"cockpit_pos": Vector3(0.0, 0.8, -0.5),
	}
