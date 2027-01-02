class_name IgnisWeather
extends Node3D

# Eruptions and ash storms of Ignis Prime. The clock decides, so co-op friends get the same weather without any messages.
# Eruption: the ground shakes, then hot rocks fall around the hero until it is over. A roof or a rock overhead protects.
# Ash storm: everybody sees less far, the enemies too. A mission can keep an eruption going with force_eruption().

const SLOT := 900  # seconds; each has one storm and one eruption, at a time that differs from slot to slot
const STORM_SEC := 90.0
const ERUPTION_SEC := 32.0
const WARN_SEC := 5.0  # shaking before the first rock
const FALL_SEC := 1.3
const ROCK_REACH := 2.4
const ROCK_DAMAGE := 16.0
const TOWN_PEACE := 26.0  # metres around a town where no rocks fall

static var sight := 1.0  # how far enemies on this planet see compared to a clear day

var world: Node3D  # MosVespera
var storm := 0.0  # 0..1

var _forced_t := 0.0
var _since := -1.0  # seconds since this eruption began, below 0 = none
var _next_rock := 0.0
var _n := 0
var _ash: GPUParticles3D


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "IgnisWeather"


func _exit_tree() -> void:
	sight = 1.0


## What the clock says for this moment: {"storm": bool, "eruption": bool}
static func plan(unix: float) -> Dictionary:
	var slot: int = int(unix / SLOT)
	var t: float = unix - float(slot * SLOT)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(slot)
	var storm_at: float = rng.randf_range(30.0, 330.0)
	var eruption_at: float = rng.randf_range(480.0, 840.0)
	return {"storm": t >= storm_at and t < storm_at + STORM_SEC, "eruption": t >= eruption_at and t < eruption_at + ERUPTION_SEC}


## Call it every frame while the eruption should go on
func force_eruption() -> void:
	_forced_t = 0.5


func _process(delta: float) -> void:
	var here: bool = is_visible_in_tree() and not world._in_orbit_view
	var now: Dictionary = plan(Time.get_unix_time_from_system())
	storm = move_toward(storm, 1.0 if here and bool(now["storm"]) else 0.0, delta / 8.0 if here else 1.0)
	sight = lerpf(1.0, 0.45, storm)
	_show_ash()
	_forced_t -= delta
	if not here or world._player_mode == "pilot" or not (_forced_t > 0.0 or bool(now["eruption"]) and not _in_town(world._mission_dir._observer())):
		_since = -1.0
		return
	if world._intro_cutscene.is_playing():
		return
	if _since < 0.0:
		_since = 0.0
		_next_rock = WARN_SEC
		GameEvents.toast_message.emit("The ground shakes. Get under a roof or a rock!")
		AudioDirector.play_sfx("ship_explosion", -6.0, 0.05, 0.4)
		_scare_animals()
	_since += delta
	if fmod(_since, 1.5) < delta:
		GameEvents.request_shake.emit(0.28)
		AudioDirector.play_sfx("ship_explosion", -16.0, 0.1, 0.4)
	if _since >= _next_rock:
		_next_rock = _since + randf_range(0.45, 0.8)
		_n += 1
		var at: Vector3 = world._mission_dir._observer()
		if _n % 4 != 0:  # every fourth one comes straight for the hero, who has to keep moving
			at += Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(3.0, 15.0)
		_drop_rock(at)


func _in_town(at: Vector3) -> bool:
	for r: Dictionary in IgnisTerrainBuilder.REGIONS.values():
		if str(r["kind"]) in ["city", "town"]:
			var d := Vector2(wrapf(at.x - r["pos"].x, -720.0, 720.0), wrapf(at.z - r["pos"].y, -720.0, 720.0))
			if d.length() < float(r["flat_r"]) + TOWN_PEACE:
				return true
	return false


func _scare_animals() -> void:
	for zoo: CreatureWorld in get_tree().get_nodes_in_group("creature_world"):
		if zoo.is_visible_in_tree():
			for g in zoo.groups:
				if g.awake and g.owner_id == 0:
					g.hear(g.centre() + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 12.0, true)


func _drop_rock(at: Vector3) -> void:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 55.0, at + Vector3.DOWN * 30.0, 1))
	if hit.is_empty():
		return
	var to: Vector3 = hit["position"]
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = ROCK_REACH
	disc.bottom_radius = ROCK_REACH
	disc.height = 0.06
	disc.radial_segments = 24
	disc.rings = 1
	disc.material = _glow(Color(1.0, 0.36, 0.06, 0.5))
	ring.mesh = disc
	var rock := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = randf_range(0.45, 0.8)
	ball.height = ball.radius * 1.7
	ball.radial_segments = 7
	ball.rings = 4
	ball.material = _glow(Color(1.0, 0.44, 0.12, 1.0))
	rock.mesh = ball
	for n: MeshInstance3D in [ring, rock]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.top_level = true
		add_child(n)
	ring.global_position = to + Vector3.UP * 0.08
	ring.scale = Vector3(0.15, 1.0, 0.15)
	rock.global_position = to + Vector3(randf_range(-14.0, 14.0), 46.0, randf_range(-14.0, 14.0))
	rock.rotation = Vector3(randf(), randf(), randf()) * TAU
	var tw := rock.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3.ONE, FALL_SEC)
	tw.tween_property(rock, "global_position", to, FALL_SEC).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(func() -> void:
		ring.queue_free()
		rock.queue_free()
		_land(to))


func _land(at: Vector3) -> void:
	VehicleCrashFX.spawn_impact_vfx(world, at, "hard")
	AudioDirector.play_sfx_3d("ship_explosion", at, -8.0, 0.15, 60.0)
	var hero: Node3D = world._hero
	if world._player_mode == "foot" and hits(at, hero.global_position):
		hero.health.take_damage(ROCK_DAMAGE, false, at, "explosion")


## A rock that lands on the roof above somebody does not hurt them
static func hits(rock: Vector3, feet: Vector3) -> bool:
	return Vector2(rock.x - feet.x, rock.z - feet.z).length() < ROCK_REACH and rock.y < feet.y + 2.2 and rock.y > feet.y - 3.0


func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _show_ash() -> void:
	if storm <= 0.0:
		if _ash != null:
			_ash.visible = false
		return
	if _ash == null:
		_ash = GPUParticles3D.new()
		_ash.amount = 900
		_ash.lifetime = 3.0
		_ash.top_level = true
		_ash.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(16.0, 7.0, 16.0)
		pm.direction = Vector3(1.0, -0.2, 0.35)
		pm.spread = 12.0
		pm.initial_velocity_min = 6.0
		pm.initial_velocity_max = 12.0
		pm.gravity = Vector3(0.0, -0.8, 0.0)
		_ash.process_material = pm
		var flake := QuadMesh.new()
		flake.size = Vector2(0.10, 0.10)
		var m := _glow(Color(0.62, 0.57, 0.54, 0.7))
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		flake.material = m
		_ash.draw_pass_1 = flake
		add_child(_ash)
	_ash.visible = true
	_ash.amount_ratio = storm
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		_ash.global_position = cam.global_position - Vector3(8.0, 0.0, 3.0)
