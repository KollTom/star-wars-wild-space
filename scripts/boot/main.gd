extends Node

# Main bootstrap scene: routes --server (stubbed for Milestone 2) vs playable client.

const VERTICAL_SLICE_SCENE := "res://scenes/worlds/kessara/mos_vespera.tscn"


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--server"):
		print("Wild Space Dedicated Server mode ready (endpoint %s:%d) — Holonet Core activates in Milestone 2." % [
			ServerConfig.get_host(), ServerConfig.get_port()])
		return
	get_tree().change_scene_to_file.call_deferred(VERTICAL_SLICE_SCENE)
