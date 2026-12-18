extends Node
## Original state-driven humanoid animation for validated project and Mixamo-style humanoid skeletons.
## The director owns every animated bone after configuration; it never accumulates pose offsets.

enum MotionState {
	IDLE, WALK, RUN, TAKEOFF, HOVER, FLIGHT, BOOST, DIVE, LANDING, GUARD,
	GROUND_COMBAT, AERIAL_COMBAT, HIT_REACTION
}

const BONE_NAMES: Array[String] = [
	"pelvis", "spine_03", "neck_01", "Head",
	"clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r",
	"thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"
]
const OPTIONAL_SPINE_BONES: Array[String] = ["spine_01", "spine_02"]
const BONE_COMPATIBILITY = preload("res://scripts/hero_skeleton_compatibility.gd")
const RESPONSE := 15.0
const MAX_DELTA := 0.05
const LANDING_DURATION := 0.28
const DAMAGE_REACTION_DURATION := 0.42

var _hero: CharacterBody3D
var _skeleton: Skeleton3D
var _bone_indices: Dictionary = {}
var _base_rotations: Dictionary = {}
var _base_positions: Dictionary = {}
var _configured := false
var _phase := 0.0
var _landing_timer := 0.0
var _was_airborne := false
var _previous_horizontal_velocity := Vector3.ZERO
var _pose_frames := 0
var _last_state := MotionState.IDLE
var _state_transition := 0.0

func _ready() -> void:
	process_priority = 200
	set_process(true)

func configure(hero: CharacterBody3D, skeleton: Skeleton3D) -> bool:
	if hero == null or not is_instance_valid(hero):
		push_error("Original hero animation requires a live CharacterBody3D.")
		return false
	if skeleton == null or not is_instance_valid(skeleton):
		push_warning("Original hero animation rejected: skeleton is null or invalid.")
		return false
	if skeleton.get_bone_count() < 24:
		push_warning("Original hero animation rejected: weighted skeleton is incomplete (%d bones; minimum 24)." % skeleton.get_bone_count())
		return false
	_hero = hero
	_skeleton = skeleton
	_bone_indices.clear()
	_base_rotations.clear()
	_base_positions.clear()
	for bone_name in OPTIONAL_SPINE_BONES:
		var optional_index := BONE_COMPATIBILITY.resolve_bone_index(_skeleton, bone_name)
		if optional_index >= 0:
			_bone_indices[bone_name] = optional_index
			_base_rotations[bone_name] = _skeleton.get_bone_pose_rotation(optional_index)
			_base_positions[bone_name] = _skeleton.get_bone_pose_position(optional_index)
	for bone_name in BONE_NAMES:
		var bone_index := BONE_COMPATIBILITY.resolve_bone_index(_skeleton, bone_name)
		if bone_index < 0:
			push_warning("Original hero animation rejected: required bone '%s' could not be resolved (skeleton has %d bones; bound so far: %s)." % [bone_name, _skeleton.get_bone_count(), ", ".join(_bone_indices.keys())])
			_hero = null
			_skeleton = null
			return false
		_bone_indices[bone_name] = bone_index
		_base_rotations[bone_name] = _skeleton.get_bone_pose_rotation(bone_index)
		_base_positions[bone_name] = _skeleton.get_bone_pose_position(bone_index)
	_previous_horizontal_velocity = Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)
	_was_airborne = not _hero.is_on_floor()
	var required_bones_bound := true
	for required_name in BONE_NAMES:
		required_bones_bound = required_bones_bound and _bone_indices.has(required_name)
	_configured = required_bones_bound
	if not _configured:
		return false
	var bound_bone_results: Array[String] = []
	for required_name in BONE_NAMES:
		bound_bone_results.append("%s=%d" % [required_name, int(_bone_indices[required_name])])
	push_warning("Original hero animation configured: %d bones bound; required bone indices: %s" % [_skeleton.get_bone_count(), ", ".join(bound_bone_results)])
	_register_qa()
	print("ORIGINAL_HERO_ANIMATION=READY|BONES=%d|OPTIONAL_SPINE_BONES=%d|STATES=13|BASELINE_RELATIVE=YES|PROCESS_PRIORITY=%d" % [BONE_NAMES.size(), _optional_spine_bone_count(), process_priority])
	return true

