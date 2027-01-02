class_name SaberCuts
extends Node

# What lightsabers did to one ship or speeder: burnt lines where the blade touched it, and parts that were cut off.
# It sits as a child on the ship and is gone with the next load_ship_spec() / load_vehicle_spec(), so "Repair and recall" mends all.
#
# A part can only come off where PARTS says so, and takes several swings. Big ships have no parts here, they only get marks
# and broken systems. Ships of friends and the walk-in ships of missions are never cut.
# In co-op the game of whoever swings decides; CoopSync carries marks and cuts to the friends ("cuts") and keeps them for the ghosts.

const GROUP := "saber_targets"
const SHADER := preload("res://assets/shaders/saber_cuts.gdshader")
const MAX_LINES: int = 48  # of one mesh, as in the shader
const MAX_PIECES: int = 10
const PIECE_SEC: float = 150.0
const SWINGS := {"leg": 3.0, "half": 4.0}  # light swings until it is off, a heavy one counts double
const SWINGS_ELSE: float = 5.0
const OWN_TOUGHER: float = 2.0  # the player's own ships and speeder
const CALM_SEC: float = 20.0  # after this long the next swing at an own ship only burns it
const LINE_COOLS: float = 2.6
const EDGE_COOLS: float = 5.0

# The planes that bound a part, in the space of the ship; the part lies on their upper side. "_l" parts exist on the right as well.
# The first part that fits a hit gets it, so the outermost come first. What comes off with a part further in may be listed before it.
const LEFT := Vector3(-1, 0, 0)
const PARTS := {
	"tie_ln": {"wing_l": [Plane(Vector3(-0.985, 0.17, 0.0), 2.0)]},
	"tie_in": {"wing_l": [Plane(Vector3(-0.985, 0.17, 0.0), 1.95)]},
	"xwing": {
		"leg_l": [Plane(Vector3.DOWN, -0.42), Plane(LEFT, 0.3), Plane(Vector3.RIGHT, -1.05), Plane(Vector3.BACK, 1.0)],
		"leg_f": [Plane(Vector3.DOWN, -0.42), Plane(Vector3.FORWARD, 3.0)],
		"wing_l": [Plane(Vector3(-0.985, 0.0, 0.17), 2.75)],
		"engine_l": [Plane(LEFT, 1.08)],
	},
	"delta7": {
		"leg_l": [Plane(Vector3.DOWN, -0.4), Plane(LEFT, 0.7), Plane(Vector3.BACK, 1.0)],
		"leg_f": [Plane(Vector3.DOWN, -0.4), Plane(Vector3.FORWARD, 1.4)],
		"wing_l": [Plane(Vector3(-0.97, 0.0, 0.24), 2.05)],
		"engine_l": [Plane(Vector3.BACK, 2.35), Plane(LEFT, 0.5)],
	},
	"uwing": {
		"boom_l": [Plane(Vector3.FORWARD, 4.3), Plane(LEFT, 2.1)],
		"wing_l": [Plane(Vector3(-0.985, 0.0, 0.17), 4.3)],
		"engine_l": [Plane(LEFT, 2.72), Plane(Vector3.BACK, 0.3)],
	},
	"firespray": {
		"wing_l": [Plane(LEFT, 2.9), Plane(Vector3(-0.78, 0.62, 0.0), 4.54)],
		"engine_l": [Plane(Vector3.BACK, 3.37), Plane(LEFT, 1.35), Plane(Vector3.DOWN, -2.9)],
	},
	"wildspace_custom": {
		"fin_l": [Plane(LEFT, 2.1), Plane(Vector3.FORWARD, 4.2)],
		"engine_l": [Plane(Vector3(-0.985, 0.17, 0.0), 3.6)],
	},
	"yt1300": {"jaw_l": [Plane(Vector3(0.0, 0.17, -0.985), 6.3), Plane(LEFT, 1.25)]},
	"speeder_74z": {"half": [Plane(Vector3(0.0, 0.26, -0.966), 0.72)]},
	"landspeeder_x34": {"half": [Plane(Vector3(0.22, 0.2, -0.955), 0.42)]},
	"repulsor_skiff": {"half": [Plane(Vector3(0.15, 0.2, -0.968), 0.35)]},
}
# What no longer works without the part, as a limit for ShipDamage.parts ("_l" stands for the side)
const BREAKS := {
	"engine": {"engine_l": 0.0},
	"wing": {"steering": 0.4},
	"fin": {"steering": 0.6},
	"boom": {"weapons": 0.5},
	"jaw": {"weapons": 0.5},
}
const BREAKS_TIE := {"engine_l": 0.0, "steering": 0.4}  # its wings power it
const NAMES := {"leg": "landing leg", "wing": "wing", "engine": "engine", "fin": "front fin", "boom": "gun boom", "jaw": "front jaw"}

