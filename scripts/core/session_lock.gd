class_name SessionLock
extends RefCounted

# Cross-process same-hero lock preventing the same hero_id from being loaded
# simultaneously in multiple Solo/Co-op windows or processes.
# Lock files live at user://locks/hero_<hero_id>.lock with JSON {pid, ts, hero_id}.
# Locks older than STALE_SECONDS (20s) are considered stale and reclaimed safely.

const LOCK_DIR: String = "user://locks"
const STALE_SECONDS: float = 20.0
const HEARTBEAT_SECONDS: float = 5.0


static func _now(now_ts: float) -> float:
	return now_ts if now_ts >= 0.0 else float(Time.get_unix_time_from_system())


static func _pid(self_pid: int) -> int:
	return self_pid if self_pid >= 0 else OS.get_process_id()


static func _sanitize_id(hero_id: String) -> String:
	var out: String = ""
	for i in hero_id.length():
		var ch: String = hero_id[i]
		var code: int = ch.unicode_at(0)
		if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	return out if out != "" else "unknown"


static func lock_path(hero_id: String, dir_path: String = LOCK_DIR) -> String:
	return "%s/hero_%s.lock" % [dir_path.trim_suffix("/"), _sanitize_id(hero_id)]


static func _ensure_dir(dir_path: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


static func _read_lock(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func _write_lock(path: String, hero_id: String, pid: int, ts: float) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({
		"hero_id": hero_id,
		"pid": pid,
		"ts": ts,
	}))
	f.flush()
	f.close()
	return true


static func is_locked(hero_id: String, now_ts: float = -1.0, self_pid: int = -1, dir_path: String = LOCK_DIR) -> Dictionary:
	if hero_id.strip_edges() == "":
		return {"locked": false, "pid": -1, "ts": 0.0, "stale": false}
	var path: String = lock_path(hero_id, dir_path)
	var data: Dictionary = _read_lock(path)
	if data.is_empty():
		return {"locked": false, "pid": -1, "ts": 0.0, "stale": false}
	var now: float = _now(now_ts)
	var cur_pid: int = _pid(self_pid)
	var lock_pid: int = int(data.get("pid", -1))
	var lock_ts: float = float(data.get("ts", 0.0))
	var age: float = now - lock_ts
	var is_stale: bool = (age > STALE_SECONDS)
	var active_other: bool = (not is_stale) and (lock_pid != cur_pid)
	return {
		"locked": active_other,
		"pid": lock_pid,
		"ts": lock_ts,
		"stale": is_stale,
	}


static func acquire(hero_id: String, now_ts: float = -1.0, self_pid: int = -1, dir_path: String = LOCK_DIR) -> Dictionary:
	if hero_id.strip_edges() == "":
		return {"ok": false, "error": "This hero could not be loaded. Pick the hero again.", "pid": -1, "path": ""}
	_ensure_dir(dir_path)
	var path: String = lock_path(hero_id, dir_path)
	var now: float = _now(now_ts)
	var cur_pid: int = _pid(self_pid)
	var state: Dictionary = is_locked(hero_id, now, cur_pid, dir_path)
	if bool(state["locked"]):
		return {
			"ok": false,
			"error": "This hero is already active in another game window. Close that window first, or pick another hero.",
			"pid": int(state["pid"]),
			"path": path,
		}
	var wrote: bool = _write_lock(path, hero_id, cur_pid, now)
	if not wrote:
		return {
			"ok": false,
			"error": "The game could not save to your disk. Check that there is free space, then try again.",
			"pid": cur_pid,
			"path": path,
		}
	return {"ok": true, "error": "", "pid": cur_pid, "path": path}


static func heartbeat(hero_id: String, now_ts: float = -1.0, self_pid: int = -1, dir_path: String = LOCK_DIR) -> bool:
	if hero_id.strip_edges() == "":
		return false
	var path: String = lock_path(hero_id, dir_path)
	var cur_pid: int = _pid(self_pid)
	var existing: Dictionary = _read_lock(path)
	if not existing.is_empty() and int(existing.get("pid", cur_pid)) != cur_pid:
		return false
	_ensure_dir(dir_path)
	return _write_lock(path, hero_id, cur_pid, _now(now_ts))


static func release(hero_id: String, self_pid: int = -1, dir_path: String = LOCK_DIR) -> bool:
	if hero_id.strip_edges() == "":
		return false
	var path: String = lock_path(hero_id, dir_path)
	if not FileAccess.file_exists(path):
		return false
	var cur_pid: int = _pid(self_pid)
	var existing: Dictionary = _read_lock(path)
	if not existing.is_empty() and int(existing.get("pid", cur_pid)) != cur_pid:
		return false
	var abs_path: String = ProjectSettings.globalize_path(path)
	return DirAccess.remove_absolute(abs_path) == OK
