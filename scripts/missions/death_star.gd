class_name DeathStar
extends Node3D

# Everything of "The Death Star Approaches" that no other mission has: when the station is there at all, the two ways to its
# overbridge, the helm, the superlaser, the hunt through the corridors and the explosion. Owned by MissionDirector.
#
# The station is there while this hero's mission (or a friend's) has brought it. Its place follows from the mission's progress,
# so nothing has to be saved: steering moves it along COURSE, see UnifiedSpaceSector.move_station().
# Positions are relative to the host model death_star_interior.glb: y 0 is the deck of Bay 327, -Z leads to the overbridge.
#
# Co-op: every game tells once a second what it knows ("ds1"), at the helm five times a second. One steers, the others defend.

const MID := "q_death_star"
enum Step { CODES, WINGS, DOCK, INSIDE, BRIDGE, STEER, OVERLOAD, ESCAPE }

const COURSE := Vector3(2600.0, 0.0, 3600.0)  # how far the helm moves the station in the end
const DRIFT: float = 95.0  # m/s at most, so that Virelia glides past the window instead of jumping
const HELM_SECS: float = 10.0  # good steering for each tenth of the way
const WAVES: Array[int] = [1, 4, 7]  # troopers storm the bridge at these tenths
const FIRST_SHOT: float = 65.0  # even the best pilot sees it fire once
const NEXT_SHOT: float = 85.0
const BEAM_SECS: float = 5.0
const QUIET: int = 6000  # msec without news from a friend
const HELM_FEET := Vector3(0.0, 6.0 - HeroAnimator.SIT_HEIGHT, -115.6)
const SHAFT_EDGE := Vector3(47.0, 0.4, -75.0)
# Light_<room>_<number> in the model: colour, energy, range
const LAMPS: Dictionary = {
	"Bay": [Color(0.90, 0.94, 1.0), 4.2, 24.0], "Corridor": [Color(0.88, 0.93, 1.0), 1.8, 12.0], "Hall": [Color(0.86, 0.92, 1.0), 2.4, 17.0],
	"Bridge": [Color(0.78, 0.88, 1.0), 2.0, 17.0], "ReactorCorridor": [Color(1.0, 0.3, 0.2), 2.0, 12.0], "Reactor": [Color(0.7, 0.92, 1.0), 2.6, 24.0],
	"Pipe": [Color(1.0, 0.74, 0.42), 1.3, 8.5],
}
# What the glossy floors mirror: middle and size of each room, and from where it is seen (the reactor's middle is the core)
const MIRRORS: Array = [
	[Vector3(0, 9, 0), Vector3(50, 22, 52)], [Vector3(-13, 2.6, -45), Vector3(9, 5.6, 40)], [Vector3(0, 4.5, -75), Vector3(41, 10, 21)],
	[Vector3(0, 9.5, -111), Vector3(37, 12, 30)], [Vector3(32, 2.5, -75), Vector3(25, 6, 7)], [Vector3(72, 6, -75), Vector3(58, 60, 58), Vector3(-17, -3, 0)],
]
const FILL := Color(0.44, 0.36, 0.84)  # the world's own second light in space
const ROOM_LIGHT := Color(0.70, 0.75, 0.82)
const ROOM_ENERGY: float = 0.55
const LAMPS_ON: int = 7
const BLAST_SECS: float = 9.5

static var now: DeathStar

var dir: MissionDirector
var world: Node
var open_ways: Dictionary = {}  # "door" and/or "vent"
var at_helm: bool = false
var needle := Vector2.ZERO
var laser_t: float = FIRST_SHOT

var _friends: Dictionary = {}  # peer id -> {"here", "gone", "helm", "in", "at" (msec)}
var _needle_v := Vector2.ZERO
var _part: float = 0.0  # of the current tenth
var _tell_t: float = 0.0
var _waves_done: int = -1
var _pulls: float = 0.0
var _cam: Camera3D
var _dial: HelmDial
var _was_step: int = -1
var _blast_until: int = 0  # msec: a station that leaves before this moment is blown up
var _blast: DeathStarBlast
var _sky: Node3D
var _vader: DarthVaderBoss
var _lamps: Array = []  # [light, its full energy, hangs in the air pipe]
var _dressed: Node3D  # the host whose lamps and movable parts are set up
var _core: StandardMaterial3D
var _field: MeshInstance3D
var _beam: Node3D
var _light: String = ""


func _init(a_dir: MissionDirector) -> void:
	dir = a_dir
	world = a_dir.world
	name = "DeathStar"