static var _pieces: Array = []

var host: Node3D
var model: Node3D
var id: String = ""
var parts: Dictionary = {}  # name -> planes
var worn: Dictionary = {}  # name -> how far it is cut, 1 = off
var gone: Dictionary = {}  # name -> heat of its edge

var _meshes: Array[MeshInstance3D] = []
var _lines: Dictionary = {}  # mesh index -> [[a, b, heat a, heat b], ...]
var _looks: Dictionary = {}  # mesh index -> ShaderMaterial
var _open: Dictionary = {}  # mesh index -> the line that is being drawn
var _unsent: Array = []
var _unsent_t: float = 0.0
var _clock: float = 0.0
var _last_strike: float = -INF
var _light: OmniLight3D
var _sinking: RigidBody3D
var _sink_t: float = 0.0


# ---------------------------------------------------------------- finding them

## Ships and speeders within reach of a blade here
static func near(at: Vector3, tree: SceneTree) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in tree.get_nodes_in_group(GROUP):
		var h := n as Node3D
		if h.is_visible_in_tree() and h.global_position.distance_to(at) < _reach_of(h) + 4.0:
			out.append(h)
	return out


static func _reach_of(h: Node3D) -> float:
	return (h as SixDofShip)._footprint.length() if h is SixDofShip else 9.0


## The blade goes from a to b: [host, mesh, point, normal] where it first meets one of them, or []
static func touch(hosts: Array[Node3D], a: Vector3, b: Vector3) -> Array:
	var best: Array = []
	var best_d := INF
	for h in hosts:
		var root: Node3D = model_of(h) if is_instance_valid(h) else null
		if root == null:
			continue
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.visible:
				continue
			var to: Transform3D = mi.global_transform.affine_inverse()
			var la: Vector3 = to * a
			var lb: Vector3 = to * b
			if not mi.get_aabb().grow(0.02).intersects_segment(la, lb):
				continue
			var hit: Dictionary = mi.mesh.generate_triangle_mesh().intersect_segment(la, lb)
			if hit.is_empty():
				continue
			var p: Vector3 = mi.global_transform * (hit["position"] as Vector3)
			if p.distance_to(a) < best_d:
				best_d = p.distance_to(a)
				best = [h, mi, p, (mi.global_basis * (hit["normal"] as Vector3)).normalized()]
	return best


static func model_of(h: Node3D) -> Node3D:
	if h is SixDofShip or h is HoverVehicle:
		return h._model_root
	return h.get_child(0) as Node3D if h is BountyGetaway or h is ImperialTroopSkiff else h


static func _id_of(h: Node3D) -> String:
	if h is SixDofShip:
		return str(h.ship_spec.get("id", ""))
	if h is HoverVehicle:
		return h.vehicle_id
	return h.model_id if h is BountyGetaway else ""


## Friends can't do anything to each other's ships
static func is_safe(h: Node3D) -> bool:
	return h is RideAnimal or (h is SixDofShip and h.remote_driven) or h.get_parent() is CoopSync


static func of(h: Node3D, make: bool = true) -> SaberCuts:
	var c := h.get_node_or_null(^"SaberCuts") as SaberCuts
	if c == null and make and model_of(h) != null:
		c = SaberCuts.new()
		c.name = "SaberCuts"
		c._setup(h)
		h.add_child(c)
	return c


## The ship is new again
static func clear(h: Node3D) -> void:
	var c := of(h, false)
	if c == null:
		return
	c.worn = {}
	c._tell([], true)
	h.remove_child(c)
	c.queue_free()


