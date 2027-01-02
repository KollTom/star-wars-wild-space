class_name VireliaLook
extends RefCounted
# Materials, light and air of Virelia. Stone and timber share the painted shader and textures of Kessara.

const TEX := "res://assets/textures/virelia/"
const TO_SUN := Vector3(-0.52, 0.66, 0.38)  # same as kit.SUN in tools/blender_scripts/virelia/build_land.py
const FOG_COLOR := Color(0.54, 0.74, 0.67)
const FOG_BEGIN := 24.0
const FOG_END := 560.0  # land beyond 540 m may already have wrapped to the other side
const FOG_CURVE := 0.75
const SKY_ENERGY := 1.35
const NEAR_TREES := 54.0  # metres to where a tree changes to its far model

static var _mats: Dictionary = {}


static func material(id: String) -> Material:
	if _mats.is_empty():
		_build()
	return _mats[id] if _mats.has(id) else KessaraLook.material(id)


## Like KessaraLook.paint(), with the mossy stone, bark and leaves of Virelia.
static func paint(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var id := String(mi.name).get_slice("__", 1)
		if _mats.is_empty():
			_build()
		if _mats.has(id):
			mi.material_override = _mats[id]


static func _shader(file: String, textures: Dictionary, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(KessaraLook.SHADERS + file + ".gdshader")
	for k: String in textures:
		m.set_shader_parameter(k, load((KessaraLook.TEX if textures[k].begins_with("rock_") else TEX) + textures[k] + ".png"))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _build() -> void:
	const SHADE := Vector3(0.42, 0.50, 0.50)
	var mossy := {"tone_only": true, "shade_tint": SHADE, "ground_map": load(TEX + "virelia_ground_paint.png")}
	var bark := {"bark": "virelia_bark", "bark_normal": "virelia_bark_normal", "grain": "rock_paint"}
	var leaf := {"atlas": "virelia_leaves"}
	_mats = {
		"rock": _shader("virelia_rock", {"rock_tex": "virelia_rock", "rock_normal": "virelia_rock_normal", "grain": "rock_paint", "detail": "virelia_detail", "ground_map": "virelia_ground_paint"}),
		"stone": KessaraLook._painted("rock_paint", "rock_normal", mossy.merged({"metres_per_tile": 3.6, "normal_strength": 0.6, "ground_tops": 0.55, "gain": Vector3(1.04, 0.98, 0.84)})),
		"flag": KessaraLook._painted("flagstone_paint", "flagstone_normal", {"metres_per_tile": 8.0, "normal_strength": 0.8, "gain": Vector3(0.80, 0.92, 0.90), "shade_tint": SHADE}),
		"ground": _shader("virelia_ground", {"paint_map": "virelia_ground_paint", "mask_map": "virelia_ground_mask", "detail": "virelia_detail", "detail_normal": "virelia_detail_normal", "grain": "rock_paint"}),
		"water": _shader("virelia_water", {"grain": "rock_paint", "ripple": "rock_normal"}, {"crystals": _lagoon_crystals()}),
		"fall": _shader("virelia_fall", {"grain": "rock_paint"}),
		"wood": KessaraLook._painted("weathered_wood_albedo", "", {"use_uv": true, "metres_per_tile": 1.6, "gain": Vector3(2.1, 2.9, 4.0), "shade_tint": SHADE}),
		"crystal": _shader("virelia_crystal", {"grain": "rock_paint"}),
		"beam": _shader("virelia_beam", {}),
		"pool": _shader("virelia_water", {"grain": "rock_paint", "ripple": "rock_normal"}, {"shallow": Vector3(0.40, 0.86, 0.76), "deep": Vector3(0.10, 0.56, 0.54), "glow": 0.55}),
		"veil": _shader("virelia_veil", {"grain": "rock_paint"}, {"glow": 0.55}),
		"gloom": _shader("virelia_veil", {"grain": "rock_paint"}, {"far_color": Vector3(0.030, 0.026, 0.024)}),
		"pane": _pane(),
		"bark": _shader("virelia_bark", bark),
		"bark_near": _shader("virelia_bark", bark, {"to": NEAR_TREES}),
		"leaf": _shader("virelia_leaf", leaf),
		"leaf_near": _shader("virelia_leaf", leaf, {"to": NEAR_TREES}),
		"crown_shadow": _shader("virelia_crown_shadow", {}),
		"leaf_far": _shader("virelia_leaf_far", leaf, {"from": NEAR_TREES}),
	}
	(_mats["fall"] as Material).render_priority = 1  # its foam lies on the water


## Coloured window glass with daylight behind it
static func _pane() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.25, 1.25, 1.25)
	return m


## What the lagoon mirrors: the crystals of lagoon() in places_wild.py, as x, z, top above the sea level of the map, thickness
static func _lagoon_crystals() -> PackedVector4Array:
	var out := PackedVector4Array()
	for c: Array in [[200, 34.0, 4.4], [243, 33.0, 5.2], [283, 33.5, 7.0], [325, 35.0, 5.6], [5, 37.0, 3.0], [150, 35.0, 2.8], [175, 36.5, 1.6], [30, 34.5, 1.6], [262, 36.0, 2.0], [305, 36.5, 2.2]]:
		var a := deg_to_rad(c[0])
		out.append(Vector4(cos(a) * c[1], sin(a) * c[1], c[2] * 2.35 + 1.1, c[2] * 0.44))
	return out


## One kind of the ground field, see virelia_field.gdshader
static func field(params: Dictionary, heights: Texture2D, solid: bool) -> ShaderMaterial:
	var m := _shader("virelia_field_solid" if solid else "virelia_field", {"atlas": "virelia_leaves", "mask_map": "virelia_ground_mask", "paint_map": "virelia_ground_paint", "grain": "rock_paint", "floor_map": "virelia_floor"}, params)
	m.set_shader_parameter("height_map", heights)
	return m


## Sunbeams (beam) and mist between the trunks, see virelia_wood_air.gdshader
static func wood_air(params: Dictionary, heights: Texture2D) -> ShaderMaterial:
	var m := _shader("virelia_wood_air", {"mask_map": "virelia_ground_mask", "grain": "rock_paint"}, params)
	m.set_shader_parameter("height_map", heights)
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	return m


## 1 while the camera is below the water of the sunken vault: everything there lies in teal haze (see mos_vespera.gd)
static func under_water(camera: Camera3D) -> float:
	if camera == null or camera.global_position.y > VireliaPlaces.VAULT_WATER:
		return 0.0
	var d := camera.global_position - Vector3(-350.0, 0.0, 330.0)
	return 1.0 if Vector2(wrapf(d.x, -720.0, 720.0), wrapf(d.z, -720.0, 720.0)).length() < 46.0 else 0.0


## Painted sky with bright mist over the horizon and round the sun
static func sky() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(KessaraLook.SHADERS + "virelia_sky.gdshader")
	m.set_shader_parameter("panorama_tex", load("res://assets/textures/worlds/sky_virelia_mist.png"))
	m.set_shader_parameter("mist_color", FOG_COLOR)
	m.set_shader_parameter("to_sun", TO_SUN.normalized())
	return m


## Plants work out the same light by hand: change virelia_light.gdshaderinc with it
static func light(sun: DirectionalLight3D, env: Environment, fill: DirectionalLight3D) -> void:
	KessaraLook.light(sun, env, fill)
	sun.basis = Basis.looking_at(-TO_SUN)
	sun.light_color = Color(1.0, 0.93, 0.74)
	sun.light_energy = 1.9
	env.ambient_light_color = Color(0.55, 0.70, 0.66)
	env.ambient_light_energy = 0.95
	env.fog_light_color = FOG_COLOR
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.fog_depth_curve = FOG_CURVE
	env.fog_height_density = 0.0
	fill.basis = Basis.looking_at(Vector3(0.62, -0.30, -0.55))
	fill.light_color = Color(0.70, 0.92, 0.84)
	fill.light_energy = 0.40
