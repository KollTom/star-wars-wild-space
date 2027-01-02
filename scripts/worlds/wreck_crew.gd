class_name WreckCrew
extends RefCounted

# The people of one shot down ship (ShipWrecks). Who survived the crash climbs out and defends it, one of them repairs.
# When the repair is done before somebody beats them, they take off and are gone.
# They are normal enemies, so friends in co-op fight them too (FightSync).

const REPAIR_SEC: float = 240.0
const OUT_SEC: float = 3.0  # after the crash they climb out
const PILOT_SIGHT: float = 26.0  # a pilot alone drops the work when someone comes this close
const WORK_PLACE: float = 1.6

var total: int = 1
var people: Array[FrontierNPC] = []
var work: float = 0.0  # seconds of repairs done
var out: bool = false
var _wrecks: ShipWrecks
var _ship: SixDofShip
var _order: int
var _force: float
var _out_t: float = OUT_SEC
var _worker: FrontierNPC
var _spot: Vector3  # where the repairs are done


# force: 0 a soft landing, 1 straight into the ground
func _init(wrecks: ShipWrecks, ship: SixDofShip, order: int, force: float) -> void:
	_wrecks = wrecks
	_ship = ship
	_force = force
	_order = order
	total = randi_range(2, 5) if bool(ship.ship_spec.get("walkable", false)) else 1


static func survivors(aboard: int, force: float) -> int:
	var n: int = 0
	for i in aboard:
		n += int(randf() < lerpf(0.95, 0.3, clampf(force, 0.0, 1.0)))
	return n


func alive() -> Array[FrontierNPC]:
	return people.filter(func(n: Variant) -> bool: return is_instance_valid(n) and not n.health_is_gone())


func left() -> float:
	return maxf(0.0, REPAIR_SEC - work)


func kill_all() -> void:
	for n in alive():
		n.health.take_damage(99999.0, false, n.global_position, "explosion")


func remove() -> void:
	for n: Variant in people:
		if is_instance_valid(n):
			n.queue_free()
	people.clear()


func tick(delta: float) -> void:
	if not out:
		_out_t -= delta
		if _out_t <= 0.0:
			out = true
			_climb_out(survivors(total, _force))
		return
	var here: Array[FrontierNPC] = alive()
	if here.is_empty():
		return
	for n in here:
		if n.net.is_empty():
			FightSync.share(n, "w:%d:%d" % [_wrecks.multiplayer.get_unique_id(), _order], {"crew": true})
	if not here.has(_worker):
		_worker = here[0]
		_worker._home_local = _worker.get_parent_node_3d().to_local(_spot)
	var near: float = _wrecks.nearest_person(_worker.global_position)
	if _worker.brain.is_alerted() or (here.size() == 1 and near < PILOT_SIGHT):
		_worker.waiting = false
		return
	if Vector2(_worker.global_position.x - _spot.x, _worker.global_position.z - _spot.z).length() > WORK_PLACE:
		_worker.waiting = false
		if near > 95.0:
			_worker.global_position = _spot  # enemies far from everyone stand still
		_worker.brain.mode = EnemyBrain.Mode.RETURN_HOME
		return
	_worker.waiting = true
	_worker._face_dir((_ship.global_position - _worker.global_position).slide(Vector3.UP).normalized(), delta)
	work += delta


func _climb_out(count: int) -> void:
	var imperial: bool = str(_ship.ship_spec["id"]).begins_with("tie")
	var turn: float = randf() * TAU
	for i in count:
		var n := FightSync.NPC_SCENE.instantiate() as FrontierNPC
		n.role = FrontierNPC.Role.RAIDER_ENEMY
		n.display_name = "%s %s" % [str(_ship.ship_spec["name"]), "pilot" if i == 0 else "crew"]
		n.visual_variant = "stormtrooper" if imperial else ["raider", "scavenger", "poacher"][(i + total) % 3]
		n.is_imperial = imperial
		n.planet_id = _wrecks.world._current_system_planet
		n.aggro_range = 30.0
		n.respawn_delay = 999999.0
		_wrecks.add_child(n)
		n.global_position = _place(turn + TAU * i / count, 0.9 if i == 0 else 4.0)
		n._home_local = n.position
		WeldTorch.give(n)
		people.append(n)
	if count > 0:
		_worker = people[0]
		_spot = _worker.global_position


