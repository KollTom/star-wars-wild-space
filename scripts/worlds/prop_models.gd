class_name PropModels
extends RefCounted

# Meshes of the small world props, one node each in props.glb (tools/blender_scripts/build_props_and_speeders.py).

const SCENE := preload("res://assets/models/worlds/props/props.glb")


static func make(prop: String) -> MeshInstance3D:
	var all := SCENE.instantiate()
	var mi := all.get_node(prop) as MeshInstance3D
	mi.owner = null
	all.remove_child(mi)
	all.free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 110.0
	return mi
