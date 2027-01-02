class_name MissionManager
extends RefCounted

# Authoritative state helper for two-track missions (M7.3):
#   - Track A: one-time tiered Story & Lore campaign (never repeated).
#   - Track B: 3-4 rotating dynamic scaled Frontier Operations.
# Bridges directly with M7.4 HackingTerminalUI (matching mission_id + slice_target)
# and SpaceEncounterManager (space_encounter / tie_fighter kills).

const MAX_DYNAMIC_OPS: int = 4
# The hero's own doing: counts at any time, also before its step or even before the mission.
# (A meditation does not: it is the end of a story and should be lived through.)
const COUNTS_EARLY: PackedStringArray = ["craft", "open_workbench", "npc_talk", "planet_visit"]

var team: TeamMission  # co-op only

var _rotation_offset: int = 0


static func is_mission_active(st: HeroStats, mission_id: String) -> bool:
	if st == null or mission_id == "":
		return false
	for m in st.active_missions:
		if str(m.get("mission_id", "")) == mission_id:
			return true
	return false


static func is_mission_completed(st: HeroStats, mission_id: String) -> bool:
	if st == null or mission_id == "":
		return false
	return st.completed_missions.has(mission_id)


# The mission that beam, markers and texts follow: always the first one, so it is saved with the hero and never synced.
static func tracked_id(st: HeroStats) -> String:
	return "" if st == null or st.active_missions.is_empty() else str(st.active_missions[0].get("mission_id", ""))


static func track(st: HeroStats, mission_id: String) -> bool:
	if st == null or tracked_id(st) == mission_id:
		return false
	var m: Dictionary = find_active(st, mission_id)
	if m.is_empty():
		return false
	st.active_missions.erase(m)
	st.active_missions.push_front(m)
	GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
	return true


# Index of the first unfinished step, or -1 when all are done
static func current_step(mission: Dictionary) -> int:
	var steps: Array = mission.get("steps", [])
	for i in steps.size():
		if int(steps[i].get("progress", 0)) < maxi(1, int(steps[i].get("target", 1))):
			return i
	return -1


# Saves from before the missions had real scenarios carry the old step list. Give those the current steps,
# keeping the progress of steps that still exist. Returns true when something changed.
static func refresh_saved_missions(st: HeroStats) -> bool:
	var changed: bool = _convert_old_bounty(st)
	# Missions finished before they gave a ship hand it over now
	for mid in st.completed_missions:
		var done: Dictionary = MissionCatalog.get_track_a_spec(str(mid)).get("rewards", {})
		for sh in (done.get("ships", []) as Array):
			changed = st.unlock_ship(str(sh)) or changed
		for veh in (done.get("vehicles", []) as Array):
			changed = st.unlock_vehicle(str(veh)) or changed
	for i in range(st.active_missions.size() - 1, -1, -1):
		var m: Dictionary = st.active_missions[i]
		if m.has("bounty") and BountySystem.get_target(str(m["bounty"])).is_empty():
			st.active_missions.remove_at(i)
			changed = true
			continue
		var current: Dictionary = MissionCatalog.get_track_a_spec(str(m.get("mission_id", "")))
		if not current.is_empty():
			m["rewards"] = current["rewards"]  # the save holds a copy from the day the mission was accepted
			for s in (m.get("steps", []) as Array):
				for now in current["steps"]:
					if str(now["label"]) == str(s.get("label", "")) and now.has("waypoint"):
						s["waypoint"] = now["waypoint"]  # places can move between versions
		if bool(m.get("ready_to_claim", false)):
			continue
		if bool(m.get("sequential", false)) and (current.is_empty() or _step_names(m) == _step_names(current)):
			changed = _credit_earlier_deeds(st, m) or changed
			continue
		if str(m.get("track", "A")) != "A":
			st.active_missions.remove_at(i)  # a rolled operation in the old format, the table offers new ones
			changed = true
			continue
		var spec: Dictionary = MissionCatalog.get_track_a_spec(str(m.get("mission_id", "")))
		if spec.is_empty():
			continue
		var steps: Array = (spec["steps"] as Array).duplicate(true)
		for s in steps:
			s["progress"] = 0
			for old in (m.get("steps", []) as Array):
				if str(old.get("kind", "")) == str(s["kind"]) and str(old.get("label", "")) == str(s["label"]):
					s["progress"] = mini(int(old.get("progress", 0)), int(s["target"]))
		m["steps"] = steps
		m["sequential"] = true
		m["briefing"] = spec["briefing"]
		_credit_earlier_deeds(st, m)
		st.active_missions[i] = m
		changed = true
	return changed


