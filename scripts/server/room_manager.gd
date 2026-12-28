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


func create_room(host_peer_id: int, host_username: String, hero_data: Dictionary) -> Dictionary:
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


func get_room_count() -> int:
	return _rooms.size()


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
	}
