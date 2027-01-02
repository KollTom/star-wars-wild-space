class_name ShipSystems
extends Node3D

# Pilot switches of a SixDofShip: outside lights, rear ramp, ship scan, repairs and landing assist.
# The keys are the ship_* actions in the input map. FlightHUD shows the state, mos_vespera.gd lets the hero use the ramp on foot.

const RAMP_SPEED: float = 1.45
const RAMP_SHUT_DEG: float = -85.0  # rests on the hull above the doorway
const RAMP_TUCK := Vector3(0.0, -0.22, -7.7)  # the ramp of a big ship slides in under the hangar floor instead
const SCAN_SEC: float = 15.0
const SCAN_WAIT: float = 30.0
const REPAIR_WAIT: float = 60.0
# Seconds of work, share of the full hull, seconds per fire, how much each broken part gets back
const REPAIR_DROID := [9.0, 0.30, 1.8, 0.6]
const REPAIR_HAND := [18.0, 0.15, 3.6, 0.45]  # the hero, from outside
const WRECK_HOLDS_HAND: float = 240.0  # a patched wreck flies this long
const WRECK_HOLDS_DROID: float = 480.0
const EXTINGUISH_SEC: float = 3.6  # per fire, without a droid
const REPAIR_STOPPED_WAIT: float = 20.0
const ASSIST_MAX_ALT: float = 460.0

var ship: SixDofShip
var lights_on: bool = false
var ramp_open: bool = true
var bay: SixDofShip  # the big ship whose hangar this one is in or close to, then the ramp key works its door. Set by mos_vespera.gd.
var ask_door: Callable  # (big ship of a friend), set by mos_vespera.gd
var ramp_lock: String = ""  # why the ramp can't move right now, set by the hyperdrive
var scan_left: float = 0.0
var landing_assist: bool = false
var _scan_wait: float = 0.0
var repairing: bool = false
var repair_done: float = 0.0  # 0..1
var droid: RepairDroid  # outside, at work
var _repair_wait: float = 0.0
var _by_hand: Node3D  # the hero working outside, with or without the portable droid
var _progress_lbl: Label3D
var _fire_t: float = 0.0
var _last_health: float = 0.0
var _ramp_angle: float = 0.0
var _ramp_home: Vector3  # in the ship, where the ramp is when it is out
var _was_landed: bool = true
var _switches: Array[Vector3] = []  # beside the hangar door, in the ship
var _light_nodes: Array[Node3D] = []
var _strobe: OmniLight3D


# After the ship has loaded another model
func rebuild() -> void:
	lights_on = false
	for n in _light_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_light_nodes.clear()
	_strobe = null
	ramp_lock = ""
	landing_assist = false
	scan_left = 0.0
	_scan_wait = 0.0
	_repair_wait = 0.0
	repairing = false
	_by_hand = null
	_show_progress()
	if is_instance_valid(droid):
		droid.free()
	_was_landed = ship.is_landed
	ramp_open = _was_landed
	_ramp_angle = 0.0 if ramp_open else _shut_angle()
	if ship._boarding_ramp != null:
		_ramp_home = ship._boarding_ramp.position
	_switches.clear()
	if ship.hangar_door != null:
		ship.hangar_door.show_at(0.0 if ramp_open else 1.0)
		_build_switches()


func _unhandled_input(event: InputEvent) -> void:
	if ship.is_destroyed or not ship.pilot_active or ship.remote_driven or event.is_echo():
		return
	if landing_assist and (event.is_action_pressed("ship_land") or event.is_action_pressed("move_forward")):
		_stop_assist("Landing assist off, you have control")
		return
	if ship.controls_locked:
		return
	if event.is_action_pressed("ship_lights"):
		set_lights(not lights_on)
	elif event.is_action_pressed("ship_ramp"):
		toggle_ramp()
	elif event.is_action_pressed("ship_scan"):
		scan()
	elif event.is_action_pressed("ship_repair"):
		repair()
	elif event.is_action_pressed("ship_land"):
		start_landing_assist()


