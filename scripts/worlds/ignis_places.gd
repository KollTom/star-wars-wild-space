class_name IgnisPlaces
extends RefCounted

# Every Ignis Prime position that more than one system relies on (world builder, missions, map, tests).
# x and z in metres; the height comes from IgnisTerrainBuilder.sample_height(), except where noted.
# Move something here together with its model in tools/blender_scripts/ignis/build_places.py.

# Where missions play today. The ground there is level and stays free of scenery.
const MISSION_SITES: Dictionary = {
	"forge": Vector2(150.0, -390.0),     # Old Forge of Clan Varr, radius 14 for the forge itself
	"sanctum": Vector2(-150.0, -600.0),  # Obsidian Sanctum, its gate faces south
	"ore_a": Vector2(-300.0, 0.0),
	"ore_b": Vector2(480.0, 390.0),
	"ore_c": Vector2(-540.0, -150.0),
}

# Level, free spots kept for further missions: position and free radius
const MISSION_SPOTS: Dictionary = {
	"mine_yard": [Vector2(356.0, -198.0), 25.0],
	"mine_entrance": [Vector2(348.0, -210.0), 7.0],    # gateway at z -214, 7 m wide; the roofed gallery behind it is 17 m deep
	"mine_cages": [Vector2(372.0, -200.0), 8.0],       # yard with the prisoner cages
	"bastion_court": [Vector2(312.0, -280.0), 9.0],
	"volcano_ledge_1": [Vector2(94.6, -603.5), 5.5],   # level places on the path up the volcano
	"volcano_ledge_2": [Vector2(102.6, -679.0), 5.5],
	"volcano_ledge_3": [Vector2(175.4, -572.8), 5.5],
	"volcano_rim": [Vector2(127.1, -697.8), 5.5],      # end of the path, beside the lava lake
	"volcano_foot": [Vector2(112.0, -420.0), 6.0],
	"harbor_square": [Vector2(-280.0, -260.0), 9.0],   # Slag Harbor
	"harbor_foundry": [Vector2(-306.0, -250.0), 6.0],  # in front of the foundry with the lava spout
	"harbor_pier": [Vector2(-280.0, -166.0), 4.0],     # end of the iron pier, 2.0 high, above lava
	"imperial_pier": [Vector2(-430.0, -70.0), 4.0],    # end of the barge route, level ground of 25 m behind it (z plus)
	"harbor_terrace": [Vector2(-280.0, -312.0), 7.0],  # upper houses
	"shipyard_deck": [Vector2(10.0, 292.0), 40.0],     # height 0; a capital ship may stand here
	"shipyard_tower": [Vector2(-66.0, 336.0), 5.0],    # height 0, foot of the control tower
	"shipyard_bomb_1": [Vector2(-20.0, 341.0), 2.0],   # at the feet of two cranes and of the control tower, height 0
	"shipyard_bomb_2": [Vector2(84.0, 337.0), 2.0],
	"shipyard_bomb_3": [Vector2(-60.0, 330.0), 2.0],
	"refinery_cover": [Vector2(408.0, 97.0), 3.0],     # under the roof of the ore shed
	"lookout_cover": [Vector2(246.0, 362.0), 3.0],     # under the roof of the rock shelter
	"refinery_square": [Vector2(400.0, 120.0), 9.0],
	"lookout_tower": [Vector2(262.0, 360.0), 6.0],
	"gauge_1": [Vector2(190.0, 298.0), 4.0],           # foot of the ramp, glowing cracks beside each gauge
	"gauge_2": [Vector2(303.0, 372.0), 4.0],
	"gauge_3": [Vector2(272.0, 402.0), 4.0],
	"flea_nest_1": [Vector2(-413.0, 192.0), 14.0],
	"flea_nest_2": [Vector2(505.0, -273.0), 14.0],
	"flea_nest_3": [Vector2(384.0, 528.0), 14.0],
	"grazing_ground": [Vector2(-425.0, 130.0), 28.0],  # open plain for big animals
	"rift_wreck": [Vector2(-328.0, 300.0), 8.0],       # beside the crashed cruiser, 9 m below the plain
}

# The ore barge: harbour pier, the bend into the river, Imperial pier. Lava lies at height -6.
const BARGE_Y: float = -4.5  # its deck, 1.5 above the lava
const BARGE_MODEL := "res://assets/models/worlds/ignis/ore_barge.glb"
const BARGE_ROUTE: Array[Vector2] = [Vector2(-280.0, -152.0), Vector2(-345.0, -129.0), Vector2(-385.0, -118.0), Vector2(-418.0, -105.0), Vector2(-434.0, -86.0)]

# What a hero uses in Cinderforge: the market lies at 0, its lower half towards the lava at -3.5, the workers' hall on the terrace, the forge rock and the landing platform at 6
const CITY: Dictionary = {
	"sabacc": Vector3(-46.4, 6.05, -26.6),
	"vendor": Vector3(-15.4, 0.0, 11.5),
	"food_stall": Vector3(-15.4, 0.0, 17.0),
	"munitions_stall": Vector3(-10.0, 0.0, 17.9),
	"shipyard_broker": Vector3(11.8, 0.0, 15.5),
	"bounties": Vector3(-9.5, -3.5, -10.2),
	"wardrobe_plaza": Vector3(-3.0, 0.0, 18.9),
	"slicing_terminal": Vector3(-6.6, -3.5, -15.0),
	"mission_table": Vector3(4.5, 0.0, -5.5),
	"terminal": Vector3(13.2, 0.0, 5.5),
	"relay": Vector3(11.4, -3.5, -15.0),
}

