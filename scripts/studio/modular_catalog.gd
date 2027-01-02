class_name ModularCatalog
extends RefCounted

# Unified 3D Modular Outfitter catalog for all 6 categories:
#   weapon, ship, vehicle, armor, helmet, droid
# Each unlockable base template exposes 3D hardpoints with socket positions,
# snap approach normals, and upgradeable 3D part options with live stat & ability diffs.

const CATEGORY_ORDER: PackedStringArray = ["weapon", "grenade", "ship", "vehicle", "armor", "helmet", "special"]
const CATEGORY_LABELS: Dictionary = {
	"weapon": "Weapon",
	"grenade": "Grenade",
	"ship": "Ship",
	"vehicle": "Vehicle",
	"armor": "Armor",
	"helmet": "Helmet",
	"special": "Special",
}

# The same on every helmet, see canyon_gas.gd for what it does
const BREATHING_FILTER := {"slot": "filter", "label": "Breathing filter", "pos": Vector3(0.0, -0.135, -0.15), "normal": Vector3(0, 0, -1), "options": [
	{"id": "none", "label": "No filter", "req_level": 1, "style": "none", "cost": {}, "chip": ""},
	{"id": "gas_filter", "label": "Miner's gas filter", "req_level": 8, "style": "gas_filter", "cost": {"durasteel": 8, "circuits": 6, "tibanna": 4}, "chip": "gas_filter"},
]}