func _physics_process(delta: float) -> void:
	scan_left = maxf(0.0, scan_left - delta)
	_scan_wait = maxf(0.0, _scan_wait - delta)
	_repair_wait = maxf(0.0, _repair_wait - delta)
	# The ramp follows the ship: down after landing, up after take-off. The pilot can change it in between.
	if ship.is_landed != _was_landed:
		_was_landed = ship.is_landed
		ramp_open = _was_landed
	if ship._boarding_ramp != null:
		_ramp_angle = move_toward(_ramp_angle, 0.0 if ramp_open else _shut_angle(), delta * RAMP_SPEED)
		if ship.hangar_door != null:
			_tuck_ramp(ship._boarding_ramp, _ramp_home, _ramp_angle / _shut_angle())
		else:
			ship._boarding_ramp.rotation.x = _ramp_angle
	if ship.hangar_door != null:
		_move_door(delta)
	if _strobe != null:
		_strobe.visible = lights_on and fmod(ship._clock, 1.4) < 0.12
	if landing_assist:
		_tick_assist(delta)
	if repairing:
		_tick_repair(delta)


# ---------------------------------------------------------------- ramp

func _shut_angle() -> float:
	return deg_to_rad(RAMP_SHUT_DEG)


# k = 0 out, 1 in. Drops below the floor first.
static func _tuck_ramp(ramp: Node3D, home: Vector3, k: float) -> void:
	ramp.position = home + Vector3(0.0, RAMP_TUCK.y * minf(1.0, k * 12.0), RAMP_TUCK.z * k)


# For ships that are only a model and fly on their own: ramp and hangar door are shut
static func shut_model(model: Node3D, path: String) -> void:
	var spec: Dictionary = ShipCatalog.SHIPS.get(path.get_file().get_basename().trim_prefix("ship_"), {})
	var ramp := model.find_child("BoardingRamp", true, false) as Node3D
	if ramp != null:
		if spec.has("hangar_door"):
			_tuck_ramp(ramp, ramp.position, 1.0)
		else:
			ramp.rotation.x = deg_to_rad(RAMP_SHUT_DEG)
	if spec.has("hangar_door"):
		HangarDoor.build(model, spec["hangar_door"], float(spec["hangar_bay"]["bounds_min"].y)).show_at(1.0)


func has_ramp() -> bool:
	return ship._boarding_ramp != null


func toggle_ramp() -> bool:
	if is_instance_valid(bay):
		if bay.remote_driven:
			ask_door.call(bay)
			return true
		return bay.systems.toggle_ramp()
	if not has_ramp():
		GameEvents.toast_message.emit("This ship has no ramp")
		return false
	if ramp_lock != "":
		GameEvents.toast_message.emit(ramp_lock)
		return false
	set_ramp(not ramp_open)
	return true


func set_ramp(open: bool) -> void:
	if not has_ramp() or ramp_open == open:
		return
	ramp_open = open
	AudioDirector.play_sfx("sfoil_actuate", -3.0, 0.04, 0.7)
	GameEvents.toast_message.emit("%s %s" % ["Ramp" if ship.hangar_door == null else "Hangar door", "opening" if open else "closing"])


# How far someone on foot is from the nearest switch: at the ramp, and on a big ship also left and right of the door inside
func ramp_switch_dist(from: Vector3) -> float:
	var at: Vector3 = ship.to_local(from)
	var best: float = at.distance_to(_ramp_home + Vector3.UP)
	for p in _switches:
		best = minf(best, at.distance_to(p) + 2.0)
	return best


# A console with a lit screen on both sides of the hangar door
func _build_switches() -> void:
	var size: Vector3 = ship.ship_spec["hangar_door"]
	var mats: Dictionary = HangarDoor.materials_of(ship._model_root)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (size.x + 0.7), ship.hangar_door.floor_y, size.z - 2.0)
		_switches.append(at + Vector3.UP)
		var sb := StaticBody3D.new()
		sb.name = "HangarSwitch%s" % ("L" if side < 0.0 else "R")
		sb.position = at
		sb.rotation.y = side * -PI * 0.5
		sb.collision_layer = 1 << 0
		sb.collision_mask = 0
		for part: Array in [
			["HullGunmetal", Vector3(0.44, 1.0, 0.28), Vector3(0.0, 0.5, 0.0), 0.0],
			["HullSlate", Vector3(0.62, 0.08, 0.5), Vector3(0.0, 1.04, 0.03), 24.0],
			["GlowScreen", Vector3(0.44, 0.02, 0.26), Vector3(0.0, 1.10, 0.0), 24.0],
			["GlowAmber", Vector3(0.08, 0.05, 0.08), Vector3(0.18, 1.01, 0.18), 24.0],
		]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[1]
			bm.material = mats.get(part[0])
			mi.mesh = bm
			mi.position = part[2]
			mi.rotation_degrees.x = part[3]
			sb.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		(cs.shape as BoxShape3D).size = Vector3(0.6, 1.15, 0.45)
		cs.position.y = 0.575
		sb.add_child(cs)
		ship._model_root.add_child(sb)
		ship._solid_hull_bodies.append(sb)


