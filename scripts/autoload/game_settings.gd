extends Node

# Autoload: GameSettings
# Persistent user preferences for controls, live keybindings (conflict-swap),
# graphics presets, camera FOV, accessibility toggles, and all 6 audio buses.

## True on a phone or tablet, or with "-- --touch" to try the touch controls on a computer
static var touch: bool = (OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()) and not DisplayServer.get_name().begins_with("headless")
static var _touch_playing: bool = false  # touch screens have no mouse to capture, so the state is kept here

signal settings_changed()
signal keybindings_changed()

const DEFAULT_PATH: String = "user://settings.cfg"

const GRAPHICS_PRESETS: PackedStringArray = ["igpu", "balanced", "cinematic"]

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"group": "Movement", "action": "move_forward",    "label": "Move forward"},
	{"group": "Movement", "action": "move_back",       "label": "Move back"},
	{"group": "Movement", "action": "move_left",       "label": "Move left"},
	{"group": "Movement", "action": "move_right",      "label": "Move right"},
	{"group": "Movement", "action": "jump",            "label": "Jump / Mantle"},
	{"group": "Movement", "action": "sprint",          "label": "Sprint / Boost"},
	{"group": "Movement", "action": "crouch",          "label": "Crouch / Drop"},
	{"group": "Movement", "action": "slide",           "label": "Slide / Evade"},
	{"group": "Movement", "action": "grapple",         "label": "Grapple hook"},
	{"group": "Movement", "action": "animal_whistle",  "label": "Whistle for your animal"},
	{"group": "Movement", "action": "interact",        "label": "Interact / Board / Exit"},
	{"group": "Combat",   "action": "attack_primary",  "label": "Primary attack / Fire"},
	{"group": "Combat",   "action": "block_deflect",   "label": "Block / Deflect / ADS"},
	{"group": "Combat",   "action": "weapon_saber",    "label": "Equip lightsaber"},
	{"group": "Combat",   "action": "weapon_blaster",  "label": "Equip blaster"},
	{"group": "Combat",   "action": "weapon_unarmed",  "label": "Unarmed / Holster"},
	{"group": "Combat",   "action": "weapon_swap",     "label": "Swap weapon"},
	{"group": "Combat",   "action": "lean_left",       "label": "Lean left (while aiming)", "shared": true},
	{"group": "Combat",   "action": "lean_right",      "label": "Lean right (while aiming)", "shared": true},
	{"group": "Combat",   "action": "saber_ignite",    "label": "Ignite / Retract saber"},
	{"group": "Combat",   "action": "force_push",      "label": "Force push"},
	{"group": "Combat",   "action": "force_telekinesis", "label": "Force telekinesis (hold)"},
	{"group": "Combat",   "action": "droid_command",   "label": "Droid command target (hold)"},
	{"group": "Combat",   "action": "throw_grenade",   "label": "Throw grenade"},
	{"group": "Combat",   "action": "saber_throw",     "label": "Saber throw"},
	{"group": "Combat",   "action": "gadget_pulse",    "label": "Sensor pulse"},
	{"group": "Combat",   "action": "gadget_cloak",    "label": "Thermal cloak"},
	{"group": "Ship & UI","action": "camera_toggle",   "label": "Toggle 1P / 3P camera"},
	{"group": "Ship & UI","action": "helmet_wheel",    "label": "Helmet ability wheel (hold)"},
	{"group": "Ship & UI","action": "weapon_wheel",    "label": "Weapon wheel (hold)"},
	{"group": "Ship & UI","action": "galaxy_map",      "label": "Galaxy / Surface map"},
	{"group": "Ship & UI","action": "inventory",       "label": "Inventory"},
	{"group": "Ship & UI","action": "character_sheet", "label": "Character sheet"},
	{"group": "Ship & UI","action": "voice_ptt",       "label": "Voice chat: push to talk (hold)"},
	{"group": "Ship & UI","action": "power_wep",       "label": "Ship power: Weapons"},
	{"group": "Ship & UI","action": "power_eng",       "label": "Ship power: Engines"},
	{"group": "Ship & UI","action": "power_shd",       "label": "Ship power: Shields"},
	{"group": "Ship & UI","action": "power_bal",       "label": "Ship power: Balanced"},
	{"group": "Ship & UI","action": "ship_lights",     "label": "Ship lights"},
	{"group": "Ship & UI","action": "ship_ramp",       "label": "Ship ramp"},
	{"group": "Ship & UI","action": "ship_scan",       "label": "Ship scanner"},
	{"group": "Ship & UI","action": "ship_repair",     "label": "Ship repairs"},
	{"group": "Ship & UI","action": "ship_land",       "label": "Landing assist"},
	{"group": "Ship & UI","action": "ship_hyperdrive", "label": "Hyperdrive"},
]

