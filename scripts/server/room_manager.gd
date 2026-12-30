class_name RoomManager
extends RefCounted

# Manages isolated 2-8 player Co-op Galaxy Sessions with 6-character invite codes (e.g. WLD-482).

const MAX_PLAYERS_PER_ROOM: int = 8
const PREFIXES: PackedStringArray = ["WLD", "KSR", "MOS", "KYB", "IGN", "VIR", "OUT", "BES"]

var _rooms: Dictionary[String, Dictionary] = {}
var _peer_to_room: Dictionary[int, String] = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func _generate_code() -> String:
	for _attempt in 64:
		var prefix: String = PREFIXES[_rng.randi_range(0, PREFIXES.size() - 1)]
		var num: int = _rng.randi_range(100, 999)
		var code: String = "%s-%d" % [prefix, num]
		if not _rooms.has(code):
			return code
	return "WLD-%d" % (_rng.randi_range(1000, 9999))


func is_hero_active_in_any_room(hero_id: String, exclude_peer_id: int = -1) -> bool:
	if hero_id == "":
		return false
	for room_var in _rooms.values():
		var room: Dictionary = room_var
		var peers: Dictionary = room.get("peers", {})
		for pid in peers.keys():
			if int(pid) == exclude_peer_id:
				continue
			var entry: Dictionary = peers[pid]
			var h: Dictionary = entry.get("hero", {})
			if str(h.get("hero_id", "")) == hero_id:
				return true
	return false


func create_room(host_peer_id: int, host_username: String, hero_data: Dictionary) -> Dictionary:
	var hid: String = str(hero_data.get("hero_id", ""))
	if hid != "" and is_hero_active_in_any_room(hid, host_peer_id):
		return {"ok": false, "error": "This hero is already active in another Co-op session."}
	if _peer_to_room.has(host_peer_id):
		leave_room(host_peer_id)
	var code: String = _generate_code()
	var room := {
		"code": code,
		"host_peer_id": host_peer_id,
		"planet": "Kessara",
		"peers": {
			host_peer_id: {
				"peer_id": host_peer_id,
				"username": host_username,
				"hero": hero_data.duplicate(true),
			}
		},
		"ship_crew": {
			"ship_id": "",
			"pilot_peer_id": -1,
			"turrets": {},
		},
		"world_drops": {},
		"structures": {},
		"moved_objects": {},
		"sliced_targets": {},
		"shared_missions": [],
	}
	_rooms[code] = room
	_peer_to_room[host_peer_id] = code
	return {"ok": true, "code": code, "room": _public_room_info(room), "error": ""}


func join_room(code_raw: String, peer_id: int, username: String, hero_data: Dictionary) -> Dictionary:
	var code: String = code_raw.strip_edges().to_upper()
	if not _rooms.has(code):
		return {"ok": false, "error": "Galaxy invite code '%s' not found" % code}
	var room: Dictionary = _rooms[code]
	var peers: Dictionary = room["peers"]
	if peers.size() >= MAX_PLAYERS_PER_ROOM:
		return {"ok": false, "error": "Galaxy room '%s' is full (%d/%d)" % [code, peers.size(), MAX_PLAYERS_PER_ROOM]}
	var hid: String = str(hero_data.get("hero_id", ""))
	if hid != "" and is_hero_active_in_any_room(hid, peer_id):
		return {"ok": false, "error": "This hero is already active in another Co-op session."}
	if _peer_to_room.has(peer_id):
		leave_room(peer_id)
	peers[peer_id] = {
		"peer_id": peer_id,
		"username": username,
		"hero": hero_data.duplicate(true),
	}
	room["peers"] = peers
	_rooms[code] = room
	_peer_to_room[peer_id] = code
	return {"ok": true, "code": code, "room": _public_room_info(room), "error": ""}


