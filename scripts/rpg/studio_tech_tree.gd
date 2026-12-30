class_name StudioTechTree
extends RefCounted

# Level-gated unlock ladder for the 2D Blueprint Studio.
# Uses HeroStats effective_eng_level (level + floor(max(0, INT - 3) / 2)),
# so high-INT engineers unlock schematics substantially faster.

const CATEGORY_GATES: Dictionary = {
	"weapon": 1,
	"grenade": 1,
	"device": 1,
	"helmet": 6,
	"armor": 10,
	"droid": 10,
	"machine": 15,
	"ship": 24,
}

# Shape indices mirror VoxelBlueprintData.SHAPE_NAMES
const SHAPE_GATES: Dictionary = {
	"0": 1,  # Cube
	"1": 1,  # Bevel
	"2": 6,  # Wedge 45
	"5": 6,  # Glasteel
	"4": 10,  # Cylinder
	"3": 10,  # Corner
}

const TOOL_GATES: Dictionary = {
	"paint": 1,
	"wire": 1,
	"dropper": 1,
	"mirror_x": 6,
	"box_fill": 6,
}

# Material indices mirror VoxelBlueprintData.MATERIALS
const MATERIAL_GATES: Dictionary = {
	"1": 1,   # Brushed Durasteel
	"2": 1,   # Ochre Hull
	"7": 1,   # Sandstone
	"8": 1,   # Worn Leather
	"6": 6,   # Ivory Plastoid
	"5": 6,   # Olive Drab
	"4": 15,   # Cobalt Hull
	"3": 15,   # Rebel Crimson
	"0": 19,  # Weathered Beskar
	"9": 24,  # Plasma Trim
}

const TEMPLATE_GATES: Dictionary = {
	"frontier_pistol": 1,
	"thermal_detonator": 1,
	"beskar_carbine": 6,
	"tracker_helmet": 6,
	"exo_armor": 10,
	"bd_companion": 10,
	"beskar_fabricator": 15,
	"crossguard_saber": 19,
	"viper_fighter": 24,
}

const CORE_GATES: Dictionary = {
	# Lvl 1 starter cores
	"power_cell": 1,
	"grip_trigger": 1,
	"blaster_emitter": 1,
	"detonator_core": 1,
	"ion_emp_cell": 1,
	"cryo_canister": 4,
	"impact_fuse": 4,
	"velocity_accelerator": 6,
	"holo_screen": 1,
	"voice_transceiver": 1,

	# Lvl 6 precision / helmet entry
	"optic_scope": 6,
	"cooling_fin": 6,
	"visor_glass": 6,
	"chip_threat_tracker": 6,
	"chip_rangefinder": 6,
	"slicer_processor": 6,
	"ship_beacon": 6,

	# Lvl 10 armor & tactical HUD
	"stun_capacitor": 10,
	"chip_minimap": 10,
	"armor_plate_matrix": 10,
	"gadget_grapple": 10,
	"gadget_bacta": 10,
	"droid_brain": 10,
	"repulsor_drive": 10,
	"scanner_eye": 10,

	# Lvl 15 advanced combat & fabrication
	"power_pack": 15,
	"plasma_coil": 15,
	"overcharge_module": 15,
	"chip_thermal_xray": 15,
	"chip_weakspot": 15,
	"gadget_jetpack": 15,
	"gadget_buckler": 15,
	"gadget_sensor_pulse": 15,
	"fabricator_nozzle": 15,
	"gantry_strut": 15,

	# Lvl 19 Beskar / Kyber / high-tier gear
	"kyber_chamber": 19,
	"alloy_smelter": 19,
	"gadget_cloak": 19,
	"gadget_micro_dart": 19,
	"gadget_mag_boots": 19,
	"reactor_core": 19,

	# Lvl 24 starship engineering
	"pilot_seat": 24,
	"sublight_thruster": 24,
	"laser_hardpoint": 24,
	"turret_ring": 24,
	"shield_generator": 24,
	"sfoil_actuator": 24,
	"hyperdrive_core": 24,
}


static func required_level(kind: String, id: Variant) -> int:
	var key: String = str(id)
	match kind:
		"category", "cat":
			return int(CATEGORY_GATES.get(key, 1))
		"shape":
			return int(SHAPE_GATES.get(key, 1))
		"material", "mat":
			return int(MATERIAL_GATES.get(key, 1))
		"core":
			return int(CORE_GATES.get(key, 1))
		"tool":
			return int(TOOL_GATES.get(key, 1))
		"template":
			return int(TEMPLATE_GATES.get(key, 1))
		_:
			return 1


static func required_discoveries(kind: String, id: Variant) -> PackedStringArray:
	var key: String = str(id)
	var out := PackedStringArray()
	if kind == "material" or kind == "mat":
		var idx: int = int(id)
		if idx >= 0 and idx < VoxelBlueprintData.MATERIALS.size():
			var alloy: String = str(VoxelBlueprintData.MATERIALS[idx].get("alloy", "durasteel"))
			if alloy == "beskar" or alloy == "kyber":
				out.append(alloy)
	elif kind == "core" and VoxelBlueprintData.CORE_CATALOG.has(key):
		var cost: Dictionary = VoxelBlueprintData.CORE_CATALOG[key].get("cost", {})
		for rk in ["beskar", "kyber", "tibanna"]:
			if int(cost.get(rk, 0)) > 0:
				out.append(rk)
	return out


static func _dev_unlock_on() -> bool:
	return GameSettings != null and GameSettings.dev_mode and GameSettings.dev_unlock_all


static func check_unlock(kind: String, id: Variant, effective_eng_level: int, discovered: PackedStringArray, sandbox: bool = false) -> Dictionary:
	var req_lvl: int = required_level(kind, id)
	if sandbox or _dev_unlock_on():
		return {"ok": true, "req_level": req_lvl, "missing_material": "", "reason": ""}
	if effective_eng_level < req_lvl:
		return {"ok": false, "req_level": req_lvl, "missing_material": "", "reason": "Requires Eng Lvl %d" % req_lvl}
	for mat_id in required_discoveries(kind, id):
		if not discovered.has(mat_id):
			return {"ok": false, "req_level": req_lvl, "missing_material": mat_id, "reason": "Discover %s first" % mat_id.capitalize()}
	return {"ok": true, "req_level": req_lvl, "missing_material": "", "reason": ""}


static func is_unlocked(kind: String, id: Variant, effective_eng_level: int, sandbox: bool = false) -> bool:
	if sandbox or _dev_unlock_on():
		return true
	return effective_eng_level >= required_level(kind, id)


static func get_unlock_summary(effective_eng_level: int) -> Dictionary:
	var unlocked_cats := PackedStringArray()
	for c in CATEGORY_GATES.keys():
		if effective_eng_level >= int(CATEGORY_GATES[c]):
			unlocked_cats.append(str(c))
	var unlocked_cores: int = 0
	for cid in CORE_GATES.keys():
		if effective_eng_level >= int(CORE_GATES[cid]):
			unlocked_cores += 1
	return {
		"effective_eng_level": effective_eng_level,
		"categories": unlocked_cats,
		"cores_unlocked": unlocked_cores,
		"cores_total": CORE_GATES.size(),
	}
