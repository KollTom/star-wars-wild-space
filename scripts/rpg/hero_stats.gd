class_name HeroStats
extends RefCounted

# RPG progression model, 5 iconic hero presets, 13-point custom attribute buy,
# XP/leveling (1-30), and source-tagged modifier stack for Star Wars: Wild Space.

const ATTR_KEYS: PackedStringArray = ["str", "agi", "int", "vit", "for"]
const ATTR_LABELS: Dictionary = {
	"str": "Strength",
	"agi": "Agility",
	"int": "Intelligence",
	"vit": "Vitality",
	"for": "Force",
}
const BASE_ATTR: int = 2
const CUSTOM_POOL: int = 13
const MAX_CREATE_ATTR: int = 10
const MAX_LEVEL: int = 30
const POINTS_PER_LEVEL: int = 2
const TOTAL_CREATE_SUM: int = BASE_ATTR * 5 + CUSTOM_POOL  # 23

const PRESETS: Array[Dictionary] = [
	{
		"id": "kaelen_voss",
		"name": "Kaelen Voss",
		"archetype": "Force Exile",
		"kyber_id": "cobalt",
		"summary": "Balanced duelist with strong Force attunement",
		"attributes": {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8},
	},
	{
		"id": "bex_daro",
		"name": "Bex Daro",
		"archetype": "Slicer / Engineer",
		"kyber_id": "amber",
		"summary": "Master fabricator — unlocks Studio schematics early",
		"attributes": {"str": 2, "agi": 5, "int": 9, "vit": 5, "for": 2},
	},
	{
		"id": "tala_wren",
		"name": "Tala Wren",
		"archetype": "Frontier Hunter",
		"kyber_id": "cobalt",
		"summary": "Agile scout with high crit chance and steady grit",
		"attributes": {"str": 5, "agi": 7, "int": 4, "vit": 5, "for": 2},
	},
	{
		"id": "dax_kor",
		"name": "Dax Kor",
		"archetype": "Frontier Hunter",
		"kyber_id": "amber",
		"summary": "Heavy brawler built for close-quarters deflecting",
		"attributes": {"str": 7, "agi": 3, "int": 5, "vit": 6, "for": 2},
	},
	{
		"id": "nira_sol",
		"name": "Nira Sol",
		"archetype": "Ace Drifter",
		"kyber_id": "viridian",
		"summary": "Fast-reflex pilot with latent Force intuition",
		"attributes": {"str": 3, "agi": 7, "int": 5, "vit": 4, "for": 4},
	},
]

const RESOURCE_KEYS: PackedStringArray = ["durasteel", "beskar", "kyber", "circuits", "tibanna"]

var attributes: Dictionary = {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}
var level: int = 1
var xp: int = 0
var unspent_points: int = 0
var force_rank: int = 0
var credits: int = 250
var resources: Dictionary = {
	"durasteel": 16,
	"beskar": 0,
	"kyber": 0,
	"circuits": 6,
	"tibanna": 3,
}

# List of {source: String, stat: String, op: String ("add"|"mul"), value: float}
var _modifiers: Array[Dictionary] = []


static func default_attributes() -> Dictionary:
	return {"str": 4, "agi": 4, "int": 3, "vit": 4, "for": 8}


static func default_resources() -> Dictionary:
	return {
		"durasteel": 16,
		"beskar": 0,
		"kyber": 0,
		"circuits": 6,
		"tibanna": 3,
	}


static func validate_attributes(attrs: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var total: int = 0
	for k in ATTR_KEYS:
		var v: int = clampi(int(attrs.get(k, BASE_ATTR)), BASE_ATTR, MAX_CREATE_ATTR)
		out[k] = v
		total += v
	if total != TOTAL_CREATE_SUM:
		return {"ok": false, "error": "Attributes must total %d points (got %d)" % [TOTAL_CREATE_SUM, total], "attributes": out}
	return {"ok": true, "error": "", "attributes": out}


static func get_preset(preset_id: String) -> Dictionary:
	for p in PRESETS:
		if str(p["id"]) == preset_id:
			return p.duplicate(true)
	return PRESETS[0].duplicate(true)


static func xp_to_next(lvl: int) -> int:
	var n: int = maxi(1, lvl) - 1
	return 120 + n * 95 + n * n * 28


static func mitigate_damage(raw: float, defense: float) -> float:
	return raw * 100.0 / (100.0 + maxf(0.0, defense))


static func compute_effective_eng_level(lvl: int, int_val: int) -> int:
	return maxi(1, lvl) + maxi(0, int_val - 3) / 2


func load_from_hero_dict(hero_data: Dictionary) -> void:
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

	level = clampi(int(hero_data.get("level", 1)), 1, MAX_LEVEL)
	xp = maxi(0, int(hero_data.get("xp", 0)))
	unspent_points = maxi(0, int(hero_data.get("unspent_points", 0)))
	force_rank = maxi(0, int(hero_data.get("force_rank", 0)))
	credits = maxi(0, int(hero_data.get("credits", 250)))

	var raw_res: Variant = hero_data.get("resources", {})
	var next_res: Dictionary = default_resources()
	if raw_res is Dictionary and not (raw_res as Dictionary).is_empty():
		var d_res: Dictionary = raw_res
		for rk in RESOURCE_KEYS:
			next_res[rk] = maxi(0, int(d_res.get(rk, next_res[rk])))
	resources = next_res


func to_progress_dict() -> Dictionary:
	return {
		"attributes": attributes.duplicate(true),
		"level": level,
		"xp": xp,
		"unspent_points": unspent_points,
		"force_rank": force_rank,
		"credits": credits,
		"resources": resources.duplicate(true),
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

	var max_hp: float = _apply_mods("max_hp", 80.0 + s_vit * 15.0)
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


func add_resources(delta_res: Dictionary) -> void:
	for k in delta_res.keys():
		var rk: String = str(k)
		if RESOURCE_KEYS.has(rk):
			resources[rk] = maxi(0, int(resources.get(rk, 0)) + int(delta_res[rk]))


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
