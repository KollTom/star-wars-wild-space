class_name AccountStore
extends RefCounted

# Persistent JSON store (atomic write via .tmp + rename) for Star Wars: Wild Space.
# Server uses user://holonet_db.json; Offline Solo uses user://offline_save.json.
# Enforces salted SHA-256 passwords, max 6 locked hero slots, and max 32 blueprints per account.

const MAX_HERO_SLOTS: int = 6
const DELETED_HEROES_DIR := "user://deleted_heroes"
const MAX_BLUEPRINTS: int = 32
const VALID_ARCHETYPES: PackedStringArray = [
	"Force Exile",
	"Slicer / Engineer",
	"Frontier Hunter",
	"Ace Drifter",
]
const KYBER_COLORS: Dictionary[String, Color] = {
	"cobalt": Color(0.10, 0.60, 1.0),
	"viridian": Color(0.22, 0.88, 0.44),
	"amber": Color(0.95, 0.64, 0.20),
	"amethyst": Color(0.68, 0.24, 0.96),
	"crimson": Color(0.96, 0.18, 0.18),
	"ivory": Color(0.90, 0.94, 0.98),
}

var db_path: String
var _data: Dictionary = {"version": 1, "accounts": {}}


func _init(path: String = "user://holonet_db.json") -> void:
	db_path = path
	load_db()


func load_db() -> void:
	if not FileAccess.file_exists(db_path):
		_data = {"version": 1, "accounts": {}}
		return
	var raw: String = FileAccess.get_file_as_string(db_path)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if not d.has("accounts") or not (d["accounts"] is Dictionary):
			d["accounts"] = {}
		_data = d
	else:
		_data = {"version": 1, "accounts": {}}


func save_db() -> bool:
	var tmp_path: String = db_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("AccountStore: failed to open '%s' for writing" % tmp_path)
		return false
	f.store_string(JSON.stringify(_data, "\t"))
	f.close()
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(db_path)
	if FileAccess.file_exists(db_path):
		DirAccess.remove_absolute(abs_dst)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if err != OK:
		push_error("AccountStore: atomic rename failed (%s)" % error_string(err))
		return false
	return true


static func _hash_password(salt: String, password: String) -> String:
	return (salt + ":" + password + ":wildspace_v1").sha256_text()


static func _make_salt() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var bytes := PackedByteArray()
	for _i in 16:
		bytes.append(rng.randi_range(0, 255))
	return bytes.hex_encode()


static func get_kyber_color(kyber_id: String) -> Color:
	if KYBER_COLORS.has(kyber_id):
		return KYBER_COLORS[kyber_id]
	return KYBER_COLORS["cobalt"]


func authenticate(username: String, password: String) -> Dictionary:
	var clean_user: String = username.strip_edges().to_lower()
	if clean_user.length() < 2 or clean_user.length() > 24:
		return {"ok": false, "error": "Callsign must be 2–24 characters"}
	if password.length() < 3:
		return {"ok": false, "error": "Passkey must be at least 3 characters"}

	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		var salt: String = _make_salt()
		var acc_id: String = "acc_" + clean_user + "_" + str(Time.get_unix_time_from_system())
		accounts[clean_user] = {
			"account_id": acc_id,
			"username": clean_user,
			"display_name": username.strip_edges(),
			"salt": salt,
			"pass_hash": _hash_password(salt, password),
			"created_at": int(Time.get_unix_time_from_system()),
			"heroes": [],
			"blueprints": [],
		}
		save_db()
		var created: Dictionary = accounts[clean_user]
		return {
			"ok": true,
			"created": true,
			"account_id": created["account_id"],
			"username": created["username"],
			"display_name": created["display_name"],
			"heroes": (created["heroes"] as Array).duplicate(true),
			"blueprints": (created["blueprints"] as Array).duplicate(true),
			"error": "",
		}

	var acc: Dictionary = accounts[clean_user]
	var expected: String = str(acc.get("pass_hash", ""))
	var actual: String = _hash_password(str(acc.get("salt", "")), password)
	if expected != actual:
		return {"ok": false, "error": "Incorrect passkey for this callsign"}
	return {
		"ok": true,
		"created": false,
		"account_id": str(acc["account_id"]),
		"username": str(acc["username"]),
		"display_name": str(acc.get("display_name", clean_user)),
		"heroes": (acc.get("heroes", []) as Array).duplicate(true),
		"blueprints": (acc.get("blueprints", []) as Array).duplicate(true),
		"error": "",
	}


