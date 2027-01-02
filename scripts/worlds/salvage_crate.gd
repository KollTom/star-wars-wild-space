class_name SalvageCrate
extends StaticBody3D

# World-gathered salvage crate for Mos Vespera & Frontier zones.
# Press E within reach to collect alloys, circuits, credits, and +35 XP. Comes back after respawn_delay, see WorldLoot.

@export var crate_label: String = "Salvage crate"
@export var interact_radius: float = 3.0
@export var respawn_delay: float = WorldLoot.LOOT_SECONDS
@export var loot_credits: int = 15
@export var loot_xp: int = 22
@export var loot_tier: int = 0  # 0 common alloys, 1 rare (beskar/kyber chance)
@export var managed_by_world: bool = false

var _key: String
var _shown: bool = true
var _solid := CollisionShape3D.new()
var _player_near: bool = false
var _mesh: MeshInstance3D
var _beacon: OmniLight3D


func _ready() -> void:
	add_to_group("salvage_crates")
	collision_layer = 1 | (1 << 5)
	collision_mask = 0
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, 0.72, 0.76)
	_solid.shape = bs
	_solid.position = Vector3(0.0, 0.36, 0.0)
	add_child(_solid)

	_mesh = PropModels.make("CrateRare" if loot_tier > 0 else "CrateCommon")
	add_child(_mesh)

	_beacon = OmniLight3D.new()
	_beacon.position = Vector3(0.0, 0.85, 0.0)
	_beacon.light_color = Color(0.96, 0.70, 0.24) if loot_tier == 0 else Color(0.28, 0.84, 1.0)
	_beacon.light_energy = 0.0
	_beacon.visible = false
	_beacon.omni_range = 4.2
	_beacon.distance_fade_enabled = true
	_beacon.distance_fade_begin = 26.0
	_beacon.distance_fade_length = 12.0
	_beacon.shadow_enabled = false
	add_child(_beacon)

	_key = WorldLoot.key_of(self, crate_label)
	var t := Timer.new()
	t.wait_time = 3.0
	t.autostart = true
	t.timeout.connect(_refresh)
	add_child(t)


func _process(_delta: float) -> void:
	if managed_by_world:
		return
	if not is_available():
		if _player_near:
			_player_near = false
			GameEvents.interact_prompt_changed.emit(false, "")
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var near: bool = player.global_position.distance_to(global_position) <= interact_radius
	if near != _player_near:
		_player_near = near
		if near:
			GameEvents.interact_prompt_changed.emit(true, "Loot %s" % crate_label)
		else:
			GameEvents.interact_prompt_changed.emit(false, "")


func _unhandled_input(event: InputEvent) -> void:
	if managed_by_world:
		return
	if is_available() and _player_near and event.is_action_pressed("interact"):
		loot()
		get_viewport().set_input_as_handled()


func is_available() -> bool:
	return WorldLoot.is_ready(self, _key)


func _refresh() -> void:
	if is_available() == _shown:
		return
	_shown = not _shown
	_mesh.visible = _shown
	_solid.set_deferred("disabled", not _shown)  # not the layer: that is switched with the planet


func loot() -> Dictionary:
	if not is_available():
		return {}
	WorldLoot.take(self, _key, Time.get_unix_time_from_system() + respawn_delay)
	_refresh()
	_player_near = false
	GameEvents.interact_prompt_changed.emit(false, "")

	var drop: Dictionary = {
		"durasteel": randi_range(1, 2),
		"circuits": 1,
	}
	if randf() < 0.45:
		drop["tibanna"] = 1
	if (loot_tier > 0 and randf() < 0.35) or randf() < 0.10:
		drop["beskar"] = 1
	if loot_tier > 0 and randf() < 0.20:
		drop["kyber"] = 1

	var parts: PackedStringArray = ["+%d XP" % loot_xp, "+%d cr" % loot_credits]
	for k in drop.keys():
		parts.append("+%d %s" % [int(drop[k]), str(k)])
	GameEvents.toast_message.emit("Salvaged: %s" % ", ".join(parts))

	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("grant_reward"):
		player.call("grant_reward", loot_xp, loot_credits, drop, "salvage")

	return drop
