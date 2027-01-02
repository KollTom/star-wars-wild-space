class_name CanyonGas
extends Node
# Poisonous gas at the bottom of Kessara's canyon. Whoever falls in has about KILL_SECONDS to get out again with the
# grappling hook, the jetpack or by climbing; dying there is a normal death. Foes and wild animals choke too, so nobody stays down there.
# - A helmet with the gas filter (ModularCatalog.BREATHING_FILTER) keeps a hero alive for FILTER_SEC; the filter clears again in fresh air.
# - The old miners' air posts blow clean air for a while when somebody opens them.
# - surge(): once started, the gas climbs for a minute and sinks back (mission "One Seat Left").
# Co-op: open posts and surges are told to everyone. The air in the filter is each hero's own.

const TOP := -34.0
const BOTTOM := -80.0
const KILL_SECONDS := 18.0  # from full health
const TICK := 0.5
const FOG := Color(0.46, 0.45, 0.20)
const SHEETS := [[-34.0, 0.45], [-37.5, 0.60], [-42.0, 0.85]]  # height, opacity
const WRAP := 720.0  # half the way around the world
# Same outline as CANYON in tools/blender_scripts/kessara/land.py
const OUTLINE: Array[Vector2] = [Vector2(62, -492), Vector2(34, -470), Vector2(2, -440), Vector2(-48, -418), Vector2(-62, -392), Vector2(-40, -350),
	Vector2(-18, -318), Vector2(14, -296), Vector2(6, -262), Vector2(-10, -234), Vector2(14, -196), Vector2(40, -172), Vector2(54, -150), Vector2(52, -122),
	Vector2(42, -96), Vector2(28, -66), Vector2(15, -46), Vector2(11, -24), Vector2(10, -9), Vector2(12, 11), Vector2(24, 26), Vector2(24, 38), Vector2(31, 56),
	Vector2(46, 92), Vector2(72, 142), Vector2(128, 196), Vector2(188, 230), Vector2(238, 252), Vector2(262, 244), Vector2(252, 220), Vector2(206, 196),
	Vector2(158, 166), Vector2(112, 122), Vector2(92, 84), Vector2(72, 46), Vector2(60, 20), Vector2(57, -8), Vector2(62, -40), Vector2(82, -72),
	Vector2(102, -100), Vector2(106, -126), Vector2(96, -150), Vector2(92, -172), Vector2(74, -204), Vector2(46, -226), Vector2(44, -250), Vector2(64, -284),
	Vector2(62, -316), Vector2(24, -346), Vector2(2, -372), Vector2(6, -396), Vector2(44, -420), Vector2(82, -444), Vector2(96, -470), Vector2(92, -492)]

const FILTER_SEC := 180.0
const FILTER_SEC_HOLLIS := 300.0  # with the better mesh, the thanks for "One Seat Left"
const CLEAR_SEC := 45.0  # until an empty filter is clean again in fresh air
const POST_CLEAR_SEC := 6.0  # the same beside an open air post
const LOW_AIR_SEC := 45.0
const POST_SEC := 75.0
const POST_RADIUS := 6.5
const SURGE_WEAR := 3.0  # the filter fills up this much faster while the gas climbs
const SURGE_HEIGHT := 24.0
const SURGE := [3.0, 32.0, 45.0, 80.0]  # seconds: rumbling until, climbing until, staying until, back down at

signal post_opened(index: int, opening: String)  # opening: the same in every game

static var rise := 0.0  # metres the gas stands above its usual height

var air := 1.0  # left in the filter
var posts: Array[Node3D] = []
var _open: Dictionary = {}  # post -> seconds until it closes
var _openings := 0
var _surge_t := -1.0
var _near_post := -1
var _breath := AudioStreamPlayer.new()
var _rumble_t := 0.0

var thick := 0.0  # 0 to 1: how deep the camera is in the gas, mos_vespera.gd makes the fog from it

static var _area := Geometry2D.offset_polygon(PackedVector2Array(OUTLINE), 9.0)[0]  # into the rock, so no edge shows

var _world: Node
var _t := 0.0
var _warned := false


