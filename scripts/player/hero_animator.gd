class_name HeroAnimator
extends Node

# Drives Godot 4.7 AnimationTree over the imported hero_exile.glb AnimationPlayer & Skeleton3D.
# Combines a lower/full-body Locomotion StateMachine with upper-body bone-filtered combat OneShots
# so you can run/strafe/jump fluidly while holding, swinging, blocking, and deflecting with a lightsaber!

const LOOPING_CLIPS: PackedStringArray = [
	"idle_unarmed",
	"run_unarmed",
	"sprint",
	"crouch_idle",
	"crouch_walk",
	"fall",
	"jetpack_hover",
	"saber_idle_hold",
	"saber_run_hold",
	"saber_block_idle",
	"blaster_idle_aim",
	"climb_wall_idle",
	"climb_wall_up",
	"climb_shimmy_left",
	"climb_shimmy_right",
	"ledge_hang",
]

const REQUIRED_CLIPS: PackedStringArray = [
	"idle_unarmed",
	"run_unarmed",
	"sprint",
	"crouch_idle",
	"crouch_walk",
	"jump_start",
	"fall",
	"double_jump_flip",
	"dodge_roll",
	"jetpack_hover",
	"saber_ignite",
	"saber_idle_hold",
	"saber_run_hold",
	"saber_swing_1",
	"saber_swing_2",
	"saber_swing_3",
	"saber_block_idle",
	"saber_deflect_high_left",
	"saber_deflect_high_right",
	"saber_deflect_low",
	"blaster_idle_aim",
	"blaster_fire_recoil",
	"force_push",
	"climb_wall_idle",
	"climb_wall_up",
	"climb_shimmy_left",
	"climb_shimmy_right",
	"ledge_hang",
	"ledge_mantle",
]

const UPPER_BODY_BONES: PackedStringArray = [
	"Spine", "Chest", "Neck", "Head",
	"Shoulder.L", "UpperArm.L", "Forearm.L", "Hand.L",
	"Shoulder.R", "UpperArm.R", "Forearm.R", "Hand.R", "WeaponSocket.R",
]

var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var skeleton: Skeleton3D
var playback: AnimationNodeStateMachinePlayback
var _oneshot_node: AnimationNodeOneShot
var _action_anim_node: AnimationNodeAnimation
var _blend_tree: AnimationNodeBlendTree
var _current_loco_state: StringName = &"idle_unarmed"
var _override_timer: float = 0.0
var _initialized: bool = false
var _filter_match_count: int = 0
var _skel_rel_path: String = ""


func setup(model_root: Node3D) -> bool:
	anim_player = _find_first(model_root, "AnimationPlayer") as AnimationPlayer
	skeleton = _find_first(model_root, "Skeleton3D") as Skeleton3D
	if anim_player == null or skeleton == null:
		push_error("HeroAnimator: missing AnimationPlayer or Skeleton3D in hero model")
		return false

	# Ensure looping clips actually loop in Godot's imported library
	for lib_name in anim_player.get_animation_library_list():
		var lib: AnimationLibrary = anim_player.get_animation_library(lib_name)
		for clip_name in LOOPING_CLIPS:
			if lib.has_animation(clip_name):
				var anim: Animation = lib.get_animation(clip_name)
				anim.loop_mode = Animation.LOOP_LINEAR
	_stabilize_locomotion_tracks()

	# Build AnimationTree graph:
	# [LocoSM] -> [ActionShot (OneShot, upper-body filtered)] -> [Output]
	anim_tree = AnimationTree.new()
	anim_tree.name = "HeroAnimTree"
	model_root.add_child(anim_tree)

	var sm := AnimationNodeStateMachine.new()
	var x: float = 0.0
	for clip in [
		"idle_unarmed", "run_unarmed", "sprint",
		"crouch_idle", "crouch_walk",
		"jump_start", "fall", "double_jump_flip", "dodge_roll", "jetpack_hover",
		"saber_idle_hold", "saber_run_hold", "saber_block_idle",
		"saber_swing_1", "saber_swing_2", "saber_swing_3",
		"blaster_idle_aim",
		"climb_wall_idle", "climb_wall_up",
		"climb_shimmy_left", "climb_shimmy_right",
		"ledge_hang", "ledge_mantle",
	]:
		if anim_player.has_animation(clip):
			var node := AnimationNodeAnimation.new()
			node.animation = StringName(clip)
			sm.add_node(StringName(clip), node, Vector2(x, 0.0))
			x += 180.0

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"idle_unarmed", start_tr)

	_action_anim_node = AnimationNodeAnimation.new()
	_action_anim_node.animation = &"saber_swing_1"

	_oneshot_node = AnimationNodeOneShot.new()
	_oneshot_node.fadein_time = 0.03
	_oneshot_node.fadeout_time = 0.14
	_oneshot_node.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND
	_oneshot_node.filter_enabled = true

	# CRITICAL: Filter paths MUST be relative to anim_tree.root_node (model_root),
	# NOT relative to anim_tree itself! Using model_root.get_path_to(skeleton) produces
	# "HeroArmature/Skeleton3D" which matches the actual glTF animation track paths.
	_skel_rel_path = str(model_root.get_path_to(skeleton))
	for bone_name in UPPER_BODY_BONES:
		var bone_idx: int = skeleton.find_bone(bone_name)
		if bone_idx != -1:
			var bpath := NodePath(_skel_rel_path + ":" + bone_name)
			_oneshot_node.set_filter_path(bpath, true)

	_blend_tree = AnimationNodeBlendTree.new()
	_blend_tree.add_node(&"LocoSM", sm, Vector2(-360, 0))
	_blend_tree.add_node(&"ActionClip", _action_anim_node, Vector2(-360, 220))
	_blend_tree.add_node(&"ActionSpeed", AnimationNodeTimeScale.new(), Vector2(-200, 220))
	_blend_tree.add_node(&"ActionShot", _oneshot_node, Vector2(-60, 60))
	_blend_tree.connect_node(&"ActionShot", 0, &"LocoSM")
	_blend_tree.connect_node(&"ActionSpeed", 0, &"ActionClip")
	_blend_tree.connect_node(&"ActionShot", 1, &"ActionSpeed")
	_blend_tree.connect_node(&"output", 0, &"ActionShot")

	anim_tree.tree_root = _blend_tree
	anim_tree.root_node = NodePath("..")
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.active = true
	playback = anim_tree.get("parameters/LocoSM/playback") as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.start(&"idle_unarmed")

	_filter_match_count = _count_matching_filter_tracks("saber_swing_1")
	_initialized = true
	return true


