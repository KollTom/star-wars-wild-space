class_name VireliaPlaces
extends RefCounted

# Every Virelia position that more than one system relies on (world builder, missions, map, tests).
# x and z in metres; the height comes from VireliaTerrainBuilder.sample_height(), except where noted.
# Move something here together with its model in tools/blender_scripts/virelia/build_places.py.

# Where missions play today. The ground there is level and stays free of scenery.
const MISSION_SITES: Dictionary = {
	"poachers": Vector2(-180.0, -150.0),  # glade of the poachers' camp, radius 34
}

# Level, free spots kept for further missions: position and free radius
const MISSION_SPOTS: Dictionary = {
	"temple_shrine": [Vector2(0.0, -20.5), 5.0],        # height 5.0: terrace of the temple, before its gate
	"city_market": [Vector2(-3.0, 23.0), 6.0],
	"city_gate": [Vector2(-36.0, 50.0), 7.0],           # outside the gate
	"mistwood_square": [Vector2(-284.0, -236.0), 9.0],  # ground of the tree village
	"mistwood_market": [Vector2(-273.0, -248.0), 3.0],  # height 16.2: deck of the market tree
	"lagoon_pier": [Vector2(274.0, -238.0), 3.0],       # height 1.6
	"lagoon_shore": [Vector2(285.0, -213.0), 6.0],
	"monolith_circle": [Vector2(-30.0, -482.0), 14.0],
	"terraces_market": [Vector2(390.0, 96.0), 5.0],     # height 7.5
	"terraces_manor": [Vector2(384.0, 78.0), 6.0],
	"terraces_quay": [Vector2(440.0, 140.0), 6.0],
	"vault_floor": [Vector2(-350.0, 330.0), 6.0],       # height -19.4, the lowest floor, under 5.6 m of water
	"vault_ledge": [Vector2(-338.0, 291.8), 3.5],       # height -6.3, upper terrace before the treasure hall
	"vault_treasure": [Vector2(-329.6, 279.6), 3.0],    # height -6.2, inside the treasure hall in the rock
	"vault_camp": [Vector2(-341.0, 388.0), 6.0],        # poachers' camp on the rim
	"observatory": [Vector2(270.0, 370.0), 18.0],       # height 35, the crystal stands in the middle (radius 5)
	"vista_pool": [Vector2(-368.5, 561.0), 3.5],        # hidden meditation place
	"vista_pad": [Vector2(-324.0, 568.0), 6.0],         # small landing deck, height 7.2
	"great_fall": [Vector2(62.0, -290.0), 6.0],         # foot of the great waterfall
	"south_cliffs": [Vector2(60.0, 470.0), 10.0],
}

const VAULT_WATER := -13.8  # surface; heroes walk on the floors below it at -16 and -19.5 and can breathe there

# What a hero uses in Sylvan Spire: the plaza lies at 0, the houses in the north at 2.6, the temple terrace at 5
const CITY: Dictionary = {
	"sabacc": Vector3(27.0, 0.0, 24.0),
	"vendor": Vector3(-15.0, 0.0, 19.5),
	"food_stall": Vector3(-8.0, 0.0, 23.5),
	"munitions_stall": Vector3(0.5, 0.0, 26.0),
	"shipyard_broker": Vector3(43.0, 0.0, 8.0),
	"bounties": Vector3(24.0, 0.0, 2.0),
	"wardrobe_plaza": Vector3(-24.0, 0.0, 6.0),
	"slicing_terminal": Vector3(33.0, 0.0, 16.0),
	"mission_table": Vector3(0.0, 0.0, 14.5),
	"terminal": Vector3(47.0, 0.0, 14.0),
	"workbench": Vector3(-28.0, 0.0, 14.0),
	"shrine": Vector3(0.0, 5.0, -20.5),
	"hero_spawn": Vector3(9.0, 0.2, 15.0),
	"pad": Vector3(90.0, 0.0, 38.0),            # landing platform, radius 14
	"pad_respawn": Vector3(78.5, 0.2, 32.0),
}

# Market stands and boards are part of the city model; this is where each one is, for its highlight: middle on the floor, yaw, size
const BOOTHS: Dictionary = {
	"vendor": [Vector3(-15.0, 0.0, 19.5), -155.0, Vector3(4.9, 3.2, 3.6)],
	"food_stall": [Vector3(-8.0, 0.0, 23.5), -165.0, Vector3(4.9, 3.2, 3.6)],
	"munitions_stall": [Vector3(0.5, 0.0, 26.0), 180.0, Vector3(4.9, 3.2, 3.6)],
	"shipyard_broker": [Vector3(43.0, 0.0, 8.0), -90.0, Vector3(4.7, 3.5, 3.0)],
	"bounties": [Vector3(24.0, 0.0, 1.4), 0.0, Vector3(3.6, 3.6, 1.6)],
	"sabacc": [Vector3(27.0, 0.0, 24.0), 0.0, Vector3(4.0, 1.5, 4.0)],
}

