class_name DailyLife
extends Node
# Makes the people of a place live: they walk from spot to spot, chat, work, sit down and carry things (see LifePlaces).
# What they do when comes from DayPlan and the clock, so friends in co-op see the same without any messages. Only what heroes
# change is sent: somebody who is talked to stops and is late for the rest of their day until they have caught up.

const NEAR := 60.0       # moves every frame
const SEEN := 130.0      # further away nobody is drawn or moved
const CATCH_UP := 0.3    # somebody who is late walks that much faster
const LATEST := 55.0     # never later than that
const TURN := 0.7        # seconds to turn round before sitting down, and again to sit
const SEND_EVERY := 0.25
const CLIP_SPEED := {"walk": FrontierNPC.WALK_CLIP_SPEED, "carry_walk": 1.07, "rifle_walk": 1.07, "sneak": 0.74, "pole_walk": 0.85}  # m/s the feet were made for

static var clock_shift := 0.0  # in co-op everybody goes by the clock of the player who has been there longest
static var _taught_at := -100.0

var place: String
var people: Array[Dictionary] = []
var _data: Dictionary
var _ways: Dictionary
var _day := -1
var _home: Node3D
var _slow := 0.0
var _send := 0.0
var _heroes: Array[Vector3] = []  # in the metres of the place
var _speeds: Array[float] = []
var _eye := Vector3.ZERO
var _middle := Vector3.ZERO
var _wide := 0.0
var _hunt: CampHunt


## Brings a place to life. Its named people must be children of home already; the others are added.
static func start(id: String, home: Node3D) -> DailyLife:
	var life := DailyLife.new()
	life.place = id
	life.name = "DailyLife"
	life._home = home
	life._data = LifePlaces.get_place(id)
	life._ways = LifeWays.of(id)
	if life._ways.is_empty():
		push_warning("DailyLife: no ways for %s, run tools/npcs/plan_paths.gd" % id)
		life.free()
		return null
	home.add_child(life)
	return life


static func now() -> float:
	return Time.get_unix_time_from_system() + clock_shift


func _ready() -> void:
	add_to_group("daily_life")
	var here: Dictionary = {}
	for n in _home.get_children():
		if n is FrontierNPC:
			here[(n as FrontierNPC).display_name] = n
	for p: Array in _data["people"]:
		var npc: FrontierNPC = here.get(p[0])
		if npc == null:
			npc = _add(p)
		npc.life = self
		npc.patrol_offsets.clear()
		npc._waypoints.clear()
		PeopleClips.add_to(npc.anim_player)
		people.append({"npc": npc, "late": 0.0, "held": 0.0, "piece": 0, "aside": 0.0, "push": Vector3.ZERO, "pushed": 0.0, "waits": 0.0, "tired": 0.0, "friend": -1.0, "act": ""})
	for s: Array in _data["spots"].values():
		_middle += s[0] / _data["spots"].size()
	for s: Array in _data["spots"].values():
		_wide = maxf(_wide, _middle.distance_to(s[0]))
	HolonetNet.world_received.connect(_on_news)
	if _data.has("hunt"):
		_hunt = CampHunt.new(self)
	_new_day()
	for i in people.size():
		_live(i, 0.0, true)


func _add(p: Array) -> FrontierNPC:
	var npc := (load("res://scenes/npcs/frontier_npc.tscn") as PackedScene).instantiate() as FrontierNPC
	npc.role = FrontierNPC.Role.CITIZEN_PATROL
	npc.display_name = p[0]
	npc.body = p[1]
	npc.npc_role_title = p[2]
	npc.planet_id = _data.get("planet", "kessara")
	npc.can_talk = true
	npc.dialogue_lines = PackedStringArray(p[5])
	npc.position = _data["spots"][p[3]][0]
	_home.add_child(npc)
	return npc