func _ready() -> void:
	now = self
	UnifiedSpaceSector.station_here = false
	HolonetNet.world_received.connect(_on_news)
	HolonetNet.peer_left_room.connect(func(pid: int) -> void: _friends.erase(pid))


func _exit_tree() -> void:
	if now == self:
		now = null
		UnifiedSpaceSector.station_here = false


# ---------------------------------------------------------------- is it there, and where

func mission() -> Dictionary:
	return MissionManager.find_active(world._hero.stats, MID)


## The step of this hero's mission, -1 when they don't have it or are done with it
func step() -> int:
	var m: Dictionary = mission()
	return MissionManager.current_step(m) if not m.is_empty() else -1


## 0 = on target, 1 = as far away as the helm brings it
func steered() -> float:
	var s: int = step()
	var own: float = 0.0
	if s == Step.STEER:
		own = (float(mission()["steps"][s].get("progress", 0)) + _part) / _tenths()
	elif s > Step.STEER:
		own = 1.0
	for f: Dictionary in _friends.values():
		if f["here"]:
			own = maxf(own, f["gone"])
	return clampf(own, 0.0, 1.0)


func _tenths() -> float:
	return float(mission()["steps"][Step.STEER].get("target", 10))


func _process(delta: float) -> void:
	if world._hero == null or world._hero.get("stats") == null or world._unified_space == null:
		return
	_tell_t -= delta
	if _tell_t <= 0.0:
		_tell()
	for pid: int in _friends.keys():
		if Time.get_ticks_msec() - int(_friends[pid]["at"]) > QUIET:
			_friends.erase(pid)
	var s: int = step()
	if s < Step.INSIDE:
		open_ways.clear()
	if s != _was_step:
		if s == -1 and _was_step == Step.ESCAPE and bool(mission().get("ready_to_claim", false)):
			_blast_until = Time.get_ticks_msec() + 3000
			HolonetNet.send_world(&"ds1_blast", 0, true)
		_was_step = s
	if at_helm and s != Step.STEER:
		leave_helm()
	_keep_station(s >= Step.WINGS or _friends.values().any(func(f: Dictionary) -> bool: return f["here"]), delta)
	_keep_sky()
	_light_inside()
	_warn_once()


func _keep_station(wanted: bool, delta: float) -> void:
	var sector: UnifiedSpaceSector = world._unified_space
	if _blast != null:
		return  # it goes in the middle of the explosion
	if wanted and not UnifiedSpaceSector.station_here:
		sector.show_station(true)
		sector.move_station(steered() * COURSE, _is_close())
		_close_bay()
		if step() == Step.WINGS:
			GameEvents.request_shake.emit(0.3)
			AudioDirector.play_sfx("hyperspace_jump", -4.0, 0.0, 0.5)
			dir.say("Holonet Priority Alert", "It is here. DS-1 came out of hyperspace beside Virelia, and its dish is turning towards the moon. Take a ship into space and jump to it from the galaxy map!", true)
	elif not wanted and UnifiedSpaceSector.station_here:
		if Time.get_ticks_msec() < _blast_until:
			_blow_up()
		elif dir.docked == null or dir.docked.mid != MID:
			vanish()
	if UnifiedSpaceSector.station_here:
		var to: Vector3 = steered() * COURSE
		sector.move_station(sector.station_shift.move_toward(to, DRIFT * delta) if _is_close() else to, _is_close())
		_field.visible = _run() == null


func vanish() -> void:
	var sector: UnifiedSpaceSector = world._unified_space
	sector.show_station(false)
	sector.move_station(Vector3.ZERO, false)
	_part = 0.0
	laser_t = FIRST_SHOT
	_waves_done = -1


# The news when the mission can be taken for the first time
func _warn_once() -> void:
	var st: HeroStats = world._hero.stats
	if _tell_t < 0.95 or st.seen_studio_guides.has("ds1_news") or not MissionManager.is_mission_completed(st, "q_venator_coup") or world._intro_cutscene.is_playing():
		return
	st.seen_studio_guides.append("ds1_news")
	if mission().is_empty() and not MissionManager.is_mission_completed(st, MID):
		dir.say("Holonet Priority Alert", "To everyone who can hear this: a battle station the size of a moon is moving into Wild Space. Its course ends at Virelia. We need you at a Mission Table.")


func _is_close() -> bool:
	return world._in_orbit_view and _centre().distance_to(dir._observer()) < UnifiedSpaceSector.STATION_REACH