# Beside the hull in this direction, on the ground
func _place(ang: float, gap: float) -> Vector3:
	var space := _ship.get_world_3d().direct_space_state
	var mid: Vector3 = _ship.global_position
	var best: Vector3 = mid + Vector3(_ship._footprint.length() + gap, 0.0, 0.0).rotated(Vector3.UP, ang)
	for i in 48:  # all around close to the hull first, then further out: nobody may end up below a wing
		var dir := Vector3.RIGHT.rotated(Vector3.UP, ang + i * TAU / 12.0)
		var from: Vector3 = mid + dir * (_ship._footprint.length() + 8.0)
		var ground: float = _wrecks.world._mission_dir._ground(from.x, from.z)
		from.y = ground + 1.1
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(mid.x, from.y, mid.z), 1))
		if hit.is_empty():
			continue
		var p: Vector3 = (hit["position"] as Vector3) + dir * (gap + (i / 12) * 1.5)
		var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 12.0, p + Vector3.DOWN * 4.0, 1))
		if not down.is_empty() and absf((down["position"] as Vector3).y - ground) < 1.0:
			return (down["position"] as Vector3) + Vector3.UP * 0.1
	best.y = _wrecks.world._mission_dir._ground(best.x, best.z) + 0.1
	return best


# A torch in the hand of everyone of the crew. Whoever works ("waiting") has it lit and the gun put away. FightSync gives it
# to the friends' copies too, which show the same because "waiting" is sent.
class WeldTorch extends Node3D:
	var _npc: FrontierNPC
	var _gun: Node3D
	var _sparks: CPUParticles3D
	var _flash: OmniLight3D
	var _t: float = randf() * 5.0

	static func give(npc: FrontierNPC) -> void:
		var t := WeldTorch.new()
		t._npc = npc
		t._gun = npc.model_root.find_child("HeldWeapon", true, false) as Node3D
		npc.waiting_clip = &"aim_blaster"
		t._build()
		if t._gun != null:
			t.transform = t._gun.transform
			t._gun.get_parent().add_child(t)
		else:
			t.position = Vector3(0.2, 1.3, -0.5)
			npc.add_child(t)

	func _build() -> void:
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.22, 0.23, 0.25)
		steel.metallic = 0.7
		steel.roughness = 0.45
		for part: Array in [[0.026, 0.16, 0.0], [0.011, 0.24, -0.18]]:
			var cm := CylinderMesh.new()
			cm.top_radius = part[0]
			cm.bottom_radius = part[0]
			cm.height = part[1]
			cm.radial_segments = 10
			cm.material = steel
			var mi := MeshInstance3D.new()
			mi.mesh = cm
			mi.rotation.x = PI * 0.5
			mi.position.z = part[2]
			add_child(mi)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.8, 0.4)
		var spark := SphereMesh.new()
		spark.radius = 0.014
		spark.height = 0.028
		spark.radial_segments = 6
		spark.rings = 3
		spark.material = glow
		_sparks = CPUParticles3D.new()
		_sparks.position.z = -0.32
		_sparks.emitting = false
		_sparks.amount = 36
		_sparks.lifetime = 0.5
		_sparks.direction = Vector3(0.0, 0.5, 1.0)
		_sparks.spread = 55.0
		_sparks.initial_velocity_min = 1.2
		_sparks.initial_velocity_max = 3.6
		_sparks.gravity = Vector3(0.0, -7.0, 0.0)
		_sparks.mesh = spark
		add_child(_sparks)
		_flash = OmniLight3D.new()
		_flash.position.z = -0.3
		_flash.light_color = Color(0.65, 0.85, 1.0)
		_flash.omni_range = 4.5
		_flash.shadow_enabled = false
		_flash.visible = false
		add_child(_flash)

	func _process(delta: float) -> void:
		_t += delta
		var on: bool = _npc.waiting and not _npc.health_is_gone()
		visible = on
		if _gun != null:
			_gun.visible = not on
		var weld: bool = on and fmod(_t, 1.7) < 1.2
		_sparks.emitting = weld
		_flash.visible = weld and randf() > 0.25
		_flash.light_energy = randf_range(1.0, 3.0)
