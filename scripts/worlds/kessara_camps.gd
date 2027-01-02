class_name KessaraCamps
extends RefCounted
# The camps where people live out on the sand: who lives there, and every place where somebody stands, sits, works or sleeps.
# The models are made by tools/blender_scripts/kessara/build_camps.py around the same centres; move a thing in both files.
#
# Written the way LifePlaces wants it. A spot is [offset from the camp's centre (x east, z south, y = height above the ground
# there), yaw (0 looks to -Z), what one does there, how many fit]. The last is 1 when left out, a number, or a list of
# [offset, yaw] with a seat for each (seat tops are 0.47 m high); the first vector is then only the middle of them. Those who
# talk stand 0.7 m around the spot. At a "sleep" spot the vector is where the hips lie, and the feet point along yaw.
# A person is [name, body, title, spot where this one is at home, [spots this one likes], [lines]].

const CAMPS: Dictionary = {
	"ridgefire": {
		"node": "Camp_ridgefire", "planet": "kessara", "ground": true,
		"hunt": {"hunt_scurriers": "scurrier", "hunt_massiffs": "massiff"},  # where the hunters go, see DayPlan and CampHunt
		"spots": {
			"hunt_scurriers": [Vector3(-9.0, 0.00, -113.00), 0, "hunt"],  # beside the homes in CreatureCatalog
			"hunt_massiffs": [Vector3(18.0, 0.00, -141.00), 0, "hunt"],
			"fire": [Vector3(0.00, 0.00, 0.00), 0, "sit_warm", [[Vector3(-2.60, 0.00, -0.50), -90.0], [Vector3(-2.60, 0.00, 0.50), -90.0], [Vector3(-0.50, 0.00, -2.60), -180.0], [Vector3(0.50, 0.00, -2.60), -180.0], [Vector3(2.60, 0.00, -0.50), 90.0], [Vector3(2.60, 0.00, 0.50), 90.0], [Vector3(-1.95, 0.00, 2.05), -43.6], [Vector3(1.95, 0.00, 2.05), 43.6]]],
			"spit": [Vector3(0.00, 0.00, 1.75), 0, "stir"],
			"cauldron": [Vector3(-4.35, 0.00, 3.45), 62.1, "stir"],
			"tanning": [Vector3(-5.98, 0.00, 8.46), 145, "work"],
			"rack": [Vector3(-8.88, 0.00, 3.81), 113, "pick"],
			"bench": [Vector3(4.40, 0.00, 6.00), -180, "hammer"],
			"barrels": [Vector3(3.70, 0.00, -3.70), -36.0, "drink"],
			"lookout": [Vector3(-11.00, 0.00, -10.00), 45, "look"],
			"stall": [Vector3(7.89, 0.00, 10.41), 135, "idle"],
			"counter": [Vector3(6.37, 0.00, 12.36), -45, "idle"],
			"talk": [Vector3(-4.10, 0.00, -2.45), 42.0, "talk", 3],
			"lodge_mat": [Vector3(0.00, 0.00, -8.60), -180, "idle"],
			"bed_hadda": [Vector3(-1.90, 0.12, -10.40), -180, "sleep"],
			"bed_brann": [Vector3(1.90, 0.12, -10.40), -180, "sleep"],
			"bed_kerrin": [Vector3(-9.94, 0.12, -4.44), -119, "sleep"],
			"bed_oren": [Vector3(-9.02, 0.12, -6.10), -119, "sleep"],
			"bed_sill": [Vector3(10.86, 0.12, 4.19), 68, "sleep"],
			"bed_guest": [Vector3(9.02, 0.12, -6.10), 119, "sleep"],
		},
		"people": [
			["Hadda Roe", "grocer", "Keeper of the Ridgefire", "bed_hadda", ["spit", "cauldron", "barrels", "fire", "talk"], [
				"Sit down. Nobody stands at my fire, it makes the soup nervous.",
				"What they bring home, I cook. What I cook, we eat. We take nothing that we can't finish by tomorrow.",
				"The raiders rode past here once and asked for a share. I gave them a bowl. It was last week's. They have not come back."]],
			["Brann Oske", "smith", "Tanner", "bed_brann", ["tanning", "rack", "bench", "fire", "talk"], [
				"Meat is one day. A good hide is ten years. Guess which one I get thanked for.",
				"Scurrier for gloves, massiff for boots. Never a bantha. A bantha carries you home when your speeder won't.",
				"If you find a spear stuck in an animal, that was no one from this camp. Our people do not leave until it is over."]],
			["Sill Venner", "outfitter", "Camp Trader", "stall", ["fire", "barrels"], [
				"Dried meat, water, fodder. And what the sand gives back, if you'd rather sell than buy.",
				"Yes, the town is cheaper. The town is also over there. You are here."]],
		],
		"hunters": [
			["Kerrin Dal", "ranger", "Hunter", "bed_kerrin", ["lookout", "fire", "rack", "bench", "talk"], [
				"Stay downwind and keep low. A scurrier hears you thinking.",
				"One for the spit, one for the rack. Then we stop, even when it's going well. Then most of all.",
				"Jorru's herd grazes east of us. We tell him when we go out, and he tells us where the massiffs slept."]],
			["Oren Pike", "deserter", "Hunter", "bed_oren", ["lookout", "bench", "fire", "counter", "talk"], [
				"I missed once today. Kerrin has mentioned it four times.",
				"A massiff pack runs when the first one drops. If they don't run, you do."]],
		],
	},
	"longsled": {
		"node": "Camp_longsled", "planet": "kessara", "ground": true,
		"hunt": {"hunt_scurriers": "scurrier"},
		"spots": {
			"hunt_scurriers": [Vector3(5.0, 0.00, 132.00), 0, "hunt"],
			"fire": [Vector3(0.00, 0.00, 0.00), 0, "sit_warm", [[Vector3(-2.60, 0.00, -0.50), -90.0], [Vector3(-2.60, 0.00, 0.50), -90.0], [Vector3(-0.50, 0.00, -2.60), -180.0], [Vector3(0.50, 0.00, -2.60), -180.0], [Vector3(2.60, 0.00, -0.50), 90.0], [Vector3(2.60, 0.00, 0.50), 90.0], [Vector3(-1.95, 0.00, 2.05), -43.6], [Vector3(1.95, 0.00, 2.05), 43.6]]],
			"spit": [Vector3(0.00, 0.00, 1.75), 0, "stir"],
			"cauldron": [Vector3(5.35, 0.00, 3.10), -112.8, "stir"],
			"tanning": [Vector3(-4.32, 0.00, 6.84), 148, "work"],
			"rack": [Vector3(-7.49, 0.00, 3.39), 114, "pick"],
			"sled": [Vector3(-10.32, 0.00, 8.32), 118, "fix"],
			"barrels": [Vector3(4.40, 0.00, -4.10), -36.0, "drink"],
			"lookout": [Vector3(11.00, 0.00, -9.00), -45, "look"],
			"stall": [Vector3(6.78, 0.00, 11.02), 150, "idle"],
			"counter": [Vector3(5.81, 0.00, 13.30), -30, "idle"],
			"talk": [Vector3(-4.35, 0.00, -3.40), 42.0, "talk", 3],
			"carpet": [Vector3(0.00, 0.00, -7.60), -180, "sit", [[Vector3(-1.20, 0.00, -7.90), 180.0], [Vector3(1.20, 0.00, -7.90), 180.0]]],
			"sweep": [Vector3(2.60, 0.00, -5.60), 20, "sweep"],
			"bed_suri": [Vector3(-3.90, 0.12, -9.80), -180, "sleep"],
			"bed_naru": [Vector3(3.90, 0.12, -9.80), -180, "sleep"],
			"bed_tamsin": [Vector3(-10.70, 0.12, -0.80), -90, "sleep"],
			"bed_yara": [Vector3(-10.70, 0.12, -2.50), -90, "sleep"],
			"bed_dekko": [Vector3(-10.70, 0.12, -4.20), -90, "sleep"],
		},
		"people": [
			["Oma Suri", "hermit", "Eldest of the Longsled", "bed_suri", ["carpet", "fire", "cauldron", "sweep"], [
				"My grandmother's sled crossed these dunes on wind alone. Mine has an engine, and it is slower.",
				"There was water here once, deep enough for the beasts whose bones lie in the west. Sand remembers waves. Look at it.",
				"We stay until the wind turns. It has been eleven years. It is a patient wind."]],
			["Tamsin Ruk", "mechanic", "Sled Wright", "bed_tamsin", ["sled", "tanning", "barrels", "fire", "talk"], [
				"Left runner's cracked, right runner's bent. Together they almost make a straight line.",
				"The Jawas offered me three power cells for the mast. I said no. In the morning the mast had been polished. I think it was a threat.",
				"A sled needs no road and no fuel, only wind and someone who swears at it."]],
			["Naru Feth", "farmer", "Caravan Trader", "stall", ["fire", "talk"], [
				"The oasis is a short walk, and the water there costs extra. Mine only costs.",
				"I buy what you don't need and sell what you forgot. That is the whole trade."]],
		],
		"hunters": [
			["Yara Feth", "ranger", "Hunter", "bed_yara", ["lookout", "fire", "rack", "tanning", "talk"], [
				"Naru sells it, I carry it home. Ask either of us who has the harder work.",
				"We hunt when the rack is empty. When it is full, the desert has the day off."]],
			["Dekko Tann", "rodian", "Hunter", "bed_dekko", ["lookout", "sled", "fire", "counter", "talk"], [
				"See the tracks? No? Good. Neither will the raiders.",
				"We thank every animal. Oma Suri checks."]],
		],
	},
	"herder": {
		"node": "Camp_herder", "planet": "kessara", "ground": true,
		"spots": {
			"fire": [Vector3(5.20, 0.00, 5.00), 0, "sit_warm", [[Vector3(4.70, 0.00, 2.90), -180.0], [Vector3(5.70, 0.00, 2.90), -180.0], [Vector3(7.30, 0.00, 4.50), 90.0], [Vector3(7.30, 0.00, 5.50), 90.0], [Vector3(3.25, 0.00, 7.05), -43.6]]],
			"kettle": [Vector3(4.05, 0.00, 5.90), -52.0, "stir"],
			"trough": [Vector3(-5.20, 0.00, 3.60), 105.3, "water"],
			"wool_line": [Vector3(-6.51, 0.00, -3.76), 100, "work"],
			"fodder": [Vector3(-2.90, 0.00, 6.30), 135.0, "carry"],
			"herd_view": [Vector3(-9.50, 0.00, 0.50), 63.4, "look"],
			"talk": [Vector3(1.10, 0.00, 1.90), 40.2, "talk", 2],
			"bed_wenna": [Vector3(7.92, 0.12, -5.06), 135, "sleep"],
			"bed_bram": [Vector3(9.26, 0.12, -3.72), 135, "sleep"],
		},
		"people": [  # besides Jorru, who keeps his own place, see kessara_terrain_builder.gd
			["Wenna Tull", "farmer", "Wool Comber", "bed_wenna", ["wool_line", "kettle", "fire", "talk"], [
				"A bantha drops enough wool in spring to clothe a family. Nobody has to hurt anybody, you only need a comb and patience.",
				"Jorru counts the herd every evening. Then he counts it again, because he likes the number."]],
			["Bram Tull", "courier", "Herd Hand", "bed_bram", ["fodder", "trough", "herd_view", "fire"], [
				"I carry the water, they drink the water. I carry the water.",
				"The hunters from Ridgefire never point a rifle this way. Jorru asked them once. Once was enough."]],
		],
		"hunters": [],
	},
}