const TEMPLATES: Dictionary = {
	"weapon": [
		{
			"id": "dl44_pistol",
			"name": "DL-44 Heavy Blaster",
			"req_level": 1,
			"kind": "blaster",
			"base_dps": 28.0,
			"base_crit": 0.06,
			"base_bolt_speed": 44.0,
			"base_cost": {"durasteel": 4, "circuits": 2},
			"hardpoints": [
				{"slot": "optic", "label": "Optic", "pos": Vector3(0.0, 0.068, -0.07), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Iron sights", "req_level": 1, "style": "none", "cost": {}, "crit": 0.0, "dps": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "holo_sight", "label": "Holo reflex sight", "req_level": 4, "style": "holo_sight", "cost": {"circuits": 1}, "crit": 0.10, "dps": 2.0, "bolt_speed_bonus": 8.0},
					{"id": "long_scope", "label": "Long-range scope", "req_level": 9, "style": "scope", "cost": {"circuits": 2, "durasteel": 1}, "crit": 0.22, "dps": 6.0, "bolt_speed_bonus": 16.0},
				]},
				{"slot": "barrel", "label": "Barrel", "pos": Vector3(0.0, 0.034, -0.33), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Standard muzzle", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "crit": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "ext_barrel", "label": "Precision barrel", "req_level": 6, "style": "barrel_ext", "cost": {"durasteel": 2}, "dps": 9.0, "crit": 0.06, "bolt_speed_bonus": 32.0},
					{"id": "plasma_stab", "label": "Plasma stabilizer", "req_level": 14, "style": "plasma_tip", "cost": {"tibanna": 2, "circuits": 1}, "dps": 16.0, "crit": 0.08, "bolt_speed_bonus": 22.0},
					{"id": "hyper_rail", "label": "Hyper-velocity rail", "req_level": 11, "style": "plasma_tip", "cost": {"circuits": 2, "tibanna": 2}, "dps": 12.0, "crit": 0.10, "bolt_speed_bonus": 52.0, "mod": "hyper_velocity"},
				]},
				{"slot": "core", "label": "Power core", "pos": Vector3(0.030, 0.026, -0.06), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "Standard cell", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "mod": ""},
					{"id": "stun_cap", "label": "Stun capacitor", "req_level": 6, "style": "core_blue", "cost": {"circuits": 2, "tibanna": 1}, "dps": 4.0, "mod": "stun"},
					{"id": "overcharge", "label": "Overcharge module", "req_level": 14, "style": "core_amber", "cost": {"circuits": 2, "tibanna": 2}, "dps": 14.0, "mod": "overcharge"},
				]},
			],
		},
		{
			"id": "e11s_carbine",
			"name": "E-11S Frontier Carbine",
			"req_level": 6,
			"kind": "blaster",
			"base_dps": 36.0,
			"base_crit": 0.10,
			"base_bolt_speed": 82.0,
			"base_cost": {"durasteel": 6, "circuits": 3, "tibanna": 1},
			"hardpoints": [
				{"slot": "optic", "label": "Optic", "pos": Vector3(0.0, 0.072, -0.11), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Rail mount", "req_level": 1, "style": "none", "cost": {}, "crit": 0.0, "dps": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "holo_sight", "label": "Holo reflex sight", "req_level": 4, "style": "holo_sight", "cost": {"circuits": 1}, "crit": 0.10, "dps": 2.0, "bolt_speed_bonus": 10.0},
					{"id": "long_scope", "label": "Long-range scope", "req_level": 9, "style": "scope", "cost": {"circuits": 2, "durasteel": 1}, "crit": 0.24, "dps": 8.0, "bolt_speed_bonus": 20.0},
				]},
				{"slot": "barrel", "label": "Barrel", "pos": Vector3(0.0, 0.036, -0.49), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Carbine shroud", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "crit": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "ext_barrel", "label": "Heavy sniper barrel", "req_level": 9, "style": "barrel_ext", "cost": {"durasteel": 2}, "dps": 14.0, "crit": 0.08, "bolt_speed_bonus": 38.0},
					{"id": "hyper_rail", "label": "Hyper-velocity rail", "req_level": 11, "style": "plasma_tip", "cost": {"circuits": 2, "tibanna": 2}, "dps": 12.0, "crit": 0.12, "bolt_speed_bonus": 52.0, "mod": "hyper_velocity"},
				]},
				{"slot": "core", "label": "Core", "pos": Vector3(0.032, 0.028, -0.09), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "Standard gas cell", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "mod": ""},
					{"id": "overcharge", "label": "Overcharge module", "req_level": 14, "style": "core_amber", "cost": {"circuits": 2, "tibanna": 2}, "dps": 16.0, "mod": "overcharge"},
				]},
			],
		},
		{
			"id": "dlt19x_sniper",
			"name": "DLT-19X Long-Range Rifle",
			"req_level": 11,
			"kind": "blaster",
			"base_dps": 46.0,
			"base_crit": 0.20,
			"base_bolt_speed": 138.0,
			"base_cost": {"durasteel": 7, "circuits": 4, "tibanna": 2},
			"hardpoints": [
				{"slot": "optic", "label": "Optic", "pos": Vector3(0.0, 0.075, -0.14), "normal": Vector3(0, 1, 0), "options": [
					{"id": "long_scope", "label": "Long-range scope", "req_level": 1, "style": "scope", "cost": {}, "crit": 0.12, "dps": 4.0, "bolt_speed_bonus": 16.0},
					{"id": "holo_sight", "label": "Holo reflex sight", "req_level": 4, "style": "holo_sight", "cost": {"circuits": 1}, "crit": 0.06, "dps": 2.0, "bolt_speed_bonus": 0.0},
				]},
				{"slot": "barrel", "label": "Barrel", "pos": Vector3(0.0, 0.036, -0.62), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Long sniper barrel", "req_level": 1, "style": "barrel_ext", "cost": {}, "dps": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "hyper_rail", "label": "Hyper-velocity rail", "req_level": 11, "style": "plasma_tip", "cost": {"circuits": 2, "tibanna": 2}, "dps": 18.0, "crit": 0.12, "bolt_speed_bonus": 52.0, "mod": "hyper_velocity"},
				]},
				{"slot": "core", "label": "Power core", "pos": Vector3(0.032, 0.028, -0.10), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "High-draw cell", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "mod": ""},
					{"id": "overcharge", "label": "Overcharge module", "req_level": 14, "style": "core_amber", "cost": {"circuits": 2, "tibanna": 2}, "dps": 20.0, "mod": "overcharge"},
				]},
			],
		},
		{
			"id": "z6_repeater",
			"name": "Z-6 Rotary Blaster",
			"req_level": 16,
			"kind": "blaster",
			"base_dps": 54.0,
			"base_crit": 0.04,
			"base_bolt_speed": 92.0,
			# Seconds between shots at full spin, share of a normal shot's damage, seconds to spin up,
			# seconds of fire until it overheats, spread in degrees from the hip
			"repeater": {"interval": 0.065, "shot": 0.42, "spin_up": 0.55, "heat_sec": 6.0, "spread": 1.9},
			"base_cost": {"durasteel": 14, "circuits": 8, "tibanna": 6, "beskar": 2},
			"hardpoints": [
				{"slot": "optic", "label": "Optic", "pos": Vector3(0.0, 0.114, -0.02), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Open sights", "req_level": 1, "style": "none", "cost": {}, "crit": 0.0, "dps": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "holo_sight", "label": "Holo reflex sight", "req_level": 4, "style": "holo_sight", "cost": {"circuits": 1}, "crit": 0.04, "dps": 2.0, "bolt_speed_bonus": 6.0},
				]},
				{"slot": "barrel", "label": "Barrels", "pos": Vector3(0.0, 0.056, -0.74), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Six open barrels", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "crit": 0.0, "bolt_speed_bonus": 0.0},
					{"id": "cryo_collar", "label": "Cryo collar (overheats later)", "req_level": 18, "style": "cryo_collar", "cost": {"circuits": 3, "tibanna": 3}, "dps": 2.0, "crit": 0.0, "bolt_speed_bonus": 0.0, "heat_mult": 0.65},
				]},
				{"slot": "core", "label": "Power core", "pos": Vector3(0.046, 0.030, 0.045), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "Standard gas cylinder", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0, "mod": ""},
					{"id": "overcharge", "label": "Overcharge module", "req_level": 20, "style": "core_amber", "cost": {"circuits": 4, "tibanna": 5}, "dps": 8.0, "mod": "overcharge"},
				]},
			],
		},
		{
			"id": "exile_saber",
			"name": "Exile Lightsaber Hilt",
			"req_level": 1, # gated by its schematic (lightsaber mission or holocron), not by level
			"kind": "lightsaber",
			"base_dps": 44.0,
			"base_crit": 0.12,
			"base_cost": {"durasteel": 4, "kyber": 1, "circuits": 2},
			"hardpoints": [
				{"slot": "emitter", "label": "Emitter", "pos": Vector3(0.0, 0.155, 0.0), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Standard shroud", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "crossguard", "label": "Crossguard vents", "req_level": 16, "style": "crossguard", "cost": {"beskar": 1, "tibanna": 1}, "dps": 14.0},
					{"id": "plasma_stab", "label": "Focused emitter", "req_level": 11, "style": "plasma_tip", "cost": {"circuits": 2}, "dps": 8.0},
				]},
				{"slot": "core", "label": "Kyber matrix", "pos": Vector3(0.0, 0.028, 0.032), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Balanced kyber", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "overcharge", "label": "Unstable crystal", "req_level": 19, "style": "core_amber_upright", "cost": {"kyber": 1}, "dps": 18.0, "mod": "overcharge"},
				]},
			],
		},
	],
	"special": [
		{
			"id": "grappling_hook",
			"name": "Grappling Hook",
			"req_level": 1,
			"kind": "grapple",
			"base_reach": 32.0,
			"base_cost": {"durasteel": 3, "circuits": 2},
			"hardpoints": [
				{"slot": "winch", "label": "Cable winch", "pos": Vector3(0.0, 0.02, -0.15), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Standard cable", "req_level": 1, "style": "grapple_head_claw", "cost": {}, "reach_bonus": 0.0, "desc": "Standard 32m grappling cable"},
					{"id": "high_tensile", "label": "High-tensile spool", "req_level": 4, "style": "grapple_head_tensile", "cost": {"durasteel": 2, "circuits": 1}, "reach_bonus": 14.0, "desc": "Longer reinforced cable for higher ledges"},
					{"id": "mag_harpoon", "label": "Magnetic harpoon", "req_level": 9, "style": "grapple_head_mag", "cost": {"beskar": 1, "circuits": 2}, "reach_bonus": 28.0, "desc": "Heavy mag-tipped hook with extended reach"},
				]},
				{"slot": "reel", "label": "Reel drive", "pos": Vector3(0.036, 0.0, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "Manual reel", "req_level": 1, "style": "grapple_reel_std", "cost": {}, "cooldown_mult": 1.0, "desc": "Standard reel recovery speed"},
					{"id": "quick_reel", "label": "Quick-release reel", "req_level": 6, "style": "grapple_reel_quick", "cost": {"circuits": 2}, "cooldown_mult": 0.65, "desc": "Faster cooldown between grapple launches"},
					{"id": "turbo_winch", "label": "Turbo winch", "req_level": 11, "style": "grapple_reel_turbo", "cost": {"circuits": 2, "tibanna": 1}, "cooldown_mult": 0.45, "desc": "Rapid motorized rewind for fast traversal"},
				]},
			],
		},
	],
	"grenade": [
		{
			"id": "thermal_detonator",
			"name": "Thermal Detonator",
			"req_level": 1,
			"kind": "thermal",
			"base_dps": 76.0,
			"base_radius": 8.5,
			"base_fuse": 1.8,
			"base_cost": {"durasteel": 2, "tibanna": 1},
			"hardpoints": [
				{"slot": "payload", "label": "Payload core", "pos": Vector3(0.0, 0.14, 0.0), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Baradium charge", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "high_yield", "label": "High-yield plasma", "req_level": 6, "style": "core_amber", "cost": {"tibanna": 2}, "dps": 34.0, "radius_bonus": 2.5},
				]},
				{"slot": "fuse", "label": "Trigger fuse", "pos": Vector3(0.14, 0.0, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "timed", "label": "Timed (1.8s)", "req_level": 1, "style": "none", "cost": {}, "impact_fuse": false},
					{"id": "impact", "label": "Impact trigger", "req_level": 4, "style": "core_blue", "cost": {"circuits": 1}, "impact_fuse": true},
				]},
			],
		},
		{
			"id": "ion_emp_grenade",
			"name": "Ion EMP Grenade",
			"req_level": 4,
			"kind": "ion_emp",
			"base_dps": 58.0,
			"base_radius": 9.5,
			"base_fuse": 1.6,
			"base_cost": {"durasteel": 2, "circuits": 2},
			"hardpoints": [
				{"slot": "payload", "label": "EMP coil", "pos": Vector3(0.0, 0.14, 0.0), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Arc capacitor", "req_level": 1, "style": "core_blue", "cost": {}, "dps": 0.0},
					{"id": "overdrive", "label": "Overdrive surge", "req_level": 9, "style": "plasma_tip", "cost": {"circuits": 2, "kyber": 1}, "dps": 28.0, "radius_bonus": 3.0},
				]},
				{"slot": "fuse", "label": "Trigger fuse", "pos": Vector3(0.14, 0.0, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "timed", "label": "Timed (1.6s)", "req_level": 1, "style": "none", "cost": {}, "impact_fuse": false},
					{"id": "impact", "label": "Impact trigger", "req_level": 4, "style": "core_amber", "cost": {"circuits": 1}, "impact_fuse": true},
				]},
			],
		},
		{
			"id": "cryo_concussion",
			"name": "Cryo Concussion Charge",
			"req_level": 6,
			"kind": "cryo",
			"base_dps": 50.0,
			"base_radius": 10.0,
			"base_fuse": 1.7,
			"base_cost": {"durasteel": 2, "circuits": 1, "tibanna": 1},
			"hardpoints": [
				{"slot": "payload", "label": "Cryo core", "pos": Vector3(0.0, 0.14, 0.0), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Liquid carbonite", "req_level": 1, "style": "core_blue", "cost": {}, "dps": 0.0},
					{"id": "flash_freeze", "label": "Wide burst valve", "req_level": 9, "style": "core_green", "cost": {"tibanna": 2}, "dps": 18.0, "radius_bonus": 3.5},
				]},
				{"slot": "fuse", "label": "Trigger fuse", "pos": Vector3(0.14, 0.0, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "timed", "label": "Timed (1.7s)", "req_level": 1, "style": "none", "cost": {}, "impact_fuse": false},
					{"id": "impact", "label": "Impact trigger", "req_level": 4, "style": "core_amber", "cost": {"circuits": 1}, "impact_fuse": true},
				]},
			],
		},
	],
	"ship": [
		{
			"id": "xwing",
			"name": "T-65 X-Wing",
			"req_level": 1,
			"model_path": "res://assets/models/ships/ship_xwing.glb",
			"base_hull": 190.0,
			"base_shields": 140.0,
			"base_speed": 64.0,
			"base_cost": {"durasteel": 10, "circuits": 4},
			"hardpoints": [
				{"slot": "thrusters", "label": "Thrusters", "pos": Vector3(0.0, 0.1, 2.7), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Incom stock", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "twin_ion", "label": "Twin ion overdrive", "req_level": 6, "style": "thruster_pod", "cost": {"durasteel": 3, "tibanna": 2}, "speed_bonus": 12.0},
					{"id": "vector_boosters", "label": "Vector boosters", "req_level": 14, "style": "thruster_pod_amber", "cost": {"beskar": 2, "tibanna": 3}, "speed_bonus": 22.0},
				]},
				{"slot": "weapons", "label": "Weapons", "pos": Vector3(2.8, 0.2, -1.8), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "Standard lasers", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "heavy_quad", "label": "Heavy quad cannons", "req_level": 9, "style": "barrel_ext", "cost": {"durasteel": 4, "circuits": 2}, "dps": 14.0},
					{"id": "torpedo_pods", "label": "Proton torpedo pods", "req_level": 14, "style": "torp_pod", "cost": {"tibanna": 3, "circuits": 2}, "dps": 8.0},
				]},
				{"slot": "utility", "label": "Utility", "pos": Vector3(0.0, 0.88, 0.45), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Stock astromech bay", "req_level": 1, "style": "none", "cost": {}, "shields_bonus": 0.0},
					{"id": "shield_dome", "label": "Overcharged shields", "req_level": 11, "style": "shield_dome", "cost": {"circuits": 3, "kyber": 1}, "shields_bonus": 70.0},
					{"id": "dorsal_turret", "label": "Dorsal co-op turret", "req_level": 16, "style": "turret_pod", "cost": {"durasteel": 5, "circuits": 3}, "shields_bonus": 0.0, "has_turret": true},
				]},
				{"slot": "hull", "label": "Hull plating", "pos": Vector3(-2.4, 0.6, 0.2), "normal": Vector3(-1, 0, 0), "options": [
					{"id": "std", "label": "Standard alloy", "req_level": 1, "style": "none", "cost": {}, "hull_bonus": 0.0},
					{"id": "beskar_plate", "label": "Beskar hull plating", "req_level": 19, "style": "armor_plate", "cost": {"beskar": 3}, "hull_bonus": 95.0},
				]},
			],
		},
		{
			"id": "yt1300",
			"name": "YT-1300 Freighter",
			"req_level": 9,
			"model_path": "res://assets/models/ships/ship_yt1300.glb",
			"base_hull": 360.0,
			"base_shields": 260.0,
			"base_speed": 52.0,
			"base_cost": {"durasteel": 16, "circuits": 6, "tibanna": 3},
			"hardpoints": [
				{"slot": "thrusters", "label": "Thrusters", "pos": Vector3(0.0, 1.8, 6.2), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Corellian drive", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "vector_boosters", "label": "Kessel run boosters", "req_level": 14, "style": "thruster_pod_amber", "cost": {"beskar": 2, "tibanna": 3}, "speed_bonus": 18.0},
				]},
				{"slot": "utility", "label": "Defense", "pos": Vector3(0.0, 4.2, 0.9), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Twin quad turrets", "req_level": 1, "style": "none", "cost": {}, "has_turret": true},
					{"id": "shield_dome", "label": "Military shield dome", "req_level": 14, "style": "shield_dome", "cost": {"circuits": 4, "kyber": 1}, "shields_bonus": 120.0, "has_turret": true},
				]},
				{"slot": "hull", "label": "Hull plating", "pos": Vector3(-5.2, 3.0, 0.0), "normal": Vector3(-1, 0, 0), "options": [
					{"id": "std", "label": "Stock plating", "req_level": 1, "style": "none", "cost": {}, "hull_bonus": 0.0},
					{"id": "beskar_plate", "label": "Beskar bulkheads", "req_level": 19, "style": "armor_plate", "cost": {"beskar": 4}, "hull_bonus": 150.0},
				]},
			],
		},
		{
			"id": "tie_in",
			"name": "TIE/IN Interceptor",
			"req_level": 9,
			"model_path": "res://assets/models/ships/ship_tie_in.glb",
			"base_hull": 135.0,
			"base_shields": 55.0,
			"base_speed": 76.0,
			"base_cost": {"durasteel": 8, "circuits": 4},
			"hardpoints": [
				{"slot": "thrusters", "label": "Thrusters", "pos": Vector3(0.0, 0.2, 2.8), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Twin ion engine", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "twin_ion", "label": "Overclocked ion array", "req_level": 11, "style": "thruster_pod", "cost": {"tibanna": 2}, "speed_bonus": 14.0},
				]},
				{"slot": "utility", "label": "Deflector", "pos": Vector3(0.0, 1.4, 0.0), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Unshielded frame", "req_level": 1, "style": "none", "cost": {}, "shields_bonus": 0.0},
					{"id": "shield_dome", "label": "Retrofit shield dome", "req_level": 14, "style": "shield_dome", "cost": {"circuits": 3}, "shields_bonus": 65.0},
				]},
			],
		},
		{
			"id": "tie_ln",
			"name": "TIE/ln Fighter",
			"req_level": 1,
			"model_path": "res://assets/models/ships/ship_tie_ln.glb",
			"base_hull": 120.0,
			"base_shields": 40.0,
			"base_speed": 68.0,
			"base_cost": {"durasteel": 6, "circuits": 3},
			"hardpoints": [
				{"slot": "thrusters", "label": "Thrusters", "pos": Vector3(0.0, 0.2, 2.5), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Twin ion engine", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "twin_ion", "label": "Tuned ion core", "req_level": 6, "style": "thruster_pod", "cost": {"tibanna": 2}, "speed_bonus": 12.0},
				]},
			],
		},
		{
			"id": "delta7",
			"name": "Delta-7 Aethersprite",
			"req_level": 6,
			"model_path": "res://assets/models/ships/ship_delta7.glb",
			"base_hull": 140.0,
			"base_shields": 110.0,
			"base_speed": 80.0,
			"base_cost": {"durasteel": 8, "circuits": 5},
			"hardpoints": [
				{"slot": "utility", "label": "Astromech socket", "pos": Vector3(-0.8, 0.9, -0.4), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Stock socket", "req_level": 1, "style": "none", "cost": {}, "shields_bonus": 0.0},
					{"id": "shield_dome", "label": "Jedi deflector boost", "req_level": 11, "style": "shield_dome", "cost": {"kyber": 1}, "shields_bonus": 80.0},
				]},
			],
		},
		{
			"id": "firespray",
			"name": "Firespray Patrol Craft",
			"req_level": 11,
			"model_path": "res://assets/models/ships/ship_firespray.glb",
			"base_hull": 340.0,
			"base_shields": 240.0,
			"base_speed": 56.0,
			"base_cost": {"durasteel": 14, "circuits": 6, "tibanna": 2},
			"hardpoints": [
				{"slot": "hull", "label": "Armor skirt", "pos": Vector3(-3.95, 1.5, 0.0), "normal": Vector3(-1, 0, 0), "options": [
					{"id": "std", "label": "Patrol plating", "req_level": 1, "style": "none", "cost": {}, "hull_bonus": 0.0},
					{"id": "beskar_plate", "label": "Beskar hull plating", "req_level": 16, "style": "armor_plate", "cost": {"beskar": 3}, "hull_bonus": 120.0},
				]},
			],
		},
		{
			"id": "uwing",
			"name": "UT-60D U-Wing",
			"req_level": 9,
			"model_path": "res://assets/models/ships/ship_uwing.glb",
			"base_hull": 310.0,
			"base_shields": 210.0,
			"base_speed": 60.0,
			"base_cost": {"durasteel": 12, "circuits": 5},
			"hardpoints": [
				{"slot": "utility", "label": "Roof mount", "pos": Vector3(0.0, 3.75, -0.2), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Stock mount", "req_level": 1, "style": "none", "cost": {}, "shields_bonus": 0.0},
					{"id": "dorsal_turret", "label": "Heavy door turret", "req_level": 11, "style": "turret_pod", "cost": {"durasteel": 4, "circuits": 2}, "has_turret": true},
				]},
			],
		},
		{
			"id": "wildspace_custom",
			"name": "Wild Space Outrigger",
			"req_level": 6,
			"model_path": "res://assets/models/ships/ship_wildspace_custom.glb",
			"base_hull": 290.0,
			"base_shields": 200.0,
			"base_speed": 62.0,
			"base_cost": {"durasteel": 11, "circuits": 5},
			"hardpoints": [
				{"slot": "thrusters", "label": "Outrigger drives", "pos": Vector3(0.0, 1.5, 4.2), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Stock twin drives", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "twin_ion", "label": "Smuggler boosters", "req_level": 9, "style": "thruster_pod_amber", "cost": {"tibanna": 2}, "speed_bonus": 14.0},
				]},
			],
		},
	],
	"vehicle": [
		{
			"id": "speeder_74z",
			"name": "74-Z Speeder Bike",
			"req_level": 1,
			"base_speed": 32.0,
			"base_hull": 110.0,
			"base_cost": {"durasteel": 5, "circuits": 2},
			"hardpoints": [
				{"slot": "thrusters", "label": "Repulsor vanes", "pos": Vector3(0.0, 0.52, 1.35), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Standard vanes", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "turbo_vanes", "label": "Turbo repulsor vanes", "req_level": 4, "style": "thruster_pod", "cost": {"durasteel": 2, "tibanna": 1}, "speed_bonus": 6.0},
					{"id": "afterburner", "label": "Afterburner core", "req_level": 11, "style": "thruster_pod_amber", "cost": {"tibanna": 2, "circuits": 2}, "speed_bonus": 11.0},
				]},
				{"slot": "weapon", "label": "Forward mount", "pos": Vector3(0.0, 0.34, -1.65), "normal": Vector3(0, 0, -1), "options": [
					{"id": "none", "label": "Unarmed", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "twin_blaster", "label": "Twin laser cannon", "req_level": 4, "style": "barrel_ext", "cost": {"durasteel": 2, "circuits": 1}, "dps": 24.0},
					{"id": "stun_repeater", "label": "Stun repeater", "req_level": 9, "style": "core_blue", "cost": {"circuits": 2, "tibanna": 1}, "dps": 32.0},
				]},
				{"slot": "chassis", "label": "Chassis guard", "pos": Vector3(0.0, 0.38, -1.55), "normal": Vector3(0, 1, 0), "options": [
					{"id": "std", "label": "Open forks", "req_level": 1, "style": "none", "cost": {}, "hull_bonus": 0.0},
					{"id": "crash_bumper", "label": "Reinforced crash bumper", "req_level": 6, "style": "armor_plate", "cost": {"durasteel": 3}, "hull_bonus": 55.0},
				]},
			],
		},
		{
			"id": "landspeeder_x34",
			"name": "X-34 Landspeeder",
			"req_level": 6,
			"base_speed": 26.0,
			"base_hull": 165.0,
			"base_cost": {"durasteel": 8, "circuits": 3},
			"hardpoints": [
				{"slot": "thrusters", "label": "Turbines", "pos": Vector3(0.0, 0.56, 1.45), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "SoroSuub turbines", "req_level": 1, "style": "none", "cost": {}, "speed_bonus": 0.0},
					{"id": "afterburner", "label": "Overboosted turbines", "req_level": 11, "style": "thruster_pod_amber", "cost": {"tibanna": 2}, "speed_bonus": 10.0},
				]},
				{"slot": "weapon", "label": "Hood turret", "pos": Vector3(0.0, 0.72, -1.45), "normal": Vector3(0, 0, -1), "options": [
					{"id": "none", "label": "Civilian hood", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "twin_blaster", "label": "Twin laser cannon", "req_level": 6, "style": "barrel_ext", "cost": {"durasteel": 2, "circuits": 1}, "dps": 24.0},
				]},
				{"slot": "chassis", "label": "Front guard", "pos": Vector3(0.0, 0.40, -1.75), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Chrome nose", "req_level": 1, "style": "none", "cost": {}, "hull_bonus": 0.0},
					{"id": "crash_bumper", "label": "Reinforced crash bumper", "req_level": 9, "style": "armor_plate", "cost": {"beskar": 1, "durasteel": 2}, "hull_bonus": 75.0},
				]},
			],
		},
		{
			"id": "repulsor_skiff",
			"name": "Armored Repulsor Skiff",
			"req_level": 14,
			"base_speed": 22.0,
			"base_hull": 240.0,
			"base_cost": {"durasteel": 12, "circuits": 4},
			"hardpoints": [
				{"slot": "chassis", "label": "Deck armor", "pos": Vector3(0.0, 0.55, -2.2), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Standard skiff hull", "req_level": 1, "style": "none", "cost": {}, "hull_bonus": 0.0},
					{"id": "crash_bumper", "label": "Heavy ramming prow", "req_level": 16, "style": "armor_plate", "cost": {"beskar": 2}, "hull_bonus": 110.0},
				]},
			],
		},
	],
	"armor": [
		{
			"id": "frontier_rig",
			"name": "Frontier Exile Rig",
			"req_level": 1,
			"base_hp_bonus": 25.0,
			"base_cost": {"durasteel": 5, "circuits": 2},
			"hardpoints": [
				{"slot": "back", "label": "Back pack", "pos": Vector3(0.0, 0.08, 0.22), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Utility pouch", "req_level": 1, "style": "none", "cost": {}, "gadget": ""},
					{"id": "jetpack", "label": "Jetpack thruster", "req_level": 9, "style": "jetpack", "cost": {"durasteel": 3, "tibanna": 2}, "gadget": "jetpack"},
				]},
				{"slot": "defense", "label": "Pauldrons", "pos": Vector3(0.28, 0.24, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "std", "label": "Leather guard", "req_level": 1, "style": "none", "cost": {}, "hp_bonus": 0.0},
					{"id": "buckler", "label": "Energy buckler", "req_level": 9, "style": "core_blue", "cost": {"circuits": 2}, "hp_bonus": 15.0, "gadget": "buckler"},
					{"id": "beskar_pauldron", "label": "Heavy Beskar pauldrons", "req_level": 19, "style": "armor_plate", "cost": {"beskar": 2}, "hp_bonus": 45.0},
				]},
				{"slot": "gadget", "label": "Tactical gadget", "pos": Vector3(-0.15, 0.05, -0.20), "normal": Vector3(-1, 0, 0), "options": [
					{"id": "none", "label": "None", "req_level": 1, "style": "none", "cost": {}, "gadget": ""},
					{"id": "bacta", "label": "Bacta auto-injector", "req_level": 6, "style": "core_green", "cost": {"circuits": 2}, "gadget": "bacta"},
					{"id": "sensor_pulse", "label": "Sensor pulse ping", "req_level": 11, "style": "core_blue", "cost": {"circuits": 2}, "gadget": "sensor_pulse"},
					{"id": "cloak", "label": "Thermal cloak", "req_level": 21, "style": "core_amber", "cost": {"circuits": 3, "kyber": 1}, "gadget": "cloak"},
				]},
			],
		},
		{
			"id": "beskar_exo",
			"name": "Mandalorian Beskar Cuirass",
			"req_level": 14,
			"base_hp_bonus": 55.0,
			"base_cost": {"beskar": 3, "durasteel": 4},
			"hardpoints": [
				{"slot": "back", "label": "Back pack", "pos": Vector3(0.0, 0.08, 0.22), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Core pack", "req_level": 1, "style": "none", "cost": {}, "gadget": ""},
					{"id": "jetpack", "label": "Z-6 Jetpack", "req_level": 9, "style": "jetpack", "cost": {"durasteel": 3, "tibanna": 2}, "gadget": "jetpack"},
				]},
				{"slot": "gadget", "label": "Tactical gadget", "pos": Vector3(-0.15, 0.05, -0.20), "normal": Vector3(-1, 0, 0), "options": [
					{"id": "bacta", "label": "Bacta auto-injector", "req_level": 6, "style": "core_green", "cost": {"circuits": 2}, "gadget": "bacta"},
					{"id": "sensor_pulse", "label": "Sensor pulse ping", "req_level": 11, "style": "core_blue", "cost": {"circuits": 2}, "gadget": "sensor_pulse"},
				]},
			],
		},
	],
	"helmet": [
		{
			"id": "scout_visor",
			"name": "Frontier Scout Helmet",
			"req_level": 1,
			"base_cost": {"durasteel": 3, "circuits": 1},
			"hardpoints": [
				{"slot": "visor", "label": "Visor sensor", "pos": Vector3(0.0, 0.085, -0.15), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Tinted glasteel", "req_level": 1, "style": "none", "cost": {}, "chip": ""},
					{"id": "threat_tracker", "label": "Tactical tracker (LOS)", "req_level": 6, "style": "core_amber", "cost": {"circuits": 2}, "chip": "threat_tracker"},
					{"id": "thermal_xray", "label": "Thermal X-ray (walls)", "req_level": 14, "style": "core_blue", "cost": {"circuits": 3, "kyber": 1}, "chip": "thermal_xray"},
				]},
				{"slot": "side", "label": "Side mount", "pos": Vector3(0.145, 0.0, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "none", "label": "Clean rim", "req_level": 1, "style": "none", "cost": {}, "chip": ""},
					{"id": "rangefinder", "label": "Rangefinder antenna", "req_level": 4, "style": "antenna", "cost": {"circuits": 1}, "chip": "rangefinder"},
					{"id": "minimap", "label": "Minimap holo-array", "req_level": 9, "style": "core_blue", "cost": {"circuits": 2}, "chip": "minimap"},
				]},
				BREATHING_FILTER,
			],
		},
		{
			"id": "mando_tvisor",
			"name": "Mandalorian T-Visor",
			"req_level": 9,
			"base_cost": {"beskar": 2, "circuits": 2},
			"hardpoints": [
				{"slot": "visor", "label": "Visor sensor", "pos": Vector3(0.0, 0.085, -0.15), "normal": Vector3(0, 0, -1), "options": [
					{"id": "threat_tracker", "label": "Tactical tracker (LOS)", "req_level": 6, "style": "core_amber", "cost": {"circuits": 2}, "chip": "threat_tracker"},
					{"id": "thermal_xray", "label": "Thermal X-ray (walls)", "req_level": 14, "style": "core_blue", "cost": {"circuits": 3, "kyber": 1}, "chip": "thermal_xray"},
				]},
				{"slot": "side", "label": "Side mount", "pos": Vector3(0.145, 0.0, 0.0), "normal": Vector3(1, 0, 0), "options": [
					{"id": "rangefinder", "label": "Rangefinder antenna", "req_level": 4, "style": "antenna", "cost": {"circuits": 1}, "chip": "rangefinder"},
					{"id": "minimap", "label": "Minimap holo-array", "req_level": 9, "style": "core_blue", "cost": {"circuits": 2}, "chip": "minimap"},
				]},
				BREATHING_FILTER,
			],
		},
	],
	"droid": [
		{
			"id": "bd7_unit",
			"name": "R4 Astromech Droid",
			"req_level": 6,
			"base_scan": 16.0,
			"base_cost": {"durasteel": 4, "circuits": 3},
			"hardpoints": [
				{"slot": "optics", "label": "Optics", "pos": Vector3(0.12, 0.18, -0.14), "normal": Vector3(0, 0, -1), "options": [
					{"id": "std", "label": "Standard lens", "req_level": 1, "style": "none", "cost": {}, "scan_bonus": 0.0},
					{"id": "ore_scanner", "label": "Long-range ore scanner", "req_level": 9, "style": "core_blue", "cost": {"circuits": 2}, "scan_bonus": 14.0},
				]},
				{"slot": "defense", "label": "Defense pod", "pos": Vector3(-0.18, 0.12, 0.0), "normal": Vector3(-1, 0, 0), "options": [
					{"id": "none", "label": "Unarmed", "req_level": 1, "style": "none", "cost": {}, "dps": 0.0},
					{"id": "stun_turret", "label": "Stun zapper pod", "req_level": 11, "style": "barrel_ext", "cost": {"circuits": 2, "tibanna": 1}, "dps": 16.0},
				]},
			],
		},
		{
			"id": "gonk_unit",
			"name": "GNK-7 Power Droid",
			"req_level": 4,
			"base_scan": 10.0,
			"base_cost": {"durasteel": 5, "circuits": 2},
			"hardpoints": [
				{"slot": "defense", "label": "Power bank", "pos": Vector3(0.0, 0.25, 0.18), "normal": Vector3(0, 0, 1), "options": [
					{"id": "std", "label": "Standard generator", "req_level": 1, "style": "none", "cost": {}, "scan_bonus": 0.0},
					{"id": "ore_scanner", "label": "Relay capacitor", "req_level": 9, "style": "core_amber", "cost": {"circuits": 2}, "scan_bonus": 8.0},
				]},
			],
		},
	],
}


