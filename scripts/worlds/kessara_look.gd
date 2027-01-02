class_name KessaraLook
extends RefCounted
# Materials, light and air of the new Kessara. Models carry their paint in vertex colours; mesh objects are named
# <group>__<material>, and paint() gives each one its material.

const TEX := "res://assets/textures/kessara/"
const SHADERS := "res://assets/shaders/"
const TO_SUN := Vector3(0.74, 0.44, 0.50)  # same as SUN in tools/blender_scripts/kessara/kit.py
const FOG_COLOR := Color(0.90, 0.68, 0.58)
const FOG_BEGIN := 100.0
const FOG_END := 630.0  # land beyond 540 m may already have wrapped to the other side
const FOG_CURVE := 0.85
const SKY_ENERGY := 1.25
const NO_SHADOW: Array[String] = ["grass", "glow", "dark", "flag", "leaf", "amber", "teal", "cyan", "red", "water", "lava", "pool", "beam", "veil", "gloom", "pane"]

static var _mats: Dictionary = {}
static var _gas: ShaderMaterial


static func material(id: String) -> Material:
	if id == "lava":
		return IgnisLook.material(id)
	if id in ["pool", "beam", "veil", "gloom", "pane"]:
		return VireliaLook.material(id)
	if _mats.is_empty():
		_build()
	if not _mats.has(id):
		push_warning("KessaraLook: no material " + id)
		return _mats["stone"]
	return _mats[id]


static func paint(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var parts := String(mi.name).split("__")
		if parts.size() < 2:
			continue
		mi.material_override = material(parts[1])
		if parts[1] in NO_SHADOW:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func ground() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "kessara_ground.gdshader")
	m.set_shader_parameter("paint_map", load(TEX + "kessara_ground_paint.png"))
	m.set_shader_parameter("mask_map", load(TEX + "kessara_ground_mask.png"))
	m.set_shader_parameter("grain_tex", load(TEX + "rock_paint.png"))
	m.set_shader_parameter("grain_normal", load(TEX + "rock_normal.png"))
	m.set_shader_parameter("flag_tex", load(TEX + "flagstone_paint.png"))
	return m


static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "kessara_dusk_sky.gdshader")
	m.set_shader_parameter("painting", load(TEX + "sky_kessara_twilight_raw.jpg"))
	m.set_shader_parameter("band", load(TEX + "sky_kessara_band.png"))
	m.set_shader_parameter("energy_multiplier", SKY_ENERGY)
	return m


static func mist(size: Vector2, opacity: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "kessara_mist.gdshader")
	m.set_shader_parameter("mask_tex", load(TEX + "rock_paint.png"))
	m.set_shader_parameter("opacity", opacity)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func gas() -> ShaderMaterial:
	if _gas == null:
		_gas = ShaderMaterial.new()
		_gas.shader = load(SHADERS + "canyon_gas.gdshader")
		_gas.set_shader_parameter("noise_tex", load(TEX + "rock_paint.png"))
	return _gas


## Sun and environment as painted; mos_vespera.gd keeps blending fog and sky with altitude on top of this.
static func light(sun: DirectionalLight3D, env: Environment, fill: DirectionalLight3D) -> void:
	sun.basis = Basis.looking_at(-TO_SUN)
	sun.light_color = Color(1.0, 0.85, 0.62)
	sun.light_energy = 2.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.61, 0.76)
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = FOG_COLOR
	env.fog_density = 1.0
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_depth_curve = FOG_CURVE
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0
	env.fog_height = -16.0
	env.fog_height_density = 0.035
	env.sky_rotation = Vector3.ZERO
	# Cool bounce so shaded cliffs keep their shape
	fill.basis = Basis.looking_at(Vector3(0.75, -0.35, -0.45))
	fill.light_color = Color(0.84, 0.76, 0.92)
	fill.light_energy = 0.42
	fill.light_specular = 0.0


static func _painted(albedo: String, normal: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "kessara_painted.gdshader")
	m.set_shader_parameter("paint_tex", load(TEX + albedo + ".png"))
	if normal != "":
		m.set_shader_parameter("normal_tex", load(TEX + normal + ".png"))
	m.set_shader_parameter("mask_tex", load(TEX + "rock_paint.png"))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## Leaves and grass are single sheets seen from both sides.
static func _leaf(params: Dictionary) -> ShaderMaterial:
	var m := _painted("rock_paint", "", params)
	var two_sided := Shader.new()
	two_sided.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
	m.shader = two_sided
	return m


static func _cloth(a: Color, b: Color, share: float, stripe: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "kessara_canvas.gdshader")
	m.set_shader_parameter("mask_tex", load(TEX + "rock_paint.png"))
	m.set_shader_parameter("color_a", Vector3(a.r, a.g, a.b))
	m.set_shader_parameter("color_b", Vector3(b.r, b.g, b.b))
	m.set_shader_parameter("stripe_share", share)
	m.set_shader_parameter("stripe", stripe)
	return m


