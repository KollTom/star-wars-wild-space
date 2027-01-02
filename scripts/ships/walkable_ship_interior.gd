class_name WalkableShipInterior
extends Node3D

# Walkable starship interior hub (YT-1300 / Freighter / Gunship / Dropship).
# Loaded from ship_interior_freighter.glb with full trimesh collision & 4 interactive stations:
#   - Pilot Seat (E) -> Launch to orbit_arena.tscn
#   - Bacta Pod (E) -> Full HP restore
#   - Onboard Workbench (E) -> Opens BlueprintStudio
#   - Rear Boarding Ramp (E) -> Exit back to Mos Vespera

const HERO_SCENE := preload("res://scenes/player/hero.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const STUDIO_SCENE := preload("res://scenes/studio/blueprint_studio.tscn")

var _hero: HeroController
var _studio: BlueprintStudio
var _slicing_layer: CanvasLayer
var _slicing_backdrop: ColorRect
var _slicing_ui: HackingTerminalUI
var _mission_ui: MissionTableUI
var _mission_mgr: MissionManager
var _active_station: String = ""

const STATIONS: Array[Dictionary] = [
	{"id": "pilot",           "pos": Vector3(0.0, 0.6, -4.4),   "prompt": "Take pilot seat (launch to orbit)", "radius": 2.4},
	{"id": "turret",          "pos": Vector3(0.0, 0.8, 0.2),    "prompt": "Enter turret station (gunner)",    "radius": 2.1},
	{"id": "bacta",           "pos": Vector3(2.95, 1.0, -1.85), "prompt": "Use bacta healing pod",           "radius": 2.2},
	{"id": "bench",           "pos": Vector3(3.15, 0.8, 2.1),   "prompt": "Onboard fabrication workbench",   "radius": 2.4},
	{"id": "slicing_terminal","pos": Vector3(-2.65, 0.8, 2.1),  "prompt": "Open Slicing Console",            "radius": 2.3},
	{"id": "mission_table",   "pos": Vector3(-2.65, 0.8, -1.4), "prompt": "Open Mission Table",              "radius": 2.3},
	{"id": "ramp",            "pos": Vector3(0.0, 0.4, 7.6),    "prompt": "Disembark to Mos Vespera",        "radius": 2.6},
]


func _ready() -> void:
	_setup_environment()
	_load_interior_glb()
	_spawn_hero_and_ui()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.50, 0.60)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.72
	env.glow_enabled = true
	env.glow_intensity = 0.34
	env.glow_hdr_threshold = 1.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Panoramic warm key light + soft console/bacta/hyperdrive accent glow
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, -25, 0)
	key.light_color = Color(1.0, 0.84, 0.64)
	key.light_energy = 1.25
	key.shadow_enabled = true
	add_child(key)

	for lspec in [
		[Vector3(0.0, 2.4, -4.8), Color(0.32, 0.84, 1.0), 1.5, 9.0],
		[Vector3(-1.85, 2.1, -1.2), Color(1.0, 0.72, 0.36), 1.8, 10.0],
		[Vector3(2.8, 1.8, -1.8), Color(0.24, 0.92, 0.66), 1.4, 7.5],
		[Vector3(-2.6, 1.8, 4.4), Color(0.28, 0.84, 1.0), 1.8, 9.5],
		[Vector3(2.6, 2.1, 2.1), Color(1.0, 0.68, 0.28), 1.4, 7.5],
	]:
		var ol := OmniLight3D.new()
		ol.position = lspec[0]
		ol.light_color = lspec[1]
		ol.light_energy = float(lspec[2])
		ol.omni_range = float(lspec[3])
		ol.shadow_enabled = false
		add_child(ol)


func _load_interior_glb() -> void:
	var ps := load("res://assets/models/ships/ship_interior_freighter.glb") as PackedScene
	if ps == null:
		return
	var inst := ps.instantiate() as Node3D
	inst.name = "FreighterInterior"
	add_child(inst)
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			mi.create_trimesh_collision()
	if ResourceLoader.exists("res://assets/models/characters/droid_astromech.glb"):
		var dps := load("res://assets/models/characters/droid_astromech.glb") as PackedScene
		if dps != null:
			var dinst := dps.instantiate() as Node3D
			dinst.name = "InteriorAstromechDroid"
			dinst.position = Vector3(2.45, 0.05, 4.1)
			dinst.rotation_degrees = Vector3(0.0, 60.0, 0.0)
			dinst.set_meta("no_curve", true)
			for gi in dinst.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(dinst)


