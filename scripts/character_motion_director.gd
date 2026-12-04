extends Node
## Additive secondary motion for the imported weighted hero skeleton.

const BIND_WAIT_FRAMES := 180
const RESPONSE := 12.0
const MAX_DELTA := 0.05

var _hero: CharacterBody3D
var _skeleton: Skeleton3D
var _bone_indices: Dictionary = {}
var _base_positions: Dictionary = {}
var _base_rotations: Dictionary = {}
var _phase := 0.0
var _landing_time := 0.0
var _was_airborne := false
var _previous_velocity := Vector3.ZERO
var _pose_frames := 0
var _bind_attempts := 0
var _reported := false

func _ready() -> void:
	process_priority = 100
	set_process(true)

func _process(delta: float) -> void:
	var safe_delta := clampf(delta, 0.0, MAX_DELTA)
	if _skeleton == null or not is_instance_valid(_skeleton):
		_try_bind()
		return
	if _hero == null or not is_instance_valid(_hero):
		_skeleton = null
		return
	_step_pose(safe_delta)

func _try_bind() -> void:
	if _bind_attempts >= BIND_WAIT_FRAMES:
		return
	_bind_attempts += 1
	var candidate := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if candidate == null:
		return
	var rig := candidate.find_child("QuaterniusSuperhero_SkinnedModel", true, false)
	if rig == null:
		return
	var skeleton := rig.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.get_bone_count() < 24:
		return
	_hero = candidate
	_skeleton = skeleton
	for bone_name in ["pelvis", "spine_03", "neck_01", "Head", "foot_l", "foot_r", "clavicle_l", "clavicle_r"]:
		var bone_index := _skeleton.find_bone(bone_name)
		if bone_index >= 0:
			_bone_indices[bone_name] = bone_index
			_base_positions[bone_name] = _skeleton.get_bone_pose_position(bone_index)
			_base_rotations[bone_name] = _skeleton.get_bone_pose_rotation(bone_index)
	_previous_velocity = _hero.velocity
	_was_airborne = not _hero.is_on_floor()
	print("CHARACTER_MOTION_DIRECTOR=READY|BONES=%d|WEIGHTED_SKELETON=YES|ADDITIVE=YES" % _bone_indices.size())
	_register_qa()

func _register_qa() -> void:
	var scene_root := get_tree().current_scene
	var runner := scene_root.find_child("InGameSelfTest", true, false) if scene_root != null else null
	if runner == null or not runner.has_method("_check"):
		return
	runner.call("_check", "character_motion_director_bound", _skeleton != null and _bone_indices.size() >= 8, "Additive motion director bound to the live weighted hero skeleton")
	runner.call("_check", "character_motion_bone_coverage", _bone_indices.has("pelvis") and _bone_indices.has("spine_03") and _bone_indices.has("neck_01") and _bone_indices.has("Head") and _bone_indices.has("foot_l") and _bone_indices.has("foot_r") and _base_rotations.size() == _bone_indices.size(), "Pelvis, spine, neck, head and both feet have cached pose baselines")
	var probe_base := Quaternion.from_euler(Vector3(0.04, -0.08, 0.02))
	var probe_offset := Vector3(0.12, -0.04, 0.07)
	var probe_target := _compose_pose_rotation(probe_base, probe_offset)
	var stable_probe := probe_base
	var accumulating_probe := probe_base
	var probe_blend := 1.0 - exp(-RESPONSE / 60.0)
	for _frame_index in range(120):
		stable_probe = stable_probe.slerp(probe_target, probe_blend)
		var accumulating_target := _compose_pose_rotation(accumulating_probe, probe_offset)
		accumulating_probe = accumulating_probe.slerp(accumulating_target, probe_blend)
	var stable_error := stable_probe.angle_to(probe_target)
	var accumulated_drift := accumulating_probe.angle_to(probe_target)
	runner.call("_check", "character_motion_rotation_no_accumulation", stable_error < 0.001 and accumulated_drift > 0.1, "Baseline-relative secondary rotations converge instead of accumulating each frame")

