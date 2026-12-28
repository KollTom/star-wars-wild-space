class_name CorellianSabaccRules
extends RefCounted

# Pure Corellian Spike Sabacc rules engine (62-card deck, 3 rounds, Sabacc Shift dice, AI opponent).

const MAX_ROUNDS: int = 3
const SUITS: PackedStringArray = ["Flask", "Saber", "Stave"]

var rng := RandomNumberGenerator.new()
var deck: Array[Dictionary] = []
var discard_pile: Array[Dictionary] = []
var player_hand: Array[Dictionary] = []
var ai_hand: Array[Dictionary] = []
var round_num: int = 1
var pot: int = 0
var player_bet: int = 0
var ante: int = 25
var ai_name: String = "Corellian Gambler"
var last_dice: Array[int] = [1, 2]
var last_shift: bool = false
var last_event: String = ""
var phase: String = "idle"  # "idle" | "player_turn" | "finished"
var result: Dictionary = {}


func _init(seed_val: int = 0) -> void:
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()


static func build_deck() -> Array[Dictionary]:
	var d: Array[Dictionary] = []
	for suit in SUITS:
		for v in range(1, 11):
			d.append({"value": v, "suit": str(suit), "label": "+%d" % v})
			d.append({"value": -v, "suit": str(suit), "label": "%d" % -v})
	# Two rare Sylop (0) cards
	d.append({"value": 0, "suit": "Sylop", "label": "0"})
	d.append({"value": 0, "suit": "Sylop", "label": "0"})
	return d


static func hand_value(cards: Array) -> int:
	var total: int = 0
	for c in cards:
		total += int((c as Dictionary).get("value", 0))
	return total


func _shuffle(arr: Array[Dictionary]) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Dictionary = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _draw_card() -> Dictionary:
	if deck.is_empty():
		if discard_pile.size() > 1:
			var top: Dictionary = discard_pile.pop_back()
			deck = discard_pile.duplicate(true)
			discard_pile.clear()
			discard_pile.append(top)
			_shuffle(deck)
		else:
			deck = build_deck()
			_shuffle(deck)
	return deck.pop_back()


func start_match(match_ante: int = 25, opp_name: String = "Corellian Gambler") -> void:
	ante = maxi(5, match_ante)
	ai_name = opp_name
	deck = build_deck()
	_shuffle(deck)
	discard_pile.clear()
	player_hand.clear()
	ai_hand.clear()
	round_num = 1
	player_bet = ante
	pot = ante * 2
	last_shift = false
	result = {}
	phase = "player_turn"
	player_hand.append(_draw_card())
	player_hand.append(_draw_card())
	ai_hand.append(_draw_card())
	ai_hand.append(_draw_card())
	discard_pile.append(_draw_card())
	last_event = "Round 1 — aim closest to 0 (Pure Sabacc!)"


func player_draw() -> bool:
	if phase != "player_turn":
		return false
	if player_hand.size() >= 5:
		last_event = "Hand full (max 5 cards) — Swap or Stand."
		return false
	player_hand.append(_draw_card())
	last_event = "You drew a card."
	_finish_player_turn()
	return true


func player_swap_discard(card_idx: int) -> bool:
	if phase != "player_turn" or discard_pile.is_empty():
		return false
	if card_idx < 0 or card_idx >= player_hand.size():
		return false
	var top_disc: Dictionary = discard_pile.pop_back()
	var old_card: Dictionary = player_hand[card_idx]
	player_hand[card_idx] = top_disc
	discard_pile.append(old_card)
	last_event = "You swapped %s for %s." % [str(old_card["label"]), str(top_disc["label"])]
	_finish_player_turn()
	return true


func player_stand() -> bool:
	if phase != "player_turn":
		return false
	last_event = "You stand."
	_finish_player_turn()
	return true


func player_raise(amount: int = 25) -> bool:
	if phase != "player_turn":
		return false
	var add_amt: int = maxi(5, amount)
	player_bet += add_amt
	pot += add_amt * 2
	last_event = "Raised +%d cr (Pot %d cr)." % [add_amt, pot]
	return true


func player_fold() -> Dictionary:
	phase = "finished"
	result = {
		"winner": "ai",
		"reason": "You folded.",
		"player_sum": hand_value(player_hand),
		"ai_sum": hand_value(ai_hand),
		"net_credits": -player_bet,
		"won": false,
	}
	return result.duplicate(true)