func setup(world: Node) -> void:
	_world = world
	name = "CanyonGas"
	rise = 0.0
	_breath.stream = AudioDirector.get_stream("filter_breath")
	_breath.volume_db = -13.0
	add_child(_breath)
	for i in KessaraPlaces.AIR_POSTS.size():
		_build_post(i)
	HolonetNet.world_received.connect(_on_news)


func _build_post(i: int) -> void:
	var at: Vector2 = KessaraPlaces.AIR_POSTS[i][0]
	var post := (load("res://assets/models/missions/air_valve.glb") as PackedScene).instantiate() as Node3D
	post.name = "AirPost%d" % (i + 1)
	var spot := Node3D.new()  # the wrapping world puts it at height 0
	_world._surface_group.add_child(spot)
	spot.position = Vector3(at.x, 0.0, at.y)
	spot.add_child(post)
	post.position.y = KessaraTerrainBuilder.sample_height(at.x, at.y) - 0.1
	post.rotation.y = deg_to_rad(KessaraPlaces.AIR_POSTS[i][1])
	make_solid(post)
	_world._wrap_entries.append({"node": spot, "base_xz": at})
	var lamp := OmniLight3D.new()
	lamp.name = "LampLight"
	lamp.position.y = 3.44
	lamp.omni_range = 9.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 70.0
	lamp.distance_fade_length = 20.0
	post.add_child(lamp)
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.disable_fog = true
	(post.find_child("Lamp", true, false) as MeshInstance3D).material_override = glass
	post.set_meta("glass", glass)
	var shine := halo(3.2)
	shine.name = "Halo"
	shine.position.y = 3.44
	post.add_child(shine)
	var hiss := AudioStreamPlayer3D.new()
	hiss.name = "Hiss"
	hiss.stream = AudioDirector.get_stream("valve_hiss")
	hiss.max_distance = 60.0
	hiss.unit_size = 7.0
	hiss.position.y = 2.6
	post.add_child(hiss)
	post.add_child(_clean_air())
	posts.append(post)
	_show_post(i)


## The glow of a lamp, which shows through the gas from far away
static func halo(size: float) -> MeshInstance3D:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = Gradient.new()
	tex.gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	tex.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = tex
	mat.disable_fog = true
	mat.render_priority = 2  # over the sheets of gas
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 260.0
	return mi


static func make_solid(set_piece: Node3D) -> void:
	for mi: MeshInstance3D in set_piece.find_children("*", "MeshInstance3D", true, false):
		mi.create_trimesh_collision()
		var body := mi.get_child(-1) as StaticBody3D
		body.collision_layer = 1
		body.collision_mask = 0


# White air that rolls out over the ground as far as it can be breathed
func _clean_air() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "CleanAir"
	p.emitting = false
	p.amount = 64
	p.lifetime = 2.6
	p.position.y = 2.5
	p.direction = Vector3.UP
	p.spread = 88.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 5.2
	p.gravity = Vector3(0.0, -2.6, 0.0)
	p.damping_min = 0.8
	p.damping_max = 1.2
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.95, 1.0, 0.98, 0.6), Color(0.9, 1.0, 0.96, 0.34), Color(0.9, 1, 0.96, 0)])
	p.color_ramp = fade
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = Gradient.new()
	tex.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.6
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	quad.material = mat
	p.mesh = quad
	return p


# ---------------------------------------------------------------- air posts

func is_open(i: int) -> bool:
	return _open.has(i)


