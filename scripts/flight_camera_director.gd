extends Node
## Flight camera framing: smoothly increases chase distance/height as velocity rises.
## Does not replace camera input, renderer, or physical movement.

const BASE_CAMERA_POSITION := Vector3(0.0, 2.0, 7.5)
const MAX_PULLBACK := 4.2
const MAX_RAISE := 1.45
const BOOST_PULLBACK := 1.15
const RESPONSE := 3.8
const MAX_BANK_ROLL := deg_to_rad(7.0)
const MAX_LATERAL_CAMERA_OFFSET := 0.38
const FLIGHT_PITCH_BASE := -12.0
const FLIGHT_PITCH_HIGH_SPEED := -7.5

var hero: CharacterBody3D
var camera: Camera3D
var base_position := BASE_CAMERA_POSITION
var base_pitch := deg_to_rad(FLIGHT_PITCH_BASE)
var base_roll := 0.0
var installed := false

func _ready() -> void:
	call_deferred("_bind_camera")

func _bind_camera() -> void:
	for frame_index in range(20):
		await get_tree().process_frame
		hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if hero != null:
			camera = hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D
			if camera != null:
				base_position = camera.position
				base_pitch = camera.rotation.x
				base_roll = camera.rotation.z
				installed = true
				print("FLIGHT_CAMERA_DIRECTOR=READY|CAMERA=BOUND|BASE_POS=", base_position)
				return
	push_error("FlightCameraDirector could not bind the hero camera.")

func _process(delta: float) -> void:
	if not installed or hero == null or camera == null or not is_instance_valid(hero) or not is_instance_valid(camera):
		return
	var speed := Vector2(hero.velocity.x, hero.velocity.z).length()
	var base_speed := maxf(float(hero.get("flight_speed")), 1.0)
	var flying := bool(hero.get("flying"))
	var boost := bool(hero.get("boost_active"))
	var target_position := base_position
	var target_pitch := base_pitch
	var target_roll := base_roll
	if flying:
		var flight_ratio := clampf(speed / (base_speed * 1.25), 0.0, 1.0)
		var horizontal_velocity := Vector3(hero.velocity.x, 0.0, hero.velocity.z)
		var lateral_ratio := clampf(hero.global_basis.x.dot(horizontal_velocity) / maxf(speed, 1.0), -1.0, 1.0)
		# Tuned: the camera rolls and offsets gently into lateral acceleration, so turns read as banking rather than sideways sliding.
		target_position.z += MAX_PULLBACK * flight_ratio + (BOOST_PULLBACK if boost else 0.0)
		target_position.y += MAX_RAISE * flight_ratio
		target_position.x += lateral_ratio * MAX_LATERAL_CAMERA_OFFSET * flight_ratio
		target_pitch = lerpf(base_pitch, deg_to_rad(FLIGHT_PITCH_HIGH_SPEED), flight_ratio)
		target_pitch -= clampf(hero.velocity.y * 0.0015, -0.045, 0.045)
		target_roll = -lateral_ratio * MAX_BANK_ROLL * flight_ratio
	var blend := clampf(delta * RESPONSE, 0.0, 1.0)
	camera.position = camera.position.lerp(target_position, blend)
	camera.rotation.x = lerpf(camera.rotation.x, target_pitch, blend)
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, blend)
