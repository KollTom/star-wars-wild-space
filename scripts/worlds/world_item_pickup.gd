class_name WorldItemPickup
extends Node3D

# Dropped custom gear pickup for solo & co-op item trading.
# Press E within 2.6m to claim into Inventory.

const CAT_COLORS: Dictionary = {
	"weapon": Color(0.95, 0.66, 0.24),
	"helmet": Color(0.28, 0.84, 1.00),
	"armor": Color(0.92, 0.36, 0.26),
	"device": Color(0.36, 0.90, 0.56),
}

var pickup_id: String = ""
var item_data: Dictionary = {}
var _base_y: float = 0.0
var _clock: float = 0.0
var _crate_mesh: MeshInstance3D
var _label: Label3D


func setup(p_pickup_id: String, p_item_data: Dictionary, world_pos: Vector3) -> void:
	pickup_id = p_pickup_id
	item_data = p_item_data.duplicate(true)
	global_position = world_pos
	_base_y = world_pos.y
	add_to_group("world_pickups")

	var cat: String = str(item_data.get("category", "weapon"))
	var col: Color = CAT_COLORS.get(cat, Color(0.88, 0.61, 0.24))
	var item_name: String = str(item_data.get("name", "Gear"))

	_crate_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 0.34, 0.46)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.darkened(0.35)
	mat.metallic = 0.5
	mat.roughness = 0.38
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.65
	bm.material = mat
	_crate_mesh.mesh = bm
	add_child(_crate_mesh)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.32
	tm.outer_radius = 0.36
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = col
	tm.material = rmat
	ring.mesh = tm
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_crate_mesh.add_child(ring)

	_label = Label3D.new()
	var loan_prefix: String = "[Loaned] " if bool(item_data.get("loaner", false)) else ""
	_label.text = "%s%s [E]" % [loan_prefix, item_name]
	_label.position = Vector3(0.0, 0.58, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 26
	_label.pixel_size = 0.0045
	_label.modulate = col.lightened(0.25)
	_label.outline_size = 6
	add_child(_label)


func _process(delta: float) -> void:
	_clock += delta
	if _crate_mesh != null:
		_crate_mesh.position.y = sin(_clock * 3.0) * 0.07
		_crate_mesh.rotation.y += delta * 1.15