func _spawn_hero_and_ui() -> void:
	_hero = HERO_SCENE.instantiate() as HeroController
	_hero.name = "Hero"
	_hero.add_to_group("player")
	_hero.position = Vector3(0.0, 0.2, 4.6)
	add_child(_hero)
	if HolonetNet != null and not HolonetNet.active_hero.is_empty():
		_hero.apply_hero_profile(HolonetNet.active_hero)

	var hud := HUD_SCENE.instantiate() as WildSpaceHUD
	hud.name = "HUD"
	add_child(hud)
	hud.set_hero(_hero)
	var sid: String = str(HolonetNet.active_hero.get("equipped_ship", "yt1300")) if HolonetNet != null else "yt1300"
	hud.set_location_label("%s · Cabin" % str(ShipCatalog.get_spec(sid).get("name", "Freighter")))

	_studio = STUDIO_SCENE.instantiate() as BlueprintStudio
	_studio.name = "BlueprintStudio"
	_studio.visible = false
	_studio.studio_closed.connect(func() -> void:
		if _hero != null:
			_hero.studio_open = false
		if not DisplayServer.get_name().begins_with("headless"):
			GameSettings.capture_mouse_if_focused())
	add_child(_studio)
	_studio.set_hero(_hero)

	_slicing_layer = CanvasLayer.new()
	_slicing_layer.name = "SlicingModalLayer"
	_slicing_layer.layer = 11
	_slicing_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_slicing_layer)
	_slicing_backdrop = FrontierTheme.make_blur_backdrop(Color(0.015, 0.024, 0.044, 0.80), 3.2)
	_slicing_backdrop.visible = false
	_slicing_layer.add_child(_slicing_backdrop)
	var scc := CenterContainer.new()
	scc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slicing_backdrop.add_child(scc)
	_mission_mgr = MissionManager.new()
	_slicing_ui = HackingTerminalUI.new()
	_slicing_ui.closed.connect(_close_slicing_modal)
	scc.add_child(_slicing_ui)

	_mission_ui = MissionTableUI.new()
	_mission_ui.visible = false
	_mission_ui.closed.connect(_close_slicing_modal)
	scc.add_child(_mission_ui)

	GameEvents.toast_message.emit("Boarded ship — E at pilot seat to launch")


func _close_slicing_modal() -> void:
	if _slicing_ui != null:
		_slicing_ui.visible = false
	if _mission_ui != null:
		_mission_ui.visible = false
	if _slicing_backdrop != null:
		_slicing_backdrop.visible = false
	if _hero != null:
		_hero.studio_open = false
	if not DisplayServer.get_name().begins_with("headless"):
		GameSettings.capture_mouse_if_focused()


func _equipped_ship_has_turrets() -> bool:
	var sid: String = str(HolonetNet.active_hero.get("equipped_ship", "yt1300")) if HolonetNet != null else "yt1300"
	var tlist: Array = ShipCatalog.get_spec(sid).get("turret_seats", [])
	return not tlist.is_empty()


func _process(_delta: float) -> void:
	if _hero == null:
		return
	var best_id: String = ""
	var best_prompt: String = ""
	var best_dist: float = 999.0
	for s in STATIONS:
		if str(s["id"]) == "turret" and not _equipped_ship_has_turrets():
			continue
		var d: float = _hero.global_position.distance_to(s["pos"])
		if d <= float(s["radius"]) and d < best_dist:
			best_dist = d
			best_id = str(s["id"])
			best_prompt = str(s["prompt"])
	if best_id != _active_station:
		_active_station = best_id
		GameEvents.interact_prompt_changed.emit(best_id != "", best_prompt)


func _unhandled_input(event: InputEvent) -> void:
	if _slicing_backdrop != null and _slicing_backdrop.visible:
		if event.is_action_pressed("pause_menu"):
			_close_slicing_modal()
			get_viewport().set_input_as_handled()
		return
	if _active_station != "" and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		match _active_station:
			"pilot":
				if HolonetNet != null:
					HolonetNet.pending_orbit_seat_kind = "pilot"
					HolonetNet.pending_orbit_turret_idx = -1
				GameEvents.interact_prompt_changed.emit(false, "")
				get_tree().change_scene_to_file("res://scenes/worlds/space/orbit_arena.tscn")
			"turret":
				if HolonetNet != null:
					HolonetNet.pending_orbit_seat_kind = "turret"
					HolonetNet.pending_orbit_turret_idx = 0
				GameEvents.interact_prompt_changed.emit(false, "")
				get_tree().change_scene_to_file("res://scenes/worlds/space/orbit_arena.tscn")
			"bacta":
				if _hero != null and _hero.health != null:
					_hero.health.reset()
					GameEvents.toast_message.emit("Bacta pod restored full vitality")
			"bench":
				_hero.studio_open = true
				_studio.open_mode(true)
			"slicing_terminal":
				if _slicing_ui != null and _slicing_backdrop != null:
					if _mission_ui != null:
						_mission_ui.visible = false
					_slicing_ui.visible = true
					_slicing_ui.open_terminal(_hero)
					_slicing_backdrop.visible = true
					_hero.studio_open = true
					if not DisplayServer.get_name().begins_with("headless"):
						Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			"mission_table":
				if _mission_ui != null and _slicing_backdrop != null:
					if _slicing_ui != null:
						_slicing_ui.visible = false
					_mission_ui.visible = true
					var sq_sz: int = (HolonetNet.current_room_peers.size() + 1) if (HolonetNet != null and HolonetNet.is_online_coop()) else 1
					_mission_ui.open_table(_hero, _mission_mgr, sq_sz)
					_slicing_backdrop.visible = true
					_hero.studio_open = true
					if not DisplayServer.get_name().begins_with("headless"):
						Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			"ramp":
				GameEvents.interact_prompt_changed.emit(false, "")
				get_tree().change_scene_to_file("res://scenes/worlds/kessara/mos_vespera.tscn")
