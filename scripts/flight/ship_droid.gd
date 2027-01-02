class_name ShipDroid
extends Node3D

# A droid that belongs to a ship's crew. Built from the town droids' models, but in the colours of its ship and with gear
# the town droids don't have: a tool pack with an antenna, a folded welding arm and a work lamp. Solid, and when spoken to
# it says what is broken and what to repair first. Everything is fixed in make(), so a plain duplicate() looks the same.

const ASTRO := "res://assets/models/characters/droid_astromech.glb"
const GONK := "res://assets/models/characters/droid_gonk.glb"
# hull, trim
const COLORS := {
	"cr90_corvette": [Color(0.42, 0.16, 0.10), Color(0.70, 0.62, 0.48)],
	"arquitens_cruiser": [Color(0.055, 0.06, 0.07), Color(0.52, 0.05, 0.04)],
	"venator_destroyer": [Color(0.24, 0.27, 0.31), Color(0.58, 0.20, 0.07)],
}
const COLORS_ANY := [Color(0.20, 0.23, 0.24), Color(0.68, 0.30, 0.06)]
const TALK_DIST := 2.6

@export var gonk: bool = false
@export var title: String = "Ship droid"


static func make(is_gonk: bool, called: String, ship_id: String) -> ShipDroid:
	var d := ShipDroid.new()
	d.gonk = is_gonk
	d.title = called
	d.set_meta("no_curve", true)
	var model := (load(GONK if is_gonk else ASTRO) as PackedScene).instantiate() as Node3D
	d.add_child(model)
	var col: Array = COLORS.get(ship_id, COLORS_ANY)
	var mats: Dictionary = {}
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as StandardMaterial3D
			var id: String = m.resource_name.trim_prefix("Gonk" if is_gonk else "Astro")
			if id in ["White", "Hull", "Blue", "Amber"]:
				m = m.duplicate()
				m.albedo_color = col[0] if id in ["White", "Hull"] else col[1]
				mi.set_surface_override_material(i, m)
			mats[id] = m
	d._build_gear(mats)
	for gi in d.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return d


# Solid for people. Hidden while the droid works outside.
func make_body() -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = "DroidBody"
	sb.collision_layer = 1 << 0
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.38
	cyl.height = 1.5 if gonk else 1.2
	cs.shape = cyl
	cs.position.y = cyl.height * 0.5
	sb.add_child(cs)
	add_child(sb)
	visibility_changed.connect(func() -> void: cs.disabled = not visible)
	return sb


func _ready() -> void:
	var anim := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null and anim.has_animation("idle"):
		anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("idle")


func _build_gear(mats: Dictionary) -> void:
	var hull: Material = mats.get("Blue", mats.get("Amber"))
	var dark: Material = mats["Dark"]
	var steel: Material = mats["Steel"]
	var back: float = 0.25  # the models look along -Z
	var y: float = 0.86 if gonk else 0.52
	# Tool pack on the back with straps, drawers and an antenna
	_box(Vector3(0.34, 0.34, 0.13), Vector3(0.0, y, back + 0.05), hull)
	_box(Vector3(0.36, 0.03, 0.15), Vector3(0.0, y + 0.06, back + 0.05), dark)
	_box(Vector3(0.36, 0.03, 0.15), Vector3(0.0, y - 0.07, back + 0.05), dark)
	for side: float in [-1.0, 1.0]:
		_rod(0.30, 0.035, Vector3(side * 0.205, y, back + 0.06), Vector3.ZERO, steel)
	_rod(0.62, 0.009, Vector3(0.13, y + 0.45, back + 0.08), Vector3(-5.0, 0.0, 0.0), steel)
	_box(Vector3(0.03, 0.045, 0.03), Vector3(0.13, y + 0.77, back + 0.05), mats["LampAmber" if not gonk else "LampRed"])
	# Work lamp on a short neck over the other shoulder
	_rod(0.20, 0.016, Vector3(-0.13, y + 0.24, back + 0.07), Vector3.ZERO, steel)
	_box(Vector3(0.13, 0.09, 0.09), Vector3(-0.13, y + 0.37, back + 0.04), dark)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.93, 0.78)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.86, 0.6)
	glow.emission_energy_multiplier = 1.4
	_box(Vector3(0.105, 0.065, 0.012), Vector3(-0.13, y + 0.37, back - 0.009), glow)
	if gonk:
		return
	# Folded welding arm along the front of the barrel
	_rod(0.05, 0.05, Vector3(0.17, 0.60, -0.245), Vector3(90.0, 0.0, 0.0), dark)
	_rod(0.24, 0.022, Vector3(0.17, 0.48, -0.275), Vector3.ZERO, steel)
	_rod(0.05, 0.036, Vector3(0.17, 0.36, -0.275), Vector3(90.0, 0.0, 0.0), dark)
	_rod(0.16, 0.017, Vector3(0.10, 0.40, -0.290), Vector3(0.0, 0.0, 60.0), steel)


func _box(size: Vector3, at: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	_part(bm, at, Vector3.ZERO, mat)


func _rod(length: float, r: float, at: Vector3, rot: Vector3, mat: Material) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = length
	cm.radial_segments = 12
	cm.rings = 1
	_part(cm, at, rot, mat)


func _part(mesh: PrimitiveMesh, at: Vector3, rot: Vector3, mat: Material) -> void:
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.rotation_degrees = rot
	add_child(mi)


# What is broken on the ship and what to repair first
func report(ship: SixDofShip) -> PackedStringArray:
	var dmg: ShipDamage = ship.damage
	var todo: Array = Array(ShipDamage.PARTS).filter(func(p: String) -> bool: return float(dmg.parts[p]) < 1.0)
	# An engine that keeps the ship on the ground or from flying straight comes first, then steering, then guns
	var rank := {"engine_l": 0, "engine_r": 0, "steering": 1, "weapons": 2}
	todo.sort_custom(func(a: String, b: String) -> bool:
		return rank[a] < rank[b] if rank[a] != rank[b] else float(dmg.parts[a]) < float(dmg.parts[b]))
	var burning: bool = ship.get_active_fire_count() > 0 or ship.systems._crash_plume() != null
	var hull: int = int(round(ship.hull / maxf(1.0, ship.max_hull) * 100.0))
	var out := PackedStringArray()
	var noise: String = "*Gonk.*" if gonk else "*Bleep-whirr.*"
	if todo.is_empty() and not burning and hull >= 100:
		out.append("%s The %s is in perfect shape. Nothing to repair." % [noise, str(ship.ship_spec.get("name", "ship"))])
		return out
	if burning:
		out.append("%s We are on fire! Put that out before anything else." % noise)
	if not todo.is_empty():
		out.append("%s%s." % ["" if burning else noise + " ", ", ".join(todo.map(func(p: String) -> String:
			return "%s: %d%%" % [ShipDamage.NAMES[p], int(round(float(dmg.parts[p]) * 100.0))]))])
		out.append("Repair the %s first. %s" % [str(ShipDamage.NAMES[todo[0]]).to_lower(), {
			"engine_l": "Until then we are slow and pull to the left.", "engine_r": "Until then we are slow and pull to the right.",
			"steering": "Until then we turn badly.", "weapons": "Everything else that matters still works.",
		}[todo[0]] if dmg.can_take_off() else "Without it we can't take off."])
	elif not burning:
		out.append("%s All systems work, only the hull took some hits." % noise)
	if not ship.remote_driven:
		out.append("Hull at %d%%. %s" % [hull, "Repairs are running." if ship.systems.repairing else "Press %s in the pilot seat and the work starts." % InputPromptHelper.key_label(&"ship_repair", "K")])
	return out
