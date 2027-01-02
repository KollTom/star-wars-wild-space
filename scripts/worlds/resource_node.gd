class_name ResourceNode
extends StaticBody3D

# Harvestable world resource vein (Durasteel, Circuits, Tibanna, Beskar, Kyber).
# Harvest with [E] or weapon/lightsaber strikes. Comes back at the next full WorldLoot.ORE_SECONDS.

const NODE_STYLES: Dictionary = {
	"durasteel": {"label": "Durasteel vein",   "color": Color(0.56, 0.60, 0.66), "amt_min": 1, "amt_max": 3, "xp": 18},
	"circuits":  {"label": "Salvaged relay",   "color": Color(0.38, 0.86, 0.56), "amt_min": 1, "amt_max": 2, "xp": 20},
	"tibanna":   {"label": "Tibanna canister", "color": Color(0.95, 0.52, 0.22), "amt_min": 1, "amt_max": 2, "xp": 24},
	"beskar":    {"label": "Beskar ore vein",  "color": Color(0.76, 0.80, 0.86), "amt_min": 1, "amt_max": 1, "xp": 35},
	"kyber":     {"label": "Kyber crystal",    "color": Color(0.28, 0.84, 1.00), "amt_min": 1, "amt_max": 1, "xp": 45},
}

@export var resource_type: String = "durasteel"

static var _shapes: Dictionary = {}  # model -> its convex shape, slow to work out and the same for every ore of a kind

var health: HealthComponent
var _key: String
var _shown: bool = true
var _visual: Node3D
var _solid := CollisionShape3D.new()
var _beacon: OmniLight3D


func _ready() -> void:
	add_to_group("resource_nodes")
	collision_layer = (1 << 0) | (1 << 3) | (1 << 5)
	collision_mask = 0

	add_child(_solid)

	health = HealthComponent.new()
	health.name = "HealthComponent"
	health.max_hp = 20.0
	add_child(health)
	health.died.connect(func() -> void: harvest())

	_build_visual()
	_key = WorldLoot.key_of(self, resource_type)
	var t := Timer.new()
	t.wait_time = 3.0
	t.autostart = true
	t.timeout.connect(_refresh)
	add_child(t)


func _build_visual() -> void:
	if _visual != null:
		_visual.queue_free()
	var st: Dictionary = NODE_STYLES.get(resource_type, NODE_STYLES["durasteel"])
	var col: Color = st["color"]

	_visual = Node3D.new()
	add_child(_visual)

	var model: String = "Ore_" + (resource_type if NODE_STYLES.has(resource_type) else "durasteel")
	var ore := PropModels.make(model)
	_visual.add_child(ore)
	if not _shapes.has(model):
		_shapes[model] = ore.mesh.create_convex_shape(true, true)
	_solid.shape = _shapes[model]
	_solid.transform = ore.transform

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
	return WorldLoot.is_ready(self, _key)


func _refresh() -> void:
	if is_available() == _shown:
		return
	_shown = not _shown
	_visual.visible = _shown
	_solid.set_deferred("disabled", not _shown)  # not the layer: that is switched with the planet
	if _shown:
		health.reset()


func harvest() -> Dictionary:
	if not is_available():
		return {}
	WorldLoot.take(self, _key, (WorldLoot.ore_period() + 1) * WorldLoot.ORE_SECONDS)
	_refresh()

	var st: Dictionary = NODE_STYLES.get(resource_type, NODE_STYLES["durasteel"])
	var amt: int = randi_range(int(st["amt_min"]), int(st["amt_max"]))
	var drop := {resource_type: amt}
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("grant_reward"):
		player.call("grant_reward", int(st["xp"]), 0, drop, "gather")
	GameEvents.toast_message.emit("Gathered +%d %s · +%d XP" % [amt, resource_type.capitalize(), int(st["xp"])])
	AudioDirector.play_sfx_3d("blaster_impact", global_position, -6.0, 0.08, 18.0)
	return drop
