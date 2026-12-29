class_name ForceTraining
extends RefCounted

# Continuous Force Mastery Bar (0..1000) gated by Hero Level!
# Fixed milestones unlock signature abilities (Double Jump, Force Dash, Triple Jump & Saber Throw, Grand Master),
# while TK Lift Capacity, Air Jump Height, Force Push Power, Deflect Cone & Stamina Efficiency scale continuously.

const MAX_RANK: int = 5
const MAX_MASTERY: float = 1000.0

const MASTERY_INITIATE: float = 100.0
const MASTERY_DOUBLE_JUMP: float = 200.0
const MASTERY_FORCE_DASH: float = 400.0
const MASTERY_TRIPLE_JUMP: float = 650.0
const MASTERY_GRAND_MASTER: float = 850.0

const MILESTONES: Array[Dictionary] = [
	{"rank": 0, "title": "Untrained",    "mastery": 0.0,   "req_level": 1, "perks": "Narrow frontal block · Basic Force Push · Light crate TK"},
	{"rank": 1, "title": "Initiate",     "mastery": 100.0, "req_level": 1, "perks": "Wider deflect cone · Stronger Push · Heavier prop TK"},
	{"rank": 2, "title": "Padawan",      "mastery": 200.0, "req_level": 2, "perks": "Unlocks Force Double Jump · Rising air-jump height"},
	{"rank": 3, "title": "Knight",       "mastery": 400.0, "req_level": 4, "perks": "Unlocks Force Dash · Speeder & wall-scale TK"},
	{"rank": 4, "title": "Jedi Ace",     "mastery": 650.0, "req_level": 6, "perks": "Unlocks Force Triple Jump & Lightsaber Throw [J / MMB]"},
	{"rank": 5, "title": "Grand Master", "mastery": 850.0, "req_level": 8, "perks": "360° deflection · Heavy guard · Building & starfighter TK"},
]

# Legacy RANKS alias kept for backwards compatibility
const RANKS: Array[Dictionary] = [
	{"rank": 0, "title": "Untrained",    "req_xp": 0,   "req_level": 1, "block_cone_dot": 0.45,  "block_stamina": 22.0, "deflect_window": 0.22, "double_jump": false, "triple_jump": false, "force_dash": false, "saber_throw": false, "blocks_heavy": false, "push_range": 8.0,  "push_mult": 0.80, "perks": "Narrow frontal block · Basic Force Push"},
	{"rank": 1, "title": "Initiate",     "req_xp": 100, "req_level": 1, "block_cone_dot": 0.22,  "block_stamina": 18.0, "deflect_window": 0.25, "double_jump": false, "triple_jump": false, "force_dash": false, "saber_throw": false, "blocks_heavy": false, "push_range": 10.0, "push_mult": 0.96, "perks": "Wider deflect cone · Lower block drain · Heavier TK"},
	{"rank": 2, "title": "Padawan",      "req_xp": 140, "req_level": 2, "block_cone_dot": 0.05,  "block_stamina": 15.0, "deflect_window": 0.29, "double_jump": true,  "triple_jump": false, "force_dash": false, "saber_throw": false, "blocks_heavy": false, "push_range": 12.0, "push_mult": 1.12, "perks": "Unlocks Force Double Jump · Rising air-jump height"},
	{"rank": 3, "title": "Knight",       "req_xp": 200, "req_level": 4, "block_cone_dot": -0.25, "block_stamina": 11.5, "deflect_window": 0.36, "double_jump": true,  "triple_jump": false, "force_dash": true,  "saber_throw": false, "blocks_heavy": false, "push_range": 14.0, "push_mult": 1.30, "perks": "Unlocks Force Dash · Speeder & wall-scale TK"},
	{"rank": 4, "title": "Jedi Ace",     "req_xp": 260, "req_level": 6, "block_cone_dot": -0.60, "block_stamina": 8.5,  "deflect_window": 0.43, "double_jump": true,  "triple_jump": true,  "force_dash": true,  "saber_throw": true,  "blocks_heavy": false, "push_range": 16.0, "push_mult": 1.50, "perks": "Unlocks Force Triple Jump & Lightsaber Throw"},
	{"rank": 5, "title": "Grand Master", "req_xp": 320, "req_level": 8, "block_cone_dot": -1.0,  "block_stamina": 6.0,  "deflect_window": 0.48, "double_jump": true,  "triple_jump": true,  "force_dash": true,  "saber_throw": true,  "blocks_heavy": true,  "push_range": 18.0, "push_mult": 1.75, "perks": "360° deflection · Heavy guard · Building & starfighter TK"},
]


