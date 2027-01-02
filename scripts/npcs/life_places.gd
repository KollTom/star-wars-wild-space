class_name LifePlaces
extends RefCounted
# Where people live and what they do there. DailyLife plays it, tools/npcs/plan_paths.gd works out the ways between the spots.
#   node     the node the people are children of; spots are in its metres
#   ground   true: y counts from the ground there
#   spots    id -> [place, yaw (0 looks to -z), what is done there, how many people fit (1)]
#            instead of how many, the places can be listed one by one: [[place, yaw], ...]
#            done there: idle talk look sweep work fix hammer stir drink sit sit_talk sit_eat sit_warm sit_drink sleep hoe plant
#            water pick wave, "load box" / "load sack" (walks off with it) and carry (puts down what was picked or loaded)
#   people   [name, body, title, home spot, [other spots], [what they say]]; body "" = somebody the world already has
# After a change of spots or land run the tool again, or nobody finds the way.

const PLACES: Dictionary = {
	"mos_vespera": {
		"node": "MosVesperaHub", "planet": "kessara",
		"spots": {
			# plaza
			"well": [Vector3(-1.2, 0, 4.6), -90.0, "work"], "well_south": [Vector3(1.2, 0, 7.0), 0.0, "work"],
			"plaza": [Vector3(-5.6, 0, 6.4), 0.0, "talk", 3], "arch": [Vector3(-3.0, 0, 1.2), 60.0, "talk", 2], "south": [Vector3(-11.6, 0, 20.4), 20.0, "talk", 3],
			"bench": [Vector3(-7.2, 0, 24.6), 0.0, "sit", 2], "sweep_arch": [Vector3(-5.0, 0, -1.2), 30.0, "sweep"], "sweep_plaza": [Vector3(-9.0, 0, 11.0), 120.0, "sweep"],
			"at_grocer": [Vector3(-8.9, 0, 2.7), 58.0, "idle"], "at_curios": [Vector3(2.9, 0, 0.3), 0.0, "idle"], "at_arms": [Vector3(7.9, 0, 0.9), 0.0, "idle"], "at_parts": [Vector3(-13.5, 0, 23.9), 180.0, "idle"],
			"flowers": [Vector3(-16.9, 0, 23.0), 90.0, "water"], "cargo": [Vector3(-17.4, 0, 19.9), 0.0, "load box"], "drop_plaza": [Vector3(-14.4, 0, 14.0), 60.0, "carry"],
			"grocer": [Vector3(-8.9, 0, -0.9), 58.0, "idle"], "grocer_crates": [Vector3(-9.9, 0, -0.1), 238.0, "work"],
			"trader": [Vector3(-3.0, 0, 8.6), 150.0, "idle"],
			# cantina
			"bar": [Vector3(-30.9, 0, 26.75), 90.0, "drink"], "bar_2": [Vector3(-30.9, 0, 23.75), 90.0, "drink"],
			"cards": [Vector3(-26.84, 0.07, 22.86), 18.6, "sit"], "cards_2": [Vector3(-25.65, 0.07, 21.18), 90.0, "sit_drink"], "cards_3": [Vector3(-26.88, 0.07, 19.53), 162.7, "sit_talk"],
			"cards_look": [Vector3(-28.9, 0, 19.7), 225.0, "idle"],
			"barkeep": [Vector3(-33.0, 0, 24.5), 270.0, "idle"], "barkeep_taps": [Vector3(-33.0, 0, 22.4), 270.0, "work"], "barkeep_shelf": [Vector3(-33.3, 0, 26.4), 90.0, "work"],
			"scout": [Vector3(-25.0, 0, 28.4), 220.0, "idle"], "scout_talk": [Vector3(-21.4, 0, 26.4), 0.0, "talk", 2],
			# west quarter
			"shed_bench": [Vector3(-52.4, 0, 17.85), 0.0, "hammer"], "shed_speeder": [Vector3(-47.0, 0, 18.9), 20.0, "fix"], "shed_talk": [Vector3(-46.0, 0, 23.0), 0.0, "talk", 2],
			"west": [Vector3(-40.0, 0, 27.0), 250.0, "idle"], "west_cargo": [Vector3(-38.0, 0, 31.4), 180.0, "load box"], "sweep_west": [Vector3(-41.0, 0, 30.0), 0.0, "sweep"],
			# covered market
			"fruit": [Vector3(-27.0, 0, 45.7), 0.0, "idle"], "fruit_sort": [Vector3(-26.0, 0, 45.6), 0.0, "work"], "cloth": [Vector3(-20.9, 0, 45.7), 0.0, "idle"], "cloth_fold": [Vector3(-21.8, 0, 45.6), 0.0, "work"],
			"at_fruit": [Vector3(-27.0, 0, 42.9), 180.0, "idle"], "at_cloth": [Vector3(-20.9, 0, 42.8), 180.0, "idle"], "market": [Vector3(-23.6, 0, 37.0), 0.0, "talk", 3], "sweep_market": [Vector3(-24.2, 0, 43.4), 90.0, "sweep"],
			"drop_market": [Vector3(-18.9, 0, 47.9), 90.0, "carry"], "market_cargo": [Vector3(-15.6, 0, 40.6), 180.0, "load sack"],
			"court_bench": [Vector3(-9.6, 0, 30.6), -90.0, "sit", 2], "flowers_court": [Vector3(-9.8, 0, 38.4), 0.0, "water"],
			# look-out
			"view": [Vector3(9.0, -2.6, 20.4), 8.0, "sit", 2], "view_2": [Vector3(14.2, -2.6, 21.1), 8.0, "sit_talk", 2], "fire": [Vector3(12.2, -2.6, 32.4), 0.0, "sit_warm", 2], "fire_2": [Vector3(9.8, -2.6, 30.0), -90.0, "sit_eat", 2],
			"watch": [Vector3(16.4, -2.6, 23.2), 60.0, "idle"], "watch_rim": [Vector3(19.2, -2.6, 22.6), -20.0, "look"],
			"outfitter": [Vector3(7.4, -2.6, 21.9), -90.0, "idle"], "outfitter_pots": [Vector3(5.9, -2.6, 24.9), 90.0, "work"], "look_talk": [Vector3(9.9, -2.6, 24.6), 0.0, "talk", 2],
			# terrace
			"terrace": [Vector3(-21.2, 5, 8.9), 120.0, "idle"], "at_terrace": [Vector3(-18.9, 5, 7.5), 120.0, "idle"], "laundry": [Vector3(-30.3, 5, 4.0), 90.0, "work"], "terrace_bench": [Vector3(-22.6, 5, -5.8), 180.0, "sit", 2],
			"terrace_talk": [Vector3(-9.0, 5, -9.4), 0.0, "talk", 3], "tea": [Vector3(5.9, 5, -9.6), 90.0, "sit_drink", 2], "terrace_sweep": [Vector3(-3.0, 5, -12.0), 0.0, "sweep"],
		},
		"people": [
			["Moisture Trader", "", "", "trader", ["plaza", "arch", "well", "at_grocer", "bench", "south"], []],
			["Twi'lek Pathfinder", "", "", "south", ["plaza", "bench", "view", "look_talk", "at_arms", "cards_3", "scout_talk", "terrace_talk"], []],
			["Desert Citizen", "", "", "court_bench", ["market", "at_fruit", "at_cloth", "at_grocer", "plaza", "flowers_court", "bench", "sweep_west"], []],
			["Starport Courier", "", "", "west", ["west_cargo", "cargo", "drop_market", "drop_plaza", "market", "shed_talk", "bar", "at_parts"], []],
			["Canyon Watcher", "", "", "watch", ["watch_rim", "view_2", "fire_2", "look_talk"], []],
			["Rim Outfitter", "", "", "outfitter", ["outfitter_pots", "look_talk", "view"], []],
			["Upper Terrace Trader", "", "", "terrace", ["terrace_bench"], []],
			["Bazaar Grocer", "", "", "grocer", ["grocer_crates"], []],
			["Cantina Barkeep", "", "", "barkeep", ["barkeep_taps", "barkeep_shelf"], []],
			["Bounty Scout", "", "", "scout", ["scout_talk", "cards_2"], []],
			["Corellian Gambler", "", "", "cards_look", ["cards", "cards_3", "bar_2"], []],
			["Fruit Seller", "grocer", "South Market", "fruit", ["fruit_sort"], ["Everything on this table grew behind a wall, out of the wind. The good baskets come down from Crimson Mesa.", "The red ones are sweet. The orange ones are also sweet, but they fight back."]],
			["Cloth Seller", "outfitter", "South Market", "cloth", ["cloth_fold"], ["Two suns bleach any colour in a year. So I sell the same scarf to the same people every year.", "Hunters trade me hides, I trade them thread. Nobody has ever used money for it."]],
			["Shed Mechanic", "mechanic", "West Gate Sheds", "shed_bench", ["shed_speeder", "shed_talk", "bar", "fire_2"], ["That speeder has been on the stands since spring. Its owner keeps saying tomorrow.", "If it hums, leave it. If it stops humming, run."]],
			["Well Keeper", "farmer", "Mos Vespera Cistern", "well_south", ["well", "flowers", "flowers_court", "plaza", "bench", "sweep_plaza"], ["Forty metres down, and it still tastes of stone. Best water on this side of the dunes.", "I water every pot in this town. Somebody has to, and the sky won't."]],
			["Market Porter", "foreman", "South Market", "sweep_market", ["cargo", "market_cargo", "west_cargo", "drop_market", "drop_plaza", "market", "bar_2", "fire"], ["Crates go from the pad to the market, empty crates go back. Some days I think it is always the same crate."]],
			["Old Neighbour", "hermit", "Mos Vespera", "tea", ["terrace_talk", "terrace_bench", "terrace_sweep", "laundry", "at_terrace", "arch", "sweep_arch"], ["I sit here in the morning because of the shade, and in the afternoon because I am already here.", "When I was young there was a lake where your ship stands. Or my father said so."]],
			["Off-duty Pilot", "pilot", "Between Two Flights", "bar", ["at_parts", "at_curios", "at_arms", "cards_2", "fire", "view", "south", "terrace_talk"], ["Three days until my next cargo. I have seen everything here twice and the cantina eleven times."]],
		],
	},
	"crimson_mesa": {
		"node": "Region_crimson_mesa", "planet": "kessara", "ground": true,
		"spots": {
			"hoe": [Vector3(-22.0, 0, 17.35), 180.0, "hoe"], "hoe_2": [Vector3(-12.6, 0, 15.65), 0.0, "hoe"], "hoe_3": [Vector3(-16.4, 0, 22.35), 180.0, "hoe"],
			"water": [Vector3(-24.0, 0, 12.35), 180.0, "water"], "water_2": [Vector3(-11.0, 0, 20.65), 0.0, "water"], "water_3": [Vector3(-19.0, 0, 15.65), 0.0, "water"],
			"pick": [Vector3(-21.4, 0, 25.65), 0.0, "pick"], "pick_2": [Vector3(-12.2, 0, 25.65), 0.0, "pick"], "pick_3": [Vector3(-13.8, 0, 12.35), 180.0, "pick"],
			"store": [Vector3(-3.6, 0, -1.2), 60.0, "carry"], "load_pad": [Vector3(5.6, 0, 7.4), -90.0, "carry"],
			"vaporator": [Vector3(-22.0, 0, -8.55), 0.0, "fix"], "vaporator_2": [Vector3(-24.5, 0, -18.0), 90.0, "fix"], "vaporator_3": [Vector3(-14.0, 0, -18.55), 0.0, "work"], "pump": [Vector3(4.0, 0, -17.0), 0.0, "fix"],
			"tub": [Vector3(7.6, 0, -15.5), 0.0, "work"], "supper": [Vector3(5.6, 0, -3.4), 60.0, "sit_eat", 2], "yard": [Vector3(-0.6, 0, 0.4), 0.0, "talk", 3], "edge": [Vector3(-3.6, 0, 12.6), 100.0, "look"],
			"farmer": [Vector3(4.0, 0, -8.0), 150.0, "idle"], "mechanic": [Vector3(-3.0, 0, 7.0), 150.0, "idle"], "gate": [Vector3(-8.0, 0, 10.6), 180.0, "talk", 2], "sweep": [Vector3(-3.0, 0, -7.6), 90.0, "sweep"],
		},
		"people": [
			["Moisture Farmer", "", "", "farmer", ["vaporator_3", "water", "water_3", "hoe", "yard", "gate", "tub", "supper", "edge"], []],
			["Mesa Mechanic", "", "", "mechanic", ["vaporator", "vaporator_2", "pump", "yard", "gate", "supper"], []],
			["Field Hand", "", "Crimson Mesa Homestead", "hoe_2", ["hoe", "hoe_3", "pick", "pick_2", "store", "load_pad", "water_2", "yard", "supper"], ["Loosen the soil, then water it, then watch the wind carry half of it to the neighbours.", "The purple ones go to town. The crooked ones go into the pot."]],
			["Crop Picker", "courier", "Crimson Mesa Homestead", "pick_3", ["pick", "pick_2", "store", "load_pad", "water_2", "water", "gate", "yard", "sweep"], ["Everything under the arches is ready on the same day. Every time. I think it is planned.", "Carry it to the house, they said. It is only forty steps, they said."]],
		],
	},
	"emerald_outpost": {
		"node": "Region_emerald_outpost", "planet": "virelia",
		"spots": {
			"hoe": [Vector3(-10.7, 7.5, 33.1), 162.0, "hoe"], "hoe_2": [Vector3(-20.2, 7.5, 35.0), 150.0, "hoe"], "plant": [Vector3(-15.6, 7.5, 34.9), 156.0, "plant"], "plant_2": [Vector3(-24.6, 7.5, 33.9), 144.0, "plant"],
			"pick": [Vector3(37.8, 2.0, 39.1), -136.0, "pick"], "pick_2": [Vector3(33.5, 2.0, 46.1), -144.0, "pick"], "water": [Vector3(28.3, 2.0, 53.3), -152.0, "water"], "hoe_low": [Vector3(21.4, 2.0, 58.8), -160.0, "hoe"],
			"plant_east": [Vector3(35.0, 7.5, -12.8), -70.0, "plant"], "hoe_east": [Vector3(39.5, 7.5, -7.0), 100.0, "hoe"], "water_east": [Vector3(40.7, 7.5, -1.4), -88.0, "water"],
			"stall": [Vector3(16.6, 7.5, 33.2), 0.0, "carry"], "west_talk": [Vector3(-13.0, 7.5, 31.0), 0.0, "talk", 2], "market_2": [Vector3(29.0, 7.5, 21.0), 40.0, "talk", 2], "look": [Vector3(-6.0, 7.5, 40.0), 180.0, "look"], "look_2": [Vector3(30.0, 7.5, 30.0), 225.0, "look"],
			"at_trader": [Vector3(19.0, 7.5, 24.6), 220.0, "idle"], "sweep": [Vector3(12.0, 7.5, 34.0), 90.0, "sweep"], "scout": [Vector3(13.4, 7.5, 36.4), 200.0, "idle"],
		},
		"people": [
			["Harvester", "", "", "hoe", ["plant", "hoe_2", "plant_2", "look", "west_talk"], []],
			["Sanctuary Scout", "", "", "scout", ["look_2", "market_2", "at_trader", "sweep"], []],
			["Terrace Hand", "outfitter", "Emerald Terraces", "plant_2", ["plant", "hoe_2", "hoe", "look", "west_talk"], ["One step down, one row along, one step down. At the lake you turn round.", "Seedlings like company. So do I, as a matter of fact."]],
			["Row Keeper", "farmer", "Emerald Terraces", "hoe_low", ["water", "pick", "pick_2", "stall", "market_2", "water_east", "hoe_east", "plant_east"], ["My grandmother laid these rows. I only keep them straight.", "Rain comes up from the lake here. You feel it in your boots first."]],
		],
	},
	"mistwood_village": {
		"node": "Region_mistwood_village", "planet": "virelia",
		"spots": {
			"bed": [Vector3(4.9, 7.6, 10.4), 10.0, "water"], "bed_2": [Vector3(2.4, 7.6, 10.9), 10.0, "pick"], "long_bed": [Vector3(-11.0, 7.6, 22.5), -12.0, "hoe"], "long_bed_2": [Vector3(-8.0, 7.6, 23.1), -12.0, "pick"],
			"big_bed": [Vector3(24.9, 7.6, 32.7), -14.0, "water"], "big_bed_2": [Vector3(27.6, 7.6, 33.4), -14.0, "hoe"], "basket": [Vector3(4.6, 7.6, -4.6), 20.0, "carry"],
			"elder": [Vector3(13.5, 7.6, 37.0), -110.0, "idle"], "path": [Vector3(6.0, 7.6, 16.0), 0.0, "talk", 3], "path_2": [Vector3(8.0, 7.6, 28.0), 0.0, "talk", 2], "laundry": [Vector3(26.4, 7.6, 9.6), -11.0, "work"],
			"look": [Vector3(10.0, 7.6, 20.0), 60.0, "look"], "fire": [Vector3(20.4, 7.6, 10.6), -70.0, "idle"], "sweep": [Vector3(-10.6, 7.6, -7.6), 40.0, "sweep"],
			"hut": [Vector3(-43.16, 12.7, 28.65), 155, "sit_eat"], "hut_2": [Vector3(-44.22, 12.7, 29.04), -115, "sit_talk"],
		},
		"people": [
			["Mistwood Ranger", "", "", "look", ["path", "path_2", "fire", "hut"], []],
			["Canopy Pilgrim", "", "", "path_2", ["path", "fire", "look", "laundry", "sweep"], []],
			["Garden Elder", "", "", "elder", ["path_2", "big_bed"], []],
			["Bed Keeper", "farmer", "Mistwood", "bed", ["bed_2", "long_bed", "long_bed_2", "big_bed", "big_bed_2", "basket", "path", "fire", "hut_2"], ["Giants above, cabbages below. Both need somebody to talk to them.", "Nothing grows fast in the mist. Nothing dries out either."]],
		],
	},
	"sylvan_spire": {
		"node": "Region_sylvan_spire", "planet": "virelia",
		"spots": {
			"pool": [Vector3(2.0, 0, 17.0), 0.0, "talk", 3], "west": [Vector3(-18.6, 0, 10.0), 90.0, "talk", 2], "east": [Vector3(27.0, 0, 12.0), 0.0, "talk", 2],
			"flowers": [Vector3(32.3, 0, 0.8), 15.0, "water"], "flowers_2": [Vector3(-28.9, 0, 26.0), 30.0, "pick"], "flowers_3": [Vector3(46.5, 0, 4.2), 15.0, "plant"], "basket": [Vector3(-24.0, 0, 18.2), 40.0, "carry"],
			"sweep": [Vector3(12.0, 0, 15.0), 90.0, "sweep"], "sweep_west": [Vector3(-20.0, 0, -2.0), 0.0, "sweep"], "lamp": [Vector3(-19.2, 0, 12.9), 138.0, "fix"], "lamp_2": [Vector3(-23.2, 0, -7.0), 38.0, "fix"],
			"look": [Vector3(19.0, 0, 13.0), 200.0, "look"], "look_2": [Vector3(35.0, 0, 16.0), 250.0, "look"], "at_herbs": [Vector3(-7.4, 0, 21.3), 195.0, "idle"], "at_fish": [Vector3(7.2, 0, 29.0), 170.0, "idle"],
			"bar": [Vector3(-31.38, 2.85, -31.86), 35, "sit_drink"], "bar_2": [Vector3(-29.5, 2.85, -33.18), 35, "sit_drink"], "cards": [Vector3(-27.51, 2.85, -31.42), 96.4, "sit_talk"], "cards_2": [Vector3(-29.81, 2.85, -30.98), -83.6, "sit_talk"], "soup": [Vector3(4.89, 5.6, -32.2), -90, "sit_eat"], "soup_2": [Vector3(6.61, 5.6, -31.1), 90, "sit_eat"], "crystal": [Vector3(1.0, 5.6, -32.4), 0, "look"], "lantern_bench": [Vector3(26.72, 0.1, 30.14), 16, "fix"],
		},
		"people": [
			["Temple Pilgrim", "", "", "pool", ["west", "east", "at_herbs", "at_fish", "sweep", "crystal", "soup", "cards"], []],
			["Lantern Attendant", "", "", "lamp", ["lamp_2", "west", "pool", "sweep_west", "lantern_bench", "bar"], []],
			["Spire Ranger", "", "", "look", ["look_2", "east", "pool", "at_fish", "cards_2", "bar_2"], []],
			["Temple Gardener", "grocer", "Sylvan Sanctuary", "flowers", ["flowers_2", "flowers_3", "basket", "west", "east", "soup_2", "cards"], ["The Keeper feeds the spirit. I feed the Keeper.", "Water them in the evening. In the morning the mist does it."]],
		],
	},
	"cinderforge": {
		"node": "Region_cinderforge", "planet": "ignis",
		"spots": {
			"lava_bench": [Vector3(-13.5, -3.5, -15.7), 0.0, "sit", 2], "lava_bench_2": [Vector3(0.6, -3.5, -15.7), 0.0, "sit_talk", 2], "lava_bench_3": [Vector3(13.4, -3.5, -15.7), 0.0, "sit_eat", 2], "wall_bench": [Vector3(-20.0, -3.5, -8.9), 0.0, "sit_drink", 2],
			"water": [Vector3(-4.0, -3.5, -13.4), 90.0, "load sack"], "drop_lamps": [Vector3(-10.6, -3.5, -12.2), 180.0, "carry"], "drop_coolant": [Vector3(7.2, -3.5, -12.4), 180.0, "carry"], "low_talk": [Vector3(4.0, -3.5, -13.0), 0.0, "talk", 2], "low_sweep": [Vector3(-7.0, -3.5, -13.2), 90.0, "sweep"],
			"anvil": [Vector3(8.8, 0, 0.25), 0.0, "hammer"], "square": [Vector3(0.5, 0, -3.5), 0.0, "talk", 3], "square_2": [Vector3(2.6, 0, 1.6), 40.0, "talk", 2], "cart": [Vector3(-12.0, 0, 2.6), 60.0, "load box"], "drop_market": [Vector3(6.4, 0, 12.0), -90.0, "carry"],
			"drop_forge": [Vector3(15.2, 0, 2.6), -90.0, "carry"], "sweep": [Vector3(-4.0, 0, 6.6), 120.0, "sweep"], "at_ropes": [Vector3(3.2, 0, 7.4), 180.0, "idle"], "at_filters": [Vector3(-14.9, 0, 4.9), 90.0, "idle"], "pipes": [Vector3(-9.2, 0, -5.0), 0.0, "fix"],
			"coals": [Vector3(-5.8, 0, -3.2), 60.0, "idle"],
		},
		"people": [
			["Water Carrier", "", "", "water", ["drop_lamps", "drop_coolant", "low_talk", "lava_bench_2"], []],
			["Forge Worker", "", "", "anvil", ["cart", "drop_forge", "square", "square_2", "lava_bench_3", "at_filters"], []],
			["Foundry Courier", "", "", "square_2", ["cart", "drop_market", "drop_forge", "square", "at_ropes", "lava_bench"], []],
			["Ash Sweeper", "farmer", "Cinderforge", "sweep", ["low_sweep", "square", "low_talk", "wall_bench", "coals"], ["Every morning it is clean. Every evening it is grey. I have never once seen it happen.", "Sweep with the wind, never against it. That goes for most things."]],
			["Pipe Fitter", "mechanic", "Cinderforge", "pipes", ["at_ropes", "square", "square_2", "lava_bench_2", "wall_bench", "at_filters"], ["If it drips, it is water. If it glows, it is not water.", "Half the city hangs on these clamps. Sleep well."]],
		],
	},
}


