class_name BountyBrain
extends EnemyBrain

# How a wanted target and its guards fight: everything a normal enemy does, plus dodging, a favourite distance for their
# weapon and, for the target, one trick of its own. `hint` tells the player what is going on and how to answer it.

signal called_guards(count: int)

const GUN_DIR := "res://assets/models/weapons/"
# "range" is the distance they like to keep; the rest is read by FrontierNPC
const GUNS: Dictionary = {
	"pistol": {"model": GUN_DIR + "blaster_dl44.glb", "damage": 9.0, "burst": 2, "interval": 1.7, "range": 11.0},
	"twin": {"model": GUN_DIR + "gun_officer.glb", "damage": 7.0, "burst": 4, "gap": 0.13, "interval": 1.7, "spread": 0.03, "range": 12.0},
	"carbine": {"model": GUN_DIR + "blaster_e11s.glb", "damage": 7.0, "burst": 3, "gap": 0.16, "interval": 2.1, "speed": 30.0, "range": 15.0},
	"hunter": {"model": GUN_DIR + "gun_poacher.glb", "damage": 13.0, "burst": 4, "gap": 0.15, "interval": 1.4, "spread": 0.018, "speed": 46.0, "range": 13.0},
	"scatter": {"model": GUN_DIR + "gun_scrap.glb", "damage": 2.8, "burst": 1, "pellets": 5, "windup": 0.6, "interval": 2.3, "spread": 0.07, "range": 6.0},
	"rifle": {"model": GUN_DIR + "blaster_dlt19x.glb", "damage": 30.0, "burst": 1, "windup": 1.3, "interval": 3.6, "spread": 0.006, "speed": 48.0, "range": 23.0},
	"repeater": {"model": GUN_DIR + "gun_repeater.glb", "damage": 5.0, "burst": 9, "gap": 0.13, "windup": 0.8, "interval": 3.4, "spread": 0.05, "speed": 32.0, "range": 14.0},
}
const DODGE_COOLDOWN: Array[float] = [12.0, 9.0, 7.0]  # by danger 1, 2, 3
const DODGE_SPEED: float = 5.0
const DODGE_SEC: float = 0.3
const SHIELD_MULT: float = 0.12
const ARMOR_MULT: float = 0.3
const CLOAK_SEC: float = 4.5
const CHARGE_SPEED: float = 7.5
const FLEE_BELOW: float = 0.4  # part of their health
const FLEE_SPEED: float = 4.2

var hint: String = ""
var guards: Array[FrontierNPC] = []  # the target's own guards that still stand
var cloaked: bool = false
var getaway: BountyGetaway  # set for targets that try to escape

var _trick: String = ""
var _dodge_every: float = 5.5
var _dodge_cd: float = 1.0
var _dodge_t: float = 0.0
var _rush: Vector3 = Vector3.ZERO  # velocity while dodging, charging or running
var _trick_cd: float = 4.0
var _trick_t: float = 0.0
var _wind_t: float = 0.0
var _used: int = 0  # how often a "once at this health" trick has fired
var _healing: bool = false
var _fleeing: bool = false
var _shield: MeshInstance3D
var _laser: MeshInstance3D


func _init(npc: FrontierNPC, danger: int, gun: String, trick: String = "") -> void:
	super(npc)
	_trick = trick
	_dodge_every = DODGE_COOLDOWN[danger - 1] 
	_range = float(GUNS[gun]["range"]) * randf_range(0.9, 1.1)
	npc.poise_sec = 0.5 * float(danger) + (0.6 if trick != "" else 0.0)
	if gun == "rifle":
		_laser = _make_mesh(CylinderMesh.new(), Color(1.0, 0.1, 0.05, 0.5))
		(_laser.mesh as CylinderMesh).top_radius = 0.012
		(_laser.mesh as CylinderMesh).bottom_radius = 0.012
		(_laser.mesh as CylinderMesh).height = 1.0
	if trick == "shield":
		_shield = _make_mesh(SphereMesh.new(), Color(0.35, 0.75, 1.0, 0.22))
		(_shield.mesh as SphereMesh).radius = 1.25
		(_shield.mesh as SphereMesh).height = 2.5
		_shield.position.y = 1.0
	npc.health.died.connect(_clean_up)


