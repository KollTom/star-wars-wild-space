class_name VireliaPeople
extends RefCounted
# Who and what waits in the rooms of Virelia. All positions in metres of the world, as in VireliaPlaces.DOORS.

# People: position, yaw, look, name, title, colour, words
# Things: position on the floor, yaw, what the prompt says, kind (see "house_locker" in mos_vespera.gd), size of what lights up
const INSIDE: Dictionary = {
	"temple1": {
		"people": [
			[Vector3(-6.1, 5.6, -33.3), 70.0, "merchant", "Lamp Warden", "Temple of Sylvan Spire", Color(0.56, 0.52, 0.30, 0.64), ["Sixty lanterns for the sixty of your ship. Forty burn. I dust the other twenty every morning, so that they are ready.", "We say \"not here yet\". It is not politeness. It is a job: somebody has to keep the oil fresh."]],
			[Vector3(9.3, 5.6, -41.5), 200.0, "scout", "Temple Acolyte", "Temple of Sylvan Spire", Color(0.34, 0.52, 0.54, 0.62), ["Nine of them stayed here to teach, they say. The tenth place is for whoever is still on the way.", "You can put something down there. A flower, a stone, a name. It doesn't have to be yours."]],
			[Vector3(9.1, 5.6, -30.7), -60.0, "merchant", "Kitchen Hand", "Survivor of the Meridian Star", Color(0.52, 0.40, 0.34, 0.64), ["Old Joss makes the soup and I stir it. On the ship it was the other way round, and nobody ate.", "We sleep under the gallery. The children wanted the top bunks, because from up there you can see the crystal."]],
		],
		"things": [[Vector3(10.5, 11.2, -28.9), -90.0, "Pilgrims' Chest", "locker", Vector3(1.3, 1.0, 1.0)]],
	},
	"temple2": {
		"people": [
			[Vector3(3.2, 17.1, -34.4), 120.0, "merchant", "Archivist", "Temple of Sylvan Spire", Color(0.40, 0.34, 0.52, 0.64), ["Everybody who ever came down to Virelia stands in these books. Name, day, and what they were carrying.", "The oldest ones only say \"came home\", over and over, in a hundred different hands. Nobody here knows any more by what.", "I have left you a line. You may fill it in yourself, or wait until you know what to write."]],
		],
		"things": [],
	},
	"canopy_inn": {
		"people": [
			[Vector3(-31.23, 2.85, -33.92), 35.0, "merchant", "Canopy Innkeeper", "The Inn under the Tree", Color(0.56, 0.40, 0.28, 0.64), ["Sit down. The soup costs nothing, the second bowl costs a story.", "The tree outside hums before the mist closes. Then I put the kettle on, because in ten minutes this room is full."]],
			[Vector3(-33.93, 2.85, -28.18), -55.0, "scout", "Lost Hauler", "Guest of the inn", Color(0.36, 0.42, 0.50, 0.64), ["My compass died in the mist belt, and here I am. I wanted to stay one night. That was eleven years ago.", "They hung a lantern for me on the first evening. Try to leave a place after that."]],
		],
		"things": [[Vector3(-29.86, 2.85, -28.9), -145.0, "Travellers' Shelf: take what you need", "locker", Vector3(1.6, 1.6, 0.8)]],
	},
	"childrens_house": {
		"people": [
			[Vector3(-42.32, 0.1, 13.07), 62.0, "scout", "Bedtime Reader", "Survivor of the Meridian Star", Color(0.48, 0.42, 0.56, 0.64), ["Forty pairs of shoes came out of that cargo hold. We kept them all. The small ones are already too small.", "They play the crash, you know. In their version the ship always lands, and everybody gets soup."]],
		],
		"things": [[Vector3(-38.27, 0.1, 11.21), -28.0, "Box of things the children found", "curio", Vector3(1.3, 1.4, 1.5)]],
	},
	"lantern_workshop": {
		"people": [
			[Vector3(22.61, 0.1, 35.06), 16.0, "merchant", "Lantern Apprentice", "Lantern workshop of Sylvan Spire", Color(0.60, 0.46, 0.24, 0.64), ["A lantern takes a day. The glass takes an hour, and the rest is asking what the person was like.", "That dark one up there isn't broken. It is for somebody who is not here yet, so nobody may light it but them."]],
		],
		"things": [],
	},
	"mistwood_hut": {
		"people": [],
		"things": [[Vector3(-335.65, 12.7, -220.85), 65.0, "Rest in Dov's bed", "bed", Vector3(1.2, 1.0, 2.3)]],
	},
	"ranger_lodge": {
		"people": [
			[Vector3(368.36, 13.1, 52.79), -52.0, "scout", "Ranger Captain", "Ranger Lodge", Color(0.28, 0.40, 0.26, 0.66), ["Every pin is a place somebody once walked out of the mist and needed help. We go round all of them, every week.", "Poachers hire fast people. We hire patient ones. Look at the board if you are neither."]],
			[Vector3(361.76, 15.95, 53.12), 38.0, "scout", "Night Ranger", "Ranger Lodge", Color(0.30, 0.34, 0.46, 0.66), ["Quiet, please. The one on the left walked from the monoliths to the vault and back.", "In the Hush we don't patrol. We sit at the edge of the trees and hold up a light. That is the whole job."]],
		],
		"things": [[Vector3(359.57, 15.95, 54.71), 38.0, "Rangers' Locker", "locker", Vector3(1.3, 1.0, 1.0)]],
	},
	"temple3": {
		"people": [],
		"things": [
			[Vector3(-2.45, 27.7, -34.25), 180.0, "Rest in the guest bed", "bed", Vector3(1.2, 1.0, 2.3)],
			[Vector3(4.55, 27.7, -33.35), -90.0, "Gift for whoever arrives", "curio", Vector3(1.3, 1.0, 1.0)],
		],
	},
}