## Everything that is known: the towns and farms above and the hunters' camps
static func get_place(id: String) -> Dictionary:
	if PLACES.has(id):
		return PLACES[id]
	var camp: Dictionary = _camps()[id].duplicate()
	var first: int = camp["people"].size()
	camp["people"] = camp["people"] + camp["hunters"]
	camp["hunters"] = range(first, camp["people"].size())  # who of them goes hunting
	return camp


# Loaded only now, because that script needs the autoloads and tools and tests start without them
static func _camps() -> Dictionary:
	return load("res://scripts/worlds/kessara_camps.gd").CAMPS


static func ids() -> Array:
	return PLACES.keys() + _camps().keys()


## Where somebody stands or sits at a spot, when that many people are there: [place, yaw]
static func seat(spot: Array, which: int, of: int) -> Array:
	if spot.size() > 3 and spot[3] is Array:
		return [spot[3][which][0], deg_to_rad(spot[3][which][1])]
	var at: Vector3 = spot[0]
	if spot[2] == "talk":
		var a: float = deg_to_rad(spot[1]) + TAU * which / maxi(of, 2)
		return [at + Vector3(sin(a), 0.0, cos(a)) * (0.58 if of < 3 else 0.72), a]
	var yaw: float = deg_to_rad(spot[1])
	return [at + Basis(Vector3.UP, yaw) * Vector3((which - (room(spot) - 1) * 0.5) * 0.8, 0.0, 0.0), yaw]


static func room(spot: Array) -> int:
	return 1 if spot.size() < 4 else (spot[3].size() if spot[3] is Array else spot[3])
