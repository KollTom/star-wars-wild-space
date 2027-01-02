class_name MeditationVision
extends Node3D

# The scene behind a mission's meditation. The hero kneels at the shrine and rises off the ground; on Kessara the three
# echoes then show what happened to the light they guard, on a small dark stage high above the shrine.
# MissionDirector.meditate() adds this node, plays shots() and calls finish().

const LAYER: int = 1 << 9  # the stage has its own lights, the sun does not reach it
const STAGE_UP := Vector3(0.0, 700.0, 0.0)

var _hero: HeroController
var _weapon: int
var _hero_y: float
var _stage: Node3D
var _sets: Array[Node3D] = []
var _suns: Array[Node] = []
var _orbit: Node3D
var _beam: MeshInstance3D
var _blade: Node3D
var _dark: Environment
var _birds: Array[Node3D] = []
var _t: float = 0.0


# What the vision says, one line per shot; also used by the journal
static func words(planet: String, force: bool) -> Array:
	if planet == "virelia":
		return [
			["Whisper", "...the drill is silent. Breathe out. The groves breathe with you."],
			["Echo", "They sang to the crystals long before anyone built a temple here. Tonight they sing for you."],
			["Whisper", "Two lights found, exile. Whoever hunts them will feel that too."],
		]
	return [
		["Whisper", "...now sit, and be still. Let the canyon fall silent."],
		["Whisper", "The Force lets you hear what these crystals remember, from nineteen years ago." if force else "These crystals remember what happened nineteen years ago. They show it to everybody who touches them."],
		["Echo", "A temple, far from here. Rain on the roof, and children who had never learned to be afraid."],
		["Echo", "Then boots in the hallway, and a red blade. 'Run. Take the little ones and run.'"],
		["Echo", "A few of them reached the edge of the maps. They hid their light where nobody digs for it: here, under Kessara."],
		["Echo", "The ones who hunted them never stopped looking. And what they are building now is the size of a moon."],
		["Whisper", "They were not your family. But you have their gift, and you ran from the same Empire. Stand up, exile. You are not the last." if force else "They were not your family. But you ran from the same Empire, and you got away too. Stand up, exile. You are not alone."],
	]


