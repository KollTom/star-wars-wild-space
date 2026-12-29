class_name EnterableHouseBuilder
extends RefCounted

# Builds high-craft, 100% ENTERABLE Stylized Clone Wars frontier houses & outposts!
# Every single house has:
#   - Thick solid floor slab + foundation skirt (sinks cleanly into sloped terrain, zero floating edges!)
#   - 4 solid walls with a genuine open arched doorway (walk right inside!)
#   - Chamfered pilasters, roof parapet or rounded adobe dome (100% solid & standable on top!)
#   - Warm distance-faded interior light, table/bunk/crates/rug, and interactive interior locker/terminal.


static func build_house(parent: Node3D, variant: String, pos: Vector3, yaw_deg: float, house_label: String, interact_kind: String, pbr_builder: Callable) -> Node3D:
	var root := Node3D.new()
	root.name = "House_%s" % variant
	root.position = pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	var wall_mat: Material = pbr_builder.call("adobe_plaster", Color(0.98, 0.91, 0.82), Vector2(0.85, 0.85), true, 0.14, 0.88, 0.0)
	var floor_mat: Material = pbr_builder.call("cobble_flagstone", Color(0.94, 0.88, 0.80), Vector2(1.1, 1.1), true, 0.10, 0.86, 0.0)
	var wood_mat: Material = pbr_builder.call("weathered_wood", Color(0.92, 0.84, 0.72), Vector2(1.2, 1.2), true, 0.06, 0.82, 0.0)
	var metal_mat: Material = pbr_builder.call("durasteel_panel", Color(0.76, 0.78, 0.82), Vector2(0.9, 0.9), true, 0.10, 0.54, 0.65)
	var trim_col := Color(0.76, 0.54, 0.30)
	var light_col := Color(1.0, 0.76, 0.42)

	var w: float = 6.2
	var d: float = 5.8
	var h: float = 3.4
	var is_dome: bool = true

	match variant:
		"imperial_bunker":
			wall_mat = pbr_builder.call("durasteel_panel", Color(0.46, 0.48, 0.52), Vector2(0.75, 0.75), true, 0.08, 0.58, 0.62)
			floor_mat = pbr_builder.call("durasteel_panel", Color(0.30, 0.32, 0.36), Vector2(1.0, 1.0), true, 0.05, 0.52, 0.70)
			trim_col = Color(0.88, 0.24, 0.18)
			light_col = Color(0.62, 0.84, 1.0)
			w = 7.6; d = 6.8; h = 3.6
			is_dome = false
		"salvage_shack":
			wall_mat = pbr_builder.call("durasteel_panel", Color(0.74, 0.58, 0.44), Vector2(0.9, 0.9), true, 0.24, 0.74, 0.38)
			trim_col = Color(0.78, 0.44, 0.22)
			w = 5.6; d = 5.2; h = 3.1
			is_dome = false
		"ranger_watchtower":
			w = 5.4; d = 5.4; h = 4.2
			trim_col = Color(0.32, 0.64, 0.72)
			is_dome = false
		"oasis_waystation":
			wall_mat = pbr_builder.call("adobe_plaster", Color(1.0, 0.95, 0.86), Vector2(0.85, 0.85), true, 0.08, 0.84, 0.0)
			trim_col = Color(0.24, 0.74, 0.68)
			w = 6.8; d = 6.0; h = 3.4
		"cliff_sanctuary":
			wall_mat = pbr_builder.call("canyon_strata", Color(0.94, 0.82, 0.72), Vector2(0.7, 0.7), true, 0.12, 0.92, 0.0)
			trim_col = Color(0.32, 0.84, 1.0)
			light_col = Color(0.42, 0.88, 1.0)
			w = 6.6; d = 6.2; h = 3.7
		"smuggler_safehouse":
			wall_mat = pbr_builder.call("adobe_plaster", Color(0.86, 0.74, 0.60), Vector2(0.85, 0.85), true, 0.18, 0.90, 0.0)
			trim_col = Color(0.88, 0.60, 0.24)
			w = 6.2; d = 5.6; h = 3.2
		_:
			# dome_homestead (default Mos Vespera & Crimson Mesa style)
			w = 6.0; d = 5.6; h = 3.3

	var wall_t: float = 0.42
	var door_w: float = 1.95
	var door_h: float = 2.45

	# Deep foundation skirt (-1.4m down) so house sits rock-solid on hills without any underside gap!
	_box(root, Vector3(w + 0.45, 1.56, d + 0.45), Vector3(0.0, -0.68, 0.0), floor_mat)
	# Entry doorstep threshold
	_box(root, Vector3(door_w + 0.9, 0.20, 1.35), Vector3(0.0, 0.02, d * 0.5 + 0.52), floor_mat)

	# Solid Back, Left, Right walls
	_box(root, Vector3(w, h, wall_t), Vector3(0.0, h * 0.5, -d * 0.5 + wall_t * 0.5), wall_mat)
	# Side walls split subtly with recessed narrow window slit on East/West
	for sx in [-1.0, 1.0]:
		var wx: float = sx * (w * 0.5 - wall_t * 0.5)
		_box(root, Vector3(wall_t, h, d * 0.36), Vector3(wx, h * 0.5, -d * 0.32), wall_mat)
		_box(root, Vector3(wall_t, h, d * 0.36), Vector3(wx, h * 0.5, d * 0.32), wall_mat)
		_box(root, Vector3(wall_t, 1.35, d * 0.28), Vector3(wx, 0.675, 0.0), wall_mat)
		_box(root, Vector3(wall_t, maxf(0.4, h - 2.35), d * 0.28), Vector3(wx, h - (h - 2.35) * 0.5, 0.0), wall_mat)
		# Timber/metal window sill bar
		_box(root, Vector3(wall_t + 0.14, 0.10, d * 0.30), Vector3(wx, 1.36, 0.0), wood_mat)

	# Front wall with genuine OPEN arched doorway (+Z face!)
	var side_w: float = (w - door_w) * 0.5
	_box(root, Vector3(side_w, h, wall_t), Vector3(-(door_w * 0.5 + side_w * 0.5), h * 0.5, d * 0.5 - wall_t * 0.5), wall_mat)
	_box(root, Vector3(side_w, h, wall_t), Vector3((door_w * 0.5 + side_w * 0.5), h * 0.5, d * 0.5 - wall_t * 0.5), wall_mat)
	_box(root, Vector3(door_w, h - door_h, wall_t), Vector3(0.0, door_h + (h - door_h) * 0.5, d * 0.5 - wall_t * 0.5), wall_mat)
	# Doorway frame jambs + protruding Clone Wars awning lintel!
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_col
	trim_mat.roughness = 0.62
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.22, door_h, wall_t + 0.22), Vector3(sx * (door_w * 0.5 + 0.08), door_h * 0.5, d * 0.5 - wall_t * 0.35), trim_mat)
	_box(root, Vector3(door_w + 0.68, 0.22, wall_t + 0.62), Vector3(0.0, door_h + 0.08, d * 0.5 + 0.14), wood_mat)

	# Corner pilasters for crisp stylized silhouette
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(root, Vector3(0.55, h + 0.35, 0.55), Vector3(sx * (w * 0.5 - 0.12), (h + 0.35) * 0.5, sz * (d * 0.5 - 0.12)), wall_mat)

	# SOLID STANDABLE ROOF + DOME / WATCHTOWER CAP!
	_box(root, Vector3(w + 0.45, 0.34, d + 0.45), Vector3(0.0, h + 0.17, 0.0), wall_mat)
	# Low rooftop parapet rims
	_box(root, Vector3(w + 0.50, 0.45, 0.24), Vector3(0.0, h + 0.52, -d * 0.5 - 0.05), wall_mat)
	_box(root, Vector3(w + 0.50, 0.45, 0.24), Vector3(0.0, h + 0.52, d * 0.5 + 0.05), wall_mat)
	_box(root, Vector3(0.24, 0.45, d + 0.40), Vector3(-w * 0.5 - 0.05, h + 0.52, 0.0), wall_mat)
	_box(root, Vector3(0.24, 0.45, d + 0.40), Vector3(w * 0.5 + 0.05, h + 0.52, 0.0), wall_mat)

	if is_dome:
		# Solid sandstone hemispherical dome crown (is_hemisphere=true so ZERO curved underside hangs inside ceiling!)
		var dome_sb := StaticBody3D.new()
		dome_sb.position = Vector3(0.0, h + 0.34, 0.0)
		dome_sb.collision_layer = 1 << 0
		dome_sb.collision_mask = 0
		var d_mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = minf(w, d) * 0.42
		sp.height = sp.radius * 0.92
		sp.is_hemisphere = true
		sp.radial_segments = 16
		sp.rings = 8
		d_mi.mesh = sp
		d_mi.material_override = wall_mat
		dome_sb.add_child(d_mi)
		var d_cs := CollisionShape3D.new()
		var d_sh := CylinderShape3D.new()
		d_sh.radius = sp.radius * 0.88
		d_sh.height = sp.radius * 0.72
		d_cs.shape = d_sh
		d_cs.position = Vector3(0.0, sp.radius * 0.36, 0.0)
		dome_sb.add_child(d_cs)
		root.add_child(dome_sb)
		# Small rooftop vent mast
		_box(root, Vector3(0.22, 1.35, 0.22), Vector3(w * 0.28, h + 1.0, -d * 0.22), metal_mat)
	elif variant == "ranger_watchtower":
		# Elevated observation balcony posts + flat awning cap (standable!)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(root, Vector3(0.22, 2.6, 0.22), Vector3(sx * (w * 0.38), h + 1.6, sz * (d * 0.38)), wood_mat)
		_box(root, Vector3(w + 0.8, 0.28, d + 0.8), Vector3(0.0, h + 2.95, 0.0), metal_mat)
		# Exterior beacon light on roof
		var bl := MeshInstance3D.new()
		var bsp := SphereMesh.new()
		bsp.radius = 0.28; bsp.height = 0.56
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = trim_col
		bsp.material = bm; bl.mesh = bsp; bl.position = Vector3(0.0, h + 3.45, 0.0)
		root.add_child(bl)
	elif variant == "imperial_bunker":
		# Sloped armored roof turret + antenna mast
		_box(root, Vector3(3.6, 0.85, 3.2), Vector3(0.0, h + 0.74, -0.4), metal_mat)
		_box(root, Vector3(0.18, 3.2, 0.18), Vector3(w * 0.32, h + 1.9, -d * 0.28), metal_mat)
	else:
		# Salvage shack corrugated canopy & scrap antennae
		_box(root, Vector3(w * 0.85, 0.18, d * 0.72), Vector3(-0.3, h + 0.85, -0.2), metal_mat, Vector3(6.0, 0.0, 4.0))
		_box(root, Vector3(0.18, 2.1, 0.18), Vector3(w * 0.32, h + 1.2, -d * 0.30), metal_mat)

	# Interior warm welcome lamp above doorway (distance faded for 60+ FPS)
	var lgt := OmniLight3D.new()
	lgt.position = Vector3(0.0, h - 0.55, 0.0)
	lgt.light_color = light_col
	lgt.light_energy = 2.6
	lgt.omni_range = 10.5
	lgt.distance_fade_enabled = true
	lgt.distance_fade_begin = 28.0
	lgt.distance_fade_length = 10.0
	lgt.shadow_enabled = false
	root.add_child(lgt)

	# ---- FURNISHED INTERIOR (Table, Bunk/Bench, Woven Rug, Supply Locker/Terminal!) ----
	# Woven rug (visual only)
	var rug := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(2.4, 0.03, 1.8)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = trim_col.darkened(0.28)
	rmat.roughness = 0.96
	rbm.material = rmat
	rug.mesh = rbm
	rug.position = Vector3(0.0, 0.115, 0.35)
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rug.visibility_range_end = 55.0
	root.add_child(rug)

	# Solid wooden drafting table (back-left)
	_box(root, Vector3(1.65, 0.12, 0.95), Vector3(-w * 0.24, 0.88, -d * 0.24), wood_mat, Vector3.ZERO, true)
	for lx in [-0.68, 0.68]:
		_box(root, Vector3(0.14, 0.80, 0.78), Vector3(-w * 0.24 + lx, 0.44, -d * 0.24), wood_mat, Vector3.ZERO, true)

	# Solid frontier bunk / storage chest (right wall)
	_box(root, Vector3(1.15, 0.58, 2.05), Vector3(w * 0.30, 0.39, -0.35), metal_mat, Vector3.ZERO, true)
	var mat_pad := MeshInstance3D.new()
	var mbm := BoxMesh.new()
	mbm.size = Vector3(1.04, 0.16, 1.92)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.76, 0.68, 0.54)
	pmat.roughness = 0.92
	mbm.material = pmat
	mat_pad.mesh = mbm
	mat_pad.position = Vector3(w * 0.30, 0.74, -0.35)
	mat_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat_pad.visibility_range_end = 55.0
	root.add_child(mat_pad)

	# Interactive interior terminal / supply locker (center back wall!)
	var locker_pos := Vector3(0.0, 0.92, -d * 0.5 + 0.78)
	var locker_sb := _box(root, Vector3(1.1, 1.65, 0.55), locker_pos, metal_mat, Vector3.ZERO, true)
	var scr := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.72, 0.44, 0.06)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.28, 0.88, 1.0) if interact_kind == "relay" else Color(0.95, 0.68, 0.24)
	sbm.material = smat
	scr.mesh = sbm
	scr.position = Vector3(0.0, 1.24, -d * 0.5 + 1.08)
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scr.visibility_range_end = 55.0
	root.add_child(scr)

	# Tag metadata so mos_vespera wires [E] interaction seamlessly!
	locker_sb.add_to_group("house_interactables")
	locker_sb.set_meta("house_label", house_label)
	locker_sb.set_meta("house_kind", interact_kind)
	locker_sb.set_meta("house_cooldown", 0.0)
	return root


static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, interior_prop: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.collision_layer = 1 << 0
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	if interior_prop:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 55.0
	else:
		mi.visibility_range_end = 220.0
	sb.add_child(mi)
	parent.add_child(sb)
	return sb
