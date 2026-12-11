extends SceneTree
## Regression checks for boost caps, throttle bounds, and smooth release.
const HeroController = preload("res://scripts/hero_controller.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	failures += _check_normal_speed_limit()
	failures += _check_boost_speed_limit()
	failures += _check_release_target_speed()
	failures += _check_momentum_on_release()
	failures += _check_throttle_clamping()
	failures += _check_safe_speed_inputs()
	failures += _check_boost_cap_from_excess_momentum()
	if failures == 0:
		print("FLIGHT_BOOST_QA: PASS (7 regression cases)")
	else:
		push_error("FLIGHT_BOOST_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_normal_speed_limit() -> int:
	var limit := HeroController.calculate_flight_speed_limit(26.0, 2.15, false, 18.0)
	return _expect_approx(limit, 26.0, "Normal flight cap changed unexpectedly.")

func _check_boost_speed_limit() -> int:
	var limit := HeroController.calculate_flight_speed_limit(26.0, 2.15, true, 26.0)
	return _expect_approx(limit, 55.9, "Boost speed ceiling is incorrect.")

func _check_release_target_speed() -> int:
	var release_target := HeroController.calculate_flight_target_speed(26.0, 2.15, 1.0, false)
	return _expect_approx(release_target, 26.0, "Releasing boost should restore normal steering target.")

func _check_momentum_on_release() -> int:
	var boosted_speed := 50.0
	var release_limit := HeroController.calculate_flight_speed_limit(26.0, 2.15, false, boosted_speed)
	if not is_equal_approx(release_limit, boosted_speed):
		push_error("Boost release would clamp horizontal momentum immediately.")
		return 1
	var drag_step := 2.8 / 60.0
	var after_one_drag_tick := move_toward(boosted_speed, 0.0, drag_step)
	var next_limit := HeroController.calculate_flight_speed_limit(26.0, 2.15, false, after_one_drag_tick)
	return _expect_approx(next_limit, after_one_drag_tick, "Post-boost speed should decay through flight drag.")

func _check_throttle_clamping() -> int:
	var below_zero := HeroController.calculate_flight_target_speed(26.0, 2.15, -0.4, true)
	var above_one := HeroController.calculate_flight_target_speed(26.0, 2.15, 1.6, true)
	var failures := 0
	failures += _expect_approx(below_zero, 0.0, "Negative throttle should not produce reverse boost speed.")
	failures += _expect_approx(above_one, 55.9, "Throttle above one must clamp to the boost ceiling.")
	print("FLIGHT_BOOST_THROTTLE_BOUNDS_CHECK=%s" % ["PASS" if failures == 0 else "FAIL"])
	return failures

func _check_safe_speed_inputs() -> int:
	var negative_base := HeroController.calculate_flight_speed_limit(-10.0, 2.0, true, 12.0)
	var weak_multiplier := HeroController.calculate_flight_speed_limit(26.0, 0.5, true, 40.0)
	var negative_release := HeroController.calculate_flight_speed_limit(26.0, 2.0, false, -5.0)
	var failures := 0
	failures += _expect_approx(negative_base, 0.0, "Negative base speed should resolve to zero.")
	failures += _expect_approx(weak_multiplier, 26.0, "Boost multiplier below one must not lower the cap.")
	failures += _expect_approx(negative_release, 26.0, "Negative current speed must not lower normal flight cap.")
	print("FLIGHT_BOOST_SAFE_INPUT_CHECK=%s" % ["PASS" if failures == 0 else "FAIL"])
	return failures

func _check_boost_cap_from_excess_momentum() -> int:
	var boosted_limit := HeroController.calculate_flight_speed_limit(26.0, 2.15, true, 90.0)
	var passed := is_equal_approx(boosted_limit, 55.9)
	if not passed:
		push_error("Boost activation must clamp excessive carried speed to the boost ceiling.")
	print("FLIGHT_BOOST_EXCESS_MOMENTUM_CAP_CHECK=%s" % ["PASS" if passed else "FAIL"])
	return 0 if passed else 1

func _expect_approx(actual: float, expected: float, message: String) -> int:
	if is_equal_approx(actual, expected):
		return 0
	push_error("%s Expected %.3f, got %.3f." % [message, expected, actual])
	return 1
