class_name PowerRouter
extends RefCounted

# Classic Star Wars power-routing distributor (F1 WEP / F2 ENG / F3 SHD / F4 BAL).

enum Mode { BAL = 0, WEP = 1, ENG = 2, SHD = 3 }

const LABELS: PackedStringArray = ["BAL", "WEP", "ENG", "SHD"]

var mode: Mode = Mode.BAL


func set_mode(new_mode: Mode) -> void:
	mode = new_mode


func get_label() -> String:
	return LABELS[int(mode)]


func get_multipliers() -> Dictionary:
	match mode:
		Mode.WEP:
			return {"wep": 1.45, "eng": 0.82, "shd": 0.72}
		Mode.ENG:
			return {"wep": 0.78, "eng": 1.38, "shd": 0.78}
		Mode.SHD:
			return {"wep": 0.78, "eng": 0.84, "shd": 1.55}
		_:
			return {"wep": 1.0, "eng": 1.0, "shd": 1.0}
