class_name KessaraPlaces
extends RefCounted

# Every Mos Vespera position that more than one system relies on (city builder, prompts,
# missions, intro cutscene, map, tests). Move something here and everything follows.
# "<name>_yaw" is that place's facing in degrees.

const OLD_CITY: Dictionary = {
	# Player
	"hero_spawn": Vector3(0.0, 0.15, 7.5),
	"coop_spawn": Vector3(1.8, 0.15, 7.5),
	"exile_quarters_spawn": Vector3(10.8, 0.25, -1.5),
	"pad_respawn": Vector3(17.5, 0.25, 10.5),

	# Ships and speeders
	"pad_center": Vector3(26.0, 0.0, 10.5),
	"pad_center_yaw": -18.0,
	"pad_ship": Vector3(26.8, 0.12, 10.6),
	"pad_ship_yaw": -64.0,
	"shipyard_terminal": Vector3(18.5, 0.0, 9.0),
	"capital_dock": Vector3(-190.0, 0.0, 220.0),
	"capital_terminal": Vector3(-270.0, 0.9, 182.0),
	"speeder_terminal": Vector3(-8.8, 0.0, 14.0),
	"speeder_bay": Vector3(-6.0, 0.85, 16.4),
	"speeder_terminal_north": Vector3(6.8, 0.0, -14.8),
	"speeder_bay_north": Vector3(10.5, 0.85, -16.5),
	"speeder_bay_yaw": -90.0,

	# Stations
	"workbench": Vector3(3.6, 0.0, 2.2),
	"workbench_yaw": -52.0,
	"mission_table": Vector3(-3.8, 0.0, -4.2),
	"mission_table_yaw": 0.0,
	"slicing_terminal": Vector3(-12.8, 0.0, 10.6),
	"slicing_terminal_yaw": 0.0,
	"sabacc": Vector3(-12.3, 0.0, 5.1),
	"bounties": Vector3(-10.7, 0.0, -2.7),
	"bar": Vector3(-17.4, 0.08, 1.5),
	"shrine": Vector3(-32.0, 0.0, -34.0),
	# Market booths
	"vendor": Vector3(5.2, 0.0, 6.2),
	"vendor_yaw": 140.0,
	"munitions_stall": Vector3(10.8, 0.0, 6.2),
	"munitions_stall_yaw": 115.0,
	"food_stall": Vector3(7.4, 0.0, 1.4),
	"food_stall_yaw": 96.0,
	"black_market": Vector3(-10.2, 0.0, 12.2),
	"black_market_yaw": -18.0,
	"curio_stall": Vector3(-11.4, 2.48, -17.6),
	"curio_stall_yaw": 12.0,
	"shipyard_broker": Vector3(13.8, 0.0, 10.6),
	"shipyard_broker_yaw": 165.0,

	# Buildings
	"cantina": Vector3(-13.5, 0.0, 1.5),
	"cantina_yaw": -90.0,
	"exile_quarters": Vector3(11.0, 0.0, -1.5),
	"exile_quarters_yaw": 96.0,
	"house_terrace": Vector3(-14.6, 2.48, -14.2),
	"house_terrace_yaw": -28.0,
	"house_west": Vector3(-19.4, 0.0, 14.8),
	"house_west_yaw": -120.0,
	"house_east": Vector3(11.2, 0.0, -10.8),
	"house_east_yaw": 75.0,

	# Things to collect. Order matters: co-op and mission code count them by index.
	"vaporators": [Vector3(11.5, 0.0, -14.8), Vector3(-18.5, 0.0, -24.0)],
	"vaporator_yaws": [25.0, -40.0],
	"crate_bazaar": Vector3(6.8, 0.0, 8.6),
	"crate_canyon": Vector3(-7.6, 0.0, -21.0),
	"crate_imperial": Vector3(9.4, 0.0, -24.5),
	"crate_docking": Vector3(16.8, 0.0, -1.2),
	"resource_durasteel": Vector3(-9.5, 0.0, -14.0),
	"resource_circuits": Vector3(14.5, 0.0, -16.0),
	"resource_tibanna": Vector3(-22.0, 0.0, -18.0),
	"resource_durasteel_west": Vector3(-18.0, 0.0, 14.0),
	# Loose props the Force can move (co-op id = index, so never reorder)
	"force_props": [
		Vector3(3.2, 0.7, 5.4), Vector3(4.3, 0.7, 5.6), Vector3(-3.8, 0.7, 6.2), Vector3(-4.6, 0.7, 6.5),
		Vector3(-2.4, 0.7, 2.8), Vector3(14.5, 0.7, 8.2), Vector3(15.6, 0.7, 11.2), Vector3(19.2, 0.7, 12.0),
		Vector3(-6.8, 0.7, 12.0), Vector3(0.8, 0.7, -3.2), Vector3(2.2, 0.7, -3.6), Vector3(11.0, 0.7, 6.2),
	],

	# People, by display name. "patrol" points are offsets from "pos".
	"npcs": {
		"Moisture Trader": {"pos": Vector3(2.5, 0.08, 3.0), "patrol": [Vector3.ZERO, Vector3(-5.0, 0, -2.0), Vector3(-4.0, 0, 5.0), Vector3(1.5, 0, 6.0)]},
		"Twi'lek Pathfinder": {"pos": Vector3(-1.8, 0.08, -2.5), "patrol": [Vector3.ZERO, Vector3(4.2, 0, -3.8), Vector3(6.8, 0, 1.4), Vector3(-0.5, 0, 4.2)]},
		"Desert Citizen": {"pos": Vector3(6.2, 0.08, -4.2), "patrol": [Vector3.ZERO, Vector3(-4.5, 0.0, 2.0), Vector3(0.5, 0.0, 5.2)]},
		"Starport Courier": {"pos": Vector3(-6.4, 0.08, 8.2), "patrol": [Vector3.ZERO, Vector3(5.2, 0.0, -3.4), Vector3(2.4, 0.0, 2.8)]},
		"R4-K7": {"pos": Vector3(2.8, 0.08, 10.2), "patrol": [Vector3.ZERO, Vector3(-4.2, 0, -2.5), Vector3(1.8, 0, -6.5), Vector3(5.2, 0, -2.0)]},
		"GNK-7": {"pos": Vector3(1.2, 0.08, -2.4), "patrol": [Vector3.ZERO, Vector3(6.5, 0, -1.0), Vector3(6.0, 0, -5.5), Vector3(-1.5, 0, -4.5)]},
		"Canyon Watcher": {"pos": Vector3(12.2, -1.24, 23.6), "yaw": -130.0},
		"Rim Outfitter": {"pos": Vector3(8.5, -1.24, 24.0), "yaw": -155.0},
		"Upper Terrace Trader": {"pos": Vector3(-7.6, 2.55, -8.5), "yaw": -35.0},
		"Bazaar Grocer": {"pos": Vector3(4.6, 0.08, 5.2), "yaw": 140.0},
		"Cantina Barkeep": {"pos": Vector3(-17.4, 0.08, 1.5), "yaw": 90.0},
		"Bounty Scout": {"pos": Vector3(-12.2, 0.08, -0.8), "yaw": 180.0},
		"Corellian Gambler": {"pos": Vector3(-14.6, 0.08, 4.6), "yaw": 45.0},
	},

	# Mission waypoints that point at a person or crate rather than a station
	"mission_first_contact": Vector3(8.5, -1.2, 24.0),

	# Intro cutscene: per shot from_pos, to_pos, look_from, look_to
	"intro_shots": [
		[Vector3(-28.0, 24.0, 34.0), Vector3(-6.0, 17.5, 28.0), Vector3(0.0, 3.0, -4.0), Vector3(2.0, 2.5, -2.0)],
		[Vector3(-16.0, 9.5, 24.0), Vector3(14.0, 8.2, 22.0), Vector3(0.0, 2.2, 2.0), Vector3(2.0, 2.0, -2.0)],
		[Vector3(38.0, 16.0, 32.0), Vector3(52.0, 19.0, 10.0), Vector3(18.0, 2.0, 6.0), Vector3(12.0, 2.0, -2.0)],
		[Vector3(20.0, 6.5, 4.0), Vector3(14.5, 3.2, -0.4), Vector3(11.0, 1.8, -1.5), Vector3(11.0, 1.6, -1.5)],
	],
}