func _count_matching_filter_tracks(clip_name: String) -> int:
	if anim_player == null or _oneshot_node == null or not anim_player.has_animation(clip_name):
		return 0
	var anim: Animation = anim_player.get_animation(clip_name)
	var matches: int = 0
	for i in anim.get_track_count():
		var tp: NodePath = anim.track_get_path(i)
		if _oneshot_node.is_path_filtered(tp):
			matches += 1
	return matches


func get_filter_match_count() -> int:
	return _filter_match_count


func get_skeleton_rel_path() -> String:
	return _skel_rel_path


func _process(delta: float) -> void:
	if _override_timer > 0.0:
		_override_timer = maxf(0.0, _override_timer - delta)


func update_locomotion(target_state: StringName) -> void:
	if not _initialized or playback == null or _override_timer > 0.0:
		return
	if target_state == _current_loco_state:
		return
	if not anim_player.has_animation(target_state):
		return
	_current_loco_state = target_state
	playback.start(target_state)


func play_fullbody_override(clip_name: StringName, duration: float) -> void:
	if not _initialized or playback == null or not anim_player.has_animation(clip_name):
		return
	_override_timer = duration
	_current_loco_state = clip_name
	playback.start(clip_name)


func cancel_action_and_override() -> void:
	if not _initialized:
		return
	_override_timer = 0.0
	if anim_tree != null:
		anim_tree.set("parameters/ActionShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


func play_action_oneshot(clip_name: StringName, full_body: bool = false, fade_in: float = 0.03, fade_out: float = 0.14, speed: float = 1.0) -> void:
	if not _initialized or anim_tree == null or not anim_player.has_animation(clip_name):
		return
	if full_body:
		var anim_res: Animation = anim_player.get_animation(clip_name)
		var dur: float = anim_res.length if anim_res != null else 0.45
		play_fullbody_override(clip_name, dur * 0.92)
		return
	_action_anim_node.animation = clip_name
	anim_tree.set("parameters/ActionSpeed/scale", speed)
	_oneshot_node.fadein_time = fade_in
	_oneshot_node.fadeout_time = fade_out
	anim_tree.set("parameters/ActionShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func has_all_required_clips() -> bool:
	if anim_player == null:
		return false
	for clip in REQUIRED_CLIPS:
		if not anim_player.has_animation(clip):
			return false
	return true


func get_current_state() -> StringName:
	return _current_loco_state


func _find_first(root: Node, type_name: String) -> Node:
	if root.is_class(type_name):
		return root
	var found: Array = root.find_children("*", type_name, true, false)
	return found[0] if not found.is_empty() else null


func _stabilize_locomotion_tracks() -> void:
	# M6.1: Hero Exile v2 has native 8-keyframe biomechanical locomotion cycles with
	# clean quaternion continuity, so we only enforce shortest-arc sign normalization
	# (no artificial left-arm damping clamp!).
	if anim_player == null:
		return
	var fix_clips: PackedStringArray = ["run_unarmed", "sprint", "saber_run_hold", "crouch_walk"]
	for lib_name in anim_player.get_animation_library_list():
		var lib: AnimationLibrary = anim_player.get_animation_library(lib_name)
		for clip_name in fix_clips:
			if not lib.has_animation(clip_name):
				continue
			var src_anim: Animation = lib.get_animation(clip_name)
			var anim: Animation = src_anim.duplicate() as Animation
			if anim == null:
				continue
			for t in anim.get_track_count():
				if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
					continue
				var key_count: int = anim.track_get_key_count(t)
				if key_count <= 1:
					continue
				var prev_q: Quaternion = anim.track_get_key_value(t, 0) as Quaternion
				for k in range(1, key_count):
					var q: Quaternion = anim.track_get_key_value(t, k) as Quaternion
					if prev_q.dot(q) < 0.0:
						q = -q
					anim.track_set_key_value(t, k, q)
					prev_q = q
			lib.remove_animation(clip_name)
			lib.add_animation(clip_name, anim)
