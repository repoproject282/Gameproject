extends Node
## Debug-only rolling performance telemetry. It records observations; it never changes game quality settings.
const SAMPLE_WINDOW := 180
const REPORT_INTERVAL_SECONDS := 5.0

var _frame_samples := PackedFloat32Array()
var _frame_cursor := 0
var _frame_count := 0
var _report_remaining := REPORT_INTERVAL_SECONDS
var _sampled_frames := 0
var _last_frame_ms := 0.0
var _min_frame_ms := INF
var _max_frame_ms := 0.0

func _ready() -> void:
	if not OS.is_debug_build():
		set_process(false)
		return
	_frame_samples.resize(SAMPLE_WINDOW)
	print("RUNTIME_BUDGET_MONITOR=READY|MODE=OBSERVE_ONLY|WINDOW=%d|REPORT_SECONDS=%.1f|PLATFORM=%s|RENDERER=%s|VIEWPORT=%s" % [
		SAMPLE_WINDOW,
		REPORT_INTERVAL_SECONDS,
		OS.get_name(),
		RenderingServer.get_current_rendering_method(),
		str(get_viewport().get_visible_rect().size)
	])

func _process(delta: float) -> void:
	if not OS.is_debug_build():
		return
	var frame_ms := maxf(delta, 0.0) * 1000.0
	_frame_samples[_frame_cursor] = frame_ms
	_frame_cursor = (_frame_cursor + 1) % SAMPLE_WINDOW
	_frame_count = mini(_frame_count + 1, SAMPLE_WINDOW)
	_sampled_frames += 1
	_last_frame_ms = frame_ms
	_min_frame_ms = minf(_min_frame_ms, frame_ms)
	_max_frame_ms = maxf(_max_frame_ms, frame_ms)
	_report_remaining -= maxf(delta, 0.0)
	if _report_remaining <= 0.0:
		_report_remaining = REPORT_INTERVAL_SECONDS
		_report_sample()

func _report_sample() -> void:
	if _frame_count < 2:
		return
	var sorted_samples := PackedFloat32Array()
	sorted_samples.resize(_frame_count)
	for index in range(_frame_count):
		var sample_index := posmod(_frame_cursor - _frame_count + index, SAMPLE_WINDOW)
		sorted_samples[index] = _frame_samples[sample_index]
	sorted_samples.sort()
	var p50 := _percentile(sorted_samples, 0.50)
	var p95 := _percentile(sorted_samples, 0.95)
	var p99 := _percentile(sorted_samples, 0.99)
	var process_ms := float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var physics_ms := float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var static_memory_mb := float(OS.get_static_memory_usage()) / 1048576.0
	var video_memory_mb := float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var render_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var render_primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("RUNTIME_BUDGET_SAMPLE=OBSERVATION|FPS=%d|P50_FRAME_MS=%.2f|P95_FRAME_MS=%.2f|P99_FRAME_MS=%.2f|LAST_FRAME_MS=%.2f|WINDOW_MAX_MS=%.2f|PROCESS_MS=%.2f|PHYSICS_MS=%.2f|NODES=%d|OBJECTS=%d|RENDER_OBJECTS=%d|PRIMITIVES=%d|DRAW_CALLS=%d|STATIC_MEMORY_MB=%.2f|VIDEO_MEMORY_MB=%.2f|SAMPLED_FRAMES=%d" % [
		Engine.get_frames_per_second(), p50, p95, p99, _last_frame_ms, _max_frame_ms,
		process_ms, physics_ms, nodes, objects, render_objects, render_primitives,
		draw_calls, static_memory_mb, video_memory_mb, _sampled_frames
	])
	_min_frame_ms = INF
	_max_frame_ms = 0.0

static func _percentile(sorted_samples: PackedFloat32Array, percentile: float) -> float:
	if sorted_samples.is_empty():
		return 0.0
	var index := clampi(int(ceil(float(sorted_samples.size() - 1) * clampf(percentile, 0.0, 1.0))), 0, sorted_samples.size() - 1)
	return sorted_samples[index]
