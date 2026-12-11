extends Node
## Flight camera framing with frame-rate independent chase, velocity lead and speed FOV.
## Does not alter hero physics, camera input, renderer or collision geometry.

const BASE_CAMERA_POSITION := Vector3(0.0, 2.0, 5.8)
const BASE_FOLLOW_DISTANCE := 5.8
const MAX_PULLBACK := 2.0
const MAX_RAISE := 1.45
const BOOST_PULLBACK := 0.55
const MAX_VELOCITY_LEAD := 0.32
const RESPONSE := 3.8
const MAX_BANK_ROLL := deg_to_rad(7.0)
const MAX_LATERAL_CAMERA_OFFSET := 0.38
const FLIGHT_PITCH_BASE := -12.0
const FLIGHT_PITCH_HIGH_SPEED := -7.5
const MAX_FLIGHT_FOV_INCREASE := 7.0
const BOOST_FOV_INCREASE := 3.0
const MAX_VERTICAL_PITCH_OFFSET := deg_to_rad(2.5)
const MAX_CAMERA_DELTA := 0.10
const CAMERA_COLLISION_RADIUS := 0.24
const CAMERA_COLLISION_BUFFER := 0.12
const CAMERA_MIN_PRESENTATION_DISTANCE := 2.0
const CAMERA_ESCAPE_OFFSET := 4.8
const CAMERA_ESCAPE_RESPONSE := 18.0
const CAMERA_OBSTRUCTION_RESPONSE := 20.0
const CAMERA_RESTORE_RESPONSE := 5.0
const CAMERA_COLLISION_PHYSICS_PRIORITY := 100

var hero: CharacterBody3D
var camera: Camera3D
var base_position := BASE_CAMERA_POSITION
var base_pitch := deg_to_rad(FLIGHT_PITCH_BASE)
var base_yaw := 0.0
var base_roll := 0.0
var base_fov := 75.0
var installed := false
var _camera_collision_query: PhysicsRayQueryParameters3D
var _camera_collision_shape_query: PhysicsShapeQueryParameters3D
var _camera_collision_query_count := 0
var _camera_collision_hit_count := 0
var _camera_shape_query_count := 0
var _camera_shape_cast_query_count := 0
var _camera_shape_cast_hit_count := 0
var _camera_shape_start_overlap_count := 0
var _camera_escape_query_count := 0
var _camera_escape_attempt_count := 0
var _camera_escape_success_count := 0
var _camera_escape_active := false
var _camera_last_escape_offset := Vector3.ZERO
var _camera_min_resolved_distance := INF
var _camera_min_actual_camera_distance := INF
var _camera_min_ray_hit_distance := INF
var _camera_min_swept_safe_distance := INF
var _camera_last_blocker := "none"
var _camera_collision_distance := 7.5
var _collision_adjusted_camera_position := BASE_CAMERA_POSITION
var _collision_target_valid := false
var capture_camera_max_distance := 0.0
# Tuned: keep combat recoil as a bounded spring layered over the normal camera chase.
const IMPACT_SPRING := 64.0
const IMPACT_DAMPING := 16.0
const IMPACT_MAX_STEP := 0.033
var _impact_offset := Vector3.ZERO
var _impact_velocity := Vector3.ZERO
var _impact_roll_offset := 0.0
var _impact_roll_velocity := 0.0
var _last_applied_impact_offset := Vector3.ZERO
var _last_applied_impact_roll := 0.0

func _ready() -> void:
	add_to_group("flight_camera_director")
	# Main instantiates this director before the hero. Run its query after HeroController.move_and_slide().
	set_physics_process_priority(CAMERA_COLLISION_PHYSICS_PRIORITY)
	_run_contract_checks()
	call_deferred("_bind_camera")

static func frame_rate_independent_blend(delta: float, response: float) -> float:
	var safe_delta := clampf(delta, 0.0, MAX_CAMERA_DELTA)
	return 1.0 - exp(-maxf(response, 0.0) * safe_delta)

static func apply_capture_camera_distance_cap(target_position: Vector3, maximum_distance: float) -> Vector3:
	if maximum_distance <= 0.0 or target_position.length_squared() <= maximum_distance * maximum_distance:
		return target_position
	return target_position.normalized() * maximum_distance