func _new_day() -> void:
	_day = int(now() / DayPlan.LENGTH)
	var plan := DayPlan.new(place, _data, _ways, _day)
	for i in people.size():
		people[i]["plan"] = plan.days[i]
		people[i]["piece"] = 0
	if _hunt != null:
		_hunt.new_day(plan.hunt)


func _physics_process(delta: float) -> void:
	if not _home.is_visible_in_tree():
		return
	_teach_clock()
	var cam := get_viewport().get_camera_3d()
	_heroes.clear()
	_speeds.clear()
	for h: Node3D in get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("remote_heroes"):
		if h.visible:
			_heroes.append(_home.to_local(h.global_position))
			_speeds.append((h as CharacterBody3D).velocity.length() if h is CharacterBody3D else 9.0)
	_eye = _home.to_local(cam.global_position) if cam != null else (_heroes[0] if not _heroes.is_empty() else Vector3.ZERO)
	if _here(_middle, _eye).distance_to(_eye) > _wide + SEEN + 10.0:
		_slow += delta
		if _slow < 1.0:
			return
		_slow = 0.0
		for p in people:
			(p["npc"] as FrontierNPC).visible = false
		return
	if int(now() / DayPlan.LENGTH) != _day:
		_new_day()
	_slow += delta
	var tick_far: bool = _slow >= 0.2
	for i in people.size():
		var npc: FrontierNPC = people[i]["npc"]
		var far: float = npc.position.distance_to(_eye)
		npc.visible = far < SEEN
		if far < NEAR:
			_live(i, delta)
		elif tick_far:
			_live(i, _slow, far > SEEN)
	if _hunt != null:
		_hunt.tick(now() - _day * DayPlan.LENGTH, _heroes, tick_far)
	if tick_far:
		_slow = 0.0
	_tell_friends(delta)


# The world repeats: hunters far out of the camp may be nearer on its next copy
func _here(at: Vector3, eye: Vector3) -> Vector3:
	if _hunt == null:
		return at
	var size: float = KessaraTerrainBuilder.WORLD_SIZE
	return at + Vector3(roundf((eye.x - at.x) / size), 0.0, roundf((eye.z - at.z) / size)) * size


## True while the plan moves somebody, false while they are pushed about by the Force or a blow
func leads(npc: FrontierNPC) -> bool:
	return npc._stagger_timer <= 0.0 and npc._knockback.length_squared() < 0.0001 and npc.velocity.length_squared() < 0.01


