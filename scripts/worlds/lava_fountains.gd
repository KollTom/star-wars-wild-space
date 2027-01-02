class_name LavaFountains
extends Node3D

# Lava fountains of Ignis Prime. At fixed places in the river, the pools, the volcano and out of vents in the open ground
# lava shoots up now and then: the place bubbles and rumbles for WARN seconds, erupts, and is quiet again for a minute or
# so. The clock decides, like in IgnisWeather, so co-op friends see the same fountains without any messages. Whoever
# stands on one is thrown up or away and catches fire.
# Places: checked against roads, missions, ores and animal homes by test_lava_fountains.

enum { LAVA, POOL, VENT }

const SITES: Array = [  # x, z, what it comes out of, height in metres
	[205.0, -642.0, LAVA, 80.0],  # the lava lake of the great volcano
	[-618.0, -27.0, LAVA, 30.0], [-200.0, -118.0, LAVA, 33.0], [-99.0, -86.0, LAVA, 25.5], [116.0, -5.0, LAVA, 28.5], [298.0, 36.0, LAVA, 31.5], [610.0, -23.0, LAVA, 33.0],
	[-228.0, 176.0, POOL, 17.5], [74.0, -306.0, POOL, 16.0], [-250.0, 110.0, POOL, 13.0], [300.0, -40.0, POOL, 17.5], [-560.0, 60.0, POOL, 19.0], [-420.0, 440.0, POOL, 17.5], [560.0, -396.0, POOL, 20.5],
	[510.0, 110.0, POOL, 16.0], [110.0, 450.0, POOL, 14.5], [-70.0, 520.0, POOL, 16.0], [-600.0, -420.0, POOL, 19.0], [620.0, 460.0, POOL, 17.5], [150.0, -70.0, POOL, 16.0],
	[-457.0, 17.0, VENT, 12.0], [-135.0, 514.0, VENT, 13.5], [-189.0, -163.0, VENT, 12.5], [-19.0, 92.0, VENT, 11.0], [120.0, -93.0, VENT, 13.5], [437.0, -97.0, VENT, 12.5],
	[-214.0, 267.0, VENT, 12.0], [-308.0, 74.0, VENT, 13.5], [397.0, 215.0, VENT, 12.5], [170.0, 133.0, VENT, 12.0],
]
const WARN := 3.0  # same in lava_jet.gdshader
const TAIL := 5.0  # until the last clots and the smoke are gone
const MAX_JETS := 4  # drawn at the same time, the nearest ones
const SEEN_FROM := 470.0  # the haze hides the rest
const HIT_DAMAGE := 14.0
const BURN_SEC := 5.0
const VENT_MODEL := "res://assets/models/worlds/ignis/lava_vent.glb"

static var skip := 0.0  # seconds, tests move the clock with it

var world: Node3D  # MosVespera

var _vents: Dictionary = {}  # site index -> Node3D
var _jets: Array[Dictionary] = []  # {site, root, mat, light, sound, cycle}
var _sort_t := 0.0
var _hop_cd := 0.0
var _hops := 0
var _warned := Vector2i(-1, -1)


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "LavaFountains"


