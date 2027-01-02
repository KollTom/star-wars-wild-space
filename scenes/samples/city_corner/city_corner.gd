extends Node3D
# Standalone look-and-walk sample of a redesigned Mos Vespera corner. Nothing in the game refers to it.

const MODELS := "res://assets/models/worlds/city_sample/"
const KESSARA := "res://assets/textures/kessara/"
const HERE := "res://scenes/samples/city_corner/"
const SPAWN := Vector3(-6.0, 0.2, 19.0)
const TO_SUN := Vector3(0.74, 0.44, 0.50)  # same as SUN in build_city_corner.py (baked far shadows)

var hero: HeroController
var _env := Environment.new()
var _sun := DirectionalLight3D.new()


func _ready() -> void:
	_light_and_sky()
	var city := (load(MODELS + "city_corner.glb") as PackedScene).instantiate() as Node3D
	add_child(city)
	for n in city.find_children("*", "CollisionShape3D"):
		((n as CollisionShape3D).shape as ConcavePolygonShape3D).backface_collision = true
	_paint(city)
	_lanterns(city)
	_mist()
	_park_ship()
	_apply_preset()
	GameSettings.settings_changed.connect(_apply_preset)

	hero = (load("res://scenes/player/hero.tscn") as PackedScene).instantiate() as HeroController
	hero.position = SPAWN
	add_child(hero)
	hero.cam_1p.far = 900.0
	hero.cam_3p.far = 900.0
	AudioDirector.play_ambience("mos_vespera_ambience", -9.0)
	_help()


func _physics_process(_delta: float) -> void:
	if hero.global_position.y < -18.0:  # canyon ledges further down would trap the player
		hero.respawn_at_start()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		get_tree().quit()


func _light_and_sky() -> void:
	_sun.basis = Basis.looking_at(-TO_SUN)
	_sun.light_color = Color(1.0, 0.85, 0.62)
	_sun.light_energy = 2.0
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.4
	add_child(_sun)

	var fill := DirectionalLight3D.new()  # cool bounce so shaded cliffs keep their shape
	fill.basis = Basis.looking_at(Vector3(0.75, -0.35, -0.45))
	fill.light_color = Color(0.84, 0.76, 0.92)
	fill.light_energy = 0.42
	fill.light_specular = 0.0
	add_child(fill)

	var mat := ShaderMaterial.new()
	mat.shader = load(HERE + "twilight_sky.gdshader")
	mat.set_shader_parameter("painting", load(KESSARA + "sky_kessara_twilight_raw.jpg"))
	mat.set_shader_parameter("energy", 1.25)
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.65, 0.61, 0.76)
	_env.ambient_light_energy = 0.95
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 3.0
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.90, 0.68, 0.58)
	_env.fog_density = 0.92
	_env.fog_depth_begin = 45.0
	_env.fog_depth_end = 620.0
	_env.fog_depth_curve = 0.75
	_env.fog_sky_affect = 0.0
	_env.fog_height = -16.0
	_env.fog_height_density = 0.035
	_env.glow_intensity = 0.5
	_env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)


func _apply_preset() -> void:
	var igpu := GameSettings.graphics_preset == "igpu"
	_env.glow_enabled = not igpu
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if igpu else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 75.0 if igpu else 130.0


func _painted(albedo: String, normal: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "painted.gdshader")
	m.set_shader_parameter("paint_tex", load(albedo))
	if normal != "":
		m.set_shader_parameter("normal_tex", load(normal))
	m.set_shader_parameter("mask_tex", load(MODELS + "rock_paint.png"))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _cloth(a: Color, b: Color, share: float, stripe: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE + "canvas.gdshader")
	m.set_shader_parameter("mask_tex", load(MODELS + "rock_paint.png"))
	m.set_shader_parameter("color_a", Vector3(a.r, a.g, a.b))
	m.set_shader_parameter("color_b", Vector3(b.r, b.g, b.b))
	m.set_shader_parameter("stripe_share", share)
	m.set_shader_parameter("stripe", stripe)
	return m


func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	return m