func _centre() -> Vector3:
	return world._unified_space.get_body_local_pos("death_star")


func _run() -> MissionDirector.Run:
	return dir.runs.get(MID)


# Friends without the mission find Bay 327 behind its closed force field
func _close_bay() -> void:
	if is_instance_valid(_field):
		return
	_field = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(46.0, 18.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/bay_field.gdshader")
	quad.material = m
	_field.mesh = quad
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(46.0, 18.0, 0.6)
	body.add_child(shape)
	_field.add_child(body)
	world._unified_space._body_nodes["death_star"].add_child(_field)
	_field.position = bay_offset() + Vector3(0.0, 7.0, 25.6)
	_field.visibility_changed.connect(func() -> void: shape.set_deferred("disabled", not _field.visible))


## From the middle of the station to the deck of its bay
static func bay_offset() -> Vector3:
	return (UnifiedSpaceSector.SECTOR_BODIES["death_star"]["orbit_arrival_vertical"] as Vector3) + (MissionScenarios.SCENARIOS[MID]["offset"] as Vector3)


# ---------------------------------------------------------------- co-op

func _tell() -> void:
	_tell_t = 0.2 if at_helm else 1.0
	if HolonetNet.is_online_coop():
		var s: int = step()
		HolonetNet.send_world(&"ds1", [s, steered() if s >= Step.STEER else 0.0, at_helm, dir.docked != null and dir.docked.mid == MID, open_ways.keys()])


func _on_news(pid: int, kind: StringName, data: Variant) -> void:
	match kind:
		&"ds1":
			_friends[pid] = {"here": int(data[0]) >= Step.WINGS, "gone": float(data[1]), "helm": bool(data[2]), "in": bool(data[3]), "at": Time.get_ticks_msec()}
			if step() >= Step.INSIDE:
				for way: String in data[4]:
					_open(way)
		&"ds1_fire":
			if step() == Step.STEER or UnifiedSpaceSector.station_here:
				_fire()
		&"ds1_blast":
			_friends.erase(pid)
			_blast_until = Time.get_ticks_msec() + 3000


func friend_at_helm() -> bool:
	return _friends.values().any(func(f: Dictionary) -> bool: return f["helm"])


func _friends_inside() -> bool:
	return _friends.values().any(func(f: Dictionary) -> bool: return f["in"])


# ---------------------------------------------------------------- the inside

# Called every tick of the mission's run, whatever its step
func tick(run: MissionDirector.Run, delta: float) -> void:
	if run.host == null or not is_instance_valid(run.host):
		return
	if _dressed != run.host:
		_dress(run.host)
	if run.step > Step.INSIDE and not open_ways.has("door"):
		_open("door", false)
	for way: String in open_ways:
		_show_open(run.host, way)
	var fan := _part_of(run.host, "PipeFan")
	if fan != null:
		if fan.has_meta("aside"):
			pass
		elif fan.global_position.distance_to(world._hero.global_position) < 3.0:  # on a hinge, so that the hero fits through
			fan.set_meta("aside", true)
			AudioDirector.play_sfx_3d("sfoil_actuate", fan.global_position, -8.0, 0.0, 20.0)
			var tw := fan.create_tween().set_parallel(true)
			tw.tween_property(fan, "rotation", Vector3(0.0, PI * 0.5, 0.0), 0.5)
			tw.tween_property(fan, "position", fan.position + Vector3(-0.66, 0.0, 0.66), 0.5)
		else:
			fan.rotate_object_local(Vector3.BACK, delta * 2.2)
	_beat_core(run)
	_light_lamps(run.host, delta)
	if dir.docked != run:
		return
	var hero: Node3D = world._hero
	if world._player_mode == "foot" and run.host.to_local(hero.global_position).y < -10.0:
		hero.global_position = run.host.to_global(SHAFT_EDGE)
		hero.velocity = Vector3.ZERO
		hero.health.take_damage(25.0, false, hero.global_position, "fall")
		dir._flash()
	if run.live and run.step == Step.ESCAPE:
		_keep_vader(run)


func _part_of(host: Node3D, part: String) -> Node3D:
	return host.find_child(part, true, false) as Node3D


# The model brings its lamps as empties called Light_<colour>_<number>
func _dress(host: Node3D) -> void:
	_dressed = host
	_lamps.clear()
	for lamp: Node3D in host.find_children("Light_*", "Node3D", true, false):
		if lamp is OmniLight3D:
			continue
		var l := OmniLight3D.new()
		var room: Array = LAMPS[str(lamp.name).split("_")[1]]
		l.light_color = room[0]
		l.light_energy = 0.0
		l.omni_range = room[2]
		l.omni_attenuation = 1.1
		l.light_specular = 0.4
		lamp.add_child(l)
		_lamps.append([l, room[1], lamp.name.begins_with("Light_Pipe")])
	get_tree().create_timer(1.0).timeout.connect(_hang_mirrors.bind(host))  # the lamps have to burn first
	var core := _part_of(host, "ReactorCore") as MeshInstance3D
	_core = null
	if core != null:
		for i in core.mesh.get_surface_count():
			if core.mesh.surface_get_material(i) is StandardMaterial3D and str(core.mesh.surface_get_material(i).resource_name).contains("DsCore"):
				_core = core.mesh.surface_get_material(i).duplicate()
				core.set_surface_override_material(i, _core)
	for way: String in open_ways:
		_show_open(host, way, true)


func _hang_mirrors(host: Node3D) -> void:
	if not is_instance_valid(host):
		return
	for m: Array in MIRRORS:
		var p := ReflectionProbe.new()
		p.position = m[0]
		p.size = m[1]
		if m.size() > 2:
			p.origin_offset = m[2]
		p.interior = true
		p.box_projection = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = ROOM_LIGHT
		p.ambient_color_energy = ROOM_ENERGY
		p.max_distance = 80.0
		host.add_child(p)


# A big room takes only eight lights at once, so the nearest ones shine and the others fade out
func _light_lamps(host: Node3D, delta: float) -> void:
	var cam: Camera3D = host.get_viewport().get_camera_3d()
	if cam == null or _lamps.is_empty():
		return
	var eye: Vector3 = cam.global_position
	var at: Vector3 = host.to_local(eye)
	var in_pipe: bool = at.z < -13.0 and at.x < (-18.3 if at.z < -86.0 else -22.3)
	_lamps.sort_custom(func(a: Array, b: Array) -> bool: return a[0].global_position.distance_squared_to(eye) < b[0].global_position.distance_squared_to(eye))
	var left: int = LAMPS_ON
	for lamp: Array in _lamps:
		var on: bool = left > 0 and lamp[2] == in_pipe
		left -= int(on)
		var l: OmniLight3D = lamp[0]
		l.light_energy = move_toward(l.light_energy, lamp[1] if on else 0.0, delta * lamp[1] * 2.5)
		l.visible = l.light_energy > 0.0


func _beat_core(run: MissionDirector.Run) -> void:
	if _core == null:
		return
	var broken: float = 0.0
	if run.step == Step.OVERLOAD:
		broken = float(dir._step_progress(run)) / 3.0
	elif run.step > Step.OVERLOAD or run.step < 0:
		broken = 1.0
	var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * lerpf(1.6, 9.0, broken))
	_core.emission = Color(0.35, 0.95, 0.75).lerp(Color(1.0, 0.3, 0.1), broken)
	_core.emission_energy_multiplier = lerpf(1.6, 3.2, broken) + beat * lerpf(0.4, 3.0, broken)