func _ready() -> void:
	var model := (load(VENT_MODEL) as PackedScene).instantiate()
	var mesh: Mesh = (model.get_node("lava_vent__stone") as MeshInstance3D).mesh
	var shape: Shape3D = mesh.create_trimesh_shape()
	model.free()
	var throat: Mesh = _throat()
	for i in SITES.size():
		if SITES[i][2] != VENT:
			continue
		var root := Node3D.new()
		root.name = "LavaVent_%d" % i
		root.position = Vector3(SITES[i][0], IgnisTerrainBuilder.sample_height(SITES[i][0], SITES[i][1]), SITES[i][1])
		# Lies on the slope it is on
		var n := Vector3(_h(i, -4, 0) - _h(i, 4, 0), 8.0, _h(i, 0, -4) - _h(i, 0, 4)).normalized()
		root.basis = Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, i * 1.7)
		for part: Array in [[mesh, "stone"], [throat, "lava"]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = IgnisLook.material(part[1])
			mi.visibility_range_end = 260.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if part[1] == "stone" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		var body := StaticBody3D.new()
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		root.add_child(body)
		add_child(root)
		_vents[i] = root


func _h(i: int, dx: float, dz: float) -> float:
	return IgnisTerrainBuilder.sample_height(SITES[i][0] + dx, SITES[i][1] + dz)


# The glowing hole of a vent, between the plates
static func _throat() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 20:
		for p: Vector3 in [Vector3(0, 0.16, 0), Vector3(cos(k * TAU / 20.0) * 4.9, -0.10, sin(k * TAU / 20.0) * 4.9), Vector3(cos((k + 1) * TAU / 20.0) * 4.9, -0.10, sin((k + 1) * TAU / 20.0) * 4.9)]:
			st.set_normal(Vector3.UP)
			st.set_color(Color(0.0, 0.5, 0.5))  # no current, no crust
			st.add_vertex(p)
	return st.commit()


## What the clock says about a fountain: [seconds since it erupted (negative while it only bubbles), number of the eruption]
static func plan(site: int, unix: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([site, "fountain"])
	var every: float = rng.randf_range(45.0, 85.0) + duration(site)
	var t: float = unix + rng.randf() * every
	return [fmod(t, every) - WARN, int(t / every)]


static func duration(site: int) -> float:
	return 12.0 if float(SITES[site][3]) > 60.0 else (7.5 if SITES[site][2] == LAVA else 6.0)


## How far from its middle somebody is thrown
static func reach(site: int) -> float:
	return [4.5, 3.6, 2.9][SITES[site][2]] * (2.0 if float(SITES[site][3]) > 60.0 else 1.0)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or world._in_orbit_view:
		for j in _jets:
			_drop(j)
		_jets.clear()
		return
	var unix: float = Time.get_unix_time_from_system() + skip
	_sort_t -= delta
	if _sort_t <= 0.0:
		_sort_t = 0.25
		_choose(unix)
	for j in _jets:
		_show(j, unix)


func _physics_process(delta: float) -> void:
	_hop_cd = maxf(0.0, _hop_cd - delta)
	if not is_visible_in_tree() or world._in_orbit_view:
		return
	var unix: float = Time.get_unix_time_from_system() + skip
	for j in _jets:
		_touch(j["site"], j["root"].global_position, plan(j["site"], unix))


# Puts the vents on the side of the wrapped world the player is on, and a jet on the nearest places that are awake
func _choose(unix: float) -> void:
	var eye: Vector3 = world._mission_dir._observer()
	var awake: Array = []
	for i in SITES.size():
		var at: Vector3 = world._on_observer_side(Vector3(SITES[i][0], 0.0, SITES[i][1]))
		if _vents.has(i):
			at.y = _vents[i].position.y
			if not _vents[i].position.is_equal_approx(at):
				_vents[i].position = at
		var age: float = plan(i, unix)[0]
		var dist: float = Vector2(at.x - eye.x, at.z - eye.z).length()
		if age < duration(i) + TAIL and dist < SEEN_FROM * (1.35 if float(SITES[i][3]) > 60.0 else 1.0):
			awake.append([dist, i, at])
	awake.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	awake.resize(mini(awake.size(), MAX_JETS))
	for k in range(_jets.size() - 1, -1, -1):
		if not awake.any(func(a: Array) -> bool: return a[1] == _jets[k]["site"]):
			_drop(_jets[k])
			_jets.remove_at(k)
	for a: Array in awake:
		var mine: Array = _jets.filter(func(j: Dictionary) -> bool: return j["site"] == a[1])
		if mine.is_empty():
			var y: float = _surface(a[1], a[2])
			if is_finite(y):
				_jets.append(_make(a[1], Vector3(a[2].x, y, a[2].z), a[0]))
		elif Vector2(mine[0]["root"].position.x - a[2].x, mine[0]["root"].position.z - a[2].z).length() > 1.0:
			mine[0]["root"].position = Vector3(a[2].x, mine[0]["root"].position.y, a[2].z)


func _surface(site: int, at: Vector3) -> float:
	if _vents.has(site):
		return _vents[site].position.y + 0.1
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 120.0, at.z), Vector3(at.x, -40.0, at.z), 1))
	return hit["position"].y if not hit.is_empty() and (hit["collider"] as Node).has_meta("lava") else NAN