# Saves from before bounties were missions
static func _convert_old_bounty(st: HeroStats) -> bool:
	if st.active_bounty.is_empty():
		return false
	var old: Dictionary = st.active_bounty
	st.active_bounty = {}
	var target: Dictionary = BountySystem.get_target(str(old.get("id", "")))
	if not target.is_empty() and not is_mission_active(st, BountySystem.mission_id(str(target["id"]))):
		var m: Dictionary = BountySystem.mission_for(st, target)
		m["steps"][0]["progress"] = int(old.get("progress", 0))
		for key in ["fled_at", "hurt"]:
			if old.has(key):
				m[key] = old[key]
		st.active_missions.append(m)
	return true


static func _step_names(m: Dictionary) -> Array:
	return (m.get("steps", []) as Array).map(func(s: Dictionary) -> String: return str(s.get("label", "")))


# Marks steps the hero has already done before they were asked for. "early" steps do not stand in the way of cancelling.
static func _credit_earlier_deeds(st: HeroStats, m: Dictionary) -> bool:
	var changed: bool = false
	for s in (m.get("steps", []) as Array):
		if int(s.get("progress", 0)) >= int(s.get("target", 1)):
			continue
		var done: bool = false
		match str(s.get("kind", "")):
			"craft":
				done = str(s.get("match_template", "")) != "" and st.has_crafted(str(s["match_template"]))
			"open_workbench":
				done = not st.modular_template_configs.is_empty()
			"npc_talk":
				done = not bool(s.get("after", false)) and st.heard_talks.any(func(t: Dictionary) -> bool: return str(t["who"]) in (s.get("match_npc", []) as Array))
			"slice_target":
				done = not bool(s.get("on_site", false)) and HolonetNet != null and str(s.get("match_target", "")) != "" and HolonetNet.is_target_sliced(str(s["match_target"]))
		if done:
			s["progress"] = int(s.get("target", 1))
			s["early"] = true
			changed = true
	if changed and current_step(m) == -1:
		m["ready_to_claim"] = true
	return changed


static func find_active(st: HeroStats, mission_id: String) -> Dictionary:
	if st != null:
		for m in st.active_missions:
			if str(m.get("mission_id", "")) == mission_id:
				return m
	return {}


# Back to the start of the step the hero is on. Only scenes built for the mission start over ("defeat 3 scavengers");
# counters that run anywhere in the world and every finished step are kept. For all missions when mission_id is "".
static func reset_current_step(st: HeroStats, mission_id: String = "") -> bool:
	var changed: bool = false
	for m in st.active_missions:
		if mission_id != "" and str(m.get("mission_id", "")) != mission_id:
			continue
		var i: int = current_step(m)
		if i >= 0 and str(m["steps"][i].get("kind", "")) == "objective" and int(m["steps"][i].get("progress", 0)) > 0:
			m["steps"][i]["progress"] = 0
			changed = true
	return changed


static func reset_mission(st: HeroStats, mission_id: String) -> bool:
	var m: Dictionary = find_active(st, mission_id)
	if m.is_empty():
		return false
	for s in m["steps"]:
		s["progress"] = 0
		s.erase("early")
	m["ready_to_claim"] = false
	m.erase("fled_at")
	m.erase("hurt")
	_credit_earlier_deeds(st, m)
	return true