static func get_option_description(opt: Dictionary) -> String:
	var explicit: String = str(opt.get("desc", ""))
	var parts: PackedStringArray = []
	if explicit != "":
		parts.append(explicit)
	var oid: String = str(opt.get("id", ""))
	var bonus: PackedStringArray = []
	var dps: float = float(opt.get("dps", 0.0))
	if dps != 0.0:
		bonus.append("%+.0f DPS" % dps)
	var crit: float = float(opt.get("crit", 0.0))
	if crit != 0.0:
		bonus.append("%+.0f%% crit" % (crit * 100.0))
	var bspd: float = float(opt.get("bolt_speed_bonus", 0.0))
	if bspd != 0.0:
		bonus.append("%+.0f m/s bolt speed" % bspd)
	var rad: float = float(opt.get("radius_bonus", 0.0))
	if rad != 0.0:
		bonus.append("%+.1fm blast radius" % rad)
	var rch: float = float(opt.get("reach_bonus", 0.0))
	if rch != 0.0:
		bonus.append("%+.0fm grapple reach" % rch)
	if opt.has("cooldown_mult") and float(opt["cooldown_mult"]) < 0.99:
		bonus.append("%.0f%% shorter cooldown" % ((1.0 - float(opt["cooldown_mult"])) * 100.0))
	if opt.has("impact_fuse"):
		bonus.append("Explodes on impact" if bool(opt["impact_fuse"]) else "Short timed fuse before detonation")
	var hull: float = float(opt.get("hull_bonus", 0.0))
	if hull != 0.0:
		bonus.append("%+.0f hull" % hull)
	var shd: float = float(opt.get("shields_bonus", 0.0))
	if shd != 0.0:
		bonus.append("%+.0f shields" % shd)
	var spd: float = float(opt.get("speed_bonus", 0.0))
	if spd != 0.0:
		bonus.append("%+.0f m/s speed" % spd)
	var hp: float = float(opt.get("hp_bonus", 0.0))
	if hp != 0.0:
		bonus.append("%+.0f max HP" % hp)
	var scan: float = float(opt.get("scan_bonus", 0.0))
	if scan != 0.0:
		bonus.append("%+.0fm scan range" % scan)
	if bool(opt.get("has_turret", false)):
		bonus.append("Adds dorsal co-op gunner turret")
	var wm: String = str(opt.get("mod", ""))
	match wm:
		"stun": bonus.append("Blue stun bolts briefly slow enemies")
		"overcharge": bonus.append("High-energy bolts hit harder with amber tracer")
		"hyper_velocity": bonus.append("Near-instant rail bolt travel speed")
	var gd: String = str(opt.get("gadget", ""))
	match gd:
		"jetpack": bonus.append("Unlocks 3D Jetpack flight (hold Space mid-air)")
		"buckler": bonus.append("Reduces stamina drained while blocking")
		"bacta": bonus.append("Auto-heals +35 HP when below 30% health")
		"sensor_pulse": bonus.append("Reveals nearby targets through terrain")
		"cloak": bonus.append("Temporary optical stealth cloak")
	var ch: String = str(opt.get("chip", ""))
	match ch:
		"threat_tracker": bonus.append("Highlights visible enemies, allies & ships in HUD")
		"thermal_xray": bonus.append("Sees targets through walls up to 38m (toggle w/ Y)")
		"rangefinder": bonus.append("Displays live distance to aimed target")
		"minimap": bonus.append("Enables corner radar minimap overlay")
		"gas_filter": bonus.append("Breathe in poisonous gas for 3 minutes, then it has to clear in fresh air")
	if explicit == "" and bonus.is_empty():
		if oid in ["std", "none", "timed"]:
			parts.append("Standard stock configuration with no extra bonuses or material cost.")
		else:
			parts.append("Custom modular upgrade part.")
	elif not bonus.is_empty():
		parts.append(" · ".join(bonus))
	var cost: Dictionary = opt.get("cost", {})
	var cparts: PackedStringArray = []
	for k in ["durasteel", "circuits", "tibanna", "beskar", "kyber"]:
		var amt: int = int(cost.get(k, 0))
		if amt > 0:
			cparts.append("%d %s" % [amt, k.capitalize()])
	if not cparts.is_empty():
		parts.append("Cost: " + ", ".join(cparts))
	else:
		parts.append("Cost: Free (stock)")
	var req: int = int(opt.get("req_level", 1))
	if req > 1:
		parts.append("Requires Eng Lvl %d" % req)
	return "\n".join(parts)


