extends SceneTree

func _initialize() -> void:
	for path in [
		"res://assets/models/characters/hero_exile.glb",
		"res://assets/models/characters/npc_frontier.glb",
		"res://assets/models/characters/droid_gonk.glb",
	]:
		var ps := load(path) as PackedScene
		if ps == null:
			printerr("FAILED_LOAD ", path)
			continue
		var inst := ps.instantiate()
		print("=== ", path, " ===")
		var skels := inst.find_children("*", "Skeleton3D", true, false)
		for s in skels:
			var sk := s as Skeleton3D
			var bnames := PackedStringArray()
			for i in sk.get_bone_count():
				bnames.append(sk.get_bone_name(i))
			print("  Skeleton: ", inst.get_path_to(sk), " bones=", ",".join(bnames))
		var anims := inst.find_children("*", "AnimationPlayer", true, false)
		for a in anims:
			var ap := a as AnimationPlayer
			print("  AnimPlayer: ", inst.get_path_to(ap), " anims=", ",".join(ap.get_animation_list()))
		inst.free()
	quit(0)
