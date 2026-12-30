class_name MissionManager
extends RefCounted

# Authoritative state helper for two-track missions (M7.3):
#   - Track A: one-time tiered Story & Lore campaign (never repeated).
#   - Track B: 3-4 rotating dynamic scaled Frontier Operations.
# Bridges directly with M7.4 HackingTerminalUI (matching mission_id + slice_target)
# and SpaceEncounterManager (space_encounter / tie_fighter kills).

const MAX_DYNAMIC_OPS: int = 4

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
	var desired: int = mini(MAX_DYNAMIC_OPS, n)
	for i in range(n):
		if out.size() >= desired:
			break
		var tpl: Dictionary = tpls[(start_idx + i) % n]
		var tpl_id: String = str(tpl.get("template_id", ""))
		# Never duplicate an active Track B template or completed Track A quest
		if used_tpls.has(tpl_id) or is_mission_completed(st, tpl_id):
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


func accept_mission(st: HeroStats, mission_spec_or_id: Variant, squad_size: int = 1, sync_net: bool = true) -> Dictionary:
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
			return {"ok": false, "error": "Invalid mission specification."}
		if str(spec.get("track", "B")) == "A":
			var chk_d: Dictionary = can_accept_track_a(st, mid_d)
			if not bool(chk_d["ok"]):
				return {"ok": false, "error": str(chk_d["reason"])}
		elif is_mission_active(st, mid_d):
			return {"ok": false, "error": "Already active."}
	else:
		return {"ok": false, "error": "Invalid mission parameter."}

	var rec: Dictionary = _normalize_active_record(spec)
	if not rec.has("squad_mult"):
		rec["squad_mult"] = MissionCatalog.squad_scale_mult(squad_size)
	st.active_missions.append(rec)

	# Grant on-accept schematics so Owned-Only Studio (M7.2) lets players craft starter quest items
	for sch_var in (rec.get("on_accept_schematics", []) as Array):
		st.unlock_schematic(str(sch_var))

	# If a slicing target on this newly accepted mission was ALREADY disabled in this room, advance immediately!
	if HolonetNet != null:
		var mid_chk: String = str(rec["mission_id"])
		var steps_arr: Array = rec["steps"]
		for si in steps_arr.size():
			var sd: Dictionary = steps_arr[si]
			if str(sd.get("kind", "")) == "slice_target":
				var mt: String = str(sd.get("match_target", ""))
				if mt != "" and HolonetNet.is_target_sliced(mt):
					sd["progress"] = int(sd["target"])
		# Store updated active record
		for ai in st.active_missions.size():
			if str(st.active_missions[ai].get("mission_id", "")) == mid_chk:
				st.active_missions[ai] = rec
				break

	GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
	GameEvents.toast_message.emit("Mission accepted: %s" % str(rec.get("title", rec["mission_id"])))
	if sync_net and HolonetNet != null and HolonetNet.is_online_coop():
		HolonetNet.broadcast_mission_accept(rec)
	return {"ok": true, "mission": rec}


func abandon_mission(st: HeroStats, mission_id: String) -> bool:
	if st == null or mission_id == "":
		return false
	for i in range(st.active_missions.size() - 1, -1, -1):
		var m: Dictionary = st.active_missions[i]
		if str(m.get("mission_id", "")) == mission_id:
			if str(m.get("track", "A")) == "A":
				return false  # Story missions cannot be abandoned permanently
			st.active_missions.remove_at(i)
			GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
			return true
	return false


