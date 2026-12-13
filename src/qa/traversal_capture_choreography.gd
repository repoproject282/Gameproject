extends Node
## Deterministic flight controls for the ordinary Clip A traversal render.
## Only active for --capture-clip-a; all tuning overrides are restored after capture.

const START_DELAY := 0.24
const TOGGLE_RELEASE_TIME := 0.34
const ASCEND_RELEASE_TIME := 1.55
const STEER_PULSE_START_TIME := 1.12
const STEER_PULSE_RELEASE_TIME := 1.36
const DIVE_START_TIME := 4.60
const DIVE_RELEASE_TIME := 5.20
const REVIEW_TIME := 8.90

# Capture-only speed keeps the boost arc inside Meridian's ~180 m district footprint;
# production flight_speed and all normal gameplay handling remain unchanged.
# Tuned: 10.4m/s capture base keeps the boosted turn inside the populated skyline while retaining the strict route gate.
const CAPTURE_FLIGHT_SPEED := 10.4
const MIN_ROUTE_DISTANCE := 140.0
const MIN_HEADING_CHANGE := 2.8
const MAX_DISTRICT_RADIUS := 72.0
const MIN_CAPTURE_ALTITUDE_GAIN := 18.0
const MAX_CAPTURE_ALTITUDE_GAIN := 40.0
const CAPTURE_CAMERA_PITCH_DEGREES := -24.0
const CAPTURE_CAMERA_FOV := 70.0
const CAPTURE_CAMERA_MAX_DISTANCE := 5.2
const MIN_CAMERA_PRESENTATION_DISTANCE := 2.0
const HERO_MODEL_HEIGHT := 2.28
const MIN_HERO_SCREEN_HEIGHT_RATIO := 0.22
const MIN_HERO_VISIBLE_SAMPLE_RATIO := 0.90
const HERO_VISIBILITY_SAMPLE_INTERVAL := 0.10

var hero: CharacterBody3D
var hero_camera: Camera3D
var camera_director: Node
var capture_active := false
var elapsed := 0.0
var start_position := Vector3.ZERO
var previous_position := Vector3.ZERO
var previous_heading := Vector2.ZERO
var original_flight_speed := 26.0
var cumulative_route_distance := 0.0
var cumulative_heading_change := 0.0
var maximum_city_radius := 0.0
var maximum_altitude := 0.0
var maximum_horizontal_speed := 0.0
var maximum_boost_speed := 0.0
var maximum_camera_fov := 0.0
var maximum_camera_distance := 0.0
var visibility_sample_elapsed := 0.0
var hero_visibility_sample_count := 0
var hero_visible_sample_count := 0
var hero_occluded_sample_count := 0
var hero_min_screen_height_ratio := INF
var hero_visible_mesh_count := 0
var flight_seen := false
var boost_seen := false
var dive_seen := false
var steering_input_sent := false
var steering_input_released := false
var toggle_sent := false
var toggle_released := false
var ascend_released := false
var dive_sent := false
var dive_released := false
var review_finished := false

