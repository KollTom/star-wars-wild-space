extends CanvasLayer

# Autoload: TouchControls
# Everything that turns fingers into the game's normal actions. Only exists while GameSettings.touch is true,
# on a computer it removes itself at once.
#   Playing:  left thumb = stick (pushed past the ring = sprint), right thumb = look around, plus buttons.
#   In menus: one finger is the mouse, two fingers zoom (mouse wheel), a long press is a right-click.

const ACTION_LABELS: Dictionary = {
	&"move_forward": "Stick up", &"move_back": "Stick down", &"move_left": "Stick left", &"move_right": "Stick right",
	&"jump": "Jump", &"sprint": "Stick to the edge", &"crouch": "Crouch", &"slide": "Slide", &"grapple": "Hook",
	&"camera_toggle": "Camera", &"attack_primary": "Fire", &"block_deflect": "Aim", &"weapon_saber": "Weapons",
	&"weapon_blaster": "Weapons", &"weapon_unarmed": "Weapons", &"weapon_swap": "Weapons", &"weapon_wheel": "Weapons",
	&"saber_ignite": "Blade", &"force_push": "Force", &"force_telekinesis": "Hold Force", &"droid_command": "Droid",
	&"throw_grenade": "Grenade", &"helmet_wheel": "Helmet", &"interact": "Use", &"lean_left": "Lean L",
	&"lean_right": "Lean R", &"pause_menu": "Menu", &"voice_ptt": "Talk", &"gadget_pulse": "Scanner",
	&"gadget_cloak": "Cloak", &"character_sheet": "Hero", &"inventory": "Bag", &"saber_throw": "Throw",
	&"galaxy_map": "Map", &"power_wep": "Guns", &"power_eng": "Engines", &"power_shd": "Shields",
	&"power_bal": "Balanced", &"ship_lights": "Lights", &"ship_ramp": "Ramp", &"ship_scan": "Scan",
	&"ship_repair": "Repair", &"ship_land": "Land", &"ship_hyperdrive": "Jump drive", &"animal_whistle": "Whistle",
}
# The same key does something else while flying or riding
const SHIP_LABELS: Dictionary = {
	&"jump": "Up", &"crouch": "Down", &"grapple": "Gear", &"force_push": "Exit", &"block_deflect": "Torpedo",
	&"gadget_pulse": "S-foils", &"gadget_cloak": "Drift", &"sprint": "Boost",
}
const RIDE_LABELS: Dictionary = {&"force_push": "Exit", &"jump": "Hop"}
const TURRET_LABELS: Dictionary = {&"force_push": "Exit", &"block_deflect": "Zoom"}

const STICK_R := 92.0
# Places of the buttons under the right thumb, from the lower right corner
const SLOT_FIRE := Vector2(-165, -165)
const SLOT_UP := Vector2(-62, -292)
const SLOT_LOW := Vector2(-56, -58)
const SLOT_AIM := Vector2(-310, -92)
const SLOT_USE := Vector2(-196, -330)
const SLOT_EXTRA := Vector2(-312, -222)
const SLOT_HOOK := Vector2(-418, -152)
const LOOK_SPEED := 1.7  # mouse pixels per pixel of finger movement
const TAP_MS := 220
const LONG_PRESS_MS := 550
const COL_RING := Color(0.92, 0.76, 0.44, 0.62)
const COL_FILL := Color(0.055, 0.075, 0.110, 0.42)
const COL_INK := Color(0.94, 0.91, 0.85, 0.92)

var mode: String = ""  # "foot", "vehicle", "pilot", "turret", or "" outside the game world
var _ui: Control
var _fingers: Dictionary = {}  # finger index -> {"role", "start", "pos", "time", "btn"}
var _buttons: Array[Dictionary] = []  # what is on the screen right now
var _held: Dictionary = {}  # action -> true while pressed by a button
var _sticky: Dictionary = {}  # action -> true while a tap keeps it on
var _stick := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _tray_open: bool = false
var _hook_t: float = 0.0
var _hook_ok: bool = false  # the hook would reach something above
var _rolled: bool = false
var _was_playing: bool = false
var _wheel: StringName = &""  # the weapon or helmet wheel that is open
var _mouse_finger: int = -1
var _pinch_gap: float = 0.0
var _last_tap_ms: int = -1000
var _last_tap_at := Vector2.ZERO
var _fps_t: float = 0.0
var _slow: int = 0
var _font: Font