static func get_templates(category: String) -> Array:
	return TEMPLATES.get(category, TEMPLATES["weapon"])


static func get_template(category: String, template_id: String) -> Dictionary:
	for t in get_templates(category):
		if str(t["id"]) == template_id:
			return (t as Dictionary).duplicate(true)
	var list: Array = get_templates(category)
	return (list[0] as Dictionary).duplicate(true) if not list.is_empty() else {}


static func compute_loadout_stats(category: String, template_id: String, equipped_parts: Dictionary, int_stat: int = 3) -> Dictionary:
	var tpl: Dictionary = get_template(category, template_id)
	var dps: float = float(tpl.get("base_dps", 0.0))
	var crit: float = float(tpl.get("base_crit", 0.0))
	var bolt_spd: float = float(tpl.get("base_bolt_speed", 46.0))
	var blast_rad: float = float(tpl.get("base_radius", 8.0))
	var fuse_t: float = float(tpl.get("base_fuse", 1.8))
	var impact_f: bool = false
	var hull_b: float = float(tpl.get("base_hull", 0.0))
	var shd_b: float = float(tpl.get("base_shields", 0.0))
	var spd_b: float = float(tpl.get("base_speed", 0.0))
	var hp_b: float = float(tpl.get("base_hp_bonus", 0.0))
	var scan_b: float = float(tpl.get("base_scan", 0.0))
	var reach_b: float = float(tpl.get("base_reach", 0.0))
	var cd_mult: float = 1.0
	var chips := PackedStringArray()
	var gadgets := PackedStringArray()
	var wmods := PackedStringArray()
	var has_turret: bool = false
	var cost: Dictionary = (tpl.get("base_cost", {}) as Dictionary).duplicate(true)

	for hp in (tpl.get("hardpoints", []) as Array):
		var slot: String = str(hp["slot"])
		var chosen_id: String = str(equipped_parts.get(slot, ""))
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == chosen_id or (chosen_id == "" and opt == (hp["options"] as Array)[0]):
				dps += float(opt.get("dps", 0.0))
				crit += float(opt.get("crit", 0.0))
				bolt_spd += float(opt.get("bolt_speed_bonus", 0.0))
				blast_rad += float(opt.get("radius_bonus", 0.0))
				if opt.has("impact_fuse"):
					impact_f = bool(opt["impact_fuse"])
				hull_b += float(opt.get("hull_bonus", 0.0))
				shd_b += float(opt.get("shields_bonus", 0.0))
				spd_b += float(opt.get("speed_bonus", 0.0))
				hp_b += float(opt.get("hp_bonus", 0.0))
				scan_b += float(opt.get("scan_bonus", 0.0))
				reach_b += float(opt.get("reach_bonus", 0.0))
				if opt.has("cooldown_mult"):
					cd_mult *= float(opt["cooldown_mult"])
				if bool(opt.get("has_turret", false)):
					has_turret = true
				var ch: String = str(opt.get("chip", ""))
				if ch != "" and not chips.has(ch):
					chips.append(ch)
					if ch == "thermal_xray" and not chips.has("threat_tracker"):
						chips.append("threat_tracker")
				var gd: String = str(opt.get("gadget", ""))
				if gd != "" and not gadgets.has(gd):
					gadgets.append(gd)
				var wm: String = str(opt.get("mod", ""))
				if wm != "" and not wmods.has(wm):
					wmods.append(wm)
				var oc: Dictionary = opt.get("cost", {})
				for rk in oc.keys():
					cost[rk] = int(cost.get(rk, 0)) + int(oc[rk])
				break

	var q_mult: float = 1.12 if int_stat >= 7 else (1.06 if int_stat >= 5 else 1.0)
	return {
		"name": str(tpl.get("name", "Custom")),
		"kind": str(tpl.get("kind", category)),
		"dps": snappedf(dps * q_mult, 1.0),
		"crit_bonus": snappedf(crit, 0.01),
		"bolt_speed": snappedf(bolt_spd, 1.0),
		"blast_radius": snappedf(blast_rad, 0.5),
		"fuse": fuse_t,
		"impact_fuse": impact_f,
		"hull": snappedf(hull_b * q_mult, 1.0),
		"shields": snappedf(shd_b * q_mult, 1.0),
		"speed": snappedf(spd_b, 1.0),
		"armor_hp_bonus": snappedf(hp_b * q_mult, 1.0),
		"scan_range": snappedf(scan_b, 1.0),
		"reach_bonus": snappedf(reach_b - float(tpl.get("base_reach", 0.0)), 1.0),
		"grapple_reach": snappedf(reach_b, 1.0),
		"cooldown_mult": snappedf(cd_mult, 0.05),
		"hud_chips": chips,
		"armor_gadgets": gadgets,
		"weapon_mods": wmods,
		"has_turret": has_turret,
		"quality_mult": q_mult,
		"recipe": cost,
	}