# Tom's rule: only while nothing has been achieved in it yet, which is also true right after restarting it
static func can_cancel(m: Dictionary) -> bool:
	return not m.is_empty() and (m.get("steps", []) as Array).all(func(s: Dictionary) -> bool: return int(s.get("progress", 0)) == 0 or bool(s.get("early", false)))


static func is_mission_ready(st: HeroStats, mission_id: String) -> bool:
	if st == null or mission_id == "":
		return false
	for m in st.active_missions:
		if str(m.get("mission_id", "")) == mission_id and bool(m.get("ready_to_claim", false)):
			return true
	return false


static func can_accept_track_a(st: HeroStats, mission_id: String) -> Dictionary:
	if st == null:
		return {"ok": false, "reason": "No hero loaded."}
	var spec: Dictionary = MissionCatalog.get_track_a_spec(mission_id)
	if spec.is_empty():
		return {"ok": false, "reason": "Unknown mission."}
	if is_mission_completed(st, mission_id):
		return {"ok": false, "reason": "Already completed."}
	if is_mission_active(st, mission_id):
		return {"ok": false, "reason": "Already active."}
	if GameSettings != null and GameSettings.are_missions_unlocked():
		return {"ok": true, "reason": ""}
	if bool(spec.get("force_only", false)) and not st.has_force_access():
		return {"ok": false, "reason": "Requires Force sensitivity."}
	var prereqs: Array = spec.get("prereqs", [])
	for pr_var in prereqs:
		var pr: String = str(pr_var)
		if not is_mission_completed(st, pr):
			var pspec: Dictionary = MissionCatalog.get_track_a_spec(pr)
			return {"ok": false, "reason": "Complete '%s' first." % str(pspec.get("title", pr))}
	return {"ok": true, "reason": ""}


static func get_track_a_roster(st: HeroStats) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mid_var in MissionCatalog.TRACK_A_ORDER:
		var mid: String = str(mid_var)
		var spec: Dictionary = MissionCatalog.get_track_a_spec(mid)
		if bool(spec.get("force_only", false)) and st != null and not st.has_force_access():
			continue
		var status: String = "locked"
		var lock_reason: String = ""
		if is_mission_completed(st, mid):
			status = "completed"
		elif is_mission_ready(st, mid):
			status = "ready"
		elif is_mission_active(st, mid):
			status = "active"
		else:
			var chk: Dictionary = can_accept_track_a(st, mid)
			if bool(chk["ok"]):
				status = "available"
			else:
				status = "locked"
				lock_reason = str(chk["reason"])
		spec["status"] = status
		spec["lock_reason"] = lock_reason
		# If active or ready, overlay live step progress; if completed, mark every step complete
		if (status == "active" or status == "ready") and st != null:
			for am in st.active_missions:
				if str(am.get("mission_id", "")) == mid:
					spec["steps"] = (am.get("steps", spec.get("steps", [])) as Array).duplicate(true)
					spec["ready_to_claim"] = bool(am.get("ready_to_claim", false))
					break
		elif status == "completed":
			var done_steps: Array = []
			for s_var in (spec.get("steps", []) as Array):
				var sd: Dictionary = (s_var as Dictionary).duplicate(true)
				sd["progress"] = maxi(1, int(sd.get("target", 1)))
				done_steps.append(sd)
			spec["steps"] = done_steps
		out.append(spec)
	return out