func get_heroes(username: String) -> Array:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return []
	var acc: Dictionary = accounts[clean_user]
	return (acc.get("heroes", []) as Array).duplicate(true)


func create_locked_hero(username: String, hero_name: String, archetype: String, kyber_id: String = "cobalt", attributes: Dictionary = {}, appearance: Dictionary = {}, preset_id: String = "", model_path: String = "") -> Dictionary:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return {"ok": false, "error": "Account not found"}
	var clean_name: String = hero_name.strip_edges()
	if clean_name.length() < 2 or clean_name.length() > 24:
		return {"ok": false, "error": "Hero name must be 2–24 characters"}
	if not VALID_ARCHETYPES.has(archetype):
		return {"ok": false, "error": "Pick an origin role first"}
	var clean_kyber: String = kyber_id if KYBER_COLORS.has(kyber_id) else "cobalt"

	var resolved_attrs: Dictionary = HeroStats.default_attributes()
	if not attributes.is_empty():
		var val_res: Dictionary = HeroStats.validate_attributes(attributes, archetype)
		if not bool(val_res["ok"]):
			return {"ok": false, "error": str(val_res["error"])}
		resolved_attrs = val_res["attributes"]
	else:
		match archetype:
			"Slicer / Engineer":
				resolved_attrs = (HeroStats.PRESETS[1]["attributes"] as Dictionary).duplicate(true)
			"Frontier Hunter":
				resolved_attrs = (HeroStats.PRESETS[2]["attributes"] as Dictionary).duplicate(true)
			"Ace Drifter":
				resolved_attrs = (HeroStats.PRESETS[4]["attributes"] as Dictionary).duplicate(true)

	var acc: Dictionary = accounts[clean_user]
	var heroes: Array = acc.get("heroes", [])
	if heroes.size() >= MAX_HERO_SLOTS:
		return {"ok": false, "error": "All %d hero slots are filled" % MAX_HERO_SLOTS}

	# The random part keeps two friends who make a hero in the same second apart: a room lets every hero in only once
	var hero_id: String = "hero_%d_%d_%d" % [int(Time.get_unix_time_from_system()), heroes.size() + 1, randi() % 1000000]
	var starter_items: Array[String] = ["medkit_x2", "commlink_mk1"]
	match archetype:
		"Force Exile":
			starter_items.append("training_lightsaber")
		"Slicer / Engineer":
			starter_items.append("slicer_spike")
		"Frontier Hunter":
			starter_items.append("visor_mk1")
		"Ace Drifter":
			starter_items.append("light_shuttle_pass")

	var clean_appearance: Dictionary = HeroAppearance.sanitize(appearance, clean_kyber)
	clean_kyber = str(clean_appearance["kyber_id"])
	var resolved_preset: String = HeroStats.normalize_preset_id(preset_id) if preset_id.strip_edges() != "" else HeroStats.default_preset_for_archetype(archetype)
	var resolved_model: String = HeroStats.resolve_model_path(model_path if model_path.strip_edges() != "" else resolved_preset)

	var hero := {
		"hero_id": hero_id,
		"name": clean_name,
		"archetype": archetype,
		"archetype_locked": true,
		"preset_id": resolved_preset,
		"model_path": resolved_model,
		"kyber_id": clean_kyber,
		"appearance": clean_appearance,
		"attributes": resolved_attrs,
		"level": 1,
		"xp": 0,
		"unspent_points": 0,
		"force_rank": 0,
		"force_xp": 0,
		"force_mastery": 0.0,
		"credits": 120,
		"resources": HeroStats.default_resources(),
		"equipped_ship": "",
		"selected_capital_ship": "",
		"selected_speeder": "",
		"unlocked_schematics": [],
		"owned_ships": [],
		"owned_vehicles": [],
		"tamed_animals": [],
		"force_trials": HeroStats.default_force_trials(),
		"completed_missions": [],
		"active_missions": [],
		"discovered_lore": [],
		"heard_talks": [],
		"seen_intro_cutscene": false,
		"taken_loot": {},
		"slicer_spikes": 0,
		"equipped_grenade": {},
		"grenade_count": 0,
		"helmet_chip_toggles": {},
		"companion_droid_template": "bd7_unit",
		"weapon_mode": 2,
		"active_blaster_slot": 0,
		"blueprints": [],
		"modular_loadouts": {},
		"modular_template_configs": {},
		"purchased_vehicle_upgrades": {},
		"equipped_gear": {"weapon": {}, "weapon_2": {}, "saber": {}, "helmet": {}, "armor": {}, "grenade": {}, "special": {}},
		"gear_inventory": [],
		"planet": "Kessara",
		"inventory": starter_items,
		"created_at": int(Time.get_unix_time_from_system()),
	}
	heroes.append(hero)
	acc["heroes"] = heroes
	save_db()
	return {"ok": true, "hero": hero.duplicate(true), "heroes": heroes.duplicate(true), "error": ""}