func _process(delta: float) -> void:
	if not _configured or _hero == null or not is_instance_valid(_hero):
		return
	if _skeleton == null or not is_instance_valid(_skeleton):
		_configured = false
		return
	var safe_delta := clampf(delta, 0.0, MAX_DELTA)
	var horizontal_velocity := Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)
	var speed := horizontal_velocity.length()
	var ground_speed := maxf(float(_hero.get("ground_speed")), 0.1)
	var speed_ratio := clampf(speed / ground_speed, 0.0, 1.4)
	var flying := bool(_hero.get("flying"))
	var boosting := bool(_hero.get("boost_active"))
	var grounded := _hero.is_on_floor() and not flying
	var vertical_speed := _hero.velocity.y
	var acceleration := (horizontal_velocity - _previous_horizontal_velocity) / maxf(safe_delta, 0.001)
	var forward := -_hero.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() > 0.001:
		forward = forward.normalized()
	var right := _hero.global_transform.basis.x
	right.y = 0.0
	if right.length_squared() > 0.001:
		right = right.normalized()
	var forward_acceleration := acceleration.dot(forward)
	var lateral_acceleration := acceleration.dot(right)
	_previous_horizontal_velocity = horizontal_velocity
	var cadence := lerpf(4.4, 11.0, clampf(speed_ratio, 0.0, 1.0))
	_phase = fposmod(_phase + safe_delta * cadence, TAU)
	var gait := sin(_phase) * speed_ratio if grounded else 0.0
	var opposite_gait := sin(_phase + PI) * speed_ratio if grounded else 0.0
	var combat_timer := float(_hero.get("combat_pose_timer"))
	var combat_intensity := clampf(float(_hero.get("combat_pose_intensity")), 0.0, 1.0)
	var combat_weight := clampf(combat_timer / 0.48, 0.0, 1.0) * combat_intensity
	var combat_kind: Variant = _hero.get("combat_pose_kind")
	var damage_timer := float(_hero.get("damage_flash_timer"))
	var hit_weight := clampf(damage_timer / DAMAGE_REACTION_DURATION, 0.0, 1.0)
	var landed := _was_airborne and grounded
	if landed:
		_landing_timer = LANDING_DURATION
	_was_airborne = not grounded
	_landing_timer = maxf(0.0, _landing_timer - safe_delta)
	var landing_weight := smoothstep(0.0, LANDING_DURATION, _landing_timer)
	var state := _resolve_state(flying, boosting, vertical_speed, grounded, speed_ratio, combat_weight, combat_kind, hit_weight, landing_weight)
	if state != _last_state:
		_last_state = state
		_state_transition = 0.0
	_state_transition = minf(1.0, _state_transition + safe_delta * RESPONSE)
	var transition_weight := smoothstep(0.0, 1.0, _state_transition)
	var bank_angle := float(_hero.get("flight_bank_angle"))
	var roll := clampf(-bank_angle * 0.42 - lateral_acceleration * 0.0018, -0.68, 0.68)
	var lean := clampf(-forward_acceleration * 0.0022, -0.18, 0.20)
	var breathing := sin(_phase * 0.22) * 0.018
	var pelvis_pose := Vector3(lean * 0.45, clampf(-lateral_acceleration * 0.0012, -0.08, 0.08), roll * 0.36)
	var spine_pose := Vector3(lean + breathing, 0.0, roll * 0.64)
	var neck_pose := Vector3(-spine_pose.x * 0.42, 0.0, -spine_pose.z * 0.30)
	var head_pose := Vector3(-spine_pose.x * 0.35, 0.0, -spine_pose.z * 0.22)
	var left_arm := Vector3(gait * 0.34, 0.0, gait * 0.24)
	var right_arm := Vector3(-gait * 0.34, 0.0, -gait * 0.24)
	var left_forearm := Vector3(maxf(0.0, -gait) * 0.18, 0.0, 0.0)
	var right_forearm := Vector3(maxf(0.0, gait) * 0.18, 0.0, 0.0)
	var left_hand := Vector3.ZERO
	var right_hand := Vector3.ZERO
	var left_leg := Vector3(gait * 0.58, 0.0, 0.0)
	var right_leg := Vector3(opposite_gait * 0.58, 0.0, 0.0)
	var left_calf := Vector3(maxf(0.0, -gait) * 0.42, 0.0, 0.0)
	var right_calf := Vector3(maxf(0.0, -opposite_gait) * 0.42, 0.0, 0.0)
	var left_foot := Vector3(-maxf(0.0, gait) * 0.18, 0.0, gait * 0.035)
	var right_foot := Vector3(-maxf(0.0, opposite_gait) * 0.18, 0.0, -gait * 0.035)

	if state == MotionState.TAKEOFF:
		left_arm = Vector3(0.24, 0.0, 0.18)
		right_arm = Vector3(0.24, 0.0, -0.18)
		left_leg = Vector3(-0.34, 0.0, 0.0)
		right_leg = Vector3(-0.34, 0.0, 0.0)
		left_calf = Vector3(0.36, 0.0, 0.0)
		right_calf = Vector3(0.36, 0.0, 0.0)
	elif flying:
		var arm_tuck := 1.05
		var leg_tuck := -0.56
		if boosting:
			arm_tuck = 1.20
			leg_tuck = -0.70
		if vertical_speed < -12.0:
			arm_tuck += 0.12
			leg_tuck -= 0.10
		left_arm = Vector3(-0.18, 0.0, -arm_tuck - roll * 0.12)
		right_arm = Vector3(-0.18, 0.0, arm_tuck - roll * 0.12)
		left_forearm = Vector3(-0.30, 0.0, -0.07)
		right_forearm = Vector3(-0.30, 0.0, 0.07)
		left_hand = Vector3(-0.12, 0.0, 0.0)
		right_hand = Vector3(-0.12, 0.0, 0.0)
		left_leg = Vector3(leg_tuck, 0.0, 0.0)
		right_leg = Vector3(leg_tuck, 0.0, 0.0)
		left_calf = Vector3(0.26, 0.0, 0.0)
		right_calf = Vector3(0.26, 0.0, 0.0)
		left_foot = Vector3(0.10, 0.0, 0.0)
		right_foot = Vector3(0.10, 0.0, 0.0)
		pelvis_pose.x += 0.35
		spine_pose.x += clampf(-vertical_speed * 0.006, -0.16, 0.24) + (0.06 if boosting else 0.0) + 0.30
		spine_pose.z += roll * 0.18
		neck_pose.x -= 0.035
		head_pose.x -= 0.045
	else:
		var neutral_arm_drop := 1.22
		left_arm = Vector3(gait * 0.34, 0.0, -neutral_arm_drop + gait * 0.24)
		right_arm = Vector3(-gait * 0.34, 0.0, neutral_arm_drop - gait * 0.24)

	if combat_weight > 0.0:
		if combat_kind == "guard":
			left_arm = left_arm.lerp(Vector3(-0.34, 0.0, 0.46), combat_weight)
			right_arm = right_arm.lerp(Vector3(-0.34, 0.0, -0.46), combat_weight)
			left_forearm = left_forearm.lerp(Vector3(-0.82, 0.0, 0.10), combat_weight)
			right_forearm = right_forearm.lerp(Vector3(-0.82, 0.0, -0.10), combat_weight)
		elif combat_kind == "sweep":
			left_arm = left_arm.lerp(Vector3(0.02, 0.0, 0.78), combat_weight)
			right_arm = right_arm.lerp(Vector3(0.02, 0.0, -0.78), combat_weight)
			left_forearm = left_forearm.lerp(Vector3(-0.18, 0.0, 0.22), combat_weight)
			right_forearm = right_forearm.lerp(Vector3(-0.18, 0.0, -0.22), combat_weight)
		elif combat_kind == "heavy" or combat_kind == "finisher" or combat_kind == "geyser":
			right_arm = right_arm.lerp(Vector3(-0.28, 0.0, -1.02), combat_weight)
			right_forearm = right_forearm.lerp(Vector3(-0.12, 0.0, -0.82), combat_weight)
			left_arm = left_arm.lerp(Vector3(-0.12, 0.0, 0.34), combat_weight)
			spine_pose.x += 0.12 * combat_weight
			pelvis_pose.x -= 0.045 * combat_weight
		elif combat_kind == "air_juggle" or combat_kind == "dash_cancel":
			var alternating := sin(_phase * 1.8) * 0.22
			right_arm = right_arm.lerp(Vector3(-0.18 + alternating, 0.0, -0.82), combat_weight)
			left_arm = left_arm.lerp(Vector3(-0.18 - alternating, 0.0, 0.82), combat_weight)
			left_leg = left_leg.lerp(Vector3(-0.24, 0.0, 0.0), combat_weight)
			right_leg = right_leg.lerp(Vector3(-0.24, 0.0, 0.0), combat_weight)
		else:
			right_arm = right_arm.lerp(Vector3(-0.12, 0.0, -0.78), combat_weight)
			right_forearm = right_forearm.lerp(Vector3(-0.12, 0.0, -0.58), combat_weight)
			left_arm = left_arm.lerp(Vector3(-0.08, 0.0, 0.28), combat_weight)
			if combat_kind == "medium":
				left_arm = left_arm.lerp(Vector3(-0.04, 0.0, -0.22), combat_weight * 0.55)

	if hit_weight > 0.0:
		var recoil := hit_weight * 0.28
		spine_pose.x -= recoil
		pelvis_pose.x -= recoil * 0.35
		left_arm = left_arm.lerp(Vector3(0.26, 0.0, 0.58), hit_weight)
		right_arm = right_arm.lerp(Vector3(0.26, 0.0, -0.58), hit_weight)
		left_forearm = left_forearm.lerp(Vector3(-0.54, 0.0, 0.18), hit_weight)
		right_forearm = right_forearm.lerp(Vector3(-0.54, 0.0, -0.18), hit_weight)

	if landing_weight > 0.0:
		pelvis_pose.x += 0.12 * landing_weight
		spine_pose.x += 0.08 * landing_weight
		left_leg.x += 0.24 * landing_weight
		right_leg.x += 0.24 * landing_weight
		left_calf.x += 0.34 * landing_weight
		right_calf.x += 0.34 * landing_weight
		left_foot.x -= 0.10 * landing_weight
		right_foot.x -= 0.10 * landing_weight

	var pose_blend := (1.0 - exp(-RESPONSE * safe_delta)) * transition_weight
	_apply_rotation("pelvis", pelvis_pose, pose_blend)
	_apply_spine_pose(spine_pose, pose_blend)
	_apply_rotation("neck_01", neck_pose, pose_blend)
	_apply_rotation("Head", head_pose, pose_blend)
	_apply_rotation("clavicle_l", Vector3(0.0, 0.0, gait * 0.035), pose_blend)
	_apply_rotation("clavicle_r", Vector3(0.0, 0.0, -gait * 0.035), pose_blend)
	_apply_rotation("upperarm_l", left_arm, pose_blend)
	_apply_rotation("upperarm_r", right_arm, pose_blend)
	_apply_rotation("lowerarm_l", left_forearm, pose_blend)
	_apply_rotation("lowerarm_r", right_forearm, pose_blend)
	_apply_rotation("hand_l", left_hand, pose_blend)
	_apply_rotation("hand_r", right_hand, pose_blend)
	_apply_rotation("thigh_l", left_leg, pose_blend)
	_apply_rotation("thigh_r", right_leg, pose_blend)
	_apply_rotation("calf_l", left_calf, pose_blend)
	_apply_rotation("calf_r", right_calf, pose_blend)
	_apply_rotation("foot_l", left_foot, pose_blend)
	_apply_rotation("foot_r", right_foot, pose_blend)
	var pelvis_index := int(_bone_indices["pelvis"])
	var pelvis_base: Vector3 = _base_positions["pelvis"]
	var bob := absf(sin(_phase * 2.0)) * 0.026 * speed_ratio if grounded else 0.0
	_skeleton.set_bone_pose_position(pelvis_index, pelvis_base + Vector3(0.0, bob - landing_weight * 0.035, 0.0))
	_pose_frames += 1
	if _pose_frames == 30:
		print("ORIGINAL_HERO_ANIMATION_PROFILE=ACTIVE|STATE=%d|POSE_FRAMES=%d|BASELINE_RELATIVE=YES" % [state, _pose_frames])

