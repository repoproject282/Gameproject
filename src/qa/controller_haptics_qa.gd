extends Node
## Pure controller arbitration contracts; requires no connected physical gamepad.

const Feedback = preload("res://scripts/controller_feedback.gd")

func _ready() -> void:
	var checks: Array[Dictionary] = [
		{"name":"intensity_zero_mutes", "passed":is_equal_approx(Feedback.scale_vibration_magnitude(0.9, 0.0), 0.0)},
		{"name":"intensity_half_scales", "passed":is_equal_approx(Feedback.scale_vibration_magnitude(0.8, 0.5), 0.4)},
		{"name":"intensity_full_preserves", "passed":is_equal_approx(Feedback.scale_vibration_magnitude(0.8, 1.0), 0.8)},
		{"name":"intensity_clamps_over_one", "passed":is_equal_approx(Feedback.scale_vibration_magnitude(0.8, 2.0), 0.8)},
		{"name":"intensity_clamps_negative", "passed":is_equal_approx(Feedback.scale_vibration_magnitude(0.8, -1.0), 0.0)},
		{"name":"priority_weak_boundary", "passed":Feedback.priority_for_strength(0.29) == 0},
		{"name":"priority_light_boundary", "passed":Feedback.priority_for_strength(0.30) == 1},
		{"name":"priority_medium_boundary", "passed":Feedback.priority_for_strength(0.62) == 2},
		{"name":"priority_heavy_boundary", "passed":Feedback.priority_for_strength(0.90) == 3},
		{"name":"weaker_same_priority_cannot_replace", "passed":not Feedback.should_replace_active_pulse(2, 0.72, 2, 0.64)},
		{"name":"equal_same_priority_can_replace", "passed":Feedback.should_replace_active_pulse(2, 0.72, 2, 0.72)},
		{"name":"stronger_same_priority_can_replace", "passed":Feedback.should_replace_active_pulse(2, 0.62, 2, 0.77)},
		{"name":"higher_priority_can_replace", "passed":Feedback.should_replace_active_pulse(1, 0.35, 3, 0.94)},
		{"name":"clear_strength_gain_can_replace", "passed":Feedback.should_replace_active_pulse(2, 0.62, 1, 0.75)},
		{"name":"unrelated_device_disconnect_ignored", "passed":not Feedback.should_stop_haptics_for_disconnect(4, 3)},
		{"name":"tracked_device_disconnect_stops", "passed":Feedback.should_stop_haptics_for_disconnect(3, 3)},
		{"name":"invalid_device_disconnect_ignored", "passed":not Feedback.should_stop_haptics_for_disconnect(-1, -1)}
	]
	var passed := true
	for check in checks:
		var check_passed := bool(check.get("passed", false))
		passed = passed and check_passed
		print("CONTROLLER_HAPTICS_CHECK=%s|%s" % [str(check.get("name", "UNKNOWN")), "PASS" if check_passed else "FAIL"])
	print("CONTROLLER_HAPTICS_RESULT=%s|CHECKS=%d" % ["PASS" if passed else "FAIL", checks.size()])
	assert(passed, "Controller haptics priority/disconnect contract failed.")
	queue_free()