static func build_base_preview_mesh(category: String, template_id: String) -> Node3D:
	var root := Node3D.new()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.50, 0.53, 0.58)
	metal.metallic = 0.72
	metal.roughness = 0.36
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.16, 0.18)
	dark.metallic = 0.55
	dark.roughness = 0.48
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(0.82, 0.52, 0.22)
	accent.roughness = 0.50
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.28, 0.84, 1.0)

	if category == "ship":
		var tpl: Dictionary = get_template("ship", template_id)
		var mpath: String = str(tpl.get("model_path", ""))
		if mpath != "" and ResourceLoader.exists(mpath):
			var ps := load(mpath) as PackedScene
			if ps != null:
				var inst := ps.instantiate() as Node3D
				inst.name = "GLB_Ship_" + template_id
				root.add_child(inst)
				return root
	elif category == "weapon":
		if template_id == "exile_saber":
			var sp := "res://assets/models/weapons/lightsaber_hilt.glb"
			if ResourceLoader.exists(sp):
				var ps := load(sp) as PackedScene
				if ps != null:
					var h_inst := ps.instantiate() as Node3D
					h_inst.name = "GLB_LightsaberHilt"
					# Hilt GLB points its emitter along -Z; stand it up along +Y like Lightsaber does.
					h_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
					root.add_child(h_inst)
					_pbox(root, Vector3(0.024, 0.78, 0.024), Vector3(0, 0.56, 0), glow)
					root.get_child(-1).name = "PreviewBlade"
					return root
		else:
			# Grip at the origin, barrel along -Z.
			var file: String = {"e11s_carbine": "blaster_e11s", "dlt19x_sniper": "blaster_dlt19x", "z6_repeater": "blaster_z6"}.get(template_id, "blaster_dl44")
			var b_inst := (load("res://assets/models/weapons/%s.glb" % file) as PackedScene).instantiate() as Node3D
			b_inst.name = "GLB_Blaster_" + template_id
			root.add_child(b_inst)
			if template_id == "z6_repeater":
				root.add_child(RotaryBarrels.new(b_inst))
			return root
	elif category == "special":
		var g_inst := (load("res://assets/models/weapons/grapple_launcher.glb") as PackedScene).instantiate() as Node3D
		g_inst.name = "GLB_Special_" + template_id
		root.add_child(g_inst)
		return root
	elif category == "grenade":
		var sm := SphereMesh.new()
		sm.radius = 0.14; sm.height = 0.28; sm.radial_segments = 18; sm.rings = 10
		var smi := MeshInstance3D.new()
		smi.mesh = sm
		smi.material_override = metal if template_id != "ion_emp_grenade" else dark
		root.add_child(smi)
		var band := TorusMesh.new()
		band.inner_radius = 0.11; band.outer_radius = 0.15
		var bmi := MeshInstance3D.new()
		bmi.mesh = band; bmi.material_override = dark
		root.add_child(bmi)
		var gcol := Color(1.0, 0.36, 0.14) if template_id == "thermal_detonator" else (Color(0.22, 0.86, 1.0) if template_id == "ion_emp_grenade" else Color(0.60, 0.90, 1.0))
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.albedo_color = gcol
		var lm := SphereMesh.new()
		lm.radius = 0.045; lm.height = 0.09; lm.material = gmat
		var lmi := MeshInstance3D.new()
		lmi.mesh = lm; lmi.position = Vector3(0.0, 0.135, 0.0)
		root.add_child(lmi)
		return root
	elif category == "vehicle":
		var vspec: Dictionary = VehicleCatalog.get_spec(template_id)
		var vpath: String = str(vspec.get("model_path", ""))
		if vpath != "" and ResourceLoader.exists(vpath):
			var ps := load(vpath) as PackedScene
			if ps != null:
				var v_inst := ps.instantiate() as Node3D
				v_inst.name = "GLB_Vehicle_" + template_id
				root.add_child(v_inst)
				return root
	elif category == "armor":
		var apath: String = "res://assets/models/weapons/armor_beskar.glb" if template_id == "beskar_exo" else "res://assets/models/weapons/armor_frontier.glb"
		if ResourceLoader.exists(apath):
			var ps := load(apath) as PackedScene
			if ps != null:
				var a_inst := ps.instantiate() as Node3D
				a_inst.name = "GLB_Armor_" + template_id
				root.add_child(a_inst)
				return root
	elif category == "helmet":
		var hpath: String = "res://assets/models/weapons/helmet_mando.glb" if template_id == "mando_tvisor" else "res://assets/models/weapons/helmet_scout.glb"
		if ResourceLoader.exists(hpath):
			var ps := load(hpath) as PackedScene
			if ps != null:
				var hl_inst := ps.instantiate() as Node3D
				hl_inst.name = "GLB_Helmet_" + template_id
				root.add_child(hl_inst)
				return root
	else:
		var dpath: String = "res://assets/models/characters/droid_gonk.glb" if template_id == "gonk_unit" else "res://assets/models/characters/droid_astromech.glb"
		if ResourceLoader.exists(dpath):
			var ps := load(dpath) as PackedScene
			if ps != null:
				var d_inst := ps.instantiate() as Node3D
				d_inst.name = "GLB_Droid_" + template_id
				root.add_child(d_inst)
				return root
	return root