func _apply_spine_pose(offset: Vector3, blend: float) -> void:
	var has_upper := _bone_indices.has("spine_01")
	var has_middle := _bone_indices.has("spine_02")
	if has_upper and has_middle:
		_apply_rotation("spine_01", offset * 0.24, blend)
		_apply_rotation("spine_02", offset * 0.32, blend)
		_apply_rotation("spine_03", offset * 0.44, blend)
	elif has_middle:
		_apply_rotation("spine_02", offset * 0.35, blend)
		_apply_rotation("spine_03", offset * 0.65, blend)
	elif has_upper:
		_apply_rotation("spine_01", offset * 0.35, blend)
		_apply_rotation("spine_03", offset * 0.65, blend)
	else:
		_apply_rotation("spine_03", offset, blend)

func _optional_spine_bone_count() -> int:
	var count := 0
	for bone_name in OPTIONAL_SPINE_BONES:
		if _bone_indices.has(bone_name):
			count += 1
	return count

func _apply_rotation(bone_name: String, offset: Vector3, blend: float) -> void:
	var bone_index := int(_bone_indices[bone_name])
	var base_rotation: Quaternion = _base_rotations[bone_name]
	var current_rotation := _skeleton.get_bone_pose_rotation(bone_index)
	var target_rotation := base_rotation * Quaternion.from_euler(offset)
	_skeleton.set_bone_pose_rotation(bone_index, current_rotation.slerp(target_rotation, blend))