func _show_post(i: int) -> void:
	var on: bool = is_open(i)
	var col := Color(0.25, 1.0, 0.45) if on else Color(1.0, 0.5, 0.12)
	(posts[i].get_meta("glass") as StandardMaterial3D).albedo_color = col
	((posts[i].get_node("Halo") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = col
	var lamp := posts[i].get_node("LampLight") as OmniLight3D
	lamp.light_color = col
	lamp.light_energy = 3.0 if on else 1.4
	(posts[i].get_node("CleanAir") as CPUParticles3D).emitting = on


## Called from the world's interact scan
func offer(try_cand: Callable, hpos: Vector3) -> void:
	_near_post = -1
	for i in posts.size():
		if not is_open(i) and try_cand.call("air_post", "Open the old air post", hpos.distance_to(posts[i].global_position), 3.0):
			_near_post = i


func near_node() -> Node3D:
	return posts[_near_post] if _near_post >= 0 else null


func use() -> void:
	if _near_post < 0 or is_open(_near_post):
		return
	_openings += 1
	var opening: String = "%d-%d" % [multiplayer.get_unique_id(), _openings]
	HolonetNet.send_world(&"air_post", [_near_post, opening, POST_SEC], true)
	_open_post(_near_post, opening, POST_SEC)
	GameEvents.toast_message.emit("Clean air! Stay close and your filter clears in a few seconds.")


func _open_post(i: int, opening: String, secs: float) -> void:
	_open[i] = secs
	_show_post(i)
	AudioDirector.play_sfx_3d("sfoil_actuate", posts[i].global_position, 0.0, 0.05, 50.0)
	post_opened.emit(i, opening)


## Where the gas is blown away: beside an open post
func is_clean(p: Vector3) -> bool:
	return _open.keys().any(func(i: int) -> bool: return posts[i].global_position.distance_to(p) < POST_RADIUS)


func _tick_posts(delta: float) -> void:
	for i: int in _open.keys():
		_open[i] -= delta
		if _open[i] <= 0.0:
			_open.erase(i)
			_show_post(i)
			continue
		var hiss := posts[i].get_node("Hiss") as AudioStreamPlayer3D
		if not hiss.playing:
			hiss.play()


# ---------------------------------------------------------------- the gas climbs

func is_surging() -> bool:
	return _surge_t >= 0.0


func surge() -> void:
	if not is_surging():
		_surge_t = 0.0
		HolonetNet.send_world(&"gas_surge", _surge_t, true)


func _tick_surge(delta: float) -> void:
	if not is_surging():
		return
	_surge_t += delta
	rise = SURGE_HEIGHT * (smoothstep(SURGE[0], SURGE[1], _surge_t) - smoothstep(SURGE[2], SURGE[3], _surge_t))
	KessaraLook.gas().set_shader_parameter("rise", rise)
	_rumble_t -= delta
	var hero: Vector3 = _world._hero.global_position
	if _rumble_t <= 0.0 and _surge_t < SURGE[1] and _world._current_system_planet == "kessara" and Geometry2D.is_point_in_polygon(Vector2(hero.x, hero.z), _area):
		_rumble_t = 5.0
		AudioDirector.play_sfx("lava_rumble", -4.0, 0.08, 0.8)
		GameEvents.request_shake.emit(0.35)
	if _surge_t >= SURGE[3]:
		_surge_t = -1.0


func _on_news(pid: int, kind: StringName, data: Variant) -> void:
	match kind:
		&"hello":
			if is_surging():
				HolonetNet.send_world(&"gas_surge", _surge_t, true, pid)
			for i: int in _open:
				HolonetNet.send_world(&"air_post", [i, "", _open[i]], true, pid)
		&"gas_surge":
			if not is_surging():
				_surge_t = clampf(float(data), 0.0, SURGE[3])
		&"air_post":
			if int(data[0]) >= 0 and int(data[0]) < posts.size():
				_open_post(int(data[0]), str(data[1]), clampf(float(data[2]), 0.0, POST_SEC))


## The part of the gas that lies over one square of the land, as a child of that square
static func add_to(chunk: Node3D, size: float) -> void:
	var mid := Vector2(chunk.position.x, chunk.position.z)
	var h: float = size * 0.5
	var square := PackedVector2Array([mid + Vector2(-h, -h), mid + Vector2(h, -h), mid + Vector2(h, h), mid + Vector2(-h, h)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for part: PackedVector2Array in Geometry2D.intersect_polygons(_area, square):
		var tris := Geometry2D.triangulate_polygon(part)
		for i in range(SHEETS.size() - 1, -1, -1):  # lowest first, they blend over each other
			for t in tris:
				st.set_color(Color(1, 1, 1, SHEETS[i][1]))
				st.add_vertex(Vector3(part[t].x - mid.x, SHEETS[i][0], part[t].y - mid.y))
				any = true
	if not any:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Gas"
	mi.mesh = st.commit()
	mi.material_override = KessaraLook.gas()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = SURGE_HEIGHT
	chunk.add_child(mi)


static func holds(p: Vector3) -> bool:
	return p.y < TOP + rise and p.y > BOTTOM and Geometry2D.is_point_in_polygon(Vector2(wrapf(p.x, -WRAP, WRAP), wrapf(p.z, -WRAP, WRAP)), _area)


func _physics_process(delta: float) -> void:
	var here: bool = _world._current_system_planet == "kessara" and not _world._in_orbit_view
	var cam := get_viewport().get_camera_3d()
	_tick_surge(delta)
	_tick_posts(delta)
	thick = smoothstep(TOP + rise, TOP + rise - 4.0, cam.global_position.y) if here and cam != null and holds(cam.global_position) else 0.0
	if thick > 0.0 and is_clean(cam.global_position):
		thick *= 0.55
	_breathe(delta, here)
	_t += delta
	if _t < TICK:
		return
	_t = 0.0
	if not here:
		return
	_choke_hero()
	for n in get_tree().get_nodes_in_group("combat_enemies") + get_tree().get_nodes_in_group("creatures"):
		var body := n as Node3D
		var health: HealthComponent = body.get("health")
		if health != null and body.get("gas_mask") != true and holds(body.global_position) and not is_clean(body.global_position) and not health.remote.is_valid():  # co-op: only the game that decides about it
			health.take_damage(health.max_hp * TICK / KILL_SECONDS, false, body.global_position + Vector3.UP, "gas")


func filter_seconds() -> float:
	return FILTER_SEC_HOLLIS if MissionManager.is_mission_completed(_world._hero.stats, "q_canyon_gas") else FILTER_SEC


func has_filter() -> bool:
	return _world._hero.equipped_hud_chips.has("gas_filter")


func _in_gas() -> bool:
	var hero: HeroController = _world._hero
	var out: bool = _world._player_mode in ["foot", "vehicle"] and not _world._hero_aboard_ship
	var mouth: Vector3 = hero.global_position + Vector3.UP
	return out and not hero.health.is_dead and holds(mouth) and not is_clean(mouth)


# What the filter still lets through
func _breathe(delta: float, here: bool) -> void:
	var worn: bool = has_filter()
	var gas: bool = here and _in_gas()
	var secs: float = filter_seconds()
	var before: float = air * secs
	if not gas:
		air = minf(1.0, air + delta / (POST_CLEAR_SEC if here and is_clean(_world._hero.global_position + Vector3.UP) else CLEAR_SEC))
	elif worn:
		air = maxf(0.0, air - delta / secs * (SURGE_WEAR if rise > 1.0 else 1.0))
		if before > LOW_AIR_SEC and air * secs <= LOW_AIR_SEC:
			GameEvents.toast_message.emit("Your gas filter is almost full. Find an air post or get out!")
			AudioDirector.play_sfx("torpedo_lock", -6.0)
		elif before > 0.0 and air <= 0.0:
			GameEvents.toast_message.emit("Your gas filter is full! You are breathing poison!")
	var left: float = air * secs / (SURGE_WEAR if rise > 1.0 else 1.0)
	_world._hud.set_gas_filter(worn and (gas or air < 1.0), air, left, gas)
	if worn and gas and air > 0.0:
		_breath.pitch_scale = 1.0 if air * secs > LOW_AIR_SEC else 1.35
		if not _breath.playing:
			_breath.play()
	elif _breath.playing:
		_breath.stop()


func _choke_hero() -> void:
	var hero: HeroController = _world._hero
	if hero.health.is_dead:
		air = 1.0  # a fresh filter for the next try
	if not _in_gas():
		_warned = _warned and hero.global_position.y < TOP + rise + 3.0
		return
	if has_filter() and air > 0.0:
		return
	if not _warned and not has_filter():
		_warned = true
		GameEvents.toast_message.emit("Poisonous gas! Get out of the canyon before it kills you! A gas filter in your helmet would help.")
	var dmg: float = hero.health.max_hp * TICK / KILL_SECONDS
	if _world._player_mode == "vehicle" and hero.health.hp <= dmg:
		_world._exit_speeder_mode()
	hero.health.take_damage(dmg, false, hero.global_position + Vector3.UP, "gas")
	hero.add_trauma(0.08)
