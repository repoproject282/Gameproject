extends SceneTree
## Headless checks for regional pulse-scan state and discovery behaviour.
const GlobalTravelSystem = preload("res://scripts/global_travel_system.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	var travel := GlobalTravelSystem.new()
	root.add_child(travel)
	failures += _check_home_region_ignores_scan(travel)
	travel._active_destination_id = "tokyo"
	failures += _check_missing_hero_does_not_start_scan(travel)
	var hero := Node3D.new()
	hero.name = "RegionalScanTestHero"
	hero.add_to_group("player")
	root.add_child(hero)
	var destination: Dictionary = travel.get_active_destination_data()
	var origin: Vector3 = destination.get("origin", Vector3.ZERO)
	hero.global_position = origin + Vector3(0.0, 0.12, 14.0)
	failures += _check_scan_discovers_nearby_points(travel)
	failures += _check_repeat_scan_does_not_rediscover(travel)
	hero.remove_from_group("player")
	hero.free()
	travel.free()
	if failures == 0:
		print("REGIONAL_SCAN_QA: PASS (4 regression cases)")
	else:
		push_error("REGIONAL_SCAN_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_home_region_ignores_scan(travel: Variant) -> int:
	var discovered: int = travel.pulse_scan()
	var passed: bool = discovered == 0 and not travel.is_scan_active()
	return _expect(passed, "Home hub must not start a regional scan.")

func _check_missing_hero_does_not_start_scan(travel: Variant) -> int:
	var discovered: int = travel.pulse_scan()
	var passed: bool = discovered == 0 and not travel.is_scan_active()
	return _expect(passed, "A missing hero must not leave a false active-scan indicator.")

func _check_scan_discovers_nearby_points(travel: Variant) -> int:
	var points_before: Array[Dictionary] = travel.get_region_exploration_points()
	var unique_ids: Dictionary = {}
	for point in points_before:
		var point_id := str(point.get("id", ""))
		unique_ids[point_id] = true
	var discovered: int = travel.pulse_scan()
	var points: Array[Dictionary] = travel.get_region_map_points()
	var marked := 0
	for point in points:
		if bool(point.get("discovered", false)):
			marked += 1
	var passed: bool = points_before.size() == 5 and unique_ids.size() == points_before.size()
	passed = passed and discovered == 5 and marked == 5 and travel.is_scan_active()
	return _expect(passed, "A valid scan should reveal all five unique regional discoveries and start its timer.")

func _check_repeat_scan_does_not_rediscover(travel: Variant) -> int:
	var discovered: int = travel.pulse_scan()
	var passed: bool = discovered == 0 and travel.is_scan_active()
	return _expect(passed, "A repeat scan must not count already discovered points again.")

func _expect(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error(message)
	return 1
