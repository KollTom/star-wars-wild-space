class_name HeroAppearance
extends RefCounted

# Shared Character Customization schema, color swatch palettes, curated preset defaults,
# and live 3D applicator for hero_exile.glb (3P Hero, RemoteHero, & 3D Studio Turntable).
# Verified hero_exile.glb surfaces:
#   0: TunicSand, 1: PonchoOchre, 2: LeatherDark, 3: ArmorDurasteel, 4: TrimBrass,
#   5: SkinWarm, 6: HairUmber, 7: JetpackGlow, 8: EyeWhite, 9: EyeIris

const SKIN_ORDER: PackedStringArray = ["fair", "warm_tan", "bronze", "deep_umber", "twilek_cyan", "mirialan_sage"]
const SKIN_SWATCHES: Dictionary = {
	"fair":          {"name": "Fair Human",    "color": Color(0.90, 0.74, 0.62)},
	"warm_tan":      {"name": "Warm Tan",      "color": Color(0.78, 0.57, 0.44)},
	"bronze":        {"name": "Sun Bronze",    "color": Color(0.64, 0.42, 0.30)},
	"deep_umber":    {"name": "Deep Umber",    "color": Color(0.40, 0.26, 0.19)},
	"twilek_cyan":   {"name": "Twi'lek Cyan",  "color": Color(0.32, 0.68, 0.78)},
	"mirialan_sage": {"name": "Mirialan Sage", "color": Color(0.56, 0.68, 0.44)},
}

const HAIR_STYLE_ORDER: PackedStringArray = ["frontier", "ponytail", "hood", "crest", "lekku"]
const HAIR_STYLES: Dictionary = {
	"frontier": {"name": "Short Frontier"},
	"ponytail": {"name": "High Ponytail"},
	"hood":     {"name": "Wanderer Hood"},
	"crest":    {"name": "Slicked Crest"},
	"lekku":    {"name": "Twi'lek Lekku"},
}

const HAIR_COLOR_ORDER: PackedStringArray = ["obsidian", "umber", "auburn", "blonde", "platinum", "ash", "crimson"]
const HAIR_COLORS: Dictionary = {
	"obsidian": {"name": "Obsidian", "color": Color(0.08, 0.075, 0.085)},
	"umber":    {"name": "Umber",    "color": Color(0.20, 0.12, 0.08)},
	"auburn":   {"name": "Auburn",   "color": Color(0.48, 0.18, 0.10)},
	"blonde":   {"name": "Sand Blonde", "color": Color(0.78, 0.62, 0.34)},
	"platinum": {"name": "Platinum", "color": Color(0.86, 0.84, 0.78)},
	"ash":      {"name": "Ash Grey", "color": Color(0.42, 0.42, 0.44)},
	"crimson":  {"name": "Dyed Crimson", "color": Color(0.56, 0.14, 0.16)},
}

const OUTFIT_PRIMARY_ORDER: PackedStringArray = ["sand", "charcoal", "rebel_orange", "republic_navy", "forest_olive", "imperial_slate", "ivory"]
const OUTFIT_PRIMARY_SWATCHES: Dictionary = {
	"sand":           {"name": "Desert Sand",    "color": Color(0.92, 0.84, 0.72)},
	"charcoal":       {"name": "Charcoal",       "color": Color(0.24, 0.24, 0.26)},
	"rebel_orange":   {"name": "Rebel Orange",   "color": Color(0.82, 0.38, 0.16)},
	"republic_navy":  {"name": "Republic Navy",  "color": Color(0.22, 0.30, 0.46)},
	"forest_olive":   {"name": "Forest Olive",   "color": Color(0.32, 0.40, 0.26)},
	"imperial_slate": {"name": "Imperial Slate", "color": Color(0.34, 0.37, 0.42)},
	"ivory":          {"name": "Temple Ivory",   "color": Color(0.92, 0.90, 0.85)},
}

const OUTFIT_ACCENT_ORDER: PackedStringArray = ["ochre", "crimson", "cobalt", "moss", "gold", "obsidian", "rust"]
const OUTFIT_ACCENT_SWATCHES: Dictionary = {
	"ochre":    {"name": "Ochre",     "color": Color(0.68, 0.36, 0.20)},
	"crimson":  {"name": "Crimson",   "color": Color(0.58, 0.15, 0.14)},
	"cobalt":   {"name": "Cobalt",    "color": Color(0.18, 0.38, 0.64)},
	"moss":     {"name": "Moss",      "color": Color(0.26, 0.42, 0.24)},
	"gold":     {"name": "Beskar Gold","color": Color(0.76, 0.56, 0.22)},
	"obsidian": {"name": "Obsidian",  "color": Color(0.14, 0.14, 0.16)},
	"rust":     {"name": "Canyon Rust","color": Color(0.54, 0.24, 0.16)},
}

