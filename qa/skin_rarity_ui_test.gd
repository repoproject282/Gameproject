extends SceneTree
## Regression checks for rarity-based cosmetic UI colour mapping.
const TouchHUD = preload("res://scripts/touch_hud.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	failures += _check_color("Starter", Color(0.66, 0.73, 0.82))
	failures += _check_color("Rare", Color(0.28, 0.68, 1.0))
	failures += _check_color("Epic", Color(0.76, 0.42, 1.0))
	failures += _check_color("Legendary", Color(1.0, 0.66, 0.20))
	failures += _check_color("Mythic", Color(0.98, 0.34, 0.88))
	failures += _check_color("Transcendent", Color(0.28, 0.94, 0.84))
	failures += _check_color(" rare ", Color(0.28, 0.68, 1.0))
	failures += _check_color("LEGENDARY", Color(1.0, 0.66, 0.20))
	failures += _check_color("  Mythic  ", Color(0.98, 0.34, 0.88))
	failures += _check_color("", Color(0.78, 0.84, 0.92))
	failures += _check_color("unknown", Color(0.78, 0.84, 0.92))
	if failures == 0:
		print("SKIN_RARITY_UI_QA: PASS (11 regression cases)")
	else:
		push_error("SKIN_RARITY_UI_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_color(rarity: String, expected: Color) -> int:
	var actual: Color = TouchHUD.get_skin_rarity_color(rarity)
	var passed: bool = is_equal_approx(actual.r, expected.r) and is_equal_approx(actual.g, expected.g) and is_equal_approx(actual.b, expected.b)
	if not passed:
		push_error("Rarity colour mismatch for '%s'." % rarity)
	return 0 if passed else 1
