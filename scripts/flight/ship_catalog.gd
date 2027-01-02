class_name ShipCatalog
extends RefCounted

# Catalog of 8 iconic Stylized Clone Wars / Original Trilogy starships
# + 3 massive Capital Ships (compound hitboxes, detailed command bridge interior)
# + dynamic wrapper for custom M3 2D-sculpted "ship" blueprints.

const ORDER: PackedStringArray = [
	"tie_ln", "tie_in", "xwing", "delta7", "firespray", "yt1300", "uwing", "wildspace_custom",
	"cr90_corvette", "arquitens_cruiser", "venator_destroyer"
]

const CAPITAL_INTERIOR_STATIONS: Array[Dictionary] = [
	{"id": "pilot",           "pos": Vector3(0.0, 5.2, -36.5),  "prompt": "Take Captain's helm (command ship)",   "radius": 3.0},
	{"id": "turret",          "pos": Vector3(-4.8, 5.2, -13.5), "prompt": "Man Port Turbolaser Console",           "radius": 2.6},
	{"id": "turret",          "pos": Vector3(4.8, 5.2, -13.5),  "prompt": "Man Starboard Turbolaser Console",      "radius": 2.6},
	{"id": "bacta",           "pos": Vector3(-8.8, 5.2, -16.5), "prompt": "Use medical bacta tank",                "radius": 2.6},
	{"id": "sabacc",          "pos": Vector3(-8.6, 5.2, -22.0), "prompt": "Play Officer's Holo-Sabacc",            "radius": 2.8},
	{"id": "wardrobe_cabin",  "pos": Vector3(-9.0, 5.2, -12.2), "prompt": "Armory Wardrobe Mirror",                "radius": 2.6},
	{"id": "bench",           "pos": Vector3(9.2, 5.2, -16.5),  "prompt": "Heavy fabrication workbench",           "radius": 2.8},
	{"id": "slicing_terminal","pos": Vector3(8.8, 5.2, -22.0),  "prompt": "Open Slicing Console",                  "radius": 2.8},
	{"id": "mission_table",   "pos": Vector3(0.0, 5.2, -22.0),  "prompt": "Open Mission Table",                    "radius": 2.9},
	{"id": "hangar_terminal", "pos": Vector3(-9.5, 1.0, 14.0),  "prompt": "Open Hangar Ship Spawner",              "radius": 3.2},
]

# Chairs of the bridge, see CrewSeats
const CAPTAINS_CHAIR := {"pos": Vector3(0.0, 5.78, -36.75), "drop": 0.54}
const TURBOLASER_CHAIRS: Array[Dictionary] = [{"pos": Vector3(-5.7, 5.58, -13.05), "drop": 0.48}, {"pos": Vector3(5.7, 5.58, -13.05), "drop": 0.48}]

