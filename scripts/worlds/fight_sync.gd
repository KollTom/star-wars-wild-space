class_name FightSync
extends Node3D

# Co-op: all players fight the same enemies and see each other's shots.
#
# Every enemy has an id that is the same in all games. One game thinks for it (moves it, lets it shoot, counts its health)
# and tells the others ten times a second; there it is only a mirror. Who thinks for it: the player with the lowest peer id
# among those close to it. Damage and pushes on a mirror go to that game, death comes back from there.
#   camps      stand in every game from the start, found by _find_camps()
#   the rest   (missions, bounties, patrols) is made by one player's game with share(). Friends without that mission see a
#              guest: a mirror that belongs to the other game and goes away with it. A friend with the same mission takes
#              the enemies that are already there with take() instead of making them twice.
# Shots are sent once and fly in every game. Each game decides alone whether its own hero or ship is hit.
# Rewards: everyone near the enemy when it dies, once, through the enemy's normal death.
#
# Enemies take part with "var net" (the record below) and the static functions here; without co-op these do nothing.
# shortcut: positions are sent to the whole room, fine for a handful of players, send only to those near for bigger rooms

const SEND_EVERY := 0.1
const NEAR := 140.0  # a player this close can think for an enemy
const SHOW := 300.0  # guests are only built this close
const REWARD := 160.0
const SPACE := 12.0  # all distances are this much bigger for fighters
const QUIET := 2500  # msec without news until someone else takes over
const HUNTER_PREFIX := "h:"

enum { TELEGRAPH = 1, WAITING = 2, ALERT = 4, CLOAKED = 8, SHIELD = 16, HIDDEN = 32, SOLID = 64, SITS = 128, HELD = 256, SEES = 512 }

const NPC_SCENE := preload("res://scenes/npcs/frontier_npc.tscn")

static var now: FightSync

var world: Node3D  # MosVespera
var recs: Dictionary = {}  # id -> {id, kind, node, info, hosts, camp, native, mirror, best, from, got, place, state, dead, ...}
var death: String = ""  # while an enemy dies: the same text in all games, so nobody counts it twice
var dying: String = ""  # and its id

var _me := 0
var _accum := 0.0
var _tick := 0
var _deaths := 0


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "FightSync"


func _ready() -> void:
	now = self
	HolonetNet.world_received.connect(_on_news)
	HolonetNet.peer_left_room.connect(_on_left)


func _exit_tree() -> void:
	if now == self:
		now = null


# ---------------------------------------------------------------- for enemies and those who make them

## Tells the others about an enemy this game has just made. key: what it belongs to, the same for everyone who can make it.
static func share(node: Node3D, key: String, info: Dictionary = {}) -> void:
	if now == null or not HolonetNet.is_online_coop():
		return
	# Both games may make the same enemies at the same moment, before they hear of each other: then the first is the same one as
	# the friend's first, and so on. One of them follows the other from now on.
	var n: int = 0
	var rec: Dictionary = {}
	while now.recs.has("%s:%d" % [key, n]):
		var there: Dictionary = now.recs["%s:%d" % [key, n]]
		if not there["native"] and not there["dead"] and there["node"] == null:
			rec = there
			break
		n += 1
	var id: String = "%s:%d" % [key, n]
	var kind: String = _kind_of(node)
	info.merge(_describe(node, kind))
	now._me = now.multiplayer.get_unique_id()
	if rec.is_empty():
		rec = now._new_rec(id, kind, info)
	rec["native"] = true
	rec["hosts"][now._me] = true
	now._attach(rec, node)
	HolonetNet.send_world(&"foe_new", [[id, kind, info]], true)


## An enemy with this key that a friend's game has made and nobody here uses yet, now also ours. null if there is none.
static func take(key: String, parent: Node) -> Node3D:
	if now == null or not HolonetNet.is_online_coop():
		return null
	for rec: Dictionary in now.recs.values():
		if rec["native"] or rec["dead"] or rec["state"].is_empty() or str(rec["id"]).rsplit(":", true, 1)[0] != key:
			continue
		var xf: Variant = now._where(rec)
		if xf == null:
			continue
		if rec["node"] == null:
			now._build(rec, xf)
		rec["native"] = true
		rec["hosts"][now._me] = true
		var node: Node3D = rec["node"]
		node.reparent(parent)
		if node is FrontierNPC:
			node._home_local = node.position
		HolonetNet.send_world(&"foe_new", [[rec["id"], rec["kind"], rec["info"]]], true)
		return node
	return null


## Whom an enemy goes for: the nearest player on their feet, friends included.
static func hero_for(who: Node3D) -> Node3D:
	var hero := who.get_tree().get_first_node_in_group("player") as Node3D
	return hero if now == null or who.net.is_empty() or not HolonetNet.is_online_coop() else now._nearest_hero(who, hero)


