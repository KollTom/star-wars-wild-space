class_name MissionCatalog
extends RefCounted

# Two-track mission catalog for Star Wars: Wild Space (M7.3):
#   - Track A: 13 one-time tiered Story & Lore missions (never repeated).
#     Mission IDs match M7.4 HackingTerminalUI.SLICING_TARGETS exactly.
#   - Track B: 5 dynamic scaled Frontier Operations templates (3-4 rotating ops).

const TRACK_A_ORDER: PackedStringArray = [
	# Tier 0 — Starter chain
	"q_first_blaster",
	"q_grapple_rig",
	"q_kyber_awakening",
	"q_canyon_speeder",
	"q_first_ship",
	# Tier 1 — Sector expansion
	"q_smuggler_freighter",
	"q_ignis_forge",
	"q_virelia_sanctuary",
	# Tier 2 — Capital ship heists & boarding
	"q_cr90_heist",
	"q_arquitens_board",
	"q_venator_coup",
	# Tier 3 — Flagship lore climaxes
	"q_darth_vader",
	"q_death_star",
]

const TRACK_A_MISSIONS: Dictionary = {
	"q_first_blaster": {
		"mission_id": "q_first_blaster",
		"track": "A",
		"tier": 0,
		"difficulty": "Starter",
		"title": "Whispers in the Dust",
		"giver": "Rim Outfitter",
		"planet": "kessara",
		"prereqs": [],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_kessara_dust.png",
		"briefing": "Exile leaves you with little more than sand in your boots and a borrowed name. Speak with Mos Vespera's contact, salvage usable alloy scrap, and inspect a Fabrication Workbench to earn the DL-44 Heavy Blaster schematic.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "npc_talk", "label": "Speak with the Rim Outfitter or Moisture Trader", "match_npc": ["Rim Outfitter", "Moisture Trader"], "target": 1, "waypoint": Vector3(8.5, -1.2, 24.0)},
			{"kind": "gather", "label": "Salvage Durasteel or loot a supply crate", "match_item": ["durasteel", "salvage"], "target": 1, "waypoint": Vector3(6.8, 0.0, 8.6)},
			{"kind": "open_workbench", "label": "Open the Fabrication Workbench", "target": 1, "waypoint": Vector3(3.6, 0.0, 2.2)},
		],
		"rewards": {
			"credits": 200,
			"xp": 180,
			"resources": {"durasteel": 4, "circuits": 2},
			"schematics": ["dl44_pistol"],
			"manual_unlocks": ["outfitter_studio", "materials_loot"],
		},
	},
	"q_grapple_rig": {
		"mission_id": "q_grapple_rig",
		"track": "A",
		"tier": 0,
		"difficulty": "Starter",
		"title": "Heights of the Canyon",
		"giver": "Twi'lek Pathfinder",
		"planet": "kessara",
		"prereqs": ["q_first_blaster"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_kessara_dust.png",
		"briefing": "Canyon lookout roofs hold the best vantage over the Badlands. Gather spare relay circuits and craft your DL-44 Heavy Blaster at the Fabrication Workbench to earn the Grappling Hook schematic.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "gather", "label": "Recover Circuits or salvage crates (2)", "match_item": ["circuits", "salvage"], "target": 2, "waypoint": Vector3(14.5, 0.0, -16.0)},
			{"kind": "craft", "label": "Craft the DL-44 Heavy Blaster at a Fabrication Workbench", "match_template": "dl44_pistol", "target": 1, "waypoint": Vector3(3.6, 0.0, 2.2)},
		],
		"rewards": {
			"credits": 250,
			"xp": 220,
			"resources": {"circuits": 2},
			"schematics": ["grappling_hook"],
			"manual_unlocks": ["outfitter_studio"],
		},
	},
	"q_kyber_awakening": {
		"mission_id": "q_kyber_awakening",
		"track": "A",
		"tier": 0,
		"difficulty": "Starter · Shrine",
		"title": "Echo of the Crystal",
		"giver": "Kessara Canyon Shrine",
		"planet": "kessara",
		"prereqs": ["q_grapple_rig"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_kyber_shrine.png",
		"briefing": "A faint chime echoes from the canyon shrine beyond Mos Vespera's north gate. Craft your Grappling Hook to scale the ledges, then meditate or attune at the Kessara Shrine to claim your class schematic reward.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "craft", "label": "Craft the Grappling Hook at a Fabrication Workbench", "match_template": "grappling_hook", "target": 1, "waypoint": Vector3(3.6, 0.0, 2.2)},
			{"kind": "meditate", "label": "Meditate or attune at the Kessara Canyon Shrine", "match_planet": "kessara", "target": 1, "waypoint": Vector3(-32.0, 0.0, -34.0)},
		],
		"rewards": {
			"credits": 150,
			"xp": 280,
			"resources": {"kyber": 1},
			"schematics": ["exile_saber"],
			"lore": ["force_rank_1_lead"],
			"manual_unlocks": ["force_training"],
		},
		"non_force_rewards": {
			"credits": 250,
			"xp": 280,
			"resources": {"circuits": 2, "tibanna": 1},
			"schematics": ["scout_visor", "thermal_detonator"],
			"lore": ["shrine_kessara"],
			"manual_unlocks": ["outfitter_studio"],
		},
	},
	"q_canyon_speeder": {
		"mission_id": "q_canyon_speeder",
		"track": "A",
		"tier": 0,
		"difficulty": "Standard",
		"title": "Scrap & Repulsors",
		"giver": "Bounty Scout",
		"planet": "kessara",
		"prereqs": ["q_first_blaster"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_canyon_speeder.png",
		"briefing": "Raiders outside Mos Vespera stripped a scout bike's repulsor coil. Clear their canyon camp and recover salvage parts to earn your own 74-Z Speeder Bike.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "enemy_defeated", "label": "Defeat Raiders on Kessara (3)", "match_role": ["raider", "imperial"], "match_planet": "kessara", "target": 3, "waypoint": Vector3(420.0, -11.5, 40.0)},
			{"kind": "gather", "label": "Recover salvage or repulsor components", "match_item": ["salvage", "durasteel", "circuits"], "target": 1, "waypoint": Vector3(424.0, -11.5, 46.0)},
		],
		"rewards": {
			"credits": 350,
			"xp": 300,
			"resources": {"durasteel": 2},
			"vehicles": ["speeder_74z"],
			"manual_unlocks": ["flight_ships"],
		},
	},
	"q_first_ship": {
		"mission_id": "q_first_ship",
		"track": "A",
		"tier": 0,
		"difficulty": "Standard",
		"title": "Wings of the Frontier",
		"giver": "Rim Outfitter",
		"planet": "kessara",
		"prereqs": ["q_canyon_speeder"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_first_ship.png",
		"briefing": "A downed transport in the Badlands carries an intact hyperdrive motivator. Drive out, break the raider salvage crew, and claim the parts needed to put your first starships into service.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "enemy_defeated", "label": "Clear Raider crew guarding the crash site (4)", "match_role": ["raider", "imperial"], "match_planet": "kessara", "target": 4, "waypoint": Vector3(320.0, 10.5, 380.0)},
			{"kind": "gather", "label": "Recover Circuits or salvage cache", "match_item": ["circuits", "salvage"], "target": 1, "waypoint": Vector3(304.0, 10.5, 386.0)},
		],
		"rewards": {
			"credits": 500,
			"xp": 420,
			"resources": {"durasteel": 3, "circuits": 2},
			"ships": ["wildspace_custom", "xwing"],
			"manual_unlocks": ["flight_ships", "worlds_atlas"],
		},
	},
	"q_smuggler_freighter": {
		"mission_id": "q_smuggler_freighter",
		"track": "A",
		"tier": 1,
		"difficulty": "Veteran",
		"title": "The Missing Freighter",
		"giver": "Corellian Gambler",
		"planet": "space",
		"prereqs": ["q_first_ship"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_smuggler_freighter.png",
		"briefing": "A Corellian freighter vanished along the Kessara asteroid lane. Launch into Unified Space, neutralize the Imperial TIE wing picking over its transponder, and recover the shipyard voucher.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "enemy_defeated", "label": "Destroy Imperial TIE fighters in space (2)", "match_role": ["tie_fighter"], "match_planet": "", "target": 2},
			{"kind": "space_encounter", "label": "Resolve a deep-space encounter or report back", "target": 1},
		],
		"rewards": {
			"credits": 900,
			"xp": 650,
			"resources": {"tibanna": 2, "circuits": 2},
			"schematics": ["e11s_carbine"],
			"lore": ["yt1300_discount"],
			"manual_unlocks": ["worlds_atlas"],
		},
	},
	"q_ignis_forge": {
		"mission_id": "q_ignis_forge",
		"track": "A",
		"tier": 1,
		"difficulty": "Veteran",
		"title": "Fires of Cinderforge",
		"giver": "Foundry Armorer",
		"planet": "ignis",
		"prereqs": ["q_first_ship"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_ignis_forge.png",
		"briefing": "Jump through Hyperspace to Ignis Prime. Break the raiders occupying the ashfall lanes and harvest raw Beskar ore to unlock master-forged Mandalorian armor schematics.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "planet_visit", "label": "Travel to Ignis Prime", "match_planet": "ignis", "target": 1},
			{"kind": "enemy_defeated", "label": "Clear Raiders or Imperials on Ignis Prime (4)", "match_role": ["raider", "imperial"], "match_planet": "ignis", "target": 4, "waypoint": Vector3(0.0, 0.0, 0.0)},
			{"kind": "gather", "label": "Harvest Beskar ore on Ignis Prime", "match_item": ["beskar"], "target": 1, "waypoint": Vector3(0.0, 0.0, 0.0)},
		],
		"rewards": {
			"credits": 1200,
			"xp": 850,
			"resources": {"beskar": 4},
			"schematics": ["beskar_exo", "mando_tvisor"],
			"manual_unlocks": ["worlds_atlas"],
		},
	},
	"q_virelia_sanctuary": {
		"mission_id": "q_virelia_sanctuary",
		"track": "A",
		"tier": 1,
		"difficulty": "Veteran",
		"title": "Mists of Sylvan Spire",
		"giver": "Sanctuary Keeper",
		"planet": "virelia",
		"prereqs": ["q_first_ship"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_virelia_sanctuary.png",
		"briefing": "Poachers have encroached on Virelia's mist-shrouded sanctuary. Travel to the emerald moon, drive them from the groves, and meditate at Sylvan Spire to earn long-range marksman gear.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "planet_visit", "label": "Travel to Virelia", "match_planet": "virelia", "target": 1},
			{"kind": "enemy_defeated", "label": "Defeat Kyber Poachers on Virelia (3)", "match_role": ["raider", "imperial"], "match_planet": "virelia", "target": 3, "waypoint": Vector3(0.0, 0.0, 0.0)},
			{"kind": "meditate", "label": "Meditate at Sylvan Sanctuary Shrine", "match_planet": "virelia", "target": 1, "waypoint": Vector3(0.0, 0.0, 0.0)},
		],
		"rewards": {
			"credits": 1200,
			"xp": 850,
			"resources": {"kyber": 2},
			"schematics": ["dlt19x_sniper", "ion_emp_grenade"],
			"manual_unlocks": ["worlds_atlas", "force_training"],
		},
	},
	"q_cr90_heist": {
		"mission_id": "q_cr90_heist",
		"track": "A",
		"tier": 2,
		"difficulty": "Heroic",
		"title": "Blockade Runner Heist",
		"giver": "Holonet Syndicate",
		"planet": "space",
		"prereqs": ["q_smuggler_freighter"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_capital_heist.png",
		"briefing": "An Imperial-held CR90 Blockade Runner sits vulnerable in the sector. Slice the CR90 Hangar Shield Relay from a Slicing Console, breach the bay, and clear the garrison to claim the vessel.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "slice_target", "label": "Slice the CR90 Hangar Shield Relay at a Slicing Console", "match_target": "cr90_hangar_relay", "target": 1},
			{"kind": "enemy_defeated", "label": "Eliminate Imperial boarding defenders (4)", "match_role": ["imperial", "raider"], "match_planet": "", "target": 4},
		],
		"rewards": {
			"credits": 2500,
			"xp": 1400,
			"resources": {"durasteel": 6, "circuits": 4},
			"ships": ["cr90_corvette"],
			"manual_unlocks": ["slicing_hacking"],
		},
	},
	"q_arquitens_board": {
		"mission_id": "q_arquitens_board",
		"track": "A",
		"tier": 2,
		"difficulty": "Heroic",
		"title": "Ironclad Coup",
		"giver": "Holonet Syndicate",
		"planet": "space",
		"prereqs": ["q_cr90_heist", "q_ignis_forge"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_capital_heist.png",
		"briefing": "An Arquitens Light Cruiser patrols the volcanic lanes. Break its escort TIE wing, override its magnetic docking locks at a Slicing Console, and seize the command deck.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "enemy_defeated", "label": "Destroy escort TIE fighters (4)", "match_role": ["tie_fighter"], "match_planet": "", "target": 4},
			{"kind": "slice_target", "label": "Slice the Arquitens Docking Locks at a Slicing Console", "match_target": "arquitens_docking_locks", "target": 1},
			{"kind": "enemy_defeated", "label": "Clear Imperial security troops (5)", "match_role": ["imperial", "raider"], "match_planet": "", "target": 5},
		],
		"rewards": {
			"credits": 4000,
			"xp": 2200,
			"resources": {"beskar": 6},
			"ships": ["arquitens_cruiser"],
			"manual_unlocks": ["slicing_hacking"],
		},
	},
	"q_venator_coup": {
		"mission_id": "q_venator_coup",
		"track": "A",
		"tier": 2,
		"difficulty": "Legendary",
		"title": "Shadow of the Republic",
		"giver": "Holonet Syndicate",
		"planet": "space",
		"prereqs": ["q_arquitens_board", "q_virelia_sanctuary"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_capital_heist.png",
		"briefing": "A rogue Venator-class Star Destroyer drifts in deep Wild Space. Thin its fighter screen, crack the Venator Hangar Grid at a Slicing Console, and liberate its dorsal command deck.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "enemy_defeated", "label": "Destroy Venator TIE screen (6)", "match_role": ["tie_fighter"], "match_planet": "", "target": 6},
			{"kind": "slice_target", "label": "Slice the Venator Hangar Grid at a Slicing Console", "match_target": "venator_hangar_grid", "target": 1},
			{"kind": "enemy_defeated", "label": "Clear Imperial command garrison (6)", "match_role": ["imperial", "raider"], "match_planet": "", "target": 6},
		],
		"rewards": {
			"credits": 7000,
			"xp": 3400,
			"resources": {"kyber": 3},
			"ships": ["venator_destroyer"],
			"manual_unlocks": ["slicing_hacking"],
		},
	},
	"q_darth_vader": {
		"mission_id": "q_darth_vader",
		"track": "A",
		"tier": 3,
		"difficulty": "Endgame",
		"title": "Shadow of the Obsidian Sanctum",
		"giver": "Holonet Priority Alert",
		"planet": "ignis",
		"prereqs": ["q_venator_coup"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_darth_vader.png",
		"briefing": "Dark rumors echo across Ignis Prime: Darth Vader himself awaits inside the Obsidian Sanctum. Steel your blade, gather your squad, and survive the crimson duel.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "planet_visit", "label": "Deploy to Ignis Prime", "match_planet": "ignis", "target": 1},
			{"kind": "enemy_defeated", "label": "Defeat Darth Vader inside the Obsidian Sanctum", "match_role": ["boss"], "match_planet": "ignis", "target": 1, "waypoint": Vector3(0.0, 0.0, 0.0)},
		],
		"rewards": {
			"credits": 10000,
			"xp": 5000,
			"resources": {"kyber": 5, "beskar": 8},
			"schematics": ["cryo_concussion"],
			"lore": ["vader_codex"],
			"manual_unlocks": ["darth_vader_dossier"],
		},
	},
	"q_death_star": {
		"mission_id": "q_death_star",
		"track": "A",
		"tier": 3,
		"difficulty": "Endgame",
		"title": "The Death Star Approaches",
		"giver": "Holonet Priority Alert",
		"planet": "space",
		"prereqs": ["q_venator_coup"],
		"force_only": false,
		"card_image": "res://assets/textures/ui/missions/card_death_star.png",
		"briefing": "A moon-sized Imperial battle station has entered Wild Space. Slice Docking Bay 327's magnetic forcefield from a Slicing Console, engage its TIE wings, and prepare to destroy the reactor or seize command.",
		"on_accept_schematics": [],
		"steps": [
			{"kind": "slice_target", "label": "Slice Death Star Docking Bay 327 Forcefield", "match_target": "death_star_bay_327", "target": 1},
			{"kind": "enemy_defeated", "label": "Destroy DS-1 defending TIE wings (6)", "match_role": ["tie_fighter"], "match_planet": "", "target": 6},
		],
		"rewards": {
			"credits": 15000,
			"xp": 6500,
			"resources": {"beskar": 6, "kyber": 4, "circuits": 6},
			"lore": ["death_star_hero_medal"],
			"manual_unlocks": ["death_star_dossier"],
		},
	},
}