# Mos Vespera after the painted map. y 0 = lower town, 5 = terrace and north yard, -2.6 = overlook.
# The buildings themselves come from tools/blender_scripts/kessara/build_city.py; keep both in step.
const NEW_CITY: Dictionary = {
	"hero_spawn": Vector3(-6.0, 0.2, 19.0),
	"coop_spawn": Vector3(-4.2, 0.2, 19.0),
	"exile_quarters_spawn": Vector3(-5.6, 0.25, 33.0),
	"pad_respawn": Vector3(20.6, 0.25, 1.5),

	"pad_center": Vector3(31.5, 0.0, 1.5),
	"pad_center_yaw": 0.0,
	"pad_ship": Vector3(32.0, 0.1, 1.5),
	"pad_ship_yaw": 155.0,
	"shipyard_terminal": Vector3(20.0, 0.0, 5.0),
	"capital_dock": Vector3(-190.0, 0.0, 220.0),
	"capital_terminal": Vector3(-270.0, 0.9, 182.0),
	"speeder_terminal": Vector3(-44.0, 0.0, 23.2),
	"speeder_bay": Vector3(-49.0, 0.85, 26.5),
	"speeder_terminal_north": Vector3(-6.4, 5.0, -38.6),
	"speeder_bay_north": Vector3(-10.0, 5.85, -36.4),
	"speeder_bay_yaw": 90.0,

	"workbench": Vector3(-14.6, 0.0, 9.2),
	"workbench_yaw": 104.0,
	"mission_table": Vector3(-1.8, 0.0, 9.8),
	"mission_table_yaw": 0.0,
	"slicing_terminal": Vector3(-8.7, 0.0, -3.3),
	"slicing_terminal_yaw": 180.0,
	"sabacc": Vector3(-27.4, 0.0, 21.2),
	"bounties": Vector3(-27.5, 0.0, 29.4),
	"bar": Vector3(-31.4, 0.0, 22.4),
	"shrine": Vector3(-78.0, 1.9, -112.0),
	"vendor": Vector3(-13.5, 0.0, 26.8),
	"munitions_stall": Vector3(7.9, 0.0, -1.45),
	"food_stall": Vector3(-10.5, 0.0, 2.2),
	"black_market": Vector3(-39.0, 0.0, 17.4),
	"curio_stall": Vector3(2.9, 0.0, -2.3),
	"shipyard_broker": Vector3(8.1, 0.0, 6.0),

	"cantina": Vector3(-29.0, 0.0, 24.5),
	"cantina_yaw": 90.0,
	"exile_quarters": Vector3(-5.5, 0.0, 33.0),
	"exile_quarters_yaw": -90.0,
	"house_terrace": Vector3(-25.0, 5.0, 3.0),
	"house_terrace_yaw": 90.0,
	"house_west": Vector3(-44.0, 0.0, 42.0),
	"house_west_yaw": 180.0,
	"house_east": Vector3(4.5, 5.0, -37.5),
	"house_east_yaw": -90.0,

	"vaporators": [Vector3(-20.5, 5.0, -33.0), Vector3(-30.0, 5.0, -12.0)],
	"vaporator_yaws": [25.0, -40.0],
	"crate_bazaar": Vector3(-16.2, 0.0, 21.6),
	"crate_canyon": Vector3(-12.6, 5.0, -41.6),
	"crate_imperial": Vector3(7.6, 5.0, -33.0),
	"crate_docking": Vector3(21.4, 0.0, -2.6),
	"resource_durasteel": Vector3(-2.0, 5.0, -34.0),
	"resource_circuits": Vector3(-33.0, 5.0, -20.0),
	"resource_tibanna": Vector3(18.4, -2.6, 29.0),
	"resource_durasteel_west": Vector3(-49.0, 0.0, 36.0),
	"force_props": [
		Vector3(-11.6, 0.15, 12.0), Vector3(-10.6, 0.15, 12.8), Vector3(-7.6, 0.15, 0.6), Vector3(-7.0, 0.15, -0.3),
		Vector3(-1.9, 0.15, 5.8), Vector3(22.4, 0.15, 7.0), Vector3(24.4, 0.15, -4.2), Vector3(40.0, 0.15, 8.0),
		Vector3(-17.0, 0.15, 30.4), Vector3(-20.6, 0.15, 37.8), Vector3(-19.4, 0.15, 37.4), Vector3(-0.4, 0.15, 0.4),
	],

	"npcs": {
		"Moisture Trader": {"pos": Vector3(-3.0, 0.08, 6.5), "patrol": [Vector3.ZERO, Vector3(-4.0, 0, -3.5), Vector3(-4.5, 0, 5.0), Vector3(1.5, 0, -6.0)]},
		"Twi'lek Pathfinder": {"pos": Vector3(-4.6, 0.08, 28.4), "patrol": [Vector3.ZERO, Vector3(-5.0, 0, -5.2), Vector3(-9.0, 0, -10.0), Vector3(-2.0, 0, -8.0)]},
		"Desert Citizen": {"pos": Vector3(-20.0, 0.08, 33.4), "patrol": [Vector3.ZERO, Vector3(-10.0, 0.0, 0.4), Vector3(-5.0, 0.0, 4.0)]},
		"Starport Courier": {"pos": Vector3(-40.0, 0.08, 27.0), "patrol": [Vector3.ZERO, Vector3(-4.4, 0.0, 1.0), Vector3(-5.6, 0.0, 8.0)]},
		"R4-K7": {"pos": Vector3(-3.0, 0.08, 15.0), "patrol": [Vector3.ZERO, Vector3(-4.4, 0, -1.2), Vector3(-6.0, 0, 6.0), Vector3(-1.0, 0, 3.0)]},
		"GNK-7": {"pos": Vector3(3.0, 0.08, 0.8), "patrol": [Vector3.ZERO, Vector3(-5.0, 0, 1.0), Vector3(-4.2, 0, -2.0), Vector3(4.2, 0, 1.0)]},
		"Canyon Watcher": {"pos": Vector3(16.4, -2.52, 23.2), "yaw": 60.0},
		"Rim Outfitter": {"pos": Vector3(7.4, -2.52, 21.0), "yaw": -90.0},
		"Upper Terrace Trader": {"pos": Vector3(-21.2, 5.08, 8.9), "yaw": 120.0},
		"Bazaar Grocer": {"pos": Vector3(-8.9, 0.08, -0.9), "yaw": 58.0},
		"Cantina Barkeep": {"pos": Vector3(-33.0, 0.08, 24.5), "yaw": 90.0},
		"Bounty Scout": {"pos": Vector3(-25.0, 0.08, 28.4), "yaw": -140.0},
		"Corellian Gambler": {"pos": Vector3(-28.9, 0.08, 19.6), "yaw": 40.0},
	},

	"mission_first_contact": Vector3(7.4, -2.5, 21.0),

	"intro_shots": [
		[Vector3(-44.0, 30.0, 66.0), Vector3(-24.0, 20.0, 54.0), Vector3(-2.0, 4.0, 2.0), Vector3(0.0, 4.0, 0.0)],
		[Vector3(-14.0, 7.5, 34.0), Vector3(1.0, 6.0, 27.0), Vector3(-5.0, 2.5, 4.0), Vector3(-3.0, 3.5, -4.0)],
		[Vector3(60.0, 15.0, 32.0), Vector3(66.0, 13.0, 4.0), Vector3(30.0, 1.0, 1.5), Vector3(22.0, 2.0, 0.0)],
		[Vector3(-17.0, 6.0, 27.5), Vector3(-11.6, 2.2, 32.6), Vector3(-5.5, 1.8, 33.0), Vector3(-5.5, 1.5, 33.0)],
	],
}