var flight_sensitivity: float = 0.65
var flight_invert_y: bool = false
var flight_auto_bank: bool = true
var ship_zoom: Dictionary = {}  # ship id -> how far the third-person camera is, 1.0 is normal
var ground_sensitivity: float = 1.0
var jetpack_flight_mode: bool = true
var prefer_first_person: bool = true
var fp_head_bob: bool = true
var fov_deg: float = 76.0
var graphics_preset: String = "igpu"
## Virelia's woods draw so much that 2x edge smoothing costs a third of the picture rate there; FXAA stays.
var dense_forest: bool = false:
	set(value):
		if value != dense_forest:
			dense_forest = value
			apply_graphics_preset(graphics_preset, false)
var camera_shake_enabled: bool = true
var flash_effects_enabled: bool = true
var dev_mode: bool = false
# Runtime-only developer toggles (reset when dev_mode is disabled; removed in M7 pre-ship)
var dev_unlock_all: bool = false  # schematics, studio, vehicles, ships
var dev_unlock_missions: bool = false  # missions, operations, bounties
var dev_god_mode: bool = false
var dev_free_fly: bool = false

# All 6 buses matching default_bus_layout.tres
var master_volume: float = 0.85
var music_volume: float = 0.70
var sfx_volume: float = 0.85
var ambience_volume: float = 0.75
var voice_volume: float = 0.90
var ui_volume: float = 0.80
var push_to_talk: bool = true  # off: the voice is sent when it is louder than mic_threshold
var mic_threshold: float = 0.35  # 0 = always sent

var _default_bindings: Dictionary = {}  # StringName -> Array[Dictionary]