## Who has just hurt it.
static func who_hit(who: Node3D) -> Node3D:
	var pid: int = who.net.get("hit_by", 0)
	if now != null and pid != 0 and now.world._remote_heroes.has(pid):
		return now.world._remote_heroes[pid]
	return who.get_tree().get_first_node_in_group("player") as Node3D


static func is_mirror(who: Node3D) -> bool:
	return who.net.get("mirror", false)


## Called first when an enemy dies. True when this player gets something for it.
static func on_death(who: Node3D) -> bool:
	return true if now == null or who.net.is_empty() else now._died(who.net)


## How a dying ship falls is decided in the game that thought for it, tell_fall() shows it to the others.
static func died_here() -> bool:
	return now == null or now.death == "" or now.death.begins_with("%d:" % now._me)


## The death this enemy died, the same text in every game. "" without co-op.
static func death_of(who: Node3D) -> String:
	return who.net.get("death", "")


## A push on a mirror goes to the game that thinks for it. True when it did.
static func push(who: Node3D, impulse: Vector3) -> bool:
	if not is_mirror(who):
		return false
	HolonetNet.send_world(&"foe_push", [who.net["id"], impulse], true, who.net["from"])
	return true


## A blow that reaches a friend: their own game decides what it does to them.
static func strike(attacker: Node3D, friend: RemoteHero, how: String, damage: float, red: bool, shove: Vector3 = Vector3.ZERO) -> void:
	if now != null and not attacker.net.is_empty():
		HolonetNet.send_world(&"foe_strike", [attacker.net["id"], how, damage, red, shove], true, friend.peer_id)


## Something an enemy does that its position does not show: a swing, a line, a throw.
static func act(who: Node3D, what: String, a: Variant = null, b: Variant = null) -> void:
	if now != null and not who.net.is_empty() and not is_mirror(who) and now._friend_near(who.global_position):
		HolonetNet.send_world(&"foe_act", [who.net["id"], what, now._out(a) if a is Vector3 else a, now._out(b) if b is Vector3 else b, now._here()], true)


static func tell_bolt(b: BlasterBolt) -> void:
	if now == null or b.is_copy or not HolonetNet.is_online_coop() or not now._friend_near(b.global_position):
		return
	HolonetNet.send_world(&"shot", [now._here(), now._out(b.global_position), b.velocity, b.is_enemy_bolt, b.damage, int(b.is_stun) | int(b.is_crit_bolt) << 1 | int(b.is_repeater) << 2, _id_of(b.shooter)])


static func tell_fall(model: String, at: Transform3D, plan: Dictionary) -> void:
	if now != null and HolonetNet.is_online_coop():
		HolonetNet.send_world(&"ship_fall", [now._here(), now._out(at.origin), at.basis.get_rotation_quaternion(), model, plan], true)


static func tell_grenade(g: GrenadeProjectile) -> void:
	if now == null or g.is_copy or not HolonetNet.is_online_coop():
		return
	HolonetNet.send_world(&"bomb", [now._here(), now._out(g.global_position), g.linear_velocity, {"kind": g.grenade_kind, "damage": g.blast_damage, "radius": g.blast_radius, "fuse": g.fuse_time, "impact_fuse": g.impact_fuse}, _id_of(g.thrower)], true)


## Lasers, torpedoes and turrets of the own ship, and the thrown lightsaber. at: a direction, for "torpedo" and "saber" the end.
static func tell_shot(how: String, from: Vector3, at: Vector3, more: Variant = null) -> void:
	if now != null and HolonetNet.is_online_coop() and now._friend_near(from):
		HolonetNet.send_world(&"ship_shot", [now._here(), how, now._out(from), now._out(at) if how in ["torpedo", "saber"] else at, more])


## Everyone who earned the anger of the Empire here would get a patrol: one is enough for people who are together.
static func patrol_is_here(at: Vector3) -> bool:
	return now != null and now.recs.values().any(func(r: Dictionary) -> bool:
		return str(r["id"]).begins_with(HUNTER_PREFIX) and not r["native"] and not r["dead"] and r["node"] != null and r["node"].global_position.distance_to(at) < 200.0)


## False when a friend with a lower peer id is here too, who goes first when both games are about to make the same enemies.
static func goes_first() -> bool:
	if now == null or not HolonetNet.is_online_coop():
		return true
	for pid: int in now.world._remote_heroes:
		var f: Node3D = now.world._remote_heroes[pid]
		if pid < now.multiplayer.get_unique_id() and f.visible and f.global_position.distance_to(now._eye()) < NEAR:
			return false
	return true


# ---------------------------------------------------------------- records

func _new_rec(id: String, kind: String, info: Dictionary) -> Dictionary:
	var rec := {"id": id, "kind": kind, "info": info, "node": null, "hosts": {}, "camp": false, "native": false, "mirror": false,
		"best": 0, "best_at": Time.get_ticks_msec(), "from": 0, "got": -QUIET, "place": "", "state": [], "sent": [], "dead": false, "touched": false}
	recs[id] = rec
	return rec


