class_name VireliaField
extends Node3D
# Grass, ferns, flowers, mushrooms, stones and bushes round the hero, everywhere on Virelia. One draw per kind; the
# shader puts every plant on its fixed spot (virelia_field.gdshader), so nothing here ever moves. Only the cells in front
# of the camera are drawn, the nearest first: what stands behind them is then hidden before it costs anything.

const SECTORS := 12       # lists of cells, one for each direction of view, and a last one all round
const HALF_VIEW := 88.0   # degrees to each side; widest picture, a looking down and half a sector together
const ALL_ROUND := 8.0    # metres round the camera that every list has

# Spacing in metres (a divisor of 1440), plants along 1/1.24 of the circle they fill, and what the shader needs
const KINDS: Dictionary = {
	"grass": [0.40, 104, {"want": Vector4(1.15, -1.2, 0.0, -0.45), "size": Vector2(1.05, 1.85), "ground_tint": 0.85, "sway": 0.10, "steep": 0.8}],
	"tuft": [1.2, 84, {"want": Vector4(0.75, -1.5, 0.0, -0.25), "patches": 0.6, "patch_size": 24.0, "size": Vector2(0.75, 1.40), "ground_tint": 0.55, "sway": 0.07, "steep": 0.7}],
	"sward": [4.5, 40, {"room": 2.4, "want": Vector4(0.95, -2.0, 0.0, -0.55), "patches": 0.55, "patch_size": 36.0, "size": Vector2(0.85, 1.75), "ground_tint": 0.45, "sway": 0.05, "steep": 0.8}],
	"thicket": [4.5, 32, {"room": 2.2, "want": Vector4(0.30, -2.0, 0.0, 0.50), "patches": 0.7, "patch_size": 48.0, "size": Vector2(0.7, 1.6), "sway": 0.03, "steep": 0.9, "gain": Vector3(0.90, 0.96, 0.90)}],
	"fern": [2.0, 38, {"room": 1.6, "want": Vector4(0.10, -1.5, 0.0, 0.85), "patches": 0.75, "patch_size": 36.0, "size": Vector2(0.7, 1.55), "sway": 0.03, "sink": 0.05}],
	"broad": [2.0, 36, {"room": 1.0, "want": Vector4(0.08, -1.5, 0.0, 0.60), "patches": 0.9, "patch_size": 28.8, "size": Vector2(0.6, 1.4), "sway": 0.03, "gain": Vector3(0.86, 0.95, 0.88)}],
	"meadow": [1.6, 48, {"want": Vector4(0.65, -2.0, 0.0, -0.9), "patches": 1.0, "patch_size": 45.0, "size": Vector2(0.8, 1.5), "sway": 0.10, "steep": 0.6}],
	"bells": [1.6, 40, {"want": Vector4(0.15, -2.0, 0.0, 0.40), "patches": 1.0, "patch_size": 60.0, "size": Vector2(0.8, 1.6), "sway": 0.08, "steep": 0.6}],
	"bush": [6.0, 22, {"room": 2.2, "want": Vector4(0.10, -2.0, 0.0, 0.42), "size": Vector2(0.6, 1.5), "sway": 0.02, "steep": 0.6, "sink": 0.12}],
	"sapling": [9.0, 18, {"room": 1.8, "want": Vector4(0.10, -2.5, 0.0, 0.45), "size": Vector2(0.7, 1.6), "sway": 0.02, "steep": 0.6}],
	"shroom": [4.0, 18, {"want": Vector4(0.0, -2.0, 0.0, 0.62), "patches": 0.9, "patch_size": 57.6, "size": Vector2(0.6, 1.5), "sway": 0.0}],
	"stones": [2.4, 24, {"want": Vector4(0.16, 0.10, 0.0, 0.10), "bias": 0.10, "size": Vector2(0.35, 0.85), "sway": 0.0, "steep": 1.4}],
	"twigs": [2.4, 24, {"want": Vector4(0.0, -0.4, 0.0, 0.62), "size": Vector2(0.6, 1.4), "sway": 0.0}],
}

