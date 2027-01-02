class_name HeroStats
extends RefCounted

# RPG progression model, 5 iconic hero presets, 13-point custom attribute buy,
# XP/leveling (1-30), and source-tagged modifier stack for Star Wars: Wild Space.

const ATTR_KEYS: PackedStringArray = ["str", "agi", "int", "vit", "for"]
const NON_FORCE_ATTR_KEYS: PackedStringArray = ["str", "agi", "int", "vit"]
const FORCE_ARCHETYPES: PackedStringArray = ["Force Exile"]
const ATTR_LABELS: Dictionary = {
	"str": "Strength",
	"agi": "Agility",
	"int": "Intelligence",
	"vit": "Vitality",
	"for": "Force",
}
const CRIT_DAMAGE_MULT: float = 1.5
const BASE_ATTR: int = 2
const MIN_FORCE_ATTR: int = 4
const CUSTOM_POOL: int = 13
const MAX_CREATE_ATTR: int = 10
const MAX_LEVEL: int = 30
const POINTS_PER_LEVEL: int = 2
const TOTAL_CREATE_SUM: int = BASE_ATTR * 5 + CUSTOM_POOL  # 23
const TOTAL_CREATE_SUM_NON_FORCE: int = BASE_ATTR * 4 + CUSTOM_POOL  # 21
const DEFAULT_MODEL_PATH: String = "res://assets/models/characters/hero_exile.glb"

const LEGACY_PRESET_ALIASES: Dictionary = {
	"kaelen_voss": "ilan_voss",
	"luke_skywalker": "ilan_voss",
	"bex_daro": "nia_calder",
	"sabine_wren": "nia_calder",
	"tala_wren": "salvage_ranger",
	"din_djarin": "salvage_ranger",
	"dax_kor": "dax_merrin",
	"boba_fett": "dax_merrin",
	"nira_sol": "teo_lark",
	"han_solo": "teo_lark",
	"obi_wan_kenobi": "oren_vale",
}

const PRESETS: Array[Dictionary] = [
	{
		"id": "ilan_voss",
		"name": "Ilan Voss",
		"archetype": "Force Exile",
		"kyber_id": "cobalt",
		"model_path": "res://assets/models/characters/hero_luke_skywalker.glb",
		"summary": "Balanced duelist with strong Force attunement",
		"attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8},
	},
	{
		"id": "nia_calder",
		"name": "Nia Calder",
		"archetype": "Slicer / Engineer",
		"kyber_id": "amber",
		"model_path": "res://assets/models/characters/hero_sabine_wren.glb",
		"summary": "Frontier engineer — unlocks Studio schematics early",
		"attributes": {"str": 3, "agi": 5, "int": 9, "vit": 4, "for": 0},
	},
	{
		"id": "salvage_ranger",
		"name": "Salvage Ranger",
		"archetype": "Frontier Hunter",
		"kyber_id": "cobalt",
		"model_path": "res://assets/models/characters/hero_din_djarin.glb",
		"summary": "Disciplined hunter with high crit and steady grit",
		"attributes": {"str": 5, "agi": 7, "int": 4, "vit": 5, "for": 0},
	},
	{
		"id": "dax_merrin",
		"name": "Dax Merrin",
		"archetype": "Frontier Hunter",
		"kyber_id": "amber",
		"model_path": "res://assets/models/characters/hero_boba_fett.glb",
		"summary": "Armored veteran brawler built for close-quarters combat",
		"attributes": {"str": 7, "agi": 3, "int": 5, "vit": 6, "for": 0},
	},
	{
		"id": "teo_lark",
		"name": "Teo Lark",
		"archetype": "Ace Drifter",
		"kyber_id": "viridian",
		"model_path": "res://assets/models/characters/hero_han_solo.glb",
		"summary": "Fast-reflex frontier pilot with sharp instincts and luck",
		"attributes": {"str": 4, "agi": 8, "int": 5, "vit": 4, "for": 0},
	},
	{
		"id": "oren_vale",
		"name": "Oren Vale",
		"archetype": "Force Exile",
		"kyber_id": "cobalt",
		"model_path": "res://assets/models/characters/hero_obi_wan_kenobi.glb",
		"summary": "Defensive guardian with calm precision and strong Force focus",
		"attributes": {"str": 4, "agi": 4, "int": 4, "vit": 4, "for": 7},
	},
]

const RESOURCE_KEYS: PackedStringArray = ["durasteel", "beskar", "kyber", "circuits", "tibanna"]

