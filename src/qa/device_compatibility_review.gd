extends Node
signal review_completed
## Runtime/device review. Reports measured frame/render/physics data separately from device claims.

const TARGET_FRAME_MS := 1000.0 / 60.0
const SEVERE_FRAME_MS := 1000.0 / 30.0
const SAMPLE_LIMIT := 180

var frame_samples_ms: Array[float] = []
var collecting := false
var review_completed_flag := false
var frames_over_60_budget := 0
var frames_over_30_budget := 0
var draw_calls_peak := 0
var render_objects_peak := 0
var primitives_peak := 0
var physics_objects_peak := 0
var collision_pairs_peak := 0
var static_memory_peak_bytes := 0.0

func _process(delta: float) -> void:
	if not collecting or frame_samples_ms.size() >= SAMPLE_LIMIT:
		return
	var frame_ms := delta * 1000.0
	frame_samples_ms.append(frame_ms)
	if frame_ms > TARGET_FRAME_MS:
		frames_over_60_budget += 1
	if frame_ms > SEVERE_FRAME_MS:
		frames_over_30_budget += 1
	draw_calls_peak = maxi(draw_calls_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	render_objects_peak = maxi(render_objects_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
	primitives_peak = maxi(primitives_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	physics_objects_peak = maxi(physics_objects_peak, int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	collision_pairs_peak = maxi(collision_pairs_peak, int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
	static_memory_peak_bytes = maxf(static_memory_peak_bytes, Performance.get_monitor(Performance.MEMORY_STATIC))

func _ready() -> void:
	add_to_group("device_compatibility_review")
	call_deferred("_run_review")

func _run_review() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var checks: Array[Dictionary] = []
	var main_scene_path := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	var renderer := str(RenderingServer.get_current_rendering_method())
	var mobile_renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile", ""))
	var max_fps := int(ProjectSettings.get_setting("application/run/max_fps", 0))
	var viewport_size := get_viewport().get_visible_rect().size
	var display_window_size := DisplayServer.window_get_size()
	var camera := get_viewport().get_camera_3d()
	var hud := get_tree().get_first_node_in_group("game_hud") as CanvasLayer
	var android_runtime := OS.has_feature("android")
	var touchscreen_available := DisplayServer.is_touchscreen_available()
	var required_actions := ["move_forward", "move_back", "move_left", "move_right", "jump", "ascend", "descend", "boost", "punch", "heavy_attack", "dodge", "parry"]
	var missing_actions: Array[String] = []
	for action in required_actions:
		if not InputMap.has_action(action):
			missing_actions.append(action)
	var stretch_mode := str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	var orientation := int(ProjectSettings.get_setting("display/window/handheld/orientation", 0))
	var scene_resource := ResourceLoader.load(main_scene_path) if not main_scene_path.is_empty() else null

	_add_check(checks, "main_scene_resource", scene_resource != null and scene_resource is PackedScene, "Configured main scene loads as PackedScene: " + main_scene_path)
	_add_check(checks, "runtime_renderer", not renderer.is_empty(), "Active renderer reported: " + renderer)
	_add_check(checks, "mobile_renderer_configured", mobile_renderer in ["gl_compatibility", "mobile", "forward_plus"], "Mobile renderer setting: " + mobile_renderer)
	_add_check(checks, "frame_cap_configured", max_fps == 0 or max_fps >= 60, "Configured maximum FPS: " + str(max_fps))
	_add_check(checks, "viewport_dimensions", viewport_size.x > 0.0 and viewport_size.y > 0.0, "Runtime viewport: " + str(viewport_size))
	var android_window_valid := not android_runtime or (display_window_size.x > 0 and display_window_size.y > 0)
	_add_check(checks, "android_display_window_dimensions", android_window_valid, "OS display window: " + str(display_window_size) + (" (Android window required)" if android_runtime else " (desktop/headless observation)"))
	_add_check(checks, "active_camera", camera != null and camera.current, "A current 3D camera is active")
	_add_check(checks, "touch_hud_visible", hud != null and hud.is_inside_tree() and hud.visible, "Touch HUD exists and is visible")
	_add_check(checks, "touchscreen_capability_reported", true, "Touchscreen detected by platform: " + str(touchscreen_available))
	_add_check(checks, "android_feature_detection", true, "Godot Android feature flag: " + str(android_runtime))
	_add_check(checks, "stretch_mode", stretch_mode in ["canvas_items", "viewport"], "Display stretch mode: " + stretch_mode)
	_add_check(checks, "required_input_actions", missing_actions.is_empty(), "Missing actions: " + (", ".join(missing_actions) if not missing_actions.is_empty() else "none"))
	_add_check(checks, "orientation_setting", orientation >= 0 and orientation <= 6, "Handheld orientation enum: " + str(orientation))

	collecting = true
	for frame in range(SAMPLE_LIMIT):
		await get_tree().process_frame
	collecting = false
	var sorted_samples := frame_samples_ms.duplicate()
	sorted_samples.sort()
	var total_ms := 0.0
	for sample in frame_samples_ms:
		total_ms += sample
	var average_fps := 0.0
	if total_ms > 0.0:
		average_fps = float(frame_samples_ms.size()) * 1000.0 / total_ms
	var median_ms := _percentile(sorted_samples, 0.50)
	var p95_ms := _percentile(sorted_samples, 0.95)
	var p99_ms := _percentile(sorted_samples, 0.99)
	var within_60fps_budget := not sorted_samples.is_empty() and p95_ms <= TARGET_FRAME_MS and p99_ms <= SEVERE_FRAME_MS
	var budget_status := "WITHIN_SAMPLE_BUDGET" if within_60fps_budget else ("OVER_SAMPLE_BUDGET" if not sorted_samples.is_empty() else "NO_FRAME_SAMPLES")
	var passed := 0
	var failed := 0
	for check in checks:
		if bool(check.get("passed", false)):
			passed += 1
		else:
			failed += 1
	var report := {
		"schema_version": 3,
		"review": "device_compatibility_runtime",
		"scenario": "BOOT_SCENE_IDLE_ONLY",
		"performance_budget_status": budget_status,
		"performance_budget_enforced": false,
		"performance_budget_note": "This short idle sample is diagnostic only. Run dedicated traversal and combat captures before enforcing the Fold 8 60 FPS gate.",
		"engine_version": Engine.get_version_info().get("string", "unknown"),
		"platform": OS.get_name(),
		"android_runtime": android_runtime,
		"processor": OS.get_processor_name(),
		"renderer": renderer,
		"gpu_adapter": RenderingServer.get_video_adapter_name(),
		"touchscreen_available": touchscreen_available,
		"orientation_setting": orientation,
		"viewport": {"width": viewport_size.x, "height": viewport_size.y, "aspect_ratio": viewport_size.x / viewport_size.y if viewport_size.y > 0.0 else 0.0},
		"display_window": {"width": display_window_size.x, "height": display_window_size.y},
		"checks": checks,
		"passed_checks": passed,
		"failed_checks": failed,
		"success": failed == 0,
		"telemetry": {
			"frame_samples": frame_samples_ms.size(),
			"sample_window_ms": total_ms,
			"average_fps": average_fps,
			"median_frame_ms": median_ms,
			"p95_frame_ms": p95_ms,
			"p99_frame_ms": p99_ms,
			"max_frame_ms": sorted_samples[-1] if not sorted_samples.is_empty() else 0.0,
			"frames_over_16_67ms": frames_over_60_budget,
			"frames_over_33_33ms": frames_over_30_budget,
			"estimated_fps_at_p95": 1000.0 / p95_ms if p95_ms > 0.0 else 0.0,
			"draw_calls_peak": draw_calls_peak,
			"render_objects_peak": render_objects_peak,
			"render_primitives_peak": primitives_peak,
			"physics_3d_active_objects_peak": physics_objects_peak,
			"physics_3d_collision_pairs_peak": collision_pairs_peak,
			"static_memory_bytes_current": Performance.get_monitor(Performance.MEMORY_STATIC),
			"static_memory_bytes_peak": static_memory_peak_bytes,
			"video_memory_bytes_current": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
			"physical_device_validation": "NOT_RUN_BY_CI",
			"thermal_sensor_validation": "NOT_EXPOSED_BY_GODOT_CORE"
		}
	}
	print("DEVICE_COMPATIBILITY_REVIEW_BEGIN")
	print(JSON.stringify(report, "\t"))
	print("DEVICE_COMPATIBILITY_REVIEW_END")
	print("DEVICE_PERFORMANCE_SAMPLE=%s|P95_MS=%.3f|P99_MS=%.3f|DRAW_CALLS_PEAK=%d|RENDER_OBJECTS_PEAK=%d" % [budget_status, p95_ms, p99_ms, draw_calls_peak, render_objects_peak])
	review_completed_flag = true
	review_completed.emit()

func _add_check(checks: Array[Dictionary], check_name: String, passed: bool, detail: String) -> void:
	checks.append({"name": check_name, "passed": passed, "detail": detail})
	print("DEVICE_COMPATIBILITY_CHECK=%s|%s|%s" % [check_name, "PASS" if passed else "FAIL", detail])

func _percentile(sorted_values: Array[float], fraction: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var index := clampi(int(ceil(float(sorted_values.size()) * fraction)) - 1, 0, sorted_values.size() - 1)
	return sorted_values[index]