func holds_fire() -> bool:
	return cloaked or _fleeing or _healing or _dodge_t > 0.0 or _trick_t > 0.0


func on_hit(target_pos: Vector3) -> void:
	super(target_pos)
	if cloaked:
		_uncloak()
	if _healing:
		_healing = false
		_cover_t = 0.0


func update(delta: float, target: Node3D) -> Vector3:
	var wanted: Vector3 = super(delta, target)
	_dodge_cd -= delta
	_dodge_t -= delta
	_trick_cd -= delta
	_update_laser(target)
	if _trick == "shield":
		_hold_shield()
	if not is_alerted():
		if cloaked:
			_uncloak()
		return wanted
	if _dodge_t > 0.0:
		return _rush
	if _trick != "" and sees_target and _dodge_cd <= 0.0 and _trick_t <= 0.0 and _wind_t <= 0.0 and _is_threatened(target as HeroController):
		_dodge(target)
	if getaway != null and getaway.is_usable() and (_fleeing or _npc.health.hp < _npc.health.max_hp * FLEE_BELOW):
		return _flee(delta, target)
	_fleeing = false
	var special: Vector3 = _do_trick(delta, target) if _trick != "" else Vector3.INF
	return wanted if special == Vector3.INF else special


# The hero swings close by, or has just fired straight at us
func _is_threatened(hero: HeroController) -> bool:
	if hero == null:
		return false
	var to_us: Vector3 = _npc.global_position - hero.global_position
	if hero._attack_timer > 0.0 and to_us.length() < 4.5:
		return true
	return hero._blaster_cooldown > 0.0 and hero.weapon_mode == HeroController.WeaponMode.BLASTER \
			and _flat(-hero.global_basis.z).normalized().dot(_flat(to_us).normalized()) > 0.97


func _dodge(target: Node3D) -> void:
	_dodge_cd = _dodge_every * randf_range(0.8, 1.3)
	var away: Vector3 = _flat(_npc.global_position - target.global_position).normalized()
	var side: Vector3 = away.rotated(Vector3.UP, PI * 0.5) * (1.0 if randf() < 0.5 else -1.0)
	for dir: Vector3 in [(side + away * 0.4).normalized(), (away * 0.4 - side).normalized(), away]:
		if _heading_clear(dir):
			_rush = dir * DODGE_SPEED
			_dodge_t = DODGE_SEC
			AudioDirector.play_sfx_3d("dodge_roll", _npc.global_position, -6.0, 0.1)
			return


# Medium and hard targets break off and run for their speeder or ship
func _flee(delta: float, target: Node3D) -> Vector3:
	if not _fleeing:
		_fleeing = true
		_trick_t = 0.0
		if cloaked:
			_uncloak()
		_npc.health.damage_mult = 1.0
	hint = "Running for the %s! Stop them or shoot it." % ("ship" if getaway.is_ship else "speeder")
	var to: Vector3 = _flat(getaway.global_position - _npc.global_position)
	if to.length() < getaway.reach:
		_fleeing = false
		getaway.board(_npc, target.global_position)
		return Vector3.ZERO
	return _steer(to.normalized() * FLEE_SPEED, delta)


# The velocity a trick wants, or INF to fight on normally
func _do_trick(delta: float, target: Node3D) -> Vector3:
	var part: float = _npc.health.hp / _npc.health.max_hp
	match _trick:
		"drink":
			return _drink(delta, target, part)
		"run":
			return _run(delta, target, part)
		"charge":
			return _charge(delta, target)
		"reinforce":
			if _used == 0 and part < 0.55:
				_call_more(2, "Reinforcements are coming! Deal with the guards.")
		"grenades":
			_throw_grenades(target)
		"sniper":
			return _keep_away(delta, target)
		"armor":
			_wear_armor(part)
		"cloak":
			return _stalk(delta, target)
	return Vector3.INF