func _attach(rec: Dictionary, node: Node3D) -> void:
	rec["node"] = node
	node.net = rec
	if node is DarthVaderBoss:
		node.said.connect(func(line: String) -> void: act(node, "said", line))


static func _kind_of(node: Node3D) -> String:
	return "npc" if node is FrontierNPC else ("boss" if node is DarthVaderBoss else ("tie" if node is AIStarfighter else ("getaway" if node is BountyGetaway else "skiff")))


# What another game needs to build the same enemy
static func _describe(node: Node3D, kind: String) -> Dictionary:
	match kind:
		"npc":
			var n := node as FrontierNPC
			return {"visual_variant": n.visual_variant, "display_name": n.display_name, "is_imperial": n.is_imperial, "planet_id": n.planet_id, "outfit_tint": n.outfit_tint,
				"weapon": n.weapon, "fire_interval": n.fire_interval, "aggro_range": n.aggro_range, "hunter": n.hunter, "gas_mask": n.gas_mask, "respawn_delay": n.respawn_delay, "poise_sec": n.poise_sec, "hp": n.health.max_hp, "scale": n.scale}
		"tie":
			var t := node as AIStarfighter
			return {"model_path": t.model_path, "ship_label": t.ship_label, "aggressive": t.aggressive, "ace": t.ace, "max_hull": t.max_hull, "fire_interval": t.fire_interval, "cruise_speed": t.cruise_speed, "orbit_radius": t.orbit_radius}
		"boss":
			return {"hunter": (node as DarthVaderBoss).hunter}
	return {}


func _build(rec: Dictionary, xf: Transform3D) -> void:
	var info: Dictionary = rec["info"]
	var node: Node3D
	match rec["kind"]:
		"npc":
			var n := NPC_SCENE.instantiate() as FrontierNPC
			n.role = FrontierNPC.Role.RAIDER_ENEMY
			for p: String in info:
				if p not in ["hp", "scale", "brain", "skin", "inside", "crew"]:
					n.set(p, info[p])
			(n.get_node("HealthComponent") as HealthComponent).max_hp = info["hp"]
			add_child(n)
			n.scale = info["scale"]
			if info.has("skin"):
				BountyHunt._tint_skin(n, info["skin"])
			if info.has("crew"):
				WreckCrew.WeldTorch.give(n)
			if info.has("brain"):
				n.brain = BountyBrain.new(n, info["brain"][0], info["brain"][1], info["brain"][2])
			node = n
		"boss":
			node = DarthVaderBoss.new()
			node.hunter = info.get("hunter", false)
			add_child(node)
			node.said.connect(func(line: String) -> void:
				if not rec["native"]:
					world._mission_dir.say("Darth Vader", line, true))
		"tie":
			node = AIStarfighter.new()
			for p: String in info:
				if p != "inside":
					node.set(p, info[p])
			add_child(node)
			node._bolt_parent = world
		"getaway":
			node = BountyGetaway.new()
			add_child(node)
			node.setup(info["model"], world._heat_sys._ground_height)
		"skiff":
			node = ImperialTroopSkiff.new()
			add_child(node)
			node.add_child(ImperialTroopSkiff.MODEL.instantiate())
	node.global_position = xf.origin
	if rec["kind"] != "npc":
		node.global_basis = xf.basis
	_attach(rec, node)
	_set_mirror(rec, true)
	_apply(rec)
	node.reset_physics_interpolation()


func _forget(rec: Dictionary) -> void:
	recs.erase(rec["id"])
	if is_instance_valid(rec["node"]) and not rec["native"]:
		var node: Node3D = rec["node"]
		if rec["dead"]:
			get_tree().create_timer(8.0).timeout.connect(node.queue_free)  # time for the body to fall
		else:
			node.queue_free()


# Enemies that stand on a planet in every game. Where they stand makes the id, because their node names differ.
func _find_camps() -> void:
	for n in get_tree().get_nodes_in_group("force_pushable"):
		var e := n as FrontierNPC
		if e != null and e.net.is_empty() and not e.get_parent() is ShipWrecks and e.role in [FrontierNPC.Role.RAIDER_ENEMY, FrontierNPC.Role.TRAINING_TURRET]:
			_add_camp(e, "c:%s:%s:%d,%d" % [e.planet_id, e.get_parent().name, roundi(e._home_local.x), roundi(e._home_local.z)], "npc")
	for t in world._orbit_ties:
		if is_instance_valid(t) and t.net.is_empty() and t.name.begins_with("TIE_"):
			_add_camp(t, "c:space:" + t.name, "tie")


