extends SceneTree
## Regression checks for mutually exclusive dodge, air dash-cancel, and parry windows.
const CombatSystem = preload("res://scripts/combat_system.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures: int = 0
	failures += _check_available_when_idle()
	failures += _check_blocks_during_dodge()
	failures += _check_blocks_during_parry()
	failures += _check_blocks_overlapping_windows()
	failures += _check_combo_stage_progression()
	if failures == 0:
		print("COMBAT_DEFENSE_QA: PASS (4 regression cases)")
	else:
		push_error("COMBAT_DEFENSE_QA: FAIL (%d checks)" % failures)
	quit(failures)

func _check_combo_stage_progression() -> int:
	var stages: Array[int] = []
	var stage := 0
	for index in range(4):
		stage = CombatSystem.next_light_combo_stage(stage, 0.82 if index == 0 else 0.5)
		stages.append(stage)
	var fifth_stage := CombatSystem.next_light_combo_stage(stage, 0.5)
	var expired_restart := CombatSystem.next_light_combo_stage(fifth_stage, 0.0)
	var valid := stages == [1, 2, 3, 4] and fifth_stage == 1 and expired_restart == 1
	return _expect(valid, "Light attacks progress 1-4, wrap to 1 inside the combo window, and restart at 1 after expiry.")

func _check_available_when_idle() -> int:
	return _expect(
		CombatSystem.defense_action_available(0.0, 0.0),
		"An idle hero should be allowed to start a defensive action."
	)

func _check_blocks_during_dodge() -> int:
	return _expect(
		not CombatSystem.defense_action_available(0.12, 0.0),
		"Parry or another dodge must not start during an active dodge window."
	)

func _check_blocks_during_parry() -> int:
	return _expect(
		not CombatSystem.defense_action_available(0.0, 0.28),
		"Dodge or dash-cancel must not start during an active parry window."
	)

func _check_blocks_overlapping_windows() -> int:
	return _expect(
		not CombatSystem.defense_action_available(0.12, 0.28),
		"Two active defensive windows must never overlap."
	)

func _expect(condition: bool, message: String) -> int:
	if condition:
		return 0
	push_error(message)
	return 1
