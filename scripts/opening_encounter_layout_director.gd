extends Node
## Keeps the opening training opponent out of the hero's initial camera centreline.
## The enemy controller, collision and combat behaviour remain unchanged.

const OPENING_LATERAL_OFFSET := 4.8
const MIN_FORWARD_ALIGNMENT := 0.92

var _resolved := false

static func resolve_camera_safe_spawn(hero_transform: Transform3D, target_position: Vector3,
		lateral_offset: float = OPENING_LATERAL_OFFSET,
		min_forward_alignment: float = MIN_FORWARD_ALIGNMENT) -> Vector3:
	var offset := target_position - hero_transform.origin
	var flat_offset := Vector3(offset.x, 0.0, offset.z)
	var flat_forward := -hero_transform.basis.z
	flat_forward.y = 0.0
	var flat_right := hero_transform.basis.x
	flat_right.y = 0.0
	if flat_offset.length_squared() < 0.0001 or flat_forward.length_squared() < 0.0001 or flat_right.length_squared() < 0.0001:
		return target_position
	var alignment := flat_forward.normalized().dot(flat_offset.normalized())
	if alignment < min_forward_alignment:
		return target_position
	return target_position - flat_right.normalized() * maxf(0.0, lateral_offset)

static func run_layout_contract() -> bool:
	var hero_transform := Transform3D.IDENTITY
	var centred_target := Vector3(0.0, 0.05, -8.0)
	var moved := resolve_camera_safe_spawn(hero_transform, centred_target)
	var aligned_ok := is_equal_approx(moved.x, -OPENING_LATERAL_OFFSET)
	aligned_ok = aligned_ok and is_equal_approx(moved.y, centred_target.y) and is_equal_approx(moved.z, centred_target.z)
	var already_clear := Vector3(-6.0, 0.05, -8.0)
	var clear_ok := resolve_camera_safe_spawn(hero_transform, already_clear).is_equal_approx(already_clear)
	var behind := Vector3(0.0, 0.05, 8.0)
	var behind_ok := resolve_camera_safe_spawn(hero_transform, behind).is_equal_approx(behind)
	var zero_distance_ok := resolve_camera_safe_spawn(hero_transform, Vector3.ZERO).is_equal_approx(Vector3.ZERO)
	var passed := aligned_ok and clear_ok and behind_ok and zero_distance_ok
	print("OPENING_ENCOUNTER_LAYOUT_CONTRACT=%s|CHECKS=4" % ("PASS" if passed else "FAIL"))
	return passed

func _ready() -> void:
	if not run_layout_contract():
		push_error("Opening encounter camera-lane layout contract failed.")
	set_process(true)

func _process(_delta: float) -> void:
	if _resolved:
		set_process(false)
		return
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	var target := get_tree().get_first_node_in_group("training_targets") as Node3D
	if hero == null or target == null:
		return
	_resolved = true
	if target.name == "CombatClipTrainingTarget":
		print("OPENING_ENCOUNTER_CAMERA_LANE=SKIPPED|REASON=COMBAT_CAPTURE_TARGET")
		set_process(false)
		return
	var previous_position := target.global_position
	var safe_position := resolve_camera_safe_spawn(hero.global_transform, previous_position)
	if not safe_position.is_equal_approx(previous_position):
		target.global_position = safe_position
		print("OPENING_ENCOUNTER_CAMERA_LANE=ADJUSTED|OFFSET_M=%.1f|SIDE=LEFT" % OPENING_LATERAL_OFFSET)
	else:
		print("OPENING_ENCOUNTER_CAMERA_LANE=UNCHANGED|REASON=ALREADY_OFF_AXIS")
	set_process(false)