func _step_pose(delta: float) -> void:
	var horizontal := Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)
	var speed := horizontal.length()
	var speed_ratio := clampf(speed / maxf(float(_hero.get("ground_speed")), 0.1), 0.0, 1.35)
	var flying := bool(_hero.get("flying"))
	var boosting := bool(_hero.get("boost_active"))
	var grounded := _hero.is_on_floor() and not flying
	var cadence := lerpf(5.2, 9.4, clampf(speed_ratio, 0.0, 1.0))
	_phase = fposmod(_phase + delta * cadence, TAU)
	var gait := sin(_phase) * speed_ratio if grounded else 0.0
	var opposite_gait := sin(_phase + PI) * speed_ratio if grounded else 0.0
	var vertical_speed := _hero.velocity.y
	var acceleration_vector := (horizontal - Vector3(_previous_velocity.x, 0.0, _previous_velocity.z)) / maxf(delta, 0.001)
	var forward_acceleration := acceleration_vector.dot(horizontal.normalized()) if speed > 0.25 else 0.0
	_previous_velocity = _hero.velocity

	var combat_timer := float(_hero.get("combat_pose_timer"))
	var combat_kind := str(_hero.get("combat_pose_kind"))
	var combat_weight := clampf(combat_timer / 0.52, 0.0, 1.0) * float(_hero.get("combat_pose_intensity"))
	var landing := _was_airborne and grounded
	if landing:
		_landing_time = 0.34
	_was_airborne = flying or not grounded
	_landing_time = maxf(0.0, _landing_time - delta)
	var landing_weight := smoothstep(0.0, 0.34, _landing_time)

	var pelvis_pitch := clampf(-forward_acceleration * 0.0035, -0.12, 0.15)
	var pelvis_roll := -float(_hero.get("flight_bank_angle")) * 0.18 if flying else clampf(-acceleration_vector.x * 0.002, -0.045, 0.045)
	var pelvis_yaw := clampf(-acceleration_vector.x * 0.0015, -0.06, 0.06)
	var spine_pitch := clampf(-vertical_speed * 0.012, -0.24, 0.24) if flying else -pelvis_pitch * 0.48
	var spine_roll := -float(_hero.get("flight_bank_angle")) * 0.28 if flying else -pelvis_roll * 0.45
	var neck_pitch := -spine_pitch * 0.45
	var head_pitch := -spine_pitch * 0.35
	var shoulder_counter := gait * 0.035
	var left_foot_pitch := -maxf(0.0, gait) * 0.22 if grounded else (0.10 if flying else 0.0)
	var right_foot_pitch := -maxf(0.0, opposite_gait) * 0.22 if grounded else (0.10 if flying else 0.0)
	var left_foot_roll := gait * 0.045 if grounded else 0.0
	var right_foot_roll := -gait * 0.045 if grounded else 0.0

	if flying:
		pelvis_pitch += -0.06 if boosting else -0.025
		spine_pitch += -0.055 if boosting else 0.0
		neck_pitch += 0.035
		head_pitch += 0.045
	if combat_weight > 0.0 and not flying:
		var recoil := 0.08 if combat_kind in ["heavy", "finisher", "geyser"] else 0.035
		spine_pitch += recoil * combat_weight
		pelvis_pitch -= recoil * 0.35 * combat_weight
	if landing_weight > 0.0:
		pelvis_pitch += 0.16 * landing_weight
		spine_pitch += 0.10 * landing_weight
		left_foot_pitch -= 0.08 * landing_weight
		right_foot_pitch -= 0.08 * landing_weight

	_add_rotation("pelvis", Vector3(pelvis_pitch, pelvis_yaw, pelvis_roll), delta)
	_add_rotation("spine_03", Vector3(spine_pitch, 0.0, spine_roll), delta)
	_add_rotation("neck_01", Vector3(neck_pitch, 0.0, 0.0), delta)
	_add_rotation("Head", Vector3(head_pitch, 0.0, 0.0), delta)
	_add_rotation("clavicle_l", Vector3(0.0, 0.0, shoulder_counter), delta)
	_add_rotation("clavicle_r", Vector3(0.0, 0.0, -shoulder_counter), delta)
	_add_rotation("foot_l", Vector3(left_foot_pitch, 0.0, left_foot_roll), delta)
	_add_rotation("foot_r", Vector3(right_foot_pitch, 0.0, right_foot_roll), delta)
	_set_pelvis_bob(grounded, speed_ratio)
	_pose_frames += 1
	if not _reported and _pose_frames >= 30:
		_reported = true
		print("CHARACTER_MOTION_PROFILE=ACTIVE|POSE_FRAMES=%d|GAIT=VELOCITY_DRIVEN|LANDING=BLENDED|FLIGHT=STREAMLINED" % _pose_frames)

static func _compose_pose_rotation(base_rotation: Quaternion, offset: Vector3) -> Quaternion:
	return base_rotation * Quaternion.from_euler(offset)

func _add_rotation(bone_name: String, offset: Vector3, delta: float) -> void:
	var bone_index := int(_bone_indices.get(bone_name, -1))
	if bone_index < 0:
		return
	var current := _skeleton.get_bone_pose_rotation(bone_index)
	var base_rotation: Quaternion = _base_rotations.get(bone_name, current)
	var target := _compose_pose_rotation(base_rotation, offset)
	var blend := 1.0 - exp(-RESPONSE * delta)
	_skeleton.set_bone_pose_rotation(bone_index, current.slerp(target, blend))

func _set_pelvis_bob(grounded: bool, speed_ratio: float) -> void:
	var bone_index := int(_bone_indices.get("pelvis", -1))
	if bone_index < 0:
		return
	var base_position: Vector3 = _base_positions.get("pelvis", _skeleton.get_bone_pose_position(bone_index))
	var bob := absf(sin(_phase * 2.0)) * 0.025 * speed_ratio if grounded else 0.0
	var landing_offset := _landing_time / 0.34 * 0.035
	_skeleton.set_bone_pose_position(bone_index, base_position + Vector3(0.0, bob - landing_offset, 0.0))
