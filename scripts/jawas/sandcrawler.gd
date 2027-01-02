class_name Sandcrawler
extends Node3D
# The Jawas' vehicle as a thing you see and bump into: hull, rooms, ramp, tracks, lamps, containers.
# Where it drives and who is aboard is decided by JawaMind. Front is -z, the origin lies on the ground between the tracks.
# Model: tools/blender_scripts/jawas/build_sandcrawler.py (positions below are the ones used there).

const MODEL := "res://assets/models/worlds/kessara/sandcrawler.glb"
const HINGE := Vector3(0.0, 2.55, -7.6)
const RAMP_SHUT := 44.4
const RAMP_DOWN := -23.6
const RAMP_LENGTH := 6.3
const TRACKS: Array[Vector3] = [Vector3(-3.55, 0, -4.5), Vector3(3.55, 0, -4.5), Vector3(-3.55, 0, 6.5), Vector3(3.55, 0, 6.5)]
const LOOT: Array = [[Vector3(-0.9, 2.7, 1.25), 0.0], [Vector3(2.55, 2.7, -4.6), -90.0], [Vector3(-4.0, 2.7, 7.85), 90.0],
	[Vector3(-3.7, 3.72, 6.3), 90.0], [Vector3(-3.65, 8.6, -1.5), 90.0]]
# The way through the rooms; 0 is the foot of the ramp, 1 its top, 4 behind the bulkhead, 7 and 8 the stairs, 11 the bridge
const WAY: Array[Vector3] = [Vector3.ZERO, Vector3(0, 2.7, -7.0), Vector3(0.2, 2.7, -3.0), Vector3(0, 2.7, 0.9), Vector3(0, 2.7, 2.9), Vector3(1.0, 2.7, 7.6),
	Vector3(1.9, 2.7, 9.6), Vector3(3.35, 2.7, 9.65), Vector3(3.35, 8.6, 1.6), Vector3(1.2, 8.6, -0.6), Vector3(0.4, 8.6, -5.0), Vector3(0, 8.6, -8.8)]
const LEVER := Vector3(2.62, 3.9, -6.8)
const WHEEL := Vector3(0.0, 9.6, -10.6)

static var _mats: Dictionary = {}

var mind: CrawlerMind    # drives it; without one it is only a model
var ramp := 0.0          # 0 shut, 1 down
var down := RAMP_DOWN    # angle of the lowered ramp, depends on the land in front
var rolled := 0.0        # metres driven
var _ramp: Node3D
var _tracks: Array[Node3D] = []
var _full: Array = []    # [meshes of what lies in each container]
var _lamps: Array[OmniLight3D] = []
var _engine: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D  # horn and ramp
var _dust: Array[CPUParticles3D] = []
var _droids: Array[AnimationPlayer] = []


static func material(id: String, indoors: bool = false) -> Material:
	if _mats.is_empty():
		var sh: Shader = load("res://assets/shaders/rusty_plate.gdshader")
		for e: Array in [["rust", {"corrosion": 0.50}], ["iron", {"corrosion": 0.42, "bare": 0.6}],
				["deck", {"corrosion": 0.50, "bare": 0.8, "grip": 1.0, "dust_top": 0.45}], ["belt", {"corrosion": 0.34, "bare": 0.9, "treads": 1.0, "dust_top": 0.2, "dust_below": 2.0}]]:
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("mask_tex", load(KessaraLook.TEX + "rock_paint.png"))
			m.set_shader_parameter("normal_tex", load(KessaraLook.TEX + "rock_normal.png"))
			m.set_shader_parameter("plate_tex", load(KessaraLook.TEX + "durasteel_panel_albedo.png"))
			for k: String in e[1]:
				m.set_shader_parameter(k, e[1][k])
			_mats[e[0]] = m
	var key := id + ("_in" if indoors else "")
	if not _mats.has(key):
		if not _mats.has(id):
			_mats[id] = KessaraLook.material(id)
		var base: Material = _mats[id]
		if indoors and base is ShaderMaterial:
			base = base.duplicate()
			if _mats[id].shader == _mats["rust"].shader:
				base.set_shader_parameter("ambient", 0.5)
				base.set_shader_parameter("corrosion", 0.38)
				base.set_shader_parameter("dust_below", 0.0)
				base.set_shader_parameter("dust_top", 0.30)
			else:  # wood, copper and cloth of the city know no rooms without a sky
				var dim := Shader.new()
				dim.code = (base.shader as Shader).code.replace("ROUGHNESS =", "AO = clamp(COLOR.a, 0.0, 1.0) * 0.42;\n\tROUGHNESS =").replace("AO = ao;", "")
				base.shader = dim
		_mats[key] = base
	return _mats[key]