func record_event(st: HeroStats, event_kind: String, payload: Dictionary = {}, hero_node: Node = null, sync_net: bool = true) -> Array[Dictionary]:
	var completed_list: Array[Dictionary] = []
	if st == null or st.active_missions.is_empty():
		return completed_list

	var any_changed: bool = false
	var newly_ready: PackedStringArray = PackedStringArray()
	var met_labels: PackedStringArray = PackedStringArray()

	for m_idx in st.active_missions.size():
		var m: Dictionary = st.active_missions[m_idx]
		if bool(m.get("ready_to_claim", false)):
			continue
		var steps: Array = m.get("steps", [])
		var all_done: bool = true
		var m_changed: bool = false

		for si in steps.size():
			var s: Dictionary = steps[si]
			var tgt: int = maxi(1, int(s.get("target", 1)))
			var prog: int = int(s.get("progress", 0))
			if prog >= tgt:
				continue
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
				if sync_net and HolonetNet != null and HolonetNet.is_online_coop():
					HolonetNet.broadcast_mission_progress(str(m["mission_id"]), si, prog)
			if prog < tgt:
				all_done = false

		if m_changed:
			m["steps"] = steps
		if all_done and not steps.is_empty():
			m["ready_to_claim"] = true
			m_changed = true
			any_changed = true
			newly_ready.append(str(m.get("title", m["mission_id"])))
		if m_changed:
			st.active_missions[m_idx] = m

	if not met_labels.is_empty():
		GameEvents.mission_requirement_met.emit(" · ".join(met_labels))
	for rtitle in newly_ready:
		GameEvents.toast_message.emit("Objectives complete: %s — return to Mission Table to collect!" % rtitle)

	if any_changed:
		GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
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


func claim_mission_reward(st: HeroStats, mission_id: String, hero_node: Node = null, sync_net: bool = true) -> Dictionary:
	return complete_mission(st, mission_id, hero_node, sync_net)


func complete_mission(st: HeroStats, mission_id: String, hero_node: Node = null, sync_net: bool = true) -> Dictionary:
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
		if sync_net and HolonetNet != null and HolonetNet.is_online_coop():
			HolonetNet.broadcast_mission_complete(mission_id)
		return {"ok": true, "mission_id": mission_id, "title": title, "rewards": {}, "coop_helper": true}

	if str(mission.get("track", "A")) == "A":
		if not st.completed_missions.has(mission_id):
			st.completed_missions.append(mission_id)
	else:
		_rotation_offset += 1

	var rew: Dictionary = (mission.get("rewards", {}) as Dictionary).duplicate(true)
	if not st.has_force_access() and mission.has("non_force_rewards"):
		rew = (mission.get("non_force_rewards", {}) as Dictionary).duplicate(true)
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

	if sync_net and HolonetNet != null and HolonetNet.is_online_coop():
		HolonetNet.broadcast_mission_complete(mission_id)
	return {"ok": true, "mission_id": mission_id, "title": title, "rewards": rew}


func apply_remote_sync(st: HeroStats, action: String, payload: Dictionary, hero_node: Node = null) -> void:
	if st == null:
		return
	match action:
		"accept":
			var m_var: Variant = payload.get("mission", {})
			if m_var is Dictionary and not (m_var as Dictionary).is_empty():
				var m: Dictionary = (m_var as Dictionary).duplicate(true)
				var mid: String = str(m.get("mission_id", ""))
				if mid != "" and not is_mission_active(st, mid):
					if is_mission_completed(st, mid) and str(m.get("track", "A")) == "A":
						var hrec: Dictionary = _normalize_active_record(m)
						hrec["coop_helper"] = true
						st.active_missions.append(hrec)
						GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
						GameEvents.toast_message.emit("Squad mission joined (Helper Mode): %s" % str(hrec.get("title", mid)))
					elif not is_mission_completed(st, mid):
						accept_mission(st, m, 1, false)
		"progress":
			var mid_p: String = str(payload.get("mission_id", ""))
			var si: int = int(payload.get("step_idx", 0))
			var pr: int = int(payload.get("progress", 0))
			for mi in st.active_missions.size():
				var am: Dictionary = st.active_missions[mi]
				if str(am.get("mission_id", "")) != mid_p:
					continue
				var steps: Array = am.get("steps", [])
				if si >= 0 and si < steps.size():
					var sd: Dictionary = steps[si]
					var s_tgt: int = int(sd.get("target", 1))
					var was_met: bool = int(sd.get("progress", 0)) >= s_tgt
					sd["progress"] = maxi(int(sd.get("progress", 0)), clampi(pr, 0, s_tgt))
					if not was_met and int(sd["progress"]) >= s_tgt:
						GameEvents.mission_requirement_met.emit(str(sd.get("label", "Objective")))
					steps[si] = sd
					am["steps"] = steps
					st.active_missions[mi] = am
					GameEvents.missions_updated.emit(st.active_missions.duplicate(true), st.completed_missions)
				break
		"complete":
			var mid_c: String = str(payload.get("mission_id", ""))
			if mid_c != "" and is_mission_active(st, mid_c):
				complete_mission(st, mid_c, hero_node, false)
