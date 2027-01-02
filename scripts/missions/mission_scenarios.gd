class_name MissionScenarios
extends RefCounted

# What each mission builds in the world. MissionDirector reads this; the objectives themselves live in MissionCatalog.
# "steps" runs parallel to the mission's catalog steps ({} = nothing extra to build for that step).
#
# Positions are local to the mission's site: x/z in metres, y above the ground there (above the set's own floor when the
# scenario has "floor": true). In space they are local to the site or, on boarded ships, to the hull.
#
# Step content types:
#   foes     spots, kind ("raider" | "trooper" | "heavy"), hp      clear them all
#   use      points [{pos, yaw, model, prompt, lore, hide}], ordered   press E at each one
#   song     points (crystals); hear them ring and touch them in the same order, one round per target (Virelia)
#   slice    pos, yaw, label, desc, difficulty                      hack the console there
#   defend   pos, foes per wave, kind, skiff                        hold out against waves
#   race     gates, secs                                            speeder run on a loaner bike
#   ties     pos, prize                                             shoot down fighters; prize = the host can be flown from now on
#   uplink   pos, radius, secs, ties                                stay close while the ship's computer works
#   collect  spots, model, radius                                   fly through them
#   dock     -                                                      land on the mission's "host" ship or station
#   reach    pos, radius
#   boss     pos
#   massiffs, calm, lead, herder                                    the lost calf (scripts/creatures/calf_mind.gd)
#   ride     pos (where to board), on_way             the night barge, route in IgnisPlaces
#   flee     pos, dist, secs, late                                get away on foot before it explodes
#   valves   -                                                      open the air posts in the canyon, KessaraPlaces.AIR_POSTS
#   surge    up, exit                                               the gas climbs: get above the height "up" (CanyonGas.surge)
#   escape   secs, dist                                             get away from the host in time
# Any step can add "guards" (foes that do not count), "comms" ([speaker, line] pairs, said over the radio) and
# "eruption": rocks fall during this step (IgnisWeather), "hush": thick mist (VireliaWeather), "back": the spot a defeated hero returns to, and
# "scene": a camera flight, once per mission, when the player is closer than "near" metres (at once without it). Its shots are
# [from, to, look_from, look_to, seconds, speaker, line]; null is the player's own view. Enemies wait until it is over.

const M := "res://assets/models/missions/"

# Every Kessara spot comes from KessaraPlaces, which also keeps scenery out of it
const SITES: Dictionary = {
	"mission_escape_pod": KessaraPlaces.MISSION_SPOTS["mission_escape_pod"]["pos"],
	"mission_relay_mast_a": KessaraPlaces.MISSION_SPOTS["mission_relay_mast_a"]["pos"],
	"mission_relay_mast_b": KessaraPlaces.MISSION_SPOTS["mission_relay_mast_b"]["pos"],
	"mission_crystal_1": KessaraPlaces.MISSION_SPOTS["mission_crystal_1"]["pos"],
	"mission_crystal_2": KessaraPlaces.MISSION_SPOTS["mission_crystal_2"]["pos"],
	"mission_crystal_3": KessaraPlaces.MISSION_SPOTS["mission_crystal_3"]["pos"],
	"crash": KessaraPlaces.RESERVED_SPOTS["crashed_transport"]["pos"],
	"speeder_camp": KessaraPlaces.RESERVED_SPOTS["raider_speeder_camp"]["pos"],
	"sweep_a": KessaraPlaces.RESERVED_SPOTS["raider_sweep_a"]["pos"],
	"sweep_b": KessaraPlaces.RESERVED_SPOTS["raider_sweep_b"]["pos"],
	"sweep_c": KessaraPlaces.RESERVED_SPOTS["raider_sweep_c"]["pos"],
	"distress_a": KessaraPlaces.RESERVED_SPOTS["distress_beacon_a"]["pos"],
	"distress_b": KessaraPlaces.RESERVED_SPOTS["distress_beacon_b"]["pos"],
	"distress_c": KessaraPlaces.RESERVED_SPOTS["distress_beacon_c"]["pos"],
	"lost_calf": KessaraPlaces.LOST_CALF,
	"herder_camp": KessaraPlaces.HERDER_CAMP,
	"canyon_shelter": KessaraPlaces.CANYON_SHELTER,
	"canyon_pod": KessaraPlaces.CANYON_POD,
	"canyon_back": KessaraPlaces.AIR_POSTS[3][0] + Vector2(1.0, 3.0),
	# Ignis Prime
	"forge": IgnisPlaces.MISSION_SITES["forge"],
	"sanctum": IgnisPlaces.MISSION_SITES["sanctum"],
	"ore_a": IgnisPlaces.MISSION_SITES["ore_a"],
	"ore_b": IgnisPlaces.MISSION_SITES["ore_b"],
	"ore_c": IgnisPlaces.MISSION_SITES["ore_c"],
	"harbor_pier": IgnisPlaces.MISSION_SPOTS["harbor_pier"][0],
	"imperial_pier": IgnisPlaces.MISSION_SPOTS["imperial_pier"][0],
	"mine_entrance": IgnisPlaces.MISSION_SPOTS["mine_entrance"][0],
	"volcano_foot": IgnisPlaces.MISSION_SPOTS["volcano_foot"][0],
	"volcano_ledge_1": IgnisPlaces.MISSION_SPOTS["volcano_ledge_1"][0],
	"volcano_ledge_2": IgnisPlaces.MISSION_SPOTS["volcano_ledge_2"][0],
	"volcano_ledge_3": IgnisPlaces.MISSION_SPOTS["volcano_ledge_3"][0],
	"volcano_rim": IgnisPlaces.MISSION_SPOTS["volcano_rim"][0],
	"shipyard_deck": IgnisPlaces.MISSION_SPOTS["shipyard_deck"][0],
	"shipyard_bomb_1": IgnisPlaces.MISSION_SPOTS["shipyard_bomb_1"][0],
	"shipyard_bomb_2": IgnisPlaces.MISSION_SPOTS["shipyard_bomb_2"][0],
	"shipyard_bomb_3": IgnisPlaces.MISSION_SPOTS["shipyard_bomb_3"][0],
	"refinery_square": IgnisPlaces.MISSION_SPOTS["refinery_square"][0],
	"refinery_cover": IgnisPlaces.MISSION_SPOTS["refinery_cover"][0],
	"gauge_1": IgnisPlaces.MISSION_SPOTS["gauge_1"][0],
	"gauge_2": IgnisPlaces.MISSION_SPOTS["gauge_2"][0],
	"gauge_3": IgnisPlaces.MISSION_SPOTS["gauge_3"][0],
	"lookout_cover": IgnisPlaces.MISSION_SPOTS["lookout_cover"][0],
	# Virelia
	"poachers": VireliaPlaces.MISSION_SITES["poachers"],
	"lagoon_shore": VireliaPlaces.MISSION_SPOTS["lagoon_shore"][0],
	"mistwood_square": VireliaPlaces.MISSION_SPOTS["mistwood_square"][0],
	"vault_camp": VireliaPlaces.MISSION_SPOTS["vault_camp"][0],
	"vault_ledge": VireliaPlaces.MISSION_SPOTS["vault_ledge"][0],
	"vault_floor": VireliaPlaces.MISSION_SPOTS["vault_floor"][0],
	"vault_treasure": VireliaPlaces.MISSION_SPOTS["vault_treasure"][0],
	"monolith_circle": VireliaPlaces.MISSION_SPOTS["monolith_circle"][0],
	"observatory": VireliaPlaces.MISSION_SPOTS["observatory"][0],
	"south_cliffs": VireliaPlaces.MISSION_SPOTS["south_cliffs"][0],
	"vista_pool": VireliaPlaces.MISSION_SPOTS["vista_pool"][0],
	"terraces_manor": VireliaPlaces.MISSION_SPOTS["terraces_manor"][0],
}

# Real floor of places with several floors above each other or steps finer than the ground map
const LEVELS: Dictionary = {"vault_ledge": -6.3}

const CAMP_SPOTS: Array = [Vector3(-3, 0, 3), Vector3(3.5, 0, 5), Vector3(-5.5, 0, -4), Vector3(6, 0, -3), Vector3(0, 0, -5), Vector3(9, 0, 7), Vector3(-9, 0, 7), Vector3(1, 0, 11)]
const HANGAR_SPOTS: Array = [Vector3(-6, 0.5, 5), Vector3(6, 0.5, 5), Vector3(-9, 0.5, 9), Vector3(9, 0.5, 10), Vector3(0, 0.5, 3), Vector3(8, 0.5, 20)]
const BRIDGE_SPOTS: Array = [Vector3(-3, 5.3, -20), Vector3(3, 5.3, -20), Vector3(-5, 5.3, -28), Vector3(5, 5.3, -28), Vector3(0, 5.3, -32)]