func _setup(h: Node3D) -> void:
	host = h
	model = model_of(h)
	id = _id_of(h)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			_meshes.append(mi)
	# Not the big scenery ships of missions: people have to walk around in them
	if h is SixDofShip and h.max_hull >= 1e8:
		return
	for p: String in PARTS.get(id, {}):
		var planes: Array = PARTS[id][p]
		parts[p] = planes
		if p.ends_with("_l"):
			parts[p.trim_suffix("_l") + "_r"] = planes.map(func(q: Plane) -> Plane: return Plane(Vector3(-q.normal.x, q.normal.y, q.normal.z), q.d))


func is_own() -> bool:
	return host is HoverVehicle or (host is SixDofShip and not host.damage.temporary)


# ---------------------------------------------------------------- marks

## The blade is at this point of a mesh now. Called again and again while it moves, which draws a line.
func burn(mi: MeshInstance3D, p: Vector3, normal: Vector3) -> void:
	for i in _meshes.size():
		var m: MeshInstance3D = _meshes[i]
		if not is_instance_valid(m) or not m.visible:
			continue
		var to: Transform3D = m.global_transform.affine_inverse()
		if m != mi:  # plating and the hull below it are separate meshes
			var la: Vector3 = to * (p + normal * 0.12)
			var lb: Vector3 = to * (p - normal * 0.12)
			if not m.get_aabb().intersects_segment(la, lb) or m.mesh.generate_triangle_mesh().intersect_segment(la, lb).is_empty():
				continue
		_draw(i, to * p)
	if _light == null:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.45, 0.12)
		_light.omni_range = 2.6
		_light.shadow_enabled = false
		host.add_child(_light)
	_light.global_position = p + normal * 0.25
	_light.light_energy = 2.2
	set_process(true)


func _draw(i: int, p: Vector3) -> void:
	if not _open.has(i):
		_open[i] = [p, p, 1.0, 1.0]
		_add_line(i, _open[i])
		return
	var l: Array = _open[i]
	var from: Vector3 = l[0]
	var end: Vector3 = l[1]
	if p.distance_to(end) < 0.02:
		return
	# Straight on makes the line longer, a bend starts the next one
	var bend: float = end.distance_to(Geometry3D.get_closest_point_to_segment(end, from, p))
	if from.distance_to(end) < 0.08 or (bend < 0.03 and (end - from).dot(p - end) > 0.0):
		l[1] = p
		l[3] = 1.0
		return
	_unsent.append([i, from, end])
	_open[i] = [end, p, l[3], 1.0]
	_add_line(i, _open[i])


## The blade has left the hull
func lift() -> void:
	for i: int in _open:
		_unsent.append([i, _open[i][0], _open[i][1]])
	_open.clear()


func _add_line(i: int, l: Array) -> void:
	var list: Array = _lines.get_or_add(i, [])
	list.append(l)
	if list.size() > MAX_LINES:
		list.pop_front()
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	var cool: float = exp(-delta / LINE_COOLS)
	var hot: bool = false
	for i: int in _lines:
		for l: Array in _lines[i]:
			l[2] = l[2] * cool if l[2] > 0.01 else 0.0
			l[3] = l[3] * cool if l[3] > 0.01 else 0.0
			hot = hot or l[2] + l[3] > 0.0
	for p: String in gone:
		gone[p] = gone[p] * exp(-delta / EDGE_COOLS) if gone[p] > 0.01 else 0.0
		hot = hot or gone[p] > 0.0
	if _light != null:
		_light.light_energy *= cool
	_show()
	_unsent_t += delta
	if not _unsent.is_empty() and _unsent_t > 0.1:
		_tell(_unsent)
		_unsent = []
		_unsent_t = 0.0
	if not hot and _unsent.is_empty() and _open.is_empty():
		if _light != null:
			_light.queue_free()
			_light = null
		set_process(false)


func _show() -> void:
	for i in _meshes.size():
		if is_instance_valid(_meshes[i]) and (_lines.has(i) or _looks.has(i)):
			_show_lines(_look(i), i)
			_show_edges(_look(i), _to_host(_meshes[i]))


func _look(i: int) -> ShaderMaterial:
	if not _looks.has(i):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.render_priority = 1
		mat.next_pass = _meshes[i].material_overlay
		_meshes[i].material_overlay = mat
		_looks[i] = mat
	return _looks[i]


## Lays something over a mesh, or takes it away again with null, without losing burnt lines that are there
static func overlay(mi: MeshInstance3D, mat: Material) -> void:
	var marks := mi.material_overlay as ShaderMaterial
	if marks != null and marks.shader == SHADER:
		marks.next_pass = mat
	else:
		mi.material_overlay = mat


