class_name ImperialHeatSystem
extends Node

# GTA-style 0..5 pip Imperial Heat escalation & decay system.

const MAX_PIPS: int = 5
const DECAY_PER_PIP_SEC: float = 18.0
const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")

var heat_pips: int = 0
var heat_points: float = 0.0
var decay_timer: float = 0.0
var spawned_units: Array[Node3D] = []
var spawn_parent: Node3D
var current_planet: String = "kessara"


func add_heat(amount: float, reason: String = "", hero_pos: Vector3 = Vector3.ZERO) -> int:
	var prev_pips: int = heat_pips
	heat_points = clampf(heat_points + amount, 0.0, float(MAX_PIPS * 25))
	heat_pips = clampi(int(ceil(heat_points / 25.0)), 0, MAX_PIPS)
	decay_timer = DECAY_PER_PIP_SEC
	GameEvents.heat_changed.emit(heat_pips, 1.0)
	if heat_pips > prev_pips:
		if reason != "":
			GameEvents.toast_message.emit("Imperial Heat %d/5 — %s" % [heat_pips, reason])
		_spawn_escalation_wave(heat_pips, hero_pos)
	return heat_pips


func clear_heat(method: String = "relay") -> void:
	heat_pips = 0
	heat_points = 0.0
	decay_timer = 0.0
	for u in spawned_units:
		if is_instance_valid(u):
			u.queue_free()
	spawned_units.clear()
	GameEvents.heat_changed.emit(0, 0.0)
	if method != "":
		GameEvents.toast_message.emit("Imperial Heat cleared (%s)" % method)


func tick(delta: float, enemy_has_los: bool = false) -> void:
	if heat_pips <= 0:
		return
	if enemy_has_los:
		decay_timer = DECAY_PER_PIP_SEC
		return
	decay_timer -= delta
	GameEvents.heat_changed.emit(heat_pips, clampf(decay_timer / DECAY_PER_PIP_SEC, 0.0, 1.0))
	if decay_timer <= 0.0:
		heat_pips = maxi(0, heat_pips - 1)
		heat_points = float(heat_pips * 25)
		decay_timer = DECAY_PER_PIP_SEC if heat_pips > 0 else 0.0
		GameEvents.heat_changed.emit(heat_pips, 1.0 if heat_pips > 0 else 0.0)


func _spawn_escalation_wave(pip: int, hero_pos: Vector3) -> void:
	if spawn_parent == null or DisplayServer.get_name().begins_with("headless"):
		return
	var count: int = 1 if pip == 1 else (2 if pip <= 3 else 1)
	var label_name: String = "Imperial Scout"
	if pip == 2:
		label_name = "Stormtrooper"
	elif pip == 3:
		label_name = "Heavy Trooper"
	elif pip >= 5:
		label_name = "Elite Inquisitor"
	for i in count:
		var u := NPC_SCENE.instantiate() as FrontierNPC
		u.role = FrontierNPC.Role.RAIDER_ENEMY
		u.display_name = label_name
		u.is_imperial = true
		u.planet_id = current_planet
		u.fire_interval = maxf(1.2, 2.4 - float(pip) * 0.22)
		var ang: float = randf_range(0.0, TAU)
		u.position = hero_pos + Vector3(cos(ang) * 18.0, 0.2, sin(ang) * 18.0)
		spawn_parent.add_child(u)
		CurvedWorldHelper.apply_recursive(u)
		spawned_units.append(u)
