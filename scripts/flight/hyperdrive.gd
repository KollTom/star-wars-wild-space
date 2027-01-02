class_name Hyperdrive
extends Node

# Hyperspace jumps to any place on the galaxy map: set a course, start the drive, wait until it has power, jump.
# To take it out again: delete this file and the _hyperdrive lines in mos_vespera.gd. The galaxy map then jumps to planets by itself as before.

const START_ANGLE := 15.0  # degrees between the nose and the course
const CHARGE_ANGLE := 30.0
const PLANET_WELL: float = 900.0  # metres above a planet's surface where the drive starts to work
const STATION_WELL: float = 350.0
const MIN_JUMP: float = 1500.0
const HOSTILE_DIST: float = 500.0
const COOLDOWN_SEC: float = 45.0
const UNDER_FIRE_SEC: float = 1.5
const ALIGN_SEC: float = 1.5
const PLANET_SNAP: float = 4500.0  # a point this close to a planet or station means that body
const STANDOFF: float = 800.0  # arrive this far from a mission target

var world: Node  # mos_vespera.gd
var course: Dictionary = {}  # {name, pos (in the sector), body (id or "")}
var charging: bool = false
var charge: float = 0.0  # 0..1
var cooldown: float = 0.0
var _hit_t: float = 0.0
var _last_health: float = 0.0
var _panel: PanelContainer
var _title: Label
var _info: Label
var _bar: ProgressBar


func setup(p_world: Node) -> void:
	world = p_world
	world._flight_hud._galaxy_map.hyperdrive = self
	_build_panel(world._flight_hud._root)


# ---------------------------------------------------------------- course

func set_course(to: Dictionary) -> void:
	_stop("")
	course = to
	GameEvents.toast_message.emit("Course set: %s" % str(to["name"]))


static func body_course(id: String) -> Dictionary:
	var spec: Dictionary = UnifiedSpaceSector.SECTOR_BODIES[id]
	return {"name": str(spec["name"]), "pos": spec["sector_pos"], "body": id}


# A free spot on the map, or the planet or station right next to it
static func point_course(pos: Vector3, label: String = "Deep space") -> Dictionary:
	for id in UnifiedSpaceSector.body_ids():
		if pos.distance_to(UnifiedSpaceSector.SECTOR_BODIES[id]["sector_pos"]) < PLANET_SNAP:
			return body_course(str(id))
	return {"name": label, "pos": pos, "body": ""}


func ship() -> SixDofShip:
	return world._controlled_ship if is_instance_valid(world._controlled_ship) else world._active_ship


# Why this place can't be a destination right now, or "". For menus. Whether the drive can start is block_reason().
func course_block_reason(to: Dictionary) -> String:
	if world._player_mode != "pilot" or not world._in_orbit_view:
		return "Only from a ship in space"
	if bool(ship().ship_spec.get("no_hyperdrive", false)):
		return "This ship has no hyperdrive"
	if (str(to["body"]) != "" and str(to["body"]) == body_here()) or ship_sector_pos().distance_to(to["pos"]) < MIN_JUMP:
		return "You are already there"
	return ""


func ship_sector_pos() -> Vector3:
	return world._unified_space.to_sector(ship().global_position)


func ship_heading() -> Vector3:
	return -ship().global_basis.z


# The body whose orbit the ship is in, or ""
func body_here() -> String:
	var id: String = world._unified_space.get_nearest_body_id(ship().global_position)
	return id if not world._in_orbit_view or world._unified_space.get_body_distance(id, ship().global_position) < world.PLANET_ARRIVAL_DIST else ""


# Active missions in space, for the map
func mission_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wp in world._mission_dir.space_waypoints(ship().global_position):
		out.append({"name": str(wp["name"]), "pos": world._unified_space.to_sector(wp["pos"]), "body": "", "target": true})
	return out


# ---------------------------------------------------------------- the drive