func _show_lines(mat: ShaderMaterial, i: int) -> void:
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var box := AABB()
	for l: Array in _lines.get(i, []):
		a.append(Vector4(l[0].x, l[0].y, l[0].z, l[2]))
		b.append(Vector4(l[1].x, l[1].y, l[1].z, l[3]))
		box = AABB(l[0], Vector3.ZERO) if a.size() == 1 else box.expand(l[0])
		box = box.expand(l[1])
	box = box.grow(0.25)
	mat.set_shader_parameter("line_count", a.size())
	mat.set_shader_parameter("line_a", a)
	mat.set_shader_parameter("line_b", b)
	mat.set_shader_parameter("lines_min", box.position)
	mat.set_shader_parameter("lines_max", box.end)


func _show_edges(mat: ShaderMaterial, to_host: Transform3D) -> void:
	var planes := PackedVector4Array()
	var of_part := PackedVector4Array()
	for p: String in gone:
		for q: Plane in parts[p]:
			if planes.size() < 32:
				var l: Plane = _plane_in(q, to_host)
				planes.append(Vector4(l.normal.x, l.normal.y, l.normal.z, l.d))
				of_part.append(Vector4(float(gone.keys().find(p)), gone[p], 0.0, 0.0))
	mat.set_shader_parameter("plane_count", planes.size())
	mat.set_shader_parameter("planes", planes)
	mat.set_shader_parameter("plane_part", of_part)


func _to_host(n: Node3D) -> Transform3D:
	return host.global_transform.affine_inverse() * n.global_transform


# A plane of the ship in the space of one of its meshes
static func _plane_in(q: Plane, to_host: Transform3D) -> Plane:
	var n: Vector3 = to_host.basis.transposed() * q.normal
	return Plane(n / n.length(), (q.d - q.normal.dot(to_host.origin)) / n.length())


# ---------------------------------------------------------------- swings

static func _inside(planes: Array, p: Vector3) -> float:
	var d := INF
	for q: Plane in planes:
		d = minf(d, q.distance_to(p))
	return d


## One swing of the player has hit here. only_burn: from inside, or a ship in flight.
func strike(p: Vector3, heavy: bool, only_burn: bool = false) -> void:
	var own: bool = is_own()
	var calm: bool = _clock_now() - _last_strike > CALM_SEC
	_last_strike = _clock_now()
	if only_burn or (own and calm) or (parts.is_empty() and not host is SixDofShip):
		return
	var at: Vector3 = host.to_local(p)
	var power: float = (2.0 if heavy else 1.0) / (OWN_TOUGHER if own else 1.0)
	if host is SixDofShip:
		_hurt(at, power)
	for part: String in parts:
		if gone.has(part) or (part != "half" and _inside(parts[part], at) < -0.15):
			continue
		worn[part] = float(worn.get(part, 0.0)) + power / float(SWINGS.get(part.get_slice("_", 0), SWINGS_ELSE))
		if worn[part] >= 0.999:
			cut(part)
		_tell([])
		return


## The thrown lightsaber spins level: it leaves a line across the hull where it turns around
static func throw_at(from: Vector3, dir: Vector3, reach: float, tree: SceneTree) -> void:
	var hosts: Array[Node3D] = near(from + dir * reach, tree)
	var first: Array = touch(hosts, from, from + dir * reach)
	if first.is_empty() or is_safe(first[0]):
		return
	var cuts: SaberCuts = of(first[0])
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	for i in range(-10, 11):
		var hit: Array = touch(hosts, from, from + (dir * reach + side * i * 0.07).normalized() * (reach + 0.6))
		if hit.is_empty() or hit[1] != first[1]:
			cuts.lift()
		else:
			cuts.burn(hit[1], hit[2], hit[3])
	cuts.lift()
	cuts.strike(first[2], false)


static func _clock_now() -> float:
	return Time.get_ticks_msec() * 0.001


# A blade breaks what it hits, but never blows up the ship
func _hurt(at: Vector3, power: float) -> void:
	var ship := host as SixDofShip
	if ship.max_hull >= 1e8:
		return
	var big: bool = bool(ship.ship_spec.get("capital_class", false))
	ship.hull = maxf(minf(ship.hull, ship.max_hull * (0.6 if big else 0.2)), ship.hull - ship.max_hull * (0.002 if big else 0.02) * power)
	ship.last_hit_local = at
	ship.damage.hit(at, ship.max_hull * 0.03 * power)


