class_name ForceTraining
extends RefCounted

# Force Attunement progression ladder (Ranks 0..4) unlocked via Force Shrines & combat mastery.

const MAX_RANK: int = 4

const RANKS: Array[Dictionary] = [
	{
		"rank": 0,
		"title": "Untrained",
		"req_xp": 0,
		"block_cone_dot": 0.45,
		"block_stamina": 24.0,
		"deflect_window": 0.22,
		"double_jump": false,
		"force_dash": false,
		"saber_throw": false,
		"blocks_heavy": false,
		"push_range": 8.0,
		"push_mult": 0.78,
		"perks": "Narrow frontal block · Heavy guard drain · Basic Force Push",
	},
	{
		"rank": 1,
		"title": "Initiate",
		"req_xp": 100,
		"block_cone_dot": 0.05,
		"block_stamina": 16.0,
		"deflect_window": 0.26,
		"double_jump": false,
		"force_dash": false,
		"saber_throw": false,
		"blocks_heavy": false,
		"push_range": 11.5,
		"push_mult": 1.00,
		"perks": "Wider deflect cone · Lower block drain · Stronger Force Push",
	},
	{
		"rank": 2,
		"title": "Padawan",
		"req_xp": 220,
		"block_cone_dot": -0.15,
		"block_stamina": 12.0,
		"deflect_window": 0.28,
		"double_jump": true,
		"force_dash": false,
		"saber_throw": false,
		"blocks_heavy": false,
		"push_range": 12.5,
		"push_mult": 1.15,
		"perks": "Unlocks Force Double Jump · Disciplined blade guard",
	},
	{
		"rank": 3,
		"title": "Knight",
		"req_xp": 380,
		"block_cone_dot": -0.35,
		"block_stamina": 10.0,
		"deflect_window": 0.38,
		"double_jump": true,
		"force_dash": true,
		"saber_throw": false,
		"blocks_heavy": false,
		"push_range": 14.0,
		"push_mult": 1.30,
		"perks": "Unlocks Force Dash · Expanded Perfect Deflect window",
	},
	{
		"rank": 4,
		"title": "Master",
		"req_xp": 600,
		"block_cone_dot": -1.0,
		"block_stamina": 8.0,
		"deflect_window": 0.44,
		"double_jump": true,
		"force_dash": true,
		"saber_throw": true,
		"blocks_heavy": true,
		"push_range": 16.0,
		"push_mult": 1.50,
		"perks": "360° deflection · Lightsaber Throw [J / MMB] · Heavy guard mastery",
	},
]


static func get_rank_spec(rank: int) -> Dictionary:
	return (RANKS[clampi(rank, 0, MAX_RANK)] as Dictionary).duplicate(true)


static func get_next_req_xp(cur_rank: int) -> int:
	if cur_rank >= MAX_RANK:
		return 0
	return int((RANKS[cur_rank + 1] as Dictionary)["req_xp"])


static func can_train_next(stats: HeroStats) -> Dictionary:
	if stats == null:
		return {"ok": false, "reason": "No hero stats", "next_rank": 0, "req_xp": 0}
	if stats.force_rank >= MAX_RANK:
		return {"ok": false, "reason": "Master rank achieved", "next_rank": MAX_RANK, "req_xp": 0}
	var next_rank: int = stats.force_rank + 1
	var req_xp: int = get_next_req_xp(stats.force_rank)
	var is_sensitive: bool = stats.get_attr("for") >= 4 or int(stats.resources.get("kyber", 0)) > 0
	if not is_sensitive:
		return {"ok": false, "reason": "Requires Force 4+ or 1 Kyber crystal", "next_rank": next_rank, "req_xp": req_xp}
	if stats.force_xp < req_xp:
		return {"ok": false, "reason": "Need %d / %d Force XP (meditate or deflect)" % [stats.force_xp, req_xp], "next_rank": next_rank, "req_xp": req_xp}
	return {"ok": true, "reason": "", "next_rank": next_rank, "req_xp": req_xp}


static func train_next_rank(stats: HeroStats) -> Dictionary:
	var chk: Dictionary = can_train_next(stats)
	if not bool(chk["ok"]):
		return {"ok": false, "reason": str(chk["reason"]), "new_rank": stats.force_rank if stats != null else 0, "title": ""}
	stats.force_xp -= int(chk["req_xp"])
	stats.force_rank = int(chk["next_rank"])
	var spec: Dictionary = get_rank_spec(stats.force_rank)
	return {"ok": true, "reason": "", "new_rank": stats.force_rank, "title": str(spec["title"]), "perks": str(spec["perks"])}