func ai_take_turn() -> String:
	var val: int = abs(hand_value(ai_hand))
	if val == 0 or (val <= 2 and ai_hand.size() <= 3):
		return "stands"
	if val >= 5 and ai_hand.size() < 4:
		ai_hand.append(_draw_card())
		return "draws"
	if not discard_pile.is_empty():
		var disc_val: int = int((discard_pile.back() as Dictionary)["value"])
		var cur_sum: int = hand_value(ai_hand)
		var best_idx: int = -1
		var best_abs: int = abs(cur_sum)
		for i in ai_hand.size():
			var next_abs: int = abs(cur_sum - int((ai_hand[i] as Dictionary)["value"]) + disc_val)
			if next_abs < best_abs:
				best_abs = next_abs
				best_idx = i
		if best_idx != -1:
			var top_d: Dictionary = discard_pile.pop_back()
			discard_pile.append(ai_hand[best_idx])
			ai_hand[best_idx] = top_d
			return "swaps"
	return "stands"


func roll_sabacc_shift() -> bool:
	var d1: int = rng.randi_range(1, 6)
	var d2: int = rng.randi_range(1, 6)
	last_dice = [d1, d2]
	last_shift = (d1 == d2)
	if last_shift:
		var p_cnt: int = player_hand.size()
		var a_cnt: int = ai_hand.size()
		for c in player_hand:
			discard_pile.append(c)
		for c in ai_hand:
			discard_pile.append(c)
		player_hand.clear()
		ai_hand.clear()
		for _i in p_cnt:
			player_hand.append(_draw_card())
		for _i in a_cnt:
			ai_hand.append(_draw_card())
	return last_shift


func _finish_player_turn() -> void:
	var ai_act: String = ai_take_turn()
	var shifted: bool = roll_sabacc_shift()
	var shift_txt: String = " · SABACC SHIFT (doubles %d/%d)!" % [last_dice[0], last_dice[1]] if shifted else " · Dice %d/%d" % [last_dice[0], last_dice[1]]
	if round_num >= MAX_ROUNDS:
		phase = "finished"
		result = evaluate_winner()
		last_event = "%s %s%s · %s" % [ai_name, ai_act, shift_txt, str(result["reason"])]
	else:
		round_num += 1
		last_event = "%s %s%s" % [ai_name, ai_act, shift_txt]


func set_hands_for_test(p_cards: Array, a_cards: Array) -> void:
	player_hand.clear()
	for c in p_cards:
		player_hand.append(c as Dictionary)
	ai_hand.clear()
	for c in a_cards:
		ai_hand.append(c as Dictionary)


func evaluate_winner() -> Dictionary:
	var p_sum: int = hand_value(player_hand)
	var a_sum: int = hand_value(ai_hand)
	var p_abs: int = abs(p_sum)
	var a_abs: int = abs(a_sum)
	var winner: String = "tie"
	var reason: String = ""

	if p_abs < a_abs:
		winner = "player"
		reason = "Pure Sabacc!" if p_abs == 0 else "You won (%d vs %d)" % [p_sum, a_sum]
	elif a_abs < p_abs:
		winner = "ai"
		reason = "%s won with %d vs %d" % [ai_name, a_sum, p_sum]
	elif player_hand.size() < ai_hand.size():
		winner = "player"
		reason = "Tie-break: fewer cards"
	elif ai_hand.size() < player_hand.size():
		winner = "ai"
		reason = "Tie-break: %s holds fewer cards" % ai_name
	elif p_sum > a_sum:
		winner = "player"
		reason = "Tie-break: positive hand (%d vs %d)" % [p_sum, a_sum]
	elif a_sum > p_sum:
		winner = "ai"
		reason = "Tie-break: %s positive (%d vs %d)" % [ai_name, a_sum, p_sum]
	else:
		winner = "tie"
		reason = "Push — pot returned"

	var net: int = (pot - player_bet) if winner == "player" else (0 if winner == "tie" else -player_bet)
	return {
		"winner": winner,
		"reason": reason,
		"player_sum": p_sum,
		"ai_sum": a_sum,
		"net_credits": net,
		"won": winner == "player",
	}