func _ready() -> void:
	set_process_priority(20)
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
	hero_visible_mesh_count = 0
	for mesh_value in hero.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null and mesh_instance.is_visible_in_tree():
			hero_visible_mesh_count += 1
	print("FLIGHT_HERO_MODEL_BINDING=%s|VISIBLE_MESHES=%d" % [
		"PASS" if hero_visible_mesh_count >= 20 else "FAIL",
		hero_visible_mesh_count
	])
	if hero_visible_mesh_count < 20:
		push_error("Flight capture could not bind enough visible hero model meshes.")
		return
	camera_director = get_tree().get_first_node_in_group("flight_camera_director") as Node
	if camera_director == null or not camera_director.has_method("set_capture_camera_max_distance") or not camera_director.has_method("clear_capture_camera_max_distance"):
		push_error("TraversalCaptureChoreography could not bind the flight camera collision director.")
		return
	camera_director.call("set_capture_camera_max_distance", CAPTURE_CAMERA_MAX_DISTANCE)
	original_flight_speed = float(hero.get("flight_speed"))
	hero.set("flight_speed", CAPTURE_FLIGHT_SPEED)
	start_position = hero.global_position
	previous_position = start_position
	maximum_altitude = start_position.y
	maximum_city_radius = Vector2(start_position.x, start_position.z).length()
	capture_active = true
	print("CLIP_A_FLIGHT_CHOREOGRAPHY_READY|PLAYER=BOUND|CAMERA=%s|CAPTURE_SPEED=%.2f" % [
		"BOUND" if hero_camera != null else "MISSING",
		CAPTURE_FLIGHT_SPEED
	])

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

	# A brief look pulse leaves a stable camera-pivot offset. As the hero body
	# follows its flight velocity, this offset continuously bends the route
	# without rotating the camera endlessly or changing production turn tuning.
	if elapsed >= STEER_PULSE_START_TIME and not steering_input_sent:
		steering_input_sent = true
		Input.action_press("look_left")
	if elapsed >= STEER_PULSE_RELEASE_TIME and steering_input_sent and not steering_input_released:
		steering_input_released = true
		Input.action_release("look_left")

	# A controlled dive demonstrates vertical thrust and the speed-derived dive bonus.
	if elapsed >= DIVE_START_TIME and not dive_sent:
		dive_sent = true
		Input.action_press("descend")
	if elapsed >= DIVE_RELEASE_TIME and dive_sent and not dive_released:
		dive_released = true
		Input.action_release("descend")

	# Run after FlightCameraDirector so this diagnostic view stays engaged with the skyline.
	if hero_camera != null and is_instance_valid(hero_camera):
		hero_camera.rotation.x = deg_to_rad(CAPTURE_CAMERA_PITCH_DEGREES)
		# Capture-only zoom makes the hero readable without changing production camera tuning.
		hero_camera.fov = CAPTURE_CAMERA_FOV
		# Measure the collision-resolved camera; never overwrite its safe position here.
		maximum_camera_distance = maxf(maximum_camera_distance, hero_camera.position.length())
	visibility_sample_elapsed += delta
	if visibility_sample_elapsed >= HERO_VISIBILITY_SAMPLE_INTERVAL:
		visibility_sample_elapsed = 0.0
		_sample_hero_screen_visibility()
	var current_position := hero.global_position
	var horizontal_step := Vector2(
		current_position.x - previous_position.x,
		current_position.z - previous_position.z
	).length()
	cumulative_route_distance += horizontal_step
	previous_position = current_position
	maximum_city_radius = maxf(maximum_city_radius, Vector2(current_position.x, current_position.z).length())

	var horizontal_speed := Vector2(hero.velocity.x, hero.velocity.z).length()
	maximum_horizontal_speed = maxf(maximum_horizontal_speed, horizontal_speed)
	maximum_altitude = maxf(maximum_altitude, current_position.y)
	flight_seen = flight_seen or bool(hero.get("flying"))
	var boost_active := bool(hero.get("boost_active"))
	boost_seen = boost_seen or boost_active
	if boost_active:
		maximum_boost_speed = maxf(maximum_boost_speed, horizontal_speed)

	var current_heading := Vector2(hero.velocity.x, hero.velocity.z)
	if current_heading.length_squared() >= 16.0:
		current_heading = current_heading.normalized()
		if previous_heading.length_squared() >= 0.9:
			cumulative_heading_change += absf(previous_heading.angle_to(current_heading))
		previous_heading = current_heading
	if hero.velocity.y <= -2.0:
		dive_seen = true
	if hero_camera != null and is_instance_valid(hero_camera):
		maximum_camera_fov = maxf(maximum_camera_fov, hero_camera.fov)

	if elapsed >= REVIEW_TIME:
		_finish_review()

func _sample_hero_screen_visibility() -> void:
	if hero == null or not is_instance_valid(hero) or hero_camera == null or not is_instance_valid(hero_camera):
		return
	var target_position := hero.global_position + Vector3.UP * 1.15
	var viewport_rect := hero_camera.get_viewport().get_visible_rect()
	var safe_rect := Rect2(viewport_rect.position + viewport_rect.size * 0.10, viewport_rect.size * 0.80)
	var screen_position := hero_camera.unproject_position(target_position)
	var in_safe_frame := not hero_camera.is_position_behind(target_position) and safe_rect.has_point(screen_position)
	var camera_distance := hero_camera.global_position.distance_to(target_position)
	var fov_radians := deg_to_rad(maxf(hero_camera.fov, 1.0))
	var screen_height_ratio := 2.0 * atan(HERO_MODEL_HEIGHT / (2.0 * maxf(camera_distance, 0.01))) / fov_radians
	var line_of_sight_clear := true
	var world := hero.get_world_3d()
	if world != null:
		var query := PhysicsRayQueryParameters3D.create(hero_camera.global_position, target_position)
		query.collision_mask = 1
		query.exclude = [hero.get_rid()]
		query.hit_from_inside = true
		line_of_sight_clear = world.direct_space_state.intersect_ray(query).is_empty()
	hero_visibility_sample_count += 1
	if not line_of_sight_clear:
		hero_occluded_sample_count += 1
	if in_safe_frame and line_of_sight_clear and screen_height_ratio >= MIN_HERO_SCREEN_HEIGHT_RATIO:
		hero_visible_sample_count += 1
		hero_min_screen_height_ratio = minf(hero_min_screen_height_ratio, screen_height_ratio)


