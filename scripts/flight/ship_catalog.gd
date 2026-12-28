class_name ShipCatalog
extends RefCounted

# Catalog of 8 iconic Stylized Clone Wars / Original Trilogy starships
# plus dynamic wrapper for custom M3 2D-sculpted "ship" blueprints.
# Includes unobstructed 1P cockpit metadata and multi-crew turret seat specs.

const ORDER: PackedStringArray = [
	"tie_ln", "tie_in", "xwing", "delta7", "firespray", "yt1300", "uwing", "wildspace_custom"
]

const SHIPS: Dictionary = {
	"tie_ln": {
		"id": "tie_ln",
		"name": "TIE/ln Fighter",
		"class_label": "Interceptor",
		"model_path": "res://assets/models/ships/ship_tie_ln.glb",
		"cockpit_style": "tie",
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": [],
		"hull": 120.0,
		"shields": 40.0,
		"speed": 66.0,
		"boost_speed": 108.0,
		"turn_rate": 2.35,
		"laser_damage": 18.0,
		"torpedoes": 2,
		"price": 1200,
		"chase_dist": 12.0,
		"chase_height": 3.4,
		"cockpit_pos": Vector3(0.0, 0.15, -0.25),
	},
	"tie_in": {
		"id": "tie_in",
		"name": "TIE/IN Interceptor",
		"class_label": "Interceptor",
		"model_path": "res://assets/models/ships/ship_tie_in.glb",
		"cockpit_style": "tie",
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": [],
		"hull": 135.0,
		"shields": 55.0,
		"speed": 76.0,
		"boost_speed": 122.0,
		"turn_rate": 2.65,
		"laser_damage": 24.0,
		"torpedoes": 4,
		"price": 2400,
		"chase_dist": 13.0,
		"chase_height": 3.4,
		"cockpit_pos": Vector3(0.0, 0.15, -0.25),
	},
	"xwing": {
		"id": "xwing",
		"name": "T-65 X-Wing",
		"class_label": "Starfighter",
		"model_path": "res://assets/models/ships/ship_xwing.glb",
		"cockpit_style": "fighter",
		"walkable": false,
		"has_sfoils": true,
		"turret_seats": [],
		"hull": 190.0,
		"shields": 140.0,
		"speed": 64.0,
		"boost_speed": 106.0,
		"turn_rate": 2.15,
		"laser_damage": 26.0,
		"torpedoes": 6,
		"price": 3800,
		"chase_dist": 15.5,
		"chase_height": 4.2,
		"cockpit_pos": Vector3(0.0, 1.22, -0.35),
	},
	"delta7": {
		"id": "delta7",
		"name": "Delta-7 Aethersprite",
		"class_label": "Jedi Starfighter",
		"model_path": "res://assets/models/ships/ship_delta7.glb",
		"cockpit_style": "fighter",
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": [],
		"hull": 140.0,
		"shields": 110.0,
		"speed": 78.0,
		"boost_speed": 128.0,
		"turn_rate": 2.85,
		"laser_damage": 22.0,
		"torpedoes": 4,
		"price": 4200,
		"chase_dist": 13.0,
		"chase_height": 3.2,
		"cockpit_pos": Vector3(0.0, 0.85, 0.90),
	},
	"firespray": {
		"id": "firespray",
		"name": "Firespray Patrol Craft",
		"class_label": "Walkable Gunship",
		"model_path": "res://assets/models/ships/ship_firespray.glb",
		"cockpit_style": "freighter",
		"walkable": true,
		"has_sfoils": false,
		"turret_seats": [
			{"label": "Tail Blaster Turret", "pos": Vector3(0.0, -1.4, 2.6), "dir": 1},
		],
		"hull": 290.0,
		"shields": 210.0,
		"speed": 54.0,
		"boost_speed": 92.0,
		"turn_rate": 1.80,
		"laser_damage": 30.0,
		"torpedoes": 8,
		"price": 6500,
		"chase_dist": 16.5,
		"chase_height": 5.0,
		"cockpit_pos": Vector3(0.0, 1.85, -1.0),
	},
	"yt1300": {
		"id": "yt1300",
		"name": "YT-1300 Light Freighter",
		"class_label": "Walkable Freighter",
		"model_path": "res://assets/models/ships/ship_yt1300.glb",
		"cockpit_style": "freighter",
		"walkable": true,
		"has_sfoils": false,
		"turret_seats": [
			{"label": "Dorsal Quad Turret", "pos": Vector3(0.0, 2.35, -0.4), "dir": 1},
			{"label": "Ventral Quad Turret", "pos": Vector3(0.0, -1.95, -0.4), "dir": -1},
		],
		"hull": 360.0,
		"shields": 260.0,
		"speed": 52.0,
		"boost_speed": 90.0,
		"turn_rate": 1.55,
		"laser_damage": 28.0,
		"torpedoes": 8,
		"price": 7800,
		"chase_dist": 21.0,
		"chase_height": 6.4,
		"cockpit_pos": Vector3(0.0, 1.55, -4.45),
	},
	"uwing": {
		"id": "uwing",
		"name": "UT-60D U-Wing",
		"class_label": "Walkable Dropship",
		"model_path": "res://assets/models/ships/ship_uwing.glb",
		"cockpit_style": "freighter",
		"walkable": true,
		"has_sfoils": false,
		"turret_seats": [
			{"label": "Port Door Gunner", "pos": Vector3(-2.1, 0.2, 0.4), "dir": 1},
		],
		"hull": 280.0,
		"shields": 190.0,
		"speed": 58.0,
		"boost_speed": 96.0,
		"turn_rate": 1.75,
		"laser_damage": 24.0,
		"torpedoes": 6,
		"price": 5900,
		"chase_dist": 18.0,
		"chase_height": 4.8,
		"cockpit_pos": Vector3(0.0, 0.85, -4.0),
	},
	"wildspace_custom": {
		"id": "wildspace_custom",
		"name": "Wild Space Outrigger",
		"class_label": "Walkable Corvette",
		"model_path": "res://assets/models/ships/ship_wildspace_custom.glb",
		"cockpit_style": "freighter",
		"walkable": true,
		"has_sfoils": false,
		"turret_seats": [
			{"label": "Dorsal Pulse Turret", "pos": Vector3(0.0, 1.85, -0.4), "dir": 1},
		],
		"hull": 260.0,
		"shields": 180.0,
		"speed": 60.0,
		"boost_speed": 100.0,
		"turn_rate": 1.95,
		"laser_damage": 26.0,
		"torpedoes": 6,
		"price": 5200,
		"chase_dist": 17.0,
		"chase_height": 4.6,
		"cockpit_pos": Vector3(0.0, 1.25, -2.0),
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
	var vcount: int = int(solved.get("voxel_count", 20))
	var turrets: Array = []
	if bool(solved.get("has_turret_ring", false)) or firepower >= 90.0 or vcount >= 120:
		turrets.append({"label": "Dorsal Custom Turret", "pos": Vector3(0.0, 1.65, 0.0), "dir": 1})
	return {
		"id": "custom:" + bp.blueprint_id,
		"name": bp.name,
		"class_label": "Custom Sculpted",
		"model_path": "",
		"cockpit_style": "fighter",
		"custom_bp_dict": bp_dict.duplicate(true),
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": turrets,
		"hull": clampf(160.0 + float(vcount) * 0.8, 140.0, 420.0),
		"shields": clampf(80.0 + float(solved.get("power_gen", 0)) * 0.8, 60.0, 320.0),
		"speed": clampf(50.0 + thrust * 0.08, 45.0, 92.0),
		"boost_speed": clampf(86.0 + thrust * 0.12, 78.0, 142.0),
		"turn_rate": clampf(2.55 - float(solved.get("mass_kg", 40.0)) * 0.004, 1.4, 2.8),
		"laser_damage": clampf(16.0 + firepower * 0.25, 16.0, 52.0),
		"torpedoes": 4,
		"price": 0,
		"chase_dist": 16.0,
		"chase_height": 4.4,
		"cockpit_pos": Vector3(0.0, 0.95, -0.5),
	}