# No sun shines through the hull, the rooms have their own soft light, and the grey station stays grey under any planet's sun
func _light_inside() -> void:
	var inside: bool = dir.docked != null and dir.docked.mid == MID and is_instance_valid(dir.docked.host)
	var eye: Camera3D = world.get_viewport().get_camera_3d()
	var near: bool = _blast != null or UnifiedSpaceSector.station_here and eye != null and world._in_orbit_view \
			and world._unified_space.get_body_distance("death_star", eye.global_position) < 6000.0
	var want: String = ("inside" if inside else ("near" if near else "")) + world._light_planet
	if want == _light:
		return
	_light = want
	world._set_planet_light(world._light_planet)
	for l: DirectionalLight3D in [world._sun_light, world._fill_light, world._kessara_fill]:
		if l != null:
			l.light_cull_mask = 0 if inside else 0xFFFFFFFF
	var env: Environment = world._world_env
	world._fill_light.light_color = Color(0.45, 0.55, 0.75) if near else FILL
	if inside:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = ROOM_LIGHT
		env.ambient_light_energy = ROOM_ENERGY
	elif near:
		world._sun_light.light_color = Color(1.0, 0.95, 0.88)


# ---------------------------------------------------------------- two ways in

## Something of this mission was used. True when that is all there is to do.
func use(run: MissionDirector.Run, p: Dictionary) -> bool:
	match str(p["kind"]):
		"infiltrate":
			p["done"] = true
			var way: String = p["def"]["way"]
			if way == "door":
				_blast_door(run)
			else:
				_open("vent")
				GameEvents.toast_message.emit("The grate is off. Crouch and crawl, nobody will hear you.")
			return true
		"steer":
			take_helm()
			return true
	return false