static func get_level_mastery_cap(hero_level: int) -> float:
	var lv: int = maxi(1, hero_level)
	if lv <= 1:
		return 195.0
	if lv == 2:
		return 350.0
	if lv == 3:
		return 395.0
	if lv == 4:
		return 580.0
	if lv == 5:
		return 645.0
	if lv == 6:
		return 820.0
	if lv == 7:
		return 845.0
	return MAX_MASTERY


static func get_next_unlock_level_for(mastery_val: float) -> int:
	if mastery_val < MASTERY_DOUBLE_JUMP:
		return 2
	if mastery_val < MASTERY_FORCE_DASH:
		return 4
	if mastery_val < MASTERY_TRIPLE_JUMP:
		return 6
	if mastery_val < MASTERY_GRAND_MASTER:
		return 8
	return 8


static func rank_to_mastery(rank: int) -> float:
	var r: int = clampi(rank, 0, MAX_RANK)
	return float((MILESTONES[r] as Dictionary)["mastery"])


static func get_derived_rank(mastery_val: float) -> int:
	var r: int = 0
	for m in MILESTONES:
		if mastery_val >= float(m["mastery"]):
			r = int(m["rank"])
	return r


static func get_rank_title(mastery_val: float) -> String:
	var r: int = get_derived_rank(mastery_val)
	return str((MILESTONES[r] as Dictionary)["title"])


static func get_rank_spec(rank: int) -> Dictionary:
	return (RANKS[clampi(rank, 0, MAX_RANK)] as Dictionary).duplicate(true)


static func get_mastery_profile(stats: HeroStats) -> Dictionary:
	var m: float = clampf(stats.force_mastery if stats != null else 0.0, 0.0, MAX_MASTERY)
	var lv: int = stats.level if stats != null else 1
	var for_attr: int = stats.get_attr("for") if stats != null else 1
	var t: float = m / MAX_MASTERY
	var has_djump: bool = m >= MASTERY_DOUBLE_JUMP and lv >= 2
	var has_tjump: bool = m >= MASTERY_TRIPLE_JUMP and lv >= 6
	var has_dash: bool = m >= MASTERY_FORCE_DASH and lv >= 4
	var has_throw: bool = m >= MASTERY_TRIPLE_JUMP and lv >= 6
	var has_heavy: bool = m >= MASTERY_GRAND_MASTER and lv >= 8
	var air_jumps: int = 2 if has_tjump else (1 if has_djump else 0)
	var air_jump_vel: float = lerpf(10.4, 13.8, clampf((m - MASTERY_DOUBLE_JUMP) / 800.0, 0.0, 1.0))
	var tk_cap: float = 90.0 * pow(390.0, t) * (1.0 + maxf(0.0, float(for_attr - 3)) * 0.08)
	var r_idx: int = get_derived_rank(m)
	return {
		"mastery": m,
		"max_mastery": MAX_MASTERY,
		"cap": get_level_mastery_cap(lv),
		"rank": r_idx,
		"title": get_rank_title(m),
		"double_jump": has_djump,
		"triple_jump": has_tjump,
		"air_jumps": air_jumps,
		"air_jump_vel": air_jump_vel,
		"force_dash": has_dash,
		"saber_throw": has_throw,
		"blocks_heavy": has_heavy,
		"tk_capacity_kg": tk_cap,
		"push_range": lerpf(8.0, 18.0, t),
		"push_mult": lerpf(0.80, 1.75, t),
		"block_stamina": lerpf(22.0, 6.0, t),
		"deflect_window": lerpf(0.22, 0.48, t),
		"block_cone_dot": lerpf(0.45, -1.0, clampf(m / MASTERY_GRAND_MASTER, 0.0, 1.0)),
	}


static func get_next_req_xp(cur_rank: int) -> int:
	if cur_rank >= MAX_RANK:
		return 0
	return int((RANKS[cur_rank + 1] as Dictionary)["req_xp"])


