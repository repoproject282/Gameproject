extends RefCounted
## Temporary close-up framing for the gameplay hero visual QA capture only.

const CLOSEUP_CAMERA_Z := 4.8
const CLOSEUP_FOV := 68.0
const ORBIT_YAW := 0.14
const FRONT_REVIEW_YAW := PI

var _hero: Node3D
var _pivot: Node3D
var _camera: Camera3D
var _initial_yaw := 0.0
var _initial_camera_position := Vector3.ZERO
var _initial_fov := 76.0
var _ready := false

func begin(hero: Node3D) -> bool:
	_hero = hero
	_pivot = hero.get_node_or_null("CameraPivot") as Node3D if hero != null else null
	_camera = hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D if hero != null else null
	if _hero == null or _pivot == null or _camera == null:
		push_error("Visual capture close-up requires the live hero camera rig.")
		return false
	_initial_yaw = _pivot.rotation.y
	_initial_camera_position = _camera.position
	_initial_fov = _camera.fov
	_ready = true
	return true

func update(progress: float) -> void:
	if not _ready or not is_instance_valid(_pivot) or not is_instance_valid(_camera):
		return
	var amount := clampf(progress, 0.0, 1.0)
	var eased := amount * amount * (3.0 - 2.0 * amount)
	_pivot.rotation.y = _initial_yaw + FRONT_REVIEW_YAW + sin(amount * TAU) * ORBIT_YAW
	var target_position := Vector3(_initial_camera_position.x, _initial_camera_position.y, CLOSEUP_CAMERA_Z)
	_camera.position = _initial_camera_position.lerp(target_position, eased)
	_camera.fov = lerpf(_initial_fov, CLOSEUP_FOV, eased)

func finish() -> float:
	var height_ratio := 0.0
	if _ready and is_instance_valid(_hero) and is_instance_valid(_camera):
		var feet := _camera.unproject_position(_hero.global_position + Vector3.UP * 0.12)
		var head := _camera.unproject_position(_hero.global_position + Vector3.UP * 2.42)
		height_ratio = absf(feet.y - head.y) / maxf(_camera.get_viewport().get_visible_rect().size.y, 1.0)
	if _ready:
		if is_instance_valid(_camera):
			_camera.position = _initial_camera_position
			_camera.fov = _initial_fov
		if is_instance_valid(_pivot):
			_pivot.rotation.y = _initial_yaw
	_ready = false
	return height_ratio