const GLOVE_ORDER: PackedStringArray = ["dark_leather", "tan_suede", "charcoal", "beskar_grey", "crimson_wrap", "navy_leather"]
const GLOVE_SWATCHES: Dictionary = {
	"dark_leather": {"name": "Dark Leather", "color": Color(0.20, 0.14, 0.10)},
	"tan_suede":    {"name": "Tan Suede",    "color": Color(0.48, 0.34, 0.22)},
	"charcoal":     {"name": "Charcoal",     "color": Color(0.18, 0.18, 0.20)},
	"beskar_grey":  {"name": "Beskar Grey",  "color": Color(0.36, 0.38, 0.40)},
	"crimson_wrap": {"name": "Crimson Wrap", "color": Color(0.46, 0.14, 0.13)},
	"navy_leather": {"name": "Navy Leather", "color": Color(0.15, 0.22, 0.34)},
}

const EYE_ORDER: PackedStringArray = ["cerulean", "amber", "emerald", "umber", "violet", "sith_gold"]
const EYE_SWATCHES: Dictionary = {
	"cerulean":  {"name": "Cerulean",  "color": Color(0.18, 0.46, 0.72)},
	"amber":     {"name": "Amber",     "color": Color(0.78, 0.50, 0.16)},
	"emerald":   {"name": "Emerald",   "color": Color(0.20, 0.62, 0.36)},
	"umber":     {"name": "Deep Umber","color": Color(0.24, 0.15, 0.10)},
	"violet":    {"name": "Violet",    "color": Color(0.52, 0.28, 0.74)},
	"sith_gold": {"name": "Sith Gold", "color": Color(0.95, 0.74, 0.14)},
}

const KYBER_ORDER: PackedStringArray = ["cobalt", "viridian", "amber", "amethyst", "crimson", "ivory"]
const KYBER_SWATCHES: Dictionary = {
	"cobalt":   {"name": "Cobalt Blue",    "color": Color(0.10, 0.60, 1.0)},
	"viridian": {"name": "Viridian Green", "color": Color(0.22, 0.88, 0.44)},
	"amber":    {"name": "Sentinel Amber", "color": Color(0.95, 0.64, 0.20)},
	"amethyst": {"name": "Amethyst Purple","color": Color(0.68, 0.24, 0.96)},
	"crimson":  {"name": "Bled Crimson",   "color": Color(0.96, 0.18, 0.18)},
	"ivory":    {"name": "Purified Ivory", "color": Color(0.90, 0.94, 0.98)},
}

const PRESET_DEFAULTS: Dictionary = {
	"ilan_voss": {
		"skin_id": "fair", "hair_style": "frontier", "hair_color": "blonde",
		"outfit_primary": "sand", "outfit_accent": "ochre", "glove_color": "dark_leather",
		"eye_color": "cerulean", "show_poncho": true, "kyber_id": "cobalt",
	},
	"nia_calder": {
		"skin_id": "warm_tan", "hair_style": "crest", "hair_color": "crimson",
		"outfit_primary": "charcoal", "outfit_accent": "cobalt", "glove_color": "beskar_grey",
		"eye_color": "amber", "show_poncho": false, "kyber_id": "amber",
	},
	"salvage_ranger": {
		"skin_id": "warm_tan", "hair_style": "frontier", "hair_color": "obsidian",
		"outfit_primary": "imperial_slate", "outfit_accent": "ochre", "glove_color": "dark_leather",
		"eye_color": "umber", "show_poncho": true, "kyber_id": "cobalt",
	},
	"dax_merrin": {
		"skin_id": "bronze", "hair_style": "hood", "hair_color": "ash",
		"outfit_primary": "forest_olive", "outfit_accent": "crimson", "glove_color": "charcoal",
		"eye_color": "umber", "show_poncho": true, "kyber_id": "amber",
	},
	"teo_lark": {
		"skin_id": "fair", "hair_style": "frontier", "hair_color": "umber",
		"outfit_primary": "ivory", "outfit_accent": "obsidian", "glove_color": "dark_leather",
		"eye_color": "cerulean", "show_poncho": false, "kyber_id": "viridian",
	},
	"oren_vale": {
		"skin_id": "fair", "hair_style": "frontier", "hair_color": "auburn",
		"outfit_primary": "ivory", "outfit_accent": "ochre", "glove_color": "dark_leather",
		"eye_color": "cerulean", "show_poncho": true, "kyber_id": "cobalt",
	},
}