func _ready() -> void:
	if not GameSettings.touch:
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	layer = 90
	_font = ThemeDB.fallback_font
	Input.emulate_mouse_from_touch = false  # done here instead: while playing, a finger must not fire the gun
	get_tree().quit_on_go_back = false
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_controls)
	add_child(_ui)
	get_tree().node_added.connect(_on_node_added)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android's back gesture
		_tap(&"pause_menu")
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_let_go()
		_fingers.clear()
		_mouse_finger = -1


func label_of(action: StringName) -> String:
	var here: Dictionary = {"pilot": SHIP_LABELS, "vehicle": RIDE_LABELS, "turret": TURRET_LABELS}.get(mode, {})
	return here.get(action, ACTION_LABELS.get(action, str(action).capitalize()))


# Lists scroll when a finger drags over their buttons, only if the buttons let the drag through
func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		n.ready.connect(func() -> void:
			var p: Node = n.get_parent()
			while p is Control:
				if p is ScrollContainer:
					(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
					return
				p = p.get_parent(), CONNECT_ONE_SHOT)


# ---------------------------------------------------------------- state

func _world() -> Node:
	var sc: Node = get_tree().current_scene
	return sc if sc != null and sc.get("_player_mode") != null else null


# The maps fill the whole screen and have their own Close button
func _map_open(w: Node) -> bool:
	return (w._surface_map != null and w._surface_map.visible) or (w._flight_hud != null and w._flight_hud._map_open)


func _cutscene() -> bool:
	var w: Node = _world()
	var cut: Variant = w.get("_intro_cutscene") if w != null else null
	return is_instance_valid(cut) and cut.is_playing()


func _process(delta: float) -> void:
	var w: Node = _world()
	mode = str(w.get("_player_mode")) if w != null else ""
	var playing: bool = mode != "" and GameSettings.mouse_captured() and not get_tree().paused and not _cutscene()
	if playing != _was_playing:
		_was_playing = playing
		_let_go()
		for f: Dictionary in _fingers.values():
			f["role"] = "wheel" if _wheel != &"" and f.get("btn", {}).get("action", &"") == _wheel else "none"
		if playing:
			_wheel = &""
	_buttons = _layout(w, playing)
	for a: StringName in _sticky.keys():  # its button is gone, for example Aim after putting the gun away
		if a != &"voice_ptt" and not _buttons.any(func(b: Dictionary) -> bool: return b["action"] == a):
			_sticky.erase(a)
			_send(a, false)
	for f: Dictionary in _fingers.values():
		if f["role"] == "btn" and f["btn"]["kind"] == "force" and Time.get_ticks_msec() - int(f["time"]) > TAP_MS:
			_send(&"force_telekinesis", true)
	if not playing and _mouse_finger != -1 and _fingers.has(_mouse_finger):
		_check_long_press(_fingers[_mouse_finger])
	if playing:
		_hook_t -= delta
		if _hook_t <= 0.0:
			_hook_t = 0.25
			_hook_ok = mode == "foot" and _hook_reaches(w.get("_hero"))
		_apply_stick()
		_watch_speed(delta)
	_ui.queue_redraw()


# A wall or roof edge above the head, near enough for try_grapple()
# (This autoload must not name HeroController or other world classes: the server program has it too, but not their models)
func _hook_reaches(hero: CharacterBody3D) -> bool:
	var cam: Camera3D = hero.get_active_camera()
	if cam == null or hero._grapple_cooldown > 0.0 or -cam.global_basis.z.y < 0.05:
		return false
	var reach: float = hero.GRAPPLE_RANGE + hero._custom_grapple_reach_bonus
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * reach, (1 << 0) | (1 << 6), [hero.get_rid()])
	var hit: Dictionary = hero.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["position"].y > hero.global_position.y + 3.0


# Lowers the sharpness of the 3D picture step by step while the phone is too slow
func _watch_speed(delta: float) -> void:
	_fps_t += delta
	if _fps_t < 2.0:
		return
	_fps_t = 0.0
	_slow = _slow + 1 if Engine.get_frames_per_second() < 28.0 else 0
	var vp: Viewport = get_viewport()
	var floor_scale: float = clampf(400.0 / DisplayServer.window_get_size().y, 0.25, 0.85)
	if _slow >= 2 and vp.scaling_3d_scale > floor_scale:
		vp.scaling_3d_scale = maxf(floor_scale, vp.scaling_3d_scale * 0.85)
		_slow = 0