var hero_id: String = ""
var attributes: Dictionary = {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}
var level: int = 1
var xp: int = 0
var unspent_points: int = 0
var force_rank: int = 0
var force_xp: int = 0
var force_mastery: float = 0.0
var credits: int = 120
var active_bounty: Dictionary = {}  # only filled by old saves, MissionManager.refresh_saved_missions makes it a mission
var bounty_log: Dictionary = {}  # target id -> {"count", "last"}: captures so far and unix time of the latest
var placed_structures: Dictionary = {}
var has_companion_droid: bool = false
var companion_droid_bp: Dictionary = {}
var companion_droid_template: String = "bd7_unit"
var equipped_grenade: Dictionary = {}
var grenade_count: int = 0
var helmet_chip_toggles: Dictionary = {}
var selected_capital_ship: String = ""
var selected_speeder: String = ""
var saved_weapon_mode: int = -1
var active_blaster_slot: int = 0
var modular_loadouts: Dictionary = {}
var modular_template_configs: Dictionary = {}
var purchased_vehicle_upgrades: Dictionary = {}
var unlocked_schematics: PackedStringArray = PackedStringArray()
var owned_ships: PackedStringArray = PackedStringArray()
var owned_vehicles: PackedStringArray = PackedStringArray()
var tamed_animals: PackedStringArray = PackedStringArray()  # species, one each
var force_trials: Dictionary = default_force_trials()
var completed_missions: PackedStringArray = PackedStringArray()
var active_missions: Array[Dictionary] = []
var discovered_lore: PackedStringArray = PackedStringArray()
var heard_talks: Array[Dictionary] = []  # {who, role, lines}: every conversation once, for the journal and for missions that ask to talk to someone
var seen_intro_cutscene: bool = false
var taken_loot: Dictionary = {}  # WorldLoot key -> unix time when it is back
var slicer_spikes: int = 0
var resources: Dictionary = {
	"durasteel": 4,
	"beskar": 0,
	"kyber": 0,
	"circuits": 2,
	"tibanna": 0,
}
var discovered_materials: PackedStringArray = PackedStringArray(["durasteel", "circuits"])
var seen_studio_guides: PackedStringArray = PackedStringArray()
var gear_inventory: Array[Dictionary] = []
var equipped_gear: Dictionary = {"weapon": {}, "weapon_2": {}, "saber": {}, "helmet": {}, "armor": {}, "grenade": {}, "special": {}}
var kyber_id: String = "cobalt"
var archetype: String = "Force Exile"
var preset_id: String = "ilan_voss"
var model_path: String = "res://assets/models/characters/hero_luke_skywalker.glb"
var appearance: Dictionary = HeroAppearance.default_appearance()

# List of {source: String, stat: String, op: String ("add"|"mul"), value: float}
var _modifiers: Array[Dictionary] = []


static func default_attributes() -> Dictionary:
	return {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}


static func default_resources() -> Dictionary:
	return {
		"durasteel": 4,
		"beskar": 0,
		"kyber": 0,
		"circuits": 2,
		"tibanna": 0,
	}


static func default_force_trials() -> Dictionary:
	return {
		"bolts_deflected": 0,
		"push_hits": 0,
		"push_eliminations": 0,
		"shrines_visited": [],
		"meditated_shrines": [],
		"fighters_destroyed": 0,
		"bosses_defeated": 0,
	}


func owns_schematic(template_id: String) -> bool:
	return template_id != "" and unlocked_schematics.has(template_id)


func unlock_schematic(template_id: String) -> bool:
	if template_id == "" or unlocked_schematics.has(template_id):
		return false
	unlocked_schematics.append(template_id)
	return true


## A thing by its template or a built-in part by its option, e.g. "gas_filter"
func has_crafted(id: String) -> bool:
	return modular_template_configs.keys().any(func(k: Variant) -> bool: return str(k).get_slice(":", 1) == id or id in (modular_template_configs[k] as Dictionary).values())


func remember_talk(who: String, role: String, lines: Array) -> void:
	for t in heard_talks:
		if str(t["who"]) == who and t["lines"] == lines:
			return
	heard_talks.append({"who": who, "role": role, "lines": lines})


func owns_ship(ship_id: String) -> bool:
	if ship_id == "":
		return false
	if ship_id.begins_with("custom:"):
		return true
	return owned_ships.has(ship_id)


func unlock_ship(ship_id: String) -> bool:
	if ship_id == "" or owned_ships.has(ship_id):
		return false
	owned_ships.append(ship_id)
	return true


func owns_vehicle(vehicle_id: String) -> bool:
	return vehicle_id != "" and owned_vehicles.has(vehicle_id)


func unlock_vehicle(vehicle_id: String) -> bool:
	if vehicle_id == "" or owned_vehicles.has(vehicle_id):
		return false
	owned_vehicles.append(vehicle_id)
	return true


