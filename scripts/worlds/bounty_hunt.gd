class_name BountyHunt
extends Node3D

# Puts the taken bounties into the world: spawns a wanted target and its guards when the hero comes near and tells
# MissionManager when it goes down. Progress, pay, beam, markers and the objective panel are those of every mission
# (MissionDirector asks target_for and panel_line here). Rules live in BountySystem.

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")
const COL_BOUNTY := Color(1.0, 0.36, 0.26)
const SPAWN_DIST: float = 150.0
const DESPAWN_DIST: float = 260.0  # leaving this far, or being defeated, starts the fight over
const TICK_SEC: float = 0.2
# By danger 1, 2, 3
const GUARD_GUNS: Array = [["pistol"], ["carbine", "scatter"], ["carbine", "scatter", "rifle", "carbine"]]
const GUARD_HP: Array[float] = [90.0, 140.0, 190.0]
const TIES_AT_ONCE: Array[int] = [2, 2, 3]
const TIE_SPAWN_DIST: float = 650.0
const LANDS_AGAIN_SEC: float = 240.0  # a target that fled to space is back at the old place after this, hurt and without a ship

var world: Node3D  # mos_vespera.gd

var _npc: FrontierNPC
var _squad: Array[FrontierNPC] = []
var _spawned_id: String = ""
var _tick_t: float = 0.0
var _getaway: BountyGetaway
var _chased: AIStarfighter  # the ship a target fled in
var _chased_id: String = ""
var _ties: Array[AIStarfighter] = []
var _tag: Label3D


func _hero() -> HeroController:
	return world._hero


# Called every frame with where the hero, speeder or ship is
func tick(delta: float, observer: Vector3, in_orbit: bool) -> void:
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t = TICK_SEC
	var hero: HeroController = _hero()
	if hero == null or hero.stats == null:
		return
	var taken: Array[Dictionary] = BountySystem.active_missions(hero.stats)
	_tick_space(taken, in_orbit)
	# Losing starts the fight over
	var lost: bool = hero.is_downed and not HolonetNet.is_online_coop()
	var m: Dictionary = {} if in_orbit or lost else _closest(taken, observer)
	if _spawned_id != "" and str(m.get("bounty", "")) != _spawned_id:
		_clear_squad()
	if m.is_empty():
		return
	if _npc == null and _dist(target_for(m)["pos"], observer) < SPAWN_DIST:
		_spawn_squad(BountySystem.get_target(str(m["bounty"])))
	elif _npc != null and _dist(_npc.global_position, observer) > DESPAWN_DIST:
		_clear_squad()
	_update_tag()


# The target on this planet the hero is at. One that is already there stays until the hero leaves it behind.
func _closest(taken: Array[Dictionary], observer: Vector3) -> Dictionary:
	var best: Dictionary = {}
	for m in taken:
		if str(m["planet"]) != world._current_system_planet or m.has("fled_at"):
			continue
		if str(m["bounty"]) == _spawned_id:
			return m
		if best.is_empty() or _dist(target_for(m)["pos"], observer) < _dist(target_for(best)["pos"], observer):
			best = m
	return best


func _dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# Where beam and markers of this mission point to, see MissionDirector.target_for
func target_for(m: Dictionary) -> Dictionary:
	var target: Dictionary = BountySystem.get_target(str(m["bounty"]))
	if target.has("ties") or m.has("fled_at"):
		return {}
	var out_there: bool = _spawned_id == str(m["bounty"]) and _npc != null
	var pos: Vector3 = _npc.global_position if out_there else place_position(target)
	# Close by, the name over their head is enough
	return {"planet": str(target["planet"]), "pos": pos, "group": out_there and _dist(pos, _observer()) < 40.0}


func _observer() -> Vector3:
	return world._mission_dir._observer()


# The mission was restarted: a fresh target at the old place
func restart(mission_id: String) -> void:
	if mission_id == BountySystem.mission_id(_spawned_id):
		_clear_squad()
	var m: Dictionary = MissionManager.find_active(_hero().stats, mission_id)
	m.erase("fled_at")
	m.erase("hurt")


