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

	# Batched SurfaceTool geometry accumulators grouped by Material:
	# - ext_shadow_batches: major exterior shell (shadow ON, vis 220m)
	# - ext_noshadow_batches: foundation/trim/roof details (shadow OFF, vis 220m)
	# - int_batches: interior furniture/props (shadow OFF, vis 55m)
	var batches := {
		"ext_shadow": {},
		"ext_noshadow": {},
		"int": {},
	}
	var vc_solid_st := SurfaceTool.new()
	vc_solid_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vc_unshaded_st := SurfaceTool.new()
	vc_unshaded_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wall_t: float = 0.42
	var door_w: float = 1.95
	var door_h: float = 2.45

	# Deep foundation skirt (-1.4m down) so house sits rock-solid on hills without any underside gap!
	_box(root, Vector3(w + 0.45, 1.56, d + 0.45), Vector3(0.0, -0.68, 0.0), floor_mat, Vector3.ZERO, false, batches, false)
	# Entry doorstep threshold
	_box(root, Vector3(door_w + 0.9, 0.20, 1.35), Vector3(0.0, 0.02, d * 0.5 + 0.52), floor_mat, Vector3.ZERO, false, batches, false)

	# Solid Back, Left, Right walls
	_box(root, Vector3(w, h, wall_t), Vector3(0.0, h * 0.5, -d * 0.5 + wall_t * 0.5), wall_mat, Vector3.ZERO, false, batches, true)
	# Side walls split subtly with recessed narrow window slit on East/West
	for sx in [-1.0, 1.0]:
		var wx: float = sx * (w * 0.5 - wall_t * 0.5)
		_box(root, Vector3(wall_t, h, d * 0.36), Vector3(wx, h * 0.5, -d * 0.32), wall_mat, Vector3.ZERO, false, batches, true)
		_box(root, Vector3(wall_t, h, d * 0.36), Vector3(wx, h * 0.5, d * 0.32), wall_mat, Vector3.ZERO, false, batches, true)
		_box(root, Vector3(wall_t, 1.35, d * 0.28), Vector3(wx, 0.675, 0.0), wall_mat, Vector3.ZERO, false, batches, true)
		_box(root, Vector3(wall_t, maxf(0.4, h - 2.35), d * 0.28), Vector3(wx, h - (h - 2.35) * 0.5, 0.0), wall_mat, Vector3.ZERO, false, batches, true)
		# Timber/metal window sill bar
		_box(root, Vector3(wall_t + 0.14, 0.10, d * 0.30), Vector3(wx, 1.36, 0.0), wood_mat, Vector3.ZERO, false, batches, false)

	# Front wall with genuine OPEN arched doorway (+Z face!)
	var side_w: float = (w - door_w) * 0.5
	_box(root, Vector3(side_w, h, wall_t), Vector3(-(door_w * 0.5 + side_w * 0.5), h * 0.5, d * 0.5 - wall_t * 0.5), wall_mat, Vector3.ZERO, false, batches, true)
	_box(root, Vector3(side_w, h, wall_t), Vector3((door_w * 0.5 + side_w * 0.5), h * 0.5, d * 0.5 - wall_t * 0.5), wall_mat, Vector3.ZERO, false, batches, true)
	_box(root, Vector3(door_w, h - door_h, wall_t), Vector3(0.0, door_h + (h - door_h) * 0.5, d * 0.5 - wall_t * 0.5), wall_mat, Vector3.ZERO, false, batches, true)
	# Doorway frame jambs + protruding Clone Wars awning lintel!
	for sx in [-1.0, 1.0]:
		var j_sz := Vector3(0.22, door_h, wall_t + 0.22)
		var j_pos := Vector3(sx * (door_w * 0.5 + 0.08), door_h * 0.5, d * 0.5 - wall_t * 0.35)
		_box_collider(root, j_sz, j_pos, Vector3.ZERO)
		_append_colored_box(vc_solid_st, j_sz, j_pos, Vector3.ZERO, trim_col)
	_box(root, Vector3(door_w + 0.68, 0.22, wall_t + 0.62), Vector3(0.0, door_h + 0.08, d * 0.5 + 0.14), wood_mat, Vector3.ZERO, false, batches, false)

	# Corner pilasters for crisp stylized silhouette
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(root, Vector3(0.55, h + 0.35, 0.55), Vector3(sx * (w * 0.5 - 0.12), (h + 0.35) * 0.5, sz * (d * 0.5 - 0.12)), wall_mat, Vector3.ZERO, false, batches, true)

	# SOLID STANDABLE ROOF + DOME / WATCHTOWER CAP!
	_box(root, Vector3(w + 0.45, 0.34, d + 0.45), Vector3(0.0, h + 0.17, 0.0), wall_mat, Vector3.ZERO, false, batches, true)
	# Low rooftop parapet rims
	_box(root, Vector3(w + 0.50, 0.45, 0.24), Vector3(0.0, h + 0.52, -d * 0.5 - 0.05), wall_mat, Vector3.ZERO, false, batches, true)
	_box(root, Vector3(w + 0.50, 0.45, 0.24), Vector3(0.0, h + 0.52, d * 0.5 + 0.05), wall_mat, Vector3.ZERO, false, batches, true)
	_box(root, Vector3(0.24, 0.45, d + 0.40), Vector3(-w * 0.5 - 0.05, h + 0.52, 0.0), wall_mat, Vector3.ZERO, false, batches, true)
	_box(root, Vector3(0.24, 0.45, d + 0.40), Vector3(w * 0.5 + 0.05, h + 0.52, 0.0), wall_mat, Vector3.ZERO, false, batches, true)

	if is_dome:
		# Solid sandstone hemispherical dome crown (is_hemisphere=true so ZERO curved underside hangs inside ceiling!)
		var dome_sb := StaticBody3D.new()
		dome_sb.position = Vector3(0.0, h + 0.34, 0.0)
		dome_sb.collision_layer = 1 << 0
		dome_sb.collision_mask = 0
		var sp := SphereMesh.new()
		sp.radius = minf(w, d) * 0.42
		sp.height = sp.radius * 0.92
		sp.is_hemisphere = true
		sp.radial_segments = 12
		sp.rings = 6
		_get_st(batches["ext_shadow"], wall_mat).append_from(sp, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, h + 0.34, 0.0)))
		var d_cs := CollisionShape3D.new()
		var d_sh := CylinderShape3D.new()
		d_sh.radius = sp.radius * 0.88
		d_sh.height = sp.radius * 0.72
		d_cs.shape = d_sh
		d_cs.position = Vector3(0.0, sp.radius * 0.36, 0.0)
		dome_sb.add_child(d_cs)
		root.add_child(dome_sb)
		# Small rooftop vent mast
		_box(root, Vector3(0.22, 1.35, 0.22), Vector3(w * 0.28, h + 1.0, -d * 0.22), metal_mat, Vector3.ZERO, false, batches, false)
	elif variant == "ranger_watchtower":
		# Elevated observation balcony posts + flat awning cap (standable!)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_box(root, Vector3(0.22, 2.6, 0.22), Vector3(sx * (w * 0.38), h + 1.6, sz * (d * 0.38)), wood_mat, Vector3.ZERO, false, batches, false)
		_box(root, Vector3(w + 0.8, 0.28, d + 0.8), Vector3(0.0, h + 2.95, 0.0), metal_mat, Vector3.ZERO, false, batches, false)
		# Exterior beacon light on roof (low-poly orb, shadow OFF)
		var bl := MeshInstance3D.new()
		var bsp := SphereMesh.new()
		bsp.radius = 0.28; bsp.height = 0.56
		bsp.radial_segments = 12; bsp.rings = 8
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = trim_col
		bsp.material = bm; bl.mesh = bsp; bl.position = Vector3(0.0, h + 3.45, 0.0)
		bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bl.visibility_range_end = 220.0
		root.add_child(bl)
	elif variant == "imperial_bunker":
		# Sloped armored roof turret + antenna mast
		_box(root, Vector3(3.6, 0.85, 3.2), Vector3(0.0, h + 0.74, -0.4), metal_mat, Vector3.ZERO, false, batches, true)
		_box(root, Vector3(0.18, 3.2, 0.18), Vector3(w * 0.32, h + 1.9, -d * 0.28), metal_mat, Vector3.ZERO, false, batches, false)
	else:
		# Salvage shack corrugated canopy & scrap antennae
		_box(root, Vector3(w * 0.85, 0.18, d * 0.72), Vector3(-0.3, h + 0.85, -0.2), metal_mat, Vector3(6.0, 0.0, 4.0), false, batches, false)
		_box(root, Vector3(0.18, 2.1, 0.18), Vector3(w * 0.32, h + 1.2, -d * 0.30), metal_mat, Vector3.ZERO, false, batches, false)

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
	# Woven rug (visual only, batched into vertex-colored solid mesh)
	_append_colored_box(vc_solid_st, Vector3(2.4, 0.03, 1.8), Vector3(0.0, 0.115, 0.35), Vector3.ZERO, trim_col.darkened(0.28))

	# Solid wooden drafting table (back-left)
	_box(root, Vector3(1.65, 0.12, 0.95), Vector3(-w * 0.24, 0.88, -d * 0.24), wood_mat, Vector3.ZERO, true, batches, false)
	for lx in [-0.68, 0.68]:
		_box(root, Vector3(0.14, 0.80, 0.78), Vector3(-w * 0.24 + lx, 0.44, -d * 0.24), wood_mat, Vector3.ZERO, true, batches, false)

	# Solid frontier bunk / storage chest (right wall)
	_box(root, Vector3(1.15, 0.58, 2.05), Vector3(w * 0.30, 0.39, -0.35), metal_mat, Vector3.ZERO, true, batches, false)
	_append_colored_box(vc_solid_st, Vector3(1.04, 0.16, 1.92), Vector3(w * 0.30, 0.74, -0.35), Vector3.ZERO, Color(0.76, 0.68, 0.54))

	# Interactive interior terminal / supply locker / Wardrobe Mirror (center back wall!)
	var locker_pos := Vector3(0.0, 0.92, -d * 0.5 + 0.78)
	var locker_sb: StaticBody3D
	if interact_kind == "wardrobe":
		locker_sb = _box(root, Vector3(1.42, 2.22, 0.52), Vector3(0.0, 1.11, -d * 0.5 + 0.72), metal_mat, Vector3.ZERO, true, batches, false)
		locker_sb.name = "ExileQuartersWardrobeMirror"
		var w_brass := Color(0.78, 0.58, 0.28)
		_append_colored_box(vc_solid_st, Vector3(1.56, 0.16, 0.64), Vector3(0.0, 0.08, -d * 0.5 + 0.74), Vector3.ZERO, metal_mat.albedo_color if metal_mat is StandardMaterial3D else Color(0.20, 0.21, 0.24))
		_append_colored_box(vc_solid_st, Vector3(1.56, 0.14, 0.64), Vector3(0.0, 2.24, -d * 0.5 + 0.76), Vector3.ZERO, metal_mat.albedo_color if metal_mat is StandardMaterial3D else Color(0.20, 0.21, 0.24))
		for sx in [-0.56, 0.56]:
			_append_colored_box(vc_solid_st, Vector3(0.10, 1.88, 0.12), Vector3(sx, 1.16, -d * 0.5 + 0.98), Vector3.ZERO, w_brass)
		_append_colored_box(vc_solid_st, Vector3(1.22, 0.10, 0.12), Vector3(0.0, 2.05, -d * 0.5 + 0.98), Vector3.ZERO, w_brass)
		_append_colored_box(vc_solid_st, Vector3(1.22, 0.10, 0.12), Vector3(0.0, 0.26, -d * 0.5 + 0.98), Vector3.ZERO, w_brass)
		_append_colored_box(vc_unshaded_st, Vector3(1.00, 1.68, 0.05), Vector3(0.0, 1.16, -d * 0.5 + 1.00), Vector3.ZERO, Color(0.24, 0.76, 0.94))
		_append_colored_box(vc_unshaded_st, Vector3(0.92, 0.10, 0.20), Vector3(0.0, 2.34, -d * 0.5 + 0.92), Vector3.ZERO, Color(1.0, 0.78, 0.36))
	elif interact_kind == "relay":
		# Imperial relay console: wide black control desk in front of a tall crest wall, lit in red
		var back_z: float = -d * 0.5 + 0.55
		var black := Color(0.012, 0.012, 0.018)
		var steel := Color(0.09, 0.10, 0.12)
		var red := Color(1.0, 0.012, 0.006)
		locker_sb = _box(root, Vector3(2.3, 0.86, 0.80), Vector3(0.0, 0.43, back_z + 0.45), metal_mat, Vector3.ZERO, true, batches, false)
		locker_sb.name = "ImperialRelayConsole"
		_box_collider(root, Vector3(2.5, 2.4, 0.24), Vector3(0.0, 1.2, back_z - 0.05))
		_append_colored_box(vc_solid_st, Vector3(2.5, 2.4, 0.20), Vector3(0.0, 1.2, back_z - 0.05), Vector3.ZERO, black)
		_append_colored_box(vc_solid_st, Vector3(2.4, 0.10, 0.92), Vector3(0.0, 0.93, back_z + 0.48), Vector3(14.0, 0.0, 0.0), black)
		for sx in [-1.0, 1.0]:
			_append_colored_box(vc_solid_st, Vector3(0.20, 2.62, 0.34), Vector3(sx * 1.26, 1.31, back_z), Vector3.ZERO, steel)
			_append_colored_box(vc_unshaded_st, Vector3(0.06, 2.20, 0.03), Vector3(sx * 1.26, 1.36, back_z + 0.185), Vector3.ZERO, red)
			_append_colored_box(vc_unshaded_st, Vector3(0.52, 0.02, 0.34), Vector3(sx * 0.72, 1.00, back_z + 0.46), Vector3(14.0, 0.0, 0.0), Color(0.03, 0.50, 0.85))
		_append_colored_box(vc_unshaded_st, Vector3(0.30, 0.05, 0.30), Vector3(0.0, 1.01, back_z + 0.46), Vector3(14.0, 0.0, 0.0), red)
		_append_colored_box(vc_unshaded_st, Vector3(2.1, 0.04, 0.03), Vector3(0.0, 0.18, back_z + 0.86), Vector3.ZERO, red)
		# Crest: a hub and rim plates joined by six spokes
		for k in 6:
			var a: float = float(k) * 60.0
			var spoke := Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0.0)
			_append_colored_box(vc_unshaded_st, Vector3(0.07, 0.30, 0.02), Vector3(0.0, 1.78, back_z + 0.06) + spoke * 0.23, Vector3(0.0, 0.0, -a), Color(0.92, 0.94, 0.98))
			_append_colored_box(vc_unshaded_st, Vector3(0.36, 0.08, 0.02), Vector3(0.0, 1.78, back_z + 0.06) + spoke * 0.40, Vector3(0.0, 0.0, -a), Color(0.92, 0.94, 0.98))
		_append_colored_box(vc_unshaded_st, Vector3(0.20, 0.20, 0.02), Vector3(0.0, 1.78, back_z + 0.07), Vector3(0.0, 0.0, 45.0), Color(0.92, 0.94, 0.98))
	else:
		locker_sb = _box(root, Vector3(1.1, 1.65, 0.55), locker_pos, metal_mat, Vector3.ZERO, true, batches, false)
		_append_colored_box(vc_unshaded_st, Vector3(0.72, 0.44, 0.06), Vector3(0.0, 1.24, -d * 0.5 + 1.08), Vector3.ZERO, Color(0.95, 0.68, 0.24))

	# Commit batched ArrayMesh MeshInstance3Ds grouped by Material
	_commit_batch_dict(root, "ExtShadow", batches["ext_shadow"], GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 220.0)
	_commit_batch_dict(root, "ExtNoShadow", batches["ext_noshadow"], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 220.0)
	_commit_batch_dict(root, "IntProps", batches["int"], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 55.0)

	var vc_solid_mat := StandardMaterial3D.new()
	vc_solid_mat.vertex_color_use_as_albedo = true
	vc_solid_mat.roughness = 0.84
	_commit_st_mesh(root, "TrimAndSoftProps", vc_solid_st, vc_solid_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 220.0)

	var vc_unshaded_mat := StandardMaterial3D.new()
	vc_unshaded_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vc_unshaded_mat.vertex_color_use_as_albedo = true
	_commit_st_mesh(root, "EmissiveScreens", vc_unshaded_st, vc_unshaded_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 55.0)

	# Tag metadata so mos_vespera wires [E] interaction seamlessly!
	locker_sb.add_to_group("house_interactables")
	locker_sb.set_meta("house_label", house_label)
	locker_sb.set_meta("house_kind", interact_kind)
	locker_sb.set_meta("house_cooldown", 0.0)
	return root