func _move_door(delta: float) -> void:
	var door: HangarDoor = ship.hangar_door
	var want: float = 0.0 if ramp_open else 1.0
	if door.shut == want:
		return
	if not ramp_open and not ship.remote_driven and _in_the_way():
		ramp_open = true
		GameEvents.toast_message.emit("Something is in the way of the hangar door")
	door.show_at(move_toward(door.shut, want, delta / HangarDoor.MOVE_SEC))


func _in_the_way() -> bool:
	var size: Vector3 = ship.ship_spec["hangar_door"]
	var box := BoxShape3D.new()
	box.size = Vector3(size.x * 1.9, size.y - 1.2, 0.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = ship.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0.0, size.y * 0.5 + 0.2, size.z))
	q.collision_mask = 0b11
	var own: Array[RID] = [ship.get_rid()]
	for b in ship._solid_hull_bodies:
		if is_instance_valid(b):
			own.append(b.get_rid())
	q.exclude = own
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# ---------------------------------------------------------------- lights

func set_lights(on: bool, silent: bool = false) -> void:
	lights_on = on
	if on and _light_nodes.is_empty():
		_build_lights()
	for n in _light_nodes:
		if is_instance_valid(n):
			n.visible = on
	if silent:
		return
	AudioDirector.play_sfx("sfoil_actuate", -10.0, 0.02, 1.8)
	GameEvents.toast_message.emit("Ship lights on" if on else "Ship lights off")


func _build_lights() -> void:
	if ship._model_root == null:
		return
	# Farthest points of the hull: front beside the middle line, left and right wing tip
	var nose := Vector3(0.0, 0.0, INF)
	var tips: Array[Dictionary] = [{"x": INF}, {"x": -INF}]
	var tail_z: float = -INF
	var inv: Transform3D = ship.global_transform.affine_inverse()
	for node in ship._model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or (ship._boarding_ramp != null and ship._boarding_ramp.is_ancestor_of(mi)):
			continue
		var xf: Transform3D = inv * mi.global_transform
		for v in mi.mesh.get_faces():
			var p: Vector3 = xf * v
			if p.z < nose.z and absf(p.x) > 0.25 and absf(p.x) < 3.2:
				nose = p
			tail_z = maxf(tail_z, p.z)
			if p.x < float(tips[0]["x"]):
				tips[0] = {"x": p.x, "mesh": mi, "at": v}
			if p.x > float(tips[1]["x"]):
				tips[1] = {"x": p.x, "mesh": mi, "at": v}
	if nose.z == INF:
		return
	var lamp_x: float = absf(nose.x)
	nose.x = 0.0
	var s: float = clampf((tail_z - nose.z) / 14.0, 0.7, 7.0)

	# The big ships have their own lamp mounts
	var bow := ship._model_root.find_child("ShipLight_BowStarboard", true, false) as Node3D
	if bow != null:
		var at: Vector3 = inv * bow.global_position
		nose = Vector3(0.0, at.y, at.z)
		lamp_x = at.x
		for i in 2:
			var mount := ship._model_root.find_child(["ShipLight_SidePort", "ShipLight_SideStarboard"][i], true, false) as Node3D
			tips[i] = {"mesh": mount, "at": Vector3.ZERO}

	var head := _spot(nose + Vector3(0.0, 0.0, -0.1), Vector3(-5.0, 0.0, 0.0), Color(0.92, 0.96, 1.0), 12.0, 150.0 + 40.0 * s, 26.0)
	for x in [-lamp_x, lamp_x]:
		var lamp := _lamp(Vector3(x, 0.0, 0.0), Color(0.92, 0.96, 1.0), 0.10 * s)
		lamp.layers = 1 << 2  # not in the pilot's view
		head.add_child(lamp)
		head.add_child(_beam(Vector3(x, 0.0, 0.0), 0.10 * s, 9.0 * s))
	_spot(Vector3(0.0, 0.6, (nose.z + tail_z) * 0.5), Vector3(-90.0, 0.0, 0.0), Color(1.0, 0.94, 0.82), 6.0, 45.0 + 12.0 * s, 48.0)
	# Port red, starboard green. They sit on the mesh, so they follow the S-foils.
	for i in 2:
		var col: Color = [Color(1.0, 0.16, 0.12), Color(0.18, 1.0, 0.36)][i]
		var lamp := _lamp(tips[i]["at"], col, 0.09 * s)
		lamp.add_child(_omni(col, 1.6, 4.5 * s))
		(tips[i]["mesh"] as Node3D).add_child(lamp)
		_light_nodes.append(lamp)
	_strobe = _omni(Color.WHITE, 5.0, 9.0 * s)
	_strobe.position = Vector3(0.0, -0.3, tail_z)
	add_child(_strobe)
	_light_nodes.append(_strobe)