func set_capture_camera_max_distance(maximum_distance: float) -> void:
	capture_camera_max_distance = maxf(maximum_distance, 0.0)

func clear_capture_camera_max_distance() -> void:
	capture_camera_max_distance = 0.0

static func calculate_camera_follow_response(current_distance: float, target_distance: float) -> float:
	return CAMERA_OBSTRUCTION_RESPONSE if target_distance + 0.001 < current_distance else RESPONSE

static func calculate_collision_distance(current_distance: float, target_distance: float, delta: float) -> float:
	if target_distance + 0.001 < current_distance:
		return target_distance
	return lerpf(current_distance, target_distance, frame_rate_independent_blend(delta, CAMERA_RESTORE_RESPONSE))

static func apply_capture_camera_position_cap(target_position: Vector3, maximum_distance: float) -> Vector3:
	if maximum_distance <= 0.0 or target_position.length_squared() <= maximum_distance * maximum_distance:
		return target_position
	return target_position.normalized() * maximum_distance

static func calculate_flight_ratio(horizontal_speed: float, base_speed: float) -> float:
	return clampf(maxf(horizontal_speed, 0.0) / maxf(base_speed * 1.25, 1.0), 0.0, 1.0)

static func calculate_lateral_ratio(side_speed: float, horizontal_speed: float) -> float:
	return clampf(side_speed / maxf(horizontal_speed, 1.0), -1.0, 1.0)

static func calculate_target_fov(default_fov: float, flight_ratio: float, boosting: bool) -> float:
	var ratio := clampf(flight_ratio, 0.0, 1.0)
	var target := default_fov + MAX_FLIGHT_FOV_INCREASE * ratio
	if boosting:
		target += BOOST_FOV_INCREASE * ratio
	return clampf(target, 35.0, 110.0)

static func calculate_target_pitch(default_pitch: float, flight_ratio: float, vertical_speed: float) -> float:
	var ratio := clampf(flight_ratio, 0.0, 1.0)
	var speed_pitch := lerpf(default_pitch, deg_to_rad(FLIGHT_PITCH_HIGH_SPEED), ratio)
	return speed_pitch - clampf(vertical_speed * 0.0015, -MAX_VERTICAL_PITCH_OFFSET, MAX_VERTICAL_PITCH_OFFSET)

static func calculate_impact_kick(local_direction: Vector3, strength: float) -> Vector3:
	var direction := local_direction.normalized()
	var weight := clampf(strength, 0.0, 1.0)
	return Vector3(-direction.x * 0.18, -direction.y * 0.10, -direction.z * 0.24) * weight

static func calculate_impact_roll_velocity(local_direction: Vector3, strength: float) -> float:
	var weight := clampf(strength, 0.0, 1.0)
	return clampf(-clampf(local_direction.x, -1.0, 1.0) * weight * 0.38, -0.8, 0.8)

func receive_combat_impact(world_impulse: Vector3, damage: float) -> void:
	if not installed or camera == null or not is_instance_valid(camera):
		return
	if not is_finite(damage) or damage <= 0.0 or world_impulse.length_squared() <= 0.0001:
		return
	var local_direction := camera.global_basis.inverse() * world_impulse.normalized()
	var strength := clampf(damage / 70.0, 0.0, 1.0)
	_impact_velocity = (_impact_velocity + calculate_impact_kick(local_direction, strength) * 8.5).limit_length(2.4)
	_impact_roll_velocity = clampf(
		_impact_roll_velocity + calculate_impact_roll_velocity(local_direction, strength),
		-0.8,
		0.8
	)

func _step_impact_spring(delta: float) -> void:
	var safe_delta := clampf(delta, 0.0, IMPACT_MAX_STEP)
	_impact_velocity += (-_impact_offset * IMPACT_SPRING - _impact_velocity * IMPACT_DAMPING) * safe_delta
	_impact_offset += _impact_velocity * safe_delta
	_impact_roll_velocity += (-_impact_roll_offset * IMPACT_SPRING - _impact_roll_velocity * IMPACT_DAMPING) * safe_delta
	_impact_roll_offset += _impact_roll_velocity * safe_delta
	if _impact_offset.length_squared() < 0.000001 and _impact_velocity.length_squared() < 0.0001:
		_impact_offset = Vector3.ZERO
		_impact_velocity = Vector3.ZERO
	if absf(_impact_roll_offset) < 0.0001 and absf(_impact_roll_velocity) < 0.001:
		_impact_roll_offset = 0.0
		_impact_roll_velocity = 0.0