# ---------------------------------------------------------------- cutting off

## quiet: it happened earlier. remote: a friend did it, whose game decides what it does to the ship.
func cut(part: String, quiet: bool = false, remote: bool = false) -> void:
	if gone.has(part) or not parts.has(part):
		return
	worn[part] = 1.0
	gone[part] = 0.0 if quiet else 1.0
	var planes: Array = parts[part]
	var two: bool = part == "half"
	var off: Array = []
	var rest: Array = []
	for i in _meshes.size():
		var mi: MeshInstance3D = _meshes[i]
		if not is_instance_valid(mi) or not mi.visible or mi.mesh == null:
			continue
		var to: Transform3D = _to_host(mi)
		var local: Array = planes.map(func(q: Plane) -> Plane: return _plane_in(q, to))
		var where: int = _side(mi.get_aabb(), local)
		if where < 0:
			rest.append([mi.mesh, to, _overrides(mi), i])
			continue
		if where > 0:
			off.append([mi.mesh, to, _overrides(mi), i])
			mi.visible = false
			_set_shape(mi, null)
			continue
		var halves: Array = split(mi.mesh, local)
		if halves[0] == null:
			rest.append([mi.mesh, to, _overrides(mi), i])
			continue
		var had: Array = _overrides(mi)
		off.append([halves[0], to, _pick(had, halves[2]), i])
		if halves[1] == null:
			mi.visible = false
			_set_shape(mi, null)
			continue
		rest.append([halves[1], to, _pick(had, halves[3]), i])
		mi.mesh = halves[1]
		var kept: Array = _pick(had, halves[3])
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, kept[s])
		_look(i)
		if not two:
			_set_shape(mi, mi.mesh)
	_hide_fittings(planes)
	var outer: String = part.replace("engine", "wing")
	if outer != part and id in ["xwing", "uwing"] and not gone.has(outer):  # hung on it
		gone[outer] = 0.0
		worn[outer] = 1.0
	_show()
	set_process(true)
	if not quiet:
		var away: Vector3 = host.global_basis * (planes[0] as Plane).normal
		for q: Plane in planes:
			if absf(q.normal.x) > 0.5:
				away = host.global_basis * q.normal
		_drop(off, away)
		if two:
			_drop(rest, -away)
		_sparks()
	if two:
		model.visible = false
	if remote:
		return
	var side: String = part.right(2)
	if host is SixDofShip:
		var limits: Dictionary = BREAKS_TIE if id.begins_with("tie") else BREAKS.get(part.get_slice("_", 0), {})
		for what: String in limits:
			(host as SixDofShip).damage.lose(what.replace("_l", side) if what.ends_with("_l") else what, limits[what])
		if part.begins_with("leg") or id.begins_with("tie"):
			_sink()
		if is_own():
			GameEvents.toast_message.emit("%s %s cut off. Repair and recall at a shipyard brings it back" % [{"_l": "Left", "_r": "Right"}.get(side, "Front"), NAMES[part.get_slice("_", 0)]])
	elif host is HoverVehicle:
		(host as HoverVehicle).fall_apart()
	elif host is BountyGetaway:
		(host as BountyGetaway).health.take_damage(1e6, true, host.global_position, "lightsaber")


# 1 = all of it is in the part, -1 = nothing, 0 = the cut goes through
static func _side(box: AABB, planes: Array) -> int:
	var all_in: bool = true
	for q: Plane in planes:
		var low := INF
		var high := -INF
		for c in 8:
			var d: float = q.distance_to(box.get_endpoint(c))
			low = minf(low, d)
			high = maxf(high, d)
		if high <= 0.0:
			return -1
		all_in = all_in and low >= 0.0
	return 1 if all_in else 0


static func _overrides(mi: MeshInstance3D) -> Array:
	return range(mi.mesh.get_surface_count()).map(func(s: int) -> Material: return mi.get_surface_override_material(s))


static func _pick(list: Array, which: Array) -> Array:
	return which.map(func(s: int) -> Material: return list[s])


