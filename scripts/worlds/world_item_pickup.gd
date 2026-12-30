class_name WorldItemPickup
extends Node3D

# Dropped custom gear pickup for solo & co-op item trading.
# Renders the actual 3D assembled item model hovering above a subtle glowing halo ring!
# Press E within 2.6m to claim into Inventory (blasters auto-equip into free slots).

const CAT_COLORS: Dictionary = {
	"weapon": Color(0.95, 0.66, 0.24),
	"helmet": Color(0.28, 0.84, 1.00),
	"armor": Color(0.92, 0.36, 0.26),
	"grenade": Color(0.98, 0.42, 0.22),
	"special": Color(0.36, 0.90, 0.56),
	"device": Color(0.36, 0.90, 0.56),
}

var pickup_id: String = ""
var item_data: Dictionary = {}
var _base_y: float = 0.0
var _clock: float = 0.0
var _item_visual: Node3D
var _crate_mesh: MeshInstance3D
var _label: Label3D
var uses_real_model: bool = false


func setup(p_pickup_id: String, p_item_data: Dictionary, world_pos: Vector3) -> void:
	pickup_id = p_pickup_id
	item_data = p_item_data.duplicate(true)
	global_position = world_pos
	_base_y = world_pos.y
	add_to_group("world_pickups")

	var cat: String = str(item_data.get("category", "weapon"))
	var col: Color = CAT_COLORS.get(cat, Color(0.88, 0.61, 0.24))
	var item_name: String = str(item_data.get("name", "Gear"))

	_item_visual = Node3D.new()
	_item_visual.name = "PickupModelRoot"
	add_child(_item_visual)

	var built_real: bool = false
	if item_data.has("modular_loadout") and item_data["modular_loadout"] is Dictionary:
		var ml: Dictionary = item_data["modular_loadout"]
		var mcat: String = str(ml.get("category", cat))
		var tid: String = str(ml.get("template_id", ""))
		var parts: Dictionary = ml.get("parts", {}) if ml.get("parts", {}) is Dictionary else {}
		if tid != "":
			var assembled: Node3D = ModularCatalog.build_assembled_mesh(mcat, tid, parts)
			if assembled != null:
				assembled.name = "AssembledPickupModel"
				var sc: float = 1.25 if mcat == "weapon" else (1.35 if mcat == "grenade" or mcat == "special" else 0.92)
				assembled.scale = Vector3.ONE * sc
				for gi in assembled.find_children("*", "GeometryInstance3D", true, false):
					(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_item_visual.add_child(assembled)
				built_real = true
	elif item_data.has("bp_dict") and item_data["bp_dict"] is Dictionary and not (item_data["bp_dict"] as Dictionary).is_empty():
		var bp := VoxelBlueprintData.from_dict(item_data["bp_dict"])
		var mres: Dictionary = VoxelPlateMesher.build_mesh(bp)
		var mesh: ArrayMesh = mres.get("mesh", null)
		if mesh != null:
			var mi := MeshInstance3D.new()
			mi.name = "VoxelPickupModel"
			mi.mesh = mesh
			mi.scale = Vector3.ONE * 1.1
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_item_visual.add_child(mi)
			built_real = true

	uses_real_model = built_real
	if not built_real:
		_crate_mesh = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.28, 0.42)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col.darkened(0.35)
		mat.metallic = 0.5
		mat.roughness = 0.38
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.4
		bm.material = mat
		_crate_mesh.mesh = bm
		_item_visual.add_child(_crate_mesh)

	# Subtle ground halo ring beneath the hovering real item model
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.30
	tm.outer_radius = 0.35
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = col
	tm.material = rmat
	ring.mesh = tm
	ring.position = Vector3(0.0, -0.22, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

	_label = Label3D.new()
	var loan_prefix: String = "[Loaned] " if bool(item_data.get("loaner", false)) else ""
	_label.text = "%s%s [E]" % [loan_prefix, item_name]
	_label.position = Vector3(0.0, 0.62, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 26
	_label.pixel_size = 0.0045
	_label.modulate = col.lightened(0.25)
	_label.outline_size = 6
	add_child(_label)


func _process(delta: float) -> void:
	_clock += delta
	if _item_visual != null:
		_item_visual.position.y = sin(_clock * 3.0) * 0.07
		_item_visual.rotation.y += delta * 1.15