func get_dynamic_ops(st: HeroStats, squad_size: int = 1, day_index: int = -1) -> Array[Dictionary]:
	var lvl: int = st.level if st != null else 1
	var day_seed: int = day_index if day_index >= 0 else int(Time.get_unix_time_from_system() / 86400.0)
	var tpls: Array[Dictionary] = MissionCatalog.TRACK_B_TEMPLATES
	var n: int = tpls.size()
	var out: Array[Dictionary] = []
	var used_tpls: Dictionary = {}
	var active_ids: Dictionary = {}
	if st != null:
		for am in st.active_missions:
			active_ids[str(am.get("mission_id", ""))] = true
			var atpl: String = str(am.get("template_id", ""))
			if atpl != "":
				used_tpls[atpl] = true

	var start_idx: int = absi(day_seed + _rotation_offset) % maxi(1, n)
	var all_open: bool = GameSettings != null and GameSettings.are_missions_unlocked()
	var desired: int = n if all_open else mini(MAX_DYNAMIC_OPS, n)
	for i in range(n):
		if out.size() >= desired:
			break
		var tpl: Dictionary = tpls[(start_idx + i) % n]
		var tpl_id: String = str(tpl.get("template_id", ""))
		# Never duplicate an active Track B template or completed Track A quest
		if used_tpls.has(tpl_id) or is_mission_completed(st, tpl_id):
			continue
		if not all_open and tpl.has("needs") and not is_mission_completed(st, str(tpl["needs"])):
			continue
		var op: Dictionary = MissionCatalog.build_dynamic_op(tpl, lvl, squad_size, day_seed + _rotation_offset, i)
		if active_ids.has(str(op["mission_id"])) or is_mission_completed(st, str(op["mission_id"])):
			continue
		op["status"] = "available"
		op["lock_reason"] = ""
		out.append(op)
	return out


func _normalize_active_record(spec: Dictionary) -> Dictionary:
	var rec: Dictionary = spec.duplicate(true)
	if not rec.has("mission_id"):
		rec["mission_id"] = str(rec.get("id", ""))
	rec.erase("status")
	rec.erase("lock_reason")
	var steps_out: Array = []
	for s_var in (rec.get("steps", []) as Array):
		var s: Dictionary = (s_var as Dictionary).duplicate(true)
		s["target"] = maxi(1, int(s.get("target", 1)))
		s["progress"] = clampi(int(s.get("progress", 0)), 0, int(s["target"]))
		steps_out.append(s)
	rec["steps"] = steps_out
	return rec


func accept_mission(st: HeroStats, mission_spec_or_id: Variant, squad_size: int = 1, own_choice: bool = true) -> Dictionary:
	if st == null:
		return {"ok": false, "error": "No hero loaded."}
	var spec: Dictionary = {}
	if mission_spec_or_id is String:
		var mid_str: String = str(mission_spec_or_id)
		var chk: Dictionary = can_accept_track_a(st, mid_str)
		if not bool(chk["ok"]):
			return {"ok": false, "error": str(chk["reason"])}
		spec = MissionCatalog.get_track_a_spec(mid_str)
	elif mission_spec_or_id is Dictionary:
		spec = (mission_spec_or_id as Dictionary).duplicate(true)
		var mid_d: String = str(spec.get("mission_id", spec.get("id", "")))
		if mid_d == "":
			return {"ok": false, "error": "This mission is not available right now."}
		if str(spec.get("track", "B")) == "A":
			var chk_d: Dictionary = can_accept_track_a(st, mid_d)
			if not bool(chk_d["ok"]):
				return {"ok": false, "error": str(chk_d["reason"])}
		elif is_mission_active(st, mid_d):
			return {"ok": false, "error": "Already active."}
		elif spec.has("bounty"):
			var target: Dictionary = BountySystem.get_target(str(spec["bounty"]))
			var status: Dictionary = BountySystem.status_of(st, target) if not target.is_empty() else {"state": "", "note": "Unknown target."}
			if str(status["state"]) != "open":
				return {"ok": false, "error": str(status["note"])}
			spec = BountySystem.mission_for(st, target)  # a friend's team bounty pays by this hero's own captures
	else:
		return {"ok": false, "error": "This mission is not available right now."}

	var rec: Dictionary = _normalize_active_record(spec)
	if not rec.has("squad_mult"):
		rec["squad_mult"] = MissionCatalog.squad_scale_mult(squad_size)
	if own_choice:
		st.active_missions.push_front(rec)  # what the player takes is what they want to do now
	else:
		st.active_missions.append(rec)  # a friend's choice does not change theirs

	# Grant on-accept schematics so Owned-Only Studio (M7.2) lets players craft starter quest items
	for sch_var in (rec.get("on_accept_schematics", []) as Array):
		st.unlock_schematic(str(sch_var))

	_credit_earlier_deeds(st, rec)

	GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
	GameEvents.toast_message.emit("Mission accepted: %s" % str(rec.get("title", rec["mission_id"])))
	return {"ok": true, "mission": rec}


