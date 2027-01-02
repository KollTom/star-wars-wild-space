class_name TeamMission
extends Node

# Co-op: every player has missions of their own, and the group can have ONE team mission besides.
#
# - Any player sets it at the Mission Table, if every player has unlocked it (or has done it before).
# - It is an ordinary active mission in everyone's list, with its own progress and its own reward to collect.
#   Whoever did a one-time mission before joins as a helper ("coop_helper"): no reward, nothing left to do for them.
# - What happens at the mission site counts for everyone, no matter who does it (count()). What a hero has to do or make
#   themselves (OWN) counts only for that hero.
# - It is finished when every player has done it. A new one takes its place at any time: the old one then simply is a
#   mission of their own for those who were not done, with all their progress.
#
# No server state: every game keeps the same version number, and newcomers are told by those who are there.

signal changed()

const OWN: PackedStringArray = ["craft", "open_workbench", "npc_talk", "planet_visit", "meditate", "gather"]

var world: Node3D  # MosVespera
var mission: Dictionary = {}  # as it was when set; empty = none

var _version := 0
var _set_by := 0
var _news := {}  # peer id -> what that player last told, see _tell()
var _told := {}
var _deaths := {}  # enemies that have been counted, see FightSync.death


func _init(a_world: Node3D) -> void:
	world = a_world
	name = "TeamMission"


func _ready() -> void:
	HolonetNet.world_received.connect(_on_news)
	HolonetNet.peer_left_room.connect(func(pid: int) -> void:
		_news.erase(pid)
		_check_finished())
	GameEvents.missions_updated.connect(func(_active: Array, _done: Variant) -> void: _tell())
	_tell()


func id() -> String:
	return str(mission.get("mission_id", ""))


## Why this mission cannot become the team mission now, or "" when it can.
func why_not(item: Dictionary) -> String:
	var mid: String = str(item["mission_id"])
	if mid == id():
		return "This is the team mission."
	if not (item.get("track") in ["B", "bounty"] or MissionCatalog.TRACK_A_ORDER.has(mid)):
		return "Everyone has to do this one for themselves."
	var todo: bool = not _done_before(mid)
	if str(item.get("status", "")) == "locked":
		return "You have not unlocked it yet."
	for pid in HolonetNet.current_room_peers:
		if not _news.has(pid):
			return "%s is still joining." % _name_of(pid)
		var needs: String = _needs(item)
		if not (_news[pid]["done"].has(needs) if item["track"] == "B" and needs != "" else item["track"] == "B" or _news[pid]["open"].has(mid)):
			return ("%s cannot take this bounty right now." if item.has("bounty") else "%s has not unlocked it yet.") % _name_of(pid)
		todo = todo or not _news[pid]["done"].has(mid)
	return "" if todo else "Everyone here has already done it."


func choose(item: Dictionary) -> bool:
	if why_not(item) != "":
		return false
	var spec: Dictionary = item if item["track"] != "A" else MissionCatalog.get_track_a_spec(str(item["mission_id"]))
	spec = spec.duplicate(true)
	for s in spec["steps"]:
		s["progress"] = 0  # the others start with their own progress
		s.erase("early")
	spec.erase("ready_to_claim")
	_take_on(_version + 1, multiplayer.get_unique_id(), spec)
	HolonetNet.send_world(&"team", [_version, _set_by, mission], true)
	_tell()
	return true


## Names of the players who still have to do the team mission.
func waiting_for() -> PackedStringArray:
	var out := PackedStringArray()
	if _my_state() == "doing":
		out.append("you")
	for pid in HolonetNet.current_room_peers:
		if _state_of(pid) == "doing":
			out.append(_name_of(pid))
	return out


## Called by MissionManager for every step that moved in this game. death: the enemy it was for, if any (FightSync.death).
func count(mid: String, step: int, kind: String, amount: int, death: String) -> void:
	if mid != id() or OWN.has(kind):
		return
	if death != "":
		_deaths[death] = true
	HolonetNet.send_world(&"team_step", [mid, step, amount, death], true)


## Friends fight the same enemies, so each of them counts the same death: only the first counts for the group.
func is_counted(mid: String, death: String) -> bool:
	return death != "" and mid == id() and _deaths.has(death)