func _blast_door(run: MissionDirector.Run) -> void:
	var at: Vector3 = run.host.to_global(Vector3(-13.0, 1.6, -24.6))
	GameEvents.toast_message.emit("Charge set. Step back!")
	for i in 3:
		get_tree().create_timer(0.7 * i).timeout.connect(AudioDirector.play_sfx_3d.bind("torpedo_lock", at, 0.0, 0.0, 60.0))
	get_tree().create_timer(2.2).timeout.connect(func() -> void:
		if is_instance_valid(run.host):
			_open("door"))


func _open(way: String, loud: bool = true) -> void:
	if open_ways.has(way):
		return
	open_ways[way] = true
	_tell_t = 0.0
	var run: MissionDirector.Run = _run()
	if run == null or not is_instance_valid(run.host):
		return
	for p: Dictionary in run.points:
		if str(p["def"].get("way", "")) == way:
			p["done"] = true
	if way != "door" or not loud:
		AudioDirector.play_sfx_3d("sfoil_actuate", run.host.to_global(Vector3(-22.0, 1.0, -15.0)), -4.0, 0.1, 40.0)
		return
	var at: Vector3 = run.host.to_global(Vector3(-13.0, 2.0, -25.0))
	VehicleCrashFX.spawn_impact_vfx(world, at, "catastrophic")
	AudioDirector.play_sfx_3d("ship_explosion", at, 2.0, 0.0, 120.0)
	GameEvents.request_shake.emit(0.5)
	var hero: Node3D = world._hero
	if hero.global_position.distance_to(at) < 5.0:
		hero.health.take_damage(20.0, false, at, "explosion")
	alarm(run)
	dir.say("Station Alarm", "Blast door breach behind Bay 327. All squads to the command corridor.", true, MID, Step.INSIDE)


# Everybody who is there comes for the hero
func alarm(run: MissionDirector.Run) -> void:
	for n: Variant in run.spawned:
		if is_instance_valid(n) and n is FrontierNPC and not n.health_is_gone():
			n.hunter = true


func _show_open(host: Node3D, way: String, at_once: bool = false) -> void:
	for part: String in (["DoorA"] if way == "door" else ["VentGrateIn", "VentGrateOut"]):
		var n := _part_of(host, part)
		if n == null or n.has_meta("open"):
			continue
		n.set_meta("open", true)
		world._set_subtree_collision(n, false)
		if at_once:
			n.visible = false
			continue
		var tw := n.create_tween()
		if way == "door":
			tw.tween_property(n, "position:z", n.position.z - 5.0, 0.35).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(n, "rotation:x", n.rotation.x - PI * 0.5, 0.55).set_trans(Tween.TRANS_BOUNCE)
			tw.parallel().tween_property(n, "position:y", n.position.y + 0.15, 0.5)
			tw.tween_property(n, "position:y", n.position.y - 0.6, 1.2).set_delay(2.0)
			tw.tween_property(n, "visible", false, 0.0)
		else:
			tw.tween_property(n, "position:y", n.position.y - 1.1, 0.4).set_trans(Tween.TRANS_BOUNCE)
			tw.tween_property(n, "visible", false, 0.0).set_delay(0.3)


## Where somebody at "from" has to walk next to get to "to", both in the world
func next_point(from: Vector3, to: Vector3) -> Vector3:
	var run: MissionDirector.Run = _run()
	if run == null or not is_instance_valid(run.host):
		return to
	var a: Vector3 = run.host.to_local(from)
	var za: int = _room_of(a)
	var zb: int = _room_of(run.host.to_local(to))
	if za == zb:
		return to
	var p: Vector3
	match za:
		0:
			p = Vector3(-13.0, 0.0, -28.0) if absf(a.x + 13.0) < 1.5 else Vector3(-13.0, 0.0, -22.5)
		1:
			p = Vector3(-13.0, 0.0, -22.0 if zb == 0 else -68.0)
		2:
			if zb == 3:
				p = Vector3(0.0, 0.0, -88.0) if absf(a.x) < 2.0 else Vector3(0.0, 0.0, -83.0)
			elif zb == 4:
				p = Vector3(24.0, 0.0, -75.0) if absf(a.z + 75.0) < 1.8 else Vector3(17.5, 0.0, -75.0)
			else:
				p = Vector3(-13.0, 0.0, -62.0) if absf(a.x + 13.0) < 2.0 else Vector3(-13.0, 0.0, -68.0)
		3:
			p = Vector3(0.0, 0.0, -82.0) if absf(a.x) < 2.5 else Vector3(0.0, 0.0, -100.0)
		_:
			p = Vector3(17.0, 0.0, -75.0)
	return run.host.to_global(p)