func shots(hero: HeroController, planet: String) -> Array:
	_hero = hero
	_weapon = int(hero.weapon_mode)
	_hero_y = hero.global_position.y
	var shrine: Vector3 = hero.global_position - hero.global_basis.z * 3.0
	for s in hero.get_tree().get_nodes_in_group("force_shrines"):
		if (s as Node3D).global_position.distance_to(hero.global_position) < 14.0:
			shrine = (s as Node3D).global_position
	var to: Vector3 = shrine - hero.global_position
	hero._yaw = atan2(-to.x, -to.z)
	hero.global_rotation = Vector3(0.0, hero._yaw, 0.0)
	hero.set_mounted_vehicle_pose(true)  # kneeling, hands empty
	hero.set_physics_process(false)
	global_position = hero.global_position
	var rise := create_tween()
	rise.tween_interval(1.5)
	rise.tween_property(hero, "global_position:y", _hero_y + 0.8, 5.0).set_trans(Tween.TRANS_SINE)
	_build_orbit()

	var c: Vector3 = hero.global_position
	var f: Vector3 = Vector3(to.x, 0.0, to.z).normalized()
	var r: Vector3 = f.cross(Vector3.UP)
	var up := Vector3.UP
	var w: Array = words(planet, hero.has_force_access())
	var out: Array = []
	if planet == "virelia":
		_build_birds()
		out.append(_shot(c - f * 7.0 + r * 4.0 + up * 1.6, c - f * 4.0 - r * 3.4 + up * 2.0, c + up * 1.2, c + up * 1.6, 7.0, w[0]))
		out.append(_shot(c - f * 4.0 + r * 1.2 + up * 0.8, c - f * 5.2 - r * 1.0 + up * 1.0, c + up * 1.4, c + f * 3.0 + up * 5.0, 7.5, w[1]))
		out.append(_shot(c - f * 5.0 - r * 1.5 + up * 2.2, c - f * 12.0 - r * 1.5 + up * 2.6, c + up * 1.6, c + up * 1.6, 7.0, w[2]))
		return out
	_build_stage(hero.global_position + STAGE_UP)
	var o: Vector3 = _stage.global_position
	out.append(_shot(c - f * 8.0 + r * 5.0 + up * 1.2, c - f * 4.6 - r * 4.2 + up * 2.2, c + up * 1.2, c + up * 1.5, 7.0, w[0]))
	out.append(_shot(c + f * 2.6 + r * 1.6 + up * 1.5, c + f * 1.7 + r * 0.5 + up * 1.9, c + up * 1.5, c + up * 1.75, 5.5, w[1]))
	out.append(_shot(o + Vector3(1.2, 1.5, 9.0), o + Vector3(-0.8, 1.9, 5.0), o + Vector3(0.0, 1.2, -6.0), o + Vector3(0.0, 1.1, -10.0), 7.0, w[2], _show.bind(0)))
	out.append(_shot(o + Vector3(-1.6, 0.7, 4.5), o + Vector3(-0.9, 1.1, 7.5), o + Vector3(0.0, 1.5, -6.0), o + Vector3(0.0, 1.5, 0.0), 7.0, w[3], _show.bind(1)))
	out.append(_shot(o + Vector3(3.6, 2.2, 6.0), o + Vector3(1.5, 1.2, 3.2), o + Vector3(0.0, 0.8, 0.0), o + Vector3(0.0, 0.7, 0.0), 7.5, w[4], _show.bind(2)))
	out.append(_shot(o + Vector3(-3.0, 1.0, 16.0), o + Vector3(3.0, 1.6, 13.0), o + Vector3(0.0, 0.5, -10.0), o + Vector3(5.0, 2.5, -10.0), 8.0, w[5], _show.bind(3)))
	out.append(_shot(c - f * 5.0 + r * 2.4 + up * 1.8, c - f * 17.0 + r * 7.0 + up * 12.0, c + up * 1.6, c + f * 3.0 + up * 3.0, 8.0, w[6], _wake))
	return out


func _shot(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, secs: float, word: Array, begin: Callable = Callable()) -> Dictionary:
	var s := {"from_pos": a, "to_pos": b, "look_from": la, "look_to": lb, "secs": secs, "who": word[0], "caption": word[1]}
	if begin.is_valid():
		s["call"] = begin
	return s


func finish() -> void:
	for l in _suns:
		if is_instance_valid(l):
			l.light_cull_mask |= LAYER
	_hero.global_position.y = _hero_y
	_hero.set_mounted_vehicle_pose(false)
	_hero.set_physics_process(true)
	_hero.switch_weapon(_weapon)
	queue_free()


# ---------------------------------------------------------------- around the hero