func owns_studio_template(category: String, template_id: String) -> bool:
	if category == "ship":
		return owns_ship(template_id)
	if category == "vehicle":
		return owns_vehicle(template_id)
	return owns_schematic(template_id)


func record_force_trial(key: String, value: Variant = 1) -> void:
	if force_trials.is_empty():
		force_trials = default_force_trials()
	if key == "shrines_visited" or key == "meditated_shrines":
		var pid: String = str(value).strip_edges().to_lower()
		if pid == "":
			return
		var arr: Array = force_trials.get(key, [])
		if not (arr is Array):
			arr = []
		if not arr.has(pid):
			arr.append(pid)
			force_trials[key] = arr
		return
	var cur: int = int(force_trials.get(key, 0))
	force_trials[key] = maxi(0, cur + int(value))


func has_visited_shrine(planet_id: String) -> bool:
	var pid: String = planet_id.strip_edges().to_lower()
	if pid == "":
		return false
	var visited: Variant = force_trials.get("shrines_visited", [])
	if visited is Array and (visited as Array).has(pid):
		return true
	var med: Variant = force_trials.get("meditated_shrines", [])
	return med is Array and (med as Array).has(pid)


static func is_force_archetype(arch: String) -> bool:
	return FORCE_ARCHETYPES.has(arch)


static func validate_attributes(attrs: Dictionary, arch: String = "Force Exile") -> Dictionary:
	var out: Dictionary = {}
	var total: int = 0
	var is_force: bool = is_force_archetype(arch)
	if is_force:
		for k in ATTR_KEYS:
			var min_v: int = MIN_FORCE_ATTR if k == "for" else BASE_ATTR
			var v: int = clampi(int(attrs.get(k, min_v)), min_v, MAX_CREATE_ATTR)
			out[k] = v
			total += v
		if total != TOTAL_CREATE_SUM:
			return {"ok": false, "error": "Attributes must total %d points (got %d)" % [TOTAL_CREATE_SUM, total], "attributes": out}
		return {"ok": true, "error": "", "attributes": out}
	for k in NON_FORCE_ATTR_KEYS:
		var v: int = clampi(int(attrs.get(k, BASE_ATTR)), BASE_ATTR, MAX_CREATE_ATTR)
		out[k] = v
		total += v
	out["for"] = 0
	if total != TOTAL_CREATE_SUM_NON_FORCE:
		return {"ok": false, "error": "Attributes must total %d points (got %d)" % [TOTAL_CREATE_SUM_NON_FORCE, total], "attributes": out}
	return {"ok": true, "error": "", "attributes": out}


static func normalize_preset_id(raw_preset_id: String) -> String:
	var pid: String = raw_preset_id.strip_edges().to_lower()
	if LEGACY_PRESET_ALIASES.has(pid):
		return str(LEGACY_PRESET_ALIASES[pid])
	for p in PRESETS:
		if str(p["id"]) == pid:
			return pid
	return str(PRESETS[0]["id"])


static func default_preset_for_archetype(arch: String) -> String:
	match arch:
		"Slicer / Engineer":
			return "nia_calder"
		"Frontier Hunter":
			return "salvage_ranger"
		"Ace Drifter":
			return "teo_lark"
		_:
			return "ilan_voss"


static func get_preset(raw_preset_id: String) -> Dictionary:
	var norm: String = normalize_preset_id(raw_preset_id)
	for p in PRESETS:
		if str(p["id"]) == norm:
			return p.duplicate(true)
	return PRESETS[0].duplicate(true)


static func resolve_model_path(hero_or_preset: Variant) -> String:
	var candidate: String = ""
	if hero_or_preset is String:
		var s: String = (hero_or_preset as String).strip_edges()
		if s.begins_with("res://") and s.ends_with(".glb"):
			candidate = s
		elif s != "":
			candidate = str(get_preset(s).get("model_path", DEFAULT_MODEL_PATH))
	elif hero_or_preset is Dictionary:
		var d: Dictionary = hero_or_preset
		var mp: String = str(d.get("model_path", "")).strip_edges()
		if mp != "":
			candidate = mp
		else:
			var pid: String = str(d.get("preset_id", "")).strip_edges()
			if pid == "":
				pid = str(d.get("id", "")).strip_edges()
			if pid != "" and (LEGACY_PRESET_ALIASES.has(pid.to_lower()) or _has_preset(pid.to_lower())):
				candidate = str(get_preset(pid).get("model_path", DEFAULT_MODEL_PATH))
			else:
				var arch_pid: String = default_preset_for_archetype(str(d.get("archetype", "Force Exile")))
				candidate = str(get_preset(arch_pid).get("model_path", DEFAULT_MODEL_PATH))
	if candidate != "" and ResourceLoader.exists(candidate):
		return candidate
	return DEFAULT_MODEL_PATH