func _live(i: int, delta: float, jump: bool = false) -> void:
	var p: Dictionary = people[i]
	var npc: FrontierNPC = p["npc"]
	if not leads(npc):
		p["pushed"] = 1.5
		p["act"] = ""
		return
	var time: float = now() - _day * DayPlan.LENGTH - p["late"]
	var plan: Array = p["plan"]
	while p["piece"] < plan.size() - 1 and time >= plan[p["piece"]]["to"]:
		p["piece"] += 1
	while p["piece"] > 0 and time < plan[p["piece"]]["from"]:
		p["piece"] -= 1
	var piece: Dictionary = plan[p["piece"]]
	var walking: bool = piece["act"] == "walk"
	if piece.get("does", "") != "" and p.get("did") != piece["from"]:
		p["did"] = piece["from"]
		_hunt.happens(piece["does"], npc)

	# Somebody wants something, or stands in the way
	var faces: Vector3 = Vector3.INF
	p["held"] = maxf(0.0, p["held"] - delta)
	p["tired"] = maxf(0.0, p["tired"] - delta)
	p["friend"] = maxf(0.0, p["friend"] - delta)
	if npc.ai_state == FrontierNPC.AIState.FACE_PLAYER or npc.ai_state == FrontierNPC.AIState.REACT:
		npc._face_timer -= delta
		npc._react_timer -= delta
		if npc._face_timer <= 0.0 and npc._react_timer <= 0.0:
			npc.ai_state = FrontierNPC.AIState.IDLE_WAIT
		p["held"] = 0.3
		p["says"] = true
		faces = _home.to_local(npc._face_target_pos)
	elif p["held"] <= 0.0:
		p["says"] = false
		if walking and npc.can_talk and p["tired"] <= 0.0 and not jump:
			for h in _heroes.size():
				if _speeds[h] < 0.6 and _heroes[h].distance_to(npc.position) < 2.5 and (_heroes[h] - npc.position).dot(-npc.basis.z) > 0.0:
					p["held"] = 4.0  # waits a moment: maybe the hero wants to talk
					p["tired"] = 25.0
					p["sees"] = _heroes[h]
	if p["friend"] > 0.0:
		faces = p["sees"]
		p["held"] = maxf(p["held"], 0.05)
	elif p["held"] > 0.0 and not faces.is_finite():
		faces = p.get("sees", Vector3.INF)
	var held: bool = p["held"] > 0.0 and p["late"] < LATEST
	if piece.has("with") and people[piece["with"]]["held"] > 0.0 and people[piece["with"]]["late"] < LATEST:
		held = true  # they carry something together

	# The place the plan wants
	var goal: Vector3
	var yaw: float = npc.rotation.y
	var act: String = piece["act"]
	var hurry: float = 1.0
	if walking:
		var length: float = piece.get_or_add("length", DayPlan.length_of(piece["way"]))
		var gone: float = (time - piece["from"]) * piece.get("pace", DayPlan.PACE)
		if gone >= length:
			act = "idle"
		goal = (DayPlan.along(piece["way"], gone - 0.25) + DayPlan.along(piece["way"], gone + 0.25)) * 0.5
		goal.y = DayPlan.along(piece["way"], gone).y
		var ahead: Vector3 = DayPlan.along(piece["way"], gone + 0.5) - DayPlan.along(piece["way"], gone - 0.1)
		if Vector2(ahead.x, ahead.z).length() > 0.05:
			yaw = atan2(-ahead.x, -ahead.z)
		if piece.has("side"):
			goal += Basis(Vector3.UP, yaw) * Vector3(lerpf(piece["side"][0], piece["side"][1], clampf(gone / maxf(length, 0.1), 0.0, 1.0)), 0.0, 0.0)
		if not held and not _spot_is_free(i, piece, p, length - gone, delta):
			held = true
		if p["late"] > 0.0 and not held:
			hurry += CATCH_UP
	else:
		goal = piece["at"]
		yaw = piece["yaw"]
		if DayPlan._is_seat(act):
			# Turns round in front of the seat, sits down, and gets up again in time
			var sat: float = clampf((time - piece["from"] - TURN) / TURN, 0.0, 1.0) if piece["from"] > 0.0 else 1.0
			var up: float = clampf((piece["to"] - time) / TURN, 0.0, 1.0) if piece["to"] < DayPlan.LENGTH else 1.0
			var deep: float = smoothstep(0.0, 1.0, minf(sat, up))
			goal = (piece["step"] as Vector3).lerp(piece["at"], deep)
			if minf(sat, up) <= 0.0:
				act = "idle"

	# Late people catch up
	if held:
		p["late"] = minf(p["late"] + delta, LATEST + 1.0)
	elif p["late"] > 0.0:
		p["late"] = maxf(0.0, p["late"] - delta * (CATCH_UP if walking else 0.8))
	var sits: bool = DayPlan._is_seat(act)
	if held and not sits and act != "walk" and faces.is_finite():
		act = "talk" if p.get("says", false) else "idle"
	elif held and walking:
		act = "talk" if p.get("says", false) else "idle"
	elif held and sits and p.get("says", false) and act != "sleep":
		act = "sit_talk"
	elif act in ["talk", "sit_talk", "idle", "sit"] and not walking:
		act = _small_talk(i, piece, act, time)
	if held and not sits and faces.is_finite():
		var to: Vector3 = faces - npc.position
		if Vector2(to.x, to.z).length() > 0.3:
			yaw = atan2(-to.x, -to.z)

	# Steps aside for heroes and for people who come the other way
	var aside: float = 0.0
	if walking and not held and not jump:
		aside = _make_way(npc, Vector3(-sin(yaw), 0.0, -cos(yaw)))
	p["aside"] = move_toward(p["aside"], aside, delta * 0.9)
	goal += Basis(Vector3.UP, yaw) * Vector3(p["aside"], 0.0, 0.0) if walking else Vector3.ZERO

	goal = _here(goal, _eye)

	# Whoever was thrown about walks back
	if jump:
		npc.position = goal
		npc.rotation.y = yaw
		npc.reset_physics_interpolation()
	else:
		if p["pushed"] > 0.0:
			p["pushed"] -= delta
			if p["pushed"] <= 0.0:
				p["push"] = npc.position - goal
			npc._play_anim(&"idle")
			return
		var push: Vector3 = p["push"]
		if push != Vector3.ZERO:
			var back := Vector3(push.x, 0.0, push.z).move_toward(Vector3.ZERO, delta * 1.5)
			if back.length() > 0.05:
				act = "walk"
				yaw = atan2(push.x, push.z)
				var floor_y: float = _floor(goal + back)
				p["push"] = Vector3(back.x, floor_y - goal.y, back.z)
			else:
				p["push"] = Vector3.ZERO
		npc.position = goal + p["push"]
		npc.rotation.y = lerp_angle(npc.rotation.y, yaw, 1.0 - exp(-7.0 * delta))
	var clip: String = act
	var load_name: String = piece["load"]
	if piece.has("clip"):
		clip = piece["clip"] if act == "walk" else ("pole" if piece["clip"] == "pole_walk" else ("rifle" if act == "idle" else act))
	if piece.has("prey") and not _hunt.caught:
		clip = "rifle_walk" if act == "walk" else "rifle"
		load_name = ""
	_show(p, clip, load_name, hurry * piece.get("pace", DayPlan.PACE))