# Houses one can walk into. pos: on the ground before the door, yaw: where somebody looks who walks out (0 = +z),
# floors: heights of the floors, spots: good places for people inside: name, what they do there, position, yaw.
# Written by tools/blender_scripts/virelia/doors.py; don't edit it by hand.
const DOORS: Dictionary = {
	"temple": {
		"name": "Temple of Sylvan Spire", "pos": Vector3(1.0, 5.0, -23.4), "yaw": 0.0,
		"floors": [5.6, 11.2, 17.1, 22.0, 27.7],
		"spots": [
			["Book of names", "stand", Vector3(-5.1, 5.6, -33.3), -90.0],
			["Cushion at the children's table", "sit", Vector3(-2.6, 5.6, -31.12), -107.2],
			["Cushion at the children's table", "sit", Vector3(-4.37, 5.6, -30.75), 132.8],
			["Cushion at the children's table", "sit", Vector3(-3.83, 5.6, -32.33), 12.8],
			["Bench of the survivors' table", "sit", Vector3(4.89, 5.6, -32.2), 90.0],
			["Bench of the survivors' table", "sit", Vector3(4.89, 5.6, -31.1), 90.0],
			["Bench of the survivors' table", "sit", Vector3(4.89, 5.6, -30.0), 90.0],
			["Bench of the survivors' table", "sit", Vector3(6.61, 5.6, -32.2), -90.0],
			["Bench of the survivors' table", "sit", Vector3(6.61, 5.6, -31.1), -90.0],
			["Bench of the survivors' table", "sit", Vector3(6.61, 5.6, -30.0), -90.0],
			["Temple kitchen", "work", Vector3(9.4, 5.6, -30.7), 90.0],
			["Bunks of the survivors", "lie", Vector3(9.6, 5.6, -38.3), 90.0],
			["Before the crystal", "stand", Vector3(1.0, 5.6, -32.4), 180.0],
			["Before the nine", "stand", Vector3(-1.6, 5.6, -41.6), 180.0],
			["At the empty tenth place", "stand", Vector3(9.2, 5.6, -41.6), 180.0],
			["Gallery", "stand", Vector3(9.9, 11.2, -29.6), 180.0],
			["Pilgrims' chest", "use", Vector3(10.5, 11.2, -29.1), -90.0],
			["Stool at the reading table", "sit", Vector3(-0.6, 17.1, -35.05), 0.0],
			["Stool at the reading table", "sit", Vector3(-0.6, 17.1, -33.15), 180.0],
			["Stool at the reading table", "sit", Vector3(1.35, 17.1, -35.05), 0.0],
			["Stool at the reading table", "sit", Vector3(1.35, 17.1, -33.15), 180.0],
			["Book of arrivals", "work", Vector3(3.23, 17.1, -34.5), 120.0],
			["Shelves of the archive", "work", Vector3(-4.4, 17.1, -32.8), -90.0],
			["Walk of books", "work", Vector3(1.1, 22.0, -39.9), 180.0],
			["Guest bed", "use", Vector3(-1.5, 27.7, -34.4), -90.0],
			["The laid table", "sit", Vector3(3.55, 27.7, -34.4), 90.0],
			["Gift for whoever arrives", "use", Vector3(4.4, 27.7, -33.4), -90.0],
			["Balcony of the spire", "stand", Vector3(1.0, 27.83, -32.4), 0.0],
		],
	},
	"canopy_inn": {
		"name": "The Inn under the Tree", "pos": Vector3(-29.35, 2.75, -24.43), "yaw": 35.0,
		"floors": [2.85],
		"spots": [
			["Stool at the bar", "sit", Vector3(-31.38, 2.85, -31.86), -145.0],
			["Stool at the bar", "sit", Vector3(-30.48, 2.85, -32.49), -145.0],
			["Stool at the bar", "sit", Vector3(-29.5, 2.85, -33.18), -145.0],
			["Behind the bar", "work", Vector3(-31.26, 2.85, -33.96), 35.0],
			["Stool at the card table", "sit", Vector3(-27.51, 2.85, -31.42), -83.6],
			["Stool at the card table", "sit", Vector3(-28.64, 2.85, -30.15), -173.6],
			["Stool at the card table", "sit", Vector3(-29.81, 2.85, -30.98), 96.4],
			["Stool at the card table", "sit", Vector3(-28.69, 2.85, -32.26), 6.4],
			["Bench of the inn", "sit", Vector3(-35.37, 2.85, -30.41), -145.0],
			["Bench of the inn", "sit", Vector3(-34.88, 2.85, -30.75), -145.0],
			["Bench of the inn", "sit", Vector3(-34.39, 2.85, -31.1), -145.0],
			["Travellers' shelf", "use", Vector3(-30.28, 2.85, -29.5), 35.0],
			["Before the fire", "stand", Vector3(-33.46, 2.85, -29.25), -55.0],
		],
	},
	"childrens_house": {
		"name": "Children's House", "pos": Vector3(-35.62, 0.0, 18.58), "yaw": 62.0,
		"floors": [0.1],
		"spots": [
			["Children's beds", "lie", Vector3(-40.71, 0.1, 12.17), -118.0],
			["Shelf of the forty pairs of shoes", "stand", Vector3(-43.79, 0.1, 14.78), -118.0],
			["Cushion at the drawing table", "sit", Vector3(-42.22, 0.1, 17.26), 152.0],
			["Cushion at the drawing table", "sit", Vector3(-41.19, 0.1, 17.01), -147.4],
			["Cushion at the drawing table", "sit", Vector3(-40.76, 0.1, 16.22), -88.6],
			["Cushion at the drawing table", "sit", Vector3(-41.14, 0.1, 15.23), -28.0],
			["Toy starship", "work", Vector3(-39.21, 0.1, 13.82), -143.0],
			["Toy chest", "use", Vector3(-38.62, 0.1, 11.87), 152.0],
		],
	},
	"lantern_workshop": {
		"name": "Lantern Workshop", "pos": Vector3(23.79, 0.0, 25.88), "yaw": -164.0,
		"floors": [0.1],
		"spots": [
			["Glass furnace", "work", Vector3(21.01, 0.1, 34.27), -74.0],
			["Stool at the work table", "sit", Vector3(24.92, 0.1, 32.58), 16.0],
			["Stool at the work table", "sit", Vector3(23.57, 0.1, 32.97), 16.0],
			["Workbench of the lantern maker", "work", Vector3(26.72, 0.1, 30.14), -164.0],
			["Shelves of finished lanterns", "work", Vector3(26.86, 0.1, 34.26), 16.0],
		],
	},
	"mistwood_hut": {
		"name": "Dov's Hut", "pos": Vector3(-329.45, 12.6, -222.32), "yaw": 65.0,
		"floors": [12.7],
		"spots": [
			["Bed in the hut", "use", Vector3(-335.12, 12.7, -221.75), -25.0],
			["Table for two", "sit", Vector3(-333.16, 12.7, -221.35), -25.0],
			["Table for two", "sit", Vector3(-334.22, 12.7, -220.96), 65.0],
		],
	},
	"ranger_lodge": {
		"name": "Ranger Lodge", "pos": Vector3(369.07, 13.0, 61.31), "yaw": 38.0,
		"floors": [13.1, 15.95],
		"spots": [
			["Long table of the lodge", "sit", Vector3(363.36, 13.1, 55.17), 38.0],
			["Long table of the lodge", "sit", Vector3(364.41, 13.1, 56.52), -142.0],
			["Long table of the lodge", "sit", Vector3(364.07, 13.1, 54.61), 38.0],
			["Long table of the lodge", "sit", Vector3(365.12, 13.1, 55.96), -142.0],
			["Long table of the lodge", "sit", Vector3(364.78, 13.1, 54.06), 38.0],
			["Long table of the lodge", "sit", Vector3(365.83, 13.1, 55.41), -142.0],
			["Bounty board of the rangers", "stand", Vector3(363.32, 13.1, 52.92), -142.0],
			["Map table of the rangers", "work", Vector3(369.31, 13.1, 51.73), -142.0],
			["Bunks of the rangers", "lie", Vector3(367.58, 15.95, 50.74), 38.0],
			["Rangers' locker", "use", Vector3(360.0, 15.95, 55.26), -142.0],
			["Desk of the captain", "sit", Vector3(363.96, 15.95, 51.72), -142.0],
		],
	},
}