static func add_mastery(stats: HeroStats, amount: float) -> Dictionary:
	if stats == null or amount <= 0.0:
		return {"ok": false, "gained": 0.0, "mastery": 0.0, "cap": 195.0, "capped_by_level": false, "next_level_needed": 2, "newly_unlocked": []}
	var is_sensitive: bool = stats.get_attr("for") >= 4 or int(stats.resources.get("kyber", 0)) > 0
	if not is_sensitive:
		return {"ok": false, "reason": "Requires Force 4+ or 1 Kyber crystal", "gained": 0.0, "mastery": stats.force_mastery, "cap": get_level_mastery_cap(stats.level), "capped_by_level": false, "next_level_needed": 2, "newly_unlocked": []}
	var old_m: float = stats.force_mastery
	var cap: float = get_level_mastery_cap(stats.level)
	var new_m: float = clampf(old_m + amount, 0.0, minf(MAX_MASTERY, cap))
	var gained: float = maxf(0.0, new_m - old_m)
	stats.force_mastery = new_m
	stats.force_rank = get_derived_rank(new_m)
	var unlocked: Array[String] = []
	if old_m < MASTERY_DOUBLE_JUMP and new_m >= MASTERY_DOUBLE_JUMP:
		unlocked.append("Force Double Jump")
	if old_m < MASTERY_FORCE_DASH and new_m >= MASTERY_FORCE_DASH:
		unlocked.append("Force Dash")
	if old_m < MASTERY_TRIPLE_JUMP and new_m >= MASTERY_TRIPLE_JUMP:
		unlocked.append("Force Triple Jump & Lightsaber Throw")
	if old_m < MASTERY_GRAND_MASTER and new_m >= MASTERY_GRAND_MASTER:
		unlocked.append("360° Deflection & Heavy Telekinesis")
	return {
		"ok": gained > 0.0,
		"gained": gained,
		"mastery": new_m,
		"cap": cap,
		"capped_by_level": (old_m + amount > cap and cap < MAX_MASTERY),
		"next_level_needed": get_next_unlock_level_for(new_m),
		"newly_unlocked": unlocked,
	}


static func can_train_next(stats: HeroStats) -> Dictionary:
	if stats == null:
		return {"ok": false, "reason": "No hero stats", "next_rank": 0, "req_xp": 0}
	if stats.force_mastery >= MAX_MASTERY:
		return {"ok": false, "reason": "Full Force Mastery achieved", "next_rank": MAX_RANK, "req_xp": 0}
	var is_sensitive: bool = stats.get_attr("for") >= 4 or int(stats.resources.get("kyber", 0)) > 0
	if not is_sensitive:
		return {"ok": false, "reason": "Requires Force 4+ or 1 Kyber crystal", "next_rank": stats.force_rank + 1, "req_xp": 0}
	var cap: float = get_level_mastery_cap(stats.level)
	if stats.force_mastery >= cap - 0.1:
		var need_lv: int = get_next_unlock_level_for(stats.force_mastery)
		return {"ok": false, "reason": "Reach Hero Level %d to train Force mastery further" % need_lv, "next_rank": stats.force_rank + 1, "req_xp": 0}
	if stats.force_xp < 25:
		return {"ok": false, "reason": "Need at least 25 Force XP (meditate, deflect, or jump)", "next_rank": stats.force_rank + 1, "req_xp": 25}
	return {"ok": true, "reason": "", "next_rank": mini(MAX_RANK, stats.force_rank + 1), "req_xp": mini(stats.force_xp, 100)}


static func train_next_rank(stats: HeroStats) -> Dictionary:
	var chk: Dictionary = can_train_next(stats)
	if not bool(chk["ok"]):
		return {"ok": false, "reason": str(chk["reason"]), "new_rank": stats.force_rank if stats != null else 0, "title": ""}
	var spend: int = mini(stats.force_xp, 100)
	var before_cap: float = get_level_mastery_cap(stats.level)
	var room: float = maxf(0.0, minf(MAX_MASTERY, before_cap) - stats.force_mastery)
	var actual_gain: float = minf(float(spend), room)
	var used_xp: int = maxi(1, int(ceil(actual_gain)))
	stats.force_xp = maxi(0, stats.force_xp - used_xp)
	var res: Dictionary = add_mastery(stats, actual_gain)
	var title: String = get_rank_title(stats.force_mastery)
	var unlocked: Array = res.get("newly_unlocked", [])
	var perk_str: String = ", ".join(unlocked) if not unlocked.is_empty() else ("Force Mastery %.0f / %.0f" % [stats.force_mastery, MAX_MASTERY])
	return {
		"ok": bool(res["ok"]),
		"reason": "" if bool(res["ok"]) else "At Hero Level mastery cap",
		"new_rank": stats.force_rank,
		"mastery": stats.force_mastery,
		"title": title,
		"perks": perk_str,
		"newly_unlocked": unlocked,
	}