static func dress(mi: MeshInstance3D, indoors: bool = false) -> void:
	var id := String(mi.name).get_slice("__", 1)
	mi.material_override = material(id, indoors)
	if indoors or id in KessaraLook.NO_SHADOW:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	var model := (load(MODEL) as PackedScene).instantiate()
	_ramp = Node3D.new()
	_ramp.name = "Ramp"
	_ramp.position = HINGE
	add_child(_ramp)
	var holders := {"ramp": _ramp, "hull": self, "inside": self}
	var track_parts: Array[Node] = []
	for i in LOOT.size():
		var h := Node3D.new()
		h.name = "Loot%d" % i
		h.position = LOOT[i][0]
		h.rotation_degrees.y = LOOT[i][1]
		add_child(h)
		holders["loot_%d" % i] = h
		holders["full_%d" % i] = h
		_full.append([])
	for n: Node in model.get_children():
		var part := String(n.name)
		var g := part.get_slice("__", 0) if "__" in part else part.trim_suffix("_col")
		if part.begins_with("light_"):
			_lamps.append(_lamp((n as Node3D).position, _lamps.size()))
			continue
		if g == "track":
			track_parts.append(n)
		if not holders.has(g):
			continue
		model.remove_child(n)
		n.owner = null
		(holders[g] as Node3D).add_child(n)
		if n is MeshInstance3D:
			dress(n, g != "hull" and g != "ramp")
			if g.begins_with("full_"):
				_full[int(g)].append(n)
			if g != "hull" and g != "ramp":
				(n as MeshInstance3D).visibility_range_end = 60.0
		for s: Node in n.find_children("*", "CollisionShape3D", true, false):
			var shape: Shape3D = (s as CollisionShape3D).shape
			if shape is ConcavePolygonShape3D:
				(shape as ConcavePolygonShape3D).backface_collision = true
	for at: Vector3 in TRACKS:
		var t := Node3D.new()
		t.position = at
		for p: Node in track_parts:
			var mi := p.duplicate() as MeshInstance3D
			dress(mi)
			t.add_child(mi)
		add_child(t)
		_tracks.append(t)
	model.free()
	set_ramp(0.0)
	for d: Array in [["droid_astromech", Vector3(-3.1, 2.7, -4.9), -60.0], ["droid_gonk", Vector3(-3.3, 2.7, -3.3), -100.0], ["droid_astromech", Vector3(-3.5, 2.7, -1.2), -130.0]]:
		_pen(d[0], d[1], d[2])
	_engine = _speaker("sandcrawler_engine.wav", 9.0, 130.0)
	var loop := _engine.stream.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
	_engine.stream = loop
	_voice = _speaker("sandcrawler_horn.wav", 30.0, 420.0)
	for x: float in [-3.55, 3.55]:
		_dust.append(_dust_behind(Vector3(x, 0.3, 9.8)))


# Droids for sale, behind bars
func _pen(model: String, at: Vector3, yaw: float) -> void:
	var d := (load("res://assets/models/characters/%s.glb" % model) as PackedScene).instantiate() as Node3D
	d.position = at
	d.rotation_degrees.y = yaw
	add_child(d)
	for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 45.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := d.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	a.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	a.play("idle")
	a.seek(randf() * a.current_animation_length, true)
	a.active = false
	_droids.append(a)


