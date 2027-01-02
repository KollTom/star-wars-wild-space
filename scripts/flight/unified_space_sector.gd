class_name UnifiedSpaceSector
extends Node3D

# Single persistent Wild Space Sector containing Kessara, Ignis Prime, Virelia,
# local asteroid belts, nav buoys, and the fixed DS-1 Battle Station megastructure.
# Planets sit ~22,000m apart with floating-origin recentering beyond 8,000m.

signal origin_recentered(shift: Vector3, new_origin_offset: Vector3)

const GLIDE_SEC := 6.0
const FLOATING_ORIGIN_THRESHOLD: float = 8000.0
const ASTEROID_CULL_DISTANCE: float = 6500.0
const LANDABLE_PLANETS: PackedStringArray = ["kessara", "ignis", "virelia"]

# orbit_arrival_vertical of a planet = its radius + 1700: its top is then 900 m above the ground world, just below the height
# where the game changes over (ATMO_SWAP_DOWN_Y). Higher, and ships would fly through the inside of the ball.
const SECTOR_BODIES: Dictionary = {
	"kessara": {
		"id": "kessara",
		"name": "Kessara",
		"kind": "planet",
		"sector_pos": Vector3(0.0, 0.0, 0.0),
		"radius": 1050.0,
		"atmo_radius": 1086.0,
		"planet_type": 0,
		"rot_offset": 0.35,
		"atmo_color": Color(0.95, 0.68, 0.42),
		"sun_color": Color(1.0, 0.84, 0.62),
		"planet_color": Color(0.76, 0.48, 0.28),
		"orbit_arrival_vertical": Vector3(0.0, 2750.0, 0.0),
		"orbit_arrival_space": Vector3(240.0, 340.0, 1850.0),
	},
	"ignis": {
		"id": "ignis",
		"name": "Ignis Prime",
		"kind": "planet",
		"sector_pos": Vector3(19800.0, 820.0, -9600.0),
		"radius": 980.0,
		"atmo_radius": 1016.0,
		"planet_type": 1,
		"rot_offset": 1.15,
		"atmo_color": Color(0.96, 0.36, 0.14),
		"sun_color": Color(1.0, 0.62, 0.36),
		"planet_color": Color(0.26, 0.16, 0.14),
		"orbit_arrival_vertical": Vector3(0.0, 2680.0, 0.0),
		"orbit_arrival_space": Vector3(240.0, 320.0, 1780.0),
	},
	"virelia": {
		"id": "virelia",
		"name": "Virelia",
		"kind": "planet",
		"sector_pos": Vector3(11400.0, -640.0, 18900.0),
		"radius": 920.0,
		"atmo_radius": 958.0,
		"planet_type": 2,
		"rot_offset": 2.40,
		"atmo_color": Color(0.38, 0.84, 0.72),
		"sun_color": Color(0.78, 0.94, 0.98),
		"planet_color": Color(0.24, 0.42, 0.36),
		"orbit_arrival_vertical": Vector3(0.0, 2620.0, 0.0),
		"orbit_arrival_space": Vector3(220.0, 310.0, 1720.0),
	},
	"death_star": {
		"id": "death_star",
		"name": "DS-1 Battle Station",
		"kind": "megastructure",
		"sector_pos": Vector3(-16400.0, 1400.0, -14800.0),
		"radius": 280.0,
		"atmo_radius": 0.0,
		"planet_type": -1,
		"rot_offset": 0.0,
		"atmo_color": Color(0.92, 0.34, 0.28),
		"sun_color": Color(0.84, 0.88, 0.96),
		"planet_color": Color(0.46, 0.49, 0.54),
		"orbit_arrival_vertical": Vector3(0.0, 220.0, 920.0),
		"orbit_arrival_space": Vector3(0.0, 220.0, 920.0),
	},
}