func _make(site: int, at: Vector3, dist: float) -> Dictionary:
	var tall: float = SITES[site][3]
	var big: bool = tall > 22.0
	var root := Node3D.new()
	root.name = "Jet_%d" % site
	add_child(root)
	root.position = at
	var j := {"site": site, "root": root, "cycle": -1}
	if DisplayServer.get_name() == "headless":
		return j
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/lava_jet.gdshader")
	for p: Array in [["noise_tex", load(KessaraLook.TEX + "rock_paint.png")], ["duration", duration(site)], ["height", tall], ["spread", [3.4, 3.0, 2.6][SITES[site][2]]], ["seed", float(site)],
			["fog_color", IgnisLook.FOG_COLOR], ["fog_range", Vector2(IgnisLook.FOG_BEGIN, IgnisLook.FOG_END)]]:
		mat.set_shader_parameter(p[0], p[1])
	# Smoke, glow, column, clots, splashes, drawn in this order. Far away fewer of them do
	var counts: Array[int] = [10, 1, 96 if big else 64, 130 if big else 84, 26]
	if dist > 220.0:
		counts = [8, 1, 44, 46, 0]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = counts.reduce(func(a: int, b: int) -> int: return a + b)
	var rng := RandomNumberGenerator.new()
	rng.seed = site + 50
	var i := 0
	for kind in 5:
		for k in counts[kind]:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
			mm.set_instance_custom_data(i, Color((k + rng.randf()) / counts[kind], rng.randf(), rng.randf(), float(kind)))
			i += 1
	var jet := MultiMeshInstance3D.new()
	jet.multimesh = mm
	jet.material_override = mat
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	jet.custom_aabb = AABB(Vector3(-1.0, -0.15, -1.0) * tall, Vector3(2.0, 2.4, 2.0) * tall)
	root.add_child(jet)
	j["mat"] = mat
	if dist < 220.0:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.42, 0.12)
		light.omni_range = 14.0 + tall * 0.9
		light.position = Vector3(0.0, 2.0 + tall * 0.25, 0.0)
		light.light_energy = 0.0
		root.add_child(light)
		j["light"] = light
	var sound := AudioStreamPlayer3D.new()
	sound.bus = &"SFX"
	sound.max_distance = 130.0 if not big else 210.0
	sound.unit_size = 9.0 if not big else 16.0
	root.add_child(sound)
	j["sound"] = sound
	return j


func _drop(j: Dictionary) -> void:
	j["root"].queue_free()


func _show(j: Dictionary, unix: float) -> void:
	var now: Array = plan(j["site"], unix)
	var age: float = now[0]
	if not j.has("mat"):
		return
	(j["mat"] as ShaderMaterial).set_shader_parameter("age", age)
	var long: float = duration(j["site"])
	if j.has("light"):
		var on: float = 0.25 * smoothstep(-WARN, 0.0, age) + 0.75 * smoothstep(0.0, 0.5, age)
		j["light"].light_energy = on * (1.0 - smoothstep(long - 1.5, long + 1.0, age)) * (4.4 + 0.7 * sin(age * 13.0) + 0.5 * sin(age * 23.0))
	# First the rumble, then the roar; whoever comes close in the middle of it hears it from there
	var part: int = int(now[1]) * 2 + (1 if age >= 0.0 else 0)
	if part != j["cycle"]:
		j["cycle"] = part
		var s: AudioStreamPlayer3D = j["sound"]
		s.stream = AudioDirector.get_stream("lava_fountain" if age >= 0.0 else "lava_rumble")
		s.pitch_scale = (0.62 if long > 10.0 else (0.84 if long > 7.0 else 1.0)) if age >= 0.0 else 1.0
		var from: float = (age if age >= 0.0 else age + WARN) * s.pitch_scale
		if s.stream != null and from < s.stream.get_length() - 0.3:
			s.play(maxf(0.0, from) if from > 0.2 else 0.0)