func get_collision_telemetry() -> Dictionary:
	var hero_priority := hero.get_physics_process_priority() if hero != null and is_instance_valid(hero) else -1
	var director_priority := get_physics_process_priority()
	return {
		"installed": installed,
		"hero_priority": hero_priority,
		"director_priority": director_priority,
		"priority_order_valid": installed and hero_priority >= 0 and director_priority > hero_priority,
		"query_count": _camera_collision_query_count,
		"hit_count": _camera_collision_hit_count,
		"shape_query_count": _camera_shape_query_count,
		"shape_cast_query_count": _camera_shape_cast_query_count,
		"shape_cast_hit_count": _camera_shape_cast_hit_count,
		"shape_start_overlap_count": _camera_shape_start_overlap_count,
		"escape_query_count": _camera_escape_query_count,
		"escape_attempt_count": _camera_escape_attempt_count,
		"escape_success_count": _camera_escape_success_count,
		"last_escape_offset": _camera_last_escape_offset,
		"minimum_resolved_distance": _camera_min_resolved_distance if _camera_collision_query_count > 0 else 0.0,
		"minimum_actual_camera_distance": _camera_min_actual_camera_distance if _camera_min_actual_camera_distance < INF else 0.0,
		"minimum_ray_hit_distance": _camera_min_ray_hit_distance if _camera_min_ray_hit_distance < INF else -1.0,
		"minimum_swept_safe_distance": _camera_min_swept_safe_distance if _camera_min_swept_safe_distance < INF else -1.0,
		"last_blocker": _camera_last_blocker
	}

func _bind_camera() -> void:
	for frame_index in range(20):
		await get_tree().process_frame
		hero = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if hero != null:
			camera = hero.get_node_or_null("CameraPivot/Camera3D") as Camera3D
			if camera != null:
				base_position = camera.position
				# Tuned: shorten the chase boom so the hero reads clearly in wide city gameplay.
				base_position.z = minf(base_position.z, BASE_FOLLOW_DISTANCE)
				camera.position.z = base_position.z
				base_pitch = camera.rotation.x
				base_yaw = camera.rotation.y
				base_roll = camera.rotation.z
				base_fov = camera.fov
				_camera_collision_query = PhysicsRayQueryParameters3D.create(hero.global_position + Vector3.UP * 1.55, camera.global_position)
				_camera_collision_query.collision_mask = 1
				_camera_collision_query.exclude = [hero.get_rid()]
				_camera_collision_query.hit_from_inside = true
				_camera_collision_shape_query = PhysicsShapeQueryParameters3D.new()
				var camera_volume := SphereShape3D.new()
				camera_volume.radius = CAMERA_COLLISION_RADIUS
				_camera_collision_shape_query.shape = camera_volume
				_camera_collision_shape_query.collision_mask = 1
				_camera_collision_shape_query.exclude = [hero.get_rid()]
				_camera_collision_shape_query.margin = 0.0
				_camera_collision_distance = base_position.length()
				_collision_adjusted_camera_position = base_position
				_collision_target_valid = false
				installed = true
				var hero_priority := hero.get_physics_process_priority()
				var director_priority := get_physics_process_priority()
				var order_valid := director_priority > hero_priority
				print("FLIGHT_CAMERA_PHYSICS_ORDER=%s|HERO_PRIORITY=%d|DIRECTOR_PRIORITY=%d" % ["PASS" if order_valid else "FAIL", hero_priority, director_priority])
				if not order_valid:
					push_error("Flight camera obstruction queries must run after hero movement physics.")
				print("FLIGHT_CAMERA_DIRECTOR=READY|CAMERA=BOUND|BASE_POS=", base_position, "|BASE_FOV=", base_fov, "|COLLISION_QUERY=PHYSICS")
				return
	push_error("FlightCameraDirector could not bind the hero camera.")

