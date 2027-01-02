class_name BountySystem
extends RefCounted

# Bounty Guild rules: who is wanted, who the hero may hunt, and what a capture pays.
# A taken bounty is an ordinary active mission (track "bounty", see mission_for): MissionManager keeps its progress and pays,
# the only difference being that the reward comes at once instead of at the Mission Table.
# The targets themselves are put into the world by BountyHunt.

const RETURN_SEC: float = 20.0 * 3600.0  # a captured target is back on the board after this long
const REPEAT_PAY: float = 0.5
const RANK_TITLES: PackedStringArray = ["Novice Hunter", "Licensed Hunter", "Master Hunter"]
const RANK_CAPTURES: Array[int] = [0, 3, 7]  # captures needed for hunter rank 1, 2 and 3

# "danger" is also the hunter rank a target needs. "region" is a key of that planet's REGIONS.
# Ground targets: "variant" (model), "tint" (colour of the cloth), "skin", "scale", "hp", "guards" (how many), "guard" (their model), "gun" and "trick" (see BountyBrain).
# "escape" is the speeder (VehicleCatalog id) or ship (.glb) they flee with when hurt (see BountyGetaway).
# Space targets: "ties" is how many TIE fighters to destroy.
const TARGETS: Array[Dictionary] = [
	{
		"id": "drog_vash", "name": "Drog Vash", "alias": "The Water Thief", "danger": 1,
		"planet": "kessara", "region": "bone_dunes",
		"crime": "Drains moisture farms at night and sells the water back to the families he stole it from.",
		"advice": "Runs for cover to heal. Hit him to stop it.",
		"variant": "merchant", "tint": Color(1.0, 0.72, 0.40, 0.85), "scale": 1.06, "hp": 420.0, "gun": "pistol", "trick": "drink", "guards": 1, "guard": "raider",
		"credits": 180, "xp": 150, "resources": {"durasteel": 2},
	},
	{
		"id": "sela_korr", "name": "Sela Korr", "alias": "Quickhand", "danger": 1,
		"planet": "kessara", "region": "watchtower",
		"crime": "Stole eleven speeders from Mos Vespera in one week. Left a thank-you note each time.",
		"advice": "Fast on her feet. Runs when she is hurt.",
		"variant": "scout", "tint": Color(0.25, 0.72, 0.9, 0.85), "scale": 1.0, "hp": 360.0, "gun": "twin", "trick": "run", "guards": 1, "guard": "scavenger",
		"credits": 180, "xp": 150, "resources": {"circuits": 1, "tibanna": 1},
	},
	{
		"id": "old_grath", "name": "Old Grath", "alias": "The Wreck Robber", "danger": 1,
		"planet": "kessara", "region": "great_gorge",
		"crime": "Lures ships into the gorge with a false landing beacon, then strips what is left.",
		"advice": "Deadly up close. Step aside when he charges.",
		"variant": "scavenger", "tint": Color(0.8, 0.45, 0.22, 0.85), "scale": 1.1, "hp": 560.0, "gun": "scatter", "trick": "charge", "guards": 0,
		"credits": 200, "xp": 160, "resources": {"durasteel": 2, "tibanna": 1},
	},
	{
		"id": "renn_tolvar", "name": "Captain Renn Tolvar", "alias": "The Taxman", "danger": 2,
		"planet": "kessara", "region": "crimson_mesa",
		"crime": "An Imperial deserter who kept his rank and collects an 'Imperial tax' from every homestead.",
		"advice": "Calls guards and flees by speeder. Wreck it first.",
		"variant": "merchant", "tint": Color(0.75, 0.78, 0.85, 0.85), "scale": 1.08, "hp": 720.0, "gun": "carbine", "trick": "reinforce", "escape": "landspeeder_x34", "guards": 2, "guard": "raider",
		"credits": 380, "xp": 300, "resources": {"durasteel": 3, "circuits": 1},
	},
	{
		"id": "gamma_patrol", "name": "Gamma Patrol", "alias": "TIE fighter patrol", "danger": 2,
		"planet": "space", "ties": 3,
		"crime": "Shot down an unarmed medical transport and logged it as target practice.",
		"advice": "They attack in pairs. Turn hard to dodge their lasers.",
		"credits": 420, "xp": 320, "resources": {"tibanna": 2, "circuits": 1},
	},
	{
		"id": "ash_marrow", "name": "Ash Marrow", "alias": "The Rift Butcher", "danger": 2,
		"planet": "ignis", "region": "cinder_canyon",
		"crime": "Runs a scrapping crew that does not wait for the pilots to leave their ships.",
		"advice": "Throws grenades and flees by speeder.",
		"variant": "raider", "tint": Color(2.2, 0.55, 0.35, 0.85), "scale": 1.12, "hp": 780.0, "gun": "carbine", "trick": "grenades", "escape": "speeder_74z", "guards": 2, "guard": "scavenger",
		"credits": 420, "xp": 320, "resources": {"beskar": 1, "durasteel": 2},
	},
	{
		"id": "nyx_orla", "name": "Nyx Orla", "alias": "The Kyber Poacher", "danger": 2,
		"planet": "virelia", "region": "sunken_vault", "offset": Vector2(9.0, 66.0),  # the camp on the rim, the vault itself is flooded
		"crime": "Cuts kyber out of temple walls. Two temples have collapsed behind her.",
		"advice": "Sniper with a speeder. Watch for the red line.",
		"variant": "scout", "tint": Color(0.5, 0.18, 0.78, 0.85), "skin": Color(0.2, 0.55, 0.95), "scale": 1.02, "hp": 640.0, "gun": "rifle", "trick": "sniper", "escape": "speeder_74z", "guards": 2, "guard": "poacher",
		"credits": 420, "xp": 320, "resources": {"kyber": 1},
	},
	{
		"id": "mother_kass", "name": "Mother Kass", "alias": "Queen of the Oasis", "danger": 3,
		"planet": "kessara", "region": "dune_oasis",
		"crime": "Every raider crew on Kessara pays her a share. She sold the route of the Meridian Star to the Empire.",
		"advice": "Shielded while guards stand. Flees by ship.",
		"variant": "scout", "tint": Color(0.85, 0.56, 0.18, 0.85), "skin": Color(0.38, 0.85, 0.45), "scale": 1.12, "hp": 1000.0, "gun": "twin", "trick": "shield", "escape": "res://assets/models/ships/ship_yt1300.glb", "guards": 4, "guard": "raider",
		"credits": 750, "xp": 600, "resources": {"beskar": 1, "tibanna": 2},
	},
	{
		"id": "commander_hask", "name": "Commander Hask", "alias": "The Iron Warden", "danger": 3,
		"planet": "ignis", "region": "obsidian_citadel",
		"crime": "Works prisoners to death in the lava mines and reports them as escaped.",
		"advice": "Armoured until his gun overheats. Flees by ship.",
		"variant": "officer", "tint": Color(0.3, 0.3, 0.36, 0.85), "scale": 1.14, "hp": 1100.0, "gun": "repeater", "trick": "armor", "escape": "res://assets/models/ships/ship_tie_in.glb", "guards": 2, "guard": "magma_trooper", "imperial": true,
		"credits": 800, "xp": 620, "resources": {"beskar": 2, "circuits": 2},
	},
	{
		"id": "pale_hunter", "name": "The Pale Hunter", "alias": "Name unknown", "danger": 3,
		"planet": "virelia", "region": "elder_ruins",
		"crime": "Hunts bounty hunters for sport. Four guild members went looking. None came back.",
		"advice": "Turns invisible, strikes from behind, flees by ship.",
		"variant": "poacher", "tint": Color(0.95, 1.0, 1.08, 0.85), "scale": 1.18, "hp": 1500.0, "gun": "hunter", "trick": "cloak", "escape": "res://assets/models/ships/ship_firespray.glb", "guards": 0,
		"credits": 850, "xp": 650, "resources": {"kyber": 1, "beskar": 1},
	},
	{
		"id": "black_talon", "name": "Black Talon Squadron", "alias": "TIE fighter aces", "danger": 3,
		"planet": "space", "ties": 6,
		"crime": "Six aces who hunt refugee convoys along the outer lanes.",
		"advice": "Three at a time, and they break away when hit.",
		"credits": 850, "xp": 650, "resources": {"beskar": 1, "tibanna": 3},
	},
]