const SCENARIOS: Dictionary = {
	"q_first_blaster": {
		"planet": "kessara", "site": "mission_escape_pod",
		"props": [{"model": "escape_pod", "pos": Vector3.ZERO, "yaw": 200.0}],
		"steps": [
			{"comms": [["Rim Outfitter", "You're awake! I pulled you out of an escape pod last night. Come by my stall, there is a lot you should know."]]},
			{"type": "use", "event": ["gather", {"item": "salvage"}],
				"comms": [["Rim Outfitter", "Your pod is still lying south of town. Its recorder may tell us who shot at you, and the hull is good durasteel. Search it before the scavengers do."]],
				"scene": {"near": 40, "shots": [
					[null, Vector3(9, 5, 10), null, Vector3(0, 1, 0), 2.6, "", ""],
					[Vector3(9, 5, 10), Vector3(5, 2.4, 8), Vector3(0, 1, 0), Vector3(-1, 1, 1), 4.4, "Rim Outfitter", "There it is. You came down in that, and you walked away from it. Somebody out there likes you."],
					[Vector3(5, 2.4, 8), null, Vector3(-1, 1, 1), null, 1.9, "", ""]]},
				"points": [{"pos": Vector3(-2.8, 0, 2.6), "model": "supply_cache", "yaw": 30.0, "prompt": "Search your escape pod",
					"lore": ["Pod Recorder", "Damaged log", ["'This is the Meridian Star! Two Imperial fighters behind us. Everybody to the pods!'", "'They knew our route. Somebody sold us to the Empire.'", "'One seat left, and it's yours. I'll find another way. Go!' That was Pell, the ship's engineer. The recording ends there."]]}]},
			{"comms": [["Rim Outfitter", "So somebody sold you out. Bring the plates to the Fabrication Workbench. First you need a blaster, then we look for the others."]]},
		],
	},
	"q_grapple_rig": {
		"planet": "kessara", "site": "mission_relay_mast_a",
		"props": [{"model": "relay_mast", "pos": Vector3.ZERO, "yaw": 0.0}, {"model": "relay_mast", "pos": Vector3.ZERO, "yaw": 140.0, "at": "mission_relay_mast_b"}],
		"steps": [
			{"comms": [["Twi'lek Pathfinder", "Two lookout relays went dark at the same hour, and that is never an accident. Build your DL-44 at the workbench before you go up there."]]},
			{"type": "use",
				"comms": [["Twi'lek Pathfinder", "That will do. Now strip the circuits out of the dead masts. Nobody up there will miss them."]],
				"scene": {"near": 45, "shots": [
					[null, Vector3(10, 3, 12), null, Vector3(0, 4, 0), 2.6, "", ""],
					[Vector3(10, 3, 12), Vector3(6, 13, 8), Vector3(0, 4, 0), Vector3(0, 11, 0), 4.4, "Twi'lek Pathfinder", "The lamp up there should burn day and night. It has been cold since they cut the line."],
					[Vector3(6, 13, 8), null, Vector3(0, 11, 0), null, 1.9, "", ""]]},
				"points": [
					{"pos": Vector3(0, 0, 1.9), "prompt": "Strip the relay circuits", "lore": ["Relay Log", "Lookout mast A", ["Last entry: 'Lights over the west flats. A big ship, low, burning. Escape pods all over the sky.'", "'Raiders are riding out to it. Requesting a patrol.' No answer was ever logged."]]},
					{"pos": Vector3(1.2, 0, -1.5), "prompt": "Strip the relay circuits", "at": "mission_relay_mast_b", "lore": ["Relay Log", "Lookout mast B", ["The power cable was cut with a vibroblade, not torn by wind.", "Whoever did this knew that the Meridian Star would come down, and did not want the town to help."]]}]},
			{"type": "foes", "kind": "raider", "hp": 0.8, "alert": true, "at": "mission_relay_mast_b",
				"scene": {"shots": [
					[Vector3(1, 4, 4), Vector3(4, 3, 4.5), Vector3(11, 1, 5), Vector3(11, 1, 5), 2.8, "Twi'lek Pathfinder", "Movement at the second mast! They heard you."],
					[Vector3(-4, 6, 4), Vector3(-7, 4, 7), Vector3(-14, 1, 14), Vector3(-14, 1, 14), 2.4, "Scavenger", "Hey! Those circuits are ours. All of this is ours."],
					[Vector3(2, 5, -5), Vector3(3, 3.5, -10), Vector3(4, 1, -18), Vector3(4, 1, -18), 2.6, "Twi'lek Pathfinder", "Three of them. Stay behind the rocks and take them one by one."],
					[Vector3(3, 3.5, -10), null, Vector3(4, 1, -18), null, 1.4, "", ""]]},
				"spots": [Vector3(11, 0, 5), Vector3(-14, 0, 14), Vector3(4, 0, -18)]},
		],
	},
	"q_kyber_awakening": {
		"planet": "kessara", "site": "mission_crystal_1",
		"steps": [
			{"comms": [["Whisper", "...climb... listen... follow..."]]},
			{"type": "use", "ordered": true, "chime": true,
				"comms": [["Whisper", "...three voices in the stone. The first is close."]],
				"scene": {"near": 30, "shots": [
					[null, Vector3(4, 2.5, 5), null, Vector3(0, 1.5, 0), 2.2, "", ""],
					[Vector3(4, 2.5, 5), Vector3(-3, 1.6, 4), Vector3(0, 1.5, 0), Vector3(0, 1.2, 0), 4.6, "Whisper", "...yes. This one. Put your hand on it."],
					[Vector3(-3, 1.6, 4), null, Vector3(0, 1.2, 0), null, 1.6, "", ""]]},
				"points": [
					{"pos": Vector3.ZERO, "crystal": true, "hide": true, "prompt": "Touch the singing crystal", "lore": ["Echo", "Singing crystal", ["A child laughs. Rain on a temple roof, far from here.", "The sound fades and rises again from further up the canyon."]]},
					{"pos": Vector3.ZERO, "crystal": true, "hide": true, "at": "mission_crystal_2", "prompt": "Touch the singing crystal", "lore": ["Echo", "Singing crystal", ["Boots in a hallway. A blade ignites. Someone says: 'Run. Take the little ones and run.'", "The next voice answers from below the shrine."]]},
					{"pos": Vector3.ZERO, "crystal": true, "hide": true, "at": "mission_crystal_3", "prompt": "Touch the singing crystal", "lore": ["Echo", "Singing crystal", ["Silence, then one calm breath. 'We hid the light where nobody digs for it.'", "All three voices now come from the shrine."]]}]},
			{"comms": [["Whisper", "...now sit, and be still."]]},
		],
	},
	"q_canyon_speeder": {
		"planet": "kessara", "site": "speeder_camp",
		"props": [{"model": "raider_camp", "pos": Vector3.ZERO, "yaw": 0.0}],
		"steps": [
			{"type": "foes", "kind": "raider", "spots": CAMP_SPOTS,
				"comms": [["Bounty Scout", "That is their chop camp. My bike went in whole and is coming out as spare parts. Clear it."]],
				"scene": {"near": 80, "shots": [
					[null, Vector3(26, 12, 30), null, Vector3(0, 1, 0), 2.6, "", ""],
					[Vector3(26, 12, 30), Vector3(-14, 9, 26), Vector3(0, 1, 0), Vector3(0, 1, 0), 5, "Bounty Scout", "Four of them at least, and my coil on their bench. Go in quietly or go in fast, but go in."],
					[Vector3(-14, 9, 26), null, Vector3(0, 1, 0), null, 1.9, "", ""]]}},
			{"type": "use",
				"points": [{"pos": Vector3(0.4, 0, -0.6), "prompt": "Take the repulsor coil from the bench", "lore": ["Raider Ledger", "Chop camp bench", ["'74-Z coil, one. Sold to the boss at the wreck of the Meridian Star, pay on delivery.'", "'He says the big wreck has a hyperdrive part worth more than this whole camp.'"]]}]},
			{"type": "race", "secs": 75.0, "start": Vector3(0, 0, 18),
				"gates": [Vector3(0, 0, 45), Vector3(70, 0, 90), Vector3(135, 0, 60), Vector3(150, 0, -20), Vector3(105, 0, -95), Vector3(20, 0, -125), Vector3(-65, 0, -95), Vector3(-100, 0, -20), Vector3(-55, 0, 50), Vector3(0, 0, 30)],
				"scene": {"shots": [
					[Vector3(0, 14, 20), Vector3(60, 20, 64), Vector3(40, 4, 70), Vector3(100, 4, 80), 3.4, "Bounty Scout", "Coil is in, and I parked a loaner by the camp. This is my old race line."],
					[Vector3(60, 20, 64), Vector3(172, 24, 10), Vector3(100, 4, 80), Vector3(140, 4, -40), 3.4, "Bounty Scout", "The green ring is always the next one. The blue ones show where it goes after that."],
					[Vector3(172, 24, 10), Vector3(60, 34, -50), Vector3(140, 4, -40), Vector3(-20, 4, -110), 3.4, "Bounty Scout", "The clock starts at the first ring. Beat my time and I will vouch for you."],
					[Vector3(60, 34, -50), null, Vector3(-20, 4, -110), null, 2, "", ""]]}},
		],
	},
	"q_first_ship": {
		"planet": "kessara", "site": "crash",
		"props": [{"model": "crashed_transport", "pos": Vector3.ZERO, "yaw": 0.0}],
		"smoke": [Vector3(0, 5, 14), Vector3(3, 3, -7), Vector3(10.5, 1.5, 13.5)],
		"gate": {"model": "engine_door", "pos": Vector3(0, 0.24, 9.6), "until": 3},
		"steps": [
			{"type": "foes", "kind": "raider", "spots": [Vector3(-7, 0, -4), Vector3(7, 0, -2), Vector3(-9, 0, 8), Vector3(0, 0.3, 4), Vector3(9, 0, 6), Vector3(-3, 0, -15)],
				"comms": [["Rim Outfitter", "That is your ship out there, the Meridian Star. The raiders got to her first. Clear them off."]],
				"scene": {"near": 110, "shots": [
					[null, Vector3(45, 22, 40), null, Vector3(0, 3, 0), 3, "", ""],
					[Vector3(45, 22, 40), Vector3(-38, 16, 30), Vector3(0, 3, 0), Vector3(0, 3, 0), 6.5, "Rim Outfitter", "Look at her. Whoever was at the controls put her down almost in one piece."],
					[Vector3(-38, 16, 30), null, Vector3(0, 3, 0), null, 2.2, "", ""]]}},
			{"type": "use",
				"comms": [["Rim Outfitter", "Look through the wreck. Maybe we learn what happened to your captain and the others."]],
				"points": [
					{"pos": Vector3(-4.5, 0, -12), "model": "data_recorder", "yaw": 40.0, "prompt": "Play the cockpit recorder", "lore": ["Captain Orsa Venn", "Cockpit recorder", ["'Meridian Star to anyone. Two Imperial fighters behind us, engine three is gone.'", "'We carry nothing they can sell. We carry people. I am putting her down on the flats so the pods can get clear.'", "'If you hear this: they all got out. That was the job.' Captain Venn stayed at the controls. She did not survive the landing."]]},
					{"pos": Vector3(2.0, 0.24, 2.6), "model": "supply_cache", "yaw": -80.0, "prompt": "Search the cargo hold", "lore": ["Cargo Manifest", "Meridian Star, hold one", ["Blankets. Water filters. Children's shoes, forty pairs.", "One crate is marked: hyperdrive motivator, spare, never fitted. It is locked in the engine room."]]},
					{"pos": Vector3(12.5, 0, 9.5), "model": "supply_cache", "yaw": 15.0, "prompt": "Search the torn-off engine", "lore": ["Engineer's Tag", "Engine three", ["Scorch marks from TIE cannons, clean through the coolant line.", "Scratched under the cowling: 'Fly true, old girl. - Pell'."]]}]},
			{"type": "slice", "pos": Vector3(1.7, 0.24, 8.6), "yaw": 0.0, "difficulty": 1, "label": "Meridian Star Engine Room", "desc": "Emergency power still holds the engine room blast door shut.",
				"comms": [["Rim Outfitter", "The motivator is behind that blast door. There is still power in the lock, so slice it."]]},
			{"type": "use",
				"points": [{"pos": Vector3(0, 0.64, 13.2), "model": "hyperdrive_motivator", "hide": true, "prompt": "Pull the hyperdrive motivator"}]},
			{"type": "defend", "pos": Vector3(0, 0, 2), "foes": 4, "kind": "raider",
				"scene": {"shots": [
					[Vector3(-16, 10, -18), Vector3(-24, 13, -26), Vector3(20, 2, 20), Vector3(40, 2, 40), 4, "Raider Boss", "That motivator belongs to me! Burn them out of my wreck!"],
					[Vector3(-24, 13, -26), Vector3(-27, 14, -20), Vector3(40, 2, 40), Vector3(0, 2, 0), 3.5, "Rim Outfitter", "They come from two sides. Use the hull as cover and hold on."],
					[Vector3(-27, 14, -20), null, Vector3(0, 2, 0), null, 1.6, "", ""]]}},
		],
	},
	"q_smuggler_freighter": {
		"space": "kessara", "offset": Vector3(900, 80, -1300),
		"host": {"ship": "yt1300", "inside": true, "yaw": 25.0},
		"steps": [
			{"type": "ties", "pos": Vector3.ZERO,
				"comms": [["Corellian Gambler", "My friend Dace picked up people from your ship. An hour ago his Lucky Sabine stopped answering. I am sending you her last position."], ["Corellian Gambler", "TIEs! They are picking her over like mynocks. Chase them off."]]},
			{"type": "dock", "comms": [["Corellian Gambler", "Pull up next to her and use the airlock."]],
				"scene": {"shots": [
					[null, Vector3(34, 14, 44), null, Vector3(0, 0, 0), 3, "", ""],
					[Vector3(34, 14, 44), Vector3(-30, 7, 34), Vector3(0, 0, 0), Vector3(0, 0, 0), 6, "Corellian Gambler", "That is the Lucky Sabine. Drifting, with the lights on. Nobody leaves her like that."],
					[Vector3(-30, 7, 34), null, Vector3(0, 0, 0), null, 2.4, "", ""]]}},
			{"type": "foes", "kind": "raider", "hp": 0.8, "spots": [Vector3(-1.5, 0.5, 3.4), Vector3(1.6, 0.5, 2.6), Vector3(0, 0.5, 4.2)],
				"comms": [["Corellian Gambler", "Those are not her crew. Pirates came aboard after the TIEs crippled her."]]},
			{"type": "use",
				"points": [
					{"pos": Vector3(-2.4, 0.42, 3.6), "model": "supply_cache", "yaw": 90.0, "prompt": "Open the smuggling compartment", "lore": ["Hidden Compartment", "Lucky Sabine", ["Not spice. Bacta, forty vials, and a list of names: the passengers of the Meridian Star.", "Dace and his crew picked up the escape pods and hid the survivors."]]},
					{"pos": Vector3(2.3, 0.42, -3.4), "model": "data_recorder", "yaw": -70.0, "prompt": "Read the captain's log", "lore": ["Captain Dace Ro", "Personal log", ["'The Empire wants the refugees and pays well. I told them I had never heard of them.'", "'They are safe at the Sanctuary on Virelia, and that stays between me and this log.'", "'I am a bad liar. We are taking the pod. If my friend the Gambler finds the ship, he still owes me two hundred credits.'"]]}]},
			{"type": "slice", "pos": Vector3(0.0, 0.42, -4.1), "yaw": 0.0, "difficulty": 2, "label": "Lucky Sabine Navicomputer", "desc": "The navicomputer holds the course the crew's escape pod took.",
				"comms": [["Corellian Gambler", "If you can slice the navicomputer we can find their pod before the Empire does."], ["Corellian Gambler", "And keep the Sabine. Dace would rather see you fly her than the pirates."]]},
		],
	},
	"q_canyon_gas": {
		"planet": "kessara", "site": "canyon_shelter", "cork": Vector3(11.0, 0.0, -4.0),
		"props": [
			{"model": "air_shelter", "pos": Vector3(0, -0.5, 0), "yaw": 42.0},
			{"model": "escape_pod", "pos": Vector3.ZERO, "at": "canyon_pod", "yaw": 60.0}],
		"steps": [
			{},
			{"comms": [["Canyon Watcher", "Take my grandfather's drawing to the workbench. It fits into any helmet. He breathed through one of these for eleven years."]]},
			{"type": "valves", "back": "canyon_back",
				"comms": [["Canyon Watcher", "The miners breathed clean air from posts along the trail. Red wheels, orange lamps. Open them, and your filter clears while you stand close."], ["Canyon Watcher", "Three minutes with a full filter. I will count for you up here. I can't help it."]]},
			{"type": "use", "at": "canyon_pod", "back": "canyon_back",
				"comms": [["Canyon Watcher", "From the third post I see something in the yellow, past the bridge. Round. That is no rock."]],
				"points": [{"pos": Vector3(2.2, 0.0, 1.4), "at": "canyon_pod", "prompt": "Search the pod", "lore": ["Escape Pod", "Meridian Star, pod six", ["The pod fell through the gas and landed softly. The hatch was opened from inside, and the seat is empty.", "The air scrubber is gone. Not torn out: somebody took out eight screws and put them back into their holes.", "A note is scratched into the paint: 'Air scrubber taken by me. H. Dray, apprentice. Pell would have done it with six screws. Not dead yet.'"]]}]},
			{"type": "foes", "kind": "raider", "gas_mask": true, "back": "canyon_back",
				"spots": [Vector3(9, 0, 9), Vector3(13, 0, 5), Vector3(6, 0, 11), Vector3(15, 0, 0)],
				"comms": [["Raider", "Come out, little mechanic! The Empire pays per head, and it does not ask if the head is breathing."], ["Canyon Watcher", "Masks! Mother Kass has sent people down there. There is a fourth post right beside them, use it!"]],
				"scene": {"near": 60, "shots": [
					[null, Vector3(23, 5, 17), null, Vector3(0, 2.0, 0), 2.6, "", ""],
					[Vector3(23, 5, 17), Vector3(15, 3.2, 14), Vector3(0, 2.0, 0), Vector3(0, 3.2, 0), 5, "Canyon Watcher", "That is where the light comes from. Somebody is at home, and has visitors."],
					[Vector3(15, 3.2, 14), null, Vector3(0, 3.2, 0), null, 1.8, "", ""]]}},
			{"type": "use", "ordered": true, "back": "canyon_back",
				"comms": [["Hollis Dray", "It got quiet out there. Are you the kind of quiet that knocks?"]],
				"points": [
					{"pos": Vector3(3.3, 0.0, 3.7), "prompt": "Knock on the shelter door", "lore": ["Hollis Dray", "Apprentice engineer of the Meridian Star", ["You knocked! Raiders don't knock. Hold on, this door has opinions.", "I keep the air scrubbers. Kept them. Pell taught me. Then the ship broke, my pod fell into this soup, and I thought: Hollis, you know exactly one thing in life, and it is this one.", "Five weeks on a scrubber made for two days. I washed the mesh in my tea. I have no tea any more.", "Over there is the Cork. The miners built it for accidents: it floats up through the gas all by itself. But it has one seat, and now there are two of us."]]},
					{"pos": Vector3(12.4, 0.0, -2.4), "prompt": "Put Hollis into the Cork", "lore": ["Hollis Dray", "Apprentice engineer of the Meridian Star", ["No. No, I know this game. Pell played it with somebody too. 'One seat left, and it's yours.'", "That was you? You had the last seat?", "Then you know how it feels up there, looking down. Promise me that you climb. Right behind me. Not later."]]}]},
			{"type": "surge", "back": "canyon_back", "up": -9.0, "exit": Vector3(51, 0, 1),
				"comms": [["Hollis Dray", "I'm floating! It works! It smells of old socks, and it works!"], ["Hollis Dray", "Wait. The raiders' charges have cracked the rock. I can see it from here, the gas is coming up! All of it! Climb!"]],
				"scene": {"shots": [
					[null, Vector3(18.5, 2.2, 4.5), null, Vector3(11, 1.6, -4), 1.6, "", ""],
					[Vector3(18.5, 2.2, 4.5), Vector3(19.5, 3.0, 5.5), Vector3(11, 1.6, -4), Vector3(11, 9, -4), 4, "Hollis Dray", "Right behind me! You promised!"],
					[Vector3(19.5, 3.0, 5.5), null, Vector3(11, 9, -4), null, 2, "", ""]]}},
			{"comms": [["Hollis Dray", "You're up. I counted too, you know. Everybody here counts. Come and find me, I'm with the one with the big telescope."]]},
		],
	},
	"q_ignis_forge": {
		"planet": "ignis", "site": "forge", "floor": true,
		"props": [{"model": "res://assets/models/vehicles/repulsor_skiff.glb", "pos": Vector3(15, 0.5, 13), "yaw": -35.0}],
		"steps": [
			{},
			{"comms": [["Foundry Armorer", "You landed on Ignis Prime in one piece. Find me at the foundry outpost."]]},
			{"type": "foes", "kind": "trooper", "spots": [Vector3(-6, 0.4, 5), Vector3(6, 0.4, 5), Vector3(-7, 0.4, -4), Vector3(7, 0.4, -4), Vector3(0, 0.4, 7), Vector3(0, 0.4, -6)],
				"comms": [["Foundry Armorer", "The Cinderforge is older than the Empire. Clan Varr poured the last beskar there, and now stormtroopers use it as a camp."]],
				"scene": {"near": 90, "shots": [
					[null, Vector3(30, 14, 34), null, Vector3(0, 2, 0), 2.8, "", ""],
					[Vector3(30, 14, 34), Vector3(-26, 10, 28), Vector3(0, 2, 0), Vector3(0, 2, 0), 5.5, "Foundry Armorer", "My grandmother poured steel in that ring. Now it is crates and helmets."],
					[Vector3(-26, 10, 28), null, Vector3(0, 2, 0), null, 2, "", ""]]}},
			{"type": "slice", "pos": Vector3(3.4, 0.4, -7.4), "yaw": 0.0, "difficulty": 2, "label": "Cinderforge Vault Lock", "desc": "The Empire bolted a cipher lock onto the clan's ingot vault.",
				"comms": [["Foundry Armorer", "They locked our own vault with their machine. Open it."]]},
			{"type": "use",
				"comms": [["Foundry Armorer", "The ingots drop into the crucible. Now open the three lava valves and wake the forge."]],
				"points": [
					{"pos": Vector3(6.6, 0.37, 1.6), "yaw": 75.0, "model": "forge_valve", "prompt": "Open the lava valve"},
					{"pos": Vector3(-6.6, 0.37, 1.6), "yaw": -75.0, "model": "forge_valve", "prompt": "Open the lava valve"},
					{"pos": Vector3(-3.4, 0.37, -6.4), "yaw": 210.0, "model": "forge_valve", "prompt": "Open the lava valve", "lore": ["Clan Varr", "Words cut into the valve", ["'Beskar remembers the hand that shapes it. Pour with honor or do not pour.'"]]}]},
			{"type": "defend", "pos": Vector3(0, 0.4, 0), "foes": 4, "kind": "trooper", "skiff": true,
				"comms": [["Foundry Armorer", "The smoke will bring every patrol on this side of the planet. The pour must not stop. Hold the ring!"]]},
			{"type": "use", "event": ["gather", {"item": "beskar"}],
				"comms": [["Foundry Armorer", "Take it. You earned it. The skiff they came in stays here too. I will have it sent to your bay."]],
				"scene": {"shots": [
					[null, Vector3(5, 3, 9), null, Vector3(0, 1, 0), 2.2, "", ""],
					[Vector3(5, 3, 9), Vector3(-2, 1.6, 6.5), Vector3(0, 1, 0), Vector3(0, 0.8, 2.9), 5, "Foundry Armorer", "It is done. The first beskar out of Cinderforge in two hundred years."],
					[Vector3(-2, 1.6, 6.5), null, Vector3(0, 0.8, 2.9), null, 1.8, "", ""]]},
				"points": [{"pos": Vector3(0, 0.4, 2.9), "model": "supply_cache", "yaw": 0.0, "prompt": "Take the beskar ingots"}]},
		],
	},
	"q_ignis_barge": {
		"planet": "ignis", "site": "harbor_pier",
		"steps": [
			{},
			{"comms": [["Rim Outfitter", "Ignis Prime? Then ask in Slag Harbor. A trader told me that people from your ship were seen on a barge there. At night, and not as passengers."]]},
			{"type": "ride", "pos": Vector3.ZERO, "eruption": true, "prompt": "Board the night barge",
				"comms": [["Harbor Factor", "The barge sails by herself since her pilot is gone. Get on at the end of the pier. Stay on deck, and watch the sky. The mountain is in a bad mood."]],
				"on_way": [
					[0.05, "Harbor Factor", "I wrote 'ore' on the papers. Every night. Ore does not cough."],
					[0.4, "Harbor Factor", "Her pilot was Tavi Brek. The harbour says Tavi fell into the lava. I say it too. It is a lie."],
					[0.75, "Harbor Factor", "You see the lamps? That is the Imperial pier. I have never been there. I never asked."]]},
			{"type": "foes", "kind": "trooper", "at": "imperial_pier", "spots": [Vector3(-7, 0, 14), Vector3(6, 0, 15), Vector3(0, 0, 20), Vector3(-11, 0, 22), Vector3(10, 0, 23)],
				"comms": [["Pier Guard", "The barge comes back empty at night. So who is that on deck? Open fire!"]]},
			{"type": "use", "comms": [["Harbor Factor", "Open the containers. I have to know what I signed."]],
				"points": [
					{"pos": Vector3(-6, 0, 16), "at": "imperial_pier", "yaw": 30.0, "model": "supply_cache", "prompt": "Open the container", "lore": ["Container 114", "Marked: ore, grade two", ["Straw on the floor. A water can. Eleven tally marks on the wall.", "There has never been ore in here."]]},
					{"pos": Vector3(8, 0, 18), "at": "imperial_pier", "yaw": -50.0, "model": "supply_cache", "prompt": "Open the container", "lore": ["Container 115", "Marked: ore, grade two", ["A miner's work tag: 'Slag Harbor. Debt: 340 credits. Assigned to the Deep Shift.'", "Below it a second tag, new and without a debt: 'Meridian Star. Assigned to the Deep Shift.'"]]},
					{"pos": Vector3(1, 0, 23), "at": "imperial_pier", "yaw": 170.0, "model": "data_recorder", "prompt": "Play the pilot's recorder", "lore": ["Tavi Brek", "Barge recorder, three weeks old", ["'The cargo was coughing, so I opened a box. Old Henrik from my own street looked at me.'", "'I have turned the barge around. If they ask why: I don't steer this. Not one night more.'", "'Troopers on the pier. Factor, if you hear this: ring the bell for me. Nobody else will.'"]]}]},
			{"comms": [["Harbor Factor", "So it is true, and I knew it. Come back to the harbour, please. This one I have to say to your face."]]},
		],
	},
	"q_ignis_fleas": {
		"planet": "ignis", "site": "gauge_1",
		"steps": [
			{},
			{"comms": [["Ridge Scout", "You with the ship! Come up to the lookout on Sulfur Ridge. The mountain is telling lies, and I can almost prove it."]]},
			{"type": "use", "comms": [["Ridge Scout", "Three gauges, between the flea nests. The fleas always sit where the crust is thin. Walk slowly, they jump when they are nervous."]],
				"points": [
					{"pos": Vector3(0, 0, 0), "model": "data_recorder", "prompt": "Switch on the gauge"},
					{"pos": Vector3(0, 0, 0), "at": "gauge_2", "model": "data_recorder", "prompt": "Switch on the gauge"},
					{"pos": Vector3(0, 0, 0), "at": "gauge_3", "model": "data_recorder", "prompt": "Switch on the gauge", "lore": ["Quake Gauge", "First numbers", ["Shock. Forty minutes of silence. Shock. Forty minutes of silence. Shock.", "The next one is due now."]]}]},
			{"type": "reach", "eruption": true, "pos": Vector3.ZERO, "radius": 5.0, "at": "lookout_cover",
				"comms": [["Ridge Scout", "Look at the fleas! When they run, you run! Get to the shed below my tower, rocks are coming down!"]]},
			{"type": "slice", "eruption": true, "at": "refinery_cover", "pos": Vector3(0, 0, 1.5), "yaw": 180.0, "difficulty": 2, "label": "Ashfall Storm Siren", "desc": "The Empire locked the refinery's siren, because every alarm costs a shift of work.",
				"comms": [["Ridge Scout", "The refinery! Their siren has been locked for a month, and nobody there knows what is coming. Take a speeder and slice it open!"]]},
			{"comms": [["Foreman", "Everybody under the roofs, now! Whoever switched that siren back on: I owe you two hundred workers."], ["Ridge Scout", "Forty minutes, to the second. A mountain does not own a clock. Come up here, I will show you where the shocks begin."]]},
		],
	},
	"q_ignis_mine": {
		"planet": "ignis", "site": "mine_entrance",
		"gate": {"model": "sanctum_gate", "pos": Vector3(0, 0, -4), "until": 4},
		"steps": [
			{},
			{"comms": [["Smelter Boss", "You are the one who opened the containers? Come to the foundry hall in Cinderforge. We talk inside, where it is loud."]]},
			{"type": "foes", "kind": "trooper", "spots": [Vector3(3, 0, 6), Vector3(12, 0, 5), Vector3(8, 0, 13), Vector3(17, 0, 10), Vector3(1, 0, 15), Vector3(14, 0, 18)],
				"comms": [["Smelter Boss", "That hole under the Bastion is the Deep Shift. No bell has ever rung there. Clear the yard, and then get our people out."]],
				"scene": {"near": 70, "shots": [
					[null, Vector3(26, 15, 32), null, Vector3(4, 1, 2), 2.8, "", ""],
					[Vector3(26, 15, 32), Vector3(-6, 9, 28), Vector3(4, 1, 2), Vector3(0, 2, -4), 6.0, "Smelter Boss", "Six generations of us have dug on this planet. Nobody ever needed cages for it."],
					[Vector3(-6, 9, 28), null, Vector3(0, 2, -4), null, 2, "", ""]]}},
			{"type": "slice", "pos": Vector3(6.4, 0, -1.5), "yaw": 0.0, "difficulty": 2, "label": "Deep Shift Gate", "desc": "One lock holds the gate of the mine and all the cages.",
				"comms": [["Mine Overseer", "Intruders in the yard! Seal the gate. The shift goes on."], ["Smelter Boss", "One console locks the gate and the cages. Slice it."]]},
			{"type": "use",
				"comms": [["Smelter Boss", "The cages are open. Get them out! And if there is a loud young one with a barge pilot's jacket... please."]],
				"points": [
					{"pos": Vector3(18, 0, 2), "yaw": -20.0, "model": "creature_cage", "prisoner": "Miner", "prompt": "Let the prisoner out"},
					{"pos": Vector3(22, 0, 7), "yaw": -60.0, "model": "creature_cage", "prisoner": "Miner", "prompt": "Let the prisoner out", "lore": ["Freed Miner", "Prisoner of the Deep Shift", ["People from a transport were here too, the Meridian Star. Good people. They shared their water.", "Two days ago a cruiser took them away, the Ironclad. An engineer called Pell told us to keep singing."]]},
					{"pos": Vector3(22, 0, 14), "yaw": -90.0, "model": "creature_cage", "prisoner": "Tavi Brek", "prompt": "Let the prisoner out", "lore": ["Tavi Brek", "Barge pilot of Slag Harbor", ["You took your time! Three weeks I have been telling them that somebody would come.", "Did the Factor ring the bell for me? ...No. I thought so.", "That drill in there shakes the whole mountain, every forty minutes. Blow it up. I would, but they took my jacket and everything in it."]]}]},
			{"type": "use", "guards": {"kind": "heavy", "alert": true, "spots": [Vector3(-2, 0, -9), Vector3(2, 0, -11)]},
				"comms": [["Tavi Brek", "Three charges: the motor, the pump, and the big gear. My people keep their blasting sticks behind the drill."]],
				"points": [
					{"pos": Vector3(-1.8, 0, -8), "model": "tractor_coupling", "prompt": "Set a charge on the motor"},
					{"pos": Vector3(1.8, 0, -11), "model": "tractor_coupling", "prompt": "Set a charge on the pump"},
					{"pos": Vector3(-1.8, 0, -14), "model": "tractor_coupling", "prompt": "Set a charge on the gear", "lore": ["Overseer's Desk", "Drill plan", ["'Depth reached. Beskar vein confirmed below the clan's old boundary stones. DS-1 needs forty tons.'", "'Local warnings about pressure in the volcano: superstition. Continue.'"]]}]},
			{"type": "flee", "eruption": true, "pos": Vector3(0, 0, -10), "dist": 62.0, "secs": 40.0, "late": ["Tavi Brek", "The first charge went off! The others hold a little longer. Run!"],
				"comms": [["Tavi Brek", "The sticks are burning! Out, out, out! And do not stand still, the mountain has noticed!"]]},
		],
	},
	"q_ignis_volcano": {
		"planet": "ignis", "site": "volcano_foot",
		"steps": [
			{"comms": [["Foundry Armorer", "The drill is silent, but the ground is not. Come to me before you do anything else. This concerns my family, and all of Slag Harbor."]]},
			{"type": "foes", "kind": "trooper", "hp": 1.2, "spots": [Vector3(-4, 0, -3), Vector3(5, 0, -2), Vector3(0, 0, -7), Vector3(-7, 0, 5), Vector3(7, 0, 6), Vector3(0, 0, 9)],
				"comms": [["Foundry Armorer", "The Empire has sent surveyors to the foot of the Anvil. They want to start a new drill. Send them home."]],
				"scene": {"near": 80, "shots": [
					[null, Vector3(20, 9, 26), null, Vector3(0, 8, -30), 2.8, "", ""],
					[Vector3(20, 9, 26), Vector3(-14, 12, 24), Vector3(0, 8, -30), Vector3(0, 30, -90), 6.5, "Foundry Armorer", "The Anvil. My family gave it that name. Everything we ever made began up there."],
					[Vector3(-14, 12, 24), null, Vector3(0, 30, -90), null, 2, "", ""]]}},
			{"type": "use", "ordered": true, "eruption": true, "back": "volcano_foot",
				"comms": [["Foundry Armorer", "Three old lamps mark the way up. Light them, so that you find the path back down in the ash. And keep moving when the rocks fall."]],
				"points": [
					{"pos": Vector3(0, 0, 0), "at": "volcano_ledge_1", "model": "forge_valve", "prompt": "Light the first lamp", "lore": ["Clan Varr", "Words on the first lamp", ["'Climb with empty hands. You will need them for the way back.'"]]},
					{"pos": Vector3(0, 0, 0), "at": "volcano_ledge_2", "model": "forge_valve", "prompt": "Light the second lamp", "lore": ["Clan Varr", "Words on the second lamp", ["'Half of us wanted to sell. Half of us did not. We stood here and shouted until the mountain answered.'"]]},
					{"pos": Vector3(0, 0, 0), "at": "volcano_ledge_3", "model": "forge_valve", "prompt": "Light the third lamp", "lore": ["Clan Varr", "Words on the third lamp", ["'I, Oru Varr, closed the sluice and sent my own people home. Better no beskar than beskar for everybody who pays.'", "'If you read this, the mountain is full again. Open it. And be better than we were.'"]]}]},
			{"type": "use", "at": "volcano_rim", "back": "volcano_ledge_3",
				"comms": [["Foundry Armorer", "The sluice is at the rim. When it opens, the lava runs down the clan's channel to the forge, and not over the roofs of Slag Harbor."]],
				"points": [{"pos": Vector3(0, 0, 0), "at": "volcano_rim", "model": "forge_valve", "prompt": "Open Oru Varr's sluice"}]},
			{"type": "use", "at": "volcano_rim", "back": "volcano_ledge_3", "event": ["gather", {"item": "beskar"}],
				"comms": [["Tavi Brek", "The lake is going down! I can see it from the pier! They are ringing the bell, do you hear it? They are ringing it twice!"], ["Foundry Armorer", "There is one thing left up there. The vein at the rim, the first beskar this planet ever gave us. Leave a tenth in the rock. The rest is yours."]],
				"scene": {"shots": [
					[null, Vector3(4, 5, 6), null, Vector3(0, 1, 0), 2.4, "", ""],
					[Vector3(4, 5, 6), Vector3(7, 12, 12), Vector3(0, 1, 0), Vector3(-60, -60, 160), 6.0, "Foundry Armorer", "Two hundred years. Look at it run, Oru. It still knows the way."],
					[Vector3(7, 12, 12), null, Vector3(-60, -60, 160), null, 2, "", ""]]},
				"points": [{"pos": Vector3(2.4, 0, -1.6), "at": "volcano_rim", "model": "supply_cache", "prompt": "Take the beskar from the rim"}]},
		],
	},
	"dyn_shipyard": {
		"planet": "ignis", "site": "shipyard_deck",
		"steps": [
			{"type": "use", "guards": {"kind": "trooper", "spots": [Vector3(-30, 0, 30), Vector3(30, 0, 30), Vector3(-34, 0, 10)]},
				"comms": [["Shipyard Crew", "The Empire caught us losing parts on purpose. Their answer has a timer. Three bombs, two at the southern cranes and one at the tower!"]],
				"points": [
					{"pos": Vector3.ZERO, "at": "shipyard_bomb_1", "model": "supply_cache", "hide": true, "prompt": "Defuse the bomb"},
					{"pos": Vector3.ZERO, "at": "shipyard_bomb_2", "model": "supply_cache", "hide": true, "prompt": "Defuse the bomb"},
					{"pos": Vector3.ZERO, "at": "shipyard_bomb_3", "model": "supply_cache", "hide": true, "prompt": "Defuse the bomb"}]},
			{"type": "defend", "pos": Vector3(0, 0, 40), "foes": 3, "kind": "trooper", "skiff": true,
				"comms": [["Shipyard Crew", "All three are cold! Now they are sending a skiff to do it by hand. Hold the deck until the next shift is here, that is two hundred of us."]]},
		],
	},
	"q_virelia_sanctuary": {
		"planet": "virelia", "site": "poachers",
		"props": [{"model": "poacher_drill", "pos": Vector3(0, 0, -4), "yaw": 0.0}, {"model": "ship:firespray", "pos": Vector3(24, 0, -14), "yaw": 130.0}],
		"steps": [
			{},
			{"type": "foes", "kind": "raider", "hp": 1.1, "spots": [Vector3(-5, 0, 2), Vector3(5, 0, 3), Vector3(-8, 0, -7), Vector3(8, 0, -6), Vector3(0, 0, 8), Vector3(-2, 0, -14)],
				"comms": [["Sanctuary Keeper", "You are from the Meridian Star? Your people are hiding here with us, and now poachers have come. Their leader is a bounty hunter with a Firespray. Drive them out before they find anybody."]],
				"scene": {"near": 90, "shots": [
					[null, Vector3(28, 13, 24), null, Vector3(0, 2, -4), 2.8, "", ""],
					[Vector3(28, 13, 24), Vector3(-20, 9, 24), Vector3(0, 2, -4), Vector3(0, 2, -4), 6, "Sanctuary Keeper", "There. Do you hear it? That grinding is the drill. The groves have never been this silent."],
					[Vector3(-20, 9, 24), null, Vector3(0, 2, -4), null, 2, "", ""]]}},
			{"type": "use", "release": true,
				"comms": [["Sanctuary Keeper", "The mistwings will not harm you. Open the cages."]],
				"points": [
					{"pos": Vector3(-9, 0, 4), "yaw": 30.0, "model": "creature_cage", "prompt": "Open the cage"},
					{"pos": Vector3(10, 0, 5), "yaw": -40.0, "model": "creature_cage", "prompt": "Open the cage"},
					{"pos": Vector3(-7, 0, -12), "yaw": 110.0, "model": "creature_cage", "prompt": "Open the cage", "lore": ["Poacher's Note", "Pinned to the cage", ["'Buyer: Imperial Bioworks. They want them alive. They want to know why the crystals sing back.'"]]}]},
			{"type": "slice", "pos": Vector3(2.9, 0, 0.4), "yaw": 0.0, "bare": true, "difficulty": 2, "label": "Kyber Drill Controller", "desc": "Overload the drill's safety loop so it can never run again.",
				"comms": [["Sanctuary Keeper", "The drill still runs. Every turn of it hurts the vein. Slice it and shut it down for good."]]},
			{"comms": [["Sanctuary Keeper", "Listen. They are singing again. Come to the temple and rest a while, your people are waiting there. The hunter will not need his ship anymore."]]},
		],
	},
	"q_virelia_names": {
		"planet": "virelia", "site": "vault_camp",
		"props": [{"model": "escape_pod", "pos": Vector3(-1, 0.6, 1), "yaw": 200.0, "at": "lagoon_shore"}],
		"steps": [
			{"comms": [["Lio Farren", "You came down with us, didn't you? I am the one who counts. Come and find me on the plaza, please, I have a number that won't come out right."]]},
			{"comms": [["Lio Farren", "The Crystal Listener at the lagoon heard something fall, the night Dace brought us here. Nobody asked her what it was. Nobody but me."]]},
			{"type": "use", "at": "lagoon_shore",
				"comms": [["Crystal Listener", "It came down behind me, there on the shore. The crystals rang for an hour. By morning somebody had already opened it."]],
				"scene": {"near": 45, "shots": [
					[null, Vector3(-9, 5, -10), null, Vector3(0, 1, 0), 2.6, "", ""],
					[Vector3(-9, 5, -10), Vector3(-4, 2.6, -9), Vector3(0, 1, 0), Vector3(0, 1, 0), 5.0, "Lio Farren", "That's one of ours. Look at the seat straps. Pell tied every one of them with that silly double knot."],
					[Vector3(-4, 2.6, -9), null, Vector3(0, 1, 0), null, 1.9, "", ""]]},
				"points": [{"pos": Vector3(-5.6, 0, -1.6), "at": "lagoon_shore", "model": "data_recorder", "yaw": 30.0, "prompt": "Read the pod's log",
					"lore": ["Pod Log", "In a shaky voice", ["'This is Jun Marrin. The freighter had our pod on a cable, and the cable broke. I'm fine. My brother Dov is still up there with the others, so I'm going to find him.'", "'There are people with lamps on the other shore. I think they are friendly.'", "Under the seat lies a torn strap with a price on it. Poachers from the Sunken Vault pay by weight."]]}]},
			{"type": "foes", "kind": "raider", "hp": 1.1, "hush": true, "spots": [Vector3(-5, 0, 1), Vector3(5, 0, 2), Vector3(0, 0, -4), Vector3(-9, 0, -4), Vector3(6, 0, -5), Vector3(1, 0, 7)],
				"comms": [["Lio Farren", "Poachers. They camp on the rim of the Sunken Vault. Listen, the mist is closing. The locals call it the Hush. You can't see them, but they can't see you either. Go close."]]},
			{"type": "use", "hush": true,
				"comms": [["Lio Farren", "Is somebody there? Please tell me that somebody is there."]],
				"points": [
					{"pos": Vector3(-8, 0, -2), "yaw": 30.0, "model": "creature_cage", "prisoner": "Vault Diver", "prompt": "Let the prisoner out", "lore": ["Vault Diver", "From the Emerald Quay", ["You can breathe in that water. Don't ask me why, the crystals do it. But nobody tells you before they push you in.", "I lasted three days. That kid has been at it since your freighter came.", "They are pumping the vault dry. The old treasure hall has come out of the water already, and it sings at night."]]},
					{"pos": Vector3(8, 0, -2), "yaw": -30.0, "model": "creature_cage", "prisoner": "Jun Marrin", "prompt": "Let the prisoner out", "lore": ["Jun Marrin", "Passenger of the Meridian Star", ["You're from the Star! I sat behind you. You snore.", "I counted the days on the bars. Then I ran out of bars.", "Is Dov... Does my brother... You go first and tell him, will you? Then he can cry before I get there."]]}]},
			{"comms": [["Lio Farren", "Jun. Jun Marrin, row nine. I'm writing it down. Go up to Mistwood and tell Dov, he lives inside a tree now. I want to, but my knees say no, and he should hear it from the one who did it."]]},
		],
	},
	"q_virelia_vault": {
		"planet": "virelia", "site": "vault_ledge",
		"steps": [
			{"comms": [["Relic Broker", "You're the one who emptied the camp at the vault? Then come to my table on the Emerald Terraces. I bought something from those people that I should never have touched."]]},
			{"type": "foes", "kind": "raider", "hp": 1.2, "hush": true, "back": "vault_camp", "spots": [Vector3(-9, 0, 2.7), Vector3(-12, 0, 3.6), Vector3(-15.5, 0, 3), Vector3(-18, 0, 1.4), Vector3(1, 0, 4.5), Vector3(5, 0, 6.8)],
				"comms": [["Relic Broker", "They have pumped so much water out that the treasure hall is dry. What they want lies in there, and it won't let them take it. Hurry. They have started to talk about explosives."]],
				"scene": {"near": 70, "shots": [
					[null, Vector3(14, 22, 48), null, Vector3(-4, 0, 0), 2.8, "", ""],
					[Vector3(14, 22, 48), Vector3(-16, 12, 34), Vector3(-4, 0, 0), Vector3(-6, 2, -4), 6.0, "Relic Broker", "Eleven hundred years under water. People say the river broke in. It didn't. Somebody opened the gate and let it in, on purpose."],
					[Vector3(-16, 12, 34), null, Vector3(-6, 2, -4), null, 2, "", ""]]}},
			{"type": "use", "at": "vault_floor", "guards": {"kind": "raider", "at": "vault_floor", "spots": [Vector3(0, 0, -4), Vector3(9, 0, 29)]}, "back": "vault_ledge",
				"comms": [["Relic Broker", "Three pumps, down on the flooded floors. Every hour they run, the vault wakes up a little more, and not in a good mood. Walk down the stairs and keep walking. You can breathe in that water, the crystals see to it."]],
				"points": [
					{"pos": Vector3(-12, 0, -1), "at": "vault_floor", "model": "tractor_coupling", "prompt": "Stop the pump"},
					{"pos": Vector3(12, 0, -1), "at": "vault_floor", "model": "tractor_coupling", "prompt": "Stop the pump"},
					{"pos": Vector3(3, 0, 27), "at": "vault_floor", "model": "tractor_coupling", "prompt": "Stop the pump", "lore": ["Work Order", "Taped to the pump", ["'Client: Imperial Bioworks. Wanted: the resonance stone from the treasure hall, in one piece. Bonus for live mistwings.'", "'Purpose: the birds find crystal veins by their song. The client is building a machine that listens the same way. No forest will be too deep for it.'"]]}]},
			{"type": "song", "at": "vault_treasure",
				"comms": [["Sanctuary Keeper", "I can hear it from here! The treasure hall is singing, and it is waiting for an answer. Listen to the crystals, and then touch them in the same order. Take your time. It has waited for eleven hundred years."]],
				"points": [
					{"pos": Vector3(-5.8, 0, -1.8), "at": "vault_treasure", "crystal": true, "prompt": "Touch the crystal"},
					{"pos": Vector3(-4.9, 0, 2.4), "at": "vault_treasure", "crystal": true, "prompt": "Touch the crystal"},
					{"pos": Vector3(1.8, 0, 5.1), "at": "vault_treasure", "crystal": true, "prompt": "Touch the crystal"},
					{"pos": Vector3(5.4, 0, 2.7), "at": "vault_treasure", "crystal": true, "prompt": "Touch the crystal"}]},
			{"type": "use", "at": "vault_treasure", "event": ["gather", {"item": "kyber"}],
				"comms": [["Sanctuary Keeper", "It has answered you. The chest is open to you now. Take the stone, before anybody else learns the song."]],
				"points": [{"pos": Vector3(0.6, 0, -1.6), "at": "vault_treasure", "prompt": "Take the Homing Stone out of the chest",
					"lore": ["Sera Om", "Scratched into the lid", ["'I am the last of the nine. Tonight I put out the light and let the river in.'", "'Those who hunted us found us by it, as easily as our friends did. A light cannot choose.'", "'But a song only reaches those who listen. If you came here by the song, take the stone. And light it better than we did.'"]]}]},
		],
	},
	"q_virelia_light": {
		"planet": "virelia", "site": "observatory",
		"steps": [
			{"comms": [["Star Reader", "You have the stone? The Homing Stone? Then you must come up to the observatory. Run, if you can. No, don't run. Don't drop it."]]},
			{"type": "use", "at": "monolith_circle",
				"comms": [["Star Reader", "The nine teachers left their names at the Elder Monoliths, and a warning. Read them before we touch the light. I want to know what we are waking."]],
				"points": [
					{"pos": Vector3(-8, 0, -9), "at": "monolith_circle", "prompt": "Read the stone", "lore": ["Elder Monolith", "The first stone", ["'We were nine teachers and sixty children, lost in the mist belt, with no star to steer by.'", "'Then winged creatures came and sang, and we followed them down. This place found us. We did not find it.'"]]},
					{"pos": Vector3(3.5, 0, -11.5), "at": "monolith_circle", "prompt": "Read the stone", "lore": ["Elder Monolith", "The fourth stone", ["'We taught the great crystal the same song and set it on the hill, so that nobody has to be lost again.'", "'For three thousand years ships came home by it. We lit a lantern for each of them.'"]]},
					{"pos": Vector3(9.5, 0, -6.5), "at": "monolith_circle", "prompt": "Read the stone", "lore": ["Elder Monolith", "The ninth stone", ["'The tenth place stays empty. It belongs to whoever is still on the way.'", "'Do not fill it. Do not close the circle. A circle that is closed has stopped waiting.'"]]}]},
			{"type": "foes", "at": "monolith_circle", "kind": "trooper", "hp": 1.1, "alert": true, "spots": [Vector3(-6, 0, 16), Vector3(4, 0, 17), Vector3(10, 0, 13), Vector3(-12, 0, 12), Vector3(0, 0, 21), Vector3(14, 0, 18)],
				"comms": [["Bioworks Officer", "There! The stone is with the outsider. Spread out, and keep that thing in one piece. Lord Vader has asked about it by name."], ["Star Reader", "Imperials, behind you!"]]},
			{"type": "use",
				"comms": [["Star Reader", "Up to the observatory! The great crystal has a hollow at its foot. I always thought that a piece had broken off. It was never broken, it was an empty hand."]],
				"points": [{"pos": Vector3(0, 0, 6.2), "model": "data_recorder", "prompt": "Put the Homing Stone into the crystal"}]},
			{"type": "defend", "pos": Vector3(0, 0, 11), "foes": 3, "kind": "trooper", "skiff": true, "beam": true,
				"comms": [["Star Reader", "It's waking! Do you see it? It needs a few minutes to find its voice, and the Bioworks people have a skiff. Don't let them near the crystal!"]],
				"scene": {"shots": [
					[null, Vector3(18, 5, 26), null, Vector3(0, 12, 0), 2.6, "", ""],
					[Vector3(18, 5, 26), Vector3(34, 10, 46), Vector3(0, 12, 0), Vector3(0, 52, 0), 6.5, "Star Reader", "Eleven hundred years. My teacher waited for this, and her teacher too. From up there you'd only see mist. But you would hear it."],
					[Vector3(34, 10, 46), null, Vector3(0, 52, 0), null, 2, "", ""]]}},
			{"type": "use", "at": "south_cliffs", "beam": true,
				"comms": [["Star Reader", "Somebody answers. Somebody ANSWERS! A small ship, no, a pod, very cold, very far out. It is turning by itself. It comes down in the south, at the cliffs!"], ["Lio Farren", "Is it one of ours? What does it say on the hull? Tell me what it says on the hull."]],
				"scene": {"near": 60, "shots": [
					[null, Vector3(-12, 6, -14), null, Vector3(0, 1, 0), 2.6, "", ""],
					[Vector3(-12, 6, -14), Vector3(-5, 2.6, -9), Vector3(0, 1, 0), Vector3(0, 1, 0), 5.5, "Lio Farren", "Meridian Star, pod two. That was the first one out, before we reached the planet. We all thought... I wrote her name down every evening anyway."],
					[Vector3(-5, 2.6, -9), null, Vector3(0, 1, 0), null, 2, "", ""]]},
				"points": [{"pos": Vector3(0, 0.6, 0), "at": "south_cliffs", "model": "escape_pod", "yaw": 160.0, "prisoner": "Ana Farren", "prompt": "Open the pod",
					"lore": ["Ana Farren", "Passenger of the Meridian Star", ["Cold. Is it... Are we there? I put us all to sleep when the air got thin. Five weeks, says the clock. It can't be five weeks.", "I dreamed that somebody was singing, and that the pod turned round to listen.", "My husband was in the row behind me. Lio. He counts things when he is frightened. Did he...?"]]}]},
			{"type": "use", "at": "vista_pool", "beam": true,
				"comms": [["Lio Farren", "She's here. She's here. I can't... Thank you. I'll count properly tomorrow."], ["Lantern Attendant", "One lantern for every traveller who came home. Yours has been ready since the day you landed, and you never came to collect it. Follow the lantern path to its end. It is time."]],
				"scene": {"near": 40, "shots": [
					[null, Vector3(10, 6, 14), null, Vector3(-6, 1, -4), 2.6, "", ""],
					[Vector3(10, 6, 14), Vector3(-1, 3, 3), Vector3(-6, 1, -4), Vector3(-8, 1, -6), 6.0, "Lantern Attendant", "You keep asking when the others will be home. Nobody has asked you yet. So I am asking. Are you?"],
					[Vector3(-1, 3, 3), null, Vector3(-8, 1, -6), null, 2, "", ""]]},
				"points": [{"pos": Vector3(-8, 0, -6), "at": "vista_pool", "model": "res://assets/models/worlds/virelia/virelia_stone_lantern.glb", "prompt": "Light your own lantern",
					"lore": ["Your lantern", "At the end of the path", ["It burns quietly, like all the others.", "Beside it stands an empty one. A small sign hangs from it, in Lio's handwriting: 'Pell'."]]}]},
		],
	},
	"dyn_mistwings": {
		"planet": "virelia", "sites": ["south_cliffs", "vault_camp", "poachers"],
		"steps": [
			{"type": "foes", "kind": "raider", "hush": true, "spots": [Vector3(-4, 0, 1), Vector3(4, 0, 2), Vector3(0, 0, -5), Vector3(7, 0, -3)],
				"comms": [["Mistwood Ranger", "New cages on the edge of the mist, and a few poachers who think nobody counts the birds. We do. Go in with the Hush and they'll never see you."]]},
			{"type": "use", "release": true,
				"comms": [["Mistwood Ranger", "Now the cages. Step back when you open them, they are in a hurry."]],
				"points": [
					{"pos": Vector3(-7, 0, -2), "yaw": 30.0, "model": "creature_cage", "prompt": "Open the cage"},
					{"pos": Vector3(7, 0, 1), "yaw": -40.0, "model": "creature_cage", "prompt": "Open the cage"},
					{"pos": Vector3(1, 0, -7), "yaw": 110.0, "model": "creature_cage", "prompt": "Open the cage"}]},
			{"type": "defend", "pos": Vector3.ZERO, "foes": 3, "kind": "raider",
				"comms": [["Mistwood Ranger", "Their friends saw the birds go up. Send them home as well, then the groves have a quiet night."]]},
		],
	},
	"q_cr90_heist": {
		"space": "kessara", "offset": Vector3(-1100, 120, -1200),
		"host": {"ship": "cr90_corvette"},
		"steps": [
			{"comms": [["Holonet Syndicate", "Target is the corvette Tantive's Shadow. Slice her hangar relay from any slicing console, then go up and meet her."]]},
			{"type": "ties", "pos": Vector3(0, 30, 60),
				"comms": [["Holonet Syndicate", "Her bay shield is down and she just launched her escort. Deal with the TIEs first."]],
				"scene": {"near": 2200, "shots": [
					[null, Vector3(120, 55, 190), null, Vector3(0, 0, 0), 3, "", ""],
					[Vector3(120, 55, 190), Vector3(-130, 34, 120), Vector3(0, 0, 0), Vector3(0, 0, -20), 6.5, "Holonet Syndicate", "Tantive's Shadow. She has outrun every blockade in the sector. Tonight she stops for you."],
					[Vector3(-130, 34, 120), null, Vector3(0, 0, -20), null, 2.6, "", ""]]}},
			{"type": "dock", "comms": [["Holonet Syndicate", "The bay at the stern is open. Fly in slow and set down."]]},
			{"type": "foes", "kind": "trooper", "spots": [Vector3(-6, 0.5, 5), Vector3(6, 0.5, 5), Vector3(-9, 0.5, 9), Vector3(-3, 5.3, -20), Vector3(3, 5.3, -20), Vector3(0, 5.3, -28)],
				"comms": [["Imperial Officer", "Intruders in the hangar! Seal the ramp and hold the command deck!"]]},
			{"type": "slice", "pos": Vector3(8.8, 5.15, -22), "yaw": -90.0, "bare": true, "difficulty": 2, "label": "Corvette Command Codes", "desc": "Overwrite the captain's authority codes and the ship is yours.",
				"comms": [["Holonet Syndicate", "Up the ramp to the command deck. Overwrite her command codes and she belongs to you."]]},
		],
	},
	"q_arquitens_board": {
		"space": "ignis", "offset": Vector3(1000, -60, -1300),
		"host": {"ship": "arquitens_cruiser"},
		"steps": [
			{"type": "ties", "pos": Vector3(0, 30, 60),
				"comms": [["Holonet Syndicate", "The cruiser Ironclad patrols the lanes above Ignis Prime. Break her escort wing."]],
				"scene": {"near": 2200, "shots": [
					[null, Vector3(130, 60, 200), null, Vector3(0, 0, 0), 3, "", ""],
					[Vector3(130, 60, 200), Vector3(-140, 36, 130), Vector3(0, 0, 0), Vector3(0, 0, -20), 6.5, "Holonet Syndicate", "The Ironclad. Commander Rhess has never lost a ship. She will not enjoy tonight."],
					[Vector3(-140, 36, 130), null, Vector3(0, 0, -20), null, 2.6, "", ""]]}},
			{"comms": [["Holonet Syndicate", "Her docking locks are still sealed. Slice them from any slicing console, then come back to her."]]},
			{"type": "dock", "comms": [["Holonet Syndicate", "Locks are open. They know you are coming, so do not stay on the pad."]]},
			{"type": "use", "guards": {"kind": "trooper", "spots": HANGAR_SPOTS},
				"comms": [["Holonet Syndicate", "Three generators feed her turbolasers. Set charges on all of them before the crew can turn the guns on you."]],
				"points": [
					{"pos": Vector3(-10, 0.38, 26), "model": "tractor_coupling", "prompt": "Set a charge on the generator"},
					{"pos": Vector3(10, 0.38, 26), "model": "tractor_coupling", "prompt": "Set a charge on the generator"},
					{"pos": Vector3(9.5, 0.38, 5), "model": "tractor_coupling", "prompt": "Set a charge on the generator", "lore": ["Duty Roster", "Taped to the generator", ["'Commander Rhess wants the Cinderforge ingots aboard before the inspection.'", "Below it a list of prisoners from the Meridian Star. Half of them are marked: 'sent to DS-1'.", "One name on it is Pell, the engineer who gave you her seat in the pod."]]}]},
			{"type": "foes", "kind": "heavy", "spots": BRIDGE_SPOTS,
				"comms": [["Commander Rhess", "You think a few charges will stop the Ironclad? Command guard, to me!"]]},
		],
	},
	"q_venator_coup": {
		"space": "virelia", "offset": Vector3(-900, 60, -1500),
		"host": {"ship": "venator_destroyer"},
		"steps": [
			{"type": "ties", "pos": Vector3(0, 60, 80),
				"comms": [["Holonet Syndicate", "The Resolute Dawn vanished with her clone crew nineteen years ago. Now she is back above Virelia, under Imperial colors."], ["Holonet Syndicate", "Her fighter screen is up. Thin it out."]],
				"scene": {"near": 2400, "shots": [
					[null, Vector3(190, 90, 300), null, Vector3(0, 0, 0), 3, "", ""],
					[Vector3(190, 90, 300), Vector3(-210, 50, 190), Vector3(0, 0, 0), Vector3(0, 0, -40), 8, "Holonet Syndicate", "Nineteen years. Look at the red on her hull, they never even painted it over."],
					[Vector3(-210, 50, 190), null, Vector3(0, 0, -40), null, 2.6, "", ""]]}},
			{"comms": [["Holonet Syndicate", "Old Republic hull, old Republic ciphers. Slice her hangar grid from any slicing console."]]},
			{"type": "dock", "comms": [["Holonet Syndicate", "The grid is down. Set down in the main bay."]]},
			{"type": "foes", "kind": "trooper", "spots": [Vector3(-7, 0.5, 5), Vector3(7, 0.5, 5), Vector3(-12, 0.5, 9), Vector3(12, 0.5, 10), Vector3(-4, 0.5, 3), Vector3(4, 0.5, 3), Vector3(-10, 0.5, 30), Vector3(10, 0.5, 30)],
				"comms": [["Hangar Control", "Unregistered ship on the deck. All squads, open fire!"]]},
			{"type": "slice", "pos": Vector3(-12.0, 0.38, 8.0), "yaw": 90.0, "difficulty": 3, "label": "Venator Reactor Override", "desc": "Drop the reactor to idle so the crew cannot scuttle the ship.",
				"comms": [["Holonet Syndicate", "They are trying to blow the reactor instead of losing her. Override it, quickly."]]},
			{"type": "defend", "pos": Vector3(0, 5.3, -24), "foes": 4, "kind": "heavy", "spots": [Vector3(-7, 0.5, 6), Vector3(7, 0.5, 6), Vector3(-9, 0.5, 12), Vector3(9, 0.5, 12), Vector3(0, 0.5, 4), Vector3(0, 0.5, 9)],
				"comms": [["CT-8841", "'...if anyone finds this ship, do not let them use her against the people we swore to protect...' An old recording, on repeat."], ["Holonet Syndicate", "Take the bridge and hold it. The last of the garrison is coming up the ramp."]]},
		],
	},
	"q_darth_vader": {
		"planet": "ignis", "site": "sanctum", "floor": true,
		"gate": {"model": "sanctum_gate", "pos": Vector3(0, 0.3, 22), "until": 3},
		"steps": [
			{},
			{"type": "foes", "kind": "heavy", "spots": [Vector3(-7, 0, 31), Vector3(7, 0, 31), Vector3(-3, 0, 28), Vector3(3, 0, 28), Vector3(0, 0, 36)],
				"comms": [["Holonet Priority Alert", "The Obsidian Sanctum. Nobody we sent there has answered since. His guards stand at the gate."]],
				"scene": {"near": 100, "shots": [
					[null, Vector3(22, 16, 58), null, Vector3(0, 5, 10), 2.8, "", ""],
					[Vector3(22, 16, 58), Vector3(-16, 9, 46), Vector3(0, 5, 10), Vector3(0, 4, 20), 6.5, "Holonet Priority Alert", "They built it out of black glass, around something that was already here."],
					[Vector3(-16, 9, 46), null, Vector3(0, 4, 20), null, 2, "", ""]]}},
			{"type": "slice", "pos": Vector3(5.6, 0, 26.5), "yaw": 0.0, "difficulty": 4, "label": "Obsidian Gate Seal", "desc": "A seal of the Inquisitorius. It was not made to keep people out. It was made to keep them in.",
				"comms": [["Holonet Priority Alert", "Break the seal. When the gate opens there is no way back but through him."]]},
			{"type": "boss", "pos": Vector3(0, 0.4, -6),
				"scene": {"shots": [
					[null, Vector3(0, 3.4, 17), null, Vector3(0, 2, -6), 3.4, "", ""],
					[Vector3(2.6, 0.9, 0.4), Vector3(1, 1.7, -2.6), Vector3(0, 1.6, -6), Vector3(0, 1.9, -6), 5.5, "Darth Vader", "I have been waiting for you."],
					[Vector3(1, 1.7, -2.6), null, Vector3(0, 1.9, -6), null, 3.2, "Holonet Priority Alert", "Block his swings, roll out of the red ones, and do not let him choose the distance!"]]}},
		],
	},
	# What no other mission has (arrival, doors, helm, superlaser, Vader, explosion) is in DeathStar. y 0 is the deck of Bay 327.
	"q_death_star": {
		"space": "death_star", "offset": Vector3(-1900, -428.5, 251),
		"props": [{"model": "ship:tie_in", "pos": Vector3(14.5, 0.1, 14), "yaw": 180.0}],
		"host": {"model": "death_star_interior", "pad": Vector3(0, 0.1, 6), "entry": Vector3(-6, 0.3, 14), "min": Vector3(-28.5, -14, -127), "max": Vector3(101, 18, 24.5), "launch": Vector3(0, 9, 110), "moor": Vector3(70, 15, 130)},
		"steps": [
			{"comms": [["Holonet Priority Alert", "Every listening post between here and Virelia has gone quiet. Something the size of a moon is on its way. Imperial traffic calls it DS-1."],
				["Holonet Priority Alert", "Its hangar locks are already on the military net. Slice the codes for Docking Bay 327 from any slicing console, and we have a way in before it is here."]]},
			{"type": "ties", "pos": Vector3(0, 40, 160),
				"comms": [["Holonet Priority Alert", "Station fighters inbound. Clear a path to Bay 327, on the side that faces away from Virelia."]]},
			{"type": "dock", "comms": [["Holonet Priority Alert", "Your codes have opened Bay 327. Go in slow, and do not stay long on that deck."]],
				"scene": {"shots": [
					[null, Vector3(120, 70, 420), null, Vector3(0, 4, 0), 3, "", ""],
					[Vector3(120, 70, 420), Vector3(-30, 24, 150), Vector3(0, 4, 0), Vector3(0, 4, 0), 7, "Holonet Priority Alert", "Bay 327. Every ship that ever flew in there was pulled in."],
					[Vector3(-30, 24, 150), null, Vector3(0, 4, 0), null, 2.6, "", ""]]}},
			{"type": "infiltrate", "respawn": Vector3(-6, 0.3, 14),
				"guards": {"kind": "trooper", "spots": [Vector3(-14, 0.3, 0), Vector3(13, 0.3, 2), Vector3(4, 0.3, -14), Vector3(-9, 0.3, -72), Vector3(9, 0.3, -70), Vector3(12, 0.3, -79), Vector3(-5, 0.3, -80), Vector3(2, 0.3, -73)]},
				"comms": [["Bay Control", "TK-421, why aren't you at your post? That ship has no clearance."],
					["Holonet Priority Alert", "The overbridge is beyond the blast door at the back of the bay. A charge will open it, and the whole station will hear. There is also an air pipe in the left wall, if you don't mind crawling."]],
				"points": [
					{"pos": Vector3(-13, 1.0, -24.3), "prompt": "Blow the blast door open (loud)", "way": "door"},
					{"pos": Vector3(-21.4, 0.6, -15), "prompt": "Pry the air pipe's grate open (quiet)", "way": "vent"}]},
			{"type": "foes", "kind": "trooper", "hp": 1.3, "respawn": Vector3(-13, 0.4, -61), "spots": [Vector3(0, 5.8, -112), Vector3(11, 5.3, -103), Vector3(-9, 5.3, -109), Vector3(9, 5.3, -111), Vector3(-13, 5.3, -119), Vector3(13, 5.3, -119)],
				"comms": [["Imperial Officer", "Commence primary ignition on my mark. Target: the settlement moon Virelia."]]},
			{"type": "steer", "respawn": Vector3(-13, 0.4, -61),
				"points": [{"pos": Vector3(0, 5.6, -115.6), "prompt": "Take the helm"}],
				"comms": [["Holonet Priority Alert", "The cell blocks open from that console too. Your people are running for the prison ships!"],
					["Holonet Priority Alert", "If she blows up here, Virelia burns with her. Take the helm and push her away from the moon. She is heavy, so go gently."]],
				"scene": {"shots": [
					[Vector3(4, 8.6, -104), Vector3(1.5, 7.6, -110), Vector3(0, 6, -125), Vector3(0, 5.5, -160), 6.5, "Holonet Priority Alert", "That is Virelia in the window. The Empire found out who hides there, and it wants the kyber under the forest. It does not care what is left of the moon."]]}},
			{"type": "use", "respawn": Vector3(23, 0.4, -75), "guards": {"kind": "trooper", "spots": [Vector3(64, 0.3, -81), Vector3(64, 0.3, -69), Vector3(76, 0.3, -84), Vector3(6, 0.3, -72)]},
				"comms": [["Holonet Priority Alert", "Far enough! Now the reactor, down the ramp and east of the hall. Three regulators keep the core calm. Tear all three out and she takes herself apart."]],
				"points": [
					{"pos": Vector3(80.2, 0, -75), "model": "death_star_regulator", "yaw": 90.0, "prompt": "Pull the reactor regulator"},
					{"pos": Vector3(72, 0, -66.8), "model": "death_star_regulator", "yaw": 0.0, "prompt": "Pull the reactor regulator"},
					{"pos": Vector3(72, 0, -83.2), "model": "death_star_regulator", "yaw": 180.0, "prompt": "Pull the reactor regulator", "lore": ["Maintenance Terminal", "DS-1, main reactor", ["'The regulators must never be pulled while the core is running.'", "Somebody added by hand: 'I told them a single engineer could end all of this. They laughed. Galen.'"]]}]},
			{"type": "escape", "secs": 105.0, "dist": 1500.0, "respawn": Vector3(23, 0.4, -75), "guards": {"kind": "trooper", "alert": true, "spots": [Vector3(-13, 0.3, -46), Vector3(13, 0.3, -21), Vector3(0, 0.3, -14)]},
				"scene": {"shots": [
					[Vector3(5, 1.3, -74), Vector3(2.5, 1.5, -77.5), Vector3(0, 1.7, -84), Vector3(0, 1.8, -84), 4.0, "Darth Vader", "So. You are the one."]]},
				"comms": [["Station Alarm", "Main reactor unstable. All hands abandon the station."], ["Holonet Priority Alert", "Vader is in the hall! You can't stop him, so don't try. Run past him, back to your ship, and get far away!"],
					["Holonet Priority Alert", "That TIE Interceptor on the deck? I have set her to follow you home."]]},
		],
	},

	# Track B, chosen by template id. "sites" are picked by the mission's id, so repeats move around.
	"dyn_convoy_intercept": {
		"space": "kessara", "offset": Vector3(700, 40, -1500),
		"props": [{"model": "ship:cr90_corvette", "pos": Vector3(0, 0, -160), "yaw": 0.0}],
		"steps": [
			{"type": "ties", "pos": Vector3(0, 20, 60), "comms": [["Frontier Ops", "Convoy dead ahead, running without lights. Break the escort."]]},
			{"type": "collect", "model": "cargo_pod", "radius": 42.0, "spots": [Vector3(0, 10, 130), Vector3(120, 40, 220), Vector3(-130, -20, 260), Vector3(40, -50, 380), Vector3(-60, 60, 460)],
				"comms": [["Frontier Ops", "They dumped their cargo to run faster. Fly close to the pods and your ship will tag them."]]},
		],
	},
	"dyn_raider_sweep": {
		"planet": "kessara", "sites": ["sweep_a", "sweep_b", "sweep_c"],
		"props": [{"model": "raider_camp", "pos": Vector3.ZERO, "yaw": 0.0}],
		"steps": [
			{"type": "foes", "kind": "raider", "spots": CAMP_SPOTS, "comms": [["Frontier Ops", "A new raider camp, and three missing caravans. That is not a coincidence."]]},
			{"type": "use", "comms": [["Frontier Ops", "Find the stolen goods and tag them for pickup."]],
				"points": [{"pos": Vector3(6.5, 0, -6), "yaw": 40.0, "model": "supply_cache", "prompt": "Tag the stolen goods"}, {"pos": Vector3(-7, 0, -3), "yaw": -60.0, "model": "supply_cache", "prompt": "Tag the stolen goods"}]},
		],
	},
	"dyn_orbital_tie_purge": {
		"space": "kessara", "offset": Vector3(-800, 160, -1000),
		"props": [{"model": "comm_relay", "pos": Vector3.ZERO, "yaw": 20.0}],
		"steps": [
			{"type": "ties", "pos": Vector3.ZERO, "comms": [["Frontier Ops", "The TIEs guard a listening post. That is how they find our ships."]]},
			{"type": "uplink", "pos": Vector3.ZERO, "radius": 170.0, "secs": 20.0, "ties": 2,
				"comms": [["Frontier Ops", "Stay close to the relay and let your ship's computer slice it. More fighters will come, so keep moving."]]},
		],
	},
	"dyn_cruiser_hijack": {
		"space": "kessara", "offset": Vector3(150, 260, -2300),
		"host": {"ship": "arquitens_cruiser"},
		"steps": [
			{"type": "ties", "pos": Vector3(0, 40, 120),
				"comms": [["Slicer Friend", "There she is, the Tyrant's Hand. Get rid of her fighters and I will show you a trick."]]},
			{"type": "uplink", "pos": Vector3(0, 10, 40), "radius": 210.0, "secs": 18.0, "ties": 2,
				"comms": [["Slicer Friend", "Now stay close to her hull. Your ship talks to her docking computer and tells it a very good lie."]]},
			{"type": "dock", "comms": [["Slicer Friend", "Locks are open. She thinks you are the supply shuttle. Set down in the hangar."]]},
			{"type": "foes", "kind": "trooper", "spots": [Vector3(-7, 0.5, 6), Vector3(7, 0.5, 8), Vector3(0, 0.5, 4), Vector3(-3, 5.3, -20), Vector3(4, 5.3, -24), Vector3(3, 5.3, -30)],
				"comms": [["Deck Officer", "That is not the supply shuttle! Security to the hangar!"]]},
			{"type": "slice", "pos": Vector3(8.8, 5.15, -22), "yaw": -90.0, "bare": true, "difficulty": 3, "label": "Tyrant's Hand Helm Control", "desc": "Lock the crew out and give the helm to the person standing next to it. You.",
				"comms": [["Slicer Friend", "Bridge console, right side. Hack it and the whole ship listens to you."]]},
			{"type": "ties", "prize": true, "pos": Vector3(0, 40, 300),
				"comms": [["Slicer Friend", "She is yours! Take the captain's helm at the front of the bridge."], ["Imperial Relief Wing", "Tyrant's Hand, you are off course. Respond. Tyrant's Hand?"]]},
		],
	},
	"dyn_ore_defense": {
		"planet": "ignis", "sites": ["ore_a", "ore_b", "ore_c"],
		"props": [{"model": "drill_rig", "pos": Vector3.ZERO, "yaw": 0.0}],
		"steps": [
			{"type": "use", "points": [{"pos": Vector3(0, 0, 4.6), "prompt": "Start the drill"}],
				"comms": [["Frontier Ops", "The crew left the rig when the raiders came. Start it up again and keep it running."]]},
			{"type": "defend", "pos": Vector3.ZERO, "foes": 3, "kind": "raider", "comms": [["Frontier Ops", "That noise carries for miles. Here they come."]]},
			{"type": "use", "event": ["gather", {"item": "durasteel"}], "points": [{"pos": Vector3(6.0, 0, 1.6), "model": "supply_cache", "yaw": 0.0, "prompt": "Load the ore"}]},
		],
	},
	"q_lost_calf": {
		"planet": "kessara", "site": "lost_calf",
		"steps": [
			{"type": "massiffs", "count": 3,
				"comms": [["Jorru", "Is this thing on? Good. She ran north, straight away from the walls. Listen for her, she is not a quiet child."]],
				"scene": {"near": 48, "shots": [
					[null, Vector3(9, 4.5, 10), null, Vector3(0, 0.8, 0), 2.6, "", ""],
					[Vector3(9, 4.5, 10), Vector3(-8, 2.2, 8), Vector3(0, 0.8, 0), Vector3(0, 0.8, 0), 5.0, "Jorru", "That is her voice! They have her cornered. Make noise, shoot, wave your arms. Massiffs are cowards once it hurts."],
					[Vector3(-8, 2.2, 8), null, Vector3(0, 0.8, 0), null, 1.9, "", ""]]}},
			{"type": "calm", "prompt": "Let Nila smell your hand",
				"comms": [["Jorru", "They are running! Now go to her slowly. Hold out your hand and let her come to you."]]},
			{"type": "lead", "at": "herder_camp",
				"comms": [["Jorru", "She will follow you now. Do not lose her, her legs are short, and shooting scares her."]]},
			{"type": "herder", "at": "herder_camp",
				"scene": {"near": 40, "shots": [
					[null, Vector3(8, 3, 9), null, Vector3(0, 1.2, 0), 2.2, "", ""],
					[Vector3(8, 3, 9), Vector3(3.5, 2, 6.5), Vector3(0, 1.2, 0), Vector3(0, 1.4, 0), 4.2, "Jorru", "Nila! You foolish, wonderful animal. Come here. Come here, both of you."],
					[Vector3(3.5, 2, 6.5), null, Vector3(0, 1.4, 0), null, 1.8, "", ""]]}},
		],
	},
	"dyn_distress_beacon": {
		"planet": "kessara", "sites": ["distress_a", "distress_b", "distress_c"],
		"props": [{"model": "escape_pod", "pos": Vector3.ZERO, "yaw": 200.0}],
		"survivor": Vector3(-3.4, 0, 1.0),
		"steps": [
			{"type": "reach", "pos": Vector3.ZERO, "radius": 16.0, "comms": [["Frontier Ops", "A pod is calling for help, and the signal is weak. We are not the only ones who can hear it."]]},
			{"type": "defend", "pos": Vector3.ZERO, "foes": 3, "kind": "raider", "comms": [["Survivor", "You are from the Meridian Star too? Thank the stars. No, look out, behind you!"]]},
			{"type": "slice", "pos": Vector3(3.6, 0, 2.4), "yaw": 0.0, "model": "data_recorder", "difficulty": 1, "label": "Escape Pod Recorder", "desc": "Unlock the pod's recorder so the next pod can be found.",
				"comms": [["Survivor", "There was another pod right behind ours. The recorder knows where it went, but I cannot open it."]]},
		],
	},
}