# false brings back the whole old Kessara: city, terrain, region centres and light.
const USE_NEW := true
const CITY: Dictionary = NEW_CITY if USE_NEW else OLD_CITY

# Mission spots near the city, built by the mission code. x, z in metres; ground height comes from
# KessaraTerrainBuilder.sample_height(). Scenery must stay out of these circles.
const MISSION_SPOTS: Dictionary = {
	"mission_escape_pod": {"pos": Vector2(-30.0, 88.0), "radius": 8.0},
	"mission_relay_mast_a": {"pos": Vector2(18.0, -104.0), "radius": 5.0},
	"mission_relay_mast_b": {"pos": Vector2(-88.0, -40.0), "radius": 5.0},
	"mission_crystal_1": {"pos": Vector2(-14.0, -74.0), "radius": 2.0},
	"mission_crystal_2": {"pos": Vector2(-38.0, -82.0), "radius": 2.0},
	"mission_crystal_3": {"pos": Vector2(-60.0, -98.0), "radius": 2.0},
}

# On the floor of the canyon, under the gas: the old miners' air posts [x/z, yaw], see CanyonGas
const AIR_POSTS: Array = [[Vector2(29.0, -22.0), 150.0], [Vector2(50.0, -68.0), 150.0], [Vector2(66.0, -113.0), 180.0], [Vector2(36.0, -203.0), 200.0]]
const CANYON_POD := Vector2(60.0, -166.0)
const CANYON_SHELTER := Vector2(17.0, -214.0)

