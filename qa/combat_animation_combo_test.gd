extends SceneTree
const Combo = preload("res://scripts/combat_animation_combo.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var rig := Node.new()
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	for name in ["Punch_jab_left_2", "Punch_cross_right_2", "Punch_hook_right_2"]:
		var anim := Animation.new()
		anim.length = 1.0
		library.add_animation(name, anim)
	player.add_animation_library("", library)
	rig.add_child(player)
	var driver := Combo.new()
	driver.animation_player_path = NodePath("../AnimationPlayer")
	rig.add_child(driver)
	failures += _expect(driver.start_combo(), "Combo should start with all required clips.")
	failures += _expect(player.current_animation == "Punch_jab_left_2", "First step should be jab.")
	failures += _expect(not driver.queue_next_attack(), "Input before chain window should be rejected.")
	player.seek(0.6, true)
	failures += _expect(driver.queue_next_attack(), "Input within chain window should queue.")
	player.seek(0.9, true)
	driver._process(0.0)
	failures += _expect(player.current_animation == "Punch_cross_right_2", "Queued step should advance to cross.")
	driver.cancel_combo()
	driver.attack_clip_names = ["missing_clip", "Punch_cross_right_2"]
	failures += _expect(not driver.start_combo(), "Missing clips must fail safely.")
	rig.free()
	if failures == 0:
		print("COMBAT_ANIMATION_COMBO_QA: PASS (5 assertions)")
	else:
		push_error("COMBAT_ANIMATION_COMBO_QA: FAIL (%d)" % failures)
	quit(failures)

func _expect(ok: bool, message: String) -> int:
	if ok:
		return 0
	push_error(message)
	return 1