# Where a ground target hides on the planet the hero is on. Follows the planet's wrap-around.
func place_position(target: Dictionary) -> Vector3:
	var region: Node3D = _region_node(target)
	var xz: Vector2 = BountySystem.region_of(target)["pos"]
	if region != null:
		xz = Vector2(region.global_position.x, region.global_position.z)
	xz += target.get("offset", Vector2.ZERO)
	return Vector3(xz.x, world._heat_sys._ground_height(xz.x, xz.y), xz.y)


# Kills in a bounty fight do not bring the regular Imperial patrols on top
func owns_fight(pos: Vector3) -> bool:
	return _npc != null and Vector2(_npc.global_position.x - pos.x, _npc.global_position.z - pos.z).length() < 160.0


# For the objective panel: {"step", "info"}, or {} while there is nothing to say. Like other missions, one that is not
# tracked shows only when the hero walks into it.
func panel_line() -> Dictionary:
	var st: HeroStats = _hero().stats
	var tracked: Dictionary = MissionManager.find_active(st, MissionManager.tracked_id(st))
	var m: Dictionary = tracked
	if not m.has("bounty") or (_npc != null and str(m["bounty"]) != _spawned_id):
		m = MissionManager.find_active(st, BountySystem.mission_id(_spawned_id))
	if m.is_empty():
		return {}
	var step: Dictionary = m["steps"][0]
	var target: Dictionary = BountySystem.get_target(str(m["bounty"]))
	if target.has("ties"):
		return {"step": step, "info": ""} if world._in_orbit_view else {}
	if m.has("fled_at"):
		if world._in_orbit_view:
			return {"step": step, "info": "Shoot down the escape ship"}
		var left: int = maxi(0, ceili(LANDS_AGAIN_SEC - (Time.get_unix_time_from_system() - float(m["fled_at"]))))
		return {"step": step, "info": "Escaped to space! Follow in a ship, or wait: back on the ground in %d:%02d" % [left / 60, left % 60]}
	if _npc == null:
		return {}
	var dist: float = _dist(_npc.global_position, _observer())
	if dist > (220.0 if m == tracked else 60.0):
		return {}
	return {"step": step, "info": _hint(dist)}


func _hint(dist: float) -> String:
	if _getaway != null and _getaway.is_leaving():
		if _getaway.is_ship:
			return "The ship is starting! Wreck it. %d" % ceili(_getaway.start_left())
		return "Escaping on a speeder! Shoot it or follow the marker  ·  %d m" % roundi(dist)
	if dist > 60.0:
		return ("Follow to the new hideout  ·  %d m" if _getaway != null and _getaway.state == BountyGetaway.State.DONE else "%d m") % roundi(dist)
	var brain := _npc.brain as BountyBrain
	return brain.hint if brain.is_alerted() else ""


func _region_node(target: Dictionary) -> Node3D:
	return _planet_group().find_child("Region_" + str(target["region"]), true, false) as Node3D


func _planet_group() -> Node3D:
	return world._heat_sys.spawn_parent


func _spawn_squad(target: Dictionary) -> void:
	_spawned_id = str(target["id"])
	var region: Node3D = _region_node(target)
	var parent: Node3D = region if region != null else _planet_group()
	var spot: Vector3 = _open_spot(place_position(target))
	_npc = FightSync.take(_key("target"), parent) as FrontierNPC  # a friend with the same bounty is already here
	var joined: bool = _npc != null
	if not joined:
		_npc = make_npc(target, str(target["name"]), float(target["hp"]), str(target["gun"]))
		_npc.aggro_range = 32.0
		parent.add_child(_npc)
		_npc.global_position = spot
		_npc.scale = Vector3.ONE * float(target["scale"])
		_npc._home_local = _npc.position
		_npc.brain = BountyBrain.new(_npc, int(target["danger"]), str(target["gun"]), str(target["trick"]))
		var info := {"brain": [int(target["danger"]), str(target["gun"]), str(target["trick"])]}
		if target.has("skin"):
			info["skin"] = target["skin"]
		FightSync.share(_npc, _key("target"), info)
	var brain := _npc.brain as BountyBrain
	_npc.health.died.connect(_on_target_died, CONNECT_ONE_SHOT)
	_npc.health.health_changed.connect(func(_hp: float, _max: float) -> void: _update_tag())
	_tag = Label3D.new()
	_tag.position = Vector3(0.0, 2.35, 0.0)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.font_size = 40
	_tag.outline_size = 12
	_tag.pixel_size = 0.0055
	_tag.modulate = COL_BOUNTY
	_npc.add_child(_tag)
	_update_tag()
	if joined:
		_join_getaway(parent, brain)
	elif bool(_mission(str(target["id"])).get("hurt", false)):
		_npc.health.take_damage(_npc.health.max_hp * 0.5)
	elif target.has("escape"):
		_park_getaway(target, parent, spot, brain)
	while joined:
		var guard := FightSync.take(_key("guard"), parent) as FrontierNPC
		if guard == null:
			break
		_squad.append(guard)
	if not joined:
		_spawn_guards(target, parent, spot, int(target["guards"]))
	brain.guards = _squad.duplicate()
	brain.called_guards.connect(func(count: int) -> void:
		var away: Vector3 = _npc.global_position - _hero().global_position
		away.y = 0.0
		for guard in _spawn_guards(target, parent, _open_spot(_npc.global_position + away.normalized() * 18.0), count):
			guard.brain.alert(_hero().global_position))