func leave_room(peer_id: int) -> Dictionary:
	release_ship_seat(peer_id)
	if not _peer_to_room.has(peer_id):
		return {"was_in_room": false, "code": "", "remaining_peers": PackedInt32Array()}
	var code: String = _peer_to_room[peer_id]
	_peer_to_room.erase(peer_id)
	if not _rooms.has(code):
		return {"was_in_room": true, "code": code, "remaining_peers": PackedInt32Array()}
	var room: Dictionary = _rooms[code]
	var peers: Dictionary = room["peers"]
	peers.erase(peer_id)
	var remaining := PackedInt32Array()
	for pid in peers.keys():
		remaining.append(int(pid))
	if remaining.is_empty():
		_rooms.erase(code)
	else:
		room["peers"] = peers
		if int(room["host_peer_id"]) == peer_id:
			room["host_peer_id"] = remaining[0]
		_rooms[code] = room
	return {"was_in_room": true, "code": code, "remaining_peers": remaining}


func get_room_code(peer_id: int) -> String:
	return _peer_to_room.get(peer_id, "")


func get_room_peers(peer_id: int, exclude_self: bool = true) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not _peer_to_room.has(peer_id):
		return out
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return out
	var room: Dictionary = _rooms[code]
	var peers: Dictionary = room["peers"]
	for pid in peers.keys():
		var ipid: int = int(pid)
		if exclude_self and ipid == peer_id:
			continue
		out.append(ipid)
	return out


func get_room_by_peer(peer_id: int) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {}
	return _public_room_info(_rooms[code])


func claim_ship_seat(peer_id: int, ship_id: String, seat_kind: String, seat_idx: int = -1) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {"ok": false, "error": "Not in a room", "crew": {}}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false, "error": "Room not found", "crew": {}}
	var room: Dictionary = _rooms[code]
	var crew: Dictionary = room.get("ship_crew", {"ship_id": "", "pilot_peer_id": -1, "turrets": {}})
	var turrets: Dictionary = crew.get("turrets", {})

	if seat_kind == "pilot":
		var cur_pilot: int = int(crew.get("pilot_peer_id", -1))
		if cur_pilot != -1 and cur_pilot != peer_id:
			return {"ok": false, "error": "Pilot seat already occupied", "crew": crew.duplicate(true)}
		# Remove peer from any turret seat they previously held
		for k in turrets.keys():
			if int(turrets[k]) == peer_id:
				turrets.erase(k)
		if str(crew.get("ship_id", "")) != ship_id and ship_id != "":
			turrets.clear()
		crew["ship_id"] = ship_id
		crew["pilot_peer_id"] = peer_id
		crew["turrets"] = turrets
		room["ship_crew"] = crew
		_rooms[code] = room
		return {"ok": true, "error": "", "crew": crew.duplicate(true)}

	if seat_kind == "turret":
		var active_ship_id: String = str(crew.get("ship_id", ""))
		if active_ship_id == "":
			active_ship_id = ship_id
			crew["ship_id"] = active_ship_id
		var spec: Dictionary = ShipCatalog.get_spec(active_ship_id)
		var tlist: Array = spec.get("turret_seats", [])
		if tlist.is_empty():
			return {"ok": false, "error": "This ship has no turret stations", "crew": crew.duplicate(true)}
		if seat_idx < 0 or seat_idx >= tlist.size():
			return {"ok": false, "error": "Invalid turret seat index", "crew": crew.duplicate(true)}
		var occupant: int = int(turrets.get(seat_idx, -1))
		if occupant != -1 and occupant != peer_id:
			return {"ok": false, "error": "Turret seat already occupied", "crew": crew.duplicate(true)}
		# Release previous seat held by this peer
		if int(crew.get("pilot_peer_id", -1)) == peer_id:
			crew["pilot_peer_id"] = -1
		for k in turrets.keys():
			if int(turrets[k]) == peer_id:
				turrets.erase(k)
		turrets[seat_idx] = peer_id
		crew["turrets"] = turrets
		room["ship_crew"] = crew
		_rooms[code] = room
		return {"ok": true, "error": "", "crew": crew.duplicate(true)}

	return {"ok": false, "error": "Unknown seat kind", "crew": crew.duplicate(true)}