func _build_orbit() -> void:
	_orbit = Node3D.new()
	add_child(_orbit)
	for i in 3:
		var a: float = TAU * float(i) / 3.0
		var k: Node3D = _crystal(0.09)
		_orbit.add_child(k)
		k.position = Vector3(cos(a) * 1.9, 0.7, sin(a) * 1.9)
		k.rotation = Vector3(0.35, a, 0.2)
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.4, 0.85, 1.0)
		glow.light_energy = 1.6
		glow.omni_range = 4.5
		_orbit.add_child(glow)
		glow.position = k.position + Vector3.UP * 0.4
	_orbit.scale = Vector3.ONE * 0.01
	create_tween().tween_property(_orbit, "scale", Vector3.ONE, 3.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var motes := CPUParticles3D.new()
	motes.amount = 90
	motes.lifetime = 4.0
	motes.preprocess = 1.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = 3.4
	motes.emission_ring_inner_radius = 0.6
	motes.emission_ring_height = 0.2
	motes.gravity = Vector3(0.0, 0.35, 0.0)
	motes.initial_velocity_max = 0.15
	motes.scale_amount_min = 0.5
	motes.color_ramp = _fade_ramp()
	motes.mesh = _dot(0.05, Color(0.55, 0.9, 1.0))
	add_child(motes)


func _crystal(size: float) -> Node3D:
	var k := (load("res://assets/models/worlds/virelia/virelia_kyber_spire.glb") as PackedScene).instantiate() as Node3D
	k.scale = Vector3.ONE * size
	return k


func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return g


func _dot(size: float, col: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	mat.albedo_color = col
	var blob := GradientTexture2D.new()
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(0.5, 0.0)
	blob.gradient = Gradient.new()
	blob.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	mat.albedo_texture = blob
	q.material = mat
	return q


func _build_birds() -> void:
	for i in 3:
		var b := CreatureCatalog.puppet("mistwing", &"soar")
		b.scale = Vector3.ONE * 0.8
		add_child(b)
		_birds.append(b)


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_hero) and _hero.animator != null:
		_hero.animator.update_locomotion(&"crouch_idle")
	if is_instance_valid(_blade):
		_blade.global_basis = Basis.looking_at(Vector3(-0.7, -0.5, 0.35))  # held low and to the side, whatever the arm does
	_orbit.rotation.y += delta * 0.55
	_orbit.global_position.y = _hero.global_position.y + sin(_t * 1.3) * 0.12
	for i in _birds.size():
		var a: float = _t * 0.55 + TAU * float(i) / 3.0
		var b: Node3D = _birds[i]
		b.position = Vector3(cos(a) * 6.5, 3.4 + sin(_t * 0.8 + i) * 0.8, sin(a) * 6.5)
		b.rotation = Vector3(0.0, PI - a, -0.3)  # leans into the circle


# The holocron answers: a pillar of light, and the hero comes back down
func _wake() -> void:
	_stage.visible = false
	get_viewport().get_camera_3d().environment = null
	AudioDirector.play_sfx("force_double_jump", 0.0, 0.0, 0.7)
	_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 220.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/mission_beam.gdshader")
	mat.set_shader_parameter("strength", 0.55)
	cyl.material = mat
	_beam.mesh = cyl
	add_child(_beam)
	_beam.position.y = 108.0
	_beam.scale = Vector3(0.05, 1.0, 0.05)
	var tw := create_tween()
	tw.tween_property(_beam, "scale", Vector3(1.6, 1.0, 1.6), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.0)
	tw.tween_property(_beam, "scale", Vector3(0.02, 1.0, 0.02), 2.2)
	create_tween().tween_property(_hero, "global_position:y", _hero_y, 5.0).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- the stage

func _build_stage(at: Vector3) -> void:
	_suns = _hero.get_tree().current_scene.find_children("*", "DirectionalLight3D", true, false)
	for l in _suns:
		l.light_cull_mask &= ~LAYER
	_stage = Node3D.new()
	add_child(_stage)
	_stage.global_position = at
	# The stage has its own dark: no sky, no fog, hardly any light besides the lamps
	_dark = (_hero.get_world_3d().environment if _hero.get_world_3d().environment != null else Environment.new()).duplicate()
	_dark.background_mode = Environment.BG_COLOR
	_dark.background_color = Color(0.004, 0.008, 0.018)
	_dark.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_dark.ambient_light_color = Color(0.6, 0.7, 1.0)
	_dark.ambient_light_energy = 0.12
	_dark.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_dark.fog_enabled = false
	_dark.volumetric_fog_enabled = false
	var temple := _new_set()
	_floor(temple, Color(0.55, 0.62, 0.75))
	_hall(temple, Color(0.45, 0.65, 1.0))
	_rain(temple)
	for i in 3:
		var kid := _person("res://assets/models/characters/npc_scout.glb" if i != 1 else "res://assets/models/characters/npc_frontier.glb", "walk", temple)
		kid.scale = Vector3.ONE * (0.55 + 0.07 * i)
		kid.position = Vector3(-1.3 + 1.3 * i, 0.0, 1.6 - 1.1 * i)
	temple.set_meta("walker", temple.get_children().slice(-3))

	var hunt := _new_set()
	_floor(hunt, Color(0.6, 0.45, 0.45))
	_hall(hunt, Color(0.9, 0.12, 0.08))
	var hunter := _person("res://assets/models/characters/enemy_inquisitor.glb", "walk", hunt)
	hunter.position = Vector3(0.0, 0.0, -9.0)
	hunter.rotation.y = PI
	var skel := hunter.find_children("*", "Skeleton3D", true, false)
	if not skel.is_empty():
		var hand := BoneAttachment3D.new()
		hand.bone_name = "WeaponSocket.R"
		skel[0].add_child(hand)
		_blade = (load("res://assets/models/weapons/saber_inquisitor.glb") as PackedScene).instantiate() as Node3D
		hand.add_child(_blade)
	_lamp(hunter, Vector3(0.4, 1.3, -0.6), Color(1.0, 0.15, 0.1), 3.0, 7.0)
	hunt.set_meta("walker", [hunter])

	var hide := _new_set()
	_floor(hide, Color(0.62, 0.42, 0.30))
	for i in 11:
		var rock := (load("res://assets/models/worlds/virelia/virelia_kyber_spire.glb") as PackedScene).instantiate() as Node3D
		for mi: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _stone("canyon_strata", Color(0.8, 0.62, 0.5), 0.5)
		hide.add_child(rock)
		var a: float = PI * (0.9 + 1.2 * float(i) / 10.0)  # a half circle behind the crystal, open towards the camera
		rock.position = Vector3(cos(a) * (4.6 + i % 2), -0.4, sin(a) * (4.6 + i % 2) + 0.5)
		rock.scale = Vector3.ONE * (0.42 + 0.12 * float(i % 3))
		rock.rotation = Vector3(0.2, a * 2.0, 0.15)
	for i in 3:
		var light: Node3D = _crystal([0.17, 0.1, 0.08][i])
		light.position = [Vector3(0.0, 0.0, 0.0), Vector3(0.7, 0.0, 0.35), Vector3(-0.35, 0.0, 0.6)][i]
		light.rotation = Vector3(0.0, i * 1.3, -0.3 * float(i % 2))
		hide.add_child(light)
	_lamp(hide, Vector3(0.0, 1.0, 0.9), Color(0.45, 0.9, 1.0), 5.0, 9.0)
	_lamp(hide, Vector3(0.0, 3.0, -2.0), Color(0.35, 0.75, 1.0), 3.0, 9.0)
	var keeper := _person("res://assets/models/characters/npc_frontier.glb", "talk", hide)
	keeper.position = Vector3(-1.5, 0.0, -0.2)
	keeper.rotation.y = -1.9
	keeper.scale = Vector3.ONE * 0.95

	var sky := _new_set()
	_ball(sky, Vector3(-9.0, -2.0, -12.0), 5.0, "res://assets/textures/maps/kessara_surface_map.png", Color(1.0, 0.85, 0.7))
	_ball(sky, Vector3(2.0, 5.5, -34.0), 2.6, "res://assets/textures/maps/ignis_surface_map.png", Color(1.0, 0.7, 0.6))
	_ball(sky, Vector3(-20.0, 9.0, -36.0), 2.4, "res://assets/textures/maps/virelia_surface_map.png", Color(0.8, 1.0, 0.9))
	var station := Node3D.new()
	sky.add_child(station)
	var ball := (load("res://assets/models/missions/death_star_far.glb") as PackedScene).instantiate() as Node3D
	station.add_child(ball)
	ball.scale = Vector3.ONE * 6.0
	for mi: MeshInstance3D in station.find_children("*", "MeshInstance3D", true, false):
		(mi.mesh.surface_get_material(0) as BaseMaterial3D).metallic = 0.0  # there is nothing around it to reflect
	station.position = Vector3(20.0, 4.0, -24.0)
	sky.set_meta("station", station)
	var sun := DirectionalLight3D.new()
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.5
	sun.rotation_degrees = Vector3(-28.0, -62.0, 0.0)
	sky.add_child(sun)
	for i in 160:
		var star := MeshInstance3D.new()
		star.mesh = _star_mesh
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.6, 1), randf_range(-1, 0.2)).normalized()
		star.position = dir * 52.0
		star.scale = Vector3.ONE * randf_range(0.5, 1.5)
		sky.add_child(star)
	_to_layer(_stage)
	for s in _sets:
		s.visible = false