static func _get_st(bucket: Dictionary, mat: Material) -> SurfaceTool:
	if not bucket.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		bucket[mat] = st
	return bucket[mat] as SurfaceTool


static func _box_collider(parent: Node3D, sz: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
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
	parent.add_child(sb)
	return sb


static func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, interior_prop: bool = false, batches: Dictionary = {}, cast_shadow: bool = true) -> StaticBody3D:
	var sb := _box_collider(parent, sz, pos, rot_deg)
	var bm := BoxMesh.new()
	bm.size = sz
	var bucket_key: String = "int" if interior_prop else ("ext_shadow" if cast_shadow else "ext_noshadow")
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	_get_st(batches[bucket_key], mat).append_from(bm, 0, Transform3D(basis, pos))
	return sb


static func _append_colored_box(st: SurfaceTool, sz: Vector3, pos: Vector3, rot_deg: Vector3, col: Color) -> void:
	var hx: float = sz.x * 0.5
	var hy: float = sz.y * 0.5
	var hz: float = sz.z * 0.5
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	var xf := Transform3D(basis, pos)
	# Godot 4 clockwise front-face winding when viewed from outside each face normal.
	var faces := [
		[Vector3(0, 0, 1),  [Vector3(-hx, hy, hz),  Vector3(hx, hy, hz),   Vector3(hx, -hy, hz),  Vector3(-hx, -hy, hz)]],
		[Vector3(0, 0, -1), [Vector3(hx, hy, -hz),  Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz),Vector3(hx, -hy, -hz)]],
		[Vector3(1, 0, 0),  [Vector3(hx, hy, hz),   Vector3(hx, hy, -hz),  Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)]],
		[Vector3(-1, 0, 0), [Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz),  Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)]],
		[Vector3(0, 1, 0),  [Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz),  Vector3(hx, hy, hz),   Vector3(-hx, hy, hz)]],
		[Vector3(0, -1, 0), [Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz),  Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)]],
	]
	st.set_color(col)
	for f in faces:
		var n: Vector3 = (basis * (f[0] as Vector3)).normalized()
		var pts: Array = f[1]
		var v0: Vector3 = xf * (pts[0] as Vector3)
		var v1: Vector3 = xf * (pts[1] as Vector3)
		var v2: Vector3 = xf * (pts[2] as Vector3)
		var v3: Vector3 = xf * (pts[3] as Vector3)
		st.set_normal(n); st.add_vertex(v0)
		st.set_normal(n); st.add_vertex(v1)
		st.set_normal(n); st.add_vertex(v2)
		st.set_normal(n); st.add_vertex(v0)
		st.set_normal(n); st.add_vertex(v2)
		st.set_normal(n); st.add_vertex(v3)


static func _commit_batch_dict(parent: Node3D, prefix: String, bucket: Dictionary, shadow_mode: GeometryInstance3D.ShadowCastingSetting, vis_end: float) -> void:
	var idx: int = 0
	for mat in bucket.keys():
		var st := bucket[mat] as SurfaceTool
		_commit_st_mesh(parent, "%s_%d" % [prefix, idx], st, mat as Material, shadow_mode, vis_end)
		idx += 1


static func _commit_st_mesh(parent: Node3D, mesh_name: String, st: SurfaceTool, mat: Material, shadow_mode: GeometryInstance3D.ShadowCastingSetting, vis_end: float) -> void:
	var arr_mesh := st.commit()
	if arr_mesh == null or arr_mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = arr_mesh
	mi.material_override = mat
	mi.cast_shadow = shadow_mode
	mi.visibility_range_end = vis_end
	parent.add_child(mi)