func abandon_mission(st: HeroStats, mission_id: String) -> bool:
	if st == null or mission_id == "":
		return false
	for i in range(st.active_missions.size() - 1, -1, -1):
		var m: Dictionary = st.active_missions[i]
		if str(m.get("mission_id", "")) == mission_id:
			if not can_cancel(m):
				return false
			st.active_missions.remove_at(i)
			GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
			return true
	return false


func record_event(st: HeroStats, event_kind: String, payload: Dictionary = {}, hero_node: Node = null) -> Array[Dictionary]:
	var completed_list: Array[Dictionary] = []
	if st == null or st.active_missions.is_empty():
		return completed_list

	var any_changed: bool = false
	var newly_ready: PackedStringArray = PackedStringArray()
	var met_labels: PackedStringArray = PackedStringArray()
	var caught: PackedStringArray = PackedStringArray()

	for m_idx in st.active_missions.size():
		var m: Dictionary = st.active_missions[m_idx]
		if bool(m.get("ready_to_claim", false)):
			continue
		var steps: Array = m.get("steps", [])
		var all_done: bool = true
		var m_changed: bool = false
		var sequential: bool = bool(m.get("sequential", false))
		var for_mission: String = str(payload.get("mission_id", ""))
		if for_mission != "" and for_mission != str(m.get("mission_id", "")):
			continue

		for si in steps.size():
			var s: Dictionary = steps[si]
			var tgt: int = maxi(1, int(s.get("target", 1)))
			var prog: int = int(s.get("progress", 0))
			if prog >= tgt:
				continue
			if sequential and not all_done and not COUNTS_EARLY.has(event_kind) and not (event_kind == "slice_target" and not bool(s.get("on_site", false))):
				break
			if _step_matches_event(s, event_kind, payload):
				var inc: int = maxi(1, int(payload.get("amount", 1)))
				prog = mini(tgt, prog + inc)
				s["progress"] = prog
				steps[si] = s
				m_changed = true
				any_changed = true
				# On-step grants (optional bonus items mid-quest)
				if prog >= tgt:
					_apply_step_grants(st, m, si)
					met_labels.append(str(s.get("label", "Objective")))
				if team != null:
					team.count(str(m["mission_id"]), si, event_kind, inc, str(payload.get("death", "")))
				if sequential:
					all_done = current_step(m) == -1
					break
			if prog < tgt:
				all_done = false

		if m_changed:
			m["steps"] = steps
		if all_done and not steps.is_empty():
			m["ready_to_claim"] = true
			m_changed = true
			any_changed = true
			if m.has("bounty"):
				caught.append(str(m["mission_id"]))
			else:
				newly_ready.append(str(m.get("title", m["mission_id"])))
		if m_changed:
			st.active_missions[m_idx] = m

	if not met_labels.is_empty():
		GameEvents.mission_requirement_met.emit(" · ".join(met_labels))
	for rtitle in newly_ready:
		GameEvents.toast_message.emit("Objectives complete: %s — return to Mission Table to collect!" % rtitle)

	if any_changed:
		GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
	for mid in caught:  # bounties pay on the spot
		completed_list.append(complete_mission(st, mid, hero_node))
	return completed_list