# Speeder terminals: name, terminal, where the speeder appears
const SPEEDER_STOPS: Array = [
	["Sylvan Spire Sanctuary", Vector2(-24.0, 56.0), Vector2(-28.0, 58.5)],
	["Mistwood Canopy Village", Vector2(-262.0, -214.0), Vector2(-257.5, -214.0)],
	["Emerald Terraces", Vector2(338.0, 40.0), Vector2(338.0, 35.5)],
	["Kyber Mirror Lagoon", Vector2(252.0, -208.0), Vector2(247.5, -208.0)],
	["Elder Monoliths", Vector2(-14.0, -372.0), Vector2(-18.5, -372.0)],
	["Sunken Vault", Vector2(-296.0, 268.0), Vector2(-291.5, 268.0)],
	["Starlight Observatory", Vector2(206.0, 306.0), Vector2(206.0, 301.5)],
	["Lantern Path", Vector2(-120.0, 484.0), Vector2(-120.0, 488.5)],
]

# Built decks above the ground map: area (x, z), height
const DECKS: Array[Array] = [
	[Rect2(76.0, 24.0, 28.0, 28.0), 0.0],       # landing platform of the city
	[Rect2(-9.0, -26.0, 18.0, 9.0), 5.0],       # temple terrace
	[Rect2(-282.0, -265.0, 18.0, 18.0), 16.2],  # market tree of Mistwood
	[Rect2(270.0, -248.0, 8.0, 24.0), 1.55],    # stone pier of the lagoon
	[Rect2(250.0, 350.0, 40.0, 40.0), 35.0],    # observatory
	[Rect2(-337.0, 274.0, 16.0, 12.0), -6.2],   # treasure hall inside the rock of the vault
	[Rect2(-330.0, 562.0, 12.0, 12.0), 7.2],    # landing deck of the meditation place
]