func _add_camp(node: Node3D, id: String, kind: String) -> void:
	if recs.has(id):
		return
	var rec: Dictionary = _new_rec(id, kind, {})
	rec["camp"] = true
	rec["native"] = true
	_attach(rec, node)


# ---------------------------------------------------------------- every tick

func _physics_process(delta: float) -> void:
	if not HolonetNet.is_online_coop():
		if not recs.is_empty():
			_go_offline()
		return
	_accum += delta
	if _accum >= SEND_EVERY:
		_accum = 0.0
		_think()
	for rec: Dictionary in recs.values():
		if (rec["mirror"] or not rec["native"]) and _alive(rec):
			_follow(rec, delta)


# Its mission may have taken the enemy away since the last look; _think() then tells the others. A guest is only a picture.
func _alive(rec: Dictionary) -> bool:
	if is_instance_valid(rec["node"]):
		return true
	rec["node"] = null
	return not rec["native"]


func _go_offline() -> void:
	for rec: Dictionary in recs.values():
		if is_instance_valid(rec["node"]):
			_set_mirror(rec, false)
			rec["node"].net = {}
			if not rec["native"]:
				rec["node"].queue_free()
	recs.clear()


func _think() -> void:
	_me = multiplayer.get_unique_id()
	if _tick % 10 == 0:
		_find_camps()
	_tick += 1
	var spots: Dictionary = {_me: _eye()}
	for pid: int in world._remote_heroes:
		if world._remote_heroes[pid].visible:
			spots[pid] = world._remote_heroes[pid].global_position
	var out: Array = []
	var gone := PackedStringArray()
	var t: int = Time.get_ticks_msec()
	for rec: Dictionary in recs.values():
		var node: Variant = rec["node"]
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			rec["node"] = null
			rec["mirror"] = false
			if rec["native"]:
				rec["native"] = false
				rec["hosts"].erase(_me)
				if not rec["camp"]:
					gone.append(rec["id"])
			if rec["hosts"].is_empty():
				_forget(rec)
			continue
		if rec["dead"]:
			if rec["camp"] and not _is_gone(node):
				rec["dead"] = false  # it is back
				rec["touched"] = false
			continue
		if not rec["native"]:
			continue
		# From the ground nobody can think for the fighters in orbit: they rest there
		if not (node.get_parent() as Node3D).is_visible_in_tree() or (rec["camp"] and rec["kind"] == "tie" and not world._in_orbit_view):
			_set_mirror(rec, false)
			rec["best"] = 0
			continue
		var best: int = _best_for(rec, spots)
		if best != rec["best"]:
			rec["best"] = best
			rec["best_at"] = t
		var age: int = t - int(rec["got"])
		var lower: bool = int(rec["from"]) < _me
		_set_mirror(rec, age < QUIET and (best != _me or (lower and age < 1500 and world._hero._tk_target != node)))
		if rec["mirror"] or best == 0 or (best != _me and t - int(rec["best_at"]) < QUIET):
			continue
		if node is AIStarfighter:
			node._target_ship = _nearest_ship(node)
		var s: Array = _pack(rec)
		if s != rec["sent"] or _tick % 10 == 0:
			rec["sent"] = s
			out.append(s)
	if not gone.is_empty():
		HolonetNet.send_world(&"foe_gone", gone, true)
	if not out.is_empty() and (_tick % 10 == 0 or spots.size() > 1):
		HolonetNet.send_world(&"foes", [_here(), out])


# Peer id of the player whose game should think for it, 0 = nobody is near
func _best_for(rec: Dictionary, spots: Dictionary) -> int:
	if world._hero._tk_target == rec["node"]:
		return _me
	if int(rec["from"]) != 0 and not rec["state"].is_empty() and int(rec["state"][5]) & HELD and Time.get_ticks_msec() - int(rec["got"]) < 500:
		return rec["from"]
	var best := 0
	var any := 0
	for pid: int in spots:
		if not rec["camp"] and not rec["hosts"].has(pid):
			continue
		if any == 0 or pid < any:
			any = pid
		var reach: float = NEAR * _size(rec) * (1.15 if rec["best"] == pid else 1.0)
		if (best == 0 or pid < best) and (spots[pid] as Vector3).distance_to(rec["node"].global_position) < reach:
			best = pid
	return best if best != 0 or rec["camp"] else any


func _set_mirror(rec: Dictionary, on: bool) -> void:
	if rec["mirror"] == on:
		return
	rec["mirror"] = on
	var node: Node3D = rec["node"]
	var hc := node.get_node_or_null("HealthComponent") as HealthComponent
	if hc != null:
		hc.remote = _hurt.bind(rec) if on else Callable()
	if node is FrontierNPC:
		if on:
			node._stop_telegraph()
			node._anim_paused_far = false
			if node.anim_player != null:
				node.anim_player.active = true
		elif not rec["state"].is_empty():
			node.velocity = Vector3.ZERO
			if node.brain != null and int(rec["state"][5]) & ALERT:
				node.brain.alert(hero_for(node).global_position)
	elif node is DarthVaderBoss and not on:
		node.take_over()


