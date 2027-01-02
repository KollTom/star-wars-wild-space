class_name HeroFire
extends Node3D

# A hero on fire: flames, smoke and embers on the bones, soot with glowing edges on the clothes, light, crackling, and
# arms that beat at the flames. Costs health until the fire goes out on its own. Child of HeroController and of
# RemoteHero; friends only see it (health stays null), CoopSync sends how long it still burns.

const TICK := 0.5
const TICK_DAMAGE := 3.0
const SHADERS := "res://assets/shaders/"
# Bone, metres along it with flames, flame size, how many
const FLAMES: Array = [
	["Head", 0.12, 0.20, 2], ["Chest", 0.14, 0.36, 5], ["Spine", 0.10, 0.34, 4],
	["UpperArm.L", 0.20, 0.22, 3], ["UpperArm.R", 0.20, 0.22, 3], ["Forearm.L", 0.20, 0.20, 3], ["Forearm.R", 0.20, 0.20, 3],
	["Hand.L", 0.06, 0.16, 1], ["Hand.R", 0.06, 0.16, 1],
	["Thigh.L", 0.32, 0.28, 3], ["Thigh.R", 0.32, 0.28, 3], ["Shin.L", 0.34, 0.25, 3], ["Shin.R", 0.34, 0.25, 3],
]
const SMOKE := 9
const EMBERS := 12

static var _crackle: AudioStreamWAV

var left := 0.0  # seconds until it goes out
var strength := 0.0  # 0..1, what is seen
var calm := 0.0  # 0..1, set by the owner: the arms are busy with a weapon, no beating at the flames
var health: HealthComponent  # null: only to look at
var layers := 1  # of the model it burns on
var screen := false  # flames in the picture, first person

var _tick := 0.0
var _soot := 0.0
var _panic := 0.0
var _animator: HeroAnimator
var _spots: Array = []  # [bone index, offset in the bone, jitter] for each quad
var _quads: MultiMeshInstance3D
var _mat: ShaderMaterial
var _skin: ShaderMaterial
var _clothes: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _sound: AudioStreamPlayer3D
var _overlay: CanvasLayer
var _was := Vector3.INF
var _drift := Vector3.ZERO


func _init() -> void:
	name = "HeroFire"
	set_process(false)
	set_physics_process(false)


func is_burning() -> bool:
	return left > 0.0


func ignite(sec: float, animator: HeroAnimator) -> void:
	if health != null and (health.is_dead or health.invulnerable):
		return
	if left <= 0.0:
		_tick = TICK
		if health != null:
			AudioDirector.play_sfx("force_push", -12.0, 0.08, 0.6)  # a whoosh as the cloth catches
	left = maxf(left, sec)
	if animator != _animator or _quads == null:
		_take_off()
		_animator = animator
		if animator != null and animator.skeleton != null and DisplayServer.get_name() != "headless":
			_dress()
	set_process(true)
	set_physics_process(true)


func put_out() -> void:
	left = 0.0


func _physics_process(delta: float) -> void:
	if left <= 0.0:
		set_physics_process(false)
		return
	left = maxf(0.0, left - delta)
	if health == null:
		return
	if health.is_dead:
		put_out()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick += TICK
		health.take_damage(TICK_DAMAGE, false, global_position + Vector3.UP * 1.3, "fire")


func _process(delta: float) -> void:
	# The last second the flames get smaller
	strength = move_toward(strength, clampf(left / 1.2, 0.0, 1.0) if left > 0.0 else 0.0, delta * (4.0 if left > 0.0 else 1.6))
	_soot = move_toward(_soot, 1.0 if left > 0.0 else 0.0, delta * (0.55 if left > 0.0 else 0.22))
	_panic = move_toward(_panic, strength * (1.0 - calm), delta * 5.0)
	if _animator != null:
		_animator.set_on_fire(_panic)
	if _quads != null:
		_burn(delta)
	if strength <= 0.0 and _soot <= 0.0 and left <= 0.0:
		_take_off()
		set_process(false)


