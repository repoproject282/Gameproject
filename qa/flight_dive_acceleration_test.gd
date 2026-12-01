extends SceneTree
## Regression checks for dive-driven speed gain and momentum retention.
const HeroController = preload("res://scripts/hero_controller.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	failures += _expect(is_equal_approx(HeroController.calculate_flight_dive_multiplier(0.0), 1.0), "Level flight must not add dive speed.")
	failures += _expect(is_equal_approx(HeroController.calculate_flight_dive_multiplier(8.0), 1.0), "Climbing must not add dive speed.")
	failures += _expect(is_equal_approx(HeroController.calculate_flight_dive_multiplier(-6.0), 1.075), "A half-speed dive must add half of the bounded speed bonus.")
	failures += _expect(is_equal_approx(HeroController.calculate_flight_dive_multiplier(-12.0), 1.15), "A full dive must reach the 15 percent speed bonus.")
	failures += _expect(is_equal_approx(HeroController.calculate_flight_dive_multiplier(-40.0), 1.15), "Extreme dives must not exceed the configured speed bonus.")
	failures += _expect(is_equal_approx(HeroController.calculate_flight_speed_limit(26.0, 2.15, false, 29.9), 29.9), "Releasing a dive must preserve earned horizontal momentum.")
	if failures == 0:
		print("FLIGHT_DIVE_ACCELERATION_QA: PASS (6 regression cases)")
	else:
		push_error("FLIGHT_DIVE_ACCELERATION_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _expect(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error(message)
	return 1