func _send(action: StringName, pressed: bool) -> void:
	if pressed == _held.has(action):
		return
	if pressed:
		_held[action] = true
	else:
		_held.erase(action)
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = float(pressed)
	Input.parse_input_event(ev)


func _tap(action: StringName) -> void:
	_send(action, true)
	_send(action, false)


func _let_go() -> void:
	for a: StringName in _held.keys():
		if a != _wheel:
			_send(a, false)
	_sticky.clear()
	_tray_open = false
	_stick = Vector2.ZERO
	_apply_stick()


func _apply_stick() -> void:
	var v: Vector2 = _stick
	if mode in ["pilot", "turret"]:  # the ship is steered by looking, the stick is only gas and brake
		var side: bool = mode == "pilot" and absf(v.x) > 0.85 and absf(v.y) < 0.5
		if side and not _rolled:  # A or D twice is a barrel roll
			for n in 2:
				_tap(&"move_left" if v.x < 0.0 else &"move_right")
		_rolled = side or (_rolled and absf(v.x) > 0.5)
		v = Vector2(0.0, signf(v.y) if absf(v.y) > 0.35 else 0.0)
	for pair: Array in [[&"move_left", -v.x], [&"move_right", v.x], [&"move_forward", -v.y], [&"move_back", v.y]]:
		if pair[1] > 0.12:
			Input.action_press(pair[0], minf(1.0, pair[1]))
		elif Input.is_action_pressed(pair[0]):
			Input.action_release(pair[0])
	_send(&"sprint", (_stick.length() > 1.25 and _stick.y < 0.3) or _sticky.has(&"sprint"))


# ---------------------------------------------------------------- what is on the screen