# 0 bay, 1 corridor, 2 hall, 3 ramp and overbridge, 4 reactor
func _room_of(p: Vector3) -> int:
	if p.z > -25.0:
		return 0
	if p.x > 20.0 and p.z < -60.0 and p.z > -92.0:
		return 4
	return 1 if p.z > -65.0 else (2 if p.z > -85.0 else 3)


func tick_infiltrate(run: MissionDirector.Run) -> void:
	if world._player_mode != "foot" or dir.docked != run:
		return
	var p: Vector3 = run.host.to_local(world._hero.global_position)
	if p.z < -84.0 and absf(p.x) < 21.0 or p.z < -103.0:
		dir._progress(run)


# Who came with a bang is expected, who came through the pipe is not
func after_spawn(run: MissionDirector.Run) -> void:
	if run.step == Step.BRIDGE and open_ways.has("door"):
		alarm(run)


# ---------------------------------------------------------------- the helm

func take_helm() -> void:
	var run: MissionDirector.Run = _run()
	if at_helm or run == null:
		return
	if friend_at_helm():
		GameEvents.toast_message.emit("Your friend has the helm. Keep the troopers away from them!")
		return
	at_helm = true
	_tell_t = 0.0
	needle = Vector2.ZERO
	_needle_v = Vector2.ZERO
	var hero: Node3D = world._hero
	hero.studio_open = true
	hero.velocity = Vector3.ZERO
	hero.set_physics_process(false)
	hero._climb_weapon_holstered = true
	hero._sync_weapon_visibility()
	hero.health.damaged.connect(_on_hurt)
	hero.health.died.connect(leave_helm)
	_cam = Camera3D.new()
	_cam.cull_mask = (1 << 0) | (1 << 2)
	_cam.fov = 68.0
	_cam.near = 0.05
	_cam.far = 60000.0
	run.host.add_child(_cam)
	_cam.position = Vector3(2.3, 7.55, -113.5)
	_cam.look_at(run.host.to_global(Vector3(-1.2, 6.0, -122.0)))
	_cam.current = true
	_dial = HelmDial.new()
	_dial.station = self
	dir._layer.add_child(_dial)
	AudioDirector.play_sfx("sfoil_actuate", -6.0, 0.0, 0.8)


func leave_helm() -> void:
	if not at_helm:
		return
	at_helm = false
	_tell_t = 0.0
	var hero: Node3D = world._hero
	hero.health.damaged.disconnect(_on_hurt)
	hero.health.died.disconnect(leave_helm)
	hero.animator.set_sitting(&"")
	hero._climb_weapon_holstered = false
	hero._sync_weapon_visibility()
	hero.studio_open = false
	hero.set_physics_process(true)
	_cam.queue_free()
	_dial.queue_free()
	var run: MissionDirector.Run = _run()
	if run != null and is_instance_valid(run.host):
		hero.global_position = run.host.to_global(Vector3(1.9, 5.7, -114.6))
		hero.reset_physics_interpolation()
	if not hero.is_downed:
		hero.sync_camera_preference()


func _on_hurt(_amount: int, _crit: bool, _pos: Vector3, _src: String) -> void:
	_needle_v += Vector2.from_angle(randf() * TAU) * 0.5
	GameEvents.request_shake.emit(0.25)


func _unhandled_input(event: InputEvent) -> void:
	if at_helm and (event.is_action_pressed("interact") or event.is_action_pressed("jump")) and not event.is_echo() and not world._modal_backdrop.visible:
		get_viewport().set_input_as_handled()
		leave_helm()