# Outer mission spots: keep fairly flat and free of large props.
const RESERVED_SPOTS: Dictionary = {
	"crashed_transport": {"pos": Vector2(-240.0, 30.0), "radius": 28.0},
	"raider_speeder_camp": {"pos": Vector2(-130.0, 450.0), "radius": 22.0, "gentle_radius": 150.0},  # test-ride track around it
	"raider_sweep_a": {"pos": Vector2(-420.0, -150.0), "radius": 20.0},
	"raider_sweep_b": {"pos": Vector2(405.0, -115.0), "radius": 20.0},
	"raider_sweep_c": {"pos": Vector2(300.0, 180.0), "radius": 20.0},
	"distress_beacon_a": {"pos": Vector2(390.0, -210.0), "radius": 14.0},
	"distress_beacon_b": {"pos": Vector2(-570.0, 390.0), "radius": 14.0},
	"distress_beacon_c": {"pos": Vector2(600.0, 570.0), "radius": 14.0},
}

# Bantha herder Jorru: the camp, and where the massiffs have cornered the lost calf
const HERDER_CAMP := Vector2(-150.0, -125.0)
const LOST_CALF := Vector2(-168.0, -326.0)

# Speeder spawner of every smaller place: label, middle of the parking plate (x, z). The terminal stands beside it.
const SPEEDER_STOPS: Dictionary = {
	"crimson_mesa": ["Crimson Mesa", Vector2(-363.0, -392.0)],
	"dune_oasis": ["Dune Oasis", Vector2(337.0, -308.0)],
	"shrine_north": ["Whispering Sanctuary", Vector2(23.0, -513.0)],
	"great_gorge": ["Great Sunken Gorge", Vector2(547.0, 196.0)],
	"imp_bunker": ["Imperial Ridge", Vector2(284.0, 477.0)],
	"bone_dunes": ["Bone Dunes", Vector2(-339.0, 324.0)],
	"watchtower": ["Windsteppes Watchtower", Vector2(-385.0, 74.0)],
	"capital_drydock": ["Capital Drydock", Vector2(-252.0, 146.0)],
}
const SPEEDER_STOP_TERMINAL := Vector3(4.3, 0.0, 1.0)

