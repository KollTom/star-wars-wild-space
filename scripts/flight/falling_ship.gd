class_name FallingShip
extends Node3D

# A shot down computer-flown ship, only for show: it burns, smokes and tumbles to the ground, or glides to a spot and stays
# there as a wreck. Some blow up on the way. In space it drifts on burning until it blows up. The kill already counted when it
# was hit. In co-op the game where it was shot down decides all this and tells the others (FightSync), so everyone sees the same.

const GLIDE_SPEED: float = 120.0
const EXPLODE_CHANCE: float = 0.3  # of those that leave no wreck: blows up on the way down
const MODELS := "res://assets/models/ships/"
const MAX_SMOKE: int = 4  # more falling at once only burn

var _velocity: Vector3
var _spin: Vector3
var _fuse: float = 0.0
var _wing: Node3D  # torn off, tumbles away on its own
var _wing_velocity: Vector3
var _wrecks: ShipWrecks  # null for a friend's: their wreck comes as one of their ships
var _order: int = 0
var _model_path: String
var _from: Vector3
var _spot: Vector3 = Vector3.INF
var _secs: float = 0.0
var _life: float = 0.0


# by: peer id of the friend who shot it down, 0 = this player. It becomes their wreck.
static func spawn(parent: Node, model_path: String, at: Transform3D, velocity: Vector3, by: int = 0) -> void:
	if parent == null or not ResourceLoader.exists(model_path):
		return
	var wrecks := parent.get_tree().get_first_node_in_group("ship_wrecks") as ShipWrecks
	var spot: Vector3 = wrecks.claim_spot(model_path, at.origin, velocity) if wrecks != null else Vector3.INF
	var fuse: float = randf_range(4.0, 8.0)
	if at.origin.y < ShipDamage.ATMOSPHERE_Y:
		fuse = randf_range(1.2, 3.5) if randf() < EXPLODE_CHANCE else 14.0
	var plan := {
		"v": velocity.limit_length(70.0),
		"spin": Vector3(randf_range(-0.7, 0.7), randf_range(-0.5, 0.5), randf_range(1.2, 2.6) * (1.0 if randf() < 0.5 else -1.0)),
		"fuse": fuse,
		"wing": "TieWing_L" if randf() < 0.5 else "TieWing_R",
		"to": spot - at.origin if spot != Vector3.INF else null,
		"by": by,
	}
	fall(parent, model_path, at, plan, wrecks if spot != Vector3.INF and by == 0 else null)
	FightSync.tell_fall(model_path.trim_prefix(MODELS), at, plan)


static func fall(parent: Node, model_path: String, at: Transform3D, plan: Dictionary, wrecks: ShipWrecks) -> void:
	var f := FallingShip.new()
	f._wrecks = wrecks
	f._order = wrecks.next_order() if wrecks != null else 0
	f._model_path = model_path
	f._velocity = plan["v"]
	f._spin = plan["spin"]
	f._fuse = plan["fuse"]
	var model: Node = (load(model_path) as PackedScene).instantiate()
	f.add_child(model)
	SixDofShip.open_sfoils(model)
	parent.add_child(f)
	f.global_transform = at
	for n in f.find_children("*", "CollisionObject3D", true, false):
		(n as CollisionObject3D).collision_layer = 0
	for n in f.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_to_group("falling_ships")
	if parent.get_tree().get_node_count_in_group("falling_ships") <= MAX_SMOKE:
		VehicleCrashFX.attach_smoke(f, Vector3(0.0, 0.5, 2.0), 1.4)
	VehicleCrashFX.spawn_local_fire_node(f, Vector3(0.0, 0.8, 1.0), 1.2)
	VehicleCrashFX.spawn_impact_vfx(parent, at.origin, "hard")
	if plan["to"] is Vector3:
		f._from = at.origin
		f._spot = at.origin + plan["to"]
		f._secs = maxf((plan["to"] as Vector3).length() / GLIDE_SPEED, 2.5)
		return
	f._wing = f.find_child(plan["wing"], true, false) as Node3D
	if f._wing != null:
		var xf: Transform3D = f._wing.global_transform
		f._wing.top_level = true
		f._wing.global_transform = xf
		f._wing_velocity = f._velocity * 0.7 + at.basis.x.normalized() * (9.0 if str(f._wing.name).ends_with("R") else -9.0)


func _process(delta: float) -> void:
	if _spot != Vector3.INF:
		_glide_to_spot(delta)
		return
	_fuse -= delta
	if _wing != null:
		_wing.global_position += _wing_velocity * delta
		_wing.rotate_object_local(Vector3(0.6, 0.0, 0.8).normalized(), 3.0 * delta)
	if global_position.y < ShipDamage.ATMOSPHERE_Y:
		_velocity.y -= 14.0 * delta
	var next: Vector3 = global_position + _velocity * delta
	rotate_object_local(_spin.normalized(), _spin.length() * delta)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next, 1))
	global_position = next
	if not hit.is_empty() or _fuse <= 0.0:
		_blow_up()


func _glide_to_spot(delta: float) -> void:
	_life += delta
	_secs -= delta
	var last: Vector3 = global_position
	var t: float = clampf(_life / (_life + maxf(_secs, 0.0)), 0.0, 1.0)
	# Starts along the old course and flattens out before the ground
	var p: Vector3 = _from.lerp(_spot, t)
	p.y = lerpf(_from.y, _spot.y, 1.0 - pow(1.0 - t, 1.6))
	global_position = p + _velocity * t * pow(1.0 - t, 3.0) * 2.0
	var dir: Vector3 = global_position - last
	if dir.length() > 0.01 and absf(dir.normalized().y) < 0.99:
		var want := Basis.looking_at(dir).rotated(dir.normalized(), sin(_life * 2.2) * 0.7 * (1.0 - t))
		global_basis = global_basis.orthonormalized().slerp(want, minf(1.0, 4.0 * delta))
	if _secs > 0.0:
		return
	if _wrecks != null:
		if not _wrecks.land(_model_path, _spot, global_rotation.y, _order, force_of(_from, _spot)):
			_blow_up()
		queue_free()
	elif _secs < -0.8:  # until the friend's wreck stands there
		queue_free()


# How hard it comes down: a steep way is a hard crash
static func force_of(from: Vector3, spot: Vector3) -> float:
	return clampf((from.y - spot.y) / maxf(Vector2(from.x - spot.x, from.z - spot.z).length(), 1.0) + randf_range(-0.15, 0.15), 0.0, 1.0)


func _blow_up() -> void:
	AudioDirector.play_sfx("ship_explosion", -3.0, 0.08)
	VehicleCrashFX.spawn_impact_vfx(get_parent(), global_position, "catastrophic")
	VehicleCrashFX.spawn_wreckage_breakup(get_parent(), global_transform, _velocity, Color(0.32, 0.32, 0.34), 0.9)
	queue_free()