static func calculate_collision_safe_distance(hit_distance: float, desired_distance: float, margin: float) -> float:
	var safe_desired := maxf(desired_distance, 0.0)
	if hit_distance < 0.0:
		return safe_desired
	# Never impose a minimum boom length after an obstruction; that can place the camera through the wall.
	return clampf(hit_distance - maxf(margin, 0.0), 0.0, safe_desired)

func _resolve_camera_collision(target_position: Vector3, delta: float) -> Vector3:
	if _camera_collision_query == null or _camera_collision_shape_query == null or hero == null or camera == null:
		return target_position
	var pivot := camera.get_parent() as Node3D
	if pivot == null:
		return target_position
	var ray_origin := pivot.global_position
	var desired_world := pivot.global_transform * target_position
	var desired_motion := desired_world - ray_origin
	var desired_distance := desired_motion.length()
	if desired_distance <= 0.001:
		return Vector3.ZERO
	_camera_collision_query.from = ray_origin
	_camera_collision_query.to = desired_world
	var world: World3D = hero.get_world_3d()
	if world == null:
		return target_position
	var space := world.direct_space_state
	var ray_hit: Dictionary = space.intersect_ray(_camera_collision_query)
	_camera_collision_query_count += 1
	var target_distance := desired_distance
	if not ray_hit.is_empty():
		_camera_collision_hit_count += 1
		var ray_hit_distance := ray_origin.distance_to(ray_hit.position)
		_camera_min_ray_hit_distance = minf(_camera_min_ray_hit_distance, ray_hit_distance)
		var ray_collider: Variant = ray_hit.get("collider")
		if is_instance_valid(ray_collider) and ray_collider is Node:
			_camera_last_blocker = str((ray_collider as Node).name)
		target_distance = calculate_collision_safe_distance(ray_hit_distance, desired_distance, CAMERA_COLLISION_BUFFER)

	# Sweep a camera-sized sphere along the boom so nearby façade corners cannot slip past the centre ray.
	# cast_motion ignores initial overlaps, so test the starting volume separately before sweeping.
	_camera_collision_shape_query.transform = Transform3D(Basis(), ray_origin)
	_camera_collision_shape_query.motion = desired_motion
	_camera_shape_query_count += 1
	var start_overlaps: Array[Dictionary] = space.intersect_shape(_camera_collision_shape_query, 1)
	var best_motion := desired_motion
	var best_safe_distance := target_distance
	var best_escape_offset := Vector3.ZERO
	var previous_escape_active := _camera_escape_active
	var previous_escape_offset := _camera_last_escape_offset
	if not start_overlaps.is_empty():
		_camera_shape_start_overlap_count += 1
		var overlap_collider: Variant = start_overlaps[0].get("collider")
		if is_instance_valid(overlap_collider) and overlap_collider is Node:
			_camera_last_blocker = str((overlap_collider as Node).name)
		target_distance = 0.0
		best_safe_distance = 0.0
		_camera_min_swept_safe_distance = 0.0
		_camera_escape_active = false
		_camera_last_escape_offset = Vector3.ZERO
	else:
		_camera_shape_cast_query_count += 1
		var sweep_fractions: PackedFloat32Array = space.cast_motion(_camera_collision_shape_query)
		if sweep_fractions.size() >= 2 and sweep_fractions[0] < 1.0:
			_camera_shape_cast_hit_count += 1
			var swept_distance := desired_distance * clampf(sweep_fractions[0], 0.0, 1.0)
			var swept_safe_distance := maxf(swept_distance - CAMERA_COLLISION_BUFFER, 0.0)
			_camera_min_swept_safe_distance = minf(_camera_min_swept_safe_distance, swept_safe_distance)
			target_distance = minf(target_distance, swept_safe_distance)
		best_safe_distance = target_distance
		_camera_escape_active = false
		_camera_last_escape_offset = Vector3.ZERO

		# Escape along the facade tangent or away from its normal. Tangent-only
		# movement can remain trapped beside a long wall; outward candidates clear it.
		if target_distance < CAMERA_MIN_PRESENTATION_DISTANCE:
			_camera_escape_attempt_count += 1
			var escape_tangent := Vector3.ZERO
			var escape_normal := Vector3.ZERO
			if not ray_hit.is_empty():
				var wall_normal: Vector3 = ray_hit.get("normal", Vector3.ZERO)
				escape_normal = Vector3(wall_normal.x, 0.0, wall_normal.z)
				if escape_normal.length_squared() > 0.04:
					escape_normal = escape_normal.normalized()
					escape_tangent = Vector3(-escape_normal.z, 0.0, escape_normal.x)
			var hero_right := hero.global_basis.x
			hero_right.y = 0.0
			if hero_right.length_squared() > 0.001:
				hero_right = hero_right.normalized()
			else:
				hero_right = Vector3.RIGHT
			if escape_tangent.length_squared() <= 0.04:
				escape_tangent = hero_right
			if escape_normal.length_squared() <= 0.04:
				escape_normal = Vector3(-escape_tangent.z, 0.0, escape_tangent.x)

			# Re-sweep the last clear framing offset first; it is cheaper than a fresh search.
			if previous_escape_active and previous_escape_offset.length_squared() > 0.1:
				var cached_world := desired_world + previous_escape_offset
				var cached_local := apply_capture_camera_position_cap(pivot.to_local(cached_world), capture_camera_max_distance)
				cached_world = pivot.global_transform * cached_local
				var cached_motion := cached_world - ray_origin
				var cached_distance := cached_motion.length()
				if cached_distance > 0.001:
					_camera_collision_shape_query.motion = cached_motion
					_camera_escape_query_count += 1
					_camera_shape_cast_query_count += 1
					var cached_fractions: PackedFloat32Array = space.cast_motion(_camera_collision_shape_query)
					if cached_fractions.size() >= 2:
						var cached_safe_distance := maxf(cached_distance * clampf(cached_fractions[0], 0.0, 1.0) - CAMERA_COLLISION_BUFFER, 0.0)
						if cached_fractions[0] < 1.0:
							_camera_shape_cast_hit_count += 1
						_camera_min_swept_safe_distance = minf(_camera_min_swept_safe_distance, cached_safe_distance)
						if cached_safe_distance > best_safe_distance + 0.15:
							best_safe_distance = cached_safe_distance
							best_motion = cached_motion
							best_escape_offset = cached_world - desired_world
						if best_safe_distance >= CAMERA_MIN_PRESENTATION_DISTANCE:
							_camera_escape_active = true

			# Sweep both signs of tangent and wall-normal escape, bounded by the camera cap.
			if best_safe_distance < CAMERA_MIN_PRESENTATION_DISTANCE:
				for candidate_index in range(4):
					var escape_direction := escape_tangent if candidate_index < 2 else escape_normal
					if candidate_index % 2 == 1:
						escape_direction = -escape_direction
					var candidate_world := desired_world + escape_direction * CAMERA_ESCAPE_OFFSET
					var candidate_local := pivot.to_local(candidate_world)
					candidate_local = apply_capture_camera_position_cap(candidate_local, capture_camera_max_distance)
					candidate_world = pivot.global_transform * candidate_local
					var candidate_motion := candidate_world - ray_origin
					var candidate_distance := candidate_motion.length()
					if candidate_distance <= 0.001:
						continue
					_camera_collision_shape_query.motion = candidate_motion
					_camera_escape_query_count += 1
					_camera_shape_cast_query_count += 1
					var candidate_fractions: PackedFloat32Array = space.cast_motion(_camera_collision_shape_query)
					if candidate_fractions.size() < 2:
						continue
					var candidate_safe_distance := maxf(candidate_distance * clampf(candidate_fractions[0], 0.0, 1.0) - CAMERA_COLLISION_BUFFER, 0.0)
					if candidate_fractions[0] < 1.0:
						_camera_shape_cast_hit_count += 1
						_camera_min_swept_safe_distance = minf(_camera_min_swept_safe_distance, candidate_safe_distance)
					if candidate_safe_distance > best_safe_distance + 0.15:
						best_safe_distance = candidate_safe_distance
						best_motion = candidate_motion
						best_escape_offset = candidate_world - desired_world
					if best_safe_distance >= CAMERA_MIN_PRESENTATION_DISTANCE:
						break
		if best_escape_offset.length_squared() > 0.001 and best_safe_distance > target_distance + 0.15:
			_camera_escape_success_count += 1
			_camera_escape_active = best_safe_distance >= CAMERA_MIN_PRESENTATION_DISTANCE
			_camera_last_escape_offset = best_escape_offset
			desired_motion = best_motion
			desired_distance = desired_motion.length()
			target_distance = best_safe_distance

	# Contract immediately when an obstruction enters the boom; escape laterally when that preserves framing.
	_camera_collision_distance = calculate_collision_distance(_camera_collision_distance, target_distance, delta)
	_camera_min_resolved_distance = minf(_camera_min_resolved_distance, _camera_collision_distance)
	var direction := desired_motion / desired_distance
	return pivot.to_local(ray_origin + direction * _camera_collision_distance)