const SHIPS: Dictionary = {
	"tie_ln": {
		"id": "tie_ln",
		"no_hyperdrive": true,
		"name": "TIE/ln Fighter",
		"class_label": "Interceptor",
		"model_path": "res://assets/models/ships/ship_tie_ln.glb",
		"cockpit_style": "tie",
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": [],
		"hull": 120.0,
		"shields": 40.0,
		"speed": 168.0,
		"boost_speed": 295.0,
		"turn_rate": 2.35,
		"laser_damage": 18.0,
		"torpedoes": 2,
		"mass_kg": 4200.0,
		"price": 6000,
		"chase_dist": 12.0,
		"chase_height": 3.4,
		"pilot_seat": {"pos": Vector3(0.0, 2.05, 0.1), "drop": 0.35},
		"cockpit_pos": Vector3(0.0, 2.55, -0.25),
	},
	"tie_in": {
		"id": "tie_in",
		"no_hyperdrive": true,
		"name": "TIE/IN Interceptor",
		"class_label": "Interceptor",
		"model_path": "res://assets/models/ships/ship_tie_in.glb",
		"cockpit_style": "tie",
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": [],
		"hull": 135.0,
		"shields": 55.0,
		"speed": 188.0,
		"boost_speed": 330.0,
		"turn_rate": 2.65,
		"laser_damage": 24.0,
		"torpedoes": 4,
		"mass_kg": 4600.0,
		"price": 12000,
		"chase_dist": 13.0,
		"chase_height": 3.4,
		"pilot_seat": {"pos": Vector3(0.0, 1.90, 0.1), "drop": 0.35},
		"cockpit_pos": Vector3(0.0, 2.55, -0.25),
	},
	"xwing": {
		"id": "xwing",
		"droid_socket": Vector3(0.0, 1.9, 1.72),
		"name": "T-65 X-Wing",
		"class_label": "Starfighter",
		"model_path": "res://assets/models/ships/ship_xwing.glb",
		"cockpit_style": "fighter",
		"walkable": false,
		"has_sfoils": true,
		"turret_seats": [],
		"hull": 190.0,
		"shields": 140.0,
		"speed": 162.0,
		"boost_speed": 285.0,
		"turn_rate": 2.15,
		"laser_damage": 26.0,
		"torpedoes": 6,
		"mass_kg": 5800.0,
		"price": 14000,
		"chase_dist": 15.5,
		"chase_height": 4.2,
		"pilot_seat": {"pos": Vector3(0.0, 1.20, 0.0), "drop": 0.30},
		"cockpit_pos": Vector3(0.0, 1.92, -0.15),
	},
	"delta7": {
		"id": "delta7",
		"droid_socket": Vector3(-0.79, 0.82, -0.43),
		"name": "Delta-7 Aethersprite",
		"class_label": "Jedi Starfighter",
		"model_path": "res://assets/models/ships/ship_delta7.glb",
		"cockpit_style": "fighter",
		"walkable": false,
		"has_sfoils": false,
		"turret_seats": [],
		"hull": 140.0,
		"shields": 110.0,
		"speed": 196.0,
		"boost_speed": 345.0,
		"turn_rate": 2.85,
		"laser_damage": 22.0,
		"torpedoes": 4,
		"mass_kg": 3900.0,
		"price": 16000,
		"chase_dist": 13.0,
		"chase_height": 3.2,
		"pilot_seat": {"pos": Vector3(0.0, 0.355, 1.48), "drop": -0.085},
		"cockpit_pos": Vector3(0.0, 1.04, 1.15),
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
			{"label": "Dorsal Tail Turret", "pos": Vector3(0.0, 9.25, 0.4), "dir": 1},
		],
		"cabin_bounds": {
			"min": Vector3(-2.3, 0.24, -2.5),
			"max": Vector3(2.3, 2.55, 2.85),
			"exit_local": Vector3(0.0, 0.48, -0.6),
			"floor_size": Vector3(5.2, 0.45, 6.2),
			"floor_pos": Vector3(0.0, 0.02, 0.2),
		},
		"interior_stations": [
			{"id": "pilot",           "pos": Vector3(0.0, 0.8, -1.9), "prompt": "Take pilot seat",            "radius": 2.1},
			{"id": "turret",          "pos": Vector3(0.0, 0.8, 0.6),  "prompt": "Enter Dorsal Tail Turret",   "radius": 1.9},
			{"id": "bench",           "pos": Vector3(-1.8, 0.8, 0.5), "prompt": "Bounty weapon workbench",    "radius": 2.0},
			{"id": "slicing_terminal","pos": Vector3(1.6, 0.8, 0.6),  "prompt": "Open Slicing Console",       "radius": 2.0},
			{"id": "mission_table",   "pos": Vector3(-1.4, 0.8, -1.2),"prompt": "Open Mission Table",         "radius": 2.0},
		],
		"hull": 340.0,
		"shields": 240.0,
		"speed": 136.0,
		"boost_speed": 245.0,
		"turn_rate": 1.75,
		"laser_damage": 32.0,
		"torpedoes": 8,
		"mass_kg": 14500.0,
		"price": 25000,
		"chase_dist": 29.0,
		"chase_height": 10.0,
		"pilot_seat": {"pos": Vector3(0.0, 4.70, -2.3), "drop": 0.50, "chair": true},
		"passenger_seats": [{"pos": Vector3(1.1, 0.67, -1.35), "drop": 0.43, "chair": true}],
		"cockpit_pos": Vector3(0.0, 5.45, -3.25),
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
			{"label": "Dorsal Quad Turret", "pos": Vector3(0.0, 5.55, -0.4), "dir": 1},
			{"label": "Aft Dorsal Turret", "pos": Vector3(0.0, 5.45, 2.2), "dir": 1},
		],
		"cabin_bounds": {
			"min": Vector3(-3.45, 0.24, -5.1),
			"max": Vector3(3.45, 2.2, 5.1),
			"exit_local": Vector3(0.0, 0.48, -2.35),
			"floor_size": Vector3(7.8, 0.50, 11.2),
			"floor_pos": Vector3(0.0, -0.03, 0.0),
		},
		"interior_stations": [
			{"id": "pilot",           "pos": Vector3(0.0, 0.8, -4.3),    "prompt": "Take pilot seat",                 "radius": 2.3},
			{"id": "turret",          "pos": Vector3(0.0, 0.8, 0.0),     "prompt": "Enter Dorsal Quad Turret",        "radius": 2.0},
			{"id": "bacta",           "pos": Vector3(2.68, 1.0, -2.35),  "prompt": "Use bacta healing pod",           "radius": 2.1},
			{"id": "bench",           "pos": Vector3(-2.92, 0.8, 2.05),  "prompt": "Onboard fabrication workbench",   "radius": 2.1},
			{"id": "slicing_terminal","pos": Vector3(2.65, 0.8, 1.85),   "prompt": "Open Slicing Console",            "radius": 2.2},
			{"id": "mission_table",   "pos": Vector3(2.2, 0.8, -0.3),    "prompt": "Open Mission Table",              "radius": 2.1},
			{"id": "sabacc",          "pos": Vector3(-1.50, 0.8, -1.05), "prompt": "Play Holo-Sabacc",                "radius": 2.2},
			{"id": "wardrobe_cabin",  "pos": Vector3(-3.24, 0.8, 3.55),  "prompt": "Crew Quarters Wardrobe",          "radius": 2.2},
		],
		"hull": 360.0,
		"shields": 260.0,
		"speed": 128.0,
		"boost_speed": 230.0,
		"turn_rate": 1.55,
		"laser_damage": 28.0,
		"torpedoes": 8,
		"mass_kg": 18500.0,
		"price": 32000,
		"chase_dist": 27.0,
		"chase_height": 8.0,
		"pilot_seat": {"pos": Vector3(-0.92, 0.67, -3.92), "drop": 0.45},
		"passenger_seats": [
			{"pos": Vector3(0.92, 0.67, -3.92), "drop": 0.45},
			{"pos": Vector3(-1.57, 0.66, -2.84), "yaw": 173.0, "drop": 0.43},
			{"pos": Vector3(-2.52, 0.66, -2.64), "yaw": -149.0, "drop": 0.43},
			{"pos": Vector3(-3.15, 0.66, -1.89), "yaw": -111.0, "drop": 0.43},
		],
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
			{"label": "Dorsal Gunner Turret", "pos": Vector3(0.0, 3.85, -0.2), "dir": 1},
		],
		"cabin_bounds": {
			"min": Vector3(-1.8, 0.24, -2.9),
			"max": Vector3(1.8, 2.45, 3.1),
			"exit_local": Vector3(0.0, 0.48, -0.8),
			"floor_size": Vector3(4.2, 0.45, 7.0),
			"floor_pos": Vector3(0.0, 0.02, 0.1),
		},
		"interior_stations": [
			{"id": "pilot",           "pos": Vector3(0.0, 0.8, -2.3), "prompt": "Take pilot seat",            "radius": 2.0},
			{"id": "turret",          "pos": Vector3(0.0, 0.8, 0.4),  "prompt": "Enter Dorsal Gunner Turret", "radius": 1.9},
			{"id": "slicing_terminal","pos": Vector3(1.2, 0.8, 1.4),  "prompt": "Open Slicing Console",       "radius": 1.9},
			{"id": "mission_table",   "pos": Vector3(-1.3, 0.8, 1.4), "prompt": "Open Mission Table",         "radius": 1.9},
		],
		"hull": 310.0,
		"shields": 210.0,
		"speed": 142.0,
		"boost_speed": 255.0,
		"turn_rate": 1.72,
		"laser_damage": 26.0,
		"torpedoes": 6,
		"mass_kg": 12800.0,
		"price": 20000,
		"chase_dist": 29.0,
		"chase_height": 8.0,
		"pilot_seat": {"pos": Vector3(0.0, 1.38, -5.5), "drop": 0.45, "chair": true},
		"passenger_seats": [
			{"pos": Vector3(1.68, 0.75, 0.38), "yaw": 90.0, "drop": 0.51},
			{"pos": Vector3(1.68, 0.75, -0.23), "yaw": 90.0, "drop": 0.51},
			{"pos": Vector3(1.68, 0.75, -0.84), "yaw": 90.0, "drop": 0.51},
			{"pos": Vector3(1.68, 0.75, -1.46), "yaw": 90.0, "drop": 0.51},
			{"pos": Vector3(-1.68, 0.75, 0.38), "yaw": -90.0, "drop": 0.51},
			{"pos": Vector3(-1.68, 0.75, -0.23), "yaw": -90.0, "drop": 0.51},
			{"pos": Vector3(-1.68, 0.75, -0.84), "yaw": -90.0, "drop": 0.51},
			{"pos": Vector3(-1.68, 0.75, -1.46), "yaw": -90.0, "drop": 0.51},
		],
		"cockpit_pos": Vector3(0.0, 1.88, -6.2),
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
			{"label": "Dorsal Pulse Turret", "pos": Vector3(0.0, 4.55, 0.4), "dir": 1},
		],
		"cabin_bounds": {
			"min": Vector3(-2.0, 0.24, -2.9),
			"max": Vector3(2.0, 2.55, 2.9),
			"exit_local": Vector3(0.0, 0.48, -0.8),
			"floor_size": Vector3(4.6, 0.45, 6.7),
			"floor_pos": Vector3(0.0, 0.02, 0.05),
		},
		"interior_stations": [
			{"id": "pilot",           "pos": Vector3(0.0, 0.8, -2.2), "prompt": "Take pilot seat",            "radius": 2.0},
			{"id": "turret",          "pos": Vector3(0.0, 0.8, 0.2),  "prompt": "Enter Dorsal Pulse Turret",  "radius": 1.9},
			{"id": "bench",           "pos": Vector3(1.5, 0.8, 0.8),  "prompt": "Corvette workbench",         "radius": 2.0},
			{"id": "slicing_terminal","pos": Vector3(-1.4, 0.8, 0.9), "prompt": "Open Slicing Console",       "radius": 2.0},
			{"id": "mission_table",   "pos": Vector3(-1.6, 0.8, -1.2),"prompt": "Open Mission Table",         "radius": 2.0},
		],
		"hull": 290.0,
		"shields": 200.0,
		"speed": 148.0,
		"boost_speed": 265.0,
		"turn_rate": 1.88,
		"laser_damage": 28.0,
		"torpedoes": 6,
		"mass_kg": 13600.0,
		"price": 10500,
		"chase_dist": 28.0,
		"chase_height": 8.0,
		"pilot_seat": {"pos": Vector3(0.0, 2.18, -4.1), "drop": 0.45, "chair": true},
		"cockpit_pos": Vector3(0.0, 2.95, -4.1),
	},
	"cr90_corvette": {
		"id": "cr90_corvette",
		"name": "CR90 Blockade Runner",
		"class_label": "Capital Corvette (96m)",
		"model_path": "res://assets/models/ships/ship_cr90_corvette.glb",
		"cockpit_style": "capital_bridge",
		"capital_class": true,
		"spawn_mode": "capital_ground",
		"ship_length": 96.0,
		"outer_col_radius": 18.0,
		"walkable": true,
		"has_sfoils": false,
		"mass_kg": 420000.0,
		"hangar_door": Vector3(9.2, 9.7, 27.45),  # half width and top of the opening, where its frame begins
		"hangar_bay": {
			"pad_local": Vector3(0.0, 0.38, 14.0),
			"bounds_min": Vector3(-11.4, 0.35, 1.0),
			"bounds_max": Vector3(11.4, 10.6, 27.0),
			"portal_exit_dir": Vector3(0.0, 0.0, 1.0),
		},
		"capital_compounds": [
			{"size": Vector3(25.2, 0.50, 30.0), "pos": Vector3(0.0, 0.10, 14.0)}, # Hangar bay floor
			{"size": Vector3(6.4, 0.45, 11.2), "pos": Vector3(0.0, 2.52, -5.0), "rot_deg": Vector3(25.4, 0, 0)}, # Grand central ramp
			{"size": Vector3(23.0, 0.60, 31.0), "pos": Vector3(0.0, 4.80, -25.0)}, # Upper ops & bridge floor
			{"size": Vector3(2.4, 11.5, 28.0), "pos": Vector3(-13.3, 5.75, 14.0)}, # Port hangar wall
			{"size": Vector3(2.4, 11.5, 28.0), "pos": Vector3(13.3, 5.75, 14.0)}, # Starboard hangar wall
			{"size": Vector3(25.2, 1.6, 29.0), "pos": Vector3(0.0, 12.4, 14.0)}, # Hangar ceiling
			{"size": Vector3(23.0, 1.2, 31.0), "pos": Vector3(0.0, 11.7, -25.0)}, # Upper bridge roof
			{"size": Vector3(2.6, 7.6, 41.0), "pos": Vector3(-12.6, 7.4, -20.5)}, # Port bridge wall
			{"size": Vector3(2.6, 7.6, 41.0), "pos": Vector3(12.6, 7.4, -20.5)}, # Starboard bridge wall
			{"size": Vector3(41.0, 5.6, 9.0), "pos": Vector3(0.0, 3.3, -46.0)}, # Hammerhead jaw below the bridge window
			{"size": Vector3(36.0, 2.8, 20.0), "pos": Vector3(0.0, 12.0, -32.0)}, # Hammerhead roof
			{"size": Vector3(7.0, 10.0, 17.0), "pos": Vector3(-17.4, 6.4, -34.0)}, # Port hammerhead
			{"size": Vector3(7.0, 10.0, 17.0), "pos": Vector3(17.4, 6.4, -34.0)}, # Starboard hammerhead
			{"size": Vector3(11.0, 13.0, 22.0), "pos": Vector3(-15.6, 6.6, 36.0)}, # Port drive block
			{"size": Vector3(11.0, 13.0, 22.0), "pos": Vector3(15.6, 6.6, 36.0)}, # Starboard drive block
			{"size": Vector3(30.0, 7.0, 22.0), "pos": Vector3(0.0, 16.5, 36.0)}, # Upper drive block
		],
		"cabin_bounds": {
			"min": Vector3(-11.4, 0.35, -39.2),
			"max": Vector3(11.4, 10.6, 27.2),
			"exit_local": Vector3(0.0, 5.15, -33.2),
			"floor_size": Vector3(24.0, 0.5, 28.0),
			"floor_pos": Vector3(0.0, 0.10, 14.0),
		},
		"interior_stations": CAPITAL_INTERIOR_STATIONS,
		"turret_seats": [
			{"label": "Dorsal Dual Turbolaser", "pos": Vector3(0.0, 17.55, -14.0), "dir": 1},
			{"label": "Aft Defense Battery", "pos": Vector3(0.0, 17.45, 6.0), "dir": 1},
			{"label": "Forward Prow Turbolaser", "pos": Vector3(0.0, 17.45, -36.0), "dir": 1},
		],
		"hull": 1400.0,
		"shields": 1000.0,
		"speed": 115.0,
		"boost_speed": 185.0,
		"turn_rate": 0.95,
		"laser_damage": 55.0,
		"torpedoes": 16,
		"price": 65000,
		"mission_only": true,
		"chase_dist": 118.0,
		"chase_height": 36.0,
		"pilot_seat": CAPTAINS_CHAIR,
		"gunner_seats": TURBOLASER_CHAIRS,
		"cockpit_pos": Vector3(0.0, 14.8, -43.0),
		"moor_pos": Vector3(175.0, 0.0, 48.0),
	},
	"arquitens_cruiser": {
		"id": "arquitens_cruiser",
		"name": "Arquitens Light Cruiser",
		"class_label": "Capital Cruiser (128m)",
		"model_path": "res://assets/models/ships/ship_arquitens_cruiser.glb",
		"cockpit_style": "capital_bridge",
		"capital_class": true,
		"spawn_mode": "capital_ground",
		"ship_length": 128.0,
		"outer_col_radius": 22.0,
		"walkable": true,
		"has_sfoils": false,
		"mass_kg": 1850000.0,
		"hangar_door": Vector3(10.2, 10.2, 31.45),  # half width and top of the opening, where its frame begins
		"hangar_bay": {
			"pad_local": Vector3(0.0, 0.38, 16.0),
			"bounds_min": Vector3(-12.4, 0.35, 1.0),
			"bounds_max": Vector3(12.4, 11.2, 31.0),
			"portal_exit_dir": Vector3(0.0, 0.0, 1.0),
		},
		"capital_compounds": [
			{"size": Vector3(27.2, 0.50, 34.0), "pos": Vector3(0.0, 0.10, 16.0)}, # Hangar bay floor
			{"size": Vector3(6.4, 0.45, 11.2), "pos": Vector3(0.0, 2.52, -5.0), "rot_deg": Vector3(25.4, 0, 0)}, # Grand central ramp
			{"size": Vector3(23.0, 0.60, 31.0), "pos": Vector3(0.0, 4.80, -25.0)}, # Upper ops & bridge floor
			{"size": Vector3(2.4, 12.0, 32.0), "pos": Vector3(-14.3, 6.00, 16.0)}, # Port hangar wall
			{"size": Vector3(2.4, 12.0, 32.0), "pos": Vector3(14.3, 6.00, 16.0)}, # Starboard hangar wall
			{"size": Vector3(27.2, 1.6, 33.0), "pos": Vector3(0.0, 12.9, 16.0)}, # Hangar ceiling
			{"size": Vector3(23.0, 1.2, 31.0), "pos": Vector3(0.0, 11.7, -25.0)}, # Upper bridge roof
			{"size": Vector3(2.6, 7.6, 41.0), "pos": Vector3(-12.6, 7.4, -20.5)}, # Port bridge wall
			{"size": Vector3(2.6, 7.6, 41.0), "pos": Vector3(12.6, 7.4, -20.5)}, # Starboard bridge wall
			{"size": Vector3(15.0, 11.5, 82.0), "pos": Vector3(-22.5, 6.4, -2.0)}, # Port flank
			{"size": Vector3(15.0, 11.5, 82.0), "pos": Vector3(22.5, 6.4, -2.0)}, # Starboard flank
			{"size": Vector3(9.0, 6.4, 32.0), "pos": Vector3(-18.2, 5.2, -59.0)}, # Port bow fork
			{"size": Vector3(9.0, 6.4, 32.0), "pos": Vector3(18.2, 5.2, -59.0)}, # Starboard bow fork
			{"size": Vector3(26.0, 5.2, 14.0), "pos": Vector3(0.0, 3.2, -49.0)}, # Chin below the bridge window
			{"size": Vector3(20.0, 3.0, 60.0), "pos": Vector3(0.0, 15.2, 2.0)}, # Dorsal deck
			{"size": Vector3(16.0, 6.4, 19.0), "pos": Vector3(0.0, 19.6, -10.5)}, # Command tower
		],
		"cabin_bounds": {
			"min": Vector3(-12.2, 0.35, -39.2),
			"max": Vector3(12.2, 11.0, 31.0),
			"exit_local": Vector3(0.0, 5.15, -33.2),
			"floor_size": Vector3(26.0, 0.5, 32.0),
			"floor_pos": Vector3(0.0, 0.10, 16.0),
		},
		"interior_stations": CAPITAL_INTERIOR_STATIONS,
		"turret_seats": [
			{"label": "Port Forward Battery", "pos": Vector3(-21.0, 15.40, -12.0), "dir": 1},
			{"label": "Starboard Forward Battery", "pos": Vector3(21.0, 15.40, -12.0), "dir": 1},
			{"label": "Dorsal Spine Turbolaser", "pos": Vector3(0.0, 24.60, -11.0), "dir": 1},
		],
		"hull": 2600.0,
		"shields": 1900.0,
		"speed": 98.0,
		"boost_speed": 160.0,
		"turn_rate": 0.72,
		"laser_damage": 85.0,
		"torpedoes": 24,
		"price": 140000,
		"mission_only": true,
		"chase_dist": 168.0,
		"chase_height": 50.0,
		"pilot_seat": CAPTAINS_CHAIR,
		"gunner_seats": TURBOLASER_CHAIRS,
		"cockpit_pos": Vector3(0.0, 21.8, -23.0),
		"moor_pos": Vector3(175.0, 0.0, 48.0),
	},
	"venator_destroyer": {
		"id": "venator_destroyer",
		"name": "Venator Star Destroyer",
		"class_label": "Capital Destroyer (185m)",
		"model_path": "res://assets/models/ships/ship_venator_destroyer.glb",
		"cockpit_style": "capital_bridge",
		"capital_class": true,
		"spawn_mode": "capital_ground",
		"ship_length": 185.0,
		"outer_col_radius": 32.0,
		"walkable": true,
		"has_sfoils": false,
		"mass_kg": 12000000.0,
		"hangar_door": Vector3(13.2, 11.2, 37.45),  # half width and top of the opening, where its frame begins
		"hangar_bay": {
			"pad_local": Vector3(0.0, 0.38, 19.0),
			"bounds_min": Vector3(-15.2, 0.35, 1.0),
			"bounds_max": Vector3(15.2, 12.0, 37.0),
			"portal_exit_dir": Vector3(0.0, 0.0, 1.0),
		},
		"capital_compounds": [
			{"size": Vector3(33.2, 0.50, 40.0), "pos": Vector3(0.0, 0.10, 19.0)}, # Hangar bay floor
			{"size": Vector3(6.4, 0.45, 11.2), "pos": Vector3(0.0, 2.52, -5.0), "rot_deg": Vector3(25.4, 0, 0)}, # Grand central ramp
			{"size": Vector3(23.0, 0.60, 31.0), "pos": Vector3(0.0, 4.80, -25.0)}, # Upper ops & bridge floor
			{"size": Vector3(2.4, 13.0, 38.0), "pos": Vector3(-17.3, 6.50, 19.0)}, # Port hangar wall
			{"size": Vector3(2.4, 13.0, 38.0), "pos": Vector3(17.3, 6.50, 19.0)}, # Starboard hangar wall
			{"size": Vector3(33.2, 1.6, 39.0), "pos": Vector3(0.0, 13.9, 19.0)}, # Hangar ceiling
			{"size": Vector3(23.0, 1.2, 31.0), "pos": Vector3(0.0, 11.7, -25.0)}, # Upper bridge roof
			{"size": Vector3(2.6, 7.6, 41.0), "pos": Vector3(-12.6, 7.4, -20.5)}, # Port bridge wall
			{"size": Vector3(2.6, 7.6, 41.0), "pos": Vector3(12.6, 7.4, -20.5)}, # Starboard bridge wall
			{"size": Vector3(26.0, 8.0, 76.0), "pos": Vector3(-30.0, 4.2, 6.0)}, # Port dagger wing
			{"size": Vector3(26.0, 8.0, 76.0), "pos": Vector3(30.0, 4.2, 6.0)}, # Starboard dagger wing
			{"size": Vector3(40.0, 6.0, 24.0), "pos": Vector3(0.0, 3.0, -53.0)}, # Bow deck, aft part
			{"size": Vector3(20.0, 4.6, 38.0), "pos": Vector3(0.0, 2.8, -83.0)}, # Bow
			{"size": Vector3(52.0, 6.0, 40.0), "pos": Vector3(0.0, 16.6, 22.0)}, # Upper terrace
			{"size": Vector3(28.0, 4.0, 24.0), "pos": Vector3(0.0, 20.8, 28.0)}, # Command block
			{"size": Vector3(10.0, 12.4, 16.0), "pos": Vector3(-10.5, 28.2, 28.0)}, # Port bridge tower
			{"size": Vector3(10.0, 12.4, 16.0), "pos": Vector3(10.5, 28.2, 28.0)}, # Starboard bridge tower
		],
		"cabin_bounds": {
			"min": Vector3(-15.0, 0.35, -39.2),
			"max": Vector3(15.0, 11.8, 37.0),
			"exit_local": Vector3(0.0, 5.15, -33.2),
			"floor_size": Vector3(32.0, 0.5, 38.0),
			"floor_pos": Vector3(0.0, 0.10, 19.0),
		},
		"interior_stations": CAPITAL_INTERIOR_STATIONS,
		"turret_seats": [
			{"label": "Port Deck Turbolaser I", "pos": Vector3(-16.0, 18.20, 0.0), "dir": 1},
			{"label": "Starboard Deck Turbolaser I", "pos": Vector3(16.0, 18.20, 0.0), "dir": 1},
			{"label": "Dorsal Heavy Battery", "pos": Vector3(0.0, 17.90, -16.0), "dir": 1},
		],
		"hull": 5600.0,
		"shields": 4400.0,
		"speed": 84.0,
		"boost_speed": 140.0,
		"turn_rate": 0.52,
		"laser_damage": 135.0,
		"torpedoes": 36,
		"price": 320000,
		"mission_only": true,
		"chase_dist": 255.0,
		"chase_height": 80.0,
		"pilot_seat": CAPTAINS_CHAIR,
		"gunner_seats": TURBOLASER_CHAIRS,
		"cockpit_pos": Vector3(0.0, 32.8, 18.0),
		"moor_pos": Vector3(175.0, 0.0, 48.0),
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
		"speed": clampf(120.0 + thrust * 0.32, 115.0, 205.0),
		"boost_speed": clampf((120.0 + thrust * 0.32) * 1.75, 200.0, 358.0),
		"turn_rate": clampf(2.55 - float(solved.get("mass_kg", 40.0)) * 0.004, 1.4, 2.8),
		"laser_damage": clampf(16.0 + firepower * 0.25, 16.0, 52.0),
		"torpedoes": 4,
		"mass_kg": clampf(3500.0 + float(vcount) * 28.0, 3500.0, 16000.0),
		"price": 0,
		"chase_dist": 16.0,
		"chase_height": 4.4,
		"cockpit_pos": Vector3(0.0, 0.95, -0.5),
	}