const TRACK_B_TEMPLATES: Array[Dictionary] = [
	{
		"template_id": "dyn_convoy_intercept",
		"title": "Convoy Interception",
		"planet": "space",
		"card_image": "res://assets/textures/ui/missions/card_frontier_ops.png",
		"briefing": "An Imperial supply convoy is running dark through the sector. Intercept its escort patrol and secure the shipping lane.",
		"step_kind": "space_encounter",
		"step_label": "Intercept & resolve Imperial space encounters (%d)",
		"base_target": 1,
		"base_credits": 240,
		"base_xp": 180,
		"base_res": {"durasteel": 2, "circuits": 1},
	},
	{
		"template_id": "dyn_raider_sweep",
		"title": "Raider Outpost Sweep",
		"planet": "kessara",
		"card_image": "res://assets/textures/ui/missions/card_canyon_speeder.png",
		"briefing": "Freelance marauders are taxing moisture caravans along the outer canyons. Thin their numbers before the next convoy departs.",
		"step_kind": "enemy_defeated",
		"match_role": ["raider", "imperial"],
		"match_planet": "kessara",
		"step_label": "Eliminate Raiders on Kessara (%d)",
		"base_target": 3,
		"base_credits": 220,
		"base_xp": 165,
		"base_res": {"durasteel": 2, "tibanna": 1},
	},
	{
		"template_id": "dyn_orbital_tie_purge",
		"title": "Orbital TIE Wing Purge",
		"planet": "space",
		"card_image": "res://assets/textures/ui/missions/card_smuggler_freighter.png",
		"briefing": "Imperial fighter patrols are locking down orbital lanes. Scramble into space and clear the hostile wing.",
		"step_kind": "enemy_defeated",
		"match_role": ["tie_fighter"],
		"match_planet": "",
		"step_label": "Destroy Imperial TIE fighters (%d)",
		"base_target": 3,
		"base_credits": 300,
		"base_xp": 220,
		"base_res": {"circuits": 2, "tibanna": 1},
	},
	{
		"template_id": "dyn_ore_defense",
		"title": "Ore Extraction Run",
		"planet": "ignis",
		"card_image": "res://assets/textures/ui/missions/card_ignis_forge.png",
		"briefing": "Refinery crews are short on alloys and circuit packs. Harvest surface veins and salvage caches to keep the foundries running.",
		"step_kind": "gather",
		"match_item": ["durasteel", "circuits", "tibanna", "beskar", "salvage"],
		"step_label": "Harvest alloy nodes or salvage caches (%d)",
		"base_target": 2,
		"base_credits": 200,
		"base_xp": 150,
		"base_res": {"durasteel": 3, "circuits": 1},
	},
	{
		"template_id": "dyn_distress_beacon",
		"title": "Emergency Distress Beacon",
		"planet": "space",
		"card_image": "res://assets/textures/ui/missions/card_frontier_ops.png",
		"briefing": "A faint SOS beacon repeats on frontier Holonet frequencies. Track down the skirmish and eliminate hostile forces.",
		"step_kind": "enemy_defeated",
		"match_role": ["raider", "imperial", "tie_fighter"],
		"match_planet": "",
		"step_label": "Neutralize hostile contacts (%d)",
		"base_target": 4,
		"base_credits": 260,
		"base_xp": 195,
		"base_res": {"circuits": 1, "tibanna": 2},
	},
]