func charge_sec() -> float:
	var spec: Dictionary = ship().ship_spec
	return 12.0 if bool(spec.get("capital_class", false)) else (9.0 if bool(spec.get("walkable", false)) else 7.0)


# Why the drive can't run right now, or ""
func block_reason() -> String:
	var s: SixDofShip = ship()
	var pos: Vector3 = s.global_position
	if bool(s.ship_spec.get("no_hyperdrive", false)):
		return "This ship has no hyperdrive"
	if world._mission_dir._flying_prize:
		return "The hacked cruiser's hyperdrive is locked"
	if s.damage.engine_power() < ShipDamage.LIFT_OFF_POWER:
		return "The engines are too damaged to jump"
	if not course.is_empty() and str(course["body"]) == "death_star" and not UnifiedSpaceSector.station_here:
		return "The station is not there any more"
	if s.is_landed or not world._in_orbit_view:
		return "Fly up to orbit first"
	for id in UnifiedSpaceSector.body_ids():
		var spec: Dictionary = UnifiedSpaceSector.SECTOR_BODIES[id]
		var need: float = float(spec["radius"]) + (PLANET_WELL if str(spec["kind"]) == "planet" else STATION_WELL)
		var gap: float = need - world._unified_space.get_body_distance(str(id), pos)
		if gap > 0.0:
			return "Too close to %s, fly %d m further away" % [str(spec["name"]), ceili(gap / 10.0) * 10]
	if not charging:
		var near: float = _nearest_hostile(pos)
		if near < HOSTILE_DIST:
			return "Enemy fighters %d m away, shake them off" % int(near)
	if not course.is_empty() and _course_done():
		return "You are already there"
	if cooldown > 0.0:
		return "Hyperdrive cooling down, %d s" % ceili(cooldown)
	if not course.is_empty():
		var off: float = rad_to_deg(ship_heading().angle_to((course["pos"] as Vector3) - ship_sector_pos()))
		if off > (CHARGE_ANGLE if charging else START_ANGLE):
			return "Turn the ship towards %s, %d° off" % [str(course["name"]), roundi(off)]
	return ""


func _course_done() -> bool:
	if str(course["body"]) != "":
		return body_here() == str(course["body"])
	return ship_sector_pos().distance_to(course["pos"]) < MIN_JUMP


func _nearest_hostile(pos: Vector3) -> float:
	var best: float = INF
	for n in get_tree().get_nodes_in_group("enemy_starfighters"):
		var e := n as Node3D
		if e != null and e.is_visible_in_tree() and e.get("is_dead") != true:
			best = minf(best, pos.distance_to(e.global_position))
	return best


func start() -> void:
	if course.is_empty():
		GameEvents.toast_message.emit("Choose where to jump on the galaxy map")
		world._flight_hud._set_map_open(true)
		return
	var why: String = block_reason()
	if why != "":
		AudioDirector.play_sfx("sfoil_actuate", 2.0, 0.0, 0.35)
		GameEvents.toast_message.emit(why)
		return
	world.prepare_planet(str(course["body"]))
	charging = true
	charge = 0.0
	_hit_t = 0.0
	_last_health = ship().hull + ship().shields
	ship().systems.set_ramp(false)
	ship().systems.ramp_lock = "The ramp stays shut while the hyperdrive runs"
	AudioDirector.play_sfx("sfoil_actuate", -2.0, 0.0, 0.5)


func _stop(why: String) -> void:
	if not charging:
		return
	charging = false
	charge = 0.0
	ship().systems.ramp_lock = ""
	if why != "":
		AudioDirector.play_sfx("sfoil_actuate", -2.0, 0.0, 0.4)
		GameEvents.toast_message.emit("Hyperdrive stopped. " + why)