func _calculate_target_position() -> Vector3:
	var horizontal_velocity := Vector3(hero.velocity.x, 0.0, hero.velocity.z)
	var speed := horizontal_velocity.length()
	var base_speed := maxf(float(hero.get("flight_speed")), 1.0)
	var target_position := base_position
	if bool(hero.get("flying")):
		var flight_ratio := calculate_flight_ratio(speed, base_speed)
		var lateral_speed := hero.global_basis.x.dot(horizontal_velocity)
		var lateral_ratio := calculate_lateral_ratio(lateral_speed, speed)
		target_position.z += MAX_PULLBACK * flight_ratio
		target_position.z += BOOST_PULLBACK * flight_ratio if bool(hero.get("boost_active")) else 0.0
		target_position.z += MAX_VELOCITY_LEAD * flight_ratio
		target_position.y += MAX_RAISE * flight_ratio
		target_position.x += lateral_ratio * MAX_LATERAL_CAMERA_OFFSET * flight_ratio
	return apply_capture_camera_distance_cap(target_position, capture_camera_max_distance)

func _physics_process(delta: float) -> void:
	if not installed or hero == null or camera == null or not is_instance_valid(hero) or not is_instance_valid(camera):
		return
	# PhysicsDirectSpaceState3D is queried only on the physics thread; render interpolation stays in _process.
	_collision_adjusted_camera_position = _resolve_camera_collision(_calculate_target_position(), delta)
	_collision_target_valid = true