func _is_gone(node: Node3D) -> bool:
	if node is FrontierNPC:
		return node._dead
	if node is AIStarfighter:
		return node.is_dead
	return node.get("health") != null and node.health.is_dead


# [id, position, rotation, velocity, health, flags, ...what this kind needs]
func _pack(rec: Dictionary) -> Array:
	var node: Node3D = rec["node"]
	var hp: float = node.hull if node is AIStarfighter else (node.health.hp if rec["kind"] != "skiff" else 0.0)
	var v: Variant = node.get("velocity")
	var s: Array = [rec["id"], _out(node.global_position).snappedf(0.01), node.global_rotation.snappedf(0.01), (v as Vector3).snappedf(0.1) if v is Vector3 else Vector3.ZERO, snappedf(hp, 0.1), 0]
	var f: int = HELD if world._hero._tk_target == node else 0
	match rec["kind"]:
		"npc":
			var n := node as FrontierNPC
			f |= (TELEGRAPH if n._telegraphing else 0) | (WAITING if n.waiting else 0) | (HIDDEN if not n.visible else 0) | (SOLID if n.collision_layer != 0 else 0)
			if n.brain != null:
				f |= (ALERT if n.brain.is_alerted() else 0) | (SEES if n.brain.sees_target else 0)
			if n.get_parent() is BountyGetaway:
				f |= SITS
				s[3] = Vector3.ZERO
			var b := n.brain as BountyBrain
			if b != null:
				f |= (CLOAKED if b.cloaked else 0) | (SHIELD if b._shield != null and b._shield.visible else 0)
			var target: Node3D = hero_for(n) if f & SEES else null
			s.append_array([str(n.anim_player.current_animation) if n.anim_player != null else "", snappedf(n.anim_player.speed_scale, 0.1) if n.anim_player != null else 1.0,
				n.health.damage_mult, target.peer_id if target is RemoteHero else _me, b.hint if b != null else ""])
		"boss":
			s.append_array([node.state, node._anim.get_current_state(), node._warn.light_energy, node.health.damage_mult, node._saber.ignited, node._hero.peer_id if node._hero is RemoteHero else _me])
		"getaway":
			s[3] = Vector3.ZERO
			s.append_array([node.state, snappedf(node.start_left(), 0.1)])
	s[5] = f
	return s


func _where(rec: Dictionary) -> Variant:
	var s: Array = rec["state"]
	var ahead: float = clampf((Time.get_ticks_msec() - int(rec["got"])) * 0.001, 0.0, 0.3)
	return world._coop.to_world(rec["from"], rec["place"], Transform3D(Basis.from_euler(s[2]), s[1] + s[3] * ahead))


func _follow(rec: Dictionary, delta: float) -> void:
	if rec["state"].is_empty() or rec["dead"]:
		return
	var xf: Variant = _where(rec)
	var node: Node3D = rec["node"]
	if not rec["native"]:
		var far: float = SHOW * _size(rec)
		var seen: bool = xf != null and not rec["info"].get("inside", false) and xf.origin.distance_to(_eye()) < far * (1.0 if node == null else 1.2)
		if not seen and node != null:
			node.queue_free()
			rec["node"] = null
			rec["mirror"] = false
		if not seen:
			return
		if node == null:
			_build(rec, xf)
			return
	if xf == null:
		return
	var jump: bool = node.global_position.distance_to(xf.origin) > 15.0 * _size(rec)
	var t: float = 1.0 if jump else 1.0 - exp(-14.0 * delta)
	node.global_position = node.global_position.lerp(xf.origin, t)
	if node is FrontierNPC or node is DarthVaderBoss:
		node.global_rotation.y = lerp_angle(node.global_rotation.y, rec["state"][2].y, t)
	else:
		node.global_basis = Basis(node.global_basis.get_rotation_quaternion().slerp(xf.basis.get_rotation_quaternion(), t))
	if jump:
		node.reset_physics_interpolation()
	if node is AIStarfighter:
		node.velocity = rec["state"][3]
		node._own_target = world._controlled_ship if world._player_mode != "foot" else null
	elif node is FrontierNPC and node.brain is BountyBrain:
		node.brain._update_laser(_hero_of(rec["state"][9]))


