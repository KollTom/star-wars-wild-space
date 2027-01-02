class_name BoostKey
extends RefCounted

# The sprint key for everything that boosts from a bar. An empty bar ends the boost until the key is pressed again;
# without that it would flicker on and off while the key stays down.

var _spent := false


# Call every physics frame, also while not moving
func wants_boost(fuel: float) -> bool:
	var held: bool = Input.is_action_pressed("sprint")
	_spent = held and (_spent or fuel <= 0.0)
	return held and not _spent