func tick_steer(run: MissionDirector.Run, delta: float) -> void:
	if dir.docked != run:
		if at_helm:
			leave_helm()
		return
	if at_helm:
		_hold_seat(run)
		if not world._intro_cutscene.is_playing():
			_tick_needle(run, delta)
	var tenth: int = dir._step_progress(run)
	for i in WAVES.size():
		if tenth >= WAVES[i] and _waves_done < i:
			_waves_done = i
			if i == WAVES.size() - 1 or tenth < WAVES[i + 1]:  # not the ones a friend has fought long ago
				_storm(run, "w%d" % i, 3 + i)
				dir.say("Bridge Speaker", ["Intruders have the overbridge! Retake the helm!", "They are still up there? Send the heavy squad!", "Every trooper on this deck, up the ramp. Now!"][i], true, MID, Step.STEER)
	if tenth > 0 or _part > 0.0 or friend_at_helm():
		laser_t -= delta
		if laser_t <= 0.0:
			_fire()
			HolonetNet.send_world(&"ds1_fire", 0, true)


func _hold_seat(run: MissionDirector.Run) -> void:
	var hero: Node3D = world._hero
	hero.global_position = run.host.to_global(HELM_FEET)
	hero.global_basis = run.host.global_basis
	hero.velocity = Vector3.ZERO
	hero.animator.set_sitting(&"seated", 0.5)
	hero.animator.update_locomotion(&"idle_unarmed")
	if get_viewport().get_camera_3d() != _cam and not world._intro_cutscene.is_playing():
		_cam.current = true


# A station the size of a moon does not want to turn: the needle drifts off, the move keys pull it back into the green ring
func _tick_needle(run: MissionDirector.Run, delta: float) -> void:
	_pulls += delta
	var far: float = (float(dir._step_progress(run)) + _part) / _tenths()
	var drag := Vector2(sin(_pulls * 0.71) + 0.6 * sin(_pulls * 1.63 + 1.0), cos(_pulls * 0.57) + 0.6 * sin(_pulls * 1.37)) * lerpf(0.42, 0.85, far)
	var push: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_needle_v += (drag + push * 2.1 - _needle_v * 1.5) * delta
	needle += _needle_v * delta
	if needle.length() > 1.0:
		needle = needle.normalized()
		_needle_v = Vector2.ZERO
	_part += delta / HELM_SECS * pace()
	if _part >= 1.0:
		_part = 0.0
		dir._progress(run)


## How well the station follows right now
func pace() -> float:
	var off: float = needle.length()
	return 1.0 if off < HelmDial.GREEN else (0.35 if off < HelmDial.YELLOW else 0.0)


func _storm(run: MissionDirector.Run, key: String, count: int) -> void:
	var before: int = run.foes.size()
	while dir._take_foe(run, key, false):
		pass
	if run.foes.size() > before:
		return
	var d := {"kind": "heavy" if count > 4 else "trooper", "hp": 0.9}
	for i in count:
		dir._spawn_foe(run, d, Vector3(-4.0 + 8.0 * float(i) / maxf(1.0, count - 1), 0.3, -81.0 - float(i % 2) * 1.6), false, true, key)


func helm_info() -> String:
	var shot: String = "  ·  superlaser fires in %d s" % int(ceil(laser_t)) if laser_t < FIRST_SHOT else ""
	if at_helm or friend_at_helm():
		return "Steered %d%%%s" % [int(steered() * 100.0), shot]
	return "Take the helm%s" % shot


# ---------------------------------------------------------------- the superlaser

# It always misses: by then the station has been pushed off its aim, and Virelia is never lost. The garrison gets angrier.
func _fire() -> void:
	laser_t = NEXT_SHOT
	if not world._in_orbit_view or not UnifiedSpaceSector.station_here:
		return
	var moon: Vector3 = world._unified_space.get_body_local_pos("virelia")
	var holder: Node3D = world._unified_space._body_nodes["death_star"]
	if is_instance_valid(_beam):
		_beam.queue_free()
	_beam = Superlaser.new()
	holder.add_child(_beam)
	var from: Vector3 = _beam.place(holder)
	var to: Vector3 = moon - from
	var side: Vector3 = to.cross(Vector3.UP).normalized()
	_beam.fire(from, to + side * 920.0 * 1.45 + Vector3.UP * 260.0, BEAM_SECS)
	AudioDirector.play_sfx("force_push", 2.0, 0.0, 0.35)
	get_tree().create_timer(1.4).timeout.connect(func() -> void:
		AudioDirector.play_sfx("ship_explosion", 1.0, 0.0, 0.45)
		GameEvents.request_shake.emit(0.9))
	if at_helm:
		_needle_v += Vector2.from_angle(randf() * TAU) * 1.4
	var run: MissionDirector.Run = _run()
	if run != null and run.step == Step.STEER and dir.docked == run:
		dir.say("Holonet Priority Alert", "It fired, and it missed! You have pushed it off its aim. It is charging again, keep steering!", true, MID, Step.STEER)
		_storm(run, "shot%d" % dir._step_progress(run), 2)