# What came with a packet and does not need to be smooth
func _apply(rec: Dictionary) -> void:
	var node: Node3D = rec["node"]
	var s: Array = rec["state"]
	var f: int = s[5]
	if node is AIStarfighter:
		if node.is_dead:
			node.revive()
		node.hull = s[4]
		return
	if rec["kind"] == "skiff":
		return
	var hc: HealthComponent = node.health
	if not is_equal_approx(hc.hp, s[4]):
		hc.hp = s[4]
		hc.health_changed.emit(hc.hp, hc.max_hp)
	if node is FrontierNPC:
		if node._dead:
			node._respawn()
			hc.hp = s[4]
		hc.damage_mult = s[8]
		node.waiting = f & WAITING != 0
		node.visible = f & HIDDEN == 0
		if f & SOLID and node.get_parent() is ImperialTroopSkiff:
			node.reparent(node.get_parent().get_parent())  # jumped off in the other game
			node.set_physics_process(true)
		node.collision_layer = 1 << 3 if f & SOLID else 0
		node._telegraphing = f & TELEGRAPH != 0
		if node._telegraph_light != null:
			node._telegraph_light.light_energy = 3.2 if node._telegraphing else 0.0
		if node.anim_player != null:
			if f & SITS and node.anim_player.active and not f & HIDDEN:
				BountyGetaway._sit(node)
			elif not f & SITS:
				node.anim_player.active = true
				if s[6] != "":
					node._play_anim(s[6], s[7])
		if node.brain != null:
			node.brain.sees_target = f & SEES != 0
		if node.brain is BountyBrain:
			var b: BountyBrain = node.brain
			b.hint = s[10]
			b.mode = EnemyBrain.Mode.ENGAGE if f & ALERT else EnemyBrain.Mode.PATROL
			if b.cloaked != (f & CLOAKED != 0):
				b.cloaked = f & CLOAKED != 0
				b._show_body(0.94 if b.cloaked else 0.0)
			if b._shield != null:
				b._shield.visible = f & SHIELD != 0
	elif node is DarthVaderBoss:
		hc.damage_mult = s[9]
		node.follow(s[6], s[7], s[8], s[10], s[11] == _me)
	elif node is BountyGetaway:
		node.follow(s[6], s[7])


# ---------------------------------------------------------------- damage and death

# In place of the damage itself, on a mirror
func _hurt(amount: float, crit: bool, pos: Vector3, tag: String, rec: Dictionary) -> void:
	rec["touched"] = true
	var node: Node3D = rec["node"]
	var shown: float = amount * node.health.damage_mult if node.get("health") != null else amount
	GameEvents.damage_dealt.emit(pos, maxi(1, roundi(shown)), crit, tag)
	HolonetNet.send_world(&"foe_hit", [rec["id"], amount, crit, pos - node.global_position, tag], true, rec["from"])


func _died(rec: Dictionary) -> bool:
	if not rec.has("killed"):
		_deaths += 1
		death = "%d:%d" % [_me, _deaths]
		HolonetNet.send_world(&"foe_dead", [rec["id"], death, str(rec["node"].get("_last_damage_source")), false], true)
	var quiet: bool = rec.get("killed", false)
	rec.erase("killed")
	dying = rec["id"]
	rec["dead"] = true
	rec["death"] = death
	_clear_death.call_deferred(death)
	return not quiet and (rec["touched"] or ((rec["node"].get_parent() as Node3D).is_visible_in_tree() and rec["node"].global_position.distance_to(_eye()) < REWARD * _size(rec)))


func _clear_death(which: String) -> void:
	if death == which:
		death = ""
		dying = ""


# It died in the game that thinks for it
func _kill(rec: Dictionary, key: String, tag: String, quiet: bool) -> void:
	if rec["dead"]:
		return
	var node: Node3D = rec["node"]
	if node == null or _is_gone(node):
		rec["dead"] = true
		return
	_set_mirror(rec, false)
	rec["killed"] = quiet
	death = key
	if node is AIStarfighter:
		node._explode()
	else:
		if node is FrontierNPC:
			node._last_damage_source = tag
		node.health.hp = 0.0
		node.health.is_dead = true
		node.health.health_changed.emit(0.0, node.health.max_hp)
		node.health.died.emit()
	rec["dead"] = true


# ---------------------------------------------------------------- news

func _on_left(pid: int) -> void:
	for rec: Dictionary in recs.values():
		rec["hosts"].erase(pid)
		if rec["from"] == pid:
			rec["got"] = -QUIET
		if rec["hosts"].is_empty() and not rec["camp"]:
			_forget(rec)