func _ready() -> void:
	GpuMemoryReserve.claim()
	_capture_default_bindings()
	load_settings()
	apply_audio()
	apply_graphics_preset(graphics_preset, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		release_mouse()


func _exit_tree() -> void:
	GpuMemoryReserve.release()
	release_mouse()


## False while a menu is open and the mouse or finger points at things
static func mouse_captured() -> bool:
	return _touch_playing if touch else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


static func release_mouse() -> void:
	_touch_playing = false
	if not touch and not DisplayServer.get_name().begins_with("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


static func capture_mouse_if_focused() -> void:
	if touch:
		_touch_playing = true
		return
	if DisplayServer.get_name().begins_with("headless"):
		return
	if DisplayServer.window_is_focused():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _capture_default_bindings() -> void:
	_default_bindings.clear()
	for entry in REBINDABLE_ACTIONS:
		var act := StringName(entry["action"])
		if not InputMap.has_action(act):
			continue
		var list: Array = []
		for ev in InputMap.action_get_events(act):
			var sd: Dictionary = _serialize_event(ev)
			if not sd.is_empty():
				list.append(sd)
		_default_bindings[act] = list


const SETTINGS_TABS: PackedStringArray = ["controls", "keys", "graphics", "audio"]


# tab: one of SETTINGS_TABS, or "" for everything
func reset_defaults(tab: String = "") -> void:
	if tab in ["", "controls"]:
		flight_sensitivity = 0.65
		flight_invert_y = false
		flight_auto_bank = true
		ship_zoom = {}
		ground_sensitivity = 1.0
		jetpack_flight_mode = true
		dev_mode = false
		clear_dev_toggles()
	if tab in ["", "keys"]:
		reset_keybindings(false)
	if tab in ["", "graphics"]:
		prefer_first_person = true
		fp_head_bob = true
		fov_deg = 76.0
		graphics_preset = "igpu"
		camera_shake_enabled = true
		flash_effects_enabled = true
		apply_graphics_preset(graphics_preset, false)
	if tab in ["", "audio"]:
		master_volume = 0.85
		music_volume = 0.70
		sfx_volume = 0.85
		ambience_volume = 0.75
		voice_volume = 0.90
		ui_volume = 0.80
		push_to_talk = true
		mic_threshold = 0.35
		apply_audio()
	settings_changed.emit()
	save_settings()


func clear_dev_toggles() -> void:
	dev_unlock_all = false
	dev_unlock_missions = false
	dev_god_mode = false
	dev_free_fly = false


func is_dev_unlock_active() -> bool:
	return dev_mode and dev_unlock_all


func are_missions_unlocked() -> bool:
	return dev_mode and dev_unlock_missions


# Switches show their state on the developer buttons
func dev_button_text(text: String, action_id: String) -> String:
	var prop: String = {"unlock_all": "dev_unlock_all", "unlock_missions": "dev_unlock_missions", "god_mode": "dev_god_mode", "free_fly": "dev_free_fly"}.get(action_id, "")
	return text if prop == "" else "%s: %s" % [text, "ON" if get(prop) else "OFF"]


func apply_audio() -> void:
	if AudioDirector == null:
		return
	AudioDirector.set_bus_volume_linear(&"Master",   clampf(master_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"Music",    clampf(music_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"SFX",      clampf(sfx_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"Ambience", clampf(ambience_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"Voice",    clampf(voice_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"UI",       clampf(ui_volume, 0.0, 1.0))


func apply_graphics_preset(preset: String, persist: bool = true) -> void:
	var p: String = preset.to_lower()
	if not (p in GRAPHICS_PRESETS):
		p = "igpu"
	graphics_preset = p
	var vp: Viewport = get_viewport()
	if vp != null and not DisplayServer.get_name().begins_with("headless"):
		match p:
			"igpu":
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
				# Phones have very fine screens: draw 3D at about 600 lines, TouchControls lowers it further if needed
				vp.scaling_3d_scale = clampf(600.0 / DisplayServer.window_get_size().y, 0.4, 0.85) if touch else 0.85
				RenderingServer.directional_shadow_atlas_set_size(1024, true)
				if touch:
					vp.mesh_lod_threshold = 4.0  # models get simpler sooner, hardly visible on a small screen
			"balanced":
				vp.msaa_3d = Viewport.MSAA_DISABLED if dense_forest else Viewport.MSAA_2X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.scaling_3d_scale = 1.0
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
			"cinematic":
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
				vp.scaling_3d_scale = 1.0
				RenderingServer.directional_shadow_atlas_set_size(4096, true)
	settings_changed.emit()
	if persist:
		save_settings()


func _serialize_event(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code: int = int(k.physical_keycode) if k.physical_keycode != 0 else int(k.keycode)
		if code == 0:
			return {}
		return {"type": "key", "code": code}
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		return {"type": "mouse", "button": int(mb.button_index)}
	if ev is InputEventJoypadButton:
		var jb := ev as InputEventJoypadButton
		return {"type": "joy", "button": int(jb.button_index)}
	return {}


func _deserialize_event(d: Dictionary) -> InputEvent:
	var t: String = str(d.get("type", ""))
	if t == "key":
		var k := InputEventKey.new()
		k.physical_keycode = int(d.get("code", 0)) as Key
		return k
	if t == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = int(d.get("button", 0)) as MouseButton
		return mb
	if t == "joy":
		var jb := InputEventJoypadButton.new()
		jb.button_index = int(d.get("button", 0)) as JoyButton
		return jb
	return null


func _events_match(a: InputEvent, b: InputEvent) -> bool:
	var da: Dictionary = _serialize_event(a)
	var db: Dictionary = _serialize_event(b)
	return not da.is_empty() and da == db


func _is_shared(act: StringName) -> bool:
	return REBINDABLE_ACTIONS.any(func(e: Dictionary) -> bool: return StringName(e["action"]) == act and e.has("shared"))


func _action_label(act: StringName) -> String:
	for entry in REBINDABLE_ACTIONS:
		if StringName(entry["action"]) == act:
			return str(entry["label"])
	return str(act)


func get_primary_event(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	var evs: Array[InputEvent] = InputMap.action_get_events(action)
	return evs[0] if not evs.is_empty() else null


func get_action_binding_label(action: StringName) -> String:
	if touch:
		return TouchControls.label_of(action)
	var ev: InputEvent = get_primary_event(action)
	if ev == null:
		return "Unbound"
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code: Key = k.physical_keycode if k.physical_keycode != 0 else k.keycode
		var txt: String = OS.get_keycode_string(code)
		return txt if txt != "" else "Key %d" % int(code)
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel Down"
			_: return "Mouse %d" % int((ev as InputEventMouseButton).button_index)
	if ev is InputEventJoypadButton:
		return "Pad %d" % int((ev as InputEventJoypadButton).button_index)
	return "Bound"


func rebind_action(action: StringName, new_event: InputEvent, persist: bool = true) -> Dictionary:
	if not InputMap.has_action(action) or new_event == null:
		return {"ok": false, "swapped_with": "", "swapped_label": ""}
	var sd_new: Dictionary = _serialize_event(new_event)
	if sd_new.is_empty():
		return {"ok": false, "swapped_with": "", "swapped_label": ""}
	var clean_new: InputEvent = _deserialize_event(sd_new)
	var old_primary: InputEvent = get_primary_event(action)
	var swapped_act: String = ""
	var swapped_lbl: String = ""

	# Conflict swap: find any other rebindable action using this exact binding
	# ("shared" actions only work while aiming, so they may use the same key as another action)
	for entry in REBINDABLE_ACTIONS:
		var other := StringName(entry["action"])
		if other == action or not InputMap.has_action(other) or entry.has("shared") or _is_shared(action):
			continue
		for ev in InputMap.action_get_events(other):
			if _events_match(ev, clean_new):
				InputMap.action_erase_event(other, ev)
				if old_primary != null:
					InputMap.action_add_event(other, old_primary.duplicate())
				swapped_act = str(other)
				swapped_lbl = _action_label(other)
				break
		if swapped_act != "":
			break

	# Replace target action's bindings with the new primary event (preserving any extra non-matching gamepad event)
	var preserved: Array[InputEvent] = []
	for ev in InputMap.action_get_events(action):
		if old_primary != null and _events_match(ev, old_primary):
			continue
		if not (ev is InputEventKey and clean_new is InputEventKey) and not (ev is InputEventMouseButton and clean_new is InputEventMouseButton):
			preserved.append(ev)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, clean_new)
	for pev in preserved:
		InputMap.action_add_event(action, pev)

	keybindings_changed.emit()
	if persist:
		save_settings()
	return {"ok": true, "swapped_with": swapped_act, "swapped_label": swapped_lbl}


func reset_keybindings(persist: bool = true) -> void:
	for act in _default_bindings.keys():
		if not InputMap.has_action(act):
			continue
		InputMap.action_erase_events(act)
		for sd in (_default_bindings[act] as Array):
			var ev: InputEvent = _deserialize_event(sd)
			if ev != null:
				InputMap.action_add_event(act, ev)
	keybindings_changed.emit()
	if persist:
		save_settings()


func save_settings(path: String = DEFAULT_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("flight", "sensitivity", clampf(flight_sensitivity, 0.20, 3.0))
	cfg.set_value("flight", "invert_y", flight_invert_y)
	cfg.set_value("flight", "auto_bank", flight_auto_bank)
	cfg.set_value("flight", "ship_zoom", ship_zoom)
	cfg.set_value("ground", "sensitivity", clampf(ground_sensitivity, 0.25, 3.0))
	cfg.set_value("ground", "jetpack_flight_mode", jetpack_flight_mode)
	cfg.set_value("camera", "first_person", prefer_first_person)
	cfg.set_value("camera", "fp_head_bob", fp_head_bob)
	cfg.set_value("camera", "fov_deg", clampf(fov_deg, 65.0, 105.0))
	cfg.set_value("graphics", "preset", graphics_preset)
	cfg.set_value("accessibility", "camera_shake", camera_shake_enabled)
	cfg.set_value("accessibility", "flash_effects", flash_effects_enabled)
	cfg.set_value("dev", "enabled", dev_mode)
	cfg.set_value("audio", "master_volume",   clampf(master_volume, 0.0, 1.0))
	cfg.set_value("audio", "music_volume",    clampf(music_volume, 0.0, 1.0))
	cfg.set_value("audio", "sfx_volume",      clampf(sfx_volume, 0.0, 1.0))
	cfg.set_value("audio", "ambience_volume", clampf(ambience_volume, 0.0, 1.0))
	cfg.set_value("audio", "voice_volume",    clampf(voice_volume, 0.0, 1.0))
	cfg.set_value("audio", "ui_volume",       clampf(ui_volume, 0.0, 1.0))
	cfg.set_value("audio", "push_to_talk",    push_to_talk)
	cfg.set_value("audio", "mic_threshold",   clampf(mic_threshold, 0.0, 1.0))
	for entry in REBINDABLE_ACTIONS:
		var act := StringName(entry["action"])
		var prim: InputEvent = get_primary_event(act)
		if prim != null:
			var sd: Dictionary = _serialize_event(prim)
			if not sd.is_empty():
				cfg.set_value("keybindings", str(act), sd)
	cfg.set_value("keybindings_meta", "wheel_on_b", true)
	return cfg.save(path)


func load_settings(path: String = DEFAULT_PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	flight_sensitivity = clampf(float(cfg.get_value("flight", "sensitivity", 0.65)), 0.20, 3.0)
	flight_invert_y = bool(cfg.get_value("flight", "invert_y", false))
	flight_auto_bank = bool(cfg.get_value("flight", "auto_bank", true))
	ship_zoom = cfg.get_value("flight", "ship_zoom", {})
	ground_sensitivity = clampf(float(cfg.get_value("ground", "sensitivity", 1.0)), 0.25, 3.0)
	jetpack_flight_mode = bool(cfg.get_value("ground", "jetpack_flight_mode", true))
	prefer_first_person = bool(cfg.get_value("camera", "first_person", true))
	fp_head_bob = bool(cfg.get_value("camera", "fp_head_bob", true))
	fov_deg = clampf(float(cfg.get_value("camera", "fov_deg", 76.0)), 65.0, 105.0)
	graphics_preset = str(cfg.get_value("graphics", "preset", "igpu")).to_lower()
	if not (graphics_preset in GRAPHICS_PRESETS):
		graphics_preset = "igpu"
	camera_shake_enabled = bool(cfg.get_value("accessibility", "camera_shake", true))
	flash_effects_enabled = bool(cfg.get_value("accessibility", "flash_effects", true))
	dev_mode = bool(cfg.get_value("dev", "enabled", false))
	if not dev_mode:
		clear_dev_toggles()
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.70)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", 0.75)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("audio", "voice_volume", 0.90)), 0.0, 1.0)
	ui_volume = clampf(float(cfg.get_value("audio", "ui_volume", 0.80)), 0.0, 1.0)
	push_to_talk = bool(cfg.get_value("audio", "push_to_talk", true))
	mic_threshold = clampf(float(cfg.get_value("audio", "mic_threshold", 0.35)), 0.0, 1.0)
	if cfg.has_section("keybindings"):
		for entry in REBINDABLE_ACTIONS:
			var act := StringName(entry["action"])
			if cfg.has_section_key("keybindings", str(act)):
				var raw: Variant = cfg.get_value("keybindings", str(act), {})
				if raw is Dictionary:
					# Settings saved before the wheel moved from U to B stored U as an untouched default
					if act == &"weapon_wheel" and int((raw as Dictionary).get("code", 0)) == KEY_U and not cfg.has_section_key("keybindings_meta", "wheel_on_b") \
							and not Array(cfg.get_section_keys("keybindings")).any(func(k: String) -> bool: return cfg.get_value("keybindings", k) == {"type": "key", "code": KEY_B}):
						continue
					var ev: InputEvent = _deserialize_event(raw as Dictionary)
					if ev != null and InputMap.has_action(act):
						InputMap.action_erase_events(act)
						InputMap.action_add_event(act, ev)
		keybindings_changed.emit()
	apply_audio()
	apply_graphics_preset(graphics_preset, false)
	settings_changed.emit()
	return true
