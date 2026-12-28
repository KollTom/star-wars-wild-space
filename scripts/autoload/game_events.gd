extends Node

# Central decoupled signal bus for Star Wars: Wild Space.

signal damage_dealt(world_pos: Vector3, amount: int, is_crit: bool, source_tag: String)
signal hit_confirmed(is_crit: bool)
signal saber_deflect(world_pos: Vector3, is_perfect: bool, direction: StringName)
signal player_vitals_changed(hp: float, max_hp: float, stamina: float, max_stamina: float, fuel: float, max_fuel: float)
signal player_weapon_changed(weapon_name: String, saber_ignited: bool, is_blocking: bool, in_perfect_window: bool)
signal camera_mode_changed(is_first_person: bool)
signal toast_message(text: String)
signal request_shake(trauma: float)
signal revive_prompt_changed(visible: bool, ally_name: String, progress: float)
signal session_info_changed(mode_label: String, room_code: String, peer_count: int)
signal blueprint_equipped(category: String, blueprint_dict: Dictionary, solved_stats: Dictionary)
signal helmet_hud_chips_changed(chips: PackedStringArray)
signal armor_gadgets_changed(gadgets: PackedStringArray)
signal interact_prompt_changed(visible: bool, prompt_text: String)
signal sensor_pulse_triggered(origin: Vector3, radius: float)
signal hero_xp_changed(level: int, xp: int, xp_next: int, unspent_points: int)
signal hero_leveled_up(new_level: int, unspent_points: int)
signal resources_changed(resources: Dictionary, credits: int)
signal item_drop_requested(item_data: Dictionary, world_pos: Vector3)
signal inventory_changed()