# The height of the floor under a place, from where somebody stands
func _floor(at: Vector3) -> float:
	var from: Vector3 = _home.to_global(at + Vector3.UP * 1.2)
	var hit: Dictionary = (_home as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 7.0, 1))
	return _home.to_local(hit["position"]).y if not hit.is_empty() else at.y


# The spot somebody walks to may still be taken by a person who was held up: then they wait, but not for ever
func _spot_is_free(i: int, piece: Dictionary, p: Dictionary, left: float, delta: float) -> bool:
	if left > 1.6 or left < 0.9 or p["waits"] > 12.0:
		p["waits"] = 0.0 if left > 1.6 else p["waits"]
		return true
	var goal: Vector3 = (piece["way"] as PackedVector3Array)[-1]
	for k in people.size():
		if k != i and (people[k]["npc"] as FrontierNPC).position.distance_to(goal) < 0.5:
			p["waits"] += delta
			return false
	return true


# Of people who stand together one talks at a time; somebody alone just stands
func _small_talk(i: int, piece: Dictionary, act: String, time: float) -> String:
	var turn: int = hash(int((time + _rhythm(piece)) / 4.5))
	if act == "talk":
		var there: int = 0
		for k in people.size():
			if k != i and (people[k]["npc"] as FrontierNPC).position.distance_to(people[i]["npc"].position) < 2.0:
				there += 1
		return "talk" if there > 0 and turn % int(piece["of"]) == int(piece["who"]) else "idle"
	if act == "idle" and i % 2 == 0 and turn % 5 == 0:
		return "look"
	return act


static func _rhythm(piece: Dictionary) -> float:
	return fposmod(float(piece["to"]), 4.5)  # the same for all who talk there