func _spot(pos: Vector3, rot_deg: Vector3, col: Color, energy: float, reach: float, angle: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation_degrees = rot_deg
	l.light_color = col
	l.light_energy = energy
	l.spot_range = reach
	l.spot_angle = angle
	l.spot_attenuation = 0.6
	l.shadow_enabled = false
	add_child(l)
	_light_nodes.append(l)
	return l


func _omni(col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	return l


func _lamp(pos: Vector3, col: Color, r: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	sm.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# Faint light cone, only for outside cameras
func _beam(pos: Vector3, r: float, length: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near := Color(0.85, 0.93, 1.0, 0.035)
	var far := Color(0.85, 0.93, 1.0, 0.0)
	for k in 20:
		var d0 := Vector3(cos(TAU * k / 20.0), sin(TAU * k / 20.0), 0.0)
		var d1 := Vector3(cos(TAU * (k + 1) / 20.0), sin(TAU * (k + 1) / 20.0), 0.0)
		var end := Vector3(0.0, 0.0, -length)
		var wide: float = r + length * 0.16
		for c in [[d0 * r, near], [d1 * r, near], [end + d1 * wide, far], [d0 * r, near], [end + d1 * wide, far], [end + d0 * wide, far]]:
			st.set_color(c[1])
			st.add_vertex(c[0])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = pos
	mi.layers = 1 << 2
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ---------------------------------------------------------------- scan and repairs

func scan() -> bool:
	if _scan_wait > 0.0:
		GameEvents.toast_message.emit("Scanner recharging, %d s" % ceili(_scan_wait))
		return false
	_scan_wait = SCAN_WAIT
	scan_left = SCAN_SEC
	AudioDirector.play_sfx("torpedo_lock", -4.0, 0.0, 0.7)
	var found: int = 0
	for n in get_tree().get_nodes_in_group("enemy_starfighters"):
		if (n as Node3D).is_visible_in_tree() and n.get("is_dead") != true and ship.global_position.distance_to((n as Node3D).global_position) < FlightHUD.SCAN_RANGE:
			found += 1
	GameEvents.toast_message.emit("Scan: %s" % ("no hostile ships in range" if found == 0 else "%d hostile ship%s marked" % [found, "" if found == 1 else "s"]))
	return true


# Takes time, and a heavy hit stops it. Without a droid the ship only puts out its fires.
# hero is set when someone patches the landed ship up from outside.
func repair(hero: Node3D = null) -> bool:
	if repairing:
		GameEvents.toast_message.emit("Repairs are running, %d%%" % int(repair_done * 100.0) if has_repair_droid() else "Fire extinguisher is running")
		return false
	if _repair_wait > 0.0 and hero == null:
		GameEvents.toast_message.emit("Next repair in %d s" % ceili(_repair_wait))
		return false
	if ship.hull >= ship.max_hull and ship.damage.is_fine() and ship.get_active_fire_count() == 0 and _crash_plume() == null:
		GameEvents.toast_message.emit("Hull is intact")
		return false
	var socket: Vector3 = ship.ship_spec.get("droid_socket", Vector3.INF)
	var helper: Node3D = _find_droid()
	var portable: bool = socket == Vector3.INF and helper == null and _portable_droid_here()
	if portable:
		helper = (load("res://assets/models/characters/droid_astromech.glb") as PackedScene).instantiate()
	var with_droid: bool = socket != Vector3.INF or helper != null
	if not with_droid and hero == null and ship.get_active_fire_count() == 0 and _crash_plume() == null:
		GameEvents.toast_message.emit("Nothing to repair from in here, get out and patch it up" if ship.is_landed and not ship.damage.can_take_off() else "No droid on board. Repair the ship at a shipyard terminal")
		return false
	repairing = true
	repair_done = 0.0
	_by_hand = hero
	_fire_t = 0.0
	_last_health = ship.hull + ship.shields
	if is_instance_valid(droid):
		droid.free()
	if with_droid:
		droid = RepairDroid.new()
		droid.setup(ship, helper, _damage_pos(), socket)
		if portable:
			droid._source = null
			helper.free()
	AudioDirector.play_sfx("sfoil_actuate", -5.0, 0.0, 1.3)
	GameEvents.toast_message.emit("Repairs started, your droid is on its way" if has_repair_droid() else ("Patching it up, stay close" if hero != null else "Fire extinguisher started"))
	return true


func has_repair_droid() -> bool:
	return is_instance_valid(droid)


# The ship's own droid nearest to the damage, or the hero's companion if the ship has room for it
func _find_droid() -> Node3D:
	if not bool(ship.ship_spec.get("walkable", false)):
		return null
	var best: Node3D = null
	for n in ship.find_children("*Astromech*", "Node3D", true, false):
		if n.get_parent() == ship._cabin_lights and (best == null or (n as Node3D).position.distance_to(_damage_pos()) < best.position.distance_to(_damage_pos())):
			best = n
	if best != null:
		return best
	for n in get_tree().get_nodes_in_group("companion_droids"):
		return n.get("_visual_root")
	return null


# The hero's own portable droid. It needs a hull to stand on: a landed ship, or one with room to carry it.
func _portable_droid_here() -> bool:
	var hero := get_tree().get_first_node_in_group("player") as HeroController
	return hero != null and hero.has_tool("repair_droid") and (ship.is_landed or bool(ship.ship_spec.get("walkable", false)))


func _show_progress() -> void:
	if _by_hand == null or not repairing:
		if is_instance_valid(_progress_lbl):
			_progress_lbl.queue_free()
		_progress_lbl = null
		return
	if _progress_lbl == null:
		_progress_lbl = Label3D.new()
		_progress_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_progress_lbl.no_depth_test = true
		_progress_lbl.fixed_size = true
		_progress_lbl.pixel_size = 0.0011
		_progress_lbl.font_size = 34
		_progress_lbl.outline_size = 10
		_progress_lbl.modulate = Color(1.0, 0.82, 0.45)
		_progress_lbl.position = Vector3(0.0, 3.4, 0.0)
		ship.add_child(_progress_lbl)
	_progress_lbl.text = "Repairs %d%%" % int(repair_done * 100.0)


func _damage_pos() -> Vector3:
	if not ship._active_fires.is_empty():
		return ship._active_fires[0]["local_pos"]
	if ship.last_hit_local != Vector3.INF:
		return ship.last_hit_local
	return Vector3(ship._footprint.x * 0.3, 0.0, ship._footprint.y * 0.35)


func _crash_plume() -> Node:
	return ship.find_child("VehicleFirePlume", true, false)


func _tick_repair(delta: float) -> void:
	var health: float = ship.hull + ship.shields
	var lost: float = _last_health - health
	_last_health = health
	if ship.is_destroyed:
		_end_repair(REPAIR_WAIT)
		return
	if _by_hand != null and (not ship.is_landed or not is_instance_valid(_by_hand) or _by_hand.global_position.distance_to(ship.global_position) > ship._footprint.length() + 8.0):
		_end_repair(0.0)
		GameEvents.toast_message.emit("You went too far away, the repairs stopped")
		return
	if lost > maxf(14.0, ship.max_hull * 0.04):
		_end_repair(REPAIR_STOPPED_WAIT)
		GameEvents.toast_message.emit("Repairs stopped by a heavy hit")
		return
	if has_repair_droid() and not droid.working:
		return  # still on its way
	var with_droid: bool = has_repair_droid()
	var works: bool = with_droid or _by_hand != null
	var how: Array = REPAIR_DROID if with_droid else REPAIR_HAND
	_fire_t += delta
	if _fire_t >= (float(how[2]) if works else EXTINGUISH_SEC):
		_fire_t = 0.0
		if ship.get_active_fire_count() > 0:
			ship.put_out_fire()
		if not works and ship.get_active_fire_count() == 0:
			if _crash_plume() != null:
				_crash_plume().queue_free()
			_end_repair(REPAIR_STOPPED_WAIT)
			GameEvents.toast_message.emit("Fires are out")
	if not works:
		return
	var step: float = minf(delta / float(how[0]), 1.0 - repair_done)
	repair_done += step
	ship.hull = minf(ship.max_hull, ship.hull + step * float(how[1]) * ship.max_hull)
	ship.damage.repair(step * float(how[3]), not with_droid)
	_show_progress()
	_last_health = ship.hull + ship.shields
	if repair_done >= 1.0 and ship.get_active_fire_count() == 0:
		if _crash_plume() != null:
			_crash_plume().queue_free()
		var note: String = "Repairs done, hull at %d%%" % roundi(ship.hull / ship.max_hull * 100.0)
		if ship.damage.temporary and ship.is_landed:
			ship.damage.flight_left = WRECK_HOLDS_DROID if with_droid else WRECK_HOLDS_HAND
			note = "Patched up. It will fly for about %d minutes" % int(ship.damage.flight_left / 60.0)
		if _by_hand != null and not ship.damage.lying:
			ship.rotation = Vector3(0.0, ship.rotation.y, 0.0)
		_end_repair(REPAIR_WAIT)
		GameEvents.toast_message.emit(note)


func _end_repair(wait: float) -> void:
	repairing = false
	_repair_wait = wait
	_by_hand = null
	_show_progress()
	if has_repair_droid():
		droid.go_in()


# ---------------------------------------------------------------- landing assist

func start_landing_assist() -> bool:
	if ship.is_landed or ship.damage.falling:
		return false
	if ship.global_position.y - ship.bottom_offset > ASSIST_MAX_ALT:
		GameEvents.toast_message.emit("Too high for landing assist, fly below %d m" % int(ASSIST_MAX_ALT))
		return false
	landing_assist = true
	ship.gear_down = true
	GameEvents.toast_message.emit("Landing assist on, hands off the stick")
	return true


func _stop_assist(msg: String = "") -> void:
	landing_assist = false
	ship.controls_locked = false
	ship.forward_speed = maxf(0.0, ship.velocity.dot(-ship.global_basis.z))
	if msg != "":
		GameEvents.toast_message.emit(msg)


# Brakes to a hover, then sinks. While the controls are locked the ship's own flight code stands still, its touchdown check does the landing.
func _tick_assist(delta: float) -> void:
	if not ship.pilot_active or ship.is_destroyed or ship.is_landed:
		_stop_assist()
		return
	ship.controls_locked = true
	ship.gear_down = true
	ship.throttle = 0.0
	ship.forward_speed = 0.0
	ship.rotation.x = lerp_angle(ship.rotation.x, 0.0, 1.0 - exp(-2.5 * delta))
	ship.rotation.z = lerp_angle(ship.rotation.z, 0.0, 1.0 - exp(-2.5 * delta))
	var flat := Vector2(ship.velocity.x, ship.velocity.z)
	flat = flat.move_toward(Vector2.ZERO, 60.0 * delta)
	var sink: float = 0.0
	if flat.length() < 12.0:
		sink = -clampf(ground_gap() * 0.7, 3.0, 42.0)
	ship.velocity = Vector3(flat.x, move_toward(ship.velocity.y, sink, 45.0 * delta), flat.y)
	ship.move_and_slide()
	ship._check_touchdown()
	if ship.is_landed:
		_stop_assist()


func ground_gap() -> float:
	var from: Vector3 = ship.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 900.0, 1 << 0, [ship.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return from.y - ship.bottom_offset - (hit["position"] as Vector3).y if not hit.is_empty() else 20.0
