class_name ImperialHeatSystem
extends Node

# GTA-style 0..5 pip Imperial Heat escalation & decay system.

const MAX_PIPS: int = 5
const DECAY_PER_PIP_SEC: float = 18.0
# Points needed for each pip. A trooper is worth 10: the 1st, 4th, 8th, 14th and 22nd kill raise the heat.
const PIP_POINTS: Array[float] = [10.0, 40.0, 80.0, 140.0, 220.0]
const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")

var heat_pips: int = 0
var heat_points: float = 0.0
var decay_timer: float = 0.0
var spawned_units: Array[Node3D] = []
var spawn_parent: Node3D
var current_planet: String = "kessara"


func add_heat(amount: float, reason: String = "", hero_pos: Vector3 = Vector3.ZERO) -> int:
	var prev_pips: int = heat_pips
	heat_points = clampf(heat_points + amount, 0.0, PIP_POINTS[-1])
	heat_pips = PIP_POINTS.filter(func(need: float) -> bool: return heat_points >= need).size()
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


func tick(delta: float) -> void:
	if heat_pips <= 0:
		return
	# Heat only cools down once the troopers sent after the hero are dead or shaken off
	spawned_units = spawned_units.filter(func(u: Variant) -> bool: return is_instance_valid(u))
	if spawned_units.any(func(u: Node3D) -> bool: return u is FrontierNPC and not (u as FrontierNPC).health_is_gone()):
		decay_timer = DECAY_PER_PIP_SEC
		return
	decay_timer -= delta
	GameEvents.heat_changed.emit(heat_pips, clampf(decay_timer / DECAY_PER_PIP_SEC, 0.0, 1.0))
	if decay_timer <= 0.0:
		heat_pips = maxi(0, heat_pips - 1)
		heat_points = PIP_POINTS[heat_pips - 1] if heat_pips > 0 else 0.0
		decay_timer = DECAY_PER_PIP_SEC if heat_pips > 0 else 0.0
		GameEvents.heat_changed.emit(heat_pips, 1.0 if heat_pips > 0 else 0.0)


# Reinforcements for the pip just reached: a foot patrol at first, whole skiff loads from pip 3 on
func _spawn_escalation_wave(pip: int, hero_pos: Vector3) -> void:
	if spawn_parent == null or not (current_planet in ["kessara", "ignis", "virelia"]):
		return
	if absf(hero_pos.y - _ground_height(hero_pos.x, hero_pos.z)) > 60.0:
		return  # up in space or aboard a capital ship
	if not FightSync.goes_first():
		await get_tree().create_timer(1.0).timeout
	if FightSync.patrol_is_here(hero_pos):
		return
	match pip:
		1:
			_spawn_patrol(2, pip, hero_pos)
		2:
			_spawn_patrol(4, pip, hero_pos)
		3:
			_spawn_skiff(6, pip, hero_pos)
		_:
			_spawn_skiff(5, pip, hero_pos)
			_spawn_skiff(6, pip, hero_pos)


func _spawn_patrol(count: int, pip: int, hero_pos: Vector3) -> void:
	var base: Vector3 = _find_spawn_point(hero_pos, 50.0, 65.0)
	for i in count:
		var u: FrontierNPC = _make_trooper(pip, i)
		spawn_parent.add_child(u)
		var spot: Vector3 = base + Vector3(float(i % 2) * 2.4 - 1.2, 0.0, float(i / 2) * 2.4 - 1.2)
		spot.y = maxf(base.y, _ground_height(spot.x, spot.z)) + 0.3
		u.global_position = spot
		spawned_units.append(u)
		FightSync.share(u, _key())


func _spawn_skiff(count: int, pip: int, hero_pos: Vector3) -> void:
	var landing: Vector3 = _find_spawn_point(hero_pos, 38.0, 48.0)
	var dir := Vector3(hero_pos.x - landing.x, 0.0, hero_pos.z - landing.z).normalized()
	# Comes in at an angle, so it does not fly over the hero's head when it leaves
	dir = dir.rotated(Vector3.UP, 1.2 if randf() < 0.5 else -1.2)
	var squad: Array[FrontierNPC] = []
	for i in count:
		squad.append(_make_trooper(pip, i))
	spawned_units.append_array(squad)
	var skiff := ImperialTroopSkiff.new()
	spawn_parent.add_child(skiff)
	skiff.setup(squad, landing, dir, _ground_height)
	spawned_units.append(skiff)
	for u: Node3D in squad + [skiff]:
		FightSync.share(u, _key())
	GameEvents.toast_message.emit("Imperial troop skiff inbound!")


# Co-op: a patrol belongs to the player it is after
func _key() -> String:
	return FightSync.HUNTER_PREFIX + str(multiplayer.get_unique_id())


# The first soldier of a squad leads it: an officer from pip 2 on, an Inquisitor at pip 5
func _make_trooper(pip: int, place: int) -> FrontierNPC:
	var u := NPC_SCENE.instantiate() as FrontierNPC
	u.role = FrontierNPC.Role.RAIDER_ENEMY
	if pip >= 5 and place == 0:
		u.visual_variant = "inquisitor"
	elif pip >= 2 and place == 0:
		u.visual_variant = "officer"
	elif pip == 1:
		u.visual_variant = "scout_trooper"
	elif pip >= 3 and place % 3 == 1:
		u.visual_variant = "heavy_trooper"
	else:
		u.visual_variant = "magma_trooper" if current_planet == "ignis" else "stormtrooper"
	u.display_name = {"inquisitor": "Elite Inquisitor", "officer": "Imperial Officer", "scout_trooper": "Imperial Scout", "heavy_trooper": "Heavy Trooper", "magma_trooper": "Magma Trooper", "stormtrooper": "Stormtrooper"}[u.visual_variant]
	(u.get_node("HealthComponent") as HealthComponent).max_hp = {"inquisitor": 300.0, "heavy_trooper": 150.0}.get(u.visual_variant, 90.0)
	u.is_imperial = true
	u.hunter = true
	u.planet_id = current_planet
	u.fire_interval = maxf(1.4, 2.9 - float(pip) * 0.25)
	return u


func _ground_height(x: float, z: float) -> float:
	match current_planet:
		"ignis":
			return IgnisTerrainBuilder.sample_height(x, z)
		"virelia":
			return VireliaTerrainBuilder.sample_height(x, z)
	return KessaraTerrainBuilder.sample_height(x, z)


# A spot on open ground (not on a roof, not on a cliff) at that distance from the hero
func _find_spawn_point(hero_pos: Vector3, min_dist: float, max_dist: float) -> Vector3:
	var space := spawn_parent.get_world_3d().direct_space_state
	var p: Vector3 = hero_pos
	for _try in 16:
		var ang: float = randf() * TAU
		p = hero_pos + Vector3(cos(ang), 0.0, sin(ang)) * randf_range(min_dist, max_dist)
		p.y = _ground_height(p.x, p.z)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 5.0, 1))
		if not hit.is_empty() and absf((hit["position"] as Vector3).y - p.y) < 2.2 and (hit["normal"] as Vector3).y > 0.85:
			return hit["position"]
	return p