static func _set_shape(mi: MeshInstance3D, mesh: Mesh) -> void:
	for b in mi.get_children():
		if b is StaticBody3D:
			for cs in b.get_children():
				if cs is CollisionShape3D:
					if mesh == null:
						cs.queue_free()
					else:
						var shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
						shape.backface_collision = true
						cs.shape = shape


# Lamps, lights and added parts that sat on what is gone
func _hide_fittings(planes: Array) -> void:
	for n in host.find_children("*", "VisualInstance3D", true, false):
		if (n is MeshInstance3D and _meshes.has(n)) or n == _light or n is Camera3D or not (n as Node3D).visible:
			continue
		if _inside(planes, host.to_local((n as Node3D).global_position)) > 0.0 and (n as VisualInstance3D).get_aabb().size.length() < 8.0:
			(n as Node3D).visible = false


# The cut off part as a loose thing that falls down
func _drop(bits: Array, away: Vector3) -> void:
	if bits.is_empty() or not host.is_inside_tree():
		return
	var body := RigidBody3D.new()
	body.name = "CutOffPart"
	body.collision_layer = 1
	body.collision_mask = 1
	body.angular_damp = 0.6
	var box := AABB()
	for e: Array in bits:
		var mi := MeshInstance3D.new()
		mi.mesh = e[0]
		mi.transform = e[1]
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, e[2][s])
		body.add_child(mi)
		var b: AABB = (e[1] as Transform3D) * mi.get_aabb()
		box = b if body.get_child_count() == 1 else box.merge(b)
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.render_priority = 1
		mi.material_overlay = mat
		_show_lines(mat, e[3])
		_show_edges(mat, e[1])
		mi.set_meta("hot", ["line_a", "line_b", "plane_part"].map(func(what: String) -> PackedVector4Array: return mat.get_shader_parameter(what)))
	for e: Array in bits:
		var shape := CollisionShape3D.new()
		shape.shape = (e[0] as Mesh).create_convex_shape(true, true)
		shape.transform = e[1]
		if shape.shape != null and (shape.shape as ConvexPolygonShape3D).points.size() > 3:
			body.add_child(shape)
	body.mass = clampf(box.size.x * box.size.y * box.size.z * 60.0, 40.0, 1500.0)
	_pieces = _pieces.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	if _pieces.size() >= MAX_PIECES:
		_pieces.pop_front().queue_free()
	_pieces.append(body)
	for n in [host] + host.find_children("*", "CollisionObject3D", true, false):
		if n is PhysicsBody3D:
			body.add_collision_exception_with(n)
	get_tree().current_scene.add_child(body, true)
	body.global_transform = host.global_transform.orthonormalized()
	body.reset_physics_interpolation()
	body.linear_velocity = away * 1.3 + Vector3.UP * 0.4
	body.angular_velocity = away.cross(Vector3.UP) * -0.5
	var cool := body.create_tween()
	cool.tween_method(func(h: float) -> void:
		for c in body.get_children():
			if c is MeshInstance3D:
				_heat_piece(c.material_overlay, c.get_meta("hot"), h), 1.0, 0.0, 16.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	cool.tween_interval(PIECE_SEC)
	cool.tween_callback(body.queue_free)


static func _heat_piece(mat: ShaderMaterial, hot: Array, h: float) -> void:
	for k in 3:
		var v: PackedVector4Array = (hot[k] as PackedVector4Array).duplicate()
		for i in v.size():
			if k == 2:
				v[i].y *= h
			else:
				v[i].w *= h
		mat.set_shader_parameter(["line_a", "line_b", "plane_part"][k], v)


func _sparks() -> void:
	var at: Vector3 = _light.global_position if _light != null else host.global_position + Vector3.UP
	VehicleCrashFX.spawn_impact_vfx(get_tree().current_scene, at, "scrape")
	AudioDirector.play_sfx_3d("saber_swing_heavy", at, 3.0, 0.05, 60.0)
	AudioDirector.play_sfx_3d("sfoil_actuate", at, 2.0, 0.1, 60.0)


# Without a leg or a wing to stand on the ship sinks down. A loose body with its shape does the falling, the ship follows it.
func _sink() -> void:
	var ship := host as SixDofShip
	if not ship.is_landed or ship.pilot_active:
		return
	if is_instance_valid(_sinking):
		_sinking.queue_free()
	var points := PackedVector3Array()
	for mi in _meshes:
		if is_instance_valid(mi) and mi.visible and mi.mesh != null:
			points.append_array(_to_host(mi) * mi.mesh.get_faces())
	var outer := PackedVector3Array()
	for d in 96:  # only the outermost points
		var y: float = 1.0 - 2.0 * (d + 0.5) / 96.0
		var dir := Vector3(cos(d * 2.4) * sqrt(1.0 - y * y), y, sin(d * 2.4) * sqrt(1.0 - y * y))
		var best: Vector3 = points[0]
		for k in range(0, points.size(), 7):
			if points[k].dot(dir) > best.dot(dir):
				best = points[k]
		outer.append(best)
	_sinking = RigidBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = ConvexPolygonShape3D.new()
	(cs.shape as ConvexPolygonShape3D).points = outer
	_sinking.add_child(cs)
	_sinking.collision_layer = 0
	_sinking.collision_mask = 1
	_sinking.mass = 400.0
	_sinking.angular_damp = 1.5
	for n in [host] + host.find_children("*", "PhysicsBody3D", true, false) + _pieces:
		if is_instance_valid(n) and n is PhysicsBody3D:
			_sinking.add_collision_exception_with(n)
	get_tree().current_scene.add_child(_sinking)
	_sinking.global_transform = host.global_transform.orthonormalized()
	_sinking.global_position.y += 0.03
	_sink_t = 5.0
	set_physics_process(true)
	ship.damage.lying = true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_sinking):
		set_physics_process(false)
		return
	_sink_t -= delta
	var ship := host as SixDofShip
	if _sink_t > 0.0 and ship.is_landed and not ship.pilot_active:
		host.global_transform = _sinking.global_transform
		var w: Node = FightSync.now.world if FightSync.now != null else null
		if w != null and w._hangar_dock_xfs.has(ship):
			w._hangar_dock_xfs[ship] = w._capital_ship.global_transform.affine_inverse() * host.global_transform
		if not _sinking.sleeping:
			return
	_sinking.queue_free()
	_sinking = null