var _star_mesh: QuadMesh = _dot(0.35, Color(0.9, 0.95, 1.0))


func _new_set() -> Node3D:
	var s := Node3D.new()
	_stage.add_child(s)
	_sets.append(s)
	return s


func _show(idx: int) -> void:
	get_viewport().get_camera_3d().environment = _dark
	for i in _sets.size():
		_sets[i].visible = i == idx
	for w: Node3D in (_sets[idx].get_meta("walker", []) if idx >= 0 else []):
		w.create_tween().tween_property(w, "position:z", w.position.z + (10.5 if idx == 1 else -9.0), 8.5)
	if idx == 1:
		AudioDirector.play_sfx("saber_ignite", 0.0, 0.0, 0.85)
	elif idx == 3:
		AudioDirector.play_sfx("ship_explosion", -14.0, 0.0, 0.4)
		var station: Node3D = _sets[3].get_meta("station")
		station.create_tween().tween_property(station, "position", Vector3(8.0, 3.2, -18.0), 10.0)


func _person(path: String, clip: String, parent: Node3D) -> Node3D:
	var p := (load(path) as PackedScene).instantiate() as Node3D
	parent.add_child(p)
	for ap: AnimationPlayer in p.find_children("*", "AnimationPlayer", true, false):
		if ap.has_animation(clip):
			ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			ap.play(clip)
	return p