func _burn(delta: float) -> void:
	var skel: Skeleton3D = _animator.skeleton
	if not is_instance_valid(skel) or not skel.is_inside_tree():
		_take_off()
		return
	var here: Vector3 = skel.global_position
	if _was.is_finite() and _was.distance_to(here) < 5.0 and delta > 0.0:
		_drift = _drift.lerp(((_was - here) / delta).limit_length(9.0), 1.0 - exp(-7.0 * delta))
	_was = here
	_quads.visible = strength > 0.01 and is_visible_in_tree()
	_light.visible = _quads.visible
	_mat.set_shader_parameter("strength", strength)
	_mat.set_shader_parameter("drift", _drift * 0.5)
	_skin.set_shader_parameter("soot", _soot * 0.50)
	_skin.set_shader_parameter("ember", clampf(_soot * 1.6 - 0.25, 0.0, 1.0))
	_quads.global_transform = Transform3D(Basis.IDENTITY, here)
	for i in _spots.size():
		var s: Array = _spots[i]
		_quads.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, skel.global_transform * (skel.get_bone_global_pose(s[0]) * (s[1] as Vector3)) + s[2] - here))
	var t: float = Time.get_ticks_msec() * 0.001
	_light.light_energy = strength * (2.3 + 0.5 * sin(t * 17.0) + 0.4 * sin(t * 29.0 + 1.0))
	_sound.volume_db = linear_to_db(maxf(strength, 0.001)) - 3.0
	if _overlay != null:
		_overlay.visible = screen and strength > 0.01
		((_overlay.get_child(0) as ColorRect).material as ShaderMaterial).set_shader_parameter("strength", strength)


func _dress() -> void:
	var noise: Texture2D = load(KessaraLook.TEX + "rock_paint.png")
	var skel: Skeleton3D = _animator.skeleton
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var data: Array[Color] = []
	# Smoke first, it is drawn behind the flames
	for kind: int in [0, 1, 2]:
		var n: int = [SMOKE, 1, EMBERS][kind]
		for f: Array in ([["Chest", 0.1, 0.0, n]] if kind != 1 else FLAMES):
			var bone: int = skel.find_bone(f[0])
			if bone == -1:
				continue
			for k: int in f[3]:
				var wide: float = float(f[2]) * 0.30 if kind == 1 else 0.22
				_spots.append([bone, Vector3(0.0, float(f[1]) * (k + 0.5) / float(f[3]), 0.0),
					Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6) if kind != 2 else rng.randf_range(-3.0, 1.5), rng.randf_range(-1.0, 1.0)) * wide])
				data.append(Color(rng.randf(), float(f[2]) * rng.randf_range(0.85, 1.15) if kind == 1 else (0.62 if kind == 0 else rng.randf_range(0.012, 0.026)), rng.randf(), float(kind)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = _spots.size()
	for i in data.size():
		mm.set_instance_custom_data(i, data[i])
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADERS + "hero_fire.gdshader")
	_mat.set_shader_parameter("noise_tex", noise)
	_quads = MultiMeshInstance3D.new()
	_quads.multimesh = mm
	_quads.material_override = _mat
	_quads.layers = layers
	_quads.top_level = true
	_quads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quads.custom_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 8, 10))
	_quads.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_quads)
	_skin = ShaderMaterial.new()
	_skin.shader = load(SHADERS + "hero_scorch.gdshader")
	_skin.set_shader_parameter("noise_tex", noise)
	for n in skel.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin != null and mi.material_overlay == null:
			mi.material_overlay = _skin
			_clothes.append(mi)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.50, 0.16)
	_light.omni_range = 6.5
	_light.position = Vector3(0.0, 1.5, 0.0)
	add_child(_light)
	if _crackle == null:
		_crackle = load("res://assets/audio/fire_burning.wav")
		_crackle.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_crackle.loop_end = int(_crackle.get_length() * _crackle.mix_rate)
	_sound = AudioStreamPlayer3D.new()
	_sound.stream = _crackle
	_sound.bus = &"SFX"
	_sound.max_distance = 40.0
	_sound.unit_size = 5.0
	_sound.volume_db = -60.0
	add_child(_sound)
	_sound.play(randf() * 2.0)
	if health != null:
		_overlay = CanvasLayer.new()
		_overlay.layer = 1  # below the HUD
		_overlay.visible = false
		var flames := ColorRect.new()
		flames.set_anchors_preset(Control.PRESET_FULL_RECT)
		flames.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load(SHADERS + "fire_screen.gdshader")
		m.set_shader_parameter("noise_tex", noise)
		flames.material = m
		_overlay.add_child(flames)
		add_child(_overlay)


func _take_off() -> void:
	for mi in _clothes:
		if is_instance_valid(mi) and mi.material_overlay == _skin:
			mi.material_overlay = null
	_clothes.clear()
	_spots.clear()
	_was = Vector3.INF
	_drift = Vector3.ZERO
	for n: Node in [_quads, _light, _sound, _overlay]:
		if is_instance_valid(n):
			n.queue_free()
	_quads = null
	_light = null
	_sound = null
	_overlay = null
	if is_instance_valid(_animator):
		_animator.set_on_fire(0.0)