func release_ship_seat(peer_id: int) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {}
	var room: Dictionary = _rooms[code]
	var crew: Dictionary = room.get("ship_crew", {"ship_id": "", "pilot_peer_id": -1, "turrets": {}})
	var changed: bool = false
	if int(crew.get("pilot_peer_id", -1)) == peer_id:
		crew["pilot_peer_id"] = -1
		changed = true
	var turrets: Dictionary = crew.get("turrets", {})
	for k in turrets.keys():
		if int(turrets[k]) == peer_id:
			turrets.erase(k)
			changed = true
	if changed:
		crew["turrets"] = turrets
		room["ship_crew"] = crew
		_rooms[code] = room
	return crew.duplicate(true)


func get_room_count() -> int:
	return _rooms.size()


func register_world_drop(peer_id: int, item_data: Dictionary, world_pos: Vector3) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {"ok": false, "error": "Not in a room", "pickup_id": ""}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false, "error": "Room not found", "pickup_id": ""}
	var room: Dictionary = _rooms[code]
	var drops: Dictionary = room.get("world_drops", {})
	var pid: String = "drop_%d_%d" % [int(Time.get_unix_time_from_system()), _rng.randi_range(1000, 9999)]
	drops[pid] = {
		"pickup_id": pid,
		"item_data": item_data.duplicate(true),
		"world_pos": world_pos,
		"owner_peer": peer_id,
	}
	room["world_drops"] = drops
	_rooms[code] = room
	return {"ok": true, "error": "", "pickup_id": pid, "item_data": item_data.duplicate(true), "world_pos": world_pos}


func claim_world_drop(peer_id: int, pickup_id: String) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {"ok": false, "error": "Not in a room", "item_data": {}}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false, "error": "Room not found", "item_data": {}}
	var room: Dictionary = _rooms[code]
	var drops: Dictionary = room.get("world_drops", {})
	if not drops.has(pickup_id):
		return {"ok": false, "error": "Already claimed", "item_data": {}}
	var rec: Dictionary = drops[pickup_id]
	drops.erase(pickup_id)
	room["world_drops"] = drops
	_rooms[code] = room
	return {"ok": true, "error": "", "pickup_id": pickup_id, "item_data": (rec["item_data"] as Dictionary).duplicate(true)}


func record_placed_structure(peer_id: int, planet_id: String, piece_dict: Dictionary) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	var room: Dictionary = _rooms[code]
	var structs: Dictionary = room.get("structures", {})
	var plist: Array = structs.get(planet_id, [])
	plist.append(piece_dict.duplicate(true))
	structs[planet_id] = plist
	room["structures"] = structs
	_rooms[code] = room
	return {"ok": true, "planet_id": planet_id, "piece": piece_dict.duplicate(true)}


func remove_placed_structure(peer_id: int, planet_id: String, piece_id: String) -> Dictionary:
	if not _peer_to_room.has(peer_id):
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	var room: Dictionary = _rooms[code]
	var structs: Dictionary = room.get("structures", {})
	var plist: Array = structs.get(planet_id, [])
	for i in range(plist.size() - 1, -1, -1):
		if str((plist[i] as Dictionary).get("piece_id", "")) == piece_id:
			plist.remove_at(i)
	structs[planet_id] = plist
	room["structures"] = structs
	_rooms[code] = room
	return {"ok": true, "planet_id": planet_id, "piece_id": piece_id}


func record_object_transform(peer_id: int, object_id: String, pos: Vector3, rot: Quaternion, lin_vel: Vector3) -> Dictionary:
	if not _peer_to_room.has(peer_id) or object_id == "":
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false}
	var room: Dictionary = _rooms[code]
	var objs: Dictionary = room.get("moved_objects", {})
	if not objs.has(object_id) and objs.size() >= 128:
		var first_key: String = str(objs.keys()[0])
		objs.erase(first_key)
	objs[object_id] = {
		"pos": pos,
		"rot": rot,
		"vel": lin_vel,
		"peer_id": peer_id,
	}
	room["moved_objects"] = objs
	_rooms[code] = room
	return {"ok": true, "object_id": object_id}


