extends Node

# Autoload: HolonetNet
# Authoritative AAA-style central gateway for Star Wars: Wild Space.
#   - Dedicated server mode (--server): listens on ENet UDP port 7777, owns AccountStore & RoomManager.
#   - Client mode: auto-connects to ServerConfig.get_host():get_port(), authenticates, picks/creates a
#     Locked Hero, and creates/joins isolated 2-8 player Co-op Galaxy rooms via 6-char invite codes.
#   - Offline Solo mode: OfflineMultiplayerPeer + local user://offline_save.json (100% parity).

signal login_completed(result: Dictionary)
signal heroes_updated(heroes: Array, err: String)
signal room_entered(room_info: Dictionary)
signal room_error(message: String)
signal peer_joined_room(peer_id: int, hero_data: Dictionary)
signal peer_left_room(peer_id: int)
signal peer_state_received(peer_id: int, pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, blocking: bool, downed: bool, hp: float)
signal peer_combat_received(peer_id: int, action_name: StringName, origin: Vector3, dir: Vector3)
signal local_revived()
signal blueprints_updated(blueprints: Array, err: String)
signal voice_packet_received(peer_id: int, pcm_bytes: PackedByteArray, spatial_mode: bool, world_pos: Vector3)
signal connection_status_changed(status_text: String, is_connected: bool)
signal ship_crew_updated(crew: Dictionary)
signal ship_state_received(pos: Vector3, rot: Quaternion, vel: Vector3, throttle: float, sfoils: bool)
signal turret_aim_received(peer_id: int, seat_idx: int, yaw: float, pitch: float)
signal turret_fire_received(peer_id: int, seat_idx: int, origin: Vector3, dir: Vector3)
signal world_item_spawned(pickup_id: String, item_data: Dictionary, world_pos: Vector3)
signal world_item_claimed(pickup_id: String, claimer_peer_id: int, item_data: Dictionary)
signal remote_structure_placed(planet_id: String, piece_dict: Dictionary)
signal remote_structure_removed(planet_id: String, piece_id: String)
signal object_transform_received(peer_id: int, object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3)
signal peer_appearance_received(peer_id: int, appearance: Dictionary, kyber_id: String)
signal slicing_target_disabled(target_id: String, ship_id: String, subsystem: String, slicer_peer_id: int)
signal mission_synced(action: String, payload: Dictionary, sender_peer_id: int)

var is_server_mode: bool = false
var is_offline_solo: bool = true
var is_connecting: bool = false
var active_account: Dictionary = {}
var active_hero: Dictionary = {}
var current_room_code: String = ""
var current_room_peers: Dictionary[int, Dictionary] = {}
var current_ship_crew: Dictionary = {"ship_id": "", "pilot_peer_id": -1, "turrets": {}}
var current_moved_objects: Dictionary = {}
var sliced_targets: Dictionary = {}
var shared_missions: Array = []
var pending_orbit_seat_kind: String = "pilot"
var pending_orbit_turret_idx: int = -1

# Server-only authoritative state
var _server_store: AccountStore
var _room_mgr: RoomManager
var _peer_sessions: Dictionary[int, Dictionary] = {}  # peer_id -> {username, display_name, hero}

# Offline solo store
var _offline_store: AccountStore

# Cross-process hero session lock
var _active_lock_hero_id: String = ""
var _lock_hb_accum: float = 0.0


