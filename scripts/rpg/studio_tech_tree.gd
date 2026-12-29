class_name StudioTechTree
extends RefCounted

# Level-gated unlock ladder for the 2D Blueprint Studio.
# Uses HeroStats effective_eng_level (level + floor(max(0, INT - 3) / 2)),
# so high-INT engineers unlock schematics substantially faster.

const CATEGORY_GATES: Dictionary = {
	"weapon": 1,
	"grenade": 1,
	"device": 1,
	"helmet": 3,
	"armor": 5,
	"droid": 5,
	"machine": 8,
	"ship": 16,
}

# Shape indices mirror VoxelBlueprintData.SHAPE_NAMES
const SHAPE_GATES: Dictionary = {
	"0": 1,  # Cube
	"1": 1,  # Bevel
	"2": 3,  # Wedge 45
	"5": 3,  # Glasteel
	"4": 5,  # Cylinder
	"3": 5,  # Corner
}

const TOOL_GATES: Dictionary = {
	"paint": 1,
	"wire": 1,
	"dropper": 1,
	"mirror_x": 3,
	"box_fill": 3,
}

# Material indices mirror VoxelBlueprintData.MATERIALS
const MATERIAL_GATES: Dictionary = {
	"1": 1,   # Brushed Durasteel
	"2": 1,   # Ochre Hull
	"7": 1,   # Sandstone
	"8": 1,   # Worn Leather
	"6": 3,   # Ivory Plastoid
	"5": 3,   # Olive Drab
	"4": 8,   # Cobalt Hull
	"3": 8,   # Rebel Crimson
	"0": 12,  # Weathered Beskar
	"9": 16,  # Plasma Trim
}

const TEMPLATE_GATES: Dictionary = {
	"frontier_pistol": 1,
	"thermal_detonator": 1,
	"beskar_carbine": 3,
	"tracker_helmet": 3,
	"exo_armor": 5,
	"bd_companion": 5,
	"beskar_fabricator": 8,
	"crossguard_saber": 12,
	"viper_fighter": 16,
}

const CORE_GATES: Dictionary = {
	# Lvl 1 starter cores
	"power_cell": 1,
	"grip_trigger": 1,
	"blaster_emitter": 1,
	"detonator_core": 1,
	"ion_emp_cell": 1,
	"cryo_canister": 2,
	"impact_fuse": 2,
	"velocity_accelerator": 3,
	"holo_screen": 1,
	"voice_transceiver": 1,

	# Lvl 3 precision / helmet entry
	"optic_scope": 3,
	"cooling_fin": 3,
	"visor_glass": 3,
	"chip_threat_tracker": 3,
	"chip_rangefinder": 3,
	"slicer_processor": 3,
	"ship_beacon": 3,

	# Lvl 5 armor & tactical HUD
	"stun_capacitor": 5,
	"chip_minimap": 5,
	"armor_plate_matrix": 5,
	"gadget_grapple": 5,
	"gadget_bacta": 5,
	"droid_brain": 5,
	"repulsor_drive": 5,
	"scanner_eye": 5,

	# Lvl 8 advanced combat & fabrication
	"power_pack": 8,
	"plasma_coil": 8,
	"overcharge_module": 8,
	"chip_thermal_xray": 8,
	"chip_weakspot": 8,
	"gadget_jetpack": 8,
	"gadget_buckler": 8,
	"gadget_sensor_pulse": 8,
	"fabricator_nozzle": 8,
	"gantry_strut": 8,

	# Lvl 12 Beskar / Kyber / high-tier gear
	"kyber_chamber": 12,
	"alloy_smelter": 12,
	"gadget_cloak": 12,
	"gadget_micro_dart": 12,
	"gadget_mag_boots": 12,
	"reactor_core": 12,

	# Lvl 16 starship engineering
	"pilot_seat": 16,
	"sublight_thruster": 16,
	"laser_hardpoint": 16,
	"turret_ring": 16,
	"shield_generator": 16,
	"sfoil_actuator": 16,
	"hyperdrive_core": 16,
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