func _park_getaway(target: Dictionary, parent: Node3D, spot: Vector3, brain: BountyBrain) -> void:
	var ship: bool = str(target["escape"]).begins_with("res://")
	_getaway = BountyGetaway.new()
	_getaway.name = "BountyGetaway"
	parent.add_child(_getaway)
	_getaway.setup(str(target["escape"]), world._heat_sys._ground_height)
	# Where nothing stands in the way, because the target runs there in a straight line, and a speeder has somewhere to go
	var turn: float = randf() * TAU
	for i in 24:
		var aside: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, turn + float(i) * TAU / 12.0) * ((40.0 if ship else 26.0) - (12.0 if i > 11 else 0.0))
		_getaway.global_position = _open_spot(spot + aside, 5.5 if ship else 1.8)
		var side: Vector3 = spot.direction_to(_getaway.global_position).cross(Vector3.UP) * 0.6
		if [side, -side, Vector3.UP * 0.7].all(func(off: Vector3) -> bool:
			off += Vector3.UP * 0.5
			var way := PhysicsRayQueryParameters3D.create(spot + off, _getaway.global_position + off, 1)
			return get_world_3d().direct_space_state.intersect_ray(way).is_empty()) and (ship or _getaway.has_way_out()):
			break
	_getaway.rotation.y = randf() * TAU
	FightSync.share(_getaway, _key("getaway"), {"model": str(target["escape"])})
	_use_getaway(brain)


func _join_getaway(_parent: Node3D, brain: BountyBrain) -> void:
	_getaway = FightSync.take(_key("getaway"), _parent) as BountyGetaway
	if _getaway != null:
		_use_getaway(brain)


# Co-op: what an enemy of this bounty belongs to, the same for every friend who hunts the same target
func _key(what: String, id: String = "") -> String:
	return "b:%s:%s" % [id if id != "" else _spawned_id, what]


func _mission(target_id: String) -> Dictionary:
	return MissionManager.find_active(_hero().stats, BountySystem.mission_id(target_id))


func _use_getaway(brain: BountyBrain) -> void:
	brain.getaway = _getaway
	var who: String = _npc.display_name
	_getaway.wrecked.connect(func() -> void:
		GameEvents.toast_message.emit("No more escape for %s!" % who))
	_getaway.arrived.connect(func() -> void:
		brain.alert(_hero().global_position)
		GameEvents.toast_message.emit("%s has stopped. Follow the marker." % who))
	_getaway.took_off.connect(func() -> void:
		_mission(_spawned_id)["fled_at"] = Time.get_unix_time_from_system()
		_hero().commit_hero_progress()
		GameEvents.toast_message.emit("%s escaped to space!" % who)
		_clear_squad())


