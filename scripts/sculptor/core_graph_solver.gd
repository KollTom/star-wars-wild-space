class_name CoreGraphSolver
extends RefCounted

# Evaluates a VoxelBlueprintData's functional cores, conduit wires, mass, power balance,
# cooling, weapon stats, helmet HUD chips, all 8 armor gadgets, machine tier, and material recipe.

const NEIGHBORS: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
	Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),
]


static func solve(bp: VoxelBlueprintData, int_stat: int = 3) -> Dictionary:
	var voxel_count: int = bp.voxels.size()
	var mass_kg: float = 0.0
	var com_acc := Vector3.ZERO
	var power_gen: int = 0
	var power_draw: int = 0
	var cooling: int = 0
	var armor_score: float = 0.0
	var recipe: Dictionary = {"durasteel": 0, "beskar": 0, "kyber": 0, "circuits": 0, "tibanna": 0}
	var warnings := PackedStringArray()

	var power_sources: Array[Vector3i] = []
	var core_positions: Array[Vector3i] = []
	var adj: Dictionary = {}

	# Build adjacency from conduit wires (always conductive!)
	for w in bp.wires:
		var a: Vector3i = w["from"]
		var b: Vector3i = w["to"]
		if not adj.has(a): adj[a] = []
		if not adj.has(b): adj[b] = []
		(adj[a] as Array).append(b)
		(adj[b] as Array).append(a)

	var mass_scale: float = clampf(bp.voxel_size * 0.4, 0.008, 1.0)
	for key in bp.voxels.keys():
		var p: Vector3i = key
		var cell: Dictionary = bp.voxels[p]
		var mat_info: Dictionary = VoxelBlueprintData.MATERIALS[int(cell["mat"])]
		var m: float = float(mat_info["mass"]) * mass_scale
		mass_kg += m
		com_acc += Vector3(p) * m
		armor_score += float(mat_info["armor"])
		var alloy: String = str(mat_info["alloy"])
		recipe[alloy] = int(recipe.get(alloy, 0)) + 1

		var core_id: String = str(cell["core"])
		if core_id != "" and VoxelBlueprintData.CORE_CATALOG.has(core_id):
			var cinfo: Dictionary = VoxelBlueprintData.CORE_CATALOG[core_id]
			mass_kg += float(cinfo["mass"]) * mass_scale
			power_gen += int(cinfo["gen"])
			power_draw += int(cinfo["draw"])
			cooling += int(cinfo["cool"])
			core_positions.append(p)
			if int(cinfo["gen"]) > 0:
				power_sources.append(p)
			var cost: Dictionary = cinfo["cost"]
			for res_key in cost.keys():
				recipe[res_key] = int(recipe.get(res_key, 0)) + int(cost[res_key])

	# Convert voxel counts into clean rounded fabrication alloy totals
	recipe["durasteel"] = maxi(1, int(ceil(float(recipe["durasteel"]) * 0.25)))
	if int(recipe["beskar"]) > 0:
		recipe["beskar"] = maxi(1, int(ceil(float(recipe["beskar"]) * 0.25)))

	# BFS power connectivity from all power sources through conduit wires AND adjacent conductive cores
	var powered_set: Dictionary = {}
	var queue: Array[Vector3i] = []
	for src in power_sources:
		powered_set[src] = true
		queue.append(src)
	while not queue.is_empty():
		var cur: Vector3i = queue.pop_front()
		if adj.has(cur):
			for nb_var in (adj[cur] as Array):
				var nb: Vector3i = nb_var
				if not powered_set.has(nb):
					powered_set[nb] = true
					queue.append(nb)
		for dir in NEIGHBORS:
			var np: Vector3i = cur + dir
			if bp.voxels.has(np) and not powered_set.has(np):
				var nc: Dictionary = bp.voxels[np]
				if str(nc["core"]) != "":
					powered_set[np] = true
					queue.append(np)

	var power_ok: bool = power_gen >= power_draw
	if power_draw > 0 and power_sources.is_empty():
		warnings.append("No power cell or reactor installed")
	elif not power_ok:
		warnings.append("Underpowered (%d W draw vs %d W gen)" % [power_draw, power_gen])

	var weapon_kind: String = "none"
	var dps: float = 0.0
	var fire_rate: float = 1.0
	var crit_bonus: float = 0.0
	var bolt_speed: float = 46.0
	var grenade_kind: String = "thermal"
	var blast_damage: float = 0.0
	var blast_radius: float = 8.0
	var impact_fuse: bool = false
	var armor_hp_bonus: float = minf(80.0, armor_score * 0.45)
	var hud_chips := PackedStringArray()
	var armor_gadgets := PackedStringArray()
	var weapon_mods := PackedStringArray()
	var machine_tier: int = 0
	var ship_thrust: int = 0
	var ship_firepower: int = 0
	var has_turret_ring: bool = false
	var droid_scan_range: float = 0.0
	var droid_defense: float = 0.0
	var unpowered_count: int = 0
	var installed_cores: Dictionary = {}
	var powered_cores: Dictionary = {}

	for p in core_positions:
		var cid_chk: String = str((bp.voxels[p] as Dictionary)["core"])
		installed_cores[cid_chk] = true

	for p in core_positions:
		var cid: String = str((bp.voxels[p] as Dictionary)["core"])
		var cinfo: Dictionary = VoxelBlueprintData.CORE_CATALOG[cid]
		var needs_power: bool = int(cinfo["draw"]) > 0
		var is_powered: bool = (not needs_power) or (powered_set.has(p) and power_ok)
		if needs_power and not is_powered:
			unpowered_count += 1
			continue
		powered_cores[cid] = true
		match cid:
			"blaster_emitter":
				if weapon_kind != "lightsaber":
					weapon_kind = "blaster"
				dps += 28.0
			"kyber_chamber":
				weapon_kind = "lightsaber"
				dps += 38.0
			"plasma_coil":
				dps += 14.0
				fire_rate += 0.16
			"stun_capacitor":
				if not weapon_mods.has("stun"): weapon_mods.append("stun")
			"overcharge_module":
				if not weapon_mods.has("overcharge"): weapon_mods.append("overcharge")
				dps += 10.0
				crit_bonus += 0.10
			"velocity_accelerator":
				if not weapon_mods.has("hyper_velocity"): weapon_mods.append("hyper_velocity")
				bolt_speed += 48.0
			"optic_scope":
				crit_bonus += 0.18
				bolt_speed += 24.0
			"detonator_core":
				grenade_kind = "thermal"
				blast_damage += 72.0
				blast_radius = maxf(blast_radius, 8.5)
			"ion_emp_cell":
				grenade_kind = "ion_emp"
				blast_damage += 58.0
				blast_radius = maxf(blast_radius, 9.5)
			"cryo_canister":
				grenade_kind = "cryo"
				blast_damage += 50.0
				blast_radius = maxf(blast_radius, 10.0)
			"impact_fuse":
				impact_fuse = true
			"chip_threat_tracker":
				if not hud_chips.has("threat_tracker"): hud_chips.append("threat_tracker")
			"chip_thermal_xray":
				if not hud_chips.has("thermal_xray"): hud_chips.append("thermal_xray")
				if not hud_chips.has("threat_tracker"): hud_chips.append("threat_tracker")
			"chip_minimap":
				if not hud_chips.has("minimap"): hud_chips.append("minimap")
			"chip_weakspot":
				if not hud_chips.has("weakspot"): hud_chips.append("weakspot")
				crit_bonus += 0.25
			"chip_rangefinder":
				if not hud_chips.has("rangefinder"): hud_chips.append("rangefinder")
			"armor_plate_matrix":
				armor_hp_bonus += 25.0
			"gadget_jetpack":
				if not armor_gadgets.has("jetpack"): armor_gadgets.append("jetpack")
			"gadget_grapple":
				if not armor_gadgets.has("grapple"): armor_gadgets.append("grapple")
			"gadget_buckler":
				if not armor_gadgets.has("buckler"): armor_gadgets.append("buckler")
			"gadget_micro_dart":
				if not armor_gadgets.has("micro_dart"): armor_gadgets.append("micro_dart")
			"gadget_bacta":
				if not armor_gadgets.has("bacta"): armor_gadgets.append("bacta")
			"gadget_cloak":
				if not armor_gadgets.has("cloak"): armor_gadgets.append("cloak")
			"gadget_mag_boots":
				if not armor_gadgets.has("mag_boots"): armor_gadgets.append("mag_boots")
			"gadget_sensor_pulse":
				if not armor_gadgets.has("sensor_pulse"): armor_gadgets.append("sensor_pulse")
			"fabricator_nozzle":
				machine_tier += 1
			"alloy_smelter":
				machine_tier += 1
			"sublight_thruster":
				ship_thrust += 100
			"laser_hardpoint":
				ship_firepower += 45
			"turret_ring":
				has_turret_ring = true
			"droid_brain":
				droid_scan_range += 14.0
				droid_defense += 12.0
			"scanner_eye":
				droid_scan_range += 10.0
			"repulsor_drive":
				droid_defense += 4.0

	if unpowered_count > 0:
		warnings.append("%d core(s) not wired to power" % unpowered_count)

	# Category-specific required parts checklist (real engineering design!)
	var checklist: Array[Dictionary] = []
	var has_power_src: bool = not power_sources.is_empty()
	match bp.category:
		"weapon":
			checklist.append({"label": "Grip & trigger", "ok": installed_cores.has("grip_trigger"), "required": true})
			checklist.append({"label": "Power cell", "ok": installed_cores.has("power_cell") or installed_cores.has("reactor_core"), "required": true})
			checklist.append({"label": "Powered emitter / Kyber", "ok": powered_cores.has("blaster_emitter") or powered_cores.has("kyber_chamber"), "required": true})
			checklist.append({"label": "Structure (>= 6 voxels)", "ok": voxel_count >= 6, "required": true})
		"grenade":
			checklist.append({"label": "Power cell", "ok": has_power_src and power_ok, "required": true})
			checklist.append({"label": "Payload core", "ok": powered_cores.has("detonator_core") or powered_cores.has("ion_emp_cell") or powered_cores.has("cryo_canister"), "required": true})
			checklist.append({"label": "Shell (>= 6 voxels)", "ok": voxel_count >= 6, "required": true})
		"helmet":
			checklist.append({"label": "Visor glass", "ok": installed_cores.has("visor_glass"), "required": true})
			checklist.append({"label": "Shell (>= 12 voxels)", "ok": voxel_count >= 12, "required": true})
			checklist.append({"label": "Power for HUD chips", "ok": (power_draw == 0) or (has_power_src and power_ok), "required": true})
		"armor":
			checklist.append({"label": "Plate matrix", "ok": installed_cores.has("armor_plate_matrix"), "required": true})
			checklist.append({"label": "Cuirass (>= 14 voxels)", "ok": voxel_count >= 14, "required": true})
			checklist.append({"label": "Power for gadgets", "ok": (power_draw == 0) or (has_power_src and power_ok), "required": true})
		"device":
			checklist.append({"label": "Power cell", "ok": has_power_src, "required": true})
			checklist.append({"label": "Powered core / screen", "ok": powered_cores.has("holo_screen") or powered_cores.has("voice_transceiver") or powered_cores.has("slicer_processor") or powered_cores.has("ship_beacon"), "required": true})
			checklist.append({"label": "Casing (>= 4 voxels)", "ok": voxel_count >= 4, "required": true})
		"droid":
			checklist.append({"label": "Power cell", "ok": has_power_src and power_ok, "required": true})
			checklist.append({"label": "Droid brain", "ok": powered_cores.has("droid_brain"), "required": true})
			checklist.append({"label": "Repulsor drive", "ok": powered_cores.has("repulsor_drive"), "required": true})
			checklist.append({"label": "Chassis (>= 8 voxels)", "ok": voxel_count >= 8, "required": true})
		"machine":
			checklist.append({"label": "Power / Reactor", "ok": has_power_src and power_ok, "required": true})
			checklist.append({"label": "Fab nozzle", "ok": powered_cores.has("fabricator_nozzle"), "required": true})
			checklist.append({"label": "Gantry strut", "ok": installed_cores.has("gantry_strut"), "required": true})
			checklist.append({"label": "Frame (>= 12 voxels)", "ok": voxel_count >= 12, "required": true})
		"ship":
			checklist.append({"label": "Pilot seat", "ok": installed_cores.has("pilot_seat"), "required": true})
			checklist.append({"label": "Sublight thruster", "ok": powered_cores.has("sublight_thruster"), "required": true})
			checklist.append({"label": "Powered reactor / cell", "ok": has_power_src and power_ok, "required": true})
			checklist.append({"label": "Hull (>= 24 voxels)", "ok": voxel_count >= 24, "required": true})

	var design_valid: bool = true
	for item in checklist:
		if bool(item["required"]) and not bool(item["ok"]):
			design_valid = false
			warnings.append("Missing required part: %s" % str(item["label"]))

	# Engineering quality bonus driven by power headroom, cooling & INT
	var quality_rating: String = "Incomplete"
	var quality_mult: float = 1.0
	if design_valid:
		var headroom: int = power_gen - power_draw
		if int_stat >= 6 and headroom >= 15 and cooling >= 20:
			quality_rating = "Masterwork"
			quality_mult = 1.18
		elif headroom >= 10 or cooling >= 15 or int_stat >= 6:
			quality_rating = "Refined"
			quality_mult = 1.08
		else:
			quality_rating = "Standard"
			quality_mult = 1.0
	dps *= quality_mult
	armor_hp_bonus *= quality_mult

	var com: Vector3 = (com_acc / maxf(0.01, mass_kg)) if voxel_count > 0 else Vector3.ZERO
	return {
		"voxel_count": voxel_count,
		"mass_kg": snappedf(mass_kg, 0.1),
		"center_of_mass": com,
		"power_gen": power_gen,
		"power_draw": power_draw,
		"power_ok": power_ok,
		"cooling": cooling,
		"warnings": warnings,
		"checklist": checklist,
		"design_valid": design_valid,
		"quality_rating": quality_rating,
		"quality_mult": quality_mult,
		"recipe": recipe,
		"weapon_kind": weapon_kind,
		"weapon_mods": weapon_mods,
		"dps": snappedf(dps, 1.0),
		"fire_rate": snappedf(fire_rate, 0.05),
		"crit_bonus": snappedf(crit_bonus, 0.01),
		"bolt_speed": snappedf(bolt_speed, 1.0),
		"grenade_kind": grenade_kind,
		"blast_damage": snappedf(blast_damage * quality_mult, 1.0),
		"blast_radius": snappedf(blast_radius, 0.5),
		"impact_fuse": impact_fuse,
		"armor_hp_bonus": snappedf(armor_hp_bonus, 1.0),
		"hud_chips": hud_chips,
		"armor_gadgets": armor_gadgets,
		"machine_tier": machine_tier,
		"ship_thrust": ship_thrust,
		"ship_firepower": ship_firepower,
		"has_turret_ring": has_turret_ring,
		"droid_scan_range": droid_scan_range,
		"droid_defense": droid_defense,
	}