func update_hero_profile(username: String, hero_id: String, new_name: String, new_appearance: Dictionary) -> Dictionary:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return {"ok": false, "error": "Account not found"}
	var clean_name: String = new_name.strip_edges()
	if clean_name.length() < 2 or clean_name.length() > 24:
		return {"ok": false, "error": "Hero name must be 2–24 characters"}
	var acc: Dictionary = accounts[clean_user]
	var heroes: Array = acc.get("heroes", [])
	for i in heroes.size():
		var h: Dictionary = heroes[i]
		if str(h.get("hero_id", "")) == hero_id:
			h["name"] = clean_name
			if not new_appearance.is_empty():
				var cleaned_app: Dictionary = HeroAppearance.sanitize(new_appearance, str(h.get("kyber_id", "cobalt")))
				h["appearance"] = cleaned_app
				h["kyber_id"] = str(cleaned_app["kyber_id"])
			heroes[i] = h
			acc["heroes"] = heroes
			save_db()
			return {"ok": true, "hero": h.duplicate(true), "heroes": heroes.duplicate(true), "error": ""}
	return {"ok": false, "error": "Hero not found"}


func soft_delete_hero(username: String, hero_id: String) -> Dictionary:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return {"ok": false, "error": "Account not found"}
	var acc: Dictionary = accounts[clean_user]
	var heroes: Array = acc.get("heroes", [])
	for i in heroes.size():
		var h: Dictionary = heroes[i]
		if str(h.get("hero_id", "")) == hero_id:
			DirAccess.make_dir_recursive_absolute(DELETED_HEROES_DIR)
			var ts: int = int(Time.get_unix_time_from_system())
			var safe_id: String = hero_id.replace("/", "_").replace("\\", "_")
			var archive_path: String = "%s/%s_%s_%d.json" % [DELETED_HEROES_DIR, clean_user, safe_id, ts]
			var payload := {
				"username": clean_user,
				"deleted_at": ts,
				"hero": h.duplicate(true),
			}
			var wf := FileAccess.open(archive_path, FileAccess.WRITE)
			if wf == null:
				return {"ok": false, "error": "The hero was not deleted, because the game could not save to your disk. Check that there is free space, then try again."}
			wf.store_string(JSON.stringify(payload, "\t"))
			wf.close()
			heroes.remove_at(i)
			acc["heroes"] = heroes
			save_db()
			return {"ok": true, "archive_path": archive_path, "heroes": heroes.duplicate(true), "error": ""}
	return {"ok": false, "error": "Hero not found"}


func list_deleted_heroes(username: String = "") -> Array:
	var out: Array = []
	var da := DirAccess.open(DELETED_HEROES_DIR)
	if da == null:
		return out
	var clean_user: String = username.strip_edges().to_lower()
	da.list_dir_begin()
	var fn: String = da.get_next()
	while fn != "":
		if not da.current_is_dir() and fn.ends_with(".json"):
			var p: String = "%s/%s" % [DELETED_HEROES_DIR, fn]
			var rf := FileAccess.open(p, FileAccess.READ)
			if rf != null:
				var parsed: Variant = JSON.parse_string(rf.get_as_text())
				rf.close()
				if parsed is Dictionary:
					var d: Dictionary = parsed
					if clean_user == "" or str(d.get("username", "")) == clean_user:
						d["archive_path"] = p
						out.append(d)
		fn = da.get_next()
	da.list_dir_end()
	return out


