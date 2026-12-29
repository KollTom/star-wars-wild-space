class_name CurvedWorldHelper
extends RefCounted

# Compatibility stub after removing curved-world vertex Y-drop bending.
# World geometry now renders strictly flat (matching physics hitboxes 1:1, including
# flying ships viewed from surface turrets) and uses native StandardMaterial3D /
# ORMMaterial3D batching with atmospheric distance fog + infinite toroidal wrap-around.


static func clear_cache() -> void:
	pass


static func convert_material(_src: BaseMaterial3D) -> ShaderMaterial:
	return null


static func apply_recursive(_root: Node, _force_cull_margin: float = 0.0) -> void:
	pass


static func set_curvature_enabled(_root: Node, _enabled: bool) -> void:
	pass