static func get_track_a_spec(mission_id: String) -> Dictionary:
	if TRACK_A_MISSIONS.has(mission_id):
		return (TRACK_A_MISSIONS[mission_id] as Dictionary).duplicate(true)
	return {}


static func squad_scale_mult(squad_size: int) -> float:
	return 1.0 + 0.45 * float(maxi(1, squad_size) - 1)


static func build_dynamic_op(template: Dictionary, hero_level: int, squad_size: int, day_seed: int, slot_idx: int) -> Dictionary:
	var lvl: int = maxi(1, hero_level)
	var sq: int = maxi(1, squad_size)
	var smult: float = squad_scale_mult(sq)
	var lvl_mult: float = 1.0 + float(lvl - 1) * 0.14
	var tpl_id: String = str(template.get("template_id", "dyn_op"))
	var mid: String = "%s_d%d_s%d" % [tpl_id, day_seed, slot_idx]
	var base_tgt: int = int(template.get("base_target", 2))
	var scaled_tgt: int = maxi(1, int(ceil(float(base_tgt) * (1.0 + 0.35 * float(sq - 1)) * (1.0 + float(lvl - 1) * 0.08))))
	var credits: int = maxi(80, int(round(float(template.get("base_credits", 200)) * lvl_mult * smult)))
	var xp: int = maxi(80, int(round(float(template.get("base_xp", 160)) * lvl_mult * smult)))
	var res_out: Dictionary = {}
	var base_res: Dictionary = template.get("base_res", {})
	for rk in base_res.keys():
		res_out[str(rk)] = maxi(1, int(ceil(float(base_res[rk]) * (1.0 + float(sq - 1) * 0.4))))

	var step_d := {
		"kind": str(template.get("step_kind", "enemy_defeated")),
		"label": str(template.get("step_label", "Complete objective (%d)")) % scaled_tgt,
		"target": scaled_tgt,
		"progress": 0,
	}
	if template.has("match_role"):
		step_d["match_role"] = (template["match_role"] as Array).duplicate()
	if template.has("match_planet"):
		step_d["match_planet"] = str(template["match_planet"])
	if template.has("match_item"):
		step_d["match_item"] = (template["match_item"] as Array).duplicate()
	var op_planet: String = str(template.get("planet", "kessara"))
	if tpl_id == "dyn_raider_sweep":
		step_d["waypoint"] = Vector3(420.0, -11.5, 40.0)
	elif tpl_id == "dyn_ore_defense" and op_planet == "ignis":
		step_d["waypoint"] = Vector3(0.0, 0.0, 0.0)

	var diff_lbl: String = "Standard" if lvl < 4 else ("Veteran" if lvl < 8 else "Heroic")
	if sq > 1:
		diff_lbl += " · Squad x%d" % sq

	return {
		"mission_id": mid,
		"template_id": tpl_id,
		"track": "B",
		"tier": clampi(int(lvl / 3), 0, 3),
		"difficulty": diff_lbl,
		"title": "%s" % str(template.get("title", "Frontier Operation")),
		"giver": "Frontier Ops Board",
		"planet": str(template.get("planet", "kessara")),
		"card_image": str(template.get("card_image", "res://assets/textures/ui/missions/card_frontier_ops.png")),
		"briefing": str(template.get("briefing", "")),
		"enemy_hp_mult": roundf((1.0 + float(lvl - 1) * 0.12) * smult * 100.0) / 100.0,
		"enemy_dmg_mult": roundf((1.0 + float(lvl - 1) * 0.08) * (1.0 + 0.25 * float(sq - 1)) * 100.0) / 100.0,
		"squad_mult": roundf(smult * 100.0) / 100.0,
		"steps": [step_d],
		"rewards": {
			"credits": credits,
			"xp": xp,
			"resources": res_out,
		},
	}