func _speaker(file: String, size: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = load(CreatureCatalog.SOUNDS + file)
	p.bus = &"SFX"
	p.unit_size = size
	p.max_distance = far
	p.position = Vector3(0, 4.0, 3.0)
	add_child(p)
	return p


func _dust_behind(at: Vector3) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.position = at
	d.amount = 16
	d.lifetime = 3.2
	d.emitting = false
	d.direction = Vector3(0, 0.5, 1)
	d.spread = 30.0
	d.initial_velocity_min = 0.5
	d.initial_velocity_max = 1.6
	d.gravity = Vector3(0, 0.12, 0)
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.emission_box_extents = Vector3(1.0, 0.1, 0.5)
	d.scale_amount_min = 1.6
	d.scale_amount_max = 3.4
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	d.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.86, 0.62, 0.45, 0.0), Color(0.86, 0.62, 0.45, 0.34), Color(0.90, 0.68, 0.52, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	d.color_ramp = fade
	var puff := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	soft.gradient = g
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	m.albedo_texture = soft
	puff.material = m
	d.mesh = puff
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.visibility_range_end = 220.0
	add_child(d)
	return d


func _physics_process(delta: float) -> void:
	if mind != null and is_visible_in_tree():
		mind.drive(delta)


## speed: m/s it really moves with
func sound(speed: float, delta: float) -> void:
	var near: bool = global_position.distance_to(mind.world.eye) < 140.0
	if near != _engine.playing:
		_engine.playing = near
		for a in _droids:
			a.active = near
	var k: float = speed / CrawlerMind.SPEED
	_engine.pitch_scale = move_toward(_engine.pitch_scale, 0.62 + 0.42 * k, delta * 0.3)
	_engine.volume_db = lerpf(-9.0, 2.0, k)
	for d in _dust:
		if d.emitting != (k > 0.3):
			d.emitting = k > 0.3


func honk() -> void:
	_voice.stream = load(CreatureCatalog.SOUNDS + "sandcrawler_horn.wav")
	_voice.play()


func ramp_sound() -> void:
	CreatureCatalog.cry(self, "sandcrawler_ramp.wav")


func _lamp(at: Vector3, i: int) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1.0, 0.74, 0.50) if i != 3 else Color(1.0, 0.42, 0.14)
	l.light_energy = 5.5 if i != 3 else 7.0
	l.omni_range = 7.5 if i != 3 else 5.5
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 32.0
	l.distance_fade_length = 10.0
	l.light_specular = 0.4
	add_child(l)
	return l


func set_ramp(k: float) -> void:
	ramp = clampf(k, 0.0, 1.0)
	_ramp.rotation_degrees.x = lerpf(RAMP_SHUT, down, smoothstep(0.0, 1.0, ramp))


## metres: how far the belts have run; ground: height of the land under each track, relative to the crawler.
func roll(metres: float, ground: Array = []) -> void:
	rolled = metres
	(material("belt") as ShaderMaterial).set_shader_parameter("roll", fposmod(metres, 0.5))
	for i in ground.size():
		_tracks[i].position.y = lerpf(_tracks[i].position.y, clampf(ground[i], -0.5, 0.45), 0.2)


func show_loot(i: int, full: bool) -> void:
	for m: Node3D in _full[i]:
		m.visible = full


func way(i: int) -> Vector3:
	return WAY[i] if i > 0 else HINGE + Vector3(0.0, 0.12 + sin(deg_to_rad(down)) * RAMP_LENGTH, -cos(deg_to_rad(down)) * RAMP_LENGTH)


func way_near(at: Vector3) -> int:
	var best := 1
	for i in range(1, WAY.size()):
		if (WAY[i] - at).length_squared() + absf(WAY[i].y - at.y) * 20.0 < (WAY[best] - at).length_squared() + absf(WAY[best].y - at.y) * 20.0:
			best = i
	return best


## Stands in, on or on the ramp of it: whoever does is taken along
func holds(p: Vector3) -> bool:
	var l: Vector3 = to_local(p)
	if l.z < HINGE.z and l.y < 7.0:
		return absf(l.x) < 2.5 and l.z > way(0).z - 0.2 and ramp > 0.05 and l.y > way(0).y - 0.1
	return absf(l.x) < 5.2 and l.z > -12.8 and l.z < 12.8 and l.y > 2.3 and l.y < 19.0


func is_inside(p: Vector3) -> bool:
	var l: Vector3 = to_local(p)
	return absf(l.x) < 4.5 and l.z > -11.9 and l.z < 10.5 and l.y > 2.4 and l.y < 12.0 and (l.y < 8.2 or l.z < 2.1 or l.x > 2.3 or l.y < 9.0)


func loot_spot(i: int) -> Node3D:
	return get_node("Loot%d" % i)
