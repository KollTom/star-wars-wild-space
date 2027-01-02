class_name CreatureSpear
extends MeshInstance3D

# The hunter's spear in the side of a wounded animal. Its middle axis is the shaft, the point is down.

static var _shaft: CylinderMesh  # one for all
static var _cloth: CylinderMesh


func _init() -> void:
	if _shaft == null:
		_shaft = _rod(0.022, 0.034, 1.7, Color(0.33, 0.23, 0.15))
		_cloth = _rod(0.05, 0.06, 0.22, Color(0.62, 0.12, 0.08))
	mesh = _shaft
	var band := MeshInstance3D.new()
	band.mesh = _cloth
	band.position.y = 0.55
	add_child(band)


static func _rod(top: float, bottom: float, height: float, colour: Color) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 7
	m.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.85
	m.material = mat
	return m
