class_name OrbitArena
extends Node3D

# 6-DOF Orbital Dogfight Arena supporting Kessara, Ignis Prime & Virelia backdrops,
# asteroid belt, patrolling TIE squadron, Vintage Vector FlightHUD, and 2.2s Hyperspace Jumps.

const SHIP_SCENE := preload("res://scenes/ships/player_ship.tscn")
const HUD_SCENE := preload("res://scenes/flight/flight_hud.tscn")

const PLANET_THEMES: Dictionary = {
	"kessara": {"name": "Kessara", "color": Color(0.76, 0.48, 0.28), "atmo": Color(0.95, 0.68, 0.42), "sun": Color(1.0, 0.88, 0.68)},
	"ignis":   {"name": "Ignis Prime", "color": Color(0.26, 0.16, 0.14), "atmo": Color(0.96, 0.36, 0.14), "sun": Color(1.0, 0.62, 0.36)},
	"virelia": {"name": "Virelia", "color": Color(0.24, 0.42, 0.36), "atmo": Color(0.38, 0.84, 0.72), "sun": Color(0.78, 0.94, 0.98)},
}

var current_planet: String = "kessara"
var _ship: SixDofShip
var _hud: FlightHUD
var _planet_mesh: MeshInstance3D
var _planet_atmo: MeshInstance3D
var _sun: DirectionalLight3D
var _jumping: bool = false


func _ready() -> void:
	_setup_space_env()
	_spawn_planet_backdrop()
	_spawn_asteroids_and_stars()
	_spawn_player_ship()
	_spawn_tie_squadron()
	if not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _setup_space_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.018, 0.032)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.44, 0.58)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.62
	env.glow_bloom = 0.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-28.0, -45.0, 0.0)
	_sun.light_energy = 2.6
	_sun.shadow_enabled = true
	add_child(_sun)


func _spawn_planet_backdrop() -> void:
	_planet_mesh = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 280.0
	sp.height = 560.0
	sp.radial_segments = 32
	sp.rings = 16
	var pmat := StandardMaterial3D.new()
	pmat.roughness = 0.88
	sp.material = pmat
	_planet_mesh.mesh = sp
	_planet_mesh.position = Vector3(-160.0, -190.0, -680.0)
	add_child(_planet_mesh)

	_planet_atmo = MeshInstance3D.new()
	var asp := SphereMesh.new()
	asp.radius = 294.0
	asp.height = 588.0
	asp.radial_segments = 24
	asp.rings = 12
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	amat.cull_mode = BaseMaterial3D.CULL_FRONT
	asp.material = amat
	_planet_atmo.mesh = asp
	_planet_atmo.position = _planet_mesh.position
	add_child(_planet_atmo)
	_apply_planet_theme(current_planet)


func _apply_planet_theme(planet_id: String) -> void:
	current_planet = planet_id if PLANET_THEMES.has(planet_id) else "kessara"
	var t: Dictionary = PLANET_THEMES[current_planet]
	var pmat := _planet_mesh.mesh.material as StandardMaterial3D
	pmat.albedo_color = t["color"]
	var amat := _planet_atmo.mesh.material as StandardMaterial3D
	var acol: Color = t["atmo"]
	amat.albedo_color = Color(acol.r, acol.g, acol.b, 0.28)
	_sun.light_color = t["sun"]
	if _hud != null:
		_hud.set_planet_label(str(t["name"]))


func _spawn_asteroids_and_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.32, 0.28, 0.26)
	rock_mat.roughness = 0.94

	for i in 24:
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var s: float = rng.randf_range(3.5, 11.0)
		sm.radius = s
		sm.height = s * 1.8
		sm.radial_segments = 7
		sm.rings = 4
		sm.material = rock_mat
		rock.mesh = sm
		rock.scale = Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.15), rng.randf_range(0.7, 1.3))
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(95.0, 320.0)
		rock.position = Vector3(cos(ang) * dist, rng.randf_range(-55.0, 55.0), sin(ang) * dist - 140.0)
		rock.rotation = Vector3(rng.randf_range(0, PI), rng.randf_range(0, PI), rng.randf_range(0, PI))
		add_child(rock)

	# Crisp starfield points via MultiMeshInstance3D (1 draw call!)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 360
	var star_m := BoxMesh.new()
	star_m.size = Vector3(1.6, 1.6, 1.6)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.95, 0.96, 1.0)
	star_m.material = smat
	mm.mesh = star_m
	for i in 360:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var t := Transform3D(Basis(), dir * rng.randf_range(680.0, 960.0))
		mm.set_instance_transform(i, t)
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	add_child(stars)


func _spawn_player_ship() -> void:
	_ship = SHIP_SCENE.instantiate() as SixDofShip
	_ship.name = "PlayerShip"
	_ship.position = Vector3(0.0, 0.0, 0.0)
	add_child(_ship)

	var ship_id: String = str(HolonetNet.active_hero.get("equipped_ship", "xwing")) if HolonetNet != null else "xwing"
	if ship_id.begins_with("custom:") and HolonetNet != null:
		var found_bp: Dictionary = {}
		for bp_var in HolonetNet.get_blueprints():
			var d: Dictionary = bp_var
			if "custom:" + str(d.get("blueprint_id", "")) == ship_id:
				found_bp = d
				break
		if not found_bp.is_empty():
			_ship.load_ship_spec(ShipCatalog.from_custom_blueprint(found_bp))
		else:
			_ship.load_ship_spec(ShipCatalog.get_spec("xwing"))
	else:
		_ship.load_ship_spec(ShipCatalog.get_spec(ship_id))

	_hud = HUD_SCENE.instantiate() as FlightHUD
	_hud.name = "FlightHUD"
	add_child(_hud)
	_hud.bind_ship(_ship)
	_hud.set_planet_label(str(PLANET_THEMES[current_planet]["name"]))
	_hud.jump_planet_requested.connect(_on_jump_planet)
	_hud.land_requested.connect(_on_land)


func _spawn_tie_squadron() -> void:
	for i in 4:
		var tie := AIStarfighter.new()
		tie.name = "TIE_%d" % i
		tie.orbit_radius = 95.0 + float(i) * 28.0
		tie.orbit_height = -18.0 + float(i) * 14.0
		tie.position = Vector3(cos(i * 1.5) * 120.0, tie.orbit_height, -120.0 + sin(i * 1.5) * 120.0)
		add_child(tie)
		tie.set_target(_ship, self)


func _on_jump_planet(planet_id: String) -> void:
	if _jumping:
		return
	_jumping = true
	if _hud != null:
		_hud.play_hyperspace_effect(2.2)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_apply_planet_theme(planet_id)
			GameEvents.toast_message.emit("Arrived in %s orbit" % str(PLANET_THEMES[current_planet]["name"])))
	get_tree().create_timer(2.25).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_jumping = false)


func _on_land() -> void:
	get_tree().change_scene_to_file("res://scenes/worlds/kessara/mos_vespera.tscn")