# What it does to this player. Friends are thrown in their own game
func _touch(site: int, at: Vector3, now: Array) -> void:
	var age: float = now[0]
	var who: Node3D = world._hero if world._player_mode == "foot" else (world._active_speeder if world._player_mode == "vehicle" else null)
	if who == null or age > duration(site):
		return
	var off: Vector3 = who.global_position - at
	var flat: float = Vector2(off.x, off.z).length()
	var r: float = reach(site)
	if flat > r * 4.0 or off.y < -3.0 or off.y > float(SITES[site][3]) * 0.75:
		return
	if age < 0.0:
		if flat < r * 2.0 and _warned != Vector2i(site, now[1]) and world._player_mode == "foot":
			_warned = Vector2i(site, now[1])
			GameEvents.toast_message.emit("The ground bubbles. Get away from here!")
		if flat < r * 2.5 and fmod(age + WARN, 0.3) < get_physics_process_delta_time():
			GameEvents.request_shake.emit(0.16)
		return
	if age > duration(site) - 1.2:
		return
	if flat < r and _hop_cd <= 0.0:
		_hop_cd = 1.0
		_hops += 1
		if _vents.has(site) and who is PhysicsBody3D:
			# Clear of the rocks around the hole, they would take the sideways part of the throw
			var rocks: PhysicsBody3D = _vents[site].find_children("*", "StaticBody3D", true, false)[0]
			rocks.add_collision_exception_with(who)
			(who as PhysicsBody3D).add_collision_exception_with(rocks)
			get_tree().create_timer(0.5).timeout.connect(func() -> void:
				if is_instance_valid(who) and is_instance_valid(rocks):
					rocks.remove_collision_exception_with(who)
					(who as PhysicsBody3D).remove_collision_exception_with(rocks))
		_throw(who, throw_speed(site, now[1] * 16 + _hops % 16, off, world._lava_safe - who.global_position if SITES[site][2] != VENT and world._lava_safe.is_finite() else Vector3.INF))
	elif flat < r * 1.8 and off.y < 3.0 and age > 0.7 and who == world._hero:
		if not world._hero.fire.is_burning():
			GameEvents.toast_message.emit("You are on fire!")
		world._hero.fire.ignite(BURN_SEC * 0.6, world._hero.animator)


## Up or away, the throw number decides. Out of a pool it is always away, to the last firm ground if that is near.
static func throw_speed(site: int, number: int, off: Vector3, to_safe: Vector3 = Vector3.INF) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([site, number])
	var side := Vector3(off.x, 0.0, off.z)
	side = side.normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)) if side.length() > 0.4 else Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	if SITES[site][2] == VENT and rng.randf() < 0.55:
		return side * rng.randf_range(1.0, 3.5) + Vector3.UP * rng.randf_range(18.5, 23.0)
	var up: float = rng.randf_range(13.0, 15.5)
	var far: float = rng.randf_range(11.0, 15.0)
	if SITES[site][2] != VENT:
		up = 16.0
		if to_safe.is_finite() and Vector2(to_safe.x, to_safe.z).length() < 40.0:
			side = Vector3(to_safe.x, 0.0, to_safe.z).normalized()
			far = clampf((Vector2(to_safe.x, to_safe.z).length() + 3.0) / (2.0 * up / HeroController.GRAVITY), 9.0, 24.0)
	return side * far + Vector3.UP * up


func _throw(who: Node3D, speed: Vector3) -> void:
	AudioDirector.play_sfx("ship_explosion", -9.0, 0.08, 0.7)
	if who is HoverVehicle:
		(who as HoverVehicle).toss(speed * Vector3(0.6, 0.62, 0.6))
		return
	var hero: HeroController = who
	hero.toss(speed)
	hero.add_trauma(0.7)
	hero.health.take_damage(HIT_DAMAGE, false, hero.global_position + Vector3.UP, "lava")
	hero.fire.ignite(BURN_SEC, hero.animator)
	GameEvents.toast_message.emit("A lava fountain caught you!")