var origin_offset: Vector3 = Vector3.ZERO
var _glide := Vector3.ZERO
var _glide_t: float = 0.0  # 1 to 0
var anchor_pos: Vector3 = Vector3.ZERO
var vertical_orbit_mode: bool = false
var _built: bool = false
var _bodies_root: Node3D
var _body_nodes: Dictionary = {}
var _planet_mats: Array[ShaderMaterial] = []
var _atmo_mats: Array[ShaderMaterial] = []
var _rotating_belts: Array[Node3D] = []
var _rotating_buoys: Array[Node3D] = []
var _stars_mesh: MultiMeshInstance3D
var _nebula_nodes: Array[Node3D] = []
var _planet_shader: Shader
var _atmo_shader: Shader
var _moon_shader: Shader


static func pairwise_planet_distances() -> Dictionary:
	var out: Dictionary = {}
	var ids: Array = SECTOR_BODIES.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = str(ids[i])
			var b: String = str(ids[j])
			var pa: Vector3 = SECTOR_BODIES[a]["sector_pos"]
			var pb: Vector3 = SECTOR_BODIES[b]["sector_pos"]
			out["%s_%s" % [a, b]] = pa.distance_to(pb)
	return out


func build_sector(initial_body_id: String = "kessara", p_anchor_pos: Vector3 = Vector3.ZERO, p_vertical_orbit: bool = false) -> void:
	anchor_pos = p_anchor_pos
	vertical_orbit_mode = p_vertical_orbit
	if _built:
		recenter_to_body(initial_body_id)
		return
	_built = true

	_planet_shader = load("res://assets/shaders/orbital_planet.gdshader") as Shader
	_atmo_shader = load("res://assets/shaders/orbital_atmo.gdshader") as Shader
	_moon_shader = load("res://assets/shaders/orbital_moon.gdshader") as Shader

	_bodies_root = Node3D.new()
	_bodies_root.name = "SectorBodiesRoot"
	add_child(_bodies_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.36, 0.31, 0.28)
	rock_mat.roughness = 0.94
	var ice_rock_mat := StandardMaterial3D.new()
	ice_rock_mat.albedo_color = Color(0.46, 0.50, 0.56)
	ice_rock_mat.roughness = 0.88

	for bid_var in SECTOR_BODIES.keys():
		var bid: String = str(bid_var)
		var spec: Dictionary = SECTOR_BODIES[bid]
		var holder := Node3D.new()
		holder.name = "SectorBody_%s" % bid
		holder.position = spec["sector_pos"]
		_bodies_root.add_child(holder)
		_body_nodes[bid] = holder

		if str(spec["kind"]) == "megastructure":
			_build_death_star(holder, float(spec["radius"]))
		else:
			_build_planet_node(holder, spec, rng, rock_mat, ice_rock_mat)
			_build_local_orbital_props(holder, bid, spec, rng, rock_mat, ice_rock_mat)

	_build_starfield(rng)
	_build_nebula_wisps(rng)
	recenter_to_body(initial_body_id)


func _build_planet_node(holder: Node3D, spec: Dictionary, _rng: RandomNumberGenerator, _rock_mat: StandardMaterial3D, _ice_rock_mat: StandardMaterial3D) -> void:
	var rad: float = float(spec["radius"])
	var atmo_rad: float = float(spec["atmo_radius"])
	var ptype: int = int(spec["planet_type"])
	var atmo_col: Color = spec["atmo_color"]

	# Low-draw-call LOD sphere (2 draw calls total per planet, always visible across sector!)
	var p_mi := MeshInstance3D.new()
	p_mi.name = "OrbitalPlanetSphere" if str(spec["id"]) == "kessara" else "PlanetSphere"
	var sp := SphereMesh.new()
	sp.radius = rad
	sp.height = rad * 2.0
	sp.radial_segments = 48
	sp.rings = 28
	if _planet_shader != null:
		var psm := ShaderMaterial.new()
		psm.shader = _planet_shader
		psm.set_shader_parameter("planet_type", ptype)
		psm.set_shader_parameter("rot_offset", float(spec["rot_offset"]))
		sp.material = psm
		_planet_mats.append(psm)
	else:
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = spec["planet_color"]
		pmat.roughness = 0.90
		sp.material = pmat
	p_mi.mesh = sp
	p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p_mi.visibility_range_end = 0.0
	holder.add_child(p_mi)

	if atmo_rad > rad:
		var a_mi := MeshInstance3D.new()
		a_mi.name = "OrbitalPlanetAtmoRim" if str(spec["id"]) == "kessara" else "PlanetAtmo"
		var asp := SphereMesh.new()
		asp.radius = atmo_rad
		asp.height = atmo_rad * 2.0
		asp.radial_segments = 40
		asp.rings = 22
		if _atmo_shader != null:
			var asm := ShaderMaterial.new()
			asm.shader = _atmo_shader
			asm.set_shader_parameter("atmo_color", atmo_col)
			asm.set_shader_parameter("intensity", 1.35)
			asm.set_shader_parameter("rim_power", 3.1)
			asp.material = asm
			_atmo_mats.append(asm)
		else:
			var amat := StandardMaterial3D.new()
			amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			amat.cull_mode = BaseMaterial3D.CULL_FRONT
			amat.albedo_color = Color(atmo_col.r, atmo_col.g, atmo_col.b, 0.34)
			asp.material = amat
		a_mi.mesh = asp
		a_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a_mi.visibility_range_end = 0.0
		holder.add_child(a_mi)