# Drog Vash runs for cover and drinks himself healthy until somebody hits him
func _drink(delta: float, target: Node3D, part: float) -> Vector3:
	if _used < 2 and part < (0.5 if _used == 0 else 0.25):
		_used += 1
		_healing = true
		_trick_t = 6.0
		if not _find_cover(target):
			_cover_pos = _npc.global_position + _flat(_npc.global_position - target.global_position).normalized() * 9.0
		mode = Mode.TAKE_COVER
		_cover_t = 6.0
	_trick_t = _trick_t - delta if _healing else 0.0
	if _healing and _trick_t <= 0.0:
		_healing = false
	hint = "He is drinking himself healthy! Hit him to stop it." if _healing else ""
	if _healing and _trick_t < 4.8:
		_npc.health.heal(_npc.health.max_hp * 0.06 * delta)
	return Vector3.INF


# Sela Korr makes a break for it when hurt
func _run(delta: float, target: Node3D, part: float) -> Vector3:
	if _used < 2 and part < (0.65 if _used == 0 else 0.3):
		_used += 1
		_start_run(target, 3.2)
	return _keep_running(delta, "She is making a run for it! Stay on her.")


# Nyx Orla shoots from far away and slips off when somebody gets close
func _keep_away(delta: float, target: Node3D) -> Vector3:
	if _used < 3 and _trick_cd <= 0.0 and _trick_t <= 0.0 and _npc.global_position.distance_to(target.global_position) < 11.0:
		_used += 1
		_trick_cd = 14.0
		_start_run(target, 2.4)
	var move: Vector3 = _keep_running(delta, "She is slipping away! Close the distance again.")
	if move == Vector3.INF:
		hint = "Sniper! When the red line is on you, move or block."
	return move


func _start_run(target: Node3D, seconds: float) -> void:
	var away: Vector3 = _flat(_npc.global_position - target.global_position).normalized()
	var home: Vector3 = _flat(_npc.home_position() - _npc.global_position)
	if home.length() > 35.0:
		away = home.normalized()  # stay in the area the bounty is about
	_rush = away.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * FLEE_SPEED
	_trick_t = seconds


func _keep_running(delta: float, text: String) -> Vector3:
	_trick_t -= delta
	hint = text if _trick_t > 0.0 else ""
	return _steer(_rush, delta) if _trick_t > 0.0 else Vector3.INF


# Old Grath lowers his head and comes at you
func _charge(delta: float, target: Node3D) -> Vector3:
	var to: Vector3 = _flat(target.global_position - _npc.global_position)
	if _wind_t > 0.0:
		_wind_t -= delta
		if _wind_t <= 0.0:
			_rush = to.normalized() * CHARGE_SPEED
			_trick_t = 1.5
		return Vector3.ZERO
	if _trick_t > 0.0:
		_trick_t -= delta
		if to.length() < 1.9 and absf(target.global_position.y - _npc.global_position.y) < 2.0:
			_trick_t = 0.0
			if target is RemoteHero:
				FightSync.strike(_npc, target, "ram", 24.0, true, _rush)
			else:
				ram_hero(target as HeroController, _rush)
		elif not _heading_clear(_rush.normalized()):
			_trick_t = 0.0
		if _trick_t <= 0.0:
			hint = ""
		return _rush
	if _trick_cd <= 0.0 and sees_target and to.length() > 5.0 and to.length() < 20.0:
		_trick_cd = randf_range(6.0, 8.0)
		_wind_t = 0.8
		_npc._fire_timer = 1.6
		hint = "He is about to charge! Step aside."
		AudioDirector.play_sfx_3d("force_push", _npc.global_position, -2.0, 0.0, 40.0)
		return Vector3.ZERO
	return Vector3.INF


static func ram_hero(hero: HeroController, rush: Vector3) -> void:
	if hero == null or hero.is_rolling or hero.is_sliding:
		return
	hero.health.take_damage(24.0, false, hero.global_position + Vector3.UP, "charge")
	hero.velocity += (rush.normalized() + Vector3.UP * 0.5) * 9.0
	hero.add_trauma(0.7)
	AudioDirector.play_sfx_3d("saber_clash_hit", hero.global_position, 0.0, 0.1)


func _call_more(count: int, text: String) -> void:
	_used += 1
	hint = text
	called_guards.emit(count)