func _process(delta: float) -> void:
	if not installed or hero == null or camera == null or not is_instance_valid(hero) or not is_instance_valid(camera):
		return
	var horizontal_velocity := Vector3(hero.velocity.x, 0.0, hero.velocity.z)
	var speed := horizontal_velocity.length()
	var base_speed := maxf(float(hero.get("flight_speed")), 1.0)
	var flying := bool(hero.get("flying"))
	var target_pitch := base_pitch
	var target_roll := base_roll
	if flying:
		var flight_ratio := calculate_flight_ratio(speed, base_speed)
		var lateral_speed := hero.global_basis.x.dot(horizontal_velocity)
		var lateral_ratio := calculate_lateral_ratio(lateral_speed, speed)
		# HeroController owns live FOV, including aim/boost blending; this director owns framing only.
		target_pitch = calculate_target_pitch(base_pitch, flight_ratio, hero.velocity.y)
		target_roll = clampf(-lateral_ratio * MAX_BANK_ROLL * flight_ratio, -MAX_BANK_ROLL, MAX_BANK_ROLL)
	# 10: exponential response is consistent across frame rates; delta clamp avoids resume jumps.
	_step_impact_spring(delta)
	var collision_target := _collision_adjusted_camera_position if _collision_target_valid else base_position
	var unshaken_position := camera.position - _last_applied_impact_offset
	# Never let the cosmetic follow spring lag behind a newly detected obstruction.
	var follow_response := CAMERA_ESCAPE_RESPONSE if _camera_escape_active else calculate_camera_follow_response(unshaken_position.length(), collision_target.length())
	var contracting := collision_target.length() + 0.001 < unshaken_position.length()
	var blend := 1.0 if contracting else frame_rate_independent_blend(delta, follow_response)
	unshaken_position = unshaken_position.lerp(collision_target, blend)
	unshaken_position = apply_capture_camera_position_cap(unshaken_position, capture_camera_max_distance)
	camera.position = unshaken_position + _impact_offset
	_camera_min_actual_camera_distance = minf(_camera_min_actual_camera_distance, camera.position.length())
	_last_applied_impact_offset = _impact_offset
	var target_yaw := base_yaw + atan2(unshaken_position.x, maxf(unshaken_position.z, 0.001))
	camera.rotation.y = lerp_angle(camera.rotation.y, target_yaw, blend)
	camera.rotation.x = lerpf(camera.rotation.x, target_pitch, blend)
	var unshaken_roll := camera.rotation.z - _last_applied_impact_roll
	camera.rotation.z = lerp_angle(unshaken_roll, target_roll, blend) + _impact_roll_offset
	_last_applied_impact_roll = _impact_roll_offset