func _build_death_star(holder: Node3D, rad: float) -> void:
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.46, 0.49, 0.54)
	hull_mat.metallic = 0.62
	hull_mat.roughness = 0.58

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.20, 0.22, 0.26)
	dark_mat.metallic = 0.72
	dark_mat.roughness = 0.52

	var dish_mat := StandardMaterial3D.new()
	dish_mat.albedo_color = Color(0.32, 0.36, 0.40)
	dish_mat.metallic = 0.68
	dish_mat.roughness = 0.45

	var green_mat := StandardMaterial3D.new()
	green_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	green_mat.albedo_color = Color(0.38, 1.0, 0.42)

	var body_mi := MeshInstance3D.new()
	body_mi.name = "DeathStarHull"
	var sp := SphereMesh.new()
	sp.radius = rad
	sp.height = rad * 2.0
	sp.radial_segments = 48
	sp.rings = 28
	sp.material = hull_mat
	body_mi.mesh = sp
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_mi.visibility_range_end = 0.0
	holder.add_child(body_mi)

	# Equatorial trench band
	var trench := MeshInstance3D.new()
	trench.name = "EquatorialTrench"
	var tm := TorusMesh.new()
	tm.inner_radius = rad * 0.96
	tm.outer_radius = rad * 1.035
	tm.rings = 48
	tm.ring_segments = 8
	tm.material = dark_mat
	trench.mesh = tm
	trench.scale = Vector3(1.0, 0.32, 1.0)
	trench.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trench.visibility_range_end = 0.0
	holder.add_child(trench)

	# Superlaser dish ring & focal emitter on forward-facing upper hemisphere
	var dish_dir := Vector3(0.32, 0.42, 0.85).normalized()
	var dish_pivot := Node3D.new()
	dish_pivot.name = "SuperlaserDish"
	dish_pivot.position = dish_dir * (rad * 0.90)
	dish_pivot.look_at_from_position(dish_pivot.position, dish_dir * (rad * 2.0), Vector3.UP)
	holder.add_child(dish_pivot)

	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = rad * 0.20
	rm.outer_radius = rad * 0.28
	rm.rings = 32
	rm.ring_segments = 8
	rm.material = dish_mat
	rim.mesh = rm
	rim.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.visibility_range_end = 0.0
	dish_pivot.add_child(rim)

	var core := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = rad * 0.045
	cm.height = rad * 0.09
	cm.radial_segments = 12
	cm.rings = 8
	cm.material = green_mat
	core.mesh = cm
	core.position = Vector3(0.0, 0.0, -rad * 0.04)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.visibility_range_end = 0.0
	dish_pivot.add_child(core)

	# Subtle tactical approach ring (culled far away)
	var beacon := MeshInstance3D.new()
	beacon.name = "DockingApproachRing"
	var bm := TorusMesh.new()
	bm.inner_radius = rad * 1.42
	bm.outer_radius = rad * 1.46
	bm.rings = 40
	bm.ring_segments = 6
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(0.92, 0.34, 0.28, 0.34)
	bm.material = bmat
	beacon.mesh = bm
	beacon.rotation_degrees = Vector3(18.0, 0.0, -12.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.visibility_range_end = ASTEROID_CULL_DISTANCE
	beacon.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	holder.add_child(beacon)


func _build_local_orbital_props(holder: Node3D, bid: String, spec: Dictionary, rng: RandomNumberGenerator, rock_mat: StandardMaterial3D, ice_rock_mat: StandardMaterial3D) -> void:
	var rad: float = float(spec["radius"])
	var belt_center_y: float = rad + 1700.0 if vertical_orbit_mode else 0.0
	var belt_count: int = 180 if bid == "kessara" else 110

	# 1. Local Asteroid Belt (1 MultiMesh draw call, culled beyond 6,500m!)
	var belt_mm := MultiMesh.new()
	belt_mm.transform_format = MultiMesh.TRANSFORM_3D
	belt_mm.instance_count = belt_count
	var belt_rock := SphereMesh.new()
	belt_rock.radius = 1.0
	belt_rock.height = 1.75
	belt_rock.radial_segments = 6
	belt_rock.rings = 3
	belt_rock.material = rock_mat if bid != "virelia" else ice_rock_mat
	belt_mm.mesh = belt_rock
	for i in belt_count:
		var ba: float = rng.randf_range(0.0, TAU)
		var br: float = rng.randf_range(rad * 1.45, rad * 3.85)
		var by: float = sin(ba) * br * 0.08 + rng.randf_range(-240.0, 260.0)
		var bsc: float = rng.randf_range(5.0, 22.0)
		var bas := Basis.from_euler(Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU)))
		bas = bas.scaled(Vector3(bsc * rng.randf_range(0.7, 1.4), bsc * rng.randf_range(0.5, 1.1), bsc * rng.randf_range(0.7, 1.3)))
		belt_mm.set_instance_transform(i, Transform3D(bas, Vector3(cos(ba) * br, by, sin(ba) * br)))
	var belt_mmi := MultiMeshInstance3D.new()
	belt_mmi.name = "AsteroidBelt_%s" % bid
	belt_mmi.multimesh = belt_mm
	belt_mmi.position = Vector3(0.0, belt_center_y, 0.0)
	belt_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	belt_mmi.visibility_range_end = ASTEROID_CULL_DISTANCE
	belt_mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	holder.add_child(belt_mmi)
	_rotating_belts.append(belt_mmi)

	# 2. Solid collidable hero asteroids around Kessara (culled beyond 6,500m!)
	var solid_count: int = 24 if bid == "kessara" else 10
	for i in solid_count:
		var s: float = rng.randf_range(5.5, 16.0)
		var body := StaticBody3D.new()
		body.name = "Asteroid_%s_%d" % [bid, i]
		body.collision_layer = 1 << 0
		body.collision_mask = 0
		var ang: float = TAU * float(i) / float(solid_count) + rng.randf_range(-0.2, 0.2)
		var dist: float = rng.randf_range(rad * 1.55, rad * 2.75)
		body.position = Vector3(cos(ang) * dist, belt_center_y + rng.randf_range(-320.0, 320.0), sin(ang) * dist)
		body.rotation = Vector3(rng.randf_range(0, PI), rng.randf_range(0, PI), rng.randf_range(0, PI))
		var col := CollisionShape3D.new()
		var sp_col := SphereShape3D.new()
		sp_col.radius = s * 0.95
		col.shape = sp_col
		body.add_child(col)
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = s
		sm.height = s * 1.8
		sm.radial_segments = 7
		sm.rings = 4
		sm.material = ice_rock_mat if (i % 3 == 0) else rock_mat
		rock.mesh = sm
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rock.visibility_range_end = ASTEROID_CULL_DISTANCE
		rock.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		rock.scale = Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.15), rng.randf_range(0.7, 1.3))
		body.add_child(rock)
		holder.add_child(body)

	# 3. Rotating Orbital Navigation Relay Buoy (culled beyond 6,500m!)
	var buoy_metal := StandardMaterial3D.new()
	buoy_metal.albedo_color = Color(0.52, 0.56, 0.62)
	buoy_metal.metallic = 0.78
	buoy_metal.roughness = 0.36
	var buoy_glow := StandardMaterial3D.new()
	buoy_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	buoy_glow.albedo_color = spec["atmo_color"]

	var bnode := Node3D.new()
	bnode.name = "NavBuoy_%s" % bid
	bnode.position = Vector3(rad * 1.35, belt_center_y + 120.0, rad * 0.85)
	var ring_mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 5.4; tm.outer_radius = 6.2; tm.rings = 20; tm.ring_segments = 8
	tm.material = buoy_metal
	ring_mi.mesh = tm
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_mi.visibility_range_end = ASTEROID_CULL_DISTANCE
	bnode.add_child(ring_mi)
	var core_mi := MeshInstance3D.new()
	var csm := SphereMesh.new()
	csm.radius = 2.0; csm.height = 4.0; csm.radial_segments = 12; csm.rings = 8
	csm.material = buoy_glow
	core_mi.mesh = csm
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core_mi.visibility_range_end = ASTEROID_CULL_DISTANCE
	bnode.add_child(core_mi)
	holder.add_child(bnode)
	_rotating_buoys.append(bnode)

	# 4. Kessara's signature mini-moons (culled beyond 6,500m!)
	if bid == "kessara":
		var moon_mi := MeshInstance3D.new()
		moon_mi.name = "KessaraMoonPrimary"
		var psp := SphereMesh.new()
		psp.radius = 220.0; psp.height = 440.0; psp.radial_segments = 32; psp.rings = 18
		if _moon_shader != null:
			var msm := ShaderMaterial.new()
			msm.shader = _moon_shader
			msm.set_shader_parameter("base_color", Color(0.70, 0.66, 0.61))
			msm.set_shader_parameter("maria_color", Color(0.36, 0.34, 0.33))
			msm.set_shader_parameter("rim_color", Color(0.95, 0.78, 0.56))
			psp.material = msm
		else:
			psp.material = rock_mat
		moon_mi.mesh = psp
		moon_mi.position = Vector3(2100.0, belt_center_y + 420.0, -3280.0)
		moon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		moon_mi.visibility_range_end = ASTEROID_CULL_DISTANCE * 1.4
		holder.add_child(moon_mi)

		var ringed := Node3D.new()
		ringed.name = "KessaraMoonRinged"
		ringed.position = Vector3(-2350.0, belt_center_y + 280.0, -2100.0)
		ringed.rotation_degrees = Vector3(16.0, 22.0, -24.0)
		var rb := MeshInstance3D.new()
		var rsp := SphereMesh.new()
		rsp.radius = 140.0; rsp.height = 280.0; rsp.radial_segments = 24; rsp.rings = 14
		rsp.material = psp.material
		rb.mesh = rsp
		rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rb.visibility_range_end = ASTEROID_CULL_DISTANCE * 1.4
		ringed.add_child(rb)
		var rdisc := MeshInstance3D.new()
		var rtor := TorusMesh.new()
		rtor.inner_radius = 185.0; rtor.outer_radius = 300.0; rtor.rings = 36; rtor.ring_segments = 6
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.84, 0.76, 0.62, 0.48)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.roughness = 0.84
		rtor.material = rmat
		rdisc.mesh = rtor
		rdisc.scale = Vector3(1.0, 0.06, 1.0)
		rdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rdisc.visibility_range_end = ASTEROID_CULL_DISTANCE * 1.4
		ringed.add_child(rdisc)
		holder.add_child(ringed)


