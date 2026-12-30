class_name SalvageCrate
extends StaticBody3D

# World-gathered salvage crate for Mos Vespera & Frontier zones.
# Press E within reach to collect alloys, circuits, credits, and +35 XP. Respawns after 45s.

@export var crate_label: String = "Salvage crate"
@export var interact_radius: float = 3.0
@export var respawn_delay: float = 1500.0
@export var loot_credits: int = 15
@export var loot_xp: int = 22
@export var loot_tier: int = 0  # 0 common alloys, 1 rare (beskar/kyber chance)
@export var managed_by_world: bool = false

var _available: bool = true
var _player_near: bool = false
var _mesh: MeshInstance3D
var _beacon: OmniLight3D


func _ready() -> void:
	add_to_group("salvage_crates")
	collision_layer = 1 | (1 << 5)
	collision_mask = 0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.1, 0.72, 0.76)
	col.shape = bs
	col.position = Vector3(0.0, 0.36, 0.0)
	add_child(col)

	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.06, 0.68, 0.72)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.56, 0.38, 0.22) if loot_tier == 0 else Color(0.36, 0.44, 0.50)
	mat.metallic = 0.55 if loot_tier > 0 else 0.28
	mat.roughness = 0.52
	bm.material = mat
	_mesh.mesh = bm
	_mesh.position = Vector3(0.0, 0.34, 0.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)

	var strip := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.76, 0.08, 0.75)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.95, 0.72, 0.24) if loot_tier == 0 else Color(0.30, 0.86, 1.0)
	sm.material = smat
	strip.mesh = sm
	strip.position = Vector3(0.0, 0.24, 0.0)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.add_child(strip)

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


func _process(_delta: float) -> void:
	if managed_by_world:
		return
	if not _available:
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
	if _available and _player_near and event.is_action_pressed("interact"):
		loot()
		get_viewport().set_input_as_handled()


func is_available() -> bool:
	return _available


func loot() -> Dictionary:
	if not _available:
		return {}
	_available = false
	_player_near = false
	if _mesh != null:
		_mesh.visible = false
	if _beacon != null:
		_beacon.light_energy = 0.0
	collision_layer = 0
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

	get_tree().create_timer(respawn_delay).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_respawn())
	return drop


func _respawn() -> void:
	_available = true
	if _mesh != null:
		_mesh.visible = true
	if _beacon != null:
		_beacon.light_energy = 1.1
	collision_layer = 1 | (1 << 5)