func _run_contract_checks() -> void:
	var checks := [
		calculate_flight_ratio(0.0, 26.0) == 0.0,
		calculate_flight_ratio(100.0, 26.0) == 1.0,
		calculate_flight_ratio(-5.0, 26.0) == 0.0,
		calculate_lateral_ratio(20.0, 10.0) == 1.0,
		calculate_lateral_ratio(-20.0, 10.0) == -1.0,
		calculate_target_fov(75.0, 0.0, true) == 75.0,
		is_equal_approx(calculate_target_fov(75.0, 1.0, false), 82.0),
		is_equal_approx(calculate_target_fov(75.0, 1.0, true), 85.0),
		calculate_target_fov(179.0, 1.0, true) == 110.0,
		frame_rate_independent_blend(0.0, RESPONSE) == 0.0,
		frame_rate_independent_blend(1.0, RESPONSE) < 1.0,
		frame_rate_independent_blend(1.0 / 60.0, RESPONSE) > 0.0,
		calculate_target_pitch(0.0, 0.0, 100.0) <= MAX_VERTICAL_PITCH_OFFSET,
		calculate_impact_kick(Vector3.ZERO, 1.0).length_squared() == 0.0,
		calculate_impact_kick(Vector3(0.0, 0.0, -1.0), 1.0).distance_to(Vector3(0.0, 0.0, 0.24)) < 0.0001,
		calculate_impact_roll_velocity(Vector3.RIGHT, 1.0) < 0.0,
		calculate_impact_roll_velocity(Vector3.LEFT, 1.0) > 0.0,
		calculate_impact_roll_velocity(Vector3.RIGHT, 4.0) >= -0.8,
		is_equal_approx(calculate_collision_safe_distance(2.0, 8.0, 0.12), 1.88),
		is_equal_approx(calculate_collision_safe_distance(0.20, 8.0, 0.12), 0.08),
		is_zero_approx(calculate_collision_safe_distance(0.10, 8.0, 0.12)),
		is_equal_approx(calculate_collision_safe_distance(-1.0, 8.0, 0.12), 8.0),
		is_equal_approx(apply_capture_camera_distance_cap(Vector3(0.0, 2.0, 8.0), 6.5).length(), 6.5),
		is_equal_approx(apply_capture_camera_distance_cap(Vector3(0.0, 2.0, 5.8), 6.5).z, 5.8),
		is_equal_approx(apply_capture_camera_position_cap(Vector3(0.0, 3.0, 6.48), 6.4).length(), 6.4),
		is_equal_approx(apply_capture_camera_distance_cap(Vector3(0.0, 2.0, 8.0), 0.0).z, 8.0),
		is_equal_approx(calculate_camera_follow_response(7.0, 5.0), CAMERA_OBSTRUCTION_RESPONSE),
		is_equal_approx(calculate_camera_follow_response(5.0, 7.0), RESPONSE),
		is_equal_approx(calculate_collision_distance(7.0, 5.0, 1.0 / 60.0), 5.0),
		calculate_collision_distance(5.0, 7.0, 1.0 / 60.0) > 5.0,
		get_physics_process_priority() == CAMERA_COLLISION_PHYSICS_PRIORITY,
		is_equal_approx(apply_capture_camera_position_cap(Vector3(0.0, 2.0, 5.8), 6.4).length(), Vector3(0.0, 2.0, 5.8).length())
	]
	var passed := true
	for check in checks:
		passed = passed and bool(check)
	print("FLIGHT_CAMERA_CONTRACT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	if not passed:
		push_error("Flight camera response/FOV contract checks failed.")