const NEAR := 75.0  # from here on the hero knows a camp
const KNOWN := "camp_met_%s"  # in HeroStats.taken_loot
const TRADERS: PackedStringArray = ["Sill Venner", "Naru Feth"]
const ABOUT: Dictionary = {
	"ridgefire": "Hunters under the western cliffs. Sill Venner trades food, fodder and materials.",
	"longsled": "Dune people and their sleds, west of the oasis. Naru Feth trades food, fodder and materials.",
}


## Where a camp stands on the map.
static func centre(id: String) -> Vector2:
	return KessaraPlaces.HERDER_CAMP if id == "herder" else KessaraPlaces.HUNTER_CAMPS[id]["pos"]


## [name, body, title, home spot, spots, lines] of somebody who lives in a camp, empty for everybody else.
static func person(who: String) -> Array:
	for c: Dictionary in CAMPS.values():
		for p: Array in (c["people"] as Array) + (c["hunters"] as Array):
			if p[0] == who:
				return p
	return []


## Builds all camps as region nodes that wrap with the world: Camp_ridgefire, Camp_longsled, and the rest of Jorru's camp.
static func build(parent: Node3D, wrap_entries: Array[Dictionary], region_nodes: Array[Node3D]) -> void:
	var models := (load(KessaraScenery.MODELS + "kessara_camps.glb") as PackedScene).instantiate()
	for id: String in CAMPS:
		var xz := centre(id)
		var node := KessaraTerrainBuilder._make_region_node(parent, "Camp_" + id, xz, wrap_entries)
		region_nodes.append(node)
		KessaraScenery.mark(node, "camp_" + id, models)
		for part in ["meat_rack", "meat_spit"]:  # under one node each, see show_meat()
			var found: Array = node.find_children("mark_camp_%s_%s__*" % [id, part], "Node3D", true, false)
			if found.is_empty():
				continue
			var group := Node3D.new()
			group.name = part
			node.add_child(group)
			for n: Node in found:
				n.reparent(group, false)
		show_meat(node, "meat_rack", false)
		show_meat(node, "meat_spit", false)
		DailyLife.start(id, node)
	models.free()


