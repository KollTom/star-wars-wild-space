class_name WorldLoot
extends RefCounted

# When ores, crates, lockers and vaporators can be taken again. Counted in real time and saved with
# the hero, so leaving the planet or the game brings nothing back early. Each player has their own.

const ORE_SECONDS: float = 3.0 * 3600.0  # ores come back (on Kessara somewhere else) at every full period
const LOOT_SECONDS: float = 6.0 * 3600.0
const CRAWLER_SECONDS: float = 24.0 * 3600.0  # what the Jawas collect; the longest of all


static func ore_period() -> int:
	return int(Time.get_unix_time_from_system() / ORE_SECONDS)


static func key_of(node: Node3D, label: String) -> String:
	return "%s/%s@%d,%d" % [node.get_parent().name, label, roundi(node.position.x), roundi(node.position.z)]


static func is_ready(node: Node, key: String) -> bool:
	var left: float = maxf(float(node.get_meta("back_at", 0.0)), float(_taken(node).get(key, 0.0))) - Time.get_unix_time_from_system()
	return left <= 0.0 or left > CRAWLER_SECONDS  # longer only happens after the PC's clock was set back


static func was_ever_taken(node: Node, key: String) -> bool:
	return _taken(node).has(key)


static func take(node: Node, key: String, back_at: float) -> void:
	node.set_meta("back_at", back_at)
	_taken(node)[key] = back_at


static func _taken(node: Node) -> Dictionary:
	var hero := node.get_tree().get_first_node_in_group("player") as HeroController
	return hero.stats.taken_loot if hero != null and hero.stats != null else {}
