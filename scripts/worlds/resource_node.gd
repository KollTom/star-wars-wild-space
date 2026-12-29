class_name ResourceNode
extends StaticBody3D

# Harvestable world resource vein (Durasteel, Circuits, Tibanna, Beskar, Kyber).
# Harvest with [E] or weapon/lightsaber strikes. Respawns after 60s.

const NODE_STYLES: Dictionary = {
	"durasteel": {"label": "Durasteel vein",   "color": Color(0.56, 0.60, 0.66), "amt_min": 2, "amt_max": 4, "xp": 30},
	"circuits":  {"label": "Salvaged relay",   "color": Color(0.38, 0.86, 0.56), "amt_min": 2, "amt_max": 3, "xp": 32},
	"tibanna":   {"label": "Tibanna canister", "color": Color(0.95, 0.52, 0.22), "amt_min": 1, "amt_max": 3, "xp": 35},
	"beskar":    {"label": "Beskar ore vein",  "color": Color(0.76, 0.80, 0.86), "amt_min": 1, "amt_max": 2, "xp": 45},
	"kyber":     {"label": "Kyber crystal",    "color": Color(0.28, 0.84, 1.00), "amt_min": 1, "amt_max": 2, "xp": 55},
}

@export var resource_type: String = "durasteel"
@export var respawn_delay: float = 60.0

var health: HealthComponent
var _available: bool = true
var _visual: Node3D
var _beacon: OmniLight3D


func _ready() -> void:
	add_to_group("resource_nodes")
	collision_layer = (1 << 0) | (1 << 3) | (1 << 5)
	collision_mask = 0

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, 1.4, 1.1)
	col.shape = bs
	col.position = Vector3(0.0, 0.7, 0.0)
	add_child(col)

	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = 20.0
	add_child(health)
	health.died.connect(func() -> void: harvest())

	_build_visual()


func _build_visual() -> void:
	if _visual != null:
		_visual.queue_free()
	var st: Dictionary = NODE_STYLES.get(resource_type, NODE_STYLES["durasteel"])
	var col: Color = st["color"]

	_visual = Node3D.new()
	add_child(_visual)

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.62
	bm.height = 0.36
	bm.radial_segments = 6
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.24, 0.22, 0.20)
	bmat.roughness = 0.92
	bm.material = bmat
	base.mesh = bm
	base.position = Vector3(0.0, 0.18, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(base)

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = col
	crystal_mat.metallic = 0.65 if resource_type == "beskar" or resource_type == "durasteel" else 0.15
	crystal_mat.roughness = 0.28
	crystal_mat.emission_enabled = (resource_type == "kyber" or resource_type == "tibanna" or resource_type == "circuits")
	crystal_mat.emission = col
	crystal_mat.emission_energy_multiplier = 2.0

	for off in [
		[Vector3(0.0, 0.72, 0.0), Vector3(0.28, 1.15, 0.28), Vector3(0, 0, 8)],
		[Vector3(-0.24, 0.52, 0.14), Vector3(0.20, 0.72, 0.20), Vector3(-12, 24, -18)],
		[Vector3(0.22, 0.48, -0.16), Vector3(0.18, 0.68, 0.18), Vector3(14, -20, 22)],
	]:
		var shard := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = off[1]
		sm.material = crystal_mat
		shard.mesh = sm
		shard.position = off[0]
		shard.rotation_degrees = off[2]
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual.add_child(shard)

	_beacon = OmniLight3D.new()
	_beacon.position = Vector3(0.0, 1.1, 0.0)
	_beacon.light_color = col
	_beacon.light_energy = 0.0
	_beacon.visible = false
	_beacon.omni_range = 4.6
	_beacon.distance_fade_enabled = true
	_beacon.distance_fade_begin = 26.0
	_beacon.distance_fade_length = 12.0
	_beacon.shadow_enabled = false
	_visual.add_child(_beacon)


func get_prompt_label() -> String:
	var st: Dictionary = NODE_STYLES.get(resource_type, NODE_STYLES["durasteel"])
	return "Harvest %s" % str(st["label"])


func is_available() -> bool:
	return _available


func harvest() -> Dictionary:
	if not _available:
		return {}
	_available = false
	collision_layer = 0
	if _visual != null:
		_visual.visible = false

	var st: Dictionary = NODE_STYLES.get(resource_type, NODE_STYLES["durasteel"])
	var amt: int = randi_range(int(st["amt_min"]), int(st["amt_max"]))
	var drop := {resource_type: amt}
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("grant_reward"):
		player.call("grant_reward", int(st["xp"]), 10, drop, "gather")
	GameEvents.toast_message.emit("Gathered +%d %s · +%d XP" % [amt, resource_type.capitalize(), int(st["xp"])])
	AudioDirector.play_sfx_3d("blaster_impact", global_position, -6.0, 0.08, 18.0)

	get_tree().create_timer(respawn_delay).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_available = true
			collision_layer = (1 << 0) | (1 << 3) | (1 << 5)
			if health != null:
				health.reset()
			if _visual != null:
				_visual.visible = true)
	return drop