func _on_news(pid: int, kind: StringName, data: Variant) -> void:
	if kind.begins_with("foe") or kind in [&"shot", &"bomb"]:
		for rec: Dictionary in recs.values():
			_alive(rec)
	match kind:
		&"hello":
			var mine: Array = []
			for rec: Dictionary in recs.values():
				if rec["camp"] and rec["dead"]:
					HolonetNet.send_world(&"foe_dead", [rec["id"], "", "", true], true, pid)
				elif rec["native"] and not rec["camp"] and not rec["dead"]:
					mine.append([rec["id"], rec["kind"], rec["info"]])
			if not mine.is_empty():
				HolonetNet.send_world(&"foe_new", mine, true, pid)
		&"foe_new":
			for e: Array in data:
				var rec: Dictionary = recs.get(e[0], {})
				if not rec.is_empty() and rec["dead"]:
					_forget(rec)  # the same place in line, but another enemy
					rec = {}
				if rec.is_empty():
					rec = _new_rec(e[0], e[1], e[2])
				rec["hosts"][pid] = true
		&"foe_gone":
			for id: String in data:
				if recs.has(id):
					recs[id]["hosts"].erase(pid)
					if recs[id]["hosts"].is_empty():
						_forget(recs[id])
		&"foes":
			for s: Array in data[1]:
				var rec: Dictionary = recs.get(s[0], {})
				if rec.is_empty() or (rec["dead"] and not rec["camp"]) or (rec["native"] and rec["best"] == _me and pid > _me and not int(s[5]) & HELD):
					continue
				if rec["camp"] and rec["node"] != null and not (rec["node"].get_parent() as Node3D).is_visible_in_tree():
					continue  # on another planet
				rec["from"] = pid
				rec["got"] = Time.get_ticks_msec()
				rec["place"] = data[0]
				rec["state"] = s
				if rec["node"] != null and rec["mirror"]:
					rec["dead"] = false
					_apply(rec)
		&"foe_dead":
			if recs.has(data[0]):
				_kill(recs[data[0]], data[1], data[2], data[3])
		&"foe_hit":
			var rec: Dictionary = recs.get(data[0], {})
			if rec.is_empty() or rec["node"] == null or rec["mirror"] or rec["dead"]:
				return
			rec["hit_by"] = pid
			if rec["node"] is AIStarfighter:
				rec["node"].receive_projectile_hit(data[1], rec["node"].global_position + data[3], data[4])
			else:
				rec["node"].health.take_damage(data[1], data[2], rec["node"].global_position + data[3], data[4])
			rec["hit_by"] = 0
		&"foe_push":
			var rec: Dictionary = recs.get(data[0], {})
			if not rec.is_empty() and rec["node"] is FrontierNPC and not rec["mirror"]:
				rec["node"].apply_combat_knockback(data[1])
		&"foe_strike":
			var rec: Dictionary = recs.get(data[0], {})
			if rec.is_empty() or rec["node"] == null or world._player_mode != "foot":
				return
			if data[1] == "ram":
				BountyBrain.ram_hero(world._hero, data[4])
			elif DarthVaderBoss.hit_hero(rec["node"], world._hero, data[2], data[3]):
				HolonetNet.send_world(&"foe_act", [data[0], "parried", null, null, ""], true, pid)
		&"foe_act":
			var rec: Dictionary = recs.get(data[0], {})
			if not rec.is_empty() and rec["node"] != null:
				_on_act(rec, data[1], _in(pid, data[4], data[2]), _in(pid, data[4], data[3]))
		&"shot":
			_on_shot(pid, data)
		&"bomb":
			var from: Variant = _in(pid, data[0], data[1])
			if from != null:
				var g: GrenadeProjectile = CreatureSpit.new() if data[3].get("kind") == "lava" else GrenadeProjectile.new()
				g.is_copy = true
				world.add_child(g)
				g.setup(from, data[2], data[3], _shooter(pid, data[4]))
		&"ship_shot":
			_on_ship_shot(pid, data)
		&"ship_fall":
			var at: Variant = _in(pid, data[0], data[1])
			var path: String = FallingShip.MODELS + str(data[3]).get_file()
			if at != null and ResourceLoader.exists(path):
				FallingShip.fall(world, path, Transform3D(Basis(data[2] as Quaternion), at), data[4], world._wrecks if data[4].get("by", 0) == multiplayer.get_unique_id() and data[4]["to"] is Vector3 else null)


func _on_act(rec: Dictionary, what: String, a: Variant, b: Variant) -> void:
	var node: Node3D = rec["node"]
	match what:
		"parried":
			node.on_parried()
		"clip":
			node._anim.play_action_oneshot(a, false, 0.08, 0.16, b)
		"said":
			node.said.emit(a)
		"throw" when a != null:
			node.throw_saber(a, b)
		"laser" when a != null and rec["mirror"]:
			node.draw_shot(a, b)


func _on_shot(pid: int, d: Array) -> void:
	var from: Variant = _in(pid, d[0], d[1])
	if from == null:
		return
	var by: Node3D = _shooter(pid, d[6])
	var b := BlasterBolt.new()
	b.is_copy = true
	b.is_stun = int(d[5]) & 1 != 0
	b.is_crit_bolt = int(d[5]) & 2 != 0
	b.is_repeater = int(d[5]) & 4 != 0
	world.add_child(b)
	b.setup(from, d[2], d[3], d[4], by, (d[2] as Vector3).length())
	AudioDirector.play_sfx_3d("blaster_enemy_fire" if d[3] else ("repeater_fire" if b.is_repeater else "blaster_fire"), from, -4.5, 0.08, 42.0)
	if by is RemoteHero and not d[3]:
		by.show_shot_gun(b.is_repeater)
		if by._blaster != null and by._blaster.is_visible_in_tree():
			b.leave_from(ModularCatalog.muzzle_of(by._blaster))
		by.play_remote_combat(&"blaster_fire_recoil")