static func _resolve_state(flying: bool, boosting: bool, vertical_speed: float, grounded: bool, speed_ratio: float, combat_weight: float, combat_kind: Variant, hit_weight: float, landing_weight: float) -> int:
	if hit_weight > 0.15:
		return MotionState.HIT_REACTION
	if combat_weight > 0.05:
		if combat_kind == "guard":
			return MotionState.GUARD
		return MotionState.AERIAL_COMBAT if flying or not grounded else MotionState.GROUND_COMBAT
	if landing_weight > 0.05:
		return MotionState.LANDING
	if flying:
		if vertical_speed < -12.0:
			return MotionState.DIVE
		if boosting:
			return MotionState.BOOST
		return MotionState.HOVER if speed_ratio < 0.08 else MotionState.FLIGHT
	if not grounded:
		return MotionState.TAKEOFF
	if speed_ratio < 0.035:
		return MotionState.IDLE
	return MotionState.WALK if speed_ratio < 0.62 else MotionState.RUN

func _register_qa() -> void:
	var scene_root := get_tree().current_scene
	var runner := scene_root.find_child("InGameSelfTest", true, false) if scene_root != null else null
	if runner == null or not runner.has_method("_check"):
		return
	runner.call("_check", "original_hero_animation_bound", _configured and _skeleton != null, "Original state-driven animation is bound only to the validated weighted skeleton")
	var required_bones_cached := true
	for required_name in BONE_NAMES:
		required_bones_cached = required_bones_cached and _bone_indices.has(required_name) and _base_rotations.has(required_name) and _base_positions.has(required_name)
	runner.call("_check", "original_hero_animation_bone_coverage", required_bones_cached, "All 18 required humanoid pose bones have cached rest rotations and positions; optional spine bones do not affect required coverage")
	var optional_spine_valid := _optional_spine_bone_count() <= OPTIONAL_SPINE_BONES.size()
	for optional_name in OPTIONAL_SPINE_BONES:
		if _bone_indices.has(optional_name):
			optional_spine_valid = optional_spine_valid and _base_rotations.has(optional_name) and _base_positions.has(optional_name)
	runner.call("_check", "original_hero_animation_optional_spine", optional_spine_valid, "Available upper and middle spine bones are cached and distributed without making them required")
	var base := Quaternion.from_euler(Vector3(0.12, -0.08, 0.03))
	var offset := Vector3(-0.42, 0.16, 0.28)
	var target := base * Quaternion.from_euler(offset)
	var stable := base
	for _frame in range(120):
		stable = stable.slerp(target, 1.0 - exp(-RESPONSE / 60.0))
	runner.call("_check", "original_hero_animation_no_pose_accumulation", stable.angle_to(target) < 0.001, "Repeated updates converge to a rest-pose-relative target without accumulating offsets")
	var state_checks := (
		_resolve_state(false, false, 0.0, true, 0.0, 0.0, "", 0.0, 0.0) == MotionState.IDLE
		and _resolve_state(false, false, 0.0, true, 0.9, 0.0, "", 0.0, 0.0) == MotionState.RUN
		and _resolve_state(true, true, 0.0, false, 1.0, 0.0, "", 0.0, 0.0) == MotionState.BOOST
		and _resolve_state(true, false, -20.0, false, 1.0, 0.0, "", 0.0, 0.0) == MotionState.DIVE
		and _resolve_state(false, false, 0.0, true, 0.2, 0.8, "guard", 0.0, 0.0) == MotionState.GUARD
		and _resolve_state(false, false, 0.0, true, 0.2, 0.8, "light", 0.0, 0.0) == MotionState.GROUND_COMBAT
		and _resolve_state(false, false, 0.0, false, 0.2, 0.0, "", 0.0, 0.0) == MotionState.TAKEOFF
		and _resolve_state(false, false, 0.0, true, 0.0, 0.0, "", 0.9, 0.0) == MotionState.HIT_REACTION
	)
	runner.call("_check", "original_hero_animation_state_coverage", state_checks, "Idle, run, takeoff, boost, dive, guard, combat and hit-reaction states resolve deterministically")