func _unhandled_input(event: InputEvent) -> void:
	if world._player_mode != "pilot" or world._jumping or get_tree().paused or ship().is_destroyed or not event.is_action_pressed("ship_hyperdrive") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if charging:
		_stop("Jump called off")
	elif not world._flight_hud._map_open:
		start()


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if not charging:
		return
	if world._player_mode != "pilot" or ship().is_destroyed:
		_stop("Nobody is flying the ship")
		return
	var s: SixDofShip = ship()
	var why: String = block_reason()
	if why != "":
		_stop(why)
		return
	var health: float = s.hull + s.shields
	if health < _last_health - 0.5:
		_hit_t = UNDER_FIRE_SEC
	_last_health = health
	_hit_t = maxf(0.0, _hit_t - delta)
	if _hit_t > 0.0:
		return
	var before: int = int(charge * 8.0)
	charge = minf(1.0, charge + delta / charge_sec())
	if int(charge * 8.0) > before:
		AudioDirector.play_sfx("torpedo_lock", -8.0, 0.0, 0.5 + charge)
	s._cam_shake = maxf(s._cam_shake, charge * 0.25)
	if (1.0 - charge) * charge_sec() < ALIGN_SEC:
		_turn_to_course(s, delta)
	if charge >= 1.0:
		_jump(s)


func _turn_to_course(s: SixDofShip, delta: float) -> void:
	var dir: Vector3 = ((course["pos"] as Vector3) - ship_sector_pos()).normalized()
	var want := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	s.global_basis = s.global_basis.orthonormalized().slerp(want, 1.0 - exp(-3.5 * delta))


func _jump(s: SixDofShip) -> void:
	charging = false
	charge = 0.0
	cooldown = COOLDOWN_SEC
	s.systems.ramp_lock = ""
	var to: Dictionary = course
	course = {}
	if str(to["body"]) != "":
		world._on_hyperspace_jump(str(to["body"]))
		return
	var pos: Vector3 = to["pos"]
	if bool(to.get("target", false)):
		pos -= (pos - ship_sector_pos()).normalized() * STANDOFF
	world._on_hyperspace_jump("", {"name": str(to["name"]), "pos": pos})


# ---------------------------------------------------------------- on the flight HUD

func waypoints(from: Vector3) -> Array[Dictionary]:
	if course.is_empty() or str(course["body"]) != "":
		return []  # planets have their own marker
	var pos: Vector3 = world._unified_space.from_sector(course["pos"])
	return [{"id": "course", "name": "Course: " + str(course["name"]), "pos": pos, "dist": from.distance_to(pos), "color": FlightHUD.COL_CYAN}]


func _build_panel(parent: Control) -> void:
	_panel = PanelContainer.new()
	_panel.name = "HyperdrivePanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", FrontierTheme.panel_style(false, 12, 8, Color(0.04, 0.06, 0.08, 0.80)))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -168.0
	_panel.offset_top = -168.0
	_panel.visible = false
	parent.add_child(_panel)
	parent.move_child(_panel, world._flight_hud._galaxy_map.get_index())  # under the map and the pause menu
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 14)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(300.0, 7.0)
	FrontierTheme.apply_bar(_bar, FlightHUD.COL_CYAN)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 12)
	for c in [_title, _bar, _info]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if c is Label:
			c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(c)


func _process(_delta: float) -> void:
	_panel.visible = world._player_mode == "pilot" and not course.is_empty() and not world._jumping
	if not _panel.visible:
		return
	var key: String = InputPromptHelper.key_label(&"ship_hyperdrive", "N")
	_bar.visible = charging
	_bar.value = charge
	var why: String = "" if charging else block_reason()
	if charging:
		_title.text = "Hyperdrive powering up · %d%%" % int(charge * 100.0)
		_info.text = "Under fire, power-up on hold" if _hit_t > 0.0 else "To %s · %s Call off" % [str(course["name"]), key]
	else:
		_title.text = "Course: %s" % str(course["name"])
		_info.text = why if why != "" else "%s Start hyperdrive" % key
	var bad: bool = why != "" or _hit_t > 0.0
	_title.add_theme_color_override("font_color", FlightHUD.COL_INK)
	_info.add_theme_color_override("font_color", Color(1.0, 0.55, 0.42) if bad else FlightHUD.COL_CYAN)
