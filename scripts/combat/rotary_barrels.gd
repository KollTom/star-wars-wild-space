class_name RotaryBarrels
extends Node3D

# Everything that moves and glows on the machine gun: turning barrels, heat in the metal, muzzle flash, steam.
# The hero sets spin, heat and overheated. For a friend's gun only flash() is called, and the barrels follow the shots.

const TURN_SPEED: float = 26.0  # rad/s at full spin
const FLASH_SEC: float = 0.034
const HEAT_CODE: String = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform float heat = 0.0;
varying float along;
void vertex() { VERTEX += NORMAL * 0.0004; along = clamp((-VERTEX.z - 0.2) / 0.54, 0.0, 1.0); }
void fragment() {
	float h = clamp(heat * 1.5 - 0.5 + along * 0.35 * heat, 0.0, 1.0);
	float edge = 1.0 - abs(dot(NORMAL, VIEW)) * 0.45;
	ALBEDO = mix(vec3(0.75, 0.03, 0.0), vec3(1.0, 0.24, 0.03), h) * edge * 1.15;
	ALPHA = h * 0.85;
}"
const FLASH_CODE: String = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
uniform float seed = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float ray = 0.34 + 0.30 * pow(abs(cos(a * 3.0 + seed)), 5.0) + 0.16 * pow(abs(cos(a * 2.0 - seed * 1.7)), 9.0);
	float body = smoothstep(ray, 0.0, r);
	float core = smoothstep(0.24, 0.0, r);
	ALBEDO = (vec3(0.16, 0.62, 1.0) * body * 1.6 + vec3(1.0) * core * 1.4) * step(r, 1.0);
}"

static var _heat_shader: Shader
static var _flash_shader: Shader
static var _flash_quad: QuadMesh
static var _steam_mesh: QuadMesh

var spin: float = 0.0
var heat: float = 0.0
var overheated: bool = false
var _barrels: MeshInstance3D
var _heat_mat: ShaderMaterial
var _flash_mat: ShaderMaterial
var _flash: Node3D
var _steam: CPUParticles3D
var _flash_left: float = 0.0
var _shot_left: float = 0.0


func _init(gun: Node3D = null) -> void:
	name = "RotaryBarrels"
	if gun == null:
		return
	_barrels = gun.find_child("Barrels", true, false) as MeshInstance3D
	position = (gun.find_child("Muzzle", true, false) as Node3D).position
	if _heat_shader == null:
		_heat_shader = Shader.new()
		_heat_shader.code = HEAT_CODE
		_flash_shader = Shader.new()
		_flash_shader.code = FLASH_CODE
		_flash_quad = QuadMesh.new()
		_flash_quad.size = Vector2.ONE
		_steam_mesh = QuadMesh.new()
		_steam_mesh.size = Vector2(0.09, 0.09)
		var fade := GradientTexture2D.new()
		fade.fill = GradientTexture2D.FILL_RADIAL
		fade.fill_from = Vector2(0.5, 0.5)
		fade.fill_to = Vector2(0.5, 0.0)
		fade.width = 64
		fade.height = 64
		fade.gradient = Gradient.new()
		fade.gradient.set_color(0, Color(1, 1, 1, 0.55))
		fade.gradient.set_color(1, Color(1, 1, 1, 0.0))
		var puff := StandardMaterial3D.new()
		puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		puff.vertex_color_use_as_albedo = true
		puff.albedo_texture = fade
		_steam_mesh.material = puff
	_heat_mat = ShaderMaterial.new()
	_heat_mat.shader = _heat_shader
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = _flash_shader
	_flash = Node3D.new()
	_flash.visible = false
	add_child(_flash)
	# one star facing the shooter, two long tongues along the barrel
	for part: Array in [[Vector3.ZERO, Vector3(0.50, 0.50, 1.0), -0.02], [Vector3(0, 90, 0), Vector3(0.80, 0.26, 1.0), -0.15], [Vector3(90, 90, 0), Vector3(0.80, 0.26, 1.0), -0.15]]:
		var m := MeshInstance3D.new()
		m.mesh = _flash_quad
		m.material_override = _flash_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation_degrees = part[0]
		m.scale = part[1]
		m.position.z = part[2]
		_flash.add_child(m)
	_steam = CPUParticles3D.new()
	_steam.mesh = _steam_mesh
	_steam.emitting = false
	_steam.amount = 26
	_steam.lifetime = 0.9
	_steam.local_coords = false
	_steam.position.z = 0.26
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_steam.emission_box_extents = Vector3(0.03, 0.03, 0.22)
	_steam.direction = Vector3.UP
	_steam.spread = 24.0
	_steam.gravity = Vector3(0.0, 0.55, 0.0)
	_steam.initial_velocity_min = 0.15
	_steam.initial_velocity_max = 0.5
	_steam.scale_amount_min = 0.7
	_steam.scale_amount_max = 1.9
	_steam.color = Color(0.86, 0.90, 0.95, 0.5)
	_steam.color_ramp = Gradient.new()
	_steam.color_ramp.set_color(0, Color.WHITE)
	_steam.color_ramp.set_color(1, Color(1, 1, 1, 0))
	_steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_steam)


func flash(size: float = 1.0) -> void:
	_flash_left = FLASH_SEC
	_shot_left = 0.3
	_flash_mat.set_shader_parameter("seed", randf() * TAU)
	_flash.scale = Vector3.ONE * size * randf_range(0.75, 1.2)
	_flash.visible = true


func is_firing() -> bool:
	return _shot_left > 0.2


func follow_shots(delta: float) -> void:
	spin = move_toward(spin, 1.0 if _shot_left > 0.0 else 0.0, delta * (4.0 if _shot_left > 0.0 else 0.8))


func _process(delta: float) -> void:
	if _barrels == null:
		return
	_shot_left = maxf(0.0, _shot_left - delta)
	if spin > 0.0:
		_barrels.rotate_object_local(Vector3.BACK, -TURN_SPEED * spin * delta)
	if _flash.visible:
		_flash_left -= delta
		_flash.visible = _flash_left > 0.0
	# the glow is a second pass over the barrels, only while there is something to see
	var want: Material = _heat_mat if heat > 0.25 else null
	if _barrels.material_overlay != want:
		_barrels.material_overlay = want
	if want != null:
		_heat_mat.set_shader_parameter("heat", heat)
	_steam.emitting = overheated