static func get_target(target_id: String) -> Dictionary:
	for t in TARGETS:
		if str(t["id"]) == target_id:
			return t
	return {}


static func mission_id(target_id: String) -> String:
	return "bounty_" + target_id


static func active_missions(st: HeroStats) -> Array[Dictionary]:
	return st.active_missions.filter(func(m: Dictionary) -> bool: return m.has("bounty"))


# The target as a mission, for MissionManager.accept_mission
static func mission_for(st: HeroStats, target: Dictionary) -> Dictionary:
	var step := {"kind": "objective", "objective": "bounty", "label": "Defeat the target at %s, %s" % [place_label(target), planet_label(str(target["planet"]))], "target": 1}
	if target.has("ties"):
		step = {"kind": "enemy_defeated", "match_role": ["tie_fighter"], "label": "Destroy TIE fighters in space", "target": int(target["ties"])}
	return {
		"mission_id": mission_id(str(target["id"])),
		"bounty": str(target["id"]),
		"track": "bounty",
		"difficulty": "Danger %d" % int(target["danger"]),
		"title": "Bounty on %s" % str(target["name"]),
		"planet": str(target["planet"]),
		"card_image": "res://assets/textures/ui/missions/card_frontier_ops.png",
		"briefing": "%s\n\nBeware: %s\n\nYou are paid as soon as the target is defeated." % [target["crime"], target["advice"]],
		"sequential": true,
		"steps": [step],
		"rewards": reward_for(st, target),
	}