func _step_matches_event(step: Dictionary, event_kind: String, payload: Dictionary) -> bool:
	if str(step.get("kind", "")) != event_kind:
		return false
	match event_kind:
		"npc_talk":
			var npcs: Variant = step.get("match_npc", [])
			if npcs is Array and not (npcs as Array).is_empty():
				var who: String = str(payload.get("npc", "")).to_lower()
				for n in (npcs as Array):
					if str(n).to_lower() == who:
						return true
				return false
			return true
		"gather":
			var items: Variant = step.get("match_item", [])
			if items is Array and not (items as Array).is_empty():
				var got: String = str(payload.get("item", "")).to_lower()
				for it in (items as Array):
					if str(it).to_lower() == got:
						return true
				return false
			return true
		"craft":
			var mtpl: String = str(step.get("match_template", ""))
			return mtpl == "" or mtpl == str(payload.get("template_id", ""))
		"meditate", "planet_visit":
			var mp: String = str(step.get("match_planet", "")).to_lower()
			return mp == "" or mp == str(payload.get("planet", "")).to_lower()
		"slice_target":
			var mt: String = str(step.get("match_target", ""))
			return mt == "" or mt == str(payload.get("target_id", ""))
		"enemy_defeated":
			var roles: Variant = step.get("match_role", [])
			if roles is Array and not (roles as Array).is_empty():
				var r_got: String = str(payload.get("role", "")).to_lower()
				var role_ok: bool = false
				for rv in (roles as Array):
					if str(rv).to_lower() == r_got:
						role_ok = true
						break
				if not role_ok:
					return false
			var p_req: String = str(step.get("match_planet", "")).to_lower()
			if p_req != "" and p_req != str(payload.get("planet", "")).to_lower():
				return false
			return true
		"objective":
			return str(step.get("objective", "")) == str(payload.get("objective", ""))
		"space_encounter", "open_workbench":
			return true
	return false


func _apply_step_grants(st: HeroStats, mission: Dictionary, step_idx: int) -> void:
	var grants: Variant = mission.get("on_step_grants", {})
	if not (grants is Dictionary):
		return
	var gdict: Dictionary = grants
	var key: String = str(step_idx)
	if not gdict.has(key):
		return
	var entry: Dictionary = gdict[key]
	for sv in (entry.get("schematics", []) as Array):
		st.unlock_schematic(str(sv))
	var res: Variant = entry.get("resources", {})
	if res is Dictionary and not (res as Dictionary).is_empty():
		st.add_resources(res)
		GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)
	GameEvents.toast_message.emit("Mission step unlocked rewards — continue to the Workbench!")


func claim_mission_reward(st: HeroStats, mission_id: String, hero_node: Node = null) -> Dictionary:
	return complete_mission(st, mission_id, hero_node)


