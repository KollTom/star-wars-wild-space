class_name PeopleClips
extends RefCounted
# What everybody on the townspeople's rig can do besides idle, walk and talk, and the tools for it. The clips are shared:
# assets/models/characters/people_clips.glb, built by tools/blender_scripts/build_people_clips.py.

const CLIPS := "res://assets/models/characters/people_clips.glb"
const ONCE: Array[String] = ["wave", "kneel_shoot"]

# clip -> [tool, where]; "hand" and "left" are held, "arms" is carried before the chest, a Vector3 stands on the ground
const TOOLS := {
	"hoe": [["hoe", "hand"]], "sweep": [["broom", "hand"]], "hammer": [["hammer", "hand"]], "stir": [["ladle", "hand"]],
	"water": [["can", "hand"]], "pick": [["basket", Vector3(0.36, 0.0, -0.46)]], "drink": [["mug", "hand"]], "sit_drink": [["mug", "hand"]],
	"sit_eat": [["bowl", "left"], ["spoon", "hand"]],
	"rifle": [["rifle", "hand"]], "rifle_walk": [["rifle", "hand"]], "sneak": [["rifle", "hand"]], "kneel_aim": [["rifle", "hand"]], "kneel_shoot": [["rifle", "hand"]],
}

# What can be done with the things a body always has in its hands; for the rest it puts them away
const KEEPS: Array[String] = ["", "idle", "walk", "talk", "sit", "sit_talk", "look", "fix", "work", "sleep"]

const RIFLE := "res://assets/models/weapons/blaster_dlt19x.glb"

static var _free: Dictionary = {}  # mesh -> the same mesh with empty hands (or itself)
static var _library: AnimationLibrary
static var _tools: Dictionary = {}  # name -> [[mesh, material id], ...]


static func library() -> AnimationLibrary:
	if _library == null:
		var scene := (load(CLIPS) as PackedScene).instantiate()
		_library = (scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).get_animation_library(&"")
		scene.free()
		for clip in _library.get_animation_list():
			_library.get_animation(clip).loop_mode = Animation.LOOP_NONE if String(clip) in ONCE else Animation.LOOP_LINEAR
	return _library


static func add_to(player: AnimationPlayer) -> void:
	if not player.has_animation_library(&"life"):
		player.add_animation_library(&"life", library())


## The clip for something to do: one of the body's own, or a shared one
static func clip_of(act: StringName) -> StringName:
	return StringName("life/" + act) if library().has_animation(act) else act


static func has_clip(act: StringName) -> bool:
	return library().has_animation(act)


## Gives a body the tools for that, and takes away the ones it had. load: what it carries with both arms.
static func hold(model: Node3D, act: String, load_name: String = "") -> void:
	var want: Array = TOOLS.get(act, []).duplicate()
	if load_name != "":
		want.append([load_name, "arms"])
	_free_hands(model, load_name != "" or not act in KEEPS)
	var key := str(want)
	if model.get_meta("holds", "[]") == key:
		return
	model.set_meta("holds", key)
	for n in model.find_children("LifeTool*", "Node3D", true, false):
		n.queue_free()
	for t: Array in want:
		_give(model, t[0], t[1])


static func _free_hands(model: Node3D, free: bool) -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin == null or not mi.mesh is ArrayMesh:
			continue
		if not mi.has_meta("own_mesh"):
			mi.set_meta("own_mesh", mi.mesh)
		var own: ArrayMesh = mi.get_meta("own_mesh")
		if free and not _free.has(own):
			_free[own] = _emptied(own, mi)
		var want: ArrayMesh = _free[own] if free else own
		if mi.mesh != want:
			mi.mesh = want


# A hand itself is one piece of over 400 triangles in one surface; what else hangs on the hand bones is held.
static func _emptied(mesh: ArrayMesh, mi: MeshInstance3D) -> ArrayMesh:
	var skel := mi.get_node(mi.skeleton) as Skeleton3D
	var hands: Array[int] = []
	for b in mi.skin.get_bind_count():
		var bone := String(mi.skin.get_bind_name(b))
		if bone == "":
			bone = skel.get_bone_name(mi.skin.get_bind_bone(b))
		if bone.begins_with("Hand"):
			hands.append(b)
	var out := ArrayMesh.new()
	var gone := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var keep := PackedInt32Array()
		var held := 0
		for t in range(0, index.size(), 3):
			var v := index[t] * per
			var best := v
			for k in range(1, per):
				if weights[v + k] > weights[best]:
					best = v + k
			if bones[best] in hands:
				held += 1
			else:
				keep.append_array([index[t], index[t + 1], index[t + 2]])
		if held > 0 and held < 400:
			gone += held
			if keep.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out if gone > 0 else mesh


static func _give(model: Node3D, tool_name: String, where: Variant) -> void:
	var at: Node3D = model
	var xf := Transform3D()
	if where is Vector3:
		xf.origin = where
	else:
		var skel := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var b := BoneAttachment3D.new()
		b.name = "LifeTool_at"
		b.bone_name = {"hand": "WeaponSocket.R", "left": "Hand.L", "arms": "Chest"}[where]
		skel.add_child(b)
		at = b
		match where:
			"hand":
				xf.basis = Basis(Vector3.RIGHT, PI * 0.5)
			"left":  # stands on the thumb side of the fist
				xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.08, 0.05))
			"arms":
				xf = (model.global_transform.affine_inverse() * skel.global_transform * skel.get_bone_global_rest(skel.find_bone("Chest"))).affine_inverse() * Transform3D(Basis(), Vector3(0.0, 0.86, -0.40))
	var holder := Node3D.new()
	holder.name = "LifeTool_" + tool_name
	holder.transform = xf
	at.add_child(holder)
	if tool_name == "rifle":
		holder.add_child((load(RIFLE) as PackedScene).instantiate())
		return
	if CreatureCatalog.SPECIES.has(tool_name):
		holder.add_child(dead_animal(tool_name, &"die"))
		holder.get_child(0).rotation.y = PI * 0.5
		return
	for p: Array in _parts(tool_name):
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = KessaraLook.material(p[1])
		mi.visibility_range_end = 45.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)


## An animal that does not move any more, in the last moment of a clip
static func dead_animal(species: String, clip: StringName) -> Node3D:
	var body := (load(CreatureCatalog.MODELS + str(CreatureCatalog.SPECIES[species]["model"])) as PackedScene).instantiate() as Node3D
	var player := body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for n in body.find_children("*Saddle", "MeshInstance3D", true, false):
		n.free()
	player.play(clip)
	player.seek(player.current_animation_length, true)
	player.pause()
	return body


static func _parts(tool_name: String) -> Array:
	if _tools.is_empty():
		var scene := (load("res://assets/models/worlds/kessara/people_tools.glb") as PackedScene).instantiate()
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			var key := String(n.name).split("__")
			if not _tools.has(key[0]):
				_tools[key[0]] = []
			_tools[key[0]].append([(n as MeshInstance3D).mesh, key[1]])
		scene.free()
	return _tools[tool_name]
