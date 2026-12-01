extends SceneTree
## Config regression check for a predictable 60 FPS target and 60 Hz physics.
const PROJECT_CONFIG := "res://project.godot"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var config := ConfigFile.new()
	var load_error := config.load(PROJECT_CONFIG)
	if load_error != OK:
		push_error("FRAME_PACING_QA: Could not read project.godot (%s)." % error_string(load_error))
		quit(1)
		return

	var max_fps: int = int(config.get_value("application", "run/max_fps", 0))
	var physics_ticks: int = int(config.get_value("physics", "common/physics_ticks_per_second", 0))
	var renderer: String = str(config.get_value("rendering", "renderer/rendering_method", ""))
	var failures: int = 0
	if max_fps != 60:
		push_error("Frame cap must be 60 FPS; found %d." % max_fps)
		failures += 1
	if physics_ticks != 60:
		push_error("Physics tick rate must be 60 Hz; found %d." % physics_ticks)
		failures += 1
	if renderer != "mobile":
		push_error("Expected mobile renderer for mobile performance baseline; found '%s'." % renderer)
		failures += 1

	if failures == 0:
		print("FRAME_PACING_QA: PASS (60 FPS cap, 60 Hz physics, mobile renderer)")
	else:
		push_error("FRAME_PACING_QA: FAIL (%d checks)" % failures)
	quit(failures)