func restore_deleted_hero(archive_path: String) -> Dictionary:
	if not FileAccess.file_exists(archive_path):
		return {"ok": false, "error": "Archive file missing"}
	var rf := FileAccess.open(archive_path, FileAccess.READ)
	if rf == null:
		return {"ok": false, "error": "Could not read archive file"}
	var parsed: Variant = JSON.parse_string(rf.get_as_text())
	rf.close()
	if not (parsed is Dictionary):
		return {"ok": false, "error": "Corrupt archive file"}
	var payload: Dictionary = parsed
	var clean_user: String = str(payload.get("username", "")).strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return {"ok": false, "error": "Account not found"}
	var acc: Dictionary = accounts[clean_user]
	var heroes: Array = acc.get("heroes", [])
	if heroes.size() >= MAX_HERO_SLOTS:
		return {"ok": false, "error": "All %d hero slots are filled" % MAX_HERO_SLOTS}
	var hero_d: Dictionary = (payload.get("hero", {}) as Dictionary).duplicate(true)
	if hero_d.is_empty():
		return {"ok": false, "error": "Archive contains no hero data"}
	heroes.append(hero_d)
	acc["heroes"] = heroes
	save_db()
	DirAccess.remove_absolute(archive_path)
	return {"ok": true, "hero": hero_d, "heroes": heroes.duplicate(true), "error": ""}


