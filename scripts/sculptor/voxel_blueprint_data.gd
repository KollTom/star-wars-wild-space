class_name VoxelBlueprintData
extends RefCounted

# Core data model for the 2D Layer-by-Layer Custom Sculptor & Fabrication Studio.
# Sparse 3D grid of stylized geometric stamps + material swatches + functional cores + conduit wires.
# Includes unlimited undo/redo, JSON serialization, and 6 hand-crafted starter templates.

enum Shape {
	CUBE = 0,
	BEVEL = 1,
	WEDGE = 2,
	CORNER_SLOPE = 3,
	CYLINDER = 4,
	GLASTEEL = 5,
}

const SHAPE_NAMES: PackedStringArray = [
	"Cube",
	"Bevel",
	"Wedge 45°",
	"Corner",
	"Cylinder",
	"Glasteel",
]

const CATEGORY_ORDER: PackedStringArray = [
	"weapon", "grenade", "helmet", "armor", "device", "droid", "machine", "ship",
]

const CATEGORY_SPECS: Dictionary = {
	"weapon":  {"label": "Weapon",  "size": Vector3i(16, 22, 10), "voxel_size": 0.024},
	"grenade": {"label": "Grenade", "size": Vector3i(10, 10, 10), "voxel_size": 0.022},
	"helmet":  {"label": "Helmet",  "size": Vector3i(14, 14, 14), "voxel_size": 0.025},
	"armor":   {"label": "Armor",   "size": Vector3i(16, 18, 10), "voxel_size": 0.032},
	"device":  {"label": "Device",  "size": Vector3i(10, 14, 4),  "voxel_size": 0.020},
	"droid":   {"label": "Droid",   "size": Vector3i(12, 14, 12), "voxel_size": 0.038},
	"machine": {"label": "Machine", "size": Vector3i(18, 18, 14), "voxel_size": 0.095},
	"ship":    {"label": "Ship",    "size": Vector3i(24, 26, 10), "voxel_size": 0.320},
}

# 10 stylized Clone Wars / Original Trilogy "Used Future" materials
const MATERIALS: Array[Dictionary] = [
	{"name": "Weathered Beskar",  "color": Color(0.56, 0.59, 0.63), "metallic": 0.88, "roughness": 0.30, "emissive": false, "transparent": false, "mass": 0.9, "alloy": "beskar",    "armor": 3.5},
	{"name": "Brushed Durasteel", "color": Color(0.42, 0.44, 0.47), "metallic": 0.72, "roughness": 0.40, "emissive": false, "transparent": false, "mass": 0.7, "alloy": "durasteel", "armor": 2.0},
	{"name": "Ochre Hull",        "color": Color(0.76, 0.48, 0.24), "metallic": 0.18, "roughness": 0.68, "emissive": false, "transparent": false, "mass": 0.5, "alloy": "durasteel", "armor": 1.2},
	{"name": "Rebel Crimson",     "color": Color(0.68, 0.22, 0.18), "metallic": 0.16, "roughness": 0.66, "emissive": false, "transparent": false, "mass": 0.5, "alloy": "durasteel", "armor": 1.2},
	{"name": "Cobalt Hull",       "color": Color(0.24, 0.44, 0.66), "metallic": 0.22, "roughness": 0.62, "emissive": false, "transparent": false, "mass": 0.5, "alloy": "durasteel", "armor": 1.3},
	{"name": "Olive Drab",        "color": Color(0.36, 0.42, 0.27), "metallic": 0.14, "roughness": 0.76, "emissive": false, "transparent": false, "mass": 0.5, "alloy": "durasteel", "armor": 1.2},
	{"name": "Ivory Plastoid",    "color": Color(0.84, 0.80, 0.72), "metallic": 0.10, "roughness": 0.48, "emissive": false, "transparent": false, "mass": 0.4, "alloy": "durasteel", "armor": 1.0},
	{"name": "Sandstone",         "color": Color(0.72, 0.55, 0.38), "metallic": 0.00, "roughness": 0.90, "emissive": false, "transparent": false, "mass": 0.6, "alloy": "durasteel", "armor": 0.8},
	{"name": "Worn Leather",      "color": Color(0.26, 0.16, 0.10), "metallic": 0.00, "roughness": 0.84, "emissive": false, "transparent": false, "mass": 0.2, "alloy": "durasteel", "armor": 0.4},
	{"name": "Plasma Trim",       "color": Color(0.24, 0.80, 1.00), "metallic": 0.00, "roughness": 0.18, "emissive": true,  "transparent": false, "mass": 0.2, "alloy": "kyber",     "armor": 0.2},
]

