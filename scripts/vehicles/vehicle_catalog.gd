class_name VehicleCatalog
extends RefCounted

# Unlockable hovering repulsor land vehicles (speeder bikes, landspeeders, skiffs).

const ORDER: PackedStringArray = ["speeder_74z", "landspeeder_x34", "repulsor_skiff"]

const VEHICLES: Dictionary = {
	"speeder_74z": {
		"id": "speeder_74z",
		"name": "74-Z Speeder Bike",
		"class_label": "Scout Bike",
		"model_path": "res://assets/models/vehicles/speeder_74z.glb",
		"req_level": 1,
		"price": 1500,
		"max_speed": 32.0,
		"boost_speed": 48.0,
		"hover_height": 1.15,
		"jump_height": 2.4,
		"hull": 110.0,
		"turn_rate": 2.6,
		"bank_angle": 28.0,
		"half_w": 0.55,
		"half_l": 1.45,
		"chase_dist": 6.4,
		"chase_height": 2.35,
		"seat": {"pos": Vector3(0.0, 0.87, 0.35), "drop": 0.26, "sit": &"bike"},
		"cockpit_pos": Vector3(0.0, 1.32, 0.25),
		"rider_seat_offset": Vector3(0.0, 0.24, 0.35),
	},
	"landspeeder_x34": {
		"id": "landspeeder_x34",
		"name": "X-34 Landspeeder",
		"class_label": "Desert Cruiser",
		"model_path": "res://assets/models/vehicles/landspeeder_x34.glb",
		"req_level": 3,
		"price": 4500,
		"max_speed": 26.0,
		"boost_speed": 38.0,
		"hover_height": 1.05,
		"jump_height": 2.0,
		"hull": 165.0,
		"turn_rate": 2.1,
		"bank_angle": 14.0,
		"half_w": 1.05,
		"half_l": 1.85,
		"chase_dist": 7.6,
		"chase_height": 2.65,
		"seat": {"pos": Vector3(-0.42, 0.69, 0.48), "drop": 0.27, "sit": &"seated"},
		"passenger_seats": [{"pos": Vector3(0.42, 0.69, 0.48), "drop": 0.27}],
		"cockpit_pos": Vector3(-0.42, 1.38, 0.42),
		"rider_seat_offset": Vector3(-0.42, 0.24, 0.32),
	},
	"repulsor_skiff": {
		"id": "repulsor_skiff",
		"name": "Armored Repulsor Skiff",
		"class_label": "Heavy Skiff",
		"model_path": "res://assets/models/vehicles/repulsor_skiff.glb",
		"req_level": 7,
		"price": 9000,
		"max_speed": 22.0,
		"boost_speed": 32.0,
		"hover_height": 1.45,
		"jump_height": 1.4,
		"hull": 240.0,
		"turn_rate": 1.7,
		"bank_angle": 9.0,
		"half_w": 1.45,
		"half_l": 2.55,
		"chase_dist": 9.2,
		"chase_height": 3.4,
		"seat": {"pos": Vector3(0.0, 0.92, 2.02), "sit": &"helm"},
		"passenger_seats": [
			{"pos": Vector3(0.75, 1.35, -0.5), "drop": 0.43, "chair": true},
			{"pos": Vector3(-0.75, 1.35, -0.5), "drop": 0.43, "chair": true},
		],
		"cockpit_pos": Vector3(0.0, 2.05, 2.15),
		"rider_seat_offset": Vector3(0.0, 0.78, 1.85),
	},
}


static func get_spec(vehicle_id: String) -> Dictionary:
	if VEHICLES.has(vehicle_id):
		return (VEHICLES[vehicle_id] as Dictionary).duplicate(true)
	return (VEHICLES["speeder_74z"] as Dictionary).duplicate(true)


static func get_next_vehicle_id(current_id: String) -> String:
	var idx: int = ORDER.find(current_id)
	if idx == -1:
		return ORDER[0]
	return ORDER[(idx + 1) % ORDER.size()]