func _ready() -> void:
	_offline_store = AccountStore.new("user://offline_save.json")
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if _active_lock_hero_id == "":
		return
	_lock_hb_accum += delta
	if _lock_hb_accum >= SessionLock.HEARTBEAT_SECONDS:
		_lock_hb_accum = 0.0
		SessionLock.heartbeat(_active_lock_hero_id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		release_hero_lock()


func _exit_tree() -> void:
	release_hero_lock()


func acquire_hero_lock(hero_id: String) -> Dictionary:
	if hero_id == "":
		return {"ok": false, "error": "Select a valid hero first."}
	if _active_lock_hero_id != "" and _active_lock_hero_id != hero_id:
		release_hero_lock()
	var res: Dictionary = SessionLock.acquire(hero_id)
	if bool(res.get("ok", false)):
		_active_lock_hero_id = hero_id
		_lock_hb_accum = 0.0
	return res


func release_hero_lock() -> void:
	if _active_lock_hero_id != "":
		SessionLock.release(_active_lock_hero_id)
		_active_lock_hero_id = ""
		_lock_hb_accum = 0.0


func is_online_coop() -> bool:
	return not is_offline_solo and not is_server_mode and current_room_code != "" and multiplayer.has_multiplayer_peer() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func get_offline_store() -> AccountStore:
	return _offline_store


func start_dedicated_server(port: int = ServerConfig.SERVER_PORT, db_path: String = "user://holonet_db.json") -> Error:
	is_server_mode = true
	is_offline_solo = false
	_server_store = AccountStore.new(db_path)
	_room_mgr = RoomManager.new()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, 64, 2)
	if err != OK:
		push_error("[HolonetServer] failed to bind port %d: %s" % [port, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	print("[HolonetServer] listening on UDP %d (protocol v%d)" % [port, ServerConfig.PROTOCOL_VERSION])
	return OK


func connect_to_server(host: String = "", port: int = 0) -> Error:
	var target_host: String = host if host != "" else ServerConfig.get_host()
	var target_port: int = port if port > 0 else ServerConfig.get_port()
	is_server_mode = false
	is_offline_solo = false
	is_connecting = true
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(target_host, target_port, 2)
	if err != OK:
		is_connecting = false
		connection_status_changed.emit("Unable to reach %s:%d" % [target_host, target_port], false)
		return err
	multiplayer.multiplayer_peer = peer
	connection_status_changed.emit("Connecting to %s:%d..." % [target_host, target_port], false)
	return OK


func start_offline_solo(hero_data: Dictionary) -> void:
	disconnect_session()
	is_offline_solo = true
	is_server_mode = false
	active_hero = hero_data.duplicate(true)
	current_room_code = ""
	current_room_peers.clear()
	sliced_targets.clear()
	shared_missions.clear()
	GameEvents.session_info_changed.emit("Offline", "", 1)


func disconnect_session() -> void:
	release_hero_lock()
	is_connecting = false
	current_room_code = ""
	current_room_peers.clear()
	sliced_targets.clear()
	shared_missions.clear()
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	connection_status_changed.emit("Offline", false)


# =========================================================================
# Client Intent Helpers
# =========================================================================
func request_login(username: String, password: String) -> void:
	if is_offline_solo:
		return
	rpc_login.rpc_id(1, username, password, ServerConfig.PROTOCOL_VERSION)


func request_create_hero(hero_name: String, archetype: String, kyber_id: String, attributes: Dictionary = {}, appearance: Dictionary = {}, preset_id: String = "", model_path: String = "") -> void:
	if is_offline_solo:
		var uname: String = str(active_account.get("username", "offline_local"))
		var res: Dictionary = _offline_store.create_locked_hero(uname, hero_name, archetype, kyber_id, attributes, appearance, preset_id, model_path)
		if bool(res["ok"]):
			heroes_updated.emit(res["heroes"], "")
		else:
			heroes_updated.emit(_offline_store.get_heroes(uname), str(res["error"]))
		return
	rpc_create_hero.rpc_id(1, hero_name, archetype, kyber_id, attributes, appearance, preset_id, model_path)


func save_hero_progress(delta: Dictionary) -> void:
	if active_hero.is_empty():
		return
	var hid: String = str(active_hero.get("hero_id", ""))
	if hid == "":
		return
	for k in delta.keys():
		active_hero[k] = delta[k]
	if is_offline_solo or not is_online_coop():
		var uname: String = str(active_account.get("username", "offline_local"))
		_offline_store.save_hero_progress(uname, hid, delta)
		return
	rpc_save_hero_progress.rpc_id(1, hid, delta)


# Rewards must go through the live hero when one exists: its next commit overwrites the save.
func grant_hero_reward(xp: int, credits: int, resource_delta: Dictionary = {}, tag: String = "", force_trial: String = "") -> Dictionary:
	if active_hero.is_empty():
		return {}
	var live: Node = get_tree().get_first_node_in_group("player")
	if live is HeroController:
		if force_trial != "":
			(live as HeroController).stats.record_force_trial(force_trial, 1)
		return (live as HeroController).grant_reward(xp, credits, resource_delta, tag)
	var st := HeroStats.new()
	st.load_from_hero_dict(active_hero)
	if force_trial != "":
		st.record_force_trial(force_trial, 1)
	var res: Dictionary = st.grant_xp(xp, tag)
	st.credits += credits
	st.add_resources(resource_delta)
	save_hero_progress(st.to_progress_dict())
	return res


func broadcast_hero_appearance(appearance: Dictionary, kyber_id: String) -> void:
	if not active_hero.is_empty():
		active_hero["appearance"] = appearance.duplicate(true)
		active_hero["kyber_id"] = kyber_id
	if not is_online_coop():
		return
	rpc_sync_appearance.rpc_id(1, appearance, kyber_id)


func request_create_room(hero_id: String) -> void:
	rpc_create_room.rpc_id(1, hero_id)


func request_join_room(invite_code: String, hero_id: String) -> void:
	rpc_join_room.rpc_id(1, invite_code, hero_id)


func send_state_snapshot(pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, blocking: bool, downed: bool, hp: float) -> void:
	if not is_online_coop():
		return
	rpc_sync_state.rpc_id(1, pos, yaw, pitch, loco, weap, ignited, blocking, downed, hp)


func send_combat_event(action_name: StringName, origin: Vector3, dir: Vector3) -> void:
	if not is_online_coop():
		return
	rpc_combat_event.rpc_id(1, action_name, origin, dir)


func request_revive_peer(target_peer_id: int) -> void:
	if not is_online_coop():
		return
	rpc_revive_peer.rpc_id(1, target_peer_id)


func send_voice_packet(pcm_bytes: PackedByteArray, spatial_mode: bool, world_pos: Vector3) -> void:
	if not is_online_coop():
		return
	rpc_voice_packet.rpc_id(1, pcm_bytes, spatial_mode, world_pos)


func save_blueprint(bp_dict: Dictionary) -> void:
	var hid: String = str(active_hero.get("hero_id", ""))
	if is_offline_solo or not is_online_coop():
		var uname: String = str(active_account.get("username", "offline_local"))
		if not _offline_store.get_heroes(uname).size() > 0:
			_offline_store.authenticate(uname, "local_solo_key")
		var res: Dictionary = _offline_store.save_blueprint(uname, bp_dict, hid)
		var out_bps: Array = res.get("blueprints", [])
		if not active_hero.is_empty():
			active_hero["blueprints"] = out_bps.duplicate(true)
		blueprints_updated.emit(out_bps, str(res.get("error", "")))
		return
	rpc_save_blueprint.rpc_id(1, bp_dict, hid)


func get_blueprints() -> Array:
	var hid: String = str(active_hero.get("hero_id", ""))
	if is_offline_solo or not is_online_coop():
		var uname: String = str(active_account.get("username", "offline_local"))
		return _offline_store.get_blueprints(uname, hid)
	if hid != "" and active_hero.has("blueprints"):
		return (active_hero.get("blueprints", []) as Array).duplicate(true)
	return active_account.get("blueprints", [])


func delete_blueprint(bp_id: String) -> void:
	var hid: String = str(active_hero.get("hero_id", ""))
	if is_offline_solo or not is_online_coop():
		var uname: String = str(active_account.get("username", "offline_local"))
		var res: Dictionary = _offline_store.delete_blueprint(uname, bp_id, hid)
		var out_bps: Array = res.get("blueprints", [])
		if not active_hero.is_empty():
			active_hero["blueprints"] = out_bps.duplicate(true)
		blueprints_updated.emit(out_bps, str(res.get("error", "")))
		return
	rpc_delete_blueprint.rpc_id(1, bp_id, hid)


func request_claim_ship_seat(ship_id: String, seat_kind: String, seat_idx: int = -1) -> void:
	if not is_online_coop():
		return
	rpc_claim_ship_seat.rpc_id(1, ship_id, seat_kind, seat_idx)


func send_ship_state(pos: Vector3, rot: Quaternion, vel: Vector3, throttle: float, sfoils: bool) -> void:
	if not is_online_coop():
		return
	rpc_ship_state_sync.rpc_id(1, pos, rot, vel, throttle, sfoils)


func send_turret_aim(seat_idx: int, yaw: float, pitch: float) -> void:
	if not is_online_coop():
		return
	rpc_turret_aim_sync.rpc_id(1, seat_idx, yaw, pitch)


func send_turret_fire(seat_idx: int, origin: Vector3, dir: Vector3) -> void:
	if not is_online_coop():
		return
	rpc_turret_fire.rpc_id(1, seat_idx, origin, dir)


func drop_world_item(item_data: Dictionary, world_pos: Vector3) -> void:
	if not is_online_coop():
		return
	rpc_drop_world_item.rpc_id(1, item_data, world_pos)


func claim_world_item(pickup_id: String) -> void:
	if not is_online_coop():
		return
	rpc_claim_world_item.rpc_id(1, pickup_id)


func sync_place_structure(planet_id: String, piece_dict: Dictionary) -> void:
	if not is_online_coop():
		return
	rpc_place_structure.rpc_id(1, planet_id, piece_dict)


func sync_remove_structure(planet_id: String, piece_id: String) -> void:
	if not is_online_coop():
		return
	rpc_remove_structure.rpc_id(1, planet_id, piece_id)


func send_object_transform(object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3, reliable: bool = false) -> void:
	if not is_online_coop() or object_id == "":
		return
	if reliable:
		rpc_sync_object_transform_reliable.rpc_id(1, object_id, pos, rot, lin_vel)
	else:
		rpc_sync_object_transform.rpc_id(1, object_id, pos, rot, lin_vel)


# =========================================================================
# Connection Signals
# =========================================================================
func _on_peer_connected(id: int) -> void:
	if is_server_mode:
		print("[HolonetServer] peer_connected id=%d" % id)


func _on_peer_disconnected(id: int) -> void:
	if is_server_mode:
		print("[HolonetServer] peer_disconnected id=%d" % id)
		var leave_info: Dictionary = _room_mgr.leave_room(id)
		if bool(leave_info["was_in_room"]):
			var remaining: PackedInt32Array = leave_info["remaining_peers"]
			for pid in remaining:
				rpc_peer_despawned.rpc_id(pid, id)
		_peer_sessions.erase(id)
	else:
		if current_room_peers.has(id):
			current_room_peers.erase(id)
			peer_left_room.emit(id)
			_emit_session_hud()


func _on_connected_to_server() -> void:
	is_connecting = false
	print("[HolonetClient] connected_to_server id=%d" % multiplayer.get_unique_id())
	connection_status_changed.emit("Connected to Holonet", true)


func _on_connection_failed() -> void:
	is_connecting = false
	print("[HolonetClient] connection_failed")
	connection_status_changed.emit("Connection failed", false)


func _on_server_disconnected() -> void:
	is_connecting = false
	current_room_code = ""
	current_room_peers.clear()
	print("[HolonetClient] server_disconnected")
	connection_status_changed.emit("Server disconnected", false)


func _emit_session_hud() -> void:
	var mode_lbl: String = "Co-op" if is_online_coop() else "Offline"
	GameEvents.session_info_changed.emit(mode_lbl, current_room_code, current_room_peers.size() + 1)


# =========================================================================
# Authoritative RPCs (identical signatures on client and server!)
# =========================================================================
@rpc("any_peer", "reliable")
func rpc_login(username: String, password: String, proto_ver: int) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if proto_ver != ServerConfig.PROTOCOL_VERSION:
		rpc_login_result.rpc_id(sender, {"ok": false, "error": "Protocol version mismatch"})
		return
	var res: Dictionary = _server_store.authenticate(username, password)
	if bool(res["ok"]):
		_peer_sessions[sender] = {
			"username": str(res["username"]),
			"display_name": str(res["display_name"]),
			"hero": {},
		}
		print("[HolonetServer] authenticated peer=%d user=%s" % [sender, res["username"]])
	rpc_login_result.rpc_id(sender, res)


@rpc("any_peer", "reliable")
func rpc_login_result(payload: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if bool(payload.get("ok", false)):
		active_account = payload
		print("[HolonetClient] authenticated user=%s heroes=%d" % [payload.get("username", ""), (payload.get("heroes", []) as Array).size()])
	login_completed.emit(payload)


@rpc("any_peer", "reliable")
func rpc_create_hero(hero_name: String, archetype: String, kyber_id: String, attributes: Dictionary = {}, appearance: Dictionary = {}, preset_id: String = "", model_path: String = "") -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _peer_sessions.has(sender):
		rpc_heroes_updated.rpc_id(sender, [], "Sign in first")
		return
	var uname: String = str(_peer_sessions[sender]["username"])
	var res: Dictionary = _server_store.create_locked_hero(uname, hero_name, archetype, kyber_id, attributes, appearance, preset_id, model_path)
	if bool(res["ok"]):
		rpc_heroes_updated.rpc_id(sender, res["heroes"], "")
	else:
		rpc_heroes_updated.rpc_id(sender, _server_store.get_heroes(uname), str(res["error"]))


@rpc("any_peer", "reliable")
func rpc_save_hero_progress(hero_id: String, delta: Dictionary) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _peer_sessions.has(sender):
		return
	var uname: String = str(_peer_sessions[sender]["username"])
	_server_store.save_hero_progress(uname, hero_id, delta)


@rpc("any_peer", "reliable")
func rpc_heroes_updated(heroes: Array, err: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if active_account.has("username"):
		active_account["heroes"] = heroes
	heroes_updated.emit(heroes, err)


func _find_hero_for_peer(sender: int, hero_id: String) -> Dictionary:
	if not _peer_sessions.has(sender):
		return {}
	var uname: String = str(_peer_sessions[sender]["username"])
	var heroes: Array = _server_store.get_heroes(uname)
	for h in heroes:
		if str((h as Dictionary).get("hero_id", "")) == hero_id:
			return h
	return {}


@rpc("any_peer", "reliable")
func rpc_create_room(hero_id: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var hero: Dictionary = _find_hero_for_peer(sender, hero_id)
	if hero.is_empty():
		rpc_room_error.rpc_id(sender, "Select a valid hero first")
		return
	_peer_sessions[sender]["hero"] = hero
	var res: Dictionary = _room_mgr.create_room(sender, str(_peer_sessions[sender]["username"]), hero)
	if not bool(res.get("ok", false)):
		rpc_room_error.rpc_id(sender, str(res.get("error", "Could not create room")))
		return
	print("[HolonetServer] room_created code=%s host=%d" % [res["code"], sender])
	rpc_room_entered.rpc_id(sender, res["room"])


@rpc("any_peer", "reliable")
func rpc_join_room(invite_code: String, hero_id: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var hero: Dictionary = _find_hero_for_peer(sender, hero_id)
	if hero.is_empty():
		rpc_room_error.rpc_id(sender, "Select a valid hero first")
		return
	_peer_sessions[sender]["hero"] = hero
	var res: Dictionary = _room_mgr.join_room(invite_code, sender, str(_peer_sessions[sender]["username"]), hero)
	if not bool(res["ok"]):
		rpc_room_error.rpc_id(sender, str(res["error"]))
		return
	var room_info: Dictionary = res["room"]
	print("[HolonetServer] room_joined code=%s peer=%d" % [res["code"], sender])
	rpc_room_entered.rpc_id(sender, room_info)
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_peer_spawned.rpc_id(pid, sender, hero)


@rpc("any_peer", "reliable")
func rpc_room_error(message: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	room_error.emit(message)


@rpc("any_peer", "reliable")
func rpc_room_entered(room_info: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	current_room_code = str(room_info.get("code", ""))
	current_room_peers.clear()
	current_moved_objects = (room_info.get("moved_objects", {}) as Dictionary).duplicate(true)
	sliced_targets = (room_info.get("sliced_targets", {}) as Dictionary).duplicate(true)
	shared_missions = (room_info.get("shared_missions", []) as Array).duplicate(true)
	var my_id: int = multiplayer.get_unique_id()
	for entry in (room_info.get("peers", []) as Array):
		var pid: int = int(entry["peer_id"])
		var hdata: Dictionary = entry["hero"]
		if pid == my_id:
			active_hero = hdata.duplicate(true)
		else:
			current_room_peers[pid] = hdata.duplicate(true)
	print("[HolonetClient] room_entered code=%s peers=%d" % [current_room_code, current_room_peers.size() + 1])
	_emit_session_hud()
	room_entered.emit(room_info)


@rpc("any_peer", "reliable")
func rpc_peer_spawned(peer_id: int, hero_data: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	current_room_peers[peer_id] = hero_data.duplicate(true)
	_emit_session_hud()
	peer_joined_room.emit(peer_id, hero_data)


@rpc("any_peer", "reliable")
func rpc_peer_despawned(peer_id: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	current_room_peers.erase(peer_id)
	_emit_session_hud()
	peer_left_room.emit(peer_id)


@rpc("any_peer", "unreliable_ordered")
func rpc_sync_state(pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, blocking: bool, downed: bool, hp: float) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_relay_state.rpc_id(pid, sender, pos, yaw, pitch, loco, weap, ignited, blocking, downed, hp)


@rpc("any_peer", "unreliable_ordered")
func rpc_relay_state(peer_id: int, pos: Vector3, yaw: float, pitch: float, loco: StringName, weap: int, ignited: bool, blocking: bool, downed: bool, hp: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	peer_state_received.emit(peer_id, pos, yaw, pitch, loco, weap, ignited, blocking, downed, hp)


@rpc("any_peer", "reliable")
func rpc_combat_event(action_name: StringName, origin: Vector3, dir: Vector3) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_relay_combat.rpc_id(pid, sender, action_name, origin, dir)


@rpc("any_peer", "reliable")
func rpc_relay_combat(peer_id: int, action_name: StringName, origin: Vector3, dir: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	peer_combat_received.emit(peer_id, action_name, origin, dir)


@rpc("any_peer", "reliable")
func rpc_revive_peer(target_peer_id: int) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		var room_peers: PackedInt32Array = _room_mgr.get_room_peers(sender, true)
		if room_peers.has(target_peer_id):
			rpc_peer_revived.rpc_id(target_peer_id)


@rpc("any_peer", "reliable")
func rpc_peer_revived() -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	local_revived.emit()


@rpc("any_peer", "call_remote", "unreliable", 1)
func rpc_voice_packet(pcm_bytes: PackedByteArray, spatial_mode: bool, world_pos: Vector3) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_relay_voice.rpc_id(pid, sender, pcm_bytes, spatial_mode, world_pos)


@rpc("any_peer", "call_remote", "unreliable", 1)
func rpc_relay_voice(peer_id: int, pcm_bytes: PackedByteArray, spatial_mode: bool, world_pos: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	voice_packet_received.emit(peer_id, pcm_bytes, spatial_mode, world_pos)


@rpc("any_peer", "reliable")
func rpc_save_blueprint(bp_dict: Dictionary, hero_id: String = "") -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _peer_sessions.has(sender):
		rpc_blueprints_updated.rpc_id(sender, [], "Sign in first")
		return
	var uname: String = str(_peer_sessions[sender]["username"])
	var res: Dictionary = _server_store.save_blueprint(uname, bp_dict, hero_id)
	rpc_blueprints_updated.rpc_id(sender, res.get("blueprints", _server_store.get_blueprints(uname, hero_id)), str(res.get("error", "")))


@rpc("any_peer", "reliable")
func rpc_delete_blueprint(bp_id: String, hero_id: String = "") -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _peer_sessions.has(sender):
		return
	var uname: String = str(_peer_sessions[sender]["username"])
	var res: Dictionary = _server_store.delete_blueprint(uname, bp_id, hero_id)
	rpc_blueprints_updated.rpc_id(sender, res.get("blueprints", []), str(res.get("error", "")))


@rpc("any_peer", "reliable")
func rpc_blueprints_updated(bps: Array, err: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if not active_hero.is_empty():
		active_hero["blueprints"] = bps.duplicate(true)
	elif active_account.has("username"):
		active_account["blueprints"] = bps
	blueprints_updated.emit(bps, err)


@rpc("any_peer", "reliable")
func rpc_claim_ship_seat(ship_id: String, seat_kind: String, seat_idx: int) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.claim_ship_seat(sender, ship_id, seat_kind, seat_idx)
	var crew: Dictionary = res.get("crew", {})
	for pid in _room_mgr.get_room_peers(sender, false):
		rpc_ship_crew_updated.rpc_id(pid, crew)


@rpc("any_peer", "reliable")
func rpc_ship_crew_updated(crew: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	current_ship_crew = crew.duplicate(true)
	ship_crew_updated.emit(current_ship_crew)


@rpc("any_peer", "unreliable_ordered")
func rpc_ship_state_sync(pos: Vector3, rot: Quaternion, vel: Vector3, throttle: float, sfoils: bool) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_ship_state_relay.rpc_id(pid, pos, rot, vel, throttle, sfoils)


@rpc("any_peer", "unreliable_ordered")
func rpc_ship_state_relay(pos: Vector3, rot: Quaternion, vel: Vector3, throttle: float, sfoils: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	ship_state_received.emit(pos, rot, vel, throttle, sfoils)


@rpc("any_peer", "unreliable_ordered")
func rpc_turret_aim_sync(seat_idx: int, yaw: float, pitch: float) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_turret_aim_relay.rpc_id(pid, sender, seat_idx, yaw, pitch)


@rpc("any_peer", "unreliable_ordered")
func rpc_turret_aim_relay(peer_id: int, seat_idx: int, yaw: float, pitch: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	turret_aim_received.emit(peer_id, seat_idx, yaw, pitch)


@rpc("any_peer", "reliable")
func rpc_turret_fire(seat_idx: int, origin: Vector3, dir: Vector3) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_turret_fire_relay.rpc_id(pid, sender, seat_idx, origin, dir)


@rpc("any_peer", "reliable")
func rpc_turret_fire_relay(peer_id: int, seat_idx: int, origin: Vector3, dir: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	turret_fire_received.emit(peer_id, seat_idx, origin, dir)


@rpc("any_peer", "reliable")
func rpc_drop_world_item(item_data: Dictionary, world_pos: Vector3) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.register_world_drop(sender, item_data, world_pos)
	if not bool(res["ok"]):
		return
	var pid_str: String = str(res["pickup_id"])
	for pid in _room_mgr.get_room_peers(sender, false):
		rpc_world_item_spawned.rpc_id(pid, pid_str, res["item_data"], world_pos)


@rpc("any_peer", "reliable")
func rpc_world_item_spawned(pickup_id: String, item_data: Dictionary, world_pos: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	world_item_spawned.emit(pickup_id, item_data, world_pos)


@rpc("any_peer", "reliable")
func rpc_claim_world_item(pickup_id: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.claim_world_drop(sender, pickup_id)
	if not bool(res["ok"]):
		return
	for pid in _room_mgr.get_room_peers(sender, false):
		rpc_world_item_claimed.rpc_id(pid, pickup_id, sender, res["item_data"])


@rpc("any_peer", "reliable")
func rpc_world_item_claimed(pickup_id: String, claimer_peer_id: int, item_data: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	world_item_claimed.emit(pickup_id, claimer_peer_id, item_data)


@rpc("any_peer", "reliable")
func rpc_place_structure(planet_id: String, piece_dict: Dictionary) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.record_placed_structure(sender, planet_id, piece_dict)
	if not bool(res.get("ok", false)):
		return
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_structure_placed.rpc_id(pid, planet_id, res["piece"])


@rpc("any_peer", "reliable")
func rpc_structure_placed(planet_id: String, piece_dict: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	remote_structure_placed.emit(planet_id, piece_dict)


@rpc("any_peer", "reliable")
func rpc_remove_structure(planet_id: String, piece_id: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_room_mgr.remove_placed_structure(sender, planet_id, piece_id)
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_structure_removed.rpc_id(pid, planet_id, piece_id)


@rpc("any_peer", "reliable")
func rpc_structure_removed(planet_id: String, piece_id: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	remote_structure_removed.emit(planet_id, piece_id)


@rpc("any_peer", "unreliable_ordered")
func rpc_sync_object_transform(object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		_room_mgr.record_object_transform(sender, object_id, pos, rot, lin_vel)
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_relay_object_transform.rpc_id(pid, sender, object_id, pos, rot, lin_vel)


@rpc("any_peer", "reliable")
func rpc_sync_object_transform_reliable(object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3) -> void:
	if is_server_mode and multiplayer.is_server():
		var sender: int = multiplayer.get_remote_sender_id()
		_room_mgr.record_object_transform(sender, object_id, pos, rot, lin_vel)
		for pid in _room_mgr.get_room_peers(sender, true):
			rpc_relay_object_transform_reliable.rpc_id(pid, sender, object_id, pos, rot, lin_vel)


@rpc("any_peer", "unreliable_ordered")
func rpc_relay_object_transform(peer_id: int, object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	object_transform_received.emit(peer_id, object_id, pos, rot, lin_vel)


@rpc("any_peer", "reliable")
func rpc_relay_object_transform_reliable(peer_id: int, object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	object_transform_received.emit(peer_id, object_id, pos, rot, lin_vel)


@rpc("any_peer", "reliable")
func rpc_sync_appearance(appearance: Dictionary, kyber_id: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not _peer_sessions.has(sender):
		return
	var cleaned: Dictionary = HeroAppearance.sanitize(appearance, kyber_id)
	var clean_k: String = str(cleaned["kyber_id"])
	if _peer_sessions[sender].has("hero") and _peer_sessions[sender]["hero"] is Dictionary:
		(_peer_sessions[sender]["hero"] as Dictionary)["appearance"] = cleaned
		(_peer_sessions[sender]["hero"] as Dictionary)["kyber_id"] = clean_k
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_peer_appearance.rpc_id(pid, sender, cleaned, clean_k)


@rpc("any_peer", "reliable")
func rpc_peer_appearance(peer_id: int, appearance: Dictionary, kyber_id: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	if current_room_peers.has(peer_id):
		current_room_peers[peer_id]["appearance"] = appearance.duplicate(true)
		current_room_peers[peer_id]["kyber_id"] = kyber_id
	peer_appearance_received.emit(peer_id, appearance, kyber_id)


func is_target_sliced(target_id: String) -> bool:
	return sliced_targets.has(target_id)


func broadcast_slice_success(target_id: String, ship_id: String, subsystem: String) -> void:
	if target_id == "":
		return
	var local_peer: int = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	sliced_targets[target_id] = {
		"target_id": target_id,
		"ship_id": ship_id,
		"subsystem": subsystem,
		"slicer_peer_id": local_peer,
	}
	slicing_target_disabled.emit(target_id, ship_id, subsystem, local_peer)
	GameEvents.slicing_target_disabled.emit(target_id, ship_id, subsystem)
	if is_online_coop():
		rpc_slice_target_success.rpc_id(1, target_id, ship_id, subsystem)


@rpc("any_peer", "reliable")
func rpc_slice_target_success(target_id: String, ship_id: String, subsystem: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.record_sliced_target(sender, target_id, ship_id, subsystem)
	if not bool(res.get("ok", false)):
		return
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_relay_slice_target_success.rpc_id(pid, sender, target_id, ship_id, subsystem)


@rpc("any_peer", "reliable")
func rpc_relay_slice_target_success(slicer_peer_id: int, target_id: String, ship_id: String, subsystem: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	sliced_targets[target_id] = {
		"target_id": target_id,
		"ship_id": ship_id,
		"subsystem": subsystem,
		"slicer_peer_id": slicer_peer_id,
	}
	slicing_target_disabled.emit(target_id, ship_id, subsystem, slicer_peer_id)
	GameEvents.slicing_target_disabled.emit(target_id, ship_id, subsystem)


func broadcast_mission_accept(mission_dict: Dictionary) -> void:
	if mission_dict.is_empty():
		return
	var mid: String = str(mission_dict.get("mission_id", ""))
	if mid != "":
		var exists := false
		for em in shared_missions:
			if em is Dictionary and str((em as Dictionary).get("mission_id", "")) == mid:
				exists = true
				break
		if not exists:
			shared_missions.append(mission_dict.duplicate(true))
	if is_online_coop():
		rpc_mission_accept.rpc_id(1, mission_dict)


func broadcast_mission_progress(mission_id: String, step_idx: int, progress: int) -> void:
	if mission_id == "":
		return
	for i in shared_missions.size():
		var m: Dictionary = shared_missions[i]
		if str(m.get("mission_id", "")) != mission_id:
			continue
		var steps: Array = m.get("steps", [])
		if step_idx >= 0 and step_idx < steps.size():
			var sd: Dictionary = steps[step_idx]
			sd["progress"] = maxi(int(sd.get("progress", 0)), clampi(progress, 0, int(sd.get("target", 1))))
			steps[step_idx] = sd
			m["steps"] = steps
			shared_missions[i] = m
		break
	if is_online_coop():
		rpc_mission_progress.rpc_id(1, mission_id, step_idx, progress)


func broadcast_mission_complete(mission_id: String) -> void:
	if mission_id == "":
		return
	for i in range(shared_missions.size() - 1, -1, -1):
		if str((shared_missions[i] as Dictionary).get("mission_id", "")) == mission_id:
			shared_missions.remove_at(i)
	if is_online_coop():
		rpc_mission_complete.rpc_id(1, mission_id)


@rpc("any_peer", "reliable")
func rpc_mission_accept(mission_dict: Dictionary) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.record_shared_mission_accept(sender, mission_dict)
	if not bool(res.get("ok", false)):
		return
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_relay_mission_accept.rpc_id(pid, sender, res["mission"])


@rpc("any_peer", "reliable")
func rpc_relay_mission_accept(sender_peer_id: int, mission_dict: Dictionary) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	shared_missions.append(mission_dict.duplicate(true))
	mission_synced.emit("accept", {"mission": mission_dict}, sender_peer_id)


@rpc("any_peer", "reliable")
func rpc_mission_progress(mission_id: String, step_idx: int, progress: int) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.record_shared_mission_progress(sender, mission_id, step_idx, progress)
	if not bool(res.get("ok", false)):
		return
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_relay_mission_progress.rpc_id(pid, sender, mission_id, step_idx, int(res["progress"]))


@rpc("any_peer", "reliable")
func rpc_relay_mission_progress(sender_peer_id: int, mission_id: String, step_idx: int, progress: int) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	mission_synced.emit("progress", {"mission_id": mission_id, "step_idx": step_idx, "progress": progress}, sender_peer_id)


@rpc("any_peer", "reliable")
func rpc_mission_complete(mission_id: String) -> void:
	if not is_server_mode or not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var res: Dictionary = _room_mgr.record_shared_mission_complete(sender, mission_id)
	if not bool(res.get("ok", false)):
		return
	for pid in _room_mgr.get_room_peers(sender, true):
		rpc_relay_mission_complete.rpc_id(pid, sender, mission_id)


@rpc("any_peer", "reliable")
func rpc_relay_mission_complete(sender_peer_id: int, mission_id: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	for i in range(shared_missions.size() - 1, -1, -1):
		if str((shared_missions[i] as Dictionary).get("mission_id", "")) == mission_id:
			shared_missions.remove_at(i)
	mission_synced.emit("complete", {"mission_id": mission_id}, sender_peer_id)
