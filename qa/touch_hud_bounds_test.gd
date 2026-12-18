extends SceneTree
## Checks that HUD buttons anchored to the right edge remain fully visible.

const TouchHUD = preload("res://scripts/touch_hud.gd")

func _initialize() -> void:
	var failures := 0
	failures += _check_button(Vector2(-20.0, -118.0), Vector2(82.0, 58.0), false, Vector2(1536.0, 972.0))
	failures += _check_button(Vector2(-204.0, -382.0), Vector2(92.0, 58.0), false, Vector2(915.0, 412.0))
	failures += _check_button(Vector2(28.0, -174.0), Vector2(62.0, 62.0), true, Vector2(915.0, 412.0))
	if failures == 0:
		print("TOUCH_HUD_BOUNDS_QA: PASS (3 anchor profiles)")
	else:
		push_error("TOUCH_HUD_BOUNDS_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_button(offset: Vector2, button_size: Vector2, left_side: bool, viewport_size: Vector2) -> int:
	var position: Vector2 = TouchHUD.get_touch_button_position(offset, button_size, left_side)
	var passed := position.x >= 0.0 and position.y >= -viewport_size.y
	passed = passed and position.x + button_size.x <= viewport_size.x
	if not passed:
		push_error("Touch button out of bounds: position=%s size=%s viewport=%s" % [position, button_size, viewport_size])
	return 0 if passed else 1