## part: "meat_rack" (meat and a skin on the drying rack) or "meat_spit" (a roast over the fire)
static func show_meat(camp: Node3D, part: String, on: bool) -> void:
	if camp.has_node(part):
		(camp.get_node(part) as Node3D).visible = on


## Where a spot is, seen from the camp's node (which lies at height 0).
static func at(id: String, offset: Vector3) -> Vector3:
	var c := centre(id)
	return Vector3(offset.x, KessaraTerrainBuilder.sample_height(c.x + offset.x, c.y + offset.z) + offset.y, offset.z)


## True for people who sell things in a camp.
static func is_trader(who: String) -> bool:
	return who in TRADERS


# ---------------------------------------------------------------- what the hero knows

## Called about once a second while the hero is on Kessara. True when a camp has just been found.
static func notice(hero: HeroController) -> bool:
	for id: String in KessaraPlaces.HUNTER_CAMPS:
		if hero.stats.taken_loot.has(KNOWN % id):
			continue
		var c := centre(id)
		if Vector2(wrapf(hero.global_position.x - c.x, -720.0, 720.0), wrapf(hero.global_position.z - c.y, -720.0, 720.0)).length() > NEAR:
			continue
		hero.stats.taken_loot[KNOWN % id] = 1.0
		hero.commit_hero_progress()
		GameEvents.toast_message.emit("%s. People live here. It is on your map from now on." % KessaraPlaces.HUNTER_CAMPS[id]["name"])
		return true
	return false


static func map_markers(st: HeroStats) -> Array:
	var out: Array = []
	for id: String in KessaraPlaces.HUNTER_CAMPS:
		if st.taken_loot.has(KNOWN % id):
			out.append({"planet": "kessara", "pos": centre(id), "label": KessaraPlaces.HUNTER_CAMPS[id]["name"], "desc": ABOUT[id], "kind": "bounty"})
	return out