## Where the shots of a gun leave it, in the world: the front end of the barrel with everything screwed onto it
static func muzzle_of(gun: Node3D) -> Vector3:
	var rotary := gun.get_node_or_null("RotaryBarrels") as Node3D
	if rotary != null:
		return rotary.global_position
	if not gun.has_meta("tip"):
		var box := AABB()
		var parts: Array = gun.find_children("*", "MeshInstance3D", true, false)
		if gun is MeshInstance3D:
			parts.append(gun)
		for m: MeshInstance3D in parts:
			var b: AABB = gun.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var mark := gun.find_child("Muzzle", true, false) as Node3D
		var tip := box.get_center()
		if mark != null:
			tip = gun.global_transform.affine_inverse() * mark.global_position
			tip.z = minf(tip.z, box.position.z)
		else:  # a gun from the sculptor lies along Y, its longer end is the barrel
			tip.y = box.end.y if box.end.y > -box.position.y else box.position.y
		gun.set_meta("tip", tip)
	return gun.global_transform * (gun.get_meta("tip") as Vector3)


static func build_assembled_mesh(category: String, template_id: String, equipped_parts: Dictionary) -> Node3D:
	var root: Node3D = build_base_preview_mesh(category, template_id)
	# The Studio picture shows a blue blade; a finished saber gets its real one from Lightsaber
	var preview_blade: Node = root.get_node_or_null("PreviewBlade")
	if preview_blade != null:
		preview_blade.free()
	var tpl: Dictionary = get_template(category, template_id)
	for hp in (tpl.get("hardpoints", []) as Array):
		var slot: String = str(hp["slot"])
		var chosen_id: String = str(equipped_parts.get(slot, default_option_id(hp)))
		for opt in (hp["options"] as Array):
			if str(opt["id"]) == chosen_id:
				var st: String = str(opt.get("style", "none"))
				if st != "none" and st != "":
					var pn: Node3D = build_part_mesh(st, template_id)
					pn.position = hp["pos"]
					root.add_child(pn)
				break
	return root


## An unset slot uses its first option, as the Studio's option list already shows.
static func default_option_id(hardpoint: Dictionary) -> String:
	return str(((hardpoint["options"] as Array)[0] as Dictionary)["id"])


## The plain metal of the Mandalorian helmet, read from its model so that parts always match it
static func _mando_metal() -> StandardMaterial3D:
	var helmet := (load("res://assets/models/weapons/helmet_mando.glb") as PackedScene).instantiate()
	var metal: StandardMaterial3D = null
	for mi: MeshInstance3D in helmet.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as StandardMaterial3D
			if m != null and m.resource_name == "Beskar":
				metal = m.duplicate() as StandardMaterial3D
				metal.albedo_texture = null  # painted for the helmet's own shape
	helmet.free()
	return metal