func _finish_review() -> void:
	if review_finished:
		return
	review_finished = true
	Input.action_release("flight_toggle")
	Input.action_release("ascend")
	Input.action_release("descend")
	Input.action_release("look_left")
	if hero != null and is_instance_valid(hero):
		hero.set("flight_speed", original_flight_speed)

	var horizontal_displacement := Vector2(
		hero.global_position.x - start_position.x,
		hero.global_position.z - start_position.z
	).length()
	var altitude_gain := maximum_altitude - start_position.y
	var hero_visible_sample_ratio := float(hero_visible_sample_count) / maxf(float(hero_visibility_sample_count), 1.0)
	var hero_minimum_screen_height := hero_min_screen_height_ratio if is_finite(hero_min_screen_height_ratio) else 0.0
	var hero_screen_visibility_passed := hero_visibility_sample_count >= 40 \
		and hero_visible_sample_ratio >= MIN_HERO_VISIBLE_SAMPLE_RATIO \
		and hero_minimum_screen_height >= MIN_HERO_SCREEN_HEIGHT_RATIO
	print("FLIGHT_HERO_SCREEN_VISIBILITY=%s|SAMPLES=%d|VISIBLE=%d|VISIBLE_RATIO=%.3f|OCCLUDED=%d|MIN_HEIGHT_RATIO=%.3f|FOV=%.1f" % [
		"PASS" if hero_screen_visibility_passed else "FAIL",
		hero_visibility_sample_count, hero_visible_sample_count, hero_visible_sample_ratio,
		hero_occluded_sample_count, hero_minimum_screen_height, hero_camera.fov if hero_camera != null else 0.0
	])
	var camera_telemetry: Dictionary = camera_director.call("get_collision_telemetry") if camera_director != null and is_instance_valid(camera_director) and camera_director.has_method("get_collision_telemetry") else {}
	var camera_order_passed := bool(camera_telemetry.get("priority_order_valid", false))
	var camera_query_count := int(camera_telemetry.get("query_count", 0))
	var camera_hit_count := int(camera_telemetry.get("hit_count", 0))
	var camera_shape_query_count := int(camera_telemetry.get("shape_query_count", 0))
	var camera_shape_cast_query_count := int(camera_telemetry.get("shape_cast_query_count", 0))
	var camera_shape_hit_count := int(camera_telemetry.get("shape_cast_hit_count", 0))
	var camera_start_overlap_count := int(camera_telemetry.get("shape_start_overlap_count", 0))
	var camera_escape_query_count := int(camera_telemetry.get("escape_query_count", 0))
	var camera_escape_attempt_count := int(camera_telemetry.get("escape_attempt_count", 0))
	var camera_escape_success_count := int(camera_telemetry.get("escape_success_count", 0))
	var camera_escape_offset: Vector3 = camera_telemetry.get("last_escape_offset", Vector3.ZERO)
	var camera_minimum_distance := float(camera_telemetry.get("minimum_actual_camera_distance", 0.0))
	var camera_minimum_ray_hit := float(camera_telemetry.get("minimum_ray_hit_distance", -1.0))
	var camera_minimum_sweep_safe := float(camera_telemetry.get("minimum_swept_safe_distance", -1.0))
	var camera_last_blocker := str(camera_telemetry.get("last_blocker", "none"))
	var camera_queries_passed := camera_query_count >= 100
	var camera_shape_queries_passed := camera_shape_query_count >= 100 and camera_shape_query_count == camera_query_count and camera_shape_cast_query_count >= camera_shape_query_count
	var camera_presentation_distance_passed := camera_minimum_distance >= MIN_CAMERA_PRESENTATION_DISTANCE
	print("FLIGHT_CAMERA_COLLISION_TELEMETRY=%s|ORDER=%d|RAY_QUERIES=%d|RAY_HITS=%d|SHAPE_QUERIES=%d|SHAPE_CASTS=%d|SHAPE_HITS=%d|START_OVERLAPS=%d|ESCAPE_ATTEMPTS=%d|ESCAPE_SUCCESSES=%d|ESCAPE_SWEEPS=%d|ESCAPE_OFFSET=(%.2f,%.2f,%.2f)|MIN_RAY_HIT=%.2f|MIN_SWEEP_SAFE=%.2f|MIN_ACTUAL_BOOM=%.2f|PRESENTATION=%d|LAST_BLOCKER=%s" % [
		"PASS" if camera_order_passed and camera_queries_passed and camera_shape_queries_passed and camera_presentation_distance_passed else "FAIL",
		int(camera_order_passed), camera_query_count, camera_hit_count, camera_shape_query_count,
		camera_shape_cast_query_count, camera_shape_hit_count, camera_start_overlap_count, camera_escape_attempt_count,
		camera_escape_success_count, camera_escape_query_count, camera_escape_offset.x, camera_escape_offset.y, camera_escape_offset.z, camera_minimum_ray_hit,
		camera_minimum_sweep_safe, camera_minimum_distance, int(camera_presentation_distance_passed), camera_last_blocker
	])
	var route_passed := flight_seen and boost_seen and dive_seen \
		and steering_input_sent and steering_input_released \
		and maximum_horizontal_speed >= 20.0 \
		and maximum_boost_speed >= 20.0 \
		and altitude_gain >= MIN_CAPTURE_ALTITUDE_GAIN \
		and altitude_gain <= MAX_CAPTURE_ALTITUDE_GAIN \
		and horizontal_displacement >= 20.0 \
		and absf(maximum_camera_fov - CAPTURE_CAMERA_FOV) <= 0.5 \
		and maximum_camera_distance <= CAPTURE_CAMERA_MAX_DISTANCE + 0.01 \
		and hero_screen_visibility_passed \
		and cumulative_route_distance >= MIN_ROUTE_DISTANCE \
		and cumulative_heading_change >= MIN_HEADING_CHANGE \
		and maximum_city_radius <= MAX_DISTRICT_RADIUS \
		and camera_order_passed and camera_queries_passed and camera_shape_queries_passed and camera_presentation_distance_passed
	print("CLIP_A_FLIGHT_ROUTE=%s|FLIGHT=%d|BOOST=%d|DIVE=%d|STEER=%d|MAX_SPEED=%.2f|BOOST_SPEED=%.2f|ALTITUDE_GAIN=%.2f|DISPLACEMENT=%.2f|PATH_DISTANCE=%.2f|HEADING_CHANGE=%.2f|MAX_CITY_RADIUS=%.2f|CAMERA_FOV=%.2f|CAMERA_DISTANCE=%.2f|CAMERA_ORDER=%d|CAMERA_QUERIES=%d|CAMERA_HITS=%d|CAMERA_SHAPE_QUERIES=%d|CAMERA_SHAPE_CASTS=%d|CAMERA_SHAPE_HITS=%d|CAMERA_START_OVERLAPS=%d|CAMERA_ESCAPE_ATTEMPTS=%d|CAMERA_ESCAPE_SUCCESSES=%d|CAMERA_ESCAPE_OFFSET=(%.2f,%.2f,%.2f)|CAMERA_MIN_ACTUAL_BOOM=%.2f" % [
		"PASS" if route_passed else "FAIL",
		int(flight_seen),
		int(boost_seen),
		int(dive_seen),
		int(steering_input_sent and steering_input_released),
		maximum_horizontal_speed,
		maximum_boost_speed,
		altitude_gain,
		horizontal_displacement,
		cumulative_route_distance,
		cumulative_heading_change,
		maximum_city_radius,
		maximum_camera_fov,
		maximum_camera_distance,
		int(camera_order_passed),
		camera_query_count,
		camera_hit_count,
		camera_shape_query_count,
		camera_shape_cast_query_count,
		camera_shape_hit_count,
		camera_start_overlap_count,
		camera_escape_attempt_count,
		camera_escape_success_count,
		camera_escape_offset.x,
		camera_escape_offset.y,
		camera_escape_offset.z,
		camera_minimum_distance
	])
	if camera_director != null and is_instance_valid(camera_director):
		camera_director.call("clear_capture_camera_max_distance")
	if not route_passed:
		push_error("Traversal capture failed take-off, boost, dive, steering, route-distance, district-boundary, bounded altitude or camera evidence.")

	# Hosted software rendering is far slower than real time. Let ClipDirector
	# finish its 9.5s movement assertion, then stop this capture-only process
	# instead of rendering the runner's unused 14s/420-frame budget.
	await get_tree().create_timer(0.75).timeout
	get_tree().quit(0 if route_passed else 1)