static func _flat(col: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


static func _crystal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()  # facets stay readable: most of the colour comes from light, not glow
	m.albedo_color = Color(0.30, 0.80, 0.95)
	m.roughness = 0.12
	m.metallic_specular = 0.9
	m.rim_enabled = true
	m.rim = 0.8
	m.emission_enabled = true
	m.emission = Color(0.06, 0.42, 0.62)
	m.emission_energy_multiplier = 0.55
	return m


## Mountains, cliffs and boulders. The chipped rock and gravel textures are the ones of Ignis Prime.
static func _worn_rock() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "worn_rock.gdshader")
	var textures := {"rock_tex": "ignis/ignis_rock", "rock_normal": "ignis/ignis_rock_normal", "crust_tex": "ignis/ignis_crust", "crust_normal": "ignis/ignis_crust_normal", "grit_tex": "kessara/rock_paint", "ground_map": "kessara/kessara_ground_paint"}
	for k: String in textures:
		m.set_shader_parameter(k, load("res://assets/textures/%s.png" % textures[k]))
	m.set_shader_parameter("gravel", 0.0)  # sand has drifted over everything level
	m.set_shader_parameter("level_tone", 0.96)
	m.set_shader_parameter("ground_share", 0.90)
	m.set_shader_parameter("shade_tint", Vector3(0.50, 0.42, 0.62))
	m.set_shader_parameter("band_dark", Vector3(0.84, 0.76, 0.80))
	m.set_shader_parameter("band_light", Vector3(1.10, 1.12, 1.08))
	return m


static func _water() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + "water_pool.gdshader")
	m.set_shader_parameter("shallow_color", Color(0.20, 0.66, 0.62))
	m.set_shader_parameter("deep_color", Color(0.05, 0.36, 0.42))
	m.set_shader_parameter("kyber_glint_color", Color(0.34, 0.74, 0.70))
	m.set_shader_parameter("wave_amp", 0.02)
	return m


static func _build() -> void:
	# Tile sizes divide 1440 m, so nothing jumps where the world wraps around.
	_mats = {
		"rock": _worn_rock(),
		"flag": _painted("flagstone_paint", "flagstone_normal", {"metres_per_tile": 8.0, "normal_strength": 0.8}),
		"stone": _painted("rock_paint", "rock_normal", {"tone_only": true, "metres_per_tile": 3.6, "normal_strength": 0.55}),
		"plaster": _painted("adobe_plaster_albedo", "adobe_plaster_normal", {"metres_per_tile": 5.0, "normal_strength": 0.7, "wear": 0.15, "wear_color": Vector3(0.74, 0.49, 0.36)}),
		"wood": _painted("weathered_wood_albedo", "", {"use_uv": true, "metres_per_tile": 1.6, "gain": Vector3(1.15, 1.18, 1.22)}),
		"metal": _painted("durasteel_panel_albedo", "", {"use_uv": true, "metres_per_tile": 5.0, "gain": Vector3(1.5, 1.35, 1.2), "rough": 0.62, "metal": 0.25}),
		"copper": _painted("oxidized_bronze_albedo", "", {"use_uv": true, "metres_per_tile": 6.0, "gain": Vector3(1.02, 0.84, 0.80), "rough": 0.5, "metal": 0.35}),
		"bone": _painted("rock_paint", "rock_normal", {"tone_only": true, "metres_per_tile": 4.0, "normal_strength": 0.35}),
		"clay": _painted("rock_paint", "rock_normal", {"tone_only": true, "metres_per_tile": 1.5, "normal_strength": 0.2}),
		"grass": _leaf({"tone_only": true, "normal_strength": 0.0}),
		"dark": _flat(Color(0.045, 0.03, 0.04)),
		"glow": _flat(Color(1.0, 0.48, 0.12), 2.2),
		"amber": _flat(Color(1.0, 0.62, 0.28), 0.9),
		"teal": _flat(Color(0.20, 0.62, 0.55), 0.35),
		"leaf": _leaf({"tone_only": true, "normal_strength": 0.0, "shade_tint": Vector3(0.55, 0.60, 0.50)}),
		"water": _water(),
		"cyan": _flat(Color(0.25, 0.85, 1.0), 1.6),
		"crystal": _crystal(),
		"red": _flat(Color(1.0, 0.16, 0.08), 1.8),
		"cloth_rust": _cloth(Color(0.70, 0.31, 0.19), Color(0.84, 0.60, 0.38), 0.30, 0.95),
		"cloth_ochre": _cloth(Color(0.80, 0.57, 0.28), Color(0.72, 0.43, 0.22), 0.22, 1.2),
		"cloth_teal": _cloth(Color(0.40, 0.46, 0.42), Color(0.62, 0.55, 0.43), 0.25, 1.3),
		"cloth_plum": _cloth(Color(0.45, 0.24, 0.32), Color(0.74, 0.50, 0.36), 0.28, 1.1),
	}