func _make_way(npc: FrontierNPC, ahead: Vector3) -> float:
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	var others: Array[Vector3] = _heroes.duplicate()
	for p in people:
		if p["npc"] != npc:
			others.append((p["npc"] as FrontierNPC).position)
	for at in others:
		var to: Vector3 = at - npc.position
		if absf(to.y) < 1.5 and to.dot(ahead) > -0.3 and to.dot(ahead) < 2.4 and absf(to.dot(right)) < 0.9:
			var side: float = 1.0 if to.dot(right) < 0.15 else -1.0
			for s: float in [side, -side]:
				var from: Vector3 = npc.global_position + Vector3.UP * 0.7
				if npc.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + _home.global_basis * (right + ahead * 0.4) * 1.05 * s, 1)).is_empty():
					return 0.65 * s
	return 0.0


func _show(p: Dictionary, act: String, load_name: String, pace: float) -> void:
	var npc: FrontierNPC = p["npc"]
	var clip: String = act
	if load_name != "":
		clip = "carry_walk" if act.ends_with("walk") else "carry"
	if p["act"] != clip + load_name:
		p["act"] = clip + load_name
		PeopleClips.hold(npc.model_root, clip, load_name)
		npc.anim_player.play(PeopleClips.clip_of(clip), 0.35)
		if not CLIP_SPEED.has(clip) and not clip in PeopleClips.ONCE:
			npc.anim_player.seek(fposmod(hash(npc.display_name) * 0.01, npc.anim_player.current_animation_length))
	npc.anim_player.speed_scale = pace / CLIP_SPEED[clip] if CLIP_SPEED.has(clip) else 1.0


# ---------------------------------------------------------------- co-op
func _tell_friends(delta: float) -> void:
	_send += delta
	if _send < SEND_EVERY or not HolonetNet.is_online_coop():
		return
	_send = 0.0
	for i in people.size():
		var p: Dictionary = people[i]
		if p["held"] > 0.0 and p["friend"] <= 0.0 or p.get("told", false):
			p["told"] = p["held"] > 0.0 and p["friend"] <= 0.0
			var sees: Vector3 = _home.to_local((p["npc"] as FrontierNPC)._face_target_pos) if p.get("says", false) else p.get("sees", Vector3.ZERO)
			HolonetNet.send_world(&"life", [place, i, p["late"], p["told"], p.get("says", false), sees], not p["told"])


## Somebody was pushed by the hero of this game: friends see it too
func tell_push(npc: FrontierNPC, impulse: Vector3) -> void:
	HolonetNet.send_world(&"life_push", [place, _index(npc), impulse], true)


func _index(npc: FrontierNPC) -> int:
	for i in people.size():
		if people[i]["npc"] == npc:
			return i
	return -1


func _teach_clock() -> void:
	if not HolonetNet.is_online_coop():
		if _taught_at > 0.0:
			clock_shift = 0.0
			_taught_at = -100.0
		return
	var t: float = Time.get_ticks_msec() * 0.001
	if t - _taught_at < 10.0:
		return
	_taught_at = t
	if HolonetNet.current_room_peers.keys().all(func(pid: int) -> bool: return pid > multiplayer.get_unique_id()):
		clock_shift = 0.0
		HolonetNet.send_world(&"life_clock", Time.get_unix_time_from_system(), true)


func _on_news(peer_id: int, kind: StringName, data: Variant) -> void:
	if kind == &"life_clock" and peer_id < multiplayer.get_unique_id():
		clock_shift = float(data) - Time.get_unix_time_from_system()
	elif kind in [&"life", &"life_push"] and data[0] == place and int(data[1]) >= 0 and int(data[1]) < people.size():
		var p: Dictionary = people[data[1]]
		if kind == &"life_push":
			(p["npc"] as FrontierNPC)._knockback += data[2]
			return
		p["late"] = clampf(data[2], 0.0, LATEST)
		p["friend"] = 0.8 if data[3] else 0.0
		p["says"] = data[4]
		p["sees"] = data[5]
