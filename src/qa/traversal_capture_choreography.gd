extends Node
## Deterministic flight controls for the ordinary Clip A traversal render.
## Only active for --capture-clip-a; never injects input during normal gameplay.

const START_DELAY := 0.24
const TOGGLE_RELEASE_TIME := 0.34
const ASCEND_RELEASE_TIME := 1.55
const DIVE_START_TIME := 4.40
const DIVE_RELEASE_TIME := 5.05
const REVIEW_TIME := 8.90

var hero: CharacterBody3D
var hero_camera: Camera3D
var capture_active := false
var elapsed := 0.0
var start_position := Vector3.ZERO
var maximum_altitude := 0.0
var maximum_horizontal_speed := 0.0
var maximum_boost_speed := 0.0
var maximum_camera_fov := 0.0
var flight_seen := false
var boost_seen := false
var dive_seen := false
var toggle_sent := false
var toggle_released := false
var ascend_released := false
var dive_sent := false
var dive_released := false
var review_finished := false

func _ready() -> void:
	if not OS.get_cmdline_user_args().has("--capture-clip-a"):
		set_process(false)
		queue_free()
		return
	_bind_capture_hero.call_deferred()

func _bind_capture_hero() -> void:
	for attempt in range(30):
		hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if hero != null:
			break
		await get_tree().process_frame
	if hero == null:
		push_error("TraversalCaptureChoreography could not bind the live hero.")
		return
	hero_camera = hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D
	start_position = hero.global_position
	maximum_altitude = start_position.y
	capture_active = true
	print("CLIP_A_FLIGHT_CHOREOGRAPHY_READY|PLAYER=BOUND|CAMERA=%s" % ["BOUND" if hero_camera != null else "MISSING"])

func _process(delta: float) -> void:
	if not capture_active or review_finished or hero == null or not is_instance_valid(hero):
		return
	elapsed += delta

	# Enable flight before ClipDirector begins its forward/boost leg at 0.5s.
	if elapsed >= START_DELAY and not toggle_sent:
		toggle_sent = true
		Input.action_press("flight_toggle")
		Input.action_press("ascend")
	if elapsed >= TOGGLE_RELEASE_TIME and not toggle_released:
		toggle_released = true
		Input.action_release("flight_toggle")
	if elapsed >= ASCEND_RELEASE_TIME and not ascend_released:
		ascend_released = true
		Input.action_release("ascend")

	# A short controlled dive demonstrates vertical thrust and dive-derived speed.
	if elapsed >= DIVE_START_TIME and not dive_sent:
		dive_sent = true
		Input.action_press("descend")
	if elapsed >= DIVE_RELEASE_TIME and dive_sent and not dive_released:
		dive_released = true
		Input.action_release("descend")

	var horizontal_speed := Vector2(hero.velocity.x, hero.velocity.z).length()
	maximum_horizontal_speed = maxf(maximum_horizontal_speed, horizontal_speed)
	maximum_altitude = maxf(maximum_altitude, hero.global_position.y)
	flight_seen = flight_seen or bool(hero.get("flying"))
	var boost_active := bool(hero.get("boost_active"))
	boost_seen = boost_seen or boost_active
	if boost_active:
		maximum_boost_speed = maxf(maximum_boost_speed, horizontal_speed)
	if hero.velocity.y <= -2.0:
		dive_seen = true
	if hero_camera != null and is_instance_valid(hero_camera):
		maximum_camera_fov = maxf(maximum_camera_fov, hero_camera.fov)

	if elapsed >= REVIEW_TIME:
		_finish_review()

func _finish_review() -> void:
	if review_finished:
		return
	review_finished = true
	Input.action_release("flight_toggle")
	Input.action_release("ascend")
	Input.action_release("descend")
	var horizontal_displacement := Vector2(
		hero.global_position.x - start_position.x,
		hero.global_position.z - start_position.z
	).length()
	var altitude_gain := maximum_altitude - start_position.y
	var route_passed := flight_seen and boost_seen and dive_seen \
		and maximum_horizontal_speed >= 18.0 \
		and maximum_boost_speed >= 18.0 \
		and altitude_gain >= 4.0 \
		and horizontal_displacement >= 25.0 \
		and maximum_camera_fov >= 77.0
	print("CLIP_A_FLIGHT_ROUTE=%s|FLIGHT=%d|BOOST=%d|DIVE=%d|MAX_SPEED=%.2f|BOOST_SPEED=%.2f|ALTITUDE_GAIN=%.2f|DISPLACEMENT=%.2f|CAMERA_FOV=%.2f" % [
		"PASS" if route_passed else "FAIL",
		int(flight_seen),
		int(boost_seen),
		int(dive_seen),
		maximum_horizontal_speed,
		maximum_boost_speed,
		altitude_gain,
		horizontal_displacement,
		maximum_camera_fov
	])
	if not route_passed:
		push_error("Traversal clip did not demonstrate take-off, boost, climb, dive, camera response and meaningful displacement.")
