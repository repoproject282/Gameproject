extends SceneTree
## Responsive opening-mission dialogue panel bounds.

const TouchHUD = preload("res://scripts/touch_hud.gd")

func _initialize() -> void:
	var failures := 0
	failures += _check_layout(Vector2(1536.0, 972.0))
	failures += _check_layout(Vector2(915.0, 412.0))
	failures += _check_layout(Vector2(360.0, 800.0))
	if failures == 0:
		print("CAMPAIGN_UI_LAYOUT_QA: PASS (3 viewport profiles)")
	else:
		push_error("CAMPAIGN_UI_LAYOUT_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_layout(viewport_size: Vector2) -> int:
	var layout: Dictionary = TouchHUD.get_campaign_panel_layout(viewport_size)
	var position: Vector2 = layout["position"]
	var size: Vector2 = layout["size"]
	var dialogue_size: Vector2 = layout["dialogue_size"]
	var passed := size.x <= viewport_size.x - 31.0
	passed = passed and position.x >= 0.0
	passed = passed and position.x + size.x <= viewport_size.x
	passed = passed and position.y >= 0.0 and position.y + size.y <= viewport_size.y
	passed = passed and dialogue_size.x > 0.0 and dialogue_size.y > 0.0
	if not passed:
		push_error("Campaign panel layout out of bounds at %s: %s" % [viewport_size, layout])
	return 0 if passed else 1