static func default_appearance(preset_id: String = "") -> Dictionary:
	var norm: String = HeroStats.normalize_preset_id(preset_id) if preset_id != "" else "ilan_voss"
	if PRESET_DEFAULTS.has(norm):
		return (PRESET_DEFAULTS[norm] as Dictionary).duplicate(true)
	return (PRESET_DEFAULTS["ilan_voss"] as Dictionary).duplicate(true)


static func sanitize(raw: Variant, fallback_kyber: String = "") -> Dictionary:
	var out: Dictionary = default_appearance()
	if raw is Dictionary:
		var d: Dictionary = raw
		var sk: String = str(d.get("skin_id", out["skin_id"]))
		out["skin_id"] = sk if SKIN_SWATCHES.has(sk) else "warm_tan"

		var hs: String = str(d.get("hair_style", out["hair_style"]))
		out["hair_style"] = hs if HAIR_STYLES.has(hs) else "frontier"

		var hc: String = str(d.get("hair_color", out["hair_color"]))
		out["hair_color"] = hc if HAIR_COLORS.has(hc) else "umber"

		var op: String = str(d.get("outfit_primary", out["outfit_primary"]))
		out["outfit_primary"] = op if OUTFIT_PRIMARY_SWATCHES.has(op) else "sand"

		var oa: String = str(d.get("outfit_accent", out["outfit_accent"]))
		out["outfit_accent"] = oa if OUTFIT_ACCENT_SWATCHES.has(oa) else "ochre"

		var gc: String = str(d.get("glove_color", out["glove_color"]))
		out["glove_color"] = gc if GLOVE_SWATCHES.has(gc) else "dark_leather"

		var ec: String = str(d.get("eye_color", out["eye_color"]))
		out["eye_color"] = ec if EYE_SWATCHES.has(ec) else "cerulean"

		out["show_poncho"] = bool(d.get("show_poncho", true))

		var kb: String = str(d.get("kyber_id", fallback_kyber if fallback_kyber != "" else out["kyber_id"]))
		out["kyber_id"] = kb if KYBER_SWATCHES.has(kb) else "cobalt"
	elif fallback_kyber != "" and KYBER_SWATCHES.has(fallback_kyber):
		out["kyber_id"] = fallback_kyber
	return out


static func randomize_appearance(rng: RandomNumberGenerator = null) -> Dictionary:
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	return {
		"skin_id": SKIN_ORDER[r.randi_range(0, SKIN_ORDER.size() - 1)],
		"hair_style": HAIR_STYLE_ORDER[r.randi_range(0, HAIR_STYLE_ORDER.size() - 1)],
		"hair_color": HAIR_COLOR_ORDER[r.randi_range(0, HAIR_COLOR_ORDER.size() - 1)],
		"outfit_primary": OUTFIT_PRIMARY_ORDER[r.randi_range(0, OUTFIT_PRIMARY_ORDER.size() - 1)],
		"outfit_accent": OUTFIT_ACCENT_ORDER[r.randi_range(0, OUTFIT_ACCENT_ORDER.size() - 1)],
		"glove_color": GLOVE_ORDER[r.randi_range(0, GLOVE_ORDER.size() - 1)],
		"eye_color": EYE_ORDER[r.randi_range(0, EYE_ORDER.size() - 1)],
		"show_poncho": r.randf() >= 0.35,
		"kyber_id": KYBER_ORDER[r.randi_range(0, KYBER_ORDER.size() - 1)],
	}


static func get_color(table: Dictionary, key: String, fallback: Color = Color.WHITE) -> Color:
	if table.has(key):
		return (table[key] as Dictionary)["color"]
	return fallback


static func _make_hidden_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.99
	m.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _dup_tinted(src: Material, col: Color, roughness_override: float = -1.0, metallic_override: float = -1.0) -> StandardMaterial3D:
	var m: StandardMaterial3D
	if src is StandardMaterial3D:
		m = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_texture = null
	else:
		m = StandardMaterial3D.new()
	m.albedo_color = col
	if roughness_override >= 0.0:
		m.roughness = roughness_override
	if metallic_override >= 0.0:
		m.metallic = metallic_override
	return m