# Functional Core catalog shared & category-filtered
const CORE_CATALOG: Dictionary = {
	"power_cell":          {"label": "Power cell",       "short": "PW", "cats": ["weapon", "helmet", "armor", "device", "droid", "machine", "ship"], "gen": 45,  "draw": 0,  "cool": 0,  "mass": 0.6, "color": Color(0.95, 0.72, 0.24), "cost": {"circuits": 1, "durasteel": 1}},
	"reactor_core":        {"label": "Reactor core",     "short": "RC", "cats": ["machine", "ship"],                                        "gen": 130, "draw": 0,  "cool": 0,  "mass": 3.5, "color": Color(0.32, 0.86, 1.00), "cost": {"circuits": 3, "beskar": 2, "tibanna": 2}},
	"cooling_fin":         {"label": "Cooling fin",      "short": "CF", "cats": ["weapon", "armor", "machine", "ship"],                     "gen": 0,   "draw": 0,  "cool": 25, "mass": 0.4, "color": Color(0.56, 0.76, 0.90), "cost": {"durasteel": 2}},

	"blaster_emitter":     {"label": "Blaster emitter",  "short": "BL", "cats": ["weapon"],                                                 "gen": 0,   "draw": 18, "cool": 0,  "mass": 0.8, "color": Color(0.95, 0.36, 0.24), "cost": {"durasteel": 2, "tibanna": 1, "circuits": 1}},
	"kyber_chamber":       {"label": "Kyber chamber",    "short": "KY", "cats": ["weapon"],                                                 "gen": 0,   "draw": 20, "cool": 0,  "mass": 0.5, "color": Color(0.24, 0.82, 1.00), "cost": {"kyber": 1, "beskar": 1, "circuits": 1}},
	"plasma_coil":         {"label": "Plasma coil",      "short": "PC", "cats": ["weapon"],                                                 "gen": 0,   "draw": 12, "cool": 0,  "mass": 0.4, "color": Color(0.98, 0.58, 0.22), "cost": {"tibanna": 1, "circuits": 1}},
	"optic_scope":         {"label": "Optic scope",      "short": "OP", "cats": ["weapon"],                                                 "gen": 0,   "draw": 4,  "cool": 0,  "mass": 0.3, "color": Color(0.45, 0.92, 0.65), "cost": {"circuits": 1}},
	"stun_capacitor":      {"label": "Stun capacitor",   "short": "ST", "cats": ["weapon"],                                                 "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.3, "color": Color(0.42, 0.78, 1.00), "cost": {"circuits": 2, "tibanna": 1}},
	"velocity_accelerator":{"label": "Velocity rail",    "short": "VA", "cats": ["weapon"],                                                 "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.4, "color": Color(0.32, 0.94, 0.98), "cost": {"circuits": 2, "tibanna": 1}},
	"overcharge_module":   {"label": "Overcharge mod",   "short": "OC", "cats": ["weapon"],                                                 "gen": 0,   "draw": 14, "cool": 0,  "mass": 0.4, "color": Color(1.00, 0.44, 0.24), "cost": {"circuits": 2, "tibanna": 2}},
	"grip_trigger":        {"label": "Grip & trigger",   "short": "GR", "cats": ["weapon"],                                                 "gen": 0,   "draw": 0,  "cool": 0,  "mass": 0.3, "color": Color(0.68, 0.54, 0.40), "cost": {"durasteel": 1}},

	"detonator_core":      {"label": "Detonator core",   "short": "DT", "cats": ["grenade"],                                                "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.4, "color": Color(1.00, 0.38, 0.14), "cost": {"tibanna": 1, "durasteel": 1}},
	"ion_emp_cell":        {"label": "Ion EMP cell",     "short": "IE", "cats": ["grenade"],                                                "gen": 0,   "draw": 12, "cool": 0,  "mass": 0.4, "color": Color(0.24, 0.86, 1.00), "cost": {"circuits": 2}},
	"cryo_canister":       {"label": "Cryo canister",    "short": "CR", "cats": ["grenade"],                                                "gen": 0,   "draw": 8,  "cool": 10, "mass": 0.4, "color": Color(0.60, 0.92, 1.00), "cost": {"tibanna": 1, "circuits": 1}},
	"impact_fuse":         {"label": "Impact fuse",      "short": "IF", "cats": ["grenade"],                                                "gen": 0,   "draw": 4,  "cool": 0,  "mass": 0.1, "color": Color(0.95, 0.72, 0.24), "cost": {"circuits": 1}},

	"visor_glass":         {"label": "Visor glass",      "short": "VG", "cats": ["helmet"],                                                 "gen": 0,   "draw": 0,  "cool": 0,  "mass": 0.2, "color": Color(0.40, 0.82, 0.96), "cost": {"durasteel": 1}},
	"chip_threat_tracker": {"label": "Tactical tracker", "short": "TT", "cats": ["helmet"],                                                 "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.1, "color": Color(0.94, 0.34, 0.26), "cost": {"circuits": 2}},
	"chip_thermal_xray":   {"label": "Thermal X-ray",    "short": "TX", "cats": ["helmet"],                                                 "gen": 0,   "draw": 14, "cool": 0,  "mass": 0.1, "color": Color(0.28, 0.92, 1.00), "cost": {"circuits": 3, "kyber": 1}},
	"chip_minimap":        {"label": "Minimap holo",     "short": "MM", "cats": ["helmet"],                                                 "gen": 0,   "draw": 12, "cool": 0,  "mass": 0.1, "color": Color(0.28, 0.84, 1.00), "cost": {"circuits": 2}},
	"chip_weakspot":       {"label": "Weakspot scan",    "short": "WS", "cats": ["helmet"],                                                 "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.1, "color": Color(0.96, 0.72, 0.22), "cost": {"circuits": 2, "kyber": 1}},
	"chip_rangefinder":    {"label": "Rangefinder",      "short": "RF", "cats": ["helmet"],                                                 "gen": 0,   "draw": 6,  "cool": 0,  "mass": 0.1, "color": Color(0.55, 0.92, 0.62), "cost": {"circuits": 1}},

	"armor_plate_matrix":  {"label": "Plate matrix",     "short": "AP", "cats": ["armor"],                                                  "gen": 0,   "draw": 0,  "cool": 0,  "mass": 1.6, "color": Color(0.72, 0.76, 0.82), "cost": {"beskar": 2, "durasteel": 2}},
	"power_pack":          {"label": "Armor power pack", "short": "PP", "cats": ["armor"],                                                  "gen": 85,  "draw": 0,  "cool": 10, "mass": 1.2, "color": Color(0.96, 0.76, 0.28), "cost": {"circuits": 2, "durasteel": 2}},
	"gadget_jetpack":      {"label": "Jetpack core",     "short": "JP", "cats": ["armor"],                                                  "gen": 0,   "draw": 14, "cool": 0,  "mass": 1.4, "color": Color(0.95, 0.56, 0.20), "cost": {"durasteel": 3, "tibanna": 2}},
	"gadget_grapple":      {"label": "Wrist grapple",    "short": "GH", "cats": ["armor"],                                                  "gen": 0,   "draw": 6,  "cool": 0,  "mass": 0.5, "color": Color(0.82, 0.72, 0.52), "cost": {"durasteel": 2, "circuits": 1}},
	"gadget_buckler":      {"label": "Energy buckler",   "short": "EB", "cats": ["armor"],                                                  "gen": 0,   "draw": 12, "cool": 0,  "mass": 0.4, "color": Color(0.32, 0.78, 1.00), "cost": {"circuits": 2, "beskar": 1}},
	"gadget_micro_dart":   {"label": "Micro-darts",      "short": "MD", "cats": ["armor"],                                                  "gen": 0,   "draw": 8,  "cool": 0,  "mass": 0.4, "color": Color(0.92, 0.36, 0.26), "cost": {"durasteel": 2, "tibanna": 1}},
	"gadget_bacta":        {"label": "Bacta injector",   "short": "BA", "cats": ["armor"],                                                  "gen": 0,   "draw": 8,  "cool": 0,  "mass": 0.4, "color": Color(0.34, 0.90, 0.56), "cost": {"circuits": 2}},
	"gadget_cloak":        {"label": "Thermal cloak",    "short": "TC", "cats": ["armor"],                                                  "gen": 0,   "draw": 16, "cool": 0,  "mass": 0.4, "color": Color(0.68, 0.62, 0.94), "cost": {"circuits": 3, "kyber": 1}},
	"gadget_mag_boots":    {"label": "Mag-boots",        "short": "MB", "cats": ["armor"],                                                  "gen": 0,   "draw": 6,  "cool": 0,  "mass": 0.6, "color": Color(0.58, 0.64, 0.70), "cost": {"durasteel": 2}},
	"gadget_sensor_pulse": {"label": "Sensor pulse",     "short": "SP", "cats": ["armor"],                                                  "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.3, "color": Color(0.28, 0.88, 0.96), "cost": {"circuits": 2}},

	"holo_screen":         {"label": "Holo screen",      "short": "HS", "cats": ["device"],                                                 "gen": 0,   "draw": 8,  "cool": 0,  "mass": 0.2, "color": Color(0.28, 0.84, 1.00), "cost": {"circuits": 2}},
	"voice_transceiver":   {"label": "Transceiver",      "short": "VT", "cats": ["device"],                                                 "gen": 0,   "draw": 6,  "cool": 0,  "mass": 0.1, "color": Color(0.95, 0.72, 0.28), "cost": {"circuits": 1}},
	"slicer_processor":    {"label": "Slicer core",      "short": "SL", "cats": ["device"],                                                 "gen": 0,   "draw": 12, "cool": 0,  "mass": 0.2, "color": Color(0.45, 0.92, 0.58), "cost": {"circuits": 3}},
	"ship_beacon":         {"label": "Ship beacon",      "short": "SB", "cats": ["device"],                                                 "gen": 0,   "draw": 10, "cool": 0,  "mass": 0.2, "color": Color(0.96, 0.52, 0.24), "cost": {"circuits": 2}},

	"droid_brain":         {"label": "Droid brain",      "short": "DB", "cats": ["droid"],                                                  "gen": 0,   "draw": 12, "cool": 0,  "mass": 0.8, "color": Color(0.32, 0.88, 1.00), "cost": {"circuits": 3, "durasteel": 1}},
	"repulsor_drive":      {"label": "Repulsor drive",   "short": "RD", "cats": ["droid"],                                                  "gen": 0,   "draw": 14, "cool": 0,  "mass": 1.0, "color": Color(0.95, 0.68, 0.24), "cost": {"durasteel": 2, "tibanna": 1}},
	"scanner_eye":         {"label": "Scanner eye",      "short": "SE", "cats": ["droid"],                                                  "gen": 0,   "draw": 8,  "cool": 0,  "mass": 0.3, "color": Color(0.45, 0.92, 0.64), "cost": {"circuits": 2}},

	"fabricator_nozzle":   {"label": "Fab nozzle",       "short": "FN", "cats": ["machine"],                                                "gen": 0,   "draw": 28, "cool": 0,  "mass": 2.2, "color": Color(0.96, 0.62, 0.22), "cost": {"durasteel": 4, "circuits": 2}},
	"gantry_strut":        {"label": "Gantry strut",     "short": "GS", "cats": ["machine"],                                                "gen": 0,   "draw": 0,  "cool": 0,  "mass": 1.8, "color": Color(0.62, 0.66, 0.72), "cost": {"durasteel": 3}},
	"alloy_smelter":       {"label": "Alloy smelter",    "short": "AS", "cats": ["machine"],                                                "gen": 0,   "draw": 34, "cool": 0,  "mass": 4.0, "color": Color(0.95, 0.34, 0.18), "cost": {"beskar": 2, "durasteel": 4, "tibanna": 2}},

	"pilot_seat":          {"label": "Pilot seat",       "short": "PS", "cats": ["ship"],                                                   "gen": 0,   "draw": 8,  "cool": 0,  "mass": 2.0, "color": Color(0.68, 0.50, 0.34), "cost": {"durasteel": 3}},
	"sublight_thruster":   {"label": "Thruster",         "short": "TH", "cats": ["ship"],                                                   "gen": 0,   "draw": 22, "cool": 0,  "mass": 2.8, "color": Color(0.32, 0.80, 1.00), "cost": {"durasteel": 4, "tibanna": 3}},
	"laser_hardpoint":     {"label": "Laser cannon",     "short": "LC", "cats": ["ship"],                                                   "gen": 0,   "draw": 18, "cool": 0,  "mass": 1.8, "color": Color(0.95, 0.32, 0.24), "cost": {"durasteel": 3, "circuits": 2}},
	"turret_ring":         {"label": "Turret ring",      "short": "TR", "cats": ["ship"],                                                   "gen": 0,   "draw": 16, "cool": 0,  "mass": 2.4, "color": Color(0.95, 0.72, 0.28), "cost": {"durasteel": 3, "circuits": 2}},
	"shield_generator":    {"label": "Shield gen",       "short": "SG", "cats": ["ship"],                                                   "gen": 0,   "draw": 28, "cool": 0,  "mass": 2.5, "color": Color(0.28, 0.88, 1.00), "cost": {"circuits": 4, "beskar": 2}},
	"sfoil_actuator":      {"label": "S-Foil hinge",     "short": "SF", "cats": ["ship"],                                                   "gen": 0,   "draw": 10, "cool": 0,  "mass": 1.5, "color": Color(0.86, 0.68, 0.32), "cost": {"durasteel": 3, "circuits": 1}},
	"hyperdrive_core":     {"label": "Hyperdrive",       "short": "HD", "cats": ["ship"],                                                   "gen": 0,   "draw": 40, "cool": 0,  "mass": 4.2, "color": Color(0.45, 0.90, 1.00), "cost": {"beskar": 3, "kyber": 2, "circuits": 4}},
}

var blueprint_id: String = ""
var name: String = "Untitled blueprint"
var category: String = "weapon"
var grid_size: Vector3i = Vector3i(16, 22, 10)
var voxel_size: float = 0.024
var voxels: Dictionary = {}  # Vector3i -> {shape: int, mat: int, rot: int, core: String}
var wires: Array[Dictionary] = []  # {from: Vector3i, to: Vector3i, kind: String}

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []


func _init(cat: String = "weapon", bp_name: String = "Untitled blueprint") -> void:
	configure_category(cat, true)
	name = bp_name
	blueprint_id = "bp_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)]


func configure_category(cat: String, clear_data: bool = true) -> void:
	var c: String = cat if CATEGORY_SPECS.has(cat) else "weapon"
	category = c
	var spec: Dictionary = CATEGORY_SPECS[c]
	grid_size = spec["size"]
	voxel_size = float(spec["voxel_size"])
	if clear_data:
		voxels.clear()
		wires.clear()
		_undo_stack.clear()
		_redo_stack.clear()


static func get_cores_for_category(cat: String) -> PackedStringArray:
	var out := PackedStringArray()
	for core_id in CORE_CATALOG.keys():
		var info: Dictionary = CORE_CATALOG[core_id]
		var cats: Array = info["cats"]
		if cats.has(cat):
			out.append(str(core_id))
	return out


func in_bounds(pos: Vector3i) -> bool:
	return pos.x >= 0 and pos.x < grid_size.x and pos.y >= 0 and pos.y < grid_size.y and pos.z >= 0 and pos.z < grid_size.z


func push_undo() -> void:
	_undo_stack.append(_snapshot_state())
	if _undo_stack.size() > 64:
		_undo_stack.pop_front()
	_redo_stack.clear()


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_redo_stack.append(_snapshot_state())
	_restore_state(_undo_stack.pop_back())
	return true


func redo() -> bool:
	if _redo_stack.is_empty():
		return false
	_undo_stack.append(_snapshot_state())
	_restore_state(_redo_stack.pop_back())
	return true


func set_voxel(pos: Vector3i, shape: int, mat: int, rot: int = 0, core: String = "", mirror_x: bool = false, record_undo: bool = false) -> void:
	if record_undo:
		push_undo()
	_put_cell(pos, shape, mat, rot, core)
	if mirror_x:
		var mx: int = (grid_size.x - 1) - pos.x
		if mx != pos.x:
			var mrot: int = (4 - (rot % 4)) % 4
			_put_cell(Vector3i(mx, pos.y, pos.z), shape, mat, mrot, core)


func _put_cell(pos: Vector3i, shape: int, mat: int, rot: int, core: String) -> void:
	if not in_bounds(pos):
		return
	var clean_shape: int = clampi(shape, 0, SHAPE_NAMES.size() - 1)
	var clean_mat: int = clampi(mat, 0, MATERIALS.size() - 1)
	var clean_rot: int = posmod(rot, 4)
	var clean_core: String = core if (core == "" or CORE_CATALOG.has(core)) else ""
	voxels[pos] = {"shape": clean_shape, "mat": clean_mat, "rot": clean_rot, "core": clean_core}


func erase_voxel(pos: Vector3i, mirror_x: bool = false, record_undo: bool = false) -> void:
	if record_undo:
		push_undo()
	voxels.erase(pos)
	clear_wires_at(pos)
	if mirror_x:
		var mp := Vector3i((grid_size.x - 1) - pos.x, pos.y, pos.z)
		voxels.erase(mp)
		clear_wires_at(mp)


func box_fill(p0: Vector3i, p1: Vector3i, shape: int, mat: int, rot: int = 0, mirror_x: bool = false) -> void:
	push_undo()
	var x0: int = mini(p0.x, p1.x)
	var x1: int = maxi(p0.x, p1.x)
	var y0: int = mini(p0.y, p1.y)
	var y1: int = maxi(p0.y, p1.y)
	var z0: int = mini(p0.z, p1.z)
	var z1: int = maxi(p0.z, p1.z)
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			for z in range(z0, z1 + 1):
				set_voxel(Vector3i(x, y, z), shape, mat, rot, "", mirror_x, false)


func copy_layer(src_z: int, dst_z: int) -> int:
	if src_z < 0 or src_z >= grid_size.z or dst_z < 0 or dst_z >= grid_size.z or src_z == dst_z:
		return 0
	push_undo()
	var copied: int = 0
	var to_add: Array[Dictionary] = []
	for key in voxels.keys():
		var p: Vector3i = key
		if p.z == src_z:
			var cell: Dictionary = voxels[p]
			to_add.append({"pos": Vector3i(p.x, p.y, dst_z), "cell": cell.duplicate(true)})
	for item in to_add:
		voxels[item["pos"]] = item["cell"]
		copied += 1
	return copied


func clear_layer(layer_z: int) -> void:
	push_undo()
	var to_rm: Array[Vector3i] = []
	for key in voxels.keys():
		var p: Vector3i = key
		if p.z == layer_z:
			to_rm.append(p)
	for p in to_rm:
		voxels.erase(p)
		clear_wires_at(p)


func add_wire(from_pos: Vector3i, to_pos: Vector3i, kind: String = "power", record_undo: bool = false) -> void:
	if from_pos == to_pos or not in_bounds(from_pos) or not in_bounds(to_pos):
		return
	for w in wires:
		var wf: Vector3i = w["from"]
		var wt: Vector3i = w["to"]
		if (wf == from_pos and wt == to_pos) or (wf == to_pos and wt == from_pos):
			return
	if record_undo:
		push_undo()
	wires.append({"from": from_pos, "to": to_pos, "kind": kind})


func clear_wires_at(pos: Vector3i) -> void:
	for i in range(wires.size() - 1, -1, -1):
		var w: Dictionary = wires[i]
		if w["from"] == pos or w["to"] == pos:
			wires.remove_at(i)


func _snapshot_state() -> Dictionary:
	return {
		"voxels": voxels.duplicate(true),
		"wires": wires.duplicate(true),
	}


func _restore_state(snap: Dictionary) -> void:
	voxels = (snap["voxels"] as Dictionary).duplicate(true)
	wires.clear()
	for w in (snap["wires"] as Array):
		wires.append((w as Dictionary).duplicate(true))


func to_dict() -> Dictionary:
	var vlist: Array = []
	for key in voxels.keys():
		var p: Vector3i = key
		var c: Dictionary = voxels[p]
		vlist.append([p.x, p.y, p.z, int(c["shape"]), int(c["mat"]), int(c["rot"]), str(c["core"])])
	var wlist: Array = []
	for w in wires:
		var f: Vector3i = w["from"]
		var t: Vector3i = w["to"]
		wlist.append([f.x, f.y, f.z, t.x, t.y, t.z, str(w["kind"])])
	return {
		"version": 1,
		"blueprint_id": blueprint_id,
		"name": name,
		"category": category,
		"grid_size": [grid_size.x, grid_size.y, grid_size.z],
		"voxel_size": voxel_size,
		"voxels": vlist,
		"wires": wlist,
	}


static func from_dict(d: Dictionary) -> VoxelBlueprintData:
	var cat: String = str(d.get("category", "weapon"))
	var bp := VoxelBlueprintData.new(cat, str(d.get("name", "Untitled")))
	bp.blueprint_id = str(d.get("blueprint_id", bp.blueprint_id))
	if d.has("grid_size") and d["grid_size"] is Array and (d["grid_size"] as Array).size() == 3:
		var gs: Array = d["grid_size"]
		bp.grid_size = Vector3i(int(gs[0]), int(gs[1]), int(gs[2]))
	bp.voxel_size = float(d.get("voxel_size", bp.voxel_size))
	bp.voxels.clear()
	bp.wires.clear()
	for entry in (d.get("voxels", []) as Array):
		if entry is Array and (entry as Array).size() >= 6:
			var a: Array = entry
			var core: String = str(a[6]) if a.size() >= 7 else ""
			bp._put_cell(Vector3i(int(a[0]), int(a[1]), int(a[2])), int(a[3]), int(a[4]), int(a[5]), core)
	for entry in (d.get("wires", []) as Array):
		if entry is Array and (entry as Array).size() >= 6:
			var a: Array = entry
			var kind: String = str(a[6]) if a.size() >= 7 else "power"
			bp.wires.append({"from": Vector3i(int(a[0]), int(a[1]), int(a[2])), "to": Vector3i(int(a[3]), int(a[4]), int(a[5])), "kind": kind})
	return bp


# =========================================================================
# 6 Hand-Crafted Starter Templates (so players can tinker immediately!)
# =========================================================================
static func get_template_ids() -> Array[Dictionary]:
	return [
		{"id": "frontier_pistol",   "label": "Frontier Sidearm (Weapon · L1)"},
		{"id": "thermal_detonator", "label": "Thermal Detonator (Grenade · L1)"},
		{"id": "beskar_carbine",    "label": "Kessara Beskar Carbine (Weapon)"},
		{"id": "crossguard_saber",  "label": "Exile Crossguard Hilt (Weapon)"},
		{"id": "tracker_helmet",    "label": "Frontier Tracker Helmet (Helmet)"},
		{"id": "exo_armor",         "label": "Mandalorian Exo-Rig (Armor)"},
		{"id": "bd_companion",      "label": "BD-7 Companion Droid (Droid)"},
		{"id": "beskar_fabricator", "label": "Heavy Beskar Fabricator (Machine)"},
		{"id": "viper_fighter",     "label": "Viper Interceptor Hull (Ship)"},
	]


static func create_template(template_id: String) -> VoxelBlueprintData:
	match template_id:
		"thermal_detonator":
			var bp := VoxelBlueprintData.new("grenade", "Thermal Detonator")
			for x in range(3, 7):
				for y in range(3, 7):
					for z in range(3, 7):
						if Vector3(x - 4.5, y - 4.5, z - 4.5).length() <= 2.2:
							bp.set_voxel(Vector3i(x, y, z), Shape.BEVEL, 1)
			bp.set_voxel(Vector3i(4, 4, 4), Shape.CUBE, 2, 0, "power_cell")
			bp.set_voxel(Vector3i(5, 4, 4), Shape.CUBE, 3, 0, "detonator_core")
			bp.set_voxel(Vector3i(4, 6, 4), Shape.CUBE, 9, 0, "impact_fuse")
			bp.add_wire(Vector3i(4, 4, 4), Vector3i(5, 4, 4), "power")
			bp.add_wire(Vector3i(4, 4, 4), Vector3i(4, 6, 4), "signal")
			return bp

		"frontier_pistol":
			var bp := VoxelBlueprintData.new("weapon", "Frontier Sidearm")
			bp.set_voxel(Vector3i(7, 4, 3), Shape.CUBE, 8)
			bp.set_voxel(Vector3i(7, 5, 3), Shape.CUBE, 8)
			bp.set_voxel(Vector3i(7, 6, 3), Shape.CUBE, 8, 0, "grip_trigger")
			bp.set_voxel(Vector3i(7, 7, 4), Shape.CUBE, 1, 0, "power_cell")
			bp.set_voxel(Vector3i(7, 8, 4), Shape.BEVEL, 2)
			bp.set_voxel(Vector3i(7, 9, 4), Shape.CUBE, 1)
			bp.set_voxel(Vector3i(7, 10, 4), Shape.CUBE, 1)
			bp.set_voxel(Vector3i(7, 11, 4), Shape.CUBE, 1)
			bp.set_voxel(Vector3i(7, 12, 4), Shape.CUBE, 1, 0, "blaster_emitter")
			bp.set_voxel(Vector3i(7, 8, 5), Shape.BEVEL, 2)
			bp.set_voxel(Vector3i(7, 10, 5), Shape.CUBE, 1)
			bp.add_wire(Vector3i(7, 7, 4), Vector3i(7, 12, 4), "power")
			bp.add_wire(Vector3i(7, 6, 3), Vector3i(7, 7, 4), "signal")
			return bp
		"bd_companion":
			var bp := VoxelBlueprintData.new("droid", "BD-7 Companion")
			bp.set_voxel(Vector3i(5, 6, 5), Shape.CUBE, 6, 0, "power_cell", true)
			bp.set_voxel(Vector3i(5, 7, 5), Shape.CUBE, 6, 0, "repulsor_drive", true)
			bp.set_voxel(Vector3i(5, 8, 5), Shape.BEVEL, 2, 0, "", true)
			bp.set_voxel(Vector3i(5, 9, 5), Shape.CUBE, 6, 0, "droid_brain", true)
			bp.set_voxel(Vector3i(5, 9, 6), Shape.BEVEL, 2, 0, "", true)
			bp.set_voxel(Vector3i(4, 9, 6), Shape.CUBE, 9, 0, "scanner_eye")
			bp.set_voxel(Vector3i(5, 5, 5), Shape.CYLINDER, 1, 0, "", true)
			bp.add_wire(Vector3i(5, 6, 5), Vector3i(5, 7, 5), "power")
			bp.add_wire(Vector3i(5, 6, 5), Vector3i(5, 9, 5), "power")
			bp.add_wire(Vector3i(5, 9, 5), Vector3i(4, 9, 6), "signal")
			return bp

		"crossguard_saber":
			var bp := VoxelBlueprintData.new("weapon", "Exile Crossguard Hilt")
			# Cylindrical hilt core running up Y (4..15)
			for y in range(4, 15):
				var mat_i: int = 8 if y < 9 else (0 if y % 2 == 0 else 1)
				bp.set_voxel(Vector3i(7, y, 4), Shape.CYLINDER, mat_i, 0, "", true)
			# Crossguard emitter wings
			bp.set_voxel(Vector3i(5, 14, 4), Shape.CUBE, 2, 0, "plasma_coil", true)
			bp.set_voxel(Vector3i(6, 14, 4), Shape.BEVEL, 0, 0, "", true)
			bp.set_voxel(Vector3i(7, 14, 4), Shape.CUBE, 0, 0, "kyber_chamber", true)
			bp.set_voxel(Vector3i(7, 15, 4), Shape.CYLINDER, 0, 0, "", true)
			bp.set_voxel(Vector3i(7, 6, 4), Shape.CUBE, 2, 0, "power_cell", true)
			bp.set_voxel(Vector3i(7, 8, 4), Shape.CUBE, 8, 0, "grip_trigger", true)
			bp.set_voxel(Vector3i(7, 12, 4), Shape.CUBE, 9, 0, "cooling_fin", true)
			bp.add_wire(Vector3i(7, 6, 4), Vector3i(7, 14, 4), "power")
			bp.add_wire(Vector3i(7, 14, 4), Vector3i(5, 14, 4), "power")
			return bp

		"tracker_helmet":
			var bp := VoxelBlueprintData.new("helmet", "Frontier Tracker Helmet")
			# Sculpted Beskar dome with iconic T-visor cutout on front (+Y side, y = 10..11)
			for z in range(2, 12):
				var rx: int = 4 if z < 10 else 3
				var ry: int = 4 if z < 10 else 3
				for x in range(7 - rx, 7 + rx):
					for y in range(7 - ry, 7 + ry):
						var is_edge: bool = (x == 7 - rx or x == 6 + rx or y == 7 - ry or y == 6 + ry or z == 11)
						if not is_edge:
							continue
						# Hollow bottom neck
						if z == 2 and x > 4 and x < 9 and y > 4 and y < 9:
							continue
						# Iconic front T-visor slot
						if y == 6 + ry and z in [6, 7] and x >= 5 and x <= 8:
							bp.set_voxel(Vector3i(x, y, z), Shape.GLASTEEL, 9, 0, "visor_glass")
						elif y == 6 + ry and z in [4, 5] and x in [6, 7]:
							bp.set_voxel(Vector3i(x, y, z), Shape.GLASTEEL, 9, 0, "visor_glass")
						else:
							var mat_id: int = 2 if z == 8 and (x == 7 - rx or x == 6 + rx) else 0
							bp.set_voxel(Vector3i(x, y, z), Shape.BEVEL if z >= 10 else Shape.CUBE, mat_id)
			# Power cell + ALL 4 HUD CHIPS wired cleanly!
			bp.set_voxel(Vector3i(7, 3, 7), Shape.CUBE, 1, 0, "power_cell")
			bp.set_voxel(Vector3i(5, 4, 8), Shape.CUBE, 9, 0, "chip_threat_tracker")
			bp.set_voxel(Vector3i(8, 4, 8), Shape.CUBE, 9, 0, "chip_minimap")
			bp.set_voxel(Vector3i(5, 4, 6), Shape.CUBE, 9, 0, "chip_weakspot")
			bp.set_voxel(Vector3i(8, 4, 6), Shape.CUBE, 9, 0, "chip_rangefinder")
			bp.add_wire(Vector3i(7, 3, 7), Vector3i(5, 4, 8), "power")
			bp.add_wire(Vector3i(7, 3, 7), Vector3i(8, 4, 8), "power")
			bp.add_wire(Vector3i(7, 3, 7), Vector3i(5, 4, 6), "power")
			bp.add_wire(Vector3i(7, 3, 7), Vector3i(8, 4, 6), "power")
			return bp

		"exo_armor":
			var bp := VoxelBlueprintData.new("armor", "Mandalorian Exo-Rig")
			# Chest cuirass (front z=6..7) & jetpack frame (back z=2..3)
			for x in range(4, 12):
				for y in range(5, 14):
					var is_shoulder: bool = (y >= 12 and (x == 4 or x == 11))
					var mat_i: int = 2 if y == 10 else (0 if not is_shoulder else 3)
					bp.set_voxel(Vector3i(x, y, 6), Shape.BEVEL if y == 13 else Shape.CUBE, mat_i)
					bp.set_voxel(Vector3i(x, y, 3), Shape.CUBE, 1)
			# Side pauldrons & belt
			for x in range(4, 12):
				bp.set_voxel(Vector3i(x, 5, 4), Shape.CUBE, 8)
				bp.set_voxel(Vector3i(x, 5, 5), Shape.CUBE, 8)
			# Power pack + 6 live gadgets wired!
			bp.set_voxel(Vector3i(7, 10, 2), Shape.CUBE, 0, 0, "power_pack")
			bp.set_voxel(Vector3i(6, 12, 2), Shape.CYLINDER, 2, 0, "gadget_jetpack")
			bp.set_voxel(Vector3i(9, 12, 2), Shape.CYLINDER, 2, 0, "gadget_jetpack")
			bp.set_voxel(Vector3i(7, 9, 7), Shape.CUBE, 9, 0, "armor_plate_matrix")
			bp.set_voxel(Vector3i(5, 11, 7), Shape.CUBE, 9, 0, "gadget_buckler")
			bp.set_voxel(Vector3i(10, 11, 7), Shape.CUBE, 9, 0, "gadget_sensor_pulse")
			bp.set_voxel(Vector3i(5, 7, 7), Shape.CUBE, 5, 0, "gadget_bacta")
			bp.set_voxel(Vector3i(10, 7, 7), Shape.CUBE, 4, 0, "gadget_cloak")
			bp.add_wire(Vector3i(7, 10, 2), Vector3i(6, 12, 2), "power")
			bp.add_wire(Vector3i(7, 10, 2), Vector3i(9, 12, 2), "power")
			bp.add_wire(Vector3i(7, 10, 2), Vector3i(5, 11, 7), "power")
			bp.add_wire(Vector3i(7, 10, 2), Vector3i(10, 11, 7), "power")
			bp.add_wire(Vector3i(7, 10, 2), Vector3i(5, 7, 7), "power")
			bp.add_wire(Vector3i(7, 10, 2), Vector3i(10, 7, 7), "power")
			return bp

		"beskar_fabricator":
			var bp := VoxelBlueprintData.new("machine", "Heavy Beskar Fabricator")
			# Base deck & 4 gantry pillars
			for x in range(3, 15):
				for y in range(3, 15):
					bp.set_voxel(Vector3i(x, y, 1), Shape.CUBE, 1)
			for z in range(2, 10):
				bp.set_voxel(Vector3i(3, 3, z), Shape.CYLINDER, 0)
				bp.set_voxel(Vector3i(14, 3, z), Shape.CYLINDER, 0)
				bp.set_voxel(Vector3i(3, 14, z), Shape.CYLINDER, 0)
				bp.set_voxel(Vector3i(14, 14, z), Shape.CYLINDER, 0)
			for x in range(3, 15):
				bp.set_voxel(Vector3i(x, 8, 10), Shape.CUBE, 2, 0, "gantry_strut" if x == 8 else "")
			bp.set_voxel(Vector3i(6, 8, 9), Shape.CUBE, 9, 0, "fabricator_nozzle")
			bp.set_voxel(Vector3i(11, 8, 9), Shape.CUBE, 9, 0, "fabricator_nozzle")
			bp.set_voxel(Vector3i(8, 12, 2), Shape.CUBE, 3, 0, "alloy_smelter")
			bp.set_voxel(Vector3i(5, 12, 2), Shape.CUBE, 9, 0, "reactor_core")
			bp.add_wire(Vector3i(5, 12, 2), Vector3i(8, 12, 2), "power")
			bp.add_wire(Vector3i(5, 12, 2), Vector3i(6, 8, 9), "power")
			bp.add_wire(Vector3i(5, 12, 2), Vector3i(11, 8, 9), "power")
			return bp

		"viper_fighter":
			var bp := VoxelBlueprintData.new("ship", "Viper Interceptor Hull")
			# Sleek Clone Wars dart fuselage + swept twin S-foil wings
			for y in range(4, 22):
				var half_w: int = 2 if y > 16 else (3 if y > 8 else 4)
				for x in range(12 - half_w, 12 + half_w):
					var mat_i: int = 6 if abs(x - 12) >= 1 else 4
					bp.set_voxel(Vector3i(x, y, 4), Shape.BEVEL if y > 18 else Shape.CUBE, mat_i)
			# Swept outer wings
			for y in range(6, 13):
				for wx in [3, 4, 5, 6, 7]:
					bp.set_voxel(Vector3i(wx, y, 4), Shape.WEDGE if wx == 3 else Shape.CUBE, 3 if y == 7 else 6, 0, "", true)
			# Cockpit canopy glasteel
			for y in range(12, 16):
				bp.set_voxel(Vector3i(11, y, 5), Shape.GLASTEEL, 9, 0, "", true)
			bp.set_voxel(Vector3i(11, 13, 4), Shape.CUBE, 8, 0, "pilot_seat")
			bp.set_voxel(Vector3i(11, 8, 4), Shape.CUBE, 9, 0, "reactor_core")
			bp.set_voxel(Vector3i(9, 4, 4), Shape.CYLINDER, 9, 0, "sublight_thruster", true)
			bp.set_voxel(Vector3i(4, 13, 4), Shape.CYLINDER, 1, 0, "laser_hardpoint", true)
			bp.set_voxel(Vector3i(7, 9, 4), Shape.CUBE, 2, 0, "sfoil_actuator", true)
			bp.set_voxel(Vector3i(11, 10, 5), Shape.CUBE, 4, 0, "shield_generator")
			bp.add_wire(Vector3i(11, 8, 4), Vector3i(9, 4, 4), "power")
			bp.add_wire(Vector3i(11, 8, 4), Vector3i(4, 13, 4), "power")
			bp.add_wire(Vector3i(11, 8, 4), Vector3i(11, 10, 5), "power")
			return bp

		_:  # "beskar_carbine"
			var bp := VoxelBlueprintData.new("weapon", "Kessara Beskar Carbine")
			# Grip & stock
			for y in range(3, 7):
				bp.set_voxel(Vector3i(7, y, 3), Shape.CUBE, 8, 0, "grip_trigger" if y == 6 else "")
			# Main Beskar receiver
			for y in range(7, 15):
				bp.set_voxel(Vector3i(7, y, 4), Shape.CUBE, 0)
				bp.set_voxel(Vector3i(8, y, 4), Shape.CUBE, 0)
				bp.set_voxel(Vector3i(7, y, 5), Shape.BEVEL, 2 if y == 10 else 1)
				bp.set_voxel(Vector3i(8, y, 5), Shape.BEVEL, 2 if y == 10 else 1)
			# Ribbed barrel extending up Y
			for y in range(15, 20):
				bp.set_voxel(Vector3i(7, y, 5), Shape.CYLINDER, 1)
			# Optic scope on top rail
			bp.set_voxel(Vector3i(7, 10, 6), Shape.CYLINDER, 1, 0, "optic_scope")
			bp.set_voxel(Vector3i(7, 12, 6), Shape.GLASTEEL, 9)
			# Functional cores + conduit wiring!
			bp.set_voxel(Vector3i(7, 8, 4), Shape.CUBE, 2, 0, "power_cell")
			bp.set_voxel(Vector3i(7, 13, 4), Shape.CUBE, 9, 0, "plasma_coil")
			bp.set_voxel(Vector3i(7, 19, 5), Shape.CYLINDER, 9, 0, "blaster_emitter")
			bp.set_voxel(Vector3i(8, 12, 4), Shape.CUBE, 1, 0, "cooling_fin")
			bp.add_wire(Vector3i(7, 8, 4), Vector3i(7, 13, 4), "power")
			bp.add_wire(Vector3i(7, 13, 4), Vector3i(7, 19, 5), "power")
			bp.add_wire(Vector3i(7, 8, 4), Vector3i(7, 10, 6), "signal")
			return bp
