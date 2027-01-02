class_name CreatureSpit
extends GrenadeProjectile

# A gob of lava a Cindermaw spits. It flies, bursts and is shared in co-op like a grenade that goes off where it lands.

const SPEED := 17.0  # slow enough to come down from above, a flat shot ends at the first bump

static var _look: SphereMesh  # one for all


static func throw(from: Node3D, at: Vector3, target: Vector3, dmg: float, by: Node3D) -> void:
	var s := CreatureSpit.new()
	from.get_tree().current_scene.add_child(s)
	var t: float = clampf(at.distance_to(target) / SPEED, 0.15, 3.0)
	var arc: float = 0.5 * float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * t
	# It flies through people, so it bursts at the target by time. Where the land falls away behind them it used to miss
	s.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE  # or it falls short
	s.setup(at, (target - at) / t + Vector3.UP * arc, {"kind": "lava", "damage": dmg, "radius": 3.6, "fuse": t + 0.05, "impact_fuse": true}, by)
	CreatureCatalog.cry(from, "cindermaw_spit.wav")


func _dress() -> void:
	if _look == null:
		_look = SphereMesh.new()
		_look.radius = 0.24
		_look.height = 0.48
		_look.radial_segments = 8
		_look.rings = 5
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.5, 0.12)
		_look.material = mat
	for p: Vector3 in [Vector3.ZERO, Vector3(0.12, 0.1, 0.22), Vector3(-0.1, -0.06, 0.4)]:
		var gob := MeshInstance3D.new()
		gob.mesh = _look
		gob.position = p
		gob.scale = Vector3.ONE * (1.0 - p.length())
		gob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gob)
