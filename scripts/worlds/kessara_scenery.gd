class_name KessaraScenery
extends RefCounted
# Puts the modelled Mos Vespera, house exteriors and landmarks of the new Kessara into the world.
# Positions of everything a player uses are in kessara_places.gd.

const MODELS := "res://assets/models/worlds/kessara/"
const LANTERN_COLOR := Color(1.0, 0.62, 0.28)

static var _solid_parts: Dictionary = {}  # name of a mesh -> its extra collision, see tools/bake_solid_parts.gd
static var _house_parts: Dictionary = {}  # "<group>" -> Array of [mesh, material id]


## Town, stalls, landing pad and lanterns. Fills booths with one node per market stall.
static func build_city(hub: Node3D, booths: Dictionary) -> void:
	var city := (load(MODELS + "kessara_city.glb") as PackedScene).instantiate() as Node3D
	city.name = "MosVesperaCity"
	KessaraLook.paint(city)
	solid(city)
	(city.get_node("lamps_col") as Node3D).name = "StreetLanternColliders"
	(city.get_node("props_col") as Node3D).name = "BazaarPropColliders"
	fill_gaps(city)
	hub.add_child(city)
	for n in city.get_children():
		if not String(n.name).begins_with("booth_"):
			continue
		var id := String(n.name).trim_prefix("booth_").trim_suffix("_col").get_slice("__", 0)
		if not booths.has(id):
			var holder := Node3D.new()
			holder.name = "Booth_" + id
			holder.position = KessaraPlaces.CITY[id]
			hub.add_child(holder)
			booths[id] = holder
		n.reparent(booths[id])
	_lanterns(city.find_children("light_*", "Node3D", true, false))


## A house from EnterableHouseBuilder in the new look: its plan, collision and furniture stay, the outside is a model.
static func house(parent: Node3D, variant: String, pos: Vector3, yaw: float, label: String, kind: String, pbr: Callable) -> Node3D:
	var root := EnterableHouseBuilder.build_house(parent, variant, pos, yaw, label, kind, pbr)
	if KessaraPlaces.USE_NEW:
		for n in root.get_children():
			if String(n.name).begins_with("ExtShadow") or String(n.name).begins_with("ExtNoShadow"):
				n.free()
		part(root, "house_" + variant)
	return root


## Adds one named model of kessara_houses.glb (house, plant, tent) to parent.
static func part(parent: Node3D, group: String, xf := Transform3D.IDENTITY) -> void:
	for p: Array in parts(group):
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.transform = xf
		mi.name = "%s__%s" % [group, p[1]]
		mi.material_override = KessaraLook.material(p[1])
		if p[1] in KessaraLook.NO_SHADOW:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if String(p[1]).begins_with("cloth"):  # awnings and tents carry a hero
			mi.create_trimesh_collision()
			solid(mi)
		fill_gaps(mi)
		parent.add_child(mi)


static func parts(group: String) -> Array:
	if _house_parts.is_empty():
		var scene := (load(MODELS + "kessara_houses.glb") as PackedScene).instantiate()
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			var key := String(n.name).split("__")
			if not _house_parts.has(key[0]):
				_house_parts[key[0]] = []
			_house_parts[key[0]].append([(n as MeshInstance3D).mesh, key[1]])
		scene.free()
	return _house_parts[group]


## Adds a landmark of kessara_marks.glb (or of an already loaded scene) with its walls and lights to parent.
static func mark(parent: Node3D, key: String, from: Node = null) -> void:
	var holder := Node3D.new()
	holder.name = "Landmark_" + key
	parent.add_child(holder)
	var scene: Node = from if from != null else (load(MODELS + "kessara_marks.glb") as PackedScene).instantiate()
	for n in scene.get_children():
		if String(n.name).begins_with("mark_%s_" % key):
			scene.remove_child(n)
			n.owner = null
			holder.add_child(n)
	if from == null:
		scene.free()
	KessaraLook.paint(holder)
	solid(holder)
	fill_gaps(holder)
	_lanterns(holder.find_children("*__light_*", "Node3D", true, false))


## Shows the modelled terminal instead of the boxes of a console; its collision and lights stay.
static func console(body: Node3D, turned: bool = false) -> void:
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false
	mark(body, "console")
	if turned:
		(body.get_node("Landmark_console") as Node3D).rotation_degrees.y = 180.0


## Makes the imported "-colonly" bodies behave like the game's other walls.
static func solid(root: Node) -> void:
	for n in root.find_children("*", "StaticBody3D", true, false):
		var b := n as StaticBody3D
		b.collision_layer = 1
		b.collision_mask = 0
		for c in b.get_children():
			var shape := (c as CollisionShape3D).shape as ConcavePolygonShape3D
			if shape != null:
				shape.backface_collision = true


## Collision for railings, pots, posts and whatever else the simple walls of a model leave open.
static func fill_gaps(root: Node) -> void:
	const PARTS := MODELS + "solid_parts.scn"
	if _solid_parts.is_empty() and ResourceLoader.exists(PARTS):
		var scene := (load(PARTS) as PackedScene).instantiate()
		for cs: CollisionShape3D in scene.get_children():
			_solid_parts[String(cs.name)] = cs.shape
		scene.free()
	var all: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		all.append(root)
	for mi in all:
		if not _solid_parts.has(String(mi.name)):
			continue
		var body := StaticBody3D.new()
		body.name = "SolidParts"
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = _solid_parts[String(mi.name)]
		body.add_child(cs)
		mi.add_child(body)


static func _lanterns(spots: Array[Node]) -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1.0, 0.75, 0.4, 0.55), Color(1.0, 0.5, 0.2, 0.16), Color(1.0, 0.4, 0.1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	for n in spots:
		var l := OmniLight3D.new()
		l.light_color = LANTERN_COLOR
		l.light_energy = 2.6
		l.omni_range = 8.0
		l.omni_attenuation = 1.3
		l.distance_fade_enabled = true
		l.distance_fade_begin = 28.0
		l.distance_fade_length = 10.0
		n.add_child(l)
		var halo := Sprite3D.new()
		halo.texture = tex
		halo.pixel_size = 0.034
		halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		halo.visibility_range_end = 90.0
		n.add_child(halo)