func _on_ship_shot(pid: int, d: Array) -> void:
	var from: Variant = _in(pid, d[0], d[2])
	if from == null:
		return
	var friend: RemoteHero = world._remote_heroes.get(pid)
	if d[1] == "saber":
		if friend != null:
			friend.throw_saber(from, _in(pid, d[0], d[3]))
		return
	# Drawn by the ship they sit in, which looks the same here
	var ship: Variant = world._coop.fleets.get(pid, {}).get(friend.place.trim_prefix("ship:"), {}).get("ghost") if friend != null else null
	if not is_instance_valid(ship) or not ship is SixDofShip:
		return
	match d[1]:
		"laser":
			ship._spawn_laser_bolt(from, d[3], 0.0, d[4])
			AudioDirector.play_sfx_3d("ship_laser", from, -2.0, 0.06, 300.0)
		"turret":
			ship.turrets[clampi(d[4], 0, ship.turrets.size() - 1)].spawn_visual_bolt(from, d[3])
			AudioDirector.play_sfx_3d("ship_laser", from, -2.0, 0.06, 300.0)
		"torpedo":
			ProtonTorpedo.fire(world, from, _in(pid, d[0], d[3]), clampf(d[4], ProtonTorpedo.SPEED, 2000.0)).hurts = false
			AudioDirector.play_sfx_3d("torpedo_fire", from, -1.0, 0.04, 400.0)


# ---------------------------------------------------------------- small things

static func _id_of(node: Variant) -> String:
	return str(node.net.get("id", "")) if is_instance_valid(node) and node.get("net") is Dictionary else ""


func _shooter(pid: int, id: String) -> Node3D:
	return recs.get(id, {}).get("node") if id != "" else world._remote_heroes.get(pid)


func _hero_of(pid: int) -> Node3D:
	return world._remote_heroes.get(pid, world._hero)


func _size(rec: Dictionary) -> float:
	return SPACE if rec["kind"] == "tie" else 1.0


func _eye() -> Vector3:
	return world._mission_dir._observer()


func _here() -> String:
	return "space" if world._in_orbit_view else world._current_system_planet


func _out(p: Vector3) -> Vector3:
	return world._unified_space.to_sector(p) if world._in_orbit_view else p


# A position from another game, in this world. null when it is somewhere this player can't see. Other values stay as they are.
func _in(pid: int, place: String, p: Variant) -> Variant:
	if not p is Vector3:
		return p
	var xf: Variant = world._coop.to_world(pid, place, Transform3D(Basis.IDENTITY, p))
	return xf.origin if xf != null else null


func _friend_near(at: Vector3) -> bool:
	var reach: float = 6000.0 if world._in_orbit_view else 500.0
	return world._remote_heroes.values().any(func(f: Node3D) -> bool: return f.visible and f.global_position.distance_to(at) < reach)


func _nearest_hero(who: Node3D, hero: Node3D) -> Node3D:
	var rec: Dictionary = who.net
	var t: int = Time.get_ticks_msec()
	var best: Variant = rec.get("target")
	if t < rec.get("look_again", 0) and is_instance_valid(best) and best.visible and best.get("is_downed") != true:
		return best
	rec["look_again"] = t + 300
	var old: Variant = best
	best = hero
	var best_d := INF
	for h: Node3D in [hero] + world._remote_heroes.values():
		if h == null or not h.visible or h.get("is_downed") == true:
			continue
		var d: float = h.global_position.distance_to(who.global_position) * (0.75 if is_same(h, old) else 1.0)  # not back and forth
		if d < best_d:
			best_d = d
			best = h
	rec["target"] = best
	return best


func _nearest_ship(tie: AIStarfighter) -> Node3D:
	var best: Node3D = tie._own_target if is_instance_valid(tie._own_target) else null
	var best_d: float = best.global_position.distance_to(tie.global_position) if best != null else NEAR * SPACE
	for pid: int in world._remote_heroes:
		var f: RemoteHero = world._remote_heroes[pid]
		var ship: Variant = world._coop.fleets.get(pid, {}).get(f.place.trim_prefix("ship:"), {}).get("ghost")
		if f.visible and is_instance_valid(ship) and ship.visible and ship.global_position.distance_to(tie.global_position) < best_d:
			best = ship
			best_d = ship.global_position.distance_to(tie.global_position)
	return best