func _spawn_guards(target: Dictionary, parent: Node3D, spot: Vector3, count: int) -> Array[FrontierNPC]:
	var added: Array[FrontierNPC] = []
	var danger: int = int(target["danger"])
	for i in count:
		var gun: String = GUARD_GUNS[danger - 1][i % GUARD_GUNS[danger - 1].size()]
		var guard: FrontierNPC = make_npc(target, "%s's Guard" % str(target["name"]), GUARD_HP[danger - 1], gun)
		parent.add_child(guard)
		guard.brain = BountyBrain.new(guard, danger, gun)
		var ang: float = TAU * float(i) / float(count) + 0.6
		var at: Vector3 = spot + Vector3(cos(ang), 0.0, sin(ang)) * 4.5
		at.y = maxf(spot.y, world._heat_sys._ground_height(at.x, at.z) + 0.3)
		guard.global_position = at
		guard._home_local = guard.position
		FightSync.share(guard, _key("guard"), {"brain": [danger, gun, ""]})
		_squad.append(guard)
		added.append(guard)
	return added


static func make_npc(target: Dictionary, display_name: String, hp: float, gun: String) -> FrontierNPC:
	var n := NPC_SCENE.instantiate() as FrontierNPC
	n.role = FrontierNPC.Role.RAIDER_ENEMY
	n.display_name = display_name
	var is_target: bool = display_name == str(target["name"])
	n.visual_variant = str(target["variant"] if is_target else target["guard"])
	if is_target:
		n.outfit_tint = target["tint"]
	n.planet_id = str(target["planet"])
	n.is_imperial = bool(target.get("imperial", false))
	n.weapon = BountyBrain.GUNS[gun]
	n.fire_interval = float(n.weapon["interval"])
	n.respawn_delay = 999999.0
	(n.get_node("HealthComponent") as HealthComponent).max_hp = hp
	if target.has("skin") and is_target:
		n.ready.connect(func() -> void: _tint_skin(n, target["skin"]))
	return n


static func _tint_skin(npc: FrontierNPC, col: Color) -> void:
	for node in npc.model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.resource_name.ends_with("Skin"):
				var own := mat.duplicate() as BaseMaterial3D
				own.albedo_color = col
				mi.set_surface_override_material(i, own)


# Open ground near a place: not on a roof, inside a wall or on a slope
func _open_spot(center: Vector3, room_radius: float = 1.4) -> Vector3:
	var space := get_world_3d().direct_space_state
	for i in 24:
		var ang: float = float(i) * 2.4
		var p: Vector3 = center + Vector3(cos(ang), 0.0, sin(ang)) * (12.0 + float(i) * 0.7)
		p.y = world._heat_sys._ground_height(p.x, p.z)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 5.0, 1))
		if hit.is_empty() or absf((hit["position"] as Vector3).y - p.y) > 1.2 or (hit["normal"] as Vector3).y < 0.85:
			continue
		var room := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = room_radius
		room.shape = ball
		room.transform.origin = (hit["position"] as Vector3) + Vector3.UP * (room_radius + 0.6)
		room.collision_mask = 1
		if space.intersect_shape(room, 1).is_empty():
			return (hit["position"] as Vector3) + Vector3.UP * 0.3
	return center + Vector3.UP * 0.5


func _clear_squad(delay: float = 0.0) -> void:
	var leaving: Array[FrontierNPC] = _squad.duplicate()
	if _npc != null:
		leaving.append(_npc)
	if _getaway != null:
		_getaway.queue_free()
		_getaway = null
	_npc = null
	_tag = null
	_squad.clear()
	_spawned_id = ""
	for n in leaving:
		if not is_instance_valid(n):
			continue
		if delay > 0.0:
			get_tree().create_timer(delay).timeout.connect(n.queue_free)
		else:
			n.queue_free()


func _update_tag() -> void:
	if _tag == null or _npc == null:
		return
	var left: int = ceili(_npc.health.hp / _npc.health.max_hp * 10.0)
	_tag.text = "WANTED: %s\n%s" % [_npc.display_name, "■".repeat(left) + "□".repeat(10 - left)]
	_tag.visible = left > 0 and not (_npc.brain as BountyBrain).cloaked


func _on_target_died() -> void:
	var id: String = _spawned_id
	_clear_squad(8.0)  # time for the body to fall; the guards leave with it
	_caught(id)


func _caught(id: String) -> void:
	world._mission_mgr.record_event(_hero().stats, "objective", {"objective": "bounty", "mission_id": BountySystem.mission_id(id)}, _hero())