func _on_news(pid: int, kind: StringName, data: Variant) -> void:
	match kind:
		&"hello":
			HolonetNet.send_world(&"team", [_version, _set_by, mission], true, pid)
			HolonetNet.send_world(&"team_news", _told, true, pid)
		&"team":
			if int(data[0]) > _version or (int(data[0]) == _version and int(data[1]) < _set_by):
				_take_on(data[0], data[1], data[2])
				_tell()
		&"team_step":
			if data[0] != id() or is_counted(data[0], data[3]):
				return
			if data[3] != "":
				_deaths[data[3]] = true
			if world._mission_mgr.count_step(world._hero.stats, data[0], data[1], data[2], world._hero):
				world._hero.commit_hero_progress()
		&"team_news":
			_news[pid] = data
			_follow()
			_check_finished()
			changed.emit()


func _take_on(version: int, by: int, spec: Dictionary) -> void:
	_drop_helper()
	_version = version
	_set_by = by
	mission = spec
	if mission.is_empty():
		return
	var st: HeroStats = world._hero.stats
	var mine: bool = by == multiplayer.get_unique_id()
	if _done_before(id()):
		var rec: Dictionary = world._mission_mgr._normalize_active_record(mission)
		rec["coop_helper"] = true
		st.active_missions.append(rec)
		GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
	elif not MissionManager.is_mission_active(st, id()):
		world._mission_mgr.accept_mission(st, id() if mission["track"] == "A" else mission, 1, mine)
	world._hero.commit_hero_progress()
	GameEvents.toast_message.emit("%s set the team mission: %s" % ["You" if mine else _name_of(by), mission["title"]])
	changed.emit()


func _drop_helper() -> void:
	var st: HeroStats = world._hero.stats
	for i in range(st.active_missions.size() - 1, -1, -1):
		if bool(st.active_missions[i].get("coop_helper", false)):
			st.active_missions.remove_at(i)
			GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)


# A helper is always where the friend is who still has to do it
func _follow() -> void:
	var m: Dictionary = MissionManager.find_active(world._hero.stats, id())
	if not bool(m.get("coop_helper", false)):
		return
	for pid in HolonetNet.current_room_peers:
		if _news.has(pid) and _news[pid]["version"] == _version and _news[pid]["state"] == "doing":
			var steps: Array = _news[pid]["steps"]
			var before: int = MissionManager.current_step(m)
			for i in steps.size():
				m["steps"][i]["progress"] = steps[i]
			if MissionManager.current_step(m) != before:
				GameEvents.missions_updated.emit(world._hero.stats.active_missions.duplicate(true), world._hero.stats.completed_missions)
			return


func _done_before(mid: String) -> bool:
	return MissionManager.is_mission_completed(world._hero.stats, mid)


func _needs(op: Dictionary) -> String:
	for t in MissionCatalog.TRACK_B_TEMPLATES:
		if str(t["template_id"]) == str(op.get("template_id", "")):
			return str(t.get("needs", ""))
	return ""


func _name_of(pid: int) -> String:
	return str(HolonetNet.current_room_peers.get(pid, {}).get("name", "A friend"))


func _my_state() -> String:
	var m: Dictionary = MissionManager.find_active(world._hero.stats, id())
	if _done_before(id()) or bool(m.get("ready_to_claim", false)):
		return "done"
	return "out" if m.is_empty() else "doing"  # cancelled, collected, or came later and has not unlocked it


func _state_of(pid: int) -> String:
	return _news[pid]["state"] if _news.has(pid) and _news[pid]["version"] == _version else "doing"


func _tell() -> void:
	var st: HeroStats = world._hero.stats
	var open := PackedStringArray()
	for mid in MissionCatalog.TRACK_A_ORDER:
		if _done_before(mid) or MissionManager.is_mission_active(st, mid) or MissionManager.can_accept_track_a(st, mid)["ok"]:
			open.append(mid)
	for t in BountySystem.TARGETS:
		if BountySystem.status_of(st, t)["state"] in ["active", "open"]:
			open.append(BountySystem.mission_id(str(t["id"])))
	var news := {
		"version": _version, "state": _my_state(), "open": open, "done": st.completed_missions.duplicate(),
		"steps": MissionManager.find_active(st, id()).get("steps", []).map(func(s: Dictionary) -> int: return int(s["progress"])),
	}
	if news != _told:
		_told = news
		HolonetNet.send_world(&"team_news", news, true)
	_check_finished()


func _check_finished() -> void:
	if mission.is_empty() or not waiting_for().is_empty():
		return
	var title: String = mission["title"]
	mission = {}
	_drop_helper()
	GameEvents.toast_message.emit("Team mission finished: %s. Everyone has done it!" % title)
	changed.emit()