# Market stands and boards are part of the city model; this is where each one is, for its highlight: middle on the floor, yaw, size
const BOOTHS: Dictionary = {
	"vendor": [Vector3(-17.0, 0.0, 11.5), 90.0, Vector3(4.9, 3.2, 3.7)],
	"food_stall": [Vector3(-17.0, 0.0, 17.0), 90.0, Vector3(4.9, 3.2, 3.7)],
	"munitions_stall": [Vector3(-10.0, 0.0, 19.5), 180.0, Vector3(4.9, 3.2, 3.7)],
	"shipyard_broker": [Vector3(13.2, 0.0, 15.5), -90.0, Vector3(4.3, 3.2, 3.7)],
	"bounties": [Vector3(-9.5, -3.5, -11.2), 0.0, Vector3(3.6, 3.6, 1.6)],
	"sabacc": [Vector3(-46.4, 6.05, -26.6), 0.0, Vector3(5.0, 1.5, 5.0)],
}

# Speeder terminals: name, terminal, where the speeder appears
const SPEEDER_STOPS: Array = [
	["Cinderforge Citadel", Vector2(-10.0, 8.0), Vector2(-6.2, 8.0)],
	["Slag Harbor Town", Vector2(-263.0, -252.0), Vector2(-258.5, -252.0)],
	["Ashfall Ore Refinery", Vector2(417.0, 128.0), Vector2(421.5, 128.0)],
	["Bastion Road", Vector2(192.0, -164.0), Vector2(196.5, -164.0)],
	["Caldera Crucible", Vector2(-28.0, -418.0), Vector2(-32.5, -418.0)],
	["Cinder Rift", Vector2(-258.0, 262.0), Vector2(-262.5, 262.0)],
	["Sulfur Ridge", Vector2(170.0, 254.0), Vector2(170.0, 258.5)],
	["Ignis Drydock", Vector2(36.0, 200.0), Vector2(31.5, 200.0)],
	["Old Forge", Vector2(124.0, -372.0), Vector2(119.5, -372.0)],
]

const CAPITAL_DOCK := Vector3(10.0, 0.0, 292.0)
# Built decks over lava or a pit, which the ground map does not know: area (x, z), height
const DECKS: Array[Array] = [
	[Rect2(-283.0, -188.0, 6.0, 25.0), 2.1],     # pier of Slag Harbor
	[Rect2(-80.0, 233.0, 188.0, 118.0), 0.0],    # shipyard
]
const CAPITAL_TERMINAL := Vector3(-59.0, 0.0, 292.0)

# Ores change their place like on Kessara (KessaraOres): near the places, in the open land, high on the volcano
const ORE_SPOTS: Dictionary = {
	"town": [
		Vector3(400.3, 2.0, 71.6), Vector3(362.1, 2.0, 145.6), Vector3(360.9, 22.0, -273.0), Vector3(-305.7, -4.6, 288.6),
		Vector3(-399.1, -9.0, 315.1), Vector3(-288.9, 2.0, -224.6), Vector3(-58.0, 11.0, -431.3), Vector3(-62.0, 2.1, 26.0),
		Vector3(224.9, 26.0, 373.9), Vector3(-388.0, -8.2, 335.9), Vector3(351.2, 22.0, -295.4), Vector3(-331.2, 3.5, -253.7),
		Vector3(-380.3, -9.0, 283.7),
	],
	"land": [
		Vector3(-176.9, 2.9, 407.9), Vector3(-517.0, 4.6, -196.2), Vector3(519.1, 3.8, 669.4), Vector3(290.1, 28.6, -474.8),
		Vector3(-156.6, 16.9, -537.6), Vector3(-440.3, 6.9, 356.9), Vector3(-593.8, 1.7, -150.2), Vector3(-696.0, 4.7, -53.7),
		Vector3(436.9, 4.6, -411.2), Vector3(-409.5, 4.5, 183.6), Vector3(541.4, 3.4, 377.4), Vector3(-14.0, -1.3, -338.2),
		Vector3(-501.2, 1.2, 444.8), Vector3(-489.8, 2.1, 207.9), Vector3(507.4, 6.1, -337.0), Vector3(-648.3, 0.9, 246.5),
		Vector3(610.3, 4.7, 359.9), Vector3(395.3, 5.1, 257.5), Vector3(469.6, 6.3, -657.6), Vector3(53.4, 4.9, 510.9),
		Vector3(478.7, 6.2, 613.2), Vector3(417.7, 10.2, -630.0), Vector3(-530.6, 11.5, 655.3), Vector3(492.2, 9.4, -94.2),
		Vector3(-591.7, 1.6, -153.7), Vector3(-414.3, 6.8, -165.9), Vector3(-57.4, 8.6, 690.4), Vector3(-90.5, 11.6, -608.0),
		Vector3(-260.0, 9.9, -564.4), Vector3(683.1, 10.4, -591.1), Vector3(465.7, 4.1, 250.6),
	],
	"high": [
		Vector3(151.0, 25.7, 575.0), Vector3(295.0, 52.6, 643.0), Vector3(375.0, 26.8, -521.0), Vector3(255.0, 61.1, 611.0),
		Vector3(91.0, 24.6, 651.0), Vector3(335.0, 66.3, -617.0), Vector3(139.0, 47.7, 635.0), Vector3(271.0, 31.5, -477.0),
		Vector3(331.0, 70.6, -549.0), Vector3(259.0, 31.2, 563.0), Vector3(147.0, 59.8, -625.0), Vector3(363.0, 29.4, 679.0),
		Vector3(327.0, 60.5, -501.0),
	],
}
const ORES: Dictionary = {
	"town": ["durasteel", "circuits", "durasteel", "tibanna"],
	"land": ["durasteel", "beskar", "durasteel", "tibanna"],
	"high": ["beskar", "beskar", "beskar", "kyber"],
}