# Ash Marrow throws to where you stand, so standing still is the mistake
func _throw_grenades(target: Node3D) -> void:
	hint = ""
	for g in _npc.get_tree().get_nodes_in_group("live_grenades"):
		if (g as GrenadeProjectile).thrower == _npc:
			hint = "Grenade! Get away from the blinking light."
	var dist: float = _npc.global_position.distance_to(target.global_position)
	if _trick_cd > 0.0 or not sees_target or dist < 7.0 or dist > 30.0:
		return
	_trick_cd = randf_range(5.0, 7.5)
	var from: Vector3 = _npc.global_position + Vector3.UP * 1.9
	var fly: float = clampf(dist / 14.0, 0.8, 1.5)
	var vel: Vector3 = (target.global_position + Vector3.UP * 0.2 - from) / fly
	vel.y += 0.5 * float(ProjectSettings.get_setting("physics/3d/default_gravity")) * fly
	var g := GrenadeProjectile.new()
	_npc.get_tree().current_scene.add_child(g)
	g.setup(from, vel, {"kind": "thermal", "damage": 48.0, "radius": 6.0, "fuse": fly + 1.0}, _npc)


# Mother Kass is only as strong as the guards around her
func _hold_shield() -> void:
	guards = guards.filter(func(g: FrontierNPC) -> bool: return is_instance_valid(g) and not g.health_is_gone())
	var up: bool = not guards.is_empty()
	_shield.visible = up
	_npc.health.damage_mult = SHIELD_MULT if up else 1.0
	hint = "Her shield holds while her guards stand. %d left." % guards.size() if up else "Her shield is down!"


# Commander Hask's armour vents when his repeater overheats
func _wear_armor(part: float) -> void:
	if _used == 0 and part < 0.5:
		_call_more(2, "")
	# Between bursts the gun cools and the plates open
	var hot: bool = _npc._burst_left == 0 and not _npc._telegraphing and _npc._fire_timer > float(GUNS["repeater"]["windup"])
	_npc.health.damage_mult = 1.0 if hot else ARMOR_MULT
	hint = "His gun is overheated. Hit him now!" if hot else "His armour holds while he shoots. Keep moving."


# The Pale Hunter fades out and comes back behind you
func _stalk(delta: float, target: Node3D) -> Vector3:
	if not cloaked:
		hint = ""
		if _trick_cd <= 0.0 and sees_target:
			cloaked = true
			_trick_t = CLOAK_SEC
			_show_body(0.94)
			AudioDirector.play_sfx_3d("jump_whoosh", _npc.global_position, 0.0, 0.0, 40.0)
		return Vector3.INF
	hint = "The Hunter is cloaked. Look for the shimmer behind you!"
	_trick_t -= delta
	var spot: Vector3 = target.global_position + _flat(target.global_basis.z).normalized() * 7.0
	var to: Vector3 = _flat(spot - _npc.global_position)
	if _trick_t <= 0.0 or to.length() < 1.5:
		_uncloak()
		_npc._fire_timer = 0.7  # the glow before the shot is the warning
		return Vector3.ZERO
	# Go around the hero, not through them
	var from_hero: Vector3 = _flat(_npc.global_position - target.global_position)
	var dir: Vector3 = to.normalized()
	if from_hero.length() < 9.0 and dir.dot(-from_hero.normalized()) > 0.4:
		dir = from_hero.normalized().rotated(Vector3.UP, PI * 0.5 * _strafe_dir)
	return _steer(dir * 5.0, delta)


func _uncloak() -> void:
	cloaked = false
	_trick_t = 0.0
	_trick_cd = randf_range(8.0, 11.0)
	_show_body(0.0)


func _show_body(see_through: float) -> void:
	for mi in _npc.model_root.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).transparency = see_through


# The sniper's aiming line, visible for as long as the shot charges up
func _update_laser(target: Node3D) -> void:
	if _laser == null:
		return
	_laser.visible = _npc._telegraphing and sees_target
	if _laser.visible:
		var from: Vector3 = _npc._muzzle.global_position if _npc._muzzle != null else _npc.global_position + Vector3.UP * 1.38 - _npc.global_basis.z * 0.65
		var to: Vector3 = target.global_position + Vector3.UP * 1.2
		_laser.global_transform = Transform3D(Basis.looking_at(to - from) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, from.distance_to(to), 1.0)), (from + to) * 0.5)


func _make_mesh(mesh: Mesh, col: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_npc.add_child(mi)
	return mi


func _clean_up() -> void:
	if cloaked:
		_uncloak()
	for mi in [_shield, _laser]:
		if mi != null:
			mi.visible = false