const ORE_SPOTS: Dictionary = {
	"town": [
		Vector3(-364.2, 9.2, -249.7), Vector3(-229.0, 8.7, -238.9), Vector3(20.0, 14.1, -456.3), Vector3(-309.7, 4.2, 529.0),
		Vector3(195.0, 14.5, 364.6), Vector3(270.9, 3.6, -203.1), Vector3(247.7, 3.5, -319.1), Vector3(-349.8, 4.1, 603.2),
		Vector3(455.6, -7.1, -30.0), Vector3(260.1, 22.3, 427.6), Vector3(20.1, 14.2, -518.4), Vector3(-319.4, 8.6, -306.2),
		Vector3(-238.0, 8.7, -287.1), Vector3(411.0, 1.5, 184.1), Vector3(-113.7, 0.0, 22.5), Vector3(-28.4, 2.7, -73.1),
		Vector3(-32.4, 5.4, 83.9),
	],
	"land": [
		Vector3(-566.9, 4.4, -451.7), Vector3(330.2, 4.6, -420.0), Vector3(546.1, 8.0, -652.8), Vector3(-561.8, 3.5, -665.2),
		Vector3(-9.4, 2.2, 487.0), Vector3(-390.2, 9.1, -255.0), Vector3(608.6, 7.9, -219.9), Vector3(387.9, 23.5, 590.0),
		Vector3(-491.8, -4.1, -78.5), Vector3(-194.0, 6.2, -465.0), Vector3(688.3, 7.3, -491.3), Vector3(-2.4, 14.4, -581.4),
		Vector3(153.2, 12.7, -370.3), Vector3(76.3, 4.9, 189.0), Vector3(-241.8, 3.0, 198.0), Vector3(-255.0, 8.8, -144.5),
		Vector3(-571.1, 6.5, 84.9), Vector3(422.8, 0.7, 253.1), Vector3(-621.9, 1.4, 416.6), Vector3(-197.0, 6.7, 323.9),
		Vector3(-117.1, 3.5, 73.5), Vector3(-476.2, 4.0, 413.0), Vector3(390.5, -5.1, -71.9), Vector3(-540.5, 1.8, 518.5),
		Vector3(164.7, 5.5, -62.2), Vector3(654.7, 4.0, -629.0), Vector3(677.5, -2.3, 49.8), Vector3(517.3, 14.3, 572.7),
		Vector3(-186.2, 7.3, 534.6), Vector3(339.6, 1.1, -185.8), Vector3(-469.6, 5.2, 603.7),
	],
	"high": [
		Vector3(360.5, 23.3, 555.1), Vector3(331.5, 22.9, 476.4), Vector3(332.0, 23.6, 431.9), Vector3(58.8, 17.7, -355.3),
		Vector3(485.8, 17.3, 577.6), Vector3(268.9, 23.6, 559.2), Vector3(223.2, 18.1, 446.5), Vector3(95.8, 17.5, -396.7),
		Vector3(164.7, 17.2, 438.4), Vector3(214.3, 19.4, -504.3), Vector3(426.6, 23.0, 526.1), Vector3(123.0, 18.0, -447.8),
		Vector3(239.3, 22.2, 512.8),
	],
}
const ORES: Dictionary = {
	"town": ["kyber", "circuits", "durasteel", "tibanna"],
	"land": ["kyber", "durasteel", "circuits", "tibanna"],
	"high": ["kyber", "beskar", "kyber", "beskar"],
}