static func _has_preset(pid: String) -> bool:
	for p in PRESETS:
		if str(p["id"]) == pid:
			return true
	return false


static func xp_to_next(lvl: int) -> int:
	var n: int = maxi(1, lvl) - 1
	return 400 + n * 600 + n * n * 60


# Hover text for the hero creator and the hero menu. The numbers come from get_derived() and the systems named here.
static func attr_help(key: String, has_force: bool) -> String:
	match key:
		"str":
			return "STRENGTH: hits harder.\nEach point:\n•  +6% grenade damage" + ("\n•  +6% lightsaber damage, also when thrown\n•  4% less stamina used when you block bolts" if has_force else "")
		"agi":
			return "AGILITY: faster and more precise.\nEach point:\n•  +2.5% walking, sprinting and sliding speed\n•  +1.5% chance that a blaster shot is a critical hit (50% more damage)"
		"int":
			return "INTELLIGENCE: better gear and easier hacking.\n•  From 5 on, every 2nd point unlocks Workbench parts one level earlier\n•  Each point: +8% XP from crafting\n•  Gear you build is 6% stronger from 5 points, 12% from 7 points\n•  Hacking: wider green band, slower carrier, more time, shorter sequences"
		"vit":
			return "VITALITY: survive longer.\nEach point:\n•  +18 health\n•  +8 stamina for sprinting, climbing, sliding and the grappling hook"
		"for":
			return "FORCE: stronger bond with the Force.\nEach point:\n•  Telekinesis lifts about 8% more weight\n•  3% less stamina used when you block bolts"
	return ""


static func mitigate_damage(raw: float, defense: float) -> float:
	return raw * 100.0 / (100.0 + maxf(0.0, defense))


static func compute_effective_eng_level(lvl: int, int_val: int) -> int:
	return maxi(1, lvl) + maxi(0, int_val - 3) / 2


func has_force_access() -> bool:
	return is_force_archetype(archetype) or force_rank >= 1


static func dict_has_force_access(hero_data: Dictionary) -> bool:
	var arch: String = str(hero_data.get("archetype", "Force Exile"))
	if is_force_archetype(arch):
		return true
	if int(hero_data.get("force_rank", 0)) >= 1:
		return true
	return false