static func _is_equipment_socket_node(node: Node, root: Node) -> bool:
	var cur: Node = node
	while cur != null and cur != root:
		if cur.name == "HelmetSocket" or cur.name == "ArmorSocket" or cur.name == "WeaponSocket" or cur.name == "ModularHelmet3P" or cur.name == "ModularArmor3P":
			return true
		cur = cur.get_parent()
	return false


static func set_helmet_hair_hidden(model_root: Node3D, hide_hair: bool, appearance_raw: Variant = null) -> void:
	if model_root == null:
		return
	# 1. Hide/show sculpted 3D hair, horns & lekku BoneAttachment3D / child nodes
	for ch in model_root.find_children("*", "Node3D", true, false):
		if _is_equipment_socket_node(ch, model_root):
			continue
		var nm: String = ch.name.to_lower()
		if ch.name.begins_with("CustomHairAttachment") or ch.has_meta("_custom_hair") or nm.contains("hair") or nm.contains("horn") or nm.contains("lekku"):
			(ch as Node3D).visible = not hide_hair

	# 2. Override base mesh 'Hair' surface material so no strands poke through any hero .glb
	var app: Dictionary = sanitize(appearance_raw) if appearance_raw != null else {}
	var hair_style: String = str(app.get("hair_style", "frontier")) if not app.is_empty() else "frontier"
	var hair_col: Color = get_color(HAIR_COLORS, str(app.get("hair_color", "umber"))) if not app.is_empty() else Color(0.20, 0.12, 0.08)

	for mi_var in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_var as MeshInstance3D
		if mi == null or mi.mesh == null or _is_equipment_socket_node(mi, model_root):
			continue
		var is_hero_main: bool = (mi.name == "HeroExileMesh")
		for si in mi.mesh.get_surface_count():
			var base_mat: Material = mi.mesh.surface_get_material(si)
			var mname: String = (base_mat.resource_name.to_lower() if base_mat != null else "")
			var is_hair_surf: bool = mname.contains("hair") or (is_hero_main and mname == "" and si == 6)
			if not is_hair_surf:
				continue
			if hide_hair:
				mi.set_surface_override_material(si, _make_hidden_material())
			else:
				if app.is_empty():
					mi.set_surface_override_material(si, null)
				elif hair_style == "lekku":
					mi.set_surface_override_material(si, _make_hidden_material())
				elif hair_style == "hood":
					mi.set_surface_override_material(si, _dup_tinted(base_mat, hair_col.darkened(0.55), 0.96))
				else:
					mi.set_surface_override_material(si, _dup_tinted(base_mat, hair_col, 0.84))