# ---------------------------------------------------------------- cutting a mesh

## [inside, outside, surfaces of inside, surfaces of outside]. The part inside all planes, which are in the space of the mesh, and the rest.
static func split(mesh: Mesh, planes: Array) -> Array:
	var out: Array = [ArrayMesh.new(), ArrayMesh.new()]
	var which: Array = [[], []]
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var far: Array[PackedFloat32Array] = []
		for q: Plane in planes:
			var d := PackedFloat32Array()
			d.resize(v.size())
			var n: Vector3 = q.normal
			var c: float = q.d
			for i in v.size():
				d[i] = n.dot(v[i]) - c
			far.append(d)
		var sides: Array = [_Side.new(arrays), _Side.new(arrays)]
		for t in range(0, idx.size(), 3):
			var a: int = idx[t]
			var b: int = idx[t + 1]
			var c: int = idx[t + 2]
			var all_in: bool = true
			var out_of_one: bool = false
			for d in far:
				var k: int = int(d[a] > 0.0) + int(d[b] > 0.0) + int(d[c] > 0.0)
				all_in = all_in and k == 3
				if k == 0:
					out_of_one = true
					break
			if out_of_one:
				sides[1].triangle(a, b, c)
			elif all_in:
				sides[0].triangle(a, b, c)
			else:
				_cut_triangle([a, b, c], planes, arrays, sides)
		for k in 2:
			if sides[k].idx.size() > 0:
				(out[k] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sides[k].arrays())
				(out[k] as ArrayMesh).surface_set_material(out[k].get_surface_count() - 1, mesh.surface_get_material(s))
				which[k].append(s)
	return [out[0] if not which[0].is_empty() else null, out[1] if not which[1].is_empty() else null, which[0], which[1]]


static func _cut_triangle(tri: Array, planes: Array, arrays: Array, sides: Array) -> void:
	var poly: Array = tri.map(func(i: int) -> Array: return _vertex(arrays, i))
	for q: Plane in planes:
		var front: Array = []
		var back: Array = []
		for i in poly.size():
			var a: Array = poly[i]
			var b: Array = poly[(i + 1) % poly.size()]
			var da: float = q.distance_to(a[0])
			var db: float = q.distance_to(b[0])
			(front if da > 0.0 else back).append(a)
			if (da > 0.0) != (db > 0.0):
				var m: Array = []
				for k in a.size():
					m.append(null if a[k] == null else lerp(a[k], b[k], da / (da - db)))
				front.append(m)
				back.append(m)
		if back.size() > 2:
			sides[1].fan(back)
		poly = front
		if poly.size() < 3:
			return
	sides[0].fan(poly)