func _build_starfield(rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = 1100
	var star_m := BoxMesh.new()
	star_m.size = Vector3(68.0, 68.0, 68.0)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.albedo_color = Color.WHITE
	star_m.material = smat
	mm.mesh = star_m
	var palette := [
		Color(0.98, 0.97, 0.94),
		Color(0.76, 0.88, 1.0),
		Color(1.0, 0.86, 0.64),
		Color(0.88, 0.82, 1.0),
	]
	for i in 1100:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var st_sc: float = rng.randf_range(0.7, 2.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * st_sc), dir * rng.randf_range(36000.0, 48000.0)))
		mm.set_instance_color(i, palette[i % palette.size()])
	_stars_mesh = MultiMeshInstance3D.new()
	_stars_mesh.name = "UnifiedStarfield"
	_stars_mesh.multimesh = mm
	_stars_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stars_mesh)


func _build_nebula_wisps(rng: RandomNumberGenerator) -> void:
	var neb_cols := [
		Color(0.95, 0.54, 0.24, 0.08),
		Color(0.42, 0.28, 0.78, 0.085),
		Color(0.22, 0.72, 0.76, 0.075),
	]
	for ni in 6:
		var ang: float = TAU * float(ni) / 6.0 + 0.22
		var ncol: Color = neb_cols[ni % neb_cols.size()]
		var gtex := GradientTexture2D.new()
		gtex.width = 64; gtex.height = 64
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(0.5, 0.0)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([ncol, Color(ncol.r, ncol.g, ncol.b, ncol.a * 0.35), Color(ncol.r, ncol.g, ncol.b, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
		gtex.gradient = grad
		var nmat := StandardMaterial3D.new()
		nmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		nmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		nmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		nmat.albedo_texture = gtex
		var qm := QuadMesh.new()
		qm.size = Vector2(28000.0, 12000.0)
		qm.material = nmat
		var nmi := MeshInstance3D.new()
		nmi.name = "NebulaWisp_%d" % ni
		nmi.mesh = qm
		nmi.position = Vector3(cos(ang) * 32000.0, rng.randf_range(-1600.0, 2200.0), sin(ang) * 32000.0)
		nmi.look_at_from_position(nmi.position, Vector3.ZERO, Vector3.UP)
		nmi.rotate_object_local(Vector3.BACK, rng.randf_range(-0.35, 0.35))
		nmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(nmi)
		_nebula_nodes.append(nmi)


func recenter_to_body(body_id: String) -> Vector3:
	var bid: String = body_id if SECTOR_BODIES.has(body_id) else "kessara"
	var spec: Dictionary = SECTOR_BODIES[bid]
	var arr_key: String = "orbit_arrival_vertical" if vertical_orbit_mode else "orbit_arrival_space"
	var arr_off: Vector3 = spec[arr_key]
	origin_offset = (spec["sector_pos"] as Vector3) + arr_off
	if _bodies_root != null:
		_bodies_root.position = anchor_pos - origin_offset
	return origin_offset


func recenter_to_point(sector_pos: Vector3) -> void:
	origin_offset = sector_pos
	if _bodies_root != null:
		_bodies_root.position = anchor_pos - origin_offset


func to_sector(local_pos: Vector3) -> Vector3:
	return local_pos - anchor_pos + origin_offset


func from_sector(sector_pos: Vector3) -> Vector3:
	return sector_pos + anchor_pos - origin_offset


# How far a planet is from where it sits when you arrive over it. Landing only works from there.
func body_drift(body_id: String) -> float:
	var key: String = "orbit_arrival_vertical" if vertical_orbit_mode else "orbit_arrival_space"
	return origin_offset.distance_to(get_body_sector_pos(body_id) + (SECTOR_BODIES[body_id][key] as Vector3))


func check_and_recenter(focus_node: Node3D, dynamic_nodes: Array = [], force: bool = false) -> Vector3:
	if focus_node == null or not is_instance_valid(focus_node):
		return Vector3.ZERO
	var delta_vec: Vector3 = focus_node.global_position - anchor_pos
	if delta_vec.length() <= FLOATING_ORIGIN_THRESHOLD and not force:
		return Vector3.ZERO
	origin_offset += delta_vec
	if _bodies_root != null:
		_bodies_root.position -= delta_vec

	shift_nodes([focus_node] + dynamic_nodes, delta_vec)
	origin_recentered.emit(delta_vec, origin_offset)
	return delta_vec


func shift_nodes(nodes: Array, delta_vec: Vector3) -> void:
	var shifted: Dictionary = {}
	for item in nodes:
		var n := item as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var iid: int = n.get_instance_id()
		if shifted.has(iid):
			continue
		if _bodies_root != null and _bodies_root.is_ancestor_of(n):
			continue
		shifted[iid] = true
		n.global_position -= delta_vec
		n.reset_physics_interpolation()
		if n is AIStarfighter:
			(n as AIStarfighter).patrol_center -= delta_vec


func ball_pos(body_id: String) -> Vector3:
	var holder := _body_nodes[body_id] as Node3D
	var ball := holder.get_node_or_null("OrbitalPlanetSphere" if body_id == "kessara" else "PlanetSphere") as Node3D
	return ball.global_position if ball != null else holder.global_position


# The planet stays where it was seen and moves to its place below the ship little by little
func glide_from(body_id: String, seen_at: Vector3, observer_pos: Vector3) -> void:
	_glide_t = 0.0
	slide_under(body_id, observer_pos)
	_glide = seen_at - ball_pos(body_id)
	_glide_t = 1.0
	slide_under(body_id, observer_pos)


func update_visuals(delta: float, observer_pos: Vector3, sun_dir: Vector3) -> void:
	_glide_t = maxf(0.0, _glide_t - delta / GLIDE_SEC)
	if _stars_mesh != null:
		_stars_mesh.global_position = observer_pos
	for nmi in _nebula_nodes:
		if is_instance_valid(nmi):
			var rel: Vector3 = nmi.position.normalized() * 32000.0
			nmi.global_position = observer_pos + rel
	for b in _rotating_belts:
		if is_instance_valid(b):
			b.rotate_y(delta * 0.012)
	for buoy in _rotating_buoys:
		if is_instance_valid(buoy):
			buoy.rotate_y(delta * 0.35)
	for pm in _planet_mats:
		if pm != null:
			pm.set_shader_parameter("sun_dir", sun_dir)
	for am in _atmo_mats:
		if am != null:
			am.set_shader_parameter("sun_dir", sun_dir)


# On the way down the planet comes under the ship, so you always land on it and never beside it
func slide_under(body_id: String, observer_pos: Vector3) -> void:
	var holder := _body_nodes[body_id] as Node3D
	var off: Vector3 = (observer_pos - holder.global_position) * (1.0 - smoothstep(1000.0, 2300.0, observer_pos.y))
	for ball in ["OrbitalPlanetSphere", "PlanetSphere", "OrbitalPlanetAtmoRim", "PlanetAtmo"]:
		var n := holder.get_node_or_null(ball) as Node3D
		if n != null:
			n.position = Vector3(off.x, 0.0, off.z) + _glide * smoothstep(0.0, 1.0, _glide_t)


func get_body_sector_pos(body_id: String) -> Vector3:
	if not SECTOR_BODIES.has(body_id):
		return Vector3.ZERO
	return SECTOR_BODIES[body_id]["sector_pos"]


func get_body_local_pos(body_id: String) -> Vector3:
	if _body_nodes.has(body_id) and is_instance_valid(_body_nodes[body_id]):
		return (_body_nodes[body_id] as Node3D).global_position
	var bpos: Vector3 = get_body_sector_pos(body_id)
	return bpos + anchor_pos - origin_offset


func get_body_distance(body_id: String, local_pos: Vector3) -> float:
	return local_pos.distance_to(get_body_local_pos(body_id))


func get_nearest_body_id(local_pos: Vector3) -> String:
	var best_id: String = "kessara"
	var best_d: float = INF
	for bid_var in SECTOR_BODIES.keys():
		var bid: String = str(bid_var)
		var d: float = get_body_distance(bid, local_pos)
		if d < best_d:
			best_d = d
			best_id = bid
	return best_id


func get_waypoint_list(observer_local_pos: Vector3, exclude_within_m: float = 2800.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bid_var in SECTOR_BODIES.keys():
		var bid: String = str(bid_var)
		var spec: Dictionary = SECTOR_BODIES[bid]
		var wpos: Vector3 = get_body_local_pos(bid)
		var dist_m: float = observer_local_pos.distance_to(wpos)
		if dist_m <= exclude_within_m:
			continue
		out.append({
			"id": bid,
			"name": str(spec["name"]),
			"pos": wpos,
			"dist": dist_m,
			"color": spec["atmo_color"],
		})
	return out