func complete_mission(st: HeroStats, mission_id: String, hero_node: Node = null) -> Dictionary:
	if st == null or mission_id == "":
		return {"ok": false}
	var found_idx: int = -1
	var mission: Dictionary = {}
	for i in st.active_missions.size():
		if str(st.active_missions[i].get("mission_id", "")) == mission_id:
			found_idx = i
			mission = st.active_missions[i].duplicate(true)
			break
	if found_idx == -1:
		return {"ok": false}

	st.active_missions.remove_at(found_idx)
	var is_helper: bool = bool(mission.get("coop_helper", false))
	var title: String = str(mission.get("title", mission_id))
	if is_helper:
		GameEvents.toast_message.emit("Assisted squad on %s (reward already claimed previously)." % title)
		GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
		return {"ok": true, "mission_id": mission_id, "title": title, "rewards": {}, "coop_helper": true}

	if str(mission.get("track", "A")) == "A":
		if not st.completed_missions.has(mission_id):
			st.completed_missions.append(mission_id)
	elif not mission.has("bounty"):
		_rotation_offset += 1
		for e: Array in MissionScenarios.transcript(mission, 999):
			st.remember_talk(str(e[0]), title, e[2])  # an operation is gone afterwards, the journal keeps its words

	var rew: Dictionary = (mission.get("rewards", {}) as Dictionary).duplicate(true)
	if not st.has_force_access() and mission.has("non_force_rewards"):
		rew = (mission.get("non_force_rewards", {}) as Dictionary).duplicate(true)
	if mission.has("bounty"):
		rew["note"] = BountySystem.record_capture(st, str(mission["bounty"]))
	var cr: int = int(rew.get("credits", 0))
	var xp_amt: int = int(rew.get("xp", 0))
	var res_d: Dictionary = rew.get("resources", {}) if rew.get("resources", {}) is Dictionary else {}
	if hero_node != null and hero_node.has_method("grant_reward"):
		hero_node.call("grant_reward", xp_amt, cr, res_d, "mission")
	else:
		st.credits += cr
		if not res_d.is_empty():
			st.add_resources(res_d)
		if xp_amt > 0:
			var xres: Dictionary = st.grant_xp(xp_amt, "mission")
			GameEvents.hero_xp_changed.emit(int(xres["level"]), int(xres["xp"]), int(xres["xp_next"]), int(xres["unspent_points"]))
			if bool(xres["leveled_up"]):
				GameEvents.hero_leveled_up.emit(int(xres["level"]), int(xres["unspent_points"]))
		GameEvents.resources_changed.emit(st.resources.duplicate(true), st.credits)

	for sch in (rew.get("schematics", []) as Array):
		st.unlock_schematic(str(sch))
	for veh in (rew.get("vehicles", []) as Array):
		st.unlock_vehicle(str(veh))
	for sh in (rew.get("ships", []) as Array):
		st.unlock_ship(str(sh))
	for lr in (rew.get("lore", []) as Array):
		var lrs: String = str(lr)
		if lrs != "" and not st.discovered_lore.has(lrs):
			st.discovered_lore.append(lrs)

	var fm_scr := load("res://scripts/ui/field_manual_book.gd") as GDScript
	if fm_scr != null:
		for mp in (rew.get("manual_unlocks", []) as Array):
			fm_scr.call("unlock_page_for_hero", st, str(mp), true)
		fm_scr.call("sync_progression_unlocks", st, true)

	if hero_node != null and hero_node.has_method("commit_hero_progress"):
		hero_node.call("commit_hero_progress")

	GameEvents.toast_message.emit("Mission complete: %s · +%d cr · +%d XP" % [title, cr, xp_amt])
	GameEvents.mission_completed.emit(mission_id, title, rew)
	GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)

	return {"ok": true, "mission_id": mission_id, "title": title, "rewards": rew}


## A friend moved this step of the team mission. Returns true when it counted.
func count_step(st: HeroStats, mission_id: String, step: int, amount: int, hero_node: Node = null) -> bool:
	var m: Dictionary = find_active(st, mission_id)
	if m.is_empty() or step < 0 or step >= m["steps"].size():
		return false
	var s: Dictionary = m["steps"][step]
	var target: int = maxi(1, int(s.get("target", 1)))
	if int(s.get("progress", 0)) >= target:
		return false
	s["progress"] = mini(target, int(s.get("progress", 0)) + maxi(1, amount))
	if int(s["progress"]) >= target:
		_apply_step_grants(st, m, step)
		GameEvents.mission_requirement_met.emit(str(s.get("label", "Objective")))
	if current_step(m) == -1:
		m["ready_to_claim"] = true
		if m.has("bounty"):
			complete_mission(st, mission_id, hero_node)
			return true
		GameEvents.toast_message.emit("Objectives complete: %s — return to Mission Table to collect!" % str(m.get("title", mission_id)))
	GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
	return true