func save_hero_progress(username: String, hero_id: String, delta: Dictionary) -> bool:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return false
	var acc: Dictionary = accounts[clean_user]
	var heroes: Array = acc.get("heroes", [])
	for i in heroes.size():
		var h: Dictionary = heroes[i]
		if str(h.get("hero_id", "")) == hero_id:
			if delta.has("credits"):
				h["credits"] = maxi(0, int(delta["credits"]))
			if delta.has("planet"):
				h["planet"] = str(delta["planet"])
			if delta.has("inventory") and delta["inventory"] is Array:
				h["inventory"] = (delta["inventory"] as Array).duplicate(true)
			if delta.has("kyber_id") and KYBER_COLORS.has(str(delta["kyber_id"])):
				h["kyber_id"] = str(delta["kyber_id"])
			if delta.has("appearance") and delta["appearance"] is Dictionary:
				var cleaned_app: Dictionary = HeroAppearance.sanitize(delta["appearance"], str(h.get("kyber_id", "cobalt")))
				h["appearance"] = cleaned_app
				h["kyber_id"] = str(cleaned_app["kyber_id"])
			if delta.has("level"):
				h["level"] = clampi(int(delta["level"]), 1, HeroStats.MAX_LEVEL)
			if delta.has("xp"):
				h["xp"] = maxi(0, int(delta["xp"]))
			if delta.has("unspent_points"):
				h["unspent_points"] = maxi(0, int(delta["unspent_points"]))
			if delta.has("force_rank"):
				h["force_rank"] = clampi(int(delta["force_rank"]), 0, ForceTraining.MAX_RANK)
			if delta.has("force_xp"):
				h["force_xp"] = maxi(0, int(delta["force_xp"]))
			if delta.has("force_mastery"):
				h["force_mastery"] = clampf(float(delta["force_mastery"]), 0.0, ForceTraining.MAX_MASTERY)
			if delta.has("equipped_grenade") and delta["equipped_grenade"] is Dictionary:
				h["equipped_grenade"] = (delta["equipped_grenade"] as Dictionary).duplicate(true)
			if delta.has("grenade_count"):
				h["grenade_count"] = clampi(int(delta["grenade_count"]), 0, 99)
			if delta.has("helmet_chip_toggles") and delta["helmet_chip_toggles"] is Dictionary:
				h["helmet_chip_toggles"] = (delta["helmet_chip_toggles"] as Dictionary).duplicate(true)
			if delta.has("selected_capital_ship"):
				h["selected_capital_ship"] = str(delta["selected_capital_ship"])
			if delta.has("selected_speeder"):
				h["selected_speeder"] = str(delta["selected_speeder"])
			if delta.has("companion_droid_template"):
				h["companion_droid_template"] = str(delta["companion_droid_template"])
			if delta.has("preset_id"):
				h["preset_id"] = HeroStats.normalize_preset_id(str(delta["preset_id"]))
			if delta.has("model_path"):
				h["model_path"] = HeroStats.resolve_model_path(str(delta["model_path"]))
			if delta.has("weapon_mode"):
				h["weapon_mode"] = clampi(int(delta["weapon_mode"]), -1, 3)
			if delta.has("active_blaster_slot"):
				h["active_blaster_slot"] = clampi(int(delta["active_blaster_slot"]), 0, 1)
			if delta.has("modular_template_configs") and delta["modular_template_configs"] is Dictionary:
				h["modular_template_configs"] = (delta["modular_template_configs"] as Dictionary).duplicate(true)
			if delta.has("purchased_vehicle_upgrades") and delta["purchased_vehicle_upgrades"] is Dictionary:
				h["purchased_vehicle_upgrades"] = (delta["purchased_vehicle_upgrades"] as Dictionary).duplicate(true)
			if delta.has("blueprints") and delta["blueprints"] is Array:
				h["blueprints"] = (delta["blueprints"] as Array).duplicate(true)
			if delta.has("active_bounty") and delta["active_bounty"] is Dictionary:
				h["active_bounty"] = (delta["active_bounty"] as Dictionary).duplicate(true)
			if delta.has("bounty_log") and delta["bounty_log"] is Dictionary:
				h["bounty_log"] = (delta["bounty_log"] as Dictionary).duplicate(true)
			if delta.has("placed_structures") and delta["placed_structures"] is Dictionary:
				h["placed_structures"] = (delta["placed_structures"] as Dictionary).duplicate(true)
			if delta.has("has_companion_droid"):
				h["has_companion_droid"] = bool(delta["has_companion_droid"])
			if delta.has("companion_droid_bp") and delta["companion_droid_bp"] is Dictionary:
				h["companion_droid_bp"] = (delta["companion_droid_bp"] as Dictionary).duplicate(true)
			if delta.has("modular_loadouts") and delta["modular_loadouts"] is Dictionary:
				h["modular_loadouts"] = (delta["modular_loadouts"] as Dictionary).duplicate(true)
			if delta.has("attributes") and delta["attributes"] is Dictionary:
				var cleaned_attrs: Dictionary = {}
				var d_a: Dictionary = delta["attributes"]
				for k in HeroStats.ATTR_KEYS:
					cleaned_attrs[k] = maxi(HeroStats.BASE_ATTR, int(d_a.get(k, HeroStats.BASE_ATTR)))
				h["attributes"] = cleaned_attrs
			if delta.has("resources") and delta["resources"] is Dictionary:
				var cleaned_res: Dictionary = {}
				var d_r: Dictionary = delta["resources"]
				for rk in HeroStats.RESOURCE_KEYS:
					cleaned_res[rk] = maxi(0, int(d_r.get(rk, 0)))
				h["resources"] = cleaned_res
			if delta.has("equipped_ship"):
				h["equipped_ship"] = str(delta["equipped_ship"])
			if delta.has("discovered_materials") and delta["discovered_materials"] is Array:
				h["discovered_materials"] = (delta["discovered_materials"] as Array).duplicate(true)
			if delta.has("seen_studio_guides") and delta["seen_studio_guides"] is Array:
				h["seen_studio_guides"] = (delta["seen_studio_guides"] as Array).duplicate(true)
			if delta.has("unlocked_schematics") and delta["unlocked_schematics"] is Array:
				h["unlocked_schematics"] = (delta["unlocked_schematics"] as Array).duplicate(true)
			if delta.has("owned_ships") and delta["owned_ships"] is Array:
				h["owned_ships"] = (delta["owned_ships"] as Array).duplicate(true)
			if delta.has("owned_vehicles") and delta["owned_vehicles"] is Array:
				h["owned_vehicles"] = (delta["owned_vehicles"] as Array).duplicate(true)
			if delta.has("tamed_animals") and delta["tamed_animals"] is Array:
				h["tamed_animals"] = (delta["tamed_animals"] as Array).duplicate(true)
			if delta.has("force_trials") and delta["force_trials"] is Dictionary:
				h["force_trials"] = (delta["force_trials"] as Dictionary).duplicate(true)
			if delta.has("completed_missions") and delta["completed_missions"] is Array:
				h["completed_missions"] = (delta["completed_missions"] as Array).duplicate(true)
			if delta.has("active_missions") and delta["active_missions"] is Array:
				h["active_missions"] = (delta["active_missions"] as Array).duplicate(true)
			if delta.has("discovered_lore") and delta["discovered_lore"] is Array:
				h["discovered_lore"] = (delta["discovered_lore"] as Array).duplicate(true)
			if delta.has("heard_talks") and delta["heard_talks"] is Array:
				h["heard_talks"] = (delta["heard_talks"] as Array).duplicate(true)
			if delta.has("taken_loot") and delta["taken_loot"] is Dictionary:
				h["taken_loot"] = (delta["taken_loot"] as Dictionary).duplicate()
			if delta.has("seen_intro_cutscene"):
				h["seen_intro_cutscene"] = bool(delta["seen_intro_cutscene"])
			if delta.has("slicer_spikes"):
				h["slicer_spikes"] = maxi(0, int(delta["slicer_spikes"]))
			if delta.has("gear_inventory") and delta["gear_inventory"] is Array:
				var inv_filtered: Array = []
				for gi in (delta["gear_inventory"] as Array):
					if gi is Dictionary and bool((gi as Dictionary).get("loaner", false)):
						continue
					inv_filtered.append((gi as Dictionary).duplicate(true) if gi is Dictionary else gi)
				h["gear_inventory"] = inv_filtered
			if delta.has("equipped_gear") and delta["equipped_gear"] is Dictionary:
				var eq_filtered: Dictionary = {}
				for ek in (delta["equipped_gear"] as Dictionary).keys():
					var ev: Variant = (delta["equipped_gear"] as Dictionary)[ek]
					if ev is Dictionary and not bool((ev as Dictionary).get("loaner", false)):
						eq_filtered[ek] = (ev as Dictionary).duplicate(true)
					else:
						eq_filtered[ek] = {}
				h["equipped_gear"] = eq_filtered
			heroes[i] = h
			acc["heroes"] = heroes
			save_db()
			return true
	return false