func _plain(col: Color, shaded: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.6
	mat.disable_fog = true
	if not shaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _stone(texture: String, col: Color, repeat: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = _plain(col, true)
	mat.albedo_texture = load("res://assets/textures/kessara/%s_albedo.png" % texture)
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/textures/kessara/%s_normal.png" % texture)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * repeat
	return mat


func _floor(parent: Node3D, col: Color) -> void:
	var m := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 58.0
	disc.bottom_radius = 58.0
	disc.height = 0.2
	disc.material = _stone("cobble_flagstone", col, 0.35)
	m.mesh = disc
	m.position.y = -0.1
	parent.add_child(m)


func _hall(parent: Node3D, col: Color) -> void:
	for i in 14:
		var pillar := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.7
		cyl.height = 11.0
		cyl.material = _stone("adobe_plaster", Color(0.75, 0.75, 0.8), 0.3)
		pillar.mesh = cyl
		pillar.position = Vector3(-4.2 if i % 2 == 0 else 4.2, 5.4, 4.0 - 5.0 * float(i / 2))
		parent.add_child(pillar)
	for i in 4:
		_lamp(parent, Vector3(0.0, 5.0, 2.0 - 9.0 * i), col, 6.0, 13.0)


func _rain(parent: Node3D) -> void:
	var rain := CPUParticles3D.new()
	rain.amount = 260
	rain.lifetime = 0.8
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(9.0, 0.5, 14.0)
	rain.position = Vector3(0.0, 9.0, -4.0)
	rain.direction = Vector3.DOWN
	rain.spread = 2.0
	rain.initial_velocity_min = 13.0
	rain.initial_velocity_max = 16.0
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.45, 0.012)
	drop.material = _plain(Color(0.35, 0.45, 0.6), false)
	rain.mesh = drop
	parent.add_child(rain)


func _lamp(parent: Node3D, at: Vector3, col: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	parent.add_child(l)


func _ball(parent: Node3D, at: Vector3, radius: float, tex: String, tint: Color) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.material = _plain(tint, true)
	if ResourceLoader.exists(tex):
		s.material.albedo_texture = load(tex)
	m.mesh = s
	m.position = at
	m.rotation = Vector3(0.3, 2.0, 0.1)
	parent.add_child(m)
	m.create_tween().tween_property(m, "rotation:y", 2.6, 60.0)


func _to_layer(root: Node) -> void:
	for v in root.find_children("*", "VisualInstance3D", true, false):
		if v is Light3D:
			(v as Light3D).light_cull_mask = LAYER
		else:
			(v as VisualInstance3D).layers = LAYER
