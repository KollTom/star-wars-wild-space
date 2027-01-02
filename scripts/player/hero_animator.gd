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

const SIT_HEIGHT := 0.85  # the seat's cushion above the origin of a sitting hero, whose feet are not where they stand
const SITTING: Array[StringName] = [&"seated", &"rider", &"bike", &"astride", &"helm"]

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
var _lean_mod: _LeanModifier


# Tilts the upper body sideways on top of the running animation (leaning around corners), or bends the legs to sit
class _LeanModifier extends SkeletonModifier3D:
	var amount: float = 0.0
	var sit: StringName = &""  # one of SITTING
	var seat_drop: float = 0.45  # cushion above the floor
	var look := Vector2.ZERO  # of a sitting head: yaw and pitch
	var armed: bool = false  # the arms belong to the gun
	var heavy_gun: Node3D = null  # carried at the hip with both hands instead of at the end of a stretched arm
	var gun_held: bool = true
	var aim_pitch: float = 0.0
	var on_fire: float = 0.0  # 0..1, beats at the flames with both arms

	func _process_modification_with_delta(_delta: float) -> void:
		var skel := get_skeleton()
		if sit == &"astride":  # on an animal's broad back: knees out, shins down its sides
			for side: Array in [[".L", 1.0], [".R", -1.0]]:
				_bend(skel, "Thigh" + side[0], deg_to_rad(50.0))
				_bend(skel, "Thigh" + side[0], deg_to_rad(60.0) * side[1], Vector3.BACK)
				_bend(skel, "Shin" + side[0], deg_to_rad(35.0) * side[1], Vector3.BACK)
				_bend(skel, "Shin" + side[0], deg_to_rad(-70.0))
				_bend(skel, "UpperArm" + side[0], deg_to_rad(14.0))
		elif sit != &"":
			_sit_down(skel)
		if is_instance_valid(heavy_gun) and heavy_gun.visible and gun_held:
			_carry_heavy(skel)
		elif on_fire > 0.01:
			var t: float = Time.get_ticks_msec() * 0.001
			_bend(skel, "Spine", sin(t * 5.3) * 0.16 * on_fire - 0.10 * on_fire)
			_bend(skel, "Spine", sin(t * 7.9 + 1.0) * 0.20 * on_fire, Vector3.BACK)
			_bend(skel, "Head", sin(t * 9.1) * 0.24 * on_fire, Vector3.UP)
			for side: Array in [[".L", 0.0, 1.0], [".R", 2.3, -1.0]]:
				var beat: float = sin(t * 13.0 + side[1])
				_bend(skel, "UpperArm" + side[0], (0.95 + 0.55 * sin(t * 6.1 + side[1])) * on_fire)
				_bend(skel, "UpperArm" + side[0], (0.38 + 0.34 * beat) * side[2] * on_fire, Vector3.BACK)
				_bend(skel, "Forearm" + side[0], (1.15 + 0.60 * beat) * on_fire)
		var bone: int = skel.find_bone("Spine")
		if bone == -1 or absf(amount) < 0.01:
			return
		var pose: Transform3D = skel.get_bone_global_pose(bone)
		# The model's forward is -Z in the hero's space, whatever axes the skeleton uses
		var axis: Vector3 = (skel.global_basis.inverse() * (get_meta("model") as Node3D).global_basis.z).normalized()
		pose.basis = Basis(axis, -amount * deg_to_rad(24.0)) * pose.basis
		skel.set_bone_global_pose(bone, pose)

	# Feet on the floor in front of the seat and hands on the controls, or on the thighs of someone who only rides along
	func _sit_down(skel: Skeleton3D) -> void:
		var model: Transform3D = skel.global_transform.affine_inverse() * (get_meta("model") as Node3D).global_transform.orthonormalized()
		var hips: Vector3 = Vector3(0.0, SIT_HEIGHT + 0.11, 0.0)
		if sit == &"bike":
			_bend(skel, "Spine", deg_to_rad(-26.0))
			_bend(skel, "Head", deg_to_rad(20.0))
		for side: Array in [[".L", -1.0], [".R", 1.0]]:
			if sit != &"helm":
				var foot: Transform3D = model.affine_inverse() * skel.get_bone_global_pose(skel.find_bone("Foot" + side[0]))
				var down: float = seat_drop + 0.11 - foot.origin.y
				foot.origin = hips + Vector3(0.13 * side[1], -down, -sqrt(maxf(0.12, 0.42 - down * down)))
				var knee := Vector3(0.1 * side[1], 1.0, -0.5)
				if sit == &"bike":
					foot.origin = hips + Vector3(0.24 * side[1], -down, -0.02)
					knee = Vector3(0.3 * side[1], 0.3, -1.0)
				_limb(skel, ["Thigh" + side[0], "Shin" + side[0], "Foot" + side[0]], model * foot, model.basis * knee)
			if not armed:
				var grip: Vector3 = {&"rider": Vector3(0.15, 0.13, -0.30), &"bike": Vector3(0.31, 0.14, -0.66), &"helm": Vector3(0.38, 0.14, -0.36)}.get(sit, Vector3(0.17, 0.24, -0.44))
				var hand: Transform3D = skel.get_bone_global_pose(skel.find_bone("Hand" + side[0]))
				hand.origin = model * (hips + Vector3(grip.x * side[1], grip.y, grip.z))
				_limb(skel, ["UpperArm" + side[0], "Forearm" + side[0], "Hand" + side[0]], hand, model.basis * Vector3(0.6 * side[1], -1.0, 0.4), true)
		for bone: String in ["Neck", "Head"]:
			_bend(skel, bone, look.x * 0.5, Vector3.UP)
			_bend(skel, bone, look.y * 0.35, Vector3.RIGHT.rotated(Vector3.UP, look.x * 0.5))

	func _carry_heavy(skel: Skeleton3D) -> void:
		var hand: int = skel.find_bone("Hand.R")
		var socket: int = skel.find_bone("WeaponSocket.R")
		var chest: int = skel.find_bone("Chest")
		if hand == -1 or socket == -1 or chest == -1:
			return
		# where the gun should be, in the skeleton's space: beside the right hip, barrels along the view
		var model: Basis = (skel.global_basis.inverse() * (get_meta("model") as Node3D).global_basis).orthonormalized()
		var barrels := heavy_gun.get_node_or_null("RotaryBarrels") as RotaryBarrels
		var kick: float = barrels.spin * randf() * 0.012 if barrels != null and barrels.is_firing() else 0.0
		var hold: Basis = model * Basis(Vector3.RIGHT, clampf(aim_pitch, -0.8, 0.8))
		var gun := Transform3D(hold, skel.get_bone_global_pose(chest).origin + model * Vector3(0.15, -0.23, -0.13) + hold.z * kick)
		var in_gun: Transform3D = (skel.get_bone_global_pose(socket) * heavy_gun.transform).affine_inverse() * skel.get_bone_global_pose(hand)
		_reach(skel, ".R", gun * in_gun, model * Vector3(0.5, -0.7, 0.6))
		# the left hand does the same as the right one, mirrored, at the fore grip
		var flip := Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
		var grip: Vector3 = (heavy_gun.find_child("ForeGrip", true, false) as Node3D).position + Vector3(0.0, -0.038, -0.012)
		_reach(skel, ".L", gun * Transform3D(flip * in_gun.basis * flip, grip + flip * in_gun.origin), model * Vector3(-0.8, -0.8, 0.1))

	func _reach(skel: Skeleton3D, side: String, to: Transform3D, pole: Vector3) -> void:
		_limb(skel, ["UpperArm" + side, "Forearm" + side, "Hand" + side], to, pole)

	# Bends one arm or leg so that its hand or foot arrives at a pose; the elbow points towards pole. A loose hand goes on from the forearm.
	func _limb(skel: Skeleton3D, bones: Array, to: Transform3D, pole: Vector3, loose: bool = false) -> void:
		var upper: int = skel.find_bone(bones[0])
		var fore: int = skel.find_bone(bones[1])
		var hand: int = skel.find_bone(bones[2])
		var a: Transform3D = skel.get_bone_global_pose(upper)
		var b: Transform3D = skel.get_bone_global_pose(fore)
		var c: Vector3 = skel.get_bone_global_pose(hand).origin
		var la: float = a.origin.distance_to(b.origin)
		var lb: float = b.origin.distance_to(c)
		var way: Vector3 = to.origin - a.origin
		var d: float = clampf(way.length(), absf(la - lb) + 0.01, la + lb - 0.002)
		way = way.normalized()
		var along: float = (la * la + d * d - lb * lb) / (2.0 * d)
		var elbow: Vector3 = way * along + (pole - way * pole.dot(way)).normalized() * sqrt(maxf(0.0, la * la - along * along))
		a.basis = Basis(Quaternion((b.origin - a.origin).normalized(), elbow.normalized())) * a.basis
		skel.set_bone_global_pose(upper, a)
		b = skel.get_bone_global_pose(fore)
		c = skel.get_bone_global_pose(hand).origin
		b.basis = Basis(Quaternion((c - b.origin).normalized(), (a.origin + way * d - b.origin).normalized())) * b.basis
		skel.set_bone_global_pose(fore, b)
		if not loose:
			skel.set_bone_global_pose(hand, Transform3D(to.basis.orthonormalized(), skel.get_bone_global_pose(hand).origin))

	func _bend(skel: Skeleton3D, bone_name: String, angle: float, about: Vector3 = Vector3.RIGHT) -> void:
		var bone: int = skel.find_bone(bone_name)
		if bone == -1:
			return
		var pose: Transform3D = skel.get_bone_global_pose(bone)
		pose.basis = Basis((skel.global_basis.inverse() * ((get_meta("model") as Node3D).global_basis * about)).normalized(), angle) * pose.basis
		skel.set_bone_global_pose(bone, pose)


