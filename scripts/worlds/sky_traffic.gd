class_name SkyTraffic
extends Node3D

# Lightweight ambient sky shuttles looping overhead for living frontier atmosphere.

var _shuttles: Array[Dictionary] = []


func _ready() -> void:
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.54, 0.50, 0.46)
	hull_mat.roughness = 0.65
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(0.36, 0.84, 1.0)

	for i in 5:
		var root_s := Node3D.new()
		root_s.name = "SkyShuttle_%d" % i
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 0.7, 3.6)
		bm.material = hull_mat
		body.mesh = bm
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_s.add_child(body)

		var wings := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(4.8, 0.18, 1.4)
		wm.material = hull_mat
		wings.mesh = wm
		wings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_s.add_child(wings)

		var eng := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(1.1, 0.35, 0.25)
		em.material = glow_mat
		eng.mesh = em
		eng.position = Vector3(0.0, 0.0, 1.9)
		eng.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_s.add_child(eng)

		add_child(root_s)
		_shuttles.append({
			"node": root_s,
			"radius": 68.0 + float(i) * 26.0,
			"height": 34.0 + float(i) * 9.0,
			"speed": 0.16 + float(i) * 0.03,
			"phase": float(i) * 1.25,
		})


func _process(delta: float) -> void:
	for s in _shuttles:
		var ph: float = float(s["phase"]) + float(s["speed"]) * delta
		s["phase"] = ph
		var r: float = float(s["radius"])
		var h: float = float(s["height"])
		var node := s["node"] as Node3D
		var pos := Vector3(cos(ph) * r, h + sin(ph * 2.0) * 2.5, sin(ph) * r - 20.0)
		var next_pos := Vector3(cos(ph + 0.08) * r, h + sin((ph + 0.08) * 2.0) * 2.5, sin(ph + 0.08) * r - 20.0)
		node.position = pos
		node.look_at(next_pos, Vector3.UP)