static func planet_label(planet: String) -> String:
	return {"kessara": "Kessara", "ignis": "Ignis Prime", "virelia": "Virelia", "space": "Space"}.get(planet, planet.capitalize())


static func region_of(target: Dictionary) -> Dictionary:
	var regions: Dictionary = {"kessara": KessaraTerrainBuilder.REGIONS, "ignis": IgnisTerrainBuilder.REGIONS, "virelia": VireliaTerrainBuilder.REGIONS}.get(str(target["planet"]), {})
	return regions.get(str(target.get("region", "")), {})


static func place_label(target: Dictionary) -> String:
	return str(region_of(target).get("name", "Unknown"))


static func total_captures(st: HeroStats) -> int:
	var n: int = 0
	for rec: Dictionary in st.bounty_log.values():
		n += int(rec.get("count", 0))
	return n


static func hunter_rank(st: HeroStats) -> int:
	var done: int = total_captures(st)
	return RANK_CAPTURES.filter(func(need: int) -> bool: return done >= need).size()


# {"state": "active" | "open" | "captured" | "locked", "note": why it cannot be taken}
static func status_of(st: HeroStats, target: Dictionary) -> Dictionary:
	if MissionManager.is_mission_active(st, mission_id(str(target["id"]))):
		return {"state": "active", "note": ""}
	if GameSettings != null and GameSettings.are_missions_unlocked():
		return {"state": "open", "note": ""}
	var danger: int = int(target["danger"])
	if hunter_rank(st) < danger:
		var left: int = RANK_CAPTURES[danger - 1] - total_captures(st)
		return {"state": "locked", "note": "Capture %d more %s to unlock." % [left, "target" if left == 1 else "targets"]}
	var wait: float = _seconds_until_back(st, str(target["id"]))
	if wait > 0.0:
		return {"state": "captured", "note": "Captured. Back on the board in %s." % ("%d h" % ceili(wait / 3600.0) if wait > 3600.0 else "%d min" % ceili(wait / 60.0))}
	return {"state": "open", "note": ""}


static func _seconds_until_back(st: HeroStats, target_id: String) -> float:
	if not st.bounty_log.has(target_id):
		return 0.0
	var since: float = Time.get_unix_time_from_system() - float(st.bounty_log[target_id].get("last", 0.0))
	# A clock that was set back must not lock a target away for longer than the normal wait
	return RETURN_SEC - since if since >= 0.0 else 0.0


# The first capture pays in full, later ones half
static func reward_for(st: HeroStats, target: Dictionary) -> Dictionary:
	var again: bool = st.bounty_log.has(str(target["id"]))
	var mult: float = REPEAT_PAY if again else 1.0
	return {
		"credits": int(float(target["credits"]) * mult),
		"xp": int(float(target["xp"]) * mult),
		"resources": {} if again else (target["resources"] as Dictionary).duplicate(),
	}


# Writes the capture down. Returns what to tell the hunter who reached a new rank with it, otherwise "".
static func record_capture(st: HeroStats, target_id: String) -> String:
	var old_rank: int = hunter_rank(st)
	st.bounty_log[target_id] = {"count": int(st.bounty_log.get(target_id, {}).get("count", 0)) + 1, "last": Time.get_unix_time_from_system()}
	var rank: int = hunter_rank(st)
	return "You are now a %s. New targets are on the board!" % RANK_TITLES[rank - 1] if rank > old_rank else ""