func setup(model_root: Node3D) -> bool:
	anim_player = _find_first(model_root, "AnimationPlayer") as AnimationPlayer
	skeleton = _find_first(model_root, "Skeleton3D") as Skeleton3D
	if anim_player == null or skeleton == null:
		push_error("HeroAnimator: missing AnimationPlayer or Skeleton3D in hero model")
		return false

	_lean_mod = _LeanModifier.new()
	_lean_mod.set_meta("model", model_root)
	skeleton.add_child(_lean_mod)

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
	if _lean_mod != null and _lean_mod.heavy_gun != null:
		# rolls, flips and throws need their own arms
		_lean_mod.gun_held = _override_timer <= 0.0 and not _current_loco_state in [&"dodge_roll", &"double_jump_flip"] \
				and (_action_anim_node.animation == &"blaster_fire_recoil" or not anim_tree.get("parameters/ActionShot/active"))


## The machine gun in the hero's hand, or null for every gun that one arm can hold
func hold_heavy_gun(gun: Node3D) -> void:
	if _lean_mod != null:
		_lean_mod.heavy_gun = gun


func set_aim_pitch(pitch: float) -> void:
	if _lean_mod != null:
		_lean_mod.aim_pitch = pitch


func set_lean(amount: float) -> void:
	if _lean_mod != null:
		_lean_mod.amount = amount


## How a sitting hero sits, one of SITTING or "" to stand up. drop: how high the cushion is above the floor.
func set_sitting(how: StringName, drop: float = 0.45) -> void:
	if _lean_mod != null:
		_lean_mod.sit = how
		_lean_mod.seat_drop = drop


func get_sitting() -> StringName:
	return _lean_mod.sit if _lean_mod != null else &""


## Where a sitting head looks, seen from the seat
func set_look(yaw: float, pitch: float) -> void:
	if _lean_mod != null:
		_lean_mod.look = Vector2(clampf(yaw, -1.3, 1.3), clampf(pitch, -1.0, 1.0))


func set_armed(on: bool) -> void:
	if _lean_mod != null:
		_lean_mod.armed = on


func set_on_fire(amount: float) -> void:
	if _lean_mod != null:
		_lean_mod.on_fire = amount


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