static func apply_to_model(model_root: Node3D, appearance_raw: Variant, visual_layer_mask: int = 1, hide_hair_for_helmet: bool = false) -> void:
	if model_root == null:
		return
	var app: Dictionary = sanitize(appearance_raw)
	var skin_col: Color = get_color(SKIN_SWATCHES, str(app["skin_id"]))
	var hair_col: Color = get_color(HAIR_COLORS, str(app["hair_color"]))
	var pri_col: Color = get_color(OUTFIT_PRIMARY_SWATCHES, str(app["outfit_primary"]))
	var acc_col: Color = get_color(OUTFIT_ACCENT_SWATCHES, str(app["outfit_accent"]))
	var glove_col: Color = get_color(GLOVE_SWATCHES, str(app["glove_color"]))
	var eye_col: Color = get_color(EYE_SWATCHES, str(app["eye_color"]))
	var kyber_col: Color = get_color(KYBER_SWATCHES, str(app["kyber_id"]))
	var hair_style: String = str(app["hair_style"])
	var show_poncho: bool = bool(app["show_poncho"])

	# 1. Override materials cleanly per-instance on HeroExileMesh (match by material name, index fallback)
	var hero_mesh: MeshInstance3D = model_root.find_child("HeroExileMesh", true, false) as MeshInstance3D
	if hero_mesh == null:
		var found := model_root.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			hero_mesh = found[0] as MeshInstance3D
	if hero_mesh != null and hero_mesh.mesh != null:
		var mesh_res: Mesh = hero_mesh.mesh
		for si in mesh_res.get_surface_count():
			var base_mat: Material = mesh_res.surface_get_material(si)
			var mname: String = (base_mat.resource_name.to_lower() if base_mat != null else "")
			var override_mat: Material = null
			if mname.contains("tunic") or (mname == "" and si == 0):
				override_mat = _dup_tinted(base_mat, pri_col, 0.90)
			elif mname.contains("poncho") or (mname == "" and si == 1):
				if show_poncho:
					override_mat = _dup_tinted(base_mat, acc_col, 0.88)
				else:
					override_mat = _make_hidden_material()
			elif mname.contains("leather") or (mname == "" and si == 2):
				override_mat = _dup_tinted(base_mat, glove_col, 0.78, 0.06)
			elif mname.contains("armor") or (mname == "" and si == 3):
				override_mat = _dup_tinted(base_mat, pri_col.lerp(Color(0.72, 0.74, 0.78), 0.55), 0.44, 0.52)
			elif mname.contains("skin") or (mname == "" and si == 5):
				override_mat = _dup_tinted(base_mat, skin_col, 0.76)
			elif mname.contains("hair") or (mname == "" and si == 6):
				if hair_style == "lekku":
					override_mat = _make_hidden_material()
				elif hair_style == "hood":
					override_mat = _dup_tinted(base_mat, hair_col.darkened(0.55), 0.96)
				else:
					override_mat = _dup_tinted(base_mat, hair_col, 0.84)
			elif mname.contains("jetpack") or (mname == "" and si == 7):
				var jm := _dup_tinted(base_mat, kyber_col, 0.35)
				jm.emission_enabled = true
				jm.emission = kyber_col
				jm.emission_energy_multiplier = 2.0
				override_mat = jm
			elif mname.contains("eyeiris") or mname.contains("iris") or (mname == "" and si == 9):
				var em := _dup_tinted(base_mat, eye_col, 0.25)
				if str(app["eye_color"]) == "sith_gold":
					em.emission_enabled = true
					em.emission = eye_col
					em.emission_energy_multiplier = 0.75
				override_mat = em
			if override_mat != null:
				hero_mesh.set_surface_override_material(si, override_mat)

	# 2. Rebuild sculpted 3D Hair / Hood / Twi'lek Lekku attachment on Head bone
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skel := skels[0] as Skeleton3D
	# Immediately remove ALL old hair/lekku BoneAttachment3D nodes (remove_child before queue_free
	# so switching characters in the same frame NEVER leaves a ghost lekku mesh behind!)
	for ch in skel.get_children():
		if ch.name.begins_with("CustomHairAttachment") or ch.has_meta("_custom_hair"):
			skel.remove_child(ch)
			ch.queue_free()
	if hair_style == "frontier":
		return
	if skel.find_bone("Head") == -1:
		return

	var att := BoneAttachment3D.new()
	att.name = "CustomHairAttachment"
	att.set_meta("_custom_hair", true)
	att.bone_name = "Head"
	skel.add_child(att)

	var holder := Node3D.new()
	holder.name = "Style_" + hair_style
	att.add_child(holder)

	match hair_style:
		"ponytail":
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = hair_col; hmat.roughness = 0.84
			var band_mat := StandardMaterial3D.new()
			band_mat.albedo_color = acc_col; band_mat.roughness = 0.65
			# Head bone local +Z points to model front (-Z), so BACK of head is local -Z!
			_add_part(holder, _cap(0.056, 0.14, hmat), Vector3(0.0, 0.14, -0.115), Vector3(-52.0, 0.0, 0.0), visual_layer_mask)
			_add_part(holder, _cyl(0.048, 0.048, 0.036, band_mat), Vector3(0.0, 0.13, -0.11), Vector3(-40.0, 0.0, 0.0), visual_layer_mask)
			_add_part(holder, _cap(0.042, 0.24, hmat), Vector3(0.0, 0.01, -0.165), Vector3(-16.0, 0.0, 0.0), visual_layer_mask)
			_add_part(holder, _cap(0.026, 0.18, hmat), Vector3(0.0, -0.13, -0.185), Vector3(-6.0, 0.0, 0.0), visual_layer_mask)
		"crest":
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = hair_col; hmat.roughness = 0.82
			_add_part(holder, _cap(0.046, 0.20, hmat), Vector3(0.0, 0.225, 0.02), Vector3(72.0, 0.0, 0.0), visual_layer_mask)
			_add_part(holder, _cap(0.038, 0.18, hmat), Vector3(0.0, 0.235, -0.04), Vector3(88.0, 0.0, 0.0), visual_layer_mask)
			_add_part(holder, _cap(0.032, 0.12, hmat), Vector3(0.0, 0.20, 0.095), Vector3(52.0, 0.0, 0.0), visual_layer_mask)
		"hood":
			var hood_mat := StandardMaterial3D.new()
			hood_mat.albedo_color = acc_col; hood_mat.roughness = 0.92; hood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var trim_mat := StandardMaterial3D.new()
			trim_mat.albedo_color = Color(0.76, 0.58, 0.30); trim_mat.roughness = 0.52; trim_mat.metallic = 0.45
			# Outer draped desert wanderer hood cowl framing face cleanly (drapes toward local -Z back!)
			var cowl := SphereMesh.new()
			cowl.radius = 0.168; cowl.height = 0.33; cowl.radial_segments = 16; cowl.rings = 10
			cowl.material = hood_mat
			_add_part(holder, cowl, Vector3(0.0, 0.11, -0.025), Vector3(-12.0, 0.0, 0.0), visual_layer_mask)
			_add_part(holder, _cap(0.10, 0.18, hood_mat), Vector3(0.0, 0.12, -0.11), Vector3(-62.0, 0.0, 0.0), visual_layer_mask)
			# Mantle rim collar framing shoulders
			var rim := TorusMesh.new()
			rim.inner_radius = 0.125; rim.outer_radius = 0.168; rim.rings = 20; rim.ring_segments = 6
			rim.material = trim_mat
			_add_part(holder, rim, Vector3(0.0, -0.02, 0.005), Vector3(12.0, 0.0, 0.0), visual_layer_mask)
		"lekku":
			# Iconic twin curved Twi'lek head-tails tinted to skin_col + leather browband & brass studs!
			# Head bone local -Z points behind the head (back of shoulders)!
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = skin_col; lmat.roughness = 0.74
			var band_mat := StandardMaterial3D.new()
			band_mat.albedo_color = glove_col; band_mat.roughness = 0.78
			var stud_mat := StandardMaterial3D.new()
			stud_mat.albedo_color = Color(0.84, 0.66, 0.32); stud_mat.metallic = 0.72; stud_mat.roughness = 0.34
			# Leather forehead headband & side studs
			var band := TorusMesh.new()
			band.inner_radius = 0.112; band.outer_radius = 0.132; band.rings = 20; band.ring_segments = 6
			band.material = band_mat
			_add_part(holder, band, Vector3(0.0, 0.155, 0.008), Vector3(-8.0, 0.0, 0.0), visual_layer_mask)
			for side in [-1.0, 1.0]:
				# Brass ear-cone studs
				_add_part(holder, _cyl(0.028, 0.036, 0.04, stud_mat), Vector3(side * 0.118, 0.12, 0.0), Vector3(0.0, 0.0, 90.0), visual_layer_mask)
				# 4 smooth tapering lekku segments draping gracefully down BEHIND shoulders (Head local -Z!)
				_add_part(holder, _cap(0.068, 0.18, lmat), Vector3(side * 0.072, 0.11, -0.085), Vector3(-48.0, side * 12.0, 0.0), visual_layer_mask)
				_add_part(holder, _cap(0.056, 0.22, lmat), Vector3(side * 0.095, -0.02, -0.145), Vector3(-16.0, side * 8.0, side * -6.0), visual_layer_mask)
				_add_part(holder, _cap(0.042, 0.22, lmat), Vector3(side * 0.105, -0.18, -0.160), Vector3(-4.0, side * 4.0, side * -4.0), visual_layer_mask)
				_add_part(holder, _cap(0.026, 0.16, lmat), Vector3(side * 0.102, -0.32, -0.145), Vector3(10.0, 0.0, side * 6.0), visual_layer_mask)
	if hide_hair_for_helmet:
		set_helmet_hair_hidden(model_root, true, app)


static func _cap(rad: float, h: float, mat: Material) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = rad; c.height = h; c.radial_segments = 10; c.rings = 4
	c.material = mat
	return c


static func _cyl(r_top: float, r_bot: float, h: float, mat: Material) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top; c.bottom_radius = r_bot; c.height = h; c.radial_segments = 10
	c.material = mat
	return c


static func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, layer_mask: int) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