static func _vertex(arrays: Array, i: int) -> Array:
	var tan: Variant = null
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		tan = Vector4(t[i * 4], t[i * 4 + 1], t[i * 4 + 2], t[i * 4 + 3])
	return [arrays[Mesh.ARRAY_VERTEX][i], _at(arrays[Mesh.ARRAY_NORMAL], i), tan, _at(arrays[Mesh.ARRAY_COLOR], i), _at(arrays[Mesh.ARRAY_TEX_UV], i), _at(arrays[Mesh.ARRAY_TEX_UV2], i)]


static func _at(list: Variant, i: int) -> Variant:
	return list[i] if list != null else null


# Collects the triangles of one surface on one side of the cut
class _Side:
	var idx := PackedInt32Array()
	var _from: Array
	var _map := PackedInt32Array()  # old index -> new
	var _old := PackedInt32Array()
	var _new: Array = []  # vertices made by the cut, behind the old ones
	var _new_idx: Array[Vector3i] = []

	func _init(arrays: Array) -> void:
		_from = arrays
		_map.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		_map.fill(-1)

	func triangle(a: int, b: int, c: int) -> void:
		for i in [a, b, c]:
			if _map[i] < 0:
				_map[i] = _old.size()
				_old.append(i)
			idx.append(_map[i])

	func fan(poly: Array) -> void:
		var first: int = _new.size()
		_new.append_array(poly)
		for i in range(1, poly.size() - 1):
			for k in [first, first + i, first + i + 1]:
				idx.append(-1 - k)

	func arrays() -> Array:
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		for i in idx.size():
			if idx[i] < 0:
				idx[i] = _old.size() - 1 - idx[i]
		var kinds: Array = [[Mesh.ARRAY_VERTEX, PackedVector3Array()], [Mesh.ARRAY_NORMAL, PackedVector3Array()], [Mesh.ARRAY_TANGENT, PackedFloat32Array()],
			[Mesh.ARRAY_COLOR, PackedColorArray()], [Mesh.ARRAY_TEX_UV, PackedVector2Array()], [Mesh.ARRAY_TEX_UV2, PackedVector2Array()]]
		for k in kinds.size():
			var from: Variant = _from[kinds[k][0]]
			if from == null:
				continue
			var list: Variant = kinds[k][1]
			if k == 2:
				for i in _old:
					list.append_array(from.slice(i * 4, i * 4 + 4))
				for v: Array in _new:
					list.append_array(PackedFloat32Array([v[2].x, v[2].y, v[2].z, v[2].w]))
			else:
				for i in _old:
					list.append(from[i])
				for v: Array in _new:
					list.append(v[k].normalized() if k == 1 else v[k])
			out[kinds[k][0]] = list
		out[Mesh.ARRAY_INDEX] = idx
		return out


# ---------------------------------------------------------------- co-op

## Everything so far, for someone who joins: [lines, worn]
func state() -> Array:
	var all: Array = []
	for i: int in _lines:
		for l: Array in _lines[i]:
			all.append([i, l[0], l[1]])
	return [all, worn.duplicate()]


## From a friend. quiet: it is older, so nothing glows or falls any more.
func apply(lines: Array, worn_there: Dictionary, quiet: bool) -> void:
	var heat: float = 0.0 if quiet else 1.0
	for l: Array in lines:
		if l[0] is int and l[0] >= 0 and l[0] < _meshes.size():
			_add_line(l[0], [l[1], l[2], heat, heat])
	for p: String in worn_there:
		if not parts.has(p):
			continue
		worn[p] = maxf(float(worn.get(p, 0.0)), float(worn_there[p]))
		if worn[p] >= 0.999:
			cut(p, quiet, true)


func _tell(lines: Array, fresh: bool = false) -> void:
	if FightSync.now != null and HolonetNet.is_online_coop() and not is_safe(host):
		FightSync.now.world._coop.tell_cuts(host, lines, worn, fresh)