# ---------------------------------------------------------------- the way out

func _keep_vader(run: MissionDirector.Run) -> void:
	if is_instance_valid(_vader):
		_vader.waiting = dir._scene_due(run) or world._intro_cutscene.is_playing()
		return
	_vader = FightSync.take(dir._foe_key(run, "vader"), run.host) as DarthVaderBoss
	var joined: bool = _vader != null
	if not joined:
		_vader = DarthVaderBoss.new()
		_vader.hunter = true
		_vader.waiting = true
		run.host.add_child(_vader)
		_vader.position = Vector3(0.0, 0.2, -84.0)
	_vader.said.connect(func(line: String) -> void: dir.say("Darth Vader", line, true))
	run.spawned.append(_vader)
	if not joined:
		dir._share(run, _vader, "vader")


## Outside and far enough away. In co-op the station waits until the last friend is out, as long as the reactor holds.
func may_blow(run: MissionDirector.Run) -> bool:
	return not _friends_inside() or run.timer <= 0.0


func _blow_up() -> void:
	if dir.docked != null and dir.docked.mid == MID:  # the reactor did not wait for them
		world._enter_pilot_mode(dir._docked_ship)
	var hull: Node3D = world._unified_space._body_nodes["death_star"]
	var near: bool = world._in_orbit_view and world._player_mode == "pilot" and _centre().distance_to(dir._observer()) < 9000.0
	if near:
		var ship: Node3D = world._controlled_ship
		var away: Vector3 = (ship.global_position - _centre())
		if away.length() < 2300.0:
			ship.global_position = _centre() + away.normalized() * 2300.0
			ship.reset_physics_interpolation()
	_blast = DeathStarBlast.new()
	hull.get_parent().add_child(_blast)
	_blast.position = hull.position
	_blast.start(float(UnifiedSpaceSector.SECTOR_BODIES["death_star"]["radius"]), func() -> void: vanish())
	_blast.tree_exited.connect(func() -> void:
		_blast = null
		vanish())
	if near:
		var c: Vector3 = _centre()
		var back: Vector3 = (world._controlled_ship.global_position - c).normalized()
		var side: Vector3 = back.cross(Vector3.UP).normalized()
		dir.play_scene([
			{"from_pos": c + back * 2500.0 + side * 500.0 + Vector3.UP * 260.0, "to_pos": c + back * 3400.0 + side * 900.0 + Vector3.UP * 420.0, "look_from": c, "look_to": c + Vector3.UP * 60.0, "secs": BLAST_SECS, "who": "", "caption": ""},
			{"from_pos": c + back * 3400.0 + side * 900.0 + Vector3.UP * 420.0, "look_from": c, "secs": 2.4, "who": "", "caption": ""}])


# ---------------------------------------------------------------- over Virelia

# On the ground the sector is far away, so a small copy hangs in the sky there
func _keep_sky() -> void:
	var on: bool = UnifiedSpaceSector.station_here and _blast == null and not world._in_orbit_view and world._current_system_planet == "virelia"
	if not on:
		if is_instance_valid(_sky):
			_sky.queue_free()
			_sky = null
		return
	if not is_instance_valid(_sky):
		_sky = (load("res://assets/models/missions/death_star_far.glb") as PackedScene).instantiate() as Node3D
		for mi: MeshInstance3D in _sky.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in mi.mesh.get_surface_count():
				var old := mi.mesh.surface_get_material(i) as StandardMaterial3D
				var m := ShaderMaterial.new()
				m.shader = preload("res://assets/shaders/moon_in_sky.gdshader")
				m.set_shader_parameter("skin", old.albedo_texture if old != null else null)
				m.set_shader_parameter("tint", old.albedo_color if old != null else Color.WHITE)
				mi.set_surface_override_material(i, m)
		add_child(_sky)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var gone: float = steered()
	var way: Vector3 = Vector3(0.42 + gone * 0.5, 0.52, -1.0).normalized()
	var dist: float = cam.far * 0.8
	_sky.global_position = cam.global_position + way * dist
	_sky.scale = Vector3.ONE * dist * lerpf(0.085, 0.05, gone)  # the model is a ball of radius 1
	_sky.global_basis = Basis.looking_at(-way.rotated(Vector3.UP, 0.5)).scaled(_sky.scale)