func _paint(city: Node3D) -> void:
	var rock := MODELS + "rock_paint.png"
	var rock_n := MODELS + "rock_normal.png"
	var glow := _flat(Color(1.0, 0.50, 0.13))
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.46, 0.10)
	glow.emission_energy_multiplier = 2.2
	var mats := {
		"rock_near": _painted(rock, rock_n, {"tone_only": true, "strata": 1.0, "metres_per_tile": 7.0, "normal_strength": 0.9}),
		"rock_mid": _painted(rock, rock_n, {"tone_only": true, "strata": 1.0, "metres_per_tile": 22.0, "normal_strength": 0.9}),
		"rock_far": _painted(rock, rock_n, {"tone_only": true, "strata": 1.0, "metres_per_tile": 60.0, "normal_strength": 0.6}),
		"m_flag": _painted(MODELS + "flagstone_paint.png", MODELS + "flagstone_normal.png", {"metres_per_tile": 8.0, "normal_strength": 0.8}),
		"m_stone": _painted(rock, rock_n, {"tone_only": true, "metres_per_tile": 3.4, "normal_strength": 0.55}),
		"m_plaster": _painted(KESSARA + "adobe_plaster_albedo.png", KESSARA + "adobe_plaster_normal.png", {"metres_per_tile": 5.0, "normal_strength": 0.7, "wear": 0.19, "wear_color": Vector3(0.74, 0.49, 0.36)}),
		"m_wood": _painted(KESSARA + "weathered_wood_albedo.png", "", {"use_uv": true, "metres_per_tile": 1.6, "gain": Vector3(1.15, 1.18, 1.22)}),
		"m_metal": _painted(KESSARA + "durasteel_panel_albedo.png", "", {"use_uv": true, "metres_per_tile": 5.0, "gain": Vector3(1.5, 1.35, 1.2), "rough": 0.62, "metal": 0.25}),
		"m_copper": _painted(KESSARA + "oxidized_bronze_albedo.png", "", {"use_uv": true, "metres_per_tile": 6.0, "gain": Vector3(1.02, 0.84, 0.80), "rough": 0.5, "metal": 0.35}),
		"m_clay": _painted(rock, rock_n, {"tone_only": true, "metres_per_tile": 1.5, "normal_strength": 0.2}),
		"m_grass": _painted(rock, rock_n, {"tone_only": true, "normal_strength": 0.0}),
		"m_dark": _flat(Color(0.045, 0.03, 0.04)),
		"m_glow": glow,
		"m_cloth_rust": _cloth(Color(0.70, 0.31, 0.19), Color(0.84, 0.60, 0.38), 0.30, 0.95),
		"m_cloth_ochre": _cloth(Color(0.80, 0.57, 0.28), Color(0.72, 0.43, 0.22), 0.22, 1.2),
		"m_cloth_teal": _cloth(Color(0.40, 0.46, 0.42), Color(0.62, 0.55, 0.43), 0.25, 1.3),
	}
	for n in city.find_children("*", "MeshInstance3D"):
		var mi := n as MeshInstance3D
		if mats.has(String(mi.name)):
			mi.material_override = mats[String(mi.name)]
		else:
			push_warning("city_corner: no material for " + mi.name)
		if mi.name in [&"rock_mid", &"rock_far", &"m_grass", &"m_glow", &"m_dark"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lanterns(city: Node3D) -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.62, 0.25, 0.55))
	fade.set_color(1, Color(1.0, 0.45, 0.10, 0.0))
	fade.add_point(0.3, Color(1.0, 0.52, 0.16, 0.16))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	for n in city.find_children("light_*", "Node3D"):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.28)
		l.light_energy = 2.6
		l.omni_range = 8.0
		l.omni_attenuation = 1.3
		n.add_child(l)
		var halo := Sprite3D.new()
		halo.texture = tex
		halo.pixel_size = 0.034
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		n.add_child(halo)


func _mist() -> void:
	for spec: Array in [
		[Vector3(46.0, -26.0, -50.0), Vector2(120.0, 32.0), 0.45],
		[Vector3(60.0, -22.0, -125.0), Vector2(220.0, 44.0), 0.55],
		[Vector3(90.0, -20.0, -255.0), Vector2(460.0, 52.0), 0.6],
	]:
		var q := QuadMesh.new()
		q.size = spec[1]
		var m := ShaderMaterial.new()
		m.shader = load(HERE + "mist.gdshader")
		m.set_shader_parameter("mask_tex", load(MODELS + "rock_paint.png"))
		m.set_shader_parameter("opacity", spec[2])
		q.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.position = spec[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _park_ship() -> void:
	var ship := (load("res://assets/models/ships/ship_yt1300.glb") as PackedScene).instantiate() as Node3D
	ship.position = Vector3(28.2, 0.33, 1.5)
	ship.rotation_degrees.y = 115.0
	add_child(ship)
	for n in ship.find_children("*", "MeshInstance3D"):
		var mi := n as MeshInstance3D
		mi.create_trimesh_collision()
		for i in mi.mesh.get_surface_count():  # engines off, hull warmed to the evening light
			var m := (mi.mesh.surface_get_material(i) as BaseMaterial3D).duplicate() as BaseMaterial3D
			m.emission_energy_multiplier *= 0.15
			m.albedo_color *= Color(0.80, 0.74, 0.68)
			mi.set_surface_override_material(i, m)


func _help() -> void:
	var label := Label.new()
	label.text = "City sample   WASD walk   Shift run   Space jump   V camera   Esc quit"
	label.position = Vector2(16, 12)
	label.modulate = Color(1, 1, 1, 0.75)
	var layer := CanvasLayer.new()
	layer.name = "Help"
	layer.add_child(label)
	add_child(layer)