func _find_hero_index(acc: Dictionary, hero_id: String) -> int:
	if hero_id == "":
		return -1
	var heroes: Array = acc.get("heroes", [])
	for i in heroes.size():
		if str((heroes[i] as Dictionary).get("hero_id", "")) == hero_id:
			return i
	return -1


func save_blueprint(username: String, bp_dict: Dictionary, hero_id: String = "") -> Dictionary:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return {"ok": false, "error": "Account not found"}
	var acc: Dictionary = accounts[clean_user]
	var hidx: int = _find_hero_index(acc, hero_id)
	var bps: Array
	if hidx >= 0:
		var h: Dictionary = acc["heroes"][hidx]
		bps = (h.get("blueprints", []) as Array).duplicate(true)
	else:
		bps = acc.get("blueprints", [])
	var bp_id: String = str(bp_dict.get("blueprint_id", ""))
	if bp_id == "":
		bp_id = "bp_%d_%d" % [int(Time.get_unix_time_from_system()), bps.size() + 1]
	var copy: Dictionary = bp_dict.duplicate(true)
	copy["blueprint_id"] = bp_id

	var replaced: bool = false
	for i in bps.size():
		if str((bps[i] as Dictionary).get("blueprint_id", "")) == bp_id:
			bps[i] = copy
			replaced = true
			break
	if not replaced:
		if bps.size() >= MAX_BLUEPRINTS:
			return {"ok": false, "error": "Blueprint limit (%d) reached" % MAX_BLUEPRINTS}
		bps.append(copy)
	if hidx >= 0:
		acc["heroes"][hidx]["blueprints"] = bps
	else:
		acc["blueprints"] = bps
	save_db()
	return {"ok": true, "blueprint": copy.duplicate(true), "blueprints": bps.duplicate(true), "error": ""}


func get_blueprints(username: String, hero_id: String = "") -> Array:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return []
	var acc: Dictionary = accounts[clean_user]
	var hidx: int = _find_hero_index(acc, hero_id)
	if hidx >= 0:
		return ((acc["heroes"][hidx] as Dictionary).get("blueprints", []) as Array).duplicate(true)
	return (acc.get("blueprints", []) as Array).duplicate(true)


func delete_blueprint(username: String, bp_id: String, hero_id: String = "") -> Dictionary:
	var clean_user: String = username.strip_edges().to_lower()
	var accounts: Dictionary = _data["accounts"]
	if not accounts.has(clean_user):
		return {"ok": false, "error": "Account not found"}
	var acc: Dictionary = accounts[clean_user]
	var hidx: int = _find_hero_index(acc, hero_id)
	var bps: Array
	if hidx >= 0:
		bps = ((acc["heroes"][hidx] as Dictionary).get("blueprints", []) as Array).duplicate(true)
	else:
		bps = acc.get("blueprints", [])
	for i in range(bps.size() - 1, -1, -1):
		if str((bps[i] as Dictionary).get("blueprint_id", "")) == bp_id:
			bps.remove_at(i)
	if hidx >= 0:
		acc["heroes"][hidx]["blueprints"] = bps
	else:
		acc["blueprints"] = bps
	save_db()
	return {"ok": true, "blueprints": bps.duplicate(true), "error": ""}
