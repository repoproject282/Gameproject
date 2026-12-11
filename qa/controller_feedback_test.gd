extends SceneTree
## Headless regression test for the optional controller-feedback service.
const ControllerFeedback = preload("res://scripts/controller_feedback.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var feedback := ControllerFeedback.new()
	root.add_child(feedback)
	print("CONTROLLER_QA_KEYFRAME=01|SERVICE_INITIALIZED")
	failures += _check(feedback.has_controller() or feedback.last_device_id == -1, "controller absence must remain safe")
	print("CONTROLLER_QA_NO_DEVICE_CHECK=%s" % ["PASS" if failures == 0 else "FAIL"])

	var disconnect_match := ControllerFeedback.should_stop_haptics_for_disconnect(4, 4)
	var unrelated_disconnect_ignored := not ControllerFeedback.should_stop_haptics_for_disconnect(5, 4)
	var invalid_device_ignored := not ControllerFeedback.should_stop_haptics_for_disconnect(-1, 4)
	var disconnect_routing_valid := disconnect_match and unrelated_disconnect_ignored and invalid_device_ignored
	failures += _check(disconnect_routing_valid, "disconnect must stop only the tracked controller and ignore invalid IDs")
	print("CONTROLLER_QA_KEYFRAME=05|DEVICE_DISCONNECT_ROUTING")
	print("CONTROLLER_QA_DISCONNECT_ROUTING_CHECK=%s" % ["PASS" if disconnect_routing_valid else "FAIL"])

	var pulse_accepted := feedback.pulse(0.15, 0.2, 0.05)
	var connected := feedback.has_controller()
	var pulse_state_valid := (pulse_accepted and connected and feedback._pulse_active and feedback._pulse_remaining > 0.0) or (not pulse_accepted and not connected and not feedback._pulse_active)
	failures += _check(pulse_state_valid, "pulse must activate only for a connected controller")
	print("CONTROLLER_QA_KEYFRAME=02|PULSE_OR_SAFE_NO_DEVICE")
	print("CONTROLLER_QA_PULSE_STATE_CHECK=%s" % ["PASS" if pulse_state_valid else "FAIL"])

	feedback.stop()
	var stop_cleared := not feedback._pulse_active and feedback._pulse_remaining == 0.0 and feedback._weak_magnitude == 0.0 and feedback._strong_magnitude == 0.0
	failures += _check(stop_cleared, "stop must clear every pulse accumulator")
	print("CONTROLLER_QA_KEYFRAME=03|STOP_RESET")
	print("CONTROLLER_QA_STOP_RESET_CHECK=%s" % ["PASS" if stop_cleared else "FAIL"])

	feedback.pulse(0.1, 0.1, 0.05)
	feedback._process(0.1)
	var timeout_cleared := not feedback._pulse_active and feedback._pulse_remaining == 0.0 and feedback._weak_magnitude == 0.0 and feedback._strong_magnitude == 0.0
	failures += _check(timeout_cleared, "expired pulse must clear its state")
	print("CONTROLLER_QA_KEYFRAME=04|TIMEOUT_RESET")
	print("CONTROLLER_QA_TIMEOUT_RESET_CHECK=%s" % ["PASS" if timeout_cleared else "FAIL"])

	feedback.stop()
	feedback.queue_free()
	print("CONTROLLER_QA_RESULT=%s|FAILURES=%d" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(failures)

func _check(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error("CONTROLLER_QA: " + message)
	return 1
