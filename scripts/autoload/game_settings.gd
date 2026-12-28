extends Node

# Autoload: GameSettings
# Persistent user preferences for flight & ground controls and audio buses.

signal settings_changed()

const DEFAULT_PATH: String = "user://settings.cfg"

var flight_sensitivity: float = 0.65
var flight_invert_y: bool = false
var flight_auto_bank: bool = true
var flight_mouse_roll: bool = true
var ground_sensitivity: float = 1.0
var prefer_first_person: bool = true
var fp_head_bob: bool = true
var dev_mode: bool = false
# Runtime-only developer toggles (reset when dev_mode is disabled; removed in M7 pre-ship)
var dev_unlock_all: bool = false
var dev_god_mode: bool = false
var master_volume: float = 0.85
var sfx_volume: float = 0.85
var music_volume: float = 0.70


func _ready() -> void:
	load_settings()
	apply_audio()


func reset_defaults() -> void:
	flight_sensitivity = 0.65
	flight_invert_y = false
	flight_auto_bank = true
	flight_mouse_roll = true
	ground_sensitivity = 1.0
	prefer_first_person = true
	fp_head_bob = true
	dev_mode = false
	dev_unlock_all = false
	dev_god_mode = false
	master_volume = 0.85
	sfx_volume = 0.85
	music_volume = 0.70
	apply_audio()
	settings_changed.emit()
	save_settings()


func is_dev_unlock_active() -> bool:
	return dev_mode and dev_unlock_all


func apply_audio() -> void:
	if AudioDirector == null:
		return
	AudioDirector.set_bus_volume_linear(&"Master", clampf(master_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"SFX", clampf(sfx_volume, 0.0, 1.0))
	AudioDirector.set_bus_volume_linear(&"Music", clampf(music_volume, 0.0, 1.0))


func save_settings(path: String = DEFAULT_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("flight", "sensitivity", clampf(flight_sensitivity, 0.20, 3.0))
	cfg.set_value("flight", "invert_y", flight_invert_y)
	cfg.set_value("flight", "auto_bank", flight_auto_bank)
	cfg.set_value("flight", "mouse_roll", flight_mouse_roll)
	cfg.set_value("ground", "sensitivity", clampf(ground_sensitivity, 0.25, 3.0))
	cfg.set_value("camera", "first_person", prefer_first_person)
	cfg.set_value("camera", "fp_head_bob", fp_head_bob)
	cfg.set_value("dev", "enabled", dev_mode)
	cfg.set_value("audio", "master_volume", clampf(master_volume, 0.0, 1.0))
	cfg.set_value("audio", "sfx_volume", clampf(sfx_volume, 0.0, 1.0))
	cfg.set_value("audio", "music_volume", clampf(music_volume, 0.0, 1.0))
	return cfg.save(path)


func load_settings(path: String = DEFAULT_PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	flight_sensitivity = clampf(float(cfg.get_value("flight", "sensitivity", 0.65)), 0.20, 3.0)
	flight_invert_y = bool(cfg.get_value("flight", "invert_y", false))
	flight_auto_bank = bool(cfg.get_value("flight", "auto_bank", true))
	flight_mouse_roll = bool(cfg.get_value("flight", "mouse_roll", true))
	ground_sensitivity = clampf(float(cfg.get_value("ground", "sensitivity", 1.0)), 0.25, 3.0)
	prefer_first_person = bool(cfg.get_value("camera", "first_person", true))
	fp_head_bob = bool(cfg.get_value("camera", "fp_head_bob", true))
	dev_mode = bool(cfg.get_value("dev", "enabled", false))
	if not dev_mode:
		dev_unlock_all = false
		dev_god_mode = false
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.70)), 0.0, 1.0)
	apply_audio()
	settings_changed.emit()
	return true
