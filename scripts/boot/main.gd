extends Node

# Main bootstrap scene:
#   --server                        -> headless authoritative Holonet Core ENet server
#                                      (the Windows server program is an export with the feature wild_space_server)
#   --join <host> [--smoke-test]    -> auto-connect client (automated 2-instance gate with --smoke-test)
#   --quickplay                     -> skip menu straight into Offline Solo Mos Vespera
#   default                         -> unslopped Main Menu / Hero Creator / Co-op Lobby

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const VERTICAL_SLICE_SCENE := "res://scenes/worlds/kessara/mos_vespera.tscn"

var _smoke_active: bool = false
var _smoke_hero_id: String = ""


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if OS.has_feature("wild_space_server"):
		add_child((load("res://scripts/boot/server_window.gd") as GDScript).new())
		return
	if args.has("--server"):
		var err: Error = HolonetNet.start_dedicated_server(ServerConfig.get_port())
		if err != OK:
			get_tree().quit(1)
		return

	if args.has("--join"):
		var j_idx: int = args.find("--join")
		var host: String = args[j_idx + 1] if (j_idx + 1 < args.size() and not args[j_idx + 1].begins_with("--")) else ServerConfig.get_host()
		var port: int = ServerConfig.get_port()
		_smoke_active = args.has("--smoke-test")
		if _smoke_active:
			_run_smoke_client(host, port)
			return
		HolonetNet.connect_to_server(host, port)
		get_tree().change_scene_to_file.call_deferred(MAIN_MENU_SCENE)
		return

	if args.has("--quickplay"):
		var store: AccountStore = HolonetNet.get_offline_store()
		var auth: Dictionary = store.authenticate("offline_local", "local_solo_key")
		var heroes: Array = auth.get("heroes", [])
		if heroes.is_empty():
			var cr: Dictionary = store.create_locked_hero("offline_local", "Exile", "Force Exile", "cobalt")
			heroes = cr.get("heroes", [])
		HolonetNet.start_offline_solo(heroes[0])
		LoadingScreen.load_scene(get_tree(), VERTICAL_SLICE_SCENE)
		return

	get_tree().change_scene_to_file.call_deferred(MAIN_MENU_SCENE)


func _run_smoke_client(host: String, port: int) -> void:
	# Guard timeout so CI never hangs if server is unreachable
	get_tree().create_timer(12.0).timeout.connect(func() -> void:
		printerr("[HolonetClient] smoke_test_timeout")
		get_tree().quit(1))

	HolonetNet.connection_status_changed.connect(func(_txt: String, is_conn: bool) -> void:
		if is_conn:
			HolonetNet.request_login("smoke_pilot", "smoke_pass_123"))

	HolonetNet.login_completed.connect(func(res: Dictionary) -> void:
		if not bool(res.get("ok", false)):
			printerr("[HolonetClient] login_failed: %s" % str(res.get("error", "")))
			get_tree().quit(1)
			return
		var heroes: Array = res.get("heroes", [])
		if heroes.is_empty():
			HolonetNet.request_create_hero("Kaelen", "Force Exile", "viridian")
		else:
			_smoke_hero_id = str((heroes[0] as Dictionary)["hero_id"])
			HolonetNet.request_create_room(_smoke_hero_id))

	HolonetNet.heroes_updated.connect(func(heroes: Array, err: String) -> void:
		if err != "" or heroes.is_empty():
			printerr("[HolonetClient] hero_create_failed: %s" % err)
			get_tree().quit(1)
			return
		_smoke_hero_id = str((heroes[0] as Dictionary)["hero_id"])
		HolonetNet.request_create_room(_smoke_hero_id))

	HolonetNet.room_entered.connect(func(_room_info: Dictionary) -> void:
		HolonetNet.send_state_snapshot(Vector3(1, 0, 2), 0.5, -0.1, &"saber_idle_hold", 0, true, false, false, 120.0)
		HolonetNet.send_combat_event(&"saber_swing_1", Vector3(1, 1, 2), Vector3(0, 0, -1))
		print("[HolonetClient] smoke_test_complete")
		await get_tree().create_timer(0.25).timeout
		HolonetNet.disconnect_session()
		get_tree().quit(0))

	var err: Error = HolonetNet.connect_to_server(host, port)
	if err != OK:
		printerr("[HolonetClient] connect_error: %s" % error_string(err))
		get_tree().quit(1)