# kind: hold (pressed while touched), sticky (a tap keeps it on), tap, wheel (opens a wheel),
#       force (tap to push, hold to lift), zoom (mouse wheel), tray, skip, back
func _layout(w: Node, playing: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sz: Vector2 = _ui.size
	var inset: Vector4 = _safe_inset()
	if not playing:
		if _cutscene():
			_add(out, Vector2(sz.x - 90.0 - inset.z, 62.0), 46.0, "skip", &"", "Skip")
		elif mode != "" and _wheel == &"" and not _map_open(w):
			_add(out, Vector2(44.0 + inset.x, 44.0), 32.0, "back", &"pause_menu", "Back")
		return out
	var br := Vector2(sz.x - inset.z, sz.y)
	var mid: float = sz.x * 0.5 - (180.0 if mode in ["pilot", "turret"] else 0.0)  # the ship's radar is in the middle
	var top: Array = [["tap", &"pause_menu", ""], ["tap", &"galaxy_map", ""], ["tray", &"", "More"]]
	if mode in ["foot", "vehicle"]:
		top = [["tap", &"pause_menu", ""], ["tap", &"galaxy_map", ""], ["tap", &"inventory", ""], ["wheel", &"weapon_wheel", ""], ["tray", &"", "More"]]
	for i in top.size():
		_add(out, Vector2(mid + (i - (top.size() - 1) * 0.5) * 70.0, 36.0), 29.0, top[i][0], top[i][1], top[i][2])
	var hero: Node = w.get("_hero")
	var station: Variant = (load("res://scripts/missions/death_star.gd") as GDScript).get("now")
	match mode:
		"foot" when is_instance_valid(station) and station.at_helm:  # the stick steers the station
			_add(out, br + SLOT_USE, 46.0, "tap", &"interact", "Get up")
		"foot": _layout_foot(out, br, inset, hero, w)
		"vehicle":
			var animal: bool = is_instance_of(w._active_speeder, load("res://scripts/creatures/ride_animal.gd"))
			if animal and w._active_speeder.has_weapon:
				_add(out, br + SLOT_EXTRA, 42.0, "tap", &"slide", "Spit")
			if int(hero.weapon_mode) != 2 or (w._active_speeder.has_weapon and not animal):
				_add(out, br + SLOT_FIRE, 62.0, "hold", &"attack_primary")
			if int(hero.weapon_mode) < 2:
				_add(out, br + SLOT_AIM, 43.0, "sticky", &"block_deflect", "Block" if int(hero.weapon_mode) == 0 else "Aim")
			_add(out, br + SLOT_UP, 46.0, "hold", &"jump")
			_add(out, br + SLOT_USE, 42.0, "tap", &"force_push")
		"pilot":
			var ship: CharacterBody3D = w.get("_controlled_ship")
			if not is_instance_valid(ship):
				return out
			_add(out, br + SLOT_UP, 46.0, "hold", &"jump")
			# In a fast fighter there is nowhere to get out. Slow ones can dock, big ones have a deck to walk on
			if ship.is_landed or ship.velocity.length() < 18.0 or ship.ship_spec.get("walkable", false) or ship.ship_spec.get("capital_class", false):
				_add(out, br + SLOT_EXTRA, 40.0, "tap", &"force_push")
			if not ship.is_landed:
				_add(out, br + SLOT_FIRE, 62.0, "hold", &"attack_primary")
				_add(out, br + SLOT_AIM, 43.0, "tap", &"block_deflect")
				_add(out, br + SLOT_LOW, 42.0, "hold", &"crouch")
				if ship.systems.landing_assist or (ship.global_position.y < 400.0 and ship.systems.ground_gap() < 150.0):
					_add(out, br + SLOT_USE, 42.0, "tap", &"ship_land")
		"turret":
			_add(out, br + SLOT_FIRE, 62.0, "hold", &"attack_primary")
			_add(out, br + SLOT_AIM, 43.0, "sticky", &"block_deflect")
			_add(out, br + SLOT_USE, 42.0, "tap", &"force_push")
			_add_zoom(out, br)
	if _tray_open:
		_layout_tray(out, sz, hero, w)
	return out


# Only what can be used right now. Everything else is in the tray.
func _layout_foot(out: Array[Dictionary], br: Vector2, inset: Vector4, hero: Node, w: Node) -> void:
	var saber: bool = int(hero.weapon_mode) == 0
	_add(out, br + SLOT_FIRE, 62.0, "hold", &"attack_primary", "Hit" if int(hero.weapon_mode) in [0, 2] else "")
	_add(out, br + SLOT_UP, 46.0, "hold", &"jump")
	if _held.has(&"sprint"):
		_add(out, br + SLOT_LOW, 38.0, "tap", &"slide")
	else:
		_add(out, br + SLOT_LOW, 38.0, "sticky", &"crouch")
	if int(hero.weapon_mode) < 2:  # empty hands and grenades can't aim
		_add(out, br + SLOT_AIM, 43.0, "sticky", &"block_deflect", "Block" if saber else "Aim")
	if w._hud._interact_banner.visible or w._hud._revive_box.visible:  # something to use, talk to or revive is near
		_add(out, br + SLOT_USE, 46.0, "hold", &"interact")
	if hero.has_force_access() and (hero.stats == null or hero.stats.force_rank >= 1 or GameSettings.is_dev_unlock_active()):
		_add(out, br + SLOT_EXTRA, 40.0, "force", &"force_push")
	if hero.is_grappling or _hook_ok:
		_add(out, br + SLOT_HOOK, 36.0, "tap", &"grapple")
	if hero.can_lean():
		_add(out, Vector2(316.0 + inset.x, br.y - 62.0), 34.0, "hold", &"lean_left")
		_add(out, Vector2(396.0 + inset.x, br.y - 62.0), 34.0, "hold", &"lean_right")
	if hero.is_scoping() or hero._tk_active:
		_add_zoom(out, br)


func _add_zoom(out: Array[Dictionary], br: Vector2) -> void:
	_add(out, br + Vector2(-52, -455), 30.0, "zoom", &"zoom_in", "+")
	_add(out, br + Vector2(-52, -385), 30.0, "zoom", &"zoom_out", "–")


# The rarely used actions, as a block in the middle
func _layout_tray(out: Array[Dictionary], sz: Vector2, hero: Node, w: Node) -> void:
	var acts: Array[StringName] = [&"character_sheet", &"camera_toggle"]
	match mode:
		"foot":
			acts.append_array([&"throw_grenade", &"interact", &"grapple", &"helmet_wheel", &"animal_whistle"])
			if int(hero.weapon_mode) == 0:
				acts.append_array([&"saber_ignite", &"saber_throw"])
			if hero.equipped_gadgets.has("sensor_pulse"):
				acts.append(&"gadget_pulse")
			if hero.equipped_gadgets.has("cloak"):
				acts.append(&"gadget_cloak")
		"vehicle":
			acts.append(&"throw_grenade")
		"pilot":
			var ship: CharacterBody3D = w.get("_controlled_ship")
			acts = [&"camera_toggle", &"grapple", &"ship_hyperdrive", &"ship_scan", &"ship_repair", &"ship_lights", &"ship_ramp", &"gadget_cloak",
				&"power_wep", &"power_eng", &"power_shd", &"power_bal", &"force_push"]
			if is_instance_valid(ship) and bool(ship.ship_spec.get("has_sfoils", false)):
				acts.append(&"gadget_pulse")
		"turret":
			acts = []
	if HolonetNet.is_online_coop():
		acts.append(&"voice_ptt")
	acts = acts.filter(func(a: StringName) -> bool: return not out.any(func(b: Dictionary) -> bool: return b["action"] == a))
	var cols: int = 4
	for i in acts.size():
		var at := Vector2(sz.x * 0.5 + (i % cols - 1.5) * 92.0, 150.0 + floorf(i / float(cols)) * 92.0)
		var kind: String = "wheel" if acts[i] == &"helmet_wheel" else ("sticky" if acts[i] == &"voice_ptt" else "tap")
		_add(out, at, 38.0, kind, acts[i])
		out[-1]["tray"] = true
	if mode == "pilot":
		_add_zoom(out, Vector2(sz.x - _safe_inset().z, sz.y))


func _add(out: Array[Dictionary], at: Vector2, r: float, kind: String, action: StringName, text: String = "") -> void:
	out.append({"at": at, "r": r, "kind": kind, "action": action, "text": text if text != "" else label_of(action)})


# Left, top, right, bottom space for camera holes and round corners
func _safe_inset() -> Vector4:
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if not OS.has_feature("mobile") or safe.size.x <= 0.0 or win.x <= 0.0:
		return Vector4.ZERO
	var k: float = _ui.size.x / win.x
	return Vector4(maxf(0.0, safe.position.x), maxf(0.0, safe.position.y), maxf(0.0, win.x - safe.end.x), maxf(0.0, win.y - safe.end.y)) * k


# ---------------------------------------------------------------- fingers

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_finger_down(t.index, t.position)
		elif _fingers.has(t.index):
			_finger_up(t.index, t.position)
			_fingers.erase(t.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _fingers.has(d.index):
			_finger_move(d.index, d.position)
		get_viewport().set_input_as_handled()


func _button_at(p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = INF
	for b in _buttons:
		var d: float = p.distance_to(b["at"]) - float(b["r"])
		if d < 12.0 and d < best_d:
			best_d = d
			best = b
	return best


func _finger_down(i: int, p: Vector2) -> void:
	var f: Dictionary = {"role": "none", "start": p, "pos": p, "time": Time.get_ticks_msec(), "btn": {}}
	_fingers[i] = f
	var b: Dictionary = _button_at(p)
	if not b.is_empty():
		f["role"] = "btn"
		f["btn"] = b
		_button_down(b)
	elif _was_playing:
		if _tray_open:
			_tray_open = false
		if p.x < _ui.size.x * 0.42 and p.y > _ui.size.y * 0.35 and not _fingers.values().any(func(o: Dictionary) -> bool: return o["role"] == "stick"):
			f["role"] = "stick"
			_stick_at = p
		else:
			f["role"] = "look"
	elif _mouse_finger == -1:
		f["role"] = "mouse"
		_mouse_finger = i
		_mouse_motion(p, Vector2.ZERO, 0)
		if _wheel == &"":
			var now: int = Time.get_ticks_msec()
			var twice: bool = now - _last_tap_ms < 350 and p.distance_to(_last_tap_at) < 40.0
			_last_tap_ms = -1000 if twice else now
			_last_tap_at = p
			_mouse_button(p, MOUSE_BUTTON_LEFT, true, twice)
	else:
		# A second finger: stop dragging and zoom
		f["role"] = "pinch"
		_pinch_gap = p.distance_to(_fingers[_mouse_finger]["pos"])
		_mouse_button(_fingers[_mouse_finger]["pos"], MOUSE_BUTTON_LEFT, false)
		_fingers[_mouse_finger]["role"] = "pinch"


func _finger_move(i: int, p: Vector2) -> void:
	var f: Dictionary = _fingers[i]
	var rel: Vector2 = p - f["pos"]
	f["pos"] = p
	match f["role"]:
		"stick":
			_stick = (p - _stick_at) / STICK_R
			if _stick.length() > 1.6:  # the stick follows a thumb that wanders off
				_stick_at = p - _stick.normalized() * STICK_R * 1.6
				_stick = _stick.normalized() * 1.6
		"look": _look(rel)
		"btn":
			if f["btn"]["kind"] in ["hold", "sticky", "force"]:
				_look(rel)  # aim while the same thumb fires
		"mouse": _mouse_motion(p, rel, MOUSE_BUTTON_MASK_LEFT if _wheel == &"" else 0)
		"wheel": _mouse_motion(p, rel, 0)
		"pinch":
			var ends: Array = _fingers.values().filter(func(o: Dictionary) -> bool: return o["role"] == "pinch")
			if ends.size() < 2:
				return
			var gap: float = (ends[0]["pos"] as Vector2).distance_to(ends[1]["pos"])
			if absf(gap - _pinch_gap) > 34.0:
				var dir: MouseButton = MOUSE_BUTTON_WHEEL_UP if gap > _pinch_gap else MOUSE_BUTTON_WHEEL_DOWN
				_pinch_gap = gap
				var at: Vector2 = ((ends[0]["pos"] as Vector2) + ends[1]["pos"]) * 0.5
				_mouse_button(at, dir, true)
				_mouse_button(at, dir, false)


func _finger_up(i: int, p: Vector2) -> void:
	var f: Dictionary = _fingers[i]
	match f["role"]:
		"stick":
			_stick = Vector2.ZERO
			_apply_stick()
		"btn": _button_up(f["btn"], Time.get_ticks_msec() - int(f["time"]))
		"mouse":
			if _wheel != &"":
				_close_wheel()
			else:
				_mouse_button(p, MOUSE_BUTTON_LEFT, false)
		"wheel":
			if p.distance_to(f["start"]) > 70.0:  # slid onto a slice and let go; a plain tap leaves the wheel open
				_close_wheel()
	if i == _mouse_finger:
		_mouse_finger = -1


func _close_wheel() -> void:
	var a: StringName = _wheel
	_wheel = &""
	Input.flush_buffered_events()  # the wheel has to know where the finger is before it closes
	_send(a, false)


func _button_down(b: Dictionary) -> void:
	var a: StringName = b["action"]
	match b["kind"]:
		"hold": _send(a, true)
		"sticky":
			if _sticky.has(a):
				_sticky.erase(a)
				_send(a, false)
				b["turned_off"] = true
			else:
				_sticky[a] = true
				_send(a, true)
		"tap", "back":
			_tap(a)
			if b.has("tray"):
				_tray_open = false
		"wheel":
			_wheel = a
			_send(a, true)
		"zoom":
			var dir: MouseButton = MOUSE_BUTTON_WHEEL_UP if a == &"zoom_in" else MOUSE_BUTTON_WHEEL_DOWN
			_mouse_button(_ui.size * 0.5, dir, true)
			_mouse_button(_ui.size * 0.5, dir, false)
		"tray": _tray_open = not _tray_open
		"skip": get_tree().current_scene.get("_intro_cutscene").skip()
	if not b["kind"] in ["hold", "sticky"]:
		b["flash"] = true


func _button_up(b: Dictionary, held_ms: int) -> void:
	var a: StringName = b["action"]
	if b["kind"] == "force":
		if _held.has(&"force_telekinesis"):
			_send(&"force_telekinesis", false)
		elif held_ms <= TAP_MS:
			_tap(a)
	elif b["kind"] == "hold" or (b["kind"] == "sticky" and held_ms > TAP_MS and not b.has("turned_off")):
		_sticky.erase(a)
		_send(a, false)


func _look(rel: Vector2) -> void:
	var c: Vector2 = _ui.size * 0.5
	_mouse_motion(c, rel * LOOK_SPEED, 0)


# ---------------------------------------------------------------- the finger as a mouse

func _mouse_motion(p: Vector2, rel: Vector2, mask: int) -> void:
	var xf: Transform2D = get_viewport().get_final_transform()
	var ev := InputEventMouseMotion.new()
	ev.position = xf * p
	ev.global_position = ev.position
	ev.relative = xf.basis_xform(rel)
	ev.screen_relative = rel  # in picture units, so that every phone turns equally fast
	ev.button_mask = mask
	Input.parse_input_event(ev)


func _mouse_button(p: Vector2, button: MouseButton, pressed: bool, twice: bool = false) -> void:
	var ev := InputEventMouseButton.new()
	ev.position = get_viewport().get_final_transform() * p
	ev.global_position = ev.position
	ev.button_index = button
	ev.pressed = pressed
	ev.double_click = twice
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	Input.parse_input_event(ev)


func _check_long_press(f: Dictionary) -> void:
	if f["role"] != "mouse" or _wheel != &"" or Time.get_ticks_msec() - int(f["time"]) < LONG_PRESS_MS or (f["pos"] as Vector2).distance_to(f["start"]) > 14.0:
		return
	var at: Control = get_viewport().gui_get_hovered_control()
	if at is BaseButton or at is Range or at is LineEdit:
		return
	f["role"] = "none"
	_mouse_button(f["pos"], MOUSE_BUTTON_LEFT, false)
	_mouse_button(f["pos"], MOUSE_BUTTON_RIGHT, true)
	_mouse_button(f["pos"], MOUSE_BUTTON_RIGHT, false)


# ---------------------------------------------------------------- drawing

func _draw_controls() -> void:
	if _was_playing and mode != "turret":
		var on: bool = _fingers.values().any(func(o: Dictionary) -> bool: return o["role"] == "stick")
		var at: Vector2 = _stick_at if on else Vector2(165.0 + _safe_inset().x, _ui.size.y - 165.0)
		_ui.draw_circle(at, STICK_R, Color(COL_FILL, 0.30))
		_ui.draw_arc(at, STICK_R, 0.0, TAU, 64, COL_RING if on else Color(COL_RING, 0.38), 2.5, true)
		if on and Input.is_action_pressed("sprint"):
			_ui.draw_arc(at, STICK_R * 1.25, 0.0, TAU, 64, Color(1.0, 0.86, 0.5, 0.8), 3.0, true)
		_ui.draw_circle(at + _stick.limit_length(1.25) * STICK_R, 38.0, Color(0.92, 0.76, 0.44, 0.55 if on else 0.28))
	for b in _buttons:
		_draw_button(b)


func _draw_button(b: Dictionary) -> void:
	var at: Vector2 = b["at"]
	var r: float = b["r"]
	var a: StringName = b["action"]
	var on: bool = _held.has(a) or _sticky.has(a) or (b["kind"] == "tray" and _tray_open)
	_ui.draw_circle(at, r, Color(0.92, 0.76, 0.44, 0.45) if on else (Color(COL_FILL, 0.82) if b.has("tray") else COL_FILL))
	_ui.draw_arc(at, r, 0.0, TAU, 48, Color(1.0, 0.88, 0.58, 0.95) if on else COL_RING, 2.2, true)
	var small: bool = r < 50.0
	var icon_r: float = r * (0.36 if small else 0.42)
	if _draw_icon(a if a != &"" else StringName(b["kind"]), at - Vector2(0.0, r * 0.18), icon_r):
		_text(b["text"], at + Vector2(0.0, r * 0.58), 12 if small else 15, r * 1.75)
	else:
		_text(b["text"], at + Vector2(0.0, 5.0), 26 if b["text"].length() == 1 else 13, r * 1.85)


func _text(s: String, at: Vector2, fs: int, room: float) -> void:
	while fs > 8 and _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	var p := at - Vector2(_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.5, 0.0)
	_ui.draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0.0, 0.0, 0.0, 0.55))
	_ui.draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, COL_INK)