func record_sliced_target(peer_id: int, target_id: String, ship_id: String, subsystem: String) -> Dictionary:
	if not _peer_to_room.has(peer_id) or target_id == "":
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false}
	var room: Dictionary = _rooms[code]
	var sliced: Dictionary = room.get("sliced_targets", {})
	var rec := {
		"target_id": target_id,
		"ship_id": ship_id,
		"subsystem": subsystem,
		"slicer_peer_id": peer_id,
	}
	sliced[target_id] = rec
	room["sliced_targets"] = sliced
	_rooms[code] = room
	return {"ok": true, "record": rec}


func record_shared_mission_accept(peer_id: int, mission_dict: Dictionary) -> Dictionary:
	if not _peer_to_room.has(peer_id) or mission_dict.is_empty():
		return {"ok": false}
	var mid: String = str(mission_dict.get("mission_id", ""))
	if mid == "":
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false}
	var room: Dictionary = _rooms[code]
	var sm: Array = room.get("shared_missions", [])
	for existing in sm:
		if existing is Dictionary and str((existing as Dictionary).get("mission_id", "")) == mid:
			return {"ok": false, "reason": "already_shared"}
	var rec: Dictionary = mission_dict.duplicate(true)
	sm.append(rec)
	room["shared_missions"] = sm
	_rooms[code] = room
	return {"ok": true, "mission": rec}


func record_shared_mission_progress(peer_id: int, mission_id: String, step_idx: int, progress: int) -> Dictionary:
	if not _peer_to_room.has(peer_id) or mission_id == "":
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false}
	var room: Dictionary = _rooms[code]
	var sm: Array = room.get("shared_missions", [])
	for i in sm.size():
		var m: Dictionary = sm[i]
		if str(m.get("mission_id", "")) != mission_id:
			continue
		var steps: Array = m.get("steps", [])
		if step_idx >= 0 and step_idx < steps.size():
			var sd: Dictionary = steps[step_idx]
			sd["progress"] = maxi(int(sd.get("progress", 0)), clampi(progress, 0, int(sd.get("target", 1))))
			steps[step_idx] = sd
			m["steps"] = steps
			sm[i] = m
			room["shared_missions"] = sm
			_rooms[code] = room
			return {"ok": true, "mission_id": mission_id, "step_idx": step_idx, "progress": int(sd["progress"])}
	return {"ok": false}


func record_shared_mission_complete(peer_id: int, mission_id: String) -> Dictionary:
	if not _peer_to_room.has(peer_id) or mission_id == "":
		return {"ok": false}
	var code: String = _peer_to_room[peer_id]
	if not _rooms.has(code):
		return {"ok": false}
	var room: Dictionary = _rooms[code]
	var sm: Array = room.get("shared_missions", [])
	for i in range(sm.size() - 1, -1, -1):
		if str((sm[i] as Dictionary).get("mission_id", "")) == mission_id:
			sm.remove_at(i)
			room["shared_missions"] = sm
			_rooms[code] = room
			return {"ok": true, "mission_id": mission_id}
	return {"ok": false}


func _public_room_info(room: Dictionary) -> Dictionary:
	var peer_list: Array = []
	var peers: Dictionary = room["peers"]
	for entry in peers.values():
		peer_list.append({
			"peer_id": int(entry["peer_id"]),
			"username": str(entry["username"]),
			"hero": (entry["hero"] as Dictionary).duplicate(true),
		})
	return {
		"code": str(room["code"]),
		"host_peer_id": int(room["host_peer_id"]),
		"planet": str(room["planet"]),
		"peers": peer_list,
		"ship_crew": (room.get("ship_crew", {"ship_id": "", "pilot_peer_id": -1, "turrets": {}}) as Dictionary).duplicate(true),
		"moved_objects": (room.get("moved_objects", {}) as Dictionary).duplicate(true),
		"sliced_targets": (room.get("sliced_targets", {}) as Dictionary).duplicate(true),
		"shared_missions": (room.get("shared_missions", []) as Array).duplicate(true),
	}
