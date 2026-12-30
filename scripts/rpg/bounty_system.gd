class_name BountySystem
extends RefCounted

# Dynamic Bounty Guild contracts spanning Kessara, Ignis Prime, Virelia & Orbit.

const CONTRACT_TEMPLATES: Array[Dictionary] = [
	{
		"id": "kessara_raiders",
		"title": "Canyon Raider Sweep",
		"planet": "kessara",
		"planet_label": "Kessara",
		"target_role": "raider",
		"target_count": 2,
		"credits": 140,
		"xp": 120,
		"resources": {"durasteel": 2, "tibanna": 1},
		"desc": "Clear 2 Canyon Raiders harassing Mos Vespera routes.",
	},
	{
		"id": "ignis_garrison",
		"title": "Foundry Garrison Strike",
		"planet": "ignis",
		"planet_label": "Ignis Prime",
		"target_role": "imperial",
		"target_count": 2,
		"credits": 220,
		"xp": 180,
		"resources": {"beskar": 2},
		"desc": "Neutralize 2 Imperial Troopers patrolling the basalt foundry.",
	},
	{
		"id": "virelia_poachers",
		"title": "Kyber Poacher Hunt",
		"planet": "virelia",
		"planet_label": "Virelia",
		"target_role": "raider",
		"target_count": 2,
		"credits": 240,
		"xp": 200,
		"resources": {"kyber": 1, "circuits": 2},
		"desc": "Stop 2 raiders looting the ancient Kyber grove on Virelia.",
	},
	{
		"id": "orbit_ties",
		"title": "Orbital TIE Intercept",
		"planet": "orbit",
		"planet_label": "Orbit",
		"target_role": "tie",
		"target_count": 2,
		"credits": 260,
		"xp": 220,
		"resources": {"tibanna": 2, "beskar": 1},
		"desc": "Destroy 2 patrolling TIE Fighters in high orbit.",
	},
]

var active_bounty: Dictionary = {}


func get_available_contracts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in CONTRACT_TEMPLATES:
		out.append((c as Dictionary).duplicate(true))
	return out


func accept_contract(contract_id: String) -> Dictionary:
	for c in CONTRACT_TEMPLATES:
		if str(c["id"]) == contract_id:
			active_bounty = (c as Dictionary).duplicate(true)
			active_bounty["progress"] = 0
			GameEvents.bounty_updated.emit(active_bounty.duplicate(true))
			return active_bounty.duplicate(true)
	return {}


func load_active_bounty(b: Dictionary) -> void:
	active_bounty = b.duplicate(true) if b != null else {}
	GameEvents.bounty_updated.emit(active_bounty.duplicate(true))


func get_active_bounty() -> Dictionary:
	return active_bounty.duplicate(true)


func abandon_bounty() -> void:
	active_bounty = {}
	GameEvents.bounty_updated.emit({})


func record_kill(role_tag: String, planet_id: String) -> Dictionary:
	if active_bounty.is_empty():
		return {"progressed": false, "completed": false, "reward": {}, "bounty": {}}
	if role_tag == "tie_fighter":
		role_tag = "tie"
	var req_role: String = str(active_bounty.get("target_role", ""))
	var req_planet: String = str(active_bounty.get("planet", ""))
	var role_match: bool = (req_role == role_tag) or (req_role == "raider" and role_tag == "turret")
	var planet_match: bool = (req_planet == "orbit" and role_tag == "tie") or (req_planet == planet_id)
	if not role_match or not planet_match:
		return {"progressed": false, "completed": false, "reward": {}, "bounty": active_bounty.duplicate(true)}

	var prog: int = int(active_bounty.get("progress", 0)) + 1
	var tgt: int = int(active_bounty.get("target_count", 1))
	active_bounty["progress"] = mini(prog, tgt)
	if prog >= tgt:
		var reward := {
			"title": str(active_bounty.get("title", "Bounty")),
			"credits": int(active_bounty.get("credits", 100)),
			"xp": int(active_bounty.get("xp", 100)),
			"resources": (active_bounty.get("resources", {}) as Dictionary).duplicate(true),
		}
		active_bounty = {}
		GameEvents.bounty_updated.emit({})
		return {"progressed": true, "completed": true, "reward": reward, "bounty": {}}

	GameEvents.bounty_updated.emit(active_bounty.duplicate(true))
	return {"progressed": true, "completed": false, "reward": {}, "bounty": active_bounty.duplicate(true)}