func load_from_hero_dict(hero_data: Dictionary) -> void:
	archetype = str(hero_data.get("archetype", "Force Exile"))
	var raw_attrs: Variant = hero_data.get("attributes", {})
	if raw_attrs is Dictionary and not (raw_attrs as Dictionary).is_empty():
		var d_attrs: Dictionary = raw_attrs
		for k in ATTR_KEYS:
			attributes[k] = maxi(BASE_ATTR, int(d_attrs.get(k, BASE_ATTR)))
	else:
		# Legacy heroes saved before M3.5 receive archetype-matched defaults
		var arch: String = str(hero_data.get("archetype", "Force Exile"))
		match arch:
			"Slicer / Engineer":
				attributes = (PRESETS[1]["attributes"] as Dictionary).duplicate(true)
			"Frontier Hunter":
				attributes = (PRESETS[2]["attributes"] as Dictionary).duplicate(true)
			"Ace Drifter":
				attributes = (PRESETS[4]["attributes"] as Dictionary).duplicate(true)
			_:
				attributes = (PRESETS[0]["attributes"] as Dictionary).duplicate(true)

	hero_id = str(hero_data.get("hero_id", ""))
	level = clampi(int(hero_data.get("level", 1)), 1, MAX_LEVEL)
	xp = maxi(0, int(hero_data.get("xp", 0)))
	unspent_points = maxi(0, int(hero_data.get("unspent_points", 0)))
	force_rank = clampi(int(hero_data.get("force_rank", 0)), 0, ForceTraining.MAX_RANK)
	force_xp = maxi(0, int(hero_data.get("force_xp", 0)))
	if hero_data.has("force_mastery"):
		force_mastery = clampf(float(hero_data.get("force_mastery", 0.0)), 0.0, ForceTraining.MAX_MASTERY)
	else:
		force_mastery = ForceTraining.rank_to_mastery(force_rank)
	credits = maxi(0, int(hero_data.get("credits", 120)))
	var raw_bounty: Variant = hero_data.get("active_bounty", {})
	active_bounty = (raw_bounty as Dictionary).duplicate(true) if raw_bounty is Dictionary else {}
	bounty_log = {}
	var raw_log: Variant = hero_data.get("bounty_log", {})
	if raw_log is Dictionary:
		for tid in (raw_log as Dictionary):
			if raw_log[tid] is Dictionary:
				bounty_log[str(tid)] = (raw_log[tid] as Dictionary).duplicate()
	var raw_structs: Variant = hero_data.get("placed_structures", {})
	placed_structures = (raw_structs as Dictionary).duplicate(true) if raw_structs is Dictionary else {}
	has_companion_droid = bool(hero_data.get("has_companion_droid", false))
	var raw_dbp: Variant = hero_data.get("companion_droid_bp", {})
	companion_droid_bp = (raw_dbp as Dictionary).duplicate(true) if raw_dbp is Dictionary else {}
	companion_droid_template = str(hero_data.get("companion_droid_template", "bd7_unit"))
	var raw_eg: Variant = hero_data.get("equipped_grenade", {})
	equipped_grenade = (raw_eg as Dictionary).duplicate(true) if raw_eg is Dictionary else {}
	grenade_count = clampi(int(hero_data.get("grenade_count", 0)), 0, 99)
	var raw_hct: Variant = hero_data.get("helmet_chip_toggles", {})
	helmet_chip_toggles = (raw_hct as Dictionary).duplicate(true) if raw_hct is Dictionary else {}
	selected_capital_ship = str(hero_data.get("selected_capital_ship", ""))
	selected_speeder = str(hero_data.get("selected_speeder", ""))
	saved_weapon_mode = clampi(int(hero_data.get("weapon_mode", -1)), -1, 3)
	active_blaster_slot = clampi(int(hero_data.get("active_blaster_slot", 0)), 0, 1)
	var raw_ml: Variant = hero_data.get("modular_loadouts", {})
	modular_loadouts = (raw_ml as Dictionary).duplicate(true) if raw_ml is Dictionary else {}
	var raw_mtc: Variant = hero_data.get("modular_template_configs", {})
	modular_template_configs = (raw_mtc as Dictionary).duplicate(true) if raw_mtc is Dictionary else {}
	var raw_pvu: Variant = hero_data.get("purchased_vehicle_upgrades", {})
	purchased_vehicle_upgrades = (raw_pvu as Dictionary).duplicate(true) if raw_pvu is Dictionary else {}

	unlocked_schematics = _to_packed_strings(hero_data.get("unlocked_schematics", []))
	owned_ships = _to_packed_strings(hero_data.get("owned_ships", []))
	owned_vehicles = _to_packed_strings(hero_data.get("owned_vehicles", []))
	tamed_animals = _to_packed_strings(hero_data.get("tamed_animals", []))
	completed_missions = _to_packed_strings(hero_data.get("completed_missions", []))
	discovered_lore = _to_packed_strings(hero_data.get("discovered_lore", []))
	heard_talks.clear()
	var raw_talks: Variant = hero_data.get("heard_talks", [])
	if raw_talks is Array:
		for t in raw_talks:
			if t is Dictionary:
				heard_talks.append(t)
	active_missions.clear()
	var raw_am: Variant = hero_data.get("active_missions", [])
	if raw_am is Array:
		for m in (raw_am as Array):
			if m is Dictionary:
				active_missions.append((m as Dictionary).duplicate(true))
	seen_intro_cutscene = bool(hero_data.get("seen_intro_cutscene", false))
	var raw_loot: Variant = hero_data.get("taken_loot", {})
	taken_loot = (raw_loot as Dictionary).duplicate() if raw_loot is Dictionary else {}
	slicer_spikes = maxi(0, int(hero_data.get("slicer_spikes", 0)))

	force_trials = default_force_trials()
	var raw_ft: Variant = hero_data.get("force_trials", {})
	if raw_ft is Dictionary:
		var ftd: Dictionary = raw_ft
		for fk in ["bolts_deflected", "push_hits", "push_eliminations", "fighters_destroyed", "bosses_defeated"]:
			if ftd.has(fk):
				force_trials[fk] = maxi(0, int(ftd[fk]))
		for sk in ["shrines_visited", "meditated_shrines"]:
			if ftd.has(sk) and ftd[sk] is Array:
				var sarr: Array = []
				for sv in (ftd[sk] as Array):
					var norm_s: String = str(sv).strip_edges().to_lower()
					if norm_s != "" and not sarr.has(norm_s):
						sarr.append(norm_s)
				force_trials[sk] = sarr

	var raw_res: Variant = hero_data.get("resources", {})
	var next_res: Dictionary = default_resources()
	if raw_res is Dictionary and not (raw_res as Dictionary).is_empty():
		var d_res: Dictionary = raw_res
		for rk in RESOURCE_KEYS:
			next_res[rk] = maxi(0, int(d_res.get(rk, next_res[rk])))
	resources = next_res

	var raw_disc: Variant = hero_data.get("discovered_materials", [])
	discovered_materials = PackedStringArray(["durasteel", "circuits"])
	if raw_disc is Array:
		for m in (raw_disc as Array):
			var ms: String = str(m)
			if not discovered_materials.has(ms):
				discovered_materials.append(ms)
	for rk in RESOURCE_KEYS:
		if int(resources.get(rk, 0)) > 0 and not discovered_materials.has(rk):
			discovered_materials.append(rk)

	seen_studio_guides = PackedStringArray()
	var raw_guides: Variant = hero_data.get("seen_studio_guides", [])
	if raw_guides is Array:
		for g in (raw_guides as Array):
			var gs: String = str(g)
			if not seen_studio_guides.has(gs):
				seen_studio_guides.append(gs)

	gear_inventory.clear()
	var raw_inv: Variant = hero_data.get("gear_inventory", [])
	if raw_inv is Array:
		for item in (raw_inv as Array):
			if item is Dictionary:
				gear_inventory.append((item as Dictionary).duplicate(true))

	equipped_gear = {"weapon": {}, "weapon_2": {}, "saber": {}, "helmet": {}, "armor": {}, "grenade": {}, "special": {}}
	var raw_eq: Variant = hero_data.get("equipped_gear", {})
	if raw_eq is Dictionary:
		for slot in ["weapon", "weapon_2", "saber", "helmet", "armor", "grenade", "special"]:
			var sd: Variant = (raw_eq as Dictionary).get(slot, {})
			if sd is Dictionary:
				equipped_gear[slot] = (sd as Dictionary).duplicate(true)
	_move_sabers_to_own_slot()

	kyber_id = str(hero_data.get("kyber_id", "cobalt"))
	if not HeroAppearance.KYBER_SWATCHES.has(kyber_id):
		kyber_id = "cobalt"
	var raw_pid: String = str(hero_data.get("preset_id", "")).strip_edges()
	preset_id = normalize_preset_id(raw_pid) if raw_pid != "" else default_preset_for_archetype(archetype)
	model_path = resolve_model_path(hero_data)
	appearance = HeroAppearance.sanitize(hero_data.get("appearance", null), kyber_id)
	kyber_id = str(appearance["kyber_id"])