# Sunbeams and mist under the trees: spacing, sheets along one side, shader values
const AIR: Dictionary = {
	"mist": [24.0, 8, {"color": Vector3(0.20, 0.47, 0.41), "strength": 0.50, "share": 0.85, "extent": Vector2(34.0, 11.0)}],
	"beams": [12.0, 11, {"beam": true, "color": Vector3(0.92, 0.88, 0.30), "strength": 0.22, "share": 0.70, "extent": Vector2(3.0, 30.0)}],
}


var _lists: Dictionary = {}  # kind -> one MultiMesh per sector
var _sector := -1


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var ahead := -cam.global_basis.z
	var sector := SECTORS if absf(ahead.y) > 0.42 else posmod(roundi(atan2(ahead.z, ahead.x) / TAU * SECTORS), SECTORS)
	if sector != _sector:
		_sector = sector
		for kind: String in _lists:
			(get_node(kind) as MultiMeshInstance3D).multimesh = _lists[kind][sector]


# Cells round the camera as steps in x and z, the nearest first
static func _cells(reach: float, cell: float) -> PackedVector2Array:
	var n := ceili(reach / cell) + 1
	var keys := PackedInt64Array()
	for z in range(-n, n + 1):
		for x in range(-n, n + 1):
			if Vector2(x, z).length() * cell < reach + cell:
				keys.append((x * x + z * z) * 1000000 + (z + 500) * 1000 + x + 500)
	keys.sort()
	var out := PackedVector2Array()
	for k in keys:
		out.append(Vector2(k % 1000 - 500, k / 1000 % 1000 - 500))
	return out


static func _list(mesh: Mesh, cells: PackedVector2Array, cell: float, sector: int) -> MultiMesh:
	var ahead := Vector2.from_angle(TAU * sector / SECTORS)
	var least := cos(deg_to_rad(HALF_VIEW))
	var buf := PackedFloat32Array()
	var count := 0
	for c in cells:
		if sector < SECTORS and c.length() * cell > ALL_ROUND and c.dot(ahead) < c.length() * least:
			continue
		buf.append_array([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, c.x, c.y, 0.0, 0.0])
		count += 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = buf
	return mm


func _init(flora: Node, heights: PackedFloat32Array) -> void:
	name = "Undergrowth"
	var img := Image.create_from_data(480, 480, false, Image.FORMAT_RF, heights.to_byte_array())
	img.convert(Image.FORMAT_RH)
	var map := ImageTexture.create_from_image(img)
	var thin: float = 0.62 if GameSettings.graphics_preset == "igpu" else 1.0  # "Potato": the plants end nearer
	for kind: String in KINDS:
		var spec: Array = KINDS[kind]
		var side: int = int(spec[1] * thin) / 2 * 2
		var cells := _cells(side * spec[0] * 0.62, spec[0])
		_lists[kind] = range(SECTORS + 1).map(func(i: int) -> MultiMesh: return _list((flora.get_node(kind + "__field") as MeshInstance3D).mesh, cells, spec[0], i))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = kind
		mmi.multimesh = _lists[kind][SECTORS]
		mmi.material_override = VireliaLook.field({"cell": spec[0], "per_side": side}.merged(spec[2]), map, kind in ["grass", "shroom", "stones"])
		mmi.custom_aabb = AABB(Vector3(-4000.0, -100.0, -4000.0), Vector3(8000.0, 300.0, 8000.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mmi)
	var sheet := QuadMesh.new()  # one metre wide and high, standing on its lower edge
	sheet.center_offset = Vector3(0.0, 0.5, 0.0)
	for kind: String in AIR:
		var spec: Array = AIR[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sheet
		mm.instance_count = int(spec[1]) * int(spec[1])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = kind
		mmi.multimesh = mm
		mmi.material_override = VireliaLook.wood_air({"cell": spec[0], "per_side": spec[1]}.merged(spec[2]), map)
		mmi.custom_aabb = AABB(Vector3(-4000.0, -100.0, -4000.0), Vector3(8000.0, 300.0, 8000.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