## template_id: what the part is fitted to, a filter on the Mandalorian helmet takes the helmet's metal
static func build_part_mesh(style: String, template_id: String = "") -> Node3D:
	if style.begins_with("grapple_"):
		return (load("res://assets/models/weapons/%s.glb" % style) as PackedScene).instantiate() as Node3D
	var root := Node3D.new()
	if style == "none" or style == "":
		return root

	var gunmetal := StandardMaterial3D.new()
	gunmetal.albedo_color = Color(0.24, 0.26, 0.30)
	gunmetal.metallic = 0.82
	gunmetal.roughness = 0.32

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.56, 0.59, 0.64)
	steel.metallic = 0.86
	steel.roughness = 0.24

	var dark_ti := StandardMaterial3D.new()
	dark_ti.albedo_color = Color(0.11, 0.12, 0.14)
	dark_ti.metallic = 0.68
	dark_ti.roughness = 0.44

	var beskar := StandardMaterial3D.new()
	beskar.albedo_color = Color(0.68, 0.72, 0.78)
	beskar.metallic = 0.94
	beskar.roughness = 0.18

	var copper := StandardMaterial3D.new()
	copper.albedo_color = Color(0.76, 0.46, 0.24)
	copper.metallic = 0.88
	copper.roughness = 0.28

	var glow_cyan := StandardMaterial3D.new()
	glow_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_cyan.albedo_color = Color(0.26, 0.90, 1.0)

	var glow_amber := StandardMaterial3D.new()
	glow_amber.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_amber.albedo_color = Color(1.0, 0.64, 0.18)

	var glow_green := StandardMaterial3D.new()
	glow_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_green.albedo_color = Color(0.28, 0.94, 0.56)

	var glass_optic := StandardMaterial3D.new()
	glass_optic.albedo_color = Color(0.16, 0.72, 0.92, 0.62)
	glass_optic.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_optic.metallic = 0.18
	glass_optic.roughness = 0.08
	glass_optic.emission_enabled = true
	glass_optic.emission = Color(0.22, 0.82, 1.0)
	glass_optic.emission_energy_multiplier = 1.6

	match style:
		"scope":
			# Picatinny clamp base + dual ring risers + stepped machined tube + flared bell + lens + turrets
			_pbox(root, Vector3(0.028, 0.010, 0.105), Vector3(0.0, 0.002, 0.0), dark_ti)
			for rz in [-0.036, 0.034]:
				_pbox(root, Vector3(0.030, 0.022, 0.014), Vector3(0.0, 0.014, rz), dark_ti)
				_ptorus(root, 0.0155, 0.0205, Vector3(0.0, 0.030, rz), Vector3(90.0, 0.0, 0.0), steel)
			_pcyl(root, 0.0145, 0.0145, 0.140, Vector3(0.0, 0.030, 0.006), Vector3(90.0, 0.0, 0.0), gunmetal)
			# Rear eyepiece & flared objective bell
			_pcyl(root, 0.0185, 0.0150, 0.036, Vector3(0.0, 0.030, 0.072), Vector3(90.0, 0.0, 0.0), dark_ti)
			_pcyl(root, 0.0150, 0.0225, 0.044, Vector3(0.0, 0.030, -0.072), Vector3(90.0, 0.0, 0.0), gunmetal)
			_ptorus(root, 0.020, 0.0235, Vector3(0.0, 0.030, -0.092), Vector3(90.0, 0.0, 0.0), steel)
			# Recessed glowing cyan lens
			_pcyl(root, 0.0185, 0.0185, 0.006, Vector3(0.0, 0.030, -0.090), Vector3(90.0, 0.0, 0.0), glass_optic)
			# Elevation & windage adjustment turrets
			_pcyl(root, 0.0075, 0.0085, 0.016, Vector3(0.0, 0.048, 0.0), Vector3.ZERO, copper)
			_pcyl(root, 0.0075, 0.0085, 0.016, Vector3(0.018, 0.030, 0.0), Vector3(0.0, 0.0, 90.0), copper)
			_pbox(root, Vector3(0.008, 0.005, 0.024), Vector3(0.0, 0.049, -0.055), glow_cyan)

		"holo_sight":
			# Cantilevered rail mount + open protective shroud + holographic emitter + reticle rings
			_pbox(root, Vector3(0.032, 0.010, 0.068), Vector3(0.0, 0.004, 0.0), dark_ti)
			_pbox(root, Vector3(0.026, 0.012, 0.038), Vector3(0.0, 0.014, 0.012), gunmetal)
			# Side protective walls & bevelled top hood
			for sx in [-0.017, 0.017]:
				_pbox_rot(root, Vector3(0.0045, 0.030, 0.046), Vector3(sx, 0.026, -0.004), Vector3(0.0, 0.0, -sgn_f(sx) * 10.0), steel)
			_pbox(root, Vector3(0.032, 0.0045, 0.044), Vector3(0.0, 0.042, -0.004), dark_ti)
			# Translucent holographic pane + glowing amber dot & ring
			_pbox_rot(root, Vector3(0.026, 0.024, 0.002), Vector3(0.0, 0.028, -0.008), Vector3(-12.0, 0.0, 0.0), glass_optic)
			_ptorus(root, 0.006, 0.008, Vector3(0.0, 0.028, -0.008), Vector3(78.0, 0.0, 0.0), glow_amber)
			_psphere(root, 0.0025, Vector3(0.0, 0.028, -0.008), glow_amber)
			_pcyl(root, 0.005, 0.005, 0.010, Vector3(0.016, 0.014, 0.018), Vector3(0.0, 0.0, 90.0), copper)

		"barrel_ext":
			# Fluted heavy barrel + ventilated cooling shroud + heat-sink rings + slotted muzzle brake
			_pcyl(root, 0.0105, 0.0125, 0.220, Vector3(0.0, 0.0, -0.105), Vector3(90.0, 0.0, 0.0), steel)
			_pcyl(root, 0.0185, 0.0195, 0.125, Vector3(0.0, 0.0, -0.068), Vector3(90.0, 0.0, 0.0), dark_ti)
			for rz in [-0.020, -0.046, -0.072, -0.098, -0.122]:
				_ptorus(root, 0.017, 0.0215, Vector3(0.0, 0.0, rz), Vector3(90.0, 0.0, 0.0), gunmetal)
			# Twin under/over stabilizer rails
			for sy in [-0.018, 0.018]:
				_pbox(root, Vector3(0.006, 0.005, 0.165), Vector3(0.0, sy, -0.095), steel)
			# Slotted heavy muzzle brake + bore glow
			_pbox(root, Vector3(0.028, 0.024, 0.042), Vector3(0.0, 0.0, -0.205), gunmetal)
			_ptorus(root, 0.010, 0.0145, Vector3(0.0, 0.0, -0.225), Vector3(90.0, 0.0, 0.0), copper)
			_pcyl(root, 0.007, 0.007, 0.010, Vector3(0.0, 0.0, -0.224), Vector3(90.0, 0.0, 0.0), glow_cyan)

		"plasma_tip":
			# Twin magnetic accelerator rails + triple copper induction coils + glowing plasma core
			_pcyl(root, 0.018, 0.020, 0.036, Vector3(0.0, 0.0, -0.016), Vector3(90.0, 0.0, 0.0), dark_ti)
			_pcyl(root, 0.0085, 0.0085, 0.125, Vector3(0.0, 0.0, -0.078), Vector3(90.0, 0.0, 0.0), glow_cyan)
			for rz in [-0.042, -0.072, -0.102]:
				_ptorus(root, 0.015, 0.020, Vector3(0.0, 0.0, rz), Vector3(90.0, 0.0, 0.0), copper)
			for sx in [-0.022, 0.022]:
				_pbox(root, Vector3(0.006, 0.014, 0.135), Vector3(sx, 0.0, -0.082), beskar)
				_pbox_rot(root, Vector3(0.005, 0.010, 0.042), Vector3(sx * 0.85, 0.0, -0.155), Vector3(0.0, -sgn_f(sx) * 18.0, 0.0), steel)
			_psphere(root, 0.011, Vector3(0.0, 0.0, -0.132), glow_cyan)

		"cryo_collar":
			# Cooling ring around the front of all six barrels: frosted core, copper windings, six lugs
			_ptorus(root, 0.052, 0.063, Vector3(0.0, 0.0, 0.040), Vector3(90.0, 0.0, 0.0), dark_ti)
			_ptorus(root, 0.052, 0.063, Vector3(0.0, 0.0, 0.004), Vector3(90.0, 0.0, 0.0), dark_ti)
			_ptorus(root, 0.053, 0.0605, Vector3(0.0, 0.0, 0.022), Vector3(90.0, 0.0, 0.0), glow_cyan)
			for rz in [0.013, 0.031]:
				_ptorus(root, 0.053, 0.0612, Vector3(0.0, 0.0, rz), Vector3(90.0, 0.0, 0.0), copper)
			for k in 6:
				var a: float = TAU * (k + 0.5) / 6.0
				_pbox_rot(root, Vector3(0.016, 0.009, 0.050), Vector3(cos(a) * 0.0605, sin(a) * 0.0605, 0.022), Vector3(0.0, 0.0, rad_to_deg(a) + 90.0), steel)

		"crossguard":
			# Sculpted Beskar emitter collar + angled side-vent quillons + recessed glowing amber blades
			_pcyl(root, 0.032, 0.028, 0.056, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, beskar)
			_ptorus(root, 0.026, 0.034, Vector3(0.0, 0.026, 0.0), Vector3.ZERO, copper)
			for sx in [-1.0, 1.0]:
				_pbox_rot(root, Vector3(0.092, 0.026, 0.028), Vector3(sx * 0.068, 0.0, 0.0), Vector3(0.0, 0.0, sx * 10.0), dark_ti)
				_pcyl(root, 0.014, 0.017, 0.038, Vector3(sx * 0.118, 0.009, 0.0), Vector3(0.0, 0.0, sx * -80.0), steel)
				_pcyl(root, 0.009, 0.009, 0.115, Vector3(sx * 0.180, 0.020, 0.0), Vector3(0.0, 0.0, sx * -80.0), glow_amber)

		"thruster_pod":
			_build_thruster_pair(root, gunmetal, steel, dark_ti, copper, glow_cyan, 1.0)

		"thruster_pod_amber":
			_build_thruster_pair(root, beskar, gunmetal, dark_ti, copper, glow_amber, 1.12)

		"torp_pod":
			# Armored twin-tube launcher pod + pylon mount + glowing amber warhead tips + sensor node
			_pbox(root, Vector3(0.14, 0.18, 0.60), Vector3(0.0, 0.12, 0.0), dark_ti)
			_pbox(root, Vector3(0.46, 0.24, 1.18), Vector3(0.0, 0.0, 0.0), gunmetal)
			for sx in [-0.125, 0.125]:
				_pcyl(root, 0.088, 0.096, 1.24, Vector3(sx, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), steel)
				_ptorus(root, 0.072, 0.098, Vector3(sx, 0.0, -0.62), Vector3(90.0, 0.0, 0.0), copper)
				_psphere(root, 0.062, Vector3(sx, 0.0, -0.58), glow_amber)
				_ptorus(root, 0.072, 0.094, Vector3(sx, 0.0, 0.60), Vector3(90.0, 0.0, 0.0), dark_ti)
			_pbox(root, Vector3(0.09, 0.08, 0.28), Vector3(0.0, 0.16, -0.34), copper)
			_psphere(root, 0.036, Vector3(0.0, 0.16, -0.49), glow_cyan)

		"shield_dome":
			# Ribbed generator base + 4 stabilizing fins + geodesic dome frame + pulsing cyan core
			_pcyl(root, 0.68, 0.80, 0.24, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, dark_ti)
			_ptorus(root, 0.64, 0.72, Vector3(0.0, 0.15, 0.0), Vector3.ZERO, steel)
			for fi in 4:
				var fa: float = float(fi) * PI * 0.5
				var fin := Node3D.new()
				fin.rotation.y = fa
				_pbox_rot(fin, Vector3(0.06, 0.42, 0.26), Vector3(0.0, 0.28, -0.52), Vector3(24.0, 0.0, 0.0), gunmetal)
				root.add_child(fin)
			_psphere(root, 0.50, Vector3(0.0, 0.34, 0.0), glass_optic)
			_psphere(root, 0.26, Vector3(0.0, 0.34, 0.0), glow_cyan)
			_ptorus(root, 0.44, 0.48, Vector3(0.0, 0.34, 0.0), Vector3(90.0, 0.0, 0.0), beskar)
			_ptorus(root, 0.44, 0.48, Vector3(0.0, 0.34, 0.0), Vector3(90.0, 90.0, 0.0), beskar)

		"turret_pod":
			# Heavy sloped octagonal cupola + ring gear + twin laser cannons + optical dome
			_pcyl(root, 0.54, 0.64, 0.16, Vector3(0.0, 0.04, 0.0), Vector3.ZERO, dark_ti)
			_pcyl(root, 0.42, 0.54, 0.34, Vector3(0.0, 0.28, 0.02), Vector3.ZERO, gunmetal)
			_pbox(root, Vector3(0.36, 0.16, 0.28), Vector3(0.0, 0.46, 0.08), steel)
			_psphere(root, 0.10, Vector3(0.0, 0.52, -0.06), glass_optic)
			for sx in [-0.24, 0.24]:
				_pcyl(root, 0.052, 0.070, 0.42, Vector3(sx, 0.30, -0.26), Vector3(90.0, 0.0, 0.0), dark_ti)
				_pcyl(root, 0.036, 0.046, 1.18, Vector3(sx, 0.30, -0.84), Vector3(90.0, 0.0, 0.0), steel)
				_ptorus(root, 0.036, 0.052, Vector3(sx, 0.30, -1.42), Vector3(90.0, 0.0, 0.0), copper)
				_psphere(root, 0.028, Vector3(sx, 0.30, -1.44), glow_amber)

		"armor_plate":
			# Layered Beskar trauma plates + angled deflectors + rivets + undersuit frame
			_pbox(root, Vector3(0.18, 0.30, 0.44), Vector3(0.0, 0.0, 0.0), dark_ti)
			_pbox_rot(root, Vector3(0.08, 0.24, 0.38), Vector3(-0.075, 0.02, 0.0), Vector3(0.0, 0.0, 12.0), beskar)
			_pbox_rot(root, Vector3(0.08, 0.20, 0.28), Vector3(-0.105, -0.04, 0.0), Vector3(0.0, 0.0, -8.0), steel)
			for rz in [-0.14, 0.0, 0.14]:
				for ry in [-0.08, 0.08]:
					_psphere(root, 0.014, Vector3(-0.125, ry, rz), copper)
			_pbox(root, Vector3(0.03, 0.04, 0.32), Vector3(-0.11, 0.12, 0.0), glow_cyan)

		"jetpack":
			# Mandalorian twin fuel cylinders + central warhead rocket + sculpted harness + angled thruster bells
			_pbox(root, Vector3(0.24, 0.28, 0.045), Vector3(0.0, 0.02, 0.02), dark_ti)
			_pbox(root, Vector3(0.18, 0.20, 0.055), Vector3(0.0, 0.02, 0.015), gunmetal)
			for sx in [-0.115, 0.115]:
				_pcyl(root, 0.064, 0.064, 0.38, Vector3(sx, 0.02, 0.085), Vector3.ZERO, beskar)
				_psphere(root, 0.062, Vector3(sx, 0.21, 0.085), copper)
				_ptorus(root, 0.058, 0.070, Vector3(sx, 0.04, 0.085), Vector3.ZERO, dark_ti)
				# Vectored thruster bell nozzle + flame core
				_pcyl(root, 0.038, 0.064, 0.11, Vector3(sx, -0.21, 0.095), Vector3(-12.0, 0.0, sx * 0.6), gunmetal)
				_pcyl(root, 0.030, 0.046, 0.08, Vector3(sx, -0.26, 0.105), Vector3(-12.0, 0.0, sx * 0.6), glow_amber)
			# Center warhead missile tube & nosecone
			_pcyl(root, 0.046, 0.052, 0.40, Vector3(0.0, 0.08, 0.095), Vector3.ZERO, gunmetal)
			_pcyl(root, 0.008, 0.046, 0.14, Vector3(0.0, 0.35, 0.095), Vector3.ZERO, copper)
			_pbox(root, Vector3(0.26, 0.05, 0.04), Vector3(0.0, 0.10, 0.14), steel)

		"antenna":
			# Articulated Mandalorian ear-cap pivot + tapered stalk + binocular viewfinder + holographic lens
			_pcyl(root, 0.030, 0.034, 0.040, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0), dark_ti)
			_pcyl(root, 0.018, 0.022, 0.046, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0), copper)
			_pcyl(root, 0.008, 0.012, 0.28, Vector3(0.0, 0.14, 0.0), Vector3.ZERO, beskar)
			_pbox(root, Vector3(0.095, 0.034, 0.052), Vector3(-0.042, 0.28, -0.010), gunmetal)
			_pbox(root, Vector3(0.072, 0.016, 0.012), Vector3(-0.048, 0.28, -0.036), glow_cyan)
			_psphere(root, 0.010, Vector3(-0.086, 0.28, -0.010), glow_amber)

		"core_blue":
			_build_energy_core(root, dark_ti, steel, copper, glow_cyan)
		"core_amber":
			_build_energy_core(root, dark_ti, steel, copper, glow_amber)
		"core_green":
			_build_energy_core(root, dark_ti, steel, copper, glow_green)
		"core_amber_upright":
			# Lies along a vertical saber hilt instead of along a -Z barrel
			_build_energy_core(root, dark_ti, steel, copper, glow_amber)
			root.rotation_degrees.x = 90.0
		"gas_filter":
			# Two big screw-in canisters on the cheeks, a snout with the breathing valve between them, hoses to the back
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.07, 0.07, 0.075)
			rubber.roughness = 0.9
			var paint := StandardMaterial3D.new()
			paint.albedo_color = Color(0.62, 0.42, 0.13)
			paint.metallic = 0.25
			paint.roughness = 0.55
			if template_id == "mando_tvisor":
				var metal := _mando_metal()
				if metal != null:
					paint = metal
					copper = metal
					steel = gunmetal  # the insert stays dark
			_pcyl(root, 0.030, 0.042, 0.055, Vector3(0.0, 0.0, -0.012), Vector3(-90.0, 0.0, 0.0), rubber, 20)
			_pcyl(root, 0.027, 0.031, 0.016, Vector3(0.0, 0.0, -0.044), Vector3(-90.0, 0.0, 0.0), gunmetal, 20)
			_ptorus(root, 0.022, 0.030, Vector3(0.0, 0.0, -0.051), Vector3(90.0, 0.0, 0.0), copper)
			for y in [-0.012, -0.004, 0.004, 0.012]:
				_pbox(root, Vector3(0.034, 0.0035, 0.006), Vector3(0.0, y, -0.053), steel)
			for side: float in [-1.0, 1.0]:
				var can := Node3D.new()
				can.position = Vector3(side * 0.058, -0.014, -0.004)
				can.rotation_degrees = Vector3(-14.0, -side * 42.0, 0.0)
				root.add_child(can)  # its own -Z points away from the face
				_pcyl(can, 0.021, 0.025, 0.030, Vector3(0.0, 0.0, 0.006), Vector3(-90.0, 0.0, 0.0), rubber, 18)
				_pcyl(can, 0.037, 0.037, 0.046, Vector3(0.0, 0.0, -0.030), Vector3(-90.0, 0.0, 0.0), paint, 24)
				for rz in [-0.009, -0.030, -0.051]:
					_ptorus(can, 0.033, 0.0395, Vector3(0.0, 0.0, rz), Vector3(90.0, 0.0, 0.0), gunmetal)
				_pcyl(can, 0.031, 0.036, 0.008, Vector3(0.0, 0.0, -0.057), Vector3(-90.0, 0.0, 0.0), steel, 24)
				for hole in 7:
					var a: float = float(hole) * TAU / 6.0
					var at := Vector3.ZERO if hole == 6 else Vector3(cos(a), sin(a), 0.0) * 0.019
					_pcyl(can, 0.0062, 0.0062, 0.004, at + Vector3(0.0, 0.0, -0.0605), Vector3(90.0, 0.0, 0.0), dark_ti, 10)
				_psphere(can, 0.0048, Vector3(0.0, 0.040, -0.020), glow_green, 8)
				_pbox(can, Vector3(0.012, 0.007, 0.016), Vector3(0.0, 0.0375, -0.020), dark_ti)
				# Ribbed hose along the jaw
				for i in 22:
					var t: float = float(i) / 21.0
					_psphere(root, 0.0125 if i % 2 == 0 else 0.0108, Vector3(side * lerpf(0.060, 0.120, sin(t * PI * 0.5)), lerpf(-0.030, -0.012, t), lerpf(0.004, 0.125, t)), rubber, 10)
	return root