# What happens up there belongs to one bounty at a time, the tracked one first. Who escaped lands again in any case.
func _tick_space(taken: Array[Dictionary], in_orbit: bool) -> void:
	var now: Dictionary = {}
	for m in taken:
		if now.is_empty() and (m.has("fled_at") or BountySystem.get_target(str(m["bounty"])).has("ties")):
			now = m
	var ship: SixDofShip = world._controlled_ship
	var flying: bool = in_orbit and world._player_mode != "foot" and is_instance_valid(ship)
	_tick_ties(now if flying else {}, ship)
	_tick_chase(now if flying else {}, ship)
	for m in taken:
		if m.has("fled_at") and not (flying and m == now) and absf(Time.get_unix_time_from_system() - float(m["fled_at"])) > LANDS_AGAIN_SEC:
			m.erase("fled_at")
			m["hurt"] = true
			_hero().commit_hero_progress()
			GameEvents.toast_message.emit("%s has landed again, still hurt." % str(BountySystem.get_target(str(m["bounty"]))["name"]))


# After an escape: shoot the ship down in space, or wait until it lands again
func _tick_chase(m: Dictionary, ship: SixDofShip) -> void:
	var id: String = str(m["bounty"]) if m.has("fled_at") else ""
	if _chased != null and _chased_id != id:
		world._orbit_ties.erase(_chased)
		_chased.queue_free()
		_chased = null
	if id == "":
		return
	if _chased == null:
		_chased_id = id
		var target: Dictionary = BountySystem.get_target(id)
		_chased = FightSync.take(_key("ship", id), world) as AIStarfighter
		if _chased != null:
			world._orbit_ties.append(_chased)
		else:
			_chased = _make_fighter(ship, true)
			_chased.model_path = str(target["escape"])
			_chased.ship_label = "%s's ship" % str(target["name"])
			_chased.max_hull = 320.0
			_launch(_chased, ship)
			FightSync.share(_chased, _key("ship", id))
		_chased.destroyed.connect(func(_s: AIStarfighter) -> void:
			_chased = null
			_caught(id))
	_chased.patrol_center = ship.global_position
	_chased.set_target(ship, world)


func _make_fighter(ship: Node3D, ace: bool) -> AIStarfighter:
	var t := AIStarfighter.new()
	t.name = "BountyFighter"
	t.aggressive = true
	t.ace = ace
	t.max_hull = 130.0 if ace else 95.0
	t.fire_interval = 1.6 if ace else 2.0
	t.patrol_center = ship.global_position
	return t


func _launch(t: AIStarfighter, ship: Node3D) -> void:
	world.add_child(t)
	world._orbit_ties.append(t)  # moves along when the space sector recenters
	var dir: Vector3 = (-ship.global_basis.z).rotated(Vector3.UP, randf_range(-0.7, 0.7))
	t.global_position = ship.global_position + dir * TIE_SPAWN_DIST + Vector3.UP * randf_range(-60.0, 90.0)
	t.look_at(ship.global_position)


# A space bounty brings its own fighters: they come at the ship a few at a time until the count is reached
func _tick_ties(m: Dictionary, ship: SixDofShip) -> void:
	_ties.assign(_ties.filter(func(t: Variant) -> bool: return is_instance_valid(t) and not t.is_dead))
	var target: Dictionary = BountySystem.get_target(str(m.get("bounty", "")))
	if not target.has("ties"):
		for t in _ties:
			world._orbit_ties.erase(t)
			t.queue_free()
		_ties.clear()
		return
	var danger: int = int(target["danger"])
	var key: String = _key("tie", str(target["id"]))
	var left: int = int(target["ties"]) - int(m["steps"][0].get("progress", 0))
	while _ties.size() < mini(left, TIES_AT_ONCE[danger - 1]):
		var t := FightSync.take(key, world) as AIStarfighter
		if t != null:
			world._orbit_ties.append(t)
		else:
			t = _make_fighter(ship, danger >= 3)
			_launch(t, ship)
			FightSync.share(t, key)
		_ties.append(t)
	for t in _ties:
		t.patrol_center = ship.global_position  # they never give up the chase
		t.set_target(ship, world)