static func get_for(mission: Dictionary) -> Dictionary:
	return SCENARIOS.get(str(mission.get("template_id", mission.get("mission_id", ""))), {})


# Everything said in a mission up to and including step "upto": [[who, role, [lines]], ...]
static func transcript(mission: Dictionary, upto: int, force: bool = true) -> Array:
	var out: Array = []
	var sc: Dictionary = get_for(mission)
	var steps: Array = mission.get("steps", [])
	for i in mini(upto + 1, (sc.get("steps", []) as Array).size()):
		var d: Dictionary = sc["steps"][i]
		var radio: Array = (d.get("comms", []) as Array).map(func(c: Array) -> Array: return [c[0], "Radio", [c[1]]])
		if d.get("scene", {}).has("near"):
			out.append_array(radio)  # heard on the way there
		for shot: Array in (d.get("scene", {}).get("shots", []) as Array):
			if str(shot[6]) != "":
				out.append([shot[5], "", [shot[6]]])
		if not d.get("scene", {}).has("near"):
			out.append_array(radio)
		if str(steps[i].get("kind", "")) == "meditate" and i < upto:
			for c: Array in MeditationVision.words(str(steps[i].get("match_planet", "")), force):
				out.append([c[0], "Vision", [c[1]]])
		var points: Array = d.get("points", [])
		var found: int = points.size() if i < upto else int(steps[i].get("progress", 0))
		for p: Dictionary in points.slice(0, found):
			if p.has("lore"):
				out.append(p["lore"])
	return out


static func site_of(scenario: Dictionary, mission_id: String) -> Vector2:
	var key: String = str(scenario.get("site", ""))
	if scenario.has("sites"):
		var options: Array = scenario["sites"]
		key = str(options[absi(mission_id.hash()) % options.size()])
	return SITES.get(key, Vector2.ZERO)