# Story waypoints in the outer regions
const OLD_OUTER: Dictionary = {
	"gorge_raiders": Vector3(420.0, -11.5, 40.0),
	"gorge_salvage": Vector3(424.0, -11.5, 46.0),
	"bunker": Vector3(320.0, 10.5, 380.0),
	"bunker_cache": Vector3(304.0, 10.5, 386.0),
}
const NEW_OUTER: Dictionary = {
	"gorge_raiders": Vector3(550.0, -20.0, 250.0),
	"gorge_salvage": Vector3(554.0, -20.0, 256.0),
	"bunker": Vector3(310.0, 22.0, 470.0),
	"bunker_cache": Vector3(294.0, 22.0, 476.0),
}
const OUTER: Dictionary = NEW_OUTER if USE_NEW else OLD_OUTER

# Camps of the people who live from hunting; the animals keep out of the radius. Who lives there: kessara_camps.gd
const HUNTER_CAMPS: Dictionary = {
	"ridgefire": {"pos": Vector2(-320.0, -110.0), "yaw": 0.0, "name": "Ridgefire Camp", "radius": 20.0},
	"longsled": {"pos": Vector2(194.0, -234.0), "yaw": 0.0, "name": "Longsled Camp", "radius": 20.0},
}


# True inside any mission or reserved circle (grown by pad), across the world wrap.
static func is_reserved(x: float, z: float, pad: float = 0.0) -> bool:
	for group: Dictionary in [MISSION_SPOTS, RESERVED_SPOTS]:
		for spot: Dictionary in group.values():
			var p: Vector2 = spot["pos"]
			var d := Vector2(wrapf(x - p.x, -720.0, 720.0), wrapf(z - p.y, -720.0, 720.0))
			if d.length() < float(spot["radius"]) + pad:
				return true
	return false