static func is_saber_record(rec: Variant) -> bool:
	if not (rec is Dictionary) or (rec as Dictionary).is_empty():
		return false
	var d: Dictionary = rec
	if d.get("modular_loadout") is Dictionary:
		var tpl: Dictionary = ModularCatalog.get_template("weapon", str((d["modular_loadout"] as Dictionary).get("template_id", "")))
		return str((d["modular_loadout"] as Dictionary).get("category", "weapon")) == "weapon" and str(tpl.get("kind", "blaster")) == "lightsaber"
	if d.get("bp_dict") is Dictionary and not (d["bp_dict"] as Dictionary).is_empty():
		return str(CoreGraphSolver.solve(VoxelBlueprintData.from_dict(d["bp_dict"])).get("weapon_kind", "")) == "lightsaber"
	return str(d.get("name", "")).to_lower().contains("saber")


# Older saves kept the lightsaber in a blaster slot or the bag. The equipped one moves to the saber slot
# (else the first in the bag); any further sabers stay in the bag so nothing is lost.
func _move_sabers_to_own_slot() -> void:
	for slot in ["weapon", "weapon_2"]:
		if is_saber_record(equipped_gear[slot]):
			if (equipped_gear["saber"] as Dictionary).is_empty() and has_force_access():
				equipped_gear["saber"] = equipped_gear[slot]
			else:
				gear_inventory.append(equipped_gear[slot])
			equipped_gear[slot] = {}
	if (equipped_gear["saber"] as Dictionary).is_empty() and has_force_access():
		for i in gear_inventory.size():
			if is_saber_record(gear_inventory[i]):
				equipped_gear["saber"] = gear_inventory[i]
				gear_inventory.remove_at(i)
				break