static func sgn_f(v: float) -> float:
	return 1.0 if v >= 0.0 else -1.0


static func _build_thruster_pair(root: Node3D, body_mat: Material, trim_mat: Material, dark_mat: Material, copper_mat: Material, glow_mat: Material, sc: float) -> void:
	_pbox(root, Vector3(0.92 * sc, 0.10 * sc, 0.36 * sc), Vector3(0.0, 0.02, -0.08), dark_mat)
	for sx in [-0.42 * sc, 0.42 * sc]:
		_pcyl(root, 0.155 * sc, 0.145 * sc, 0.78 * sc, Vector3(sx, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), body_mat)
		_ptorus(root, 0.135 * sc, 0.175 * sc, Vector3(sx, 0.0, -0.34 * sc), Vector3(90.0, 0.0, 0.0), trim_mat)
		_ptorus(root, 0.132 * sc, 0.168 * sc, Vector3(sx, 0.0, 0.05 * sc), Vector3(90.0, 0.0, 0.0), copper_mat)
		_pcyl(root, 0.132 * sc, 0.165 * sc, 0.20 * sc, Vector3(sx, 0.0, 0.42 * sc), Vector3(90.0, 0.0, 0.0), dark_mat)
		_pcyl(root, 0.095 * sc, 0.118 * sc, 0.22 * sc, Vector3(sx, 0.0, 0.50 * sc), Vector3(90.0, 0.0, 0.0), glow_mat)
		_pbox(root, Vector3(0.03 * sc, 0.22 * sc, 0.46 * sc), Vector3(sx, 0.12 * sc, 0.02), trim_mat)


static func _build_energy_core(root: Node3D, dark_mat: Material, steel_mat: Material, copper_mat: Material, glow_mat: Material) -> void:
	_pcyl(root, 0.017, 0.017, 0.068, Vector3(0.0, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), glow_mat)
	for rz in [-0.034, 0.034]:
		_pcyl(root, 0.023, 0.023, 0.012, Vector3(0.0, 0.0, rz), Vector3(90.0, 0.0, 0.0), steel_mat)
	_ptorus(root, 0.017, 0.021, Vector3(0.0, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), copper_mat)
	for ai in 3:
		var a: float = float(ai) * TAU / 3.0
		_pbox(root, Vector3(0.005, 0.005, 0.064), Vector3(cos(a) * 0.021, sin(a) * 0.021, 0.0), dark_mat)


static func _pbox(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)


static func _pbox_rot(parent: Node3D, sz: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)


static func _pcyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, rot_deg: Vector3, mat: Material, segs: int = 14) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)


static func _psphere(parent: Node3D, r: float, pos: Vector3, mat: Material, segs: int = 14) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = 8
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	parent.add_child(mi)


static func _ptorus(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 14
	tm.ring_segments = 8
	tm.material = mat
	mi.mesh = tm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
