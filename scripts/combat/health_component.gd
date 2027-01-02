class_name HealthComponent
extends Node

signal damaged(amount: int, is_crit: bool, hit_pos: Vector3, source_tag: String)
signal died()
signal healed(amount: float)
signal health_changed(current: float, maximum: float)

@export var max_hp: float = 100.0
var hp: float = 100.0
var damage_mult: float = 1.0
var invulnerable: bool = false
var is_dead: bool = false
var remote: Callable  # co-op: another player's game decides about this one, damage goes there (FightSync)


func _ready() -> void:
	hp = max_hp


func reset() -> void:
	hp = max_hp
	is_dead = false
	health_changed.emit(hp, max_hp)


func take_damage(amount: float, is_crit: bool = false, hit_pos: Vector3 = Vector3.ZERO, source_tag: String = "") -> bool:
	if is_dead or invulnerable or amount <= 0.0:
		return false
	if remote.is_valid():
		remote.call(amount, is_crit, hit_pos, source_tag)
		return true
	var eff: float = amount * maxf(0.0, damage_mult)
	hp = maxf(0.0, hp - eff)
	var dmg_int: int = maxi(1, int(round(eff)))
	damaged.emit(dmg_int, is_crit, hit_pos, source_tag)
	health_changed.emit(hp, max_hp)
	GameEvents.damage_dealt.emit(hit_pos, dmg_int, is_crit, source_tag)
	if hp <= 0.0:
		is_dead = true
		died.emit()
	return true


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	hp = minf(max_hp, hp + amount)
	healed.emit(amount)
	health_changed.emit(hp, max_hp)