func _to_packed_strings(raw: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if raw is PackedStringArray:
		for s in (raw as PackedStringArray):
			var cs: String = str(s)
			if cs != "" and not out.has(cs):
				out.append(cs)
	elif raw is Array:
		for v in (raw as Array):
			var cs: String = str(v)
			if cs != "" and not out.has(cs):
				out.append(cs)
	return out


func _packed_to_array(psa: PackedStringArray) -> Array[String]:
	var out: Array[String] = []
	for s in psa:
		out.append(str(s))
	return out


func to_progress_dict() -> Dictionary:
	var disc_arr: Array[String] = _packed_to_array(discovered_materials)
	var guides_arr: Array[String] = _packed_to_array(seen_studio_guides)
	var inv_arr: Array = []
	for it in gear_inventory:
		if bool(it.get("loaner", false)):
			continue
		inv_arr.append(it.duplicate(true))
	var eq_clean: Dictionary = {}
	for slot in equipped_gear.keys():
		var sd: Variant = equipped_gear[slot]
		if sd is Dictionary and not bool((sd as Dictionary).get("loaner", false)):
			eq_clean[slot] = (sd as Dictionary).duplicate(true)
		else:
			eq_clean[slot] = {}
	var am_arr: Array = []
	for m in active_missions:
		if bool(m.get("coop_helper", false)):
			continue
		am_arr.append(m.duplicate(true))
	return {
		"attributes": attributes.duplicate(true),
		"level": level,
		"xp": xp,
		"unspent_points": unspent_points,
		"force_rank": force_rank,
		"force_xp": force_xp,
		"force_mastery": force_mastery,
		"credits": credits,
		"active_bounty": active_bounty.duplicate(true),
		"bounty_log": bounty_log.duplicate(true),
		"placed_structures": placed_structures.duplicate(true),
		"has_companion_droid": has_companion_droid,
		"companion_droid_bp": companion_droid_bp.duplicate(true),
		"companion_droid_template": companion_droid_template,
		"equipped_grenade": equipped_grenade.duplicate(true),
		"grenade_count": grenade_count,
		"helmet_chip_toggles": helmet_chip_toggles.duplicate(true),
		"selected_capital_ship": selected_capital_ship,
		"selected_speeder": selected_speeder,
		"weapon_mode": saved_weapon_mode,
		"active_blaster_slot": active_blaster_slot,
		"modular_loadouts": modular_loadouts.duplicate(true),
		"modular_template_configs": modular_template_configs.duplicate(true),
		"purchased_vehicle_upgrades": purchased_vehicle_upgrades.duplicate(true),
		"unlocked_schematics": _packed_to_array(unlocked_schematics),
		"owned_ships": _packed_to_array(owned_ships),
		"owned_vehicles": _packed_to_array(owned_vehicles),
		"tamed_animals": _packed_to_array(tamed_animals),
		"force_trials": force_trials.duplicate(true),
		"completed_missions": _packed_to_array(completed_missions),
		"active_missions": am_arr,
		"discovered_lore": _packed_to_array(discovered_lore),
		"heard_talks": heard_talks.duplicate(true),
		"seen_intro_cutscene": seen_intro_cutscene,
		"taken_loot": taken_loot.duplicate(),
		"slicer_spikes": slicer_spikes,
		"resources": resources.duplicate(true),
		"discovered_materials": disc_arr,
		"seen_studio_guides": guides_arr,
		"gear_inventory": inv_arr,
		"equipped_gear": eq_clean,
		"kyber_id": kyber_id,
		"preset_id": preset_id,
		"model_path": model_path,
		"appearance": appearance.duplicate(true),
	}


func get_attr(key: String) -> int:
	return int(attributes.get(key, BASE_ATTR))


func add_modifier(source: String, stat: String, op: String, value: float) -> void:
	_modifiers.append({
		"source": source,
		"stat": stat,
		"op": op,
		"value": value,
	})


func remove_source(source: String) -> void:
	for i in range(_modifiers.size() - 1, -1, -1):
		if str((_modifiers[i] as Dictionary)["source"]) == source:
			_modifiers.remove_at(i)


func clear_modifiers() -> void:
	_modifiers.clear()


func _apply_mods(stat: String, base_val: float) -> float:
	var add_sum: float = 0.0
	var mul_prod: float = 1.0
	for m in _modifiers:
		if str(m["stat"]) != stat:
			continue
		var op: String = str(m["op"])
		var val: float = float(m["value"])
		if op == "mul":
			mul_prod *= val
		else:
			add_sum += val
	return (base_val + add_sum) * mul_prod


func get_derived() -> Dictionary:
	var s_str: float = _apply_mods("str", float(get_attr("str")))
	var s_agi: float = _apply_mods("agi", float(get_attr("agi")))
	var s_int: float = _apply_mods("int", float(get_attr("int")))
	var s_vit: float = _apply_mods("vit", float(get_attr("vit")))
	var s_for: float = _apply_mods("for", float(get_attr("for")))

	var max_hp: float = _apply_mods("max_hp", 110.0 + s_vit * 18.0)
	var max_stamina: float = _apply_mods("max_stamina", 70.0 + s_vit * 8.0)
	var melee_mult: float = _apply_mods("melee_mult", 1.0 + (s_str - 2.0) * 0.06)
	var block_cost_mult: float = clampf(_apply_mods("block_cost_mult", 1.0 - (s_str - 2.0) * 0.04 - (s_for - 2.0) * 0.03), 0.45, 1.2)
	var move_speed_mult: float = _apply_mods("move_speed_mult", 1.0 + (s_agi - 2.0) * 0.025)
	var crit_chance: float = clampf(_apply_mods("crit_chance", 0.05 + (s_agi - 2.0) * 0.015), 0.05, 0.75)
	var studio_xp_mult: float = _apply_mods("studio_xp_mult", 1.0 + maxf(0.0, s_int - 2.0) * 0.08)
	var craft_cost_mult: float = clampf(_apply_mods("craft_cost_mult", 1.0 - maxf(0.0, s_int - 2.0) * 0.03), 0.70, 1.0)
	var effective_eng_level: int = compute_effective_eng_level(level, int(round(s_int)))
	var force_sensitive: bool = int(round(s_for)) >= 4
	var defense: float = maxf(0.0, _apply_mods("defense", 0.0))

	return {
		"max_hp": maxf(20.0, max_hp),
		"max_stamina": maxf(20.0, max_stamina),
		"melee_mult": maxf(0.5, melee_mult),
		"block_cost_mult": block_cost_mult,
		"move_speed_mult": maxf(0.6, move_speed_mult),
		"crit_chance": crit_chance,
		"studio_xp_mult": maxf(1.0, studio_xp_mult),
		"craft_cost_mult": craft_cost_mult,
		"effective_eng_level": effective_eng_level,
		"force_sensitive": force_sensitive,
		"defense": defense,
		"str": int(round(s_str)),
		"agi": int(round(s_agi)),
		"int": int(round(s_int)),
		"vit": int(round(s_vit)),
		"for": int(round(s_for)),
	}


func grant_xp(amount: int, tag: String = "") -> Dictionary:
	if amount <= 0 or level >= MAX_LEVEL:
		return {"gained": 0, "leveled_up": false, "levels_gained": 0, "level": level, "xp": xp, "xp_next": xp_to_next(level), "unspent_points": unspent_points}
	var gain: int = amount
	if tag == "craft" or tag == "studio":
		var d: Dictionary = get_derived()
		gain = maxi(1, int(round(float(amount) * float(d["studio_xp_mult"]))))
	xp += gain
	var levels_gained: int = 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		unspent_points += POINTS_PER_LEVEL
		levels_gained += 1
	if level >= MAX_LEVEL:
		xp = 0
	return {
		"gained": gain,
		"leveled_up": levels_gained > 0,
		"levels_gained": levels_gained,
		"level": level,
		"xp": xp,
		"xp_next": xp_to_next(level),
		"unspent_points": unspent_points,
	}


func spend_attribute_point(attr_key: String) -> bool:
	if unspent_points <= 0 or not ATTR_KEYS.has(attr_key):
		return false
	attributes[attr_key] = get_attr(attr_key) + 1
	unspent_points -= 1
	return true


func add_resources(delta_res: Dictionary) -> PackedStringArray:
	var newly_discovered := PackedStringArray()
	for k in delta_res.keys():
		var rk: String = str(k)
		var amt: int = int(delta_res[rk])
		if RESOURCE_KEYS.has(rk):
			resources[rk] = maxi(0, int(resources.get(rk, 0)) + amt)
			if amt > 0 and not discovered_materials.has(rk):
				discovered_materials.append(rk)
				newly_discovered.append(rk)
	return newly_discovered


func scaled_recipe(base_recipe: Dictionary) -> Dictionary:
	var mult: float = float(get_derived()["craft_cost_mult"])
	var out: Dictionary = {}
	for k in RESOURCE_KEYS:
		var base_amt: int = int(base_recipe.get(k, 0))
		if base_amt > 0:
			out[k] = maxi(1, int(ceil(float(base_amt) * mult)))
	return out


func can_afford(recipe: Dictionary) -> bool:
	for k in recipe.keys():
		var req: int = int(recipe[k])
		if req > int(resources.get(str(k), 0)):
			return false
	return true


func consume_resources(recipe: Dictionary) -> bool:
	if not can_afford(recipe):
		return false
	for k in recipe.keys():
		var rk: String = str(k)
		resources[rk] = maxi(0, int(resources.get(rk, 0)) - int(recipe[k]))
	return true