# More places for the services of the town: id, position, reach, prompt, model "Station_<name>" (see VireliaTerrainBuilder.get_interactive_stations())
const STATIONS: Array = [
	["food_stall", Vector3(-30.79, 2.85, -33.37), 2.4, "Order tea and soup (The Inn under the Tree)", "inn_bar"],
	["sabacc", Vector3(-28.66, 2.85, -31.2), 2.2, "Play Corellian Sabacc (The Inn under the Tree)", "inn_cards"],
	["bounties", Vector3(362.64, 13.1, 52.06), 2.6, "Bounty Board of the Rangers", "lodge_board"],
	["mission_table", Vector3(368.6, 13.1, 50.83), 2.7, "Open Mission Table (Ranger Lodge)", "lodge_table"],
]
# What lights up, by floor: middle on the floor, yaw, size (see TownStations.booths())
const BOOTHS: Dictionary = {
	"canopy_inn": {"inn_bar": [Vector3(-30.79, 2.85, -33.37), 35.0, Vector3(3.8, 1.5, 1.2)], "inn_cards": [Vector3(-28.66, 2.85, -31.2), 35.0, Vector3(3.2, 1.4, 2.8)]},
	"ranger_lodge": {"lodge_board": [Vector3(362.64, 13.1, 52.06), 38.0, Vector3(3.3, 2.9, 1.3)]},
}
const WORKBENCH := Vector3(26.57, 0.1, 29.61)  # in the lantern workshop


## Puts the people and things of one floor into holder, which sits at the centre of a region
# (angles in the rooms look along +Z, people along -Z)
static func furnish(holder: Node3D, id: String, region: Vector3) -> void:
	for p: Array in INSIDE[id]["people"]:
		VireliaTerrainBuilder._talker(holder, p[0] - region + Vector3.UP * 0.05, p[1] + 180.0, p[2], p[3], p[4], p[5], p[6])
	if id == "ranger_lodge":
		TownStations.mission_table(holder, "virelia", STATIONS[3][1] - region, 38.0, Color(0.92, 1.0, 0.86))
		holder.get_node("Station_mission_table").name = "Station_lodge_table"
	for t: Array in INSIDE[id]["things"]:
		var n := Node3D.new()
		n.position = t[0] - region
		n.rotation_degrees.y = t[1]
		n.add_to_group("house_interactables")
		n.set_meta("house_label", t[2])
		n.set_meta("house_kind", t[3])
		n.name = _thing(t)
		holder.add_child(n)


## Cuts out what lights up in the rooms of one region and ties it to the things there
static func light_up(region: Node3D, floors: Array) -> void:
	var spots: Dictionary = {}
	var shown_by: Dictionary = {}
	for id: String in floors:
		spots.merge(BOOTHS.get(id, {}))
		for t: Array in INSIDE[id]["things"]:
			var thing := _thing(t)
			spots[thing] = [t[0], t[1], t[4]]
			shown_by[thing] = "Inside_" + id
	TownStations.booths(region, spots)
	for thing: String in shown_by:
		region.get_node("%s/%s" % [shown_by[thing], thing]).set_meta("shown", region.get_node("Station_" + thing))


static func _thing(t: Array) -> String:
	return "Thing_" + String(t[2]).validate_node_name().replace(" ", "_")
