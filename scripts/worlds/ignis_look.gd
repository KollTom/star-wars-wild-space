class_name IgnisLook
extends RefCounted
# Materials, light and air of Ignis Prime. The rocks share the painted shader and stone textures of Kessara.

const TEX := "res://assets/textures/ignis/"
const TO_SUN := Vector3(-0.60, 0.52, 0.52)  # same as kit.SUN in tools/blender_scripts/ignis/build_land.py
const FOG_COLOR := Color(0.50, 0.29, 0.24)
const FOG_BEGIN := 110.0
const FOG_END := 630.0  # land beyond 540 m may already have wrapped to the other side
const FOG_CURVE := 1.15

static var _mats: Dictionary = {}


static func material(id: String) -> Material:
	if _mats.is_empty():
		_mats = {
			"rock": _textured("worn_rock", {"rock_tex": "ignis_rock", "rock_normal": "ignis_rock_normal", "crust_tex": "ignis_crust", "crust_normal": "ignis_crust_normal", "ground_map": "ignis_ground_paint"}),
			"stone": KessaraLook._painted("rock_paint", "rock_normal", {"tone_only": true, "metres_per_tile": 3.6, "normal_strength": 0.6, "shade_tint": Vector3(0.50, 0.40, 0.48)}),
			"glow": KessaraLook.material("glow"),
			"metal": KessaraLook.material("metal"),
			"leaf": KessaraLook.material("leaf"),
			"ground": _textured("ignis_ground", {"paint_map": "ignis_ground_paint", "mask_map": "ignis_ground_mask", "crust_tex": "ignis_crust", "crust_normal": "ignis_crust_normal"}),
			"lava": _textured("ignis_lava", {"crust_tex": "ignis_crust"}),
			"smoke": _textured("ignis_smoke", {}),
		}
		_mats["rock"].set_shader_parameter("lava_glow", 4.5)
		_mats["rock"].set_shader_parameter("grit_tex", load(KessaraLook.TEX + "rock_paint.png"))
		_mats["ground"].set_shader_parameter("grain_tex", load(KessaraLook.TEX + "rock_paint.png"))
		_mats["lava"].set_shader_parameter("grain_tex", load(KessaraLook.TEX + "rock_paint.png"))
		_mats["smoke"].set_shader_parameter("noise_tex", load(KessaraLook.TEX + "rock_paint.png"))
	return _mats[id]


static func _textured(shader: String, textures: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(KessaraLook.SHADERS + shader + ".gdshader")
	for k: String in textures:
		m.set_shader_parameter(k, load(TEX + textures[k] + ".png"))
	return m


static func light(sun: DirectionalLight3D, env: Environment, fill: DirectionalLight3D) -> void:
	KessaraLook.light(sun, env, fill)
	sun.basis = Basis.looking_at(-TO_SUN)
	sun.light_color = Color(1.0, 0.78, 0.62)
	sun.light_energy = 2.1
	env.ambient_light_color = Color(0.64, 0.54, 0.60)
	env.ambient_light_energy = 1.05
	env.fog_light_color = FOG_COLOR
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_depth_curve = FOG_CURVE
	env.fog_height_density = 0.0
	fill.basis = Basis.looking_at(Vector3(0.70, 0.25, -0.60))  # red glow from the lava below
	fill.light_color = Color(1.0, 0.52, 0.36)
	fill.light_energy = 0.40