func _line(at: Vector2, k: float, pts: Array) -> void:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(at + p * k)
	_ui.draw_polyline(out, COL_INK, 2.4, true)


# k is half the size of the icon. Returns false when there is none, then the name stands alone.
func _draw_icon(id: StringName, at: Vector2, k: float) -> bool:
	var v := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	match id:
		&"attack_primary":
			_ui.draw_arc(at, k * 0.72, 0.0, TAU, 32, COL_INK, 2.6, true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_line(at, k, [d * 0.42, d * 1.05])
		&"block_deflect":
			if mode == "foot" and int(_world().get("_hero").weapon_mode) == 0:
				_line(at, k, [v.call(-0.8, -0.8), v.call(0.8, -0.8), v.call(0.72, 0.2), v.call(0, 0.95), v.call(-0.72, 0.2), v.call(-0.8, -0.8)])
			else:
				_ui.draw_arc(at, k * 0.85, 0.0, TAU, 32, COL_INK, 2.4, true)
				_ui.draw_circle(at, k * 0.18, COL_INK)
		&"jump":
			_line(at, k, [v.call(-0.8, 0.1), v.call(0, -0.75), v.call(0.8, 0.1)])
			_line(at, k, [v.call(-0.8, 0.75), v.call(0, -0.1), v.call(0.8, 0.75)])
		&"crouch":
			_line(at, k, [v.call(-0.8, -0.6), v.call(0, 0.25), v.call(0.8, -0.6)])
			_line(at, k, [v.call(-0.8, 0.75), v.call(0.8, 0.75)])
		&"interact":
			_line(at, k, [v.call(-0.55, 0.9), v.call(-0.8, 0.1), v.call(-0.35, 0.25), v.call(-0.35, -0.8), v.call(-0.02, -0.8), v.call(-0.02, -0.1), v.call(0.7, 0.05), v.call(0.6, 0.9)])
		&"weapon_wheel", &"helmet_wheel":
			_ui.draw_arc(at, k * 0.9, 0.0, TAU, 32, COL_INK, 2.2, true)
			_ui.draw_arc(at, k * 0.32, 0.0, TAU, 20, COL_INK, 2.2, true)
			for n in 5:
				var d := Vector2.UP.rotated(TAU * (n + 0.5) / 5.0)
				_line(at, k, [d * 0.32, d * 0.9])
		&"slide", &"sprint":
			for x in [-0.7, 0.0]:
				_line(at, k, [v.call(x, -0.7), v.call(x + 0.7, 0), v.call(x, 0.7)])
		&"grapple":
			if mode == "pilot":
				_line(at, k, [v.call(0, -0.8), v.call(0, 0.3)])
				_ui.draw_arc(at + Vector2(0, k * 0.55), k * 0.34, 0.0, TAU, 20, COL_INK, 2.4, true)
			else:
				_line(at, k, [v.call(-0.9, 0.9), v.call(0.4, -0.4)])
				_line(at, k, [v.call(-0.15, -0.75), v.call(0.8, -0.8), v.call(0.75, 0.15)])
		&"force_push":
			if mode == "foot":
				for n in 3:
					_ui.draw_arc(at - Vector2(k * 0.7, 0), k * (0.5 + n * 0.5), -0.75, 0.75, 14, COL_INK, 2.4, true)
			else:
				_line(at, k, [v.call(0.1, -0.85), v.call(-0.8, -0.85), v.call(-0.8, 0.85), v.call(0.1, 0.85)])
				_line(at, k, [v.call(-0.3, 0), v.call(0.9, 0)])
				_line(at, k, [v.call(0.5, -0.4), v.call(0.9, 0), v.call(0.5, 0.4)])
		&"force_telekinesis":
			_line(at, k, [v.call(-0.45, -0.1), v.call(0, -0.5), v.call(0.45, -0.1), v.call(0, 0.3), v.call(-0.45, -0.1)])
			_ui.draw_arc(at + Vector2(0, k * 0.2), k * 0.9, 0.3, PI - 0.3, 18, COL_INK, 2.2, true)
		&"saber_throw":
			_line(at, k, [v.call(-0.6, 0.6), v.call(0.6, -0.6)])
			_ui.draw_arc(at, k * 0.95, -0.4, 1.9, 18, COL_INK, 2.0, true)
			_ui.draw_arc(at, k * 0.95, PI - 0.4, PI + 1.9, 18, COL_INK, 2.0, true)
		&"ship_land":
			_line(at, k, [v.call(0, -0.9), v.call(0, 0.35)])
			_line(at, k, [v.call(-0.45, -0.1), v.call(0, 0.35), v.call(0.45, -0.1)])
			_line(at, k, [v.call(-0.8, 0.8), v.call(0.8, 0.8)])
		&"pause_menu", &"back":
			if _was_playing:
				for y in [-0.6, 0.0, 0.6]:
					_line(at, k, [v.call(-0.8, y), v.call(0.8, y)])
			else:
				_line(at, k, [v.call(0.3, -0.8), v.call(-0.5, 0), v.call(0.3, 0.8)])
		&"galaxy_map":
			_line(at, k, [v.call(-0.9, -0.5), v.call(-0.3, -0.8), v.call(0.3, -0.5), v.call(0.9, -0.8), v.call(0.9, 0.5), v.call(0.3, 0.8), v.call(-0.3, 0.5), v.call(-0.9, 0.8), v.call(-0.9, -0.5)])
			_line(at, k, [v.call(-0.3, -0.8), v.call(-0.3, 0.5)])
			_line(at, k, [v.call(0.3, -0.5), v.call(0.3, 0.8)])
		&"inventory":
			_line(at, k, [v.call(-0.8, -0.3), v.call(0.8, -0.3), v.call(0.65, 0.85), v.call(-0.65, 0.85), v.call(-0.8, -0.3)])
			_ui.draw_arc(at - Vector2(0, k * 0.3), k * 0.42, PI, TAU, 14, COL_INK, 2.2, true)
		&"tray":
			for x in [-0.65, 0.0, 0.65]:
				_ui.draw_circle(at + Vector2(x * k, 0), k * 0.17, COL_INK)
		_:
			return false
	return true
